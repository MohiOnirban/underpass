# Protagonist sidestep donor

Use the release civilian GLB as the rig donor and the licensed ACCAD Male 1 archive as the source. The bake replaces four side-travel clips while preserving the 53 bind joints, 34 clip names, the duration and input samples of each clip, the finger data, and the 30 other clips. The original garments in this file serve as a review surface. The character assembly transfers the bone tracks to the new character. [Source terms](../../../actors/hero_art/performance/LICENSES.md)

```sh
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
  --python-exit-code 1 --python tools/characters/hero_performance/bake.py -- \
  /path/to/rc2-civilian.glb /path/to/Male1_bvh.zip /tmp/sidestep-donor.glb
```

## Compare in the crossing

Run each trial from its own source copy, with that trial's civilian GLB installed in `actors/combat_art/civilian.glb` and imported by Godot. The study uses the real mouse and movement inputs on the flat passage floor. It samples the two ankles, lowest knee and stance foot ball after the guarded clip reaches 1.50 m/s. The p90 covers the middle of each expected stance at 60 Hz.

```sh
profile=$(mktemp -d /tmp/underpass-strafe.XXXXXX)
UNDERPASS_DATA_DIR="$profile" /Applications/Godot.app/Contents/MacOS/Godot \
  --headless --fixed-fps 60 --quit-after 3500 --log-file "$profile/game.log" \
  res://tools/characters/hero_performance/strafe_boots.tscn
python3 tools/characters/hero_performance/measure.py "$profile/strafe.csv" "$profile/strafe-soles.csv"
```

Use `strafe_study.tscn` when only the bone trace is needed. The boots variant skins every material surface on the CPU and compares its lowest point with the actual passage floor.

On the candidate 02 replacement mesh, the V3 donor kept both ankle pivots on their own side across all 430 steady-speed guarded strafe samples. The original motion crossed ankles in seven ticks during reversals. Minimum ankle separation improved from −81/−62 mm for left/right travel to +145/+120 mm. Median planted-foot speed remained 0 m/s. The 90th percentile rose from 0 to 0.10/0.18 m/s, measured at the ball joint.

Median sole penetration during lateral travel improved from 16 to 9 mm. Five ticks of the left reversal dipped between 25 and 41 mm during the clip blend. The original clips peaked at 22 mm in the same footwear. The new clips retain the captured lateral posture and align the planted foot to the bind sole plane.
