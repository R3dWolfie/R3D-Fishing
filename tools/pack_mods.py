#!/usr/bin/env python3
"""Turns a folder of mods into a mod list anyone can add in the game.

    tools/pack_mods.py my_mods/ out/ --name "My mods"

Upload everything in out/ to any web space (GitHub Pages works) and give people
the address of out/mods.json."""
import argparse, hashlib, json, pathlib, re, zipfile

KEEP = {".json", ".gd", ".md", ".txt", ".png"}
a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
a.add_argument("mods", type=pathlib.Path)
a.add_argument("out", type=pathlib.Path)
a.add_argument("--name", default="Mods")
o = a.parse_args()
o.out.mkdir(parents=True, exist_ok=True)
found = []
for home in sorted(p for p in o.mods.iterdir() if (p / "mod.json").is_file()):
    mod = json.loads((home / "mod.json").read_text())
    if not re.fullmatch(r"[a-z0-9_]{1,40}", mod.get("id", "")):
        raise SystemExit(f"{home}: the id may only have a-z, 0-9 and _")
    files = [f for f in sorted(home.rglob("*")) if f.is_file() and f.suffix.lower() in KEEP and not any(x.startswith(".") for x in f.relative_to(home).parts)]
    zip_path = o.out / f"{mod['id']}-{re.sub(r'[^A-Za-z0-9._-]', '_', str(mod.get('version', '1')))}.zip"
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
        for f in files:
            info = zipfile.ZipInfo(str(f.relative_to(home)).replace("\\", "/"))      # no dates, so the same mod packs the same
            info.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(info, f.read_bytes())
    data = zip_path.read_bytes()
    found.append({**{k: str(mod.get(k, "")) for k in ("id", "name", "version", "author", "about")}, "url": zip_path.name,
                  "sha256": hashlib.sha256(data).hexdigest(), "size": len(data), "scripts": any(f.suffix == ".gd" for f in files)})
    print(f"{mod['id']} {mod.get('version', '1')}  {len(files)} files, {len(data)} bytes")
(o.out / "mods.json").write_text(json.dumps({"name": o.name, "mods": found}, indent=1) + "\n")
print(f"{len(found)} mods in {o.out / 'mods.json'}")
