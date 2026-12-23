class_name RoomFurniture
## Wall-mounted pieces face the room along local +Z.

const FRAMES := ["picture_small", "picture_medium", "picture_large"]
const PICTURES := ["Fish", "Flower", "Island"]
const WALL_PROPS := ["picture_small", "picture_medium", "picture_large", "round_mirror", "wall_plant",
	"long_curtains", "coat_rack", "book_ledge", "window_seat", CosyCorner.CLOCK, CosyCorner.WREATH]
const LOCKED := ["picture_large", "round_mirror", "long_curtains", "paper_lamp", "room_screen", "window_seat"]
const SEAT_IN := {"window_seat": 0.08, "cushion_table": 0.62}
const SEAT_EXIT := {"window_seat": 0.92, "cushion_table": 1.10}
const PIECES := {
	"picture_small": {"name": "Small picture", "tab": "Home", "slot": "free", "cost": {"plank": 1, "fibre": 1}, "size": Vector3(0.56, 0.49, 0.13), "wall_prop": true},
	"picture_medium": {"name": "Picture", "tab": "Home", "slot": "free", "cost": {"plank": 2, "fibre": 1}, "size": Vector3(0.91, 0.70, 0.13), "wall_prop": true},
	"picture_large": {"name": "Large picture", "tab": "Home", "slot": "free", "cost": {"plank": 3, "fibre": 2}, "size": Vector3(1.57, 1.03, 0.13), "wall_prop": true},
	"round_mirror": {"name": "Round mirror", "tab": "Home", "slot": "free", "cost": {"copper": 1, "glass": 2}, "size": Vector3(0.91, 0.99, 0.15), "wall_prop": true},
	"wall_plant": {"name": "Hanging plant", "tab": "Home", "slot": "free", "cost": {"fibre": 3, "daisy": 1, "plank": 1}, "size": Vector3(0.69, 1.12, 0.46), "wall_prop": true},
	"long_curtains": {"name": "Long curtains", "tab": "Home", "slot": "free", "cost": {"fibre": 8, "plank": 1, "rope": 1}, "size": Vector3(2.88, 2.30, 0.30), "wall_prop": true},
	"paper_lamp": {"name": "Paper lamp", "tab": "Home", "slot": "free", "cost": {"paper_roll": 1, "rope": 1, "copper": 1}, "size": Vector3(0.72, 0.65, 0.72), "wall_prop": true},
	"room_screen": {"name": "Folding screen", "tab": "Home", "slot": "free", "cost": {"plank": 4, "paper_roll": 2}, "size": Vector3(1.93, 1.70, 0.48), "dry": true},
	"cushion_table": {"name": "Cushion table", "tab": "Home", "slot": "free", "cost": {"plank": 4, "fibre": 5}, "size": Vector3(1.52, 0.56, 1.70), "seat": 0.24, "top": 0.52, "dry": true},
	"window_seat": {"name": "Window seat", "tab": "Home", "slot": "free", "cost": {"plank": 4, "fibre": 4}, "size": Vector3(2.03, 0.44, 0.83), "seat": 0.42, "wall_prop": true},
	"coat_rack": {"name": "Coat rack", "tab": "Home", "slot": "free", "cost": {"plank": 2, "copper": 1}, "size": Vector3(1.15, 0.93, 0.37), "wall_prop": true},
	"book_ledge": {"name": "Metre of books", "tab": "Home", "slot": "free", "cost": {"plank": 2, "fibre": 1}, "size": Vector3(1.00, 0.49, 0.36), "wall_prop": true},
	Keepsakes.KIND: Keepsakes.PIECE,
	CosyCorner.CLOCK: CosyCorner.ON_WALLS[CosyCorner.CLOCK],
	CosyCorner.WREATH: CosyCorner.ON_WALLS[CosyCorner.WREATH],
}
const OAK := Color("ae6950")
const DARK := Color("70443d")
const GOLD := Color("dca85d")
const MILK := Color("f8dfae")
const CORAL := Color("d78874")
const TEAL := Color("528d86")
const LEAF := Color("779b58")
const LILAC := Color("a58bb6")

static var _parts := {}
static var _motion: ShaderMaterial


static func mounted(kind: String) -> bool:
	return kind in WALL_PROPS or kind == "paper_lamp"


static func _wall_good(kind: String, support: String) -> bool:
	if kind == "window_seat" or kind == "long_curtains":
		return support in ["glass_wall", "round_window", "window"] if kind == "long_curtains" else support in ["round_window", "window"]
	return support == "wall" or support == "half_wall" and kind in ["picture_small", "book_ledge"]


static func _wall_offset(kind: String, support: String) -> float:
	var d: float = PIECES[kind].size.z * 0.5
	return d + (0.24 if support == "half_wall" else 0.154 if support == "round_window" else 0.125)


static func aim(base: Base, kind: String, hit: Dictionary, eye: Vector3) -> Array:
	if hit.is_empty():
		return []
	var p: Base.Piece = base.pieces.get(hit.collider.get_meta("piece", 0))
	if p == null:
		return []
	if kind == "paper_lamp":
		var y := _ceiling(base, p)
		if hit.normal.y > -0.24 or not is_finite(y):
			return []
		var at := Pieces.center(p.cell)
		if Pieces.role(p.kind) == "floor":
			at.x = clampf(snappedf(hit.position.x, 0.25), at.x - 1.0, at.x + 1.0)
			at.z = clampf(snappedf(hit.position.z, 0.25), at.z - 1.0, at.z + 1.0)
		at.y = y - PIECES[kind].size.y
		return [at, 0.0]
	if not _wall_good(kind, p.kind):
		return []
	var local := p.node.to_local(hit.position)
	var s := signf(p.node.to_local(eye).z)
	var size: Vector3 = PIECES[kind].size
	var high := (0.89 if p.kind == "half_wall" else 2.43) - size.y
	var x := snappedf(local.x, 0.25)
	var y_at := clampf(snappedf(local.y - size.y * 0.52, 0.10), 0.12, high)
	if kind == "book_ledge":
		x = clampf(snappedf(x, 1.0), -1, 1)
	if kind in ["window_seat", "long_curtains"]:
		x = 0.0
		y_at = 0.0 if kind == "window_seat" else 0.10
	x = clampf(x, -1.5 + size.x * 0.5, 1.5 - size.x * 0.5)
	var at := p.node.to_global(Vector3(x, y_at, s * _wall_offset(kind, p.kind)))
	var out := p.node.basis.z * s
	return [at, atan2(out.x, out.z)]


static func _ceiling(base: Base, p: Base.Piece) -> float:
	if p.kind in ["floor", "glass_floor"]:
		return Pieces.level_y(p.cell.y) - 0.14
	if Pieces.role(p.kind) == "roof":
		return Pieces.level_y(p.cell.y) + Pieces.ROOF_RISE - 0.11
	if base.is_room(p.cell) and p.kind in ["pod", "dug"] and RoomFinishes.supported(p, 1):
		return Pieces.level_y(p.cell.y) + 2.40
	return INF


static func support(base: Base, kind: String, pos: Vector3, yaw: float) -> Base.Piece:
	var size: Vector3 = PIECES[kind].size
	if kind == "paper_lamp":
		var cell := Pieces.cell_of(pos + Vector3.UP * size.y)
		for level in range(-1, 2):
			for slot in 2:
				var p := base.piece_in(Base.key(cell + Vector3i.UP * level, slot))
				if p == null or absf(_ceiling(base, p) - pos.y - size.y) > 0.035:
					continue
				var d := pos - Pieces.center(p.cell)
				if maxf(absf(d.x), absf(d.z)) <= (1.01 if slot == 0 else 0.04):
					return p
		return null
	var out := Basis(Vector3.UP, yaw).z
	var edge := pos - out * (size.z * 0.5 + 0.13)
	var c := Pieces.cell_of(edge + Vector3.UP * 0.05)
	for dir in 4:
		var p := base.piece_in(Base.edge_key(c, dir))
		if p == null or not _wall_good(kind, p.kind):
			continue
		var at := p.node.to_local(pos)
		var face := p.node.basis.z * signf(at.z)
		if out.dot(face) < 0.999 or absf(absf(at.z) - _wall_offset(kind, p.kind)) > 0.045:
			continue
		if absf(at.x) + size.x * 0.5 > 1.51 or at.y < -0.01 or at.y + size.y > (0.93 if p.kind == "half_wall" else 2.46):
			continue
		if kind == "window_seat" and (absf(at.x) > 0.03 or absf(at.y) > 0.025 or not base._floor_here(pos, pos.y)):
			continue
		if kind == "long_curtains" and (absf(at.x) > 0.03 or absf(at.y - 0.10) > 0.035):
			continue
		return p
	return null


static func placement(base: Base, kind: String, pos: Vector3, yaw: float) -> String:
	var under := support(base, kind, pos, yaw)
	if under == null:
		return "Aim underneath a ceiling" if kind == "paper_lamp" else ("Needs a window with a floor below it" if kind == "window_seat" else "Needs room on a wall")
	var size: Vector3 = PIECES[kind].size
	for other: Base.Piece in base.pieces.values():
		var info: Dictionary = Pieces.LIST[other.kind]
		if info.slot != "free" or info.get("flat", false):
			continue
		var box := Base.size_of(other.kind, other.data)
		if pos.y + size.y < other.pos.y + 0.025 or other.pos.y + box.y < pos.y + 0.025:
			continue
		if Base._overlap(pos, yaw, size * 0.5, other.pos, other.yaw, box * 0.5):
			return "The %s is in the way" % info.name.to_lower()
	return ""


static func holds(p: Base.Piece, at: Vector3) -> bool:
	var d := p.node.to_local(at)
	return absf(d.x) < 0.58 and absf(d.z + 0.18) < 0.34


static func build(k: MeshKit, kind: String) -> bool:
	if not PIECES.has(kind):
		return false
	match kind:
		Keepsakes.KIND:
			Keepsakes.build(k)
		"picture_small", "picture_medium", "picture_large":
			_frame(k, PIECES[kind].size)
		"round_mirror":
			var at := Vector3(0, 0.46, 0.035)
			var turn := Basis(Vector3.RIGHT, PI * 0.5)
			Homely._hoop(k, at, 0.409, 0.053, DARK, turn, 24)
			Homely._hoop(k, at + Vector3.BACK * 0.028, 0.409, 0.035, GOLD, turn, 24)
			k.rod(Vector3(0, 0.83, 0), Vector3(0, 0.97, -0.04), 0.034, 0.042, 8, OAK)
		"wall_plant":
			k.rod(Vector3(0, 1.06, -0.21), Vector3(0, 1.06, 0.04), 0.039, 0.039, 7, DARK)
			for x: float in [-0.19, 0.19]:
				k.rod(Vector3(0, 1.06, 0.04), Vector3(x, 0.77, 0.025), 0.018, 0.019, 6, GOLD)
			k.blob(Vector3(0, 0.72, 0.018), Vector3(0.235, 0.183, 0.208), CORAL, 6, 12)
			Homely._hoop(k, Vector3(0, 0.788, 0.018), 0.212, 0.035, MILK)
		"long_curtains":
			k.rod(Vector3(-1.41, 2.21, 0), Vector3(1.41, 2.21, 0), 0.039, 0.039, 9, DARK)
			for s: float in [-1.0, 1.0]:
				k.blob(Vector3(s * 1.37, 2.21, 0), Vector3(0.085, 0.066, 0.065), GOLD, 5, 10)
				for i in 5:
					Homely._hoop(k, Vector3(s * (0.65 + i * 0.15), 2.18, 0), 0.053, 0.011, GOLD, Basis(Vector3.BACK, PI * 0.5), 10)
		"paper_lamp":
			k.rod(Vector3(0, 0.497, 0), Vector3(0, 0.647, 0), 0.028, 0.025, 7, DARK)
			k.rod(Vector3(0, 0.607, 0), Vector3(0, 0.646, 0), 0.126, 0.115, 12, GOLD)
		"room_screen":
			for i in 3:
				var a := Vector3(-0.92 + i * 0.615, 0, 0.115 * (1 - 2 * (i % 2)))
				var b := Vector3(a.x + 0.615, 0, -a.z)
				var turn := Basis(Vector3.UP, atan2(a.z - b.z, b.x - a.x))
				var at := (a + b) * 0.5
				Homely._soft(k, at + Vector3.UP * 0.86, Vector3(0.65, 1.52, 0.083), 0.036, DARK, turn)
				Homely._soft(k, at + Vector3.UP * 0.89, Vector3(0.54, 1.34, 0.103), 0.045, MILK, turn)
				for y: float in [0.26, 0.66, 1.12, 1.50]:
					for s: float in [-1.0, 1.0]:
						k.rod(at + turn * Vector3(-0.266, y, s * 0.055), at + turn * Vector3(0.266, y, s * 0.055), 0.018, 0.018, 6, GOLD)
				for s: float in [-1.0, 1.0]:
					Homely._post(k, at + turn * Vector3(s * 0.30, 0, 0), 1.66, 0.046, OAK)
					var leaf_at := at + turn * Vector3(0.07, 0.91, s * 0.068)
					k.blob(leaf_at, Vector3(0.118, 0.053, 0.012), TEAL, 5, 10)
					k.blob(leaf_at + turn * Vector3(-0.052, -0.078, s * 0.003), Vector3(0.076, 0.043, 0.014), LEAF, 5, 10)
		"cushion_table":
			for x: float in [-0.46, 0.46]:
				for z: float in [-0.45, 0.07]:
					Homely._post(k, Vector3(x, 0, z), 0.49, 0.077, DARK)
			Homely._soft(k, Vector3(0, 0.45, -0.18), Vector3(1.38, 0.145, 0.84), 0.07, OAK)
			Homely._soft(k, Vector3(0, 0.519, -0.18), Vector3(1.26, 0.025, 0.74), 0.011, GOLD)
			_cushion(k, Vector3(0, 0.12, 0.62), Vector3(0.74, 0.24, 0.49), CORAL)
			_cushion(k, Vector3(0, 0.115, -0.63), Vector3(0.68, 0.23, 0.42), TEAL)
		"window_seat":
			Homely._soft(k, Vector3(0, 0.20, 0), Vector3(2.0, 0.26, 0.76), 0.083, OAK)
			for x: float in [-0.83, 0.83]:
				for z: float in [-0.27, 0.27]:
					Homely._post(k, Vector3(x, 0, z), 0.20, 0.068, DARK)
			for x: float in [-0.47, 0.47]:
				_cushion(k, Vector3(x, 0.33, 0.035), Vector3(0.94, 0.19, 0.65), TEAL)
			_cushion(k, Vector3(0.71, 0.373, -0.19), Vector3(0.37, 0.14, 0.27), LILAC)
		"coat_rack":
			Homely._soft(k, Vector3(0, 0.742, -0.13), Vector3(1.14, 0.26, 0.13), 0.058, OAK)
			for x: float in [-0.38, 0, 0.38]:
				k.rod(Vector3(x, 0.72, -0.08), Vector3(x, 0.82, 0.087), 0.028, 0.023, 7, DARK)
				k.blob(Vector3(x, 0.82, 0.09), Vector3.ONE * 0.046, GOLD, 5, 8)
		"book_ledge":
			Homely._soft(k, Vector3(0, 0.086, -0.008), Vector3(1.0, 0.10, 0.34), 0.040, OAK)
			for x: float in [-0.40, 0.40]:
				k.rod(Vector3(x, 0.005, -0.15), Vector3(x, 0.095, 0.11), 0.029, 0.024, 7, DARK)
			for i in 9:
				var h := 0.21 + 0.11 * (sin(i * 2.3) * 0.5 + 0.5)
				var at := Vector3((i - 4) * 0.105, 0.132 + h * 0.5, -0.013)
				var color: Color = [TEAL, CORAL, GOLD, LILAC, LEAF][i % 5]
				var turn := Basis(Vector3.BACK, -0.12 if i == 8 else 0.0)
				Homely._soft(k, at, Vector3(0.092, h, 0.277), 0.024, color, turn)
				for shift: float in [-0.065, 0.065]:
					Homely._soft(k, at + turn * Vector3(0, shift, 0.138), Vector3(0.069, 0.022, 0.014), 0.005, MILK, turn)
	return true


static func _cushion(k: MeshKit, at: Vector3, size: Vector3, col: Color) -> void:
	Homely._cushion(k, at, size, col)
	k.blob(at + Vector3.UP * size.y * 0.493, Vector3(0.048, 0.019, 0.040), GOLD, 4, 8)


static func _frame(k: MeshKit, size: Vector3) -> void:
	Homely._soft(k, Vector3(0, size.y * 0.5, 0), size, 0.062, DARK)
	Homely._soft(k, Vector3(0, size.y * 0.5, 0.048), size - Vector3(0.085, 0.073, 0.052), 0.030, GOLD)
	Homely._soft(k, Vector3(0, size.y * 0.5, 0.083), size - Vector3(0.146, 0.132, 0.105), 0.019, MILK)


static func roller(k: MeshKit, tool: bool) -> void:
	var at := Vector3(0, 0.19 if tool else 0, 0)
	k.rod(at - Vector3.RIGHT * 0.39, at + Vector3.RIGHT * 0.39, 0.145, 0.145, 12, MILK)
	k.rod(at - Vector3.RIGHT * 0.402, at + Vector3.RIGHT * 0.402, 0.074, 0.074, 12, OAK)
	Homely._hoop(k, at + Vector3.RIGHT * 0.32, 0.139, 0.016, CORAL, Basis(Vector3.FORWARD, PI * 0.5), 12)
	if tool:
		Homely._path(k, [at + Vector3.RIGHT * 0.42, Vector3(0.49, 0.18, 0), Vector3(0.47, -0.05, 0),
			Vector3(0, -0.09, 0), Vector3(0, -0.19, 0)], 0.035, GOLD)
		k.rod(Vector3(0, -0.49, 0), Vector3(0, -0.15, 0), 0.074, 0.054, 9, TEAL)
		k.blob(Vector3(0, -0.465, 0), Vector3(0.075, 0.064, 0.075), TEAL, 4, 9)


static func _part(id: String, fill: Callable) -> ArrayMesh:
	if not _parts.has(id):
		var k := MeshKit.new()
		fill.call(k)
		_parts[id] = k.commit()
	return _parts[id]


static func _moving(base: Base, p: Base.Piece, root: Node3D, model: ArrayMesh, move: int) -> MeshInstance3D:
	if _motion == null:
		_motion = ShaderMaterial.new()
		_motion.shader = preload("res://shaders/room_objects.gdshader")
	var mesh := base._mesh(root, model, _motion)
	mesh.set_instance_shader_parameter("room_motion", Vector2(move, p.id % 97))
	return mesh


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var size: Vector3 = PIECES[p.kind].size
	base._mesh(root, Pieces.plain(p.kind))
	if p.kind == "cushion_table":
		base._block(body, Vector3(0, 0.24, -0.18), Vector3(1.35, 0.49, 0.77))
		base._block(body, Vector3(0, 0.095, 0.62), Vector3(0.66, 0.19, 0.42))
		base._block(body, Vector3(0, 0.09, -0.63), Vector3(0.62, 0.18, 0.38))
	elif p.kind == "long_curtains":
		base._block(body, Vector3(0, 2.20, 0), Vector3(2.84, 0.13, 0.15))
		for s: float in [-1.0, 1.0]:
			base._block(body, Vector3(s * 1.05, 1.13, 0.065), Vector3(0.70, 2.10, 0.11))
	elif p.kind == Keepsakes.KIND:
		Keepsakes.furnish(base, p, root, body)
	else:
		base._block(body, Vector3(0, size.y * 0.5, 0), size * Vector3(0.96, 0.97, 0.92))
	if p.kind in FRAMES:
		var picture := base._mesh(root, null)
		picture.position = Vector3(0, size.y * 0.5, 0.109)
		picture.scale = Vector3(size.x - 0.186, size.y - 0.174, 1)
		picture.set_meta("keep_color", true)
		p.parts["picture"] = picture
	match p.kind:
		"round_mirror":
			_moving(base, p, root, _part("mirror", func(k: MeshKit) -> void:
				k.blob(Vector3(0, 0.46, 0.045), Vector3(0.386, 0.388, 0.038), Color("b5d9d4"), 9, 24)), 1)
		"wall_plant":
			_moving(base, p, root, _part("vines", _vines), 2)
		"long_curtains":
			p.parts["dyed_fabric"] = _moving(base, p, root, _part("drapes", _drapes), 3)
		"paper_lamp":
			p.parts["shade"] = _moving(base, p, root, _part("paper_shade", _shade), 4)
			p.parts["dyed_fabric"] = p.parts.shade
			p.parts["light"] = base._glow(root, Vector3(0, 0.18, 0), Color("ffcf91"), 7.5, 1.45)
		"coat_rack":
			p.parts["clothes"] = _moving(base, p, root, null, 5)


static func _vines(k: MeshKit) -> void:
	for i in 5:
		var start := Vector3((i - 2) * 0.079, 0.82, 0.09 + 0.02 * (i % 2))
		var was := start
		for j in 6:
			var t := (j + 1) / 6.0
			var at := start + Vector3(sin(t * 4.7 + i) * 0.115 * t, -t * (0.60 + 0.13 * sin(i * 1.6)), 0.15 * sin(t * 2.6))
			k.rod(was, at, 0.016, 0.014, 5, LEAF.darkened(0.24))
			var side := -1.0 if j % 2 else 1.0
			var tint := LEAF.lightened(0.086 * ((i + j) % 3))
			k.blob(at + Vector3(0.045 * side, -0.024, 0.014), Vector3(0.075, 0.046, 0.027), tint, 4, 7)
			if j == 4 and i % 2 == 0:
				k.blob(at + Vector3(0, 0.01, 0.044), Vector3(0.039, 0.036, 0.022), Color("f3b898"), 4, 7)
			was = at


static func _drapes(k: MeshKit) -> void:
	for side: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		for j in 11:
			var t := j / 10.0
			var row := PackedVector3Array()
			for i in 21:
				var u := i / 20.0
				var gather := exp(-pow((t - 0.62) * 5.3, 2.0))
				var x := 0.55 + u * 0.79 + gather * (0.36 - u * 0.29) - t * t * 0.13
				var y := 2.165 - 2.06 * t + sin(u * TAU * 3.0) * 0.035 * t * t
				var z := 0.02 + cos(u * TAU * 4.0) * (0.043 + 0.034 * t)
				row.append(Vector3(x * side, y, z))
			rows.append(row)
		for j in 10:
			for i in 20:
				var col := Color("bd7467").lerp(CORAL, 0.20 + 0.13 * (i % 4))
				if j in [0, 8, 9]:
					col = MILK.lerp(CORAL, 0.36 if j == 8 else 0.58)
				var a := rows[j][i]
				var b := rows[j][i + 1]
				var c := rows[j + 1][i + 1]
				var d := rows[j + 1][i]
				k.tri(a, b, c, col)
				k.tri(a, c, d, col)
				k.tri(a, c, b, col.darkened(0.06))
				k.tri(a, d, c, col.darkened(0.06))
		k.rod(Vector3(side * 0.99, 0.92, 0.08), Vector3(side * 1.34, 0.92, 0.062), 0.025, 0.022, 8, GOLD)
		k.rod(Vector3(side * 1.12, 0.92, 0.10), Vector3(side * 1.09, 0.66, 0.12), 0.017, 0.023, 7, GOLD)
		k.blob(Vector3(side * 1.09, 0.66, 0.12), Vector3(0.038, 0.066, 0.038), GOLD, 4, 8)


static func _shade(k: MeshKit) -> void:
	var at := Vector3(0, 0.264, 0)
	k.blob(at, Vector3(0.335, 0.224, 0.335), MILK, 12, 20, 0.0, null, CORAL)
	for band in 7:
		var h := (band - 3) * 0.050
		var radius := 0.332 * sqrt(1.0 - (h / 0.224) ** 2)
		Homely._hoop(k, at + Vector3.UP * h, radius, 0.010, OAK.lerp(MILK, 0.46), Basis.IDENTITY, 20)
	Homely._hoop(k, Vector3(0, 0.475, 0), 0.102, 0.024, DARK, Basis.IDENTITY, 14)
	Homely._hoop(k, Vector3(0, 0.054, 0), 0.101, 0.025, DARK, Basis.IDENTITY, 14)


static func _oval(k: MeshKit, at: Vector2, size: Vector2, z: float, col: Color) -> void:
	var center := Vector3(at.x, at.y, z)
	for i in 16:
		var a := TAU * i / 16
		var b := TAU * (i + 1) / 16
		k.tri_out(center, center + Vector3(cos(a) * size.x, sin(a) * size.y, 0),
			center + Vector3(cos(b) * size.x, sin(b) * size.y, 0), col, Vector3.FORWARD)


static func picture(which: int) -> ArrayMesh:
	return _part("picture_%d" % which, func(k: MeshKit) -> void:
		var back: Color = [Color("72a8a8"), Color("f1c494"), Color("e6a78f")][which]
		k.quad_out(Vector3(-0.5, -0.5, 0), Vector3(0.5, -0.5, 0), Vector3(0.5, 0.5, 0), Vector3(-0.5, 0.5, 0), back, Vector3.FORWARD)
		match which:
			0:
				k.tri_out(Vector3(-0.18, 0, 0.003), Vector3(-0.39, 0.21, 0.003), Vector3(-0.40, -0.19, 0.003), GOLD, Vector3.FORWARD)
				_oval(k, Vector2(0.028, 0), Vector2(0.28, 0.234), 0.004, CORAL)
				_oval(k, Vector2(0.089, 0), Vector2(0.113, 0.187), 0.006, GOLD)
				_oval(k, Vector2(0.175, 0.045), Vector2(0.035, 0.045), 0.008, DARK)
				for i in 3:
					_oval(k, Vector2(0.30 + i * 0.05, 0.079 + i * 0.118), Vector2.ONE * (0.042 - i * 0.006), 0.005, MILK)
			1:
				k.rod(Vector3(0.02, -0.40, 0.004), Vector3(0, 0.15, 0.004), 0.017, 0.016, 6, TEAL)
				_oval(k, Vector2(-0.105, -0.16), Vector2(0.12, 0.052), 0.024, LEAF)
				_oval(k, Vector2(0.119, -0.24), Vector2(0.12, 0.052), 0.024, TEAL)
				for i in 7:
					var a := TAU * i / 7
					_oval(k, Vector2(cos(a), sin(a)) * 0.13 + Vector2.UP * -0.16, Vector2.ONE * 0.09, 0.025, MILK)
				_oval(k, Vector2(0, 0.16), Vector2.ONE * 0.079, 0.028, GOLD)
			2:
				_oval(k, Vector2(0.21, 0.18), Vector2(0.112, 0.135), 0.003, MILK)
				k.quad_out(Vector3(-0.5, -0.5, 0.004), Vector3(0.5, -0.5, 0.004), Vector3(0.5, -0.09, 0.004), Vector3(-0.5, -0.09, 0.004), TEAL, Vector3.FORWARD)
				for i in 3:
					_oval(k, Vector2(-0.30 + i * 0.23, -0.10), Vector2(0.16, 0.14 - i * 0.027), 0.006 + 0.001 * i, LEAF.darkened(0.14 * i))
				for i in 5:
					_oval(k, Vector2(-0.34 + i * 0.15, -0.23 - (i % 2) * 0.127), Vector2(0.056, 0.015), 0.009, MILK)
	)


static func sample(kind: String) -> ArrayMesh:
	return _part("sample_" + kind, func(k: MeshKit) -> void:
		build(k, kind)
		match kind:
			"wall_plant": _vines(k)
			"long_curtains": _drapes(k)
			"paper_lamp": _shade(k)
			Keepsakes.KIND: Keepsakes.bunting(k)
			"round_mirror":
				k.blob(Vector3(0, 0.46, 0.045), Vector3(0.385, 0.388, 0.038), Color("b5d9d4"), 7, 16)
			_:
				if kind in FRAMES:
					var size: Vector3 = PIECES[kind].size
					var art := picture(0).surface_get_arrays(0)
					var points: PackedVector3Array = art[Mesh.ARRAY_VERTEX]
					var colors: PackedColorArray = art[Mesh.ARRAY_COLOR]
					var transform := Transform3D(Basis.from_scale(Vector3(size.x - 0.186, size.y - 0.174, 1)),
						Vector3(0, size.y * 0.5, 0.109))
					for i in range(0, points.size(), 3):
						k.tri(transform * points[i], transform * points[i + 1], transform * points[i + 2], colors[i])
	)


static func outfit(look: Dictionary) -> Array:
	var wear: Dictionary = Wardrobe.tidy(look).wear
	var found := []
	for slot in ["top", "neck", "hat"]:
		found.append(wear.get(slot, []))
	return found


static func _clothes(k: MeshKit, clothes: Array) -> void:
	for i in mini(clothes.size(), 3):
		var item: Variant = clothes[i]
		if item is not Array or item.size() != 2 or not Wardrobe.CLOTHES.has(item[0]) or item[1] is not int:
			continue
		var dye := Wardrobe.color(item[1])
		var at := Vector3((i - 1) * 0.38, 0.75, 0.088)
		match i:
			0: _rack_top(k, at, item[0], dye)
			1: _rack_neck(k, at, item[0], dye)
			2: _rack_hat(k, at, item[0], dye)


static func _rack_top(k: MeshKit, at: Vector3, kind: String, dye: Color) -> void:
	var short := kind in ["tshirt", "striped_shirt", "sailor_top", "cafe_apron"]
	var length := 0.54 if kind in ["raincoat", "big_hoodie", "overalls"] else 0.44
	_cushion(k, at - Vector3.UP * length * 0.50, Vector3(0.258, length, 0.138), dye)
	for side: float in [-1.0, 1.0]:
		k.rod(at + Vector3(side * 0.085, -0.10, 0), at + Vector3(side * 0.164, -0.20 if short else -0.36, 0), 0.059, 0.046, 8, dye)
	if kind in ["hoodie", "big_hoodie", "raincoat"]:
		Homely._hoop(k, at + Vector3(0, -0.054, 0.013), 0.073, 0.025, dye.darkened(0.17), Basis(Vector3.RIGHT, 0.52), 14)
	if kind in ["overalls", "cafe_apron"]:
		Homely._soft(k, at + Vector3(0, -0.192, 0.070), Vector3(0.130, 0.145, 0.039), 0.018, dye.lightened(0.24))
	elif kind == "striped_shirt":
		for j in 3:
			k.rod(at + Vector3(-0.11, -0.15 - j * 0.079, 0.066), at + Vector3(0.11, -0.15 - j * 0.079, 0.066), 0.016, 0.016, 6, MILK)
	elif kind == "sailor_top":
		k.rod(at + Vector3(-0.094, -0.064, 0.061), at + Vector3(0.0, -0.214, 0.082), 0.022, 0.019, 7, MILK)
		k.rod(at + Vector3(0.094, -0.064, 0.061), at + Vector3(0.0, -0.214, 0.082), 0.022, 0.019, 7, MILK)
	elif not short:
		for j in 3:
			k.blob(at + Vector3(0.018, -0.15 - j * 0.07, 0.075), Vector3.ONE * 0.016, MILK, 4, 7)


static func _rack_neck(k: MeshKit, at: Vector3, kind: String, dye: Color) -> void:
	Homely._hoop(k, at + Vector3.DOWN * 0.045, 0.073, 0.023, dye, Basis(Vector3.RIGHT, PI * 0.5), 14)
	match kind:
		"bow_tie", "bell_ribbon":
			for side: float in [-1.0, 1.0]:
				k.blob(at + Vector3(side * 0.071, -0.089, 0.019), Vector3(0.089, 0.055, 0.038), dye, 6, 9)
			k.blob(at + Vector3(0, -0.092, 0.043), Vector3.ONE * 0.035, GOLD, 5, 8)
		"bandana":
			k.tri_out(at + Vector3(-0.13, -0.074, 0.022), at + Vector3(0.13, -0.074, 0.022),
				at + Vector3(0.016, -0.29, 0.054), dye, Vector3.FORWARD)
		"shell_necklace", "heart_choker":
			k.blob(at + Vector3(0, -0.146, 0.032), Vector3(0.051, 0.042, 0.031), MILK, 6, 10)
		_:
			for side: float in [-1.0, 1.0]:
				k.rod(at + Vector3(side * 0.045, 0.006, 0.06), at + Vector3(side * 0.064, -0.33 + side * 0.05, 0.075), 0.042, 0.039, 9, dye)


static func _rack_hat(k: MeshKit, at: Vector3, kind: String, dye: Color) -> void:
	var center := at + Vector3(0, -0.12, 0)
	k.blob(center, Vector3(0.134, 0.116, 0.112), dye, 6, 12)
	Homely._hoop(k, center + Vector3.DOWN * 0.038, 0.121, 0.023, dye.darkened(0.20), Basis(Vector3.RIGHT, 0.28), 16)
	match kind:
		"cap":
			k.blob(center + Vector3(0, -0.055, 0.105), Vector3(0.13, 0.025, 0.10), dye.lightened(0.10), 5, 11)
		"straw_hat", "bucket_hat", "witch_hat":
			k.blob(center + Vector3(0, -0.064, 0.015), Vector3(0.176, 0.027, 0.142), dye.lightened(0.12), 4, 14)
			if kind == "witch_hat":
				k.rod(center, center + Vector3(0.069, 0.22, 0.0), 0.11, 0.012, 11, dye)
		"beanie":
			k.blob(center + Vector3.UP * 0.111, Vector3.ONE * 0.043, dye.lightened(0.28), 5, 9)
		"frog_hat":
			for side: float in [-1.0, 1.0]:
				k.blob(center + Vector3(side * 0.081, 0.097, 0.016), Vector3.ONE * 0.045, dye.lightened(0.10), 5, 9)


static func paint(p: Base.Piece, coat: Color, trim: Color) -> void:
	var fabric: MeshInstance3D = p.parts.get("dyed_fabric")
	if fabric != null:
		fabric.set_instance_shader_parameter("room_coat", coat)
		fabric.set_instance_shader_parameter("room_trim", trim)


static func dress(p: Base.Piece, was: Dictionary) -> void:
	if p.kind == Keepsakes.KIND:
		Keepsakes.dress(p)
	elif p.kind in FRAMES:
		p.parts.picture.mesh = picture(clampi(int(p.data.get("picture", 0)), 0, 2))
		PictureBox.dress_frame(p)
	elif p.kind == "paper_lamp":
		var on: bool = p.data.get("on", true)
		p.parts.light.visible = on
		p.parts.shade.set_instance_shader_parameter("shade_lit", float(on))
	elif p.kind == "coat_rack":
		var clothes: Array = p.data.get("rack_clothes", [])
		if p.parts.clothes.mesh == null or clothes != was.get("rack_clothes", []):
			if clothes.all(func(item: Variant) -> bool: return item is Array and item.is_empty()):
				p.parts.clothes.mesh = null
			else:
				var k := MeshKit.new()
				_clothes(k, clothes)
				p.parts.clothes.mesh = k.commit() if not k.verts.is_empty() else null
