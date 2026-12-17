#!/bin/sh
# tools/test.sh base|solo|talk [extra args]: bot tests on throwaway saves.
cd "$(dirname "$0")/.."
name=$1; shift
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
if [ "$name" = talk ]; then
	export XDG_DATA_HOME="$PWD/.test_home"
	run_talk() {
		role=$1; shift
		timeout 120 nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/talk.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" "$@" >"$tmp/$role.log" 2>&1
	}
	bad=0
	run_talk host "$@" & host=$!
	run_talk guest "$@" || bad=1
	wait "$host" || bad=1
	for role in host guest; do
		echo "== talk, $role"
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
	done
	exit "$bad"
fi
timeout 570 nice -n 19 taskset -c 16-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/$name.tscn -- --save="$tmp/t.json" "$@" 2>&1 \
	| grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" | awk "!seen[\$0]++"
