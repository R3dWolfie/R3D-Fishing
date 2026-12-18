#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
export XDG_DATA_HOME="$PWD/.test_home"
exec python3 - "$@" <<'PY'
import ctypes
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import shutil
import signal
import socket
import subprocess
import sys
from tempfile import TemporaryDirectory
import threading
import time
from zipfile import ZipFile


LIMITS = ["timeout", "120", "nice", "-n", "19", "taskset", "-c", "16-19"]
PROBE = r'''
extends Node

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var flow := OS.get_environment("R3D_TEST_JOIN_FLOW")
	if not flow.is_empty():
		join_flow.call_deferred(flow, args)
		return
	if "--launcher-probe" not in args:
		return
	var path := ""
	for arg: String in args:
		if arg.begins_with("--probe-file="):
			path = arg.trim_prefix("--probe-file=")
	Updates._testing = true
	var version: String = ProjectSettings.get_setting("application/config/version")
	if version != "0.2.0":
		OS.unset_environment("SteamGameId")
		OS.unset_environment("SteamAppId")
	var world_ready := false
	if OS.get_name() == "macOS":
		await get_tree().process_frame
		Net.play_solo()
		await get_tree().physics_frame
		var world: World = get_tree().current_scene.world
		world_ready = Net.active and world.me != null and world.terrain != null
		print("PROBE world ready: ", world_ready)
		await get_tree().process_frame
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"version": version,
		"args": Array(args), "updates": Updates.allowed(), "program": OS.get_executable_path(),
		"world_ready": world_ready
	}))
	file.close()
	await get_tree().create_timer(0.7).timeout
	get_tree().quit()


func join_flow(flow: String, args: PackedStringArray) -> void:
	await get_tree().process_frame
	var menu: Menu = get_tree().current_scene.menu
	var version: String = ProjectSettings.get_setting("application/config/version")
	var result := {}
	if flow == "invalid":
		var bad := ["", "https://localhost:9894/", "localhost:", "localhost:0", "localhost:65536",
			"127.0.0.1 -password=oops", "user@127.0.0.1", "localhost/?token=foo", "[::1]:oops"]
		var good := ["localhost", "localhost:9894", "127.0.0.1:1", "[::1]:9894", "::1", "fish.example."]
		var refused := await until(func() -> bool: return menu._status == "That address doesn't work")
		Updates._testing = true
		result = {"refused": refused and menu._page == "title" and not Net.active and not Save.last_address.begins_with("https://"),
			"legacy_launcher": not Updates.allowed(),
			"validation": bad.all(func(at: String) -> bool: return not Net.valid_join_address(at))
				and good.all(Net.valid_join_address)}
	elif version == "0.2.0":
		var address := OS.get_environment("R3D_TEST_JOIN_ADDRESS")
		Save.servers = [{"address": address, "name": "Switch test"}]
		menu._servers()
		if not await until(func() -> bool: return find_button(menu, "Switch and join") != null):
			printerr("FAIL the older game did not offer Switch and join")
			get_tree().quit(1)
			return
		print("PASS older game offered Switch and join")
		find_button(menu, "Switch and join").pressed.emit()
		return
	else:
		var asked := await until(func() -> bool: return menu._page == "password")
		if asked:
			var field: LineEdit = menu._root.find_children("*", "LineEdit", true, false)[0]
			asked = field.secret
			field.text_submitted.emit("switch-test-password")
		var joined := await until(func() -> bool: return Net.active and not multiplayer.is_server()) if asked else false
		result = {"version": version, "asked": asked, "joined": joined, "args": Array(args)}
	var file := FileAccess.open(OS.get_environment("R3D_TEST_JOIN_RESULT"), FileAccess.WRITE)
	file.store_string(JSON.stringify(result))
	file.close()
	get_tree().quit()


func find_button(menu: Menu, words: String) -> Button:
	for button: Button in menu._root.find_children("*", "Button", true, false):
		if button.text == words:
			return button
	return null


func until(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await get_tree().process_frame
	return false
'''

DRIVER = r'''
extends Node

var launcher: FishingLauncher
var mode := ""
var probe := ""
var port := 0


func _ready() -> void:
	launcher = get_parent()
	launcher.library.catalog.mirror = OS.get_environment("R3D_TEST_LAUNCHER_MIRROR")
	if "--launcher-test" not in OS.get_cmdline_user_args():
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--phase="):
			mode = arg.trim_prefix("--phase=")
		elif arg.begins_with("--probe-file="):
			probe = arg.trim_prefix("--probe-file=")
		elif arg.begins_with("--server-test-port="):
			port = int(arg.trim_prefix("--server-test-port="))
	run.call_deferred()


func run() -> void:
	Engine.max_fps = 60
	await get_tree().process_frame
	if mode in ["fast", "prefetch"]:
		await fast()
		return
	if mode in ["auto", "wait", "shift"]:
		await automatic()
		return
	launcher.prefs.stay_open = true
	if mode == "online":
		await online()
		return
	if not await until(func() -> bool: return not launcher.library.loading):
		fail("catalog timed out")
		return
	if mode == "offline":
		await offline()
	elif mode == "full":
		await full()
	elif mode == "bad_signature":
		var no := find_button(launcher.confirmation, "No thanks")
		if not check(no != null and find_button(launcher.confirmation, "Add to your programs") != null,
				"offered to add the launcher to programs on first start"):
			return
		no.pressed.emit()
		if check(not launcher.library.online and launcher.library.versions().is_empty(), "refused a list with a bad signature"):
			launcher.quit()
	elif mode in ["desktop_add", "desktop_remove", "desktop_conflict"]:
		desktop()
	elif mode == "configure_auto":
		configure_auto()
	elif mode == "cache_old":
		if check(launcher.library.online and launcher.picked() == "0.2.0", "cached the older version as Newest"):
			launcher.quit()
	elif mode == "update_fetch":
		await update_fetch()
	elif mode == "update_reopen" and launcher.current != "1.0.0":
		await update_reopen()


func online() -> void:
	var mac := OS.get_name() == "macOS"
	if not check(launcher.library.loading and not launcher.play_button.disabled,
			"one click is enough before the first version check finishes"):
		return
	launcher.play_button.pressed.emit()
	if not check(await until(func() -> bool: return launcher.play_progress.visible)
			and launcher.play_button.find_children("*", "ProgressBar", true, false).size() == 1,
			"one download bar on the Play button"):
		return
	var versions := launcher.library.versions()
	if not check(launcher.library.online and versions.size() == (3 if mac else 2) and versions[0].version == "0.2.1"
			and versions[1].version == "0.2.0" and launcher.picked() == "0.2.1", "signed versions listed newest first"):
		return
	if not check(launcher.confirmation == null, "did not repeat the first start offer"):
		return
	if not check(await probe_ok() and launcher.library.installed("0.2.1"),
			"one click on Newest installed its pack and played with the original arguments and game updates disabled"):
		return
	if mac:
		launcher.open_page("Versions")
		var unavailable := false
		for label: Label in launcher.body.find_children("*", "Label", true, false):
			unavailable = unavailable or "Not made for Macs" in label.text
		if not check(unavailable and not launcher.can_play("0.1.9") and not await launcher.install("0.1.9"),
				"showed the older release as unavailable on Mac"):
			return
		if not check(launcher.library.asset_for(launcher.library.entry("0.2.0")).name.ends_with("-macos.zip")
				and await launcher.install("0.2.0") and await launcher.play("0.2.0") and await probe_ok("0.2.0"),
				"switched to the older game from its full Mac archive and opened its world"):
			return
	else:
		var exe := LauncherProcesses.game_program("0.2.1")
		if not check(FileAccess.get_sha256(exe) == FileAccess.get_sha256(OS.get_executable_path()), "same engine reused the launcher executable"):
			return
		if not check(not await launcher.install("0.2.0") and "did not pass" in launcher.library.error
				and not launcher.library.installed("0.2.0"), "rejected a tampered pack of the right size"):
			return
		if not check(await launcher.install("0.2.0"), "installed 0.2.0 after retry"):
			return
	var server := launcher.servers.make_server("Test / Cove", "0.2.1", port, 12, "test-password")
	if not check(not server.is_empty() and str(server.folder).begins_with("user://servers/")
			and server.config.password == "test-password", "created a server folder and config"):
		return
	if not check(await launcher.start_server(server) and await until(func() -> bool: return server.phase == "Running")
			and int(server.card.players) == 0 and int(server.card.max) == 12 and int(server.card.day) >= 1,
			"started the game server and read players and day over TCP"):
		return
	if mac:
		var program := LauncherProcesses.game_program("0.2.1")
		var folder := LauncherLibrary.absolute(server.folder)
		var wrong := {"pid": server.run.pid, "token": "f".repeat(32)}
		if not check(not LauncherProcesses.alive(wrong, program, folder)
				and not LauncherProcesses.alive(server.run, program + " other", folder)
				and not LauncherProcesses.alive(server.run, program, folder + " other"),
				"rejected the wrong process token, executable and server folder"):
			return
	if not check(launcher.servers.stop(server) and await until(func() -> bool: return not launcher.servers.active(server))
			and FileAccess.file_exists(server.folder.path_join(".closed"))
			and FileAccess.file_exists(server.folder.path_join("world.sav"))
			and "Saving and closing" in FileAccess.get_file_as_string(server.folder.path_join("server.log")),
			"stopped cleanly through .stop and saved the world and log"):
		print("Stop state: ", server.phase, " .closed=", FileAccess.file_exists(server.folder.path_join(".closed")),
			" world=", FileAccess.file_exists(server.folder.path_join("world.sav")))
		return
	if not check(await launcher.start_server(server) and await until(func() -> bool: return server.phase == "Running"),
			"started the server again"):
		return
	launcher.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	if not check(is_instance_valid(launcher.confirmation), "asked what to do with the running server on close"):
		return
	var keep := find_button(launcher.confirmation, "Keep it running")
	if keep == null:
		fail("keep button missing")
		return
	print("PASS left the server running")
	keep.pressed.emit()


func offline() -> void:
	if not check(not launcher.library.online and launcher.picked() == "0.2.1", "selected the newest installed version offline"):
		return
	if not check(await launcher.play("0.2.1") and await probe_ok(), "played the installed game offline"):
		return
	if not check(launcher.servers.servers.size() == 1, "found the saved server"):
		return
	var server := launcher.servers.servers[0]
	if not check(await until(func() -> bool: return server.phase == "Running")
			and not launcher.processes.started.has(server.run.token), "recognized the running server after launcher restart"):
		return
	if not check(launcher.servers.stop(server) and await until(func() -> bool: return not launcher.servers.active(server))
			and FileAccess.file_exists(server.folder.path_join(".closed")), "stopped the adopted server cleanly"):
		return
	if not check(launcher.servers.change_version(server, "0.2.0") and launcher.servers.downgrade(server),
			"recognized an older version for an existing world"):
		return
	launcher.server_button(server)
	var cancel := find_button(launcher.confirmation, "Cancel")
	if not check(cancel != null and not launcher.servers.active(server), "asked before starting an older version"):
		return
	cancel.pressed.emit()
	launcher.servers.change_version(server, "0.2.1")
	launcher.open_page("Versions")
	var remove_buttons := launcher.body.find_children("*", "Button", true, false).filter(
		func(button: Button) -> bool: return button.text == "Remove" and not button.disabled)
	# The newest one can be removed too once its game has closed. The older one is last.
	if not check(not remove_buttons.is_empty(), "allowed removing the version that no server uses"):
		return
	remove_buttons[-1].pressed.emit()
	var confirm := find_button(launcher.body, "Really?")
	if not check(confirm != null and launcher.library.installed("0.2.0"), "asked before removing the version"):
		return
	confirm.pressed.emit()
	if not check(not launcher.library.installed("0.2.0") and launcher.library.installed("0.2.1")
			and FileAccess.file_exists(server.folder.path_join("world.sav"))
			and FileAccess.file_exists("user://launcher-test-save.json"), "removed the version and kept saves and the server"):
		return
	if not check(await launcher.start_server(server) and await until(func() -> bool: return server.phase == "Running"),
			"started an installed server offline"):
		return
	launcher.close_requested()
	var stop := find_button(launcher.confirmation, "Stop it")
	if not check(stop != null, "offered to stop the server when closing"):
		return
	print("RESULT launcher integration ok")
	stop.pressed.emit()


func fast() -> void:
	var version := "0.2.0" if mode == "prefetch" else "0.2.1"
	if not check(launcher.library.loading and launcher.picked() == version and not launcher.play_button.disabled,
			"Play is ready during the version check"):
		return
	var began := Time.get_ticks_msec()
	launcher.play_button.pressed.emit()
	if not check(await probe_ok(version), "started the cached Newest game"):
		return
	var elapsed := Time.get_ticks_msec() - began
	# The silent server would hold it up for many seconds. Starting the game itself takes
	# about one, on the slow cores these tests run on.
	if not check(elapsed < 3000 and launcher.library.loading, "started in %d ms while the network was silent" % elapsed):
		return
	if mode != "prefetch":
		launcher.quit()


func automatic() -> void:
	launcher.prefs.stay_open = true
	if not check(is_instance_valid(launcher.starting) and launcher._start_at > 0, "showed Starting on launch"):
		return
	if mode == "auto":
		var began := Time.get_ticks_msec()
		if not check(await probe_ok() and Time.get_ticks_msec() - began >= 1700,
				"started on its own after giving time to wait"):
			return
	else:
		if mode == "wait":
			launcher.starting_wait.pressed.emit()
		else:
			var shift := InputEventKey.new()
			shift.keycode = KEY_SHIFT
			shift.pressed = true
			Input.parse_input_event(shift)
		await get_tree().create_timer(2.2).timeout
		if not check(launcher.frame.visible and launcher._start_at == 0 and not FileAccess.file_exists(probe),
				"%s kept the launcher open" % ("Wait" if mode == "wait" else "Shift")):
			return
	launcher.quit()


func configure_auto() -> void:
	launcher.open_page("Settings")
	for label: Label in launcher.body.find_children("*", "Label", true, false):
		if label.text == "Start the game right away":
			var button := find_button(label.get_parent(), "Off")
			if button != null:
				button.pressed.emit()
	if check(LauncherCatalog.read_json(launcher.PREFS).get("start_right_away") == true,
			"Start the game right away defaults off and saves from Settings"):
		launcher.quit()


func desktop() -> void:
	launcher.open_page("Settings")
	var remove := mode == "desktop_remove"
	var label := "Remove from your programs" if remove else "Add to your programs"
	var button := find_button(launcher.body, label)
	if not check(button != null, "Settings offered " + label):
		return
	button.pressed.emit()
	var expected := {"desktop_add": "Added to your programs", "desktop_remove": "Removed from your programs",
		"desktop_conflict": "Could not add to your programs"}
	# A failed add says why after the sentence.
	if check(launcher.note == expected[mode] or (mode == "desktop_conflict" and launcher.note.begins_with(expected[mode] + ". ")),
			launcher.note):
		launcher.quit()


func full() -> void:
	if not check(launcher.library.online and launcher.library.asset_for(launcher.library.entry("0.2.0")).name.ends_with(".zip"),
			"selected a full archive for another engine"):
		return
	if not check(await launcher.install("0.2.0") and await launcher.play("0.2.0") and await probe_ok("0.2.0"),
			"played an older pack from the full archive with its updater off"):
		return
	print("RESULT full archive ok")
	launcher.quit()


func update_fetch() -> void:
	if not check(launcher.current == "1.0.0" and await until(func() -> bool:
		return not LauncherLibrary.record(LauncherLibrary.LAUNCHERS, "1.0.1").is_empty()),
			"staged the signed launcher upgrade"):
		return
	launcher.quit()


func update_reopen() -> void:
	var update := LauncherLibrary.absolute(LauncherLibrary.LAUNCHERS.path_join("1.0.1").path_join(
		LauncherLibrary.program_name(LauncherLibrary.LAUNCHER)))
	if not check(launcher.current == "1.0.1" and OS.get_executable_path() == update,
			"reopened using the updated launcher copy"):
		return
	if not check(await until(func() -> bool: return not FileAccess.file_exists(launcher.TRIAL)),
			"confirmed the updated launcher after its first run"):
		return
	var result := FileAccess.open(probe, FileAccess.WRITE)
	result.store_string("updated")
	result.close()
	print("RESULT launcher update ok")
	launcher.quit()


func probe_ok(version := "0.2.1") -> bool:
	if not await until(func() -> bool: return not LauncherCatalog.read_json(probe).is_empty()):
		return false
	var result := LauncherCatalog.read_json(probe)
	DirAccess.remove_absolute(probe)
	return result.get("version") == version and result.get("program") == LauncherProcesses.game_program(version) \
		and result.get("updates") == false and "--keep=fish with spaces" in result.get("args", []) \
		and "--launcher=" + OS.get_executable_path() in result.get("args", []) \
		and (OS.get_name() != "macOS" or result.get("world_ready") == true)


func until(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await get_tree().process_frame
	return false


func find_button(parent: Node, title: String) -> Button:
	if parent != null:
		for button: Button in parent.find_children("*", "Button", true, false):
			if button.text == title:
				return button
	return null


func check(ok: bool, message: String) -> bool:
	if ok:
		print("PASS ", message)
	else:
		fail(message)
	return ok


func fail(message: String) -> void:
	printerr("FAIL ", message, " | ", launcher.note, " | ", launcher.library.error, " | ", launcher.servers.error)
	get_tree().quit(1)
'''


class Handler(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        self.server.paths.append(self.path)
        if self.path.endswith("/versions.json") and self.server.delay:
            time.sleep(self.server.delay)
        if self.path.endswith("/v0.2.0/R3D-Fishing-0.2.0.pck") and self.server.tamper:
            self.server.tamper = False
            pack = bytearray(Path(self.translate_path(self.path)).read_bytes())
            pack[-1] ^= 1
            self.send_response(200)
            self.send_header("Content-Length", str(len(pack)))
            self.end_headers()
            self.wfile.write(pack)
        else:
            super().do_GET()


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def http(root, tamper=False, delay=0):
    server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=root))
    server.paths = []
    server.tamper = tamper
    server.delay = delay
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


def clean_children():
    # The test is a subreaper. Only descendants of this test can appear here.
    children = Path(f"/proc/{os.getpid()}/task/{os.getpid()}/children")
    deadline = time.monotonic() + 4
    while time.monotonic() < deadline:
        pids = [int(pid) for pid in children.read_text().split()]
        if not pids:
            return
        for pid in pids:
            try:
                os.waitpid(pid, os.WNOHANG)
            except ChildProcessError:
                pass
        time.sleep(0.05)
    for pid in children.read_text().split():
        try:
            os.kill(int(pid), signal.SIGTERM)
        except ProcessLookupError:
            pass
    while True:
        try:
            os.wait()
        except ChildProcessError:
            break


def replace_version(path, version):
    old = path.read_text()
    path.write_text(re.sub(r'^config/version="[^"]+"', f'config/version="{version}"', old, flags=re.M))


root = Path.cwd()
mac_fixture = None
if len(sys.argv) != 1:
    if len(sys.argv) != 3 or sys.argv[1] != "--mac-fixture":
        raise SystemExit("Usage: tools/launcher_test.sh [--mac-fixture FOLDER]")
    mac_fixture = Path(sys.argv[2]).resolve()
require(ctypes.CDLL(None, use_errno=True).prctl(36, 1, 0, 0, 0) == 0, "Could not track test descendants.")
with TemporaryDirectory(prefix="r3d-launcher-") as temporary:
    work = Path(temporary)
    project = work / "project"
    shutil.copytree(root, project, ignore=shutil.ignore_patterns(
        ".git", ".godot", ".test_home", ".codex", ".agents", ".aws", "build", "__pycache__"))
    data = project / ".test_home"
    templates = data / "godot/export_templates"
    templates.mkdir(parents=True)
    for directory in (root / ".test_home/godot/export_templates",
                      Path.home() / ".local/share/godot/export_templates"):
        for template in directory.glob("*"):
            target = templates / template.name
            if template.is_dir() and not target.exists():
                target.symlink_to(template.resolve(), target_is_directory=True)

    private = work / "test-key.pem"
    public = project / "assets/update_key.pub"
    subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:4096",
                    "-out", private], check=True, stderr=subprocess.DEVNULL)
    subprocess.run(["openssl", "pkey", "-in", private, "-pubout", "-out", public], check=True)
    shutil.copy2(public, project / "launcher/assets/update_key.pub")

    (project / "src/launcher_probe.gd").write_text(PROBE)
    game = project / "project.godot"
    game.write_text(game.read_text().replace(
        'Updates="*res://src/updater.gd"\n',
        'Updates="*res://src/updater.gd"\nLauncherProbe="*res://src/launcher_probe.gd"\n'))
    (project / "launcher/test_driver.gd").write_text(DRIVER)
    scene = project / "launcher/main.tscn"
    scene.write_text(scene.read_text().replace("load_steps=2", "load_steps=3").replace(
        '[node name="Launcher"', '[ext_resource type="Script" path="res://test_driver.gd" id="2"]\n\n[node name="Launcher"')
        + '\n[node name="TestDriver" type="Node" parent="."]\nscript = ExtResource("2")\n')

    home = work / "fake home"
    home.mkdir()
    env = os.environ | {"HOME": str(home), "XDG_DATA_HOME": str(data), "R3D_LAUNCHER_TEST_LIMITS": "1"}
    site = work / "site"
    history = work / "history.json"
    history.write_text('{"versions": []}')
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as tcp, socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as udp:
        tcp.bind(("127.0.0.1", 0))
        port = tcp.getsockname()[1]
        udp.bind(("127.0.0.1", port))
    updater = project / "src/updater.gd"
    updater_text = updater.read_text()
    net = project / "src/net.gd"
    net_text = net.read_text()
    net_version = re.search(r"^const VERSION := (\d+)", net_text, re.M)
    require(net_version is not None, "Could not read the game protocol.")
    for version in ("0.2.0", "0.2.1"):
        if version == "0.2.0":
            updater.write_text(updater_text.replace('arg == "--launcher" or arg.begins_with("--launcher=") or ', "", 1))
            net.write_text(net_text[:net_version.start(1)] + str(int(net_version[1]) - 1) + net_text[net_version.end(1):])
        else:
            updater.write_text(updater_text)
            net.write_text(net_text)
        replace_version(game, version)
        launcher_project = project / "launcher/project.godot"
        replace_version(launcher_project, "1.0.0" if version == "0.2.0" else "1.0.1")
        release = site / "download" / f"v{version}"
        print(f"Building real release {version}", flush=True)
        result = subprocess.run([project / "tools/release.py", "build", "--dirty", "--key", private,
                                 "--versions", history, "--out", release, "--notes", f"Changes in {version}"],
                                cwd=project, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        require(result.returncode == 0, result.stdout)
        if mac_fixture:
            print(result.stdout, end="", flush=True)
        require("versions.json.sig" in result.stdout and "R3D-Fishing-Launcher-windows.zip" in result.stdout,
                result.stdout)
        history = release / "versions.json"
        if version == "0.2.1":
            validation = (
                "import runpy, sys; from pathlib import Path; "
                "module = runpy.run_path('tools/release.py'); "
                "check = module['release_files']; check.__globals__['OUT'] = Path(sys.argv[1]); "
                "assert len(check('0.2.1')[1]) == 11; "
                "print('PASS verified the Linux, Windows and macOS release files for publishing')"
            )
            subprocess.run(["python3", "-c", validation, str(release)], cwd=project, env=env, check=True)

    latest = site / "latest/download"
    latest.mkdir(parents=True)
    for name in ("versions.json", "versions.json.sig"):
        shutil.copy2(release / name, latest / name)
    catalog = json.loads(history.read_text())
    require([row["version"] for row in catalog["versions"]] == ["0.2.1", "0.2.0"],
            "Release build did not preserve the previous version.")
    if mac_fixture:
        older = catalog["versions"][1]
        catalog["versions"].append({key: value for key, value in older.items() if key != "macos"}
                                   | {"version": "0.1.9"})
        older["engine"] = "4.7.stable"
        (latest / "versions.json").write_text(json.dumps(catalog))
        subprocess.run(["openssl", "dgst", "-sha256", "-sign", private, "-out",
                        latest / "versions.json.sig", latest / "versions.json"], check=True)
        shutil.copytree(site, mac_fixture, ignore=shutil.ignore_patterns("*-linux.zip", "*-windows.zip"))
        shutil.copy2(public, mac_fixture / "test-key.pub")
        print("RESULT Mac test releases ready", flush=True)
        sys.exit(0)

    def extract_launcher(version):
        installed = work / f"downloaded launcher {version}"
        with ZipFile(site / "download" / f"v{version}" / "R3D-Fishing-Launcher-linux.zip") as archive:
            archive.extractall(installed)
        program = installed / "R3D Fishing Launcher/R3D Fishing Launcher.x86_64"
        program.chmod(0o755)
        return program

    launcher = extract_launcher("0.2.1")
    old_launcher = extract_launcher("0.2.0")
    user = data / "R3D Fishing"
    user.mkdir(exist_ok=True)
    (user / "launcher-test-save.json").write_text('{"test": true}')
    def play_from(program, *user_args, extra_env=None, log=None):
        return subprocess.Popen([*LIMITS, program, "--headless", "--audio-driver", "Dummy", "--", *user_args],
                                cwd=project, env=env | (extra_env or {}), stdout=log, stderr=log)

    def run_phase(phase, http_port, program=launcher):
        probe = work / f"{phase} result.json"
        args = [str(program), "--headless", "--audio-driver", "Dummy", "--",
                "--launcher-test", "--launcher-probe", f"--phase={phase}", f"--probe-file={probe}",
                "--keep=fish with spaces", f"--server-test-port={port}",
                f"--updates=http://127.0.0.1:{http_port}/", f"--updates-key={public}"]
        log = work / f"{phase}.log"
        with log.open("w") as output:
            result = subprocess.run([*LIMITS, *args], cwd=project, env=env,
                                    stdout=output, stderr=output, timeout=65)
        if phase == "update_reopen":
            deadline = time.monotonic() + 20
            while time.monotonic() < deadline and "RESULT launcher update ok" not in log.read_text():
                time.sleep(0.1)
            require(probe.is_file() and probe.read_text() == "updated", log.read_text())
        text = log.read_text()
        print(text, end="", flush=True)
        require(result.returncode == 0 and "FAIL " not in text
                and "SCRIPT ERROR" not in text, f"{phase} test failed.")
        if phase in ("fast", "prefetch"):
            require("while the network was silent" in text, f"{phase} did not measure the warm start.")

    def stopped_http(server):
        server.shutdown()
        server.server_close()

    def use_catalog(folder):
        for name in ("versions.json", "versions.json.sig"):
            shutil.copy2(folder / name, latest / name)

    def wait_for(check, seconds=30):
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            if check():
                return True
            time.sleep(0.05)
        return False

    def status_card():
        try:
            with socket.create_connection(("127.0.0.1", port), timeout=0.25) as peer:
                peer.sendall(b"fishing?")
                return json.loads(peer.makefile().readline())
        except (OSError, ValueError):
            return {}

    def switch_and_join(server):
        client = user / "versions/0.2.1"
        require(client.is_dir(), "Missing the installed newer game before the switch test.")
        shutil.rmtree(client)
        dedicated = work / "switch server"
        dedicated.mkdir()
        with ZipFile(release / "R3D-Fishing-0.2.1-linux.zip") as archive:
            archive.extractall(dedicated)
        program = dedicated / "R3D Fishing/R3D Fishing.x86_64"
        program.chmod(0o755)
        (dedicated / "server.json").write_text(json.dumps({"name": "Switch test", "port": port,
                                                          "password": "switch-test-password"}))
        server_log = work / "switch-server.log"
        with server_log.open("w") as output:
            dedicated_run = play_from(program, f"--server={dedicated}", log=output)
        try:
            require(wait_for(lambda: status_card().get("game_version") == "0.2.1"), server_log.read_text())
            result_path = work / "joined.json"
            game_log = work / "switch-client.log"
            older = user / "versions/0.2.0/R3D Fishing.x86_64"
            address = f"127.0.0.1:{port}"
            extra = {"R3D_TEST_JOIN_FLOW": "switch", "R3D_TEST_JOIN_RESULT": str(result_path),
                     "R3D_TEST_JOIN_ADDRESS": address, "R3D_TEST_LAUNCHER_MIRROR": f"http://127.0.0.1:{server.server_port}/"}
            with game_log.open("w") as output:
                old_run = play_from(older, f"--launcher={launcher}", extra_env=extra, log=output)
                require(old_run.wait(timeout=30) == 0, game_log.read_text())
                require(wait_for(lambda: result_path.is_file() and result_path.stat().st_size), game_log.read_text())
            log = game_log.read_text()
            print(log, end="", flush=True)
            result = json.loads(result_path.read_text())
            require(result["version"] == "0.2.1" and result["asked"] and result["joined"], result)
            require(f"--join={address}" in result["args"] and not any("switch-test-password" in arg for arg in result["args"]), result)
            require("SCRIPT ERROR" not in log and "PASS older game offered Switch and join" in log, log)
            require("/download/v0.2.1/R3D-Fishing-0.2.1.pck" in server.paths, "The switch did not download the missing game.")
            require(json.loads((user / "launcher_settings.json").read_text())["picked"] == "", "Switch changed Newest.")
            print("PASS installed the server version, asked for its password in game, and joined without changing Newest", flush=True)
            invalid = work / "invalid.json"
            bad_run = play_from(client / "R3D Fishing.x86_64", "--launcher",
                                "--join=https://127.0.0.1/nonsense",
                                extra_env={"R3D_TEST_JOIN_FLOW": "invalid", "R3D_TEST_JOIN_RESULT": str(invalid)})
            require(bad_run.wait(timeout=30) == 0 and invalid.is_file(), "The invalid address probe did not run.")
            require(json.loads(invalid.read_text()) == {"refused": True, "validation": True, "legacy_launcher": True},
                    invalid.read_text())
            print("PASS rejected nonsense in --join and accepted host names, IPv4 and IPv6", flush=True)
        finally:
            (dedicated / ".stop").touch()
            dedicated_run.wait(timeout=20)

    def desktop_entry(http_port):
        share = home / ".local/share"
        desktop = share / "applications/r3d-fishing.desktop"
        desktop.parent.mkdir(parents=True)
        desktop.write_text("Someone else's entry\n")
        run_phase("desktop_conflict", http_port)
        require(desktop.read_text() == "Someone else's entry\n", "An existing entry changed.")
        desktop.unlink()
        run_phase("desktop_add", http_port)
        install = share / "r3d-fishing"
        program = install / launcher.name
        icon = install / "r3d-fishing.svg"
        entry = desktop.read_text()
        require(f'Exec="{program}"\n' in entry and f"Icon={icon}\n" in entry and os.access(program, os.X_OK)
                and program.with_suffix(".pck").is_file() and icon.read_bytes() == (root / "icon.svg").read_bytes(),
                "The desktop entry did not point to an installed program and matching icon.")
        unrelated = install / "keep.txt"
        unrelated.write_text("keep this")
        run_phase("desktop_remove", http_port)
        require(not desktop.exists() and list(install.iterdir()) == [unrelated] and unrelated.read_text() == "keep this",
                "Removal left launcher files or removed a file it did not create.")
        print("PASS made and removed the desktop entry in a throwaway HOME and kept unrelated files", flush=True)

    try:
        signature = latest / "versions.json.sig"
        valid_sig = signature.read_bytes()
        signature.write_bytes(valid_sig[:-1] + bytes([valid_sig[-1] ^ 1]))
        server = http(site)
        try:
            run_phase("bad_signature", server.server_port)
        finally:
            stopped_http(server)
        signature.write_bytes(valid_sig)
        server = http(site, tamper=True, delay=0.25)
        try:
            run_phase("online", server.server_port)
            keep_port = server.server_port
            require("/download/v0.2.1/R3D-Fishing-0.2.1.pck" in server.paths, "Pack download was not served.")
            require(not any(path.endswith("-linux.zip") for path in server.paths), "Unexpected full download.")
        finally:
            stopped_http(server)
        silent = http(site, delay=2)
        try:
            run_phase("fast", silent.server_port)
        finally:
            stopped_http(silent)
        time.sleep(0.8)
        run_phase("offline", keep_port)
        server_folder, = user.glob("servers/*")
        require((server_folder / ".closed").is_file()
                and "run" not in json.loads((server_folder / "launcher.json").read_text()),
                "The offline launcher did not stop the server on close.")
        print("PASS stopped the server before closing the launcher", flush=True)
        catalog["versions"][1]["engine"] = "4.7.stable"
        (latest / "versions.json").write_text(json.dumps(catalog))
        subprocess.run(["openssl", "dgst", "-sha256", "-sign", private, "-out",
                        latest / "versions.json.sig", latest / "versions.json"], check=True)
        server = http(site)
        try:
            run_phase("full", server.server_port)
            require("/download/v0.2.0/R3D-Fishing-0.2.0-linux.zip" in server.paths, "Full download was not served.")
            run_phase("update_fetch", server.server_port, old_launcher)
            require("/download/v0.2.1/R3D-Fishing-Launcher-linux.zip" in server.paths,
                    "The launcher update was not downloaded.")
            run_phase("update_reopen", server.server_port, old_launcher)
            desktop_entry(server.server_port)
            switch_and_join(server)
            run_phase("configure_auto", server.server_port)
            for phase in ("wait", "shift", "auto"):
                run_phase(phase, server.server_port)
        finally:
            stopped_http(server)
        prefs = user / "launcher_settings.json"
        prefs.write_text(json.dumps(json.loads(prefs.read_text()) | {"start_right_away": False, "stay_open": False}))
        time.sleep(0.8)
        shutil.rmtree(user / "versions/0.2.1")
        use_catalog(site / "download/v0.2.0")
        server = http(site)
        try:
            run_phase("cache_old", server.server_port)
        finally:
            stopped_http(server)
        use_catalog(release)
        server = http(site, delay=2)
        try:
            run_phase("prefetch", server.server_port)
            ready = user / "versions/0.2.1/ready.json"
            require("/download/v0.2.1/R3D-Fishing-0.2.1.pck" in server.paths and ready.is_file()
                    and json.loads(ready.read_text())["release"]["version"] == "0.2.1",
                    "The launcher closed before the background install finished.")
            print("PASS downloaded and installed the next version in the background before the launcher closed", flush=True)
        finally:
            stopped_http(server)
        print("RESULT launcher seamless start and switch tests ok", flush=True)
    except (RuntimeError, subprocess.TimeoutExpired):
        for log in user.glob("servers/*/server.log"):
            print(log.read_text(), end="")
        raise
    finally:
        for folder in user.glob("servers/*"):
            (folder / ".stop").touch()
        clean_children()
PY
