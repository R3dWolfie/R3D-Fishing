class_name ReefPit
## The hole in the sand that a room stands in. The sea floor is left out there, so without
## this you'd look under it from inside: here are the sides of the hole, and its bottom.

const STEPS := 6
const BOTTOM := -0.16              # just under the boards
const BACK := ReefShape.BULGE + 0.06
const LAYER := 1 << 11             # room lamps skip it: sand behind glass stays in the shade

static var _sand: ShaderMaterial


static func dig(base: Base, p: Base.Piece, root: Node3D) -> void:
	if Net.dedicated:
		return
	var middle := Pieces.center(p.cell)
	var kit := MeshKit.new()
	for c in ReefRooms.cells(p.kind, p.cell):
		var at := Pieces.center(c)
		if c.y != p.cell.y or base.world.caves.is_inside(at + Vector3.UP) or base._ground_max(at, 1.48) <= at.y - 0.14:
			continue
		_floor(base, kit, at, at - middle)
		for d in 4:
			if not base.is_room(c + Pieces.DIRS[d]):          # else the hole goes on there
				_side(base, kit, c, at - middle, d)
	if kit.verts.is_empty():
		return
	if _sand == null:
		_sand = ShaderMaterial.new()
		_sand.shader = preload("res://shaders/reef_pit.gdshader")
		_sand.set_shader_parameter("tint", base.world.terrain.mat.get_shader_parameter("tint"))
	var mi := base._mesh(root, kit.commit(), _sand)
	mi.layers = LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(mi, 70.0)


static func _high(base: Base, at: Vector3, x: float, z: float) -> float:
	return base.world.terrain.height(at.x + x, at.z + z) - at.y


static func _floor(base: Base, kit: MeshKit, at: Vector3, off: Vector3) -> void:
	var wide := Pieces.CELL / STEPS
	for i in STEPS:
		for j in STEPS:
			var p: Array[Vector3] = []
			var most := -9.0
			for q: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var x := q.x * wide - 1.5
				var z := q.y * wide - 1.5
				var y := _high(base, at, x, z)
				most = maxf(most, y)
				p.append(off + Vector3(x, minf(y, BOTTOM), z))
			if most > BOTTOM:
				kit.quad_out(p[0], p[1], p[2], p[3], Color(0.45, 0, 0), off + Vector3.DOWN * 9.0)


## The sand stands back as far as the glass leans out. Seen from in here that's a wall, a
## strip of bottom and the underside of the sand over it.
static func _side(base: Base, kit: MeshKit, c: Vector3i, off: Vector3, d: int) -> void:
	var at := Pieces.center(c)
	var way := Vector3(Pieces.DIRS[d])
	var along := Vector3(Pieces.DIRS[(d + 1) % 4])
	var from := -1.5 - (0.0 if base.is_room(c + Pieces.DIRS[(d + 3) % 4]) else BACK)
	var to := 1.5 + (0.0 if base.is_room(c + Pieces.DIRS[(d + 1) % 4]) else BACK)
	var low := Color(0.45, 0, 0)
	var high := Color(1, 0, 0)
	for i in STEPS:
		var inner: Array[Vector3] = []
		var outer: Array[Vector3] = []
		var tops: Array[float] = []
		for t: float in [i / float(STEPS), (i + 1) / float(STEPS)]:
			var p := way * 1.5 + along * lerpf(from, to, t)
			var q := p + way * BACK
			inner.append(p)
			outer.append(q)
			tops.append_array([_high(base, at, p.x, p.z), _high(base, at, q.x, q.z)])
		if maxf(maxf(tops[0], tops[1]), maxf(tops[2], tops[3])) <= BOTTOM:
			continue
		var p0 := off + inner[0]
		var p1 := off + inner[1]
		var q0 := off + outer[0]
		var q1 := off + outer[1]
		var up := Vector3.UP
		var foot := kit.verts.size()
		kit.quad_out(q0 + up * minf(tops[1], BOTTOM), q1 + up * minf(tops[3], BOTTOM), q1 + up * tops[3], q0 + up * tops[1], low, off + way * 9.0)
		for n in range(foot, kit.verts.size()):
			if kit.verts[n].y - off.y > BOTTOM + 0.02:
				kit.cols[n] = high
		kit.quad_out(p0 + up * minf(tops[0], BOTTOM), p1 + up * minf(tops[2], BOTTOM), q1 + up * minf(tops[3], BOTTOM), q0 + up * minf(tops[1], BOTTOM), low, off + Vector3.DOWN * 9.0)
		# A hair under the sea floor, so only we see it.
		if minf(tops[0], tops[2]) > BOTTOM:
			kit.quad_out(p0 + up * (tops[0] - 0.02), p1 + up * (tops[2] - 0.02), q1 + up * (tops[3] - 0.02), q0 + up * (tops[1] - 0.02), high, off + Vector3.UP * 9.0)
