class_name FishView
extends MeshInstance3D
## What you see of a fish. Follows `target`, which comes from the host.

var species := 0
var weight := 0.0
var target := Vector3.ZERO
var pinned := false          # hooked by us: follow exactly
var world: World
var split := 0.0             # how far it has come apart, or opened
var _act := ""
var _light: OmniLight3D
var _look_left := 0.0
var _want := 0.0
var _phase := randf() * TAU
var _facing := Vector3.FORWARD
var stride := 1              # far fish move every few frames; the shoal sets it
var bait := Vector3.INF      # the hook it has its mouth on, or nearly
var _shift := Vector3.ZERO   # from its middle to where we draw it because of that
var _held := 0.0
var _count := 0
# How it moves: strokes and glides, a body that bends into a turn, eyes that follow you.
var close := false           # near enough for thin fins and roaming eyes; the shoal sets it
var _thin := false
var _sway := 0.1
var _hurry := 1.0            # small ones beat their tail quickly, big ones slowly
var _stroke := 1.0
var _was_stroke := 0.0
var _speed := 0.0
var _turning := 0.0          # how fast it turns, smoothed
var _was_bend := 0.0
var _gaze := Vector3.ZERO
var _gaze_to := Vector3.ZERO
var _gaze_left := 0.0
var _own := randf() * 100.0
var trick: TrickView         # what it's up to on somebody's line, if anything
var old: LegendBody          # what goes with one of the six old ones
var led := false             # hanging on to another one's tail: that one says where
var _size := Vector3.ONE


func setup(kind: int, kilos: float, at: Vector3) -> void:
	species = kind
	weight = kilos
	target = at
	position = at
	come_close(false)
	var s := FishDB.get_species(kind)
	scale = Vector3.ONE * float(s.length) * FishDB.scale_of(kind, kilos)
	_size = scale
	FishMesh.animate(self, kind)
	_sway = s.get("sway", 0.1)
	_hurry = 1.0 / sqrt(clampf(scale.z, 0.35, 3.2) + 0.15)
	Settings.draw_until(self, 75.0)
	_act = s.get("act", "")
	_look_left = randf() * 0.2
	if s.glow or _act:
		_light = OmniLight3D.new()
		_light.light_color = s.get("shine", Color("7dffcf") if kind == 4 else Color("bfe6ff"))
		_light.omni_range = 5.0
		_light.light_energy = 0.9 if s.glow else 0.25
		_light.position = Vector3(0, 0.4, -0.62) if kind == 4 else Vector3.ZERO
		_light.distance_fade_enabled = true
		_light.distance_fade_begin = 30.0
		_light.distance_fade_length = 10.0
		add_child(_light)


## Near enough to see its face, or too far off for that.
## `thin` is for eyes under water: through the waves the sea would be painted over fins you
## can see through.
func come_close(near: bool, thin := false) -> void:
	close = near
	_thin = thin
	mesh = FishMesh.get_mesh(species) if near else FishMesh.get_rough(species)
	material_override = FishLook.wild(near and thin and mesh.has_meta("fins"))


func suits(near: bool, thin: bool) -> bool:
	return close == near and (_thin == thin or not near)


## Something is up: somebody close, a hook, or a lamp calling.
func _startled() -> bool:
	if world == null:
		return false
	for p: Player in world.players.values():
		if p.line == Player.Line.FIGHT and p.hook.distance_to(position) < 1.0 * maxf(1.0, scale.z):
			# On the hook it comes apart again and again.
			return fposmod(Clock.now, 6.5) < 2.8
		if p.swimming and p.global_position.distance_to(position) < 4.2 + scale.z:
			return true
	var since := world.sealife.since_call()
	return since < 6.0 and absf(world.sealife.call_at.distance_to(position) - since * 13.0) < 9.0


func _decide() -> void:
	match _act:
		"scare":
			_want = float(_startled())
		"night":
			_want = 1.0 if Clock.is_night() or position.y < -22.0 or _startled() else 0.0
		"always":
			_want = 1.0 if _startled() else 0.5 + 0.5 * sin(_phase * 0.12)


func _process(delta: float) -> void:
	if stride > 1:
		_held += delta
		_count += 1
		if _count < stride:
			return
		delta = _held
		_held = 0.0
		_count = 0
	var before := position - _shift
	var middle := target if pinned or led else before.lerp(target + Great.scatter(target), 1.0 - exp(-(9.0 if trick == null else 15.0) * delta))
	if trick != null:
		middle = trick.place(middle)
	var moved := (middle - before) / maxf(delta, 0.0001)
	var speed := moved.length()
	var busy := _reach_for_bait(middle, delta)
	position = middle + _shift
	_swim(speed, delta)
	if _act:
		_look_left -= delta
		if _look_left <= 0.0:
			_look_left = 0.15
			_decide()
		# Apart in a blink, together again in its own time.
		var was := split
		split = move_toward(split, _want, delta * (3.4 if _want > split else 0.8))
		if split != was:
			var s := smoothstep(0.0, 1.0, split)
			set_instance_shader_parameter("split", s)
			if not FishDB.get_species(species).glow:
				_light.light_energy = 0.25 + 1.5 * s
	var turned := 0.0
	if speed > 0.15 or busy > 0.5:
		var ahead := moved / speed if busy <= 0.5 else (bait - position).normalized() * Vector3(1.0, 0.4, 1.0)
		var was_way := atan2(-_facing.x, -_facing.z)
		if ahead.length_squared() > 0.5:
			_facing = _facing.slerp(ahead, 1.0 - exp(-6.0 * delta)).normalized()
		turned = angle_difference(was_way, atan2(-_facing.x, -_facing.z)) / maxf(delta, 0.0001)
	_turning = lerpf(_turning, clampf(turned, -6.0, 6.0), 1.0 - exp(-7.0 * delta))
	if speed > 0.15 or busy > 0.5 or absf(_turning) > 0.02:
		var flat := _facing
		flat.y = clampf(flat.y, -0.7, 0.7)
		if Vector2(flat.x, flat.z).length() > 0.05:
			# It leans into a turn, so a whole shoal shows its silver at once.
			basis = (Basis.looking_at(flat) * Basis(Vector3.BACK, clampf(_turning * 0.22, -0.7, 0.7))).scaled(_size)
	if trick != null:
		trick.pose(delta)
	if old != null:
		old.pose(delta)
	if close:
		_look_round(delta, busy)


## A few strokes and a glide. It works harder when it speeds up and flicks its tail in a turn.
func _swim(speed: float, delta: float) -> void:
	var faster := clampf((speed - _speed) * 1.4, 0.0, 0.9)
	_speed = lerpf(_speed, speed, 1.0 - exp(-3.0 * delta))
	var glide := smoothstep(0.35, 0.9, sin(Clock.now * (0.75 + 0.5 * _hurry) + _own)) if not pinned and not led else 0.0
	var want := (1.0 - 0.72 * glide) * lerpf(0.62, 1.15, clampf(speed * 0.45, 0.0, 1.0)) + faster + minf(absf(_turning) * 0.16, 0.5)
	if pinned or led:
		want = 1.5
	_stroke = lerpf(_stroke, want, 1.0 - exp(-6.0 * delta))
	_phase += delta * (3.2 + speed * 3.4) * _hurry * lerpf(0.55, 1.15, minf(_stroke, 1.0))
	set_instance_shader_parameter("swim_phase", _phase)
	if absf(_stroke - _was_stroke) > 0.03:
		_was_stroke = _stroke
		set_instance_shader_parameter("swim_amount", _sway * _stroke)
	var bend := clampf(-_turning * 0.24, -0.75, 0.75)
	if absf(bend - _was_bend) > 0.015:
		_was_bend = bend
		set_instance_shader_parameter("bend", bend)


## Its eyes go to a hook, a lamp somebody flicked, or to you; else they roam about.
func _look_round(delta: float, busy: float) -> void:
	_gaze_left -= delta
	if _gaze_left <= 0.0:
		_gaze_left = randf_range(0.35, 0.6)
		var at := Vector3.INF
		if busy > 0.1 or bait.is_finite() and bait.distance_squared_to(position) < 16.0:
			at = bait
		elif world != null:
			var near := 49.0
			for p: Player in world.players.values():
				var gap := p.global_position.distance_squared_to(position)
				if p.swimming and gap < near:
					near = gap
					at = p.eye()
			if world.sealife != null and world.sealife.since_call() < 4.0:
				at = world.sealife.call_at
		if at.is_finite():
			var to := basis.orthonormalized().inverse() * (at - position).normalized()
			_gaze_to = Vector3(clampf(-to.z, -0.8, 0.8), clampf(to.y, -0.7, 0.7), to.x)
		elif randf() < 0.4:
			_gaze_to = Vector3(randf_range(-0.5, 0.9), randf_range(-0.5, 0.5), 0.0)
	if not _gaze.is_equal_approx(_gaze_to):
		_gaze = _gaze.move_toward(_gaze_to, delta * 5.0)          # eyes jump, they don't float
		set_instance_shader_parameter("gaze", _gaze)


## The host says where the middle of a fish is. On a hook, or having a nibble at it, the
## mouth belongs there and the rest of the fish behind it. Returns how busy it is with it.
func _reach_for_bait(middle: Vector3, delta: float) -> float:
	var want := Vector3.ZERO
	var close := 0.0
	if bait.is_finite():
		var half := _size.z * 0.44
		if pinned:
			want = -_facing * half
		else:
			half = _size.z * 0.53         # only the lips touch it, on a hook it's in the mouth
			close = 1.0 - smoothstep(half * 0.6, half + 1.0, middle.distance_to(bait))
			want = (bait - middle - _facing * half + (middle - bait) * 0.5) * close
	_shift = _shift.lerp(want, 1.0 - exp(-8.0 * delta)) if want != Vector3.ZERO or _shift.length_squared() > 0.0001 else Vector3.ZERO
	return close
