extends Bot
## The two roles use the live ENet, input, build and save paths.

const OLD := {
	"heights.bin": "901c1b659ba76976ba27a0b7b6f6962d6394295dad95585ff1f880cc46b09731",
	"tint.bin": "40de857dc8f47fb4c7f7f8d4e78ddfbb93d11fb635e5b1f348aaf3e8be4c320b",
	"places.json": "0b1d48a8f38ae8aaedc827c54cb798452611c68c5673f465e2bdbff57d5e0b24",
	"caves.json": "3f5e285addd5327c762d7e4e735ccf51e618601d9ec9ade714598260c2294d88",
	"cave_field.bin": "09a94bec1108bf796e533267771a26456e826819eaa9c446fe49f603831508ab",
	"cave_rock.bin": "5c2daba18fe372d925854681e81484ac2cefb1c17e114761541a254cce424d25",
	"chart.png": "1383c38f5f0f80b0ce55536264ca18ded939adfd06bcb4c15891f329e4ac5ab4",          # the picture under the map page. Without its names since December 2026, the rest is as it was
}
const STOCK := {"wood": 40, "fibre": 30, "stone": 19, "plank": 30, "rope": 4, "glass": 8}
var _role := "solo"
var _sync := ""
var _quest: IsleQuests
var _legacy := Vector3(-150, 0, 40)
var _baseline: PackedFloat32Array
var _scene: Array
var _steps := 0
var _prebuilt := 0
var _notice := ""


class Rain extends Node:
	var on := false

	func is_raining() -> bool:
		return on


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
	Engine.max_fps = 84
	await start()
	Settings.now.pause = 0
	Settings.now.bubbles = true
	_quest = world.isles.quests
	world.isles.notice.connect(func(line: String) -> void: _notice = line)
	world.lurker.set_physics_process(false)
	world.clock.set_process(false)
	if _role == "guest":
		await _guest()
	else:
		await _host()
	finish()


func _host() -> void:
	_baseline = world.terrain._grid.duplicate()
	world.reef._plan_picture()
	_scene = _legacy_scatter()
	_mod_story()
	var assets := OLD.keys().all(func(id: String) -> bool:
		return FileAccess.get_sha256("res://assets/map/" + id) == OLD[id])
	check(assets, "7 original map assets match ed76be4, byte for byte")
	_legacy.y = world.terrain.height(_legacy.x, _legacy.z)
	var file := FileAccess.open(World.world_path(Save.world_slot), FileAccess.WRITE)
	var row := [1, "chest", Vector3i.ZERO, 0, _legacy, 0.0, {"items": {"wood": 7}}]
	var pod_cell := Vector3i(-59, -2, 13)
	var pod := [2, "pod", pod_cell, 0, Vector3.ZERO, 0.0, {}]
	file.store_var({"version": 1, "now": Clock.DAY * 0.24, "day_length": Clock.DAY,
		"fish_ids": FishDB.ids().slice(0, 13), "pieces": [row, pod], "gone": {}, "goal": world.goal.save_state(), "ideas": ["pods", "windows"]})
	file.close()
	if _role == "solo":
		Net.play_solo()
	else:
		Net.profile_folder = _sync.path_join("packs")
		DirAccess.make_dir_recursive_absolute(Net.profile_folder)
		var port := 0
		for i in 12:
			port = randi_range(31000, 59000)
			if Net.host({"port": port, "keep_packs": "server"}) == "":
				break
		_write("port", str(port))
		if not Net.active:
			check(false, "host started")
			return
	await wait(0.25)
	_setup_player()
	check(world.isles.sites.size() == 5 and world.isles.land.sites[0] != 0, "old chest sends Threadwind to a spare site and all five residents load")
	_frozen_map()
	await _go(_legacy + Vector3.UP * 0.55, false)
	await tap("interact")
	check(main.hud.panels.kind == "chest" and world.base.pieces[1].data.items.wood == 7
		and world.base.pieces[1].pos == _legacy and world.terrain.height(_legacy.x, _legacy.z) == _legacy.y,
		"old chest opens in the same place with the same ground, stock and piece number")
	main.hud.panels.close()
	var water_home := Pieces.center(pod_cell) + Vector3.UP * 0.6
	check(world.base.is_pod(pod_cell) and not world.base.is_wet(water_home) and not world.is_rock(water_home),
		"an old pod inside the skipped disc stays dry and accessible")
	await _routines()
	await _comforts()
	if _role == "host":
		var joined := await until(func() -> bool: return world.players.size() == 2, 16.0)
		check(joined, "guest joined the old world over ENet")
		if not joined:
			return
		await _concurrent()
		await _walk_together()
	await _stories()
	_check_banter()
	await _walk_with()
	if _role == "solo":
		await _manners()
		await _in_the_grass()
	await _friendship()
	await _fish_wishes()
	if _role == "host":
		await _guest_fish_turn()
	world.save_world()
	Save.store()
	var key := world.isles.world_id
	var sites := world.isles.land.sites.duplicate()
	var old_book := _quest.local_book().duplicate(true)
	var built_before := world.base.pieces.size()
	Save.load_file()
	world.load_world()
	check(world.isles.world_id == key and world.isles.land.sites == sites and world.base.pieces.size() == built_before
		and world.isles.found.size() == 5 and Save.islander_book == old_book, "world clues, builds, island sites and player progress survive save and reload")
	if _role == "host":
		var done := await until(func() -> bool: return FileAccess.file_exists(_sync.path_join("finished")), 36.0)
		check(done and FileAccess.get_file_as_string(_sync.path_join("finished")) == "yes", "guest recovered its own server-kept book after reconnecting")
	if _role != "host":
		await _cost()


func _guest() -> void:
	await until(func() -> bool: return FileAccess.file_exists(_sync.path_join("port")), 25.0)
	var port := FileAccess.get_file_as_string(_sync.path_join("port")).to_int()
	Net.join("127.0.0.1:%d" % port)
	var joined := await until(func() -> bool: return world.isles.sites.size() == 5 and not _quest.authoritative_book(Net.my_id()).has("progress"), 16.0)
	check(joined and Save.guest, "guest receives the host's five sites and its server pack")
	if not joined or not Save.guest:
		_write("finished", "no")
		return
	await wait(0.35)
	_setup_player()
	await _concurrent()
	await _walk_together()
	await _stories()
	await _guest_fish()
	Save.store()
	var before := Save.islander_book.duplicate(true)
	await wait(0.6)
	Net.leave()
	await wait(0.4)
	Net.join("127.0.0.1:%d" % port)
	var again := await until(func() -> bool: return Save.guest and world.isles.sites.size() == 5 and Save.islander_book.progress.values().count("done") == 5, 16.0)
	check(again and Save.islander_book.progress == before.progress and Save.islander_book.hearts == before.hearts,
		"guest retrieves five completed stories independently of the host")
	_write("finished", "yes" if again else "no")


func _setup_player() -> void:
	me().set_physics_process(false)
	Save.pack = STOCK.duplicate()
	Save.tools = ["rod", "hammer"]
	Controls.set_menu_open(false)


func _write(key: String, value: String) -> void:
	var out := FileAccess.open(_sync.path_join(key), FileAccess.WRITE)
	if out != null:
		out.store_string(value)
		out.close()


func _legacy_scatter() -> Array:
	var tables: Array = [world.harvest.spots.duplicate(), world.harvest.kinds.duplicate(), world.beds.spots.duplicate()]
	var old_nodes: Array[Transform3D] = []
	for n: Node3D in world.harvest._nodes:
		old_nodes.append(n.transform)
	tables.append(old_nodes)
	for child: Node in world.scenery.get_children():
		if child is MultiMeshInstance3D:
			var mm: MultiMesh = child.multimesh
			var placements: Array[Transform3D] = []
			for i in mm.instance_count:
				placements.append(mm.get_instance_transform(i))
			tables.append(placements)
	for arch: Reef.Arch in world.reef.arches:
		tables.append([arch.at, arch.feet.duplicate()])
	for tile: Dictionary in world.reef._pending.values():
		for batch: Reef.Batch in tile.values():
			tables.append([batch.turns.duplicate(), batch.tints.duplicate()])
	return tables


func _frozen_map() -> void:
	var cuts := 0
	var wrong := 0
	var grid := world.terrain._grid
	var land := world.isles.land
	for z in Terrain.N:
		for x in Terrain.N:
			var a := z * Terrain.N + x
			if grid[a] == _baseline[a]:
				continue
			cuts += 1
			var p := Vector2(x, z) * Terrain.CELL - Vector2.ONE * Terrain.HALF
			var island := land.which(p)
			if island < 0 or p.distance_to(land.center(island)) > float(land.plans[island].radius) - sqrt(2.0) * Terrain.CELL:
				wrong += 1
	check(cuts > 1400 and wrong == 0, "%d of %d heights change, 0 triangles cross the protected boundary" % [cuts, grid.size()])
	check(_legacy_scatter() == _scene, "all %d harvest nodes, bait beds, plant and rock transforms and reef arches are identical" % world.harvest.kinds.size())
	for site: IsleSite in world.isles.sites.values():
		var ok := true
		for at: Vector3 in [site.work, site.plot, site.cover, site.fire]:
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 12, at + Vector3.DOWN * 0.8, World.ROCK)
			var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
			ok = ok and at.y > 0.3 and not hit.is_empty() and hit.position.distance_to(at) < 0.06
		check(ok, "%s has dry, walkable work, shelter, fire and plot ground" % IsleStories.PEOPLE[site.index].isle)
	var choices := land.sites.duplicate()
	var clear := 99.0
	for j in 3:
		land.sites = [j, j, j, j, j]
		world.terrain._grid = land.put(_baseline)
		var began := Time.get_ticks_usec()
		world.sealife.land_changed()
		print("  ray routes drawn again in %.1f ms" % ((Time.get_ticks_usec() - began) * 0.001))
		for beast: Sealife.Beast in world.sealife.beasts:
			if beast.sting != null:
				continue                # they lie on the sand
			for i in 430:
				var at := world.sealife.pose(beast, i * 3.7).origin
				clear = minf(clear, at.y - world.terrain.height(at.x, at.z))
	land.sites = choices
	world.terrain._grid = grid
	world.sealife.land_changed()
	check(clear > 1.0, "original sealife routes clear all 15 sites by at least %.2f m" % clear)


func _routines() -> void:
	var awake := true
	for site: IsleSite in world.isles.sites.values():
		var actor := site.actor
		var jobs := [0.06, 0.24, 0.46, 0.65, 0.89].map(func(p: float) -> int: return actor.schedule(Clock.DAY * p).job)
		awake = awake and jobs == [0, 1, 2, 3, 4]
	check(awake, "all five rounds have morning, work, fishing, fire and sleep")
	var rain := Rain.new()
	rain.name = "Weather"
	world.add_child(rain)
	rain.on = true
	await wait(0.57)
	var sheltered := true
	for site: IsleSite in world.isles.sites.values():
		var pose := site.actor.schedule(Clock.now)
		sheltered = sheltered and pose.job == 5 and pose.at == site.cover
	check(sheltered, "shared rain sends every resident under their canopy")
	rain.on = false
	rain.queue_free()
	await wait(0.55)


func _comforts() -> void:
	var beds := true
	for site: IsleSite in world.isles.sites.values():
		var pose := site.actor.schedule(Clock.DAY * 0.89)
		var ray := PhysicsRayQueryParameters3D.create(site.bed + Vector3.UP * 12, site.bed + Vector3.DOWN * 0.8, World.ROCK)
		var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
		beds = beds and pose.at == site.bed and pose.job == 4 and site.bed.y > 0.3 and not hit.is_empty() and hit.position.distance_to(site.bed) < 0.06
	check(beds, "every resident sleeps on their own bedroll on dry ground")
	var site: IsleSite = world.isles.sites[0]
	await _go(site.seat + Vector3.UP * 0.3, false)
	await tap("interact")
	var sat := me().sitting and me().global_position.distance_to(site.seat) < 0.1
	await tap("interact")
	await wait(0.2)
	check(sat and not me().sitting and me().global_position.y > world.terrain.height(me().global_position.x, me().global_position.z) - 0.1,
		"E sits on the log by an island fire and E stands up again")
	var door := site.home + Vector3(0, 0.92, 2.08 + 0.62)
	_notice = ""
	await _go(door, false)
	var knock := me().hands.prompt
	await tap("interact")
	await wait(0.1)
	check(knock == "E  Knock" and _notice.begins_with("No answer. Purl "), "E knocks on an island door and says where its islander is (%s, %s)" % [knock, _notice])
	var kettle: IsleSite = world.isles.sites[1]
	await _go(kettle.spring + Vector3.UP * 0.2, false)
	await tap("interact")
	var soaking := me().sitting and me().global_position.y < kettle.spring.y
	await tap("interact")
	await wait(0.2)
	check(soaking and not me().sitting, "E sits in Kettle Bank's warm spring and E climbs out")
	var tree: IsleSite = world.isles.sites[4]
	var ladder: Array = tree.ladders[0]
	var foot: Vector3 = ladder[0]
	var top: Vector3 = ladder[1]
	var inward: Vector3 = ladder[2]
	me().teleport(Vector3(foot.x, world.terrain.height(foot.x, foot.z) + 0.1, foot.z) - inward * 0.7)
	me().swimming = false
	face(top)
	await wait(0.3)
	var prompt := me().hands.prompt
	me().set_physics_process(true)
	press("forward")
	var up := await until(func() -> bool: return me().global_position.y > top.y - 0.05 and me().is_on_floor(), 6.0)
	press("forward", false)
	me().velocity = Vector3.ZERO
	await wait(0.3)
	me().set_physics_process(false)
	var on_deck := Vector2(me().global_position.x - top.x, me().global_position.z - top.z).dot(Vector2(inward.x, inward.z)) > 0.2
	check(prompt.contains("Climb") and up and on_deck and absf(me().global_position.y - top.y) < 0.3,
		"the Bobbin Hill tree ladder offers a climb and leads to the tree house deck")
	if not (up and on_deck):
		print("  ladder: prompt '%s', at %s, top %s, frozen %s sitting %s swimming %s menu %s physics %s" % [prompt, me().global_position, top,
			me().frozen, me().sitting, me().swimming, Controls.menu_open, me().is_physics_processing()])
	await _go(site.work + Vector3.UP * 0.88, false)


func _mod_story() -> void:
	var raw := {"id": "test_isles", "quests": [{"id": "cup", "who": "marm", "steps": [
		{"id": "ask", "kind": "talk", "line": "Could you spare a moment?"},
		{"id": "wood", "kind": "bring", "item": "wood", "count": 2, "line": "Two small logs, please."}]}]}
	var good := Mods.clean(raw)
	var before: Array = Mods.active
	Mods.active = [good]
	var guest := Mods.from_host(Mods.for_guests())
	Mods.active = before
	check(guest.size() == 1 and guest[0].quests == good.quests and good.quests[0].id == "test_isles_cup",
		"a mod story survives validation and the host-to-guest round trip under its stable ID")


func _concurrent() -> void:
	var site: IsleSite = world.isles.sites[0]
	await _go(site.work + Vector3.UP * 0.88, false)
	await _talk(0)
	var name := "host-open" if _role == "host" else "guest-open"
	var other := "guest-open" if _role == "host" else "host-open"
	_write(name, "yes")
	check(await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(other)), 12.0) and not _quest.panel.is_empty(),
		"%s and the other player can talk to Purl at the same time" % _role)
	_quest.close()


func _go(target: Vector3, wet: bool) -> void:
	_quest.close()
	var best := target + Vector3(0, -Player.EYE + 0.1, 2.1)
	for d: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD,
			Vector3(1, 0, 1).normalized(), Vector3(-1, 0, 1).normalized()]:
		var p := target + d * (2.5 if wet else 2.1)
		var h := world.terrain.height(p.x, p.z)
		p.y = maxf(h + 0.18, target.y - Player.EYE + (0.7 if wet else 0.0)) if wet else h + 0.08
		var eye := p + Vector3.UP * Player.EYE
		if (wet or p.y > 0.25) and eye.distance_to(target) < 3.65 and world.isles.open_view(eye, target):
			best = p
			break
	me().teleport(best)
	me().swimming = wet
	face(target)
	await wait(0.20)


func _talk(isle: int) -> bool:
	var site: IsleSite = world.isles.sites[isle]
	var at: Vector3 = site.actor.schedule(Clock.now).at + Vector3.UP * 0.90
	await _go(at, false)
	await wait(0.24)
	await tap("interact")
	var open := await until(func() -> bool: return not _quest.panel.is_empty(), 0.9)
	if not open:
		# The host may still see us on the way here. A person would press again.
		await wait(0.3)
		await tap("interact")
		open = await until(func() -> bool: return not _quest.panel.is_empty(), 0.9)
	if not open:
		print("  talk at ", at, " player ", me().global_position, " sees '", me().hands.prompt, "' ", " job ", site.actor.schedule(Clock.now).job)
	return open


func _answer(n: int) -> void:
	if _quest.panel.is_empty() or n >= _quest.panel.picks.size():
		return
	var old: int = _quest.panel.stamp
	var box := main.hud._root.get_node("IslandTalk") as IsleDialog
	await until(func() -> bool: return Time.get_ticks_msec() >= box._ready_at, 30.0)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_0 + box.number_of(n)
	key.pressed = true
	Input.parse_input_event(key)
	await until(func() -> bool: return _quest.panel.get("stamp", -1) != old, 1.4)
	key.pressed = false
	Input.parse_input_event(key)
	await wait(0.19)


func _stories() -> void:
	for i in IsleStories.STORIES.size():
		var site: IsleSite = world.isles.sites[i]
		var story: Dictionary = IsleStories.STORIES[i]
		for step: Dictionary in story.steps:
			if IsleBook.step(_quest.local_book(), story).get("id", "") != step.id:
				check(false, "%s expected %s before acting" % [story.name, step.id])
				break
			match str(step.kind):
				"build":
					await _build_step(i, step, site)
				"bring":
					await _bring_step(step, site)
			var talked := await _talk(i)
			if not talked:
				check(false, "%s can open the talk card for %s" % [story.name, step.id])
				break
			await _answer(0)
			check(_quest.panel.get("line", "") == step.line, "%s, %s shows its own dialogue" % [story.name, step.id])
			if _role == "guest" and step.id == "soften" and not _quest.panel.is_empty():
				_quest._choose.rpc_id(1, _quest.panel.stamp, 0, {"fibre": 2}, "123456789abcdef123456789")
				await wait(0.35)
				check(IsleBook.step(_quest.local_book(), story).id == "soften" and _quest.panel.is_empty(),
					"host rejects an altered delivery amount")
				await _talk(i)
				await _answer(0)
			await _answer(0)
			if step.kind == "find":
				var spot: Vector3 = site.marks[step.mark]
				await _go(spot, spot.y < 0.15)
				await tap("interact")
			if step.kind == "photo":
				await _photograph()
			var next := await until(func() -> bool: return IsleBook.step(_quest.local_book(), story).get("id", "") != step.id, 1.8)
			check(next, "%s advances through %s" % [story.name, step.id])
			if not next:
				print("  panel ", _quest.panel.get("line", ""), " prompt ", me().hands.prompt, " position ", me().global_position, " notice ", _notice)
				break
			_steps += 1
			_quest.close()
		check(_quest.local_book().progress.get(story.id) == "done", "%s completes" % story.name)
	check(_steps == 26, "%s finishes all %d of 26 real story steps, %d shared pieces already standing" % [_role, _steps, _prebuilt])


func _build_step(i: int, step: Dictionary, site: IsleSite) -> void:
	await _go(site.plot + Vector3.UP * 0.18, false)
	if world.isles.built(i, step.piece):
		_prebuilt += 1
		return
	var why := world.base.build(step.piece, Vector3i.ZERO, 0, site.plot, 0.0)
	var made := await until(func() -> bool: return world.isles.built(i, step.piece), 1.1)
	check(made, "normal building on %s's plot places %s %s" % [IsleStories.PEOPLE[i].name, step.piece, why])


func _bring_step(step: Dictionary, site: IsleSite) -> void:
	if Save.count(step.item) >= step.count:
		return
	var initial := Save.count(step.item)
	for i in site.resources.size():
		if world.isles.regrow.has("%d_%d" % [site.index, i]):
			continue
		await _go(site.resources[i] + Vector3.UP * 0.33, false)
		await tap("interact")
		if await until(func() -> bool: return Save.count(step.item) > initial, 0.7):
			break
	check(Save.count(step.item) >= step.count and Save.count(step.item) > initial, "E gathers %s from a real, shared island plant" % step.item)


func _photograph() -> void:
	var id := FishDB.ids().find("wickflash")
	var site: IsleSite = world.isles.sites[2]
	var water := site.ground(Vector2(-2, -4))
	var close := Vector3.INF
	var fish_id := 0
	for one: int in world.shoal.views:
		var fish: FishView = world.shoal.views[one]
		if fish.species == id and fish.position.distance_squared_to(water) < close.distance_squared_to(water):
			close = fish.position
			fish_id = one
	if not close.is_finite():
		check(false, "a Wickflash is in the live shoal")
		return
	await _go(close, true)
	var wrong := me().yaw
	var taps := [0]
	var pressed := func() -> void: taps[0] += 1
	Controls.photo_pressed.connect(pressed)
	me().yaw += PI
	await wait(0.18)
	_quest._photo.rpc_id(1, fish_id)
	await _photo_key()
	await wait(0.15)
	check(_quest.local_book().progress.get("wicket_light") == "glint", "a picture facing away cannot count, even if the fish ID is sent to the host")
	me().yaw = wrong
	await wait(0.55)
	for tries in 3:
		for fish: FishView in world.shoal.views.values():
			if fish.species == id and fish.position.distance_to(close) < 6.0:
				face(fish.position)
				break
		await wait(0.15)
		await _photo_key()
		if await until(func() -> bool: return _quest.local_book().progress.get("wicket_light") != "glint", 0.56):
			break
	Controls.photo_pressed.disconnect(pressed)
	check(taps[0] >= 2, "%d presses reach the existing picture action" % int(taps[0]))
	if _quest.local_book().progress.get("wicket_light") == "glint":
		print("  photo camera menu ", Controls.menu_open, " last ", _quest._last_photo, " now ", Time.get_ticks_msec())


func _photo_key() -> void:
	var event := Controls.event_for(Controls.keys_of("photo")[0]) as InputEventKey
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await get_tree().physics_frame
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()


func _check_banter() -> void:
	var all := true
	for lines: Array in IsleBanter.LINES:
		all = all and lines.size() >= 40 and lines.all(func(line: String) -> bool: return not line.contains("!") and not line.contains("—"))
	check(all, "every resident has at least 40 distinct quiet lines")


## Asked for a walk, an islander keeps to the path you take and goes back to their day after.
func _walk_with() -> void:
	var site: IsleSite = world.isles.sites[1]
	var walks := world.isles.walks
	Clock.now = floorf(Clock.now / Clock.DAY) * Clock.DAY + Clock.DAY * 0.30
	if not await _talk(1):
		check(false, "Marm can be talked to before a walk")
		return
	var ask := _pick("walk")
	check(ask >= 0 and _quest.panel.picks.size() == 4, "an islander can be asked for a walk, a fourth answer")
	await _answer(ask)
	check(walks.walking_with(1) == me().id and _quest.panel.is_empty(), "Walk with me starts a walk")
	var from := me().global_position
	var to := site.ground(Vector2(5, 8))
	for i in 10:
		var at := from.lerp(to, (i + 1) / 10.0)
		at.y = world.terrain.height(at.x, at.z) + 0.08
		me().teleport(at)
		# This test holds the clock; walks run on world time.
		Clock.now += 0.3
		await wait(0.3)
	for i in 10:
		Clock.now += 0.3
		await wait(0.3)
	var pose := site.actor.schedule(Clock.now)
	var gap: float = pose.at.distance_to(me().global_position)
	check(pose.job == IsleResident.WALKING and gap > 0.9 and gap < 3.2, "%s keeps a step behind (%.1f m)" % [IsleStories.PEOPLE[1].name, gap])
	if not await _talk(1):
		check(false, "Marm can be talked to on the walk")
		return
	await _answer(_pick("part"))
	check(walks.walks.has(1) and walks.walks[1].home, "That's all, thanks sends them back")
	check(await until(func() -> bool:
		Clock.now += 0.1
		return site.actor.walk_plan.is_empty(), 30.0), "and they pick their day up again")
	var day := site.actor.schedule(Clock.now)
	check(day.job != IsleResident.WALKING and site.actor.day_pose(Clock.now).at.distance_to(day.at) < 0.01, "back on their own routine")


## Talking is easy to begin, easy to read and hard to get wrong, and whoever walks along keeps out of the way.
func _manners() -> void:
	var site: IsleSite = world.isles.sites[1]
	var box := main.hud._root.get_node("IslandTalk") as IsleDialog
	var actor := site.actor
	Clock.now = floorf(Clock.now / Clock.DAY) * Clock.DAY + Clock.DAY * 0.30
	Save.give({"stone": 3, "kettle_mint": 3, "potato": 2})
	var feet: Vector3 = actor.schedule(Clock.now).at
	await _go(feet + Vector3.UP * 0.9, false)
	var way := (me().global_position - feet).slide(Vector3.UP).normalized()
	for far: float in [0.7, 1.7, 3.0]:
		var at := feet + way * far
		at.y = world.terrain.height(at.x, at.z) + 0.05
		me().teleport(at)
		face(Vector3(feet.x, me().eye().y, feet.z))
		await wait(0.2)
		check(me().hands.prompt.contains("Talk to Marm"), "looking straight ahead at Marm from %.1f m offers a talk" % far)
	await tap("interact")
	check(await until(func() -> bool: return not _quest.panel.is_empty(), 2.0), "and it begins")
	await get_tree().process_frame
	check(actor.speech.is_processing() and actor.speech.wordless and (actor.speech.bubble == null or not actor.speech.bubble.visible) and not actor.display_name.visible,
		"the words stand in the box only, the voice goes on")
	var stamp: int = _quest.panel.stamp
	_press(KEY_0 + box.number_of(_pick("gift")))
	check(_quest.panel.stamp == stamp, "a press meant for the card before does nothing to a new one")
	var safe := true
	var still := true
	var homes := box._homes.duplicate()
	for page: String in ["story", "wish", "gift"]:
		var i := _pick(page)
		if i < 0:
			continue
		var place := box._on.find(i)
		await get_tree().process_frame
		await get_tree().process_frame
		var spots := box._buttons.map(func(one: Button) -> Vector2: return one.get_global_rect().get_center())
		var places := box._on.filter(func(n: int) -> bool: return n >= 0).size()
		await _answer(i)
		await get_tree().process_frame
		for at: Vector2 in spots if places > 2 and _quest.panel.picks.size() > 2 else []:
			var under := box._buttons.filter(func(one: Button) -> bool: return one.get_global_rect().has_point(at))
			still = still and under.size() <= 1 and (under.is_empty() or absf(under[0].get_global_rect().get_center().y - at.y) < 2.0)
		var picks: Array = _quest.panel.picks
		safe = safe and (box._on[place] < 0 or not IsleDialog._risky(picks[box._on[place]])) and box._on.filter(func(n: int) -> bool: return n >= 0).size() == picks.size()
		var back := _pick("back")
		if back >= 0:
			safe = safe and box._on[3] == back
			await _answer(back)
		else:
			_quest.close()
			await _talk(1)
	check(safe, "nothing is given away where the last press was, and Back is always the last place")
	check(still, "and the answers' places don't move on the screen, however long the words are")
	check(homes.keys().all(func(key: String) -> bool: return box._homes.get(key, homes[key]) == homes[key]), "what stays on the card stays where it was")
	Save.hot = 0
	await _answer(_pick("walk"))
	check(Save.hot == 0, "the number of an answer doesn't take something else in the paw")
	check(actor.speech.is_processing() and not actor.speech.wordless, "what they say as they set off is heard")
	await _pass_time(4.0)
	var there: Vector3 = actor.schedule(Clock.now).at
	check(_off(there) > deg_to_rad(60) and there.distance_to(me().global_position) < 3.3, "then they come round to your side (%d degrees)" % rad_to_deg(_off(there)))
	# Right up to them, and they make room.
	var near := there + (me().global_position - there).slide(Vector3.UP).normalized() * 1.2
	near.y = world.terrain.height(near.x, near.z) + 0.05
	me().teleport(near)
	face(there + Vector3.UP)
	await _pass_time(3.0)
	there = actor.schedule(Clock.now).at
	check(there.distance_to(me().global_position) > 1.8 and _off(there) > deg_to_rad(60), "in front of your nose they make way (%.1f m, %d degrees)" % [there.distance_to(me().global_position), rad_to_deg(_off(there))])
	await wait(1.5)
	var beside := (there - me().global_position).slide(Vector3.UP).rotated(Vector3.UP, 0.42)
	face(me().global_position + beside + Vector3.UP * 0.9)
	await wait(0.1)
	check(not me().hands.prompt.contains("Talk to"), "a look past somebody who walks with you isn't for them")
	face(there + Vector3.UP * 0.9)
	await wait(0.1)
	check(me().hands.prompt.contains("Talk to Marm"), "a look at them is")
	world.isles.walks.stop(1)
	await until(func() -> bool:
		Clock.now += 0.1
		return actor.walk_plan.is_empty(), 30.0)
	# Their day moves on in the middle of a talk.
	Clock.now = floorf(Clock.now / Clock.DAY) * Clock.DAY + Clock.DAY * IsleResident.TIMES[2] - 3.0
	there = actor.schedule(Clock.now).at
	await _talk(1)
	Clock.now += 6.0
	await wait(0.6)
	check(not _quest.panel.is_empty() and actor.schedule(Clock.now).at.distance_to(there) < 0.1, "whoever talks to you doesn't walk off in the middle of it")
	_press(KEY_E)
	await wait(0.3)
	check(_quest.panel.is_empty(), "E ends it, and doesn't begin it again")
	await _pass_time(1.0)
	Clock.now += IsleWalks.READING
	check(await until(func() -> bool:
		Clock.now += 0.1
		return actor.walk_plan.is_empty(), 40.0) and actor.schedule(Clock.now).at.distance_to(actor.day_pose(Clock.now).at) < 0.1, "and goes on with their day afterwards")


## Whoever we point at comes before the grass behind them.
func _in_the_grass() -> void:
	var h := world.harvest
	for i in h.kinds.size():
		var spot := h.spots[i]
		var from := spot + Vector3(0, 0.05, 2.4)
		from.y = world.terrain.height(from.x, from.z) + 0.05
		if h.kinds[i] != "tuft" or not h.is_there(i) or absf(from.y - spot.y) > 0.4 or spot.y < 1.0:
			continue
		me().teleport(from)
		await wait(0.4)
		var middle := h.middle(i)
		face(middle)
		await wait(0.2)
		if not me().hands.prompt.contains("Dry grass"):
			continue
		var guest := Critter.new()
		world.add_child(guest)
		guest.global_position = Vector3(spot.x, world.terrain.height(spot.x, spot.z + 0.6), spot.z + 0.6)
		face(guest.global_position + Vector3.UP * 0.5)
		await wait(0.2)
		var belly := me().hands.prompt
		guest.queue_free()
		await wait(0.2)
		check(not belly.contains("Dry grass") and me().hands.prompt.contains("Dry grass"), "pointing at somebody isn't for the grass behind them ('%s', then '%s')" % [belly, me().hands.prompt])
		return
	check(false, "a tuft of grass to stand by")


## How far round from where we look somebody is.
func _off(at: Vector3) -> float:
	return absf((at - me().global_position).slide(Vector3.UP).signed_angle_to(Vector3.FORWARD.rotated(Vector3.UP, me().yaw), Vector3.UP))


## This suite holds the clock; walks run on world time.
func _pass_time(seconds: float) -> void:
	for i in roundi(seconds / 0.1):
		Clock.now += 0.1
		await wait(0.1)


func _press(code: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()


## A guest walks with Purl: both copies agree where she is, and she goes back to her day after.
func _walk_together() -> void:
	var site: IsleSite = world.isles.sites[0]
	var walks := world.isles.walks
	if _role == "host":
		check(await _host_clock(func() -> bool: return _seen("isle-walk-pos"), 40.0), "the guest walked with Purl")
		var theirs: Vector3 = str_to_var(_read("isle-walk-pos"))
		var ours: Vector3 = site.actor.schedule(Clock.now).at
		var guest := 0
		for peer: int in world.players:
			if peer != 1:
				guest = peer
		var you: Vector3 = world.players[guest].net_position if world.players.has(guest) else Vector3.INF
		check(walks.walking_with(0) == guest and theirs.distance_to(ours) < 0.3 and ours.distance_to(you) < 3.2,
			"host and guest agree where Purl walks (%.2f m apart), close behind the guest (%.1f m)" % [theirs.distance_to(ours), ours.distance_to(you)])
		_write("isle-walk-agreed", "")
		check(await _host_clock(func() -> bool: return _seen("isle-walk-done"), 40.0) and not walks.walks.has(0),
			"Purl is back on her own day for everybody")
		return
	if not await _talk(0) or _pick("walk") < 0:
		check(false, "the guest can ask Purl for a walk")
		_write("isle-walk-pos", var_to_str(Vector3.INF))
		return
	await _answer(_pick("walk"))
	check(await until(func() -> bool: return not site.actor.walk_plan.is_empty(), 3.0), "the guest's copy sees Purl come along")
	for target: Vector3 in [site.ground(Vector2(2, 6)), site.ground(Vector2(4, 10))]:
		var from := me().global_position
		for i in 8:
			var at := from.lerp(target, (i + 1) / 8.0)
			at.y = world.terrain.height(at.x, at.z) + 0.08
			me().teleport(at)
			await wait(0.3)
	await wait(3.0)
	var pose := site.actor.schedule(Clock.now)
	var gap: float = pose.at.distance_to(me().global_position)
	check(pose.job == IsleResident.WALKING and gap > 0.9 and gap < 3.2 and site.actor.position.distance_to(pose.at) < 0.4,
		"on the guest's own copy Purl keeps a step behind (%.1f m)" % gap)
	_write("isle-walk-pos", var_to_str(pose.at))
	await until(func() -> bool: return _seen("isle-walk-agreed"), 10.0)
	if await _talk(0):
		await _answer(_pick("part"))
	check(await until(func() -> bool: return site.actor.walk_plan.is_empty(), 30.0), "the guest sees Purl go back to her day")
	_write("isle-walk-done", "")


## Wait while moving world time on, as a host would.
func _host_clock(done: Callable, seconds: float) -> bool:
	var send := [0.0]
	return await until(func() -> bool:
		var step := get_physics_process_delta_time()
		Clock.now += step
		send[0] -= step
		if send[0] <= 0.0:
			send[0] = 0.25
			world.clock._set_now.rpc(Clock.now)
		return done.call(), seconds)


func _seen(key: String) -> bool:
	return FileAccess.file_exists(_sync.path_join(key))


func _read(key: String) -> String:
	return FileAccess.get_file_as_string(_sync.path_join(key))


func _pick(action: String) -> int:
	var picks: Array = _quest.panel.get("picks", [])
	for i in picks.size():
		if picks[i].action == action:
			return i
	return -1


func _friendship() -> void:
	var person: Dictionary = IsleStories.PEOPLE[0]
	var initial: int = _quest.local_book().hearts[person.id]
	if not await _talk(0):
		check(false, "Purl available for friendship")
		return
	await _answer(2)
	await _answer(0)
	check(_quest.local_book().hearts[person.id] == initial + 1, "a liked present adds a heart")
	_quest.close()
	# Fish days have their own checks below; this one is about things.
	if IsleWishes.fish_day(0, Clock.day()):
		Clock.now += Clock.DAY
	await _talk(0)
	await _answer(1)
	await _answer(0)
	check(_quest.local_book().wishes.has(person.id), "one small wish is accepted into the book")
	Clock.now += 2 * Clock.DAY
	await _talk(0)
	await _answer(1)
	await _answer(0)
	check(not _quest.local_book().wishes.has(person.id), "an open wish can be finished two days later")
	_quest.close()
	var started := await _talk(0)
	check(started, "Purl still talks on a new day")
	_quest.close()
	me().teleport(Scenery.SPAWN)
	_quest.claim(0, 0)
	await wait(0.31)
	check(Save.count("seed_flax") == 3 and IsleBook.has_letter(_quest.local_book(), 0, 0), "the post gull delivers the seeds once")
	_quest.claim(0, 0)
	await wait(0.31)
	check(Save.count("seed_flax") == 3, "reopening the letter cannot duplicate its parcel")
	_quest.claim(0, 1)
	await wait(0.31)
	check(world.isles.knows_plan(person.piece), "the plan opens its special building piece")
	var book := _quest.authoritative_book(1)
	IsleBook.add_hearts(book, person.id, 10)
	_quest._sync(1)
	var box := Vector3(0.62, Scenery.DECK, -37.7)
	var why := world.base.build("isle_mailbox", Vector3i.ZERO, 0, box, 0.0)
	await get_tree().physics_frame
	me().teleport(Vector3(0.45, Scenery.DECK + 0.08, -35.6))
	face(box + Vector3.UP * 0.96)
	await wait(0.2)
	await tap("interact")
	var mailbox: int = main.hud.panels.id if main.hud.panels.kind == "letters" else 0
	check(why.is_empty() and mailbox > 0, "E opens the Letters page at a normal built mailbox")
	_quest.claim(0, 2, mailbox)
	await wait(0.30)
	main.hud.panels.close()
	_quest.claim(0, 3)
	await wait(0.30)
	_quest.claim(0, 4)
	await wait(0.30)
	check(Save.can_wear(person.clothes) and _quest.allows_hook(1, 0), "letters unlock a unique outfit and the island fish")
	Clock.now += Clock.DAY
	await wait(0.55)
	var site: IsleSite = world.isles.sites[0]
	check(site.actor.visiting.is_finite(), "a friend comes to the player's base")
	if site.actor.visiting.is_finite():
		await _talk(0)
		check(_quest.panel.get("line", "") == person.visit and _quest.local_book().visits.has(person.id), "the visitor comments and the visit is remembered")
		_quest.close()


## Purl on a fish day: sprats from the bag, then a size wish that a small fish can't
## answer, a refused answer that gives the same fish back, and letting a wish go.
func _fish_wishes() -> void:
	_fish_rows()
	var purl: Dictionary = IsleStories.PEOPLE[0]
	var sprat := FishDB.ids().find("sprat")
	var seam := FishDB.ids().find("seam_fin")
	Clock.now += Clock.DAY
	if not IsleWishes.fish_day(0, Clock.day()):
		Clock.now += Clock.DAY
	var lamp := FishDB.ids().find("lampion")
	Save.bag = [_fish(sprat, 0.2), _fish(sprat, 0.31), _fish(sprat, 0.44), _fish(lamp, 0.5)]
	var money := Save.money
	var grass := Save.count("sailgrass")
	await _talk(0)
	await _answer(1)
	var line: String = _quest.panel.get("line", "")
	check(line.contains("3 Puddle Sprats") and line.contains("In return: $"), "on a fish day Purl wishes for the sprats in the bag")
	await _answer(0)
	var wish: Dictionary = _quest.local_book().wishes.get(purl.id, {})
	check(IsleWishes.is_fish(wish) and _quest.tracked_line == "Catch 3 Puddle Sprats for Purl", "the fish wish is followed as \"%s\"" % _quest.tracked_line)
	check(IsleWishes.asked_by(_quest.local_book(), sprat, 0.3) == "Purl" and IsleWishes.asked_by(_quest.local_book(), lamp, 0.5) == "",
		"a catch card says who asked for that fish")
	await _talk(0)
	await _answer(1)
	await _answer(0)
	var thanks := IsleWishes.reward(0, wish)
	await until(func() -> bool: return Save.money > money, 1.5)
	check(not _quest.local_book().wishes.has(purl.id) and Save.bag.size() == 1 and int(Save.bag[0].species) == lamp
		and Save.money == money + thanks.money and Save.count("sailgrass") == grass + thanks.gift.sailgrass,
		"three sprats pay the wish, $%d and %d sailgrass come back, the lampion stays" % [thanks.money, thanks.gift.sailgrass])
	# A size wish, opened the way the host keeps it.
	Clock.now += Clock.DAY
	var big := {"fish": "seam_fin", "count": 1, "kg": 1.4}
	_quest.authoritative_book(1).wishes[purl.id] = big
	_quest._sync(1)
	Save.bag = [_fish(seam, 0.9)]
	await wait(0.2)
	await _talk(0)
	await _answer(1)
	check(_quest.panel.get("line", "").contains("a Seamfin of 1.4 kg or more"), "Purl asks for a big seamfin by its weight")
	await _answer(0)
	check(Save.bag.size() == 1 and _notice == "You need a Seamfin of 1.4 kg or more" and _quest.local_book().wishes.has(purl.id),
		"a seamfin of 0.9 kg can't answer it and stays in the bag")
	Save.bag.append(_fish(seam, 2.05))
	Save.bag.append(_fish(seam, 1.62))
	var kept: Array = Save.bag.duplicate(true)
	money = Save.money
	_quest.close()
	await _talk(0)
	await _answer(1)
	me().teleport(Scenery.SPAWN)
	_quest.answer(0)
	await until(func() -> bool: return not Save.islander_payment.has(world.isles.world_id), 1.5)
	var same := Save.bag.size() == 3 and Save.bag.all(func(f: Dictionary) -> bool: return kept.has(f))
	check(same and Save.money == money and _quest.local_book().wishes.has(purl.id), "a refused answer gives back the very same fish")
	await _talk(0)
	await _answer(1)
	await _answer(0)
	await until(func() -> bool: return Save.money > money, 1.5)
	var weights: Array = Save.bag.map(func(f: Dictionary) -> float: return f.weight)
	check(Save.money == money + IsleWishes.reward(0, big).money and weights.has(2.05) and weights.has(0.9) and not weights.has(1.62),
		"the smallest seamfin big enough pays, the 2 kg one stays")
	# Letting a fish wish go.
	Clock.now += Clock.DAY
	_quest.authoritative_book(1).wishes[purl.id] = {"fish": "noodle_eel", "count": 1, "kg": 6.0}
	_quest._sync(1)
	await wait(0.2)
	await _talk(0)
	await _answer(1)
	await _answer(1)
	check(not _quest.local_book().wishes.has(purl.id), "\"Another time\" lets a hard fish wish go")
	await _answer(1)
	check(_quest.panel.get("line", "").begins_with("That's all I needed today"), "and no other wish comes the same day")
	_quest.close()
	# Old and odd saves.
	var raw := {"wishes": {"purl": big, "marm": {"fish": "brickback", "count": 1, "kg": 9.0}, "tuck": {"item": "wood", "count": 2}, "moth": {"fish": "echo"}}}
	var tidy := IsleBook.tidy(raw)
	check(tidy.wishes.get("purl") == big and not tidy.wishes.has("marm") and not tidy.wishes.has("moth") and tidy.wishes.tuck.item == "wood",
		"saved fish wishes load, made-up ones are dropped")
	var key := "ab".repeat(12)
	var pays := IsleBook.tidy_payments({key: {"id": "cd".repeat(12), "cost": {"fish:%d" % seam: 1},
		"fish": [{"fish_id": "seam_fin", "weight": 1.62, "value": 30}], "gift": {"sailgrass": 3}}})
	check(pays.has(key) and pays[key].fish[0].weight == 1.62 and pays[key].gift == {"sailgrass": 3}, "a fish payment in a save keeps its fish")
	Save.bag = []


## Every fish wish names a real fish, says it plainly, pays better than the shop and fits the card.
func _fish_rows() -> void:
	var bad := PackedStringArray()
	for isle in IsleStories.PEOPLE.size():
		var open := 0
		for row: Dictionary in IsleWishes.FISH[isle]:
			var wish := IsleWishes.wish_of(row)
			var n := IsleWishes.species(wish)
			if n < 0:
				bad.append(row.fish)
				continue
			var s := FishDB.get_species(n)
			var text := "%s\n%s" % [IsleWishes.line(isle, wish), IsleWishes.reward_text(isle, wish)]
			var shop := FishDB.value_of(n, maxf(float(wish.kg), s.weight.y)) * int(wish.count)
			if text.contains("!") or text.contains("—") or str(row.line).count("%s") != 1 or IsleWishes.reward(isle, wish).money <= shop * 0.9:
				bad.append(text)
			var size := UiKit.FONT.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, 610, 23)
			if size.y > 23 * 4.6:
				bad.append("too tall: " + text)
			if not row.has("hearts") and not row.has("letter"):
				open += 1
		if open < 2:
			bad.append("%s has %d open rows" % [IsleStories.PEOPLE[isle].name, open])
	check(bad.is_empty(), "every islander's fish wishes are real, plain, fit the card and pay over the shop %s" % ", ".join(bad))


func _fish(n: int, weight: float) -> Dictionary:
	return {"species": n, "weight": weight, "value": FishDB.value_of(n, weight)}


## The host opens a fish wish with Tuck for the guest and waits while it pays.
func _guest_fish_turn() -> void:
	var guest := 0
	for peer: int in world.players:
		if peer != 1:
			guest = peer
	var book := _quest.authoritative_book(guest)
	if book.is_empty():
		check(false, "the guest is here for its fish wish")
		return
	book.wishes["tuck"] = {"fish": "butterbelly", "count": 1, "kg": 0.0}
	_quest._sync(guest)
	_write("fish_turn", "yes")
	var done := await until(func() -> bool: return FileAccess.file_exists(_sync.path_join("fish_done")), 30.0)
	check(done and not _quest.authoritative_book(guest).wishes.has("tuck"), "the guest's fish wish is finished on the host")


## The guest pays Tuck a butterbelly over ENet: first refused from afar, then for real.
func _guest_fish() -> void:
	var turn := await until(func() -> bool: return FileAccess.file_exists(_sync.path_join("fish_turn")), 50.0)
	turn = turn and await until(func() -> bool: return IsleWishes.is_fish(_quest.local_book().wishes.get("tuck")), 3.0)
	check(turn, "the host opens a fish wish with Tuck for the guest")
	if not turn:
		_write("fish_done", "no")
		return
	var belly := FishDB.ids().find("butterbelly")
	Save.bag = [_fish(belly, 0.95), _fish(belly, 1.3)]
	var kept: Array = Save.bag.duplicate(true)
	var money := Save.money
	var nuts := Save.count("bobbin_nut")
	await _talk(4)
	await _answer(1)
	me().teleport(Scenery.SPAWN)
	await wait(0.5)
	_quest.answer(0)
	await until(func() -> bool: return not Save.islander_payment.has(world.isles.world_id), 2.0)
	check(Save.bag.size() == 2 and Save.bag.all(func(f: Dictionary) -> bool: return kept.has(f)) and Save.money == money,
		"a guest's fish come back whole when the host refuses from afar")
	await _talk(4)
	await _answer(1)
	await _answer(0)
	await until(func() -> bool: return Save.money > money, 2.0)
	var thanks := IsleWishes.reward(4, {"fish": "butterbelly", "count": 1, "kg": 0.0})
	check(Save.bag.size() == 1 and float(Save.bag[0].weight) == 1.3 and Save.money == money + thanks.money and Save.count("bobbin_nut") == nuts + thanks.gift.bobbin_nut,
		"a guest pays Tuck one butterbelly and gets $%d and %d bobbin nuts" % [thanks.money, thanks.gift.bobbin_nut])
	_quest.close()
	_write("fish_done", "yes")


func _cost() -> void:
	var rows := world.base.save_state()
	for i in 640:
		var cell := Vector3i(i % 32 - 16, 2, (i / 32) - 20)
		rows.append([3000 + i, "floor", cell, 0, Vector3.ZERO, 0.0, {}])
	world.base.load_state(rows)
	for peer in range(2, 33):
		Net.roster[peer] = {"name": "Load %d" % peer, "color": peer % 6, "look": {}}
	world._sync_players()
	me().teleport(Scenery.SPAWN)
	Engine.max_fps = 0
	await wait(0.5)
	var active := await _frame_cost(95)
	var choices := world.isles.land.sites.duplicate()
	world.isles.layout(IsleLand.NONE.duplicate())
	await wait(0.5)
	var plain := await _frame_cost(95)
	world.isles.layout(choices)
	await wait(0.3)
	var script_usec := 0
	for i in 900:
		var began := Time.get_ticks_usec()
		world.isles._process(1.0 / 60.0)
		world.isles.hands(me())
		script_usec += Time.get_ticks_usec() - began
	print("MEASURE 32 players and %d pieces, headless frame median %.3f ms with islands, %.3f ms without; island host tick and hands %.3f ms/frame" % [
		world.base.pieces.size(), active, plain, script_usec / 900_000.0])
	for peer in range(2, 33):
		Net.roster.erase(peer)
	world._sync_players()
	world.base.load_state(rows.slice(0, rows.size() - 640))
	await wait(0.15)


func _frame_cost(n: int) -> float:
	var samples := PackedFloat64Array()
	var before := Time.get_ticks_usec()
	for i in n:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		samples.append((now - before) * 0.001)
		before = now
	samples.sort()
	return samples[samples.size() / 2]
