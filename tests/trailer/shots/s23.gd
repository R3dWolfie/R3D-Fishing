extends "res://tests/trailer/shot.gd"
## From the roof of the house into the sea, head over heels.

const Home := preload("res://tests/trailer/home.gd")
var at := Vector3(9.0, 6.35, -46.4)
var vel := Vector3.ZERO
var under := false


func _init() -> void:
	seconds = 5.0
	still = 1.25
	part = 0.50
	warm = 40
	path = [[0.0, Vector3(4.6, 3.0, -64.0), Vector3(9.0, 4.3, -52.0), 50.0], [1.6, Vector3(4.6, 2.9, -63.6), Vector3(9.0, 2.6, -53.5), 50.0], [5.0, Vector3(4.8, 2.4, -63.0), Vector3(8.6, 1.1, -55.0), 48.0]]


func build() -> void:
	Home.grow(base, Home.count())
	s.friend("otter", at, 0.0)
	s.friend("fox", Vector3(6.0, 1.31, -51.3), 0.0)
	s.friend("sheep", Vector3(11.5, 1.31, -51.3), 0.0)


func play(t: float, delta: float) -> void:
	var p: Player = world.players[2]
	var top := Ocean.height(at.x, at.z)
	if t > 0.5 and not under:
		if vel == Vector3.ZERO:
			vel = Vector3(0, Player.JUMP, -Player.RUN)
		vel.y -= Player.GRAVITY * delta
		if top - at.y > 1.1:
			under = true
	elif under:
		vel = vel.lerp(Vector3(-0.5, (top - at.y - 1.0) * 3.0, 0), 1.0 - exp(-3.5 * delta))
	at += vel * delta
	if roundi(t * 60.0) % 3 == 0:
		p.net_position = at
		p.swimming = under
		if under:
			p.yaw = lerp_angle(p.yaw, 0.6, 0.1)
