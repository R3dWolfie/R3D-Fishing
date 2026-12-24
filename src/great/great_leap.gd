class_name GreatLeap
extends GreatMotion
## The leap over the pier, in seconds from the lamps going out: she comes along the far side of
## the bay, winds past the end of the pier, circles and bursts out on one side, over everybody and
## down again on the other. The tail comes last. Then she turns below and comes up once more,
## slowly, before the pier. The times are the music's (tools/make_great_music.py).

## Where she comes out, where she goes in again, how high the middle of her gets between them.
const OUT := Vector3(-165, 0, -100)
const IN := Vector3(108, 0, -45)
const HIGH := 124.0
const HEAVY := 49.0                  # how hard she's pulled down again: that high in so short a time
const FALL := Vector3(-0.62, 0, -0.785)      # the way the tail falls over
const FLAT := Vector3(0.785, 0, -0.62)       # and across it

const BEGIN := 3.6
const END := 36.0
const BURST := 13.0                  # the nose breaks the water
const DIVE := 17.5                   # and goes in again
const SLAP := 24.8                   # the tail comes down
const WAVE := 28.0                   # what it pushed up runs over the planks
const UP := 30.4                     # her head comes up before the pier
const LOOK := 33.4                   # and she looks down at us
const ENDS := 35.0                   # from here on it's the next act (GreatFace)

## Under water: along the far side of the bay, round, past the end of the pier and in a loop to
## where she comes out. The heights are those of the middle of her thickest part.
const COMING := [Vector3(-1500, -66, -600), Vector3(-1200, -64, -540), Vector3(-900, -62, -470), Vector3(-700, -62, -440), Vector3(-500, -61, -415), Vector3(-300, -60, -398), Vector3(-100, -60, -388), Vector3(60, -60, -385),
	Vector3(190, -60, -385), Vector3(280, -60, -360), Vector3(305, -60, -300), Vector3(245, -60, -258), Vector3(150, -60, -232), Vector3(66, -60, -172), Vector3(18, -60, -109), Vector3(-42, -62, -99),
	Vector3(-98, -72, -130), Vector3(-150, -98, -176), Vector3(-208, -136, -194), Vector3(-252, -170, -162), Vector3(-242, -172, -118)]
const GOING := [Vector3(172, -150, -33), Vector3(236, -258, -34), Vector3(322, -290, -72), Vector3(345, -210, -160), Vector3(305, -110, -245), Vector3(222, -64, -335), Vector3(100, -62, -440), Vector3(-30, -62, -500), Vector3(-160, -62, -490),
	Vector3(-250, -66, -415), Vector3(-265, -78, -320), Vector3(-215, -88, -245), Vector3(-155, -88, -214)]
## Down deep, and then straight up.
const TALL := [Vector3(-108, -72, -204), Vector3(-78, -112, -195), Vector3(-50, -146, -186), Vector3(-26, -138, -179), Vector3(-16, -90, -176), Vector3(-16, -20, -176), Vector3(-16, 62, -176), Vector3(-16, 110, -176), Vector3(-16, 170, -176)]
const TOP := Vector3(-16, 62, -176)          # where the middle of her head is in the end
const BEATS := [4.2, 5.7, 6.99, 8.1, 9.05]        # her heart in the music: the hill of water grows with it
const RIDGE_FROM := Vector3(160, -60, -236)
const RIDGE_TO := Vector3(-110, -76, -148)
## How fast, from [second, metres a second]. She gathers herself before the leap. While the head
## is in the air gravity decides.
const PACE := [[3.6, 4.0], [5.6, 9.0], [6.2, 84.0], [6.9, 136.0], [9.2, 136.0], [10.3, 124.0], [11.4, 98.0], [12.2, 60.0], [12.55, 60.0], [12.95, 112.0], [13.25, 126.0]]
const FAR_GONE := 9.0                # until then the sea is swollen over her all along

var over := 0.0                      # length of the way through the air
var ridge := PackedVector3Array()    # eight places along her way past the pier: x, z, and how far on her way (as travel)
var tail_out := 0.0                  # when the last of her has left the water
var slap := 0.0                      # and when it hits the water again
var _way: GreatPath
var _zero := 0.0                     # where on the way she comes out
var _middle := (OUT + IN) * 0.5
var _ahead := (IN - OUT).normalized()
var _half := OUT.distance_to(IN) * 0.5
var _phase := PackedFloat32Array()
var _stands := 0.0                   # how far she has come when she stands before the pier
var _knots: Array = []               # [second, how far, how fast] from the slap on
var _next := GreatFace.new()         # what comes after this

## The arc through the air, `h` metres along from its middle. It goes on below the water a bit.
func arc(h: float) -> Vector3:
	var x := h / _half
	return _middle + _ahead * h + Vector3.UP * HIGH * (1.0 - x * x)


func _lay_way() -> void:
	var places := COMING.duplicate()
	var h := -_half - 62.0
	while h <= _half + 40.0:
		places.append(arc(h))
		h += 14.0
	places.append_array(GOING + TALL)
	_way = GreatPath.new(places, 4.0, false)
	# Where it goes through the surface, first upwards and then down.
	var from := 0.0
	var last := _way.length()
	while from < last and _way.at(from).y < 0.0:
		from += 1.0
	_zero = from
	while from < last and _way.at(from).y >= 0.0:
		from += 1.0
	over = from - _zero
	# Past the end of the pier, for the sea that bulges over her there.
	var a := 0.0
	var b := 0.0
	for k in int(_zero / 4.0):
		var p := _way.at(k * 4.0)
		if p.distance_to(RIDGE_FROM) < _way.at(a).distance_to(RIDGE_FROM):
			a = k * 4.0
		if p.distance_to(RIDGE_TO) < _way.at(b).distance_to(RIDGE_TO):
			b = k * 4.0
	for k in 8:
		var f := lerpf(a, b, k / 7.0)
		var p := _way.at(f)
		ridge.append(Vector3(p.x, p.z, f - _zero))


## How far the head has come at every step: backwards from the burst, then as gravity has it,
## then pulled along by its own weight until the tail is all that's left.
func _plan() -> PackedFloat32Array:
	begin = BEGIN
	_lay_way()
	var n := int(round((END - BEGIN) / STEP)) + 1
	var out := PackedFloat32Array()
	out.resize(n)
	var at := int(round((BURST - BEGIN) / STEP))
	out[at] = -NOSE
	for i in range(at - 1, -1, -1):
		out[i] = out[i + 1] - _speed(PACE, BEGIN + (i + 0.5) * STEP) * STEP
	var side := _half / sqrt(2.0 * HIGH / HEAVY)
	var speed := 0.0
	var since := 0.0
	for i in range(at + 1, n):
		var d := out[i - 1]
		var t := BEGIN + i * STEP
		if not _knots.is_empty():
			out[i] = _pull(t)
			continue
		if d <= over:
			var way := _way.way(_zero + maxf(d, 0.0))
			speed = side / maxf(Vector2(way.x, way.z).length(), 0.35)
		else:
			since += STEP
			var tail := d - LONG - NECK          # where the tip of the tail is
			var fast_ := lerpf(126.0, 250.0, smoothstep(0.0, 1.0, since)) + 16.0 * sin(since * TAU / 1.5) * smoothstep(0.5, 1.5, since)
			# It leaves the water, flies over, and stands up where the rest of her went in.
			fast_ = minf(fast_, 26.0 + 0.72 * maxf(over - tail - 150.0, 0.0))
			speed = lerpf(speed, fast_, 1.0 - exp(-STEP * 5.0))
			if tail_out == 0.0 and tail > 0.0:
				tail_out = t
		out[i] = d + speed * STEP
		if t >= SLAP + 0.2:
			_lay_rise(t, out[i], speed)
	var phase := 0.0
	for i in n:
		_phase.append(phase)
		phase += 0.0150 * 1.22 * (out[mini(i + 1, n - 1)] - out[i]) + 0.35 * STEP
	return out


## From the slap on: round below, and up again before the pier.
func _lay_rise(t: float, d: float, speed: float) -> void:
	_stands = _nearest(TOP) - _zero
	_knots = [[t, d, speed], [UP, _stands - 137.0, 92.0], [UP + 2.3, _stands + 7.0, 0.0], [LOOK, _stands, 0.0], [END + 1.0, _stands, 0.0]]


func _nearest(to: Vector3) -> float:
	var best := _way.length()
	for k in range(int((_zero + over) / 4.0), int(_way.length() / 4.0)):
		if _way.at(k * 4.0).distance_squared_to(to) < _way.at(best).distance_squared_to(to):
			best = k * 4.0
	return best


## Through all the knots, without a jolt.
func _pull(t: float) -> float:
	var i := 0
	while i < _knots.size() - 2 and t >= _knots[i + 1][0]:
		i += 1
	var a: Array = _knots[i]
	var b: Array = _knots[i + 1]
	var h: float = b[0] - a[0]
	var x := clampf((t - a[0]) / h, 0.0, 1.0)
	return a[1] * (1.0 + 2.0 * x) * (1.0 - x) * (1.0 - x) + _knots[i][2] * h * x * (1.0 - x) * (1.0 - x) + b[1] * x * x * (3.0 - 2.0 * x) + _knots[i + 1][2] * h * x * x * (x - 1.0)


func _swing(t: float) -> float:
	return _phase[clampi(roundi((t - BEGIN) / STEP), 0, _phase.size() - 1)]


func _goal(t: float, d: float, _fast: float) -> Transform3D:
	if t > SLAP + 1.0:
		return _late_goal(t, d)
	var here := _way.at(_zero + d)
	var high := smoothstep(-10.0, 40.0, here.y)
	here.y += 11.0 * smoothstep(-105.0, -64.0, here.y) * (1.0 - smoothstep(-40.0, -10.0, here.y))
	# A turn begins with the nose.
	var lead := _way.way(_zero + d + 26.0)
	lead = (lead + lead.cross(Vector3.UP).normalized() * 0.10 * cos(_swing(t)) * (1.0 - high * 0.6)).normalized()
	# Over the pier she turns a cheek down, to see who's there.
	var roll := 0.95 * smoothstep(over * 0.10, over * 0.42, d) * (1.0 - smoothstep(over * 0.66, over * 0.98, d)) - 0.22 * smoothstep(-90.0, 0.0, d) * (1.0 - smoothstep(0.0, over * 0.25, d))
	return Transform3D(_facing(lead, roll), here)


## Up through the water with her throat to us, and then she bends over and looks down.
func _late_goal(t: float, d: float) -> Transform3D:
	var here := _way.at(_zero + d)
	var to_us := (GreatFace.PIER - here).normalized()
	var flat := Vector3(to_us.x, 0, to_us.z).normalized()
	var nod := lerpf(-0.10, PI * 0.5 - asin(clampf(to_us.y, -1.0, 1.0)), smoothstep(UP + 1.1, LOOK - 0.1, t))
	var stand := Basis.looking_at(Vector3.UP, -flat).rotated(Vector3.UP.cross(flat).normalized(), nod)
	var turned := Quaternion(_facing(_way.way(_zero + d + 26.0), 0.0)).slerp(Quaternion(stand), smoothstep(UP - 1.4, UP - 0.2, t))
	return Transform3D(Basis(turned), here).interpolate_with(_next._goal(t - ENDS, 0.0, 0.0), smoothstep(LOOK - 0.6, LOOK + 0.3, t))


func _piece(i: int, s: float, t: float, d: float) -> Vector3:
	var g := d - NECK - s
	var p := _along(_way, _zero + g, s, _swing(t))
	if t > SLAP + 0.4 and g > over + 60.0:
		# At the end she lies as the next act wants her.
		var lies := smoothstep(lerpf(UP + 1.6, SLAP + 2.0, smoothstep(700.0, 1100.0, s)), ENDS - 0.2, t)
		return p.lerp(_next._piece(i, s, t - ENDS, 0.0), lies) if lies > 0.0 else p
	# In the air each piece flies as it was thrown: some higher, some to the side. So the arch
	# heaves and swings while she streams through it.
	if g > -60.0 and g < over + 60.0:
		var dir := _way.way(_zero + g)
		var x := clampf(((p.x - _middle.x) * _ahead.x + (p.z - _middle.z) * _ahead.z) / _half, -1.0, 1.0)
		var late := (1.0 - x * x) * smoothstep(40.0, 330.0, s)
		p.y += late * (-19.0 + 15.0 * sin(0.0112 * s - 0.9) - 10.0 * smoothstep(900.0, 1300.0, s))
		# And with each bar of the music all of it heaves once. The springs take a third of a second.
		p.y += late * 5.5 * cos((t + 0.36 - 19.0) * TAU / 1.5) * smoothstep(17.8, 18.8, t) * (1.0 - smoothstep(22.4, 23.6, t))
		p += Vector3(-dir.z, 0, dir.x).normalized() * late * (30.0 * sin(0.0091 * s + 0.4) + 9.0 * sin(0.021 * s))
	return _tail_pose(p, g, d, t)


## The last of her doesn't follow the rest into the sea: it stands up where she went down, hangs
## there, and falls over to the side, flat on the water in front of the pier.
func _tail_pose(p: Vector3, f: float, d: float, t: float) -> Vector3:
	var above := over - f                # so far from where the rest goes in
	if above < -30.0 or t < SLAP - 2.8:
		return p
	var length_up := over - (d - LONG - NECK)
	var share := clampf(above / maxf(length_up, 1.0), 0.0, 1.0)
	# Each bit further out is a little later: it bends, and the tip comes down last and fastest.
	var late := t - 0.36 * share
	var stand := smoothstep(SLAP - 2.6, SLAP - 1.35, late)
	var drop := clampf((late - (SLAP - 1.50)) / 1.36, 0.0, 1.0)
	var tilt := lerpf(1.02, 1.50, stand) - 1.56 * pow(drop, 2.3)
	var flat := (-_ahead).lerp(FALL, smoothstep(SLAP - 2.3, SLAP - 1.1, late)).normalized()
	var there := IN + Vector3(0, -8.0, 0) + (flat * cos(tilt) + Vector3.UP * sin(tilt)) * maxf(above, 0.0)
	if t > SLAP:
		there.y -= 75.0 * smoothstep(0.35, 2.4, t - SLAP)
	return p.lerp(there, smoothstep(SLAP - 2.8, SLAP - 1.7, t) * smoothstep(-30.0, 25.0, above))


## Turned over, so that whoever stands below sees the stripes on her side and not only a belly.
func _roll(i: int, s: float, t: float, d: float, p: Vector3) -> float:
	if d - NECK - s > over + 60.0 and t > SLAP + 0.4:
		return _next._roll(i, s, t - ENDS, 0.0, p)
	var high := smoothstep(-6.0, 34.0, p.y)
	if high <= 0.0:
		return 0.0
	var g := d - NECK - s
	return 1.32 * smoothstep(0.0, over * 0.40, g) * (1.0 - smoothstep(over * 0.70, over, g) * 0.7) + high * smoothstep(100.0, 400.0, s) * (0.46 * sin(0.0098 * s - t * 0.9) + 0.14 * sin(0.023 * s - t * 1.9))


## The fin at the end of her stands broad against the sky and comes down flat.
func _back(_i: int, s: float, t: float, usual: Vector3) -> Vector3:
	var flat := smoothstep(LONG - 420.0, LONG - 90.0, s) * smoothstep(SLAP - 2.6, SLAP - 1.3, t)
	return usual.lerp(FLAT * signf(usual.dot(FLAT) + 0.001), flat).normalized() if flat > 0.0 else usual


## Fast, and the mane lies back. At the top of the leap it opens, and what hangs down stays back most.
func _ray(k: int, way: Vector3, t: float, fast_: float) -> float:
	if t > SLAP:
		return 1.05                      # tight to her neck: it opens in the next act
	var d := come_now(t)
	var air := smoothstep(35.0, 120.0, d) * (1.0 - smoothstep(over - 70.0, over - 15.0, d))
	if _way.at(_zero + d).y + way.y * 40.0 < 4.0:
		return 1.05
	return 1.0 - air * (0.80 - 0.44 * clampf(0.35 - way.y, 0.0, 1.0)) * (1.0 - smoothstep(66.0, 106.0, fast_)) + 0.045 * sin(t * 15.0 + k * 1.7) * air


func come_now(t: float) -> float:
	return _far[clampi(roundi((t - begin) / STEP), 0, _far.size() - 1)]


func _after_step(t: float, _d: float, at: PackedVector3Array) -> void:
	if slap == 0.0 and t > SLAP - 1.2 and at[BONES - 3].y < 4.0:
		slap = t


# ------------------------------------------------------------------ what the sea does then

func _own_hits() -> Array:
	var tail := hit(Vector2(OUT.x + 8, OUT.z + 2), tail_out + 0.15, 1.4, 40.0, Vector2(22, 18), 0.2, 40.0, 0.0)
	var flat := hit(Vector2(16, -160), slap - 0.03, 0.6, 62.0, Vector2(112, 30), atan2(FALL.z, FALL.x), 40.0, 1.0)
	# Along the line where the tail fell there are two white places, one behind the other.
	tail.white_at = Vector2(52, -99)
	tail.white_when = slap
	flat.white_at = Vector2(2, -170)
	flat.ring_at = Vector2(26, -132)
	# Everything that was pushed up goes at once: far higher and wider than she is, and then the air stops it.
	var burst := hit(Vector2(OUT.x + 6, OUT.z + 1), BURST - 0.05, 6.2, 250.0, Vector2(40, 34), 0.2, 72.0, tail_out - BURST)
	burst["drag"] = 2.3
	flat["sheet"] = 1.0
	# And once more, softer: her head before the pier.
	var rise := hit(Vector2(TOP.x - 2, TOP.z - 2), UP - 0.05, 3.6, 96.0, Vector2(34, 32), 0.0, 60.0, 5.0)
	rise["drag"] = 1.2
	return [burst, hit(Vector2(IN.x - 6, IN.z - 1), DIVE + 0.1, 5.6, 92.0, Vector2(34, 27), 0.2, 62.0, slap - DIVE), tail, flat, rise,
		hit(Vector2(TOP.x, TOP.z + 4), ENDS + GreatFace.SHAKE + 0.1, 0.0, 40.0, Vector2(22, 26), 0.0, 0.0, 0.0, 66.0)]


## The hill over her head, as long as she swims close to the surface. Right before she breaks out
## the water stands up in a dome.
func swell(t: float) -> Array:
	var dome := smoothstep(12.35, 13.0, t) * (1.0 - smoothstep(13.05, 13.7, t))
	if dome > 0.0:
		return [Vector4(-162, -99, 13.0 * dome * dome, 0.0), Vector4(44, 44, 44, 0)]
	dome = smoothstep(UP - 1.2, UP, t) * (1.0 - smoothstep(UP + 0.05, UP + 0.9, t))
	if dome > 0.0:
		return [Vector4(TOP.x - 2, TOP.z - 2, 11.0 * dome * dome, 0.0), Vector4(46, 46, 46, 0)]
	# What the tail pushed up runs in over the end of the pier and along the planks.
	var run := (t - WAVE) / 1.4
	if run > -1.25 and run < 1.5:
		return [Vector4(0, -62.0 + 40.0 * run, 1.25 * smoothstep(-1.25, -0.5, run) * (1.0 - smoothstep(0.55, 1.5, run)), PI * 0.5), Vector4(9, 25, 70, 1)]
	var h := head_at(t)
	var way := Vector2(-h.basis.z.x, -h.basis.z.z).normalized()
	var off := Vector2(h.origin.x, h.origin.z).distance_to(Vector2(0, -62))
	var deep := -(h.origin.y + 38.0)                    # the top of her head below the surface
	var high := exp(-maxf(deep - 9.0, 0.0) / 15.0) * clampf(fast(t) / 110.0, 0.0, 1.0) if h.origin.y < -20.0 else 0.0
	# Far out it's a real hill, and it grows with every heartbeat. At the pier the shallow water holds it down.
	var grown := 0.0
	for beat: float in BEATS:
		grown += smoothstep(beat, beat + 0.22, t) / BEATS.size()
	var tall := lerpf(10.0, 27.0, smoothstep(70.0, 230.0, off)) * (0.25 + 0.75 * grown)
	high *= tall * smoothstep(5.7, 6.6, t) * (1.0 - smoothstep(12.4, 13.4, t))
	var wide := lerpf(30.0, 62.0, smoothstep(90.0, 260.0, off))
	return [Vector4(h.origin.x + way.x * 38.0, h.origin.z + way.y * 38.0, high, way.angle()), Vector4(34, 120, wide, 0)]


## All of her goes by just below the surface past the pier, and the water makes room.
func bulge(t: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var d := come(t)
	if t < FAR_GONE:
		# Far out the sea lies over her like a blanket.
		var up := smoothstep(BEGIN, BEGIN + 2.0, t) * (1.0 - smoothstep(FAR_GONE - 1.3, FAR_GONE, t))
		for i in 8:
			var s := 40.0 + i * 118.0
			var p := _way.at(_zero + d - s)
			out.append(Vector3(p.x, p.z, 8.5 * up * sin(PI * (i + 0.35) / 7.7) * (0.85 + 0.15 * sin(s * 0.03 - t * 3.0))))
		return out if up > 0.004 else PackedVector3Array()
	if t > SLAP:
		return out
	var any := false
	for i in 8:
		var s := d - ridge[i].z - NECK
		var there := smoothstep(-70.0, 10.0, s) * (1.0 - smoothstep(LONG - 260.0, LONG, s))
		there *= [0.0, 0.7, 1.0, 1.0, 1.0, 1.0, 0.6, 0.0][i]
		# Not a wall: it heaves as she goes through below.
		there *= (0.80 + 0.20 * sin(s * 0.0190 + 1.0)) * GreatMeshes.radius(clampf(s / LONG, 0.0, 1.0), GreatBody.BIG.thick) / 5.0
		out.append(Vector3(ridge[i].x, ridge[i].y, 6.4 * there))
		any = any or there > 0.004
	return out if any else PackedVector3Array()


func cuts(t: float) -> Array[Vector4]:
	var out: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
	if t < BURST - 0.1 or t > slap + 1.6 and t < UP - 0.1:
		return out
	out = super(t)
	if t > UP - 0.1:
		return out
	for i in 2:
		if out[i].z > 0.0:
			out[i].w = clampf(fast(t) / 160.0, 0.35, 1.2)
	# The tail in its fall lies on the water: that's no hole.
	if t > slap - 0.8:
		out[0] = Vector4.ZERO
	return out
