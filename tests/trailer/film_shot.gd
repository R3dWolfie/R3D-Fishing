extends "res://tests/trailer/shot.gd"
## What the film needs more than a still: somebody who runs, trips and carries, and a camera that is
## carried by somebody too, with water on its glass. The camera follows `aim` like a head turns.

const Lens := preload("res://tests/trailer/lens.gd")

## The game poses who listens, leans or sits late in a frame. What a shot puts in here comes later.
class Last:
	extends Node
	var calls: Array[Callable] = []

	func _init() -> void:
		process_priority = 200
		add_to_group("trailer")

	func _process(_delta: float) -> void:
		for each in calls:
			if each.is_valid():
				each.call()


var at := Vector3.ZERO           # where the camera wants to be, and what it wants to see
var aim := Vector3.ZERO
var zoom := 58.0
var quick := 9.0                 # how fast it gets there
var turns := 11.0                # and how fast it turns
var hand := 1.0                  # how unsteady it's held
var tilt := 0.0                  # the head on one side
var lens := Lens.new()
var _at := Vector3.INF
var _aim := Vector3.INF
var _zoom := 58.0
var _tilt := 0.0
var _bump := Vector3.ZERO
var _speed := Vector3.ZERO
var _t := 0.0


func _init() -> void:
	warm = 6
	runs_up = 24


func build() -> void:
	s.add_child(lens)


## Moves somebody to `to` this frame, exactly, with legs that go as fast as it takes. The players of
## others trail behind what they're told, so they're told a little more.
func go(p: Player, to: Vector3, yaw: float, back := 0.0) -> void:
	var trail := 1.0 - exp(-14.0 / 60.0)
	if p.global_position.distance_to(to) > 1.6:          # a cut, not a step
		p.global_position = to
	p.net_position = p.global_position + (to - p.global_position) / trail
	p.yaw = yaw
	p.rotation.y = yaw
	p._critter.rotation.x = back
	p._critter.moods = CritterMoods.of(p._critter)


## Between keys [[second, value], ...], smooth at each of them.
static func key(t: float, keys: Array) -> Variant:
	if t <= float(keys[0][0]):
		return keys[0][1]
	for i in keys.size() - 1:
		if t < float(keys[i + 1][0]):
			var k := smoothstep(float(keys[i][0]), float(keys[i + 1][0]), t)
			return lerp(keys[i][1], keys[i + 1][1], k)
	return keys[-1][1]


## The same without slowing down in between.
static func run(t: float, keys: Array) -> Variant:
	if t <= float(keys[0][0]):
		return keys[0][1]
	for i in keys.size() - 1:
		if t < float(keys[i + 1][0]):
			return lerp(keys[i][1], keys[i + 1][1], inverse_lerp(float(keys[i][0]), float(keys[i + 1][0]), t))
	return keys[-1][1]


## True in the one frame that second falls into.
static func now(t: float, second: float) -> bool:
	return t >= second - 0.0001 and t < second + 1.0 / 60.0 - 0.0001


## A knock the camera feels: which way, in metres a second.
func bump(by: Vector3) -> void:
	_speed += by


## Jumps there at once, for the first frame and after a whip.
func cut() -> void:
	_at = at
	_aim = aim
	_zoom = zoom
	_tilt = tilt


func look(t: float) -> Array:
	var d := 1.0 / 60.0
	_t = t
	if not _at.is_finite():
		cut()
	_at = _at.lerp(at, 1.0 - exp(-quick * d))
	_aim = _aim.lerp(aim, 1.0 - exp(-turns * d))
	_zoom = lerpf(_zoom, zoom, 1.0 - exp(-8.0 * d))
	_tilt = lerpf(_tilt, tilt, 1.0 - exp(-7.0 * d))
	# A knock swings out and dies away.
	_speed += (-_bump * 260.0 - _speed * 15.0) * d
	_bump += _speed * d
	var sway := Vector3(sin(t * 2.3) + 0.5 * sin(t * 5.1 + 1.0), sin(t * 2.9 + 2.0) + 0.4 * sin(t * 6.7), sin(t * 1.9 + 4.0)) * 0.022 * hand
	var shake := Vector3(sin(t * 3.7 + 1.0), sin(t * 4.3), sin(t * 3.1 + 2.0)) * 0.030 * hand
	return [_at + sway + _bump, _aim + shake + _bump * 1.6, _zoom, _tilt + 0.012 * hand * sin(t * 2.1 + 0.5) + _bump.x * 0.10]


## A fish in somebody's arms, as big as it really is.
func fish(on: Node3D, id: String, weight := -1.0) -> MeshInstance3D:
	var kind := FishDB.ids().find(id)
	var row := FishDB.get_species(kind)
	var node := MeshInstance3D.new()
	node.mesh = FishMesh.get_mesh(kind)
	node.material_override = FishLook.wild(true)
	on.add_child(node)
	node.add_to_group("trailer")
	FishMesh.animate(node, kind)
	node.scale = Vector3.ONE * float(row.length) * FishDB.scale_of(kind, row.weight.y if weight < 0.0 else weight)
	return node


func who(id: int) -> Player:
	return world.players[id]


func moods(p: Player) -> CritterMoods:
	return CritterMoods.of(p._critter)


## A burst of bubbles under water.
func puff(at_: Vector3) -> void:
	if _t <= 0.0:                     # not in the run-up, or there are twenty of them
		return
	base.reef.ways.life.puff(at_)


## Leads one of the silver shoals: `way` says where its head is at a second of this shot.
func shoal(n: int, long: float, way: Callable) -> void:
	var silver: Node = world.sealife.get("silver")
	if silver == null:
		print("NOTE  no silver shoals here")
		return
	var starts := Clock.now
	silver.bodies[n].long = long
	silver.bodies[n].lead = func(t: float) -> Vector3: return way.call(t - starts)
