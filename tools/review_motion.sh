#!/bin/sh
# Replay the same route on current source or a release PCK; all player settings are isolated.
set -eu
if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
    echo "Usage: sh tools/review_motion.sh source|/path/to/UNDERPASS.app output-dir [movie]" >&2
    exit 2
fi
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
mkdir -p "$2"
output=$(CDPATH= cd -- "$2" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/underpass-motion.XXXXXX")
engine=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
mode=${3:-headless}
case "$1" in
    source) scene=res://tests/motion_study.tscn; set -- --path "$root" ;;
    *)
        app=$(CDPATH= cd -- "$1" && pwd)
        pack="$app/Contents/Resources/UNDERPASS.pck"
        test -s "$pack"
        cp "$root/tests/motion_study.gd" "$root/tests/motion_study.tscn" "$root/tests/combat_route.gd" "$work/"
        scene="$work/motion_study.tscn"
        set -- --main-pack "$pack"
        cd "$work" ;;
esac
case "$mode" in
    movie) set -- "$@" --resolution 1280x720 --fixed-fps 60 --write-movie "$work/motion.avi" ;;
    headless) set -- "$@" --headless --fixed-fps 60 ;;
    *) echo "Expected movie or headless" >&2; exit 2 ;;
esac
UNDERPASS_DATA_DIR="$work/profile" "$engine" "$@" --log-file "$output/game.log" --quit-after 3000 "$scene"
grep -F "PASS motion study" "$output/game.log"
cp "$work/profile/motion.csv" "$output/motion.csv"
python3 "$root/tools/analyze_motion.py" "$output/motion.csv" | tee "$output/metrics.txt"
if [ "$mode" = movie ]; then
    ffmpeg -loglevel error -y -i "$work/motion.avi" -c:v libx264 -preset fast -crf 19 -c:a aac -b:a 192k -movflags +faststart "$output/motion.mp4"
    rm -f "$work/motion.avi"
fi
