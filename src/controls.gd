extends Node
## Key bindings, plus one flag that says whether a menu owns the input.

const KEYS := {
	"forward": [KEY_W], "back": [KEY_S], "left": [KEY_A], "right": [KEY_D],
	"up": [KEY_SPACE], "down": [KEY_CTRL, KEY_C], "sprint": [KEY_SHIFT],
	"interact": [KEY_E], "lamp": [KEY_F], "bait": [KEY_B], "log": [KEY_TAB],
	"menu": [KEY_ESCAPE], "fullscreen": [KEY_F11],
	"slot1": [KEY_1], "slot2": [KEY_2], "slot3": [KEY_3], "slot4": [KEY_4], "slot5": [KEY_5], "slot6": [KEY_6], "slot7": [KEY_7],
	"map": [KEY_M], "voice": [KEY_V], "chat": [KEY_T, KEY_ENTER], "last_tool": [KEY_Q], "take_down": [KEY_X], "turn": [KEY_R],
}

var menu_open := true


func _enter_tree() -> void:
	for action: String in KEYS:
		InputMap.add_action(action)
		for key: Key in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	for pair: Array in [["reel", MOUSE_BUTTON_LEFT], ["pick_piece", MOUSE_BUTTON_RIGHT], ["line_down", MOUSE_BUTTON_WHEEL_DOWN], ["line_up", MOUSE_BUTTON_WHEEL_UP]]:
		InputMap.add_action(pair[0])
		var ev := InputEventMouseButton.new()
		ev.button_index = pair[1]
		InputMap.action_add_event(pair[0], ev)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		var w := get_window()
		w.mode = Window.MODE_MAXIMIZED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


func set_menu_open(open: bool) -> void:
	menu_open = open
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED


func held(action: String) -> bool:
	return not menu_open and Input.is_action_pressed(action)


func tapped(action: String) -> bool:
	return not menu_open and Input.is_action_just_pressed(action)


func move_vector() -> Vector2:
	return Vector2.ZERO if menu_open else Input.get_vector("left", "right", "forward", "back")
