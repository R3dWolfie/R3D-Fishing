class_name LittleWay
extends RefCounted
## The one time all three of them, grown, swim out past the end of the home pier and lie there
## side by side. Where each of them is follows from when that began, so it's the same for
## everybody. The other side of that night can say what they look at and how loud they purr.

const OUT := 3.0                     # seconds after the beginning until the first one sets off
const EACH := 1.1                    # and the next one that much later
const TAKES := 9.5
const DIVE := 2.6                    # so long they take to go under at home first
const PLACES := [Vector3(-6.4, 0.55, -76.0), Vector3(2.4, 0.60, -82.0), Vector3(9.4, 0.50, -77.0)]
## From both sides of the pier and out past its end. They dip once and come up where they stay.
const WAYS := [
	[Vector3(-36, -4.4, -61), Vector3(-25, -2.7, -57), Vector3(-15, -1.9, -55), Vector3(-7.5, -1.7, -57.5), Vector3(-5.2, -1.7, -63.5), Vector3(-5.8, -2.6, -68.6), Vector3(-6.3, -2.5, -73.4), Vector3(-6.4, 0.55, -76)],
	[Vector3(-24, -13, -73), Vector3(-15, -8, -71), Vector3(-7, -3.4, -69), Vector3(-1.5, -1.9, -70), Vector3(2.0, -1.8, -73), Vector3(2.7, -2.6, -75.4), Vector3(2.5, -2.5, -79.6), Vector3(2.4, 0.60, -82)],
	[Vector3(42, -4.6, -59), Vector3(30, -2.7, -56), Vector3(19, -1.9, -55), Vector3(10, -1.7, -57.5), Vector3(7.8, -1.7, -64), Vector3(8.6, -2.6, -69.6), Vector3(9.2, -2.5, -74.6), Vector3(9.4, 0.50, -77)],
]

var little: Little
var began := -1.0
var back := -1.0
## For whoever runs that night, on each computer: where they look (INF: wherever they like), how
## loud they purr, how bright their stripes are and how far their fins are open, 0 to 1.
var look := Vector3.INF
var purr := 1.0
var glow := 0.8
var open := 0.9
var _lines: Array[Curve3D] = []


func reset() -> void:
	began = -1.0
	back = -1.0
	_as_usual()


func _as_usual() -> void:
	look = Vector3.INF
	purr = 1.0
	glow = 0.8
	open = 0.9


func go(from: float, until: float) -> void:
	began = from
	back = until
	if began < 0.0:
		return
	_as_usual()
	for one in little.ones:
		one.doing = LittleOne.Do.OUT
		one.chase = {}
		one.peek = {}


## Every frame: is it over?
func step() -> void:
	if began < 0.0 or back < 0.0 or Clock.now < back + 9.0:
		return
	began = -1.0
	back = -1.0
	for one in little.ones:
		one.doing = LittleOne.Do.SWIM
		if little.multiplayer.is_server():
			one.appear((little.sea_home if little.sea_home.is_finite() else one.at) + Vector3(0, -3.0, 0) + Vector3(6.0, 0, 0).rotated(Vector3.UP, one.n * 2.1))
			one.wet = true
			one.doing = LittleOne.Do.SWIM


static func _line(n: int) -> Curve3D:
	var line := Curve3D.new()
	line.bake_interval = 0.4
	var way: Array = WAYS[n]
	for i in way.size():
		var bend: Vector3 = (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]) / 6.0
		line.add_point(way[i], -bend, bend)
	return line


func line(n: int) -> Curve3D:
	if _lines.is_empty():
		for i in 3:
			_lines.append(_line(i))
	return _lines[n]


static func _ease(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


## How far along its way it is, 0 to 1, at that time after the beginning.
func along(n: int, t: float) -> float:
	return _ease((t - OUT - n * EACH) / TAKES)


## All of them are where they'll stay.
func there(t := Clock.now - began) -> bool:
	return began >= 0.0 and t > OUT + 2 * EACH + TAKES


## Where its head is and which way it looks, at a time after the beginning. The whole answer.
func pose(n: int, t: float, sunk := 0.0) -> Transform3D:
	var curve := line(n)
	var long := curve.get_baked_length()
	var go_ := along(n, t)
	var far := lerpf(6.0, long, go_)
	var at := curve.sample_baked(far, true)
	var ahead := curve.sample_baked(minf(far + 0.6, long), true)
	var behind := curve.sample_baked(maxf(far - 0.6, 0.0), true)
	var way_ := (ahead - behind).normalized()
	if go_ > 0.9:
		var to := look if look.is_finite() else Vector3(-30, 5, -420)
		way_ = way_.lerp((to - at).normalized(), 0.75 * smoothstep(0.92, 1.0, go_)).normalized()
	way_ = way_.rotated(Vector3.UP, 0.05 * sin(t * 0.5 + n * 2.0))
	at.y += Ocean.height(at.x, at.z) * smoothstep(-2.0, 0.0, at.y) + 0.05 * sin(t * 0.9 + n) - 6.0 * sunk * sunk
	return Transform3D(Basis.looking_at(way_, Vector3.UP), at)


## The three heads, for whoever wants to look at them. Empty when they aren't out.
func heads() -> PackedVector3Array:
	var out := PackedVector3Array()
	if began >= 0.0:
		for one in little.ones:
			out.append(pose(one.n, Clock.now - began).origin)
	return out


func show(one: LittleOne, _delta: float) -> void:
	var t := Clock.now - began
	var body := one.body
	var go_ := along(one.n, t)
	var sunk := _ease((Clock.now - back - one.n * 0.7) / 5.0) if back >= 0.0 else 0.0
	if t < DIVE and go_ <= 0.0:
		# First they go under where they are.
		body.visible = true
		body.global_position.y -= _ease(t / DIVE) * 0.12
		return
	body.visible = go_ > 0.0 and sunk < 0.999
	if not body.visible:
		return
	var curve := line(one.n)
	var pose_ := pose(one.n, t, sunk)
	body.global_transform = pose_
	one.at = pose_.origin
	one.seen = pose_.origin
	one.wet = true
	var far := lerpf(6.0, curve.get_baked_length(), go_)
	var end := curve.sample_baked(far, true)
	var lift := pose_.origin - end
	body.fins = LittleBody.Fins.SWIM
	body.pace = lerpf(0.9, 0.15, smoothstep(0.8, 1.0, go_))
	body.asleep = 0.0
	body.awake = glow
	body.flare = open * lerpf(0.4, 1.0, smoothstep(0.85, 1.0, go_))
	body.purring = purr * smoothstep(0.97, 1.0, go_)
	body.gaze = Vector2.ZERO
	var first := body.shape.h * 0.62
	var neck := pose_ * Vector3(0, 0, first)
	body.lay(func(s: float) -> Vector3:
		var p := curve.sample_baked(maxf(far - s, 0.0), true) + lift
		if far - s < 0.0:
			p += (curve.sample_baked(0.0) - curve.sample_baked(0.6)).normalized() * (s - far)
		# Close behind the head it goes where the head points.
		return neck.lerp(p, smoothstep(0.0, 2.2, s - first)) if s > first else neck)
