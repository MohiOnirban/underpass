# Passage 14 environment assets

The surface scans and imported props below are from Poly Haven. All listed assets are [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The [Poly Haven license](https://polyhaven.com/license) covers their texture and model downloads. Author names follow the individual asset listings. Original composition, textile meshes, board, paper slips, signs, puddles, fractured masonry and simulated distress are by the UNDERPASS contributors.

## Scanned and photographic surfaces

| Local material directory | Poly Haven asset and author | Adaptation and placement |
| --- | --- | --- |
| `asphalt_05` | [Asphalt 05](https://polyhaven.com/a/asphalt_05), Amal Kumar | Street asphalt |
| `chipped_concrete` | [Chipped Concrete](https://polyhaven.com/a/chipped_concrete), Amal Kumar | Stair treads and soffits, torn and exposed aggregates, wet overlays |
| `concrete_wall_004` | [Concrete Wall 004](https://polyhaven.com/a/concrete_wall_004), Charlotte Baglioni and Dario Barresi | Structural and maintenance walls |
| `denim_fabric_04` | [Denim Fabric 04](https://polyhaven.com/a/denim_fabric_04), colormass and Rico Cilliers | Weave and normals under original rug, blanket and canvas patterns |
| `long_white_tiles` | [Long White Tiles](https://polyhaven.com/a/long_white_tiles), Sergej Majboroda and Jenelle van Heerden | Scaled toward square proportions, tinted and stained to make the two passage tile colors |
| `red_brick` | [Red Brick](https://polyhaven.com/a/red_brick), Rob Tuytel | Exterior masonry |
| `rusty_painted_metal` | [Rusty Painted Metal](https://polyhaven.com/a/rusty_painted_metal), Amal Kumar | Shared oxidized and aged painted finishes |
| `weathered_planks` | [Weathered Planks](https://polyhaven.com/a/weathered_planks), Dimitrios Savva and Dario Barresi | Legacy furnishing wood and the board frame and face |
| `worn_tile_floor` | [Worn Tile Floor](https://polyhaven.com/a/worn_tile_floor), Dimitrios Savva | Worn neutral floor tile |

The 1K and 2K downloads were reduced to no more than 1,536 pixels with mipmapped texture imports. The three-map sets retain the color map, tangent-space OpenGL normal map and packed occlusion, roughness and metal channels. The passage shader uses world-space projection for large structures, and local projection for small wood and metal parts. It shades dampness and streaks independently of the scans. Denim uses only color and normal data.

## Woven shelter rug

The rug albedo uses the recto photograph of [Carpet with a Geometricized Medallion Design](https://www.metmuseum.org/art/collection/search/448422), an eighteenth-century wool carpet attributed to present-day Azerbaijan, probably Kuba, with an unidentified maker. Collection credit is The Metropolitan Museum of Art, Theodore M. Davis Collection, Bequest of Theodore M. Davis, 1915, accession 30.95.149. The Met makes this photo available under its [Open Access CC0 policy](https://www.metmuseum.org/policies/image-resources).

The [original photograph](https://images.metmuseum.org/CRDImages/is/original/DP220794.jpg) was straightened at the textile’s edge and downsampled to 900 × 1,560 pixels in `materials/kuba_rug/color.jpg` with mipmapped texture import. It maps once over the existing rug mesh. Neutral wear, repeated denim weave normals, and geometry at the short sides supply the pile and fraying.

## Prop meshes

| Local GLB | Poly Haven asset and author | Adaptation |
| --- | --- | --- |
| `basket` | [Wicker Basket 02](https://polyhaven.com/a/wicker_basket_02), Kuutti Siitonen | Kept both body and lid |
| `boots` | [Rubber Boots](https://polyhaven.com/a/rubber_boots), L | Isolated the worn pair |
| `bowl` | [Wooden Bowl 01](https://polyhaven.com/a/wooden_bowl_01), Oliver Harries | Used at the shared meal, original contents added |
| `caged_sconce` | [Industrial Caged Sconce](https://polyhaven.com/a/industrial_caged_sconce), Ulan Cabanilla | Isolated one housing, lit locally |
| `cassette_player` | [Portable Cassette Player](https://polyhaven.com/a/portable_cassette_player), Mateusz Sadek | Used as recovered household kit |
| `closed_case`, `open_case` | [Old Military Crate](https://polyhaven.com/a/old_military_crate), Jack Mava | Isolated each included crate variant |
| `cup`, `saucer` | [Tea Set 01](https://polyhaven.com/a/tea_set_01), James Ray Cock, Rico Cilliers and Jurita Burger | Isolated a single cup and saucer from the set |
| `fluorescent` | [Mounted Fluorescent Lights](https://polyhaven.com/a/mounted_fluorescent_lights), Ulan Cabanilla | Isolated one strip housing, added fitted mounting and controlled diffuser |
| `folding_stool` | [Folding Wooden Stool](https://polyhaven.com/a/folding_wooden_stool), Ulan Cabanilla | Matched the 0.44 m seat height at the authored character marks |
| `ladder` | [Wooden Ladder](https://polyhaven.com/a/wooden_ladder), Miroslav Turura | Placed in the service wing |
| `lantern` | [Wooden Lantern 01](https://polyhaven.com/a/wooden_lantern_01), James Ray Cock | Adjusted the glass transparency and added an original emissive flame |
| `pillow` | [Throw Pillows 01](https://polyhaven.com/a/throw_pillows_01), Serhii Khromov | Isolated one pillow and reset its prop-display rotation |
| `rusted_tin` | [Can Rusted](https://polyhaven.com/a/can_rusted), Rahul Chaudhary | Used for shelter dish and supply clutter |
| `shelter_table` | [Wooden Table 01](https://polyhaven.com/a/WoodenTable_01), Ethan Place | Fitted the existing shelter surface and station bounds |
| `shelves` | [Steel Frame Shelves 03](https://polyhaven.com/a/steel_frame_shelves_03), Ulan Cabanilla | Scaled and dressed for the west wall |
| `suitcase` | [Vintage Suitcase](https://polyhaven.com/a/vintage_suitcase), Maximilian Schuster | Isolated the first case variant |
| `thermos` | [Modified Thermos](https://polyhaven.com/a/modified_thermos), Alex Weber | Used on the meal table and shelf |
| `toolbox` | [Metal Toolbox](https://polyhaven.com/a/metal_toolbox), Mateusz Sadek | Used as maintenance clutter |
| `utility_box` | [Utility Box 01](https://polyhaven.com/a/utility_box_01), James Ray Cock | Placed in the service wing |

The prop files repackage the creators' 1K glTF downloads as self-contained GLBs and recenter selected meshes on the base of their bounds. Small props use image maps reduced to 512 pixels. Godot imports the embedded textures with Basis Universal compression. Prop meshes are scenery. Level-owned physics bodies and interaction targets define player and NPC movement.
