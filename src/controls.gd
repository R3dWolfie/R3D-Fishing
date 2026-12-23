extends Node
## Key bindings, and one flag that says whether a menu owns the input.

## action: [what it's called, the keys it starts with]. Order is the order in the menu.
const ACTIONS := {
	"forward": ["Forward", ["W"]], "back": ["Back", ["S"]], "left": ["Left", ["A"]], "right": ["Right", ["D"]],
	"up": ["Jump, swim up", ["Space"]], "down": ["Swim down", ["Ctrl", "C"]], "sprint": ["Run, swim fast", ["Shift"]],
	"reel": ["Use what you hold", ["Mouse1"]], "interact": ["Use what you look at", ["E"]],
	"pick_piece": ["Choices for what you hold", ["Mouse2"]], "take_down": ["Take away", ["X"]], "turn": ["Turn", ["R"]], "flip": ["Flip upside down", ["G"]],
	"line_up": ["Hotbar back, hook up", ["WheelUp"]], "line_down": ["Hotbar on, hook down", ["WheelDown"]],
	"bait": ["Glow bait", ["B"]], "lamp": ["Lamp", ["F"]], "call": ["Call your pet or submarine", ["H"]], "point": ["Wave, point", ["Z"]],
	"slot1": ["Hotbar 1", ["1"]], "slot2": ["Hotbar 2", ["2"]], "slot3": ["Hotbar 3", ["3"]], "slot4": ["Hotbar 4", ["4"]], "slot5": ["Hotbar 5", ["5"]], "slot6": ["Hotbar 6", ["6"]], "slot7": ["Hotbar 7", ["7"]], "slot8": ["Hotbar 8", ["8"]], "slot9": ["Hotbar 9", ["9"]],
	"last_tool": ["What you held before", ["Q"]],
	"log": ["Pack, crafting", ["Tab"]], "map": ["Map", ["M"]], "chat": ["Chat", ["T", "Enter"]], "voice": ["Talk", ["V"]],
	"put_away": ["Put things away", ["P"]],
	"photo": ["Take a picture", ["F12"]], "hide": ["Hide everything on screen", ["F10"]], "fullscreen": ["Fullscreen", ["F11"]],
}
const MOUSE := {"Mouse1": MOUSE_BUTTON_LEFT, "Mouse2": MOUSE_BUTTON_RIGHT, "Mouse3": MOUSE_BUTTON_MIDDLE, "Mouse4": MOUSE_BUTTON_XBUTTON1, "Mouse5": MOUSE_BUTTON_XBUTTON2, "WheelUp": MOUSE_BUTTON_WHEEL_UP, "WheelDown": MOUSE_BUTTON_WHEEL_DOWN}
const SHORT := {"Mouse1": "LMB", "Mouse2": "RMB", "Mouse3": "MMB", "Mouse4": "Mouse 4", "Mouse5": "Mouse 5", "WheelUp": "Wheel up", "WheelDown": "Wheel down", "Escape": "Esc"}
## How prompts in the code write a key, and the action that stands for.
const WRITTEN := {"E": "interact", "B": "bait", "X": "take_down", "R": "turn", "G": "flip", "F": "lamp", "H": "call", "Z": "point", "Q": "last_tool", "P": "put_away", "W": "forward", "LMB": "reel", "RMB": "pick_piece", "Space": "up", "Ctrl": "down", "Shift": "sprint", "Tab": "log", "Wheel": "line_up"}

signal photo_pressed
signal photo_taken(path: String)
signal menus_changed

var menu_open := true
var pausing := false             # the pause screen itself, not just any window
var clean := false               # nothing on screen but the world, for pictures
var _running := false            # with tap to run
var _quiet := Vector2i(-1, -1)   # the frame a window closed: that key press has done its job
var _before_full := "maximized"
var _find: RegEx


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_find = RegEx.create_from_string("(^|    |\\n)(%s)  (?=\\S)" % "|".join(WRITTEN.keys()))
	_no_sticks()
	InputMap.add_action("menu")
	InputMap.action_add_event("menu", event_for("Escape"))
	bind_all()


## The engine lets any stick move through buttons and text fields. Knobs, wheels and
## pedals rest off the middle, which took the focus away while typing.
static func _no_sticks() -> void:
	for action: StringName in InputMap.get_actions():
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventJoypadMotion or event is InputEventJoypadButton:
				InputMap.action_erase_event(action, event)


# Keys are kept by name, like "W", "Mouse4" or "WheelUp", by where they sit on the
# keyboard, so they stay put when the layout changes.

static func event_for(key: String) -> InputEvent:
	if MOUSE.has(key):
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE[key]
		return m
	var code := OS.find_keycode_from_string(key)
	if code == KEY_NONE:
		return null
	var k := InputEventKey.new()
	k.physical_keycode = code
	return k


## The name for something that was just pressed, or "" if it can't be a key.
static func name_of(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		for key: String in MOUSE:
			if MOUSE[key] == event.button_index:
				return key
	elif event is InputEventKey:
		return OS.get_keycode_string(event.physical_keycode if event.physical_keycode else event.keycode)
	return ""


func keys_of(action: String) -> Array:
	if action == "call" and not Settings.keys.has(action):
		# A binding saved before the call action keeps its key.
		for other: String in Settings.keys:
			if ACTIONS.has(other) and Settings.keys[other].has("H"):
				return []
	return Settings.keys.get(action, ACTIONS[action][1])


func bind_all() -> void:
	for action: String in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for key: String in keys_of(action):
			var ev := event_for(key)
			if ev != null:
				InputMap.action_add_event(action, ev)


## Gives an action a key in one of its two places. "" empties it. If something
## else had that key it loses it; returns what that was.
func bind(action: String, place: int, key: String) -> String:
	var robbed := ""
	var now: Array = keys_of(action)
	if now.has(key):
		# Already ours: it only changes places.
		if now.find(key) != place and place < now.size():
			now = now.duplicate()
			now.reverse()
			Settings.keys[action] = now
			_changed()
		return ""
	if key:
		for other: String in ACTIONS:
			var has := keys_of(other)
			if has.has(key):
				var rest := has.filter(func(k: String) -> bool: return k != key)
				Settings.keys[other] = rest
				if other != action:
					robbed = ACTIONS[other][0]
	var list: Array = keys_of(action).duplicate()
	while list.size() <= place:
		list.append("")
	list[place] = key
	list = list.filter(func(k: String) -> bool: return k != "")
	Settings.keys[action] = list
	for a: String in Settings.keys.keys():
		# One we don't know comes from a newer version. Leave it for that.
		if ACTIONS.has(a) and Settings.keys[a] == ACTIONS[a][1]:
			Settings.keys.erase(a)
	_changed()
	return robbed


func _changed() -> void:
	bind_all()
	Settings.changed.emit("keys")
	Settings._left = 0.5


static func short(key: String) -> String:
	if SHORT.has(key):
		return SHORT[key]
	# What's printed on the key in this person's layout.
	var code := OS.find_keycode_from_string(key)
	if code != KEY_NONE and DisplayServer.get_name() != "headless":
		var local := DisplayServer.keyboard_get_keycode_from_physical(code)
		if local != KEY_NONE:
			return OS.get_keycode_string(local)
	return key


## The key to show for an action.
func key(action: String) -> String:
	var has := keys_of(action)
	return short(has[0]) if not has.is_empty() else "(no key)"


## Puts the player's own keys into a prompt like "E  Open    X  Take down".
func say(text: String) -> String:
	var out := ""
	var at := 0
	for m in _find.search_all(text):
		var word := m.get_string(2)
		var shown := key(WRITTEN[word])
		if word == "Wheel":
			shown = "Wheel" if shown.begins_with("Wheel") else "%s or %s" % [shown, key("line_down")]
		out += text.substr(at, m.get_start(2) - at) + shown
		at = m.get_end(2)
	return out + text.substr(at)


func _input(event: InputEvent) -> void:
	# Any of these can be put on a letter, and letters are for typing too.
	if event is InputEventKey and event.unicode and get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if event.is_action_pressed("fullscreen"):
		if Settings.now.window in ["full", "exclusive"]:
			Settings.put("window", _before_full)
		else:
			_before_full = Settings.now.window
			Settings.put("window", "full")
	elif event.is_action_pressed("photo"):
		photo_pressed.emit()
		if DisplayServer.get_name() != "headless":
			take_photo()
	elif event.is_action_pressed("hide"):
		clean = not clean
	elif event.is_action_pressed("sprint"):
		_running = not _running


func take_photo() -> void:
	await RenderingServer.frame_post_draw
	var folder := "user://photos"
	DirAccess.make_dir_recursive_absolute(folder)
	var file := folder.path_join("%s.png" % Time.get_datetime_string_from_system().replace(":", ".").replace("T", " "))
	if get_viewport().get_texture().get_image().save_png(file) == OK:
		photo_taken.emit(ProjectSettings.globalize_path(file))


func set_menu_open(open: bool) -> void:
	menu_open = open
	if not open:
		pausing = false
		_quiet = Vector2i(Engine.get_process_frames(), Engine.get_physics_frames())
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	menus_changed.emit()


func held(action: String) -> bool:
	if menu_open:
		return false
	if action == "sprint" and Settings.now.sprint_tap:
		if move_vector() == Vector2.ZERO:
			_running = false
		return _running
	return Input.is_action_pressed(action)


func tapped(action: String) -> bool:
	if Settings.now.wheel_flip:
		action = {"line_up": "line_down", "line_down": "line_up"}.get(action, action)
	return not menu_open and not _used_up() and Input.is_action_just_pressed(action)


## The press that closed a window mustn't open the next one.
func _used_up() -> bool:
	return Engine.get_physics_frames() == _quiet.y if Engine.is_in_physics_frame() else Engine.get_process_frames() == _quiet.x


## Steps the wheel moved along the hotbar. Turning the wheel around is only for the line.
func scrolled() -> int:
	if menu_open:
		return 0
	return int(Input.is_action_just_pressed("line_down")) - int(Input.is_action_just_pressed("line_up"))


func move_vector() -> Vector2:
	return Vector2.ZERO if menu_open else Input.get_vector("left", "right", "forward", "back")
