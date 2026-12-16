class_name Cute
## Aquariums, sand castles and rod charms: things people shape themselves.

const SAND := [Color("f0dca8"), Color("fbf6ea"), Color("f7b8c8"), Color("9fd0e8"), Color("5a5568")]
const SHAPES := ["Box", "Round", "Hexagon", "Half moon", "Bowl"]
const PLANTS := ["Seagrass", "Kelp", "Red weed", "Anemone", "Moss ball", "Lily pad"]
const DECOR := ["Castle", "Treasure", "Stone arch", "Shell", "Crystal", "Tugboat", "Little diver"]
const MIN_SIZE := Vector3(0.6, 0.5, 0.5)
const MAX_SIZE := Vector3(6.0, 2.4, 3.0)
const STAND := 0.5

const BIT := 0.3                 # one sand shape
const BITS := ["Block", "Tower", "Cone", "Wall top", "Stairs", "Arch", "Dome", "Thin wall", "Window", "Shell", "Starfish", "Flag"]
const MOST_BITS := 260
const WIDE := 11
const TALL := 12

const CHARMS := ["star", "heart", "fish", "moon", "berry", "otter", "shell", "flower"]


# ------------------------------------------------------------------ aquariums

static func fresh_tank() -> Dictionary:
	return {"shape": 0, "w": 1.8, "h": 1.0, "d": 0.8, "sand": 0, "plants": [0, 0, 2], "decor": [0], "fish": []}


static func room_for_fish(d: Dictionary) -> int:
	return clampi(1 + int(d.w * d.h * d.d * 4.0), 1, 18)


## The outline of the glass seen from above, counter-clockwise.
static func outline(d: Dictionary, shrink := 1.0) -> PackedVector2Array:
	var w: float = d.w * 0.5 * shrink
	var z: float = d.d * 0.5 * shrink
	var out := PackedVector2Array()
	match int(d.shape):
		0:
			out = [Vector2(-w, -z), Vector2(w, -z), Vector2(w, z), Vector2(-w, z)]
		3:
			out = [Vector2(-w, -z), Vector2(w, -z)]
			for i in 11:
				var a := PI * i / 10.0
				out.append(Vector2(cos(a) * w, -z + sin(a) * z * 2.0))
		_:
			var n := 6 if int(d.shape) == 2 else 16
			for i in n:
				var a := TAU * i / n
				out.append(Vector2(cos(a) * w, sin(a) * z))
	return out


## A steady, scattered spot inside the glass for the nth thing.
static func spot(d: Dictionary, n: int, salt: float) -> Vector2:
	var a := n * 2.39996 + salt
	var r := sqrt(fposmod(n * 0.618 + salt * 0.37, 1.0)) * 0.78
	var p := Vector2(cos(a) * d.w * 0.5, sin(a) * d.d * 0.5) * r
	if int(d.shape) == 3:
		p.y = p.y * 0.6 - d.d * 0.12
	return p


static func tank_solid(d: Dictionary) -> ArrayMesh:
	var k := MeshKit.new()
	var ring := outline(d, 1.04)
	var inner := outline(d, 0.985)
	var top: float = STAND + d.h
	var round_bowl := int(d.shape) == 4
	var sand: Color = SAND[clampi(int(d.sand), 0, SAND.size() - 1)]
	for i in ring.size():
		var j := (i + 1) % ring.size()
		var a := Vector3(ring[i].x, 0, ring[i].y)
		var b := Vector3(ring[j].x, 0, ring[j].y)
		k.quad_out(a, b, b + Vector3(0, STAND - 0.05, 0), a + Vector3(0, STAND - 0.05, 0), Pieces.WOOD if i % 2 else Pieces.WOOD.lightened(0.05), Vector3(0, 0.2, 0))
		for y: float in ([STAND - 0.03] if round_bowl else [STAND - 0.03, top]):
			k.rod(a + Vector3(0, y, 0), b + Vector3(0, y, 0), 0.04, 0.04, 5, Pieces.COPPER)
		if not round_bowl and ring.size() < 10:
			k.rod(a + Vector3(0, STAND, 0), a + Vector3(0, top, 0), 0.03, 0.03, 5, Pieces.COPPER)
		var sa := Vector3(inner[i].x, STAND + 0.07, inner[i].y) * Vector3(0.8 if round_bowl else 1.0, 1, 0.8 if round_bowl else 1.0)
		var sb := Vector3(inner[j].x, STAND + 0.07, inner[j].y) * Vector3(0.8 if round_bowl else 1.0, 1, 0.8 if round_bowl else 1.0)
		k.tri_out(Vector3(0, STAND + 0.11, 0), sa, sb, sand if i % 2 else sand.darkened(0.04), Vector3(0, -5, 0))
	for i in d.plants.size():
		var p := spot(d, i, 1.3)
		_water_plant(k, int(d.plants[i]), Vector3(p.x, STAND + 0.08, p.y), d.h, i)
	for i in d.decor.size():
		var p := spot(d, i, 4.1) * 0.85
		_tank_toy(k, int(d.decor[i]), Vector3(p.x, STAND + 0.08, p.y), clampf(d.h * 0.42, 0.22, 0.7), i)
	return k.commit()


static func tank_glass(d: Dictionary) -> ArrayMesh:
	var k := MeshKit.new()
	var ring := outline(d)
	var white := Color.WHITE
	var rows := 6 if int(d.shape) == 4 else 1
	for i in ring.size():
		var j := (i + 1) % ring.size()
		for r in rows:
			var y0: float = STAND + d.h * r / rows
			var y1: float = STAND + d.h * (r + 1) / rows
			var s0 := 1.0
			var s1 := 1.0
			if rows > 1:
				s0 = sqrt(maxf(0.0, 1.0 - pow(2.0 * r / rows * 0.82 - 0.82, 2.0)))
				s1 = sqrt(maxf(0.0, 1.0 - pow(2.0 * (r + 1) / rows * 0.82 - 0.82, 2.0)))
			k.quad_out(Vector3(ring[i].x * s0, y0, ring[i].y * s0), Vector3(ring[j].x * s0, y0, ring[j].y * s0), Vector3(ring[j].x * s1, y1, ring[j].y * s1), Vector3(ring[i].x * s1, y1, ring[i].y * s1), white, Vector3(0, STAND + d.h * 0.5, 0))
	return k.commit()


static func _water_plant(k: MeshKit, kind: int, at: Vector3, h: float, n: int) -> void:
	match kind:
		0:
			for i in 7:
				var a := i * 2.4 + n
				var b := at + Vector3(cos(a), 0, sin(a)) * 0.05
				k.fin(b - Vector3(0.015, 0, 0), b + Vector3(cos(a) * 0.1, h * (0.28 + 0.07 * (i % 3)), sin(a) * 0.1), b + Vector3(0.015, 0, 0), Color("6fbf5a").lightened(0.06 * (i % 3)))
		1:
			for s in 2:
				var b := at + Vector3(0.05 * s, 0, 0.04 * s)
				var n_leaf := int(h * 0.75 / 0.09)
				for i in n_leaf:
					var y := i * 0.09
					k.fin(b + Vector3(0.012, y, 0), b + Vector3(0, y + 0.1, 0), b + Vector3(-0.012, y, 0), Color("4c8a3f"))
					var a := i * 2.0 + s + n
					k.fin(b + Vector3(0, y, 0), b + Vector3(cos(a) * 0.1, y + 0.07, sin(a) * 0.1), b + Vector3(cos(a) * 0.05, y + 0.01, sin(a) * 0.05), Color("7cb04a"))
		2:
			for i in 9:
				var a := i * 2.1 + n
				var tip := at + Vector3(cos(a) * 0.12, h * (0.2 + 0.05 * (i % 3)), sin(a) * 0.12)
				k.rod(at, tip, 0.014, 0.006, 4, Color("c2485a").lightened(0.06 * (i % 3)))
				k.blob(tip, Vector3.ONE * 0.022, Color("e2707a"), 3, 4)
		3:
			k.rod(at, at + Vector3(0, 0.1, 0), 0.07, 0.09, 8, Color("f3a552"))
			for i in 10:
				var a := i * 0.63
				k.rod(at + Vector3(cos(a) * 0.06, 0.1, sin(a) * 0.06), at + Vector3(cos(a) * 0.12, 0.22, sin(a) * 0.12), 0.014, 0.012, 4, Color("f9d7a0"))
		4:
			k.blob(at + Vector3(0, 0.07, 0), Vector3.ONE * 0.09, Color("5f9c48").lightened(0.05 * (n % 3)), 5, 8)
		5:
			var top := Vector3(at.x, STAND + h * 0.97, at.z)
			k.rod(at, top, 0.006, 0.006, 4, Color("6fbf5a"))
			k.rod(top, top + Vector3(0, 0.015, 0), 0.11, 0.11, 9, Color("6fbf5a"))
			k.rod(top + Vector3(0.03, 0.015, 0), top + Vector3(0.03, 0.07, 0), 0.02, 0.05, 6, Color("f58fb0"))


static func _tank_toy(k: MeshKit, kind: int, at: Vector3, s: float, n: int) -> void:
	match kind:
		0:
			for x: float in [-0.35, 0.35]:
				k.rod(at + Vector3(x, 0, 0) * s, at + Vector3(x, 0.7, 0) * s, 0.17 * s, 0.15 * s, 7, Color("c8b8d8"))
				k.rod(at + Vector3(x, 0.7, 0) * s, at + Vector3(x, 1.05, 0) * s, 0.21 * s, 0.0, 7, Color("8f6fc0"))
			k.box(at + Vector3(0, 0.22, 0) * s, Vector3(0.6, 0.44, 0.2) * s, Color("d8cbe4"))
			k.box(at + Vector3(0, 0.14, 0.09) * s, Vector3(0.2, 0.28, 0.06) * s, Color("4a3a63"))
		1:
			k.box(at + Vector3(0, 0.16, 0) * s, Vector3(0.62, 0.32, 0.4) * s, Color("a86c3d"))
			k.box(at + Vector3(0, 0.45, -0.18) * s, Vector3(0.62, 0.36, 0.12) * s, Color("b98a5c"), Basis(Vector3.RIGHT, -0.35))
			for i in 6:
				k.blob(at + Vector3(-0.2 + 0.08 * i, 0.35 + 0.03 * (i % 2), 0.05 * (i % 3) - 0.05) * s, Vector3.ONE * 0.06 * s, MeshKit.glow(Color("ffcf5c"), 0.25), 3, 6)
		2:
			for i in 7:
				var a := PI * i / 6.0
				k.blob(at + Vector3(-cos(a) * 0.42, sin(a) * 0.62, 0) * s, Vector3(0.16, 0.14, 0.16) * s, Color("8f9098").darkened(0.06 * (i % 3)), 4, 6)
		3:
			for i in 6:
				var a := -1.2 + i * 0.48
				k.fin(at + Vector3(0, 0.05, 0) * s, at + Vector3(sin(a) * 0.4, 0.1 + cos(a) * 0.4, -0.1) * s, at + Vector3(sin(a + 0.48) * 0.4, 0.1 + cos(a + 0.48) * 0.4, -0.1) * s, Color("f9c0c8") if i % 2 else Color("fbe3dc"))
		4:
			for i in 4:
				var lean := Vector3(cos(i * 1.6), 0, sin(i * 1.6)) * 0.14 * minf(i, 1)
				k.rod(at + lean * s * 0.4, at + (lean * 1.6 + Vector3(0, 0.75 - 0.12 * i, 0)) * s, 0.1 * s, 0.0, 5, MeshKit.glow(Color("8fd8ff"), 0.45))
		5:
			var c := Color("f58fb0")
			k.loft([[at.z - 0.4 * s, 0.12 * s, 0.02, at.y + 0.2 * s], [at.z, 0.12 * s, 0.17 * s, at.y + 0.16 * s], [at.z + 0.35 * s, 0.11 * s, 0.13 * s, at.y + 0.17 * s]], 7, c, c.darkened(0.12)) if absf(at.x) < 0.05 else k.box(at + Vector3(0, 0.12, 0) * s, Vector3(0.3, 0.2, 0.7) * s, c)
			k.box(at + Vector3(0, 0.36, 0.05) * s, Vector3(0.2, 0.22, 0.22) * s, c.lightened(0.15))
			k.rod(at + Vector3(0, 0.3, 0.24) * s, at + Vector3(0, 0.58, 0.24) * s, 0.05 * s, 0.05 * s, 7, Color("e2604f"))
		6:
			k.blob(at + Vector3(0, 0.28, 0) * s, Vector3(0.16, 0.22, 0.13) * s, Color("e2b84a"), 5, 7)
			k.blob(at + Vector3(0, 0.6, 0) * s, Vector3.ONE * 0.18 * s, Color("d99a3a"), 5, 8)
			k.rod(at + Vector3(0, 0.6, 0.12) * s, at + Vector3(0, 0.6, 0.2) * s, 0.1 * s, 0.1 * s, 8, Color("a9e4ea"))
			for x: float in [-0.08, 0.08]:
				k.box(at + Vector3(x, 0.05, 0.02) * s, Vector3(0.1, 0.1, 0.16) * s, Color("5b4636"))
	if n < 0:
		return


# ------------------------------------------------------------------ sand castles

static func castle(bits: Dictionary) -> ArrayMesh:
	var k := MeshKit.new()
	for c: Vector3i in bits:
		var v: int = bits[c]
		_bit(k, v % 32, Vector3(c) * BIT, Basis(Vector3.UP, (v / 32) * PI / 2), posmod(c.x * 3 + c.y * 5 + c.z * 7, 3))
	return k.commit()


static func bit_sample(shape: int) -> ArrayMesh:
	return Pieces._cached("bit%d" % shape, func(k: MeshKit) -> void: _bit(k, shape, Vector3.ZERO, Basis.IDENTITY, 0))


## One shape, standing in a cell whose floor centre is `at`.
static func _bit(k: MeshKit, shape: int, at: Vector3, turn: Basis, tint: int) -> void:
	var sand: Color = [Color("ecd39a"), Color("e6cb8e"), Color("f1dba8")][tint]
	var dark := sand.darkened(0.14)
	var u := BIT
	var o := func(x: float, y: float, z: float) -> Vector3: return at + turn * Vector3(x, y, z) * u
	match shape:
		0:
			k.box(o.call(0, 0.5, 0), Vector3.ONE * u, sand, turn)
		1:
			k.rod(o.call(0, 0, 0), o.call(0, 1, 0), 0.5 * u, 0.46 * u, 9, sand)
		2:
			k.rod(o.call(0, 0, 0), o.call(0, 1.15, 0), 0.56 * u, 0.0, 9, dark)
		3:
			k.box(o.call(0, 0.3, 0), Vector3(1, 0.6, 1) * u, sand, turn)
			for x: float in [-0.36, 0.36]:
				for z: float in [-0.36, 0.36]:
					k.box(o.call(x, 0.78, z), Vector3(0.28, 0.4, 0.28) * u, sand, turn)
		4:
			for i in 4:
				k.box(o.call(0, (i + 1) * 0.125, 0.375 - i * 0.25), Vector3(1, (i + 1) * 0.25, 0.25) * u, sand if i % 2 else dark, turn)
		5:
			for x: float in [-0.39, 0.39]:
				k.box(o.call(x, 0.5, 0), Vector3(0.22, 1, 1) * u, sand, turn)
			k.box(o.call(0, 0.89, 0), Vector3(0.6, 0.22, 1) * u, sand, turn)
			for x: float in [-0.22, 0.22]:
				k.box(o.call(x, 0.72, 0), Vector3(0.18, 0.2, 0.96) * u, dark, turn * Basis(Vector3.BACK, 0.8 * signf(x)))
		6:
			k.blob(o.call(0, 0.02, 0), Vector3(0.5, 0.62, 0.5) * u, sand, 6, 10)
		7:
			k.box(o.call(0, 0.5, 0), Vector3(1, 1, 0.34) * u, sand, turn)
		8:
			k.box(o.call(0, 0.5, 0), Vector3.ONE * u, sand, turn)
			for z: float in [-0.5, 0.5]:
				k.box(o.call(0, 0.45, z), Vector3(0.36, 0.5, 0.05) * u, Color("7a5f42"), turn)
				k.rod(o.call(0, 0.7, z - 0.025), o.call(0, 0.7, z + 0.025), 0.18 * u, 0.18 * u, 8, Color("7a5f42"))
		9:
			for i in 5:
				var a := -1.1 + i * 0.44
				var b := a + 0.44
				k.fin(o.call(0, 0.05, 0.15), o.call(sin(a) * 0.48, 0.12 + cos(a) * 0.62, -0.1), o.call(sin(b) * 0.48, 0.12 + cos(b) * 0.62, -0.1), Color("f9c0c8") if i % 2 else Color("fbe3dc"))
		10:
			for i in 5:
				var a := TAU * i / 5.0
				k.fin(o.call(cos(a + 0.6) * 0.16, 0.06, sin(a + 0.6) * 0.16), o.call(cos(a) * 0.52, 0.04, sin(a) * 0.52), o.call(cos(a - 0.6) * 0.16, 0.06, sin(a - 0.6) * 0.16), Color("ef8a5a"))
				k.fin(o.call(0, 0.12, 0), o.call(cos(a + 0.6) * 0.17, 0.06, sin(a + 0.6) * 0.17), o.call(cos(a - 0.6) * 0.17, 0.06, sin(a - 0.6) * 0.17), Color("f5a070"))
		11:
			k.rod(o.call(0, 0, 0), o.call(0, 1.7, 0), 0.035 * u, 0.03 * u, 4, Color("a87a50"))
			var c: Color = [Color("e2604f"), Color("f7c23a"), Color("4fa3a5")][tint]
			k.fin(o.call(0.02, 1.68, 0), o.call(0.75, 1.45, 0), o.call(0.02, 1.2, 0), c)


# ------------------------------------------------------------------ charms

static func charm(k: MeshKit, kind: String) -> void:
	## About 0.12 across, hanging from the origin.
	var c := Vector3(0, -0.09, 0)
	match kind:
		"star":
			for i in 5:
				var a := TAU * i / 5.0 + PI / 2
				for z: float in [-0.018, 0.018]:
					k.fin(c + Vector3(cos(a), sin(a), 0) * 0.075, c + Vector3(cos(a + 0.63) * 0.032, sin(a + 0.63) * 0.032, 0), c + Vector3(0, 0, z), MeshKit.glow(Color("ffd24a"), 0.15))
					k.fin(c + Vector3(cos(a), sin(a), 0) * 0.075, c + Vector3(cos(a - 0.63) * 0.032, sin(a - 0.63) * 0.032, 0), c + Vector3(0, 0, z), MeshKit.glow(Color("ffc22e"), 0.15))
		"heart":
			for s: float in [-1.0, 1.0]:
				k.blob(c + Vector3(0.024 * s, 0.016, 0), Vector3(0.034, 0.034, 0.02), Color("f0607a"), 5, 8)
			k.rod(c + Vector3(0, 0.008, 0), c + Vector3(0, -0.06, 0), 0.046, 0.0, 8, Color("f0607a"))
		"fish":
			k.blob(c, Vector3(0.06, 0.036, 0.018), Color("ff9a4a"), 5, 8)
			k.fin(c + Vector3(0.05, 0, 0), c + Vector3(0.1, 0.035, 0), c + Vector3(0.1, -0.035, 0), Color("ef7f32"))
			k.box(c + Vector3(-0.032, 0.01, 0.016), Vector3.ONE * 0.012, Color("2a2233"))
		"moon":
			for i in 8:
				var a := 0.9 + i * 0.56
				var r := 0.012 + 0.012 * sin(PI * (i + 0.5) / 8.0)
				k.blob(c + Vector3(cos(a), sin(a), 0) * 0.05, Vector3(r, r, 0.014) * 1.35, MeshKit.glow(Color("fff0b8"), 0.35), 4, 6)
		"berry":
			k.blob(c + Vector3(0, 0.0, 0), Vector3(0.042, 0.05, 0.042), Color("e2404f"), 6, 9)
			for i in 5:
				var a := i * TAU / 5.0
				k.fin(c + Vector3(0, 0.05, 0), c + Vector3(cos(a) * 0.045, 0.036, sin(a) * 0.045), c + Vector3(cos(a + 0.5) * 0.016, 0.05, sin(a + 0.5) * 0.016), Color("5f9c48"))
		"otter":
			k.blob(c + Vector3(0, 0.0, 0), Vector3(0.046, 0.04, 0.036), Color("c98a55"), 5, 8)
			k.blob(c + Vector3(0, -0.012, 0.026), Vector3(0.024, 0.016, 0.016), Color("f3e4cf"), 4, 6)
			for s: float in [-1.0, 1.0]:
				k.blob(c + Vector3(0.034 * s, 0.034, 0), Vector3(0.013, 0.013, 0.009), Color("c98a55"), 3, 5)
				k.box(c + Vector3(0.018 * s, 0.01, 0.033), Vector3.ONE * 0.009, Color("2a2233"))
			k.box(c + Vector3(0, -0.006, 0.042), Vector3(0.011, 0.008, 0.006), Color("2a2233"))
		"shell":
			for i in 6:
				var a := -1.15 + i * 0.46
				k.fin(c + Vector3(0, -0.045, 0), c + Vector3(sin(a) * 0.055, -0.04 + cos(a) * 0.09, 0.008), c + Vector3(sin(a + 0.46) * 0.055, -0.04 + cos(a + 0.46) * 0.09, 0.008), Color("f9c0c8") if i % 2 else Color("fbe8e0"))
		"flower":
			for i in 6:
				var a := TAU * i / 6.0
				k.blob(c + Vector3(cos(a), sin(a), 0) * 0.036, Vector3(0.022, 0.022, 0.01), Color("a07fd8"), 4, 6)
			k.blob(c, Vector3(0.02, 0.02, 0.014), Color("ffcf5c"), 4, 6)
