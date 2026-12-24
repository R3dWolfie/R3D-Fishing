class_name LittleWay
extends RefCounted
## The one night all three of them, grown, swim out past the end of the home pier and lie there
## side by side. Where each of them is follows from the seconds since the bell (Great.t), so it's
## the same for everybody, and whoever comes in the middle is in time. It's the same three that
## live by the raft: nobody has to be hidden, and nobody is there twice.

const T := preload("res://src/great/great_times.gd")
const OUT := 3.0                     # seconds after the bell until the first one sets off
const EACH := 0.8                    # and the next one that much later
const TAKES := 9.5
const DIVE := 2.6                    # so long they take to go under at home first
const PLACES := [Vector3(-6.4, 0.55, -76.0), Vector3(2.4, 0.60, -82.0), Vector3(9.4, 0.50, -77.0)]
## From both sides of the pier and out past its end, with their backs out of the water. They dip
## once and come up where they stay.
const WAYS := [
	[Vector3(-36, -4.4, -61), Vector3(-25, -2.7, -57), Vector3(-15, -0.5, -55), Vector3(-7.5, 0.22, -57.5), Vector3(-5.2, 0.30, -63.5), Vector3(-5.8, -2.6, -68.6), Vector3(-6.3, -2.5, -73.4), Vector3(-6.4, 0.55, -76)],
	[Vector3(-24, -13, -73), Vector3(-15, -8, -71), Vector3(-7, -2.6, -69), Vector3(-1.5, 0.15, -70), Vector3(2.0, 0.34, -73), Vector3(2.7, -2.6, -75.4), Vector3(2.5, -2.5, -79.6), Vector3(2.4, 0.60, -82)],
	[Vector3(42, -4.6, -59), Vector3(30, -2.7, -56), Vector3(19, -0.5, -55), Vector3(10, 0.22, -57.5), Vector3(7.8, 0.30, -64), Vector3(8.6, -2.6, -69.6), Vector3(9.2, -2.5, -74.6), Vector3(9.4, 0.50, -77)],
]

var little: Little
var on := false
## For whoever shows that night, on each computer: where they look (INF: wherever they like), how
## loud they purr, how bright their stripes are and how far their fins are open, 0 to 1.
var look := Vector3.INF
var purr := 0.0
var glow := 0.45
var open := 0.4
var _lines: Array[Curve3D] = []
var _from: Array[Transform3D] = []


func reset() -> void:
	on = false
	_from.clear()
	look = Vector3.INF
	purr = 0.0
	glow = 0.45
	open = 0.4


## Seconds since the bell, or below 0 when it isn't that night.
func now() -> float:
	var great := little.world.great
	return great.t if great.showing() and little.ones.size() == WAYS.size() else -1.0


## Every frame, on every computer: do they set off, or are they home again?
func step() -> void:
	var out := now() >= 0.0
	if out == on:
		if on:
			for one in little.ones:
				one.doing = LittleOne.Do.OUT          # also for somebody who came in the middle
		return
	reset()
	on = out
	for one in little.ones:
		if out and little.multiplayer.is_server():
			if little.rides[one.n].occupied():
				little.rides[one.n].all_off()
			one.record.pulls = 0
			one.record.lies = []
		if out:
			_from.append(Transform3D(Basis(Vector3.UP, one.seen_yaw), one.seen if one.seen.is_finite() else one.at))
			one.doing = LittleOne.Do.OUT
			one.chase = {}
			one.peek = {}
		else:
			one.come_home()


static func _line(n: int) -> Curve3D:
	var curve := Curve3D.new()
	curve.bake_interval = 0.4
	var way: Array = WAYS[n]
	for i in way.size():
		var bend: Vector3 = (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]) / 6.0
		curve.add_point(way[i], -bend, bend)
	return curve


func line(n: int) -> Curve3D:
	if _lines.is_empty():
		for i in 3:
			_lines.append(_line(i))
	return _lines[n]


## How far along its way it is, 0 to 1, at that time after the bell.
func along(n: int, t: float) -> float:
	return T.ease(t, OUT + n * EACH, OUT + n * EACH + TAKES)


## And how far it has gone under again at the end, 0 to 1.
func sunk(n: int, t: float) -> float:
	return T.ease(t, T.LAMPS + 1.0 + n * 0.7, T.OVER - 1.0 + n * 0.4)


## All of them are where they'll stay.
func there(t := now()) -> bool:
	return t > OUT + 2 * EACH + TAKES


## Where its head is and which way it looks, at a time after the bell. The whole answer.
func pose(n: int, t: float) -> Transform3D:
	var curve := line(n)
	var long := curve.get_baked_length()
	var go := along(n, t)
	var far := lerpf(6.0, long, go)
	var at := curve.sample_baked(far, true)
	var ahead := curve.sample_baked(minf(far + 0.6, long), true)
	var behind := curve.sample_baked(maxf(far - 0.6, 0.0), true)
	var way := (ahead - behind).normalized()
	if go > 0.9:
		var to := look if look.is_finite() else Vector3(-30, 4, -400)
		way = way.lerp((to - at).normalized(), 0.75 * smoothstep(0.92, 1.0, go)).normalized()
	way = way.rotated(Vector3.UP, 0.05 * sin(t * 0.5 + n * 2.0))
	var under := sunk(n, t)
	at.y += Ocean.height(at.x, at.z) * smoothstep(-2.0, 0.0, at.y) + 0.05 * sin(t * 0.9 + n) - 6.0 * under * under
	return Transform3D(Basis.looking_at(way, Vector3.UP), at)


## The three heads, for whoever wants to look at them. Empty when they aren't out.
func heads() -> PackedVector3Array:
	var out := PackedVector3Array()
	if on:
		for one in little.ones:
			out.append(pose(one.n, now()).origin)
	return out


func show(one: LittleOne, delta: float) -> void:
	var t := now()
	var body := one.body
	var go := along(one.n, t)
	var gone := sunk(one.n, t)
	body.asleep = move_toward(body.asleep, 0.0, delta)
	body.gape = 0.0
	if go <= 0.0:
		# First they go under where they are.
		body.visible = t < DIVE and one.n < _from.size()
		if body.visible:
			body.fins = LittleBody.Fins.SWIM
			body.pace = 0.5
			body.global_transform = _from[one.n].translated(Vector3.DOWN * 7.0 * T.ease(t, 0.0, DIVE)) * Transform3D(Basis(Vector3.RIGHT, -0.5 * smoothstep(0.0, 1.0, t)))
			body.follow(delta)
		return
	body.visible = gone < 0.999
	if not body.visible:
		return
	var curve := line(one.n)
	var at := pose(one.n, t)
	body.global_transform = at
	one.at = at.origin
	one.seen = at.origin
	one.wet = true
	var far := lerpf(6.0, curve.get_baked_length(), go)
	var end := curve.sample_baked(far, true)
	var lift := at.origin - end
	body.fins = LittleBody.Fins.SWIM
	body.pace = lerpf(0.9, 0.15, smoothstep(0.8, 1.0, go))
	body.awake = glow
	body.flare = lerpf(0.35, open, smoothstep(0.85, 1.0, go))
	body.purring = purr * smoothstep(0.97, 1.0, go)
	body.gaze = Vector2.ZERO
	if look.is_finite():
		var dir := (at.affine_inverse() * look).normalized()
		body.gaze = Vector2(dir.x, dir.y) * 1.1 if dir.z < 0.35 else Vector2.ZERO
	var first := body.shape.h * 0.62
	var neck := at * Vector3(0, 0, first)
	body.lay(func(s: float) -> Vector3:
		var p := curve.sample_baked(maxf(far - s, 0.0), true) + lift
		if far - s < 0.0:
			p += (curve.sample_baked(0.0) - curve.sample_baked(0.6)).normalized() * (s - far)
		p += Vector3(0.20 * sin(s * 0.9 - t * 1.6 + one.n), 0.10 * sin(s * 1.1 - t * 1.3), 0) * smoothstep(0.0, 4.0, s) * (1.0 - 0.4 * smoothstep(0.9, 1.0, go))
		# Close behind the head it goes where the head points.
		return neck.lerp(p, smoothstep(0.0, 2.2, s - first)) if s > first else neck)
