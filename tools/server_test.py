#!/usr/bin/env python3
"""A real server with several separate players on it."""
import json, os, pathlib, shutil, signal, socket, subprocess, sys, tempfile, threading, time, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
PORT = 29894
tmp = pathlib.Path(tempfile.mkdtemp(prefix="fishing-server-"))
home, meet = tmp / "server", tmp / "meet"
meet.mkdir(parents=True)
bad = 0
log = []


def check(ok, what):
    global bad
    print(("PASS  " if ok else "FAIL  ") + what, flush=True)
    bad += not ok


def start():
    p = subprocess.Popen(["nice", "-n", "19", str(ROOT / "tools/server.sh"), str(home)], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
    threading.Thread(target=lambda: [log.append(l.rstrip()) for l in p.stdout], daemon=True).start()
    return p


def until(test, seconds=30):
    end = time.time() + seconds
    while time.time() < end:
        if test():
            return True
        time.sleep(0.1)
    return False


def said(part):
    return any(part in l for l in log)


def ask(raw=b"fishing?"):
    with socket.create_connection(("127.0.0.1", PORT), 3) as s:
        s.settimeout(5)
        s.sendall(raw)
        got = b""
        while True:
            try:
                d = s.recv(4096)
            except (TimeoutError, ConnectionError):
                break
            if not d:
                break
            got += d
        return got


def player(who, *extra, address=None):
    return subprocess.Popen(["nice", "-n", "19", "godot", "--headless", "--audio-driver", "Dummy", "--path", str(ROOT), "res://tests/client.tscn", "--", f"--who={who}", f"--address={address or f'127.0.0.1:{PORT}'}", f"--meet={meet}", f"--save={tmp}/{who}.json", f"--mods={tmp}/{who}_mods", *extra], stdout=open(tmp / f"{who}.log", "w"), stderr=subprocess.STDOUT)


def report(*names):
    global bad
    for who in names:
        print(f"-- {who}")
        for l in (tmp / f"{who}.log").read_text().splitlines():
            if l.startswith(("PASS", "FAIL")) or "SCRIPT ERROR" in l or l.startswith("          at:"):
                print("  " + l)
                bad += l.startswith("FAIL") or "SCRIPT ERROR" in l


server = None
try:
    # A new folder sets itself up.
    server = start()
    check(until(lambda: said("is open on port 9894"), 60), "a new folder becomes a server")
    server.stdin.write("stop\n"); server.stdin.flush()
    check(server.wait(20) == 0, "stop closes it")
    conf = json.loads((home / "server.json").read_text())
    check(conf["max_players"] == 16 and conf["rules"]["scary"] is False, "server.json is there with every setting")
    conf.update(port=PORT, max_players=3, password="fish", admin_password="boss", name="Test Bay", message="Welcome to the test")
    conf["rules"]["growth"] = 5.0
    (home / "server.json").write_text(json.dumps(conf))
    for m in ("strawberry_bay", "party_server"):
        shutil.copytree(ROOT / "examples/mods" / m, home / "mods" / m)
    (home / "mods" / "broken").mkdir()
    (home / "mods" / "broken" / "mod.json").write_text("{ this isn't json")
    log.clear()
    server = start()
    check(until(lambda: said(f"open on port {PORT}, up to 3"), 60), "with its own name, port and player limit")
    check(until(lambda: said("Strawberry Bay 1.0") and said("Party Server 1.0")), "mods loaded, the broken one skipped")
    card = json.loads(ask())
    check(card["name"] == "Test Bay" and card["max"] == 3 and card["locked"] and card["players"] == 0 and len(card["mods"]) == 2, f"answers the server list: {card['players']}/{card['max']}")
    check(ask(b"GET / HTTP/1.1\r\n\r\n") == b"", "says nothing to anything else")
    server.stdin.write("time\n"); server.stdin.flush(); time.sleep(3); server.stdin.write("time\n"); server.stdin.flush(); time.sleep(0.5)
    people = [player("anna"), player("ben"), player("cleo", "--name=Anna"), player("dora")]
    seen = until(lambda: (lambda c: c["players"] == 3)(json.loads(ask() or b'{"players": 0}')), 90)
    check(seen, "the list shows 3 of 3")
    for p in people:
        try:
            p.wait(200)
        except subprocess.TimeoutExpired:
            p.kill(); check(False, "a player got stuck")
    report("anna", "ben", "cleo", "dora")
    check(until(lambda: json.loads(ask())["players"] == 0, 20), "everyone left")
    server.stdin.write("say anyone?\nlist\nnonsense\nsave\n"); server.stdin.flush()
    check(until(lambda: said("0 of 3") and said("No such command") and said("Saved")), "the console answers")
    server.send_signal(signal.SIGTERM)
    check(server.wait(20) == 0 and said("Saving and closing"), "a service stopping it still saves first")
    check((home / "world.sav").stat().st_size > 100 and len(list((home / "players").glob("*.json"))) >= 2 and json.loads((home / "bans.json").read_text()), "world, packs and bans are on disk")
    check(not any(t in (home / "players").iterdir().__next__().name for t in ("anna", "ben")), "packs are filed under keys, not names")
    log.clear()
    server = start()
    until(lambda: said("open on port"), 60)
    (meet / "x").touch()
    p = player("later"); p.wait(90); report("later")
    # And through a website.
    door = subprocess.Popen([sys.executable, str(ROOT / "tools/web_door.py"), str(PORT + 1), str(PORT)], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    try:
        door.stdout.readline()
        card = json.loads(urllib.request.urlopen(f"http://127.0.0.1:{PORT + 1}/play", timeout=5).read())
        check(card["name"] == "Test Bay", "the web door says who's there")
        for who in ("webby", "late_webby"):
            p = player(who, address=f"ws://127.0.0.1:{PORT + 1}/play"); p.wait(120); report(who)
        check(until(lambda: json.loads(ask())["players"] == 0, 20), "and everyone is gone again")
    finally:
        door.terminate()
        left = door.communicate(timeout=10)[0]
        check("Traceback" not in left, f"the web door had no trouble {left[-400:]}")
    server.stdin.write("stop\n"); server.stdin.flush(); server.wait(20)
    errors = [l for l in log if "SCRIPT ERROR" in l]
    check(not errors, f"no script errors on the server {errors[:3]}")
finally:
    if server and server.poll() is None:
        server.kill()
    (pathlib.Path(tempfile.gettempdir()) / "fishing-server-last.log").write_text("\n".join(log))
    shutil.rmtree(tmp, ignore_errors=True)
print("RESULT", "ok" if not bad else f"{bad} failed")
sys.exit(bool(bad))
