extends "res://tests/trailer/shot.gd"
## Test view, not in the film: the sun through a whole day, five looks a second, seen from the pier.


func _init() -> void:
	seconds = 6.0
	still = 0.0
	part = 0.02
	warm = 20


func build() -> void:
	s.bay(1)


func play(t: float, _delta: float) -> void:
	Clock.now = Clock.DAY * (day + lerpf(-0.012, 0.72, t / 5.0))


func look(t: float) -> Array:
	var from := Vector3(0.0, 3.0, -63.0)
	var to := world.mood.disc._look.get_shader_parameter("to_sun") as Vector3 if t > 0.0 else Vector3(0, 0.1, -1)
	if to == null or to.length() < 0.5:
		to = Vector3(0, 0.1, -1)
	return [from, from + Vector3(to.x, 0.0, to.z).normalized() * 20.0 + Vector3.UP * (4.0 + 16.0 * maxf(to.y, 0.0)), 62.0]
