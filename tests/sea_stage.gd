extends Bot
## tools/shots.sh /folder sea[:name,name]: the shop's wish of the day, the fish log, the
## lighthouse window with the further steps, the map ring and a Sea idea, at 900 x 600.

var folder := ""
var only := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if folder.is_empty():
		finish()
		return
	seed(5)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	var menu: Menu = main.menu
	var hud: Hud = main.hud
	menu._start(1)
	await until(func() -> bool: return world.me != null, 10.0)
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	Clock.now = Clock.DAY * 3.30            # day 4, mid morning
	Save.money = 340
	for kind: String in ["sprat", "butterbelly", "grumpfish", "twain", "lampion", "noodle_eel", "nightbloom", "beadle"]:
		var at := FishDB.ids().find(kind)
		Save.add_fish(at, lerpf(FishDB.get_species(at).weight.x, FishDB.get_species(at).weight.y, 0.6))
	Save.tools.append("hammer")
	await wait(0.8)

	# At the shop with a box of fish.
	me().teleport(world.scenery.shop_spot + Vector3(0, 0.4, 0))
	face(world.scenery.shopkeeper.global_position + Vector3.UP * 1.2)
	await wait(0.5)
	hud.panels.open("shop")
	await wait(0.4)
	await _snap("shop")
	hud.panels.close()

	# A fish the shop wants, on the card.
	var want := _wanted()
	if want >= 0:
		hud._show_card(want, FishDB.get_species(want).weight.y * 0.7, false, 24)
		await wait(0.5)
		await _snap("card")
		hud._card.queue_free()
		hud._card = null
	hud.panels.open("log")
	await wait(0.4)
	await _snap("log")
	hud.panels.close()

	# Someone new behind the first steps: three things to do, and one card in each row of ideas.
	Ideas.bought["saw"] = true
	hud.panels.open("goal")
	await wait(0.4)
	await _snap("goal_new")
	Ideas.bought.clear()
	hud.panels.open_idea()
	await wait(0.4)
	await _snap("ideas_new")
	hud.panels.close()
	# One lens piece back: what comes next.
	world.goal._apply([true, false, false, false], false)
	Save.line_level = 1
	hud.panels.open("goal")
	await wait(0.4)
	await _snap("goal")
	hud.panels.close()
	hud.panels.open("map")
	await wait(0.4)
	await _snap("map")
	hud.panels.close()
	hud.panels.open_idea("acorn")
	await wait(0.4)
	await _snap("idea")
	hud.panels.close()

	# Done in play: a tip for the step, a word at the side when it's done, then the next tip.
	Save.line_level = 0
	hud.deeds.clear()
	await until(func() -> bool: return hud._note.text.contains("A restaurant") and hud._note_left > 0.0, 30.0)
	await wait(0.4)
	await _snap("further_tip")
	Save.cafe_served = 1
	await until(func() -> bool: return hud._note.text.begins_with("Happy guests") and hud._note_left > 0.0, 30.0)
	await wait(0.4)
	await _snap("done")

	# The contest board by the shop says what the shop wants today.
	var notice := world.contest
	var card := FishingContest.event_for(FishingContest.day_at())
	card.top = [
		{"name": "Wicket", "score": 2.46, "weight": 2.46},
		{"name": "Ana", "score": 1.43, "weight": 1.43},
		{"name": "Marm", "score": 1.41, "weight": 1.41},
	]
	notice._board(card, {}, 0.0)
	var cam := Camera3D.new()
	world.add_child(cam)
	var at := notice.board.global_position
	me().teleport(at + Vector3(3.55, 1.82, -0.56) - Vector3.UP * Player.EYE)
	cam.global_position = at + Vector3(3.55, 1.82, -0.56)
	cam.look_at(at + Vector3(0.0, 1.46, 0.03))
	cam.fov = 47
	cam.make_current()
	await wait(0.5)
	await _snap("board")
	cam.queue_free()
	await wait(0.2)

	# The lamp burns: the window and the shop say what it brought.
	world.goal._apply([true, true, true, true], true)
	hud.panels.open("goal")
	await wait(0.4)
	await _snap("lit")
	hud.panels.close()
	hud.panels.open("shop")
	await wait(0.4)
	await _snap("lit_shop")
	hud.panels.close()
	Net.leave()
	await get_tree().process_frame
	finish()


## Today's kind if this build has a cook, so the same stage takes "before" pictures.
func _wanted() -> int:
	var script: Variant = load("res://src/fish/shop_day.gd") if ResourceLoader.exists("res://src/fish/shop_day.gd") else null
	if script == null:
		return FishDB.ids().find("grumpfish")
	return script.wanted(world)


func _snap(name_: String) -> void:
	if not only.is_empty() and not name_ in only.split(","):
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	var at := folder.path_join("%s.png" % name_)
	var err := get_viewport().get_texture().get_image().save_png(at)
	check(err == OK, "picture %s" % name_)
	print("PICTURE ", at)
