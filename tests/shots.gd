extends Bot
## Poses the game and saves pictures: tools/shots.sh /folder [only these names...]

var out := "/tmp"
var only := PackedStringArray()
var b: Base


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	seed(7)
	await start()
	b = world.base
	if not only.is_empty() and Array(only).all(func(title: String) -> bool: return title.begins_with("tackle_")):
		await preload("res://tests/tackle_shots.gd").new().run(self)
		finish()
		return
	if not only.is_empty() and Array(only).all(func(title: String) -> bool: return title.begins_with("ray_")):
		await preload("res://tests/ray_shots.gd").take(self, only)
		finish()
		return
	if not only.is_empty() and Array(only).all(func(title: String) -> bool: return title.begins_with("sparks_")):
		await preload("res://tests/spark_shots.gd").take(self, only)
		finish()
		return
	if not only.is_empty() and Array(only).all(func(title: String) -> bool: return title.begins_with("walnut_") or title.begins_with("acorn_")):
		await _walnut_shots()
		finish()
		return
	if wanted("menu"):
		Save.tally_most("caught", 10)
		await wait(0.5)
		await snap("menu")
	await _character_shots()
	if not only.is_empty() and Array(only).all(func(title: String) -> bool: return title == "menu" or title.begins_with("character_")):
		finish()
		return
	if wanted("menu_servers"):
		var menu: Menu = main.menu
		Save.servers = [{"address": "fish.example.com:9894", "name": "Hazel's Cove"}, {"address": "192.168.1.20", "name": "Red's Bay"}, {"address": "old.example.com", "name": "Old place"}]
		menu._lan = []
		menu._cards = {"lan": true, "fish.example.com:9894": {"name": "Hazel's Cove", "message": "Cozy building, be kind", "players": 7, "max": 40, "locked": false, "version": Net.VERSION, "day": 63, "ping": 41, "mods": ["Strawberry Bay", "Party Server"]}, "192.168.1.20": {"name": "Red's Bay", "message": "Friends only", "players": 2, "max": 8, "locked": true, "version": Net.VERSION, "day": 12, "ping": 3, "mods": []}, "old.example.com": {"error": "No answer"}}
		menu._servers()
		await wait(0.3)
		await snap("menu_servers")
		Mods.found = {"strawberry_bay": Mods.read("res://examples/mods/strawberry_bay"), "party_server": Mods.read("res://examples/mods/party_server")}
		Save.mods_on = ["strawberry_bay"]
		menu._mods()
		await wait(0.3)
		await snap("menu_mods")
		Save.mods_on = []
		menu._play_tab = "Singleplayer"
		menu._play()
		await wait(0.3)
		await snap("menu_play")
		menu._title()
	Save.log_book = {"0": {"count": 4, "best": 0.31}, "1": {"count": 2, "best": 1.4}, "3": {"count": 1, "best": 6.2}}
	Save.money = 64
	Save.tools = ["rod", "axe", "pick", "hammer", "can", "big_pack"]
	Save.pack = {"wood": 34, "plank": 52, "stone": 17, "fibre": 9, "rope": 4, "glass": 8, "copper": 6, "sand": 12, "potato": 7, "seed_tomato": 3, "eel_noodles": 2, "lantern_soup": 1, "coconut": 3}
	Net.play_solo()
	open_test_ideas()
	world.lurker._calm = 999.0
	if only.is_empty() or Array(only).any(func(title: String) -> bool: return title.begins_with("own_")):
		await _own_views()
		if not only.is_empty() and Array(only).all(func(title: String) -> bool: return title.begins_with("own_")):
			finish()
			return
	if only.is_empty() or Array(only).any(func(title: String) -> bool: return title.begins_with("wind_")):
		await _wind_views()
		if not only.is_empty() and Array(only).all(func(title: String) -> bool: return title.begins_with("wind_")):
			finish()
			return
	showcase()
	await wait(0.4)
	Save.line_level = 1
	# Above water
	await _friends()
	await view("base", Vector3(-9, 4.2, -62), Vector3(5, 2.6, -46), 0.12)
	await view("house", Vector3(1.0, 1.4, -34.5), Vector3(9, 2.6, -46), 0.2)
	await view("inside", Vector3(8.2, 1.35, -42.6), Vector3(11.5, 1.9, -38.4), 0.3, "axe")
	await view("upstairs", Vector3(12.9, 3.85, -38.0), Vector3(8.2, 4.5, -42.0), 0.6, "hammer")
	await view("farm", Vector3(5.0, 1.35, -50.6), Vector3(3.3, 0.8, -54.5), 0.3, "can")
	await view("dusk", Vector3(-9, 2.2, -56), Vector3(7, 3.0, -44), 0.655)
	await view("night", Vector3(-8, 3.2, -58), Vector3(6, 2.6, -44), 0.8)
	# Building
	if wanted("ghost"):
		me().hands.builder.choose("floor")
		await view("ghost", Vector3(13.2, 1.35, -50.5), Vector3(17.5, 0.8, -51.5), 0.2, "hammer", 0.8)
		me().hands.builder.choose("")
	# Under water
	await view("pods", Vector3(-9.5, -3.2, -59.5), Vector3(0.5, -2.8, -51.0), 0.3)
	await view("pod_inside", Vector3(1.0, -1.15, -53.6), Vector3(5.0, -1.2, -49.0), 0.3)
	await view("pool", Vector3(5.2, -1.15, -50.2), Vector3(6.3, -1.4, -54.4), 0.3)
	await _reef()
	# The map
	await view("kelp", Vector3(0, -5, 110), Vector3(12, -7, 140), 0.3)
	await view("coral", Vector3(135, -7, -20), Vector3(175, -16, -25), 0.3)
	await view("light_isle", Vector3(-232, 1.2, -42), Vector3(-289, 13, -30), 0.2)
	await view("pines", Vector3(-262, 4.5, -10), Vector3(-289, 12, -30), 0.4)
	me().lamp = true
	await view("ferry", Vector3(-122, -47, -232), Vector3(-150, -52, -262), 0.3)
	await view("smokers", Vector3(222, -88, -262), Vector3(250, -92, -290), 0.3)
	await view("well", Vector3(10, -80, -322), Vector3(10, -125, -395), 0.3)
	me().lamp = false
	if wanted("lit"):
		world.goal._apply([true, true, true, true], true)
		await view("lit", Vector3(-30, 3, -30), Vector3(-289, 20, -30), 0.82)
		world.goal._apply([true, false, false, false], false)
	if wanted("chat"):
		for line: Array in [[0, "", "Hazel came by"], [99, "Hazel", "omg the otter charm"], [1, "Red", "wait till you see the aquarium"], [99, "Hazel", "can i put the grumpfish in it"], [0, "", "Hazel landed a huge Butterbelly!"]]:
			Net.roster[99] = {"name": "Hazel", "color": 4, "look": {"charms": ["charm_heart"], "paint": ["lavender", "daisy"]}}
			Chat.heard.emit(line[0], line[1], line[2])
		world._sync_players()
		var friend: Player = world.players[99]
		friend.net_position = Vector3(-0.6, 1.3, -49.5)
		friend.global_position = friend.net_position
		friend.yaw = PI * 0.9
		friend.speak("can i put the grumpfish in it")
		await view("chat", Vector3(0.4, 1.35, -46.8), Vector3(-0.5, 2.3, -49.5), 0.25)
		Net.roster.erase(99)
		world._sync_players()
	await _workshop()
	await _caves()
	# Screens
	me().teleport(Vector3(7.5, 1.4, -44))
	Clock.now = Clock.DAY * 0.2
	for plan: Array in [["ui_pack", "pack", ""], ["ui_bench", "workbench", "workbench"], ["ui_kiln", "station", "kiln"], ["ui_chest", "chest", "chest"], ["ui_build", "build", ""], ["ui_planter", "planter", "planter"], ["ui_shop", "shop", ""], ["ui_goal", "goal", ""], ["ui_map", "map", ""], ["ui_paint", "paint", ""], ["ui_aquarium", "aquarium", "aquarium"], ["ui_rod", "rod", ""], ["ui_sand", "sand", ""], ["ui_printer", "station", "printer"], ["ui_build_shop", "build", ""], ["ui_log", "log", ""]]:
		if wanted(plan[0]):
			var id := 0
			for p: Base.Piece in b.pieces.values():
				if p.kind == plan[2]:
					id = p.id
			main.hud.panels.tab = "Work" if plan[0] == "ui_build_shop" else "Structure"
			main.hud.panels.open(plan[1], id)
			await wait(0.5)
			await snap(plan[0])
			main.hud.panels.close()
	for plan: Array in [["life_manta", "manta", 0, Vector3(3.2, 1.6, -4.2), Vector3(0, -0.2, 0)], ["life_under", "manta", 3, Vector3(1.0, -3.4, -3.6), Vector3.ZERO], ["life_turtle", "turtle", 0, Vector3(1.8, 0.8, -2.0), Vector3.ZERO], ["life_giant", "giant", 0, Vector3(6.0, 1.0, -8.0), Vector3.ZERO], ["life_whale", "whale", 0, Vector3(16.0, -2.0, -22.0), Vector3.ZERO]]:
		if not wanted(plan[0]):
			continue
		var list := world.sealife.beasts.filter(func(x: Sealife.Beast) -> bool: return x.kind == plan[1])
		var beast: Sealife.Beast = list[plan[2] % list.size()]
		Clock.now = Clock.DAY * 0.3
		me().hold("hammer")
		me().set_physics_process(false)
		# The clock runs while the picture is being made, so aim at where it will be.
		var pose := world.sealife.pose(beast, Clock.now + 0.5)
		me().teleport(pose * plan[3])
		face(pose * plan[4])
		await wait(0.45)
		await snap(plan[0])
	if wanted("life_ride"):
		me().hold("hammer")
		me().set_physics_process(true)
		Clock.now = Clock.DAY * 0.3
		me().teleport(world.sealife.seat(world.sealife.beasts[0]))
		me().hold_on(world.sealife.beasts[0])
		await wait(0.8)
		me().yaw = world.sealife.beasts[0].node.rotation.y + 0.15
		me().pitch = -0.32
		await wait(0.3)
		await snap("life_ride")
		me().let_go()
	me().set_physics_process(false)
	if wanted("life_jelly"):
		await view("life_jelly", Vector3(-8, -22, -100), Vector3(6, -20, -112), 0.3, "hammer")
	if wanted("life_swarm"):
		var sw := world.sealife._swarms[0]
		await view("life_swarm", sw.position + Vector3(4.5, 0.6, 4.5), sw.position, 0.3, "hammer")
	me().set_physics_process(true)
	await _companion_shots()
	if wanted("ui_ideas") or wanted("ui_build_locked"):
		Net.set_rule("free_ideas", false)
		world._set_ideas(["windows", "saw"])
		var panels: Panels = main.hud.panels
		if wanted("ui_ideas"):
			me().teleport(world.scenery.shop_spot + Vector3(0, 0.15, 0))
			face(world.scenery.shop_spot + Vector3(-1, 1.3, -1))
			panels.open_idea("wind")
			await wait(0.5)
			await snap("ui_ideas")
			panels.close()
		if wanted("ui_build_locked"):
			me().teleport(Vector3(7.5, 1.4, -44))
			face(Vector3(7, 2.0, -48))
			panels.tab = "Workshop"
			panels.open("build")
			await wait(0.5)
			await snap("ui_build_locked")
			panels.close()
	for plan: Array in [["alien_twain", "twain", 1.5, 0.3], ["alien_bloom", "nightbloom", 1.7, 0.82], ["alien_prismit", "prismit", 2.2, 0.3], ["alien_beadle", "beadle", 2.0, 0.82], ["alien_lampion", "lampion", 1.2, 0.82], ["alien_echo", "echo", 3.4, 0.3]]:
		if not wanted(plan[0]):
			continue
		var n := FishDB.ids().find(plan[1])
		var band: Vector2 = FishDB.get_species(n).depth
		var spot := Vector3(0, -lerpf(band.x, band.y, 0.3), -105) if band.x < 60 else Vector3(10, -85, -380)
		me().hold("hammer")
		me().set_physics_process(false)
		world.shoal.set_physics_process(false)
		Clock.now = Clock.DAY * plan[3]
		var i := 0
		for f: Shoal.Fish in world.shoal.fish.values():
			if f.species == n and i < 3:
				f.pos = spot + Vector3([0.0, 2.6, -2.4][i], [0.0, 0.7, 0.5][i], [0.0, -2.2, -1.6][i]) * maxf(1.0, plan[2] * 0.6)
				var v: FishView = world.shoal.views[f.id]
				v.position = f.pos
				v.target = f.pos
				v.basis = Basis.looking_at(Vector3(-0.8, 0.05, 0.55)).scaled(v.scale)
				i += 1
		me().swimming = true
		me().teleport(spot + Vector3(-0.6, -0.8, 1.0) * float(plan[2]))
		face(spot)
		await wait(1.2)
		await snap(plan[0])
	if wanted("site"):
		# Pictures for the download page, with nothing over them.
		Controls.clean = true
		main.hud.visible = false
		world.shoal.set_physics_process(false)
		me().hold("hammer")
		me().set_physics_process(false)
		Clock.now = Clock.DAY * 0.3
		var beast: Sealife.Beast = world.sealife.beasts[3]
		var pose := world.sealife.pose(beast, Clock.now + 0.6)
		me().teleport(pose * Vector3(3.4, 1.2, -5.2))
		face(pose * Vector3(0.6, -0.4, 0))
		await wait(0.55)
		await snap("site_manta")
		var n := FishDB.ids().find("nightbloom")
		Clock.now = Clock.DAY * 0.84
		var spot := Vector3(158, 0, 2)
		spot.y = world.terrain.height(spot.x, spot.z) + 2.6
		var i := 0
		for f: Shoal.Fish in world.shoal.fish.values():
			if f.species == n and i < 4:
				f.pos = spot + [Vector3.ZERO, Vector3(2.4, 0.9, -2.6), Vector3(-3.0, 0.5, -4.0), Vector3(4.6, 1.8, -6.0)][i]
				var v: FishView = world.shoal.views[f.id]
				v.position = f.pos
				v.target = f.pos
				v.basis = Basis.looking_at(Vector3(-0.35, -0.1, 1.0)).scaled(v.scale)
				i += 1
		me().swimming = true
		me().teleport(spot + Vector3(-0.8, -1.2, 2.9))
		face(spot + Vector3(0.7, 0.2, 0))
		await wait(1.4)
		await snap("site_bloom")
		Clock.now = Clock.DAY * 0.3
		me().teleport(Vector3(-9.5, -3.2, -59.5))
		face(Vector3(0.5, -2.2, -51.0))
		await wait(1.0)
		await snap("site_build")
		Controls.clean = false
		main.hud.visible = true
	if wanted("alien_call"):
		# The same view before the light and while it passes.
		var from := Vector3(150, -9.5, 8)
		from.y = world.terrain.height(from.x, from.z) + 3.0
		for step in 3:
			Clock.now = Clock.DAY * 0.84 + step * 0.01
			me().set_physics_process(false)
			me().hold("hammer")
			me().teleport(from)
			face(from + Vector3(8, -2.0, -8))
			await wait(0.6)
			if step:
				world.sealife._called = -100.0
				world.sealife.call_out(from)
				await wait(0.55 * step)
			await snap("alien_call_%d" % step)
	me().set_physics_process(true)
	world.shoal.set_physics_process(true)
	for page: String in Settings.PAGES:
		var title := "set_" + page.to_lower()
		if wanted(title):
			Net.roster[99] = {"name": "Hazel", "color": 4, "look": {}}
			SettingsPage.page = page
			main.menu._settings()
			await wait(0.2)
			# Point at the row with the longest help.
			var longest := ""
			for row: Control in main.menu._root.find_children("*", "PanelContainer", true, false):
				if str(row.get_meta("about", "")).length() > longest.length():
					longest = row.get_meta("about")
			main.menu._root.find_children("*", "SettingsPage", true, false)[0]._help(longest)
			await wait(0.2)
			await snap(title)
			Net.roster.erase(99)
			main.menu.close()
	if wanted("set_credits"):
		SettingsPage.page = "Game"
		main.menu._settings()
		await wait(0.2)
		main.menu._root.find_children("*", "SettingsPage", true, false)[0]._credits()
		await wait(0.3)
		await snap("set_credits")
		main.menu.close()
	if wanted("set_pause"):
		main.menu.open_pause()
		await wait(0.4)
		await snap("set_pause")
		main.menu.close()
	if wanted("set_easy"):
		# Everything that makes the screen easier to read, at once.
		for pair: Array in [["plates", true], ["clear_colours", true], ["crosshair", 3], ["captions", true], ["show_fps", true], ["ui_size", 1.15]]:
			Settings.put(pair[0], pair[1])
		Controls.bind("interact", 0, "H")
		Sfx.captioned.emit("a fish bites")
		await view("set_easy", Vector3(8.2, 1.35, -42.6), Vector3(11.5, 1.6, -38.4), 0.3, "axe")
		Settings.reset("Comfort")
		Settings.reset("Controls")
	finish()


func _character_shots() -> void:
	var shots := {"animal": "character_animal", "body": "character_body", "features": "character_face", "hair": "character_hair", "hat": "character_hats", "top": "character_tops", "feet": "character_feet"}
	if not shots.values().any(func(title: String) -> bool: return wanted(title)):
		return
	Save.money = 64
	Save.tally_most("caught", 10)
	Save.tally_up("caught:nightbloom", 2)
	Save.tally_up("days", 3)
	Save.tally_most("depth", 42)
	var menu: Menu = main.menu
	var me_now := Wardrobe.of_animal("cat")
	me_now.merge({"eyes": 2, "hair": "bob", "hair_color": 19, "eye_style": "sparkly", "wear": {"top": ["tshirt", 9], "bottom": ["shorts", 13], "neck": ["scarf", 10]}}, true)
	Save.set_look(me_now)
	menu._character()
	var page: CharacterPage = menu._root.find_children("*", "CharacterPage", true, false)[0]
	for tab: String in shots:
		if not wanted(shots[tab]):
			continue
		page.select_tab(tab)
		if tab == "top":
			page._pick("hoodie")
		elif tab == "feet":
			page._pick("rain_boots")
		page._still = 60.0
		await wait(0.3)
		for i in 200:
			if page.portraits._queue.is_empty():
				break
			await wait(0.1)
		await wait(0.2)
		await snap(shots[tab])
	menu._title()


func _reef() -> void:
	await view("reef_shallow", Vector3(32, -2.85, 49), Vector3(40, -6.2, 41), 0.30)
	await _reef_arch("reef_arch", Vector2(80, 52), Vector2(-1.5, 10.5), 3.4)
	await view("reef_steps", Vector3(156, -9.5, -5), Vector3(165, -16.0, -14), 0.30)
	me().lamp = true
	await _reef_arch("reef_deep", Vector2(-18, -417), Vector2(1.2, 8.4), 2.9)
	me().lamp = false
	await _reef_arch("reef_moss", Vector2(57, 93), Vector2(-3.3, -6.8), 2.3)


func _reef_arch(title: String, site: Vector2, offset: Vector2, above_floor: float) -> void:
	if not wanted(title):
		return
	var closest: Reef.Arch = world.reef.arches[0]
	for arch: Reef.Arch in world.reef.arches:
		var p := Vector2(arch.at.origin.x, arch.at.origin.z)
		var q := Vector2(closest.at.origin.x, closest.at.origin.z)
		if p.distance_squared_to(site) < q.distance_squared_to(site):
			closest = arch
	var from := closest.at * Vector3(offset.x, 0, offset.y)
	from.y = maxf(closest.floor, world.terrain.height(from.x, from.z)) + above_floor - Player.EYE
	var to := closest.at.origin
	to.y = closest.floor + 2.5
	await view(title, from, to, 0.30)


func _hall(title: String) -> Dictionary:
	for h: Dictionary in world.caves.halls:
		if h.name == title:
			return h
	return {}


## A small base in the first cave: a floor, a farm and rooms cut into the rock.
func _cave_base() -> void:
	for x in [2, 3, 4]:
		for z in [1, 2, 3]:
			if b.why_not("floor", Vector3i(x, 0, z), 0) == "":
				add("floor", Vector3i(x, 0, z))
	for n in 3:
		add("dug", Vector3i(0 - n, 0, 3))
	add("dug", Vector3i(-1, 0, 4))
	add("dug", Vector3i(-1, 0, 2))
	stand("campfire", Vector3(9.0, 1.3, 6.0))
	stand("workbench", Vector3(7.0, 1.3, 8.5), PI / 2)
	stand("lamp", Vector3(5.25, 1.3, 5.0), 0.0, {"on": true})
	stand("lamp", Vector3(12.5, 1.3, 9.5), 0.0, {"on": true})
	stand("crystal_lamp", Vector3(-3.0, 1.3, 9.0))
	stand("planter", Vector3(-6.0, 1.3, 8.25), 0.0, {"crop": "tomato", "grown": 1.0, "water": 100.0})
	stand("planter", Vector3(-6.0, 1.3, 9.75), 0.0, {"crop": "potato", "grown": 0.8, "water": 100.0})
	stand("planter", Vector3(-3.0, 1.3, 12.75), 0.0, {"crop": "glowcap", "grown": 1.0})
	stand("chest", Vector3(-3.0, 1.3, 5.25), 0.0, {"items": {}})


## A workshop and a garden on a deck of their own, west of the pier.
func _workshop() -> void:
	if not only.is_empty() and not Array(only).any(func(n: String) -> bool: return n.begins_with("shop") or n in ["ui_printer", "ui_aquarium"]):
		return
	for x in range(-7, -1):
		for z in range(-17, -12):
			add("floor", Vector3i(x, 0, z))
	for x in range(-7, -3):
		add("wall" if x % 2 else "window", Vector3i(x, 0, -17), 3)
		for z in [-17, -16]:
			add("roof", Vector3i(x, 1, z))
	for z in [-17, -16]:
		add("window", Vector3i(-7, 0, z), 2)
		add("wall", Vector3i(-4, 0, z), 0)
	for x in range(-7, -1):
		add("fence", Vector3i(x, 0, -13), 1)
	add("arch", Vector3i(-2, 0, -15), 0)
	stand("printer", Vector3(-19.5, 1.3, -51.5), 0.0, {"queue": [recipe("printer", "tugboat")], "left": 4.5})
	stand("winder", Vector3(-21.5, 1.3, -49.5), PI / 2, {"queue": [recipe("winder", "filament")], "left": 5.0})
	stand("cnc", Vector3(-16.75, 1.3, -51.25), 0.0, {"queue": [recipe("cnc", "chair")], "left": 5.0})
	stand("lathe", Vector3(-12.5, 1.3, -51.75), 0.0, {"queue": [recipe("lathe", "candle")], "left": 5.0})
	stand("parts_shelf", Vector3(-14.5, 1.3, -52.0), 0.0, {"items": {}})
	stand("solder_bench", Vector3(-11.0, 1.3, -48.75), -PI / 2)
	stand("sewing", Vector3(-19.0, 1.3, -47.5), PI)
	stand("work_light", Vector3(-21.75, 1.3, -52.0), 0.6, {"on": true})
	stand("turbine", Vector3(-7.0, 1.3, -51.5))
	for at: Array in [["flower_bed", Vector3(-18.5, 1.3, -38.75)], ["flower_bed", Vector3(-14.5, 1.3, -38.75)], ["bench", Vector3(-16.5, 1.3, -41.0)], ["rug", Vector3(-10.0, 1.3, -41.5)], ["table", Vector3(-10.0, 1.3, -41.5)], ["rocking_chair", Vector3(-12.0, 1.3, -41.5)], ["sign", Vector3(-7.0, 1.3, -45.75)], ["bunting", Vector3(-10.5, 1.3, -44.25)]]:
		stand(at[0], at[1], PI if at[0] in ["flower_bed"] else (PI / 2 if at[0] == "rocking_chair" else 0.0), {"text": "Red's workshop"} if at[0] == "sign" else {})
	stand("pot", Vector3(-9.6, 2.08, -41.4), 0.0, {"flower": "tulip"})
	stand("moon_lamp", Vector3(-10.4, 2.08, -41.6), 0.0, {"on": true})
	stand("figurine", Vector3(-10.0, 2.08, -41.2), 0.0, {"species": 2})
	stand("plush", Vector3(-9.9, 2.08, -41.8), 0.4)
	stand("aquarium", Vector3(-19.5, 1.3, -44.0), PI / 2, {"shape": 3, "w": 3.2, "h": 1.3, "d": 1.2, "sand": 1, "plants": [0, 1, 2, 3, 4, 0, 5, 1], "decor": [0, 1, 3, 6], "fish": [{"species": 0, "weight": 0.4}, {"species": 0, "weight": 0.3}, {"species": 1, "weight": 1.4}, {"species": 1, "weight": 2.0}, {"species": 3, "weight": 6.0}]})
	stand("aquarium", Vector3(-14.5, 1.3, -44.5), 0.0, {"shape": 4, "w": 0.9, "h": 0.8, "d": 0.9, "sand": 2, "plants": [0, 5], "decor": [5], "fish": [{"species": 1, "weight": 0.8}]})
	stand("sunfurnace", Vector3(-5.5, 1.3, -41.5), 0.0, {"queue": [recipe("sunfurnace", "glass")], "left": 5.0})
	stand("trophy", Vector3(-13.5, 1.3, -49.7), 0.0, {"species": 2, "weight": 6.4, "who": "Red"})
	var bits := {}
	for x in range(-4, 5):
		for z in range(-4, 5):
			if absi(x) == 4 and absi(z) == 4:
				for y in 4:
					bits[Vector3i(x, y, z)] = 1
				bits[Vector3i(x, 4, z)] = 2
			elif absi(x) == 4 or absi(z) == 4:
				bits[Vector3i(x, 0, z)] = 5 if (x == 0 and z == 4) else 0
				bits[Vector3i(x, 1, z)] = 3
			elif absi(x) <= 1 and absi(z) <= 1:
				for y in 3:
					bits[Vector3i(x, y, z)] = 8 if y == 1 and (x == 0) != (z == 0) else 0
				bits[Vector3i(x, 3, z)] = 3 if (x != 0 or z != 0) else 1
	bits[Vector3i(0, 4, 0)] = 1
	bits[Vector3i(0, 5, 0)] = 2
	bits[Vector3i(-1, 4, -1)] = 11
	bits[Vector3i(1, 4, 1)] = 11
	bits[Vector3i(2, 0, 3)] = 9
	bits[Vector3i(5, 1, 2)] = Cute.bit(9, 0, false, 2)
	bits[Vector3i(3, 1, 5)] = Cute.bit(10, 0, false, 4)
	bits[Vector3i(-2, 1, 5)] = 9 + 64
	bits[Vector3i(6, 0, 4)] = 9
	bits[Vector3i(5, 0, 6)] = 10
	bits[Vector3i(-3, 2, 4)] = Cute.bit(4, 3, true)
	# A little pyramid of stairs, corners joined, and an inner one.
	for x in range(-1, 2):
		for z in range(6, 9):
			if Vector2i(x, z) != Vector2i(0, 7):
				bits[Vector3i(x, 0, z)] = Cute.bit(4, 0 if z == 8 else (2 if z == 6 else (3 if x == -1 else 1)))
	bits[Vector3i(0, 0, 7)] = 0
	bits[Vector3i(0, 1, 7)] = 11
	bits[Vector3i(-2, 0, 3)] = 10
	bits[Vector3i(0, 0, 3)] = 4 + 64
	var beach := Vector3.ZERO
	for a in 200:
		var p := Vector3(cos(a * 0.11) * 32.5, 0, sin(a * 0.11) * 32.5)
		p.y = world.terrain.height(p.x, p.z)
		if p.y > 0.7 and p.y < 1.2 and world.terrain.slope(p.x, p.z) < 0.4 and absf(p.x) > 7.0 and not world.terrain.is_cut(p.x, p.z) and not world.harvest.covers(p, 2.0):
			beach = p
			break
	stand("castle", beach, 0.5, {"bits": bits})
	Save.charms = ["charm_star", "charm_otter", "charm_berry"]
	Save.rod_paint = ["tulip", "daisy"]
	me()._dress_rod()
	for p: Base.Piece in b.pieces.values():
		if p.kind == "bench":
			p.data["paint"] = 4
		elif p.kind == "wall" and p.cell.x < 0:
			p.data["paint"] = 2
		elif p.kind == "table":
			p.data["paint"] = 0
		else:
			continue
		b._dress(p)
	await wait(0.3)
	await view("shop_inside", Vector3(-15.5, 1.35, -47.2), Vector3(-16.6, 1.9, -52.0), 0.2, "brush")
	await view("shop_printer", Vector3(-19.2, 1.0, -49.9), Vector3(-19.5, 2.1, -51.7), 0.2, "pick")
	await view("shop_aquarium", Vector3(-16.4, 1.35, -43.3), Vector3(-19.8, 2.2, -44.2), 0.2, "pick")
	await view("shop_castle", beach - Vector3(beach.x, 0, beach.z).normalized() * 3.2 + Vector3(0, 0.5, 0), beach + Vector3(0, 0.6, 0), 0.25, "axe")
	if wanted("boat"):
		var at := Vector3(15, world.terrain.height(15, -29), -29)
		await view("boat", at + Vector3(3.6, 1.0, -4.4), at + Vector3(0, 0.5, 0), 0.2, "bucket")
		await view("boat_in", at + Vector3(-2.2, 1.9, 2.6), at + Vector3(0.3, 0.3, -0.4), 0.2, "bucket")
		await view("boat_low", at + Vector3(-1.2, 0.1, -5.0), at + Vector3(0, 0.8, 0), 0.75, "bucket")
		for i in world.harvest.spots.size():
			if world.harvest.kinds[i] == "driftwood" and world.terrain.slope(world.harvest.spots[i].x, world.harvest.spots[i].z) > 0.28:
				var d: Vector3 = world.harvest.spots[i]
				await view("driftwood", d + Vector3(1.6, 0.6, 1.6), d, 0.2, "bucket")
				break
	if wanted("castle_close"):
		var by := Transform3D(Basis(Vector3.UP, 0.5), beach)
		var tall := func(x: float, z: float) -> Vector3:
			var at: Vector3 = by * Vector3(x, 0, z)
			at.y = world.terrain.height(at.x, at.z) - 0.35
			return at
		await view("castle_close", tall.call(1.6, 4.0), by * Vector3(0.5, 0.2, 1.5), 0.25, "bucket")
		await view("castle_stairs", tall.call(-0.9, 3.6), by * Vector3(0.0, 0.1, 2.0), 0.25, "bucket")
	await view("shop_rod", Vector3(-5.2, 1.35, -44.5), Vector3(-5.5, 1.7, -41.0), 0.25, "rod", 1.0)
	await view("shop_garden", Vector3(-6.2, 1.5, -37.9), Vector3(-13.5, 1.9, -42.5), 0.62, "brush")
	await view("shop_out", Vector3(-25, 4.5, -36), Vector3(-13, 2.0, -47), 0.2)
	await view("shop_meadow", Vector3(14, world.terrain.height(14, -8) + 0.1, -8), Vector3(2, 7, 4), 0.2)
	world.lurker.head = Vector3(4, -27, -82)
	world.lurker.net_head = world.lurker.head
	world.lurker.heading = Vector3(-0.8, 0.05, 0.6).normalized()
	world.lurker.mode = Lurker.Mode.VISIT
	world.lurker._timer = 99.0
	world.lurker.set_physics_process(false)
	await view("shop_friend", Vector3(0, -28.5, -75.5), Vector3(2.4, -27.2, -80.5), 0.2, "pick", 1.6)


func _companion_shots() -> void:
	if not (wanted("companion_ride") or wanted("companion_side") or wanted("ui_companion")):
		return
	var at := Vector3(39, -13, -88)
	Clock.now = Clock.DAY * 0.25
	Settings.now.places = false
	me().teleport(at)
	me().swimming = true
	me().oxygen = Save.tank_seconds()
	me().hold("hammer")
	Save.companion = Companion.tidy({"kind": "manta", "name": "Kite", "body": 3, "lights": 1})
	me().set_companion(Save.companion, at - Vector3.UP * Companion.DROP, Vector3.FORWARD)
	me().mount()
	me().yaw = 0.0
	me().pitch = -0.66
	await wait(0.3)
	if wanted("companion_ride"):
		await snap("companion_ride")
	if wanted("companion_side"):
		var friend := me().companion
		var rider := Critter.new()
		rider.riding = true
		rider.position = Vector3(0, Companion.DROP, 0.15)
		friend.add_child(rider)
		var cam := Camera3D.new()
		cam.fov = 55.0
		world.add_child(cam)
		cam.position = friend.global_position + Vector3(5.8, 2.7, -4.1)
		cam.look_at(friend.global_position + Vector3(0, 0.25, 0.25))
		cam.make_current()
		Controls.clean = true
		await wait(0.45)
		await snap("companion_side")
		Controls.clean = false
		me().camera.make_current()
		cam.queue_free()
		rider.queue_free()
	if wanted("ui_companion"):
		var panels: Panels = main.hud.panels
		panels.open("companion")
		await wait(0.4)
		await snap("ui_companion")
		panels.close()
	Save.companion = {}
	world.share_companion()


func recipe(at: String, gives: String) -> int:
	for i in Items.RECIPES.size():
		if Items.RECIPES[i].at == at and Items.RECIPES[i].gives == gives:
			return i
	return 0


func _caves() -> void:
	if not only.is_empty() and not Array(only).any(func(n: String) -> bool: return n.begins_with("cave")):
		return
	_cave_base()
	await wait(0.3)
	await view("cave_mouth", Vector3(1.5, 2.2, -29), Vector3(4.6, 3.4, -18), 0.2)
	await view("cave_hollow", Vector3(8.3, 1.4, -1.5), Vector3(9, 2.2, 12), 0.2, "axe")
	me().lamp = true
	await view("cave_dug_door", Vector3(6.2, 1.35, 7.2), Vector3(0, 2.2, 9.2), 0.2, "pick")
	me().lamp = false
	await view("cave_dug_farm", Vector3(-1.0, 1.35, 9.9), Vector3(-6.5, 1.6, 8.6), 0.2, "can")
	await view("cave_mouth_out", Vector3(8, 1.4, -2), Vector3(4, 3.2, -20), 0.2)
	me().lamp = true
	var h: Dictionary = _hall("The Bell Room")
	await view("cave_bell_room", Vector3(h.at.x - 6, h.floor + 0.1, h.at.z + 4), Vector3(h.at.x + 4, h.floor + 0.6, h.at.z - 4), 0.2, "pick")
	var t: PackedVector3Array = world.caves.runs[world.caves.runs.size() - 2]
	await view("cave_tunnel", t[1] - Vector3(0, 1.2, 0), t[2], 0.2)
	h = _hall("First Breath")
	await view("cave_first_breath", Vector3(h.at.x - 8, h.floor + 0.1, h.at.z + 6), Vector3(h.at.x + 3, h.floor + 1.5, h.at.z - 4), 0.2, "pick")
	h = _hall("The Last Lamp")
	await view("cave_last_lamp", Vector3(h.at.x - 6, h.floor + 0.1, h.at.z + 5), Vector3(h.at.x + 4, h.floor + 1.2, h.at.z - 3), 0.2, "pick")
	me().lamp = false
	Save.halls = ["Smuggler's Hollow", "The Bell Room", "First Breath", "Halfway Down"]


func add(kind: String, c: Vector3i, dir := 0) -> void:
	var why := b.why_not(kind, c, dir)
	if why:
		print("showcase: %s at %v: %s" % [kind, c, why])
	else:
		b._add(b._next_id, kind, c, dir, Vector3.ZERO, 0.0, {}, false)


func stand(kind: String, at: Vector3, yaw := 0.0, data := {}) -> void:
	var why := b.why_not(kind, Vector3i.ZERO, 0, at, yaw)
	if why:
		print("showcase: %s at %v: %s" % [kind, at, why])
	else:
		b._add(b._next_id, kind, Vector3i.ZERO, 0, at, yaw, data, false)


func showcase() -> void:
	for x in range(1, 5):
		for z in range(-18, -12):
			add("floor", Vector3i(x, 0, z))
	# House: 2 x 2, two storeys, at the back.
	for x in [3, 4]:
		for z in [-14, -13]:
			add("floor", Vector3i(x, 1, z)) if not (x == 4 and z == -14) else null
	add("stairs", Vector3i(4, 0, -14), 2)
	for l in [0, 1]:
		for x in [3, 4]:
			add("window" if x == 3 else "wall", Vector3i(x, l, -14), 3)
			add("window" if l == 1 else "wall", Vector3i(x, l, -13), 1)
		for z in [-14, -13]:
			add("window" if z == -13 else "wall", Vector3i(4, l, z), 0)
			add("door" if l == 0 and z == -13 else ("window" if l == 1 else "wall"), Vector3i(3, l, z), 2)
	for x in [3, 4]:
		for z in [-14, -13]:
			add("roof", Vector3i(x, 2, z))
	for z in range(-18, -14):
		add("rail", Vector3i(4, 0, z), 0)
	for x in range(2, 5):
		add("rail", Vector3i(x, 0, -18), 3)
	# Pods under the deck, with a way down and a pool.
	add("hatch", Vector3i(-1, 0, -18), 0)
	for x in [-1, 0, 1]:
		add("pod", Vector3i(x, -1, -18))
	add("pod", Vector3i(1, -1, -17))
	add("pod", Vector3i(2, -1, -18))
	add("pod", Vector3i(2, -1, -17))
	add("hatch", Vector3i(2, -1, -18), 0)
	stand("workbench", Vector3(9.5, 1.3, -37.9), PI)
	stand("chest", Vector3(12.75, 1.3, -38.75), -PI / 2, {"items": {"wood": 40, "plank": 12, "copper_ore": 8, "rope": 3, "pumpkin": 2}})
	stand("lamp", Vector3(8.0, 1.3, -42.75), 0.0, {"on": true})
	stand("table", Vector3(10.25, 3.8, -38.75))
	stand("bed", Vector3(12.5, 3.8, -39.0), 0.0, {"who": "Red"})
	stand("tank", Vector3(8.25, 3.8, -42.75), 0.0, {"species": 2, "weight": 5.0})
	stand("lamp", Vector3(2.0, 1.3, -45.75), 0.0, {"on": true})
	stand("lamp", Vector3(12.75, 1.3, -54.5), 0.0, {"on": true})
	stand("campfire", Vector3(5.0, 1.3, -47.5), 0.0, {"queue": [recipe("campfire", "grilled_fish")], "left": 4.0})
	stand("kiln", Vector3(12.0, 1.3, -47.0), -PI / 2, {"queue": [recipe("kiln", "copper"), recipe("kiln", "copper")], "left": 5.0, "out": {"copper": 3}})
	stand("sawbench", Vector3(9.0, 1.3, -47.0), 0.0, {"queue": [recipe("sawbench", "plank"), recipe("sawbench", "plank")], "left": 3.0})
	stand("planter", Vector3(3.0, 1.3, -54.0), 0.0, {"crop": "tomato", "grown": 1.0, "water": 100.0})
	stand("planter", Vector3(5.5, 1.3, -54.0), 0.0, {"crop": "pumpkin", "grown": 1.0, "water": 100.0})
	stand("planter", Vector3(3.0, 1.3, -52.25), 0.0, {"crop": "potato", "grown": 0.5, "water": 0.0})
	stand("planter", Vector3(5.5, 1.3, -52.25), 0.0, {"crop": "flax", "grown": 0.8, "water": 100.0})
	stand("barrel", Vector3(7.5, 1.3, -54.25), 0.0, {"water": 9})
	stand("stool", Vector3(6.0, 1.3, -49.0))


## A few friends on the beach.
func _friends() -> void:
	if not wanted("friends"):
		return
	var middle := Vector3(-6, 0, -27)
	var looks := [
		["cat", {"eyes": 2, "eye_style": "sparkly", "wear": {"top": ["big_hoodie", 9], "bottom": ["pleated_skirt", 6], "feet": ["long_socks", 9], "hat": ["big_bow", 27]}}],
		["fox", {"eyes": 3, "wear": {"top": ["short_sweater", 16], "bottom": ["plaid_skirt", 17], "feet": ["long_socks", 6], "neck": ["heart_choker", 6]}}],
		["dragon", {"eyes": 10, "body": "rounder", "wear": {"neck": ["bandana", 1], "hat": ["straw_hat", 10]}}],
		["sheep", {"wear": {"top": ["raincoat", 10], "feet": ["rain_boots", 1]}}],
		["otter", {"eyes": 13, "body": "ball", "wear": {"hat": ["bucket_hat", 3], "neck": ["scarf", 1]}}],
		["human", {"hair": "twin", "hair_color": 27, "eyes": 2, "eye_style": "big", "wear": {"top": ["overalls", 13], "bottom": ["shorts", 13]}}],
	]
	var crew: Array[Critter] = []
	for i in looks.size():
		var c := Critter.new()
		var look := Wardrobe.of_animal(looks[i][0])
		look.merge(looks[i][1], true)
		c.look = look
		world.add_child(c)
		var at := middle + Vector3((i - 2.5) * 1.25, 0, 0.5 * absf(i - 2.5))
		at.y = world.terrain.height(at.x, at.z)
		c.global_position = at
		c.rotation.y = PI + 0.12 * (i - 2.5)
		crew.append(c)
	var eye := middle + Vector3(0.4, 0, 5.0)
	eye.y = world.terrain.height(eye.x, eye.z) + 0.1
	Controls.clean = true
	me().hold("axe")
	await view("friends", eye, middle + Vector3(0, world.terrain.height(middle.x, middle.z) + 0.8, 0), 0.28)
	Controls.clean = false
	for c in crew:
		c.queue_free()


func _walnut_shots() -> void:
	Net.play_solo()
	Net.set_rule("free_building", true)
	world.lurker.set_physics_process(false)
	Save.tools = ["rod", "hammer", "can"]
	Save.pack = {"daisy": 4, "poppy": 2, "tulip": 3, "sunflower": 2, "bluebell": 4, "lavender": 3}
	Controls.clean = true
	Settings.now.fov = 66.0
	await wait(0.2)
	var yard: Shipyard = world.shipyard
	var at := Vector3(12, -0.04, -69)
	var ship := yard._new_ship(1, at, 0.0)
	ship.title = "Little Pip"
	ship.look_finished()
	for pose: Array in [
		["walnut_bow", Vector3(1.9, 0.11, -3.06)],
		["walnut_port", Vector3(-3.55, 0.14, -0.44)],
		["walnut_stern", Vector3(-1.0, 0.27, 3.43)],
		["walnut_starboard", Vector3(3.35, 0.30, 0.69)],
		["walnut_waterline", Vector3(3.28, -0.68, -2.66)],
	]:
		await view(pose[0], at + pose[1], at + Vector3.UP * 0.37, 0.21, "rod", 0.25)
	await view("walnut_inside", at + Ship.SEATS[0] + Vector3(0, 0.025, 0.08), at + Vector3(-0.16, 0.52, -1.54), 0.23, "rod", 0.30)
	if wanted("walnut_driver") or wanted("walnut_lap"):
		Controls.clean = false
		me().teleport(at + Vector3(1.0, 0.6, 0.0))
		yard.order(ship.id, "board")
		me().set_physics_process(true)
		for pose: Array in [["walnut_driver", -0.15], ["walnut_lap", -1.1]]:
			await wait(0.3)
			me().pitch = pose[1]
			await wait(0.4)
			await snap(pose[0])
		yard.order(ship.id, "leave")
		Controls.clean = true
	if wanted("walnut_crew"):
		var crew: Array[Critter] = []
		for i in 2:
			var c := Critter.new()
			var look := Wardrobe.of_animal(["cat", "dog"][i])
			look.merge([{"eyes": 2, "eye_style": "sparkly", "wear": {"top": ["striped_shirt", 13], "hat": ["straw_hat", 10]}}, {"wear": {"top": ["raincoat", 10]}}][i], true)
			c.look = look
			c.sitting = true
			world.add_child(c)
			c.global_transform = ship.seat_pose(i, true).translated(Vector3.UP * Ship.CUSHION).scaled_local(Vector3.ONE * Ship.SNUG)
			crew.append(c)
		await wait(0.6)
		await view("walnut_crew", at + Vector3(1.9, 0.5, -3.0), at + Vector3.UP * 0.6, 0.28, "rod", 0.25)
		for c in crew:
			c.queue_free()
	if wanted("walnut_dive"):
		at = Vector3(39, -4.40, 44)
		yard._snap(ship, at, -0.35)
		ship.lamp = true
		ship.bright = true
		ship.diving = true
		ship.look_finished()
		await view("walnut_dive", at + Vector3(2.95, -0.41, -2.82), at + Vector3(0, 0.28, -0.5), 0.646, "rod", 0.30)
	if wanted("walnut_boathouse") or wanted("walnut_dock_ui"):
		b._add(501, ShipDock.HOUSE, Vector3i(1, 0, -18), 2, Vector3.ZERO, 0, {}, false)
		var dock: Base.Piece = yard.dock_piece(501)
		yard._snap(ship, ShipDock.held_at(dock), yard._yaw_of(dock))
		yard._hold(ship, dock)
		ship.lamp = false
		ship.look_finished()
		at = dock.at()
		await view("walnut_boathouse", at + Vector3(5.2, 0.53, 2.85), at + Vector3(0, 1.15, 0), 0.55, "rod", 0.30)
		if wanted("walnut_dock_ui"):
			main.hud.panels.open("dock", dock.id)
			await wait(0.3)
			await snap("walnut_dock_ui")
			main.hud.panels.close()
	if wanted("walnut_pool") or wanted("walnut_pool_below"):
		var cell := Vector3i(4, -2, -22)
		b._add(502, "pod", cell, 0, Vector3.ZERO, 0, {}, false)
		b._add(503, "pod", cell + Vector3i.RIGHT, 0, Vector3.ZERO, 0, {}, false)
		b._add(504, ShipDock.POOL, cell, 0, Vector3.ZERO, 0, {}, false)
		var dock: Base.Piece = yard.dock_piece(504)
		yard._empty_cradle(ship)
		yard._snap(ship, ShipDock.held_at(dock), yard._yaw_of(dock))
		yard._hold(ship, dock)
		ship.lamp = false
		ship.look_finished()
		at = dock.at()
		await view("walnut_pool", at + Vector3(3.95, 0.38, 0.88), at + Vector3(0, 0.43, -0.04), 0.25, "rod", 0.30)
		await view("walnut_pool_below", at + Vector3(3.0, -3.77, -1.95), at + Vector3(0, -0.50, 0), 0.25, "rod", 0.30)
	if only.is_empty() or Array(only).any(func(title: String) -> bool: return title.begins_with("acorn_")):
		await _acorn_shots()


func _acorn_shots() -> void:
	var yard: Shipyard = world.shipyard
	for ship: Ship in yard.ships.values():
		ship.visible = false
	var at := Vector3(14, 0.0, -71)
	var boat := yard._new_ship(40, at, 0.0, Ship.ACORN)
	boat.title = "Hazel"
	boat.look_finished()
	Controls.clean = true
	for pose: Array in [
		["acorn_bow", Vector3(2.6, 0.9, -4.0), 1.1],
		["acorn_side", Vector3(-5.0, 0.6, 0.2), 1.2],
		["acorn_sail_side", Vector3(-3.4, 1.2, -0.6), 2.2],
		["acorn_sail_front", Vector3(1.6, 1.0, -4.4), 2.2],
		["acorn_sail_back", Vector3(0.9, 0.9, 1.9), 2.3],
		["acorn_stern", Vector3(1.5, 0.8, 4.4), 1.0],
		["acorn_above", Vector3(2.2, 3.1, 2.6), 0.3],
		["acorn_below", Vector3(3.3, -2.6, 2.2), 0.3],
	]:
		await view(pose[0], at + pose[1], at + Vector3.UP * pose[2], 0.21, "rod", 0.25)
	if wanted("acorn_crew"):
		var crew: Array[Critter] = []
		for i in 4:
			var c := Critter.new()
			c.look = Wardrobe.of_animal(["cat", "fox", "sheep", "rabbit"][i])
			c.sitting = true
			world.add_child(c)
			c.global_transform = boat.seat_pose(i, true)
			crew.append(c)
		await wait(0.6)
		await view("acorn_crew", at + Vector3(3.3, 1.1, -3.5), at + Vector3.UP * 1.1, 0.28, "rod", 0.25)
		for c in crew:
			c.queue_free()
	if wanted("acorn_afoot"):
		var crew: Array[Critter] = []
		for pose: Array in [["fox", Vector3(0.22, 0.42, 0.06), 1.3, ""], ["sheep", Vector3(-0.1, 0.11, -0.72), 3.6, ""], ["cat", Vector3(0, 0.08, 0.98), 0.0, "sit"]]:
			var c := Critter.new()
			c.look = Wardrobe.of_animal(pose[0])
			c.sitting = pose[3] == "sit"
			world.add_child(c)
			c.global_transform = Transform3D(Basis(Vector3.UP, pose[2]), boat.deck_pose(pose[1], true).origin)
			crew.append(c)
		await wait(0.6)
		await view("acorn_afoot", at + Vector3(3.5, 1.2, -2.6), at + Vector3.UP * 1.1, 0.28, "rod", 0.25)
		for c in crew:
			c.queue_free()
	if wanted("acorn_visit") or wanted("acorn_visit_pier"):
		var v := world.neighbours.visits
		Clock.now = Clock.DAY * 0.3
		me().teleport(at + Vector3(1.4, 0.6, 0.0))
		yard.order(boat.id, "board")
		me().set_physics_process(true)
		await wait(0.4)
		v.visit = {"who": "reed", "peer": 1, "phase": "beside", "ship": boat.id, "beside": boat.global_position, "thanked": {}, "turn": 1}
		v._stay("beside", NeighbourPose.still(at + Vector3(BoatVisits.BESIDE, 0, 0.2), NeighbourPose.AFLOAT, 0, Vector3(-1, 0, -0.55)), ["Permission to float next to you."])
		me().yaw = -PI * 0.5
		me().pitch = -0.12
		Controls.clean = false
		await wait(1.2)
		await snap("acorn_visit")
		Controls.clean = true
		yard.order(boat.id, "leave")
		await wait(0.3)
		v.visit.plan = NeighbourPose.still(Vector3(1.0, 1.3, -52.0), NeighbourPose.VISIT, 0, Vector3(-1, 0, 0.4))
		v.visit.plan.moored = Vector3(2.4, 0, -54.0)
		v.visit.phase = "ashore"
		v._publish()
		await view("acorn_visit_pier", Vector3(-1.1, 1.35, -49.2), Vector3(1.6, 1.4, -53.2), 0.3, "rod", 0.8)
		v.reset()
		Clock.now = Clock.DAY * 0.21
	if wanted("acorn_stand") or wanted("acorn_stand_down"):
		Controls.clean = false
		me().teleport(at + Vector3(1.4, 0.6, 0.0))
		yard.order(boat.id, "board")
		me().set_physics_process(true)
		me().hold("rod")
		await wait(0.4)
		me().deck.stand(Vector3(0.1, 0, 0.06))
		for pose: Array in [["acorn_stand", -0.28, 0.35], ["acorn_stand_down", -1.0, 0.0]]:
			me().pitch = pose[1]
			me().yaw = boat.rotation.y + pose[2]
			await wait(0.6)
			await snap(pose[0])
		yard.order(boat.id, "leave")
		await wait(0.3)
		Controls.clean = true
	if wanted("acorn_helm") or wanted("acorn_fish"):
		Controls.clean = false
		me().teleport(at + Vector3(1.4, 0.6, 0.0))
		yard.order(boat.id, "board")
		me().set_physics_process(true)
		me().hold("rod")
		for pose: Array in [["acorn_helm", -0.05, 0.0], ["acorn_lap", -1.1, 0.0], ["acorn_fish", -0.2, 1.4]]:
			await wait(0.3)
			me().pitch = pose[1]
			me().yaw = boat.rotation.y + pose[2]
			await wait(0.4)
			await snap(pose[0])
		yard.order(boat.id, "leave")
		await wait(0.3)
		Controls.clean = true
	if wanted("acorn_dock") or wanted("acorn_dock_ui") or wanted("acorn_tabs"):
		b._add(511, ShipDock.SLIP, Vector3i(1, 0, -18), 2, Vector3.ZERO, 0, {}, false)
		var dock: Base.Piece = yard.dock_piece(511)
		yard._snap(boat, ShipDock.held_at(dock), yard._yaw_of(dock))
		yard._hold(boat, dock)
		at = dock.at()
		await view("acorn_dock", at + Vector3(6.0, 1.3, 3.4), at + Vector3(0.6, 0.5, 0), 0.45, "rod", 0.30)
		await view("acorn_dock_near", at + Vector3(-2.4, 0.5, -2.2), at + Vector3(1.2, -0.6, 0.3), 0.45, "rod", 0.30)
		main.hud.panels.open("dock", dock.id)
		await wait(0.3)
		await snap("acorn_dock_ui")
		main.hud.panels.tab = "Docks"
		main.hud.panels.open("build")
		await wait(0.5)
		await snap("acorn_tabs")
		main.hud.panels.close()


func wanted(title: String) -> bool:
	return only.is_empty() or title in only


## Your own paws and belly.
func _own_views() -> void:
	var looks := {
		"cat": {"eyes": 2, "hair": "bob", "wear": {"top": ["tshirt", 9], "bottom": ["shorts", 13], "neck": ["scarf", 10]}},
		"wolf": {"body": "ball", "wear": {"top": ["hoodie", 4], "bottom": ["skirt", 6], "feet": ["long_socks", 9], "hands": ["arm_warmers", 9]}},
		"rhino": {"wear": {}},
	}
	Save.owned = Wardrobe.CLOTHES.keys()
	for animal: String in looks:
		var look := Wardrobe.of_animal(animal)
		look.merge(looks[animal], true)
		Save.set_look(look)
		Net.show_look()
		await wait(0.3)
		var beach := Vector3(-1.0, world.terrain.height(-1.0, -12.0) + 0.05, -12.0)
		await view("own_rod_" + animal, beach, beach + Vector3(0.5, 1.0, -8), 0.35)
		await view("own_down_" + animal, beach, beach + Vector3(0.0, 0.0, -0.62), 0.35)
		me()._critter.set_process(false)
		me()._critter._legs[0].rotation.x = 0.5
		await view("own_step_" + animal, beach, beach + Vector3(0.0, 0.0, -0.62), 0.35)
		me()._critter.set_process(true)
		if animal != "cat":
			continue
		await view("own_belly", beach, beach + Vector3(0.0, 0.0, -0.1), 0.35)
		for tool: String in ["axe", "pick", "hammer", "can", "brush", "bucket"]:
			if tool not in Save.tools:
				Save.tools.append(tool)
			await view("own_" + tool, beach, beach + Vector3(0.5, 1.0, -8), 0.35, tool)
		me().sitting = true
		await view("own_sit", beach, beach + Vector3(0.0, 0.2, -1.0), 0.35)
		me().sitting = false
		await view("own_swim", Vector3(32, -4.2, 49), Vector3(40, -6.2, 41), 0.35, "axe")
		me().line = Player.Line.FIGHT
		me().hook = beach + Vector3(1, -1, -12)
		me().tension = 0.6
		await view("own_fight", beach, beach + Vector3(0.5, 1.0, -8), 0.35)
		me().line = Player.Line.NONE


func _wind_views() -> void:
	# Freeze the clock and keep the nearest palm 20 m from the camera.
	world.clock.set_process(false)
	me().set_physics_process(false)
	me().teleport(Vector3(14.3, 1.2, -37.6))
	face(Vector3(14.27, 4.0, -17.66))
	var was := Controls.clean
	var sway: float = Settings.now.sway
	Controls.clean = true
	Settings.put("sway", 0.0)
	for pass_info: Array in [["wind_beach", 168.0], ["wind_gust", 173.0]]:
		for i in 4:
			var title := "%s_%d" % [pass_info[0], i]
			if wanted(title):
				Clock.now = pass_info[1] + i * 0.4
				await get_tree().process_frame
				await get_tree().process_frame
				await snap(title)
	await view("wind_boat", Vector3(-1.0, 1.35, -50.6), Vector3(-3.9, 0.2, -53.6), 0.15, "rod")
	await view("wind_boat_low", Vector3(-1.2, 1.35, -57.4), Vector3(-4.0, 0.4, -53.6), 0.5, "rod")
	if wanted("wind_pier"):
		Clock.now = 219.0
		me().teleport(Vector3(-10.2, 2.6, -64.0))
		face(Vector3(-0.65, 2.1, -56.7))
		await get_tree().process_frame
		await get_tree().process_frame
		await snap("wind_pier")
	Settings.put("sway", sway)
	Controls.clean = was
	world.clock.set_process(true)
	me().set_physics_process(true)


func view(title: String, from: Vector3, to: Vector3, time: float, tool := "rod", after := 0.6) -> void:
	if not wanted(title):
		return
	Clock.now = Clock.DAY * time
	me().hold(tool)
	me().set_physics_process(false)
	me().teleport(from)
	me().velocity = Vector3.ZERO
	me().swimming = b.is_wet(from + Vector3(0, 1.0, 0))
	me().under = b.is_wet(me().eye())
	me().depth = -me().eye().y
	me().oxygen = Save.tank_seconds() * 0.8
	me().set_meta("hold", true)
	face(to)
	if tool == "hammer":
		me().set_physics_process(true)
	await wait(after)
	await snap(title)
	me().set_physics_process(true)


func snap(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, title])
	print("took ", title)
