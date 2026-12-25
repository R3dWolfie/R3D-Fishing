class_name LegendView
extends TrickView
## The tricks of the six old ones, as everybody sees them.

const TUGS := 7                  # small ones on Mother Sprat's line
const EACH_HAT := [0, 1, 4]      # which three lie on the water

var _whistle: AudioStreamPlayer3D
var _drops: LegendLooks.Wet
var _wound := false              # popped out from between the posts


func _process(delta: float) -> void:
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


## A tug of war: the small ones hang on the line in a row with their heels dug in.
func _heave(delta: float) -> void:
	var on := _on() or stage == FishTrick.Stage.TELL and age > 0.3
	var small := FishDB.ids().find("sprat")
	var tip := angler.rod_tip() if angler != null else v.position + Vector3.UP
	if _on():
		# Head and shoulders out of the water, where you can see who it is.
		v.position.y = _level() + v._size.z * (0.13 + 0.05 * _shown) * smoothstep(0.0, 0.5, age)
	var mouth := v.position + v._facing * v._size.z * 0.48
	var way := (tip - mouth)
	for i in TUGS:
		var one := _double("tug%d" % i, FishMesh.get_mesh(small))
		var flies := stage == FishTrick.Stage.GOOD and age < 1.5
		one.visible = on or flies
		if not one.visible:
			continue
		var t := 0.12 + 0.115 * i
		var size := 0.50 + 0.06 * (i % 3)
		if flies:
			# They let go, and that was a mistake.
			var a := i * 2.4
			var out := Vector3(cos(a), 0, sin(a)) * (2.0 + 0.5 * (i % 3))
			var s := age / 1.5
			one.global_transform = Transform3D(Basis(Vector3(sin(a), 0.4, cos(a)).normalized(), age * 14.0 + i).scaled(Vector3.ONE * size), _from + out * s * 1.5 + Vector3.UP * (0.6 + 4.0 * (2.2 + 0.3 * (i % 2)) * s * (1.0 - s) - 1.2 * s))
		else:
			var at := mouth + way * t
			var pulls := _shown
			var side := _right() * (1.0 if i % 2 else -1.0)
			# Mouths on the line, tails out to both sides like oars, and all back at once when it's "now".
			var back := (-way.normalized() * lerpf(-0.25, 1.1, pulls) + Vector3.DOWN * lerpf(0.75, 0.15, pulls) + side).normalized()
			var shake := Vector3(0, 0.05 * sin(age * 30.0 + i * 1.7) * pulls + 0.05 * sin(age * 5.0 + i), 0)
			one.global_transform = Transform3D(Basis.looking_at(-back, Vector3.UP if absf(back.y) < 0.95 else Vector3.RIGHT).scaled(Vector3.ONE * size), at + back * size * 0.47 + shake - way.normalized() * 0.18 * pulls)
		one.set_instance_shader_parameter("swim_phase", age * lerpf(10.0, 44.0, _shown) + i)
		one.set_instance_shader_parameter("swim_amount", lerpf(0.08, 0.26, _shown))
	match stage:
		FishTrick.Stage.ON:
			_look_to(-_away() + Vector3.UP * 0.42, 6.0, delta)
			_turn(v._facing, Basis(Vector3.RIGHT, 0.10 * _shown), Vector3(1.0 + 0.05 * _shown, 1.0 - 0.04 * _shown, 1.0))
			if _shown > 0.3 and _again(0.08, delta):
				_ring(v.position, 1.3, 14.0)
				bits.add(Vector3(v.position.x, _level(), v.position.z) + _right() * randf_range(-1.0, 1.0), Vector3.UP * 2.2 - way.normalized() * 0.8, 0.22, 0.6, Color("eefcf8"), 7.0)
		FishTrick.Stage.GOOD:
			var s := clampf(age / LegendTricks.Heave.LANDS, 0.0, 1.0)
			_look_to(-_away() * 0.6 + Vector3.UP * (1.0 - 2.0 * s), 9.0, delta)
			# On her side by the time she's down.
			_turn(v._facing, Basis(Vector3.BACK, 1.5 * smoothstep(0.3, 1.0, s) + 0.1 * sin(age * 17.0)))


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


## Asleep. One eye comes open the more it notices.
func _doze(delta: float) -> void:
	var eye := _part("eye", _eye())
	var wakes := clampf(_shown, 0.0, 1.0) if stage != FishTrick.Stage.OFF else 0.0
	_look_to(-_away(), 2.0, delta)
	var breath := sin(Clock.now * 1.5)
	var yawn := smoothstep(0.1, 0.5, age) * (1.0 - smoothstep(1.2, 1.6, age)) if stage == FishTrick.Stage.BAD else 0.0
	_turn(v._facing, Basis(Vector3.BACK, 0.05 * sin(Clock.now * 0.9)) * Basis(Vector3.RIGHT, 0.45 * yawn), Vector3(1.0 + 0.02 * breath, 1.0 + 0.05 * breath + 0.16 * yawn, 1.0 - 0.05 * yawn))
	v.position.y = maxf(v.position.y, _level() - v._size.z * 0.10) if v.position.y > _level() - 0.6 else v.position.y
	eye.visible = wakes > 0.12
	if eye.visible:
		var open := smoothstep(0.12, 1.0, wakes)
		eye.global_transform = Transform3D(v.basis.orthonormalized() * Basis.from_scale(v._size * Vector3(1.0, 0.25 + 0.75 * open, 1.0)), v.position + v.basis * Vector3(0.205, 0.075, -0.385))
	if wakes < 0.5 and stage == FishTrick.Stage.ON and _again(1.35, delta):
		_snore(self, v.position + v.basis * Vector3(0.05, 0.3, -0.45), -7.0)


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


## A z goes up, and the sound that belongs to it.
static func _snore(on: Node, at: Vector3, db: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var z := Label3D.new()
	z.text = "z"
	z.font = UiKit.FONT
	z.font_size = 96
	z.outline_size = 22
	z.pixel_size = 0.005
	z.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	z.modulate = Color("eaf2ff")
	z.outline_modulate = Color("3d4a78")
	z.top_level = true
	on.add_child(z)
	z.global_position = at
	var way := Vector3(randf_range(-0.3, 0.3), 1.5, randf_range(-0.3, 0.3))
	var t := z.create_tween().set_parallel()
	t.tween_property(z, "global_position", at + way, 2.4)
	t.tween_property(z, "scale", Vector3.ONE * 1.9, 2.4)
	t.tween_property(z, "modulate:a", 0.0, 0.8).set_delay(1.6)
	t.tween_property(z, "outline_modulate:a", 0.0, 0.8).set_delay(1.6)
	t.chain().tween_callback(z.queue_free)
	Sfx.play_at("crumpet_snore", at, db, 1.55, 30.0)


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


func _boil_over(delta: float) -> void:
	var hot := clampf(_shown, 0.0, 1.0)
	v.set_instance_shader_parameter("flush", Color(Color("ff7a2c"), 0.55 * smoothstep(0.3, 1.0, hot)))
	if v.position.y > _level() - 1.3 and stage == FishTrick.Stage.ON:
		# Its spout and its lid come out of the water, and it sits up straight to whistle.
		var out := smoothstep(0.38, 0.66, hot)
		v.position.y = lerpf(v.position.y, _level() + v._size.z * 0.17, out)
		if out > 0.05:
			_look_to(_at_you().rotated(Vector3.UP, 0.75) * Vector3(1, 0, 1), 7.0 * out, delta)
			_turn(v._facing)
	var above := v.position.y > _level() - 0.25
	var spout := v.position - v.basis.z * 0.46 + v.basis.y * 0.14
	if hot > 0.2 and _again(lerpf(0.30, 0.045, hot), delta):
		var at := spout if above else Vector3(v.position.x + randf_range(-0.4, 0.4), _level(), v.position.z + randf_range(-0.4, 0.4))
		bits.add(at, Vector3.UP * lerpf(0.9, 3.0, hot) + _right() * randf_range(-0.4, 0.4), lerpf(0.18, 0.40, hot), 0.9, Color("ffffff"), -1.2)
		_ring(at, 0.4 + 0.5 * hot, -14.0 * hot)
	if stage == FishTrick.Stage.BAD:
		_look_to(_away() + Vector3.UP * 0.25, 9.0, delta)
		_turn(v._facing, Basis(Vector3.BACK, age * 9.0))
		if _again(0.02, delta):
			bits.add(spout, -_away() * 5.0 + Vector3(randf_range(-1, 1), randf_range(0, 1.4), randf_range(-1, 1)), 0.5, 0.7, Color("ffffff"), -1.0)
	else:
		v.basis = v.basis * Basis(Vector3.BACK, 0.14 * smoothstep(0.5, 1.0, hot) * sin(age * 38.0))
	v.set_instance_shader_parameter("split", smoothstep(0.35, 0.9, hot))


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
		"mother": return v._size.z * 1.1
		"mayor": return v._size.z * (1.0 + 2.2 * minf(_shown, 1.0))
		"thief": return 3.2 if _on() else v._size.z * 1.6
		"nobody": return 0.9
	return v._size.z * 1.2


func glass_air() -> bool:
	return _on() and kind in ["mother", "thief"] or kind == "sunday" and v.position.y > _level() - 0.5 or stage == FishTrick.Stage.GOOD and age > 0.3


func glass_way() -> float:
	return 0.0


func glass_dark() -> float:
	return 0.0
