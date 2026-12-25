extends Bot
## The first two minutes of a new world as somebody plays them, with everything real: for pictures
## (--out=/folder --every=SECONDS) or for a film with Godot's --write-movie.
## --way=play|idle|skip|beach   --look=Light   --as=fox   --hat=beanie   --until=SECONDS

var opts := {}
var folder := ""
var _taken := 0
var _t := 0.0
var _next := 0.0
var _aim := Vector2.ZERO                 # where the mouse is taking us
var _aiming := false
var _shot := []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			opts[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	folder = opts.get("out", "")
	seed(7)
	await start()
	get_window().content_scale_size = Vector2i(1280, 720)
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.volume = 0.8
	for key: String in Settings.LOOKS.get(opts.get("look", ""), {}):
		Settings.now[key] = Settings.LOOKS[opts.look][key]
	main._fit_pixels()
	Save.player_name = "Hazel"
	Save.look_of_me = Wardrobe.of_animal(opts.get("as", "fox"))
	Save.look_of_me.wear = {"neck": ["scarf", 10]}
	if opts.has("hat"):
		Save.look_of_me.wear["hat"] = [opts.hat, 3]
	Dawn.asked = 1
	Net.play_solo()
	await call("_" + String(opts.get("way", "play")))
	print("THE END ", snappedf(_t, 0.1), " s, day ", Clock.day(), " ", snappedf(Clock.part(), 0.001), " step ", world.dawn.step)
	Net.leave()
	await get_tree().process_frame
	finish()


func _process(delta: float) -> void:
	if world == null or not Net.active or me() == null:
		return
	_t += delta
	if _aiming:
		me().yaw = lerp_angle(me().yaw, _aim.x, 1.0 - exp(-2.2 * delta))
		me().pitch = lerpf(me().pitch, _aim.y, 1.0 - exp(-2.2 * delta))
	if folder and opts.has("at") and world.dawn.running():
		# --at=HUSH:4.6,STILL:9.2 for a moment one wants to see
		var here := "%s:%.1f" % [Dawn.Step.keys()[world.dawn.step], world.dawn.at()]
		if here in String(opts.at).split(",") and not here in _shot:
			_shot.append(here)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(folder.path_join(here.replace(":", "_") + ".png"))
			print("PICTURE  ", here)
	if folder and opts.has("every") and _t >= _next:
		_next += String(opts.every).to_float()
		_taken += 1
		var n := _taken
		var name_ := "%03d_%s_%05.1f" % [n, Dawn.Step.keys()[world.dawn.step] if world.dawn.running() else ("WAKE" if world.dawn.beach.waking else "HOME"), world.dawn.at() if world.dawn.running() else 0.0]
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join(name_ + ".png"))
		print("PICTURE  ", name_)
	if opts.has("until") and _t > String(opts.until).to_float():
		print("RESULT ok")
		get_tree().quit()


## Turns there in a moment, like a hand on a mouse does.
func look(yaw: float, pitch: float) -> void:
	_aim = Vector2(yaw, pitch)
	_aiming = true


func toward(to: Vector3, pitch := -0.03) -> void:
	var d := to - me().eye()
	look(atan2(-d.x, -d.z), pitch)


func ahead() -> float:
	return world.dawn.boat.rotation.y


func in_step(step: Dawn.Step, t := 0.0) -> bool:
	return await until(func() -> bool: return world.dawn.step > step or world.dawn.step == step and world.dawn.at() >= t or not world.dawn.running(), 200.0)


func _play() -> void:
	await wait(3.0)
	look(ahead() - 0.75, 0.02)                     # to the right, where the sun goes down
	await wait(2.6)
	look(ahead() + 0.5, -0.10)
	await wait(2.0)
	look(ahead(), -0.08)
	await wait(0.8)
	press("forward")
	await wait(1.5)
	press("left", world.dawn.boat.rotation.y < 0.0)
	var home := Dawn.HOME - world.dawn.boat.global_position
	var want := atan2(-home.x, -home.z)
	press("left", angle_difference(ahead(), want) > 0.0)
	press("right", angle_difference(ahead(), want) < 0.0)
	await until(func() -> bool: return absf(angle_difference(ahead(), want)) < 0.12, 6.0)
	press("left", false)
	press("right", false)
	_aiming = false
	await in_step(Dawn.Step.FISH, 2.0)
	press("forward", false)
	await wait(0.4)
	look(ahead() - 0.7, -0.06)
	await wait(1.6)
	_aiming = false
	await cast_to(0.55, 3.0)
	var got := await fish_once(25.0)
	print("CAUGHT  ", got, " at ", snappedf(_t, 0.1))
	look(ahead() - 0.2, -0.05)
	await in_step(Dawn.Step.AFTER, 1.0)
	look(ahead() - 0.9, 0.18)
	await wait(4.5)
	look(ahead() + 0.1, 0.25)
	await in_step(Dawn.Step.HUSH, 0.6)
	look(ahead(), 0.10)
	await wait(2.6)
	look(ahead() - 0.35, -0.42)
	await wait(3.6)
	look(ahead() - 0.8, -0.10)
	await in_step(Dawn.Step.HUSH, 12.4)
	look(ahead() - 0.25, -0.10)
	await in_step(Dawn.Step.HUSH, Dawn.STARS + 0.6)
	look(ahead() - 0.95, 0.10)
	await in_step(Dawn.Step.STILL, 3.4)
	look(ahead() - 1.0, -0.12)
	await in_step(Dawn.Step.STILL, Dawn.HUM + 1.6)
	look(ahead() - 0.05, -0.30)
	await until(func() -> bool: return world.dawn.beach.waking, 40.0)
	_aiming = false
	await wait(7.4)
	press("forward")
	await wait(0.3)
	press("forward", false)
	await until(func() -> bool: return not world.dawn.beach.waking, 6.0)
	await wait(1.6)
	var sack: Node3D = world.dawn.beach._props.get(1, {}).get("sack")
	if sack != null:
		toward(sack.global_position, -0.55)
		await wait(1.2)
		press("forward")
		await wait(0.35)
		press("forward", false)
		await wait(0.5)
		await tap("interact")
	await wait(0.6)
	toward(world.dawn.beach.bow.global_position + Vector3.UP * 0.6, -0.08)
	await wait(2.5)
	toward(world.dawn.beach._home_of(1), -0.25)
	await wait(2.5)
	toward(Vector3(-2, 1, -34), 0.02)
	await wait(3.0)
	toward(Vector3(-9.5, 0, -19), 0.0)
	await wait(3.0)


func _idle() -> void:
	await until(func() -> bool: return world.dawn.over and not world.dawn.running() and not world.dawn.beach.waking, 260.0)
	await wait(2.0)


func _skip() -> void:
	await wait(6.0)
	press("up")
	await until(func() -> bool: return world.dawn.beach.waking, 8.0)
	press("up", false)
	await _wake()


func _beach() -> void:
	await wait(0.3)
	world.dawn._go(Dawn.Step.DARK, {"skipped": true})
	await until(func() -> bool: return world.dawn.beach.waking, 8.0)
	await _wake()


func _wake() -> void:
	await until(func() -> bool: return not world.dawn.beach.waking, 20.0)
	await wait(4.0)


## The home beach from above, to see what lies where. One picture, 1 m is 20 dots.
func _map() -> void:
	await _beach()
	Controls.clean = true
	main.hud._root.hide()
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 36.0
	cam.far = 200.0
	cam.make_current()
	cam.look_at_from_position(Vector3(4, 60, -28), Vector3(4, 0, -28), Vector3.FORWARD)
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join("map.png"))
	print("WASHED at ", me().global_position, " spots ", range(8).map(func(i: int) -> Vector3: return world.dawn.beach.place(i).snappedf(0.1)))


const LOOKS := ["", "", "rabbit", "otter", "cat", "fox", "sheep", "dog", "lion"]
const NAMES := ["", "", "Moss", "Clover", "Moss", "Clover", "Moss", "Clover", "Moss"]

func _friend(id: int, spot := false) -> Player:
	var look := Wardrobe.of_animal(LOOKS[id])
	look.wear = {"neck": ["scarf", id * 2]} if id % 2 else {"hat": ["beanie", id]}
	Net.roster[id] = {"name": NAMES[id], "color": id, "look": {"character": look}}
	Net.roster_changed.emit()
	var p: Player = world.players[id]
	p.held = "rod"
	p.yaw = world.dawn.boat.rotation.y + [0.0, 0.0, 0.9, -0.4, 2.7, 0.2, -0.8, 1.0, 3.0][id] if world.dawn.boat != null else 0.0
	if not spot:
		world.dawn.boat.take_on(id)
	return p


func _snap(cam: Camera3D, from: Vector3, to: Vector3, name_: String, wait_ := 20) -> void:
	cam.make_current()
	cam.look_at_from_position(from, to)
	for i in wait_:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(name_ + ".png"))
	print("PICTURE  ", name_)


## Four and eight aboard, seen from outside and from a seat; then all of them on the beach.
func _crew() -> void:
	await wait(3.0)
	for id in [2, 3, 4]:
		_friend(id)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.fov = 55.0
	var boat := world.dawn.boat
	await wait(0.6)
	var at := func(p: Vector3) -> Vector3: return boat.global_transform * p
	Controls.clean = true
	me()._critter.seen = Critter.Seen.WHOLE
	await _snap(cam, at.call(Vector3(4.2, 1.9, -2.6)), at.call(Vector3(0, 0.8, 0)), "four_side")
	await _snap(cam, at.call(Vector3(-2.6, 2.5, 3.6)), at.call(Vector3(0, 0.6, 0)), "four_back")
	await _snap(cam, at.call(Vector3(0.4, 4.6, 1.5)), at.call(Vector3(0, 0.4, 0)), "four_above")
	Controls.clean = false
	me().camera.make_current()
	me().pitch = -0.12
	for i in 10:
		await get_tree().process_frame
	await _snap(me().camera, me().camera.global_position, me().camera.global_position - me().camera.global_basis.z, "four_eyes", 4)
	for id in [5, 6, 7, 8]:
		_friend(id)
	await wait(0.4)
	press("forward")
	await wait(4.0)
	press("forward", false)
	Controls.clean = true
	await _snap(cam, at.call(Vector3(5.2, 2.6, 0.5)), at.call(Vector3(0, 0.6, 2.2)), "eight_side", 8)
	await _snap(cam, at.call(Vector3(-1.5, 3.0, 9.0)), at.call(Vector3(0, 0.6, 2.2)), "eight_back", 8)
	var tow := boat.second.global_position
	await _snap(cam, tow + boat.second.global_basis * Vector3(1.6, 1.5, 3.4), tow + Vector3.UP * 0.6, "tow_back", 4)
	await _snap(cam, tow + boat.second.global_basis * Vector3(-3.0, 1.4, 1.4), tow + Vector3.UP * 0.6, "tow_side", 4)
	world.dawn.finish()
	for id in range(2, 9):
		var p: Player = world.players[id]
		p.net_position = world.dawn.beach.place(world.dawn.beach.lying[id].spot)
		p.global_position = p.net_position
		p.asleep = true
		p.yaw = 1.5
	await wait(6.0)
	await _snap(cam, Vector3(7.5, 3.4, -22.0), Vector3(12.0, 0.6, -25.4), "beach_all", 30)
	await _snap(cam, Vector3(6.4, 2.4, -25.0), Vector3(8.9, 0.9, -27.4), "bow_front", 8)
	await _snap(cam, Vector3(11.6, 1.6, -30.5), Vector3(8.9, 0.8, -27.2), "bow_sea", 8)
	var moss: Player = world.players[2]
	moss.asleep = false
	moss.sitting = true
	var seat := world.dawn.beach.bow_seat()
	moss.net_position = seat.origin
	moss.global_position = seat.origin
	moss.yaw = seat.basis.get_euler().y
	await wait(0.6)
	await _snap(cam, Vector3(5.6, 1.9, -28.6), Vector3(8.9, 1.0, -27.4), "bow_sits", 8)
	await _snap(cam, Vector3(10.0, 1.3, -26.2), world.dawn.beach._home_of(1) + Vector3.UP * 0.1, "hats", 8)


## Every direction, at dusk, by night and when it lies still.
func _round() -> void:
	await wait(3.0)
	for moment: Array in [["dusk", Dawn.Step.ROW], ["night", Dawn.Step.AFTER], ["still", Dawn.Step.STILL]]:
		if moment[0] == "night":
			world.dawn._go(Dawn.Step.AFTER)
			await wait(8.0)
		elif moment[0] == "still":
			world.dawn._go(Dawn.Step.HUSH, {"way": 1.0})
			await in_step(Dawn.Step.STILL, 6.0)
		for i in 5:
			me().yaw = world.dawn.boat.rotation.y - 0.75 - i * TAU / 6.0
			me().pitch = -0.04 if i < 4 else -0.75
			await get_tree().process_frame
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var name_ := "%s_%d%s" % [moment[0], i, "_light" if opts.has("look") else ""]
			get_viewport().get_texture().get_image().save_png(folder.path_join(name_ + ".png"))
			print("PICTURE  ", name_, "  %d fps" % Engine.get_frames_per_second())
