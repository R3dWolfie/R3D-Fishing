extends Bot
## tools/shots.sh /folder pack[:name,name]: the pack laid out your own way, a thing being
## dragged onto the hotbar, a chest before and after tidying, and the hotbar refilling itself.

const SCENES := ["pack", "pack-drag", "pack-tidy", "chest", "chest-drag", "chest-tidy", "refill", "chest-look"]
const SPOT := Vector3(0.6, 1.34, -48.0)

var folder := ""
var only := ""
var chest: Base.Piece


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if folder.is_empty():
		finish()
		return
	await start()
	Settings.now.pixels = 0
	Settings.now.fov = 62.0
	Settings.now.tips = false
	main._fit_pixels()
	get_window().content_scale_size = Vector2i(900, 600)
	Net.play_solo()
	Net.set_rule("free_building", true)
	await wait(0.2)
	world.lurker.set_physics_process(false)
	Clock.now = Clock.DAY * 0.3
	Save.tools = ["rod", "axe", "pick", "hammer", "can", "hoe", "big_pack", "flippers"]
	Save.hotbar = ["rod", "axe", "seed_carrot", "hammer", "grilled_fish", "", "", "", ""]
	Save.hot = 2
	me().teleport(SPOT)
	world.base.load_state([[1, "chest", Vector3i.ZERO, 0, SPOT + Vector3(1.2, -0.04, -1.4), 0.0, {"items": {"plank": 52, "copper_ore": 8, "seed_pea": 6, "pumpkin": 3, "sea_glass_rose": 1, "rope": 3, "tomato": 5, "stone": 30, "charm_star": 1, "baked_potato": 2}}]])
	chest = world.base.pieces[1]
	_fill_pack()
	for scene: String in SCENES:
		if only.is_empty() or scene in only.split(","):
			await call("_" + scene.replace("-", "_"))
	Net.leave()
	await get_tree().process_frame
	finish()


## A lived-in pack, laid out by hand with a gap or two.
func _fill_pack() -> void:
	Save.pack = {"wood": 34, "plank": 12, "stone": 17, "fibre": 9, "rope": 4, "glass": 8, "copper": 6, "sand": 12, "potato": 7, "seed_carrot": 5, "seed_tomato": 3, "eel_noodles": 2, "grilled_fish": 3, "coconut": 3, "daisy": 4, "chair": 1, "sea_glass_blue": 1, "charm_heart": 1, "weed": 3, "compost": 2}
	Save.pack_slots = ["grilled_fish", "eel_noodles", "coconut", "", "seed_carrot", "seed_tomato", "wood", "wood", "plank", "stone", "", "fibre", "rope", "glass", "copper", "sand", "potato", "daisy", "chair", "sea_glass_blue", "charm_heart", "weed", "compost"]


func _panels() -> Panels:
	return main.hud.panels


func _pack() -> void:
	_panels().open("pack")
	await wait(0.3)
	await _snap("pack")


## Holds a thing from the pack over the hotbar, so the lifted picture and the frame show.
func _pack_drag() -> void:
	_panels().open("pack")
	await wait(0.3)
	var from := _place("pack", "potato")
	var to := _hot(5)
	if from == null or to == null:
		check(false, "found the potatoes and the sixth place")
		return
	await _drag_to(from, to)
	await _snap("pack-drag")
	await _mouse(_middle(to), MOUSE_BUTTON_LEFT, false)
	await wait(0.2)
	check(Save.hotbar[5] == "potato", "dropped on the hotbar (%s)" % [Save.hotbar])
	await wait(0.2)
	await _snap("pack-dropped")
	_panels().close()


func _pack_tidy() -> void:
	_panels().open("pack")
	await wait(0.2)
	_panels()._pw.tidy("pack")
	await wait(0.6)
	await _snap("pack-tidy")
	_panels().close()


func _chest() -> void:
	_fill_pack()
	chest.data.erase("slots")
	_panels().open("chest", 1)
	await wait(0.3)
	await _snap("chest")


## Drags a stack from the pack onto a free place in the chest.
func _chest_drag() -> void:
	_panels().open("chest", 1)
	await wait(0.3)
	var from := _place("pack", "wood")
	var to: Button = null
	for b: Button in _panels().find_children("*", "Button", true, false):
		if b.has_meta("chest") and b.get_meta("item") == "":
			to = b
			break
	if from == null or to == null:
		check(false, "found wood and a free chest place")
		return
	await _drag_to(from, to)
	await _snap("chest-drag")
	await _mouse(_middle(to), MOUSE_BUTTON_LEFT, false)
	await wait(0.4)
	await _snap("chest-dropped")
	_panels().close()


func _chest_tidy() -> void:
	_panels().open("chest", 1)
	await wait(0.2)
	_panels()._pw.tidy("chest")
	_panels()._pw.tidy("pack")
	await wait(0.6)
	await _snap("chest-tidy")
	_panels().close()


## Plants the last carrot seed: the place takes the tomato seeds and says so.
func _refill() -> void:
	_panels().close()
	Save.pack["seed_carrot"] = 1
	Save.hot = 2
	await wait(0.3)
	Save.take({"seed_carrot": 1})
	await wait(0.25)
	check(Save.hotbar[2] == "seed_tomato", "the seed place took the tomato seeds (%s)" % [Save.hotbar])
	await _snap("refill")


## Looking at the chest: it says how full it is and what's mostly in it.
func _chest_look() -> void:
	_panels().close()
	me().teleport(chest.pos + Vector3(-0.4, 0.05, 2.1))
	face(chest.pos + Vector3.UP * 0.35)
	await wait(0.5)
	check(main.hud._prompt.text.contains("and more"), "the chest says what's in it: " + main.hud._prompt.text)
	await _snap("chest-look")


# Moving the mouse like a player

var _down := false


func _mouse(at: Vector2, button := 0, down := false) -> void:
	var event: InputEventMouse
	if button:
		var click := InputEventMouseButton.new()
		click.button_index = button as MouseButton
		click.pressed = down
		_down = down and button == MOUSE_BUTTON_LEFT
		event = click
	else:
		var move := InputEventMouseMotion.new()
		move.relative = Vector2(20, 0)      # dragging starts after the mouse has moved a little
		event = move
	if _down:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = at
	event.global_position = at
	get_window().push_input(event, true)
	await get_tree().process_frame


func _middle(node: Control) -> Vector2:
	return node.get_global_rect().get_center()


## Presses on one place and moves to another, without letting go.
func _drag_to(from: Control, to: Control) -> void:
	var a := _middle(from)
	var b := _middle(to) + Vector2(4, 3)
	await _mouse(a)
	await _mouse(a, MOUSE_BUTTON_LEFT, true)
	for i in 10:
		await _mouse(a.lerp(b, (i + 1) / 10.0))
	await wait(0.25)


func _place(where: String, item: String) -> Button:
	for b: Button in _panels().find_children("*", "Button", true, false):
		if b.has_meta(where) and b.get_meta("item") == item:
			return b
	return null


func _hot(i: int) -> Control:
	for n: Node in _panels().find_children("*", "PanelContainer", true, false):
		if n.has_meta("hot") and n.get_meta("hot") == i:
			return n
	return null


func _snap(name_: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var at := folder.path_join(name_ + ".png")
	var err := image.save_png(at)
	if err == OK:
		print("PICTURE ", at, " ", image.get_size())
	else:
		check(false, "could not save %s (%s)" % [at, error_string(err)])
