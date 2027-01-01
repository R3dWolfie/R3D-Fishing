extends Node
## Everything about how the game runs on this computer. Kept in its own file,
## apart from saves, so it's the same in every world and on every server.
##
## Each entry below is one row in the menu. Most are read where they matter with
## Settings.now.<key>; the ones the engine has to be told about are in _apply.

signal changed(key: String)

const PAGES := ["Picture", "Sound", "Controls", "Game", "Comfort", "Online", "Rules"]

## kind: choice (options: [[label, value]...]), toggle, slider (low, high, step, show)
const ROWS := [
	# Picture
	{"key": "window", "page": "Picture", "name": "Window", "kind": "choice", "base": "maximized", "options": [["Window", "window"], ["Filling the screen", "maximized"], ["Fullscreen", "full"], ["Fullscreen, exclusive", "exclusive"]], "risky": true, "about": "F11 switches to fullscreen and back. Exclusive can be smoother, but switching to other windows is slower"},
	{"key": "screen", "page": "Picture", "name": "Monitor", "kind": "choice", "base": -1, "options": [], "risky": true, "about": "Which monitor the game opens on"},
	{"key": "pixels", "page": "Picture", "name": "Pixel size", "kind": "choice", "base": 300, "options": [["Huge", 160], ["Big", 220], ["Normal", 300], ["Small", 420], ["Tiny", 600], ["None", 0]], "about": "How chunky the picture is. None draws at full sharpness and needs a much stronger graphics card"},
	{"key": "fov", "page": "Picture", "name": "Field of view", "kind": "slider", "base": 78.0, "low": 60.0, "high": 110.0, "step": 1.0, "show": "%d°", "about": "How much you see to the sides. Higher can help if you get motion sick"},
	{"key": "vsync", "page": "Picture", "name": "V-Sync", "kind": "choice", "base": 1, "options": [["Off", 0], ["On", 1], ["Adaptive", 2], ["Fast", 3]], "about": "On stops tearing. Off feels quickest. Adaptive gives up on it when the game is slow. Fast tears less than Off without the wait"},
	{"key": "fps_cap", "page": "Picture", "name": "Frame limit", "kind": "choice", "base": 0, "options": [["30", 30], ["60", 60], ["90", 90], ["120", 120], ["144", 144], ["165", 165], ["240", 240], ["360", 360], ["None", 0]], "about": "Fewer frames keep the computer cooler and quieter"},
	{"key": "idle_fps", "page": "Picture", "name": "In the background", "kind": "choice", "base": 30, "options": [["10 frames", 10], ["30 frames", 30], ["60 frames", 60], ["Full speed", 0]], "about": "How fast the game runs while you're in another window"},
	{"key": "brightness", "page": "Picture", "name": "Brightness", "kind": "slider", "base": 1.0, "low": 0.6, "high": 1.6, "step": 0.05, "show": "%d%%", "times": 100.0, "about": "Turn it up if caves and deep water are too dark on your screen"},
	{"key": "contrast", "page": "Picture", "name": "Contrast", "kind": "slider", "base": 1.0, "low": 0.8, "high": 1.3, "step": 0.05, "show": "%d%%", "times": 100.0, "about": "The difference between light and dark"},
	{"key": "colour", "page": "Picture", "name": "Colour", "kind": "slider", "base": 1.0, "low": 0.0, "high": 1.6, "step": 0.05, "show": "%d%%", "times": 100.0, "about": "From black and white to very bright colours"},
	{"key": "shadows", "page": "Picture", "name": "Shadows", "kind": "choice", "base": 2, "options": [["Off", 0], ["Simple", 1], ["Normal", 2], ["Far and sharp", 3]], "about": "Shadows from the sun and the moon"},
	{"key": "edges", "page": "Picture", "name": "Smooth edges", "kind": "choice", "base": 0, "options": [["Off", 0], ["A little", 1], ["A lot", 2]], "about": "Softens jagged lines. Looks best with small pixels"},
	{"key": "distance", "page": "Picture", "name": "Detail in the distance", "kind": "choice", "base": 1.0, "options": [["Near", 0.5], ["Normal", 1.0], ["Far", 1.8]], "about": "How far away plants, rocks, fish and buildings are drawn"},
	{"key": "plants", "page": "Picture", "name": "Grass and flowers", "kind": "slider", "base": 1.0, "low": 0.0, "high": 1.0, "step": 0.1, "show": "%d%%", "times": 100.0, "about": "Only the ones for show. Anything you can pick always stays"},
	{"key": "glow", "page": "Picture", "name": "Glow", "kind": "toggle", "base": true, "about": "Soft light around lamps, crystals and glowing fish"},
	{"key": "haze", "page": "Picture", "name": "Deep water haze", "kind": "toggle", "base": true, "about": "Lamp beams and glowing things light up the water around them"},
	{"key": "wildlife", "page": "Picture", "name": "Company", "kind": "toggle", "base": true, "about": "Butterflies, gulls, manta rays, turtles, jellyfish and clouds of tiny fish"},
	{"key": "ripples", "page": "Picture", "name": "Rings on the water", "kind": "toggle", "base": true, "about": "Wakes and rings that spread, meet and come back from posts and hulls"},
	{"key": "show_fps", "page": "Picture", "name": "Show frame rate", "kind": "toggle", "base": false, "about": "A small number in the corner"},
	# Sound
	{"key": "volume", "page": "Sound", "name": "Everything", "kind": "slider", "base": 0.8, "low": 0.0, "high": 1.0, "step": 0.01, "show": "%d%%", "times": 100.0, "about": "All sound in the game"},
	{"key": "music", "page": "Sound", "name": "Music", "kind": "slider", "base": 0.6, "low": 0.0, "high": 1.0, "step": 0.01, "show": "%d%%", "times": 100.0, "about": "Quiet tunes for day, night and the deep"},
	{"key": "effects", "page": "Sound", "name": "Effects", "kind": "slider", "base": 1.0, "low": 0.0, "high": 1.0, "step": 0.01, "show": "%d%%", "times": 100.0, "about": "Reeling, chopping, machines, footsteps"},
	{"key": "nature", "page": "Sound", "name": "Sea and caves", "kind": "slider", "base": 1.0, "low": 0.0, "high": 1.0, "step": 0.01, "show": "%d%%", "times": 100.0, "about": "Waves, the hum of deep water, dripping"},
	{"key": "voice_volume", "page": "Sound", "name": "Voices", "kind": "slider", "base": 1.0, "low": 0.0, "high": 2.0, "step": 0.05, "show": "%d%%", "times": 100.0, "about": "Other players talking. You can also set people one by one under Online"},
	{"key": "talk_volume", "page": "Sound", "name": "Animal talk", "kind": "slider", "base": 0.8, "low": 0.0, "high": 1.0, "step": 0.01, "show": "%d%%", "times": 100.0, "about": "The little voices that say what's written"},
	{"key": "babble_typing", "page": "Sound", "name": "Babble while I type", "kind": "toggle", "base": true, "about": "A soft sound for each letter you type in chat or in a name"},
	{"key": "quiet_away", "page": "Sound", "name": "Quiet in the background", "kind": "toggle", "base": false, "about": "Silent while you're in another window. Voices too"},
	{"key": "speaker", "page": "Sound", "name": "Play sound on", "kind": "choice", "base": "Default", "options": [], "about": "Speakers or headphones"},
	# Controls
	{"key": "key_set", "page": "Controls", "name": "Keys", "kind": "choice", "base": "block", "options": KeySets.SETS, "about": "Block game: right click uses and places, left click hits and takes away, E opens your pack. Classic: the keys from before 0.16"},
	{"key": "trackpad", "page": "Controls", "name": "I have a trackpad", "kind": "toggle", "base": false, "about": "Shows the keys that do what the mouse buttons do: C uses, X hits, and the up and down arrows move the hook. They always work"},
	{"key": "sensitivity", "page": "Controls", "name": "Mouse speed", "kind": "slider", "base": 0.5, "low": 0.0, "high": 1.5, "step": 0.01, "show": "%d%%", "times": 100.0, "about": "How far you turn when the mouse moves"},
	{"key": "invert", "page": "Controls", "name": "Up is down", "kind": "toggle", "base": false, "about": "Turns looking up and down around"},
	{"key": "wheel_flip", "page": "Controls", "name": "Turn the wheel around", "kind": "toggle", "base": false, "about": "Scrolling up lets line out instead of taking it in"},
	# Game
	{"key": "fishing", "page": "Game", "name": "Fishing", "kind": "choice", "base": 1, "options": [["Relaxed", 0], ["Normal", 1], ["Tricky", 2]], "about": "Relaxed lets you reel and scoop with one button. Normal adds drag and lifting. Fish pull harder on Tricky"},
	{"key": "hook_glass", "page": "Game", "name": "Hook glass", "kind": "choice", "base": 2, "options": [["Off", 0], ["Small", 1], ["Normal", 2], ["Big", 3]], "about": "The round glass that shows the water around your hook while the line is out"},
	{"key": "pause", "page": "Game", "name": "Time stops in", "kind": "choice", "base": 1, "options": [["Nothing", 0], ["The pause screen", 1], ["Every menu", 2]], "about": "Only when you play alone. With friends, time goes on"},
	{"key": "autosave", "page": "Game", "name": "Save the world every", "kind": "choice", "base": 20, "options": [["20 seconds", 20], ["1 minute", 60], ["5 minutes", 300]], "about": "It's also saved whenever you leave"},
	{"key": "updates", "page": "Game", "name": "New versions", "kind": "choice", "base": 0, "options": [["By themselves", 0], ["Ask me first", 1], ["Never", 2]], "about": "Fetched while you're on the title screen, ready the next time you start"},
	{"key": "compass", "page": "Game", "name": "Compass", "kind": "toggle", "base": true, "about": "The strip at the top, with marks for home, the lighthouse and your ship"},
	{"key": "places", "page": "Game", "name": "Names of places", "kind": "toggle", "base": true, "about": "Shows where you are when you arrive"},
	{"key": "show_all", "page": "Game", "name": "Show everything", "kind": "toggle", "base": false, "about": "Farming, cooking, sparks and the rest are in the lists from the start, not only once something leads there"},
	{"key": "drawings", "page": "Game", "name": "Draw what happens", "kind": "toggle", "base": true, "about": "First times are drawn into your book, with whoever is there"},
	{"key": "tips", "page": "Game", "name": "Tips", "kind": "toggle", "base": true, "about": "Little hints for new things"},
	{"key": "build_help", "page": "Game", "name": "Key hints", "kind": "toggle", "base": true, "about": "The line above your tools that says which key does what"},
	{"key": "crosshair", "page": "Game", "name": "Middle of the screen", "kind": "choice", "base": 1, "options": [["Nothing", 0], ["Dot", 1], ["Big dot", 2], ["Ring", 3], ["Cross", 4]], "about": "What shows where you're looking"},
	# Comfort
	{"key": "ui_size", "page": "Comfort", "name": "Size of menus and text", "kind": "slider", "base": 1.0, "low": 0.7, "high": 1.15, "step": 0.05, "show": "%d%%", "times": 100.0, "risky": true, "about": "Everything that isn't the world itself"},
	{"key": "shake", "page": "Comfort", "name": "Camera shake", "kind": "slider", "base": 1.0, "low": 0.0, "high": 1.0, "step": 0.1, "show": "%d%%", "times": 100.0, "about": "Shaking and jerking when fish pull or tools hit"},
	{"key": "sway", "page": "Comfort", "name": "Sway", "kind": "slider", "base": 1.0, "low": 0.0, "high": 1.0, "step": 0.01, "show": "%d%%", "times": 100.0, "about": "Movement of your held tools and camera"},
	{"key": "waves", "page": "Comfort", "name": "Waves", "kind": "choice", "base": 1, "options": [["Calm", 0], ["Normal", 1], ["Lively", 2]], "about": "How far boats lean and swing for you. The sea is the same for everybody"},
	{"key": "flashes", "page": "Comfort", "name": "Blinking", "kind": "toggle", "base": true, "about": "Off keeps warnings steady instead of blinking and trembling"},
	{"key": "clear_colours", "page": "Comfort", "name": "Colour-blind friendly", "kind": "toggle", "base": false, "about": "Warnings use blue and orange instead of green and red"},
	{"key": "plates", "page": "Comfort", "name": "Dark boxes behind text", "kind": "toggle", "base": false, "about": "Makes prompts and messages easier to read over bright places"},
	{"key": "captions", "page": "Comfort", "name": "Captions for sounds", "kind": "toggle", "base": false, "about": "Writes down sounds that matter, like a bite or a straining line"},
	{"key": "sprint_tap", "page": "Comfort", "name": "Tap to run", "kind": "toggle", "base": false, "about": "Tap the run key once instead of holding it"},
	{"key": "reel_tap", "page": "Comfort", "name": "Tap instead of hold", "kind": "toggle", "base": false, "about": "Click once to start reeling or taking something apart, and once more to stop"},
	# Online
	{"key": "voice_mode", "page": "Online", "name": "Talking", "kind": "choice", "base": 1, "options": [["Off", 0], ["While I hold the key", 1], ["Always on", 2]], "about": "Your microphone is only opened when you use it. Off also silences others"},
	{"key": "mic", "page": "Online", "name": "Microphone", "kind": "choice", "base": "Default", "options": [], "about": "Which one to use"},
	{"key": "mic_gain", "page": "Online", "name": "My loudness", "kind": "slider", "base": 1.0, "low": 0.2, "high": 4.0, "step": 0.1, "show": "%d%%", "times": 100.0, "about": "Turn up if people can't hear you well"},
	{"key": "mic_gate", "page": "Online", "name": "Ignore sounds below", "kind": "slider", "base": 0.25, "low": 0.0, "high": 1.0, "step": 0.05, "show": "%d%%", "times": 100.0, "about": "For Always on: keeps fans and keyboards out. Set it a little above where the bar below sits when you're quiet"},
	{"key": "chat", "page": "Online", "name": "Chat", "kind": "toggle", "base": true, "about": "What people write, in the corner"},
	{"key": "bubbles", "page": "Online", "name": "Words over heads", "kind": "toggle", "base": true, "about": "What people write also shows above them"},
	{"key": "close", "page": "Online", "name": "Sweet gestures", "kind": "choice", "base": 2, "options": [["Nobody", 0], ["My other half", 1], ["Everyone", 2]], "about": "Who may ask you to hold paws, dance, lean on you or kiss your cheek. Nothing happens until you say yes"},
	{"key": "snowballs", "page": "Online", "name": "Snowballs", "kind": "choice", "base": 2, "options": [["Nobody", 0], ["My other half", 1], ["Everyone", 2]], "about": "Who may throw snow at you in winter. The rest comes apart before it gets to you"},
	{"key": "letters", "page": "Online", "name": "Letters", "kind": "choice", "base": 2, "options": [["Nobody", 0], ["My other half", 1], ["Everyone", 2]], "about": "Who may write you letters. The others never reach you"},
	{"key": "labels", "page": "Online", "name": "Labels", "kind": "choice", "base": 2, "options": [["Nobody", 0], ["My company", 1], ["Everyone", 2]], "about": "Whose drawings you see on jars, crates and signs, neon too. The others stay plain"},
	{"key": "names", "page": "Online", "name": "Names over heads", "kind": "toggle", "base": true, "about": "Who is who"},
	{"key": "hide_addresses", "page": "Online", "name": "Hide addresses", "kind": "toggle", "base": false, "about": "For streaming and recording: never shows your address or a server's"},
]

## One click for a whole set of picture options.
const LOOKS := {
	"Light": {"pixels": 220, "shadows": 0, "edges": 0, "distance": 0.5, "plants": 0.3, "glow": false, "haze": false, "wildlife": false, "ripples": false},
	"Normal": {"pixels": 300, "shadows": 2, "edges": 0, "distance": 1.0, "plants": 1.0, "glow": true, "haze": true, "wildlife": true, "ripples": true},
	"Pretty": {"pixels": 420, "shadows": 3, "edges": 1, "distance": 1.8, "plants": 1.0, "glow": true, "haze": true, "wildlife": true, "ripples": true},
}

var now := {}
var keys := {}                   # action -> list of keys, only where they differ from the start
var block_keys := {}             # the same for the other set, see KeySets
var ask_keys := false            # somebody who knew the old keys has the new ones for the first time
var people := {}                 # name -> how loud they are for us
var path := "user://settings.json"
var fresh := false               # no file yet: take what an older save had
var farther := 1.0               # more while we look down from a balloon, see Aloft
var _rows := {}
var _left := 0.0
var _cannot: Array = []          # kinds of v-sync this computer turned out not to have


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for row: Dictionary in ROWS:
		_rows[row.key] = row
		now[row.key] = row.base
	if Updates.relaunching:
		return
	# Only for someone playing. A test or a server has no business in there.
	if not Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--save=") or a.begins_with("--server=")):
		_move_in(OS.get_data_dir().path_join("godot/app_userdata/Fishing Game"), "user://")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--save="):
			path = arg.trim_prefix("--save=").get_basename() + "_settings.json"
	_read()
	var forced := OS.get_environment("R3D_KEYS")          # tests say which set they press
	if forced in ["block", "classic"]:
		now.key_set = forced
		now.show_all = forced == "classic"          # as it was for whoever has the old keys
		ask_keys = false


func _ready() -> void:
	if Updates.relaunching or GameServer.wanted():
		return
	get_window().focus_entered.connect(_on_focus.bind(true))
	get_window().focus_exited.connect(_on_focus.bind(false))
	for key: String in now:
		_apply(key)
	_first_time.call_deferred()


## Somebody new, and no older save has said otherwise by now. Written down at once: with a save and
## no settings the next start would take them for somebody who knew the old keys, and ask.
func _first_time() -> void:
	if fresh:
		fresh = false
		_left = 0.5


func _process(delta: float) -> void:
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			_write()


func _exit_tree() -> void:
	if _left > 0.0:
		_write()


## The game used to have another name, and with it another folder. Copies what was
## there, once, and leaves the old folder as it is.
static func _move_in(from: String, to: String) -> void:
	if FileAccess.file_exists(to.path_join("save.json")) or not FileAccess.file_exists(from.path_join("save.json")):
		return
	for d in ["mods", "photos", "servers"]:
		_copy_all(from.path_join(d), to.path_join(d))
	var files := Array(DirAccess.get_files_at(from))
	files.erase("save.json")
	files.append("save.json")      # last, so a copy that got interrupted starts over
	for f: String in files:
		DirAccess.copy_absolute(from.path_join(f), ProjectSettings.globalize_path(to.path_join(f)))


static func _copy_all(from: String, to: String) -> void:
	if not DirAccess.dir_exists_absolute(from):
		return
	DirAccess.make_dir_recursive_absolute(to)
	for f in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(from.path_join(f), ProjectSettings.globalize_path(to.path_join(f)))
	for d in DirAccess.get_directories_at(from):
		_copy_all(from.path_join(d), to.path_join(d))


func row(key: String) -> Dictionary:
	return _rows[key]


func rows_on(page: String) -> Array:
	return ROWS.filter(func(r: Dictionary) -> bool: return r.page == page and not options(r.key).is_empty() or r.page == page and r.kind != "choice")


## Some devices come without a name. Nobody can pick those.
static func _named(devices: PackedStringArray) -> Array:
	return Array(devices).filter(func(d: String) -> bool: return not d.strip_edges().is_empty()).map(func(d: String) -> Array: return [d, d])


## The choices for a row. Monitors and sound devices depend on the computer.
func options(key: String) -> Array:
	match key:
		"screen":
			# On Wayland a program can't pick its own monitor.
			if DisplayServer.get_screen_count() < 2 or DisplayServer.get_name() == "Wayland":
				return []
			var out: Array = [["Wherever it opens", -1]]
			for i in DisplayServer.get_screen_count():
				var size := DisplayServer.screen_get_size(i)
				out.append(["%d: %d x %d" % [i + 1, size.x, size.y], i])
			return out
		"speaker":
			return _named(AudioServer.get_output_device_list())
		"mic":
			return _named(AudioServer.get_input_device_list())
		"window":
			# Wayland has only one kind of fullscreen.
			return _rows.window.options.filter(func(o: Array) -> bool: return o[1] != "exclusive" or DisplayServer.get_name() != "Wayland" or now.window == "exclusive")
		"updates":
			return _rows.updates.options if Updates.allowed() else []
		"vsync":
			return _rows.vsync.options.filter(func(o: Array) -> bool: return not o[1] in _cannot)
	return _rows[key].get("options", [])


func put(key: String, value: Variant) -> void:
	value = _fit(key, value)
	if now[key] == value:
		return
	now[key] = value
	_apply(key)
	changed.emit(key)
	_left = 0.5


func reset(page: String) -> void:
	for r: Dictionary in ROWS:
		if r.page == page and r.key != "key_set":          # which set is a choice, not a mess to clean up
			put(r.key, r.base)
	if page == "Controls":
		keys.clear()
		block_keys.clear()
		Controls.bind_all()
		changed.emit("keys")
		_left = 0.5


func is_base(key: String) -> bool:
	return now[key] == _rows[key].base


## Which of the ready-made looks this is, or "".
func look() -> String:
	for title: String in LOOKS:
		if LOOKS[title].keys().all(func(k: String) -> bool: return now[k] == LOOKS[title][k]):
			return title
	return ""


func use_look(title: String) -> void:
	for key: String in LOOKS[title]:
		put(key, LOOKS[title][key])


## Makes sure a value from a file is one this row can have.
func _fit(key: String, value: Variant) -> Variant:
	var r: Dictionary = _rows[key]
	match r.kind:
		"toggle":
			return value if value is bool else r.base
		"slider":
			return clampf(float(value), r.low, r.high) if value is float or value is int else r.base
	if key in ["screen", "speaker", "mic"]:
		if typeof(value) == TYPE_FLOAT:
			value = int(value)
		return value if typeof(value) == typeof(r.base) else r.base
	for o: Array in r.options:
		if typeof(o[1]) == typeof(value) and o[1] == value or (o[1] is int or o[1] is float) and (value is int or value is float) and is_equal_approx(float(o[1]), float(value)):
			return o[1]
	return r.base


func _read() -> void:
	if Updates.relaunching:
		return
	if not FileAccess.file_exists(path):
		fresh = true
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is not Dictionary:
		push_warning("The settings file can't be read, starting with the usual ones")
		return
	for key: String in now:
		if data.has(key):
			now[key] = _fit(key, data[key])
	if not data.has("sway") and data.get("bob", true) == false:
		now.sway = 0.0
	keys = _bindings(data.get("keys"))
	block_keys = _bindings(data.get("block_keys"))
	if not data.has("key_set"):
		_bring_keys()
	if data.get("people") is Dictionary:
		for who: Variant in data.people:
			if who is String and data.people[who] is float:
				people[who] = clampf(data.people[who], 0.0, 2.0)


static func _bindings(from: Variant) -> Dictionary:
	var out := {}
	if from is Dictionary:
		for action: Variant in from:
			if action is String and from[action] is Array:
				out[action] = from[action].filter(func(k: Variant) -> bool: return k is String)
	return out


## Somebody who played with the old keys. They get the new ones and are asked about it once,
## and what they had moved to another key stays there where it means the same.
func _bring_keys() -> void:
	ask_keys = true
	now.show_all = true              # nothing they knew goes away
	for action: String in KeySets.SHARED:
		if keys.has(action):
			block_keys[action] = keys[action].duplicate()
	for action: String in block_keys:
		for key: String in block_keys[action]:
			for other: String in KeySets.BLOCK:
				if other != action and key in block_keys.get(other, KeySets.BLOCK[other][1]):
					block_keys[other] = block_keys.get(other, KeySets.BLOCK[other][1]).filter(func(k: String) -> bool: return k != key)
	# Whoever walks with E still needs a key for the pack.
	var used: Array = []
	for action: String in KeySets.BLOCK:
		used.append_array(block_keys.get(action, KeySets.BLOCK[action][1]))
	for action: String in KeySets.BLOCK:
		if block_keys.get(action, [""]).is_empty() and action not in KeySets.SHORTCUTS:
			for key: String in ["I", "O", "J", "K", "L", "U", "Y"]:
				if key not in used:
					block_keys[action] = [key]
					used.append(key)
					break


## The answer to that question.
func choose_keys(which: String) -> void:
	ask_keys = false
	put("key_set", which)
	_left = 0.5


func _write() -> void:
	_left = 0.0
	if Updates.relaunching or GameServer.wanted():
		return
	var data := now.duplicate()
	data["keys"] = keys
	data["block_keys"] = block_keys
	if ask_keys:
		data.erase("key_set")        # not answered yet: ask again next time
	data["people"] = people
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Could not save settings: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	DirAccess.rename_absolute(path + ".tmp", path)


## Sound and mouse used to be part of the save. Carry them over, once.
func adopt(save: Dictionary) -> void:
	if not fresh:
		return
	fresh = false
	ask_keys = not OS.get_environment("R3D_KEYS") in ["block", "classic"]
	now.show_all = now.show_all or ask_keys
	for key: String in ["sensitivity", "volume", "music", "voice_mode", "voice_volume"]:
		if save.has(key):
			put(key, save[key])


func set_person(who: String, loud: float) -> void:
	if is_equal_approx(loud, 1.0):
		people.erase(who)
	else:
		people[who] = loud
	_left = 0.5


func person(who: String) -> float:
	return people.get(who, 1.0)


func _on_focus(here: bool) -> void:
	Engine.max_fps = now.fps_cap if here or now.idle_fps == 0 else now.idle_fps
	AudioServer.set_bus_mute(0, not here and now.quiet_away)


## Tells the engine. Everything else looks at `now` by itself.
func _apply(key: String) -> void:
	if not is_inside_tree() or GameServer.wanted():
		return
	var real := DisplayServer.get_name() != "headless"
	var w := get_window()
	match key:
		"window":
			if real:
				var mode: int = {"window": Window.MODE_WINDOWED, "maximized": Window.MODE_MAXIMIZED, "full": Window.MODE_FULLSCREEN, "exclusive": Window.MODE_EXCLUSIVE_FULLSCREEN}[now.window]
				if mode == Window.MODE_EXCLUSIVE_FULLSCREEN and OS.get_name() == "macOS":
					mode = Window.MODE_FULLSCREEN            # there it keeps one from switching to another app
				if w.mode != mode:
					w.mode = mode as Window.Mode
		"screen":
			if real and now.screen >= 0 and now.screen < DisplayServer.get_screen_count() and not options("screen").is_empty():
				w.current_screen = now.screen
		"vsync":
			if real:
				_sync(now.vsync)
		"fps_cap", "idle_fps", "quiet_away":
			_on_focus(not real or w.has_focus())
		"edges":
			w.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][now.edges]
		"shadows":
			RenderingServer.directional_shadow_atlas_set_size([1024, 1024, 2048, 4096][now.shadows], true)
			# Sharp edges in steps, like everything else here. Soft ones looked like another game's.
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
		"key_set":
			var controls := get_node_or_null(^"/root/Controls")       # it reads its keys by itself when it starts
			if controls != null:
				controls.bind_all()
		"ui_size":
			w.content_scale_factor = now.ui_size
		"distance":
			for n in get_tree().get_nodes_in_group("far_off"):
				_reach(n)
		"plants":
			for n: MultiMeshInstance3D in get_tree().get_nodes_in_group("meadow"):
				n.multimesh.visible_instance_count = ceili(n.multimesh.instance_count * now.plants)
		"volume", "music", "effects", "nature", "talk_volume":
			var bus := AudioServer.get_bus_index({"volume": "Master", "music": "Music", "effects": "Effects", "nature": "Nature", "talk_volume": "Animal Talk"}[key])
			if bus >= 0:
				AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(now[key], 0.0001)))
				if key == "talk_volume":
					AudioServer.set_bus_mute(bus, now.talk_volume <= 0.0)
		"speaker":
			if options("speaker").any(func(o: Array) -> bool: return o[1] == now.speaker):
				AudioServer.output_device = now.speaker
		"mic":
			if options("mic").any(func(o: Array) -> bool: return o[1] == now.mic):
				AudioServer.input_device = now.mic


## Not every computer has every kind. What it doesn't have leaves the menu.
func _sync(want: int) -> void:
	DisplayServer.window_set_vsync_mode([DisplayServer.VSYNC_DISABLED, DisplayServer.VSYNC_ENABLED, DisplayServer.VSYNC_ADAPTIVE, DisplayServer.VSYNC_MAILBOX][want])
	for i in 3:
		await get_tree().process_frame
	if now.vsync == want and DisplayServer.window_get_vsync_mode() != want and want != 1:
		_cannot.append(want)
		put("vsync", 1)


## Draws this only up to `far` metres, more or less depending on the setting.
func draw_until(node: GeometryInstance3D, far: float, near := 0.0) -> void:
	node.set_meta("far", far)
	node.set_meta("near", near)
	node.add_to_group("far_off")
	_reach(node)


func _reach(node: GeometryInstance3D) -> void:
	node.visibility_range_end = _seen_from(node.get_meta("far")) * now.distance
	node.visibility_range_begin = _seen_from(node.get_meta("near", 0.0)) * now.distance


## Small things that go out of sight close by do so from everywhere.
func _seen_from(metres: float) -> float:
	return metres * farther if metres >= 90.0 else metres


func is_relaxed() -> bool:
	return now.fishing == 0
