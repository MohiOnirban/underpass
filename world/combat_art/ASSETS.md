# Combat crossing environment

The crossing fixtures, road debris, signs, seating, and shaders are original UNDERPASS work. The art direction images informed the lighting, material selection and placement. The game renders these surfaces on actual passage geometry.

| Reused resource | Source record | Combat treatment |
| --- | --- | --- |
| Chipped Concrete, Worn Tile Floor, Long White Tiles and Asphalt 05 | [Poly Haven surface credits](../environment_art/ASSETS.md#scanned-and-photographic-surfaces) | World-mapped stone and ceramic, with matching tile relief, roughness and contact detail, wall runoff, and water collecting in localized basins |
| Rusty Painted Metal, Denim Fabric 04, fluorescent strips, caged sconce, cases, toolbox, suitcase, basket, lantern, thermos, utility box and rusted tin | [Poly Haven environment credits](../environment_art/ASSETS.md) | Pressed municipal seating, cloth, corrosion, practical fixture light, and abandoned warden supplies |
| Industrial Sunset 02 sky, apartment facade atlas and depot materials | [Street credits](../../core/street_art/CREDITS.md) | Muted exterior lighting and retained damaged city structures |
| Orrel passenger launch and North Quay | Original Godot mesh, harbor shader and livery. Poly Haven [metal and concrete surface scans](../environment_art/ASSETS.md#scanned-and-photographic-surfaces) | Riveted port furniture, weathered hull coatings, illuminated passenger cabin, hinged boarding ramp and berth |

`water_field.tres` is an original repeatable Godot noise resource for the ceramic, paving and exterior masonry shaders. Local reflection probes capture the room, while the floor shader uses the actual fixture positions for glints in pooled water. The code and checked-in scans reproduce the treatment offline.

The combat-only `materials/` directory contains the original 2048 × 2048 color, OpenGL normal, and ambient occlusion/roughness/metalness JPEGs for [Long White Tiles by Sergej Majboroda and Jenelle van Heerden](https://polyhaven.com/a/long_white_tiles) and [Worn Tile Floor by Dimitrios Savva](https://polyhaven.com/a/worn_tile_floor). Both are CC0. The bytes match the provider URLs and SHA-256 values in the [surface source manifest](../../tools/environment/sources.json). Godot generates VRAM-compressed resources and mipmaps at import. The first-person story still uses its existing surface resources.
