class_name WillowHands
extends RefCounted
## Your hands on a houseboat: the hammer builds on its own little grid while you stand on
## the deck, E opens doors, lights lamps, opens chests, sits and sleeps. Owner only.

const ARM := 3.8

static var waking: Array = []      # [ship id, bed id, seconds left] after a black out
static var _turns := 0
static var _ghost: MeshInstance3D
static var _ghost_kind := ""
static var _plan := {}             # what the hammer would place, and why not


## Sat in a chair or asleep in a bed on board. True when that's all the hands do now.
static func resting(hands: Hands, delta: float) -> bool:
	var player := hands.player
	var ship := player.world.shipyard.aboard(player.id)
	_wake_up(player, ship, delta)
	if ship == null or ship.cabin == null or not player.deck.resting:
		return false
	if player.asleep:
		hands.prompt = "E  Get up"
		if Controls.tapped("interact"):
			player.asleep = false
			player.world.shipyard.order(ship.id, "cabin", {"piece": player.get_meta("willow_bed", 0), "what": "get_up"})
			stand(player, ship)
		return true
	if not player.sitting:
		stand(player, ship)              # the night went by
		return false
	hands.prompt = "E  Stand up"
	if player.held == "rod" and player.can_fish_aboard():
		hands.keys = hands._held_keys()        # sat in the sand, with a line out
	if Controls.tapped("interact") or Controls.tapped("up") or Controls.move_vector() != Vector2.ZERO:
		stand(player, ship)
	else:
		GiftsAboard.make_room(player, ship, delta)
	return true


## Up and about on a houseboat: build, or use what we look at. True when that took the keys.
static func aboard(hands: Hands) -> bool:
	var player := hands.player
	var ship := player.world.shipyard.aboard(player.id)
	if ship == null or ship.cabin == null or not player.deck.up or ship.berth == Ship.Berth.BUILDING:
		_hide()
		return false
	var space := ship._body.global_transform.affine_inverse()
	var from := space * player.eye()
	var look := (space.basis * (player.look_basis() * Vector3.FORWARD)).normalized()
	var hit: Array = player.world.shipyard.things.nearer(player, ship, ship.cabin.aimed(from, look, ARM))
	var room: Cabin.Room = ship.cabin.rooms.get(hit[0])
	hands.apart.room(ship, room, player.get_physics_process_delta_time())
	if player.world.cafe.hands.aboard(hands, ship):       # guests, their tables and their orders come first
		_hide()
		return true
	if room == null or not room.kind in CocoThings.COOKS:
		hands.cooking.use(null, player.get_physics_process_delta_time())
	var building := player.building() and hands.builder.kind != "power_cable"
	if ship.has_room() and (CocoHands.spots(hands, ship, from, look, hit[1] if room != null else INF) or player.world.shipyard.things.spots(hands, ship, from, look, hit[1] if room != null else INF)):
		_hide()
		if building and Controls.tapped("pick_piece"):
			hands.wants_panel.emit("build", 0)       # RMB is the hammer's, whatever we look at
		return true
	# As at home: with the hammer out, E still uses what we look at.
	if room != null and (player.world.shipyard.things.use(hands, ship, room, hit) if CocoThings.lives_in(ship.cabin.plan, room.kind) else _use(hands, ship, room)) and (not building or Controls.tapped("interact")):
		_hide()
		return true
	if building:
		return _build(hands, ship, room, from, look)
	_hide()
	return false


# ------------------------------------------------------------------ building

static func _build(hands: Hands, ship: Ship, aimed: Cabin.Room, from: Vector3, look: Vector3) -> bool:
	var player := hands.player
	var yard := player.world.shipyard
	var kind := hands.builder.kind
	hands.keys = "RMB  Pieces    X  Take away" if kind.is_empty() else "LMB  Place    R  Turn    RMB  Pieces    X  Take away"
	if ship.has_room() and CocoWalk.on_top(player.deck.at):
		_hide()
		hands.keys = ""
		hands.prompt = "Furniture goes inside, down the hatch"
		return false
	if kind == CosyCorner.LIGHTS:
		_hide()
		return ShipLights.hands(hands, ship, aimed, from, look)
	# The helm, a bench or the way off: E is the ship's, as on the Acorn.
	var bench := hands._bench(ship) if not ship.has_room() else CocoHands.bench(player, ship)
	if bench >= 0 and hands.prompt.is_empty():
		hands.prompt = "E  Steer" if bench == 0 else "E  Sit down"
	if Controls.tapped("interact"):
		_hide()
		return false
	if Controls.tapped("pick_piece"):
		hands.wants_panel.emit("build", 0)
		return true
	if Controls.tapped("take_down"):
		if aimed == null:
			hands._say("Look at the piece you want gone")
		else:
			PieceItems.await_back(aimed.kind)
			yard.order(ship.id, "unroom", {"piece": aimed.id})
			player.swing()
			if aimed.kind in Pieces.OLD:
				hands.builder.choose(aimed.kind)
		return true
	if kind.is_empty():
		_hide()
		return true
	var no := ship.cabin.fits_here(kind)
	if not no.is_empty():
		_hide()
		hands.prompt = no
		if Controls.tapped("reel"):
			hands._say(no)
		return true
	if Controls.tapped("turn"):
		_turns += 1
	_plan = plan(ship, kind, from, look, player.yaw - ship.rotation.y, _turns)
	_draw(ship, kind)
	if hands.prompt.is_empty():
		hands.prompt = _plan.why             # why it's red, as at home
	if Controls.tapped("reel"):
		player.swing()
		var why: String = _plan.why
		if why.is_empty():
			why = PieceItems.pay_with(kind, yard.buy.bind(ship.id, "room", Base.price(kind, 0), {"kind": kind, "slot": _plan.slot, "pos": _plan.pos, "yaw": _plan.yaw}))
			if why.is_empty() and player.held == "item":
				PieceItems.used_up(player, kind)
		if not why.is_empty():
			hands._say(why)
			Sfx.play("tick", -4.0, 0.6)
	return true


## Where a piece would go from this look, in the boat's space: slot, pos, yaw and why not.
static func plan(ship: Ship, kind: String, from: Vector3, look: Vector3, facing: float, turns := 0) -> Dictionary:
	var cabin := ship.cabin
	var out := {"slot": Vector3i(-1, -1, 0), "pos": Vector3.ZERO, "yaw": 0.0, "why": "Nowhere to put it"}
	if kind in Cabin.EDGES or kind in Cabin.TOPS:
		var top := kind in Cabin.TOPS
		var options: Array = []
		for slot: Vector3i in Cabin.all_slots(top):
			if cabin.slots.has(slot):
				continue
			var at := Cabin.cell_mid(slot) + Vector3.UP * (Cabin.TALL + 0.3) if top else Cabin.edge_mid(slot) + Vector3.UP * 1.0
			var to := at - from
			if to.length() > Cabin.REACH + 1.0:
				continue
			var angle := look.angle_to(to) if to.length() > 0.2 else 0.0
			if angle < 0.75:
				options.append([angle + to.length() * 0.03, slot])
		options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for i in mini(options.size(), 12):
			var why := cabin.why_not(kind, options[i][1], Vector3.ZERO, 0.0)
			if i == 0:
				out.slot = options[0][1]
				out.why = why
			if why.is_empty():
				out.slot = options[i][1]
				out.why = ""
				break
		return out
	if ShipWalls.hangs(kind):
		return ShipWalls.plan(cabin, kind, from, look)
	var info: Dictionary = Pieces.LIST[kind]
	var ground := cabin.plan.floor_y
	var at := Vector3.INF
	if look.y < -0.01:
		var t := (ground - from.y) / look.y
		if t > 0.0 and t < 6.0:
			at = from + look * t
	# Small things go on a table if we look at one.
	if info.get("small", false):
		var hit: Array = cabin.aimed(from, look, 6.0)
		var table: Cabin.Room = cabin.rooms.get(hit[0])
		if table != null and cabin.table_at(Vector3(0, Cabin.top_of(table), 0) + _flat(from + look * hit[1])) == table:
			at = from + look * hit[1]
			at.y = Cabin.top_of(table)
	if not at.is_finite():
		out.why = cabin.plan.words
		return out
	var pos := Vector3(snappedf(at.x, 0.25), at.y if at.y > ground + 0.05 else ground, snappedf(at.z, 0.25))
	if info.get("small", false):
		pos.x = snappedf(at.x, 0.1)
		pos.z = snappedf(at.z, 0.1)
	var yaw := wrapf(snappedf(facing + PI, PI / 4) + turns * PI / 4, -PI, PI)
	out.pos = pos
	out.yaw = yaw
	out.why = cabin.why_not(kind, out.slot, pos, yaw)
	if out.why.is_empty():
		return out
	for step: Vector2 in Builder.NUDGES:
		var p := pos + Vector3(step.x, 0, step.y) * 0.25
		if cabin.why_not(kind, out.slot, p, yaw).is_empty():
			out.pos = p
			out.why = ""
			break
	return out


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


static func _draw(ship: Ship, kind: String) -> void:
	if _ghost == null or not is_instance_valid(_ghost):
		_ghost = MeshInstance3D.new()
		_ghost.top_level = true
		_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var front := ShaderMaterial.new()
		front.shader = preload("res://shaders/ghost_depth.gdshader")
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://shaders/ghost.gdshader")
		skin.render_priority = 1
		front.next_pass = skin
		_ghost.material_override = front
		ship.yard.add_child(_ghost)
		_ghost_kind = ""
	if _ghost_kind != kind:
		_ghost_kind = kind
		_ghost.mesh = Pieces.sample(kind) if kind != "roof" else Pieces.roof(0)
	var skin: ShaderMaterial = (_ghost.material_override as ShaderMaterial).next_pass
	skin.set_shader_parameter("tone", Color(0.45, 1.0, 0.85) if _plan.why.is_empty() else Color(1.0, 0.4, 0.35))
	var local := Transform3D(Basis(Vector3.UP, _plan.yaw), _plan.pos)
	if kind in Cabin.EDGES:
		local = Transform3D(Basis(Vector3.UP, Cabin.edge_yaw(_plan.slot)) * Basis.from_scale(Cabin.EDGE_LOOK), Cabin.edge_mid(_plan.slot))
	elif kind in Cabin.TOPS:
		local = Transform3D(Basis.from_scale(Cabin.ROOF_LOOK), Cabin.cell_mid(_plan.slot) + Vector3.UP * Cabin.TALL)
	elif ShipWalls.hangs(kind):
		local = ShipWalls.stand(ship.cabin.plan, kind, _plan.pos, _plan.yaw)
	_ghost.global_transform = ship._body.global_transform * local
	_ghost.visible = _plan.get("seen", true) and (_plan.slot != Vector3i(-1, -1, 0) or not (kind in Cabin.EDGES or kind in Cabin.TOPS))


static func _hide() -> void:
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.visible = false


# ------------------------------------------------------------------ using things

static func _use(hands: Hands, ship: Ship, room: Cabin.Room) -> bool:
	var player := hands.player
	var yard := player.world.shipyard
	var go := Controls.tapped("interact")
	var d := room.data
	var info: Dictionary = Pieces.LIST[room.kind]
	if room.kind == CosyCorner.LIGHTS:
		return ShipLights.use(hands, ship, room, go)
	if GiftThings.has(room.kind) and GiftThings.use_aboard(hands, ship, room, go):
		return true
	match room.kind:
		"door":
			hands.prompt = "E  Close" if d.get("open", false) else "E  Open"
			if go:
				yard.order(ship.id, "cabin", {"piece": room.id, "what": "toggle"})
				Sfx.play("click", -9.0, 0.7)
		"chest", "parts_shelf":
			hands.prompt = "E  %s" % info.name
			if go:
				hands.wants_panel.emit("boat_chest", ship.id << 16 | room.id)
		"bed":
			hands.prompt = "E  Sleep" if Clock.is_night() else "E  Wake up here from now on"
			hands.prompt += "\n" + Cosy.line(Cosy.of_cabin(ship.cabin, room))
			if go:
				var nap := Clock.is_night()
				if nap:
					player.set_meta("willow_from", player.deck.at)
					player.set_meta("willow_bed", room.id)
					player.asleep = true
					player.deck.at = room.pos + Vector3.UP * 0.5
					player.deck.resting = true
					player.angler.cancel()
				yard.order(ship.id, "cabin", {"piece": room.id, "what": "sleep", "nap": nap})
		"plush":
			hands.prompt = "E  Hug"
			if go:
				Sfx.play("squeak", -4.0, randf_range(0.95, 1.1))
				hands._say("Soft")
		_:
			if Cabin.LIGHTS.has(room.kind):
				var on: bool = d.get("on", Cabin.LIGHTS[room.kind][4])
				hands.prompt = ("E  Let the fire go out" if on else "E  Light the fire") if room.kind in ["stove", "fireplace"] else ("E  Put out" if on else "E  Light")
				if go:
					yard.order(ship.id, "cabin", {"piece": room.id, "what": "toggle"})
					Sfx.play("click", -9.0, 0.9)
			elif info.has("seat"):
				hands.prompt = "E  Sit"
				if go and player.world.cafe.taken(ship, room):
					hands._say("Somebody is sitting there")
				elif go and GiftsAboard.why_full(player, ship, room):
					hands._say(GiftsAboard.why_full(player, ship, room))
				elif go:
					sit(player, ship, room)
			else:
				return false
	return true


static func sit(player: Player, ship: Ship, room: Cabin.Room) -> void:
	var deep: float = Homely.SEAT_IN.get(room.kind, RoomFurniture.SEAT_IN.get(room.kind, 0.0))
	player.set_meta("willow_from", player.deck.at)
	player.deck.at = room.pos + Vector3(0, float(Pieces.LIST[room.kind].seat) - 0.34, deep if deep > 0.0 else 0.02).rotated(Vector3.UP, room.yaw)
	player.deck.resting = true
	player.deck.landed = true
	player.sitting = true
	player.angler.cancel()
	var turned := room.kind in Homely.SEAT_IN or room.kind in RoomFurniture.SEAT_IN
	player.yaw = wrapf(ship.rotation.y + room.yaw + (PI if turned else 0.0), -PI, PI)


## Back on our feet where we were before.
static func stand(player: Player, ship: Ship) -> void:
	var back: Vector3 = player.get_meta("willow_from", player.deck.at)
	player.deck.resting = false
	player.sitting = false
	player.deck.at = Vector3(back.x, ship.deck_height(back), back.z)
	player.deck.landed = true


## A free spot on the boards beside a bed, in the boat's space.
static func beside(ship: Ship, bed: Cabin.Room) -> Vector3:
	var half := Base.size_of(bed.kind, bed.data) * 0.5
	for offset: Vector3 in [Vector3(half.x + 0.32, 0, 0), Vector3(-half.x - 0.32, 0, 0), Vector3(0, 0, half.z + 0.32), Vector3(0, 0, -half.z - 0.32)]:
		var at := bed.pos + offset.rotated(Vector3.UP, bed.yaw)
		if ship.cabin.plan.stands(at) and not ship.cabin._blocked(Vector2(at.x, at.z)):
			return Vector3(at.x, ship.deck_height(at), at.z)
	return Vector3(bed.pos.x, ship.deck_height(bed.pos), bed.pos.z)


## After a black out we're put by the boat: climb on and stand by the bed.
static func _wake_up(player: Player, ship: Ship, delta: float) -> void:
	if waking.is_empty():
		return
	var boat: Ship = player.world.shipyard.ships.get(waking[0])
	waking[2] -= delta
	if boat == null or waking[2] <= 0.0:
		waking = []
		return
	if ship == null:
		if fposmod(waking[2], 0.5) < delta:
			player.world.shipyard.order(boat.id, "board", {"by": "pool"})
		return
	if ship != boat or boat.cabin == null:
		waking = []
		return
	if player._ship_seat != boat.rider(player.id):
		return                           # the seat takes a frame to settle
	var bed: Cabin.Room = boat.cabin.rooms.get(waking[1])
	waking = []
	if bed == null:
		return
	player.deck.stand(beside(boat, bed), boat)
