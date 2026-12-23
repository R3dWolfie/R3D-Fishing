#!/bin/bash
# The real graphics card on a hidden screen: tools/gpu.sh /folder gpu|gpu_home|looks|seam
# It needs its own message bus. On the desktop's, closing the hidden KWin takes
# Alt+Tab and every other KDE shortcut down with it. The bus knows no services,
# or it would start a second set of portals that unmounts the desktop's own.
if [ -z "$PRIVATE_BUS" ]; then
	conf=$(mktemp); trap 'rm -f "$conf"' EXIT
	cat >"$conf" <<-'X'
		<busconfig><type>session</type><listen>unix:tmpdir=/tmp</listen><auth>EXTERNAL</auth>
		<policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>
	X
	PRIVATE_BUS=1 dbus-run-session --config-file="$conf" -- bash "$0" "$@"
	exit
fi
cd "$(dirname "$0")/.."
mkdir -p "$1"; out=$(realpath "$1"); rm -f "$out"/save*
kwin_wayland --virtual --width 3840 --height 2160 --socket fishtest-0 --no-lockscreen --no-global-shortcuts >"$out/kwin.log" 2>&1 & K=$!
trap 'kill $K 2>/dev/null; for i in 1 2 3 4 5 6; do kill -0 $K 2>/dev/null || break; sleep 0.5; done; kill -9 $K 2>/dev/null' EXIT
for i in $(seq 50); do [ -S "$XDG_RUNTIME_DIR/fishtest-0" ] && break; sleep 0.1; done
WAYLAND_DISPLAY=fishtest-0 DISPLAY= timeout ${LIMIT:-100} nice -n 10 godot --path . --audio-driver Dummy "res://tests/${2:-gpu}.tscn" -- --save="$out/save.json" --out="$out" 2>&1
