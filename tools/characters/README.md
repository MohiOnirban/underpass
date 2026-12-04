# Rebuild the UNDERPASS characters

This is the offline authoring recipe for Mara, Ivo, the intruder and the shade. The shipped GLBs in [actors/art](../../actors/art/) are the release assets. Keep them in use until a candidate is reviewed in Godot.

## Inputs

- Use the generated files in the [CharacterCreator output directory at revision 852e48f](https://github.com/kblood/CharacterCreator/tree/852e48f316b90a0937234886630e4fb4cdfd1f78/output). Point the recipe at that `output/` directory. It uses the exported rig and base mesh, joint offsets, locomotion clips, garments and hair.
- Extract the [MakeHuman system assets CC0 pack](https://files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip). Point the recipe at the directory containing `skins/`. Only the three named skin textures and their material records are required.
- Use Blender 5.3 and FFmpeg on your PATH. The verified macOS toolchain was Blender 5.3.0 (build `02f0899d78e3`) with bundled Python 3.13 and NumPy 2.3.4, and FFmpeg 8.1.2. The recipe uses Blender’s built-in glTF support and runs offline on local files.

The exact file hashes are in [inputs.json](inputs.json). Both source families, authors, license statements and modifications are recorded in the [character asset license manifest](../../actors/art/LICENSES.md).

## Command

From the repository root, set the two input paths. Use a temporary output directory or the ignored `build/` directory when comparing candidates with the shipped assets.

```sh
charactercreator="/absolute/path/to/CharacterCreator/output"
makehuman="/absolute/path/to/extracted-makehuman-system-assets"
output="$(mktemp -d)"

blender --background --factory-startup --threads 4 --python-exit-code 1 \
  --python tools/characters/build.py -- \
  --charactercreator-dir "$charactercreator" \
  --makehuman-dir "$makehuman" \
  --output-dir "$output"
```

On macOS, replace `blender` with `/Applications/Blender.app/Contents/MacOS/Blender` if the launcher is absent from PATH. Use `--ffmpeg /absolute/path/to/ffmpeg` for a specific codec binary or `--actor mara` to rebuild one actor. The actor option can repeat.

The recipe checks the pinned inputs before generating files. It stages `mara.glb`, `ivo.glb`, `intruder.glb` and `shade.glb` in the output directory and only replaces files of those names after the build succeeds. You can explicitly select `actors/art/` to promote the rebuilt GLBs once they have been reviewed. The recipe protects both input directories against overwrites.

## Source map

- [assemble.py](assemble.py) applies body and facial proportions, offsets the skeleton, fits garments, and builds the props, hat, mantle and held cup. Its pose code owns sit, work, conversation, defense and fold poses alongside the imported walk and run cycles.
- [wardrobe.py](wardrobe.py) bakes wear, seams, roughness and weave into the apparel UVs at bind pose.
- [portrait.py](portrait.py) grades the photographed face and eye atlases and writes derived roughness and normal maps.
- [glb.py](glb.py) packages the replacement images and checks that the UV work preserves scene structure and every geometry, skin and animation buffer view.

Exporter ordering and texture encoding can vary across tool versions. Inspect the rebuilt actors using the same final lighting and poses before promoting a candidate. Confirm cup and wrench visibility, facial motion, the courier’s silhouette, and the shade’s fold in the shipping scene.

The verified toolchain rebuilt all four GLBs byte for byte from the pinned cache against the v1.1.0-rc1 source assets. The input checks rejected both a modified source and an output directory inside a source tree.
