class_name LegendTricks
## What the six old ones do on the line. The rules are those of the bay (FishTrick), only that
## these do it two or three times, and one of them the whole time.

const KINDS := ["mother", "thief", "sunday", "mayor", "nobody", "kettle"]


static func make(kind: String) -> FishTrick:
	match kind:
		"mother": return Heave.new()
		"thief": return Hats.new()
		"sunday": return Doze.new()
		"mayor": return Cork.new()
		"nobody": return Empty.new()
		"kettle": return Boil.new()
	return null


## Old Mother Sprat: the small ones are in harness, two by two, and pull her along the top of the
## water like a sleigh, right past in front of you. All together, and in between they have to breathe.
class Heave extends FishTrick:
	const PULL := 1.15
	const REST := 1.15
	const BEATS := 4
	const LANDS := 1.35
	const FAR := 8.0
	var _good := 0.0
	var _bad := 0.0
	var _speed := 0.0
	var _from := Vector3.ZERO

	func begin(id: int, size: float, setting: int) -> void:
		super(id, size, setting)
		turns = 3

	func ready(f: FishFight) -> bool:
		return near_top(f)

	func flies() -> bool:
		return stage == Stage.GOOD

	## Which way the team goes: across in front of us.
	func along_here() -> Vector3:
		return bearing().cross(Vector3.UP) * side

	func play(f: FishFight, delta: float) -> Variant:
		words = "They all pull. Reel when they stop"
		var out := in_sight(FAR, 2.4)
		match stage:
			Stage.TELL:
				f.bear(0.40, delta)
				spot = at + along_here() * 6.0
				var next := comes(out, delta)
				if age > 1.0 and next.distance_to(in_front(out)) < 0.4 or age > 2.0:
					go(Stage.ON)
					_good = 0.0
					_bad = 0.0
					_speed = 0.0
				return next
			Stage.ON:
				var t := fposmod(age, PULL + REST)
				var pulls := t < PULL
				amount = sin(PI * t / PULL) if pulls else 0.0
				# Which way they go, for everybody who draws them.
				spot = at + along_here() * 6.0
				if reeling:
					if pulls:
						_bad += delta
					else:
						_good += delta
				f.direction = along_here()
				f.paying = pulls
				f.bear((0.96 if reeling and not relaxed else 0.60) if pulls else (0.46 if reeling else 0.18), delta)
				if age > (PULL + REST) * BEATS or _good > REST * 1.9 and not pulls:
					if _good > _bad or relaxed:
						go(Stage.GOOD)
						_from = at
						jolt = 1.0
					else:
						go(Stage.BAD)
				# She glides on for a while when they stop.
				_speed = lerpf(_speed, 3.4 if pulls else 0.35, 1.0 - exp(-(3.2 if pulls else 1.9) * delta))
				var next := at + along_here() * _speed * delta
				var far := distance() + (1.1 * amount if pulls else -(3.2 * f.reel_speed() if reeling else 0.0)) * delta
				far = clampf(far, out - 0.9, out + 2.6)
				var flat := Vector3(next.x - holder().x, 0, next.z - holder().z).normalized() * far
				return Vector3(holder().x + flat.x, top - 0.15, holder().z + flat.z)
			Stage.GOOD:
				# They have all let go at once.
				f.bear(0.10, delta)
				var s := clampf(age / LANDS, 0.0, 1.0)
				var down := in_front(in_sight(4.6, 1.8)) if angler != null else goal + away * 2.0
				var next := _from.lerp(down - along_here() * 1.6, s)
				next.y = top + 2.3 * 4.0 * s * (1.0 - s) - 0.1
				if age > LANDS:
					over(f, 0.34, 2.5)
				return next
			_:
				f.bear(0.4, delta)
				f.paying = true
				if age > 0.8:
					over(f, 0.10)
				return at + (bearing() + along_here()) * 2.4 * delta


## The Hat Thief: three hats on the water, and it's under one of them. That one wobbles.
class Hats extends BayTricks.Three:
	func begin(id: int, size: float, setting: int) -> void:
		super(id, size, setting)
		turns = 3

	func play(f: FishFight, delta: float) -> Variant:
		var now: Variant = super(f, delta)
		words = "Three hats, one fish. Look at the one that wobbles"
		return now


## Sunday: asleep the whole time. Pull hard or long and it stirs; let it be and it snores on.
class Doze extends FishTrick:
	const STIRS := 3
	const LIES := 1.25               # so far behind the edge its middle stays, where one can see it sleep
	var _swell := 0.0
	var _hold := 0.0
	var _woken := 0

	func step(f: FishFight, delta: float) -> Variant:
		words = "Shh. Reel a little, then wait"
		age += delta
		_swell += delta
		if stage == Stage.OFF:
			go(Stage.ON)
			f.rest(999.0)
		f.rest(999.0)
		f.direction = away * 0.1
		if stage == Stage.BAD:
			# One eye, a yawn, and off to somewhere quieter.
			f.bear(0.30, delta)
			f.paying = true
			amount = 1.0
			if age > 2.4:
				_woken += 1
				if _woken >= STIRS:
					f.leaves = "Sunday woke up and went to sleep somewhere else"
				go(Stage.ON)
				amount = 0.0
				_hold = 0.0
			return at + (bearing() * 3.4 * smoothstep(1.1, 1.6, age) + Vector3.UP * minf(1.0, (top - at.y) * 2.0)) * delta
		_hold = minf(_hold + delta, 2.4) if reeling else maxf(0.0, _hold - delta * 2.6)
		var load := 0.14 + 0.24 * _hold + (0.30 if raising else 0.0)
		if relaxed:
			load = minf(load, 0.40)
		f.bear(load, delta)
		var pulled := maxf(0.0, f.tension - 0.44) * 3.4 + (0.6 if tug else 0.0)
		amount = clampf(amount + (pulled if pulled > 0.0 else -0.30) * delta, 0.0, 1.0)
		if amount >= 1.0:
			go(Stage.BAD)
			jolt = 0.6
			return at
		var there := in_front(in_sight(3.4, LIES)) if angler != null else goal
		var next := at + (there - at).limit_length(1.0) * ((1.5 if at.distance_to(there) < 3.0 else 2.4) * f.reel_speed() if reeling else 0.0) * delta
		# The swell has it, a little this way and a little that way.
		next += bearing().cross(Vector3.UP) * 0.30 * sin(_swell * 0.55) * delta
		next.y = lerpf(at.y, top - 0.05, 1.0 - exp(-1.2 * delta))
		if Vector2(next.x - there.x, next.z - there.z).length() < 0.9:
			amount = 0.0
			f.give_up(next, away)
		return next


## The Mayor: too fat for the gap between two posts. Out with him like a cork, and then he's a
## Butterbelly with too much air, only more of it.
class Cork extends BayTricks.Ball:
	const TUGS := 3
	var _tugs := 0
	var _wait := 0.0
	var _stuck := false

	func begin(id: int, size: float, setting: int) -> void:
		super(id, size, setting)
		turns = 2

	func flies() -> bool:
		return not _stuck and super()

	func play(f: FishFight, delta: float) -> Variant:
		if stage == Stage.TELL and age < delta * 1.5:
			_stuck = true
			_tugs = 0
		if stage == Stage.ON and _stuck:
			words = "He's stuck. Tug, tug, tug"
			_wait -= delta
			if _wait <= 0.0 and (tug or relaxed and reeling and _wait < -0.4):
				_wait = 0.28
				_tugs += 1
				jolt = 1.0
				f.tension = minf(0.85, f.tension + 0.30)
			f.bear(0.34 + (0.38 if reeling and not relaxed else 0.0), delta)
			amount = 2.0 + float(_tugs) / TUGS
			if _tugs >= TUGS and _wait <= 0.0 or age > 6.0:
				_stuck = false
				age = 0.0
				amount = 1.0
				_high = 0.4
				news += 1
			return Vector3(at.x, top - 0.25, at.z)
		var now: Variant = super(f, delta)
		if stage == Stage.TELL:
			words = "He's stuck. Tug, tug, tug"
			if angler != null and now != null:
				# Between his posts, but where one can see him.
				var there := in_front(in_sight(4.4, 0.7))
				now = Vector3(there.x, now.y, there.z).lerp(now, exp(-4.0 * delta))
		return now


## Nobody: the line goes empty. It isn't.
class Empty extends FishTrick:
	const WINDS := 1.7               # so much reeling, believing in it
	const DOUBTS := 3.4
	const STANDS := 1.9
	var _wound := 0.0

	func begin(id: int, size: float, setting: int) -> void:
		super(id, size, setting)
		turns = 3

	func ready(f: FishFight) -> bool:
		return near_top(f)

	func flies() -> bool:
		return stage == Stage.GOOD

	func play(f: FishFight, delta: float) -> Variant:
		words = "Nobody there? Wind anyway"
		match stage:
			Stage.TELL:
				f.bear(0.07, delta)
				if age > 0.8:
					go(Stage.ON)
					_wound = 0.0
				return comes(11.0, delta)
			Stage.ON:
				f.bear(0.07, delta)
				if reeling:
					_wound += delta
				elif _wound > 0.0:
					_wound = maxf(0.0, _wound - delta * 0.4)
				amount = _wound / WINDS
				if _wound >= WINDS:
					go(Stage.GOOD)
				elif age > DOUBTS:
					if relaxed:
						go(Stage.GOOD)
					else:
						go(Stage.BAD)
				var next := at - bearing() * (4.0 * f.reel_speed() if reeling and distance() > 4.5 else 0.0) * delta
				next.y = lerpf(at.y, top - 0.2, 1.0 - exp(-3.0 * delta))
				return next
			Stage.GOOD:
				# The hook stands in the air in front of you and has a look.
				f.bear(0.12, delta)
				var there := in_front(2.6) if angler != null else goal + away
				var up := smoothstep(0.0, 0.35, age) * (1.0 - smoothstep(STANDS - 0.25, STANDS, age))
				var next := at + (Vector3(there.x, at.y, there.z) - at) * minf(1.0, delta * 5.0)
				next.y = top - 0.2 + up * maxf(1.2, holder().y + 1.35 - top)
				if age > STANDS:
					over(f, 0.30, 1.5)
				return next
			_:
				# It has a good deal of line by the time you notice.
				f.paying = true
				f.bear(0.66, delta)
				if age > 1.0:
					over(f, 0.08)
				return at + bearing() * 8.0 * delta


## The Kettle: heats up while you pull and cools off when you let it. You can hear which.
class Boil extends FishTrick:
	const HOT := 0.55
	const JET := 1.2
	var _was_hot := false

	func step(f: FishFight, delta: float) -> Variant:
		age += delta
		if stage == Stage.OFF:
			go(Stage.ON)
		if stage == Stage.BAD:
			# Boiled over.
			f.paying = true
			f.bear(0.62, delta)
			amount = maxf(0.15, amount - delta * 0.75)
			f.direction = away
			var next := at + bearing() * 9.5 * (1.0 - age / JET) * delta
			next.y = top - 0.1
			if age > JET:
				if relaxed:
					f.stamina = maxf(0.0, f.stamina - 0.10)      # that was a lot of steam
				go(Stage.ON)
				f.rest(0.8)
			return next
		var pull := smoothstep(0.30, 0.75, f.tension) * (1.0 if reeling else 0.35)
		amount = clampf(amount + (0.42 * pull if reeling and f.drag > 1 else -0.50 - 0.35 * float(f.drag <= 1)) * delta * (0.6 if relaxed else 1.0), 0.0, 1.0)
		words = "It's whistling. Let it cool" if amount > HOT else ""
		# Up and over to where everybody can see it whistle.
		var up := smoothstep(0.26, HOT, amount) if can_jump else 0.0
		floats = 7.0 * up
		tow = ((in_front(in_sight(4.0, 1.1)) - at) * Vector3(1, 0, 1) * 2.2).limit_length(6.0) * up if angler != null else Vector3.ZERO
		if amount > HOT:
			_was_hot = true
		elif _was_hot and amount < 0.12:
			# Off the boil. That takes it out of a kettle.
			_was_hot = false
			f.stamina = maxf(0.0, f.stamina - 0.09)
			f.dizzy = 1.4
			news += 1
		if amount >= 1.0:
			go(Stage.BAD)
			jolt = 1.0
		return null
