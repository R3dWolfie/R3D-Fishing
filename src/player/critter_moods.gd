class_name CritterMoods
extends RefCounted
## What comes over a body for a moment: eyes shut with joy and the mouth wide open, a laugh, paws
## up in a fall, and a head that shakes the water off. Critter calls `play` at the very end of its
## own frame, so all of it lies on top of what the body does anyway and leaves nothing behind.
## Works for everybody with a Critter: players, neighbours, guests.

const PALE := Color("fff0d8")
const SHAKES := 0.78                # seconds a wet head shakes
const EASE := 9.0

var fall := 0.0                     # how much of a fall this is, set each frame by whoever watches it
var oops := false                   # it wasn't on purpose
var _glad := 0.0                    # seconds left
var _laugh := 0.0
var _next_laugh := 0.0
var _wait := 0.0
var _shake := 0.0
var _joy := 0.0
var _up := 0.0                      # the paws, eased
var _t := 0.0
var _does := 0                      # what the wheel has us do, set each frame like the fall, see Gestures.EMOTES
var _asks := false
var _since := 0.0
var _much := 0.0                    # how much of it, eased
var _bare_sway := Transform3D.IDENTITY
var _swayed := false
var _face: Node3D                   # the eyes and the mouth, made the first time they're wanted
var _smile: Node3D
var _on := {}                       # what we laid on which part last frame


static func of(c: Critter) -> CritterMoods:
	if c.moods == null:
		c.moods = CritterMoods.new()
	return c.moods


## Glad for so long. Asked again each frame it just goes on.
func be_glad(seconds: float) -> void:
	_glad = maxf(_glad, seconds)


func laugh(seconds: float, wait := 0.0) -> void:
	if _laugh <= 0.0 and _wait <= 0.0:
		_next_laugh = seconds
		_wait = maxf(wait, 0.001)


func shake_off() -> void:
	_shake = SHAKES


## This frame we're `t` seconds into one of Gestures.EMOTES.
func perform(kind: int, t: float) -> void:
	if kind != Gestures.NONE and kind in Gestures.EMOTES:
		if kind != _does:
			_much = 0.0
		_does = kind
		_since = t
		_asks = true
		if kind != Gestures.SIT:
			be_glad(0.12)
		if kind == Gestures.LAUGH and t < float(Gestures.TIMES[kind]) - 0.6:
			_laugh = maxf(_laugh, 0.3)


## Before the body works out how it stands: our hop and our twirl come off again.
func before(c: Critter) -> void:
	if _swayed:
		_swayed = false
		c.sway.transform = _bare_sway


func laughs() -> bool:
	return _laugh > 0.0 or _wait > 0.0


## 0 is the everyday face, 1 is beaming.
func joy() -> float:
	return _joy


func paws_up() -> float:
	return _up


## What of the head's turn is ours: a shake of the head is not where somebody wants to look.
func on_head(c: Critter) -> Vector3:
	var mine := Vector3.ZERO
	if _on.has(c.head):
		for axis in 3:
			if is_equal_approx(c.head.rotation[axis], _on[c.head].left[axis]):
				mine[axis] = _on[c.head].added[axis]
	return mine


## Other clothes, another animal: the face is made anew when it's needed.
func forget() -> void:
	if is_instance_valid(_face):
		_face.queue_free()
	_face = null
	_smile = null


func play(c: Critter, delta: float) -> void:
	_t += delta
	_glad = maxf(0.0, _glad - delta)
	_shake = maxf(0.0, _shake - delta)
	_laugh = maxf(0.0, _laugh - delta)
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_laugh = _next_laugh
	var awake := not c.asleep and not c.dozing
	_joy = move_toward(_joy, 1.0 if awake and (_glad > 0.0 or _laugh > 0.0) else 0.0, delta * EASE)
	_up = lerpf(_up, fall, 1.0 - exp(-(14.0 if fall > _up else 7.0) * delta))
	if _up < 0.004:
		_up = 0.0
	_much = move_toward(_much, 1.0 if _asks and awake else 0.0, delta * 5.0)
	_asks = false
	if _much <= 0.0:
		_does = 0
	if _joy <= 0.0 and _up <= 0.0 and _shake <= 0.0 and _does == 0 and _on.is_empty() and (_face == null or not _face.visible):
		return
	_beam(c)
	_bodily(c)


# ------------------------------------------------------------------ the face

## The everyday eyes close, and where they were two arcs open.
func _beam(c: Critter) -> void:
	if c.seen != Critter.Seen.WHOLE:
		return
	var yell := oops and _up > 0.25 and _joy < 0.3
	if _joy <= 0.0:
		if _face != null and _face.visible:
			_face.hide()
			c._eyes.show()
	else:
		if _face == null:
			_make(c)
		var shut := clampf(_joy * 2.0, 0.0, 1.0)
		var arcs := clampf(_joy * 2.0 - 1.0, 0.0, 1.0)
		c._eyes.scale.y = maxf(0.08, c._eyes.scale.y * (1.0 - shut))
		c._eyes.position.y = c._eye_line * (1.0 - c._eyes.scale.y)
		c._eyes.visible = arcs <= 0.0
		_face.show()
		var eyes: Node3D = _face.get_child(0)
		eyes.visible = arcs > 0.0
		eyes.scale.y = lerpf(0.25, 1.0, arcs)
		eyes.position.y = c._eye_line * (1.0 - eyes.scale.y)
		var open := _joy * (0.86 + 0.14 * absf(sin(_t * 13.0)) if _laugh > 0.0 else 0.80 + 0.05 * sin(_t * 5.0))
		_smile.scale = Vector3(0.75 + 0.25 * _joy, maxf(open, 0.02), 1.0)
		_smile.visible = _joy > 0.15
		c._mouth.visible = false
	if yell:
		c._eyes.scale.y *= 1.0 + 0.10 * _up
		c._mouth.visible = not c.dive_bits & DiveGear.SNORKEL
		c._mouth.scale = Vector3(0.95, 1.05, 1.0) * _up + Vector3(0, 0, 1.0 - _up)


func _make(c: Critter) -> void:
	_face = Node3D.new()
	c.head.add_child(_face)
	var wide := 0.5 if c.look.animal == "rhino" else 0.42
	var eyes := Soft.new()
	for s: float in [-1.0, 1.0]:
		var t := c.fig.on_head(wide * s, -0.04, 0.004)
		eyes.arc(t * Transform3D(Basis.IDENTITY, Vector3(0, -0.026, -0.010)), Vector2(0.064, 0.062), 0.10, PI - 0.10, 0.0155, _ink(c, t.origin), 9)
	_put(eyes, _face)
	# A wide open mouth over whichever one they have, flat on top.
	_smile = Node3D.new()
	# Two round cheeks stand further out than one muzzle.
	_smile.position = c._mouth.position + Vector3(0, 0.035, -0.016 if c.look.animal in ["cat", "rabbit", "lion", "cheetah"] else -0.002)
	_face.add_child(_smile)
	if not c.dive_bits & DiveGear.SNORKEL:
		var mouth := Soft.new()
		mouth.ball(Vector3(0, -0.030, 0.001), Vector3(0.061, 0.052, 0.020), Color("7a2f3f"), Basis.IDENTITY, 8)
		mouth.ball(Vector3(0, -0.055, -0.008), Vector3(0.038, 0.024, 0.014), Color("ff9aa8"), Basis.IDENTITY, 6)
		mouth.arc(Transform3D(Basis.IDENTITY, Vector3(0, 0.021, -0.012)), Vector2(0.066, 0.020), PI * 1.02, PI * 1.98, 0.0095, Critter.DARK, 7)
		_put(mouth, _smile)


static func _put(k: Soft, to: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit()
	mi.material_override = Critter.felt()
	to.add_child(mi)


## Dark lines on light fur, light ones on dark fur, whatever is painted round the eyes. Glasses
## are part of the same mesh and don't count.
static func _ink(c: Critter, at: Vector3) -> Color:
	var worn: Array = c.look.wear.get("face", [])
	var glasses := Wardrobe.color(int(worn[1])) if worn.size() == 2 else Color.TRANSPARENT
	for part in c.head.get_children():
		if part is MeshInstance3D and part.mesh is ArrayMesh and not part.is_queued_for_deletion():
			var made: Array = (part.mesh as ArrayMesh).surface_get_arrays(0)
			var points: PackedVector3Array = made[Mesh.ARRAY_VERTEX]
			var tones: Variant = made[Mesh.ARRAY_COLOR]
			if not tones is PackedColorArray or (tones as PackedColorArray).size() != points.size():
				break
			var light := 0.0
			var many := 0
			for i in points.size():
				var tone: Color = (tones as PackedColorArray)[i]
				if points[i].distance_squared_to(at) < 0.0081 and not _same(tone, glasses) and not _same(tone, glasses.darkened(0.18)):
					light += tone.get_luminance()
					many += 1
			if many > 0:
				return PALE if light / many < 0.23 else Critter.DARK
	return PALE if Wardrobe.color(int(c.look.fur)).get_luminance() < 0.23 else Critter.DARK


static func _same(a: Color, b: Color) -> bool:
	return b.a > 0.0 and absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.03


# ------------------------------------------------------------------ the body

func _bodily(c: Critter) -> void:
	var was := _on
	_on = {}
	var kick := _t * 20.0
	if _up > 0.0:
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			_raise(was, c, i, Vector3(-0.12, 0.0, s * (2.28 + 0.20 * sin(kick + i * 1.3))), _up)
			_grow(was, c._arms[i], Vector3(1.40, 1.85, 1.40), _up)
			_toward(was, c._legs[i], Vector3(0.70 * sin(kick * 0.9 + PI * i), 0.0, s * 0.20), _up)
	var head := Vector3.ZERO
	if _up > 0.0:
		head.x += 0.16 * _up
	if _laugh > 0.0:
		var on := smoothstep(0.0, 0.2, _laugh) * _joy
		head.x += (0.20 + 0.06 * sin(_t * 25.0)) * on
		head.z += 0.07 * sin(_t * 5.3) * on
		var ha := absf(sin(_t * 12.5)) * on
		c._body.scale *= Vector3(1.0 + 0.035 * ha, 1.0 - 0.055 * ha, 1.0 + 0.035 * ha)
	if _shake > 0.0:
		var gone := 1.0 - _shake / SHAKES
		var on := smoothstep(0.0, 0.12, gone) * (1.0 - smoothstep(0.55, 1.0, gone))
		head.y += 0.62 * sin(_t * 31.0) * on
		head.z += 0.13 * sin(_t * 31.0 + 0.8) * on
		for i in 2:
			_add(was, c._ears[i], Vector3(0, 0, 0.45 * sin(_t * 31.0 - 0.9) * on))
	if _does != 0:
		head += _perform(was, c)
	if head != Vector3.ZERO:
		_add(was, c.head, head)
	# What we no longer hold goes back to where it was.
	for node: Node3D in was:
		if not _on.has(node) and is_instance_valid(node):
			_add(was, node, Vector3.ZERO)
			_on.erase(node)
			if was[node].has("scale"):
				node.scale = was[node].plain


## Cheering, dancing, a heart, a paw on the belly from laughing. Gives back how the head goes along.
## Everybody dances to the same clock, so friends and islanders are in step.
func _perform(was: Dictionary, c: Critter) -> Vector3:
	var on := smoothstep(0.0, 1.0, _much)
	var t := _since
	var head := Vector3.ZERO
	var up := 0.0
	var turn := 0.0
	var tip := 0.0
	var aside := 0.0
	var free := 0.0 if c.sitting or c.riding or c.swimming else 1.0        # in a chair only the upper half joins in
	match _does:
		Gestures.HOORAY:
			var leap := maxf(0.0, sin(t * 7.6)) * (1.0 - smoothstep(1.9, 2.3, t))
			up = 0.24 * leap
			for i in 2:
				var s := -1.0 if i == 0 else 1.0
				_raise(was, c, i, Vector3(-0.12, 0.0, s * (2.22 + 0.16 * sin(t * 15.2 + i))), on)
				_grow(was, c._arms[i], Vector3(1.40, 1.85, 1.40), on)
				_add(was, c._legs[i], Vector3(0.0, 0.0, s * 0.34 * leap * on * free))
			head.x = 0.16
		Gestures.DANCE:
			var beat := Clock.now * TAU * 0.95
			var swing := sin(beat)
			aside = 0.055 * swing
			tip = -0.11 * swing
			up = 0.065 * absf(cos(beat))
			# Every eighth step once round.
			var part := fposmod(Clock.now * 0.95, 8.0)
			turn = TAU * smoothstep(7.0, 7.9, part) + 0.22 * sin(beat * 0.5) * (1.0 - smoothstep(6.6, 7.0, part))
			for i in 2:
				var s := -1.0 if i == 0 else 1.0
				var lift := 0.5 + 0.5 * swing * s
				_raise(was, c, i, Vector3(0.35 * (1.0 - lift), 0.0, s * lerpf(0.55, 2.05, lift)), on)
				_grow(was, c._arms[i], Vector3(1.30, 1.6, 1.30), on)
				_add(was, c._legs[i], Vector3(0.10, 0.0, s * 0.30 * maxf(0.0, -swing * s)) * on * free)
			head.z = 0.16 * swing
			head.x = 0.05 * cos(beat * 2.0)
		Gestures.HEART:
			# To the mouth, and off it goes.
			var there := smoothstep(0.05, 0.32, t) * (1.0 - smoothstep(0.48, 0.66, t))
			var gone := smoothstep(0.48, 0.68, t) * (1.0 - smoothstep(1.7, 2.3, t))
			var arm := c._arms[0]
			var paw := Vector3(1.95, 0.0, 0.62) * there + Vector3(1.60, 0.0, -0.18) * gone
			_raise(was, c, 0, paw / maxf(there + gone, 0.001), minf(there + gone, 1.0) * on)
			_grow(was, arm, Vector3(1.35, 1.6, 1.35), maxf(there, gone) * on)
			head.x = -0.10 * there + 0.08 * gone
			head.z = 0.16 * gone
			tip = 0.05 * gone
		Gestures.LAUGH:
			var hold := smoothstep(0.1, 0.4, t) * (1.0 - smoothstep(2.3, 2.7, t))
			for i in 2:
				var s := -1.0 if i == 0 else 1.0
				_raise(was, c, i, Vector3(0.80, 0.0, -s * 0.62), hold * on)
				_grow(was, c._arms[i], Vector3(1.2, 1.35, 1.2), hold * on)
			tip = 0.05 * sin(t * 6.0) * hold
			up = 0.02 * absf(sin(t * 12.5)) * hold
	_bare_sway = c.sway.transform
	_swayed = true
	c.sway.transform = Transform3D(Basis(Vector3.UP, turn * on * free) * Basis(Vector3.BACK, tip * on), Vector3(aside, up * free, 0.0) * on) * _bare_sway
	return head * on


## Somebody else may set a part each frame, or only now and then. What's still as we left it has
## ours on it, and that comes off first.
func _bare(was: Dictionary, node: Node3D) -> Vector3:
	var turn := node.rotation
	if was.has(node):
		for axis in 3:
			if is_equal_approx(turn[axis], was[node].left[axis]):
				turn[axis] -= was[node].added[axis]
	return turn


func _add(was: Dictionary, node: Node3D, more: Vector3) -> void:
	var bare := _bare(was, node)
	node.rotation = bare + more
	var kept: Dictionary = _on.get_or_add(node, {})
	kept.left = node.rotation
	kept.added = node.rotation - bare


func _toward(was: Dictionary, node: Node3D, want: Vector3, much: float) -> void:
	_add(was, node, (want - _bare(was, node)) * much)


## An arm goes there from hanging. The right one is made to hold something, so it's turned to hang first.
func _raise(was: Dictionary, c: Critter, i: int, want: Vector3, much: float) -> void:
	var to := Basis.from_euler(want) * (c._limp_all if i == 1 else Basis.IDENTITY)
	var bare := _bare(was, c._arms[i])
	var now := Quaternion.from_euler(bare).slerp(to.get_rotation_quaternion(), clampf(much, 0.0, 1.0))
	_add(was, c._arms[i], now.get_euler() - bare)


func _grow(was: Dictionary, node: Node3D, by: Vector3, much: float) -> void:
	var plain := node.scale
	if was.has(node) and was[node].has("scale") and node.scale.is_equal_approx(was[node].scale):
		plain = was[node].plain
	node.scale = plain * Vector3.ONE.lerp(by, much)
	var kept: Dictionary = _on.get_or_add(node, {})
	kept.scale = node.scale
	kept.plain = plain
