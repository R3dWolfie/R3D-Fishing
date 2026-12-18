extends Bot
## tools/shots.sh /folder seasons[:name,name]: four spots in each season, the
## weather and the four festivals. `year_pier`, `year_isle`, `year_forest` and
## `year_sea` put one spot in all four seasons side by side.

const HOME_EYE := Vector3(9.5, 7.2, -47.0)
const HOME_LOOK := Vector3(-5.0, 2.6, -17.0)
## The four spots and the part of the day each is seen at.
const YEAR := ["pier", "isle", "forest", "sea"]
const YEAR_PART := [0.12, 0.2, 0.24, 0.34]

var _folder := ""
var _only := ""
var _cam := Camera3D.new()


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=")
	if _folder.is_empty():
		get_tree().quit(1)
		return
	seed(91)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 2
	Settings.now.wildlife = true
	get_window().content_scale_size = Vector2i(900, 600)
	Net.play_solo()
	await wait(0.2)
	world.lurker.set_physics_process(false)
	world.add_child(_cam)
	_cam.far = 1500.0
	_cam.make_current()
	me().set_physics_process(false)
	me().hands.set_physics_process(false)
	Controls.clean = true
	for spot: String in YEAR:
		if _wanted("year_" + spot):
			await _year(spot)
	if _wanted("fog"):
		await _time(_find(func(t: float) -> bool: return Seasons.fog_bank(t, 1.0) > 0.85 and Weather.intensity(t) < 0.01, 0.07))
		await _shot("fog", HOME_EYE, HOME_LOOK, 62)
	if _wanted("northern_lights"):
		await _time(_find(func(t: float) -> bool: return Seasons.aurora(t) > 0.95 and Seasons.of(int(t / Clock.DAY) + 1) == Seasons.WINTER, 0.84))
		await _shot("northern_lights", Vector3(0.5, 3.0, -58.0), Vector3(-10.0, 40.0, -160.0), 72)
	if _wanted("snow"):
		await _time(_find(func(t: float) -> bool: return Seasons.snowing(t) and Weather.intensity(t) > 0.7 and Clock.sun(t) > 0.5, -1.0))
		await wait(0.8)
		await _shot("snow", HOME_EYE + Vector3(-4, -3.5, 10), HOME_LOOK, 62)
	if _wanted("blossom_day"):
		await _time(_quiet_day(4, 0.32))
		await _shot("blossom_day", Vector3(3.2, 3.4, -44.0), Vector3(-1.0, 1.4, -27.0), 60)
	if _wanted("long_light"):
		await _time(_quiet_day(11, 0.6))
		Clock.now += Clock.DAY * 0.07
		await wait(1.0)
		for i in 3:
			world.festivals._ask.rpc_id(1, "lantern")
			world.festivals._clock += 1.0
		world.festivals._tick = 0.0
		await wait(0.4)
		await _shot("long_light", Vector3(1.6, 2.6, -58.5), Vector3(-1.5, 0.2, -72.0), 62)
	if _wanted("lantern_night"):
		await _time(_quiet_day(18, 0.7))
		await _shot("lantern_night", Vector3(9.0, 3.2, -31.5), Vector3(1.5, 1.6, -21.0), 66)
	if _wanted("star_fishing"):
		await _time(_quiet_day(25, 0.72))
		await _shot("star_fishing", Vector3(-9.0, 2.4, -29.0), Vector3(-3.6, 1.4, -24.0), 58)
	if _wanted("flower_crown"):
		await _time(_quiet_day(4, 0.3))
		var site: IsleSite = world.isles.sites.values()[0]
		var pose := site.actor.schedule(Clock.now)
		var head: Vector3 = pose.at + Vector3.UP * 1.1
		await _shot("flower_crown", head + Vector3(1.6, 0.7, 1.6), head, 40)
	Net.leave()
	await get_tree().process_frame
	finish()


func _wanted(label: String) -> bool:
	return _only.is_empty() or label in _only.split(",")


## A time on this day without rain, if there is one.
func _quiet_day(day: int, part: float) -> float:
	for shift in 20:
		var t := (day - 1 + part + shift * 0.002) * Clock.DAY
		if Weather.intensity(t) < 0.01 and Weather.intensity(t - 80.0) < 0.01:
			return t
	Net.set_rule("rain", 0)
	return (day - 1 + part) * Clock.DAY


## The first time from day 2 on that passes, at this part of the day (-1 for any time).
func _find(test: Callable, part: float) -> float:
	for day in range(2, 400):
		if part >= 0.0:
			var t := (day - 1 + part) * Clock.DAY
			if test.call(t):
				return t
		else:
			for step in 84:
				var t := (day - 1 + step / 84.0) * Clock.DAY
				if test.call(t):
					return t
	return Clock.DAY * 0.3


func _time(at: float) -> void:
	world.clock._set_now.rpc(at)
	world.festivals._tick = 0.0
	world.seasons._left = 0.0
	await wait(0.5)


func _shot(label: String, at: Vector3, target: Vector3, fov: float) -> Image:
	_cam.global_position = at
	_cam.look_at(target)
	_cam.fov = fov
	_cam.reset_physics_interpolation()
	me().teleport(Vector3(at.x, world.terrain.height(at.x, at.z) + 0.2, at.z) if world.terrain.height(at.x, at.z) > 0.0 else Vector3(0, Scenery.DECK + 0.1, -40))
	await wait(0.3)
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := _folder.path_join(label + ".webp")
	var result := image.save_webp(path, true, 0.9)
	check(result == OK and image.get_size() == Vector2i(900, 600), "picture %s %s, day %d %s" % [label, image.get_size(), Clock.day(), Seasons.corner_text(Clock.day())])
	return image


## One spot in all four seasons, each saved alone and the four in one picture:
## spring and summer above, autumn and winter below.
func _year(spot: String) -> void:
	var grid := Image.create_empty(900, 600, false, Image.FORMAT_RGB8)
	var part: float = YEAR_PART[YEAR.find(spot)]
	me().hide()
	for season in 4:
		await _time(_clear_time(season, part))
		var view := _year_view(spot)
		var label := "%s_%s" % [spot, Seasons.NAMES[season]]
		var image := await _shot(label, view[0], view[1], view[2])
		image.convert(Image.FORMAT_RGB8)
		image.resize(450, 300, Image.INTERPOLATE_LANCZOS)
		grid.blit_rect(image, Rect2i(0, 0, 450, 300), Vector2i((season % 2) * 450, (season / 2) * 300))
	me().show()
	var path := _folder.path_join("year_%s.webp" % spot)
	check(grid.save_webp(path, true, 0.9) == OK, "picture year_%s, the four seasons side by side" % spot)


## A morning in this season with no rain and no fog bank, so only the season shows.
func _clear_time(season: int, part: float) -> float:
	for year in 6:
		for day: int in [2, 3, 5, 6]:
			var t := (year * 28 + season * 7 + day - 1 + part) * Clock.DAY
			if Weather.intensity(t) < 0.01 and Weather.intensity(t - 80.0) < 0.01 and Seasons.fog_bank(t, 1.0) < 0.01:
				return t
	return _quiet_day(2 + season * 7, part)


## Eye, target and field of view for each spot.
func _year_view(spot: String) -> Array:
	match spot:
		"pier":
			return [Vector3(0.6, Scenery.DECK + 1.7, -47.0), Vector3(-3.0, 3.4, -8.0), 64.0]
		"isle":
			var site: IsleSite = world.isles.sites.values()[0]
			var c := Vector3(site.center.x, 0, site.center.y)
			var out := Vector3(0.25, 0, 1.0).normalized()
			return [c + out * 34.0 + Vector3.UP * 2.6, c + Vector3.UP * 3.0, 58.0]
		"forest":
			var eye := Vector3(-271.0, 0, 3.0)
			var at := Vector3(-286.0, 0, -14.0)
			eye.y = world.terrain.height(eye.x, eye.z) + 1.7
			at.y = world.terrain.height(at.x, at.z) + 3.0
			return [eye, at, 64.0]
	return [Vector3(34.0, 2.4, -46.0), Vector3(22.0, -1.0, -22.0), 64.0]
