class_name GardenHands
extends Node3D
## One aiming ring per player, and one working hand while the host answers.

var hands: Hands
var slot := 0
var shell := false                # looking at a greenhouse's glass or door, not its beds
var _bed := 0
var _serial := 0
var _pending := {}
var _ring := MeshInstance3D.new()


func _ready() -> void:
	var k := Soft.new()
	k.ring(Vector3.ZERO, Vector2(0.195, 0.177), 0.011, Color("ffdda1"), Basis.IDENTITY, 0.46)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.80, 0.49, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.mesh = k.commit()
	_ring.material_override = mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	_ring.hide()
	add_child(_ring)


func unpoint() -> void:
	_ring.hide()


func place_for(p: Base.Piece) -> int:
	return slot if _bed == p.id else 0


func aim(p: Base.Piece, hit: Dictionary) -> void:
	_bed = p.id
	shell = false
	var body: CollisionObject3D = hit.collider
	if body.has_meta("garden_pick"):
		var shape := body.shape_owner_get_owner(body.shape_find_owner(hit.shape))
		slot = shape.get_meta("plot")
		return
	if p.kind == Greenhouse.KIND and not body.has_meta("greenhouse_bed"):
		shell = true
		return
	var eye := hands.player.eye()
	var at: Vector3 = hit.position
	var ray := at - eye
	if absf(ray.y) > 0.01:
		at = eye + ray * clampf((p.pos.y + Garden.center(0, p.kind).y - eye.y) / ray.y, 0.8, 1.14)
	slot = Garden.nearest(p, at)


func use(p: Base.Piece, go: bool) -> void:
	var who := hands.player
	var item := who.held_item
	if p.kind == "compost_bin":
		var ready: int = p.data.get("compost_ready", 0)
		hands.prompt = "E  Take compost" if ready > 0 else ("Compost is warming" if p.data.has("compost_left") else "Compost bin")
		if Garden.compostable(item) and ready == 0 and p.data.get("scraps", 0) < Garden.COMPOST_ROOM:
			hands.prompt += "    LMB  Add %s" % Items.name_of(item).to_lower()
			if Controls.tapped("reel"):
				order(p, 0, "scrap", item)
		elif ready == 0:
			var fish := _small_fish() if p.data.get("scraps", 0) < Garden.COMPOST_ROOM else ""
			hands.prompt += "\nE  Add a small fish" if fish else "\nHold weeds, spare crops or fibre to add them"
			if go and fish:
				order(p, 0, "scrap", fish)
		if go and ready > 0:
			order(p, 0, "compost")
		return

	if p.kind == Greenhouse.KIND and shell and _bed == p.id:
		_door(p, go)
		return
	var i := place_for(p)
	_ring.global_transform = Transform3D(Basis(Vector3.UP, p.yaw), Garden.at(p, i) + Vector3.UP * 0.044)
	_ring.visible = not Controls.clean
	var d := p.data
	var plot: Dictionary = d.plots[i]
	var crop := Garden.crop_of(item)
	var is_empty: bool = not plot.has("crop")
	var loose: bool = is_empty and not plot.get("firm", false) and not plot.get("weed", false)
	var tool := who.held if item.is_empty() else ""
	var wet := who.world.base.is_wet(p.pos + Garden.WET_OFFSET)
	hands.prompt = Garden.hint(plot, d.moisture)
	if float(plot.get("grown", 1.0)) < 1.0:
		hands.prompt += Greenhouse.note(who.world.base, p, plot.get("crop", ""))
	if not is_empty and who.world.base.animals.pollinated(Garden.at(p, i)):
		hands.prompt += "\nBees visit here, a little more at harvest"
	var action := ""
	var paid := ""
	if tool == "axe" and plot.has("giant"):
		action = "chop"
	elif tool == "can" and not wet:
		if who.can_salt and who.can_water > 0:
			hands.prompt += "\nPlants need fresh water"
		elif who.can_water > 0 and d.moisture < 0.99:
			action = "water"
			hands.prompt += "    LMB  Water"
		elif who.can_water == 0:
			hands.prompt += "\nYour can is empty"
	elif tool == "hoe" and is_empty and plot.get("firm", false):
		action = "hoe"
		hands.prompt += "    LMB  Loosen"
	elif item == "compost" and not wet:
		if d.rich < Garden.RICH_HARVESTS:
			action = "feed"
			paid = item
			hands.prompt += "    LMB  Add compost"
		else:
			hands.prompt += "\nThe earth is rich"
	elif loose and not crop.is_empty() and Save.count(item) > 0:
		var why := Garden.can_plant(who.world.base, p, Items.CROPS.get(crop, {}))
		if why.is_empty():
			action = "plant"
			paid = item
			hands.prompt = "LMB  Plant %s" % Items.name_of(item).to_lower() + Greenhouse.note(who.world.base, p, crop)
		else:
			hands.prompt = why
	if loose and tool != "hammer" and Controls.tapped("pick_piece") and not item.is_empty():
		hands.wants_panel.emit("planter", p.id)
		return
	if not action.is_empty() and Controls.tapped("reel"):
		order(p, i, action, paid)
	if plot.get("weed", false):
		hands.prompt += "\nE  Pull weed"
		if go:
			collect(p, i, "weed", {"weed": 1})
	elif not is_empty and Items.CROPS.has(plot.crop) and plot.grown >= 1.0 and not plot.has("giant"):
		if go:
			collect(p, i, "pick", Garden.loot(plot))
	elif loose and action != "plant":
		hands.prompt += "    E  Seeds"
		if go:
			hands.wants_panel.emit("planter", p.id)


## The glass and the door of a greenhouse: E opens or closes the door.
func _door(p: Base.Piece, go: bool) -> void:
	var piece_hit: Dictionary = hands._piece_hit
	var at: Vector3 = piece_hit.get("position", p.pos)
	if not Greenhouse.is_door(p, at):
		hands.prompt = Pieces.LIST[p.kind].name
		return
	hands.prompt = "E  Close" if p.data.get("open", false) else "E  Open"
	if go:
		order(p, 0, "door")


func _small_fish() -> String:
	for fish: Dictionary in Save.bag:
		if Garden.fish_scrap(int(fish.species)):
			return "fish:%d" % int(fish.species)
	return ""


func collect(p: Base.Piece, i: int, action: String, loot: Dictionary) -> void:
	if Save.room_for(loot):
		order(p, i, action)
	else:
		hands._say("Your pack is full")


func order(p: Base.Piece, i: int, action: String, item := "") -> void:
	if not _pending.is_empty():
		return
	if action == "chop" and not Save.room_for({"pumpkin": 14, "seed_pumpkin": 3}):
		hands._say("Your pack is full")
		return
	if action == "compost" and not Save.room_for({"compost": p.data.get("compost_ready", 0)}):
		hands._say("Your pack is full")
		return
	var fish := {}
	if item.begins_with("fish:"):
		var species := item.trim_prefix("fish:").to_int()
		var pick := -1
		for j in Save.bag.size():
			if Save.bag[j].species == species and (pick < 0 or Save.bag[j].value < Save.bag[pick].value):
				pick = j
		if pick < 0:
			return
		fish = Save.bag[pick]
		Save.bag.remove_at(pick)
		Save.touch()
	elif not item.is_empty() and not Save.take({item: 1}):
		return
	_serial += 1
	_pending = {"item": item, "fish": fish, "action": action}
	var rev: int = p.data.plots[i].rev if Garden.bed(p.kind) else 0
	var order_data := {"serial": _serial, "action": action, "item": item, "slot": i, "rev": rev}
	if hands.player.world.base.rpc_id(1, &"_request_use", p.id, "garden", order_data) != OK:
		reply(_serial, "Could not reach the host")


func reply(ticket: int, why: String) -> void:
	if ticket != _serial or _pending.is_empty():
		return
	var item: String = _pending.item
	var action: String = _pending.action
	var fish: Dictionary = _pending.fish
	_pending.clear()
	var who := hands.player
	if not why.is_empty():
		if not fish.is_empty():
			Save.bag.append(fish)
			Save.touch()
		elif not item.is_empty():
			Save.give({item: 1})
		hands._say(why)
		return
	if action == "water":
		Sfx.play("pour", -4.0)
	elif action in ["plant", "hoe", "feed", "scrap", "chop"]:
		Sfx.play("plop" if action == "scrap" else "step", -7.0, 0.83)
	if action in ["plant", "hoe", "feed", "scrap", "water", "chop"]:
		who.swing()


static func pop(base: Base, p: Base.Piece, i: int, count: int) -> void:
	var point := Garden.at(p, i) + Vector3.UP * 0.24
	if base.world.me == null or base.world.me.eye().distance_squared_to(point) > 30.0 * 30.0:
		return
	Sfx.play_at("plop" if count == 0 else "jingle", point, -8.0, 1.1, 18.0)
	if count == 0:
		base.world.harvest.chips(point, Color("a9b35d"), 5)
		return
	var stars := GardenLooks.harvest_stars(count)
	base.add_child(stars)
	stars.global_position = point + Vector3.UP * 0.30
	stars.scale = Vector3.ONE * 0.55
	var t := stars.create_tween().set_parallel(true)
	t.tween_property(stars, "position:y", stars.position.y + 0.60, 1.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(stars, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(stars, "transparency", 1.0, 0.46).set_delay(0.65)
	t.chain().tween_callback(stars.queue_free)
