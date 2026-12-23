class_name SeaFarmLooks
## How the sea farm looks: the three crops from start to ripe, what you carry home, the
## shell and rope things on the floor, and the small animals there. Round and soft,
## and what moves is left to shaders/sea_farm.gdshader.

enum Mode { STILL, KELP, BOB, GLOW, ROPE, NET, FISH, SNAIL, CLAM, LAMP, GUEST }

const NOODLE := Color("e8b93f")
const NOODLE_TIP := Color("ffe48a")
const KELP := Color("bb963a")
const GRAPE := Color("5fc79a")
const GRAPE_TIP := Color("b6f0c2")
const BARLEY := Color("ffb7cb")
const BARLEY_LEAF := Color("4f8f92")
const SHELL := Color("f79f80")
const SHELL_PALE := Color("ffdcc0")
const LIP := Color("fff3e4")
const SAND := Color("ecd6a4")
const SAND_RICH := Color("e3c3b4")
const CLAY := Color("cf8a66")
const DRIFT := Color("a98f75")
const ROPE := Color("dfc587")
const COPPER := Color("d98850")
const MUSSEL := Color("3f4a78")
const MUSSEL_LIGHT := Color("6d7fb5")
const ORANGE := Color("f2a25c")
const PEARL := Color("fff4f8")
const CREAM := Color("fbeed3")
const INK := Color("2a2233")
const SNAIL := Color("e9785c")
const MOSS := Color("6d9a5c")

const ITEMS := ["noodle_kelp", "sea_grapes", "pearl_barley", "seed_noodle_kelp", "seed_sea_grapes", "seed_pearl_barley", "sea_pearl", "roe", "kelp_noodles"]
const CROP_MODE := {"noodle_kelp": Mode.KELP, "sea_grapes": Mode.BOB, "pearl_barley": Mode.GLOW}

static var _materials := {}
static var _meshes := {}


static func material(mode: Mode) -> ShaderMaterial:
	if not _materials.has(mode):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/sea_farm.gdshader")
		m.set_shader_parameter("mode", mode)
		_materials[mode] = m
	return _materials[mode]


static func mesh(key: String, build_it: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		_meshes[key] = k.commit()
	return _meshes[key]


static func _join(k: MeshKit, s: Soft, move := Vector4.ZERO) -> void:
	DeepLooks.join(k, s, move)


static func _glow(c: Color, amount := 0.6) -> Color:
	return MeshKit.glow(c, amount)


# ------------------------------------------------------------------ crops in the bed

## The plant at `step` 0 to 4, false for crops that aren't ours.
static func crop(k: MeshKit, id: String, step: int) -> bool:
	match id:
		"noodle_kelp": _kelp(k, step)
		"sea_grapes": _grapes(k, step)
		"pearl_barley": _barley(k, step)
		_: return false
	return true


## A mop of long soft noodles that rise and tip over at the ends. Young ones have blunt
## ends, like hair after a cut.
static func _kelp(k: MeshKit, step: int) -> void:
	k.parts = true
	var tall: float = [0.13, 0.34, 0.76, 1.14, 1.42][step]
	var strands: int = [5, 7, 9, 11, 13][step]
	var foot := Soft.new()
	foot.ball(Vector3(0, 0.02, 0), Vector3(0.1, 0.05, 0.1), KELP.darkened(0.12), Basis.IDENTITY, 6)
	_join(k, foot)
	for i in strands:
		var a := i * 2.4
		var s := Soft.new()
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP)
		var long := tall * (0.7 + 0.3 * fposmod(i * 0.618, 1.0))
		var points: Array = []
		var radii: Array = []
		var n := 5 + step * 2
		var fall := 0.0 if step < 2 else (0.1 if step == 2 else 0.3)
		for j in n + 1:
			var t := float(j) / n
			var curl := (sin(t * 8.5 + i * 1.7) * 0.05 + sin(t * 15.0 + i * 0.9) * 0.018) * minf(1.0, t * 1.6) * (0.35 + 0.65 * tall)
			points.append(out * (0.03 + 0.07 * t + (0.1 + 0.3 * fall) * t * t) + side * curl + Vector3.UP * (long * (t - fall * t * t * t) + 0.01))
			radii.append((0.019 + 0.004 * (i % 3)) * (1.0 - 0.35 * t))
		var tone := NOODLE.lerp(NOODLE_TIP, 0.3 * (i % 3))
		var ripe := 1.0 if step == 4 else 0.45 + 0.12 * step
		_tube(s, points, radii, func(t: float) -> Color:
			return KELP.lerp(tone, smoothstep(0.0, 0.35, t) * ripe).lerp(NOODLE_TIP, smoothstep(0.55, 1.0, t) * 0.8 * ripe))
		if step >= 3 and i % 5 == 0:
			s.ball(points[n / 2], Vector3(0.03, 0.036, 0.03), NOODLE_TIP, Basis.IDENTITY, 6)      # a float
		_join(k, s, Vector4(0, 0, 0, fposmod(i * 0.377, 1.0) + 0.001))


## One smooth tube along a bent line, round at the end. No seams where it turns.
static func _tube(s: Soft, points: Array, radii: Array, paint: Callable, sides := 5) -> void:
	var rings: Array = []
	var side := Vector3.ZERO
	for i in points.size():
		var along: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		side = (side - along * side.dot(along)) if side != Vector3.ZERO else along.cross(Vector3.RIGHT if absf(along.x) < 0.8 else Vector3.BACK)
		side = side.normalized()
		var up := along.cross(side)
		var ways := PackedVector3Array()
		for j in sides + 1:
			ways.append(side * cos(TAU * j / sides) + up * sin(TAU * j / sides))
		rings.append(ways)
	for i in points.size() - 1:
		var c: Color = paint.call(float(i) / (points.size() - 1))
		for j in sides:
			for q: Array in [[[i, j], [i, j + 1], [i + 1, j + 1]], [[i, j], [i + 1, j + 1], [i + 1, j]]]:
				var v := PackedVector3Array()
				var n := PackedVector3Array()
				for m: Array in q:
					n.append(rings[m[0]][m[1]])
					v.append(points[m[0]] + rings[m[0]][m[1]] * float(radii[m[0]]))
				if (v[2] - v[0]).cross(v[1] - v[0]).dot(n[0] + n[1] + n[2]) < 0.0:
					v = PackedVector3Array([v[0], v[2], v[1]])
					n = PackedVector3Array([n[0], n[2], n[1]])
				s.verts.append_array(v)
				s.norms.append_array(n)
				s.cols.append_array(PackedColorArray([c, c, c]))
	s.ball(points[-1], Vector3.ONE * float(radii[-1]) * 1.05, paint.call(1.0), Basis.IDENTITY, 4)


## Bunches of shiny green beads on short stalks.
static func _grapes(k: MeshKit, step: int) -> void:
	var size: float = [0.3, 0.52, 0.76, 0.9, 1.0][step]
	var s := Soft.new()
	var stalks: int = [2, 3, 4, 5, 6][step]
	for i in stalks:
		var a := i * 2.4
		var foot := Vector3(cos(a), 0, sin(a)) * 0.032 * sqrt(i)
		var tip := foot * (2.4 + 0.3 * (i % 2)) + Vector3.UP * (0.3 + 0.07 * (i % 3)) * size
		k.rod(foot, tip, 0.012, 0.009, 5, GRAPE.darkened(0.28), false)
		var beads := 4 + step + step / 2
		for j in beads:
			var t := 0.18 + 0.86 * float(j) / beads
			var b := j * 2.4 + i
			var r := (0.018 + 0.0068 * step) * (1.0 - 0.38 * t) * (1.05 if step == 4 else 0.9)
			var at := foot.lerp(tip, t) + Vector3(cos(b), 0.1, sin(b)) * r * 1.05
			var c := GRAPE.lerp(GRAPE_TIP, 0.25 + 0.55 * t)
			s.ball(at, Vector3.ONE * r, _glow(c, 0.16) if step == 4 else c.lerp(Color("7fae6a"), 0.35), Basis.IDENTITY, 4)
			if step == 4 and j % 3 == 0:
				s.ball(at + Vector3(-0.3, 0.55, 0.45) * r, Vector3.ONE * r * 0.27, _glow(Color("f4fff4"), 0.5), Basis.IDENTITY, 3)
	_join(k, s)


## Bowed ears of round pearls that light up the bed.
static func _barley(k: MeshKit, step: int) -> void:
	var size: float = [0.26, 0.48, 0.74, 0.93, 1.0][step]
	var s := Soft.new()
	var stalks: int = [3, 4, 5, 6, 6][step]
	for i in stalks:
		var a := i * 2.4 + 0.4
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * 0.03
		var knee := foot + out * 0.05 * size + Vector3.UP * (0.5 + 0.09 * (i % 3)) * size
		k.rod(foot, knee, 0.012, 0.009, 5, BARLEY_LEAF, false)
		s.drop(foot + Vector3.UP * 0.02, foot + (out.rotated(Vector3.UP, 0.8) * 0.17 + Vector3.UP * 0.25) * size, 0.026 * size + 0.006, 0.009, BARLEY_LEAF.lightened(0.12 * (i % 2)))
		if step < 2:
			continue
		var pearls := 3 if step == 2 else (6 if step == 3 else 8)
		for j in pearls:
			var t := float(j) / maxf(1.0, pearls - 1.0)
			var bow := knee + out * (0.15 * t) * size + Vector3.UP * (0.13 * sin(t * 2.4) - 0.05 * t) * size
			var r := (0.018 if step == 2 else (0.024 if step == 3 else 0.031)) * (1.0 - 0.25 * absf(t - 0.4))
			var c := BARLEY.lerp(Color("ffeccb"), 0.6 * (j % 2))
			s.ball(bow + out.cross(Vector3.UP) * 0.013 * (1.0 if j % 2 else -1.0) * float(step > 2), Vector3.ONE * r, _glow(c, 0.34) if step == 4 else _glow(c.lerp(BARLEY_LEAF, 0.35 if step == 2 else 0.15), 0.2), Basis.IDENTITY, 4)
	_join(k, s)


## Wild ones, for Harvest.
static func node(k: MeshKit, kind: String) -> bool:
	if kind != SeaCrops.WILD_BARLEY:
		return false
	for i in 3:
		var part := MeshKit.new()
		_barley(part, 4)
		_place(k, part, Vector3(cos(i * 2.1) * 0.2, 0, sin(i * 2.1) * 0.2) * float(i > 0), 1.25 - 0.2 * i, i * 1.4)
	return true


static func node_material(kind: String, otherwise: Material) -> Material:
	return material(Mode.GLOW) if kind == SeaCrops.WILD_BARLEY else otherwise


static func _place(k: MeshKit, part: MeshKit, at: Vector3, size: float, turn: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at)
	k.verts.append_array(xf * part.verts)
	k.norms.append_array(Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO) * part.norms)
	k.cols.append_array(part.cols)
	if k.parts:
		if part.parts:
			k._moves.append_array(part._moves)
		else:
			for i in part.verts.size():
				k._moves.append_array([0.0, 0.0, 0.0, 0.0])


# ------------------------------------------------------------------ in the pack and the paw

static func item(k: MeshKit, id: String) -> bool:
	if id not in ITEMS:
		return false
	var s := Soft.new()
	match id:
		"noodle_kelp":
			# A tied bunch.
			for i in 9:
				var a := (i - 4) * 0.13
				var x := (i - 4) * 0.035
				s.chain([Vector3(x * 0.6, -0.42, 0.03 * (i % 3)), Vector3(x * 0.4, -0.12, 0.02), Vector3(x + a * 0.5, 0.18, 0.03 * (i % 2)), Vector3(x * 1.6 + a, 0.42 - absf(a) * 0.25, -0.02)], [0.032, 0.034, 0.036, 0.022], func(j: int) -> Color: return [KELP, NOODLE, NOODLE_TIP][j])
			s.ring(Vector3(0, -0.13, 0.02), Vector2(0.15, 0.08), 0.032, ROPE)
		"sea_grapes":
			var part := MeshKit.new()
			_grapes(part, 4)
			_place(k, part, Vector3(0, -0.36, 0), 1.9, 0.4)
		"pearl_barley":
			for i in 3:
				var x := (i - 1) * 0.17
				var top := Vector3(x * 1.5, 0.06, 0)
				s.limb(Vector3(x * 0.3, -0.45, 0), top, 0.022, 0.018, BARLEY_LEAF, true, 6)
				for j in 7:
					var t := j / 6.0
					s.ball(top + Vector3(0.028 * (1 if j % 2 else -1) + x * 0.3 * t, 0.36 * t, 0.02 * (j % 2)), Vector3.ONE * (0.062 - 0.02 * t), _glow(BARLEY.lerp(CREAM, 0.4 * (j % 2)), 0.42), Basis.IDENTITY, 6)
			s.ring(Vector3(0, -0.25, 0), Vector2(0.09, 0.06), 0.03, ROPE)
		"seed_noodle_kelp", "seed_sea_grapes", "seed_pearl_barley":
			# A little clam that opens on what grows from it.
			var tone: Color = {"seed_noodle_kelp": NOODLE, "seed_sea_grapes": GRAPE, "seed_pearl_barley": BARLEY}[id]
			_scallop(s, Vector3(0, -0.2, 0.05), 0.4, 0.17, tone.darkened(0.12), LIP, Basis.IDENTITY)
			_scallop(s, Vector3(0, 0.11, -0.16), 0.4, 0.17, tone.darkened(0.12), LIP, Basis(Vector3.RIGHT, -1.15) * Basis(Vector3.BACK, PI))
			for i in 3:
				s.ball(Vector3(-0.15 + 0.15 * i, -0.08 + 0.05 * (i % 2), 0.09), Vector3(0.075, 0.09, 0.075), _glow(tone.lightened(0.18), 0.35), Basis.IDENTITY, 6)
		"sea_pearl":
			_scallop(s, Vector3(0, -0.26, 0), 0.36, 0.15, SHELL, LIP, Basis.IDENTITY)
			s.ball(Vector3(0, -0.02, 0), Vector3.ONE * 0.22, _glow(PEARL, 0.4), Basis.IDENTITY, 10)
			s.ball(Vector3(-0.07, 0.09, 0.14), Vector3(0.06, 0.045, 0.04), _glow(Color.WHITE, 0.9), Basis.IDENTITY, 5)
		"roe":
			_scallop(s, Vector3(0, -0.22, 0), 0.44, 0.16, SHELL_PALE, LIP, Basis.IDENTITY)
			for i in 17:
				var a := i * 2.4
				var r := 0.075 * sqrt(i)
				var at := Vector3(cos(a) * r, 0.02 - r * r * 1.4, sin(a) * r)
				s.ball(at, Vector3.ONE * 0.08, _glow(Color("ffa24f").lerp(Color("ffd07a"), 0.3 * (i % 3)), 0.28), Basis.IDENTITY, 6)
				s.ball(at + Vector3(-0.02, 0.05, 0.04), Vector3.ONE * 0.02, _glow(Color("fff6dd"), 0.5), Basis.IDENTITY, 4)
		"kelp_noodles":
			# A bowl of them, from the same hands as the kitchen's plates.
			var bowl := MeshKit.new()
			DishLooks._plate(bowl, true, Color("76aca0"))
			bowl.blob(Vector3(0, 0.123, 0), Vector3(0.36, 0.038, 0.36), Color("b98a4a"), 6, 24)
			DishLooks._serve(bowl, "noodles", Color("b98a4a"), NOODLE_TIP, 0.151)
			_place(k, bowl, Vector3(0, -0.12, 0), 1.0, 0.0)
	_join(k, s)
	return true


## Sea grapes under the shrimps on their plate, for DishLooks.
static func grape_bed(k: MeshKit) -> void:
	for i in 34:
		var a := i * 2.4
		var r := 0.052 * sqrt(i)
		var at := Vector3(cos(a) * r, 0.05 + 0.012 * (i % 3), sin(a) * r)
		k.blob(at, Vector3.ONE * (0.032 + 0.006 * (i % 2)), GRAPE.lightened(0.08 * (i % 3)), 5, 8)


## Noodle kelp looped over the end of a stick.
static func on_stick() -> ArrayMesh:
	return mesh("on_stick", func(k: MeshKit) -> void:
		var s := Soft.new()
		for i in 9:
			var z := -0.15 + 0.024 * i
			var points: Array = []
			var radii: Array = []
			for j in 9:
				var t := j / 8.0
				var a := PI * t
				var down := absf(t - 0.5) * 2.0
				points.append(Vector3(cos(a) * (0.036 + 0.02 * (i % 2)) * (1.0 + 0.5 * down), 0.05 + sin(a) * 0.02 - down * down * (0.19 + 0.03 * (i % 3)), z + 0.012 * sin(j * 1.7 + i)))
				radii.append(0.017)
			_tube(s, points, radii, func(t: float) -> Color: return NOODLE.lerp(NOODLE_TIP, absf(t - 0.5) * 2.0))
		_join(k, s))


# ------------------------------------------------------------------ shells and clay

## Half a scallop lying open side up: fluted outside, pale inside.
static func _scallop(s: Soft, at: Vector3, r: float, deep: float, out_: Color, in_: Color, turn: Basis) -> void:
	var outside: Array = []
	var inside: Array = []
	for i in 6:
		var t := i / 5.0 * PI * 0.5
		outside.append(Vector2(r * sin(t), -deep * cos(t)))
		inside.append(Vector2(r * 0.985 * sin(t), -deep * 0.84 * cos(t) + 0.004))
	_turned(s, at, outside, func(i: int, j: int) -> Color: return out_.lerp(out_.lightened(0.3), 0.6 if j % 3 == 1 else 0.0).lerp(in_, 0.3 * float(i > 3)), false, 0.86, 11, 33, turn)
	_turned(s, at, inside, func(i: int, _j: int) -> Color: return in_.lerp(out_, 0.12 * (4 - i) / 4.0), true, 0.86, 11, 33, turn)


## Something round and hollow from [radius, height] pairs, going up its outside and, when
## `inner`, down its inside. The side it's seen from follows from that, so a rim never
## flickers between its two faces.
static func _turned(s: Soft, at: Vector3, points: Array, paint: Callable, inner := false, oval := 1.0, flutes := 0, sides := 28, turn := Basis.IDENTITY) -> void:
	var rows: Array = []
	var norms: Array = []
	for i in points.size():
		var along: Vector2 = points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		var out_ := Vector2(along.y, -along.x).normalized() * (-1.0 if inner else 1.0)
		var row := PackedVector3Array()
		var ways := PackedVector3Array()
		for j in sides + 1:
			var a := TAU * j / sides
			var p: Vector2 = points[i]
			var wide := p.x * (1.0 + (0.035 * cos(a * flutes) if flutes > 0 else 0.0))
			row.append(at + turn * Vector3(cos(a) * wide, p.y, sin(a) * wide * oval))
			ways.append((turn * Vector3(cos(a) * out_.x * oval, out_.y, sin(a) * out_.x)).normalized())
		rows.append(row)
		norms.append(ways)
	for i in rows.size() - 1:
		for j in sides:
			var c: Color = paint.call(i, j)
			for tri: Array in [[[i, j], [i, j + 1], [i + 1, j + 1]], [[i, j], [i + 1, j + 1], [i + 1, j]]]:
				var v: Array = tri.map(func(q: Array) -> Vector3: return rows[q[0]][q[1]])
				var n: Array = tri.map(func(q: Array) -> Vector3: return norms[q[0]][q[1]])
				if (v[2] - v[0]).cross(v[1] - v[0]).dot(n[0] + n[1] + n[2]) < 0.0:
					v = [v[0], v[2], v[1]]
					n = [n[0], n[2], n[1]]
				s.verts.append_array(PackedVector3Array(v))
				s.norms.append_array(PackedVector3Array(n))
				s.cols.append_array(PackedColorArray([c, c, c]))


## A soft round edge that follows the same flutes.
static func _rim(s: Soft, at: Vector3, r: float, thick: float, c: Color, oval := 1.0, flutes := 0, sides := 28) -> void:
	var ring := func(i: int) -> Array:
		var a := TAU * i / sides
		var wide := r * (1.0 + (0.035 * cos(a * flutes) if flutes > 0 else 0.0))
		return [at + Vector3(cos(a) * wide, 0, sin(a) * wide * oval), Vector3(cos(a), 0, sin(a))]
	for i in sides:
		var one: Array = ring.call(i)
		var two: Array = ring.call(i + 1)
		for j in 7:
			var b := TAU * j / 7.0
			var d := TAU * (j + 1) / 7.0
			var n := [one[1] * cos(b) + Vector3.UP * sin(b), two[1] * cos(b) + Vector3.UP * sin(b), two[1] * cos(d) + Vector3.UP * sin(d), one[1] * cos(d) + Vector3.UP * sin(d)]
			var v := [one[0] + n[0] * thick, two[0] + n[1] * thick, two[0] + n[2] * thick, one[0] + n[3] * thick]
			for q: Array in [[0, 1, 2], [0, 2, 3]]:
				var flip: bool = (v[q[2]] - v[q[0]]).cross(v[q[1]] - v[q[0]]).dot(n[q[0]] + n[q[1]] + n[q[2]]) < 0.0
				for m: int in ([q[0], q[2], q[1]] if flip else q):
					s.verts.append(v[m])
					s.norms.append(n[m])
					s.cols.append(c)


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		SeaCrops.BED: _reef_planter(k)
		GrowShelf.KIND: _shelf(k)
		SeaAnimals.ROPE: _rope_frame(k)
		SeaAnimals.PEN: _pen(k)
		SeaAnimals.SNAIL: _snail_house(k)
		SeaAnimals.CLAM: _clam(k)
		_: return false
	return true


## The whole thing for icons and the ghost, with what usually moves in it.
static func sample(kind: String) -> ArrayMesh:
	return mesh("sample/" + kind, _whole.bind(kind))


static func _whole(k: MeshKit, kind: String) -> void:
	build(k, kind)
	match kind:
		SeaCrops.BED:
			for i in Garden.PLACES:
				_copy(k, sand(false), Garden.center(i, kind))
		GrowShelf.KIND:
			_copy(k, shelf_lamp())
			for i in Garden.PLACES:
				_copy(k, moss(false), Garden.center(i, kind))
		SeaAnimals.ROPE:
			_copy(k, ropes(6, false))
		SeaAnimals.PEN:
			_copy(k, net())


static func _copy(k: MeshKit, from: ArrayMesh, at := Vector3.ZERO) -> void:
	var arrays := from.surface_get_arrays(0)
	for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		k.verts.append(v + at)
	k.norms.append_array(arrays[Mesh.ARRAY_NORMAL])
	k.cols.append_array(arrays[Mesh.ARRAY_COLOR])
	if k.parts:
		for i in arrays[Mesh.ARRAY_VERTEX].size():
			k._moves.append_array([0.0, 0.0, 0.0, 0.0])


## A great fluted shell full of sand, on round stones.
static func _reef_planter(k: MeshKit) -> void:
	var s := Soft.new()
	var paint := func(i: int, j: int) -> Color:
		return SHELL.lerp(SHELL_PALE, (0.62 if (j / 3) % 2 else 0.08) + 0.05 * i)
	_turned(s, Vector3.ZERO, [Vector2(0.45, 0.05), Vector2(0.72, 0.07), Vector2(0.92, 0.16), Vector2(1.03, 0.29), Vector2(1.06, 0.41)], paint, false, 0.64, 14, 84)
	_rim(s, Vector3(0, 0.405, 0), 1.035, 0.052, LIP, 0.64, 14, 84)
	# Sand to just under the rim.
	_turned(s, Vector3.ZERO, [Vector2(0.001, 0.387), Vector2(0.3, 0.385), Vector2(0.7, 0.375), Vector2(1.02, 0.352)], func(i: int, _j: int) -> Color: return SAND.darkened(0.05 - 0.02 * i), true, 0.64, 14, 42)
	for i in 5:
		var a := TAU * (i + 0.5) / 5.0
		s.ball(Vector3(cos(a) * 0.72, 0.055, sin(a) * 0.44), Vector3(0.21, 0.1, 0.17), Pieces.STONE.lightened(0.08 + 0.05 * (i % 2)), Basis(Vector3.UP, i * 1.1), 7)
		# More stones underneath, for where the floor slopes away.
		s.ball(Vector3(cos(a) * 0.74, -0.13, sin(a) * 0.45), Vector3(0.18, 0.16, 0.15), Pieces.STONE.darkened(0.04), Basis(Vector3.UP, i * 0.7), 6)
	_join(k, s)


static func sand(rich: bool) -> ArrayMesh:
	return mesh("sand%s" % rich, func(k: MeshKit) -> void:
		var s := Soft.new()
		var c := SAND_RICH if rich else SAND
		s.ball(Vector3(0, -0.012, 0), Vector3(0.23, 0.035, 0.19), c, Basis.IDENTITY, 6)
		for i in 5:
			var a := i * 2.4 + 0.5
			var r := 0.06 + 0.026 * i
			if rich:
				s.ball(Vector3(cos(a) * r, 0.016 - r * 0.05, sin(a) * r), Vector3(0.024, 0.01, 0.018), [LIP, SHELL, MUSSEL_LIGHT][i % 3], Basis(Vector3.UP, a), 4)
			else:
				s.ball(Vector3(cos(a) * r, 0.014 - r * 0.06, sin(a) * r), Vector3(0.02, 0.009, 0.02), c.lightened(0.2), Basis.IDENTITY, 4)
		_join(k, s))


## Two mossy troughs on a bent copper frame.
static func _shelf(k: MeshKit) -> void:
	var s := Soft.new()
	for x: float in [-0.86, 0.86]:
		# Each side is one long hairpin of pipe with ball feet.
		s.chain([Vector3(x, 0.06, -0.22), Vector3(x, 1.74, -0.2), Vector3(x, 1.98, -0.12), Vector3(x, 2.07, 0.0), Vector3(x, 1.98, 0.12), Vector3(x, 1.74, 0.2), Vector3(x, 0.06, 0.22)], [0.03, 0.03, 0.03, 0.03, 0.03, 0.03, 0.03], func(i: int) -> Color: return COPPER.lightened(0.05 * (i % 2)))
		for z: float in [-0.22, 0.22]:
			s.ball(Vector3(x, 0.05, z), Vector3(0.065, 0.05, 0.065), COPPER.darkened(0.18), Basis.IDENTITY, 6)
	s.limb(Vector3(-0.86, 2.07, 0), Vector3(0.86, 2.07, 0), 0.026, 0.026, COPPER, true, 8)
	for y: float in GrowShelf.ROWS:
		# A trough like half a bean pod.
		var rows: Array = []
		for i in 9:
			var t := i / 8.0
			var x := -0.82 + 1.64 * t
			var fat := pow(sin(PI * clampf(t * 0.94 + 0.03, 0.0, 1.0)), 0.32)
			var row: Array[Vector3] = []
			for j in 9:
				var a := PI * j / 8.0
				row.append(Vector3(x, y + 0.02 - sin(a) * 0.2 * fat, cos(a) * 0.235 * fat))
			rows.append(row)
		s.sheet(rows, func(i: int, j: int) -> Color: return Color("8fb7a4").lerp(CREAM, 0.12 * (i % 2) + 0.04 * absf(j - 4)), Vector3(0, y + 0.4, 0), false, true)
		s.limb(Vector3(-0.72, y + 0.025, 0.225), Vector3(0.72, y + 0.025, 0.225), 0.022, 0.022, CREAM, true, 8)
		s.limb(Vector3(-0.72, y + 0.025, -0.225), Vector3(0.72, y + 0.025, -0.225), 0.022, 0.022, CREAM, true, 8)
		for i in 11:
			var x := -0.7 + 0.14 * i
			s.ball(Vector3(x, y - 0.012, 0.03 * sin(i * 2.3)), Vector3(0.105, 0.035, 0.19), MOSS.lightened(0.05 * (i % 3)), Basis.IDENTITY, 5)
		for x: float in [-0.86, 0.86]:
			s.limb(Vector3(x, y - 0.02, -0.21), Vector3(x, y - 0.02, 0.21), 0.022, 0.022, COPPER.darkened(0.08), true, 7)
	# Leaves climb one side. It's a garden, after all.
	for i in 7:
		var y := 0.25 + 0.22 * i
		s.ball(Vector3(-0.86 + 0.03 * sin(i * 2.0), y, 0.215 + 0.02 * cos(i * 1.7)), Vector3(0.05, 0.036, 0.016), MOSS.lightened(0.16 + 0.05 * (i % 2)), Basis(Vector3.BACK, 0.7 * (1.0 if i % 2 else -1.0)), 5)
	_join(k, s)


## A glass bar over each trough. How bright it is comes from the grid.
static func shelf_lamp() -> ArrayMesh:
	return mesh("shelf_lamp", func(k: MeshKit) -> void:
		var s := Soft.new()
		for y: float in GrowShelf.LAMPS:
			s.limb(Vector3(-0.6, y, 0), Vector3(0.6, y, 0), 0.034, 0.034, _glow(Color("ffc48e"), 0.55), true, 10)
			for x: float in [-0.64, 0.64]:
				s.ball(Vector3(x, y, 0), Vector3(0.05, 0.05, 0.05), COPPER, Basis.IDENTITY, 6)
				s.limb(Vector3(x, y, 0), Vector3(x, y + 0.09, 0), 0.012, 0.012, COPPER.darkened(0.1), true, 6)
		_join(k, s))


static func moss(rich: bool) -> ArrayMesh:
	return mesh("moss%s" % rich, func(k: MeshKit) -> void:
		var s := Soft.new()
		var c := Color("6b5540") if rich else Color("8a6b50")
		s.ball(Vector3(0, -0.02, 0), Vector3(0.15, 0.045, 0.13), c, Basis.IDENTITY, 6)
		for i in 4:
			var a := i * 2.4
			s.ball(Vector3(cos(a) * 0.09, 0.012, sin(a) * 0.075), Vector3(0.022, 0.01, 0.018), c.lightened(0.22 if rich else 0.12), Basis.IDENTITY, 4)
		_join(k, s))


# ------------------------------------------------------------------ mussels

static func _rope_frame(k: MeshKit) -> void:
	var s := Soft.new()
	for x: float in [-0.92, 0.92]:
		var lean := -0.06 * signf(x)
		s.chain([Vector3(x, -0.35, 0), Vector3(x + lean * 0.4, 0.9, 0.02), Vector3(x + lean, 1.98, 0)], [0.075, 0.066, 0.056], func(_i: int) -> Color: return DRIFT.lightened(0.04))
		s.ball(Vector3(x, -0.1, 0), Vector3(0.24, 0.25, 0.21), Pieces.STONE.lightened(0.1), Basis(Vector3.UP, x), 7)
		s.ball(Vector3(x * 1.17, 0.02, 0.17), Vector3(0.13, 0.08, 0.12), Pieces.STONE, Basis.IDENTITY, 6)
		s.ring(Vector3(x + lean, 1.86, 0), Vector2(0.075, 0.075), 0.024, ROPE)
	s.chain([Vector3(-1.05, 1.88, 0), Vector3(0, 1.93, 0.01), Vector3(1.05, 1.88, 0)], [0.05, 0.056, 0.05], func(_i: int) -> Color: return DRIFT.lightened(0.09))
	_join(k, s)


const ROPES := [-0.52, 0.0, 0.52]


## Three ropes with `n` bunches of mussels on them, 0 to 6, and one shell that shows a pearl.
static func ropes(n: int, pearl: bool) -> ArrayMesh:
	return mesh("ropes%d%s" % [n, pearl], func(k: MeshKit) -> void:
		k.parts = true
		for i in 3:
			var x: float = ROPES[i]
			var s := Soft.new()
			k.away = Vector3(x, 1.9, 0)
			k.part = 0.2 + 0.3 * i
			for j in 7:
				k.rod(Vector3(x, 1.9 - 0.215 * j, 0), Vector3(x, 1.9 - 0.215 * (j + 1), 0), 0.022, 0.019, 6, ROPE.darkened(0.12 * (j % 2)), false)
			s.ball(Vector3(x, 0.37, 0), Vector3(0.055, 0.06, 0.055), ROPE.darkened(0.08), Basis.IDENTITY, 6)
			for bunch in 2:
				var here := bunch * 3 + i
				var at := Vector3(x, 1.42 - 0.62 * bunch, 0)
				if here >= n:
					# Tiny ones to come.
					for j in 5:
						var a := j * 2.4
						s.ball(at + Vector3(cos(a) * 0.032, -0.05 * j + 0.1, sin(a) * 0.032), Vector3(0.018, 0.026, 0.013), MUSSEL_LIGHT, Basis(Vector3.UP, -a), 4)
					continue
				for j in 11:
					var a := j * 2.4
					var y := 0.2 - 0.04 * j
					var fat := 0.055 + 0.035 * sin(PI * (j + 0.5) / 11.0)
					var out := Vector3(cos(a), 0, sin(a))
					var turn := Basis(Vector3.UP, -a + PI / 2) * Basis(Vector3.RIGHT, 0.55) * Basis(Vector3.BACK, 0.4 * sin(j * 1.9))
					var place := at + out * fat + Vector3.UP * y
					s.ball(place, Vector3(0.052, 0.095, 0.037), MUSSEL.lerp(MUSSEL_LIGHT, 0.25 * (j % 3)), turn, 5)
					s.ball(place + out * 0.012 - Vector3.UP * 0.006, Vector3(0.035, 0.082, 0.032), ORANGE if j % 4 == 1 else MUSSEL_LIGHT.lightened(0.12), turn, 4)
			if pearl and i == 1:
				var at := Vector3(x, 1.0, 0.11)
				_scallop(s, at, 0.115, 0.055, MUSSEL, MUSSEL.lerp(LIP, 0.45), Basis(Vector3.RIGHT, 1.25))
				s.ball(at + Vector3(0, -0.012, 0.026), Vector3.ONE * 0.036, _glow(Color("ffe6ef"), 0.45), Basis.IDENTITY, 7)
			_join(k, s, Vector4(x, 1.9, 0, 0.2 + 0.3 * i)))


# ------------------------------------------------------------------ the round pen

const PEN_R := 1.6


static func _pen(k: MeshKit) -> void:
	var s := Soft.new()
	for i in 8:
		var a := TAU * i / 8.0
		var out := Vector3(cos(a), 0, sin(a))
		s.chain([out * PEN_R - Vector3.UP * 0.45, out * (PEN_R + 0.02) + Vector3.UP * 0.7, out * (PEN_R + 0.07) + Vector3.UP * 1.36], [0.06, 0.055, 0.045], func(_j: int) -> Color: return DRIFT.lightened(0.07))
		s.ball(out * (PEN_R + 0.075) + Vector3.UP * 1.44, Vector3.ONE * 0.088, [ORANGE, CREAM][i % 2], Basis.IDENTITY, 7)
		s.ball(out * (PEN_R + 0.03) - Vector3.UP * 0.14, Vector3(0.17, 0.25, 0.15), Pieces.STONE.lightened(0.06 * (i % 3)), Basis(Vector3.UP, a), 6)
	# A stone table in the middle for the food, and tufts to nose about in.
	s.ball(Vector3(0, 0.03, 0), Vector3(0.3, 0.16, 0.27), Pieces.STONE.lightened(0.12), Basis(Vector3.UP, 0.4), 8)
	_scallop(s, Vector3(0, 0.29, 0), 0.27, 0.11, SHELL, LIP, Basis.IDENTITY)
	for i in 7:
		var a := i * 2.4 + 0.7
		var r := 0.75 + 0.12 * (i % 4)
		var foot := Vector3(cos(a) * r, -0.02, sin(a) * r)
		s.ball(foot, Vector3(0.1, 0.05, 0.09), Pieces.STONE.lightened(0.05 * (i % 3)), Basis(Vector3.UP, i), 6)
		for j in 3:
			s.drop(foot, foot + Vector3(0.09 * cos(j * 2.1 + i), 0.24 + 0.07 * j, 0.09 * sin(j * 2.1 + i)), 0.032, 0.02, [GRAPE.darkened(0.2), KELP.lightened(0.1), GRAPE.darkened(0.05)][j], true)
	_join(k, s)


## Rope net between the posts, low enough to look over.
static func net() -> ArrayMesh:
	return mesh("net", func(k: MeshKit) -> void:
		var s := Soft.new()
		for ring: Vector2 in [Vector2(PEN_R - 0.02, 0.1), Vector2(PEN_R + 0.03, 1.28)]:
			s.ring(Vector3(0, ring.y, 0), Vector2(ring.x, ring.x), 0.032, ROPE)
		_join(k, s)
		var lines := 34
		for way: float in [-1.0, 1.0]:
			for i in lines:
				var last := Vector3.INF
				for j in 7:
					var t := j / 6.0
					var a := TAU * i / lines + way * t * 0.62
					var r := PEN_R + 0.05 * sin(t * PI) + 0.03 * t
					var at := Vector3(cos(a) * r, 0.1 + 1.18 * t, sin(a) * r)
					if last.is_finite():
						k.rod(last, at, 0.0075, 0.0075, 4, ROPE.lightened(0.1), false)
					last = at)


## What the fish left in the shell on the stone.
static func roe_heap(n: int) -> ArrayMesh:
	n = clampi(n, 1, 6)
	return mesh("roe%d" % n, func(k: MeshKit) -> void:
		var s := Soft.new()
		for i in n * 3:
			var a := i * 2.4
			var r := 0.036 * sqrt(i)
			s.ball(Vector3(cos(a) * r, 0.25 + 0.02 * (i % 2) - r * 0.1, sin(a) * r), Vector3.ONE * 0.036, _glow(Color("ffa24f").lerp(Color("ffd07a"), 0.3 * (i % 3)), 0.35), Basis.IDENTITY, 5)
		_join(k, s))


# ------------------------------------------------------------------ the seahorse

## A small round seahorse that hangs about in a tidy bed. Looks along -Z.
static func seahorse() -> ArrayMesh:
	return mesh("seahorse", func(k: MeshKit) -> void:
		k.parts = true
		var s := Soft.new()
		var gold := Color("ffb05c")
		var pale := Color("ffe2b0")
		# Belly, neck and a tail that curls forward under it.
		s.chain([Vector3(0, 0.30, -0.02), Vector3(0, 0.22, 0.025), Vector3(0, 0.14, 0.02), Vector3(0, 0.075, 0.0), Vector3(0, 0.03, -0.022), Vector3(0, 0.012, -0.056), Vector3(0, 0.03, -0.08), Vector3(0, 0.05, -0.066)], [0.04, 0.052, 0.058, 0.04, 0.026, 0.018, 0.013, 0.01], func(i: int) -> Color: return gold.lightened(0.09 * (i % 2)))
		s.ball(Vector3(0, 0.17, -0.02), Vector3(0.042, 0.07, 0.036), pale, Basis.IDENTITY, 6)
		s.ball(Vector3(0, 0.345, -0.03), Vector3(0.05, 0.05, 0.056), gold, Basis.IDENTITY, 8)
		s.limb(Vector3(0, 0.33, -0.07), Vector3(0, 0.318, -0.125), 0.021, 0.018, pale, true, 7)
		for i in 3:
			s.drop(Vector3(0, 0.375 - 0.05 * i, 0.0 + 0.02 * i), Vector3(0, 0.425 - 0.055 * i, 0.045 + 0.024 * i), 0.018, 0.012, Color("ff8a70"), true)
		for x: float in [-1.0, 1.0]:
			s.ball(Vector3(0.036 * x, 0.355, -0.058), Vector3.ONE * 0.018, INK, Basis.IDENTITY, 6)
			s.ball(Vector3(0.042 * x, 0.363, -0.07), Vector3.ONE * 0.006, Color.WHITE, Basis.IDENTITY, 4)
			s.ball(Vector3(0.044 * x, 0.333, -0.052), Vector3(0.012, 0.009, 0.012), Color("ff9aa0"), Basis.IDENTITY, 4)
		_join(k, s)
		var fin := Soft.new()
		fin.drop(Vector3(0, 0.19, 0.06), Vector3(0, 0.21, 0.135), 0.035, 0.008, Color("ffd9c0"), true, Vector3.RIGHT)
		_join(k, fin, Vector4(0, 0.19, 0.06, 1.0)))


# ------------------------------------------------------------------ the snail

static func _snail_house(k: MeshKit) -> void:
	var s := Soft.new()
	# A mossy dish with a tiny snail-shell tower to sleep in.
	_turned(s, Vector3.ZERO, [Vector2(0.17, 0.0), Vector2(0.235, 0.02), Vector2(0.26, 0.08)], func(i: int, _j: int) -> Color: return CLAY.lightened(0.07 * i), false, 1.0, 0, 24)
	_rim(s, Vector3(0, 0.083, 0), 0.25, 0.024, CLAY.lightened(0.16), 1.0, 0, 24)
	for i in 8:
		var a := i * 2.4
		s.ball(Vector3(cos(a) * 0.055 * sqrt(i), 0.08, sin(a) * 0.055 * sqrt(i)), Vector3(0.085, 0.035, 0.08), MOSS.lightened(0.06 * (i % 3)), Basis.IDENTITY, 5)
	_spiral(s, Vector3(0.0, 0.25, 0.03), 0.15, SNAIL.lightened(0.1), Basis(Vector3.UP, PI / 2 + 0.35))
	s.ball(Vector3(0.02, 0.15, -0.11), Vector3(0.05, 0.06, 0.03), Color("5a3b38"), Basis.IDENTITY, 6)
	for i in 3:
		var x := -0.14 + 0.1 * i
		s.limb(Vector3(x, 0.09, 0.12 - 0.03 * i), Vector3(x, 0.17, 0.12 - 0.03 * i), 0.009, 0.007, CREAM, true, 5)
		s.ball(Vector3(x, 0.18, 0.12 - 0.03 * i), Vector3(0.028, 0.018, 0.028), Color("f2a65e"), Basis.IDENTITY, 5)
	_join(k, s)


## A fat snail shell: rings that shrink as they curl in.
static func _spiral(s: Soft, at: Vector3, r: float, c: Color, turn: Basis) -> void:
	var points: Array = []
	var radii: Array = []
	for i in 17:
		var t := i / 16.0
		var a := t * TAU * 1.75
		var far := r * (0.62 * (1.0 - t))
		points.append(at + turn * Vector3(r * 0.2 * t, sin(a) * far, cos(a) * far))
		radii.append(r * lerpf(0.5, 0.17, t))
	s.chain(points, radii, func(i: int) -> Color: return c if i % 4 < 2 else c.lerp(Color("ffd49a"), 0.8))


## Crawls along -Z with its shell on top.
static func snail() -> ArrayMesh:
	return mesh("snail", func(k: MeshKit) -> void:
		k.parts = true
		var s := Soft.new()
		var skin := Color("ffe0b8")
		s.drop(Vector3(0, 0.03, -0.13), Vector3(0, 0.02, 0.24), 0.062, 0.032, skin.darkened(0.04), false, Vector3.UP)
		s.ball(Vector3(0, 0.055, -0.13), Vector3(0.058, 0.055, 0.075), skin, Basis.IDENTITY, 7)
		_spiral(s, Vector3(-0.012, 0.145, 0.02), 0.125, SNAIL, Basis.IDENTITY)
		for x: float in [-1.0, 1.0]:
			s.ball(Vector3(0.036 * x, 0.05, -0.185), Vector3(0.017, 0.011, 0.01), Color("f6a0a8"), Basis.IDENTITY, 4)
		s.ball(Vector3(0, 0.043, -0.203), Vector3(0.016, 0.005, 0.005), Color("8a5a4a"), Basis.IDENTITY, 4)
		_join(k, s)
		for x: float in [-1.0, 1.0]:
			var horn := Soft.new()
			var foot := Vector3(0.026 * x, 0.09, -0.16)
			horn.limb(foot, foot + Vector3(0.022 * x, 0.075, -0.03), 0.01, 0.009, skin, true, 6)
			horn.ball(foot + Vector3(0.024 * x, 0.088, -0.034), Vector3.ONE * 0.021, INK, Basis.IDENTITY, 6)
			horn.ball(foot + Vector3(0.02 * x, 0.096, -0.05), Vector3.ONE * 0.006, Color.WHITE, Basis.IDENTITY, 4)
			_join(k, horn, Vector4(foot.x, foot.y, foot.z, 1.0)))


## A strip round the snail's oval on the pane. UV.x is the way round.
static func trail(wide: float, high: float) -> ArrayMesh:
	var key := "trail%.2f,%.2f" % [wide, high]
	if not _meshes.has(key):
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var steps := 48
		for i in steps:
			for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var t := float(i + q[0]) / steps
				var a := TAU * t
				var at := Vector2(cos(a) * wide, sin(a) * high)
				var out := Vector2(cos(a) / wide, sin(a) / high).normalized()
				at += out * (0.075 * (q[1] * 2.0 - 1.0))
				v.append(Vector3(at.x, at.y, 0.004))
				uv.append(Vector2(t, q[1]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_TEX_UV] = uv
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_meshes[key] = made
	return _meshes[key]


# ------------------------------------------------------------------ the pearl light

static func _clam(k: MeshKit) -> void:
	k.parts = true
	var s := Soft.new()
	s.ball(Vector3(0.01, -0.08, 0), Vector3(0.22, 0.13, 0.19), Pieces.STONE, Basis.IDENTITY, 7)
	s.ball(Vector3(0, 0.02, 0), Vector3(0.24, 0.07, 0.2), Pieces.STONE.lightened(0.1), Basis.IDENTITY, 7)
	_scallop(s, Vector3(0, 0.2, 0.02), 0.27, 0.13, SHELL, Color("f2cdbd"), Basis.IDENTITY)
	s.ball(Vector3(0, 0.12, 0.02), Vector3(0.19, 0.05, 0.16), Color("ee9dab"), Basis.IDENTITY, 7)
	_join(k, s)
	# The lid turns on the back of the lower shell and stands open like a book.
	var hinge := Vector3(0, 0.185, -0.2)
	var turn := Basis(Vector3.RIGHT, -1.2) * Basis(Vector3.BACK, PI)
	var lid := Soft.new()
	_scallop(lid, hinge + Basis(Vector3.RIGHT, -1.2) * Vector3(0, 0.0, 0.225), 0.27, 0.13, SHELL, Color("f2cdbd"), turn)
	_join(k, lid, Vector4(hinge.x, hinge.y, hinge.z, 1.0))
	var pearl := Soft.new()
	pearl.ball(Vector3(0, 0.225, 0.03), Vector3.ONE * 0.085, _glow(Color("ffe9c4"), 0.6), Basis.IDENTITY, 9)
	_join(k, pearl, Vector4(0, 0.225, 0.03, 2.0))


static func shut_clam() -> ArrayMesh:
	return mesh("shut_clam", func(k: MeshKit) -> void:
		var s := Soft.new()
		s.ball(Vector3(0.01, -0.08, 0), Vector3(0.22, 0.13, 0.19), Pieces.STONE, Basis.IDENTITY, 7)
		s.ball(Vector3(0, 0.02, 0), Vector3(0.24, 0.07, 0.2), Pieces.STONE.lightened(0.1), Basis.IDENTITY, 7)
		_scallop(s, Vector3(0, 0.2, 0.02), 0.27, 0.13, SHELL, LIP, Basis.IDENTITY)
		_scallop(s, Vector3(0, 0.21, 0.02), 0.27, 0.11, SHELL, LIP, Basis(Vector3.BACK, PI))
		_join(k, s))
