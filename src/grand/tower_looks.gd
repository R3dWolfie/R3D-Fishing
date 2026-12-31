class_name TowerLooks
## Your own lighthouse, short and fat: a flared foot of round stones, thick walls with real windows, planks
## that wind up inside, and a room of glass with a balcony round it on top. Angles go round from the door,
## which is at the front (+Z).

const FLOOR := 0.36                # inside, over the ground
const TOP := 8.60                  # the balcony and the lamp room
const INNER := 1.82                # the round of the room
const POST := 0.26                 # the post the stairs wind round
const BALCONY := 3.08
const STEP := 15.0                 # degrees in one piece of wall, and in one step
const RISE := 3.0                  # up in one full round
const FROM := 40.0                 # the first step, a little past the door
const TO := FROM + (TOP - FLOOR) / RISE * 360.0
const LANDING := 100.0             # of the lamp room has a floor, the stairs come up in the rest
const EAVES := TOP + 2.42
const PEAK := EAVES + 1.72
const DOOR_TALL := 2.28
const LAMP := TOP + 1.50

const WALL := Color("f7ecd6")
const BAND := Color("4f9a96")
const STONE := Color("a29a93")
const INSIDE := Color("f3dfbc")
const CAP := Color("df7f66")
const OAK := Color("b57c52")
const PALE := Color("d8ab78")
const DARK := Color("6b4537")
const BRASS := Color("e2b15c")
const PANE := Color("bfe9ea")

## Windows along the stairs: [how far round, counted on from the first step, of its middle]
const WINDOWS := [195.0, 420.0, 645.0, 870.0]


static func way(degrees: float) -> Vector3:
	var a := deg_to_rad(degrees)
	return Vector3(sin(a), 0, cos(a))


static func at(degrees: float, r: float, y: float) -> Vector3:
	return way(degrees) * r + Vector3.UP * y


## The height of the stairs that far round.
static func stair(degrees: float) -> float:
	return FLOOR + RISE * (degrees - FROM) / 360.0


## How far out the wall is.
static func outer(y: float) -> float:
	return 2.04 + 0.16 * pow(clampf(1.0 - y / 8.6, 0.0, 1.0), 1.2) + 0.42 * pow(clampf(1.0 - y / 2.4, 0.0, 1.0), 2.0)


## [from, to] of the open bits in one piece of wall.
static func holes(piece: int) -> Array:
	var middle := (piece + 0.5) * STEP
	if absf(wrapf(middle, -180.0, 180.0)) < STEP:
		return [[FLOOR, DOOR_TALL + FLOOR]]
	for t: float in WINDOWS:
		if absf(wrapf(middle - t, -180.0, 180.0)) < STEP:
			var y := stair(t) + 0.92
			return [[y, y + 0.92]]
	return []


static func _color(y: float) -> Color:
	if y < 0.62:
		return STONE
	return BAND if y > 3.1 and y < 4.5 or y > 6.0 and y < 7.4 else WALL


## The wall from outside, and what sits in it.
static func _walls(k: MeshKit) -> void:
	var levels: Array[float] = [-1.7, 0.0, 0.3, 0.62, 1.0, 1.5, 2.1, 3.1, 4.5, 6.0, 7.4, TOP - 0.18]
	for i in int(360.0 / STEP):
		var a := i * STEP
		var b := a + STEP
		var cut := holes(i)
		var ys := levels.duplicate()
		for hole: Array in cut:
			for y: float in hole:
				ys.append(y)
		ys.sort()
		for j in ys.size() - 1:
			var low: float = ys[j]
			var high: float = ys[j + 1]
			if high - low < 0.001 or cut.any(func(h: Array) -> bool: return low > h[0] - 0.01 and high < h[1] + 0.01):
				continue
			var r0 := outer(maxf(low, 0.0))
			var r1 := outer(maxf(high, 0.0))
			k.quad_out(at(a, r0, low), at(b, r0, low), at(b, r1, high), at(a, r1, high), _color((low + high) * 0.5), Vector3(0, (low + high) * 0.5, 0))
	# Round stones along the foot.
	for i in 22:
		var a := i * 360.0 / 22.0 + 4.0 * sin(i * 2.4)
		if absf(wrapf(a, -180.0, 180.0)) < 19.0:
			continue
		var big := 0.24 + 0.07 * sin(i * 3.7)
		k.blob(at(a, 2.60, 0.08), Vector3(big * 1.25, big, big * 1.1), STONE.darkened(0.06 + 0.07 * (i % 3)), 6, 10)
	# A step on each side of the threshold.
	for i in 2:
		Homely._soft(k, Vector3(0, FLOOR - 0.18 * (i + 1) - 0.41, 2.62 + i * 0.36), Vector3(1.66 + i * 0.26, 0.82, 0.62), 0.07, STONE.lightened(0.10 - 0.04 * i))


## The inside of the wall, and the sides of every opening in it.
static func _lining(k: MeshKit) -> void:
	for i in int(360.0 / STEP):
		var a := i * STEP
		var b := a + STEP
		var cut := holes(i)
		var ys: Array[float] = [FLOOR, TOP - 0.18]
		for hole: Array in cut:
			for y: float in hole:
				ys.append(y)
		ys.sort()
		for j in ys.size() - 1:
			if ys[j + 1] - ys[j] < 0.001 or cut.any(func(h: Array) -> bool: return ys[j] > h[0] - 0.01 and ys[j + 1] < h[1] + 0.01):
				continue
			var mid := at((a + b) * 0.5, 9.0, (ys[j] + ys[j + 1]) * 0.5)
			var tall := ceili((ys[j + 1] - ys[j]) / 1.4)
			for n in tall:                     # not one long strip: lamps light it by its corners
				var y0 := lerpf(ys[j], ys[j + 1], float(n) / tall)
				var y1 := lerpf(ys[j], ys[j + 1], float(n + 1) / tall)
				k.quad_out(at(a, INNER, y0), at(b, INNER, y0), at(b, INNER, y1), at(a, INNER, y1), INSIDE, mid)
		for hole: Array in cut:
			for y: float in hole:
				k.quad_out(at(a, INNER, y), at(b, INNER, y), at(b, outer(y), y), at(a, outer(y), y), PALE, at((a + b) * 0.5, 2.0, y + (-1.0 if y == hole[0] else 1.0)))
			for s in 2:
				var e := a if s == 0 else b
				if not holes(posmod(i + (-1 if s == 0 else 1), int(360.0 / STEP))).is_empty():
					continue
				k.quad_out(at(e, INNER, hole[0]), at(e, outer(hole[0]), hole[0]), at(e, outer(hole[1]), hole[1]), at(e, INNER, hole[1]), PALE, at(e + (-9.0 if s == 0 else 9.0), 2.0, (hole[0] + hole[1]) * 0.5))


## Chubby frames round the openings, outside and inside.
static func _frames(k: MeshKit, inside: bool) -> void:
	for n in WINDOWS.size() + 1:
		var middle: float = 0.0 if n == 0 else WINDOWS[n - 1]
		var low := FLOOR if n == 0 else stair(middle) + 0.92
		var high := DOOR_TALL + FLOOR if n == 0 else low + 0.92
		var line: Array[Vector3] = []
		for p: Vector2 in [Vector2(-1, 0), Vector2(-1, 0.5), Vector2(-1, 0.88), Vector2(-0.95, 0.96), Vector2(-0.84, 1.0), Vector2(0, 1.0), Vector2(0.84, 1.0), Vector2(0.95, 0.96), Vector2(1, 0.88), Vector2(1, 0.5), Vector2(1, 0)]:
			var y := lerpf(low, high, p.y)
			line.append(at(middle + p.x * STEP, INNER - 0.01 if inside else outer(y) + 0.02, y))
		Homely._path(k, line, 0.055 if inside else 0.085, OAK if n == 0 or inside else BRASS)
		if n > 0 and not inside:
			var turn := Basis(Vector3.UP, deg_to_rad(middle))
			Homely._soft(k, at(middle, outer(low) + 0.08, low - 0.05), Vector3(1.26, 0.13, 0.26), 0.055, WALL.darkened(0.05), turn)
			for i in 5:
				k.blob(at(middle, outer(low) + 0.10, low + 0.09) + turn * Vector3(-0.44 + i * 0.22, 0.02 * (i % 2), 0), Vector3(0.085, 0.075, 0.075), [CAP, Color("f3b95f"), Color("f6efe0")][i % 3], 6, 10)
				k.blob(at(middle, outer(low) + 0.09, low + 0.02) + turn * Vector3(-0.40 + i * 0.2, 0, 0.02), Vector3(0.10, 0.06, 0.08), Color("6fa86a"), 5, 9)


static func _panes(k: MeshKit) -> void:
	for t: float in WINDOWS:
		var low := stair(t) + 0.92
		var r := lerpf(INNER, outer(low), 0.55)
		k.quad_out(at(t - STEP, r, low), at(t + STEP, r, low), at(t + STEP, r, low + 0.92), at(t - STEP, r, low + 0.92), PANE, Vector3(0, low, 0))
	for i in int(360.0 / STEP):
		if absf(wrapf((i + 0.5) * STEP, -180.0, 180.0)) < STEP:
			continue
		var a := i * STEP
		k.quad_out(at(a, 1.90, TOP + 0.46), at(a + STEP, 1.90, TOP + 0.46), at(a + STEP, 1.90, EAVES), at(a, 1.90, EAVES), PANE, Vector3(0, EAVES, 0))


## Balcony, rail, lamp room and roof.
static func _crown(k: MeshKit) -> void:
	var n := int(360.0 / STEP)
	for i in n:
		var a := i * STEP
		var b := a + STEP
		var mid := (a + b) * 0.5
		# The ring you walk on, and a round edge with brackets under it.
		k.quad_out(at(a, INNER - 0.02, TOP), at(b, INNER - 0.02, TOP), at(b, BALCONY, TOP), at(a, BALCONY, TOP), PALE if i % 2 else OAK.lightened(0.16), at(mid, 2.2, TOP - 1.0))
		k.quad_out(at(a, INNER - 0.02, TOP - 0.18), at(b, INNER - 0.02, TOP - 0.18), at(b, BALCONY, TOP - 0.18), at(a, BALCONY, TOP - 0.18), OAK, at(mid, 2.2, TOP + 1.0))
		if i % 2 == 0:
			Homely._path(k, [at(a, outer(7.3), 7.45), at(a, 2.36, 7.90), at(a, 2.86, 8.36)] as Array[Vector3], 0.075, WALL.darkened(0.06))
			k.rod(at(a, BALCONY - 0.09, TOP), at(a, BALCONY - 0.09, TOP + 0.92), 0.042, 0.036, 8, WALL)
			k.blob(at(a, BALCONY - 0.09, TOP + 1.0), Vector3.ONE * 0.062, BRASS, 6, 10)
		else:
			k.rod(at(a, BALCONY - 0.09, TOP), at(a, BALCONY - 0.09, TOP + 0.9), 0.022, 0.022, 7, WALL)
		if absf(wrapf(mid, -180.0, 180.0)) >= STEP:
			# A low wall under the glass.
			k.quad_out(at(a, 1.98, TOP), at(b, 1.98, TOP), at(b, 1.95, TOP + 0.46), at(a, 1.95, TOP + 0.46), BAND, Vector3(0, TOP, 0))
			k.quad_out(at(a, 1.82, TOP - 0.18), at(b, 1.82, TOP - 0.18), at(b, 1.82, TOP + 0.46), at(a, 1.82, TOP + 0.46), INSIDE, at(mid, 9.0, TOP))
			k.quad_out(at(a, 1.82, TOP + 0.46), at(b, 1.82, TOP + 0.46), at(b, 1.95, TOP + 0.46), at(a, 1.95, TOP + 0.46), PALE, at(mid, 1.9, TOP))
		if i % 2 == 1:
			k.rod(at(a, 1.90, TOP + (0.0 if absf(wrapf(a, -180.0, 180.0)) < 20.0 else 0.44)), at(a, 1.90, EAVES + 0.05), 0.05, 0.05, 8, WALL)
	for row: Array in [[BALCONY, TOP - 0.09, 0.12, WALL], [BALCONY - 0.09, TOP + 0.93, 0.046, BAND], [BALCONY - 0.09, TOP + 0.48, 0.022, BRASS], [1.90, EAVES, 0.085, WALL]]:
		Homely._hoop(k, Vector3(0, row[1], 0), row[0], row[2], row[3], Basis.IDENTITY, 36)
	for s: float in [-1.0, 1.0]:
		k.rod(at(s * STEP, 1.90, TOP), at(s * STEP, 1.90, EAVES), 0.066, 0.066, 9, OAK)
	# A round cap like a mushroom, with a ball and a fish that points into the wind.
	var line := [[2.36, EAVES + 0.06], [2.40, EAVES + 0.16], [2.22, EAVES + 0.42], [1.78, EAVES + 0.82], [1.12, EAVES + 1.22], [0.42, EAVES + 1.50], [0.0, EAVES + 1.60]]
	for j in line.size() - 1:
		for i in 36:
			var a := i * 10.0
			k.quad_out(at(a, line[j][0], line[j][1]), at(a + 10.0, line[j][0], line[j][1]), at(a + 10.0, line[j + 1][0], line[j + 1][1]), at(a, line[j + 1][0], line[j + 1][1]), CAP, Vector3(0, EAVES, 0))
	for i in 36:
		k.quad_out(at(i * 10.0, 0.0, EAVES + 0.10), at(i * 10.0 + 10.0, 0.0, EAVES + 0.10), at(i * 10.0 + 10.0, 2.38, EAVES + 0.08), at(i * 10.0, 2.38, EAVES + 0.08), INSIDE, Vector3(0, EAVES + 9.0, 0))
	for i in 9:
		for j: int in [1, 2, 3]:
			var a := i * 40.0 + j * 17.0
			var p: Array = line[j]
			if j == 1 or (i + j) % 2 == 0:
				var out := Basis(Vector3.UP, deg_to_rad(a)) * Basis(Vector3.RIGHT, [0.0, -0.25, -0.62, -0.95][j])
				k.blob(at(a, p[0], p[1]) + out * Vector3(0, 0, -0.012), Vector3(0.17, 0.17, 0.045) * (1.0 - 0.12 * j), WALL, 5, 12)
	Homely._hoop(k, Vector3(0, EAVES + 0.10, 0), 2.37, 0.075, WALL, Basis.IDENTITY, 36)
	k.rod(Vector3(0, EAVES + 1.5, 0), Vector3(0, PEAK + 0.32, 0), 0.05, 0.03, 8, BRASS)
	k.blob(Vector3(0, EAVES + 1.64, 0), Vector3.ONE * 0.14, BRASS, 8, 14)


static func _vane(k: MeshKit) -> void:
	k.blob(Vector3(0, 0, 0), Vector3(0.05, 0.13, 0.30), BRASS, 7, 14)
	for s: float in [-1.0, 1.0]:
		k.tri_out(Vector3(0.012 * s, 0, 0.24), Vector3(0.012 * s, 0.17, 0.46), Vector3(0.012 * s, -0.17, 0.46), BRASS, Vector3(-9.0 * s, 0, 0))
	k.blob(Vector3(0, 0.11, -0.02), Vector3(0.025, 0.09, 0.12), BRASS, 5, 9)


## The stairs, the post and the floors.
static func _inside(k: MeshKit) -> void:
	for i in 36:
		k.tri_out(Vector3(0, FLOOR, 0), at(i * 10.0, 2.30 if i in [35, 0] else INNER + 0.02, FLOOR), at(i * 10.0 + 10.0, 2.30 if i in [35, 0] else INNER + 0.02, FLOOR), PALE if i % 2 else PALE.darkened(0.06), Vector3.ZERO)
	k.rod(Vector3(0, FLOOR, 0), Vector3(0, TOP + 0.95, 0), POST, POST, 16, WALL.darkened(0.03))
	k.rod(Vector3(0, FLOOR, 0), Vector3(0, FLOOR + 0.16, 0), POST + 0.09, POST + 0.04, 16, OAK)
	var steps := roundi((TO - FROM) / STEP)
	var each := (TO - FROM) / steps
	for i in steps:
		var a := FROM + i * each
		var b := a + each + 1.6
		var y := stair(a + each)
		var low := y - 0.10
		var tone := PALE if i % 2 else OAK.lightened(0.12)
		k.quad_out(at(a, 0.1, y), at(b, 0.1, y), at(b, INNER, y), at(a, INNER, y), tone, at(a, 1.0, y - 3.0))
		k.quad_out(at(a, 0.1, low), at(b, 0.1, low), at(b, INNER, low), at(a, INNER, low), OAK, at(a, 1.0, y + 3.0))
		k.quad_out(at(a, 0.1, low), at(a, INNER, low), at(a, INNER, y), at(a, 0.1, y), OAK.darkened(0.08), at(a + 20.0, 1.0, y))
		k.quad_out(at(b, 0.1, low), at(b, INNER, low), at(b, INNER, y), at(b, 0.1, y), OAK.darkened(0.08), at(b - 20.0, 1.0, y))
	# A rope to hold along the wall.
	var rope: Array[Vector3] = []
	for i in steps * 2 + 1:
		var a := FROM + i * each * 0.5
		rope.append(at(a, INNER - 0.09, stair(a) + 0.86 - 0.05 * (0.5 - 0.5 * cos(i * PI * 0.5))))
		if i % 4 == 0:
			k.blob(at(a, INNER - 0.05, stair(a) + 0.88), Vector3.ONE * 0.05, BRASS, 5, 9)
	Homely._path(k, rope, 0.024, Color("ecd9b0"))
	# The floor of the lamp room, and a rail where it drops to the stairs.
	var parts := 7
	for i in parts:
		var a := TO + LANDING * i / parts
		var b := TO + LANDING * (i + 1) / parts
		k.quad_out(at(a, 0.1, TOP), at(b, 0.1, TOP), at(b, INNER, TOP), at(a, INNER, TOP), PALE if i % 2 else OAK.lightened(0.16), at(a, 1.0, TOP - 3.0))
		k.quad_out(at(a, 0.1, TOP - 0.14), at(b, 0.1, TOP - 0.14), at(b, INNER, TOP - 0.14), at(a, INNER, TOP - 0.14), OAK, at(a, 1.0, TOP + 3.0))
	var end := TO + LANDING
	k.quad_out(at(end, 0.1, TOP - 0.14), at(end, INNER, TOP - 0.14), at(end, INNER, TOP), at(end, 0.1, TOP), OAK, at(end - 20.0, 1.0, TOP))
	for i in 4:
		k.rod(at(end - 2.0, 0.42 + i * 0.44, TOP), at(end - 2.0, 0.42 + i * 0.44, TOP + 0.86), 0.034, 0.03, 8, WALL)
	k.rod(at(end - 2.0, 0.26, TOP + 0.88), at(end - 2.0, INNER, TOP + 0.88), 0.045, 0.045, 9, BAND)
	# What the lamp stands on.
	Homely._hoop(k, Vector3(0, TOP + 0.95, 0), 0.30, 0.06, BRASS, Basis.IDENTITY, 20)
	k.rod(Vector3(0, TOP + 0.95, 0), Vector3(0, TOP + 1.05, 0), 0.34, 0.30, 16, BRASS)
	k.rod(Vector3(0, LAMP + 0.46, 0), Vector3(0, LAMP + 0.56, 0), 0.30, 0.16, 16, BRASS)
	for i in 4:
		k.rod(at(i * 90.0 + 45.0, 0.33, TOP + 1.0), at(i * 90.0 + 45.0, 0.33, LAMP + 0.5), 0.02, 0.02, 6, BRASS)


## The lamp itself: a fat glass drop with ribs round it.
static func _lamp(k: MeshKit) -> void:
	k.blob(Vector3(0, LAMP, 0), Vector3(0.21, 0.36, 0.21), MeshKit.glow(Color("ffe2a0"), 1.0), 10, 18)


static func _lens(k: MeshKit) -> void:
	for i in 5:
		var y := (i - 2) * 0.15
		Homely._hoop(k, Vector3(0, LAMP + y, 0), 0.285 - absf(y) * 0.22, 0.034, Color("d8f3ee"), Basis.IDENTITY, 24)


static func small(k: MeshKit) -> void:
	_walls(k)
	_frames(k, false)
	_crown(k)
	_panes(k)
