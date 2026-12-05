# Protagonist head, face, and hair

The head, neck, facial targets, and eye geometry are adapted from the **Vitruvian** character by Sean Buckley and Olaf Delgado-Friedrichs. Use the source GLB and five source maps at VitruvianGodot commit `8b643c3e72f39cb2f775ddeeac1612f70a9e1606`. The publisher confirms CC0 1.0 for these exact character files and credits CharMorph contributors, including J Hill for the sclera texture. The source project documents its code and shaders separately under MIT. The UNDERPASS head uses project-specific Blender authoring, Godot's imported glTF materials, and the existing crossing skeleton. [Pinned VitruvianGodot notice](https://raw.githubusercontent.com/ibrews/VitruvianGodot/8b643c3e72f39cb2f775ddeeac1612f70a9e1606/NOTICE.md) · [CharMorph character configuration](https://github.com/Upliner/CharMorph-Vitruvian/blob/main/config.yaml) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)

| Component | Input |
| --- | --- |
| Fitted head and inner mouth topology; selected FACS expression deltas; fitted sclera, iris, and pupil geometry | `godot_project/vitruvian_head.glb`, CC0 1.0 |
| Edited skin, preserved pore normals, and reduced mouth map | `godot_project/vit_face_bc.png`, `vit_face_n.png`, `vit_mouth.png`, CC0 1.0 |
| Graded eye maps | `godot_project/vit_sclera.png` and `vit_iris.png`, CC0 1.0 |
| Registered front and three-quarter skin detail, cap texture, and four hair-card swatches | The owner's generated [face and hair sheet](../../../art_direction/protagonist/04_Face_Hair_and_Expressions.webp) |
| Brow fibers, scalp coverage, strand opacity matte, and layered side-swept cards | Original procedural UNDERPASS authoring |
| Bind skeleton | Existing UNDERPASS crossing skeleton from `v2.0.0-rc2` |

Rebuild the GLB and neutral and expression renders with the [authoring recipe](../../../tools/characters/hero_head/README.md). The original sheets remain in the design reference pack. The model's maps contain registered facial detail, a graded scalp tile, and matted RGBA strand textures used on the curved cards.
