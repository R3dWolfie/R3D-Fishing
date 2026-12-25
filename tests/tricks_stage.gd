extends Bot
## The tricks of the fish, played with real casts and keys, from the angler's eyes and from beside
## the pier. tricks_stage.tscn -- --out=/folder --show=sprat,butterbelly@out,grumpfish --every=1
## Saves every n-th picture. @out is a friend on the pier who does what we do, seen from outside.
## --part=... shows the old ones, --day=0.3 is the time of day. --clumsy=1 just winds. --check=1 looks for one thing in another
## in every picture, with the check the trailer has.

const PIER := Vector3(0, Scenery.DECK + 0.1, -59)
const HAZEL := 2
const POST := Vector3(Scenery.PIER_HALF - 0.1, 1.6, -59.5)
## Weight, how deep the hook hangs, how hard to cast.
const PLANS := {"sprat": [0.4, 5.0, 0.72], "butterbelly": [1.7, 5.0, 0.62], "grumpfish": [5.4, 8.0, 0.62], "noodle_eel": [7.5, 7.0, 0.66], "lantern_gob": [15.0, 14.0, 0.8], "moonjaw": [52.0, 9.0, 0.9],
	"blind_loach": [3.5, 6.0, 0.4], "twain": [1.8, 5.0, 0.66], "nightbloom": [2.2, 5.0, 0.62], "prismit": [9.0, 7.0, 0.7], "beadle": [3.0, 8.0, 0.62], "lampion": [0.6, 4.0, 0.72], "echo": [40.0, 14.0, 0.8]}

const Clip := preload("res://tests/trailer/clip.gd")
var clip: RefCounted
var opts := {}
var out := ""
var cam := Camera3D.new()
var title := UiKit.label("", 40, UiKit.FOAM)
var outside := false
var every := 1
var shot := 0
var _count := 0
var _name := ""
var _filming := false
var _stage := 0
var _yaw := 0.0
var _pitch := -0.1
var _eye_to := Vector3.ZERO
var _hands := TrickPlayer.new()
var _row := false                # two friends hold on
var _post := false               # once round the post of the pier
var _round := -1.0
var _heave_in := 1.0


func _ready() -> void:
	process_priority = 1000
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			opts[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	out = opts.get("out", "")
	every = int(opts.get("every", "1"))
	seed(12)
	await start()
	get_window().content_scale_size = get_window().size
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 360
	Settings.now.shadows = 1
	Settings.now.tips = true
	Settings.now.chat = false
	Settings.now.places = false
	Settings.now.fishing = int(opts.get("setting", "1"))
	main._fit_pixels()
	Save.look_of_me = Wardrobe.of_animal("otter")
	Save.player_name = "Clover"
	Net.play_solo()
	await get_tree().process_frame
	for rule: Array in [["scary", false], ["hunger", 0.0], ["thirst", 0.0], ["free_building", true]]:
		Net.set_rule(rule[0], rule[1])
	world.lurker.set_physics_process(false)
	world.neighbours.process_mode = Node.PROCESS_MODE_DISABLED
	world.bay.set_physics_process(false)
	Save.line_level = 4
	Save.gear = {"sinker": 3, "box": 3, "reel": 1}
	Save.glow_bait = 9
	Save.money = 214
	Save.tally["hook_glass"] = 1
	Save.tally["caught"] = 40
	for i in 13:
		Save.log_book[str(i)] = {"count": 2, "best": 0.1}
	for tale: Node in [main.hud.first_line, main.hud.deeds, main.hud.moments]:
		tale.process_mode = Node.PROCESS_MODE_DISABLED
		if tale is CanvasItem:
			tale.modulate.a = 0.0
	Save.changed.emit()
	world.add_child(cam)
	cam.far = 900.0
	cam.fov = 60.0
	cam.cull_mask = 0xFFFFF & ~RodModel.HELD_LAYER
	var over := CanvasLayer.new()
	over.layer = 60
	add_child(over)
	over.add_child(title)
	title.add_theme_constant_override("outline_size", 12)
	title.position = Vector2(30, get_window().size.y - 92)
	_fine_day(float(opts.get("day", "0.30")))
	await wait(0.4)
	if opts.has("pages"):
		await _pages()
	if opts.has("holding"):
		await _holding()
	for each: String in String(opts.get("show", "butterbelly" if not opts.has("pages") and not opts.has("holding") else "")).split(",", false):
		_row = "@row" in each
		_post = "@post" in each
		if opts.has("check"):
			clip = Clip.new(self, each)
		await _show(each.get_slice("@", 0), "out" in each or _row)
		if clip != null:
			clip.tell()
			clip = null
	Net.leave()
	await get_tree().process_frame
	finish()


## What the six leave behind: the fish log, the bait page, and the clothes on somebody.
func _pages() -> void:
	title.text = ""
	me().teleport(PIER)
	world.shoal.legends.reset()
	for id: String in ["mother", "kettle"]:
		Save.log_book[str(Legends.species(id))] = {"count": 1, "best": 127.1 if id == "mother" else 38.6}
	Save.give({"marshmallow": 3, "kettle_mint": 3, "slice_honey_cake_2": 3, "bread_honey_loaf_2": 1})
	Save.tools.append_array(["moon_moth", "bread_bead", "spoon"])
	Save.changed.emit()
	for page: String in ["log", "rod"]:
		main.hud.panels.open(page, 0)
		if page == "rod":
			main.hud.panels._rod_tab = "Bait"
			main.hud.panels._show()
		await wait(0.6)
		await _still("page_" + page)
		if page == "log":
			for bar: Node in main.hud.panels.find_children("*", "ScrollContainer", true, false):
				(bar as ScrollContainer).scroll_vertical = 99999
			await wait(0.2)
			await _still("page_log_end")
		main.hud.panels.close()
	main.hud._root.visible = false
	var put := Legends.CLOTHES.keys()
	for i in put.size():
		var id := 11 + i
		_friend(id, ["Hazel", "Moss", "Clover"][i % 3], ["otter", "dog", "cat", "dog", "otter", "sheep"][i])
		var piece: Dictionary = Wardrobe.CLOTHES[put[i]]
		Net.roster[id].look.character.wear = {piece.slot: [put[i], int(piece.dye)]}
	Net.roster_changed.emit()
	await wait(0.4)
	_fine_day(0.30)
	for back in [false, true]:
		for i in put.size():
			var p: Player = world.players[11 + i]
			p.global_position = PIER + Vector3(-1.3 + 1.3 * (i % 3), 0.0, 1.0 + 1.6 * (i / 3))
			p.net_position = p.global_position
			p.yaw = PI if back == false else 0.35
		cam.make_current()
		me().teleport(PIER + Vector3(0, 0, -9.0))
		for row in 2:
			cam.look_at_from_position(PIER + Vector3(0, 1.25, 1.6 * row + 1.0 + 2.6), PIER + Vector3(0, 0.75, 1.6 * row + 1.0))
			for i in put.size():
				world.players[11 + i].visible = i / 3 == row
			await wait(0.7)
			await _still("worn_%d_%s" % [row, "back" if back else "front"])
	for i in put.size():
		Net.roster.erase(11 + i)
		Net.people.erase(11 + i)
	Net.roster_changed.emit()
	await wait(0.3)


## Everybody with a rod in the paw and no fish on it, from in front and from the side.
func _holding() -> void:
	title.text = ""
	main.hud._root.visible = false
	var who := Wardrobe.ANIMALS.keys()
	for i in who.size():
		_friend(11 + i, ["Hazel", "Moss", "Clover"][i % 3], who[i])
	Net.roster_changed.emit()
	await wait(0.4)
	me().teleport(PIER + Vector3(0, 0, -30.0))
	for turn: float in [0.0, 0.9]:
		for part in 5:
			for i in who.size():
				var p: Player = world.players[11 + i]
				p.visible = i / 3 == part
				p.global_position = PIER + Vector3(-1.2 + 1.2 * (i % 3), 0.0, 1.0)
				p.net_position = p.global_position
				p.held = "rod"
				p.yaw = PI + turn
			cam.make_current()
			cam.look_at_from_position(PIER + Vector3(0, 1.35, 4.2), PIER + Vector3(0, 0.85, 1.0))
			await wait(1.4)
			await _still("holds_%d_%d" % [part, roundi(turn)])


func _still(called: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(called + ".png"))


## A dry day in summer without much wind.
func _fine_day(part: float) -> void:
	for day in range(int(Seasons.LENGTH), 900):
		var now := Clock.DAY * (day + part)
		if Seasons.blend(now).y > 0.9 and Weather.intensity(now) <= 0.0 and Weather.intensity(now + 200.0) <= 0.0:
			Clock.now = now
			return


func _friend(id: int, called: String, animal: String) -> void:
	var look := Wardrobe.of_animal(animal)
	Net.roster[id] = {"name": called, "color": look.fur, "look": {"character": look, "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
	Net.people[id] = {"token": called.sha256_text()}
	Net.roster_changed.emit()


func _show(kind: String, from_outside: bool) -> void:
	_stage = 0
	_round = -1.0
	_name = kind + ("_row" if _row else ("_post" if _post else "")) + ("_out" if from_outside and not _row else "")
	shot = 0
	outside = from_outside
	if outside and not world.players.has(HAZEL):
		_friend(HAZEL, "Hazel", "fox")
		await wait(0.3)
	elif not outside and world.players.has(HAZEL):
		for id: int in [HAZEL, 3, 4]:
			Net.roster.erase(id)
			Net.people.erase(id)
		Net.roster_changed.emit()
		await wait(0.2)
	if not _row and world.players.has(3):
		for id: int in [3, 4]:
			Net.roster.erase(id)
			Net.people.erase(id)
		Net.roster_changed.emit()
		await wait(0.2)
	world.shoal.clear()
	world.shoal.landings.clear()
	me().angler.cancel()
	me().angler.drag = FishFight.START_DRAG
	Save.bag.clear()
	Save.tally.erase("trick_" + kind)
	for n: VisualInstance3D in [me()._line_node, me()._hook_node, me()._bead, me()._float, me()._wake]:
		n.layers = 0 if outside else (1 if n != me()._bead else HookView.NOT_OURS)
	me()._shadow.scale = Vector3.ONE * (0.001 if outside else 1.0)
	if kind in Legends.ORDER:
		await _old_one(kind)
		return
	var plan: Array = PLANS[kind]
	me().teleport(PIER)
	me().hold("rod")
	_yaw = float(opts.get("yaw", "0.55"))
	_pitch = -0.12
	me().yaw = _yaw
	me().pitch = -0.12
	me().angler.want_glow = false
	await wait(0.4)
	title.text = FishDB.get_species(FishDB.ids().find(kind)).name
	(cam if outside else me().camera).make_current()
	main.hud._root.visible = not outside
	if kind == "blind_loach":
		await _in_a_cave()
	elif not await cast_to(plan[2], plan[1]):
		print("NOTE  the cast failed")
	else:
		await until(func() -> bool: return -me().hook.y > minf(plan[1] - 0.3, me().bobber.y - world.ground_at(me().bobber) - 0.8), 12.0)
	_bite(kind, plan[0])
	if _row:
		me().teleport(PIER + Vector3(0, 0, 2.2))
	if _post:
		me().teleport(_round_at(0.0))
		_friend(3, "Moss", "rabbit")            # looks on, with a rod in the paw
	_filming = true
	await wait(0.35)
	await tap("reel")
	me().angler.fight._energy *= float(opts.get("breath", "1.0"))
	if _row or _post:
		me().angler.fight.trick.turns = 0      # the row and the post are what we want to see
	_hands = TrickPlayer.new()
	var done := [false]
	var on_catch := func(_s: int, _w: float) -> void: done[0] = true
	world.shoal.caught.connect(on_catch, CONNECT_ONE_SHOT)
	var most := 75.0
	while me().angler.state == Angler.State.FIGHT and most > 0.0:
		most -= get_physics_process_delta_time()
		_play()
		await get_tree().physics_frame
	let_go()
	if opts.has("near"):
		for n: Node in get_tree().root.find_children("*", "VisualInstance3D", true, false):
			var v := n as VisualInstance3D
			if v.is_visible_in_tree() and v is GeometryInstance3D:
				var box := v.global_transform * v.get_aabb()
				if box.size.length() < 60.0 and box.size.length() > 0.8 and box.grow(0.3).has_point(me().eye() + me().look_basis() * Vector3(0, -0.5, -1.0)):
					print("NEAR  ", v.get_path(), " ", box)
	await wait(1.6 if done[0] else 0.6)
	_filming = false
	print("NOTE  %s %s after %.1f s, %d pictures, bag %d" % [_name, "landed" if done[0] else "lost", 75.0 - most, shot, Save.bag.size()])
	if world.shoal.caught.is_connected(on_catch):
		world.shoal.caught.disconnect(on_catch)


## One of the six, from its hello to its goodbye, with everything it does by itself. It comes to the pier for this.
func _old_one(id: String) -> void:
	var old := world.shoal.legends
	old.reset()
	Save.legends.hat = []
	Save.tally.erase("trick_" + id)
	var part: float = {"mother": 0.10, "thief": 0.42, "sunday": 0.30, "mayor": 0.34, "nobody": 0.05, "kettle": 0.52}[id]
	for day in range(int(Seasons.LENGTH), 2000):
		var now := Clock.DAY * (day + part)
		if Legends.hour(id, now) and Weather.intensity(now) <= 0.0 and Weather.intensity(now + 90.0) <= 0.0 and (id == "nobody" or Seasons.fog_bank(now, 1.0) <= 0.0):
			Clock.now = now
			break
	old._spots[id] = Vector3(-4.6, -1.8 if id != "sunday" else -0.9, -72.0) if id != "mayor" else Vector3(5.6, -1.9, -48.6)
	if opts.has("known"):
		old._of(id).who[Legends._token(1)] = 1
	if id == "thief":
		var look := Save.look_of_me.duplicate(true)
		look.wear["hat"] = ["straw_hat", 10]
		Save.look_of_me = look
		Net.show_look()
	Save.give({"marshmallow": 3, "kettle_mint": 3, "slice_honey_cake_2": 3})
	Save.tools.append_array(["moon_moth", "bread_bead"])
	Save.pick_bait({"mother": "bread_bead", "thief": "", "sunday": "marshmallow", "mayor": "slice_honey_cake_2", "nobody": "moon_moth", "kettle": "kettle_mint"}[id])
	me().teleport(PIER + (Vector3(1.1, 0, 9.0) if id == "mayor" else Vector3.ZERO))
	me().hold("rod")
	_yaw = 0.42 if id != "mayor" else -1.45
	_pitch = -0.12
	me().yaw = _yaw
	me().pitch = _pitch
	title.text = FishDB.get_species(Legends.species(id)).name
	(cam if outside else me().camera).make_current()
	main.hud._root.visible = not outside
	_filming = true
	await wait(2.2)
	await cast_to(0.45 if id != "mayor" else 0.16, 3.0)
	print("STAGE  %s cast at picture %d" % [_name, shot])
	await until(func() -> bool: return me().line == Player.Line.BITE, 40.0)
	await wait(0.4)
	await tap("reel")
	print("STAGE  %s hooked at picture %d" % [_name, shot])
	if me().angler.fight != null:
		me().angler.fight._energy *= float(opts.get("breath", "1.0"))
	_hands = TrickPlayer.new()
	var most := 110.0
	while me().angler.state == Angler.State.FIGHT and most > 0.0:
		most -= get_physics_process_delta_time()
		_play()
		await get_tree().physics_frame
	let_go()
	print("STAGE  %s ended at picture %d after %.1f s, landed %d" % [_name, shot, 110.0 - most, int(Save.log_book.get(str(Legends.species(id)), {}).get("count", 0))])
	for i in 60 * 8:
		var to := world.shoal.find_children("*", "LegendShow", false, false)
		if not to.is_empty():
			var way: Vector3 = to[0]._fish.global_position - me().eye()
			_yaw = lerp_angle(_yaw, atan2(-way.x, -way.z), 0.05)
			_pitch = lerpf(_pitch, atan2(way.y, Vector2(way.x, way.z).length()), 0.05)
			me().yaw = _yaw
			me().pitch = _pitch
		await get_tree().physics_frame
	_filming = false


## On dry rock beside a pool in a cave, with the line in it.
func _in_a_cave() -> void:
	var caves := world.caves
	for spot: Vector3 in caves.fish_spots:
		var line := caves.air_line(spot)
		if is_nan(line) or line - spot.y < 1.8:
			continue
		for n in 60:
			var way := Vector3(sin(n * 0.7), 0, cos(n * 0.7))
			var at := spot + way * (2.6 + 0.35 * (n / 9))
			at.y = line + 1.3
			if caves.value(at) > -0.7 or caves.value(at + Vector3.UP * 0.8) > -0.4:
				continue
			var ground := caves.floor_under(at)
			if ground < line + 0.05 or ground > line + 1.0:
				continue
			me().teleport(Vector3(at.x, ground + 0.1, at.z))
			await wait(0.5)
			if not me().is_on_floor():
				continue
			print("NOTE  by a pool at %v, water at %.1f" % [me().global_position, line])
			var a := me().angler
			face(Vector3(spot.x, line, spot.z))
			_yaw = me().yaw
			_pitch = me().pitch
			a._cast_dir = -way
			a.cast_rod = Save.rod
			a._rod = Rods.LIST[Save.rod]
			me().bobber = Vector3(spot.x, line, spot.z)
			a.set_depth = line - spot.y
			a.state = Angler.State.WAIT
			me().line = Player.Line.OUT
			await wait(1.2)
			return
	print("NOTE  no such cave")


func _bite(kind: String, weight: float) -> Shoal.Fish:
	var h := world.shoal
	var f := Shoal.Fish.new()
	f.id = h._next_id + 11
	h._next_id += 12
	f.species = FishDB.ids().find(kind)
	f.weight = weight
	f.pos = me().hook
	f.mode = Shoal.Mode.BITE
	f.timer = Shoal.BITE_GRACE
	f.peer = me().id
	h.fish[f.id] = f
	h._spawn.rpc(f.id, f.species, weight, f.pos)
	h._bite.rpc_id(me().id, f.id, f.species, weight)
	return f


## Two friends behind us. Nobody plays them, so they stand where their own computers would put them.
func _hold_on(delta: float) -> void:
	var heavy := world.together.heavy
	var land := world.together.landing
	for id: int in [3, 4]:
		if not world.players.has(id):
			_friend(id, "Moss" if id == 3 else "Clover", "rabbit" if id == 3 else "cat")
			return
		if me().line == Player.Line.FIGHT:
			land._held[id] = [HAZEL, land._clock + 0.5]
	for id: int in [3, 4]:
		var p: Player = world.players[id]
		var at := heavy._place(p, world.players[HAZEL])
		if at.is_finite():
			p.global_position = p.global_position.lerp(at, 1.0 - exp(-7.0 * delta)) if p.global_position.distance_to(at) < 4.0 else at
			p.net_position = p.global_position
	var f := me().angler.fight
	if f != null:
		f.help = 2
		_heave_in -= delta
		if _heave_in <= 0.0 and me().tension < 0.62:
			_heave_in = 1.5
			land._tug(HAZEL, 3, 1)
			land._tug(HAZEL, 4, 2)
			f.heave(2)
			heavy.heaved()


## Round the post at the end of the pier, from the sea side to the land side.
func _walk_round(delta: float) -> void:
	var f := me().angler.fight
	if f == null or f.elapsed < 4.0:
		return
	if _round < 1.0:
		_round = minf(maxf(_round, 0.0) + delta / 1.9, 1.0)
		var at := _round_at(_round)
		var from := me().global_position
		me().global_position = from.move_toward(Vector3(at.x, from.y, at.z), 4.0 * delta)
		if world.together.heavy.tied.has(1) or _round >= 1.0:
			print("NOTE  the post has it: %s, at picture %d" % [world.together.heavy.tied.has(1), shot])
			_round = 1.0


func _round_at(part: float) -> Vector3:
	var a := lerpf(-2.1, -4.85, smoothstep(0.0, 1.0, part))
	var at := Vector3(POST.x, PIER.y, POST.z) + Vector3(cos(a), 0, sin(a)) * lerpf(1.2, 0.95, part)
	at.x = minf(at.x, 1.42)
	return at


## One step of a good fight, with a calm hand on the view.
func _play() -> void:
	var a := me().angler
	var fight := a.fight
	if fight == null:
		return
	var dt := get_physics_process_delta_time()
	if _row:
		_hold_on(dt)
	if _post:
		_walk_round(dt)
	var to := me().hook - me().eye()
	var yaw := atan2(-to.x, -to.z)
	var pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()) * 0.75 - 0.02, -0.55, 0.75)
	var jump := fight.move == FishFight.Move.JUMP and me().hook.y > -1.0
	var up := fight.move == FishFight.Move.SULK or fight.move == FishFight.Move.DIVE and fposmod(fight.elapsed, 2.0) < 0.95
	var reel := not jump and not up and me().tension < 0.80
	var drag := 1 if jump or me().tension > 0.78 else 3
	var still := false
	var does := _hands.answer(fight, dt)
	if opts.has("clumsy"):
		does = {"reel": true, "drag": 4}       # hears nothing
	if fight.trick != null and fight.trick.stage != _stage:
		_stage = fight.trick.stage
		print("STAGE  %s %s at picture %d, %.1f s" % [_name, ["over", "coming", "on", "good", "bad"][_stage], shot, fight.elapsed])
	if does.has("look") and absf(does.look) > 3.0:
		does.look = 0.0              # a calm hand goes along with it
	if not does.is_empty():
		reel = does.get("reel", reel)
		up = does.get("lift", false)
		drag = does.get("drag", drag)
		yaw -= float(does.get("look", 0.0))
		still = does.has("still")
	elif fight.move < FishFight.Move.LAST_RUN:
		yaw += 0.35 * (1.0 if fight.direction.dot(Basis(Vector3.UP, me().yaw) * Vector3.RIGHT) > 0.0 else -1.0)
	if not still:
		_yaw = lerp_angle(_yaw, yaw, 1.0 - exp(-4.2 * dt))
		_pitch = lerpf(_pitch, pitch, 1.0 - exp(-4.2 * dt))
	me().yaw = _yaw
	me().pitch = _pitch
	press("line_down", a.drag > drag and not Input.is_action_pressed("line_down"))
	press("line_up", a.drag < drag and not Input.is_action_pressed("line_up"))
	press("pick_piece", up)
	press("reel", reel)
	press("interact", a.can_scoop() and fight.phase_left < fight.duration - 0.5 and not Input.is_action_pressed("interact"))


func _process(_delta: float) -> void:
	if outside and world != null and world.players.has(HAZEL):
		var p: Player = world.players[HAZEL]
		var m := me()
		p.global_position = m.global_position
		p.net_position = m.global_position
		for key: String in ["yaw", "pitch", "held", "line", "bobber", "hook", "tension", "fishing_bait"]:
			p.set(key, m.get(key))
		_watch(_delta)
	if outside and world != null and world.players.has(HAZEL) and world.together.heavy.tied.has(1) != world.together.heavy.tied.has(HAZEL):
		var heavy := world.together.heavy
		if heavy.tied.has(1):
			heavy._show_tied(HAZEL, heavy.tied[1][0], heavy.tied[1][1], heavy.tied[1][2], heavy.tied[1][3])
		else:
			heavy._free(HAZEL, true)
	if clip != null and _filming:
		clip.step(_count, get_viewport().get_camera_3d())
	if _filming:
		_count += 1
		if _count % every == 0 and not out.is_empty():
			_save()


## Beside the pier and a little in front, looking at both ends of the line.
func _watch(delta: float) -> void:
	var at := (me().global_position if _row or _post else PIER) + Vector3.UP * 1.0
	var fish := me().hook
	var flat := Vector3(fish.x - at.x, 0, fish.z - at.z)
	var wide := maxf(5.5, flat.length() * 0.80 + maxf(0.0, fish.y - 1.0) * 0.5)
	var along := flat.normalized() if flat.length() > 1.0 else Basis(Vector3.UP, me().yaw) * Vector3.FORWARD
	var beside := along.cross(Vector3.UP) * (1.0 if along.cross(Vector3.UP).x > -0.2 else -1.0)
	var mid := at + flat * 0.5
	var stand := mid + beside * wide + Vector3.UP * (1.1 + wide * 0.10) - along * 0.8
	stand.y = maxf(stand.y, 1.4)
	if _row or _post:
		# Close enough to see their faces.
		beside = Vector3.LEFT if _row else Vector3.RIGHT       # the lamp is on the other side, the post on this one
		stand = at + beside * 4.1 + along * 1.2 + Vector3.UP * 0.55
		mid = at - along * 0.5
	var to := Vector3(mid.x, clampf((at.y + maxf(fish.y, -0.6)) * 0.5, 0.6, 4.5), mid.z)
	if _post:
		stand = POST + Vector3(2.9, 0.75, -0.75)
		to = POST + Vector3(-0.60, 0.22, 0.25)
		if world.players.has(3):
			var moss: Player = world.players[3]
			moss.global_position = Vector3(PIER.x - 0.9, Scenery.DECK, PIER.z + 3.3)
			moss.net_position = moss.global_position
			moss.held = "rod"
			moss.yaw = -1.0
	if not _filming:
		cam.look_at_from_position(stand, to)
		_eye_to = to
	cam.position = cam.position.lerp(stand, 1.0 - exp(-1.7 * delta))
	_eye_to = _eye_to.lerp(to, 1.0 - exp(-3.2 * delta))
	cam.look_at(_eye_to)


func _save() -> void:
	shot += 1
	var n := shot
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join("%s_%04d.jpg" % [_name, n]), 0.93)
