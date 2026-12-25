class_name TrickView
extends Node3D
## What everybody sees of a fish that's up to something on a line: the ball in the air, five of
## them in a row, the jump over somebody's head. The angler's own computer knows exactly, the
## others are told the stage, a number and a place by the host (TrickPost) and draw the same.

const DIZZY := 2.6
const BALL := 1.4                # half as wide as this, for a fish that's 1 long
const RED := Color("e2392b")

var v: FishView
var kind := ""
var stage := 0
var amount := 0.0
var spot := Vector3.ZERO
var angler: Player               # whose line it is
var age := 0.0                   # seconds in this stage
var bits := TrickLooks.Bits.new()
var _exact := false              # it's our own line
var _shown := 0.0                # amount, evened out
var _from := Vector3.ZERO        # where it was when the stage began
var _dizzy := 0.0
var _stars: MeshInstance3D
var _parts := {}
var _friends: Array = []         # FishViews that hang on
var _joined: Array = []          # and since when each does
var _wet := {}                   # who was under water at the last look
var _beat := 0.0
var _was := 0.0
var _hop := 9.0
var _full := 0.0
var _out := -1.0                 # seconds since it left the water to speak its mind
var _roll := 0.0
var _face := Vector3.FORWARD      # which way we have it look, whatever way it's pulled
var _fork: MeshInstance3D
var _beads: Array = []           # what we did, on its way down the line


func _ready() -> void:
	v.extra_cull_margin = 3.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(bits)


func _part(name_: String, mesh: Mesh, paint: Material = null) -> MeshInstance3D:
	if not _parts.has(name_):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = paint if paint != null else Scenery.material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		mi.visible = false
		add_child(mi)
		_parts[name_] = mi
	return _parts[name_]


## Another fish of its kind, or a piece of one.
func _double(name_: String, mesh: Mesh) -> MeshInstance3D:
	var fresh := not _parts.has(name_)
	var mi := _part(name_, mesh, FishLook.wild(false))
	if fresh:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.set_instance_shader_parameter("swim_amount", 0.12)
	return mi


## The latest news. `since` is how long the stage has been going on, if that's known.
func follow(stage_: int, amount_: float, spot_: Vector3, who: Player, since := -1.0) -> void:
	_exact = since >= 0.0
	if who != null:
		angler = who
	var was := stage
	var before := amount
	amount = amount_
	spot = spot_
	if stage_ != was:
		stage = stage_
		age = 0.0
		_from = v.target
		_face = v._facing
		_out = -1.0
		if stage != FishTrick.Stage.OFF:
			_shown = amount
		_changed(was)
	elif before != amount:
		_more(before)
	if _exact and stage != FishTrick.Stage.OFF:
		age = since


func with(who: Array) -> void:
	for one: FishView in _friends:
		if is_instance_valid(one) and one not in who:
			one.led = false
			_sound("plop", one.position, -9.0, 1.5)
			bits.add(one.position, Vector3.UP * 0.6, 0.12, 0.7, Color("dff6f2"), -1.0)
	var joined: Array = []
	for one: Variant in who:
		joined.append(_joined[_friends.find(one)] if one in _friends else 0.0)
	_friends = who.filter(func(one: Variant) -> bool: return is_instance_valid(one))
	_joined = joined
	for one: FishView in _friends:
		one.led = true


func _sound(what: String, at: Vector3, db := -6.0, pitch := 1.0) -> void:
	if DisplayServer.get_name() != "headless" or Settings.now.captions:
		Sfx.play_at(what, at, db, pitch, 40.0)


## The top of the water it's in: the sea, or a pool in a cave.
func _level() -> float:
	var line := v.world.caves.air_line(v.target) if v.world != null else NAN
	return Ocean.height(v.position.x, v.position.z) if is_nan(line) else line


## The way from the angler to the fish, flat.
func _away() -> Vector3:
	if angler == null:
		return Vector3.FORWARD
	var to := v.position - angler.global_position
	to.y = 0.0
	return to.normalized() if to.length_squared() > 0.01 else Vector3.FORWARD


## And to its right, seen from the angler.
func _right() -> Vector3:
	return _away().cross(Vector3.UP)


func _far() -> float:
	return Vector2(v.target.x - angler.global_position.x, v.target.z - angler.global_position.z).length() if angler != null else 8.0


func _on() -> bool:
	return stage == FishTrick.Stage.ON


func done() -> bool:
	return stage == FishTrick.Stage.OFF and _dizzy <= 0.0 and _friends.is_empty() and bits.empty()


func _process(delta: float) -> void:
	if not is_instance_valid(v) or v.is_queued_for_deletion():
		queue_free()
		return
	age += delta
	_dizzy = maxf(0.0, _dizzy - delta)
	_hop += delta
	_lead_friends(delta)
	bits.step(delta)
	if done():
		v.trick = null
		_let_go()
		queue_free()


## The fish as it was before.
func _let_go() -> void:
	v.set_instance_shader_parameter("flush", Color(0, 0, 0, 0))
	v.set_instance_shader_parameter("lamp", 1.0)
	v.set_instance_shader_parameter("puff", Vector4.ZERO)
	v.extra_cull_margin = 0.0
	v.visible = true
	v.basis = v.basis.orthonormalized().scaled(v._size)


# ------------------------------------------------------------------ news

func _changed(was: int) -> void:
	var good := stage == FishTrick.Stage.GOOD
	var on := stage == FishTrick.Stage.ON
	var tell := stage == FishTrick.Stage.TELL
	var over := stage == FishTrick.Stage.OFF
	if was == FishTrick.Stage.GOOD and over:
		_dizzy = DIZZY
	_beat = 0.0
	match kind:
		"butterbelly":
			if on:
				_sound("plop", v.position, -2.0, 0.8)
				_ring(v.position, 0.6, -20.0)
			elif good:
				_sound("trick_whizz", v.position, 0.0)
			elif was == FishTrick.Stage.GOOD:
				_sound("splash", v.position, -3.0, 1.1)
				_spray(9, 2.4)
		"grumpfish":
			if on:
				_sound("trick_thump", v.position, -4.0)
				_dust(6)
			elif good:
				_sound("trick_huff", v.position, 0.0, 0.8)
			elif was == FishTrick.Stage.GOOD:
				_sound("splash", v.position, 0.0, 0.8)
				_spray(14, 3.6)
		"noodle_eel":
			if tell:
				_sound("squeak", _knot_at(), -8.0, 0.8)
			elif good:
				_sound("trick_pling", _knot_at(), -2.0)
				for i in 8:
					bits.add(_knot_at(), Vector3(cos(i * 0.8), sin(i * 0.8), sin(i * 2.1)) * 1.8, 0.10, 0.5, Color("fff0c0"))
		"moonjaw":
			if on:
				_sound("splash", v.position, 2.0, 0.8)
				_spray(16, 4.6)
		"lantern_gob":
			if tell:
				_sound("click", v.position, -8.0, 0.7)
			elif was == FishTrick.Stage.GOOD:
				_sound("splash", v.position, -2.0, 0.9)
				_spray(9, 2.4)
		"blind_loach":
			if tell:
				_sound("plop", v.position, -8.0, 0.8)
			elif good:
				_sound("trick_pop", v.position, 0.0)
				_spray(8, 2.4)
		"twain":
			if on:
				_sound("trick_burst", v.position, -4.0, 0.7)
				_sound("plop", v.position, -4.0, 1.2)
			elif stage == FishTrick.Stage.BAD:
				_sound("plop", v.position, -6.0, 0.9)
		"nightbloom":
			if good:
				_sound("umbrella", v.position, 2.0, 1.25)
				_spray(8, 2.6)
			elif was == FishTrick.Stage.GOOD:
				_sound("plop", v.position, -3.0, 0.9)
		"prismit":
			if on:
				_sound("trick_burst", v.position, -4.0, 1.4)
			elif good:
				for who in [-1, 0, 1]:
					if who != BayTricks.Three.real_of(amount) and BayTricks.Three.there(amount, who):
						_glitter(_slot(who))
			elif was == FishTrick.Stage.GOOD:
				_sound("splash", v.position, -3.0)
				_spray(8, 2.4)
		"beadle":
			if on:
				_sound("trick_thump", v.position, -6.0, 1.3)
				_dust(5)
			elif was == FishTrick.Stage.GOOD:
				_sound("plop", v.position, -4.0, 0.9)
		"lampion":
			if tell:
				_sound("trick_puff", v.position, -4.0, 1.5)
			elif good:
				_sound("trick_peek", v.position, -3.0, 1.35)
				_spray(6, 2.0)
			elif was == FishTrick.Stage.GOOD:
				_sound("plop", v.position, -4.0, 1.2)
				_spray(6, 1.8)
		"echo":
			if tell:
				_sound("echo_hum", v.position, -8.0, 1.2)
			elif was == FishTrick.Stage.GOOD:
				_sound("splash", v.position, 0.0, 0.8)
				_spray(14, 3.6)


## The same stage, another number.
func _more(before: float) -> void:
	match kind:
		"grumpfish":
			if _on() and amount > before:
				_hop = 0.0
				_sound("trick_huff", v.position, -5.0, 1.0 + 0.25 * amount)
				for s: float in [-1.0, 1.0]:
					for i in 3:
						bits.add(v.position + v.basis.x * 0.30 * s + v.basis.y * 0.2, v.basis.x.normalized() * s * (0.9 + 0.5 * i) + Vector3.UP * 0.7, 0.13 + 0.03 * i, 0.9, Color("ffe9e2"), -1.6)
			elif stage == FishTrick.Stage.GOOD and _out < 0.0 and amount >= 1.0:
				_out = 0.0
				_sound("splash", v.position, 2.0, 0.8)
				_sound("trick_grumble", v.position, 3.0, 0.9)
				_spray(18, 4.4)
				_ring(v.position, 1.2, -40.0)
		"moonjaw":
			if before < 0.5 and amount >= 0.5 and _on():
				_sound("splash", spot, 4.0, 0.7)
				_spray(18, 5.0, spot)
				_ring(spot, 1.5, -46.0)
		"lantern_gob":
			if stage == FishTrick.Stage.GOOD and before > 0.5 and amount < 0.5:
				_sound("trick_peek", v.position, 2.0, 0.8)
				_sound("splash", v.position, -4.0, 1.1)
				_spray(10, 2.8)
		"prismit":
			if _on():
				for who in [-1, 0, 1]:
					if BayTricks.Three.there(before, who) and not BayTricks.Three.there(amount, who):
						_glitter(_slot(who))


func _ring(at: Vector3, wide: float, hard: float) -> void:
	SeaRipples.touch(at, wide, hard, 14.0)


## Drops thrown up where something big went in or out.
func _spray(many: int, hard: float, at := Vector3.INF) -> void:
	var from := v.position if not at.is_finite() else at
	from.y = _level()
	for i in many:
		var a := i * 2.4
		bits.add(from, Vector3(cos(a), 0, sin(a)) * hard * (0.25 + 0.05 * (i % 5)) + Vector3.UP * hard * (0.6 + 0.12 * (i % 4)), 0.13 + 0.035 * (i % 4), 1.1, Color("e4fbf6"), 9.0)


func _dust(many: int) -> void:
	for i in many:
		var a := i * TAU / many
		bits.add(v.position - Vector3.UP * 0.2, Vector3(cos(a), 0.35, sin(a)) * 0.9, 0.24, 0.9, Color("d9c9a0"), -0.2)


## One that was never there comes to nothing.
func _glitter(at: Vector3) -> void:
	_sound("trick_burst", at, 0.0)
	for i in 14:
		var a := i * 2.4
		bits.add(at, Vector3(cos(a), sin(i * 1.7) * 0.8 + 0.5, sin(a)) * 2.2, 0.12, 0.8, Color("b9a0ff").lerp(Color("8ff0f0"), float(i % 3) * 0.5), 3.0)


# ------------------------------------------------------------------ where it is

## Where one of the three is, for the ones that leap side by side.
func _slot(who: int) -> Vector3:
	var at := v.target + _right() * BayTricks.Three.gap(_far()) * who * smoothstep(0.0, 0.6, age if _on() else 1.0)
	at.y = _level() - 0.25 + BayTricks.hops(age + 0.10 * who, BayTricks.Three.LEAP_EACH, BayTricks.Three.HIGH) * smoothstep(0.0, 0.5, age)
	return at


## The host's word is ten times a second. What flies in a curve is worked out here instead.
func place(middle: Vector3) -> Vector3:
	var good := stage == FishTrick.Stage.GOOD
	match kind:
		"butterbelly":
			if good and not _exact:
				return BayTricks.whizz(spot, amount, _level(), age)
			if _on():
				return middle - v._facing * v._size.z * maxf(0.0, BALL * _full - 0.40)          # it's the mouth that hangs on the line
		"moonjaw":
			if _on() and amount < 0.5 and not _exact:
				return BayTricks.arc(_from, spot, (angler.global_position.y if angler != null else 0.0) + 5.0, age)
		"noodle_eel":
			if _on() or stage == FishTrick.Stage.TELL:
				var a := age * 3.6
				return middle + Vector3(cos(a), 0.0, sin(a)) * 0.75 * smoothstep(0.0, 0.5, age if stage == FishTrick.Stage.TELL else 1.0)
		"prismit":
			if _on():
				return _slot(BayTricks.Three.real_of(amount))
			if good:
				# It hangs there a moment longer than it should.
				var at := _slot(BayTricks.Three.real_of(amount))
				at.y = _level() + 1.5 * (1.0 - pow(clampf((age - 0.45) / 0.45, 0.0, 1.0), 2.0)) - 0.15
				return at
		"beadle":
			if good and not _exact:
				return BayTricks.Roll.wheel(_from, spot, _level(), age)
		"lampion":
			if good and angler != null:
				var tip := angler.rod_tip() - Vector3.UP * v._size.z * 0.40
				var at := _from.lerp(tip, smoothstep(0.0, 0.35, age))
				return at + Vector3.UP * 0.7 * sin(PI * clampf(age / 0.35, 0.0, 1.0))
	return middle


## Where our line ends: at the fish, or at the float it pulls about.
func line_end(hook: Vector3) -> Vector3:
	var good := stage == FishTrick.Stage.GOOD
	match kind:
		"noodle_eel":
			if _on() or stage == FishTrick.Stage.TELL:
				return v.position + v._facing * v._size.z * 0.46
		"grumpfish":
			if _on():
				return v.position + v._facing * v._size.z * 0.24 + Vector3.UP * v._size.z * 0.33        # over its shoulder
		"prismit":
			if _on():
				return _float_at() + Vector3.UP * 0.1
			if good:
				return v.position + v._facing * v._size.z * 0.4
		"twain":
			if _on() or good:
				return _fork_at()
		"lantern_gob", "echo":
			if good or _on():
				return v.position + v.basis.z * -0.5 - v.basis.y * 0.10
		"lampion":
			if good:
				return v.position + Vector3.UP * v._size.z * 0.42
	return hook


func _float_at() -> Vector3:
	var at := spot
	at.y = Ocean.height(at.x, at.z) - 0.06 - 0.10 * absf(sin(age * 9.0))
	return at


# ------------------------------------------------------------------ how it looks

func pose(delta: float) -> void:
	_shown = lerpf(_shown, amount, 1.0 - exp(-8.0 * delta))
	match kind:
		"butterbelly": _ball(delta)
		"grumpfish": _cross(delta)
		"noodle_eel": _knotted(delta)
		"moonjaw": _leaping(delta)
		"lantern_gob": _dark(delta)
		"blind_loach": _hiding(delta)
		"twain": _halves(delta)
		"nightbloom": _umbrella(delta)
		"prismit": _three(delta)
		"beadle": _rolling(delta)
		"lampion": _lantern(delta)
		"echo": _copying(delta)
	_show_stars(delta)


func _show_stars(delta: float) -> void:
	var early: bool = stage == FishTrick.Stage.GOOD and (kind in ["noodle_eel", "moonjaw"] or kind == "twain" and age > 0.42 or kind == "beadle" and age > 2.2)
	var on := _dizzy > 0.0 and stage == FishTrick.Stage.OFF or early
	if not on and _stars == null:
		return
	if _stars == null:
		_stars = _part("stars", TrickLooks.stars())
	_stars.visible = on
	if on:
		var size := clampf(v._size.z * 0.30, 0.16, 0.6)
		var head := v.position + v._facing * v._size.z * 0.36
		_roll += delta * 4.2
		_stars.global_transform = Transform3D(Basis(Vector3.UP, _roll).scaled(Vector3.ONE * size * minf(1.0, _dizzy * 2.0 if not early else age * 4.0)), head + Vector3.UP * (v._size.z * 0.22 + 0.10 + 0.03 * sin(_roll * 1.3)))


## Turns its nose that way, this quickly.
func _look_to(way: Vector3, quick: float, delta: float) -> void:
	if way.length_squared() > 0.0001:
		_face = _face.slerp(way.normalized(), 1.0 - exp(-quick * delta)).normalized()
	v._facing = _face


## Straight at whoever holds the rod.
func _at_you() -> Vector3:
	return angler.eye() - v.position if angler != null else -_away()


## Turned this way and stretched like this along its own x, y and z.
func _turn(face: Vector3, turn := Basis.IDENTITY, stretch := Vector3.ONE) -> void:
	if absf(face.normalized().y) > 0.985:
		face += Vector3(0.12, 0, 0.12)
	v.basis = Basis.looking_at(face) * turn * Basis.from_scale(v._size * stretch)


## Ready this often, in seconds.
func _again(every: float, delta: float) -> bool:
	_beat += delta
	if _beat < every:
		return false
	_beat = 0.0
	return true


func _ball(delta: float) -> void:
	match stage:
		FishTrick.Stage.TELL:
			# Puff, puff, puff.
			if _again(0.27, delta):
				_sound("trick_puff", v.position, -4.0, 0.85 + 0.5 * amount)
			_turn(v._facing)
			_puff(clampf(amount + 0.10 * sin(age * 23.0), 0.0, 1.15))
		FishTrick.Stage.ON:
			# Hanging there by its mouth, looking down the line at who has the other end.
			_look_to(angler.rod_tip() - v.position if angler != null else -_away(), 4.0, delta)
			var roll := Basis(Vector3.BACK, 0.16 * sin(age * 1.9)) * Basis(Vector3.RIGHT, 0.12 * sin(age * 1.3))
			var tight := 0.03 * sin(age * 31.0) * clampf((_was - amount) / maxf(delta, 0.001), 0.0, 1.0)
			_turn(v._facing, roll)
			_puff(lerpf(0.45, 1.0, _shown) + tight)
			if amount < _was - 0.0005 and _again(0.07, delta):
				var mouth := v.position + v._facing * v._size.z * (BALL * _full + 0.1)
				bits.add(mouth, (v._facing.cross(Vector3.UP) + Vector3.UP * 0.25) * 2.4, 0.16, 0.55, Color("ffffff"), -0.6)
				if randf() < 0.35:
					_sound("trick_hiss", mouth, -10.0, 0.9 + 0.5 * (1.0 - amount))
			_was = amount
		FishTrick.Stage.GOOD:
			var t := clampf(age / BayTricks.WHIZZ, 0.0, 1.0)
			var ahead := BayTricks.whizz(spot, amount, _level(), age + 0.03) - BayTricks.whizz(spot, amount, _level(), age)
			_turn(ahead if ahead.length_squared() > 0.00001 else v._facing, Basis(Vector3.BACK, age * 21.0))
			_puff(lerpf(0.5, 0.0, t) + 0.10 * sin(age * 47.0) * (1.0 - t))
			if _again(0.035, delta):
				bits.add(v.position - ahead.normalized() * v._size.z * 0.4, -ahead.normalized() * 1.5, 0.22, 0.5, Color("ffffff"))
		FishTrick.Stage.BAD:
			_turn(v._facing, Basis(Vector3.BACK, 0.2 * sin(age * 2.0)))
			_puff(_shown)
		_:
			# Empty, and a bit too big for itself.
			_puff(0.0)
			if _dizzy > 0.4:
				_turn(v._facing, Basis(Vector3.BACK, 0.35 * sin(age * 6.0) * minf(1.0, _dizzy - 0.4)), Vector3(0.62, 0.94 + 0.05 * sin(age * 17.0), 1.0))


## A flat fish with this much air in it: from 0.2 wide to a ball with fins.
func _puff(full: float) -> void:
	_full = full
	v.set_instance_shader_parameter("puff", Vector4(0.20, 0.345, 0.45, lerpf(0.19, BALL, full)) if full > 0.0 else Vector4.ZERO)


func _cross(delta: float) -> void:
	var red := 0.0
	match stage:
		FishTrick.Stage.ON:
			red = 0.12 + 0.50 * _shown
			# Its back to you. A tug makes it hop and look over its shoulder.
			var hop := sin(clampf(_hop / 0.34, 0.0, 1.0) * PI)
			var glance := smoothstep(0.2, 0.4, _hop) * (1.0 - smoothstep(0.75, 1.0, _hop)) * 2.2
			_look_to(_away(), 7.0, delta)
			_turn(v._facing.rotated(Vector3.UP, glance), Basis(Vector3.RIGHT, 0.15), Vector3(1.0 + 0.10 * hop, 1.0 - 0.10 * hop, 1.0))
			v.position.y += 0.30 * hop - 0.05 + v._size.y * 0.30
			# You can tell from up there how cross it is: the water over it starts to boil.
			if amount > 0.2 and _again(lerpf(0.34, 0.07, amount), delta):
				_boil(amount)
		FishTrick.Stage.GOOD:
			red = 0.72
			if _out >= 0.0:
				_out += delta
				var up := BayTricks.Cross.rise(_out)
				_look_to(_at_you(), 14.0, delta)
				# Bigger than it is, with all that to say. It shakes, and waves its paddles about.
				var say := sin(_out * 34.0) * smoothstep(0.1, 0.3, _out)
				_turn(v._facing, Basis(Vector3.BACK, 0.07 * say) * Basis(Vector3.RIGHT, 0.10 * sin(_out * 17.0)), Vector3.ONE * lerpf(1.05, 1.75 / maxf(0.9, v._size.z), up) * Vector3(1.0 + 0.04 * say, 1.0 - 0.05 * say, 1.0))
				if _again(0.10, delta):
					for s: float in [-1.0, 1.0]:
						bits.add(v.position + v.basis.x * 0.32 * s + v.basis.y * 0.28, v.basis.x.normalized() * s * 1.6 + Vector3.UP * 0.9, 0.24, 0.6, Color("fff1ea"), -1.4)
			else:
				_look_to(-_away() + Vector3.UP * 1.2, 9.0, delta)
				_turn(v._facing, Basis(Vector3.BACK, 0.16 * sin(age * 30.0)), Vector3(1.12, 1.12, 1.0))
				if _again(0.05, delta):
					bits.add(v.position + Vector3(randf_range(-0.3, 0.3), 0.1, randf_range(-0.3, 0.3)), Vector3.UP * 0.5, 0.22, 0.8, Color("fff1ea"), -1.4)
					_boil(1.0)
		FishTrick.Stage.OFF:
			red = 0.4 * minf(1.0, _dizzy)
	v.set_instance_shader_parameter("flush", Color(RED, red))


## Bubbles coming up over it.
func _boil(much: float) -> void:
	var at := Vector3(v.position.x + randf_range(-0.7, 0.7) * much, 0.0, v.position.z + randf_range(-0.7, 0.7) * much)
	at.y = Ocean.height(at.x, at.z)
	_ring(at, 0.35 + 0.35 * much, -16.0 * much)
	bits.add(at, Vector3.UP * (0.9 + 1.5 * much), 0.16 + 0.24 * much, 0.55, Color("f4fffb"), 3.0)
	if randf() < 0.4:
		_sound("drip", at, -8.0, 0.6 + 0.4 * randf())


## The knot starts out by the fish and comes up the line, hand over hand.
func _knot_at() -> Vector3:
	if angler == null:
		return v.position + Vector3.UP * 0.8
	var tip := angler.rod_tip()
	var way := line_end(angler.hook) - tip
	var far := lerpf(0.72, 0.0, smoothstep(0.0, 4.2, age + (0.0 if stage == FishTrick.Stage.TELL else 1.1)))
	return tip + way.normalized() * maxf(way.length() * far, minf(1.5, way.length() * 0.6))


func _knotted(delta: float) -> void:
	var knot := _part("knot", TrickLooks.knot())
	knot.visible = (_on() or stage == FishTrick.Stage.TELL) and _shown > 0.03 or stage == FishTrick.Stage.GOOD and age < 0.35
	if not knot.visible:
		return
	var at := _knot_at()
	var way := (angler.hook - angler.rod_tip()).normalized() if angler != null else Vector3.DOWN
	# Loose it's wide open, tight it's a hard little thing.
	var wide := lerpf(0.98, 0.42, _shown) * smoothstep(0.0, 0.12, _shown) if stage != FishTrick.Stage.GOOD else 0.98 + age * 3.4
	wide *= 1.0 + 0.08 * sin(age * 11.0)
	var right := _right()
	var turn := signf((spot - v.target).dot(right)) if spot != Vector3.ZERO else 1.0
	_roll += delta * turn * (3.4 - 1.5 * _shown)
	at += (right * sin(age * 7.3) + way.cross(right) * cos(age * 5.1)) * 0.07
	# It lies the way you see it whole, tipped over a little.
	var eyes := (at - angler.eye()).normalized() if angler != null else way
	var shut := 1.0 if stage != FishTrick.Stage.GOOD else 1.0 - age / 0.35
	knot.global_transform = Transform3D(Basis.looking_at(eyes, Vector3.UP if absf(eyes.y) < 0.95 else right) * Basis(Vector3.UP, 0.45 * sin(age * 3.1)) * Basis(Vector3.BACK, _roll) * Basis.from_scale(Vector3.ONE * maxf(0.001, wide * shut) * Vector3(1.0 + 0.10 * sin(age * 13.0), 1.0 - 0.10 * sin(age * 13.0), 1.0)), at)
	if _on() and _again(0.5, delta):
		_sound("squeak", at, -14.0, 0.7 + 0.5 * _shown)


func _leaping(delta: float) -> void:
	if stage == FishTrick.Stage.TELL:
		# The water humps up over it on its way back to you.
		if age > 0.95 and _again(0.05, delta):
			_ring(v.position, 1.1, 16.0)
			for s: float in [-1.0, 1.0]:
				bits.add(Vector3(v.position.x, _level(), v.position.z), _right() * s * 2.2 + Vector3.UP * 1.3, 0.20, 0.6, Color("eefcf8"), 6.0)
		return
	if not _on() or amount > 0.5:
		return
	var here := BayTricks.arc(_from, spot, 5.0, age)
	var ahead := BayTricks.arc(_from, spot, 5.0, age + 0.05) - here
	_look_to(ahead, 14.0, delta)
	_turn(v._facing, Basis(Vector3.BACK, sin(age * 3.0) * 0.35))
	if _again(0.04, delta):
		bits.add(v.position + Vector3(randf_range(-0.3, 0.3), -0.2, randf_range(-0.3, 0.3)), ahead * 3.0, 0.10 + randf() * 0.07, 1.4, Color("dcf6f7"), 8.0)


## Its lamp is out, and then it's on right in front of you, with everything behind it.
func _dark(delta: float) -> void:
	var out := 1.0 if (stage == FishTrick.Stage.TELL or _on() or stage == FishTrick.Stage.GOOD) and amount > 0.5 else 0.0
	var peek := stage == FishTrick.Stage.GOOD and out == 0.0
	v.set_instance_shader_parameter("lamp", 0.0 if out > 0.0 else (1.35 if peek else 1.0))
	if v._light != null:
		v._light.light_energy = 0.0 if out > 0.0 else (3.2 if peek else 0.9)
		v._light.omni_range = 9.0 if peek else 5.0
	if peek:
		_look_to(_at_you(), 30.0, delta)
		var t := age - BayTricks.Dark.DASH
		var pop := 1.0 + 0.30 * exp(-t * 5.0) * cos(t * 22.0)
		_turn(v._facing, Basis(Vector3.BACK, 0.13 * sin(t * 5.0)), Vector3(pop, 2.0 - pop, 1.0) * 1.06)
		if _again(0.16, delta):
			bits.add(v.position + v.basis.x * randf_range(-0.4, 0.4) - v.basis.y * 0.3, Vector3.DOWN * 0.4, 0.09, 0.6, Color("dcf6f0"), 8.0)


func _hiding(delta: float) -> void:
	var here := stage != FishTrick.Stage.OFF and spot != Vector3.ZERO
	var hole := _part("hole", TrickLooks.hole())
	hole.visible = here
	if not here:
		return
	var big := maxf(0.9, v._size.z) * 1.05
	var out := (angler.hook if angler != null else _from) - spot
	out = Vector3(_from.x - spot.x, 0.0, _from.z - spot.z) if out.length() < 0.6 else Vector3(out.x, out.y * 0.35, out.z)
	if out.length_squared() < 0.01:
		out = Vector3.BACK
	hole.global_transform = Transform3D(Basis.looking_at(out.normalized() + Vector3(0.001, 0, 0)).scaled(Vector3.ONE * big), spot + out.normalized() * 0.05)
	if _on():
		# Up it comes a bit at a time, and the ears go round first.
		var up := smoothstep(0.25, 1.0, amount)
		var here_y := v.position.y - _level()
		var listens := smoothstep(-0.25, 0.1, here_y)
		var side := sin(age * 1.7) + 0.5 * sin(age * 4.3)
		_look_to(out.normalized().lerp(-_away() + Vector3.UP * 1.3 + _right() * 0.7 * side * listens, up), 7.0, delta)
		_turn(v._facing, Basis(Vector3.BACK, 0.34 * sin(age * 2.6) * listens))
		v.position.y += v._size.z * 0.34 * listens
		v.set_instance_shader_parameter("flap", 0.9 * listens)
		if amount < _was - 0.02 and here_y > -0.5 and _was > 0.6 and _again(0.12, delta):
			_sound("plop", v.position, -4.0, 1.2)
			_ring(v.position, 0.4, -18.0)
			_spray(5, 1.6)
		elif _again(0.6, delta) and here_y < -0.3:
			bits.add(v.position + Vector3.UP * 0.2, Vector3.UP * 0.7, 0.08, 1.0, Color("dff6f2"), -0.8)
		_was = amount
	else:
		v.set_instance_shader_parameter("flap", 0.0)


func _fork_at() -> Vector3:
	var at := v.target - _away() * 1.5
	at.y = _level() + 0.5
	return at


## Two halves with a will of their own, each on its own end of the line.
func _halves(delta: float) -> void:
	var apart := (_on() or stage == FishTrick.Stage.BAD or stage == FishTrick.Stage.GOOD and age < 0.42) and v._size.z > 0.0
	v.visible = not apart
	if _fork == null:
		_fork = _part("fork", ImmediateMesh.new(), angler._line_node.material_override if angler != null else null)
	_fork.visible = apart
	for s: float in [-1.0, 1.0]:
		var one := _double("half%d" % s, TrickLooks.half(s))
		one.visible = apart
		if not apart:
			continue
		var wide := BayTricks.Halves.width(stage, age)
		# They leap in turns: one is up while the other is down.
		var t := age * 1.15 + (0.0 if s < 0.0 else 0.5)
		var high := BayTricks.hops(t, 1.0, 1.25) * smoothstep(0.0, 0.5, age)
		var at := v.target + _right() * s * (wide + 0.12) + Vector3(0, high - 0.12, 0)
		var climbs := cos(TAU * 0.5 * fposmod(t, 1.0))
		var way := _right() * s * 1.1 - _away() * 0.5 + Vector3.UP * climbs * 1.3
		if stage == FishTrick.Stage.GOOD:
			at.y = v.target.y + 0.25 * s * (1.0 - age / 0.42)
			way = -_right() * s + Vector3.UP * 0.35
		one.global_transform = Transform3D(Basis.looking_at(way.normalized()).scaled(v._size) * Basis(Vector3.BACK, 0.3 * s * sin(age * 9.0)), at)
		one.set_instance_shader_parameter("swim_phase", age * 26.0 + s)
		var wet := at.y < _level()
		if _wet.get(s, wet) != wet and stage == FishTrick.Stage.ON:
			_sound("plop", at, -7.0, 1.1 + 0.15 * s)
			_ring(at, 0.35, -14.0)
			for i in 4:
				bits.add(at, Vector3(cos(i * 1.6), 2.0, sin(i * 1.6)) * 0.9, 0.10, 0.6, Color("e4fbf6"), 8.0)
		_wet[s] = wet
	if stage == FishTrick.Stage.GOOD and age >= 0.42 and _out < 0.0:
		_out = 0.0
		_sound("trick_pop", v.position, 2.0, 0.8)
		for i in 12:
			var a := i * TAU / 12.0
			bits.add(v.position, (_right() * cos(a) + Vector3.UP * sin(a)) * 2.6, 0.13, 0.45, Color("ffe2a8"))
	if stage == FishTrick.Stage.GOOD and not apart:
		var since := age - 0.42
		_look_to(_at_you(), 12.0, delta)
		_turn(v._facing, Basis(Vector3.BACK, 0.5 * sin(since * 20.0) * exp(-since * 3.0)), Vector3(1.0 - 0.35 * exp(-since * 7.0) * cos(since * 26.0), 1.0, 1.0))
	v.set_instance_shader_parameter("split", 0.0)
	var mesh := _fork.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if apart:
		_fork.global_transform = Transform3D.IDENTITY
		mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		for s: float in [-1.0, 1.0]:
			var one: MeshInstance3D = _parts["half%d" % s]
			mesh.surface_add_vertex(_fork_at())
			mesh.surface_add_vertex(one.global_position - one.global_basis.z * 0.46)
		mesh.surface_end()


func _umbrella(delta: float) -> void:
	var open := _shown
	match stage:
		FishTrick.Stage.ON:
			# Open, it stands in the water and pushes a wall of it along.
			_look_to(-_away() + Vector3.UP * (0.55 * _shown), 9.0, delta)
			_turn(v._facing, Basis(Vector3.BACK, 0.5 * age), Vector3.ONE * (1.0 + 0.85 * _shown))
			if _was < 0.5 and amount >= 0.5:
				_sound("umbrella", v.position, -2.0, 1.0)
				_ring(v.position, 1.0, -26.0)
				_spray(6, 1.8)
			elif _was > 0.5 and amount <= 0.5:
				_sound("trick_pop", v.position, -10.0, 0.7)
			if amount > 0.5 and _again(0.09, delta):
				_ring(v.position - _away() * 0.6, 0.9, 12.0)
				bits.add(v.position - _away() * 0.7 + _right() * randf_range(-0.8, 0.8), -_away() * 0.8 + Vector3.UP * 1.2, 0.17, 0.5, Color("eefcf8"), 6.0)
			_was = amount
		FishTrick.Stage.GOOD:
			# The wind got under it.
			open = amount
			var t := age / BayTricks.Umbrella.BLOWN
			_look_to(Vector3.UP * lerpf(-1.0, 1.0, smoothstep(0.0, 0.25, t)) - _away() * 0.5, 9.0, delta)
			_turn(v._facing, Basis(Vector3.BACK, age * 3.0) * Basis(Vector3.RIGHT, 0.3 * sin(age * 6.0)), Vector3.ONE * 1.85)
		FishTrick.Stage.OFF:
			open = 0.0
			_was = 0.0
		_:
			pass
	v.set_instance_shader_parameter("split", open)
	v.set_instance_shader_parameter("lamp", lerpf(1.0, 0.30, clampf(open, 0.0, 1.0)))         # so big and so near it would blind you


func _three(delta: float) -> void:
	var on := _on()
	var float_ := _part("float", angler._float.mesh if angler != null else TrickLooks.puff())
	float_.visible = on and spot != Vector3.ZERO
	if float_.visible:
		var lean := (Vector3(spot.x, 0, spot.z) - Vector3(v.target.x, 0, v.target.z) + _away() * 1.3).limit_length(1.0)
		float_.global_transform = Transform3D(Basis(lean.normalized().cross(Vector3.UP).normalized() if lean.length() > 0.2 else Vector3.RIGHT, -0.7 * lean.length()).scaled(Vector3.ONE * 1.5), _float_at())
		if absf(sin(age * 9.0)) > 0.98 and _again(0.15, delta):
			_ring(float_.global_position, 0.3, -12.0)
	for who in [-1, 0, 1]:
		var real: bool = who == BayTricks.Three.real_of(amount)
		var here: bool = on and BayTricks.Three.there(amount, who)
		var at := _slot(who)
		var next := fposmod((age + 0.10 * who) / BayTricks.Three.LEAP_EACH, 1.0)
		var way := -_away() * 0.8 + Vector3.UP * (1.0 - 2.0 * next) * 1.4
		if on:
			var wet := at.y < _level()
			if here and _wet.get(who, wet) != wet:
				_sound("plop", at, -7.0, 1.2 + 0.1 * who)
				_ring(at, 0.4, -16.0)
			_wet[who] = wet
		if real:
			if on:
				v._facing = way.normalized()
				_face = v._facing
				_turn(way, Basis(Vector3.BACK, age * 2.0))
			continue
		var one := _double("fake%d" % who, v.mesh)
		one.visible = here
		if here:
			one.global_transform = Transform3D(Basis.looking_at(way.normalized()) * Basis(Vector3.BACK, age * 2.0) * Basis.from_scale(v._size), at)
			one.set_instance_shader_parameter("swim_phase", v._phase)
	if stage == FishTrick.Stage.GOOD:
		# Found out. It stays up there a moment to think of something.
		_look_to(_at_you(), 16.0, delta)
		_turn(v._facing, Basis(Vector3.BACK, 0.16 * sin(age * 24.0)))
	v.set_instance_shader_parameter("split", 0.55 * smoothstep(0.0, 0.4, age) if stage == FishTrick.Stage.TELL else 0.0)


func _rolling(delta: float) -> void:
	var curled := _on() or stage == FishTrick.Stage.GOOD or stage == FishTrick.Stage.TELL and age > 0.35
	var wheel := _part("wheel", TrickLooks.wheel())
	wheel.visible = curled
	v.visible = not curled
	v.set_instance_shader_parameter("split", 0.0)
	if not curled:
		return
	var size := v._size.z
	var before := wheel.global_position
	var at := v.target
	if stage == FishTrick.Stage.GOOD:
		at = BayTricks.Roll.wheel(_from, spot, _level(), age) if not _exact else v.target
	at.y += size * 0.30
	var moved := at - before
	var way := Vector3(moved.x, 0, moved.z)
	if way.length() > 0.004 and way.length() < 4.0:
		_face = _face.slerp(way.normalized(), 1.0 - exp(-12.0 * delta)).normalized()
	_face.y = 0.0
	if _face.length_squared() < 0.01:
		_face = _away()
	_face = _face.normalized()
	_roll += minf(way.length(), 1.0) / (size * 0.33) + delta * (3.0 if stage == FishTrick.Stage.TELL else 0.0)
	var spin := BayTricks.Roll.UP + BayTricks.Roll.HOPS
	var tip := 0.0
	var turn := 0.0
	if stage == FishTrick.Stage.GOOD and age > spin:
		# Round and round like a coin on a table, lower and faster.
		var s := clampf((age - spin) / BayTricks.Roll.SPIN, 0.0, 1.0)
		tip = lerpf(0.25, 1.32, s * s)
		turn = pow(s, 1.6) * TAU * 4.5
		at.y -= size * 0.24 * s
		if _again(lerpf(0.16, 0.05, s), delta):
			_sound("tick", at, -4.0, 0.7 + s)
			_ring(at, 0.5, -10.0)
	elif _on() and _again(0.36, delta):
		_sound("trick_roll", at, -3.0, 0.8 + 0.1 * minf(amount, 6.0))
		bits.add(at - Vector3.UP * size * 0.3 - _face * 0.3, Vector3.UP * 0.5 - _face * 0.7, 0.26, 0.9, Color("d9c9a0"), -0.2)
	if stage == FishTrick.Stage.GOOD:
		var wet := at.y - size * 0.3 < _level() + 0.05
		if wet and not _wet.get(0, true):
			_sound("skip", at, -2.0, 1.0)
			_ring(at, 0.6, -24.0)
			_spray(7, 2.2, at)
		elif not wet and _wet.get(0, true) and age < BayTricks.Roll.UP + 0.3:
			_sound("splash", at, 0.0, 1.1)
			_spray(12, 3.4, at)
		_wet[0] = wet
	v._facing = _face
	wheel.global_transform = Transform3D(Basis(Vector3.UP, turn) * Basis.looking_at(_face) * Basis(Vector3.BACK, tip) * Basis(Vector3.RIGHT, -_roll) * Basis.from_scale(v._size), at)
	v.position = at


## A paper lantern in a great hurry, and then one on a stick.
func _lantern(delta: float) -> void:
	var lit := 0.0
	match stage:
		FishTrick.Stage.TELL:
			lit = 0.5 + 0.5 * sin(age * 26.0)
			_look_to(-_away(), 10.0, delta)
			_turn(v._facing, Basis.IDENTITY, Vector3.ONE * (1.0 + 0.35 * smoothstep(0.0, 0.4, age)))
		FishTrick.Stage.ON:
			lit = 1.0
			_look_to(-_away() + Vector3.UP * 0.2, 10.0, delta)
			_turn(v._facing, Basis(Vector3.BACK, 0.28 * sin(age * 19.0)), Vector3(1.3, 1.3 + 0.12 * sin(age * 38.0), 1.3))
			if _again(0.06, delta):
				_ring(v.position, 0.7, 18.0)
				for s: float in [-1.0, 1.0]:
					bits.add(Vector3(v.position.x, _level(), v.position.z), _right() * s * 1.7 + Vector3.UP * 1.6 + _away() * 0.8, 0.15, 0.5, Color("fff3d8"), 7.0)
		FishTrick.Stage.GOOD:
			lit = 1.0
			# It swings, and has a look at you, and sees that you're quite big.
			var t := maxf(0.0, age - 0.35)
			_look_to(_at_you() * Vector3(1, 0, 1) if t > 0.0 else Vector3.UP - _away(), 9.0, delta)
			_turn(v._facing * Vector3(1, 0, 1) + Vector3(0.001, 0, 0) if t > 0.0 else v._facing, Basis(Vector3.BACK, 0.45 * sin(t * 7.0) * exp(-t * 1.1)) * Basis(Vector3.RIGHT, 0.25 * sin(t * 5.3) * exp(-t * 1.1)), Vector3.ONE * lerpf(1.3, 0.82, smoothstep(0.0, 0.35, age)))
		FishTrick.Stage.BAD:
			lit = 0.6
			if _again(0.07, delta):
				_ring(v.position, 0.6, 14.0)
	v.set_instance_shader_parameter("split", lit * 0.9)
	v.set_instance_shader_parameter("lamp", lerpf(1.0, 0.45, smoothstep(0.0, 0.3, age)) if stage == FishTrick.Stage.GOOD else 1.0)
	if v._light != null:
		v._light.light_energy = 0.25 + 2.2 * lit


## It stands up in the water and has a good look at how you do it.
func _copying(delta: float) -> void:
	_send_beads(delta)
	if stage != FishTrick.Stage.ON and stage != FishTrick.Stage.GOOD:
		return
	var lean := Basis.IDENTITY
	var up := 1.5
	if stage == FishTrick.Stage.ON:
		_hop = 0.0 if amount > 0.5 and _was < 0.5 else _hop
		if amount > 0.5 and _was != amount:
			_sound("reel" if amount < 1.5 else "echo_hum", v.position, -3.0, 0.62 if amount < 1.5 else 1.5)
			bits.add(v.position + Vector3.UP * 0.6, Vector3.UP * 1.2, 0.5, 0.5, Color("9fe0ff"))
		elif amount > 0.5 and amount < 1.5 and _again(0.15, delta):
			_sound("reel", v.position, -6.0, 0.62)
		_was = amount
		if amount > 2.5:
			lean = Basis(Vector3.BACK, 0.45 * (1.0 if amount > 3.5 else -1.0))
		elif amount > 0.5 and amount < 1.5:
			lean = Basis(Vector3.BACK, 0.16 * sin(age * 21.0))      # winding a reel it hasn't got
			up = 0.9
		else:
			lean = Basis(Vector3.BACK, 0.05 * sin(age * 1.7))
	else:
		# Its head goes to one side. Then the rest.
		var t := age / BayTricks.Copy.FALLS
		lean = Basis(Vector3.BACK, 0.45 * smoothstep(0.1, 0.4, t) + 1.35 * pow(smoothstep(0.55, 1.0, t), 2.0))
	_look_to(_at_you() * Vector3(1, 0, 1) + Vector3.UP * up * _far(), 8.0, delta)
	var flat := _at_you() * Vector3(1, 0, 1)
	v.basis = Basis.looking_at(flat.normalized()) * lean * Basis(Vector3.RIGHT, atan(up)) * Basis.from_scale(v._size)
	v.position.y += v._size.z * 0.44 * smoothstep(0.0, 0.5, age if _on() else 1.0)
	v.set_instance_shader_parameter("split", 0.35 + 0.5 * exp(-_hop * 3.0) if stage == FishTrick.Stage.ON else 0.35 * (1.0 - smoothstep(0.0, 0.5, age)))


## What you do goes down the line as small lights, and they take two seconds. When one gets there,
## it does the same.
func _send_beads(delta: float) -> void:
	if angler == null:
		return
	var tip := angler.rod_tip()
	if _on() and spot.y - v.target.y > 1.2 and _again(0.16, delta):
		_beads.append(0.0)
	for i in _beads.size():
		_beads[i] += delta / BayTricks.Copy.LATE
	while not _beads.is_empty() and _beads[0] >= 1.0:
		_beads.pop_front()
	for i in 14:
		var one := _part("bead%d" % i, TrickLooks.puff(), TrickLooks.light_paint())
		one.visible = i < _beads.size()
		if one.visible:
			var end := line_end(angler.hook)
			var sag := minf(1.8, tip.distance_to(end) * 0.065) * (1.0 - smoothstep(0.12, 0.52, angler.tension))
			var at := tip.lerp(end, _beads[i]) - Vector3.UP * sag * sin(PI * float(_beads[i]))
			one.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * (0.10 + 0.10 * float(_beads[i]))), at)


# ------------------------------------------------------------------ friends on the same line

## Each has the tail of the one before it in its mouth, and trails behind like a string of beads.
func _lead_friends(delta: float) -> void:
	var before := v
	for i in _friends.size():
		var one: FishView = _friends[i]
		if not is_instance_valid(one):
			continue
		_joined[i] += delta
		var tail := before.position - before._facing.normalized() * before._size.z * 0.46
		var to := tail - one.target
		# Behind it, wherever it came from.
		var dir := (to.limit_length(1.0) + before._facing * 1.15).normalized()
		var there := tail - dir * one._size.z * 0.44
		one.target = there if _joined[i] > 1.0 and one.target.distance_to(there) < 0.6 else one.target.move_toward(there, delta * lerpf(4.0, 22.0, clampf(_joined[i], 0.0, 1.0)))
		one._facing = one._facing.slerp(dir, 1.0 - exp(-12.0 * delta)).normalized()
		before = one
	if _friends.is_empty():
		return
	for i in _friends.size() + 1:
		var one: FishView = v if i == 0 else _friends[i - 1]
		if not is_instance_valid(one):
			continue
		var wet := one.position.y < _level() - 0.05
		if _wet.get(i, wet) != wet:
			_sound("plop", one.position, -9.0, 1.2 + 0.12 * i)
			_ring(one.position, 0.3, -13.0)
			for n in 3:
				bits.add(Vector3(one.position.x, _level(), one.position.z), Vector3(cos(n * 2.1 + i), 1.9, sin(n * 2.1 + i)) * 0.8, 0.09, 0.55, Color("e4fbf6"), 8.0)
		_wet[i] = wet


# ------------------------------------------------------------------ for the hook glass

## How big the glass should think it is, so it stands back far enough.
func glass_wide() -> float:
	match kind:
		"sprat": return 0.5 + 0.2 * _friends.size() if not _friends.is_empty() else 0.0
		"butterbelly": return v._size.z * (1.0 + 2.2 * _shown)
		"noodle_eel": return v._size.z * 1.3
		"twain": return 2.4 if _on() else 0.0
		"prismit": return 3.2 if _on() else 0.0
		"nightbloom": return v._size.z * 1.9
		"blind_loach": return 1.3 if stage != FishTrick.Stage.OFF else 0.0
	return 0.0


## And where its middle is, from the one with the hook in its mouth.
func glass_aside() -> Vector3:
	return -v._facing * v._size.z * 0.27 * _friends.size() if not _friends.is_empty() else Vector3.ZERO


## Is there something of it over the water?
func sticks_out() -> bool:
	return v.position.y + (glass_round() - 0.45) * 0.5 > _level()


## How far from its middle one has to stay to be outside of it.
func glass_round() -> float:
	return v._size.z * maxf(0.55, lerpf(0.19, BALL, _full) if _full > 0.0 else 0.0) + 0.45


## And how much further, to see more of it than one patch of skin.
func glass_off() -> float:
	return v._size.z * 0.55 * _full


## Up in the air with it, for the ones that leap about over the water.
func glass_air() -> bool:
	return kind in ["twain", "prismit"] and _on() or kind == "butterbelly" and _full > 0.4 or kind == "echo" and (_on() or stage == FishTrick.Stage.GOOD) or stage == FishTrick.Stage.GOOD and kind in ["twain", "prismit", "beadle", "nightbloom", "lampion"] and age > 0.3


## An arrow at the side of the glass: which way to look, -1 left, 1 right.
func glass_way() -> float:
	if kind == "noodle_eel" and _on() and spot != Vector3.ZERO:
		return signf((spot - v.target).dot(_right()))
	return 0.0


## 1 when its lamp is out and there's nothing to see down there.
func glass_dark() -> float:
	return 1.0 if kind == "lantern_gob" and stage != FishTrick.Stage.OFF and stage != FishTrick.Stage.BAD and amount > 0.5 else 0.0
