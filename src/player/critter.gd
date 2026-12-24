class_name Critter
extends Node3D
## Whoever you decided to be: small, round and soft. Feet at the origin, facing -Z,
## about a metre and a half without ears. What there is to choose from is in
## wardrobe.gd, the shape underneath in figure.gd, the clothes in clothes.gd.

## INSIDE is your own body as you see it when you look down: no head, no arms, leaning
## back a little so there's a belly and feet to see. SHADOW is only what the sun makes of you.
enum Seen { WHOLE, INSIDE, SHADOW }
const LEAN := 0.5

const DARK := Color("2b2230")
const SCALE := 1.15

## Parts that belong to an animal when you choose "Its own".
const OWN := {
	"otter": {"ears": "round", "tail": "otter", "pattern": "cheeks"}, "cat": {"ears": "cat", "tail": "cat", "pattern": "tabby"},
	"dog": {"ears": "floppy", "tail": "puppy", "pattern": "patches"}, "fox": {"ears": "fox", "tail": "fox", "pattern": "cheeks"},
	"wolf": {"ears": "wolf", "tail": "wolf", "pattern": "cheeks"}, "coyote": {"ears": "fox", "tail": "wolf", "pattern": "cheeks"},
	"sheep": {"ears": "side", "tail": "bunny", "pattern": "plain", "hair": "wool"}, "rabbit": {"ears": "rabbit", "tail": "bunny", "pattern": "belly"},
	"lion": {"ears": "round", "tail": "lion", "pattern": "belly", "hair": "mane"}, "cheetah": {"ears": "round", "tail": "ringed", "pattern": "spots"},
	"rhino": {"ears": "small", "tail": "cat", "pattern": "belly", "horns": "nose"}, "dragon": {"ears": "fins", "tail": "dragon", "pattern": "belly", "horns": "dragon"},
	"human": {"ears": "human", "tail": "none", "pattern": "plain", "hair": "bob"},
}
## Seats with a back, and how far it is behind whoever sits there. Round people move up to make room.
const BACKRESTS := {"chair": 0.18, "rocking_chair": 0.18, "bench": 0.27, "cove_chair": 0.19, "sofa": 0.27, "porch_swing": 0.29,
	"deck_chair": 0.40, "tuck_bench": 0.16, CosyCorner.CHAIR: 0.42}
## Heads that are a little different.
const HEADS := {"rabbit": Vector3(0.95, 1.0, 1.0), "fox": Vector3(1.03, 0.97, 1.0), "human": Vector3(0.94, 1.0, 0.96), "rhino": Vector3(1.0, 1.0, 1.04), "lion": Vector3(0.97, 0.98, 1.0)}

var look := Wardrobe.plain()       # set before adding it, or call dress() later
var head := Node3D.new()
var hand := Node3D.new()
var pace := 0.0          # how fast the legs go
var swimming := false
var floating := false
var gripping := false
var holding := 0.0              # both arms this far up in front, on a bar
var recline := 0.0
var dive_bits := 0
var riding := false
var asleep := false
var dozing := false      # eyes shut, sitting up
var sitting := false
var wave := Vector2.ZERO
var world_animation := false
var animation_offset := 0.0
var working := 0.0
var blown := 0.0                 # a strong wind lays ears and tail back, 0 to 1
var blown_way := Vector2(0, -1)  # where it comes from, seen from us: to the side, and behind
var talking := 0.0       # 0 to 1, how far the mouth is open
var seen := Seen.WHOLE
var fig: Figure
var _body := Node3D.new()
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _ears: Array[Node3D] = []
var _tail := Node3D.new()
var _eyes := Node3D.new()
var _mouth := Node3D.new()
var _back := Node3D.new()       # backpacks, capes and wings, so they can fold in
var snug := {}                  # how they fit under the glass of a small ship, see SubSnug
var snug_for: Array = []        # for which ship, seat and look that was worked out
var backrest := INF             # what we lean against while sitting, see BACKRESTS
var moods: CritterMoods          # glad, laughing, falling, shaking the water off
var hooded := false             # in the hanging chair, with a shell round our head
var _slid := 0.0                # how far we moved up for it
var _skirt := Node3D.new()      # stands out when you stand, folds in when you swim or lie down
var _made: Array[MeshInstance3D] = []
var _eye_line := 0.0
var _t := 0.0
var _clock := 0.0
var _blink := 2.0
var _bounce := 0.0
var _lag := 0.0

static var _felt: ShaderMaterial


func _ready() -> void:
	_body.scale = Vector3.ONE * SCALE
	add_child(_body)
	head.position = Vector3(0, 0.64, 0)
	for n: Node3D in [head, _tail, _back, _skirt]:
		_body.add_child(n)
	head.add_child(_eyes)
	head.add_child(_mouth)
	for i in 2:
		_legs.append(Node3D.new())
		_arms.append(Node3D.new())
		_ears.append(Node3D.new())
		_body.add_child(_legs[i])
		_body.add_child(_arms[i])
		head.add_child(_ears[i])
	hand.scale = Vector3.ONE / SCALE
	_arms[1].add_child(hand)
	_blink = randf_range(1.0, 4.0)
	_clock = randf() * 20.0
	_build()


## Changes who this is and what they wear, at any time.
func dress(with: Dictionary) -> void:
	var tidy := Wardrobe.tidy(with)
	if tidy == look and not _made.is_empty():
		return
	look = tidy
	if is_inside_tree():
		_build()


## Under the glass of a small ship wings and tails fold in and long ears lie back.
func get_snug(how: Dictionary) -> void:
	if how != snug:
		snug = how
		_fold_in()


## Sitting against something: no room for a bag, a cape or wings, and a round belly needs the space
## in front. Snug says the same for players, who may sit on more than this.
func lean_on(kind: String) -> void:
	var to: float = BACKRESTS.get(kind, INF)
	if to != backrest:
		backrest = to
		_back.visible = to == INF
		hooded = kind == CosyCorner.CHAIR
		get_snug({"tail": 0.36} if hooded else {})       # a tail fits in a nutshell when it's curled up


func _fold_in() -> void:
	var behind := Vector3(0, 0.40, fig.girth(0.4).y * 0.8)
	var tuck: float = snug.get("back", 1.0)
	_back.scale = Vector3.ONE * tuck
	_back.position = behind * (1.0 - tuck)
	var curl: float = snug.get("tail", 1.0)
	_tail.scale = Vector3.ONE * curl
	_tail.position = Vector3(0, 0.27, fig.girth(0.27).y - 0.04).lerp(behind, 1.0 - curl)


func dress_dive(bits: int) -> void:
	if bits != dive_bits:
		dive_bits = bits
		_build()


## What they really have where it says "Its own".
static func shape_of(with: Dictionary, key: String) -> String:
	return OWN[with.animal].get(key, "none") if with[key] == "own" else with[key]


func _build() -> void:
	for mi in _made:
		mi.queue_free()
	_made.clear()
	if moods != null:
		moods.forget()
	fig = Figure.new(look.body, HEADS.get(look.animal, Vector3.ONE))
	for i in 2:
		_arms[i].position = fig.shoulders[i]
		_legs[i].position = Vector3(fig.hip * (-1.0 if i == 0 else 1.0), 0.25, 0)
		if seen == Seen.INSIDE:
			# On the ground, just far enough out to be seen past the belly.
			var foot := Vector2(0.065, 0.165 - fig.round).rotated(-LEAN)
			_legs[i].position = Vector3(_legs[i].position.x * 1.1, foot.x + 0.163, foot.y - 0.042)
	hand.position = fig.hands[1] + Vector3(0, 0.02, -0.05)
	_fold_in()
	var kits := _sew(seen != Seen.INSIDE)
	var homes := {"torso": _body, "face": head, "eyes": _eyes, "mouth": _mouth, "tail": _tail, "skirt": _skirt, "back": _back, "leg0": _legs[0], "leg1": _legs[1], "arm0": _arms[0], "arm1": _arms[1], "ear0": _ears[0], "ear1": _ears[1]}
	for part: String in kits:
		if kits[part].verts.is_empty() or seen == Seen.INSIDE and part in ["face", "eyes", "mouth", "ear0", "ear1", "arm0", "arm1"]:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = kits[part].commit()
		mi.material_override = felt()
		if seen == Seen.INSIDE:
			mi.layers = RodModel.HELD_LAYER
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif seen == Seen.SHADOW:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		homes[part].add_child(mi)
		_made.append(mi)


## Everything they're made of, body, head and clothes, around the figure they have.
func _sew(whole := true) -> Dictionary:
	var kits := {}
	for part: String in ["torso", "face", "eyes", "mouth", "tail", "back", "skirt", "leg0", "leg1", "arm0", "arm1", "ear0", "ear1"]:
		kits[part] = Soft.new()
	var wear: Dictionary = look.wear.duplicate()
	if look.animal == "human":
		# People don't have fur to fall back on.
		if not wear.has("top"):
			wear["top"] = ["tshirt", 7]
		if not wear.has("bottom"):
			wear["bottom"] = ["shorts", 13]
	var colors := {}
	for key: String in Wardrobe.PAINTS:
		colors[key] = Wardrobe.color(look[key])
	_bare(kits, colors, wear)
	if whole:
		_head(kits, colors)
	Clothes.put_on(wear, look, fig, kits)
	if dive_bits:
		DiveLooks.dress(dive_bits, colors.get("accent", colors.mark), fig, kits)
	return kits


## Only the arms, left and right, reaching `long` straight ahead from the shoulder.
static func arms_of(with: Dictionary, long: float) -> Array[ArrayMesh]:
	var tailor := Critter.new()
	tailor.look = Wardrobe.tidy(with)
	tailor.fig = Figure.new(tailor.look.body, HEADS.get(tailor.look.animal, Vector3.ONE))
	tailor.fig.hands = [Vector3(0, 0, -long), Vector3(0, 0, -long)]
	var kits := tailor._sew(false)
	var out: Array[ArrayMesh] = [kits.arm0.commit(), kits.arm1.commit()]
	for loose: Node in [tailor.head, tailor.hand, tailor._body, tailor._tail, tailor._eyes, tailor._mouth, tailor._skirt, tailor._back, tailor]:
		loose.free()
	return out


static func felt() -> ShaderMaterial:
	if _felt == null:
		_felt = ShaderMaterial.new()
		_felt.shader = preload("res://shaders/plush.gdshader")
	return _felt


# ------------------------------------------------------------------ the body

func _bare(kits: Dictionary, c: Dictionary, wear: Dictionary) -> void:
	var k: Soft = kits.torso
	var pattern := shape_of(look, "pattern")
	var woolly: bool = look.animal == "sheep"
	var skin: Color = c.mark if woolly else c.fur
	var light: Color = _light(c)
	var dark: Color = c.fur.lerp(DARK, 0.6)
	k.add(_kept_body(fig), Transform3D.IDENTITY, c.fur)
	if seen == Seen.INSIDE:
		# Where the head would be.
		var neck := fig.girth(0.735)
		k.ball(Vector3(0, 0.732, 0), Vector3(neck.x, 0.035, neck.y), c.fur)
	var on := func(a: float, y: float) -> Vector3: return fig.on_body(a, y, 0.006)
	var paint := func(a: float, y: float, w: float, h: float, color: Color, shape := Soft.OVAL, turn := 0.0) -> void:
		k.stamp(on, Vector2(a, y), Vector2(w, h), color, Figure.MIDDLE, shape, turn)

	if woolly and not wear.has("top"):
		paint.call(PI, 0.4, 1.9, 0.25, c.fur)
		for i in 30:
			var a := i * 2.4
			var y := 0.2 + 0.4 * (i / 29.0)
			if wear.has("bottom") and y < 0.36:
				continue
			k.ball(fig.body_at(a, y, 0.0), Vector3.ONE * (0.085 + 0.012 * (i % 3)), c.fur.darkened(0.03 * (i % 2)), Basis.IDENTITY, 5)
	elif look.animal == "dragon" and pattern == "belly":
		for i in 5:
			paint.call(0.0, 0.185 + i * 0.085, 0.62 - 0.05 * absf(i - 1.5), 0.037, c.mark)
	elif pattern not in ["plain", "points", "hood"] and look.animal != "human":
		k.stamp(func(a: float, y: float) -> Vector3: return fig.on_body(a, y, 0.006, true), Vector2(0.0, 0.355), Vector2(0.74, 0.2), light, Figure.MIDDLE)

	var paw := skin
	match pattern:
		"cheeks": paw = dark if look.animal in ["fox", "coyote"] else c.fur.darkened(0.12)
		"socks", "patches": paw = c.mark
		"points": paw = c.mark.lerp(DARK, 0.35) if look.pattern == "own" else c.mark
		"tabby", "tiger": paw = light
		"hood": paint.call(PI, 0.4, 1.5, 0.24, c.mark)
		"heart": paint.call(0.0, 0.4, 0.3, 0.1, c.mark if c.mark != light else c.inner, Soft.HEART)
		"stars":
			for p: Array in [[1.3, 0.3], [-1.5, 0.45], [2.6, 0.38], [-2.4, 0.25], [1.9, 0.52], [3.6, 0.5]]:
				paint.call(p[0], p[1], 0.2, 0.06, c.mark, Soft.STAR, p[0])
	if pattern == "patches":
		paint.call(1.7, 0.44, 0.5, 0.12, c.mark, Soft.BLOTCH)
		paint.call(-2.3, 0.3, 0.6, 0.11, c.mark, Soft.BLOTCH, 1.0)
	if pattern in ["tabby", "tiger"]:
		var stripe: Color = c.fur.darkened(0.2) if pattern == "tabby" else c.fur.lerp(DARK, 0.7)
		for s: float in [-1.0, 1.0]:
			for i in 3:
				paint.call(1.75 * s, 0.24 + i * 0.12, 0.6, 0.032 if pattern == "tiger" else 0.026, stripe, Soft.LENS, 0.0)
		paint.call(PI, 0.4, 0.14, 0.2, stripe, Soft.OVAL)
	if pattern == "spots":
		for i in 18:
			var a := 1.0 + (i % 9) * 0.53
			paint.call(a, 0.2 + 0.1 * (i % 5) + 0.02 * (i / 9), 0.11, 0.032, c.mark)

	# Short arms that end in paws, and feet with beans underneath.
	for i in 2:
		var arm: Soft = kits["arm%d" % i]
		var out := fig.hands[i]
		arm.limb(Vector3.ZERO, out, 0.088, 0.078, skin)
		arm.ball(out * 1.06, Vector3.ONE * 0.086, paw)
		var leg: Soft = kits["leg%d" % i]
		leg.limb(Vector3(0, 0.02, 0), Vector3(0, -0.15, 0), 0.112, 0.1, skin)
		leg.ball(Vector3(0, -0.168, -0.04), Vector3(0.112, 0.082, 0.145), paw)
		if look.animal != "human":
			leg.ball(Vector3(0, -0.235, -0.04), Vector3(0.05, 0.02, 0.05), c.inner, Basis.IDENTITY, 5)
			for x: float in [-0.05, 0.0, 0.05]:
				leg.ball(Vector3(x, -0.228, -0.128 + absf(x) * 0.3), Vector3(0.02, 0.016, 0.022), c.inner, Basis.IDENTITY, 5)
	_tail_of(kits.tail, shape_of(look, "tail"), c, pattern)
	if look.animal == "dragon" and not wear.has("back"):
		for s: float in [-1.0, 1.0]:
			_wing(kits.back, s, c.fur.darkened(0.08), c.inner)


## Wings a dragon is born with: too small to fly, big enough to be proud of.
func _wing(k: Soft, s: float, bone: Color, skin: Color) -> void:
	var root := Vector3(0.07 * s, 0.5, fig.girth(0.5).y - 0.03)
	var tips := [root + Vector3(0.3 * s, 0.26, 0.12), root + Vector3(0.4 * s, 0.06, 0.18), root + Vector3(0.27 * s, -0.1, 0.15)]
	var edge: Array[Vector3] = []
	var foot: Array[Vector3] = []
	var mid: Array[Vector3] = []
	for i in 9:
		var t := i / 8.0 * 2.0
		var n := mini(int(t), 1)
		var f := t - n
		var p: Vector3 = tips[n].lerp(tips[n + 1], f)
		p = p.lerp(root, 0.22 * sin(PI * f))
		edge.append(p)
		mid.append(p.lerp(root, 0.5) + Vector3(0, 0, 0.03))
		foot.append(root)
	k.sheet([foot, mid, edge], func(_i: int, _j: int) -> Color: return skin, root - Vector3(0, 0, 1), false, true)
	for tip: Vector3 in tips:
		k.limb(root, tip, 0.026, 0.012, bone, true, 8)


static func _kept_body(figure: Figure) -> Array:
	var key := "body%.2f" % figure.round
	if not Soft._shapes.has(key):
		var rows: Array = []
		for i in 13:
			var row: Array[Vector3] = []
			var y := lerpf(0.1151, 0.74, (1.0 - cos(PI * i / 12.0)) / 2.0)
			for j in 20:
				row.append(figure.body_at(TAU * j / 20.0, y))
			rows.append(row)
		var k := Soft.new()
		k.sheet(rows, func(_i: int, _j: int) -> Color: return Color.WHITE, Figure.MIDDLE, true, false)
		Soft._shapes[key] = [k.verts, k.norms]
	return Soft._shapes[key]


static func _kept_head(figure: Figure) -> Array:
	var key := "head%s" % figure.skull
	if not Soft._shapes.has(key):
		var rows: Array = []
		for i in 15:
			var row: Array[Vector3] = []
			for j in 24:
				row.append(figure.head_at(TAU * j / 24.0, lerpf(-PI / 2, PI / 2, i / 14.0)))
			rows.append(row)
		var k := Soft.new()
		k.sheet(rows, func(_i: int, _j: int) -> Color: return Color.WHITE, Figure.HEAD, true, false)
		Soft._shapes[key] = [k.verts, k.norms]
	return Soft._shapes[key]


## The light part: bellies and muzzles. Where the markings are dark spots, it's pale fur.
func _light(c: Dictionary) -> Color:
	var pattern := shape_of(look, "pattern")
	if pattern in ["spots", "patches", "points", "stars", "heart", "hood", "mask", "tiger"]:
		return c.fur.lerp(Color("fffaf0"), 0.7)
	return c.mark


# ------------------------------------------------------------------ tails

static func _tail_of(k: Soft, kind: String, c: Dictionary, pattern: String) -> void:
	var fur: Color = c.fur
	var end: Color = c.mark if pattern in ["cheeks", "socks", "patches", "points"] else fur
	var plain := func(_i: int) -> Color: return fur
	match kind:
		"otter": k.chain([Vector3.ZERO, Vector3(0, -0.02, 0.17), Vector3(0, 0.03, 0.33), Vector3(0, 0.12, 0.44)], [0.1, 0.092, 0.07, 0.035], plain)
		"cat": k.chain([Vector3.ZERO, Vector3(0, 0.0, 0.16), Vector3(0.03, 0.1, 0.28), Vector3(0.06, 0.24, 0.31), Vector3(0.04, 0.36, 0.25)], [0.045, 0.047, 0.048, 0.05, 0.05], func(i: int) -> Color: return end if i == 3 and end != fur else (fur.darkened(0.2) if pattern == "tabby" and i % 2 else fur))
		"puppy": k.chain([Vector3(0, 0.03, 0), Vector3(0, 0.14, 0.09), Vector3(0, 0.27, 0.07), Vector3(0, 0.31, -0.03), Vector3(0, 0.23, -0.07)], [0.05, 0.062, 0.066, 0.06, 0.045], func(i: int) -> Color: return end if i >= 2 else fur)
		"fox":
			k.drop_two(Vector3(0, -0.03, 0.02), Vector3(0, 0.36, 0.5), 0.155, 0.15, fur, end if end != fur else c.mark, 0.62, true)
		"wolf":
			k.drop_two(Vector3(0, 0.0, 0.0), Vector3(0, 0.02, 0.5), 0.125, 0.12, fur, end if end != fur else fur.darkened(0.2), 0.68, true)
		"squirrel":
			k.drop(Vector3(0, 0, 0.02), Vector3(0, 0.46, 0.3), 0.15, 0.13, fur, true)
			k.ball(Vector3(0, 0.45, 0.38), Vector3(0.13, 0.13, 0.12), end if end != fur else fur.lightened(0.15))
		"bunny":
			k.ball(Vector3(0, 0.0, 0.06), Vector3.ONE * 0.11, c.mark if pattern != "plain" else fur)
		"lion":
			k.chain([Vector3.ZERO, Vector3(0, -0.02, 0.15), Vector3(0.03, 0.06, 0.28), Vector3(0.05, 0.2, 0.33)], [0.042, 0.038, 0.036, 0.034], plain)
			k.drop(Vector3(0.05, 0.16, 0.33), Vector3(0.055, 0.4, 0.31), 0.085, 0.085, c.hair_color, true)
		"ringed": k.chain([Vector3.ZERO, Vector3(0, -0.01, 0.13), Vector3(0.02, 0.05, 0.24), Vector3(0.04, 0.16, 0.3), Vector3(0.06, 0.28, 0.31), Vector3(0.06, 0.38, 0.26)], [0.05, 0.05, 0.05, 0.052, 0.053, 0.05], func(i: int) -> Color: return c.mark if i in [1, 3] else fur)
		"dragon":
			var way := [Vector3(0, 0, -0.04), Vector3(0, -0.05, 0.16), Vector3(0, -0.02, 0.33), Vector3(0, 0.08, 0.46)]
			k.chain(way, [0.125, 0.1, 0.07, 0.04], plain)
			for i in 3:
				var p: Vector3 = way[i].lerp(way[i + 1], 0.5)
				k.drop(p + Vector3(0, 0.07 - i * 0.012, 0), p + Vector3(0, 0.17 - i * 0.02, 0.03), 0.04, 0.03, c.horn_color, false, Vector3.RIGHT)
			k.heart(Vector3(0, 0.17, 0.5), 0.1, c.horn_color, Basis(Vector3.RIGHT, PI - 0.5))


# ------------------------------------------------------------------ the head

func _head(kits: Dictionary, c: Dictionary) -> void:
	var k: Soft = kits.face
	var animal: String = look.animal
	var pattern := shape_of(look, "pattern")
	var skin: Color = c.mark if animal == "sheep" else c.fur
	var light := _light(c)
	k.add(_kept_head(fig), Transform3D.IDENTITY, skin)
	_paint_head(k, pattern, c, light)

	# The muzzle, and where nose and mouth go.
	var puff := Vector3(0.15, 0.095, 0.075)
	var down := -0.34
	var twin := false
	var muzzle := light
	match animal:
		"cat", "rabbit", "lion", "cheetah":
			twin = true
			puff = Vector3(0.082, 0.065, 0.06) * (1.15 if animal == "lion" else 1.0)
		"dog": puff = Vector3(0.15, 0.11, 0.115)
		"fox", "coyote": puff = Vector3(0.135, 0.09, 0.14)
		"wolf": puff = Vector3(0.15, 0.1, 0.14)
		"sheep":
			puff = Vector3(0.125, 0.08, 0.055)
			muzzle = c.mark.lightened(0.25)
		"rhino":
			puff = Vector3(0.22, 0.14, 0.15)
			muzzle = c.fur.lightened(0.12)
		"dragon":
			puff = Vector3(0.18, 0.11, 0.13)
			muzzle = c.fur.lightened(0.2)
	if pattern == "points":
		muzzle = c.mark
	var front := fig.head_at(0, down, -0.02)
	if animal == "human":
		front = fig.head_at(0, down, 0.004)
		k.ball(fig.head_at(0, -0.16, 0.0), Vector3(0.024, 0.019, 0.02), c.fur.darkened(0.08), Basis.IDENTITY, 5)
	elif twin:
		for s: float in [-1.0, 1.0]:
			k.ball(front + Vector3(puff.x * 0.72 * s, 0, 0), puff, muzzle)
		front += Vector3(0, 0, -puff.z * 0.82)
	else:
		k.ball(front, puff, muzzle)
		front += Vector3(0, 0, -puff.z * 0.97)
	match animal:
		"human": pass
		"rhino", "dragon":
			for s: float in [-1.0, 1.0]:
				k.ball(front + Vector3(puff.x * 0.42 * s, puff.y * 0.42, 0.014), Vector3(0.02, 0.016, 0.014), c.nose.darkened(0.2), Basis.IDENTITY, 5)
		_:
			var big := 0.05 if animal in ["dog", "wolf", "lion", "otter"] else 0.037
			k.ball(front + Vector3(0, puff.y * 0.52, 0.006), Vector3(big, big * 0.7, big * 0.62), c.nose, Basis.IDENTITY, 6)
			k.ball(front + Vector3(big * 0.3, puff.y * 0.52 + big * 0.35, -big * 0.4), Vector3(big * 0.28, big * 0.16, big * 0.2), c.nose.lerp(Color.WHITE, 0.6), Basis.IDENTITY, 5)
	var lips := Transform3D(Basis.IDENTITY, front + Vector3(0, -puff.y * 0.18 if animal != "human" else 0.0, 0.006))
	_mouth_of(k, look.mouth, lips, c)
	_mouth.position = lips.origin + Vector3(0, -0.035, 0.002)
	kits.mouth.ball(Vector3.ZERO, Vector3(0.042, 0.042, 0.016), Color("7a2f3f"), Basis.IDENTITY, 6)
	kits.mouth.ball(Vector3(0, -0.016, -0.007), Vector3(0.027, 0.02, 0.012), Color("ff9aa8"), Basis.IDENTITY, 5)
	_mouth.scale = Vector3(1, 0.001, 1)
	_mouth.visible = false

	_cheeks_of(k, look.cheeks, c)
	_eyes_of(kits.eyes, look.eye_style, c.eyes)
	_ears_of(kits, shape_of(look, "ears"), c, pattern)
	_hair_of(k, shape_of(look, "hair"), c)
	_horns_of(k, shape_of(look, "horns"), c.horn_color, 0.08 if shape_of(look, "hair") in ["wool", "curls", "spiky"] else 0.0)


func _paint_head(k: Soft, pattern: String, c: Dictionary, light: Color) -> void:
	var on := func(yaw: float, pitch: float) -> Vector3: return fig.head_at(yaw, pitch, 0.005)
	var paint := func(yaw: float, pitch: float, w: float, h: float, color: Color, shape := Soft.OVAL, turn := 0.0) -> void:
		k.stamp(on, Vector2(yaw, pitch), Vector2(w, h), color, Figure.HEAD, shape, turn)
	match pattern:
		"cheeks":
			paint.call(0.0, -0.62, 0.95, 0.4, light)
			for s: float in [-1.0, 1.0]:
				paint.call(0.5 * s, -0.3, 0.42, 0.3, light, Soft.OVAL, -0.2 * s)
				if look.animal in ["wolf", "coyote"]:
					paint.call(0.34 * s, 0.3, 0.11, 0.065, light, Soft.OVAL, 0.3 * s)
		"socks": paint.call(0.0, 0.3, 0.1, 0.34, light)
		"mask":
			for s: float in [-1.0, 1.0]:
				paint.call(0.46 * s, -0.04, 0.36, 0.21, c.mark, Soft.OVAL, -0.25 * s)
		"points": paint.call(0.0, -0.16, 0.56, 0.42, c.mark)
		"patches":
			paint.call(0.46, 0.04, 0.33, 0.32, c.mark, Soft.BLOTCH)
			paint.call(-2.0, 0.35, 0.6, 0.4, c.mark, Soft.BLOTCH)
		"tabby", "tiger":
			var stripe: Color = c.fur.darkened(0.2) if pattern == "tabby" else c.fur.lerp(DARK, 0.7)
			for x: float in [-0.2, 0.0, 0.2]:
				paint.call(x, 0.62 - absf(x) * 0.3, 0.045, 0.2 - absf(x) * 0.3, stripe)
			for s: float in [-1.0, 1.0]:
				for i in 2:
					paint.call(1.25 * s, -0.08 - i * 0.22, 0.28, 0.05, stripe, Soft.LENS, 0.15 * s)
		"spots":
			for s: float in [-1.0, 1.0]:
				for p: Array in [[0.16, 0.66], [0.5, 0.56], [0.85, 0.4], [1.2, 0.18], [1.5, 0.5], [1.75, 0.0], [1.3, -0.22], [2.2, 0.3], [2.6, -0.1], [2.5, 0.65]]:
					paint.call(p[0] * s, p[1], 0.07 / cos(p[1]), 0.062, c.mark)
				if look.animal == "cheetah":
					# The lines that run down from its eyes.
					paint.call(0.27 * s, -0.22, 0.028, 0.14, c.mark, Soft.OVAL, 0.1 * s)
		"blaze": paint.call(0.0, 0.2, 0.13, 0.62, light)
		"hood": cap(k, fig, func(yaw: float) -> float: return 0.36 + 0.14 * cos(yaw * 2.0) - 0.8 * smoothstep(1.0, 2.2, absf(yaw)), 0.006, c.mark)
		"heart": paint.call(0.0, 0.46, 0.13, 0.12, c.mark if c.mark != light else c.inner, Soft.HEART)
		"stars":
			for p: Array in [[0.0, 0.55], [0.9, 0.35], [-1.1, 0.15], [1.7, 0.1], [-1.9, 0.5]]:
				paint.call(p[0], p[1], 0.12, 0.12, c.mark, Soft.STAR)


## The top of the head down to a line that can be different all around.
static func cap(k: Soft, figure: Figure, low: Callable, out: float, color: Color, steps := 7, sides := 28, two := false) -> void:
	var rows: Array = []
	for i in steps + 1:
		var row: Array[Vector3] = []
		for j in sides:
			var yaw := wrapf(TAU * j / sides, -PI, PI)
			row.append(figure.head_at(yaw, lerpf(PI / 2 - 0.001, low.call(yaw), pow(float(i) / steps, 0.85)), out))
		rows.append(row)
	k.sheet(rows, func(_i: int, _j: int) -> Color: return color, Figure.HEAD, true, two)


static func _disc(k: Soft, t: Transform3D, x: float, y: float, rx: float, ry: float, out: float, c: Color, thick := 0.012, tilt := 0.0, fine := 7) -> void:
	k.ball(t * Vector3(x, y, -out), Vector3(rx, ry, thick), c, t.basis * Basis(Vector3.BACK, tilt), fine)


func _eyes_of(k: Soft, style: String, iris: Color) -> void:
	var wide := 0.5 if look.animal == "rhino" else 0.42
	var pitch := -0.04
	var white := MeshKit.glow(Color.WHITE, 0.25)
	_eye_line = fig.head_at(wide, pitch).y
	for s: float in [-1.0, 1.0]:
		var t := fig.on_head(wide * s, pitch, 0.002)
		var kind := style
		if style == "wink":
			kind = "happy" if s > 0.0 else "button"
		var shine := func(size: float) -> void:
			_disc(k, t, 0.018 * size, 0.03 * size, 0.02 * size, 0.024 * size, 0.016, white, 0.008, 0.0, 5)
			_disc(k, t, -0.02 * size, -0.03 * size, 0.01 * size, 0.011 * size, 0.017, white, 0.006, 0.0, 5)
		match kind:
			"button", "lashes", "grumpy", "worried":
				_disc(k, t, 0, 0, 0.056, 0.074, 0.0, DARK, 0.02)
				_disc(k, t, 0, -0.03, 0.04, 0.036, 0.008, iris.lerp(DARK, 0.25), 0.014)
				shine.call(1.0)
				if kind == "lashes":
					for i in 3:
						var a := 0.35 + i * 0.42
						var from := t * Vector3(-cos(a) * 0.05 * s, sin(a) * 0.066, -0.01)
						k.limb(from, t * Vector3(-cos(a) * 0.088 * s, sin(a) * 0.1 + 0.004, -0.014), 0.009, 0.005, DARK, true, 5)
				elif kind != "button":
					var tilt := 0.03 * s * (1.0 if kind == "grumpy" else -1.0)
					k.limb(t * Vector3(0.07, 0.073 + tilt, -0.02), t * Vector3(-0.07, 0.073 - tilt, -0.02), 0.016, 0.016, DARK, true, 6)
			"sparkly", "big":
				var big := 1.28 if kind == "big" else 1.12
				_disc(k, t, 0, 0, 0.062 * big, 0.08 * big, 0.0, DARK, 0.02)
				_disc(k, t, 0, -0.018 * big, 0.051 * big, 0.056 * big, 0.007, iris, 0.015)
				_disc(k, t, 0, 0.012 * big, 0.034 * big, 0.04 * big, 0.012, DARK, 0.013)
				_disc(k, t, 0, -0.05 * big, 0.026 * big, 0.016 * big, 0.016, iris.lightened(0.55), 0.008, 0.0, 5)
				shine.call(1.25 * big)
			"dots":
				_disc(k, t, 0, 0, 0.034, 0.038, 0.0, DARK, 0.02)
				_disc(k, t, 0.011, 0.013, 0.01, 0.011, 0.014, white, 0.008, 0.0, 5)
			"sleepy":
				_disc(k, t, 0, -0.012, 0.056, 0.046, 0.0, DARK, 0.02)
				_disc(k, t, 0.016, -0.012, 0.014, 0.014, 0.017, white, 0.006, 0.0, 5)
				k.limb(t * Vector3(-0.066, 0.016, -0.012), t * Vector3(0.066, 0.016, -0.012), 0.013, 0.013, DARK, true, 6)
			"happy":
				k.arc(t * Transform3D(Basis.IDENTITY, Vector3(0, -0.02, -0.008)), Vector2(0.056, 0.055), 0.12, PI - 0.12, 0.013, DARK)
			"slit":
				_disc(k, t, 0, 0, 0.062, 0.076, 0.0, DARK, 0.02)
				_disc(k, t, 0, 0, 0.052, 0.065, 0.007, iris.lightened(0.1), 0.016)
				_disc(k, t, 0, 0, 0.015, 0.054, 0.014, DARK, 0.014)
				shine.call(1.0)
			"stars":
				_disc(k, t, 0, 0, 0.064, 0.08, 0.0, DARK, 0.02)
				k.star(t * Vector3(0, 0, -0.022), 0.046, MeshKit.glow(iris.lightened(0.45), 0.25), t.basis)
			"hearts":
				k.heart(t * Vector3(0, 0, -0.004), 0.086, iris if iris.s > 0.3 else Color("ff6f91"), t.basis)
				_disc(k, t, 0.03, 0.032, 0.013, 0.013, 0.034, white, 0.008, 0.0, 5)
			"googly":
				_disc(k, t, 0, 0, 0.074, 0.078, 0.004, Color("fffdf8"), 0.03)
				_disc(k, t, 0.02, -0.018 * s, 0.032, 0.034, 0.03, DARK, 0.012)
				_disc(k, t, 0.03, -0.018 * s + 0.012, 0.009, 0.009, 0.041, white, 0.006, 0.0, 5)


func _mouth_of(k: Soft, style: String, t: Transform3D, c: Dictionary) -> void:
	var line := DARK.lerp(c.nose, 0.15)
	var red := Color("7a2f3f")
	var pink := Color("ff9aa8")
	var w := func() -> void:
		for s: float in [-1.0, 1.0]:
			k.arc(t * Transform3D(Basis.IDENTITY, Vector3(0.03 * s, 0.004, 0.004)), Vector2(0.03, 0.028), PI, TAU, 0.0085, line, 5)
	match style:
		"cat": w.call()
		"smile": k.arc(t * Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0.004)), Vector2(0.052, 0.046), PI * 1.08, PI * 1.92, 0.0085, line)
		"open":
			k.ball(t * Vector3(0, -0.026, 0.004), Vector3(0.046, 0.044, 0.018), red, Basis.IDENTITY, 6)
			k.ball(t * Vector3(0, -0.044, -0.004), Vector3(0.03, 0.02, 0.014), pink, Basis.IDENTITY, 5)
			k.limb(t * Vector3(-0.052, 0.006, 0.0), t * Vector3(0.052, 0.006, 0.0), 0.0085, 0.0085, line, true, 5)
		"tongue":
			k.ball(t * Vector3(0, -0.036, 0.0), Vector3(0.027, 0.036, 0.014), pink, Basis.IDENTITY, 6)
			w.call()
		"fang":
			k.drop(t * Vector3(0.036, -0.004, -0.004), t * Vector3(0.036, -0.042, -0.004), 0.013, 0.01, Color("fffaf0"))
			w.call()
		"teeth":
			for s: float in [-1.0, 1.0]:
				k.ball(t * Vector3(0.0135 * s, -0.036, -0.002), Vector3(0.0135, 0.02, 0.01), Color("fffaf0"), Basis.IDENTITY, 5)
			w.call()
		"oh": k.ball(t * Vector3(0, -0.018, 0.0), Vector3(0.022, 0.026, 0.014), red, Basis.IDENTITY, 6)
		"flat": k.limb(t * Vector3(-0.034, -0.012, 0.0), t * Vector3(0.034, -0.006, 0.0), 0.0085, 0.0085, line, true, 5)
		"grin":
			k.ball(t * Vector3(0, -0.02, 0.006), Vector3(0.066, 0.034, 0.018), Color("fffaf0"), Basis.IDENTITY, 6)
			k.arc(t * Transform3D(Basis.IDENTITY, Vector3(0, -0.018, 0.0)), Vector2(0.066, 0.036), PI * 0.96, TAU * 1.02, 0.0085, line)
			k.limb(t * Vector3(-0.066, -0.008, 0.0), t * Vector3(0.066, -0.008, 0.0), 0.0085, 0.0085, line, true, 5)


func _cheeks_of(k: Soft, kind: String, _c: Dictionary) -> void:
	for s: float in [-1.0, 1.0]:
		var t := fig.on_head(0.66 * s, -0.33, 0.004)
		match kind:
			"blush", "both":
				_disc(k, t, 0, 0, 0.055, 0.034, 0.0, Color("ff9fae"), 0.008)
			"freckles":
				for p: Array in [[-0.035, 0.012], [0.0, -0.012], [0.035, 0.014]]:
					_disc(k, t, p[0], p[1], 0.011, 0.011, 0.0, Color("b5683f"), 0.008, 0.0, 5)
			"hearts": k.heart(t * Vector3(0, 0, 0), 0.05, Color("ff7f9a"), t.basis)
			"stars": k.star(t * Vector3(0, 0, 0), 0.062, Color("ffd25e"), t.basis)
			"plaster":
				if s > 0.0:
					_disc(k, t, 0, 0.0, 0.062, 0.022, 0.0, Color("f3cfa0"), 0.012, 0.4)
					_disc(k, t, 0, 0.0, 0.02, 0.019, 0.005, Color("e0b07c"), 0.012, 0.4, 5)
			"paint":
				for i in 2:
					_disc(k, t, 0, 0.018 - 0.036 * i, 0.055, 0.011, 0.0, [Color("5a9bd4"), Color("e2604f")][i], 0.01, -0.12 * s)
		if kind in ["whiskers", "both"]:
			for i in 2:
				var from := fig.head_at(0.62 * s, -0.36 - 0.13 * i, 0.0)
				k.limb(from, from + Vector3(0.17 * s, 0.03 - 0.045 * i, -0.02), 0.006, 0.003, Color("fffaf0") if look.animal != "rabbit" else Color("d9b98c"), false, 5)


# ------------------------------------------------------------------ ears

## Each ear hangs on its own so it can twitch and bounce.
func _ears_of(kits: Dictionary, kind: String, c: Dictionary, pattern: String) -> void:
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var k: Soft = kits["ear%d" % i]
		var skin: Color = c.mark if look.animal == "sheep" else c.fur
		if pattern == "points" or (pattern == "patches" and (kind == "floppy" or s < 0.0)) or pattern == "hood":
			skin = c.mark
		var inner: Color = c.inner
		var root := Vector3(0.23 * s, 0.6, 0.0)
		# Foot, how far it leans out, length, width.
		var ear := func(lean: float, long: float, wide: float, blunt := false, deep := 0.06) -> void:
			var up := Vector3(sin(lean) * s, cos(lean), 0)
			k.drop(-up * 0.06, up * long, wide, deep, skin, blunt)
			k.drop(-up * 0.02 + Vector3(0, 0, -deep * 0.5), up * long * 0.8 + Vector3(0, 0, -deep * 0.42), wide * 0.6, deep * 0.62, inner, blunt)
		match kind:
			"cat": ear.call(0.38, 0.25, 0.135)
			"fox":
				root = Vector3(0.235 * s, 0.58, 0.0)
				ear.call(0.4, 0.37, 0.15)
				if look.animal == "fox":
					var up := Vector3(sin(0.4) * s, cos(0.4), 0)
					k.drop(up * 0.22 - Vector3(0, 0, 0.004), up * 0.375, 0.055, 0.05, c.fur.lerp(DARK, 0.65))
			"wolf": ear.call(0.3, 0.29, 0.12)
			"round", "mouse":
				var r := 0.095 if kind == "round" else 0.175
				root = Vector3((0.3 if kind == "round" else 0.36) * s, 0.585 if kind == "round" else 0.62, 0.02)
				k.ball(Vector3.ZERO, Vector3(r, r, r * 0.5), skin)
				k.ball(Vector3(-0.01 * s, -r * 0.08, -r * 0.28), Vector3(r * 0.66, r * 0.66, r * 0.32), inner)
			"rabbit":
				root = Vector3(0.14 * s, 0.62, 0.02)
				ear.call(0.16, 0.46, 0.085, true)
			"half":
				root = Vector3(0.15 * s, 0.62, 0.02)
				if s < 0.0:
					ear.call(0.16, 0.46, 0.085, true)
				else:
					k.limb(Vector3(0, -0.05, 0), Vector3(0.04, 0.2, 0), 0.06, 0.075, skin)
					k.drop(Vector3(0.03, 0.22, 0), Vector3(0.26, 0.1, -0.04), 0.08, 0.05, skin, true)
			"lop":
				root = Vector3(0.22 * s, 0.63, 0.02)
				k.ball(Vector3(0.05 * s, 0, 0), Vector3(0.1, 0.07, 0.07), skin)
				k.drop(Vector3(0.1 * s, 0.03, 0), Vector3(0.27 * s, -0.4, -0.02), 0.1, 0.06, skin, true)
				k.drop(Vector3(0.12 * s, -0.04, -0.03), Vector3(0.262 * s, -0.34, -0.05), 0.06, 0.035, inner, true)
			"floppy":
				root = Vector3(0.27 * s, 0.58, 0.0)
				k.ball(Vector3(0.02 * s, 0.0, 0), Vector3(0.09, 0.06, 0.075), skin)
				k.drop(Vector3(0.06 * s, 0.03, 0), Vector3(0.23 * s, -0.27, -0.03), 0.105, 0.05, skin, true)
			"fold":
				k.drop(Vector3(0, -0.05, 0.02), Vector3(0.05 * s, 0.11, -0.01), 0.12, 0.06, skin)
				k.drop(Vector3(0.03 * s, 0.07, -0.02), Vector3(0.03 * s, -0.04, -0.11), 0.095, 0.035, skin.darkened(0.06))
			"side":
				root = Vector3(0.36 * s, 0.4, 0.0)
				k.drop(Vector3(-0.03 * s, 0.02, 0), Vector3(0.25 * s, -0.07, -0.03), 0.085, 0.05, skin, true)
				k.drop(Vector3(0.02 * s, 0.0, -0.025), Vector3(0.21 * s, -0.06, -0.055), 0.05, 0.03, inner, true)
			"small":
				root = Vector3(0.26 * s, 0.58, 0.02)
				ear.call(0.45, 0.17, 0.07, true, 0.05)
			"fins":
				root = Vector3(0.37 * s, 0.42, 0.02)
				for j in 3:
					var a := 0.75 + j * 0.42
					k.drop(Vector3.ZERO, Vector3(sin(a) * s, cos(a), 0.3) * (0.23 - 0.03 * absf(j - 1)), 0.05, 0.028, inner if j == 1 else skin.darkened(0.06), false)
			"human":
				root = Vector3(0.405 * s, 0.3, 0.0)
				k.ball(Vector3.ZERO, Vector3(0.04, 0.06, 0.04), skin.darkened(0.04))
			"elf":
				root = Vector3(0.39 * s, 0.32, 0.0)
				ear.call(1.25, 0.23, 0.06, false, 0.035)
		_ears[i].position = root
		# Small ears fit inside a diving helmet, long ones stick out of it on purpose.
		var hat: Array = look.get("wear", {}).get("hat", ["", 0])
		_ears[i].scale = Vector3.ONE * (0.62 if hat[0] == "diving_helmet" and kind in ["small", "fold", "round", "human"] else 1.0)


# ------------------------------------------------------------------ hair and horns

func _hair_of(k: Soft, kind: String, c: Dictionary) -> void:
	var hair: Color = c.hair_color
	var fringe := func(from := -1.0, n := 8, long := 0.34) -> void:
		for i in n:
			var yaw := from + (i + 0.5) * (-2.0 * from) / n
			var foot := fig.head_at(yaw * 0.75, 0.86, 0.02)
			var tip := fig.head_at(yaw + 0.06, 0.86 - long - 0.16 - 0.05 * (i % 2) - absf(yaw) * 0.28, 0.026)
			k.drop(foot, tip, 0.085, 0.045, hair.darkened(0.05 * (i % 2)), true, (fig.head_at(yaw, 0.5) - Figure.HEAD).normalized())
	var shell := func(front: float, back: float) -> void:
		cap(k, fig, func(yaw: float) -> float: return lerpf(back, front, smoothstep(0.2, 0.8, cos(yaw))) + 0.05 * sin(yaw * 14.0), 0.035, hair, 7, 42, true)
	var locks := func(long: float) -> void:
		for s: float in [-1.0, 1.0]:
			k.drop(fig.head_at(1.2 * s, 0.6, 0.0), fig.head_at(1.24 * s, 0.0, 0.03) + Vector3(0, -long, -0.01), 0.1, 0.055, hair.darkened(0.04), true, Vector3(s, 0, -0.6).normalized())
	match kind:
		"tuft":
			for i in 3:
				k.drop(Vector3(0.03 * (i - 1), 0.66, -0.1), Vector3(0.1 * (i - 1), 0.83 - 0.03 * absf(i - 1), -0.17), 0.05, 0.045, hair, true)
		"fringe": fringe.call()
		"bob":
			shell.call(0.72, -0.5)
			fringe.call()
			locks.call(0.2)
		"long":
			shell.call(0.72, -0.5)
			fringe.call()
			locks.call(0.34)
			for i in 5:
				var yaw := PI + (i - 2) * 0.42
				var p := fig.head_at(yaw, -0.1, 0.0)
				k.drop(p + Vector3(0, 0.1, 0), p + Vector3(0, -0.58 + 0.05 * absf(i - 2), 0.02), 0.12, 0.07, hair.darkened(0.04 * (i % 2)), true, Vector3(sin(yaw), 0, -cos(yaw)))
		"ponytail":
			shell.call(0.74, -0.25)
			fringe.call()
			k.ring(Vector3(0, 0.6, 0.3), Vector2(0.06, 0.06), 0.03, c.inner, Basis(Vector3.RIGHT, 0.9))
			k.drop(Vector3(0, 0.6, 0.28), Vector3(0.03, 0.1, 0.62), 0.13, 0.12, hair, true)
		"twin":
			shell.call(0.74, -0.3)
			fringe.call()
			for s: float in [-1.0, 1.0]:
				k.ring(Vector3(0.36 * s, 0.58, 0.08), Vector2(0.05, 0.05), 0.026, c.inner, Basis(Vector3.BACK, 0.9 * s))
				k.drop(Vector3(0.36 * s, 0.6, 0.08), Vector3(0.6 * s, -0.02, 0.1), 0.115, 0.1, hair, true)
		"braid":
			shell.call(0.74, -0.35)
			fringe.call()
			for i in 5:
				k.ball(Vector3(0.0, 0.14 - i * 0.095, 0.4 - 0.012 * i * i), Vector3(0.082 - 0.008 * i, 0.066, 0.07 - 0.007 * i), hair.darkened(0.06 * (i % 2)), Basis(Vector3.BACK, 0.5 if i % 2 else -0.5), 6)
			k.bow(Vector3(0, -0.34, 0.24), 0.07, c.inner, Basis(Vector3.UP, PI))
		"buns":
			shell.call(0.74, -0.3)
			fringe.call()
			for s: float in [-1.0, 1.0]:
				k.ball(Vector3(0.23 * s, 0.73, 0.04), Vector3(0.125, 0.115, 0.12), hair)
		"curls", "wool":
			# Under the balls, or bare skin shows between them from behind. Its edge at the side runs
			# down where the row of balls below hides it.
			cap(k, fig, func(yaw: float) -> float: return lerpf(-0.36, 0.72, smoothstep(0.17, 0.42, cos(yaw))), 0.03, hair, 7, 42, true)
			for s: float in [-1.0, 1.0]:
				for i in 6:
					var down := i / 5.0
					k.ball(fig.head_at(lerpf(0.98, 1.34, sqrt(down)) * s, lerpf(0.62, -0.36, down), 0.012), Vector3.ONE * (0.094 - 0.010 * (i % 2)), hair.darkened(0.03 * (i % 2)), Basis.IDENTITY, 5)
			var n := 34
			for i in n:
				var t := (i + 0.5) / n
				var pitch := asin(1.0 - t * 1.35)
				var yaw := wrapf(i * 2.4, -PI, PI)
				if pitch < 0.62 and absf(yaw) < 1.15:
					continue
				var r := 0.092 + 0.014 * (i % 3)
				k.ball(fig.head_at(yaw, pitch, 0.02), Vector3.ONE * r, hair.darkened(0.03 * (i % 2)), Basis.IDENTITY, 5)
			for i in 4:
				k.ball(fig.head_at(-0.48 + 0.32 * i, 0.76 - 0.05 * (i % 2), 0.02), Vector3.ONE * 0.09, hair, Basis.IDENTITY, 5)
		"spiky":
			cap(k, fig, func(yaw: float) -> float: return lerpf(-0.1, 0.72, smoothstep(-0.15, 0.65, cos(yaw))), 0.03, hair, 6, 28, true)
			for i in 17:
				var yaw := i * 2.4
				var pitch := 1.45 - i * 0.075
				if absf(wrapf(yaw, -PI, PI)) < 0.9 and pitch < 0.75:
					continue
				var foot := fig.head_at(yaw, pitch, -0.01)
				k.drop(foot, foot + (foot - Figure.HEAD).normalized() * 0.2 + Vector3(0, 0.07, 0.03), 0.075, 0.075, hair.darkened(0.04 * (i % 2)))
		"mohawk":
			for i in 7:
				var a := -0.55 + i * 0.42
				var foot := Figure.HEAD + Vector3(0, cos(a) * fig.skull.y, sin(a) * fig.skull.z) * 0.95
				k.drop(foot, foot + Vector3(0, cos(a), sin(a) + 0.25) * (0.24 - 0.02 * absf(i - 2)), 0.05, 0.085, hair.lightened(0.06 * (i % 2)), true, Vector3.RIGHT)
		"mane":
			# Like the petals of a sunflower, two rows.
			for ring in 2:
				var n := 15 + ring
				for i in n:
					var a := TAU * (i + 0.5 * ring) / n
					var d := Vector3(sin(a), cos(a), 0)
					var foot := Figure.HEAD + d * Vector3(0.33, 0.28, 0) + Vector3(0, 0, -0.04 + 0.12 * ring)
					k.drop(foot, foot + d * (0.25 + 0.03 * ring) + Vector3(0, 0, 0.1), 0.095, 0.07, hair.darkened(0.07 * ring + 0.04 * (i % 2)), true)


## `lift` moves them out of thick hair.
func _horns_of(k: Soft, kind: String, c: Color, lift: float) -> void:
	for s: float in [-1.0, 1.0]:
		match kind:
			"small": k.drop(Vector3(0.16 * s, 0.64 + lift, -0.08), Vector3(0.2 * s, 0.8 + lift, -0.1), 0.05, 0.05, c)
			"dragon":
				k.limb(Vector3(0.14 * s, 0.63, 0.04), Vector3(0.2 * s, 0.77, 0.1), 0.05, 0.04, c)
				k.drop(Vector3(0.195 * s, 0.74, 0.09), Vector3(0.21 * s, 0.94, 0.07), 0.042, 0.042, c)
			"ram":
				var points: Array = []
				var radii: Array = []
				for i in 9:
					var a := -0.4 + i * 0.6
					var r := 0.14 - i * 0.009
					points.append(Vector3((0.3 + lift + i * 0.016) * s, 0.5 + cos(a) * r, 0.08 + sin(a) * r))
					radii.append(0.06 - i * 0.0055)
				k.chain(points, radii, func(i: int) -> Color: return c.darkened(0.07 * (i % 2)))
			"antlers":
				var top := Vector3(0.27 * s, 0.92, 0.05)
				k.chain([Vector3(0.14 * s, 0.64, 0.0), Vector3(0.2 * s, 0.78, 0.04), top], [0.034, 0.03, 0.022], func(_i: int) -> Color: return c)
				k.limb(Vector3(0.2 * s, 0.78, 0.04), Vector3(0.33 * s, 0.82, -0.03), 0.026, 0.02, c)
				k.limb(Vector3(0.24 * s, 0.86, 0.045), Vector3(0.17 * s, 0.95, 0.0), 0.022, 0.018, c)
			"antennae":
				k.chain([Vector3(0.09 * s, 0.68, -0.08), Vector3(0.12 * s, 0.84, -0.12), Vector3(0.19 * s, 0.94, -0.18)], [0.014, 0.012, 0.011], func(_i: int) -> Color: return DARK)
				k.ball(Vector3(0.2 * s, 0.95, -0.19), Vector3.ONE * 0.042, MeshKit.glow(c, 0.3), Basis.IDENTITY, 6)
	match kind:
		"unicorn":
			var foot := fig.head_at(0, 0.95, -0.02)
			k.drop(foot, foot + Vector3(0, 0.3, -0.13), 0.055, 0.055, MeshKit.glow(c, 0.15))
			for i in 3:
				k.ring(foot + Vector3(0, 0.3, -0.13) * (0.3 + 0.2 * i), Vector2.ONE * (0.05 - 0.011 * i), 0.009, c.darkened(0.15), Basis(Vector3.RIGHT, -0.4) * Basis(Vector3.BACK, 0.3))
		"nose":
			var snout := fig.head_at(0, -0.16, 0.06)
			k.drop(snout, snout + Vector3(0, 0.19, -0.11), 0.062, 0.062, c)
			k.drop(snout + Vector3(0, 0.13, 0.04), snout + Vector3(0, 0.225, 0.015), 0.038, 0.038, c.darkened(0.05))
		"halo": k.ring(Vector3(0, 0.88, 0.02), Vector2(0.2, 0.2), 0.026, MeshKit.glow(Color("ffe28a"), 0.6), Basis(Vector3.RIGHT, -0.12))


# ------------------------------------------------------------------ alive

func _process(delta: float) -> void:
	if world_animation:
		_clock = Clock.now + animation_offset
		_t = _clock * (4.0 + pace * 2.2)
	else:
		_t += delta * (4.0 + pace * 2.2)
		_clock += delta
	var k := 1.0 - exp(-8.0 * delta)
	var going := clampf(pace / 4.0, 0.0, 1.0)
	var lean := -0.92 if riding else (-1.15 if swimming else (1.5 if asleep else (LEAN if seen == Seen.INSIDE else 0.0)))
	if floating:
		lean = 0.22 + recline * 0.69 + sin(Clock.now * 1.9) * 0.06
	_body.rotation.x = lerp_angle(_body.rotation.x, lean, k)
	var still := not swimming and not riding and not asleep and not sitting and not floating
	_body.position.y = lerpf(_body.position.y, 0.04 if riding else (0.5 if swimming else (absf(sin(_t)) * 0.07 * going if still else 0.0)), 1.0 - exp(-12.0 * delta))
	if floating:
		_body.position.y = 0.49 - recline * 0.21 + sin(Clock.now * 1.9) * 0.037
	var room := clampf(fig.girth(0.41).y * SCALE - backrest, 0.0, 0.24) if sitting and backrest < INF else 0.0
	if sitting and hooded:
		room = maxf(room, minf(ClosePose.hood(self), 0.32))        # a wide hat comes out in front, not through the shell
	if room > 0.0 or _slid > 0.0:
		_slid = lerpf(_slid, room, 1.0 - exp(-12.0 * delta)) if absf(_slid - room) > 0.001 else room
		_body.position.z = -_slid
	# Short legs waddle.
	_body.rotation.z = lerpf(_body.rotation.z, sin(_t) * 0.085 * going if still else 0.0, k)
	var breath := sin(_clock * (1.3 if asleep else 2.1)) * (0.02 if asleep else 0.011)
	_body.scale = Vector3(1.0 + breath * 0.6, 1.0 + breath, 1.0 + breath * 0.6) * SCALE
	var swing := 0.6 if swimming else 0.8 * going
	var flat := 0.25 - LEAN if seen == Seen.INSIDE else 0.0
	_legs[0].rotation.x = 1.45 + flat if sitting or riding else sin(_t) * swing + flat
	_legs[1].rotation.x = 1.45 + flat if sitting or riding else -sin(_t) * swing + flat
	for i in 2:
		_legs[i].rotation.y = lerpf(_legs[i].rotation.y, (0.22 if i == 0 else -0.22) if sitting else 0.0, k)
	_arms[0].rotation.x = -sin(_t) * swing * 0.9 + sin(_clock * 2.1) * 0.03 - wave.x * 1.68
	_arms[0].rotation.z = wave.y
	_arms[1].rotation.x = sin(_t) * swing * 0.12 - working
	if gripping:
		_arms[0].rotation.x = -0.95
		_arms[1].rotation.x = -0.95
	if holding > 0.0:
		_arms[0].rotation.x = holding
		_arms[1].rotation.x = holding
	var folded := Vector3(0.84, 1.0, 0.72) if asleep else (Vector3(0.8, 1.0, 0.72) if swimming or riding else Vector3.ONE)
	if sitting and look.wear.get("bottom", [""])[0] == "long_skirt":
		folded.y = 0.5                       # gathered up in the lap, or it hangs down through the seat
	_skirt.scale = _skirt.scale.lerp(folded, 1.0 - exp(-6.0 * delta))
	_skirt.position.y = 0.37 * (1.0 - _skirt.scale.y)       # it hangs from the waist
	var wag: float = 0.65 if look.animal == "dog" else 0.35
	_tail.rotation.y = sin(_t * 0.6) * wag
	_tail.rotation.x = sin(_clock * 1.1) * 0.08
	var folded_ears: float = snug.get("ears", 0.0)
	if snug:
		_tail.rotation *= 0.25
	# Ears follow the bounce a little late, and twitch now and then.
	_bounce = absf(sin(_t)) * going
	_lag = lerpf(_lag, _bounce, 1.0 - exp(-9.0 * delta))
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var twitch := maxf(0.0, sin(_clock * 0.9 + i * 2.0) - 0.96) * 9.0 * sin(_clock * 34.0)
		_ears[i].rotation.z = -s * ((_lag - _bounce) * 0.3 + twitch * (0.35 if snug.is_empty() else 0.12)) + sin(_clock * 1.4 + i) * 0.02
		_ears[i].rotation.x = (_bounce - _lag) * 0.35 + folded_ears
		if blown > 0.0:
			var flap := blown * (1.0 + 0.07 * sin(_clock * 37.0 + i * 1.7) + 0.05 * sin(_clock * 23.0 + i))
			_ears[i].rotation.x -= 1.15 * flap * blown_way.y
			_ears[i].rotation.z += 0.75 * flap * blown_way.x
	if blown > 0.0:
		_tail.rotation.x -= blown * (0.35 + 0.10 * sin(_clock * 19.0)) * blown_way.y
	if world_animation:
		_blink = fposmod(_clock, 3.5 + fposmod(animation_offset, 1.7)) - 0.14
	else:
		_blink -= delta
		if _blink < -0.14:
			_blink = randf_range(1.6, 5.5) if randf() > 0.2 else 0.12
	var open := 0.08 if asleep or dozing else (1.0 if _blink > 0.0 else maxf(0.08, absf(_blink + 0.07) / 0.07))
	_eyes.scale.y = open
	_eyes.position.y = _eye_line * (1.0 - open)
	_mouth.visible = talking > 0.05
	if _mouth.visible:
		_mouth.scale = Vector3(0.85 + 0.15 * talking, talking, 1.0)
	if moods != null:
		moods.play(self, delta)
