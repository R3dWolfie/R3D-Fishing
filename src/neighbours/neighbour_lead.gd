class_name NeighbourLead
extends RefCounted
## Walking with a player. The host keeps the steps each player took on firm ground, and a
## companion keeps to them a little behind, so they go round what the player went round
## and through the doors the player used. Everybody else plays the plan from the shared clock.

const CRUMB := 0.7                # metres between remembered steps
const KEEP := 90                  # steps remembered for each player
const GAP := 2.4                  # how far behind the player the first companion stops
const SPACING := 1.25             # each further companion stops this much further back
const TROT := 4.2                 # pace once they've fallen well behind
const BEHIND := 5.5               # path left before they trot
const BRISK := 2.6                # pace when a few steps behind
const REPLAN := 0.85              # the stop moved this far: plan again
const OFF_TRAIL := 2.4            # further than this from the steps: find a way instead
const HOP := 5.0                  # unless a straight step this long reaches them, clear of walls and water
const ROOM := 2.0                 # nearer than this in front of a player's eyes, a companion is in the way
const ELBOW := 0.8                # and nearer than this on any side
const PATIENCE := 0.9             # seconds of that before they make way. When you walk at them they do at once
const APART := 2.2                # then they stand this far off
const BESIDE := 1.9               # and this far round from where you look, in radians: beside you, a little behind
const FIRST_WORDS := 2.4          # seconds they stay where they are when you've asked them along
## How far beside somebody a look still means them, in metres. Who walks along with you is always
## somewhere near, so there you have to mean it, or they'd get every click meant for a flower.
const ABOUT := 0.9
const ALONG := 0.42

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
	var stop_at := walk.aside(stop[1], from)       # not in the round way between two rooms
	var face := (lead - stop_at).slide(Vector3.UP)
	# Close enough already, and standing: just turn to them.
	var flat := Vector2(lead.x - from.x, lead.z - from.z).length()
	var settled := current.is_empty() or NeighbourPose.finished(current)
	if settled and flat < back + 0.55 and absf(lead.y - from.y) < 1.2 and walk.aside(from).distance_to(from) < 0.1:
		var facing: Vector3 = current.get("face", Vector3.ZERO)
		if current.is_empty() or face.length_squared() > 0.25 and facing.normalized().dot(face.normalized()) < 0.8:
			return NeighbourPose.still(from, job, 0, face)
		return {}
	if not current.is_empty():
		var points: PackedVector3Array = current.points
		if points[-1].distance_to(stop_at) < REPLAN and (not settled or from.distance_to(stop_at) < 0.1 or not walk.in_way(from)):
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


static func aim(plan: Dictionary, peer: int) -> float:
	return ALONG if int(plan.get("lead", 0)) == peer else ABOUT


## Out from under a player's nose: a few steps round to their side, the nearer one if there's room.
## {} if they're not in the way, or have nowhere to go. `row` is the companion's own memory,
## `near` how close is too close.
func give_way(p: Player, from: Vector3, row: Dictionary, job: String, near := ROOM) -> Dictionary:
	var you := world.isles.player_pos(p)
	var before: Vector3 = row.get("you", you)
	var step := clampf(Clock.now - float(row.get("seen", Clock.now)), 0.05, 1.0)
	row.you = you
	row.seen = Clock.now
	var off := (from - you).slide(Vector3.UP)
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, p.yaw)
	var far := off.length()
	var coming := (you - before).dot(off.normalized()) / step      # metres a second, at them
	if far > near or far > ELBOW and off.dot(ahead) < far * 0.5 or absf(from.y - you.y) > 1.2 or coming < -0.4:
		row.nose = 0.0
		return {}
	row.nose = float(row.get("nose", 0.0)) + step
	if row.nose < PATIENCE and coming < 0.4:
		return {}
	var here := atan2(off.dot(ahead.rotated(Vector3.UP, -PI / 2.0)), off.dot(ahead))      # how far round they are, to the right
	var side := 1.0 if here >= 0.0 else -1.0
	for to: float in [side * maxf(BESIDE, absf(here)), -side * BESIDE, here]:
		var points := _round(you, from, ahead, here, to)
		if points.size() > 1:
			row.nose = 0.0
			var plan := NeighbourPose.make({"points": points, "doors": {}}, job, 0, (you - points[-1]).slide(Vector3.UP), TROT if coming > 0.4 else BRISK)
			plan.aside = true
			return plan
	return {}


## Still on the way out from under somebody's nose, who is still there.
func making_way(plan: Dictionary, at: Vector3, p: Player) -> bool:
	return plan.has("aside") and not NeighbourPose.finished(plan) and at.distance_to(world.isles.player_pos(p)) < GAP + 0.8


## Steps round `you` from one bearing to another, or [] if something is in between.
func _round(you: Vector3, from: Vector3, ahead: Vector3, here: float, to: float) -> PackedVector3Array:
	var points := PackedVector3Array([from])
	var many := maxi(1, ceili(absf(to - here) / 0.6))
	var last := from
	for i in range(1, many + 1):
		var at := you + ahead.rotated(Vector3.UP, -lerpf(here, to, float(i) / many)) * APART
		at.y = world.base._surface_under(Vector3(at.x, last.y, at.z))
		if absf(at.y - last.y) > 0.8 or world.isles.blocks(at, Vector3.ONE * 0.5) or not _open_hop(last, at):
			return PackedVector3Array()
		points.append(at)
		last = at
	return points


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
