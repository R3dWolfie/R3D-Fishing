class_name Bot
extends Node
## Plays through the real inputs, for tests.

var main: Node
var world: World
var fails := 0
var reader: WordsReader                 # R3D_READ=/file: writes down what the screen says in more than two lines


func _init() -> void:
	process_physics_priority = -10


func coop_port(fallback: int) -> int:
	var override := OS.get_environment("R3D_TEST_PORT")
	return override.to_int() if override.is_valid_int() else fallback


## Host: what stands here now, for whoever was quick and came in before all of it was built.
func show_home() -> void:
	for peer: int in multiplayer.get_peers():
		world.base.send_to(peer)


func me() -> Player:
	return world.me


func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


func until(cond: Callable, seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		if cond.call():
			return true
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	return cond.call()


## With R3D_KEYS=block the same tests run on the other set. The bot then does what a person
## would: it reads what the screen offers and presses that. Says so when the screen doesn't.
var _stands_in := {}                 # word -> the real key that's down for it
var gaps := {}


func how(action: String) -> Array:
	var plan := Controls.plan
	if me() != null and me().angler.state == Angler.State.FIGHT:
		return ["hit" if action in ["pick_piece", "lift"] else "use", "", 0.0]
	if action == "reel" and me() != null and (plan.says.has("HIT") and not me().hands.keys.contains("LMB  Place") or me().held in ["axe", "pick"]):
		return ["hit", "", 0.0]                    # chopping, digging and drilling is the left button's
	if action == plan.use:
		return ["use", "", 0.0]
	if action == "bait" and plan.says.get("B", []) == ["bait", ""]:
		return ["bait", "", 0.0]
	if action == plan.use_too:
		return ["use", "down", 0.0]
	if action == plan.hit and not plan.hit_hold.is_empty():
		return ["hit", "", 0.05]
	if action == plan.hit or action == "hit":
		return ["hit", "", 0.0]
	if action == plan.hit_hold:
		return ["hit", "", KeySets.HOLD + 0.1]
	if action == plan.choose:
		return ["choose", "", 0.0]
	if action == plan.choose_hold:
		return ["choose", "", KeySets.HOLD + 0.1]
	if action == "take_down" and plan.piece and me() != null:
		var p := me().hands.aimed_piece()
		return ["hit", "", TakeApart.seconds(p.kind) + 0.2 if p != null else 0.9]
	if KeySets.HOME.has(action):
		var words: String = me().hands.prompt.replace("\n", " / ") + "  |  " + me().hands.keys if me() != null else ""
		if not gaps.has(action + words):
			gaps[action + words] = true
			print("NOTE  gap: %s with \"%s\"" % [action, words])
		return ["bait" if action == "bait" else KeySets.HOME[action], "", 0.0]
	return [action, "", 0.0]


## One of the keys that exist in the block set, down or up.
func _real(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func press(action: String, on := true) -> void:
	if Controls.block() and (KeySets.HOME.has(action) or _stands_in.has(action)):
		if on and not _stands_in.has(action):
			_stands_in[action] = ["use", "", 0.0]
			if me() == null or me().angler.state != Angler.State.FIGHT:
				await get_tree().physics_frame           # what we look at is on the screen first
				await get_tree().physics_frame
			if not _stands_in.has(action):
				return
			var way := how(action)
			_stands_in[action] = way
			if way[1]:
				_real(way[1], true)
			if not Input.is_action_pressed(way[0]):
				_real(way[0], true)
		elif not on and _stands_in.has(action):
			var way: Array = _stands_in[action]
			_stands_in.erase(action)
			if way[1]:
				_real(way[1], false)
			_real(way[0], false)
		return
	if not Controls.block():
		action = KeySets.SAME.get(action, action)
	if on and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not on and Input.is_action_pressed(action):
		Input.action_release(action)


## Reads the line on the screen like a person does and presses the very key it names for these words.
## False when nothing on the screen says them. With `seconds` it stays down that long.
func tap_said(words: String, seconds := 0.12) -> bool:
	for i in 3:
		await get_tree().physics_frame
	var h := me().hands
	var line := Controls.say_now(h.shown()) + "\n" + Controls.say_now(h.shown_keys())
	for part: String in line.replace("\n", "    ").split("    ", false):
		var at := part.find("  ")
		if at < 0 or not part.substr(at + 2).begins_with(words):
			continue
		var down: Array[String] = []
		for name_: String in part.left(at).trim_prefix("Hold ").split("+"):
			for action: String in Controls.list():
				if Controls.key(action) == name_ and action in (KeySets.BLOCK if Controls.block() else Controls.ACTIONS):
					down.append(action)
					break
		for action in down:
			_real(action, true)
		await wait(KeySets.HOLD + 0.15 if part.begins_with("Hold ") and seconds < KeySets.HOLD else seconds)
		down.reverse()
		for action in down:
			_real(action, false)
		await get_tree().physics_frame
		await get_tree().physics_frame
		return not down.is_empty()
	print("NOTE  nothing says \"%s\": %s" % [words, line.replace("\n", " / ")])
	return false


func tap(action: String) -> void:
	if Controls.block() and action == "flip" and me().held == "bucket":
		for i in 4:                                   # turning it all the way round flips it
			await tap("turn")
		return
	if Controls.block() and action == "pick_piece" and me().held == "hammer":
		main.hud.panels.open("build")                # its window is reached through the pack there
		await wait(0.2)
		return
	if Controls.block() and KeySets.HOME.has(action):
		await get_tree().physics_frame               # what we look at is on the screen first
		await get_tree().physics_frame
		var way := how(action)
		if OS.has_environment("R3D_SAY"):
			print("NOTE  %s is %s with \"%s  |  %s\"" % [action, way, me().hands.prompt.replace("\n", " / "), me().hands.keys] if me() != null else "")
		if way[1]:
			_real(way[1], true)
		_real(way[0], true)
		await get_tree().physics_frame
		await get_tree().physics_frame
		if way[2] > 0.0:
			await wait(way[2])
		_real(way[0], false)
		if way[1]:
			_real(way[1], false)
		await get_tree().physics_frame
		await get_tree().physics_frame
		return
	if Controls.block() and action == "last_tool":
		me().pick(me().last_hot)
		return
	if not Controls.block():
		action = KeySets.SAME.get(action, action)
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(action)
	await get_tree().physics_frame


func let_go() -> void:
	for a: String in ["forward", "back", "left", "right", "up", "down", "sprint", "reel", "pick_piece", "interact", "line_up", "line_down"]:
		press(a, false)


func face(to: Vector3) -> void:
	var d := to - me().eye()
	me().yaw = atan2(-d.x, -d.z)
	me().pitch = atan2(d.y, Vector2(d.x, d.z).length())


func cast_to(strength: float, hook_depth: float) -> bool:
	## Holds the button until the power bar is about right, like a person would.
	var a := me().angler
	a.set_depth = minf(hook_depth, a.max_depth())
	press("reel", false)
	await get_tree().physics_frame
	press("reel")
	await until(func() -> bool: return a.state == Angler.State.CHARGE and a.power >= strength, 4.0)
	press("reel", false)
	return await until(func() -> bool: return a.state == Angler.State.WAIT, 5.0)


## Waits for a bite, hooks it and fights it. Returns "caught", "none", "lost" or "stolen".
func fish_once(wait_for := 60.0) -> String:
	var a := me().angler
	var result := [""]
	var on_catch := func(_s: int, _w: float) -> void: result[0] = "caught"
	var on_steal := func() -> void: result[0] = "stolen"
	world.shoal.caught.connect(on_catch, CONNECT_ONE_SHOT)
	world.shoal.stolen_from_me.connect(on_steal, CONNECT_ONE_SHOT)
	if await until(func() -> bool: return me().line == Player.Line.BITE, wait_for):
		await wait(0.3)
		await tap("reel")
		await play_fish(func() -> bool: return result[0] == "")
		await until(func() -> bool: return result[0] != "", 0.5)
		if result[0] == "":
			result[0] = "lost"
	else:
		result[0] = "none"
	if world.shoal.caught.is_connected(on_catch):
		world.shoal.caught.disconnect(on_catch)
	if world.shoal.stolen_from_me.is_connected(on_steal):
		world.shoal.stolen_from_me.disconnect(on_steal)
	if a.state == Angler.State.WAIT:
		await tap("reel")
	await wait(0.2)
	return result[0]


func play_fish(still_on: Callable, scoop := true, limit := 195.0, tap_reel := false) -> void:
	var a := me().angler
	var press_reel := false
	var tapped := false
	var drag_wait := false
	var scoop_wait := false
	var left := limit
	var hands := TrickPlayer.new()
	while a.state == Angler.State.FIGHT and still_on.call() and left > 0.0:
		var fight := a.fight
		var dt := get_physics_process_delta_time()
		left -= dt
		var does := hands.answer(fight, dt) if fight.move < FishFight.Move.LAST_RUN else {}
		if not does.is_empty():
			if not does.has("still"):
				face(me().hook)
				me().yaw -= float(does.get("look", 0.0))
			press("pick_piece", does.get("lift", false) and fight.mode != 0)
			var wind: bool = does.get("reel", true) or fight.mode == 0
			press("reel", wind if not tap_reel else not Input.is_action_pressed("reel") and wind != a._tapped_on)
			var want: int = does.get("drag", a.drag)
			press("line_down", not drag_wait and a.drag > want and not fight.easy())
			press("line_up", not drag_wait and a.drag < want and not fight.easy())
			drag_wait = not drag_wait
			await get_tree().physics_frame
			tapped = a._tapped_on
			continue
		face(me().hook)
		if fight.mode != 0 and fight.move < FishFight.Move.LAST_RUN:
			var left_aim := Basis(Vector3.UP, me().yaw + 0.68) * Vector3.FORWARD
			var right_aim := Basis(Vector3.UP, me().yaw - 0.68) * Vector3.FORWARD
			me().yaw += 0.68 if fight.direction.dot(left_aim) < fight.direction.dot(right_aim) else -0.68
		var jump := fight.move == FishFight.Move.JUMP and me().hook.y > -1.0
		var drag := 1 if jump or me().tension > 0.78 else (3 if fight.power > 1.5 else 4)
		press("line_down", not drag_wait and a.drag > drag and not fight.easy())
		press("line_up", not drag_wait and a.drag < drag and not fight.easy())
		drag_wait = not drag_wait
		var up := fight.move == FishFight.Move.SULK or fight.move == FishFight.Move.DIVE and fposmod(fight.elapsed, 2.0) < 0.95
		press("pick_piece", up and not jump and fight.mode != 0)
		press_reel = fight.mode == 0 or not jump and not up and me().tension < 0.84
		if tap_reel:
			if Input.is_action_pressed("reel"):
				press("reel", false)
			elif press_reel != tapped and fight.move != FishFight.Move.NET:
				press("reel")
				tapped = press_reel
		else:
			# One key does both in the block set, so it's let go before it scoops.
			press("reel", press_reel and (scoop or fight.mode != 0) and not (Controls.block() and scoop and a.can_scoop()))
		press("interact", scoop and a.can_scoop() and not scoop_wait)
		scoop_wait = not scoop_wait
		await get_tree().physics_frame
	for key: String in ["reel", "interact", "pick_piece", "line_down", "line_up"]:
		press(key, false)


func swim_to(to: Vector3, close := 1.5, seconds := 60.0) -> bool:
	press("forward")
	var ok := await until(func() -> bool:
		face(to)
		return me().eye().distance_to(to) < close or me().frozen, seconds)
	press("forward", false)
	return ok and not me().frozen


func start() -> void:
	main = load("res://main.tscn").instantiate()
	main.name = "Main"          # where it sits in the real game, so servers find it
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	world = main.world
	world.surprises.set_process(false)          # no odd morning in the middle of a test, see tests/surprises.gd
	await get_tree().process_frame
	if OS.has_environment("R3D_READ"):
		reader = WordsReader.new(main)
		add_child(reader)


func open_test_ideas() -> void:
	Net.set_rule("free_ideas", true)


func finish() -> void:
	let_go()
	if reader != null:
		reader.report()
	print("RESULT %s" % ("ok" if fails == 0 else "%d failed" % fails))
	get_tree().quit(1 if fails else 0)
