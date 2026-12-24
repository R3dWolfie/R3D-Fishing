extends Bot
## tools/shots.sh /folder play[:name,name]: instruments in everybody's paws, a band by the fire,
## kites by day and at night, and stones over the water. The friends are made up here.

const PIER := Vector3(0.0, Scenery.DECK, -52.0)
const SCENES := ["guitar", "flute", "drum", "rattle", "all_guitar", "all_flute", "all_drum", "all_rattle", "seated", "own_guitar", "own_flute", "own_drum", "own_rattle", "band",
	"fish", "kites", "six", "curl", "acorn", "roof", "own_kite", "kite_page", "holder", "skip", "own_skip", "stone", "sea_friend", "isle_kite", "isle_skip", "isle_flute"]
const ANIMALS := ["otter", "cat", "dog", "fox", "wolf", "coyote", "sheep", "rabbit", "lion", "cheetah", "rhino", "dragon", "human"]
const NAMES := ["Hazel", "Moss", "Clover"]

var folder := ""
var only := ""
var cam := Camera3D.new()
var play: Play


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
	world.add_child(cam)
	cam.far = 900.0
	play = world.play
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


## Somebody at this place with this in their paws. Numbers start at 2.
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
	for id: int in Net.roster.keys():
		if id != Net.my_id():
			Net.roster.erase(id)
	Net.roster_changed.emit()
	play.band.on.clear()
	for f: Kites.Flight in play.kites.up.values() + play.kites.tied.values():
		play.kites._free(f)
	play.kites.up.clear()
	play.kites.tied.clear()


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


func _plays(id: int, item: String, song := 0, note := Band.NONE) -> void:
	play.band._plays(id, item, song, Clock.now, note)


# ------------------------------------------------------------------ in everybody's paws

func _three(item: String, title: String, song := 0) -> void:
	_nobody()
	_outside()
	Clock.now = Clock.DAY * 0.24
	var looks := [_look("fox", {"neck": ["scarf", 4]}), _look("rabbit", {"top": ["overalls", 11]}), _look("dog", {"hat": ["cap", 3]})]
	for i in 3:
		_friend(2 + i, looks[i], PIER + Vector3(-1.05 + 1.05 * i, 0, 0.12 * absf(i - 1)), PI + 0.20 - 0.20 * i, item)
		_plays(2 + i, item, song)
	_from(PIER + Vector3(0.0, 1.15, 3.6), PIER + Vector3(0, 0.80, 0), 44.0)
	await wait(1.4)
	await _snap(title)
	_from(PIER + Vector3(2.6, 1.05, 1.5), PIER + Vector3(0.5, 0.72, 0), 40.0)
	await wait(0.35)
	await _snap(title + "_side")


func _guitar() -> void: await _three(PlayThings.GUITAR, "guitar")
func _flute() -> void: await _three(PlayThings.FLUTE, "flute", 2)
func _drum() -> void: await _three(PlayThings.DRUM, "drum", 3)
func _rattle() -> void: await _three(PlayThings.RATTLE, "rattle", 1)


## All thirteen, in hats, coats and long sleeves.
func _all(item: String, title: String) -> void:
	_nobody()
	_outside()
	Clock.now = Clock.DAY * 0.24
	var hats := [""] + Wardrobe.CLOTHES.keys().filter(func(c: String) -> bool: return Wardrobe.CLOTHES[c].slot == "hat")
	var tops := Wardrobe.CLOTHES.keys().filter(func(c: String) -> bool: return Wardrobe.CLOTHES[c].slot == "top")
	var faces := Wardrobe.CLOTHES.keys().filter(func(c: String) -> bool: return Wardrobe.CLOTHES[c].slot == "face")
	var backs := Wardrobe.CLOTHES.keys().filter(func(c: String) -> bool: return Wardrobe.CLOTHES[c].slot == "back")
	for i in ANIMALS.size():
		var wear := {}
		if hats[i % hats.size()]:
			wear["hat"] = [hats[i % hats.size()], i % 12]
		if i % 4 != 0:
			wear["top"] = [tops[(i * 3) % tops.size()], (i * 5) % 14]
		if i % 3 == 1:
			wear["face"] = [faces[(i / 3) % faces.size()], 2]
			wear["neck"] = ["scarf", i]
		if i % 3 == 0:
			wear["back"] = [backs[i % backs.size()], 3]
		var look := _look(ANIMALS[i], wear, {"body": ["slim", "normal", "chubby", "rounder", "ball"][i % 5]})
		_friend(2 + i, look, PIER + Vector3(-2.1 + 1.05 * (i % 5), 0, -1.72 * (i / 5)), PI + 0.12, item)
		_plays(2 + i, item, 0)
	for row in 3:
		_from(PIER + Vector3(0.0, 1.5, 4.2 - 1.72 * row), PIER + Vector3(0, 0.78, -1.72 * row), 58.0)
		for i in ANIMALS.size():
			world.players[2 + i].visible = i / 5 == row
		await wait(0.7)
		await _snap("%s_%d" % [title, row + 1])


func _all_guitar() -> void: await _all(PlayThings.GUITAR, "all_guitar")
func _all_flute() -> void: await _all(PlayThings.FLUTE, "all_flute")
func _all_drum() -> void: await _all(PlayThings.DRUM, "all_drum")
func _all_rattle() -> void: await _all(PlayThings.RATTLE, "all_rattle")


## On the edge of the pier, on a bench and in the Acorn.
func _seated() -> void:
	_nobody()
	_outside()
	Clock.now = Clock.DAY * 0.22
	world.base.load_state([[1, "sofa", Vector3i.ZERO, 0, PIER + Vector3(0.0, 0, 0), 0.0, {}]])
	await get_tree().physics_frame
	var bench: Base.Piece = world.base.pieces[1]
	var at := Homely.seat_pose(bench, world)
	var looks := [_look("cat", {"hat": ["beanie", 4]}), _look("sheep")]
	for i in 2:
		var p := _friend(2 + i, looks[i], at + Vector3(-0.42 + 0.84 * i, 0, 0), bench.yaw + PI, [PlayThings.GUITAR, PlayThings.DRUM][i])
		p.sitting = true
		_plays(2 + i, p.held_item, 0)
	var q := _friend(4, _look("otter"), at + Vector3(1.55, 0, 0.2), bench.yaw + PI, PlayThings.FLUTE)
	q.sitting = true
	_plays(4, PlayThings.FLUTE, 0)
	var face := Vector3.FORWARD.rotated(Vector3.UP, bench.yaw + PI)
	_from(at + face * 2.9 + Vector3(0.45, 0.95, 0), at + Vector3(0.45, 0.62, 0), 46.0)
	await wait(1.2)
	await _snap("seated")


# ------------------------------------------------------------------ as we see it ourselves

func _own(item: String, title: String) -> void:
	_nobody()
	_own_eyes()
	Clock.now = Clock.DAY * 0.3
	world.base.load_state([])
	_pack({item: 1})
	me().teleport(PIER)
	me().yaw = 0.5
	me().pitch = -0.06
	me().hold_item(item)
	await wait(0.6)
	await _snap(title + "_idle")
	press("reel")
	await wait(1.5)
	await _snap(title)
	press("sprint")
	me().pitch = 0.2
	await wait(0.7)
	await _snap(title + "_notes")
	press("sprint", false)
	press("reel", false)
	await wait(0.2)


func _own_guitar() -> void: await _own(PlayThings.GUITAR, "own_guitar")
func _own_flute() -> void: await _own(PlayThings.FLUTE, "own_flute")
func _own_drum() -> void: await _own(PlayThings.DRUM, "own_drum")
func _own_rattle() -> void: await _own(PlayThings.RATTLE, "own_rattle")


# ------------------------------------------------------------------ a band by the fire

func _neighbour(id: int, who: String, at: Vector3, face: Vector3, job := NeighbourPose.VISIT) -> void:
	var village := world.neighbours
	village._receive(id, {"who": who, "mat": 0, "at": at, "plan": NeighbourPose.still(at, job, 0, face), "welcome": "", "parcel": "", "leaving": false})
	village.actors[id].show_near(true)


const FIRE := Vector3(7.5, 0, -19.0)


func _camp(night: float) -> Vector3:
	_nobody()
	_outside()
	world.neighbours.set_process(false)
	Clock.now = Clock.DAY * night
	var at := FIRE
	at.y = world.terrain.height(at.x, at.z)
	world.base.load_state([[1, "campfire", Vector3i.ZERO, 0, at, 0.0, {"on": true}]])
	await get_tree().physics_frame
	return at


func _on_sand(at: Vector3) -> Vector3:
	at.y = world.terrain.height(at.x, at.z)
	return at


func _band() -> void:
	var at := await _camp(0.665)
	var looks := [_look("fox", {"neck": ["scarf", 4]}), _look("rabbit"), _look("otter", {"hat": ["cap", 3]}), _look("lion")]
	var items := [PlayThings.GUITAR, PlayThings.FLUTE, PlayThings.DRUM, PlayThings.RATTLE]
	for i in 4:
		var a := -0.95 + 0.62 * i
		var spot := _on_sand(at + Vector3(sin(a), 0, -cos(a)) * 1.9)
		_friend(2 + i, looks[i], spot, PI + a * -0.8, items[i])
		_plays(2 + i, items[i], 3)
	for it: Band.Player_ in play.band.on.values():
		it.since = play.band.on[2].since
	var who := ["reed", "brine", "pike"].filter(func(w: String) -> bool: return NeighbourPeople.PEOPLE.has(w))
	for i in who.size():
		var side := [Vector3(-3.0, 0, -1.0), Vector3(2.9, 0, -1.3), Vector3(-2.2, 0, -2.6)][i] as Vector3
		var spot := _on_sand(at + side)
		_neighbour(900 + i, who[i], spot, at - spot)
	_from(at + Vector3(-1.5, 1.85, 4.6), at + Vector3(-0.05, 0.62, -1.0), 50.0)
	await wait(1.9)
	for actor: NeighbourActor in world.neighbours.actors.values():
		print("NOTE  dances ", actor.who, " ", play.listeners._moved.get(actor.critter), " pace ", actor.critter.pace, " wave ", actor.critter.wave, " arm ", actor.critter._arms[1].basis.get_euler(), " hop ", actor.critter._body.position.y)
	await _snap("band")
	_from(at + Vector3(2.4, 1.2, 3.6), at + Vector3(-0.5, 0.7, -1.0), 50.0)
	await wait(0.4)
	await _snap("band_side")
	for i in who.size():
		world.neighbours._receive(900 + i, {})
	world.neighbours.set_process(true)


## Fish that gather below whoever plays on the pier, seen from above and from under water.
func _fish() -> void:
	_nobody()
	_outside()
	world.base.load_state([])
	Clock.now = Clock.DAY * 0.3
	_friend(2, _look("cat"), PIER + Vector3(1.0, 0, 0), -PI / 2, PlayThings.FLUTE)
	_plays(2, PlayThings.FLUTE, 0)
	_from(PIER + Vector3(1.2, 2.6, 1.6), PIER + Vector3(3.2, -1.5, -0.3), 60.0)
	await wait(8.0)
	await _snap("fish")
	print("NOTE  the school is at ", play.listeners._pool, " here ", play.listeners._here)
	if play.listeners._pool.is_finite():
		_from(play.listeners._pool + Vector3(1.8, -1.3, 2.6), play.listeners._pool, 60.0)
		await wait(0.6)
		await _snap("fish_below")


# ------------------------------------------------------------------ kites

func _flies(id: int, shape: int, colour: int, line := 11.0) -> void:
	play.kites._flies(id, shape, colour, line, Clock.now)


func _kites() -> void:
	_nobody()
	_outside()
	world.base.load_state([])
	Clock.now = Clock.DAY * 1.30
	var spots := [Vector3(-5.5, 0, -24.0), Vector3(-2.2, 0, -23.5), Vector3(4.6, 0, -23.0), Vector3(7.6, 0, -23.8)]
	for i in 4:
		_friend(2 + i, _look(["fox", "rabbit", "otter", "cat"][i]), _on_sand(spots[i]), -0.9, PlayThings.KITE)
		_flies(2 + i, [0, 1, 3, 5][i], [1, 0, 4, 2][i], 9.0 + 1.5 * i)
	_from(_on_sand(Vector3(-3.6, 0, -18.6)) + Vector3.UP * 1.3, Vector3(4.2, 6.4, -29.0), 66.0)
	await wait(6.0)
	await _snap("kites")


## All six close up, by day.
func _six() -> void:
	_nobody()
	_outside()
	Clock.now = Clock.DAY * 0.30
	for i in 6:
		_friend(2 + i, _look("otter"), PIER + Vector3(0, 0, 14), 0.0, PlayThings.KITE)
		_flies(2 + i, i, [0, 1, 3, 5, 4, 2][i])
	await wait(2.0)
	play.set_process(false)
	for i in 6:
		var f: Kites.Flight = play.kites.up[2 + i]
		f.node.global_transform = Transform3D(Basis(Vector3.UP, PI + 0.12 - 0.05 * i), Vector3(-2.3 + 2.3 * (i % 3), 7.4 - 2.5 * (i / 3), -50.0))
		f.node.set_instance_shader_parameter("big", 1.0)
		f.node.set_instance_shader_parameter("stream", Vector3(0.45, -0.8, 0.3).normalized())
	play.kites._string.clear_surfaces()
	_from(Vector3(0.0, 5.2, -43.2), Vector3(0.0, 5.6, -50.0), 52.0)
	await wait(0.3)
	await _snap("six")
	play.set_process(true)


func _curl() -> void:
	_nobody()
	_outside()
	Clock.now = Clock.DAY * 1.30
	_friend(2, _look("fox"), _on_sand(Vector3(-1.0, 0, -23.5)), -0.9, PlayThings.KITE)
	_friend(3, _look("rabbit"), _on_sand(Vector3(1.4, 0, -22.8)), -0.9, PlayThings.KITE)
	_flies(2, 4, 2, 8.5)
	_flies(3, 3, 5, 8.5)
	await wait(7.0)
	var middle: Vector3 = (play.kites.up[2].at + play.kites.up[3].at) * 0.5
	_from(middle + Vector3(-3.6, -2.4, 6.4), middle + Vector3(0, -0.5, 0), 48.0)
	await wait(1.2)
	await _snap("curl")


func _acorn() -> void:
	_nobody()
	_outside()
	world.base.load_state([])
	Clock.now = Clock.DAY * 1.30
	for kind: String in [Ship.WILLOW, Ship.COCONUT, Ship.ACORN]:
		var ship := world.shipyard._new_ship(41, Vector3(16, 0, -66), -2.0, kind)
		play.kites._hang([91, 0, 0 if kind == Ship.ACORN else 2, 9.5, "x".sha256_text(), "Hazel", 0, 41, Kites.stern(ship)])
		var way := Basis(Vector3.UP, -2.0) * Vector3.FORWARD
		for i in 70:
			ship.position += way * 4.2 / 20.0
			ship.motion = way * 4.2
			await get_tree().process_frame
		var f: Kites.Flight = play.kites.tied[91]
		var side := way.cross(Vector3.UP)
		if kind == Ship.ACORN:
			_from(ship.position + side * 9.5 + way * 2.0 + Vector3.UP * 2.0, (ship.position + f.at) * 0.5 + Vector3.UP * 0.1, 58.0)
			await _snap("acorn")
		_from(ship.position + side * 3.2 - way * (3.4 if kind == Ship.ACORN else 6.4) + Vector3.UP * (2.4 if kind == Ship.ACORN else 4.6), ship.global_transform * Kites.stern(ship), 45.0)
		await _snap(str(kind) + "_stern")
		play.kites._free(f)
		play.kites.tied.clear()
		world.shipyard.ships.erase(41)
		ship.queue_free()


## Over a base at night, tied to a post and to a fence, their lanterns lit.
func _roof() -> void:
	_nobody()
	_outside()
	world.neighbours.set_process(false)
	Clock.now = Clock.DAY * 1.79
	var rows := []
	var id := 1
	var from := Vector3i(3, 0, -9)
	for x in 3:
		for z in 2:
			rows.append([id, "floor", from + Vector3i(x, 0, z), 0, Vector3.ZERO, 0.0, {}])
			id += 1
	for x in 2:
		for d in 4:
			if d == 0 and x == 0 or d == 2 and x == 1:
				continue
			rows.append([id, "wall" if d != 1 else ("door" if x == 1 else "window"), from + Vector3i(x, 0, 0), d, Vector3.ZERO, 0.0, {}])
			id += 1
		rows.append([id, "roof", from + Vector3i(x, 1, 0), 0, Vector3.ZERO, 0.0, {}])
		id += 1
	for x in 3:
		rows.append([id, "fence", from + Vector3i(x, 0, 1), 1, Vector3.ZERO, 0.0, {}])
		id += 1
	var post := Pieces.center(from + Vector3i(2, 0, 0)) + Vector3(0.7, 0, -0.6)
	rows.append([id, "flag_post", Vector3i.ZERO, 0, post, 0.0, {}])
	rows.append([id + 1, "lamp", Vector3i.ZERO, 0, Pieces.center(from + Vector3i(0, 0, 1)) + Vector3(-0.9, 0, 0.6), 0.0, {"on": true}])
	world.base.load_state(rows)
	await get_tree().physics_frame
	var fence := Pieces.center(from + Vector3i(0, 0, 1)) + Vector3(0.2, 1.0, 1.42)
	play.kites._hang([92, 4, 2, 8.0, "x".sha256_text(), "Hazel", id, 0, post + Vector3(0, 2.3, 0)])
	play.kites._hang([93, 1, 0, 9.0, "x".sha256_text(), "Hazel", id - 1, 0, fence])
	await wait(4.0)
	_from(fence + Vector3(-1.5, 0.7, 7.5), fence + Vector3(2.8, 3.6, -2.0), 62.0)
	await wait(0.4)
	await _snap("roof")
	world.neighbours.set_process(true)


func _own_kite() -> void:
	_nobody()
	_own_eyes()
	world.base.load_state([[1, "fence", Vector3i(1, 0, -8), 0, Vector3.ZERO, 0.0, {}]])
	Clock.now = Clock.DAY * 1.30
	Save.play_book = {"song": 0, "shape": 5, "colour": 2}
	_pack({PlayThings.KITE: 1})
	me().teleport(_on_sand(Vector3(2.5, 0, -21.5)) + Vector3.UP * 0.1)
	me().yaw = -1.0
	me().pitch = 0.05
	me().hold_item(PlayThings.KITE)
	await wait(0.7)
	await _snap("own_kite_paw")
	await tap("reel")
	await wait(4.5)
	var f: Kites.Flight = play.kites.up.get(me().id)
	face(f.at + Vector3.DOWN * 2.2)
	await wait(0.5)
	await _snap("own_kite")


func _kite_page() -> void:
	_nobody()
	_own_eyes()
	_pack({PlayThings.KITE: 1})
	Save.play_book = {"song": 0, "shape": 3, "colour": 4}
	me().teleport(PIER)
	me().hold_item(PlayThings.KITE)
	main.hud.panels.open("kite", 0)
	await wait(0.8)
	await _snap("kite_page")
	main.hud.panels.close()


## How somebody holds it.
func _holder() -> void:
	_nobody()
	_outside()
	Clock.now = Clock.DAY * 0.30
	var looks := [_look("fox"), _look("rhino", {"top": ["big_hoodie", 9]}), _look("sheep")]
	for i in 3:
		_friend(2 + i, looks[i], PIER + Vector3(-1.1 + 1.1 * i, 0, 0), PI + 0.2 - 0.2 * i, PlayThings.KITE).pitch = 0.35
		_flies(2 + i, i, i)
	_from(PIER + Vector3(0.0, 1.15, 3.6), PIER + Vector3(0, 0.85, 0), 44.0)
	await wait(1.4)
	await _snap("holder")


# ------------------------------------------------------------------ stones

func _skip() -> void:
	_nobody()
	_outside()
	world.base.load_state([])
	Clock.now = Clock.DAY * 0.62
	var at := _on_sand(Vector3(9.6, 0, -28.7))
	play.stones._best_is({"day": Clock.day(), "hops": 9, "name": "Hazel"})
	var p := _friend(2, _look("fox", {"neck": ["scarf", 4]}), at, 0.35, "stone")
	p.pitch = -0.1
	var points := play.stones.throw(at + Vector3.UP * Player.EYE, 0.35, -0.10, 0.95, 0.5, 3)
	play.stones._thrown(2, points, Stones.End.SINKS, Clock.now)
	var way := (points[-1] - points[1]).normalized()
	_from(at - way * 2.9 - way.cross(Vector3.UP) * 2.3 + Vector3.UP * 1.75, points[1].lerp(points[2], 0.5) + Vector3.UP * 0.5 + way.cross(Vector3.UP) * 0.4, 48.0)
	await wait(1.62)
	await _snap("skip")


func _own_skip() -> void:
	_nobody()
	_own_eyes()
	world.base.load_state([])
	Clock.now = Clock.DAY * 0.62
	_pack({"stone": 12})
	me().teleport(_on_sand(Vector3(9.6, 0, -28.7)) + Vector3.UP * 0.1)
	me().yaw = 0.35
	me().pitch = -0.12
	me().hold_item("stone")
	await wait(0.6)
	await _snap("own_skip_ready")
	press("reel")
	await wait(0.9)
	await _snap("own_skip_draw")
	press("reel", false)
	await wait(1.6)
	await _snap("own_skip")
	await wait(1.5)
	await _snap("own_skip_said")


func _stone() -> void:
	_nobody()
	_outside()
	Clock.now = Clock.DAY * 0.35
	play.stones._best_is({"day": Clock.day(), "hops": 9, "name": "Hazel"})
	var at := play.stones.stone.global_position
	var front := play.stones.stone.global_basis * Vector3.FORWARD
	_from(at + front * 2.3 + Vector3(0, 1.25, 0), at + Vector3.UP * 0.42, 44.0)
	await wait(0.5)
	await _snap("stone")
	_from(at + front * 7.0 + Vector3(1.5, 2.2, 0), at + Vector3.UP * 0.3, 56.0)
	await wait(0.2)
	await _snap("stone_far")
	play.stones._best_is({})
	_from(at + front * 2.3 + Vector3(0, 1.25, 0), at + Vector3.UP * 0.42, 44.0)
	await wait(0.3)
	await _snap("stone_clean")


## Somebody round throws it back.
func _friend_view(end: int, title: String, seconds: float) -> void:
	_nobody()
	_outside()
	Clock.now = Clock.DAY * 0.4
	var at := _on_sand(Vector3(9.6, 0, -28.7))
	_friend(2, _look("fox"), at, 0.35, "stone")
	var points := play.stones.throw(at + Vector3.UP * Player.EYE, 0.35, -0.10, 0.6, 0.3, 3)
	play.stones._thrown(2, points, end, Clock.now)
	var last := points[-1]
	var way := (last - points[1]).normalized()
	_from(last - way * 3.4 + way.cross(Vector3.UP) * 0.9 + Vector3.UP * 1.1, last + Vector3.UP * 0.35, 46.0)
	var over := 0.0
	for i in range(1, points.size()):
		over += clampf(points[0].distance_to(points[1]) / 13.0, 0.22, 0.7) if i == 1 else maxf(0.13, 0.36 * pow(0.92, i - 2))
	await wait(over + 0.5 + seconds)
	await _snap(title)


func _sea_friend() -> void:
	await _friend_view(Stones.End.FRIEND, "sea_friend", 0.8)
	await wait(4.0)
	await _friend_view(Stones.End.FISH, "sea_fish", 0.35)


# ------------------------------------------------------------------ the ones who live here

func _isle(what: String, part: float, title: String) -> void:
	_nobody()
	_outside()
	Clock.now = Clock.DAY * part
	for day in range(1, 8):
		Clock.now = Clock.DAY * (day + part)
		await wait(0.8)
		for site: IsleSite in world.isles.sites.values():
			if play.pastimes.of_islander(site.index) == what:
				var at := play.pastimes.where(Pastimes.ISLE - site.index)
				var by := at + (site.home - at).slide(Vector3.UP).normalized() * 6.0
				by.y = world.terrain.height(by.x, by.z) + 0.3
				me().teleport(by)
				await wait(4.5)
				at = site.actor.position
				var face := -site.actor.global_basis.z
				var side := face.cross(Vector3.UP)
				if what == Pastimes.KITES:
					var f: Kites.Flight = play.kites.up[Pastimes.ISLE - site.index]
					face = ((f.at - f.from) as Vector3).slide(Vector3.UP).normalized()
					side = face.cross(Vector3.UP)
					var eye := at - face * 4.2 + side * 2.4
					eye.y = maxf(at.y, world.terrain.height(eye.x, eye.z)) + 1.3
					_from(eye, at.lerp(f.at, 0.42), 66.0)
				else:
					var eye := at + (face * 2.6 + side * 1.7 if what == Pastimes.MUSIC else side * 2.4 - face * 2.4)
					eye.y = maxf(at.y, world.terrain.height(eye.x, eye.z)) + 1.2
					_from(eye, at + Vector3.UP * 0.65 + (face * 1.4 if what == Pastimes.STONES else Vector3.ZERO), 52.0)
					if what == Pastimes.STONES:
						# Wait for the next throw.
						await until(func() -> bool: return not play.stones._throws.is_empty(), 10.0)
						await wait(1.1)
				await _snap(title)
				print("NOTE  %s: islander %d on day %d" % [title, site.index, Clock.day()])
				return
	check(false, "nobody does %s" % what)


func _isle_kite() -> void: await _isle(Pastimes.KITES, 0.44, "isle_kite")
func _isle_skip() -> void: await _isle(Pastimes.STONES, 0.44, "isle_skip")
func _isle_flute() -> void: await _isle(Pastimes.MUSIC, 0.64, "isle_flute")
