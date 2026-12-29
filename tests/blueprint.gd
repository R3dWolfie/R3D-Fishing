extends "res://tests/base.gd"
## A home drawn before it's built: on the drawing board with a real mouse, as blue ghosts in the world,
## and built from them with the hammer. Alone, then two on one plan: tools/test.sh blueprint [--solo|--coop]

const PORT := 24741
const DECK := Vector3i(4, 0, -20)        # over the sea beside the pier
var role := "solo"
var sync := ""
var plan: Blueprint
var heard: Array[String] = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="): role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="): sync = arg.trim_prefix("--sync=")
	await start()
	b = world.base
	plan = world.blueprint
	b.said.connect(func(words: String) -> void: heard.append(words))
	world.lurker.set_physics_process(false)
	Save.player_name = role.capitalize()
	if role == "solo":
		Net.play_solo()
	elif role == "host":
		check(Net.host({"port": coop_port(PORT)}) == "", "host opens the port")
	else:
		await wait(3.0)
		Net.join("127.0.0.1:%d" % coop_port(PORT))
	if role != "guest":
		open_test_ideas()
		for rule: String in ["hunger", "thirst"]: Net.set_rule(rule, 0.0)
	if role == "solo":
		await _solo()
	else:
		await _pair()
	finish()


func _solo() -> void:
	await wait(0.4)
	await _paper()
	await _hammer()
	await _under_water()
	_kept()
	Net.leave()


## Draws floors, walls and a door with the mouse, takes some back, and looks at the bill.
func _paper() -> void:
	b.load_state([[1, "floor", Vector3i(2, 0, -20), 0, Vector3.ZERO, 0.0, {}], [2, "floor", Vector3i(3, 0, -20), 0, Vector3.ZERO, 0.0, {}]])
	me().teleport(Pieces.center(Vector3i(3, 0, -20)) + Vector3.UP * 0.1)
	if not Save.tools.has("hammer"):
		Save.tools.append("hammer")
	me().hold("hammer")
	me().hands.builder.choose("")
	await wait(0.3)
	check(me().hands.keys.contains("R  Blueprint"), "the hammer says how (%s)" % me().hands.keys)
	await tap("turn")
	await wait(0.3)
	var page := _page()
	check(page != null, "R opens the drawing board")
	if page == null:
		return
	check(BlueprintPage.tool == "floor" and page.level == 0, "with floors, on the storey we stand on")
	await _stroke(page, [Vector2(12, -60), Vector2(15, -60), Vector2(18, -60)])
	check(plan.marks.size() == 3 and plan.marks.has(Base.key(DECK, 0)), "one stroke draws three floors (%d)" % plan.marks.size())
	await _stroke(page, [Vector2(6, -60)])
	check(plan.marks.size() == 3, "not where one stands already")
	await _stroke(page, [Vector2(18, -60)])
	check(plan.marks.size() == 2, "a click on a planned one takes it back")
	page.choose("wall")
	await _stroke(page, [Vector2(12, -61.2), Vector2(15, -61.2)])
	check(plan.marks.get(Base.edge_key(DECK, 3), [""])[0] == "wall" and plan.marks.size() == 4, "walls go on the edge near the mouse (%d)" % plan.marks.size())
	page.choose("door")
	await _stroke(page, [Vector2(15, -61.2)])
	check(plan.marks[Base.edge_key(DECK + Vector3i(1, 0, 0), 3)][0] == "door" and plan.marks.size() == 4, "a door takes the place of a wall")
	page.choose("roof")
	await _stroke(page, [Vector2(12, -60)])
	check(plan.marks.has(Base.key(DECK + Vector3i.UP, 1)), "a roof goes over the floor we look at")
	await wait(0.2)
	check(plan.cost() == {"plank": 3 + 3 + 3 + 4 + 3} and page._cost.text.contains("of 16 plank"), "it adds up what's still needed (%s)" % page._cost.text)
	page.choose("pod")
	await _stroke(page, [Vector2(12, -57)])
	check(plan.marks.size() == 5, "no glass room up in the air")
	page.choose(BlueprintPage.ERASE)
	await _stroke(page, [Vector2(12, -60)])
	check(not plan.marks.has(Base.key(DECK, 0)) and not plan.marks.has(Base.key(DECK + Vector3i.UP, 1)) and plan.marks.has(Base.edge_key(DECK, 3)), "rubbing out a square leaves its wall")
	plan.ask({Base.key(DECK, 0): ["floor", 1], Base.key(DECK + Vector3i.UP, 1): ["roof", 1]}, [])
	page.climb(1)
	check(page.level == 1, "one storey up")
	main.hud.panels.close()
	await wait(0.2)


## In the world: seen with a hammer, built with a click, one after the other while the button is held.
func _hammer() -> void:
	check(await until(func() -> bool: return plan.visible and plan._drawn.has("floor") and plan._drawn.floor.multimesh.instance_count == 2, 2.0), "with the hammer in the paw the plan stands there")
	me().hold("rod")
	await wait(0.3)
	check(not plan.visible, "and without it there's nothing to see")
	me().hold("hammer")
	me().hands.builder.choose("")
	face(Pieces.center(DECK))
	await wait(0.4)
	check(me().hands.prompt == "LMB  Build the floor\n3 plank", "looking at a ghost says what it takes (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await wait(0.3)
	check(b.pieces.size() == 2 and heard.is_empty() and plan.marks.size() == 5, "without planks nothing is built")
	Save.give({"plank": 40})
	await tap("reel")
	check(await until(func() -> bool: return b.slots.has(Base.key(DECK, 0)), 2.0) and not plan.marks.has(Base.key(DECK, 0)), "a click builds it, and the ghost is gone")
	check(Save.count("plank") == 37, "for its price (%d left)" % Save.count("plank"))
	Input.action_press("reel")
	var up := await until(func() -> bool:
		face(Blueprint.middle(plan.marks.keys()[0]) if not plan.marks.is_empty() else Pieces.center(DECK))
		return plan.marks.is_empty(), 12.0)
	Input.action_release("reel")
	check(up and b.pieces.size() == 7, "holding the button builds the rest, one after the other (%d pieces, %d planned)" % [b.pieces.size(), plan.marks.size()])
	check(b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == "door" and p.cell == DECK + Vector3i(1, 0, -1) and p.dir == 1), "the door is where it was drawn")
	plan.ask({Base.key(Vector3i(6, 0, -20), 0): ["floor", 1]}, [])
	face(Pieces.center(Vector3i(6, 0, -20)))
	me().teleport(Pieces.center(Vector3i(5, 0, -20)) + Vector3.UP * 0.1)
	await wait(0.4)
	face(Pieces.center(Vector3i(6, 0, -20)))
	await wait(0.3)
	await tap("take_down")
	await wait(0.2)
	check(plan.marks.is_empty(), "X leaves a ghost out")
	plan.ask({Base.key(Vector3i(6, 0, -20), 0): ["floor", 1]}, [])
	b.build("floor", Vector3i(6, 0, -20), 0, Vector3.ZERO, 0.0)
	check(await until(func() -> bool: return plan.marks.is_empty(), 2.0), "built without looking at the plan counts as well")


## A row of glass rooms and a dome.
func _under_water() -> void:
	b.load_state([[1, "pod", Vector3i(5, -2, -15), 0, Vector3.ZERO, 0.0, {}]])
	Save.give({"copper": 40, "glass": 60, "rope": 4})
	var add := {}
	for x in range(6, 9):
		add[Base.key(Vector3i(x, -2, -15), 1)] = ["pod", 1]
	add[Base.key(Vector3i(10, -2, -15), 1)] = ["big_dome", 1]
	plan.ask(add, [])
	check(plan.cost() == {"copper": 16, "glass": 25, "rope": 2}, "three rooms and a dome (%s)" % plan.cost())
	me().teleport(Pieces.center(Vector3i(5, -2, -15)) + Vector3.UP * 0.1)
	me().hold("hammer")
	me().hands.builder.choose("")
	var done := [0]
	for k in 60:
		if plan.marks.is_empty():
			break
		var last := Vector3i(5, -2, -15)
		for x in range(6, 9):
			if b.is_room(Vector3i(x, -2, -15)): last.x = x
		me().teleport(Pieces.center(last) + Vector3.UP * 0.1)
		face(Pieces.center(last + Vector3i(1, 0, 0)) + Vector3.UP * 1.2)
		await wait(0.2)
		await tap("reel")
		await wait(0.2)
		done[0] += 1
	check(plan.marks.is_empty() and b.is_room(Vector3i(10, -2, -15)) and b.is_room(Vector3i(8, -2, -15)), "rooms and the dome grow out of their ghosts (%d clicks)" % done[0])


func _kept() -> void:
	plan.ask({Base.key(Vector3i(5, -2, -17), 1): ["pod", 1], Base.edge_key(Vector3i(3, 0, -20), 1): ["window", 1]}, [])
	var state: Variant = bytes_to_var(var_to_bytes(plan.save_state()))
	plan.load_state({})
	check(plan.marks.is_empty(), "a new world has no plan")
	plan.load_state(state)
	check(plan.marks.size() == 2, "the plan is kept with the world")
	plan.load_state({"x": 3, Vector4i.ZERO: ["cannon", 1], Base.key(Vector3i.ZERO, 0): ["floor", 1]})
	check(plan.marks.size() == 1, "and rubbish in a save is left out")
	plan.load_state(null)


## Two on one plan: what one draws the other sees and builds.
func _pair() -> void:
	check(await until(func() -> bool: return Net.active and world.players.size() == 2, 30.0), "both are here")
	await wait(1.0)
	if role == "host":
		plan.ask({Base.key(DECK, 0): ["floor", 1]}, [])
	check(await until(func() -> bool: return plan.marks.has(Base.key(DECK, 0)), 8.0), "both see what the host drew")
	await meet("one")
	if role == "guest":
		plan.ask({Base.key(DECK + Vector3i(1, 0, 0), 0): ["floor", 1], Base.key(DECK + Vector3i(0, 3, 0), 1): ["pod", 1]}, [])
	check(await until(func() -> bool: return plan.marks.has(Base.key(DECK + Vector3i(1, 0, 0), 0)), 8.0), "and what the guest drew")
	await wait(0.8)
	check(plan.marks.size() == 2, "a glass room in the air is refused for both (%d)" % plan.marks.size())
	await meet("two")
	if role == "guest":
		me().teleport(Vector3(0, Scenery.DECK + 0.1, -58))
		Save.give({"plank": 9})
		await wait(0.6)
		b.build("floor", Vector3i(2, 0, -20), 0, Vector3.ZERO, 0.0)
		await wait(0.4)
		b.build("floor", Vector3i(3, 0, -20), 0, Vector3.ZERO, 0.0)
		await wait(0.4)
		b.build("floor", DECK, 0, Vector3.ZERO, 0.0)
	check(await until(func() -> bool: return b.slots.has(Base.key(DECK, 0)) and not plan.marks.has(Base.key(DECK, 0)), 10.0), "the guest builds one, and it's off the plan for both")
	await meet("done")


func meet(what: String) -> void:
	FileAccess.open(sync.path_join("%s_%s" % [what, role]), FileAccess.WRITE).store_string("x")
	await until(func() -> bool: return FileAccess.file_exists(sync.path_join("%s_%s" % [what, "guest" if role == "host" else "host"])), 40.0)


func _page() -> BlueprintPage:
	var all: Array = main.hud.panels.find_children("*", "BlueprintPage", true, false)
	return all[0] if not all.is_empty() else null


## A stroke with the left button through these spots of the world.
func _stroke(page: BlueprintPage, spots: Array) -> void:
	var on := page.get_global_transform_with_canvas()
	for i in spots.size() + 1:
		var at: Vector2 = on * page.to_screen(spots[mini(i, spots.size() - 1)].x, spots[mini(i, spots.size() - 1)].y)
		if i == 0 or i == spots.size():
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = i == 0
			e.position = at
			page.get_viewport().push_input(e, true)
		else:
			var e := InputEventMouseMotion.new()
			e.position = at
			e.button_mask = MOUSE_BUTTON_MASK_LEFT
			page.get_viewport().push_input(e, true)
		await get_tree().process_frame
	await wait(0.3)
