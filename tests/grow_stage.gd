extends Bot
## tools/shots.sh /folder grow[:name,name]: what the compost bin, the beds and the scarecrow
## say when you look at them, with the words on screen, and the pack's line for food.

const SCENES := ["bin-empty", "bin-warming", "bin-ready", "bed-growing", "bed-compost", "bed-feather", "bed-cross", "bed-pumpkins", "scarecrow", "pack-carrot", "pack-meal", "new-dishes", "shop-seeds", "farm-stand"]
const MIDDLE := Vector3(0, 1.32, -51.6)
const BIN := Vector3(-1.25, 1.32, -52.75)
const CROW := Vector3(2.32, 1.32, -51.8)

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
	await start()
	Settings.now.pixels = 0
	Settings.now.fov = 62.0
	main._fit_pixels()
	get_window().content_scale_size = Vector2i(900, 600)
	Net.play_solo()
	Net.set_rule("free_building", true)
	Net.set_rule("free_ideas", true)
	await wait(0.2)
	world.lurker.set_physics_process(false)
	Save.tools = Items.HOTBAR.duplicate()
	Save.pack = {"carrot": 6, "compost": 2, "seed_carrot": 4, "weed": 3}
	Clock.now = _dry(Seasons.SUMMER, 0.3)
	Settings.now.tips = false
	Controls.clean = false
	for scene: String in SCENES:
		if only.is_empty() or scene in only.split(","):
			await call("_" + scene.replace("-", "_"))
	Net.leave()
	await get_tree().process_frame
	finish()


## A dry moment in this season and part of the day.
func _dry(season: int, part: float) -> float:
	for year in 8:
		for day in 7:
			var t := (year * 28 + season * 7 + day + part) * Clock.DAY
			if Weather.intensity(t) <= 0.01 and Weather.intensity(t + 60.0) <= 0.01 and day != Seasons.FESTIVAL_DAY - 1:
				return t
	return (season * 7 + 2 + part) * Clock.DAY


func _bed(crops: Array, grown: Array, rich: int, moisture := 0.58) -> Dictionary:
	var d := {}
	Garden.prepare(d)
	d.moisture = moisture
	d.rich = rich
	for i in Garden.PLACES:
		if i < crops.size() and not str(crops[i]).is_empty():
			var g: float = grown[i]
			d.plots[i] = Garden.plant(crops[i], 0, g, g * (0.9 if rich > 0 else 0.66))
			d.plots[i]["care_time"] = g
	return d


func _scene(bin: Dictionary, bed: Dictionary) -> void:
	world.base.load_state([
		[1, "planter", Vector3i.ZERO, 0, MIDDLE, 0.08, bed],
		[4, "compost_bin", Vector3i.ZERO, 0, BIN, 0.3, bin],
		[5, "scarecrow", Vector3i.ZERO, 0, CROW, -0.33, {}],
		[6, "floor", Vector3i(1, 0, -17), 0, Vector3.ZERO, 0.0, {}],
		[7, "floor", Vector3i(-1, 0, -17), 0, Vector3.ZERO, 0.0, {}],
	])
	world.base.set_physics_process(false)
	await wait(0.2)


func _look(stand: Vector3, at: Vector3, held := "") -> void:
	me().teleport(stand)
	await wait(0.15)
	if held.is_empty():
		Save.hotbar[8] = ""
		me().pick(8)
	elif Items.TOOLS.has(held):
		me().hold(held)
	else:
		me().hold_item(held)
	face(at)
	await wait(0.5)
	face(at)
	await wait(0.3)


func _bin_empty() -> void:
	await _scene({}, _bed([], [], 0))
	await _look(BIN + Vector3(0.9, 0.05, 1.3), BIN + Vector3(0, 0.75, 0))
	check(me().hands.prompt.contains("empty"), "an empty bin says so: " + me().hands.prompt.replace("\n", " / "))
	await _snap("bin-empty")


func _bin_warming() -> void:
	var bin := {"scraps": 5, "compost_left": 0.1, "compost_due": Clock.now + Clock.DAY * 0.1, "lid_at": Clock.now - 0.3}
	await _scene(bin, _bed([], [], 0))
	await _look(BIN + Vector3(0.9, 0.05, 1.3), BIN + Vector3(0, 0.75, 0), "carrot")
	world.base.pieces[4].data.lid_at = Clock.now - 0.35
	GardenLooks.dress(world.base, world.base.pieces[4])
	await wait(0.3)
	var says := me().hands.prompt
	check(says.contains("5 scraps in") and says.contains("3 compost") and says.contains("LMB  Add"), "a warming bin says what's in it and what comes out: " + says.replace("\n", " / "))
	await _snap("bin-warming")


func _bin_ready() -> void:
	await _scene({"compost_ready": 3}, _bed([], [], 0))
	await _look(BIN + Vector3(0.9, 0.05, 1.3), BIN + Vector3(0, 0.75, 0))
	var says := me().hands.prompt
	check(says.contains("3 compost ready") and says.contains("E  Take") and says.contains("rich earth"), "a ready bin says how much and where it goes: " + says.replace("\n", " / "))
	await _snap("bin-ready")


func _bed_growing() -> void:
	await _scene({}, _bed(["carrot", "carrot", "pea", "carrot", "potato", "tomato"], [0.62, 0.55, 0.4, 0.5, 0.7, 0.45], 0))
	await _look(MIDDLE + Vector3(0.2, 0.05, 1.45), Garden.at(world.base.pieces[1], 4))
	var says := me().hands.prompt
	check(says.contains("Ripe ") and says.contains("so far") and says.contains("Compost for three"), "a growing crop says when it's ripe and its stars: " + says.replace("\n", " / "))
	await _snap("bed-growing")


func _bed_compost() -> void:
	await _scene({}, _bed(["carrot", "carrot", "pea", "carrot", "potato", "tomato"], [0.62, 0.55, 0.4, 0.5, 0.7, 0.45], 0))
	await _look(MIDDLE + Vector3(0.2, 0.05, 1.45), Garden.at(world.base.pieces[1], 4), "compost")
	var says := me().hands.prompt
	check(says.contains("Add compost, rich for 4 harvests"), "holding compost says what it does: " + says.replace("\n", " / "))
	await _snap("bed-compost")


func _bed_feather() -> void:
	var bed := _bed(["", "carrot", "pea", "carrot", "", "tomato"], [0.0, 0.55, 0.4, 0.5, 0.0, 0.45], 2)
	bed.plots[4]["pecked"] = true
	bed.plots[0]["pecked"] = true
	await _scene({}, bed)
	await _look(MIDDLE + Vector3(0.2, 0.05, 1.45), Garden.at(world.base.pieces[1], 4))
	var says := me().hands.prompt
	check(says.contains("A gull took the seedling"), "an eaten seedling leaves a feather and a word: " + says.replace("\n", " / "))
	check(world.base.pieces[1].parts.get("garden_feathers", {}).size() == 2, "two feathers lie where the gull ate")
	await _snap("bed-feather")


func _bed_cross() -> void:
	await _scene({}, _bed(["daisy", "poppy", "", "tulip", "bluebell", "lavender"], [0.9, 0.85, 0.0, 0.8, 0.86, 0.7], 2))
	world.base.pieces[1].data.plots[2]["firm"] = true
	GardenLooks.dress(world.base, world.base.pieces[1])
	await _look(MIDDLE + Vector3(-0.3, 0.05, 1.45), Garden.at(world.base.pieces[1], 0))
	var says := me().hands.prompt
	check(says.contains("May cross with"), "a flower says it may cross with its neighbour: " + says.replace("\n", " / "))
	await _snap("bed-cross")


func _bed_pumpkins() -> void:
	var bed := _bed(["", "pumpkin", "pumpkin", "", "pumpkin", ""], [0.0, 1.0, 1.0, 0.0, 0.6, 0.0], 3)
	for i: int in [1, 2]:
		bed.plots[i].care = 1.0
		bed.plots[i]["care_time"] = 1.0
	await _scene({}, bed)
	await _look(MIDDLE + Vector3(0.5, 0.05, 1.3), Garden.at(world.base.pieces[1], 2))
	var says := me().hands.prompt
	check(says.contains("giant"), "two good pumpkins say they may grow giant: " + says.replace("\n", " / "))
	await _snap("bed-pumpkins")


func _scarecrow() -> void:
	await _scene({}, _bed(["carrot"], [0.3], 0))
	await _look(CROW + Vector3(-0.6, 0.05, 1.8), CROW + Vector3(0, 1.0, 0))
	var says := me().hands.prompt
	check(says.contains("keeping gulls off 1 bed"), "the scarecrow says what it guards: " + says)
	await _snap("scarecrow")


func _pack_carrot() -> void:
	Save.kitchen_learned = {"honey_carrots": true}
	var panels: Panels = main.hud.panels
	panels.open("pack")
	await wait(0.2)
	var line := Panels.describe("carrot")
	panels._tell(line)
	check(line.contains("Goes into") and line.contains("honey carrots"), "a carrot says what it goes into: " + line)
	check(UiKit.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x <= 856.0, "the carrot's line fits")
	await _snap("pack-carrot")
	panels.close()


func _pack_meal() -> void:
	Save.pack[Cookbook.meal("honey_carrots", 3)] = 1
	var panels: Panels = main.hud.panels
	panels.open("pack")
	await wait(0.2)
	var line := Panels.describe(Cookbook.meal("honey_carrots", 3))
	panels._tell(line)
	check(line.contains("Quick legs for"), "a meal says what it does: " + line)
	await _snap("pack-meal")
	panels.close()


func _new_dishes() -> void:
	var left := MIDDLE + Vector3(-1.0, 0, -0.2)
	var right := MIDDLE + Vector3(1.0, 0, -0.2)
	world.base.load_state([
		[1, "dinner_table", Vector3i.ZERO, 0, left, 0.0, {"plates": {0: Cookbook.meal("kale_soup", 3), 1: Cookbook.meal("kale_crisps", 3), 2: Cookbook.meal("honey_radishes", 3)}}],
		[2, "dinner_table", Vector3i.ZERO, 0, right, 0.0, {"plates": {0: Cookbook.meal("corn_fritters", 3), 1: Cookbook.meal("lemon_tea", 3), 3: Cookbook.meal("spring_greens", 3)}}],
		[6, "floor", Vector3i(1, 0, -17), 0, Vector3.ZERO, 0.0, {}],
		[7, "floor", Vector3i(-1, 0, -17), 0, Vector3.ZERO, 0.0, {}],
	])
	for id: int in [1, 2]:
		KitchenLooks.dress(world.base, world.base.pieces[id])
	await _look(MIDDLE + Vector3(0.0, 0.05, 1.25), MIDDLE + Vector3(0.0, 0.7, -0.35))
	await _snap("new-dishes")


func _farm_stand() -> void:
	var stand := FarmStand.fresh()
	stand.baskets = [{"item": "carrot", "n": 5, "owner": "x", "name": "Red", "price": 5}, {"item": Cookbook.meal("corn_fritters", 3), "n": 2, "owner": "x", "name": "Red", "price": 30}, {}]
	stand["next_sale"] = Clock.now + Clock.DAY * 0.08
	world.base.load_state([
		[1, FarmStand.KIND, Vector3i.ZERO, 0, MIDDLE, PI, stand],
		[6, "floor", Vector3i(1, 0, -17), 0, Vector3.ZERO, 0.0, {}],
		[7, "floor", Vector3i(-1, 0, -17), 0, Vector3.ZERO, 0.0, {}],
	])
	await _look(MIDDLE + Vector3(0.3, 0.05, 2.2), MIDDLE + Vector3(0, 0.9, 0))
	var says := me().hands.prompt
	check(says.contains("A buyer may come"), "the stand says when a buyer may come: " + says.replace("\n", " / "))
	await _snap("farm-stand")


func _shop_seeds() -> void:
	Save.money = 300
	var panels: Panels = main.hud.panels
	panels.open("shop")
	await wait(0.3)
	var frame: Control = panels.get_child(0).get_child(0)
	check(panels.get_viewport_rect().grow(1.0).encloses(frame.get_global_rect()), "the shop fits the window with notes on every seed bag")
	await _snap("shop-seeds")
	panels.close()


func _snap(name_: String) -> void:
	await wait(0.3)
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var at := folder.path_join(name_ + ".png")
	check(image.save_png(at) == OK, "picture %s" % name_)
