class_name LauncherServers
extends Node

signal changed

const FOLDER := "user://servers"
const CONFIG := "server.json"
const RECORD := "launcher.json"
const DEFAULT_PORT := 9894

var processes: LauncherProcesses
var servers: Array[Dictionary] = []
var error := ""
var public_host := ""
var _address_checked := false
var _address_worker: Thread
var _next := 0
var _poller: Thread
var _checking: Array[Dictionary] = []


func _ready() -> void:
	var dir := DirAccess.open(FOLDER)
	if dir == null or DirAccess.open("user://").is_link("servers"):
		return
	for name: String in dir.get_directories():
		if not LauncherCatalog.plain_name(name):
			continue
		var folder := FOLDER.path_join(name)
		var files := LauncherLibrary.safe_folder(folder)
		if files == null or files.is_link(RECORD) or files.is_link(CONFIG):
			continue
		var meta := LauncherCatalog.read_json(folder.path_join(RECORD))
		if not LauncherCatalog.valid_version(meta.get("version")):
			continue
		var server := load_server(folder, meta)
		if not server.is_empty():
			servers.append(server)


func load_server(folder: String, meta: Dictionary) -> Dictionary:
	var config := read_config(folder)
	if config.is_empty():
		return {}
	var run: Dictionary = meta.get("run", {}) if meta.get("run") is Dictionary else {}
	if not LauncherCatalog.valid_version(run.get("version")) or run.get("token") is not String:
		run = {}
	return {"folder": folder, "meta": meta, "config": config, "run": run,
		"phase": "Checking" if not run.is_empty() else "Stopped", "stop_at": 0,
		"card": {}, "log": stopped_log(folder), "spawned_at": 0}


static func read_config(folder: String) -> Dictionary:
	var files := LauncherLibrary.safe_folder(folder)
	if files == null or files.is_link(CONFIG):
		return {}
	var config := LauncherCatalog.read_json(folder.path_join(CONFIG))
	return config if LauncherCatalog.whole_number(config.get("port"), 1, 65535) else {}


func make_server(name: String, version: String, port: int, players: int, password: String) -> Dictionary:
	error = ""
	name = name.strip_edges().left(60)
	if name.is_empty() or not LauncherCatalog.valid_version(version) or port < 1 or port > 65535 			or players < 1 or players > 250:
		error = "Enter a name, version, port from 1 to 65535, and 1 to 250 players"
		return {}
	for server: Dictionary in servers:
		if int(server.config.port) == port:
			error = "A server already uses that port"
			return {}
	if not LauncherLibrary.make_root(FOLDER):
		error = "Could not open the servers folder"
		return {}
	var slug := RegEx.create_from_string("[^a-z0-9]+").sub(name.to_lower(), "-", true).strip_edges().trim_prefix("-").trim_suffix("-")
	if slug.is_empty():
		slug = "server"
	# The prefix also keeps Windows device names out of folder paths.
	slug = "server-" + slug
	var folder := FOLDER.path_join(slug)
	var parent := DirAccess.open(FOLDER)
	var number := 2
	while parent.dir_exists(folder.get_file()) or parent.file_exists(folder.get_file()) or parent.is_link(folder.get_file()):
		folder = FOLDER.path_join("%s-%d" % [slug, number])
		number += 1
	if DirAccess.make_dir_absolute(folder) != OK:
		error = "Could not make the server folder"
		return {}
	var meta := {"version": version}
	var config := {"name": name, "port": port, "max_players": players, "password": password}
	if not LauncherCatalog.write_json(folder.path_join(CONFIG), config) or not LauncherCatalog.write_json(folder.path_join(RECORD), meta):
		DirAccess.remove_absolute(folder.path_join(CONFIG))
		DirAccess.remove_absolute(folder.path_join(RECORD))
		DirAccess.remove_absolute(folder)
		error = "Could not save the server"
		return {}
	var server := load_server(folder, meta)
	servers.append(server)
	changed.emit()
	return server


func change_version(server: Dictionary, version: String) -> bool:
	if active(server) or not LauncherCatalog.valid_version(version):
		return false
	var meta: Dictionary = server.meta.duplicate(true)
	meta.version = version
	if not save(server, meta):
		return false
	changed.emit()
	return true


func downgrade(server: Dictionary) -> bool:
	var last: String = server.meta.get("world_version", "")
	return FileAccess.file_exists(server.folder.path_join("world.sav")) \
		and LauncherCatalog.valid_version(last) and LauncherCatalog.newer(last, server.meta.version)


func start(server: Dictionary, program: String) -> bool:
	error = ""
	if active(server) or LauncherLibrary.safe_folder(server.folder) == null:
		return false
	var config := read_config(server.folder)
	if config.is_empty():
		error = "Check the port in server.json"
		return false
	server.config = config
	var folder := LauncherLibrary.absolute(server.folder)
	var dir := DirAccess.open(folder)
	if dir == null or dir.is_link("server.log"):
		error = "Could not open the server log"
		return false
	var version: String = server.meta.version
	var old_meta: Dictionary = server.meta.duplicate(true)
	var meta := old_meta.duplicate(true)
	meta.world_version = version
	meta.erase("run")
	if not save(server, meta):
		return false
	for file: String in [".closed", ".stop"]:
		DirAccess.remove_absolute(folder.path_join(file))
	server.phase = "Starting"
	server.log = ""
	changed.emit()
	var run := await processes.spawn(program, version,
		["--headless", "--audio-driver", "Dummy", "--log-file", folder.path_join("server.log")], ["--server=" + folder])
	if run.is_empty():
		save(server, old_meta)
		server.phase = "Stopped"
		error = "Could not start the server. " + processes.error
		changed.emit()
		return false
	server.run = run
	server.spawned_at = Time.get_ticks_msec()
	meta.run = run
	if not save(server, meta):
		stop(server)
		error = "Could not save the running server"
		return false
	_next = 0
	return true


func stop(server: Dictionary) -> bool:
	if server.run.is_empty() or server.phase == "Checking":
		error = "Wait for the launcher to check the server"
		return false
	if LauncherLibrary.safe_folder(server.folder) == null:
		error = "Could not open the server folder"
		return false
	var path: String = server.folder.path_join(".stop")
	var dir := DirAccess.open(server.folder)
	if dir.is_link(".stop"):
		error = "Could not write the stop file"
		return false
	var marker := FileAccess.open(path, FileAccess.WRITE)
	if marker == null:
		error = "Could not write the stop file"
		return false
	marker.close()
	server.stop_at = Time.get_ticks_msec() + 10000
	server.phase = "Stopping"
	changed.emit()
	return true


func save(server: Dictionary, meta: Dictionary) -> bool:
	if not LauncherCatalog.write_json(server.folder.path_join(RECORD), meta):
		error = "Could not save the server settings"
		return false
	server.meta = meta
	return true


func active(server: Dictionary) -> bool:
	return server.phase == "Starting" or not server.run.is_empty()


func any_active() -> bool:
	return servers.any(active)


func uses(version: String) -> bool:
	for server: Dictionary in servers:
		if server.meta.version == version or server.run.get("version") == version:
			return true
	return false


func runs(version: String) -> bool:
	for server: Dictionary in servers:
		if active(server) and server.run.get("version", server.meta.version) == version:
			return true
	return false


func address(server: Dictionary) -> String:
	var host := public_host
	var rank := 0
	if host.is_empty():
		host = "127.0.0.1"
		for address_ip: String in IP.get_local_addresses():
			var score := address_rank(address_ip)
			if score > rank:
				host = address_ip
				rank = score
	return "%s:%d" % [host, int(server.config.port)]


func find_public_address() -> void:
	if _address_checked or DisplayServer.get_name() == "headless":
		return
	_address_checked = true
	_address_worker = Thread.new()
	if _address_worker.start(router_address) != OK:
		_address_worker = null


static func router_address() -> String:
	var router := UPNP.new()
	if router.discover(1200, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS:
		return ""
	var external := router.query_external_address()
	return external if address_rank(external) == 4 else ""


static func address_rank(host: String) -> int:
	if not host.is_valid_ip_address() or host.contains(":"):
		return 0
	var parts := host.split(".")
	var first := int(parts[0])
	var second := int(parts[1])
	if first == 0 or first == 127 or first >= 224 or (first == 169 and second == 254):
		return 0
	if first == 192 and second == 168:
		return 3
	if first == 10 or (first == 172 and second >= 16 and second <= 31):
		return 2
	if first == 100 and second >= 64 and second <= 127:
		return 1
	return 4


func _process(_delta: float) -> void:
	if _address_worker != null and not _address_worker.is_alive():
		public_host = _address_worker.wait_to_finish()
		_address_worker = null
		changed.emit()
	var now := Time.get_ticks_msec()
	if _poller != null:
		if _poller.is_alive():
			return
		var results: Array = _poller.wait_to_finish()
		_poller = null
		for i in _checking.size():
			var server := _checking[i]
			if not server.run.is_empty() and server.run.token == results[i].token:
				finish_check(server, results[i].alive)
		_checking.clear()
	if now < _next:
		return
	_next = now + 1000
	var inputs: Array[Dictionary] = []
	for server: Dictionary in servers:
		if not server.run.is_empty():
			_checking.append(server)
			inputs.append({"run": server.run.duplicate(), "folder": LauncherLibrary.absolute(server.folder)})
	if not inputs.is_empty():
		_poller = Thread.new()
		if _poller.start(check_processes.bind(inputs)) != OK:
			_poller = null
			_checking.clear()


static func check_processes(inputs: Array[Dictionary]) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for item: Dictionary in inputs:
		var run: Dictionary = item.run
		results.append({"token": run.token, "alive": LauncherProcesses.alive(run,
			LauncherProcesses.game_program(run.version), item.folder)})
	return results


func finish_check(server: Dictionary, alive: bool) -> void:
	if not alive:
		if server.spawned_at > 0 and Time.get_ticks_msec() - server.spawned_at < 2500:
			return
		var folder: String = server.folder
		server.log = stopped_log(folder)
		server.phase = "Stopped"
		processes.started.erase(server.run.token)
		server.run = {}
		server.stop_at = 0
		server.card = {}
		var meta: Dictionary = server.meta.duplicate(true)
		meta.erase("run")
		save(server, meta)
		DirAccess.remove_absolute(folder.path_join(".stop"))
		changed.emit()
	elif server.stop_at != 0:
		server.spawned_at = 0
		if server.stop_at > 0 and Time.get_ticks_msec() >= server.stop_at:
			processes.end_if_started(server.run, LauncherProcesses.game_program(server.run.version),
				LauncherLibrary.absolute(server.folder))
			server.stop_at = -1
			server.phase = "Waiting for server to stop"
			changed.emit()
	else:
		server.spawned_at = 0
		poll_status(server, server.run.token)


func poll_status(server: Dictionary, token: String) -> void:
	var card := await query(int(server.config.port))
	if not card.is_empty() and card.get("name") != str(server.config.get("name", "My fishing server")).left(60):
		card = {}
	if server.run.get("token") != token or server.stop_at != 0:
		return
	var phase := "Running" if not card.is_empty() else "Starting"
	if server.card != card or server.phase != phase:
		server.card = card
		server.phase = phase
		changed.emit()


func query(port: int) -> Dictionary:
	var peer := StreamPeerTCP.new()
	if peer.connect_to_host("127.0.0.1", port) != OK:
		return {}
	var sent := false
	var heard := PackedByteArray()
	var until := Time.get_ticks_msec() + 900
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		peer.poll()
		var state := peer.get_status()
		if state == StreamPeerTCP.STATUS_ERROR or state == StreamPeerTCP.STATUS_NONE:
			break
		if state != StreamPeerTCP.STATUS_CONNECTED:
			continue
		if not sent:
			sent = true
			peer.put_data("fishing?".to_utf8_buffer())
		var count := mini(peer.get_available_bytes(), 20000 - heard.size())
		if count > 0:
			var reply := peer.get_data(count)
			if reply[0] != OK:
				break
			heard.append_array(reply[1])
			if heard.has(10):
				break
		if heard.size() >= 20000:
			break
	peer.disconnect_from_host()
	var card: Variant = LauncherCatalog.parse(heard.get_string_from_utf8())
	if card is Dictionary and card.get("game") == "fishing" and int(card.get("port", 0)) == port 			and LauncherCatalog.whole_number(card.get("players"), 0, 250) 			and LauncherCatalog.whole_number(card.get("max"), 1, 250) 			and LauncherCatalog.whole_number(card.get("day"), 0, 2147483647):
		return card
	return {}


static func stopped_log(folder: String) -> String:
	if FileAccess.file_exists(folder.path_join(".closed")):
		return ""
	var log := FileAccess.open(folder.path_join("server.log"), FileAccess.READ)
	if log == null:
		return ""
	log.seek(maxi(0, log.get_length() - 8192))
	var lines := log.get_buffer(8192).get_string_from_utf8().strip_edges().split("\n", false)
	return lines[-1].strip_edges().left(350) if not lines.is_empty() else ""


func _exit_tree() -> void:
	if _address_worker != null:
		_address_worker.wait_to_finish()
	if _poller != null:
		_poller.wait_to_finish()
