#!/bin/sh
# Source or exported PCK. Every run owns a fresh profile and retained logs.
set -eu
project=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
engine=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
work=$(mktemp -d "${TMPDIR:-/tmp}/underpass-combat.XXXXXX")
echo "Combat route logs: $work"
scene=res://tests/combat_route.tscn
footwear_scene=res://tests/pickup_clearance.tscn
regression="crossing wall survival retry interrupted-pickup ferry-call"
routes="$regression equipment edge-pickup camera health"
if [ "$#" -eq 1 ]; then
    app=$(CDPATH= cd -- "$1" && pwd)
    pack="$app/Contents/Resources/UNDERPASS.pck"
    test -s "$pack"
    pack_hash=$(shasum -a 256 "$pack" | cut -d ' ' -f 1)
    echo "$pack_hash  UNDERPASS.pck" > "$work/pack.sha256"
    if [ "$pack_hash" = 3283711aec094ee2170b9ae3ff6e0cf0951f3f05b84c9e2a229b930b794b2fca ]; then
        # The published RC1 has a fixed camera; its opening is the motion baseline.
        routes="$regression encounter"
    fi
    cp "$project/tests/combat_route.gd" "$project/tests/combat_route.tscn" "$project/tests/pickup_clearance.gd" "$project/tests/pickup_clearance.tscn" "$work/"
    scene="$work/combat_route.tscn"
    footwear_scene="$work/pickup_clearance.tscn"
    cd "$work"
    set -- --main-pack "$pack"
else
    set -- --path "$project"
fi
# Set UNDERPASS_ROUTES to run selected routes, e.g. "encounter camera".
for route in ${UNDERPASS_ROUTES:-$routes}; do
    fps=60
    route_scene=$scene
    case "$route" in equipment|edge-pickup) route_scene=$footwear_scene ;; esac
    if [ "$route" = wall ]; then fps=30; fi
    UNDERPASS_DATA_DIR="$work/$route-profile" "$engine" --headless --fixed-fps "$fps" --quit-after 30000 \
        --log-file "$work/$route.log" "$@" "$route_scene" -- "$route"
    if grep -E 'SCRIPT ERROR|^ERROR:' "$work/$route.log"; then exit 1; fi
    grep -F "PASS $route " "$work/$route.log"
done
