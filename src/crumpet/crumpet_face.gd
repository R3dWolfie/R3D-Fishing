class_name CrumpetFace
extends RefCounted
## Crumpet's face and flippers: it breathes, blinks slowly, looks at whoever stands near its
## head, yawns, chews with everything it has, hums while the sun goes down and sleeps at night
## with a bubble at its nose. Most of it follows from the shared clock, so everybody sees the same.

const CHEW := 5.2                      # seconds for one vegetable
const HUM_AT := [0.606, 0.622, 0.640, 0.656, 0.672]     # parts of the day, round sunset
const HUM_FAR := 460.0
const YAWN := 4.2
const SNEEZE := 1.9
const PUFF := 0.95                     # so far into it the air comes out
const SHUT := 0.42                     # the upper lid down and the lower one up, so they meet in a smile
const OPEN := -0.72
const MIDDLE := CrumpetHead.AT - CrumpetHead.JOINT      # of the head, from where it turns

var c: Crumpet
var _chewing := -99.0                  # when it began, on the yard's clock
var _sneezed := -99.0
var _hopped := true
var _look := Vector2.ZERO
var _lids := OPEN
var _reach := 0.0                      # how far the neck is stretched, or pulled in below zero
var _jaw := 0.0
var _paddle := 0.0
var _part_was := 0.0
var _low := 0.0
var _crumbs: GPUParticles3D
var _puff: GPUParticles3D
var _chomp := 0
var _snored := 0
var _happy := 0.0


func _init(who: Crumpet) -> void:
	c = who


func reset() -> void:
	_chewing = -99.0
	_sneezed = -99.0
	_hopped = true
	_happy = 0.0
	_part_was = 0.0


func now() -> float:
	return c.yard._time


## It sleeps from an hour after sunset until the sun comes up, unless somebody steers it.
func asleep() -> bool:
	var part := Clock.part()
	return (part > 0.735 or part < 0.012) and not c.steered()


func busy() -> bool:
	return now() - _chewing < CHEW


func since_sneeze() -> float:
	return now() - _sneezed


func chew(item: String) -> void:
	_chewing = now()
	_chomp = 0
	if Net.dedicated:
		return
	_happy = 1.0
	if _crumbs == null:
		_crumbs = _spray(26, 1.1, Vector3(0, 0.9, -0.5), 0.05)
		(c.model.head as Node3D).add_child(_crumbs)
		_crumbs.position = MIDDLE + Vector3(0, -0.22, -1.95)
	((_crumbs.draw_pass_1 as SphereMesh).material as StandardMaterial3D).albedo_color = CrumpetData.CRUMBS.get(item, Color("7fbf4f"))


func sneeze() -> void:
	_sneezed = now()
	_hopped = false
	if not Net.dedicated:
		Sfx.play_at("crumpet_sneeze", _mouth(), -3.0, 1.0, 70.0)


func _mouth() -> Vector3:
	return c.global_transform * CrumpetHull.MOUTH


func _spray(amount: int, life: float, way: Vector3, size: float) -> GPUParticles3D:
	var spray := GPUParticles3D.new()
	spray.amount = amount
	spray.lifetime = life
	spray.emitting = false
	spray.visibility_aabb = AABB(Vector3(-3, -3, -5), Vector3(6, 6, 8))
	var flow := ParticleProcessMaterial.new()
	flow.direction = way.normalized()
	flow.spread = 48.0
	flow.initial_velocity_min = way.length() * 0.6
	flow.initial_velocity_max = way.length() * 1.3
	flow.gravity = Vector3.DOWN * 4.6
	flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	flow.emission_box_extents = Vector3(0.32, 0.05, 0.12)
	flow.scale_min = 0.5
	flow.scale_max = 1.3
	spray.process_material = flow
	var bead := SphereMesh.new()
	bead.radius = size
	bead.height = size * 1.7
	bead.radial_segments = 7
	bead.rings = 4
	var look := StandardMaterial3D.new()
	look.roughness = 0.9
	bead.material = look
	spray.draw_pass_1 = bead
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return spray


## 0 to 1 and back, for something that takes `long` from `start`.
static func _swell(t: float, long: float) -> float:
	return sin(clampf(t / long, 0.0, 1.0) * PI)


func show(delta: float, far: float, breath: float) -> void:
	_hum(far)
	if far > Crumpet.NEAR:
		return
	var m := c.model
	var head: Node3D = m.head
	var t := now()
	var sleeps := asleep()
	var soft := 1.0 - exp(-2.2 * delta)
	_happy = move_toward(_happy, 0.0, delta * 0.16)
	_low = lerpf(_low, float(sleeps), 1.0 - exp(-0.9 * delta))
	# Whom to look at.
	var steered := c.steered()
	var on_head := steered
	var to := Vector2(sin(Clock.now * 0.13) * 0.22 + 0.10 * sin(Clock.now * 0.31), 0.04 * sin(Clock.now * 0.19))
	var least := 15.0
	var watching := false
	for p: Player in c.world.players.values():
		var riding := c.yard.aboard(p.id) == c
		if riding and p.deck.up and CrumpetWalk.on_neck(p.deck.at):
			on_head = true
		var seen := (c.drawn().affine_inverse() * (p.global_position + Vector3.UP)) - CrumpetHead.JOINT
		var away := (seen - MIDDLE).length()
		if away < least and not (riding and (not p.deck.up or CrumpetWalk.on_neck(p.deck.at))):
			least = away
			to = Vector2(clampf(atan2(-seen.x, -seen.z), -0.62, 0.62), clampf(atan2(seen.y - 0.5, away) * 0.7, -0.30, 0.14))
			watching = true
	if on_head:
		to = Vector2(-c.spin * 0.5, 0.0) if steered else Vector2.ZERO
	if sleeps:
		to = Vector2(0.10, 0.0)
	_look = _look.lerp(to, soft)
	var tilt := Vector3(_look.y - 0.06 * _low, _look.x, 0.05 * _low)
	# The neck comes a little closer to whoever it looks at, and is pulled in for the night.
	var reach := 0.0 if on_head else (-0.10 if sleeps else 0.07 * float(watching) + 0.03 * sin(Clock.now * 0.23))
	var push := 0.0
	# Slow blinks, now and then two.
	var beat := floori(Clock.now / 5.3)
	var into := Clock.now - beat * 5.3 - fposmod(beat * 0.618, 1.0) * 3.0
	var blink := _swell(into, 0.55) if into > 0.0 else 0.0
	if beat % 3 == 0 and into > 0.75:
		blink = maxf(blink, _swell(into - 0.75, 0.5))
	var lids := OPEN - 0.10 * float(watching) + 0.12 * _happy
	var jaw := 0.0
	var nod := 0.0
	var sway := 0.0
	# A yawn when it wakes up, and one every now and then.
	var part := Clock.part()
	var tick := floori(Clock.now / 71.0)
	var yawn := Clock.now - tick * 71.0 - 20.0 if tick % 2 == 0 and part < 0.70 and part > 0.05 else -1.0
	if part > 0.013 and part < 0.030:
		yawn = (part - 0.013) * Clock.DAY
	if yawn > 0.0 and yawn < YAWN and not busy() and not sleeps:
		var wide := smoothstep(0.0, 1.3, yawn) * (1.0 - smoothstep(2.9, YAWN, yawn))
		jaw = wide
		lids = lerpf(lids, SHUT, wide)
		tilt.x += 0.15 * wide
		push = 0.07 * wide * float(not on_head)
		if yawn - delta <= 0.0 and far < 60.0:
			Sfx.play_at("crumpet_yawn", _mouth(), -10.0, 1.0, 55.0)
	var eaten := t - _chewing
	if eaten < CHEW:
		# One big bite, then round and round with the whole face.
		var bite := _swell(eaten, 0.9)
		var grind := smoothstep(0.7, 1.1, eaten) * (1.0 - smoothstep(CHEW - 0.7, CHEW, eaten))
		var turn := eaten * 7.4
		jaw = maxf(bite, grind * (0.36 + 0.30 * sin(turn)))
		sway = grind * 0.075 * sin(turn * 0.5)
		nod = grind * 0.035 * sin(turn)
		push = 0.05 * bite - 0.02 * grind * sin(turn)
		lids = lerpf(lids, -0.25, grind)
		var chomp := floori(turn / TAU)
		if grind > 0.4 and chomp != _chomp:
			_chomp = chomp
			if far < 40.0:
				Sfx.play_at("crumpet_chew", _mouth(), -9.0, randf_range(0.92, 1.08), 34.0)
	if _crumbs != null:
		_crumbs.emitting = eaten > 0.5 and eaten < CHEW - 1.1
	var ah := t - _sneezed
	if ah < SNEEZE:
		var draw := smoothstep(0.0, PUFF, ah) * (1.0 - smoothstep(PUFF, PUFF + 0.10, ah))
		var out := smoothstep(PUFF, PUFF + 0.08, ah) * (1.0 - smoothstep(PUFF + 0.25, SNEEZE, ah))
		tilt.x += 0.16 * draw - 0.16 * out
		push = (-0.09 * draw + 0.11 * out) * (0.3 if on_head else 1.0)
		jaw = maxf(jaw, 0.35 * draw + 0.8 * out)
		lids = lerpf(lids, SHUT, maxf(draw, out))
		if ah >= PUFF and not _hopped:
			_hopped = true
			_atchoo()
	if c.today > 0.0 and _humming() > 0.0:
		jaw = maxf(jaw, 0.10 + 0.07 * sin(Clock.now * 3.1))
		lids = lerpf(lids, SHUT, 0.75)
	if sleeps:
		lids = SHUT
		blink = 0.0
	# The neck swings from under the shell and stretches, and the head sits on its end.
	_reach = lerpf(_reach, reach, 1.0 - exp(-1.6 * delta))
	var neck: Node3D = m.neck
	var bow := Vector3(-0.33 * _low + 0.35 * nod + 0.02 * breath * float(not on_head), tilt.y * 0.42, 0.0)
	var end := CrumpetHead.JOINT - CrumpetHead.BASE
	end.z *= 1.0 + _reach + push
	neck.basis = Basis.from_euler(bow) * Basis.from_scale(Vector3(1, 1, 1.0 + _reach + push))
	head.position = CrumpetHead.BASE + Basis.from_euler(bow) * end
	head.rotation = Vector3(tilt.x + nod, tilt.y + sway * 0.3, tilt.z + sway * 0.4)
	_jaw = lerpf(_jaw, jaw, 1.0 - exp(-14.0 * delta))
	var chin: Node3D = m.jaw
	chin.rotation.x = -0.46 * _jaw
	chin.position = MIDDLE + CrumpetHead.HINGE + Vector3(sway, -0.02 * _jaw, 0)
	_lids = lerpf(_lids, lerpf(minf(lids, SHUT), SHUT, blink), 1.0 - exp(-16.0 * delta))
	var shut := smoothstep(OPEN, SHUT, _lids)
	for i in 2:
		m.lids[i].rotation.x = -_lids
		var side := -1.0 if i == 0 else 1.0
		# Lower at the outside, which makes it look kind. From below they come up when it's glad.
		m.lids[i].rotation.z = -0.36 * side * (1.0 - shut)
		m.low_lids[i].rotation = Vector3(PI - lerpf(0.98 - 0.42 * _happy, SHUT - 0.02, shut * shut), 0, 0.10 * side * (1.0 - shut))
		m.eyes[i].rotation = Vector3(_look.y * 0.5, clampf(_look.x * 0.45, -0.22, 0.22), 0)
	var cold := Seasons.blend(Clock.now).w
	m.hat.visible = cold > 0.45 and not on_head
	_sleep_bubble(sleeps, breath, far)
	_swim(delta)


## The air comes out: a puff, and everybody on its head goes up a little.
func _atchoo() -> void:
	if _puff == null:
		_puff = _spray(30, 0.9, Vector3(0, 0.5, -5.0), 0.07)
		((_puff.draw_pass_1 as SphereMesh).material as StandardMaterial3D).albedo_color = Color(0.93, 0.98, 1.0)
		_puff.one_shot = true
		_puff.explosiveness = 0.9
		(c.model.head as Node3D).add_child(_puff)
		_puff.position = MIDDLE + Vector3(0, 0.12, -2.25)
	_puff.restart()
	var me := c.world.me
	if me != null and c.yard.aboard(me.id) == c and me.deck.up and not me.deck.resting and CrumpetWalk.on_head(me.deck.at):
		me.deck._rise = 4.4
		me.deck.landed = false


func _sleep_bubble(sleeps: bool, breath: float, far: float) -> void:
	var bubble: Node3D = c.model.bubble
	bubble.visible = sleeps and _low > 0.6 and far < 120.0
	if not bubble.visible:
		return
	bubble.scale = Vector3.ONE * (0.06 + 0.21 * breath)
	bubble.position = MIDDLE + Vector3(0.20 + 0.10 * breath, 0.22 + 0.10 * breath, -2.10 - 0.14 * breath)
	var turn := floori(Clock.now / 9.0)
	if turn != _snored:
		_snored = turn
		if far < 30.0:
			Sfx.play_at("crumpet_snore", _mouth(), -17.0, 1.0, 26.0)


## Slow strokes, wider when it's on its way.
func _swim(delta: float) -> void:
	var going := clampf(c.motion.length() / 1.2, 0.0, 1.0)
	_paddle += delta * (0.55 + 1.5 * going)
	for i in 4:
		var fin: Node3D = c.model.fins[i]
		var side := -1.0 if i % 2 == 0 else 1.0
		var hind := i >= 2
		var phase := _paddle + (2.2 if hind else 0.0) + (0.35 * side)
		var wide := (0.10 + 0.34 * going) * (0.6 if hind else 1.0)
		fin.rotation = Vector3(sin(phase + 1.2) * wide * 0.45, side * (0.10 + cos(phase) * wide * 0.9) + c.spin * 0.5, side * (-0.10 + sin(phase) * wide))
	c.model.tail.rotation = Vector3(0, sin(Clock.now * (0.8 + going)) * 0.28 + c.spin * 0.6, 0)


# ------------------------------------------------------------------ its tune at sunset

## How far into a phrase it is, 0 when it isn't humming.
func _humming() -> float:
	var part := Clock.part()
	for at: float in HUM_AT:
		var into := (part - at) * Clock.DAY
		if into > 0.0 and into < 9.0:
			return into
	return 0.0


func _hum(far: float) -> void:
	var part := Clock.part()
	var before := _part_was
	_part_was = part
	if part - before > 0.02 or part < before or far > HUM_FAR or not Net.active:
		return
	for i in HUM_AT.size():
		if before < HUM_AT[i] and part >= HUM_AT[i]:
			Sfx.play_at("crumpet_hum%d" % (1 + i % 2), _mouth(), -7.0, 1.0, HUM_FAR)
