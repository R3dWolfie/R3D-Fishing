class_name LauncherProcesses
extends Node

signal playing_changed

const PLAYING := "user://launcher_playing.json"
const TOKEN := "--launcher-run="
const CONSOLE := "--launcher-console="
const CONSOLE_START := "user://launcher_console.cmd"
const CONSOLE_SCRIPT := "user://launcher_console.js"
const CONSOLE_MARK := "user://launcher_console.json"

var started: Dictionary = {}
var playing: Dictionary = {}
var error := ""
var test_limits := false
var _play_check: Thread
var _next_check := 0


func _ready() -> void:
	test_limits = OS.get_name() == "Linux" and DisplayServer.get_name() == "headless" \
		and OS.has_environment("R3D_LAUNCHER_TEST_LIMITS")
	var saved := LauncherCatalog.read_json(PLAYING)
	for token: String in saved:
		var run: Variant = saved[token]
		if run is Dictionary and run.get("token") == token and LauncherCatalog.valid_version(run.get("version")):
			if OS.get_name() == "Windows" or alive(run, game_program(run.version)):
				playing[token] = run
	if saved.size() != playing.size():
		LauncherCatalog.write_json(PLAYING, playing)


func spawn(program: String, version: String, options: PackedStringArray,
		user_args: PackedStringArray, game := false) -> Dictionary:
	error = ""
	var token := Crypto.new().generate_random_bytes(16).hex_encode()
	var args := options.duplicate()
	args.append("--")
	args.append("--launcher=" + OS.get_executable_path() if game else "--launcher")
	args.append(TOKEN + token)
	args.append_array(user_args)
	var pid := 0
	if test_limits:
		var limited := PackedStringArray(["120", "nice", "-n", "19", "taskset", "-c", "16-19",
			program, "--headless", "--audio-driver", "Dummy"])
		limited.append_array(args)
		var wrapper := create_process("timeout", limited, game)
		if wrapper > 0:
			var until := Time.get_ticks_msec() + 2000
			while OS.is_process_running(wrapper) and Time.get_ticks_msec() < until:
				var children := proc_bytes("/proc/%d/task/%d/children" % [wrapper, wrapper]).get_string_from_utf8()
				for child: String in children.strip_edges().split(" ", false):
					if alive({"pid": int(child), "token": token}, program):
						pid = int(child)
						break
				if pid > 0:
					break
				await get_tree().process_frame
			if pid <= 0 and OS.is_process_running(wrapper):
				OS.kill(wrapper)
	else:
		if DisplayServer.get_name() == "headless":
			args = PackedStringArray(["--headless", "--audio-driver", "Dummy"]) + args
		pid = create_process(program, args, game)
	if pid <= 0:
		error = start_problem(program)
		push_error("Launcher could not start %s: %s" % [program, error])
		return {}
	started[token] = pid
	return {"pid": pid, "token": token, "version": version}


static func create_process(program: String, args: PackedStringArray, game: bool) -> int:
	# Older packs use this variable to keep their built-in updater off.
	const LEGACY_GATE := "SteamGameId"
	var add_gate := game and not OS.has_environment(LEGACY_GATE)
	if add_gate:
		OS.set_environment(LEGACY_GATE, "0")
	var pid := OS.create_process(program, args)
	if add_gate:
		OS.unset_environment(LEGACY_GATE)
	return pid


## Says why a program did not start, as far as the launcher can tell.
static func start_problem(program: String) -> String:
	if not FileAccess.file_exists(program):
		return "The program file is missing. Remove this version and install it again."
	var file := FileAccess.open(program, FileAccess.READ)
	if file == null:
		if FileAccess.get_open_error() == ERR_FILE_NO_PERMISSION:
			return "Access to the program file was denied. An antivirus may have blocked it."
		return "The program file is in use, perhaps by an antivirus scan. Try again in a moment."
	file.close()
	if not can_start_programs():
		return "This computer is not letting the launcher start other programs. Close the launcher and open it again."
	return "The program did not start. Details are in logs/godot.log."


static func can_start_programs() -> bool:
	if OS.get_name() == "Windows":
		var root := OS.get_environment("SystemRoot")
		var shell := root.path_join("System32/cmd.exe") if not root.is_empty() else "cmd.exe"
		return OS.execute(shell, ["/d", "/c", "rem"]) == 0
	return OS.execute("/bin/sh", ["-c", ":"]) == 0


## Godot 4.8 adds CREATE_BREAKAWAY_FROM_JOB to every program it starts while its own process has no console,
## and Windows refuses the whole start when the launcher runs in a job that forbids breaking away. Programs
## opened from Explorer can run in such a job. A launcher started from a hidden console is spared the flag,
## so this starts a copy that way and returns a token the copy clears from CONSOLE_MARK once it runs.
static func start_in_console() -> String:
	if OS.get_name() != "Windows" or not OS.has_feature("template") or can_start_programs():
		return ""
	var args := OS.get_cmdline_args()
	var user_args := OS.get_cmdline_user_args()
	for arg: String in user_args:
		if arg.begins_with(CONSOLE):
			return ""
	var token := Crypto.new().generate_random_bytes(16).hex_encode()
	args.append("--")
	args.append_array(user_args)
	args.append(CONSOLE + token)
	var command := '"%s"' % OS.get_executable_path().replace("/", "\\")
	for arg: String in args:
		# cmd expands % even inside quotes, and a quote or a final backslash would end the argument early.
		if arg.contains('"') or arg.contains("%") or arg.ends_with("\\") or arg.contains("\n") or arg.contains("\r"):
			push_error("Launcher could not restart with a console: unusual argument " + arg)
			return ""
		command += ' "%s"' % arg
	if not write_console_files(command):
		return ""
	if not LauncherCatalog.write_json(CONSOLE_MARK, {"token": token}):
		return ""
	push_warning("Launcher cannot start programs from this process. Restarting it with a hidden console.")
	if OS.shell_open(LauncherLibrary.absolute(CONSOLE_START)) != OK:
		DirAccess.remove_absolute(CONSOLE_MARK)
		return ""
	return token


## The .cmd names wscript.exe itself, because .js files may open in an editor. The script answers 7 once it has started
## the copy with its window hidden. Any other answer, as when script hosting is turned off, and the .cmd starts
## the copy from its own window, minimized.
static func write_console_files(command: String) -> bool:
	var script := "try {\r\n\tnew ActiveXObject(\"WScript.Shell\").Run(%s, 0, false);\r\n" \
		% JSON.stringify("cmd.exe /d /s /c \"%s\"" % command) + "\tWScript.Quit(7);\r\n} catch (e) {\r\n\tWScript.Quit(1);\r\n}\r\n"
	var start := "\r\n".join(PackedStringArray([
		"@echo off",
		"cd /d \"%~dp0\"",
		"if \"%~1\"==\"shown\" goto shown",
		"\"%SystemRoot%\\System32\\wscript.exe\" //B //Nologo //E:JScript \"%~dp0" + CONSOLE_SCRIPT.get_file() + "\"",
		"if %errorlevel%==7 exit",
		"start \"R3D Fishing Launcher\" /min .\\" + CONSOLE_START.get_file() + " shown",
		"exit",
		":shown",
		"chcp 65001 >nul",
		command.replace("%", "%%"),
		"exit", ""]))
	# Windows Script Host reads UTF-16 with a byte order mark, so paths with any letters survive.
	return write_bytes(CONSOLE_SCRIPT, PackedByteArray([0xFF, 0xFE]) + script.to_utf16_buffer()) \
		and write_bytes(CONSOLE_START, start.to_utf8_buffer())


static func write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	return file != null and file.store_buffer(bytes)


## The copy started by start_in_console tells the first launcher it is running.
static func confirm_console() -> void:
	var mark: Variant = LauncherCatalog.read_json(CONSOLE_MARK).get("token")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(CONSOLE) and mark is String and arg == CONSOLE + mark:
			DirAccess.remove_absolute(CONSOLE_MARK)


func play(program: String, version: String, args: PackedStringArray) -> bool:
	var run := await spawn(program, version, [], args, true)
	if run.is_empty():
		return false
	playing[run.token] = run
	_next_check = Time.get_ticks_msec() + 1000
	var saved := LauncherCatalog.read_json(PLAYING)
	saved[run.token] = run
	LauncherCatalog.write_json(PLAYING, saved)
	return true


func playing_version(version: String) -> bool:
	for run: Dictionary in playing.values():
		if run.version == version:
			return true
	return false


func _process(_delta: float) -> void:
	if _play_check != null:
		if _play_check.is_alive():
			return
		var gone: Array = _play_check.wait_to_finish()
		_play_check = null
		if not gone.is_empty():
			var saved := LauncherCatalog.read_json(PLAYING)
			for token: String in gone:
				playing.erase(token)
				started.erase(token)
				saved.erase(token)
			LauncherCatalog.write_json(PLAYING, saved)
			playing_changed.emit()
	var now := Time.get_ticks_msec()
	if now >= _next_check and not playing.is_empty():
		_next_check = now + 1000
		_play_check = Thread.new()
		if _play_check.start(finished_games.bind(playing.duplicate(true))) != OK:
			_play_check = null


static func finished_games(runs: Dictionary) -> Array[String]:
	var gone: Array[String] = []
	for token: String in runs:
		var run: Dictionary = runs[token]
		if not alive(run, game_program(run.version)):
			gone.append(token)
	return gone


func _exit_tree() -> void:
	if _play_check != null:
		_play_check.wait_to_finish()


func end_if_started(run: Dictionary, program: String, folder: String) -> void:
	if started.get(run.get("token", ""), 0) == int(run.get("pid", 0)) and alive(run, program, folder):
		OS.kill(int(run.pid))


static func game_program(version: String) -> String:
	if not LauncherCatalog.valid_version(version):
		return ""
	return LauncherLibrary.absolute(LauncherLibrary.VERSIONS.path_join(version).path_join(
		LauncherLibrary.program_name(LauncherLibrary.GAME)))


static func alive(run: Variant, program: String, folder := "") -> bool:
	if run is not Dictionary or program.is_empty() 			or not LauncherCatalog.whole_number(run.get("pid"), 1, 2147483647):
		return false
	var pid := int(run.pid)
	var token: Variant = run.get("token")
	if token is not String or token.length() != 32 or not token.lstrip("0123456789abcdef").is_empty():
		return false
	if OS.get_name() == "Linux":
		var process := DirAccess.open("/proc/%d" % pid)
		if process == null or process.read_link("exe") != program:
			return false
		var arguments := proc_bytes("/proc/%d/cmdline" % pid)
		var item := PackedByteArray()
		var token_found := false
		var folder_found := folder.is_empty()
		for byte: int in arguments:
			if byte == 0:
				var arg := item.get_string_from_utf8()
				token_found = token_found or arg == TOKEN + token
				folder_found = folder_found or arg == "--server=" + folder
				item.clear()
			else:
				item.append(byte)
		return token_found and folder_found
	if OS.get_name() == "macOS":
		var output: Array = []
		if OS.execute("/bin/ps", ["-ww", "-o", "command=", "-p", str(pid)], output) != 0 or output.is_empty():
			return false
		var command := str(output[0]).strip_edges()
		if folder.is_empty():
			var token_arg := " " + TOKEN + str(token)
			return (command.begins_with(program + " -- --launcher=") \
				or command.begins_with(program + " --headless --audio-driver Dummy -- --launcher=")) \
				and (command.ends_with(token_arg) or command.contains(token_arg + " "))
		# ps joins arguments with spaces. Match the whole server command to keep paths with spaces intact.
		var args := " --headless --audio-driver Dummy --log-file " + folder.path_join("server.log") \
			+ " -- --launcher " + TOKEN + str(token) + " --server=" + folder
		return command == program + args or command == program + " --headless --audio-driver Dummy" + args
	if OS.get_name() == "Windows":
		var output: Array = []
		var code := '[Console]::OutputEncoding=[System.Text.Encoding]::UTF8; $p=Get-CimInstance Win32_Process -Filter \'ProcessId=%d\'; ' % pid 			+ 'if($p){[Console]::WriteLine($p.ExecutablePath);[Console]::WriteLine($p.CommandLine)}'
		if OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", code], output) != 0 				or output.is_empty():
			return false
		var lines := str(output[0]).split("\n", false, 1)
		if lines.size() != 2 or lines[0].strip_edges().replace("\\", "/").nocasecmp_to(program) != 0:
			return false
		var command := lines[1].strip_edges()
		var token_argument := RegEx.create_from_string("(?:^| )" + TOKEN + token + "(?: |$)")
		return token_argument.search(command) != null and (folder.is_empty() or command.contains("--server=" + folder))
	return false


static func proc_bytes(path: String) -> PackedByteArray:
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_buffer(32768) if file != null else PackedByteArray()
