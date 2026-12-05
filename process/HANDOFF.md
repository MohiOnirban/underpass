# UNDERPASS handoff

Updated 2026-12-05 13:50 CST (Asia/Shanghai).

**Playable source.** Open project.godot in Godot 4.7.2, press F5, and choose **Enter the crossing**. The RC3 working tree uses the new civilian with a Vitruvian-derived head, scanned hands, tailored clothing, 34 clips and four newly retargeted captured sidesteps. [Before and after](../evidence/cast-review/civilian-comparison.jpg) · [Native movement, combat and equipment checks](../TEST_REPORT.md#replacement-protagonist-in-the-crossing)

**In progress.** Fit the two enemy roles using the sheets in art_direction/enemies/. Three GPT-6.2 Sol High specialists own enemy tailoring, faces and hands respectively. Assemble each against its original role skeleton with tools/characters/assemble_protagonist.py. Inspect the cast under street and tunnel lighting, replay both staircase entries, benchmark the Mac, then export, test and publish RC3. The requested lead configuration is GPT-6.2 Astra High. [Checklist](PLAN.md)

**Reproduce.** Run `sh tools/review_character.sh source /tmp/underpass-cast` and `sh tests/combat_routes.sh`. Use a fresh output directory for captures. Hair clumping, garment drape and brief sole penetration during a left strafe reversal remain visible limitations.

**Last published build.** RC2 at `40f4ce7` includes an ad-hoc signed Mac game and two recordings. The public downloads matched all three local checksums. The story edition has its own build. [RC2 downloads](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc2) · [Story edition](https://github.com/MohiOnirban/underpass/releases/tag/v1.1.0-rc1)
