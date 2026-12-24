extends Bot
## The hotbar: scroll, number keys, dragging, things to eat and place, pinned pieces.


func _ready() -> void:
	await start()
	Save.tools = ["rod", "hammer", "axe"]
	Save.pack = {}
	Save.hotbar = []
	Hotbar.first_fill()
	Save.hot = 0
	Net.play_solo()
	Net.set_rule("free_building", true)
	world.lurker.set_physics_process(false)
	await wait(0.3)
	check(Save.hotbar == ["rod", "axe", "", "hammer", "", "", "", "", ""], "an old save keeps its tools where they were (%s)" % [Save.hotbar])
	await _hands()
	await _items()
	await _pieces()
	await _windows()
	_old_save()
	finish()


func _wheel(action: String) -> void:
	await tap(action)
	await wait(0.05)


func _hands() -> void:
	me().teleport(Vector3(0.6, 1.34, -50))
	await wait(0.2)
	check(me().held == "rod", "starts with the rod out")
	await _wheel("line_down")
	check(me().held == "axe" and Save.hot == 1, "the wheel goes on to the next thing")
	await _wheel("line_down")
	check(me().held == "hand", "an empty place is an empty paw")
	await _wheel("line_up")
	await _wheel("line_up")
	await _wheel("line_up")
	check(Save.hot == 8, "and round from the first to the last")
	await tap("slot4")
	check(me().held == "hammer" and me().building(), "number keys pick a place")
	await tap("last_tool")
	check(Save.hot == 8, "Q goes back to what you held before")
	await tap("slot1")
	me().yaw = -PI / 2
	me().pitch = -0.3
	check(await cast_to(0.4, 4.0), "cast with the rod")
	var deep := me().angler.set_depth
	await _wheel("line_down")
	check(me().held == "rod" and me().angler.set_depth > deep, "with a line out the wheel moves the hook instead")
	me().angler.cancel()
	await wait(0.2)


func _items() -> void:
	Save.give({"tomato": 2, "plank": 9, "pot": 1})
	await wait(0.1)
	check("tomato" in Save.hotbar and "pot" in Save.hotbar and not "plank" in Save.hotbar, "new things you can hold hop into free places (%s)" % [Save.hotbar])
	Save.food = 40.0
	check(me().hold_item("tomato") and me().held == "item" and me().held_item == "tomato", "holds a tomato")
	await wait(0.1)
	check(me().hands.keys == "LMB  Eat", "says what the mouse does with it")
	await tap("reel")
	check(Save.food > 44.0 and Save.count("tomato") == 1, "left mouse eats it")
	Save.food = 40.0
	await wait(0.1)
	await tap("reel")
	await wait(0.15)
	check(not "tomato" in Save.hotbar and me().held == "hand", "the last one leaves an empty place")
	check(me().hold_item("pot") and me().building() and me().hands.builder.kind == "pot", "a pot in hand is ready to be put down")
	me().yaw = 0.0
	me().pitch = -0.7
	await wait(0.4)
	await tap("reel")
	await wait(0.3)
	var pots := world.base.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "pot")
	check(pots.size() == 1 and Save.count("pot") == (1 if Rules.on("free_building") else 0), "placed without a hammer (%s)" % me().hands.builder.why)
	Save.take({"pot": Save.count("pot")})
	await wait(0.15)
	check(me().held != "item", "nothing left to hold")
	for i in 9:
		Save.hotbar[i] = ["rod", "axe", "piece:wall", "hammer", "piece:floor", "piece:door", "piece:rail", "piece:roof", "piece:stairs"][i]
	Save.give({"pick": 1})
	check("pick" in Save.hotbar and Save.tools.has("pick"), "a new tool always finds room (%s)" % [Save.hotbar])


func _pieces() -> void:
	Save.hotbar = ["rod", "axe", "piece:wall", "hammer", "piece:floor", "", "", "", ""]
	await tap("slot3")
	check((me().held == "hammer" or Controls.block() and me().held_item == "piece:wall") and me().hands.builder.kind == "wall", "a pinned piece comes with the hammer, or by itself")
	await tap("slot5")
	check(me().hands.builder.kind == "floor", "and the next one")
	await tap("slot4")
	me().hands.builder.choose("window")
	check(me().hands.builder.kind == "window" and Hotbar.now() == "hammer", "the hammer itself keeps what you chose in the window")
	await tap("slot3")
	await tap("slot4")
	check(me().hands.builder.kind == "window", "also after a pinned piece")
	var builder := me().hands.builder
	var turned := builder._turns
	await tap("turn")
	check(builder._turns == turned + 1, "R turns")
	await _wheel("line_down")
	check(Hotbar.now() == "piece:floor", "the wheel only moves along the hotbar")


var _pressed := false


func _mouse(at: Vector2, button := 0, down := false) -> void:
	var event: InputEventMouse
	if button:
		var click := InputEventMouseButton.new()
		click.button_index = button as MouseButton
		click.pressed = down
		_pressed = down and button == MOUSE_BUTTON_LEFT
		event = click
	else:
		var move := InputEventMouseMotion.new()
		move.relative = Vector2(20, 0)
		event = move
	if _pressed:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = at
	event.global_position = at
	get_window().push_input(event, true)
	await get_tree().process_frame


func _middle(node: Control) -> Vector2:
	return node.get_global_rect().get_center()


func _windows() -> void:
	var panels: Panels = main.hud.panels
	Save.hotbar = ["rod", "", "", "hammer", "", "", "", "", ""]
	Save.pack = {"seed_tomato": 3, "wood": 4}
	panels.open("pack")
	await wait(0.2)
	var card: Control = panels.get_child(0).get_child(0)
	check(card.size.x <= 901.0 and card.size.y <= 601.0, "the pack with the hotbar fits (%v)" % card.size)
	var slots := panels.find_children("*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return n.has_meta("hot"))
	check(slots.size() == 9, "the pack window shows the nine places")
	var seed_button := _pack_place(panels, "seed_tomato")
	check(seed_button != null, "found the seeds in the pack")
	if seed_button != null:
		seed_button.mouse_entered.emit()
		panels._opened_at = -1000        # the test runs faster than the clock
		var key := InputEventAction.new()
		key.action = "slot6"
		key.pressed = true
		panels._input(key)
		await wait(0.1)
		check(Save.hotbar[5] == "seed_tomato", "pointing at something and pressing 6 puts it there")
		await _mouse(_middle(panels.find_children("*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return n.has_meta("hot"))[5]))
		var from := _middle(panels.find_children("*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return n.has_meta("hot"))[5])
		var to := _middle(panels.find_children("*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return n.has_meta("hot"))[1])
		await _mouse(from, MOUSE_BUTTON_LEFT, true)
		for i in 8:
			await _mouse(from.lerp(to, (i + 1) / 8.0))
		await _mouse(to, MOUSE_BUTTON_LEFT, false)
		await wait(0.1)
		check(Save.hotbar[1] == "seed_tomato" and Save.hotbar[5] == "", "dragged it to another place (%s)" % [Save.hotbar])
		Hotbar.put(1, "seed_tomato")
		panels.open("pack")
		await wait(0.15)
		var third := _middle(panels.find_children("*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return n.has_meta("hot"))[1])
		await _mouse(third)
		await _mouse(third, MOUSE_BUTTON_RIGHT, true)
		await _mouse(third, MOUSE_BUTTON_RIGHT, false)
		await wait(0.1)
		check(Save.hotbar[1] == "" and Save.count("seed_tomato") == 3, "right click puts it away, it stays in the pack")
	# The press that closes the window must not open it again.
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	await wait(0.2)
	panels._opened_at = -1000
	Input.parse_input_event(tab)
	await wait(0.15)
	check(panels.kind == "", "Tab closes the pack and leaves it closed (%s)" % panels.kind)
	tab = tab.duplicate()
	tab.pressed = false
	Input.parse_input_event(tab)
	await wait(0.1)
	for what: String in ["workbench", "build"]:
		if what == "workbench":
			world.base._add(900, "workbench", Vector3i.ZERO, 0, Vector3(0.6, 1.3, -46), 0.0, {}, false)
		for t: String in (Pieces.TABS if what == "build" else [""]):
			panels.tab = t
			panels.open(what, 900 if what == "workbench" else 0)
			await wait(0.12)
			card = panels.get_child(0).get_child(0)
			check(card.size.x <= 901.0 and card.size.y <= 601.0, "%s %s fits with the hotbar (%v)" % [what, t, card.size])
			panels.close()
			await wait(0.05)


## A place in the pack window holding this item.
func _pack_place(panels: Panels, item: String) -> Button:
	for b: Button in panels.find_children("*", "Button", true, false):
		if b.has_meta("pack") and b.get_meta("item") == item:
			return b
	return null


func _old_save() -> void:
	Save.hotbar = ["axe", "axe", 7, "gone_item", "piece:wall", "piece:nope", "", ""]
	Hotbar.tidy()
	check(Save.hotbar == ["axe", "", "", "", "piece:wall", "", "", "", ""], "nonsense in a save is thrown out (%s)" % [Save.hotbar])
