class_name Surprise
extends Node3D
## One day that is different. Everybody has this node while it's on. `state` is what everybody knows
## and only the host changes it, with share(). What moves by itself comes from the world's clock.
##
## The host asks: fits(), first(), tick(), asked(), paid(). Every screen: changed(), draw(),
## happened(), hands().
##
##   state.folk    slot -> {who, plan, look}: the people who are there because of it. Everybody can
##                 be talked to, and says words().

const REACH := 3.4

var all: Surprises
var world: World
var day := 0
var state := {}
var actors := {}                   # slot -> NeighbourActor
var voices := {}                   # slot -> Speech, for those with a body of their own
var _turns := {}                   # host: slot -> how often they've been talked to


func _init() -> void:
	process_priority = 10


func _process(delta: float) -> void:
	if not Net.dedicated:
		pose(delta)


## Host: is this a day for it? Season, weather, and what the world has.
static func fits(_world: World, _on: int) -> bool:
	return true


## Host: how it begins.
func first() -> Dictionary:
	return {}


## Host, four times a second.
func tick(_delta: float) -> void:
	pass


## Host: somebody did something. Where they stand has to be checked here.
func asked(_peer: int, _p: Player, _what: String, _arg: Variant) -> void:
	pass


## Host: the same with something out of their pack. False gives it back to them.
func paid(_peer: int, _p: Player, _item: String, _count: int, _what: String, _arg: Variant) -> bool:
	return false


## Part of the day when the last of it has gone.
func until() -> float:
	return Surprises.ENDS


func changed(keys: Array) -> void:
	if "folk" in keys:
		_dress_folk()


func happened(_what: String, _arg: Variant) -> void:
	pass


func draw(_delta: float) -> void:
	pass


## After the people have been moved and before their bodies are: what they do with their paws.
func pose(_delta: float) -> void:
	pass


func hands(h: Hands, _delta: float) -> bool:
	return talk(h)


## Taken away, and everything it changed is as it was.
func leave() -> void:
	pass


## What this one says the nth time.
func words(_slot: String, _turn: int, _peer: int) -> String:
	return ""


# ------------------------------------------------------------------ people

## Host: somebody who isn't busy elsewhere, one of these if possible.
func somebody(liked: Array) -> String:
	var here: Dictionary = world.bay.folk._taken()
	for who: String in state.get("folk", {}).values().map(func(one: Dictionary) -> String: return one.who):
		here[who] = true
	for who: String in liked + CafePeople.TRAVELLERS.keys():
		if not here.has(who):
			return who
	return liked[0]


## Host: somebody stands there, facing that way. They've been there a while if nobody was looking,
## else they come walking.
func stand(slot: String, who: String, at: Vector3, face: Vector3, job := NeighbourPose.WAIT) -> void:
	var plan := {}
	if not world.bay.folk.unseen(at):
		var from := world.bay.folk._way_in()
		var trail := world.neighbours.walk.route(from, at) if from.is_finite() else {}
		if not trail.is_empty():
			plan = NeighbourPose.make(trail, job, 0, face)
	put(slot, who, plan if not plan.is_empty() else NeighbourPose.still(at, job, 0, face))


func put(slot: String, who: String, plan: Dictionary) -> void:
	var folk: Dictionary = state.get("folk", {}).duplicate()
	folk[slot] = {"who": who, "plan": plan}
	state["folk"] = folk
	if all.node == self:
		all.share({"folk": folk})


## Host: walks over there, and does that.
func walk(slot: String, to: Vector3, face: Vector3, job := NeighbourPose.WAIT, pace := NeighbourWalk.SPEED) -> bool:
	var one: Dictionary = state.get("folk", {}).get(slot, {})
	if one.is_empty():
		return false
	var trail := world.neighbours.walk.route(NeighbourPose.read(one.plan).at, to)
	if trail.is_empty():
		return false
	put(slot, one.who, NeighbourPose.make(trail, job, 0, face, pace))
	return true


## Host: they go home, and are gone when they get there or when nobody looks.
func go_home(slot: String) -> void:
	var one: Dictionary = state.get("folk", {}).get(slot, {})
	if one.is_empty() or one.get("going", false):
		return
	for by: Vector2 in BayFolk.FROM:
		var to := world.neighbours.walk.stand(NeighbourRoom.cell_at(Vector3(by.x, world.terrain.height(by.x, by.y) + 0.1, by.y)))
		if to.is_finite() and walk(slot, to, Vector3.BACK):
			break
	state.folk[slot]["going"] = true


## Host, now and then: those who went home and are out of sight.
func tidy_folk() -> void:
	for slot: String in state.get("folk", {}).keys():
		var one: Dictionary = state.folk[slot]
		if one.get("going", false) and (NeighbourPose.finished(one.plan) or NeighbourPose.elapsed(one.plan) > 3.0 and world.bay.folk.unseen(NeighbourPose.read(one.plan).at)):
			var folk: Dictionary = state.folk.duplicate()
			folk.erase(slot)
			all.share({"folk": folk})


func _dress_folk() -> void:
	if Net.dedicated:
		return
	var folk: Dictionary = state.get("folk", {})
	for slot: String in actors.keys():
		if not folk.has(slot) or actors[slot].who != folk[slot].who:
			actors[slot].queue_free()
			actors.erase(slot)
	for slot: String in folk:
		var actor: NeighbourActor = actors.get(slot)
		if actor == null:
			actor = NeighbourActor.new()
			actor.who = folk[slot].who
			actor.look = outfit(slot, folk[slot].who)
			actor.world = world
			actor.plan = folk[slot].plan
			actor.luggage = false
			actor.position = NeighbourPose.read(actor.plan).at
			add_child(actor)
			actors[slot] = actor
		actor.plan = folk[slot].plan


## Somebody with a face of their own can have other clothes for today.
func outfit(_slot: String, who: String) -> Dictionary:
	return CafePeople.look(who)


func title(slot: String) -> String:
	return CafePeople.name_of(state.folk[slot].who)


## Everybody who is there can be talked to.
func talk(h: Hands) -> bool:
	for slot: String in actors:
		var actor: NeighbourActor = actors[slot]
		if actor.critter == null or not state.get("folk", {}).has(slot):
			continue
		if world.isles.looks_at(h.player, actor.position, 0.9 if actor.critter.sitting else NeighbourTalk.TALL, REACH + 0.8, NeighbourLead.ABOUT, false):
			h.prompt = "E  Talk to %s" % title(slot)
			h.keys = ""
			if Controls.tapped("interact"):
				all.ask("talk", slot)
			return true
	return false


## Host: one more word with somebody. Call it from asked().
func answer(peer: int, p: Player, slot: Variant) -> void:
	if slot is not String or not state.get("folk", {}).has(slot):
		return
	if not close(p, NeighbourPose.read(state.folk[slot].plan).at, REACH + 2.0):
		return
	var turn := int(_turns.get(slot, 0))
	_turns[slot] = turn + 1
	var line := words(slot, turn, peer)
	if line:
		say(slot, line)


func say(slot: String, line: String) -> void:
	all.happen("say", [slot, line])


func speak(slot: String, line: String) -> void:
	var ear := get_viewport().get_camera_3d()
	if Net.dedicated or ear == null:
		return
	if actors.has(slot):
		if ear.global_position.distance_squared_to(actors[slot].position) < 16.0 ** 2:
			actors[slot].speak(line)
	elif voices.has(slot):
		var speech: Speech = voices[slot]
		if speech.critter.is_visible_in_tree() and ear.global_position.distance_squared_to(speech.critter.global_position) < 18.0 ** 2:
			speech.say(line, speech.critter.look, -14.0)


## A body of our own that somebody can speak with: on a raft, up a tree.
func body(slot: String, look: Dictionary, on: Node3D) -> Critter:
	var one := Critter.new()
	one.look = look
	one.scale = Vector3.ONE * 0.83
	one.world_animation = true
	one.animation_offset = float(hash(slot) % 97) * 0.1
	on.add_child(one)
	var speech := Speech.new()
	speech.compact = true
	speech.head = one.head
	speech.critter = one
	one.add_child(speech)
	voices[slot] = speech
	return one


# ------------------------------------------------------------------ small things everybody needs

## Looking at that spot? Then this is what the screen says.
func offer(h: Hands, at: Vector3, line: String, reach := REACH, angle := 0.9) -> bool:
	if not world.isles.aimed(h.player, at, reach, angle, false):
		return false
	h.prompt = line
	h.keys = ""
	return true


## Host: near enough to have done that, with some room for the way it came.
func close(p: Player, at: Vector3, reach := REACH + 1.6) -> bool:
	return world.isles.player_pos(p).distance_to(at) < reach


## Everybody near turns their head to where something happens.
static func look_there(at_: Vector3, seconds := 2.0, reach := 12.0) -> void:
	const LIFE := "res://src/player/critter_life.gd"
	if not Net.dedicated and ResourceLoader.exists(LIFE):
		(load(LIFE) as GDScript).call("look_there", at_, seconds, reach)


## What a body carries hangs on the joint that gives with every step.
static func bearer(c: Critter) -> Node3D:
	var joint: Variant = c.get("sway")
	return joint if joint is Node3D else c


static func mesh(on: Node3D, shape: Mesh, at := Vector3.ZERO, far := 90.0, mat: Material = null) -> MeshInstance3D:
	var one := MeshInstance3D.new()
	one.mesh = shape
	one.material_override = mat if mat != null else Critter.felt()
	one.position = at
	Settings.draw_until(one, far)
	on.add_child(one)
	return one


## The seconds of the world's clock at this part of today.
func at(part: float) -> float:
	return (day - 1 + part) * Clock.DAY


func crowd() -> int:
	return maxi(1, world.players.size())


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, world.terrain.height(x, z), z)


## Is the pier bare here? Lamps and flat things don't count.
static func pier_free(in_world: World, z: float, reach := 1.0) -> bool:
	return in_world.bay.free_spot(Vector3(0, Scenery.DECK + 0.4, z), reach)


## Nobody's boat lies within that much of it.
static func no_ship(in_world: World, spot: Vector3, reach: float) -> bool:
	return in_world.shipyard.ships.values().all(func(ship: Ship) -> bool: return ship.berth == Ship.Berth.HELD or StockSpots._flat(ship.global_position, spot) > reach)


## Nothing solid within that much of it, whoever put it there.
static func clear(in_world: World, spot: Vector3, reach: float) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = reach
	var ask_ := PhysicsShapeQueryParameters3D.new()
	ask_.shape = ball
	ask_.transform.origin = spot
	ask_.collision_mask = World.SOLID
	return in_world.get_world_3d().direct_space_state.intersect_shape(ask_, 1).is_empty()


## The longest piece of the pier between these two where something small gets along at each of these
## sides without a wall in the way or a step higher than that. One point every half metre, on what
## there is to stand on at the first of the sides. People build on their piers.
static func lane(in_world: World, sides: Array, from_z: float, to_z: float, step: float) -> PackedVector3Array:
	var space := in_world.get_world_3d().direct_space_state
	var ray := func(a: Vector3, b: Vector3) -> Dictionary: return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, World.SOLID))
	var best := PackedVector3Array()
	var now := PackedVector3Array()
	var last: Array = []
	var n := maxi(1, ceili(absf(to_z - from_z) * 2.0))
	for i in n + 1:
		var tops: Array = []
		for side: float in sides:
			var top := Vector3(side, Scenery.DECK + 1.4, lerpf(from_z, to_z, i / float(n)))
			var hit: Dictionary = ray.call(top, top + Vector3.DOWN * 3.0)
			if not hit.is_empty():
				tops.append(hit.position)
		if tops.size() < sides.size():
			now.clear()
			continue
		for k in tops.size():
			if not now.is_empty() and (absf(tops[k].y - last[k].y) > step or not (ray.call(last[k] + Vector3.UP * 0.35, tops[k] + Vector3.UP * 0.35) as Dictionary).is_empty()):
				now.clear()
		now.append(tops[0])
		last = tops
		if now.size() > best.size():
			best = now.duplicate()
	return best


## Somebody who isn't anybody else in the game: an animal, its colours and clothes.
static func dressed(some: Dictionary) -> Dictionary:
	var out := Wardrobe.of_animal(some.animal)
	out.merge(some, true)
	return Wardrobe.tidy(out)


## Deep enough there, with nothing built on it, no dock and nothing moored within this much of it.
static func open_sea(in_world: World, spot: Vector3, reach: float, deep := 1.4) -> bool:
	if in_world.terrain.height(spot.x, spot.z) > -deep:
		return false
	for x: float in [-reach, 0.0, reach]:
		for z: float in [-reach, 0.0, reach]:
			var c := NeighbourRoom.cell_at(Vector3(spot.x + x, 0.8, spot.z + z))
			if in_world.base.slots.has(Base.key(c, 0)) or in_world.base.slots.has(Base.key(c, 1)):
				return false
			if absf(spot.x + x) < Scenery.PIER_HALF + 0.3 and spot.z + z > Scenery.PIER_END - 0.3 and spot.z + z < Scenery.PIER_START:
				return false
	for p: Base.Piece in in_world.base.pieces.values():
		if ShipDock.is_dock(p.kind) and StockSpots._flat(p.at(), spot) < reach + 7.0:
			return false
	if not no_ship(in_world, spot, reach + 3.0):
		return false
	var moored := in_world.bay.moored_at()
	return not moored.is_finite() or StockSpots._flat(moored, spot) > reach + 2.6
