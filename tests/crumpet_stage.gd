extends Bot
## Pictures of Crumpet: tools/shots.sh /folder crumpet[:name,name]

var out := "/tmp"
var only := PackedStringArray()
var c: Crumpet
var cam: Camera3D
var crew: Array[Critter] = []

const SEAT := CrumpetHull.SEAT
const DAY := 2.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",", false)
	seed(11)
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	Net.play_solo()
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("free_ideas", true)
	world.lurker.set_physics_process(false)
	world.weather.set_process(false)
	Controls.clean = true
	Settings.now.tips = false
	c = world.crumpet
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = 1600.0
	world.add_child(cam)
	await wait(0.3)
	await _far()
	await _outside()
	await _on_it()
	await _together()
	await _below()
	await _night()
	await _seasons()
	await _small()
	await _own_eyes()
	await _windows()
	finish()


func wanted(title: String) -> bool:
	return only.is_empty() or title in only


func any(titles: Array) -> bool:
	return titles.any(wanted)


## A picture from one spot to another in Crumpet's space, or in the world's.
func shoot(title: String, from: Vector3, to: Vector3, time: float, fov := 60.0, local := true, settle := 1.6, day := DAY) -> void:
	if not wanted(title):
		return
	Clock.now = Clock.DAY * (day + time)
	cam.fov = fov
	cam.make_current()
	var left := settle
	while left > 0.0:
		_place_cam(from, to, local)
		_friends_stay()
		await get_tree().process_frame
		left -= get_process_delta_time()
	_place_cam(from, to, local)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/crumpet_%s.png" % [out, title])
	print("took ", title)


func _place_cam(from: Vector3, to: Vector3, local: bool) -> void:
	var space := c.global_transform if local else Transform3D.IDENTITY
	cam.look_at_from_position(space * from, space * to, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.FORWARD)


## Animals on it: [animal, place, sitting, turn, hat].
func friends(list: Array) -> void:
	for f: Critter in crew:
		f.queue_free()
	crew.clear()
	for pose: Array in list:
		var f := Critter.new()
		f.look = Wardrobe.of_animal(pose[0])
		if pose.size() > 4:
			f.look.wear = {"hat": [pose[4], 1]}
		f.sitting = pose[2]
		world.add_child(f)
		f.set_meta("at", pose[1])
		f.set_meta("turn", pose[3])
		crew.append(f)
	_friends_stay()


func _friends_stay() -> void:
	for f: Critter in crew:
		var at: Vector3 = f.get_meta("at")
		var pose := c.seat_pose(0, true) if at == SEAT else c.deck_pose(at, true)
		pose.basis = pose.basis * Basis(Vector3.UP, float(f.get_meta("turn")))
		f.global_transform = pose


func on(x: float, z: float, sits := false) -> Vector3:
	return Vector3(x, CrumpetWalk.height(x, z) - (CrumpetWalk.SIT if sits else 0.0), z)


func _far() -> void:
	if not any(["pier", "horizon", "beach"]):
		return
	Clock.now = Clock.DAY * 0.6
	await wait(0.3)
	await shoot("pier", Vector3(0.6, 2.75, -60.0), Vector3(-40, 3.4, -85), 0.655, 62.0, false, 1.6, 0.0)
	await shoot("beach", Vector3(-6, 3.4, -24.0), Vector3(-40, 4.0, -70), 0.40, 60.0, false, 1.2, 0.0)
	await shoot("horizon", Vector3(120, 3.6, -30.0), Vector3(-30, 6.0, -85), 0.34, 40.0, false, 1.2, 0.0)


func _outside() -> void:
	if not any(["face", "nose", "cheek", "front", "side", "back", "above", "three", "yawn", "mouth", "corner", "chew", "eyes"]):
		return
	Clock.now = Clock.DAY * 2.3
	await wait(0.5)
	await shoot("face", Vector3(4.4, 2.3, -17.8), Vector3(0.1, 1.5, -11.0), 0.74 - 0.40, 48.0)
	await shoot("nose", Vector3(0.2, 1.9, -19.0), Vector3(0, 1.8, -11.0), 0.34, 46.0)
	await shoot("cheek", Vector3(7.6, 2.2, -11.6), Vector3(0, 1.4, -10.9), 0.34, 48.0)
	await shoot("front", Vector3(0, 1.5, -22.5), Vector3(0, 2.3, -8), 0.30, 55.0)
	await shoot("three", Vector3(12.5, 5.2, -17.5), Vector3(0, 1.8, -3.0), 0.36, 55.0)
	await shoot("side", Vector3(-19.0, 3.4, -2.0), Vector3(0, 2.6, -1.8), 0.33, 60.0)
	await shoot("back", Vector3(5.5, 3.6, 16.5), Vector3(0, 2.2, 2.0), 0.33, 55.0)
	await shoot("above", Vector3(0.5, 21, 5.0), Vector3(0, 0, -2.0), 0.34, 60.0)
	if wanted("yawn"):
		c.face._sneezed = -99.0
		await shoot("yawn", Vector3(4.2, 1.9, -17.2), Vector3(0.1, 1.5, -11.6), 0.013 + 2.3 / 840.0 - 0.0019, 50.0)
	if any(["mouth", "corner"]):
		await shoot("corner", Vector3(5.0, 1.9, -12.6), Vector3(0.9, 1.75, -11.7), 0.34, 26.0)
		await shoot("mouth", Vector3(4.2, 1.9, -17.2), Vector3(0.6, 1.35, -12.6), 0.013 + 2.3 / 840.0 - 0.0019, 16.0)
	if wanted("chew"):
		Clock.now = Clock.DAY * 2.4
		c.face.chew("carrot")
		await shoot("chew", Vector3(4.2, 1.9, -17.2), Vector3(0.1, 1.5, -11.6), 0.40, 50.0, true, 0.95)


func _on_it() -> void:
	if not any(["shell", "meadow", "tree", "camp", "head", "climb"]):
		return
	friends([["fox", on(-0.2, 1.4), false, 0.7], ["rabbit", on(2.6, 1.2), false, 2.3, "witch_hat"]])
	await shoot("shell", Vector3(-3.6, 4.7, 7.2), Vector3(0.6, 3.0, -1.2), 0.36, 62.0)
	await shoot("meadow", Vector3(4.2, 3.6, 5.6), Vector3(-1.5, 2.6, -1.5), 0.30, 62.0)
	friends([["cat", on(0.2, -0.3), false, 2.6, "witch_hat"], ["sheep", on(0.6, -2.5), false, 0.4]])
	await shoot("tree", Vector3(-3.3, 4.3, 3.6), Vector3(0.4, 4.4, -1.0), 0.38, 60.0)
	friends([["cat", on(1.7, 2.9, true), true, 2.5], ["otter", on(0.0, 3.6), false, -2.0]])
	await shoot("camp", Vector3(-3.0, 4.9, 6.9), Vector3(0.9, 2.2, 3.0), 0.40, 58.0)
	friends([["fox", SEAT, true, 0.0]])
	await shoot("head", Vector3(6.0, 3.4, -17.0), Vector3(0, 2.2, -10.8), 0.42, 50.0)
	await shoot("climb", Vector3(2.4, 2.2, 13.0), Vector3(0, 1.0, 5.0), 0.35, 55.0)
	friends([])


func _together() -> void:
	if not any(["puddle", "puddle_top"]):
		return
	var a := CrumpetHull.PUDDLE + Vector2(sin(0.4), cos(0.4)) * 0.86
	var b := CrumpetHull.PUDDLE + Vector2(sin(0.4 + TAU / 3.0), cos(0.4 + TAU / 3.0)) * 0.86
	var turn := func(p: Vector2) -> float: return atan2(p.x - CrumpetHull.PUDDLE.x, p.y - CrumpetHull.PUDDLE.y)
	friends([["cat", on(a.x, a.y, true), true, turn.call(a)], ["fox", on(b.x, b.y, true), true, turn.call(b)]])
	await shoot("puddle", Vector3(-4.9, 3.5, -4.9), Vector3(-2.4, 2.2, -2.3), 0.36, 55.0)
	await shoot("puddle_top", Vector3(-0.9, 4.9, -4.6), Vector3(-2.6, 2.0, -2.4), 0.62, 55.0)
	friends([])


func _below() -> void:
	if not any(["below", "below_face", "below_side", "waterline"]):
		return
	Clock.now = Clock.DAY * 5.5
	await wait(0.6)
	await shoot("below", Vector3(8.5, -8.5, -12.5), Vector3(0, -1.4, -2.0), 0.34, 65.0, true, 1.6, 5.0)
	await shoot("below_face", Vector3(3.2, -3.2, -17.0), Vector3(0, -0.4, -9.5), 0.34, 60.0, true, 1.6, 5.0)
	await shoot("below_side", Vector3(-15.0, -3.0, 1.0), Vector3(0, -1.0, -1.0), 0.34, 65.0, true, 1.6, 5.0)
	await shoot("waterline", Vector3(-9.5, 0.25, -11.5), Vector3(-2, 0.7, -6.0), 0.34, 60.0, true, 1.6, 5.0)


func _night() -> void:
	if not any(["night", "night_shell", "dusk"]):
		return
	await shoot("dusk", Vector3(-12.0, 3.0, -19.0), Vector3(0, 2.4, -5.0), 0.665, 58.0)
	Clock.now = Clock.DAY * 2.80
	await wait(5.0)
	await shoot("night", Vector3(5.2, 2.1, -17.8), Vector3(0.3, 1.0, -10.4), 0.82, 54.0, true, 3.2)
	await shoot("night_shell", Vector3(-3.8, 4.4, 5.8), Vector3(0.2, 2.6, -0.6), 0.82, 60.0, true, 3.0)


func _seasons() -> void:
	if not any(["winter", "winter_face", "autumn", "summer"]):
		return
	await shoot("summer", Vector3(15.0, 6.2, -17.0), Vector3(0, 2.0, -5.0), 0.34, 58.0, true, 2.0, 10.0)
	await shoot("autumn", Vector3(15.0, 6.2, -17.0), Vector3(0, 2.0, -5.0), 0.34, 58.0, true, 2.0, 18.0)
	await shoot("winter", Vector3(15.0, 6.2, -17.0), Vector3(0, 2.0, -5.0), 0.34, 58.0, true, 2.0, 25.0)
	await shoot("winter_face", Vector3(4.4, 2.4, -17.8), Vector3(0.1, 1.7, -11.0), 0.36, 52.0, true, 1.6, 25.0)


func _small() -> void:
	if not any(["small", "small_tip", "small_sea"]):
		return
	var at := [Vector2(0.28, 3.05), Vector2(0.95, 3.35), Vector2(1.62, 2.95)]
	for i in 3:
		var k := c.kids.all[i]
		k.at = at[i]
		k.seen = at[i]
		k.yaw = 0.5 - i * 0.55
		k.seen_yaw = k.yaw
		k.state = CrumpetKids.SIT
		k.left = 60.0
	await shoot("small", Vector3(0.95, 3.0, 0.75), Vector3(0.95, 2.22, 3.1), 0.36, 46.0)
	c.kids.all[1].state = CrumpetKids.TIP
	c.kids.all[1].left = 60.0
	await shoot("small_tip", Vector3(0.7, 3.0, 1.3), Vector3(0.95, 2.2, 3.2), 0.36, 45.0)
	var k := c.kids.all[0]
	k.state = CrumpetKids.SEA
	k.round = 1.3
	k.at = Vector2(sin(1.3) * 7.5, cos(1.3) * 9.5)
	k.seen = k.at
	k.left = 60.0
	await shoot("small_sea", Vector3(10.4, 1.3, 0.8), Vector3(7.4, 0.1, 2.6), 0.36, 45.0, true, 0.8)


## As somebody sees it who stands there, with the lines of words on.
func _own_eyes() -> void:
	if not any(["eyes_shell", "eyes_climb", "eyes_head", "eyes_feed", "eyes_apple", "eyes_puddle", "eyes_steer"]):
		return
	Controls.clean = false
	Clock.now = Clock.DAY * 1.3
	await wait(0.4)
	var p := me()
	p.camera.make_current()
	p.teleport(c.global_transform * Vector3(1.6, -0.7, 10.4))
	await wait(0.6)
	face(c.global_transform * Vector3(0, 0.8, 6.8))
	await _mine("eyes_climb")
	await tap("interact")
	await wait(1.0)
	if world.shipyard.aboard(p.id) != c:
		print("FAIL  not aboard")
	p.yaw = c.rotation.y
	p.pitch = 0.02
	await _mine("eyes_shell")
	c.fed = 9
	await _walk_to(Vector3(0.9, 0, -0.2))
	face(c.global_transform * (CrumpetModel.tree_at() + CrumpetModel.HANGS[1]))
	await _mine("eyes_apple")
	await _walk_to(Vector3(-0.9, 0, -2.2))
	face(c.global_transform * Vector3(CrumpetHull.PUDDLE.x, 1.9, CrumpetHull.PUDDLE.y))
	await _mine("eyes_puddle")
	await _walk_to(Vector3(0.0, 0, -11.4))
	p.yaw = c.rotation.y
	p.pitch = -0.3
	await _mine("eyes_head")
	await tap("interact")
	await wait(0.8)
	p.pitch = -0.08
	await _mine("eyes_steer")
	await tap("interact")
	await wait(0.6)
	Save.give({"carrot": 3})
	p.hold_item("carrot")
	c.ask("detach")
	await wait(0.3)
	p.teleport(c.global_transform * Vector3(1.6, -0.8, -16.9))
	await wait(1.4)
	face(c.global_transform * (CrumpetHull.MOUTH + Vector3.UP * 0.5))
	await _mine("eyes_feed")
	Controls.clean = true


func _walk_to(at: Vector3) -> void:
	me().deck.at = Vector3(at.x, CrumpetWalk.height(at.x, at.z), at.z)
	await wait(0.4)


func _mine(title: String) -> void:
	if not wanted(title):
		return
	await wait(0.6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/crumpet_%s.png" % [out, title])
	print("took ", title)


func _windows() -> void:
	if not any(["map", "log", "fish"]):
		return
	Controls.clean = false
	Save.crumpet.met = true
	c.fed = 5
	Clock.now = Clock.DAY * 2.3
	me().camera.make_current()
	await wait(0.4)
	main.hud.panels.open("map")
	await _mine("map")
	main.hud.panels.close()
	Controls.clean = true
	if wanted("fish"):
		var i := FishDB.ids().find("dozeling")
		var row: Array[FishView] = []
		for n in 4:
			var v := FishView.new()
			v.world = world
			world.add_child(v)
			v.setup(i + n / 2, FishDB.get_species(i + n / 2).weight.y, Vector3.ZERO)
			row.append(v)
			v.set_process(false)
		Clock.now = Clock.DAY * 5.34
		await wait(0.3)
		var mid := c.global_position + Vector3(0, -4.0, 13.0)
		for n in 4:
			row[n].global_position = mid + Vector3(-1.5 + n * 1.0, 0.1 * (n % 2), 0)
			row[n].rotation.y = [0.5, -PI * 0.55, 0.5, -PI * 0.55][n]
			for mi: Node in row[n].find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).set_instance_shader_parameter("split", 1.0 if n == 3 else 0.0)
		await shoot("fish", mid + Vector3(0, 0.5, -3.4), mid, 0.34, 48.0, false, 0.4, 5.0)
