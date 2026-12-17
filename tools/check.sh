#!/bin/sh
# Root causes only: hides the errors that just follow from another broken script.
cd "$(dirname "$0")/.."
export XDG_DATA_HOME="$PWD/.test_home"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
t="$tmp/log"
timeout 120 nice -n 19 taskset -c 16-19 godot --headless --audio-driver Dummy --path . --import >/dev/null 2>&1
timeout 120 nice -n 19 taskset -c 16-19 godot --headless --audio-driver Dummy --path . --quit-after 90 -- --save="$tmp/save.json" >"$t" 2>&1
grep -A1 -E 'SCRIPT ERROR|^ERROR|Shader|SHADER' "$t" | grep -vE 'Could not resolve class|Could not parse global class|Could not resolve external class member|Failed to compile depended scripts|still in use|cleanup|clear \(|^--' | awk '/ERROR/{e=$0;getline;print e" |"$0;next}{print}' | sort | uniq -c | sort -rn | head -${1:-25}
