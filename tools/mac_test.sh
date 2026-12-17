#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
export XDG_DATA_HOME="$PWD/.test_home"
exec python3 - "$@" <<'PY'
import argparse
from functools import partial
import hashlib
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import plistlib
import shutil
import socket
import subprocess
import sys
from tempfile import TemporaryDirectory
import threading
import time


parser = argparse.ArgumentParser()
parser.add_argument("fixture", type=Path, help="Output of tools/launcher_test.sh --mac-fixture")
parser.add_argument("logs", type=Path, help="Folder for logs and pictures")
parser.add_argument("--editor", type=Path, required=True, help="Verified Godot 4.8 editor executable")
parser.add_argument("--screenshots", action="store_true", help="Use the runner's desktop for 15 seconds per app")
args = parser.parse_args()
if sys.platform != "darwin":
    parser.error("Run this script on a Mac.")
fixture = args.fixture.resolve()
logs = args.logs.resolve()
logs.mkdir(parents=True, exist_ok=True)
game = "R3D Fishing"
launcher = game + " Launcher"
mic = "So people near you in the game can hear you"


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def exe(app):
    return app / "Contents/MacOS" / app.stem


def check_app(app, identifier, version, allow_unsigned=False):
    program = exe(app)
    require(os.access(program, os.X_OK), f"{program} lost its executable bit.")
    slices = subprocess.check_output(["/usr/bin/lipo", "-archs", program], text=True).split()
    require(set(slices) == {"arm64", "x86_64"}, f"Unexpected slices in {program}: {slices}")
    contents = app / "Contents"
    plist = plistlib.loads((contents / "Info.plist").read_bytes())
    require(plist["CFBundleExecutable"] == program.name and plist["CFBundleName"] == program.name
            and plist["CFBundleDisplayName"] == program.name
            and plist["CFBundleIdentifier"] == identifier
            and plist["CFBundleVersion"] == version and plist["CFBundleShortVersionString"] == version
            and plist["NSMicrophoneUsageDescription"] == mic
            and plist["LSApplicationCategoryType"] == "public.app-category.games"
            and (contents / "Resources" / plist["CFBundleIconFile"]).is_file(),
            f"Unexpected Info.plist in {app}.")
    result = subprocess.run(["/usr/bin/codesign", "--verify", "--deep", "--strict", app],
                            capture_output=True, text=True)
    if result.returncode:
        require(allow_unsigned and not (contents / "_CodeSignature").exists(), result.stderr)
        print(f"NOTE {app.name} could not be signed again. The game still started with its original executable.")
    else:
        print(f"PASS verified the universal app, metadata and ad-hoc signature: {app}")


def fingerprint(path):
    digest = hashlib.sha256()
    with path.open("rb") as file:
        for chunk in iter(lambda: file.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.digest()


class Handler(SimpleHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def do_GET(self):
        self.server.paths.append(self.path)
        if self.path == "/latest/download/versions.json":
            time.sleep(0.25)
        if self.path == "/latest/download/versions.json.sig" and self.server.bad_signature:
            data = (fixture / self.path.lstrip("/")).read_bytes()
            self.send_response(200)
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data[:-1] + bytes([data[-1] ^ 1]))
            return
        super().do_GET()


def wait_for(check, seconds):
    until = time.monotonic() + seconds
    while time.monotonic() < until:
        if check():
            return True
        time.sleep(0.1)
    return False


with TemporaryDirectory(prefix="r3d-mac-") as directory:
    work = Path(directory).resolve()
    home = work / "test home"
    home.mkdir()
    env = os.environ | {"HOME": str(home), "XDG_DATA_HOME": os.environ["XDG_DATA_HOME"]}
    user = home / "Library/Application Support" / game
    user.mkdir(parents=True)
    (user / "launcher-test-save.json").write_text('{"test": true}')
    # macOS has no taskset. Bound the tests by time and give them a low priority.
    editor_version = subprocess.check_output(
        ["nice", "-n", "19", args.editor.resolve(), "--headless", "--audio-driver", "Dummy", "--version"],
        env=env, text=True, timeout=120).strip()
    require(editor_version.startswith("4.8.stable."), f"Unexpected editor version: {editor_version}")
    print(f"PASS official Godot {editor_version} on {os.uname().machine}")
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as tcp, socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as udp:
        tcp.bind(("127.0.0.1", 0))
        port = tcp.getsockname()[1]
        udp.bind(("127.0.0.1", port))

    def unpack_launcher(version):
        download = fixture / "download" / f"v{version}" / "R3D-Fishing-Launcher-macos.zip"
        dest = work / f"downloaded launcher {version}"
        subprocess.run(["/usr/bin/ditto", "-x", "-k", download, dest], check=True)
        app = dest / (launcher + ".app")
        # The launcher only reads this bundle when making the game.
        app.chmod(0o555)
        return app

    app = unpack_launcher("0.2.1")
    old = unpack_launcher("0.2.0")
    check_app(app, "com.r3dwolfie.r3dfishing.launcher", "1.0.1")
    source_hashes = [fingerprint(file) for file in
                     (exe(app), app / "Contents/Info.plist", app / "Contents/Resources" / (launcher + ".pck"))]

    def mirror(bad_signature=False, bind=0):
        server = ThreadingHTTPServer(("127.0.0.1", bind), partial(Handler, directory=fixture))
        server.paths = []
        server.bad_signature = bad_signature
        threading.Thread(target=server.serve_forever, daemon=True).start()
        return server

    def stop_mirror(server):
        server.shutdown()
        server.server_close()

    def options(http_port):
        return [f"--updates=http://127.0.0.1:{http_port}/", f"--updates-key={fixture / 'test-key.pub'}"]

    def phase(name, http_port, source=app):
        probe = work / f"{name} result.json"
        log = logs / f"{name}.log"
        command = ["nice", "-n", "19", exe(source), "--headless", "--audio-driver", "Dummy", "--",
                   "--launcher-test", "--launcher-probe", f"--phase={name}", f"--probe-file={probe}",
                   "--keep=fish with spaces", f"--server-test-port={port}", *options(http_port)]
        with log.open("w") as output:
            result = subprocess.run(command, env=env, stdout=output, stderr=output, timeout=95)
        if name == "update_reopen":
            require(wait_for(lambda: probe.exists() and probe.read_text() == "updated", 35), log.read_text())
            # The updated copy writes its last lines when it closes.
            wait_for(lambda: "RESULT launcher update ok" in log.read_text(), 15)
        text = log.read_text()
        print(text, end="", flush=True)
        require(result.returncode == 0 and "FAIL " not in text and "SCRIPT ERROR" not in text
                and ("PASS " in text or "RESULT " in text), f"{name} failed. See {log}.")

    def crash_report():
        time.sleep(5)
        reports = sorted(Path("/Users").glob("*/Library/Logs/DiagnosticReports/*.ips"), key=lambda f: f.stat().st_mtime)
        reports += sorted(home.glob("Library/Logs/DiagnosticReports/*.ips"))
        if not reports:
            return "no crash report"
        shutil.copy2(reports[-1], logs / "crash.ips")
        return reports[-1].read_text()[:6000]

    def screenshot(label, program, http_port, seconds=15, options_first=(), may_quit=False):
        log = logs / f"{label}-window.log"
        with log.open("w") as output:
            run = subprocess.Popen(["nice", "-n", "19", program, "--audio-driver", "Dummy",
                                    "--windowed", "--max-fps", "30", *options_first, "--", *options(http_port)],
                                   env=env, stdout=output, stderr=output)
            try:
                try:
                    run.wait(timeout=seconds)
                except subprocess.TimeoutExpired:
                    pass
                else:
                    problem = f"{label} quit with {run.returncode} before {seconds} seconds. See {log}."
                    if not may_quit:
                        raise RuntimeError(problem)
                    print(f"NOTE {problem}\n{crash_report()}")
                    return False
                photo = logs / f"{label}.png"
                subprocess.run(["/usr/sbin/screencapture", "-x", photo], check=True, timeout=15)
                require(photo.is_file() and photo.stat().st_size > 0, f"Missing {photo}.")
                require("SCRIPT ERROR" not in log.read_text(), f"Script error in {log}.")
                print(f"PASS {label} ran with a window for {seconds} seconds. Saved {photo.name}.")
                return True
            finally:
                if run.poll() is None:
                    run.terminate()
                    try:
                        run.wait(timeout=10)
                    except subprocess.TimeoutExpired:
                        run.kill()
                        run.wait(timeout=5)

    try:
        server = mirror(bad_signature=True)
        try:
            phase("bad_signature", server.server_port)
        finally:
            stop_mirror(server)

        server = mirror()
        http_port = server.server_port
        installed = user / "versions/0.2.1" / (game + ".app")
        try:
            phase("online", http_port)
            require("/download/v0.2.1/R3D-Fishing-0.2.1.pck" in server.paths
                    and "/download/v0.2.1/R3D-Fishing-0.2.1-macos.zip" not in server.paths
                    and "/download/v0.2.0/R3D-Fishing-0.2.0-macos.zip" in server.paths
                    and not any("/v0.1.9/" in path for path in server.paths),
                    "The launcher downloaded the wrong assets.")
            check_app(installed, "com.r3dwolfie.r3dfishing", "0.2.1", allow_unsigned=True)
            app_pack = installed / "Contents/Resources" / (game + ".pck")
            require(fingerprint(app_pack) == fingerprint(fixture / "download/v0.2.1/R3D-Fishing-0.2.1.pck")
                    and not (app_pack.parent / (launcher + ".pck")).exists(),
                    "The game's app has the wrong pack.")
            older_game = user / "versions/0.2.0" / (game + ".app")
            check_app(older_game, "com.r3dwolfie.r3dfishing", "0.2.0")
            require(source_hashes == [fingerprint(file) for file in
                                      (exe(app), app / "Contents/Info.plist", app / "Contents/Resources" / (launcher + ".pck"))],
                    "Installing the game changed the source launcher.")
        finally:
            stop_mirror(server)

        phase("offline", http_port)
        require(not older_game.exists() and installed.is_dir(), "Removed the wrong game app.")
        print("PASS reopened offline, managed the server, removed the older bundle and kept saves")

        server = mirror()
        try:
            phase("update_fetch", server.server_port, old)
            require("/download/v0.2.1/R3D-Fishing-Launcher-macos.zip" in server.paths,
                    "The launcher did not download its Mac update.")
            phase("update_reopen", server.server_port, old)
            check_app(user / "launcher_updates/1.0.1" / app.name,
                      "com.r3dwolfie.r3dfishing.launcher", "1.0.1")

            applications = home / "Applications"
            installed_launcher = applications / app.name
            installed_launcher.mkdir(parents=True)
            extra = installed_launcher / "keep.txt"
            extra.write_text("unrelated")
            phase("desktop_conflict", server.server_port)
            require(extra.read_text() == "unrelated", "Add changed an app already in Applications.")
            extra.unlink()
            installed_launcher.rmdir()
            phase("desktop_add", server.server_port)
            check_app(installed_launcher, "com.r3dwolfie.r3dfishing.launcher", "1.0.1")
            extra.write_text("unrelated")
            phase("desktop_remove", server.server_port)
            require(list(installed_launcher.iterdir()) == [extra] and extra.read_text() == "unrelated",
                    "Remove left managed files or touched unrelated files.")
            print("PASS added and removed the Applications copy and preserved unrelated files")

            if args.screenshots:
                screenshot("launcher", exe(app), server.server_port)
                # GitHub's Intel Macs are virtual, without a graphics card that can do this.
                intel = os.uname().machine == "x86_64"
                if not screenshot("game", exe(installed), server.server_port, 100, may_quit=intel) and intel:
                    screenshot("game-simple", exe(installed), server.server_port, 60,
                               ("--rendering-method", "gl_compatibility"), may_quit=True)
        finally:
            stop_mirror(server)
        print("RESULT macOS launcher integration ok", flush=True)
    finally:
        for folder in user.glob("servers/*"):
            if not (folder / ".closed").exists():
                (folder / ".stop").touch()
                wait_for(lambda: (folder / ".closed").exists(), 12)
            for file in folder.glob("*.log"):
                shutil.copy2(file, logs / file.name)
PY
