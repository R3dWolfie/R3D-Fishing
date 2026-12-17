#!/bin/sh
# Take launcher pictures on a private software display.
set -eu
cd "$(dirname "$0")/.."
test "$#" = 1 || { echo "Usage: tools/launcher_shots.sh FOLDER" >&2; exit 2; }
mkdir -p "$1"
out=$(realpath "$1")
export XDG_DATA_HOME="$PWD/.codex_home"
export WAYLAND_DISPLAY= LIBGL_ALWAYS_SOFTWARE=1
if [ -f /usr/share/glvnd/egl_vendor.d/50_mesa.json ]; then
	export __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json
fi
log=$(mktemp)
trap 'rm -f "$log"' EXIT
timeout 120 nice -n 19 taskset -c 12-15 godot --headless --audio-driver Dummy \
	--path launcher --import >"$log" 2>&1
if grep -E 'SCRIPT ERROR' "$log"; then exit 1; fi
xvfb-run -a -s "-screen 0 900x600x24" \
	timeout 120 nice -n 19 taskset -c 12-15 godot --headless --audio-driver Dummy \
	--path launcher --display-driver x11 --resolution 900x600 --script res://shots.gd -- --out="$out"
