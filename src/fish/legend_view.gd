class_name LegendView
extends TrickView
## The tricks of the six old ones, as everybody sees them.

const TEAM := 8                  # small ones in front of Mother Sprat, two by two
const EACH_HAT := [0, 1, 4]      # which three lie on the water

var _whistle: AudioStreamPlayer3D
var _drops: LegendLooks.Wet
var _ahead := Vector3.RIGHT      # which way the team goes
var _team: Array = []            # and where each of them is
var _steam: TrickLooks.Bits
var _sits_up := 0.0              # the Kettle, out of the water with its mouth
var _lid := 0.0
var _wound := false              # popped out from between the posts


func _ready() -> void:
	super()
	if kind == "mother":
		_team.resize(TEAM)
		_team.fill(Vector3.ZERO)
	elif kind == "kettle":
		_steam = TrickLooks.Bits.new(110)
		add_child(_steam)


func _process(delta: float) -> void:
	if _steam != null:
		_steam.step(delta)
	super(delta)
	if is_instance_valid(v) and kind == "kettle" and v.trick == self:
		_sing(delta)


func _changed(was: int) -> void:
	var good := stage == FishTrick.Stage.GOOD
	var on := _on()
	var over := stage == FishTrick.Stage.OFF
	if was == FishTrick.Stage.GOOD and over and kind != "nobody":
		_dizzy = DIZZY
	_beat = 0.0
	match kind:
		"mother":
			if stage == FishTrick.Stage.TELL:
				_sound("old_heave", v.position, -2.0, 1.25)
			elif good:
				_sound("trick_pop", v.position, 3.0, 0.6)
				_sound("splash", v.position, 2.0, 0.8)
				_spray(20, 5.0)
			elif was == FishTrick.Stage.GOOD:
				_sound("splash", v.position, 6.0, 0.55)
				_spray(26, 6.5)
				_ring(v.position, 2.2, -60.0)
		"thief":
			if on:
				_sound("plop", v.position, -2.0, 0.8)
				_spray(6, 1.8)
			elif good:
				_sound("trick_peek", v.position, 0.0, 1.1)
				_sound("splash", v.position, -2.0, 1.1)
				_spray(9, 2.6)
			elif was == FishTrick.Stage.GOOD:
				_sound("splash", v.position, -1.0, 1.0)
				_spray(8, 2.4)
		"sunday":
			if stage == FishTrick.Stage.BAD:
				_sound("crumpet_yawn", v.position, 0.0, 1.5)
		"mayor":
			if on:
				_wound = false
				_sound("creak", v.position, 0.0, 0.7)
				_sound("trick_thump", v.position, 0.0, 0.9)
			elif good:
				_sound("trick_whizz", v.position, 4.0, 0.72)
			elif was == FishTrick.Stage.GOOD:
				_sound("splash", v.position, 7.0, 0.5)
				_spray(30, 7.0)
				_ring(v.position, 2.6, -70.0)
		"nobody":
			if good:
				_sound("drip", v.position, -2.0, 0.8)
				_sound("trick_peek", v.position, -8.0, 0.55)
			elif stage == FishTrick.Stage.BAD:
				_sound("splash", v.position, -2.0, 1.0)
				_spray(8, 2.6)
		"kettle":
			if stage == FishTrick.Stage.BAD:
				_sound("sauna_hiss", v.position, 4.0, 1.1)
				_sound("pot_burp", v.position, 0.0, 0.8)
				_spray(16, 4.4)


func _more(before: float) -> void:
	match kind:
		"mother":
			if _on() and before <= 0.02 and amount > 0.02:
				_sound("old_heave", v.position, 0.0, 0.95 + randf() * 0.15)
		"thief":
			if _on():
				for who in [-1, 0, 1]:
					if BayTricks.Three.there(before, who) and not BayTricks.Three.there(amount, who):
						_glitter(_hat_at(who))
		"mayor":
			if _on() and amount >= 2.0 and amount > before + 0.2 and before >= 2.0:
				_hop = 0.0
				_sound("creak", v.position, 0.0, 0.9 + 0.3 * (amount - 2.0))
				_sound("squeak", v.position, -4.0, 0.6)
			elif _on() and before >= 2.0 and amount < 1.5:
				_wound = true
				age = 0.0
				_sound("trick_pop", v.position, 6.0, 0.5)
				_sound("splash", v.position, 0.0, 0.8)
				_spray(16, 4.6)
				_ring(v.position, 1.6, -50.0)


func _hat_at(who: int) -> Vector3:
	var at := v.target + _right() * BayTricks.Three.gap(_far()) * who * smoothstep(0.0, 0.6, age if _on() else 1.0)
	at.y = Ocean.height(at.x, at.z) + 0.02
	return at


func place(middle: Vector3) -> Vector3:
	var good := stage == FishTrick.Stage.GOOD
	match kind:
		"thief":
			var real := BayTricks.Three.real_of(amount)
			if _on():
				return _hat_at(real) - Vector3.UP * v._size.z * 0.62
			if good:
				var at := _hat_at(real)
				at.y += 1.5 * smoothstep(0.0, 0.2, age) * (1.0 - pow(clampf((age - 0.5) / 0.4, 0.0, 1.0), 2.0)) - 0.4
				return at
		"mayor":
			if good and not _exact:
				return BayTricks.whizz(spot, amount, _level(), age)
			if _on() and _wound:
				return middle - v._facing * v._size.z * maxf(0.0, BALL * _full - 0.40)
	return middle


func line_end(hook: Vector3) -> Vector3:
	match kind:
		"thief":
			if _on():
				return _hat_at(0) - Vector3.UP * 0.5
			if stage == FishTrick.Stage.GOOD:
				return v.position + v._facing * v._size.z * 0.44
		"mother":
			if _on() or stage == FishTrick.Stage.GOOD:
				return v.position + v._facing * v._size.z * 0.48
		"kettle":
			return hook.lerp(v.position + v._facing * v._size.z * 0.42, _sits_up)
		"nobody":
			if stage == FishTrick.Stage.GOOD:
				return hook + Vector3(0, 0.05 * sin(age * 3.0), 0)
	return hook


func pose(delta: float) -> void:
	_shown = lerpf(_shown, amount, 1.0 - exp(-8.0 * delta))
	match kind:
		"mother": _heave(delta)
		"thief": _hats(delta)
		"sunday": _doze(delta)
		"mayor": _cork(delta)
		"nobody": _empty(delta)
		"kettle": _boil_over(delta)
	if kind != "nobody":
		_show_stars(delta)


## A team of horses: two by two in front of her with a cord in their mouths, and she behind, her back
## out of the water and a long tail after her.
func _heave(delta: float) -> void:
	var tells := stage == FishTrick.Stage.TELL
	var good := stage == FishTrick.Stage.GOOD
	var on := _on() or tells
	var h := (spot - v.target) * Vector3(1, 0, 1)
	if on and h.length_squared() > 1.0:
		_ahead = h.normalized()
	var across := _ahead.cross(Vector3.UP)
	var long := v._size.z
	if on:
		# She rises a little when they pull, and rolls as she goes.
		var up := smoothstep(0.0, 0.8, age) if tells else 1.0
		v.position.y = lerpf(v.position.y, _level() + long * (0.020 + 0.075 * _shown) + 0.07 * sin(age * 2.9), up)
		_look_to(_ahead.rotated(Vector3.UP, 0.17 * sin(age * 2.4)) + _away() * 0.06 + Vector3.UP * (0.26 * _shown - 0.08), 7.0, delta)
		_turn(v._facing, Basis(Vector3.BACK, 0.15 * sin(age * 2.0)))
		v.set_instance_shader_parameter("swim_amount", 0.10 + 0.11 * _shown)
	var nose := v.position + v._facing * long * 0.47
	var small := FishDB.ids().find("sprat")
	var flies := good and age < 1.6
	var before := [nose - across * 0.07, nose + across * 0.07]
	for i in TEAM:
		var one := _double("team%d" % i, FishMesh.get_mesh(small))
		var cord := _part("cord%d" % i, TrickLooks.cord())
		one.visible = on or flies
		cord.visible = on
		if not one.visible:
			continue
		var size := 0.80 + 0.06 * ((i * 3) % 4)
		var lane := i % 2
		var row := i / 2
		if flies:
			# They let go, and that was a mistake.
			var a := i * 2.4
			var out := Vector3(cos(a), 0, sin(a)) * (0.8 + 0.3 * (i % 3)) + _ahead * 1.6
			var s := age / 1.6
			var from: Vector3 = _team[i] if i < _team.size() else nose
			one.global_transform = Transform3D(Basis(Vector3(sin(a), 0.4, cos(a)).normalized(), age * 12.0 + i).scaled(Vector3.ONE * size), from + out * s * 1.8 + Vector3.UP * (4.0 * (1.5 + 0.35 * (i % 3)) * s * (1.0 - s) - 0.7 * s))
			continue
		# At a gallop, each pair a moment after the one in front of it.
		var beat := age * 10.5 - row * 1.25 + lane * 0.5
		var hop := maxf(0.0, sin(beat)) * _shown
		var gone := 1.0 if not tells else smoothstep(0.35 + 0.07 * i, 0.95 + 0.07 * i, age)
		var place := nose + _ahead * ((0.95 + 0.92 * row) * lerpf(0.86, 1.0, _shown)) + across * (0.46 if lane else -0.46)
		place.y = Ocean.height(place.x, place.z) + 0.02 + 0.46 * hop
		place = (v.position - _ahead * long * 0.3 - Vector3.UP * 0.8).lerp(place, gone)
		_team[i] = place
		var nose_up := 0.55 * cos(beat) * _shown
		one.global_transform = Transform3D((Basis.looking_at((_ahead + Vector3.UP * nose_up).normalized()) * Basis(Vector3.BACK, 0.12 * sin(beat * 0.5))).scaled(Vector3.ONE * size), place)
		one.set_instance_shader_parameter("swim_phase", age * lerpf(9.0, 40.0, _shown) + i)
		one.set_instance_shader_parameter("swim_amount", lerpf(0.10, 0.24, _shown))
		var mouth := place + _ahead * size * 0.46
		var way: Vector3 = mouth - before[lane]
		cord.visible = gone > 0.9 and way.length() > 0.05
		if cord.visible:
			cord.global_transform = Transform3D(Basis.looking_at(way.normalized()) * Basis.from_scale(Vector3(1, 1, way.length())), before[lane])
		before[lane] = mouth
		if _shown > 0.35 and hop < 0.05 and cos(beat) < 0.0 and randf() < delta * 7.0:
			bits.add(place, Vector3.UP * 1.7 - _ahead * 0.9, 0.17, 0.45, Color("eefcf8"), 8.0)
	match stage:
		FishTrick.Stage.ON:
			if _shown > 0.25 and _again(0.07, delta):
				# A bow wave on both sides, and a furrow behind.
				_ring(v.position - _ahead * long * 0.35, 1.1, 12.0)
				for s: float in [-1.0, 1.0]:
					bits.add(Vector3(nose.x, _level(), nose.z) - _ahead * randf_range(0.2, 0.9) + across * s * 0.35, Vector3.UP * 1.9 + across * s * 1.3 - _ahead * 0.8, 0.22, 0.55, Color("eefcf8"), 7.5)
		FishTrick.Stage.GOOD:
			# The cord goes slack and she comes back at you like a door, all her length of her.
			var s := clampf(age / LegendTricks.Heave.LANDS, 0.0, 1.0)
			_look_to(_ahead + Vector3.UP * (0.9 - 1.9 * s), 6.0, delta)
			_turn(v._facing, Basis(Vector3.BACK, 1.35 * smoothstep(0.35, 1.0, s) * signf(across.dot(_away()) + 0.001) + 0.08 * sin(age * 15.0)))


## Three hats on the water. The one that wobbles has somebody under it.
func _hats(delta: float) -> void:
	var on := _on()
	v.visible = not on
	for who in [-1, 0, 1]:
		var hat := _part("hat%d" % who, LegendLooks.hat_mesh(EACH_HAT[who + 1]))
		hat.visible = on and BayTricks.Three.there(amount, who)
		if not hat.visible:
			continue
		var at := _hat_at(who)
		var real: bool = who == BayTricks.Three.real_of(amount)
		var fit := smoothstep(0.35, 0.8, sin(age * 3.1)) if real else 0.0
		var lean := Basis(Vector3.BACK, 0.10 * sin(age * 1.7 + who) + 0.30 * fit * sin(age * 21.0)) * Basis(Vector3.RIGHT, 0.08 * cos(age * 1.3 + who * 2.0))
		hat.global_transform = Transform3D(lean.scaled(Vector3.ONE * 3.2), at + Vector3.UP * 0.14 * fit)
		if real and fit > 0.6 and _again(0.18, delta):
			_ring(at, 0.6, -14.0)
			_sound("tick", at, -8.0, 0.6)
	if stage == FishTrick.Stage.GOOD:
		_look_to(_at_you(), 14.0, delta)
		_turn(v._facing, Basis(Vector3.BACK, 0.12 * sin(age * 19.0)))


## Asleep on the swell, side on, so that one sees how it sleeps. One eye comes open the more it notices.
func _doze(delta: float) -> void:
	var eye := _part("eye", _eye())
	var bad := stage == FishTrick.Stage.BAD
	var wakes := clampf(_shown, 0.0, 1.0) if stage != FishTrick.Stage.OFF else 0.0
	var breath := sin(Clock.now * 1.25)
	var yawn := smoothstep(0.1, 0.5, age) * (1.0 - smoothstep(1.2, 1.6, age)) if bad else 0.0
	lie(v, _away(), delta, yawn, _up_out(delta))
	eye.visible = wakes > 0.12
	if eye.visible:
		var open := smoothstep(0.12, 1.0, wakes)
		eye.global_transform = Transform3D(v.basis.orthonormalized() * Basis.from_scale(v._size * Vector3(1.0, 0.25 + 0.75 * open, 1.0)), v.position + v.basis * Vector3(0.205, 0.075, -0.385))
	bubble(_part("bubble", TrickLooks.puff(), TrickLooks.film()), v.position + v.basis * Vector3(0.10, -0.03, -0.50), v._size.z, wakes)
	if wakes < 0.5 and stage == FishTrick.Stage.ON and _again(2.3, delta):
		_snore(self, v.position + v.basis * Vector3(0.0, 0.42, -0.40), -7.0)
	if breath > 0.99 and _again(1.0, 0.0):
		_ring(v.position, 0.9, -5.0)


## From wherever it was hooked to the top, once.
func _up_out(delta: float) -> float:
	_lid = move_toward(_lid, 1.0 if v.position.y > _level() - 1.2 else 0.0, delta * 1.6)
	return _lid


## How it lies: its right side to whoever looks, tipped a little away so the face looks up at them,
## nose and tail going up and down with the swell.
static func lie(f: FishView, away: Vector3, delta: float, yawn: float, out: float) -> void:
	var breath := sin(Clock.now * 1.25)
	var level := Ocean.height(f.position.x, f.position.z)
	f.position.y = lerpf(f.position.y, level + f._size.z * (0.07 + 0.012 * breath), out)
	var face := away.cross(Vector3.UP)
	face = face.rotated(Vector3.UP, 0.30 * sin(Clock.now * 0.31))
	f._facing = f._facing.slerp(face, 1.0 - exp(-1.8 * delta)).normalized() if absf(f._facing.dot(face)) < 0.9999 else face
	var flat := Vector3(f._facing.x, 0, f._facing.z).normalized()
	f.basis = Basis.looking_at(flat) * Basis(Vector3.BACK, 0.50 + 0.07 * sin(Clock.now * 0.9)) * Basis(Vector3.RIGHT, 0.09 * sin(Clock.now * 0.7) + 0.42 * yawn) \
		* Basis.from_scale(f._size * Vector3(1.0 + 0.03 * breath, 1.0 + 0.05 * breath + 0.16 * yawn, 1.0 - 0.05 * yawn))


## Nobody's shape, for as long as there is water on it.
func _wet_one(delta: float) -> void:
	if _drops == null:
		_drops = LegendLooks.Wet.new()
		_drops.shape()
		add_child(_drops)
	# A little from the side, or it's only a cloud.
	_look_to(_at_you().rotated(Vector3.UP, 1.30 - 0.25 * age), 14.0, delta)
	_turn(v._facing, Basis(Vector3.BACK, 0.10 * sin(age * 2.6)))
	_drops.runs(v.global_transform, 1.0 - smoothstep(0.5, LegendTricks.Empty.STANDS, age))


static func _eye() -> Mesh:
	return TrickLooks._keep("sunday_eye", func() -> Mesh:
		var s := Soft.new()
		var out := Vector3(0.72, 0.14, -0.70).normalized()
		s.ball(Vector3.ZERO, Vector3.ONE * 0.050, Color("fdf8ea"), Basis.IDENTITY, 10)
		s.ball(out * 0.022, Vector3.ONE * 0.036, Color("6fa7c8"), Basis.IDENTITY, 9)
		s.ball(out * 0.036, Vector3.ONE * 0.026, Color("1d1a28"), Basis.IDENTITY, 8)
		s.ball(out * 0.050 + Vector3(0.0, 0.014, 0), Vector3.ONE * 0.008, Color("ffffff"), Basis.IDENTITY, 5)
		return s.commit())


## A z goes up, big and in no hurry, and the sound that belongs to it.
static func _snore(on: Node, at: Vector3, db: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var z := MeshInstance3D.new()
	z.mesh = TrickLooks.zed()
	z.material_override = TrickLooks.soft_paint()
	z.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	z.top_level = true
	on.add_child(z)
	var way := Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2))
	var t := z.create_tween()
	t.tween_method(_float_up.bind(z, at, way), 0.0, 1.0, 4.4)
	t.tween_callback(z.queue_free)
	Sfx.play_at("crumpet_snore", at, db, 1.55, 30.0)


## Up it goes, swinging, with its face to whoever looks, and gets thin at the end.
static func _float_up(s: float, z: MeshInstance3D, at: Vector3, way: Vector3) -> void:
	var cam := z.get_viewport().get_camera_3d()
	if cam == null:
		return
	var big := lerpf(0.12, 1.0, sqrt(s)) * (1.0 - smoothstep(0.78, 1.0, s))
	var side := cam.global_basis.x
	z.global_transform = Transform3D((Basis.looking_at(-cam.global_basis.z) * Basis(Vector3.BACK, 0.35 * sin(s * 9.0))).scaled(Vector3.ONE * maxf(big, 0.001)), at + way * s + side * 0.30 * sin(s * 7.0) + Vector3.UP * 2.3 * s)


## The bubble at its nose, out with every breath and in again. It has gone when it wakes.
static func bubble(it: MeshInstance3D, nose: Vector3, size: float, awake: float) -> void:
	var breath := 0.5 - 0.5 * cos(Clock.now * 1.25)
	it.visible = awake < 0.35
	it.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size * (0.05 + 0.30 * breath)), nose + Vector3.UP * size * 0.13 * breath)


## In the gap with his arms out, and then up like a cork.
func _cork(delta: float) -> void:
	if _on() and amount >= 1.9:
		var hop := sin(clampf(_hop / 0.4, 0.0, 1.0) * PI)
		_look_to(_at_you(), 5.0, delta)
		_turn(v._facing, Basis(Vector3.BACK, 0.10 * sin(age * 27.0) * (0.25 + hop)))
		_puff(1.0 + 0.06 * hop)
		v.position += v._facing * 0.35 * hop
		if _again(0.4, delta):
			_ring(v.position, 1.4, -16.0)
			for s: float in [-1.0, 1.0]:
				bits.add(v.position + _right() * s * 1.5, Vector3.UP * 1.2, 0.2, 0.6, Color("eefcf8"), 6.0)
		_was = 1.0
		return
	_ball(delta)


func _empty(delta: float) -> void:
	v.visible = false
	if _drops != null:
		_drops.visible = stage == FishTrick.Stage.GOOD
	match stage:
		FishTrick.Stage.GOOD:
			# Water runs off somebody you can't see, and for a moment you can.
			_wet_one(delta)
			if _again(0.05, delta):
				var a := randf() * TAU
				bits.add(v.target - _away() * -0.5 + Vector3(cos(a) * 0.35, 0.35 * sin(a * 2.0), sin(a) * 0.35), Vector3.ZERO, 0.09, 0.8, Color("dff4f4"), 9.0)
		FishTrick.Stage.BAD:
			if _again(0.06, delta):
				_ring(v.target, 0.9, 16.0)
				bits.add(Vector3(v.target.x, _level(), v.target.z), Vector3.UP * 1.6, 0.16, 0.5, Color("eefcf8"), 7.0)
		_:
			if _again(0.8, delta):
				_ring(v.target, 0.5, -9.0)


## It comes up when it gets hot: first single puffs, like a train, then a jet, and the lid can't keep still.
func _boil_over(delta: float) -> void:
	var hot := clampf(_shown, 0.0, 1.0)
	var bad := stage == FishTrick.Stage.BAD
	v.set_instance_shader_parameter("flush", Color(Color("ff7a2c"), 0.60 * smoothstep(0.3, 1.0, hot)))
	var out := 0.0
	if v.position.y > _level() - 1.6 and stage == FishTrick.Stage.ON:
		# Its spout and its lid come out of the water, and it sits up straight to whistle.
		out = smoothstep(0.26, 0.58, hot)
		v.position.y = lerpf(v.position.y, _level() + v._size.z * (0.24 + 0.02 * sin(age * 9.0) * hot), out)
		if out > 0.05:
			_look_to(_at_you().rotated(Vector3.UP, 0.85) * Vector3(1, 0, 1), 6.0 * out, delta)
			_turn(v._facing)
	_sits_up = move_toward(_sits_up, out, 5.0 * delta)
	var spout := v.position + v.basis * Vector3(0, 0.17, -0.47)
	if bad:
		_look_to(_away() + Vector3.UP * 0.25, 9.0, delta)
		_turn(v._facing, Basis(Vector3.BACK, age * 9.0))
		if _again(0.016, delta):
			_steam.add(spout, -_away() * 5.0 + Vector3(randf_range(-1, 1), randf_range(0.2, 1.8), randf_range(-1, 1)), 0.75, 0.9, Color("ffffff"), -1.0, true)
	elif hot > 0.16:
		var jets := smoothstep(0.50, 0.72, hot)
		var above := out > 0.35 or v.position.y > _level() - 0.1
		if _again(lerpf(0.34, 0.035, pow(hot, 0.7)), delta):
			var at := spout if above else Vector3(v.position.x + randf_range(-0.4, 0.4), _level(), v.position.z + randf_range(-0.4, 0.4))
			var way := Vector3.UP * lerpf(1.3, 4.6, jets) - v._facing * lerpf(-0.35, -1.1, jets) + Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25))
			_steam.add(at, way, lerpf(0.42, 0.62, hot), lerpf(1.3, 1.7, hot), Color("ffffff").lerp(Color("dbe9f2"), randf()), -0.7, true)
			_ring(Vector3(v.position.x, 0, v.position.z), 0.5 + 0.6 * hot, -10.0 * hot)
			if jets < 0.4:
				_sound("trick_puff", at, lerpf(-14.0, -8.0, hot), 1.5 + 0.4 * hot)
		v.basis = v.basis * Basis(Vector3.BACK, 0.13 * smoothstep(0.4, 1.0, hot) * sin(age * 38.0))
	# The lid hops: a bit at first, then it's hardly ever down.
	var rattle := smoothstep(0.24, 0.85, hot)
	var hop := absf(sin(age * lerpf(13.0, 27.0, rattle))) * (0.55 + 0.45 * sin(age * 7.3))
	v.set_instance_shader_parameter("split", rattle * (0.25 + 1.75 * hop))
	if rattle > 0.1 and hop < 0.12 and _lid <= 0.0:
		_lid = 0.11
		_sound("clink", v.position, lerpf(-16.0, -7.0, rattle), 1.2 + randf() * 0.3)
	_lid -= delta


## The whistle climbs with the heat.
func _sing(delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _whistle == null:
		_whistle = AudioStreamPlayer3D.new()
		var tune: AudioStreamWAV = (load("res://assets/sounds/old_whistle.wav") as AudioStreamWAV).duplicate()
		tune.loop_mode = AudioStreamWAV.LOOP_FORWARD
		tune.loop_begin = 0
		tune.loop_end = int(tune.get_length() * tune.mix_rate)
		_whistle.stream = tune
		_whistle.bus = "Effects"
		_whistle.max_distance = 60.0
		_whistle.unit_size = 14.0
		_whistle.volume_db = -60.0
		add_child(_whistle)
		_whistle.play()
	var hot := clampf(_shown, 0.0, 1.0) if stage != FishTrick.Stage.OFF else 0.0
	_whistle.global_position = v.position
	_whistle.volume_db = lerpf(_whistle.volume_db, -60.0 if hot < 0.25 else lerpf(-26.0, 0.0, smoothstep(0.25, 1.0, hot)), 1.0 - exp(-9.0 * delta))
	_whistle.pitch_scale = lerpf(0.72, 1.32, hot)


func glass_wide() -> float:
	match kind:
		"mother": return v._size.z * (1.5 if _on() else 1.1)
		"mayor": return v._size.z * (1.0 + 2.2 * minf(_shown, 1.0))
		"thief": return 3.2 if _on() else v._size.z * 1.6
		"nobody": return 0.9
	return v._size.z * 1.2


## Its hats are what we look at, itself is under one of them.
func sticks_out() -> bool:
	return kind == "thief" and _on() or super()


func glass_air() -> bool:
	return _on() and kind in ["mother", "thief", "mayor"] or kind in ["sunday", "kettle"] and v.position.y > _level() - 0.4 or stage == FishTrick.Stage.GOOD and age > 0.3


func glass_way() -> float:
	return 0.0


func glass_dark() -> float:
	return 0.0
