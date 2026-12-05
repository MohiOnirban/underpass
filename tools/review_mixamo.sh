#!/bin/sh
# Render or sample the shipped actors. Every invocation gets a separate player profile.
# UNDERPASS_MIXAMO_MANIFEST_DIR points to the baker's reference JSON files.
# UNDERPASS_MIXAMO_ASSETS_ONLY=1 runs the direct captured-library audit without input trials.
set -eu
if [ "$#" -lt 2 ] || [ "$#" -gt 4 ]; then
    echo "Usage: sh tools/review_mixamo.sh source|project-directory|UNDERPASS.app fresh-output-dir [headless|stills|movie] [--fallback]" >&2
    exit 2
fi
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
source=$1
mkdir "$2"
output=$(CDPATH= cd -- "$2" && pwd)
mode=${3:-headless}
fallback=${4:-}
case "$fallback" in ""|--fallback) ;; *) exit 2 ;; esac
work=$(mktemp -d "${TMPDIR:-/tmp}/underpass-mixamo.XXXXXX")
engine=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
if [ "$source" = source ]; then source=$root; fi
project=$(CDPATH= cd -- "$source" && pwd)
if [ -f "$project/project.godot" ]; then
    scene=res://tests/mixamo_review.tscn
    set -- --path "$project"
else
    pack="$project/Contents/Resources/UNDERPASS.pck"
    test -s "$pack"
    cp "$root/tests/mixamo_review.gd" "$root/tests/mixamo_review.tscn" "$root/tests/combat_route.gd" "$work/"
    scene="$work/mixamo_review.tscn"
    set -- --main-pack "$pack"
    cd "$work"
fi
case "$mode" in
    headless) set -- "$@" --headless ;;
    stills) set -- "$@" --resolution 1280x720 ;;
    movie) set -- "$@" --resolution 1280x720 --write-movie "$work/review.avi" ;;
    *) echo "Expected headless, stills or movie" >&2; exit 2 ;;
esac
UNDERPASS_DATA_DIR="$work/profile" UNDERPASS_MIXAMO_REVIEW="$output" "$engine" "$@" \
    --fixed-fps 60 --quit-after 2200 --log-file "$output/game.log" "$scene" -- ${fallback:+"$fallback"}
# The sandbox can deny macOS Keychain access during offline engine startup.
if grep -E 'SCRIPT ERROR|^ERROR:' "$output/game.log" | grep -Fv 'Condition "ret != noErr" is true. Returning: ""'; then exit 1; fi
grep -F "PASS captured combat review" "$output/game.log"
if [ "$mode" = movie ]; then
    ffmpeg -loglevel error -i "$work/review.avi" -c:v libx264 -preset fast -crf 19 -c:a aac -b:a 192k -movflags +faststart "$output/review.mp4"
    rm -f "$work/review.avi"
fi
