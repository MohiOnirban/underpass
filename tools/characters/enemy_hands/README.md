# Rebuild the standard and heavy fighter hands

Use Blender with its bundled Python and NumPy. Extract the [Blender Studio hand scan bundle](../../../actors/enemy_art/hands/LICENSES.md) once before building offline. The reference rigs below come from the published combat RC2 tag.

```sh
mkdir -p /private/tmp/underpass-enemy-rigs /private/tmp/underpass-enemy-hands
git show v2.0.0-rc2:actors/combat_art/standard.glb > /private/tmp/underpass-enemy-rigs/standard.glb
git show v2.0.0-rc2:actors/combat_art/heavy.glb > /private/tmp/underpass-enemy-rigs/heavy.glb

/Applications/Blender.app/Contents/MacOS/Blender \
  -b --factory-startup --offline-mode -t 2 --python-exit-code 1 \
  --python tools/characters/enemy_hands/build_hands.py -- \
  --vendor /path/to/human_base_meshes_bundle.blend \
  --standard /private/tmp/underpass-enemy-rigs/standard.glb \
  --heavy /private/tmp/underpass-enemy-rigs/heavy.glb \
  --output /private/tmp/underpass-enemy-hands
```

The tagged reference hashes are `6f2d48b249d7f64b74f245a1f62e06877dcca6a6a87c6f01470aee03db0f1c07` for the standard and `3c9087c05926beb91cdf1d51f1ef83e0966bd672959c54312a52f760ee2aa11f` for the heavy. Supply only one role argument to rebuild that role independently.

Each GLB is a donor for [the character assembly tool](../assemble_protagonist.py). The two skinned meshes include the scan anatomy, a continuous surface for the glove, and fitted separate nail plates. Both hands share one 1024 × 1024 texture atlas per glove channel. The standard glove uses lighter woven charcoal fabric with short fingers and a narrow wrist band. The heavy glove uses darker leather with more padding over each knuckle and a wider wrist closure. The glove stays thin on the palm and inside the fingers to limit overlap with the stock handles.

The wrist continues into a closed plug under the coat cuff. At the wrist pivot the glove sections measure 54.4 × 38.1 mm for the standard and 54.7 × 38.3 mm for the heavy in Blender world space. The closed end sits 63 mm proximal to the pivot and is fully weighted to the forearm. The garment cuff should meet the wrist pivot and cover the proximal overlap, including the transition from hand to forearm weights.

The build verifies the closed shell before adding the separate nail plates. The exported donors have normalized weights, 53 matching bind joints, four material primitives and 14,444 triangles each. The role JSON files report measured inverse bind and weight sum errors. For animated review, assemble the donor against its corresponding reference with `assemble_protagonist.py` to restore all 34 combat clips and inspect `guard`, `idle_armed`, `heavy_knife` and `heavy_baton`. Use the full game's encounter captures to review the sleeve interface and weapon fit under actual input.
