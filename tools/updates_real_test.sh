#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
export XDG_DATA_HOME="$PWD/.codex_home"

python3 - <<'PY'
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import ctypes
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
from tempfile import TemporaryDirectory
import threading
import time
from zipfile import ZipFile


PROBE = r'''
extends Node

var _mode := ""
var _version := ""
var _gate := ""


func _enter_tree() -> void:
	_mode = _arg("--update-test=")
	if _mode.is_empty() or Updates.relaunching:
		return
	_version = ProjectSettings.get_setting("application/config/version")
	_gate = _arg("--update-test-gate=")
	if _mode == "handoff" and _version == "0.2.1":
		var until := Time.get_ticks_msec() + 15_000
		while not FileAccess.file_exists(_gate) and Time.get_ticks_msec() < until:
			OS.delay_msec(20)
	_run.call_deferred()


func _run() -> void:
	Engine.max_fps = 60
	get_tree().create_timer(20.0, true, false, true).timeout.connect(func() -> void: _finish(false, "test timed out"))
	if not OS.has_feature("template") or DisplayServer.get_name() != "headless":
		_finish(false, "export or headless mode missing")
		return
	if "--keep=fish with spaces" not in OS.get_cmdline_user_args():
		_finish(false, "lost the user argument")
		return
	var path := OS.get_executable_path()
	print("TEST RUN ", _version, " pid ", OS.get_process_id(), " ", path)
	if _mode in ["fetch", "bad"]:
		Updates.look()
		while Updates.state in [Updates.State.LOOKING, Updates.State.FOUND, Updates.State.DOWNLOADING]:
			await get_tree().process_frame
		var expected := Updates.State.READY if _mode == "fetch" else Updates.State.NEWEST
		_finish(Updates.state == expected, "update state %s %s" % [Updates.State.keys()[Updates.state], Updates.error])
	elif _mode == "handoff":
		if _version != "0.2.1" or not FileAccess.file_exists(_gate) or not FileAccess.file_exists("user://updates/trying.json"):
			_finish(false, "updated trial did not start")
			return
		if Save.money != 731 or Save.token.length() < 32:
			_finish(false, "updated copy did not load the test save")
			return
		await get_tree().create_timer(8.3, true, false, true).timeout
		_finish(not FileAccess.file_exists("user://updates/trying.json"), "trial cleared while running")
	elif _mode == "crash" and _version == "0.2.1":
		if not FileAccess.file_exists("user://updates/trying.json"):
			_finish(false, "crash was outside the trial")
			return
		var record := FileAccess.open(_arg("--update-test-crash="), FileAccess.WRITE)
		if record == null:
			_finish(false, "could not record the crash")
			return
		record.store_string(JSON.stringify({"pid": OS.get_process_id(), "path": path}))
		record.close()
		OS.kill(OS.get_process_id())
	else:
		_finish(_version == "0.2.0", "installed copy ran")


func _finish(ok: bool, message: String) -> void:
	print("TEST ", "PASS " if ok else "FAIL ", message)
	get_tree().quit(0 if ok else 1)


static func _arg(prefix: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""
'''


class Handler(SimpleHTTPRequestHandler):
    def log_message(self, *_args):
        pass


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def wait_for(predicate, log, seconds=25):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        result = predicate()
        if result:
            return result
        time.sleep(0.05)
    raise RuntimeError("Timed out waiting for the test game.\n" + log.read_text())


def exited(pid):
    try:
        finished, status = os.waitpid(pid, os.WNOHANG)
    except ChildProcessError:
        return pid in outcomes
    if finished:
        outcomes[pid] = status
    return finished == pid


def run_game(mode):
    log = work / f"{mode}.log"
    cmd = ["timeout", "120", "nice", "-n", "19", "taskset", "-c", "16-19",
           str(installed), "--headless", "--audio-driver", "Dummy", "--quit-after", "2400", "--",
           f"--save={save}", f"--mods={mods}", f"--updates=http://127.0.0.1:{server.server_port}/",
           f"--update-test={mode}", f"--update-test-gate={gate}", f"--update-test-crash={crash_record}",
           "--keep=fish with spaces"]
    with log.open("w") as output:
        result = subprocess.run(cmd, cwd=project, env=env, stdout=output, stderr=output)
    require(result.returncode == 0, log.read_text())
    return log


def logged_copy(log, version, program):
    records = re.findall(r"^TEST RUN ([\d.]+) pid (\d+) (.+)$", log.read_text(), re.M)
    if not records:
        return None
    require(len(records) == 1 and records[0][0] == version and Path(records[0][2]) == program,
            log.read_text())
    return int(records[0][1])


def check_log(log, ending):
    output = log.read_text()
    require("TEST PASS " + ending in output and
            not re.search(r"^(SCRIPT ERROR|ERROR: (?!\d+ resources still in use at exit)|TEST FAIL)", output, re.M),
            output)


root = Path.cwd()
# Reap the detached game copies after their launcher exits.
require(ctypes.CDLL(None, use_errno=True).prctl(36, 1, 0, 0, 0) == 0, "could not track test game copies")
outcomes = {}
with TemporaryDirectory(prefix="fishing-updates-real-", dir="/tmp") as temporary:
    work = Path(temporary)
    project = work / "project"
    files = subprocess.check_output(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"])
    for name in set(os.fsdecode(files).split("\0")) - {""}:
        source = root / name
        if source.is_file():
            target = project / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
    private = work / "key.pem"
    public = project / "assets/update_key.pub"
    subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:4096",
                    "-out", str(private)], check=True, stderr=subprocess.DEVNULL)
    subprocess.run(["openssl", "pkey", "-in", str(private), "-pubout", "-out", str(public)], check=True)

    data = project / ".codex_home"
    template_dir = data / "godot/export_templates"
    template_dir.mkdir(parents=True)
    for source in (root / ".codex_home/godot/export_templates", Path.home() / ".local/share/godot/export_templates"):
        for template in sorted(source.glob("*")):
            link = template_dir / template.name
            if template.is_dir() and not link.exists():
                link.symlink_to(template.resolve(), target_is_directory=True)

    # The release checker uses a fixed temporary save. Keep this run's save in its own folder.
    checker = project / "tools/check.sh"
    checker.write_text(checker.read_text().replace("/tmp/fishing-check", str(work / "fishing-check")))
    (project / "src/update_test_probe.gd").write_text(PROBE)
    config = project / "project.godot"
    source = config.read_text().replace(
        'Updates="*res://src/updater.gd"\n',
        'Updates="*res://src/updater.gd"\nUpdateTestProbe="*res://src/update_test_probe.gd"\n',
    )
    env = os.environ | {"XDG_DATA_HOME": str(data)}
    for version in ("0.2.0", "0.2.1"):
        config.write_text(re.sub(r'^config/version="[^"]+"', f'config/version="{version}"', source, flags=re.M))
        output = work / version
        print(f"Building {version} with tools/release.py and the official templates", flush=True)
        subprocess.run([project / "tools/release.py", "build", "--dirty", "--key", private, "--out", output],
                       cwd=project, env=env, check=True)
    installed_dir = work / "installed"
    with ZipFile(work / "0.2.0/R3D-Fishing-0.2.0-linux.zip") as archive:
        archive.extractall(installed_dir)
    installed = installed_dir / "R3D Fishing/R3D Fishing.x86_64"
    installed.chmod(0o755)
    updates = data / "R3D Fishing/updates"
    ready = updates / "ready.json"
    trying = updates / "trying.json"
    version_dir = updates / "0.2.1"
    updated = version_dir / installed.name
    pack = version_dir / "R3D Fishing.pck"
    save = work / "player-save.json"
    mods = work / "local-mods"
    gate = work / "open-gate"
    crash_record = work / "crash.json"

    with ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=work / "0.2.1")) as server:
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            log = run_game("fetch")
            check_log(log, "update state READY")
            require(logged_copy(log, "0.2.0", installed), log.read_text())
            require(json.loads(ready.read_text())["version"] == "0.2.1", "wrong ready version")
            require(pack.read_bytes() == (work / "0.2.1/R3D-Fishing-0.2.1.pck").read_bytes(), "wrong pack")
            require(os.access(updated, os.X_OK) and updated.read_bytes() == installed.read_bytes(), "wrong executable copy")
            print("PASS official 0.2.0 downloaded and staged 0.2.1 beside an executable copy", flush=True)

            # Stop the new copy before Save starts, leaving only the old copy able to touch this fixture.
            if mods.exists():
                mods.rmdir()
            original = b'{"money":731}\n'
            save.write_bytes(original)
            before = save.stat()
            try:
                log = run_game("handoff")
                after = save.stat()
                require(save.read_bytes() == original and (before.st_ino, before.st_mtime_ns, before.st_atime_ns) ==
                        (after.st_ino, after.st_mtime_ns, after.st_atime_ns), "handoff process touched the save")
                require(not mods.exists(), "handoff process created the mods folder")
                print("PASS handing-over process left the save and mods folder alone", flush=True)
            finally:
                gate.touch()
            pid = wait_for(lambda: logged_copy(log, "0.2.1", updated), log)
            wait_for(lambda: exited(pid), log)
            check_log(log, "trial cleared while running")
            require(not trying.exists() and (version_dir / "good.json").is_file(), "trial did not confirm")
            require(json.loads(save.read_text()).get("token"), "updated copy did not write the missing token")
            print("PASS official 0.2.1 ran from its own folder, kept the user argument, and cleared trying.json", flush=True)

            log = run_game("crash")
            wait_for(lambda: crash_record.exists() and crash_record.read_text(), log)
            crash = json.loads(crash_record.read_text())
            pid = crash["pid"]
            require(Path(crash["path"]) == updated, "wrong executable crashed")
            wait_for(lambda: exited(pid), log)
            status = outcomes[pid]
            require(os.WIFSIGNALED(status) and os.WTERMSIG(status) == signal.SIGKILL, "copy did not crash")
            require(trying.is_file(), "crashed copy cleared its trial")
            log = run_game("bad")
            require(logged_copy(log, "0.2.0", installed), log.read_text())
            check_log(log, "update state NEWEST")
            require(not trying.exists() and not version_dir.exists(), "rollback did not clean up")
            require(json.loads((updates / "bad.json").read_text()).get("0.2.1"), "missing bad version")
            print("PASS broken 0.2.1 fell back to official 0.2.0 and was refused on the next check", flush=True)
        finally:
            gate.touch()
            server.shutdown()
PY
