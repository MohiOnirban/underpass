#!/bin/sh
# Verify the exported resources with the matching Godot engine. The shipping
# executable disallows external scene overrides, so the driver runs separately.
set -eu
if [ "$#" -ne 1 ]; then
    echo "Usage: sh tests/packed_routes.sh path/to/UNDERPASS.app" >&2
    exit 2
fi
project=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
bundle=$(CDPATH= cd -- "$1" && pwd)
pack="$bundle/Contents/Resources/UNDERPASS.pck"
test -s "$pack"
engine=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
work=$(mktemp -d "${TMPDIR:-/tmp}/underpass-pack.XXXXXX")
cp "$project/tests/walkthrough.gd" "$work/walkthrough.gd"
cat > "$work/walkthrough.tscn" <<'SCENE'
[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="walkthrough.gd" id="1"]
[node name="Walkthrough" type="Node"]
script = ExtResource("1")
SCENE
echo "Pack evidence: $work"
cd "$work"
for route in apart together persistence; do
    UNDERPASS_DATA_DIR="$work/profile" "$engine" --headless --fixed-fps 60 --quit-after 45000 \
        --log-file "$work/$route.log" --main-pack "$pack" "$work/walkthrough.tscn" -- "$route"
    if grep -E 'SCRIPT ERROR|^ERROR:' "$work/$route.log"; then exit 1; fi
    grep -F "PASS $route " "$work/$route.log"
done
