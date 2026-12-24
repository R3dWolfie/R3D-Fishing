extends Bot
## A little film of the everyday sea in the real game, one picture after the other:
## waves_film.tscn -- --out=/folder --part=sail|beside|wake|swim|beach|storm|rain|below --seconds=5 --fps=30
## --part=spot@0.05,spot@0.4s is the open sea towards the sun, always from one place: morning, a storm.
## With --still=SECOND only one picture, after that long.

const HAZEL := 2
const MOSS := 3
const Fixture := preload("res://tests/great_stage.gd")

var opts := {}
var folder := ""
var cam := Camera3D.new()
var boat: Ship
var time := 0.0
var _sails := false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			opts[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	folder = opts.get("out", "")
	seed(5)
	await start()
	get_window().content_scale_size = get_window().size
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 300
	Settings.now.shadows = 1
	Settings.now.tips = false
	Settings.now.chat = false
	Settings.now.places = false
	# --look=Light: as somebody with a slow graphics card sees it
	for key: String in Settings.LOOKS.get(opts.get("look", ""), {}):
		Settings.now[key] = Settings.LOOKS[opts.look][key]
	main._fit_pixels()
	Save.look_of_me = Wardrobe.of_animal("otter")
	Save.player_name = "Clover"
	Net.play_solo()
	await get_tree().process_frame
	for rule: Array in [["scary", false], ["hunger", 0.0], ["thirst", 0.0], ["free_building", true]]:
		Net.set_rule(rule[0], rule[1])
	world.lurker.set_physics_process(false)
	world.neighbours.set_physics_process(false)
	world.clock.set_process(false)
	world.add_child(cam)
	cam.far = 900.0
	cam.fov = 72.0
	_friend(HAZEL, "Hazel", "fox")
	_friend(MOSS, "Moss", "rabbit")
	await wait(0.3)
	# Several in one go: spot@0.05,spot@0.36,storm
	for each: String in String(opts.get("part", "sail")).split(",", false):
		var part := each.get_slice("@", 0)
		var day := each.get_slice("@", 1) if each.contains("@") else ("0.34" if part in ["beach", "swim"] else "0.40")
		opts["day"] = day if each.contains("@") else ""
		_time_of(day.trim_suffix("s").to_float(), part in ["storm", "rain"] or day.ends_with("s"))
		SeaBed.settle(world, 0.0, true)
		world.seasons._tick()
		time = 0.0
		await call("_set_" + part)
		main.hud._root.hide()
		Controls.clean = true
		await _roll(part)
		press("forward", false)
		_sails = false
		if is_instance_valid(boat):
			world.shipyard.ships.erase(7)
			world.shipyard.riders.erase(HAZEL)
			world.shipyard.riders.erase(MOSS)
			world.shipyard.riders.erase(me().id)
			boat.queue_free()
			boat = null
		await get_tree().process_frame
	Net.leave()
	await get_tree().process_frame
	finish()


## A moment in summer, in fresh wind or in a storm.
func _time_of(part: float, storm: bool) -> void:
	for day in range(int(Seasons.LENGTH), 900):
		var now := Clock.DAY * (day + part)
		var wet := Weather.intensity(now)
		var steady := Weather.intensity(now + 14.0)
		if Seasons.blend(now).y > 0.9 and (wet > 0.85 and steady > 0.85 if storm else wet <= 0.0 and steady <= 0.0):
			Clock.now = now
			return


func _friend(id: int, title: String, animal: String) -> void:
	var look := Wardrobe.of_animal(animal)
	Net.roster[id] = {"name": title, "color": look.fur, "look": {"character": look, "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
	Net.people[id] = {"token": title.sha256_text()}
	Net.roster_changed.emit()


func _put(id: int, at: Vector3, yaw: float, swims := false) -> void:
	var p: Player = world.players[id]
	p.held = "hand"
	p.swimming = swims
	p.global_position = at
	p.net_position = at
	p.yaw = yaw


func _acorn(at: Vector3, yaw: float, crew: Array) -> void:
	at.y = Ocean.height(at.x, at.z)
	world.shipyard._ship_card({"id": 7, "kind": Ship.ACORN, "fast": false, "at": at, "yaw": yaw, "title": "Acorn", "paint": -1, "items": {}, "reserved": 0, "shell": false, "bright": false, "roomy": false, "scuffed": false, "lamp": false, "jar": 1.0, "home": 0, "dock": 0, "berth": Ship.Berth.FREE, "left": 0.0, "looks": {}}, PackedInt32Array(crew), 1)
	boat = world.shipyard.ships[7]
	me().yaw = yaw
	me().pitch = -0.10


func _set_sail() -> void:
	_acorn(Vector3(-150, 0, -250), -0.7, [me().id, 0, 0, 0])
	me().camera.make_current()
	press("forward")
	await wait(2.0)


## Two friends sail it, and we look on.
func _set_beside() -> void:
	me().teleport(Vector3(0, Scenery.DECK + 0.05, -36))
	_acorn(Vector3(-150, 0, -250), -0.7, [HAZEL, MOSS, 0, 0])
	cam.make_current()
	_sails = true
	await wait(2.0)


func _set_wake() -> void:
	await _set_beside()


func _set_storm() -> void:
	await _set_beside()


const SPOT := Vector3(-120, 0, -230)

func _set_spot() -> void:
	me().teleport(Vector3(0, Scenery.DECK + 0.05, -36))
	await wait(0.3)
	var to := world.mood.sun.global_basis.z
	var way := Vector3(to.x, 0, to.z).normalized()
	var aside := way.rotated(Vector3.UP, -PI * 0.5)
	_acorn(SPOT + way * 15.0 + aside * 27.0, atan2(aside.x, aside.z), [HAZEL, MOSS, 0, 0])
	cam.make_current()
	_sails = true
	await wait(1.0)


func _set_below() -> void:
	me().teleport(Vector3(9, -3.2, -58))
	await wait(1.0)
	cam.look_at_from_position(Vector3(9, -3.4, -58), Vector3(3, 0.8, -66))
	cam.make_current()


func _set_swim() -> void:
	me().teleport(Vector3(0, Scenery.DECK + 0.05, -36))
	cam.look_at_from_position(Vector3(1.0, 4.1, -57.5), Vector3(7.2, 0, -60.5))
	cam.make_current()
	_put(HAZEL, Vector3(11.0, -1.0, -63.0), 0.0, true)
	_put(MOSS, Vector3(1.2, Scenery.DECK + 0.05, -59.0), -PI * 0.5)


func _set_beach() -> void:
	me().teleport(Vector3(20, 3, -8))
	cam.look_at_from_position(Vector3(24, 2.4, -20.5), Vector3(34, 0.2, -8))
	cam.make_current()


func _set_rain() -> void:
	me().teleport(Vector3(0, Scenery.DECK + 0.05, -52))
	_put(HAZEL, Vector3(-0.8, Scenery.DECK + 0.05, -57.5), 0.2)
	_put(MOSS, Vector3(0.8, Scenery.DECK + 0.05, -58.2), -0.3)
	cam.look_at_from_position(Vector3(0.2, 3.0, -52.5), Vector3(-1.5, 1.6, -62.0))
	cam.make_current()
	await wait(0.5)


func _physics_process(delta: float) -> void:
	if _sails and is_instance_valid(boat):
		boat.last_pilot = world.shipyard._time
		boat.pilot(delta, Vector2(0.10 * sin(time * 0.8), -1.0), 0.0)


## What moves in a part, each picture.
func _step(part: String, t: float) -> void:
	match part:
		"beside", "storm":
			var side := boat.global_basis * Vector3(7.2 if part == "beside" else -6.6, 0, -3.6 + 0.4 * t)
			var at := boat.global_position + side
			cam.look_at_from_position(Vector3(at.x, maxf(Ocean.height(at.x, at.z) + 1.0, 1.6 + 0.5 * boat.global_position.y), at.z), boat.global_position + Vector3(0, 1.0, 0))
		"wake":
			cam.look_at_from_position(boat.global_position + boat.global_basis * Vector3(3.5, 7.0, 10.5), boat.global_position + boat.global_basis * Vector3(0, 0, 1.5))
		"spot":
			var to := world.mood.sun.global_basis.z
			cam.look_at_from_position(Vector3(SPOT.x, Ocean.height(SPOT.x, SPOT.z) * 0.6 + 2.5, SPOT.z), Vector3(SPOT.x + to.x * 40.0, 0.6, SPOT.z + to.z * 40.0))
		"sail":
			me().yaw = boat.rotation.y + 0.18 * sin(t * 0.7)
			me().pitch = -0.08 + 0.05 * sin(t * 0.5)
		"swim":
			var a := t * 0.45
			var to := Vector3(9.5 - 4.6 * sin(a), 0, -61.0 - 3.4 * cos(a))
			var p: Player = world.players[HAZEL]
			var way := Vector3(to.x - p.global_position.x, 0, to.z - p.global_position.z)
			to.y = Ocean.height(to.x, to.z) - Player.FLOAT_AT
			_put(HAZEL, to, atan2(-way.x, -way.z) if way.length() > 0.001 else p.yaw, true)
			if absf(t - 1.6) < 0.009 or absf(t - 3.4) < 0.009:
				Sfx.play_at("splash", Vector3(4.6 + t * 0.6, Ocean.height(5.0, -59.0), -59.6), -4.0)


func _roll(part: String) -> void:
	var fps := String(opts.get("fps", "30")).to_float()
	var still := String(opts.get("still", "-1")).to_float()
	var seconds := String(opts.get("seconds", "5")).to_float() if still < 0.0 else still
	var many := roundi(seconds * fps)
	for i in many + 1:
		Clock.now += 1.0 / fps
		time = i / fps
		_step(part, time)
		await RenderingServer.frame_post_draw
		if still < 0.0 or i == many:
			get_viewport().get_texture().get_image().save_png(folder.path_join("%s_%04d.png" % [part + String(opts.get("day", "")), i] if still < 0.0 else part + String(opts.get("day", "")) + ".png"))
	print("PICTURES  ", part, " ", many)
	var it := SeaRipples.now
	if it != null and it.on and part in ["swim", "beside"]:
		var who: Vector3 = world.players[HAZEL].global_position if part == "swim" else boat.global_position
		var img := it._views[it._which].get_texture().get_image()
		var mid := (Vector2(who.x, who.z) - it._middle()) / SeaRipples.DOT + Vector2(128, 128)
		var high := 0.0
		for y in range(-24, 25):
			for x in range(-24, 25):
				var at := Vector2i(mid) + Vector2i(x, y)
				if at.x >= 0 and at.y >= 0 and at.x < 256 and at.y < 256:
					high = maxf(high, absf(img.get_pixelv(at).r))
		print("RINGS  ", part, ": dot ", mid.round(), " high within 4 m ", snappedf(high, 0.0001), "  last seen ", it._last.size(), "  feet ", snappedf(Ocean.height(who.x, who.z) - who.y, 0.01))
