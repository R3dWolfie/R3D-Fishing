extends Bot
## A look-over of the islands: pictures from every side, and a list of pieces that rest on nothing.

const LABELS := ["threadwind", "kettle-bank", "wickwater", "velvet-brim", "bobbin-hill"]
const SKIP := ["sealife", "wildlife", "shoal", "lurker", "ocean", "weather", "seasons", "shipyard", "terrain"]
var folder := ""
var only := ""
var cam := Camera3D.new()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	seed(992)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 1
	Settings.now.wildlife = false
	Net.play_solo()
	await get_tree().process_frame
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	me().set_physics_process(false)
	world.add_child(cam)
	cam.far = 900.0
	cam.make_current()
	Controls.clean = true
	Clock.now = Clock.DAY * 0.24
	for i in 30:
		await get_tree().process_frame
	if only.is_empty() or only == "float":
		_floating()
	if only != "float" and not folder.is_empty():
		await _pictures()
		if only.is_empty() or only == "home":
			await _home()
		if only.is_empty() or only == "comforts":
			await _comforts()
	Net.leave()
	await get_tree().process_frame
	finish()


# --- pieces resting on nothing ---------------------------------------------

func _floating() -> void:
	var parts: Array = []      # [AABB, owner path]
	_collect(world, parts)
	print("TOUR parts ", parts.size())
	var cell := 2.0
	var grid := {}
	for n in parts.size():
		var box: AABB = parts[n][0]
		for key in _cells(box, cell):
			if not grid.has(key):
				grid[key] = []
			grid[key].append(n)
	var held := PackedByteArray()
	held.resize(parts.size())
	var queue: Array[int] = []
	for n in parts.size():
		if _grounded(parts[n][0]):
			held[n] = 1
			queue.append(n)
	while not queue.is_empty():
		var n: int = queue.pop_back()
		var box: AABB = parts[n][0].grow(0.06)
		for key in _cells(box, cell):
			for m: int in grid.get(key, []):
				if held[m] == 0 and box.intersects(parts[m][0]):
					held[m] = 1
					queue.append(m)
	# Group what is left into lumps that touch each other.
	var seen := PackedByteArray()
	seen.resize(parts.size())
	var lumps: Array = []
	for n in parts.size():
		if held[n] == 1 or seen[n] == 1:
			continue
		var box: AABB = parts[n][0]
		var count := 0
		var stack: Array[int] = [n]
		seen[n] = 1
		while not stack.is_empty():
			var a: int = stack.pop_back()
			count += 1
			box = box.merge(parts[a][0])
			var grown: AABB = parts[a][0].grow(0.06)
			for key in _cells(grown, cell):
				for m: int in grid.get(key, []):
					if held[m] == 0 and seen[m] == 0 and grown.intersects(parts[m][0]):
						seen[m] = 1
						stack.append(m)
		var mid := box.get_center()
		var under := _ground(mid.x, mid.z)
		lumps.append({"gap": box.position.y - under, "box": box, "count": count, "path": parts[n][1]})
	lumps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.gap > b.gap)
	print("TOUR floating lumps ", lumps.size())
	for lump: Dictionary in lumps:
		var box: AABB = lump.box
		print("FLOAT gap %.2f at %s size %s parts %d in %s isle %s" % [lump.gap, _v(box.get_center()), _v(box.size), lump.count, lump.path, _isle(box.get_center())])
	_hovering(parts, grid, cell)
	var buried := 0
	for n in parts.size():
		var box: AABB = parts[n][0]
		var mid := box.get_center()
		var under := world.terrain.height(mid.x, mid.z)
		if under > 0.3 and not str(parts[n][1]).contains("Caves") and box.end.y < under - 0.03 and box.size.length() > 0.25:
			buried += 1
			if buried <= 60:
				print("BURIED depth %.2f at %s size %s in %s isle %s" % [under - box.end.y, _v(mid), _v(box.size), parts[n][1], _isle(mid)])
	print("TOUR buried ", buried)


## Low pieces whose underside is clear of the ground with nothing under that spot.
func _hovering(parts: Array, grid: Dictionary, cell: float) -> void:
	var count := 0
	for n in parts.size():
		var box: AABB = parts[n][0]
		if box.size.x * box.size.z < 0.01:
			continue
		var lo := box.position.y
		var spots: Array[Vector2] = [Vector2(0.5, 0.5)]
		if box.size.y < 0.4:
			spots.append_array([Vector2(0.15, 0.15), Vector2(0.85, 0.15), Vector2(0.15, 0.85), Vector2(0.85, 0.85)])
		var worst := 0.0
		for f in spots:
			var x := lerpf(box.position.x, box.end.x, f.x)
			var z := lerpf(box.position.z, box.end.z, f.y)
			var gap := lo - _ground(x, z)
			if gap < (0.08 if f == Vector2(0.5, 0.5) else 0.15) or gap > 0.6 or gap < worst:
				continue
			if not _under(parts, grid, cell, n, x, z, lo):
				worst = gap
		if worst > 0.0:
			count += 1
			var mid := box.get_center()
			print("HOVER gap %.2f mid %.2f at %s size %s rel %s in %s isle %s" % [worst, lo - _ground(mid.x, mid.z), _v(mid), _v(box.size), _v(mid - parts[n][2]), parts[n][1], _isle(mid)])
	print("TOUR hovering ", count)


func _under(parts: Array, grid: Dictionary, cell: float, n: int, x: float, z: float, lo: float) -> bool:
	var probe := AABB(Vector3(x - 0.02, lo - 0.14, z - 0.02), Vector3(0.04, 0.16, 0.04))
	for key in _cells(probe, cell):
		for m: int in grid.get(key, []):
			if m != n and (parts[m][0] as AABB).intersects(probe):
				return true
	return false


func _isle(at: Vector3) -> String:
	var i := world.isles.land.which(Vector2(at.x, at.z), true)
	return LABELS[i] if i >= 0 else "-"


func _v(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]


func _ground(x: float, z: float) -> float:
	return maxf(world.terrain.height(x, z), Ocean.height(x, z))


func _grounded(box: AABB) -> bool:
	var lo := box.position.y
	var a := box.position
	var b := box.end
	for f: Vector2 in [Vector2(0.5, 0.5), Vector2(0.1, 0.1), Vector2(0.9, 0.1), Vector2(0.1, 0.9), Vector2(0.9, 0.9)]:
		var x := lerpf(a.x, b.x, f.x)
		var z := lerpf(a.z, b.z, f.y)
		if lo <= _ground(x, z) + 0.1:
			return true
	return false


func _cells(box: AABB, cell: float) -> Array:
	var out: Array = []
	var a := (box.position / cell).floor()
	var b := (box.end / cell).floor()
	if (b - a).length() > 40.0:
		return out
	for x in range(int(a.x), int(b.x) + 1):
		for y in range(int(a.y), int(b.y) + 1):
			for z in range(int(a.z), int(b.z) + 1):
				out.append(Vector3i(x, y, z))
	return out


func _collect(node: Node, parts: Array) -> void:
	if node is Player or node is Critter or node == cam:
		return
	if node.get_parent() == world and String(node.name).to_snake_case() in SKIP:
		return
	for skip: String in SKIP:
		if node == world.get(skip):
			return
	if node is Node3D and not (node as Node3D).is_visible_in_tree():
		return
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		_split(node as MeshInstance3D, parts)
	elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
		var mm := (node as MultiMeshInstance3D).multimesh
		if mm.mesh != null:
			var shape := mm.mesh.get_aabb()
			var at := (node as Node3D).global_transform
			var shown := mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
			for j in shown:
				parts.append([(at * mm.get_instance_transform(j)) * shape, str(node.get_path()).trim_prefix("/root/Main/"), at.origin])
	for child in node.get_children():
		_collect(child, parts)


func _split(mi: MeshInstance3D, parts: Array) -> void:
	var mesh := mi.mesh
	if mesh.get_aabb().size.length() > 400.0:
		return
	var at := mi.global_transform
	var path := str(mi.get_path()).trim_prefix("/root/Main/")
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var up := PackedInt32Array()
		up.resize(verts.size())
		for v in verts.size():
			up[v] = v
		var same := {}
		for v in verts.size():
			var key := Vector3i((verts[v] * 1000.0).round())
			if same.has(key):
				_join(up, v, same[key])
			else:
				same[key] = v
		if index.is_empty():
			for t in range(0, verts.size() - 2, 3):
				_join(up, t, t + 1)
				_join(up, t, t + 2)
		else:
			for t in range(0, index.size() - 2, 3):
				_join(up, index[t], index[t + 1])
				_join(up, index[t], index[t + 2])
		var boxes := {}
		for v in verts.size():
			var r := _root(up, v)
			var p := at * verts[v]
			if boxes.has(r):
				boxes[r] = (boxes[r] as AABB).expand(p)
			else:
				boxes[r] = AABB(p, Vector3.ZERO)
		for r: int in boxes:
			parts.append([boxes[r], path, at.origin])


func _root(up: PackedInt32Array, v: int) -> int:
	while up[v] != v:
		up[v] = up[up[v]]
		v = up[v]
	return v


func _join(up: PackedInt32Array, a: int, b: int) -> void:
	var ra := _root(up, a)
	var rb := _root(up, b)
	if ra != rb:
		up[ra] = rb


# --- pictures ---------------------------------------------------------------

func _pictures() -> void:
	for i in LABELS.size():
		if only and only != LABELS[i] and only != "isles" and only != "beds":
			continue
		var site: IsleSite = world.isles.sites.get(i)
		if site == null:
			print("TOUR no site for ", LABELS[i])
			continue
		var plan: Dictionary = world.isles.land.plans[i]
		var center := Vector3(site.center.x, world.terrain.height(site.center.x, site.center.y), site.center.y)
		var reach := float(plan.radius)
		me().teleport(site.ground(Vector2(2, 9)) + Vector3.UP * 0.2)
		Clock.now = Clock.DAY * 0.24
		for k in (0 if only == "beds" else 8):
			var a := TAU * k / 8.0
			var out := Vector3(sin(a), 0, cos(a))
			_pose(center + out * (reach * 0.95 + 8.0) + Vector3.UP * 11.0, center + Vector3.UP * 1.5, 60.0)
			await _snap("%s-high-%d" % [LABELS[i], k])
		for k in (0 if only == "beds" else 8):
			var a := TAU * k / 8.0 + 0.4
			var out := Vector3(sin(a), 0, cos(a))
			var eye := site.ground(Vector2(out.x, out.z) * reach * 0.55) + Vector3.UP * 1.7
			eye.y = maxf(eye.y, 1.7)
			_pose(eye, center + Vector3.UP * 1.2, 70.0)
			await _snap("%s-low-%d" % [LABELS[i], k])
		for spot: String in ([] if only == "beds" else ["home", "work", "fire", "fish", "plot", "cover"]):
			var p: Vector3 = site.get(spot)
			var eye := p + Vector3(3.2, 2.4, 3.2)
			eye.y = maxf(eye.y, world.terrain.height(eye.x, eye.z) + 1.6)
			_pose(eye, p + Vector3.UP * 0.6, 62.0)
			await _snap("%s-%s" % [LABELS[i], spot])
		var side := site.bed_face.cross(Vector3.UP)
		_pose(site.bed + side * 2.6 + site.bed_face * 1.2 + Vector3.UP * 1.7, site.bed - site.bed_face * 0.4, 58.0)
		await _snap("%s-day-bed" % LABELS[i])
		Clock.now = Clock.DAY * 0.80
		for f in 4:
			await get_tree().process_frame
		_pose(site.bed + side * 2.6 + site.bed_face * 1.2 + Vector3.UP * 1.7, site.bed - site.bed_face * 0.4, 58.0)
		await _snap("%s-night-bed" % LABELS[i])
		_pose(site.bed - side * 2.4 + site.bed_face * 2.2 + Vector3.UP * 1.2, site.bed - site.bed_face * 0.4, 58.0)
		await _snap("%s-night-bed2" % LABELS[i])


func _comforts() -> void:
	Clock.now = Clock.DAY * 0.6
	Controls.clean = false
	me().set_physics_process(true)
	var site: IsleSite = world.isles.sites[0]
	me().sit_at(site.seat, atan2(-site.seat_face.x, -site.seat_face.z), site.seat + Vector3.UP)
	var side := site.seat_face.cross(Vector3.UP)
	_pose(site.seat + side * 2.8 + site.seat_face * 1.6 + Vector3.UP * 1.6, site.seat + site.seat_face * 0.6 + Vector3.UP * 0.4, 58.0)
	await wait(0.6)
	await _snap("comfort-fire")
	me().stand_up()
	var kettle: IsleSite = world.isles.sites[1]
	me().teleport(kettle.spring + Vector3(2, 0.3, 2))
	me().sit_at(kettle.spring + Vector3(0, -0.2, 0), 0.6, kettle.spring + Vector3(2, 0.3, 2))
	var view := kettle.spring + Vector3(sin(0.6), 0, cos(0.6)) * -3.4 + Vector3.UP * 1.3
	_pose(view, kettle.spring + Vector3.UP * 0.25, 58.0)
	await wait(0.6)
	await _snap("comfort-spring")
	me().stand_up()
	var tree: IsleSite = world.isles.sites[4]
	var ladder: Array = tree.ladders[0]
	var top: Vector3 = ladder[1]
	var inward: Vector3 = ladder[2]
	me().teleport(top + inward * 1.2 + Vector3.UP * 0.1)
	await wait(0.6)
	_pose(top - inward * 3.5 + Vector3.UP * 0.8 + inward.cross(Vector3.UP) * 2.0, top + inward * 1.2 + Vector3.UP * 0.6, 62.0)
	await _snap("comfort-treehouse")
	_pose(top - inward * 6.0 + Vector3.DOWN * 3.5 + inward.cross(Vector3.UP) * 2.5, top + Vector3.DOWN * 2.5, 62.0)
	await _snap("comfort-ladder")
	var door := site.home + Vector3(0, 0.92, 2.7)
	me().teleport(door + Vector3(0.3, -0.9, 1.6))
	_pose(door + Vector3(2.6, 0.9, 3.4), door + Vector3.DOWN * 0.3, 58.0)
	await wait(0.4)
	await _snap("comfort-door")
	Controls.clean = true


func _home() -> void:
	Clock.now = Clock.DAY * 0.24
	var spots := {
		"spawn": [Scenery.SPAWN + Vector3(5, 2.5, 6), Scenery.SPAWN],
		"pier": [Vector3(6, 4, -40), Vector3(0, 1, -52)],
		"pier-end": [Vector3(-5, 3.5, -57), Vector3(0, 1.4, -61)],
		"shop": [Scenery.SHOP + Vector3(6, 3, 7), Scenery.SHOP + Vector3.UP],
		"shop-back": [Scenery.SHOP + Vector3(-7, 3, -6), Scenery.SHOP + Vector3.UP],
		"home-high": [Vector3(40, 30, -70), Vector3(0, 2, -15)],
		"home-high-2": [Vector3(-45, 30, 30), Vector3(0, 2, -15)],
		"lighthouse": [Scenery.LIGHTHOUSE + Vector3(25, 14, 25), Scenery.LIGHTHOUSE + Vector3.UP * 4],
		"lighthouse-low": [Scenery.LIGHTHOUSE + Vector3(9, 2.5, 6), Scenery.LIGHTHOUSE + Vector3.UP * 2],
	}
	for key: String in spots:
		var at: Vector3 = spots[key][0]
		at.y = maxf(at.y, world.terrain.height(at.x, at.z) + 1.7)
		me().teleport(spots[key][1] + Vector3(2, 0, 2))
		_pose(at, spots[key][1], 62.0)
		await _snap("home-" + key)


func _pose(at: Vector3, target: Vector3, wide: float) -> void:
	cam.position = at
	cam.look_at(target)
	cam.fov = wide
	cam.reset_physics_interpolation()


func _snap(name_: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var at := folder.path_join(name_ + ".webp")
	var err := image.save_webp(at, true, 0.88)
	if err == OK:
		print("PICTURE ", at)
	else:
		check(false, "could not save %s (%s)" % [at, error_string(err)])
