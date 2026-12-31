class_name TunnelLooks
## The aquarium tunnel: one round vault of glass from floor to floor, thin shell white hoops, planks to walk
## on and sand with small things in it along both sides. A cell is made of four quarters, and each
## quarter only asks whether its two sides are open, so straight bits, bends, ends and
## crossings all come out of the same line.

const WIDE := 1.46                 # half of it, where it's widest
const WAIST := 1.1
const TALL := 3.0
const BELLY := -0.3
const WALK := 0.80                 # half of the planks
const SHELL := Color("f6ead2")
const SAND := Color("ecd9ab")
const PLANKS := [Color("dcb587"), Color("d2a878"), Color("dcb587")]
const EDGE := 1.5


static func hoop_color(tier: int) -> Color:
	return [SHELL, ReefLooks.ENAMEL, ReefLooks.CLAY][tier]


## How far out the glass is at a height.
static func out_at(y: float) -> float:
	if y >= WAIST:
		var u := clampf((y - WAIST) / (TALL - WAIST), 0.0, 1.0)
		return WIDE * sqrt(maxf(0.0, 1.0 - u * u))
	var s := clampf((WAIST - y) / (WAIST - BELLY), 0.0, 1.0)
	return WIDE * pow(maxf(0.0, 1.0 - s * s * s * s), 0.25)


## Half the outline as (out, up), from the floor to the top.
static func glass_line() -> PackedVector2Array:
	var out := PackedVector2Array()
	for y: float in [0.02, 0.35, 0.72, WAIST]:
		out.append(Vector2(out_at(y), y))
	for i in range(1, 9):
		var a := PI * 0.5 * i / 8.0
		out.append(Vector2(WIDE * cos(a), WAIST + (TALL - WAIST) * sin(a)))
	return out


static func belly_line() -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(0, BELLY)])
	for x: float in [0.5, 0.95, 1.2]:
		out.append(Vector2(x, WAIST - (WAIST - BELLY) * pow(1.0 - pow(x / WIDE, 4.0), 0.25)))
	out.append(Vector2(out_at(0.02), 0.02))
	return out


## Every sheet a line makes in this cell: rows (one for each point of the line) of [where, which way is out].
static func sheets(mask: int, line: PackedVector2Array, steps := 8) -> Array:
	var out: Array = []
	for d in 4:
		var e := (d + 1) % 4
		var n := ReefLooks._up(ReefShape.way(d), 0)
		var m := ReefLooks._up(ReefShape.way(e), 0)
		var one := mask >> d & 1
		var two := mask >> e & 1
		if not one and not two:
			var rows: Array = []
			for p in line:
				var row: Array = []
				for i in steps + 1:
					var a := PI * 0.5 * i / steps
					var way := n * cos(a) + m * sin(a)
					row.append([way * p.x + Vector3.UP * p.y, way])
				rows.append(row)
			out.append(rows)
			continue
		if one:
			out.append(_arm(line, n, m, two))
		if two:
			out.append(_arm(line, m, n, one))
	return out


## A half of the vault from the middle of the cell to its open side `along`. Where the other side is open
## too it ends on the diagonal, against the other half.
static func _arm(line: PackedVector2Array, along: Vector3, side: Vector3, cut: int) -> Array:
	var rows: Array = []
	for p in line:
		var row: Array = []
		for i in 3:
			row.append([side * p.x + along * lerpf(p.x if cut else 0.0, EDGE, i / 2.0) + Vector3.UP * p.y, side])
		rows.append(row)
	return rows


static func _skin(s: Soft, mask: int, line: PackedVector2Array, paint: Callable, up := false) -> void:
	for rows: Array in sheets(mask, line):
		for i in rows.size() - 1:
			var col: Color = paint.call(i)
			for j in rows[i].size() - 1:
				var p: Array = [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]
				var n: Array[Vector3] = []
				for k in 4:
					var at := i + (1 if k > 1 else 0)
					var run := line[mini(at + 1, line.size() - 1)] - line[maxi(at - 1, 0)]
					n.append(Vector3.UP if up else (p[k][1] * run.y - Vector3.UP * run.x).normalized())
				ReefLooks._face(s, p[0][0], p[1][0], p[2][0], n[0], n[1], n[2], col)
				ReefLooks._face(s, p[0][0], p[2][0], p[3][0], n[0], n[2], n[3], col)


## The outline of an open end, closed: round over the top and under the floor.
static func ring(at: float) -> PackedVector3Array:
	var half := belly_line()
	half.append_array(glass_line().slice(1))
	var out := PackedVector3Array()
	for p in half:
		out.append(Vector3(p.x, p.y, at))
	for i in range(half.size() - 2, 0, -1):
		out.append(Vector3(-half[i].x, half[i].y, at))
	return out


## The pane round a way into something else: from the vault in to the round opening. Glass over the floor,
## solid under it.
static func _pane(s: Soft, mask: int, solid: bool, col: Color) -> void:
	for d in 4:
		if mask >> d & 1 == 0:
			continue
		var turn := Pieces.dir_basis(d)
		var line := ring(-EDGE + 0.03)
		for i in line.size():
			var a := line[i]
			var b := line[(i + 1) % line.size()]
			if (maxf(a.y, b.y) < 0.03) != solid:
				continue
			var middle := Vector3(0, ReefShape.TUBE_Y, a.z)
			var ia := middle + (a - middle).normalized() * minf(ReefShape.TUBE, a.distance_to(middle))
			var ib := middle + (b - middle).normalized() * minf(ReefShape.TUBE, b.distance_to(middle))
			var n := turn * Vector3.FORWARD
			ReefLooks._quad(s, turn * a, turn * b, turn * ib, turn * ia, n, col)
			if solid:
				ReefLooks._quad(s, turn * (a + Vector3.BACK * 0.03), turn * (b + Vector3.BACK * 0.03), turn * (ib + Vector3.BACK * 0.03), turn * (ia + Vector3.BACK * 0.03), -n, col)


## `mask` has a bit for each open side, `ends` for the ones that lead into another kind of room or a door.
static func glass(mask: int, ends: int) -> ArrayMesh:
	return ReefLooks._once("tg%d,%d" % [mask, ends], func(s: Soft) -> void:
		_skin(s, mask, glass_line(), func(_i: int) -> Color: return Color.WHITE)
		_pane(s, ends, false, Color.WHITE))


static func _hoop(s: Soft, turn: Basis, at: float, thick: float, col: Color) -> void:
	var pts := PackedVector3Array()
	var line := glass_line()
	for i in line.size():
		pts.append(turn * Vector3(-line[i].x, line[i].y, at))
	for i in range(line.size() - 2, -1, -1):
		pts.append(turn * Vector3(line[i].x, line[i].y, at))
	ReefLooks.bar(s, pts, thick, col, false, 6)


static func frame(mask: int, ends: int, tier: int) -> ArrayMesh:
	return ReefLooks._once("tf%d,%d,%d" % [mask, ends, tier], func(s: Soft) -> void:
		var hoop := hoop_color(tier)
		var trim := ReefLooks.trim_color(tier)
		_skin(s, mask, belly_line(), func(_i: int) -> Color: return ReefLooks.frame_color(tier))
		_pane(s, ends, true, ReefLooks.frame_color(tier))
		# A round sill along the foot of the glass.
		for rows: Array in sheets(mask, PackedVector2Array([Vector2(out_at(0.04), 0.04)])):
			var pts := PackedVector3Array()
			for p: Array in rows[0]:
				pts.append(p[0])
			ReefLooks.bar(s, pts, 0.075, ReefLooks.frame_color(tier), false, 6)
		for d in 4:
			var turn := Pieces.dir_basis(d)
			if mask >> d & 1:
				if ends >> d & 1:
					_hoop(s, turn, -EDGE + 0.05, 0.075, hoop)
				elif d < 2:
					_hoop(s, turn, -EDGE, 0.06, hoop)        # two tunnels share the hoop between them
				ReefLooks.bar(s, PackedVector3Array([Vector3(0, TALL, 0), turn * Vector3(0, TALL, -EDGE)]), 0.036, trim, false, 5)
			var e := (d + 1) % 4
			var both := (mask >> d & 1) + (mask >> e & 1)
			if both == 1:
				continue
			# Over a crossing the ribs follow the groins, round an end one goes up in the middle.
			var way := ReefLooks._up((ReefShape.way(d) + ReefShape.way(e)), 0)
			if both == 0:
				way = way.normalized()
			var rib := PackedVector3Array()
			for p in glass_line():
				rib.append(way * p.x + Vector3.UP * p.y)
			ReefLooks.bar(s, rib, 0.06 if both == 2 else 0.045, hoop, false, 6)
		if mask in [5, 10]:
			_hoop(s, Pieces.dir_basis(0 if mask == 5 else 1), 0.0, 0.034, hoop)
		elif mask in [1, 2, 4, 8]:
			_hoop(s, Pieces.dir_basis([1, 2, 4, 8].find(mask)), 0.0, 0.045, hoop)
		if not mask in [5, 10]:
			s.ball(Vector3(0, TALL - 0.02, 0), Vector3(0.15, 0.08, 0.15), trim, Basis.IDENTITY, 7))


## Planks in the middle, a brass line with small lights, and sand up to the glass. `look` strews it differently;
## `bare` leaves out what lies there, for a cell with furniture in it.
static func ground(mask: int, look: int, bare: bool, tier: int) -> ArrayMesh:
	return ReefLooks._once("tl%d,%d,%s,%d" % [mask, look, bare, tier], func(s: Soft) -> void:
		var y := ReefLooks.FLOOR
		var boards := PackedVector2Array([Vector2(0, y), Vector2(0.255, y), Vector2(0.27, y), Vector2(0.525, y), Vector2(0.54, y), Vector2(WALK, y)])
		_skin(s, mask, boards, func(i: int) -> Color: return ReefLooks.plain(ReefLooks.GROOVE if i % 2 else PLANKS[i / 2]), true)
		var foot := out_at(0.09)
		_skin(s, mask, PackedVector2Array([Vector2(WALK, y - 0.01), Vector2(0.93, 0.034), Vector2(1.08, 0.03), Vector2(1.2, 0.055), Vector2(foot, 0.10)]), func(_i: int) -> Color: return ReefLooks.plain(SAND), true)
		var line := sheets(mask, PackedVector2Array([Vector2(WALK, y + 0.012)]))
		for rows: Array in line:
			var pts := PackedVector3Array()
			for p: Array in rows[0]:
				pts.append(p[0])
			ReefLooks.bar(s, pts, 0.028, ReefLooks.trim_color(tier), false, 5)
			var gap := 0.18
			for i in pts.size() - 1:
				var long := pts[i].distance_to(pts[i + 1])
				while gap < long:
					s.ball(pts[i].lerp(pts[i + 1], gap / long) + Vector3.UP * 0.035, Vector3.ONE * 0.036, MeshKit.glow(Color("ffdf9a"), 0.95), Basis.IDENTITY, 5)
					gap += 0.5
				gap -= long
		if bare:
			return
		var rng := RandomNumberGenerator.new()
		rng.seed = 41 + look * 17 + mask
		for rows: Array in sheets(mask, PackedVector2Array([Vector2(1.05, 0.03), Vector2(1.2, 0.06)])):
			for i in 2:
				var a: Vector3 = rows[0][0][0]
				var b: Vector3 = rows[0][-1][0]
				if a.distance_to(b) < 0.3:
					continue
				var t := (i + rng.randf_range(0.25, 0.75)) / 2.0
				var at: Vector3
				if rows[0].size() > 3:                        # round an end
					at = (rows[rng.randi() % 2][roundi(t * (rows[0].size() - 1))][0] as Vector3)
				else:
					at = a.lerp(b, t) + (rows[0][0][1] as Vector3) * rng.randf_range(0.0, 0.12)
				_strew(s, at, rng))


static func _strew(s: Soft, at: Vector3, rng: RandomNumberGenerator) -> void:
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	match rng.randi() % 5:
		0:                                            # a starfish
			var tone: Color = [Color("f08a6a"), Color("f6c06a"), Color("b7a2dc")][rng.randi() % 3]
			for j in 5:
				var a := turn * Vector3.FORWARD.rotated(Vector3.UP, TAU * j / 5.0)
				s.limb(at + Vector3.UP * 0.025, at + a * 0.115 + Vector3.UP * 0.012, 0.038, 0.016, tone, true, 6)
		1:                                            # a coral twig
			var tone: Color = [ReefLooks.CORAL, Color("f2a0b4"), Color("f6c56e")][rng.randi() % 3]
			for j in 4:
				var a := turn * Vector3(cos(j * 1.7) * 0.5, 1.0, sin(j * 1.7) * 0.5).normalized()
				var high := rng.randf_range(0.15, 0.26)
				s.limb(at, at + a * high, 0.032, 0.024, tone, true, 6)
				s.ball(at + a * high, Vector3.ONE * 0.034, tone.lightened(0.2), Basis.IDENTITY, 5)
		2:                                            # a shell, half in the sand
			for j in 5:
				var b := (j - 2) * 0.42
				s.ball(at + turn * Vector3(sin(b) * 0.06, 0.02, -cos(b) * 0.05), Vector3(0.026, 0.028, 0.075), ReefLooks.CREAM if j % 2 else Color("f3b3a2"), turn * Basis(Vector3.UP, -b), 5)
		3:                                            # round stones
			for j in 3:
				var big := rng.randf_range(0.05, 0.09)
				s.ball(at + turn * Vector3(j * 0.11 - 0.11, big * 0.4, (j % 2) * 0.07), Vector3(big, big * 0.7, big * 0.9), ReefLooks.STONE.lightened(rng.randf_range(0.0, 0.25)), Basis.IDENTITY, 6)
		4:                                            # sea grass
			for j in 5:
				var a := turn * Vector3((j - 2) * 0.035, 0, 0.02 * (j % 2))
				s.drop(at + a + Vector3.UP * 0.0, at + a * 1.9 + Vector3(0, rng.randf_range(0.16, 0.30), 0.03), 0.035, 0.014, Color("6fb488").lightened(rng.randf_range(0.0, 0.16)))


## One piece by itself, as the hammer and the pack show it.
static func whole() -> Array:
	return [frame(5, 0, 0), ground(5, 1, false, 0)]
