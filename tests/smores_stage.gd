extends Bot
## tools/shots.sh docs/cooking smores: cocoa, the sweets, toasting and an islander at dusk.

const BED := Vector3(0.0, Scenery.DECK, -51.0)
const SITE := 1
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
	seed(31)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 1
	Net.play_solo()
	await get_tree().process_frame
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	world.add_child(cam)
	cam.far = 900.0
	for scene: String in ["cocoa-plant", "sweets", "toast-golden", "toast-burnt", "islander-toasting"]:
		if only.is_empty() or only == scene:
			await call("_" + scene.replace("-", "_"))
	Net.leave()
	await get_tree().process_frame
	finish()


func _cocoa_plant() -> void:
	Clock.now = Clock.DAY * 0.2
	var plots: Array = []
	for grown: float in [0.05, 0.3, 0.55, 0.8, 1.0, 1.0]:
		plots.append(Garden.plant(Smores.CROP, 0, grown, grown * 0.9))
	world.base.load_state([[1, "planter", Vector3i.ZERO, 0, BED, 0.0, {"plots": plots, "moisture": 0.7, "rich": 0}]])
	me().teleport(BED + Vector3(0, 0, 8))
	Controls.clean = true
	cam.make_current()
	_pose(BED + Vector3(0.2, 1.75, 1.75), BED + Vector3(0, 0.45, -0.05), 44.0)
	await wait(0.4)
	await _snap("cocoa-plant")


func _sweets() -> void:
	Clock.now = Clock.DAY * 0.22
	world.base.load_state([])
	var row := Node3D.new()
	world.add_child(row)
	var names := Smores.ITEMS.keys()
	for i in names.size():
		var mesh := Items.mesh_of(names[i])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = Scenery.material()
		var box := mesh.get_aabb()
		var fit := 0.34 / maxf(box.get_longest_axis_size(), 0.01)
		mi.scale = Vector3.ONE * fit
		mi.rotation.y = -0.25
		mi.position = BED + Vector3(-1.02 + i * 0.34, 0.02 - box.position.y * fit, 0) - Basis(Vector3.UP, -0.25) * Vector3(box.get_center().x, 0, box.get_center().z) * fit
		row.add_child(mi)
	me().teleport(BED + Vector3(0, 0, 8))
	Controls.clean = true
	cam.make_current()
	_pose(BED + Vector3(0, 0.8, 1.6), BED + Vector3(0, 0.1, 0), 52.0)
	await wait(0.3)
	await _snap("sweets")
	row.queue_free()


func _toast_at(seconds: float, name_: String) -> void:
	var site: IsleSite = world.isles.sites[SITE]
	Clock.now = Clock.DAY * 0.47
	Save.give({Smores.RAW: 3})
	me().hold_item(Smores.RAW)
	me().sit_at(site.seat, atan2(-site.seat_face.x, -site.seat_face.z), site.seat - site.seat_face * 0.7 + Vector3.UP * 0.2)
	me().pitch = -0.42
	me().camera.make_current()
	Controls.clean = false
	await wait(0.8)
	press("reel")
	await until(func() -> bool: return world.toasting.seconds >= seconds, seconds + 3.0)
	await _snap(name_)
	press("reel", false)
	await wait(0.5)
	me().stand_up()
	await wait(0.4)


func _toast_golden() -> void:
	await _toast_at(3.6, "toast-golden")


func _toast_burnt() -> void:
	await _toast_at(9.5, "toast-burnt")


func _islander_toasting() -> void:
	var site: IsleSite = world.isles.sites[SITE]
	# Dusk, and the moment their marshmallow is golden.
	var day := floorf(Clock.now / Clock.DAY) + 1.0
	var start := (day + 0.665) * Clock.DAY
	var t := fposmod(start + site.index * 7.3, Toasting.FIRESIDE_EVERY)
	Clock.now = start + (9.0 - t)
	me().sit_at(site.seat, atan2(-site.seat_face.x, -site.seat_face.z), site.seat - site.seat_face * 0.7 + Vector3.UP * 0.2)
	Controls.clean = true
	cam.make_current()
	var fire := Toasting.isle_spot(site)
	var eye := site.fire + Vector3(0.55, 0, 2.3)
	eye.y = world.terrain.height(eye.x, eye.z) + 1.1
	_pose(eye, site.fire.lerp(fire, 0.5) + Vector3.UP * 0.5, 50.0)
	await wait(0.5)
	Clock.now = start + (9.0 - t)
	await _snap("islander-toasting")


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
	var err := image.save_webp(at, true, 0.91)
	if err == OK:
		print("PICTURE ", at, " ", image.get_size())
	else:
		check(false, "could not save %s (%s)" % [at, error_string(err)])
