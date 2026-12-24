extends Bot
## tools/shots.sh /folder snug[:name,name]: snow, the barrel sauna and zip lines. The friends are made up here.

const SCENES := ["hill", "animals", "faces", "melts", "dressed", "roll", "own_snow", "own_roll", "fight", "dabs", "tray", "two", "own_tray", "own_back",
	"barrel", "four", "wild", "own_barrel", "rosy", "plunge",
	"post", "fly", "fly_two", "own_zip", "own_two", "own_rope", "zip_folk", "menus"]
const NAMES := ["Hazel", "Moss", "Clover"]
const C := Vector2(4.0, 8.0)             # the flat top of the hill at home

var folder := ""
var only := ""
var cam := Camera3D.new()
var snow: Snow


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
	Save.look_of_me = _look("otter", {"neck": ["scarf", 10]})
	Save.player_name = "Clover"
	Net.play_solo()
	await get_tree().process_frame
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	world.add_child(cam)
	cam.far = 900.0
	snow = world.outings.snow
	open_test_ideas()
	_winter()
	await wait(0.6)
	for scene: String in SCENES:
		if only.is_empty() or scene in only.split(","):
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


## A clear winter day, at this hour of it.
func _winter(part := 0.30, day := 3) -> void:
	for n in range(0, 40):
		var d: int = 21 + 28 * n + day - 1
		var at := (d + part) * Clock.DAY
		if Weather.intensity(at) < 0.01 and Weather.intensity(at + 40.0) < 0.01 and Seasons.fog_bank(at, 1.0) < 0.01:
			Clock.now = at
			break
	world.seasons._tick()


func _spring(part: float) -> void:
	Clock.now = (28 * 2 + part) * Clock.DAY
	world.seasons._tick()


func _look(animal: String, wear := {}, more := {}) -> Dictionary:
	var look := Wardrobe.of_animal(animal)
	look.wear = wear
	look.merge(more, true)
	return Wardrobe.tidy(look)


## Somebody at this place. Numbers start at 2.
func _friend(id: int, look: Dictionary, at: Vector3, yaw: float, item := "") -> Player:
	if not Net.roster.has(id):
		Net.roster[id] = {"name": NAMES[id % 3], "color": look.fur, "look": {"character": look, "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
		Net.people[id] = {"token": str(id).sha256_text()}
		Net.roster_changed.emit()
	var p: Player = world.players[id]
	p._critter.dress(look)
	p.held = "item" if item else "hand"
	p.held_item = item
	p.sitting = false
	p.asleep = false
	p.swimming = false
	p.global_position = at
	p.net_position = at
	p.yaw = yaw
	p.rotation.y = yaw
	p.pitch = 0.0
	return p


func _nobody() -> void:
	snow.sleds.reset()
	snow.reset()
	for id: int in Net.roster.keys():
		if id != Net.my_id():
			Net.roster.erase(id)
	Net.roster_changed.emit()


func _outside() -> void:
	main.hud._root.hide()
	Controls.clean = true
	me().sitting = false
	me().asleep = false
	me().teleport(Vector3(0.0, Scenery.DECK, -40.0))


func _own_eyes() -> void:
	Controls.clean = false
	main.hud._root.show()
	UiKit.clear(main.hud._feed)
	me().camera.make_current()


func _pack(items: Dictionary) -> void:
	Save.pack = {}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	Save.give(items)


func _from(from: Vector3, to: Vector3, fov := 40.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)
	cam.make_current()
	cam.reset_physics_interpolation()


func _snap(title: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(title + ".png"))


func _on(x: float, z: float) -> Vector3:
	return Vector3(x, world.terrain.height(x, z), z)


## The same, counted from the flat top of the hill.
func _top(x: float, z: float) -> Vector3:
	return _on(C.x + x, C.y + z)


## One that stands there with all this. Numbers from 100.
func _animal(id: int, at: Vector3, yaw: float, with := {}) -> void:
	var row := Snow._new_row(id, at, 0.46, 0)
	row.head = 0.33
	row.yaw = yaw
	row.names = ["Hazel", "Moss"]
	row.merge(with, true)
	snow._keep[id] = {"makers": [], "hat": "", "neck": "", "way": Vector2.ZERO}
	snow.balls[id] = row
	snow._ball_is(id, row)


# ------------------------------------------------------------------ snow

func _hill() -> void:
	_nobody()
	_outside()
	_winter(0.26)
	_from(Vector3(-32, 9, -52), Vector3(-4, 4, -4), 46.0)
	await wait(0.6)
	await _snap("hill_sea")
	_from(_on(-16, -14) + Vector3.UP * 1.7, _on(-2, 0) + Vector3.DOWN * 3.0, 62.0)
	await wait(0.4)
	await _snap("hill_foot")


func _animals() -> void:
	_nobody()
	_outside()
	_winter(0.24)
	var full := [{}, {"nose": true, "hat": ["beanie", 1, "Hazel"], "neck": ["scarf", 10, "Hazel"]}, {"nose": true, "arms": true, "neck": ["scarf", 2, "Moss"], "r": 0.52, "head": 0.36},
		{"buttons": true, "nose": true, "r": 0.40, "head": 0.30, "hat": ["big_bow", 9, "Moss"]}, {"arms": true, "buttons": true, "hat": ["straw_hat", 10, "Moss"], "nose": true}, {"r": 0.34, "head": 0.27, "neck": ["bow_tie", 1, "Moss"]}]
	for i in 6:
		var x := -4.0 + 1.55 * (i % 3) - 0.3 * (i / 3)
		var z := -1.0 + 1.9 * (i / 3)
		_animal(100 + i, _top(x, z), PI + 0.10 * (1 - i % 3) * -1.0, {"ears": i}.merged(full[i]))
	await wait(0.4)
	_from(_top(-2.6, 5.4) + Vector3.UP * 1.9, _top(-2.6, 0.2) + Vector3.UP * 0.65, 46.0)
	await wait(0.4)
	await _snap("animals")
	_from(_top(-2.6, -4.6) + Vector3.UP * 1.7, _top(-2.6, 0.0) + Vector3.UP * 0.6, 46.0)
	await wait(0.4)
	await _snap("animals_back")


func _faces() -> void:
	_nobody()
	_outside()
	_winter(0.24)
	for i in 3:
		_animal(100 + i, _top(-3.6 + 1.25 * i, 0.0), PI, {"ears": [2, 3, 0][i], "nose": i != 0, "hat": [["cap", 3, "Hazel"], [], ["witch_hat", 6, "Moss"]][i], "neck": [[], ["scarf", 9, "Moss"], ["bandana", 1, "Moss"]][i], "arms": i == 2, "buttons": i == 1})
	_from(_top(-2.35, 2.9) + Vector3.UP * 1.1, _top(-2.35, 0.0) + Vector3.UP * 0.78, 44.0)
	await wait(0.4)
	await _snap("faces")


func _melts() -> void:
	_nobody()
	_outside()
	for n: Array in [[0.30, "melts_1"], [0.44, "melts_2"], [0.62, "melts_3"], [0.95, "melts_4"]]:
		_spring(n[0])
		for i in 3:
			_animal(100 + i, _top(-3.6 + 1.25 * i, 0.0), PI, {"ears": [2, 3, 4][i], "nose": true, "hat": [["beanie", 1, "Hazel"], [], ["cap", 3, "Moss"]][i], "neck": [["scarf", 10, "Hazel"], ["scarf", 9, "Moss"], []][i], "arms": i > 0, "buttons": i == 1})
		snow._melted = Snow.melting()
		_from(_top(-2.35, 3.2) + Vector3.UP * 1.3, _top(-2.35, 0.0) + Vector3.UP * 0.6, 46.0)
		await wait(0.4)
		print("  melted %.2f" % Snow.melting())
		await _snap(n[1])
	_winter()


## Every hat there is.
func _dressed() -> void:
	_nobody()
	_outside()
	_winter(0.24)
	var hats := Wardrobe.CLOTHES.keys().filter(func(c: String) -> bool: return Wardrobe.CLOTHES[c].slot == "hat")
	var necks := Wardrobe.CLOTHES.keys().filter(func(c: String) -> bool: return Wardrobe.CLOTHES[c].slot == "neck")
	for page in ceili(hats.size() / 8.0):
		snow.reset()
		for i in 8:
			var n := page * 8 + i
			if n >= hats.size():
				break
			_animal(100 + i, _top(-4.4 + 1.15 * (i % 4), 1.6 * (i / 4)), PI, {"ears": n % 6, "nose": n % 2 == 0, "hat": [hats[n], int(Wardrobe.CLOTHES[hats[n]].get("dye", 1)), "Hazel"], "neck": [necks[n % necks.size()], int(Wardrobe.CLOTHES[necks[n % necks.size()]].get("dye", 1)), "Moss"]})
		_from(_top(-2.7, 5.2) + Vector3.UP * 2.3, _top(-2.7, 0.6) + Vector3.UP * 0.6, 46.0)
		await wait(0.4)
		await _snap("dressed_%d" % (page + 1))


func _roll() -> void:
	_nobody()
	_outside()
	_winter(0.24)
	var p := _friend(2, _look("fox", {"neck": ["scarf", 4], "hat": ["beanie", 1]}), _top(-3.0, 0.0), -PI / 2)
	var q := _friend(3, _look("rabbit", {"top": ["overalls", 11]}), _top(-1.6, 2.2), -PI / 2 + 0.2)
	for n in [2, 3]:
		snow.balls[n] = Snow._new_row(n, _top(0, 0), 0.5 if n == 2 else 0.26, n)
		snow._keep[n] = {"makers": [], "hat": "", "neck": "", "way": Vector2.ZERO}
	for step in 46:
		for who: Player in [p, q]:
			who.net_position = _on(who.net_position.x + 0.055, who.net_position.z)
			var r := float(snow.balls[who.id].r)
			snow.balls[who.id].at = _on(who.net_position.x + r + 0.40, who.net_position.z)
			if step == 0:
				snow._ball_is(who.id, snow.balls[who.id])
		await get_tree().process_frame
	_from(_top(0.6, 5.0) + Vector3.UP * 1.5, _top(0.2, 0.6) + Vector3.UP * 0.5, 48.0)
	await wait(0.1)
	await _snap("roll")
	_from(_top(4.4, 1.6) + Vector3.UP * 1.3, _top(0.4, 0.6) + Vector3.UP * 0.5, 44.0)
	await wait(0.1)
	await _snap("roll_front")


func _own_snow() -> void:
	_nobody()
	_own_eyes()
	_winter(0.3)
	_pack({"carrot": 3, "wood": 4, "stone": 6})
	me().teleport(_top(-3.0, 1.0) + Vector3.UP * 0.05)
	me().yaw = PI
	me().pitch = -0.75
	await wait(0.8)
	await _snap("own_look")
	await tap("interact")
	await wait(0.3)
	me().pitch = -0.10
	await wait(0.4)
	await _snap("own_snow")
	_animal(100, _top(-3.0, 3.2), 0.0, {"ears": 2})
	me().pitch = -0.32
	await wait(0.5)
	await _snap("own_ears")
	await tap("reel")
	await wait(0.4)
	me().hold_item("carrot")
	await wait(0.5)
	await _snap("own_carrot")
	await tap("reel")
	await wait(0.5)
	me().pick(3)
	await wait(0.5)
	await _snap("own_lend")


func _own_roll() -> void:
	_nobody()
	_own_eyes()
	_winter(0.3)
	me().teleport(_top(-5.0, 3.0) + Vector3.UP * 0.05)
	me().yaw = -PI / 2
	me().pitch = -0.75
	await wait(0.5)
	await tap("interact")
	await wait(0.4)
	await tap("interact")
	await wait(0.4)
	me().pitch = -0.45
	press("forward")
	await wait(2.0)
	await _snap("own_roll")
	await wait(2.2)
	press("forward", false)
	await _snap("own_roll_big")


func _fight() -> void:
	_nobody()
	_outside()
	_winter(0.24)
	_friend(2, _look("fox", {"neck": ["scarf", 4]}), _top(-4.6, 0.0), -PI / 2)
	_friend(3, _look("dog", {"hat": ["cap", 3]}), _top(0.4, 0.4), PI / 2 + 0.1)
	_friend(4, _look("cat", {"hat": ["beanie", 9], "neck": ["scarf", 9]}), _top(-1.4, 2.6), 0.6)
	for id in [2, 3, 4]:
		snow._paws_are(id, 3)
	await wait(0.5)
	for n in 3:
		var a: Player = world.players[2 + n]
		var c: Player = world.players[2 + (n + 1) % 3]
		var from := a.global_position + Vector3.UP * 1.1
		snow.throw(a.id, from, Snow.aimed(from, c.global_position + Vector3.UP * (0.7 + 0.25 * n)))
	_from(_top(-2.0, 7.0) + Vector3.UP * 1.9, _top(-2.0, 0.6) + Vector3.UP * 0.7, 48.0)
	await wait(0.25)
	await _snap("fight")
	await wait(0.32)
	await _snap("fight_hit")
	await wait(1.0)
	await _snap("fight_after")


func _dabs() -> void:
	_nobody()
	_outside()
	_winter(0.24)
	var looks := [_look("fox"), _look("sheep"), _look("human", {"top": ["hoodie", 4]}), _look("cat", {"hat": ["beanie", 1]})]
	for i in 4:
		var p := _friend(2 + i, looks[i], _top(-4.0 + 1.25 * i, 0.0), PI)
		await get_tree().process_frame
		snow.fx.dab(p._critter, p.global_position + Vector3(0.10, 1.25, 0.45))
		snow.fx.dab(p._critter, p.global_position + Vector3(-0.15, 0.50, 0.40))
	_from(_top(-2.1, 3.4) + Vector3.UP * 1.2, _top(-2.1, 0.0) + Vector3.UP * 0.8, 46.0)
	await wait(0.4)
	await _snap("dabs")


# ------------------------------------------------------------------ the tray

func _sit(front: Player, back: Player, turn: float, paint := 1) -> void:
	snow.sleds._sits(front.id, back.id if back != null else 0, paint, turn)
	front.sitting = true
	if back != null:
		back.sitting = true


func _tray() -> void:
	_nobody()
	_outside()
	_winter(0.24)
	var p := _friend(2, _look("fox", {"neck": ["scarf", 4]}), _on(-2.0, 0.0), PI)
	_sit(p, null, PI)
	_from(_on(0.9, 2.5) + Vector3.UP * 1.2, _on(-2.0, 0.0) + Vector3.UP * 0.4, 44.0)
	await wait(0.6)
	await _snap("tray")
	_from(_on(-5.4, 0.2) + Vector3.UP * 0.7, _on(-2.0, 0.0) + Vector3.UP * 0.4, 40.0)
	await wait(0.2)
	await _snap("tray_side")


func _two() -> void:
	_nobody()
	_outside()
	_winter(0.24)
	var p := _friend(2, _look("rabbit", {"hat": ["beanie", 1], "neck": ["scarf", 10]}), _on(-7.0, -1.0), PI / 2)
	var q := _friend(3, _look("dog", {"neck": ["scarf", 2]}), _on(-6.4, -1.0), PI / 2)
	_sit(p, q, PI / 2, 2)
	for step in 40:
		var x := lerpf(-3.0, -9.0, step / 40.0)
		p.net_position = _on(x, -1.0)
		p.global_position = p.net_position
		await get_tree().process_frame
	_from(_on(-12.6, 2.6) + Vector3.UP * 1.0, _on(-9.0, -1.0) + Vector3.UP * 0.6, 46.0)
	await _snap("two")
	_from(_on(-9.0, 4.0) + Vector3.UP * 1.0, _on(-9.0, -1.0) + Vector3.UP * 0.5, 40.0)
	await _snap("two_side")


func _own_tray() -> void:
	_nobody()
	_own_eyes()
	_winter(0.3)
	_pack({SnowThings.TRAY: 1})
	me().teleport(_on(-2.0, 1.0) + Vector3.UP * 0.05)
	me().yaw = PI / 2
	me().pitch = -0.25
	me().hold_item(SnowThings.TRAY)
	await wait(0.8)
	await _snap("own_tray_paw")
	await tap("reel")
	await wait(0.8)
	await _snap("own_tray_sit")
	press("forward")
	await wait(1.6)
	await _snap("own_tray_go")
	await wait(0.7)
	await _snap("own_tray_fast")
	press("forward", false)
	await wait(1.2)
	await _snap("own_tray_later")


func _own_back() -> void:
	_nobody()
	_own_eyes()
	_winter(0.3)
	var p := _friend(2, _look("fox", {"neck": ["scarf", 4]}), _on(-2.0, 1.0), PI / 2)
	_sit(p, null, PI / 2)
	me().teleport(_on(0.0, 1.6) + Vector3.UP * 0.05)
	await wait(0.3)
	face(p.global_position + Vector3.UP * 0.3)
	await wait(0.4)
	await _snap("own_back_ask")
	await tap("interact")
	await wait(0.7)
	await _snap("own_back")


# ------------------------------------------------------------------ the barrel

const SHORE := Vector2(8.6, -22.0)

## One on the beach, burning. `part` is the hour, `splash` how long ago somebody poured.
func _barrel_at(part: float, splash := 9.0, lit := true, yaw := 0.45) -> Base.Piece:
	_nobody()
	_outside()
	world.outings.sauna.reset()
	_winter(part)
	var at := _on(SHORE.x, SHORE.y)
	world.base.load_state([[1, Sauna.KIND, Vector3i.ZERO, 0, at, yaw, {}]])
	var p: Base.Piece = world.base.pieces[1]
	if lit:
		p.data["heat"] = 1.0
		p.data["lit"] = Clock.now - 60.0
		p.data["until"] = Clock.now + 300.0
		p.data["splash"] = Clock.now - splash
	await get_tree().physics_frame
	return p


func _local(p: Base.Piece, at: Vector3) -> Vector3:
	return p.pos + at.rotated(Vector3.UP, p.yaw)


func _seated(p: Base.Piece, id: int, n: int, look: Dictionary) -> void:
	var sauna := world.outings.sauna
	var spot := sauna._spot(p, n)
	var q := _friend(id, look, spot.origin, spot.basis.get_euler().y)
	q.sitting = true
	var row: Array = (sauna.seats.get(p.id, [0, 0, 0, 0]) as Array).duplicate()
	row[n] = id
	sauna._seats_are(p.id, row)
	sauna._glow_is(id, 1.0, Clock.now, true)


func _barrel() -> void:
	var p := await _barrel_at(0.26, 99.0)
	_from(_local(p, Vector3(4.6, 2.3, 6.2)), _local(p, Vector3(0.2, 1.35, 0)), 40.0)
	await wait(1.5)
	await _snap("barrel")
	_from(_local(p, Vector3(-4.8, 2.6, -5.8)), _local(p, Vector3(0, 1.35, 0)), 40.0)
	await wait(0.4)
	await _snap("barrel_back")
	p = await _barrel_at(0.70, 99.0)
	_from(_local(p, Vector3(3.6, 1.9, 6.4)), _local(p, Vector3(0.0, 1.35, 0)), 42.0)
	await wait(1.5)
	await _snap("barrel_night")


func _four() -> void:
	var p := await _barrel_at(0.24, 99.0)
	var looks := [_look("fox", {"neck": ["scarf", 4]}), _look("rabbit", {"top": ["tshirt", 2]}), _look("dog"), _look("cat", {"bottom": ["swim_trunks", 1]})]
	for i in 4:
		_seated(p, 2 + i, i, looks[i])
	_from(_local(p, Vector3(0.0, 1.75, 4.1)), _local(p, Vector3(0, 1.25, 0)), 40.0)
	await wait(1.2)
	await _snap("four")
	p.data["splash"] = Clock.now - 6.0
	await wait(1.0)
	await _snap("four_steam")
	_from(_local(p, Vector3(0.10, 1.95, -0.55)), _local(p, Vector3(0, 1.20, 1.6)), 76.0)
	p.data["splash"] = Clock.now - 99.0
	await wait(1.0)
	await _snap("four_from_stove")


## Everybody there is, four at a time, seen from outside: nothing may come through the boards.
func _wild() -> void:
	const ANIMALS := ["otter", "cat", "dog", "fox", "wolf", "coyote", "sheep", "rabbit", "lion", "cheetah", "rhino", "dragon", "human"]
	for page in 4:
		var p := await _barrel_at(0.24, 99.0)
		for i in 4:
			var n := (page * 4 + i) % ANIMALS.size()
			var more := {"body": ["ball", "rounder", "chubby", "ball"][i]}
			if page == 3:
				more.merge({"ears": ["mouse", "lop", "fins", "elf"][i], "horns": ["antlers", "ram", "halo", "unicorn"][i]})
			_seated(p, 2 + i, i, _look(ANIMALS[n], {"hat": [["witch_hat", "straw_hat", "crown", "party_hat"][i], 3], "back": [["backpack", "cape", "leaf_wings", "fish_bag"][i], 4]}, more))
		_from(_local(p, Vector3(0.0, 1.75, 4.1)), _local(p, Vector3(0, 1.25, 0)), 40.0)
		await wait(1.0)
		await _snap("wild_%d" % (page + 1))
		_from(_local(p, Vector3(5.2, 2.7, 1.0)), _local(p, Vector3(0, 1.35, 0)), 40.0)
		await wait(0.3)
		await _snap("wild_%d_side" % (page + 1))


func _own_barrel() -> void:
	var p := await _barrel_at(0.30, 99.0)
	_own_eyes()
	_pack({"wood": 5})
	Save.tools = ["rod", "can"]
	me().can_water = 6
	me().teleport(_local(p, Vector3(0.3, 0.3, 4.2)))
	face(_local(p, Vector3(0, 1.0, 0.6)))
	me().hold_item("wood")
	await wait(0.9)
	await _snap("own_barrel")
	_seated(p, 2, 0, _look("fox", {"neck": ["scarf", 4]}))
	_seated(p, 3, 1, _look("sheep"))
	me().pick(5)
	face(_local(p, Vector3(0.7, 0.9, 0.3)))
	await wait(0.4)
	await tap("interact")
	await wait(1.0)
	await _snap("own_barrel_in")
	me().hold("can")
	face(_local(p, SaunaLooks.STOVE + Vector3(0, 0.6, 0)))
	await wait(0.6)
	await _snap("own_barrel_can")
	await tap("reel")
	await wait(2.4)
	await _snap("own_barrel_steam")


func _rosy() -> void:
	_nobody()
	_outside()
	_winter(0.24)
	var looks := [_look("fox"), _look("rabbit"), _look("human", {"top": ["tshirt", 2]}), _look("rhino")]
	for i in 4:
		_friend(2 + i, looks[i], _top(-4.0 + 1.25 * i, 0.0), PI)
		world.outings.sauna._glow_is(2 + i, 1.0, Clock.now, true)
	_from(_top(-2.1, 3.4) + Vector3.UP * 1.2, _top(-2.1, 0.0) + Vector3.UP * 0.8, 46.0)
	await wait(1.6)
	await _snap("rosy")


func _plunge() -> void:
	var p := await _barrel_at(0.26, 99.0)
	var q := _friend(2, _look("fox", {"bottom": ["swim_trunks", 1]}), Vector3(6.0, -0.95, -33.5), 0.6)
	q.swimming = true
	world.outings.sauna._glow_is(2, 0.9, Clock.now, false)
	_from(Vector3(9.2, 1.5, -38.0), Vector3(7.0, 0.7, -31.0), 44.0)
	await wait(0.6)
	world.outings.sauna._plunged(2)
	await wait(0.35)
	await _snap("plunge")


# ------------------------------------------------------------------ down the rope

## From the hill to the pier. The upper post is number 1.
func _line() -> Base.Piece:
	_nobody()
	_outside()
	world.outings.zips.reset()
	world.base.load_state([[1, ZipLines.KIND, Vector3i.ZERO, 0, _on(4.0, -2.0), 0.3, {"zip_to": 2}], [2, ZipLines.KIND, Vector3i.ZERO, 0, Vector3(0.0, Scenery.DECK, -44.0), 0.0, {}]])
	await get_tree().physics_frame
	return world.base.pieces[1]


func _flies(p: Base.Piece, who: Array, ago: float) -> void:
	var zips := world.outings.zips
	for i in who.size():
		zips._hangs(who[i], p.id, Clock.now - ago if ago > 0.0 else 0.0, 0 if who.size() == 1 else (i * 2 - 1))


func _post() -> void:
	_summer()
	var p := await _line()
	_from(p.pos + Vector3(3.6, 2.2, 4.4), p.pos + Vector3(0, 1.7, -0.6), 44.0)
	await wait(0.6)
	await _snap("post")
	_from(Vector3(5.5, 3.6, -51.0), Vector3(0.6, 3.6, -36.0), 52.0)
	await wait(0.3)
	await _snap("post_low")
	_from(Vector3(-26, 11, -34), Vector3(2, 6, -20), 48.0)
	await wait(0.3)
	await _snap("line")


func _summer() -> void:
	Clock.now = (28 + 8 + 0.24) * Clock.DAY
	world.seasons._tick()


func _fly() -> void:
	_summer()
	var p := await _line()
	var c := world.outings.zips.course(p)
	_friend(2, _look("fox", {"neck": ["scarf", 4]}), p.pos, 0.0)
	_flies(p, [2], 2.6)
	for n in 2:
		var at := c.feet(c.reached(2.6 + 0.2))
		_from(at + c.side * (4.6 if n == 0 else 2.2) + c.way * (1.5 if n == 0 else 3.6) + Vector3.UP * (1.0 if n == 0 else 0.6), at + Vector3.UP * 1.25, 48.0)
		_flies(p, [2], 2.6)
		await wait(0.05)
		await _snap(["fly", "fly_front"][n])


func _fly_two() -> void:
	_summer()
	var p := await _line()
	var c := world.outings.zips.course(p)
	_friend(2, _look("rabbit", {"top": ["overalls", 11]}), p.pos, 0.0)
	_friend(3, _look("dog", {"neck": ["scarf", 2]}), p.pos, 0.0)
	for n in 2:
		var at := c.feet(c.reached(2.6))
		_from(at + c.way * (4.6 if n == 0 else -3.8) + c.side * (0.9 if n == 0 else 1.4) + Vector3.UP * (0.9 if n == 0 else 2.2), at + Vector3.UP * 1.2, 50.0)
		_flies(p, [2, 3], 2.6)
		await wait(0.05)
		await _snap(["fly_two", "fly_two_back"][n])
	_flies(p, [2, 3], 0.0)
	_from(c.feet(0.95) + c.way * 4.4 + c.side * 1.6 + Vector3.UP * 0.6, c.feet(0.95) + Vector3.UP * 1.3, 50.0)
	await wait(0.4)
	await _snap("wait_two")


func _own_zip() -> void:
	_summer()
	var p := await _line()
	_own_eyes()
	_pack({})
	var c := world.outings.zips.course(p)
	me().teleport(p.pos - c.way * 1.6 + Vector3.UP * 0.4)
	await wait(0.4)
	face(p.pos + Vector3.UP * 1.3)
	await wait(0.6)
	await _snap("own_zip_ask")
	await tap("interact")
	await wait(0.8)
	await _snap("own_zip_wait")
	await tap("forward")
	await wait(1.6)
	await _snap("own_zip_go")
	await wait(1.4)
	me().pitch = -0.55
	await wait(0.15)
	await _snap("own_zip_legs")
	await wait(1.0)
	me().pitch = -0.12
	await wait(0.15)
	await _snap("own_zip_fast")
	await wait(3.0)
	await _snap("own_zip_there")


func _own_two() -> void:
	_summer()
	var p := await _line()
	_own_eyes()
	_friend(2, _look("fox", {"neck": ["scarf", 4]}), p.pos, 0.0)
	var c := world.outings.zips.course(p)
	_flies(p, [Net.my_id(), 2], 2.4)
	await wait(0.1)
	me().yaw = c.turn() - 0.75
	me().pitch = -0.05
	await wait(0.25)
	await _snap("own_two")


func _own_rope() -> void:
	_summer()
	_nobody()
	_own_eyes()
	world.outings.zips.reset()
	world.base.load_state([[1, ZipLines.KIND, Vector3i.ZERO, 0, _on(4.0, -2.0), 0.3, {}]])
	Save.tools = ["rod", "hammer"]
	_pack({"wood": 20, "rope": 9})
	me().teleport(Vector3(0.6, Scenery.DECK + 0.1, -40.5))
	await wait(0.4)
	me().hold("hammer")
	me().hands.builder.choose(ZipLines.KIND)
	world.outings.zips._from = 1
	face(Vector3(0.0, Scenery.DECK, -44.0))
	await wait(0.8)
	await _snap("own_rope")
	face(Vector3(1.5, 6.0, -10.0))
	await wait(0.5)
	await _snap("own_rope_up")


func _zip_folk() -> void:
	_summer()
	var p := await _line()
	var c := world.outings.zips.course(p)
	var village := world.neighbours
	village.set_process(false)
	var plan := NeighbourPose.still(c.feet(0.95), NeighbourPose.WAIT)
	plan = world.outings.zips._plan(c, p.id, {"points": PackedVector3Array([p.pos]), "doors": {}}, {"points": PackedVector3Array([c.to + Vector3.DOWN * 3.05, c.to + Vector3(0, -3.05, -4)]), "doors": {}}, NeighbourPose.WAIT, 0, Vector3.FORWARD)
	plan.start = (Clock.now - 1.3 - 2.6) / Clock.DAY
	village._receive(5, {"who": NeighbourPeople.PEOPLE.keys()[2], "mat": 0, "at": p.pos, "plan": plan, "welcome": "", "parcel": "", "leaving": false})
	village.actors[5].show_near(true)
	var at := c.feet(c.reached(2.8))
	_from(at + c.side * 3.4 + c.way * 2.6 + Vector3.UP * 0.8, at + Vector3.UP * 1.1, 48.0)
	await wait(0.2)
	await _snap("zip_folk")
	village._receive(5, {})
	village.set_process(true)


## The ideas and pieces in their windows, and the tray in the pack.
func _menus() -> void:
	_nobody()
	_own_eyes()
	Net.set_rule("free_ideas", false)
	Ideas.bought["lazy"] = true
	Ideas.bought["saw"] = true
	Save.money = 300
	for idea: String in ["sauna", "zip"]:
		main.hud.panels.open_idea(idea)
		await wait(0.8)
		await _snap("menu_idea_" + idea)
		main.hud.panels.close()
	Net.set_rule("free_ideas", true)
	Save.tools = ["rod", "hammer"]
	_pack({"plank": 20, "wood": 12, "stone": 9, "rope": 4, SnowThings.TRAY: 1})
	me().hold("hammer")
	await wait(0.3)
	main.hud.panels.tab = "Garden"
	main.hud.panels.open("build")
	await wait(0.8)
	if main.hud.panels._scroll != null:
		main.hud.panels._scroll.scroll_vertical = 9999
	await wait(0.4)
	await _snap("menu_build")
	main.hud.panels.close()
	main.hud.panels.open("pack")
	await wait(0.8)
	await _snap("menu_pack")
	main.hud.panels.close()
