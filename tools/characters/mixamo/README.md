# Private combat capture bake

UNDERPASS uses local Mixamo FBX exports supplied for this game. Adobe permits royalty-free use of Mixamo characters and animations in video games. Keep source FBXs, complete temporary donor GLBs, and extracted animation libraries in local build storage. The public source models retain their original animation libraries. The game's private build combines the adapted motion and the fitted cast. [Adobe Mixamo FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html)

`plan.py` maps each local take to reachable game-specific names, recording the 30 Hz source frame slice, entry, strongest contact, exit and optional mirror. `bake.py` imports the captures through Blender, fits the motion to the cast's existing bind transforms, and appends replacement bone tracks. Existing meshes, joints, bind weights, material maps, expressions, grip curls, and animations outside the manifest retain their original data. Their original 34 clip names remain present. The builder never exports an intermediate FBX or a standalone reusable clip.

Strike entry, contact and follow-through are normalized to 0.42, 0.49 and 0.59. Paired bone directions retarget the motion to the fitted limb proportions. The bake limits local pelvis translation because the game moves the actor, strips captured yaw during turn clips, and aligns foot and knife contacts inside the playable envelope. Late falls settle against the lowest skinned body surface while preserving the captured limb pose. The new dodge variants use grounded lead-in excerpts, keeping the source hand-supported inversion outside the crossing's dodge. The original ACCAD locomotion remains intact.

## Rebuild the donor cast offline

Run from the project root. Pass complete 34-clip role-base GLBs. Use a separate destination to preserve those source models.

```sh
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
  --python-exit-code 1 --python tools/characters/mixamo/bake.py -- \
  --source-dir 'Mixamo Animation' --cast-dir actors/combat_art \
  --output-dir /tmp/underpass-mixamo --role civilian

/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
  --python-exit-code 1 --python tools/characters/mixamo/bake.py -- \
  --source-dir 'Mixamo Animation' --cast-dir /path/to/final-opponent-models \
  --output-dir /tmp/underpass-mixamo --role standard --role heavy
```

Each `<role>-clips.txt` lists only the captured overlays. The paired JSON records the source, source FBX SHA-256, frame slice, source marker and strike clock for each game-specific clip. Use the allowlist when extracting the private Godot library. Use `--action NAME` for an isolated bake of a single shot.
