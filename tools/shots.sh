#!/bin/sh
# Pictures of set scenes on a hidden software display: tools/shots.sh /folder [name,name|power]
set -e
cd "$(dirname "$0")/.."
export XDG_DATA_HOME="$PWD/.test_home"
case "$2" in
	isles)
		for scene in threadwind kettle-bank wickwater velvet-brim bobbin-hill talk; do
			tools/shots.sh "$1" "isles-$scene"
		done
		exit 0
		;;
	isles-*)
		mkdir -p "$1"; out=$(realpath "$1")
		log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
		only=${2#isles-}
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
			--path . --display-driver x11 --audio-driver Dummy --rendering-method "${ISLE_RENDERER:-forward_plus}" --resolution 900x600 --windowed --fixed-fps 20 \
			res://tests/isle_stage.tscn -- --out="$out" --save="$saves/stage.json" --only="$only" >"$log" 2>&1 || { cat "$log"; exit 1; }
		cat "$log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed' "$log"; then exit 1; fi
		exit 0
		;;
esac
if [ "$2" = power ]; then
	export __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json
	mkdir -p "$1"; out=$(realpath "$1")
	log=$(mktemp); trap 'rm -f "$log"' EXIT
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json WAYLAND_DISPLAY= timeout 120 nice -n 19 taskset -c 12-19 \
		xvfb-run -a -s "-screen 0 1600x1000x24 -noreset -extension GLX" godot --path . --display-driver x11 --audio-driver Dummy \
		--resolution 1600x1000 --windowed res://tests/power_stage.tscn -- --out="$out" --save="$out/power-stage.json" >"$log" 2>&1 || { cat "$log"; exit 1; }
	cat "$log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed' "$log"; then exit 1; fi
	exit 0
fi
mkdir -p "$1"; out=$(realpath "$1"); rm -f "$out"/save*
export XDG_DATA_HOME="$PWD/.test_home"
VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
	xvfb-run -a -s "-screen 0 1280x720x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot --path . --display-driver x11 --audio-driver Dummy \
	--resolution 1280x720 --fixed-fps 20 res://tests/shots.tscn -- --out="$out" --save="$out/save.json" ${2:+--only=$2} 2>&1 \
	| grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) ' | awk '!seen[$0]++'
