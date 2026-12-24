class_name GreatFlight
extends GreatMotion
## The ride, in seconds from when she lifts everybody off: up in one wide turn round home and out
## to the south, a moment of quiet up there with the whole map lying below, down again and low over the bay, under
## her own body, past the lighthouse, and back to the pier. The times are the music's.

const LAST := 68.0
const HANG := 30.0
const DOWN := 36.0
const SKIM := 42.0
const COIL := 48.0
const LIGHT := 54.0
const SPLASH := 57.2                 # she's in the sea again, up to her chin
const LAND := 64.0

const WAY := [Vector3(-30, 9, -118), Vector3(-29, 20, -117), Vector3(-22, 40, -112), Vector3(0, 60, -102), Vector3(40, 74, -84), Vector3(86, 84, -44), Vector3(114, 92, 10), Vector3(112, 102, 76), Vector3(72, 116, 136), Vector3(0, 134, 166),
	Vector3(-90, 156, 160), Vector3(-165, 182, 105), Vector3(-205, 210, 15), Vector3(-190, 240, -90), Vector3(-120, 268, -175), Vector3(30, 292, -205), Vector3(170, 314, -130), Vector3(250, 331, 40), Vector3(258, 344, 230), Vector3(165, 352, 385), Vector3(48, 356, 455),
	Vector3(-6, 357, 440), Vector3(-20, 356, 405), Vector3(-22, 352, 360), Vector3(-20, 344, 280), Vector3(-14, 324, 165), Vector3(-6, 288, 26), Vector3(2, 232, -124), Vector3(5, 164, -196), Vector3(9, 102, -266), Vector3(16, 56, -338), Vector3(50, 36, -406), Vector3(120, 33, -436),
	Vector3(192, 33, -408), Vector3(224, 33, -330), Vector3(200, 33, -255), Vector3(130, 33, -212), Vector3(50, 33, -196), Vector3(-40, 34, -180), Vector3(-120, 35, -150), Vector3(-190, 36, -125), Vector3(-262, 37, -128), Vector3(-335, 35, -165), Vector3(-366, 27, -240), Vector3(-335, 14, -318),
	Vector3(-262, 8, -352), Vector3(-185, 7, -322), Vector3(-124, 7, -248), Vector3(-88, 7, -194), Vector3(-60, 7, -156), Vector3(-45, 7, -137), Vector3(-32.5, 7, -121)]

var _way: GreatPath
var _zero := 0.0                     # where on the way she lies when it begins
var _knots: Array = []               # [second, how far]
var _phase := PackedFloat32Array()


func _nearest(at: Vector3, from: float, to: float) -> float:
	var best := from
	var f := from
	while f < to:
		if _way.at(f).distance_squared_to(at) < _way.at(best).distance_squared_to(at):
			best = f
		f += 4.0
	return best


func _plan() -> PackedFloat32Array:
	begin = 0.0
	var places := GreatFace.REST.duplicate()
	places.reverse()
	places.append_array(WAY)
	_way = GreatPath.new(places, 4.0, false)
	var long := _way.length()
	_zero = _nearest(GreatFace.REST[0], 1300.0, 1700.0)
	var mark := func(at: Vector3, from: float) -> float: return _nearest(at, _zero + from, long) - _zero
	_knots = [[0.0, 0.0], [0.6, 0.0], [6.0, mark.call(WAY[4], 60.0)], [HANG, mark.call(WAY[20], 1200.0)], [DOWN, mark.call(WAY[23], 1500.0)], [SKIM, mark.call(WAY[30], 2100.0)],
		[COIL, mark.call(Vector3(4, 33, -188), 2700.0)], [LIGHT, mark.call(WAY[41], 3000.0)], [SPLASH, mark.call(WAY[44], 3300.0)], [61.0, mark.call(WAY[47], 3500.0)], [LAND, long - _zero - 1.0], [LAST, long - _zero]]
	var out := PackedFloat32Array()
	var phase := 0.0
	for n in int(LAST / STEP) + 1:
		out.append(_smooth(n * STEP))
		_phase.append(phase)
		if n > 0:
			phase += 0.0150 * 1.22 * (out[n] - out[n - 1]) + 0.35 * STEP
	return out


## Through all the knots without ever going backwards.
func _smooth(t: float) -> float:
	var i := 0
	while i < _knots.size() - 2 and t >= _knots[i + 1][0]:
		i += 1
	var a: Array = _knots[i]
	var b: Array = _knots[i + 1]
	var h: float = b[0] - a[0]
	var x := clampf((t - a[0]) / h, 0.0, 1.0)
	var m := _tilt(i) * h
	var n := _tilt(i + 1) * h
	return a[1] * (1.0 + 2.0 * x) * (1.0 - x) * (1.0 - x) + m * x * (1.0 - x) * (1.0 - x) + b[1] * x * x * (3.0 - 2.0 * x) + n * x * x * (x - 1.0)


func _tilt(i: int) -> float:
	if i == 0 or i == _knots.size() - 1:
		return 0.0
	var a: float = (_knots[i][1] - _knots[i - 1][1]) / (_knots[i][0] - _knots[i - 1][0])
	var b: float = (_knots[i + 1][1] - _knots[i][1]) / (_knots[i + 1][0] - _knots[i][0])
	return 0.0 if a * b <= 0.0 else 2.0 * a * b / (a + b)


func _goal(t: float, d: float, fast_: float) -> Transform3D:
	var here := _way.at(_zero + d)
	var way := _way.way(_zero + d + 18.0)
	# She holds her head flatter than her way goes, for those who stand on it.
	way.y = way.y * lerpf(0.10, 0.50, smoothstep(34.0, 37.0, t)) - 0.16 * smoothstep(3.0, 7.0, t) * (1.0 - smoothstep(34.0, 38.0, t))
	# High up, in the quiet, she looks down at all of it, and so can they.
	way.y -= 0.50 * smoothstep(28.0, 30.6, t) * (1.0 - smoothstep(35.0, 36.6, t))
	way = way.normalized()
	var turn := _way.way(_zero + d + 45.0).signed_angle_to(_way.way(_zero + maxf(d - 35.0, 0.0)), Vector3.UP)
	var bank := clampf(turn * 0.85 * clampf(fast_ / 60.0, 0.0, 1.4), -0.40, 0.40)
	var idle := (1.0 - smoothstep(0.0, 2.0, t)) + smoothstep(LAND - 0.5, LAND + 1.5, t)
	way = way.slerp(GreatFace.AHEAD.normalized(), clampf(idle, 0.0, 1.0)).normalized()
	bank += 0.05 * sin(t * 0.7) * (1.0 - idle)
	here.y += 2.2 * sin(t * 0.9) * smoothstep(3.0, 8.0, t) * (1.0 - smoothstep(58.0, 63.0, t))
	return Transform3D(_facing(way, bank), here)


func _piece(_i: int, s: float, t: float, d: float) -> Vector3:
	var f := _zero + d - NECK - s
	var p := _along(_way, f, s, _phase[clampi(roundi(t / STEP), 0, _phase.size() - 1)], 0.55 * smoothstep(3.0, 12.0, t))
	# She lies as she lay before: with the arch, until the pull reaches it.
	# Low over the bay the rest of her goes down into the sea behind her.
	var g := d - NECK - s
	var down: float = _knots[5][1] - 138.0
	if g > down:
		p.y -= 150.0 * smoothstep(330.0, 760.0, s) * smoothstep(down, down + 250.0, g)
	return p


func _roll(_i: int, s: float, t: float, _d: float, p: Vector3) -> float:
	return smoothstep(0.0, 60.0, p.y) * smoothstep(60.0, 300.0, s) * (0.55 * sin(0.0098 * s - t * 0.8) + 0.12 * sin(0.023 * s - t * 1.7))


## Slow and high up it's open like a sail; in the dive it lies back.
func _ray(k: int, way: Vector3, t: float, fast_: float) -> float:
	var shut := smoothstep(34.0, 104.0, fast_)
	var want := lerpf(0.10, 0.92, shut) + 0.05 * sin(t * (3.0 + 9.0 * shut) + k * 1.7)
	want += 0.55 * clampf(-way.y * 1.3 - 0.1, 0.0, 1.0) * (1.0 - smoothstep(1.0, 6.0, t) + smoothstep(44.0, 47.0, t))
	return minf(want, 1.02)


func _own_hits() -> Array:
	return [hit(Vector2(-34, -124), 0.9, 1.7, 30.0, Vector2(34, 26), 0.9, 46.0, 20.0),
		hit(Vector2(34, -384), SKIM - 0.4, 2.6, 46.0, Vector2(44, 26), 0.6, 34.0, 0.5),
		hit(Vector2(-342, -312), SPLASH - 0.05, 4.8, 74.0, Vector2(52, 34), 1.2, 56.0, 2.0),
		hit(Vector2(-10, -90), LAND - 0.2, 1.3, 16.0, Vector2(32, 13), atan2(GreatFace.AHEAD.z, GreatFace.AHEAD.x), 26.0, 2.0)]


## Low over the bay the air she drags along tears up the water below her.
func cuts(t: float) -> Array[Vector4]:
	var out := super(t)
	var h := head_at(t).origin
	var low := smoothstep(48.0, 36.0, h.y) * smoothstep(41.0, 42.5, t) * (1.0 - smoothstep(SPLASH - 0.6, SPLASH, t))
	if low > 0.02:
		out[1] = Vector4(h.x, h.z, 27.0, 0.55 * low)
	return out
