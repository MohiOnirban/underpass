# UNDERPASS — Combat visual reference pack

Purpose: hand this folder to Codex for the current UNDERPASS repository. This is a creative direction pack, not a new game project or a package of engine-ready assets.

## Read first

1. MASTER_PROMPT.md — the single development instruction.
2. QUALITY_GATE.md — practical evidence required before declaring the milestone complete.
3. 01_Visual_Target/01_Combat_Visual_Benchmark.png — primary visual target.
4. Remaining references below, as relevant to each subsystem.

Place this folder under a reference directory inside the existing project (for example, `references/combat/`). Do not overwrite the current story files or AGENTS.md simply by extracting this pack. Reconcile the current repository and document the combat milestone as the immediate priority. Previous narrative work remains recoverable in Git. No new project or repository is requested.

## Reference index

| File | Native pixels | Intended use |
|---|---:|---|
| `01_Visual_Target/01_Combat_Visual_Benchmark.png` | 1672 × 941 | Primary gameplay look: realistic material detail, human proportions, clear action composition, restrained HUD. |
| `01_Visual_Target/02_Wide_Third_Person_Idle.png` | 1672 × 941 | Camera only: full-body follow view, relaxed empty hands, clear space ahead. Do not copy this alternate outfit. |
| `01_Visual_Target/03_Wide_Third_Person_Walking.png` | 1672 × 941 | Camera and locomotion only: full-body framing and readable traversal. Ignore alternate protagonist gear and any extra characters. |
| `02_Characters/01_Protagonist.png` | 1122 × 1402 | Canonical protagonist look for the combat edition: civilian clothing, charcoal jacket, gray hood, olive cargo pants, sling bag, natural hands. |
| `02_Characters/02_Standard_Enemy.png` | 1122 × 1402 | Standard fictional hostile fighter: weathered clothing, recognizable silhouette, face, materials. Use only melee equipment for this version; disregard real-world affiliations or firearm references. |
| `02_Characters/03_Heavy_Enemy.png` | 1122 × 1402 | Heavy enemy: larger silhouette, worn padded clothing, contrasting movement and readable attacks. Cosmetic design, not real-world combat instruction. |
| `03_Environment/01_Underpass_Layout_And_Materials.png` | 1122 × 1402 | Architectural and material reference for a compact pedestrian underpass and two stair exits. Layout and dimensions are proposals, not exact engineering requirements. |
| `04_Gameplay/01_Combat_Sequence.png` | 1672 × 941 | Visual storyboard for fictional combat animations, readable game states, and equipment transitions. Not a requirement to reproduce every pose literally. |
| `04_Gameplay/02_Enemies_From_Both_Entrances.png` | 1672 × 941 | Escalation and pressure from both staircases. Use fewer concurrent enemies if needed for fair, smooth gameplay; ignore firearm props. |
| `04_Gameplay/03_Final_Escape.png` | 1672 × 941 | Clear escape objective, stair traversal and surface atmosphere. Avoid changing the camera into a permanent cinematic cutscene. |

## Interpret the concept art correctly

- The PNGs are AI-generated concept images, not screenshots of an implemented game or actual 3D meshes, texture atlases, rigs, PBR maps, or animations. Original native-resolution PNGs are supplied unchanged; no artificial enlargement has been applied.
- Gameplay images establish atmosphere and framing. Build actual geometry, materials, lighting, animation and interactions, not image planes masquerading as a playable level.
- The protagonist sheet is the primary outfit/identity reference. The two older wide-camera images show alternate gear; use them for framing and movement only.
- Use a wholly fictional city and fictional adversary design. Do not copy recognizable real-world military insignia, flags or other game's assets. Any depicted firearms or extraneous equipment are incidental art and are outside this milestone.
- Keep the two ends of the passage physically connected by a believable public walkway. Some concept-image perspectives compress space; resolve the true dimensions in the playable level. Allow just enough width and ceiling clearance for a collision-aware camera and readable combat.
- Treat the large groups in the concept art as dramatic inspiration, not a required enemy count. Use a small number of opponents at a time; test navigation and challenge before increasing it.
- Favor native-resolution gameplay and high-quality source assets over indiscriminate 4K textures. Choose detail levels according to actual GPU memory and performance. Respect third-party asset terms; record provenance and licenses.
- References to existing games describe visual and gameplay principles, not a requirement to reproduce their art or production scale.
