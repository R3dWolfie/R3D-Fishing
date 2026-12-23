extends Bot
## Everything new in one place, lived in: a glass home, a sea farm, two restaurants, a deck, a pier
## and a submarine, with people in all of it. For looking, not for passing.
## res://tests/eyes_stage.tscn -- --out=/folder --only=eye_dome,eye_dome@night+b

const Fixture := preload("res://tests/cafe_fixture.gd")
const L := -3
const SKY := {"noon": 10.34, "sunset": 10.655, "night": 10.85, "rain": 14.568, "snow": 24.379, "snownight": 24.86, "morning": 10.12}
## name -> [from, to, fov], in the world's own metres. y counts from the home's floor when "in".
static var EYES := {
	"dome_a": [Vector3(32.6, 1.4, -57.2), Vector3(38.4, 1.0, -62.6), 78.0],
	"dome_b": [Vector3(39.6, 1.4, -62.4), Vector3(33.0, 1.0, -57.4), 78.0],
	"dome_c": [Vector3(35.0, 1.4, -56.6), Vector3(35.6, 1.1, -63.8), 84.0],
	"walkway": [Vector3(45.2, 1.4, -60.0), Vector3(40.0, 1.0, -60.2), 78.0],
	"bedroom": [Vector3(44.0, 1.4, -56.0), Vector3(46.0, 0.6, -58.4), 80.0],
	"bedroom2": [Vector3(46.2, 1.4, -57.9), Vector3(44.2, 0.6, -55.8), 80.0],
	"window": [Vector3(36.4, 1.4, -56.2), Vector3(36.0, 0.9, -52.6), 74.0],
	"shelf": [Vector3(45.8, 1.4, -62.2), Vector3(44.6, 0.9, -64.2), 78.0],
	"shop_a": [Vector3(47.2, 1.4, -62.0), Vector3(51.6, 0.9, -64.2), 80.0],
	"shop_b": [Vector3(51.8, 1.4, -59.6), Vector3(48.0, 0.8, -63.6), 80.0],
	"cafe_a": [Vector3(15.2, 1.4, -61.8), Vector3(22.4, 0.9, -58.0), 78.0],
	"cafe_b": [Vector3(24.6, 1.4, -59.4), Vector3(17.6, 0.9, -61.0), 78.0],
	"out_front": [Vector3(38.0, 1.2, -43.0), Vector3(36.0, 1.0, -58.0), 70.0],
	"out_wide": [Vector3(50.0, 4.6, -43.0), Vector3(33.0, 0.6, -59.0), 74.0],
	"out_top": [Vector3(34.0, 11.5, -40.0), Vector3(34.0, 0.0, -58.0), 70.0],
	"out_far": [Vector3(62.0, 1.0, -66.0), Vector3(48.0, 0.8, -60.0), 70.0],
	"farm": [Vector3(29.6, 0.9, -46.2), Vector3(29.4, -0.6, -52.4), 74.0],
	"farm_b": [Vector3(23.4, 1.2, -49.0), Vector3(31.0, -0.7, -51.4), 74.0],
	"crab": [Vector3(41.8, 0.2, -47.2), Vector3(39.0, -0.9, -51.0), 66.0],
	"deck_a": [Vector3(15.0, 8.95, -47.6), Vector3(21.0, 8.2, -42.0), 76.0],
	"deck_b": [Vector3(22.4, 8.95, -35.6), Vector3(15.4, 8.3, -42.6), 76.0],
	"deck_up": [Vector3(27.0, 14.0, -31.0), Vector3(12.0, 6.6, -45.0), 60.0],
	"deck_sea": [Vector3(28.0, 6.9, -47.0), Vector3(16.0, 7.6, -43.0), 60.0],
	"hut_a": [Vector3(2.4, 8.9, -45.6), Vector3(10.0, 8.2, -41.0), 80.0],
	"hut_b": [Vector3(12.6, 8.9, -38.2), Vector3(5.0, 8.2, -46.4), 80.0],
	"pier": [Vector3(0.6, 8.94, -46.0), Vector3(1.6, 8.3, -56.0), 74.0],
	"branch": [Vector3(-1.0, 8.94, -51.0), Vector3(3.0, 7.0, -54.4), 74.0],
	"sub_front": [Vector3(-1.3, 0.9, -2.9), Vector3(0, 0.3, 0), 48.0],
	"sub_side": [Vector3(3.0, 0.9, 0.6), Vector3(0, 0.3, 0.3), 48.0],
	"sub_back": [Vector3(1.6, 1.4, 2.9), Vector3(0, 0.3, 0.3), 48.0],
	"sub_top": [Vector3(-0.8, 3.2, -1.2), Vector3(0, 0.3, 0), 48.0],
}
const CAST := {
	"a": [["fox", {"neck": ["scarf", 4]}], ["rabbit", {"top": ["tshirt", 14]}], ["otter", {"neck": ["scarf", 10]}], ["cat", {"hat": ["beanie", 13]}],
		["dog", {"top": ["hoodie", 4]}], ["wolf", {"top": ["cafe_apron", 6]}], ["cheetah", {"bottom": ["shorts", 12]}], ["coyote", {"top": ["flannel", 1]}]],
	"b": [["sheep", {"hat": ["straw_hat", 10], "top": ["overalls", 13]}, {"horns": "ram"}], ["lion", {"back": ["cape", 17], "hat": ["crown", 10]}, {}],
		["rhino", {"hat": ["witch_hat", 6], "back": ["backpack", 12]}, {"body": "rounder"}], ["dragon", {"back": ["moth_wings", 5], "hat": ["pirate_hat", 6]}, {"body": "ball"}],
		["rabbit", {"hat": ["diving_helmet", 11], "back": ["light_wings", 2]}, {}], ["human", {"bottom": ["long_skirt", 14], "hat": ["big_bow", 9]}, {"hair": "long"}],
		["lion", {"bottom": ["tutu", 9], "back": ["leaf_wings", 3]}, {"horns": "antlers"}], ["human", {"top": ["big_hoodie", 9], "hat": ["party_hat", 2]}, {"hair": "twin", "ears": "rabbit"}]],
}

var out := ""
var only: PackedStringArray = []
var shot := Camera3D.new()
var base: Base
var cafe: Cafe
var y := Pieces.level_y(L)
var hut := {}
var reef := {}
var ids := {}
var spare: Array[int] = []
var row := 0
var f: RefCounted


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",", false)
	var extra := "res://.test_home/eyes/views.json"          # more places to look from, when somebody left some
	var more: Variant = JSON.parse_string(FileAccess.get_file_as_string(extra)) if FileAccess.file_exists(extra) else null
	if more is Dictionary:
		for key: String in more:
			var n: Array = more[key]
			EYES[key] = [Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), n[6]]
	seed(77)
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--size=1280"):
			get_window().content_scale_size = Vector2i(1280, 720)
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.tips = false
	Settings.now.pixels = 0
	main._fit_pixels()
	Settings.now.shadows = 1
	Settings.now.shake = 0.0
	Settings.now.names = false
	get_viewport().msaa_3d = Viewport.MSAA_2X
	get_tree().root.disable_3d = true            # nobody looks until something is ready
	Save.player_name = "Hazel"
	Net.play_solo()
	for rule: Array in [["scary", false], ["hunger", 0.0], ["thirst", 0.0], ["free_building", true], ["free_ideas", true]]:
		Net.set_rule(rule[0], rule[1])
	base = world.base
	cafe = world.cafe
	world.lurker.set_physics_process(false)
	world.clock.set_process(false)
	world.racing.hide()
	Clock.now = Clock.DAY * SKY.noon
	await wait(0.3)
	world.add_child(shot)
	shot.far = 700.0
	_quiet(true)
	await _build()
	await _open()
	var who := ""
	if only and only[0].begins_with("ui"):
		await _windows()
		only = []
	for shot_name in only:
		if NEW.has(shot_name):
			await _sheet(shot_name)
			continue
		# "place@sky+cast"
		var bits := shot_name.split("+")
		var cast := bits[1] if bits.size() > 1 else "a"
		var sky := bits[0].split("@")[1] if "@" in bits[0] else "noon"
		var place := bits[0].split("@")[0]
		Clock.now = Clock.DAY * float(SKY[sky])
		if cast != who:
			who = cast
			await _people(cast)
		await _look(place)
		await _snap(shot_name.replace("@", "_").replace("+", "_"))
	Net.leave()
	await get_tree().process_frame
	finish()


func _quiet(on: bool) -> void:
	Controls.clean = on
	main.hud.set_process(not on)
	main.hud._root.visible = not on
	me().visible = not on
	me().set_physics_process(not on)
	if on:
		shot.make_current()
	else:
		me().camera.make_current()


func _look(place: String) -> void:
	var v: Array = EYES[place]
	if place.begins_with("sub_"):
		var ship: Ship = ids.sub
		shot.position = ship.global_transform * v[0]
		shot.look_at(ship.global_transform * v[1])
	else:
		shot.position = v[0] + Vector3(0, y, 0)
		shot.look_at(v[1] + Vector3(0, y, 0))
	shot.fov = v[2]
	shot.reset_physics_interpolation()
	me().global_position = shot.position - Vector3(0, 1.35, 0)
	me().under = base.is_wet(shot.position)
	await wait(1.0)


func _snap(title: String) -> void:
	get_tree().root.disable_3d = false
	for i in 4:
		await RenderingServer.frame_post_draw
	get_tree().root.disable_3d = true
	var path := out.path_join(title + ".png")
	print("PICTURE  %s (%s)" % [path, error_string(get_viewport().get_texture().get_image().save_png(path))])


func p_(kind: String, x: float, z: float, yaw := 0.0, data := {}, up := 0.0) -> int:
	return f.prop(kind, Vector3(x, y + up, z), yaw, data)


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, world.terrain.height(x, z), z)


func _build() -> void:
	f = Fixture.new()
	hut = f.hut()
	_dress_hut()
	reef = f.reef()
	# The home: a corridor from the restaurant to a dome, and rooms behind it.
	for c: Vector2i in [Vector2i(9, -20), Vector2i(10, -20), Vector2i(14, -20), Vector2i(15, -20), Vector2i(15, -19), Vector2i(15, -21), Vector2i(16, -21), Vector2i(17, -21), Vector2i(17, -20)]:
		f.put("pod", Vector3i(c.x, L, c.y))
	f.put("big_dome", Vector3i(12, L, -20))
	f.put("walnut_pool", Vector3i(12, L, -20))
	ids.window = f.put("bubble_window", Vector3i(12, L, -19), 1)
	f.put("bubble_window", Vector3i(15, L, -19), 0)
	f.put("sea_door", Vector3i(15, L, -19), 1)
	f.put("splash_chute", Vector3i(17, L, -20), 0)
	f.put("sea_door", Vector3i(9, L, -20), 1)
	# In the dome.
	ids.dinner = p_("dinner_table", 33.4, -61.9)
	ids.chair1 = p_("chair", 33.4, -60.75, 0.0)
	ids.chair2 = p_("chair", 33.4, -63.05, PI)
	ids.sofa = p_("sofa", 38.9, -57.5, -PI * 0.75)
	p_("rug", 38.0, -58.4, PI / 4, {"color": 9})
	ids.kitchen = p_("kitchen", 38.6, -62.75, -PI / 4)
	p_("petal_lamp", 36.9, -56.2)
	p_("pot", 34.4, -56.3, 0.0, {"flower": "tulip"})
	p_("wax_lantern", 32.2, -58.6)
	p_("deck_rug", 42.0, -60.0, PI / 2, {"w": 1.5, "d": 2.0, "look": 2})
	p_("jelly_lamp", 39.9, -60.9, 0.4)
	# A bedroom for two.
	ids.big_bed = p_("big_bed", 44.55, -57.0, PI / 2)
	p_("rug", 45.3, -59.4, PI / 2, {"paint": 2})
	p_("shell_table", 43.95, -55.9)
	# A garden on a shelf.
	p_("grow_shelf", 44.7, -64.0, 0.0, _bed(["tomato", "carrot", "pea", "daisy", "radish", "potato"], [1.0, 1.0, 0.8, 1.0, 1.0, 0.7]))
	p_("snail_house", 46.0, -63.9, -0.4)
	p_("spark_jar", 43.9, -62.7, 0.6, {"sparks": 170.0})
	# A workshop.
	p_("printer", 48.6, -64.0)
	p_("winder", 50.6, -64.0)
	p_("lathe", 52.0, -62.2, -PI / 2)
	p_("solder_bench", 50.4, -59.2, PI)
	p_("rug", 50.0, -61.9, 0.0, {"paint": 4})
	var spot := SeaPower.wall_spot(base, "home_dial", Vector3(47.9, y, -62.0), 1.3)
	if not spot.is_empty():
		f.prop("home_dial", spot[0], spot[1])
	_farm()
	_deck()
	# A home for somebody to have come from.
	base.load_state(f.rows)
	await get_tree().physics_frame
	base._update_holes()
	base.power.rebuild()
	for i in 3:
		base.power.step(1.0, Clock.now)
	_crabs()
	var says := {}
	for id: int in base.pieces.keys():
		var piece: Base.Piece = base.pieces[id]
		if Pieces.LIST[piece.kind].slot == "free":
			base.pieces.erase(id)
			var why := base.why_not(piece.kind, Vector3i.ZERO, 0, piece.pos, piece.yaw)
			base.pieces[id] = piece
			if why and not "way" in why and not "omething" in why:
				says["%s %s: %s" % [piece.kind, piece.pos.snapped(Vector3.ONE * 0.1), why]] = 1
	for line: String in says:
		print("NOTE  ", line)


static func _bed(crops: Array, grown: Array, extra := {}) -> Dictionary:
	var plots: Array = []
	for i in crops.size():
		plots.append(Garden.empty() if str(crops[i]).is_empty() else Garden.plant(crops[i], 0, grown[i % grown.size()], grown[i % grown.size()] * 0.9))
	var d := {"plots": plots, "moisture": 0.6, "rich": 0, "garden_turn": 1 << 40}
	d.merge(extra, true)
	return d


func _farm() -> void:
	f.prop("reef_planter", _ground(27.0, -51.6), 0.1, _bed(["noodle_kelp", "noodle_kelp", "noodle_kelp", "noodle_kelp", "noodle_kelp", "noodle_kelp"], [1.0, 1.0, 0.9, 1.0, 0.8, 1.0], {"rich": 3}))
	f.prop("reef_planter", _ground(29.6, -51.2), -0.1, _bed(["sea_grapes", "sea_grapes", "noodle_kelp", "sea_grapes", "sea_grapes", "sea_grapes"], [1.0, 0.6, 0.4, 1.0, 1.0, 1.0]))
	f.prop("reef_planter", _ground(32.0, -50.8), 0.15, _bed(["pearl_barley", "", "sea_grapes", "pearl_barley", "pearl_barley", ""], [0.8, 1.0, 1.0]))
	f.prop("mussel_rope", _ground(26.4, -48.4), 0.2, {"out": {"mussel": 6, "sea_pearl": 1}})
	f.prop("fish_pen", _ground(32.6, -47.4), 0.0, {"fish": [{"id": 1, "species": 0, "weight": 0.4}, {"id": 2, "species": 1, "weight": 1.4}, {"id": 3, "species": 2, "weight": 3.0}], "fed": 10, "fed_at": Clock.now - 4.0, "out": {"roe": 5}})
	f.prop("clam_light", _ground(30.9, -49.4), 0.4)
	f.prop("sun_leaf", _ground(23.2, -47.2), 0.6)
	f.prop("sun_leaf", _ground(41.4, -46.4), 2.0)
	f.prop("bubble_fish", _ground(36.4, -49.6), 0.4)
	for i in 4:
		f.prop("home_lantern", _ground(37.6 + i * 2.6, -45.0 + i * 1.4))
	f.prop("coral_pot", _ground(43.6, -53.6))
	f.prop("coral_pot", _ground(46.4, -53.6))
	f.prop("kelp_hedge", _ground(42.6, -51.4), PI / 2)
	f.prop("shell_path", _ground(45.0, -52.6), 0.0)
	f.prop("shell_path", _ground(44.9, -50.2), 0.1)


func _deck() -> void:
	for x in range(5, 8):
		for z in range(-16, -11):
			f.put("floor", Vector3i(x, 0, z))
	for z in range(-16, -11):
		f.put("rope_rail" if z % 2 else "flower_rail", Vector3i(7, 0, z), 0)
	for x in range(5, 8):
		f.put("rail", Vector3i(x, 0, -12), 1)
	for x in range(1, 3):
		f.put("floor", Vector3i(x, 0, -11))
		f.put("fence", Vector3i(x, 0, -11), 1)
	var u := 7.5
	p_("deck_rug", 18.0, -42.0, 0.0, {"w": 4.0, "d": 3.0, "look": 0}, u)
	p_("umbrella_shell", 17.0, -42.4, 0.0, {}, u)
	ids.cove1 = p_("cove_chair", 18.6, -43.0, PI + 0.4, {}, u)
	ids.cove2 = p_("cove_chair", 19.4, -41.7, PI * 0.5 + 0.3, {}, u)
	p_("cove_table", 18.2, -41.7, 0.0, {}, u)
	p_("umbrella_straw", 20.6, -46.4, 0.0, {}, u)
	ids.deck_bed = p_("deck_bed", 19.2, -46.6, 0.3, {}, u)
	p_("umbrella_petal", 16.0, -36.6, 0.0, {}, u)
	ids.picnic = p_("cove_picnic", 18.0, -36.8, 0.1, {}, u)
	p_("pot_group", 21.0, -38.4, 0.3, {"look": 0}, u)
	p_("deck_lanterns", 21.4, -44.4, 0.3, {}, u)
	p_("floor_cushions", 15.2, -46.6, 0.8, {}, u)
	ids.root = p_("tuck_bench", 16.4, -44.6, PI * 0.5, {}, u)
	ids.garden = p_("bench", 19.6, -39.6, 0.0, {}, u)
	p_("rod_holder", 1.25, -58.0, -PI / 2, {}, 7.54)
	p_("rod_holder", -1.25, -58.0, PI / 2, {}, 7.54)
	p_("pier_lamp", 1.2, -60.6, PI, {}, 7.54)
	p_("crate_stack", -1.0, -46.8, 0.4, {"look": 1}, 7.54)
	f.put("hazel_branch", Vector3i(1, 0, -18), 2)
	ids.branch = f.next - 1


func _dress_hut() -> void:
	var h := 1.3
	for r: Array in [["cafe_lantern", 8.0, -38.2, 0.4, {}], ["cafe_lantern", 2.2, -43.4, 1.2, {}], ["cafe_lantern", 12.9, -42.9, PI, {}], ["bookshelf", 12.6, -37.9, PI, {}],
		["rug", 10.2, -40.6, 0.0, {"color": 1}], ["pot", 1.95, -38.0, 0.0, {"flower": "sunflower"}], ["pot", 8.6, -36.9, 0.0, {"flower": "tulip"}], ["bunting", 4.6, -37.85, 0.0, {}]]:
		f.prop(r[0], Vector3(r[1], h, r[2]), r[3], r[4])


## Two crabs at work outside, a post, and a line in to a chest in the corridor.
func _crabs() -> void:
	var best := []
	for i in world.harvest.spots.size():
		var s: Vector3 = world.harvest.spots[i]
		if world.harvest.is_there(i) and TidyData.WORK.has(world.harvest.kinds[i]) and s.y < -3.0 and Vector2(s.x - 38.0, s.z + 50.0).length() < 14.0:
			best.append([Vector2(s.x - 38.0, s.z + 50.0).length(), i])
	best.sort()
	print("NODES ", best.slice(0, 6).map(func(b: Array) -> String: return "%s %s" % [world.harvest.kinds[b[1]], world.harvest.spots[b[1]]]))
	var chest := _add("chest", Vector3(30.9, y, -59.0), PI, {"items": {"sand": 31}, "wants": "kind:5"})
	_add("chest", Vector3(29.4, y, -59.0), PI, {"items": {"wood": 12}, "wants": "kind:2"})
	var post := _add(TidyData.POST, _ground(34.4, -52.4))
	_join(post, chest)
	for i in mini(2, best.size()):
		var node: int = best[i][1]
		var spot := world.harvest.spots[node]
		var way := atan2(post.pos.x - spot.x, post.pos.z - spot.z)
		var pos := spot + Vector3(sin(way), 0, cos(way)) * float(TidyData.WORK[world.harvest.kinds[node]].away)
		pos.y = world.ground_at(pos + Vector3.UP)
		var crab := _add(TidyData.CRAB, pos, way + PI, {"out": {"sand": 6}, "pace": 3, "wound": 900.0})
		_join(crab, post)
	base.tidy.invalidate()
	base.tidy.fresh()


func _add(kind: String, at: Vector3, yaw := 0.0, data := {}) -> Base.Piece:
	var id := base._next_id
	base._add(id, kind, Vector3i.ZERO, 0, at, yaw, data, false)
	return base.pieces[id]


func _join(a: Base.Piece, b: Base.Piece) -> void:
	var first := a if a.id < b.id else b
	var last := b if a.id < b.id else a
	var links: PackedInt32Array = first.data.get("line_links", PackedInt32Array())
	links.append(last.id)
	first.data["line_links"] = links
	base._tell(first)


# ------------------------------------------------------------------ restaurants

func _open() -> void:
	cafe.places.clear()
	await get_tree().physics_frame
	cafe._mind_signs()
	for at: Dictionary in [hut, reef]:
		var rec: Dictionary = cafe.places[at.sign]
		rec.name = "The Salty Paw" if at == hut else "The Round Table"
		rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "ice_plate", "name": "", "price": 2}, {"dish": "shore_platter", "name": "", "price": 1}, {"dish": "berry_shell", "name": "", "price": 1}]
		rec.hearts = 130.0
		rec.open = true
		rec.wait = 9999.0
		cafe.tell(at.sign)
		_pass(at, "crab_cakes", 3, 2)
		_pass(at, "ice_plate", 3, 1)
	_sit(hut, "barnaby", 2, "waiting", "crab_cakes")
	_sit(hut, "tilly", 0, "eating", "berry_shell", Cookbook.meal("berry_shell", 3))
	_sit(hut, "oskar", 4, "waiting", "ice_plate")
	_sit(hut, "gus", 7, "waiting", "crab_cakes")
	_sit(reef, "minnow", 0, "waiting", "shore_platter")
	_sit(reef, "juno", 2, "eating", "ice_plate", Cookbook.meal("ice_plate", 3))
	_sit(reef, "ida", 4, "waiting", "berry_shell")
	var fig := _live_in(0, "fig", "cook", Cookbook.PREP_PAN)
	var tansy := _live_in(1, "tansy", "serve", CafeData.TRAY)
	cafe.set_physics_process(false)
	var stove: Base.Piece = base.pieces[reef.stove]
	KitchenRules.refuel(stove, "charcoal")
	KitchenRules.add(stove, "pan", "crab", true)
	base._tell(stove)
	_work(fig, stove.pos + Vector3(0.15, 0, 1.12), Vector3(-0.1, 0, -1), "fry")
	_work(tansy, Vector3(21.4, y, -59.3), Vector3(-0.6, 0, 0.8), "carry", [Cookbook.meal("crab_cakes", 3)])
	await wait(0.4)


func _pass(at: Dictionary, dish: String, stars: int, n: int) -> void:
	var p: Base.Piece = base.pieces[at.pass_]
	for i in n:
		CafePass.put(p, CafeMenu.sample(dish, stars), -1, Cafe.my_key(), "Hazel")
	base._tell(p)


func _sit(at: Dictionary, who: String, n: int, phase: String, dish := "", item := "") -> void:
	var s := cafe.site(at.sign)
	if n >= s.places.size():
		print("NOTE  no place ", n, " in ", s.places.size())
		return
	var place: Dictionary = s.places[n]
	var v: Dictionary = cafe.guests._new_visit(at.sign, who, place)
	v.way = {"kind": "foot", "land": place.rest, "dock": place.rest, "sea": place.rest}
	var plan := NeighbourPose.still(place.rest, NeighbourPose.SIT, place.seat, place.face)
	plan.start = float(plan.start) - 3.0 / Clock.DAY
	plan["rest"] = place.rest
	v.dish = dish
	v.asked = Clock.now
	if not item.is_empty():
		v.plate = item
		v.plate_at = Clock.now - 5.0
		v.bill = {"place": at.sign, "pay": 30, "tip": 0, "by": "", "server": "", "gift": ""}
		v.server = ""
	cafe.guests._go(v, phase, plan)


func _live_in(n: int, who: String, job: String, tool: String) -> int:
	var nb := world.neighbours
	var mat: int = hut.homes[n].mat
	nb.rooms.index()
	nb._arrive(mat, who, nb.rooms.inspect(base.pieces[mat], true))
	var record: Dictionary = nb.homes[mat]
	record.phase = "seat"
	record.plan = NeighbourPose.still(base.pieces[mat].pos + Vector3(0.4, 0, 0), NeighbourPose.WAIT)
	nb.publish(mat)
	cafe.places[reef.sign].staff[mat] = {"who": who, "job": job, "tool": tool, "xp": {job: 30}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}
	return mat


func _work(home: int, pos: Vector3, look: Vector3, act: String, carry := []) -> void:
	cafe.staff.crew[home] = {"home": home, "place": reef.sign, "who": world.neighbours.homes[home].who, "job": cafe.places[reef.sign].staff[home].job, "step": "x", "t": 0.0, "carry": carry, "visit": 0, "task": {}, "act": act}
	world.neighbours._set_plan(home, NeighbourPose.still(pos, NeighbourPose.WAIT, 0, look))
	cafe.staff._tell(cafe.staff.crew[home])


# ------------------------------------------------------------------ people

func _look_of(row_: Array) -> Dictionary:
	var look := Wardrobe.of_animal(row_[0])
	look.wear = row_[1]
	if row_.size() > 2:
		look.merge(row_[2], true)
	return Wardrobe.tidy(look)


func _friend(id: int, look: Dictionary) -> Player:
	Net.roster[id] = {"name": ["Moss", "Clover"][id % 2], "color": look.fur, "look": {"character": look, "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
	Net.roster_changed.emit()
	var p: Player = world.players[id]
	p.held = "hand"
	p.sitting = false
	p.asleep = false
	p.swimming = false
	return p


func _at(p: Player, at: Vector3, yaw: float) -> void:
	p.global_position = at
	p.net_position = at
	p.yaw = yaw
	p.rotation.y = yaw
	p.pitch = 0.0


func _seat(p: Player, id: int, side := 0.0) -> void:
	var piece: Base.Piece = base.pieces[id]
	var turn := world.together.snug.piece_turn(piece)
	var homely := piece.kind in Homely.SEAT_IN or piece.kind in RoomFurniture.SEAT_IN
	var at := Homely.seat_pose(piece, world) if homely else piece.pos + Vector3(0, float(Pieces.LIST[piece.kind].seat) - 0.34, 0.02).rotated(Vector3.UP, piece.yaw)
	_at(p, at + Vector3(side, 0, 0).rotated(Vector3.UP, piece.yaw), turn)
	p.sitting = true


func _people(cast: String) -> void:
	var c: Array = CAST[cast]
	var sweet := world.together.sweet
	var snug := world.together.snug
	for tie: Sweet.Tie in sweet.ties.duplicate():
		sweet._untied(tie.a, tie.b)
	var who: Array[Player] = []
	for i in 16:
		who.append(_friend(i + 2, _look_of(c[i % c.size()])))
	# Dinner, the sofa, the window.
	_seat(who[0], ids.chair1)
	_seat(who[2], ids.chair2)
	snug.rows = {ids.sofa: [who[3].id, who[1].id], ids.big_bed: [who[4].id, who[5].id], ids.chair1: [who[0].id, 0], ids.chair2: [who[2].id, 0], ids.cove1: [who[10].id, 0], ids.cove2: [who[11].id, 0]}
	_seat(who[3], ids.sofa, -Snug.half("sofa"))
	_seat(who[1], ids.sofa, Snug.half("sofa"))
	sweet._tied([Sweet.LEAN, who[3].id, who[1].id, Clock.now, -1.0, 0.0, Vector3.ZERO, false])
	var win: Base.Piece = base.pieces[ids.window]
	var way := win.node.global_basis * Vector3(0, 0, ReefFittings.outward(base, win))
	_at(who[6], win.node.global_position + way * 0.42 + Vector3.UP * 0.12, atan2(-way.x, -way.z))
	who[6].sitting = true
	# Two asleep.
	for i: int in [4, 5]:
		_at(who[i], base.pieces[ids.big_bed].pos + Vector3(0, 0.5, 0), 0.7)
		who[i].asleep = true
	# Somebody at the kitchen, two walking paw in paw.
	_at(who[7], Vector3(37.9, y, -62.05), PI * 1.75 - PI)
	who[7].yaw = atan2(-(38.6 - 37.9), -(-62.75 + 62.05))
	_at(who[8], Vector3(42.4, y, -60.45), PI / 2)
	_at(who[9], Vector3(42.4, y, -59.55), PI / 2)
	sweet._tied([Sweet.WALK, who[8].id, who[9].id, Clock.now, -1.0, 0.0, Vector3.ZERO, false])
	# On the deck.
	_seat(who[10], ids.cove1)
	_seat(who[11], ids.cove2)
	# Swimming by the farm.
	_at(who[12], _ground(28.4, -48.9) + Vector3.UP * 0.9, 0.5)
	who[12].swimming = true
	who[12].under = true
	# In the submarine.
	await _ships(who[13], who[14])
	_at(who[15], Vector3(0.6, 1.34, -57.4), -0.6)
	who[15].held = "rod"
	# Two more on the benches.
	for row_: Array in [[18, ids.root, 3], [19, ids.garden, 2]]:
		var p := _friend(row_[0], _look_of(c[row_[2]]))
		_seat(p, row_[1])
		snug.rows[row_[1]] = [p.id, 0]
	await wait(0.8)


func _ships(driver: Player, friend: Player) -> void:
	var yard := world.shipyard
	if not ids.has("sub"):
		ids.sub = yard._new_ship(yard._next_id, Vector3(29.4, y + 2.6, -43.6), 0.5, Ship.HAZELNUT)
		ids.sub.look_finished()
		var held := yard._new_ship(yard._next_id, Vector3(3, 0, -54), 0.0, Ship.HAZELNUT)
		held.look_finished()
		yard._snap(held, ShipDock.held_at(base.pieces[ids.branch]), yard._yaw_of(base.pieces[ids.branch]))
		yard._hold(held, base.pieces[ids.branch])
	yard.set_physics_process(false)
	var ship: Ship = ids.sub
	ship.berth = Ship.Berth.FREE
	ship.diving = true
	ship.lamp = true
	ship.crew = PackedInt32Array([driver.id, friend.id, 0, 0])
	yard.riders[driver.id] = ship
	yard.riders[friend.id] = ship
	friend.swimming = true
	yard._snap(ship, Vector3(29.4, y + 2.6, -43.6), 0.5)
	await wait(0.3)


# ------------------------------------------------------------------ words

func _windows() -> void:
	for want in only:
		var bits := want.trim_prefix("ui_").split(":")
		_quiet(false)
		main.hud.panels.close()
		main.menu.close()
		await call("_ui_" + bits[0], bits[1] if bits.size() > 1 else "")
		await wait(0.5)
		_check_words(want)
		await _snap(want.replace(":", "_").replace(" ", ""))
		if bits[0] == "ideas":
			var scroll := main.hud.panels._scroll as ScrollContainer
			var page := 1
			while scroll != null and is_instance_valid(scroll) and scroll.scroll_vertical + scroll.size.y < scroll.get_child(0).size.y - 4.0 and page < 9:
				scroll.scroll_vertical += int(scroll.size.y) - 20
				await wait(0.2)
				await _snap("ui_ideas%d" % page)
				page += 1


## Words that are cut off, or lie outside the window, or over other words.
func _check_words(what: String) -> void:
	var view := get_viewport().get_visible_rect()
	var seen: Array = []
	var from: Node = main.hud.panels if main.hud.panels.kind else (main.menu if Controls.menu_open else main)
	for node: Node in from.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button or c is LineEdit) or c.modulate.a < 0.1:
			continue
		var text: String = c.text
		if text.strip_edges().is_empty():
			continue
		var r := c.get_global_rect()
		var clip := view
		var up := c.get_parent()
		while up is Control:
			if up is ScrollContainer or (up as Control).clip_contents:
				clip = clip.intersection((up as Control).get_global_rect())
			up = up.get_parent()
		if c is Label:
			var l := c as Label
			var font := l.get_theme_font("font")
			var size := l.get_theme_font_size("font_size")
			if l.label_settings != null:
				font = l.label_settings.font if l.label_settings.font != null else font
				size = l.label_settings.font_size
			var wide := 0.0
			for line in text.split("\n"):
				wide = maxf(wide, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF and wide > r.size.x + 1.5:
				print("CUT  %s: %s (%d over %d)" % [what, text.left(70), wide, r.size.x])
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
				var x := r.position.x + (0.0 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT else ((r.size.x - wide) * (0.5 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else 1.0)))
				r = Rect2(x, r.position.y, wide, r.size.y)
		var shown := r.intersection(clip)
		if shown.size.x > 2.0 and shown.size.y > 2.0 and r.size.x > clip.size.x + 2.0 or not view.grow(1.0).encloses(r) and clip == view:
			print("OUT  %s: %s %s" % [what, text.left(70), r])
		elif shown.size.x > 2.0 and shown.size.y > r.size.y * 0.7 and (shown.position.x > r.position.x + 2.0 or shown.end.x < r.end.x - 2.0):
			print("CLIPPED  %s: %s %s in %s" % [what, text.left(70), r, clip])
		if c is Label and shown.size.y > 8.0 and shown.size.x > 8.0:
			for other: Array in seen:
				var both: Rect2 = shown.grow(-3.0).intersection(other[0])
				if both.size.x > 4.0 and both.size.y > 5.0:
					print("OVER  %s: '%s' on '%s'" % [what, text.left(50), other[1]])
			seen.append([shown.grow(-3.0), text.left(50)])


func _ui_build(tab: String) -> void:
	main.hud.panels.tab = tab
	main.hud.panels.open("build")


func _ui_ideas(_x: String) -> void:
	Net.set_rule("free_ideas", false)
	Net.set_rule("free_building", false)
	Save.money = 412
	main.hud.panels._ideas_tab = "Ideas"
	main.hud.panels.open("ideas")


func _ui_gear(_x: String) -> void:
	main.hud.panels._ideas_tab = "Gear"
	main.hud.panels.open("ideas")


func _ui_goal(_x: String) -> void:
	main.hud.panels.open("goal")


func _ui_goal2(_x: String) -> void:
	world.goal.have[0] = true
	world.goal.have[1] = true
	main.hud.panels.open("goal")


func _ui_open(kind: String) -> void:
	main.hud.panels.open(kind)


func _ui_cafe(kind: String) -> void:
	cafe.view.naming = 1
	main.hud.panels.open("cafe_" + kind, hut.sign)


func _ui_pair(alone: String) -> void:
	Save.pair = {}
	world.together.pairs.book = {}
	if alone.is_empty():
		await _people("a")
		var row_ := {"id": "ab".repeat(12), "a": Pairs.my_token(), "b": "cd".repeat(32), "an": "Clover", "bn": "Hazel", "ga": "woven_bracelet", "gb": "heart_locket", "word": 0, "since": Pairs.now() - 40 * 86400}
		Save.pair = row_
		var kept := row_.duplicate()
		kept["ok"] = true
		world.together.pairs.book = {row_.id: kept}
		world.together.pairs.mates = {1: 2, 2: 1}
	main.hud.panels.open("pair")


func _full_pack() -> void:
	Net.set_rule("free_ideas", true)
	Save.tools = ["rod", "axe", "pick", "hammer", "can", "brush", "big_pack"]
	Save.pack = {"wood": 134, "plank": 112, "stone": 98, "rope": 24, "seed_carrot": 15, "seed_tomato": 13, "carrot": 16, "grilled_fish": 12, "glass": 48, "copper": 31, "gear": 12, "circuit": 6, "scrap": 14, "sand": 99, "crystal": 4, "fibre": 88, "warm_stone": 3, "daisy": 5, "tulip": 6, "poppy": 7, Cookbook.meal("crab_cakes", 3): 2, "coconut": 4, "egg": 3, "crab": 2, "pearl_barley": 4}
	Save.pack_slots = []
	Save.hotbar = ["rod", "axe", "pick", "hammer", "can", "brush", "grilled_fish", "piece:pod", "coconut"]
	Save.hot = 0


func _ui_pack(_x: String) -> void:
	_full_pack()
	main.hud.panels.open("pack")


func _ui_workbench(_x: String) -> void:
	_full_pack()
	main.hud.panels.open("workbench")


func _ui_chest(_x: String) -> void:
	_full_pack()
	for p: Base.Piece in base.pieces.values():
		if p.kind == "chest":
			main.hud.panels.open("chest", p.id)
			return


func _ui_station(kind: String) -> void:
	_full_pack()
	for p: Base.Piece in base.pieces.values():
		if p.kind == kind:
			main.hud.panels.open("station", p.id)
			return


func _ui_dock(kind: String) -> void:
	_ui_goal2("")
	main.hud.panels.open(kind, ids.branch)


func _ui_menu(page: String) -> void:
	if page == "pause":
		main.menu.open_pause()
		return
	SettingsPage.page = page
	main.menu.open_pause()
	main.menu._settings()


# The words over the world, as much of it at once as can happen.

func _busy(at: Vector3, to: Vector3) -> void:
	_full_pack()
	me().visible = true
	me().angler.cancel()
	Settings.now.places = false
	UiKit.clear(main.hud._feed)
	Chat.heard.emit(2, "Clover", "Shall we go down to the round room? I put the kettle on")
	Chat.heard.emit(3, "Moss", "Coming. I still have two crabs to wind up")
	Chat.heard.emit(0, "", "Clover came along")
	main.hud.feed("+3 Kelp")
	main.hud.feed("+1 Sea pearl")
	me().teleport(at)
	for i in 6:
		await get_tree().physics_frame
		face(to)


func _ui_dive(_x: String) -> void:
	await _busy(Vector3(36.0, y + 0.4, -48.5), Vector3(36.4, y + 0.2, -54.0))
	me().oxygen = 7.0
	main.hud.note("Your line went slack. Something let go of the hook", 6.0)
	await wait(0.6)
	me().oxygen = 7.0


func _ui_divebuild(_x: String) -> void:
	await _busy(Vector3(44.6, y + 0.3, -49.5), Vector3(48.0, y + 0.8, -56.0))
	me().hands.builder.choose("pod")
	me().hold("hammer")
	me().hands.builder.choose("pod")
	me().oxygen = 7.0
	main.hud.note("Clover sat down in the bubble window", 6.0)
	await wait(0.6)
	me().oxygen = 7.0


func _ui_deckbuild(_x: String) -> void:
	await _busy(Vector3(16.4, 1.4, -39.0), Vector3(20.0, 1.3, -42.0))
	me().hold("hammer")
	me().hands.builder.choose("umbrella_shell")
	main.hud.note("Clover sat down in the bubble window", 6.0)


func _ui_fish(_x: String) -> void:
	await _busy(Vector3(0.4, 1.4, -61.5), Vector3(4.0, -0.4, -70.0))
	me().hold("rod")
	await wait(0.4)
	await cast_to(0.5, 5.0)
	main.hud.note("Clover sat down in the bubble window", 6.0)
	await wait(1.0)


func _ui_sub(_x: String) -> void:
	await _people("a")
	await _busy(Vector3(32.4, y + 1.5, -45.4), Vector3(32.4, y + 1.5, -52.0))
	var ship: Ship = ids.sub
	world.shipyard.riders.clear()
	world.shipyard.riders[1] = ship
	ship.crew = PackedInt32Array([1, 2, 0, 0])
	main.hud.note("Clover holds on behind you", 6.0)
	await wait(0.8)


func _ui_serve(_x: String) -> void:
	_full_pack()
	Save.give({Cookbook.meal("crab_cakes", 3): 1, CafeData.TRAY: 1})
	Save.cafe_tray = [Cookbook.meal("crab_cakes", 3), Cookbook.meal("ice_plate", 3)]
	var v: Dictionary = cafe.visits.values().filter(func(w: Dictionary) -> bool: return w.who == "barnaby")[0]
	var head := cafe.guests.head_of(v)
	await _busy(head + Vector3(-1.9, -0.95, 0.9), head)
	me().hold_item(CafeData.TRAY)
	main.hud.note("Tansy brings the crab cakes to table two", 6.0)
	await wait(0.6)
	face(head - Vector3.UP * 0.12)


func _ui_seat(_x: String) -> void:
	await _busy(Vector3(36.0, y + 0.1, -56.0), Vector3(36.0, y + 0.6, -53.0))
	await wait(0.3)


## Two or three pieces side by side on the deck, near, from the left and from the right.
const NEW := {
	"n1": ["picnic_blanket", "wish_lamp"], "n2": ["heart_jar", "picture_box", "keepsake_shelf"], "n3": ["granny_jar", "warm_basket", "scrap_pot"], "n4": ["snail_house", "jelly_lamp", "pocket_jar"],
	"n5": ["fish_barrel", "drift_cradle"], "n6": ["purl_chime", "marm_kettle", "wick_globe"], "n7": ["cafe_tank", "long_stove"], "n8": ["bait_hut", "drying_rack"], "n9": ["pier_bell", "rod_holder", "pier_lamp"],
	"n10": ["crate_stack", "net_rack", "surfboard"], "n11": ["set_lazy"], "n12": ["oven", "flour_mill", "mixing_bowl"], "n13": ["bookshelf", "tall_clock", "coat_rack"], "n14": ["bench", "rocking_chair", "stool"], "n15": ["chest", "parts_shelf", "sewing"],
	"n16": ["workbench", "cnc", "sawbench"], "n17": ["tuck_bench", "moth_seat", "tide_stool"], "n18": ["fireplace", "sofa"], "n19": ["bed", "big_bed"], "n20": ["fence", "gate"], "n21": ["shell_lamp", "petal_lamp", "music_box"],
	"n22": ["bubble_fish", "spring_cap"], "n23": ["fish_feeder", "bell_line"], "n24": ["floor_cushions", "sun_sail"], "n25": ["trophy_shelf", "book_ledge", "window_seat"],
}


func _sheet(name_: String) -> void:
	var root := Node3D.new()
	root.position = Vector3(18.0, 1.32, -30.0)
	world.add_child(root)
	var x := 0.0
	var tall := 0.6
	var ends: Array[float] = []
	for kind: String in NEW[name_]:
		var m := MeshInstance3D.new()
		m.mesh = Pieces.sample(kind)
		m.material_override = Scenery.material()
		var box := m.mesh.get_aabb()
		m.position = Vector3(x - box.position.x, 0, 0)
		x += box.size.x + 0.35
		tall = maxf(tall, box.end.y)
		root.add_child(m)
	var mid := Vector3((x - 0.35) * 0.5, tall * 0.48, 0)
	var far := maxf(x * 0.72, tall * 1.05) + 0.7
	for side: float in [-1.0, 1.0]:
		shot.position = root.position + mid + Vector3(side * far * 0.55, far * 0.34, far)
		shot.look_at(root.position + mid)
		shot.fov = 50.0
		shot.reset_physics_interpolation()
		await _snap(name_ + ("l" if side < 0.0 else "r"))
	root.queue_free()


## Our own body under our own eyes, sitting: straight on, and looking down.
func _own(kind: String, id: int) -> void:
	_quiet(false)
	main.hud._root.visible = false
	me().rest_paws()
	var piece: Base.Piece = base.pieces[id]
	me().teleport(piece.pos + Vector3(0, 0.1, 1.2).rotated(Vector3.UP, world.together.snug.piece_turn(piece) + PI))
	await wait(0.3)
	me().sit(piece)
	await wait(0.8)
	for look: Array in [["ahead", -0.1], ["down", -0.75], ["feet", -1.3]]:
		me().pitch = look[1]
		await wait(0.4)
		await _snap("own_%s_%s" % [kind, look[0]])
	me().stand_up()
	_quiet(true)
	await wait(0.2)


func _ui_own(kind: String) -> void:
	world.together.snug.rows.clear()
	var id: int = {"chair": ids.chair1, "sofa": ids.sofa, "cove": ids.cove1}[kind]
	await _own(kind, id)
