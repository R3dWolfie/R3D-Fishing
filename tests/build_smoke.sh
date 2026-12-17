#!/bin/sh
set -eu

if [ "$#" -ne 1 ]; then
	echo "Usage: tests/build_smoke.sh FOLDER" >&2
	exit 2
fi
archive=$(python3 - "$1/latest.json" <<'PY'
import json
from pathlib import Path
import re
import sys

manifest = Path(sys.argv[1])
try:
    name = json.loads(manifest.read_text(encoding="utf-8"))["full"]["linux"]
    if not re.fullmatch(r"R3D-Fishing-[0-9]+\.[0-9]+\.[0-9]+-linux\.zip", name):
        raise ValueError("wrong Linux zip name")
except (OSError, TypeError, KeyError, ValueError) as error:
    sys.exit(f"Could not find the Linux zip in {manifest}: {error}")
print(manifest.parent / name)
PY
)

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unzip -q "$archive" -d "$tmp"
game="$tmp/R3D Fishing"
if [ ! -x "$game/R3D Fishing.x86_64" ] || [ ! -s "$game/R3D Fishing.pck" ]; then
	echo "The Linux zip needs an executable and its pack." >&2
	exit 1
fi
export XDG_DATA_HOME=$PWD/.codex_home

run_smoke() {
	log="$tmp/smoke.log"
	if ! (cd "$game" &&
		timeout 120 nice -n 19 taskset -c 16-19 "$@" \
			--headless --audio-driver Dummy --quit-after 200 \
			-- --save="$tmp/$save.json") >"$log" 2>&1; then
		cat "$log" >&2
		exit 1
	fi
	# The game currently reports a resource leak during normal shutdown.
	if grep -Ei '(SCRIPT ERROR|ERROR):|missing file|file not found|failed to (load|open)' "$log" |
		grep -Ev '^ERROR: [0-9]+ resources still in use at exit' >&2; then
		exit 1
	fi
}

save=play
run_smoke "./R3D Fishing.x86_64"
echo "Linux executable ran with --quit-after 200."

# Release templates cannot run an external script. Use Godot to inspect the
# same packed scene, including map files that can be missing without an error.
cat > "$tmp/smoke.gd" <<'GD'
extends SceneTree


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	for path: String in ["assets/map/heights.bin", "assets/map/tint.bin",
			"assets/map/caves.json", "assets/map/places.json", "assets/map/cave_field.bin",
			"assets/map/cave_rock.bin", "assets/update_key.pub"]:
		var file := FileAccess.open("res://" + path, FileAccess.READ)
		if file == null or file.get_length() == 0:
			push_error("Missing or empty file at " + path)
			quit(1)
			return
	var scene: String = ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(scene) != OK:
		push_error("Could not start the game.")
		quit(1)
		return
	await scene_changed
	for frame: int in 120:
		await process_frame
	var terrain := current_scene.get_node_or_null("World/Terrain")
	var caves := current_scene.get_node_or_null("World/Caves")
	var beds := current_scene.get_node_or_null("World/BaitBeds")
	if (terrain == null or float(terrain.call("height", 0, -60)) >= -3.0
			or caves == null or caves.get("halls").is_empty()
			or beds == null or beds.get("spots").is_empty()):
		push_error("The map did not load.")
		quit(1)
		return
	print("Build smoke passed. Terrain, caves and bait beds loaded.")
GD

save=map
run_smoke godot --main-pack "$game/R3D Fishing.pck" --script "$tmp/smoke.gd"
if ! grep -Fx "Build smoke passed. Terrain, caves and bait beds loaded." "$log"; then
	cat "$log" >&2
	exit 1
fi
