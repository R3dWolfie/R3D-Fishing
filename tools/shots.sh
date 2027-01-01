#!/bin/sh
# Pictures of set scenes on a hidden software display: tools/shots.sh /folder [name,name|power|homely|water|making|garden[:name,name]|walls|cooking|smores[:name]|bees[:name]|baking[:name]|greenhouse[:name,name]|farming[:name,name]|own_plants[:name,name]|grow[:name,name]|finds|animals[:name,name]|fish[:name,name]|seasons[:name,name]|shiplooks [group]|subtools[:arm,drill,bowl,cabin,dock]|deep[:name,name]|tidy[:name,name]|willow [name,name]|coconut[:name,name]|tour[:float|beds|comforts|home|isles|<island>]|firsthour [name,name]|hookcam[:name,name]|deck[:name,name]|subs[:name,name]|seafarm[:name,name]|cafe[:name,name]|stock[:name,name]|reefhome[:name,name]|nights[:name,name]|gifts[:name,name]|play[:name,name]|crumpet[:name,name]|table[:name,name]|afloat[:name,name]|join[:name,name]|scoop[:name,name]|bay[:name,name]|snug[:name,name]|sky[:name,name]|undersea[:name,name]|little[:name,name]|great[:name@second]|waves[:d.name@part,w.wake@seconds]|toys[:name,name]|fair[:name,name]]
set -e
cd "$(dirname "$0")/.."
export XDG_DATA_HOME="$PWD/.test_home"
export R3D_KEYS="${R3D_KEYS:-classic}"
if [ "$2" = diving ]; then
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/diving_stage.tscn -- --out="$out" --save="$tmp/stage.json" ${3:+--only=$3} >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	cat "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = hookcam ]; then
	# The hook glass: tools/shots.sh /folder hookcam[:near,bite,fight,deep@1280x720,...]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#hookcam:}; if [ "$only" = hookcam ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 1280x720x24 -extension GLX" timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/hookcam_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|^Vulkan' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = sky ]; then
	# The hot air balloon, the islands from up there, and the star pictures: tools/shots.sh /folder sky[:home,night]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#sky:}; if [ "$only" = sky ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/sky_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 </dev/null || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = trailer ]; then
	# The trailer, shot by shot: [SIZE=640x360] [PIXELS=0] tools/shots.sh /folder trailer:02,05  or  trailer:02@1-4/10
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	SIZE=${SIZE:-1920x1080}
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 ${SIZE}x24 -extension GLX" timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution "$SIZE" --windowed --fixed-fps 60 \
		res://tests/trailer/trailer.tscn -- --out="$out" --save="$tmp/stage.json" --only="${2#trailer:}" --pixels=${PIXELS:-600} ${VIEWS:+--views=$VIEWS} >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = bay ]; then
	# The pier as it fills up, and the lamp: tools/shots.sh /folder bay[:pier,light]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#bay:}; if [ "$only" = bay ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/bay_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = afloat ]; then
	# The restaurant at sea, and living things aboard: tools/shots.sh /folder afloat[:beach,night]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#afloat:}; if [ "$only" = afloat ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/afloat_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = fair ]; then
	# The ferris wheel and the arcade corner: tools/shots.sh /folder fair[:day,night,hook]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#fair:}; if [ "$only" = fair ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-500} nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/fair_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 </dev/null || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = scoop ]; then
	# The ice cream counter and the dinner show: tools/shots.sh /folder scoop[:counter,queue]
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	run_scoop() {
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot \
			--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
			res://tests/scoop_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$1" >"$tmp/log" 2>&1 || { cat "$tmp/log"; return 1; }
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then return 1; fi
	}
	if [ "$2" = scoop ]; then
		run_scoop counter,inside,treats,rings
		run_scoop swim,queue,lick,winter
		run_scoop pier,rabbit,friends
		run_scoop give,wood
		run_scoop play_press,play_tub,play_serve
		run_scoop play_paw,play_want,ideas
		run_scoop show_piece,show_closed,show_one,show_band
		run_scoop show_clap,show_faces,show_mine
		run_scoop show_look,show_act,show_beach
	else
		run_scoop "${2#scoop:}"
	fi
	exit 0
fi
if [ "${2%%:*}" = snug ]; then
	# Snow, the barrel sauna and zip lines: tools/shots.sh /folder snug[:animals,tray]
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#snug:}; if [ "$only" = snug ]; then only=""; fi
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-560} nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/snug_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 </dev/null || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = coconut ]; then
	# The submarine to live in: tools/shots.sh /folder coconut[:front,night]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#coconut:}; if [ "$only" = coconut ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/coconut_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = crumpet ]; then
	# The old turtle with a meadow on its back: tools/shots.sh /folder crumpet[:face,night]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#crumpet:}; if [ "$only" = crumpet ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/crumpet_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = simple ]; then
	# The keys, prompts, taking apart, the pack and the page behind Tab, as somebody new sees them: tools/shots.sh /folder simple[:crack_wall,tab]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#simple:}; if [ "$only" = simple ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 1920x1080x24 -extension GLX" timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/simple_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = join ]; then
	# The windows and lines that changed when the parts were joined up: tools/shots.sh /folder join[:pack,trap]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#join:}; if [ "$only" = join ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/join_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = undersea ]; then
	# Every fish, the reef at four depths by day, at dusk and at night, a shoal: tools/shots.sh /folder undersea[:kinds_1,day_12]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#undersea:}; if [ "$only" = undersea ]; then only=""; fi
	size=${SIZE:-900x600}; shift 2
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 ${size}x24 -extension GLX" timeout ${LIMIT:-560} nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution "$size" --windowed --fixed-fps ${FPS:-20} \
		res://tests/undersea_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" "$@" </dev/null >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = sea ]; then
	# The shop's wish of the day, the fish log, the lighthouse window and its further steps: tools/shots.sh /folder sea[:shop,log]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#sea:}; if [ "$only" = sea ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/sea_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = together ]; then
	# Friends on the pier: handing things over, gestures, the compass and map, pictures: tools/shots.sh /folder together[:name,name]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	run_together() {
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
			--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
			res://tests/together_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$1" >"$tmp/log" 2>&1 || { cat "$tmp/log"; return 1; }
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then return 1; fi
	}
	if [ "$2" = together ]; then
		run_together compass,map,holding_out,taking,wave,paw
		run_together high_five,hug,hug_beside,point,signs
		run_together catch,help,give,box
		run_together photo,photos,crank
	else
		run_together "${2#together:}"
	fi
	exit 0
fi
if [ "${2%%:*}" = tidy ] || [ "${2%%:*}" = toys ]; then
	# Wind-up crabs, cradles, basket lines, signs and putting away: tools/shots.sh /folder tidy[:crab,line]
	# The three wind-up toys at a garden bed: tools/shots.sh /folder toys[:farm,asleep]
	stage=${2%%:*}
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#$stage:}; if [ "$only" = "$stage" ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 420 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/${stage}_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = cafe ]; then
	# A restaurant: the evening, an order, serving, the board, the kitchen, one under the sea: tools/shots.sh /folder cafe[:evening,board]
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	run_cafe() {
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot \
			--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
			res://tests/cafe_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$1" >"$tmp/log" 2>&1 || { cat "$tmp/log"; return 1; }
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then return 1; fi
	}
	if [ "$2" = cafe ]; then
		run_cafe evening,order,enjoy,tables,sign,board,pass
		run_cafe boats,kitchen,range,help,greeter,dishes,under
		run_cafe first,pieces,ideas,serving,play_guest,play_board,play_pass,play_sign,play_till,play_hire
	else
		run_cafe "${2#cafe:}"
	fi
	exit 0
fi
if [ "${2%%:*}" = stock ]; then
	# How a restaurant gets its food: fishers, the market boat, the wanted board: tools/shots.sh /folder stock[:pier,rain]
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	run_stock() {
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot \
			--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
			res://tests/stock_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$1" >"$tmp/log" 2>&1 || { cat "$tmp/log"; return 1; }
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then return 1; fi
	}
	if [ "$2" = stock ]; then
		run_stock pier,nap,rain,proud,bucket,walk,two,dusk,chair,jetty,pool
		run_stock boat,goods,seller,coming,beach,board,friend,busy
		run_stock things,spice,play_buy,play_spice,play_board,play_bring,play_hire,play_look,play_sign,ideas,log
	else
		run_stock "${2#stock:}"
	fi
	exit 0
fi
if [ "${2%%:*}" = table ]; then
	# Catch of the day, dishes of your own, the nutshell belt: tools/shots.sh /folder table[:fresh_pass,belt_day]
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	run_table() {
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot \
			--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
			res://tests/table_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$1" >"$tmp/log" 2>&1 || { cat "$tmp/log"; return 1; }
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then return 1; fi
	}
	only=${2#table:}; if [ "$only" = table ]; then only=""; fi
	run_table "$only"
	exit 0
fi
if [ "${2%%:*}" = reefhome ]; then
	# The home on the sea floor: rooms, tunnels, domes, windows and the way back: tools/shots.sh /folder reefhome[:name,name]
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	run_reefhome() {
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-420} nice -n 19 taskset -c 12-19 godot \
			--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
			res://tests/reefhome_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$1" >"$tmp/log" 2>&1 || { cat "$tmp/log"; return 1; }
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then return 1; fi
	}
	only=${2#reefhome:}; if [ "$only" = reefhome ]; then only=""; fi
	if [ -n "$only" ]; then
		run_reefhome "$only"
	else
		run_reefhome "pods_out,pods_in,home_out,home_above,tunnel_in,dome_in,window_in,window_out,door_out,shaft_in"
		run_reefhome "first_pod,deep_out,deep_in,slope,bell,lanterns,night,chute_out,chute_in,yard"
		run_reefhome "pod_bare,pod_home,pod_night,hall_bare,hall_home,hall_night,dome_bare,dome_night,painted,menu,ideas"
		run_reefhome "big_wide,big_top,big_night,big_inside,big_up,big_surface"
	fi
	exit 0
fi
if [ "${2%%:*}" = deep ]; then
	# The Smoker Field, the Well, their fish and what they give: tools/shots.sh /folder deep[:field,rim]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#deep:}; if [ "$only" = deep ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 240 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/deep_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = seapower ]; then
	# Sparks for a home on the sea floor: tools/shots.sh /folder seapower[:leaf,spring]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#seapower:}; if [ "$only" = seapower ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 240 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/seapower_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = nights ]; then
	# The six night places: tools/shots.sh /folder nights[:day_1,night_4,cards]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#nights:}; if [ "$only" = nights ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 240 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/nights_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = little ]; then
	# Three odd orange fish, small and big: tools/shots.sh /folder little[:close,sizes,bed,pier,night,trench]
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	run_little() {
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 1280x720x24 -extension GLX" timeout ${LIMIT:-240} nice -n 19 taskset -c 12-19 godot \
			--path . --display-driver x11 --audio-driver Dummy --resolution 1280x720 --windowed --fixed-fps 20 \
			res://tests/little_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$1" >"$tmp/log" 2>&1 </dev/null || { cat "$tmp/log"; return 1; }
		cat "$tmp/log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then return 1; fi
	}
	if [ "$2" = little ]; then
		run_little close,bold,sleepy,curious
		run_little sizes,grown,bed,pier
		run_little night,stripes,trench,trench_scary
		run_little bucket,net,pot,sink,boat,basket,line,own_bed
		run_little float,hats,raft,cushion,warm,harbour,asleep
		run_little own_peek,own_nest,window
		run_little ride,ride_eyes,ride_under,ride_leap,jetty
		run_little tow,tow_deep,stuck,brings,light,on_deck
	else
		run_little "${2#little:}"
	fi
	exit 0
fi
if [ "${2%%:*}" = great ]; then
	# One night: tools/shots.sh /folder great[:pier@131,close@126,boat@120,bell] [--low] [--captions]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#great:}; if [ "$only" = great ]; then only=""; fi
	size=${GREAT_SIZE:-1280x720}
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 ${size}x24 -extension GLX" timeout 240 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution "$size" --windowed --fixed-fps 20 \
		res://tests/great_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" ${3:-} ${4:-} >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = waves ]; then
	# The sea alone, quick to start: tools/shots.sh /folder waves:d.open@0.4,d.open@0.4s,w.wake@6 [--low]
	# shaders draws every shader that shares the sea's code once. heights compares what the graphics card draws with Ocean.height().
	# d. is a day: which part of it, with an s in a storm. w.wake is after so many seconds.
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#waves:}; if [ "$only" = waves ]; then only=d.pier@0.3,d.beach@0.35,d.open@0.05,d.open@0.4,d.open@0.4s,d.sun@0.62,d.isle@0.45,w.wake@6,heights,shaders; fi
	size=${WAVES_SIZE:-1280x720}
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 ${size}x24 -extension GLX" timeout 240 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution "$size" --windowed --fixed-fps 20 \
		res://tests/waves_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" ${3:-} >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|Failed parse|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = gifts ]; then
	# Presents, the winter tree and the cosy things: tools/shots.sh /folder gifts[:name,name]
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	run_gifts() {
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
			--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
			res://tests/gifts_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$1" >"$tmp/log" 2>&1 || { cat "$tmp/log"; return 1; }
		cat "$tmp/log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then return 1; fi
	}
	if [ "$2" = gifts ]; then
		run_gifts papers,patterns,box,own_box,page,own_present,set_down,tag
		run_gifts hand_over,unwrap,unwrap_near,own_unwrap,neighbour
		run_gifts tree,tree_things,tree_night,records,chair,nest
		run_gifts clock,tea,bottle,wreaths,strings,deck_dusk
		run_gifts room,room_evening,room_eyes,pod
		run_gifts bubble,glasses,boards,willow
		run_gifts willow_gifts,coco
		run_gifts coco_open,coco_eyes,coco_chair
	else
		run_gifts "${2#gifts:}"
	fi
	exit 0
fi
if [ "${2%%:*}" = play ]; then
	# Instruments, kites and skipping stones: tools/shots.sh /folder play[:name,name]
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	run_play() {
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 280 nice -n 19 taskset -c 12-19 godot \
			--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
			res://tests/play_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$1" >"$tmp/log" 2>&1 || { cat "$tmp/log"; return 1; }
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then return 1; fi
	}
	if [ "$2" = play ]; then
		run_play guitar,flute
		run_play drum,rattle,seated
		run_play own_guitar,own_flute,own_drum,own_rattle
		run_play band,fish
		run_play kites,six
		run_play curl,acorn
		run_play roof,own_kite
		run_play kite_page,holder
		run_play skip,own_skip,stone
		run_play sea_friend
		run_play isle_kite,isle_skip
		run_play isle_flute
	else
		run_play "${2#play:}"
	fi
	exit 0
fi
if [ "${2%%:*}" = couple ]; then
	# Two people who are fond of each other: paw in paw, noses, seats, dancing, what they leave: tools/shots.sh /folder couple[:name,name]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	run_couple() {
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 170 nice -n 19 taskset -c 12-19 godot \
			--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
			res://tests/couple_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$1" >"$tmp/log" 2>&1 || { cat "$tmp/log"; return 1; }
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then return 1; fi
	}
	if [ "$2" = couple ]; then
		run_couple asks,walk,walk_own,kiss,own_nose
		run_couple walk_looks,seats
		run_couple lean,blanket,lean_own,edge,bed
		run_couple dance,dance_own,float
		run_couple things,worn,jar,picnic,note
		run_couple carve,lanterns,keep,page,hearts
		run_couple ears,boat
	else
		run_couple "${2#couple:}"
	fi
	exit 0
fi
if [ "$2" = firsthour ]; then
	# A new player's first hour, from the title on, on a fresh data folder: tools/shots.sh /folder firsthour [name,name]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	export XDG_DATA_HOME="$tmp/home"
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 300 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/firsthour_stage.tscn -- --out="$out" --save="$tmp/stage.json" ${3:+--only=$3} >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = npc ]; then
	# Neighbours and islanders moving, six frames in a row per sheet: tools/shots.sh /folder npc[:walk,hello,follow,visitor,isle,isle_walk]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#npc:}; if [ "$only" = npc ]; then only="walk,hello,follow,visitor,isle,isle_walk"; fi
	case $only in *,*)
		for scene in $(echo "$only" | tr ',' ' '); do tools/shots.sh "$1" "npc:$scene" || exit 1; done
		exit 0;;
	esac
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 300 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 8 \
		res://tests/npc_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = tour ]; then
	# A look over the islands: pictures from every side, and "tour:float" lists pieces that rest on nothing.
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#tour:}; if [ "$only" = tour ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 900 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/tour_stage.tscn -- --out="$out" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine" "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = subs ]; then
	# The Hazelnut, its branch and the fittings: tools/shots.sh /folder subs[:front,fitted]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#subs:}; if [ "$only" = subs ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 420 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/subs_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = subtools ]; then
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#subtools:}; if [ "$only" = subtools ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/subtools_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	cat "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "$2" = neighbours ]; then
	if [ -z "$3" ]; then
		for group in events profiles-1 profiles-2 profiles-3 profiles-4; do
			tools/shots.sh "$1" neighbours "$group"
		done
		exit 0
	fi
	while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 2; done
	mkdir -p "$1"; out=$(realpath "$1")
	log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/neighbour_stage.tscn -- --out="$out" --save="$saves/stage.json" --group="$3" >"$log" 2>&1 || { cat "$log"; exit 1; }
	cat "$log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = pets ]; then
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#pets:}; if [ "$only" = pets ]; then only=""; fi
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 24 \
		res://tests/pets_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	cat "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed' "$tmp/log"; then exit 1; fi
	exit 0
fi
case "$2" in
	animals|animals:*)
		mkdir -p "$1"; out=$(realpath "$1")
		log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
		only=${2#animals:}; if [ "$only" = animals ]; then only=""; fi
		while [ "$(awk '/MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
			--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 24 \
			res://tests/animals_stage.tscn -- --out="$out" --save="$saves/stage.json" --only="$only" >"$log" 2>&1 || { cat "$log"; exit 1; }
		cat "$log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed' "$log"; then exit 1; fi
		exit 0
		;;
	fish|fish:*)
		# The island fish from every side and with their acts, a lineup in silhouette, tamed ones in hats, the fish log.
		# Names: seam_fin, brickback, wickflash, velvet_dace, acorn_skate, lineup, acts, pets, log.
		mkdir -p "$1"; out=$(realpath "$1")
		log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
		only=${2#fish:}; if [ "$only" = fish ]; then only=""; fi
		while [ "$(awk '/MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
			--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
			res://tests/fish_stage.tscn -- --out="$out" --save="$saves/stage.json" --only="$only" >"$log" 2>&1 || { cat "$log"; exit 1; }
		grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine" "$log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$log"; then exit 1; fi
		exit 0
		;;
	cooking)
		mkdir -p "$1"; out=$(realpath "$1")
		log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
			--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
			res://tests/cooking_stage.tscn -- --out="$out" --save="$saves/stage.json" >"$log" 2>&1 || { cat "$log"; exit 1; }
		cat "$log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed' "$log"; then exit 1; fi
		exit 0
		;;
	bees|bees:*)
		# The bee suit on several animals and shapes, a bee house among flowers, honey jars, a bee on a hat.
		mkdir -p "$1"; out=$(realpath "$1")
		log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
		only=${2#bees:}; if [ "$only" = bees ]; then only=""; fi
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
				--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
				res://tests/bees_stage.tscn -- --out="$out" --save="$saves/stage.json" --only="$only" >"$log" 2>&1 || { cat "$log"; exit 1; }
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine" "$log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$log"; then exit 1; fi
		exit 0
		;;
	smores|smores:*)
		# Cocoa, the sweets, toasting golden and burnt at an island fire, an islander at dusk.
		mkdir -p "$1"; out=$(realpath "$1")
		log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
		only=${2#smores:}; if [ "$only" = smores ]; then only=""; fi
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
				--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
				res://tests/smores_stage.tscn -- --out="$out" --save="$saves/stage.json" --only="$only" >"$log" 2>&1 || { cat "$log"; exit 1; }
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine" "$log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$log"; then exit 1; fi
		exit 0
		;;
	baking|baking:*)
		# The oven at dusk, a honey cake with two slices gone, the mill puffing flour, a spread of bakes.
		mkdir -p "$1"; out=$(realpath "$1")
		log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
		only=${2#baking:}; if [ "$only" = baking ]; then only=""; fi
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
				--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
				res://tests/baking_stage.tscn -- --out="$out" --save="$saves/stage.json" --only="$only" >"$log" 2>&1 || { cat "$log"; exit 1; }
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine" "$log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$log"; then exit 1; fi
		exit 0
		;;
	greenhouse|greenhouse:*)
		# The greenhouse: sunny, inside with cocoa, in winter snow, at dusk with a lamp.
		mkdir -p "$1"; out=$(realpath "$1")
		log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
		only=${2#greenhouse:}; if [ "$only" = greenhouse ]; then only=""; fi
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
				--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
				res://tests/greenhouse_stage.tscn -- --out="$out" --save="$saves/stage.json" --only="$only" >"$log" 2>&1 || { cat "$log"; exit 1; }
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine" "$log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$log"; then exit 1; fi
		exit 0
		;;
	seafarm|seafarm:*)
		# Beds on the sea floor, ropes, the pen and the snail, a shelf garden in a pod, wild barley, kelp over a fire and the dishes.
		mkdir -p "$1"; out=$(realpath "$1")
		log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
		only=${2#seafarm:}; if [ "$only" = seafarm ]; then only=""; fi
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 260 nice -n 19 taskset -c 12-19 godot \
				--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
				res://tests/seafarm_stage.tscn -- --out="$out" --save="$saves/stage.json" --only="$only" >"$log" 2>&1 || { cat "$log"; exit 1; }
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine" "$log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$log"; then exit 1; fi
		exit 0
		;;
	farming|farming:*)
		# Fruit trees through the year, the farm stand with full baskets, and the new bed crops.
		mkdir -p "$1"; out=$(realpath "$1")
		log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
		only=${2#farming:}; if [ "$only" = farming ]; then only=""; fi
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
				--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
				res://tests/farming_stage.tscn -- --out="$out" --save="$saves/stage.json" --only="$only" >"$log" 2>&1 || { cat "$log"; exit 1; }
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine" "$log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$log"; then exit 1; fi
		exit 0
		;;
	own_plants|own_plants:*)
		# Plants people grew themselves: beds, the sign, the plant book, seats, the islanders' beds, one bed at night.
		mkdir -p "$1"; out=$(realpath "$1")
		log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
		only=${2#own_plants:}; if [ "$only" = own_plants ]; then only=""; fi
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot \
				--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
				res://tests/own_plants_stage.tscn -- --out="$out" --save="$saves/stage.json" --only="$only" >"$log" 2>&1 || { cat "$log"; exit 1; }
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine" "$log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$log"; then exit 1; fi
		exit 0
		;;
	grow|grow:*)
		# What the compost bin, beds, scarecrow and pack say, with the words on screen. Two runs, each under the time limit.
		mkdir -p "$1"; out=$(realpath "$1")
		log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
		only=${2#grow:}; if [ "$only" = grow ]; then only="bin-empty,bin-warming,bin-ready,bed-growing,bed-compost,bed-feather,bed-cross;bed-pumpkins,scarecrow,pack-carrot,pack-meal,new-dishes,shop-seeds,farm-stand"; fi
		bad=0
		for group in $(echo "$only" | tr ';' ' '); do
			while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
			VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
				xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
					--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
					res://tests/grow_stage.tscn -- --out="$out" --save="$saves/stage.json" --only="$group" >"$log" 2>&1 || { cat "$log"; bad=1; }
			grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine" "$log"
			if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$log"; then bad=1; fi
		done
		exit "$bad"
		;;
	pack|pack:*)
		# The pack laid out by hand, dragging onto the hotbar and into a chest, tidying, a hotbar place refilling.
		mkdir -p "$1"; out=$(realpath "$1")
		log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
		only=${2#pack:}; if [ "$only" = pack ]; then only=""; fi
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
				--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
				res://tests/pack_stage.tscn -- --out="$out" --save="$saves/stage.json" --only="$only" >"$log" 2>&1 || { cat "$log"; exit 1; }
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine" "$log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$log"; then exit 1; fi
		exit 0
		;;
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
if [ "$2" = walls ] || [ "$2" = walls_bench ]; then
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	stage=walls_stage
	if [ "$2" = walls_bench ]; then stage=walls_bench; fi
	while [ "$(awk '/^MemAvailable:/ { print $2 }' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed \
		"res://tests/$stage.tscn" -- --out="$out" --save="$tmp/stage.json" "${3:+--only=$3}" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	cat "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "$2" = willow ]; then
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/willow_stage.tscn -- --out="$out" --save="$tmp/stage.json" ${3:+--only=$3} >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = deck ]; then
	# Decks and piers, before and after: tools/shots.sh /folder deck[:old_deck,deck,pier]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	only=${2#deck:}; if [ "$only" = deck ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/deck_stage.tscn -- --out="$out" --save="$tmp/stage.json" --only="$only" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "$2" = finds ]; then
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	while [ "$(awk '/MemAvailable/{print $2}' /proc/meminfo)" -lt 8000000 ]; do sleep 5; done
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/finds_stage.tscn -- --out="$out" --save="$tmp/save.json" "${3:+--only=$3}" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = seasons ]; then
	mkdir -p "$1"; out=$(realpath "$1")
	log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
	only=${2#seasons:}; if [ "$only" = seasons ]; then only=""; fi
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 300 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/seasons_stage.tscn -- --out="$out" --save="$saves/stage.json" --only="$only" >"$log" 2>&1 || { cat "$log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$log"; then exit 1; fi
	exit 0
fi
if [ "$2" = shiplooks ]; then
	mkdir -p "$1"; out=$(realpath "$1")
	log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/shiplooks_stage.tscn -- --out="$out" --save="$saves/stage.json" ${3:+--only=$3} >"$log" 2>&1 || { cat "$log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$log"; then exit 1; fi
	exit 0
fi
if [ "$2" = races ]; then
	mkdir -p "$1"; out=$(realpath "$1")
	log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot \
		--path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 20 \
		res://tests/races_stage.tscn -- --out="$out" --save="$saves/stage.json" ${3:+--only=$3} >"$log" 2>&1 || { cat "$log"; exit 1; }
	cat "$log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$log"; then exit 1; fi
	exit 0
fi
if [ "$2" = water ]; then
	if [ -z "$3" ]; then
		for group in pieces rain_outside rain_window rainbow; do
			./tools/shots.sh "$1" water "$group"
		done
		exit 0
	fi
	export __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json
	mkdir -p "$1"; out=$(realpath "$1")
	log=$(mktemp); saves=$(mktemp -d); trap 'rm -f "$log"; rm -rf "$saves"' EXIT
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json WAYLAND_DISPLAY= timeout 120 nice -n 19 taskset -c 12-19 \
		xvfb-run -a -s "-screen 0 900x600x24 -noreset -extension GLX" godot --path . --display-driver x11 --audio-driver Dummy \
		--resolution 900x600 --windowed res://tests/water_stage.tscn -- --out="$out" --save="$saves/stage.json" --group="$3" >"$log" 2>&1 || { cat "$log"; exit 1; }
	cat "$log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed' "$log"; then exit 1; fi
	exit 0
fi
if [ "${2%%:*}" = garden ]; then
	mkdir -p "$1"; out=$(realpath "$1")
	tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
	run_garden_shots() {
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
			xvfb-run -a -s "-screen 0 1280x720x24 -noreset -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 \
			godot --path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed --fixed-fps 24 \
			res://tests/garden_stage.tscn -- --out="$out" --save="$tmp/save.json" --only="$1" >"$tmp/log" 2>&1 || { cat "$tmp/log"; return 1; }
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) ' "$tmp/log"
		if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed|^FAIL' "$tmp/log"; then return 1; fi
	}
	if [ "$2" = garden ]; then
		run_garden_shots "crops_roots,crops_vines,flowers_meadow,flowers_pier,flowers_crossed,crops_shade,garden_tools"
		run_garden_shots "mixed_bed,giant_pumpkin,compost_bin,scarecrow"
	else
		run_garden_shots "${2#*:}"
	fi
	exit 0
fi
if [ "${2%%:*}" = round ]; then
	# One picture per piece or held tool, the same way each time: tools/shots.sh /folder round[:kind,tool:hammer|all]
	while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	mkdir -p "$1"; out=$(realpath "$1")
	log=$(mktemp); trap 'rm -f "$log"' EXIT
	only=${2#round:}; if [ "$only" = round ]; then only=""; fi
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -noreset -extension GLX" timeout 300 nice -n 19 taskset -c 12-19 \
		godot --path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed \
		res://tests/round_stage.tscn -- --out="$out" --only="$only" >"$log" 2>&1 || { cat "$log"; exit 1; }
	grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine' "$log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed' "$log"; then exit 1; fi
	exit 0
fi
if [ "$2" = making ]; then
	mkdir -p "$1"; out=$(realpath "$1")
	log=$(mktemp); trap 'rm -f "$log"' EXIT
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
		xvfb-run -a -s "-screen 0 900x600x24 -noreset -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 \
		godot --path . --display-driver x11 --audio-driver Dummy --resolution 900x600 --windowed \
		res://tests/making_stage.tscn -- --out="$out" ${3:+--only=$3} >"$log" 2>&1 || { cat "$log"; exit 1; }
	cat "$log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed' "$log"; then exit 1; fi
	exit 0
fi
if [ "$2" = power ] || [ "$2" = homely ]; then
	stage=$2
	size=1600x1000
	if [ "$stage" = homely ]; then size=900x600; fi
	export __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json
	mkdir -p "$1"; out=$(realpath "$1")
	log=$(mktemp); trap 'rm -f "$log"' EXIT
	VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json WAYLAND_DISPLAY= timeout 120 nice -n 19 taskset -c 12-19 \
		xvfb-run -a -s "-screen 0 ${size}x24 -noreset -extension GLX" godot --path . --display-driver x11 --audio-driver Dummy \
		--resolution "$size" --windowed "res://tests/${stage}_stage.tscn" -- --out="$out" --save="$out/$stage-stage.json" >"$log" 2>&1 || { cat "$log"; exit 1; }
	cat "$log"
	if grep -qE '^SCRIPT ERROR|^SHADER ERROR|Shader compilation failed' "$log"; then exit 1; fi
	exit 0
fi
mkdir -p "$1"; out=$(realpath "$1"); rm -f "$out"/save*
fps=20
case "$2" in tackle_*) fps=10;; esac
export XDG_DATA_HOME="$PWD/.test_home"
VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json WAYLAND_DISPLAY= \
	xvfb-run -a -s "-screen 0 1280x720x24 -extension GLX" timeout 120 nice -n 19 taskset -c 12-19 godot --path . --display-driver x11 --audio-driver Dummy \
	--resolution 1280x720 --fixed-fps "$fps" res://tests/shots.tscn -- --out="$out" --save="$out/save.json" ${2:+--only=$2} 2>&1 \
	| grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) ' | awk '!seen[$0]++'
