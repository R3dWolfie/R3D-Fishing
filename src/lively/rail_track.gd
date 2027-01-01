class_name RailTrack
extends RefCounted
## The rails of a sushi train as one line. Every tile is 1.5 m long and its ends lie on a grid of 25 cm, so
## tiles that touch end to end belong together. Worked out from the pieces that stand there, the
## same on every computer.

const HALF := 0.75                  # from the middle of a tile to its end, and the radius of a bend
const DEEP := 0.50                  # from the rails to the edge of the wood
const MOST := 80
const LEVEL := 0.12                 # tiles that differ more in height don't join
## A corner takes less room than its tile. This is where the middle of that room is.
const SHIFT := Vector3(-0.125, 0, 0.125)
const HEART := Vector3(-HALF, 0, HALF)      # what a corner bends around
const RAIL_Y := 0.835               # where the wheels run

var station := 0
var segs: Array[Dictionary] = []    # {p, back, from, long}: the pieces in order, and whether the line runs backwards through them
var length := 0.0
var loop := false
var loose: Array = []               # [spot, way out] of the ends nothing joins


static func is_rail(kind: String) -> bool:
	return kind in LivelyData.RAILS


static func turned(v: Vector3, yaw: float) -> Vector3:
	return v.rotated(Vector3.UP, yaw)


static func tile_of(p: Base.Piece) -> Vector3:
	return p.pos - turned(SHIFT, p.yaw) if p.kind == LivelyData.CORNER else p.pos


static func pos_for(kind: String, tile: Vector3, yaw: float) -> Vector3:
	return tile + turned(SHIFT, yaw) if kind == LivelyData.CORNER else tile


## [spot, the way out] of both ends of a tile. 0 is on the left, 1 on the right or in front.
static func ends(kind: String, tile: Vector3, yaw: float) -> Array:
	var second := [Vector3(0, 0, HALF), Vector3(0, 0, 1)] if kind == LivelyData.CORNER else [Vector3(HALF, 0, 0), Vector3(1, 0, 0)]
	return [[tile + turned(Vector3(-HALF, 0, 0), yaw), turned(Vector3(-1, 0, 0), yaw)], [tile + turned(second[0], yaw), turned(second[1], yaw)]]


static func long(kind: String) -> float:
	return HALF * PI * 0.5 if kind == LivelyData.CORNER else HALF * 2.0


## In the tile's own space, `t` from 0 to 1 from the first end to the other: where, and which way.
static func local(kind: String, t: float) -> Array:
	if kind != LivelyData.CORNER:
		return [Vector3(lerpf(-HALF, HALF, t), 0, 0), Vector3.RIGHT]
	var a := t * PI * 0.5
	return [HEART + Vector3(sin(a), 0, -cos(a)) * HALF, Vector3(cos(a), 0, sin(a))]


static func _key(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x * 4.0), roundi(at.z * 4.0))


## Follows the rails from a station in both directions.
static func trace(base: Base, from: Base.Piece) -> RailTrack:
	var out := RailTrack.new()
	out.station = from.id
	var by_end := {}
	var pieces: Array = []
	for kind: String in LivelyData.RAILS:
		pieces.append_array(base.world.neighbours.rooms.kinds.get(kind, []))
	pieces.sort_custom(func(a: Base.Piece, b: Base.Piece) -> bool: return a.id < b.id)
	for p: Base.Piece in pieces:
		var two := ends(p.kind, tile_of(p), p.yaw)
		for i in 2:
			by_end.get_or_add(_key(two[i][0]), []).append([p, i])
	var used := {from.id: true}
	var front: Array[Dictionary] = _walk(by_end, from, 1, used, out)
	var rear: Array[Dictionary] = []
	if not out.loop:
		rear = _walk(by_end, from, 0, used, out)
	rear.reverse()
	for row: Dictionary in rear:
		out._add(row.p, not row.back)
	out._add(from, false)
	for row: Dictionary in front:
		out._add(row.p, row.back)
	return out


func _add(p: Base.Piece, back: bool) -> void:
	var far := long(p.kind)
	segs.append({"p": p, "back": back, "from": length, "long": far})
	length += far


static func _walk(by_end: Dictionary, from: Base.Piece, side: int, used: Dictionary, out: RailTrack) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var p := from
	while used.size() < MOST:
		var end: Array = ends(p.kind, tile_of(p), p.yaw)[side]
		var next: Array = []
		for row: Array in by_end.get(_key(end[0]), []):
			var q: Base.Piece = row[0]
			if q == p or absf(q.pos.y - p.pos.y) > LEVEL:
				continue
			var its: Array = ends(q.kind, tile_of(q), q.yaw)[row[1]]
			if (its[1] as Vector3).dot(end[1]) > -0.9:
				continue                    # side by side, not end to end
			if q == from and list.size() > 1:
				out.loop = true
				return list
			if not used.has(q.id):
				next = row
				break
		if next.is_empty():
			out.loose.append(end)
			return list
		p = next[0]
		used[p.id] = true
		list.append({"p": p, "back": int(next[1]) == 1})
		side = 1 - int(next[1])
	return list


func along(s: float) -> float:
	return fposmod(s, length) if loop else clampf(s, 0.0, length)


## A place on the rails, facing along them, in the world.
func at(s: float) -> Transform3D:
	s = along(s)
	var seg: Dictionary = segs[-1]
	for one: Dictionary in segs:
		if s < float(one.from) + float(one.long):
			seg = one
			break
	var p: Base.Piece = seg.p
	var t := clampf((s - float(seg.from)) / float(seg.long), 0.0, 1.0)
	var spot := local(p.kind, 1.0 - t if seg.back else t)
	var way := turned(spot[1], p.yaw) * (-1.0 if seg.back else 1.0)
	return Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), tile_of(p) + turned(spot[0], p.yaw) + Vector3.UP * RAIL_Y)


## The spot on the rails nearest to somewhere: [how far along, how far away, over the floor alone].
func nearest(to: Vector3) -> Array:
	var best := [0.0, INF]
	for seg: Dictionary in segs:
		var p: Base.Piece = seg.p
		if absf(p.pos.y + LivelyData.TOP - to.y) > 0.4:
			continue
		var here := turned(to - tile_of(p), -p.yaw)
		var t := 0.0
		if p.kind == LivelyData.CORNER:
			var off := here - HEART
			t = clampf(atan2(off.x, -off.z) / (PI * 0.5), 0.0, 1.0)
		else:
			t = clampf((here.x + HALF) / (2.0 * HALF), 0.0, 1.0)
		var spot: Vector3 = local(p.kind, t)[0]
		var gap := Vector2(spot.x - here.x, spot.z - here.z).length()
		if gap < best[1]:
			best = [float(seg.from) + float(seg.long) * (1.0 - t if seg.back else t), gap]
	return best


# ------------------------------------------------------------------ seats

## The edge of the wood closest to a seat, in the piece's own space. INF where nobody can sit.
static func edge(kind: String, spot: Vector3) -> Vector3:
	if kind != LivelyData.CORNER:
		if absf(spot.x) > HALF or absf(spot.z) < DEEP - 0.05:
			return Vector3.INF
		# The signal stands on the wood at the back of the station.
		var from := -HALF + (0.55 if kind == LivelyData.STATION and spot.z < 0.0 else 0.2)
		return Vector3(clampf(spot.x, from, HALF - 0.2), 0, DEEP * signf(spot.z))
	var heart := HEART - SHIFT
	var off := Vector3(spot.x, 0, spot.z) - heart
	var a := atan2(off.x, -off.z)
	if off.length() < HALF or a < 0.0 or a > PI * 0.5:
		return Vector3.INF
	return heart + off.normalized() * (HALF + DEEP)


# ------------------------------------------------------------------ laying them

const REACH := 1.1                  # an open end this near to where we look pulls the next tile to it


## Where the next tile goes: [pos, yaw]. On an open end near by, or free on the grid.
static func lay(base: Base, kind: String, at: Vector3, yaw: float, turns: int) -> Array:
	var best: Array = []
	var least := REACH
	base.world.neighbours.rooms.index()
	var list: Array = []
	for one: String in LivelyData.RAILS:
		list.append_array(base.world.neighbours.rooms.kinds.get(one, []))
	var taken := {}
	for p: Base.Piece in list:
		for end: Array in ends(p.kind, tile_of(p), p.yaw):
			taken[_key(end[0])] = int(taken.get(_key(end[0]), 0)) + 1
	for p: Base.Piece in list:
		if absf(p.pos.y - at.y) > 0.4:
			continue
		for end: Array in ends(p.kind, tile_of(p), p.yaw):
			if int(taken[_key(end[0])]) > 1:
				continue
			var ahead: Vector3 = end[0] + end[1] * HALF * 0.7
			var gap := Vector2(ahead.x - at.x, ahead.z - at.z).length()
			if gap < least:
				least = gap
				best = end
	if best.is_empty():
		var quarter := snappedf(yaw, PI * 0.5) + turns * PI * 0.5
		var tile := Vector3(snappedf(at.x, 0.25), at.y, snappedf(at.z, 0.25))
		return [pos_for(kind, tile, quarter), quarter]
	# Which of its ends comes first makes a bend go left or right.
	var first := posmod(turns, 2)
	var way: Vector3 = best[1]
	for quarter in 4:
		var turn := quarter * PI * 0.5
		var mine: Array = ends(kind, Vector3.ZERO, turn)[first]
		if (mine[1] as Vector3).dot(way) < -0.9:
			var tile: Vector3 = (best[0] as Vector3) - (mine[0] as Vector3)
			return [pos_for(kind, Vector3(snappedf(tile.x, 0.25), at.y, snappedf(tile.z, 0.25)), turn), turn]
	return [at, yaw]
