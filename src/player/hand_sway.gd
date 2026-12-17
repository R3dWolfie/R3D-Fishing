class_name HandSway
extends RefCounted
## First-person motion stays off the player's aim and physics body.

class Spring:
	var value := Vector3.ZERO
	var speed := Vector3.ZERO

	func step(target: Vector3, delta: float, rate: float, drag: float) -> Vector3:
		# Closed form of an underdamped spring, including its velocity.
		var off := value - target
		var decay := rate * drag
		var beat := rate * sqrt(1.0 - drag * drag)
		var c := cos(beat * delta)
		var s := sin(beat * delta)
		var fade := exp(-decay * delta)
		var wave := (speed + off * decay) / beat
		value = target + (off * c + wave * s) * fade
		speed = (speed * c - (off * beat + wave * decay) * s) * fade
		return value

	func clear() -> void:
		value = Vector3.ZERO
		speed = Vector3.ZERO


var offset := Spring.new()
var tilt := Spring.new()
var view := Spring.new()
var rod_nod := 0.0
var turn := Vector2.ZERO
var _time := 0.0
var _stride := 0.0
var _look := Vector2.INF


func clear() -> void:
	offset.clear()
	tilt.clear()
	view.clear()
	rod_nod = 0.0
	turn = Vector2.ZERO
	_look = Vector2.INF


func land(speed: float) -> void:
	var kick := clampf(speed, 0.0, 12.0)
	offset.speed.y -= kick * 0.19
	tilt.speed.x -= kick * 0.26
	view.speed.y -= kick * 0.045


func step(delta: float, look: Vector2, velocity: Vector3, grounded: bool, wet: bool) -> void:
	turn = Vector2.ZERO
	if _look != Vector2.INF:
		turn = Vector2(angle_difference(_look.x, look.x), look.y - _look.y)
	_look = look
	var midpoint := _time + delta * 0.5
	_time += delta
	var travel := Vector2(velocity.x, velocity.z).length()
	var pace := clampf(travel / 6.0, 0.0, 1.35) if grounded and not wet else 0.0
	var advance := travel * delta * 1.55 if pace > 0.015 else 0.0
	var phase := _stride + advance * 0.5
	_stride = fposmod(_stride + advance, TAU)
	var step_x := sin(phase) * pace
	var step_y := sin(phase * 2.0) * pace
	var breath := sin(midpoint * 1.9)
	var float_by := Vector3.ZERO
	if wet:
		float_by = Vector3(sin(midpoint * 1.3) * 0.031, cos(midpoint * 1.7) * 0.029, sin(midpoint * 1.9) * 0.016)
		float_by -= velocity.limit_length(5.0) * 0.006
	var hand_at := Vector3(step_x * 0.048, step_y * 0.025 + breath * 0.008, -step_y * 0.013)
	offset.step(hand_at + float_by, delta, 23.0, 0.70)
	var lean := -velocity.x * 0.006
	var hand_tilt := Vector3(step_y * 0.044 + breath * 0.012, 0.0, lean + step_x * 0.063)
	hand_tilt += Vector3(-float_by.y, float_by.x, float_by.x) * 1.3
	tilt.step(hand_tilt, delta, 22.0, 0.69)
	view.step(Vector3(step_x * 0.004, step_y * 0.010, lean * 0.082 + step_x * 0.006), delta, 19.0, 0.84)
	# A turn gives the springs an impulse based on angle, even for a flick in one frame.
	offset.speed += Vector3(turn.x * 0.013, -turn.y * 0.012, 0.0) * (23.0 * 23.0)
	tilt.speed += Vector3(-turn.y * 0.031, -turn.x * 0.033, -turn.x * 0.020) * (22.0 * 22.0)
	view.speed.z -= turn.x * 0.00164 * (19.0 * 19.0)
	rod_nod = step_y * 0.070
