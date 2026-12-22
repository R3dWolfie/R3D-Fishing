extends Bot

const LABELS := ["threadwind", "kettle-bank", "wickwater", "velvet-brim", "bobbin-hill"]
const SEA_SIDE := [
	Vector3(16, 4.2, 30), Vector3(16, 5.2, 31), Vector3(-26, 12.2, 24),
	Vector3(16, 4.8, 31), Vector3(17, 5.2, 33),
]
const LAND_SIDE := [
	Vector2(3, 10), Vector2(-10, 7), Vector2(-8, 14), Vector2(4, 10), Vector2(6, 8),
]
var folder := ""
var only := ""
var cam := Camera3D.new()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if folder.is_empty():
		finish()
		return
	seed(992)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 1
	Settings.now.bubbles = true
	Settings.now.wildlife = true
	Net.play_solo()
	await get_tree().process_frame
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	me().set_physics_process(false)
	world.add_child(cam)
	cam.far = 900.0
	cam.make_current()
	Controls.clean = true
	for i in LABELS.size():
		if only and only != LABELS[i] and only != "talk":
			continue
		var site: IsleSite = world.isles.sites[i]
		var center := Vector3(site.center.x, 0, site.center.y)
		var label: String = LABELS[i]
		if only != "talk":
			Clock.now = Clock.DAY * 0.215
			_pose(center + SEA_SIDE[i], site.home.lerp(center, 0.44) + Vector3.UP * 2.1, 54.0)
			await _snap(label + "-sea")
			Clock.now = Clock.DAY * 0.238
			var path := site.ground(LAND_SIDE[i])
			var feature := site.home + Vector3.UP * 2.8
			if i == 1:
				feature = site.ground(Vector2(-5.2, 0.7)) + Vector3.UP * 1.56
			if i == 2:
				feature = site.ground(Vector2(-5, -4)) + Vector3.UP * 2.7
			if i == 3:
				path = site.ground(Vector2(10.2, 11.6))
				feature = site.home.lerp(site.ground(Vector2(9, 5)), 0.18) + Vector3.UP * 2.7
			_pose(path + Vector3.UP * (3.4 if i in [1, 2] else 2.25), feature, 64.0)
			await _snap(label + "-land")
			Clock.now = Clock.DAY * 0.845
			var night: Vector3 = center + SEA_SIDE[i] * Vector3(0.66, 0.72, 0.68)
			_pose(night, site.home.lerp(center, 0.29) + Vector3.UP * 1.35, 58.0)
			await _snap(label + "-night")
			Clock.now = Clock.DAY * 0.252
			var at := site.work
			var wanted := at + Vector3.UP * (1.02 if i == 3 else 0.90)
			_pose(at + Vector3(0.16, 1.23, 3.37 if i == 3 else 3.23), wanted, 40.0 if i == 3 else 36.0)
			me().teleport(at + Vector3(0.16, 0, 2.76))
			await _snap(label + "-resident")
	if only.is_empty() or only == "talk":
		Controls.clean = false
		Clock.now = Clock.DAY * 0.252
		var site: IsleSite = world.isles.sites[0]
		var at := site.work
		var near := at + Vector3(0.18, 0, 3.42)
		me().teleport(near)
		me().swimming = false
		face(at + Vector3.UP * 0.95)
		_pose(near + Vector3.UP * 1.62, at + Vector3.UP * 1.49, 53.0)
		main.hud._note_left = 0
		world.isles.quests.talk(0)
		await _snap("talk")
		var panel := main.hud._root.get_node("IslandTalk") as IsleDialog
		var screen := get_viewport().get_visible_rect()
		var fits := panel.is_visible_in_tree() and panel._box != null and screen.encloses(panel._box.get_global_rect())
		if not fits and panel._box != null:
			print("  talk bounds ", panel._box.get_global_rect(), " in ", screen, " parent ", panel.size)
		check(fits, "talk and its answers fit on screen")
		# Day one is a fish day for Purl: her small wish is a fish, with what she gives back.
		world.isles.quests.answer(1)
		await wait(0.4)
		await _snap("fish-wish")
		check(panel._box != null and screen.encloses(panel._box.get_global_rect()), "a fish wish and its answers fit on screen")
		world.isles.quests.answer(0)
		await wait(0.4)
		var wish: Variant = world.isles.quests.local_book().wishes.get("purl")
		if IsleWishes.is_fish(wish):
			main.hud._show_card(IsleWishes.species(wish), maxf(1.4, float(wish.kg) + 0.2), false)
			await wait(0.5)
			await _snap("catch-asked")
		world.isles.quests.close()
		var book := world.isles.quests.authoritative_book(1)
		book.progress.purl_wind = "soften"
		book.hearts.purl = 5
		world.isles.quests._sync(1)
		main.hud.panels.open("letters")
		await _snap("letters")
		main.hud.panels.close()
		main.hud.panels.open("pack")
		await _snap("pack")
		main.hud.panels.close()
	Net.leave()
	await get_tree().process_frame
	finish()


func _pose(at: Vector3, target: Vector3, wide: float) -> void:
	cam.position = at
	cam.look_at(target)
	cam.fov = wide
	cam.reset_physics_interpolation()


func _snap(name_: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var at := folder.path_join(name_ + ".webp")
	var err := image.save_webp(at, true, 0.91)
	if err == OK:
		print("PICTURE ", at, " ", image.get_size())
	else:
		check(false, "could not save %s (%s)" % [at, error_string(err)])
