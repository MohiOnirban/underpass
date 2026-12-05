#!/bin/sh
# Build the private Remy appearance from the user's embedded FBX.
set -eu

if [ "$#" -gt 2 ]; then
    echo "Usage: sh tools/prepare_player_skin.sh [source-fbx] [output-glb]" >&2
    exit 2
fi

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
capture=${1:-"$root/Mixamo Animation/Bencao (1).fbx"}
destination=${2:-"$root/actors/baked_appearance/remy.glb"}
blender=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}

if [ ! -f "$capture" ]; then
    echo "Missing the private Remy FBX at $capture" >&2
    exit 2
fi
if [ ! -x "$blender" ] || ! command -v ffmpeg >/dev/null 2>&1; then
    echo "The offline appearance build needs Blender and ffmpeg" >&2
    exit 2
fi

working=$(mktemp -d "${TMPDIR:-/tmp}/underpass-remy.XXXXXX")
trap 'rm -rf -- "$working"' EXIT HUP INT TERM

BLENDER_USER_RESOURCES="$working/blender" "$blender" --background --factory-startup \
    --python-exit-code 1 --python "$root/tools/characters/remy/build.py" -- \
    --source "$capture" --reference "$root/actors/combat_art/civilian.glb" --output "$working/remy.glb"
mkdir -p -- "$(dirname -- "$destination")"
mv -- "$working/remy.glb" "$destination"
shasum -a 256 "$destination"
