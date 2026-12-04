#!/bin/sh
# Run the release PCK in the matching editor executable to allow an external review scene.
set -eu
if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
    echo "Usage: sh tools/render_review.sh photos|timings /path/to/UNDERPASS.app [output-directory]" >&2
    exit 2
fi
case "$1" in
    photos) driver=capture ;;
    timings) driver=benchmark ;;
    *) echo "Choose photos or timings." >&2; exit 2 ;;
esac
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
bundle=$(CDPATH= cd -- "$2" && pwd)
pack="$bundle/Contents/Resources/UNDERPASS.pck"
test -s "$pack"
engine=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
work=$(mktemp -d "${TMPDIR:-/tmp}/underpass-render.XXXXXX")
output=${3:-$work/results}
mkdir -p "$output"
output=$(CDPATH= cd -- "$output" && pwd)
cp "$root/tools/$driver.gd" "$work/$driver.gd"
sed "s#res://tools/$driver.gd#$driver.gd#" "$root/tools/$driver.tscn" > "$work/$driver.tscn"
cd "$work"
echo "Review output: $output"
if [ "$driver" = capture ]; then
    UNDERPASS_DATA_DIR="$work/profile" UNDERPASS_CAPTURE_DIR="$output" "$engine" \
        --main-pack "$pack" --resolution 1280x720 --fixed-fps 60 --log-file "$output/photos.log" "$work/$driver.tscn"
    grep -q 'Captured ten integrated viewport frames' "$output/photos.log"
else
    for profile in forward_plus mobile gl_compatibility low; do
        method=$profile
        api=metal
        low=0
        case "$profile" in
            gl_compatibility) api=opengl3 ;;
            low) method=forward_plus; low=1 ;;
        esac
        UNDERPASS_DATA_DIR="$work/$profile" UNDERPASS_BENCH_LOW="$low" "$engine" \
            --main-pack "$pack" --rendering-method "$method" --rendering-driver "$api" \
            --resolution 1280x720 --quit-after 8000 --log-file "$output/$profile.log" "$work/$driver.tscn"
        test "$(grep -c '^UNDERPASS_BENCH' "$output/$profile.log")" -eq 3
    done
fi
