extends Bot

const PORT := 24671
const WATER := Vector3(0, -4, -92)


func _ready() -> void:
	var role := ""
	var port := coop_port(PORT)
	var legacy := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--port="):
			port = int(arg.trim_prefix("--port="))
		elif arg == "--legacy-peer":
			legacy = true
	await start()
	if role:
		await _coop(role, port, legacy)
	else:
		await _solo()
	finish()


func _solo() -> void:
	Net.play_solo()
	await wait(0.5)
	world.lurker._calm = 999.0
	check(Save.rod == Rods.FIRST and Save.rods.size() == 1, "Old faithful is the starter rod")
	await _unlock()
	_saves()
	await _models()
	await _angler()
	_luring()
	await _layout()


func _unlock() -> void:
	var panels: Panels = main.hud.panels
	me().teleport(world.scenery.shop_spot + Vector3.UP * 0.1)
	await wait(0.15)
	panels.open("shop")
	await wait(0.1)
	for rod: String in Rods.LIST:
		var spec: Dictionary = Rods.LIST[rod]
		if spec.has("price"):
			Save.money = spec.price - 1
			check(not Save.buy_rod(rod) and Save.money == spec.price - 1, "%s needs the full price" % spec.name)
			Save.money = spec.price
			Save.touch()
			await wait(0.05)
			var buy := _button(panels, "$%d" % spec.price)
			check(buy != null and not buy.disabled, "%s is sold in the shop" % spec.name)
			if buy != null:
				buy.pressed.emit()
			var charged := Save.rods.has(rod) and Save.money == 0
			Save.money = spec.price
			check(charged and not Save.buy_rod(rod) and Save.money == spec.price, "%s costs once" % spec.name)
	panels.close()

	var at := Vector3(0, Scenery.DECK, -59)
	var bench := 891
	world.base._put(bench, "workbench", Pieces.cell_of(at), 0, at + Vector3.RIGHT * 1.2, 0, {})
	me().teleport(at + Vector3.UP * 0.1)
	panels.open("workbench", bench)
	await wait(0.1)
	for rod: String in ["bloomwood", "lantern"]:
		var spec: Dictionary = Rods.LIST[rod]
		check(not Save.craft_rod(rod), "%s needs its materials" % spec.name)
		Save.give(spec.cost)
		await wait(0.05)
		var make: Button = null
		if Controls.block():                      # pictures instead of rows there
			panels.open("workbench", bench)
			await wait(0.1)
			for b: Button in panels.find_children("*", "Button", true, false):
				if b.get_meta("makes", "") == "rod:" + rod:
					make = b
		else:
			var row: Label = _label(panels, spec.name)
			make = _button(row.get_parent().get_parent(), "Make") if row != null else null
		check(make != null and not make.disabled, "%s is in the workbench list" % spec.name)
		if make != null:
			make.pressed.emit()
		check(Save.rods.has(rod) and spec.cost.keys().all(func(item: String) -> bool: return Save.count(item) == 0), "%s uses exactly its recipe" % spec.name)
		Save.give(spec.cost)
		check(not Save.craft_rod(rod) and Save.has_all(spec.cost), "%s cannot be made twice" % spec.name)
		Save.take(spec.cost)
	panels.close()

	for i in 9:
		Save.add_fish(0, 0.2)
	check(not Save.rods.has("pocket"), "nine fish do not earn the Pocket rod")
	Save.add_fish(0, 0.2)
	Save.equip_rod("pocket")
	Save.charms = ["charm_star"]
	Save.add_fish(0, 0.2)
	check(Save.rods.has("pocket") and Save.charms == ["charm_star"] and Save.trophies.count("first_ten") == 1, "the tenth catch awards the Pocket rod once")
	Save.add_fish(FishDB.ids().find("moonjaw"), 44.0)
	check(Save.rods.has("bone"), "the 40 kg achievement awards Whale song")
	for rod: String in ["coral", "glass"]:
		var kind := FishDB.ids().find(Rods.LIST[rod].catch)
		Save.receive_fish(kind, 1.0)
		check(not Save.rods.has(rod), "a gift does not unlock %s" % Rods.LIST[rod].name)
		check(Save.add_fish(kind, 1.0) and Save.equip_rod(rod), "the first logged catch awards %s" % Rods.LIST[rod].name)
		Save.rod_paint = ["poppy", ""]
		Save.add_fish(kind, 1.5)
		check(Save.rod_paint == ["poppy", ""], "another catch preserves its paint")


func _saves() -> void:
	var old_file := Save.path + ".v5.json"
	var legacy := FileAccess.open(old_file, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"charms": ["charm_shell"], "rod_paint": ["poppy", ""],
		"fish_ids": FishDB.ids(), "log_book": {str(FishDB.ids().find("beadle")): {"count": 1, "best": 2.5}}}))
	legacy.close()
	var fresh: Node = Save.get_script().new()
	fresh.path = old_file
	fresh.load_file()
	check(fresh.rod == Rods.FIRST and fresh.charms == ["charm_shell"] and fresh.rod_paint == ["poppy", ""], "old paint and charms migrate to Old faithful")
	check(fresh.rods.has("coral"), "an old fish book grants its rod")
	fresh.path = Save.path
	Save.store()
	fresh.load_file()
	check(fresh.rod == Save.rod and fresh.rods == Save.rods, "ownership, choice and each style survive reload")
	fresh.free()

	var home := Save.profile()
	Save.lend({"charms": ["charm_fish"], "rod_paint": ["", "tulip"]})
	check(Save.rod == Rods.FIRST and Save.charms == ["charm_fish"] and Save.rod_paint == ["", "tulip"] and not Save.rods.has("copper"), "a lent old pack gets its own Old faithful")
	Save.come_home()
	check(Save.rod == home.rod and Save.rods == home.rods, "coming home restores all rod styles")

	var bad := Net._tidy_look({"rod": {"fake": 1}, "cast": INF, "growth": 9, "paint": [[], "daisy", "poppy"], "charms": [7, "wood", "charm_shell", "charm_fish"]})
	check(bad.rod == Rods.FIRST and not bad.has("cast") and bad.growth == 0 and bad.paint == ["", "daisy"] and bad.charms == ["charm_shell"], "the host accepts only known IDs and bounded rod looks")
	check(Net._tidy_look({"rod": "bloomwood", "growth": 999}).growth == 2 and Net._tidy_look({"rod": "double", "paint": ["poppy"]}).paint == ["poppy", ""], "growth and array lengths are bounded")


func _models() -> void:
	var model := RodModel.new()
	add_child(model)
	var max_tris := 0
	var balanced := true
	for id: String in Rods.LIST:
		var spec: Dictionary = Rods.LIST[id]
		var lower := false
		for stat: String in Rods.TRAITS:
			lower = lower or spec[stat] < 1.0
			balanced = balanced and spec[stat] >= 0.65 and spec[stat] <= 1.35
		balanced = balanced and (id == Rods.FIRST or lower)
		model.dress({"rod": id, "growth": 2 if id == "bloomwood" else 0})
		var tris := 0
		for skin: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if skin.visible:
				tris += skin.mesh.surface_get_array_len(0) / 3
		max_tris = maxi(max_tris, tris)
		var straight := model.tip.position
		model.bend = 0.95
		model.flex(0.5)
		check(model._joints.size() == RodModel.PARTS and model.tip.position == straight and model.tip.global_position.y < -0.2, "%s bends with a moving tip" % spec.name)
	var heaviest_charm := 0
	for charm: String in Cute.CHARMS:
		heaviest_charm = maxi(heaviest_charm, RodModel._charm_mesh(charm).surface_get_array_len(0) / 3)
	var dressed := max_tris + 3 * heaviest_charm
	check(balanced and dressed <= 1500, "ten rods stay within the trait bounds and model budget (%d triangles with three charms)" % dressed)
	model.queue_free()
	await wait(0.05)


## On a Mac's trackpad two fingers are no wheel, they pan.
func _two_fingers() -> void:
	var a := me().angler
	var was := a.state
	me().hold("rod")
	a.state = Angler.State.WAIT
	a.set_depth = 4.0
	for way: float in [1.0, 1.0, 1.0, -1.0]:
		var pan := InputEventPanGesture.new()
		pan.delta = Vector2(0.0, way * 1.1)
		var before := a.set_depth
		Input.parse_input_event(pan)
		await until(func() -> bool:
			a.state = Angler.State.WAIT
			return a.set_depth != before, 1.0)
	check(a.set_depth == 6.0, "two fingers on a trackpad lower the hook and lift it (%.0f m)" % a.set_depth)
	a.state = was


func _angler() -> void:
	await _two_fingers()
	var a := me().angler
	a.set_physics_process(false)
	var old_fishing: int = Settings.now.fishing
	Settings.now.fishing = 1
	var basic := _cast("faithful")
	var bamboo := _cast("bamboo")
	var pocket := _cast("pocket")
	check(is_equal_approx(bamboo / basic, 1.22) and is_equal_approx(pocket / basic, 0.68), "real cast speed uses the chosen rod's reach")
	a.state = Angler.State.WAIT
	a.bite(12, 0, 0.35)
	var soft := a._bite_left
	_cast("copper")
	a.state = Angler.State.WAIT
	a.bite(12, 0, 0.35)
	check(soft > Angler.BITE_WINDOW and a._bite_left < Angler.BITE_WINDOW, "soft and stiff rods change the real hook window")
	check((await _fight_step("copper", 2.0, false)).x > (await _fight_step("faithful", 2.0, false)).x, "Copper swift reels faster in a real fight step")
	check((await _fight_step("bone", 10.0, true)).y < (await _fight_step("faithful", 10.0, true)).y, "Whale song strains less on the same run")
	check((await _fight_step("pocket", 0.35, false)).x > (await _fight_step("pocket", 2.0, false)).x, "Pocket rod reels small fish faster")
	_cast("glass")
	a.state = Angler.State.WAIT
	var alien := FishDB.ids().find("twain")
	a.bite(12, alien, 1.5)
	check(me().view_rod._prism_mat.emission == FishDB.get_species(alien).shine, "Prism glass takes the hooked fish's colour")
	_cast("bone")
	a.state = Angler.State.WAIT
	me().hook = WATER
	var big := FishView.new()
	big.weight = Rods.BIG_FISH
	big.position = WATER
	world.shoal.views[-9] = big
	a._sense(1.0)
	check(a._hummed, "Whale song senses a big fish near the hook")
	world.shoal.views.erase(-9)
	big.free()
	_cast("double")
	me().bobber = WATER
	me()._draw_line()
	check(me()._second_float.visible and me()._second_float.global_position - me()._float.global_position == Rods.SECOND_FLOAT, "Side by side shows two floats")
	_cast("bloomwood")
	a.fish = -55
	a.species = 0
	a.weight = 0.3
	a._begin_fight()
	a.fight.passes = 1
	Save.rods.bloomwood.catches = Rods.LEAF_AT - 2
	world.shoal._caught(-55, 0, 0.3, true)
	check(Save.look().growth == 1 and me().view_rod._growth == 1, "a clean fight counts twice towards Bloomwood's leaf")
	a.state = Angler.State.FIGHT
	a.fish = -54
	Save.rods.bloomwood.catches = Rods.FLOWER_AT - 1
	world.shoal._caught(-54, 0, 0.3)
	check(Save.look().growth == 2 and me().view_rod._growth == 2, "the twenty-fifth catch grows a flower")
	Settings.now.fishing = old_fishing
	a._reset()
	a.set_physics_process(true)
	await wait(0.05)


func _cast(id: String) -> float:
	var a := me().angler
	a._reset()
	Save.equip_rod(id)
	me()._dress_rod()
	me().pitch = 0.0
	a._charge_time = 1.1
	a._charge(0.0)
	return Vector2(a._speed.x, a._speed.z).length()


func _fight_step(rod: String, kilos: float, surge: bool) -> Vector2:
	_cast(rod)
	var a := me().angler
	a.species = 0
	a.weight = kilos
	me().hook = WATER
	a._begin_fight()
	a.fight._set_move(FishFight.Move.RUN if surge else FishFight.Move.REST, 3.0)
	a.pool = Vector3(0, 0, -88)
	a.fight.tension = 0.35
	press("reel")
	if Controls.block():                          # what a button means is worked out once a frame there
		await get_tree().physics_frame
		await get_tree().physics_frame
	a._fight(0.08)
	press("reel", false)
	return Vector2(me().hook.distance_to(WATER), me().tension)


func _luring() -> void:
	var shoal := world.shoal
	var old_fish := shoal.fish
	var clock := Clock.now
	shoal.fish = {}
	var p := me()
	p.line = Player.Line.OUT
	p.hook = WATER
	p.bobber = Vector3(WATER.x, 0.0, WATER.z)
	p.rod_id = "lantern"
	Rules.now.rain = 0.0
	shoal._hook_was[p.id] = p.hook.y
	Clock.now = Clock.DAY * 0.4
	shoal._waits[p.id] = 0.0
	shoal._lure(p)
	var day: float = shoal._waits[p.id]
	Clock.now = Clock.DAY * 0.85
	shoal._waits[p.id] = 0.0
	shoal._lure(p)
	check(is_equal_approx(shoal._waits[p.id] / day, 1.6), "the host's night lantern attracts fish faster")
	p.hook = Vector3(0, -24, -94)
	p.bobber = Vector3(0, 0, -94)
	var fish := Shoal.Fish.new()
	fish.species = FishDB.ids().find("prismit")
	fish.pos = p.hook + Vector3.RIGHT * 7.5
	fish.weight = 5.0
	shoal.fish[1] = fish
	check(not _attract(shoal, p, Rods.FIRST) and _attract(shoal, p, "glass"), "the host draws a splitting fish from further away with Prism glass")
	p.hook = WATER
	p.bobber = Vector3(WATER.x, 0.0, WATER.z)
	fish.species = 0
	fish.pos = p.hook + Vector3.RIGHT * 7.3
	fish.weight = 0.4
	fish.mode = Shoal.Mode.SWIM
	fish.peer = 0
	check(not _attract(shoal, p, Rods.FIRST) and _attract(shoal, p, "double"), "the second float reaches fish outside the first float's patch")
	shoal.fish = old_fish
	shoal.rng.randomize()
	shoal._waits.erase(p.id)
	Clock.now = clock
	p.line = Player.Line.NONE
	p._dress_rod()


func _attract(shoal: Shoal, p: Player, rod: String) -> bool:
	p.rod_id = rod
	shoal._hook_was[p.id] = p.hook.y
	shoal.rng.seed = 123
	for i in 20:
		shoal._waits[p.id] = 0.35
		shoal._lure(p)
		if shoal.fish[1].mode == Shoal.Mode.LURED:
			return true
	return false


func _layout() -> void:
	var page: Panels = main.hud.panels
	me().teleport(Scenery.SPAWN)
	me().hold("rod")
	await wait(0.3)
	me().angler.cancel()
	await tap("pick_piece")
	check(page.kind == "rod", "the hammer picker key opens rods in hand")
	if page.kind != "rod":
		page.open("rod")
	await wait(0.1)
	var grid: GridContainer = page.find_child("RodCards", true, false)
	var frame: Control = page.get_child(0).get_child(0)
	var spill := PackedStringArray()
	for card: Control in grid.get_children():
		for label: Label in card.find_children("*", "Label", true, false):
			if not card.get_global_rect().grow(1.0).encloses(label.get_global_rect()) or label.get_line_count() > label.get_visible_line_count():
				spill.append(label.text)
	check(frame.size == Panels.SIZE and grid.get_child_count() == Rods.LIST.size() and grid.size.x <= page._scroll.size.x and spill.is_empty(), "rod cards fit in 900 x 600 %s" % [spill])
	var some_owned := {Rods.FIRST: Save.rods[Rods.FIRST], Save.rod: Save.rods[Save.rod]}
	var all_owned := Save.rods
	Save.rods = some_owned
	page._show()
	await wait(0.1)
	grid = page.find_child("RodCards", true, false)
	spill.clear()
	for card: Control in grid.get_children():
		for label: Label in card.find_children("*", "Label", true, false):
			if not card.get_global_rect().grow(1.0).encloses(label.get_global_rect()):
				spill.append(label.text)
	check(spill.is_empty(), "locked rod requirements fit their cards %s" % [spill])
	Save.rods = all_owned
	var ways := Rods.LIST.keys().filter(func(id: String) -> bool: return Rods.how(id, true).is_empty() or Rods.how(id, false).is_empty() or id != Rods.FIRST and Rods.how(id, true) == Rods.how(id, false))
	check(ways.is_empty() and Rods.how("pocket", true) == "Caught 10 fish" and Rods.how("coral", true) == "Caught a Beadle", "every rod says how to get it, and how one got it %s" % [ways])
	check(Rods.numbers("pocket").contains("Reel 94% (124% with little fish)"), "and the pocket rod is fast with little fish only: %s" % Rods.numbers("pocket"))
	check(Panels.whole_sentences("One. " + "Two and more ".repeat(20) + ". Three", 850.0) == "One" and Panels.whole_sentences("Short. And whole", 850.0) == "Short. And whole", "what doesn't fit at the foot of a window goes as a whole sentence")
	Save.pack["daisy"] = 1
	page._show()
	await wait(0.05)
	_button(page, "Charms and paint").pressed.emit()
	await wait(0.1)
	frame = page.get_child(0).get_child(0)
	check(frame.size == Panels.SIZE and page._scroll.get_child(0).size.x <= page._scroll.size.x, "charms and paint fit the same frame")
	page.close()


func _button(root: Node, title: String) -> Button:
	for button: Button in root.find_children("*", "Button", true, false):
		if button.text == title:
			return button
	return null


func _label(root: Node, title: String) -> Label:
	for label: Label in root.find_children("*", "Label", true, false):
		if label.text == title:
			return label
	return null


func _coop(role: String, port: int, legacy: bool) -> void:
	var hosting := role == "host"
	Save.money = 1000
	Save.buy_rod("bamboo")
	Save.buy_rod("double")
	var local_rod := "bamboo" if hosting else "double"
	var remote_rod := "double" if hosting else "bamboo"
	Save.equip_rod(local_rod)
	Save.charms = ["charm_shell"]
	Save.rod_paint = ["poppy", ""]
	if hosting:
		check(Net.host({"port": port}) == "", "rod host starts")
	else:
		await wait(1.5)
		check(Net.join("127.0.0.1:%d" % port) == "", "rod guest connects")
	var joined := await until(func() -> bool: return world.players.size() == 2, 12.0)
	check(joined, "both players join")
	if not joined:
		return
	var other: Player = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
	if legacy:
		check(await until(func() -> bool: return other._rod.rod_id == Rods.FIRST, 3.0), "0.4.1 peer appears with Old faithful")
		await wait(3.0)
		return
	check(await until(func() -> bool: return other._rod.rod_id == remote_rod and other._rod._charms.size() == 1 and other._rod._look.paint[0] == "poppy", 5.0), "remote %s, paint and charm appear" % remote_rod)
	Save.equip_rod(remote_rod)
	check(await until(func() -> bool: return other._rod.rod_id == local_rod and other._rod._charms.is_empty(), 5.0), "remote rod changes with its own style during play")
	await wait(0.6)
