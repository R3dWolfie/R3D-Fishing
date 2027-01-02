#!/bin/sh
# Host and guest as two separate copies of the game, for the co-op tests.
cd "$(dirname "$0")/.."
# The last cores of the big PC. A computer without them uses whatever it has.
pin=; taskset -c 12-19 true 2>/dev/null && pin="taskset -c 12-19"
export XDG_DATA_HOME="$PWD/.test_home"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
bad=0
for name in coop coop_base rods lan; do
	run() { timeout 120 nice -n 19 $pin godot --headless --audio-driver Dummy --path . res://tests/$name.tscn -- --role=$1 --save="$tmp/$1-$name.json" >"$tmp/$1.log" 2>&1; }
	run host & host=$!
	run guest || bad=1
	wait $host || bad=1
	for who in host guest; do echo "== $name, $who"; grep -E '^(PASS|FAIL|RESULT|guest| )|ERROR' "$tmp/$who.log" | grep -vE 'still in use|leaked'; done
done
exit $bad
