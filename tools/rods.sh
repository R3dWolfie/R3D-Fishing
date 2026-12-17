#!/bin/sh
# Rods at rest, under pull and in the picker, on a hidden display.
set -eu
cd "$(dirname "$0")/.."
mkdir -p "$1"
out=$(realpath "$1")
export XDG_DATA_HOME="$PWD/.test_home"
mkdir -p "$XDG_DATA_HOME"
scratch=$(mktemp -d "$XDG_DATA_HOME/rod-stage.XXXXXX")
save="$scratch/save.json"
trap 'rm -f "$save"; rmdir "$scratch"' EXIT
__EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json LIBGL_ALWAYS_SOFTWARE=1 \
VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json WAYLAND_DISPLAY= \
	timeout 120 nice -n 19 taskset -c 12-19 xvfb-run -a -s "-screen 0 1280x720x24" \
	godot --path . --display-driver x11 --audio-driver Dummy --resolution 1280x720 \
	--fixed-fps 30 res://tests/rod_stage.tscn -- --out="$out" --save="$save"
