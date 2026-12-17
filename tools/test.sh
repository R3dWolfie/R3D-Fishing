#!/bin/sh
# tools/test.sh base|solo|talk [extra args]: bot tests on throwaway saves.
cd "$(dirname "$0")/.."
name=$1; shift
export XDG_DATA_HOME="$PWD/.test_home"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
if [ "$name" = fixes ]; then
	run_fixes() {
		role=$1
		timeout 120 nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/fixes.tscn -- --role="$role" --save="$tmp/$role.json" >"$tmp/$role.log" 2>&1
	}
	bad=0
	timeout 120 nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/fixes.tscn -- --save="$tmp/solo.json" >"$tmp/solo.log" 2>&1 || bad=1
	run_fixes profile_host & host=$!
	run_fixes profile_guest || bad=1
	wait "$host" || bad=1
	for role in solo profile_host profile_guest; do
		echo "== fixes, $role"
		grep -E '^(PASS|FAIL|RESULT|SCRIPT ERROR)' "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR)' "$tmp/$role.log"; then bad=1; fi
	done
	mkdir "$tmp/server"
	printf '{"name": "Keep this", "port": 24684, "password": "test"\n' >"$tmp/expected"
	cp "$tmp/expected" "$tmp/server/server.json"
	timeout 120 nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . -- --server="$tmp/server" --save="$tmp/server-player.json" >"$tmp/server.log" 2>&1
	if [ "$?" = 1 ] && cmp -s "$tmp/expected" "$tmp/server/server.json"; then
		echo "PASS  malformed server.json stops startup and stays byte-for-byte intact"
	else
		echo "FAIL  malformed server.json should stop startup without being overwritten"
		cat "$tmp/server.log"
		bad=1
	fi
	exit "$bad"
fi
if [ "$name" = power ]; then
	run_power() {
		role=$1; shift
		timeout 120 nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/power.tscn -- --save="$tmp/$role.json" --role="$role" "$@" >"$tmp/$role.log" 2>&1
	}
	bad=0
	timeout 120 nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/power.tscn -- --save="$tmp/solo.json" "$@" >"$tmp/solo.log" 2>&1 || bad=1
	run_power host "$@" & host=$!
	run_power guest "$@" || bad=1
	wait "$host" || bad=1
	for role in solo host guest; do
		echo "== power, $role"
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
	done
	exit "$bad"
fi
if [ "$name" = ship ]; then
	run_ship() {
		role=$1; shift
		timeout 120 nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/ship.tscn -- --role="$role" --sync="$tmp" --save="$tmp/$role.json" "$@" >"$tmp/$role.log" 2>&1
	}
	if [ "$1" = --coop ]; then
		shift
		bad=0
		run_ship host "$@" & host=$!
		run_ship driver "$@" & driver=$!
		run_ship rider "$@" || bad=1
		wait "$driver" || bad=1
		wait "$host" || bad=1
		for role in host driver rider; do
			echo "== ship, $role"
			grep -E '^(PASS|FAIL|RESULT)|SCRIPT ERROR|^ERROR' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		done
		exit "$bad"
	fi
	timeout 120 nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/ship.tscn -- --save="$tmp/t.json" "$@" >"$tmp/solo.log" 2>&1
	bad=$?
	grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/solo.log"
	exit "$bad"
fi
if [ "$name" = talk ]; then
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
timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/$name.tscn -- --save="$tmp/t.json" "$@" 2>&1 \
	| grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" | awk "!seen[\$0]++"
