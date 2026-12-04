#!/bin/sh
# Run from any directory. Every invocation creates a new profile and preserves its logs.
set -eu
project=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
engine=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
work=$(mktemp -d "${TMPDIR:-/tmp}/underpass-qa.XXXXXX")
export UNDERPASS_DATA_DIR="$work/profile"
mkdir "$UNDERPASS_DATA_DIR"
echo "QA evidence: $work"
check_log() {
    if grep -E 'SCRIPT ERROR|(^|[[:space:]])ERROR:' "$1"; then exit 1; fi
}
"$engine" --headless --path "$project" --log-file "$work/import.log" --import > "$work/import-console.log" 2>&1
check_log "$work/import-console.log"
"$engine" --headless --path "$project" --log-file "$work/launch.log" --quit-after 10
check_log "$work/launch.log"
UNDERPASS_DATA_DIR="$work/contracts-profile" "$engine" --headless --path "$project" --log-file "$work/contracts.log" res://tests/contracts.tscn
check_log "$work/contracts.log"
grep -F "PASS contracts " "$work/contracts.log"
for route in apart together persistence; do
    "$engine" --headless --fixed-fps 60 --quit-after 45000 --path "$project" --log-file "$work/$route.log" res://tests/walkthrough.tscn -- "$route"
    check_log "$work/$route.log"
    grep -F "PASS $route " "$work/$route.log"
done
