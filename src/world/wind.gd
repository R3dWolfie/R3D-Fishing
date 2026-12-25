class_name Wind
extends Node
## Wind uses world time. Footprints in the grass are local and fade by themselves.

const FRONT := Vector2(0.819152, -0.573576)
const FRONT_SPEED := 8.0
const STEPS_SIDE := 64
const STEP_CELL := 0.8
const STEPS_REACH := 24.0

var now := 0.0
var air := Vector4.ZERO
var _menu_time := 0.0
var _steps_time := 0.0
var _steps_left := 0.0
var _previous := {}
var _steps := Image.create_empty(STEPS_SIDE, STEPS_SIDE, false, Image.FORMAT_RGBAF)
var _steps_tex: ImageTexture


static func weather(at: float, day_length: float) -> Vector4:
	var phase := fposmod(at / day_length, 1.0)
	var strength := 0.24 + 0.39 * smoothstep(0.01, 0.17, phase)
	strength += 0.27 * smoothstep(0.27, 0.43, phase)
	strength -= 0.648 * smoothstep(0.57, 0.81, phase)
	strength *= Seasons.wind_boost(at, day_length)
	var forward := Vector2(0.88 + 0.10 * sin(at * 0.017), -0.52 + 0.29 * sin(at * 0.017) + 0.15 * cos(at * 0.031)).normalized()
	return Vector4(forward.x, forward.y, strength, at)


static func _ramp_area(phase: float, start: float, stop: float) -> float:
	var rise := clampf((phase - start) / (stop - start), 0.0, 1.0)
	return (stop - start) * rise * rise * rise * (1.0 - rise * 0.5) + maxf(phase - stop, 0.0)


static func _turns(phase: float) -> float:
	return 0.24 * phase + 0.39 * _ramp_area(phase, 0.01, 0.17) + 0.27 * _ramp_area(phase, 0.27, 0.43) - 0.648 * _ramp_area(phase, 0.57, 0.81)


static func rotor(time: float, day_length: float) -> float:
	# Integrate the daily wind so a change in speed never jumps the blades.
	var day := time / day_length
	var distance := (_turns(1.0) * floorf(day) + _turns(fposmod(day, 1.0))) * day_length
	return fposmod(distance * 2.15, TAU)


## Keep the spatial part in step with wind.gdshaderinc.
static func gust(at: Vector2, time: float) -> float:
	var phase := time - FRONT.dot(at) / FRONT_SPEED
	return smoothstep(0.16, 0.91, 0.65 * sin(phase * 0.48) + 0.35 * sin(phase * 0.77 + 1.7))


static func exposure(height: float) -> float:
	return 1.0 + 0.23 * (1.0 - smoothstep(2.0, 8.0, height)) + 0.26 * smoothstep(9.0, 25.0, height)


static func sample(at: Vector3, field: Vector4, sheltered := false, wet := false) -> Vector2:
	if sheltered or wet:
		return Vector2.ZERO
	var push := gust(Vector2(at.x, at.z), field.w)
	return Vector2(field.x, field.y) * (field.z * (0.68 + 1.20 * push) * exposure(at.y))


static func clouds(time: float) -> Vector2:
	# The integral of the prevailing wind keeps clouds from sliding back and forth.
	var a := (1.0 - cos(time * 0.017)) / 0.017
	return Vector2(0.88 * time + 0.10 * a, -0.52 * time + 0.29 * a + 0.15 * sin(time * 0.031) / 0.031) * 1.6


func advance(delta: float, center: Vector3, players: Dictionary) -> void:
	_menu_time = 0.0 if Net.active else _menu_time + delta
	now = Clock.now + _menu_time
	air = Great.stir(weather(now, Clock.DAY))
	air.z *= (1.0 - CalmPatch.near) * (1.0 - CalmPatch.windless)            # none where the sea lies still
	RenderingServer.global_shader_parameter_set("wind", air)
	RenderingServer.global_shader_parameter_set("wind_clouds", clouds(now).posmod(1940.0))
	RenderingServer.global_shader_parameter_set("wind_rotor", rotor(now, Clock.DAY))
	_steps_time += delta
	RenderingServer.global_shader_parameter_set("wind_steps_time", _steps_time)
	_steps_left -= delta
	if _steps_tex == null:
		_steps.fill(Color(0, 0, 0, -10))
		_steps_tex = ImageTexture.create_from_image(_steps)
		RenderingServer.global_shader_parameter_set("wind_steps", _steps_tex)
	if _steps_left > 0.0:
		return
	_steps_left = 0.05
	var seen := {}
	var changed := false
	for p: Player in players.values():
		var at := p.global_position
		if p.swimming or p.asleep or p.sitting or not at.is_finite() or at.distance_squared_to(center) > STEPS_REACH * STEPS_REACH:
			continue
		seen[p.id] = at
		var before: Vector3 = _previous.get(p.id, at)
		var walked := Vector2(at.x - before.x, at.z - before.z).length()
		if walked < 0.015 or walked > 2.0 or absf(at.y - before.y) > 0.45:
			continue
		_stamp(at)
		changed = true
	_previous = seen
	if changed:
		_steps_tex.update(_steps)


func _stamp(at: Vector3) -> void:
	var spot := Vector2(at.x, at.z) / STEP_CELL
	var cell := Vector2i(spot.floor())
	for z in range(cell.y - 1, cell.y + 2):
		for x in range(cell.x - 1, cell.x + 2):
			var pixel := Vector2i(x & (STEPS_SIDE - 1), z & (STEPS_SIDE - 1))
			var mid := Vector2(x + 0.5, z + 0.5) * STEP_CELL
			var old := _steps.get_pixelv(pixel)
			var distance := mid.distance_to(Vector2(at.x, at.z))
			if absf(old.a - _steps_time) < 0.002 and mid.distance_squared_to(Vector2(old.r, old.b)) < distance * distance:
				continue
			_steps.set_pixelv(pixel, Color(at.x, at.y, at.z, _steps_time))
