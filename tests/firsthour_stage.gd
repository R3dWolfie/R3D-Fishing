extends Bot
## tools/shots.sh /folder firsthour: the first hour of someone new, one picture a step.
## Runs on a fresh save, through the real menus and windows, so what a new player sees is what we see.

var folder := ""
var only := ""
var step := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if folder.is_empty():
		finish()
		return
	seed(11)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	var menu: Menu = main.menu
	var hud: Hud = main.hud
	await wait(0.6)
	await _snap("title")
	menu._character()
	await wait(1.2)
	await _snap("character")
	menu._title()
	menu._play_tab = "Singleplayer"
	menu._play()
	await wait(0.3)
	await _snap("play")
	menu._start(1)
	await until(func() -> bool: return world.me != null, 10.0)
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	Clock.now = Clock.DAY * 0.22
	await wait(1.2)
	await _snap("arrive")
	await until(func() -> bool: return hud._cast_tip and hud._note_left > 0.0, 8.0)
	await wait(0.4)
	await _snap("first_tip")
	check(hud._note.text.begins_with("Hold"), "the first tip says how to cast")

	# The pier: the first cast, the wait, the bite and the fight.
	me().teleport(Vector3(0.0, Scenery.DECK + 0.2, -58.0))
	me().yaw = 0.0
	me().pitch = -0.25
	await wait(0.6)
	var a := me().angler
	a.set_depth = minf(4.0, a.max_depth())
	press("reel")
	await until(func() -> bool: return a.state == Angler.State.CHARGE and a.power >= 0.5, 4.0)
	await _snap("cast_charge")
	press("reel", false)
	await until(func() -> bool: return a.state == Angler.State.WAIT, 5.0)
	await wait(1.0)
	await _snap("cast_wait")
	var bit := await until(func() -> bool: return me().line == Player.Line.BITE, 60.0)
	check(bit, "a fish bites within a minute")
	await _snap("bite")
	await tap("reel")
	await wait(1.2)
	await _snap("fight")
	var got := [false]
	world.shoal.caught.connect(func(_s: int, _w: float) -> void: got[0] = true, CONNECT_ONE_SHOT)
	await play_fish(func() -> bool: return not got[0])
	await wait(0.4)
	await _snap("caught")
	check(Save.bag.size() >= 1, "the fish is in the bag")
	await until(func() -> bool: return hud._cast_tip and hud._note_left > 0.0, 8.0)
	await wait(0.3)
	await _snap("sell_tip")
	check(hud._note.text.contains("shop"), "after the first fish, a tip about the shop")
	check(hud.steps.wants_shop(), "the compass points to the shop")

	# Selling: walk up to the shop and press E.
	me().teleport(world.scenery.shop_spot + Vector3(0, 0.4, 0))
	face(world.scenery.shopkeeper.global_position + Vector3.UP * 1.2)
	await wait(0.5)
	await _snap("shop_prompt")
	hud.panels.open("shop")
	await wait(0.3)
	await _snap("shop")
	Save.sell_all()
	await wait(0.3)
	await _snap("shop_sold")
	hud.panels.close()
	await until(func() -> bool: return hud._note.text.contains("hammer"), 12.0)
	await wait(0.3)
	await _snap("hammer_tip")
	check(hud._note.text.contains("hammer"), "after selling, a tip about the hammer")
	hud.panels.open("goal")
	await wait(0.3)
	await _snap("goal")
	hud.panels.close()

	# Gathering and a hammer.
	world.harvest.got.emit({"wood": 1})
	await wait(0.2)
	world.harvest.got.emit({"wood": 1, "stone": 2})
	await wait(0.2)
	world.harvest.got.emit({"wood": 3, "stone": 1, "fibre": 2})
	await wait(0.3)
	await _snap("pickups")
	hud.panels.open("pack")
	await wait(0.3)
	await _snap("pack")
	for i in Items.RECIPES.size():
		if Items.RECIPES[i].gives == "hammer":
			check(world.base.craft(i, 1, 0) == "", "the hammer can be made by hand")
	await wait(0.3)
	await _snap("pack_hammer")
	hud.panels.close()
	var dry := _dry_spot()
	me().teleport(dry + Vector3(0, 1.0, 0))
	me().yaw = 0.0
	me().pitch = -0.45
	me().hold("hammer")
	await until(func() -> bool: return hud._note.text.contains("workbench"), 12.0)
	await wait(0.3)
	await _snap("hammer")
	check(hud._note.text.contains("workbench"), "with a hammer, a tip about the workbench")
	hud.panels.open("build")
	await wait(0.4)
	await _snap("build")
	hud.panels.close()
	Save.give({"wood": 10, "stone": 6})
	me().hands.builder.choose("workbench")
	await wait(0.8)
	await _snap("ghost")
	await tap("reel")
	await wait(0.8)
	await _snap("built")
	check(world.base.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == "workbench"), "the workbench stands")
	me().hold("rod")
	await until(func() -> bool: return hud._note.text.contains("Ideas"), 12.0)
	await wait(0.3)
	await _snap("idea_tip")
	check(hud._note.text.contains("Ideas"), "after the workbench, a tip about ideas")
	hud.panels.open("goal")
	await wait(0.3)
	await _snap("goal_steps")
	hud.panels.close()
	me().hold("rod")
	await wait(0.3)
	Save.hot = 1
	Save.changed.emit()
	await wait(0.3)
	await _snap("hotbar")

	# Ideas, settings, chat and a friend.
	Save.money += 40
	hud.panels.open_idea()
	await wait(0.4)
	await _snap("ideas")
	hud.panels.close()
	menu._pause()
	await wait(0.3)
	await _snap("pause")
	menu._settings()
	await wait(0.3)
	await _snap("settings")
	SettingsPage.page = "Game"
	menu._settings()
	await wait(0.3)
	await _snap("settings_game")
	menu.close()
	Controls.pausing = false
	hud.chat.start()
	hud.chat._field.text = "hi, how do i get the lens"
	await wait(0.3)
	await _snap("chat")
	hud.chat.stop()
	Net.roster[99] = {"name": "Hazel", "color": 4, "look": {}}
	world._sync_players()
	Chat.heard.emit(0, "", "Hazel came by")
	var friend: Player = world.players[99]
	friend.net_position = me().global_position + Basis(Vector3.UP, me().yaw) * Vector3(0.6, 0, -3.0)
	friend.global_position = friend.net_position
	friend.yaw = me().yaw + PI
	await wait(0.8)
	await _snap("friend")
	Net.roster.erase(99)
	world._sync_players()
	Net.leave()
	await get_tree().process_frame
	finish()


## Flat dry ground near where everyone starts, with room in front to build.
func _dry_spot() -> Vector3:
	for r in range(4, 30, 2):
		for i in 16:
			var a := i * TAU / 16.0
			var x := Scenery.SPAWN.x + cos(a) * r
			var z := Scenery.SPAWN.z + sin(a) * r
			var ahead := world.terrain.height(x, z - 3.0)
			if world.terrain.height(x, z) > 0.8 and ahead > 0.8 and world.terrain.slope(x, z - 3.0) < 0.25 and absf(x) > 4.0:
				return Vector3(x, world.terrain.height(x, z), z)
	return Scenery.SPAWN


func _snap(name_: String) -> void:
	step += 1
	if not only.is_empty() and not name_ in only.split(","):
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	var at := folder.path_join("%02d_%s.png" % [step, name_])
	var err := get_viewport().get_texture().get_image().save_png(at)
	check(err == OK, "picture %s" % name_)
	print("PICTURE ", at)
