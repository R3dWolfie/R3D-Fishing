class_name ReefLooks
## What the rooms under water look like: chubby copper hoops round bulging glass, plank
## floors, a round belly underneath. Every shape is made once and kept, by which sides are
## open, so a big home shares its meshes.

const FLOOR := 0.012               # the boards, hardly higher than where feet and rugs are, or both sink in
const COPPER := Color("d98850")
const BRASS := Color("edbb75")
const ENAMEL := Color("5d9a92")          # plates from the ferry, painted
const CLAY := Color("8b6163")            # baked round warm stones
const EMBER := Color("ff8a45")
const HONEY := Color("ffcf87")
const BOARD := Color("d9ae7c")
const BOARD_DARK := Color("b98458")
const GROOVE := Color("7a5640")
const CREAM := Color("f8e7c6")
const CEILING := Color("d8bf98")
const CORAL := Color("e8806a")
const SEA := Color("4aa3a0")
const ROPE := Color("e2c597")
const STONE := Color("a99c8e")
const FAN: Array[float] = [0.0, 0.035, 0.12, 0.27, 0.5, 0.76, 1.0]
const RING := 0.1                         # how fat the hoops are

static var _made := {}
static var _solid: ShaderMaterial
static var _glass: ShaderMaterial
static var _many := {}
static var _taken := {}
static var _skin: ShaderMaterial


static func solid() -> ShaderMaterial:
	if _solid == null:
		_solid = ShaderMaterial.new()
		_solid.shader = preload("res://shaders/reef_room.gdshader")
	return _solid


static func glass() -> ShaderMaterial:
	if _glass == null:
		_glass = ShaderMaterial.new()
		_glass.shader = preload("res://shaders/reef_glass.gdshader")
		_glass.render_priority = 1          # after the underside of the waves
	return _glass


## The same two for rooms drawn in batches: what differs comes with each copy.
static func many(see_through: bool) -> ShaderMaterial:
	if not _many.has(see_through):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/reef_glass_many.gdshader") if see_through else preload("res://shaders/reef_room_many.gdshader")
		var paints := PackedColorArray()
		for flower: String in Items.FLOWERS:
			paints.append(Items.LIST[flower].flower)
		m.set_shader_parameter("paints", paints)
		m.render_priority = 1 if see_through else 0
		_many[see_through] = m
	return _many[see_through]


## The water skin in a sea door.
static func membrane() -> ShaderMaterial:
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://shaders/reef_skin.gdshader")
		_skin.render_priority = 2
	return _skin


## Corners, directions and colours of a shape, kept so rooms can be put together fast.
static func arrays(mesh: ArrayMesh) -> Array:
	var id := mesh.get_instance_id()
	if not _taken.has(id):
		var a := mesh.surface_get_arrays(0)
		_taken[id] = [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_COLOR]]
	return _taken[id]


static func _once(key: String, build: Callable) -> ArrayMesh:
	if not _made.has(key):
		var s := Soft.new()
		build.call(s)
		_made[key] = s.commit() if not s.verts.is_empty() else null
	return _made[key]


## How strong a room has to be at that storey: 0 copper, 1 plated, 2 lined with warm stones.
static func frame_color(tier: int) -> Color:
	return [COPPER, ENAMEL, CLAY][tier]


static func trim_color(tier: int) -> Color:
	return trimmed([BRASS, COPPER, BRASS][tier])


## Which brush reaches what: the first coat takes hoops, sills and belly, the trim coat
## rails, crowns and skirting. Floors have the paper roller. Kept in the last steps of alpha.
static func trimmed(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 254.0 / 255.0)


static func plain(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 253.0 / 255.0)


# ------------------------------------------------------------------ building blocks

static func _up(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


static func _face(s: Soft, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-10:
		return
	if n.dot(na + nb + nc) < 0.0:
		s.verts.append_array([a, c, b])
		s.norms.append_array([na, nc, nb])
	else:
		s.verts.append_array([a, b, c])
		s.norms.append_array([na, nb, nc])
	s.cols.append_array([col, col, col])


static func _quad(s: Soft, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	_face(s, a, b, c, n, n, n, col)
	_face(s, a, c, d, n, n, n, col)


## Rows of points round the cell become a smooth surface facing away from `inside`.
## Without `walls` every piece of it is there, else only where that says so.
static func _surface(s: Soft, rows: Array, walls: Array[bool], inside: Vector3, col: Color) -> void:
	var n: int = rows[0].size()
	var normals: Array = []
	for i in rows.size():
		var row: PackedVector3Array = rows[i]
		var before: PackedVector3Array = rows[maxi(i - 1, 0)]
		var after: PackedVector3Array = rows[mini(i + 1, rows.size() - 1)]
		var line := PackedVector3Array()
		for j in n:
			var across := row[(j + 1) % n] - row[posmod(j - 1, n)]
			if across.length_squared() < 1e-8:
				across = before[(j + 1) % n] - before[posmod(j - 1, n)]
			var nn := across.cross(after[j] - before[j])
			var to := row[j] - inside
			if nn.length_squared() < 1e-12:
				nn = to
			line.append((nn if nn.dot(to) >= 0.0 else -nn).normalized())
		normals.append(line)
	for i in rows.size() - 1:
		var p: PackedVector3Array = rows[i]
		var q: PackedVector3Array = rows[i + 1]
		var np: PackedVector3Array = normals[i]
		var nq: PackedVector3Array = normals[i + 1]
		for j in n:
			if not walls.is_empty() and not walls[j]:
				continue
			var k := (j + 1) % n
			_face(s, p[j], p[k], q[k], np[j], np[k], nq[k], col)
			_face(s, p[j], q[k], q[j], np[j], nq[k], nq[j], col)


## A round bar along a line, smooth, with round ends when it doesn't close.
static func bar(s: Soft, points: PackedVector3Array, r: float, col: Color, closed := false, sides := 7) -> void:
	var n := points.size()
	if n < 2:
		return
	var rings: Array = []
	var outs: Array = []
	var side := Vector3.ZERO
	for i in n:
		var a := points[posmod(i - 1, n) if closed else maxi(i - 1, 0)]
		var b := points[(i + 1) % n if closed else mini(i + 1, n - 1)]
		var along := (b - a).normalized()
		if side == Vector3.ZERO:
			side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - along * side.dot(along)).normalized()
		var up := along.cross(side)
		var ring := PackedVector3Array()
		var out := PackedVector3Array()
		for j in sides:
			var t := TAU * j / sides
			var d := side * cos(t) + up * sin(t)
			out.append(d)
			ring.append(points[i] + d * r)
		rings.append(ring)
		outs.append(out)
	for i in (n if closed else n - 1):
		var k := (i + 1) % n
		var turn := 0
		if closed and i == n - 1:
			# The frame may come back twisted: join it to the nearest corner.
			var near := INF
			for j in sides:
				var far: float = (rings[0][j] as Vector3).distance_squared_to(rings[i][0])
				if far < near:
					near = far
					turn = j
		for j in sides:
			var j2 := (j + 1) % sides
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i][j2]
			var c: Vector3 = rings[k][(j2 + turn) % sides]
			var d: Vector3 = rings[k][(j + turn) % sides]
			var na: Vector3 = outs[i][j]
			var nb: Vector3 = outs[i][j2]
			var nc: Vector3 = outs[k][(j2 + turn) % sides]
			var nd: Vector3 = outs[k][(j + turn) % sides]
			_face(s, a, b, c, na, nb, nc, col)
			_face(s, a, c, d, na, nc, nd, col)
	if not closed:
		s.ball(points[0], Vector3.ONE * r, col, Basis.IDENTITY, 5)
		s.ball(points[-1], Vector3.ONE * r, col, Basis.IDENTITY, 5)


static func hoop(s: Soft, at: Vector3, r: float, thick: float, col: Color, turn := Basis.IDENTITY, steps := 26) -> void:
	var pts := PackedVector3Array()
	for i in steps:
		var a := TAU * i / steps
		pts.append(at + turn * Vector3(cos(a) * r, 0, sin(a) * r))
	bar(s, pts, thick, col, true)


## Lamps, rivets and seams that say how deep a room may stand.
static func _studs(s: Soft, points: PackedVector3Array, out: float, tier: int) -> void:
	if tier == 0:
		return
	var gap := 0.0
	for i in points.size() - 1:
		gap += points[i].distance_to(points[i + 1])
		if gap > 0.42:
			gap = 0.0
			s.ball(points[i] * Vector3(out, 1.0, out), Vector3.ONE * 0.036, MeshKit.glow(EMBER, 0.85) if tier == 2 else BRASS, Basis.IDENTITY, 4)


static func _lamp(s: Soft, top: float, at: float, tier: int, size := 1.0, off := Vector3.ZERO) -> void:
	bar(s, PackedVector3Array([off + Vector3(0, top, 0), off + Vector3(0, at + 0.12 * size, 0)]), 0.022, trim_color(tier), false, 5)
	s.ball(off + Vector3(0, at + 0.1 * size, 0), Vector3(0.2, 0.07, 0.2) * size, frame_color(tier), Basis.IDENTITY, 6)
	s.ball(off + Vector3(0, at, 0), Vector3(0.16, 0.13, 0.16) * size, MeshKit.glow(Color("ffdf9a"), 0.9), Basis.IDENTITY, 7)


# ------------------------------------------------------------------ pods

static func pod_glass(pod: ReefShape.Pod) -> ArrayMesh:
	return _once("pg" + pod.key(), func(s: Soft) -> void:
		var loop := pod.loop()
		var inside := Vector3(0, 1.2, 0)
		var top := pod.top()
		var rows: Array = []
		for i in 6:
			var y := top * i / 5.0
			var row := PackedVector3Array()
			for j in loop.at.size():
				row.append(_up(loop.at[j] + loop.out[j] * ReefShape.lean(y, top), y))
			rows.append(row)
		_surface(s, rows, loop.wall, inside, Color.WHITE)
		_fillings(pod, func(arc: PackedVector2Array, to: Vector2, corner: Vector2) -> void:
			for i in 5:
				for j in arc.size() - 1:
					var p: Array[Vector3] = []
					for q: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
						var y: float = top * q[0] / 5.0
						p.append(_up(arc[q[1]] + (to - arc[q[1]]).normalized() * ReefShape.lean(y, top), y))
					var n := _up((to - arc[j]).normalized(), 0.0)
					var m := _up((to - arc[j + 1]).normalized(), 0.0)
					_face(s, p[0], p[1], p[2], n, m, m, Color.WHITE)
					_face(s, p[0], p[2], p[3], n, m, n, Color.WHITE)
			if not pod.covered():
				_patch(s, arc, corner, pod.roof, Vector3.UP, Color.WHITE, true))
		if pod.covered():
			return
		rows = []
		for t in FAN:
			var row := PackedVector3Array()
			for p in loop.at:
				var q := p * (1.0 - t)
				row.append(_up(q, pod.roof(q)))
			rows.append(row)
		_surface(s, rows, [], inside, Color.WHITE))


## Calls `make` with the round line of every filled corner, the middle of its circle and
## the corner itself.
static func _fillings(pod: ReefShape.Pod, make: Callable) -> void:
	for d in 4:
		if pod.fill >> d & 1 == 0:
			continue
		var one := ReefShape.way(d)
		var two := ReefShape.way((d + 1) % 4)
		var corner := (one + two) * ReefShape.HALF
		var to := (one + two) * (ReefShape.HALF + ReefShape.FILL)
		var arc := PackedVector2Array()
		for i in 7:
			var a := PI * 0.5 * i / 6.0
			arc.append(to - (two * cos(a) + one * sin(a)) * ReefShape.FILL)
		make.call(arc, to, corner)


## The bit of floor, roof or belly between a corner and the round line that fills it.
static func _patch(s: Soft, arc: PackedVector2Array, corner: Vector2, high: Callable, up: Vector3, col: Color, curved := false) -> void:
	var steps: Array[float] = [0.0, 0.45, 0.78, 0.94, 1.0]
	for i in steps.size() - 1:
		for j in arc.size() - 1:
			var p: Array[Vector3] = []
			for q: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var at: Vector2 = corner.lerp(arc[q[1]], steps[q[0]])
				p.append(_up(at, high.call(at)))
			if not curved:
				_quad(s, p[0], p[1], p[2], p[3], up, col)
				continue
			var n: Array[Vector3] = []
			for q in p:
				var flat := Vector2(q.x, q.z)
				n.append(Vector3(float(high.call(flat - Vector2(0.06, 0))) - float(high.call(flat + Vector2(0.06, 0))), 0.12, float(high.call(flat - Vector2(0, 0.06))) - float(high.call(flat + Vector2(0, 0.06)))).normalized())
			_face(s, p[0], p[1], p[2], n[0], n[1], n[2], col)
			_face(s, p[0], p[2], p[3], n[0], n[2], n[3], col)


## `walls` has a bit for each border with a wall or door on it: the arch over it is filled.
static func pod_frame(pod: ReefShape.Pod, tier: int, walls: int, lamp: bool) -> ArrayMesh:
	return _once("pf%s,%d,%d,%s" % [pod.key(), tier, walls, lamp], func(s: Soft) -> void:
		var frame := frame_color(tier)
		var trim := trim_color(tier)
		var loop := pod.loop()
		var top := pod.top()
		for run: PackedInt32Array in _runs(loop):
			var closed := run.size() == loop.at.size() and loop.wall.count(true) == loop.at.size()
			var sill := PackedVector3Array()
			var rail := PackedVector3Array()
			for j in run:
				sill.append(_up(loop.at[j] + loop.out[j] * 0.03, 0.05))
				rail.append(_up(loop.at[j], top))
			_sill(s, sill, rail, closed, tier)
		_fillings(pod, func(arc: PackedVector2Array, to: Vector2, _corner: Vector2) -> void:
			var sill := PackedVector3Array()
			var rail := PackedVector3Array()
			for p in arc:
				sill.append(_up(p + (to - p).normalized() * 0.03, 0.05))
				rail.append(_up(p, top))
			_sill(s, sill, rail, false, tier))
		for d in 4:
			var e := (d + 1) % 4
			var one := ReefShape.way(d)
			var two := ReefShape.way(e)
			if not pod.has(d) and not pod.has(e):
				# A rib up the round corner and over to the crown.
				var r := pod.corner(d)
				var out := (one + two).normalized()
				var foot := (one + two) * (ReefShape.HALF - r) + out * r
				var rib := PackedVector3Array()
				for i in 6:
					var y := top * i / 5.0
					rib.append(_up(foot + out * ReefShape.lean(y, top), y))
				if not pod.covered():
					var through := not lamp and pod.has(d + 2) and pod.has(d + 3)
					for t: float in [0.05, 0.16, 0.32, 0.54, 0.8 if lamp else 1.0]:
						var q := foot * (1.0 - t)
						rib.append(_up(q, pod.roof(q)))
					if through:
						for t: float in [0.35, 0.7, 1.0]:
							var q := -(one + two) * ReefShape.HALF * t
							rib.append(_up(q, pod.roof(q)))
					elif not lamp:
						s.ball(_up(Vector2.ZERO, pod.roof(Vector2.ZERO) - 0.02), Vector3(0.13, 0.08, 0.13), trim, Basis.IDENTITY, 6)
				bar(s, rib, 0.062, frame, false, 6)
			elif pod.has(d) and pod.has(e) and pod.open >> (4 + d) & 1 == 0:
				var at := (one + two) * 1.43
				var high := pod.roof(at * 0.98)
				s.limb(_up(at, 0.0), _up(at, high), 0.1, 0.09, frame, false, 9)
				s.ball(_up(at, 0.05), Vector3(0.16, 0.1, 0.16), trim, Basis.IDENTITY, 6)
				s.ball(_up(at, high - 0.03), Vector3(0.15, 0.09, 0.15), trim, Basis.IDENTITY, 6)
			if d < 2 and pod.has(d):
				var arch := _arch(d, pod)
				# Thin inside a hall, fat where it reaches the floor.
				bar(s, arch, 0.05 if pod.has(d + 1) and pod.has(d + 3) else 0.085, frame, false, 6)
				_studs(s, arch, 1.0, tier)
				if walls >> d & 1:
					_lunette(s, d, arch)
		if pod.covered():
			# Beside the way up, when there is one.
			if lamp:
				_lamp(s, top, top - 0.17, tier, 1.0, Vector3(-1.0, 0, -1.0) if pod.hole else Vector3.ZERO)
			return
		var peak := pod.roof(Vector2.ZERO)
		if lamp:
			hoop(s, Vector3(0, peak - 0.03, 0), 0.3, 0.055, trim, Basis.IDENTITY, 14)
			_lamp(s, peak, 2.42, tier))


## What finishes a floor: a rounded skirting in shell white and a dark band with a brass line.
static func _border(s: Soft, at: PackedVector2Array, out: PackedVector2Array, closed: bool) -> void:
	var skirt := PackedVector3Array()
	for j in at.size():
		skirt.append(_up(at[j] - out[j] * 0.105, 0.07))
	bar(s, skirt, 0.055, trimmed(CREAM), closed, 6)
	for band: Array in [[0.17, 0.40, FLOOR + 0.004, BOARD_DARK.darkened(0.14)], [0.435, 0.475, FLOOR + 0.005, BRASS]]:
		for j in (at.size() if closed else at.size() - 1):
			var k := (j + 1) % at.size()
			_quad(s, _up(at[j] - out[j] * band[0], band[2]), _up(at[k] - out[k] * band[0], band[2]), _up(at[k] - out[k] * band[1], band[2]), _up(at[j] - out[j] * band[1], band[2]), Vector3.UP, plain(band[3]))


## A star of shell and coral laid into the middle of a big floor.
static func _star(s: Soft, size: float) -> void:
	for ring: Array in [[1.0, 0.93, BRASS], [0.9, 0.84, BOARD_DARK.darkened(0.14)]]:
		for i in 40:
			var a := Vector2.from_angle(TAU * i / 40.0) * size
			var b := Vector2.from_angle(TAU * (i + 1) / 40.0) * size
			_quad(s, _up(a * ring[0], FLOOR + 0.006), _up(b * ring[0], FLOOR + 0.006), _up(b * ring[1], FLOOR + 0.006), _up(a * ring[1], FLOOR + 0.006), Vector3.UP, plain(ring[2]))
	for i in 16:
		var a := TAU * i / 16.0
		var long := 0.8 if i % 2 == 0 else 0.5
		var tip := Vector2.from_angle(a) * size * long
		for side: float in [-1.0, 1.0]:
			var waist := Vector2.from_angle(a + side * PI / 16.0) * size * 0.27
			var tone: Color = [SEA, CORAL][(i / 2) % 2] if i % 2 == 0 else CREAM
			_face(s, _up(Vector2.ZERO, FLOOR + 0.007), _up(waist, FLOOR + 0.007), _up(tip, FLOOR + 0.007), Vector3.UP, Vector3.UP, Vector3.UP, plain(tone.lightened(0.12) if side > 0.0 else tone.darkened(0.08)))
	for i in 20:
		var a := Vector2.from_angle(TAU * i / 20.0) * size * 0.14
		var b := Vector2.from_angle(TAU * (i + 1) / 20.0) * size * 0.14
		_face(s, _up(Vector2.ZERO, FLOOR + 0.008), _up(a, FLOOR + 0.008), _up(b, FLOOR + 0.008), Vector3.UP, Vector3.UP, Vector3.UP, plain(BRASS))


## Shells, stars and beads on strings, to hang where ways cross. It turns by itself.
static func mobile() -> ArrayMesh:
	return _once("mobile", _mobile)


static func _mobile(s: Soft) -> void:
	hoop(s, Vector3(0, 0, 0), 0.52, 0.022, BRASS, Basis.IDENTITY, 20)
	for i in 9:
		var a := TAU * i / 9.0
		var from := Vector3(cos(a), 0, sin(a)) * 0.52
		var long := 0.34 + 0.2 * ((i * 4) % 3)
		s.limb(from, from - Vector3(0, long, 0), 0.006, 0.006, CREAM, false, 4)
		s.ball(from - Vector3(0, long * 0.4, 0), Vector3.ONE * 0.026, [SEA, CORAL, BRASS][i % 3], Basis.IDENTITY, 5)
		var at := from - Vector3(0, long + 0.05, 0)
		var turn := Basis(Vector3.UP, -a)
		match i % 3:
			0:
				for j in 5:
					var b := (j - 2) * 0.42
					s.ball(at + turn * Vector3(0, -cos(b) * 0.055, sin(b) * 0.06), Vector3(0.02, 0.065, 0.026), CREAM if j % 2 else CORAL.lightened(0.3), turn * Basis(Vector3.RIGHT, b), 5)
			1:
				for j in 5:
					var b := TAU * j / 5.0
					s.ball(at + turn * Vector3(0, -0.04 + cos(b) * 0.05, sin(b) * 0.05), Vector3(0.018, 0.045, 0.022), Color("f6c06a"), turn * Basis(Vector3.RIGHT, b), 5)
			2:
				s.ball(at - Vector3(0, 0.03, 0), Vector3.ONE * 0.055, MeshKit.glow(Color("bfeee6"), 0.4), Basis.IDENTITY, 7)


static func _sill(s: Soft, sill: PackedVector3Array, rail: PackedVector3Array, closed: bool, tier: int) -> void:
	bar(s, sill, RING, frame_color(tier), closed, 6)
	bar(s, rail, 0.045, trim_color(tier), closed, 4)
	_studs(s, sill, 1.055, tier)
	if tier == 2:
		var seam := PackedVector3Array()
		for p in sill:
			seam.append(p + Vector3(p.x, 0, p.z).normalized() * 0.055 + Vector3.UP * 0.115)
		bar(s, seam, 0.026, MeshKit.glow(EMBER, 0.8), closed, 5)


## Stretches of wall along an outline, as point numbers. Each runs on to its last corner.
static func _runs(loop: ReefShape.Loop) -> Array:
	var n := loop.at.size()
	var out: Array = []
	if loop.wall.count(false) == 0:
		out.append(PackedInt32Array(range(n)))
		return out
	for j in n:
		if loop.wall[j] and not loop.wall[posmod(j - 1, n)]:
			var run := PackedInt32Array([j])
			var k := j
			while loop.wall[k]:
				k = (k + 1) % n
				run.append(k)
			out.append(run)
	return out


## The line where two pods meet, from floor to floor over the roof. It leaves out the legs
## where the wall beside it has gone round.
static func _arch(d: int, pod: ReefShape.Pod) -> PackedVector3Array:
	var n := ReefShape.way(d)
	var along := ReefShape.way((d + 1) % 4)
	var top := pod.top()
	var out := PackedVector3Array()
	for s: float in [-1.0, 1.0]:
		var side := (d + 3) % 4 if s < 0.0 else (d + 1) % 4
		var leg := PackedVector3Array()
		var filled := pod.ends >> (4 + side) & 1 if s < 0.0 else pod.ends >> side & 1
		if not pod.has(side) and not filled:
			for i in 6:
				var y := top * i / 5.0
				leg.append(_up(n * ReefShape.HALF + along * s * (ReefShape.HALF + ReefShape.lean(y, top)), y))
		else:
			var end := n * ReefShape.HALF + along * s * ReefShape.HALF
			leg.append(_up(end, pod.roof(end)))
		if s < 0.0:
			out.append_array(leg)
			for t: float in [-0.96, -0.82, -0.5, 0.0, 0.5, 0.82, 0.96]:
				var p := n * ReefShape.HALF + along * ReefShape.HALF * t
				out.append(_up(p, pod.roof(p)))
		else:
			leg.reverse()
			out.append_array(leg)
	return out


## Fills the arch around a wall or door that stands on this border.
static func _lunette(s: Soft, d: int, arch: PackedVector3Array) -> void:
	var n := _up(ReefShape.way(d), 0)
	var along := _up(ReefShape.way((d + 1) % 4), 0)
	var plane := n * ReefShape.HALF
	for i in arch.size() - 1:
		var a := arch[i] - plane
		var b := arch[i + 1] - plane
		var ia := along * clampf(a.dot(along), -1.46, 1.46) + Vector3.UP * minf(a.y, 2.44)
		var ib := along * clampf(b.dot(along), -1.46, 1.46) + Vector3.UP * minf(b.y, 2.44)
		for side: float in [-1.0, 1.0]:
			var off := plane + n * side * 0.05
			_quad(s, a + off, b + off, ib + off, ia + off, n * side, BOARD if i % 2 else BOARD.lightened(0.06))


## Boards across the floor. `gone` leaves it open for a hatch or a pool: 0 whole, 1 round
## hole for a swimmer, 2 none at all.
static func pod_floor(pod: ReefShape.Pod, gone: int, flat: bool, tier: int, star := false) -> ArrayMesh:
	return _once("pl%d,%d,%s,%d,%d,%d,%s,%d,%s" % [pod.open, pod.tight, pod.square, pod.fill, pod.ends, gone, flat, tier, star], func(s: Soft) -> void:
		var loop := pod.loop()
		if gone == 0:
			_boards(s, pod.reach, 1.5, 6)
			if star:
				_star(s, 1.12)
		elif gone == 1:
			_round_boards(s, loop.at, ReefShape.HOLE)
		if gone < 2:
			for run: PackedInt32Array in _runs(loop):
				var closed := loop.wall.count(false) == 0
				var at := PackedVector2Array()
				var out := PackedVector2Array()
				for j in run:
					at.append(loop.at[j])
					out.append(loop.out[j] if loop.wall[j] or closed else loop.out[posmod(j - 1, loop.at.size())])
				_border(s, at, out, closed)
		_belly(s, loop, pod.inside, gone, flat, tier)
		_fillings(pod, func(arc: PackedVector2Array, to: Vector2, corner: Vector2) -> void:
			_patch(s, arc, corner, func(_q: Vector2) -> float: return FLOOR, Vector3.UP, plain(BOARD.darkened(0.06)))
			if gone < 2:
				var out := PackedVector2Array()
				for p in arc:
					out.append((to - p).normalized())
				_border(s, arc, out, false)
			var col := frame_color(tier).lerp(GROOVE, 0.25) if not flat else CEILING
			_patch(s, arc, corner, func(q: Vector2) -> float: return -0.12 if flat else -0.17 - 0.13 * smoothstep(0.0, 0.7, pod.inside(q)), Vector3.DOWN, col)
			for j in arc.size() - 1:
				var a := _up(arc[j] + (to - arc[j]).normalized() * 0.05, 0.02)
				var b := _up(arc[j + 1] + (to - arc[j + 1]).normalized() * 0.05, 0.02)
				_quad(s, a, b, b - Vector3.UP * 0.19, a - Vector3.UP * 0.19, _up((to - arc[j]).normalized(), 0), col)))


static func _boards(s: Soft, reach: Callable, half: float, count: int) -> void:
	var wide := half * 2.0 / count
	for i in count:
		for part in 2:
			var x0 := -half + (i + part * 0.5) * wide + (0.012 if part == 0 else 0.0)
			var x1 := -half + (i + 0.5 + part * 0.5) * wide - (0.012 if part == 1 else 0.0)
			var col := plain([BOARD, BOARD_DARK.lightened(0.16), BOARD.darkened(0.05)][i % 3])
			for side: float in [-1.0, 1.0]:
				var z0: float = reach.call(x0, side)
				var z1: float = reach.call(x1, side)
				if z0 < 0.02 or z1 < 0.02:
					continue
				_quad(s, Vector3(x0, FLOOR, 0), Vector3(x1, FLOOR, 0), Vector3(x1, FLOOR, z1 * side), Vector3(x0, FLOOR, z0 * side), Vector3.UP, col)
				_quad(s, Vector3(x0 - 0.03, 0.004, 0), Vector3(x1 + 0.03, 0.004, 0), Vector3(x1 + 0.03, 0.004, z1 * side), Vector3(x0 - 0.03, 0.004, z0 * side), Vector3.UP, plain(GROOVE))


## Boards that run out from a round hole like petals.
static func _round_boards(s: Soft, at: PackedVector2Array, hole: float) -> void:
	for j in at.size():
		var a := at[j]
		var b := at[(j + 1) % at.size()]
		if a.length() < hole + 0.03 and b.length() < hole + 0.03:
			continue
		var col := plain([BOARD, BOARD_DARK.lightened(0.16), BOARD.darkened(0.05)][j % 3])
		_quad(s, _up(a, FLOOR), _up(b, FLOOR), _up(b.normalized() * hole, FLOOR), _up(a.normalized() * hole, FLOOR), Vector3.UP, col)


## The round underside. Flat where another room lies below: that's its ceiling.
static func _belly(s: Soft, loop: ReefShape.Loop, inside: Callable, gone: int, flat: bool, tier: int) -> void:
	var col := frame_color(tier).lerp(GROOVE, 0.25) if not flat else CEILING
	var deep := func(p: Vector2) -> float: return -0.12 if flat else -0.17 - 0.13 * smoothstep(0.0, 0.7, float(inside.call(p)))
	var rows: Array = []
	for step: Vector2 in [Vector2(0.03, 0.02), Vector2(0.06, -0.07), Vector2(0.02, -0.12 if flat else -0.15)]:
		var row := PackedVector3Array()
		for j in loop.at.size():
			row.append(_up(loop.at[j] + loop.out[j] * step.x, step.y))
		rows.append(row)
	_surface(s, rows, loop.wall, Vector3(0, 0.4, 0), col)
	if gone == 2:
		return
	rows = []
	for t: float in [0.0, 0.12, 0.3, 0.6, 1.0]:
		var row := PackedVector3Array()
		for p in loop.at:
			var q := p.lerp(p.normalized() * ReefShape.HOLE if gone == 1 else Vector2.ZERO, t)
			row.append(_up(q, deep.call(q)))
		rows.append(row)
	_surface(s, rows, [], Vector3(0, 0.6, 0), col)


# ------------------------------------------------------------------ ladders

## Round the hole a ladder comes up through.
static func hole_rim(tier: int) -> ArrayMesh:
	return _once("holerim%d" % tier, func(s: Soft) -> void:
		hoop(s, Vector3(0, 0.03, 0), ReefShape.HOLE + 0.04, 0.075, frame_color(tier), Basis.IDENTITY, 28)
		hoop(s, Vector3(0, -0.12, 0), ReefShape.HOLE + 0.02, 0.06, trim_color(tier), Basis.IDENTITY, 28))


static func ladder(tall: float) -> ArrayMesh:
	return _once("ladder%.1f" % tall, func(s: Soft) -> void:
		for x: float in [-0.24, 0.24]:
			s.limb(Vector3(x, 0.02, 0), Vector3(x, tall, 0), 0.036, 0.036, ROPE.darkened(0.12), false, 7)
		var y := 0.24
		while y < tall:
			s.limb(Vector3(-0.27, y, 0), Vector3(0.27, y, 0), 0.034, 0.034, BRASS if roundi(y * 10.0) % 3 == 0 else ROPE, true, 7)
			y += 0.3125)


# ------------------------------------------------------------------ round openings

## The fat ring in a wall where something joins on. Its axis is -Z, in the plane of the
## wall; `inward` is how far it reaches into the room at each angle of the ring.
static func collar(tier: int, inward: PackedFloat32Array = PackedFloat32Array(), key := "") -> ArrayMesh:
	return _once("collar%d%s" % [tier, key], func(s: Soft) -> void:
		var steps := 26
		var frame := frame_color(tier)
		var lip := PackedVector3Array()
		var rim := PackedVector3Array()
		for i in steps:
			var a := TAU * i / steps
			var dir := Vector3(cos(a), sin(a), 0)
			var at := dir * ReefShape.TUBE + Vector3.UP * ReefShape.TUBE_Y
			lip.append(at + Vector3(0, 0, inward[i] if inward.size() == steps else 0.0))
			rim.append(at + Vector3(0, 0, -0.16))
		bar(s, lip, RING, frame, true)
		_surface(s, [rim, lip], [], Vector3(0, ReefShape.TUBE_Y, 0), frame)
		var inner: Array = []
		for row: PackedVector3Array in [rim, lip]:
			var line := PackedVector3Array()
			for p in row:
				line.append(Vector3(p.x * 0.985, ReefShape.TUBE_Y + (p.y - ReefShape.TUBE_Y) * 0.985, p.z))
			inner.append(line)
		var back := Soft.new()
		_surface(back, inner, [], Vector3(0, ReefShape.TUBE_Y, 0), frame.lightened(0.08))
		back.verts.reverse()
		back.cols.reverse()
		back.norms.reverse()
		for i in back.norms.size():
			back.norms[i] = -back.norms[i]
		s.verts.append_array(back.verts)
		s.norms.append_array(back.norms)
		s.cols.append_array(back.cols)
		if tier > 0:
			for i in 13:
				var a := TAU * (i + 0.5) / 13.0
				s.ball(Vector3(cos(a), sin(a), 0) * (ReefShape.TUBE + 0.085) + Vector3(0, ReefShape.TUBE_Y, lip[i * 2].z + 0.045), Vector3.ONE * 0.036, MeshKit.glow(EMBER, 0.85) if tier == 2 else BRASS, Basis.IDENTITY, 4)
		# Something to walk on across the ring.
		var deep := 0.0
		for z in inward:
			deep = maxf(deep, z)
		_quad(s, Vector3(-ReefShape.TUBE_FLOOR, 0.034, -0.2), Vector3(ReefShape.TUBE_FLOOR, 0.034, -0.2), Vector3(ReefShape.TUBE_FLOOR, 0.034, deep + 0.1), Vector3(-ReefShape.TUBE_FLOOR, 0.034, deep + 0.1), Vector3.UP, BOARD.darkened(0.06)))


## A slab with a round opening, between a round room and a square one in the rock.
static func plate() -> ArrayMesh:
	return _once("plate", func(s: Soft) -> void:
		var steps := 32
		for i in steps:
			var pair: Array[Vector3] = []
			for j in 2:
				var a := TAU * (i + j) / steps
				var dir := Vector2(cos(a), sin(a))
				var edge := dir * minf(1.5 / maxf(absf(dir.x), 0.001), (1.55 if dir.y > 0.0 else 0.98) / maxf(absf(dir.y), 0.001))
				pair.append(Vector3(dir.x * ReefShape.TUBE, ReefShape.TUBE_Y + dir.y * ReefShape.TUBE, 0))
				pair.append(Vector3(edge.x, ReefShape.TUBE_Y + edge.y, 0))
			for z: float in [-1.0, 1.0]:
				var off := Vector3(0, 0, z * 0.06)
				_quad(s, pair[0] + off, pair[1] + off, pair[3] + off, pair[2] + off, Vector3(0, 0, z), [Color("8c7a6c"), Color("988678"), Color("7f6f64")][i % 3]))


# ------------------------------------------------------------------ the dome

static func dome_glass() -> ArrayMesh:
	return _once("dome", func(s: Soft) -> void:
		var rows: Array = []
		for y: float in [0.0, 0.3, 0.6, 0.9, 1.4, 1.9, 2.4, 2.9, 3.4, 3.85, 4.25, 4.6, 4.9, 5.1, 5.24, ReefShape.DOME_TALL]:
			var row := PackedVector3Array()
			for p in ReefShape.dome_ring(y):
				row.append(_up(p, y))
			rows.append(row)
		_surface(s, rows, [], Vector3(0, 0.9, 0), Color.WHITE))


## A point on the dome: side d, how far round its corner (0 to a quarter turn), how high.
static func dome_point(d: int, a: float, y: float) -> Vector3:
	var n := ReefShape.way(d)
	var along := ReefShape.way((d + 1) % 4)
	var corner := ReefShape.dome_corner(y)
	return _up(((n + along) * (ReefShape.DOME - corner) + (n * cos(a) + along * sin(a)) * corner) * ReefShape.dome_share(y), y)


## `corners` has a bit for each corner with a way out: its rib ends over the opening.
## `high` pulls the lamp up under the crown, over the heads of people on a balcony.
static func dome_frame(tier: int, corners := 0, high := false) -> ArrayMesh:
	return _once("df%d,%d,%s" % [tier, corners, high], func(s: Soft) -> void:
		var frame := frame_color(tier)
		var trim := trim_color(tier)
		for row: Array in [[0.06, 0.17, frame, 1.01], [2.46, 0.075, trim, 1.0], [4.9, 0.12, frame, 1.0]]:
			var pts := PackedVector3Array()
			for p in ReefShape.dome_ring(row[0]):
				pts.append(_up(p * float(row[3]), row[0]))
			bar(s, pts, row[1], row[2], true, 8)
			if row[0] < 1.0:
				_studs(s, pts, 1.04, tier)
				if tier == 2:
					var seam := PackedVector3Array()
					for p in pts:
						seam.append(p * Vector3(1.012, 1, 1.012) + Vector3.UP * 0.19)
					bar(s, seam, 0.036, MeshKit.glow(EMBER, 0.8), true, 5)
		for d in 4:
			for a: float in [0.09, PI * 0.25, PI * 0.5 - 0.09]:
				var rib := PackedVector3Array()
				var thick := 0.095 if a == PI * 0.25 else 0.066
				for y: float in [0.05, 0.5, 0.95, 1.5, 2.05, 2.16, 2.6, 3.1, 3.6, 4.05, 4.45, 4.75, 4.9]:
					if y < 2.1 and a == PI * 0.25 and corners >> d & 1:
						continue
					rib.append(dome_point(d, a, y))
				bar(s, rib, thick, frame, false, 8)
				if a == PI * 0.25:
					s.ball(dome_point(d, a, 2.46), Vector3.ONE * 0.16, trim, Basis.IDENTITY, 6)
		# Over the crown and down to a big lamp with three little ones round it.
		for i in 6:
			var way := Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0))
			var pts := PackedVector3Array()
			for y: float in [4.9, 5.1, 5.22, 5.3]:
				pts.append(way * ReefShape.DOME * ReefShape.dome_share(y) + Vector3.UP * y)
			bar(s, pts, 0.055, trim, false, 6)
		s.ball(Vector3(0, 5.33, 0), Vector3(0.42, 0.16, 0.42), frame, Basis.IDENTITY, 8)
		s.ball(Vector3(0, 5.5, 0), Vector3(0.13, 0.17, 0.13), trim, Basis.IDENTITY, 7)
		var lamp := Vector3.UP * (0.93 if high else 0.0)
		bar(s, PackedVector3Array([Vector3(0, 5.3, 0), Vector3(0, 3.95, 0) + lamp]), 0.035, trim, false, 6)
		s.ball(Vector3(0, 3.92, 0) + lamp, Vector3(0.46, 0.16, 0.46), frame, Basis.IDENTITY, 9)
		s.ball(Vector3(0, 3.7, 0) + lamp, Vector3(0.36, 0.31, 0.36), MeshKit.glow(Color("ffdf9a"), 0.9), Basis.IDENTITY, 10)
		hoop(s, Vector3(0, 3.72, 0) + lamp, 0.4, 0.05, trim, Basis.IDENTITY, 20)
		for i in 3:
			var way := Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0))
			bar(s, PackedVector3Array([Vector3(0, 3.96, 0) + lamp + way * 0.4, Vector3(0, 4.0, 0) + lamp + way * 0.72, Vector3(0, 3.72, 0) + lamp + way * 0.86]), 0.026, trim, false, 5)
			s.ball(Vector3(0, 3.6, 0) + lamp + way * 0.86, Vector3(0.13, 0.14, 0.13), MeshKit.glow(HONEY, 0.85), Basis.IDENTITY, 7))


## `gone` has a bit for each of the nine cells whose floor is a hatch, a pool or glass.
static func dome_floor(gone: int, tier: int) -> ArrayMesh:
	return _once("dl%d,%d" % [gone, tier], func(s: Soft) -> void:
		for cx in 3:
			for cz in 3:
				if gone >> (cx + cz * 3) & 1:
					continue
				var mid := Vector2(cx - 1, cz - 1) * Pieces.CELL
				for i in 6:
					for part in 2:
						var x0 := mid.x - 1.5 + (i + part * 0.5) * 0.5 + (0.012 if part == 0 else 0.0)
						var x1 := mid.x - 1.5 + (i + 0.5 + part * 0.5) * 0.5 - (0.012 if part == 1 else 0.0)
						var far := [ReefShape.dome_reach(x0), ReefShape.dome_reach(x1)]
						var z: Array[float] = [clampf(mid.y - 1.5, -far[0], far[0]), clampf(mid.y - 1.5, -far[1], far[1]), clampf(mid.y + 1.5, -far[1], far[1]), clampf(mid.y + 1.5, -far[0], far[0])]
						var col := plain([BOARD, BOARD_DARK.lightened(0.16), BOARD.darkened(0.05)][i % 3])
						_quad(s, Vector3(x0, FLOOR, z[0]), Vector3(x1, FLOOR, z[1]), Vector3(x1, FLOOR, z[2]), Vector3(x0, FLOOR, z[3]), Vector3.UP, col)
						_quad(s, Vector3(x0 - 0.03, 0.004, z[0]), Vector3(x1 + 0.03, 0.004, z[1]), Vector3(x1 + 0.03, 0.004, z[2]), Vector3(x0 - 0.03, 0.004, z[3]), Vector3.UP, plain(GROOVE))
						if gone != 0:
							_quad(s, Vector3(x0 - 0.03, -0.14, z[0]), Vector3(x1 + 0.03, -0.14, z[1]), Vector3(x1 + 0.03, -0.14, z[2]), Vector3(x0 - 0.03, -0.14, z[3]), Vector3.DOWN, frame_color(tier).lerp(GROOVE, 0.25))
		var ring_in := ReefShape.dome_ring(0.0)
		var ring_out := PackedVector2Array()
		for j in ring_in.size():
			var across := ring_in[(j + 1) % ring_in.size()] - ring_in[posmod(j - 1, ring_in.size())]
			ring_out.append(Vector2(across.y, -across.x).normalized())
		_border(s, ring_in, ring_out, true)
		if gone >> 4 & 1 == 0:
			_star(s, 1.75)
		var rows: Array = []
		var steps := [Vector2(1.012, 0.02), Vector2(1.025, -0.12), Vector2(1.0, -0.26)] if gone != 0 else [Vector2(1.012, 0.02), Vector2(1.025, -0.12), Vector2(0.99, -0.3), Vector2(0.86, -0.46), Vector2(0.6, -0.58), Vector2(0.3, -0.62), Vector2(0.0, -0.62)]
		var ring := ReefShape.dome_ring(ReefShape.DOME_WAIST)
		for step: Vector2 in steps:
			var row := PackedVector3Array()
			for p in ring:
				row.append(_up(p * step.x, step.y))
			rows.append(row)
		_surface(s, rows, [], Vector3(0, 1.0, 0), frame_color(tier).lerp(GROOVE, 0.25)))


# ------------------------------------------------------------------ feet

const ROCK := Color("cdb79c")
const ROCK_DARK := Color("a98f7c")

## A stone column that opens like a flower under the rooms it carries. The top is one
## piece, the stem is stretched to the ground, and the foot lies on the slope.
static func column_top() -> ArrayMesh:
	return _once("coltop", func(s: Soft) -> void:
		var rows: Array = []
		for step: Vector2 in [Vector2(1.36, -0.2), Vector2(1.3, -0.33), Vector2(1.02, -0.52), Vector2(0.74, -0.78), Vector2(0.55, -1.1), Vector2(0.46, -1.45)]:
			var row := PackedVector3Array()
			for i in 18:
				var a := TAU * i / 18.0
				var r := step.x * (1.0 + 0.035 * sin(a * 9.0) * step.x)
				row.append(Vector3(cos(a) * r, step.y, sin(a) * r))
			rows.append(row)
		_surface(s, rows, [], Vector3(0, -0.7, 0), ROCK)
		hoop(s, Vector3(0, -0.27, 0), 1.33, 0.08, ROCK.lightened(0.1), Basis.IDENTITY, 24)
		hoop(s, Vector3(0, -1.42, 0), 0.47, 0.075, ROCK_DARK, Basis.IDENTITY, 18))


static func column_stem() -> ArrayMesh:
	return _once("colstem", func(s: Soft) -> void:
		var rows: Array = []
		for i in 5:
			var row := PackedVector3Array()
			for j in 14:
				var a := TAU * j / 14.0
				row.append(Vector3(cos(a), 0, sin(a)) * (0.46 + 0.05 * i / 4.0) + Vector3.DOWN * i / 4.0)
			rows.append(row)
		_surface(s, rows, [], Vector3(0, -0.5, 0), ROCK.darkened(0.05)))


static func column_foot() -> ArrayMesh:
	return _once("colfoot", func(s: Soft) -> void:
		s.ball(Vector3(0, 0.0, 0), Vector3(0.98, 0.34, 0.94), ROCK_DARK, Basis.IDENTITY, 10)
		s.ball(Vector3(0, 0.24, 0), Vector3(0.68, 0.24, 0.68), ROCK, Basis.IDENTITY, 9)
		for i in 7:
			var a := i * 2.399
			var r := 0.82 + 0.16 * (i % 3)
			s.ball(Vector3(cos(a) * r, 0.02, sin(a) * r), Vector3(0.3 + 0.05 * (i % 2), 0.2 + 0.04 * (i % 3), 0.27), [ROCK_DARK.lightened(0.08), ROCK, ROCK_DARK][i % 3], Basis(Vector3.UP, a), 6))


## For a room that sits close to the sand: a low cushion of round stones.
static func plinth() -> ArrayMesh:
	return _once("plinth", func(s: Soft) -> void:
		s.ball(Vector3(0, -0.5, 0), Vector3(1.32, 0.5, 1.32), ROCK, Basis.IDENTITY, 11)
		for i in 9:
			var a := TAU * i / 9.0
			s.ball(Vector3(cos(a) * 1.1, -0.72, sin(a) * 1.1), Vector3(0.36, 0.3, 0.3), [ROCK_DARK, ROCK.lightened(0.05), ROCK_DARK.lightened(0.1)][i % 3], Basis(Vector3.UP, -a), 7))


## Thin legs for a room with a way out through its floor.
static func leg() -> ArrayMesh:
	return _once("leg", func(s: Soft) -> void:
		s.limb(Vector3.ZERO, Vector3(0, -1, 0), 0.16, 0.12, ROCK, false, 10))


static func foot() -> ArrayMesh:
	return _once("foot", func(s: Soft) -> void:
		s.ball(Vector3(0, 0.02, 0), Vector3(0.38, 0.17, 0.38), ROCK_DARK, Basis.IDENTITY, 8)
		for i in 4:
			var a := TAU * i / 4.0 + 0.4
			s.ball(Vector3(cos(a) * 0.3, 0.0, sin(a) * 0.3), Vector3(0.15, 0.1, 0.13), ROCK.lightened(0.05 * (i % 2)), Basis.IDENTITY, 5))


## Paper on the floor or the ceiling of a pod, cut to its round corners. Bits 0 to 3:
## corners that stick out, 4 to 7: those that are nearly square.
static func deck(k: MeshKit, shape: int, y: float, top: bool) -> void:
	var ring := PackedVector3Array()
	for d in 4:
		var n := ReefShape.way(d)
		var along := ReefShape.way((d + 1) % 4)
		if shape >> d & 1 == 0:
			ring.append(_up((n + along) * ReefShape.HALF, y))
			continue
		var r := ReefShape.TIGHT if shape >> (4 + d) & 1 else ReefShape.CORNER
		for i in 7:
			var a := PI * 0.5 * i / 6.0
			ring.append(_up((n + along) * (ReefShape.HALF - r) + (n * cos(a) + along * sin(a)) * (r - 0.03), y))
	for i in ring.size():
		k.tri_out(Vector3(0, y, 0), ring[i], ring[(i + 1) % ring.size()], Color.BLACK, Vector3(0, y + (-1.0 if top else 1.0), 0))


## A pattern for the floor of a dome, in its own outline.
static func deck_dome(k: MeshKit, gone: int, y: float) -> void:
	for cx in 3:
		for cz in 3:
			if gone >> (cx + cz * 3) & 1:
				continue
			for i in 6:
				var x0 := (cx - 1) * 3.0 - 1.5 + i * 0.5
				var x1 := x0 + 0.5
				var z0 := (cz - 1) * 3.0 - 1.5
				var a := ReefShape.dome_reach(x0) - 0.08
				var b := ReefShape.dome_reach(x1) - 0.08
				k.quad_out(Vector3(x0, y, clampf(z0, -a, a)), Vector3(x1, y, clampf(z0, -b, b)), Vector3(x1, y, clampf(z0 + 3.0, -b, b)), Vector3(x0, y, clampf(z0 + 3.0, -a, a)), Color.BLACK, Vector3(0, y - 1.0, 0))


## Soft stones that hold the sand back where a room is set into a slope.
static func bank_stone(i: int) -> ArrayMesh:
	return _once("bank%d" % (i % 3), func(s: Soft) -> void:
		s.ball(Vector3(0, -0.06, 0), Vector3(0.36, 0.15 + 0.03 * (i % 3), 0.24), [ROCK_DARK, ROCK, ROCK_DARK.lightened(0.1)][i % 3], Basis(Vector3.UP, 0.3 * (i % 3)), 7)
		s.ball(Vector3(0.2, -0.05, 0.12), Vector3(0.17, 0.11, 0.15), ROCK.darkened(0.06), Basis.IDENTITY, 5))


# ------------------------------------------------------------------ where a room breaks the surface

## A fat float where the water meets the glass.
static func surface_ring(pod: ReefShape.Pod) -> ArrayMesh:
	return _once("sring%d,%d,%s,%d,%d" % [pod.open, pod.tight, pod.square, pod.fill, pod.ends], func(s: Soft) -> void:
		var loop := pod.loop()
		var y := -Pieces.level_y(-1)
		for run: PackedInt32Array in _runs(loop):
			var closed := run.size() == loop.at.size() and loop.wall.count(true) == loop.at.size()
			for part in 2:
				var pts := PackedVector3Array()
				for j in run:
					pts.append(_up(loop.at[j] + loop.out[j] * (ReefShape.lean(y) + 0.13), y + 0.02 + 0.2 * part))
				bar(s, pts, 0.17 if part == 0 else 0.075, CORAL if part == 0 else CREAM, closed, 8)
		_fillings(pod, func(arc: PackedVector2Array, to: Vector2, _corner: Vector2) -> void:
			for part in 2:
				var pts := PackedVector3Array()
				for p in arc:
					pts.append(_up(p + (to - p).normalized() * (ReefShape.lean(y) + 0.13), y + 0.02 + 0.2 * part))
				bar(s, pts, 0.17 if part == 0 else 0.075, CORAL if part == 0 else CREAM, false, 8)))


## A round deck on the roof with a lid in it and a lantern on a crook.
static func top_hatch(y: float) -> ArrayMesh:
	return _once("tophatch%.2f" % y, func(s: Soft) -> void:
		s.ball(Vector3(0, y - 0.02, 0), Vector3(1.02, 0.13, 1.02), BOARD_DARK, Basis.IDENTITY, 12)
		s.ball(Vector3(0, y + 0.05, 0), Vector3(0.95, 0.09, 0.95), BOARD, Basis.IDENTITY, 12)
		hoop(s, Vector3(0, y + 0.03, 0), 1.03, 0.075, COPPER, Basis.IDENTITY, 26)
		hoop(s, Vector3(0, y + 0.15, 0), 0.5, 0.075, BRASS, Basis.IDENTITY, 22)
		s.ball(Vector3(0, y + 0.17, 0), Vector3(0.5, 0.15, 0.5), SEA, Basis.IDENTITY, 11)
		s.ball(Vector3(0, y + 0.33, 0), Vector3(0.11, 0.05, 0.11), BRASS, Basis.IDENTITY, 7)
		bar(s, PackedVector3Array([Vector3(-0.17, y + 0.3, 0), Vector3(-0.1, y + 0.42, 0), Vector3(0.1, y + 0.42, 0), Vector3(0.17, y + 0.3, 0)]), 0.03, BRASS, false, 6)
		bar(s, PackedVector3Array([Vector3(0.86, y, 0.3), Vector3(0.88, y + 0.95, 0.31), Vector3(0.78, y + 1.15, 0.27), Vector3(0.62, y + 1.1, 0.21)]), 0.034, COPPER, false, 6)
		s.ball(Vector3(0.62, y + 0.93, 0.21), Vector3(0.12, 0.15, 0.12), MeshKit.glow(HONEY, 0.95), Basis.IDENTITY, 8)
		s.ball(Vector3(0.62, y + 1.08, 0.21), Vector3(0.12, 0.05, 0.12), BRASS, Basis.IDENTITY, 6))
