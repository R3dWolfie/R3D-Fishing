class_name BoatHouse
## The neighbours' houses. They came in a rowing boat, and the boat is the roof: first it lies on the
## beach with one side propped up, then it goes up on posts, and the walls grow in under it.

const DAYS := 3                            # until it's done
const LONG := 2.72                         # half the boat, bow to stern
const WIDE := 1.86
const TALL := 1.30                         # the hull, rim to keel
const EAVES := 2.02                        # where the rim is once the house stands
const WALL := Vector2(2.02, 1.42)
const RISE := [0.0, 1.02, EAVES, EAVES]    # the rim, day by day
const WALLS := [0.0, 0.0, 0.84, EAVES + 0.42]
const DOOR := Vector3(0.0, 0.0, WALL.y + 0.12)
const STEP := Vector3(0.95, 0.0, WALL.y + 1.10)      # where somebody stands who's at home
const WOODS := [Color("d9a469"), Color("e8d3ac"), Color("c98f63"), Color("b9c4a6")]


static func mesh(who: String, stage: int) -> ArrayMesh:
	return TidyLooks.mesh("boat_house_%s_%d" % [who, stage], func(k: MeshKit) -> void:
		var s := Soft.new()
		_build(k, s, who, stage)
		TidyLooks.join(k, s))


## The window and the lantern while somebody is up in the evening.
static func lit(who: String) -> ArrayMesh:
	return TidyLooks.mesh("boat_house_lit_" + who, func(k: MeshKit) -> void:
		var s := Soft.new()
		var side := _side(who)
		s.ball(_window_at(side) + Vector3(0, 0, 0.055), Vector3(0.265, 0.265, 0.05), MeshKit.glow(Color("ffdf9c"), 0.95), Basis.IDENTITY, 8)
		s.ball(Vector3(-side * 0.72, 1.55, WALL.y + 0.36), Vector3(0.085, 0.11, 0.085), MeshKit.glow(Color("ffd27f"), 1.0), Basis.IDENTITY, 7)
		TidyLooks.join(k, s))


static func _side(who: String) -> float:
	return 1.0 if who.hash() % 2 else -1.0


static func _window_at(side: float) -> Vector3:
	var x := side * 1.18
	return Vector3(x, 1.12, _wall(x, 1.12))


## How far out the front wall is at x.
static func _wall(x: float, y: float) -> float:
	return WALL.y * sqrt(maxf(0.0, 1.0 - pow(absf(x) / WALL.x, 2.6))) * (1.0 + 0.05 * sin(y / EAVES * PI))


static func _build(k: MeshKit, s: Soft, who: String, stage: int) -> void:
	var row: Dictionary = NeighbourPeople.PEOPLE[who]
	var paint := Wardrobe.color(row.dye)
	var wood: Color = WOODS[who.hash() / 7 % WOODS.size()]
	var side := _side(who)
	if stage == 0:
		# One side on the ground, the other on a stick, and a blanket to sleep on.
		var tip := Transform3D(Basis(Vector3.RIGHT, -0.30), Vector3(0, 0.36, 0))
		_hull(s, paint, tip)
		s.limb(Vector3(0.9, -0.1, 1.72), Vector3(0.86, 0.86, 1.62), 0.05, 0.045, HomeLooks.BARK)
		s.box(Vector3(-0.35, 0.05, 0.55), Vector3(1.9, 0.09, 0.95), paint.lightened(0.45))
		s.ball(Vector3(-1.12, 0.17, 0.55), Vector3(0.24, 0.11, 0.32), HomeLooks.MILK)
		_planks(s, Vector3(side * 2.9, 0, 1.7), 7)
		return
	_floor(s, wood)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var foot := Vector3(x * WALL.x * 0.66, 0.1, z * WALL.y * 0.62)
			s.limb(foot - Vector3.UP * 1.2, Vector3(foot.x, RISE[stage] + 0.34, foot.z), 0.085, 0.075, HomeLooks.BARK.lightened(0.12))
	if WALLS[stage] > 0.0:
		_walls(s, wood, WALLS[stage], stage)
	_hull(s, paint, Transform3D(Basis.IDENTITY, Vector3(0, RISE[stage], 0)))
	if stage < DAYS:
		_planks(s, Vector3(side * 3.0, 0, 1.9), 5 if stage == 1 else 3)
		s.box(Vector3(side * 1.6, 0.42, 2.25), Vector3(1.3, 0.07, 0.3), wood.lightened(0.1), Basis(Vector3.UP, 0.2))
		for x: float in [-0.42, 0.42]:
			s.limb(Vector3(side * 1.6 + x, -0.1, 2.25 - x * 0.2), Vector3(side * 1.6 + x, 0.4, 2.25 - x * 0.2), 0.045, 0.04, HomeLooks.BARK)
		return
	_front(k, s, paint, side)


static func _floor(s: Soft, wood: Color) -> void:
	# Stones all round, down to wherever the hill is, and the boards on them.
	for i in 14:
		var a := TAU * i / 14.0
		var at := Vector3(cos(a) * WALL.x * 0.98, -0.06, sin(a) * WALL.y * 0.98)
		s.ball(at - Vector3.UP * 0.28, Vector3(0.44, 0.52, 0.36), HomeLooks.STONE.darkened(0.05 * (i % 3)), Basis(Vector3.UP, -a), 7)
	var rows: Array = []
	for y: Array in [[-1.3, 0.90], [0.10, 1.02], [0.17, 1.05], [0.20, 0.98], [0.20, 0.0]]:
		var ring: Array[Vector3] = []
		for j in 28:
			ring.append(_oval(j / 28.0, y[1]) + Vector3.UP * float(y[0]))
		rows.append(ring)
	s.sheet(rows, func(i: int, j: int) -> Color: return HomeLooks.STONE.darkened(0.22) if i == 0 else wood.darkened(0.16 + 0.05 * (j % 2)), Vector3(0, -0.4, 0))


static func _oval(turn: float, size: float) -> Vector3:
	var a := turn * TAU
	var c := cos(a)
	var z := sin(a)
	return Vector3(signf(c) * pow(absf(c), 0.77) * WALL.x * size, 0, signf(z) * pow(absf(z), 0.77) * WALL.y * size)


## Upright boards, a little rounder in the middle.
static func _walls(s: Soft, wood: Color, high: float, stage: int) -> void:
	var rows: Array = []
	var steps := 6
	for i in steps + 1:
		var y := 0.16 + (high - 0.16) * i / steps
		var ring: Array[Vector3] = []
		for j in 44:
			# While it's being built the boards end where they end.
			var up := y - (0.0 if stage == BoatHouse.DAYS else 0.22 * (y / high) * absf(sin(j * 2.4)))
			ring.append(_oval(j / 44.0, 1.0 + 0.05 * sin(y / EAVES * PI)) + Vector3.UP * up)
		rows.append(ring)
	s.sheet(rows, func(_i: int, j: int) -> Color: return wood.lightened([0.0, 0.07, 0.02, 0.11][j / 2 % 4]), Vector3(0, high * 0.5, 0))


## The boat, keel up. `at` moves the middle of its rim.
static func _hull(s: Soft, paint: Color, at: Transform3D) -> void:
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
			line.append(at * _hull_at(j / 24.0 * 2.0 - 1.0, c.x, c.y))
		rows.append(line)
	var count := rows.size()
	s.sheet(rows, func(i: int, _j: int) -> Color:
		var n := (i if i < count / 2 else count - 1 - i) / 2
		return HomeLooks.MILK.lerp(paint, 0.14) if n == 0 else paint.lightened(0.05 * (n % 2)).darkened(0.03 * n), at * Vector3(0, 0.2, 0), false, true)
	var rail := HomeLooks.HONEY.lightened(0.08)
	for z: float in [0.0, PI]:
		var points: Array = []
		var radii: Array = []
		for j in 17:
			points.append(at * _hull_at(j / 16.0 * 2.0 - 1.0, z, 0.03))
			radii.append(0.078)
		s.chain(points, radii, func(_n: int) -> Color: return rail)
	var keel: Array = []
	var thick: Array = []
	for j in 17:
		keel.append(at * (_hull_at(j / 16.0 * 2.0 - 1.0, PI * 0.5, 0.0) + Vector3.UP * 0.05))
		thick.append(0.085)
	s.chain(keel, thick, func(_n: int) -> Color: return rail.darkened(0.12))
	for x: float in [-1.0, 1.0]:
		s.ball(at * (_hull_at(x, 0.0, 0.0) + Vector3(x * 0.03, 0.03, 0)), Vector3(0.13, 0.16, 0.13), rail.darkened(0.12), Basis.IDENTITY, 7)


## A point of the hull: `x` from stern to bow, `t` round from one rim (0) over the keel to the other (PI).
static func _hull_at(x: float, t: float, out: float) -> Vector3:
	var full := maxf(0.0, 1.0 - pow(absf(x), 2.5))
	var half := WIDE * pow(full, 0.72)
	var rim := -0.34 * x * x
	var keel := TALL * pow(full, 0.42) + 0.02
	var up := maxf(0.0, sin(t))
	var over := cos(t)
	var p := Vector3(x * LONG, rim + (keel - rim) * pow(up, 0.86), signf(over) * pow(absf(over), 0.80) * half)
	return p + Vector3(0, up, over).normalized() * out


static func _front(k: MeshKit, s: Soft, paint: Color, side: float) -> void:
	var z := WALL.y * 1.03
	var door := paint.lerp(Color("5f4a43"), 0.42) if paint.get_luminance() > 0.35 else paint.lightened(0.22)
	# A round-topped door in its frame, a step, and a bell to ring.
	s.ball(Vector3(0, 0.92, z), Vector3(0.55, 0.88, 0.10), HomeLooks.HONEY.darkened(0.10), Basis.IDENTITY, 10)
	s.ball(Vector3(0, 0.90, z + 0.045), Vector3(0.46, 0.78, 0.09), door, Basis.IDENTITY, 10)
	s.ball(Vector3(0, 1.22, z + 0.115), Vector3(0.14, 0.14, 0.035), MeshKit.glow(Color("ffe6b0"), 0.25), Basis.IDENTITY, 7)
	s.ring(Vector3(0, 1.22, z + 0.125), Vector2(0.15, 0.15), 0.025, HomeLooks.BRASS, Basis(Vector3.RIGHT, PI * 0.5))
	s.ball(Vector3(-side * 0.29, 0.86, z + 0.16), Vector3.ONE * 0.05, HomeLooks.BRASS, Basis.IDENTITY, 6)
	s.ball(Vector3(0, 0.02, z + 0.46), Vector3(0.78, 0.17, 0.46), HomeLooks.STONE.lightened(0.10), Basis.IDENTITY, 8)
	# A porthole.
	var at := _window_at(side)
	s.ball(at, Vector3(0.36, 0.36, 0.07), HomeLooks.BRASS.darkened(0.05), Basis.IDENTITY, 9)
	s.ball(at + Vector3(0, 0, 0.04), Vector3(0.27, 0.27, 0.05), Color("86b7c4"), Basis.IDENTITY, 8)
	for turn: float in [0.0, PI * 0.5]:
		s.limb(at + Vector3(cos(turn), sin(turn), 0) * 0.27 + Vector3(0, 0, 0.10), at - Vector3(cos(turn), sin(turn), 0) * 0.27 + Vector3(0, 0, 0.10), 0.022, 0.022, HomeLooks.HONEY)
	# A box of flowers under it.
	s.box(at + Vector3(0, -0.47, 0.12), Vector3(0.74, 0.17, 0.2), HomeLooks.HONEY.darkened(0.2))
	for i in 5:
		var up := at + Vector3((i - 2) * 0.15, -0.31 + 0.04 * (i % 2), 0.13)
		s.ball(up - Vector3.UP * 0.05, Vector3(0.09, 0.07, 0.08), Color("6f9f58"), Basis.IDENTITY, 5)
		s.ball(up + Vector3(0, 0.05, 0.03), Vector3.ONE * 0.058, [paint.lightened(0.35), HomeLooks.MILK, Color("f2c14e")][i % 3], Basis.IDENTITY, 5)
	# The lantern on its hook, and the oars, which nobody needs for a while.
	var hook := Vector3(-side * 0.72, 1.74, z)
	s.limb(hook, hook + Vector3(0, 0.05, 0.27), 0.022, 0.02, HomeLooks.BARK)
	s.limb(hook + Vector3(0, 0.05, 0.27), hook + Vector3(0, -0.06, 0.27), 0.014, 0.014, HomeLooks.BARK)
	s.ball(hook + Vector3(0, -0.08, 0.27), Vector3(0.10, 0.035, 0.10), HomeLooks.BRASS, Basis.IDENTITY, 6)
	s.ball(hook + Vector3(0, -0.19, 0.27), Vector3(0.078, 0.10, 0.078), Color("f3e2b8"), Basis.IDENTITY, 6)
	s.ball(hook + Vector3(0, -0.30, 0.27), Vector3(0.09, 0.03, 0.09), HomeLooks.BRASS, Basis.IDENTITY, 6)
	for i in 2:
		var x := -side * (1.32 + 0.24 * i)
		var foot := Vector3(x - side * 0.1, 0.05, _wall(x, 0.4) + 0.34)
		var top := Vector3(x + side * 0.08, 1.72, _wall(x, 1.7) + 0.05)
		s.limb(foot, top, 0.036, 0.032, HomeLooks.HONEY)
		s.ball(foot.lerp(top, 0.10), Vector3(0.11, 0.27, 0.035), HomeLooks.MILK.lerp(paint, 0.25), Basis(Vector3.BACK, side * 0.1), 7)
	# A stovepipe through the planks.
	var pipe := _hull_at(-side * 0.36, PI * 0.5 + 0.55, 0.0) + Vector3.UP * EAVES
	s.limb(pipe - Vector3.UP * 0.2, pipe + Vector3.UP * 0.62, 0.10, 0.10, Color("6d6470"))
	s.ring(pipe + Vector3.UP * 0.06, Vector2(0.13, 0.13), 0.04, HomeLooks.BRASS)
	s.ball(pipe + Vector3.UP * 0.76, Vector3(0.19, 0.06, 0.19), Color("5c5560"), Basis.IDENTITY, 7)


static func pipe_top(who: String) -> Vector3:
	return _hull_at(-_side(who) * 0.36, PI * 0.5 + 0.55, 0.0) + Vector3.UP * (EAVES + 0.86)


static func _planks(s: Soft, at: Vector3, n: int) -> void:
	for i in n:
		s.box(at + Vector3(0, 0.06 + 0.085 * (i / 2), (i % 2) * 0.27 - 0.13), Vector3(1.75, 0.075, 0.23), WOODS[i % 3].lightened(0.04 * (i % 2)), Basis(Vector3.UP, 0.05 * sin(i * 2.2)))


## What one bumps into.
static func body(stage: int) -> StaticBody3D:
	var out := StaticBody3D.new()
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	var size := 1.02 if stage > 0 else 1.0
	for i in 14:
		var at := _oval(i / 14.0, size)
		points.append(at - Vector3.UP * 1.0)
		points.append(at + Vector3.UP * (EAVES if stage > 1 else 0.9))
	if stage > 1:
		for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			points.append(_hull_at(x * 0.72, PI * 0.5, 0.0) + Vector3.UP * EAVES)
	shape.points = points
	var col := CollisionShape3D.new()
	col.shape = shape
	out.add_child(col)
	return out


## Where its light hangs, and where the thing they're proud of stands.
static func lantern(who: String) -> Vector3:
	return Vector3(-_side(who) * 0.72, 1.55, WALL.y + 0.75)


static func beside(who: String) -> Vector3:
	return Vector3(_side(who) * 2.35, 0.0, WALL.y + 0.55)
