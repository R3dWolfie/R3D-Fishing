extends "res://tests/trailer/shot.gd"
## One step too many: the dragon walks off the pier, the others laugh, it comes up and shakes its head.

const EDGE := 1.5
const PACE := 4.6
var at := Vector3(-1.3, 1.31, -54.0)
var vel := Vector3.ZERO
var under := false


func _init() -> void:
	seconds = 5.5
	still = 1.0
	part = 0.50
	warm = 40
	path = [[0.0, Vector3(7.4, 1.8, -58.8), Vector3(2.0, 1.25, -54.2), 44.0], [5.5, Vector3(7.0, 1.6, -58.6), Vector3(2.5, 0.85, -54.4), 44.0]]


func build() -> void:
	s.bay(1)
	s.friend("dragon", at, -PI * 0.5)
	s.friend("fox", Vector3(0.75, 1.31, -55.7), -PI * 0.5 - 0.2)
	s.friend("sheep", Vector3(0.85, 1.31, -52.4), -PI * 0.5 + 0.3)


## A walker with the game's own numbers, told to everybody twenty times a second like a real one.
func play(t: float, delta: float) -> void:
	var p: Player = world.players[4]
	var top := Ocean.height(at.x, at.z)
	if not under:
		vel.x = PACE
		if at.x < EDGE + 0.25:
			vel.y = 0.0
		else:
			vel.y -= Player.GRAVITY * delta
		if top - at.y > 1.1:
			under = true
	else:
		vel = vel.lerp(Vector3(-0.2, (top - at.y - 1.0) * 3.0, 0), 1.0 - exp(-3.5 * delta))
	at += vel * delta
	if roundi(t * 60.0) % 3 == 0:
		p.net_position = at
		p.swimming = under
		if under:
			p.yaw = lerp_angle(p.yaw, -PI * 0.27, 0.10)
		for id in [3, 5]:
			world.players[id].yaw = lerp_angle(world.players[id].yaw, s.toward(world.players[id].global_position, at), 0.3)
			world.players[id].pitch = -0.25 if at.x > EDGE else 0.0
