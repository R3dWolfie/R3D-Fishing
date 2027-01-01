extends "res://tests/base.gd"
## Every setting: that it's on a page, does what it says, survives a restart,
## and that the pages fit. Run with: tools/test.sh settings


func _ready() -> void:
	await start()
	b = world.base
	_sane()
	_files()
	await _effects()
	_keys()
	_new_set()
	await _comfort()
	await _time()
	await _pages()
	Settings.put("key_set", "block")
	await _pages()
	await _asked_once()
	Settings.put("key_set", "classic")
	await _rules()
	await _voice()
	await _review()
	await _worlds()
	await wait(0.3)
	finish()


func _sane() -> void:
	var bad := PackedStringArray()
	var seen := {}
	for r: Dictionary in Settings.ROWS:
		if seen.has(r.key) or not r.page in Settings.PAGES or r.about.length() < 10 or r.about.ends_with("."):
			bad.append(r.key)
		seen[r.key] = true
		if Settings._fit(r.key, r.base) != r.base:
			bad.append(r.key + " can't have its own starting value")
	# Nothing in the menu that nobody reads.
	var code := ""
	for dir: String in ["src"] + Array(DirAccess.get_directories_at("res://src")).map(func(d: String) -> String: return "src/" + d):
		for f in DirAccess.get_files_at("res://" + dir):
			if f.ends_with(".gd") and f != "settings_page.gd":
				var text := FileAccess.get_file_as_string("res://%s/%s" % [dir, f])
				code += text.get_slice("const LOOKS", 1) if f == "settings.gd" else text
	for key: String in seen:
		if key in ["volume", "music", "effects", "nature"]:
			continue            # these go by bus, checked below
		if not (code.contains("now.%s" % key) or code.contains("\"%s\"" % key) and code.contains("o.%s" % key)) and not code.contains("o.%s" % key):
			bad.append(key + " does nothing")
	check(bad.is_empty(), "%d settings, each explained and each used somewhere %s" % [seen.size(), bad])


func _files() -> void:
	var other := {}
	for r: Dictionary in Settings.ROWS:
		if r.kind == "toggle":
			other[r.key] = not r.base
		elif r.kind == "slider":
			other[r.key] = r.low + r.step * 2.0
		elif not r.options.is_empty():
			other[r.key] = r.options[0][1] if r.options[0][1] != r.base else r.options[1][1]
	for key: String in other:
		Settings.put(key, other[key])
	Settings.set_person("Hazel", 0.4)
	Controls.bind("lamp", 1, "L")
	Settings._write()
	for key: String in other:
		Settings.now[key] = Settings.row(key).base
	Settings.keys.clear()
	Settings.people.clear()
	Settings._read()
	var lost := other.keys().filter(func(k: String) -> bool: return not (is_equal_approx(Settings.now[k], other[k]) if other[k] is float else Settings.now[k] == other[k]))
	check(lost.is_empty() and Settings.keys.lamp == ["F", "L"] and is_equal_approx(Settings.person("Hazel"), 0.4), "all of them survive a restart %s" % [lost])
	var f := FileAccess.open(Settings.path, FileAccess.WRITE)
	f.store_string('{"fov": "wide", "window": 7, "pixels": 12345, "volume": 99, "glow": "yes", "keys": {"lamp": "F", "nope": ["?"]}, "people": [1], "evil": true, "screen": {}}')
	f.close()
	Settings.keys.clear()
	Settings._read()
	check(Settings.now.fov == 78.0 and Settings.now.window == "maximized" and Settings.now.pixels == 300 and Settings.now.volume == 1.0 and Settings.now.glow and Settings.now.screen == -1 and not Settings.now.has("evil"), "a broken settings file is put right %s" % [[Settings.now.fov, Settings.now.window, Settings.now.pixels, Settings.now.volume, Settings.now.glow, Settings.now.screen]])
	Controls.bind_all()
	for page: String in Settings.PAGES:
		Settings.reset(page)
	Settings.fresh = true
	Settings.adopt({"sensitivity": 0.2, "music": 0.1, "voice_mode": 2.0})
	check(Settings.now.sensitivity == 0.2 and Settings.now.music == 0.1 and Settings.now.voice_mode == 2, "mouse and sound from an older save come along")
	Settings.adopt({"sensitivity": 0.9})
	check(Settings.now.sensitivity == 0.2, "but only once")
	Settings.put("key_set", "classic")
	for page: String in Settings.PAGES:
		Settings.reset(page)


func _effects() -> void:
	Net.play_solo()
	await wait(0.5)
	world.lurker.set_physics_process(false)
	Settings.put("fov", 100.0)
	Settings.put("brightness", 1.4)
	Settings.put("glow", false)
	Settings.put("shadows", 0)
	await wait(0.1)
	check(me().camera.fov == 100.0 and is_equal_approx(world.mood.env.adjustment_brightness, 1.4) and world.mood.env.adjustment_enabled and not world.mood.env.glow_enabled and not world.mood.sun.shadow_enabled, "view, brightness, glow and shadows")
	var grass: MultiMeshInstance3D = get_tree().get_nodes_in_group("meadow")[0]
	var rock: GeometryInstance3D = get_tree().get_nodes_in_group("far_off")[0]
	var far: float = rock.get_meta("far")
	Settings.use_look("Light")
	check(grass.multimesh.visible_instance_count <= ceili(grass.multimesh.instance_count * 0.3) and is_equal_approx(rock.visibility_range_end, far * 0.5) and Settings.look() == "Light", "Light thins the grass and draws less far")
	Settings.use_look("Pretty")
	check(grass.multimesh.visible_instance_count == grass.multimesh.instance_count and is_equal_approx(rock.visibility_range_end, far * 1.8) and get_window().msaa_3d == Viewport.MSAA_2X, "Pretty does the opposite")
	Settings.use_look("Normal")
	var main_script: GDScript = load("res://src/main.gd")
	check(is_equal_approx(main_script.scale_for(1080, 160), 1.0 / 7.0) and is_equal_approx(main_script.scale_for(2160, 300), 1.0 / 7.0) and main_script.scale_for(2160, 0) == 1.0 and main_script.scale_for(64, 300) == 1.0, "pixel size, up to none")
	Settings.put("effects", 0.5)
	Settings.put("music", 0.0)
	Settings.put("volume", 0.25)
	check(absf(AudioServer.get_bus_volume_db(0) + 12.0) < 0.1 and absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Effects")) + 6.0) < 0.1 and AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) < -70.0 and AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Nature")) == 0.0, "each kind of sound by itself")
	Settings.put("fps_cap", 60)
	Settings._on_focus(false)
	var idle := Engine.max_fps
	Settings._on_focus(true)
	check(idle == 30 and Engine.max_fps == 60, "frame limit, and a lower one in the background")
	Settings.reset("Picture")
	Settings.reset("Sound")


func _push(key: int, on := true) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.pressed = on
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


## The other set: three keys that mean what the screen says.
func _new_set() -> void:
	Settings.put("key_set", "block")
	var wrong := PackedStringArray()
	# [prompt, keys, what the keys said before, a thing with a window, right, right with Shift, left, left held, R, R held]
	for row: Array in [
		["", "LMB  Cast    RMB  Rods", "LMB  Cast    RMB  Rods", false, "reel", "", "hit", "", "pick_piece", ""],
		["E  Shop", "LMB  Cast    RMB  Rods", "LMB  Cast    RMB  Rods", false, "interact", "reel", "hit", "", "pick_piece", ""],
		["E  Chest, 3 of 24    LMB  Sign it for fish", "", "", true, "interact", "reel", "hit", "", "", ""],
		["E  Pet Rosie    RMB  Name", "LMB  Feed", "LMB  Eat", false, "reel", "interact", "hit", "", "pick_piece", ""],
		["LMB  Put out honey, $4 each    E  Take $12", "", "", false, "reel", "", "interact", "", "", ""],
		["Tomato, ripe    E  Pick\nHold E  Whole bed", "LMB  Water", "", false, "reel", "", "interact", "", "", ""],
		["Tomato, ripe    E  Pick", "", "", false, "interact", "", "interact", "", "", ""],
		["E  Take crab cakes", "LMB  Put back crab cakes", "", false, "interact", "", "reel", "", "", ""],
		["LMB  Put back crab cakes", "", "", false, "", "", "reel", "", "", ""],
		["HIT  Chop", "", "", false, "reel", "", "hit", "", "", ""],
		["E  Change the price    RMB  Name it", "R  Make it today's special    X  Wipe it off", "", false, "interact", "", "hit", "take_down", "turn", "pick_piece"],
		["E  Sit on the edge", "LMB  Cast    RMB  Rods", "LMB  Cast    RMB  Rods", false, "reel", "interact", "hit", "", "pick_piece", ""],
		["E  Get out", "W  Set off    F  Lantern    RMB  Basket    LMB  Cast", "LMB  Cast    RMB  Rods", false, "reel", "interact", "hit", "", "pick_piece", ""],
		["E  Get out", "W  Set off    F  Lantern    RMB  Basket", "", false, "interact", "", "hit", "", "pick_piece", ""],
		["E  Dock", "RMB  Basket    LMB  Cast", "LMB  Cast    RMB  Rods", false, "interact", "reel", "hit", "", "pick_piece", ""],
		["E  Dock", "RMB  Basket    LMB  Reel in    Wheel  Hook", "LMB  Reel in", false, "reel", "interact", "hit", "", "pick_piece", ""],
		["E  Yes    X  Not now", "", "", false, "interact", "", "take_down", "", "", ""],
		["E  Hold on    B  Give it a fish", "", "", false, "interact", "bait", "hit", "", "", ""],
		["", "LMB  Place    R  Turn    X  Take away", "LMB  Place    R  Turn    X  Take away", false, "reel", "", "hit", "", "turn", ""],
	]:
		var p := KeySets.plan(row[0], row[1], row[2], row[3])
		var got := [p.use, p.use_too, p.hit, p.hit_hold, p.choose, p.choose_hold]
		if got != row.slice(4):
			wrong.append("%s | %s: %s" % [row[0], row[1], got])
	var cast := "LMB  Cast    RMB  Rods"
	var boat := KeySets.plan("E  Board Acorn    RMB  Dock", cast, cast, false, true, true)
	var hand := KeySets.plan("E  Board Acorn    RMB  Dock", "", "", false, true, true)
	check([boat.use, boat.use_too, hand.use] == ["reel", "interact", "interact"], "a moored boat leaves the click to the rod, and has it with empty paws")
	check(wrong.is_empty(), "a press means what the lines on the screen say %s" % [wrong])
	var said := [Controls.say("E  Open"), Controls.say("LMB  Cast    RMB  Rods"), Controls.say("HIT  Chop"), Controls.say("Hold LMB  Skip it over the water"), Controls.say("Hold LMB and circle to mix"), Controls.say("LMB  Reel    LIFT  Lift    Wheel  Drag"), Controls.say("Space  Up    Ctrl  Down    Shift  Faster"), Controls.say("E  Take the cod back    LMB  Put salmon on the ice"), Controls.plain("A soft seat. E to sit"), Controls.sentence("Snow. Look down at it and press E"), Controls.sentence("E  Open"), Controls.key("log"), Controls.key("friends")]
	check(said == ["RMB  Open", "RMB  Cast    R  Rods", "LMB  Chop", "Hold RMB  Skip it over the water", "Hold RMB and circle to mix", "RMB  Reel    LMB  Lift    Wheel  Drag", "Space  Up    Shift  Down    Ctrl  Faster", "LMB  Take the cod back    RMB  Put salmon on the ice", "A soft seat. RMB to sit", "Snow. Look down at it and press RMB", "RMB  Open", "E", "Tab"], "and the lines name the right keys %s" % [said])
	var real := KeySets.BLOCK.keys().filter(func(a: String) -> bool: return InputMap.action_get_events(a).size() != KeySets.BLOCK[a][1].size())
	check(real.is_empty() and InputMap.action_get_events("interact").is_empty(), "every key of the new set is a real one %s" % [real])
	var both := {}
	for a: String in KeySets.BLOCK:
		for k: String in KeySets.BLOCK[a][1]:
			both[k] = int(both.get(k, 0)) + 1
	check(both.values().max() == 1, "and does one thing only")
	Controls.bind("use", 0, "J")
	check(Controls.say("E  Open") == "J  Open" and Settings.keys.is_empty(), "its keys can be changed, and the old set keeps its own")
	Settings.reset("Controls")
	Settings.put("key_set", "classic")
	check(Controls.say("E  Open    LMB  Cast") == "E  Open    LMB  Cast" and Controls.key("log") == "Tab" and not InputMap.action_get_events("interact").is_empty(), "back to the old ones and everything is as it was")


## Somebody who knew the old keys is asked once. Somebody new isn't.
func _asked_once() -> void:
	var path := Settings.path
	Settings.path = path.get_basename() + "_older.json"
	var f := FileAccess.open(Settings.path, FileAccess.WRITE)
	f.store_string('{"fov": 90.0, "keys": {"forward": ["E"], "map": ["N"], "reel": ["K"]}}')
	f.close()
	Settings.keys = {}
	Settings.block_keys = {}
	Settings._read()
	Controls.bind_all()
	check(Settings.ask_keys and Controls.keys_of("forward") == ["E"] and Controls.keys_of("map") == ["N"] and Controls.keys_of("log") == ["I"] and Settings.keys.reel == ["K"], "keys that were moved come along, nothing has two jobs and the pack still has a key (%s)" % [Controls.keys_of("log")])
	Settings._write()
	Settings.ask_keys = false
	Settings._read()
	check(Settings.ask_keys, "without an answer the question comes again")
	main.menu._title()
	await wait(0.1)
	var asked: bool = main.menu._page == "keys"
	for b2: Button in main.menu._root.find_children("*", "Button", true, false):
		if b2.text.begins_with("Go back"):
			b2.pressed.emit()
			break
	await wait(0.1)
	check(asked and main.menu._page == "title" and Settings.now.key_set == "classic", "one question on the title screen, and the old keys are back")
	Settings._write()
	Settings._read()
	main.menu._title()
	check(not Settings.ask_keys and Settings.now.key_set == "classic" and main.menu._page == "title", "and never again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	Settings.fresh = false
	Settings._read()
	check(Settings.fresh and not Settings.ask_keys and Settings.row("key_set").base == "block", "somebody new has the new keys and no question")
	Settings.path = path
	Settings.fresh = false
	Settings.keys = {}
	Settings.block_keys = {}
	Settings.reset("Picture")
	Controls.bind_all()


func _keys() -> void:
	check(Controls.say("E  Open    X  Take down") == "E  Open    X  Take down" and Controls.say("LMB  Chop") == "LMB  Chop", "prompts start as they were")
	Settings.keys["lamp"] = ["H"]
	Controls.bind_all()
	check(Controls.keys_of("call").is_empty() and InputMap.action_get_events("call").is_empty(), "an older custom binding keeps H")
	Settings.reset("Controls")
	var robbed := Controls.bind("interact", 0, "H")
	_push(KEY_H)
	var works := Input.is_action_pressed("interact")
	_push(KEY_H, false)
	_push(KEY_E)
	var old := Input.is_action_pressed("interact")
	_push(KEY_E, false)
	check(works and not old and robbed == "Call your pet or submarine" and Controls.say("E  Open") == "H  Open", "use takes H from the call action and prompts say so")
	robbed = Controls.bind("lamp", 0, "H")
	check(robbed == "Use what you look at" and Controls.keys_of("interact").is_empty() and Controls.say("E  Open") == "(no key)  Open", "a key can only do one thing: taken from \"%s\"" % robbed)
	check(InputMap.get_actions().all(func(a: StringName) -> bool: return not InputMap.action_get_events(a).any(func(e: InputEvent) -> bool: return e is InputEventJoypadMotion or e is InputEventJoypadButton)), "a stick that rests off the middle can't move through the menus")
	Controls.bind("bait", 0, "J")
	check(Controls.say("E  Hold on    B  Give it a fish") == "(no key)  Hold on    J  Give it a fish", "the feeding prompt follows the bait key")
	Controls.bind("reel", 0, "Mouse4")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_XBUTTON1
	click.pressed = true
	check(click.is_action("reel") and Controls.say("LMB  Cast") == "Mouse 4  Cast" and Controls.name_of(click) == "Mouse4", "mouse buttons too")
	Controls.bind("line_up", 0, "PageUp")
	Controls.bind("line_down", 0, "PageDown")
	check(Controls.say("Wheel  Shape") == "PageUp or PageDown  Shape", "and the wheel: %s" % Controls.say("Wheel  Shape"))
	Controls.bind("map", 0, "")
	check(Controls.keys_of("map").is_empty(), "or no key at all")
	# A letter that is also a key must not do anything while you type it.
	Controls.bind("hide", 0, "P")
	var box := LineEdit.new()
	main.menu.add_child(box)
	box.grab_focus()
	var letter := InputEventKey.new()
	letter.physical_keycode = KEY_P
	letter.unicode = 112
	letter.pressed = true
	Controls._input(letter)
	var typed := Controls.clean
	box.free()
	Controls._input(letter)
	check(not typed and Controls.clean, "typing a letter doesn't set off what's on that key")
	Controls.clean = false
	Settings.reset("Controls")
	check(Settings.keys.is_empty() and Controls.keys_of("interact") == ["E"] and Controls.keys_of("down") == ["Ctrl", "C"], "back to normal")
	var unknown := Controls.ACTIONS.keys().filter(func(a: String) -> bool: return InputMap.action_get_events(a).size() != Controls.ACTIONS[a][1].size())
	check(unknown.is_empty(), "every key in the list is a real one %s" % [unknown])


func _comfort() -> void:
	# Tap to run.
	me().teleport(Vector3(0, 1.4, -33))
	await wait(0.4)
	me().yaw = 0.0
	Settings.put("sprint_tap", true)
	press("forward")
	_push(KEY_SHIFT)
	_push(KEY_SHIFT, false)
	await wait(0.6)
	var fast := Vector2(me().velocity.x, me().velocity.z).length()
	press("forward", false)
	await wait(0.4)
	press("forward")
	await wait(0.5)
	var slow := Vector2(me().velocity.x, me().velocity.z).length()
	press("forward", false)
	Settings.put("sprint_tap", false)
	check(fast > 6.5 and slow < 5.0, "one tap runs until you stop (%.1f, then %.1f m/s)" % [fast, slow])
	# Tap to reel, and an easier line.
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -59))
	await wait(0.4)
	var a := me().angler
	var got := {}
	for how in [0, 2]:
		Settings.put("fishing", how)
		a._reset()
		a.species = 3
		a.weight = 7.0
		me().bobber = Vector3(0, 0, -78)
		me().hook = Vector3(0, -15, -78)
		a._begin_fight()
		a.fight._set_move(FishFight.Move.RUN, 9.0)
		a.fight.tension = 0.2
		press("reel")
		await wait(0.4)
		press("reel", false)
		got[how] = me().tension - 0.2
		a._reset()
	check(got[0] < got[2] * 0.6 and got[0] > 0.0, "relaxed fishing strains the line less (%.2f against %.2f)" % [got[0], got[2]])
	Settings.put("fishing", 1)
	Settings.put("reel_tap", true)
	a.species = 0
	a.weight = 0.32
	me().hook = Vector3(0, -6, -78)
	a._begin_fight()
	a.fight._set_move(FishFight.Move.REST, 9.0)
	await tap("reel")
	var at := me().hook.distance_to(a.surfacing_point())
	await wait(0.6)
	var after := me().hook.distance_to(a.surfacing_point())
	check(after < at - 1.0, "one tap keeps reeling (%.1f m to %.1f m)" % [at, after])
	a._reset()
	Settings.reset("Comfort")
	me().shake = 1.0
	me().kick = Vector2(0.3, 0)
	Settings.put("shake", 0.0)
	await get_tree().process_frame
	check(me().camera.global_basis.is_equal_approx(me().look_basis()), "no shaking at all when it's off")
	Settings.put("shake", 1.0)
	var said: Array[String] = []
	Sfx.captioned.connect(func(t: String) -> void: said.append(t))
	Sfx.play("bite")
	Settings.put("captions", true)
	Sfx.play("bite")
	check(said == ["a fish bites"], "captions only when asked for")
	Settings.reset("Comfort")


func _time() -> void:
	var before := Clock.now
	main.menu.open_pause()
	await wait(0.6)
	var still := is_equal_approx(Clock.now, before) or Clock.now - before < 0.1
	main.menu._settings()
	await wait(0.3)
	still = still and Clock.now - before < 0.15
	main.menu.close()
	await wait(0.3)
	check(still and Clock.now > before + 0.2, "time stops on the pause screen and goes on after")
	main.hud.panels.open("pack")
	before = Clock.now
	await wait(0.4)
	var runs := Clock.now > before + 0.2
	Settings.put("pause", 2)
	before = Clock.now
	await wait(0.4)
	check(runs and Clock.now - before < 0.1, "other menus only if you want")
	main.hud.panels.close()
	Settings.put("pause", 0)
	main.menu.open_pause()
	before = Clock.now
	await wait(0.4)
	check(Clock.now > before + 0.2, "or never")
	main.menu.close()
	Settings.reset("Game")


func _pages() -> void:
	var which_set: String = Settings.now.key_set
	main.menu._settings()
	await wait(0.2)
	var sizes := {}
	var bad := PackedStringArray()
	for p: String in Settings.PAGES:
		SettingsPage.page = p
		var page: SettingsPage = main.menu._root.find_children("*", "SettingsPage", true, false)[0]
		page._build()
		await wait(0.15)
		var frame: Control = main.menu._root.get_child(0).get_child(0)
		sizes[frame.size] = p
		var rows := page._list.get_child_count()
		for row: Control in page._list.get_children():
			if row is PanelContainer and row.size.y != SettingsPage.ROW:
				bad.append("%s: a row is %d high" % [p, row.size.y])
			if row.size.x > page._scroll.size.x + 1.0:
				bad.append("%s: a row is too wide" % p)
			var about: String = row.get_meta("about", "")
			var lines := UiKit.FONT.get_multiline_string_size(about, HORIZONTAL_ALIGNMENT_LEFT, 850, 20).y
			if lines > 48.0:
				bad.append("%s: help is too long: %s" % [p, about])
			for l: Label in row.find_children("*", "Label", true, false):
				var need := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				if need > l.size.x + 1.0 and l.text.length() < 60:
					bad.append("%s: \"%s\" is cut off" % [p, l.text])
			for c: Button in row.find_children("*", "Button", true, false):
				var need := c.get_theme_font("font").get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
				if need > c.size.x - 18.0:
					bad.append("%s: button \"%s\" is cut off" % [p, c.text])
		print("  %s: %d rows" % [p, rows])
		# Press everything that steps or switches, the way a mouse would.
		for c: Variant in page._list.find_children("*", "Button", true, false):
			if is_instance_valid(c) and c.text in [">", "On", "Off"]:
				c.pressed.emit()
				await get_tree().process_frame
		page._keep()
		Settings.reset(p)
		Settings.put("key_set", which_set)
		for key: String in Rules.DEFAULTS:      # pressed too, on the Rules page
			Net.set_rule(key, Rules.DEFAULTS[key])
	for open: Callable in [main.menu._title, main.menu._play, main.menu._servers, main.menu._mods, main.menu._pause]:
		open.call()
		await wait(0.15)
		sizes[main.menu._root.get_child(0).get_child(0).size] = true
	main.menu._settings()
	await wait(0.1)
	check(sizes.size() == 1, "every page and every other menu is the same size: %s" % [sizes.keys()])
	check(bad.is_empty(), "nothing is cut off or spills over %s" % [bad])
	# A risky change goes back by itself.
	SettingsPage.page = "Comfort"
	var page: SettingsPage = main.menu._root.find_children("*", "SettingsPage", true, false)[0]
	page._build()
	page._put(0.7, Settings.row("ui_size"))
	await wait(0.2)
	var changed := is_equal_approx(get_window().content_scale_factor, 0.7)
	await wait(SettingsPage.PATIENCE + 0.3)
	check(changed and is_equal_approx(get_window().content_scale_factor, 1.0) and Settings.now.ui_size == 1.0, "a change that might leave you stuck goes back on its own")
	# Setting a key by pressing it.
	SettingsPage.page = "Controls"
	page._build()
	page._listen("lamp", 0)
	_push(KEY_K)
	await wait(0.1)
	var set_k := Controls.keys_of("lamp") == ["K"]
	page._listen("lamp", 0)
	_push(KEY_ESCAPE)
	await wait(0.1)
	check(set_k and Controls.keys_of("lamp") == ["K"] and main.menu._page == "settings", "press a key to set it, Esc to leave it")
	Settings.reset("Controls")
	# Biggest menus still fit.
	for big: float in [0.7, 1.15]:
		Settings.put("ui_size", big)
		await wait(0.1)
		var frame: Control = main.menu._root.get_child(0).get_child(0)
		check(frame.get_global_rect().size.y <= main.menu._root.size.y and frame.get_global_rect().size.x <= main.menu._root.size.x, "menus fit at %d%%" % roundi(big * 100.0))
	Settings.put("ui_size", 1.0)
	main.menu.close()


func _tone(loud: float) -> PackedVector2Array:
	var out_ := PackedVector2Array()
	for i in 4800:
		out_.append(Vector2.ONE * sin(i * 0.06) * loud)
	return out_


func _voice() -> void:
	main.menu._settings()
	SettingsPage.page = "Online"
	var page: SettingsPage = main.menu._root.find_children("*", "SettingsPage", true, false)[0]
	page._build()
	var hear: Button = page._list.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.text == "Hear yourself")[0]
	hear.pressed.emit()
	await wait(0.2)
	var opened := Voice.testing and Voice._mic != null
	Voice.hear_mic(_tone(0.2), 48000.0)
	var loud := Voice.level
	Voice.level = 0.0
	Voice._left.clear()
	Voice.hear_mic(_tone(0.02), 48000.0)
	var soft := Voice.level
	await wait(0.1)
	check(opened and hear.text == "Stop" and loud > 0.8 and soft > 0.1 and soft < 0.6 and page._meter.value > 0.0, "the microphone test works while paused, and the bar moves (%.2f loud, %.2f soft)" % [loud, soft])
	# The bar and "Ignore sounds below" are on one scale.
	Settings.put("voice_mode", 2)
	Settings.put("mic_gate", soft + 0.1)
	Voice.talking = true
	Voice.hear_mic(_tone(0.02), 48000.0)
	var ignored := not Voice.talking
	Settings.put("mic_gate", soft - 0.1)
	Voice.hear_mic(_tone(0.02), 48000.0)
	var heard := Voice.talking
	Settings.put("mic_gain", 3.0)
	Voice.level = 0.0
	Voice.hear_mic(_tone(0.02), 48000.0)
	check(ignored and heard and Voice.level > soft * 1.4, "what's under the line is ignored, what's over it is heard, louder with more gain")
	main.menu.close()
	await wait(0.2)
	check(not Voice.testing and Voice._mic == null and Voice._echo == null, "leaving the page closes the microphone")
	Settings.reset("Online")


func _rules() -> void:
	main.menu._settings()
	SettingsPage.page = "Rules"
	var page: SettingsPage = main.menu._root.find_children("*", "SettingsPage", true, false)[0]
	page._build()
	var bad := SettingsPage.RULES.keys().filter(func(k: String) -> bool: return page._where(SettingsPage.RULES[k][1], Rules.DEFAULTS[k]) < 0)
	check(bad.is_empty() and SettingsPage.RULES.size() == Rules.DEFAULTS.size(), "every world rule is there, with its usual value %s" % [bad])
	for b: Button in page._list.find_children("*", "Button", true, false):
		if b.text == ">":
			b.pressed.emit()
	var changed := Rules.now.duplicate()
	check(Rules.on("scary") and Rules.much("air") == 2.0 and Clock.DAY == 1800.0, "they change while you play %s, day is %d s" % [Rules.now, Clock.DAY])
	Net.leave()
	await wait(0.3)
	Net.play_solo()
	await wait(0.3)
	check(Rules.now == changed, "and the world remembers them")
	main.menu._settings()
	page = main.menu._root.find_children("*", "SettingsPage", true, false)[0]
	for b: Button in page._list.find_children("*", "Button", true, false):
		if b.text.begins_with("Put these"):
			b.pressed.emit()
	check(Rules.now == Rules.DEFAULTS and Save.world_rules[Save.world_slot - 1].is_empty(), "back to normal")
	main.menu.close()


## Things that went wrong once.
func _review() -> void:
	Controls.bind("down", 0, "Ctrl")
	check(Controls.keys_of("down") == ["Ctrl", "C"], "pressing the same key again changes nothing")
	Controls.bind("down", 0, "C")
	check(Controls.keys_of("down") == ["C", "Ctrl"], "the other one swaps them")
	Settings.keys["from_the_future"] = ["K"]
	Controls.bind("lamp", 0, "L")
	_push(KEY_L)
	var on := Input.is_action_pressed("lamp")
	_push(KEY_L, false)
	check(on and Settings.keys.has("from_the_future"), "a key from a newer version is left alone and breaks nothing")
	Settings.keys.clear()
	Controls.bind_all()
	Rules.apply({"scary": "true", "hunger": [], "air": 5})
	check(not Rules.on("scary") and Rules.much("air") == 5.0 and Rules.much("hunger") == 1.0, "one odd rule doesn't stop the others")
	Rules.reset()
	# Someone else is here, we test the microphone and stop while still talking.
	Net.roster[99] = {"name": "Hazel", "color": 1, "look": {}}
	Voice.test(true)
	Voice._hold = 0.3
	Voice._left.append_array([0.5, 0.5])
	Voice.test(false)
	check(Voice._mic == null and Voice._hold == 0.0 and Voice._left.is_empty(), "nothing said during the test goes out afterwards")
	Net.roster.erase(99)
	var a := me().angler
	a.species = 0
	a.weight = 0.3
	a.fish = -1
	a._begin_fight()
	a._tapped_on = true
	a._fight(0.01)
	check(not a._tapped_on, "switching to tap to reel doesn't start by itself")
	a._reset()
	world.lurker.mode = Lurker.Mode.CHARGE
	Net.set_rule("scary", false)
	check(world.lurker.mode == Lurker.Mode.LEAVE, "a creature turned friendly lets go")
	world.lurker.reset()
	Controls.bind("interact", 0, "Mouse1")
	main.hud.panels.open("pack")
	await wait(0.2)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	main.hud.panels._input(click)
	check(main.hud.panels.kind == "pack", "clicks stay clicks in a window, even with \"use\" on the mouse")
	main.hud.panels.close()
	Settings.reset("Controls")


func _worlds() -> void:
	Net.leave()
	var menu: Menu = main.menu
	var had := World.peek(1)
	Save.world_rules[0] = {"air": 5.0}
	menu._play_tab = "Singleplayer"
	menu._play()
	_press(menu._root, "Throw away")
	check(not had.is_empty() and World.peek(1) == had, "throwing a world away asks first")
	_press(menu._root, "Really?")
	check(World.peek(1).is_empty() and World.thrown_away(1) and Save.world_rules[0].is_empty(), "then it's gone, rules and all")
	_press(menu._root, "Bring back")
	check(World.peek(1) == had and not World.thrown_away(1) and Save.world_rules[0] == {"air": 5.0}, "and comes back as it was")
	Save.world_rules[0] = {}
	_press(menu._root, "Throw away")
	_press(menu._root, "Really?")
	Save.world_slot = 1
	menu._title()
	check(menu._last_place() == "", "nothing to resume without a world")
	_press(menu._root, "Play")
	_press(menu._root, "Start")
	await wait(0.4)
	world.save_world()
	check(Net.active and Save.world_slot == 1 and not World.thrown_away(1) and not FileAccess.file_exists(World.world_path(1) + ".deleted"), "a new world takes the place of the old one for good")
	Net.leave()
	await wait(0.2)
	check(menu._last_place().begins_with("World 1, day 1"), "Resume says where it goes: %s" % menu._last_place())
	_press(menu._root, "Resume")
	await wait(0.3)
	check(Net.active and Net.roster.size() == 1, "and goes there")
	# The length of a day changes while the world is closed: same day, same time.
	Clock.now = Clock.DAY * 2.4
	Net.leave()
	await wait(0.2)
	Save.world_rules[0] = {"day_minutes": 30.0}
	Clock.DAY = 99.0
	check(World.peek(1).day == 3, "the world list says day 3, whatever was played before")
	menu._start(1)
	await wait(0.2)
	check(absf(Clock.now / Clock.DAY - 2.4) < 0.01 and Clock.DAY == 1800.0, "longer days don't move the calendar (day %.2f)" % (Clock.now / Clock.DAY + 1.0))
	Save.world_rules[0] = {}
	Net.leave()
	await wait(0.2)
	# Settings, everything back.
	menu._settings()
	SettingsPage.page = "Game"
	var page: SettingsPage = menu._root.find_children("*", "SettingsPage", true, false)[0]
	page._build()
	# Whoever's work we use is named, with their whole licence.
	var said := func() -> String: return "\n".join(page.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	var read: Array = []
	for words: Array in [["MIT licence", "Permission is hereby granted"], ["Open Font License", "SIL OPEN FONT LICENSE"], ["BSD licence", "Carnegie Mellon University"], ["Many licences", "Jolt Physics"]]:
		_press(page, "What we use from others")
		_press(page, words[0])
		read.append(words[1] in said.call())
		_press(page, "Back")
		await wait(0.05)
		_press(page, "Back")
		await wait(0.05)
	check(read == [true, true, true, true], "credits: the engine, the letters, the dictionary, and what the engine is made with %s" % [read])
	Settings.put("fov", 100.0)
	Controls.bind("map", 0, "N")
	_press(page, "Put everything back to normal")
	var still: bool = Settings.now.fov == 100.0
	_press(page, "Really?")
	check(still and Settings.now.fov == 78.0 and Settings.keys.is_empty(), "everything back to normal, also after asking")


func _press(page: Control, text: String) -> void:
	for x: Button in page.find_children("*", "Button", true, false):
		if x.text == text:
			x.pressed.emit()
			return
	check(false, "no button says \"%s\"" % text)
