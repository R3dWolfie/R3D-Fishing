extends Bot
## tools/shots.sh /folder couple[:name,name]: what two people who are fond of each other do, from
## beside, from the front and from your own eyes. The friends are made up here.

const PIER := Vector3(0.0, Scenery.DECK, -52.0)
const HAZEL := 2
const MOSS := 3
const SCENES := ["asks", "walk", "walk_own", "walk_looks", "kiss", "own_nose", "seats", "lean", "blanket", "lean_own", "edge", "bed", "dance", "dance_own", "float", "things", "worn", "jar", "picnic", "note", "carve", "lanterns", "keep", "page", "hearts", "ears", "boat"]

var folder := ""
var only := ""
var cam := Camera3D.new()
var sweet: Sweet
var snug: Snug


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
	Net.play_solo()
	await get_tree().process_frame
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	world.neighbours.set_physics_process(false)
	world.add_child(cam)
	cam.far = 900.0
	sweet = world.together.sweet
	snug = world.together.snug
	_friend(HAZEL, "Hazel", _look("fox", {"neck": ["scarf", 4]}))
	_friend(MOSS, "Moss", _look("rabbit", {"neck": ["scarf", 12], "top": ["tshirt", 14]}))
	Clock.now = Clock.DAY * 0.3
	for scene: String in SCENES:
		if only.is_empty() or scene in only.split(","):
			await call("_" + scene)
			_apart()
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
	Net.roster_changed.emit()


func _put(id: int, at: Vector3, yaw: float) -> Player:
	var p: Player = world.players[id]
	p.held = "hand"
	p.sitting = false
	p.asleep = false
	p.swimming = false
	p.global_position = at
	p.net_position = at
	p.yaw = yaw
	p.rotation.y = yaw
	p.pitch = 0.0
	return p


func _tie(kind: int, a: int, b: int, ago := 0.0, turn := 0.0, spot := Vector3.ZERO, side := -1.0) -> Sweet.Tie:
	sweet._tied([kind, a, b, Clock.now - ago, side, turn, spot, false])
	return sweet.tie_of(a)


func _apart() -> void:
	for tie: Sweet.Tie in sweet.ties.duplicate():
		sweet._untied(tie.a, tie.b)
	sweet.asks.clear()
	snug.rows.clear()
	snug.edges.clear()
	snug._mine = 0
	await wait(0.4)


func _outside() -> void:
	main.hud._root.hide()
	Controls.clean = true
	me().sitting = false
	me().asleep = false
	me().teleport(PIER + Vector3(0, 0, 14))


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


## Several moments in one picture, left to right.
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


# ------------------------------------------------------------------ asking

func _asks() -> void:
	_outside()
	_put(HAZEL, PIER + Vector3(-0.85, 0, 0), -PI * 0.5)
	_put(MOSS, PIER + Vector3(0.85, 0, 0), PI * 0.5)
	_beside(PIER + Vector3(-0.4, 1.35, 3.6), PIER + Vector3(0, 0.85, 0), 36.0)
	await wait(0.3)
	var sheet: Array = []
	for what: int in [Sweet.WALK, Sweet.KISS, Sweet.DANCE]:
		sweet._asked(HAZEL, what, MOSS, Clock.now, "")
		await wait(0.9)
		await _snap("ask_%d" % what)


# ------------------------------------------------------------------ paw in paw

## Two of them walking along the pier, the second one a tenth of a second behind, as over the net.
func _stroll(seconds: float, speed := 4.0, turn := 0.0) -> void:
	var a: Player = world.players[HAZEL]
	var b: Player = world.players[MOSS]
	var dir := Vector3.FORWARD.rotated(Vector3.UP, turn)
	var left := seconds
	while left > 0.0:
		var dt := get_physics_process_delta_time()
		left -= dt
		a.net_position += dir * speed * dt
		b.net_position = b.net_position.lerp(a.net_position + sweet._beside(sweet.tie_of(HAZEL)) - dir * speed * 0.12, 0.3)
		await get_tree().physics_frame


func _walk() -> void:
	_outside()
	_put(HAZEL, PIER + Vector3(0.6, 0, 6), 0.0)
	_put(MOSS, PIER + Vector3(-0.6, 0, 6), 0.0)
	_tie(Sweet.WALK, HAZEL, MOSS)
	await wait(0.5)
	_beside(PIER + Vector3(0, 1.3, 2.0), PIER + Vector3(0, 0.8, 6), 40.0)
	await _snap("walk_front")
	_beside(PIER + Vector3(0, 1.6, 9.8), PIER + Vector3(0, 0.75, 6), 40.0)
	await _snap("walk_back")
	_beside(PIER + Vector3(-3.6, 1.3, 1.6), PIER + Vector3(0, 0.75, 3.0), 44.0)
	await _stroll(0.62)
	await _snap("walk_step1")
	_beside(PIER + Vector3(0.8, 1.2, -2.6), PIER + Vector3(0, 0.75, 1.6), 44.0)
	await _stroll(0.3)
	await _snap("walk_step2")
	# Standing still and looking at each other.
	world.players[HAZEL].yaw = PI * 0.4
	world.players[MOSS].yaw = -PI * 0.4
	await wait(0.7)
	var at: Vector3 = (world.players[HAZEL].global_position + world.players[MOSS].global_position) * 0.5
	_beside(at + Vector3(0.6, 1.0, -3.4), at + Vector3.UP * 0.75, 40.0)
	await wait(0.1)
	await _snap("walk_look")


func _walk_own() -> void:
	_own_eyes()
	me().teleport(PIER + Vector3(0, 0, 5))
	me().yaw = 0.0
	me().pitch = -0.1
	me().rest_paws()
	_put(HAZEL, PIER + Vector3(-1.1, 0, 5), 0.0)
	_tie(Sweet.WALK, 1, HAZEL)
	await wait(0.7)
	await _snap("own_walk")
	me().yaw = 0.95
	me().pitch = -0.35
	await wait(0.4)
	await _snap("own_walk_look")
	me().yaw = 0.75
	me().pitch = -0.85
	await wait(0.4)
	await _snap("own_walk_down")


## Everybody else's ears, wings, hats and bellies.
func _walk_looks() -> void:
	_outside()
	var pairs := [
		[_look("dragon", {"hat": ["witch_hat", 6]}, {"body": "ball"}), _look("cat", {"hat": ["straw_hat", 10], "top": ["big_hoodie", 9]}, {"body": "slim"})],
		[_look("rhino", {"back": ["backpack", 12]}, {"body": "rounder"}), _look("human", {"bottom": ["tutu", 9], "back": ["light_wings", 2]}, {"hair": "twin"})],
		[_look("sheep", {"top": ["overalls", 13]}, {"horns": "ram"}), _look("lion", {"back": ["cape", 17]}, {"horns": "antlers"})],
	]
	for i in pairs.size():
		_friend(HAZEL, "Hazel", pairs[i][0])
		_friend(MOSS, "Moss", pairs[i][1])
		_put(HAZEL, PIER + Vector3(0.6, 0, 6), 0.0)
		_put(MOSS, PIER + Vector3(-0.6, 0, 6), 0.0)
		_tie(Sweet.WALK, HAZEL, MOSS)
		await wait(0.6)
		_beside(PIER + Vector3(0, 1.3, 1.7), PIER + Vector3(0, 0.85, 6), 40.0)
		await _snap("walk_looks%d" % i)
		_apart()
		await wait(0.4)
		var dir := PI * 0.5
		_put(HAZEL, PIER + Vector3(-0.7, 0, 6), -PI * 0.5)
		_put(MOSS, PIER + Vector3(0.7, 0, 6), PI * 0.5)
		_beside(PIER + Vector3(0, 1.1, 9.6), PIER + Vector3(0, 0.9, 6), 36.0)
		_tie(Sweet.KISS, HAZEL, MOSS, 0.0, -PI * 0.5)
		await wait(1.15)
		await _snap("kiss_looks%d" % i)
		await wait(2.0)
	_friend(HAZEL, "Hazel", _look("fox", {"neck": ["scarf", 4]}))
	_friend(MOSS, "Moss", _look("rabbit", {"neck": ["scarf", 12], "top": ["tshirt", 14]}))


# ------------------------------------------------------------------ noses

func _kiss() -> void:
	_outside()
	_put(HAZEL, PIER + Vector3(-0.8, 0, 0), -PI * 0.5)
	_put(MOSS, PIER + Vector3(0.8, 0, 0), PI * 0.5)
	_beside(PIER + Vector3(0.0, 1.15, 3.5), PIER + Vector3(0, 0.95, 0), 36.0)
	_tie(Sweet.KISS, HAZEL, MOSS, 0.0, -PI * 0.5)
	await _strip("kiss", [0.4, 0.95, 1.3, 2.0])
	await wait(1.0)
	_put(HAZEL, PIER + Vector3(-0.8, 0, 0), -PI * 0.5)
	_put(MOSS, PIER + Vector3(0.8, 0, 0), PI * 0.5)
	_beside(PIER + Vector3(2.6, 1.6, 2.6), PIER + Vector3(0, 0.95, 0), 36.0)
	_tie(Sweet.KISS, HAZEL, MOSS, 0.0, -PI * 0.5)
	await wait(1.1)
	await _snap("kiss_front")
	await wait(2.0)


func _own_nose() -> void:
	_own_eyes()
	me().teleport(PIER)
	me().yaw = 0.0
	_put(HAZEL, PIER + Vector3(0, 0, -1.6), PI)
	sweet._asked(HAZEL, Sweet.KISS, 1, Clock.now, "")
	await wait(0.6)
	face(world.players[HAZEL].global_position + Vector3.UP * 1.0)
	await wait(0.2)
	await _snap("own_asked")
	sweet.asks.clear()
	_tie(Sweet.KISS, HAZEL, 1, 0.0, PI)
	await wait(1.1)
	await _snap("own_kiss")
	await wait(2.2)


# ------------------------------------------------------------------ side by side

func _seat(kind: String, id: int, at: Vector3, yaw := 0.0, data := {}) -> Array:
	return [id, kind, Vector3i.ZERO, 0, at, yaw, data]


func _sit_two(id: int) -> void:
	var piece: Base.Piece = world.base.pieces[id]
	snug.rows[id] = [HAZEL, MOSS]
	var turn := world.together.snug.piece_turn(piece)
	for i in 2:
		var who: int = [HAZEL, MOSS][i]
		var x := Snug.half(piece.kind) * (i * 2 - 1)
		var at := Homely.seat_pose(piece, world) if piece.kind in Homely.SEAT_IN or piece.kind in RoomFurniture.SEAT_IN else piece.pos + Vector3(0, float(Pieces.LIST[piece.kind].seat) - 0.34, 0.02).rotated(Vector3.UP, piece.yaw)
		var p := _put(who, at + Vector3(x, 0, 0).rotated(Vector3.UP, piece.yaw), turn)
		p.sitting = true


func _seats() -> void:
	_outside()
	world.base.load_state([_seat("sofa", 1, PIER + Vector3(0, 0, 0)), _seat("bench", 2, PIER + Vector3(0, 0, 4), PI), _seat("porch_swing", 3, PIER + Vector3(0, 0, 8)), _seat("hammock", 4, PIER + Vector3(0, 0, -5))])
	for spec: Array in [["sofa", 1], ["bench", 2], ["swing", 3], ["hammock", 4]]:
		_sit_two(spec[1])
		var at: Vector3 = world.base.pieces[spec[1]].pos
		_beside(at + Vector3(0.5, 1.5, 3.6), at + Vector3(0, 0.9, 0), 42.0)
		await wait(0.5)
		await _snap("seat_%s" % spec[0])
		_tie(Sweet.LEAN, HAZEL, MOSS)
		await wait(0.9)
		await _snap("lean_%s" % spec[0])
		_apart()
		await wait(0.5)


func _lean() -> void:
	_outside()
	world.base.load_state([_seat("sofa", 1, PIER)])
	_sit_two(1)
	_tie(Sweet.LEAN, HAZEL, MOSS)
	await wait(1.0)
	_beside(PIER + Vector3(0, 1.35, 3.0), PIER + Vector3(0, 1.0, 0), 36.0)
	await _snap("lean_front")
	_beside(PIER + Vector3(2.2, 1.6, 2.0), PIER + Vector3(0, 1.0, 0), 36.0)
	await _snap("lean_side")


func _blanket() -> void:
	_outside()
	world.base.load_state([_seat("sofa", 1, PIER)])
	_sit_two(1)
	var tie := _tie(Sweet.LEAN, HAZEL, MOSS)
	snug._covered(HAZEL, Clock.now - 1.0)
	snug._stirred = {HAZEL: [world.players[HAZEL].yaw, 0.0, Clock.now - 40.0], MOSS: [world.players[MOSS].yaw, 0.0, Clock.now - 40.0]}
	await wait(1.2)
	_beside(PIER + Vector3(0, 1.35, 3.0), PIER + Vector3(0, 0.9, 0), 38.0)
	await _snap("blanket_front")
	tie.set_meta("cover", Clock.now - 40.0)
	await wait(1.6)
	_beside(PIER + Vector3(2.0, 1.7, 2.4), PIER + Vector3(0, 0.9, 0), 38.0)
	await _snap("blanket_doze")


func _lean_own() -> void:
	_own_eyes()
	_put(MOSS, PIER + Vector3(0, 0, 13), 0.0)
	world.base.load_state([_seat("sofa", 1, PIER)])
	me().teleport(PIER + Vector3(0.4, 0, 1.4))
	await wait(0.2)
	me().sit(world.base.pieces[1])
	await wait(0.2)
	snug.rows[1] = [HAZEL, 1]
	var p := _put(HAZEL, Homely.seat_pose(world.base.pieces[1], world) + Vector3(-0.56, 0, 0), PI)
	p.sitting = true
	await wait(0.6)
	_tie(Sweet.LEAN, HAZEL, 1)
	await wait(0.8)
	me().pitch = -0.15
	me().yaw = PI + 0.0
	await wait(0.3)
	await _snap("own_lean")
	me().yaw = PI - 0.75
	me().pitch = -0.1
	await wait(0.3)
	await _snap("own_lean_look")
	snug._covered(HAZEL, Clock.now)
	await wait(1.0)
	me().yaw = PI
	me().pitch = -0.5
	await wait(0.2)
	await _snap("own_blanket")
	me().stand_up()


func _edge() -> void:
	_own_eyes()
	world.base.load_state([])
	me().teleport(Vector3(1.35, Scenery.DECK + 0.02, -58))
	me().yaw = -PI * 0.5
	me().pitch = -0.9
	me().hold("rod")
	await wait(0.5)
	await _snap("own_edge")
	var found := snug._find_edge(me())
	print("NOTE edge ", found)
	if found.is_empty():
		return
	_outside()
	var out := Vector3.FORWARD.rotated(Vector3.UP, found.turn)
	var right := out.rotated(Vector3.UP, -PI * 0.5)
	snug._edge_of(HAZEL, found.at, found.turn, true)
	snug._edge_of(MOSS, found.at + right * 1.1, found.turn, true)
	_put(HAZEL, found.at, found.turn).sitting = true
	_put(MOSS, found.at + right * 1.1, found.turn).sitting = true
	await wait(0.4)
	var mid: Vector3 = found.at + right * 0.55
	_beside(mid + out * 3.4 + Vector3(0, 0.9, 0) + right * 0.6, mid + Vector3.UP * 0.6, 40.0)
	await _snap("edge_front")
	_tie(Sweet.LEAN, HAZEL, MOSS)
	Clock.now = Clock.DAY * 0.485
	await wait(1.0)
	_beside(mid - out * 3.2 + Vector3(0, 1.5, 0) - right * 0.8, mid + Vector3.UP * 0.8 + out * 1.0, 46.0)
	await _snap("edge_back")
	Clock.now = Clock.DAY * 0.3


func _bed() -> void:
	_outside()
	world.base.load_state([_seat("big_bed", 1, PIER), _seat("bed", 2, PIER + Vector3(0, 0, 4))])
	_beside(PIER + Vector3(2.4, 2.1, 3.0), PIER + Vector3(0, 0.5, -0.1), 40.0)
	await wait(0.4)
	await _snap("bed_empty")
	snug.rows = {1: [HAZEL, MOSS], 2: [1, 0]}
	for who: int in [HAZEL, MOSS]:
		_put(who, PIER + Vector3(0, 0.5, 0), 0.7).asleep = true
	await wait(0.9)
	await _snap("bed_two")
	_beside(PIER + Vector3(0.0, 2.9, 1.3), PIER + Vector3(0, 0.6, -0.2), 46.0)
	await _snap("bed_above")
	_beside(PIER + Vector3(-2.9, 1.5, -0.9), PIER + Vector3(0, 0.7, -0.3), 40.0)
	await _snap("bed_left")
	world.players[HAZEL].asleep = false
	world.players[HAZEL].net_position = PIER + Vector3(0, 0, 13)
	snug.rows = {1: [0, MOSS], 2: [HAZEL, 0]}
	_put(HAZEL, PIER + Vector3(0, 0.5, 4), 0.0).asleep = true
	await wait(0.6)
	_beside(PIER + Vector3(2.4, 2.1, 3.0), PIER + Vector3(0, 0.5, -0.1), 40.0)
	await _snap("bed_one")
	_beside(PIER + Vector3(2.0, 1.9, 6.6), PIER + Vector3(0, 0.5, 3.9), 40.0)
	await _snap("bed_narrow")
	world.players[HAZEL].asleep = false
	world.players[MOSS].asleep = false


# ------------------------------------------------------------------ dancing, floating

func _dance() -> void:
	_outside()
	world.base.load_state([])
	_put(HAZEL, PIER + Vector3(-0.7, 0, 0), -PI * 0.5)
	_put(MOSS, PIER + Vector3(0.7, 0, 0), PI * 0.5)
	var tie := _tie(Sweet.DANCE, HAZEL, MOSS, 0.0, -PI * 0.5, PIER)
	_beside(PIER + Vector3(0.0, 1.3, 4.0), PIER + Vector3(0, 0.9, 0), 38.0)
	await _strip("dance", [0.8, 2.6, 4.4, 6.2])
	sweet._twirled(HAZEL, Clock.now)
	await _strip("twirl", [0.35, 0.7, 1.05, 1.5])


func _dance_own() -> void:
	_own_eyes()
	me().teleport(PIER + Vector3(0, 0, 0.6))
	me().yaw = 0.0
	me().pitch = -0.2
	_put(MOSS, PIER + Vector3(0, 0, 13), 0.0)
	_put(HAZEL, PIER + Vector3(0, 0, -0.7), PI)
	_tie(Sweet.DANCE, 1, HAZEL, 0.0, 0.0, PIER)
	await wait(1.6)
	await _snap("own_dance")


func _float() -> void:
	_outside()
	var at := Vector3(7.0, 0, -60)
	for i in 2:
		var p := _put([HAZEL, MOSS][i], at + Vector3(-0.6 + 1.2 * i, -1.0, 0), 0.0)
		p.swimming = true
	_tie(Sweet.WALK, MOSS, HAZEL)
	_beside(at + Vector3(0.9, 1.7, -3.0), at + Vector3(0, 0.0, 0.2), 44.0)
	await wait(2.4)
	await _snap("float")
	_beside(at + Vector3(3.0, 0.8, -1.6), at + Vector3(0, 0.0, 0.2), 44.0)
	await _snap("float_side")
	for id: int in [HAZEL, MOSS]:
		world.players[id].swimming = false


# ------------------------------------------------------------------ what they give and leave

func _pair_up(days := 12, word := 0) -> void:
	var row := {"id": "ab".repeat(12), "a": Pairs.my_token(), "b": "cd".repeat(32), "an": "Clover", "bn": "Hazel", "ga": "woven_bracelet", "gb": "heart_locket", "word": word, "since": Pairs.now() - days * 86400}
	Save.pair = row
	var kept := row.duplicate()
	kept["ok"] = true
	world.together.pairs.book = {row.id: kept}
	world.together.pairs.mates = {1: HAZEL, HAZEL: 1}


func _things() -> void:
	_outside()
	world.base.load_state([_seat("table", 1, PIER), _seat("table", 2, PIER + Vector3(1.5, 0, 0)), _seat("table", 3, PIER + Vector3(-1.5, 0, 0)),
		_seat("jug_of", 4, PIER + Vector3(-1.85, 0.79, 0)), _seat("jug_of_sunflower", 5, PIER + Vector3(-1.2, 0.79, 0)), _seat("jug_of_lavender", 6, PIER + Vector3(-0.55, 0.79, 0)), _seat("jug_of_poppy", 7, PIER + Vector3(0.05, 0.79, 0))])
	_beside(PIER + Vector3(0, 1.55, 2.6), PIER + Vector3(-0.4, 1.1, 0), 44.0)
	var x := 0.6
	var nodes: Array = []
	for id: String in ["woven_bracelet", "heart_locket", "note_paper", "lantern_pair", "bouquet"]:
		var mi := MeshInstance3D.new()
		mi.mesh = Items.mesh_of(id)
		mi.material_override = Scenery.material()
		mi.scale = Vector3.ONE * 0.36
		world.add_child(mi)
		mi.global_position = PIER + Vector3(x, 0.98, 0.1)
		mi.rotation = Vector3(0.35, 0.2, 0)
		nodes.append(mi)
		x += 0.38
	await wait(0.4)
	await _snap("things")
	for mi: Node in nodes:
		mi.queue_free()


func _worn() -> void:
	_outside()
	world.base.load_state([])
	_friend(HAZEL, "Hazel", _look("fox", {"hands": ["pair_bracelet", 23], "neck": ["pair_locket", 9]}))
	_friend(MOSS, "Moss", _look("rabbit", {"hands": ["pair_bracelet", 20], "neck": ["pair_locket", 20], "top": ["tshirt", 14]}))
	_put(HAZEL, PIER + Vector3(-0.6, 0, 0), PI)
	_put(MOSS, PIER + Vector3(0.6, 0, 0), PI)
	_beside(PIER + Vector3(-0.8, 1.0, 3.0), PIER + Vector3(0, 0.75, 0), 38.0)
	await wait(0.4)
	await _snap("worn")


func _jar() -> void:
	_own_eyes()
	_pair_up(23)
	world.base.load_state([_seat("table", 1, PIER + Vector3(0, 0, -1.4)), _seat("heart_jar", 2, PIER + Vector3(-0.35, 0.79, -1.3), 0.0, {"id": "ab".repeat(12), "names": ["Clover", "Hazel"], "since": Pairs.now() - 23 * 86400, "word": 0}),
		_seat("heart_jar", 3, PIER + Vector3(0.35, 0.79, -1.3), 0.0, {"id": "ee".repeat(12), "names": ["Moss", "Fern"], "since": Pairs.now() - 300 * 86400, "word": 2})])
	_put(HAZEL, PIER + Vector3(0, 0, 14), PI)
	_put(MOSS, PIER + Vector3(1, 0, 14), PI)
	me().teleport(PIER)
	face(PIER + Vector3(-0.35, 1.0, -1.3))
	await wait(0.5)
	await _snap("jar")


func _picnic() -> void:
	_outside()
	var at := Vector3(6.5, 0, -30)
	at.y = world.terrain.height(at.x, at.z)
	for i in 40:
		if at.y > 0.6:
			break
		at.z += 1.0
		at.y = world.terrain.height(at.x, at.z)
	world.base.load_state([_seat(Picnic.KIND, 1, at, 0.0, {"plates": {0: "pancakes", 1: "pancakes"}} if Cookbook.serving("pancakes") else {})])
	_put(HAZEL, PIER + Vector3(0, 0, 14), PI)
	_put(MOSS, PIER + Vector3(1, 0, 14), PI)
	_beside(at + Vector3(1.5, 1.8, -2.9), at + Vector3(0, 0.2, 0), 44.0)
	await wait(0.4)
	await _snap("picnic_empty")
	snug.rows[1] = [HAZEL, MOSS]
	for i in 2:
		var p := _put([HAZEL, MOSS][i], at + Vector3(-Picnic.SIDE + i * 2 * Picnic.SIDE, -0.10, Picnic.BACK), 0.0)
		p.sitting = true
	await wait(0.5)
	await _snap("picnic")
	_beside(at + Vector3(-1.9, 1.5, 3.3), at + Vector3(0, 0.3, 0), 44.0)
	await _snap("picnic_back")
	_beside(at + Vector3(3.6, 0.55, 0.2), at + Vector3(0, 0.35, 0), 40.0)
	await _snap("picnic_side")


func _note() -> void:
	_own_eyes()
	_pair_up()
	world.base.load_state([_seat("chest", 1, PIER + Vector3(0, 0, -1.7)), _seat("big_bed", 2, PIER + Vector3(0, 0, -4.6))])
	_put(HAZEL, PIER + Vector3(0, 0, 14), PI)
	_put(MOSS, PIER + Vector3(1, 0, 14), PI)
	me().teleport(PIER)
	await wait(0.3)
	var notes := world.together.notes
	notes._hang(1, {"piece": 1, "at": Vector3(0.05, 0.45, 0.36), "n": Vector3(0, 0, 1), "from": "Hazel", "name": "Clover", "text": "Gone to catch us supper. The kettle is on. Yours, always", "mine": false, "yours": true})
	notes._hang(2, {"piece": 2, "at": Vector3(-0.5, 0.72, -0.6), "n": Vector3(0, 1, 0), "from": "Hazel", "name": "Clover", "text": "Sleep well", "mine": false, "yours": true})
	face(PIER + Vector3(0.05, 0.45, -1.33))
	await wait(1.2)
	await _snap("note")
	Save.give({"note_paper": 3})
	me().hold_item("note_paper")
	notes._gone(1)
	await wait(0.5)
	await _snap("note_hold")
	main.hud.panels.open("note", 1)
	await wait(0.4)
	await _snap("note_page")
	main.hud.panels.close()
	Save.pack.erase("note_paper")
	notes._gone(2)


func _carve() -> void:
	_own_eyes()
	_pair_up()
	world.base.load_state([])
	var woods := world.harvest
	var best := -1
	for i in woods.kinds.size():
		if woods.kinds[i] == "palm" and woods.is_there(i) and (best < 0 or woods.spots[i].distance_to(PIER) < woods.spots[best].distance_to(PIER)):
			best = i
	print("NOTE palm ", best, " ", Harvest.KINDS.keys())
	if best < 0:
		return
	var foot := woods.spots[best]
	var out := (PIER - foot)
	out.y = 0
	out = out.normalized()
	var stand := foot + out * 1.55
	stand.y = world.terrain.height(stand.x, stand.z) + 0.05
	me().teleport(stand)
	Save.tools.append("axe")
	me().hold("axe")
	await wait(0.3)
	face(foot + Vector3.UP * 1.25)
	await wait(0.4)
	await _snap("carve_before")
	print("NOTE aim ", world.together.carvings._aim)
	await tap("pick_piece")
	await wait(1.2)
	print("NOTE cut ", world.together.carvings.cut)
	await _snap("carve")
	_outside()
	if not world.together.carvings.cut.is_empty():
		var row: Dictionary = world.together.carvings.cut.values()[0]
		_beside(row.at + row.n * 1.3 + Vector3(0.35, 0.1, 0), row.at, 34.0)
		await wait(0.2)
		await _snap("carve_close")


func _lanterns() -> void:
	_outside()
	world.base.load_state([])
	Clock.now = Clock.DAY * 0.8
	var edge := Vector3(-1.37, 1.185, -60.0)
	for i in 2:
		var p := _put([HAZEL, MOSS][i], edge + Vector3(0, 0, -0.55 + i * 1.1), PI * 0.5)
		p.sitting = true
		snug._edge_of([HAZEL, MOSS][i], p.global_position, PI * 0.5, true)
	_tie(Sweet.LEAN, HAZEL, MOSS)
	world.together.lanterns._set_off([Vector3(-3.4, 0, -60.8), PI * 0.5 - 0.1, Clock.now - 1.5], 0)
	world.together.lanterns._set_off([Vector3(-3.2, 0, -60.0), PI * 0.5 - 0.35, Clock.now - 24.0], 0)
	world.together.lanterns._set_off([Vector3(-3.2, 0, -60.0), PI * 0.5 - 0.15, Clock.now - 55.0], 0)
	_beside(edge + Vector3(2.9, 1.9, 1.9), edge + Vector3(-3.0, 0.1, -0.6), 52.0)
	await wait(1.2)
	await _snap("lanterns")
	Clock.now = Clock.DAY * 0.3


func _keep() -> void:
	_own_eyes()
	Save.pair = {}
	world.together.pairs.mates = {}
	Save.give({"heart_locket": 1})
	me().teleport(PIER)
	me().yaw = 0.0
	_put(MOSS, PIER + Vector3(1, 0, 14), PI)
	_put(HAZEL, PIER + Vector3(0.1, 0, -1.7), PI)
	me().hold_item("heart_locket")
	await wait(0.4)
	face(world.players[HAZEL].global_position + Vector3.UP * 0.95)
	await wait(0.3)
	await _snap("keep_ask")
	me().hold("rod")
	sweet._asked(HAZEL, Sweet.KEEP, 1, Clock.now, "woven_bracelet|0")
	await wait(0.7)
	await _snap("keep_asked")
	sweet.asks.clear()


func _page() -> void:
	_own_eyes()
	_pair_up(40)
	Save.love_notes = [{"from": "Hazel", "text": "Gone to catch us supper. The kettle is on. Yours, always", "day": Pairs.now()}, {"from": "Hazel", "text": "Look under the third palm", "day": Pairs.now() - 86400 * 5}]
	main.hud.panels.open("pair")
	await wait(0.4)
	await _snap("page")
	main.hud.panels.close()
	Save.pair = {}
	main.hud.panels.open("pair")
	await wait(0.3)
	await _snap("page_alone")
	main.hud.panels.close()


func _hearts() -> void:
	_own_eyes()
	_pair_up(40)
	me().teleport(PIER)
	_put(HAZEL, PIER + Vector3(9, -0.6, -58), PI)
	_put(MOSS, PIER + Vector3(-24, 0, 38), PI)
	me().yaw = -0.14
	me().pitch = -0.08
	await wait(0.6)
	await _snap("heart_compass")
	main.hud.panels.open("map")
	await wait(0.4)
	await _snap("heart_map")
	main.hud.panels.close()


## Long ears, wings, brims and horns, where two heads are close: hugging, leaning, asleep.
func _ears() -> void:
	_outside()
	world.base.load_state([_seat("sofa", 1, PIER), _seat("big_bed", 2, PIER + Vector3(0, 0, 5))])
	var pairs := [
		[_look("rabbit", {}, {"body": "ball"}), _look("fox", {"back": ["moth_wings", 5]})],
		[_look("cat", {"hat": ["witch_hat", 6]}, {"ears": "mouse"}), _look("dog", {}, {"ears": "lop", "body": "slim"})],
		[_look("dragon"), _look("rabbit", {"hat": ["beanie", 1]}, {"ears": "half"})],
	]
	for i in pairs.size():
		_friend(HAZEL, "Hazel", pairs[i][0])
		_friend(MOSS, "Moss", pairs[i][1])
		await wait(0.1)
		var spot := PIER + Vector3(0, 0, -4)
		var by := world.together.gestures.hug_at(world.players[HAZEL], world.players[MOSS])
		_put(HAZEL, spot, 0.0)
		_put(MOSS, spot + Vector3(by.x, 0, -by.y), PI)
		world.together.gestures._show(HAZEL, Gestures.HUG, MOSS, Vector3.ZERO, Clock.now)
		world.together.gestures._show(MOSS, Gestures.HUG, HAZEL, Vector3.ZERO, Clock.now)
		await wait(1.1)
		var mid := spot + Vector3(by.x, 0, -by.y) * 0.5
		_beside(mid + Vector3(3.2, 1.3, 0.4), mid + Vector3.UP * 0.9, 38.0)
		await _snap("ears_hug%d" % i)
		_beside(mid + Vector3(-0.6, 3.6, 0.4), mid + Vector3.UP * 0.9, 40.0)
		await _snap("ears_hug_above%d" % i)
		await wait(2.2)
		_sit_two(1)
		var wide := Snug.half_for("sofa", world.players[HAZEL]._critter, world.players[MOSS]._critter) - Snug.half("sofa")
		world.players[HAZEL].net_position.x -= wide
		world.players[MOSS].net_position.x += wide
		_tie(Sweet.LEAN, HAZEL, MOSS)
		await wait(1.0)
		_beside(PIER + Vector3(0, 1.4, 3.3), PIER + Vector3(0, 1.1, 0), 40.0)
		await _snap("ears_lean%d" % i)
		_beside(PIER + Vector3(0.4, 2.6, -2.6), PIER + Vector3(0, 1.1, 0), 40.0)
		await _snap("ears_lean_back%d" % i)
		_apart()
		await wait(0.4)
		snug.rows = {2: [HAZEL, MOSS]}
		for who: int in [HAZEL, MOSS]:
			_put(who, PIER + Vector3(0, 0.5, 5), 0.0).asleep = true
		await wait(0.5)
		_beside(PIER + Vector3(0.0, 2.7, 6.6), PIER + Vector3(0, 0.7, 4.6), 44.0)
		await _snap("ears_bed%d" % i)
		snug.rows.clear()
		for who: int in [HAZEL, MOSS]:
			world.players[who].asleep = false
		await wait(0.3)
	_friend(HAZEL, "Hazel", _look("fox", {"neck": ["scarf", 4]}))
	_friend(MOSS, "Moss", _look("rabbit", {"neck": ["scarf", 12], "top": ["tshirt", 14]}))


## The two of them on the middle bench of the Acorn, out on the water.
func _boat() -> void:
	_outside()
	world.base.load_state([])
	var at := Vector3(-14, 0, -58)
	world.shipyard._ship_card({"id": 7, "kind": Ship.ACORN, "fast": false, "at": at, "yaw": 0.4, "title": "Acorn", "paint": -1, "items": {}, "reserved": 0, "shell": false, "bright": false,
		"roomy": false, "scuffed": false, "lamp": false, "jar": 1.0, "home": 0, "dock": 0, "berth": Ship.Berth.FREE, "left": 0.0, "looks": {}}, PackedInt32Array([0, HAZEL, MOSS, 0]), 1)
	for id: int in [HAZEL, MOSS]:
		_put(id, at, 0.4)
	await wait(1.0)
	_tie(Sweet.LEAN, HAZEL, MOSS)
	await wait(1.2)
	var ship: Ship = world.shipyard.ships[7]
	var ahead := ship.global_basis * Vector3.FORWARD
	var side := ship.global_basis * Vector3.RIGHT
	_beside(ship.global_position + ahead * 3.4 + side * 1.4 + Vector3.UP * 1.9, ship.global_position + Vector3.UP * 0.9, 42.0)
	await _snap("boat_front")
	_beside(ship.global_position - ahead * 3.6 - side * 1.6 + Vector3.UP * 2.3, ship.global_position + Vector3.UP * 0.9, 42.0)
	await _snap("boat_back")
	_apart()
	world.shipyard.ships[7].queue_free()
	world.shipyard.ships.erase(7)
	world.shipyard.riders.clear()
