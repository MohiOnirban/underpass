# Opponent heads

The standard and heavy heads use Vitruvian topology, face and eye textures, and selected facial deltas from the CC0 character by Sean Buckley and Olaf Delgado-Friedrichs. The pinned VitruvianGodot asset notice confirms CC0 1.0 for the exact GLB and texture filenames used here and credits CharMorph contributors, including J Hill for the sclera texture. The two variants were fitted to the corresponding combat bind spaces, with separate face forms, coloration, and hair geometry. [Pinned asset notice](https://raw.githubusercontent.com/ibrews/VitruvianGodot/8b643c3e72f39cb2f775ddeeac1612f70a9e1606/NOTICE.md) · [CharMorph configuration](https://github.com/Upliner/CharMorph-Vitruvian/blob/main/config.yaml) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)

| Component | Input |
| --- | --- |
| Head, mouth interior, teeth, eyeballs, and chosen facial deltas | `godot_project/vitruvian_head.glb` at VitruvianGodot commit `8b643c3e72f39cb2f775ddeeac1612f70a9e1606`, CC0 1.0 |
| Face albedo, pores, mouth, sclera, and iris | `vit_face_bc.png`, `vit_face_n.png`, `vit_mouth.png`, `vit_sclera.png`, and `vit_iris.png` at the same commit, CC0 1.0 |
| Standard photographic details and short hair texture | Registered portions of the supplied [enemy face sheet](../../../art_direction/enemies/01_Enemy_Face_Hair_Expressions.webp) |
| Heavy photographic details and beard color | Registered portions of the supplied [opponent comparison sheet](../../../art_direction/enemies/05_Standard_Veteran_Heavy_Comparison.webp) |
| Cropped scalp and strands, skin tint and stubble, brow fibers, beard body, and beard strands | Original UNDERPASS recipe |
| Combat bind skeletons | Existing UNDERPASS `standard.glb` and `heavy.glb` at `v2.0.0-rc2` |

See the [authoring recipe](../../../tools/characters/enemy_faces/README.md) for the input checksums and the offline build.
