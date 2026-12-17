class_name FindSites
## Chart numbers keep their order in saves and in traded items.

const SURFACE := [
	Vector2(2.0, -26.0), Vector2(25.0, -18.8), Vector2(-4.1, 32.3),
	Vector2(-4.0, -24.6), Vector2(-11.3, 32.0), Vector2(-19.6, 27.5),
	Vector2(-0.9, -18.5), Vector2(-30.1, 8.2), Vector2(-26.0, 1.0),
	Vector2(-320.6, -51.8), Vector2(-310.3, -69.2), Vector2(-264.0, -73.7),
	Vector2(-331.3, -19.8), Vector2(-249.3, -61.6), Vector2(-324.0, -36.7),
	Vector2(-300.9, -72.4), Vector2(-298.5, 1.4), Vector2(-283.2, -81.2),
	Vector2(17.4, -36.5), Vector2(-16.9, -45.4), Vector2(-36.6, -13.3),
	Vector2(27.4, -29.4), Vector2(-30.0, -25.7), Vector2(-41.1, 8.3),
	Vector2(-230.5, -57.3), Vector2(-248.3, -75.2), Vector2(-277.5, 14.5),
	Vector2(-339.3, -31.2), Vector2(-288.7, 22.1), Vector2(-282.5, -98.0),
	Vector2(-66.4, 102.8), Vector2(-67.8, 125.9), Vector2(-64.9, 117.3),
	Vector2(15.3, 152.4), Vector2(-69.7, 136.8), Vector2(7.8, 150.5),
	Vector2(22.6, -56.8), Vector2(-30.2, -57.6), Vector2(-24.6, -57.9),
	Vector2(-6.4, -58.8), Vector2(-100.7, 204.7), Vector2(32.1, 182.0),
	Vector2(-10.2, 192.9), Vector2(-42.8, 210.1), Vector2(212.6, 52.2),
	Vector2(195.8, 11.5), Vector2(210.7, -33.5), Vector2(153.7, -2.3),
	Vector2(-204.5, 8.9), Vector2(-220.7, -28.2), Vector2(-201.5, 26.5),
	Vector2(-220.4, 32.0), Vector2(5.4, -58.6), Vector2(-11.6, -58.8),
]

# Offsets are relative to the saved site of each island.
const ISLAND := [Vector2(-12.5, 10.0), Vector2(11.0, -10.0), Vector2(-4.0, -15.0)]
const CAVES := [
	Vector3(5, 3.2, 7), Vector3(10, 3.2, 12), Vector3(14, 3.2, 6),
	Vector3(10, -15, -16), Vector3(17, -15, -12),
	Vector3(-276, 2.8, -40), Vector3(-271, 2.8, -35), Vector3(-268, 2.8, -41),
	Vector3(-243, -17.23, -84), Vector3(-236, -17.23, -85),
]
# Places between ribs inside the tilted wrecks.
const WRECK := [
	Vector3(-0.32, 0.325, -0.6), Vector3(0.28, 0.325, 1.12),
	Vector3(-0.6, 1.5, -3.2), Vector3(0.75, 1.5, 3.0),
	Vector3(-1.6, 3.0, -8.5), Vector3(1.7, 3.0, 1.2),
]
const COUNT := 85
const BIG := COUNT
const LAST := Vector2(-316.7, -61.9)

var world: World
var points := PackedVector3Array()


func prepare() -> void:
	points.clear()
	for xz: Vector2 in SURFACE:
		points.append(_surface(xz))
	for isle in 5:
		for off: Vector2 in ISLAND:
			var center := world.isles.land.center(isle)
			points.append(_surface(center + off) if center.is_finite() else Vector3.INF)
	for at: Vector3 in CAVES:
		points.append(Vector3(at.x, world.caves.floor_under(at), at.z) if world.caves.is_open(at) else Vector3.INF)
	for i in WRECK.size():
		points.append(_wreck(i))
	points.append(_surface(LAST))


func _surface(xz: Vector2) -> Vector3:
	return Vector3(xz.x, world.terrain.height(xz.x, xz.y), xz.y)


func _wreck(i: int) -> Vector3:
	var local: Vector3 = WRECK[i]
	var at := Vector3.ZERO
	var turn := Basis.IDENTITY
	if i < 2:
		at = Vector3(15, world.terrain.height(15, -29) - 0.1, -29)
		turn = Basis(Vector3.UP, 0.9) * Basis(Vector3.BACK, 0.16)
	elif i < 4:
		at = Vector3(26, world.terrain.height(26, -102) - 1.0, -102)
		turn = Basis(Vector3.UP, 2.2) * Basis(Vector3.BACK, 0.42) * Basis(Vector3.RIGHT, 0.12)
	else:
		var lens: Vector2 = SeaMap.LENS[1].at
		at = Vector3(lens.x, world.terrain.height(lens.x, lens.y) - 1.5, lens.y)
		turn = Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, 0.22)
	var center := at + turn * local
	var ray := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 0.6, center - Vector3.UP * 2.2, World.SOLID)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.get("position", center - Vector3.UP * 0.5)


func covered(at: Vector3) -> bool:
	if world.base.covers(at, 0.75):
		return true
	# Wall edges and tall overhangs do not necessarily occupy a floor slot.
	var top := Vector3(at.x, maxf(at.y + 9.0, Pieces.level_y(Base.TOP_LEVEL) + 2.0), at.z)
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.16, top, 1)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.collider.has_meta("piece")


func clear(index: int) -> bool:
	if index < 0 or index >= points.size():
		return false
	var at := points[index]
	if not at.is_finite() or world.is_rock(at + Vector3.UP * 0.22) or covered(at):
		return false
	var eye := at + Vector3.UP * 1.45
	if world.is_rock(eye):
		return false
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.13, eye, World.SOLID)
	return world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func next(index: int, occupied: Dictionary) -> int:
	if index < 0 or index > BIG:
		return -1
	if index == BIG:
		# Its backup keeps the same landmark and moves the cross to the foot of the hill.
		for i: int in [BIG, 14, 15, 16, 17]:
			if not occupied.has(i) and clear(i):
				return i
		return -1
	for offset in COUNT:
		var i := (index + offset) % COUNT
		if not occupied.has(i) and clear(i):
			return i
	return -1


func name_at(index: int) -> String:
	var at := points[index]
	var isle := world.isles.zone_at(at)
	var cave := world.caves.hall_at(at + Vector3.UP)
	if index >= COUNT - WRECK.size() and index < COUNT:
		return ["The boat on the beach", "The wreck in Lantern Trench", "The ferry at Ferry Flats"][(index - (COUNT - WRECK.size())) / 2]
	if not cave.is_empty():
		return cave
	return isle if not isle.is_empty() else SeaMap.zone_at(at.x, at.z)


func clue(index: int) -> String:
	var at := points[index]
	if index >= COUNT - WRECK.size() and index < COUNT:
		return ["Between the ribs of the red boat.", "Sand settles inside the broken hull.", "Look down between the ferry's ribs."][(index - (COUNT - WRECK.size())) / 2]
	if world.caves.is_inside(at + Vector3.UP):
		return "The roof is stone. Look under your feet."
	if at.y < -5.0:
		return "Where the tide leaves its blue shadow.  %d m" % roundi(-at.y)
	if at.y < -0.45:
		return "Wade in until the land goes quiet.  %d m" % roundi(-at.y)
	if at.y < 1.5:
		return "At the hem of the land, above the foam."
	return "Look where the short grass meets the sand."
