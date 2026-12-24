extends Bot
## Reef placement, swimming and building: tools/test.sh reef

var reef: Reef
var space: PhysicsDirectSpaceState3D


func _ready() -> void:
	await start()
	reef = world.reef
	Rules.now.free_ideas = true      # no world is open here, so nobody to ask
	await get_tree().physics_frame
	space = world.get_world_3d().direct_space_state
	_placement()
	_passages()
	_gardens()
	await _building()
	finish()


func _placement() -> void:
	var again := reef.plan_arches()
	var same := again.size() == reef.arches.size()
	var widths := true
	var clear := true
	var sunk := true
	var exclusions := reef.exclusions()
	var plants_on_server := 0
	for child: Node in reef.get_children():
		plants_on_server += int(child is MultiMeshInstance3D)
	for i in reef.arches.size():
		var arch := reef.arches[i]
		var at := Vector2(arch.at.origin.x, arch.at.origin.z)
		same = same and arch.at == again[i].at and arch.rock.verts == again[i].rock.verts
		widths = widths and arch.width >= 5.0 and arch.width <= 14.0
		clear = clear and at.length() - arch.radius >= 75.0 and Reef.pier_distance(at) - arch.radius >= 14.0
		clear = clear and at.distance_to(SeaMap.LENS[1].at) - arch.radius >= 41.0
		for p in exclusions:
			clear = clear and at.distance_to(p) - arch.radius >= 14.0
		for foot in arch.feet:
			sunk = sunk and foot.y <= world.terrain.height(foot.x, foot.z) - 0.65
		sunk = sunk and _foot_edges_buried(arch)
	check(reef.arches.size() >= 14 and reef.arches.size() <= 20 and widths,
		"%d arches, all 5 to 14 m wide" % reef.arches.size())
	check(same, "same seed gives the same transforms and rock triangles")
	check(clear, "arches leave the origin, pier, ferry, cave mouths, lens, lighthouse and bait clear")
	check(sunk, "both feet of every arch are buried")
	var off := 0.0
	var cracks := 0
	for arch in reef.arches:
		var soft := ReefModels.rounded(arch.rock)
		var hard := arch.rock.commit().get_aabb()
		var now := soft.commit().get_aabb()
		for axis in 3:
			off = maxf(off, absf(now.end[axis] - hard.end[axis]))
			if axis != 1:                  # its feet are deep in the ground
				off = maxf(off, absf(now.position[axis] - hard.position[axis]))
		cracks += _open_edges(soft) - _open_edges(arch.rock)
	check(off < 0.25 and cracks <= 0, "drawn round, an arch stays within %.2f m of the solid one, %d new cracks" % [off, maxi(cracks, 0)])
	if DisplayServer.get_name() == "headless":
		check(plants_on_server == 0, "headless skips reef drawing")


## Edges that belong to one triangle only: a hole, or a crack between two.
func _open_edges(kit: MeshKit) -> int:
	var seen := {}
	for i in range(0, kit.verts.size(), 3):
		for j in 3:
			var a := Vector3i((kit.verts[i + j] * 500.0).round())
			var b := Vector3i((kit.verts[i + (j + 1) % 3] * 500.0).round())
			var key := [a, b] if a < b else [b, a]
			seen[key] = seen.get(key, 0) + 1
	return seen.values().filter(func(n: int) -> bool: return n % 2 == 1).size()


func _foot_edges_buried(arch: Reef.Arch) -> bool:
	for p: Vector3 in arch.rock.verts:
		var world_p := arch.at * p
		for foot: Vector3 in arch.feet:
			if absf(world_p.y - foot.y) < 0.01 and world_p.distance_to(foot) < 2.2:
				if world.terrain.height(world_p.x, world_p.z) - world_p.y < 0.25:
					return false
	return true


func _passages() -> void:
	var blocked := 0
	var solid := 0
	var rejects_build := false
	for arch in reef.arches:
		for x: float in [-0.75, 0.0, 0.75]:
			for h: float in [0.22, 1.25, 2.5]:
				var from := arch.at * Vector3(x, arch.floor - arch.at.origin.y + h, -4.8)
				var to := arch.at * Vector3(x, arch.floor - arch.at.origin.y + h, 4.8)
				blocked += int(not _ray(from, to, World.SOLID).is_empty())
		var mid := Vector3(arch.at.origin.x, arch.floor + 2.5, arch.at.origin.z)
		var roof := _ray(mid, mid + Vector3.UP * 12.0)
		if roof.get("collider") == arch.body:
			solid += 1
		else:
			print("  missing roof at ", mid)
		var cell := Pieces.cell_of(Vector3(arch.feet[0].x, arch.floor + 2.5, arch.feet[0].z))
		if world.base.why_not("pod", cell, 0) == "The rock is in the way":
			rejects_build = true
	check(blocked == 0, "swim lanes are free through 2.5 m, %d blocked rays" % blocked)
	check(solid == reef.arches.size(), "%d arch roofs collide on World.ROCK" % solid)
	check(rejects_build, "the base refuses a pod in the rock")


func _ray(from: Vector3, to: Vector3, mask := World.ROCK) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))


func _gardens() -> void:
	reef._plan_picture()
	var first := _picture_signature()
	reef._plan_picture()
	check(first == _picture_signature(), "same seed gives the same gardens and colours")
	var kinds := {}
	var batches := reef._rocks.size()
	var plants := 0
	for group: Dictionary in reef._pending.values():
		batches += group.size()
		for kind: ReefModels.Kind in group:
			kinds[kind] = true
			var batch: Reef.Batch = group[kind]
			plants += batch.turns.size()
	# Each view can reach only this many rows and columns, even on Far.
	var across := floori(2.0 * Reef.MAX_REACH / Reef.TILE) + 1
	var opaque := across * across * ReefModels.Kind.size()
	var draws := opaque * 2 + 1
	check(draws <= 350 and kinds.size() == ReefModels.Kind.size() - 1,
		"%d reef instances in %d tile batches, at most %d draws with depth and shafts" % [plants, batches, draws])


func _picture_signature() -> Array:
	var result := []
	for tile: Vector2i in reef._pending:
		var kinds: Dictionary = reef._pending[tile]
		result.append(tile)
		for kind: ReefModels.Kind in kinds:
			var batch: Reef.Batch = kinds[kind]
			result.append([kind, batch.turns, batch.tints, batch.reach])
	return result


func _building() -> void:
	var base := world.base
	var batches: Dictionary = reef._pending[Vector2i(-1, -1)]
	var at := Vector3.INF
	var radius := 0.0
	var pod := Vector3i.ZERO
	var target: Reef.Batch
	var sample := 0
	for batch: Reef.Batch in batches.values():
		for i in batch.turns.size():
			var p := batch.turns[i].origin
			var cell := Pieces.cell_of(p) + Vector3i.UP
			if p.y < -2.0 and Pieces.center(cell).y < -0.2 and base.why_not("pod", cell, 0).is_empty():
				at = p
				radius = batch.reach[i]
				pod = cell
				target = batch
				sample = i
				break
		if at.is_finite():
			break
	check(at.is_finite(), "a real garden plant lies under a buildable cell")
	if not at.is_finite():
		return
	var other := at + Vector3(6.0, 0, 0)
	var before := target.tints[sample].a
	# A single batch can receive the same cover updates without a display node.
	reef._pending = {Reef._tile(at): {ReefModels.Kind.GRASS: target}}
	target.meshes = [MultiMesh.new()]
	target.meshes[0].use_custom_data = true
	target.meshes[0].instance_count = target.turns.size()
	base.child_entered_tree.connect(reef._base_changed)
	base.child_exiting_tree.connect(reef._base_changed)
	# An underwater floor loaded from a fixture. Current builds use pods here.
	base._add(1, "floor", pod, 0, Vector3.ZERO, 0.0, {}, false)
	await get_tree().process_frame
	check(before == 0.0 and target.tints[sample].a == 1.0 and not reef.covered(other, radius),
		"an underwater floor hides the plant beneath it and leaves nearby plants")
	base._remove(1)
	await get_tree().process_frame
	await get_tree().process_frame
	check(target.tints[sample].a == 0.0, "the plant comes back after the floor is removed")
	base._add(2, "pod", pod, 0, Vector3.ZERO, 0.0, {}, false)
	await get_tree().process_frame
	check(target.tints[sample].a == 1.0, "a buildable pod also covers the reef")
