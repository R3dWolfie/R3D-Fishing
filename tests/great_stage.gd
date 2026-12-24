extends Bot
## Pictures and films of one night: tools/shots.sh /folder great[:pier@16,north@15.5,boat@14,bell]
## The number is seconds after the lamps went out (GreatLeap). pier is what a player at the end
## of the pier sees, behind the same with friends in front, boat from a boat in the bay; north,
## side, high and top show all of it from outside, head and close are near her head.
## More: --low and --winter, --captions, --sharp. --film=pier or boat with --from=, --to= and
## Godot's --write-movie is for a film, with --blind only its sound.

const PIER := Vector3(0.0, Scenery.DECK, Scenery.PIER_END + 1.2)
const HAZEL := 2
const MOSS := 3
const CLOVER := 4
const VIEWS := ["pier@5", "pier@8", "pier@10", "pier@13.5", "pier@14.5", "pier@15.5", "pier@16.5", "pier@18", "pier@20", "pier@23", "pier@26.5", "pier@28.4", "pier@30.5", "boat@15", "north@15.5"]
## Where a player on the pier looks, second by second: [t, yaw, pitch].
const LOOKS := [[-3.0, -2.98, 0.04], [0.2, -2.98, 0.04], [1.9, -3.10, 0.03], [4.0, -5.86, 0.0], [5.0, -6.18, 0.0], [5.8, -6.55, 0.0], [6.6, -6.78, 0.0], [7.6, -6.75, 0.0], [8.6, -6.45, -0.06], [9.5, -6.02, -0.15], [10.6, -5.62, -0.13], [11.7, -5.32, -0.06], [12.7, -5.06, 0.08],
	[13.9, -5.08, 0.36], [15.0, -5.53, 0.92], [16.1, -6.73, 1.02], [17.2, -7.63, 0.62], [18.0, -7.83, 0.24], [19.2, -7.48, 0.62], [20.4, -6.03, 0.92], [21.2, -5.50, 0.62], [21.9, -5.95, 0.98], [22.7, -6.90, 1.08], [23.5, -7.50, 0.95], [24.2, -7.48, 0.90], [24.65, -7.00, 0.72], [25.05, -6.55, 0.30], [25.6, -6.45, 0.12],
	[26.3, -6.38, 0.10], [27.6, -6.33, -0.02], [28.6, -6.35, -0.16], [29.6, -6.20, -0.06], [30.3, -6.15, 0.02], [31.0, -6.15, 0.28], [32.0, -6.15, 0.55], [32.8, -6.15, 0.56], [33.6, -6.16, 0.42], [36.0, -6.16, 0.40], [37.5, -6.10, 0.36], [39.2, -6.05, 0.28], [41.0, -5.92, 0.16], [60.0, -5.85, 0.14]]
const BOAT_LOOKS := [[-3.0, -1.2, 0.0], [2.0, -0.9, 0.0], [4.0, 0.05, 0.03], [7.0, -0.45, 0.0], [9.5, -0.55, -0.02], [11.0, 0.20, -0.04], [12.6, 0.95, 0.04], [14.0, 0.95, 0.40], [15.3, 0.45, 0.82], [16.8, -0.70, 0.72], [18.2, -1.35, 0.32], [20.0, -1.0, 0.52], [22.0, 0.35, 0.72], [23.6, 0.95, 0.35], [25.0, 0.35, 0.72], [26.0, -0.95, 0.62], [27.3, -0.85, 0.20], [29.0, -0.60, 0.06], [33.0, -0.4, 0.0], [44.0, 0.2, 0.0]]
const BOAT := Vector3(-66, 0, -44)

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
	_friend(CLOVER, "Clover", _look("cat", {"neck": ["scarf", 9]}))
	_village()
	world.goal.burning = true
	world.scenery.beam.visible = true
	# The boards of the races would stand right in front of her.
	for thing in world.racing.find_children("*", "VisualInstance3D", true, false):
		thing.hide()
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
	rows.append([n, "flag_post", Vector3i.ZERO, 0, Vector3(-1.25, Scenery.DECK, -40.0), 0.0, {}])
	rows.append([n + 1, "flag_post", Vector3i.ZERO, 0, Vector3(1.25, Scenery.DECK, -40.0), 0.0, {}])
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


## Goes to that second of an act and lets it run for a moment, so that eyes and lamps are where they should be.
func _go(t: float, act := GreatTimes.Act.LEAP) -> void:
	var need := act if act > GreatTimes.Act.ANSWER else GreatTimes.Act.LEAP
	GreatMotion.made(need)
	if act == GreatTimes.Act.BYE and great._flew:
		GreatMotion.made(act, 1)
	var early := minf(1.2, t + 0.0) if act == GreatTimes.Act.CALL else 1.2
	great._state(act, Clock.now - t + early, false, true)
	while great.show_node == null or not great.show_node.big.made or _unsewn():
		great._state(act, Clock.now - t + early, false, true)
		if great.show_node != null:
			great.show_node.big.ready_to_show()
		await get_tree().process_frame
	great.began = Clock.now - t + early
	great.t = t - early
	for i in roundi(early / 0.05):
		Clock.now += 0.05
		await get_tree().process_frame


func _beside(at: Vector3, spot: Vector3, fov: float) -> void:
	main.hud._root.hide()
	Controls.clean = true
	cam.fov = fov
	cam.look_at_from_position(at, spot)
	cam.make_current()


## Three friends at the end of the pier, where they stand at that moment.
func _friends(t: float) -> void:
	var look := _turn(LOOKS, t)
	var row := 0
	for spot: Array in [[HAZEL, Vector3(1.12, 0, 2.5)], [MOSS, Vector3(-1.10, 0, 2.9)], [CLOVER, Vector3(-1.2, 0, 9.0)]]:
		var p: Player = world.players[spot[0]]
		var late := _turn(LOOKS, t - 0.25 - 0.18 * row)
		p.held = "hand"
		p.swimming = false
		p.net_position = PIER + spot[1]
		p.global_position = PIER + spot[1]
		p.yaw = late.x
		p.pitch = clampf(late.y, -0.3, 0.75)
		row += 1
	if look.x > INF:
		return


func _view(view: String) -> void:
	# act.view@second, or only view@second in the leap.
	var act := GreatTimes.Act.LEAP
	var part := view.split("@")
	if part[0].contains("."):
		var name_ := part[0].get_slice(".", 0)
		part[0] = part[0].get_slice(".", 1)
		act = {"call": GreatTimes.Act.CALL, "answer": GreatTimes.Act.ANSWER, "leap": GreatTimes.Act.LEAP, "face": GreatTimes.Act.FACE, "ride": GreatTimes.Act.RIDE, "bye": GreatTimes.Act.BYE}.get(name_, act)
	var t := part[1].to_float() if part.size() > 1 else -1.0
	me().teleport(PIER + Vector3(0.0, 0.05, 7.6))
	me().held = "hand"
	Save.hot = 8
	if t >= 0.0:
		await _go(t, act)
	_friends(t if act == GreatTimes.Act.LEAP else -3.0)
	match part[0]:
		"bell":
			_beside(PIER + Vector3(0.9, 1.75, 1.7), PIER + Vector3(-1.15, 1.2, -0.75), 50.0)
		"pier", "behind":
			var look := _turn(LOOKS, t)
			if part[0] == "behind":
				me().teleport(PIER + Vector3(-0.1, 0.05, 4.4))
			me().yaw = look.x
			me().pitch = look.y
			Controls.clean = false
			main.hud._root.show()
			me().camera.make_current()
		"boat":
			_acorn(BOAT, -1.0, [0, 0, 0, 0])
			await wait(0.3)
			await _go(t)
			var look := _turn(BOAT_LOOKS, t)
			_beside(BOAT + Vector3(0, 2.0, 0), BOAT + Vector3(0, 2.0, 0) + Basis(Vector3.UP, look.x) * Basis(Vector3.RIGHT, look.y) * Vector3.FORWARD, 75.0)
		"north":
			_beside(Vector3(-40, 60, -480), Vector3(-30, 45, -80), 55.0)
		"side":
			_beside(Vector3(-30, 60, 420), Vector3(-30, 50, -80), 50.0)
		"high":
			_beside(Vector3(-330, 260, 330), Vector3(-20, 20, -110), 50.0)
		"top":
			_beside(Vector3(-30, 700, -199), Vector3(-30, 0, -200), 60.0)
		"far":
			_beside(Vector3(-520, 300, 420), Vector3(-20, 130, -80), 60.0)
		"face":
			_beside(PIER + Vector3(0.0, 1.45, 5.0), great.head_now() * Vector3(12, 8, -10), 75.0)
		"nosed":
			_beside(PIER + Vector3(0.3, 1.45, 0.6), great.head_now() * Vector3(4, 0, -74), 75.0)
		"coil":
			_beside(PIER + Vector3(0.0, 1.45, 5.0), Vector3(65, 26, -114), 75.0)
		"rider":
			var h := great.head_now()
			_beside(h * Vector3(1.0, GreatRide.height(1.0, -8.0) + 1.35, -8.0), h * Vector3(0, 24.0, -90.0), 78.0)
		"riderdown":
			var h := great.head_now()
			_beside(h * Vector3(-11.0, GreatRide.height(-11.0, -10.0) + 1.35, -10.0), h * Vector3(-60, -10.0, -60.0), 78.0)
		"riderback":
			var h := great.head_now()
			_beside(h * Vector3(0.5, GreatRide.height(0.5, -14.0) + 1.45, -14.0), h * Vector3(0, 40.0, 30.0), 78.0)
		"light":
			_beside(Vector3(30, 14, -82), Vector3(-4, 1, -36), 60.0)
		"under":
			_beside(Vector3(14, -9, -72), Vector3(0, -8, -112), 72.0)
		"close":
			var h := great.head_now()
			_beside(h * Vector3(-95, 18, -120), h * Vector3(0, 0, -20), 55.0)
		"nose":
			var h := great.head_now()
			_beside(h * Vector3(-34, 30, -112), h * Vector3(0, 2, -50), 50.0)
		"eye":
			var h := great.head_now()
			_beside(h * Vector3(-52, 14, -34), h * Vector3(-20, 10, -12), 44.0)
		"skin":
			var h := great.head_now()
			_beside(h * Vector3(-150, 60, 130), h * Vector3(0, 0, 90), 60.0)
	for i in 4:
		await get_tree().process_frame
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(view.replace("@", "_") + ".png"))
	print("PICTURE  ", view)


## In `row` of [second, yaw, pitch], softly from one to the next.
static func _turn(row: Array, t: float) -> Vector2:
	if t <= row[0][0]:
		return Vector2(row[0][1], row[0][2])
	for i in row.size() - 1:
		if t < row[i + 1][0]:
			var x := smoothstep(0.0, 1.0, clampf((t - row[i][0]) / (row[i + 1][0] - row[i][0]), 0.0, 1.0))
			return Vector2(lerpf(row[i][1], row[i + 1][1], x), lerpf(row[i][2], row[i + 1][2], x))
	return Vector2(row[-1][1], row[-1][2])


## One stretch of the film, from the eyes of a player who stands there and looks round.
func _film() -> void:
	Controls.clean = false
	main.hud._root.show()
	UiKit.clear(main.hud._feed)
	me().teleport(PIER + Vector3(0.0, 0.05, 7.6))
	me().held = "hand"
	Save.hot = 8
	Settings.now.places = false
	Settings.now.chat = false
	main.hud._note_left = 0.0
	if film == "boat":
		_acorn(BOAT, -1.0, [0, HAZEL, 0, 0])
	_friends(from)
	me().camera.make_current()
	# Every stretch has the same waves and the same wind as the one before it.
	var begins := Clock.DAY * 3.70
	Clock.now = begins + from - 1.2
	await _go(from)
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
		_friends(great.t)
		if film == "boat":
			me().set_physics_process(false)
			var ship: Ship = world.shipyard.ships[7]
			me().global_position = ship.drawn() * Vector3(0.0, 1.95, 1.9) - Vector3.UP * Player.EYE
			_put(HAZEL, ship.global_position, -1.0)
		await get_tree().process_frame
	print("FILM TO ", Engine.get_frames_drawn(), " frames ", many, " next ", snappedf(great.t, 0.001))
