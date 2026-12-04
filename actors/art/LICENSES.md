# UNDERPASS character assets

`mara.glb`, `ivo.glb`, `intruder.glb` and `shade.glb` are character assemblies authored for UNDERPASS in Blender. Each embeds a clothed mesh, material textures, a 53-bone skin and named animation clips. Only art data from the following sources is included.

## MakeHuman Community

The base topology, age and face proportions, bone weights, eyelid units, photo-based skin maps, eye, brow, eyelash, hair and clothing assets are from MakeHuman Community and Data Collection AB, Joel Palmius and Jonas Hauquier, under CC0 1.0. The three color skin materials use `middleage_caucasian_female/middleage_lightskinned_female_diffuse.png`, `young_caucasian_male/young_lightskinned_male_diffuse.png` and `middleage_caucasian_male/middleage_lightskinned_male_diffuse.png` from the MakeHuman system asset pack. [MakeHuman license](https://github.com/makehumancommunity/makehuman/blob/master/LICENSE.md) · [System assets and license index](https://www.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)

## CharacterCreator

The rigged MakeHuman inputs were sourced from the CC0 1.0 exports by Kasper Olesen at revision `852e48f316b90a0937234886630e4fb4cdfd1f78`. Used files are `base_body_anim.glb` (with walk and run motion), `base_body.joints.json`, `clothing_jacket.glb`, `clothing_hoodie.glb`, `clothing_jeans.glb`, `clothing_boots.glb`, `clothing_shoes.glb`, `hair_ponytail01.glb`, `hair_short04.glb` and `hair_short02.glb`. Source garments and hair maps are listed in the upstream asset table. [Exact output revision](https://github.com/kblood/CharacterCreator/tree/852e48f316b90a0937234886630e4fb4cdfd1f78/output) · [Output data license and source table](https://github.com/kblood/CharacterCreator/blob/852e48f316b90a0937234886630e4fb4cdfd1f78/LICENSE-NOTES.md)

## UNDERPASS adaptations

The phenotypes and facial proportions were baked into each actor, the joint centers were adjusted to their corresponding shapes, the body mesh was cut under the tailored garments, and clothing was recolored and fitted. Original meshes include the ribbed watch cap, canvas cap, trouser clip, chipped enamel cup, held tools and the shade’s woven mantle and deep hood. The stand, sit, conversation, work, brace, hide, flinch, alert, recoil, kick and shade motion clips and additional brow and mouth shapes were authored for the game. The clothing and skin materials use the source UVs with game-specific tints, roughness and normal strengths.

Ivo’s hoodie and Mara’s coat use original UV-baked seam, contact wear, weave normal and roughness maps over their licensed fabric textures.

The Mara and Ivo close-up materials enhance the source skin atlas’s photographed facial features and add derived roughness, surface detail and eye contrast.
