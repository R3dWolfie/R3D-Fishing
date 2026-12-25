class_name FishTrick
extends RefCounted
## The one thing only this kind of fish does on the line. You see it coming, your hands have the
## answer to it, and it ends by itself if you don't find it. The angler's own computer plays it
## inside FishFight and tells the host the stage, a number and a place. The host keeps them on the
## fish, and TrickView shows them to everybody. The thirteen of the bay are in bay_tricks.gd.

enum Stage { OFF, TELL, ON, GOOD, BAD }

var kind := ""
var stage := Stage.OFF
var age := 0.0                   # seconds in this stage
var amount := 0.0                # how much of it: air in the ball, temper, the knot
var spot := Vector3.ZERO         # a second place, for the ones that need two
var news := 0                    # goes up with every new stage
var turns := 1                   # how many times it still does it in this fight
var side := 1.0
var relaxed := false
var cost := 1.0                  # an old one has more breath than one trick can take
var extra := 0.0                 # what it adds to the load while the fight goes on beside it
var along := 0.0                 # and how much faster it lets itself be wound in meanwhile
var floats := 0.0                # and up, metres a second
var tow := Vector3.ZERO          # and to a place of its own choice
var jolt := 0.0                  # a tug to feel in the rod; the angler takes it from here
var words := ""                  # what to do about it, in a few words
var angler: Angler               # null when a test plays it without a world

# This moment, from FishFight.step.
var at := Vector3.ZERO
var goal := Vector3.ZERO
var aim := Vector3.FORWARD
var away := Vector3.FORWARD
var bottom := -20.0
var top := 0.0
var reeling := false
var raising := false
var tug := false                 # the rod went up just now
var can_jump := true

var _edge := 0.0                 # how far out the sea begins that the angler can see
var _edge_for := Vector3.INF
var _next_at := 0.86             # how tired it is when it does it
var _rng := RandomNumberGenerator.new()


func begin(id: int, size: float, setting: int) -> void:
	_rng.seed = id * 7411 + 5
	side = -1.0 if _rng.randf() < 0.5 else 1.0
	relaxed = setting == 0
	turns = 2 if size > 0.55 and twice() else 1


## Is this one worth doing twice on a big one?
func twice() -> bool:
	return false


## Can it do it here and now?
func ready(_f: FishFight) -> bool:
	return true


## One moment of it: where the fish is now, or null when the usual fight goes on.
func play(_f: FishFight, _delta: float) -> Variant:
	return null


## In the air, where water and sea floor have no say.
func flies() -> bool:
	return false


func step(f: FishFight, delta: float) -> Variant:
	if stage == Stage.OFF:
		if turns <= 0 or f.elapsed < 1.1 or f.stamina > _next_at or f.move == FishFight.Move.JUMP or not ready(f):
			return null
		turns -= 1
		go(Stage.TELL)
		f.rest(1.0)
	age += delta
	return play(f, delta)


func go(next: Stage) -> void:
	stage = next
	age = 0.0
	news += 1


## Done. It has cost the fish this much of its breath, and for so many seconds it's too dizzy to pull.
func over(f: FishFight, breath: float, dizzy := 0.0) -> void:
	go(Stage.OFF)
	amount = 0.0
	f.stamina = maxf(0.0, f.stamina - breath * cost)
	_next_at = f.stamina * 0.55
	f.rest(maxf(1.0, dizzy))
	f.dizzy = dizzy


## Whoever holds the rod, or where the line comes in when there is no world.
func holder() -> Vector3:
	return angler.player.global_position if angler != null else goal


## So far out in front, where you can see its face, at the top of the water.
func in_front(far: float) -> Vector3:
	var p := holder() + bearing() * far
	return Vector3(p.x, top, p.z)


## Standing on a pier you don't see the water at its foot. How far out it begins, looking over there.
static func sea_from(p: Player, way: Vector3, level: float) -> float:
	var here := p.global_position
	var high := here.y - level
	if high < 0.25 or p.boat() != null or not p.is_inside_tree():
		return 0.0
	var space := p.get_world_3d().direct_space_state
	var planks := 0.0
	for i in range(1, 15):
		var at_ := here + way * i * 0.45
		var ray := PhysicsRayQueryParameters3D.create(at_ + Vector3.UP * 0.5, at_ - Vector3.UP * 0.7, World.SOLID, [p.get_rid()])
		if space.intersect_ray(ray).is_empty():
			break
		planks = i * 0.45
	return minf(planks * (high + Player.EYE) / Player.EYE, 9.0)


func over_the_edge() -> float:
	if angler == null:
		return 0.0
	var mark := holder() + bearing() * 3.0
	if not _edge_for.is_finite() or _edge_for.distance_squared_to(mark) > 0.2:
		_edge_for = mark
		_edge = sea_from(angler.player, bearing(), top)
	return _edge


## So far out in front, but never behind the edge of what the angler stands on.
func in_sight(far: float, half: float) -> float:
	return maxf(far, over_the_edge() + half)


## One step on its way up and over to that place, quicker from further off.
func comes(far: float, delta: float) -> Vector3:
	# An old one makes itself room for it, the others take it from where they are.
	var there := in_front(far if cost < 1.0 else minf(far, maxf(distance(), 4.0)))
	return at.move_toward(there, maxf(12.0, at.distance_to(there) * 2.6) * delta)


## On its way up to the light, wherever it was. A deep one that's nearly done doesn't wait for the last metres.
func near_top(f: FishFight) -> bool:
	return can_jump and (at.y > top - 13.0 or f.stamina < 0.42)


## Which way the fish is from the angler, flat, and how far.
func bearing() -> Vector3:
	var to := at - holder()
	to.y = 0.0
	return to.normalized() if to.length_squared() > 0.01 else away


func distance() -> float:
	return Vector2(at.x - holder().x, at.z - holder().z).length()


## How many radians beside the fish the angler looks, to its right above zero.
func looks_past(where := at) -> float:
	var to := where - holder()
	return wrapf(atan2(-to.x, -to.z) - atan2(-aim.x, -aim.z), -PI, PI)


## The same in metres, over there where the fish is.
func looks_beside() -> float:
	return tan(clampf(looks_past(), -1.2, 1.2)) * distance()


## Open water on the other side of the angler, for a way right over or past them. INF if there is none.
func beyond(far: float) -> Vector3:
	var from := holder()
	var back := -bearing()
	if angler == null:
		return from + back * far
	var world := angler.player.world
	for more: float in [0.0, 2.0, 4.0, -1.5]:
		for turn: float in [0.0, 0.3, -0.3, 0.6, -0.6, 0.95, -0.95]:
			var p := from + back.rotated(Vector3.UP, turn) * (far + more)
			var level := Ocean.height(p.x, p.z)
			if world.terrain.height(p.x, p.z) > level - 1.5 or world.base.water_level(Vector3(p.x, level - 0.4, p.z)) < level - 0.3:
				continue
			var fall := PhysicsRayQueryParameters3D.create(Vector3(p.x, from.y + 6.0, p.z), Vector3(p.x, level + 0.1, p.z), World.SOLID)
			var over_ := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 5.0, Vector3(p.x, from.y + 4.0, p.z), World.SOLID)
			var space := angler.player.get_world_3d().direct_space_state
			if space.intersect_ray(fall).is_empty() and space.intersect_ray(over_).is_empty():
				return Vector3(p.x, level - 0.3, p.z)
	return Vector3.INF


## Nothing over the angler's head: no roof, no leaves.
func open_sky() -> bool:
	if angler == null:
		return true
	var p := angler.player
	var up := PhysicsRayQueryParameters3D.create(p.eye(), p.eye() + Vector3.UP * 7.0, World.SOLID, [p.get_rid()])
	return p.get_world_3d().direct_space_state.intersect_ray(up).is_empty()
