#!/bin/sh
# Host and guest as two separate copies of the game, for the co-op tests.
cd "$(dirname "$0")/.."
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
bad=0
for name in coop coop_base rods; do
	run() { timeout 300 nice -n 19 taskset -c $2 godot --headless --audio-driver Dummy --path . res://tests/$name.tscn -- --role=$1 --save="$tmp/$1-$name.json" >"$tmp/$1.log" 2>&1; }
	run host 16,17 & host=$!
	run guest 18,19 || bad=1
	wait $host || bad=1
	for who in host guest; do echo "== $name, $who"; grep -E '^(PASS|FAIL|RESULT|guest| )|ERROR' "$tmp/$who.log" | grep -vE 'still in use|leaked'; done
done
exit $bad
