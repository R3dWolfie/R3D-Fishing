#!/bin/sh
# Takes pictures of set scenes on a hidden software display: tools/shots.sh /out/folder
set -e
cd "$(dirname "$0")/.."
out=$(realpath "$1"); mkdir -p "$out"
VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json WAYLAND_DISPLAY= nice -n 19 taskset -c 16-19 \
	xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --display-driver x11 --audio-driver Dummy \
	--resolution 1280x720 --fixed-fps 20 res://tests/shots.tscn -- --out="$out" --save="$out/save.json"
