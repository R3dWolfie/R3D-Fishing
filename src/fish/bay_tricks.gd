class_name BayTricks
## What each of the thirteen does on the line. All of them end by themselves; finding the answer
## tires the fish a good deal more. Relaxed fishing asks for less.

## How much of the usual breath each has left for the rest of the fight, so that no fight got longer.
static var BREATH := {"sprat": 0.93, "butterbelly": 0.56, "grumpfish": 0.78, "noodle_eel": 1.1, "lantern_gob": 1.1, "moonjaw": 1.42, "blind_loach": 1.0,
	"twain": 0.6, "nightbloom": 0.6, "prismit": 1.1, "beadle": 0.7, "lampion": 0.58, "echo": 1.3}

const WHIZZ := 1.75              # seconds an empty ball flies about
const LEAP := 1.6                # and a Moonjaw over your head


static func make(kind: String) -> FishTrick:
	var t: FishTrick = null
	match kind:
		"sprat": t = Friends.new()
		"butterbelly": t = Ball.new()
		"grumpfish": t = Cross.new()
		"noodle_eel": t = Knot.new()
		"lantern_gob": t = Dark.new()
		"moonjaw": t = Leap.new()
		"blind_loach": t = Hole.new()
		"twain": t = Halves.new()
		"nightbloom": t = Umbrella.new()
		"prismit": t = Three.new()
		"beadle": t = Roll.new()
		"lampion": t = Rush.new()
		"echo": t = Copy.new()
		_: t = LegendTricks.make(kind)
	if t != null:
		t.kind = kind
		t.cost = 0.55 if LegendTricks.KINDS.has(kind) else 1.0
	return t


## Is there something this kind does?
static func has(kind: String) -> bool:
	return BREATH.has(kind) or LegendTricks.KINDS.has(kind)


## Where a ball without air is on its way round, `t` seconds after it let go. `home` is which way it goes
## and how far, in one number: the whole part is metres.
static func whizz(from: Vector3, home: float, level: float, t: float) -> Vector3:
	var s := clampf(t / WHIZZ, 0.0, 1.0)
	var far := floorf(home)
	var turn := (home - far) * TAU
	var way := Vector3(sin(turn), 0, cos(turn))
	var wide := 2.3 * pow(sin(PI * s), 0.8)
	var a := turn + s * TAU * 2.5
	var p := from + way * far * s + Vector3(cos(a), 0, sin(a)) * wide
	p.y = lerpf(from.y, level, s * s) + sin(s * 17.0) * 0.8 * sin(PI * s)
	return p


## A big jump from one side to the other. `high` is the top of it.
static func arc(from: Vector3, to: Vector3, high: float, t: float) -> Vector3:
	var s := clampf(t / LEAP, 0.0, 1.0)
	var p := from.lerp(to, s)
	var up := maxf(high - maxf(from.y, to.y), 1.0)
	p.y = lerpf(from.y, to.y, s) + up * 4.0 * s * (1.0 - s)
	return p


## A string of leaps from one place to another: how high it is `t` seconds after the start.
static func hops(t: float, each: float, high: float) -> float:
	var s := fposmod(t / each, 1.0)
	return high * 4.0 * s * (1.0 - s)


## Puddle Sprat: its friends hang on, two and two, and when they're all there they leap for you.
## Pull too hard and they drop off again.
class Friends extends FishTrick:
	const MOST := 4
	const HARD := 0.68
	const AIR := 1.05            # seconds a leap takes
	const HIGH := 1.9
	var _hard := 0.0
	var _more := false
	var _leap := -1.0            # how far into one, or below zero
	var _next := 0.75
	var _leaps := 3

	func flies() -> bool:
		return _leap >= 0.0

	func play(f: FishFight, delta: float) -> Variant:
		words = "Its friends want to come. Reel gently"
		if stage == Stage.TELL:
			if age > 0.55:
				go(Stage.ON)
				amount = 2.0
			return null
		if not _more and age > 1.7 and amount >= 2.0:
			_more = true
			amount = float(MOST)
			news += 1
		if _leap >= 0.0:
			_leap += delta
			f.bear(0.30 + 0.10 * float(reeling), delta)
			# Across in front of you, and a little nearer each time.
			var pace := minf(1.6 + 1.6 * float(reeling), maxf(0.0, distance() - 3.6) * 2.0)
			var next := at + (bearing().cross(Vector3.UP) * side * 4.4 - bearing() * pace) * delta
			next.y = top + hop(_leap)
			if _leap >= AIR:
				_leap = -1.0
				_next = 0.55
				next.y = top - 0.1
			return next
		_next -= delta
		if _next <= 0.0 and _leaps > 0 and amount > 0.0 and can_jump and distance() > 4.4 and distance() < 8.5:
			# Up to the top first, all of them behind it.
			f.bear(0.34, delta)
			var up := at + Vector3.UP * minf(8.0 * delta, top - at.y) - bearing() * 2.6 * delta
			if up.y >= top - 0.05:
				_leaps -= 1
				_leap = 0.0
				side = -side
			return up
		extra = 0.03 * amount
		along = 0.35 * amount          # they swim along, they're curious
		_hard = _hard + delta if f.tension > HARD and not relaxed else minf(0.0, _hard + delta)
		if _hard > 0.22 and amount > 0.0:
			amount -= 1.0
			_hard = -0.55
			jolt = 0.35
			news += 1
			if amount <= 0.0:
				extra = 0.0
				along = 0.0
				go(Stage.OFF)
		return null

	static func hop(t: float) -> float:
		return HIGH * 4.0 * (t / AIR) * (1.0 - t / AIR)


## Butterbelly: a ball on a string. Out with the line, out with the air.
class Ball extends FishTrick:
	const LEAK := [0.85, 0.74, 0.58, 0.36, 0.15, 0.07, 0.03]          # a second, for each click of the drag
	var _high := 0.0

	func ready(_f: FishFight) -> bool:
		return can_jump and at.y > top - 11.0

	func flies() -> bool:
		return stage in [Stage.ON, Stage.GOOD, Stage.BAD] or stage == Stage.TELL and at.y > top - 0.3

	func play(f: FishFight, delta: float) -> Variant:
		words = "Full of air. Let go until it's flat"
		match stage:
			Stage.TELL:
				amount = minf(1.0, age / 0.9)
				f.bear(0.34, delta)
				var next := at + (Vector3.UP * (0.8 + 9.0 * amount * amount) - bearing() * (3.0 if distance() > 9.0 else 0.0)) * delta
				next.y = minf(next.y, top + 0.15)
				if age > 0.9 and next.y >= top:
					go(Stage.ON)
					amount = 1.0
					_high = next.y - top
				return next
			Stage.ON:
				var leak: float = 0.02 if reeling and not relaxed else LEAK[f.drag]
				if relaxed:
					leak = 0.42
				amount -= leak * delta
				f.paying = leak > 0.2
				f.bear((0.74 if reeling else 0.30) - 0.16 * float(f.paying), delta)
				_high = lerpf(_high, 1.5 if reeling and not relaxed else 3.0 + 3.4 * (1.0 - amount), 1.0 - exp(-2.6 * delta))
				# The wind has it, and brings it over to where you can hear it hiss.
				var next := at + bearing().cross(Vector3.UP) * cos(age * 1.5) * 0.9 * delta - bearing() * clampf((distance() - 6.5) * 1.6, 0.0, 5.5) * delta
				next.y = top + _high + sin(age * 2.3) * 0.12
				if amount <= 0.0:
					go(Stage.GOOD)
					var home := goal - next
					amount = floorf(clampf(Vector2(home.x, home.z).length() - 1.6, 0.0, 16.0)) + clampf(fposmod(atan2(home.x, home.z) / TAU, 1.0), 0.0, 0.999)
					spot = next
				elif age > 5.0:
					go(Stage.BAD)
				return next
			Stage.GOOD:
				f.paying = true
				f.bear(0.10, delta)
				var next := BayTricks.whizz(spot, amount, top + 0.05, age)
				if age >= BayTricks.WHIZZ:
					next.y = top - 0.15
					over(f, 0.66, 2.5)
				return next
			_:
				# Nobody let it: it comes down by itself, a little at a time.
				f.bear(0.24, delta)
				amount = maxf(0.0, amount - delta * 0.7)
				var next := at - Vector3.UP * 2.6 * delta
				if next.y < top - 0.2 or age > 4.0:
					over(f, 0.16)
				return next


## Grumpfish: sits down with its back to you. Three tugs and it's too cross to stay, and tells you to your face.
class Cross extends FishTrick:
	const TUGS := 3.0
	const SAYS := 1.35           # seconds it hangs in the air to do it
	var _wait := 0.0
	var _out := 0.0
	var _seat := 0.0
	var _from := Vector3.ZERO

	func ready(_f: FishFight) -> bool:
		# Where the bottom is too far down it sits on nothing at all, just as stubbornly.
		_seat = at.y - 9.0
		return true

	func flies() -> bool:
		return stage == Stage.GOOD and _out > 0.0

	## Up out of the water fast, a while at the top, and down.
	static func rise(t: float) -> float:
		var s := clampf(t / SAYS, 0.0, 1.0)
		return smoothstep(0.0, 0.20, s) * (1.0 - smoothstep(0.80, 1.0, s))

	func play(f: FishFight, delta: float) -> Variant:
		words = "It won't budge. Tug, tug, tug"
		_wait -= delta
		match stage:
			Stage.TELL:
				f.paying = true
				f.bear(0.46, delta)
				f.direction = away - Vector3.UP
				var next := at + (away * 0.5 - Vector3.UP * 8.5) * delta
				next.y = maxf(next.y, maxf(bottom, _seat))
				if next.y <= maxf(bottom, _seat) + 0.05 or age > 2.2:
					go(Stage.ON)
					amount = 0.0
				return next
			Stage.ON:
				if _wait <= 0.0 and (tug or relaxed and reeling and _wait < -0.5):
					_wait = 0.26
					amount += 1.0 / TUGS
					jolt = 1.0
					f.tension = minf(0.82, f.tension + 0.30)
				f.bear(0.30 + (0.40 if reeling and not relaxed else 0.0), delta)
				if amount > 0.99 and _wait <= 0.0:
					go(Stage.GOOD)
					_out = 0.0
				elif age > 5.5:
					go(Stage.BAD)
				return Vector3(at.x, maxf(bottom, _seat), at.z)
			Stage.GOOD:
				f.bear(0.12, delta)
				if _out > 0.0:
					_out += delta
					var face := in_front(3.1) if angler != null else goal + away * 0.6
					var next := _from.lerp(face, smoothstep(0.0, 0.3, _out / SAYS))
					next.y = top + rise(_out) * maxf(1.3, holder().y + 1.05 - top) - 0.1
					amount = 1.0 + _out
					if _out > SAYS:
						over(f, 0.34, 2.0)
					return next
				var home := in_front(4.4) - at
				var next := at + (Vector3(home.x, 0, home.z) * 2.6 + Vector3.UP * 12.0) * delta
				if next.y >= top - 0.05 or age > 4.0:
					next.y = minf(next.y, top)
					_from = next
					if can_jump:
						_out = 0.01
						news += 1
					else:
						over(f, 0.34, 2.0)
				return next
			_:
				f.bear(0.3, delta)
				if age > 0.6:
					over(f, 0.07)
				return at


## Noodle Eel: round and round the line, and there's a knot in it. Look the way it goes round.
class Knot extends FishTrick:
	func ready(_f: FishFight) -> bool:
		return at.y < top - 1.0 and distance() > 4.0

	func twice() -> bool:
		return true

	func play(f: FishFight, delta: float) -> Variant:
		words = "A knot. Look the way it circles"
		var around := bearing().cross(Vector3.UP) * side
		spot = at + around * 3.0
		match stage:
			Stage.TELL:
				amount = 0.6 * smoothstep(0.2, 1.1, age)
				f.bear(0.42, delta)
				f.direction = around
				if age > 1.1:
					go(Stage.ON)
					amount = 0.6
				return at + around * sin(age / 1.1 * PI) * 1.6 * delta
			Stage.ON:
				var past := looks_past() * side
				if past > 0.17:
					amount -= 0.52 * delta
				elif relaxed:
					amount -= 0.22 * delta
				elif past < -0.12:
					amount = minf(1.0, amount + 0.3 * delta)
				f.direction = around
				f.bear(0.30 + 0.18 * amount + (0.16 + 0.24 * amount if reeling else 0.0), delta)
				if amount <= 0.0:
					go(Stage.GOOD)
				elif age > 5.5:
					go(Stage.BAD)
				var next := holder() + (at - holder()).rotated(Vector3.UP, -side * 1.7 / maxf(distance(), 4.0) * delta)
				return next + (goal - at).normalized() * (3.0 * (1.0 - amount) * f.reel_speed() * delta if reeling else 0.0)
			Stage.GOOD:
				f.bear(0.2, delta)
				if age > 0.8:
					over(f, 0.30, 2.0)
				return at + (goal - at).normalized() * (2.4 * delta if reeling else 0.0)
			_:
				f.bear(0.3, delta)
				if age > 0.5:
					over(f, 0.10)
				return at


## Lantern Gob: lights out. The rod nods when it moves; reel then, and not before. And then its
## lamp is on, right in front of you.
class Dark extends FishTrick:
	const BEAT := 1.0
	const WINDOW := 0.65
	const NODS := 3
	const MOST := 6
	const DASH := 0.7
	const FACE := 1.5            # seconds it looks at you
	var _beat := 0.0
	var _nods := 0
	var _answered := 0
	var _open := false
	var _held := false
	var _dash := 0.0
	var _dash_from := Vector3.ZERO

	func ready(_f: FishFight) -> bool:
		return at.y < top - 3.0

	func flies() -> bool:
		return stage == Stage.GOOD and age > DASH and can_jump

	func play(f: FishFight, delta: float) -> Variant:
		words = "Lights out. Reel when the rod nods"
		match stage:
			Stage.TELL:
				# Off, on, off, on, off.
				amount = float(age > 0.95 or fposmod(age, 0.42) > 0.27)
				f.bear(0.32, delta)
				if age > 1.15:
					go(Stage.ON)
					amount = 1.0
					_beat = BEAT * 0.45
					_nods = 0
					_answered = 0
					_open = false
				return at
			Stage.ON:
				_beat += delta
				if _beat >= BEAT:
					_beat = 0.0
					_nods += 1
					_open = true
					_held = reeling
					jolt = 1.0
					f.tension = minf(0.62, f.tension + 0.34)
				_held = _held and reeling
				if _open and reeling and (not _held or relaxed):
					_open = false
					_answered += 1
					_dash = 0.3
				if _beat > WINDOW:
					_open = false
				f.bear(0.16 + (0.40 if reeling and _dash <= 0.0 else 0.0), delta)
				var next := at
				if _dash > 0.0:
					_dash -= delta
					next = at + (in_front(8.0) - at) * minf(1.0, delta)
				if _answered >= NODS and _dash <= 0.0:
					go(Stage.GOOD)
					_dash_from = next
				elif _nods >= MOST:
					go(Stage.BAD)
				return next
			Stage.GOOD:
				# All the way in the dark, and then its lamp is on right in front of you.
				f.bear(0.10, delta)
				amount = 1.0 if age < DASH else 0.0
				var front := in_front(2.9) if angler != null else goal + away
				if age > DASH + FACE:
					over(f, 0.40, 2.0)
					return Vector3(front.x, top - 0.1, front.z)
				var up := smoothstep(DASH, DASH + 0.22, age) * (1.0 - smoothstep(DASH + FACE - 0.3, DASH + FACE, age))
				front.y = top - 0.35 + up * (maxf(1.0, holder().y + 0.75 - top) if can_jump else 0.3)
				return _dash_from.lerp(front, smoothstep(0.0, DASH, age))
			_:
				amount = 0.0
				f.bear(0.3, delta)
				if age > 0.7:
					over(f, 0.10)
				return at + away * 1.5 * delta


## Moonjaw: off it goes, back it comes, and over your head. Turn round with it.
class Leap extends FishTrick:
	const LOOK := 2.6
	var _from := Vector3.ZERO
	var _seen := 0.0
	var _far := 0.0

	func ready(_f: FishFight) -> bool:
		return can_jump and at.y > top - 17.0 and open_sky() and beyond(8.0).is_finite()

	func flies() -> bool:
		return stage == Stage.ON and amount < 0.5

	func play(f: FishFight, delta: float) -> Variant:
		words = "Over your head. Turn round with it"
		match stage:
			Stage.TELL:
				if age < 0.95:
					# A run first, for the speed.
					f.paying = true
					f.bear(0.56, delta)
					f.direction = away
					_far = 0.0
					return at + (away * (9.0 if distance() < 17.0 else 1.0) + Vector3.UP * (top - 1.6 - at.y) * 2.4) * delta
				# And back, faster than the line.
				f.paying = false
				f.bear(0.09, delta)
				f.direction = -away
				_far = move_toward(_far, 14.0, delta * 30.0)
				var next := at - bearing() * _far * delta
				next.y = lerpf(at.y, top - 0.35, 1.0 - exp(-4.0 * delta))
				if distance() < 6.5 or age > 4.0:
					var there := beyond(8.0)
					if not there.is_finite():
						over(f, 0.1)
						return next
					go(Stage.ON)
					amount = 0.0
					spot = there
					_from = next
					_seen = 0.0
				return next
			Stage.ON:
				if amount < 0.5:
					f.bear(0.14, delta)
					if age >= BayTricks.LEAP:
						amount = 1.0
						age = 0.0
						news += 1
						if angler != null:
							angler.turn_round(spot)
						return spot
					return BayTricks.arc(_from, spot, holder().y + 5.0, age)
				var front := absf(looks_past()) < 0.7
				_seen = _seen + delta if front else 0.0
				f.bear(0.32 if front or relaxed else 0.84, delta)
				f.direction = away
				if _seen > 0.12:
					go(Stage.GOOD)
				elif age > (4.0 if relaxed else LOOK):
					go(Stage.BAD)
				return at + bearing() * (0.4 if front else 2.4) * delta
			Stage.GOOD:
				f.bear(0.28, delta)
				if age > 0.8:
					over(f, 0.38, 2.5)
				return at
			_:
				f.bear(0.6, delta)
				if age > 0.4:
					over(f, 0.14)
				return at + bearing() * 2.0 * delta


## Blind Loach: down into a hole. When nothing moves it comes all the way up to listen.
class Hole extends FishTrick:
	const QUIET := 1.9
	const LISTENS := 1.9
	var _aim_was := Vector3.ZERO
	var _in := false
	var _duck := 0.0

	func ready(_f: FishFight) -> bool:
		return at.y < top - 0.8

	func flies() -> bool:
		return stage != Stage.OFF        # its way is worked out, the rock has no say

	## A dark corner in the rock, not far down.
	func _wall() -> Vector3:
		if angler == null:
			return at + away * 1.5
		var space := angler.player.get_world_3d().direct_space_state
		var from := Vector3(goal.x, minf(at.y, goal.y - 1.2), goal.z)
		var best := Vector3.INF
		for i in 16:
			var way := Vector3(sin(i * TAU / 8.0), -0.25 - 0.45 * float(i >= 8), cos(i * TAU / 8.0)).normalized()
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 6.0, World.ROCK))
			if not hit.is_empty() and (not best.is_finite() or absf(from.distance_to(hit.position) - 2.6) < absf(from.distance_to(best) - 2.6)):
				best = hit.position - way * 0.10
		return best if best.is_finite() else from - Vector3.UP * 1.5

	func play(f: FishFight, delta: float) -> Variant:
		words = "It hides. Keep still until it comes out"
		var turned := aim.angle_to(_aim_was) / maxf(delta, 0.001) if _aim_was != Vector3.ZERO else 0.0
		_aim_was = aim
		var ear := Vector3(goal.x, top + 0.22, goal.z)
		match stage:
			Stage.TELL:
				if not _in:
					_in = true
					spot = _wall()
				f.bear(0.44, delta)
				f.paying = true
				var next := at.move_toward(spot, 9.0 * delta)
				if next.distance_to(spot) < 0.05 or age > 1.2:
					go(Stage.ON)
					amount = 0.0
				return next
			Stage.ON:
				var noisy := (reeling or raising or turned > 1.4) and not relaxed
				_duck = maxf(0.0, _duck - delta)
				if noisy and amount < 1.0:
					if amount > 0.15:
						_duck = 0.35
						jolt = 0.4
					amount = maxf(0.0, amount - 4.5 * delta)
				elif _duck <= 0.0:
					amount += delta / QUIET
				f.bear(0.66 if reeling and amount < 1.0 and not relaxed else 0.18, delta)
				if amount >= 1.0:
					# Its whole head is out, and it listens. Now.
					words = "Now reel"
					if reeling or raising or relaxed and amount > 1.4:
						go(Stage.GOOD)
						jolt = 0.7
					elif amount > 1.0 + LISTENS / QUIET:
						amount = 0.0
				if age > 8.0:
					go(Stage.BAD)
				return spot.lerp(ear, smoothstep(0.0, 1.0, amount))
			Stage.GOOD:
				f.bear(0.34, delta)
				if age > 0.6:
					_in = false
					over(f, 0.36, 2.5)
				var up := ear
				up.y = ear.y + 0.75 * sin(PI * clampf(age / 0.6, 0.0, 1.0)) - 0.3 * age / 0.6
				return up
			_:
				f.bear(0.3, delta)
				if age > 0.5:
					_in = false
					over(f, 0.12)
				return at.move_toward(goal - Vector3.UP * 0.6, 4.0 * delta)


## Twain: one half goes left, one goes right, each leaping for itself. Hold the middle and both come home.
class Halves extends FishTrick:
	const APART := 3.0
	const CLAP := 0.85
	var _way := 0.0

	func ready(f: FishFight) -> bool:
		return near_top(f) and distance() > 4.5

	func flies() -> bool:
		return stage == Stage.GOOD

	## How far each half is from the middle.
	static func width(stage_: int, age_: float) -> float:
		match stage_:
			Stage.ON: return APART * smoothstep(0.0, 0.7, age_)
			Stage.GOOD: return APART * (1.0 - pow(clampf(age_ / 0.42, 0.0, 1.0), 1.6))
			Stage.BAD: return APART * (1.0 - smoothstep(0.0, 0.7, age_))
		return 0.0

	func play(f: FishFight, delta: float) -> Variant:
		words = "It came apart. Look at the middle"
		var across := bearing().cross(Vector3.UP)
		match stage:
			Stage.TELL:
				f.bear(0.4, delta)
				var next := comes(7.0, delta)
				if age > 0.5 and next.distance_to(in_front(7.0)) < 0.3 or age > 1.5:
					go(Stage.ON)
					amount = 0.0
				return next
			Stage.ON:
				# The middle wanders, so you have to go along with it.
				_way = cos(age * 1.25 + side) * 1.9 * side
				var off := absf(looks_beside())
				var good := off < maxf(1.4, distance() * 0.12)
				amount = clampf(amount + (delta / 1.6 if good else (delta / 3.2 if relaxed else -0.2 * delta)), 0.0, 1.0)
				f.direction = across * (1.0 if looks_beside() < 0.0 else -1.0)
				f.bear(0.40 + 0.10 * float(reeling) + (0.0 if good or relaxed else 0.18), delta)
				if amount >= 1.0:
					go(Stage.GOOD)
				elif age > 5.5:
					go(Stage.BAD)
				var next := at + across * _way * delta - bearing() * (3.6 * f.reel_speed() * delta if reeling and good and distance() > 6.5 else 0.0)
				next.y = top - 0.05
				return next
			Stage.GOOD:
				f.bear(0.16, delta)
				# They meet in the air, and that's one fish again.
				var next := at
				next.y = top + 1.5 * sin(PI * clampf(age / CLAP, 0.0, 1.0)) - 0.05
				if age > CLAP:
					over(f, 0.5, 2.5)
				return next
			_:
				f.bear(0.3, delta)
				if age > 0.7:
					over(f, 0.15)
				return at


## Nightbloom: open it drags like an umbrella, shut it comes along. In the end the wind gets under it.
class Umbrella extends FishTrick:
	const OPEN := 1.1
	const SHUT := 1.0
	const BEATS := 3
	const BLOWN := 1.5
	var _good := 0.0
	var _bad := 0.0

	func ready(f: FishFight) -> bool:
		return near_top(f)

	func flies() -> bool:
		return stage == Stage.GOOD

	func play(f: FishFight, delta: float) -> Variant:
		words = "Reel only while it's shut"
		match stage:
			Stage.TELL:
				amount = 0.45 * sin(clampf(age / 0.6, 0.0, 1.0) * PI)
				f.bear(0.32, delta)
				var next := comes(8.5, delta)
				if age > 0.6 and next.distance_to(in_front(8.5)) < 0.3 or age > 1.5:
					go(Stage.ON)
					_good = 0.0
					_bad = 0.0
				return next
			Stage.ON:
				var t := fposmod(age, OPEN + SHUT)
				amount = smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(OPEN - 0.2, OPEN + 0.05, t))
				var open := amount > 0.5
				if reeling:
					if open:
						_bad += delta
					else:
						_good += delta
				f.bear((0.88 if open and not relaxed else 0.42) if reeling else (0.36 if open else 0.2), delta)
				f.direction = away
				if age > (OPEN + SHUT) * BEATS - 0.1 or _good > SHUT * 1.25 and _good > _bad and not open:
					go(Stage.GOOD if _good > _bad or relaxed else Stage.BAD)
				var next := at + (away * (0.5 if reeling else 0.9) if open else -bearing() * (6.8 * f.reel_speed() if reeling and distance() > 5.0 else 0.0)) * delta
				next.y = top + 0.10 * amount
				return next
			Stage.GOOD:
				# Inside out, up into the air, and down again where you stand.
				f.bear(0.10, delta)
				amount = 2.0 * smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(BLOWN - 0.45, BLOWN - 0.05, age))
				var next := at + (in_front(5.2) - at) * minf(1.0, delta * 2.4)
				next.y = top + 2.3 * sin(PI * pow(clampf(age / BLOWN, 0.0, 1.0), 0.7))
				if age > BLOWN:
					over(f, 0.6, 2.0)
				return next
			_:
				f.bear(0.3, delta)
				if age > 0.4:
					over(f, 0.12)
				return at


## Prismit: three of it, all leaping, and one is real. The real one has the float.
class Three extends FishTrick:
	const PICK := 0.7
	const LEAP_EACH := 1.25
	const HIGH := 1.7
	var _real := 0               # -1 left, 0 middle, 1 right
	var _left := 7               # which of the three are still there, a bit for each
	var _picked := 9
	var _held := 0.0

	func ready(f: FishFight) -> bool:
		return near_top(f) and (distance() > 5.0 or cost < 1.0)

	func flies() -> bool:
		return stage == Stage.GOOD

	func twice() -> bool:
		return true

	## How far they are from each other: always wide enough to look at one of them.
	static func gap(far: float) -> float:
		return clampf(far * 0.24, 2.0, 4.0)

	static func pack(real: int, left: int) -> float:
		return float((real + 1) + left * 4)

	static func real_of(packed: float) -> int:
		return clampi(roundi(packed) % 4 - 1, -1, 1)

	static func there(packed: float, who: int) -> bool:
		return (roundi(packed) / 4) & (1 << (who + 1)) != 0

	func play(f: FishFight, delta: float) -> Variant:
		words = "Three of them. Look where the float goes"
		match stage:
			Stage.TELL:
				f.bear(0.36, delta)
				var next := comes(6.6, delta)
				if age > 0.4 and next.distance_to(in_front(6.6)) < 0.3 or age > 1.5:
					go(Stage.ON)
					_real = _rng.randi_range(-1, 1)
					_left = 7
					_held = 0.0
					_picked = 9
					spot = Vector3(at.x, top + 0.26, at.z)
					amount = pack(_real, _left)
				return next
			Stage.ON:
				f.bear(0.32 + 0.12 * float(reeling), delta)
				var across := bearing().cross(Vector3.UP)
				# The real one takes the float along, the others can't.
				spot = Vector3(at.x, top + 0.26, at.z) - bearing() * 1.3 + across * _real * gap(distance()) * 0.72 * smoothstep(0.4, 1.2, age)
				var off := looks_beside() / gap(distance())
				var pick := 0 if absf(off) < 0.48 else (1 if off > 0.0 else -1)
				if not there(amount, pick) or age < 0.6:
					pick = 9
				_held = _held + delta if pick == _picked and pick != 9 else 0.0
				_picked = pick
				if relaxed and age > 2.4:
					pick = _real
					_held = PICK
				if _held >= PICK:
					_held = 0.0
					if pick == _real:
						go(Stage.GOOD)
						return at
					_left &= ~(1 << (pick + 1))
					amount = pack(_real, _left)
					jolt = 0.4
					if _left == 1 << (_real + 1):
						go(Stage.BAD)
				if age > 6.0:
					go(Stage.BAD)
				return at
			Stage.GOOD:
				f.bear(0.2, delta)
				if age > 0.9:
					over(f, 0.36, 2.2)
				return at
			_:
				f.bear(0.3, delta)
				if age > 0.4:
					over(f, 0.14)
				return at


## Beadle: rolls itself up and rolls downhill. Let it, and it has so much speed that it comes up
## out of the water as a wheel, hops along the top and falls over like a coin.
class Roll extends FishTrick:
	const FAR := 5.5
	const UP := 0.75             # seconds from the bottom to the top
	const HOPS := 1.25           # and along it
	const SPIN := 0.8            # and round and round until it lies down
	var _pace := 0.0
	var _rolled := 0.0
	var _way := Vector3.ZERO
	var _from := Vector3.ZERO

	func ready(_f: FishFight) -> bool:
		return can_jump and at.y - bottom < 14.0 and distance() < 40.0

	func flies() -> bool:
		return stage == Stage.GOOD

	func _downhill() -> Vector3:
		if angler == null:
			return away
		var land := angler.player.world.terrain
		var fall := Vector3(land.height(at.x - 1.0, at.z) - land.height(at.x + 1.0, at.z), 0, land.height(at.x, at.z - 1.0) - land.height(at.x, at.z + 1.0))
		# On the flat it rolls away from you.
		return (fall * 1.5 + away * 0.35).normalized()

	## From the bottom at `from` to where it lies down at `to`, on the water at height `level`. It
	## comes in from the side, so you see the whole wheel.
	static func wheel(from: Vector3, to: Vector3, level: float, t: float) -> Vector3:
		var way := Vector3(from.x - to.x, 0, from.z - to.z).normalized()
		var beside := to + way.cross(Vector3.UP) * 5.6 + way * 1.6
		if t < UP:
			var s := t / UP
			var p := from.lerp(beside, s)
			p.y = lerpf(from.y, level, s * s * (3.0 - 2.0 * s))
			return p
		var s := clampf((t - UP) / HOPS, 0.0, 1.0)
		var p := beside.lerp(to, s)
		# Three hops, each half as high as the one before.
		var n := mini(2, floori(s * 3.0))
		p.y = level + BayTricks.hops(s, 1.0 / 3.0, 1.7 * pow(0.55, n)) if s < 1.0 else level
		return p

	func play(f: FishFight, delta: float) -> Variant:
		words = "Let it roll"
		match stage:
			Stage.TELL:
				amount = minf(1.0, age / 0.4)
				f.paying = true
				f.bear(0.34, delta)
				var next := at - Vector3.UP * (1.0 + 10.0 * amount) * delta
				next.y = maxf(next.y, bottom)
				if age > 0.4 and next.y <= bottom + 0.05 or age > 2.0:
					go(Stage.ON)
					amount = 1.0
					_pace = 1.5
					_rolled = 0.0
					_way = _downhill()
				return next
			Stage.ON:
				var loose := not reeling and f.drag <= 4 or relaxed
				_pace = move_toward(_pace, 7.0 if loose else 1.3, delta * (6.0 if loose else 8.0))
				f.paying = loose
				f.bear(0.22 if loose else 0.76, delta)
				_way = _way.slerp(_downhill(), 1.0 - exp(-3.0 * delta)) if _way.dot(_downhill()) > -0.9 else _downhill()
				f.direction = _way
				_rolled += _pace * delta
				var next := at + _way * _pace * delta
				next.y = bottom
				# How far it has come, for the ones who see it roll.
				amount = 1.0 + _rolled
				if _rolled >= FAR:
					go(Stage.GOOD)
					_from = next
					spot = in_front(4.6) if angler != null else goal + away * 2.0
				elif age > 5.0:
					go(Stage.BAD)
				return next
			Stage.GOOD:
				f.paying = age < UP
				f.bear(0.14, delta)
				var next := wheel(_from, spot, top, age)
				if age > UP + HOPS + SPIN:
					over(f, 0.62, 3.0)
				return next
			_:
				f.bear(0.3, delta)
				if age > 0.4:
					over(f, 0.12)
				return at


## Lampion: it comes at you faster than the line. Wind, and it ends on the tip of your rod like a
## lantern. Or it's past you and pulls from behind.
class Rush extends FishTrick:
	const PACE := 5.8
	const HANGS := 1.35
	var _line := 0.0
	var _behind := false
	var _from := Vector3.ZERO

	func ready(_f: FishFight) -> bool:
		return can_jump and distance() > 5.5

	func flies() -> bool:
		return stage == Stage.GOOD

	func play(f: FishFight, delta: float) -> Variant:
		words = "Here it comes. Wind"
		match stage:
			Stage.TELL:
				f.bear(0.3, delta)
				if age > 0.5:
					go(Stage.ON)
					_line = distance()
					amount = 0.0
				return at + (away * sin(age / 0.5 * PI) * 0.8 + Vector3.UP * minf(4.0, (top - at.y) * 4.0)) * delta
			Stage.ON:
				var wind := (PACE + 1.6) * f.reel_speed() if reeling else 0.0
				_line -= wind * delta
				var far := distance() - PACE * delta
				var slack := maxf(0.0, _line - far)
				_line = maxf(_line, far)
				amount = clampf(slack / 6.0, 0.0, 1.0)
				f.bear(0.42 if slack < 0.3 else 0.07, delta)
				f.direction = -away
				var next := at - bearing() * PACE * delta
				next.y = lerpf(at.y, top + 0.05, 1.0 - exp(-4.0 * delta))
				if far < 3.6:
					if amount < 0.36 or relaxed:
						go(Stage.GOOD)
						_from = next
					else:
						spot = beyond(5.5)
						go(Stage.BAD)
				return next
			Stage.GOOD:
				# All the way up the line. It had not thought this far ahead.
				f.bear(0.10, delta)
				var tip := angler.player.rod_tip() - Vector3.UP * 0.22 if angler != null else goal + Vector3.UP * 1.8
				var next := _from.lerp(tip, smoothstep(0.0, 0.35, age))
				next.y += 0.7 * sin(PI * clampf(age / 0.35, 0.0, 1.0))
				if age > HANGS:
					next = in_front(3.0) if angler != null else goal + away * 0.4
					next.y = top - 0.05
					over(f, 0.85, 1.0)
				return next
			_:
				if not spot.is_finite():
					f.bear(0.5, delta)
					if age > 0.7:
						over(f, 0.2)
					return at + away.cross(Vector3.UP) * side * 4.0 * delta
				var next := at.move_toward(Vector3(spot.x, at.y, spot.z), 7.5 * delta)
				if not _behind and Vector2(next.x - spot.x, next.z - spot.z).length() > 0.1:
					f.bear(0.12, delta)
					next.y = minf(at.y, top - 1.1)
					age = minf(age, 0.5)
				else:
					if not _behind:
						_behind = true
						jolt = 1.0
						if angler != null:
							angler.turn_round(spot)
					f.bear(0.62, delta)
					if age > 0.9:
						_behind = false
						over(f, 0.35)
				return next


## Echo: stands up in the water and does what you did two seconds ago. Do nothing, and neither does it.
class Copy extends FishTrick:
	const LATE := 2.0
	const CALM := 1.4
	const FALLS := 1.4
	var _did: Array = []         # [when, reeled, lifted, turned]
	var _aim_was := Vector3.ZERO
	var _still := 0.0
	var _hop := 0.0

	func ready(f: FishFight) -> bool:
		return near_top(f)

	func flies() -> bool:
		return stage == Stage.ON

	func play(f: FishFight, delta: float) -> Variant:
		words = "It copies you. Do nothing"
		var turned := 0.0
		if _aim_was != Vector3.ZERO:
			turned = clampf(wrapf(atan2(-_aim_was.x, -_aim_was.z) - atan2(-aim.x, -aim.z), -PI, PI) / maxf(delta, 0.001), -2.5, 2.5)
		_aim_was = aim
		var stands := in_front(7.6) if angler != null else goal + away * 3.5
		match stage:
			Stage.TELL:
				f.bear(0.32, delta)
				var next := at.move_toward(stands, maxf(14.0, at.distance_to(stands) * 1.4) * delta)
				if age > 0.7 and next.distance_to(stands) < 0.2 or age > 1.8:
					go(Stage.ON)
					_did.clear()
					_still = 0.0
				return next
			Stage.ON:
				_did.append([age, reeling, raising, turned])
				var then: Array = [0.0, false, false, 0.0]
				while not _did.is_empty() and float(_did[0][0]) <= age - LATE:
					then = _did.pop_front()
				var me := reeling or raising or absf(turned) > 0.5
				var it: bool = then[1] or then[2] or absf(then[3]) > 0.5
				_still = _still + delta if not me and not it or relaxed and not raising else 0.0
				# What it does, as a number for everybody: 1 paddles off, 2 hops, 3 left, 4 right.
				amount = 1.0 if then[1] else (2.0 if then[2] else (0.0 if absf(then[3]) <= 0.5 else (4.0 if then[3] > 0.0 else 3.0)))
				# And whether you're doing something it hasn't got to yet.
				spot = at + Vector3.UP * (2.0 if me else 0.5)
				var way := away * 2.6 * float(then[1]) + bearing().cross(Vector3.UP) * float(then[3]) * 1.3
				if then[2] and _hop <= 0.0:
					_hop = 0.6
				_hop = maxf(0.0, _hop - delta)
				f.direction = way if way != Vector3.ZERO else away * 0.1
				f.paying = then[1]
				f.bear(0.2 + 0.24 * float(reeling) + 0.24 * float(it) + 0.2 * float(reeling and it), delta)
				if _still > (2.4 if relaxed else CALM):
					amount = 0.0
					go(Stage.GOOD)
				elif age > 8.0:
					go(Stage.BAD)
				var next := at + way * delta - bearing() * (2.8 * f.reel_speed() * delta if reeling and distance() > 6.4 else 0.0)
				next.y = top + 1.0 * sin(PI * _hop / 0.6)
				return next
			Stage.GOOD:
				# Nothing to copy. It waits a bit, and then it just falls over.
				f.bear(0.12, delta)
				if age > FALLS:
					over(f, 0.40, 2.5)
				return at
			_:
				f.bear(0.3, delta)
				if age > 0.4:
					over(f, 0.12)
				return at