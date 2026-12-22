class_name NeighbourLead
extends RefCounted
## Walking with a player. The host keeps the steps each player took on firm ground, and a
## companion keeps to them a little behind, so they go round what the player went round
## and through the doors the player used. Everybody else plays the plan from the shared clock.

const CRUMB := 0.7                # metres between remembered steps
const KEEP := 90                  # steps remembered for each player
const GAP := 1.7                  # how far behind the player the first companion stops
const SPACING := 1.25             # each further companion stops this much further back
const TROT := 4.2                 # pace once they've fallen well behind
const BEHIND := 5.5               # path left before they trot
const BRISK := 2.6                # pace when a few steps behind
const REPLAN := 0.85              # the stop moved this far: plan again
const OFF_TRAIL := 2.4            # further than this from the steps: find a way instead
const HOP := 5.0                  # unless a straight step this long reaches them, clear of walls and water

var world: World
var walk: NeighbourWalk
var trails := {}                  # peer: PackedVector3Array, oldest first
var _sampled := {}                # peer: Clock.now of the last look


func reset() -> void:
	trails.clear()
	_sampled.clear()


func forget(peer: int) -> void:
	trails.erase(peer)
	_sampled.erase(peer)


## Where the player stands, if a companion could stand there too.
func footing(p: Player) -> Vector3:
	if p == null or p.asleep or p.swimming or world.shipyard.aboard(p.id) != null:
		return Vector3.INF
	var at := world.isles.player_pos(p)
	var below := world.base._surface_under(at)
	if at.y - below > 0.5 or at.y - below < -0.45 or world.base.is_wet(at + Vector3.UP * 0.25):
		return Vector3.INF
	return Vector3(at.x, maxf(at.y, below), at.z)


## Remember a new step. Safe to call from several places in one tick.
func track(p: Player) -> void:
	if p == null or absf(Clock.now - float(_sampled.get(p.id, -INF))) < 0.18:  # the host may set the clock back
		return
	_sampled[p.id] = Clock.now
	var at := footing(p)
	if not at.is_finite():
		return
	var trail: PackedVector3Array = trails.get(p.id, PackedVector3Array())
	if not trail.is_empty():
		var last := trail[-1]
		var flat := Vector2(at.x - last.x, at.z - last.z).length()
		if flat < CRUMB and absf(at.y - last.y) < 0.4:
			return
		# A ladder, a jump down or a teleport: nobody could walk that, so start over.
		if absf(at.y - last.y) > 0.75 + flat * 0.6 or flat > 4.0:
			trail = PackedVector3Array()
	trail.append(at)
	if trail.size() > KEEP:
		trail = trail.slice(trail.size() - KEEP)
	trails[p.id] = trail


## A new plan to keep up with `p`, or {} if the one they have still fits.
## `rank` 0 walks closest, 1 behind them, and so on.
func follow(p: Player, from: Vector3, rank: int, current: Dictionary, job: String) -> Dictionary:
	var lead := world.isles.player_pos(p)
	var trail: PackedVector3Array = trails.get(p.id, PackedVector3Array()).duplicate()
	var foot := footing(p)
	if foot.is_finite() and (trail.is_empty() or trail[-1].distance_squared_to(foot) > 0.04):
		trail.append(foot)
	if trail.is_empty():
		return {}
	var back := GAP + rank * SPACING
	var stop := _back_along(trail, back)
	var stop_at: Vector3 = stop[1]
	var face := (lead - stop_at).slide(Vector3.UP)
	# Close enough already, and standing: just turn to them.
	var flat := Vector2(lead.x - from.x, lead.z - from.z).length()
	var settled := current.is_empty() or NeighbourPose.finished(current)
	if settled and flat < back + 0.55 and absf(lead.y - from.y) < 1.2:
		var facing: Vector3 = current.get("face", Vector3.ZERO)
		if current.is_empty() or face.length_squared() > 0.25 and facing.normalized().dot(face.normalized()) < 0.8:
			return NeighbourPose.still(from, job, 0, face)
		return {}
	if not current.is_empty():
		var points: PackedVector3Array = current.points
		if points[-1].distance_to(stop_at) < REPLAN:
			return {}
	var near := _nearest(trail, from, int(stop[0]))
	var route: Dictionary
	var hop: bool = near[1] <= OFF_TRAIL or near[1] < HOP and _open_hop(from, trail[int(near[0])])
	if not hop:
		# Away from the steps (they started far off, or the player jumped): find a way to the
		# player and stop short of them.
		if not current.is_empty():
			var going: PackedVector3Array = current.points
			if going[-1].distance_to(lead) < back + REPLAN:
				return {}
		route = walk.route(from, trail[-1])
		if route.is_empty():
			return {}
		route = short_of(route, back)
		var ends: PackedVector3Array = route.points
		face = (lead - ends[-1]).slide(Vector3.UP)
	else:
		var points := PackedVector3Array([from])
		for i in range(int(near[0]) + 1, int(stop[0]) + 1):
			points.append(trail[i])
		if points[-1].distance_squared_to(stop_at) > 0.01:
			points.append(stop_at)
		route = {"points": points, "doors": _doors(points)}
	var length := 0.0
	var points: PackedVector3Array = route.points
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	if length < 0.3:
		return NeighbourPose.still(from, job, 0, face)
	var pace := TROT if length > BEHIND else (BRISK if length > 2.4 else NeighbourWalk.SPEED)
	return NeighbourPose.make(route, job, 0, face, pace)


## A straight step with nothing built in the way, no wall between cells and no water.
func _open_hop(a: Vector3, b: Vector3) -> bool:
	if absf(a.y - b.y) > 1.0 or not walk._clear_line(a, b):
		return false
	var steps := maxi(1, ceili(a.distance_to(b) / 0.5))
	var last := NeighbourRoom.cell_at(a)
	for i in range(1, steps + 1):
		var at := a.lerp(b, float(i) / steps)
		var c := NeighbourRoom.cell_at(at)
		if c != last:
			var d := Pieces.DIRS.find(Vector3i(c.x - last.x, 0, c.z - last.z))
			if d < 0 or c.y != last.y or walk._across(last, d) < 0:
				return false
			last = c
		if walk.room.base.is_wet(at + Vector3.UP * 0.25):
			return false
	return true


## [index, point]: the spot `metres` back along the steps from the newest one.
static func _back_along(trail: PackedVector3Array, metres: float) -> Array:
	var left := metres
	for i in range(trail.size() - 1, 0, -1):
		var piece := trail[i].distance_to(trail[i - 1])
		if piece >= left:
			return [i - 1, trail[i].lerp(trail[i - 1], left / piece)]
		left -= piece
	return [0, trail[0]]


## [index, distance] of the step nearest `at`, never past `last`. Where the player came back
## the same way, the later step wins, so nobody retraces a loop they can cut.
static func _nearest(trail: PackedVector3Array, at: Vector3, last: int) -> Array:
	var gap := INF
	var first := maxi(0, last - 40)
	for i in range(first, last + 1):
		gap = minf(gap, trail[i].distance_to(at))
	for i in range(last, first - 1, -1):
		var d := trail[i].distance_to(at)
		if d <= gap + 0.6:
			return [i, d]
	return [first, gap]


## Doors between one step and the next, the way NeighbourPose wants them.
func _doors(points: PackedVector3Array) -> Dictionary:
	var out := {}
	for i in range(1, points.size()):
		var a := NeighbourRoom.cell_at(points[i - 1])
		var b := NeighbourRoom.cell_at(points[i])
		var d := Pieces.DIRS.find(Vector3i(b.x - a.x, 0, b.z - a.z))
		if a != b and d >= 0:
			var edge := walk.room.edge(a, d)
			if edge != null and edge.kind in NeighbourRoom.DOORS:
				out[i] = edge.id
	return out


## A spot about `metres` short of `to`, on the way from `from`.
static func short_of(route: Dictionary, metres: float) -> Dictionary:
	var points: PackedVector3Array = route.points
	var left := metres
	while points.size() > 1 and left > 0.0:
		var piece := points[-1].distance_to(points[-2])
		if piece > left:
			points[-1] = points[-1].lerp(points[-2], left / piece)
			break
		left -= piece
		points.remove_at(points.size() - 1)
	var doors := {}
	for i: int in route.doors:
		if i < points.size():
			doors[i] = route.doors[i]
	return {"points": points, "doors": doors}
