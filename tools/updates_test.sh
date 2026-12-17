#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
export XDG_DATA_HOME="$PWD/.codex_home"
mkdir -p "$XDG_DATA_HOME"

python3 - <<'PY'
import hashlib
import http.server
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import tempfile
import threading
import time


LIMITS = ["timeout", "120", "nice", "-n", "19", "taskset", "-c", "16-19"]


def run(args, extra_env=None, program="godot"):
    log = root / "godot.log"
    with log.open("w") as output:
        result = subprocess.run(LIMITS + [program, "--headless", "--audio-driver", "Dummy"] + args,
                                stdout=output, stderr=output, env=os.environ | (extra_env or {}))
    output = log.read_text()
    if result.returncode or re.search(r"^(SCRIPT ERROR|ERROR: (?!\d+ resources still in use at exit)|FAIL:)", output, re.M):
        raise RuntimeError(output)
    return output


def signed_fixture(case):
    version = {"same": "0.2.0", "older": "0.1.9", "crash": "0.11.0", "bad": "0.11.0"}.get(case, "0.10.0")
    pack = (root / (version + ".pck")).read_bytes() if case in pack_cases else b"test pack"
    manifest = {
        "version": version,
        "engine": "99.0.stable" if case == "engine" else engine,
        "notes": "Test notes",
        "pck": {"name": "test.pck", "size": len(pack), "sha256": hashlib.sha256(pack).hexdigest()},
        "full": {"linux": "game-linux.zip", "windows": "game-windows.zip"},
    }
    if case == "hash":
        manifest["pck"]["sha256"] = "0" * 64
    if case == "size":
        manifest["pck"]["size"] -= 1
    if case == "huge":
        manifest["pck"]["size"] = 500_000_001
    if case.startswith("name-"):
        manifest["pck"]["name"] = {
            "name-slash": "../escape.pck", "name-backslash": "a\\b.pck",
            "name-dots": "foo..pck", "name-empty": "", "name-odd": "a%2fb.pck",
        }[case]
    if case == "full-name":
        manifest["full"]["linux"] = "../game.zip"
    body = json.dumps(manifest).encode()
    if case == "large-list":
        body += b" " * (64 * 1024)
    source = root / "manifest"
    source.write_bytes(body)
    signature = subprocess.check_output(["openssl", "dgst", "-sha256", "-sign", str(private), str(source)])
    if case == "signature":
        body = b"untrusted bytes"
    return case, body, signature, pack


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *_args):
        pass

    def do_GET(self):
        case, body, signature, pack = self.server.fixture
        if case == "stall":
            time.sleep(6)
            return
        if case == "manual" and not self.path.startswith("/files/"):
            self.send_response(302)
            self.send_header("Location", "/files" + self.path)
            self.end_headers()
            return
        if case == "redirect":
            self.send_response(302)
            self.send_header("Location", "http://localhost:%d/latest.json" % self.server.server_port)
            self.end_headers()
            return
        name = self.path.removeprefix("/files/").lstrip("/")
        payload = {"latest.json": body, "latest.json.sig": signature, "test.pck": pack}.get(name)
        if payload is None:
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        if case == "half" and name == "test.pck":
            payload = payload[:len(payload) // 2]
        try:
            self.wfile.write(payload)
        except (BrokenPipeError, ConnectionResetError):
            pass


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def wait_for(predicate, message):
    end = time.monotonic() + 15
    while time.monotonic() < end:
        result = predicate()
        if result:
            return result
        time.sleep(0.05)
    raise RuntimeError(message + "\n" + (root / "godot.log").read_text())


def process_gone(pid):
    try:
        return Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[0] == "Z"
    except FileNotFoundError:
        return True


def run_case(case, fixture=None, address=None, extra=(), extra_env=None, program=None):
    if fixture:
        server.fixture = signed_fixture(fixture)
    run(["--", "--case=" + case, "--updates=" + (address or url),
         "--updates-key=" + str(public), *extra], extra_env, program or installed)


def forget_ready():
    (updates / "ready.json").unlink(missing_ok=True)


def boot(mode, want):
    boot_log.unlink(missing_ok=True)
    run(["--max-fps", "73", "--language", "fr", "--",
         "--updates=" + url, "--updates-key=" + str(public), "--keep=fish with spaces",
         "--boot=" + mode, "--boot-log=" + str(boot_log)], program=installed)
    wait_for(lambda: boot_log.exists() and boot_log.read_text(), "no boot record")
    if want.startswith("old"):
        require(boot_log.read_text().splitlines() == [want], boot_log.read_text())
        return
    lines = boot_log.read_text().splitlines()
    match = re.fullmatch(r"new ([0-9.]+) pid (\d+) arguments kept", lines[0] if lines else "")
    require(match and match[1] == want, "wrong boot record: " + str(lines))
    wait_for(lambda: process_gone(int(match[2])), "updated copy did not exit")
    lines = boot_log.read_text().splitlines()
    expected = 2 if mode in ("linger", "advance") else 1
    require(len(lines) == expected, "boot repeated or failed: " + str(lines))
    if mode == "linger":
        require(lines[1] == "trial cleared while running", lines[1])
    if mode == "advance":
        require(lines[1] == "prepared the next version", lines[1])


with tempfile.TemporaryDirectory(prefix="updates-test-", dir=os.environ["XDG_DATA_HOME"]) as work:
    root = Path(work)
    updates = root / "data" / "updates"
    boot_log = root / "boot.log"
    private = root / "key.pem"
    public = root / "key.pub"
    subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:4096",
                    "-out", str(private)], check=True, stderr=subprocess.DEVNULL)
    subprocess.run(["openssl", "pkey", "-in", str(private), "-pubout", "-out", str(public)], check=True)
    run(["--path", ".", "--import"])
    output = run(["--path", ".", "res://tests/updater.tscn", "--", "--save=" + str(root / "save.json"),
                  "--build-packs=" + str(root)])
    engine = re.search(r"Godot Engine v(\d+\.\d+(?:\.\d+)?\.[a-z0-9]+)", output)[1]
    print("Built three test packs with PCKPacker on " + engine, flush=True)
    installed = root / "fixture"
    shutil.copy2(shutil.which("godot"), installed)
    (root / "0.2.0.pck").rename(installed.with_suffix(".pck"))
    pack_cases = {"manual", "automatic", "prepare", "crash", "bad"}
    with http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server, socket.socket() as offline:
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            url = f"http://127.0.0.1:{server.server_port}/"
            offline.bind(("127.0.0.1", 0))
            run(["--", "--case=off", "--updates-key=" + str(public)], program=installed)
            run_case("off", address="http://localhost:1234/")
            run_case("off", address="http://127.0.0.1:1234@localhost/")
            run_case("off", extra=("--server=",))
            run_case("off", extra_env={"SteamAppId": "1"})
            run_case("off", extra_env={"SteamGameId": "1"})
            print("PASS disabled startup and rejected test addresses", flush=True)
            run_case("manual", "manual")
            forget_ready()
            shutil.rmtree(updates / "0.10.0")
            run_case("automatic", "automatic")
            forget_ready()
            shutil.rmtree(updates / "0.10.0")
            print("PASS newer() and manual and automatic downloads with redirects", flush=True)
            for case in ("same", "older", "signature", "hash", "size", "half", "huge", "large-list",
                         "name-slash", "name-backslash", "name-dots", "name-empty", "name-odd", "full-name",
                         "engine", "stall", "redirect"):
                run_case(case, case)
                print("PASS " + case, flush=True)
            run_case("offline", address=f"http://127.0.0.1:{offline.getsockname()[1]}/")
            print("PASS offline server", flush=True)

            run_case("prepare", "prepare")
            stale = updates / "0.2.0"
            stale.mkdir()
            (stale / "fixture.pck").write_bytes(b"stale")
            abandoned = updates / "download-2147483647.part"
            abandoned.write_bytes(b"abandoned")
            os.utime(abandoned, (1, 1))
            boot("linger", "0.10.0")
            require(not stale.exists(), "stale version folder survived")
            require(not abandoned.exists(), "abandoned download survived")
            print("PASS installed copy launched the update once, kept both kinds of arguments, and cleared the trial after eight seconds", flush=True)
            boot("quit", "0.10.0")
            require(not (updates / "trying.json").exists(), "normal quit left a trial marker")
            print("PASS normal quit cleared the trial", flush=True)

            forget_ready()
            shutil.rmtree(updates / "0.10.0")
            boot("restart", "0.10.0")
            require(not (updates / "trying.json").exists(), "restart left a trial marker")
            print("PASS restart() launched the downloaded pack", flush=True)

            server.fixture = signed_fixture("crash")
            boot("advance", "0.10.0")
            require((updates / "0.11.0/fixture").is_file(), "updated copy did not stage its successor")
            print("PASS a running update prepared its successor", flush=True)
            boot("crash", "0.11.0")
            require((updates / "trying.json").exists(), "crash cleared its trial")
            boot("fallback", "0.10.0")
            require(not (updates / "0.11.0").exists(), "crashed version folder survived")
            require(not (updates / "trying.json").exists(), "rollback left a trial marker")
            run_case("bad", "bad", program=updates / "0.10.0/fixture")
            print("PASS crashed copy was removed, the last working update ran, and the bad version was refused", flush=True)

            (updates / "ready.json").write_text('{"version":"0.10.0"}')
            boot("fallback", "0.10.0")
            print("PASS incomplete ready.json did not hide the working update", flush=True)
            pack = updates / "0.10.0/fixture.pck"
            data = pack.read_bytes()
            pack.write_bytes(bytes([data[0] ^ 1]) + data[1:])
            boot("fallback", "old FAILED")
            require(not pack.exists(), "tampered pack survived")
            print("PASS boot rejected a tampered pack", flush=True)
            run_case("prepare", "prepare")
            with (updates / "0.10.0/fixture").open("ab") as program:
                program.write(b"oversized")
            boot("fallback", "old FAILED")
            require(not (updates / "0.10.0").exists(), "mismatched executable survived")
            print("PASS boot rejected a mismatched executable size", flush=True)
            shutil.rmtree(updates)
            boot("fallback", "old IDLE")
            print("PASS deleting updates returned to the installed copy", flush=True)
        finally:
            server.shutdown()
PY
