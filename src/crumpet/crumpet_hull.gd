class_name CrumpetHull
extends RefCounted
## Crumpet's shape as sums: how high the meadow is at a spot, where its edge runs, where the
## tree, the puddle, the sunny flat and the head are. The model is made from the same sums, so
## feet and picture agree. All in Crumpet's own space: zero is the waterline and the middle of
## the shell, the head points to -Z.

const HALF := Vector2(6.0, 8.0)          # the shell, to the sides and along
const RIM := 0.42                        # how high the meadow starts over the water
const HILL := 2.32                       # and how much further up it goes
const BULGE := 0.24                      # how round each plate is
const BELLY := -1.95
const BACK := 0.24                       # the low edge at the back

const TREE := Vector2(1.75, -1.15)       # where its trunk stands
const TREE_WIDE := 0.40
const PUDDLE := Vector2(-2.55, -2.45)
const PUDDLE_R := 1.32                   # the water
const PUDDLE_TOP := 1.93                 # how high it stands
const PUDDLE_DEEP := 0.46
const CAMP := Vector2(0.75, 3.15)        # flat and sunny, free for a camp
const CAMP_R := 1.95
const CAMP_Y := 2.02

const HEAD := Vector3(0, 1.75, -11.65)   # all of it, about. CrumpetHead has it exactly
const HEAD_R := Vector3(1.42, 1.30, 2.18)
const NECK := Vector3(0, 0.05, -9.0)     # and the neck behind it
const NECK_R := Vector3(1.10, 1.15, 1.90)
const MOUTH := Vector3(0, 0.98, -13.55)
const SEAT := Vector3(0, 2.62, -11.35)   # where somebody sits on it
const TAIL := Vector3(0, 0.12, 8.1)

## The plates: middle, and how much room each takes against its neighbours.
static var _plates := _all_plates()


static func _all_plates() -> PackedVector3Array:
	var out := PackedVector3Array()
	for z: float in [-5.35, -2.75, 0.0, 2.75, 5.35]:
		out.append(Vector3(0, z, 0.0))
	for side: float in [-1.0, 1.0]:
		for z: float in [-4.15, -1.4, 1.4, 4.15]:
			out.append(Vector3(2.95 * side * (1.0 if absf(z) < 2.0 else 0.86), z, 0.0))
	# The small ones along the edge.
	for i in 24:
		var a := TAU * (i + 0.5) / 24.0
		out.append(Vector3(sin(a) * HALF.x * 0.93, cos(a) * HALF.y * 0.93, 0.62))
	return out


## 1 at the edge of the shell, 0 in the middle.
static func out(x: float, z: float) -> float:
	return sqrt(x * x / (HALF.x * HALF.x) + z * z / (HALF.y * HALF.y))


## [how far from the seam between the plates, the number of the plate].
static func plate(x: float, z: float) -> Vector2:
	var first := INF
	var second := INF
	var which := 0
	for i in _plates.size():
		var p := _plates[i]
		var d := Vector2(p.x - x, p.y - z).length() + p.z
		if d < first:
			second = first
			first = d
			which = i
		elif d < second:
			second = d
	return Vector2(second - first, which)


## How high the ground is at a spot on the shell.
static func height(x: float, z: float) -> float:
	var r := minf(out(x, z), 1.0)
	var y := RIM + HILL * pow(1.0 - r * r, 1.2)
	var seam := plate(x, z).x
	y += BULGE * (1.0 - exp(-seam * seam * 1.7)) * (1.0 - 0.35 * smoothstep(0.9, 1.0, r))
	# The way up at the back is lower and even.
	var back := (1.0 - smoothstep(0.7, 1.7, absf(x))) * smoothstep(4.6, 5.8, z)
	if back > 0.0:
		y = lerpf(y, lerpf(CAMP_Y, BACK, smoothstep(4.7, 7.9, z)), back)
	var camp := Vector2(x, z).distance_to(CAMP)
	if camp < CAMP_R + 1.3:
		y = lerpf(CAMP_Y, y, smoothstep(CAMP_R - 0.2, CAMP_R + 1.3, camp))
	var wet := Vector2(x, z).distance_to(PUDDLE)
	if wet < PUDDLE_R + 1.35:
		var bank := PUDDLE_TOP + 0.13
		if wet < PUDDLE_R:
			bank = PUDDLE_TOP + 0.05 - PUDDLE_DEEP * smoothstep(PUDDLE_R, PUDDLE_R * 0.55, wet)
		y = lerpf(bank, y, smoothstep(PUDDLE_R + 0.3, PUDDLE_R + 1.35, wet))
	return y


static func ground(at: Vector3) -> Vector3:
	return Vector3(at.x, height(at.x, at.z), at.z)


## Which way is up there.
static func up(x: float, z: float) -> Vector3:
	return Vector3(height(x - 0.12, z) - height(x + 0.12, z), 0.24, height(x, z - 0.12) - height(x, z + 0.12)).normalized()


## In the water of the puddle?
static func wet(at: Vector3) -> bool:
	return Vector2(at.x, at.z).distance_squared_to(PUDDLE) < PUDDLE_R * PUDDLE_R


# ------------------------------------------------------------------ for everybody who isn't on it

## How far outside the shell and the head a point is, about. Below 0 inside. `wide` is added all round.
static func gap(p: Vector3) -> float:
	var shell := _oval_gap(p - Vector3(0, 0.2, 0), Vector3(HALF.x + 0.15, 2.9 if p.y > 0.2 else 2.2, HALF.y + 0.15))
	return minf(shell, minf(_oval_gap(p - HEAD, HEAD_R), _oval_gap(p - NECK, NECK_R)))


static func _oval_gap(p: Vector3, r: Vector3) -> float:
	var k := (p / r).length()
	return -minf(r.x, r.y) if k < 0.02 else p.length() * (1.0 - 1.0 / k)


## The way out for a point that's too close, level or not. ZERO when it's clear.
static func push(p: Vector3, wide: float, level := false) -> Vector3:
	var sum := Vector3.ZERO
	for part: Array in [[Vector3(0, 0.2, 0), Vector3(HALF.x + 0.1, 2.9 if p.y > 0.2 else 2.15, HALF.y + 0.1)], [HEAD, HEAD_R], [NECK, NECK_R]]:
		var r: Vector3 = part[1] + Vector3.ONE * wide
		var q: Vector3 = p - part[0]
		if level:
			q.y = 0.0
		var k := (q / r).length()
		if k >= 1.0:
			continue
		var way := q / r / r
		if way.length_squared() < 0.000001:
			way = Vector3.RIGHT
		way = way.normalized()
		# As far as it takes to come out along that way.
		var a := (way / r).length_squared()
		var b := (q / r).dot(way / r)
		sum += way * ((-b + sqrt(maxf(0.0, b * b - a * (k * k - 1.0)))) / a)
	return sum


## The nearest place in the water beside the shell or the head, for fish and floats.
static func beside(p: Vector3, wide := 0.5) -> Vector3:
	var out_ := push(p, wide, true)
	return p + Vector3(out_.x, 0, out_.z)


## The outline for bumping into land and houses: shell, head and what the flippers need.
static func outline() -> PackedVector3Array:
	var points := PackedVector3Array()
	for y: float in [BELLY + 0.1, 1.2]:
		for i in 16:
			var a := TAU * i / 16.0
			points.append(Vector3(sin(a) * (HALF.x + 0.25), y, cos(a) * (HALF.y + 0.25)))
	for y: float in [0.0, 2.6]:
		for x: float in [-1.2, 1.2]:
			points.append(Vector3(x, y, HEAD.z - 1.2))
		points.append(Vector3(0, y, HEAD.z - HEAD_R.z - 0.1))
	for side: float in [-1.0, 1.0]:
		points.append_array([Vector3(8.3 * side, -0.6, -4.4), Vector3(8.3 * side, 0.0, -3.0)])
	# And its tree, so nobody steers it under a roof.
	for at: Vector3 in [Vector3(-2.6, 0, -1.0), Vector3(2.6, 0, -1.0), Vector3(0, 0, -3.6), Vector3(0, 0, 1.4)]:
		points.append(at + Vector3.UP * 6.4)
	points.append(Vector3(0, 8.0, -1.0))
	return points
