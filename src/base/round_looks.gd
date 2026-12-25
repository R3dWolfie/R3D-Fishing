class_name RoundLooks
## Chubby, rounded models for the pieces that were still built from boxes: the chest, the fish
## tank and trap, the carved chair, rocking chair, bench, stool and bookshelf, the workbench, saw
## bench and CNC router, the sign, parts shelf, trophy board, tool wall, work light and the little
## tugboat. Each keeps its old size, the heights people sit at and where things are shown, so
## pieces in old worlds still fit where they stand.

const WOOD := Pieces.WOOD
const PALE := Pieces.PALE
const DARK := Pieces.DARK
const COPPER := Pieces.COPPER
const BRASS := Homely.BRASS
const CREAM := Color("f3ead8")
const QUILT := Color("e2604f")
const SAND := Color("f0dca8")
const SLATE := Color("4a5566")
const BOOKS := [Color("e2604f"), Color("4fa3a5"), Color("f7c23a"), Color("a07fd8"), Color("f58fb0"), Color("7fb34f"), Color("f3ead8")]
const KINDS := ["chest", "tank", "tank_water", "trap", "chair", "rocking_chair", "bench", "bookshelf",
	"workbench", "sawbench", "cnc", "cnc_gantry", "cnc_spindle", "stool", "sign", "sign_post", "sign_board",
	"parts_shelf", "trophy", "work_light", "tool_wall", "tugboat"]


## Returns false if it doesn't know this piece.
static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		"chest":
			_chest(k)
		"tank":
			_tank(k)
		"tank_water":
			# The glass, drawn with the see-through material, rounded at the corners.
			Homely._soft(k, Vector3(0, 0.84, 0), Vector3(1.4, 0.74, 0.7), 0.12, Color("8fe0ea"))
		"trap":
			_trap(k)
		"chair":
			_chair(k, 0.0)
		"rocking_chair":
			_rocker(k)
		"bench":
			_bench(k)
		"bookshelf":
			_bookshelf(k)
		"workbench":
			_workbench(k)
		"sawbench":
			_sawbench(k)
		"cnc":
			_cnc(k)
			MakingModels.shelf(k, Vector3(0.81, 0.88, 0.76), Vector2(0.31, 0.20), Color("647c80"))
		"cnc_gantry":
			_gantry(k)
		"cnc_spindle":
			_spindle(k)
		"stool":
			_stool(k)
		"sign", "sign_post", "sign_board":
			if kind != "sign_board":
				_sign_post(k)
			if kind != "sign_post":
				_sign_board(k)
		"parts_shelf":
			_parts_shelf(k)
		"trophy_hung":
			_trophy(k, false)
		"tool_wall_hung":
			_tool_wall(k, false)
		"trophy":
			_trophy(k)
		"work_light":
			_work_light(k)
		"tool_wall":
			_tool_wall(k)
		"tugboat":
			_tugboat(k)
		_:
			return false
	return true


# ------------------------------------------------------------------ shapes

## A board or slab with round corners seen from above and soft edges, unlike a bevelled box.
static func _board(k: MeshKit, at: Vector3, size: Vector3, corner: float, bevel: float, col: Color, turn := Basis.IDENTITY, whole := true) -> void:
	var half := size * 0.5
	corner = minf(corner, minf(half.x, half.z) * 0.98)
	bevel = minf(bevel, minf(half.y, corner) * 0.98)
	var centres: Array[Vector2] = [Vector2(half.x - corner, half.z - corner), Vector2(-half.x + corner, half.z - corner),
		Vector2(-half.x + corner, -half.z + corner), Vector2(half.x - corner, -half.z + corner)]
	var rings: Array[PackedVector3Array] = []
	for step in 6:
		var t := PI * 0.25 * (2 - step if step < 3 else step - 3)
		var y := (-1.0 if step < 3 else 1.0) * (half.y - bevel + bevel * sin(t))
		var inset := bevel * (1.0 - cos(t))
		var ring := PackedVector3Array()
		for c in 4:
			for i in 5:
				var a := PI * 0.5 * (c + i / 4.0)
				ring.append(at + turn * Vector3(centres[c].x + cos(a) * (corner - inset), y, centres[c].y + sin(a) * (corner - inset)))
		rings.append(ring)
	for r in 5:
		var shade := col.darkened(0.1) if r < 2 else (col.lightened(0.05) if r > 2 else col)
		for j in 20:
			var n := (j + 1) % 20
			k.quad_out(rings[r][j], rings[r][n], rings[r + 1][n], rings[r + 1][j], shade, at)
	for j in (20 if whole else 0):
		var n := (j + 1) % 20
		k.tri_out(at - turn.y * half.y, rings[0][j], rings[0][n], col.darkened(0.1), at)
		k.tri_out(at + turn.y * half.y, rings[5][j], rings[5][n], col.lightened(0.05), at)


## Flat underneath, rounded over the top along X like a loaf, with soft ends.
static func _loaf(k: MeshKit, at: Vector3, size: Vector3, col: Color, steps := 10) -> void:
	var h := size * 0.5
	var ends: Array[float] = [-h.x, -h.x + 0.03, -h.x + 0.07, h.x - 0.07, h.x - 0.03, h.x]
	var grow: Array[float] = [0.8, 0.95, 1.0, 1.0, 0.95, 0.8]
	var inside := at + Vector3(0, size.y * 0.3, 0)
	var arcs: Array[PackedVector3Array] = []
	for e in ends.size():
		var arc := PackedVector3Array()
		for i in steps + 1:
			var a := PI * i / steps
			arc.append(at + Vector3(ends[e], pow(sin(a), 0.6) * size.y * (0.86 + 0.14 * grow[e]), cos(a) * h.z * grow[e]))
		arcs.append(arc)
	for e in ends.size() - 1:
		var shade := col.lightened(0.04) if e in [0, ends.size() - 2] else col
		for i in steps:
			k.quad_out(arcs[e][i], arcs[e][i + 1], arcs[e + 1][i + 1], arcs[e + 1][i], shade, inside)
	for e: int in [0, ends.size() - 1]:
		var mid := at + Vector3(ends[e], size.y * 0.3, 0)
		for i in steps:
			k.tri_out(mid, arcs[e][i], arcs[e][i + 1], col.darkened(0.05), inside)


## A ring of tube round a rounded rectangle lying flat, like the rim of a tank.
static func _rim(k: MeshKit, at: Vector3, half: Vector2, corner: float, tube: float, col: Color) -> void:
	var points: Array[Vector3] = []
	var centres: Array[Vector2] = [Vector2(half.x - corner, half.y - corner), Vector2(-half.x + corner, half.y - corner),
		Vector2(-half.x + corner, -half.y + corner), Vector2(half.x - corner, -half.y + corner)]
	for c in 4:
		for i in 4:
			var a := PI * 0.5 * c + PI * 0.5 * i / 3.0
			points.append(at + Vector3(centres[c].x + cos(a) * corner, 0, centres[c].y + sin(a) * corner))
	points.append(points[0])
	Homely._path(k, points, tube, col)


## A turned leg: thicker at the top, a bead in the middle and a round foot.
static func _leg(k: MeshKit, foot: Vector3, top: Vector3, r: float, col: Color) -> void:
	var mid := foot.lerp(top, 0.45)
	k.rod(foot + Vector3.UP * 0.02, mid, r * 0.8, r * 0.95, 10, col)
	k.rod(mid, top, r * 0.95, r * 1.1, 10, col)
	k.blob(mid, Vector3(r * 1.35, r * 0.9, r * 1.35), col.lightened(0.06), 4, 10)
	k.blob(foot + Vector3.UP * 0.035, Vector3(r * 1.3, 0.035, r * 1.3), col.darkened(0.12), 4, 10)


static func _bun(k: MeshKit, at: Vector3, r: float, col: Color) -> void:
	k.blob(at + Vector3.UP * r * 0.65, Vector3(r, r * 0.65, r), col, 5, 10)


## A little five-petal flower, carved or painted, facing +Z.
static func _rosette(k: MeshKit, at: Vector3, r: float, petal: Color, heart: Color) -> void:
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		k.blob(at + Vector3(cos(a) * r, sin(a) * r, 0), Vector3(r * 0.62, r * 0.62, r * 0.36), petal, 4, 8)
	k.blob(at + Vector3(0, 0, r * 0.2), Vector3.ONE * r * 0.5, heart, 4, 8)


# ------------------------------------------------------------------ storage

## The lid is a loaf, the body three chubby planks, copper straps over both.
static func _chest(k: MeshKit) -> void:
	chest_box(k)
	chest_lid(k)


## `whole`: closed on top. Without that it's only the outside: Openings makes the hollow.
static func chest_box(k: MeshKit, whole := true) -> void:
	for x: float in [-0.43, 0.43]:
		for z: float in [-0.23, 0.23]:
			_bun(k, Vector3(x, 0, z), 0.085, DARK)
	for i in 3:
		_board(k, Vector3(0, 0.135 + i * 0.16, 0), Vector3(1.02, 0.17, 0.62), 0.1, 0.06, WOOD.lightened(0.05 * (i % 2)), Basis.IDENTITY, whole or i == 0)
	_board(k, Vector3(0, 0.548, 0), Vector3(1.07, 0.05, 0.67), 0.12, 0.022, DARK.lightened(0.12), Basis.IDENTITY, whole)
	for x: float in [-0.35, 0.35]:
		for z: float in ([0.0] if whole else [-0.3, 0.3]):
			_board(k, Vector3(x, 0.3, z), Vector3(0.1, 0.52, 0.66 if whole else 0.06), 0.045, 0.03, COPPER)
		for y: float in [0.16, 0.42]:
			Homely._pin(k, Vector3(x, y, 0.335), 0.022, BRASS)
	# A round brass lock with a keyhole.
	k.blob(Vector3(0, 0.46, 0.33), Vector3(0.095, 0.1, 0.04), BRASS, 7, 16)
	k.blob(Vector3(0, 0.475, 0.365), Vector3(0.022, 0.026, 0.012), DARK.darkened(0.3), 3, 7)
	k.rod(Vector3(0, 0.442, 0.37), Vector3(0, 0.41, 0.37), 0.011, 0.016, 6, DARK.darkened(0.3))
	for s: float in [-1.0, 1.0]:
		Homely._hoop(k, Vector3(s * 0.535, 0.37, 0), 0.07, 0.016, BRASS, Basis(Vector3.BACK, PI * 0.5), 14)
		k.blob(Vector3(s * 0.52, 0.44, 0), Vector3(0.02, 0.035, 0.05), BRASS.darkened(0.1), 3, 7)


## With the hasp that hangs from it.
static func chest_lid(k: MeshKit) -> void:
	_loaf(k, Vector3(0, 0.565, 0), Vector3(1.08, 0.22, 0.68), PALE)
	for x: float in [-0.35, 0.35]:
		var band: Array[Vector3] = []
		for i in 13:
			var a := PI * i / 12.0
			band.append(Vector3(x, 0.565 + pow(sin(a), 0.6) * 0.235, cos(a) * 0.355))
		Homely._path(k, band, 0.042, COPPER)
	_board(k, Vector3(0, 0.6, 0.355), Vector3(0.09, 0.03, 0.12), 0.04, 0.012, BRASS.darkened(0.08), Basis(Vector3.RIGHT, PI * 0.5))


## The water sits in rounded glass on a chubby wooden stand. The fish swims around 0.87 high.
static func _tank(k: MeshKit) -> void:
	for x: float in [-0.64, 0.64]:
		for z: float in [-0.3, 0.3]:
			_bun(k, Vector3(x, 0, z), 0.075, DARK)
	_board(k, Vector3(0, 0.25, 0), Vector3(1.5, 0.4, 0.8), 0.18, 0.08, WOOD)
	_board(k, Vector3(0, 0.235, 0.35), Vector3(1.18, 0.22, 0.12), 0.07, 0.04, WOOD.lightened(0.07))
	for x: float in [-0.3, 0.3]:
		k.blob(Vector3(x, 0.235, 0.41), Vector3(0.045, 0.045, 0.03), BRASS, 5, 12)
	_board(k, Vector3(0, 0.46, 0), Vector3(1.48, 0.05, 0.78), 0.17, 0.022, DARK.lightened(0.1))
	_rim(k, Vector3(0, 0.49, 0), Vector2(0.71, 0.36), 0.13, 0.03, COPPER)
	_rim(k, Vector3(0, 1.2, 0), Vector2(0.71, 0.36), 0.13, 0.03, COPPER)
	for x: float in [-0.665, 0.665]:
		for z: float in [-0.315, 0.315]:
			k.rod(Vector3(x, 0.49, z), Vector3(x, 1.2, z), 0.026, 0.026, 8, COPPER.darkened(0.05))
	# A soft lid with a little round lamp, for when it has sparks.
	_board(k, Vector3(0, 1.245, 0), Vector3(1.48, 0.07, 0.78), 0.17, 0.03, COPPER.lightened(0.06))
	k.blob(Vector3(0, 1.28, 0), Vector3(0.12, 0.06, 0.1), BRASS, 6, 14)
	k.blob(Vector3(0, 1.335, 0), Vector3(0.028, 0.02, 0.028), BRASS.lightened(0.15), 4, 10)
	# Sand, pebbles, coral and weed inside.
	k.blob(Vector3(0, 0.5, 0), Vector3(0.66, 0.05, 0.31), SAND, 5, 16)
	for i in 7:
		var a := i * 2.4
		k.blob(Vector3(cos(a) * 0.42, 0.53, sin(a) * 0.18), Vector3(0.045, 0.03, 0.04), [Color("cdb8a3"), Color("a8c4cf"), Color("e7c9b8")][i % 3], 3, 7)
	k.blob(Vector3(-0.45, 0.58, 0.08), Vector3(0.13, 0.1, 0.11), Color("ef7d8e"), 5, 9)
	for i in 3:
		var a := i * 2.1
		k.rod(Vector3(-0.45, 0.62, 0.08), Vector3(-0.45 + cos(a) * 0.08, 0.74, 0.08 + sin(a) * 0.05), 0.028, 0.018, 6, Color("f59aa8"))
		k.blob(Vector3(-0.45 + cos(a) * 0.08, 0.75, 0.08 + sin(a) * 0.05), Vector3.ONE * 0.028, Color("ffc2cb"), 3, 6)
	for i in 5:
		var b := Vector3(0.45 + 0.04 * (i % 2), 0.53, -0.1 + 0.05 * i)
		var tip := b + Vector3(0.05 * sin(i * 1.7), 0.2 + 0.05 * (i % 3), 0)
		Homely._path(k, [b, b.lerp(tip, 0.5) + Vector3(0.03, 0, 0), tip], 0.018, Color("6fbf5a").lightened(0.06 * (i % 3)))
	k.blob(Vector3(0.18, 0.55, -0.12), Vector3(0.07, 0.05, 0.06), Color("f4e2c8"), 4, 8)


## A round woven pot with a funnel door, and a line up to a bobbing float.
static func _trap(k: MeshKit) -> void:
	var r := 0.55
	k.rod(Vector3(0, 0.01, 0), Vector3(0, 0.05, 0), r - 0.02, r - 0.02, 20, DARK.darkened(0.1))
	for y: float in [0.06, 0.36, 0.64]:
		Homely._hoop(k, Vector3(0, y, 0), r - 0.01 if y != 0.36 else r + 0.035, 0.034 if y != 0.36 else 0.024, DARK, Basis.IDENTITY, 24)
	for i in 16:
		var a := TAU * i / 16.0
		var out := Vector3(cos(a), 0, sin(a))
		Homely._path(k, [out * (r - 0.01) + Vector3.UP * 0.06, out * (r + 0.04) + Vector3.UP * 0.36, out * (r - 0.01) + Vector3.UP * 0.64], 0.017, PALE)
	# A domed top of crossing slats.
	for i in 4:
		var a := PI * i / 4.0
		var across := Vector3(cos(a), 0, sin(a))
		var arch: Array[Vector3] = []
		for j in 7:
			var t := PI * j / 6.0
			arch.append(across * cos(t) * (r - 0.01) + Vector3.UP * (0.64 + pow(sin(t), 0.7) * 0.13))
		Homely._path(k, arch, 0.017, PALE.lightened(0.05))
	Homely._hoop(k, Vector3(0, 0.735, 0), 0.24, 0.02, DARK.lightened(0.06), Basis.IDENTITY, 16)
	k.blob(Vector3(0, 0.775, 0), Vector3(0.07, 0.04, 0.07), DARK, 4, 10)
	# The funnel fish swim in through, on the +X side.
	var mouth := Vector3(r, 0.36, 0)
	Homely._hoop(k, mouth, 0.17, 0.028, DARK.lightened(0.08), Basis(Vector3.BACK, PI * 0.5), 14)
	for i in 8:
		var a := TAU * i / 8.0
		k.rod(mouth + Vector3(0, cos(a), sin(a)) * 0.17, Vector3(r - 0.28, 0.36, 0) + Vector3(0, cos(a), sin(a)) * 0.06, 0.011, 0.011, 4, Color("d8c27a"))
	# The line curves a little on its way up to the float.
	var line: Array[Vector3] = [Vector3(0, 0.81, 0), Vector3(0.04, 1.3, 0.02), Vector3(0.02, 1.85, -0.03), Vector3(0, 2.36, 0)]
	Homely._path(k, line, 0.014, Color("d8c27a"))
	k.blob(Vector3(0, 2.5, 0), Vector3(0.17, 0.15, 0.17), Color("ff4b3e"), 6, 12)
	k.blob(Vector3(0, 2.5, 0), Vector3(0.176, 0.045, 0.176), CREAM, 4, 12)
	k.rod(Vector3(0, 2.63, 0), Vector3(0, 2.72, 0), 0.022, 0.018, 6, CREAM)
	k.blob(Vector3(0, 2.735, 0), Vector3.ONE * 0.035, Color("ff4b3e"), 4, 8)


## A tall case with a rounded crown, round lips on the shelves and soft-cornered books.
static func _bookshelf(k: MeshKit) -> void:
	for x: float in [-0.56, 0.56]:
		for z: float in [-0.13, 0.13]:
			_bun(k, Vector3(x, 0, z), 0.06, DARK.darkened(0.1))
	for x: float in [-0.61, 0.61]:
		_board(k, Vector3(x, 0.94, 0), Vector3(0.085, 1.82, 0.38), 0.04, 0.035, DARK)
	Homely._soft(k, Vector3(0, 0.96, -0.165), Vector3(1.16, 1.8, 0.03), 0.012, WOOD.darkened(0.15))
	for i in 5:
		var y := 0.06 + i * 0.45
		_board(k, Vector3(0, y, 0), Vector3(1.18 if i < 4 else 1.32, 0.05, 0.36 if i < 4 else 0.41), 0.04 if i < 4 else 0.08, 0.02, WOOD)
		k.rod(Vector3(-0.58, y + 0.005, 0.172), Vector3(0.58, y + 0.005, 0.172), 0.03, 0.03, 8, WOOD.lightened(0.07))
	# A rounded crown over the top, with a brass knob at the front.
	_loaf(k, Vector3(0, 1.885, -0.01), Vector3(1.22, 0.04, 0.32), WOOD.darkened(0.04))
	k.blob(Vector3(0, 1.9, 0.2), Vector3(0.045, 0.045, 0.025), BRASS, 5, 10)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 4:
		var floor_y := 0.085 + i * 0.45
		var x := -0.54
		var end := 0.5 if i != 1 else 0.14
		while x < end:
			var w := rng.randf_range(0.055, 0.1)
			var h := rng.randf_range(0.24, 0.35)
			var col: Color = BOOKS[rng.randi() % BOOKS.size()]
			var lean := 0.0
			if rng.randf() < 0.1:
				lean = 0.18
				x += 0.04
			var turn := Basis(Vector3.BACK, -lean)
			var at := Vector3(x + w * 0.5, floor_y + h * 0.5, 0.02)
			Homely._soft(k, at, Vector3(w * 0.92, h, 0.24), minf(0.014, w * 0.25), col, turn)
			k.rod(at + turn * Vector3(-w * 0.46, h * 0.32, 0.121), at + turn * Vector3(w * 0.46, h * 0.32, 0.121), 0.007, 0.007, 4, col.lightened(0.35))
			x += w + (0.04 if lean > 0.0 else 0.0)
			if rng.randf() < 0.1:
				x += 0.08
		if i == 1:
			# A little stack lying down and a round fish bowl beside it.
			for j in 3:
				Homely._soft(k, Vector3(0.24 + 0.01 * j, floor_y + 0.03 + j * 0.055, 0.03), Vector3(0.22 - 0.02 * j, 0.05, 0.2), 0.014, BOOKS[(j * 3 + 1) % BOOKS.size()])
			k.blob(Vector3(0.43, floor_y + 0.11, 0.03), Vector3(0.1, 0.11, 0.1), Color("bfe8ec"), 6, 12)
			k.blob(Vector3(0.43, floor_y + 0.08, 0.06), Vector3(0.04, 0.025, 0.015), Color("f7a23a"), 3, 6)


# ------------------------------------------------------------------ seats

## Seat on top at 0.485 + `up`, the back at +Z. A daisy is carved into the back.
static func _chair(k: MeshKit, up: float, legs := true, splat := true) -> void:
	if legs:
		for x: float in [-0.21, 0.21]:
			for z: float in [-0.19, 0.19]:
				_leg(k, Vector3(x * 1.1, 0, z * 1.1), Vector3(x, 0.43 + up, z), 0.036, DARK)
		for x: float in [-0.215, 0.215]:
			k.rod(Vector3(x * 1.05, 0.16 + up, -0.2), Vector3(x * 1.05, 0.16 + up, 0.2), 0.018, 0.018, 6, DARK.lightened(0.06))
		k.rod(Vector3(-0.22, 0.2 + up, -0.205), Vector3(0.22, 0.2 + up, -0.205), 0.018, 0.018, 6, DARK.lightened(0.06))
	_board(k, Vector3(0, 0.445 + up, 0), Vector3(0.56, 0.08, 0.52), 0.12, 0.034, PALE)
	for x: float in [-0.22, 0.22]:
		k.rod(Vector3(x, 0.47 + up, 0.22), Vector3(x * 1.04, 1.07 + up, 0.29), 0.036, 0.031, 9, DARK)
		k.blob(Vector3(x * 1.04, 1.11 + up, 0.29), Vector3(0.045, 0.05, 0.045), DARK.lightened(0.1), 5, 9)
	var crest: Array[Vector3] = []
	for i in 7:
		var t := i / 6.0
		crest.append(Vector3(lerpf(-0.22, 0.22, t) * 1.04, 1.02 + up + sin(PI * t) * 0.06, 0.29))
	Homely._path(k, crest, 0.043, PALE)
	k.rod(Vector3(-0.22, 0.6 + up, 0.24), Vector3(0.22, 0.6 + up, 0.24), 0.026, 0.026, 8, PALE.darkened(0.04))
	if not splat:
		return
	# A round splat with a daisy on it, between the rails.
	k.blob(Vector3(0, 0.82 + up, 0.265), Vector3(0.13, 0.17, 0.028), PALE.lightened(0.04), 7, 18)
	for y: float in [0.63, 0.99]:
		k.rod(Vector3(0, y + up, 0.24 + (y - 0.6) * 0.12), Vector3(0, (0.68 if y < 0.8 else 0.95) + up, 0.26 + (y - 0.6) * 0.04), 0.02, 0.02, 6, PALE)
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		k.blob(Vector3(cos(a) * 0.046, 0.82 + up + sin(a) * 0.046, 0.238), Vector3(0.032, 0.032, 0.01), CREAM, 4, 10)
	k.blob(Vector3(0, 0.82 + up, 0.232), Vector3(0.024, 0.024, 0.012), Color("f7c23a"), 4, 10)


## The carved chair on two long rockers, with arms and a plump cushion.
static func _rocker(k: MeshKit) -> void:
	var up := 0.1
	for x: float in [-0.26, 0.26]:
		var runner: Array[Vector3] = []
		for i in 11:
			var a := lerpf(-0.95, 1.0, i / 10.0)
			runner.append(Vector3(x, 0.045 + (1.0 - cos(a)) * 0.24, sin(a) * 0.56))
		Homely._path(k, runner, 0.034, DARK)
		k.blob(runner[0], Vector3.ONE * 0.042, DARK.lightened(0.1), 4, 8)
		k.blob(runner[10], Vector3.ONE * 0.042, DARK.lightened(0.1), 4, 8)
		for z: float in [-0.19, 0.19]:
			_leg(k, Vector3(x, 0.05, z), Vector3(x * 0.82, 0.43 + up, z), 0.033, DARK)
		# Arms from the back posts to a round knob over the front legs.
		var s := signf(x)
		Homely._path(k, [Vector3(s * 0.23, 0.76 + up, 0.25), Vector3(s * 0.29, 0.74 + up, 0.05), Vector3(s * 0.3, 0.72 + up, -0.2)], 0.034, PALE)
		k.blob(Vector3(s * 0.3, 0.72 + up, -0.22), Vector3(0.05, 0.045, 0.055), PALE.lightened(0.06), 5, 9)
		k.rod(Vector3(s * 0.22, 0.47 + up, -0.19), Vector3(s * 0.3, 0.71 + up, -0.19), 0.022, 0.026, 8, DARK)
	_chair(k, up, false, false)
	Homely._cushion(k, Vector3(0, 0.6, 0.0), Vector3(0.48, 0.085, 0.44), QUILT)
	Homely._pin(k, Vector3(0, 0.64, 0.0), 0.022, QUILT.darkened(0.15))
	Homely._cushion(k, Vector3(0, 0.88, 0.2), Vector3(0.38, 0.3, 0.09), CREAM, Basis(Vector3.RIGHT, -0.12))
	Homely._pin(k, Vector3(0, 0.88, 0.152), 0.02, QUILT)


## Four seat slats at 0.49, three back slats leaning back toward +Z, curled arms.
static func _bench(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		var x := s * 0.79
		_bun(k, Vector3(x, 0, -0.3), 0.06, DARK.darkened(0.1))
		_bun(k, Vector3(x, 0, 0.29), 0.06, DARK.darkened(0.1))
		k.rod(Vector3(x, 0.04, -0.3), Vector3(x, 0.66, -0.27), 0.052, 0.045, 10, DARK)
		Homely._path(k, [Vector3(x, 0.04, 0.29), Vector3(x, 0.44, 0.27), Vector3(x, 0.72, 0.31), Vector3(x, 0.97, 0.37)], 0.05, DARK)
		k.blob(Vector3(x, 0.99, 0.375), Vector3(0.05, 0.05, 0.05), DARK.lightened(0.1), 5, 9)
		_board(k, Vector3(x, 0.41, 0), Vector3(0.08, 0.06, 0.62), 0.035, 0.025, DARK.lightened(0.05))
		# The arm curls over at the front into a little round scroll.
		Homely._path(k, [Vector3(x, 0.7, 0.32), Vector3(x + s * 0.03, 0.69, 0.0), Vector3(x + s * 0.04, 0.68, -0.3)], 0.034, PALE.darkened(0.06))
		Homely._hoop(k, Vector3(x + s * 0.04, 0.64, -0.32), 0.04, 0.02, PALE.darkened(0.06), Basis(Vector3.BACK, PI * 0.5), 12)
	for i in 4:
		_board(k, Vector3(0, 0.465, -0.21 + i * 0.14), Vector3(1.7, 0.046, 0.125), 0.055, 0.02, PALE.darkened(0.04 * (i % 2)))
	for i in 3:
		var y := 0.6 + i * 0.13
		_board(k, Vector3(0, y, 0.285 + (y - 0.44) * 0.17), Vector3(1.6, 0.04, 0.1), 0.045, 0.018, PALE.darkened(0.04 * (i % 2)), Basis(Vector3.RIGHT, PI * 0.5 - 0.17))
	var crest: Array[Vector3] = []
	for i in 9:
		var t := i / 8.0
		crest.append(Vector3(lerpf(-0.79, 0.79, t), 0.93 + sin(PI * t) * 0.06, 0.365 + sin(PI * t) * 0.01))
	Homely._path(k, crest, 0.038, PALE)
	_rosette(k, Vector3(0, 0.86, 0.33), 0.04, QUILT, Color("f7c23a"))


# ------------------------------------------------------------------ stations

## A soft work table with a vise, a mallet, a saw and curls of shavings.
static func _workbench(k: MeshKit) -> void:
	for x: float in [-0.76, 0.76]:
		for z: float in [-0.29, 0.29]:
			_leg(k, Vector3(x * 1.03, 0, z * 1.06), Vector3(x, 0.8, z), 0.068, DARK)
	_board(k, Vector3(0, 0.79, 0), Vector3(1.62, 0.09, 0.64), 0.08, 0.035, WOOD.darkened(0.06))
	_board(k, Vector3(0, 0.885, 0), Vector3(1.8, 0.11, 0.8), 0.12, 0.045, PALE)
	_board(k, Vector3(0, 0.29, 0), Vector3(1.58, 0.05, 0.6), 0.07, 0.022, WOOD)
	for i in 3:
		k.rod(Vector3(-0.6, 0.35 + i * 0.07, 0.1 - i * 0.07), Vector3(0.6, 0.35 + i * 0.07, 0.08 - i * 0.07), 0.045, 0.045, 10, PALE.darkened(0.05 * i))
		for x: float in [-0.6, 0.6]:
			k.blob(Vector3(x, 0.35 + i * 0.07, 0.09 - i * 0.07), Vector3(0.012, 0.045, 0.045), CREAM.darkened(0.06), 3, 10)
	# A little vise on the top at the front left: two round jaws and a turned handle.
	_board(k, Vector3(-0.62, 0.995, 0.17), Vector3(0.26, 0.11, 0.1), 0.045, 0.04, DARK.lightened(0.05))
	_board(k, Vector3(-0.62, 0.995, 0.27), Vector3(0.24, 0.1, 0.06), 0.028, 0.026, DARK.lightened(0.12))
	k.rod(Vector3(-0.62, 0.985, 0.3), Vector3(-0.62, 0.985, 0.36), 0.018, 0.018, 8, Workshop.METAL)
	k.rod(Vector3(-0.73, 0.985, 0.36), Vector3(-0.51, 0.985, 0.36), 0.014, 0.014, 8, Workshop.METAL)
	for x: float in [-0.74, -0.5]:
		k.blob(Vector3(x, 0.985, 0.36), Vector3.ONE * 0.028, QUILT, 4, 9)
	# A round mallet.
	k.rod(Vector3(0.3, 0.98, 0.16), Vector3(0.62, 0.98, -0.02), 0.022, 0.026, 8, PALE.darkened(0.1))
	k.rod(Vector3(0.66, 0.98, -0.14), Vector3(0.62, 0.98, 0.1), 0.075, 0.075, 12, WOOD.darkened(0.12))
	for z: float in [-0.14, 0.1]:
		k.blob(Vector3(0.66 - 0.04 * (z + 0.14) / 0.24, 0.98, z), Vector3(0.068, 0.068, 0.02), WOOD.darkened(0.05), 4, 10)
	# A little saw with a round handle.
	k.fin(Vector3(-0.33, 0.95, -0.12), Vector3(0.07, 0.95, -0.2), Vector3(0.07, 0.95, -0.05), Workshop.METAL.lightened(0.2))
	Homely._hoop(k, Vector3(-0.42, 0.955, -0.12), 0.07, 0.022, QUILT, Basis.IDENTITY, 14)
	for i in 3:
		Homely._hoop(k, Vector3(0.08 + i * 0.09, 0.955, 0.2 - i * 0.03), 0.03, 0.008, CREAM.darkened(0.05), Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, i), 10)


## Plank top with the blade's slot along the middle, the blade housing under it.
## The log rolls along at 0.99 over the top at 0.85; new planks wait on the rest at 0.98.
static func _sawbench(k: MeshKit) -> void:
	for x: float in [-0.84, 0.84]:
		for z: float in [-0.39, 0.39]:
			_leg(k, Vector3(x * 1.03, 0, z * 1.05), Vector3(x, 0.76, z), 0.055, DARK)
	for x: float in [-0.84, 0.84]:
		k.rod(Vector3(x, 0.2, -0.4), Vector3(x, 0.2, 0.4), 0.028, 0.028, 8, DARK.lightened(0.06))
	_board(k, Vector3(0, 0.22, 0), Vector3(1.5, 0.05, 0.62), 0.07, 0.022, WOOD.darkened(0.08))
	for x: float in [-0.75, 0.75]:
		_board(k, Vector3(x, 0.72, 0), Vector3(0.12, 0.07, 0.94), 0.05, 0.03, DARK.lightened(0.04))
	for z: float in [-0.39, -0.14, 0.14, 0.39]:
		_board(k, Vector3(0, 0.8, z), Vector3(2.0, 0.1, 0.23), 0.08, 0.04, PALE.darkened(0.04) if absf(z) < 0.2 else PALE)
	# The housing round the lower half of the blade, and its motor.
	k.blob(Vector3(0, 0.6, 0), Vector3(0.55, 0.22, 0.13), Color("4fa3a5"), 6, 16)
	k.rod(Vector3(0, 0.6, 0.1), Vector3(0, 0.6, 0.28), 0.12, 0.12, 14, COPPER)
	k.blob(Vector3(0, 0.6, 0.29), Vector3(0.12, 0.12, 0.05), COPPER.lightened(0.08), 4, 14)
	for z: float in [0.15, 0.21]:
		Homely._hoop(k, Vector3(0, 0.6, z), 0.122, 0.012, COPPER.darkened(0.15), Basis(Vector3.RIGHT, PI * 0.5), 14)
	k.blob(Vector3(0.2, 0.52, 0.12), Vector3(0.04, 0.04, 0.025), QUILT, 4, 8)
	# The rest for new planks, on two round pegs.
	for x: float in [0.4, 0.82]:
		k.rod(Vector3(x, 0.85, 0.33), Vector3(x, 0.9, 0.33), 0.03, 0.03, 8, DARK)
	_board(k, Vector3(0.62, 0.932, 0.33), Vector3(0.6, 0.1, 0.17), 0.07, 0.04, WOOD)


static func _cnc(k: MeshKit) -> void:
	var body := Color("5f8f8c")
	for x: float in [-0.92, 0.92]:
		for z: float in [-0.57, 0.57]:
			_leg(k, Vector3(x * 1.02, 0, z * 1.03), Vector3(x, 0.7, z), 0.062, SLATE)
	_board(k, Vector3(0, 0.25, 0), Vector3(1.86, 0.05, 1.18), 0.12, 0.022, WOOD.darkened(0.05))
	k.blob(Vector3(-0.55, 0.32, -0.2), Vector3(0.18, 0.08, 0.14), Pieces.STONE.lightened(0.1), 4, 10)
	k.rod(Vector3(0.3, 0.28, -0.25), Vector3(0.3, 0.33, -0.25), 0.11, 0.11, 12, Color("e0a060"))
	_board(k, Vector3(0, 0.74, 0), Vector3(2.1, 0.1, 1.4), 0.2, 0.045, body)
	_board(k, Vector3(0, 0.81, 0), Vector3(1.7, 0.05, 1.2), 0.1, 0.022, PALE)
	for z: float in [-0.66, 0.66]:
		k.rod(Vector3(-1.02, 0.86, z), Vector3(1.02, 0.86, z), 0.04, 0.04, 10, Workshop.METAL)
		for x: float in [-1.04, 1.04]:
			k.blob(Vector3(x, 0.86, z), Vector3(0.05, 0.05, 0.05), body.darkened(0.15), 4, 9)
	# A round little control box under the front edge.
	_board(k, Vector3(0, 0.45, 0.62), Vector3(0.6, 0.14, 0.36), 0.1, 0.06, CREAM, Basis(Vector3.RIGHT, PI * 0.5))
	k.blob(Vector3(-0.1, 0.47, 0.69), Vector3(0.13, 0.09, 0.02), MeshKit.glow(Color("7dffcf"), 0.7), 5, 12)
	k.blob(Vector3(0.17, 0.5, 0.69), Vector3(0.045, 0.045, 0.025), QUILT, 4, 9)
	k.blob(Vector3(0.17, 0.38, 0.69), Vector3(0.04, 0.04, 0.025), Color("7fb34f"), 4, 9)
	k.rod(Vector3(-0.17, 0.33, 0.68), Vector3(-0.17, 0.33, 0.72), 0.035, 0.035, 10, SLATE)


## Rides the rails at 0.86. Pillars at both sides, a round beam across.
static func _gantry(k: MeshKit) -> void:
	var body := Color("5f8f8c")
	for z: float in [-0.66, 0.66]:
		_board(k, Vector3(0, 0.3, z), Vector3(0.18, 0.56, 0.1), 0.045, 0.045, body)
		for x: float in [-0.07, 0.07]:
			k.rod(Vector3(x, 0.0, z - 0.06), Vector3(x, 0.0, z + 0.06), 0.045, 0.045, 10, SLATE)
	k.rod(Vector3(0, 0.52, -0.72), Vector3(0, 0.52, 0.72), 0.075, 0.075, 12, CREAM)
	for z: float in [-0.74, 0.74]:
		k.blob(Vector3(0, 0.52, z), Vector3(0.08, 0.08, 0.04), BRASS, 4, 10)


## Slides along the beam. A copper motor with a rounded cap and a bit pointing down.
static func _spindle(k: MeshKit) -> void:
	_board(k, Vector3(0.1, 0.04, 0), Vector3(0.14, 0.3, 0.22), 0.06, 0.05, CREAM.darkened(0.08))
	k.rod(Vector3(0.19, 0.18, 0), Vector3(0.19, -0.14, 0), 0.085, 0.085, 12, COPPER)
	k.blob(Vector3(0.19, 0.19, 0), Vector3(0.085, 0.05, 0.085), COPPER.lightened(0.1), 4, 12)
	for y: float in [0.1, 0.02]:
		Homely._hoop(k, Vector3(0.19, y, 0), 0.087, 0.01, COPPER.darkened(0.15), Basis.IDENTITY, 14)
	k.blob(Vector3(0.19, -0.16, 0), Vector3(0.05, 0.035, 0.05), SLATE, 4, 10)
	k.rod(Vector3(0.19, -0.18, 0), Vector3(0.19, -0.3, 0), 0.022, 0.008, 6, Workshop.METAL.lightened(0.3))


## A board standing up, facing +Z: `size` is width, height and thickness.
static func _plaque(k: MeshKit, at: Vector3, size: Vector3, corner: float, bevel: float, col: Color) -> void:
	_board(k, at, Vector3(size.x, size.z, size.y), corner, bevel, col, Basis(Vector3.RIGHT, PI * 0.5))


# ------------------------------------------------------------------ more home and workshop

## A round seat at 0.48 with a knitted cushion, on three splayed legs.
static func _stool(k: MeshKit) -> void:
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		_leg(k, Vector3(cos(a) * 0.2, 0, sin(a) * 0.2), Vector3(cos(a) * 0.13, 0.42, sin(a) * 0.13), 0.034, DARK)
	Homely._hoop(k, Vector3(0, 0.17, 0), 0.168, 0.018, DARK.lightened(0.08), Basis.IDENTITY, 18)
	k.rod(Vector3(0, 0.405, 0), Vector3(0, 0.45, 0), 0.235, 0.245, 20, PALE.darkened(0.04))
	k.blob(Vector3(0, 0.45, 0), Vector3(0.245, 0.03, 0.245), PALE, 4, 20)
	k.blob(Vector3(0, 0.48, 0), Vector3(0.19, 0.035, 0.19), QUILT, 5, 18)
	for i in 6:
		var a := TAU * i / 6.0
		Homely._pin(k, Vector3(cos(a) * 0.1, 0.505, sin(a) * 0.1), 0.014, CREAM)
	Homely._pin(k, Vector3(0, 0.515, 0), 0.018, CREAM)


static func _sign_post(k: MeshKit) -> void:
	for x: float in [-0.68, 0.68]:
		_bun(k, Vector3(x, 0, -0.035), 0.075, DARK.darkened(0.1))
		k.rod(Vector3(x, 0.03, -0.035), Vector3(x, 1.56, -0.035), 0.06, 0.05, 10, DARK)
		k.blob(Vector3(x, 1.6, -0.035), Vector3(0.065, 0.07, 0.065), DARK.lightened(0.1), 5, 10)
	var beam: Array[Vector3] = []
	for i in 7:
		var t := i / 6.0
		beam.append(Vector3(lerpf(-0.68, 0.68, t), 1.5 + sin(PI * t) * 0.03, -0.035))
	Homely._path(k, beam, 0.05, DARK.lightened(0.04))
	# A little climbing flower on the left post.
	for i in 5:
		var y := 0.2 + i * 0.22
		var side := 1.0 if i % 2 else -1.0
		k.blob(Vector3(-0.68 + side * 0.05, y, 0.0), Vector3(0.05, 0.03, 0.04), Color("6ba843"), 4, 8)
		if i % 2 == 0:
			k.blob(Vector3(-0.68 + side * 0.06, y + 0.04, 0.03), Vector3.ONE * 0.03, Color("f58fb0"), 4, 8)


## Hangs from 1.48 and swings. Letters sit at 0.083 in front of the middle, 1.42 by 0.47.
static func _sign_board(k: MeshKit) -> void:
	_plaque(k, Vector3(0, 1.06, 0.035), Vector3(1.5, 0.56, 0.08), 0.1, 0.03, PALE)
	var frame: Array[Vector3] = []
	var centres: Array[Vector2] = [Vector2(0.66, 0.19), Vector2(-0.66, 0.19), Vector2(-0.66, -0.19), Vector2(0.66, -0.19)]
	for c in 4:
		for i in 4:
			var a := PI * 0.5 * c + PI * 0.5 * i / 3.0
			frame.append(Vector3(centres[c].x + cos(a) * 0.1, 1.06 + centres[c].y + sin(a) * 0.1, 0.04))
	frame.append(frame[0])
	Homely._path(k, frame, 0.032, DARK)
	for x: float in [-0.44, 0.44]:
		Homely._path(k, [Vector3(x, 1.48, 0), Vector3(x, 1.41, 0.02), Vector3(x, 1.36, 0.035)], 0.014, CREAM)
		Homely._hoop(k, Vector3(x, 1.35, 0.035), 0.025, 0.009, BRASS, Basis(Vector3.BACK, PI * 0.5), 10)


## A chest in little coloured drawers, each with a round knob and a label.
static func _parts_shelf(k: MeshKit) -> void:
	for x: float in [-0.7, 0.7]:
		for z: float in [-0.17, 0.17]:
			_bun(k, Vector3(x, 0, z), 0.06, DARK.darkened(0.1))
	for x: float in [-0.755, 0.755]:
		_board(k, Vector3(x, 0.96, 0), Vector3(0.075, 1.84, 0.44), 0.035, 0.03, DARK)
	_board(k, Vector3(0, 0.96, -0.2), Vector3(1.48, 1.8, 0.03), 0.012, 0.01, WOOD.darkened(0.15))
	for i in 5:
		_board(k, Vector3(0, 0.06 + i * 0.45, 0), Vector3(1.5 if i < 4 else 1.6, 0.05, 0.44 if i < 4 else 0.48), 0.04 if i < 4 else 0.08, 0.02, WOOD)
	_loaf(k, Vector3(0, 1.885, -0.01), Vector3(1.5, 0.035, 0.4), WOOD.darkened(0.04))
	for row in 4:
		for col in 5:
			var c: Color = [Color("e2604f"), Color("4fa3a5"), Color("f7c23a"), Color("5f8fe0"), Color("f58fb0"), Color("7fb34f")][(row * 2 + col) % 6]
			var at := Vector3(-0.58 + col * 0.29, 0.2 + row * 0.45, 0.03)
			_board(k, at, Vector3(0.255, 0.2, 0.36), 0.05, 0.035, c)
			k.blob(at + Vector3(0, -0.035, 0.185), Vector3(0.028, 0.028, 0.02), BRASS, 4, 9)
			k.blob(at + Vector3(0, 0.04, 0.178), Vector3(0.06, 0.024, 0.006), CREAM, 3, 10)


## A rounded plaque: the fish hangs at 1.7 in front, the words on the brass plate at 1.36.
## Two legs behind carry it, so it no longer hangs in the air away from a wall.
static func _trophy(k: MeshKit, legs := true) -> void:
	for x: float in ([-0.45, 0.45] if legs else []):
		_bun(k, Vector3(x, 0, -0.06), 0.045, DARK.darkened(0.1))
		k.rod(Vector3(x, 0.03, -0.06), Vector3(x, 1.3, -0.06), 0.032, 0.028, 8, DARK)
	_plaque(k, Vector3(0, 1.62, -0.02), Vector3(1.24, 0.84, 0.08), 0.16, 0.035, DARK)
	_plaque(k, Vector3(0, 1.62, 0.02), Vector3(1.08, 0.68, 0.04), 0.12, 0.015, PALE)
	_plaque(k, Vector3(0, 1.36, 0.045), Vector3(0.84, 0.15, 0.03), 0.06, 0.012, Color("e2b84a"))
	for x: float in [-0.5, 0.5]:
		k.blob(Vector3(x, 1.94, 0.045), Vector3(0.035, 0.035, 0.02), Color("e2b84a"), 4, 10)
	Homely._hoop(k, Vector3(0, 2.07, -0.02), 0.04, 0.01, BRASS, Basis(Vector3.RIGHT, PI * 0.5), 12)
	k.rod(Vector3(-0.2, 2.0, -0.02), Vector3(0, 2.07, -0.02), 0.008, 0.008, 5, CREAM)
	k.rod(Vector3(0.2, 2.0, -0.02), Vector3(0, 2.07, -0.02), 0.008, 0.008, 5, CREAM)


## A round lamp on a stand with three soft feet. It shines from 2.0 toward +Z.
static func _work_light(k: MeshKit) -> void:
	for i in 3:
		var a := TAU * i / 3.0 + PI * 0.5
		var foot := Vector3(cos(a) * 0.36, 0, sin(a) * 0.36)
		k.rod(Vector3(0, 0.9, 0), foot + Vector3.UP * 0.05, 0.026, 0.03, 8, Workshop.CASE)
		_bun(k, foot, 0.05, Workshop.CASE.lightened(0.1))
	k.blob(Vector3(0, 0.9, 0), Vector3.ONE * 0.05, Workshop.CASE.lightened(0.15), 4, 10)
	k.rod(Vector3(0, 0.9, 0), Vector3(0, 1.88, 0), 0.032, 0.028, 10, Workshop.METAL)
	k.blob(Vector3(0, 1.9, 0), Vector3.ONE * 0.045, Workshop.CASE, 4, 10)
	k.rod(Vector3(0, 1.92, 0), Vector3(0, 1.97, 0), 0.02, 0.02, 8, Workshop.METAL)
	k.rod(Vector3(0, 2.0, -0.12), Vector3(0, 2.0, 0.06), 0.1, 0.155, 16, Color("f7c23a"))
	k.blob(Vector3(0, 2.0, -0.12), Vector3(0.1, 0.1, 0.05), Color("f7c23a").darkened(0.08), 5, 16)
	Homely._hoop(k, Vector3(0, 2.0, 0.06), 0.155, 0.018, Color("f7c23a").lightened(0.1), Basis(Vector3.RIGHT, PI * 0.5), 18)
	k.blob(Vector3(0, 2.0, 0.055), Vector3(0.14, 0.14, 0.025), MeshKit.glow(Color("fff6dc"), 1.0), 5, 16)


## A pegboard with round corners and tools hung on it, on two posts, or on a wall without them.
static func _tool_wall(k: MeshKit, legs := true) -> void:
	for x: float in ([-0.86, 0.86] if legs else []):
		_bun(k, Vector3(x, 0, -0.06), 0.05, DARK.darkened(0.1))
		k.rod(Vector3(x, 0.03, -0.06), Vector3(x, 0.95, -0.06), 0.036, 0.032, 8, DARK)
	_plaque(k, Vector3(0, 1.45, -0.04), Vector3(1.9, 1.1, 0.06), 0.14, 0.025, PALE)
	for y: float in [0.9, 2.0]:
		k.rod(Vector3(-0.96, y, -0.02), Vector3(0.96, y, -0.02), 0.04, 0.04, 10, DARK)
		for x: float in [-0.96, 0.96]:
			k.blob(Vector3(x, y, -0.02), Vector3.ONE * 0.045, DARK.lightened(0.08), 4, 9)
	for row in 4:
		for col in 12:
			k.blob(Vector3(-0.8 + col * 0.145, 1.06 + row * 0.27, -0.008), Vector3(0.012, 0.012, 0.004), PALE.darkened(0.25), 3, 6)
	for i in 4:                        # screwdrivers
		var x := -0.8 + i * 0.13
		var c: Color = [Color("e2604f"), Color("f7c23a"), Color("4fa3a5"), Color("f58fb0")][i]
		k.rod(Vector3(x, 1.86, 0.03), Vector3(x, 1.7, 0.03), 0.036, 0.03, 9, c)
		k.blob(Vector3(x, 1.86, 0.03), Vector3(0.036, 0.02, 0.036), c.lightened(0.1), 4, 9)
		k.rod(Vector3(x, 1.7, 0.03), Vector3(x, 1.47 + 0.03 * i, 0.03), 0.012, 0.009, 6, Workshop.METAL)
	# A round little hammer.
	k.rod(Vector3(0.0, 1.82, 0.03), Vector3(0.0, 1.44, 0.03), 0.024, 0.028, 8, WOOD)
	k.rod(Vector3(-0.13, 1.86, 0.03), Vector3(0.1, 1.86, 0.03), 0.055, 0.055, 12, Workshop.METAL)
	k.blob(Vector3(0.1, 1.86, 0.03), Vector3(0.018, 0.06, 0.06), Workshop.METAL.lightened(0.2), 4, 12)
	# A saw with a round handle.
	k.fin(Vector3(0.24, 1.72, 0.02), Vector3(0.76, 1.68, 0.02), Vector3(0.76, 1.76, 0.02), Workshop.METAL.lightened(0.2))
	Homely._hoop(k, Vector3(0.82, 1.72, 0.03), 0.065, 0.022, Color("e2604f"), Basis(Vector3.RIGHT, PI * 0.5), 14)
	for i in 3:                        # spanners
		var x := -0.65 + i * 0.22
		k.rod(Vector3(x, 1.28, 0.03), Vector3(x, 1.04, 0.03), 0.018, 0.018, 6, Workshop.METAL)
		Homely._hoop(k, Vector3(x, 1.31, 0.03), 0.035, 0.014, Workshop.METAL, Basis(Vector3.RIGHT, PI * 0.5), 10)
	k.rod(Vector3(0.4, 1.22, 0.0), Vector3(0.4, 1.22, 0.07), 0.13, 0.13, 16, Color("f7c23a"))
	k.blob(Vector3(0.4, 1.22, 0.07), Vector3(0.05, 0.05, 0.012), Color("f7c23a").darkened(0.2), 4, 10)
	for i in 3:                        # a coil of rope
		Homely._hoop(k, Vector3(0.72, 1.18 - i * 0.012, 0.03 + i * 0.012), 0.12, 0.022, Color("d8c27a").darkened(0.04 * i), Basis(Vector3.RIGHT, PI * 0.5), 16)


## The little printed tugboat: a soft cabin with round windows and a chimney.
static func _tugboat(k: MeshKit) -> void:
	var pink := Workshop.PINK
	k.loft([[-0.3, 0.1, 0.02, 0.14], [-0.18, 0.1, 0.11, 0.12], [0.1, 0.09, 0.13, 0.1], [0.24, 0.09, 0.11, 0.11]], 10, pink, pink.darkened(0.1))
	_board(k, Vector3(0, 0.28, 0.02), Vector3(0.15, 0.16, 0.16), 0.05, 0.035, pink.lightened(0.12))
	_loaf(k, Vector3(0, 0.36, 0.02), Vector3(0.21, 0.035, 0.24), pink)
	k.rod(Vector3(0, 0.18, 0.16), Vector3(0, 0.36, 0.16), 0.04, 0.035, 10, pink.lightened(0.05))
	k.blob(Vector3(0, 0.365, 0.16), Vector3(0.038, 0.015, 0.038), Color("7a3d58"), 3, 10)
	for side: float in [-1.0, 1.0]:
		k.blob(Vector3(side * 0.077, 0.29, 0.02), Vector3(0.008, 0.032, 0.032), Color("7a3d58"), 3, 10)
	k.blob(Vector3(0, 0.29, -0.062), Vector3(0.032, 0.032, 0.008), Color("7a3d58"), 3, 10)
	# A little life ring on the side of the cabin.
	Homely._hoop(k, Vector3(0.085, 0.27, 0.06), 0.035, 0.012, CREAM, Basis(Vector3.BACK, PI * 0.5), 12)
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		k.blob(Vector3(0.088, 0.27 + sin(a) * 0.035, 0.06 + cos(a) * 0.035), Vector3(0.008, 0.012, 0.012), QUILT, 3, 6)
