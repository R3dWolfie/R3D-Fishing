extends "res://tests/trailer/shot.gd"
## One step too many with your own eyes, by the keys: paws up, in, up again, and a friend who laughs.

var stage := 0


func _init() -> void:
	seconds = 5.0
	still = 0.85
	part = 0.50
	eyes = true
	warm = 20


func build() -> void:
	s.bay(1)
	s.friend("fox", Vector3(1.0, 1.31, -55.6), -PI * 0.5 - 0.4)
	await s.own_eyes(Vector3(-0.6, 1.4, -53.0), Vector3(9.0, 0.6, -52.6))
	s.me().hold("can")


func play(t: float, _delta: float) -> void:
	var me: Player = s.me()
	if stage == 0 and t >= 0.2:
		stage = 1
		s.press("forward")
	if stage == 1 and me.swimming:
		stage = 2
		s.press("forward", false)
		s.press("up")
	if stage == 2 and t > 2.6:
		stage = 3
		s.let_go()
	if stage >= 2:
		var fox: Player = world.players[3]
		var to := (fox.global_position + Vector3.UP * 0.9 - me.eye()).normalized()
		me.yaw = lerp_angle(me.yaw, atan2(-to.x, -to.z), 0.05)
		me.pitch = lerpf(me.pitch, asin(to.y), 0.05)
