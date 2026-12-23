class_name RoomRequests
## The host owns finishes. A receipt settles the player's held materials once.

const ACTIONS := ["paper_finish", "paint", "room_picture", "room_clothes", "room_lamp", "room_craft", "room_build", "room_keep", "room_unkeep"] + GiftThings.ACTIONS
const REACH := Hands.ARM + 0.55

var _seen := {}
var _pending := {}


func forget(peer: int) -> void:
	_seen.erase(peer)


func answered(receipt: int) -> void:
	_pending.erase(receipt)


func send(base: Base, id: int, action: String, data: Dictionary, cost: Dictionary) -> String:
	var target := [id, action, data.get("pos", data.get("side", 0))]
	if target in _pending.values():
		return ""
	if not Save.take(cost):
		return "Out of %s" % Items.name_of(cost.keys()[0]).to_lower()
	var receipt := base._hold_payment(cost, [])
	_pending[receipt] = target
	data["paid"] = cost
	base._send_paid_use(id, action, data, receipt)
	return ""


func claim(peer: int, receipt: int) -> bool:
	if receipt <= int(_seen.get(peer, 0)):
		return false
	_seen[peer] = receipt
	return true


func request(base: Base, p: Base.Piece, who: Player, peer: int, action: String, data: Dictionary) -> void:
	var receipt: Variant = data.get("receipt")
	if receipt is not int or not claim(peer, receipt):
		return
	var why := "It's gone"
	if who != null and not who.asleep and not who.frozen:
		if action == "room_build":
			why = _build(base, who, peer, data)
		elif p == null:
			why = "It's gone"
		elif base.power.limited(peer, "room use", 0.16):
			why = "Give it a moment"
		elif action == "room_craft":
			why = _craft(base, p, who, peer, data)
		else:
			var hit := _contact(p, who, data.get("point"))
			why = "Move closer and look at it" if hit.is_empty() else _edit(base, p, peer, who, action, data, hit)
	base._use_answer.rpc_id(peer, receipt, why)


static func _contact(p: Base.Piece, who: Player, point: Variant) -> Dictionary:
	if point is not Vector3 or not point.is_finite() or who.eye().distance_squared_to(point) > REACH ** 2:
		return {}
	var eye := who.eye()
	var direction: Vector3 = eye.direction_to(point)
	var ray := PhysicsRayQueryParameters3D.create(eye, point + direction * 0.15, who.collision_mask)
	var hit := who.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.collider.get_meta("piece", 0) != p.id or hit.position.distance_squared_to(point) > 0.45 ** 2:
		return {}
	return hit


func _edit(base: Base, p: Base.Piece, peer: int, who: Player, action: String, data: Dictionary, hit: Dictionary) -> String:
	var paid: Variant = data.get("paid")
	if paid is not Dictionary:
		return "Check the materials"
	match action:
		"paper_finish":
			return _paper(base, p, peer, who, data, hit, paid)
		"paint":
			return _paint(base, p, data, paid)
		"room_keep", "room_unkeep":
			return Keepsakes.request(base, p, peer, action, data, hit, paid)
	if action in GiftThings.ACTIONS:
		return GiftThings.request(base, p, peer, action, data, paid)
	if not paid.is_empty():
		return "Check the materials"
	match action:
		"room_picture":
			if p.kind not in RoomFurniture.FRAMES:
				return "Choose a picture frame"
			p.data["picture"] = (int(p.data.get("picture", 0)) + 1) % RoomFurniture.PICTURES.size()
		"room_clothes":
			if p.kind != "coat_rack":
				return "Choose a coat rack"
			var look: Dictionary = Save.look() if who.local else Net.roster.get(peer, {}).get("look", {})
			p.data["rack_clothes"] = RoomFurniture.outfit(look.get("character", {}))
		"room_lamp":
			if p.kind != "paper_lamp":
				return "Choose a paper lamp"
			p.data["on"] = not p.data.get("on", true)
	base._tell(p)
	return ""


func _paper(base: Base, p: Base.Piece, peer: int, who: Player, data: Dictionary, hit: Dictionary, paid: Dictionary) -> String:
	var side: Variant = data.get("side")
	if side is not int or not RoomFinishes.supported(p, side) or RoomFinishes.face(p, hit, who.eye()) != side:
		return "Look at the face you want to cover"
	var finish: Variant = data.get("finish")
	if finish is not int or (finish != 0 and not RoomFinishes.valid(finish, RoomFinishes.floor_face(p, side))):
		return "Choose a pattern for this face"
	if finish != 0 and not Ideas.has("wallpaper"):
		return Ideas.price_text("wallpaper")
	if not Power.paid_for(RoomFinishes.ROLL if finish != 0 else {}, paid, {}):
		return "Check the paper roll"
	var old := RoomFinishes.on_face(p, side)
	if data.get("before") != old or old.x == finish:
		return "Someone already changed this face"
	var key := RoomFinishes.key(side)
	if finish == 0:
		p.data.erase(key)
	else:
		p.data[key] = Vector2i(finish, RoomFinishes.stamp())
	base._tell(p)
	base.room_surfaces.around(base, p)
	if old.x != 0:
		base._give.rpc_id(peer, RoomFinishes.ROLL)
	return ""


func _paint(base: Base, p: Base.Piece, data: Dictionary, paid: Dictionary) -> String:
	var dye: Variant = data.get("color")
	var side: Variant = data.get("side")
	if dye is not int or dye < -1 or dye >= Items.FLOWERS.size() or side is not int or side not in [0, 1]:
		return "Choose a flower colour"
	if Trees.SECONDS.has(p.kind) or ShipDock.is_dock(p.kind) or (side == 1 and not RoomFinishes.has_trim(p.kind)):
		return "This piece has no trim to paint"
	var cost := {Items.FLOWERS[dye]: 1} if dye >= 0 else {}
	if not Power.paid_for(cost, paid, {}):
		return "Check the flower"
	var key := "paint_trim" if side == 1 else "paint"
	if p.data.get(key, -1) != data.get("before") or p.data.get(key, -1) == dye:
		return "Someone already changed this paint"
	if RoomFinishes.has_trim(p.kind) and not p.data.has("paint_trim"):
		p.data["paint_trim"] = -1
	if dye == -1 and side == 0:
		p.data.erase(key)
	else:
		p.data[key] = dye
	base._tell(p)
	return ""


func craft(base: Base, recipe: Dictionary, times: int, station: int) -> String:
	if times not in [1, 5] or recipe.gives == "paper_roller" and times != 1:
		return "Choose how many to make"
	var bench: Base.Piece = base.pieces.get(station)
	if bench == null or bench.kind != "workbench":
		return "Go to a workbench"
	var cost := {}
	for item: String in recipe.cost:
		cost[item] = recipe.cost[item] * times
	var pay := base.split_cost(cost, base.world.me.global_position)
	if pay.is_empty():
		return "Not enough materials"
	if not Save.room_for({recipe.gives: recipe.get("count", 1) * times}):
		return "Your pack is full"
	return send(base, station, "room_craft", {"item": recipe.gives, "times": times, "from": pay[1]}, pay[0])


func _craft(base: Base, p: Base.Piece, who: Player, peer: int, data: Dictionary) -> String:
	if not Ideas.has("wallpaper"):
		return Ideas.price_text("wallpaper")
	if p.kind != "workbench" or not Homely.near(who, p, REACH):
		return "Go to a workbench"
	var item: Variant = data.get("item")
	var times: Variant = data.get("times")
	if item not in ["paper_roll", "paper_roller"] or times is not int or times not in [1, 5] or item == "paper_roller" and times != 1:
		return "Choose how many to make"
	var recipe: Dictionary = RoomFinishes.RECIPES[0 if item == "paper_roller" else 1]
	var cost := {}
	for ingredient: String in recipe.cost:
		cost[ingredient] = recipe.cost[ingredient] * times
	var paid: Variant = data.get("paid")
	var from: Variant = data.get("from")
	if paid is not Dictionary or from is not Dictionary or not Power.paid_for(cost, paid, from):
		return "Check the materials"
	if not base._pull(from, who.global_position):
		return "Someone else just used those materials"
	base._give.rpc_id(peer, {item: recipe.get("count", 1) * times})
	return ""


func _build(base: Base, who: Player, peer: int, data: Dictionary) -> String:
	var kind: Variant = data.get("kind")
	var pos: Variant = data.get("pos")
	var yaw: Variant = data.get("yaw")
	if kind is not String or kind not in RoomFurniture.PIECES or pos is not Vector3 or not pos.is_finite() or yaw is not float or not is_finite(yaw):
		return "Choose a room piece"
	if who.eye().distance_squared_to(pos) > Builder.REACH ** 2 or base.power.limited(peer, "room build", 0.12):
		return "Stand close to where you want to build"
	var cost := Base.price(kind, 0)
	var paid: Variant = data.get("paid")
	var from: Variant = data.get("from")
	if paid is not Dictionary or from is not Dictionary or not Power.paid_for(cost, paid, from):
		return "Check the materials"
	var angle := fposmod(yaw, TAU)
	var why := base.why_not(kind, Vector3i.ZERO, 0, pos, angle)
	if not why.is_empty():
		return why
	var word: Variant = Net.ask_mods("on_build", [peer, kind, pos])
	if word is String and not word.is_empty():
		return word
	if not base._pull(from, who.global_position):
		return "Someone else just used those materials"
	var saved := {"build_cost": cost}
	if RoomFurniture.mounted(kind):
		saved["mounted_on"] = RoomFurniture.support(base, kind, pos, angle).id
	base._add.rpc(base._next_id, kind, Vector3i.ZERO, 0, pos, angle, saved, true)
	return ""
