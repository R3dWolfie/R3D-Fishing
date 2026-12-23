extends Bot
## The hook glass: when it opens and closes, what it says, where its camera stands, and
## that nothing of it is left when the line is in. With --server=<folder> it looks at a
## server with nobody at it instead.

const PIER := Vector3(0, Scenery.DECK + 0.1, -59)
const PORT := 24745

var glass: HookGlass


func _ready() -> void:
	seed(5)
	await start()
	if GameServer.wanted():
		await wait(0.5)
		check(main.hud == null and _all("HookGlass").is_empty() and _all("HookView").is_empty() and not HookGlass.looking, "a server has no hook glass and no second camera")
		finish()
		return
	glass = main.hud.hook_glass
	for role: String in ["host", "guest"]:
		if OS.get_cmdline_user_args().has("--role=" + role):
			await call("_" + role)
			finish()
			return
	Net.play_solo()
	Net.set_rule("scary", false)
	world.lurker.set_physics_process(false)
	world.lurker.mode = Lurker.Mode.LEAVE
	world.lurker._timer = 9999.0
	Save.line_level = 8
	Save.gear = {"sinker": 3, "box": 3}
	Save.glow_bait = 20
	await wait(0.4)
	await _script_time()
	await _opens()
	await _switched_off()
	await _says()
	await _moment()
	await _big_one()
	await _camera()
	await _places()
	_words_fit()
	finish()


## The host moves the fish. The guest only sees where they are, and has to work out the rest.
func _host() -> void:
	check(Net.host({"port": coop_port(PORT)}) == "", "host started")
	world.lurker._calm = 9999.0
	world.shoal.clear()
	me().teleport(PIER)
	if not await until(func() -> bool: return world.players.size() == 2, 30.0):
		check(false, "a guest joins")
		return
	var guest: Player
	for p: Player in world.players.values():
		if not p.local:
			guest = p
	Save.line_level = 8
	await _cast(5.0, PIER + Vector3(-0.8, 0, 0), 0.5)
	if not await until(func() -> bool: return guest.line == Player.Line.OUT and guest.hook.y < -5.4, 25.0):
		check(false, "the guest casts")
		return
	await wait(1.5)
	var f := _put("butterbelly", guest.hook - me().hook + Vector3(5.0, 0.4, -3.0), Shoal.Mode.LURED, 1.5)
	f.peer = guest.id
	f.nibbles = 1
	check(await until(func() -> bool: return f.mode == Shoal.Mode.BITE or f.mode == Shoal.Mode.HOOKED, 15.0), "the fish bites the guest's hook")
	check(glass.view != null and glass.sense.feel < HookSense.Feel.CURIOUS, "the host's own glass isn't fooled by it: %s" % glass.sense.words)
	check(guest._bead.visible and guest._bead.layers == 1, "the guest's line has its glass bead")
	await until(func() -> bool: return world.players.size() == 1, 25.0)


func _guest() -> void:
	await wait(1.0)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest connects")
	if not await until(func() -> bool: return Net.active and world.players.size() == 2, 20.0):
		check(false, "guest enters the bay")
		return
	await wait(1.0)
	Save.line_level = 8
	await _cast(6.0, PIER + Vector3(0.8, 0, 0), -0.4)
	check(await until(func() -> bool: return glass.view != null, 4.0), "the guest has a glass too")
	var tags := world.players.values().filter(func(p: Player) -> bool: return p._name_tag != null)
	check(await until(func() -> bool: return tags[0]._name_tag.layers == HookView.NOT_OURS, 3.0), "without name tags in it")
	var seen := {}
	var bit := await until(func() -> bool:
		seen[glass.sense.feel] = true
		return me().line == Player.Line.BITE, 30.0)
	await wait(0.3)
	check(bit and seen.has(HookSense.Feel.CURIOUS) and seen.has(HookSense.Feel.NIBBLE) and glass.sense.feel == HookSense.Feel.BITE, "a guest sees it come, nibble and bite")
	me().angler.cancel()
	await wait(0.8)
	check(glass.view == null and tags[0]._name_tag.layers == 1, "closed, and the name tag is back")
	Net.leave()


func _all(kind: String) -> Array:
	return get_tree().root.find_children("*", kind, true, false)


## The class name of a script isn't one of the engine's, so find_children can't see it.
func _views() -> Array:
	return get_tree().root.find_children("*", "SubViewport", true, false).filter(func(n: Node) -> bool: return n is HookView and not n.is_queued_for_deletion())


func _cast(deep: float, from := PIER, yaw := 0.0) -> bool:
	me().teleport(from)
	me().hold("rod")
	await wait(0.2)
	me().yaw = yaw
	me().pitch = -0.1
	return await cast_to(0.9, deep)


func _settle(deep: float) -> void:
	await until(func() -> bool: return absf(-me().hook.y - deep) < 0.3, 8.0)
	await wait(0.7)


func _put(kind: String, off: Vector3, mode := Shoal.Mode.SWIM, weight := 1.0) -> Shoal.Fish:
	var h := world.shoal
	var f := Shoal.Fish.new()
	f.id = h._next_id
	h._next_id += 1
	f.species = FishDB.ids().find(kind)
	f.weight = weight
	f.pos = me().hook + off
	f.home = f.pos
	f.goal = f.pos
	f.goal_left = 60.0
	f.mode = mode
	f.timer = 14.0
	f.look = 1.2 if mode == Shoal.Mode.LURED else 0.0
	f.peer = me().id if mode != Shoal.Mode.SWIM else 0
	h.fish[f.id] = f
	h._spawn.rpc(f.id, f.species, weight, f.pos)
	return f


## The script part of it with the whole bay's fish in the water.
func _script_time() -> void:
	await _cast(8.0)
	await _settle(8.0)
	var began := Time.get_ticks_usec()
	for i in 600:
		glass._live(1.0 / 60.0)
	var each := (Time.get_ticks_usec() - began) / 600.0
	print("NOTE  script time %.0f microseconds a frame with %d fish in the bay" % [each, world.shoal.views.size()])
	check(each < 1500.0, "open, it takes little of a frame")
	me().angler.cancel()
	await wait(0.6)


func _opens() -> void:
	world.shoal.clear()
	await wait(0.2)
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	Save.tally.erase("hook_glass")
	main.hud.note("Something else first", 1.6)
	check(glass.view == null and _views().is_empty() and not glass.visible, "no glass with the line in")
	me().teleport(PIER)
	me().hold("rod")
	await wait(0.2)
	me().yaw = 0.0
	press("reel")
	await until(func() -> bool: return me().angler.state == Angler.State.CHARGE and me().angler.power > 0.85, 4.0)
	var charging := glass.view == null
	press("reel", false)
	var flying := true
	while me().angler.state == Angler.State.FLY or me().angler.state == Angler.State.CHARGE:
		flying = flying and glass.view == null
		await get_tree().physics_frame
	check(charging and flying, "and none while casting")
	check(await until(func() -> bool: return glass.view != null, 2.0) and me().hook.y < -0.2, "it opens when the hook goes under (at %.2f)" % me().hook.y)
	check(world.mood.sun.layers == HookView.NOT_OURS and me().camera.cull_mask & HookView.OURS == 0 and me().camera.cull_mask & HookView.NOT_OURS != 0, "its light isn't in the main view, and the sun still is")
	check(HookGlass.looking and _views().size() == 1, "one camera, and the fish know about it")
	await wait(0.8)
	check(glass._open > 0.95 and glass._open < 1.1 and glass.visible, "it's open")
	check(glass.view.size.x >= 24 and glass.view.size.x <= 140 and glass.view.positional_shadow_atlas_size == 0 and not glass.view._sun.shadow_enabled, "a small picture without shadows (%d across)" % glass.view.size.x)
	var shots := [0]
	var frames := 0
	var count := func() -> void:
		if glass.view.render_target_update_mode == SubViewport.UPDATE_ONCE:
			shots[0] += 1
			glass.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for i in 120:
		await get_tree().process_frame
		count.call()
		frames += 1
	check(shots[0] >= 25 and shots[0] <= 32, "15 pictures a second while nothing happens (%d in 2 s of %d frames)" % [shots[0], frames])
	check(await until(func() -> bool: return main.hud._note.text.begins_with("The glass shows"), 4.0) and float(Save.tally.get("hook_glass", 0)) == 1.0, "the first time it says what it is, and that's remembered: %s" % main.hud._note.text)
	await tap("reel")
	check(await until(func() -> bool: return glass.view == null, 2.0), "reeling in closes it")
	await wait(0.3)
	check(_views().is_empty() and not glass.visible and not HookGlass.looking and world.mood.sun.layers == 1, "nothing of it is left and the sun is as it was")
	check(absf(Performance.get_monitor(Performance.OBJECT_NODE_COUNT) - nodes) <= 2, "the same number of nodes as before (%d, %d)" % [nodes, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	check(main.hud._pickup_box.offset_right == -24.0 and main.hud._prompt.offset_right == 0.0, "the things beside it are back in their place")


func _switched_off() -> void:
	Settings.put("hook_glass", 0)
	await _cast(5.0)
	await wait(0.8)
	check(me().angler.state == Angler.State.WAIT and glass.view == null and not glass.visible, "switched off it stays away")
	Settings.put("hook_glass", 1)
	await wait(0.8)
	check(glass.view != null, "switched on again it opens on the line that's out")
	_sizes()
	Controls.set_menu_open(true)
	check(await until(func() -> bool: return glass.view == null, 1.0), "a menu puts it away")
	Controls.set_menu_open(false)
	check(await until(func() -> bool: return glass.view != null, 1.0), "and it comes back after")
	Settings.put("hook_glass", 0)
	check(await until(func() -> bool: return glass.view == null, 1.0), "switching it off closes it at once")
	Settings.put("hook_glass", 2)
	await wait(0.2)
	me().angler.cancel()
	await wait(0.6)
	check(glass.view == null, "a cancelled line closes it")
	await _cast(5.0)
	await wait(0.6)
	Net.leave()
	await wait(0.4)
	check(glass.view == null and not HookGlass.looking, "leaving the world closes it")
	Net.play_solo()
	await wait(0.5)
	world.lurker.set_physics_process(false)


## The picture's dots and the glass on all kinds of windows: [lines, what one unit is on
## the screen, height in units, the size of the world's dots].
func _sizes() -> void:
	var fine := true
	var told := PackedStringArray()
	for window: Array in [[600, 0.703, 853.0, 2.0], [720, 1.0, 720.0, 2.0], [720, 1.15, 626.0, 2.0], [1080, 1.5, 720.0, 4.0], [1440, 2.0, 720.0, 5.0], [2160, 3.0, 720.0, 7.0], [1080, 1.05, 1028.0, 4.0], [2160, 3.0, 720.0, 1.0]]:
		var was := 0.0
		for size: float in HookGlass.SIZES.slice(1):
			var fitted := HookGlass.fit(size, float(window[2]) - HookGlass.foot(window[2]) - HookGlass.HEAD, window[1], window[3])
			var wide := fitted.x * fitted.y / float(window[1])
			fine = fine and fitted.x <= 140 and fitted.x >= 60 and wide > was and wide < 250.0 and wide + HookGlass.foot(window[2]) + HookGlass.HEAD < float(window[2]) + 8.0
			was = wide
			told.append("%d x %d" % [fitted.x, fitted.y])
	check(fine, "small, normal and big on eight windows: %s" % ", ".join(told))


func _says() -> void:
	world.shoal.clear()
	await _cast(6.0)
	await wait(0.3)
	check(-me().hook.y > 5.0 or glass.sense.words.is_empty(), "no words while the hook goes down")
	await _settle(6.0)
	check(glass.sense.words == "Nobody about just now" and glass.sense.pal == null, "nobody there: %s" % glass.sense.words)
	# Too far down for this hook.
	var deep := _put("grumpfish", Vector3(4, -10, 2))
	await wait(0.5)
	check(glass.sense.way == 1 and glass.sense.words == "More fish further down", "fish live deeper: %s" % glass.sense.words)
	world.shoal._take(deep)
	world.shoal._respawns.clear()
	me().angler.set_depth = 24.0
	await _settle(24.0)
	_put("sprat", Vector3(3, 19, 1))
	await wait(0.5)
	check(glass.sense.way == -1 and glass.sense.words == "More fish higher up", "fish live higher: %s" % glass.sense.words)
	world.shoal.clear()
	# Glow bait only, and only a name for fish we know.
	me().angler.set_depth = 36.0
	await wait(1.0)
	var here := -me().hook.y
	_put("lantern_gob", Vector3(3, 0, 1))
	await wait(0.6)
	check(here > 32.0 and glass.sense.words == "This one wants glow bait", "wrong bait: %s at %.0f m" % [glass.sense.words, here])
	Save.log_book["4"] = {"count": 1, "best": 9.0}
	await wait(0.4)
	check(glass.sense.words == "Lantern Gob wants glow bait", "by its name once we've caught one: %s" % glass.sense.words)
	me().glow_bait = true
	me().angler.want_glow = true
	await wait(0.4)
	check(glass.sense.words == "One fish about", "with glow bait on it: %s" % glass.sense.words)
	me().angler.want_glow = false
	world.shoal.clear()
	# The floor.
	me().angler.set_depth = 60.0
	var early := false
	var told := await until(func() -> bool:
		var says := glass.sense.words == "That's the bottom"
		early = early or says and me().hook.y > me().angler._bottom + 0.8
		return says, 9.0)
	check(told and not early, "the floor stops it, and only then it says so: %s" % glass.sense.words)
	check(await until(func() -> bool: return glass.sense.words == "Nobody about just now", 5.0), "for a moment")
	check(HookSense.lure_words(Baits.code("bread_bead"), 14.0) == "Bread bead works down to 9 m" and HookSense.lure_words(Baits.code("bread_bead"), 5.0).is_empty(), "a lure at the wrong depth")
	var was := Clock.now
	Clock.now = Clock.DAY * 2.4
	check(HookSense.lure_words(Baits.code("moon_moth"), 10.0) == "Moon moth works after dark" and HookSense.lure_words(Baits.code("sun_minnow"), 10.0) == "Sun minnow works around sunrise", "or at the wrong time")
	Clock.now = was
	check(HookSense.lure_words(0, 5.0).is_empty() and HookSense.lure_words(Baits.code(DeepData.LURE), 5.0).is_empty(), "nothing to say about a plain hook")
	me().angler.cancel()
	await wait(0.6)


## From the first look to the scoop.
func _moment() -> void:
	world.shoal.clear()
	await _cast(6.0)
	await _settle(6.0)
	var f := _put("butterbelly", Vector3(5.0, 0.5, -3.0), Shoal.Mode.LURED, 1.4)
	Save.log_book.erase("1")
	var curious := await until(func() -> bool: return glass.sense.feel == HookSense.Feel.CURIOUS, 3.0)
	check(curious and glass.sense.words == "Something new is curious" and glass.sense.pal == world.shoal.views[f.id], "a fish on its way: %s, %.1f m off" % [glass.sense.words, f.pos.distance_to(me().hook)])
	f.nibbles = 1
	check(await until(func() -> bool: return glass.sense.feel == HookSense.Feel.NIBBLE, 8.0) and glass.sense.words == "Something new is curious", "then it nibbles, and the line stays")
	check(await until(func() -> bool: return me().line == Player.Line.BITE, 9.0), "then it bites")
	await wait(0.35)
	var view: FishView = world.shoal.views[f.id]
	var mouth := view.position + view._facing * view.scale.z * 0.44
	check(glass.sense.feel == HookSense.Feel.BITE and glass.sense.words.is_empty() and glass._bite > 0.5 and mouth.distance_to(me().hook) < 0.45, "with its mouth on the hook (%.2f m)" % mouth.distance_to(me().hook))
	await tap("reel")
	await wait(1.2)
	check(me().angler.state == Angler.State.FIGHT and glass.view != null and glass.sense.feel == HookSense.Feel.FIGHT and glass.sense.pal == view and glass.sense.words in ["", "Close to the rocks"], "the glass follows the fight without a word")
	var seen := true
	var worst := 0.0
	for i in 40:
		await get_tree().physics_frame
		await get_tree().physics_frame
		if me().angler.state != Angler.State.FIGHT:
			break
		var off := rad_to_deg((-glass.view.cam.global_basis.z).angle_to(me().hook - glass.view.cam.global_position))
		worst = maxf(worst, off)
		seen = seen and off < HookView.LENS * 0.5
	check(seen, "the fish stays in the picture (%.0f degrees off at most)" % worst)
	me().angler.cancel()
	await wait(0.6)
	check(glass.view == null and not view.bait.is_finite(), "over, and the fish is let go of")


## A Moonjaw is longer than the camera's usual distance.
func _big_one() -> void:
	world.shoal.clear()
	me().angler.want_glow = true
	await _cast(30.0)
	await _settle(30.0)
	var f := _put("moonjaw", Vector3(4.0, 0.4, -3.0), Shoal.Mode.LURED, 78.0)
	var inside := 0
	var looks := 0
	var circled := 0.0
	var angle := NAN
	var close := INF
	var began := Engine.get_physics_frames()
	while me().line != Player.Line.BITE and Engine.get_physics_frames() - began < 900:
		await get_tree().physics_frame
		var view: FishView = world.shoal.views.get(f.id)
		if view == null or glass.view == null:
			break
		var to := view.position - glass.view.cam.global_position
		looks += 1
		close = minf(close, to.length())
		if to.length() < view.scale.z * 0.55:
			inside += 1
		var around := atan2(f.pos.x - me().hook.x, f.pos.z - me().hook.z)
		if f.mode == Shoal.Mode.LURED and f.pos.distance_to(me().hook) < 3.5:
			circled += absf(angle_difference(angle, around)) if not is_nan(angle) else 0.0
			angle = around
	check(me().line == Player.Line.BITE and inside == 0, "the camera keeps out of a big fish (%.1f m at least, %d looks)" % [close, looks])
	print("NOTE  it went %.0f degrees round the hook first" % rad_to_deg(circled))
	me().angler.want_glow = false
	me().angler.cancel()
	await wait(0.6)


## Where the camera stands, for hooks all over the map.
func _camera() -> void:
	var look := HookView.new()
	look.world = world
	glass.add_child(look)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40
	var spots: Array[Array] = []
	while spots.size() < 160:
		var at := Vector2(rng.randf_range(-300, 300), rng.randf_range(-400, 200))
		var ground := world.terrain.height(at.x, at.y)
		if ground > -0.75 or world.terrain.is_cut(at.x, at.y):
			continue
		var drop := minf(-ground - 0.5, 110.0)
		var level := Ocean.height(at.x, at.y)
		spots.append([Vector3(at.x, level - maxf(0.35, drop * (1.0 if spots.size() % 3 == 0 else rng.randf())), at.y), level])
	var sea := spots.size()
	for at: Vector3 in world.caves.fish_spots:
		var line := world.caves.air_line(at)
		if spots.size() < sea + 40 and world.caves.value(at) < -0.45:
			spots.append([at, 0.0 if is_nan(line) else line])
	print("NOTE  %d spots at sea, %d in caves" % [sea, spots.size() - sea])
	var buried := 0
	var dry := 0
	var lost := 0
	var behind := 0
	for spot: Array in spots:
		var hook: Vector3 = spot[0]
		look._hook = Vector3.INF
		for i in 24:
			look.follow(1.0 / 15.0, hook, spot[1], null, HookSense.Feel.QUIET)
		var at := look.cam.global_position
		var ground := world.terrain.height(at.x, at.z)
		if at.y < ground + 0.1 and (world.caves.value(at) > -0.1):
			buried += 1
		if at.y > float(spot[1]) - 0.1:
			dry += 1
		var off := (-look.cam.global_basis.z).angle_to(hook - at)
		if off > deg_to_rad(HookView.LENS * 0.45) or at.distance_to(hook) > 5.5 or at.distance_to(hook) < 0.3:
			lost += 1
		if not _open_between(hook, at):
			behind += 1
	check(buried == 0 and dry == 0, "the camera is never in the ground or out of the water (%d, %d of %d)" % [buried, dry, spots.size()])
	check(lost == 0 and behind <= 2, "it always sees the hook (%d looking away, %d behind something)" % [lost, behind])
	look.free()
	check(world.mood.sun.layers == 1, "the sun is back")


func _open_between(a: Vector3, b: Vector3) -> bool:
	for i in 9:
		var at := a.lerp(b, i / 8.0)
		if at.y < world.terrain.height(at.x, at.z) - 0.25 and world.caves.value(at) > 0.0:
			return false
	return true


## Light and haze in all kinds of water.
func _places() -> void:
	var look := HookView.new()
	look.world = world
	glass.add_child(look)
	var was := Clock.now
	var bright := []
	for plan: Array in [[-2.0, 2.3], [-20.0, 2.3], [-60.0, 2.3], [-5.0, 2.84]]:
		Clock.now = Clock.DAY * float(plan[1])
		look.follow(0.1, Vector3(0, plan[0], -100), 0.0, null, HookSense.Feel.QUIET)
		look.shoot(0.0)
		bright.append(look.brightness)
		check(look.env.fog_enabled and look.cam.far <= 32.0 and look.env.ambient_light_energy > 0.2 and look.render_target_update_mode == SubViewport.UPDATE_ONCE, "%.0f m down at %.2f: light %.2f, lamp %.2f" % [-plan[0], plan[1] - 2.0, look.brightness, look._lantern.light_energy])
	check(bright[0] > bright[1] and bright[1] > bright[2] and bright[0] > bright[3] and look.env != world.mood.env, "darker with depth and at night, in its own haze")
	Clock.now = was
	look.free()


func _words_fit() -> void:
	var font: Font = glass._font
	var longest := ""
	var wide := 0.0
	for s: Dictionary in FishDB.LIST:
		for line: String in ["%s is curious", "%s wants glow bait"]:
			var w := font.get_string_size(line % s.name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 23).x
			if w > wide:
				wide = w
				longest = line % s.name
	for id: String in Baits.LIST:
		for deep: float in [0.5, 200.0, 10.0]:
			var line := HookSense.lure_words(Baits.code(id), deep)
			var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 23).x
			if w > wide:
				wide = w
				longest = line
	check(wide < 360.0, "the longest words are short enough: \"%s\", %.0f" % [longest, wide])
