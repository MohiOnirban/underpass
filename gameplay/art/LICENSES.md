# Passage 14 first-person equipment

The flashlight, fictional sidearm exterior, canvas sleeves, props’ surface maps, skin normal map, and muzzle effect were created for UNDERPASS. The reference images informed their materials and silhouettes. The game loads only its local assets.

## Hands

- **Mesh and rig source.** Innerscene, *Posable anatomical right hand*, [`hand-posable.glb`](https://www.innerscene.com/tools/library/3d-parts/posable-anatomical-right-hand-f6098b4f), [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Innerscene cropped the MakeHuman/MPFB base mesh and preserved its skin weights. The downloaded file's SHA-256 is `4e9a6219f4147f80fbd29cd4c349e1ae1d59d436d81822a0da8247984cb2d4e9`.
- **Skin color source.** MakeHuman’s [CC0 system assets pack](https://files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip), `skins/young_caucasian_male/young_lightskinned_male_diffuse.png`. The companion material credits Data Collection AB, Joel Palmius and Jonas Hauquier. The original texture's SHA-256 is `862a26e335e958b70534cb5f0d7c47ef30ab148a56c42b3e9da969cf76f12963`. The [MakeHuman license](https://github.com/makehumancommunity/makehuman/blob/master/LICENSE.md#c-the-license-for-the-bundled-assets) documents CC0 for assets.
- **Adaptation.** Four camera-local meshes bake distinct finger poses from the source skeleton, with the left hand mirrored and face winding corrected. The skin image was cropped to the UV region used by the hands, weathered, and remapped into a shared texture. The canvas sleeves and cuffs have separate geometry and UVs. The runtime animates each complete pose.
