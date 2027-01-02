extends "res://tests/bar.gd"
## Pictures of the coffee bar, for somebody to look at: needs a screen.
## godot --path . res://tests/bar_stage.tscn -- --out=/folder [--only=front,work]

var _out := ""
var _only: PackedStringArray = []
var _cam := Camera3D.new()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",", false)
	seed(4179)
	await start()
	Settings.now.pause = 0
	Settings.now.tips = false
	Settings.now.shadows = 2
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true}
	Save.player_name = "Hazel"
	Net.play_solo()
	Controls.set_menu_open(false)
	b = world.base
	cafe = world.cafe
	world.lurker.set_physics_process(false)
	world.add_child(_cam)
	_cam.far = 610.0
	for scene: String in ["piece", "empty", "work", "night", "paws", "jug", "ghost", "below"]:
		if _only.is_empty() or scene in _only:
			await call("_pic_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


func _view(from: Vector3, to: Vector3, fov := 50.0) -> void:
	_cam.make_current()
	_cam.position = from
	_cam.look_at(to)
	_cam.fov = fov
	_cam.reset_physics_interpolation()


func _snap(name_: String) -> void:
	main.hud._note_left = 0.0
	for frame in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name_ + ".png"))
	print("PICTURE ", name_)


func _plain(on := false) -> void:
	main.hud._root.visible = on
	world.me.visible = on


func _pic_piece() -> void:
	await _open()
	_plain()
	for id: String in ["stool0", "stool1", "stool2"]:
		b._remove.rpc(at[id])
	b._remove.rpc(at.coffee)
	_p("bar").data.jar = {"n": 9, "day": Clock.day()}
	await wait(0.5)
	_view(_on_bar(-1.3, 3.1, 1.75), _on_bar(0, 0, 0.45), 46.0)
	await _snap("piece_front")
	_view(_on_bar(1.4, -2.0, 1.75), _on_bar(0, 0, 0.5), 60.0)
	await _snap("piece_back")
	_view(_on_bar(1.5, 0.7, 1.35), _on_bar(1.05, -0.17, 0.95), 40.0)
	await _snap("piece_glass")


func _pic_empty() -> void:
	await _open()
	_plain()
	await wait(0.5)
	_view(Vector3(11.2, 3.9, -38.0), Vector3(16.6, 2.0, -43.6), 58.0)
	await _snap("empty")


func _staffed(part: float) -> Dictionary:
	var rec := await _open(true, ["crab_cakes", "garden_soup", "waffle"])
	Clock.now = Clock.DAY * (7.0 + part)
	_plain()
	_works(_move_in(0), ElectricData.FOAM_JUG, 80)
	_p("bar").data.jar = {"n": 5, "day": Clock.day()}
	_p("icebox").data.items = {"coffee_beans": 20, "coconut": 4}
	rec["bar_wait"] = 0.0
	me().teleport(Vector3(3.0, 1.35, -36.8))
	return rec


func _pic_work() -> void:
	var rec := await _staffed(0.10)
	var got := {}
	var front := [_on_bar(-1.9, 2.5, 2.1), _on_bar(0.2, -0.2, 1.05)]
	var back := [_on_bar(0.75, -1.9, 2.15), _on_bar(0.0, -0.2, 1.05)]
	await until(func() -> bool:
		rec["bar_wait"] = minf(rec.bar_wait, 14.0)
		return cafe.visits.values().any(func(v: Dictionary) -> bool: return v.phase == "thirsty"), 90.0)
	for v: Dictionary in cafe.visits.values():
		if v.has("drink"):
			v.drink = "milk"
	for act: String in ["grind", "pour", "foam", "draw", "carry"]:
		_view(front[0], front[1], 50.0)
		var ok := await until(func() -> bool:
			rec["bar_wait"] = minf(rec.bar_wait, 14.0)
			for v: Dictionary in cafe.visits.values():
				if v.phase == "thirsty" and not v.has("cup"):
					v.drink = "milk"
			return cafe.staff.crew.values().any(func(c: Dictionary) -> bool: return c.act == act and (act != "carry" or String(c.step) == "brew_bring")), 60.0)
		await wait({"draw": 1.6, "foam": 0.75, "pour": 1.6}.get(act, 0.3))
		print("NOTE ", act, " ", ok)
		await _snap("work_%s_front" % act)
		_view(back[0], back[1], 55.0)
		await _snap("work_%s_back" % act)
		if act == "draw":
			_view(_on_bar(0.14, -0.62, 1.55), _on_bar(0.0, -0.15, 0.95), 42.0)
			await _snap("work_draw_close")
	await until(func() -> bool: return cafe.visits.values().filter(func(v: Dictionary) -> bool: return v.phase == "sipping").size() >= 2, 60.0)
	_view(front[0] + Vector3(-0.6, 0.3, 0), front[1], 54.0)
	await _snap("sipping")
	_view(_on_bar(0.9, 0.9, 2.0), _on_bar(0.2, 0.35, 0.95), 55.0)
	await _snap("sipping_close")
	await until(func() -> bool: return not cafe.left.is_empty(), 60.0)
	for row: Dictionary in cafe.left.values():
		_view(row.at + Vector3(-1.0, 0.7, 0.5), row.at, 40.0)
	await _snap("left")
	await until(func() -> bool: return cafe.staff.crew.values().any(func(c: Dictionary) -> bool: return c.act == "wipe"), 60.0)
	_view(front[0], front[1], 50.0)
	await _snap("wipe")


func _pic_night() -> void:
	var rec := await _staffed(0.60)
	await until(func() -> bool:
		rec["bar_wait"] = minf(rec.bar_wait, 9.0)
		return cafe.visits.values().filter(func(v: Dictionary) -> bool: return v.phase in ["thirsty", "sipping"]).size() >= 3, 90.0)
	_view(Vector3(12.6, 3.7, -39.2), Vector3(16.9, 1.9, -43.4), 54.0)
	await _snap("night")
	_view(_on_bar(0.5, 2.9, 1.9), _on_bar(0.0, 0.0, 1.0), 50.0)
	await _snap("night_front")
	for act: String in ["", "draw", "foam", "carry"]:
		await until(func() -> bool:
			rec["bar_wait"] = minf(rec.bar_wait, 9.0)
			for v: Dictionary in cafe.visits.values():
				if v.phase == "thirsty" and not v.has("cup"):
					v.drink = "milk"
			return cafe.staff.crew.values().any(func(c: Dictionary) -> bool: return c.act == act and cafe.staff._there(c) or act == "carry" and c.step == "brew_bring"), 60.0)
		await wait(0.5)
		_view(_on_bar(-1.75, -0.75, 1.45), _on_bar(-0.05, -0.5, 1.0), 50.0)
		await _snap("side_" + act)


## What you see when you work there yourself.
func _pic_paws() -> void:
	await _open()
	Clock.now = Clock.DAY * 7.2
	_plain(true)
	var v := await _coffee_guest()
	world.me.camera.make_current()
	_paws()
	me().teleport(_on_bar(0.35, -1.0, 0.05))
	face(_on_bar(0.0, -0.1, 0.98))
	await wait(0.5)
	await _snap("paws_machine")
	face(_on_bar(-0.5, 0.9, 1.0))
	if not v.is_empty():
		_paws("cup_milk_3_" + Barista.pictures()[2])
		face(cafe.guests.head_of(v))
	await wait(0.5)
	await _snap("paws_give")
	me().teleport(_on_bar(0.9, 1.9, 0.05))
	_paws()
	face(_on_bar(0.9, 0.3, 0.45))
	await wait(0.5)
	await _snap("paws_bar")


func _pic_jug() -> void:
	await _open()
	_plain()
	var root := Node3D.new()
	root.position = Vector3(30, 40, -60)
	world.add_child(root)
	var x := 0.0
	for id: String in ["cafe_tray", "cafe_bell", ElectricData.FOAM_JUG]:
		for turn: float in [0.0, 2.2]:
			var m := MeshInstance3D.new()
			m.mesh = Items.mesh_of(id)
			m.material_override = Scenery.material()
			m.position.x = x
			m.rotation.y = turn
			root.add_child(m)
			x += 1.1
	for art: String in Barista.pictures():
		var m := MeshInstance3D.new()
		m.mesh = DrinkLooks.mesh("cup:milk:" + art)
		m.material_override = Scenery.material()
		m.position = Vector3(x - 6.5, -0.9, 0.9)
		root.add_child(m)
		x += 1.05
	_view(root.position + Vector3(2.9, 1.9, 4.6), root.position + Vector3(2.9, -0.35, 0), 55.0)
	await wait(0.3)
	await _snap("jug")
	root.queue_free()
	_plain(true)
	world.me.camera.make_current()
	me().teleport(Vector3(12.0, 1.35, -39.0))
	_paws(ElectricData.FOAM_JUG)
	await wait(0.6)
	await _snap("jug_held")


func _pic_ghost() -> void:
	await _open()
	b._remove.rpc(at.coffee)
	_plain(true)
	world.me.camera.make_current()
	me().teleport(_on_bar(0.3, 2.4, 0.05))
	Save.give({PieceItems.id("coffee_machine"): 1})
	me().hold_item(PieceItems.id("coffee_machine"))
	face(_on_bar(0.3, 0.0, 0.86))
	await wait(0.6)
	print("NOTE ghost: ", me().hands.builder.kind, " why: ", me().hands.builder.why)
	await _snap("ghost")


func _pic_below() -> void:
	await _below_place()
	_plain()
	_lives_below()
	var rec: Dictionary = cafe.places[at.sign]
	await until(func() -> bool:
		_spark()
		rec["bar_wait"] = minf(rec.bar_wait, 10.0)
		return cafe.visits.values().filter(func(v: Dictionary) -> bool: return v.phase in ["thirsty", "sipping"]).size() >= 2, 120.0)
	var mid: Vector3 = _p("bar").pos
	_view(mid + Vector3(-3.6, 2.1, 1.6), mid + Vector3(0, 0.95, 0), 58.0)
	await _snap("below")
