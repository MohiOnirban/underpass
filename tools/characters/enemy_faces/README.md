# Opponent head authoring

Run from the repository root with Blender 5.3, its bundled NumPy, and FFmpeg. Obtain the pinned CC0 GLB and five texture files listed in [the shared input manifest](../hero_head/inputs.json). The build checks their hashes before import. [Asset sources and permissions](../../../actors/enemy_art/faces/SOURCES.md)

```sh
enemy_vendor_dir=/tmp/underpass-head-vendor
enemy_work_dir=$(mktemp -d /tmp/underpass-enemy-heads.XXXXXX)
git show v2.0.0-rc2:actors/combat_art/standard.glb > "$enemy_work_dir/rc2-standard.glb"
git show v2.0.0-rc2:actors/combat_art/heavy.glb > "$enemy_work_dir/rc2-heavy.glb"

BLENDER_USER_CONFIG="$enemy_work_dir/config" \
  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -t 5 \
  --python-exit-code 1 --python tools/characters/enemy_faces/build_faces.py -- \
  --source "$enemy_vendor_dir" --rig-dir "$enemy_work_dir" \
  --references art_direction/enemies --output "$enemy_work_dir/output" --render
```

The bind reference digests are `6f2d48b249d7f64b74f245a1f62e06877dcca6a6a87c6f01470aee03db0f1c07` for standard and `3c9087c05926beb91cdf1d51f1ef83e0966bd672959c54312a52f760ee2aa11f` for heavy. Add `--role standard` or `--role heavy` to rebuild only one component.

The two GLBs contain their own 53-bone compatible rig plus the skinned head and neck, eyes, brows and hair. Their shared facial controls start at zero. The heavy beard body and strands follow `mouth_open` and `mouth_press` locally. The existing combat clips and equipment come from the integrated role GLBs. The review renders cover a neutral front, quarter, profile, and rear, plus alert and blink.
