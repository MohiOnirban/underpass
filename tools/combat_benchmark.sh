#!/bin/sh
# Sequential Forward+ Metal measurements with fresh per-profile settings.
set -eu
if [ "$#" -gt 3 ]; then
    echo "Usage: sh tools/combat_benchmark.sh [source|/path/to/UNDERPASS.app] [output-directory] [performance-1080p|profile]" >&2
    exit 2
fi
profiles="high-100 low-100 high-75 low-75"
resolution=1920x1080
case "${3:-}" in
    '') ;;
    performance-1080p) profiles="low-75 low-100" ;;
    high-100|high-75|low-100|low-75|low-60|low-50) profiles=$3 ;;
    high-720)
        profiles=high-720
        resolution=1280x720
        ;;
    *)
        echo "Expected performance-1080p, high-100, high-75, high-720, low-100, low-75, low-60 or low-50, got $3" >&2
        exit 2
        ;;
esac
project=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
engine=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
work=$(mktemp -d "${TMPDIR:-/tmp}/underpass-combat-bench.XXXXXX")
output=${2:-$work/results}
mkdir -p "$output"
output=$(CDPATH= cd -- "$output" && pwd)
case "${1:-source}" in
    source)
        scene=res://tools/combat_benchmark.tscn
        set -- --path "$project"
        ;;
    *)
        bundle=$(CDPATH= cd -- "$1" && pwd)
        pack="$bundle/Contents/Resources/UNDERPASS.pck"
        test -s "$pack"
        shasum -a 256 "$pack"
        script="$work/combat_benchmark.gd"
        scene="$work/combat_benchmark.tscn"
        cp "$project/tools/combat_benchmark.gd" "$script"
        sed "s|res://tools/combat_benchmark.gd|$script|" "$project/tools/combat_benchmark.tscn" > "$scene"
        cd "$work"
        set -- --main-pack "$pack"
        ;;
esac
echo "Combat benchmark logs: $output"
for profile in $profiles; do
    quality=${profile%-*}
    case "$profile" in
        *-100|*-720) scale=1.0 ;;
        *-75) scale=0.75 ;;
        *-60) scale=0.60 ;;
        *-50) scale=0.50 ;;
    esac
    log="$output/$profile.log"
    UNDERPASS_DATA_DIR="$work/$profile" "$engine" "$@" \
        --rendering-method forward_plus --rendering-driver metal --resolution "$resolution" \
        --always-on-top --disable-vsync --quit-after 20000 --log-file "$log" "$scene" -- "$quality" "$scale" "$resolution"
    if grep -E '^SCRIPT ERROR|^ERROR:' "$log"; then exit 1; fi
    test "$(grep -c '^COMBAT_BENCH ' "$log")" -eq 4
done
