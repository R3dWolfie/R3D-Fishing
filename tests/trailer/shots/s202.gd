extends "res://tests/trailer/toys_shot.gd"
## The snail showers the tomatoes. Hazel's feet, too.


func _init() -> void:
	super()
	seconds = 6.5
	still = 1.8
	part = 0.14
	runs_up = 40
	warm = 60


func build() -> void:
	super()
	await farm(["tomato", "tomato", "", "tomato", "carrot", "tomato"], [0.8, 0.9, 0.0, 0.9, 0.8, 0.7], 500.0, 0.45)
	var hazel := act("fox", ground(1.55, -2.1), s.toward(ground(1.55, -2.1), snail.pos))
	hazel.eyes = snail.pos + Vector3.UP * 0.5
	on(0.3, job.bind(snail, 3))
	hazel.when(1.2, func() -> void:
		hazel.eyes = func() -> Vector3: return hazel.at + Basis(Vector3.UP, hazel.yaw) * Vector3(0, 0.0, -0.5)
		hazel.moods().oops = true)
	hazel.when(1.3, func() -> void: hazel.jump(2.3))
	hazel.when(2.3, func() -> void:
		hazel.moods().oops = false
		hazel.eyes = snail.pos + Vector3.UP * 0.7)
	hazel.when(2.6, func() -> void: hazel.moods().laugh(2.0))


func play(t: float, delta: float) -> void:
	super(t, delta)
	at = ground(-1.55 + 0.1 * t, -3.35, 1.15)
	aim = ground(0.55, -1.3, 0.55)
	zoom = 46.0
	hand = 0.5
