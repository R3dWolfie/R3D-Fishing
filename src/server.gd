class_name GameServer
extends Node
## A server with nobody sitting at it:
##   godot --headless --path . -- --server=/path/to/a/folder
##
## The folder holds everything about that server: server.json, the world, mods,
## players' packs, bans and admins. A new folder is filled in for you, so making
## another server is just giving it another folder.

const CONFIG := {
	"name": "My fishing server",
	"message": "Welcome!",
	"port": Net.PORT,
	"max_players": 16,
	"password": "",
	"admin_password": "",
	"keep_packs": "server",
	"pause_when_empty": true,
	"save_minutes": 2.0,
	"chat": true,
	"voice": true,
	"voice_distance": 32.0,
	"mods": ["*"],
	"rules": Rules.DEFAULTS,
}
const MOST_GUESTS := 2000

var folder := ""
var config := {}
var world: World
var _lines: Array[String] = []
var _lock := Mutex.new()
var _ears: Thread
var _look_left := 0.5
var _closing := false
var guests := {}                    # key -> who has been here, in guests.json
var _here := {}                     # peer id -> [key, when their time was last counted]
var _count_left := 60.0


## The folder from the command line, or "" if this isn't a server.
static func wanted() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--server="):
			return arg.trim_prefix("--server=")
		if arg == "--server":
			return "server"
	return ""


## Before anything else starts: where things live.
static func prepare(at: String) -> void:
	DirAccess.make_dir_recursive_absolute(at.path_join("mods"))
	DirAccess.make_dir_recursive_absolute(at.path_join("players"))
	Mods.folder = at.path_join("mods")
	Mods.scan()
	World.custom_path = at.path_join("world.sav")
	Net.dedicated = true
	Net.profile_folder = at.path_join("players")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.physics_ticks_per_second = 30
	Engine.max_fps = 30
	var read: Variant = _read("server.json", {})
	if read is not Dictionary:
		_closing = true
		get_tree().quit(1)
		return
	config = read
	var full := CONFIG.duplicate(true)
	for key: String in config:
		if key == "rules" and config.rules is Dictionary:
			full.rules.merge(config.rules, true)
		else:
			full[key] = config[key]
	config = full
	_write("server.json", config)           # so new settings show up in old files
	Net.banned = _read("bans.json", {})
	guests = _read("guests.json", {})
	var settings := config.duplicate(true)
	settings["admins"] = _read("admins.json", [])
	var wrong := Net.host(settings)
	if wrong:
		printerr(wrong)
		get_tree().quit(1)
		return
	print("%s is open on port %d, up to %d players" % [config.name, int(config.port), Net.settings.max_players])
	print("Mods: %s" % (", ".join(Mods.active.map(func(m: Dictionary) -> String: return "%s %s" % [m.name, m.version])) if Mods.active else "none"))
	print("Day %d. Type help for commands, stop to close." % Clock.day())
	world.save_every = maxf(0.2, float(config.save_minutes)) * 60.0
	Net.joined.connect(func(id: int, who: String) -> void:
		print("%s joined, %d here" % [who, Net.roster.size()])
		_came(id, who)
		if config.message:
			Chat.whisper(id, str(config.message)))
	Net.left.connect(func(id: int, who: String) -> void:
		print("%s left, %d here" % [who, Net.roster.size()])
		_count()
		_here.erase(id)
		if Net.roster.is_empty():
			world.save_world())
	Net.roster_changed.connect(_rest)
	_rest()
	_ears = Thread.new()
	_ears.start(_listen)


## The guest book: names, visits and minutes. No addresses.
func _came(id: int, who: String) -> void:
	var key := str(Net.people.get(id, {}).get("token", "")).left(16)
	var now := Time.get_datetime_string_from_system(true, true)
	var row: Dictionary = guests.get(key, {}) if guests.get(key) is Dictionary else {}
	var names: Array = row.get("names", []) if row.get("names") is Array else []
	if not who in names:
		names.append(who)
	guests.erase(key)                   # the newest is always last
	guests[key] = {"names": names.slice(-8), "first": row.get("first", now), "last": now, "visits": int(row.get("visits", 0)) + 1, "minutes": float(row.get("minutes", 0.0))}
	while guests.size() > MOST_GUESTS:
		guests.erase(guests.keys()[0])
	_here[id] = [key, Time.get_ticks_msec()]
	_write("guests.json", guests)


func _count() -> void:
	var now := Time.get_ticks_msec()
	for id: int in _here:
		var row: Variant = guests.get(_here[id][0])
		if row is Dictionary:
			row.minutes = snappedf(float(row.minutes) + (now - int(_here[id][1])) / 60000.0, 0.01)
			row.last = Time.get_datetime_string_from_system(true, true)
		_here[id][1] = now
	if not _here.is_empty():
		_write("guests.json", guests)


## Nobody here? Then time stands still, and the computer gets a break.
func _rest() -> void:
	get_tree().paused = bool(config.pause_when_empty) and Net.roster.is_empty()


func _listen() -> void:
	while true:
		var line := OS.read_string_from_stdin(1024)
		if line.is_empty():
			return                       # no console attached
		_lock.lock()
		_lines.append(line.strip_edges())
		_lock.unlock()


func _process(delta: float) -> void:
	_count_left -= delta
	if _count_left <= 0.0:
		_count_left = 60.0
		_count()
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = 0.5
		if FileAccess.file_exists(folder.path_join(".stop")):
			close()
			return
	_lock.lock()
	var lines := _lines.duplicate()
	_lines.clear()
	_lock.unlock()
	for line: String in lines:
		line = line.trim_prefix("/")
		if line in ["stop", "quit", "exit"]:
			close()
			return
		if line:
			Chat.command(1, line)
			_write("bans.json", Net.banned)
			_write("admins.json", Net.settings.admins)


func close() -> void:
	if _closing:
		return
	_closing = true
	_count()
	print("Saving and closing")
	world.save_world()
	_write("bans.json", Net.banned)
	_write("admins.json", Net.settings.admins)
	Net.leave()
	_write(".closed", true)
	# The console thread is stuck waiting for a line that may never come, and a
	# normal exit would wait for it. Everything is on disk, so just go.
	await get_tree().create_timer(0.4).timeout
	OS.kill(OS.get_process_id())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		close()


func _read(file: String, other: Variant) -> Variant:
	var path := folder.path_join(file)
	if not FileAccess.file_exists(path):
		return other
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != typeof(other):
		printerr("%s can't be read. Fix it or delete it, then start again" % path)
		return null if file == "server.json" else other
	return data


func _write(file: String, data: Variant) -> void:
	var path := folder.path_join(file)
	var words := JSON.stringify(data, "\t") + "\n"
	if FileAccess.file_exists(path) and FileAccess.get_file_as_string(path) == words:
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(words)
