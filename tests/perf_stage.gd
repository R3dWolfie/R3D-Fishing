extends "res://tests/shots.gd"
## Where the frame goes, on the real card: tools/gpu.sh /folder perf_stage
## Frame time with each part of the world switched off in turn. PERF_HITCHES=1 looks
## for slow frames while walking, at nightfall and when building; PERF_HITCHES=2
## times each step of placing a wall; PERF_HITCHES=3 the first frames in each new place.


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	await start()
	b = world.base
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Settings.put("idle_fps", 0)
	Settings.put("vsync", 0)
	Engine.max_fps = 0
	Net.play_solo()
	world.lurker._calm = 999.0
	open_test_ideas()
	showcase()
	Clock.now = Clock.DAY * 0.3
	me().set_physics_process(false)
	me().teleport(Vector3(-9, 4.2, -62))
	face(Vector3(5, 2.6, -46))
	await wait(1.5)
	_counts()
	if OS.get_environment("PERF_HITCHES") == "3":
		await _first_sights()
		finish()
		return
	if OS.get_environment("PERF_HITCHES") == "2":
		await _parts_of_a_wall()
		finish()
		return
	if OS.get_environment("PERF_HITCHES") != "":
		await _hitches()
		finish()
		return
	var base := await _measure(300)
	print("BASE frame %.3f ms, process %.3f ms, physics %.3f ms, draws %d, objects %d, nodes %d" % [base[0], base[1], base[2], base[3], Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	var parts: Array[Node] = []
	for n: Node in main.get_children():
		if n != world:
			parts.append(n)
	for n: Node in world.get_children():
		parts.append(n)
	var rows := []
	for n: Node in parts:
		var was := n.process_mode
		n.process_mode = Node.PROCESS_MODE_DISABLED
		await get_tree().process_frame
		var off := await _measure(150)
		n.process_mode = was
		await get_tree().process_frame
		rows.append([base[0] - off[0], base[1] - off[1], base[2] - off[2], "%s (%s)" % [n.name, n.get_script().resource_path.get_file() if n.get_script() else n.get_class()]])
	rows.sort_custom(func(a: Array, c: Array) -> bool: return a[0] + a[1] > c[0] + c[1])
	for r: Array in rows.slice(0, 25):
		print("PART %-44s frame %+.3f  process %+.3f  physics %+.3f" % [r[3], r[0], r[1], r[2]])
	finish()


## Every node that runs each frame, by script.
func _counts() -> void:
	var proc := {}
	var phys := {}
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var key: String = n.get_script().resource_path.get_file() if n.get_script() else n.get_class()
		if n.is_processing():
			proc[key] = proc.get(key, 0) + 1
		if n.is_physics_processing():
			phys[key] = phys.get(key, 0) + 1
	for pair: Array in [["PROC", proc], ["PHYS", phys]]:
		var keys: Array = pair[1].keys()
		keys.sort_custom(func(a: String, c: String) -> bool: return pair[1][a] > pair[1][c])
		print("%s %s" % [pair[0], ", ".join(keys.slice(0, 30).map(func(k: String) -> String: return "%s x%d" % [k, pair[1][k]]))])


func _measure(frames: int) -> Array:
	var t0 := Time.get_ticks_usec()
	var proc := 0.0
	var phys := 0.0
	for i in frames:
		await get_tree().process_frame
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	var frame := (Time.get_ticks_usec() - t0) / 1000.0 / frames
	return [frame, proc * 1000.0 / frames, phys * 1000.0 / frames, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]


## Frames over 8 ms while walking about, as the day turns, and when something is built.
func _hitches() -> void:
	var places := [["walk", Callable()], ["night", func() -> void: Clock.now = Clock.DAY * 0.85]]
	places.append(["build floor", func() -> void: add("floor", Vector3i(0, 0, -16))])
	places.append(["build wall", func() -> void: add("wall", Vector3i(0, 0, -16), 1)])
	var spot := 0
	for kind: String in ["planter", "lamp", "chair", "stove"]:
		var at := Pieces.center(Vector3i(1 + spot % 2, 0, -17 + spot / 2)) + Vector3(0.4, 0, 0.3)
		spot += 1
		places.append(["build " + kind, func() -> void: stand(kind, at, 0.0)])
	for pair: Array in places:
		var t0 := Time.get_ticks_usec()
		if pair[1].is_valid():
			pair[1].call()
		var did := (Time.get_ticks_usec() - t0) / 1000.0
		var worst := 0.0
		var slow := 0
		var last := Time.get_ticks_usec()
		for i in 120:
			if pair[0] == "walk":
				me().teleport(Vector3(-9, 4.2, -62) + Vector3(sin(i * 0.05), 0, cos(i * 0.05)) * 6.0)
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			var ms := (now - last) / 1000.0
			last = now
			worst = maxf(worst, ms)
			slow += int(ms > 8.0)
		print("HITCH %-14s call %.1f ms, worst frame %.1f ms, %d frames over 8 ms" % [pair[0], did, worst, slow])


func _frames(what: String, job: Callable) -> void:
	await wait(0.5)
	var t0 := Time.get_ticks_usec()
	job.call()
	var call := (Time.get_ticks_usec() - t0) / 1000.0
	var times := []
	var last := Time.get_ticks_usec()
	for i in 6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append("%.1f" % ((now - last) / 1000.0))
		last = now
	print("PIECE %-22s call %.1f ms, next frames %s" % [what, call, " ".join(times)])


## Which part of placing a wall holds the frame up.
func _parts_of_a_wall() -> void:
	await _frames("nothing", func() -> void: pass)
	await _frames("empty node in base", func() -> void: b.add_child(Node3D.new()))
	await _frames("holes", func() -> void: b._update_holes())
	await _frames("holes again", func() -> void: b._update_holes())
	await _frames("wall", func() -> void: add("wall", Vector3i(1, 0, -16), 1))
	await _frames("wall 2", func() -> void: add("wall", Vector3i(2, 0, -16), 1))
	await _frames("floor", func() -> void: add("floor", Vector3i(6, 0, -16)))
	await _frames("floor 2", func() -> void: add("floor", Vector3i(6, 0, -15)))
	await _frames("measure", func() -> void: b._measure())
	await _frames("measure power", func() -> void: b._measure_power())
	var w: Base.Piece = b.piece_in(Base.slot_key("wall", Vector3i(2, 0, -16), 1))
	if w != null:
		await _frames("model wall", func() -> void: b._model(w))
		await _frames("rooms around", func() -> void: b.room_surfaces.around(b, w))


func _box(at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	body.add_child(c)
	body.position = at
	return body


## The first frames after arriving somewhere new, where materials are seen the first time.
func _first_sights() -> void:
	for spot: Array in [["base", Vector3(-9, 4.2, -62), Vector3(5, 2.6, -46), 0.3], ["pods", Vector3(-9.5, -3.2, -59.5), Vector3(0.5, -2.8, -51.0), 0.3], ["coral", Vector3(160, -9, -20), Vector3(200, -16, -25), 0.3], ["ferry", Vector3(-122, -47, -232), Vector3(-150, -52, -262), 0.3], ["pines", Vector3(-262, 4.5, -10), Vector3(-289, 12, -30), 0.4], ["night", Vector3(-8, 3.2, -58), Vector3(6, 2.6, -44), 0.85], ["isle", Vector3(world.isles.sites[0].fire.x + 8, world.isles.sites[0].fire.y + 3, world.isles.sites[0].fire.z + 8), world.isles.sites[0].fire, 0.5]]:
		Clock.now = Clock.DAY * spot[3]
		me().lamp = spot[1].y < -20.0
		me().teleport(spot[1])
		face(spot[2])
		var slow := []
		var last := Time.get_ticks_usec()
		for i in 60:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			if now - last > 12000:
				slow.append("%d:%.0f" % [i, (now - last) / 1000.0])
			last = now
		print("FIRST %-6s slow frames (frame:ms) %s" % [spot[0], " ".join(slow)])
