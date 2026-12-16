#!/bin/sh
# Puts a few good and bad mods on a local web server and runs tests/mods.gd.
cd "$(dirname "$0")/.."
tmp=$(mktemp -d); trap 'kill $web 2>/dev/null; rm -rf "$tmp"' EXIT
python3 tools/pack_mods.py examples/mods "$tmp/www" --name "Test list" >/dev/null
python3 - "$tmp/www" <<'P'
import hashlib, io, json, pathlib, sys, zipfile
www = pathlib.Path(sys.argv[1]); index = json.loads((www / "mods.json").read_text())
def add(id, files, sum=None):
    if isinstance(files, bytes): data = files
    else:
        b = io.BytesIO()
        with zipfile.ZipFile(b, "w") as z:
            for n, t in files.items(): z.writestr(n, t)
        data = b.getvalue()
    (www / f"{id}.zip").write_bytes(data)
    index["mods"].append({"id": id, "name": id, "version": "1", "url": f"{id}.zip", "sha256": sum or hashlib.sha256(data).hexdigest()})
add("wrong_sum", {"mod.json": '{"id": "wrong_sum"}'}, "0" * 64)
add("climber", {"mod.json": '{"id": "climber"}', "../escaped.json": "{}", "../../escaped.json": "{}"})
add("liar", {"mod.json": '{"id": "strawberry_bay"}'})
add("not_zip", b"hello")
index["mods"] += [{"id": "../evil", "url": "x", "sha256": "0" * 64}, "junk", {"id": "no_sum", "url": "x"}]
(www / "mods.json").write_text(json.dumps(index))
P
port=28431
python3 -m http.server $port --bind 127.0.0.1 --directory "$tmp/www" >/dev/null 2>&1 & web=$!
sleep 0.7
tools/test.sh mods --shop=http://127.0.0.1:$port/mods.json --mods="$tmp/mods"
