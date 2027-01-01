class_name NeighbourPose

const BOAT := "boat"
const AFLOAT := "afloat"          # sitting in the boat with a line out
const WALK := "walk"
const WAIT := "wait"
const STRETCH := "stretch"
const WATER := "water"
const SWEEP := "sweep"
const FISH := "fish"
const SIT := "sit"
const FIRE := "fire"
const VISIT := "visit"
const BUILD := "build"            # a hammer in the paw, at their own house
const WORK := "gather"            # at a tree, a rock or the grass, with what's in plan.gear
const TANK := "tank"
const RAIN := "rain"
const SLEEP := "sleep"
const ARRIVE := "arrive"
const LEAVE := "leave"
const FOLLOW := "follow"          # walking with a player, or come over to say hello
const AHEAD := 0.45               # seconds ahead they look while walking, so corners turn in an arc


static func make(route: Dictionary, job: String, target: int, face: Vector3, pace := NeighbourWalk.SPEED) -> Dictionary:
	var points: PackedVector3Array = route.points
	var times := PackedFloat32Array([0.0])
	var doors := {}
	for i in range(1, points.size()):
		times.append(times[-1] + maxf(0.02, points[i - 1].distance_to(points[i]) / pace))
		if route.doors.has(i):
			doors[route.doors[i]] = times[i]
	return {"points": points, "times": times, "start": Clock.now / Clock.DAY, "day_seconds": Clock.DAY,
		"doors": doors, "job": job, "target": target, "face": face, "pace": pace}


static func still(at: Vector3, job: String, target := 0, face := Vector3.FORWARD) -> Dictionary:
	return make({"points": PackedVector3Array([at]), "doors": {}}, job, target, face)


static func elapsed(plan: Dictionary) -> float:
	return (Clock.now / Clock.DAY - float(plan.start)) * float(plan.day_seconds)


static func finished(plan: Dictionary) -> bool:
	var times: PackedFloat32Array = plan.times
	return elapsed(plan) >= times[-1]


static func read(plan: Dictionary) -> Dictionary:
	var points: PackedVector3Array = plan.points
	var times: PackedFloat32Array = plan.times
	var t := elapsed(plan)
	var job: String = plan.job
	if times.size() == 1 or t >= times[-1]:
		return {"at": points[-1], "face": plan.face, "job": job, "target": plan.target, "moving": false, "lie": plan.get("lie", 0)}
	if plan.has("stop") and t >= float(plan.stop[0]) and t < float(plan.stop[1]):      # a moment at a stand on the way
		var i := times.bsearch(float(plan.stop[0]))
		return {"at": points[mini(i, points.size() - 1)], "face": plan.stop[2], "job": VISIT, "target": 0, "moving": false}
	var lo := 0
	var hi := times.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if t < times[mid]:
			hi = mid
		else:
			lo = mid
	var where := _along(points, times, lo, hi, t)
	# Face a point a little further on, so they start turning before a corner.
	var ahead := minf(t + AHEAD, times[-1])
	var later := points[-1]
	if ahead < times[-1]:
		var k := hi
		while k < times.size() - 1 and times[k] < ahead:
			k += 1
		later = _along(points, times, k - 1, k, ahead)
	var way := later - where
	if Vector2(way.x, way.z).length_squared() < 0.0004:
		way = points[hi] - points[lo]
	if way.length_squared() < 0.001 or Vector2(way.x, way.z).length_squared() < 0.001:
		way = plan.face
	var moving_job: String = job if job in [BOAT, ARRIVE, LEAVE] else WALK
	return {"at": where, "face": way, "job": moving_job, "target": plan.target, "moving": true}


static func _along(points: PackedVector3Array, times: PackedFloat32Array, lo: int, hi: int, t: float) -> Vector3:
	return points[lo].lerp(points[hi], clampf(inverse_lerp(times[lo], times[hi], t), 0.0, 1.0))


static func rest_at(pose: Dictionary, world: World) -> Vector3:
	var p: Base.Piece = world.base.pieces.get(pose.target)
	if p == null:
		return pose.at
	if pose.job == SLEEP and p.kind == "bed":
		return p.pos + Vector3(0.0, 0.54, 0.29).rotated(Vector3.UP, p.yaw)
	if pose.job == SLEEP and p.kind == HiredData.BUNK:
		return HiredLooks.lies_at(p, pose.get("lie", 0))
	if pose.job == SIT and Pieces.LIST[p.kind].has("seat"):
		if p.kind in Homely.SEAT_IN:
			return Homely.seat_pose(p, world)
		return p.pos + Vector3.UP * (float(Pieces.LIST[p.kind].seat) - 0.34)
	return pose.at
