extends "res://tests/trailer/film_shot.gd"
## Bar 12. The camera swims in front of the pier. They come running and jump, one after the other, each in
## their own way: Hazel with arms out, Moss holding on to his hat, Clover as a bomb, and Olive trips over
## the last plank. On the third beat the lens goes under with Clover's bomb, and it's blue and still. There
## they come in one by one, each in a cloud of bubbles.

const DECK := 1.31
const EDGE := -62.15
const WET := 1.154
const DIVES := WET + 0.24             # the lens goes after her, not before: or she has no head for a moment
const LEAP := 4.0
var under := {}                     # name -> when they went in


func _init() -> void:
	super()
	seconds = 3.0
	still = 0.5
	part = 0.36
	hand = 1.6


func build() -> void:
	super()
	s.bay(2)
	var fox := act("fox", Vector3(-0.95, DECK, EDGE + 0.72), 0.0, "", 1.0)
	var moss := act("dragon", Vector3(0.42, DECK, EDGE + 2.02), 0.0, "", 0.98)
	var clover := act("sheep", Vector3(-0.55, DECK, EDGE + 3.17), 0.0, "", 1.0)
	var olive := act("otter", Vector3(0.35, DECK, EDGE + 4.80), 0.0, "", 1.0)
	for a: Actor in cast.values():
		a.vel = Vector3(0, 0, -Player.RUN)
		a.to(a.at + Vector3(0, 0, -30), Player.RUN)
	fox.when(0.10, func() -> void: fox.stay(); fox.jump(LEAP, Vector3(-1.9, 0, -5.4)))
	moss.when(0.28, func() -> void: moss.stay(); moss.jump(LEAP - 0.1, Vector3(2.7, 0, -4.0)))
	clover.when(0.43, func() -> void: clover.stay(); clover.jump(LEAP + 0.15, Vector3(1.55, 0, -5.4)))
	olive.when(0.67, func() -> void: olive.stay(); olive.jump(2.1, Vector3(-2.6, 0, -3.4)))
	fox.eyes = Vector3(-4.0, 1.5, -80.0)
	moss.eyes = Vector3(3.0, 0.0, -72.0)
	clover.eyes = func() -> Vector3: return at
	olive.eyes = Vector3(-0.5, 0.0, -66.0)
	for name_: String in cast:
		var a: Actor = cast[name_]
		a.falls_in = func() -> void: _in(name_)


func _in(name_: String) -> void:
	var a: Actor = cast[name_]
	under[name_] = _t
	a.stay()
	a.vel = Vector3(a.vel.x * 0.45, maxf(a.vel.y, -6.2), a.vel.z * 0.45)
	a.dives = {"fox": 2.1, "dragon": 2.5, "sheep": 1.9, "otter": 2.3}[name_]
	a.p.sitting = false
	a.p._critter.holding = 0.0
	a.p._critter.wave = Vector2.ZERO
	cloud(a.at - Vector3.UP * 0.5, 0.35)
	if name_ == "sheep":                 # a bomb takes the most down with it
		cloud(a.at + Vector3.UP * 0.7, 0.62)
		cloud(a.at + Vector3.UP * 1.3, 0.40)


func play(t: float, delta: float) -> void:
	_t = t
	var fox: Actor = cast.fox
	var moss: Actor = cast.dragon
	var clover: Actor = cast.sheep
	var olive: Actor = cast.otter
	# In the air each has their own idea of a jump.
	fox.moods().fall = 1.0 if fox.air else 0.55 * (1.0 - smoothstep(0.0, 0.5, t - float(under.get("fox", 9.0))))
	fox.moods().oops = false
	fox.moods().be_glad(0.2)
	fox.spin = -0.32 * smoothstep(0.10, 0.45, t) * float(not fox.wet)
	moss.p._critter.wave = Vector2(1.55, 0.50) if moss.air or t > 0.12 and not moss.wet else Vector2.ZERO
	moss.p._critter.talking = 0.9 if moss.air else 0.0
	moss.rolls = -0.20 * smoothstep(0.28, 0.6, t) * float(not moss.wet)
	clover.p.sitting = clover.air and t > 0.50
	clover.p._critter.holding = 0.75 if clover.p.sitting else 0.0
	clover.spin = 0.35 * smoothstep(0.45, 0.7, t) * float(not clover.wet)
	clover.moods().be_glad(0.2)
	# One foot stays behind, the rest goes on: over the nose.
	olive.moods().oops = true
	olive.moods().fall = 1.0 if olive.air else 0.0
	olive.spin = -2.5 * smoothstep(0.70, 1.45, t) if not olive.wet else lerpf(olive.spin, 0.0, 1.0 - exp(-4.0 * delta))
	steps(t, delta)
	for name_: String in under:
		var since: float = t - float(under[name_])
		var a: Actor = cast[name_]
		if since < 0.7 and int(since / 0.13) != int((since - delta) / 0.13):
			puff(a.at + Vector3(0.2 * sin(t * 40.0), 1.1, 0.0))
		if since > 0.45:
			a.moods().be_glad(0.2)
		if since > 0.35 and a.eyes != null:
			# They look for each other, and then at the one who comes in on her nose.
			# From the side, so that we have their faces: she looks over to Hazel, and Hazel at her.
			a.eyes = {"sheep": func() -> Vector3: return at + Vector3(-1.9 * smoothstep(1.55, 1.9, _t), 0.0, 0.5), "fox": clover.p, "dragon": olive.p if t > 1.6 else (func() -> Vector3: return at), "otter": func() -> Vector3: return at}[name_]
	# In the water in front of them, treading, a bit behind and below whoever flies over it.
	var sea := Ocean.height(0.4, -70.2)
	if t < DIVES - 0.05:
		at = Vector3(0.45 + 0.12 * sin(t * 2.2), sea + 0.42 + 0.10 * sin(t * 4.6 + 0.5), -68.9)
		var follow: Vector3 = fox.at if t < 0.30 else clover.at
		aim = Vector3(0.0, 1.75, EDGE - 1.0).lerp(follow + Vector3.UP * 0.8, 0.42)
		quick = 10.0
		turns = 6.5
		zoom = 54.0
	else:
		var u := t - DIVES + 0.05
		at = Vector3(0.10 - 0.25 * u, -0.75 - 0.85 * (1.0 - exp(-3.0 * u)), -70.0 + 0.15 * u)
		aim = Vector3(-0.15 + 0.25 * sin(u * 1.4), -1.25 + 0.20 * u, -65.0)
		quick = 16.0
		turns = 7.0
		zoom = 66.0
		hand = 0.7
	tilt = 0.05 * sin(t * 2.4)
	if now(t, DIVES - 0.05):
		lens.splash(0.0, 0.05)
