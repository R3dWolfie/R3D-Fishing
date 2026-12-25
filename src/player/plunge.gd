class_name Plunge
extends Node3D
## Falling, and falling in, as everybody sees it. Every computer works it out for itself from how
## somebody moves, so it doesn't matter why they fall: a jump off the pier, one step too many, a
## ship's rail, a wave. Paws go up, from high up it's head over heels, the water splashes and
## rings, they come up again and shake their head, and whoever stands close by laughs.
## Nothing is sent for any of it. The body itself is CritterMoods.

signal fell_in(peer: int, how_hard: float, oops: bool)
signal came_up(peer: int)
signal laughed(peer: int)

const DROP := 1.35                  # from here on a fall is one: more than a hop on the spot
const FULL := 2.0
const SINKS := 0.9                  # feet go this far under before the water holds us
const BOB := 0.45                   # up and down at the surface is swimming
const WAVE := 0.9                   # water rising this fast (m/s) over somebody is a wave, not a walk in
const OVER := 4.6                   # and from here on head over heels
const EACH := 5.0                   # once more for every so many metres
const MIDDLE := 0.80                # what they turn round
const EARSHOT := 9.0
const AGAIN := 5.0                  # seconds before the same one laughs again
const LAUGH := 1.7
const GIVES_UP := 7.0               # stayed under: no wet head any more
const LEAP := 0.35                  # this far up first and it was a jump

class Trip:
	var was := Vector3.INF
	var speed := 0.0                # up and down, smoothed
	var falling := false
	var from := INF                 # where they left the ground
	var top := 0.0
	var land := -INF                # what's below: ground or water
	var wet := false
	var look := 0.0
	var since := -1.0               # seconds since they went in, or -1
	var up := -1.0                  # seconds since their head came up again, or -1
	var dry := 0.0                  # seconds out of the water
	var level := INF                # the water where they are, while they're dry, and how fast it comes up
	var rises := 0.0
	var laughed := -99.0
	var turned := false
	var drops := 0

static var _water: ArrayMesh
static var _pearl: SphereMesh

var together: Together
var _trips := {}                    # peer -> Trip


func reset() -> void:
	_trips.clear()


## How much somebody is falling, 0 to 1, for their own paws.
func much(peer: int) -> float:
	var t: Trip = _trips.get(peer)
	return _amount(t) if t != null and t.falling else 0.0


## Each frame, for every player.
func draw(p: Player, critter: Critter, delta: float) -> void:
	var t: Trip = _trips.get_or_add(p.id, Trip.new())
	var at := p.global_position
	var before := t.was
	t.was = at
	if delta <= 0.0 or not before.is_finite() or before.distance_squared_to(at) > 9.0 or not _loose(p):
		_let_go(p, critter, t)
		t.from = INF
		t.level = INF
		t.rises = 0.0
		t.dry = 0.0
		t.since = -1.0 if not p.swimming else t.since
		t.speed = 0.0
		return
	t.speed = p.velocity.y if p.local else lerpf(t.speed, (at.y - before.y) / delta, 1.0 - exp(-22.0 * delta))
	if t.since >= 0.0:
		_under(p, critter, t, delta)
	if _wave(p, critter, t, delta):
		return
	if not t.falling:
		# Comes down with them at once and goes up only slowly, so a leap shows as a leap even when
		# we hear about it late.
		t.from = minf(at.y, t.from + 0.8 * delta)
		if p.swimming or absf(t.speed) < 1.5 or p.local and p.is_on_floor():
			_let_go(p, critter, t)
			return
		_measure(p, t)
		# On a ladder or a stair they go up and down too, but not this fast or not this far over the ground.
		if t.speed < 0.0 and at.y - t.land < 0.45 or t.speed > 0.0 and t.speed < 4.2:
			return
		t.falling = true
		t.top = at.y
	t.top = maxf(t.top, at.y)
	t.look -= delta
	if t.look <= 0.0:
		t.look = 0.07
		_measure(p, t)
	if t.wet and at.y + 0.30 < t.land:
		if t.top - t.land > BOB:
			_in(p, critter, t)
		else:
			_let_go(p, critter, t)
		return
	if p.swimming or p.is_on_floor() if p.local else at.y - t.land < 0.12 and t.speed > -1.0:
		_let_go(p, critter, t)
		return
	_pose(p, critter, t)


## Nobody fell, the sea came to them: a wave over the beach or a low deck.
func _wave(p: Player, critter: Critter, t: Trip, delta: float) -> bool:
	var dry := t.dry
	t.dry = 0.0 if p.swimming else dry + delta
	if t.falling or dry < 1.0 or p.global_position.y > 6.0:      # a swimmer in high seas bobs in and out
		t.level = INF
		t.rises = 0.0
		return false
	var level := together.world.base.water_level(p.global_position)
	var known := level > Base.DRY and is_finite(t.level) and t.level > Base.DRY
	t.rises = lerpf(t.rises, (level - t.level) / delta if known else 0.0, 1.0 - exp(-10.0 * delta))
	t.level = level
	if not p.swimming or t.rises < WAVE:
		return false
	t.land = level
	t.top = level + 0.9
	t.from = INF
	_in(p, critter, t)
	return true


## On their own feet or in the air: nothing holds or carries them.
func _loose(p: Player) -> bool:
	return not (p.sitting or p.asleep or p.climbing or p.riding != null or p._pull > 0.0 or p.dive.ring > 0 or p.dive.bell != 0 or p.dive.weighted
		or p.companion != null and p.companion.mounted) and p.boat() == null


func _measure(p: Player, t: Trip) -> void:
	var at := p.global_position
	var world := together.world
	var level := world.base.water_level(at)
	t.land = world.ground_at(at + Vector3.UP * 0.4)
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 40.0, World.SOLID, [p.get_rid()])
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		t.land = maxf(t.land, hit.position.y)
	t.wet = level > Base.DRY and level > t.land + 0.55
	if t.wet:
		t.land = level


func _amount(t: Trip) -> float:
	return smoothstep(DROP, FULL, t.top - t.land + (SINKS if t.wet else 0.0))


func _turns(t: Trip) -> int:
	var far := t.top - t.land + (SINKS if t.wet else 0.0)
	return 0 if far < OVER else 1 + mini(2, int((far - OVER) / EACH))


func _pose(p: Player, critter: Critter, t: Trip) -> void:
	var body := p._shadow if p.local else critter
	var moods := CritterMoods.of(body)
	moods.fall = _amount(t)
	moods.oops = t.top < t.from + LEAP
	if not moods.oops and moods.fall > 0.5:
		moods.be_glad(0.1)
	if p.local:
		return
	# How far along they are follows from how far they've come, so it ends with the head on top.
	var turns := _turns(t)
	if turns > 0:
		var gone := sqrt(clampf((t.top - p.global_position.y) / maxf(t.top - t.land, 0.1), 0.0, 1.0))
		_turn(critter, -TAU * turns * smoothstep(0.10, 0.96, gone))
		t.turned = true


## Round their middle, not round their feet.
static func _turn(c: Critter, by: float) -> void:
	c.rotation.x = by
	var middle := Vector3.UP * MIDDLE
	var off := middle - Basis(Vector3.RIGHT, by) * middle
	c.position.y = off.y
	c.position.z = off.z


func _let_go(p: Player, critter: Critter, t: Trip) -> void:
	if t.falling:
		t.falling = false
		t.from = INF
		var body := p._shadow if p.local else critter
		if body.moods != null:
			body.moods.fall = 0.0
	if t.turned:
		t.turned = false
		_turn(critter, 0.0)


# ------------------------------------------------------------------ in, and up again

func _in(p: Player, critter: Critter, t: Trip) -> void:
	var oops := t.top < t.from + LEAP
	var over := _turns(t) > 0
	var hard := clampf(sqrt(2.0 * Player.GRAVITY * maxf(t.top - t.land, 0.02)) / 6.0, 0.35, 1.9)
	if p.pitch < -0.57 and not oops:
		hard *= 0.5                       # head first is the quiet way
	var at := Vector3(p.global_position.x, t.land, p.global_position.z)
	_let_go(p, critter, t)
	t.since = 0.0
	t.up = -1.0
	t.drops = 0
	splash(at, hard, not p.local)
	_bubbles(p, hard)
	fell_in.emit(p.id, hard, oops)
	CritterLife.look_there(at + Vector3.UP * 0.4, 1.8, 13.0)
	if oops and hard > 0.6 or over:
		_everybody_laughs(p)


## A crown of drops, a column in the middle of it, and rings that run out over the sea. Our own
## splash was always heard; `loud` is for the others.
func splash(at: Vector3, hard: float, loud := true) -> void:
	if loud:
		Sfx.play_at("splash", at, lerpf(-13.0, -1.0, minf(hard, 1.4) / 1.4), lerpf(1.25, 0.80, minf(hard, 1.6) / 1.6), 45.0)
	if hard > 1.0:
		Sfx.play_at("plop", at, -8.0, 0.55, 35.0)
	if Net.dedicated or DisplayServer.get_name() == "headless":
		return
	_crown(at, 0.40 + 0.70 * hard)
	var many := 5 + int(hard * 4.0)
	for i in many:
		var a := TAU * i / many + randf() * 0.4
		WaterLooks.splash(self, at + Vector3(cos(a), 0.0, sin(a)) * 0.34 * minf(hard, 1.3), lerpf(1.3, 2.5, hard / 1.9))
	if hard > 0.7:
		get_tree().create_timer(0.16, false).timeout.connect(func() -> void: WaterLooks.splash(self, at, 1.6 + 1.5 * hard))
	if absf(Ocean.height(at.x, at.z) - at.y) > 0.3:
		return                            # the rings lie on the sea, not in a pool indoors
	for i in 2 + int(hard > 0.8) + int(hard > 1.3):
		get_tree().create_timer(0.01 + 0.24 * i, false).timeout.connect(func() -> void: together.world.play.stones._ripple(at, hard * (1.7 - 0.25 * i)))


## Water that stands up round whoever went in, leans out and falls back.
func _crown(at: Vector3, size: float) -> void:
	if _water == null:
		var k := MeshKit.new()
		# One sheet of water with a wavy edge: sea at the foot, foam along the top.
		var bands := [Color("8fd6dd"), Color("bfe9eb"), MeshKit.glow(Color("e9f8f6"), 0.10)]
		var rows: Array[Array] = [[], [], [], []]
		for i in 41:
			var a := TAU * i / 40.0
			var lobe := 0.5 + 0.5 * cos(a * 8.0)
			var high := 0.40 + (0.30 + 0.12 * sin(a * 3.0 + 1.0)) * lobe
			for row in 4:
				var up := [-0.12, 0.42, 0.80, 1.0][row] as float * high
				rows[row].append(Vector3(cos(a), 0.0, sin(a)) * (0.44 + 0.24 * up * up + 0.08 * up) + Vector3.UP * up)
			if i % 5 == 0 and i < 40:
				k.blob(rows[3][i], Vector3(0.060, 0.070, 0.060), bands[2], 5, 7)
				k.blob(rows[3][i] * Vector3(1.22, 1.20, 1.22) + Vector3.UP * (0.05 + 0.03 * (i % 3)), Vector3(0.042, 0.055, 0.042), bands[2], 4, 6)
		for i in 40:
			for row in 3:
				var q := [rows[row][i], rows[row][i + 1], rows[row + 1][i + 1], rows[row + 1][i]]
				for t: Array in [[0, 1, 2], [0, 2, 3], [2, 1, 0], [3, 2, 0]]:          # seen from both sides
					k.tri(q[t[0]], q[t[1]], q[t[2]], bands[row])
		_water = k.commit()
	var m := MeshInstance3D.new()
	m.mesh = _water
	m.material_override = Scenery.material()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = at
	m.rotation.y = randf() * TAU
	m.scale = Vector3(0.55, 0.12, 0.55) * size
	var t := m.create_tween()
	t.tween_property(m, "scale", Vector3(0.95, 1.0, 0.95) * size, 0.15).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(m, "scale", Vector3(1.35, 0.03, 1.35) * size, 0.34).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(m.queue_free)


## What they take down with them: a white cloud that comes off their back and goes up again. Only
## whoever is under water can see it.
func _bubbles(p: Player, hard: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if DisplayServer.get_name() == "headless" or cam == null or cam.global_position.y > Ocean.height(cam.global_position.x, cam.global_position.z) + 1.0 \
			or cam.global_position.distance_squared_to(p.global_position) > 900.0:
		return
	if _pearl == null:
		_pearl = SphereMesh.new()
		_pearl.radius = 0.05
		_pearl.height = 0.10
		_pearl.radial_segments = 10
		_pearl.rings = 5
		var look := StandardMaterial3D.new()
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.albedo_color = Color(0.90, 1.0, 1.0, 0.62)
		look.render_priority = 2             # after the sea and its haze
		_pearl.material = look
	var cloud := CPUParticles3D.new()
	cloud.mesh = _pearl
	cloud.amount = int(70.0 + 70.0 * minf(hard, 1.5))
	cloud.lifetime = 1.5
	cloud.explosiveness = 0.55
	cloud.one_shot = true
	cloud.local_coords = false
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cloud.emission_sphere_radius = 0.42
	cloud.direction = Vector3.UP
	cloud.spread = 70.0
	cloud.gravity = Vector3(0, 2.6, 0)
	cloud.initial_velocity_min = 0.2
	cloud.initial_velocity_max = 1.5
	cloud.damping_min = 0.8
	cloud.damping_max = 1.6
	cloud.scale_amount_min = 0.35
	cloud.scale_amount_max = 1.7
	var shrinks := Curve.new()
	shrinks.add_point(Vector2(0.0, 0.7))
	shrinks.add_point(Vector2(0.25, 1.0))
	shrinks.add_point(Vector2(1.0, 0.0))
	cloud.scale_amount_curve = shrinks
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.position = Vector3.UP * 0.55
	p.add_child(cloud)                       # it comes off them while they sink
	cloud.finished.connect(cloud.queue_free)


## Head up: it's wet, and off with it.
func _under(p: Player, critter: Critter, t: Trip, delta: float) -> void:
	t.since += delta
	if t.up < 0.0:
		if t.since > GIVES_UP:
			t.since = -1.0
		elif t.since > 0.30 and together.world.base.water_level(p.global_position) - p.global_position.y < Player.FLOAT_AT + 0.16:
			t.up = 0.0
			var moods := CritterMoods.of(p._shadow if p.local else critter)
			moods.shake_off()
			moods.be_glad(CritterMoods.SHAKES + 1.1)
			came_up.emit(p.id)
		return
	t.up += delta
	# Drops fly while the head goes to and fro.
	if t.drops < 3 and t.up > 0.10 + 0.16 * t.drops:
		t.drops += 1
		WaterLooks.splash(self, p.global_position + Vector3.UP * 1.3, 1.5)
		if p.local:
			p.kick.y += 0.035 * (1.0 if t.drops % 2 else -1.0)
	if t.up > CritterMoods.SHAKES:
		t.since = -1.0
		t.up = -1.0


# ------------------------------------------------------------------ whoever saw it

func _everybody_laughs(who: Player) -> void:
	var world := together.world
	var at := who.global_position
	for q: Player in world.players.values():
		if q == who or q.asleep or q.frozen or q.line == Player.Line.FIGHT or q.global_position.distance_to(at) > EARSHOT or q.under and q.local:
			continue
		var t: Trip = _trips.get_or_add(q.id, Trip.new())
		if t.falling or t.since >= 0.0 or Clock.now < t.laughed + AGAIN and Clock.now >= t.laughed:
			continue
		t.laughed = Clock.now
		var wait := 0.28 + 0.09 * (q.id % 4)
		CritterMoods.of(q._shadow if q.local else q._critter).laugh(LAUGH, wait)
		get_tree().create_timer(wait, false).timeout.connect(func() -> void:
			if is_instance_valid(q):
				q.speak("Ha ha ha", true))
		laughed.emit(q.id)
	for actor: NeighbourActor in world.neighbours.actors.values():
		if actor.critter != null and actor.visible and not actor.critter.asleep and actor.global_position.distance_to(at) < EARSHOT:
			CritterMoods.of(actor.critter).laugh(LAUGH, 0.3 + 0.2 * randf())


## Our own two paws go up as well, where we can see them.
func paws(who: Player, want: Array[Vector3], sure: Array) -> void:
	var on := much(who.id) if who.local else 0.0
	if on < 0.3:
		return
	for i in 2:
		if not sure[i]:
			want[i] = Vector3(-0.30 if i == 0 else 0.30, 0.02 + 0.04 * sin(Clock.now * 21.0 + i * 1.4), -0.60)
