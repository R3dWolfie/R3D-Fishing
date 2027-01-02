class_name Homely
## House and garden pieces, with shared meshes and world-time motion.

const NEW := [
	"round_window", "glass_wall", "half_wall", "gate", "glass_floor", "skylight", "ramp",
	"fireplace", "sofa", "hammock", "porch_swing", "tall_clock", "kitchen", "wall_lantern",
	"wall_shelf", "curtains", "wind_chime", "parasol", "deck_chair", "hot_tub", "bird_house",
	"rose_trellis", "garden_light", "stepping_stones", "frog_pond",
]
const WIND := ["curtains", "wall_lantern", "wind_chime", "rose_trellis", "parasol", "hammock", "porch_swing"]
const OAK := Color("ab694a")
const HONEY := Color("d9a36d")
const BARK := Color("65423b")
const BRASS := Color("dfa654")
const CREAM := Color("f4ddad")
const MILK := Color("fff0d1")
const CLAY := Color("bd594f")
const BLUSH := Color("e89478")
const TEAL := Color("4a9991")
const MINT := Color("98c4a2")
const LEAF := Color("638b53")
const SLATE := Color("91868c")
const PANE := Color("9ed7d6")
const INK := Color("463137")
const GATE_HINGE := -1.16
const GATE_ANGLE := 1.62
const GATE_TIME := 0.36
const SWING_PIVOT := 2.11
const HAMMOCK_PIVOT := 1.27
const FACE := Vector3(0, 1.67, 0.213)
const WATER := 0.68
const SEAT_IN := {"sofa": 0.02, "hammock": 0.04, "porch_swing": 0.06, "deck_chair": 0.01, "hot_tub": 0.32, CosyCorner.CHAIR: 0.09, CosyCorner.NEST: 0.16, GrandData.SOFA: 0.0, GrandData.PIANO: -1.02, FairData.WHEEL: 0.0}
const SEAT_EXIT := {"sofa": 0.98, "hammock": 0.88, "porch_swing": 1.0, "deck_chair": 1.17, "hot_tub": 1.63, CosyCorner.CHAIR: 1.02, CosyCorner.NEST: 1.16, GrandData.SOFA: 0.98, GrandData.PIANO: -1.72}
const STONE_STEPS: Array[Vector3] = [Vector3(-0.13, 0.03, -0.92), Vector3(0.12, 0.035, 0), Vector3(-0.1, 0.03, 0.91)]
const HOT_COL := Color("67b9b3")
const POND_COL := Color("528d85")

enum Move { STILL, FIRE, SWING, HAMMOCK, HOUR, MINUTE, PENDULUM, BIRD, FROG, BUBBLES, STEAM, GLOW, WATER }

static var _cache := {}
static var _motion: ShaderMaterial
static var _mist: ShaderMaterial
static var _glass: ShaderMaterial
static var _sounds := {}
static var _nature_played := -1000.0
static var _capsule: CapsuleShape3D


## Short bevels keep a broad top without sharp corners.
static func _soft(k: MeshKit, at: Vector3, size: Vector3, bevel: float, col: Color, turn := Basis.IDENTITY) -> void:
	var half := size * 0.5
	var cut := minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.98)
	var loops: Array[PackedVector3Array] = []
	for i in 4:
		var h: float = [-half.y, -half.y + cut, half.y - cut, half.y][i]
		var rim := cut * 0.45 if i in [0, 3] else cut
		var loop := PackedVector3Array()
		for j in 4:
			var angle := TAU * j / 4.0
			var sx := signf(cos(angle + PI / 4.0))
			var sz := signf(sin(angle + PI / 4.0))
			for n in 3:
				var a := angle + n * PI / 4.0
				var p := Vector3(sx * (half.x - cut) + cos(a) * rim, h, sz * (half.z - cut) + sin(a) * rim)
				loop.append(at + turn * p)
		loops.append(loop)
	for i in 3:
		var shade: Color = [col.darkened(0.12), col, col.lightened(0.06)][i]
		for j in 12:
			var n := (j + 1) % 12
			k.quad_out(loops[i][j], loops[i][n], loops[i + 1][n], loops[i + 1][j], shade, at)
	for j in 12:
		var n := (j + 1) % 12
		for i: int in [0, 3]:
			var cap := at + turn.y * half.y * (-1.0 if i == 0 else 1.0)
			k.tri_out(cap, loops[i][j], loops[i][n], col, at)


static func _cushion(k: MeshKit, at: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in 9:
		var tilt := PI * i / 8.0
		var row := PackedVector3Array()
		for j in 16:
			var angle := TAU * j / 16.0
			var point := Vector3(sin(tilt) * cos(angle), cos(tilt), sin(tilt) * sin(angle))
			var plush := Vector3(signf(point.x) * pow(absf(point.x), 0.49), signf(point.y) * pow(absf(point.y), 0.63),
				signf(point.z) * pow(absf(point.z), 0.51))
			row.append(at + turn * (plush * size * 0.5))
		rings.append(row)
	for i in 8:
		var shade := color.lerp(color.darkened(0.2), float(i) / 10.0)
		for j in 16:
			var n := (j + 1) % 16
			k.quad_out(rings[i][j], rings[i][n], rings[i + 1][n], rings[i + 1][j], shade, at)


static func _hoop(k: MeshKit, at: Vector3, rad: float, tube: float, col: Color, turn := Basis.IDENTITY, steps := 20) -> void:
	for i in steps:
		var a := TAU * i / steps
		var b := TAU * (i + 1) / steps
		for j in 6:
			var u := TAU * j / 6.0
			var v := TAU * (j + 1) / 6.0
			var rim := rad + tube * cos(u)
			var next := rad + tube * cos(v)
			var p := Vector3(cos(a) * rim, sin(u) * tube, sin(a) * rim)
			var q := Vector3(cos(b) * rim, p.y, sin(b) * rim)
			var r := Vector3(cos(b) * next, sin(v) * tube, sin(b) * next)
			var s := Vector3(cos(a) * next, r.y, sin(a) * next)
			var mid := Vector3(cos((a + b) * 0.5) * rad, 0, sin((a + b) * 0.5) * rad)
			k.quad_out(at + turn * p, at + turn * q, at + turn * r, at + turn * s, col, at + turn * mid)


static func _path(k: MeshKit, points: Array[Vector3], radius: float, col: Color) -> void:
	for i in points.size() - 1:
		k.rod(points[i], points[i + 1], radius, radius, 7, col, false)
		if i > 0:
			k.blob(points[i], Vector3.ONE * radius, col, 3, 7)


static func _post(k: MeshKit, at: Vector3, h: float, r: float, col := OAK) -> void:
	k.rod(at + Vector3.UP * 0.025, at + Vector3.UP * (h - r), r, r * 0.78, 9, col)
	k.blob(at + Vector3.UP * (h - r), Vector3(r * 0.8, r, r * 0.8), col.lightened(0.1), 5, 9)
	_soft(k, at + Vector3.UP * 0.055, Vector3(r * 2.85, 0.11, r * 2.85), 0.043, col.darkened(0.17))


static func _pin(k: MeshKit, at: Vector3, r := 0.025, col := BRASS) -> void:
	k.blob(at, Vector3.ONE * r, col, 4, 7)


static func _porthole(k: MeshKit) -> void:
	var at := Vector3(0, 1.36, 0)
	var turn := Basis(Vector3.RIGHT, PI * 0.5)
	var levels: Array[float] = [-1.36, -0.88, -0.81, -0.72, -0.58, -0.43, -0.24, 0.0, 0.24, 0.43, 0.58, 0.72, 0.81, 0.88, 1.14]
	for i in levels.size() - 1:
		var low := levels[i]
		var high := levels[i + 1]
		var left := sqrt(maxf(0.0, 0.88 * 0.88 - low * low))
		var right := sqrt(maxf(0.0, 0.88 * 0.88 - high * high))
		var shade: Color = [HONEY, OAK.lightened(0.14), HONEY.darkened(0.045)][posmod(floori((low + high + 2.67) * 1.3), 3)]
		for z: float in [-0.073, 0.073]:
			var face := at + Vector3.BACK * z
			for side: float in [-1.0, 1.0]:
				k.quad_out(face + Vector3(side * left, low, 0), face + Vector3(side * 1.5, low, 0),
					face + Vector3(side * 1.5, high, 0), face + Vector3(side * right, high, 0), shade, at)
	for z: float in [-0.096, 0.096]:
		_hoop(k, at + Vector3.BACK * z, 0.9, 0.086, BARK, turn, 24)
		_hoop(k, at + Vector3.BACK * (z * 1.49), 0.903, 0.056, BRASS, turn, 24)
		_hoop(k, at + Vector3.BACK * (z * 1.64), 0.822, 0.026, CREAM.darkened(0.08), turn, 24)
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			_pin(k, at + Vector3(cos(a) * 0.904, sin(a) * 0.904, z * 1.98), 0.028, MILK)
	for x: float in [-1.44, 1.44]:
		_soft(k, Vector3(x, 1.245, 0), Vector3(0.12, 2.49, 0.22), 0.043, BARK)
	for y: float in [0.055, 2.445]:
		_soft(k, Vector3(0, y, 0), Vector3(2.9, 0.11, 0.21), 0.043, HONEY)


static func _gate_leaf(k: MeshKit, shift := 0.0) -> void:
	for i in 7:
		var x := shift + 0.15 + i * 0.325
		var h := 0.81 + 0.13 * sin(i * PI / 6.0)
		_soft(k, Vector3(x, h * 0.5, 0), Vector3(0.195, h, 0.085), 0.04, Workshop.CREAM)
		k.blob(Vector3(x, h - 0.021, 0), Vector3(0.089, 0.073, 0.042), Workshop.CREAM, 4, 8)
		for y: float in [0.28, 0.64]:
			_pin(k, Vector3(x, y, 0.05), 0.021, HONEY)
	for y: float in [0.28, 0.64]:
		_soft(k, Vector3(shift + 1.12, y, -0.062), Vector3(2.23, 0.095, 0.07), 0.024, Workshop.CREAM.darkened(0.16))
	k.rod(Vector3(shift + 0.15, 0.28, -0.09), Vector3(shift + 2.11, 0.63, -0.09), 0.038, 0.038, 6, HONEY)
	_pin(k, Vector3(shift + 2.12, 0.68, 0.084), 0.053)


static func _ramp(k: MeshKit, long: bool) -> void:
	var from := -0.5 if long else 0.0
	var mid := (from + 1.0) * 0.5
	var rise := Pieces.LEVEL
	var run := Pieces.STAIR_RUN
	var length := (1.0 - from) * Vector2(rise, run).length()
	var turn := Basis(Vector3.RIGHT, atan2(rise, run))
	var at := Vector3(0, mid * rise, run * (1.0 - mid) - 1.5)
	for i in 7:
		var x := (i - 3) * 0.322
		_soft(k, at + turn * Vector3(x, -0.057, 0), Vector3(0.319, 0.114, length), 0.032, [HONEY, OAK.lightened(0.13), CREAM.darkened(0.12)][i % 3], turn)
		for t: float in [-0.46, 0.46]:
			_pin(k, at + turn * Vector3(x, 0.002, t * length), 0.021, BARK)
	for x: float in [-1.155, 1.155]:
		_soft(k, at + turn * Vector3(x, -0.079, 0), Vector3(0.12, 0.21, length), 0.048, OAK, turn)
		for t: float in [-0.31, 0.08, 0.43]:
			_pin(k, at + turn * Vector3(x, 0.026, t * length), 0.033)


static func _skylight(k: MeshKit, mask: int, glass: bool) -> void:
	var ring := Pieces.roof_ring(mask)
	var peak := Vector3.UP * Pieces.ROOF_RISE
	for i in 8:
		var a := ring[i]
		var b := ring[(i + 1) % 8]
		if glass:
			k.tri_out(peak - Vector3.UP * 0.02, a, b, PANE.lightened(0.045 * (i % 2)), Vector3.DOWN * 4.0)
		else:
			var offset := Vector3.DOWN * 0.045
			k.rod(a + offset, b + offset, 0.062, 0.062, 7, OAK)
			k.rod(peak + offset, a + offset, 0.049, 0.049, 7, HONEY)
			_pin(k, a + offset, 0.067, BRASS)
	if not glass:
		_pin(k, peak, 0.105)


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		"round_window":
			_porthole(k)
		"glass_wall":
			for x: float in [-1.44, 0.0, 1.44]:
				_soft(k, Vector3(x, 1.25, 0), Vector3(0.11, 2.5, 0.17), 0.035, HONEY)
				for y: float in [0.17, 2.32]:
					for z: float in [-0.094, 0.094]:
						_pin(k, Vector3(x, y, z), 0.029)
			for y: float in [0.075, 2.425]:
				_soft(k, Vector3(0, y, 0), Vector3(3.0, 0.15, 0.2), 0.041, OAK)
			_soft(k, Vector3(0, 1.97, 0), Vector3(2.88, 0.056, 0.092), 0.022, OAK)
		"half_wall":
			for i in 10:
				var x := (i - 4.5) * 0.298
				_soft(k, Vector3(x, 0.48, 0), Vector3(0.305, 0.96, 0.32), 0.054, [HONEY, OAK.lightened(0.1), HONEY.darkened(0.1)][i % 3])
			for y: float in [0.108, 0.98]:
				_soft(k, Vector3(0, y, 0), Vector3(3.0, 0.16, 0.58 if y > 0.5 else 0.41), 0.056, OAK if y < 0.5 else CREAM.darkened(0.12))
			for x: float in [-1.32, 1.32]:
				for z: float in [-0.18, 0.18]:
					_pin(k, Vector3(x, 0.88, z))
		"gate":
			for x: float in [-1.34, 1.34]:
				_post(k, Vector3(x, 0, 0), 1.04, 0.106, Workshop.CREAM)
				for y: float in [0.28, 0.64]:
					_pin(k, Vector3(x * 0.94, y, 0.083), 0.042, BRASS)
		"glass_floor":
			for s: float in [-1.0, 1.0]:
				_soft(k, Vector3(s * 1.39, -0.069, 0), Vector3(0.22, 0.138, 3.0), 0.021, HONEY)
				_soft(k, Vector3(0, -0.069, s * 1.39), Vector3(2.56, 0.138, 0.22), 0.021, OAK)
				_soft(k, Vector3(s * 0.65, -0.052, 0), Vector3(0.08, 0.104, 2.58), 0.019, BRASS)
			_soft(k, Vector3(0, -0.052, 0), Vector3(2.58, 0.104, 0.076), 0.021, BRASS)
			for x: float in [-1.39, 1.39]:
				for z: float in [-1.39, 1.39]:
					_pin(k, Vector3(x, -0.009, z), 0.044, BRASS)
		"skylight":
			_skylight(k, 0, false)
		"ramp", "ramp_long":
			_ramp(k, kind == "ramp_long")
		"fireplace":
			_fireplace(k)
		"sofa":
			_sofa(k)
		"hammock", "porch_swing":
			_seat_frame(k, kind)
		"tall_clock":
			_clock_case(k)
		"kitchen":
			_kitchen(k)
		"wall_lantern":
			_lantern_mount(k)
		"wall_shelf":
			_shelf(k)
		"curtains":
			k.rod(Vector3(-1.17, 2.13, 0), Vector3(1.17, 2.13, 0), 0.036, 0.036, 9, OAK)
			for x: float in [-1.19, 1.19]:
				_pin(k, Vector3(x, 2.13, 0), 0.062, BRASS)
		"wind_chime":
			_chime_post(k)
		"parasol":
			_post(k, Vector3.ZERO, 2.18, 0.058, HONEY)
			_soft(k, Vector3(0, 0.064, 0), Vector3(0.52, 0.128, 0.52), 0.06, SLATE)
		"deck_chair":
			_deck_chair(k)
		"hot_tub":
			_tub(k)
		"bird_house":
			_bird_house(k)
		"rose_trellis":
			_trellis(k)
		"garden_light":
			_mushroom(k)
		"stepping_stones":
			_steps(k)
		"frog_pond":
			_pond(k)
		_:
			return false
	return true


static func _fireplace(k: MeshKit) -> void:
	_soft(k, Vector3(0, 0.108, 0.045), Vector3(1.72, 0.216, 1.02), 0.093, SLATE)
	_soft(k, Vector3(0, 0.2, -0.01), Vector3(1.61, 0.11, 0.84), 0.05, Color("a8948e"))
	_soft(k, Vector3(0, 0.63, -0.335), Vector3(1.36, 0.9, 0.27), 0.11, Color("77666a"))
	_soft(k, Vector3(0, 0.61, -0.19), Vector3(1.06, 0.72, 0.12), 0.06, INK)
	for s: float in [-1.0, 1.0]:
		for row in 3:
			var y := 0.28 + row * 0.223
			for j in 3:
				var at := Vector3(s * (0.646 + 0.036 * sin(j * 3.7 + row)), y, -0.304 + j * 0.26)
				k.blob(at, Vector3(0.198, 0.139, 0.184), SLATE.lerp(Color("b8a09b"), (j + row) % 4 / 3.0), 5, 9)
	for i in 9:
		var a := PI * i / 8.0
		var at := Vector3(cos(a) * 0.621, 0.67 + sin(a) * 0.536, 0.243)
		k.blob(at, Vector3(0.168, 0.158, 0.20), SLATE.lerp(Color("c4ada1"), (i % 3) / 2.0), 5, 9)
	_soft(k, Vector3(0, 1.18, -0.103), Vector3(1.69, 0.16, 0.853), 0.066, HONEY)
	_soft(k, Vector3(0, 1.34, -0.16), Vector3(1.24, 0.22, 0.59), 0.095, Color("a5908a"))
	for j in 4:
		var y := 1.48 + j * 0.217
		var width := 0.99 - j * 0.145
		_soft(k, Vector3(0, y, -0.21), Vector3(width, 0.24, 0.53 - j * 0.03), 0.098, SLATE.lightened(0.09 + 0.018 * (j % 2)))
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(s * width * 0.233, y - 0.013, 0.015 - j * 0.016), Vector3(width * 0.251, 0.103, 0.064), Color("baa8a1").darkened(0.07 * (j % 2)), 4, 8)
	_soft(k, Vector3(0, 2.32, -0.21), Vector3(0.59, 0.13, 0.52), 0.06, SLATE)
	_soft(k, Vector3(0, 2.385, -0.21), Vector3(0.40, 0.034, 0.34), 0.015, INK)
	for i in 3:
		var a := i * 2.1
		var axis := Vector3(cos(a), 0.1, sin(a)) * 0.24
		var at := Vector3(0, 0.25 + i * 0.031, 0.15)
		k.rod(at - axis, at + axis, 0.057, 0.052, 7, BARK)
		_pin(k, at + axis, 0.049, CLAY)
	for x: float in [-0.36, 0.36]:
		k.rod(Vector3(x, 0.24, 0.42), Vector3(x * 0.95, 0.45, 0.42), 0.022, 0.016, 6, INK)
	k.rod(Vector3(-0.42, 0.41, 0.42), Vector3(0.42, 0.41, 0.42), 0.021, 0.021, 8, INK)


static func _sofa(k: MeshKit) -> void:
	for x: float in [-0.82, 0.82]:
		for z: float in [-0.31, 0.31]:
			k.rod(Vector3(x * 1.05, 0, z * 1.12), Vector3(x, 0.19, z), 0.062, 0.089, 8, BARK)
	_soft(k, Vector3(0, 0.276, 0), Vector3(2.01, 0.285, 0.94), 0.132, TEAL.darkened(0.18))
	# The back is two plump hills with a dip between them, not a board.
	for s: float in [-1.0, 1.0]:
		_cushion(k, Vector3(s * 0.485, 0.69, -0.345), Vector3(1.05, 0.86, 0.33), TEAL)
	for s: float in [-1.0, 1.0]:
		var x := s * 0.438
		_cushion(k, Vector3(x, 0.431, 0.084), Vector3(0.865, 0.182, 0.783), TEAL.lightened(0.29))
		_cushion(k, Vector3(x, 0.764, -0.23), Vector3(0.84, 0.59, 0.247), TEAL.lightened(0.31), Basis(Vector3.RIGHT, -0.095))
		for j in 2:
			_pin(k, Vector3(x - 0.17 + j * 0.34, 0.77, -0.103), 0.028, TEAL.darkened(0.13))
		_cushion(k, Vector3(s * 0.925, 0.51, 0.018), Vector3(0.25, 0.50, 0.92), TEAL)
		k.blob(Vector3(s * 0.93, 0.692, 0.03), Vector3(0.128, 0.10, 0.445), TEAL.lightened(0.1), 9, 16)
	_cushion(k, Vector3(-0.62, 0.72, -0.04), Vector3(0.405, 0.409, 0.185), CLAY.lightened(0.13), Basis(Vector3.BACK, -0.27) * Basis(Vector3.RIGHT, -0.24))
	_cushion(k, Vector3(0.64, 0.674, 0.005), Vector3(0.34, 0.34, 0.185), CREAM, Basis(Vector3.BACK, 0.31))
	_pin(k, Vector3(0.64, 0.68, 0.094), 0.035, BRASS)


static func _seat_frame(k: MeshKit, kind: String) -> void:
	for s: float in [-1, 1]:
		if kind == "hammock":
			_post(k, Vector3(s * 1.25, 0, 0), 1.42, 0.10)
			_soft(k, Vector3(s * 1.23, 0.074, 0), Vector3(0.31, 0.15, 0.85), 0.063, OAK)
			_hoop(k, Vector3(s * 1.25, 1.26, 0), 0.094, 0.022, BRASS, Basis.IDENTITY, 10)
		else:
			for z: float in [-0.54, 0.54]:
				k.rod(Vector3(s * 1.24, 0.08, z), Vector3(s * 1.12, 2.16, 0), 0.071, 0.062, 9, OAK)
				_soft(k, Vector3(s * 1.24, 0.056, z), Vector3(0.244, 0.112, 0.248), 0.055, HONEY)
			k.rod(Vector3(s * 1.192, 0.73, -0.35), Vector3(s * 1.192, 0.73, 0.35), 0.052, 0.052, 8, HONEY)
			_pin(k, Vector3(s * 1.13, 2.17, 0), 0.082)
	if kind == "porch_swing":
		_soft(k, Vector3(0, 2.16, 0), Vector3(2.51, 0.17, 0.22), 0.072, HONEY)
		for s: float in [-1, 1]:
			_hoop(k, Vector3(s * 0.81, SWING_PIVOT, 0), 0.069, 0.019, BRASS, Basis(Vector3.RIGHT, PI * 0.5), 12)


static func _hammock(k: MeshKit) -> void:
	var colors := [CLAY, BLUSH, CREAM, TEAL, CREAM, BLUSH, CLAY]
	for i in 14:
		var a := i / 14.0
		var b := (i + 1) / 14.0
		for j in 7:
			var u := j / 7.0
			var v := (j + 1) / 7.0
			var p := _hammock_point(a, u)
			var q := _hammock_point(b, u)
			var r := _hammock_point(b, v)
			var s := _hammock_point(a, v)
			k.quad_out(p, q, r, s, colors[j], Vector3.DOWN * 2.0)
			k.quad_out(p - Vector3.UP * 0.016, q - Vector3.UP * 0.016, r - Vector3.UP * 0.016, s - Vector3.UP * 0.016, colors[j].darkened(0.13), Vector3.UP * 4.0)
	for side: float in [0.0, 1.0]:
		var hem: Array[Vector3] = []
		for i in 15:
			hem.append(_hammock_point(i / 14.0, side))
		_path(k, hem, 0.024, MILK)
	for s: float in [-1, 1]:
		for j in 5:
			k.rod(Vector3(s * 1.24, HAMMOCK_PIVOT, 0), _hammock_point(0.0 if s < 0 else 1.0, j / 4.0), 0.012, 0.012, 6, CREAM)
	_cushion(k, Vector3(-0.58, 0.786, 0), Vector3(0.32, 0.152, 0.49), MILK, Basis(Vector3.BACK, -0.31))


static func _hammock_point(t: float, cross: float) -> Vector3:
	var edge := cross * 2.0 - 1.0
	var cup := sin(t * PI)
	return Vector3((t - 0.5) * 2.12, 1.024 - 0.373 * cup + edge * edge * (0.04 + 0.13 * cup), edge * (0.195 + 0.27 * cup))


static func _swing_bench(k: MeshKit) -> void:
	for s: float in [-1, 1]:
		var x := s * 0.81
		for z: float in [-0.35, 0.36]:
			k.rod(Vector3(x, SWING_PIVOT, 0), Vector3(x, 0.57, z), 0.023, 0.023, 8, CREAM)
			_pin(k, Vector3(x, 0.58, z), 0.046, BRASS)
		_path(k, [Vector3(x, 0.51, 0.32), Vector3(x, 0.74, 0.25), Vector3(x, 0.77, -0.19), Vector3(x, 0.58, -0.39)], 0.043, OAK)
	_soft(k, Vector3(0, 0.485, 0.0), Vector3(1.82, 0.17, 0.83), 0.08, OAK)
	for i in 6:
		var x := (i - 2.5) * 0.28
		_soft(k, Vector3(x, 0.79, -0.349), Vector3(0.256, 0.59, 0.12), 0.058, HONEY, Basis(Vector3.RIGHT, -0.19))
	_soft(k, Vector3(0, 1.064, -0.405), Vector3(1.82, 0.13, 0.165), 0.061, OAK)
	_cushion(k, Vector3(0, 0.574, 0.052), Vector3(1.53, 0.144, 0.64), BLUSH)
	for x: float in [-0.55, -0.27, 0, 0.27, 0.55]:
		_pin(k, Vector3(x, 0.613, 0.309), 0.018, CREAM)


static func _clock_case(k: MeshKit) -> void:
	_soft(k, Vector3(0, 0.084, 0), Vector3(0.81, 0.168, 0.52), 0.072, BARK)
	_soft(k, Vector3(0, 0.192, 0), Vector3(0.694, 0.12, 0.44), 0.058, OAK)
	_soft(k, Vector3(0, 0.762, -0.093), Vector3(0.61, 1.23, 0.275), 0.118, OAK)
	_soft(k, Vector3(0, 0.774, 0.053), Vector3(0.394, 0.905, 0.11), 0.051, INK)
	for x: float in [-0.275, 0.275]:
		_soft(k, Vector3(x, 0.779, 0.093), Vector3(0.13, 1.135, 0.191), 0.057, HONEY)
	_soft(k, Vector3(0, 0.334, 0.101), Vector3(0.57, 0.151, 0.21), 0.059, HONEY)
	k.blob(Vector3(0, 1.666, -0.027), Vector3(0.402, 0.381, 0.237), OAK, 8, 14, 0.0, null, BARK)
	var dial := FACE - Vector3.BACK * 0.036
	var turn := Basis(Vector3.RIGHT, PI * 0.5)
	k.rod(dial - Vector3.BACK * 0.005, dial + Vector3.BACK * 0.019, 0.277, 0.278, 24, CREAM)
	_hoop(k, dial + Vector3.BACK * 0.021, 0.292, 0.038, BRASS, turn, 24)
	for i in 12:
		var a := TAU * i / 12.0
		var v := Vector3(sin(a), cos(a), 0)
		var at := FACE + v * 0.226
		if i % 3 == 0:
			k.rod(at - v * 0.021, at + v * 0.015, 0.013, 0.012, 6, BARK)
		else:
			_pin(k, at, 0.013, BARK)
	_pin(k, FACE + Vector3.BACK * 0.035, 0.034)
	_pin(k, Vector3(0, 2.033, -0.028), 0.065)
	_pin(k, Vector3(0.202, 0.714, 0.193), 0.033)


static func _kitchen(k: MeshKit) -> void:
	for x: float in [-0.91, 0.91]:
		for z: float in [-0.31, 0.31]:
			k.rod(Vector3(x, 0.013, z), Vector3(x, 0.17, z), 0.061, 0.077, 8, BARK)
	_soft(k, Vector3(0, 0.491, 0), Vector3(2.04, 0.778, 0.795), 0.114, MINT.darkened(0.21))
	for i in 3:
		var x := (i - 1) * 0.65
		_soft(k, Vector3(x, 0.431, 0.373), Vector3(0.613, 0.54, 0.108), 0.052, MINT)
		_soft(k, Vector3(x, 0.43, 0.426), Vector3(0.466, 0.351, 0.023), 0.011, MINT.darkened(0.1))
		_pin(k, Vector3(x + 0.22, 0.61, 0.46), 0.048)
	# Four pieces of stone leave a real hollow inside the sink.
	for z: float in [-0.364, 0.36]:
		_soft(k, Vector3(-0.51, 0.873, z), Vector3(1.13, 0.114, 0.167), 0.047, MILK)
	_soft(k, Vector3(-1.014, 0.873, 0), Vector3(0.137, 0.114, 0.74), 0.046, MILK)
	_soft(k, Vector3(0.54, 0.873, 0), Vector3(1.087, 0.114, 0.89), 0.052, MILK)
	# The water goes right up to the stone on all sides, and a little into it.
	_soft(k, Vector3(-0.475, 0.838, 0), Vector3(0.99, 0.078, 0.60), 0.01, Color("8ab5b7"))
	_soft(k, Vector3(-0.475, 0.882, 0), Vector3(0.98, 0.022, 0.59), 0.004, Color("579098"))
	_pin(k, Vector3(-0.56, 0.895, 0.04), 0.044, Color("345d65"))
	_path(k, [Vector3(-0.54, 0.91, -0.328), Vector3(-0.54, 1.128, -0.328), Vector3(-0.54, 1.191, -0.25), Vector3(-0.54, 1.196, -0.126), Vector3(-0.54, 1.118, -0.08)], 0.031, BRASS)
	for x: float in [-0.74, -0.34]:
		_pin(k, Vector3(x, 0.955, -0.334), 0.054, BRASS)
	var pot := Vector3(0.66, 1.032, -0.18)
	k.blob(pot, Vector3(0.176, 0.119, 0.159), CLAY, 6, 12, 0.0, null, BLUSH)
	k.blob(pot + Vector3.UP * 0.09, Vector3(0.12, 0.04, 0.117), BLUSH, 5, 10)
	_pin(k, pot + Vector3.UP * 0.145, 0.037, BRASS)
	_hoop(k, pot + Vector3(0.145, 0.023, 0), 0.089, 0.024, BARK, Basis(Vector3.RIGHT, PI * 0.5), 12)
	_path(k, [pot + Vector3(-0.13, 0.008, 0), pot + Vector3(-0.206, 0.042, 0), pot + Vector3(-0.242, 0.104, 0)], 0.033, CLAY)


static func _lantern_mount(k: MeshKit) -> void:
	_soft(k, Vector3(0, 1.779, -0.168), Vector3(0.257, 0.59, 0.117), 0.05, OAK)
	for y: float in [1.59, 2.01]:
		_pin(k, Vector3(0, y, -0.102), 0.035, BRASS)
	_path(k, [Vector3(0, 1.91, -0.095), Vector3(0, 2.043, -0.02), Vector3(0, 2.061, 0.106), Vector3(0, 1.962, 0.13)], 0.032, BRASS)


static func _lantern(k: MeshKit) -> void:
	var at := Vector3(0, 1.613, 0.13)
	k.blob(at, Vector3(0.154, 0.196, 0.154), Color("e6ac67"), 7, 12)
	k.blob(at + Vector3.UP * 0.173, Vector3(0.167, 0.064, 0.167), BRASS, 5, 12)
	k.blob(at - Vector3.UP * 0.173, Vector3(0.148, 0.052, 0.148), OAK, 5, 12)
	_hoop(k, at + Vector3.UP * 0.263, 0.056, 0.016, BRASS, Basis(Vector3.RIGHT, PI * 0.5), 10)
	for i in 6:
		var a := i * TAU / 6.0
		var v := Vector3(cos(a), 0, sin(a))
		_path(k, [at + v * 0.107 - Vector3.UP * 0.16, at + v * 0.158, at + v * 0.114 + Vector3.UP * 0.167], 0.013, BRASS)


static func _shelf(k: MeshKit) -> void:
	_soft(k, Vector3(0, 1.4, 0.003), Vector3(1.64, 0.12, 0.49), 0.048, HONEY)
	_soft(k, Vector3(0, 1.476, -0.193), Vector3(1.58, 0.115, 0.101), 0.044, OAK)
	for x: float in [-0.53, 0.53]:
		_soft(k, Vector3(x, 1.201, -0.182), Vector3(0.119, 0.384, 0.1), 0.043, BARK)
		_path(k, [Vector3(x, 1.052, -0.139), Vector3(x, 1.205, -0.09), Vector3(x, 1.299, 0.029), Vector3(x, 1.351, 0.179)], 0.059, OAK)
		_pin(k, Vector3(x, 1.114, -0.121), 0.027)


static func _curtains(k: MeshKit) -> void:
	for side: float in [-1, 1]:
		for i in 11:
			for j in 10:
				var a := _curtain_point(i / 11.0, j / 10.0, side)
				var b := _curtain_point((i + 1) / 11.0, j / 10.0, side)
				var c := _curtain_point((i + 1) / 11.0, (j + 1) / 10.0, side)
				var d := _curtain_point(i / 11.0, (j + 1) / 10.0, side)
				if k.parts:
					k.away = Vector3(0, 0.022, 0.13) * (1.0 - (j + 0.5) / 10.0) * (0.5 + 0.5 * sin(i * 0.27))
					k.part = 1.0 + side * 0.31 + i * 0.057
				var color := CLAY.lerp(BLUSH, 0.5 + 0.34 * cos(i * 2.35))
				if j in [0, 5, 9]:
					color = CREAM if j == 5 else BLUSH.lerp(CREAM, 0.35)
				k.fin(a, b, c, color)
				k.fin(a, c, d, color)
		k.part = 0.0
		k.away = Vector3.ZERO
		for i in 5:
			var at := _curtain_point(i / 4.0, 1.0, side)
			_hoop(k, at + Vector3.UP * 0.025, 0.05, 0.012, BRASS, Basis(Vector3.BACK, PI * 0.5), 9)
		_pin(k, _curtain_point(0.37, 0.6, side) + Vector3.BACK * 0.045, 0.047)


static func _curtain_point(u: float, v: float, side: float) -> Vector3:
	var waist := exp(-pow((v - 0.57) * 5.1, 2))
	var inner := lerpf(0.11, 0.59, waist) + (1.0 - v) * 0.3
	var outer := lerpf(1.09, 0.92, waist)
	var tall := 0.355 + 1.72 * v + 0.083 * sqrt(maxf(0.0, 1.0 - u)) * pow(1.0 - v, 3)
	return Vector3(side * lerpf(inner, outer, u), tall, 0.052 + sin(u * TAU * 3.15) * (0.036 + 0.027 * (1.0 - waist)))


static func _chime_post(k: MeshKit) -> void:
	_soft(k, Vector3(-0.214, 0.078, 0.015), Vector3(0.38, 0.156, 0.51), 0.073, SLATE)
	_path(k, [Vector3(-0.22, 0.084, 0.015), Vector3(-0.22, 1.73, 0.015), Vector3(-0.17, 1.929, 0.015), Vector3(-0.043, 2.001, 0.015), Vector3(0.137, 1.962, 0.015), Vector3(0.165, 1.866, 0.015)], 0.049, OAK)
	_pin(k, Vector3(0.165, 1.866, 0.015), 0.052, BRASS)
	for y: float in [0.21, 0.29, 1.6]:
		_hoop(k, Vector3(-0.22, y, 0.015), 0.05, 0.014, BRASS, Basis.IDENTITY, 9)


static func _chimes(k: MeshKit) -> void:
	var at := Vector3(0.165, 0, 0.015)
	k.rod(at + Vector3.UP * 1.872, at + Vector3.UP * 1.71, 0.016, 0.017, 7, CREAM)
	k.blob(at + Vector3.UP * 1.705, Vector3(0.194, 0.05, 0.19), HONEY, 5, 12)
	for i in 5:
		var a := i * TAU / 5.0
		var pos := at + Vector3(cos(a), 0, sin(a)) * 0.129
		var low := 1.077 + 0.069 * posmod(2 * i, 5)
		k.rod(pos + Vector3.UP * 1.68, pos + Vector3.UP * 1.54, 0.01, 0.01, 5, CREAM)
		k.rod(pos + Vector3.UP * 1.56, pos + Vector3.UP * low, 0.028, 0.027, 9, BRASS.lightened(0.05 * (i % 3)))
		_hoop(k, pos + Vector3.UP * low, 0.025, 0.009, CLAY, Basis.IDENTITY, 9)
	k.rod(at + Vector3.UP * 1.7, at + Vector3.UP * 0.991, 0.012, 0.011, 6, CREAM)
	k.blob(at + Vector3.UP * 1.255, Vector3(0.069, 0.046, 0.069), OAK, 5, 9)
	k.blob(at + Vector3.UP * 0.936, Vector3(0.096, 0.115, 0.028), TEAL, 5, 9)


static func _canopy(k: MeshKit) -> void:
	var steps := 32
	for j in 4:
		for i in steps:
			var a := i * TAU / steps
			var b := (i + 1) * TAU / steps
			var t := j / 4.0
			var u := (j + 1) / 4.0
			var p := _canopy_point(a, t)
			var q := _canopy_point(b, t)
			var r := _canopy_point(b, u)
			var s := _canopy_point(a, u)
			var c: Color = [CLAY, CREAM, TEAL, CREAM][(i / 2) % 4]
			k.quad_out(p, q, r, s, c, Vector3.DOWN * 2.0)
			k.quad_out(p - Vector3.UP * 0.018, q - Vector3.UP * 0.018, r - Vector3.UP * 0.018, s - Vector3.UP * 0.018, c.darkened(0.12), Vector3.UP * 6.0)
	for i in steps:
		var a := i * TAU / steps
		var b := (i + 1) * TAU / steps
		var p := _canopy_point(a, 1.0)
		var q := _canopy_point(b, 1.0)
		if k.parts:
			k.away = Vector3(cos(a) * 0.077, 0.084, sin(a) * 0.077)
			k.part = 0.5 + i * 0.081
		k.rod(p, q, 0.029, 0.029, 7, MILK)
		k.fin(p, q, (p + q) * 0.5 - Vector3.UP * (0.076 if i % 2 else 0.12), [CLAY, CREAM, TEAL, CREAM][(i / 2) % 4])
	k.part = 0.0
	k.away = Vector3.ZERO
	for i in 8:
		var a := i * TAU / 8.0
		k.rod(Vector3.UP * 2.152, _canopy_point(a, 0.976) - Vector3.UP * 0.042, 0.019, 0.016, 6, HONEY)
	_pin(k, Vector3.UP * 2.23, 0.075, BRASS)


static func _canopy_point(a: float, t: float) -> Vector3:
	var r := 1.21 * t * (1.0 - 0.035 * cos(a * 8.0))
	return Vector3(cos(a) * r, 2.2 - 0.325 * pow(t, 1.62) + 0.024 * cos(a * 8.0) * t, sin(a) * r)


static func _deck_chair(k: MeshKit) -> void:
	for s: float in [-1, 1]:
		var x := s * 0.343
		_path(k, [Vector3(x, 0.045, 0.49), Vector3(x, 0.471, -0.365), Vector3(x, 0.922, -0.698)], 0.054, OAK)
		_path(k, [Vector3(x, 0.055, -0.59), Vector3(x, 0.365, 0.021), Vector3(x, 0.287, 0.72)], 0.052, HONEY)
		_path(k, [Vector3(x, 0.41, 0.3), Vector3(x, 0.588, 0.17), Vector3(x, 0.59, -0.34)], 0.047, HONEY)
		_pin(k, Vector3(x * 1.143, 0.36, 0.034), 0.035, BRASS)
	for z: float in [-0.58, 0.54]:
		k.rod(Vector3(-0.35, 0.114, z), Vector3(0.35, 0.114, z), 0.04, 0.04, 8, BARK)
	var colors := [TEAL, CREAM, BLUSH, CREAM, BLUSH, CREAM, TEAL]
	for i in 7:
		var x := (i - 3) * 0.088
		_soft(k, Vector3(x, 0.371, 0.234), Vector3(0.091, 0.077, 0.981), 0.036, colors[i], Basis(Vector3.RIGHT, 0.15))
		_soft(k, Vector3(x, 0.634, -0.48), Vector3(0.091, 0.075, 0.625), 0.036, colors[i], Basis(Vector3.RIGHT, 0.94))
	_cushion(k, Vector3(0, 0.842, -0.614), Vector3(0.47, 0.135, 0.209), CREAM, Basis(Vector3.RIGHT, 0.94))


static func _tub(k: MeshKit) -> void:
	# Rounded staves are open in the middle so the water and bench read from above.
	k.rod(Vector3.UP * 0.018, Vector3.UP * 0.135, 0.89, 1.01, 24, BARK)
	for i in 24:
		var a := i * TAU / 24.0
		var turn := Basis(Vector3.UP, a)
		var at := turn * Vector3(0, 0.443, 0.972)
		_soft(k, at, Vector3(0.285, 0.844, 0.19), 0.092, [OAK, HONEY, OAK.lightened(0.1), HONEY.darkened(0.08)][i % 4], turn)
	for y: float in [0.19, 0.655, 0.852]:
		_hoop(k, Vector3.UP * y, 1.035, 0.041 if y < 0.8 else 0.078, BRASS.darkened(0.14) if y < 0.8 else HONEY, Basis.IDENTITY, 28)
	for i in 9:
		var a := TAU * i / 15.0 - PI * 0.53
		var t := Basis(Vector3.UP, a)
		_soft(k, t * Vector3(0, 0.552, 0.756), Vector3(0.326, 0.137, 0.29), 0.061, HONEY, t)
	_soft(k, Vector3(0, 0.12, 1.081), Vector3(0.68, 0.24, 0.57), 0.106, OAK)
	_soft(k, Vector3(0, 0.258, 1.047), Vector3(0.63, 0.094, 0.48), 0.043, HONEY)
	_path(k, [Vector3(-0.745, 0.64, -0.668), Vector3(-0.753, 0.907, -0.684), Vector3(-0.697, 1.014, -0.64), Vector3(-0.622, 0.912, -0.579)], 0.044, BRASS)


static func _bird_house(k: MeshKit) -> void:
	_post(k, Vector3.ZERO, 1.37, 0.078)
	_soft(k, Vector3(0, 1.281, 0.024), Vector3(0.79, 0.124, 0.65), 0.056, CREAM)
	_soft(k, Vector3(0, 1.548, -0.073), Vector3(0.65, 0.62, 0.47), 0.113, MINT)
	k.blob(Vector3(0, 1.642, 0.165), Vector3(0.318, 0.359, 0.12), TEAL, 7, 12)
	var turn := Basis(Vector3.RIGHT, PI * 0.5)
	var hole := Vector3(0, 1.66, 0.277)
	k.rod(hole - Vector3.BACK * 0.008, hole + Vector3.BACK * 0.019, 0.12, 0.12, 15, INK)
	_hoop(k, hole + Vector3.BACK * 0.02, 0.13, 0.029, HONEY, turn, 17)
	k.rod(Vector3(0, 1.494, 0.239), Vector3(0, 1.494, 0.403), 0.027, 0.023, 8, HONEY)
	for i in 9:
		var a := PI * i / 8.0
		var at := Vector3(cos(a) * 0.373, 1.718 + sin(a) * 0.32, 0)
		_soft(k, at, Vector3(0.159, 0.117, 0.767), 0.057, CLAY.lerp(BLUSH, 0.13 + 0.22 * (i % 2)), Basis(Vector3.BACK, a - PI * 0.5))
		k.blob(at + Vector3(0, 0, 0.383), Vector3(0.066, 0.046, 0.042), BLUSH, 4, 8)
	for x: float in [-0.207, 0.207]:
		_pin(k, Vector3(x, 1.467, 0.253), 0.024, MILK)


static func _bird(k: MeshKit) -> void:
	var body := Vector3(0, 0.102, 0)
	k.blob(body, Vector3(0.098, 0.092, 0.107), BLUSH, 6, 10, 0.0, null, CREAM)
	k.blob(Vector3(0, 0.176, 0.046), Vector3(0.083, 0.081, 0.075), CLAY, 6, 11)
	for s: float in [-1, 1]:
		var x := s * 0.069
		k.blob(Vector3(x, 0.098, -0.032), Vector3(0.044, 0.058, 0.078), Color("ac664d"), 4, 8)
		_pin(k, Vector3(s * 0.052, 0.196, 0.098), 0.019, INK)
		_pin(k, Vector3(s * 0.055, 0.201, 0.113), 0.006, MILK)
		k.rod(Vector3(s * 0.034, 0.008, 0), Vector3(s * 0.034, 0.016, 0.055), 0.014, 0.011, 5, BRASS)
	k.rod(Vector3(0, 0.155, 0.107), Vector3(0, 0.147, 0.158), 0.026, 0.001, 7, BRASS)
	k.blob(Vector3(0, 0.097, -0.118), Vector3(0.042, 0.03, 0.074), CLAY, 4, 8)


static func _trellis(k: MeshKit) -> void:
	for x: float in [-0.77, 0.77]:
		_post(k, Vector3(x, 0, 0), 1.976, 0.068, HONEY)
	for y: float in [0.27, 0.68, 1.08, 1.49, 1.85]:
		_soft(k, Vector3(0, y, 0), Vector3(1.54, 0.081, 0.085), 0.033, HONEY)
	for x: float in [-0.385, 0.0, 0.385]:
		k.rod(Vector3(x, 0.194, 0.017), Vector3(x, 1.974, 0.017), 0.029, 0.028, 7, OAK)
	var top: Array[Vector3] = []
	for i in 13:
		var x := -0.78 + i * 0.13
		top.append(Vector3(x, 1.927 + 0.211 * sin(i * PI / 12.0), 0))
	_path(k, top, 0.062, OAK)


static func _roses(k: MeshKit) -> void:
	for s: float in [-1, 1]:
		var vine: Array[Vector3] = []
		for i in 15:
			var y := 0.105 + i * 0.136
			var at := Vector3(s * (0.59 - 0.23 * sin(i * 0.59) - 0.17 * float(i > 10)), y, sin(i * 1.97 + s) * 0.102)
			vine.append(at)
			for j in 2:
				var mid := at + Vector3(cos(i * 2.19 + j * PI) * 0.12, 0.044, sin(i * 2.19 + j * PI) * 0.117)
				k.blob(mid, Vector3(0.127, 0.055, 0.07), LEAF.lerp(MINT, 0.14 * ((i + j) % 4)), 4, 7)
			if i > 2 and (i + int(s)) % 3 != 1:
				var bloom := at + Vector3(0, 0.044, 0.133 * s)
				var petal: Color = [CLAY, BLUSH, Color("d47782"), Color("ecab87")][(i + 1) % 4]
				for j in 5:
					var a := j * TAU / 5.0
					var offset := Vector3(cos(a) * 0.056, sin(a) * 0.056, 0.014 * s)
					k.blob(bloom + offset, Vector3(0.055, 0.056, 0.045), petal.lightened(0.035 * (j % 3)), 4, 7)
				_pin(k, bloom + Vector3.BACK * (0.039 * s), 0.046, petal.darkened(0.19))
				_pin(k, bloom + Vector3.BACK * (0.069 * s), 0.022, CREAM)
		_path(k, vine, 0.027, LEAF.darkened(0.23))


static func _mushroom(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.038, 0), Vector3(0.246, 0.052, 0.226), SLATE, 5, 10)
	k.blob(Vector3(0, 0.188, 0), Vector3(0.094, 0.18, 0.095), HONEY, 6, 10)
	k.blob(Vector3(0, 0.404, 0), Vector3(0.286, 0.151, 0.282), CLAY, 7, 15, 0.0, null, BLUSH)
	for i in 9:
		var a := i * 2.39
		var r := (0.245 if i % 2 else 0.151) - i * 0.004
		var at := Vector3(cos(a) * r, 0.406 + 0.151 * sqrt(1.0 - pow(r / 0.282, 2.0)), sin(a) * r)
		k.blob(at, Vector3(0.038 + 0.007 * (i % 3), 0.019, 0.031), MILK, 4, 7)
	_hoop(k, Vector3.UP * 0.345, 0.223, 0.032, BRASS, Basis.IDENTITY, 16)


static func _steps(k: MeshKit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	for i in STONE_STEPS.size():
		var at := STONE_STEPS[i]
		var stone: Color = [Color("ae9994"), Color("9294a2"), Color("ad9e83")][i]
		k.blob(at, Vector3(0.44, 0.061, 0.341), stone.lightened(0.14), 5, 12, 0.14, rng, stone.darkened(0.25))
		for j in 3:
			var a := i * 1.18 + j * 2.32
			var p := at + Vector3(cos(a) * 0.328, 0.031, sin(a) * 0.246)
			k.blob(p, Vector3(0.061, 0.014, 0.035), MINT.darkened(0.12 * (j % 2)), 4, 7)


static func _pond(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.075, 0), Vector3(1.01, 0.128, 0.84), Color("746b70"), 5, 16)
	for i in 17:
		var a := i * TAU / 17.0
		var at := Vector3(cos(a) * 0.911, 0.135 + 0.014 * (i % 3), sin(a) * 0.749)
		k.blob(at, Vector3(0.19, 0.13, 0.177), SLATE.lerp(Color("c1a492"), 0.19 * (i % 4)), 5, 9)
		if i % 3 == 0:
			k.blob(at + Vector3(0.05 * sin(a), 0.103, 0.042 * cos(a)), Vector3(0.097, 0.039, 0.062), LEAF, 4, 7)
	for i in 5:
		var a := i * TAU / 5.0 + 0.28
		var at := Vector3(cos(a) * 0.55, 0.252, sin(a) * 0.47)
		var color := LEAF.lerp(MINT, (i % 3) * 0.18)
		_lily(k, at, a, 0.24 + (i % 2) * 0.02, color)
		if i in [1, 3]:
			for j in 7:
				var t := TAU * j / 7.0
				var p := at + Vector3(cos(t) * 0.058, 0.036, sin(t) * 0.058)
				k.blob(p, Vector3(0.047, 0.036, 0.049), BLUSH.lerp(CREAM, 0.19 * (j % 3)), 4, 8)
			_pin(k, at + Vector3.UP * 0.076, 0.033, CREAM)
	for i in 6:
		var x := 0.65 + 0.025 * sin(i * 2.0)
		var z := -0.43 + i * 0.073
		var at := Vector3(x, 0.21, z)
		var tip := at + Vector3(0.09, 0.21 + (i % 3) * 0.067, -0.07)
		k.rod(at, tip, 0.018, 0.011, 6, LEAF)
		k.blob(tip, Vector3(0.025, 0.056, 0.025), OAK, 4, 7)


static func _lily(k: MeshKit, at: Vector3, turn: float, r: float, col: Color) -> void:
	for i in range(1, 12):
		var a := i * TAU / 12.0 + turn
		var b := (i + 1) * TAU / 12.0 + turn
		var p := at + Vector3(cos(a) * r, 0.023, sin(a) * r)
		var q := at + Vector3(cos(b) * r, 0.025, sin(b) * r)
		k.tri_out(at, p, q, col.lightened(0.03 * (i % 3)), at - Vector3.UP)
		k.tri_out(at - Vector3.UP * 0.019, p, q, col.darkened(0.27), at + Vector3.UP)


static func _frog(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.096, -0.022), Vector3(0.157, 0.112, 0.134), LEAF.lightened(0.17), 7, 11, 0.0, null, MINT)
	k.blob(Vector3(0, 0.158, 0.04), Vector3(0.128, 0.092, 0.107), Color("8fb261"), 6, 12)
	for s: float in [-1, 1]:
		k.blob(Vector3(s * 0.127, 0.058, -0.059), Vector3(0.088, 0.061, 0.105), LEAF, 5, 9)
		k.blob(Vector3(s * 0.092, 0.031, 0.085), Vector3(0.044, 0.026, 0.082), MINT, 4, 8)
		k.blob(Vector3(s * 0.091, 0.212, 0.076), Vector3(0.059, 0.064, 0.057), Color("9ab56d"), 5, 9)
		k.part = 1.0
		k.away = Vector3(s * 0.091, 0.218, 0.126)
		k.blob(k.away, Vector3(0.034, 0.04, 0.015), CREAM, 5, 9)
		_pin(k, k.away + Vector3(0.005 * s, 0, 0.012), 0.022, INK)
		_pin(k, k.away + Vector3(0.009 * s, 0.011, 0.029), 0.007, MILK)
		k.part = 0.0
		k.away = Vector3.ZERO
		_pin(k, Vector3(s * 0.093, 0.145, 0.132), 0.019, BLUSH)
	_path(k, [Vector3(-0.061, 0.125, 0.135), Vector3(0, 0.115, 0.151), Vector3(0.061, 0.125, 0.135)], 0.009, Color("486340"))


static func _cached(key: String, make: Callable, parts := false) -> ArrayMesh:
	if not _cache.has(key):
		var k := MeshKit.new()
		k.parts = parts
		make.call(k)
		_cache[key] = k.commit()
	return _cache[key]


static func sample(kind: String) -> ArrayMesh:
	return _cached("sample_" + kind, func(k: MeshKit) -> void:
		build(k, kind)
		match kind:
			"round_window", "glass_floor", "glass_wall":
				_glass_panels(k, kind)
			"skylight":
				_skylight(k, 0, true)
			"gate":
				_gate_leaf(k, GATE_HINGE)
			"fireplace":
				_flames(k, Vector3(0, 0.28, 0.18))
			"hammock":
				_hammock(k)
			"porch_swing":
				_swing_bench(k)
			"tall_clock":
				_clock_hand(k, FACE, 0.142, 0.024, -0.8)
				_clock_hand(k, FACE, 0.2, 0.014, 0.79)
				_pendulum(k)
			"wall_lantern":
				_lantern(k)
			"curtains":
				_curtains(k)
			"wind_chime":
				_chimes(k)
			"parasol":
				_canopy(k)
			"rose_trellis":
				_roses(k)
			"hot_tub", "frog_pond":
				_water(k, kind)
		if kind in Pieces.PLUMP:
			k.soften()
	)


static func _glass_panels(k: MeshKit, kind: String) -> void:
	match kind:
		"round_window":
			var at := Vector3(0, 1.36, 0)
			for i in 24:
				var a := i * TAU / 24.0
				var b := (i + 1) * TAU / 24.0
				var p := at + Vector3(cos(a), sin(a), 0) * 0.85
				var q := at + Vector3(cos(b), sin(b), 0) * 0.85
				k.tri_out(at, p, q, PANE, at - Vector3.BACK)
		"glass_wall":
			k.quad_out(Vector3(-1.45, 0.085, 0), Vector3(1.45, 0.085, 0), Vector3(1.45, 2.412, 0), Vector3(-1.45, 2.412, 0), PANE, Vector3.FORWARD)
		"glass_floor":
			k.quad_out(Vector3(-1.297, -0.025, -1.297), Vector3(1.297, -0.025, -1.297), Vector3(1.297, -0.025, 1.297), Vector3(-1.297, -0.025, 1.297), PANE, Vector3.DOWN)


static func _flames(k: MeshKit, at: Vector3) -> void:
	for i in 7:
		var a := i * 2.39
		var p := at + Vector3(cos(a) * 0.204, 0.04 * (i % 3), sin(a) * 0.1)
		var tip := at + Vector3(cos(a + 0.9) * 0.12, 0.46 + 0.077 * (i % 4), sin(a + 0.7) * 0.073)
		k.rod(p, p.lerp(tip, 0.48), 0.096, 0.084, 7, MeshKit.glow(Color("ff9e55") if i % 2 else Color("ffcf68"), 0.92))
		k.rod(p.lerp(tip, 0.48), tip, 0.085, 0.004, 7, MeshKit.glow(Color("ef6846"), 0.82))
	k.blob(at + Vector3.UP * 0.1, Vector3(0.22, 0.103, 0.17), MeshKit.glow(Color("ffcd74"), 0.94), 5, 10)


static func _clock_hand(k: MeshKit, at: Vector3, reach: float, width: float, angle := 0.0) -> void:
	var tip := at + Vector3.UP.rotated(Vector3.BACK, angle) * reach
	var tail := at - (tip - at) * 0.16
	k.rod(tail, at.lerp(tip, 0.74), width, width * 0.59, 7, BARK)
	k.rod(at.lerp(tip, 0.74), tip, width * 0.93, 0.004, 7, BARK)
	_pin(k, at, width * 1.15, BRASS)


static func _pendulum(k: MeshKit) -> void:
	k.rod(Vector3(0, 1.235, 0.123), Vector3(0, 0.647, 0.123), 0.017, 0.018, 8, BRASS)
	k.blob(Vector3(0, 0.655, 0.123), Vector3(0.128, 0.133, 0.033), BRASS, 6, 13)
	_hoop(k, Vector3(0, 0.655, 0.149), 0.091, 0.013, CREAM, Basis(Vector3.RIGHT, PI * 0.5), 16)


static func _water(k: MeshKit, kind: String) -> void:
	var hot := kind == "hot_tub"
	var at := Vector3.UP * (WATER if hot else 0.229)
	var r := 0.972 if hot else 0.873
	for i in 36:
		var a := TAU * i / 36.0
		var b := TAU * (i + 1) / 36.0
		var p := Vector3(cos(a), 0, sin(a) * (1.0 if hot else 0.85))
		var q := Vector3(cos(b), 0, sin(b) * (1.0 if hot else 0.85))
		for j in 4:
			var u := r * j / 4.0
			var v := r * (j + 1) / 4.0
			var color := (HOT_COL if hot else POND_COL).lightened(0.032 * (i % 2) + j * 0.016)
			k.quad_out(at + p * u, at + p * v, at + q * v, at + q * u, color, Vector3.DOWN)


static func _vapour(k: MeshKit, bubble: bool) -> void:
	for i in (13 if bubble else 9):
		var a := i * 2.399963
		var r := 0.33 + 0.24 * sin(i * 5.92)
		var at := Vector3(cos(a) * r, WATER, sin(a) * r)
		k.part = (i + 0.5) / (13.0 if bubble else 9.0)
		k.away = at
		if bubble:
			_hoop(k, at, 0.054 + 0.017 * (i % 3), 0.009, Color("b7e5cb"), Basis.IDENTITY, 9)
			_pin(k, at + Vector3.UP * 0.019, 0.026 + 0.005 * (i % 2), Color("d3edcf"))
		else:
			var size := 0.23 + 0.058 * (i % 3)
			k.blob(at, Vector3(size, size * 0.76, size), MILK, 5, 9)


static func _pane(base: Base, root: Node3D, mesh: Mesh) -> void:
	if _glass == null:
		_glass = ShaderMaterial.new()
		_glass.shader = preload("res://shaders/homely_glass.gdshader")
	var pane := base._mesh(root, mesh, _glass)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _move(base: Base, p: Base.Piece, root: Node3D, mesh: Mesh, mode: Move, pivot := 0.0, motion_offset := 0.0) -> MeshInstance3D:
	if _motion == null:
		_motion = ShaderMaterial.new()
		_motion.shader = preload("res://shaders/homely_motion.gdshader")
	if _mist == null:
		_mist = ShaderMaterial.new()
		_mist.shader = preload("res://shaders/homely_steam.gdshader")
	var part := base._mesh(root, mesh, _mist if mode == Move.STEAM else _motion)
	part.set_instance_shader_parameter("homely_motion", Vector4(mode, p.id, motion_offset, pivot))
	part.extra_cull_margin = 0.85 if mode != Move.BIRD else 1.2
	if mode in [Move.GLOW, Move.FIRE, Move.BUBBLES, Move.STEAM]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var detail := mode in [Move.BUBBLES, Move.STEAM, Move.BIRD, Move.FROG, Move.HOUR, Move.MINUTE, Move.PENDULUM]
	Settings.draw_until(part, 48.0 if detail else 145.0)
	if mode in [Move.SWING, Move.HAMMOCK] and base.world != null:
		base._wind_mesh(p, part)
	return part


static func _wind(base: Base, p: Base.Piece, root: Node3D, mesh: Mesh, mode: Scenery.Motion, anchor: float) -> MeshInstance3D:
	var part := base._mesh(root, mesh, Scenery.moving(mode, anchor))
	Settings.draw_until(part, 145.0)
	if base.world != null:
		base._wind_mesh(p, part)
	return part


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D, mask := 0) -> void:
	var kind := p.kind
	if kind == "skylight":
		base._mesh(root, _cached("roof_frame_%d" % mask, func(k: MeshKit) -> void: _skylight(k, mask, false)))
		_pane(base, root, _cached("roof_glass_%d" % mask, func(k: MeshKit) -> void: _skylight(k, mask, true)))
		return
	base._mesh(root, Pieces.plain(kind))
	match kind:
		"round_window", "glass_wall", "glass_floor":
			_pane(base, root, _cached(kind + "_pane", func(k: MeshKit) -> void: _glass_panels(k, kind)))
			if kind != "glass_floor":
				base._block(body, Vector3(0, 1.25, 0), Vector3(3, 2.5, 0.158))
		"half_wall":
			base._block(body, Vector3(0, 0.46, 0), Vector3(3, 0.92, 0.32))
			base._block(body, Vector3(0, 0.98, 0), Vector3(3, 0.16, 0.58))
		"gate":
			for x: float in [-1.34, 1.34]:
				base._block(body, Vector3(x, 0.49, 0), Vector3(0.26, 0.98, 0.25))
			var hinge := AnimatableBody3D.new()
			hinge.sync_to_physics = false
			hinge.set_meta("piece", p.id)
			hinge.position.x = GATE_HINGE
			hinge.rotation.y = GATE_ANGLE * float(p.data.get("swing_side", 1.0)) if p.data.get("open", false) else 0.0
			root.add_child(hinge)
			base._mesh(hinge, _cached("gate_leaf", _gate_leaf))
			base._block(hinge, Vector3(1.12, 0.47, 0), Vector3(2.24, 0.94, 0.14))
			p.parts["leaf"] = hinge
			p.parts["gate_open"] = p.data.get("open", false)
		"fireplace":
			base._block(body, Vector3(0, 0.112, 0.052), Vector3(1.64, 0.224, 1.02))
			base._block(body, Vector3(0, 0.68, -0.317), Vector3(1.38, 0.94, 0.29))
			for x: float in [-0.642, 0.642]:
				base._block(body, Vector3(x, 0.641, 0.015), Vector3(0.326, 0.89, 0.76))
			base._block(body, Vector3(0, 1.153, -0.065), Vector3(1.67, 0.21, 0.82))
			base._block(body, Vector3(0, 1.63, -0.207), Vector3(0.82, 0.84, 0.49))
			base._block(body, Vector3(0, 2.21, -0.21), Vector3(0.47, 0.37, 0.42))
			var flame := _move(base, p, root, _cached("flame", func(k: MeshKit) -> void: _flames(k, Vector3.ZERO)), Move.FIRE)
			flame.position = Vector3(0, 0.288, 0.159)
			p.parts["fire"] = flame
			p.parts["light"] = base._glow(root, Vector3(0, 0.727, 0.505), Color("ffc47b"), 7.5, 1.85)
		"sofa":
			_seat_box(base, body, kind, 1.93, 0.76, 0.057)
			base._block(body, Vector3(0, 0.77, -0.348), Vector3(1.87, 0.59, 0.24))
			for x: float in [-0.94, 0.94]:
				base._block(body, Vector3(x, 0.548, 0.02), Vector3(0.202, 0.4, 0.82))
		"hammock", "porch_swing":
			var hammock := kind == "hammock"
			for x: float in [-1.25, 1.25]:
				if hammock:
					base._block(body, Vector3(x, 0.66, 0), Vector3(0.19, 1.32, 0.19))
				else:
					for z: float in [-0.54, 0.54]:
						base._block(body, Vector3(x * 0.952, 1.09, z * 0.5), Vector3(0.15, 2.19, 0.15), Basis(Vector3.RIGHT, -z * 0.45))
			var bench := _cached("moving_" + kind, _hammock if hammock else _swing_bench)
			_move(base, p, root, bench, Move.HAMMOCK if hammock else Move.SWING, HAMMOCK_PIVOT if hammock else SWING_PIVOT)
			# A thin seat surface leaves the area beneath the ropes clear.
			_seat_box(base, body, kind, 1.77, 0.70, 0.044, 0.14)
			if not hammock:
				base._block(body, Vector3(0, 0.845, -0.35), Vector3(1.70, 0.48, 0.13))
				base._block(body, Vector3(0, 2.16, 0), Vector3(2.49, 0.17, 0.22))
		"tall_clock":
			base._block(body, Vector3(0, 0.615, 0), Vector3(0.62, 1.23, 0.45))
			base._block(body, Vector3(0, 1.67, -0.018), Vector3(0.739, 0.77, 0.42))
			base._block(body, Vector3(0, 0.084, 0), Vector3(0.79, 0.168, 0.50))
			var hour := _move(base, p, root, _cached("hour", func(k: MeshKit) -> void: _clock_hand(k, Vector3.ZERO, 0.146, 0.022)), Move.HOUR)
			hour.position = FACE + Vector3.BACK * 0.012
			var minute := _move(base, p, root, _cached("minute", func(k: MeshKit) -> void: _clock_hand(k, Vector3.ZERO, 0.208, 0.015)), Move.MINUTE)
			minute.position = FACE + Vector3.BACK * 0.025
			_move(base, p, root, _cached("pendulum", _pendulum), Move.PENDULUM, 1.235)
		"kitchen":
			base._block(body, Vector3(0, 0.493, 0), Vector3(2.04, 0.766, 0.79))
			base._block(body, Vector3(0.54, 0.872, 0), Vector3(1.087, 0.116, 0.89))
			base._block(body, Vector3(-0.51, 0.871, -0.36), Vector3(1.09, 0.115, 0.16))
			base._block(body, Vector3(-0.51, 0.871, 0.36), Vector3(1.09, 0.115, 0.16))
			base._block(body, Vector3(0.66, 1.045, -0.18), Vector3(0.327, 0.23, 0.304))
		"wall_lantern":
			_wind(base, p, root, _cached("lantern", _lantern), Scenery.Motion.HANG, 1.88)
			var light_at := Vector3(0, 1.613, 0.13)
			var glow := _wind(base, p, root, _cached("lantern_glow", func(k: MeshKit) -> void:
				k.blob(light_at, Vector3(0.156, 0.202, 0.156), MeshKit.glow(Color("ffca7f"), 0.72), 7, 12)
			), Scenery.Motion.HANG, 1.88)
			glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.parts["glow"] = glow
			p.parts["light"] = base._glow(root, light_at + Vector3.BACK * 0.16, Color("ffd18a"), 7.0, 1.26)
			base._block(body, Vector3(0, 1.627, 0.094), Vector3(0.343, 0.47, 0.381))
		"wall_shelf":
			base._block(body, Vector3(0, 1.40, 0.003), Vector3(1.64, 0.12, 0.49))
			for x: float in [-0.53, 0.53]:
				base._block(body, Vector3(x, 1.23, -0.121), Vector3(0.123, 0.35, 0.13))
		"curtains":
			_wind(base, p, root, _cached("cloth", _curtains, true), Scenery.Motion.CLOTH, 0.0)
			base._block(body, Vector3(0, 2.13, 0), Vector3(2.46, 0.087, 0.1))
			for x: float in [-0.86, 0.86]:
				base._block(body, Vector3(x, 1.271, 0.046), Vector3(0.46, 1.47, 0.108))
		"wind_chime":
			_wind(base, p, root, _cached("chimes", _chimes), Scenery.Motion.HANG, 1.87)
			base._block(body, Vector3(-0.22, 0.92, 0.015), Vector3(0.112, 1.84, 0.112))
			base._block(body, Vector3(-0.21, 0.077, 0.015), Vector3(0.36, 0.154, 0.49))
			base._block(body, Vector3(0.166, 1.425, 0.015), Vector3(0.29, 0.63, 0.29))
			_watch(base, p, root, 8.0)
		"parasol":
			p.parts["cloth"] = _wind(base, p, root, _cached("canopy", _canopy, true), Scenery.Motion.CLOTH, 0.0)
			base._block(body, Vector3.UP * 0.074, Vector3(0.49, 0.148, 0.49))
			base._block(body, Vector3.UP * 1.03, Vector3(0.118, 2.06, 0.118))
			_round_solid(body, Vector3.UP * 2.031, 1.08, 0.13)
			p.parts["canopy"] = body.get_child(body.get_child_count() - 1)
		"deck_chair":
			_seat_box(base, body, kind, 0.67, 1.09, 0.194)
			base._block(body, Vector3(0, 0.627, -0.468), Vector3(0.67, 0.105, 0.72), Basis(Vector3.RIGHT, 0.94))
		"hot_tub":
			_move(base, p, root, _cached("tub_water", _water.bind(kind)), Move.WATER)
			_move(base, p, root, _cached("bubbles", _vapour.bind(true), true), Move.BUBBLES)
			_move(base, p, root, _cached("steam", _vapour.bind(false), true), Move.STEAM)
			_round_solid(body, Vector3.UP * 0.069, 1.013, 0.138)
			for i in 14:
				var turn := Basis(Vector3.UP, i * TAU / 14.0)
				base._block(body, turn * Vector3(0, 0.447, 1.004), Vector3(0.48, 0.89, 0.18), turn)
			base._block(body, Vector3(0, 0.294, 0.80), Vector3(0.77, 0.588, 0.26))
			base._block(body, Vector3(0, 0.144, 1.086), Vector3(0.63, 0.288, 0.52))
		"bird_house":
			var bird := _move(base, p, root, _cached("bird", _bird), Move.BIRD)
			bird.position = Vector3(0, 1.511, 0.34)
			p.parts["animal"] = bird
			base._block(body, Vector3.UP * 0.662, Vector3(0.156, 1.324, 0.156))
			base._block(body, Vector3(0, 1.655, 0), Vector3(0.72, 0.77, 0.65))
		"rose_trellis":
			_wind(base, p, root, _cached("roses", _roses), Scenery.Motion.STEM, 0.89)
			base._block(body, Vector3(0, 1.064, 0), Vector3(1.67, 2.13, 0.163))
		"garden_light":
			var diffuse := _cached("gills", func(k: MeshKit) -> void:
				k.blob(Vector3.UP * 0.329, Vector3(0.228, 0.062, 0.225), MeshKit.glow(Color("ffcf89"), 0.9), 6, 15))
			_move(base, p, root, diffuse, Move.GLOW)
			p.parts["light"] = base._glow(root, Vector3.UP * 0.376, Color("ffcb86"), 4.0, 0.9)
			p.parts.light.visible = Clock.sun() < 0.08
			_round_solid(body, Vector3.UP * 0.194, 0.126, 0.39)
			_round_solid(body, Vector3.UP * 0.398, 0.246, 0.196)
			_watch(base, p, root, 4.5)
		"stepping_stones":
			for at: Vector3 in STONE_STEPS:
				var shape := ConvexPolygonShape3D.new()
				var points := PackedVector3Array()
				for i in 10:
					var a := i * TAU / 10.0
					points.append(Vector3(cos(a) * 0.429, 0, sin(a) * 0.338))
					points.append(Vector3(cos(a) * 0.297, 0.083, sin(a) * 0.249))
				shape.points = points
				var col := CollisionShape3D.new()
				col.shape = shape
				col.position = Vector3(at.x, 0, at.z)
				body.add_child(col)
		"frog_pond":
			_move(base, p, root, _cached("pond_water", _water.bind(kind)), Move.WATER)
			p.parts["animal"] = _move(base, p, root, _cached("frog", _frog, true), Move.FROG)
			_round_solid(body, Vector3.UP * 0.116, 1.0, 0.232, 0.84)
			_watch(base, p, root, 8.0)


static func _round_solid(body: StaticBody3D, at: Vector3, radius: float, tall: float, depth_ratio := 1.0) -> void:
	var points := PackedVector3Array()
	for i in 14:
		var a := TAU * i / 14.0
		var rim := Vector3(cos(a) * radius, 0.0, sin(a) * radius * depth_ratio)
		for y: float in [-tall * 0.5, tall * 0.5]:
			points.append(rim + Vector3.UP * y)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = at
	body.add_child(col)


static func _seat_box(base: Base, body: StaticBody3D, kind: String, wide: float, deep: float, z: float, depth := 0.33) -> void:
	var y: float = Pieces.LIST[kind].seat
	base._block(body, Vector3(0, y - depth * 0.5, z), Vector3(wide, depth, deep))


static func holds(p: Base.Piece, at: Vector3) -> bool:
	var local := p.node.to_local(at)
	match p.kind:
		"half_wall":
			return absf(local.x) < 1.34 and absf(local.z) < 0.235
		"kitchen":
			return local.x > 0.12 and local.x < 0.95 and absf(local.z) < 0.34 and (local.x < 0.4 or local.z > 0.055)
		"wall_shelf":
			return absf(local.x) < 0.713 and absf(local.z) < 0.199
	return false


static func near(who: Player, p: Base.Piece, reach: float) -> bool:
	return who != null and not who.asleep and not who.frozen and who.eye().distance_squared_to(p.node.global_position + Vector3.UP * 0.75) <= reach * reach


static func dress(base: Base, p: Base.Piece) -> void:
	match p.kind:
		"gate":
			var opened: bool = p.data.get("open", false)
			if p.parts.gate_open == opened:
				return
			p.parts.gate_open = opened
			var leaf: AnimatableBody3D = p.parts.leaf
			if p.parts.has("swing"):
				p.parts.swing.kill()
			var now := maxf(0.0, Clock.now - float(p.data.get("swing_at", Clock.now)))
			var target := GATE_ANGLE * float(p.data.get("swing_side", 1.0)) if opened else 0.0
			var first := leaf.rotation.y
			leaf.rotation.y = lerpf(first, target, smoothstep(0.0, GATE_TIME, now))
			var tween := leaf.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			tween.tween_property(leaf, "rotation:y", target, maxf(0.03, GATE_TIME - now)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			var ear := base.get_viewport().get_camera_3d()
			if ear != null and ear.global_position.distance_squared_to(leaf.global_position) < 196.0:
				Sfx.play_at("door", leaf.global_position, -8.0, 1.24)
			p.parts["swing"] = tween
		"fireplace":
			var lit: bool = p.data.get("on", false) and not p.data.get("neighbour_dark", false)
			p.parts.fire.visible = lit
			p.parts.light.visible = lit
			if base.world != null:
				base._smoke_emit(p, lit)
		"parasol":
			DeckLife.fold_parasol(p)
		"wall_lantern":
			p.parts.glow.visible = p.data.get("on", true) and not p.data.get("neighbour_dark", false)
			p.parts.light.visible = p.parts.glow.visible


static func sky() -> void:
	RenderingServer.global_shader_parameter_set("homely_sky", Vector3(Clock.now, Clock.part(), Clock.sun()))


static func _watch(base: Base, p: Base.Piece, root: Node3D, reach: float) -> void:
	if Net.dedicated or base.world == null:
		return
	var watch := VisibleOnScreenNotifier3D.new()
	var size := reach if p.kind == "garden_light" else 1.75
	watch.aabb = AABB(Vector3(-size, -0.55 * size, -size), Vector3(2.0, 1.7, 2.0) * size)
	root.add_child(watch)
	watch.screen_entered.connect(func() -> void: base._homely_effects[p.id] = p)
	watch.screen_exited.connect(func() -> void:
		if base._homely_effects.get(p.id) == p:
			base._homely_effects.erase(p.id))


static func ambience(base: Base, effects: Dictionary) -> void:
	var ear := base.get_viewport().get_camera_3d()
	if ear == null or not Net.active:
		return
	var dusk := 1.0 - smoothstep(-0.11, 0.075, Clock.sun())
	for p: Base.Piece in effects.values():
		if not is_instance_valid(p.node) or not p.node.is_visible_in_tree():
			continue
		if p.kind == "garden_light":
			var light: OmniLight3D = p.parts.light
			light.visible = dusk > 0.025 and not p.data.get("neighbour_dark", false) and ear.global_position.distance_squared_to(p.pos) < 484.0
			light.light_energy = 1.05 * dusk
			continue
		if absf(Clock.now - _nature_played) < 8.0 or ear.global_position.distance_squared_to(p.pos) > 100.0:
			continue
		var chime := p.kind in ["wind_chime", "sea_glass_chime"]
		var period := 56.0 if chime else 47.0
		var t := Clock.now + p.id * 7.37
		var cycle := floori(t / period)
		if fposmod(t, period) > 0.52 or p.parts.get("last_note") == cycle:
			continue
		p.parts["last_note"] = cycle
		if chime and base.world.wind_at(p.pos + Vector3.UP * 1.48).length() < 0.65:
			continue
		note(p.kind, p.id, p.node, Vector3.UP * (1.43 if chime else 0.32))


## One soft note of a chime or a frog. Also for the chimes on a ship, see CabinMoves.
static func note(kind: String, id: int, on: Node3D, at: Vector3) -> void:
	var chime := kind in ["wind_chime", "sea_glass_chime"]
	_nature_played = Clock.now
	var sound := AudioStreamPlayer3D.new()
	sound.bus = "Nature"
	sound.stream = _sound(chime)
	sound.volume_db = -25.0 if chime else -27.0
	sound.pitch_scale = (1.12 if kind == "sea_glass_chime" else 0.94) + 0.025 * posmod(id, 5)
	sound.max_distance = 11.0
	sound.unit_size = 2.0
	sound.position = at
	on.add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()


static func _sound(chime: bool) -> AudioStreamWAV:
	if _sounds.has(chime):
		return _sounds[chime]
	const RATE := 16000
	var frames := roundi((1.85 if chime else 0.87) * RATE)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		var t := float(i) / RATE
		var value := 0.0
		if chime:
			for note in 3:
				var u := t - note * 0.171
				if u >= 0.0:
					var w: float = TAU * [659.25, 783.99, 987.77][note] * u
					value += (sin(w) + 0.22 * sin(w * 2.008) + 0.085 * sin(w * 3.01)) * smoothstep(0.0, 0.009, u) * exp(-4.25 * u) * (0.58 - 0.1 * note)
		else:
			var u := fposmod(t, 0.317)
			var w := TAU * (118.0 * u + 360.0 * u * (0.28 - u))
			value = (sin(w) + 0.25 * sin(2.01 * w)) * (0.67 + 0.33 * sin(TAU * 25.0 * u))
			value *= smoothstep(0.01, 0.059, u) * (1.0 - smoothstep(0.115, 0.263, u)) * (1.0 - smoothstep(0.38, 0.8, t))
		data.encode_s16(i * 2, roundi(clampf(value, -1.0, 1.0) * 22000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	_sounds[chime] = stream
	return stream


static func seat_pose(p: Base.Piece, world: World) -> Vector3:
	if p.kind in [GrandData.SOFA, FairData.WHEEL]:
		return world.together.snug.my_seat(p)
	var spot := Vector3(0, float(Pieces.LIST[p.kind].seat) - 0.34, SEAT_IN.get(p.kind, RoomFurniture.SEAT_IN.get(p.kind, 0.0)))
	if p.kind == "cushion_table":
		spot.y = 0.0
	if p.kind in ["porch_swing", "hammock", CosyCorner.CHAIR]:
		var hammock := p.kind != "porch_swing"
		var pivot := CosyLooks.SWING if p.kind == CosyCorner.CHAIR else (HAMMOCK_PIVOT if hammock else SWING_PIVOT)
		var amplitude := 0.037 if hammock else 0.084
		var at := p.pos + Vector3.UP * 0.65
		var strength := Wind.sample(p.pos, Wind.weather(Clock.now, Clock.DAY), world.wind_sheltered(at)).length()
		var angle := sin(Clock.now * (1.66 if hammock else 1.91) + p.id * 0.71) * (amplitude + minf(strength, 1.5) * 0.049)
		var hinge := Vector3.UP * pivot
		spot = hinge + (spot - hinge).rotated(Vector3.RIGHT, angle)
	return p.pos + spot.rotated(Vector3.UP, p.yaw)


static func exit_at(who: Player, p: Base.Piece) -> Vector3:
	if p.kind == FairData.WHEEL:
		return FairWheel.way_out(who, p)
	var reach: float = SEAT_EXIT.get(p.kind, RoomFurniture.SEAT_EXIT.get(p.kind, 0.0))
	for offset: Vector3 in GrandLooks.ways_out(p, who.global_position) if GrandLooks.SEATS.has(p.kind) else [
		Vector3(0, 0, reach), Vector3(0.49, 0, reach), Vector3(-0.49, 0, reach),
		Vector3(reach + 0.3, 0, 0.31), Vector3(-reach - 0.3, 0, 0.31), Vector3(0, 0, -reach),
		Vector3(0.53, 0, -reach), Vector3(-0.53, 0, -reach),
	]:
		var foot := stands(who, p.pos + offset.rotated(Vector3.UP, p.yaw), p.id)
		if foot.is_finite():
			return foot
	return Vector3.INF


## Where our feet would be if we stood about here, or INF: no ground, or no room for all of us.
static func stands(who: Player, at: Vector3, not_on := 0) -> Vector3:
	if _capsule == null:
		_capsule = CapsuleShape3D.new()
		_capsule.radius = 0.351
		_capsule.height = 1.5
	var space := who.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.93, at - Vector3.UP * 0.56, World.SOLID))
	if hit.is_empty() or hit.normal.y < 0.68 or not_on != 0 and hit.collider.has_meta("piece") and hit.collider.get_meta("piece") == not_on:
		return Vector3.INF
	var foot: Vector3 = hit.position + Vector3.UP * 0.055
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _capsule
	query.collision_mask = who.collision_mask
	query.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * 0.75)
	return foot if space.intersect_shape(query, 1).is_empty() else Vector3.INF
