class_name ReefShape
## The curves of the rooms under water, as sums. A pod is a rounded square that bulges a
## little, a dome is a rounded square under half an egg. Everything is
## worked out from which sides are open, so rooms side by side share one skin.
##
## Flat points are (x, z). An outline goes round once and ends on the borders of the cell
## where a side is open, on the same points the neighbour uses, so nothing gaps.

const HALF := Pieces.CELL * 0.5
const CORNER := 1.3                # how round a corner that sticks out is
const TIGHT := 0.5                 # and when furniture stands in it
const FILL := 1.1                  # the round of a corner that goes in
const LIFT := 0.6                  # how much the roof rises where four pods meet
const BULGE := 0.2                 # how far its glass leans out half-way up
const EAVES := 2.27                # where the wall ends and the roof begins
const ROOF := 2.95                 # inside height in the middle of a pod
const LID := 2.38                  # and under another room
const TUBE := 1.25                 # radius of a round opening
const TUBE_Y := 0.98               # and its middle over the floor
const TUBE_FLOOR := 0.776          # half of the sill you step over there
const WALK := 1.08                 # half of what you can walk through there
const HOLE := 0.84                 # round ways up and down
const DOME := 4.42                 # half a dome
const DOME_CORNER := 3.2
const DOME_TALL := 5.3
const DOME_WAIST := 0.9            # where it's widest
const SIDE_STEPS: Array[float] = [-0.86, -0.4, 0.0, 0.4, 0.86]   # along a pod's side, corners excluded


## A loop of flat points with their outward direction. `wall[i]` says whether there's glass
## between point i and the next.
class Loop:
	var at := PackedVector2Array()
	var out := PackedVector2Array()
	var wall: Array[bool] = []

	func put(p: Vector2, n: Vector2, w: bool) -> void:
		at.append(p)
		out.append(n)
		wall.append(w)


static func way(d: int) -> Vector2:
	return Vector2(Pieces.DIRS[d].x, Pieces.DIRS[d].z)


# ------------------------------------------------------------------ pods

## One pod and what it needs to know of its neighbours. Pods side by side share a skin:
## corners that stick out are round, corners that go in are filled, and where four of them
## meet the roof lifts, so a block of them becomes one soft hall.
class Pod:
	var open := 0                  # bits 0 to 3: a pod on that side. 4 to 7: one past the corner after side d
	var low := 0                   # the same bits for neighbours with something on top, 256: this one has too
	var hole := false              # a round way up in the ceiling
	var tight := 0                 # corners that something stands in, so they stay nearly square
	var square := false            # all of them, round a pool
	var fill := 0                  # bit d: the corner that goes in after side d is filled
	var ends := 0                  # bit d: such a filling eats the start of wall d. 4 + d: its end
	var lift := 0                  # bit d: the roof is high at the corner after side d

	func key() -> String:
		return "%d,%d,%s,%d,%s,%d,%d,%d" % [open, low, hole, tight, square, fill, ends, lift]

	func covered() -> bool:
		return low >> 8 & 1

	func top() -> float:
		return LID if covered() else EAVES

	func corner(d: int) -> float:
		return 0.12 if square else (TIGHT if tight >> d & 1 else CORNER)

	func has(d: int) -> bool:
		return open >> (d & 3) & 1

	func loop() -> Loop:
		var out := Loop.new()
		for d in 4:
			var n := ReefShape.way(d)
			var along := ReefShape.way((d + 1) % 4)
			var mine := has(d)
			var before := has(d + 3)
			var after := has(d + 1)
			var r0 := corner((d + 3) % 4)
			var r1 := corner(d)
			if mine or before:
				out.put(n * HALF - along * HALF, n, not mine and not ends >> d & 1)
			var steps := SIDE_STEPS.duplicate()
			if not mine and ends >> d & 1:
				steps.append((-HALF + FILL) / HALF)
			if not mine and ends >> (4 + d) & 1:
				steps.append((HALF - FILL) / HALF)
			steps.sort()
			for t: float in steps:
				var x := t * HALF
				if not mine and (not before and x < -HALF + r0 + 0.02 or not after and x > HALF - r1 - 0.02):
					continue
				var bare := ends >> d & 1 and x < -HALF + FILL - 0.001 or ends >> (4 + d) & 1 and x > HALF - FILL - 0.001
				out.put(n * HALF + along * x, n, not mine and not bare)
			if not mine and not after:
				var middle := (n + along) * (HALF - r1)
				for i in 7:
					var a := (PI * 0.5) * i / 6.0
					var dir := n * cos(a) + along * sin(a)
					out.put(middle + dir * r1, dir, true)
			elif not mine:
				out.put(n * HALF + along * HALF, n, false)
		return out

	## How far inside the walls a point is, up to 1.5.
	func inside(p: Vector2) -> float:
		var best := HALF
		for d in 4:
			var e := (d + 1) % 4
			var a := HALF - p.dot(ReefShape.way(d))
			var b := HALF - p.dot(ReefShape.way(e))
			if not has(d):
				var far := a
				var s0 := HALF + p.dot(ReefShape.way(e))
				if ends >> d & 1 and s0 < FILL:
					far = Vector2(FILL - s0, FILL + a).length() - FILL
				elif ends >> (4 + d) & 1 and b < FILL:
					far = Vector2(FILL - b, FILL + a).length() - FILL
				best = minf(best, far)
				var r := corner(d)
				if not has(e) and a < r and b < r:
					best = minf(best, r - Vector2(r - a, r - b).length())
			elif has(e) and open >> (4 + d) & 1 == 0:
				if fill >> d & 1:
					best = minf(best, Vector2(FILL + a, FILL + b).length() - FILL)
				else:
					best = minf(best, Vector2(maxf(a, 0.0), maxf(b, 0.0)).length())
		return best

	func _from_low(p: Vector2) -> float:
		var best := HALF
		for d in 4:
			var a := HALF - p.dot(ReefShape.way(d))
			if low >> d & 1:
				best = minf(best, a)
			if low >> (4 + d) & 1:
				best = minf(best, Vector2(maxf(a, 0.0), maxf(HALF - p.dot(ReefShape.way((d + 1) % 4)), 0.0)).length())
		return best

	## The inside height over a point.
	func roof(p: Vector2) -> float:
		if covered():
			return LID
		var t := 1.0 - clampf(inside(p) / HALF, 0.0, 1.0)
		var y := EAVES + (ROOF - EAVES) * sqrt(maxf(0.0, 1.0 - t * t))
		if lift != 0:
			var u := smoothstep(-HALF, HALF, p.x)
			var v := smoothstep(-HALF, HALF, p.y)
			# Corner d lies between side d and the next: +x+z, +z-x, -x-z, -z+x.
			var high := float(lift & 1) * u * v + float(lift >> 1 & 1) * v * (1.0 - u) + float(lift >> 2 & 1) * (1.0 - u) * (1.0 - v) + float(lift >> 3 & 1) * (1.0 - v) * u
			y += high * LIFT
		if low & 255:
			y = minf(y, LID + (ROOF + LIFT - LID) * sin(clampf(_from_low(p) / 1.3, 0.0, 1.0) * PI * 0.5))
		return y

	## The widest z of its floor at x, on one side of the middle (s is 1 or -1).
	func reach(x: float, s: float) -> float:
		var d := 1 if s > 0.0 else 3
		var e := 0 if x > 0.0 else 2
		if has(d) or has(e):
			return HALF
		var r := corner(0 if d == 1 and e == 0 else (1 if d == 1 else (2 if e == 2 else 3)))
		var over := absf(x) - (HALF - r)
		return HALF if over <= 0.0 else HALF - r + sqrt(maxf(0.0, r * r - over * over))


## How far a pod's wall leans out at a height.
static func lean(y: float, top := EAVES) -> float:
	return BULGE * pow(sin(PI * clampf(y / top, 0.0, 1.0)), 0.8)


# ------------------------------------------------------------------ the dome

## How wide it still is at a height, 1 at the waist.
static func dome_share(y: float) -> float:
	if y < DOME_WAIST:
		var t := (DOME_WAIST - y) / DOME_WAIST
		return 1.0 - 0.035 * t * t
	var u := clampf((y - DOME_WAIST) / (DOME_TALL - DOME_WAIST), 0.0, 1.0)
	return sqrt(maxf(0.0, 1.0 - u * u))


## Its corners grow rounder going up, until it's a circle.
static func dome_corner(y: float) -> float:
	return lerpf(DOME_CORNER, DOME, smoothstep(0.6, DOME_TALL * 0.8, y))


static func in_dome(p: Vector3) -> bool:
	if p.y < -0.05 or p.y >= DOME_TALL:
		return false
	var share := dome_share(p.y)
	return share > 0.02 and _box_in(Vector2(p.x, p.z) / share, DOME, dome_corner(p.y)) > 0.0


## How far inside the foot of the glass a flat point of a dome is.
static func dome_in(p: Vector2) -> float:
	return _box_in(p, DOME, DOME_CORNER)


static func _box_in(p: Vector2, half: float, corner: float) -> float:
	var q := p.abs() - Vector2.ONE * (half - corner)
	return corner - Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() - minf(maxf(q.x, q.y), 0.0)


## 44 points round it, the same ones at every height.
static func dome_ring(y: float) -> PackedVector2Array:
	var share := dome_share(y)
	var corner := dome_corner(y)
	var out := PackedVector2Array()
	for d in 4:
		var n := way(d)
		var along := way((d + 1) % 4)
		for i in 3:
			out.append((n * DOME + along * (DOME - corner) * (-1.0 + i * 2.0 / 3.0)) * share)
		var middle := (n + along) * (DOME - corner)
		for i in 8:
			var a := PI * 0.5 * i / 8.0
			out.append((middle + (n * cos(a) + along * sin(a)) * corner) * share)
	return out


static func dome_reach(x: float) -> float:
	var over := absf(x) - (DOME - DOME_CORNER)
	if over <= 0.0:
		return DOME
	return DOME - DOME_CORNER + sqrt(maxf(0.0, DOME_CORNER * DOME_CORNER - over * over))
