# Passage 14 art direction

The default combat game follows the [combat reference pack](combat/README.md) and [combat quality gate](combat/QUALITY_GATE.md). The original shelter direction below applies to the story edition. Both use the same licensed Passage 14 architecture and surfaces.

The six supplied concept images and their guide are preserved byte-for-byte in visual_references/. Use 01 for the shelter's human proportions, warm lantern island, dark depth, surface wear and close, personal scale. The other views guide the entrance, investigation, incursion and escape. The supplementary stills in chat inform workbench clutter and the first-person light. Reference art stays outside the game resource pack.

## Ownership and contract
Character artist owns actors/figure.gd and actors/art/ (imported humans, rig, skinning, animation); preserve the Person/Figure behavior interface. Environment artist owns world/level.gd, world/environment_art/ and world/surfaces.gdshader, preserving anchors, navigation and story-state hooks. Focus on the living area first. First-person artist owns gameplay/player.gd visual tool construction only, plus gameplay/art/, preserving firing rays, controls, camera and physics. Lead owns renderer, UI, board presentation, performance measurements, validation and release. Place exact asset source, license, attribution and transformations next to each asset family. No new runtime network dependencies. Test the actual shelter view first; carry its materials, light discipline and objects through the remaining chapters.

## Comparing a build with the concepts

Use [the primary shelter concept](visual_references/01_primary_visual_target.png) and [the shipping shelter frame](../evidence/03-shelter.png) side by side. Check what both residents are doing, how the table light reaches their faces and whether the sleeping area reads beyond them. Also inspect the [table](../evidence/04-table.png) for playable contrast and the [maintenance wing](../evidence/05-maintenance.png) for the flashlight’s effect on the figure and the walls. The pre-overhaul shelter frame remains available at [v1.0.0-rc2](https://github.com/MohiOnirban/underpass/blob/v1.0.0-rc2/evidence/03-shelter.png).

Reproduce the ten frames at 1280 × 720 using `sh tools/render_review.sh photos /path/to/UNDERPASS.app`. The harness stages chapter and viewpoint in the exported game, sends a real board click and captured first-person input, and records the audio bus. For timings, substitute `timings` for `photos` to run four sequential GPU profiles. [Release measurements and remaining visual gaps](../TEST_REPORT.md#mac-art-release-and-renderer-verification)

The game loads the checked-in meshes and maps offline. For asset maintenance, use the [character](../tools/characters/README.md), [environment](../tools/environment/README.md) and [first-person equipment](../tools/equipment/README.md) recipes. The [street preparation script](../tools/prepare_street.py) verifies the provider’s download hashes and invokes Blender for the apartment block. [Asset credits and source licenses](../ASSET_LICENSES.md)

## Character sheets

Use the protagonist turnaround for proportions and bag placement, the face sheet for identity, and the materials sheet for garment construction. Compare the civilian in both street daylight and the passage, first at ordinary playing distance and then with a close review camera. The enemy sheets guide the standard and heavy fighters after that review. Both supplied guides retain their original wording. The images arrived with PNG names and WebP payloads, and are stored under their actual WebP extension. [Protagonist guide](protagonist/README.md) · [Enemy guide](enemies/README.md)
