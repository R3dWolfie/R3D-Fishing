#!/bin/sh
# tools/server.sh /path/to/a/folder
# One folder is one server. A new one is filled in for you; edit server.json in it.
# Ctrl+C, "stop" in the console, or stopping the service all save the world first.
[ -n "$1" ] || { echo "usage: $0 /path/to/a/folder"; exit 1; }
mkdir -p "$1" && folder=$(realpath "$1") || exit 1
cd "$(dirname "$0")/.." || exit 1
if [ -e "$folder/.running" ] && kill -0 "$(cat "$folder/.running")" 2>/dev/null; then
	echo "That server is already running"; exit 1
fi
rm -f "$folder/.stop" "$folder/.closed"
[ -d .godot ] || godot --headless --path . --import >/dev/null 2>&1
exec 3<&0
# The game itself ignores the signals; we turn them into a polite request.
(trap '' INT TERM HUP; exec godot --headless --audio-driver Dummy --path . -- --server="$folder" --save="$folder/.none.json") <&3 &
game=$!
echo $game > "$folder/.running"
trap 'touch "$folder/.stop"' INT TERM HUP
while kill -0 $game 2>/dev/null; do wait $game; code=$?; done
rm -f "$folder/.running" "$folder/.stop"
[ -e "$folder/.closed" ] && { rm -f "$folder/.closed"; exit 0; }
exit "$code"
