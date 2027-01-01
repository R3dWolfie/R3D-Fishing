extends Node
## Key bindings, and one flag that says whether a menu owns the input.

## action: [what it's called, the keys it starts with]. Order is the order in the menu.
const ACTIONS := {
	"forward": ["Forward", ["W"]], "back": ["Back", ["S"]], "left": ["Left", ["A"]], "right": ["Right", ["D"]],
	"up": ["Jump, swim up", ["Space"]], "down": ["Swim down", ["Ctrl", "C"]], "sprint": ["Run, swim fast", ["Shift"]],
	"reel": ["Use what you hold", ["Mouse1"]], "interact": ["Use what you look at", ["E"]],
	"pick_piece": ["Choices for what you hold", ["Mouse2"]], "take_down": ["Take away", ["X"]], "turn": ["Turn", ["R"]], "flip": ["Flip upside down", ["G"]],
	"line_up": ["Hotbar back, hook up", ["WheelUp"]], "line_down": ["Hotbar on, hook down", ["WheelDown"]],
	"bait": ["Glow bait", ["B"]], "lamp": ["Lamp", ["F"]], "call": ["Call your pet or submarine", ["H"]], "point": ["Wave, hold for more", ["Z"]],
	"slot1": ["Hotbar 1", ["1"]], "slot2": ["Hotbar 2", ["2"]], "slot3": ["Hotbar 3", ["3"]], "slot4": ["Hotbar 4", ["4"]], "slot5": ["Hotbar 5", ["5"]], "slot6": ["Hotbar 6", ["6"]], "slot7": ["Hotbar 7", ["7"]], "slot8": ["Hotbar 8", ["8"]], "slot9": ["Hotbar 9", ["9"]],
	"last_tool": ["What you held before", ["Q"]],
	"log": ["Pack, crafting", ["Tab"]], "map": ["Map", ["M"]], "chat": ["Chat", ["T", "Enter"]], "voice": ["Talk", ["V"]],
	"put_away": ["Put things away", ["P"]],
	"photo": ["Take a picture", ["F12"]], "hide": ["Hide everything on screen", ["F10"]], "fullscreen": ["Fullscreen", ["F11"]],
}
const PAN := 1.0                 # so far two fingers go for one step of the wheel
const MOUSE := {"Mouse1": MOUSE_BUTTON_LEFT, "Mouse2": MOUSE_BUTTON_RIGHT, "Mouse3": MOUSE_BUTTON_MIDDLE, "Mouse4": MOUSE_BUTTON_XBUTTON1, "Mouse5": MOUSE_BUTTON_XBUTTON2, "WheelUp": MOUSE_BUTTON_WHEEL_UP, "WheelDown": MOUSE_BUTTON_WHEEL_DOWN}
const SHORT := {"Mouse1": "LMB", "Mouse2": "RMB", "Mouse3": "MMB", "Mouse4": "Mouse 4", "Mouse5": "Mouse 5", "WheelUp": "Wheel up", "WheelDown": "Wheel down", "Escape": "Esc"}
signal photo_pressed
signal photo_taken(path: String)
signal menus_changed
signal pad_found

var menu_open := true
var pausing := false             # the pause screen itself, not just any window
var clean := false               # nothing on screen but the world, for pictures
var _running := false            # with tap to run
var _quiet := Vector2i(-1, -1)   # the frame a window closed: that key press has done its job
var _before_full := "maximized"
# The block set, see KeySets: what its three keys mean while they're down.
var plan := KeySets.Plan.new()   # what the screen offers
var part := -1.0                 # how far a held press is, for the ring round the crosshair
var _means := {}                 # key -> what this press stands for
var _since := {}                 # key -> how long it's been down
var _fired := {}                 # a word that counts as pressed in this physics frame
var _offered := []
var _word: RegEx
var _steps := 0.0                # since the last tap forward


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_no_sticks()
	get_window().focus_exited.connect(_let_go_of_mouse)
	get_window().focus_entered.connect(_take_mouse)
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


## Whether right click uses things, left click takes them away and E opens the pack.
func block() -> bool:
	return Settings.now.key_set == "block"


## The keys of the set in use, in the order of the menu.
func list() -> Dictionary:
	return KeySets.BLOCK if block() else ACTIONS


## The player's own changes to them.
func _own() -> Dictionary:
	return Settings.block_keys if block() else Settings.keys


func keys_of(action: String) -> Array:
	if block():
		if Settings.block_keys.has(action) or not KeySets.BLOCK.has(action):
			return Settings.block_keys.get(action, [])
		# The player gave one of these to something else: then it's that one's.
		return KeySets.BLOCK[action][1].filter(func(k: String) -> bool: return not Settings.block_keys.values().any(func(has: Array) -> bool: return has.has(k)))
	if not ACTIONS.has(action):
		return []
	if action == "call" and not Settings.keys.has(action):
		# A binding saved before the call action keeps its key.
		for other: String in Settings.keys:
			if ACTIONS.has(other) and Settings.keys[other].has("H"):
				return []
	return Settings.keys.get(action, ACTIONS[action][1])


func bind_all() -> void:
	for action: String in ACTIONS.keys() + KeySets.BLOCK.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for key: String in keys_of(action):
			var ev := event_for(key)
			if ev != null:
				InputMap.action_add_event(action, ev)
	_means.clear()
	_since.clear()


## Gives an action a key in one of its two places. "" empties it. If something
## else had that key it loses it; returns what that was.
func bind(action: String, place: int, key: String) -> String:
	var robbed := ""
	var own := _own()
	var all := list()
	var now: Array = keys_of(action)
	if now.has(key):
		# Already ours: it only changes places.
		if now.find(key) != place and place < now.size():
			now = now.duplicate()
			now.reverse()
			own[action] = now
			_changed()
		return ""
	if key:
		for other: String in all:
			var has := keys_of(other)
			if has.has(key):
				var rest := has.filter(func(k: String) -> bool: return k != key)
				own[other] = rest
				if other != action:
					robbed = all[other][0]
	var list: Array = keys_of(action).duplicate()
	while list.size() <= place:
		list.append("")
	list[place] = key
	list = list.filter(func(k: String) -> bool: return k != "")
	own[action] = list
	for a: String in own.keys():
		# One we don't know comes from a newer version. Leave it for that.
		if all.has(a) and own[a] == all[a][1]:
			own.erase(a)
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


## The key to show for an action. In the block set most words share a few keys.
func key(action: String) -> String:
	if block():
		action = KeySets.HOME.get(action, action)
	var has := keys_of(KeySets.SAME.get(action, action) if not block() else action)
	if Settings.now.trackpad and has.size() > 1 and MOUSE.has(has[0]) and not MOUSE.has(has[1]):
		return short(has[1])
	return short(has[0]) if not has.is_empty() else "(no key)"


## Puts the player's own keys into a prompt like "E  Open    X  Take down".
func say(text: String) -> String:
	return KeySets.paint(text, key, KeySets.plan(text) if block() else null)


## A sentence that names keys, like "A soft seat. E to sit".
func plain(text: String) -> String:
	if _word == null:
		_word = RegEx.create_from_string("\\b(E|X|R|LMB|RMB)\\b(?! \\d)")
	var out := ""
	var at := 0
	for m in _word.search_all(text):
		out += text.substr(at, m.get_start() - at) + key(KeySets.WRITTEN[m.get_string()])
		at = m.get_end()
	return out + text.substr(at)


## Either of the two, for lines that come from all over: "E  Open" or "Press E at a frame".
func sentence(text: String) -> String:
	return plain(text) if KeySets.offers(text).is_empty() else say(text)


## The same for the lines about what's in front of us right now, which belong together.
func say_now(text: String) -> String:
	return KeySets.paint(text, key, plan if block() else null)


## Two fingers on a Mac's trackpad don't turn a wheel, they "pan". Out in the world that turns it all
## the same. In a window only where nothing scrolls by itself.
var _panned := 0.0
var _met_pad := false

func _pan(event: InputEventPanGesture) -> void:
	if not Settings.now.trackpad and not _met_pad:
		_met_pad = true                  # once: whoever turns it off again means it
		Settings.put("trackpad", true)
		pad_found.emit()
	if menu_open:
		var at: Node = get_viewport().gui_get_hovered_control()
		while at != null:
			if at is ScrollContainer or at is ItemList or at is TextEdit or at is RichTextLabel:
				return
			at = at.get_parent()
	if _panned * event.delta.y < 0.0:
		_panned = 0.0                    # the other way counts at once
	_panned += event.delta.y
	for i in mini(int(absf(_panned) / PAN), 3):
		for down: bool in [true, false]:
			var turn := InputEventMouseButton.new()
			turn.button_index = MOUSE_BUTTON_WHEEL_DOWN if _panned > 0.0 else MOUSE_BUTTON_WHEEL_UP
			turn.pressed = down
			turn.position = event.position
			turn.global_position = event.position
			Input.parse_input_event(turn)
	if absf(_panned) >= PAN:
		_panned = fmod(_panned, PAN)


func _input(event: InputEvent) -> void:
	if event is InputEventPanGesture:
		_pan(event)
		return
	# Any of these can be put on a letter, and letters are for typing too.
	if event is InputEventKey and event.unicode and (get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit):
		return
	if block():
		_again(event)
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
	elif event.is_action_pressed("sprint") and Settings.now.sprint_tap:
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
	_take_mouse()
	menus_changed.emit()


## The pointer is ours only while one plays. Somebody who switched to another window has it back at
## once: a Mac kept it, and then the only way out was to restart.
func _take_mouse() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if not menu_open and get_window().has_focus() else Input.MOUSE_MODE_VISIBLE


func _let_go_of_mouse() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.flush_buffered_events()
	for action: String in ACTIONS.keys() + KeySets.BLOCK.keys():
		if Input.is_action_pressed(action):
			Input.action_release(action)             # nobody walks on meanwhile


func held(action: String) -> bool:
	if menu_open:
		return false
	if action == "sprint" and (Settings.now.sprint_tap or _running and block()):
		if move_vector() == Vector2.ZERO:
			_running = false
		return _running or block() and Input.is_action_pressed(action)
	if block() and KeySets.HOME.has(action):
		return KeySets.READ.any(func(on: String) -> bool: return _means.get(on, "") == action and Input.is_action_pressed(on)) or KeySets.BLOCK.has(action) and action not in KeySets.READ and Input.is_action_pressed(action)
	return Input.is_action_pressed(KeySets.SAME.get(action, action))


func tapped(action: String) -> bool:
	if Settings.now.wheel_flip:
		action = {"line_up": "line_down", "line_down": "line_up"}.get(action, action)
	if menu_open or _used_up():
		return false
	if block() and KeySets.HOME.has(action):
		if Engine.is_in_physics_frame() and _fired.get(action, -1) == Engine.get_physics_frames():
			return true
		return KeySets.READ.any(func(on: String) -> bool: return _means.get(on, "") == action and Input.is_action_just_pressed(on)) or KeySets.BLOCK.has(action) and action not in KeySets.READ and Input.is_action_just_pressed(action)
	return Input.is_action_just_pressed(KeySets.SAME.get(action, action))


# ------------------------------------------------------------------ the block set

## The lines on the screen, as our own hands wrote them a moment ago. The next press goes by them.
var hands: Hands


func _read() -> void:
	if is_instance_valid(hands) and hands.is_inside_tree():
		var h := hands
		if h.player.angler.state == Angler.State.FIGHT:
			offer("", "LMB  Reel    LIFT  Lift", "", false, true)          # they stand under the line's bar, see Gauges
		else:
			offer(h.prompt, h.keys, h.own_keys, h.opens, not h.player.swimming or h.player.building(), h.gives_way)


func offer(prompt: String, keys: String, own: String, opens: bool, firm: bool, gives_way := false) -> void:
	var now := [prompt, keys, own, opens, firm, gives_way]
	if now != _offered:
		_offered = now
		plan = KeySets.plan(prompt, keys, own, opens, firm, gives_way)


## Something counts as pressed from here to the end of this physics frame.
func fire(action: String) -> void:
	_fired[action] = Engine.get_physics_frames()


## What a key that just went down stands for, until it's let go.
func _physics_process(delta: float) -> void:
	if not block():
		return
	part = -1.0
	_read()
	for on: String in KeySets.READ:
		_begin(on)
		if not _means.has(on):
			continue
		var down := Input.is_action_pressed(on)
		var long := ""
		var tap := ""
		match on:
			"hit": long = plan.hit_hold; tap = plan.hit
			"choose": long = plan.choose_hold; tap = plan.choose
		if _means[on] == "?":                     # a tap is one thing, holding it another
			_since[on] = float(_since.get(on, 0.0)) + delta
			if long.is_empty() or menu_open:
				_means[on] = "-"
			elif down and float(_since[on]) >= KeySets.HOLD:
				_means[on] = "-"
				fire(long)
			elif not down:
				_means[on] = "-"
				if tap != "hit" and tap:
					fire(tap)
			elif on == "hit" and float(_since[on]) > 0.08:
				part = float(_since[on]) / KeySets.HOLD
		if not down and not Input.is_action_just_pressed(on):
			_means.erase(on)
			_since.erase(on)


func _process(delta: float) -> void:
	if not block():
		return
	_read()
	for on: String in KeySets.READ:
		_begin(on)
	_steps += delta
	if not menu_open and Input.is_action_just_pressed("forward"):
		if _steps < 0.3 and is_instance_valid(hands) and hands.player.boat() == null:
			_running = true                       # twice forward, as good as the key for it
		_steps = 0.0


func _begin(on: String) -> void:
	if _means.has(on) or not Input.is_action_just_pressed(on):
		return
	var what := ""
	match on:
		"use":
			what = plan.use_too if plan.use_too and Input.is_action_pressed("down") else plan.use
		"hit":
			what = plan.hit if plan.hit_hold.is_empty() else "?"
		"choose":
			what = plan.choose if plan.choose_hold.is_empty() else "?"
	_means[on] = "-" if menu_open or what.is_empty() else what
	_since[on] = 0.0


## Two quick clicks between two frames are still two.
func _again(event: InputEvent) -> void:
	for on: String in KeySets.READ:
		if event.is_action_pressed(on):
			_means.erase(on)


## The press being handled right now did its work in a window and means nothing outside of it, not in
## the next physics step either, where it still counts as just pressed.
func spent() -> void:
	_quiet.y = Engine.get_physics_frames() + 1
	_means["use"] = "-"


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
