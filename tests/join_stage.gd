extends Bot
## tools/shots.sh /folder join[:name,name]: the windows and the lines on screen that changed when
## the parts were joined up, at 900 x 600, seen the way a player sees them.

const WINDOWS := ["ideas_row", "ideas_all", "ideas_low", "gear", "gear_dive", "gear_life", "hammer_power", "hammer_water", "hammer_garden", "pack", "pack_food", "bench", "rules", "lit"]
const LINES := ["compost", "compost_fish", "trap", "trap_deep", "keepsake", "tree", "tea", "rack", "hut", "den", "tank", "feeder", "pen", "still", "sprinkler", "sprinkler_sparks", "turbine", "sails", "wake", "back", "big_one", "ashore", "stand", "jar"]
const PAD := Vector3(0, 1.32, -51.0)

var folder := ""
var only := ""
var b: Base


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if folder.is_empty():
		finish()
		return
	seed(9)
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.tips = true
	Net.play_solo()
	await wait(0.3)
	b = world.base
	world.lurker.set_physics_process(false)
	Net.set_rule("rain", 0)
	Clock.now = Clock.DAY * 7.3
	Save.money = 640
	Save.tools = ["rod", "axe", "pick", "hammer", "can", "hoe"]
	Save.log_book = {"0": {"count": 1, "best": 0.4}}
	Save.tally = {"sold": 90.0}
	Save.food = 70.0
	Save.drink = 95.0
	await wait(4.0)
	main.hud.deeds.clear()
	main.hud.note("", 0.0)
	for scene: String in WINDOWS + LINES:
		if only.is_empty() or scene in only.split(","):
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


func _snap(name_: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var at := folder.path_join("%s.png" % name_)
	check(get_viewport().get_texture().get_image().save_png(at) == OK, "picture %s" % name_)
	print("PICTURE ", at)


# ------------------------------------------------------------------ windows

func _shop_pose() -> void:
	me().teleport(world.scenery.shop_spot + Vector3(0, 0.4, 0))
	face(world.scenery.shopkeeper.global_position + Vector3.UP * 1.2)
	await wait(0.3)


func _window(name_: String, down := 0) -> void:
	await wait(0.3)
	if down > 0 and is_instance_valid(main.hud.panels._scroll):
		main.hud.panels._scroll.scroll_vertical = down
		await wait(0.2)
	await _snap(name_)
	main.hud.panels.close()


func _ideas_row() -> void:
	await _shop_pose()
	Ideas.bought = {"flowers": true}
	main.hud.panels.open_idea()
	await _window("ideas_row")


func _ideas_all() -> void:
	await _shop_pose()
	for branch: String in Ideas.FIRST:
		Ideas.bought[Ideas.FIRST[branch]] = true
	main.hud.panels.open_idea()
	await _window("ideas_all", 230)


func _ideas_low() -> void:
	await _shop_pose()
	for branch: String in Ideas.FIRST:
		Ideas.bought[Ideas.FIRST[branch]] = true
	main.hud.panels.open_idea()
	await _window("ideas_low", 2000)


func _gear_tab(group: String, name_: String) -> void:
	await _shop_pose()
	main.hud.panels.gear_group = group
	main.hud.panels.open_idea()
	main.hud.panels._ideas_tab = "Gear"
	main.hud.panels._show()
	await _window(name_)


func _gear() -> void:
	await _gear_tab("Tackle", "gear")


func _gear_dive() -> void:
	await _gear_tab("Diving", "gear_dive")


func _gear_life() -> void:
	await _gear_tab("Life", "gear_life")


func _hammer(tab: String, name_: String) -> void:
	Net.set_rule("free_ideas", true)
	me().teleport(PAD)
	main.hud.panels.tab = tab
	main.hud.panels.open("build")
	await wait(0.6)
	await _window(name_)
	Net.set_rule("free_ideas", false)


func _hammer_power() -> void:
	await _hammer("Power", "hammer_power")


func _hammer_water() -> void:
	await _hammer("Under water", "hammer_water")


func _hammer_garden() -> void:
	await _hammer("Garden", "hammer_garden")


func _pack() -> void:
	me().teleport(PAD)
	Save.pack = {"plank": 12, "fibre": 6, "fish_stew": 2, "tomato": 3, "wood": 9}
	main.hud.panels.open("pack")
	await _window("pack")


func _pack_food() -> void:
	me().teleport(PAD)
	Save.buffs = {"rested": 400.0}
	Save.pack = {"plank": 12, "fish_stew": 2, "tomato": 3}
	main.hud.panels.open("pack")
	await wait(0.2)
	main.hud.panels._tell(Panels.describe("fish_stew"))
	await _window("pack_food")
	Save.buffs = {}


func _bench() -> void:
	b.load_state([[1, "workbench", Vector3i.ZERO, 0, PAD, 0.0, {}]])
	me().teleport(PAD + Vector3(0, 0.1, 1.6))
	main.hud.panels.open("workbench", 1)
	await _window("bench")


func _rules() -> void:
	Controls.set_menu_open(true)
	main.menu._pause()
	main.menu._settings()
	await wait(0.2)
	for n: Node in main.menu.find_children("*", "Button", true, false):
		if n.text == "Rules":
			n.pressed.emit()
			break
	await wait(0.4)
	await _snap("rules")
	main.menu.visible = false
	Controls.set_menu_open(false)


func _lit() -> void:
	me().teleport(PAD)
	world.goal._apply([true, true, true, true], true)
	main.hud.panels.open("goal")
	await _window("lit")
	world.goal._apply([false, false, false, false], false)


# ------------------------------------------------------------------ what things say

## One piece on the pier, or on the sea floor, and somebody looking at it.
func _at(kind: String, data := {}, held := "rod", high := 0.6, from := Vector3(0.5, 0.05, 1.7), more: Array = []) -> void:
	b.load_state([[1, kind, Vector3i.ZERO, 0, PAD, 0.0, data]] + more)
	b.power.rebuild()
	b.power.step(1.0, Clock.now)
	me().teleport(PAD + from)
	await wait(0.2)
	if Items.LIST.has(held):
		me().hold_item(held)
	else:
		me().hold(held)
	face(PAD + Vector3.UP * high)
	await wait(0.6)


func _bag() -> void:
	Save.bag = [{"species": 0, "weight": 0.3, "value": 6}, {"species": 7, "weight": 1.4, "value": 17}]


func _compost() -> void:
	Save.pack = {"weed": 4}
	await _at("compost_bin", {"scraps": 1}, "weed")
	await _snap("compost")


func _compost_fish() -> void:
	_bag()
	await _at("compost_bin", {"scraps": 3, "compost_left": 0.4})
	await _snap("compost_fish")


## A flat bit of open sea floor about that deep, off the pier.
func _floor_at(depth: float) -> Vector3:
	var best := Vector3(0, -900, 0)
	for x in range(-120, 121, 3):
		for z in range(-130, -48, 3):
			var at := Vector3(x, 0, z)
			at.y = world.terrain.height(x, z)
			if absf(at.y + depth) < absf(best.y + depth) and world.terrain.slope(x, z) < 0.35:
				best = at
	return best


func _down(kind: String, at: Vector3, data := {}, high := 0.5) -> void:
	b.load_state([[1, kind, Vector3i.ZERO, 0, at, 0.0, data]])
	me().set_physics_process(false)
	me().global_position = at + Vector3(0.6, 0.0, 2.2)
	me().swimming = true
	await wait(0.1)
	face(at + Vector3.UP * high)
	await wait(0.6)


func _trap() -> void:
	await _down("trap", _floor_at(9.0), {"fish": [], "next": 200.0})
	await _snap("trap")
	me().set_physics_process(true)


func _trap_deep() -> void:
	await _down("trap", _floor_at(44.0), {"fish": [], "next": 200.0})
	await _snap("trap_deep")
	me().set_physics_process(true)


func _keepsake() -> void:
	Save.pack = {"tomato": 2, "sea_glass_rose": 1}
	await _at("keepsake_shelf", {"keep": ["", "poppy", "", "", "", ""]}, "tomato", 0.84, Vector3(-0.1, 0.05, 1.5))
	await _snap("keepsake")


func _tree() -> void:
	Save.pack = {"poppy": 2, "honey_biscuit": 1}
	var hung: Array = []
	hung.resize(WinterTree.spots().size())
	hung.fill("")
	hung[0] = "daisy"
	b.load_state([[1, WinterTree.KIND, Vector3i.ZERO, 0, PAD, 0.0, {"hung": hung}]])
	me().teleport(PAD + Vector3(0.1, 0.05, 1.7))
	me().hold_item("poppy")
	await wait(0.3)
	face(PAD + WinterTree.spots()[0])
	await wait(0.6)
	await _snap("tree")


func _tea() -> void:
	Save.pack = {"kettle_mint": 2}
	await _at(CosyCorner.TEA, {"cups": 3, "leaf": "lavender"}, "kettle_mint", 0.6, Vector3(0.2, 0.05, 1.5))
	await _snap("tea")


func _rack() -> void:
	_bag()
	await _at("drying_rack", {"fish": [[0, 0.3, 0.5]]}, "rod", 1.2)
	await _snap("rack")


func _hut() -> void:
	_bag()
	await _at("bait_hut", {"bait": 200.0}, "rod", 1.0, Vector3(0.6, 0.05, 2.0))
	await _snap("hut")


func _den() -> void:
	_bag()
	b.load_state([[1, "otter_den", Vector3i.ZERO, 0, PAD, 0.0, AnimalHome.fresh("otter_den")]])
	me().teleport(PAD + Vector3(1.0, 0.05, 2.3))
	me().hold("rod")
	await wait(0.3)
	face(PAD + Vector3.UP * 0.4)
	await wait(0.6)
	await _snap("den")


func _tank() -> void:
	_bag()
	await _at("tank", {"species": -1}, "rod", 0.8)
	await _snap("tank")


func _feeder() -> void:
	Save.pack = {"weed": 3}
	await _down("fish_feeder", _floor_at(8.0), {"food": 0.3}, 1.2)
	await _snap("feeder")
	me().set_physics_process(true)


func _pen() -> void:
	_bag()
	await _down("fish_pen", _floor_at(8.0), {"fish": [], "fed": 0, "out": {}}, 0.9)
	me().global_position += Vector3(0, 0, 0.8)
	await wait(0.4)
	await _snap("pen")
	me().set_physics_process(true)


func _still() -> void:
	await _at("sun_still", {"brine": 6.0, "water": 3, "salt": 2}, "rod", 0.4, Vector3(0.3, 0.05, 1.5))
	await _snap("still")


func _beds() -> Array:
	var bed := {"plots": [], "moisture": 0.6, "rich": 0}
	for i in 6:
		bed.plots.append(Garden.plant("tomato", 0, 0.7, 0.7))
	return [[2, "planter", Vector3i.ZERO, 0, PAD + Vector3(-2.4, 0, -0.6), 0.0, bed], [3, "barrel", Vector3i.ZERO, 0, PAD + Vector3(1.4, 0, -0.9), 0.0, {"water": 14}]]


func _sprinkler() -> void:
	await _at("sprinkler", {}, "rod", 0.45, Vector3(0.2, 0.05, 1.7), _beds())
	await _snap("sprinkler")


func _sprinkler_sparks() -> void:
	await _at("sprinkler", {}, "rod", 0.45, Vector3(0.2, 0.05, 1.7), _beds() + [[4, "spark_jar", Vector3i.ZERO, 0, PAD + Vector3(0.9, 0, 0.1), 0.0, {"sparks": 120.0}]])
	await _snap("sprinkler_sparks")


func _turbine() -> void:
	await _at("turbine", {}, "rod", 2.0, Vector3(1.2, 0.05, 3.0))
	await _snap("turbine")


func _sails() -> void:
	await _at("turbine", {"sails": true}, "rod", 2.0, Vector3(1.2, 0.05, 3.0))
	await _snap("sails")


func _wake() -> void:
	b.load_state([[1, "bed", Vector3i.ZERO, 0, PAD, 0.0, {}]])
	me().teleport(PAD + Vector3(1.4, 0.05, 1.8))
	await wait(0.2)
	face(PAD + Vector3.UP * 0.4)
	Save.buffs = {"rested": 390.0}
	main.hud.note("Day 8\nYou dreamed of a garden\nCosy 5 of 8, what you eat lasts half again as long", 6.0)
	await wait(0.4)
	await _snap("wake")
	Save.buffs = {}


func _back() -> void:
	b.load_state([])
	me().teleport(PAD)
	await wait(0.2)
	Save.gear_deal.back = 13880
	main.hud._gear_back()
	await wait(0.4)
	await _snap("back")
	main.hud.note("", 0.0)


func _big_one() -> void:
	b.load_state([])
	me().teleport(PAD)
	await wait(0.2)
	world.lurker.met.emit()
	world.shoal.someone_robbed.emit("Hazel")
	await wait(0.4)
	await _snap("big_one")
	world.shoal.stolen_from_me.emit()
	await wait(0.4)
	await _snap("big_one_took")
	main.hud.note("", 0.0)


func _ashore() -> void:
	for kind: String in Pieces.LIST:
		var why := Cabin.allowed(kind)
		if why:
			print("ASHORE %s: %s" % [kind, why])


func _stand() -> void:
	Save.pack = {"cocoa_beans": 6}
	await _at("farm_stand", FarmStand.fresh(), "cocoa_beans", 0.95, Vector3(0.1, 0.05, -2.2))
	await _snap("stand")


func _jar() -> void:
	Save.pack = {"pocket_jar": 1}
	Save.pocket_jars = [60.0]
	await _at("spark_jar", {"sparks": 90.0}, "pocket_jar", 0.5)
	await _snap("jar")
