#!/bin/sh
# tools/test.sh base|solo|talk [extra args]: bot tests on throwaway saves.
cd "$(dirname "$0")/.."
name=$1; shift
export XDG_DATA_HOME="$PWD/.test_home"
# Which set of keys the bots press, see src/key_sets.gd: R3D_KEYS=block tools/test.sh solo
export R3D_KEYS="${R3D_KEYS:-classic}"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
if [ "$name" = tricks ]; then
	# What each kind of fish does on the line, the six old ones, several paws: tools/test.sh tricks [--part=kinds].
	# With --coop a host and a guest (use the co-op lock).
	run_tricks() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-560} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" >"$tmp/$role.log" 2>&1 </dev/null
	}
	bad=0
	if [ "${1:-}" = --coop ]; then
		shift
		roles="host guest"
		run_tricks host res://tests/tricks.tscn -- --save="$tmp/host.json" --role=host --sync="$tmp" "$@" & host=$!
		run_tricks guest res://tests/tricks.tscn -- --save="$tmp/guest.json" --role=guest --sync="$tmp" "$@" || bad=1
		wait "$host" || bad=1
	else
		roles=solo
		run_tricks solo --fixed-fps 60 res://tests/tricks.tscn -- --save="$tmp/solo.json" "$@" || bad=1
	fi
	for role in $roles; do
		echo "== tricks, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)' "$tmp/$role.log" | grep -v 'still in use'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = pets ]; then
	run_pets() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/pets.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	run_pets solo --fixed-fps 60 || bad=1
	if [ "$1" != --solo ]; then
		roles="solo host guest"
		run_pets host & host=$!
		run_pets guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== pets, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)' "$tmp/$role.log" | grep -v 'still in use'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = comeback ]; then
	# Alone, then a host and a guest (use the co-op lock): tools/test.sh comeback [--solo]
	run_comeback() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/comeback.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	run_comeback solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		run_comeback host & host=$!
		run_comeback guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== comeback, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR|ERROR: The multiplayer instance)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = tidy ]; then
	# Alone, then a host and a guest (use the co-op lock): tools/test.sh tidy [--solo]
	run_tidy() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/tidy.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	run_tidy solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		run_tidy host & host=$!
		run_tidy guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== tidy, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = hookcam ]; then
	# Alone, then a server with nobody at it, which must have no glass. With --coop a host and
	# a guest instead (use the co-op lock).
	bad=0
	if [ "${1:-}" = --coop ]; then
		run_pair() {
			timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/hookcam.tscn -- --save="$tmp/$1.json" --role="$1" >"$tmp/$1.log" 2>&1
		}
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		run_pair host & host=$!
		run_pair guest || bad=1
		wait "$host" || bad=1
		for role in host guest; do
			echo "== hookcam, $role"
			grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log"
			if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
		done
		exit "$bad"
	fi
	for role in solo server; do
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		at=; if [ "$role" = server ]; then at="--server=$tmp/server"; mkdir "$tmp/server"; printf '{"port": 24689}' >"$tmp/server/server.json"; fi
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/hookcam.tscn -- --save="$tmp/$role.json" $at "$@" >"$tmp/$role.log" 2>&1 || bad=1
		echo "== hookcam, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^ +at:' "$tmp/$role.log" | grep -vE 'still in use|leaked|cleanup|clear \('
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = pack ]; then
	# Alone, then a host and a guest (use the co-op lock): tools/test.sh pack [--solo]
	run_pack() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/pack.tscn -- --save="$tmp/$role.json" --role="$role" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	run_pack solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		run_pack host & host=$!
		run_pack guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== pack, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = cafe ]; then
	# Somebody new opens one, then everything part by part, then a cook and somebody who serves: tools/test.sh cafe [--solo]
	run_cafe() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" "res://tests/${scene:-cafe}.tscn" -- --save="$tmp/$log.json" --role="$role" --sync="$tmp" $part >"$tmp/$log.log" 2>&1
	}
	bad=0
	logs="first"
	log=first; part=; scene=cafe_first; run_cafe solo --fixed-fps 60 || bad=1
	scene=
	for part in rules build board visit range squares pass_ kindness people helpers party under elsewhere saves; do
		log=$part; part=--part=$part; logs="$logs $log"
		run_cafe solo --fixed-fps 60 || bad=1
	done
	part=
	if [ "${1:-}" != --solo ]; then
		log=host; run_cafe host & host=$!
		log=guest; run_cafe guest || bad=1
		wait "$host" || bad=1
		logs="$logs host guest"
	fi
	for log in $logs; do
		echo "== cafe, $log"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$log.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$log.log" || ! grep -q '^RESULT ok' "$tmp/$log.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = stock ]; then
	# How a restaurant gets its food: a hired fisher, the market boat, the wanted board. Part by part, then two players: tools/test.sh stock [--solo|--coop]
	run_stock() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/stock.tscn -- --save="$tmp/$log.json" --role="$role" --sync="$tmp" $part >"$tmp/$log.log" 2>&1 </dev/null
	}
	bad=0
	logs=
	if [ "${1:-}" != --coop ]; then
		for part in things words spots fisher trouble two pool keeps board party circle till market market_day beach market_trade together store; do
			log=$part; part=--part=$part; logs="$logs $log"
			run_stock solo --fixed-fps 60 || bad=1
		done
	fi
	part=
	if [ "${1:-}" != --solo ]; then
		log=host; run_stock host & host=$!
		log=guest; run_stock guest || bad=1
		wait "$host" || bad=1
		logs="$logs host guest"
	fi
	for log in $logs; do
		echo "== stock, $log"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$log.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$log.log" || ! grep -q '^RESULT ok' "$tmp/$log.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = table ]; then
	# Catch of the day, dishes of your own and the nutshell belt: alone, or with --coop a host and a guest (coop lock).
	run_table() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-900} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/table.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	if [ "${1:-}" = --coop ]; then
		roles="host guest"
		run_table host & host=$!
		run_table guest || bad=1
		wait "$host" || bad=1
	else
		run_table solo --fixed-fps 60 || bad=1
	fi
	for role in $roles; do
		echo "== table, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR|   *at: )' "$tmp/$role.log" | grep -vE 'still in use|leaked|jolt|Jolt|at: (cleanup|clear) '
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = afloat ]; then
	# The restaurant on the Willow: every part alone, with --coop a host and a guest (use the co-op lock).
	run_afloat() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/afloat.tscn -- --save="$tmp/$log.json" --role="$role" --sync="$tmp" $part >"$tmp/$log.log" 2>&1 </dev/null
	}
	bad=0
	logs=
	part=
	if [ "${1:-}" != --coop ]; then
		for one in ${AFLOAT_PART:-rules build bay rooms cook bakes sail shallow sea isle dock moves saves night tricks moving strings nut walls_ detour sea_door}; do
			log=$one; part=--part=$one; logs="$logs $log"
			run_afloat solo --fixed-fps 60 || bad=1
		done
	else
		logs="host guest"
		log=host; run_afloat host & host=$!
		log=guest; run_afloat guest || bad=1
		wait "$host" || bad=1
	fi
	for log in $logs; do
		echo "== afloat, $log"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^  [a-zA-Z]|^ +at:' "$tmp/$log.log" | grep -vE 'still in use|leaked|Pages in use|at: (cleanup|clear|~)'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$log.log" || ! grep -q '^RESULT ok' "$tmp/$log.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = sky ]; then
	# The hot air balloon and the star pictures, part by part. With --coop a host, a guest and somebody late (use the co-op lock).
	run_sky() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-240} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/sky.tscn -- --save="$tmp/$log.json" --role="$role" --sync="$tmp" $part >"$tmp/$log.log" 2>&1 </dev/null
	}
	bad=0
	logs=
	part=
	if [ "${1:-}" != --coop ]; then
		for one in ${SKY_PART:-shape fly islands settle over_the_side fishing weather keeps words company stars telescope gazing}; do
			log=$one; part=--part=$one; logs="$logs $log"
			run_sky solo --fixed-fps 60 || bad=1
		done
		# And a server with nobody at it.
		if [ -z "${SKY_PART:-}" ]; then
			log=server; logs="$logs $log"; part="--part=server --server=$tmp/server"
			mkdir "$tmp/server"; printf '{"port": 24697, "pause_when_empty": false}' >"$tmp/server/server.json"
			run_sky solo --fixed-fps 60 || bad=1
		fi
	else
		logs="host guest"
		log=host; run_sky host & host=$!
		log=guest; run_sky guest || bad=1
		wait "$host" || bad=1
	fi
	for log in $logs; do
		echo "== sky, $log"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^  [a-zA-Z]|^ +at:' "$tmp/$log.log" | grep -vE 'still in use|leaked|Pages in use|at: (cleanup|clear|~)'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$log.log" || ! grep -q '^RESULT ok' "$tmp/$log.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = trade ]; then
	# Goods, the label, orders and the company, part by part: tools/test.sh trade [--part=jam,label]. With
	# --coop a host and a guest at one pot (use the co-op lock).
	run_trade() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" >"$tmp/$role.log" 2>&1 </dev/null
	}
	bad=0
	if [ "${1:-}" = --coop ]; then
		shift
		roles="host guest"
		run_trade host res://tests/trade.tscn -- --save="$tmp/host.json" --role=host --sync="$tmp" "$@" & host=$!
		run_trade guest res://tests/trade.tscn -- --save="$tmp/guest.json" --role=guest --sync="$tmp" "$@" || bad=1
		wait "$host" || bad=1
	else
		roles=solo
		run_trade solo --fixed-fps 60 res://tests/trade.tscn -- --save="$tmp/solo.json" "$@" || bad=1
	fi
	for role in $roles; do
		echo "== trade, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR|-- )|^ +at:' "$tmp/$role.log" | grep -vE 'still in use|leaked|at: (cleanup|clear|~)'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = scoop ]; then
	# The ice cream counter and the dinner show, part by part. With --coop a host and a guest (use the co-op lock).
	run_scoop() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" "res://tests/$scene.tscn" -- --save="$tmp/$log.json" --role="$role" --sync="$tmp/$scene" $part >"$tmp/$log.log" 2>&1 </dev/null
	}
	bad=0
	logs=
	part=
	mkdir "$tmp/scoop" "$tmp/show"
	if [ "${1:-}" != --coop ]; then
		for one in ${SCOOP_PART:-things words way making swimmers patience trouble treats seasons down stage show band stays act broken played show_words}; do
			scene=scoop
			case "$one" in stage|show|band|stays|act|broken|played|show_words) scene=show ;; esac
			log=$one; part=--part=$one; logs="$logs $log"
			run_scoop solo --fixed-fps 60 || bad=1
		done
		# And a server with nobody at it.
		scene=show; log=server; logs="$logs $log"; part="--server=$tmp/server"
		mkdir "$tmp/server"; printf '{"port": 24693, "pause_when_empty": false}' >"$tmp/server/server.json"
		run_scoop server --fixed-fps 60 || bad=1
	else
		# One pair at the counter, then another one on the stage.
		for scene in scoop show; do
			logs="$logs $scene-host $scene-guest"
			log=$scene-host; run_scoop host & host=$!
			log=$scene-guest; run_scoop guest || bad=1
			wait "$host" || bad=1
		done
	fi
	for log in $logs; do
		echo "== scoop, $log"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^  [a-zA-Z]|^ +at:' "$tmp/$log.log" | grep -vE 'still in use|leaked|Pages in use|at: (cleanup|clear|~)'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$log.log" || ! grep -q '^RESULT ok' "$tmp/$log.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = dawn ]; then
	# How a new world begins, part by part, alone. With --coop two, four, a host who leaves and a server (use the co-op lock).
	run_dawn() {
		log=$1; part=$2; who=$3; shift 3
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		mkdir -p "$tmp/sync_$group"
		timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/dawn.tscn -- --save="$tmp/$log.json" --part="$part" --who="$who" --sync="$tmp/sync_$group" $extra >"$tmp/$log.log" 2>&1 </dev/null
	}
	bad=0
	logs=
	extra=
	group=solo
	if [ "${1:-}" != --coop ]; then
		for one in ${DAWN_PART:-alone skipped idle wrong closed old again keys still}; do
			logs="$logs $one"
			run_dawn "$one" "$one" Hazel --fixed-fps 60 || bad=1
		done
	else
		for group in ${DAWN_PART:-two four leaves server}; do
			case $group in
				two) logs="$logs host guest late"
					run_dawn host host Hazel & a=$!
					run_dawn guest guest Moss & b=$!
					run_dawn late late Clover || bad=1
					wait $a || bad=1; wait $b || bad=1 ;;
				four) logs="$logs four_host four_1 four_2 four_3"
					run_dawn four_host four_host Hazel & a=$!
					run_dawn four_1 four_guest Moss & b=$!
					run_dawn four_2 four_guest Clover & c=$!
					run_dawn four_3 four_guest Hazel || bad=1
					wait $a || bad=1; wait $b || bad=1; wait $c || bad=1 ;;
				leaves) logs="$logs leaves_host leaves_guest"
					run_dawn leaves_host leaves_host Hazel & a=$!
					run_dawn leaves_guest leaves_guest Moss || bad=1
					wait $a || bad=1 ;;
				server) logs="$logs server server_one server_two"
					mkdir "$tmp/server"; printf '{"port": %s, "pause_when_empty": false}' "${R3D_TEST_PORT:-24988}" >"$tmp/server/server.json"
					extra="--server=$tmp/server"; run_dawn server server "" & a=$!
					extra=
					run_dawn server_one server_one Moss & b=$!
					run_dawn server_two server_two Clover || bad=1
					wait $a || bad=1; wait $b || bad=1 ;;
			esac
		done
	fi
	for log in $logs; do
		echo "== dawn, $log"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^  [a-zA-Z]|^ +at:' "$tmp/$log.log" | grep -vE 'still in use|leaked|Pages in use|at: (cleanup|clear|~)'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$log.log" || ! grep -q '^RESULT ok' "$tmp/$log.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = snug ]; then
	# Snow, the barrel sauna and zip lines, part by part. With --coop a host and a guest (use the co-op lock).
	run_snug() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/snug.tscn -- --save="$tmp/$log.json" --role="$role" --sync="$tmp" $part >"$tmp/$log.log" 2>&1 </dev/null
	}
	bad=0
	logs=
	part=
	if [ "${1:-}" != --coop ]; then
		for one in $([ "${SNUG_PART:-}" = server ] || echo ${SNUG_PART:-things snow spring throws tray saves sauna guests zip zip_folk}); do
			log=$one; part=--part=$one; logs="$logs $log"
			run_snug solo --fixed-fps 60 || bad=1
		done
		if [ -z "${SNUG_PART:-}" ] || [ "$SNUG_PART" = server ]; then
			# And a server with nobody at it.
			log=server; logs="$logs $log"; part="--server=$tmp/server"
			mkdir "$tmp/server"; printf '{"port": 24696, "pause_when_empty": false}' >"$tmp/server/server.json"
			run_snug server --fixed-fps 60 || bad=1
		fi
	else
		logs="host guest"
		log=host; run_snug host & host=$!
		log=guest; run_snug guest || bad=1
		wait "$host" || bad=1
	fi
	for log in $logs; do
		echo "== snug, $log"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^  [a-zA-Z]|^ +at:' "$tmp/$log.log" | grep -vE 'still in use|leaked|Pages in use|at: (cleanup|clear|~)'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$log.log" || ! grep -q '^RESULT ok' "$tmp/$log.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = together ]; then
	# Alone, then a host, a guest, and a third who joins halfway.
	run_together() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout 180 nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/together.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=
	if [ "${1:-}" != --coop ]; then
		roles=solo
		run_together solo --fixed-fps 60 || bad=1
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest late"
		run_together host & host=$!
		run_together late & late=$!
		run_together guest || bad=1
		wait "$host" || bad=1
		wait "$late" || bad=1
	fi
	for role in $roles; do
		echo "== together, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR|   *at: )' "$tmp/$role.log" | grep -vE 'still in use|leaked|at: (cleanup|clear) '
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = couple ]; then
	# Alone, then a host, a guest, and a third who joins halfway.
	run_couple() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-240} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/couple.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=
	if [ "${1:-}" != --coop ]; then
		roles=solo
		run_couple solo --fixed-fps 60 || bad=1
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest late"
		run_couple host & host=$!
		run_couple late & late=$!
		run_couple guest || bad=1
		wait "$host" || bad=1
		wait "$late" || bad=1
	fi
	for role in $roles; do
		echo "== couple, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR|   *at: )' "$tmp/$role.log" | grep -vE 'still in use|leaked|at: (cleanup|clear) '
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = bay ]; then
	# The pier fills up, one fish a day, islanders one at a time: alone, with --coop a host and a guest,
	# with --server somebody on a server nobody plays on, in a world from 0.13.0 (use the coop lock for both).
	run_bay() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/bay.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	if [ "${1:-}" = --coop ]; then
		roles="host guest"
		run_bay host & host=$!
		run_bay guest || bad=1
		wait "$host" || bad=1
	elif [ "${1:-}" = --server ]; then
		roles="visitor"
		mkdir "$tmp/server"; cp tests/from_013/s_world1.sav "$tmp/server/world.sav"
		echo '{"port": 24989, "message": ""}' >"$tmp/server/server.json"
		(until [ -e "$tmp/in" ]; do sleep 1; done; echo "time 21.7"; until [ -e "$tmp/done" ]; do sleep 1; done; echo stop) \
			| timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . -- --server="$tmp/server" --save="$tmp/none.json" >"$tmp/server.log" 2>&1 & server=$!
		run_bay visitor || bad=1
		# A server ends itself with a kill once everything is on disk (Server.close), so look for that.
		touch "$tmp/in" "$tmp/done"; wait "$server"; how=$?
		if [ "$how" = 137 ] && grep -q '^Saving and closing' "$tmp/server.log" && [ -e "$tmp/server/.closed" ]; then
			echo "PASS  the server saved and closed by itself"
		else
			echo "FAIL  the server should save and close by itself (exit $how)"; tail -5 "$tmp/server.log"; bad=1
		fi
		if grep -E '^(SCRIPT ERROR|SHADER ERROR)' -A1 "$tmp/server.log"; then bad=1; fi
	else
		run_bay solo --fixed-fps 60 || bad=1
	fi
	for role in $roles; do
		echo "== bay, $role"
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = play ]; then
	# Music, kites and skipping stones: alone, or with --coop a host and a guest who leaves and comes back (use the coop lock).
	run_play() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/play.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	if [ "${1:-}" = --coop ]; then
		roles="host guest"
		run_play host & host=$!
		run_play guest || bad=1
		wait "$host" || bad=1
	else
		run_play solo --fixed-fps 60 || bad=1
	fi
	for role in $roles; do
		echo "== play, $role"
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = gifts ]; then
	# Alone, or with --coop a host and a guest who leaves and comes back (use the coop lock).
	run_gifts() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/gifts.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	if [ "${1:-}" = --coop ]; then
		roles="host guest"
		run_gifts host & host=$!
		run_gifts guest || bad=1
		wait "$host" || bad=1
	else
		run_gifts solo --fixed-fps 60 || bad=1
	fi
	for role in $roles; do
		echo "== gifts, $role"
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = all_parts ]; then
	# A home with all the new parts together: alone, then a host and a guest. --speed measures a big one.
	# --cosy: the tree, the chair, records, tea, a night place and the Coconut, both at the same thing at once.
	# --evening: a restaurant with its stage, the counter and the pier in the evening, the same way.
	run_all() {
		role=$1; scene=$2; shift 2
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-240} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" "res://tests/$scene.tscn" -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=
	pair=all_parts_pair
	if [ "${1:-}" = --speed ]; then pair=all_parts_speed; fi
	if [ "${1:-}" = --cosy ]; then pair=cosy_pair; fi
	if [ "${1:-}" = --evening ]; then pair=evening_pair; fi
	if [ "${1:-}" != --coop ] && [ "${1:-}" != --speed ] && [ "${1:-}" != --cosy ] && [ "${1:-}" != --evening ]; then
		roles=solo
		run_all solo all_parts --fixed-fps 60 || bad=1
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest"
		run_all host $pair & host=$!
		run_all guest $pair || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== all_parts, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR|   *at: )' "$tmp/$role.log" | grep -vE 'still in use|leaked|at: (cleanup|clear) '
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = from_012 ] || [ "$name" = from_013 ] || [ "$name" = from_015 ] || [ "$name" = join ]; then
	# A world that the older version itself wrote, opened from a copy. See tests/old_world.gd.
	# join: the same, for what got cheaper, moved or left the menus in 0.15.0.
	from=$name; if [ "$name" = join ]; then from=from_013; fi
	if [ "$name" = from_015 ]; then unset R3D_KEYS; fi          # the first start after an update decides about the keys itself
	cp tests/"$from"/* "$tmp"/
	timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/"$name".tscn -- --save="$tmp/s.json" >"$tmp/log" 2>&1
	grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR| )' "$tmp/log" | grep -v 'at: '
	if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/log" || ! grep -q '^RESULT ok' "$tmp/log"; then exit 1; fi
	exit 0
fi
if [ "$name" = blueprint ]; then
	# A home drawn from above and built from its blue ghosts: alone, then two on one plan (use the co-op lock for that)
	run_plan() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-160} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/blueprint.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=
	if [ "${1:-}" != --coop ]; then
		roles=solo
		run_plan solo --fixed-fps 60 || bad=1
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest"
		run_plan host & host=$!
		run_plan guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== blueprint, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = even ]; then
	# Does everything move evenly on a friend's screen? A host and a guest (use the co-op lock).
	run_even() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-160} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/even.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	run_even host & host=$!
	run_even guest || bad=1
	wait "$host" || bad=1
	for role in host guest; do
		echo "== even, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = shiplooks ]; then
	run_looks() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/shiplooks.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	run_looks solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		run_looks host & host=$!
		run_looks guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== shiplooks, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = swim ]; then
	wait_memory() {
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	}
	run_swim() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/swim.tscn -- --role="$role" --save="$tmp/$role.json" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	if [ "${1:-}" != --network ]; then
		wait_memory
		run_swim solo --fixed-fps 60 || bad=1
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest"
		wait_memory
		run_swim host & host=$!
		run_swim guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		if [ -f "$tmp/$role.log" ]; then
			echo "== swim, $role"
			grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/$role.log"
			if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log"; then bad=1; fi
		fi
	done
	exit "$bad"
fi
if [ "$name" = deep ]; then
	# Alone, or with --coop also a host and a guest (they share a port, use the coop lock).
	run_deep() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/deep.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	if [ "${1:-}" = --coop ]; then
		roles="host guest"
		run_deep host & host=$!
		run_deep guest || bad=1
		wait "$host" || bad=1
	else
		run_deep solo --fixed-fps 60 || bad=1
	fi
	for role in $roles; do
		echo "== deep, $role"
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = subs ]; then
	# The Hazelnut and the fittings alone, or with --coop a host and a guest (use the coop lock).
	run_subs() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/subs.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	if [ "${1:-}" = --coop ]; then
		roles="host guest"
		run_subs host & host=$!
		run_subs guest || bad=1
		wait "$host" || bad=1
	else
		run_subs solo --fixed-fps 60 || bad=1
	fi
	for role in $roles; do
		echo "== subs, $role"
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = subtools ]; then
	wait_memory() {
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	}
	run_subtools() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/subtools.tscn -- --role="$role" --save="$tmp/$role.json" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	wait_memory
	run_subtools solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		wait_memory
		run_subtools host & host=$!
		run_subtools guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== subtools, $role"
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = finds ]; then
	wait_for_memory() {
		while [ "$(awk '/MemAvailable/{print $2}' /proc/meminfo)" -lt 8000000 ]; do sleep 5; done
	}
	run_finds() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/finds.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" "$@" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	wait_for_memory
	timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/finds.tscn -- --save="$tmp/solo.json" "$@" >"$tmp/solo.log" 2>&1 || bad=1
	if [ "$1" != --solo ]; then
		roles="solo host guest"
		wait_for_memory
		run_finds host "$@" & host=$!
		run_finds guest "$@" || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== finds, $role"
		grep -vE '^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system|leaked at exit' "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = neighbours ] || [ "$name" = visits ]; then
	run_neighbours() {
		role=$1; shift
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 2; done
		steady=
		if [ "$name$role" = visitssolo ]; then steady="--fixed-fps 60"; fi
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . $steady "res://tests/$name.tscn" -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" "$@" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	run_neighbours solo "$@" || bad=1
	if [ "$1" != --solo ]; then
		roles="$roles host guest"
		run_neighbours host "$@" & host=$!
		run_neighbours guest "$@" || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== $name, $role"
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^SCRIPT ERROR|^FAIL' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = seasons ]; then
	run_seasons() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/seasons.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	run_seasons solo --fixed-fps 60 || bad=1
	if [ "$1" != --solo ]; then
		roles="solo host guest"
		run_seasons host & host=$!
		run_seasons guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== seasons, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = races ]; then
	run_races() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/races.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	run_races solo --fixed-fps 60 || bad=1
	if [ "$1" != --solo ]; then
		roles="solo host guest"
		run_races host & host=$!
		run_races guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== races, $role"
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR)' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = isles ]; then
	run_isles() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/isles.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" "$@" >"$tmp/$role.log" 2>&1
	}
	bad=0
	if [ "$1" = --solo ]; then
		shift
		roles=solo
		run_isles solo "$@" || bad=1
	else
		roles="host guest"
		run_isles host "$@" & host=$!
		run_isles guest "$@" || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== isles, $role"
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
	done
	exit "$bad"
fi
if [ "$name" = tackle ]; then
	run_tackle() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/tackle.tscn -- --role="$role" --save="$tmp/$role.json" "$@" >"$tmp/$role.log" 2>&1
	}
	bad=0
	timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/tackle.tscn -- --save="$tmp/solo.json" "$@" >"$tmp/solo.log" 2>&1 || bad=1
	run_tackle host "$@" & host=$!
	run_tackle friend "$@" || bad=1
	wait "$host" || bad=1
	for role in solo host friend; do
		echo "== tackle, $role"
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
	done
	exit "$bad"
fi
if [ "$name" = fixes ]; then
	run_fixes() {
		role=$1
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/fixes.tscn -- --role="$role" --save="$tmp/$role.json" >"$tmp/$role.log" 2>&1
	}
	bad=0
	timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/fixes.tscn -- --save="$tmp/solo.json" >"$tmp/solo.log" 2>&1 || bad=1
	run_fixes profile_host & host=$!
	run_fixes profile_guest || bad=1
	wait "$host" || bad=1
	for role in solo profile_host profile_guest; do
		echo "== fixes, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR)' "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR)' "$tmp/$role.log"; then bad=1; fi
	done
	mkdir "$tmp/server"
	printf '{"name": "Keep this", "port": 24684, "password": "test"\n' >"$tmp/expected"
	cp "$tmp/expected" "$tmp/server/server.json"
	timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . -- --server="$tmp/server" --save="$tmp/server-player.json" >"$tmp/server.log" 2>&1
	if [ "$?" = 1 ] && cmp -s "$tmp/expected" "$tmp/server/server.json"; then
		echo "PASS  malformed server.json stops startup and stays byte-for-byte intact"
	else
		echo "FAIL  malformed server.json should stop startup without being overwritten"
		cat "$tmp/server.log"
		bad=1
	fi
	exit "$bad"
fi
if [ "$name" = garden ]; then
	run_garden() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/garden.tscn -- --role="$role" --save="$tmp/$role.json" "$@" >"$tmp/$role.log" 2>&1
	}
	bad=0
	if [ "$1" = --coop ]; then
		shift
		run_garden host "$@" & host=$!
		run_garden guest "$@" || bad=1
		wait "$host" || bad=1
		for role in host guest; do
			echo "== garden, $role"
			grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|ERROR)' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		done
	else
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/garden.tscn -- --save="$tmp/solo.json" "$@" >"$tmp/solo.log" 2>&1 || bad=1
		grep -vE '^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/solo.log"
	fi
	for log in "$tmp"/*.log; do
		if grep -qE '^SCRIPT ERROR|^FAIL' "$log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = walls ]; then
	wait_memory() {
		while [ "$(awk '/^MemAvailable:/ { print $2 }' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
	}
	run_walls() {
		role=$1; shift
		wait_memory
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/walls.tscn -- --save="$tmp/$role.json" --role="$role" >"$tmp/$role.log" 2>&1
	}
	bad=0
	run_walls solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		run_walls host & host=$!
		run_walls guest || bad=1
		wait "$host" || bad=1
	fi
	for log in "$tmp"/*.log; do
		echo "== walls, $(basename "$log" .log)"
		grep -vE '^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|jolt_job_system' "$log"
		if grep -qE '^(FAIL|SCRIPT ERROR)' "$log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = animals ]; then
	run_animals() {
		role=$1; shift
		fps=
		if [ "$role" = solo ]; then fps="--fixed-fps 60"; fi
		while [ "$(awk '/MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . $fps res://tests/animals.tscn -- --save="$tmp/$role.json" --role="$role" "$@" >"$tmp/$role.log" 2>&1
	}
	bad=0
	run_animals solo "$@" || bad=1
	roles=solo
	if [ "$1" != --solo ]; then
		roles="solo host guest"
		run_animals host "$@" & host=$!
		run_animals guest "$@" || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== animals, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|ERROR)' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = power ] || [ "$name" = water ]; then
	run_pair() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/$name.tscn -- --save="$tmp/$role.json" --role="$role" "$@" >"$tmp/$role.log" 2>&1
	}
	bad=0
	timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/$name.tscn -- --save="$tmp/solo.json" "$@" >"$tmp/solo.log" 2>&1 || bad=1
	run_pair host "$@" & host=$!
	run_pair guest "$@" || bad=1
	wait "$host" || bad=1
	for role in solo host guest; do
		echo "== $name, $role"
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
	done
	exit "$bad"
fi
if [ "$name" = reefhome ] && [ "${1:-}" = --coop ]; then
	# A host and a guest in one home (use the co-op lock): tools/test.sh reefhome --coop
	run_reefhome() {
		role=$1
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/reefhome.tscn -- --save="$tmp/$role.json" --role="$role" >"$tmp/$role.log" 2>&1
	}
	bad=0
	run_reefhome host & host=$!
	run_reefhome guest || bad=1
	wait "$host" || bad=1
	for role in host guest; do
		echo "== reefhome, $role"
		grep -E '^(PASS|FAIL|RESULT)|SCRIPT ERROR|^ERROR' "$tmp/$role.log" | grep -vE 'still in use|leaked'
	done
	exit "$bad"
fi
if [ "$name" = homely ] || [ "$name" = deck ] && [ "$1" = --coop ]; then
	shift
	run_homely() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/$name.tscn -- --save="$tmp/$role.json" --role="$role" "$@" >"$tmp/$role.log" 2>&1
	}
	bad=0
	run_homely host "$@" & host=$!
	run_homely guest "$@" || bad=1
	wait "$host" || bad=1
	for role in host guest; do
		echo "== $name, $role"
		grep -E '^(PASS|FAIL|RESULT)|SCRIPT ERROR|^ERROR' "$tmp/$role.log" | grep -vE 'still in use|leaked'
	done
	exit "$bad"
fi
if [ "$name" = ship ]; then
	run_ship() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . res://tests/ship.tscn -- --role="$role" --sync="$tmp" --save="$tmp/$role.json" "$@" >"$tmp/$role.log" 2>&1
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
	timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/ship.tscn -- --save="$tmp/t.json" "$@" >"$tmp/solo.log" 2>&1
	bad=$?
	grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/solo.log"
	exit "$bad"
fi
if [ "$name" = willow ]; then
	run_willow() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/willow.tscn -- --role="$role" --save="$tmp/$role.json" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	run_willow solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		run_willow host & host=$!
		run_willow guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== willow, $role"
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = coconut ]; then
	run_coconut() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/coconut.tscn -- --role="$role" --save="$tmp/$role.json" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	# Alone, with --coop a host and a guest (use the co-op lock).
	bad=0
	roles=solo
	if [ "${1:-}" != --coop ]; then
		run_coconut solo --fixed-fps 60 || bad=1
	else
		roles="host guest"
		run_coconut host & host=$!
		run_coconut guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== coconut, $role"
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = crumpet ]; then
	run_crumpet() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/crumpet.tscn -- --role="$role" --save="$tmp/$role.json" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	# Alone, with --coop a host and a guest (use the co-op lock).
	bad=0
	roles=solo
	if [ "${1:-}" != --coop ]; then
		run_crumpet solo --fixed-fps 60 || bad=1
	else
		roles="host guest"
		run_crumpet host & host=$!
		run_crumpet guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== crumpet, $role"
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = little ]; then
	run_little() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/little.tscn -- --role="$role" --save="$tmp/$role.json" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	# Alone, with --coop a host and a guest (use the co-op lock).
	bad=0
	roles=solo
	if [ "${1:-}" != --coop ]; then
		run_little solo --fixed-fps 60 || bad=1
	else
		roles="host guest"
		run_little host & host=$!
		run_little guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== little, $role"
		grep -vE '^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system' "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = bees ]; then
	# The bee suit, the bee house, bees in the garden and honey kinds, alone, then a host and a guest.
	wait_memory() {
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
	}
	run_bees() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/bees.tscn -- --role="$role" --save="$tmp/$role.json" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles="solo"
	wait_memory
	run_bees solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		wait_memory
		run_bees host & host=$!
		run_bees guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== bees, $role"
		grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = smores ]; then
	# Cocoa, the campfire sweets, toasting and s'mores, alone, then a host and a guest.
	wait_memory() {
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
	}
	run_smores() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/smores.tscn -- --role="$role" --save="$tmp/$role.json" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles="solo"
	wait_memory
	run_smores solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		wait_memory
		run_smores host & host=$!
		run_smores guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== smores, $role"
		grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = own_plants ]; then
	# Plants people grow themselves, alone, then a host and a guest: tools/test.sh own_plants [--solo]
	wait_memory() {
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
	}
	run_own_plants() {
		role=$1; shift
		timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/own_plants.tscn -- --role="$role" --save="$tmp/$role.json" --sync="$tmp" >"$tmp/$role.log" 2>&1 </dev/null
	}
	bad=0
	roles="solo"
	wait_memory
	run_own_plants solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		wait_memory
		run_own_plants host & host=$!
		run_own_plants guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== own_plants, $role"
		grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = farming ]; then
	# Holding to work a whole bed, fruit trees, seasonal crops and the farm stand, alone, then a host and a guest.
	wait_memory() {
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
	}
	run_farming() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/farming.tscn -- --role="$role" --save="$tmp/$role.json" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles="solo"
	wait_memory
	run_farming solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		wait_memory
		run_farming host & host=$!
		run_farming guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== farming, $role"
		grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = seafarm ]; then
	# Beds in the sea, a shelf garden in a pod, mussels, the pen, the snail and the kitchen, alone, then a host and a guest.
	wait_memory() {
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
	}
	run_seafarm() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/seafarm.tscn -- --role="$role" --save="$tmp/$role.json" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles="solo"
	wait_memory
	run_seafarm solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		wait_memory
		run_seafarm host & host=$!
		run_seafarm guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== seafarm, $role"
		grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = greenhouse ]; then
	# The greenhouse: building it, its door, warm beds, cocoa, rain, alone, then a host and a guest.
	wait_memory() {
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
	}
	run_greenhouse() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/greenhouse.tscn -- --role="$role" --save="$tmp/$role.json" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles="solo"
	wait_memory
	run_greenhouse solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		wait_memory
		run_greenhouse host & host=$!
		run_greenhouse guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== greenhouse, $role"
		grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = baking ]; then
	# Wheat, the mill, the bowl and every tin, the oven, cakes on a table, alone, then a host and a guest.
	wait_memory() {
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
	}
	run_baking() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/baking.tscn -- --role="$role" --save="$tmp/$role.json" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles="solo"
	wait_memory
	run_baking solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		wait_memory
		run_baking host & host=$!
		run_baking guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== baking, $role"
		grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = cooking ]; then
	wait_memory() {
		while [ "$(awk '/MemAvailable/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 5; done
	}
	run_kitchen() {
		role=$1; shift
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/cooking.tscn -- --role="$role" --save="$tmp/$role.json" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles="solo"
	wait_memory
	run_kitchen solo --fixed-fps 60 || bad=1
	if [ "$1" != --solo ]; then
		roles="solo host guest"
		wait_memory
		run_kitchen host & host=$!
		run_kitchen guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== cooking, $role"
		grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^FAIL|^SCRIPT ERROR' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = seapower ]; then
	# Alone, then a host and a guest (use the co-op lock): tools/test.sh seapower [--solo]
	run_sparks() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-160} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/seapower.tscn -- --save="$tmp/$role.json" --role="$role" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	run_sparks solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		run_sparks host & host=$!
		run_sparks guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== seapower, $role"
		grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = great ] || [ "$name" = outside ] || [ "$name" = nest ]; then
	# The bell at the pier's end, and what happens far out: alone, or a host and a guest (use the co-op lock): tools/test.sh great|outside|nest [--coop]
	run_great() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/$name.tscn -- --save="$tmp/$role.json" --role="$role" >"$tmp/$role.log" 2>&1 </dev/null
	}
	bad=0
	if [ "${1:-}" = --coop ]; then
		roles="host guest"
		run_great host & host=$!
		run_great guest || bad=1
		wait "$host" || bad=1
	else
		roles=solo
		run_great solo --fixed-fps 30 || bad=1
	fi
	for role in $roles; do
		echo "== $name, $role"
		grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = deeds ] || [ "$name" = building ]; then
	# deeds: the little achievements, the page behind Tab, what shows up when. building: pieces from the pack
	# and the hotbar. Alone, or with --coop a host and a guest (use the co-op lock)
	run_deeds() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" "res://tests/$name.tscn" -- --save="$tmp/$role.json" --role="$role" >"$tmp/$role.log" 2>&1 </dev/null
	}
	bad=0
	roles=solo
	if [ "${1:-}" = --coop ]; then
		roles="host guest"
		run_deeds host & host=$!
		run_deeds guest || bad=1
		wait "$host" || bad=1
	else
		run_deeds solo --fixed-fps 60 || bad=1
	fi
	for role in $roles; do
		echo "== $name, $role"
		grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = surprises ]; then
	# The days that are different: alone, --coop a host and a guest, --server a guest on a server. --part=raft,snail for some
	run_odd() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . $steady res://tests/surprises.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" "$@" >"$tmp/$role.log" 2>&1 </dev/null
	}
	bad=0
	steady=
	if [ "${1:-}" = --coop ]; then
		shift; roles="host guest"
		run_odd host "$@" & host=$!
		run_odd guest "$@" || bad=1
		wait "$host" || bad=1
	elif [ "${1:-}" = --server ]; then
		roles="visitor"
		mkdir "$tmp/server"; cp tests/from_013/s_world1.sav "$tmp/server/world.sav"
		echo '{"port": 57003, "message": ""}' >"$tmp/server/server.json"
		# Every time she asks for it the next morning comes.
		(n=0; until [ -e "$tmp/done" ]; do if [ -e "$tmp/next$n" ]; then echo "time 7"; n=$((n + 1)); fi; sleep 0.3; done; echo stop) \
			| timeout ${LIMIT:-300} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . -- --server="$tmp/server" --save="$tmp/none.json" >"$tmp/server.log" 2>&1 & server=$!
		run_odd visitor || bad=1
		touch "$tmp/done"; wait "$server"
		if ! grep -q '^Saving and closing' "$tmp/server.log"; then echo "FAIL  the server should save and close"; tail -5 "$tmp/server.log"; bad=1; fi
		if grep -E '^(SCRIPT ERROR|SHADER ERROR)' -A1 "$tmp/server.log"; then bad=1; fi
	else
		roles=solo; steady="--fixed-fps 60"
		run_odd solo "$@" || bad=1
	fi
	for role in $roles; do
		echo "== surprises, $role"
		grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = nights ]; then
	# Alone, then a host and a guest (use the co-op lock): tools/test.sh nights [--solo]
	run_nights() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-200} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/nights.tscn -- --save="$tmp/$role.json" --role="$role" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles=solo
	run_nights solo --fixed-fps 60 || bad=1
	if [ "${1:-}" != --solo ]; then
		roles="solo host guest"
		run_nights host & host=$!
		run_nights guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== nights, $role"
		grep -vE "^$|ObjectDB|still in use|leaked|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = upstairs ]; then
	# The balcony of a restaurant, part by part, then a host and a guest who builds one: tools/test.sh upstairs [--solo|--coop]
	run_upstairs() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-280} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/upstairs.tscn -- --save="$tmp/$log.json" --role="$role" --sync="$tmp" $part >"$tmp/$log.log" 2>&1 </dev/null
	}
	bad=0; logs=
	if [ "${1:-}" != --coop ]; then
		for part in ${PARTS:-rules ways feet house sea staff storeys saves speed}; do
			log=$part; part=--part=$part; logs="$logs $log"
			run_upstairs solo --fixed-fps 60 || bad=1
		done
	fi
	part=
	if [ "${1:-}" != --solo ]; then
		log=host; run_upstairs host & host=$!
		log=guest; run_upstairs guest || bad=1
		wait "$host" || bad=1
		logs="$logs host guest"
	fi
	for log in $logs; do
		echo "== upstairs, $log"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$log.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$log.log" || ! grep -q '^RESULT ok' "$tmp/$log.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = hired ]; then
	# People who gather for a chest: a day and a night alone, then a guest who hires: tools/test.sh hired [--solo|--coop]
	run_hired() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		as=$role; part=
		case $role in day|later|fish|swim) as=solo; part=--part=$role ;; esac
		timeout ${LIMIT:-280} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/hired.tscn -- --save="$tmp/$role.json" --role="$as" --sync="$tmp" $part >"$tmp/$role.log" 2>&1
	}
	bad=0; roles=
	if [ "${1:-}" != --coop ]; then
		for part in day later fish swim; do roles="$roles $part"; run_hired $part --fixed-fps 60 || bad=1; done
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest"
		run_hired host & host=$!
		run_hired guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== hired, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = printing ]; then
	# The shop's printer: alone with real keys, part by part, then a host and a guest at one knob: tools/test.sh printing [--solo|--coop] [--part=print]
	run_printing() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		as=$role; part=
		case $role in host|guest) ;; *) as=solo; part=--part=$role ;; esac
		timeout ${LIMIT:-240} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/printing.tscn -- --save="$tmp/$role.json" --role="$as" --sync="$tmp" $part >"$tmp/$role.log" 2>&1
	}
	bad=0; roles=
	parts="rules sparks print stars loose bucket better kept bad"
	case "${1:-}" in --part=*) parts=${1#--part=}; set -- --solo ;; esac
	if [ "${1:-}" != --coop ]; then
		for part in $parts; do roles="$roles $part"; run_printing $part --fixed-fps 60 || bad=1; done
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest"
		run_printing host & host=$!
		run_printing guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== printing, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR|ERROR: The multiplayer instance)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = delivery ]; then
	# The delivery boat: prices, a day, closing the game, where it can come, then a guest who takes the money: tools/test.sh delivery [--solo|--coop]
	run_delivery() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		as=$role; part=
		case $role in prices|day|kept|places) as=solo; part=--part=$role ;; esac
		timeout ${LIMIT:-280} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/delivery.tscn -- --save="$tmp/$role.json" --role="$as" --sync="$tmp" $part >"$tmp/$role.log" 2>&1
	}
	bad=0; roles=
	if [ "${1:-}" != --coop ]; then
		for part in prices day kept places; do roles="$roles $part"; run_delivery $part --fixed-fps 60 || bad=1; done
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest"
		run_delivery host & host=$!
		run_delivery guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== delivery, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR|ERROR: The multiplayer instance)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = print_shop ]; then
	# The print shop, two parts at a time, then a host and a guest: tools/test.sh print_shop [--solo|--coop]
	# One part: tools/test.sh print_shop --part=money2. money1, money2, money3wall measure a day, beside_shop and beside_alone a restaurant next door.
	run_print_shop() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		as=$role; part=
		case $role in host|guest) ;; *) as=solo; part=--part=$role ;; esac
		timeout ${LIMIT:-280} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/print_shop.tscn -- --save="$tmp/$role.json" --role="$as" --sync="$tmp" $part >"$tmp/$role.log" 2>&1
	}
	bad=0; roles=
	if [ "${1:-}" != --coop ]; then
		case ${1:-} in --part=*) list=$(echo "${1#--part=}" | tr , ' ') ;; *) list="orders hand passer big helper kept bad under ideas money1 money2 money3wall beside_shop beside_alone" ;; esac
		going=
		for part in $list; do
			roles="$roles $part"
			run_print_shop $part --fixed-fps 60 & going="$going $!"
			[ "$(echo $going | wc -w)" -ge 2 ] && { for one in $going; do wait "$one" || bad=1; done; going=; }
		done
		for one in $going; do wait "$one" || bad=1; done
	fi
	if [ "${1:-}" = "" ] || [ "${1:-}" = --coop ]; then
		roles="$roles host guest"
		run_print_shop host & host=$!
		run_print_shop guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== print_shop, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = field ]; then
	# Fields, the little tractor and the farm boxes: alone, then a host and a guest: PART=drive tools/test.sh field [--solo|--coop]
	run_field() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-420} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/field.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0; roles=
	if [ "${1:-}" != --coop ]; then
		roles=solo; run_field solo --fixed-fps 60 || bad=1
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest"
		run_field host & host=$!
		run_field guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== field, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = resort ]; then
	# Everything for visitors on one island: do they get stuck or stand in each other, and does each place still earn?
	# Half a day alone, then a host and a guest: DAYS=2.7 tools/test.sh resort [--solo|--coop]
	run_resort() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-600} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/resort.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0; roles=
	if [ "${1:-}" != --coop ]; then
		roles=solo; run_resort solo --fixed-fps 60 || bad=1
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest"
		run_resort host & host=$!
		run_resort guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== resort, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = lively ]; then
	# The sushi train, popcorn, a neon sign, the jukebox, a dishwasher and a big fridge: alone, then a host and a guest: PART=train tools/test.sh lively [--solo|--coop]
	run_lively() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-420} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/lively.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0; roles=
	if [ "${1:-}" != --coop ]; then
		roles=solo; run_lively solo --fixed-fps 60 || bad=1
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest"
		run_lively host & host=$!
		run_lively guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== lively, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = island_cable ]; then
	# The island cable: the trip with the drum, lamps at night, what is left over: alone, then a host and a guest: PART=trip tools/test.sh island_cable [--solo|--coop]
	run_cable() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-420} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/island_cable.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0; roles=
	if [ "${1:-}" != --coop ]; then
		roles=solo; run_cable solo --fixed-fps 60 || bad=1
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest"
		run_cable host & host=$!
		run_cable guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== island_cable, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = brass ]; then
	# Made by hand on the lathe and the router, and the claw machine: alone, then a host and a guest: PART=turn tools/test.sh brass [--solo|--coop]
	run_brass() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-420} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/brass.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0; roles=
	if [ "${1:-}" != --coop ]; then
		roles=solo; run_brass solo --fixed-fps 60 || bad=1
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest"
		run_brass host & host=$!
		run_brass guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== brass, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = fair ]; then
	# The ferris wheel and the arcade corner, part by part, then a host and a guest: PART=ride tools/test.sh fair [--solo|--coop]
	# PART=econ ECON=hand measures a day, with hand, alone, arcade or mine.
	run_fair() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-420} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/fair.tscn -- --save="$tmp/$log.json" --role="$role" --sync="$tmp" >"$tmp/$log.log" 2>&1 </dev/null
	}
	bad=0; logs=
	if [ "${1:-}" != --coop ]; then
		for one in $(echo "${PART:-data place turn people alone ride down games play crabs diners saved}" | tr , ' '); do
			log=$one; logs="$logs $one"
			PART=$one run_fair solo --fixed-fps 60 || bad=1
		done
	fi
	if [ "${1:-}" != --solo ]; then
		logs="$logs host guest"
		(log=host; run_fair host) & host=$!
		(log=guest; run_fair guest) || bad=1
		wait "$host" || bad=1
	fi
	for log in $logs; do
		echo "== fair, $log"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$log.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$log.log" || ! grep -q '^RESULT ok' "$tmp/$log.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = electric ]; then
	# The stove, the fryer, coffee and waffles on sparks: alone, then a host and a guest: PART=fryer tools/test.sh electric [--solo|--coop]
	run_electric() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-420} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/electric.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0; roles=
	if [ "${1:-}" != --coop ]; then
		roles=solo; run_electric solo --fixed-fps 60 || bad=1
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest"
		run_electric host & host=$!
		run_electric guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== electric, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = bar ]; then
	# The coffee bar and a barista: part by part alone, then a host and a guest: PART=barista tools/test.sh bar [--solo|--coop]
	run_bar() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-420} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/bar.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/${log:-$role}.log" 2>&1
	}
	bad=0; roles=
	if [ "${1:-}" != --coop ]; then
		for one in $(echo "${PART:-piece stools coffee_only waffle_too hired barista learns why stored kept below}" | tr , ' '); do
			roles="$roles $one"
			(log=$one; PART=$one run_bar solo --fixed-fps $([ $one = days ] && echo 20 || echo 60)) || bad=1
		done
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest"
		run_bar host & host=$!
		run_bar guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== bar, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = grand ]; then
	# The tunnel, the grand furniture and the lighthouse: alone, then a host and a guest: tools/test.sh grand [--solo|--coop]
	run_grand() {
		role=$1; shift
		while [ "$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)" -lt 8388608 ]; do sleep 3; done
		timeout ${LIMIT:-280} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . "$@" res://tests/grand.tscn -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" >"$tmp/$role.log" 2>&1
	}
	bad=0; roles=
	if [ "${1:-}" != --coop ]; then
		roles=solo; run_grand solo --fixed-fps 60 || bad=1
	fi
	if [ "${1:-}" != --solo ]; then
		roles="$roles host guest"
		run_grand host & host=$!
		run_grand guest || bad=1
		wait "$host" || bad=1
	fi
	for role in $roles; do
		echo "== grand, $role"
		grep -E '^(PASS|FAIL|RESULT|NOTE|SCRIPT ERROR|SHADER ERROR|ERROR)|^          at:' "$tmp/$role.log" | grep -vE 'still in use|leaked'
		if grep -qE '^(FAIL|SCRIPT ERROR|SHADER ERROR)' "$tmp/$role.log" || ! grep -q '^RESULT ok' "$tmp/$role.log"; then bad=1; fi
	done
	exit "$bad"
fi
if [ "$name" = talk ] || [ "$name" = sing ] || [ "$name" = making ] || [ "$name" = coop ]; then
	run_pair() {
		role=$1; shift
		steady=
		if [ "$name$role" = visitssolo ]; then steady="--fixed-fps 60"; fi
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . $steady "res://tests/$name.tscn" -- --save="$tmp/$role.json" --role="$role" --sync="$tmp" "$@" >"$tmp/$role.log" 2>&1
	}
	bad=0
	roles="host guest"
	if [ "$name" = making ]; then
		timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/making.tscn -- --save="$tmp/solo.json" "$@" >"$tmp/solo.log" 2>&1 || bad=1
		roles="solo $roles"
	fi
	run_pair host "$@" & host=$!
	run_pair guest "$@" || bad=1
	wait "$host" || bad=1
	for role in $roles; do
		echo "== $name, $role"
		grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" "$tmp/$role.log"
	done
	exit "$bad"
fi
timeout ${LIMIT:-120} nice -n 19 taskset -c 12-19 godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/$name.tscn -- --save="$tmp/t.json" "$@" 2>&1 \
	| grep -vE "^$|ObjectDB|still in use|at: (cleanup|clear) |^Godot Engine|Jolt Physics job|jolt_job_system" | awk "!seen[\$0]++"
