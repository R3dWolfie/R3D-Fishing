extends "res://tests/trailer/shot.gd"
## Faces: four friends on the pier. One waves, two clap, one laughs.


func _init() -> void:
	seconds = 5.0
	still = 1.6
	part = 0.50
	warm = 30
	path = [[0.0, Vector3(1.0, 2.35, -60.2), Vector3(0.0, 2.05, -56.0), 42.0], [5.0, Vector3(-0.6, 2.30, -59.9), Vector3(0.0, 2.05, -56.0), 42.0]]


func build() -> void:
	s.bay(1)
	s.friend("otter", Vector3(-1.35, 1.31, -56.1), -0.18)
	s.friend("sheep", Vector3(-0.45, 1.31, -55.7), -0.05)
	s.friend("fox", Vector3(0.45, 1.31, -55.9), 0.06)
	s.friend("dragon", Vector3(1.35, 1.31, -55.6), 0.16)


func play(t: float, _delta: float) -> void:
	if is_equal_approx(t, 0.6):
		s.gesture(world.players[2], Gestures.WAVE)
	for i in 3:
		if is_equal_approx(t, 1.0 + i * 0.8):
			s.gesture(world.players[4], Gestures.CLAP)
		if is_equal_approx(t, 1.2 + i * 0.8):
			s.gesture(world.players[5], Gestures.CLAP)
	if is_equal_approx(t, 1.9):
		CritterMoods.of(world.players[3]._critter).laugh(1.8)
