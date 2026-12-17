class_name RaceCourses

const HOME := -1
const LIGHT := -2
const ARCHES := -3
const MIN_BUOYS := 3
const MAX_BUOYS := 16
const PASS := 6.0
const SIDE := 2.4


static func ready(world: World) -> Dictionary:
	var courses := {
		HOME: _surface("Round the island", Vector3(9, 0, -57), [
			Vector3(41, 0, -44), Vector3(54, 0, -6), Vector3(49, 0, 35), Vector3(13, 0, 58),
			Vector3(-35, 0, 55), Vector3(-58, 0, 16), Vector3(-54, 0, -30), Vector3(-27, 0, -75), Vector3(7, 0, -75), Vector3(9, 0, -57)
		]),
		LIGHT: _surface("Lighthouse and back", Vector3(-17, 0, -61), [
			Vector3(-66, 0, -64), Vector3(-146, 0, -68), Vector3(-225, 0, -65), Vector3(-226, 0, -89),
			Vector3(-167, 0, -102), Vector3(-91, 0, -100), Vector3(-32, 0, -87), Vector3(-17, 0, -61)
		]),
	}
	var arches: Array[Reef.Arch] = []
	for arch: Reef.Arch in world.reef.arches:
		var at := arch.at.origin
		if at.x > 72.0 and at.x < 125.0 and at.z > 42.0 and at.z < 73.0 and arch.floor > -30.0:
			arches.append(arch)
	if arches.is_empty():
		return courses
	var first := arches[0]
	var from := first.at * Vector3(0, 0, -10)
	from.y = 0
	var gates := _arch_gates(first)
	if arches.size() > 1:
		gates.append_array(_arch_gates(arches[1]))
	else:
		for arch: Reef.Arch in world.reef.arches:
			var at := arch.at.origin
			if at.x > 46.0 and at.x < 76.0 and at.z > 80.0 and at.z < 120.0:
				var out := first.at * Vector3(0, 0, 10)
				var entry := arch.at * Vector3(0, 0, -10)
				out.y = -1.25
				entry.y = -1.25
				gates.append(_gate(out, Vector3.RIGHT, 2.7))
				gates.append(_gate(entry, Vector3.RIGHT, 2.7))
				gates.append_array(_arch_gates(arch))
				break
	var last: Vector3 = gates.back().target
	gates.append(_gate(Vector3(last.x, -1.25, last.z), Vector3.RIGHT, 2.3))
	courses[ARCHES] = {"name": "Through the arches", "at": from, "gates": gates, "dive": true, "rev": "arches1"}
	return courses


static func _arch_gates(arch: Reef.Arch) -> Array:
	var out := []
	for z: float in [-6.0, 0.0, 6.0]:
		var at := arch.at * Vector3(0, 0, z)
		at.y = arch.floor + 1.7
		out.append(_gate(at, arch.at.basis.x, 2.2))
	return out


static func _surface(title: String, from: Vector3, points: Array) -> Dictionary:
	var gates := []
	var last := from
	for target: Vector3 in points:
		gates.append(_gate(target, Vector3.UP.cross(target - last).normalized(), PASS))
		last = target
	return {"name": title, "at": from, "gates": gates, "dive": false, "rev": "surface1"}


static func _gate(target: Vector3, side: Vector3, reach: float) -> Dictionary:
	# Underwater rings mark the actual route through a narrow arch.
	var offset := 1.0 if reach < PASS else SIDE
	return {"at": target - side * offset, "side": side, "target": target, "reach": reach}


static func passed(gate: Dictionary, from: Vector3, to: Vector3) -> bool:
	var at: Vector3 = gate.at
	var side: Vector3 = gate.side
	var a := (from - at).dot(side)
	var b := (to - at).dot(side)
	const INSIDE := 0.5
	if maxf(a, b) < INSIDE:
		return false
	if a < INSIDE:
		from = from.lerp(to, (INSIDE - a) / (b - a))
	elif b < INSIDE:
		to = to.lerp(from, (INSIDE - b) / (a - b))
	return Geometry3D.get_closest_point_to_segment(at, from, to).distance_squared_to(at) <= float(gate.reach) ** 2


static func length(course: Dictionary) -> float:
	var metres := 0.0
	var last: Vector3 = course.at
	for gate: Dictionary in course.gates:
		var target: Vector3 = gate.target
		metres += last.distance_to(target)
		last = target
	return metres
