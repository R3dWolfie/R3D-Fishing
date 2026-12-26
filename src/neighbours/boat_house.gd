class_name BoatHouse
## The neighbours' houses. Everybody came in a rowing boat, and the boat became the roof. What stands
## under it is up to them: a teapot, a sand castle, a tower for the stars.
## First the boat lies there with one side propped up, then it goes on posts, then the walls grow in.

const DAYS := 3                            # until it's done
const WOODS := [Color("d9a469"), Color("e8d3ac"), Color("c98f63"), Color("b9c4a6")]
const SAND := Color("e2bd84")
const PAINTS := [Color("e8695a"), Color("f2b84b"), Color("7fb685"), Color("5f9fc4"), Color("b58ac9"), Color("f3e6cf"), Color("ef9a6b")]
const PLAIN := {"r": Vector2(2.02, 1.42), "h": 2.02, "bulge": 0.05, "wall": "boards", "tint": WOODS[0], "boat": Vector3(2.72, 1.86, 1.30),
	"turn": 0.0, "up": 0.0, "lean": 0.0, "windows": [Vector3(1.18, 1.12, 0.36)], "lamp": -0.72}
## Only what's different from that. `boat` is half its length, half its width and how high the keel is.
const OWN := {
	"sol": {"r": Vector2(1.92, 1.74), "h": 2.05, "bulge": 0.22, "wall": "plaster", "tint": Color("f3dbe7"), "boat": Vector3(2.16, 1.98, 0.74), "windows": [Vector3(1.05, 1.18, 0.33)]},
	"vesper": {"r": Vector2(1.34, 1.34), "h": 4.0, "bulge": 0.0, "wall": "plaster", "tint": Color("5d5a93"), "boat": Vector3(2.0, 1.62, 1.12), "turn": 0.5, "windows": [Vector3(0.0, 2.35, 0.27), Vector3(0.62, 3.25, 0.22)], "lamp": -0.86},
	"dune": {"r": Vector2(1.72, 1.40), "h": 1.92, "bulge": 0.0, "wall": "sand", "tint": SAND, "boat": Vector3(2.02, 1.58, 0.98), "windows": [Vector3(0.95, 1.12, 0.29)]},
	"tansy": {"r": Vector2(1.95, 1.45), "wall": "boards", "tint": WOODS[1], "boat": Vector3(2.86, 2.02, 1.42)},
	"pike": {"r": Vector2(1.45, 1.10), "h": 1.6, "wall": "none", "boat": Vector3(2.86, 1.70, 1.62), "windows": [Vector3(0.0, 2.42, 0.30)], "lamp": -0.80},
	"fig": {"r": Vector2(2.10, 1.52), "h": 1.95, "wall": "plaster", "tint": Color("f6e5c6"), "windows": [Vector3(1.22, 1.14, 0.32)]},
	"mica": {"r": Vector2(1.92, 1.50), "h": 1.75, "bulge": 0.02, "wall": "stone", "tint": Color("a79ca6"), "boat": Vector3(2.55, 1.86, 1.10), "windows": [Vector3(1.10, 1.05, 0.29)]},
	"brine": {"r": Vector2(1.62, 1.34), "h": 1.80, "tint": Color("a9cfd0"), "boat": Vector3(2.30, 1.74, 1.22), "up": 0.95, "windows": [Vector3(1.0, 1.02, 0.42)]},
	"nell": {"r": Vector2(2.08, 1.42), "wall": "stripes", "tint": Color("f3e6cf")},
	"reed": {"r": Vector2(2.42, 1.22), "h": 1.74, "tint": WOODS[3], "boat": Vector3(3.24, 1.66, 1.02), "windows": [Vector3(1.05, 1.0, 0.27), Vector3(1.78, 1.0, 0.24)]},
	"kip": {"r": Vector2(1.90, 1.42), "h": 1.95, "tint": WOODS[2], "boat": Vector3(2.56, 1.84, 1.16)},
	"dew": {"r": Vector2(1.80, 1.36), "h": 1.62, "bulge": 0.10, "wall": "plaster", "tint": Color("cfe0b8"), "boat": Vector3(2.62, 1.72, 0.66), "windows": [Vector3(1.05, 0.96, 0.28)]},
	"briar": {"r": Vector2(1.96, 1.46), "h": 1.86, "wall": "boards", "tint": Color("9db77d"), "boat": Vector3(2.62, 1.90, 1.10)},
	"brisk": {"r": Vector2(1.60, 1.34), "h": 2.50, "wall": "boards", "tint": Color("dfe9ea"), "boat": Vector3(2.30, 1.74, 1.24), "lean": -0.095, "windows": [Vector3(0.92, 1.35, 0.27), Vector3(0.0, 2.12, 0.20)]},
	"stamp": {"r": Vector2(1.86, 1.40), "h": 2.50, "wall": "plaster", "tint": Color("d8574b"), "boat": Vector3(2.44, 1.80, 1.04), "windows": [Vector3(1.10, 1.0, 0.27)]},
	"wisp": {"r": Vector2(1.36, 1.36), "h": 3.02, "bulge": 0.0, "wall": "lantern", "tint": Color("7d7fae"), "boat": Vector3(1.86, 1.62, 0.86), "windows": [], "lamp": -0.80},
}


static func of(who: String) -> Dictionary:
	var h := PLAIN.duplicate()
	h.merge(OWN.get(who, {}), true)
	return h


static func mesh(who: String, stage: int) -> ArrayMesh:
	return TidyLooks.mesh("boat_house_%s_%d" % [who, stage], func(k: MeshKit) -> void:
		var s := Soft.new()
		_build(s, who, stage)
		_settle(s, of(who), stage)
		TidyLooks.join(k, s))


## The windows and the lantern while somebody is up in the evening.
static func lit(who: String) -> ArrayMesh:
	return TidyLooks.mesh("boat_house_lit_" + who, func(k: MeshKit) -> void:
		var s := Soft.new()
		var h := of(who)
		var side := _side(who)
		for w: Vector3 in h.windows:
			s.ball(_on_wall(who, h, w.x * side, w.y) + Vector3(0, 0, 0.055), Vector3(w.z * 0.76, w.z * 0.76, 0.05), MeshKit.glow(Color("ffdf9c"), 0.95), Basis.IDENTITY, 8)
		s.ball(_hook(who, h) + Vector3(0, -0.19, 0.27), Vector3(0.088, 0.112, 0.088), MeshKit.glow(Color("ffd27f"), 1.0), Basis.IDENTITY, 7)
		if who == "wisp":
			_glass(s, h, MeshKit.glow(Color("ffdc96"), 0.9), 1.012)
		if who == "mica":
			s.ball(Vector3(-side * 1.25, 0.42, -h.r.y + 0.62), Vector3(0.34, 0.36, 0.2), MeshKit.glow(Color("ff9a4a"), 1.0), Basis.IDENTITY, 7)
		_settle(s, h, DAYS)
		TidyLooks.join(k, s))


## Some stand on legs, one leans the way the wind blows.
static func _settle(s: Soft, h: Dictionary, stage: int) -> void:
	if stage < DAYS or h.lean == 0.0:
		return
	var turn := Basis(Vector3.BACK, h.lean)
	for i in s.verts.size():
		if s.verts[i].y > 0.0:
			s.verts[i] = turn * s.verts[i]
			s.norms[i] = turn * s.norms[i]


static func _side(who: String) -> float:
	return -1.0 if who in ["wisp", "stamp", "nell", "mica", "tansy", "kip", "brine", "vesper"] else 1.0


## How far out the front wall is at x.
static func _wall(h: Dictionary, x: float, y: float) -> float:
	return h.r.y * pow(maxf(0.0, 1.0 - pow(absf(x) / h.r.x, 2.6)), 0.385) * (1.0 + h.bulge * sin(clampf(y / h.h, 0.0, 1.0) * PI))


static func _on_wall(who: String, h: Dictionary, x: float, y: float) -> Vector3:
	return Vector3(x, y + h.up, (0.74 if who == "pike" else _wall(h, x, y)) + 0.0)


static func _hook(who: String, h: Dictionary) -> Vector3:
	var x: float = h.lamp * _side(who)
	return Vector3(x, minf(1.74, h.h - 0.16) + h.up, _on_wall(who, h, x, 1.6).z + 0.02)


static func _build(s: Soft, who: String, stage: int) -> void:
	var h := of(who)
	var paint := Wardrobe.color(NeighbourPeople.PEOPLE[who].dye)
	var side := _side(who)
	var up: float = h.up
	if stage == 0:
		# One side on the ground, the other on a stick, and a blanket to sleep on.
		_hull(s, who, h, Transform3D(Basis(Vector3.RIGHT, -0.30), Vector3(0, 0.36, 0)))
		s.limb(Vector3(0.7, -0.1, h.boat.y - 0.12), Vector3(0.68, 0.84, h.boat.y - 0.24), 0.05, 0.045, HomeLooks.BARK)
		s.box(Vector3(-0.35, 0.05, 0.45), Vector3(1.7, 0.09, 0.9), paint.lightened(0.45))
		s.ball(Vector3(-1.02, 0.17, 0.45), Vector3(0.24, 0.11, 0.32), HomeLooks.MILK)
		_planks(s, Vector3(side * (h.boat.x + 0.3), 0, 1.7), 7)
		return
	if who == "pike":
		_upright(s, h, paint, stage)
	else:
		_floor(s, h)
		var rim: float = [0.0, minf(1.02, h.h * 0.5), h.h, h.h][stage]
		var grown: float = [0.0, 0.0, h.h * 0.42, h.h + minf(0.36, h.boat.z * 0.22)][stage]
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var foot := Vector3(x * h.r.x * 0.64, 0.1, z * h.r.y * 0.60)
				s.limb(foot - Vector3.UP * 1.2, Vector3(foot.x, rim + up + 0.30, foot.z), 0.085, 0.075, HomeLooks.BARK.lightened(0.12))
		if grown > 0.0:
			_walls(s, who, h, grown, stage)
		_hull(s, who, h, Transform3D(Basis(Vector3.UP, h.turn), Vector3(0, rim + up, 0)))
	if stage < DAYS:
		_planks(s, Vector3(side * (h.r.x + 0.9), 0, 1.9), 5 if stage == 1 else 3)
		var bench := Vector3(side * 1.6, 0.42, h.r.y + 0.85)
		s.box(bench, Vector3(1.3, 0.07, 0.3), WOODS[1], Basis(Vector3.UP, 0.2))
		for x: float in [-0.42, 0.42]:
			s.limb(bench + Vector3(x, -0.52, -x * 0.2), bench + Vector3(x, -0.02, -x * 0.2), 0.045, 0.04, HomeLooks.BARK)
		return
	_front(s, who, h, paint, side)
	_their_own(s, who, h, paint, side)


# ------------------------------------------------------------------ floor and walls

static func _oval(h: Dictionary, turn: float, size: float) -> Vector3:
	var a := turn * TAU
	var c := cos(a)
	var z := sin(a)
	return Vector3(signf(c) * pow(absf(c), 0.77) * h.r.x * size, 0, signf(z) * pow(absf(z), 0.77) * h.r.y * size)


static func _floor(s: Soft, h: Dictionary) -> void:
	var up: float = h.up
	if up > 0.0:
		# On legs, for whoever wants the tide to go by underneath.
		for i in 6:
			var at := _oval(h, (i + 0.5) / 6.0, 0.86)
			s.limb(at - Vector3.UP * 1.3, at + Vector3.UP * up, 0.10, 0.085, HomeLooks.BARK.lightened(0.1))
	else:
		# Stones all round, down to wherever the hill is.
		for i in 14:
			var a := TAU * i / 14.0
			var at := Vector3(cos(a) * h.r.x * 0.98, -0.06, sin(a) * h.r.y * 0.98)
			s.ball(at - Vector3.UP * 0.28, Vector3(0.44, 0.52, 0.36), HomeLooks.STONE.darkened(0.05 * (i % 3)), Basis(Vector3.UP, -a), 7)
	var rows: Array = []
	for y: Array in [[-1.3 if up == 0.0 else up - 0.05, 0.90], [0.10 + up, 1.02], [0.17 + up, 1.05], [0.20 + up, 0.98], [0.20 + up, 0.0]]:
		var ring: Array[Vector3] = []
		for j in 28:
			ring.append(_oval(h, j / 28.0, y[1]) + Vector3.UP * float(y[0]))
		rows.append(ring)
	var wood: Color = WOODS[0].darkened(0.1)
	s.sheet(rows, func(i: int, j: int) -> Color: return HomeLooks.STONE.darkened(0.22) if i == 0 and up == 0.0 else wood.darkened(0.16 + 0.05 * (j % 2)), Vector3(0, up - 0.4, 0))


static func _walls(s: Soft, who: String, h: Dictionary, high: float, stage: int) -> void:
	var rows: Array = []
	var steps := 7
	var tint: Color = h.tint
	for i in steps + 1:
		var y := 0.16 + (high - 0.16) * i / steps
		var ring: Array[Vector3] = []
		for j in 44:
			# While it's being built the boards end where they end.
			var up := y - (0.0 if stage == DAYS else 0.22 * (y / high) * absf(sin(j * 2.4)))
			ring.append(_oval(h, j / 44.0, 1.0 + h.bulge * sin(clampf(y / h.h, 0.0, 1.0) * PI)) + Vector3.UP * (up + h.up))
		rows.append(ring)
	var how: String = h.wall
	s.sheet(rows, func(i: int, j: int) -> Color:
		match how:
			"stripes": return PAINTS[j / 4 % PAINTS.size()].lightened(0.05 * (j % 2))
			"sand": return tint.darkened([0.0, 0.05, 0.02, 0.07][i % 4])
			"stone": return tint.darkened(0.28)
			"plaster": return tint.lightened(0.03 * (i % 2))
			"lantern": return tint.lightened([0.0, 0.05][j / 2 % 2])
		return tint.lightened([0.0, 0.07, 0.02, 0.11][j / 2 % 4]), Vector3(0, high * 0.5 + h.up, 0))
	if how == "stone":
		var courses := int(high / 0.30)
		for i in courses:
			for j in 20:
				var y := 0.30 + i * 0.30
				var at := _oval(h, (j + 0.5 * (i % 2)) / 20.0, 0.985) + Vector3.UP * y
				if absf(at.x) < 0.52 and at.z > 0.0 and stage == DAYS:
					continue
				s.ball(at, Vector3(0.30, 0.165, 0.17), tint.lightened(0.10 * sin(i * 3.1 + j * 1.7)), Basis(Vector3.UP, atan2(at.x / h.r.x, at.z / h.r.y)), 5)


## The part of a lantern one looks through.
static func _glass(s: Soft, h: Dictionary, c: Color, size: float) -> void:
	var rows: Array = []
	for y: float in [1.78, 2.88]:
		var ring: Array[Vector3] = []
		for j in 32:
			ring.append(_oval(h, j / 32.0, size) + Vector3.UP * y)
		rows.append(ring)
	s.sheet(rows, func(_i: int, _j: int) -> Color: return c, Vector3(0, 2.3, 0), true, false)


# ------------------------------------------------------------------ the boat

static func _hull_paint(who: String, paint: Color, n: int, i: int, j: int) -> Color:
	match who:
		"tansy":
			return PAINTS[(i / 2 * 3 + j / 3 * 2 + i / 4) % PAINTS.size()].lerp(HomeLooks.MILK, 0.22 + 0.10 * ((i / 2 + j / 3) % 2))
		"briar":
			return HomeLooks.MILK.lerp(paint, 0.14) if n == 0 else Color("7fa85a").lightened(0.07 * sin(j * 2.3 + n))
		"stamp":
			return HomeLooks.MILK if n == 0 else paint.lightened(0.05 * (n % 2))
	return HomeLooks.MILK.lerp(paint, 0.14) if n == 0 else paint.lightened(0.05 * (n % 2)).darkened(0.03 * n)


## Keel up. `at` moves the middle of its rim.
static func _hull(s: Soft, who: String, h: Dictionary, at: Transform3D, paint := Color.TRANSPARENT) -> void:
	if paint == Color.TRANSPARENT:
		paint = Wardrobe.color(NeighbourPeople.PEOPLE[who].dye)
	var b: Vector3 = h.boat
	var rows: Array = []
	var strakes := 5                       # boards on each side, every one lapping over the next
	var cross: Array[Vector2] = []         # [how far round, how much it stands out]
	for i in strakes:
		cross.append(Vector2(float(i) / strakes, 0.034))
		cross.append(Vector2((i + 0.96) / strakes, 0.0))
	var both: Array[Vector2] = []
	for c: Vector2 in cross:
		both.append(Vector2(c.x * PI * 0.5, c.y))
	for i in range(cross.size() - 1, -1, -1):
		both.append(Vector2(PI - cross[i].x * PI * 0.5, cross[i].y))
	for c: Vector2 in both:
		var line: Array[Vector3] = []
		for j in 25:
			line.append(at * _hull_at(b, j / 24.0 * 2.0 - 1.0, c.x, c.y))
		rows.append(line)
	var count := rows.size()
	s.sheet(rows, func(i: int, j: int) -> Color:
		return _hull_paint(who, paint, (i if i < count / 2 else count - 1 - i) / 2, i, j), at * Vector3(0, 0.2, 0), false, true)
	var rail := HomeLooks.HONEY.lightened(0.08)
	for z: float in [0.0, PI]:
		var points: Array = []
		for j in 25:
			points.append(at * _hull_at(b, j / 24.0 * 2.0 - 1.0, z, 0.03))
		_line(s, points, 0.078, rail)
	var keel: Array = []
	for j in 25:
		keel.append(at * (_hull_at(b, j / 24.0 * 2.0 - 1.0, PI * 0.5, 0.0) + Vector3.UP * 0.055))
	_line(s, keel, 0.085, rail.darkened(0.12))
	for x: float in [-1.0, 1.0]:
		s.ball(at * (_hull_at(b, x, 0.0, 0.0) + Vector3(x * 0.03, 0.03, 0)), Vector3(0.13, 0.16, 0.13), rail.darkened(0.12), Basis.IDENTITY, 7)


## A point of the hull: `x` from stern to bow, `t` round from one rim (0) over the keel to the other (PI).
static func _hull_at(b: Vector3, x: float, t: float, out: float) -> Vector3:
	var full := maxf(0.0, 1.0 - pow(absf(x), 2.5))
	var half := b.y * pow(full, 0.72)
	var rim := -0.125 * b.x * x * x
	var keel := b.z * pow(full, 0.42) + 0.02
	var up := maxf(0.0, sin(t))
	var over := cos(t)
	var p := Vector3(x * b.x, rim + (keel - rim) * pow(up, 0.86), signf(over) * pow(absf(over), 0.80) * half)
	return p + Vector3(0, up, over).normalized() * out


## Pike's: the boat stands on its stern, a third of it in the ground, with boards where one used to sit.
static func _upright(s: Soft, h: Dictionary, paint: Color, stage: int) -> void:
	var lift: float = [0.0, 0.55, 1.0, 1.0][stage]
	var turn := Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.UP, 0.0)
	# x along the boat becomes up, its keel looks back.
	var stood := Basis(Vector3.UP, Vector3.FORWARD, Vector3.LEFT)
	var lying := Basis(Vector3.RIGHT, Vector3.UP, Vector3.BACK)
	var pose := Transform3D(stood if lift >= 1.0 else Basis(Quaternion(lying).slerp(Quaternion(stood), lift)), Vector3(0, 1.36 if lift >= 1.0 else 1.0, 0.40))
	_hull(s, "pike", h, pose, paint)
	if stage < 2:
		s.limb(Vector3(-0.9, -0.2, 1.7), Vector3(-0.2, 1.5, 0.6), 0.07, 0.06, HomeLooks.BARK)
		return
	var rows: Array = []
	var top := 1.0 if stage == DAYS else 0.1
	for i in 15:
		var x := lerpf(-0.62, top, i / 14.0)
		var half: float = h.boat.y * pow(maxf(0.0, 1.0 - pow(absf(x), 2.5)), 0.72) * 0.98
		var line: Array[Vector3] = []
		for j in 13:
			line.append(Vector3(lerpf(-half, half, j / 12.0), 1.36 + x * h.boat.x, 0.40 + 0.125 * h.boat.x * x * x + 0.30 * (1.0 - pow(j / 6.0 - 1.0, 2.0)) * (1.0 - absf(x))))
		rows.append(line)
	s.sheet(rows, func(_i: int, j: int) -> Color: return WOODS[1].darkened(0.06 * (j % 2)), Vector3(0, 1.3, -1.0), false, true)
	for i in 9:
		var a := PI * i / 8.0
		s.ball(Vector3(cos(a) * 1.5, -0.2, 0.42 + sin(a) * 0.35 - 0.2), Vector3(0.4, 0.42, 0.36), HomeLooks.STONE.darkened(0.05 * (i % 3)), Basis.IDENTITY, 6)


# ------------------------------------------------------------------ the front

static func _front(s: Soft, who: String, h: Dictionary, paint: Color, side: float) -> void:
	var up: float = h.up
	var z: float = _on_wall(who, h, 0.0, 0.9).z + 0.03
	var door := paint.lerp(Color("5f4a43"), 0.42) if paint.get_luminance() > 0.35 else paint.lightened(0.22)
	if who in ["nell", "stamp"]:
		door = Color("f3e6cf")
	elif who == "dune":
		door = Color("4f9a8f")
	# A round-topped door in its frame, with a little window.
	s.ball(Vector3(0, 0.92 + up, z), Vector3(0.55, 0.88, 0.10), HomeLooks.HONEY.darkened(0.10), Basis.IDENTITY, 10)
	s.ball(Vector3(0, 0.90 + up, z + 0.045), Vector3(0.46, 0.78, 0.09), door, Basis.IDENTITY, 10)
	s.ball(Vector3(0, 1.22 + up, z + 0.115), Vector3(0.14, 0.14, 0.035), MeshKit.glow(Color("ffe6b0"), 0.25), Basis.IDENTITY, 7)
	s.ring(Vector3(0, 1.22 + up, z + 0.125), Vector2(0.15, 0.15), 0.025, HomeLooks.BRASS, Basis(Vector3.RIGHT, PI * 0.5))
	s.ball(Vector3(-side * 0.29, 0.86 + up, z + 0.16), Vector3.ONE * 0.05, HomeLooks.BRASS, Basis.IDENTITY, 6)
	if up > 0.0:
		for i in 4:
			s.box(Vector3(0, up * (3.4 - i) / 4.0, z + 0.30 + i * 0.26), Vector3(1.05, 0.08, 0.27), WOODS[0].darkened(0.05 * (i % 2)))
		for x: float in [-0.5, 0.5]:
			s.limb(Vector3(x, up, z + 0.2), Vector3(x, -0.3, z + 1.36), 0.05, 0.05, HomeLooks.BARK)
	else:
		s.ball(Vector3(0, 0.02, z + 0.46), Vector3(0.78, 0.17, 0.46), HomeLooks.STONE.lightened(0.10), Basis.IDENTITY, 8)
	for w: Vector3 in h.windows:
		var at := _on_wall(who, h, w.x * side, w.y)
		var r := w.z
		s.ball(at, Vector3(r, r, 0.08), HomeLooks.BRASS.darkened(0.05), Basis.IDENTITY, 9)
		s.ball(at + Vector3(0, 0, 0.045), Vector3(r * 0.76, r * 0.76, 0.05), Color("86b7c4"), Basis.IDENTITY, 8)
		for turn: float in [0.0, PI * 0.5]:
			var bar := Vector3(cos(turn), sin(turn), 0) * r * 0.76
			s.limb(at + bar + Vector3(0, 0, 0.10), at - bar + Vector3(0, 0, 0.10), 0.02, 0.02, HomeLooks.HONEY)
	var hook := _hook(who, h)
	s.limb(hook, hook + Vector3(0, 0.05, 0.27), 0.022, 0.02, HomeLooks.BARK)
	s.limb(hook + Vector3(0, 0.05, 0.27), hook + Vector3(0, -0.06, 0.27), 0.014, 0.014, HomeLooks.BARK)
	s.ball(hook + Vector3(0, -0.08, 0.27), Vector3(0.10, 0.035, 0.10), HomeLooks.BRASS, Basis.IDENTITY, 6)
	s.ball(hook + Vector3(0, -0.19, 0.27), Vector3(0.078, 0.10, 0.078), Color("f3e2b8"), Basis.IDENTITY, 6)
	s.ball(hook + Vector3(0, -0.30, 0.27), Vector3(0.09, 0.03, 0.09), HomeLooks.BRASS, Basis.IDENTITY, 6)


static func _pipe(s: Soft, at: Vector3, high := 0.62) -> void:
	s.limb(at - Vector3.UP * 0.3, at + Vector3.UP * high, 0.10, 0.10, Color("6d6470"))
	s.ring(at + Vector3.UP * 0.06, Vector2(0.13, 0.13), 0.04, HomeLooks.BRASS)
	s.ball(at + Vector3.UP * (high + 0.14), Vector3(0.19, 0.06, 0.19), Color("5c5560"), Basis.IDENTITY, 7)


static func _roof(h: Dictionary, x: float, t: float) -> Vector3:
	return Basis(Vector3.UP, h.turn) * _hull_at(h.boat, x, t, 0.0) + Vector3.UP * (h.h + h.up)


static func _flowers(s: Soft, at: Vector3, wide: float, n: int, tint: Color) -> void:
	s.box(at, Vector3(wide, 0.17, 0.2), HomeLooks.HONEY.darkened(0.2))
	for i in n:
		var up := at + Vector3((i - (n - 1) * 0.5) * wide / n, 0.16 + 0.04 * (i % 2), 0.01)
		s.ball(up - Vector3.UP * 0.05, Vector3(0.09, 0.07, 0.08), Color("6f9f58"), Basis.IDENTITY, 5)
		s.ball(up + Vector3(0, 0.05, 0.03), Vector3.ONE * 0.058, [tint.lightened(0.35), HomeLooks.MILK, Color("f2c14e")][i % 3], Basis.IDENTITY, 5)


# ------------------------------------------------------------------ what only they have

static func _their_own(s: Soft, who: String, h: Dictionary, paint: Color, side: float) -> void:
	var z: float = h.r.y
	var top: float = h.h + h.up
	match who:
		"sol":
			# Spout, handle, and a knob on the lid.
			var pink := paint.lightened(0.12)
			s.chain([Vector3(side * 1.95, 0.72, 0), Vector3(side * 2.55, 0.98, 0), Vector3(side * 2.86, 1.62, 0), Vector3(side * 3.12, 2.16, 0)], [0.42, 0.34, 0.25, 0.19], func(_n: int) -> Color: return pink)
			s.ring(Vector3(side * 3.15, 2.22, 0), Vector2(0.20, 0.20), 0.05, HomeLooks.MILK, Basis(Vector3.BACK, -side * 0.45))
			var grip: Array = []
			for i in 9:
				var a := lerpf(-1.25, 1.25, i / 8.0)
				grip.append(Vector3(-side * (1.80 + cos(a) * 1.02), 1.14 + sin(a) * 0.82, 0))
			s.chain(grip, [0.15, 0.16, 0.17, 0.17, 0.17, 0.17, 0.17, 0.16, 0.15], func(_n: int) -> Color: return pink)
			s.ball(Vector3(0, top + h.boat.z + 0.26, 0), Vector3(0.27, 0.25, 0.27), HomeLooks.MILK, Basis.IDENTITY, 9)
			for i in 7:                              # a painted band of leaves
				var x := lerpf(-1.35, 1.35, i / 6.0)
				if absf(x) > 0.62:
					s.ball(Vector3(x, 0.52, _wall(h, x, 0.52) + 0.01), Vector3(0.13, 0.07, 0.03), Color("8fb27a"), Basis(Vector3.BACK, 0.5 * (i % 2 * 2 - 1)), 6)
		"vesper":
			# A walk round the top, stars on the wall, and the long telescope.
			s.ring(Vector3(0, 2.78, 0), Vector2(1.72, 1.72), 0.09, HomeLooks.HONEY.darkened(0.1))
			for i in 12:
				var a := TAU * i / 12.0
				var foot := Vector3(cos(a) * 1.68, 2.80, sin(a) * 1.68)
				s.limb(Vector3(cos(a) * 1.3, 2.36, sin(a) * 1.3), foot, 0.05, 0.05, HomeLooks.BARK)
				s.limb(foot, foot + Vector3.UP * 0.52, 0.04, 0.035, HomeLooks.HONEY)
			s.ring(Vector3(0, 3.32, 0), Vector2(1.69, 1.69), 0.05, HomeLooks.HONEY)
			for i in 9:
				var x := sin(i * 2.4) * 1.05
				var y := 1.0 + fposmod(i * 0.61, 1.5)
				if absf(x) > 0.60:
					s.star(Vector3(x, y, _wall(h, x, y) + 0.02), 0.11 + 0.04 * (i % 3), Color("f6dd8c"))
			var eye := Vector3(side * 0.62, 3.42, 1.30)
			var look := Vector3(side * 0.42, 0.62, 0.66).normalized()
			s.limb(eye - look * 0.55, eye + look * 0.35, 0.10, 0.13, paint.darkened(0.25), true, 12)
			s.limb(eye + look * 0.30, eye + look * 1.25, 0.16, 0.19, HomeLooks.BRASS, true, 12)
			s.ball(eye + look * 1.30, Vector3(0.20, 0.20, 0.20), Color("b9d8e6"), Basis.IDENTITY, 8)
			s.limb(Vector3(side * 0.62, 2.82, 1.42), eye, 0.055, 0.05, HomeLooks.BARK)
		"dune":
			for x: float in [-1.0, 1.0]:
				for back: float in [1.0, -1.0]:
					var high := 2.75 if back > 0.0 else 3.25
					var at := Vector3(x * (h.r.x + 0.12), 0, back * (z - 0.05))
					s.limb(at - Vector3.UP * 1.0, at + Vector3.UP * high, 0.56, 0.44, SAND, false, 14)
					s.ball(at + Vector3.UP * high, Vector3(0.50, 0.12, 0.50), SAND.darkened(0.06), Basis.IDENTITY, 8)
					for i in 6:
						var a := TAU * i / 6.0
						s.ball(at + Vector3(cos(a) * 0.40, high + 0.13, sin(a) * 0.40), Vector3(0.12, 0.16, 0.12), SAND.lightened(0.06), Basis.IDENTITY, 5)
					if back < 0.0 or x == side:
						s.limb(at + Vector3.UP * high, at + Vector3.UP * (high + 1.0), 0.03, 0.025, HomeLooks.BARK)
						s.drop(at + Vector3(0.02, high + 0.86, 0), at + Vector3(0.62, high + 0.78, 0.05), 0.17, 0.03, paint if back < 0.0 else PAINTS[0])
			for i in 5:                              # shells pressed into the wall
				var x := -side * (0.75 + 0.14 * (i % 2))
				s.ball(Vector3(x, 0.45 + i * 0.27, _wall(h, x, 1.0) + 0.02), Vector3(0.10, 0.08, 0.05), [HomeLooks.MILK, Color("f2b5a0")][i % 2], Basis.IDENTITY, 6)
			s.box(Vector3(side * 2.1, 0.28, z + 1.0), Vector3(0.34, 0.42, 0.34), PAINTS[3])       # the bucket
		"tansy":
			_flowers(s, _on_wall(who, h, side * 1.18, 0.64) + Vector3(0, 0, 0.12), 0.74, 5, paint)
			# Two quilts out to dry.
			var a := Vector3(-side * 1.9, 1.75, z + 0.35)
			var b := Vector3(-side * 3.35, 1.70, z + 1.5)
			s.limb(Vector3(b.x, -0.5, b.z), b + Vector3.UP * 0.15, 0.06, 0.05, HomeLooks.BARK)
			s.limb(a, b, 0.018, 0.018, HomeLooks.MILK)
			for n in 2:
				var rows: Array = []
				for i in 6:
					var line: Array[Vector3] = []
					for j in 6:
						var at := a.lerp(b, 0.08 + 0.46 * n + j * 0.078)
						line.append(at + Vector3(0.05 * sin(j * 1.9 + i * 0.6), -i * 0.19, 0.06 * sin(j * 1.4 + n)))
					rows.append(line)
				s.sheet(rows, func(i: int, j: int) -> Color: return PAINTS[(i * 2 + j * 3 + n) % PAINTS.size()].lerp(HomeLooks.MILK, 0.2), Vector3(a.x, 0.5, -3), false, true)
			_pipe(s, _roof(h, -side * 0.36, PI * 0.5 + 0.55))
		"pike":
			for i in 2:
				var foot := Vector3(-side * (1.45 + i * 0.28), 0.0, 1.0 + 0.1 * i)
				s.limb(foot, Vector3(-side * (0.98 + i * 0.12), 2.35 + i * 0.3, 0.42), 0.03, 0.02, [HomeLooks.HONEY, PAINTS[0]][i])
				s.ball(foot + Vector3.UP * 0.45, Vector3(0.08, 0.10, 0.08), Color("6d6470"), Basis.IDENTITY, 6)
			# A fish on the wall. It gets longer every time he tells it.
			var fish := Vector3(0, 1.92, 0.80)
			s.ball(fish, Vector3(0.40, 0.13, 0.07), Color("7fa9b8"), Basis.IDENTITY, 8)
			s.drop(fish + Vector3(-side * 0.36, 0, 0), fish + Vector3(-side * 0.62, 0, 0), 0.17, 0.05, Color("6b93a3"))
			s.ball(fish + Vector3(side * 0.27, 0.03, 0.06), Vector3.ONE * 0.028, HomeLooks.MILK, Basis.IDENTITY, 5)
			_barrel(s, Vector3(side * 1.95, 0, 0.75), 0.36, 0.72, WOODS[2])
		"fig":
			# The oven sticks out at the side, and there's always something on the sill.
			var oven := Vector3(-side * 2.35, 0.0, 0.15)
			s.ball(oven + Vector3.UP * 0.45, Vector3(1.0, 1.05, 0.98), Color("c9785c"), Basis.IDENTITY, 11)
			for i in 16:
				var a := TAU * i / 16.0
				s.ball(oven + Vector3(cos(a) * 0.98, 0.12, sin(a) * 0.96), Vector3(0.20, 0.15, 0.17), Color("b5674e").lightened(0.05 * (i % 3)), Basis(Vector3.UP, -a), 5)
			s.ball(oven + Vector3(0, 0.42, 0.94), Vector3(0.36, 0.34, 0.10), Color("3f2f33"), Basis.IDENTITY, 8)
			s.limb(oven + Vector3(0, 1.2, -0.25), oven + Vector3(0, 3.35, -0.25), 0.27, 0.21, Color("c9785c"), true, 12)
			s.ring(oven + Vector3(0, 3.35, -0.25), Vector2(0.24, 0.24), 0.07, HomeLooks.MILK)
			var sill := _on_wall(who, h, side * 1.22, 0.70) + Vector3(0, 0, 0.18)
			s.box(sill, Vector3(1.0, 0.08, 0.36), HomeLooks.HONEY)
			for i in 3:
				s.ball(sill + Vector3((i - 1) * 0.30, 0.11, 0), Vector3(0.14, 0.09, 0.11), Color("d9954c").lightened(0.06 * i), Basis.IDENTITY, 6)
			for i in 6:                              # a striped awning
				var x := side * 1.22 + (i - 2.5) * 0.19
				var from := Vector3(x, 1.74, _wall(h, side * 1.22, 1.5))
				s.box(from + Vector3(0, -0.13, 0.26), Vector3(0.19, 0.045, 0.60), [paint, HomeLooks.MILK][i % 2], Basis(Vector3.RIGHT, 0.45))
			# A pretzel over the door.
			var knot := Vector3(0, 1.98, z + 0.42)
			s.limb(Vector3(0, 2.15, z), knot + Vector3(0, 0.26, 0), 0.02, 0.02, HomeLooks.BARK)
			for x: float in [-0.13, 0.13]:
				s.ring(knot + Vector3(x, 0.05, 0), Vector2(0.14, 0.14), 0.045, Color("b5692f"), Basis(Vector3.RIGHT, PI * 0.5))
			s.ring(knot + Vector3(0, -0.12, 0), Vector2(0.12, 0.12), 0.045, Color("b5692f"), Basis(Vector3.RIGHT, PI * 0.5))
		"mica":
			# A bottle kiln behind the house, taller than the house.
			var kiln := Vector3(-side * 1.25, 0.0, -z - 0.25)
			for i in 9:
				var y := i * 0.56
				var r: float = [1.10, 1.12, 1.08, 0.98, 0.82, 0.64, 0.50, 0.42, 0.40][i]
				s.ring(kiln + Vector3.UP * y, Vector2(r, r), 0.24, Color("b8715a").lightened(0.05 * (i % 2)))
				s.limb(kiln + Vector3.UP * (y - 0.2), kiln + Vector3.UP * (y + 0.38), r, r * 0.95, Color("a9634f"), false, 14)
			s.ring(kiln + Vector3.UP * 4.88, Vector2(0.44, 0.44), 0.10, Color("6d6470"))
			for i in 5:
				var at := Vector3(side * (1.55 + 0.33 * (i % 3)), 0.17, z + 0.42 + 0.25 * (i / 3))
				s.ball(at, Vector3(0.16, 0.19, 0.16), [paint, Color("b8715a"), HomeLooks.MILK][i % 3], Basis.IDENTITY, 7)
				s.ring(at + Vector3.UP * 0.17, Vector2(0.09, 0.09), 0.03, Color("8a5444"))
		"brine":
			_barrel(s, Vector3(-side * 2.2, 0, 0.5), 0.46, 0.80, Color("6f9fb0"))
			s.ball(Vector3(-side * 2.2, 0.80, 0.5), Vector3(0.40, 0.05, 0.40), Color("8fd3e0"), Basis.IDENTITY, 8)
			for i in 9:                              # a row of shells and stars along the floor
				var at: Vector3 = _oval(h, 0.02 + i / 18.0, 1.10) + Vector3.UP * (h.up + 0.10)
				if absf(at.x) > 0.66:
					s.ball(at, Vector3(0.13, 0.10, 0.09), [HomeLooks.MILK, Color("f2b5a0"), Color("c9b2dd")][i % 3], Basis.IDENTITY, 6)
			s.star(_on_wall(who, h, -side * 1.05, 1.0) + Vector3(0, 0, 0.05), 0.26, Color("e8765a"))
			for i in 4:                              # weed hanging off the rim to dry
				var at := _roof(h, side * (0.25 + i * 0.16), 0.0)
				s.drop(at, at - Vector3(0.03 * i, 0.62 + 0.10 * (i % 2), 0), 0.09, 0.03, Color("5f8f6a").lightened(0.06 * i))
			_pipe(s, _roof(h, -side * 0.36, PI * 0.5 + 0.55))
		"nell":
			# Her brush, too big for anything, and signs that say how far.
			var brush := _roof(h, side * 0.35, PI * 0.5)
			s.limb(brush - Vector3(side * 0.5, 0.1, 0), brush + Vector3(side * 0.95, 1.05, 0), 0.10, 0.08, HomeLooks.HONEY)
			s.limb(brush + Vector3(side * 0.95, 1.05, 0), brush + Vector3(side * 1.13, 1.25, 0), 0.15, 0.17, HomeLooks.BRASS)
			s.drop(brush + Vector3(side * 1.13, 1.25, 0), brush + Vector3(side * 1.62, 1.80, 0), 0.24, 0.22, PAINTS[0])
			var post := Vector3(-side * 2.75, 0, z + 0.55)
			s.limb(post - Vector3.UP * 0.5, post + Vector3.UP * 2.0, 0.075, 0.06, HomeLooks.BARK)
			for i in 3:
				s.box(post + Vector3([0.18, -0.14, 0.10][i], 1.75 - i * 0.42, 0.07), Vector3(0.95, 0.28, 0.07), PAINTS[(i * 2 + 1) % 6], Basis(Vector3.BACK, [0.10, -0.13, 0.05][i]))
			for i in 4:
				var at := Vector3(side * (1.35 + i * 0.30), 0.14, z + 0.62 + 0.12 * (i % 2))
				s.limb(at - Vector3.UP * 0.14, at + Vector3.UP * 0.13, 0.12, 0.12, Color("b9b3bd"), true, 9)
				s.ball(at + Vector3.UP * 0.14, Vector3(0.105, 0.03, 0.105), PAINTS[i], Basis.IDENTITY, 6)
		"reed":
			# The net is over the roof to dry, floats and all.
			for i in 13:
				var line: Array = []
				for j in 13:
					line.append(_roof(h, lerpf(-0.84, 0.50, i / 12.0) + 0.035 * sin(j * 1.1), lerpf(0.18, PI - 0.18, j / 12.0)) * Vector3(1.0, 1.0, 1.02) + Vector3.UP * 0.05)
				_thread(s, line)
			for j in range(1, 12, 2):
				var line: Array = []
				for i in 13:
					line.append(_roof(h, lerpf(-0.84, 0.50, i / 12.0), lerpf(0.18, PI - 0.18, j / 12.0)) * Vector3(1.0, 1.0, 1.02) + Vector3.UP * 0.055)
				_thread(s, line)
			for i in 7:
				s.ball(_roof(h, lerpf(-0.84, 0.50, i / 6.0), 0.16) + Vector3(0, 0.02, 0.09), Vector3.ONE * 0.13, [PAINTS[0], Color("f2c14e"), HomeLooks.MILK][i % 3], Basis.IDENTITY, 7)
			_pipe(s, _roof(h, side * 0.62, PI * 0.5 + 0.55))
			_flowers(s, _on_wall(who, h, side * 1.42, 0.52) + Vector3(0, 0, 0.12), 1.3, 7, paint)
		"kip":
			# A tower for the big bell, and small ones along the rim.
			var foot := Vector3(-side * 1.36, 0.62, 0.10)
			for x: float in [-0.42, 0.42]:
				for back: float in [-0.42, 0.42]:
					s.limb(foot + Vector3(x, 1.6, back), foot + Vector3(x * 0.86, 4.05, back * 0.86), 0.075, 0.065, HomeLooks.HONEY.darkened(0.08))
			s.box(foot + Vector3.UP * 3.02, Vector3(1.02, 0.10, 1.02), WOODS[2])
			s.limb(foot + Vector3.UP * 4.05, foot + Vector3.UP * 4.85, 0.80, 0.04, paint, false, 12)
			s.ring(foot + Vector3.UP * 4.06, Vector2(0.80, 0.80), 0.06, HomeLooks.MILK)
			s.ball(foot + Vector3.UP * 4.88, Vector3.ONE * 0.10, HomeLooks.BRASS, Basis.IDENTITY, 6)
			_bell(s, foot + Vector3.UP * 3.90, 0.34)
			for i in 9:
				var at := _roof(h, lerpf(-0.72, 0.72, i / 8.0), 0.0)
				if absf(at.x) > 0.5:
					_bell(s, at + Vector3(0, -0.06, 0), 0.085 + 0.012 * (i % 3))
			_flowers(s, _on_wall(who, h, side * 1.18, 0.64) + Vector3(0, 0, 0.12), 0.74, 5, paint)
		"dew":
			# The boat has turned into a snail.
			var shell := Vector3(-side * 0.35, top + 1.42, -0.05)
			var brown := Color("d9a27c")
			var curl: Array = []
			var thick: Array = []
			for i in 26:
				var a := i * 0.52
				var r := 1.02 * pow(0.925, i)
				curl.append(shell + Vector3(side * cos(a) * r, sin(a) * r - 0.05, 0.36 * i / 26.0))
				thick.append(0.62 * pow(0.915, i))
			s.chain(curl, thick, func(n: int) -> Color: return brown.lerp(paint.lightened(0.25), 0.5 + 0.5 * sin(n * 1.05)))
			var head := _roof(h, side * 0.86, PI * 0.5) + Vector3(side * 0.25, 0.18, 0)
			s.ball(head, Vector3(0.52, 0.44, 0.46), Color("b9d19a"), Basis.IDENTITY, 10)
			for back: float in [-0.2, 0.2]:
				var tip := head + Vector3(side * 0.42, 0.86, back * 1.5)
				s.limb(head + Vector3(side * 0.15, 0.3, back), tip, 0.06, 0.045, Color("b9d19a"))
				s.ball(tip, Vector3.ONE * 0.12, HomeLooks.MILK, Basis.IDENTITY, 7)
				s.ball(tip + Vector3(side * 0.05, 0.02, 0.075), Vector3.ONE * 0.055, Color("3b3342"), Basis.IDENTITY, 6)
		"briar":
			# Everything grows, the roof too.
			for i in 26:
				var at := _roof(h, sin(i * 2.7) * 0.74, PI * 0.5 + sin(i * 1.9) * 0.95)
				s.ball(at, Vector3(0.30, 0.17, 0.28), Color("7fa85a").lightened(0.10 * sin(i * 1.3)), Basis.IDENTITY, 5)
				if i % 3 == 0:
					s.flower(at + Vector3(0, 0.24, 0.10), 0.17, [PAINTS[0], HomeLooks.MILK, PAINTS[4], PAINTS[1]][i / 3 % 4], Color("f2c14e"), Basis(Vector3.RIGHT, 0.7))
			for i in 24:                             # ivy, both sides of the door
				var x := (0.80 + 0.105 * (i % 11)) * (1.0 if i % 2 else -1.0)
				var y := 0.30 + fposmod(i * 0.47, 1.45)
				if absf(x) < h.r.x * 0.97 and Vector2(x - side * 1.18, y - 1.12).length() > 0.44:
					s.ball(Vector3(x, y, _wall(h, x, y) + 0.03), Vector3(0.15, 0.12, 0.05), Color("5f8f4e").lightened(0.10 * (i % 3)), Basis(Vector3.BACK, i * 0.8), 5)
			for x: float in [-1.0, 1.0]:
				_flowers(s, Vector3(x * 1.55, 0.14, z + 0.52), 1.25, 7, PAINTS[0] if x > 0.0 else PAINTS[4])
		"brisk":
			# A mast with everything on it that turns, and a thermometer for the pier to read.
			var mast := _roof(h, side * 0.2, PI * 0.5)
			s.limb(mast - Vector3.UP * 0.2, mast + Vector3.UP * 2.1, 0.06, 0.045, HomeLooks.BARK)
			for i in 5:
				var a := mast + Vector3(-0.10 - i * 0.30, 1.55 - i * 0.045, 0)
				s.limb(a, a - Vector3(0.30, 0.045, 0), 0.23 - i * 0.03, 0.20 - i * 0.03, [PAINTS[0], HomeLooks.MILK][i % 2], false, 10)
			for i in 3:
				var a := TAU * i / 3.0
				var tip := mast + Vector3(cos(a) * 0.42, 2.12, sin(a) * 0.42)
				s.limb(mast + Vector3.UP * 2.12, tip, 0.022, 0.022, HomeLooks.BRASS)
				s.ball(tip, Vector3(0.11, 0.11, 0.11), HomeLooks.BRASS, Basis.IDENTITY, 6)
			var glass := _on_wall(who, h, -side * 0.98, 1.0) + Vector3(0, 0, 0.09)
			s.box(glass + Vector3(0, 0.15, -0.02), Vector3(0.34, 1.35, 0.06), HomeLooks.MILK)
			s.limb(glass + Vector3(0, -0.38, 0.03), glass + Vector3(0, 0.30, 0.03), 0.045, 0.045, PAINTS[0])
			s.limb(glass + Vector3(0, 0.30, 0.03), glass + Vector3(0, 0.72, 0.03), 0.04, 0.04, Color("cfe3e8"))
			s.ball(glass + Vector3(0, -0.42, 0.03), Vector3.ONE * 0.10, PAINTS[0], Basis.IDENTITY, 7)
			_barrel(s, Vector3(-side * 2.1, 0, 0.55), 0.40, 0.78, WOODS[0])
		"stamp":
			# The front is one big letter box.
			s.box(Vector3(0, 2.10, z + 0.05), Vector3(1.6, 0.32, 0.10), HomeLooks.BRASS.darkened(0.05))
			s.box(Vector3(0, 2.10, z + 0.10), Vector3(1.35, 0.13, 0.05), Color("3b3342"))
			s.box(Vector3(0.18, 2.02, z + 0.24), Vector3(0.62, 0.05, 0.36), HomeLooks.MILK, Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.UP, 0.15))
			for i in 5:                              # parcels
				var size: float = [0.52, 0.42, 0.36, 0.46, 0.30][i]
				var at: Vector3 = [Vector3(1.75, 0, 0.62), Vector3(2.25, 0, 0.45), Vector3(1.78, 0.50, 0.60), Vector3(1.30, 0, 0.98), Vector3(2.2, 0.41, 0.45)][i]
				var where := Vector3(-side * at.x, at.y + size * 0.42, z + at.z - 0.2)
				s.box(where, Vector3(size, size * 0.8, size), Color("cfa06c").lightened(0.06 * (i % 3)), Basis(Vector3.UP, 0.3 * i))
				s.box(where, Vector3(size * 1.02, size * 0.82, 0.05), PAINTS[(i + 3) % 6], Basis(Vector3.UP, 0.3 * i))
			# The gull, on its own chimney.
			var perch := _roof(h, side * 0.42, PI * 0.5)
			s.limb(perch - Vector3.UP * 0.2, perch + Vector3.UP * 0.55, 0.05, 0.05, HomeLooks.BARK)
			var gull := perch + Vector3.UP * 0.82
			s.ball(gull, Vector3(0.36, 0.26, 0.24), HomeLooks.MILK, Basis.IDENTITY, 9)
			s.ball(gull + Vector3(side * 0.27, 0.25, 0.05), Vector3(0.19, 0.18, 0.17), HomeLooks.MILK, Basis.IDENTITY, 8)
			s.drop(gull + Vector3(side * 0.42, 0.24, 0.07), gull + Vector3(side * 0.62, 0.20, 0.09), 0.08, 0.07, Color("f2a03c"))
			s.ball(gull + Vector3(side * 0.33, 0.30, 0.19), Vector3.ONE * 0.032, Color("3b3342"), Basis.IDENTITY, 5)
			s.drop(gull + Vector3(side * 0.10, 0.05, 0.20), gull + Vector3(-side * 0.48, 0.02, 0.12), 0.20, 0.07, Color("aab6c4"))
			s.ball(gull + Vector3(side * 0.24, 0.44, 0.04), Vector3(0.17, 0.05, 0.16), paint, Basis.IDENTITY, 7)
		"wisp":
			# A lantern to live in, and more of them outside.
			_glass(s, h, Color("d9d3bf"), 1.006)
			for i in 10:
				var at := _oval(h, i / 10.0, 1.03)
				s.limb(at + Vector3.UP * 1.72, at + Vector3.UP * 2.94, 0.05, 0.05, HomeLooks.BRASS)
			for y: float in [1.74, 2.92]:
				var band: Array = []
				for i in 29:
					band.append(_oval(h, i / 28.0, 1.04) + Vector3.UP * y)
				_line(s, band, 0.075, HomeLooks.BRASS)
			var ring := Vector3(0, top + h.boat.z + 0.36, 0)
			s.ring(ring, Vector2(0.32, 0.32), 0.06, HomeLooks.BRASS, Basis(Vector3.RIGHT, PI * 0.5))
			for i in 2:
				var foot := Vector3([-2.15, 2.0][i], 0, z + [0.75, 1.05][i])
				var high: float = [1.75, 1.35][i]
				s.limb(foot - Vector3.UP * 0.5, foot + Vector3.UP * high, 0.06, 0.05, HomeLooks.BARK)
				s.limb(foot + Vector3.UP * high, foot + Vector3(0.38, high + 0.05, 0), 0.04, 0.03, HomeLooks.BARK)
				s.ball(foot + Vector3(0.38, high - 0.22, 0), Vector3(0.17, 0.21, 0.17), MeshKit.glow([Color("c9d3ff"), Color("ffd9a0")][i], 0.55), Basis.IDENTITY, 8)
				s.ball(foot + Vector3(0.38, high - 0.01, 0), Vector3(0.18, 0.05, 0.18), paint, Basis.IDENTITY, 7)


static func _planks(s: Soft, at: Vector3, n: int) -> void:
	for i in n:
		s.box(at + Vector3(0, 0.06 + 0.085 * (i / 2), (i % 2) * 0.27 - 0.13), Vector3(1.75, 0.075, 0.23), WOODS[i % 3].lightened(0.04 * (i % 2)), Basis(Vector3.UP, 0.05 * sin(i * 2.2)))


## A rail: a chain without the balls in between, a sixth of the triangles.
static func _line(s: Soft, points: Array, r: float, c: Color) -> void:
	for i in points.size() - 1:
		var along: Vector3 = (points[i + 1] - points[i]) * 0.04
		s.limb(points[i] - along, points[i + 1] + along, r, r, c, false, 8)


static func _thread(s: Soft, points: Array) -> void:
	for i in points.size() - 1:
		s.limb(points[i], points[i + 1], 0.014, 0.014, HomeLooks.MILK.darkened(0.08), false, 4)


static func _barrel(s: Soft, at: Vector3, r: float, high: float, wood: Color) -> void:
	s.limb(at - Vector3.UP * 0.3, at + Vector3.UP * high * 0.5, r * 0.88, r, wood, false, 14)
	s.limb(at + Vector3.UP * high * 0.5, at + Vector3.UP * high, r, r * 0.88, wood.lightened(0.05), true, 14)
	for y: float in [0.18, 0.82]:
		s.ring(at + Vector3.UP * high * y, Vector2(r, r) * 0.97, 0.045, HomeLooks.BRASS.darkened(0.15))


static func _bell(s: Soft, at: Vector3, size: float) -> void:
	s.limb(at, at - Vector3.UP * size * 0.3, 0.02, 0.02, HomeLooks.BARK)
	s.ball(at - Vector3.UP * size * 0.75, Vector3(0.62, 0.62, 0.62) * size, HomeLooks.BRASS, Basis.IDENTITY, 8)
	s.limb(at - Vector3.UP * size * 0.8, at - Vector3.UP * size * 1.55, size * 0.62, size * 0.98, HomeLooks.BRASS, false, 12)
	s.ring(at - Vector3.UP * size * 1.55, Vector2(size, size) * 0.98, size * 0.12, HomeLooks.BRASS.lightened(0.1))
	s.ball(at - Vector3.UP * size * 1.62, Vector3.ONE * size * 0.26, Color("6d6470"), Basis.IDENTITY, 6)


# ------------------------------------------------------------------ places

## Where somebody stands who's at home.
static func step(who: String) -> Vector3:
	var h := of(who)
	return Vector3(0.95, 0.0, h.r.y + (1.10 if h.up == 0.0 else 1.75))


static func door(who: String) -> Vector3:
	var h := of(who)
	return Vector3(0.0, 0.95 + h.up, _on_wall(who, h, 0.0, 0.9).z + 0.35)


## Where its light hangs, and where the thing they're proud of stands.
static func lantern(who: String) -> Vector3:
	return _hook(who, of(who)) + Vector3(0, -0.2, 0.5)


static func beside(who: String) -> Vector3:
	var h := of(who)
	return Vector3(_side(who) * (h.r.x + 0.45), 0.0, h.r.y + 1.05)


## What one bumps into.
static func body(who: String, stage: int) -> StaticBody3D:
	var h := of(who)
	var out := StaticBody3D.new()
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	var high: float = h.h + h.up if stage > 1 else 0.9
	for i in 14:
		var at := _oval(h, i / 14.0, 1.02 + h.bulge)
		points.append(at - Vector3.UP * 1.0)
		points.append(at + Vector3.UP * high)
	if stage > 1 and who != "pike":
		for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			points.append(_roof(h, x * 0.72, PI * 0.5))
	shape.points = points
	var col := CollisionShape3D.new()
	col.shape = shape
	out.add_child(col)
	return out
