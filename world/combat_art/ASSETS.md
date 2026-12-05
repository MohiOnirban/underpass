# Combat crossing environment

The crossing fixtures, road debris, signs, seating, and shaders are original UNDERPASS work. The art direction images informed the lighting, material selection and placement. The game renders these surfaces on actual passage geometry.

| Reused resource | Source record | Combat treatment |
| --- | --- | --- |
| Chipped Concrete, Worn Tile Floor, Long White Tiles and Asphalt 05 | [Poly Haven surface credits](../environment_art/ASSETS.md#scanned-and-photographic-surfaces) | World-mapped scanned stone and ceramic, local wear and seepage, damp roughness and alternate pavement repairs |
| Rusty Painted Metal, Denim Fabric 04, fluorescent strips, caged sconce, cases, toolbox, suitcase, basket, lantern | [Poly Haven environment credits](../environment_art/ASSETS.md) | Worn municipal trim and seats, cloth normal detail, localized fixture light, evacuation supplies |
| Industrial Sunset 02 sky, apartment facade atlas and depot materials | [Street credits](../../core/street_art/CREDITS.md) | Muted exterior lighting and retained damaged city structures |
| Orrel passenger launch and North Quay | Original Godot mesh, harbor shader and livery. Poly Haven [metal and concrete surface scans](../environment_art/ASSETS.md#scanned-and-photographic-surfaces) | Riveted port furniture, weathered hull coatings, illuminated passenger cabin, hinged boarding ramp and berth |

`water_field.tres` is an original repeatable Godot noise resource for the ceramic, paving and exterior masonry shaders. Local reflection probes capture the room, while the floor shader uses the actual fixture positions for glints in pooled water. The code and checked-in scans reproduce the treatment offline.
