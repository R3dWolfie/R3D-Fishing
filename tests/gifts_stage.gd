extends Bot
## tools/shots.sh /folder gifts[:name,name]: presents, the little winter tree and the cosy things,
## close up and in a furnished room, by day and in the evening. The friends are made up here.

const PIER := Vector3(0.0, Scenery.DECK, -52.0)
const HAZEL := 2
const MOSS := 3
const SCENES := ["site_top", "papers", "patterns", "box", "own_box", "page", "own_present", "set_down", "tag", "hand_over", "unwrap", "unwrap_near", "own_unwrap", "neighbour", "tree", "tree_night", "tree_things",
	"small", "records", "chair", "nest", "clock", "tea", "bottle", "wreaths", "strings", "deck_dusk", "room", "room_evening", "room_eyes", "pod", "bubble", "glasses", "boards", "willow", "willow_gifts", "coco", "coco_open", "coco_eyes", "coco_chair", "coco_lights"]

var folder := ""
var only := ""
var cam := Camera3D.new()
var gifts: Gifts


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if folder.is_empty():
		finish()
		return
	seed(12)
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 1
	Settings.now.tips = false
	Save.look_of_me = Wardrobe.of_animal("otter")
	Save.player_name = "Clover"
	Net.play_solo()
	await get_tree().process_frame
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	world.neighbours.set_physics_process(false)
	world.add_child(cam)
	cam.far = 900.0
	gifts = world.together.gifts
	_friend(HAZEL, "Hazel", _look("fox", {"neck": ["scarf", 4]}))
	_friend(MOSS, "Moss", _look("rabbit", {"neck": ["scarf", 12], "top": ["tshirt", 14]}))
	Clock.now = Clock.DAY * 0.3
	for scene: String in SCENES:
		if only.is_empty() or scene in only.split(","):
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


func _look(animal: String, wear := {}, more := {}) -> Dictionary:
	var look := Wardrobe.of_animal(animal)
	look.wear = wear
	look.merge(more, true)
	return Wardrobe.tidy(look)


func _friend(id: int, title: String, look: Dictionary) -> void:
	Net.roster[id] = {"name": title, "color": look.fur, "look": {"character": look, "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
	Net.people[id] = {"token": title.sha256_text()}
	Net.roster_changed.emit()


func _put(id: int, at: Vector3, yaw: float) -> Player:
	var p: Player = world.players[id]
	p.held = "hand"
	p.held_item = ""
	p.sitting = false
	p.asleep = false
	p.swimming = false
	p.global_position = at
	p.net_position = at
	p.yaw = yaw
	p.rotation.y = yaw
	p.pitch = 0.0
	return p


func _outside() -> void:
	main.hud._root.hide()
	Controls.clean = true
	me().sitting = false
	me().asleep = false
	me().teleport(PIER + Vector3(0, 0, 14))
	_put(HAZEL, PIER + Vector3(-1.0, 0, 16), 0.0)
	_put(MOSS, PIER + Vector3(1.0, 0, 16), 0.0)


func _own_eyes() -> void:
	Controls.clean = false
	main.hud._root.show()
	UiKit.clear(main.hud._feed)
	me().camera.make_current()


func _beside(from: Vector3, to: Vector3, fov := 40.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)
	cam.make_current()
	cam.reset_physics_interpolation()


func _snap(title: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(title + ".png"))


func _piece(id: int, kind: String, at: Vector3, yaw := 0.0, data := {}) -> Array:
	return [id, kind, Vector3i.ZERO, 0, at, yaw, data]


func _wrapped(item: String, n: int, paper: int, pattern: int, by := "Hazel") -> String:
	var out := Present.pack(item, n, {}, paper, pattern, by.sha256_text(), by)
	Present.learn(out)
	return out


func _standing(id: int, at: Vector3, paper: int, pattern: int, yaw := PI, to := "Moss", by := "Hazel") -> Array:
	return _piece(id, Present.KIND, at, yaw, {"present": _wrapped("honey_biscuit", 3, paper, pattern, by), "for": to.sha256_text() if to else "", "for_name": to, "by": by.sha256_text(), "by_name": by})


# ------------------------------------------------------------------ boxes

func _papers() -> void:
	_outside()
	var rows := []
	for i in 10:
		rows.append(_standing(i + 1, PIER + Vector3(-1.3 + 0.65 * (i % 5), 0, -0.4 + 0.75 * (i / 5)), i, i % 4))
	world.base.load_state(rows)
	_beside(PIER + Vector3(0, 1.5, 3.3), PIER + Vector3(0, 0.2, 0), 42.0)
	await wait(0.4)
	await _snap("papers")


func _patterns() -> void:
	_outside()
	var rows := []
	for i in 4:
		rows.append(_standing(i + 1, PIER + Vector3(-0.84 + 0.56 * i, 0, 0), [2, 5, 6, 3][i], i, PI + 0.35 - i * 0.22))
	world.base.load_state(rows)
	_beside(PIER + Vector3(0, 0.85, 1.75), PIER + Vector3(0, 0.22, 0), 46.0)
	await wait(0.4)
	await _snap("patterns")


func _box() -> void:
	_outside()
	world.base.load_state([_standing(1, PIER, 2, 0, PI + 0.3)])
	_beside(PIER + Vector3(0, 0.62, 1.05), PIER + Vector3(0, 0.23, 0), 40.0)
	await wait(0.4)
	await _snap("box_close")
	_beside(PIER + Vector3(0.05, 1.15, 0.42), PIER + Vector3(0, 0.26, 0), 40.0)
	await _snap("box_top")


func _pack(items: Dictionary) -> void:
	Save.pack = {}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	Save.give(items)


func _own_box() -> void:
	_own_eyes()
	world.base.load_state([])
	_pack({"gift_box": 2, "poppy": 3, "lavender": 2, "honey_biscuit": 5, "shell_table": 0})
	me().teleport(PIER)
	me().yaw = 0.4
	me().pitch = -0.2
	me().hold_item("gift_box")
	await wait(0.6)
	await _snap("own_box")
	await tap("pick_piece")
	await tap("turn")
	await wait(0.3)
	await _snap("own_box_poppy")


func _page() -> void:
	_own_eyes()
	_pack({"gift_box": 2, "poppy": 3, "honey_biscuit": 5, "plank": 12, "charm_star": 1, "bouquet_tulip": 1, "chocolate": 3, "treat": 2, "plush": 1})
	Save.bag = [{"species": 0, "weight": 1.3, "value": 12}, {"species": 3, "weight": 4.2, "value": 40}]
	me().teleport(PIER)
	me().hold_item("gift_box")
	main.hud.panels.open("wrap", 0)
	await wait(0.6)
	await _snap("page")
	main.hud.panels.close()


func _own_present() -> void:
	_own_eyes()
	_pack({"honey_biscuit": 5})
	var mine := Present.pack("honey_biscuit", 3, {}, 2, 3, Present.my_token(), "Clover")
	Save.give({mine: 1})
	me().teleport(PIER)
	me().yaw = 0.4
	me().pitch = 0.1
	me().hold_item(mine)
	await wait(0.6)
	await _snap("own_present")


func _set_down() -> void:
	_own_eyes()
	world.base.load_state([_piece(1, "table", PIER + Vector3(0.9, 0, -1.6)), _standing(2, PIER + Vector3(-0.7, 0, -1.9), 5, 2, PI, "Hazel", "Moss")])
	var mine := Present.pack("honey_biscuit", 3, {}, 2, 3, Present.my_token(), "Clover")
	_pack({mine: 1})
	me().teleport(PIER)
	me().hold_item(mine)
	await get_tree().physics_frame
	face(PIER + Vector3(0.05, 0, -1.6))
	await wait(0.5)
	await _snap("set_down_floor")
	face(PIER + Vector3(0.9, 0.8, -1.5))
	await wait(0.5)
	await _snap("set_down_table")


func _tag() -> void:
	_own_eyes()
	Save.pack = {}
	me().rest_paws()
	world.base.load_state([_standing(1, PIER + Vector3(-0.35, 0, -1.3), 5, 2, PI + 0.2, "Moss", "Hazel"),
		_piece(2, Present.KIND, PIER + Vector3(0.45, 0, -1.3), PI - 0.2, {"present": _wrapped("shell_table", 1, 2, 0), "for": Present.my_token(), "for_name": "Clover", "by": "Hazel".sha256_text(), "by_name": "Hazel"})])
	me().teleport(PIER)
	await get_tree().physics_frame
	face(PIER + Vector3(0.45, 0.2, -1.3))
	await wait(0.5)
	await _snap("tag_yours")
	face(PIER + Vector3(-0.35, 0.2, -1.3))
	await wait(0.5)
	await _snap("tag_other")


# ------------------------------------------------------------------ from paw to paw, and open

func _hand_over() -> void:
	_outside()
	world.base.load_state([])
	_put(HAZEL, PIER + Vector3(-0.62, 0, 0), -PI * 0.5)
	_put(MOSS, PIER + Vector3(0.75, 0, 0), PI * 0.5)
	world.together.hand_over.offers[HAZEL] = {"item": _wrapped("honey_biscuit", 3, 2, 0), "n": 1, "weight": 0.0}
	_beside(PIER + Vector3(-0.1, 1.25, 3.1), PIER + Vector3(0, 0.85, 0), 36.0)
	await wait(0.8)
	await _snap("hand_over")
	world.together.hand_over.offers.clear()
	var p := _put(HAZEL, PIER + Vector3(0, 0, 0), PI)
	p.held = "item"
	p.held_item = _wrapped("honey_biscuit", 3, 6, 3)
	_put(MOSS, PIER + Vector3(0.75, 0, 6), PI * 0.5)
	_beside(PIER + Vector3(0.5, 1.15, 2.2), PIER + Vector3(0, 0.85, 0), 36.0)
	await wait(0.5)
	await _snap("held")


func _strip(title: String, times: Array, size := Vector2i(450, 450)) -> void:
	var sheet := Image.create(size.x * times.size(), size.y, false, Image.FORMAT_RGB8)
	var at := 0.0
	for i in times.size():
		await wait(maxf(0.01, times[i] - at))
		at = times[i]
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		var cut := Rect2i((image.get_width() - image.get_height()) / 2, 0, image.get_height(), image.get_height())
		image = image.get_region(cut)
		image.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * i, 0))
	sheet.save_png(folder.path_join(title + ".png"))


func _unwrap() -> void:
	_outside()
	world.base.load_state([])
	_put(HAZEL, PIER + Vector3(0, 0, 0), PI)
	_put(MOSS, PIER + Vector3(1.3, 0, 0.3), PI * 0.6)
	_beside(PIER + Vector3(-0.5, 1.3, 2.7), PIER + Vector3(0.2, 0.95, 0), 40.0)
	await wait(0.4)
	gifts._popped(HAZEL, _wrapped("honey_biscuit", 3, 2, 0), 0, Vector3.INF, 0.0)
	await _strip("unwrap_paws", [0.3, 0.75, 1.1, 1.65])
	await wait(1.6)


func _unwrap_near() -> void:
	_outside()
	world.base.load_state([])
	_put(HAZEL, PIER + Vector3(0, 0, 0), PI)
	_put(MOSS, PIER + Vector3(1.3, 0, 0.3), PI * 0.6)
	_beside(PIER + Vector3(-0.7, 1.25, 2.9), PIER + Vector3(0.1, 0.65, 0.3), 40.0)
	await wait(0.4)
	gifts._popped(HAZEL, _wrapped("plush", 1, 5, 2), 0, PIER + Vector3(0.0, 0, 0.85), PI)
	await _strip("unwrap_floor", [0.4, 0.72, 1.1, 1.75])
	await wait(1.6)


func _own_unwrap() -> void:
	_own_eyes()
	world.base.load_state([])
	_put(HAZEL, PIER + Vector3(0, 0, -4), PI)
	var it := _wrapped("honey_biscuit", 3, 6, 3)
	_pack({it: 1})
	me().teleport(PIER)
	me().yaw = 0.0
	me().pitch = 0.0
	me().hold_item(it)
	await wait(0.4)
	gifts.open_mine(it)
	await _strip("own_unwrap", [0.3, 0.75, 1.15, 1.9])
	await wait(1.4)
	await _snap("own_unwrap_after")


func _neighbour() -> void:
	_outside()
	world.base.load_state([])
	var site: IsleSite = world.isles.sites[0]
	me().teleport(site.home + Vector3(1.5, 1.2, 1.5))
	await wait(1.2)
	var body := site.actor.critter
	var at := body.global_position
	var ahead := -body.global_basis.z.normalized()
	me().teleport(at + ahead * 2.0 + Vector3.UP * 0.3)
	_beside(at + ahead * 2.6 + ahead.rotated(Vector3.UP, PI * 0.5) * 0.9 + Vector3.UP * 1.3, at + Vector3.UP * 0.95, 40.0)
	gifts._unwrapped("isle", 0, _wrapped("kettle_mint", 3, 6, 3), "And you wrapped it, too. This is just what I like. Thank you.")
	await _strip("islander", [0.35, 0.8, 1.2, 2.2])
	Clock.now = Clock.DAY * 0.3


# ------------------------------------------------------------------ the tree

func _tree() -> void:
	_outside()
	world.base.load_state([_piece(1, WinterTree.KIND, PIER)])
	_beside(PIER + Vector3(0.4, 1.35, 3.3), PIER + Vector3(0, 0.92, 0), 40.0)
	await wait(0.4)
	await _snap("tree_bare")


const HUNG := ["poppy", "honey_biscuit", "sea_glass_blue", "charm_star", "bluebell", "lemon", "sunflower", "chocolate", "charm_heart", "cherry", "tulip", "marshmallow"]


func _tree_things() -> void:
	_outside()
	world.base.load_state([_piece(1, WinterTree.KIND, PIER, 0.3, {"hung": HUNG}), _standing(2, PIER + Vector3(-0.55, 0, 0.55), 2, 0, PI - 0.4), _standing(3, PIER + Vector3(0.2, 0, 0.80), 5, 2, PI + 0.1, "Hazel", "Clover"), _standing(4, PIER + Vector3(0.75, 0, 0.35), 6, 3, PI + 0.7, "", "Clover")])
	_beside(PIER + Vector3(0.35, 1.25, 2.9), PIER + Vector3(0, 0.85, 0), 42.0)
	await wait(0.4)
	await _snap("tree_things")
	_beside(PIER + Vector3(0.15, 0.95, 1.5), PIER + Vector3(0, 0.80, 0), 40.0)
	await _snap("tree_close")


func _tree_night() -> void:
	Clock.now = Clock.DAY * 0.86
	await _tree_things()
	for n: String in ["tree_things", "tree_close"]:
		DirAccess.rename_absolute(folder.path_join(n + ".png"), folder.path_join(n + "_night.png"))
	Clock.now = Clock.DAY * 0.3


# ------------------------------------------------------------------ the cosy things

func _alone(kind: String, data := {}) -> void:
	_outside()
	world.base.load_state([_piece(1, kind, PIER, 0.0, data)])


## The ornaments somebody made at a bench.
func _small() -> void:
	_outside()
	var row := ["pot", "vase", "plush", "moon_lamp", "candle", "figurine"]
	var rows := []
	for i in row.size():
		rows.append(_piece(i + 1, row[i], PIER + Vector3(-0.80 + i * 0.32 + 0.16 * float(i > 2), 0, 0.22 * float(i % 2)), -0.25 if row[i] == "plush" else 0.0, {"flower": "tulip"} if row[i] == "pot" else ({"flower": "poppy"} if row[i] == "vase" else {})))
	world.base.load_state(rows)
	_beside(PIER + Vector3(0.0, 0.75, 1.55), PIER + Vector3(0, 0.20, 0), 46.0)
	await wait(0.6)
	await _snap("small")
	world.base.load_state([_piece(1, "plush", PIER, PI), _piece(2, "vase", PIER + Vector3(0.42, 0, 0)), _piece(3, "candle", PIER + Vector3(-0.36, 0, 0))])
	_beside(PIER + Vector3(0.12, 0.42, 0.95), PIER + Vector3(0, 0.24, 0), 46.0)
	await wait(0.4)
	await _snap("small_close")


func _records() -> void:
	_alone(CosyCorner.RECORDS, {"tune": 1, "since": Clock.now})
	me().teleport(PIER + Vector3(0, 0, 7))
	_beside(PIER + Vector3(0.55, 0.95, 1.55), PIER + Vector3(0, 0.50, 0), 42.0)
	await wait(1.2)
	await _snap("record_player")
	_beside(PIER + Vector3(0.45, 1.35, 0.95), PIER + Vector3(0, 0.30, 0), 42.0)
	await _snap("record_top")
	_beside(PIER + Vector3(-1.2, 0.8, -1.1), PIER + Vector3(0, 0.50, 0), 42.0)
	await _snap("record_back")


func _sit(ids: Array, piece: int) -> void:
	var p: Base.Piece = world.base.pieces[piece]
	var turn := world.together.snug.piece_turn(p)
	for i in ids.size():
		var x := Snug.half(p.kind) * (i * 2 - 1) if ids.size() == 2 else 0.0
		var who := _put(ids[i], Homely.seat_pose(p, world) + Vector3(x, 0, 0).rotated(Vector3.UP, p.yaw), turn)
		who.sitting = true


func _chair() -> void:
	_alone(CosyCorner.CHAIR)
	_beside(PIER + Vector3(1.1, 1.45, 3.1), PIER + Vector3(0, 1.02, 0), 44.0)
	await wait(0.4)
	await _snap("chair")
	_sit([HAZEL], 1)
	world.together.snug.rows[1] = [HAZEL, 0]
	await wait(0.6)
	await _snap("chair_sat")
	_beside(PIER + Vector3(3.2, 1.3, 0.3), PIER + Vector3(0, 1.02, 0), 44.0)
	await _snap("chair_side")
	_beside(PIER + Vector3(-1.9, 1.5, -2.5), PIER + Vector3(0, 1.02, 0), 44.0)
	await _snap("chair_back")
	world.together.snug.rows.clear()


func _nest() -> void:
	_alone(CosyCorner.NEST)
	_beside(PIER + Vector3(0.7, 1.5, 3.0), PIER + Vector3(0, 0.35, 0), 44.0)
	await wait(0.4)
	await _snap("nest")
	_sit([HAZEL, MOSS], 1)
	world.together.snug.rows[1] = [HAZEL, MOSS]
	_beside(PIER + Vector3(0.7, 1.5, 3.4), PIER + Vector3(0, 0.75, 0), 44.0)
	await wait(0.6)
	await _snap("nest_two")
	_beside(PIER + Vector3(3.4, 1.4, 0.9), PIER + Vector3(0, 0.65, 0), 44.0)
	await _snap("nest_side")
	world.together.sweet._tied([Sweet.LEAN, HAZEL, MOSS, Clock.now - 2.0, -1.0, world.together.snug.piece_turn(world.base.pieces[1]), Vector3.ZERO, false])
	await wait(1.0)
	world.together.snug._covered(HAZEL, Clock.now)
	await wait(1.4)
	_beside(PIER + Vector3(0.9, 1.5, 3.2), PIER + Vector3(0, 0.75, 0), 44.0)
	await _snap("nest_lean")
	world.together.sweet._untied(HAZEL, MOSS)
	world.together.snug.rows.clear()


const AT := Vector3i(4, 0, -18)
const MID := Vector3(13.5, 1.3, -52.5)


func _walls(paper := 1) -> Array:
	var rows := []
	var n := 100
	var dress := {"paper1": Vector2i(RoomFinishes.pack(paper, RoomFinishes.PALETTES[paper]), 0), "paper0": Vector2i(RoomFinishes.pack(paper, RoomFinishes.PALETTES[paper]), 0)}
	for x in 2:
		for z in 2:
			rows.append([n, "floor", AT + Vector3i(x, 0, z), 0, Vector3.ZERO, 0.0, {"paper0": Vector2i(RoomFinishes.pack(17, RoomFinishes.PALETTES[17]), 0)}])
			rows.append([n + 1, "roof", AT + Vector3i(x, 1, z), 0, Vector3.ZERO, 0.0, {}])
			n += 2
	rows.append([n, "wall", AT, 3, Vector3.ZERO, 0.0, dress.duplicate()])
	rows.append([n + 1, "round_window", AT + Vector3i(1, 0, 0), 3, Vector3.ZERO, 0.0, dress.duplicate()])
	rows.append([n + 2, "wall", AT, 2, Vector3.ZERO, 0.0, dress.duplicate()])
	rows.append([n + 3, "wall", AT + Vector3i(0, 0, 1), 2, Vector3.ZERO, 0.0, dress.duplicate()])
	rows.append([n + 4, "window", AT + Vector3i(1, 0, 0), 0, Vector3.ZERO, 0.0, dress.duplicate()])
	rows.append([n + 5, "wall", AT + Vector3i(1, 0, 1), 0, Vector3.ZERO, 0.0, dress.duplicate()])
	return rows


func _clock() -> void:
	_outside()
	world.base.load_state(_walls() + [_piece(1, CosyCorner.CLOCK, Vector3(12.0, 2.35, -55.31), 0.0)])
	_beside(Vector3(12.25, 2.9, -53.6), Vector3(12.0, 2.75, -55.4), 40.0)
	await wait(0.5)
	await _snap("clock")
	_beside(Vector3(13.6, 2.6, -54.9), Vector3(12.0, 2.75, -55.35), 40.0)
	await _snap("clock_side")


func _tea() -> void:
	_alone(CosyCorner.TEA, {"cups": 6, "leaf": "kettle_mint"})
	_beside(PIER + Vector3(0.35, 1.35, 1.75), PIER + Vector3(0, 0.62, 0), 44.0)
	await wait(1.0)
	await _snap("tea")
	_beside(PIER + Vector3(0.25, 1.35, 0.95), PIER + Vector3(0, 0.78, 0), 44.0)
	await _snap("tea_top")


func _bottle() -> void:
	_outside()
	world.base.load_state([_piece(1, CosyCorner.BOTTLE, PIER + Vector3(-0.42, 0, 0), 0.0, {"ship": "acorn", "title": "Acorn", "looks": {"hull": 5, "trim": 1, "leaf_tint": 2}, "coat": -1}),
		_piece(2, CosyCorner.BOTTLE, PIER + Vector3(0.42, 0, 0), 0.0, {"ship": "hazelnut", "title": "Pip", "looks": {}, "coat": -1}),
		_piece(3, CosyCorner.BOTTLE, PIER + Vector3(-0.42, 0, -0.6), 0.0, {"ship": "walnut", "title": "Walnut", "looks": {"hull": 12}, "coat": -1}),
		_piece(4, CosyCorner.BOTTLE, PIER + Vector3(0.42, 0, -0.6), 0.0, {"ship": "willow", "title": "Willow", "looks": {}, "coat": -1})])
	_beside(PIER + Vector3(0.0, 0.75, 1.15), PIER + Vector3(0, 0.08, -0.2), 44.0)
	await wait(0.5)
	await _snap("bottles")
	_beside(PIER + Vector3(-0.30, 0.34, 0.62), PIER + Vector3(-0.40, 0.15, 0), 44.0)
	await _snap("bottle_close")


func _wreaths() -> void:
	_outside()
	world.base.load_state(_walls(4))
	var row := Node3D.new()
	world.add_child(row)
	for i in 4:
		var one := MeshInstance3D.new()
		one.mesh = CosyLooks.wreath(i)
		one.material_override = Scenery.material()
		row.add_child(one)
		one.position = Vector3(11.1 + i * 0.84 * 0.95, 2.05, -55.32)
	_beside(Vector3(12.4, 2.5, -53.1), Vector3(12.36, 2.42, -55.4), 44.0)
	await wait(0.5)
	await _snap("wreaths")
	row.queue_free()


func _string_piece(id: int, a: Vector3, b: Vector3, shape: int) -> Array:
	return _piece(id, CosyCorner.LIGHTS, a, 0.0, {"to": b - a, "a": 0, "b": 0, "shape": shape, "on": true})


func _strings() -> void:
	_outside()
	world.base.load_state([_string_piece(1, PIER + Vector3(-1.6, 1.75, 0), PIER + Vector3(1.6, 1.75, 0), 0), _string_piece(2, PIER + Vector3(-1.6, 1.30, 0), PIER + Vector3(1.6, 1.30, 0), 1), _string_piece(3, PIER + Vector3(-1.6, 0.85, 0), PIER + Vector3(1.6, 0.85, 0), 2)])
	_beside(PIER + Vector3(0, 1.25, 3.2), PIER + Vector3(0, 1.05, 0), 44.0)
	await wait(0.5)
	await _snap("strings_day")
	Clock.now = Clock.DAY * 0.80
	await wait(0.6)
	await _snap("strings_dusk")
	Clock.now = Clock.DAY * 0.3


func _deck_dusk() -> void:
	Clock.now = Clock.DAY * 0.775
	_outside()
	world.base.load_state([_piece(1, "flag_post", PIER + Vector3(-1.55, 0, -3)), _piece(2, "flag_post", PIER + Vector3(1.55, 0, -3)), _piece(3, "flag_post", PIER + Vector3(-1.55, 0, 2)), _piece(4, "flag_post", PIER + Vector3(1.55, 0, 2)),
		_string_piece(5, PIER + Vector3(-1.5, 2.2, 2), PIER + Vector3(1.5, 2.2, -3), 0), _string_piece(6, PIER + Vector3(1.5, 2.2, 2), PIER + Vector3(-1.5, 2.2, -3), 2),
		_piece(7, CosyCorner.NEST, PIER + Vector3(0, 0, -1.6)), _piece(8, WinterTree.KIND, PIER + Vector3(1.2, 0, 0.6), 0.4, {"hung": HUNG}), _standing(9, PIER + Vector3(0.45, 0, 0.75), 6, 3, PI - 0.4, "Hazel", "Moss")])
	_sit([HAZEL, MOSS], 7)
	world.together.snug.rows[7] = [HAZEL, MOSS]
	_beside(PIER + Vector3(-0.7, 1.7, 5.2), PIER + Vector3(0.1, 1.15, -0.8), 48.0)
	await wait(0.9)
	await _snap("deck_dusk")
	world.together.snug.rows.clear()
	Clock.now = Clock.DAY * 0.3


## The picture at the top of the website: everybody sits on the right, the download card is on the left.
func _site_top() -> void:
	Clock.now = Clock.DAY * 0.775
	_outside()
	world.base.load_state([_piece(1, "flag_post", PIER + Vector3(-1.55, 0, -3.4)), _piece(2, "flag_post", PIER + Vector3(1.55, 0, -3.4)), _piece(3, "flag_post", PIER + Vector3(-1.55, 0, 1.6)), _piece(4, "flag_post", PIER + Vector3(1.55, 0, 1.6)),
		_string_piece(5, PIER + Vector3(-1.5, 2.2, 1.6), PIER + Vector3(1.5, 2.2, -3.4), 0), _string_piece(6, PIER + Vector3(1.5, 2.2, 1.6), PIER + Vector3(-1.5, 2.2, -3.4), 2),
		_piece(7, CosyCorner.NEST, PIER + Vector3(-0.35, 0, -0.9)), _piece(8, WinterTree.KIND, PIER + Vector3(1.05, 0, -2.1), 0.4, {"hung": HUNG}), _standing(9, PIER + Vector3(0.95, 0, -0.55), 6, 3, PI - 0.4, "Hazel", "Moss")])
	_sit([HAZEL, MOSS], 7)
	world.together.snug.rows[7] = [HAZEL, MOSS]
	_beside(PIER + Vector3(0.2, 1.7, 5.4), PIER + Vector3(-2.0, 1.2, -0.8), 44.0)
	await wait(0.9)
	await _snap("site_top")
	world.together.snug.rows.clear()
	Clock.now = Clock.DAY * 0.3


func _furnished() -> Array:
	var f := 1.3
	return _walls() + [
		_piece(1, CosyCorner.CLOCK, Vector3(12.95, f + 0.98, -55.31)), _piece(2, CosyCorner.WREATH, Vector3(10.72, f + 1.02, -53.3), PI * 0.5),
		_piece(3, CosyCorner.NEST, Vector3(11.55, f, -52.75), PI * 0.5), _piece(4, CosyCorner.TEA, Vector3(11.25, f, -50.95), PI * 0.5, {"cups": 5, "leaf": "kettle_mint"}),
		_piece(5, "table", Vector3(11.45, f, -54.75)), _piece(6, CosyCorner.RECORDS, Vector3(11.20, f + 0.79, -54.75), 0.0, {"tune": 2, "since": Clock.now}), _piece(7, CosyCorner.BOTTLE, Vector3(11.85, f + 0.79, -54.62), 0.1, {"ship": "acorn", "title": "Acorn", "looks": {"hull": 5}, "coat": -1}),
		_piece(8, CosyCorner.CHAIR, Vector3(15.35, f, -54.35), -0.62), _piece(9, WinterTree.KIND, Vector3(15.6, f, -51.6), 0.4, {"hung": HUNG}),
		_standing(10, Vector3(14.85, f, -51.75), 2, 0, PI - 1.0), _standing(11, Vector3(15.0, f, -51.0), 5, 2, PI - 0.4, "Hazel", "Clover"), _standing(12, Vector3(14.95, f, -52.4), 6, 3, PI - 0.6, "", "Clover"),
		_string_piece(13, Vector3(10.64, f + 2.25, -50.4), Vector3(14.0, f + 2.30, -55.36), 0), _string_piece(14, Vector3(14.0, f + 2.30, -55.36), Vector3(16.36, f + 2.2, -50.6), 1),
		_piece(15, "rug", Vector3(13.4, f, -52.6))]


func _room() -> void:
	_outside()
	world.base.load_state(_furnished())
	_beside(Vector3(14.1, 3.15, -48.2), Vector3(13.35, 2.15, -53.6), 58.0)
	await wait(0.9)
	await _snap("room_day")


func _room_evening() -> void:
	Clock.now = Clock.DAY * 0.82
	_outside()
	world.base.load_state(_furnished())
	_sit([HAZEL, MOSS], 3)
	world.together.snug.rows[3] = [HAZEL, MOSS]
	_beside(Vector3(14.1, 3.15, -48.2), Vector3(13.35, 2.15, -53.6), 58.0)
	await wait(1.2)
	await _snap("room_evening")
	world.together.snug.rows.clear()
	Clock.now = Clock.DAY * 0.3


## The words you see when you look at each of them.
func _room_eyes() -> void:
	world.base.load_state(_furnished())
	_own_eyes()
	Save.pack = {}
	me().rest_paws()
	me().teleport(Vector3(13.4, 1.4, -52.6))
	await get_tree().physics_frame
	for look: Array in [["records", Vector3(11.2, 2.3, -54.75)], ["tea", Vector3(11.25, 2.0, -50.95)], ["tree", Vector3(15.3, 2.0, -51.7)], ["clock", Vector3(12.95, 2.68, -55.3)], ["bottle", Vector3(11.85, 2.2, -54.62)], ["chair", Vector3(15.35, 1.9, -54.35)]]:
		face(look[1])
		await wait(0.5)
		await _snap("look_" + look[0])


func _pod() -> void:
	Clock.now = Clock.DAY * 0.3
	_outside()
	var c := Vector3i(8, -3, -22)
	var at := Pieces.center(c)
	world.base.load_state([[1, "pod", c, 0, Vector3.ZERO, 0.0, {}], [2, "pod", c + Vector3i(1, 0, 0), 0, Vector3.ZERO, 0.0, {}],
		_piece(3, WinterTree.KIND, at + Vector3(3.1, 0, -0.5), 0.3, {"hung": HUNG}), _piece(4, CosyCorner.NEST, at + Vector3(-0.1, 0, -0.3)), _standing(5, at + Vector3(2.35, 0, 0.2), 5, 2, PI - 0.4), _piece(6, CosyCorner.TEA, at + Vector3(1.55, 0, -0.85), 0.0, {"cups": 5, "leaf": "daisy"}), _string_piece(7, at + Vector3(-1.2, 1.95, -1.15), at + Vector3(4.1, 1.95, -1.15), 2)])
	me().teleport(at + Vector3(1.0, 0.1, 0.9))
	_beside(at + Vector3(1.6, 1.5, 1.25), at + Vector3(1.4, 0.8, -1.0), 78.0)
	await wait(1.0)
	await _snap("pod")


## Two big heads, hats and all, in the bubble window.
func _bubble() -> void:
	Clock.now = Clock.DAY * 0.3
	_outside()
	var c := Vector3i(8, -3, -22)
	world.base.load_state([[1, "pod", c, 0, Vector3.ZERO, 0.0, {}], [2, "bubble_window", c, 1, Vector3.ZERO, 0.0, {}], [3, "sea_door", c, 3, Vector3.ZERO, 0.0, {}]])
	var seat: Base.Piece = world.base.pieces[2]
	var frame := ReefFittings.seat_frame(world.base, seat)
	me().teleport(Pieces.center(c) + Vector3(0, 0.1, -0.6))
	var pairs := [
		["empty", {}, {}],
		["plain", _look("fox", {"neck": ["scarf", 4]}), _look("rabbit", {"neck": ["scarf", 12]})],
		["hats", _look("dragon", {"hat": ["straw_hat", 10]}, {"body": "ball"}), _look("rhino", {"hat": ["witch_hat", 6]}, {"body": "rounder"})],
		["tutu", _look("human", {"bottom": ["tutu", 9], "back": ["light_wings", 2]}, {"hair": "twin"}), _look("sheep", {"bottom": ["tutu", 4]}, {"horns": "ram"})],
		["antlers", _look("lion", {"back": ["cape", 17]}, {"horns": "antlers"}), _look("cat", {"hat": ["bucket_hat", 10], "top": ["big_hoodie", 9]})],
	]
	for row: Array in pairs:
		if not (row[1] as Dictionary).is_empty():
			_friend(HAZEL, "Hazel", row[1])
			_friend(MOSS, "Moss", row[2])
			var wide := Snug.half_for(seat.kind, world.players[HAZEL]._critter, world.players[MOSS]._critter)
			for i in 2:
				_put([HAZEL, MOSS][i], frame * Vector3(wide * (i * 2 - 1), 0, 0), frame.basis.get_euler().y).sitting = true
		await wait(0.8)
		var title: String = row[0]
		_beside(frame * Vector3(0.0, 1.05, -2.5), frame * Vector3(0, 0.95, 0), 58.0)
		await _snap("bubble_%s_sea" % title)
		_beside(frame * Vector3(0.5, 1.35, 2.0), frame * Vector3(0, 0.8, 0), 62.0)
		await _snap("bubble_%s_room" % title)
		_beside(frame * Vector3(2.4, 1.15, -1.1), frame * Vector3(0.2, 0.9, 0), 58.0)
		await _snap("bubble_%s_side" % title)
	# Leaning on each other, with the blanket.
	_friend(HAZEL, "Hazel", _look("fox", {"neck": ["scarf", 4]}))
	_friend(MOSS, "Moss", _look("rabbit", {"neck": ["scarf", 12]}))
	world.together.snug.rows[2] = [HAZEL, MOSS]
	for i in 2:
		_put([HAZEL, MOSS][i], frame * Vector3(0.56 * (i * 2 - 1), 0, 0), frame.basis.get_euler().y).sitting = true
	world.together.sweet._tied([Sweet.LEAN, HAZEL, MOSS, Clock.now - 2.0, -1.0, frame.basis.get_euler().y, Vector3.ZERO, false])
	await wait(1.0)
	world.together.snug._covered(HAZEL, Clock.now)
	await wait(1.4)
	_beside(frame * Vector3(0.0, 1.05, -2.5), frame * Vector3(0, 0.95, 0), 58.0)
	await _snap("bubble_lean")
	_beside(frame * Vector3(0.5, 1.5, 1.7), frame * Vector3(0, 0.7, -0.2), 62.0)
	await _snap("bubble_lean_room")
	_beside(frame * Vector3(2.4, 1.15, -1.1), frame * Vector3(0.2, 0.7, 0), 58.0)
	await _snap("bubble_lean_side")
	world.together.sweet._untied(HAZEL, MOSS)
	world.together.snug.rows.clear()
	_friend(HAZEL, "Hazel", _look("fox", {"neck": ["scarf", 4]}))
	_friend(MOSS, "Moss", _look("rabbit", {"neck": ["scarf", 12], "top": ["tshirt", 14]}))


# ------------------------------------------------------------------ small things

func _glasses() -> void:
	_outside()
	world.base.load_state([])
	for i in 4:
		var kind: String = ["round_glasses", "sunglasses", "heart_glasses", "round_glasses"][i]
		_friend(HAZEL, "Hazel", _look(["fox", "human", "rabbit", "rhino"][i], {"face": [kind, 6]}))
		_friend(MOSS, "Moss", _look(["cat", "sheep", "dragon", "otter"][i], {"face": [kind, 9]}))
		_put(HAZEL, PIER + Vector3(-0.7, 0, 0), PI * 0.5)
		_put(MOSS, PIER + Vector3(0.7, 0, 0), PI * 0.5)
		_beside(PIER + Vector3(0, 1.25, 2.9), PIER + Vector3(0, 1.0, 0), 40.0)
		await wait(0.5)
		await _snap("glasses_%d" % i)
	_friend(HAZEL, "Hazel", _look("fox", {"neck": ["scarf", 4]}))
	_friend(MOSS, "Moss", _look("rabbit", {"neck": ["scarf", 12], "top": ["tshirt", 14]}))


func _boards() -> void:
	_outside()
	world.base.load_state(_walls(4) + [_piece(1, "trophy", Vector3(11.4, 1.3, -55.24), 0.0, {"species": 0, "weight": 1.4, "who": "Hazel"}), _piece(2, "tool_wall", Vector3(10.76, 1.3, -52.3), PI * 0.5), _piece(3, "trophy", Vector3(13.9, 1.3, -52.6), -0.5, {"species": -1})])
	_beside(Vector3(14.0, 2.9, -50.4), Vector3(11.9, 2.3, -54.2), 58.0)
	await wait(0.5)
	await _snap("boards")


## A Willow at its dock, with nothing on it.
func _houseboat() -> Ship:
	_outside()
	world.base.load_state([])
	Net.set_rule("free_building", true)
	var ship: Ship = null
	for z in range(-19, -10):
		for side: Array in [[Vector3i(-1, 0, z), 0], [Vector3i(1, 0, z), 2]]:
			if ship == null and world.base.why_not(ShipDock.HOUSEBOAT, side[0], side[1]).is_empty():
				me().teleport(Pieces.center(side[0] + Pieces.DIRS[side[1]]) + Vector3(0, 0.05, 0))
				await wait(0.3)
				world.base.build(ShipDock.HOUSEBOAT, side[0], side[1], Vector3.ZERO, 0.0)
				await wait(0.3)
				var dock := world.base.piece_in(Base.key(side[0], 1))
				world.shipyard.buy(dock.id, "build", {})
				await wait(0.3)
				ship = world.shipyard.moored(dock.id)
	ship.build_left = 0.02
	await wait(1.0)
	return ship


## The tree, records and tea on a houseboat's deck.
func _willow() -> void:
	var ship := await _houseboat()
	var y := WillowModel.DECK_Y
	ship.cabin.add(WinterTree.KIND, Vector3i(-1, -1, 0), Vector3(0.95, y, -1.6), 0.3, {"hung": HUNG})
	ship.cabin.add(CosyCorner.RECORDS, Vector3i(-1, -1, 0), Vector3(-0.9, y, -2.0), 0.4, {"tune": 1, "since": Clock.now})
	ship.cabin.add(CosyCorner.TEA, Vector3i(-1, -1, 0), Vector3(-1.1, y, -0.9), 0.4, {"cups": 4, "leaf": "daisy"})
	ship.cabin.add(CosyCorner.NEST, Vector3i(-1, -1, 0), Vector3(0.0, y, 0.75), PI)
	for hour: float in [0.3, 0.84]:
		Clock.now = Clock.DAY * hour
		await wait(0.8)
		_beside(ship._body.global_transform * Vector3(-0.8, y + 2.3, -5.6), ship._body.global_transform * Vector3(0.1, y + 0.4, -0.8), 48.0)
		await _snap("willow_day" if hour < 0.5 else "willow_night")
	Clock.now = Clock.DAY * 0.3
	Net.set_rule("free_building", false)


# ------------------------------------------------------------------ presents aboard

## Somebody on their feet or on a seat aboard: `at` in the ship's space, `turn` from its bow.
func _on_board(ship: Ship, id: int, seat: int, at: Vector3, turn: float, sits := false) -> Player:
	var p := _put(id, ship.to_global(at), ship.rotation.y + turn)
	ship.crew[seat] = id
	world.shipyard.riders[id] = ship
	p.deck.boat = ship
	p.deck.span = ship.deck_span()
	p.deck.up = true
	p.deck.at = at
	p.deck._seen = at
	p.sitting = sits
	return p


func _everybody_off() -> void:
	for ship: Ship in world.shipyard.ships.values():
		ship.crew.fill(0)
	world.shipyard.riders.clear()
	world.shipyard.reset()
	for id: int in [HAZEL, MOSS]:
		world.players[id].deck.sit()
	me().deck.sit()
	Net.set_rule("free_building", false)


func _nest_seat(room: Cabin.Room, side: float) -> Vector3:
	return room.pos + Vector3(side * Snug.half(room.kind), float(Pieces.LIST[room.kind].seat) - 0.34, Homely.SEAT_IN[room.kind]).rotated(Vector3.UP, room.yaw)


func _tagged(to: String, by: String, paper: int, pattern: int) -> Dictionary:
	return {"present": _wrapped("honey_biscuit", 3, paper, pattern, by), "for": Present.my_token() if to == "Clover" else (to.sha256_text() if to else ""), "for_name": to, "by": by.sha256_text(), "by_name": by}


func _aboard(ship: Ship, from: Vector3, to: Vector3, fov: float) -> void:
	_beside(ship.drawn() * from, ship.drawn() * to, fov)


## One roofed corner of the Willow in the evening: a tree, what lies round it, two in the cushions.
func _willow_gifts() -> void:
	var ship := await _houseboat()
	var y := WillowModel.DECK_Y
	var open := GiftsAboard.OPEN
	ship.cabin.add(WinterTree.KIND, open, Vector3(1.0, y, -1.75), 0.3, {"hung": HUNG})
	var nest := ship.cabin.add(CosyCorner.NEST, open, Vector3(-0.55, y, 0.85), PI)
	GiftsAboard.stand(ship, _tagged("Moss", "Hazel", 5, 2), Vector3(0.24, y, -1.66), 0.2)
	GiftsAboard.stand(ship, _tagged("Hazel", "Moss", 2, 0), Vector3(0.32, y, -2.18), 0.05)
	GiftsAboard.stand(ship, _tagged("Clover", "Moss", 7, 1), Vector3(0.62, y, -0.98), 0.4)
	_on_board(ship, HAZEL, 1, _nest_seat(nest, -1.0), nest.yaw + PI, true)
	_on_board(ship, MOSS, 2, _nest_seat(nest, 1.0), nest.yaw + PI, true)
	for hour: float in [0.3, 0.84]:
		Clock.now = Clock.DAY * hour
		await wait(1.0)
		_aboard(ship, Vector3(-1.9, y + 1.9, -4.4), Vector3(0.25, y + 0.45, -0.5), 52.0)
		await _snap("willow_gifts_day" if hour < 0.5 else "willow_gifts_night")
	ship.crew[1] = 0
	_on_board(ship, HAZEL, 1, Vector3(-0.42, y, -2.10), -PI * 0.52)
	_aboard(ship, Vector3(-0.25, y + 1.6, 0.55), Vector3(0.22, y + 0.72, -2.1), 50.0)
	await wait(0.4)
	var mine: Cabin.Room = ship.cabin.rooms.values().filter(func(r: Cabin.Room) -> bool: return r.data.get("for_name", "") == "Hazel")[0]
	gifts._popped(HAZEL, mine.data.present, ship.id, mine.pos, mine.yaw)
	ship.cabin.remove(mine.id)
	await _strip("willow_open", [0.4, 0.75, 1.15, 1.75])
	await wait(1.4)
	_everybody_off()
	Clock.now = Clock.DAY * 0.3


## The round room with everything of ours in it.
func _nut() -> Ship:
	_outside()
	world.base.load_state([])
	Net.set_rule("free_building", true)
	Net.set_rule("free_ideas", true)
	var ship := world.shipyard._new_ship(60, Vector3(16, -7.0, -84), 0.5, Ship.COCONUT)
	ship.berth = Ship.Berth.FREE
	ship.diving = true
	ship.look_finished()
	return ship


func _furnish_nut(ship: Ship) -> Cabin.Room:
	var y := CocoHull.FLOOR
	var open := GiftsAboard.OPEN
	ship.cabin.add("rug", open, Vector3(0.0, y, -0.9), 0.0)
	ship.cabin.add(WinterTree.KIND, open, Vector3(1.5, y, -0.62), 0.3, {"hung": HUNG})
	var nest := ship.cabin.add(CosyCorner.NEST, open, Vector3(-1.38, y, -0.36), PI / 2)
	ship.cabin.add(CosyCorner.RECORDS, open, Vector3(1.75, y, 0.85), -PI / 2 - 0.2, {"tune": 1, "since": Clock.now})
	ship.cabin.add(CosyCorner.TEA, open, Vector3(-1.6, y, 1.34), PI / 2 + 0.4, {"cups": 4, "leaf": "daisy"})
	for one: Array in [["Moss", "Hazel", 5, 2, Vector3(0.78, y, -0.62), 0.35], ["Clover", "Moss", 7, 1, Vector3(1.36, y, -1.40), 0.0], ["Hazel", "Moss", 2, 0, Vector3(0.84, y, -1.20), 0.2], ["", "Clover", 0, 3, Vector3(1.32, y, 0.12), -0.5]]:
		var out: Vector3 = one[4] - Vector3(1.5, y, -0.62)
		GiftsAboard.stand(ship, _tagged(one[0], one[1], one[2], one[3]), one[4], atan2(out.x, out.z) + PI + float(one[5]))
	for room: Cabin.Room in ship.cabin.rooms.values():
		var why := ""
		ship.cabin.rooms.erase(room.id)
		why = ship.cabin.why_not(room.kind, open, room.pos, room.yaw)
		ship.cabin.rooms[room.id] = room
		if why:
			print("NOTE  %s: %s" % [room.kind, why])
	return nest


func _coco() -> void:
	var ship := _nut()
	var y := CocoHull.FLOOR
	var nest := _furnish_nut(ship)
	_on_board(ship, HAZEL, 3, _nest_seat(nest, -1.0), nest.yaw + PI, true)
	_on_board(ship, MOSS, 4, _nest_seat(nest, 1.0), nest.yaw + PI, true)
	for hour: float in [0.84, 0.3]:
		var when := "night" if hour > 0.5 else "day"
		Clock.now = Clock.DAY * hour
		await wait(1.2)
		_aboard(ship, Vector3(-0.42, y + 1.75, 2.75), Vector3(0.22, y + 0.55, -1.2), 74.0)
		await _snap("coco_" + when)
		_aboard(ship, Vector3(-1.7, y + 1.5, -1.9), Vector3(1.0, y + 0.5, 0.0), 74.0)
		await _snap("coco_tree_" + when)
		_aboard(ship, Vector3(1.0, y + 1.45, 0.45), Vector3(-1.4, y + 0.65, -0.4), 70.0)
		await _snap("coco_nest_" + when)
	_aboard(ship, Vector3(5.6, 0.5, -1.0), Vector3(0, -0.1, -0.2), 55.0)
	Clock.now = Clock.DAY * 0.84
	await wait(0.8)
	await _snap("coco_out")
	# What they see from there.
	for id: int in [HAZEL, MOSS]:
		world.players[id].deck.sit()
	var seat := _nest_seat(nest, 1.0)
	for look: Array in [["coco_window", Vector3(2.9, 0.27, 0.05)], ["coco_window_up", Vector3(2.8, 0.30, -1.55)]]:
		_aboard(ship, seat + Vector3(0, 1.02, 0), look[1], 75.0)
		Clock.now = Clock.DAY * 0.3
		await wait(0.6)
		await _snap(look[0])
	_everybody_off()


func _coco_open() -> void:
	var ship := _nut()
	var y := CocoHull.FLOOR
	_furnish_nut(ship)
	Clock.now = Clock.DAY * 0.84
	_on_board(ship, HAZEL, 3, Vector3(0.12, y, -1.55), -PI * 0.62)
	_aboard(ship, Vector3(0.05, y + 1.5, 0.95), Vector3(0.62, y + 0.62, -1.3), 60.0)
	await wait(1.0)
	var one: Cabin.Room = ship.cabin.rooms.values().filter(func(r: Cabin.Room) -> bool: return r.data.get("for_name", "") == "Hazel")[0]
	gifts._popped(HAZEL, one.data.present, ship.id, one.pos, one.yaw)
	ship.cabin.remove(one.id)
	await _strip("coco_open", [0.4, 0.75, 1.15, 1.75])
	await wait(1.4)
	_everybody_off()


## Our own eyes: where one would go, one for us, one for somebody else.
func _coco_eyes() -> void:
	var ship := _nut()
	var y := CocoHull.FLOOR
	_furnish_nut(ship)
	Clock.now = Clock.DAY * 0.84
	ship.crew[5] = 1
	world.shipyard.riders[1] = ship
	await wait(0.4)
	_own_eyes()
	var mine := Present.pack("honey_biscuit", 3, {}, 2, 3, Present.my_token(), "Clover")
	_pack({mine: 1})
	me().hold_item(mine)
	me().deck.stand(Vector3(0.1, y, 0.55), ship)
	await wait(0.4)
	face(ship.to_global(Vector3(0.1, y, -1.2)))
	await wait(6.0)                          # until the name of the place is gone
	await _snap("coco_set_down")
	_pack({})
	me().rest_paws()
	me().deck.at = Vector3(0.55, y, 0.15)
	await wait(0.2)
	face(ship.to_global(Vector3(1.32, y + 0.2, 0.12)))
	await wait(0.6)
	await _snap("coco_anyone")
	me().deck.at = Vector3(0.3, y, -1.75)
	await wait(0.2)
	face(ship.to_global(Vector3(1.36, y + 0.2, -1.40)))
	await wait(0.6)
	await _snap("coco_yours")
	me().deck.at = Vector3(-0.35, y, -0.5)
	await wait(0.2)
	face(ship.to_global(Vector3(0.78, y + 0.2, -0.62)))
	await wait(0.6)
	await _snap("coco_other")
	_outside()
	_everybody_off()


## The hanging chair and the ship in its bottle.
## An evening in the round room: fairy lights along the wall, a fish clock, somebody in the swing.
func _coco_lights() -> void:
	var ship := _nut()
	var y := CocoHull.FLOOR
	var open := GiftsAboard.OPEN
	Clock.now = Clock.DAY * 0.80
	ship.cabin.add("rug", open, Vector3(0.0, y, -0.9), 0.0)
	var chair := ship.cabin.add(CosyCorner.CHAIR, open, Vector3(-1.02, y, -0.5), PI / 2)
	ship.cabin.add(CosyCorner.TEA, open, Vector3(-1.6, y, 1.34), PI / 2 + 0.4, {"cups": 4, "leaf": "daisy"})
	ship.cabin.add(CosyCorner.RECORDS, open, Vector3(1.75, y, 0.85), -PI / 2 - 0.2, {"tune": 1, "since": Clock.now})
	var eye := Vector3(0, 0.2, 0)
	for ends: Array in [[Vector3(-1.0, 0.36, 0.95), Vector3(-1.0, 0.44, -0.72), 0], [Vector3(0.85, 0.46, 1.5), Vector3(-0.85, 0.46, 1.5), 1], [Vector3(1.0, 0.36, 0.95), Vector3(1.0, 0.44, -0.72), 2]]:
		var a := ShipWalls.on_hull(eye, (ends[0] as Vector3).normalized())
		var b := ShipWalls.on_hull(eye, (ends[1] as Vector3).normalized())
		print("NOTE  string: %s" % ShipLights.why_not(ship.cabin, a, b - a))
		ship.cabin.add(FairyLights.KIND, open, a, 0.0, {"to": b - a, "shape": ends[2], "on": true})
	var wall := ShipWalls.on_hull(eye, Vector3(-0.42, 0.05, 1.5).normalized())
	print("NOTE  clock: %s" % ship.cabin.why_not(CosyCorner.CLOCK, open, wall, 0.0))
	ship.cabin.add(CosyCorner.CLOCK, open, wall, 0.0)
	_on_board(ship, MOSS, 4, chair.pos + Vector3(0, float(Pieces.LIST[chair.kind].seat) - 0.34, Homely.SEAT_IN[chair.kind]).rotated(Vector3.UP, chair.yaw), chair.yaw + PI, true)
	_aboard(ship, Vector3(1.40, y + 1.58, -1.75), Vector3(-0.35, y + 1.08, 1.2), 74.0)
	await wait(1.4)
	await _snap("coco_lights")
	_aboard(ship, Vector3(0.45, y + 1.45, 1.25), Vector3(-1.35, y + 1.15, -0.45), 74.0)
	await wait(0.4)
	await _snap("coco_lights_swing")
	_everybody_off()


func _coco_chair() -> void:
	var ship := _nut()
	var y := CocoHull.FLOOR
	var open := GiftsAboard.OPEN
	Clock.now = Clock.DAY * 0.3
	var chair := ship.cabin.add(CosyCorner.CHAIR, open, Vector3(-1.02, y, -0.5), PI / 2)
	ship.cabin.add("shell_table", open, Vector3(1.55, y, -0.4), PI / 2)
	ship.cabin.add("lamp", open, Vector3(1.75, y, 0.8), 0.0)
	var data := {}
	CosyCorner.show_ship(world, data, false)
	ship.cabin.add(CosyCorner.BOTTLE, open, Vector3(1.5, y + 0.82, -0.4), -PI / 2, data)
	print("NOTE  chair: %s" % ship.cabin.why_not(CosyCorner.CHAIR, open, chair.pos + Vector3(0, 0, 0.01), chair.yaw))
	_on_board(ship, MOSS, 4, chair.pos + Vector3(0, float(Pieces.LIST[chair.kind].seat) - 0.34, Homely.SEAT_IN[chair.kind]).rotated(Vector3.UP, chair.yaw), chair.yaw + PI, true)
	_aboard(ship, Vector3(1.2, y + 1.55, 1.7), Vector3(-0.8, y + 1.0, -0.5), 72.0)
	await wait(1.4)
	await _snap("coco_chair")
	_aboard(ship, Vector3(0.75, y + 1.15, -0.1), Vector3(1.5, y + 0.92, -0.4), 45.0)
	await wait(0.4)
	await _snap("coco_bottle")
	_everybody_off()
