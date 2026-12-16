#!/bin/sh
# Host and guest as two separate copies of the game.
cd "$(dirname "$0")/.."
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
run() { timeout 300 nice -n 19 godot --headless --audio-driver Dummy --path . res://tests/coop.tscn -- --role=$1 --save="$tmp/$1.json" >"$tmp/$1.log" 2>&1; }
run host & host=$!
run guest; guest=$?
wait $host; host=$?
for who in host guest; do echo "== $who"; grep -E '^(PASS|FAIL|RESULT|guest)|ERROR' "$tmp/$who.log" | grep -v 'still in use'; done
[ $host = 0 ] && [ $guest = 0 ]
