# First-person equipment authoring

This Blender script builds the textured flashlight, fictional sidearm, and four baked hand and sleeve poses used in `gameplay/art/`. It creates shared cloth, skin, enamel and metal maps and exports six binary glTF scenes with relative texture references.

## Inputs

Use the Innerscene `hand-posable.glb` and MakeHuman `young_lightskinned_male_diffuse.png` recorded in the [equipment asset manifest](../../gameplay/art/LICENSES.md). The manifest contains the source links, exact SHA-256 hashes, license terms and original archive path. Keep the downloaded source files in a local cache. The build uses Blender's bundled NumPy and glTF exporter and runs offline.

## Build

Set `--hand`, `--skin` and `--output-dir` to your local paths. This example uses the installed macOS Blender. On other systems, substitute the Blender executable for your platform.

```sh
/Applications/Blender.app/Contents/MacOS/Blender \
  --background --factory-startup --python-exit-code 2 \
  --python tools/equipment/build_equipment.py -- \
  --hand /path/to/cache/hand-posable.glb \
  --skin /path/to/cache/young_lightskinned_male_diffuse.png \
  --output-dir /path/to/review/underpass-equipment
```

Review the output in a separate directory before replacing assets in the project. Keep the `textures/` directory beside the six GLBs so their references resolve. The generator stages its intermediates in a temporary directory and writes its generated files into the chosen destination after a successful export.

`make_torch` and `make_sidearm` define the prop meshes. `make_grips` sets the wrist placement and finger poses. `make_materials` controls the shared surface maps and MakeHuman UV crop. The runtime applies sway, recoil and reach movement to the completed meshes. The [flashlight projection map source](../flashlight_optics.py) builds the separate reflector PNG used by the world light.

The generator was verified with Blender 5.3.0. The hand pose and UV crop assume the exact source rig and the matching 2048 × 2048 MakeHuman texture. Blender versions can produce different binary exports for the same scene.
