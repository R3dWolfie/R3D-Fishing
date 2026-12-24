class_name CocoModel
extends RefCounted
## The Coconut: one big coconut lying on its side. Three round windows make its face, two
## eyes and a mouth. Palm leaves paddle it along from behind, three stubby feet carry it on
## the sea floor, and on top there's sand, a rope rail and a little palm. Where everything
## is comes from CocoHull.

const LAMP := Vector3(0, 2.05, -3.95)
const STACK := Vector3(-0.95, 2.02, 2.72)
const FLOOR := CocoHull.FLOOR
const DECK := CocoHull.DECK
const ON := 0.34                       # a seat is this much under its cushion, as on the other ships
## The captain, two friends beside him, three on the rim of the pool.
const SEATS := [
	Vector3(0, FLOOR + 0.50 - ON, -2.62), Vector3(-1.16, FLOOR + 0.46 - ON, -2.02), Vector3(1.16, FLOOR + 0.46 - ON, -2.02),
	Vector3(0, FLOOR + 0.36 - ON, 1.44), Vector3(-0.93, FLOOR + 0.36 - ON, 2.35), Vector3(0.93, FLOOR + 0.36 - ON, 2.35),
]
## Which way each of them looks, from the bow round to the left.
const TURNS := [0.0, 0.30, -0.30, PI, -PI / 2, PI / 2]
const FEET := [Vector3(0, -2.4, -2.05), Vector3(-1.45, -2.1, 1.30), Vector3(1.45, -2.1, 1.30)]
const PANEL := -0.66                   # the wall is wood up to here
const PALM_TOP := Vector3(0.12, DECK + 1.72, -0.86)

const HUSK := Color("9a673d")
const PALE := Color("c99a63")
const DARK := Color("5d3b26")
const FLESH := Color("f1e4c9")
const SKIN := Color("8a5a3a")          # the thin brown skin between husk and flesh
const WOOD := Color("d59b61")
const SAND := Color("efd9a7")
const ROPE := Color("e2c597")
const LEAF := Color("74ad4c")
const CUSHION := Color("e07a5f")
const BRASS := WalnutModel.BRASS
const COPPER := WalnutModel.COPPER
const TILE := Color("5fa39c")
const BLUSH := Color("eb9a83")

static var _tone := LEAF               # set only while a coloured mesh is being built
static var _husk_mat: ShaderMaterial
static var _flesh_mat: ShaderMaterial
static var _boards_mat: ShaderMaterial
static var _glass_mat: ShaderMaterial
static var _pool_mat: ShaderMaterial


static func _mesh(key: String, build: Callable) -> ArrayMesh:
	return WalnutModel._make("coco_" + key, func(k: MeshKit) -> void:
		var s := Soft.new()
		build.call(s)
		DeepLooks.join(k, s))


static func _coloured(key: String, build: Callable, tone: Color) -> ArrayMesh:
	_tone = tone
	var made := _mesh("%s:%s" % [key, tone.to_html(false)], build)
	_tone = LEAF
	return made


static func _materials() -> void:
	if _husk_mat != null:
		return
	var holes := PackedVector4Array()
	var ways := PackedVector3Array()
	for w: Array in CocoHull.WINDOWS:
		holes.append(Vector4(w[0].x, w[0].y, w[0].z, w[2]))
		ways.append(w[1])
	_husk_mat = ShaderMaterial.new()
	_flesh_mat = ShaderMaterial.new()
	_boards_mat = ShaderMaterial.new()
	for m: ShaderMaterial in [_husk_mat, _flesh_mat, _boards_mat]:
		m.shader = preload("res://shaders/coco_husk.gdshader")
		m.set_shader_parameter("holes", holes)
		m.set_shader_parameter("ways", ways)
	_flesh_mat.set_shader_parameter("fibres", 0.0)
	_boards_mat.set_shader_parameter("fibres", 0.0)
	_flesh_mat.set_shader_parameter("panel", PANEL)
	_flesh_mat.set_shader_parameter("panel_tone", WOOD.lightened(0.20))
	_husk_mat.set_shader_parameter("flat_top", DECK - 0.05)
	_glass_mat = ShaderMaterial.new()
	_pool_mat = ShaderMaterial.new()
	for m: ShaderMaterial in [_glass_mat, _pool_mat]:
		m.shader = preload("res://shaders/coco_glass.gdshader")
		m.render_priority = 2                   # after the sea
	_pool_mat.set_shader_parameter("ripple", 1.0)


## What the windows should know about the water outside, from Mood.
static func water_is(haze: Color, thick: float) -> void:
	_materials()
	for m: ShaderMaterial in [_glass_mat, _pool_mat]:
		m.set_shader_parameter("haze", haze)
		m.set_shader_parameter("thick", thick)


static func dress(parent: Node3D) -> Dictionary:
	_materials()
	var shell := WalnutModel.mesh(parent, _mesh("shell", _shell), _husk_mat)
	var flesh := WalnutModel.mesh(parent, _mesh("flesh", _flesh), _flesh_mat)
	var boards := WalnutModel.mesh(parent, _mesh("boards", _boards), _boards_mat)
	var fixed := WalnutModel.mesh(parent, _mesh("fixed", _fittings))
	var inner := WalnutModel.mesh(parent, _mesh("inside", _inside))
	var top := WalnutModel.mesh(parent, _mesh("top", _top))
	var rings := WalnutModel.mesh(parent, _coloured("rings", _rings, COPPER))
	var cushions := WalnutModel.mesh(parent, _coloured("cushions", _cushions, CUSHION))
	var glass := WalnutModel.mesh(parent, _mesh("glass", _glass), _glass_mat)
	var pool := WalnutModel.mesh(parent, _mesh("pool", _pool), _pool_mat)
	for m: MeshInstance3D in [glass, pool]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glints := WalnutModel.mesh(parent, _mesh("glints", _glints))
	glints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var scratches := WalnutModel.mesh(parent, _mesh("scuffs", _scuffs))
	scratches.visible = false
	var lids: Array[MeshInstance3D] = []
	for eye: int in [CocoHull.EYE_L, CocoHull.EYE_R]:
		var lid := WalnutModel.mesh(parent, _mesh("lid%d" % eye, _lid.bind(eye)))
		lid.transform = _lid_place(eye)
		lid.visible = false
		lids.append(lid)
	var feet: Array[MeshInstance3D] = []
	for at: Vector3 in FEET:
		var foot := WalnutModel.mesh(parent, _mesh("foot", _foot))
		foot.position = Vector3(at.x, CocoHull.FEET, at.z)
		feet.append(foot)
	# The tail: six leaves in a round fan.
	var fins: Array[MeshInstance3D] = []
	for i in 6:
		var fin := WalnutModel.mesh(parent, _coloured("tail", _tail, LEAF))
		fins.append(fin)
	var crown: Array[MeshInstance3D] = []
	for i in 7:
		crown.append(WalnutModel.mesh(parent, _coloured("frond", _frond, LEAF)))
	var hatch := WalnutModel.mesh(parent, _mesh("hatch", _hatch))
	hatch.position = Vector3(CocoHull.LADDER.x, DECK + 0.06, CocoHull.LADDER.y + 0.42)
	var flame := WalnutModel.mesh(parent, _mesh("wick", func(s: Soft) -> void:
		s.ball(LAMP, Vector3(0.15, 0.17, 0.15), MeshKit.glow(WalnutModel.GOLD), Basis.IDENTITY, 8)))
	flame.visible = false
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(0, 1.12, -0.35)
	bulb.light_color = Color("ffd3a0")
	bulb.omni_range = 6.0
	bulb.omni_attenuation = 0.9
	bulb.light_specular = 0.0
	bulb.distance_fade_enabled = true
	bulb.distance_fade_begin = 55.0
	bulb.distance_fade_length = 15.0
	parent.add_child(bulb)
	# What comes out of the big window, on the husk round it, on the feet and on whoever looks out.
	var porch := OmniLight3D.new()
	porch.position = CocoHull.WINDOWS[CocoHull.MOUTH][0] + Vector3(0.0, 0.35, -1.75)
	porch.light_color = Color("ffcf98")
	porch.omni_range = 6.5
	porch.omni_attenuation = 0.8
	porch.light_specular = 0.0
	porch.light_energy = 0.0
	porch.visible = false
	porch.distance_fade_enabled = true
	porch.distance_fade_begin = 45.0
	porch.distance_fade_length = 15.0
	parent.add_child(porch)
	var label := Label3D.new()
	label.transform = _board() * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.058))
	label.font_size = 72
	label.pixel_size = 0.0046
	label.outline_size = 0
	label.modulate = DARK
	label.width = 380.0
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	parent.add_child(label)
	var drop := CocoSparks.dress(parent).merged(CocoCradle.dress(parent))
	return drop.merged({"fixed": fixed, "shell": shell, "glass": glass, "fins": fins, "wick": flame, "label": label, "scuffs": scratches,
		"hulls": [shell], "paint": [shell], "flesh": flesh, "boards": boards, "inner": inner, "top": top, "rings": rings, "cushions": cushions,
		"pool": pool, "glints": glints, "lids": lids, "feet": feet, "crown": crown, "hatch": hatch, "bulb": bulb, "porch": porch})


## Its own paints: window rings, leaves and cushions. The hull colours go on by themselves.
static func wear(model: Dictionary, looks: Dictionary) -> void:
	model.rings.mesh = _coloured("rings", _rings, ShipLooks.colour(ShipLooks.pick_of(looks, "porthole"), COPPER))
	model.cushions.mesh = _coloured("cushions", _cushions, ShipLooks.colour(ShipLooks.pick_of(looks, "cushions"), CUSHION))
	var tone := ShipLooks.colour(ShipLooks.pick_of(looks, "fins"), LEAF)
	for fin: MeshInstance3D in model.fins:
		fin.mesh = _coloured("tail", _tail, tone)
	for leaf: MeshInstance3D in model.crown:
		leaf.mesh = _coloured("frond", _frond, tone)


# ------------------------------------------------------------------ the nut

## A round tube along a line of points, without cracks where it bends. A line that ends where
## it began becomes a ring.
static func _tube(s: Soft, points: Array, r: float, tone: Color, sides := 8) -> void:
	var many := points.size()
	var ring := (points[0] as Vector3).distance_to(points[-1]) < 0.001
	var rows: Array = []
	var normals: Array = []
	var side := Vector3.ZERO
	for i in many:
		var a: Vector3 = points[i - 1] if i > 0 else (points[-2] if ring else points[0])
		var b: Vector3 = points[i + 1] if i < many - 1 else (points[1] if ring else points[-1])
		var way := (b - a).normalized()
		if side == Vector3.ZERO:
			side = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		else:
			side = (side - way * side.dot(way)).normalized()
		var up := side.cross(way)
		var line: Array[Vector3] = []
		var out: Array[Vector3] = []
		for j in sides:
			var n := side * cos(TAU * j / sides) + up * sin(TAU * j / sides)
			line.append(points[i] + n * r)
			out.append(n)
		rows.append(line)
		normals.append(out)
	if ring:
		rows[-1] = rows[0]
		normals[-1] = normals[0]
		# The frame may have turned on the way round: join corners that lie closest.
		var last: Vector3 = rows[-2][0]
		var shift := 0
		for j in sides:
			if rows[0][j].distance_to(last) < rows[0][shift].distance_to(last):
				shift = j
		rows[-1] = rows[0].slice(shift) + rows[0].slice(0, shift)
		normals[-1] = normals[0].slice(shift) + normals[0].slice(0, shift)
	for i in many - 1:
		for j in sides:
			var k := (j + 1) % sides
			for t: Array in [[[i, j], [i + 1, j], [i + 1, k]], [[i, j], [i + 1, k], [i, k]]]:
				var p: Array = t.map(func(at: Array) -> Vector3: return rows[at[0]][at[1]])
				var n: Array = t.map(func(at: Array) -> Vector3: return normals[at[0]][at[1]])
				if (p[2] - p[0]).cross(p[1] - p[0]).dot(n[0] + n[1] + n[2]) < 0.0:
					p = [p[0], p[2], p[1]]
					n = [n[0], n[2], n[1]]
				s.verts.append_array(p)
				s.norms.append_array(n)
				s.cols.append_array([tone, tone, tone])
	if not ring:
		s.ball(points[0], Vector3.ONE * r, tone, Basis.IDENTITY, 6)
		s.ball(points[-1], Vector3.ONE * r, tone, Basis.IDENTITY, 6)

static func _way(t: float, a: float) -> Vector3:
	return Vector3(sin(t) * cos(a), sin(t) * sin(a), -cos(t))


static func _shell(s: Soft) -> void:
	var rows: Array = []
	for i in 31:
		var line: Array[Vector3] = []
		for j in 40:
			var a := TAU * j / 40.0
			# Three soft ridges run along a coconut's husk.
			var lump := 0.05 * cos(a * 3.0 + PI * 0.5) * pow(sin(PI * i / 30.0), 0.7)
			line.append(CocoHull.skin(_way(PI * clampf(i / 30.0, 0.0001, 0.9999), a), lump - 0.02))
		rows.append(line)
	s.sheet(rows, func(_i: int, _j: int) -> Color: return HUSK, Vector3.ZERO, true, false)
	for i in s.verts.size():
		var at := s.verts[i]
		# Paler on top where the sun gets to it, and round the bow like a face.
		var sunny := smoothstep(-0.6, 2.3, at.y)
		var bow := smoothstep(-2.6, -4.3, at.z)
		s.cols[i] = HUSK.lerp(PALE, 0.42 * sunny + 0.34 * bow).darkened(0.10 * smoothstep(-0.3, -2.4, at.y))


## The white inside of it, seen from the room.
static func _flesh(s: Soft) -> void:
	var rows: Array = []
	for i in 27:
		var line: Array[Vector3] = []
		for j in 40:
			var w := _way(PI * clampf(i / 26.0, 0.0001, 0.9999), TAU * j / 40.0)
			line.append(Vector3(w.x * CocoHull.IN.x, w.y * (CocoHull.IN.y if w.y > 0.0 else CocoHull.IN_LOW), w.z * CocoHull.IN.z))
		rows.append(line)
	s.sheet(rows, func(_i: int, _j: int) -> Color: return FLESH, Vector3.ZERO, true, false)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	for i in range(0, s.verts.size(), 3):
		if maxf(s.verts[i].y, maxf(s.verts[i + 1].y, s.verts[i + 2].y)) < FLOOR - 0.05:
			continue                         # nobody ever looks under the boards
		for j: int in [0, 2, 1]:
			var at := s.verts[i + j]
			v.append(at)
			n.append(-s.norms[i + j])
			# A little warmer towards the floor and up in the round of the ceiling.
			c.append(FLESH.lerp(Color("efd9b4"), 0.55 * smoothstep(-0.2, FLOOR, at.y) + 0.25 * smoothstep(1.2, 2.05, at.y)))
	s.verts = v
	s.norms = n
	s.cols = c


## Warm planks from bow to stern, cut to the round of the wall. The pool's hole is the shader's.
static func _boards(s: Soft) -> void:
	var size := CocoHull.floor_size(-0.02)
	var wide := 0.30
	var many := ceili(size.x / wide)
	for n in range(-many, many):
		var left := n * wide + 0.006
		var right := (n + 1) * wide - 0.006
		for i in 24:
			var z0 := -size.y + i * size.y / 12.0
			var z1 := z0 + size.y / 12.0
			var w0 := size.x * sqrt(maxf(0.0, 1.0 - pow(z0 / size.y, 2.0)))
			var w1 := size.x * sqrt(maxf(0.0, 1.0 - pow(z1 / size.y, 2.0)))
			var a := Vector3(clampf(left, -w0, w0), FLOOR, z0)
			var b := Vector3(clampf(right, -w0, w0), FLOOR, z0)
			var c := Vector3(clampf(right, -w1, w1), FLOOR, z1)
			var d := Vector3(clampf(left, -w1, w1), FLOOR, z1)
			if (b - a).length() + (c - d).length() < 0.01:
				continue
			var tone := WOOD.darkened(0.05 * posmod(n * 2 + (i + posmod(n * 5, 7)) / 7, 3)).lerp(Color("e6b884"), 0.25)
			for t: Array in [[a, b, c], [a, c, d]]:
				if (t[1] - t[0]).cross(t[2] - t[0]).length() < 0.00001:
					continue
				var up: bool = (t[2] - t[0]).cross(t[1] - t[0]).y > 0.0
				s.verts.append_array([t[0], t[1], t[2]] if up else [t[0], t[2], t[1]])
				s.norms.append_array([Vector3.UP, Vector3.UP, Vector3.UP])
				s.cols.append_array([tone, tone, tone])
	# Dark underneath, so the gaps between them are lines.
	var ring: Array[Vector3] = []
	var mid: Array[Vector3] = []
	for j in 40:
		ring.append(Vector3(cos(TAU * j / 40.0) * size.x, FLOOR - 0.03, sin(TAU * j / 40.0) * size.y))
		mid.append(Vector3(0, FLOOR - 0.03, 0))
	s.sheet([mid, ring], func(_i: int, _j: int) -> Color: return DARK, Vector3(0, -9, 0), true, false)


# ------------------------------------------------------------------ windows

static func _circle(window: int, r: float, lip: float, inner := false) -> Array:
	var out: Array = []
	var steps := 44 if window == CocoHull.MOUTH else 26
	for i in steps + 1:
		var a := TAU * i / steps
		out.append(CocoHull.onto(window, cos(a) * r, sin(a) * r, lip, inner))
	return out


static func _rings(s: Soft) -> void:
	for w in CocoHull.POOL_HOLE:
		var r: float = CocoHull.WINDOWS[w][2]
		var fat := 0.125 if w == CocoHull.MOUTH else 0.085
		_tube(s, _circle(w, r + 0.03, 0.02), fat, _tone, 9 if w == CocoHull.MOUTH else 7)
		_tube(s, _circle(w, r + 0.02, -0.01, true), 0.062, _tone.lightened(0.05), 6)
		# Round brass heads to hold it.
		for i in (12 if w == CocoHull.MOUTH else 6):
			var a := TAU * (i + 0.5) / (12.0 if w == CocoHull.MOUTH else 6.0)
			s.ball(CocoHull.onto(w, cos(a) * (r + 0.05), sin(a) * (r + 0.05), fat * 0.92), Vector3.ONE * 0.034, _tone.lightened(0.30), Basis.IDENTITY, 5)


## Clear round glass, a little domed. Red says how dark it is from outside: the eyes are dark.
static func _glass(s: Soft) -> void:
	for w in CocoHull.POOL_HOLE:
		var r: float = CocoHull.WINDOWS[w][2] + 0.03
		var rows: Array = []
		for part: float in [0.001, 0.3, 0.55, 0.8, 1.0]:
			var line: Array = _circle(w, r * part, 0.02 + 0.10 * r * (1.0 - part * part))
			line.pop_back()
			rows.append(line)
		var dark := 1.0 if w in [CocoHull.EYE_L, CocoHull.EYE_R] else (0.22 if w == CocoHull.MOUTH else 0.0)
		s.sheet(rows, func(_i: int, _j: int) -> Color: return Color(dark, 0, 0), Vector3.ZERO, true, false)


static func _pool(s: Soft) -> void:
	var rows: Array = []
	for part: float in [0.001, 0.5, 1.0]:
		var line: Array[Vector3] = []
		for j in 28:
			line.append(Vector3(CocoHull.POOL.x + cos(TAU * j / 28.0) * 0.82 * part, CocoHull.POOL_TOP, CocoHull.POOL.y + sin(TAU * j / 28.0) * 0.82 * part))
		rows.append(line)
	s.sheet(rows, func(_i: int, _j: int) -> Color: return Color.BLACK, Vector3(0, -9, 0), true, false)


## The bright spots that make eyes of them, on the outside of the glass.
static func _glints(s: Soft) -> void:
	for eye: int in [CocoHull.EYE_L, CocoHull.EYE_R]:
		for spot: Array in [[Vector2(-0.13, 0.15), 0.105], [Vector2(0.13, -0.13), 0.052]]:
			var at := CocoHull.onto(eye, spot[0].x, spot[0].y, 0.055)
			s.ball(at, Vector3(spot[1], spot[1] * 1.12, 0.02), MeshKit.glow(Color("fffdf4"), 0.25), Basis.looking_at(CocoHull.WINDOWS[eye][1]), 7)


static func _lid_place(eye: int) -> Transform3D:
	var d: Vector3 = CocoHull.WINDOWS[eye][1]
	var side := d.cross(Vector3.UP).normalized()
	return Transform3D(Basis(side, side.cross(d).normalized(), -d), CocoHull.onto(eye, 0.0, CocoHull.WINDOWS[eye][2] + 0.05, 0.08))


## A round lid that comes down over an eye, hung from its upper edge.
static func _lid(s: Soft, eye: int) -> void:
	var r: float = CocoHull.WINDOWS[eye][2] + 0.06
	var back := _lid_place(eye).affine_inverse()
	var rows: Array = []
	for part: float in [0.001, 0.35, 0.65, 0.88, 1.0]:
		var line: Array = _circle(eye, r * part, 0.08 + 0.10 * sqrt(1.0 - part * part))
		line.pop_back()
		rows.append(line.map(func(p: Vector3) -> Vector3: return back * p))
	s.sheet(rows, func(_i: int, _j: int) -> Color: return HUSK.lerp(PALE, 0.62), Vector3(0, -0.3, 1.0), true, true)
	var lash: Array = []
	for i in 9:
		var a := lerpf(PI * 1.12, PI * 1.88, i / 8.0)
		lash.append(back * CocoHull.onto(eye, cos(a) * r * 0.94, sin(a) * r * 0.94, 0.125))
	_tube(s, lash, 0.036, DARK, 7)


# ------------------------------------------------------------------ everything else that doesn't move

static func _fittings(s: Soft) -> void:
	_face(s)
	_rope_ladder(s)
	# What the feet slide up and down on.
	for at: Vector3 in FEET:
		s.limb(Vector3(at.x, CocoHull.FEET + 0.80, at.z), Vector3(at.x, at.y + 0.55, at.z), 0.20, 0.20, COPPER.darkened(0.1), true, 12)
	_tufts(s)
	_lantern(s)
	# The name on a little board under the rail.
	var board := _board()
	s.ball(board * Vector3(0, 0, -0.03), Vector3(1.0, 0.23, 0.075), WOOD.lightened(0.22), board.basis, 11)
	for x: float in [-0.86, 0.86]:
		s.ball(board * Vector3(x, 0, 0.028), Vector3.ONE * 0.034, BRASS, Basis.IDENTITY, 5)
	# Where the bubbles come out, behind the rail.
	s.limb(STACK - Vector3(0.05, 0.42, 0.10), STACK, 0.10, 0.085, COPPER, true, 10)
	s.ring(STACK, Vector2(0.095, 0.095), 0.03, BRASS)


## What only whoever is close by can see, through the windows or from inside.
static func _inside(s: Soft) -> void:
	_reveals(s)
	_ribs(s)
	_front_seat(s)
	_garland(s)
	_pool_rim(s)
	_ladder(s)
	_hanging_lamp(s)
	_tap(s)
	# A rope lies where the wall meets the boards.
	var edge: Array = []
	var size := CocoHull.floor_size(0.03)
	for i in 49:
		edge.append(Vector3(cos(TAU * i / 48.0) * size.x, FLOOR + 0.045, sin(TAU * i / 48.0) * size.y))
	_tube(s, edge, 0.055, ROPE, 6)


## A brass tap in the white wall, for coconut water, with half a shell under it.
static func _tap(s: Soft) -> void:
	var at := CocoThings.TAP
	var way := Vector3(0.86, 0, -0.51)
	var turn := Basis.looking_at(way)
	s.ball(at - way * 0.10, Vector3(0.105, 0.105, 0.035), BRASS, turn, 7)
	_tube(s, [at - way * 0.12, at + way * 0.05, at + way * 0.115 + Vector3.DOWN * 0.02, at + way * 0.135 + Vector3.DOWN * 0.10], 0.030, BRASS, 6)
	s.ball(at + way * 0.135 + Vector3.DOWN * 0.105, Vector3(0.040, 0.022, 0.040), BRASS, Basis.IDENTITY, 7)
	s.limb(at + way * 0.02 + Vector3.UP * 0.02, at + way * 0.02 + Vector3.UP * 0.095, 0.018, 0.018, BRASS, false, 7)
	s.ball(at + way * 0.02 + Vector3.UP * 0.115, Vector3(0.062, 0.034, 0.062), CUSHION, Basis.IDENTITY, 7)
	# The bowl hangs on the wall by a peg.
	var low := at + way * 0.09 + Vector3.DOWN * 0.36
	s.ball(low, Vector3(0.150, 0.110, 0.150), SKIN, Basis.IDENTITY, 7)
	s.ball(low + Vector3.UP * 0.052, Vector3(0.142, 0.062, 0.142), FLESH, Basis.IDENTITY, 7)
	s.ball(low + Vector3.UP * 0.088, Vector3(0.108, 0.030, 0.108), Color("dff0ea"), Basis.IDENTITY, 7)


## The way through the husk at each window: brown skin outside, then white.
static func _reveals(s: Soft) -> void:
	for w in CocoHull.POOL_HOLE:
		var r: float = CocoHull.WINDOWS[w][2]
		var outer: Array = _circle(w, r + 0.01, 0.0)
		var inner: Array = _circle(w, r + 0.01, 0.0, true)
		outer.pop_back()
		inner.pop_back()
		var third: Array = []
		for i in outer.size():
			third.append(outer[i].lerp(inner[i], 0.35))
		var from := s.verts.size()
		s.sheet([outer, third, inner], func(i: int, _j: int) -> Color: return SKIN if i == 0 else FLESH.darkened(0.04), (outer[0] + outer[outer.size() / 2]) * 0.5, true, false)
		_turn_in(s, from)


## Turns what was built since `from` inside out.
static func _turn_in(s: Soft, from: int) -> void:
	for i in range(from, s.verts.size(), 3):
		var v := s.verts[i + 1]
		s.verts[i + 1] = s.verts[i + 2]
		s.verts[i + 2] = v
		var n := s.norms[i + 1]
		s.norms[i + 1] = -s.norms[i + 2]
		s.norms[i + 2] = -n
		s.norms[i] = -s.norms[i]


## Where the name hangs: on its right side under the rope, facing out.
static func _board() -> Transform3D:
	var way := Vector3(cos(0.50), sin(0.50), 0.0)
	var out := (way / CocoHull.R).normalized()
	var up := out.cross(Vector3.FORWARD).normalized()
	return Transform3D(Basis(up.cross(out), up, out), CocoHull.skin(way, 0.05))


## Three soft wooden ribs from the boards up over the ceiling, and a rail along the panels.
static func _ribs(s: Soft) -> void:
	for z: float in [-0.75, 0.86, 2.52]:
		var k := sqrt(1.0 - pow(z / CocoHull.IN.z, 2.0))
		var arch: Array = []
		var from := -asin(clampf(-(FLOOR - 0.02) / (CocoHull.IN_LOW * k), 0.0, 1.0))
		for i in 31:
			var a := lerpf(from, PI - from, i / 30.0)
			arch.append(Vector3(cos(a) * CocoHull.IN.x * k, sin(a) * (CocoHull.IN.y if sin(a) > 0.0 else CocoHull.IN_LOW) * k, z))
		_tube(s, arch, 0.075, WOOD.lightened(0.06), 9)
	var rail: Array = []
	var size := Vector2(CocoHull.IN.x, CocoHull.IN.z) * sqrt(1.0 - pow(PANEL / CocoHull.IN_LOW, 2.0))
	# From one side of the big window all the way round to the other.
	for i in 57:
		var a := lerpf(-PI / 2 + 0.415, PI * 1.5 - 0.415, i / 56.0)
		rail.append(Vector3(cos(a) * size.x, PANEL, sin(a) * size.y))
	_tube(s, rail, 0.045, WOOD.darkened(0.06), 7)


static func _front(x: float, y: float) -> Vector3:
	return Vector3(x / CocoHull.R.x, y / CocoHull.R.y, -sqrt(maxf(0.01, 1.0 - pow(x / CocoHull.R.x, 2.0) - pow(y / CocoHull.R.y, 2.0))))


## Two warm cheeks beside its mouth.
static func _face(s: Soft) -> void:
	for side: float in [-1.0, 1.0]:
		var way := _front(1.74 * side, 0.50)
		s.ball(CocoHull.skin(way, 0.0), Vector3(0.27, 0.17, 0.05), BLUSH, Basis.looking_at((way / CocoHull.R).normalized()), 9)


## One loose fibre, bent and thin at its end. There are many, so each is only a few faces.
static func _hair(s: Soft, root: Vector3, tip: Vector3, r: float, tone: Color) -> void:
	var way := (tip - root).normalized()
	var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(way)
	var mid := root.lerp(tip, 0.55) + up * root.distance_to(tip) * 0.10
	var rows: Array = []
	for row: Array in [[root, 1.0], [mid, 0.72], [tip, 0.05]]:
		var line: Array[Vector3] = []
		for j in 5:
			line.append(row[0] + (side * cos(TAU * j / 5.0) + up * sin(TAU * j / 5.0)) * r * row[1])
		rows.append(line)
	s.sheet(rows, func(i: int, _j: int) -> Color: return tone.lightened(0.08 * i), mid, true, false)


## A starfish with five fat arms.
static func _star(s: Soft, at: Vector3, r: float, tone: Color, turn: Basis) -> void:
	for i in 5:
		var out := turn * Vector3(sin(TAU * i / 5.0), cos(TAU * i / 5.0), 0)
		_hair(s, at - out * r * 0.1, at + out * r, r * 0.34, tone)
	s.ball(at, Vector3(0.36, 0.36, 0.22) * r, tone.lightened(0.12), turn, 5)


## Loose fibres, most of them where the stalk was.
static func _tufts(s: Soft) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 26:
		var a := TAU * i / 26.0 + rng.randf_range(-0.1, 0.1)
		var t := PI - rng.randf_range(0.20, 0.46)
		var root := CocoHull.skin(_way(t, a), -0.03)
		var tip := CocoHull.skin(_way(t + 0.05, a + rng.randf_range(-0.12, 0.12)), rng.randf_range(0.22, 0.42)) + Vector3.BACK * rng.randf_range(0.10, 0.35)
		for j in 3:
			var aside := Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.1, 0.1), rng.randf_range(0.0, 0.2))
			_hair(s, root, tip + aside, 0.034, HUSK.lerp(PALE, rng.randf_range(0.1, 0.7)))
	for i in 12:
		var side := -1.0 if i % 2 else 1.0
		var a := PI / 2 + side * rng.randf_range(0.50, 1.7)
		var t := PI * rng.randf_range(0.30, 0.78)
		var at := _way(t, a)
		if at.y < 0.36 or at.x > 0.0 and absf(at.z) < 0.34:
			continue                         # not across the windows or the name
		var root := CocoHull.skin(at, -0.03)
		for j in 3:
			var tip := CocoHull.skin(_way(t + 0.07 + 0.02 * j, a + 0.05 * (j - 1)), 0.13 + 0.05 * (j % 2))
			_hair(s, root, tip, 0.026, HUSK.lerp(PALE, 0.25 + 0.2 * j))


## Shells and starfish on a line along the wall round the pool.
static func _garland(s: Soft) -> void:
	var hooks: Array = []
	for i in 6:
		var z: float = [0.86, 2.52, 3.62, 3.62, 2.52, 0.86][i]
		var side := -1.0 if i < 3 else 1.0
		var high: float = [0.98, 0.92, 0.90, 0.90, 0.92, 0.98][i]
		var x := CocoHull.IN.x * sqrt(maxf(0.0, 1.0 - pow(high / CocoHull.IN.y, 2.0) - pow(z / CocoHull.IN.z, 2.0)))
		hooks.append(Vector3(side * (x - 0.03), high, z))
		s.ball(hooks[-1], Vector3.ONE * 0.040, BRASS, Basis.IDENTITY, 6)
	var n := 0
	for i in 5:
		var rope: Array = []
		for j in 9:
			var t := j / 8.0
			var at: Vector3 = (hooks[i] as Vector3).lerp(hooks[i + 1], t)
			at.y -= 0.20 * sin(PI * t)
			# Out to the wall again, which is round.
			var k := sqrt(maxf(0.01, 1.0 - pow(at.y / CocoHull.IN.y, 2.0))) / Vector2(at.x / CocoHull.IN.x, at.z / CocoHull.IN.z).length()
			rope.append(Vector3(at.x * k, at.y, at.z * k) * 0.985)
		_tube(s, rope, 0.014, ROPE, 5)
		for j: int in [2, 4, 6]:
			var at: Vector3 = rope[j]
			var turn := Basis.looking_at(Vector3(at.x / 7.7, 0.0, at.z / 18.3).normalized())
			s.limb(at, at - Vector3.UP * 0.09, 0.007, 0.007, ROPE, false, 5)
			var hang := at - Vector3.UP * 0.16
			if n % 3 == 1:
				_star(s, hang, 0.115, Color("f0917a"), turn)
			else:
				s.ball(hang, Vector3(0.075, 0.078, 0.028), [Color("f7e3cb"), Color("f0917a"), Color("a9d6cf")][n % 3], turn, 7)
				for r in 3:
					s.limb(hang + turn * Vector3(0, 0.055, 0.022), hang + turn * Vector3(0.038 * (r - 1), -0.058, 0.024), 0.007, 0.007, FLESH.darkened(0.12), false, 4)
			n += 1


## The wheel, a low round desk with two dials, a half shell to sit in, and a stool each side.
static func _front_seat(s: Soft) -> void:
	var desk := Vector3(0, FLOOR, -3.32)
	s.ball(desk + Vector3(0, 0.20, 0.02), Vector3(0.70, 0.30, 0.26), DARK.lightened(0.10), Basis.IDENTITY, 11)
	s.ball(desk + Vector3(0, 0.42, 0.02), Vector3(0.74, 0.07, 0.29), WOOD.darkened(0.12), Basis.IDENTITY, 9)
	for x: float in [-0.44, 0.44]:
		var turn := Basis(Vector3.RIGHT, -0.75)
		var at := desk + Vector3(x, 0.49, 0.08)
		s.ball(at, Vector3(0.115, 0.115, 0.05), BRASS, turn, 9)
		s.ball(at + turn * Vector3(0, 0, 0.028), Vector3(0.092, 0.092, 0.03), WalnutModel.LINEN, turn, 9)
		s.limb(at + turn * Vector3(0, 0, 0.058), at + turn * Vector3(0.035, 0.055 * signf(x), 0.058), 0.010, 0.006, Color("c65a48"), true, 5)
	var hub := Vector3(0, FLOOR + 0.66, -3.10)
	var tilt := Basis(Vector3.RIGHT, -0.62)
	s.limb(desk + Vector3(0, 0.40, 0.05), hub, 0.045, 0.040, COPPER, true, 9)
	s.ring(hub, Vector2(0.21, 0.21), 0.026, DARK.lightened(0.15), tilt * Basis(Vector3.RIGHT, PI / 2))
	for i in 6:
		var out := Vector3(cos(TAU * i / 6.0), sin(TAU * i / 6.0), 0)
		s.limb(hub, hub + tilt * out * 0.27, 0.016, 0.020, DARK.lightened(0.22), true, 7)
	s.ball(hub, Vector3(0.05, 0.05, 0.045), BRASS, tilt, 7)
	# A shell on the desk to listen to.
	for i in 5:
		s.ball(desk + Vector3(-0.10 + 0.045 * i, 0.505 + 0.012 * i, -0.09), Vector3.ONE * (0.062 - 0.010 * i), Color("f3dcc0").lerp(BLUSH, 0.25 * (i % 2)), Basis.IDENTITY, 6)
	# Half a small coconut on a copper foot each. No backs: there are tails to think of.
	for n in 3:
		var stool := Vector3(SEATS[n].x, FLOOR, SEATS[n].z)
		var high: float = SEATS[n].y + ON - FLOOR
		s.ball(stool + Vector3(0, 0.03, 0), Vector3(0.21, 0.045, 0.21), COPPER, Basis.IDENTITY, 8)
		s.limb(stool + Vector3(0, 0.04, 0), stool + Vector3(0, 0.22, 0), 0.075, 0.065, COPPER, false, 10)
		_bowl(s, stool + Vector3(0, high - 0.07, 0), Vector3(0.265, high - 0.18, 0.255))


## Half a coconut shell, open at the top.
static func _bowl(s: Soft, at: Vector3, r: Vector3) -> void:
	var rows: Array = []
	for i in 9:
		var t := lerpf(-PI / 2 + 0.05, 0.12, i / 8.0)
		var line: Array[Vector3] = []
		for j in 20:
			var a := TAU * j / 20.0
			line.append(at + Vector3(cos(a) * cos(t) * r.x, sin(t) * r.y, sin(a) * cos(t) * r.z))
		rows.append(line)
	s.sheet(rows, func(i: int, j: int) -> Color: return HUSK.darkened(0.16 + 0.05 * ((i + j) % 2)), at + Vector3.UP * 0.1, true, true)
	var rim: Array = rows[-1].duplicate()
	rim.append(rim[0])
	_tube(s, rim, 0.026, FLESH.darkened(0.05), 6)


static func _cushions(s: Soft) -> void:
	for n in 3:
		var top: Vector3 = SEATS[n] + Vector3.UP * (ON - 0.075)
		var tone := _tone if n == 0 else _tone.lerp(Color("f2c14e"), 0.45)
		s.ball(top, Vector3(0.255, 0.085, 0.245), tone, Basis.IDENTITY, 10)
		s.ball(top + Vector3.UP * 0.078, Vector3(0.028, 0.013, 0.028), FLESH, Basis.IDENTITY, 5)


## A fat round rim you'd want to sit on, and a tube of green tiles down to the sea.
static func _pool_rim(s: Soft) -> void:
	var mid := Vector3(CocoHull.POOL.x, FLOOR, CocoHull.POOL.y)
	var circle := func(r: float, y: float) -> Array:
		var line: Array = []
		for j in 41:
			line.append(mid + Vector3(cos(TAU * (j % 40) / 40.0) * r, y, sin(TAU * (j % 40) / 40.0) * r))
		return line
	_tube(s, circle.call(0.955, 0.185), 0.165, WOOD.lightened(0.16), 12)
	_tube(s, circle.call(1.075, 0.06), 0.065, WOOD.darkened(0.10), 8)
	_tube(s, circle.call(1.105, 0.155), 0.022, COPPER, 6)
	# Rope wound round it here and there, to hold on to.
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		for n in 2:
			var at := mid + Vector3(cos(a + 0.055 * (n - 1)) * 0.955, 0.185, sin(a + 0.055 * (n - 1)) * 0.955)
			s.ring(at, Vector2(0.170, 0.170), 0.024, ROPE.darkened(0.05 * (n % 2)), Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, PI / 2))
	var tube: Array = []
	for i in 6:
		var line: Array[Vector3] = []
		for j in 36:
			var x := cos(TAU * j / 36.0) * 0.79
			var z := mid.z + sin(TAU * j / 36.0) * 0.79
			var low := -CocoHull.R.y * sqrt(1.0 - pow(x / CocoHull.R.x, 2.0) - pow(z / CocoHull.R.z, 2.0)) - 0.02
			line.append(Vector3(x, lerpf(FLOOR + 0.12, low, i / 5.0), z))
		tube.append(line)
	var from := s.verts.size()
	s.sheet(tube, func(i: int, j: int) -> Color: return TILE.lightened(0.10 * float((i + j / 2) % 2)), mid, true, false)
	_turn_in(s, from)
	var lip: Array = tube[-1].duplicate()
	lip.append(lip[0])
	_tube(s, lip, 0.095, COPPER, 8)


static func _ladder(s: Soft) -> void:
	var x := CocoHull.LADDER.x
	var z := CocoHull.LADDER.y
	for side: float in [-0.19, 0.19]:
		var tall := CocoHull.IN.y * sqrt(1.0 - pow((x + side) / CocoHull.IN.x, 2.0) - pow(z / CocoHull.IN.z, 2.0))
		s.limb(Vector3(x + side, FLOOR + 0.02, z), Vector3(x + side, tall + 0.03, z), 0.040, 0.036, WOOD.darkened(0.18), true, 8)
		s.ball(Vector3(x + side, FLOOR + 0.02, z), Vector3(0.07, 0.035, 0.07), COPPER, Basis.IDENTITY, 6)
	for i in 9:
		var y := FLOOR + 0.30 + 0.30 * i
		s.limb(Vector3(x - 0.19, y, z), Vector3(x + 0.19, y, z), 0.030, 0.030, WOOD.lightened(0.10), false, 7)
	# From below the hatch is a round wooden lid in a copper ring.
	var roof := CocoHull.IN.y * sqrt(1.0 - pow(x / CocoHull.IN.x, 2.0) - pow(z / CocoHull.IN.z, 2.0))
	var lean := Basis(Quaternion(Vector3.UP, Vector3(x / pow(CocoHull.IN.x, 2.0), roof / pow(CocoHull.IN.y, 2.0), z / pow(CocoHull.IN.z, 2.0)).normalized()))
	s.ball(Vector3(x, roof, z), Vector3(0.45, 0.05, 0.45), WOOD.darkened(0.10), lean, 9)
	s.ring(Vector3(x, roof - 0.01, z), Vector2(0.41, 0.41), 0.045, COPPER, lean)


## A rope ladder over the side, for climbing back up.
static func _rope_ladder(s: Soft) -> void:
	var rails: Array = [[], []]
	for i in 11:
		var t := lerpf(0.98, -0.16, i / 10.0)
		for n in 2:
			rails[n].append(CocoHull.skin(Vector3(-cos(t), sin(t), 0.0) * sqrt(1.0 - pow((0.72 + 0.46 * n) / CocoHull.R.z, 2.0)) + Vector3(0, 0, (0.72 + 0.46 * n) / CocoHull.R.z), 0.07))
	for rail: Array in rails:
		_tube(s, rail, 0.024, ROPE, 6)
	for i in 11:
		s.limb(rails[0][i], rails[1][i], 0.034, 0.034, WOOD, false, 7)


## Half a shell with a warm light in it, on a rope from the ceiling.
static func _hanging_lamp(s: Soft) -> void:
	var at := Vector3(0, 1.30, -0.35)
	s.limb(at + Vector3.UP * 0.22, Vector3(0, 2.04, -0.35), 0.018, 0.018, ROPE, false, 6)
	s.ball(Vector3(0, 2.03, -0.35), Vector3(0.10, 0.04, 0.10), COPPER, Basis.IDENTITY, 7)
	var rows: Array = []
	for i in 7:
		var t := lerpf(PI / 2 - 0.06, 0.05, i / 6.0)
		var line: Array[Vector3] = []
		for j in 20:
			line.append(at + Vector3(cos(TAU * j / 20.0) * cos(t) * 0.30, sin(t) * 0.24, sin(TAU * j / 20.0) * cos(t) * 0.30))
		rows.append(line)
	s.sheet(rows, func(i: int, j: int) -> Color: return HUSK.darkened(0.05 * ((i + j) % 2)), at, true, true)
	var rim: Array = rows[-1].duplicate()
	rim.append(rim[0])
	_tube(s, rim, 0.022, BRASS, 6)
	s.ball(at + Vector3.UP * 0.02, Vector3(0.12, 0.13, 0.12), MeshKit.glow(Color("ffdca4"), 0.55), Basis.IDENTITY, 8)


## Its lantern hangs over the brow from a bent stalk.
static func _lantern(s: Soft) -> void:
	var root := CocoHull.skin(_front(0.0, 2.02), -0.04)
	var points: Array = [root, root + Vector3(0, 0.30, -0.18), root + Vector3(0, 0.50, -0.55), root + Vector3(0, 0.48, -0.98), Vector3(0, LAMP.y + 0.34, LAMP.z)]
	s.chain(points, [0.085, 0.066, 0.054, 0.046, 0.036], func(i: int) -> Color: return Color("7f9a4c").lerp(DARK, 0.25 * i))
	s.ring(root + Vector3(0, 0.04, 0), Vector2(0.10, 0.10), 0.035, PALE)
	s.limb(points[-1], LAMP + Vector3.UP * 0.17, 0.014, 0.014, ROPE, false, 5)
	for side: float in [-1.0, 1.0]:
		s.ball(LAMP + Vector3.UP * 0.165 * side, Vector3(0.135, 0.045, 0.135), BRASS, Basis.IDENTITY, 8)
	for i in 5:
		var a := TAU * i / 5.0
		_tube(s, [LAMP + Vector3(cos(a) * 0.12, 0.15, sin(a) * 0.12), LAMP + Vector3(cos(a) * 0.165, 0.0, sin(a) * 0.165), LAMP + Vector3(cos(a) * 0.12, -0.15, sin(a) * 0.12)], 0.014, BRASS, 5)
	s.ball(LAMP, Vector3(0.142, 0.16, 0.142), Color("f3d9a0"), Basis.IDENTITY, 8)


# ------------------------------------------------------------------ on top

static func _rim_at(a: float, grow := 0.0) -> Vector3:
	return Vector3(cos(a) * (CocoHull.SAND.x + grow), 0, sin(a) * (CocoHull.SAND.y + grow))


static func _top(s: Soft) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var rows: Array = []
	for i in 8:
		var part := maxf(0.001, i / 7.0)
		var line: Array[Vector3] = []
		for j in 36:
			var at := _rim_at(TAU * j / 36.0) * part
			line.append(Vector3(at.x, DECK + 0.018 * sin(at.x * 5.0 + at.z * 3.1) * (1.0 - part) - (0.02 if i == 7 else 0.0), at.z))
		rows.append(line)
	s.sheet(rows, func(i: int, j: int) -> Color: return SAND.darkened(0.012 * ((i * 5 + j * 3) % 4)), Vector3(0, -9, 0), true, false)
	# A thick twist of coconut rope keeps the sand in.
	for strand in 3:
		var line: Array = []
		for i in 133:
			var a := TAU * (i % 132) / 132.0
			var turn := a * 15.0 + TAU * strand / 3.0
			line.append(_rim_at(a, 0.03 + 0.075 * cos(turn)) + Vector3(0, DECK - 0.045 + 0.075 * sin(turn), 0))
		_tube(s, line, 0.092, PALE.lightened(0.07 * strand), 6)
	var last := Vector3.INF
	var posts := 11
	for i in posts + 1:
		var a := TAU * i / posts + 0.25
		var foot := _rim_at(a, 0.0) + Vector3(0, DECK, 0)
		var head := foot + Vector3(cos(a) * 0.05, CocoWalk.RAIL, sin(a) * 0.05)
		if i < posts:
			s.limb(foot - Vector3.UP * 0.05, head, 0.050, 0.042, WOOD.darkened(0.10), true, 8)
			s.ball(head, Vector3(0.072, 0.058, 0.072), WOOD.lightened(0.10), Basis.IDENTITY, 7)
		if last.is_finite():
			var rope: Array = []
			for j in 7:
				var t := j / 6.0
				rope.append(last.lerp(head, t) - Vector3.UP * (0.06 + 0.10 * sin(PI * t)))
			_tube(s, rope, 0.026, ROPE, 6)
		last = head
	# The ring of the hatch.
	var hatch := Vector3(CocoHull.LADDER.x, DECK + 0.02, CocoHull.LADDER.y)
	var ring: Array = []
	for j in 25:
		ring.append(hatch + Vector3(cos(TAU * j / 24.0), 0, sin(TAU * j / 24.0)) * 0.42)
	_tube(s, ring, 0.058, COPPER, 7)
	s.ball(hatch - Vector3.UP * 0.02, Vector3(0.41, 0.03, 0.41), DARK.darkened(0.3), Basis.IDENTITY, 9)
	# The palm's bent trunk, in rings.
	var foot := Vector3(CocoHull.PALM.x, DECK - 0.03, CocoHull.PALM.y)
	var bend: Array = []
	for i in 8:
		var t := i / 7.0
		bend.append(foot.lerp(PALM_TOP, t) + Vector3(-0.16 * sin(PI * t), 0, -0.10 * sin(PI * t)))
	for i in 7:
		s.limb(bend[i], bend[i + 1], lerpf(0.145, 0.092, i / 7.0), lerpf(0.118, 0.078, i / 7.0), Color("b98d5c").darkened(0.07 * (i % 2)), false, 11)
	s.ball(foot + Vector3.UP * 0.02, Vector3(0.22, 0.08, 0.22), SAND.darkened(0.08), Basis.IDENTITY, 9)
	for i in 3:
		var a := TAU * i / 3.0 + 0.6
		_baby(s, PALM_TOP + Vector3(cos(a) * 0.125, -0.12, sin(a) * 0.125), a)
	# Small things in the sand: grass, a shell, a starfish, round stones.
	for i in 9:
		var a := TAU * i / 9.0
		var root := foot + Vector3(cos(a) * 0.17, 0.03, sin(a) * 0.17)
		s.drop(root, root + Vector3(cos(a) * 0.09, rng.randf_range(0.14, 0.24), sin(a) * 0.09), 0.026, 0.012, LEAF.lightened(rng.randf_range(0.0, 0.2)), false, Vector3(cos(a), 0, sin(a)))
	_star(s, Vector3(-1.02, DECK + 0.045, 0.55), 0.14, Color("f0917a"), Basis(Vector3.RIGHT, PI / 2))
	for i in 5:
		s.ball(Vector3(0.62 + 0.024 * i, DECK + 0.05 + 0.006 * i, -0.86), Vector3.ONE * (0.062 - 0.010 * i), Color("f7e3cb").lerp(BLUSH, 0.3 * (i % 2)), Basis.IDENTITY, 6)
	for at: Vector3 in [Vector3(-1.18, 0.03, -0.35), Vector3(-1.05, 0.02, -0.18), Vector3(0.35, 0.02, 1.86), Vector3(0.95, 0.025, -0.30)]:
		s.ball(at + Vector3(0, DECK, 0), Vector3(0.075, 0.045, 0.062), Color("c9b9a2").darkened(0.05 * (int(absf(at.x) * 10.0) % 3)), Basis(Vector3.UP, at.z), 7)


## A coconut that's still small. It has the same face.
static func _baby(s: Soft, at: Vector3, a: float) -> void:
	s.ball(at, Vector3(0.10, 0.105, 0.10), HUSK.lerp(Color("88a04e"), 0.22), Basis.IDENTITY, 8)
	var turn := Basis(Vector3.UP, -a - PI / 2)
	for p: Vector3 in [Vector3(-0.030, 0.022, -0.092), Vector3(0.030, 0.022, -0.092)]:
		s.ball(at + turn * p, Vector3(0.012, 0.014, 0.008), DARK.darkened(0.4), turn, 5)
	s.ball(at + turn * Vector3(0, -0.018, -0.096), Vector3(0.016, 0.018, 0.008), DARK.darkened(0.4), turn, 5)


## The round lid of the hatch, hinged at its back edge.
static func _hatch(s: Soft) -> void:
	s.ball(Vector3(0, 0.0, -0.42), Vector3(0.40, 0.065, 0.40), WOOD, Basis.IDENTITY, 10)
	for i in 3:
		s.limb(Vector3(-0.30 + 0.0, 0.055, -0.62 + 0.20 * i), Vector3(0.30, 0.055, -0.62 + 0.20 * i), 0.014, 0.014, WOOD.darkened(0.25), true, 5)
	_tube(s, [Vector3(-0.10, 0.06, -0.62), Vector3(-0.07, 0.13, -0.64), Vector3(0.07, 0.13, -0.64), Vector3(0.10, 0.06, -0.62)], 0.022, ROPE, 6)
	for x: float in [-0.12, 0.12]:
		s.ball(Vector3(x, 0.02, -0.01), Vector3(0.05, 0.035, 0.05), COPPER, Basis.IDENTITY, 6)


# ------------------------------------------------------------------ leaves and feet

## One palm leaf lying along +Z with its face up, notched like a feather.
static func _leaf(s: Soft, long: float, wide: float, droop: float) -> void:
	var rows: Array = []
	var steps := 17
	for i in steps + 1:
		var t := float(i) / steps
		var w := wide * pow(sin(PI * pow(clampf(0.05 + 0.95 * t, 0.0, 1.0), 0.72)), 0.62)
		w *= 1.0 if i % 2 else lerpf(0.86, 0.58, t)
		if i == steps:
			w = 0.01
		var line: Array[Vector3] = []
		for j in 5:
			var across := (j - 2) / 2.0
			# The side parts lean towards the tip and hang down a little.
			line.append(Vector3(across * w, 0.05 * sin(PI * t) - droop * t * t - 0.42 * w * across * across, long * (0.02 + 0.98 * t) + 0.10 * absf(across) * (1.0 - t)))
		rows.append(line)
	s.sheet(rows, func(i: int, j: int) -> Color: return _tone.lightened(0.13 if j in [1, 2] else 0.02).lerp(Color("cfd66a"), 0.34 * smoothstep(9.0, 17.0, float(i))), Vector3(0, -9, long * 0.5), false, true)
	var rib: Array = []
	for i in 6:
		var t := i / 5.0
		rib.append(Vector3(0, 0.05 * sin(PI * t) - droop * t * t + 0.012, long * (0.02 + 0.96 * t)))
	_tube(s, rib, 0.034, Color("d6d383"), 6)


static func _tail(s: Soft) -> void:
	_leaf(s, 1.85, 0.47, -0.20)
	s.ball(Vector3.ZERO, Vector3(0.11, 0.11, 0.14), COPPER, Basis.IDENTITY, 8)


static func _frond(s: Soft) -> void:
	_leaf(s, 1.32, 0.27, 0.52)


## Stubby and round, with toes. Its sole is at zero, the leg goes up into the husk.
static func _foot(s: Soft) -> void:
	s.limb(Vector3(0, 0.30, 0), Vector3(0, 1.10, 0), 0.27, 0.285, HUSK.darkened(0.12), true, 14)
	s.ring(Vector3(0, 0.48, 0), Vector2(0.285, 0.285), 0.055, COPPER)
	s.ball(Vector3(0, 0.21, -0.04), Vector3(0.40, 0.21, 0.46), PALE, Basis.IDENTITY, 10)
	for i in 3:
		s.ball(Vector3(0.23 * (i - 1), 0.12, -0.41 + 0.05 * absf(i - 1)), Vector3(0.125, 0.12, 0.13), PALE.lightened(0.12), Basis.IDENTITY, 7)


static func _scuffs(s: Soft) -> void:
	for side: float in [0.0, PI]:
		for i in 7:
			var a := side + (i - 3.0) * 0.16
			var t := 0.34 + 0.13 * (i % 3)
			s.limb(CocoHull.bowl(a, t, 0.03), CocoHull.bowl(a + 0.09, t + 0.03, 0.03), 0.026, 0.012, FLESH.darkened(0.12), true, 5)
