class_name SaunaLooks
## A barrel on its side with a doorway in front (+Z), a round window at the back, two benches and a
## fat little stove with stones on it.

const KIND := "barrel_sauna"
const WOOD := Color("c48a57")
const WOOD_LIGHT := Color("dba970")
const WOOD_DARK := Color("8f5f3e")
const INSIDE := Color("e6bf8a")
const COPPER := Color("d98f5c")
const IRON := Color("565562")
const IRON_DARK := Color("3f3e4c")
const STONES := [Color("8d8f98"), Color("a5a6ad"), Color("777985"), Color("b7b2ac")]
const TOWELS := [Color("f7f0e2"), Color("f3a9a0"), Color("8fc8d8"), Color("f4d27a")]
const GLASS := Color(0.80, 0.93, 0.95, 0.30)

const CY := 1.45                     # the middle of the barrel over the ground
const FAT := 1.51                    # its radius in the middle
const LEAN_END := 0.10               # how much less at the ends
const THICK := 0.095
const BACK := -1.60
const FRONT := 1.30                  # the front wall; the barrel goes on as a small porch
const PORCH := 1.68
const FLOOR := 0.42                  # lower down the barrel is too narrow to stand in
const BENCH := 0.87                  # how high the benches are
const DOOR_WIDE := 0.54              # half
const DOOR_HIGH := 1.72              # where its round top begins
const STOVE := Vector3(0, FLOOR, -1.10)
const PIPE := Vector3(0.64, 0, -1.26)
const PIPE_TOP := 3.36
const WINDOW := Vector2(0, 1.94)     # in the back wall
const WINDOW_R := 0.31
const LAMP := Vector3(0, 2.54, FRONT + 0.14)
const STONE_TOP := 1.13

static var _kept := {}


static func _cached(key: String, build_it: Callable) -> ArrayMesh:
	if not _kept.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		_kept[key] = k.commit()
	return _kept[key]


## The radius of the outside this far along.
static func round_at(z: float) -> float:
	var t := z / 1.65
	return FAT - LEAN_END * t * t


static func build(k: MeshKit, kind: String) -> bool:
	if kind != KIND:
		return false
	_barrel(k)
	_ends(k)
	_benches(k)
	_stove(k)
	k.soften(0.75)
	return true


static func _barrel(k: MeshKit) -> void:
	var staves := 24
	var steps := 8
	for i in staves:
		var a0 := TAU * i / staves
		var a1 := TAU * (i + 1) / staves
		var c: Color = [WOOD, WOOD_LIGHT, WOOD, WOOD.darkened(0.07), WOOD_LIGHT.darkened(0.05)][(i * 7) % 5]
		var inner := INSIDE if i % 2 else INSIDE.darkened(0.06)
		# Each stave is a little rounded, with a dark seam to the next.
		var parts := [0.0, 0.07, 0.5, 0.93, 1.0]
		for s in steps:
			var z0 := lerpf(BACK - 0.05, PORCH, float(s) / steps)
			var z1 := lerpf(BACK - 0.05, PORCH, float(s + 1) / steps)
			for j in 4:
				var u: float = parts[j]
				var v: float = parts[j + 1]
				var p := func(t: float, z: float, out: float) -> Vector3:
					var a := lerpf(a0, a1, t)
					return Vector3(sin(a) * (round_at(z) + out), CY - cos(a) * (round_at(z) + out), z)
				var hu := 0.020 * sin(PI * u) - (0.016 if u in [0.0, 1.0] else 0.0)
				var hv := 0.020 * sin(PI * v) - (0.016 if v in [0.0, 1.0] else 0.0)
				var tone: Color = c.darkened(0.22) if j in [0, 3] else c
				k.quad_out(p.call(u, z0, hu), p.call(v, z0, hv), p.call(v, z1, hv), p.call(u, z1, hu), tone, Vector3(0, CY, (z0 + z1) * 0.5))
				if j in [1, 2]:
					var a := lerpf(a0, a1, 0.5 * (j - 1))
					var b := lerpf(a0, a1, 0.5 * j)
					var q := func(angle: float, z: float) -> Vector3: return Vector3(sin(angle) * (round_at(z) - THICK), CY - cos(angle) * (round_at(z) - THICK), z)
					var far := Vector3(sin((a + b) * 0.5) * 9.0, CY - cos((a + b) * 0.5) * 9.0, (z0 + z1) * 0.5)
					k.quad_out(q.call(a, z0), q.call(b, z0), q.call(b, z1), q.call(a, z1), inner, far)
		# The ends of the boards, front and back.
		for z: float in [BACK - 0.05, PORCH]:
			var r := round_at(z)
			var p0 := Vector3(sin(a0) * r, CY - cos(a0) * r, z)
			var p1 := Vector3(sin(a1) * r, CY - cos(a1) * r, z)
			var q0 := Vector3(sin(a0) * (r - THICK), CY - cos(a0) * (r - THICK), z)
			var q1 := Vector3(sin(a1) * (r - THICK), CY - cos(a1) * (r - THICK), z)
			k.quad_out(p0, p1, q1, q0, WOOD_DARK.lightened(0.12), Vector3(0, CY, 0))
	for z: float in [-1.28, 0.02, 1.36]:
		k.hoop(Vector3(0, CY, z), round_at(z) + 0.012, 0.034, COPPER, Basis(Vector3.RIGHT, PI / 2), 48, 8)
	# Two cradles, or it would roll away.
	for z: float in [-1.02, 0.94]:
		for side: float in [-1.0, 1.0]:
			k.rod(Vector3(0.80 * side, 0.115, z - 0.17), Vector3(0.80 * side, 0.115, z + 0.17), 0.135, 0.135, 14, WOOD_DARK)
			k.blob(Vector3(0.80 * side, 0.115, z + 0.17), Vector3(0.135, 0.135, 0.05), WOOD_DARK.lightened(0.10), 5, 14)
			k.blob(Vector3(0.80 * side, 0.115, z - 0.17), Vector3(0.135, 0.135, 0.05), WOOD_DARK.lightened(0.10), 5, 14)
		k.rod(Vector3(-0.72, 0.06, z), Vector3(0.72, 0.06, z), 0.070, 0.070, 10, WOOD_DARK.darkened(0.08))


## A round wall of upright boards at this place. `hole` says from where to where it's open at an x.
static func _wall(k: MeshKit, z: float, hole: Callable) -> void:
	var r := round_at(z) - THICK * 0.6
	var board := 0.235
	var strips := 48
	for i in strips:
		var x0 := lerpf(-r, r, float(i) / strips)
		var x1 := lerpf(-r, r, float(i + 1) / strips)
		var mid := (x0 + x1) * 0.5
		var n := floori((mid + 20.0 * board) / board)
		var seam := absf(fposmod(mid, board) - board * 0.5) > board * 0.5 - 0.022
		var c: Color = ([WOOD_LIGHT, WOOD_LIGHT.darkened(0.06), WOOD.lightened(0.06)][n % 3] as Color).darkened(0.22 if seam else 0.0)
		var y0 := sqrt(maxf(0.0, r * r - x0 * x0))
		var y1 := sqrt(maxf(0.0, r * r - x1 * x1))
		var open: Vector2 = hole.call(mid)
		var bands := [[[CY - y0, CY - y1], [CY + y0, CY + y1]]] if open.y <= open.x else [[[CY - y0, CY - y1], [open.x, open.x]], [[open.y, open.y], [CY + y0, CY + y1]]]
		for band: Array in bands:
			if maxf(band[1][0], band[1][1]) <= minf(band[0][0], band[0][1]) + 0.001:
				continue
			for side: float in [-1.0, 1.0]:
				var at := z + 0.032 * side
				var tone := c if side > 0.0 or z < 0.0 else INSIDE.darkened(0.22 if seam else 0.04 * (n % 2))
				if z < 0.0 and side > 0.0:
					tone = INSIDE.darkened(0.22 if seam else 0.04 * (n % 2))
				k.quad_out(Vector3(x0, band[0][0], at), Vector3(x1, band[0][1], at), Vector3(x1, band[1][1], at), Vector3(x0, band[1][0], at), tone, Vector3(mid, CY, z - 5.0 * side))


static func _door_top(x: float) -> float:
	return DOOR_HIGH + sqrt(maxf(0.0, DOOR_WIDE * DOOR_WIDE - x * x)) * 0.80


static func _ends(k: MeshKit) -> void:
	_wall(k, FRONT, func(x: float) -> Vector2: return Vector2(FLOOR, _door_top(x)) if absf(x) < DOOR_WIDE else Vector2.ZERO)
	_wall(k, BACK + 0.10, func(x: float) -> Vector2:
		var h := sqrt(maxf(0.0, WINDOW_R * WINDOW_R - (x - WINDOW.x) ** 2))
		return Vector2(WINDOW.y - h, WINDOW.y + h) if h > 0.0 else Vector2.ZERO)
	# A thick round frame for the door, like the rim of a jar, and one for the window.
	var way: Array[Vector3] = [Vector3(-DOOR_WIDE, FLOOR + 0.02, FRONT)]
	for i in 15:
		var x := -DOOR_WIDE * cos(PI * i / 14.0)
		way.append(Vector3(x, _door_top(x), FRONT))
	way.append(Vector3(DOOR_WIDE, FLOOR + 0.02, FRONT))
	for i in way.size() - 1:
		k.rod(way[i], way[i + 1], 0.062, 0.062, 9, WOOD_DARK, false)
		k.blob(way[i + 1], Vector3.ONE * 0.062, WOOD_DARK, 5, 9)
	for z: float in [BACK + 0.055, BACK + 0.145]:
		k.hoop(Vector3(WINDOW.x, WINDOW.y, z), WINDOW_R + 0.01, 0.040, COPPER, Basis(Vector3.RIGHT, PI / 2), 28, 8)
	# The floor, a step in front of it, and two pegs with towels.
	for i in 5:
		var x := -0.64 + 0.32 * i
		Homely._soft(k, Vector3(x, FLOOR - 0.045, (BACK + PORCH) * 0.5 + 0.02), Vector3(0.322, 0.09, PORCH - BACK - 0.16), 0.022, WOOD.darkened(0.05 * (i % 2)))
	Homely._soft(k, Vector3(0, 0.105, PORCH + 0.18), Vector3(1.06, 0.21, 0.36), 0.07, WOOD_DARK.lightened(0.08))
	for side: float in [-1.0, 1.0]:
		var at := Vector3(0.86 * side, 1.80, FRONT + 0.04)
		k.rod(at, at + Vector3(0, 0.02, 0.11), 0.020, 0.024, 8, WOOD_DARK)
		k.blob(at + Vector3(0, 0.022, 0.115), Vector3.ONE * 0.034, COPPER, 5, 8)
		_towel(k, at + Vector3(0, 0.02, 0.075), TOWELS[2] if side > 0.0 else TOWELS[1])


## A towel over a peg, wider below, with a stripe.
static func _towel(k: MeshKit, at: Vector3, c: Color) -> void:
	for i in 6:
		var t0 := i / 6.0
		var t1 := (i + 1) / 6.0
		var tone := Color("fdf6e8") if i == 4 else c.darkened(0.03 * (i % 2))
		var p := func(t: float, x: float, z: float) -> Vector3: return at + Vector3(x * lerpf(0.055, 0.155, sqrt(t)), 0.03 - 0.62 * t, z + 0.018 * sin(x * 3.0 + t * 5.0))
		for j in 4:
			var u := -1.0 + 0.5 * j
			var v := u + 0.5
			k.quad_out(p.call(t0, u, 0.030), p.call(t0, v, 0.030), p.call(t1, v, 0.030), p.call(t1, u, 0.030), tone, at + Vector3(0, -0.3, -3))
			k.quad_out(p.call(t0, u, -0.005), p.call(t0, v, -0.005), p.call(t1, v, -0.005), p.call(t1, u, -0.005), tone.darkened(0.1), at + Vector3(0, -0.3, 3))
	k.blob(at + Vector3(0, 0.035, 0.012), Vector3(0.062, 0.035, 0.035), c, 5, 9)


static func _benches(k: MeshKit) -> void:
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var x := (0.62 + 0.225 * i) * side
			Homely._soft(k, Vector3(x, BENCH - 0.035, 0.12), Vector3(0.205, 0.075, 2.10), 0.030, WOOD_LIGHT.darkened(0.05 * (i % 2)))
		for z: float in [-0.80, 0.12, 1.04]:
			k.rod(Vector3(0.60 * side, FLOOR, z), Vector3(0.60 * side, BENCH - 0.06, z), 0.044, 0.040, 9, WOOD_DARK.lightened(0.05))
		# A towel to sit on, one for each of you.
		for j in 2:
			var z := seat(0 if side < 0.0 else 2).z if j == 0 else seat(1 if side < 0.0 else 3).z
			var c: Color = TOWELS[(j + (0 if side < 0.0 else 2)) % 4]
			Homely._soft(k, Vector3(0.83 * side, BENCH + 0.014, z), Vector3(0.60, 0.030, 0.62), 0.014, c)
			Homely._soft(k, Vector3(0.542 * side, BENCH - 0.075, z), Vector3(0.030, 0.17, 0.62), 0.014, c.darkened(0.04))
			k.box(Vector3(0.525 * side, BENCH - 0.125, z), Vector3(0.012, 0.030, 0.62), Color("fdf6e8") if c != TOWELS[0] else TOWELS[1])


static func _stove(k: MeshKit) -> void:
	var at := STOVE
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		k.blob(at + Vector3(cos(a) * 0.20, 0.035, sin(a) * 0.20), Vector3(0.055, 0.045, 0.055), IRON_DARK, 5, 8)
	ScoopLooks._turned(k, at, [[0.05, 0.0], [0.05, 0.22], [0.10, 0.275], [0.22, 0.305], [0.36, 0.300], [0.48, 0.265], [0.53, 0.255], [0.55, 0.290], [0.585, 0.300], [0.62, 0.285], [0.72, 0.300], [0.735, 0.285], [0.64, 0.262], [0.64, 0.0]], IRON, 26)
	k.hoop(at + Vector3.UP * 0.735, 0.292, 0.018, COPPER, Basis.IDENTITY, 26, 7)
	k.hoop(at + Vector3.UP * 0.12, 0.288, 0.014, COPPER, Basis.IDENTITY, 26, 7)
	# The little door in front, with a grate you see the fire through.
	k.hoop(at + Vector3(0, 0.29, 0.300), 0.118, 0.020, COPPER, Basis(Vector3.RIGHT, PI / 2), 20, 7)
	k.blob(at + Vector3(0, 0.29, 0.292), Vector3(0.112, 0.112, 0.012), Color("2b2430"), 5, 14)
	for i in 3:
		k.rod(at + Vector3(-0.060 + 0.060 * i, 0.20, 0.312), at + Vector3(-0.060 + 0.060 * i, 0.38, 0.312), 0.009, 0.009, 6, IRON_DARK)
	k.blob(at + Vector3(0.150, 0.29, 0.300), Vector3.ONE * 0.024, COPPER, 5, 8)
	# Round stones from the beach, heaped up.
	var spots := [Vector3(0, 0.70, 0), Vector3(0.15, 0.71, 0.05), Vector3(-0.14, 0.71, 0.07), Vector3(0.05, 0.71, 0.16), Vector3(-0.06, 0.71, -0.15), Vector3(0.13, 0.71, -0.12), Vector3(-0.17, 0.70, -0.06),
		Vector3(0.06, 0.81, 0.04), Vector3(-0.08, 0.81, 0.02), Vector3(0.02, 0.81, -0.08), Vector3(0.0, 0.885, 0.0)]
	for i in spots.size():
		var size := 0.092 + 0.016 * sin(i * 2.3)
		k.blob(at + spots[i], Vector3(size * 1.12, size * 0.78, size), STONES[i % 4], 6, 10)
	# The pipe goes up beside the window and out through the roof.
	var way: Array[Vector3] = [at + Vector3(0.13, 0.50, -0.20), at + Vector3(0.24, 0.78, -0.24), Vector3(PIPE.x - 0.10, 1.34, PIPE.z), Vector3(PIPE.x, 1.52, PIPE.z), Vector3(PIPE.x, PIPE_TOP, PIPE.z)]
	for i in way.size() - 1:
		k.rod(way[i], way[i + 1], 0.062, 0.062, 11, IRON, false)
		k.blob(way[i + 1], Vector3.ONE * 0.064, IRON, 6, 11)
	var roof := CY + sqrt(round_at(PIPE.z) ** 2 - PIPE.x ** 2)
	k.hoop(Vector3(PIPE.x, roof + 0.01, PIPE.z), 0.088, 0.034, COPPER, Basis(Vector3.BACK, -0.42), 18, 7)
	k.hoop(Vector3(PIPE.x, PIPE_TOP - 0.02, PIPE.z), 0.070, 0.022, COPPER, Basis.IDENTITY, 16, 7)
	for i in 3:
		var a := TAU * i / 3.0
		k.rod(Vector3(PIPE.x + cos(a) * 0.055, PIPE_TOP, PIPE.z + sin(a) * 0.055), Vector3(PIPE.x + cos(a) * 0.055, PIPE_TOP + 0.12, PIPE.z + sin(a) * 0.055), 0.010, 0.010, 6, IRON_DARK)
	ScoopLooks._turned(k, Vector3(PIPE.x, PIPE_TOP + 0.11, PIPE.z), [[0.0, 0.0], [0.0, 0.150], [0.035, 0.135], [0.095, 0.02], [0.10, 0.0]], COPPER, 18)


## Glass for the window, on both sides of the frame.
static func pane() -> ArrayMesh:
	return _cached("pane", func(k: MeshKit) -> void:
		for i in 24:
			var a := TAU * i / 24.0
			var b := TAU * (i + 1) / 24.0
			var at := Vector3(WINDOW.x, WINDOW.y, BACK + 0.10)
			for s: float in [-1.0, 1.0]:
				k.tri_out(at, at + Vector3(cos(a), sin(a), 0) * WINDOW_R, at + Vector3(cos(b), sin(b), 0) * WINDOW_R, GLASS, at + Vector3(0, 0, -s)))


## The fire behind the grate.
static func fire() -> ArrayMesh:
	return _cached("fire", func(k: MeshKit) -> void:
		var at := STOVE + Vector3(0, 0.255, 0.304)
		for i in 5:
			var x := -0.062 + 0.031 * i
			var high := 0.070 + 0.038 * sin(i * 2.1 + 0.6)
			k.blob(at + Vector3(x, high * 0.4, 0), Vector3(0.026, high, 0.007), MeshKit.glow(Color("ffa64e") if i % 2 else Color("ffd070"), 0.95), 5, 8)
		k.blob(at + Vector3(0, -0.035, 0), Vector3(0.092, 0.030, 0.008), MeshKit.glow(Color("f2683c"), 0.9), 5, 10))


## The stones when they are hot: the same heap, a hair bigger, glowing from below.
static func embers() -> ArrayMesh:
	return _cached("embers", func(k: MeshKit) -> void:
		for i in 7:
			var a := i * 2.4
			var r := 0.09 + 0.022 * (i % 3)
			k.blob(STOVE + Vector3(cos(a) * r, 0.655, sin(a) * r), Vector3(0.060, 0.030, 0.060), MeshKit.glow(Color("f0703e"), 0.75), 4, 8))


## A small round lamp over the door that burns while it's hot in there, so you see it from afar.
static func lamp(on: bool) -> ArrayMesh:
	return _cached("lamp%s" % on, func(k: MeshKit) -> void:
		k.rod(LAMP + Vector3(0, 0.17, -0.12), LAMP + Vector3(0, 0.17, 0.02), 0.016, 0.016, 7, IRON_DARK)
		k.rod(LAMP + Vector3(0, 0.17, 0), LAMP + Vector3(0, 0.09, 0), 0.010, 0.010, 6, IRON_DARK)
		k.blob(LAMP + Vector3(0, 0.080, 0), Vector3(0.062, 0.030, 0.062), COPPER, 5, 12)
		k.blob(LAMP, Vector3(0.078, 0.084, 0.078), MeshKit.glow(Color("ffd183"), 0.95) if on else Color("e8dcc4"), 7, 13)
		k.blob(LAMP + Vector3(0, -0.080, 0), Vector3(0.040, 0.020, 0.040), COPPER, 4, 10)
		k.soften())


static func puff() -> ArrayMesh:
	if not _kept.has("puff"):
		var s := Soft.new()
		s.ball(Vector3.ZERO, Vector3(1.0, 0.82, 1.0), Color.WHITE, Basis.IDENTITY, 9)
		s.ball(Vector3(0.55, 0.12, 0.2), Vector3(0.62, 0.55, 0.62), Color.WHITE, Basis.IDENTITY, 7)
		s.ball(Vector3(-0.5, 0.05, -0.28), Vector3(0.58, 0.52, 0.58), Color.WHITE, Basis.IDENTITY, 7)
		_kept["puff"] = s.commit()
	return _kept["puff"]


# ------------------------------------------------------------------ where things are

## Four places, two on a side, in the piece's own space: where the feet are, as critters count it.
static func seat(n: int) -> Vector3:
	return Vector3((-1.0 if n < 2 else 1.0) * 0.82, BENCH - 0.34 + 0.185, 0.63 if n % 2 else -0.39)


## Which way somebody there looks: at the ones across from them, and a little at the stove.
static func looks(n: int) -> float:
	return -PI / 2 if n < 2 else PI / 2


static func furnish(base: Base, p: Base.Piece, root: Node3D, solid: StaticBody3D) -> void:
	base._mesh(root, Pieces.plain(KIND))
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = GLASS
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.roughness = 0.1
	base._mesh(root, pane(), _glass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var long := PORCH - BACK
	var mid := (PORCH + BACK) * 0.5
	base._block(solid, Vector3(0, FLOOR * 0.5, mid), Vector3(1.62, FLOOR, long))
	base._block(solid, Vector3(0, 0.105, PORCH + 0.18), Vector3(1.04, 0.21, 0.36))
	for side: float in [-1.0, 1.0]:
		base._block(solid, Vector3(0.86 * side, BENCH * 0.5, 0.12), Vector3(0.66, BENCH, 2.12))
		for j in 5:
			# The wall in five pieces from the floor up to the roof.
			var a := lerpf(0.85, PI - 0.30, j / 4.0)
			var r := FAT - 0.05
			base._block(solid, Vector3(sin(a) * r * side, CY - cos(a) * r, mid), Vector3(0.12, 0.86, long), Basis(Vector3.BACK, (a - PI / 2) * side))
		base._block(solid, Vector3((DOOR_WIDE + 0.44) * side, CY, FRONT), Vector3(0.84, 2.5, 0.10))
	base._block(solid, Vector3(0, CY + FAT - 0.04, mid), Vector3(0.8, 0.12, long))
	base._block(solid, Vector3(0, 2.50, FRONT), Vector3(1.2, 0.72, 0.10))
	base._block(solid, Vector3(0, CY, BACK + 0.06), Vector3(2.4, 2.4, 0.12))
	base._block(solid, STOVE + Vector3(0, 0.42, 0), Vector3(0.60, 0.84, 0.58))
	base._block(solid, Vector3(PIPE.x, PIPE_TOP - 0.2, PIPE.z), Vector3(0.14, 0.8, 0.14))


static var _glass: StandardMaterial3D
