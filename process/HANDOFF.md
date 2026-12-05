# UNDERPASS handoff

Updated 2026-12-05 14:12 CST (Asia/Shanghai).

**Playable source.** Open project.godot in Godot 4.7.2, press F5, and choose **Enter the crossing**. The RC3 working tree uses the new civilian with a Vitruvian-derived head, scanned hands, tailored clothing, 34 clips and four newly retargeted captured sidesteps. [Before and after](../evidence/cast-review/civilian-comparison.jpg) · [Native movement, combat and equipment checks](../TEST_REPORT.md#replacement-protagonist-in-the-crossing)

**In progress.** Both enemy roles now use the replacement faces, gloves and field clothing. The local folder `Mixamo Animation/` contains the supplied actions. Blender builds retargeted copies of the three cast GLBs. `sh tools/prepare_game_motion.sh` extracts the game-specific libraries. Inspect new takes and revisit the inward knife swing, then run the complete input routes, verify cast frame times and publish RC3. The first native staged review caught the hand/weapon miss. Specialists use GPT-6.2 Sol High. Lead configuration requested by the owner is GPT-6.2 Astra High. [Opponents](../TEST_REPORT.md#replacement-opponent-cast) · [Checklist](PLAN.md)

**Reproduce.** Run `sh tools/review_character.sh source /tmp/underpass-cast` and `sh tests/combat_routes.sh`. Use a fresh output directory for captures. Hair clumping, garment drape and brief sole penetration during a left strafe reversal remain visible limitations.

**Last published build.** RC2 at `40f4ce7` includes an ad-hoc signed Mac game and two recordings. The public downloads matched all three local checksums. The story edition has its own build. [RC2 downloads](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc2) · [Story edition](https://github.com/MohiOnirban/underpass/releases/tag/v1.1.0-rc1)
