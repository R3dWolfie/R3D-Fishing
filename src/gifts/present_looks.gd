class_name PresentLooks
## The box, its paper and its bow. Everything stands on the ground at y 0 and is made of soft
## round shapes. The lid is its own part, because it flies off.

const S := 0.84                         # all the numbers below are drawn at this size
const WIDE := 0.40                      # the box; the lid stands out a little
const TALL := 0.27
const LID := 0.445
const LID_FROM := 0.235
const LID_TALL := 0.115
const CARD := Color("fbf1d8")
const INK := Color("5b3a2a")
## Pattern and ribbon for each paper: plain, then the flowers in the order of Items.FLOWERS.
const TRIM := [
	[Color("fff4dc"), Color("d25a4c")], [Color("f2bd58"), Color("6fae9c")], [Color("ffeed8"), Color("fff3dc")],
	[Color("fff6f4"), Color("cf5b86")], [Color("fff7e0"), Color("3f8f8a")], [Color("e6f0ff"), Color("fff0cf")],
	[Color("f1e7ff"), Color("ffd77a")], [Color("fff1e2"), Color("6aa79a")], [Color("f3d9ef"), Color("f7d58c")],
	[Color("fff4d6"), Color("a65c86")],
]

static var _made := {}


static func _mesh(key: String, fill: Callable) -> ArrayMesh:
	if not _made.has(key):
		var s := Soft.new()
		fill.call(s)
		for i in s.verts.size():
			s.verts[i] *= S
		_made[key] = s.commit()
	return _made[key]


static func ribbon(paper: int) -> Color:
	return TRIM[clampi(paper, 0, TRIM.size() - 1)][1]


static func paper(at: int) -> Color:
	var c := Present.paper_colour(at)
	return c.lerp(Color("fff2e0"), 0.10) if at != 1 else Color("f6eedd")


## All of it, tied up.
static func whole(paper_: int, pattern: int) -> ArrayMesh:
	return _mesh("whole%d_%d" % [paper_, pattern], func(s: Soft) -> void:
		_body(s, paper_, pattern)
		_lid(s, paper_, pattern))


static func body(paper_: int, pattern: int) -> ArrayMesh:
	return _mesh("body%d_%d" % [paper_, pattern], func(s: Soft) -> void:
		_body(s, paper_, pattern)
		_inside(s))


static func lid(paper_: int, pattern: int) -> ArrayMesh:
	return _mesh("lid%d_%d" % [paper_, pattern], func(s: Soft) -> void: _lid(s, paper_, pattern))


## Open and waiting: tissue paper peeps out, and the lid leans on the side.
static func empty(paper_: int, pattern: int) -> ArrayMesh:
	return _mesh("empty%d_%d" % [paper_, pattern], func(s: Soft) -> void:
		_body(s, paper_, pattern)
		_inside(s)
		var part := Soft.new()
		_lid(part, paper_, pattern)
		var from := Transform3D(Basis(Vector3.BACK, -1.18), Vector3(WIDE * 0.5 + 0.215, 0.185, 0.0)) * Transform3D(Basis(Vector3.UP, 0.12), Vector3(0, -LID_FROM - LID_TALL * 0.5, 0))
		for i in part.verts.size():
			s.verts.append(from * part.verts[i])
			s.norms.append(from.basis * part.norms[i])
		s.cols.append_array(part.cols))


# ------------------------------------------------------------------ parts

## A box with round edges, its foot at `foot`. With `stripes` every third strip round it is another colour.
static func round_box(s: Soft, foot: Vector3, size: Vector3, bevel: float, c: Color, stripes := Color(0, 0, 0, 0), curve := 3) -> void:
	var half := Vector2(size.x, size.z) * 0.5
	var flat := 8 if stripes.a > 0.0 else 1            # strips on each side
	var rows: Array = []
	var profile: Array = [[0.0, 1.0, 0.0]]
	for i in curve + 1:
		var a := PI * 0.5 * i / curve
		profile.append([bevel * (1.0 - cos(a)), bevel * (1.0 - sin(a)), 1.0])
	for i in curve + 1:
		var a := PI * 0.5 * (curve - i) / curve
		profile.append([size.y - bevel * (1.0 - cos(a)), bevel * (1.0 - sin(a)), 1.0])
	profile.append([size.y, 1.0, 0.0])
	for p: Array in profile:
		var line: Array[Vector3] = []
		for side in 4:
			var turn := Basis(Vector3.UP, -PI * 0.5 * side)
			var along := half.x if side % 2 == 0 else half.y
			var out := half.y if side % 2 == 0 else half.x
			for k in flat + 1:
				var x := lerpf(-(along - bevel), along - bevel, k / float(flat))
				line.append(foot + (turn * Vector3(x, 0, -(out - p[1])) * p[2]) + Vector3.UP * p[0])
			for k in curve - 1:
				var a := PI * 0.5 * (k + 1) / curve
				var r := maxf(bevel * 0.12, bevel - p[1])
				line.append(foot + (turn * Vector3(along - bevel + sin(a) * r, 0, -(out - bevel + cos(a) * r)) * p[2]) + Vector3.UP * p[0])
		rows.append(line)
	var around := flat + curve
	s.sheet(rows, func(i: int, j: int) -> Color:
		var tone := c.darkened(0.10) if i < 2 else c
		return stripes if stripes.a > 0.0 and j % around in [1, 4, 7, 10] and i > 0 and i < profile.size() - 2 else tone, foot + Vector3.UP * size.y * 0.5, true, false)


static func _body(s: Soft, paper_: int, pattern: int) -> void:
	var c := paper(paper_)
	var ink: Color = TRIM[paper_][0]
	round_box(s, Vector3.ZERO, Vector3(WIDE, TALL, WIDE), 0.045, c, ink if pattern == 1 else Color(0, 0, 0, 0))
	var tie := ribbon(paper_)
	round_box(s, Vector3(0, -0.002, 0), Vector3(0.068, TALL - 0.01, WIDE + 0.013), 0.012, tie, Color(0, 0, 0, 0), 2)
	round_box(s, Vector3(0, -0.002, 0), Vector3(WIDE + 0.013, TALL - 0.01, 0.068), 0.012, tie, Color(0, 0, 0, 0), 2)
	if pattern != 1:
		for side in 4:
			for spot: Array in [[-0.115, 0.075, 0.2], [0.105, 0.055, -0.3], [-0.088, 0.168, -0.25], [0.118, 0.150, 0.35]]:
				_mark(s, side, Vector2(spot[0], spot[1]), spot[2] + side, ink, pattern, WIDE * 0.5 + 0.002, side)


static func _lid(s: Soft, paper_: int, pattern: int) -> void:
	var c := paper(paper_).lightened(0.05)
	var ink: Color = TRIM[paper_][0]
	round_box(s, Vector3(0, LID_FROM, 0), Vector3(LID, LID_TALL, LID), 0.042, c, ink if pattern == 1 else Color(0, 0, 0, 0))
	var tie := ribbon(paper_)
	round_box(s, Vector3(0, LID_FROM - 0.004, 0), Vector3(0.072, LID_TALL + 0.010, LID + 0.013), 0.014, tie, Color(0, 0, 0, 0), 2)
	round_box(s, Vector3(0, LID_FROM - 0.004, 0), Vector3(LID + 0.013, LID_TALL + 0.010, 0.072), 0.014, tie, Color(0, 0, 0, 0), 2)
	var top := LID_FROM + LID_TALL
	if pattern == 1:
		for x: float in [-0.150, -0.098, 0.098, 0.150]:
			for z: float in [-0.118, 0.118]:
				s.ball(Vector3(x, top - 0.001, z), Vector3(0.011, 0.004, 0.062), ink, Basis.IDENTITY, 5)
	else:
		for i in 4:
			var at := Vector2(-0.118 if i % 2 else 0.118, -0.112 if i < 2 else 0.112)
			_mark(s, -1, at, i * 1.7, ink, pattern, top + 0.002, i)
	bow(s, Vector3(0, top + 0.002, 0), tie)


## A big soft bow: four fat loops you can look through, two tails and a knot.
static func bow(s: Soft, at: Vector3, tie: Color, big := 1.0) -> void:
	for i in 4:
		var a := PI * 0.25 + PI * 0.5 * i
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var tilt := 0.52 if i % 2 == 0 else 0.36
		var along := out * cos(tilt) + Vector3.UP * sin(tilt)
		var long := (0.092 if i % 2 == 0 else 0.080) * big
		s.ring(at + Vector3.UP * 0.026 * big + along * (long + 0.004), Vector2(long, 0.050 * big), 0.0165 * big, tie.lightened(0.04) if i % 2 == 0 else tie, Basis(along, side, along.cross(side)), 2.7)
	for i in 2:
		var a := PI * (0.5 + i) + 0.42
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var rows: Array = []
		for k in 7:
			var t := k / 6.0
			var line: Array[Vector3] = []
			for j in 3:
				var v := j - 1.0
				var notch := 0.026 * (1.0 - absf(v)) if k == 6 else 0.0
				line.append(at + out * (0.015 + (0.175 - notch) * t) * big + Vector3.UP * (0.030 - 0.022 * t + 0.020 * sin(t * PI)) * big + side * v * (0.018 + 0.020 * t) * big)
			rows.append(line)
		s.sheet(rows, func(_i: int, _j: int) -> Color: return tie.darkened(0.05), at - Vector3.UP * 0.1, false, true)
	s.ball(at + Vector3.UP * 0.036 * big, Vector3(0.040, 0.036, 0.040) * big, tie.darkened(0.08), Basis.IDENTITY, 7)


## One dot, fish or star on a side of the box (0 to 3) or on the lid (-1), cut from flat paper.
static func _mark(s: Soft, side: int, at: Vector2, turn: float, ink: Color, pattern: int, out: float, n: int) -> void:
	var face := Basis(Vector3.UP, -PI * 0.5 * side)
	var put := func(q: Vector2, lift: float) -> Vector3:
		return Vector3(at.x + q.x, out + lift, at.y + q.y) if side < 0 else face * Vector3(at.x + q.x, at.y + q.y, -out - lift)
	var normal := Vector3.UP if side < 0 else face * Vector3.FORWARD
	match pattern:
		0:
			_cut(s, put, normal, Vector2.ZERO, Vector2.ONE * (0.024 if n % 2 else 0.029), 0.0, ink, 0.0)
		2:
			var lean := sin(turn * 3.0) * 0.35 + (PI if n % 2 else 0.0)
			_cut(s, put, normal, Vector2.ZERO, Vector2(0.036, 0.022), lean, ink, 0.0)
			for flip: float in [-1.0, 1.0]:
				_cut(s, put, normal, Vector2(-0.045, 0.010 * flip).rotated(lean), Vector2(0.018, 0.010), lean + PI + 0.75 * flip, ink, 0.0, 6)
			_cut(s, put, normal, Vector2(0.018, 0.005).rotated(lean), Vector2.ONE * 0.0055, 0.0, INK, 0.0015, 6)
		3:
			_cut(s, put, normal, Vector2.ZERO, Vector2.ONE * 0.036, turn, ink, 0.0, 0)


## `sides` 0 is a star.
static func _cut(s: Soft, put: Callable, normal: Vector3, at: Vector2, size: Vector2, turn: float, c: Color, lift: float, sides := 12) -> void:
	var ring := PackedVector2Array()
	if sides == 0:
		ring = Soft.outline(Soft.STAR)
	else:
		for i in sides:
			ring.append(Vector2.from_angle(TAU * i / sides))
	var middle: Vector3 = put.call(at, lift)
	for i in ring.size():
		var p: Vector3 = put.call(at + (ring[i] * size).rotated(turn), lift)
		var q: Vector3 = put.call(at + (ring[(i + 1) % ring.size()] * size).rotated(turn), lift)
		if (q - middle).cross(p - middle).dot(normal) < 0.0:
			var swap := p
			p = q
			q = swap
		s.verts.append_array([middle, p, q])
		s.norms.append_array([normal, normal, normal])
		s.cols.append_array([c, c, c])


## Folded tissue paper, so an open box is never just a dark hole.
static func _inside(s: Soft) -> void:
	s.ball(Vector3(0, TALL - 0.012, 0), Vector3(WIDE * 0.46, 0.012, WIDE * 0.46), Color("e9dcc6"), Basis.IDENTITY, 5)
	for i in 9:
		var a := i * 2.4
		var r := 0.045 + 0.085 * (i % 3) * 0.7
		var at := Vector3(cos(a) * r, TALL + 0.006 + 0.012 * (i % 2), sin(a) * r)
		s.ball(at, Vector3(0.062, 0.040, 0.050), Color("fffaf0").darkened(0.05 * (i % 3)), Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.5), 5)


## The paper tag that hangs down in front, on its string.
static func tag(paper_: int) -> ArrayMesh:
	return _mesh("tag%d" % paper_, func(s: Soft) -> void:
		# A card with round corners, a little thick, so it isn't a floating picture.
		_card(s, Vector2(0.346, 0.178), 0.030, 0.010, CARD)
		s.ring(Vector3(0, 0.071, 0.0), Vector2(0.010, 0.010), 0.0035, ribbon(paper_), Basis(Vector3.RIGHT, PI * 0.5), 1.4)
		s.limb(Vector3(0, 0.073, 0.002), Vector3(0.012, 0.136, 0.040), 0.0035, 0.0035, ribbon(paper_), true, 6))


static func _card(s: Soft, size: Vector2, r: float, thick: float, c: Color) -> void:
	var ring: Array[Vector2] = []
	for corner in 4:
		var mid := Vector2([1, -1, -1, 1][corner] * (size.x * 0.5 - r), [1, 1, -1, -1][corner] * (size.y * 0.5 - r))
		for k in 5:
			ring.append(mid + Vector2.from_angle(PI * 0.5 * (corner + k / 4.0)) * r)
	var rows: Array = []
	for p: Array in [[0.0, -0.5], [1.0, -0.5], [1.0, 0.5], [0.0, 0.5]]:
		var line: Array[Vector3] = []
		for q in ring:
			line.append(Vector3(q.x * p[0], q.y * p[0], thick * p[1]))
		rows.append(line)
	s.sheet(rows, func(i: int, _j: int) -> Color: return c.darkened(0.16) if i == 1 else c, Vector3.ZERO, true, false, true)
