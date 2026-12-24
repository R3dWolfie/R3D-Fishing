extends "res://tests/trailer/shot.gd"
## Quiet: two on the back of the old turtle, the sun goes down in front of them.

const SUN := Vector3(-0.875, 0, -0.485)      # where it goes down at this hour
var c: Crumpet
var spots: Array[Vector3] = []
var sun := Vector3.FORWARD                   # the same in the turtle's own space


func _init() -> void:
	seconds = 6.0
	still = 3.0
	day = 8.0
	part = 0.648


func build() -> void:
	# Somebody steered it here this afternoon, it rests where they left it.
	c = world.crumpet
	c.set_physics_process(false)
	c._stand_at(Vector3(-36, 0, -84), atan2(-SUN.x, -SUN.z))
	await s._pass(0.5)
	sun = (c.global_basis.inverse() * SUN).normalized()
	print("NOTE  Crumpet at ", c.global_position, " turned ", c.global_rotation.y, " sun over ", sun)
	var aside := sun.cross(Vector3.UP)
	for x: float in [0.45, -0.45]:
		var at := Vector3(-1.5, 0, 1.2) + aside * x
		spots.append(Vector3(at.x, CrumpetWalk.height(at.x, at.z) - CrumpetWalk.SIT, at.z))
	s.friend("otter", Vector3(0, 2, 0))
	s.friend("sheep", Vector3(0, 2, 0))
	play(0.0, 0.0)
	world.together.sweet._tied([Sweet.LEAN, 2, 5, Clock.now - 5.0, -1.0, 0.0, Vector3.ZERO, false])


func play(_t: float, _delta: float) -> void:
	for i in 2:
		var p: Player = world.players[[2, 5][i]]
		var pose := c.deck_pose(spots[i], true)
		p.sitting = true
		p.net_position = pose.origin
		p.global_position = pose.origin
		p.yaw = atan2(-SUN.x, -SUN.z)


func look(t: float) -> Array:
	var mid := (spots[0] + spots[1]) * 0.5
	var from := mid - sun * (4.2 - 0.12 * t) + Vector3.UP * 1.36 - sun.cross(Vector3.UP) * 0.15
	return [c.global_transform * from, c.global_transform * (mid + sun * 4.0 + Vector3.UP * 1.35 + sun.cross(Vector3.UP) * 0.25), 48.0]
