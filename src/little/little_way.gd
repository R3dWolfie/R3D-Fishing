class_name LittleWay
extends RefCounted
## The one night all three of them, grown, swim out past the end of the home pier. Where each of
## them is follows from the act and the second in it (Great.act, Great.t), so it's the same for
## everybody, and whoever comes in the middle is in time. It's the same three that live by the
## raft: nobody has to be hidden, and nobody is there twice.

const T := preload("res://src/great/great_times.gd")
const OUT := 0.6                     # seconds after the bell until the first one sets off
const EACH := 0.6                    # and the next one that much later
const TAKES := 7.4
const DIVE := 2.6                    # so long they take to go under at home first
const PARKS := 28.8                  # in the leap: to the side of the pier, where one can get on
const CARRY := 14.0                  # so long the way round to her face takes
const PLACES := [Vector3(-6.4, 0.55, -76.0), Vector3(2.4, 0.60, -82.0), Vector3(9.4, 0.50, -77.0)]
## From both sides of the pier and out past its end, with their backs out of the water. They dip
## once and come up where they stay.
const WAYS := [
	[Vector3(-36, -4.4, -61), Vector3(-25, -2.7, -57), Vector3(-15, -0.5, -55), Vector3(-7.5, 0.22, -57.5), Vector3(-5.2, 0.30, -63.5), Vector3(-5.8, -2.6, -68.6), Vector3(-6.3, -2.5, -73.4), Vector3(-6.4, 0.55, -76)],
	[Vector3(-24, -13, -73), Vector3(-15, -8, -71), Vector3(-7, -2.6, -69), Vector3(-1.5, 0.15, -70), Vector3(2.0, 0.34, -73), Vector3(2.7, -2.6, -75.4), Vector3(2.5, -2.5, -79.6), Vector3(2.4, 0.60, -82)],
	[Vector3(42, -4.6, -59), Vector3(30, -2.7, -56), Vector3(19, -0.5, -55), Vector3(10, 0.22, -57.5), Vector3(7.8, 0.30, -64), Vector3(8.6, -2.6, -69.6), Vector3(9.2, -2.5, -74.6), Vector3(9.4, 0.50, -77)],
]
## Beside the pier, one behind the other, so that one can step over onto their backs.
const PARK := [Vector3(3.6, 0.45, -55.0), Vector3(6.9, 0.45, -51.0), Vector3(3.9, 0.45, -44.5)]
## Out along the side, under the arch and round to her face.
const ROUND := [Vector3(10, 0.35, -58), Vector3(28, 0.35, -62), Vector3(50, 0.35, -66), Vector3(75, 0.35, -67), Vector3(95, 0.35, -75), Vector3(105, 0.35, -97), Vector3(99, 0.35, -123), Vector3(78, 0.35, -143), Vector3(50, 0.35, -152), Vector3(26, 0.35, -150)]
const FACES := [Vector3(5.0, 0.45, -128), Vector3(13.5, 0.45, -121), Vector3(16.0, 0.45, -136)]
const NOTES := [7.6, 17.2]           # in the music by her face: their three small notes, in each round

var little: Little
var on := false
## For whoever shows that night, on each computer: where they look (INF: wherever they like), how
## loud they purr, how bright their stripes are and how far their fins are open, 0 to 1.
var look := Vector3.INF
var purr := 0.0
var glow := 0.45
var open := 0.4
var fetching := {}                   # which of them carries somebody home that fell: n -> peer
var _lines := {}
var _from: Array[Transform3D] = []


func reset() -> void:
	on = false
	_from.clear()
	fetching.clear()
	look = Vector3.INF
	purr = 0.0
	glow = 0.45
	open = 0.4


func _great() -> Great:
	return little.world.great


## Is it that night, and are they all there for it?
func out() -> bool:
	return _great().showing() and _great().t >= 0.0 and little.ones.size() == WAYS.size()


## Every frame, on every computer: do they set off, or are they home again?
func step() -> void:
	var now := out()
	if now == on:
		if on:
			for one in little.ones:
				one.doing = LittleOne.Do.OUT          # also for somebody who came in the middle
		return
	reset()
	on = now
	for one in little.ones:
		if now and little.multiplayer.is_server():
			if little.rides[one.n].occupied():
				little.rides[one.n].all_off()
			one.record.pulls = 0
			one.record.lies = []
		if now:
			_from.append(Transform3D(Basis(Vector3.UP, one.seen_yaw), one.seen if one.seen.is_finite() else one.at))
			one.doing = LittleOne.Do.OUT
			one.chase = {}
			one.peek = {}
		else:
			one.come_home()


## All of them are where they'll stay, past the end of the pier.
func there() -> bool:
	return on and (_great().act != T.Act.CALL or _great().t > OUT + 2 * EACH + TAKES)


## May somebody get on one of them just now?
func boards() -> bool:
	var g := _great()
	return on and (g.act == T.Act.CALL and g.t > OUT + 2 * EACH + TAKES or g.act == T.Act.ANSWER or g.act == T.Act.FACE and (g.carry_since < 0.0 or g.t < g.carry_since))


func _line(key: String, places: Array) -> Curve3D:
	if not _lines.has(key):
		var curve := Curve3D.new()
		curve.bake_interval = 0.4
		for i in places.size():
			var bend: Vector3 = (places[mini(i + 1, places.size() - 1)] - places[maxi(i - 1, 0)]) / 6.0
			curve.add_point(places[i], -bend, bend)
		_lines[key] = curve
	return _lines[key]


func _coming(n: int) -> Curve3D:
	return _line("come%d" % n, WAYS[n])


## From the pier's end round to its side, under water where the others lie.
func _parking(n: int) -> Curve3D:
	var a: Vector3 = PLACES[n]
	var b: Vector3 = PARK[n]
	return _line("park%d" % n, [a, a + Vector3(1.5, -1.6, -3.0), Vector3(15.0 + n * 1.5, -2.6, -80 + n * 3.0), Vector3(15.0 + n, -2.6, -64 + n * 4.0), Vector3(b.x + 5.0, -2.0 if n < 2 else -0.9, b.z + 6.0), Vector3(b.x + 1.0, -0.5, b.z + 5.0), b])


func _round(n: int) -> Curve3D:
	return _line("round%d" % n, [PARK[n], PARK[n] + Vector3(1.2, 0, -5.0)] + (ROUND.map(func(p: Vector3) -> Vector3: return p + Vector3(0, 0, 0))) + [FACES[n]])


## How far it is along a line that it swims between two moments, 0 to 1.
static func _part(t: float, from: float, takes: float) -> float:
	var x := clampf((t - from) / takes, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x) * 0.35 + (1.0 - (1.0 - x) * (1.0 - x)) * 0.30 + x * 0.35


## The same at an even pace, for those who carry somebody.
static func _steady(t: float, from: float, takes: float) -> float:
	const SOFT := 0.14
	var x := clampf((t - from) / takes, 0.0, 1.0)
	var fast := 1.0 / (1.0 - SOFT)
	if x < SOFT:
		return 0.5 * fast * x * x / SOFT
	if x > 1.0 - SOFT:
		return 1.0 - 0.5 * fast * (1.0 - x) * (1.0 - x) / SOFT
	return fast * (x - 0.5 * SOFT)


## Everything about where one of them is: {at: the head, back: where its body is so many metres
## behind it, pace, seen, still}.
func where(n: int, act: int, t: float) -> Dictionary:
	match act:
		T.Act.CALL:
			var go := T.ease(t, OUT + n * EACH, OUT + n * EACH + TAKES)
			return _on_line(n, _coming(n), go, t, 6.0) if go > 0.0 else {"seen": t < DIVE, "home": true}
		T.Act.ANSWER:
			return _on_line(n, _coming(n), 1.0, t, 6.0)
		T.Act.LEAP:
			var go := _part(t, PARKS + n * 0.35, 4.6)
			return _on_line(n, _coming(n), 1.0, t, 6.0) if go <= 0.0 else _on_line(n, _parking(n), go, t)
		T.Act.FACE:
			var since := _great().carry_since
			if since < 0.0 or t < since + n * 0.8:
				return _on_line(n, _parking(n), 1.0, t)
			return _on_line(n, _round(n), _steady(t, since + n * 0.8, CARRY), t)
		T.Act.RIDE:
			if t < 3.0:
				var from := _round(n) if _great().carry_since >= 0.0 else _parking(n)
				var out_ := _on_line(n, from, 1.0, t)
				out_.at = (out_.at as Transform3D).translated(Vector3.DOWN * 9.0 * T.ease(t, 0.2, 3.0))
				out_["low"] = 9.0 * T.ease(t, 0.2, 3.0)
				return out_
			if t > 7.6 and t < 17.0 or t > 41.2 and t < 57.0:
				return _beside(n, t)
			if t > 60.5:
				return _on_line(n, _parking(n), _part(t, 60.5 + n * 0.4, 4.2) * 0.6 + 0.4, t)
			return {"seen": false}
		T.Act.BYE:
			var out_ := _on_line(n, _parking(n), 1.0, t)
			var under := T.ease(t, T.LAMPS + 2.0 + n * 0.7, T.BYE_LASTS - 1.5 + n * 0.4)
			out_["low"] = 6.0 * under * under
			out_.at = (out_.at as Transform3D).translated(Vector3.DOWN * out_.low)
			out_.seen = under < 0.99
			return out_
	return {"seen": false}


func _on_line(n: int, curve: Curve3D, go: float, t: float, from := 0.0) -> Dictionary:
	var long := curve.get_baked_length()
	var far := lerpf(from, long, go)
	var at := curve.sample_baked(far, true)
	var way := (curve.sample_baked(minf(far + 0.6, long), true) - curve.sample_baked(maxf(far - 0.6, 0.0), true)).normalized()
	var still := smoothstep(0.92, 1.0, go)
	if still > 0.0:
		var to := look if look.is_finite() else Vector3(-30, 4, -400)
		way = way.lerp((to - at).normalized() * Vector3(1, 0.6, 1), 0.75 * still).normalized()
	way = way.rotated(Vector3.UP, 0.05 * sin(t * 0.5 + n * 2.0))
	var lift := Ocean.height(at.x, at.z) * smoothstep(-2.0, 0.0, at.y) + 0.05 * sin(t * 0.9 + n)
	var back := func(s: float) -> Vector3:
		var p := curve.sample_baked(maxf(far - s, 0.0), true) + Vector3.UP * lift
		if far - s < 0.0:
			p += (curve.sample_baked(0.0) - curve.sample_baked(0.6)).normalized() * (s - far)
		return p + Vector3(0.20 * sin(s * 0.9 - t * 1.6 + n), 0.10 * sin(s * 1.1 - t * 1.3), 0) * smoothstep(0.0, 4.0, s) * (1.0 - 0.4 * smoothstep(0.9, 1.0, go))
	return {"at": Transform3D(Basis.looking_at(way, Vector3.UP), at + Vector3.UP * lift), "back": back, "pace": lerpf(0.9, 0.15, smoothstep(0.8, 1.0, go)), "seen": true, "still": still, "low": 0.0}


## When each of them jumps over us to the other side, in seconds of the ride. The last ones all together.
const OVER := [[10.4, 14.2, 43.0, 45.7, 50.3, 53.0, 55.6], [11.8, 15.6, 43.9, 46.5, 50.6, 53.7], [13.0, 16.3, 44.8, 50.9, 54.6]]
const LEAP := 1.25                   # so long it takes from the water to the middle of the jump

## Along beside her nose, in and out of her bow wave like dolphins, and now and then in one long leap right
## over the heads of whoever sits there.
func _dolphin(n: int, t: float) -> Vector3:
	var h := _great().motion.head_at(t)
	var side: float = [-1.0, 1.0, -1.0][n]
	var over := 0.0
	for at: float in OVER[n]:
		var x := (t - at) / LEAP
		side *= 1.0 - 2.0 * smoothstep(-1.0, 1.0, x)
		if absf(x) < 1.0:
			over = 1.0 - x * x
	var flat := Vector3(h.basis.x.x, 0, h.basis.x.z).normalized()
	var ahead := -Vector3(h.basis.z.x, 0, h.basis.z.z).normalized()
	var at: Vector3 = h.origin + flat * side * (31.0 + 4.0 * n) + ahead * lerpf([112.0, 124.0, 101.0][n], 83.0 + 3.0 * n, over)
	var beat := TAU * (t / 2.1 + n * 0.37)
	var seat := (h * Vector3(0, 13.0, -69.0)).y
	return Vector3(at.x, maxf(-1.5 + 6.5 * sin(beat) * (1.0 - over), lerpf(-1.5, seat + 6.5 + 1.5 * n, over)), at.z)


func _beside(n: int, t: float) -> Dictionary:
	if _great().motion == null:
		return {"seen": false}
	var at: Vector3 = _dolphin(n, t)
	var way: Vector3 = (_dolphin(n, t + 0.04) - _dolphin(n, t - 0.04)).normalized()
	return {"at": Transform3D(Basis.looking_at(way, Vector3.UP), at), "back": func(s: float) -> Vector3: return _dolphin(n, t - s / maxf(_great().motion.fast(t), 40.0)), "pace": 1.0, "seen": true, "still": 0.0, "low": 0.0}


## Where its head is and which way it looks, right now.
func pose(n: int) -> Transform3D:
	var it := where(n, _great().act, _great().t)
	return it.get("at", Transform3D(Basis.IDENTITY, PLACES[n] + Vector3.DOWN * 12.0))


## The three heads, for whoever wants to look at them. Empty when they aren't out.
func heads() -> PackedVector3Array:
	var out_ := PackedVector3Array()
	if on:
		for one in little.ones:
			out_.append(pose(one.n).origin)
	return out_


## 1 for a moment when it's this one's turn in the music by her face.
func _perk(n: int) -> float:
	if _great().act != T.Act.FACE:
		return 0.0
	var x := fposmod(_great().t, T.ROUND)
	var sum := 0.0
	for at: float in NOTES:
		sum = maxf(sum, T.between(x, at + n * 0.4, at + n * 0.4 + 0.12, at + n * 0.4 + 0.35, at + n * 0.4 + 1.3))
	return sum


func show(one: LittleOne, delta: float) -> void:
	var g := _great()
	var body := one.body
	var it := where(one.n, g.act, g.t)
	body.asleep = move_toward(body.asleep, 0.0, delta)
	body.gape = 0.0
	body.visible = it.seen
	var peer: int = fetching.get(one.n, 0)
	if peer > 0 and little.world.players.has(peer):
		it = _under(little.world.players[peer], one.n, g.t)
		body.visible = true
	if not body.visible:
		return
	body.fins = LittleBody.Fins.SWIM
	if it.has("home"):
		# First they go under where they are.
		if one.n >= _from.size():
			body.visible = false
			return
		body.pace = 0.5
		body.global_transform = _from[one.n].translated(Vector3.DOWN * 7.0 * T.ease(g.t, 0.0, DIVE)) * Transform3D(Basis(Vector3.RIGHT, -0.5 * smoothstep(0.0, 1.0, g.t)))
		body.follow(delta)
		return
	var perk := _perk(one.n)
	var at: Transform3D = it.at
	at.origin.y += 0.55 * perk
	at.basis = at.basis * Basis(Vector3.RIGHT, 0.45 * perk)
	body.global_transform = at
	one.at = at.origin
	one.seen = at.origin
	one.wet = true
	body.pace = it.pace
	body.awake = minf(glow + perk * 0.4, 1.0)
	body.flare = lerpf(0.35, maxf(open, perk), maxf(it.still, perk))
	body.purring = purr * it.still
	body.gaze = Vector2.ZERO
	if look.is_finite():
		var dir := (at.affine_inverse() * look).normalized()
		body.gaze = Vector2(dir.x, dir.y) * 1.1 if dir.z < 0.35 else Vector2.ZERO
	var first := body.shape.h * 0.62
	var neck := at * Vector3(0, 0, first)
	var back: Callable = it.back
	var low: float = it.low
	body.lay(func(s: float) -> Vector3:
		# Close behind the head it goes where the head points.
		return neck.lerp((back.call(s) as Vector3) + Vector3.DOWN * low, smoothstep(0.0, 2.2, s - first)) if s > first else neck)


## Under somebody who fell, on the way back to the pier.
func _under(who: Player, n: int, t: float) -> Dictionary:
	var at := who.global_position + Vector3.DOWN * 0.75
	var way := Vector3(0.6, 0.05, -52.0) - at
	way.y = 0.0
	way = way.normalized() if way.length_squared() > 0.1 else Vector3.FORWARD
	return {"at": Transform3D(Basis.looking_at(way, Vector3.UP), at + way * 1.6), "back": func(s: float) -> Vector3: return at + way * (1.6 - s) + Vector3(0.12 * sin(s * 0.9 - t * 4.0 + n), 0.10 * sin(s * 1.1 - t * 3.3), 0), "pace": 0.9, "seen": true, "still": 0.0, "low": 0.0}
