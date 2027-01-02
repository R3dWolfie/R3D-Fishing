extends "res://tests/base.gd"
## Ideas, old saves and sprinklers. Optional host and guest roles test the same purchase over ENet.

const PORT := 24615
var messages: Array[String] = []
var _attempted := false


func _ready() -> void:
	await start()
	b = world.base
	world.idea_message.connect(func(line: String) -> void: messages.append(line))
	for arg in OS.get_cmdline_user_args():
		if arg == "--role=host":
			await _host()
			finish()
			return
		if arg == "--role=guest":
			await _guest()
			finish()
			return
	Settings.put("show_all", true)               # what shows up when is the deeds suite's
	Save.tools = ["rod", "hammer"]
	Save.money = 500
	Net.play_solo()
	world.lurker.set_physics_process(false)
	_locked()
	_also()
	await _menus()
	_buy()
	_rules_open()
	await _sprinkler()
	await _old_world()
	Net.leave()
	await get_tree().process_frame
	finish()


func _locked() -> void:
	check(Ideas.has("") and Ideas.LIST.keys().all(func(id: String) -> bool: return not Ideas.has(id)), "basic pieces and pack placements are open, every paid idea starts locked")
	var taken := {}
	var bad: Array = []
	for id: String in Ideas.LIST:
		var at := "%s %s" % [Ideas.LIST[id].branch, Ideas.LIST[id].card]
		if taken.has(at) or Ideas.LIST[id].card.x > 3 or Ideas.LIST[id].card.x < 0:       # the window is four cards wide and only goes down
			bad.append(id)
		taken[at] = true
	check(bad.is_empty(), "every idea has a card of its own that can be seen and bought %s" % [bad])
	check(Ideas.for_piece("floor") == "" and Ideas.for_piece("pot") == "" and Ideas.for_recipe("can") == "", "basics and pack placements have no idea requirement")
	var cell := Vector3i(0, 0, -14)
	check(b.why_not("window", cell, 0) == "Idea: Windows, $15", "why_not names the idea and price")
	b.said.connect(func(line: String) -> void: messages.append(line))
	b._request_build.rpc_id(1, "window", cell, 0, Vector3.ZERO, 0.0, {"glass": 1}, {})
	check(b.pieces.is_empty() and Save.count("glass") == 1 and messages.has("Idea: Windows, $15"), "host refuses the locked piece and refunds materials")
	var breather := recipe("workbench", "rebreather")
	check(b.craft(breather) == "Idea: Rebreather, $260", "workbench refuses a locked recipe")
	b._request_craft.rpc_id(1, {"rebreather": 1}, {"copper": 2}, {})
	check(not Save.tools.has("rebreather") and Save.count("copper") == 2, "host refuses a locked recipe using chest stock")
	b._request_craft.rpc_id(1, {"copper_axe": 1}, {"copper": 2}, {})
	check(not Save.tools.has("copper_axe") and recipe("workbench", "copper_axe") < 0 and not Ideas.LIST.has("flippers") and Ideas.for_recipe("big_pack") == "", "axes, flippers and packs are only sold under Gear")


## Whoever buys one learns first what else it takes.
func _also() -> void:
	for id: String in [ElectricData.IDEA, "lively_lights", "easy_evenings"]:
		if Ideas.LIST.has(id):
			check(Ideas.also_text(id) == "Also takes circuit boards (Electronics) and sparks (Wind power)", "%s: %s" % [Ideas.LIST[id].name, Ideas.also_text(id)])
	check(["windows", "first_sparks", "saw", "sprinkler", "printing", "cnc", "wind"].all(func(id: String) -> bool: return Ideas.also(id).is_empty()), "nothing of the kind where everything needed comes before it")
	# Every material of every piece either lies about, or is made by something one has, or the card says who makes it.
	var silent := PackedStringArray()
	for id: String in Ideas.LIST:
		var chain := [id]
		while Ideas.needs(chain[-1]):
			chain.append(Ideas.needs(chain[-1]))
		for p: String in Ideas.LIST[id].get("pieces", []):
			if Pieces.cost_of(p, 0).has("circuit") and not "electronics" in chain and not Ideas.also_text(id).contains("Electronics"):
				silent.append(id)
			if str(Pieces.LIST[p].get("about", "")).contains("Needs sparks") and not ["first_sparks", "wind", "sun_sparks"].any(func(one: String) -> bool: return one in chain) and not Ideas.also_text(id).contains("sparks"):
				silent.append(id)
	check(silent.is_empty(), "no idea keeps quiet about it %s" % [silent])
	Ideas.bought = {"wind": true}
	var half := Ideas.also_text(ElectricData.IDEA)
	Ideas.bought = {"wind": true, "electronics": true}
	check(half == "Also takes circuit boards (Electronics)" and Ideas.also_text(ElectricData.IDEA).is_empty(), "what one has isn't mentioned")
	Ideas.bought = {}


func _buy() -> void:
	check(world.buy_idea("windows") == "Buy these at the shop" and Save.money == 500, "can only buy at the shop")
	_shop_pose()
	check(world.buy_idea("pods") == "Buy Windows first" and Save.money == 500, "ideas need their parent first")
	check(world.buy_idea("windows") == "" and Ideas.has("windows") and Save.money == 485, "buying Windows costs $15")
	check(messages.has("%s had an idea: Windows" % Save.player_name), "the purchase is announced")
	if Controls.block():
		check(Save.count("piece:window") == 1, "and the first window is in the pack (%s)" % Save.pack)
	else:
		check(Save.count("glass") == 2 and Save.count("plank") == 2, "and what the first one costs comes along (%s)" % Save.pack)
	check(world.buy_idea("pods") == "" and Ideas.has("pods") and Save.money == 425, "Windows opens the way to Rooms under water")
	# The host has already accepted the first request by the time the stale one arrives.
	Save.money -= 60
	world._idea_payments["pods"] = 60
	world._request_idea.rpc_id(1, "pods")
	check(Ideas.bought.size() == 2 and Save.money == 425 and messages.has("That idea is already open"), "a second request for the same idea gets its money back")
	check(world.buy_idea("flowers") == "" and world.buy_idea("sprinkler") == "" and Ideas.has("sprinkler"), "Flower garden opens the way to Sprinkler")


## Nobody pays for an idea and goes home with nothing.
func _along() -> void:
	var bad: Array = []
	for id: String in Ideas.LIST:
		var along := Ideas.comes_along(id)
		if along.is_empty() or not along.keys().all(func(item: String) -> bool: return Items.LIST.has(item) or Items.is_gear(item)):
			bad.append([id, along])
	check(bad.is_empty(), "every idea brings its first thing along %s" % [bad])


func _rules_open() -> void:
	for rule: String in ["free_ideas", "free_building"]:
		Net.set_rule(rule, true)
		check(Ideas.LIST.keys().all(func(id: String) -> bool: return Ideas.has(id)), "%s opens every idea" % rule)
		Net.set_rule(rule, false)
	check(not Ideas.has("cnc"), "turning the rules off keeps only bought ideas")


func _menus() -> void:
	var panels: Panels = main.hud.panels
	panels.tab = "Work"
	panels.open("build")
	await _fits(panels, "build with locked pieces")
	var wind := _button_with(panels, "Idea: Wind power, $110")
	check(wind != null, "the locked wind piece stays visible")
	if wind != null:
		wind.pressed.emit()
	check(panels.kind == "ideas" and panels._idea_focus == "wind", "the locked piece opens its card")
	await _fits(panels, "ideas away from the shop")
	var shop_hint := panels.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "Buy these at the shop")
	check(shop_hint and panels._info.text.contains("Wind turbine"), "selected card shows where to buy and what opens")
	var cut := PackedStringArray()
	var fits := func(words: String) -> void:
		panels._info.text = words
		panels._fit_info()
		if panels._info.get_theme_font("font").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, panels._info.get_theme_font_size("font_size")).x > panels._info.size.x:
			cut.append(words)
	for key: String in Ideas.LIST:
		panels._idea_hint(key)
		var line := panels._info.text
		fits.call(line)
		var need := Ideas.needs(key)
		if not Ideas.has(need) and not Ideas.has(key) and not line.ends_with("Needs " + Ideas.LIST[need].name):
			cut.append(line)
	for kind: String in Pieces.LIST:
		fits.call(str(Pieces.LIST[kind].get("about", "")))
	for item: String in Items.LIST:
		fits.call(Panels.describe(item))
	check(cut.is_empty(), "every idea, piece and thing says all it has to say on one line: %s" % ["\n".join(cut)])
	check(_card_of(panels, "wind") != null and _card_of(panels, "cnc") != null, "a grey piece opens the whole row it belongs to")
	panels.open_idea()
	await wait(0.05)
	var shown := Ideas.LIST.keys().filter(func(key: String) -> bool: return _card_of(panels, key) != null)
	check(shown.size() <= Ideas.BRANCHES.size() + 3 and Ideas.FIRST.values().all(func(key: String) -> bool: return key in shown) and "cafe" in shown, "someone new sees the first card of each row and the restaurant (%s)" % [shown])
	Ideas.bought["windows"] = true
	panels.open_idea()
	await wait(0.05)
	var home := Ideas.LIST.keys().filter(func(key: String) -> bool: return Ideas.LIST[key].branch == "Home")
	check(home.all(func(key: String) -> bool: return _card_of(panels, key) != null) and _card_of(panels, "cnc") == null, "one thing bought opens its row and no other")
	Ideas.bought.erase("windows")
	Ideas.bought["cafe"] = true
	panels.open_idea()
	await wait(0.05)
	check(["delivery_boat", "upstairs", "lighthouse"].all(func(key: String) -> bool: return _card_of(panels, key) != null), "with a restaurant the big plans are all there to save up for")
	Ideas.bought.erase("cafe")
	for branch: String in Ideas.BRANCHES:
		check(Ideas.LIST.has(Ideas.FIRST[branch]) and Ideas.LIST[Ideas.FIRST[branch]].branch == branch, "the first card of %s is in it" % branch)
	panels.open("workbench")
	await _fits(panels, "workbench with locked recipes")
	var axe := _button_with(panels, "Idea: Rebreather, $260")
	for one: Button in panels.find_children("*", "Button", true, false):
		if one.get_meta("makes", "") == "rebreather":            # pictures there, its price on the line below
			axe = one
	check(axe != null, "a locked recipe stays visible")
	if axe != null:
		axe.pressed.emit()
	check(panels.kind == "ideas" and panels._idea_focus == "rebreather", "the locked recipe opens its card")
	panels.close()
	_shop_pose()
	panels.open("shop")
	await wait(0.15)
	var button: Button
	for candidate: Button in panels.find_children("*", "Button", true, false):
		if candidate.text == "Ideas":
			button = candidate
	check(button != null, "the shop has an Ideas button")
	if button != null:
		button.pressed.emit()
	await _fits(panels, "ideas at the shop")
	check(_button_with(panels, "$15") != null and panels._ideas_shop, "idea prices show at the shop")
	var gear := _plain_button(panels, "Gear")
	check(gear != null, "the Ideas window has a Gear tab")
	if gear != null:
		gear.pressed.emit()
		await wait(0.05)
		check(_plain_button(panels, "$80") != null, "Tackle shows the first line price")
		_plain_button(panels, "Diving").pressed.emit()
		await wait(0.05)
		check(_plain_button(panels, "$100") != null, "Diving shows the first tank price")
	panels.close()
	me().teleport(Scenery.SPAWN)


func _fits(panels: Panels, page: String) -> void:
	await wait(0.15)
	var frame: Control = panels.get_child(0).get_child(0)
	var spills := PackedStringArray()
	for card: Button in panels.find_children("*", "Button", true, false):
		for inner: Label in card.find_children("*", "Label", true, false):
			if not card.get_global_rect().grow(1).encloses(inner.get_global_rect()):
				spills.append(inner.text)
			elif inner.text.length() > 0 and inner.get_theme_font("font").get_string_size(inner.text, HORIZONTAL_ALIGNMENT_LEFT, -1, inner.get_theme_font_size("font_size")).x > inner.size.x + 1:
				spills.append(inner.text)
	check(frame.size == Panels.SIZE and spills.is_empty(), "%s is %s with no spill %s" % [page, frame.size, spills])


static func _card_of(panels: Panels, key: String) -> Button:
	for button: Button in panels.find_children("*", "Button", true, false):
		if button.get_meta("idea", "") == key:
			return button
	return null


static func _plain_button(panels: Panels, title: String) -> Button:
	for button: Button in panels.find_children("*", "Button", true, false):
		if button.text == title:
			return button
	return null


static func _button_with(panels: Panels, title: String) -> Button:
	for button: Button in panels.find_children("*", "Button", true, false):
		for label: Label in button.find_children("*", "Label", true, false):
			if label.text == title:
				return button
	return null


func _sprinkler() -> void:
	b.set_physics_process(false)
	me().teleport(Vector3(0, 1.4, -46.5))
	stock({"plank": 25, "rope": 2, "gear": 1, "copper": 2})
	var sprinkler := await stand("sprinkler", Vector3(0, 1.3, -48))
	var planter := await stand("planter", Vector3(0, 1.3, -50))
	var other := await stand("planter", Vector3(0, 1.3, -52))
	var far := await stand("planter", Vector3(0, 1.3, -54))
	var barrel := await stand("barrel", Vector3(0, 1.3, -46))
	check(sprinkler != null and planter != null and other != null and far != null and barrel != null, "sprinkler, planters and barrel build")
	if sprinkler == null or planter == null or other == null or far == null or barrel == null:
		return
	check(Save.count("copper") == 0 and Save.count("gear") == 0, "the sprinkler uses its building materials")
	for bed: Base.Piece in [planter, other, far]:
		bed.data.plots[0] = Garden.plant("potato")
		bed.data.moisture = 0.0
	me().hands._use_planter(planter, false)
	check(me().hands.prompt.contains("thirsty"), "a dry planter describes the plant")
	barrel.data.water = 0
	b._run(0.5, false)
	check(planter.data.moisture == 0.0, "an empty barrel can't water")
	barrel.data.water = 3
	var near := barrel.pos
	barrel.pos = sprinkler.pos + Vector3(0, 0, -9.1)
	b._run(0.5, false)
	check(planter.data.moisture == 0.0, "a barrel beyond 9 m can't water")
	barrel.pos = near
	b._run(0.5, false)
	check(absf(planter.data.moisture - Garden.AUTO_WATER) < 0.01 and absf(other.data.moisture - Garden.AUTO_WATER) < 0.01 and far.data.moisture < Garden.AUTO_LOW and barrel.data.water == 1, "sprinkler waters each planter within 4.5 m and uses one charge each (%.3f, %.3f, %.3f, %d)" % [planter.data.moisture, other.data.moisture, far.data.moisture, barrel.data.water])
	b._run(0.5, false)
	check(barrel.data.water == 1, "already watered planters use no more charges")


func _old_world() -> void:
	Net.leave()
	Net.play_solo()
	await wait(0.15)
	check(Ideas.has("windows") and Ideas.has("pods") and Ideas.has("sprinkler") and not Ideas.has("cnc"), "bought ideas survive a restart")
	Net.leave()
	Save.world_slot = 2
	_write_old_world()
	Save.tools = ["rod", "copper_pick", "rebreather", "big_pack"]
	var money := Save.money
	Net.play_solo()
	await wait(0.15)
	check(b.pieces.size() == 1 and Ideas.has("printing") and Ideas.has("electronics") and Ideas.has("wind") and Ideas.has("saw"), "old world's printer opens its full branch")
	check(Ideas.has("rebreather") and Save.gear_level("pick") == 1 and Save.gear_level("pack") == 2 and Save.money == money, "old gear opens its ideas without a charge and still counts")
	check(not Ideas.has("cnc") and not Ideas.has("windows"), "new things in the old world still need ideas")
	Net.leave()
	Save.tools = ["rod"]
	Net.play_solo()
	await wait(0.15)
	check(Ideas.has("printing") and Ideas.has("rebreather"), "migrated ideas stay open after saving")


func _write_old_world() -> void:
	var file := FileAccess.open(World.world_path(Save.world_slot), FileAccess.WRITE)
	var pieces := [[1, "printer", Vector3i.ZERO, 0, Vector3(0, 1.3, -48), 0.0, {}]]
	file.store_var({"version": World.SAVE_VERSION, "now": 100.0, "fish_ids": FishDB.ids(), "pieces": pieces, "gone": {}, "goal": world.goal.save_state()})
	file.close()


func _shop_pose() -> void:
	me().teleport(world.scenery.shop_spot + Vector3(0, 0.15, 0))
	me().swimming = false


func _host() -> void:
	Save.player_name = "Host"
	Save.tools = ["rod"]
	Save.money = 100
	_write_old_world()
	check(Net.host({"port": coop_port(PORT)}) == "", "host opens the ideas test")
	_shop_pose()
	check(await until(func() -> bool: return world.players.size() == 2 and Ideas.has("rebreather"), 15.0), "host opens ideas from gear in the guest's old pack")
	if world.players.size() != 2:
		return
	var guest: Player = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
	check(await until(func() -> bool: return world.at_shop(guest), 8.0), "both buyers are at the shop")
	_race_start.rpc_id(guest.id)
	check(world.buy_idea("windows") == "" and Save.money == 85, "host buys Windows once for $15")
	check(await until(func() -> bool: return world.players.size() == 1, 12.0), "guest finished checking the refund")
	check(Ideas.has("windows") and Ideas.bought.keys().count("windows") == 1, "world records one Windows purchase")


func _guest() -> void:
	Save.player_name = "Guest"
	Save.tools = ["rod", "rebreather"]
	Save.money = 100
	await wait(1.0)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest connects")
	check(await until(func() -> bool: return Net.active and me() != null and Ideas.has("rebreather"), 15.0), "guest gets the world's ideas on joining")
	if not Net.active:
		return
	check(Ideas.has("printing") and Ideas.has("electronics"), "guest sees the world's printer and what came before it")
	_shop_pose()
	check(await until(func() -> bool: return _attempted and messages.has("That idea is already open"), 12.0), "guest gets a reason for the duplicate purchase")
	check(Save.money == 100 and Ideas.has("windows") and messages.has("Host had an idea: Windows"), "guest is refunded and sees the idea and announcement")
	Net.leave()


@rpc("authority", "reliable")
func _race_start() -> void:
	_attempted = true
	check(not Ideas.has("windows") and world.buy_idea("windows") == "" and Save.money == 85, "guest also pays before seeing the host's purchase")
