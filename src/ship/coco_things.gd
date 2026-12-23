class_name CocoThings
extends Node
## Things aboard the Coconut that live: beds that grow, pots with flowers, and lamps and a
## music box that run on its sparks. Each is dressed as a piece of the base that isn't in the
## base, so the garden's own rules, hands and looks work for it as they are. Such a piece
## has a number below zero, made of the ship's and its own.

const BEDS := ["planter", GrowShelf.KIND]
const POTS := ["pot", "vase"]
const TICK := 0.5
const TAP := Vector3(-1.93, -0.34, 2.86)       # coconut water, from the white wall
const TAP_WATER := 12
const TAP_PIECE := 0                           # its number aboard. Furniture starts at 1

var yard: Shipyard
var _made := {}                                # ship id -> {room id -> Base.Piece}
var _taps := {}                                # ship id -> Base.Piece, for Waterworks
var _left := 0.0
var _look_left := 0.0


func _init(on: Shipyard) -> void:
	yard = on
	name = "Things"


func reset() -> void:
	_made.clear()
	_taps.clear()


static func lives(kind: String) -> bool:
	return kind in BEDS or kind in POTS or kind in CocoSparks.WORKS


static func number(ship: int, room: int) -> int:
	return -((ship << 16) | (room & 0xffff))


## The piece behind such a number, standing where it stands now. null when it's gone.
func piece(id: int) -> Base.Piece:
	var ship: Ship = yard.ships.get(-id >> 16)
	if id >= 0 or ship == null or not ship.has_room():
		return null
	var n := -id & 0xffff
	if n == TAP_PIECE:
		return _tap(ship)
	var p: Base.Piece = _made.get(ship.id, {}).get(n)
	if p != null:
		_stand(ship, p, ship.cabin.rooms.get(n))
	return p


static func _stand(ship: Ship, p: Base.Piece, room: Cabin.Room) -> void:
	if room == null:
		return
	p.pos = ship._body.global_transform * room.pos
	p.yaw = wrapf(ship.rotation.y + room.yaw, -PI, PI)
	p.cell = Pieces.cell_of(p.pos)


func _tap(ship: Ship) -> Base.Piece:
	var p: Base.Piece = _taps.get(ship.id)
	if p == null:
		p = Base.Piece.new()
		p.id = number(ship.id, TAP_PIECE)
		p.kind = "barrel"
		_taps[ship.id] = p
	p.data = {"water": TAP_WATER}
	p.pos = ship._body.global_transform * TAP - Vector3.UP * 0.65        # that's where a barrel is looked at
	return p


# ------------------------------------------------------------------ keeping up with the furniture

## Called by the cabin whenever what stands in it changed.
func refit(ship: Ship) -> void:
	var base := yard.world.base
	var mine: Dictionary = _made.get_or_add(ship.id, {})
	for n: int in mine.keys():
		var room: Cabin.Room = ship.cabin.rooms.get(n)
		if room == null or room.kind != (mine[n] as Base.Piece).kind:
			if is_instance_valid(mine[n].node):
				mine[n].node.queue_free()
			mine.erase(n)
	for room: Cabin.Room in ship.cabin.rooms.values():
		if not lives(room.kind):
			continue
		var p: Base.Piece = mine.get(room.id)
		if p == null:
			p = Base.Piece.new()
			p.id = number(ship.id, room.id)
			p.kind = room.kind
			p.data = room.data
			p.node = Node3D.new()
			p.node.transform = Transform3D(Basis(Vector3.UP, room.yaw), room.pos)
			ship.cabin._root.add_child(p.node)
			_stand(ship, p, room)
			mine[room.id] = p
			_furnish(base, p)
		p.data = room.data
		_stand(ship, p, room)
		_dress(p)
	_light(ship)


func _furnish(base: Base, p: Base.Piece) -> void:
	# What's solid about it the cabin knows already.
	var solid := StaticBody3D.new()
	if p.kind in BEDS:
		Garden.prepare(p.data)
		GardenLooks.setup(base, p, p.node)
	if p.kind == GrowShelf.KIND:
		GrowShelf.furnish(base, p, p.node, solid)
	elif SeaPower.PIECES.has(p.kind):
		SeaLooks.furnish(base, p, p.node, solid)
	else:
		PowerLooks.furnish(base, p, p.node)
	solid.free()


func _dress(p: Base.Piece) -> void:
	if p.kind in BEDS:
		Garden.prepare(p.data)
		GardenLooks.dress(yard.world.base, p)
	elif p.kind in POTS:
		yard.world.base._dress(p)


## The part of it the cabin draws together with the other furniture, or null.
static func still(kind: String) -> Mesh:
	return null if SeaPower.PIECES.has(kind) else Pieces.plain(kind)


# ------------------------------------------------------------------ light and music

## Does this one have sparks just now?
func served(p: Base.Piece) -> bool:
	var ship: Ship = yard.ships.get(-p.id >> 16)
	return ship != null and ship.jar > 0.0 and CocoSparks.on(p)


## Turns on what's switched on, while there are sparks. A room has only so many real lights.
func _light(ship: Ship) -> void:
	var lit := ship.cabin._lights.size()
	for p: Base.Piece in _made.get(ship.id, {}).values():
		if not p.kind in CocoSparks.WORKS:
			continue
		var runs := served(p)
		if p.parts.get("runs", null) != runs:
			p.parts["runs"] = runs
			PowerLooks.reading(p, Vector4i(0, 72 if runs else 0, 0, 0), yard.world.base.power.visual_time)
			GrowShelf.glow(yard.world.base, p)
		var light: OmniLight3D = p.parts.get("spark_light", p.parts.get("light", p.parts.get("grow_light")))
		if light != null and runs:
			lit += 1
			light.visible = lit <= Cabin.MOST_LIGHTS
	ship.cabin.more_lights = lit - ship.cabin._lights.size()


func _process(delta: float) -> void:
	_look_left -= delta
	if _look_left > 0.0 or _made.is_empty():
		return
	_look_left = 0.25
	var camera := get_viewport().get_camera_3d()
	for id: int in _made.keys():
		var ship: Ship = yard.ships.get(id)
		if ship == null:
			_made.erase(id)
			continue
		_light(ship)
		for p: Base.Piece in _made[id].values():
			if p.kind == "music_box":
				_stand(ship, p, ship.cabin.rooms.get(-p.id & 0xffff))
				PowerLooks.music(p, 0.8 if p.parts.get("runs", false) else 0.0, camera)


# ------------------------------------------------------------------ growing and using sparks, on the host

func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	_left -= delta
	if _left > 0.0:
		return
	_left += TICK
	for ship: Ship in yard.ships.values():
		if ship.has_room() and ship.berth != Ship.Berth.BUILDING:
			CocoSparks.run(ship, TICK, _made.get(ship.id, {}).values())


## With the beds at home, and through a night slept away. Called by the base.
func grow(seconds: float, tell_all: bool) -> void:
	var base := yard.world.base
	var growth := Rules.much("growth")
	for id: int in _made:
		var ship: Ship = yard.ships.get(id)
		if ship == null:
			continue
		for p: Base.Piece in _made[id].values():
			if p.kind in BEDS:
				_stand(ship, p, ship.cabin.rooms.get(-p.id & 0xffff))
				if Garden.advance(base, p, seconds, growth) or tell_all:
					tell(p)


## What changed about one of them, to everybody. A whole ship's card would be a lot for a leaf.
func tell(p: Base.Piece) -> void:
	var n := -p.id & 0xffff
	if n == TAP_PIECE:
		return
	for peer: int in yard._guests():
		_changed.rpc_id(peer, -p.id >> 16, n, p.data)
	_dress(p)


@rpc("authority", "reliable")
func _changed(id: int, n: int, data: Dictionary) -> void:
	var ship: Ship = yard.ships.get(id)
	var room: Cabin.Room = ship.cabin.rooms.get(n) if ship != null and ship.cabin != null else null
	var p: Base.Piece = _made.get(id, {}).get(n)
	if room == null or p == null:
		return
	room.data = data
	p.data = data
	_stand(ship, p, room)
	_dress(p)


## Somebody aboard wants something from one of them. Base sends us what comes with such a number.
func request(peer: int, id: int, who: Player, what: String, with: Dictionary) -> void:
	var base := yard.world.base
	var p := piece(id)
	var ship: Ship = yard.ships.get(-id >> 16)
	if ship == null or ship.rider(peer) < 0:
		p = null
	if what == "garden":
		var serial: Variant = with.get("serial")
		if serial is int and serial > 0:
			base._garden_reply.rpc_id(peer, serial, Garden.request(base, p, who, with) if p != null and p.kind in BEDS else "It's gone")
	elif what == "flower":
		_flower(peer, p, who, with)


func _flower(peer: int, p: Base.Piece, who: Player, with: Dictionary) -> void:
	var flower: Variant = with.get("flower", "")
	var paid: Variant = with.get("paid", {})
	var base := yard.world.base
	var bought: bool = flower is String and flower in Items.FLOWERS and paid is Dictionary and paid == {flower: 1}
	if p == null or who == null or not p.kind in POTS or who.eye().distance_to(p.pos) > Hands.ARM + 0.6 or flower is String and not flower.is_empty() and not bought:
		if bought:
			base._refund.rpc_id(peer, paid, "Move closer" if p != null else "It's gone")
		return
	if p.data.get("flower", "") in Items.FLOWERS:
		base._give.rpc_id(peer, {p.data.flower: 1})
	if bought:
		p.data["flower"] = flower
	else:
		p.data.erase("flower")
	tell(p)


# ------------------------------------------------------------------ our hands

## A plant is taller than its bed: looking at one counts as well. `hit` is what the cabin
## says we look at, [room, how far].
func nearer(who: Player, ship: Ship, hit: Array) -> Array:
	if _made.get(ship.id, {}).is_empty():
		return hit
	var eye := who.eye()
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + who.look_basis() * Vector3.FORWARD * WillowHands.ARM, Trees.PICK_LAYER)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	var seen := yard.get_world_3d().direct_space_state.intersect_ray(ray)
	if seen.is_empty() or not seen.collider.has_meta("garden_pick"):
		return hit
	var id: int = seen.collider.get_meta("piece", 0)
	var far: float = eye.distance_to(seen.position)
	if id >= 0 or -id >> 16 != ship.id or hit[0] > 0 and far > float(hit[1]):
		return hit
	return [-id & 0xffff, far, seen]


## E, the can, a hoe or a seed at one of them. True when it had the keys.
func use(h: Hands, ship: Ship, room: Cabin.Room, hit: Array) -> bool:
	var p := piece(number(ship.id, room.id))
	if p == null:
		return false
	var who := h.player
	var go := Controls.tapped("interact")
	var info: String = Pieces.LIST[p.kind].name
	if p.kind in BEDS:
		if hit.size() > 2:
			h.garden.aim(p, hit[2])
		else:
			h.garden.aim_at(p, who.eye() + who.look_basis() * Vector3.FORWARD * float(hit[1]))
		h.keys = h._held_keys()
		h.garden.use(p, go)
		return true
	if p.kind in POTS:
		h.prompt = "E  Flowers"
		if go:
			h.wants_panel.emit("vase", p.id)
		return true
	var running := CocoSparks.on(p)
	if p.kind == "music_box":
		h.prompt = "E  Stop music" if running else "E  Play music"
	else:
		h.prompt = "%s\nE  %s" % [info, "Turn off" if running else "Turn on"]
	if running and ship.jar <= 0.0:
		h.prompt += "\nNo sparks. Park on a warm spring"
	if go:
		yard.order(ship.id, "cabin", {"piece": room.id, "what": "toggle"})
		Sfx.play("click", -9.0, 0.9)
	return true


## The tap and the spark glass, when we look at them.
func spots(h: Hands, ship: Ship, from: Vector3, look: Vector3, closer: float) -> bool:
	var to := TAP - from
	if to.length() < 2.4 and to.length() < closer and to.normalized().dot(look) > 0.955:
		var p := _tap(ship)
		var works := yard.world.base.water
		var who := h.player
		var can := who.held == "can"
		var thirsty := Rules.much("thirst") > 0.0 and Save.drink < 92.0
		var action := ""
		h.prompt = "Coconut water"
		if can and who.can_salt and who.can_water > 0:
			h.prompt += "\nEmpty the salt water first"
		elif can and who.can_water < who.can_room():
			h.prompt += "\nLMB  Fill can"
			action = "draw" if Controls.tapped("reel") else ""
		elif can:
			h.prompt += "\nYour can is full"
		if thirsty:
			h.prompt += "\nE  Drink"
			action = "sip" if Controls.tapped("interact") else action
		elif not can:
			h.prompt += "\nHold a watering can to fill it"
		if action and works.can_use():
			works.ask(p.id, action, Vector3.ZERO, {})
		return true
	to = CocoSparks.GLASS - from
	if to.length() < minf(5.5, closer) and to.normalized().dot(look) > 0.985 - 0.03 * clampf(1.6 - to.length(), 0.0, 1.0):
		h.prompt = CocoSparks.words(ship)
		h.keys = CocoHands._keys(h, ship)
		return true
	return false
