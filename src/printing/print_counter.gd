class_name PrintCounter
## The counter: fat boards in cream and sea green, an open shelf for finished prints on one side, a bell, a sign that
## hangs over it all, and what changes: the prints, the slips and the box of a big order.
## People stand at -Z, whoever works here at +Z.

const TOP := 0.86
const STRAIGHT := 0.86              # half the straight part of it
const ROOF := TOP + 0.80
const HIGH := 2.10                  # the pole the sign and the slips hang from
const OAK := Color("c98f5e")
const HONEY := Color("e2b27a")
const CREAM := Color("fbeccd")
const TEAL := Color("5fa8a3")
const CORAL := Color("e8705c")
const BARK := Color("7a5040")
const GOLD := Color("f2c24c")
const INK := Color("5b4636")
const CARD := Color("d9ab78")

const SIZE := 0.225                 # a print on the shelf
const BOX := Vector3(-0.72, TOP, 0.02)
const BELL := Vector3(-0.22, TOP, 0.02)
const TIERS := [TOP + 0.012, TOP + 0.412]

static var _mesh := {}


static func spot(i: int) -> Vector3:
	return Vector3(0.175 + 0.225 * (i % 4), TIERS[i / 4], 0.0)


static func cached(key: String, build_it: Callable) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		k.soften()
		_mesh[key] = k.commit()
	return _mesh[key]


static func build(k: MeshKit, kind: String) -> bool:
	if kind != PrintData.COUNTER:
		return false
	_body(k)
	_bell(k)
	_sign(k)
	return true


static func _body(k: MeshKit) -> void:
	_round(k, [[0.0, 0.245], [0.02, 0.275], [0.08, 0.275], [0.10, 0.25]], BARK)
	_round(k, [[0.09, 0.265], [0.80, 0.265]], OAK.darkened(0.15))
	# Fat boards all the way round, bent out a little in the middle like a barrel's.
	var all := 2.0 * STRAIGHT * 2.0 + TAU * 0.27
	var n := 26
	for i in n:
		var at := _along(all * (i + 0.5) / n, 0.27)
		var turn := Basis(Vector3.UP, atan2(at[1].x, at[1].z))
		Homely._soft(k, at[0] + Vector3(0, 0.45, 0) + at[1] * 0.012, Vector3(all / n * 0.985, 0.70, 0.085), 0.040, TEAL if i % 2 else CREAM, turn)
	# A thick top that hangs over.
	_round(k, [[TOP - 0.10, 0.30], [TOP - 0.095, 0.345], [TOP - 0.065, 0.375], [TOP - 0.030, 0.375], [TOP - 0.006, 0.350], [TOP, 0.315]], HONEY)
	# The shelf stands between two short posts and the pole at the end.
	for z: float in [-0.115, 0.115]:
		k.rod(Vector3(0.045, TOP - 0.02, z), Vector3(0.045, ROOF, z), 0.034, 0.034, 14, OAK)
	Homely._soft(k, Vector3(0.545, TIERS[1] - 0.032, 0), Vector3(1.10, 0.058, 0.36), 0.027, HONEY)
	Homely._soft(k, Vector3(0.545, ROOF, 0), Vector3(1.18, 0.085, 0.44), 0.040, TEAL)
	for x: float in [-1.06, 1.06]:
		k.rod(Vector3(x, TOP - 0.02, 0), Vector3(x, HIGH, 0), 0.052, 0.044, 16, OAK)
		k.blob(Vector3(x, HIGH + 0.03, 0), Vector3.ONE * 0.078, GOLD, 9, 18)
	k.rod(Vector3(-1.06, HIGH - 0.04, 0), Vector3(1.06, HIGH - 0.04, 0), 0.036, 0.036, 14, OAK.lightened(0.08))


## A shape with straight sides and round ends, seen from above. rows: [height, half its width], from the foot up.
static func _round(k: MeshKit, rows: Array, col: Color) -> void:
	var steps := 48
	var all := func(r: float) -> float: return 4.0 * STRAIGHT + TAU * r
	var loops: Array = []
	for row: Array in rows:
		var loop := PackedVector3Array()
		for s in steps:
			loop.append((_along(all.call(row[1]) * s / steps, row[1])[0] as Vector3) + Vector3.UP * float(row[0]))
		loops.append(loop)
	for i in rows.size() - 1:
		for s in steps:
			var n := (s + 1) % steps
			k.quad_out(loops[i][s], loops[i][n], loops[i + 1][n], loops[i + 1][s], col.darkened(0.10 * (1.0 - float(i) / rows.size())), Vector3(clampf(loops[i][s].x, -STRAIGHT, STRAIGHT), loops[i][s].y - 0.01 + 0.02 * float(i == 0), 0))
	for s in range(1, steps - 1):
		k.tri_out(loops[-1][0], loops[-1][s], loops[-1][s + 1], col, Vector3(0, float(rows[-1][0]) - 1.0, 0))


## [where, which way is out] after so many metres round that shape.
static func _along(far: float, r: float) -> Array:
	var side := 2.0 * STRAIGHT
	var bend := PI * r
	if far < side:
		return [Vector3(-STRAIGHT + far, 0, r), Vector3.BACK]
	far -= side
	if far < bend:
		var out := Vector3(sin(far / r), 0, cos(far / r))
		return [Vector3(STRAIGHT, 0, 0) + out * r, out]
	far -= bend
	if far < side:
		return [Vector3(STRAIGHT - far, 0, -r), Vector3.FORWARD]
	far -= side
	var out := Vector3(-sin(far / r), 0, -cos(far / r))
	return [Vector3(-STRAIGHT, 0, 0) + out * r, out]


static func _bell(k: MeshKit) -> void:
	k.rod(BELL, BELL + Vector3.UP * 0.018, 0.075, 0.070, 20, BARK)
	k.blob(BELL + Vector3.UP * 0.030, Vector3(0.062, 0.050, 0.062), GOLD, 8, 18)
	k.blob(BELL + Vector3.UP * 0.088, Vector3.ONE * 0.014, CORAL, 6, 10)


## It hangs on the side people come from. A tugboat, and the word is a label of its own.
static func _sign(k: MeshKit) -> void:
	for x: float in [-0.34, 0.34]:
		k.rod(Vector3(x, HIGH - 0.03, -0.035), Vector3(x, HIGH - 0.12, -0.075), 0.010, 0.010, 7, BARK)
	Homely._soft(k, Vector3(0, HIGH - 0.29, -0.075), Vector3(1.04, 0.33, 0.045), 0.022, CORAL)
	Homely._soft(k, Vector3(0, HIGH - 0.29, -0.090), Vector3(0.96, 0.25, 0.040), 0.018, CREAM)
	var at := Vector3(0.33, HIGH - 0.295, -0.112)
	k.blob(at + Vector3(0, -0.045, 0), Vector3(0.095, 0.040, 0.012), TEAL, 7, 16)
	k.blob(at + Vector3(0.005, 0.005, -0.004), Vector3(0.042, 0.042, 0.012), CORAL, 7, 14)
	k.rod(at + Vector3(0.018, 0.030, -0.006), at + Vector3(0.018, 0.080, -0.006), 0.012, 0.016, 8, TEAL)


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	PrintShopData.tidy(p.data)
	base._mesh(root, Pieces.plain(PrintData.COUNTER))
	var word := label(root, "Prints", 64, 0.0030, INK)
	word.position = Vector3(-0.09, HIGH - 0.29, -0.1125)
	word.rotation.y = PI
	base._block(body, Vector3(0, TOP * 0.5, 0), Vector3(2.42, TOP, 0.66))
	base._block(body, Vector3(0.545, TOP + 0.42, 0), Vector3(1.14, 0.86, 0.40))
	for part: String in ["prints", "slips", "box"]:
		var node := Node3D.new()
		root.add_child(node)
		p.parts[part] = node


static func label(parent: Node3D, words: String, size: int, pixel: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = words
	l.font = UiKit.FONT
	l.font_size = size
	l.pixel_size = pixel
	l.modulate = col
	l.outline_size = 0
	l.double_sided = false
	l.visibility_range_end = 26.0
	parent.add_child(l)
	return l


## A print standing on `at`, about `size` across, its face to whoever works here or the other way.
static func stand(parent: Node3D, item: String, size: float, at: Vector3, turn := 0.0) -> MeshInstance3D:
	PrintLooks.learn(item)
	var m := MeshInstance3D.new()
	m.mesh = PrintLooks.mesh(item)
	m.material_override = Scenery.material()
	Settings.draw_until(m, 60.0)
	parent.add_child(m)
	var box := m.mesh.get_aabb()
	var k := size / maxf(box.get_longest_axis_size(), 0.01)
	var b := Basis(Vector3.UP, turn).scaled(Vector3.ONE * k)
	var mid := box.get_center()
	m.transform = Transform3D(b, at - b * Vector3(mid.x, box.position.y, mid.z))
	return m


# ------------------------------------------------------------------ what changes

static func dress(p: Base.Piece) -> void:
	if not p.parts.has("prints") or Net.dedicated:
		return
	var list := PrintShopData.shelf(p)
	_again(p, "prints", list, func(root: Node3D) -> void:
		for i in list.size():
			if not list[i].is_empty():
				var side := ([0.18, -0.12, 0.10, -0.2][i % 4] as float) + (0.9 if PrintData.read(list[i].item).model == "snail" else 0.0)
				stand(root, list[i].item, SIZE, spot(i), side)
				stars(root, spot(i) + (Vector3(0, -0.040, 0.182) if i >= 4 else Vector3(0, 0.004, 0.185)), int(PrintData.read(list[i].item).stars)))
	var slips := PrintShopData.slips(p)
	_again(p, "slips", [slips.map(func(s: Dictionary) -> int: return s.id), slips.size()], func(root: Node3D) -> void:
		for i in slips.size():
			var one := Node3D.new()
			one.position = Vector3(-0.86 + 0.33 * i, HIGH - 0.092, 0.060)
			one.rotation.z = [0.03, -0.04, 0.02, -0.02, 0.04][i % 5]
			root.add_child(one)
			_slip(one, slips[i]))
	var b := PrintShopData.big(p)
	_again(p, "box", b, func(root: Node3D) -> void:
		if not b.is_empty():
			_box(root, b))


static func _again(p: Base.Piece, part: String, state: Variant, fill: Callable) -> void:
	var key := hash(state)
	if p.parts.get(part + "_was") == key:
		return
	p.parts[part + "_was"] = key
	var root: Node3D = p.parts[part]
	for old: Node in root.get_children():
		root.remove_child(old)
		old.queue_free()
	fill.call(root)


static func stars(root: Node3D, at: Vector3, n: int) -> void:
	for i in n:
		var m := MeshInstance3D.new()
		m.mesh = cached("star", func(k: MeshKit) -> void: k.blob(Vector3.ZERO, Vector3(0.016, 0.016, 0.007), MeshKit.glow(GOLD, 0.35), 6, 10))
		m.material_override = Scenery.material()
		m.position = at + Vector3((i - (n - 1) * 0.5) * 0.042, 0.0, 0.0)
		Settings.draw_until(m, 24.0)
		root.add_child(m)


## Paper on a clip: a picture in the colour they want, and who it's for.
static func _slip(root: Node3D, s: Dictionary) -> void:
	_part(root, cached("slip", func(k: MeshKit) -> void:
		Homely._soft(k, Vector3(0, -0.175, 0), Vector3(0.285, 0.34, 0.010), 0.004, Color("cfe7e2"))
		Homely._soft(k, Vector3(0, 0.0, 0), Vector3(0.05, 0.075, 0.034), 0.014, CORAL)))
	picture(root, PrintData.id(s.model, 1, s.colors), 0.19, Vector3(0, -0.145, 0.012))
	var who := label(root, CafePeople.name_of(s.who), 40, 0.0014, INK)
	who.position = Vector3(0, -0.300, 0.0075)
	while who.font_size > 20 and UiKit.FONT.get_string_size(who.text, HORIZONTAL_ALIGNMENT_LEFT, -1, who.font_size).x * who.pixel_size > 0.25:
		who.font_size -= 4


## Nearly flat, like something drawn on the paper.
static func picture(root: Node3D, item: String, size: float, at: Vector3) -> MeshInstance3D:
	PrintLooks.learn(item)
	var m := _part(root, PrintLooks.mesh(item))
	var turn := Basis(Vector3.UP, 0.65)                  # a little from the side, or a snail is only two eyes
	var box := Transform3D(turn, Vector3.ZERO) * m.mesh.get_aabb()
	var k := size / maxf(maxf(box.size.x, box.size.y), 0.01)
	var flat := Vector3(k, k, k * 0.10)
	m.transform = Transform3D(Basis.from_scale(flat) * turn, at - box.get_center() * flat + Vector3(0, 0, box.size.z * 0.5 * flat.z))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


static func _part(root: Node3D, mesh: Mesh) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Scenery.material()
	Settings.draw_until(m, 40.0)
	root.add_child(m)
	return m


## An open box with what's in it so far, and on its side what goes in.
static func _box(root: Node3D, b: Dictionary) -> void:
	_part(root, box_mesh()).position = BOX
	for i in mini(b.got.size(), 8):
		var col := i % 3
		stand(root, b.got[i].item, 0.15, BOX + Vector3(-0.12 + 0.12 * col, 0.03 + 0.10 * (i / 6), -0.07 + 0.14 * ((i / 3) % 2)), 0.4 * col)
	var side := Node3D.new()
	side.position = BOX + Vector3(0, 0.115, 0.158)
	root.add_child(side)
	picture(side, PrintData.id(b.model, 1, b.colors if not b.colors.is_empty() else [PrintData.PLAIN]), 0.13, Vector3(-0.10, 0, 0))
	label(side, "%d/%d" % [b.got.size(), b.n], 56, 0.0016, INK).position = Vector3(0.075, 0, 0.004)


static func box_mesh() -> ArrayMesh:
	return cached("box", func(k: MeshKit) -> void:
		Homely._soft(k, Vector3(0, 0.014, 0), Vector3(0.44, 0.026, 0.30), 0.010, CARD.darkened(0.12))
		for z: float in [-0.145, 0.145]:
			Homely._soft(k, Vector3(0, 0.115, z), Vector3(0.45, 0.21, 0.020), 0.008, CARD)
		for x: float in [-0.215, 0.215]:
			Homely._soft(k, Vector3(x, 0.115, 0), Vector3(0.020, 0.21, 0.28), 0.008, CARD.darkened(0.05))
			Homely._soft(k, Vector3(x * 1.22, 0.200, 0), Vector3(0.11, 0.014, 0.28), 0.006, CARD.lightened(0.10), Basis(Vector3.BACK, -signf(x) * 0.45)))
