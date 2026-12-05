# Protagonist head authoring

Run from the UNDERPASS repository root with Blender 5.3, its bundled NumPy, and FFmpeg. Obtain the six filenames in [inputs.json](inputs.json) from the pinned [VitruvianGodot source folder](https://github.com/ibrews/VitruvianGodot/tree/8b643c3e72f39cb2f775ddeeac1612f70a9e1606/godot_project) and place them in a scratch directory. The build is offline and checks the source SHA-256 values before import. The [asset record](../../../actors/hero_art/head/SOURCES.md) describes the sources and permissions.

```sh
vendor_dir=/tmp/underpass-head-vendor
head_work_dir=$(mktemp -d /tmp/underpass-head.XXXXXX)
git show v2.0.0-rc2:actors/combat_art/civilian.glb > "$head_work_dir/rc2-rig.glb"

BLENDER_USER_CONFIG="$head_work_dir/config" \
  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -t 6 \
  --python-exit-code 1 --python tools/characters/hero_head/build_head.py -- \
  --source "$vendor_dir" --rig "$head_work_dir/rc2-rig.glb" \
  --reference art_direction/protagonist/04_Face_Hair_and_Expressions.webp \
  --output "$head_work_dir/output" --render --daylight
```

The SHA-256 of the bind reference is `4522d61afd1c04b1d99f5761e638d19759d6a46ac92e3e2332a5594162380174`. The SHA-256 of the 1774 × 887 reference sheet used for landmark registration is `361a48ab8604bbb47b9c217bbc9bb428819414e6263379b118694ea5bb86ca3b`.

`hero_head.glb` contains the head and neck, two eyes, brows, a smooth hair underlayer, and curved hair cards. The cards follow the fitted scalp and use a two-sided glTF `MASK` material with a cutoff of 0.32 and a 1024 × 512 RGBA atlas. All objects use the crossing skeleton. Head and neck blend between `head` and `neck_01`; the other objects bind fully to `head`. The head exposes `blink_left`, `blink_right`, `mouth_open`, `mouth_press`, and `brow_tense`. The brows expose `brow_tense`. Each eye exposes `look_left`, `look_right`, `look_up`, and `look_down` and shares its side's blink shape with the head to keep the iris behind the closed eyelid. All shapes export at zero. The original runtime movement and action clips come from the integrated crossing actor.

The studio review writes front, three-quarter, right profile, rear, closed eyelids, and an alert expression. Inspect the brow and eyelid contours, iris and pupil coverage, hairline, and the three sides of the neck before reviewing the integrated outfit and moving camera in Godot.
