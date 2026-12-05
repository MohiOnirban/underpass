#!/bin/sh
# Build the locally supplied performance set into the existing game's rigs.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
mode=${1:-bake}
case "$mode" in
    bake) inputs=${2:-"$root/Mixamo Animation"} ;;
    --from-baked) test "$#" -eq 2 || exit 2; baked=$(CDPATH= cd -- "$2" && pwd) ;;
    *) echo "Usage: sh tools/prepare_game_motion.sh [bake /path/to/FBXs | --from-baked /path/to/game-donors]" >&2; exit 2 ;;
esac
engine=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
blender=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}
work=$(mktemp -d "${TMPDIR:-/tmp}/underpass-motion-import.XXXXXX")
trap 'rm -rf "$work"' EXIT
if [ "$mode" = bake ]; then
    baked="$work/baked"
    mkdir "$baked"
    "$blender" --background --factory-startup --threads 3 --python-exit-code 1 \
        --python tools/characters/mixamo/bake.py -- --source-dir "$inputs" \
        --cast-dir "$root/actors/combat_art" --output-dir "$baked"
fi
stage="$work/project"
mkdir -p "$stage" "$work/finished"
echo 'config_version=5' > "$stage/project.godot"
cp tools/extract_game_motion.gd "$stage/"
for role in civilian standard heavy; do
    test -s "$baked/$role.glb"
    test -s "$baked/$role-clips.json"
    cp "$baked/$role.glb" "$stage/$role.glb"
    cp "actors/combat_art/$role.glb.import" "$stage/$role.glb.import"
done
UNDERPASS_DATA_DIR="$work/profile" "$engine" --headless --editor --path "$stage" --import --log-file "$work/import.log" >/dev/null
for role in civilian standard heavy; do
    UNDERPASS_DATA_DIR="$work/profile" "$engine" --headless --path "$stage" --script res://extract_game_motion.gd \
        --log-file "$work/$role.log" -- "res://$role.glb" "$baked/$role-clips.json" "$work/finished/$role.res"
done
mkdir -p actors/baked_performance
for role in civilian standard heavy; do
    mv "$work/finished/$role.res" "actors/baked_performance/$role.res"
done
