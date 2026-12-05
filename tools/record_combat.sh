#!/bin/sh
# Run the real input route and capture picture and audio from the same Godot mixer.
set -eu
if [ "$#" -ne 3 ]; then
    echo "Usage: sh tools/record_combat.sh /path/to/UNDERPASS.app encounter|crossing|wall /path/to/output" >&2
    exit 2
fi
case "$2" in encounter|crossing|wall) ;; *) exit 2 ;; esac
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
bundle=$(CDPATH= cd -- "$1" && pwd)
pack="$bundle/Contents/Resources/UNDERPASS.pck"
test -s "$pack"
mkdir -p "$3"
output=$(CDPATH= cd -- "$3" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/underpass-combat-film.XXXXXX")
engine=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
cp "$root/tests/combat_route.gd" "$root/tests/combat_route.tscn" "$work/"
cd "$work"
UNDERPASS_DATA_DIR="$work/profile" UNDERPASS_COMBAT_CAPTURE_DIR="$output/frames" "$engine" \
    --main-pack "$pack" --resolution 1280x720 --fixed-fps 30 --write-movie "$work/game.avi" \
    --log-file "$output/game.log" --quit-after 9000 "$work/combat_route.tscn" -- "$2"
grep -q "^PASS $2 " "$output/game.log"
ffmpeg -loglevel error -y -i "$work/game.avi" -map 0:v:0 -map 0:a:0 \
    -c:v libx264 -preset fast -crf 19 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart "$output/$2.mp4"
rm -f "$work/game.avi"
echo "Encoded game picture and sound in $output/$2.mp4"
