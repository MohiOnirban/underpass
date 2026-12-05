#!/bin/sh
# Capture the active character under outdoor and tunnel lighting using the real game scene.
set -eu
if [ "$#" -ne 2 ]; then
    echo "Usage: sh tools/review_character.sh source|/path/to/UNDERPASS.app output-directory" >&2
    exit 2
fi
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
mkdir -p "$2"
output=$(CDPATH= cd -- "$2" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/underpass-character.XXXXXX")
engine=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
case "$1" in
    source) scene=res://tests/character_review.tscn; set -- --path "$root" ;;
    *)
        app=$(CDPATH= cd -- "$1" && pwd)
        pack="$app/Contents/Resources/UNDERPASS.pck"
        test -s "$pack"
        cp "$root/tests/character_review.gd" "$root/tests/character_review.tscn" "$root/tests/combat_route.gd" "$work/"
        scene="$work/character_review.tscn"
        set -- --main-pack "$pack"
        cd "$work" ;;
esac
trap 'rm -f "$work/appearance.avi"' EXIT
UNDERPASS_DATA_DIR="$work/profile" UNDERPASS_CHARACTER_REVIEW="$output" "$engine" "$@" \
    --resolution 1600x900 --fixed-fps 60 --write-movie "$work/appearance.avi" --quit-after 2200 --log-file "$output/game.log" "$scene"
grep -F "PASS native character appearance" "$output/game.log"
