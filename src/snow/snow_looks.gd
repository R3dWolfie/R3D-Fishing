class_name SnowLooks
## Snowballs, big and small, what they turn into, and the tray to slide down on.

const SNOW := Color("f4f8ff")
const DARK := Color("2f2a38")
const CARROT := Color("f08a35")
const TWIG := Color("6f4d38")
const STONE := Color("6d7280")
const WOOD := Color("c98d58")
const WOOD_DARK := Color("9c6539")
const ROPE := Color("efdcb4")
const EARS := ["", "bear", "cat", "rabbit", "dog", "mouse"]
const NAMES := ["snowman", "snow bear", "snow cat", "snow rabbit", "snow dog", "snow mouse"]

static var _kept := {}
static var _skin: ShaderMaterial


static func skin() -> ShaderMaterial:
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://shaders/snow_ball.gdshader")
	return _skin


## Rolled by hand, so nothing is quite round.
static func _lumpy(s: Soft, much: float, seed_: float, from := 0) -> void:
	for i in range(from, s.verts.size()):
		var p := s.verts[i]
		var w := sin(p.x * 9.0 + seed_) * sin(p.y * 8.0 + seed_ * 1.7) + 0.6 * sin(p.z * 13.0 + seed_ * 2.3) * sin(p.x * 11.0 - p.y * 7.0 + seed_)
		s.verts[i] = p + s.norms[i].normalized() * w * much


## One for the paw.
static func handful() -> ArrayMesh:
	if not _kept.has("handful"):
		var s := Soft.new()
		s.ball(Vector3.ZERO, Vector3(0.080, 0.074, 0.080), SNOW, Basis.IDENTITY, 9)
		for i in 5:
			var a := i * 2.4
			var y := 0.045 - 0.022 * i
			s.ball(Vector3(sin(a) * 0.060, y, cos(a) * 0.060), Vector3(0.032, 0.028, 0.032), SNOW, Basis.IDENTITY, 6)
		_lumpy(s, 0.004, 1.0)
		_kept["handful"] = s.commit()
	return _kept["handful"]


## A big one as it's rolled, one metre in radius, its middle at the origin. Blades of grass stick to it.
static func rolled() -> ArrayMesh:
	if not _kept.has("rolled"):
		var s := Soft.new()
		s.ball(Vector3.ZERO, Vector3.ONE, SNOW, Basis.IDENTITY, 16)
		for i in 9:
			var y := 0.86 - 0.215 * i
			var a := i * 2.4
			var r := sqrt(maxf(0.0, 1.0 - y * y))
			s.ball(Vector3(sin(a) * r, y, cos(a) * r) * 0.90, Vector3(0.24, 0.17, 0.24), SNOW, Basis(Quaternion(Vector3.UP, Vector3(sin(a) * r, y, cos(a) * r).normalized())), 8)
		_lumpy(s, 0.022, 2.0)
		for i in 11:
			var a := i * 1.93 + 0.6
			var y := 0.8 - 0.155 * i
			var r := sqrt(maxf(0.0, 1.0 - y * y))
			var at := Vector3(sin(a) * r, y, cos(a) * r)
			var side := at.cross(Vector3.UP if absf(y) < 0.9 else Vector3.RIGHT).normalized().rotated(at, i * 1.3)
			s.drop(at * 1.005 - side * 0.06, at * 1.0 + side * 0.10, 0.018, 0.010, Color(0.52, 0.62, 0.34, 0.5), false, at)
		_kept["rolled"] = s.commit()
	return _kept["rolled"]


# ------------------------------------------------------------------ an animal of two balls

static func title(row: Dictionary) -> String:
	return NAMES[clampi(int(row.get("ears", 0)), 0, NAMES.size() - 1)]


## The lower ball with its tail. In the space of a SnowFigure: its foot at 0.
static func body(ears: int) -> ArrayMesh:
	var key := "body%d" % ears
	if not _kept.has(key):
		var s := Soft.new()
		s.ball(Vector3(0, SnowFigure.MIDDLE_AT, 0), Vector3(SnowFigure.WIDE, SnowFigure.HIGH, SnowFigure.WIDE), SNOW, Basis.IDENTITY, 15)
		_lumpy(s, 0.006, 4.0)
		match EARS[ears]:
			"bear": s.ball(Vector3(0, 0.235, 0.415), Vector3(0.085, 0.080, 0.075), SNOW)
			"cat":
				s.chain([Vector3(0.05, 0.16, 0.36), Vector3(0.16, 0.13, 0.50), Vector3(0.29, 0.20, 0.55), Vector3(0.36, 0.33, 0.51), Vector3(0.34, 0.45, 0.45)], [0.085, 0.080, 0.075, 0.070, 0.058], func(_i: int) -> Color: return SNOW)
			"rabbit": s.ball(Vector3(0, 0.26, 0.425), Vector3(0.115, 0.110, 0.100), SNOW)
			"dog": s.chain([Vector3(0, 0.30, 0.38), Vector3(0, 0.42, 0.46), Vector3(0.03, 0.54, 0.44), Vector3(0.05, 0.57, 0.36)], [0.075, 0.075, 0.068, 0.055], func(_i: int) -> Color: return SNOW)
			"mouse": s.chain([Vector3(0, 0.12, 0.38), Vector3(0.10, 0.075, 0.52), Vector3(0.25, 0.065, 0.58), Vector3(0.40, 0.075, 0.53)], [0.050, 0.040, 0.034, 0.024], func(_i: int) -> Color: return SNOW)
		_kept[key] = s.commit()
	return _kept[key]


## Two feet, and snow heaped up round it, so it stands in the snow and not on it. Lies as the ground does.
static func feet() -> ArrayMesh:
	if not _kept.has("feet"):
		var s := Soft.new()
		for side: float in [-1.0, 1.0]:
			s.ball(Vector3(0.200 * side, 0.066, -0.345), Vector3(0.122, 0.086, 0.142), SNOW, Basis(Vector3.UP, -0.25 * side), 9)
		for i in 11:
			var a := TAU * i / 11.0 + 0.3
			s.ball(Vector3(sin(a) * 0.27, -0.015, cos(a) * 0.27), Vector3(0.165, 0.062 + 0.014 * (i % 3), 0.165), SNOW, Basis.IDENTITY, 7)
		_lumpy(s, 0.004, 5.0)
		_kept["feet"] = s.commit()
	return _kept["feet"]


## The upper ball with a snout and ears. In head space, like a critter's: the skull's middle is at Figure.HEAD.
static func head(ears: int) -> ArrayMesh:
	var key := "head%d" % ears
	if not _kept.has(key):
		var fig := SnowFigure.new()
		var s := Soft.new()
		s.ball(Figure.HEAD, fig.skull, SNOW, Basis.IDENTITY, 15)
		_lumpy(s, 0.006, 6.0)
		for side: float in [-1.0, 1.0]:
			s.ball(fig.head_at(0.62 * side, -0.36, -0.045), Vector3(0.115, 0.095, 0.085), SNOW, Basis.IDENTITY, 9)       # cheeks
		match EARS[ears]:
			"bear":
				for side: float in [-1.0, 1.0]:
					s.ball(Vector3(0.275 * side, 0.665, 0.02), Vector3(0.125, 0.120, 0.075), SNOW, Basis.IDENTITY, 9)
			"cat":
				for side: float in [-1.0, 1.0]:
					var up := Vector3(sin(0.36) * side, cos(0.36), 0)
					var root := Vector3(0.215 * side, 0.60, 0.0)
					s.drop(root - up * 0.07, root + up * 0.255, 0.155, 0.085, SNOW)
			"rabbit":
				for side: float in [-1.0, 1.0]:
					var up := Vector3(sin(0.17) * side, cos(0.17), 0.06)
					var root := Vector3(0.135 * side, 0.63, 0.02)
					s.drop(root - up * 0.07, root + up * 0.47, 0.105, 0.080, SNOW, true)
			"dog":
				for side: float in [-1.0, 1.0]:
					s.ball(Vector3(0.285 * side, 0.60, 0.0), Vector3(0.110, 0.080, 0.090), SNOW, Basis.IDENTITY, 8)
					s.drop(Vector3(0.315 * side, 0.64, 0.0), Vector3(0.525 * side, 0.265, -0.035), 0.125, 0.070, SNOW, true)
			"mouse":
				for side: float in [-1.0, 1.0]:
					s.ball(Vector3(0.355 * side, 0.665, 0.03), Vector3(0.200, 0.195, 0.070), SNOW, Basis(Vector3.UP, 0.18 * side), 11)
		_kept[key] = s.commit()
	return _kept[key]


## Eyes, a smile and a small dark nose, as long as nobody has a carrot.
static func face(ears: int, carrot: bool) -> ArrayMesh:
	var key := "face%d%s" % [ears, carrot]
	if not _kept.has(key):
		var fig := SnowFigure.new()
		var s := Soft.new()
		var shine := MeshKit.glow(Color.WHITE, 0.25)
		for side: float in [-1.0, 1.0]:
			var t := fig.on_head(0.40 * side, 0.02, 0.004)
			Critter._disc(s, t, 0, 0, 0.050, 0.064, 0.0, DARK, 0.030)
			Critter._disc(s, t, 0.016, 0.026, 0.016, 0.019, 0.026, shine, 0.008, 0.0, 5)
			# A leaf of rose hip on each cheek would be too much. A dent is enough.
			var cheek := fig.on_head(0.70 * side, -0.30, 0.036)
			Critter._disc(s, cheek, 0, 0, 0.050, 0.032, 0.0, Color("f6b9bd"), 0.010)
		if not carrot:
			s.ball(fig.head_at(0.0, -0.17, 0.012), Vector3(0.048, 0.036, 0.032), DARK, Basis.IDENTITY, 7)
		for i in 5:
			# The smile, pressed in with a claw: five dots.
			var yaw := (i - 2) * 0.115
			s.ball(fig.head_at(yaw, -0.50 + 0.070 * pow(absf(i - 2) * 0.5, 1.6) * 1.6, 0.002), Vector3(0.0165, 0.0165, 0.012), DARK, Basis.IDENTITY, 5)
		_kept[key] = s.commit()
	return _kept[key]


## The carrot, its thick end at the origin, pointing along -Z.
static func carrot() -> ArrayMesh:
	if not _kept.has("carrot"):
		var s := Soft.new()
		s.drop(Vector3(0, 0, 0.055), Vector3(0, 0.012, -0.245), 0.066, 0.066, CARROT, false, Vector3.UP)
		for i in 3:
			var z := -0.030 - 0.055 * i
			s.arc(Transform3D(Basis.IDENTITY, Vector3(0, 0.004 - z * 0.05, z)), Vector2.ONE * (0.060 - 0.0155 * i), 0.5 + i * 0.6, 2.0 + i * 0.6, 0.0042, CARROT.darkened(0.22), 5)
		_kept["carrot"] = s.commit()
	return _kept["carrot"]


## Two twigs, held up as if it's glad to see you. In body space.
static func arms() -> ArrayMesh:
	if not _kept.has("arms"):
		var s := Soft.new()
		for side: float in [-1.0, 1.0]:
			var root := Vector3(0.33 * side, 0.49, -0.04)
			var elbow := Vector3(0.56 * side, 0.60, -0.10)
			var end := Vector3(0.68 * side, 0.80, -0.13)
			s.chain([root, elbow, end], [0.026, 0.023, 0.017], func(_i: int) -> Color: return TWIG)
			s.limb(elbow.lerp(end, 0.55), elbow.lerp(end, 0.55) + Vector3(0.105 * side, 0.055, -0.03), 0.015, 0.010, TWIG, true, 8)
			s.limb(elbow.lerp(end, 0.75), elbow.lerp(end, 0.75) + Vector3(-0.065 * side, 0.095, -0.02), 0.014, 0.010, TWIG, true, 8)
			s.drop(end, end + Vector3(0.055 * side, 0.080, 0.0), 0.028, 0.009, Color("8fae5c"), false)
		_kept["arms"] = s.commit()
	return _kept["arms"]


static func buttons() -> ArrayMesh:
	if not _kept.has("buttons"):
		var fig := SnowFigure.new()
		var s := Soft.new()
		for i in 3:
			var at := fig.on_body(0.0, 0.50 - 0.115 * i, 0.004)
			s.ball(at, Vector3(0.036, 0.033, 0.022), [STONE, STONE.lightened(0.16), STONE.darkened(0.12)][i], Basis(Vector3.RIGHT, 0.45 - 0.32 * i), 7)
		_kept["buttons"] = s.commit()
	return _kept["buttons"]


## A hat for its head or something for its neck, just as it hangs in the wardrobe. The hat is in head
## space, the rest in body space.
static func worn(slot: String, named: String, dye: int, ears: int) -> ArrayMesh:
	var key := "%s:%s:%d:%d" % [slot, named, dye, ears]
	if not _kept.has(key):
		var fig := SnowFigure.new()
		var kits := {}
		for part: String in ["torso", "face", "eyes", "mouth", "tail", "back", "skirt", "leg0", "leg1", "arm0", "arm1", "ear0", "ear1"]:
			kits[part] = Soft.new()
		var look := Wardrobe.of_animal("otter")
		Clothes.put_on({slot: [named, dye]}, look, fig, kits)
		var out: Soft = kits["face" if slot == "hat" else "torso"]
		_kept[key] = out.commit() if not out.verts.is_empty() else ArrayMesh.new()
	return _kept[key]


# ------------------------------------------------------------------ on fur, on the ground, in your eyes

## A dab of snow that sticks to somebody: flat, with a few crumbs round it. -Z is away from the fur.
static func dab() -> ArrayMesh:
	if not _kept.has("dab"):
		var s := Soft.new()
		s.ball(Vector3.ZERO, Vector3(0.105, 0.095, 0.034), SNOW, Basis.IDENTITY, 9)
		for i in 7:
			var a := i * 0.9 + 0.2
			var far := 0.095 + 0.030 * (i % 3)
			s.ball(Vector3(cos(a) * far, sin(a) * far, 0.004), Vector3(0.036, 0.036, 0.018) * (0.55 + 0.25 * (i % 3)), SNOW, Basis.IDENTITY, 6)
		_lumpy(s, 0.003, 3.0)
		_kept["dab"] = s.commit()
	return _kept["dab"]


## A soft flake for the spray and the puffs.
static func crumb() -> ArrayMesh:
	if not _kept.has("crumb"):
		var s := Soft.new()
		s.ball(Vector3.ZERO, Vector3.ONE, SNOW, Basis.IDENTITY, 5)
		_kept["crumb"] = s.commit()
	return _kept["crumb"]


# ------------------------------------------------------------------ the tray

const TRAY := Vector3(0.54, 0.0, 1.12)       # half as wide and half as long as it is


## A big wooden tray with a rolled rim, a painted fish and two rope handles. The front (-Z) turns up.
static func tray(paint := Color("e2604f")) -> ArrayMesh:
	var key := "tray%s" % paint.to_html()
	if not _kept.has(key):
		var s := Soft.new()
		var at := func(a: float, part: float, out := 0.0) -> Vector3:
			var x := cos(a) * TRAY.x * part
			var z := sin(a) * TRAY.z * part
			return Vector3(x, _tray_high(Vector2(x, z), part) + out, z)
		var rows: Array = []
		for part: float in [0.0, 0.3, 0.6, 0.82, 0.92, 0.98, 1.0]:
			var row: Array[Vector3] = []
			for j in 34:
				row.append(at.call(TAU * j / 34.0, part) as Vector3)
			rows.append(row)
		s.sheet(rows, func(i: int, j: int) -> Color:
			return (WOOD if (j / 2) % 3 else WOOD.lightened(0.05)) if i < 4 else WOOD_DARK, Vector3(0, -3, 0), true, false)
		# The underside is a hair lower, and rounder.
		var under: Array = []
		for part: float in [0.0, 0.4, 0.8, 0.97, 1.03]:
			var row: Array[Vector3] = []
			for j in 34:
				row.append((at.call(TAU * j / 34.0, part) as Vector3) + Vector3.DOWN * (0.045 if part < 0.98 else 0.0))
			under.append(row)
		s.sheet(under, func(_i: int, _j: int) -> Color: return WOOD_DARK, Vector3(0, 3, 0), true, false)
		var rim: Array = []
		var thick: Array = []
		for j in 35:
			rim.append((at.call(TAU * j / 34.0, 1.015) as Vector3) + Vector3.UP * 0.006)
			thick.append(0.030)
		s.chain(rim, thick, func(i: int) -> Color: return paint if (i / 2) % 2 == 0 else paint.lightened(0.22))
		# Painted in the middle, where it's worn from sitting on it.
		s.stamp(func(x: float, z: float) -> Vector3: return Vector3(x, _tray_high(Vector2(x, z), Vector2(x / TRAY.x, z / TRAY.z).length()) + 0.004, z), Vector2(0.0, 0.62), Vector2(0.175, 0.115), paint.lightened(0.28), Vector3(0, -2, 0), Soft.OVAL)
		s.stamp(func(x: float, z: float) -> Vector3: return Vector3(x, _tray_high(Vector2(x, z), Vector2(x / TRAY.x, z / TRAY.z).length()) + 0.004, z), Vector2(0.215, 0.62), Vector2(0.075, 0.085), paint.lightened(0.28), Vector3(0, -2, 0), Soft.HEART, PI / 2)
		s.ball(Vector3(-0.095, _tray_high(Vector2(-0.095, 0.60), 0.5) + 0.006, 0.60), Vector3(0.018, 0.004, 0.018), DARK, Basis.IDENTITY, 6)
		for side: float in [-1.0, 1.0]:
			var a0: Vector3 = at.call(0.32 if side > 0.0 else PI - 0.32, 1.02)
			var a1: Vector3 = at.call(-0.32 if side > 0.0 else PI + 0.32, 1.02)
			var out := Vector3(0.115 * side, 0.030, 0)
			s.chain([a0, a0 + out * 0.8, (a0 + a1) * 0.5 + out * 1.25, a1 + out * 0.8, a1], [0.020, 0.022, 0.022, 0.022, 0.020], func(_i: int) -> Color: return ROPE)
		# And a rope to hold in front.
		var l: Vector3 = at.call(-PI / 2 - 0.42, 1.0)
		var r: Vector3 = at.call(-PI / 2 + 0.42, 1.0)
		s.chain([l, l.lerp(r, 0.2) + Vector3(0, 0.12, 0.17), l.lerp(r, 0.5) + Vector3(0, 0.17, 0.25), l.lerp(r, 0.8) + Vector3(0, 0.12, 0.17), r], [0.017, 0.018, 0.020, 0.018, 0.017], func(_i: int) -> Color: return ROPE)
		_kept[key] = s.commit()
	return _kept[key]


## How high the wood is there: flat where you sit, turned up all round, and most of all in front.
static func _tray_high(at: Vector2, part: float) -> float:
	var front := smoothstep(0.45, 1.0, -at.y / TRAY.z)
	return 0.060 + 0.085 * smoothstep(0.80, 1.0, part) + 0.21 * front * front
