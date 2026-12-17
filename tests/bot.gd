class_name Bot
extends Node
## Plays through the real inputs, for tests.

var main: Node
var world: World
var fails := 0
var react := 0.22            # seconds before it notices the fish is running
var _surge_seen := 0.0


func _init() -> void:
	process_physics_priority = -10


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


func press(action: String, on := true) -> void:
	if on and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not on and Input.is_action_pressed(action):
		Input.action_release(action)


func tap(action: String) -> void:
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(action)
	await get_tree().physics_frame


func let_go() -> void:
	for a: String in ["forward", "back", "left", "right", "up", "down", "sprint", "reel"]:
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
		_surge_seen = 0.0
		while a.state == Angler.State.FIGHT and result[0] == "":
			var dt := get_physics_process_delta_time()
			_surge_seen = _surge_seen + dt if a.surging else 0.0
			press("reel", _surge_seen < react and me().tension < 0.9)
			await get_tree().physics_frame
		press("reel", false)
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
	await get_tree().process_frame


func open_test_ideas() -> void:
	Net.set_rule("free_ideas", true)


func finish() -> void:
	let_go()
	print("RESULT %s" % ("ok" if fails == 0 else "%d failed" % fails))
	get_tree().quit(1 if fails else 0)
