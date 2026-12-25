extends Bot
## Pictures and little films of making and selling: trade_stage.tscn -- --out=/folder --only=pot,jars.
## A film is a scene that calls _film_on(): every frame goes into the folder as a jpg until _film_off().

const HAZEL := 2
const MOSS := 3

var _out := ""
var _only: PackedStringArray = []
var _cam := Camera3D.new()
var base: Base
var trade: Trade
var _which: PackedStringArray = []       # letters@purl_red draws only that one
var _film := ""
var _frame := 0
var _clip: RefCounted            # with --check: who is inside what


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",", false)
	seed(4179)
	await start()
	get_window().content_scale_size = get_window().size
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.tips = false
	Settings.now.pixels = 0
	Settings.now.shadows = 2
	Settings.now.chat = false
	Settings.now.places = false
	get_viewport().scaling_3d_scale = 1.0
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true}
	Save.player_name = "Clover"
	Save.look_of_me = Wardrobe.of_animal("otter")
	Net.play_solo()
	base = world.base
	trade = world.trade
	world.lurker.set_physics_process(false)
	world.add_child(_cam)
	_cam.far = 610.0
	for scene: String in _only:
		_which = scene.split("@", false).slice(1)
		await call("_" + scene.get_slice("@", 0))
	Net.leave()
	await get_tree().process_frame
	finish()


func _process(_delta: float) -> void:
	if _film.is_empty():
		return
	_frame += 1
	if _clip != null:
		_clip.step(_frame, get_viewport().get_camera_3d())
	get_viewport().get_texture().get_image().save_jpg(_film.path_join("%05d.jpg" % _frame), 0.93)


func _film_on(name_: String) -> void:
	DirAccess.make_dir_recursive_absolute(_out.path_join(name_))
	_frame = 0
	_film = _out.path_join(name_)
	if "--check" in OS.get_cmdline_user_args():
		_clip = preload("res://tests/trailer/clip.gd").new(self, name_, [])


func _film_off() -> void:
	print("FILM ", _film, " ", _frame)
	if _clip != null:
		_clip.tell()
	_film = ""


func _snap(name_: String) -> void:
	for frame in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name_ + ".png"))
	print("PICTURE ", name_)


func _look(from: Vector3, to: Vector3, fov := 45.0) -> void:
	_cam.make_current()
	_cam.position = from
	_cam.look_at(to)
	_cam.fov = fov
	_cam.reset_physics_interpolation()
	main.hud._root.hide()
	me().visible = false


func _settle(frames := 14) -> void:
	for i in frames:
		await get_tree().process_frame


func _p(id: int, x: float, y: float, z: float) -> Vector3:
	return base.pieces[id].node.to_global(Vector3(x, y, z))


## These pieces on the beach at home: [kind, data, x, z, turn].
func _beach(rows: Array, part := 0.25, day := 8.0) -> void:
	trade.reset()
	world.neighbours.reset()
	Controls.clean = false
	Clock.now = Clock.DAY * (day + part)
	var list: Array = []
	for i in rows.size():
		var at := Vector3(6.0 if rows[i].size() < 3 else rows[i][2], 0, -20.0 if rows[i].size() < 4 else rows[i][3])
		at.y = world.terrain.height(at.x, at.z)
		list.append([i + 1, rows[i][0], Vector3i.ZERO, 0, at, 0.5 if rows[i].size() < 5 else rows[i][4], rows[i][1]])
	base.load_state(list)
	base.kitchen.send_to(1)
	Save.pack = {}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	me().teleport(_p(1, -9, 1, 6))
	await _settle(24)


func _friend(id: int, title: String, animal: String) -> void:
	var look := Wardrobe.of_animal(animal)
	Net.roster[id] = {"name": title, "color": look.fur, "look": {"character": look, "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
	Net.people[id] = {"token": title.sha256_text()}
	Net.roster_changed.emit()


func _put(id: int, at: Vector3, to: Vector3, held := "hand") -> void:
	var p: Player = world.players[id]
	p.held = held
	at.y = world.terrain.height(at.x, at.z)
	p.global_position = at
	p.net_position = at
	p.yaw = atan2(-(to - at).x, -(to - at).z)
	p.rotation.y = p.yaw
	p.pitch = atan2((to - at).y - Player.EYE, Vector2((to - at).x, (to - at).z).length())


## Through our own eyes, standing at a piece.
func _eyes(id: int, stand: Vector3, to: Vector3) -> void:
	main.hud._root.show()
	me().visible = true
	me().camera.make_current()
	var at := _p(id, stand.x, stand.y, stand.z)
	at.y = world.terrain.height(at.x, at.z) + 0.05
	me().teleport(at)
	await get_tree().physics_frame
	face(_p(id, to.x, to.y, to.z))
	await _settle(10)
	face(_p(id, to.x, to.y, to.z))
	await _settle(4)


func _jam(raw: String, stars := 3, company := Goods.PLAIN) -> String:
	return Goods.id("jam", raw, stars, company)


# ------------------------------------------------------------------ the big pot

func _pot() -> void:
	var bench := ["?" + _jam("cherry"), "?" + _jam("cherry"), _jam("cherry"), _jam("cherry"), _jam("cherry"), "?" + _jam("cherry")]
	await _beach([[Goods.POT, {"work": {"raw": "cherry", "n": 3, "done": 0.35, "good": 1, "all": 2}, "bench": bench, "out": {_jam("cherry"): 3}}]])
	_look(_p(1, 1.6, 2.1, 3.4), _p(1, 0.1, 0.55, 0), 42.0)
	await _settle(20)
	await _snap("pot_front")
	_look(_p(1, -2.6, 1.9, -2.6), _p(1, 0.1, 0.5, 0), 42.0)
	await _settle(8)
	await _snap("pot_back")
	_look(_p(1, 0.75, 1.0, 1.35), _p(1, 0.70, 0.62, 0.1), 45.0)
	await _settle(8)
	await _snap("pot_jars")
	await _eyes(1, Vector3(-0.45, 0, 1.15), Vector3(-0.45, 0.6, 0))
	await _snap("pot_eyes")


func _jars() -> void:
	var raws := ["cherry", "lemon", "apple", "tomato", "sea_grapes", "glowcap", "coconut", "carrot", "pumpkin"]
	await _beach([["dinner_table", {}]])
	_look(_p(1, 0, 1.55, 1.7), _p(1, 0, 1.0, 0), 42.0)
	for i in raws.size():
		var m := MeshInstance3D.new()
		m.mesh = Items.mesh_of(_jam(raws[i]))
		m.material_override = Scenery.material()
		world.add_child(m)
		m.scale = Vector3.ONE * 0.24
		m.position = _p(1, -0.56 + 0.28 * (i % 5), 1.0, 0.25 - 0.30 * floorf(i / 5.0))
		m.rotation.y = 0.5
	await _settle(10)
	await _snap("jars")


# ------------------------------------------------------------------ the label

## A cherry with a face, drawn the way somebody would in the window.
static func cherry() -> PackedByteArray:
	var d := GoodsLabel.blank()
	CompanyPage.line(d, Vector2(8, 15), Vector2(11, 5), 2)
	CompanyPage.line(d, Vector2(16, 14), Vector2(11, 5), 2)
	for c: Vector2 in [Vector2(7.5, 15.5), Vector2(16, 15)]:
		for i in 12:
			CompanyPage.line(d, c, c + Vector2.from_angle(TAU * i / 12.0) * 2.8, 3)
	for at: Vector2i in [Vector2i(6, 14), Vector2i(9, 14), Vector2i(14, 14), Vector2i(17, 14), Vector2i(6, 16), Vector2i(7, 17), Vector2i(8, 17), Vector2i(9, 16), Vector2i(14, 16), Vector2i(15, 17), Vector2i(16, 17), Vector2i(17, 16)]:
		GoodsLabel.set_dot(d, at.x, at.y, 1)
	CompanyPage.line(d, Vector2(12, 5), Vector2(17, 4), 6)
	CompanyPage.line(d, Vector2(14, 5.5), Vector2(17, 4), 6)
	return d


func _company(name_ := "Moss and Hazel", dots := PackedByteArray()) -> String:
	Companies.list["4f9a2c"] = {"name": name_, "dots": dots if not dots.is_empty() else cherry(), "version": 1, "members": {FarmStand.my_key(): "Clover"}, "sent": 0, "earned": 0, "day": 3, "step": 1}
	Goods.redraw("4f9a2c")
	return "4f9a2c"


func _sign() -> void:
	await _beach([[Goods.SIGN, {"company": "4f9a2c"}], [Goods.SIGN, {}, 3.4, -20.5]])
	_company()
	_look(_p(1, 0.5, 1.5, 2.3), _p(1, 0, 0.85, 0), 40.0)
	await _settle(30)
	await _snap("sign")
	_look(_p(2, -0.6, 1.5, 2.3), _p(2, 0, 0.85, 0), 40.0)
	await _settle(8)
	await _snap("sign_bare")
	await _eyes(1, Vector3(0, 0, 1.5), Vector3(0, 0.95, 0))
	await _snap("sign_eyes")


func _window() -> void:
	await _beach([[Goods.SIGN, {}]])
	await _eyes(1, Vector3(0, 0, 1.5), Vector3(0, 0.95, 0))
	CompanyPage.begin(1, "")
	main.hud.panels.open(CompanyPage.KIND, 1)
	await _settle(8)
	await _snap("window_empty")
	CompanyPage._dots = cherry()
	CompanyPage._name = "Moss and Hazel"
	main.hud.panels._show()
	await _settle(8)
	await _snap("window_drawn")
	main.hud.panels.close()


func _faces() -> void:
	await _beach([["dinner_table", {}]])
	_look(_p(1, 0, 1.75, 1.35), _p(1, 0, 1.05, 0.1), 42.0)
	var i := 0
	for animal: String in Wardrobe.ANIMALS:
		var d := GoodsLabel.blank()
		CompanyPage.stamp(d, Vector2i(12, 13), 2, 3, Wardrobe.of_animal(animal))
		var code := "%06x" % (i + 1)
		Companies.list[code] = {"name": animal, "dots": d, "version": 1, "members": {}, "sent": 0, "earned": 0, "day": 3, "step": 1}
		var m := MeshInstance3D.new()
		m.mesh = Items.mesh_of(_jam(["cherry", "lemon", "apple", "sea_grapes", "coconut"][i % 5], 3, code))
		m.material_override = Scenery.material()
		world.add_child(m)
		m.scale = Vector3.ONE * 0.25
		m.position = _p(1, -0.62 + 0.245 * (i % 6), 1.0, 0.32 - 0.30 * floorf(i / 6.0))
		m.rotation.y = 0.5
		i += 1
	await _settle(10)
	await _snap("faces")


# ------------------------------------------------------------------ crates

func _order(kind: String, state: String, got: Dictionary, spot := 0) -> Dictionary:
	var r := {"id": trade.orders._next, "kind": kind, "company": "4f9a2c", "raw": "", "n": int(OrderLetters.LIST[kind].n), "got": got, "by": {}, "state": state, "day": 3, "until": 0, "spot": spot, "at": Clock.now, "late": false}
	trade.orders._next += 1
	trade.orders.list.append(r)
	trade.tell_orders()
	return r


func _crates() -> void:
	await _beach([[Goods.SIGN, {"company": "4f9a2c"}]])
	_company()
	_order("marm_jam", "open", {_jam("cherry", 3, "4f9a2c"): 2, _jam("lemon", 2, "4f9a2c"): 2})
	_order("pim_wedding", "open", {_jam("cherry", 3, "4f9a2c"): 24}, 1)
	_look(Vector3(-1.5, Scenery.DECK + 1.9, -33.6), Vector3(0.9, Scenery.DECK + 0.25, -35.2), 45.0)
	await _settle(50)
	await _snap("crates")
	main.hud._root.show()
	me().camera.make_current()
	me().teleport(Vector3(-0.35, Scenery.DECK + 0.05, -35.9))
	face(Orders.crate_at(0) + Vector3.UP * 0.2)
	await _settle(12)
	await _snap("crate_eyes")
	Save.give({_jam("cherry", 3, "4f9a2c"): 6})
	me().hold_item(_jam("cherry", 3, "4f9a2c"))
	await _settle(40)
	await _snap("crate_hold")
	trade.orders.list[0].got = {_jam("cherry", 3, "4f9a2c"): 6}
	trade.orders.list[0].state = "full"
	trade.tell_orders()
	await _settle(60)
	_look(Vector3(-1.5, Scenery.DECK + 1.9, -33.6), Vector3(0.9, Scenery.DECK + 0.25, -35.2), 45.0)
	await _snap("crate_full")
	await until(func() -> bool: return trade.orders.list[0].state == "aboard", 40.0)
	me().teleport(Vector3(-0.35, Scenery.DECK + 0.05, -30.0))
	await _settle(20)
	_look(Vector3(-0.9, Scenery.DECK + 2.0, -41.2), Vector3(1.9, 0.8, -37.0), 55.0)
	await _snap("crate_hops")
	await _settle(60)
	await _snap("crate_aboard")


## What comes with the thank-you letters: as it was set up, and as the pencil drew it.
func _letters() -> void:
	await _beach([[Goods.SIGN, {"company": "4f9a2c"}]])
	_company()
	for kind: String in OrderLetters.LIST:
		var spec := OrderLetters.spec(kind)
		if not _which.is_empty() and not kind in _which:
			continue
		var raw: String = {"jam": "cherry", "candle": "beeswax", "pickles": "carrot"}[spec.good]
		var r := {"id": 7, "kind": kind, "company": "4f9a2c", "raw": raw, "n": spec.n, "got": {Goods.id(spec.good, raw, 3, "4f9a2c"): spec.n}, "by": {}, "late": false}
		(await OrderPicture.shoot(trade, r, true)).save_png(_out.path_join("letter_%s_raw.png" % kind))
		(await OrderPicture.shoot(trade, r)).save_png(_out.path_join("letter_%s.png" % kind))
		print("PICTURE letter_", kind)


func _reading() -> void:
	await _beach([[Goods.SIGN, {"company": "4f9a2c"}]])
	_company()
	_order("marm_jam", "asked", {})
	await _eyes(1, Vector3(0, 0, 1.5), Vector3(0, 0.95, 0))
	await _snap("sign_mail")
	LetterPage._open = OrderMail.letter_key(world, 1, false)
	main.hud.panels.open("read_letter")
	await _settle(10)
	await _snap("letter_ask")
	main.hud.panels.close()
	var r: Dictionary = trade.orders.list[0]
	r.state = "done"
	r.got = {_jam("cherry", 3, "4f9a2c"): 6}
	r.by = {FarmStand.my_key(): [6, 90]}
	trade.tell_orders()
	await until(func() -> bool: return OrderMail.has(OrderMail.letter_key(world, 1, true)), 6.0)
	LetterPage._open = OrderMail.letter_key(world, 1, true)
	main.hud.panels.open("read_letter")
	await _settle(10)
	await _snap("letter_thanks")


# ------------------------------------------------------------------ the first film: from a bare sign to a thank-you letter

var _arrow: Polygon2D


## The pointer isn't in a picture of the screen, so we draw one.
func _pointer(on: bool) -> void:
	if _arrow == null:
		var layer := CanvasLayer.new()
		layer.layer = 100
		add_child(layer)
		_arrow = Polygon2D.new()
		_arrow.polygon = PackedVector2Array([Vector2(0, 0), Vector2(0, 26), Vector2(7, 20), Vector2(12, 31), Vector2(17, 29), Vector2(12, 18), Vector2(21, 18)])
		_arrow.color = Color.WHITE
		layer.add_child(_arrow)
		var rim := Line2D.new()
		rim.points = _arrow.polygon
		rim.closed = true
		rim.width = 2.5
		rim.default_color = UiKit.INK
		_arrow.add_child(rim)
	_arrow.visible = on


func _mouse(at: Vector2, pressed := 0) -> void:
	_arrow.position = at
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	e.button_mask = pressed
	get_viewport().push_input(e, true)


func _button_at(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	e.button_mask = 1 if down else 0
	get_viewport().push_input(e, true)


func _slide(to: Vector2, seconds: float, pressed := 0) -> void:
	var from := _arrow.position
	var n := maxi(1, roundi(seconds * 60.0))
	for i in range(1, n + 1):
		_mouse(from.lerp(to, smoothstep(0.0, 1.0, float(i) / n) if pressed == 0 else float(i) / n), pressed)
		await get_tree().process_frame


func _press_on(c: Control, seconds := 0.28) -> void:
	var at := c.get_global_rect().get_center()
	await _slide(at, seconds)
	_button_at(at, true)
	await get_tree().process_frame
	_button_at(at, false)
	await get_tree().process_frame


func _find(words: String) -> Button:
	for b: Button in main.hud.panels.find_children("*", "Button", true, false):
		if b.text == words and b.is_visible_in_tree():
			return b
	return null


func _choice(what: String, paint := -1) -> Control:
	for c: Node in main.hud.panels.find_children("*", "Control", true, false):
		if c is CompanyPage.Choice and c.what == what and c.paint == paint:
			return c
	return null


## Turns our head the way a head turns.
func _turn(to: Vector3, seconds: float) -> void:
	var from := Vector2(me().yaw, me().pitch)
	face(to)
	var want := Vector2(me().yaw, me().pitch)
	want.x = from.x + wrapf(want.x - from.x, -PI, PI)
	var n := maxi(1, roundi(seconds * 60.0))
	for i in range(1, n + 1):
		var t := smoothstep(0.0, 1.0, float(i) / n)
		me().yaw = lerpf(from.x, want.x, t)
		me().pitch = lerpf(from.y, want.y, t)
		await get_tree().process_frame


func _own_paws() -> void:
	Save.hotbar = ["", "", "", "", "", "", "", "", ""]
	me().pick(0)


func _draw_with(points: Array, seconds: float) -> void:
	var paper: Control = null
	for c: Node in main.hud.panels.find_children("*", "Control", true, false):
		if c is CompanyPage.Paper:
			paper = c
	var origin := paper.get_global_rect().position + Vector2.ONE * 7.0
	await _slide(origin + points[0] * CompanyPage.DOT, 0.12)
	_button_at(origin + points[0] * CompanyPage.DOT, true)
	for i in range(1, points.size()):
		await _slide(origin + points[i] * CompanyPage.DOT, seconds / (points.size() - 1), 1)
	_button_at(_arrow.position, false)
	await get_tree().process_frame


static func _ring(mid: Vector2, r: float, steps := 9) -> Array:
	var out: Array = []
	for i in steps + 1:
		out.append(mid + Vector2.from_angle(-PI / 2 + TAU * i / steps) * r)
	return out


func _stir(p: Base.Piece, turns_a_second := 1.0) -> void:
	press("reel")
	await wait(TradeHands.TAP + 0.05)
	var a := -0.6
	while not GoodsWork.work(p).is_empty() and GoodsWork.done(p) < 1.0:
		a += TAU * turns_a_second / 60.0
		var e := InputEventMouseMotion.new()
		e.relative = Vector2.from_angle(a) * 31.0 - trade.hands._phase
		me()._unhandled_input(e)
		await get_tree().process_frame
	press("reel", false)


func _round() -> void:
	seed(3)
	await _beach([[Goods.SIGN, {}, 4.6, -20.6, 0.5], [Goods.POT, {}, 7.4, -19.4, 0.35]], 0.18)
	_own_paws()
	Settings.now.sway = 0.0
	await _eyes(1, Vector3(0.1, 0, 1.45), Vector3(0, 0.98, 0))
	await _settle(30)
	_film_on("round")
	await wait(0.9)
	await tap("interact")
	_pointer(true)
	_arrow.position = Vector2(900, 420)
	await wait(0.25)
	var field: LineEdit = main.hud.panels.find_children("*", "LineEdit", true, false)[0]
	for i in "Cherry & Clover".length():
		field.text = "Cherry & Clover".left(i + 1)
		field.text_changed.emit(field.text)
		await _settle(2)
	await _press_on(_choice("", 3))
	await _draw_with(_ring(Vector2(12, 14.2), 6.0, 20), 0.7)
	await _press_on(_choice("Paint pot"), 0.2)
	await _draw_with([Vector2(12, 14), Vector2(12, 14)], 0.05)
	await _press_on(_choice("Pencil"), 0.2)
	await _press_on(_choice("", 2), 0.12)
	await _draw_with([Vector2(12, 7.5), Vector2(12.6, 4.6), Vector2(14.2, 2.4)], 0.2)
	await _press_on(_choice("", 6), 0.15)
	await _draw_with([Vector2(14.6, 5.0), Vector2(18.4, 4.2), Vector2(19.2, 5.8), Vector2(16.0, 6.0)], 0.25)
	await _press_on(_choice("", 1), 0.2)
	for at: Vector2 in [Vector2(9.0, 13.0), Vector2(15.0, 13.0)]:
		await _draw_with([at, at], 0.03)
	await _draw_with([Vector2(9.6, 16.6), Vector2(10.8, 17.7), Vector2(13.2, 17.7), Vector2(14.4, 16.6)], 0.25)
	await wait(0.3)
	await _press_on(_find("Hang it up"), 0.35)
	_pointer(false)
	await wait(1.3)
	trade.orders._wait[Companies.mine()] = Clock.now
	await until(func() -> bool: return not OrderMail.waiting(trade).is_empty(), 5.0)
	_film_off()
	_look(_p(1, -1.55, 1.25, 2.5), _p(1, 0.10, 1.32, -0.5), 56.0)
	await wait(1.15)
	_film = _out.path_join("round")
	await wait(2.6)
	_film_off()
	await _eyes(1, Vector3(0.1, 0, 1.45), Vector3(0, 0.98, 0))
	_film = _out.path_join("round")
	await wait(0.8)
	await tap("interact")
	_pointer(true)
	_arrow.position = Vector2(700, 380)
	await wait(2.3)
	await _press_on(_find("We'll do it"), 0.3)
	_pointer(false)
	await wait(0.3)
	# The pot.
	_film_off()
	Save.give({"cherry": 6})
	me().hold_item("cherry")
	UiKit.clear(main.hud._feed)
	main.hud._note_left = 0.0
	await _settle(20)
	await _eyes(2, Vector3(-0.22, 0, 1.22), Vector3(-0.34, 0.66, 0))
	_film = _out.path_join("round")
	await wait(0.6)
	await tap("reel")
	await wait(0.6)
	await _stir(base.pieces[2])
	await _turn(_p(2, 0.42, 0.62, 0.12), 0.45)
	await until(func() -> bool: return GoodsWork.bare(base.pieces[2]) == 6, 3.0)
	await wait(1.5)
	press("reel")
	await until(func() -> bool: return GoodsWork.bare(base.pieces[2]) == 0, 6.0)
	press("reel", false)
	await wait(0.6)
	await tap("interact")
	await wait(0.5)
	# The pier.
	var jam: String = Save.pack.keys().filter(func(id: String) -> bool: return Goods.is_one(id))[0]
	_film_off()
	me().hold_item(jam)
	me().teleport(Orders.crate_at(0) + Vector3(-1.10, 0.05, 0.05))
	face(Orders.crate_at(0) + Vector3.UP * 0.25)
	UiKit.clear(main.hud._feed)
	await _settle(24)
	_film = _out.path_join("round")
	await wait(0.7)
	await tap("reel")
	await wait(1.35)
	await tap("reel")
	await wait(1.4)
	_film_off()
	_own_paws()
	# The boat, seen from the end of the pier.
	await until(func() -> bool: return world.cafe.stock.boat.get("phase", "") == "moored", 40.0)
	me().teleport(Vector3(-0.6, Scenery.DECK + 0.05, -35.2))
	face(Vector3(2.0, 1.2, -37.4))
	_look(Vector3(-1.05, Scenery.DECK + 1.30, -35.9), Vector3(2.1, 1.50, -37.35), 52.0)
	await until(func() -> bool: return trade.orders.waiting().is_empty() or world.cafe.stock.market.boat.since + 2.35 < Clock.now, 10.0)
	_film = _out.path_join("round")
	await wait(4.9)
	_film_off()
	await until(func() -> bool: return OrderMail.has(OrderMail.letter_key(world, 1, true)), 80.0)
	await _eyes(1, Vector3(0.1, 0, 1.45), Vector3(0, 0.98, 0))
	LetterPage._open = OrderMail.letter_key(world, 1, true)
	main.hud.panels.open("read_letter")
	await _settle(8)
	_film = _out.path_join("round")
	await wait(3.2)
	_film_off()


## Only the boat and Basil, for looking at him closely.
func _basil() -> void:
	await _beach([[Goods.SIGN, {"company": "4f9a2c"}]], 0.18)
	_company()
	for spot in 2:
		_order(["marm_jam", "tuck_shelf"][spot], "packed", {_jam("cherry", 3, "4f9a2c"): OrderLetters.LIST[["marm_jam", "tuck_shelf"][spot]].n}, spot)
	me().teleport(Vector3(-0.6, Scenery.DECK + 0.05, -34.0))
	await until(func() -> bool: return world.cafe.stock.boat.get("phase", "") == "moored", 60.0)
	_look(Vector3(-1.15, Scenery.DECK + 1.45, -35.6), Vector3(2.0, 1.45, -37.6), 54.0)
	await until(func() -> bool: return trade.orders.list[0].state == "aboard", 20.0)
	_film_on("basil")
	await wait(3.4)
	_look(Vector3(-1.15, Scenery.DECK + 1.45, -41.4), Vector3(2.0, 1.45, -39.4), 54.0)
	await wait(3.4)
	_film_off()


# ------------------------------------------------------------------ pickles and candles

## Everything there is, in a row on a table: as it stands in a crate or in a paw.
func _things() -> void:
	await _beach([["dinner_table", {}]])
	_company()
	_look(_p(1, 0, 1.55, 1.7), _p(1, 0, 1.0, 0), 42.0)
	var rows: Array = []
	for raw: String in ["radish", "carrot", "pea", "sweetcorn", "noodle_kelp", "tomato", "kale"]:
		rows.append(Goods.id("pickles", raw, 3, "4f9a2c"))
	rows.append_array([Goods.id("candle", "beeswax", 3, "4f9a2c"), Goods.id("candle", "beeswax", 1, "4f9a2c"), _jam("cherry", 3, "4f9a2c")])
	for i in rows.size():
		var m := MeshInstance3D.new()
		m.mesh = Items.mesh_of(rows[i])
		m.material_override = Scenery.material()
		world.add_child(m)
		m.scale = Vector3.ONE * 0.25
		m.position = _p(1, -0.56 + 0.28 * (i % 5), 1.0, 0.25 - 0.32 * floorf(i / 5.0))
		m.rotation.y = 0.5
		m.add_to_group("props")
	await _settle(10)
	await _snap("things")
	get_tree().call_group("props", "queue_free")


func _tub_pics() -> void:
	for raw: String in ["radish", "carrot", "sweetcorn", "kale", "noodle_kelp", "potato", "pumpkin", "pea", "tomato", "glowcap"]:
		await _beach([[Goods.BARREL, {"work": {"raw": raw, "n": 3, "done": 0.0, "good": 0, "all": 0}}]])
		var w: Dictionary = base.pieces[1].data.work
		w["up"] = [[0, Clock.now], [1, Clock.now], [4, Clock.now]]
		w["hits"] = 9
		_look(_p(1, 0.5, 1.55, 2.0), _p(1, 0, 0.45, 0), 42.0)
		await wait(0.9)
		await _snap("tub_" + raw)
	await _eyes(1, Vector3(0, 0, 1.25), Vector3(0, 0.60, 0.0))
	await _snap("tub_eyes")


## Looks for what sticks out and pushes it down, like somebody who has got the hang of it.
func _push_all(p: Base.Piece, rest := 0.22) -> void:
	while not GoodsWork.work(p).is_empty() and GoodsWork.done(p) < 1.0:
		var up: Array = GoodsWork.work(p).get("up", []).filter(func(one: Array) -> bool: return Clock.now > float(one[1]) + rest and trade.hands.pushed(p.id, int(one[0])) < float(one[1]))
		if up.is_empty():
			await get_tree().process_frame
			continue
		await _turn(p.node.to_global(Pickles.place(int(up[0][0])) + Vector3.UP * 0.22), 0.20)
		await tap("reel")


func _tub() -> void:
	seed(5)
	await _beach([[Goods.BARREL, {}, 7.0, -19.8, 0.35]], 0.18)
	_company()
	_own_paws()
	Save.give({"radish": 3})
	me().hold_item("radish")
	await _eyes(1, Vector3(0, 0, 1.0), Vector3(0, 0.60, 0.0))
	await _settle(20)
	_film_on("tub")
	await wait(0.6)
	await tap("reel")
	await wait(0.5)
	await _push_all(base.pieces[1])
	await _turn(_p(1, 0, 0.60, 0.05), 0.3)
	await wait(1.4)
	press("reel")
	await until(func() -> bool: return GoodsWork.bare(base.pieces[1]) == 0, 6.0)
	press("reel", false)
	await wait(0.6)
	await tap("interact")
	await wait(0.7)
	_film_off()


func _wax() -> void:
	seed(5)
	await _beach([[Goods.POT, {}, 7.4, -19.4, 0.35]], 0.18)
	_company()
	_own_paws()
	Save.give({"beeswax": 3})
	me().hold_item("beeswax")
	await _eyes(1, Vector3(-0.22, 0, 1.22), Vector3(-0.34, 0.80, 0))
	await _settle(20)
	_film_on("wax")
	await wait(0.6)
	await tap("reel")
	await wait(0.9)
	while not GoodsWork.work(base.pieces[1]).is_empty() and GoodsWork.done(base.pieces[1]) < 1.0:
		press("reel")
		await wait(0.45)
		press("reel", false)
		await wait(1.25)
	await _turn(_p(1, 0.42, 0.62, 0.12), 0.45)
	await until(func() -> bool: return GoodsWork.bare(base.pieces[1]) == 6, 3.0)
	await wait(1.5)
	press("reel")
	await until(func() -> bool: return GoodsWork.bare(base.pieces[1]) == 0, 6.0)
	press("reel", false)
	await wait(0.6)
	await tap("interact")
	await wait(0.7)
	_film_off()


# ------------------------------------------------------------------ the company grows

## The four things on the beach and on the pier, with nine orders behind them.
func _grown() -> void:
	await _beach([[Goods.SIGN, {"company": "4f9a2c"}, 9.6, -19.2, PI - 0.1], [Goods.WORKSHOP, {"company": "4f9a2c"}, 6.0, -17.6, PI + 0.1], [Goods.POT, {}, 6.8, -17.6, PI + 0.1], [Goods.BARREL, {}, 4.7, -17.8, PI + 0.1],
		[Goods.WAREHOUSE, {"company": "4f9a2c"}, 1.4, -16.2, PI + 0.15]])
	_company("Cherry & Clover")
	Companies.list["4f9a2c"]["orders"] = 9
	var rows: Array = base.save_state()
	rows.append([9, Goods.GATE, Vector3i.ZERO, 0, Vector3(0, Scenery.DECK, -33.5), 0.0, {"company": "4f9a2c"}])
	base.load_state(rows)
	_look(Vector3(4.4, 2.4, -27.0), Vector3(5.0, 2.9, -17.0), 50.0)
	await _settle(40)
	await _snap("grown_beach")
	_look(Vector3(0.0, 2.5, -21.0), Vector3(0.0, 2.6, -31.0), 50.0)
	await _settle(10)
	await _snap("grown_gate")
	_look(Vector3(7.5, 2.6, -30.6), Vector3(0.0, 2.5, -30.9), 50.0)
	await _settle(10)
	await _snap("gate_side")
	_look(Vector3(1.1, 2.75, -28.3), Vector3(-1.45, 2.45, -29.8), 60.0)
	await _settle(10)
	await _snap("gate_board")
	_look(_p(2, 0.4, 1.7, 5.4), _p(2, 0, 1.55, 0), 50.0)
	await _settle(10)
	await _snap("grown_workshop")
	_look(_p(5, 1.2, 1.9, 4.6), _p(5, 0, 1.45, 0), 45.0)
	await _settle(10)
	await _snap("grown_warehouse")
	_look(Vector3(14.0, 6.0, -52.0), Vector3(3.0, 1.5, -20.0), 50.0)
	await _settle(10)
	await _snap("grown_far")


## Two others at work under the roof, seen from outside: the one stirs or dips, the other pushes.
func _two(wax := false) -> void:
	await _beach([[Goods.SIGN, {"company": "4f9a2c"}, 9.6, -18.0, 0.1], [Goods.POT, {"work": {"raw": "beeswax" if wax else "cherry", "n": 3, "done": 0.3, "good": 2, "all": 2, "hits": 0}}, 5.2, -17.5, 0.15], [Goods.BARREL, {"work": {"raw": "radish", "n": 3, "done": 0.0, "good": 0, "all": 0}}, 7.15, -17.35, 0.15],
		[Goods.WORKSHOP, {"company": "4f9a2c"}, 6.1, -17.7, 0.15]])
	_company("Cherry & Clover")
	_friend(HAZEL, "Hazel", "fox")
	_friend(MOSS, "Moss", "sheep")
	await _settle(20)
	_put(MOSS, _p(2, -0.35, 0, 1.18), _p(2, -0.45, 0.7, 0))
	_put(HAZEL, _p(3, 0.0, 0, 1.1), _p(3, 0, 0.6, 0))
	Settings.now.names = false
	_look(_p(4, -0.9, 1.72, -3.5), _p(4, 0.05, 1.10, 0.35), 50.0)
	await _settle(30)
	var pot: Base.Piece = base.pieces[2]
	var tub: Base.Piece = base.pieces[3]
	_film_on("two_wax" if wax else "two")
	var since := Clock.now
	var next := Clock.now + 0.5
	var down := false
	while Clock.now - since < 6.0:
		if wax:
			var want := fposmod(Clock.now - since, 1.9) < 0.6
			if want != down:
				down = want
				GoodsWork.beat(pot, "dip" if down else "lift", 0.0, trade._mem.get_or_add(MOSS, {}), Clock.now)
				pot.data.get_or_add("dips", {})[MOSS] = [1 if down else 0, Clock.now]
		else:
			pot.data.get_or_add("spoons", {})[MOSS] = [wrapf((Clock.now - since) * 5.5, -PI, PI), Clock.now]
		var up: Array = GoodsWork.work(tub).get("up", [])
		if Clock.now > next and not up.is_empty():
			next = Clock.now + 0.75
			var jar := int(up[0][0])
			GoodsWork.beat(tub, "push", jar, {}, Clock.now)
			tub.data["push"] = [jar, Clock.now, HAZEL]
			var to := tub.node.to_global(Pickles.place(jar) + Vector3.UP * 0.2)
			_put(HAZEL, world.players[HAZEL].global_position, to)
		await get_tree().process_frame
	_film_off()


func _two_wax() -> void:
	await _two(true)


## Pickles, then candles, then the company from the table to the gate: one film after the other.
func _grow_film() -> void:
	await _beach([[Goods.SIGN, {"company": "4f9a2c"}, 9.6, -19.2, PI - 0.1], [Goods.POT, {}, 6.8, -17.6, PI + 0.1], [Goods.BARREL, {}, 4.7, -17.8, PI + 0.1]])
	_company("Cherry & Clover")
	Companies.list["4f9a2c"]["orders"] = 2
	_look(Vector3(4.4, 2.4, -27.0), Vector3(5.0, 2.7, -17.0), 50.0)
	await _settle(40)
	_film_on("grow")
	await wait(1.0)
	var at := Vector3(6.0, 0, -17.6)
	at.y = world.terrain.height(at.x, at.z)
	base._add.rpc(20, Goods.WORKSHOP, Vector3i.ZERO, 0, at, PI + 0.1, {"company": "4f9a2c"}, true)
	await wait(1.1)
	at = Vector3(1.4, 0, -16.2)
	at.y = world.terrain.height(at.x, at.z)
	base._add.rpc(21, Goods.WAREHOUSE, Vector3i.ZERO, 0, at, PI + 0.15, {"company": "4f9a2c"}, true)
	for i in range(3, 25):
		Companies.list["4f9a2c"]["orders"] = i
		await wait(0.10)
	await wait(0.7)
	base._add.rpc(22, Goods.GATE, Vector3i.ZERO, 0, Vector3(0, Scenery.DECK, -33.5), PI, {"company": "4f9a2c"}, true)
	_look(Vector3(0.25, 2.3, -21.6), Vector3(0.0, 2.9, -33.5), 48.0)
	await wait(2.0)
	_film_off()
