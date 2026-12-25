class_name GreatFlight
extends GreatMotion
## The ride, in seconds from when she lifts everybody off: round home and low over the bay, close
## by the beaches; out through the rock gate and up through the clouds; a moment of quiet up there
## with all the lights lying below; down head first, between the boats, under her own body, round
## the lighthouse at the height of its lamp, and back to the pier. The times are the music's.

const LAST := 68.0
const GATE := 18.0                   # through the rock arch, outside the map
const CLOUDS := 22.0                 # in them from here on
const HANG := 30.0
const DOWN := 36.0
const SKIM := 42.0
const COIL := 48.0
const LIGHT := 54.0
const SPLASH := 57.2                 # she's in the sea again, up to her chin
const LAND := 64.0
const FREE := 24.0                   # so many metres are left between her belly and the roofs of the bay
const BESIDE := 84.0                 # a house so far to the side of her way still counts
const UNDER := 41.0                  # so much of her hangs below her way close behind the head
const ARCH := 116.0                  # so high is the middle of her arch at the skim

## Home first, the islands and out to the gate; the climb in one wide turn; the dive and the round between the boats; west, and home.
const WAY := [Vector3(-30, 9, -118), Vector3(-21, 21, -117), Vector3(3, 37, -121), Vector3(39, 50, -118), Vector3(77, 50, -97), Vector3(109, 42, -56), Vector3(136, 34, -8), Vector3(154, 30, 40), Vector3(164, 29, 86), Vector3(158, 29, 132), Vector3(133, 29, 174), Vector3(94, 29, 201), Vector3(48, 29, 215), Vector3(2, 29, 223), Vector3(-46, 29, 238),
	Vector3(-100, 29, 264), Vector3(-155, 30, 300), Vector3(-207, 31, 338), Vector3(-259, 31, 379), Vector3(-310, 32, 420), Vector3(-352, 44, 468), Vector3(-378, 68, 526), Vector3(-380, 97, 588), Vector3(-354, 128, 648), Vector3(-306, 160, 696), Vector3(-246, 192, 726), Vector3(-180, 223, 734), Vector3(-116, 252, 718), Vector3(-60, 279, 682), Vector3(-16, 304, 634), Vector3(18, 326, 580), Vector3(42, 342, 522), Vector3(56, 352, 464), Vector3(60, 356, 420),
	Vector3(50, 355, 390), Vector3(34, 348, 364), Vector3(22, 326, 328), Vector3(16, 288, 284), Vector3(12, 238, 232), Vector3(10, 184, 172), Vector3(9, 132, 104), Vector3(8, 90, 30), Vector3(8, 60, -50), Vector3(8, 42, -122), Vector3(8, 27, -190), Vector3(8, 21, -262), Vector3(12, 20, -334), Vector3(36, 20, -396), Vector3(88, 20, -430), Vector3(148, 20, -420), Vector3(192, 20, -376), Vector3(200, 20, -318), Vector3(170, 20, -268), Vector3(114, 20, -244), Vector3(58, 20, -240), Vector3(8, 20, -243),
	Vector3(-80, 20, -254), Vector3(-168, 20, -264), Vector3(-256, 25, -262), Vector3(-336, 30, -236), Vector3(-394, 30, -186), Vector3(-426, 29, -120), Vector3(-428, 29, -52), Vector3(-396, 28, 8), Vector3(-347, 28, 56), Vector3(-286, 28, 71), Vector3(-231, 27, 51), Vector3(-202, 22, 5), Vector3(-194, 16, -46), Vector3(-190, 11, -104), Vector3(-172, 8, -160), Vector3(-132, 7, -190), Vector3(-90, 7, -180), Vector3(-60, 7, -150), Vector3(-45, 7, -136), Vector3(-32.5, 7, -121)]

var _way: GreatPath
var _zero := 0.0                     # where on the way she lies when it begins
var _knots: Array = []               # [second, how far]
var _phase := PackedFloat32Array()
var _tour := Vector2.ZERO            # from where to where on the way she's among the islands
var _skim := 0.0                     # where she's down again
var _cross := 0.0                    # and where she passes below herself
var _tops := PackedFloat32Array()    # every 8 m of her way: how high the houses there are,
var _near := PackedFloat32Array()    # and how much she minds them: 1 over them, 0 far from any


## Where her way is `f` metres after she set off, and which way it goes there.
func on_way(f: float) -> Vector3:
	return _way.at(_zero + f)


func way_there(f: float) -> Vector3:
	return _way.way(_zero + f)


## What players have built below her way. She rises well before it and comes down again behind it.
func _mind_houses() -> void:
	var many := int(_way.length() / 8.0) + 2
	_tops.resize(many)
	_near.resize(many)
	if GreatFog.roofs.is_empty():
		return
	var gate := _zero + _knots[4][1] as float
	var splash := _zero + _knots[10][1] as float
	var touched: Array = []
	for k in many:
		var f := k * 8.0
		if f < _zero + 60.0 or f > splash - 130.0:
			continue
		var p := _way.at(f)
		if p.y > 100.0:
			continue
		var top := 0.0
		for r in GreatFog.roofs:
			if absf(p.x - r.x) < BESIDE and absf(p.z - r.y) < BESIDE and Vector2(p.x - r.x, p.z - r.y).length() < BESIDE:
				top = maxf(top, r.z)
		if top > 0.0:
			touched.append([k, top])
	for row: Array in touched:
		for k in range(maxi(int(row[0]) - 24, 0), mini(int(row[0]) + 25, many)):
			var much := 1.0 - smoothstep(5.0, 23.0, absf(k - int(row[0])))
			# Not in the rock gate: there's no room above her.
			much *= smoothstep(70.0, 150.0, absf(k * 8.0 - gate))
			_tops[k] = maxf(_tops[k], row[1])
			_near[k] = maxf(_near[k], much)


## How high she has to be over that place of her way, if `below` metres of her hang under the middle; what she'd
## have been there without a house is `usual`.
func _raised(f: float, usual: float, below: float) -> float:
	var x := clampf(f / 8.0, 0.0, _near.size() - 1.001)
	var i := int(x)
	var much := lerpf(_near[i], _near[i + 1], x - i)
	return usual if much <= 0.0 else lerpf(usual, maxf(usual, maxf(_tops[i], _tops[i + 1]) + below + 5.0), much)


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
	var at := [_zero]
	for i in range(1, WAY.size()):
		at.append(_nearest(WAY[i], at[-1] + 1.0, minf(at[-1] + 1.0 + 2.0 * WAY[i].distance_to(WAY[i - 1]), long)))
	_knots = [[0.0, 0.0], [0.6, 0.0]]
	for row: Array in [[6.0, 3], [14.0, 14], [GATE, 19], [HANG, 32], [DOWN, 35], [SKIM, 44], [COIL, 55], [LIGHT, 62], [SPLASH, 68], [61.0, 72]]:
		_knots.append([row[0], at[row[1]] - _zero])
	_knots.append_array([[LAND, long - _zero - 1.0], [LAST, long - _zero]])
	_tour = Vector2(at[2] - _zero, at[17] - _zero)
	_skim = at[43] - _zero
	_cross = at[44] + 53.0 - _zero
	_mind_houses()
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
	# She holds her head flatter than her way goes, for those who sit on her nose. Only when she
	# tips over up there she really looks where it goes: down.
	var falls := T.between(t, 35.0, 36.8, 39.6, 41.6)
	var usual := here.y
	here.y = _raised(_zero + d, here.y, UNDER)
	var soon := _way.at(_zero + d + 30.0).y
	way.y += ((_raised(_zero + d + 30.0, soon, UNDER) - soon) - (here.y - usual)) / 30.0 * 1.6
	way.y *= lerpf(lerpf(0.25, 0.75, T.between(t, 18.4, 20.0, 26.5, 29.0)), 1.12, falls)
	# In the quiet she looks down at all of it, and so can they.
	way.y -= 0.42 * T.between(t, 28.6, 31.0, 35.0, 36.4)
	# And down at the water that rushes by.
	way.y -= 0.11 * T.between(t, 41.4, 43.0, 47.0, 48.2) + 0.05 * T.between(t, 8.0, 10.0, 16.0, 18.0)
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
	var g := d - NECK - s
	var r := GreatMeshes.radius(clampf(s / LONG, 0.0, 1.0), GreatBody.BIG.thick) * 10.5
	# Through the gate she has to go straight, and near the islands too.
	var tight := smoothstep(_tour.x, _tour.x + 80.0, g) * (1.0 - smoothstep(_tour.y + 160.0, _tour.y + 420.0, g))
	var p := _along(_way, f, s, _phase[clampi(roundi(t / STEP), 0, _phase.size() - 1)], 0.55 * smoothstep(3.0, 12.0, t) * (1.0 - 0.75 * tight))
	# The arch she made beside the pier sinks as she sets off, or we'd fly right into it.
	p.y -= 150.0 * smoothstep(-1480.0, -1400.0, g) * (1.0 - smoothstep(-1130.0, -1050.0, g)) * T.ease(t, 0.6, 5.2)
	# Her head goes low by the beaches. The rest of her, a good deal thicker, stays over the roofs, and past
	# the last island she lies on the water, or she wouldn't fit under the arch.
	var over := smoothstep(_tour.x - 60.0, _tour.x + 60.0, g) * (1.0 - smoothstep(_tour.y + 260.0, _tour.y + 420.0, g))
	var free := lerpf(FREE, 0.0, smoothstep(_tour.y - 140.0, _tour.y - 20.0, g))
	# The same over home, when she comes down from up there.
	var home := smoothstep(_skim - 330.0, _skim - 230.0, g) * (1.0 - smoothstep(_skim - 60.0, _skim + 40.0, g))
	p.y += maxf(r + free * (1.0 - home) + FREE * home - p.y, 0.0) * maxf(over, home) * smoothstep(30.0, 230.0, s)
	# Low over the bay the rest of her goes down into the sea behind her: it's narrow between boats and islands.
	if g > _skim:
		p.y -= 150.0 * smoothstep(140.0, 420.0, s) * smoothstep(_skim, _skim + 120.0, g)
	# But where she'll pass once more she arches her back out of the water, high enough for a head with friends on it.
	var arch := exp(-pow((g - _cross) / 105.0, 2.0)) * smoothstep(210.0, 430.0, s) * T.between(t, 44.0, 46.8, 51.0, 55.0)
	p.y = lerpf(p.y, ARCH + maxf(_raised(f, 0.0, UNDER) - 34.0, 0.0), arch)
	p.y = _raised(f, p.y, lerpf(UNDER, r, smoothstep(30.0, 170.0, s)))
	return p


func _roll(_i: int, s: float, t: float, _d: float, p: Vector3) -> float:
	return smoothstep(0.0, 60.0, p.y) * smoothstep(60.0, 300.0, s) * (0.55 * sin(0.0098 * s - t * 0.8) + 0.12 * sin(0.023 * s - t * 1.7))


## Slow and high up it's open like a sail; in the dive it lies back.
func _ray(k: int, way: Vector3, t: float, fast_: float) -> float:
	var shut := smoothstep(34.0, 104.0, fast_)
	var want := lerpf(0.10, 0.92, shut) + 0.05 * sin(t * (3.0 + 9.0 * shut) + k * 1.7)
	want += 0.55 * clampf(-way.y * 1.3 - 0.1, 0.0, 1.0) * (1.0 - smoothstep(1.0, 6.0, t) + smoothstep(44.0, 47.0, t))
	# Laid back while she passes the pier, or it would sweep everybody off it.
	want = lerpf(want, 0.86, 0.85 * T.between(t, 2.2, 4.0, 8.0, 10.0))
	return minf(want, 1.02)


func _own_hits() -> Array:
	return [hit(Vector2(-34, -124), 0.9, 1.7, 30.0, Vector2(34, 26), 0.9, 46.0, 20.0),
		hit(Vector2(8, -236), SKIM - 0.2, 2.6, 46.0, Vector2(46, 24), PI * 0.5, 34.0, 0.5),
		# Round her neck and low, not before her nose: those who sit there would go right through it.
		_low(hit(Vector2(-200, 4), SPLASH - 0.05, 3.6, 24.0, Vector2(50, 36), PI * 0.5, 56.0, 2.0)),
		hit(Vector2(-10, -90), LAND - 0.2, 1.3, 16.0, Vector2(32, 13), atan2(GreatFace.AHEAD.z, GreatFace.AHEAD.x), 26.0, 2.0)]


static func _low(h: Dictionary) -> Dictionary:
	h["sheet"] = 0.5
	return h


## Low over the bay the air she drags along tears up the water below her.
func cuts(t: float) -> Array[Vector4]:
	var out := super(t)
	var h := head_at(t).origin
	var low := smoothstep(46.0, 35.0, h.y) * smoothstep(7.0, 9.0, t) * (1.0 - smoothstep(SPLASH - 0.6, SPLASH, t))
	if low > 0.02:
		out[1] = Vector4(h.x, h.z, 27.0, 0.5 * low)
	return out
