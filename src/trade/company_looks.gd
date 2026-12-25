class_name CompanyLooks
extends RefCounted
## A company gets bigger, and one can see it from the beach: after the wobbly table comes a workshop with
## the label on its front, a warehouse with a crate in it for every order that went off, and a gate across
## the pier. Everything looks towards +Z.

const EAVES := 2.26                  # the workshop's roof starts here
const LOAF := 0.80                   # and is this much higher in the middle
const HALF := 2.25
const DEEP := 1.52
const BADGE := 0.56                  # the big round label, from the middle to the edge
const SHED := Vector3(2.70, 3.12, 1.72)
const CRATE := Vector3(0.74, 0.46, 0.62)
const LAYER := 6                     # crates side by side in the warehouse
const MOST := 30
const GATE_X := 1.12
const GATE_Y := 2.62
const CLEAR := 3.4                   # between the fishing notice at the start of the pier and a gate


# ------------------------------------------------------------------ what's built

static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		Goods.WORKSHOP:
			_workshop(k)
			badge_at(k, kind, GoodsLabel.blank())
		Goods.WAREHOUSE:
			_warehouse(k)
			for i in 4:
				_crate(k, i, GoodsLabel.blank())
		Goods.GATE:
			_gate(k)
			badge_at(k, kind, GoodsLabel.blank())
		_:
			return false
	return true


static func _body(k: MeshKit, kind: String) -> void:
	match kind:
		Goods.WORKSHOP: _workshop(k)
		Goods.WAREHOUSE: _warehouse(k)
		Goods.GATE: _gate(k)


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, GoodsLooks._cached("body_" + p.kind, _body.bind(p.kind)))
	base.world.trade.view.look_soon()           # its label comes with it, not a moment later
	match p.kind:
		Goods.WORKSHOP:
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					KitchenLooks._round_shape(body, Vector3(x * (HALF - 0.22), 1.1, z * (DEEP - 0.16)), 0.10, 2.4)
			base._block(body, Vector3(0, EAVES + 0.45, 0), Vector3(HALF * 1.5, 0.5, DEEP * 2.0))
		Goods.WAREHOUSE:
			base._block(body, Vector3(0, 0.05, 0), Vector3(SHED.x, 0.14, SHED.z))
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					KitchenLooks._round_shape(body, Vector3(x * (SHED.x * 0.5 - 0.10), 1.4, z * (SHED.z * 0.5 - 0.10)), 0.09, 2.8)
			p.parts["stack"] = base._block(body, Vector3(0, -0.6, 0), Vector3(CRATE.x * 3.0, 0.2, CRATE.z * 2.0))      # as high as the crates are
		Goods.GATE:
			for x: float in [-1.0, 1.0]:
				KitchenLooks._round_shape(body, Vector3(x * GATE_X, 1.2, 0), 0.13, 2.4)


static func _roof_at(x: float) -> float:
	return EAVES + LOAF * cos(clampf(x / HALF, -1.0, 1.0) * PI * 0.5)


## Four fat posts and a roof like a loaf of bread, striped like the market boat's.
static func _workshop(k: MeshKit) -> void:
	var wood := GoodsLooks.WOOD
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var foot := Vector3(x * (HALF - 0.22), -0.55, z * (DEEP - 0.16))
			k.rod(foot, Vector3(foot.x, EAVES + 0.10, foot.z), 0.092, 0.076, 14, wood)
			k.blob(Vector3(foot.x, 0.06, foot.z), Vector3(0.150, 0.095, 0.150), Color("a9a6ad"), 7, 14)
			k.hoop(Vector3(foot.x, 1.02, foot.z), 0.090, 0.018, GoodsLooks.TWINE, Basis.IDENTITY, 16, 6)
			k.hoop(Vector3(foot.x, 1.055, foot.z), 0.090, 0.018, GoodsLooks.TWINE, Basis.IDENTITY, 16, 6)
	for z: float in [-1.0, 1.0]:
		k.rod(Vector3(-HALF + 0.12, EAVES + 0.07, z * (DEEP - 0.16)), Vector3(HALF - 0.12, EAVES + 0.07, z * (DEEP - 0.16)), 0.062, 0.062, 12, wood)
	for x: float in [-1.0, 1.0]:
		k.rod(Vector3(x * (HALF - 0.22), EAVES + 0.09, -DEEP + 0.1), Vector3(x * (HALF - 0.22), EAVES + 0.09, DEEP - 0.1), 0.055, 0.055, 12, wood)
	var strips := 11
	var steps := 18
	for i in strips:
		var z0 := lerpf(-DEEP, DEEP, float(i) / strips)
		var z1 := lerpf(-DEEP, DEEP, float(i + 1) / strips)
		var col: Color = GoodsLooks.CORAL if i % 2 == 0 else GoodsLooks.CREAM
		for j in steps:
			var xa := lerpf(-HALF, HALF, float(j) / steps)
			var xb := lerpf(-HALF, HALF, float(j + 1) / steps)
			var a := Vector3(xa, _roof_at(xa), z0)
			var b := Vector3(xb, _roof_at(xb), z0)
			var c := Vector3(xb, _roof_at(xb), z1)
			var d := Vector3(xa, _roof_at(xa), z1)
			k.quad_out(a, b, c, d, col, Vector3(0, -3.0, 0))
			var low := Vector3.UP * 0.035
			k.quad_out(a - low, b - low, c - low, d - low, col.darkened(0.16), Vector3((xa + xb) * 0.5, 9.0, 0))
		for x: float in [-1.0, 1.0]:                 # round scallops along both sides
			k.blob(Vector3(x * (HALF + 0.005), EAVES - 0.045, (z0 + z1) * 0.5), Vector3(0.022, 0.110, (z1 - z0) * 0.5), col, 7, 12)
	# Both ends are closed with upright boards, and a fat rim goes round them.
	for z: float in [-1.0, 1.0]:
		var boards := 13
		for i in boards:
			var x0 := lerpf(-HALF + 0.05, HALF - 0.05, float(i) / boards)
			var x1 := lerpf(-HALF + 0.05, HALF - 0.05, float(i + 1) / boards)
			var col := GoodsLooks.PALE.darkened(0.06 * (i % 2))
			for face: float in [0.018, -0.018]:
				var at := z * (DEEP - 0.045) + face
				k.quad_out(Vector3(x0, EAVES + 0.03, at), Vector3(x1, EAVES + 0.03, at), Vector3(x1, _roof_at(x1), at), Vector3(x0, _roof_at(x0), at), col, Vector3((x0 + x1) * 0.5, EAVES + 0.2, at - signf(face)))
		var rim: Array[Vector3] = []
		for j in 25:
			var x := lerpf(-HALF, HALF, j / 24.0)
			rim.append(Vector3(x, _roof_at(x) + 0.006, z * DEEP))
		for j in 24:
			k.rod(rim[j], rim[j + 1], 0.044, 0.044, 9, GoodsLooks.CREAM)
			k.blob(rim[j], Vector3.ONE * 0.044, GoodsLooks.CREAM, 5, 9)
	k.soften()


## A floor, four posts, a wall of slats behind and a roof that leans back. What fills it are the crates.
static func _warehouse(k: MeshKit) -> void:
	var wood := GoodsLooks.WOOD
	var x := SHED.x * 0.5 - 0.10
	var z := SHED.z * 0.5 - 0.10
	RoundLooks._board(k, Vector3(0, 0.075, 0), Vector3(SHED.x, 0.09, SHED.z), 0.14, 0.032, GoodsLooks.PALE)
	for s: float in [-1.0, 0.0, 1.0]:
		k.rod(Vector3(s * 1.1, -0.35, -z), Vector3(s * 1.1, 0.05, -z), 0.09, 0.09, 10, GoodsLooks.BARK)
		k.rod(Vector3(s * 1.1, -0.35, z), Vector3(s * 1.1, 0.05, z), 0.09, 0.09, 10, GoodsLooks.BARK)
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(s * x, 0.06, z), Vector3(s * x, SHED.y - 0.03, z), 0.078, 0.066, 13, wood)
		k.rod(Vector3(s * x, 0.06, -z), Vector3(s * x, SHED.y - 0.36, -z), 0.078, 0.066, 13, wood)
		k.rod(Vector3(s * x, SHED.y - 0.08, z), Vector3(s * x, SHED.y - 0.38, -z), 0.050, 0.050, 10, wood)
	for i in 8:
		Homely._soft(k, Vector3(0, 0.36 + 0.325 * i, -z - 0.015), Vector3(SHED.x - 0.16, 0.255, 0.045), 0.02, GoodsLooks.PALE.darkened(0.10 if i % 2 else 0.16))
	var lean := Basis(Vector3.RIGHT, -0.195)
	var mid := Vector3(0, SHED.y - 0.13, 0)
	for i in 9:
		var at := (i - 4.0) * 0.345
		RoundLooks._board(k, mid + lean * Vector3(at, 0, 0), Vector3(0.335, 0.060, SHED.z + 0.44), 0.10, 0.024, GoodsLooks.CORAL if i % 2 == 0 else GoodsLooks.CREAM, lean)
	k.soften()


## One crate of the stack: the first row stands in front, six to a layer.
static func _crate(k: MeshKit, i: int, dots: PackedByteArray) -> void:
	var layer := i / LAYER
	var at := Vector3(((i % 3) - 1.0) * (CRATE.x + 0.045), 0.12 + CRATE.y * (layer + 0.5), (0.5 - floorf((i % LAYER) / 3.0)) * (CRATE.z + 0.03))
	var turn := Basis(Vector3.UP, 0.075 * sin(i * 2.3 + 0.7))
	var pale := GoodsLooks.PALE.darkened(0.04 * (i % 3))
	Homely._soft(k, at, CRATE - Vector3(0.05, 0.016, 0.05), 0.02, pale.darkened(0.20), turn)
	for y: float in [-1.0, 0.0, 1.0]:
		var high := CRATE.y / 3.0
		for s: float in [-1.0, 1.0]:
			Homely._soft(k, at + turn * Vector3(0, y * high, s * (CRATE.z * 0.5 - 0.018)), Vector3(CRATE.x - 0.03, high - 0.018, 0.030), 0.011, pale, turn)
			Homely._soft(k, at + turn * Vector3(s * (CRATE.x * 0.5 - 0.018), y * high, 0), Vector3(0.030, high - 0.018, CRATE.z - 0.03), 0.011, pale, turn)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var foot := at + turn * Vector3(x * (CRATE.x * 0.5 - 0.02), -CRATE.y * 0.5 + 0.004, z * (CRATE.z * 0.5 - 0.02))
			k.rod(foot, foot + Vector3.UP * (CRATE.y - 0.008), 0.030, 0.030, 9, GoodsLooks.WOOD)
	if i % LAYER < 3:
		var front := at + turn * Vector3(0, 0, CRATE.z * 0.5)
		GoodsLabel.lay(k, dots, func(u: float, v: float, lift: float) -> Vector3: return front + turn * Vector3(u * 0.165, v * 0.165, 0.006 + lift * 0.4), at)


## Two posts with rope round them, and a bent beam from one to the other.
static func _gate(k: MeshKit) -> void:
	for x: float in [-1.0, 1.0]:
		k.rod(Vector3(x * GATE_X, -0.05, 0), Vector3(x * GATE_X, GATE_Y - 0.10, 0), 0.125, 0.105, 15, GoodsLooks.WOOD)
		k.blob(Vector3(x * GATE_X, GATE_Y - 0.03, 0), Vector3(0.150, 0.110, 0.150), GoodsLooks.CORAL, 8, 15)
		for i in 4:
			k.hoop(Vector3(x * GATE_X, 0.86 + 0.044 * i, 0), 0.120, 0.024, GoodsLooks.TWINE, Basis.IDENTITY, 18, 7)
		k.rod(Vector3(x * GATE_X, 0.0, 0), Vector3(x * GATE_X, 0.13, 0), 0.165, 0.150, 15, GoodsLooks.BARK)
	var steps := 16
	for i in steps:
		var a := _beam(float(i) / steps)
		var b := _beam(float(i + 1) / steps)
		for y: float in [0.0, 0.27]:
			k.rod(a + Vector3.UP * y, b + Vector3.UP * y, 0.050, 0.050, 10, GoodsLooks.WOOD)
			k.blob(a + Vector3.UP * y, Vector3.ONE * 0.050, GoodsLooks.WOOD, 5, 10)
		k.quad_out(a + Vector3(0, 0, 0.022), b + Vector3(0, 0, 0.022), b + Vector3(0, 0.27, 0.022), a + Vector3(0, 0.27, 0.022), GoodsLooks.CREAM, Vector3(0, 2.0, -1.0))
		k.quad_out(a + Vector3(0, 0, -0.022), b + Vector3(0, 0, -0.022), b + Vector3(0, 0.27, -0.022), a + Vector3(0, 0.27, -0.022), GoodsLooks.CREAM, Vector3(0, 2.0, 1.0))
	k.soften()


static func _beam(t: float) -> Vector3:
	return Vector3(lerpf(-GATE_X, GATE_X, t), GATE_Y - 0.42 + 0.30 * sin(PI * t), 0)


## "" when a gate may stand like this: across the pier, and clear of the fishing notice and the crates.
static func why_not(kind: String, pos: Vector3, yaw: float) -> String:
	if kind != Goods.GATE:
		return ""
	if absf(pos.x) > 0.3 or absf(pos.y - Scenery.DECK) > 0.4 or pos.z > Scenery.PIER_START or pos.z < Scenery.PIER_END + 1.0 or absf(sin(yaw)) > 0.1:
		return "It goes across the pier"
	if pos.z > FishingContest.BOARD_AT.z - CLEAR:
		return "The fishing notice is there. A bit further out"
	return "The crates need that place" if absf(pos.z - (Orders.CRATES[0].z + Orders.CRATES[1].z) * 0.5) < 3.2 else ""


# ------------------------------------------------------------------ with a company's label

## The big round label on a slice of wood.
static func badge_at(k: MeshKit, kind: String, dots: PackedByteArray) -> void:
	var r := BADGE if kind == Goods.WORKSHOP else 0.40
	var mid := Vector3(0, EAVES + 0.20, DEEP + 0.03) if kind == Goods.WORKSHOP else Vector3(0, GATE_Y + 0.50, 0)
	# On both ends of the roof, and on both sides of the gate.
	for side: float in [1.0, -1.0]:
		var at := Vector3(mid.x, mid.y, mid.z * side)
		if kind == Goods.WORKSHOP or side > 0.0:
			k.rod(at - Vector3(0, 0, 0.028), at + Vector3(0, 0, 0.028), r * 1.13, r * 1.13, 44, GoodsLooks.WOOD)
		GoodsLabel.lay(k, dots, func(u: float, v: float, lift: float) -> Vector3: return at + Vector3(u * r * side, v * r, (0.034 + lift) * side), at - Vector3(0, 0, side))


## What the company adds to it on this computer: its label, its name, its crates.
static func dress(view: TradeView, p: Base.Piece, row: Dictionary) -> void:
	var code: String = p.data.get("company", "")
	var r := Companies.row(code)
	var n := mini(int(r.get("orders", 0)), MOST) if p.kind == Goods.WAREHOUSE else 0
	var state := "%s %d %s %d" % [code, int(r.get("version", 0)), Companies.shows(code), n]
	if row.get("grown", "") == state:
		return
	row["grown"] = state
	if not row.has("badge"):
		row["badge"] = view._drawn(row.root, null)
		Settings.draw_until(row.badge, TradeView.GROWN_NEAR + 5.0)
	var k := MeshKit.new()
	if p.kind == Goods.WAREHOUSE:
		for i in n:
			_crate(k, i, Companies.dots(code))
		var high := CRATE.y * ceilf(float(n) / LAYER)
		var solid: CollisionShape3D = p.parts.get("stack")
		if solid != null:
			(solid.shape as BoxShape3D).size.y = maxf(0.2, high)
			solid.position.y = 0.12 + high * 0.5 if n > 0 else -0.6
	else:
		badge_at(k, p.kind, Companies.dots(code))
	row.badge.mesh = k.commit() if n > 0 or p.kind != Goods.WAREHOUSE else null
	if p.kind != Goods.GATE:
		return
	if not row.has("words"):
		row["words"] = []
		for side: float in [1.0, -1.0]:
			var words := Label3D.new()
			words.font = UiKit.FONT
			words.pixel_size = 0.0030
			words.font_size = 62
			words.modulate = Color("4a3428")
			words.outline_size = 0
			words.position = Vector3(0, GATE_Y + 0.0, side * 0.026)
			words.rotation.y = 0.0 if side > 0.0 else PI
			row.root.add_child(words)
			row.words.append(words)
	for words: Label3D in row.words:
		words.text = Companies.title(code)
		words.font_size = 62 if words.text.length() <= 12 else 46
