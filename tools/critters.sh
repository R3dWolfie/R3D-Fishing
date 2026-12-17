#!/bin/sh
# Every character and outfit up close, on a hidden software display: tools/critters.sh /folder
cd "$(dirname "$0")/.."
mkdir -p "$1"; out=$(realpath "$1")
for from in ${2:-0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 20}; do
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json WAYLAND_DISPLAY= timeout 120 nice -n 19 taskset -c 12-19 \
		xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --display-driver x11 --audio-driver Dummy \
		--resolution 1920x1080 --windowed res://tests/critters.tscn -- --save="$out/critter_save.json" --out="$out" --page=$from 2>&1 | grep -i 'script error\|error:'
done
