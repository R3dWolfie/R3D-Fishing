#!/bin/sh
# Every fish up close, on a hidden software display: tools/fishes.sh /folder
cd "$(dirname "$0")/.."
mkdir -p "$1"; out=$(realpath "$1")
for from in ${2:-0 7 100}; do
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json WAYLAND_DISPLAY= timeout 120 nice -n 19 taskset -c 12-19 \
		xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --display-driver x11 --audio-driver Dummy \
		--resolution 1920x1080 --windowed res://tests/fishes.tscn -- --save="$out/fish_save.json" --out="$out" --from=$from 2>&1 | grep -i 'script error\|error:'
done
