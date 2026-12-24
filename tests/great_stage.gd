extends Bot
## Pictures and films of one night: tools/shots.sh /folder great[:pier@131,close@126,boat@120,bell]
## The number is seconds after the bell. pier is from behind two friends at the end of the pier,
## eyes what a player there sees, boat from a boat in the bay, far from beside another island.
## More: --low and --winter, --captions, --sharp. --film=pier or boat with --from=, --to= and
## Godot's --write-movie is for a film, with --blind only its sound.

const PIER := Vector3(0.0, Scenery.DECK, Scenery.PIER_END + 1.2)
const HAZEL := 2
const MOSS := 3
const VIEWS := ["bell", "pier@14", "pier@52", "pier@64", "pier@86", "pier@97", "pier@108", "pier@123", "pier@127", "eyes@133", "pier@141", "pier@152", "pier@168", "boat@123", "far@123", "light@34", "under@100"]
## Where a player on the pier looks, second by second: [t, yaw, pitch].
const LOOKS := [[0.0, 0.74, -0.06], [2.6, 0.72, -0.04], [5.0, 1.10, -0.10], [7.0, 1.05, -0.18], [8.6, 0.78, -0.22], [10.4, 0.36, -0.16], [12.5, 0.06, -0.10], [16.0, 0.02, -0.08], [22.0, 0.04, 0.0], [28.0, 0.06, 0.02], [31.0, -3.02, 0.03], [35.5, -3.10, 0.04], [38.5, -0.1, -0.30], [41.5, -0.05, 0.02], [46.0, 0.0, 0.04],
	[53.0, 0.42, 0.05], [59.0, 0.80, 0.05], [64.0, 0.10, 0.05], [70.0, -0.20, 0.06], [77.0, -0.42, 0.12], [84.0, -0.40, 0.28], [98.0, -0.36, 0.38], [103.0, -0.30, 0.42], [108.0, -0.06, 0.48], [116.0, 0.30, 0.50], [124.0, 0.26, 0.54], [128.0, 0.22, 0.22],
	[131.5, 0.30, 0.46], [142.0, 0.26, 0.56], [156.0, 0.26, 0.50], [162.0, -0.10, 0.44], [166.0, -0.29, 0.25], [172.0, -0.46, 0.10], [178.0, 0.0, -0.02], [185.0, 0.0, -0.22], [189.0, 0.0, -0.08], [196.0, -0.5, 0.0]]
const BOAT_LOOKS := [[0.0, 0.5, -0.05], [10.0, 0.9, -0.05], [22.0, 0.2, 0.0], [38.0, 0.05, 0.03], [52.0, 0.45, 0.05], [60.0, 0.75, 0.06], [66.0, 0.0, 0.08], [77.0, -0.45, 0.15], [84.0, -0.38, 0.34], [98.0, -0.28, 0.43], [108.0, 0.25, 0.56], [116.0, 0.70, 0.58],
	[124.0, 0.72, 0.62], [128.5, 0.86, 0.40], [133.0, 0.78, 0.56], [142.0, 0.74, 0.60], [156.0, 0.70, 0.56], [162.0, 0.33, 0.48], [168.0, -0.14, 0.20], [174.0, -0.40, 0.06], [183.0, -0.10, -0.05], [196.0, 0.3, 0.0]]
const BOAT := Vector3(70, 0, -70)

var folder := ""
var only := ""
var film := ""
var from := 0.0
var to := 0.0
var budget := INF                   # stop a film after so many seconds of work, to go on another time
var cam := Camera3D.new()
var great: Great


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
		elif arg.begins_with("--film="):
			film = arg.trim_prefix("--film=")
		elif arg.begins_with("--from="):
			from = arg.trim_prefix("--from=").to_float()
		elif arg.begins_with("--to="):
			to = arg.trim_prefix("--to=").to_float()
		elif arg.begins_with("--budget="):
			budget = arg.trim_prefix("--budget=").to_float()
	seed(12)
	await start()
	var size := get_window().size
	get_window().content_scale_size = size
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0 if OS.get_cmdline_user_args().has("--sharp") else 300
	Settings.now.shadows = 1 if film.is_empty() else 0       # the moon's shadows cost half the time of a film
	Settings.now.tips = false
	if OS.get_cmdline_user_args().has("--low"):
		for key: String in Settings.LOOKS.Light:
			Settings.now[key] = Settings.LOOKS.Light[key]
	if OS.get_cmdline_user_args().has("--captions"):
		Settings.now.captions = true
	main._fit_pixels()
	Save.look_of_me = Wardrobe.of_animal("otter")
	Save.player_name = "Clover"
	Net.play_solo()
	await get_tree().process_frame
	await get_tree().physics_frame
	for rule: Array in [["scary", false], ["hunger", 0.0], ["thirst", 0.0], ["free_building", true], ["rain", 0.0]]:
		Net.set_rule(rule[0], rule[1])
	world.lurker.set_physics_process(false)
	world.neighbours.set_physics_process(false)
	world.clock.set_process(false)
	Clock.now = Clock.DAY * ((3.0 if not OS.get_cmdline_user_args().has("--winter") else 3.0 * Seasons.LENGTH + 4.0) + 0.72)
	great = world.great
	great.open_for_tests = true
	world.add_child(cam)
	cam.far = 1900.0
	_friend(HAZEL, "Hazel", _look("fox", {"neck": ["scarf", 4]}))
	_friend(MOSS, "Moss", _look("rabbit", {"neck": ["scarf", 12], "top": ["tshirt", 14]}))
	_village()
	world.goal.burning = true
	world.scenery.beam.visible = true
	await wait(0.4)
	if film:
		await _film()
	else:
		for view: String in (only.split(",") if only else PackedStringArray(VIEWS)):
			await _view(view)
	Net.leave()
	await get_tree().process_frame
	finish()


func _look(animal: String, wear := {}) -> Dictionary:
	var look := Wardrobe.of_animal(animal)
	look.wear = wear
	return Wardrobe.tidy(look)


func _friend(id: int, title: String, look: Dictionary) -> void:
	Net.roster[id] = {"name": title, "color": look.fur, "look": {"character": look, "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
	Net.people[id] = {"token": title.sha256_text()}
	Net.roster_changed.emit()


func _put(id: int, at: Vector3, yaw: float) -> void:
	var p: Player = world.players[id]
	p.held = "hand"
	p.swimming = at.y < -1.0
	p.global_position = at
	p.net_position = at
	p.yaw = yaw
	p.rotation.y = yaw
	p.pitch = 0.3


## Lamps along the pier and at home, and a flag, so that there's something to go dark and to blow.
func _village() -> void:
	var rows := []
	var n := 1
	for z: float in [-47.0, -39.0, -32.0]:
		for x: float in [-1.25, 1.25]:
			if z > -54.0:
				rows.append([n, "pier_lamp", Vector3i.ZERO, 0, Vector3(x, Scenery.DECK, z), 0.0 if x > 0.0 else PI, {}])
				n += 1
	for spot: Vector2 in [Vector2(-5, -21), Vector2(4.5, -20), Vector2(9, -16), Vector2(-9, -15), Vector2(1, -12)]:
		rows.append([n, "lamp", Vector3i.ZERO, 0, Vector3(spot.x, world.terrain.height(spot.x, spot.y), spot.y), 0.0, {}])
		n += 1
	rows.append([n, "flag_post", Vector3i.ZERO, 0, Vector3(1.25, Scenery.DECK, -52.0), 0.0, {}])
	rows.append([n + 1, "flag_post", Vector3i.ZERO, 0, Vector3(1.25, Scenery.DECK, -44.0), 0.0, {}])
	rows.append([n + 2, LittleCare.RAFT, Vector3i.ZERO, 0, Vector3(60, 0, -20), 0.0, {}])
	world.base.load_state(rows)
	var l := world.little
	l.stage = 3
	l.find_nests()
	l.sea_home = Vector3(60, 0, -20)
	for i in 3:
		var one := LittleOne.new(l, i, LittleOne.fresh(8))
		one.record.days = 35
		one.resize()
		one.at = l.sea_home + Vector3(9, -3, 0).rotated(Vector3.UP, i * 2.1)
		one.wet = true
		l.ones.append(one)


func _unsewn() -> bool:
	return world.little.ones.any(func(one: LittleOne) -> bool: return one.body == null or one.body._skin.mesh == null)


func _acorn(at: Vector3, yaw: float, crew := [0, HAZEL, MOSS, 0]) -> void:
	world.shipyard._ship_card({"id": 7, "kind": Ship.ACORN, "fast": false, "at": at, "yaw": yaw, "title": "Acorn", "paint": -1, "items": {}, "reserved": 0, "shell": false, "bright": false, "roomy": false, "scuffed": false, "lamp": true, "jar": 1.0, "home": 0, "dock": 0, "berth": Ship.Berth.FREE, "left": 0.0, "looks": {}},
		PackedInt32Array(crew), 1)
	for id: int in crew:
		if id != 0:
			_put(id, at, yaw)


## Goes to that second of the night and lets it run for a moment, so that eyes and lamps are where they should be.
func _go(t: float) -> void:
	if not great.showing():
		great._state(Clock.now - t, false, true)
	great.began = Clock.now - t + 1.2
	great.t = t - 1.2
	great.set_process(true)
	for i in 24:
		Clock.now += 0.05
		await get_tree().process_frame
	while not great.show_node.big.made or _unsewn():
		great.show_node.big.ready_to_show()
		await get_tree().process_frame
	great.show_node.step(0.05)


func _beside(at: Vector3, spot: Vector3, fov: float) -> void:
	main.hud._root.hide()
	Controls.clean = true
	cam.fov = fov
	cam.look_at_from_position(at, spot)
	cam.make_current()


func _view(view: String) -> void:
	var part := view.split("@")
	var t := part[1].to_float() if part.size() > 1 else -1.0
	var ship: Ship = world.shipyard.ships.get(7)
	if ship == null and part[0] != "boat":
		_put(HAZEL, PIER + Vector3(-0.65, 0, 0.9), 0.1)
		_put(MOSS, PIER + Vector3(0.45, 0, 0.8), 0.0)
	me().teleport(PIER + Vector3(0.5, 0.05, 14.0))
	if t >= 0.0:
		await _go(t)
	match part[0]:
		"bell":
			_put(HAZEL, PIER + Vector3(0.3, 0, 6.0), 0.1)
			_put(MOSS, PIER + Vector3(-0.7, 0, 7.0), 0.0)
			_beside(PIER + Vector3(0.9, 1.75, 1.7), PIER + Vector3(-1.15, 1.2, -0.75), 50.0)
		"pier":
			_beside(PIER + Vector3(0.1, 1.95, 6.2), PIER + Vector3(-3.0, 13.0, -34.0), 66.0)
		"line":
			_beside(PIER + Vector3(0.1, 1.95, 6.2), PIER + Vector3(-3.0, 5.0, -34.0), 66.0)
		"eyes":
			me().teleport(PIER + Vector3(0.0, 0.05, 1.9))
			me().yaw = 0.05
			me().pitch = 0.40
			Controls.clean = false
			main.hud._root.show()
			me().camera.make_current()
		"boat":
			_acorn(BOAT, 0.6)
			await wait(0.6)
			_beside(BOAT + Vector3(5.5, 3.0, 5.0), BOAT + Vector3(-60, 38, -56), 74.0)
		"far":
			_beside(Vector3(-128, 5.0, 22), Vector3(-60, 28, -190), 60.0)
		"light":
			_beside(Vector3(30, 14, -82), Vector3(-4, 1, -36), 60.0)
		"under":
			_beside(Vector3(14, -9, -92), Vector3(0, 2, -72), 72.0)
		"close":
			var h := great.show_node.big.head.global_transform.orthonormalized()
			_beside(_dry(h.origin + Vector3(-60, -30, 118)), h * Vector3(0, -2, -22), 62.0)
		"front":
			var h := great.show_node.big.head.global_transform.orthonormalized()
			_beside(_dry(h.origin + Vector3(-92, -30, 168)), h.origin + Vector3(0, 6, 0), 70.0)
		"side":
			var h := great.show_node.big.head.global_transform.orthonormalized()
			_beside(h * Vector3(-250, 30, 30), h * Vector3(0, 0, 40), 66.0)
		"eye":
			var h := great.show_node.big.head.global_transform.orthonormalized()
			_beside(h * Vector3(-52, 14, -34), h * Vector3(-20, 10, -12), 44.0)
		"nose":
			var h := great.show_node.big.head.global_transform.orthonormalized()
			_beside(_dry(h * Vector3(-34, 8, -118)), h * Vector3(0, -2, -58), 50.0)
		"neck":
			var h := great.show_node.big.head.global_transform.orthonormalized()
			_beside(h * Vector3(-150, 110, 230), h * Vector3(0, 0, 90), 60.0)
		"three":
			_beside(PIER + Vector3(0.2, 2.2, -1.0), PIER + Vector3(1.2, -0.4, -16.0), 74.0)
		"small":
			_beside(LittleWay.PLACES[0] + Vector3(-2.6, 1.2, -3.4), LittleWay.PLACES[0] + Vector3(0, 0.4, 0.6), 50.0)
		"map":
			_beside(Vector3(-60, 900, 260), Vector3(-60, 0, -200), 66.0)
	for i in 4:
		await get_tree().process_frame
	if t >= 0.0:
		great.show_node.step(0.05)
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(view.replace("@", "_") + ".png"))
	print("PICTURE  ", view)


static func _dry(at: Vector3) -> Vector3:
	return Vector3(at.x, maxf(at.y, 5.0), at.z)


## In `row` of [second, yaw, pitch], softly from one to the next.
static func _turn(row: Array, t: float) -> Vector2:
	for i in row.size() - 1:
		if t < row[i + 1][0]:
			var x := smoothstep(0.0, 1.0, clampf((t - row[i][0]) / (row[i + 1][0] - row[i][0]), 0.0, 1.0))
			return Vector2(lerpf(row[i][1], row[i + 1][1], x), lerpf(row[i][2], row[i + 1][2], x))
	return Vector2(row[-1][1], row[-1][2])


## The two stand behind us at first, so that we see their faces when we turn round, and come
## up to the end of the pier when there's something to look up to.
static func _beside_us(id: int, t: float) -> Vector3:
	var go := smoothstep(100.0, 104.5, t) if id == HAZEL else smoothstep(101.5, 106.0, t)
	var a := Vector3(0.42, 0, 2.3) if id == HAZEL else Vector3(1.12, 0, 1.75)
	var b := Vector3(0.66, 0, -0.60) if id == HAZEL else Vector3(0.95, 0, 0.75)
	return PIER + a.lerp(b, go)


## One stretch of the film, from the eyes of a player who stands there and looks round.
func _film() -> void:
	Controls.clean = false
	main.hud._root.show()
	UiKit.clear(main.hud._feed)
	me().camera.make_current()
	if film == "boat":
		# The sail to one side, so that it doesn't hang where there's something to see.
		_acorn(BOAT, -1.0, [0, HAZEL, 0, 0])
		_put(MOSS, PIER + Vector3(0.3, 0, -0.6), 0.0)
	else:
		_put(HAZEL, _beside_us(HAZEL, from), 0.0)
		_put(MOSS, _beside_us(MOSS, from), 0.0)
	me().teleport(PIER + Vector3(-0.60, 0.05, 0.12))
	me().held = "hand"
	Save.hot = 8
	Settings.now.places = false
	Settings.now.chat = false
	main.hud._note_left = 0.0
	# Every stretch has the same waves and the same wind as the one before it.
	var begins := Clock.DAY * 3.70
	if from > 0.5:
		Clock.now = begins + from - 1.2
		await _go(from)
	else:
		Clock.now = begins
		great._state(begins, false, true)
		great._rung()
		while great.show_node == null or not great.show_node.big.ready_to_show() or _unsewn():
			await get_tree().process_frame
			Clock.now = begins
			great.t = 0.0
		great._swing = 0.0
	UiKit.clear(main.hud._feed)
	if OS.get_cmdline_user_args().has("--blind"):
		get_viewport().disable_3d = true   # only the sound of it
	var many := 0
	while great.showing() and great.t < to and Time.get_ticks_msec() < budget * 1000.0:
		many += 1
		if many == 1:
			print("FILM FROM ", Engine.get_frames_drawn())
		Clock.now += get_process_delta_time()
		var look := _turn(BOAT_LOOKS if film == "boat" else LOOKS, great.t)
		me().yaw = look.x + 0.012 * sin(great.t * 0.9)
		me().pitch = look.y + 0.008 * sin(great.t * 1.3)
		if film == "boat":
			me().set_physics_process(false)
			var ship: Ship = world.shipyard.ships[7]
			me().global_position = ship.drawn() * Vector3(0.0, 1.95, 1.9) - Vector3.UP * Player.EYE
		else:
			# Three steps to the very end of the pier when she comes down to us.
			var walk := smoothstep(102.5, 106.5, great.t)
			if walk > 0.0:
				me().set_physics_process(false)
				var feet := PIER + Vector3(-0.60, 0, 0.12).lerp(Vector3(0.05, 0, -0.93), walk)
				me().global_position = feet
				me().camera.global_position = feet + Vector3.UP * (Player.EYE + 0.03 * absf(sin(walk * PI * 3.0)) * sin(walk * PI))
				me().camera.global_basis = Basis(Vector3.UP, me().yaw) * Basis(Vector3.RIGHT, me().pitch)
			for id: int in [HAZEL, MOSS]:
				world.players[id].net_position = _beside_us(id, great.t)
				world.players[id].pitch = clampf(look.y + 0.05, -0.1, 0.5) if absf(look.x) < 1.5 else 0.08
				world.players[id].yaw = clampf(look.x, -0.6, 0.8) * 0.6 if absf(look.x) < 1.5 else 0.1
		await get_tree().process_frame
	print("FILM TO ", Engine.get_frames_drawn(), " frames ", many, " next ", snappedf(great.t, 0.001))
