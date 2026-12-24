class_name AfloatView
extends RefCounted
## Draws what's special about a restaurant on the Willow: the awning and its lanterns, the bell,
## guests climbing over the side, and their boats. A boat that waits is tied on behind her like
## a duckling and follows when she sails: worked out here from where she is, nothing is sent.

const ROPE := 1.35                 # from the stern to the first boat, and between two
const HALF := {true: 1.55, false: 2.42}        # of a small boat and a big one, bow to middle
const AROUND := Vector2(3.35, 6.0) # boats go round this much of her
const DRIFTS := 1.25               # metres a second an empty boat moves on its rope while she lies still
const GLOWS := 8                   # lanterns that shine back from the water

var view: CafeView
var _decks := {}                   # ship id -> {root, state, ...}
var _tows := {}                    # boat id -> {at, way, from}
var _slow := 0.0
var _rang := {}                    # ship id -> when somebody last climbed aboard
var _shining := false


func reset() -> void:
	for tow: Dictionary in _tows.values():
		if is_instance_valid(tow.get("rope")):
			tow.rope.queue_free()
	for row: Dictionary in _decks.values():
		if is_instance_valid(row.root):
			row.root.queue_free()
	_decks.clear()
	_tows.clear()
	_rang.clear()


func forget(boat: int) -> void:
	if _tows.has(boat) and is_instance_valid(_tows[boat].get("rope")):
		_tows[boat].rope.queue_free()
	_tows.erase(boat)


# ------------------------------------------------------------------ on deck

## Everything of the restaurant that leans and turns with the ship hangs under this.
func deck_of(ship: Ship) -> Node3D:
	var row: Dictionary = _decks.get(ship.id, {})
	if row.is_empty() or not is_instance_valid(row.root):
		var root := Node3D.new()
		root.name = "Restaurant"
		ship._body.add_child(root)
		row = {"root": root, "state": "", "parts": []}
		_decks[ship.id] = row
	return row.root


## Somebody is on deck, or in a boat that's nobody's deck.
func stand(actor: NeighbourActor, v: Dictionary) -> void:
	var ship: Ship = view.cafe.world.shipyard.ships.get(v.get("on", 0))
	var on_deck: bool = ship != null and not v.phase in ["aboard", "homeward"]
	var place: Node3D = deck_of(ship) if on_deck else view
	if actor.get_parent() != place:
		if on_deck and not actor._shown.is_finite():
			actor.reparent(place, false)               # we've only just heard of them, and they're aboard already
			actor.position = NeighbourPose.read(v.plan).at
		else:
			actor.reparent(place, true)
			actor._shown = actor.position
		if on_deck and v.phase in ["walking", "seating"]:
			_rang[ship.id] = Clock.now
			Sfx.play_at("cafe_bell", ship.global_position + Vector3.UP * 2.0, -12.0, 1.18, 34.0)
	actor.deck = place if on_deck else null


## Paws up on the ropes while they climb over the side.
func climbing(actor: NeighbourActor, v: Dictionary) -> void:
	var climbs: Array = v.plan.get("climbs", [])
	if climbs.is_empty():
		return
	var t := NeighbourPose.elapsed(v.plan)
	if t < float(climbs[0]) or t > float(climbs[1]) - 0.25:
		return
	var c := actor.critter
	var beat := sin(Clock.now * 7.0)
	c.wave = Vector2(0.95 + 0.35 * beat, -0.12)
	c.working = 1.55 - 0.45 * beat
	c.head.rotation.x = 0.16


func pieces(id: int) -> Array:
	var ship := view.cafe.afloat.ship_of(id)
	var out: Array = []
	if ship == null or ship.cabin == null:
		return out
	for room: Cabin.Room in ship.cabin.rooms.values():
		if room.kind in [CafeData.SIGN, CafeData.BOARD, CafeData.PASS, CafeData.TANK]:
			var p := ship.yard.things.piece(CocoThings.number(ship.id, room.id))
			if p != null and p.node != null:
				out.append(p)
	return out


func small_near(place: int, at: Vector3) -> bool:
	var ship := view.cafe.afloat.ship_of(place)
	for room: Cabin.Room in ship.cabin.rooms.values() if ship != null else []:
		if Cabin.free_piece(room.kind) and Pieces.LIST[room.kind].get("small", false) and room.pos.distance_squared_to(at) < 0.24 ** 2:
			return true
	return false


# ------------------------------------------------------------------ every frame

func run(cam: Camera3D, delta: float) -> void:
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.25
		_dress_ships(cam.global_position)
		_islanders()
	for id: int in _tows.keys():
		var row: Dictionary = view.cafe.boats.get(id, {})
		if not row.is_empty() and view._boats.has(id):
			_place_boat(id, row, view._boats[id], delta)
	for id: int in _decks:
		var row: Dictionary = _decks[id]
		if row.has("bell") and is_instance_valid(row.bell):
			var since := Clock.now - float(_rang.get(id, -100.0))
			row.bell.rotation.z = 0.05 * sin(Clock.now * 1.7) + (0.75 * exp(-since * 1.1) * sin(since * 11.0) if since >= 0.0 and since < 6.0 else 0.0)
		if row.has("cloth") and is_instance_valid(row.cloth):
			# Whoever steers sees through it, as through a roof.
			var clear: float = (view.cafe.world.shipyard.ships[id] as Ship).cabin.see_through()
			for part: MeshInstance3D in [row.cloth, row.wire]:
				if part.transparency != clear:
					part.transparency = clear


## The awning and all that hangs from it, built again only when a roof, a wall or the paint changed.
func _dress_ships(eye: Vector3) -> void:
	var shining: Array = []
	for ship: Ship in view.cafe.world.shipyard.ships.values():
		if ship.cabin == null or ship.has_room():
			continue
		var open := ship.cabin.sign_id > 0 and ship.berth != Ship.Berth.BUILDING
		if not open and not _decks.has(ship.id):
			continue
		var root := deck_of(ship)
		var row: Dictionary = _decks[ship.id]
		var s := view.cafe.afloat.deck_on(ship)
		var state := "%s %d %s %s" % [open, ship.cabin.awning, AfloatLooks.dye(ship).to_html(), s.gates.map(func(g: Dictionary) -> String: return "%s%.2f" % [g.id, g.land.z])]
		if row.state != state:
			row.state = state
			for part: Node in row.parts:
				part.queue_free()
			row.parts.clear()
			for key: String in ["bell", "cloth", "wire", "lamps", "glow"]:
				row.erase(key)
			if open:
				_put_up(root, row, ship, s)
		if not open:
			continue
		var place: Dictionary = view.cafe.places.get(CocoThings.number(ship.id, ship.cabin.sign_id), {})
		var lit: bool = place.get("open", false)
		row.glow.set_instance_shader_parameter("lamp", Vector4(1.0 if lit else 0.35, ship.id % 89, 0.0, 0.0))
		row.cloth.set_instance_shader_parameter("lit", 1.0 if lit else 0.25)
		var dusk := 1.0 - smoothstep(-0.10, 0.12, Clock.sun())
		for lamp: OmniLight3D in row.lamps:
			lamp.visible = dusk > 0.03 and lit and ship.global_position.distance_squared_to(eye) < 70.0 ** 2
			lamp.light_energy = 1.25 * dusk
		if lit and dusk > 0.03 and ship.berth in [Ship.Berth.FREE, Ship.Berth.HELD]:
			shining.append([ship.global_position.distance_squared_to(eye), ship, dusk])
	_shine_back(shining)


func _put_up(root: Node3D, row: Dictionary, ship: Ship, s: CafeDeck) -> void:
	var bits := ship.cabin.awning
	var cloth := view._drawn(root, AfloatLooks.awning(bits, AfloatLooks.dye(ship)), _cloth_skin())
	cloth.extra_cull_margin = 0.2
	var frame := view._drawn(root, AfloatLooks.frame(bits, s.gates))
	var hung := AfloatLooks.lamps(bits)
	var wire := view._drawn(root, hung[0])
	var glow := view._drawn(root, hung[1], GiftThings.glow_skin())
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	row.merge({"cloth": cloth, "wire": wire, "glow": glow, "lamps": []}, true)
	row.parts = [cloth, frame, wire, glow]
	for part: MeshInstance3D in [cloth, frame, wire, glow]:
		Settings.draw_until(part, 190.0)            # it should make you want to row over from the beach
	for z: float in [-1.2, 1.5]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, AfloatLooks.EDGE - 0.32, z)
		lamp.light_color = Color("ffc583")
		lamp.omni_range = 5.6
		lamp.omni_attenuation = 1.2
		lamp.shadow_enabled = false
		root.add_child(lamp)
		row.lamps.append(lamp)
		row.parts.append(lamp)
	for gate: Dictionary in s.gates:
		if gate.id != "bow":
			var bell := view._drawn(root, AfloatLooks.bell())
			bell.position = AfloatLooks.bell_at(bits, gate)
			row["bell"] = bell
			row.parts.append(bell)
			break


static var _cloth: ShaderMaterial


static func _cloth_skin() -> ShaderMaterial:
	if _cloth == null:
		_cloth = ShaderMaterial.new()
		_cloth.shader = preload("res://shaders/awning.gdshader")
	return _cloth


## The lanterns of the nearest open deck shine back from the water: shaders/lantern_glints.gdshaderinc.
func _shine_back(near: Array) -> void:
	var mat := view.cafe.world.ocean.mat
	if near.is_empty():
		if _shining:
			_shining = false
			mat.set_shader_parameter("lantern_glow", 0.0)
		return
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var ship: Ship = near[0][1]
	var spots := PackedVector3Array()
	for at: Vector3 in AfloatLooks.lanterns(ship.cabin.awning).slice(-GLOWS):
		spots.append(ship.global_transform * at)
	while spots.size() < GLOWS:
		spots.append(spots[0])
	_shining = true
	mat.set_shader_parameter("lanterns", spots)
	mat.set_shader_parameter("lantern_glow", near[0][2])


## Whoever eats on board isn't at home on their island as well.
func _islanders() -> void:
	for site: IsleSite in view.cafe.world.isles.sites.values():
		var who: String = IsleStories.PEOPLE[site.index].id
		site.actor.dining = view.cafe.visits.values().any(func(v: Dictionary) -> bool: return v.who == who and v.has("on"))


# ------------------------------------------------------------------ the boats

func boat(id: int, row: Dictionary, had: Node3D) -> Node3D:
	if had == null:
		had = Node3D.new()
		view.add_child(had)
		if row.small:
			view._drawn(had, NeighbourLooks.prop("boat").mesh)
			for side: float in [-1.0, 1.0]:
				var oar := view._drawn(had, NeighbourLooks.prop("oar").mesh)
				oar.name = "Oar%d" % int(side > 0.0)
			view._drawn(had, AfloatLooks.boat_lamp_stick())
			view._drawn(had, AfloatLooks.boat_lamp(), GiftThings.glow_skin()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			view._drawn(had, CafeLooks.party_boat())
		for part: Node in had.get_children():
			Settings.draw_until(part, 120.0)
	if not _tows.has(id):
		var rope := view._drawn(view, AfloatLooks.cord(), Scenery.moving(Scenery.Motion.ROPE))
		rope.extra_cull_margin = 0.6
		rope.hide()
		_tows[id] = {"at": Vector2.INF, "way": Vector2.UP, "rope": rope, "phase": ""}
	if _tows[id].phase != row.phase:
		_tows[id].phase = row.phase
		_tows[id]["from"] = _tows[id].at
		_tows[id]["since"] = Clock.now
	return had


func _place_boat(id: int, row: Dictionary, root: Node3D, delta: float) -> void:
	var ship: Ship = view.cafe.world.shipyard.ships.get(row.on)
	var tow: Dictionary = _tows[id]
	if ship == null:
		return
	var deck := ship.get_global_transform_interpolated()
	var pose := NeighbourPose.read(row.plan)
	var at := Vector2.ZERO
	var way: Vector2 = tow.way
	var waits := false
	match String(row.phase):
		"parked":
			waits = true
			_follow(id, row, tow, ship, deck, delta)
			at = tow.at
			way = tow.way
		"back":
			# From behind the ship to her side, round the stern.
			var part := clampf((Clock.now - float(tow.since)) / (CafeAfloat.LEAVES * 0.92), 0.0, 1.0)
			var dock := _flat(deck * (row.way.dock as Vector3))
			var from: Vector2 = tow.from if (tow.from as Vector2).is_finite() else dock
			at = from.lerp(dock, smoothstep(0.0, 1.0, part))
			at = _round(at, deck)
			at = at.lerp(dock, smoothstep(0.86, 1.0, part))
			var gate_way := _flat((deck.basis * (pose.face as Vector3)).normalized())
			way = gate_way if part > 0.7 or at.distance_to(tow.at) < 0.004 else (at - (tow.at as Vector2)).normalized()
			tow.at = at
		_:
			var here: Vector3 = pose.at
			var face: Vector3 = pose.face
			if row.plan.has("on"):
				here = deck * here
				face = deck.basis * face
			at = _flat(here)
			way = _flat(face).normalized()
			tow.at = at
	var turn := 1.0 - exp(-(2.6 if row.phase != "parked" else 5.0) * delta)
	tow.way = (tow.way as Vector2).slerp(way, turn) if absf((tow.way as Vector2).angle_to(way)) < 3.0 else (tow.way as Vector2).rotated(0.05)
	var world := view.cafe.world
	var high := maxf(Ocean.height(at.x, at.y), world.terrain.height(at.x, at.y) + 0.10) + (0.14 if row.small else 0.16)
	root.position = Vector3(at.x, high, at.y)
	root.rotation = Vector3(sin(Clock.now * 1.3 + id) * 0.03, atan2(-tow.way.x, -tow.way.y), sin(Clock.now * 1.7 + id) * 0.045)
	if row.small:
		_oars(root, row.phase in ["in", "out"] and pose.moving)
	_rope(id, row, tow, ship, deck, waits, root)


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


## Out of the way of her hull, whichever side is nearer.
func _round(at: Vector2, deck: Transform3D) -> Vector2:
	var local := deck.affine_inverse() * Vector3(at.x, deck.origin.y, at.y)
	var p := Vector2(local.x, local.z) / AROUND
	if p.length() >= 1.0:
		return at
	p = (p.normalized() if p.length() > 0.02 else Vector2(1, 0)) * AROUND
	return _flat(deck * Vector3(p.x, 0, p.y))


## Behind the ship, one after the other. While she lies still they drift into line, on the way they
## are pulled along by the rope, so they swing out in a bend like anything on a rope does.
func _follow(id: int, row: Dictionary, tow: Dictionary, ship: Ship, deck: Transform3D, delta: float) -> void:
	var ahead := _ahead_of(id, row, deck, ship)
	var hook: Vector2 = ahead[0]
	var reach: float = ROPE + HALF[bool(row.small)]
	var docked := ship.berth in [Ship.Berth.HELD, Ship.Berth.RISING]
	var line := _flat(deck.basis * (Vector3.FORWARD if docked else Vector3.BACK)).normalized()
	if not (tow.at as Vector2).is_finite():
		tow.at = hook + line * reach
	var at: Vector2 = tow.at
	var gap := at - hook
	if ship.motion.length() > 0.45 and not docked:
		if gap.length() > reach:
			at = hook + gap.normalized() * lerpf(gap.length(), reach, 1.0 - exp(-4.0 * delta))
	else:
		at = at.move_toward(hook + line * reach, (DRIFTS if at.distance_to(hook + line * reach) < 9.0 else 3.0) * delta)
	at = _round(at, deck)
	var to := hook - at
	tow.at = at
	if to.length() > 0.3:
		tow.way = (tow.way as Vector2).slerp(to.normalized(), 1.0 - exp(-1.6 * delta)) if absf((tow.way as Vector2).angle_to(to)) < 3.0 else (tow.way as Vector2).rotated(0.04)


## What this boat is tied to: the stern of the one before it, or of the ship. At a dock the stern is
## against the jetty, so there they lie ahead of the bow.
func _ahead_of(id: int, row: Dictionary, deck: Transform3D, ship: Ship) -> Array:
	var best := -1
	var before := 0
	for other: int in view.cafe.boats:
		var b: Dictionary = view.cafe.boats[other]
		if other != id and int(b.get("on", 0)) == ship.id and b.phase == "parked" and int(b.slot) < int(row.slot) and int(b.slot) > best and _tows.has(other) and (_tows[other].at as Vector2).is_finite():
			best = b.slot
			before = other
	if before > 0:
		var t: Dictionary = _tows[before]
		return [(t.at as Vector2) - (t.way as Vector2) * float(HALF[bool(view.cafe.boats[before].small)]), before]
	var docked := ship.berth in [Ship.Berth.HELD, Ship.Berth.RISING]
	return [_flat(deck * (Vector3(0, 0, -4.0) if docked else Vector3(0, 0, 4.75))), 0]


func _rope(id: int, row: Dictionary, tow: Dictionary, ship: Ship, deck: Transform3D, waits: bool, root: Node3D) -> void:
	var rope: MeshInstance3D = tow.rope
	rope.visible = waits or row.phase == "moored"
	if not rope.visible:
		return
	var from := root.position + Vector3(tow.way.x, 0, tow.way.y) * float(HALF[bool(row.small)]) + Vector3.UP * (0.70 if row.small else 0.78)        # round the rim at its bow
	var to := deck * Vector3(0, 0.62, 4.42)
	if not waits:
		var side := signf((row.way.dock as Vector3).x)
		var z: float = (row.way.dock as Vector3).z - 1.5
		to = deck * (Vector3(side * WillowModel.half(z), WillowModel.edge_height(z), z) if side != 0.0 else Vector3(-1.1, 1.0, -3.4))
	else:
		var ahead := _ahead_of(id, row, deck, ship)
		if int(ahead[1]) > 0:
			var before: Node3D = view._boats[ahead[1]]
			to = Vector3(ahead[0].x, before.position.y + 0.50, ahead[0].y)
		elif ship.berth in [Ship.Berth.HELD, Ship.Berth.RISING]:
			to = deck * Vector3(0, 0.85, -3.78)
	var reach := to - from
	if reach.length() < 0.1:
		rope.hide()
		return
	rope.global_transform = Transform3D(Basis.looking_at(reach).scaled_local(Vector3(1, 1, reach.length())), from)
	rope.set_instance_shader_parameter("rope_slack", clampf(0.34 - reach.length() * 0.10, 0.03, 0.26))


func _oars(root: Node3D, rows: bool) -> void:
	for i in 2:
		var oar: Node3D = root.get_node("Oar%d" % i)
		var side := -1.0 if i == 0 else 1.0
		if rows:
			oar.position = Vector3(side * 0.63, 0.46, -0.18)
			oar.rotation = Vector3(0.25 + cos(Clock.now * 3.25) * 0.29, side * (1.39 + sin(Clock.now * 3.25) * 0.47), 0)
		else:
			oar.position = Vector3(side * 0.34, 0.56, -0.55)
			oar.rotation = Vector3(0.0, side * -0.10, 0)


## Sat in the boat, and rowing it when they came alone.
func ride(actor: NeighbourActor, v: Dictionary) -> void:
	var root: Node3D = view._boats[v.boat]
	var row: Dictionary = view.cafe.boats.get(v.boat, {})
	if row.is_empty():
		return
	if not row.small:
		view._ride(actor, v)
		return
	actor.global_transform = root.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.32, 0.02))
	actor._shown = actor.position
	actor._boat.hide()
	var c := actor.critter
	c.sitting = true
	c.pace = 0.0
	c.position.y = 0.0
	var pulls: bool = row.phase in ["in", "out"] and not NeighbourPose.finished(row.plan)
	c.working = 0.35 + 0.44 * sin(Clock.now * 3.25) if pulls else 0.1
	c.wave = Vector2(c.working * 0.62, -0.21) if pulls else Vector2(0.5 + 0.3 * sin(Clock.now * 5.0), 0.4)
