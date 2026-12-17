#!/bin/bash
# The real graphics card on a hidden screen: tools/gpu.sh /folder gpu|looks|seam
# It needs its own message bus. On the desktop's, closing the hidden KWin takes
# Alt+Tab and every other KDE shortcut down with it.
[ -z "$PRIVATE_BUS" ] && PRIVATE_BUS=1 exec dbus-run-session -- bash "$0" "$@"
cd "$(dirname "$0")/.."
mkdir -p "$1"; out=$(realpath "$1"); rm -f "$out"/save*
kwin_wayland --virtual --width 3840 --height 2160 --socket fishtest-0 --no-lockscreen --no-global-shortcuts >"$out/kwin.log" 2>&1 & K=$!
trap 'kill $K 2>/dev/null; wait $K 2>/dev/null' EXIT
for i in $(seq 50); do [ -S "$XDG_RUNTIME_DIR/fishtest-0" ] && break; sleep 0.1; done
WAYLAND_DISPLAY=fishtest-0 DISPLAY= timeout 100 nice -n 10 godot --path . --audio-driver Dummy "res://tests/${2:-gpu}.tscn" -- --save="$out/save.json" --out="$out" 2>&1
