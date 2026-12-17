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
const TANK := "tank"
const RAIN := "rain"
const SLEEP := "sleep"
const ARRIVE := "arrive"
const LEAVE := "leave"


static func make(route: Dictionary, job: String, target: int, face: Vector3, pace := NeighbourWalk.SPEED) -> Dictionary:
	var points: PackedVector3Array = route.points
	var times := PackedFloat32Array([0.0])
	var doors := {}
	for i in range(1, points.size()):
		times.append(times[-1] + maxf(0.02, points[i - 1].distance_to(points[i]) / pace))
		if route.doors.has(i):
			doors[route.doors[i]] = times[i]
	return {"points": points, "times": times, "start": Clock.now / Clock.DAY, "day_seconds": Clock.DAY,
		"doors": doors, "job": job, "target": target, "face": face}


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
		return {"at": points[-1], "face": plan.face, "job": job, "target": plan.target, "moving": false}
	var lo := 0
	var hi := times.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if t < times[mid]:
			hi = mid
		else:
			lo = mid
	var a := points[lo]
	var b := points[hi]
	var where := a.lerp(b, clampf(inverse_lerp(times[lo], times[hi], t), 0.0, 1.0))
	var way := b - a
	if way.length_squared() < 0.001 or Vector2(way.x, way.z).length_squared() < 0.001:
		way = plan.face
	var moving_job: String = job if job in [BOAT, ARRIVE, LEAVE] else WALK
	return {"at": where, "face": way, "job": moving_job, "target": plan.target, "moving": true}


static func rest_at(pose: Dictionary, world: World) -> Vector3:
	var p: Base.Piece = world.base.pieces.get(pose.target)
	if p == null:
		return pose.at
	if pose.job == SLEEP and p.kind == "bed":
		return p.pos + Vector3(0.0, 0.54, 0.29).rotated(Vector3.UP, p.yaw)
	if pose.job == SIT and Pieces.LIST[p.kind].has("seat"):
		if p.kind in Homely.SEAT_IN:
			return Homely.seat_pose(p, world)
		return p.pos + Vector3.UP * (float(Pieces.LIST[p.kind].seat) - 0.34)
	return pose.at
