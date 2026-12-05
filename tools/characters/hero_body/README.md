# Rebuild the protagonist’s body and hands

The Blender Studio bundle and exact source files are listed in the [body credit record](../../../actors/hero_art/body/LICENSES.md). Download and extract the bundle before running Blender. This build then runs offline with the bundled Python and NumPy.

```sh
/Applications/Blender.app/Contents/MacOS/Blender \
  -b --factory-startup --offline-mode -t 4 --python-exit-code 1 \
  --python tools/characters/hero_body/build.py -- \
  --vendor /path/to/human_base_meshes_bundle.blend \
  --civilian actors/combat_art/civilian.glb \
  --output /private/tmp/underpass-hero-body --review-scene
```

`hero_body.glb` is the runtime mesh donor. `Protagonist_Hand_L` and `Protagonist_Hand_R` each have a skin primitive and a keratin primitive with five plates. Each hand uses its own half of the shared 2048 × 2048 maps. Mirroring reverses face winding and preserves the thumb-side fit. Every digit uses the three existing phalanx bones. Nail plates move with their respective distal bones. The runtime mesh ends at the proximal wrist overlap, where the jacket cuffs cover it.

`hero_body_fit.glb` adds `Protagonist_Body_Fitting_Shell` as a garment-fitting reference. The shell stops at the neck and distal forearms. Use the runtime donor for the final dressed character. The head asset supplies exposed neck skin down through the shirt collar. All measurements in `body_fit.json` are in Blender world coordinates and metres, with Z up and forward facing −Y.

| Measurement | Blender world value |
|---|---|
| Left and right hand pivots | `(±0.49724, −0.21188, 1.08599) m` |
| Wrist cross-section | `53.97 mm` across × `37.45 mm` palm to back |
| Proximal skin overlap from wrist pivot | `38.80 mm` |
| Neck pivot | `(0, −0.01172, 1.51754) m` |
| Head pivot | `(0, −0.04811, 1.61670) m` |

The GLB exports one 53-bone skeleton and zero animations. Bone names and inverse binds match the civilian input to a maximum per-entry delta of `1.85e−6` on Blender 5.3.0. Keep the runtime’s existing animation tracks when incorporating the mesh donor.

```sh
/Applications/Blender.app/Contents/MacOS/Blender \
  -b --factory-startup --offline-mode -t 4 --python-exit-code 1 \
  /private/tmp/underpass-hero-body/hero_body_review.blend \
  --python tools/characters/hero_body/review.py -- \
  --output /private/tmp/underpass-hero-body/poses
```

The review scene uses the imported civilian actions and records dorsal and palm rest views, guard, heavy strike, pickup, and equip. Inspect the open wrist overlap against the actual sleeve in the integrated character. The standalone guard review shows a wrist crease close to the proximal end of that overlap.
