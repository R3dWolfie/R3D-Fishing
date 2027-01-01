class_name CafeLooks
## How the restaurant's pieces look: round wood, slate, copper and shells. The changing parts,
## names, chalk, plates and cards, are put on by CafeView.

const WOOD := Color("b57a52")
const HONEY := Color("d9a36d")
const BARK := Color("6d463b")
const CREAM := Color("fdeccb")
const SLATE := Color("3c4653")
const CHALK := Color("f7f1e2")
const MINT := Color("7fb5a8")
const CORAL := Color("e98a73")
const COPPER := Color("d98f5c")
const ICE := Color("d4eef5")
const SHELL := Color("f6b7a4")
const GOLD := Color("f2c24c")

## The sign's board and its little paddle, for the words on them.
const SIGN_FACE := Vector3(0.06, 1.36, 0.085)
const PADDLE := Vector3(0.06, 0.86, 0.02)
## The chalk lines. The board leans back a little.
const LEAN := -0.13
const LINE_TOP := 1.262
const LINE_STEP := 0.142
const LAMPS: Array[Vector3] = [Vector3(-0.62, 1.44, 0.03), Vector3(-0.20, 1.44, 0.03), Vector3(0.22, 1.44, 0.03)]

static var _mesh := {}


static func _cached(key: String, build_it: Callable) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		_mesh[key] = k.commit()
	return _mesh[key]


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		CafeData.SIGN:
			_sign(k)
			_paddle(k, PADDLE)
		CafeData.BOARD:
			_board(k)
		CafeData.PASS:
			_pass(k)
		CafeData.ICEBOX:
			_icebox(k)
		CafeData.LANTERN:
			_lantern_post(k)
			_lantern_fish(k)
		CafeData.TANK:
			_tank(k)
		"cafe_sign_body":
			_sign(k)
		"cafe_lantern_post":
			_lantern_post(k)
		"cafe_lantern_fish":
			_lantern_fish(k)
		_:
			return StockLooks.build(k, kind) or CafeBeltLooks.build(k, kind) or LivelyLooks.build(k, kind) or ScoopLooks.build(k, kind) or ShowLooks.build(k, kind)
	return true


## The things you hand to people.
static func item(k: MeshKit, id: String) -> bool:
	match id:
		CafeData.TRAY:
			_tray(k)
		CafeData.CLOTH:
			_cloth(k)
		CafeData.BELL:
			_hand_bell(k, Vector3(0, -0.12, 0), 1.0)
		_:
			return StockLooks.item(k, id)
	return true


# ------------------------------------------------------------------ which bit is looked at

## The chalk line a look lands on. `room` is how many lines there are.
static func line_at(p: Base.Piece, hit: Vector3, room: int) -> int:
	var local := p.node.to_local(hit)
	return clampi(floori((LINE_TOP + LINE_STEP * 0.5 - local.y) / LINE_STEP), 0, room - 1)


static func part_at(p: Base.Piece, hit: Vector3) -> String:
	var at := p.node.to_local(hit)
	if at.x > 0.42:
		if at.z < -0.10:
			return "bell" if at.x < 0.64 else "book"
		return "till"
	return "ice" if at.x < -0.80 else "plates"


# ------------------------------------------------------------------ shapes

## A scallop: a fan of ribs in the XY plane, opening upward from `at`.
static func scallop(k: MeshKit, at: Vector3, r: float, thick: float, col: Color, turn := Basis.IDENTITY) -> void:
	var ribs := 7
	for i in ribs:
		var a := lerpf(-1.15, 1.15, float(i) / (ribs - 1))
		var tip := Vector3(sin(a), cos(a), 0) * r
		k.rod(at + turn * (tip * 0.12), at + turn * (tip * 0.86), thick * 0.45, thick * 1.15 + r * 0.05, 8, col if i % 2 == 0 else col.lightened(0.13))
		k.blob(at + turn * (tip * 0.88), Vector3.ONE * (thick * 1.15 + r * 0.06), col if i % 2 == 0 else col.lightened(0.13), 5, 9)
	k.blob(at, Vector3(r * 0.24, r * 0.14, thick * 1.5), col.darkened(0.1), 5, 10)


## A flat round-ended board seen from the front, `size.z` thick.
static func _plank(k: MeshKit, at: Vector3, size: Vector3, corner: float, col: Color) -> void:
	RoundLooks._board(k, at, Vector3(size.x, size.z, size.y), corner, size.z * 0.42, col, Basis(Vector3.RIGHT, PI * 0.5))


static func _sign(k: MeshKit) -> void:
	# A chubby foot, a post and an arm that curls at the end.
	k.blob(Vector3(-0.52, 0.07, 0), Vector3(0.20, 0.09, 0.19), BARK, 7, 16)
	k.blob(Vector3(-0.52, 0.12, 0), Vector3(0.14, 0.07, 0.13), WOOD, 6, 14)
	k.rod(Vector3(-0.52, 0.08, 0), Vector3(-0.52, 1.80, 0), 0.062, 0.05, 12, WOOD)
	k.blob(Vector3(-0.52, 1.84, 0), Vector3(0.075, 0.075, 0.075), HONEY, 7, 12)
	Homely._path(k, [Vector3(-0.52, 1.76, 0), Vector3(-0.2, 1.83, 0), Vector3(0.2, 1.84, 0), Vector3(0.52, 1.80, 0), Vector3(0.62, 1.70, 0), Vector3(0.56, 1.63, 0)], 0.036, WOOD)
	Homely._path(k, [Vector3(-0.52, 1.50, 0), Vector3(-0.38, 1.66, 0), Vector3(-0.22, 1.79, 0)], 0.026, HONEY)
	for x: float in [-0.28, 0.40]:
		k.rod(Vector3(x, 1.82, 0), Vector3(x, 1.63, 0), 0.012, 0.012, 6, CREAM.darkened(0.12))
		k.blob(Vector3(x, 1.63, 0.0), Vector3.ONE * 0.026, COPPER, 5, 8)
	# The board, a soft oval with a rim, and a little fish swimming along the top.
	_plank(k, SIGN_FACE - Vector3(0, 0, 0.085), Vector3(1.10, 0.56, 0.11), 0.26, WOOD.darkened(0.12))
	for s: float in [-1.0, 1.0]:
		_plank(k, SIGN_FACE - Vector3(0, 0, 0.085 - s * 0.045), Vector3(1.0, 0.465, 0.06), 0.22, CREAM)
	var fish := SIGN_FACE + Vector3(0.0, 0.33, -0.085)
	k.blob(fish, Vector3(0.17, 0.085, 0.05), CORAL, 8, 14)
	k.blob(fish + Vector3(-0.02, -0.02, 0.0), Vector3(0.14, 0.06, 0.053), CREAM, 7, 12)
	k.blob(fish + Vector3(0.19, 0.035, 0), Vector3(0.07, 0.045, 0.026), CORAL.darkened(0.08), 5, 9)
	k.blob(fish + Vector3(0.19, -0.035, 0), Vector3(0.07, 0.045, 0.026), CORAL.darkened(0.08), 5, 9)
	for s: float in [-1.0, 1.0]:
		k.blob(fish + Vector3(-0.1, 0.02, s * 0.044), Vector3(0.017, 0.019, 0.01), Color("3a2f3a"), 5, 8)


static func _paddle(k: MeshKit, at: Vector3, col := MINT) -> void:
	for x: float in [-0.2, 0.2]:
		k.rod(at + Vector3(x, 0.24, 0), at + Vector3(x, 0.08, 0), 0.009, 0.009, 5, CREAM.darkened(0.12))
	_plank(k, at, Vector3(0.60, 0.23, 0.05), 0.11, BARK)
	for s: float in [-1.0, 1.0]:
		_plank(k, at + Vector3(0, 0, 0.022 * s), Vector3(0.53, 0.165, 0.022), 0.08, col)


## The paddle that turns round when you open or close, about its own middle. It says the same
## from both sides, so it can be read from the pier and from a table.
static func paddle(open: bool) -> ArrayMesh:
	return _cached("paddle%s" % open, func(k: MeshKit) -> void: _paddle(k, Vector3.ZERO, MINT if open else CORAL.darkened(0.12)))


static func shell_badge(lit: bool) -> ArrayMesh:
	return _cached("badge%s" % lit, func(k: MeshKit) -> void: scallop(k, Vector3.ZERO, 0.062, 0.012, GOLD if lit else Color("cdbb9e")))


## The little board for what's special about tonight, on two strings under the paddle.
static func evening_board() -> ArrayMesh:
	return _cached("evening_board", func(k: MeshKit) -> void:
		for x: float in [-0.2, 0.2]:
			k.rod(Vector3(x, 0.15, 0), Vector3(x, 0.05, 0), 0.009, 0.009, 5, CREAM.darkened(0.12))
		_plank(k, Vector3.ZERO, Vector3(0.80, 0.15, 0.045), 0.07, BARK))


static func _board(k: MeshKit) -> void:
	var turn := Basis(Vector3.RIGHT, LEAN)
	var mid := Vector3(0, 0.80, 0.05)
	# Slate in a round wooden frame.
	RoundLooks._board(k, mid, Vector3(1.10, 0.07, 1.42), 0.14, 0.03, WOOD, turn * Basis(Vector3.RIGHT, PI * 0.5))
	RoundLooks._board(k, mid + turn * Vector3(0, 0, 0.032), Vector3(0.98, 0.03, 1.30), 0.10, 0.012, SLATE, turn * Basis(Vector3.RIGHT, PI * 0.5))
	for x: float in [-0.52, 0.52]:
		k.rod(mid + turn * Vector3(x, -0.76, 0.0), mid + turn * Vector3(x, 0.70, 0.0), 0.046, 0.042, 10, WOOD.lightened(0.06))
		k.blob(mid + turn * Vector3(x, -0.77, 0.0), Vector3(0.075, 0.05, 0.085), BARK, 5, 10)
		# The back leg.
		k.rod(mid + turn * Vector3(x * 0.8, 0.52, -0.04), Vector3(x * 0.8, 0.03, -0.29), 0.032, 0.036, 9, BARK)
		k.blob(Vector3(x * 0.8, 0.03, -0.29), Vector3(0.055, 0.035, 0.055), BARK, 5, 9)
	scallop(k, mid + turn * Vector3(0, 0.71, 0.0), 0.15, 0.024, SHELL, turn)
	for s: float in [-1.0, 1.0]:
		Homely._path(k, [mid + turn * Vector3(s * 0.15, 0.735, 0), mid + turn * Vector3(s * 0.32, 0.75, 0), mid + turn * Vector3(s * 0.50, 0.70, 0)], 0.026, HONEY)
	# A ledge with chalk and a crumb of sponge.
	var ledge := mid + turn * Vector3(0, -0.68, 0.075)
	RoundLooks._board(k, ledge, Vector3(0.98, 0.04, 0.12), 0.05, 0.016, HONEY)
	for i in 3:
		var at := ledge + Vector3(-0.32 + i * 0.13, 0.036, 0.01 * (i % 2))
		k.rod(at, at + Vector3(0.085, 0.0, 0.012), 0.015, 0.014, 7, [CHALK, Color("ffc7cf"), Color("ffe49a")][i])
	k.blob(ledge + Vector3(0.32, 0.045, 0), Vector3(0.065, 0.036, 0.042), Color("f0cf7e"), 5, 10)


static func _pass(k: MeshKit) -> void:
	var top := CafePass.TOP
	for x: float in [-0.94, 0.94]:
		for z: float in [-0.32, 0.32]:
			k.blob(Vector3(x, 0.055, z), Vector3(0.10, 0.07, 0.10), BARK, 6, 11)
	Homely._soft(k, Vector3(0, 0.49, 0), Vector3(2.08, 0.80, 0.76), 0.13, MINT.darkened(0.16))
	# Round panels on both sides, a shell on each.
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var x := (i - 1) * 0.66
			Homely._soft(k, Vector3(x, 0.47, s * 0.365), Vector3(0.58, 0.58, 0.07), 0.034, MINT)
			scallop(k, Vector3(x, 0.40, s * 0.408), 0.13, 0.016, CREAM, Basis(Vector3.UP, 0.0 if s > 0.0 else PI))
	RoundLooks._board(k, Vector3(0, top - 0.035, 0), Vector3(2.22, 0.09, 0.90), 0.14, 0.038, HONEY)
	for i in 5:
		var z := -0.30 + i * 0.15
		k.rod(Vector3(-0.74, top + 0.009, z), Vector3(0.38, top + 0.009, z), 0.004, 0.004, 5, WOOD)
	# A copper rail over the plates with three shell lamps under it.
	for x: float in [-0.86, 0.46]:
		k.rod(Vector3(x, top, 0.03), Vector3(x, 1.56, 0.03), 0.030, 0.026, 10, COPPER)
		k.blob(Vector3(x, top + 0.02, 0.03), Vector3(0.062, 0.03, 0.062), COPPER.darkened(0.12), 5, 11)
		k.blob(Vector3(x, 1.585, 0.03), Vector3.ONE * 0.042, GOLD, 6, 10)
	k.rod(Vector3(-0.86, 1.56, 0.03), Vector3(0.46, 1.56, 0.03), 0.026, 0.026, 10, COPPER)
	for at: Vector3 in LAMPS:
		k.rod(at + Vector3.UP * 0.12, at + Vector3.UP * 0.045, 0.010, 0.010, 6, COPPER.darkened(0.2))
		for i in 8:
			var a := TAU * i / 8.0
			k.rod(at + Vector3.UP * 0.05, at + Vector3(cos(a) * 0.105, -0.045, sin(a) * 0.105), 0.022, 0.040, 7, SHELL if i % 2 else SHELL.lightened(0.16))
	# The tray of ice.
	Homely._soft(k, CafePass.ICE - Vector3.UP * 0.02, Vector3(0.30, 0.07, 0.62), 0.03, COPPER.darkened(0.06))
	for i in 17:
		var at := CafePass.ICE + Vector3(-0.10 + 0.066 * (i % 4), 0.014 + 0.008 * (i % 3), -0.25 + 0.031 * i)
		Homely._soft(k, at, Vector3(0.085, 0.06, 0.075), 0.02, ICE.lightened(0.05 * (i % 3)), Basis(Vector3(0.3, 1, 0.2).normalized(), i * 1.3))
	# The till: a round copper box that opens like a clam.
	var till := CafePass.TILL
	Homely._soft(k, till + Vector3(0, -0.07, 0), Vector3(0.40, 0.20, 0.36), 0.07, COPPER)
	Homely._soft(k, till + Vector3(0, -0.10, 0.17), Vector3(0.33, 0.10, 0.06), 0.028, COPPER.lightened(0.12))
	k.blob(till + Vector3(0, -0.10, 0.205), Vector3(0.03, 0.018, 0.016), GOLD, 5, 9)
	scallop(k, till + Vector3(0, 0.02, -0.09), 0.23, 0.034, SHELL, Basis(Vector3.RIGHT, -0.28))
	for i in 6:
		var at := till + Vector3(-0.10 + (i % 3) * 0.10, 0.045, 0.02 + (i / 3) * 0.085)
		k.rod(at, at + Vector3.UP * 0.02, 0.034, 0.034, 10, CREAM)
	# The counter bell.
	var bell := CafePass.BELL
	k.rod(bell - Vector3.UP * 0.075, bell - Vector3.UP * 0.05, 0.072, 0.066, 14, BARK)
	k.blob(bell - Vector3.UP * 0.045, Vector3(0.063, 0.062, 0.063), GOLD, 8, 14)
	k.rod(bell + Vector3.UP * 0.01, bell + Vector3.UP * 0.035, 0.010, 0.010, 7, COPPER)
	k.blob(bell + Vector3.UP * 0.04, Vector3.ONE * 0.017, COPPER, 5, 9)
	# The guest book, open, with a ribbon.
	var book := CafePass.BOOK
	for s: float in [-1.0, 1.0]:
		Homely._soft(k, book + Vector3(s * 0.082, -0.032, 0), Vector3(0.165, 0.032, 0.21), 0.012, CORAL.darkened(0.15), Basis(Vector3.BACK, s * 0.10))
		Homely._soft(k, book + Vector3(s * 0.078, -0.012, 0), Vector3(0.148, 0.026, 0.19), 0.011, CREAM, Basis(Vector3.BACK, s * 0.10))
		for i in 4:
			k.rod(book + Vector3(s * 0.078 - 0.048, 0.007 + s * 0.0, -0.055 + i * 0.034), book + Vector3(s * 0.078 + 0.044, 0.007, -0.055 + i * 0.034), 0.0024, 0.0024, 4, Color("b79c86"))
	k.rod(book + Vector3(0, 0.0, 0.08), book + Vector3(0.012, -0.04, 0.145), 0.008, 0.006, 5, MINT.darkened(0.2))


## The warm light under the lamps while plates wait.
static func warmth() -> ArrayMesh:
	return _cached("warmth", func(k: MeshKit) -> void:
		for at: Vector3 in LAMPS:
			k.blob(at - Vector3.UP * 0.045, Vector3(0.062, 0.035, 0.062), MeshKit.glow(Color("ffb45e"), 0.85), 6, 12))


static func _icebox(k: MeshKit) -> void:
	icebox_box(k)
	icebox_lid(k)


## A lid like a bun, its seam and a copper handle.
static func icebox_lid(k: MeshKit) -> void:
	RoundLooks._loaf(k, Vector3(0, 0.90, 0), Vector3(1.24, 0.27, 0.84), Color("a9d5dc"))
	k.rod(Vector3(-0.58, 0.905, 0.40), Vector3(0.58, 0.905, 0.40), 0.018, 0.018, 8, COPPER)
	Homely._path(k, [Vector3(-0.15, 0.97, 0.42), Vector3(-0.09, 0.95, 0.475), Vector3(0.09, 0.95, 0.475), Vector3(0.15, 0.97, 0.42)], 0.024, COPPER)


static func icebox_box(k: MeshKit) -> void:
	for x: float in [-0.44, 0.44]:
		for z: float in [-0.26, 0.26]:
			k.blob(Vector3(x, 0.06, z), Vector3(0.095, 0.07, 0.095), COPPER.darkened(0.15), 6, 11)
	Homely._soft(k, Vector3(0, 0.50, 0), Vector3(1.18, 0.80, 0.76), 0.16, CREAM)
	Homely._soft(k, Vector3(0, 0.55, 0.355), Vector3(0.94, 0.56, 0.07), 0.034, Color("a9d5dc"))
	# A fish asleep on the front, under a wave of frost.
	var fish := Vector3(-0.04, 0.50, 0.402)
	k.blob(fish, Vector3(0.23, 0.115, 0.03), Color("6fa9c4"), 8, 16)
	k.blob(fish + Vector3(0.02, -0.03, 0.006), Vector3(0.17, 0.07, 0.03), CREAM, 7, 12)
	for s: float in [-1.0, 1.0]:
		k.blob(fish + Vector3(0.27, s * 0.05, 0), Vector3(0.085, 0.06, 0.022), Color("5c94b1"), 5, 10)
	Homely._path(k, [fish + Vector3(-0.15, 0.022, 0.03), fish + Vector3(-0.125, 0.008, 0.033), fish + Vector3(-0.10, 0.022, 0.03)], 0.007, Color("3a4a55"))
	for i in 9:
		var x := -0.50 + i * 0.125
		k.blob(Vector3(x, 0.855 - 0.025 * (i % 3), 0.39), Vector3(0.066, 0.05 + 0.022 * (i % 2), 0.03), Color("f4fcff"), 5, 9)


static func _lantern_post(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.06, 0), Vector3(0.21, 0.08, 0.21), BARK, 7, 16)
	k.rod(Vector3(0, 0.08, 0), Vector3(0, 1.86, 0), 0.048, 0.036, 11, WOOD)
	Homely._path(k, [Vector3(0, 1.80, 0), Vector3(0, 1.98, 0), Vector3(0.10, 2.06, 0), Vector3(0.22, 2.03, 0), Vector3(0.25, 1.93, 0)], 0.026, WOOD)
	for i in 3:
		k.rod(Vector3(0, 0.5 + i * 0.03, 0), Vector3(0, 0.52 + i * 0.03, 0), 0.056, 0.056, 11, CORAL)


## A round paper fish with ribs and a light in its belly.
static func _lantern_fish(k: MeshKit) -> void:
	var at := Vector3(0.25, 1.58, 0)
	k.rod(Vector3(0.25, 1.94, 0), at + Vector3.UP * 0.17, 0.007, 0.007, 5, CREAM)
	var paper := MeshKit.glow(Color("ffcf8a"), 0.62)
	k.blob(at, Vector3(0.235, 0.18, 0.15), paper, 9, 18)
	for i in 5:
		var x := -0.14 + i * 0.07
		var r := sqrt(maxf(0.0, 1.0 - (x / 0.235) ** 2))
		Homely._hoop(k, at + Vector3(x, 0, 0), 0.17 * r, 0.006, CORAL, Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(Vector3(1.05, 1, 0.88)), 18)
	for s: float in [-1.0, 1.0]:
		k.blob(at + Vector3(0.27, s * 0.055, 0), Vector3(0.095, 0.06, 0.022), MeshKit.glow(CORAL, 0.3), 5, 10)
		k.blob(at + Vector3(-0.15, 0.045, s * 0.105), Vector3(0.024, 0.026, 0.015), Color("3a2f3a"), 5, 9)
		k.blob(at + Vector3(0.0, -0.03, s * 0.15), Vector3(0.07, 0.04, 0.016), MeshKit.glow(CORAL, 0.3), 5, 9)
	k.rod(at - Vector3.UP * 0.18, at - Vector3.UP * 0.27, 0.010, 0.022, 7, CORAL)


static func _tank(k: MeshKit) -> void:
	for x: float in [-0.66, 0.66]:
		for z: float in [-0.32, 0.32]:
			k.blob(Vector3(x, 0.055, z), Vector3(0.10, 0.07, 0.10), BARK, 6, 11)
	Homely._soft(k, Vector3(0, 0.42, 0), Vector3(1.66, 0.64, 0.92), 0.13, WOOD)
	for i in 2:
		Homely._soft(k, Vector3(-0.38 + i * 0.76, 0.42, 0.45), Vector3(0.66, 0.46, 0.06), 0.03, HONEY)
		scallop(k, Vector3(-0.38 + i * 0.76, 0.35, 0.49), 0.13, 0.017, SHELL)
	RoundLooks._board(k, Vector3(0, 0.77, 0), Vector3(1.72, 0.09, 1.0), 0.16, 0.036, COPPER)
	# Sand, a cave for the crab, weed, and two open shells with a pearl in each.
	RoundLooks._board(k, Vector3(0, 0.87, 0), Vector3(1.36, 0.13, 0.68), 0.13, 0.05, Color("f2dcb0"))
	for i in 5:
		k.blob(Vector3(-0.50 + i * 0.05, 0.98 + 0.05 * (2 - absi(i - 2)), -0.12), Vector3(0.09, 0.09, 0.12), Color("9c8f98").lightened(0.05 * (i % 3)), 5, 9)
	for i in 6:
		var x := 0.12 + 0.09 * i
		Homely._path(k, [Vector3(x, 0.92, -0.2), Vector3(x + 0.03 * sin(i * 2.0), 1.12, -0.21), Vector3(x - 0.02, 1.22 + 0.06 * (i % 3), -0.2)], 0.016, Color("6fae7c").lightened(0.06 * (i % 2)))
	for x: float in [-0.10, 0.44]:
		scallop(k, Vector3(x, 0.955, 0.10), 0.12, 0.018, SHELL, Basis(Vector3.RIGHT, -0.5))
		scallop(k, Vector3(x, 0.945, 0.12), 0.12, 0.018, CREAM, Basis(Vector3.RIGHT, 1.35))
		k.blob(Vector3(x, 0.985, 0.155), Vector3.ONE * 0.036, MeshKit.glow(Color("fff6ec"), 0.45), 7, 12)
	# A rim to hold on to.
	for z: float in [-0.40, 0.40]:
		k.rod(Vector3(-0.74, 1.70, z), Vector3(0.74, 1.70, z), 0.034, 0.034, 9, COPPER)
	for x: float in [-0.74, 0.74]:
		k.rod(Vector3(x, 1.70, -0.40), Vector3(x, 1.70, 0.40), 0.034, 0.034, 9, COPPER)
		for z: float in [-0.40, 0.40]:
			k.blob(Vector3(x, 1.70, z), Vector3.ONE * 0.05, COPPER.lightened(0.1), 6, 10)
			k.rod(Vector3(x, 0.80, z), Vector3(x, 1.70, z), 0.026, 0.026, 8, COPPER)


static func tank_glass() -> ArrayMesh:
	return _cached("tank_glass", func(k: MeshKit) -> void: Homely._soft(k, Vector3(0, 1.25, 0), Vector3(1.44, 0.86, 0.76), 0.10, Color("bfeef2")))


## Those who live in the pearl tank: 0 and 1 are snails, 2 the crab.
static func resident(n: int) -> ArrayMesh:
	return _cached("resident%d" % n, func(k: MeshKit) -> void:
		if n == 2:
			k.blob(Vector3(0, 0.045, 0), Vector3(0.085, 0.05, 0.062), CORAL, 6, 12, 0.0, null, CREAM)
			for s: float in [-1.0, 1.0]:
				k.blob(Vector3(s * 0.10, 0.055, 0.04), Vector3(0.036, 0.03, 0.026), CORAL.lightened(0.1), 5, 9)
				k.rod(Vector3(s * 0.03, 0.08, 0.035), Vector3(s * 0.035, 0.108, 0.045), 0.006, 0.006, 5, CORAL)
				k.blob(Vector3(s * 0.035, 0.112, 0.047), Vector3.ONE * 0.013, Color("3a2f3a"), 5, 8)
			return
		var body := Color("e5c08d") if n == 0 else Color("a7c98d")
		k.blob(Vector3(0, 0.022, 0.01), Vector3(0.036, 0.022, 0.085), body, 5, 11)
		k.blob(Vector3(0, 0.07, -0.015), Vector3(0.042, 0.055, 0.055), CORAL if n == 0 else Color("b48bc4"), 7, 12)
		k.blob(Vector3(0, 0.075, -0.018), Vector3(0.045, 0.03, 0.03), CREAM, 5, 10)
		for s: float in [-1.0, 1.0]:
			k.rod(Vector3(s * 0.014, 0.035, 0.08), Vector3(s * 0.022, 0.078, 0.10), 0.005, 0.004, 5, body)
			k.blob(Vector3(s * 0.022, 0.08, 0.10), Vector3.ONE * 0.009, Color("3a2f3a"), 4, 7))


# ------------------------------------------------------------------ things in the hand

static func _tray(k: MeshKit) -> void:
	KitchenLooks.profile(k, Vector3(0, -0.06, 0), [Vector2(0, 0), Vector2(0.42, 0.0), Vector2(0.50, 0.018), Vector2(0.52, 0.055), Vector2(0.495, 0.06), Vector2(0.46, 0.03), Vector2(0.001, 0.024)], COPPER, 0.78, 28)
	for s: float in [-1.0, 1.0]:
		Homely._path(k, [Vector3(s * 0.48, 0.0, -0.12), Vector3(s * 0.57, 0.035, -0.07), Vector3(s * 0.57, 0.035, 0.07), Vector3(s * 0.48, 0.0, 0.12)], 0.022, GOLD)
	scallop(k, Vector3(0, -0.030, 0.12), 0.20, 0.010, COPPER.lightened(0.16), Basis(Vector3.RIGHT, -PI * 0.5))


static func tray() -> ArrayMesh:
	return _cached("tray", _tray)


static func _cloth(k: MeshKit) -> void:
	for i in 3:
		Homely._soft(k, Vector3(0.02 * i, -0.10 + i * 0.075, 0), Vector3(0.66 - i * 0.05, 0.08, 0.46 - i * 0.04), 0.036, CREAM if i % 2 == 0 else Color("e8a08f"), Basis(Vector3.UP, 0.1 * i))
	for i in 4:
		k.rod(Vector3(-0.22 + i * 0.15, 0.088, -0.18), Vector3(-0.20 + i * 0.15, 0.088, 0.18), 0.011, 0.011, 6, CORAL)


static func cloth() -> ArrayMesh:
	return _cached("cloth", _cloth)


static func _hand_bell(k: MeshKit, at: Vector3, size: float) -> void:
	KitchenLooks.profile(k, at, [Vector2(0.30 * size, -0.16 * size), Vector2(0.27 * size, -0.10 * size), Vector2(0.20 * size, 0.06 * size), Vector2(0.13 * size, 0.17 * size), Vector2(0.001, 0.20 * size)], GOLD, 1.0, 20)
	Homely._hoop(k, at - Vector3.UP * 0.15 * size, 0.29 * size, 0.022 * size, GOLD.darkened(0.12), Basis.IDENTITY, 22)
	k.blob(at - Vector3.UP * 0.17 * size, Vector3.ONE * 0.06 * size, BARK, 6, 10)
	k.rod(at + Vector3.UP * 0.18 * size, at + Vector3.UP * 0.46 * size, 0.045 * size, 0.055 * size, 10, WOOD)
	k.blob(at + Vector3.UP * 0.48 * size, Vector3.ONE * 0.068 * size, HONEY, 6, 11)


static func hand_bell() -> ArrayMesh:
	return _cached("hand_bell", func(k: MeshKit) -> void: _hand_bell(k, Vector3.ZERO, 0.42))


static func hand_pan() -> ArrayMesh:
	return _cached("hand_pan", func(k: MeshKit) -> void:
		KitchenLooks.profile(k, Vector3(0, 0, -0.16), [Vector2(0, 0), Vector2(0.12, 0.0), Vector2(0.15, 0.018), Vector2(0.163, 0.05), Vector2(0.15, 0.05), Vector2(0.13, 0.016), Vector2(0.001, 0.012)], KitchenLooks.IRON, 1.0, 20)
		k.rod(Vector3(0, 0.035, -0.01), Vector3(0, 0.06, 0.17), 0.018, 0.022, 8, WOOD))


# ------------------------------------------------------------------ plates, bubbles, cards

static func plate(soup: bool) -> ArrayMesh:
	return _cached("plate%s" % soup, func(k: MeshKit) -> void: DishLooks._plate(k, soup, DishLooks.RIM))


## Just the food, for a plate that gets emptier.
static func food(item_id: String) -> ArrayMesh:
	OwnDish.learn(item_id)
	var dish: String = Items.LIST.get(item_id, {}).get("dish", "")
	if dish.begins_with(OwnDish.MARK):
		return OwnDishLooks.food(dish)
	if dish.begins_with(ElectricFood.WAFFLE + ":"):
		return ElectricFoodLooks.food(dish)
	if not Cookbook.DISHES.has(dish):
		return null
	return _cached("food:" + dish, func(k: MeshKit) -> void:
		var row: Array = Cookbook.DISHES[dish]
		var main := Color(row[5])
		var soup: bool = row[1] == "pot"
		if soup:
			k.blob(Vector3(0, 0.123, 0), Vector3(0.36, 0.038, 0.36), main, 6, 24)
		DishLooks._serve(k, row[4], main, Color(row[6]), 0.151 if soup else 0.077))


static func soup(item_id: String) -> bool:
	OwnDish.learn(item_id)
	var dish: String = Items.LIST.get(item_id, {}).get("dish", "")
	return not Cookbook.row(dish).is_empty() and Cookbook.row(dish)[1] == "pot" or float(Items.LIST.get(item_id, {}).get("drink", 0)) > 12.0


static func crumbs() -> ArrayMesh:
	return _cached("crumbs", func(k: MeshKit) -> void:
		DishLooks._plate(k, false, DishLooks.RIM)
		for i in 9:
			var a := i * 2.4
			k.blob(Vector3(cos(a), 0, sin(a)) * (0.08 + 0.022 * i) + Vector3.UP * 0.062, Vector3(0.018, 0.010, 0.014), HONEY.darkened(0.05 * (i % 3)), 4, 6)
		k.rod(Vector3(-0.22, 0.10, 0.14), Vector3(0.26, 0.085, -0.10), 0.014, 0.010, 7, GOLD)
		k.blob(Vector3(0.29, 0.09, -0.115), Vector3(0.062, 0.018, 0.040), GOLD, 5, 9))


static func coin() -> ArrayMesh:
	return _cached("coin", func(k: MeshKit) -> void:
		k.rod(Vector3(0, 0.001, 0), Vector3(0, 0.015, 0), 0.052, 0.050, 16, GOLD)
		k.rod(Vector3(0, 0.015, 0), Vector3(0, 0.0175, 0), 0.036, 0.034, 14, GOLD.lightened(0.24)))


static func parcel() -> ArrayMesh:
	return _cached("parcel", func(k: MeshKit) -> void:
		Homely._soft(k, Vector3(0, 0.055, 0), Vector3(0.17, 0.11, 0.14), 0.026, Color("e9c48f"))
		Homely._soft(k, Vector3(0, 0.056, 0), Vector3(0.030, 0.116, 0.146), 0.010, CORAL)
		Homely._soft(k, Vector3(0, 0.056, 0), Vector3(0.176, 0.116, 0.028), 0.010, CORAL)
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(s * 0.034, 0.128, 0), Vector3(0.034, 0.018, 0.022), CORAL.lightened(0.12), 5, 9, 0.0))


## The order bubble, facing +Z, its tail pointing down.
static func bubble() -> ArrayMesh:
	return _cached("bubble", func(k: MeshKit) -> void:
		var rim := MeshKit.glow(Color("6b5560"), 0.35)
		var paper := MeshKit.glow(Color("8cc4c4"), 0.12)      # cream plates stand out on it
		k.blob(Vector3(0, 0, -0.012), Vector3(0.262, 0.236, 0.014), rim, 5, 28)
		k.blob(Vector3(0, 0, 0.0), Vector3(0.243, 0.217, 0.014), paper, 5, 28)
		k.tri_out(Vector3(-0.072, -0.196, 0.0), Vector3(0.072, -0.196, 0.0), Vector3(0.0, -0.312, 0.0), rim, Vector3(0, -0.2, -1))
		k.tri_out(Vector3(-0.050, -0.190, 0.008), Vector3(0.050, -0.190, 0.008), Vector3(0.0, -0.278, 0.008), paper, Vector3(0, -0.2, -1)))


static func heart(col: Color) -> ArrayMesh:
	var key := "heart" + col.to_html()
	if not _mesh.has(key):
		var soft := Soft.new()
		soft.heart(Vector3.ZERO, 0.075, MeshKit.glow(col, 0.4))
		soft.heart(Vector3(0, 0, 0.004), 0.075, MeshKit.glow(col, 0.4), Basis(Vector3.UP, PI))
		_mesh[key] = soft.commit()
	return _mesh[key]


## The little menu that stands on every table.
static func table_card() -> ArrayMesh:
	return _cached("table_card", func(k: MeshKit) -> void:
		for s: float in [-1.0, 1.0]:
			Homely._soft(k, Vector3(0, 0.058, s * 0.022), Vector3(0.12, 0.13, 0.008), 0.0036, CREAM, Basis(Vector3.RIGHT, -s * 0.34))
			scallop(k, Vector3(0, 0.066, s * 0.030), 0.030, 0.004, CORAL, Basis(Vector3.RIGHT, -s * 0.34) * Basis(Vector3.UP, 0.0 if s > 0.0 else PI))
			for i in 2:
				k.rod(Vector3(-0.034, 0.047 - i * 0.017, s * (0.036 + i * 0.006)), Vector3(0.034, 0.047 - i * 0.017, s * (0.036 + i * 0.006)), 0.0024, 0.0024, 4, Color("b79c86")))


## A cord over the stove for the order cards, and one card.
static func order_line(half: float) -> ArrayMesh:
	return _cached("order_line%.2f" % half, func(k: MeshKit) -> void:
		for x: float in [-half, half]:
			k.rod(Vector3(x, 0.92, -0.52), Vector3(x, 1.88, -0.52), 0.026, 0.021, 9, COPPER)
			k.blob(Vector3(x, 1.90, -0.52), Vector3.ONE * 0.036, GOLD, 6, 10)
		var cord: Array[Vector3] = []
		for i in 13:
			var t := i / 12.0
			cord.append(Vector3(lerpf(-half, half, t), 1.86 - sin(PI * t) * 0.05, -0.52))
		Homely._path(k, cord, 0.008, BARK))


static func order_card(claimed: bool) -> ArrayMesh:
	return _cached("order_card%s" % claimed, func(k: MeshKit) -> void:
		RoundLooks._board(k, Vector3(0, -0.17, 0), Vector3(0.36, 0.014, 0.34), 0.045, 0.005, Color("fff3dc") if not claimed else Color("d8efd9"), Basis(Vector3.RIGHT, PI * 0.5))
		k.rod(Vector3(0, 0.025, 0.012), Vector3(0, -0.045, 0.014), 0.017, 0.013, 7, CORAL if not claimed else MINT))


## A bigger boat for a party: a wide hull with a striped roof, and room for four.
static func party_boat() -> ArrayMesh:
	return _cached("party_boat", func(k: MeshKit) -> void:
		var small := MeshKit.new()
		NeighbourLooks._boat(small)
		for i in small.verts.size():
			var tint: Color = small.cols[i]
			k.verts.append(small.verts[i] * Vector3(1.32, 1.12, 1.62))
			k.norms.append(small.norms[i])
			k.cols.append(MINT.darkened(0.12) if tint.is_equal_approx(NeighbourLooks.RED) else tint)
		for z: float in [-1.0, 1.05]:
			for x: float in [-0.86, 0.86]:
				k.rod(Vector3(x, 0.55, z), Vector3(x * 0.9, 1.95, z), 0.034, 0.030, 8, HONEY)
		for i in 8:
			var a0 := PI * i / 8.0
			var a1 := PI * (i + 1) / 8.0
			for j in 6:
				var z0 := -1.25 + j * 0.425
				var col := CREAM if j % 2 == 0 else CORAL
				var p := func(a: float, z: float) -> Vector3: return Vector3(cos(a) * 0.98, 1.88 + sin(a) * 0.30, z)
				k.quad_out(p.call(a0, z0), p.call(a1, z0), p.call(a1, z0 + 0.425), p.call(a0, z0 + 0.425), col, Vector3(0, 1.0, z0))
				k.quad_out(p.call(a0, z0) - Vector3.UP * 0.02, p.call(a0, z0 + 0.425) - Vector3.UP * 0.02, p.call(a1, z0 + 0.425) - Vector3.UP * 0.02, p.call(a1, z0) - Vector3.UP * 0.02, col.darkened(0.12), Vector3(0, 4.0, z0))
		k.blob(Vector3(0, 1.72, -1.05), Vector3(0.10, 0.12, 0.10), MeshKit.glow(Color("ffcf87"), 0.8), 7, 12)
		k.rod(Vector3(0, 1.84, -1.05), Vector3(0, 2.0, -1.05), 0.010, 0.010, 5, BARK)
		scallop(k, Vector3(0, 0.62, -2.36), 0.22, 0.035, GOLD))


const BOAT_SEATS: Array[Vector3] = [Vector3(-0.42, 0.42, -0.55), Vector3(0.42, 0.42, -0.55), Vector3(-0.42, 0.42, 0.62), Vector3(0.42, 0.42, 0.62)]


# ------------------------------------------------------------------ in the world

static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	if p.kind in LivelyData.KINDS:
		base.world.cafe.lively.furnish(p, root, body)
		return
	match p.kind:
		CafeBelt.KIND, CafeBelt.LONG:
			CafeBeltLooks.furnish(base, p, root, body)
		CafeData.SIGN:
			base._mesh(root, Pieces.plain("cafe_sign_body"))
			base._block(body, Vector3(-0.52, 0.95, 0), Vector3(0.16, 1.9, 0.16))
			base._block(body, SIGN_FACE - Vector3(0, 0, 0.085), Vector3(1.1, 0.62, 0.14))
			base._block(body, PADDLE, Vector3(0.62, 0.26, 0.10))
		CafeData.BOARD:
			base._mesh(root, Pieces.plain(p.kind))
			base._block(body, Vector3(0, 0.83, 0.05), Vector3(1.16, 1.60, 0.14), Basis(Vector3.RIGHT, LEAN))
			base._block(body, Vector3(0, 0.3, -0.2), Vector3(0.9, 0.6, 0.12))
		CafeData.PASS:
			base._mesh(root, Pieces.plain(p.kind))
			base._block(body, Vector3(0, CafePass.TOP * 0.5, 0), Vector3(2.2, CafePass.TOP, 0.86))
			base._block(body, CafePass.TILL - Vector3.UP * 0.04, Vector3(0.40, 0.28, 0.36))
			base._block(body, CafePass.BELL - Vector3.UP * 0.02, Vector3(0.18, 0.16, 0.18))
			base._block(body, Vector3(-0.2, 1.56, 0.03), Vector3(1.4, 0.07, 0.07))
		CafeData.ICEBOX:
			base._mesh(root, Pieces.plain(p.kind))
			base._block(body, Vector3(0, 0.58, 0), Vector3(1.2, 1.14, 0.80))
		CafeData.LANTERN:
			base._mesh(root, Pieces.plain("cafe_lantern_post"))
			base._wind_mesh(p, base._mesh(root, Pieces.plain("cafe_lantern_fish"), Scenery.moving(Scenery.Motion.HANG, 1.93)))
			base._block(body, Vector3(0, 1.0, 0), Vector3(0.18, 2.0, 0.18))
		StockData.BOARD:
			StockLooks.furnish(base, p, root, body)
		CafeData.TANK:
			base._mesh(root, Pieces.plain(p.kind))
			var glass := base._mesh(root, tank_glass(), base._tank_glass)
			glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			base._block(body, Vector3(0, 0.86, 0), Vector3(1.66, 1.72, 0.96))
