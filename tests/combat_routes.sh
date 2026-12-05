#!/bin/sh
# Source or exported PCK. Every run owns a fresh profile and retained logs.
set -eu
project=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
engine=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
work=$(mktemp -d "${TMPDIR:-/tmp}/underpass-combat.XXXXXX")
echo "Combat route logs: $work"
scene=res://tests/combat_route.tscn
if [ "$#" -eq 1 ]; then
    app=$(CDPATH= cd -- "$1" && pwd)
    pack="$app/Contents/Resources/UNDERPASS.pck"
    test -s "$pack"
    cp "$project/tests/combat_route.gd" "$project/tests/combat_route.tscn" "$work/"
    scene="$work/combat_route.tscn"
    cd "$work"
    set -- --main-pack "$pack"
else
    set -- --path "$project"
fi
for route in crossing wall survival retry interrupted-pickup ferry-call; do
    fps=60
    if [ "$route" = wall ]; then fps=30; fi
    UNDERPASS_DATA_DIR="$work/$route-profile" "$engine" --headless --fixed-fps "$fps" --quit-after 30000 \
        --log-file "$work/$route.log" "$@" "$scene" -- "$route"
    if grep -E 'SCRIPT ERROR|^ERROR:' "$work/$route.log"; then exit 1; fi
    grep -F "PASS $route " "$work/$route.log"
done
