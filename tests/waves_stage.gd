extends Node3D
## Pictures and films of the sea alone: ground, pier, sky and water, nobody else. Much quicker to
## start than the whole game: tools/shots.sh /folder waves:NAME@SECOND,...
## --film=NAME --from= --to= --fps= writes one picture after the other.

const PIER := Vector3(0.0, Scenery.DECK, Scenery.PIER_END + 1.2)
const EYE := PIER + Vector3(0.0, 1.5, 7.6)
const Night := preload("res://tests/great_stage.gd")

var terrain := Terrain.new()
var scenery := Scenery.new()
var ocean := Ocean.new()
var mood := Mood.new()
var wind := Wind.new()
var cam := Camera3D.new()
var view := SubViewport.new()
var weather := Weather.new()
var splash: GreatSplash
var body: GreatBody
var glow := GreatGlow.new()
var motion: GreatMotion
var folder := ""
var opts := {}
var low := false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			opts[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1) if arg.contains("=") else "1"
	folder = opts.get("out", "")
	low = opts.has("low")
	Settings.now.shadows = 0
	Settings.now.glow = true
	var size := get_window().size
	get_window().content_scale_size = size
	view.size = Vector2i(roundi(size.x * 300.0 / size.y), 300) if not opts.has("sharp") else size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.own_world_3d = false
	add_child(view)
	terrain.name = "Terrain"
	mood.name = "Mood"
	scenery.terrain = terrain
	scenery.wind = wind
	for n: Node in [terrain, ocean, scenery, mood, wind]:
		view.add_child(n)
	ocean.set_process(false)
	ocean.mat.set_shader_parameter("dry", ImageTexture.create_from_image(Image.create_empty(336, 336, false, Image.FORMAT_R8)))
	SeaBed.settle(null, 0.0, true)
	view.add_child(cam)
	_make_rain()
	cam.far = 1900.0
	cam.fov = 75.0
	cam.make_current()
	var show := TextureRect.new()
	show.texture = view.get_texture()
	show.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	show.set_anchors_preset(Control.PRESET_FULL_RECT)
	show.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(show)
	print("READY ", Time.get_ticks_msec())
	if opts.has("film"):
		await _film()
	else:
		for one: String in String(opts.get("only", "night@10")).split(",", false):
			await _picture(one)
	print("RESULT ok")
	get_tree().quit()


## Rain without a world: only the ground and the pier stop it.
func _make_rain() -> void:
	weather.set_script(load("res://tests/waves_rain.gd"))
	weather.terrain = terrain
	view.add_child(weather)


func _night() -> void:
	if motion != null:
		return
	Clock.now = Clock.DAY * 3.72
	motion = GreatMotion.made(GreatTimes.Act.LEAP)
	splash = GreatSplash.new()
	splash.coarse = low
	view.add_child(splash)
	glow.coarse = low
	view.add_child(glow)
	body = GreatBody.new(GreatBody.BIG)
	body.coarse = low
	view.add_child(body)
	while not body.ready_to_show():
		await get_tree().process_frame
	ocean.widen(true, 14 if low else 30)
	var since := Time.get_ticks_msec()
	GreatSea.step(motion.begin, motion, true)
	GreatShores.at_once(motion)
	print("SHORES ", Time.get_ticks_msec() - since, " ms, at the pier ", GreatSea.shores.washes)
	# The lamps are out on that night.
	RenderingServer.global_shader_parameter_set("lamp_hush", Vector4(0, -60, 190, 0))
	scenery._pier_light.hide()
	for cloud: GeometryInstance3D in get_tree().get_nodes_in_group("clouds"):
		cloud.hide()
	print("NIGHT ", Time.get_ticks_msec())


## Everything as it is at that second of the leap.
func _at(t: float) -> void:
	Clock.now = Clock.DAY * 3.70 + t
	Great.calm = 1.0
	ocean.stir(Clock.now)
	ocean.tell()
	ocean.position = Vector3(snappedf(cam.position.x, 8.0), 0, snappedf(cam.position.z, 8.0))
	ocean.light()
	var rough := lerpf(1.0 - 0.82 * smoothstep(1.0, 4.0, t), 1.5, smoothstep(13.0, 16.0, t))
	Ocean.level = Vector4(-0.32 * GreatTimes.between(t, 11.2, 12.9, 13.6, 16.0), 0, 0, lerpf(rough, 0.75, smoothstep(30.0, 38.0, t)))
	RenderingServer.global_shader_parameter_set("sea_level", Ocean.level)
	var on := t > motion.begin and t < motion.finish
	body.visible = on
	if t > motion.begin:
		GreatSea.step(t, motion, true)
		var at := PackedVector4Array()
		var up := PackedVector4Array()
		at.resize(GreatBody.BONES)
		up.resize(GreatBody.BONES)
		motion.lay(t, at, up)
		motion.fold(t, body.rays)
		motion.whiskers(t, body.hair)
		var lit := smoothstep(4.0, 4.35, t) * (1.0 - 0.9 * GreatTimes.between(t, 12.2, 12.5, 12.85, 13.3)) * (1.0 - smoothstep(26.5, 28.5, t))
		body.lit = lit
		body.pose(motion.head_at(t), at, up)
		body.tell("travel", motion.come(t))
		body.tell("haze", 0.00075)
		body.tell("fan", 1.0)
		var top := (mood.env.sky.sky_material as ProceduralSkyMaterial).sky_top_color.srgb_to_linear()
		var lower := mood.env.fog_light_color.srgb_to_linear()
		body.tell("haze_low", Vector3(lower.r, lower.g, lower.b))
		body.tell("haze_high", Vector3(top.r, top.g, top.b))
		body.show_state(t)
		splash.show_state(t, motion, body, lit)
		glow.show_state(t, GreatTimes.Act.LEAP, body, lit, fposmod(t - 4.0, 2.6) / 2.6 * 1900.0 - 150.0, 0.0, 0.0)
	weather.amount = GreatSea.rain_at(cam.global_position)
	weather.draw(0.05, cam.global_position, true, Clock.now, weather.amount)
	ocean.mat.set_shader_parameter("rain_amount", weather.amount)
	mood.apply(cam.global_position, true, 0.0, false, 0.0)
	mood.night_held = 1.0


func _look(name_: String, t: float) -> void:
	match name_:
		"night", "pier":
			var look: Vector2 = Night._turn(Night.LOOKS, t)
			cam.position = EYE
			cam.basis = Basis(Vector3.UP, look.x) * Basis(Vector3.RIGHT, look.y)
		"wide":                            # the same place, the whole bay
			cam.position = EYE
			cam.basis = Basis(Vector3.UP, 0.15) * Basis(Vector3.RIGHT, 0.10)
		"boat":
			var look: Vector2 = Night._turn(Night.BOAT_LOOKS, t)
			cam.position = Vector3(-66, 2.0 + Ocean.height(-66, -44), -44)
			cam.basis = Basis(Vector3.UP, look.x) * Basis(Vector3.RIGHT, look.y)
		"side":
			cam.look_at_from_position(Vector3(26, 9, -34), Vector3(-8, 1, -66))
		"high":
			cam.look_at_from_position(Vector3(60, 75, 60), Vector3(-10, 0, -120))
		"top":
			cam.look_at_from_position(Vector3(0, 620, -60), Vector3(0, 0, -200))


## The sea of an ordinary day: `part` of the day (0 is morning, 0.75 night begins about there), in fair weather or a storm.
func _day(part: float, storm: bool) -> void:
	if motion != null:
		push_error("days first, then the night")
	var now := 0.0
	for day in range(3, 400):
		now = Clock.DAY * (day + part)
		var wet := Weather.intensity(now)
		if wet > 0.9 if storm else wet <= 0.0 and Seasons.blend(now).y > 0.9:
			break
	Clock.now = now
	mood.season_arc = Seasons.sun_arc(Seasons.blend(now))
	RenderingServer.global_shader_parameter_set("season", Seasons.blend(now))
	ocean.stir(now)
	ocean.tell()


func _day_look(name_: String) -> void:
	match name_:
		"pier":
			cam.position = EYE
			cam.basis = Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, -0.08)
		"beach":
			cam.look_at_from_position(Vector3(21, 2.6, -21), Vector3(33, 0.0, -6))
		"beachlow":
			cam.look_at_from_position(Vector3(-17, 1.9, -25), Vector3(-30, 0.4, -34))
		"open":
			cam.position = Vector3(-120, Ocean.height(-120, -330) + 1.75, -330)
			cam.basis = Basis(Vector3.UP, -0.9) * Basis(Vector3.RIGHT, -0.03)
		"sun":
			var to := mood.sun.global_basis.z
			cam.position = Vector3(-120, Ocean.height(-120, -330) + 2.3, -330)
			cam.basis = Basis.looking_at(Vector3(to.x, -0.12, to.z))
		"isle":
			cam.look_at_from_position(Vector3(-215, Ocean.height(-215, -85) + 2.2, -85), Vector3(-262, 1.0, -48))
		"high":
			cam.look_at_from_position(Vector3(70, 70, -60), Vector3(-60, 0, -260))
		"below":
			cam.look_at_from_position(Vector3(-70, -4.0, -150), Vector3(-90, 1.5, -170))


func _day_picture(what: String) -> void:
	var name_ := what.get_slice("@", 0)
	var part := what.get_slice("@", 1)
	_day(part.trim_suffix("s").to_float(), part.ends_with("s"))
	for i in 3:
		ocean.position = Vector3(snappedf(cam.position.x, 8.0), 0, snappedf(cam.position.z, 8.0))
		mood.apply(cam.global_position, true, 0.0, false, 0.0)
		_day_look(name_.trim_prefix("d."))
		mood.apply(cam.global_position, cam.global_position.y > Ocean.height(cam.global_position.x, cam.global_position.z), 0.0, false, Weather.intensity(Clock.now))
		weather.amount = Weather.intensity(Clock.now)
		weather.draw(0.05, cam.global_position, name_ != "d.below", Clock.now)
		RenderingServer.global_shader_parameter_set("sea_rain", Vector4(0, 0, 9000, weather.amount * 0.55))
		ocean.mat.set_shader_parameter("rain_amount", weather.amount)
		wind.advance(0.05, cam.global_position, {})
		var air := Wind.weather(Clock.now, Clock.DAY)
		RenderingServer.global_shader_parameter_set("wind", air)
		ocean.tell()
		ocean.light()
		await RenderingServer.frame_post_draw
	_save(what.replace("@", "_"))
	print("PICTURE  ", what, " lively ", snappedf(Ocean.lively, 0.01), " ", Time.get_ticks_msec())


## What touches the water: a boat that goes round a bend past the pier's posts, somebody who swims, stones, and drops.
func _wake_picture(what: String, film := false) -> void:
	_day(0.42, false)
	var from := Vector3(10.0, 4.2, -50.0)
	var hull := MeshInstance3D.new()
	var kit := MeshKit.new()
	Scenery.boat(kit, Color("438a87"), Color("f6e0bc"), 0.75)
	hull.mesh = kit.commit()
	hull.material_override = Scenery.material()
	view.add_child(hull)
	var night := what.contains("night")
	mood.night_held = float(night)
	cam.look_at_from_position(from, Vector3(3.0, 0, -58.0))
	var seconds := what.get_slice("@", 1).to_float()
	var frames := roundi(seconds * 30.0)
	var begin := Clock.now
	var at := Vector2.ZERO
	for i in frames:
		var t := i / 30.0
		Clock.now = begin + t
		ocean.stir(Clock.now)
		ocean.position = Vector3(snappedf(cam.position.x, 8.0), 0, snappedf(cam.position.z, 8.0))
		mood.apply(cam.global_position)
		ocean.tell()
		ocean.light()
		weather.draw(0.03, cam.global_position, true, Clock.now)
		RenderingServer.global_shader_parameter_set("wind", Wind.weather(Clock.now, Clock.DAY))
		var a := 1.9 - t * 0.42
		var spot := Vector2(1.0, -67.5) + Vector2(cos(a), sin(a) * 0.62) * 10.5
		if i > 0 and SeaRipples.now != null:
			var way := (spot - at) * 30.0
			SeaRipples.now._add(spot, 0.80, (0.22 + 0.16 * way.length()) * 0.8, clampf((way.length() - 1.6) * 0.55, 0.0, 3.0), way, 0.85)
			var swims := Vector2(6.5 - t * 0.9, -52.0)
			SeaRipples.now._add(swims, 0.36, 14.4, 0.0, Vector2(-0.9, 0), 0.25)
			if i % 40 == 5:
				SeaRipples.now._add(Vector2(4.6 + 1.7 * sin(i), -57.0 + 1.5 * cos(i * 2.0)), 0.45, -30.0, 14.0)
			hull.look_at_from_position(Vector3(spot.x, Ocean.height(spot.x, spot.y) - 0.35, spot.y), Vector3(spot.x + way.x, Ocean.height(spot.x, spot.y) - 0.35, spot.y + way.y))
		at = spot
		await RenderingServer.frame_post_draw
		if film:
			_save("f%05d" % i)
	if film:
		return
	_save(what.replace("@", "_"))
	var it := SeaRipples.now
	if it != null and it.on:
		var img := it._views[it._which].get_texture().get_image()
		var most := 0.0
		var foam := 0.0
		for y in range(0, 256, 2):
			for x in range(0, 256, 2):
				var c := img.get_pixel(x, y)
				most = maxf(most, absf(c.r))
				foam = maxf(foam, c.b)
		print("RINGS  high %.3f  foam %.2f  format %d  box %s" % [most, foam, img.get_format(), ocean.mat.get_shader_parameter("ripple_box")])
	else:
		print("RINGS  off")
	print("PICTURE  ", what, " ", Time.get_ticks_msec())
	hull.queue_free()


## Does the graphics card draw the heights Ocean says? A look straight down on a sheet painted by height.
func _same_heights(storm: bool) -> void:
	_day(0.42, storm)
	ocean.tell()
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
render_mode unshaded, blend_disabled;
global uniform float wave_time;
#include "res://shaders/sea_level.gdshaderinc"
uniform vec2 squares;
uniform vec4 box;
void fragment() {
	vec2 p = box.xy + UV * box.zw;
	float fold;
	float wide = 2.0 * squares.x * max(0.5, max(abs(p.x - box.x), abs(p.y - box.y)) / squares.y);
	COLOR = vec4(sea_high(p), sea_small(p) + sea_roll(p, wide, fold), 0.0, 1.0);
}"""
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.set_shader_parameter("squares", ocean.mat.get_shader_parameter("squares"))
	var place := Vector4(-230, -360, 24, 24)
	paint.set_shader_parameter("box", place)
	var small := SubViewport.new()
	small.size = Vector2i(24, 24)
	small.disable_3d = true
	small.use_hdr_2d = true
	small.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var sheet := ColorRect.new()
	sheet.size = Vector2(24, 24)
	sheet.material = paint
	small.add_child(sheet)
	add_child(small)
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := small.get_texture().get_image()
	var worst := [0.0, 0.0]
	var most := 0.0
	for y in 24:
		for x in 24:
			var high := Ocean.height(place.x + x + 0.5, place.y + y + 0.5)
			most = maxf(most, absf(high))
			worst[0] = maxf(worst[0], absf(img.get_pixel(x, y).r - high))
			worst[1] = maxf(worst[1], absf(img.get_pixel(x, y).g - high))
	var ok: bool = worst[0] < 0.02 and worst[1] < 0.06 and most > 0.3
	print("%s  the card draws the heights Ocean says, %s: off by %.3f, on the mesh by %.3f, as high as %.2f" % ["PASS" if ok else "FAIL", "storm" if storm else "fair", worst[0], worst[1], most])
	small.queue_free()


func _shares(text: String) -> bool:
	return ["sea_level", "sea_light", "sea_rain", "great_water"].any(func(file: String) -> bool: return text.contains(file + ".gdshaderinc"))


## Every shader that uses the shared code, on something in view: what doesn't compile says so.
func _all_shaders() -> void:
	var many := 0
	for dir: String in ["res://shaders", "res://src/races"]:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gdshader") or not _shares(FileAccess.get_file_as_string(dir.path_join(f))):
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = QuadMesh.new()
			var m := ShaderMaterial.new()
			m.shader = load(dir.path_join(f))
			mi.material_override = m
			mi.custom_aabb = AABB(-Vector3.ONE * 900.0, Vector3.ONE * 1800.0)
			view.add_child(mi)
			for i in 2:
				await RenderingServer.frame_post_draw
			print("SHADER  ", f)
			mi.queue_free()
			many += 1
	print("SHADERS  ", many, " drawn")


func _picture(what: String) -> void:
	if what == "shaders":
		await _all_shaders()
		return
	if what == "heights":
		await _same_heights(false)
		await _same_heights(true)
		return
	if what.begins_with("w."):
		await _wake_picture(what)
		return
	if what.begins_with("d."):
		await _day_picture(what)
		return
	var t := what.get_slice("@", 1).to_float()
	await _night()
	for i in 2:
		_at(t - 0.05 * (1 - i))
		_look(what.get_slice("@", 0), t)
		await RenderingServer.frame_post_draw
	_save(what.replace("@", "_"))
	print("PICTURE  ", what, " ", Time.get_ticks_msec())


func _save(name_: String) -> void:
	var img := view.get_texture().get_image()
	var size := get_window().size
	img.resize(size.x, size.y, Image.INTERPOLATE_NEAREST)
	img.save_png(folder.path_join(name_ + ".png"))


## One view of a day for some seconds.
func _day_film(what: String) -> void:
	var fps := String(opts.get("fps", "10")).to_float()
	var part := what.get_slice("@", 1)
	_day(part.trim_suffix("s").to_float(), part.ends_with("s"))
	var begin := Clock.now
	for i in range(-2, roundi(String(opts.get("to", "4")).to_float() * fps)):
		Clock.now = begin + i / fps
		ocean.stir(Clock.now)
		_day_look(what.get_slice("@", 0).trim_prefix("d."))
		ocean.position = Vector3(snappedf(cam.position.x, 8.0), 0, snappedf(cam.position.z, 8.0))
		mood.apply(cam.global_position, true, 0.0, false, Weather.intensity(Clock.now))
		weather.amount = Weather.intensity(Clock.now)
		weather.draw(1.0 / fps, cam.global_position, true, Clock.now)
		RenderingServer.global_shader_parameter_set("sea_rain", Vector4(0, 0, 9000, weather.amount * 0.55))
		ocean.mat.set_shader_parameter("rain_amount", weather.amount)
		RenderingServer.global_shader_parameter_set("wind", Wind.weather(Clock.now, Clock.DAY))
		ocean.tell()
		ocean.light()
		await RenderingServer.frame_post_draw
		if i >= 0:
			_save("f%05d" % i)
	print("FILMED ", Time.get_ticks_msec())


func _film() -> void:
	if String(opts.film).begins_with("w."):
		await _wake_picture("%s@%s" % [opts.film, opts.get("to", "6")], true)
		return
	if String(opts.film).begins_with("d."):
		await _day_film(opts.film)
		return
	await _night()
	var fps := String(opts.get("fps", "10")).to_float()
	var from := String(opts.get("from", "0")).to_float()
	var to := String(opts.get("to", "1")).to_float()
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for i in range(-90, roundi((to - from) * fps)):
		if i == -4:
			view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var t := maxf(from + i / fps, 0.0)
		_at(t)
		_look(opts.film, t)
		await RenderingServer.frame_post_draw
		if i >= 0:
			_save("f%05d" % i)
	print("FILMED ", Time.get_ticks_msec())
