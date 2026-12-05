# Standard and heavy field clothing

Each role has original skinned field clothing, armor or harness, red cloth, cargo pockets, and laced boots. The slimmer standard wears a canvas jacket over a knit layer and neck wrap. The broader heavy wears a padded vest and collar, reinforced caps, knee pads and thicker boots. The red armbands carry no insignia. Fit, construction and palette follow the [supplied enemy sheets](../../../art_direction/enemies/README.md).

The original high-resolution clothing and turnaround sheets supply small fabric-detail crops. The material recipes remove broad lighting, disperse the extracted texture, and use the detail in baked color and normal maps. Each drawing, outfit mesh and skin bind is generated from the patterns. The recipes also use the neutralized color and tangent-space detail from [Denim Fabric 04](../../../world/environment_art/ASSETS.md), by colormass and Rico Cilliers, distributed by Poly Haven under CC0 1.0. The packed garments exclude reference portraits, backgrounds, and full garment images.

Rebuild offline with Blender 5.3, its bundled NumPy, and FFmpeg. Supply both unmodified role GLBs as bind references. The recipe retains their armatures and makes new garment surfaces. The existing [base-rig source notes](../../combat_art/LICENSES.md) provide rig attribution.

```sh
/Applications/Blender.app/Contents/MacOS/Blender -b -t 2 \
  -P tools/characters/enemy_tailoring/build.py -- /tmp/underpass-enemy-tailoring \
  --standard /path/to/rc2-standard.glb --heavy /path/to/rc2-heavy.glb --render
```

The build emits `standard.glb`, `heavy.glb`, baked source maps, and optional CPU Blender review renders. `Cloth_boots` remains separate for runtime foot placement.
