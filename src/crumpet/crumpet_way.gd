class_name CrumpetWay
extends RefCounted
## Crumpet's round trip and its timetable. Eight resting places in open water, a new one every
## other day: it leaves in the morning, swims by daylight and is there before evening. All of it
## follows from the shared clock, so everybody sees the same and nobody has to be told. Times are
## in days. The lists come from tools/make_crumpet_way.py, over the frozen heights.

## [where, what it looks at from there].
const PLACES := [
	[Vector2(-46, -92), Vector2(0, -61)],      # in sight of the pier
	[Vector2(-206, 12), Vector2(-285, -35)],      # between Threadwind and the lighthouse
	[Vector2(-160, -178), Vector2(-165, -250)],      # over the Ferry Flats
	[Vector2(73, -140), Vector2(140, -125)],      # off Bobbin Hill
	[Vector2(262, -96), Vector2(330, -60)],      # off Velvet Brim
	[Vector2(166, 114), Vector2(117, 92)],      # between the two small islands
	[Vector2(2, 180), Vector2(30, 268)],      # between Kettle Bank and Wickwater
	[Vector2(92, -10), Vector2(0, 0)],      # by the Coral Steps, east of home
]
const WAYS := [
	[-49, -90, -58, -85, -65, -80, -81, -70, -169, -15, -185, -5, -192, 0, -198, 3, -203, 7, -205, 12],
	[-204, 7, -202, -2, -200, -10, -195, -28, -170, -137, -165, -155, -163, -163, -162, -169, -161, -175],
	[-155, -177, -145, -175, -137, -174, -119, -171, 31, -147, 49, -144, 58, -142, 64, -141, 70, -140],
	[74, -135, 78, -126, 81, -118, 86, -105, 94, -87, 99, -74, 102, -66, 105, -60, 108, -54, 113, -51, 118, -49, 124, -48, 135, -47, 144, -47, 159, -47, 181, -46, 197, -46, 207, -47, 215, -49, 220, -52, 226, -56, 232, -60, 238, -66, 244, -74, 249, -80, 254, -85, 259, -91],
	[260, -90, 256, -82, 253, -74, 245, -57, 183, 77, 175, 94, 171, 102, 169, 107, 166, 113],
	[160, 117, 152, 121, 144, 125, 127, 133, 50, 169, 34, 177, 25, 181, 19, 183, 13, 185, 7, 183, 3, 180],
	[8, 179, 16, 178, 22, 177, 29, 176, 38, 174, 45, 172, 51, 170, 56, 166, 59, 162, 61, 156, 62, 147, 62, 131, 60, 109, 60, 93, 60, 82, 60, 74, 61, 67, 64, 59, 67, 49, 72, 37, 78, 23, 83, 12, 87, 4, 89, -2, 91, -8],
	[90, -14, 84, -22, 79, -29, 69, -45, 51, -70, 40, -86, 33, -93, 27, -98, 22, -101, 16, -103, 10, -104, 3, -105, -3, -105, -10, -105, -15, -105, -23, -105, -28, -104, -33, -102, -38, -99, -42, -96],
]

const STAY := 2.0                      # days from one start to the next
const GO := 0.10                       # the part of the day it sets off
const DONE := 0.63                     # and stops for the night wherever it is
const PACE := 560.0                    # metres in a whole day of swimming: 0.67 m/s
const TURN := 0.045                    # how long it takes to turn round before and after

static var _round: Array[Leg] = []


class Leg:
	var from := 0.0                    # the day it starts
	var to := 0.0
	var points := PackedVector2Array()
	var sums := PackedFloat32Array()   # metres up to each point
	var long := 0.0
	var before := 0.0                  # which way it looks until then
	var after := 0.0                   # and once it's there


	func _init(start: float, path: PackedVector2Array, turn_before: float, turn_after := INF) -> void:
		from = start
		points = path
		sums.append(0.0)
		for i in range(1, path.size()):
			long += path[i].distance_to(path[i - 1])
			sums.append(long)
		to = start + long / PACE
		before = turn_before
		after = heading(long) if is_inf(turn_after) else turn_after


	func at(metres: float) -> Vector2:
		if metres <= 0.0 or points.size() < 2:
			return points[0]
		if metres >= long:
			return points[-1]
		var i := clampi(sums.bsearch(metres), 1, points.size() - 1)
		return points[i - 1].lerp(points[i], (metres - sums[i - 1]) / maxf(sums[i] - sums[i - 1], 0.001))


	func heading(metres: float) -> float:
		if long < 0.5:
			return before
		var way := at(metres + 7.0) - at(metres - 7.0)
		return atan2(-way.x, -way.y)


	## Where along it, with a soft start and stop.
	func metres(now: float) -> float:
		if long < 0.01:
			return 0.0
		var u := clampf((now - from) / (to - from), 0.0, 1.0)
		var soft := 0.10
		var top := 1.0 / (1.0 - soft)
		if u < soft:
			return long * top * u * u / (2.0 * soft)
		if u > 1.0 - soft:
			return long * (1.0 - top * (1.0 - u) * (1.0 - u) / (2.0 * soft))
		return long * top * (u - soft * 0.5)


	func pose(now: float) -> Vector3:
		if long < 0.5:
			return Vector3(points[0].x, after if now >= from else before, points[0].y)
		var m := metres(now)
		var spot := at(m)
		var yaw := lerp_angle(before, heading(m), smoothstep(from, from + TURN, now))
		if now > to - TURN * 0.5:
			yaw = lerp_angle(yaw, after, smoothstep(to - TURN * 0.5, to + TURN, now))
		return Vector3(spot.x, yaw, spot.y)


	func moving(now: float) -> bool:
		return now > from and now < to


static func look(i: int) -> float:
	var place: Array = PLACES[posmod(i, PLACES.size())]
	var way: Vector2 = place[1] - place[0]
	return atan2(-way.x, -way.y)


static func place(i: int) -> Vector2:
	return PLACES[posmod(i, PLACES.size())][0]


## From stop `i` to the next one, a point every few metres.
static func path(i: int) -> PackedVector2Array:
	var one := leg(i + 1)
	var out := PackedVector2Array()
	for step in ceili(one.long / 5.0):
		out.append(one.at(step * 5.0))
	return out


## The way to stop `n`, counted from the first morning of the world.
static func leg(n: int) -> Leg:
	if _round.is_empty():
		for i in PLACES.size():
			var path := PackedVector2Array([place(i - 1)])
			var row: Array = WAYS[posmod(i - 1, WAYS.size())]
			for j in range(0, row.size(), 2):
				path.append(Vector2(row[j], row[j + 1]))
			path.append(place(i))
			_round.append(Leg.new(0.0, path, look(i - 1), look(i)))
	var one := _round[posmod(n, _round.size())]
	var long := one.long / PACE
	one.from = start(n)
	one.to = one.from + long
	return one


## The morning it sets off to stop `n`.
static func start(n: int) -> float:
	return n * STAY + GO


## Which stop it's at, or on its way to.
static func stop_at(now: float) -> int:
	return maxi(0, floori((now - GO) / STAY))


## x, which way it looks, z.
static func pose(now: float) -> Vector3:
	var n := stop_at(now)
	if n == 0:
		var first := place(0)
		return Vector3(first.x, look(0), first.y)
	return leg(n).pose(now)


static func moving(now: float) -> bool:
	var n := stop_at(now)
	return n > 0 and leg(n).moving(now)
