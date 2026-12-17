class_name Critter
extends Node3D
## Whoever you decided to be. Feet at the origin, facing -Z, a little over a metre
## tall without ears. What there is to choose from is in wardrobe.gd, the clothes
## themselves are in clothes.gd.

const DARK := Color("2a2233")
const COLORS := Wardrobe.COLORS

var look := Wardrobe.plain()       # set before adding it, or call dress() later
var fur: Color:
	set(c):
		look.fur = maxi(0, COLORS.find(c))
var head := Node3D.new()
var hand := Node3D.new()
var pace := 0.0          # how fast the legs go
var swimming := false
var riding := false
var asleep := false
var sitting := false
var _body := Node3D.new()
var _legs: Array[Node3D] = []
var _tail := Node3D.new()
var _skirt := Node3D.new()      # stands out when you stand, folds in when you swim or lie down
var _made: Array[MeshInstance3D] = []
var _t := 0.0


func _ready() -> void:
	add_child(_body)
	hand.position = Vector3(0.38, 0.64, -0.36)
	_body.add_child(hand)
	head.position = Vector3(0, 1.0, 0)
	_body.add_child(head)
	_tail.position = Vector3(0, 0.42, 0.2)
	_body.add_child(_tail)
	_body.add_child(_skirt)
	for x: float in [-0.145, 0.145]:
		var leg := Node3D.new()
		leg.position = Vector3(x, 0.34, 0)
		_body.add_child(leg)
		_legs.append(leg)
	_build()


## Changes who this is and what they wear, at any time.
func dress(with: Dictionary) -> void:
	var tidy := Wardrobe.tidy(with)
	if tidy == look and not _made.is_empty():
		return
	look = tidy
	if is_inside_tree():
		_build()


func _build() -> void:
	for mi in _made:
		mi.queue_free()
	_made.clear()
	var torso := MeshKit.new()
	var face := MeshKit.new()
	var tail := MeshKit.new()
	var skirt := MeshKit.new()
	var legs: Array[MeshKit] = [MeshKit.new(), MeshKit.new()]
	var animal: String = look.animal
	var fur := Wardrobe.color(look.fur)
	var mark := Wardrobe.color(look.mark)
	_bare(torso, legs, animal, fur, mark, look.wear.has("top"), look.wear.has("bottom"))
	_face(face, animal, fur, mark, Wardrobe.color(look.eyes))
	if not look.wear.has("back") or animal != "dragon":
		_behind(tail, torso, animal, fur, mark)
	else:
		_behind(tail, null, animal, fur, mark)
	var wear: Dictionary = look.wear.duplicate()
	if animal == "human":
		# People don't have fur to fall back on.
		if not wear.has("top"):
			wear["top"] = ["tshirt", 7]
		if not wear.has("bottom"):
			wear["bottom"] = ["shorts", 13]
	Clothes.put_on(wear, animal, torso, face, legs, skirt)
	for pair: Array in [[torso, _body], [face, head], [tail, _tail], [skirt, _skirt], [legs[0], _legs[0]], [legs[1], _legs[1]]]:
		if pair[0].verts.is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = pair[0].commit()
		mi.material_override = Scenery.material()
		pair[1].add_child(mi)
		_made.append(mi)


# ------------------------------------------------------------------ the body

## Half width and half depth of the body at a height.
static func girth(y: float) -> Vector2:
	var t := clampf((y - 0.62) / 0.41, -1.0, 1.0)
	return Vector2(0.315, 0.275) * sqrt(1.0 - t * t)


## A tube around upright rings [middle, half width, half depth]. `paint` gets the ring and
## the side and gives a colour. Thin ones are seen from inside as well.
static func tube(k: MeshKit, rings: Array, sides: int, paint: Callable, thin := false) -> void:
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var inside: Vector3 = (a[0] + b[0]) * 0.5
		for s in sides:
			var u := TAU * s / sides
			var v := TAU * (s + 1) / sides
			var p := Vector3(a[0].x + sin(u) * a[1], a[0].y, a[0].z - cos(u) * a[2])
			var q := Vector3(a[0].x + sin(v) * a[1], a[0].y, a[0].z - cos(v) * a[2])
			var r := Vector3(b[0].x + sin(v) * b[1], b[0].y, b[0].z - cos(v) * b[2])
			var w := Vector3(b[0].x + sin(u) * b[1], b[0].y, b[0].z - cos(u) * b[2])
			var c: Color = paint.call(i, s)
			if thin:
				k.fin(p, q, r, c)
				k.fin(p, r, w, c)
			else:
				k.quad_out(p, q, r, w, c, inside)


## A piece that lies on the body: an oval, or a square one. `wide` is how far it goes
## around from the front, `floor_y` where cloth begins to hang straight down.
static func patch(k: MeshKit, mid: float, high: float, wide: float, out: float, c: Color, square := false, floor_y := 0.0, behind := false) -> void:
	var point := func(i: int, j: int) -> Vector3:
		var t := lerpf(-1.0, 1.0, i / 8.0)
		var a := wide * (1.0 if square else sqrt(maxf(0.0, 1.0 - t * t))) * lerpf(-1.0, 1.0, j / 6.0)
		var y := mid + high * t
		var g := girth(maxf(y, floor_y)) + Vector2.ONE * out
		return Vector3(sin(a) * g.x, y, -cos(a) * g.y * (-1.0 if behind else 1.0))
	for i in 8:
		for j in 6:
			k.quad_out(point.call(i, j), point.call(i, j + 1), point.call(i + 1, j + 1), point.call(i + 1, j), c, Vector3(0, mid, 0))


static func _bare(k: MeshKit, legs: Array[MeshKit], animal: String, fur: Color, mark: Color, top: bool, bottom: bool) -> void:
	var woolly := animal == "sheep"
	var skin := mark if woolly else fur
	k.blob(Vector3(0, 0.62, 0), Vector3(0.315, 0.41, 0.275), fur, 6, 10)
	if woolly:
		for i in (0 if top else 26):
			var a := i * 2.4
			var y := 0.36 + 0.54 * (i / 25.0)
			var g := girth(y)
			if bottom and y < 0.6:
				continue
			k.blob(Vector3(sin(a) * g.x, y, cos(a) * g.y), Vector3.ONE * (0.1 + 0.012 * (i % 3)), fur.darkened(0.035 * (i % 3)), 4, 6)
	elif animal == "dragon":
		# Plates down the belly.
		for i in (0 if top else 5):
			if bottom and i < 2:
				continue
			var y := 0.4 + i * 0.1
			k.blob(Vector3(0, y, -0.1 - girth(y).y * 0.42), Vector3(girth(y).x * 0.66, 0.062, 0.12), mark.darkened(0.06 * (i % 2)), 4, 9)
	elif animal == "rhino":
		patch(k, 0.57, 0.27, 0.8, 0.008, mark.lerp(fur, 0.5))
		for i in (0 if top else 3):
			k.blob(Vector3(0, 0.9 - i * 0.16, 0.12), Vector3(0.28 + 0.02 * i, 0.1, 0.2), fur.darkened(0.06 + 0.03 * i), 4, 9)
	elif animal != "human":
		var belly := fur.lerp(Color("fff6e6"), 0.75) if animal in ["lion", "cheetah"] else mark
		patch(k, 0.58, 0.31, 0.88, 0.008, belly)
	if animal == "cheetah":
		for i in 22:
			var a := 0.75 + (i % 11) * 0.48
			var y := 0.42 + 0.085 * (i % 5) + 0.02 * (i / 11)
			_spot(k, a, y, 0.036, mark.lerp(DARK, 0.7))
	if animal in ["cat", "coyote", "wolf"]:
		for i in 3:
			k.box(Vector3(0, 0.6 + i * 0.12, 0.262 - 0.02 * absf(i - 0.3)), Vector3(0.3 - i * 0.04, 0.035, 0.05), fur.darkened(0.22))
	# Arms: one hangs, the other holds whatever you hold.
	k.rod(Vector3(-0.27, 0.83, 0), Vector3(-0.44, 0.51, -0.07), 0.085, 0.075, 7, skin)
	k.rod(Vector3(0.27, 0.83, 0), Vector3(0.38, 0.63, -0.3), 0.085, 0.075, 7, skin)
	var paw := skin
	if animal in ["fox", "coyote"]:
		paw = DARK.lerp(fur, 0.25)
	elif animal in ["cat", "dog", "rabbit", "wolf"]:
		paw = mark
	k.blob(Vector3(-0.45, 0.48, -0.08), Vector3.ONE * 0.088, paw, 4, 7)
	k.blob(Vector3(0.385, 0.62, -0.325), Vector3.ONE * 0.088, paw, 4, 7)
	for i in 2:
		legs[i].rod(Vector3(0, 0.05, 0), Vector3(0, -0.26, 0), 0.115, 0.095, 8, skin)
		if animal in ["sheep", "rhino"]:
			legs[i].rod(Vector3(0, -0.34, 0), Vector3(0, -0.24, 0), 0.118, 0.1, 8, DARK if woolly else fur.darkened(0.25))
		elif animal == "human":
			legs[i].blob(Vector3(0, -0.29, -0.05), Vector3(0.09, 0.055, 0.14), skin, 4, 8)
		else:
			legs[i].blob(Vector3(0, -0.285, -0.055), Vector3(0.11, 0.06, 0.155), paw, 4, 8)
			for t: float in [-0.05, 0.0, 0.05]:
				legs[i].box(Vector3(t, -0.275, -0.195), Vector3(0.012, 0.035, 0.03), paw.darkened(0.3))


## A flat round spot on the body. `a` is how far around from the front.
static func _spot(k: MeshKit, a: float, y: float, r: float, c: Color) -> void:
	var g := girth(y)
	var at := Vector3(sin(a) * g.x, y, -cos(a) * g.y)
	var n := Vector3(sin(a) / g.x, (y - 0.62) / 0.17, -cos(a) / g.y).normalized()
	k.rod(at - n * 0.02, at + n * 0.012, r, r * 0.8, 6, c)


# ------------------------------------------------------------------ tails and wings

static func _behind(k: MeshKit, back: MeshKit, animal: String, fur: Color, mark: Color) -> void:
	var chain := func(points: Array, radii: Array, paint: Callable) -> void:
		for i in points.size() - 1:
			k.rod(points[i], points[i + 1], radii[i], radii[i + 1], 7, paint.call(i))
	match animal:
		"otter": chain.call([Vector3.ZERO, Vector3(0, 0.03, 0.26), Vector3(0, 0.14, 0.5), Vector3(0, 0.3, 0.66)], [0.12, 0.11, 0.075, 0.02], func(i: int) -> Color: return fur.darkened(0.06 * i))
		"cat": chain.call([Vector3.ZERO, Vector3(0, 0.02, 0.24), Vector3(0.02, 0.2, 0.42), Vector3(0.05, 0.46, 0.44), Vector3(0.02, 0.62, 0.34)], [0.055, 0.052, 0.05, 0.048, 0.03], func(i: int) -> Color: return fur.darkened(0.22) if i % 2 else (mark if i == 4 else fur))
		"dog": chain.call([Vector3.ZERO, Vector3(0, 0.12, 0.16), Vector3(0, 0.34, 0.2), Vector3(0, 0.46, 0.1)], [0.07, 0.075, 0.06, 0.02], func(i: int) -> Color: return mark if i == 2 else fur)
		"fox": chain.call([Vector3.ZERO, Vector3(0, 0.05, 0.2), Vector3(0, 0.18, 0.42), Vector3(0, 0.36, 0.58), Vector3(0, 0.52, 0.62)], [0.05, 0.12, 0.165, 0.12, 0.01], func(i: int) -> Color: return mark if i == 3 else fur.darkened(0.04 * i))
		"wolf": chain.call([Vector3.ZERO, Vector3(0, -0.02, 0.2), Vector3(0, -0.06, 0.4), Vector3(0, -0.02, 0.6)], [0.06, 0.12, 0.115, 0.01], func(i: int) -> Color: return fur.darkened(0.1 + 0.08 * i))
		"coyote": chain.call([Vector3.ZERO, Vector3(0, -0.04, 0.18), Vector3(0, -0.1, 0.36), Vector3(0, -0.1, 0.54)], [0.05, 0.095, 0.09, 0.01], func(i: int) -> Color: return DARK.lerp(fur, 0.3) if i == 2 else fur)
		"sheep": k.blob(Vector3(0, 0.04, 0.12), Vector3(0.11, 0.1, 0.11), fur, 4, 7)
		"rabbit": k.blob(Vector3(0, 0.0, 0.12), Vector3.ONE * 0.125, mark, 5, 8)
		"lion":
			chain.call([Vector3.ZERO, Vector3(0, -0.02, 0.22), Vector3(0.03, 0.1, 0.42), Vector3(0.05, 0.3, 0.5)], [0.045, 0.04, 0.036, 0.034], func(_i: int) -> Color: return fur)
			k.blob(Vector3(0.05, 0.38, 0.51), Vector3(0.08, 0.12, 0.08), mark, 5, 7)
		"cheetah": chain.call([Vector3.ZERO, Vector3(0, -0.02, 0.2), Vector3(0.02, 0.06, 0.36), Vector3(0.05, 0.2, 0.46), Vector3(0.07, 0.36, 0.5), Vector3(0.06, 0.5, 0.46)], [0.052, 0.048, 0.046, 0.046, 0.046, 0.036], func(i: int) -> Color: return DARK.lerp(mark, 0.2) if i in [2, 4] else fur)
		"rhino":
			k.rod(Vector3(0, 0.02, 0.06), Vector3(0, -0.18, 0.18), 0.035, 0.025, 5, fur.darkened(0.1))
			k.blob(Vector3(0, -0.2, 0.19), Vector3(0.035, 0.05, 0.035), DARK, 3, 5)
		"dragon":
			var way := [Vector3.ZERO, Vector3(0, -0.06, 0.22), Vector3(0, -0.06, 0.44), Vector3(0, 0.04, 0.64), Vector3(0, 0.2, 0.78)]
			chain.call(way, [0.14, 0.11, 0.08, 0.05, 0.02], func(i: int) -> Color: return fur.darkened(0.05 * (i % 2)))
			for i in 4:
				var p: Vector3 = way[i].lerp(way[i + 1], 0.5) + Vector3(0, 0.1 - i * 0.018, 0)
				k.rod(p, p + Vector3(0, 0.1 - i * 0.012, 0.03), 0.035, 0.002, 4, mark)
			for s: float in [-1.0, 1.0]:
				k.fin(Vector3(0, 0.18, 0.76), Vector3(0.14 * s, 0.22, 0.8), Vector3(0, 0.42, 0.9), mark)
			if back != null:
				for s: float in [-1.0, 1.0]:
					# Skin between four fingers.
					var root := Vector3(0.08 * s, 0.78, 0.24)
					var tips := [Vector3(0.5 * s, 1.16, 0.42), Vector3(0.64 * s, 0.9, 0.5), Vector3(0.54 * s, 0.64, 0.48), Vector3(0.3 * s, 0.5, 0.36)]
					for i in 4:
						back.rod(root, tips[i], 0.026, 0.008, 5, fur.darkened(0.15))
						if i < 3:
							var dip: Vector3 = ((tips[i] + tips[i + 1]) * 0.5).lerp(root, 0.24)
							back.fin(root, tips[i], dip, mark.darkened(0.06 * i))
							back.fin(root, dip, tips[i + 1], mark.darkened(0.06 * i + 0.05))
	if animal == "dragon" and back != null:
		for i in 3:
			var y := 0.62 + i * 0.12
			back.rod(Vector3(0, y, 0.24), Vector3(0, y + 0.1, 0.37), 0.045, 0.002, 4, mark)


# ------------------------------------------------------------------ faces

static func _eye(k: MeshKit, at: Vector3, s: float, size: float, iris: Color, sleepy := false) -> void:
	var p := Vector3(at.x * s, at.y, at.z)
	var out := Vector3(0.32 * s, 0.06, -1).normalized()
	k.blob(p, Vector3(size * 0.62, size * (0.6 if sleepy else 0.95), size * 0.4), DARK, 5, 9)
	k.blob(p + out * size * 0.24 + Vector3(0, -size * 0.26, 0), Vector3(size * 0.42, size * 0.46, size * 0.26), iris.lightened(0.08), 4, 8)
	k.blob(p + out * size * 0.42 + Vector3(-0.0 * s, -size * 0.12, 0), Vector3(size * 0.2, size * 0.28, size * 0.12), DARK, 4, 7)
	k.blob(p + out * size * 0.4 + Vector3(-size * 0.2, size * 0.38, 0), Vector3(0.2, 0.2, 0.12) * size, MeshKit.glow(Color.WHITE, 0.3), 3, 6)


## A pointed ear: `root` is in the middle of its foot, the inside faces forward.
static func _ear(k: MeshKit, s: float, root: Vector3, tip: Vector3, wide: float, outer: Color, inner: Color, deep := 0.07) -> void:
	var r := Vector3(root.x * s, root.y, root.z)
	var t := Vector3(tip.x * s, tip.y, tip.z)
	var a := r + Vector3(-wide * s, 0, 0.0)
	var b := r + Vector3(wide * s, -wide * 0.35, 0.02)
	var c := r + Vector3(0, 0, deep)
	var mid := (a + b + c + t) * 0.25
	k.tri_out(a, b, t, outer, mid)
	k.tri_out(b, c, t, outer.darkened(0.08), mid)
	k.tri_out(c, a, t, outer.darkened(0.05), mid)
	var f := Vector3(0, 0, -0.012)
	k.fin(a.lerp(r, 0.34) + f + Vector3(0, 0.02, 0), b.lerp(r, 0.34) + f + Vector3(0, 0.02, 0), t.lerp(r, 0.24) + f, inner)


static func _muzzle(k: MeshKit, at: Vector3, size: Vector3, c: Color, nose: Color, nose_size := 0.05, smile := true) -> void:
	k.blob(at, size, c, 5, 9)
	var tip := at + Vector3(0, size.y * 0.42, -size.z * 0.93)
	k.blob(tip, Vector3(nose_size, nose_size * 0.72, nose_size * 0.6), nose, 4, 7)
	if smile:
		k.box(at + Vector3(0, -size.y * 0.15, -size.z * 0.99), Vector3(0.012, size.y * 0.5, 0.02), nose)
		for s: float in [-1.0, 1.0]:
			k.box(at + Vector3(size.x * 0.26 * s, -size.y * 0.42, -size.z * 0.92), Vector3(size.x * 0.52, 0.013, 0.02), nose, Basis(Vector3.BACK, 0.35 * s))


static func _whiskers(k: MeshKit, at: Vector3, c: Color) -> void:
	for s: float in [-1.0, 1.0]:
		for i in 2:
			k.rod(Vector3(at.x * s, at.y - i * 0.035, at.z), Vector3((at.x + 0.2) * s, at.y + 0.03 - i * 0.07, at.z + 0.03), 0.006, 0.002, 3, c)


static func _face(k: MeshKit, animal: String, fur: Color, mark: Color, eyes: Color) -> void:
	var mid := Vector3(0, 0.24, 0)
	var pink := Color("f2a3ad")
	var round_ear := func(x: float, y: float, r: float, outer: Color, inner: Color) -> void:
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(x * s, y, 0.0), Vector3(r, r, r * 0.55), outer, 4, 8)
			k.blob(Vector3(x * s, y - r * 0.08, -r * 0.4), Vector3(r * 0.6, r * 0.6, r * 0.3), inner, 4, 7)
	match animal:
		"otter":
			k.blob(mid, Vector3(0.36, 0.3, 0.33), fur, 6, 10)
			round_ear.call(0.29, 0.43, 0.075, fur.darkened(0.12), mark)
			_muzzle(k, Vector3(0, 0.15, -0.24), Vector3(0.19, 0.12, 0.14), mark, DARK, 0.055)
			_whiskers(k, Vector3(0.13, 0.15, -0.32), DARK)
		"cat":
			k.blob(mid, Vector3(0.36, 0.3, 0.32), fur, 6, 10)
			for s: float in [-1.0, 1.0]:
				_ear(k, s, Vector3(0.2, 0.43, -0.02), Vector3(0.28, 0.73, 0.02), 0.125, fur, pink)
			_muzzle(k, Vector3(0, 0.15, -0.25), Vector3(0.14, 0.085, 0.1), mark, pink.darkened(0.1), 0.034)
			_whiskers(k, Vector3(0.1, 0.16, -0.32), Color("fffaf0"))
			for x: float in [-0.08, 0.0, 0.08]:
				k.box(Vector3(x, 0.49 - absf(x) * 0.3, -0.16), Vector3(0.028, 0.1, 0.09), fur.darkened(0.25), Basis(Vector3.RIGHT, 0.75))
		"dog":
			k.blob(mid, Vector3(0.35, 0.31, 0.32), fur, 6, 10)
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(0.24 * s, 0.47, 0.02), Vector3(0.38 * s, 0.4, 0.0), 0.07, 0.095, 6, fur.darkened(0.22))
				k.blob(Vector3(0.4 * s, 0.25, -0.01), Vector3(0.06, 0.19, 0.1), fur.darkened(0.22), 5, 8)
			k.blob(Vector3(0.15, 0.3, -0.2), Vector3(0.135, 0.14, 0.12), mark, 5, 8)
			_muzzle(k, Vector3(0, 0.14, -0.27), Vector3(0.16, 0.11, 0.17), mark, DARK, 0.055)
			k.blob(Vector3(0.03, 0.045, -0.4), Vector3(0.045, 0.065, 0.022), Color("ef7f8f"), 4, 7)
		"fox":
			k.blob(mid, Vector3(0.36, 0.29, 0.32), fur, 6, 10)
			for s: float in [-1.0, 1.0]:
				_ear(k, s, Vector3(0.2, 0.42, 0.0), Vector3(0.3, 0.8, 0.02), 0.135, fur, mark)
				_ear(k, s, Vector3(0.275, 0.7, 0.012), Vector3(0.302, 0.81, 0.022), 0.038, DARK, DARK, 0.03)
				# White cheeks that end in a point.
				k.blob(Vector3(0.2 * s, 0.14, -0.16), Vector3(0.16, 0.1, 0.13), mark, 4, 8)
				for i in 2:
					k.rod(Vector3(0.28 * s, 0.19 - i * 0.07, -0.06), Vector3((0.4 - 0.04 * i) * s, 0.12 - i * 0.09, 0.03), 0.07, 0.004, 5, mark)
			k.rod(Vector3(0, 0.16, -0.22), Vector3(0, 0.13, -0.47), 0.13, 0.035, 8, mark)
			k.blob(Vector3(0, 0.145, -0.48), Vector3(0.042, 0.036, 0.034), DARK, 4, 7)
		"wolf", "coyote":
			var slim := 0.93 if animal == "coyote" else 1.0
			k.blob(mid, Vector3(0.355 * slim, 0.3, 0.32), fur, 6, 10)
			k.blob(Vector3(0, 0.37, 0.02), Vector3(0.3 * slim, 0.2, 0.29), fur.darkened(0.16), 5, 9)
			for s: float in [-1.0, 1.0]:
				_ear(k, s, Vector3(0.19, 0.43, 0.0), Vector3(0.25, 0.76 if animal == "wolf" else 0.83, 0.03), 0.115 if animal == "wolf" else 0.125, fur.darkened(0.16), mark)
				k.blob(Vector3(0.19 * s, 0.16, -0.17), Vector3(0.15, 0.11, 0.13), mark, 4, 8)
				for i in 3:
					k.rod(Vector3(0.29 * s, 0.24 - i * 0.07, -0.05), Vector3((0.43 - 0.03 * i) * s, 0.19 - i * 0.09, 0.05), 0.07, 0.004, 4, mark if i else fur)
				k.box(Vector3(0.13 * s, 0.4, -0.27), Vector3(0.1, 0.035, 0.04), mark, Basis(Vector3.BACK, -0.3 * s))
			_muzzle(k, Vector3(0, 0.14, -0.28), Vector3(0.13, 0.1, 0.19), mark, DARK, 0.05)
		"sheep":
			k.blob(Vector3(0, 0.22, -0.05), Vector3(0.28, 0.27, 0.28), mark, 6, 10)
			for i in 22:
				var a := i * 2.4
				var t := i / 21.0
				var y := 0.2 + 0.34 * t
				var r := 0.3 * sqrt(1.0 - t * t * 0.82)
				var p := Vector3(sin(a) * r, y, cos(a) * r + 0.05)
				if p.z < -0.16 and y < 0.42:
					continue
				k.blob(p, Vector3.ONE * (0.105 + 0.014 * (i % 3)), fur.darkened(0.035 * (i % 3)), 4, 6)
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(0.26 * s, 0.3, -0.02), Vector3(0.46 * s, 0.22, -0.02), 0.04, 0.075, 6, mark)
				k.blob(Vector3(0.47 * s, 0.21, -0.02), Vector3(0.06, 0.045, 0.05), mark, 4, 6)
			_muzzle(k, Vector3(0, 0.13, -0.25), Vector3(0.13, 0.095, 0.11), mark.lightened(0.14), pink, 0.036)
		"rabbit":
			k.blob(mid, Vector3(0.34, 0.3, 0.32), fur, 6, 10)
			for s: float in [-1.0, 1.0]:
				# One stands, the other folds over halfway.
				var low := Vector3(0.12 * s, 0.48, 0.03)
				var high := Vector3(0.17 * s, 0.83, 0.05)
				k.rod(low, high, 0.06, 0.085, 7, fur)
				k.rod(low + Vector3(0, 0.05, -0.045), high + Vector3(0, -0.02, -0.07), 0.028, 0.045, 5, pink)
				if s < 0.0:
					k.rod(high, high + Vector3(-0.02, 0.2, 0.0), 0.085, 0.025, 7, fur)
					k.rod(high + Vector3(0, -0.02, -0.07), high + Vector3(-0.015, 0.13, -0.035), 0.045, 0.012, 5, pink)
				else:
					k.rod(high, high + Vector3(0.17, -0.07, -0.05), 0.085, 0.03, 7, fur.darkened(0.06))
				k.blob(Vector3(0.1 * s, 0.14, -0.26), Vector3(0.1, 0.075, 0.09), mark, 4, 8)
			k.blob(Vector3(0, 0.19, -0.34), Vector3(0.034, 0.026, 0.024), pink, 4, 7)
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(0.02 * s, 0.085, -0.335), Vector3(0.034, 0.055, 0.016), Color("fffaf0"))
			_whiskers(k, Vector3(0.13, 0.15, -0.32), Color("fffaf0"))
		"lion":
			k.blob(mid, Vector3(0.35, 0.3, 0.31), fur, 6, 10)
			k.blob(mid + Vector3(0, 0, 0.1), Vector3(0.42, 0.4, 0.27), mark.darkened(0.1), 6, 11)
			for ring in 2:
				var n := 15 + ring * 2
				for i in n:
					var a := TAU * i / n + ring * 0.2
					var d := Vector3(sin(a), cos(a), 0)
					var root := mid + d * Vector3(0.31, 0.29, 0) + Vector3(0, 0, -0.02 + 0.12 * ring)
					k.rod(root, root + d * (0.17 + 0.035 * (i % 2)) + Vector3(0, 0, 0.06 + 0.05 * ring), 0.085, 0.02, 5, mark.darkened(0.07 * ((i + ring) % 2)))
			round_ear.call(0.24, 0.53, 0.085, fur, mark.lightened(0.2))
			_muzzle(k, Vector3(0, 0.14, -0.26), Vector3(0.16, 0.1, 0.12), fur.lightened(0.35), Color("7a3b3b"), 0.05)
		"cheetah":
			k.blob(mid, Vector3(0.345, 0.295, 0.31), fur, 6, 10)
			round_ear.call(0.25, 0.49, 0.085, fur.darkened(0.1), Color("fff3df"))
			var ink := mark.lerp(DARK, 0.7)
			for s: float in [-1.0, 1.0]:
				# The lines that run down from its eyes.
				k.rod(Vector3(0.095 * s, 0.22, -0.315), Vector3(0.11 * s, 0.075, -0.3), 0.017, 0.014, 4, ink)
				for p: Array in [[0.27, 0.36, -0.14], [0.31, 0.25, -0.08], [0.16, 0.5, -0.12], [0.06, 0.53, -0.09], [0.22, 0.44, -0.16]]:
					k.blob(Vector3(p[0] * s, p[1], p[2]), Vector3(0.03, 0.026, 0.03), ink, 3, 6)
			_muzzle(k, Vector3(0, 0.14, -0.25), Vector3(0.135, 0.09, 0.1), Color("fff3df"), DARK, 0.042)
		"rhino":
			k.blob(mid + Vector3(0, 0, 0.02), Vector3(0.36, 0.3, 0.32), fur, 6, 10)
			k.blob(Vector3(0, 0.14, -0.28), Vector3(0.22, 0.16, 0.2), fur.lightened(0.05), 5, 9)
			k.rod(Vector3(0, 0.22, -0.42), Vector3(0, 0.56, -0.6), 0.085, 0.004, 8, mark)
			k.rod(Vector3(0, 0.34, -0.31), Vector3(0, 0.49, -0.37), 0.055, 0.004, 7, mark.darkened(0.08))
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(0.21 * s, 0.46, 0.03), Vector3(0.3 * s, 0.63, 0.03), 0.045, 0.06, 6, fur.darkened(0.08))
				k.blob(Vector3(0.3 * s, 0.64, 0.0), Vector3(0.05, 0.045, 0.035), pink.lerp(fur, 0.4), 4, 6)
				k.blob(Vector3(0.07 * s, 0.15, -0.47), Vector3(0.025, 0.02, 0.015), fur.darkened(0.4), 3, 6)
			k.box(Vector3(0, 0.055, -0.45), Vector3(0.18, 0.013, 0.03), fur.darkened(0.4))
		"dragon":
			k.blob(mid, Vector3(0.35, 0.3, 0.32), fur, 6, 10)
			k.blob(Vector3(0, 0.14, -0.28), Vector3(0.17, 0.115, 0.17), fur.lightened(0.08), 5, 9)
			k.blob(Vector3(0, 0.085, -0.27), Vector3(0.14, 0.07, 0.15), mark, 4, 8)
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(0.17 * s, 0.48, 0.06), Vector3(0.25 * s, 0.68, 0.16), 0.055, 0.035, 6, mark)
				k.rod(Vector3(0.25 * s, 0.68, 0.16), Vector3(0.23 * s, 0.85, 0.12), 0.035, 0.004, 6, mark)
				FishMesh.blade(k, Vector3(0.31 * s, 0.32, 0.0), Vector3(0.31 * s, 0.18, 0.02), Vector3(0.52 * s, 0.34, 0.14), Vector3(0.03 * s, 0.05, 0.0), fur.darkened(0.12), mark, 3)
				k.blob(Vector3(0.055 * s, 0.2, -0.435), Vector3(0.02, 0.016, 0.014), fur.darkened(0.45), 3, 6)
				k.rod(Vector3(0.075 * s, 0.085, -0.41), Vector3(0.075 * s, 0.045, -0.42), 0.014, 0.002, 4, Color("fffaf0"))
			for i in 4:
				var a := -0.35 + i * 0.42
				var p := mid + Vector3(0, cos(a) * 0.29, sin(a) * 0.31)
				k.rod(p, p + Vector3(0, cos(a), sin(a) + 0.4) * 0.1, 0.04, 0.003, 4, mark)
		"human":
			k.blob(mid, Vector3(0.31, 0.3, 0.29), fur, 6, 11)
			k.blob(Vector3(0, 0.2, -0.29), Vector3(0.022, 0.02, 0.022), fur.darkened(0.1), 3, 6)
			for s: float in [-1.0, 1.0]:
				k.blob(Vector3(0.31 * s, 0.22, 0.0), Vector3(0.035, 0.055, 0.04), fur.darkened(0.06), 4, 6)
				k.box(Vector3(0.028 * s, 0.11, -0.283), Vector3(0.06, 0.013, 0.02), fur.darkened(0.45), Basis(Vector3.BACK, 0.3 * s))
				k.box(Vector3(0.125 * s, 0.395, -0.255), Vector3(0.085, 0.018, 0.03), mark.darkened(0.2), Basis(Vector3.BACK, -0.12 * s))
			_hair(k, mark)
	var eye := Vector3(0.15, 0.275, -0.275)
	var size := 0.1
	match animal:
		"rhino": eye = Vector3(0.22, 0.3, -0.235); size = 0.075
		"sheep": eye = Vector3(0.13, 0.25, -0.275); size = 0.085
		"human": eye = Vector3(0.125, 0.255, -0.255)
		"cat", "fox": size = 0.105
		"dragon": eye = Vector3(0.16, 0.29, -0.26)
	for s: float in [-1.0, 1.0]:
		_eye(k, eye, s, size, eyes)


## A soft bob: a shell that is open in front, with a fringe.
static func _hair(k: MeshKit, c: Color) -> void:
	var n := 18
	var point := func(i: int, j: int) -> Vector3:
		var a := TAU * i / n
		var front := smoothstep(-0.1, 0.75, cos(a))
		# How far down it goes here, in little points.
		var low := lerpf(0.0, 0.34, front) + (0.035 if i % 2 else -0.02) * (1.0 if front < 0.5 else 1.4)
		var y := lerpf(0.585, low, pow(j / 5.0, 0.8))
		var r := sqrt(maxf(0.0, 1.0 - pow(maxf(y - 0.27, 0.0) / 0.315, 2.0)))
		var out := 1.0 - 0.1 * smoothstep(0.2, 0.0, y)
		return Vector3(sin(a) * 0.35 * r * out, y, 0.015 - cos(a) * 0.335 * r * out)
	for i in n:
		for j in 5:
			var tone := c.darkened(0.05 * (i % 2) + 0.02 * j)
			k.fin(point.call(i, j), point.call(i + 1, j), point.call(i + 1, j + 1), tone)
			k.fin(point.call(i, j), point.call(i + 1, j + 1), point.call(i, j + 1), tone)
	k.blob(Vector3(0, 0.29, 0.06), Vector3(0.31, 0.27, 0.26), c.darkened(0.12), 5, 9)


func _process(delta: float) -> void:
	_t += delta * (4.0 + pace * 2.2)
	var lean := -0.92 if riding else (-1.15 if swimming else (1.5 if asleep else 0.0))
	_body.rotation.x = lerp_angle(_body.rotation.x, lean, 1.0 - exp(-8.0 * delta))
	_body.position.y = lerpf(_body.position.y, 0.04 if riding else (0.55 if swimming else absf(sin(_t)) * 0.06 * minf(pace, 4.0) / 4.0), 1.0 - exp(-12.0 * delta))
	var swing := 0.5 if swimming else 0.75 * clampf(pace / 4.0, 0.0, 1.0)
	_legs[0].rotation.x = 1.45 if sitting or riding else sin(_t) * swing
	_legs[1].rotation.x = 1.45 if sitting or riding else -sin(_t) * swing
	var folded := Vector3(0.84, 1.0, 0.72) if asleep else (Vector3(0.8, 1.0, 0.72) if swimming or riding else Vector3.ONE)
	_skirt.scale = _skirt.scale.lerp(folded, 1.0 - exp(-6.0 * delta))
	_tail.rotation.y = sin(_t * 0.6) * (0.65 if look.animal == "dog" else 0.4)
