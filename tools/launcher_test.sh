#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
export XDG_DATA_HOME="$PWD/.codex_home"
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
from tempfile import TemporaryDirectory
import threading
import time
from zipfile import ZipFile


LIMITS = ["timeout", "120", "nice", "-n", "19", "taskset", "-c", "12-15"]
PROBE = r'''
extends Node

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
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
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"version": version,
		"args": Array(args), "updates": Updates.allowed(), "program": OS.get_executable_path()
	}))
	file.close()
	await get_tree().create_timer(0.7).timeout
	get_tree().quit()
'''

DRIVER = r'''
extends Node

var launcher: FishingLauncher
var mode := ""
var probe := ""
var port := 0


func _ready() -> void:
	if "--launcher-test" not in OS.get_cmdline_user_args():
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--phase="):
			mode = arg.trim_prefix("--phase=")
		elif arg.begins_with("--probe-file="):
			probe = arg.trim_prefix("--probe-file=")
		elif arg.begins_with("--server-test-port="):
			port = int(arg.trim_prefix("--server-test-port="))
	launcher = get_parent()
	run.call_deferred()


func run() -> void:
	Engine.max_fps = 60
	await get_tree().process_frame
	if not await until(func() -> bool: return not launcher.library.loading):
		fail("catalog timed out")
		return
	launcher.prefs.stay_open = true
	if mode == "online":
		await online()
	elif mode == "offline":
		await offline()
	elif mode == "full":
		await full()
	elif mode == "bad_signature":
		if check(not launcher.library.online and launcher.library.versions().is_empty(), "refused a list with a bad signature"):
			launcher.quit()
	elif mode == "update_fetch":
		await update_fetch()
	elif mode == "update_reopen" and launcher.current != "1.0.0":
		await update_reopen()


func online() -> void:
	var versions := launcher.library.versions()
	if not check(launcher.library.online and versions.size() == 2 and versions[0].version == "0.2.1"
			and versions[1].version == "0.2.0" and launcher.picked() == "0.2.1", "signed versions listed newest first"):
		return
	if not check(await launcher.install("0.2.1"), "installed 0.2.1 from its pack"):
		return
	var exe := LauncherProcesses.game_program("0.2.1")
	if not check(FileAccess.get_sha256(exe) == FileAccess.get_sha256(OS.get_executable_path()), "same engine reused the launcher executable"):
		return
	if not check(await launcher.play("0.2.1") and await probe_ok(), "played with original arguments and game updates disabled"):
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
	launcher.close_requested()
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
	if not check(remove_buttons.size() == 1, "allowed removing the version that no server uses"):
		return
	remove_buttons[0].pressed.emit()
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
	var update := LauncherLibrary.absolute(LauncherLibrary.LAUNCHERS.path_join("1.0.1"))
	if not check(launcher.current == "1.0.1" and OS.get_executable_path().get_base_dir() == update,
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
	if not await until(func() -> bool: return FileAccess.file_exists(probe)):
		return false
	var result := LauncherCatalog.read_json(probe)
	DirAccess.remove_absolute(probe)
	return result.get("version") == version and result.get("program") == LauncherProcesses.game_program(version) 		and result.get("updates") == false and "--keep=fish with spaces" in result.get("args", []) 		and "--launcher" in result.get("args", [])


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


def http(root, tamper=False):
    server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=root))
    server.paths = []
    server.tamper = tamper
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
require(ctypes.CDLL(None, use_errno=True).prctl(36, 1, 0, 0, 0) == 0, "Could not track test descendants.")
with TemporaryDirectory(prefix="r3d-launcher-") as temporary:
    work = Path(temporary)
    project = work / "project"
    shutil.copytree(root, project, ignore=shutil.ignore_patterns(
        ".git", ".godot", ".codex_home", ".codex", ".agents", ".aws", "build", "__pycache__"))
    data = project / ".codex_home"
    templates = data / "godot/export_templates"
    templates.mkdir(parents=True)
    for directory in (root / ".codex_home/godot/export_templates",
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

    checker = project / "tools/check.sh"
    checker.write_text(checker.read_text().replace("/tmp/fishing-check", str(work / "fishing-check")))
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

    env = os.environ | {"XDG_DATA_HOME": str(data), "R3D_LAUNCHER_TEST_LIMITS": "1"}
    site = work / "site"
    history = work / "history.json"
    history.write_text('{"versions": []}')
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as tcp, socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as udp:
        tcp.bind(("127.0.0.1", 0))
        port = tcp.getsockname()[1]
        udp.bind(("127.0.0.1", port))
    updater = project / "src/updater.gd"
    updater_text = updater.read_text()
    for version in ("0.2.0", "0.2.1"):
        if version == "0.2.0":
            updater.write_text(updater_text.replace('arg == "--launcher" or ', "", 1))
        else:
            updater.write_text(updater_text)
        replace_version(game, version)
        launcher_project = project / "launcher/project.godot"
        replace_version(launcher_project, "1.0.0" if version == "0.2.0" else "1.0.1")
        release = site / "download" / f"v{version}"
        print(f"Building real release {version}", flush=True)
        result = subprocess.run([project / "tools/release.py", "build", "--dirty", "--key", private,
                                 "--versions", history, "--out", release, "--notes", f"Changes in {version}"],
                                cwd=project, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        require(result.returncode == 0, result.stdout)
        require("versions.json.sig" in result.stdout and "R3D-Fishing-Launcher-windows.zip" in result.stdout,
                result.stdout)
        history = release / "versions.json"
        if version == "0.2.1":
            validation = (
                "import runpy, sys; from pathlib import Path; "
                "module = runpy.run_path('tools/release.py'); "
                "check = module['release_files']; check.__globals__['OUT'] = Path(sys.argv[1]); "
                "assert len(check('0.2.1')[1]) == 9; "
                "print('PASS verified the Linux and Windows release files for publishing')"
            )
            subprocess.run(["python3", "-c", validation, str(release)], cwd=project, env=env, check=True)

    latest = site / "latest/download"
    latest.mkdir(parents=True)
    for name in ("versions.json", "versions.json.sig"):
        shutil.copy2(release / name, latest / name)
    catalog = json.loads(history.read_text())
    require([row["version"] for row in catalog["versions"]] == ["0.2.1", "0.2.0"],
            "Release build did not preserve the previous version.")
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
    probe = work / "game arguments.json"

    def run_phase(phase, http_port, program=launcher):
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

    def stopped_http(server):
        server.shutdown()
        server.server_close()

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
        server = http(site, tamper=True)
        try:
            run_phase("online", server.server_port)
            keep_port = server.server_port
            require("/download/v0.2.1/R3D-Fishing-0.2.1.pck" in server.paths, "Pack download was not served.")
            require(not any(path.endswith("-linux.zip") for path in server.paths), "Unexpected full download.")
        finally:
            stopped_http(server)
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
        finally:
            stopped_http(server)
    except (RuntimeError, subprocess.TimeoutExpired):
        for log in user.glob("servers/*/server.log"):
            print(log.read_text(), end="")
        raise
    finally:
        for folder in user.glob("servers/*"):
            (folder / ".stop").touch()
        clean_children()
PY
