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


static func identify_fish(data: Dictionary) -> void:
	var used := {}
	for fish: Dictionary in data.get("fish", []):
		var id := int(fish.get("id", 0))
		if id <= 0 or used.has(id):
			fish.erase("id")
		else:
			used[id] = true
			data["fish_serial"] = maxi(int(data.get("fish_serial", 0)), id)
	for fish: Dictionary in data.get("fish", []):
		if not fish.has("id"):
			fish["id"] = next_fish_id(data)


static func next_fish_id(data: Dictionary) -> int:
	var id := int(data.get("fish_serial", 0)) + 1
	data["fish_serial"] = id
	return id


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
		var down := Vector3(0, -0.08, 0)
		k.quad_out(sa, sb, sb + down, sa + down, sand.darkened(0.12), Vector3(0, STAND, 0))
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

# What's in a cell is one number: the shape, how it's turned (0 to 3), whether it's
# upside down, and for things that stick to sand, the side they stick to.

const LOOSE := [9, 10, 11]       # shell, starfish, flag: they hold nothing up themselves
const SIDES: Array[Vector3i] = [Vector3i(0, -1, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, 1, 0)]


static func bit(shape: int, turn := 0, flip := false, side := 0) -> int:
	return shape + turn * 32 + (128 if flip else 0) + side * 256


## The same, from numbers that came over the network.
static func clean_bit(v: int) -> int:
	return bit(clampi(v % 32, 0, BITS.size() - 1), (v / 32) % 4, (v / 128) % 2 == 1, clampi(v / 256, 0, SIDES.size() - 1)) if v >= 0 else 0


static func is_solid(bits: Dictionary, c: Vector3i) -> bool:
	return bits.has(c) and int(bits[c]) % 32 not in LOOSE


## The side a loose thing really sticks to, or -1 when there's nothing left to hold it.
static func held_by(bits: Dictionary, c: Vector3i, side: int) -> int:
	for s: int in [side, 0, 1, 2, 3, 4, 5]:
		if s == 0 and c.y == 0 or is_solid(bits, c + SIDES[s]):
			return s
	return -1


## `ground` gives how far the sand outside lies above or below a ground cell.
static func castle(bits: Dictionary, ground := Callable()) -> ArrayMesh:
	var k := MeshKit.new()
	k.parts = true
	for c: Vector3i in bits:
		_bit(k, int(bits[c]), Vector3(c) * BIT, posmod(c.x * 3 + c.y * 5 + c.z * 7, 3), bits, c, ground)
	return k.commit()


## One shape by itself, for the picker.
static func bit_sample(shape: int) -> ArrayMesh:
	return Pieces._cached("bit%d" % shape, func(k: MeshKit) -> void: _bit(k, shape, Vector3.ZERO, 0))


## What would appear in cell `c` of this castle, around its own origin.
static func bit_preview(v: int, bits: Dictionary, c: Vector3i, ground := Callable()) -> ArrayMesh:
	var k := MeshKit.new()
	_bit(k, v, Vector3.ZERO, 0, bits, c, ground)
	return k.commit()


static func _facing(turn: int) -> Vector3i:
	return [Vector3i(0, 0, -1), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 0)][turn]


## Stairs that meet at a corner join up. Returns [0 straight, 1 outer corner, 2 inner
## corner, which way the other one climbs].
static func joins(bits: Dictionary, c: Vector3i, v: int) -> Array:
	var mine := _facing((v / 32) % 4)
	# Another stair in line with us there already continues ours, so no corner.
	var same := func(at: Vector3i) -> bool: return bits.has(at) and int(bits[at]) % 256 == v % 256
	for kind: int in [1, 2]:
		var at := c + (mine if kind == 1 else -mine)
		if not bits.has(at) or int(bits[at]) % 32 != 4 or (int(bits[at]) / 128) % 2 != (v / 128) % 2:
			continue
		var other := _facing((int(bits[at]) / 32) % 4)
		if other.x * mine.x + other.z * mine.z == 0 and not same.call(c + (-other if kind == 1 else other)):
			return [kind, Vector3(other)]
	return [0, Vector3.ZERO]


static func _stairs(k: MeshKit, at: Vector3, v: int, join: Array, sand: Color, dark: Color) -> void:
	var f := Vector3(_facing((v / 32) % 4))
	var n: Vector3 = join[1] if join[0] else Vector3(f.z, 0, -f.x)
	var upside := (v / 128) % 2 == 1
	# `along` and `across` are [from, to] on the way up and to the side, 0 to 1.
	var slab := func(level: int, along: Vector2, across: Vector2, col: Color) -> void:
		var y := (level + 0.5) * 0.25
		var mid := f * ((along.x + along.y) * 0.5 - 0.5) + n * ((across.x + across.y) * 0.5 - 0.5) + Vector3(0, 1.0 - y if upside else y, 0)
		var size := (f.abs() * (along.y - along.x) + n.abs() * (across.y - across.x)) + Vector3(0, 0.25, 0)
		k.box(at + mid * BIT, size * BIT, col)
	for i in 4:
		var col := dark if i % 2 else sand
		var from := i * 0.25
		match int(join[0]):
			0:
				slab.call(i, Vector2(from, 1), Vector2(0, 1), col)
			1:
				slab.call(i, Vector2(from, 1), Vector2(from, 1), col)
			2:
				slab.call(i, Vector2(from, 1), Vector2(0, 1), col)
				if i > 0:
					slab.call(i, Vector2(0, from), Vector2(from, 1), col)


## How far the surface of a shape lies inside its cell, seen from `side` of the thing
## that sticks to it.
static func _gap(v: int, side: int) -> float:
	var shape := v % 32
	if side == 0:
		return 0.0 if v / 128 % 2 else float({3: 0.4, 4: 0.38, 6: 0.36}.get(shape, 0.0))
	if side == 5:
		return 0.0
	match shape:
		1: return 0.02
		2: return 0.24
		6: return 0.06
		7: return 0.33 if absi(SIDES[side].x) == absi(_facing((v / 32) % 4).x) else 0.0
	return 0.0


## One shape, standing in a cell whose floor centre is `at`.
static func _bit(k: MeshKit, v: int, at: Vector3, tint: int, bits := {}, c := Vector3i.ZERO, ground := Callable()) -> void:
	var shape := v % 32
	var sand: Color = [Color("ecd39a"), Color("e6cb8e"), Color("f1dba8")][tint]
	var dark := sand.darkened(0.14)
	var u := BIT
	var low: float = ground.call(c) if ground.is_valid() and c.y == 0 else 0.0
	if shape in LOOSE:
		_loose(k, shape, v, at, tint, bits, c, low)
		return
	if low < 0.02 and ground.is_valid() and c.y == 0:
		low -= 0.16                  # well into the sand, the beach isn't flat inside a cell either
		# The beach falls away here: fill up underneath.
		var thin := 0.34 if shape == 7 else 1.0
		k.box(at + Vector3(0, low * 0.5, 0), Vector3(u * (0.92 if shape in [1, 2, 6] else 1.0), -low, u * thin * (0.92 if shape in [1, 2, 6] else 1.0)), dark, Basis(Vector3.UP, (v / 32) % 4 * PI / 2))
	if shape == 4:
		_stairs(k, at, v, joins(bits, c, v), sand, dark)
		return
	var turn := Basis(Vector3.UP, (v / 32) % 4 * PI / 2)
	if (v / 128) % 2:
		at += Vector3(0, u, 0)
		turn *= Basis(Vector3.BACK, PI)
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


## Where a loose thing sits and which way is up for it: Y points away from the sand.
static func loose_frame(v: int, bits: Dictionary, c: Vector3i, low := 0.0) -> Transform3D:
	var asked := v / 256
	var side := maxi(held_by(bits, c, asked), 0)
	var out := -Vector3(SIDES[side])
	var turns := (v / 32) % 4
	var up := Vector3(0, 0, -1) if side in [0, 5] else Vector3.UP
	if side == asked or side == 0:
		up = up.rotated(out, turns * PI / 2)
	if v % 32 == 11 and side in [1, 2, 3, 4]:
		# A flag on a wall leans out from it.
		var along := Vector3.UP.cross(out)
		out = (out + Vector3.UP * 1.2).normalized()
		up = along.cross(out)
	var support := c + SIDES[side]
	var gap := _gap(int(bits[support]), side) if bits.has(support) else 0.0
	var at := Vector3(0, 0.5, 0) + Vector3(SIDES[side]) * (0.5 + gap)
	if bits.has(support) and int(bits[support]) % 32 == 5 and side in [1, 2, 3, 4] and absi(SIDES[side].x) == absi(_facing((int(bits[support]) / 32) % 4).x):
		at.y = 0.82                  # over the opening of an arch, not in it
	return Transform3D(Basis(out.cross(-up), out, -up), at * BIT + Vector3(0, low if side == 0 else 0.0, 0))


static func _loose(k: MeshKit, shape: int, v: int, at: Vector3, tint: int, bits: Dictionary, c: Vector3i, low: float) -> void:
	var f := loose_frame(v, bits, c, low)
	var u := BIT
	var o := func(x: float, y: float, z: float) -> Vector3: return at + f * (Vector3(x, y, z) * u)
	match shape:
		9:
			# Lying on its back, a little domed, the rim in the sand.
			var pink := Color("f9c0c8")
			var pale := Color("fbe3dc")
			for i in 6:
				var a := -1.2 + i * 0.4
				var b := a + 0.4
				var col := pink if i % 2 else pale
				var hinge: Vector3 = o.call(0, 0.02, 0.34)
				var near_a: Vector3 = o.call(sin(a) * 0.3, 0.2, 0.3 - cos(a) * 0.36)
				var near_b: Vector3 = o.call(sin(b) * 0.3, 0.2, 0.3 - cos(b) * 0.36)
				var rim_a: Vector3 = o.call(sin(a) * 0.5, -0.02, 0.28 - cos(a) * 0.7)
				var rim_b: Vector3 = o.call(sin(b) * 0.5, -0.02, 0.28 - cos(b) * 0.7)
				k.fin(hinge, near_a, near_b, col.darkened(0.08))
				k.fin(near_a, rim_a, rim_b, col)
				k.fin(near_a, rim_b, near_b, col)
		10:
			for i in 5:
				var a := TAU * i / 5.0
				k.fin(o.call(cos(a) * 0.52, -0.01, sin(a) * 0.52), o.call(cos(a + 0.6) * 0.17, -0.01, sin(a + 0.6) * 0.17), o.call(0, 0.15, 0), Color("ef8a5a"))
				k.fin(o.call(cos(a) * 0.52, -0.01, sin(a) * 0.52), o.call(cos(a - 0.6) * 0.17, -0.01, sin(a - 0.6) * 0.17), o.call(0, 0.15, 0), Color("f5a070"))
		11:
			k.rod(o.call(0, -0.05, 0), o.call(0, 1.7, 0), 0.035 * u, 0.03 * u, 4, Color("a87a50"))
			var cloth: Color = [Color("e2604f"), Color("f7c23a"), Color("4fa3a5")][tint]
			if k.parts:
				k.cloth(o.call(0.02, 1.68, 0), o.call(0.75, 1.45, 0), o.call(0.02, 1.2, 0), f.basis.z * u * 0.65, tint + 1.0, cloth)
			else:
				k.fin(o.call(0.02, 1.68, 0), o.call(0.75, 1.45, 0), o.call(0.02, 1.2, 0), cloth)


# ------------------------------------------------------------------ charms

static func charm(k: MeshKit, kind: String, hanging := false) -> void:
	## About 0.12 across, hanging from the origin.
	var c := Vector3(0, -0.09, 0)
	# These small lobes need fewer faces when three charms hang together.
	var rings := 3 if hanging else 4
	var sides := 4 if hanging else 6
	if kind == "compass":
		FindLooks.compass(k, c, 0.25)
		return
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
				k.blob(c + Vector3(cos(a), sin(a), 0) * 0.05, Vector3(r, r, 0.014) * 1.35, MeshKit.glow(Color("fff0b8"), 0.35), rings, sides)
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
				k.blob(c + Vector3(cos(a), sin(a), 0) * 0.036, Vector3(0.022, 0.022, 0.01), Color("a07fd8"), rings, sides)
			k.blob(c, Vector3(0.02, 0.02, 0.014), Color("ffcf5c"), rings, sides)
