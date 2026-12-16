#!/bin/sh
# tools/test.sh base|solo [extra args]: one bot test on a throwaway save.
cd "$(dirname "$0")/.."
name=$1; shift
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
timeout 570 nice -n 19 taskset -c 16-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/$name.tscn -- --save="$tmp/t.json" "$@" 2>&1 \
	| grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" | awk "!seen[\$0]++"
