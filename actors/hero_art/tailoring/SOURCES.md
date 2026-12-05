# Crossing protagonist outfit

The five skinned clothing meshes are original construction for UNDERPASS. The field jacket, pullover, folded hood, cargo trousers, laced boots, canvas satchel and shoulder webbing follow the supplied protagonist turnaround and clothing sheets. The original-resolution clothing and material sheet contributes six neutralized swatches to the repeated textiles and leather. Small close-up crops of the reference shoulder, hood, trouser folds, cargo pocket, canvas flap and boot toe supply additional material detail. The shell and cargo pockets, satchel flap, and toe caps map those details across individual UV panels. The tool removes broad luminance gradients before baking the remaining textile detail into the color, normal and roughness maps. The portraits, text, and full garments in the reference sheet are excluded from the textures.

The shell, hood, trousers and satchel tile recipes also use the color and tangent-space normal detail in the project's [Denim Fabric 04](../../../world/environment_art/ASSETS.md) maps. Poly Haven credits colormass and Rico Cilliers and distributes these maps under CC0 1.0. The recipes neutralize the blue denim color, retain the fabric's weave, and combine it with the palette, wear and roughness of each garment. Hardware and leather tones, closure construction, tread geometry, cutting and grading, skin weights and wear placement are original to UNDERPASS.

Rebuild offline using Blender 5.3, its bundled NumPy, and FFmpeg. Supply a copy of the combat protagonist GLB as the bind source. The tool retains only its bind skeleton. The [combat rig source notes](../../combat_art/LICENSES.md) document that base.

```sh
PYTHONDONTWRITEBYTECODE=1 /Applications/Blender.app/Contents/MacOS/Blender -b -t 2 \
  -P tools/characters/hero_tailoring/build.py -- /tmp/underpass-outfit \
  --bind /path/to/rc2-civilian.glb --render --closeups
```

The output folder receives the skinned `outfit.glb`, baked PBR tiles, and optional CPU studio renders. The boots export as `Cloth_boots` for foot placement inspection. Runtime assembly consumes the five skinned outfit meshes.
