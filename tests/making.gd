extends Bot
## tools/test.sh making

const AT := Vector3(0, 1.3, -48)
const READY := {"baked_potato": 2}

var b: Base
var watch := Camera3D.new()
var sync_dir := ""


func _ready() -> void:
	var role := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync_dir = arg.trim_prefix("--sync=")
	await start()
	b = world.base
	add_child(watch)
	watch.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	match role:
		"host":
			await _host()
		"guest":
			await _guest()
		_:
			Net.play_solo()
			_freeze()
			_recipes()
			await _load_world()
			await _crowd()
			await _wall()
			await _mod()
	Net.leave()
	await wait(0.2)
	finish()


func _freeze() -> void:
	world.clock.set_process(false)
	world.lurker.set_physics_process(false)
	b.set_physics_process(false)
	b._tick_left = 0.5
	Clock.now = Clock.DAY * 0.25
	me().teleport(AT + Vector3(0, 0, 2.0))
	_look_at(AT)
	Settings.now.distance = 1.0


func _look_at(at: Vector3) -> void:
	watch.projection = Camera3D.PROJECTION_PERSPECTIVE
	watch.fov = 65
	watch.position = at + Vector3(0, 1.7, 3.2)
	watch.look_at(at + Vector3.UP * 0.8)
	watch.make_current()


func _add(id: int, kind: String, data: Dictionary, at := AT) -> Base.Piece:
	b._add(id, kind, Vector3i.ZERO, 0, at, 0, data, false)
	b.power._speeds[id] = 1.0
	return b.pieces[id]


func _frame(seconds := 0.09) -> void:
	b._making.update(b, seconds)


func _look(p: Base.Piece) -> Making.Display:
	var station: Making.Station = b._making.stations.get(p.id)
	return station.look if station != null else null


func _shown(look: Making.Display, part: String) -> bool:
	if not is_instance_valid(look):
		return false
	var mesh: MeshInstance3D = look.slots.get(part)
	return mesh != null and mesh.visible and mesh.mesh != null and mesh.mesh.get_surface_count() > 0


func _pose(look: Making.Display) -> Array:
	var pose := []
	for key: String in ["Work", "Stock", "Tool", "Steam"]:
		if _shown(look, key):
			var node: MeshInstance3D = look.slots[key]
			pose.append_array([key, node.transform, node.get_instance_shader_parameter("cut"),
				node.get_instance_shader_parameter("roast"), node.get_instance_shader_parameter("warmth"),
				node.get_instance_shader_parameter("simmer")])
	return pose


func _recipe(kind: String, item: String) -> int:
	for i in Items.RECIPES.size():
		if Items.RECIPES[i].at == kind and Items.RECIPES[i].gives == item:
			return i
	return -1


func _queued(index: int, extra := [], out := {}) -> Dictionary:
	var jobs := ([index] + extra).map(func(i: int) -> String: return StationJobs.id_of(Items.RECIPES[i]))
	return {"queue": jobs, "left": Items.RECIPES[index].seconds, "out": out.duplicate()}


func _recipes() -> void:
	var machines := {}
	for i in Items.RECIPES.size():
		var r: Dictionary = Items.RECIPES[i]
		if not r.has("seconds"):
			continue
		if not machines.has(r.at):
			machines[r.at] = _add(machines.size() + 1, r.at, {}, AT + Vector3.RIGHT * (machines.size() * 3.0))
		var p: Base.Piece = machines[r.at]
		_look_at(p.pos)
		me().teleport(p.pos + Vector3.BACK * 2.0)
		Clock.now = Clock.DAY * 0.25
		b._set_data(p.id, _queued(i))
		_frame()
		var first := _pose(_look(p))
		var cut := 0.0
		var vase: MeshInstance3D
		if r.at == "printer" and r.gives == "vase" and _shown(_look(p), "Work"):
			vase = _look(p).slots.Work
			cut = vase.get_instance_shader_parameter("cut")
		Clock.now += 2.41
		b._advance(p, r.seconds * 0.66)
		_frame()
		var middle := _pose(_look(p))
		if r.at == "printer" and r.gives == "vase":
			check(vase != null and vase.mesh == Items.mesh_of("vase") and vase.get_instance_shader_parameter("cut") > cut,
				"the printer raises the cut line through the actual vase")
		b._advance(p, r.seconds)
		b._tell(p)
		_frame()
		var ready := _shown(_look(p), "Ready") and _pose(_look(p)).is_empty()
		b.ask(p.id, "collect", {"items": {r.gives: int(r.get("count", 1))}})
		_frame()
		var taken: bool = p.data.out.is_empty() and not _shown(_look(p), "Ready")
		check(not first.is_empty() and not middle.is_empty() and first != middle and ready and taken,
			"%s: %s starts, changes, lands and can be taken" % [r.at, r.gives])
	check(machines.size() == 10, "covered all ten machines")
	var camp: Base.Piece = machines.campfire
	var fish := _recipe("campfire", "grilled_fish")
	var potato := _recipe("campfire", "baked_potato")
	b._set_data(camp.id, _queued(fish, [potato, potato]))
	_look_at(camp.pos)
	_frame()
	me().hands._use_piece(camp)
	check(_shown(_look(camp), "Waiting") and me().hands.prompt == "E  Campfire, grilled fish, 2 more waiting",
		"the fire shows two waiting ingredients and names the job in the prompt")
	b._set_data(camp.id, {"out": {"grilled_fish": 3}})
	_frame()
	check(Making.prompt(camp, b) == "Campfire, 3 ready", "the prompt counts ready dishes")
	var kiln: Base.Piece = machines.kiln
	var glass := _recipe("kiln", "glass")
	_look_at(kiln.pos)
	b._set_data(kiln.id, _queued(glass))
	b._set_data(kiln.id, {"out": {"glass": 2}})
	_frame()
	var cast_hot: Vector2 = _look(kiln).slots.Ready.get_instance_shader_parameter("cooling")
	Clock.now += Making.COOL_FOR + 1.0
	_frame()
	var cast_cold: Vector2 = _look(kiln).slots.Ready.get_instance_shader_parameter("cooling")
	check(cast_hot.y > 0.5 and cast_cold == Vector2.ZERO, "fresh glass glows and cools with world time")


func _load_world() -> void:
	b.load_state([])
	await get_tree().process_frame
	var choices := {}
	for i in Items.RECIPES.size():
		var r: Dictionary = Items.RECIPES[i]
		if r.has("seconds") and not choices.has(r.at):
			choices[r.at] = i
	for kind: String in choices:
		var i: int = choices[kind]
		var data := _queued(i, [i], {Items.RECIPES[i].gives: 3})
		data.left *= 0.48
		_add(b._next_id, kind, data, AT + Vector3(choices.keys().find(kind) % 5 * 2.8, 0, choices.keys().find(kind) / 5 * 3))
	var original := b.save_state().duplicate(true)
	world.save_world()
	b.reset()
	world.load_world()
	await get_tree().process_frame
	var restored := b.save_state() == original
	for p: Base.Piece in b.pieces.values():
		b.power._speeds[p.id] = 1.0
		_look_at(p.pos)
		_frame()
		restored = restored and _shown(_look(p), "Ready") and not _pose(_look(p)).is_empty()
	check(restored, "all ten stations restore their progress and products from a world save")


func _crowd() -> void:
	b.load_state([])
	await get_tree().process_frame
	var recipes := [_recipe("campfire", "lantern_soup"), _recipe("kiln", "copper"), _recipe("printer", "vase")]
	var snapshot := []
	for i in 60:
		var recipe: int = recipes[i % 3]
		var r: Dictionary = Items.RECIPES[recipe]
		var queue := []
		queue.resize(19)
		queue.fill(recipe)
		var at := AT + Vector3((i % 10 - 4.5) * 1.82, 0, (i / 10 - 2.5) * 1.82)
		snapshot.append([i + 1, r.at, Vector3i.ZERO, 0, at, 0.0, _queued(recipe, queue, {r.gives: 60})])
	b.load_state(snapshot)
	watch.projection = Camera3D.PROJECTION_ORTHOGONAL
	watch.size = 33.0
	watch.position = AT + Vector3(0.01, 11.0, 0.04)
	watch.look_at(AT, Vector3.FORWARD)
	_frame()
	var visible_ := 0
	var nodes := 0
	var largest := 0
	for p: Base.Piece in b.pieces.values():
		var view := _look(p)
		if is_instance_valid(view):
			visible_ += 1
			var n := 1 + view.get_child_count()
			nodes += n
			largest = maxi(largest, n)
	print("MAKING  %d busy stations in view, %d detail nodes, at most %d each" % [visible_, nodes, largest])
	check(visible_ == 60 and largest <= 7, "60 full queues and full shelves use a handful of nodes each")
	watch.position = AT + Vector3(0, 0.7, 12.0)
	watch.look_at(watch.position + Vector3.BACK)
	_frame()
	check(b.pieces.values().all(func(p: Base.Piece) -> bool: return _look(p) == null), "no detail survives behind the camera")
	_look_at(AT + Vector3.RIGHT * 100.0)
	_frame()
	check(b.pieces.values().all(func(p: Base.Piece) -> bool: return _look(p) == null), "no detail is allocated for distant queues")
	_look_at(AT)
	_frame()
	check(not b.pieces.values().all(func(p: Base.Piece) -> bool: return _look(p) == null), "coming back rebuilds the current state")


func _wall() -> void:
	b.load_state([])
	var i := _recipe("campfire", "grilled_fish")
	var fire := _add(1, "campfire", _queued(i))
	b._add(2, "wall", Vector3i(0, 0, -16), 1, Vector3.ZERO, 0, {}, false)
	_look_at(AT)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_frame(Making.COVER_STEP + 0.1)
	check(_look(fire) == null, "a solid wall hides the work and serving stones")
	b.load_state([[1, "campfire", Vector3i.ZERO, 0, AT, 0.0, _queued(i)],
		[2, "window", Vector3i(0, 0, -16), 1, Vector3.ZERO, 0.0, {}]])
	await get_tree().physics_frame
	await get_tree().physics_frame
	_frame(Making.COVER_STEP + 0.1)
	check(_shown(_look(b.pieces[1]), "Work"), "you can still see the meal through a window")


func _mod() -> void:
	b.load_state([])
	await get_tree().physics_frame
	await get_tree().physics_frame
	var cookies := Mods.read("res://examples/mods/cookies")
	cookies.recipes.append({"at": "campfire", "gives": "grilled_fish", "seconds": 9.0, "cost": {"fish:2": 1}})
	Mods.use([cookies])
	var at := _recipe("campfire", "cookie")
	var p := _add(1, "campfire", _queued(at))
	_look_at(AT)
	_frame()
	var preview := _look(p)
	check(_shown(preview, "Work") and preview.slots.Work.mesh == Items.mesh_of("cookie"), "the Cookies mod uses its own model on the fire")
	b._advance(p, 20.0)
	b._tell(p)
	_frame()
	check(_shown(_look(p), "Ready"), "the mod's cookie is visible when ready")
	b._set_data(p.id, _queued(Items.RECIPES.find_custom(func(r: Dictionary) -> bool: return r.cost.has("fish:2") and r.gives == "grilled_fish")))
	_frame()
	check(_shown(_look(p), "Work") and _look(p).slots.Work.mesh == FishMesh.get_mesh(2), "a named fish uses its own species on the spit")
	Mods.use([])


func _host() -> void:
	var port := 0
	for i in 8:
		port = randi_range(40500, 55000)
		if Net.host({"port": port}) == "":
			break
	check(Net.active, "opened a local making server")
	if not Net.active:
		return
	_freeze()
	var fish := _recipe("campfire", "grilled_fish")
	var potato := _recipe("campfire", "baked_potato")
	var p := _add(1, "campfire", _queued(fish, [potato], READY))
	var f := FileAccess.open(sync_dir.path_join("port"), FileAccess.WRITE)
	f.store_string(str(port))
	f.close()
	var seen := await until(func() -> bool: return FileAccess.file_exists(sync_dir.path_join("viewed")), 24.0)
	check(seen, "late guest sees both the queue and the serving stones")
	if not seen:
		return
	b._advance(p, Items.RECIPES[fish].seconds)
	b._tell(p)
	check(await until(func() -> bool: return FileAccess.file_exists(sync_dir.path_join("collected")), 12.0) and p.data.out.is_empty(), "guest collects the host's finished dishes")


func _guest() -> void:
	var port := sync_dir.path_join("port")
	check(await until(func() -> bool: return FileAccess.get_file_as_string(port).strip_edges().is_valid_int(), 24.0), "found the making host")
	check(Net.join("127.0.0.1:" + FileAccess.get_file_as_string(port)).is_empty(), "connected to the making host")
	var arrived := await until(func() -> bool: return b.pieces.has(1) and is_instance_valid(me()), 16.0)
	check(arrived, "received the station in the world snapshot")
	if not arrived:
		return
	me().teleport(AT + Vector3(0, 0, 1.7))
	_look_at(AT)
	var p: Base.Piece = b.pieces[1]
	_frame()
	check(_shown(_look(p), "Work") and _shown(_look(p), "Waiting") and _shown(_look(p), "Ready"),
		"guest sees the same fish, waiting potato and ready meals")
	if not _shown(_look(p), "Work"):
		return
	var first: Transform3D = _look(p).slots.Work.transform
	var left: float = p.data.left
	await wait(0.26)
	check(_look(p).slots.Work.transform != first and p.data.left < left, "the guest's spit turns and the countdown advances")
	var f := FileAccess.open(sync_dir.path_join("viewed"), FileAccess.WRITE)
	f.store_string("ready")
	f.close()
	var finished := await until(func() -> bool: return p.data.get("out", {}).has("grilled_fish"), 10.0)
	check(finished, "host sends the finished dish and advances the queue")
	if not finished:
		return
	_frame()
	check(_shown(_look(p), "Ready") and _look(p).model == "baked_potato", "guest replaces the fish with the next meal")
	b.ask(p.id, "collect", {"items": p.data.out.duplicate()})
	check(await until(func() -> bool: return p.data.out.is_empty(), 7.0), "host confirms collection")
	_frame()
	check(not _shown(_look(p), "Ready") and _shown(_look(p), "Work"), "collected dishes leave the stones while the potato cooks")

	var done := FileAccess.open(sync_dir.path_join("collected"), FileAccess.WRITE)
	done.store_string("ready")
	done.close()
