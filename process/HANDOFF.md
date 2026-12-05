# UNDERPASS handoff

Updated 2026-12-05 13:35 CST (Asia/Shanghai).

**Active work.** The user rejected the RC2 civilian and supplied six design sheets. The first playable integration has passed both weapon pickups and close wall orbit in a staged copy. The 34 tested combat clips remain on the working 53-bone rig. The latest face/hair, sleeve construction and lateral-gait candidates need a combined native review. Integrate the genuinely new meshes against the civilian bind skeleton, then review the face, outfit, gait, turns and combat in the existing crossing. Enemy art follows the protagonist review using art_direction/enemies/. All active specialists use GPT-6.2 Sol High. The requested lead model is GPT-6.2 Astra High. [Active checklist](PLAN.md) · [Reference sheets](../art_direction/protagonist/README.md)

**RC2 comparison build.** Open `build/combat-rc2/UNDERPASS.app` and select **Enter the crossing**. Published deliverables for [v2.0.0-rc2](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc2) are the Mac ZIP, full crossing and 60 FPS movement study. The separate [story release](https://github.com/MohiOnirban/underpass/releases/tag/v1.1.0-rc1) remains playable.

**Verified locally.** The universal ad-hoc signed game launched after ZIP extraction on M1. Nine input routes passed 1,314 checks. The recorded player boarded at 3:02 with two pursuers. The PCK SHA-256 is `04da5d1d647ce18d660547310cad58319d4d835c0822feb36741164b8e508a5d`. Native 1080p Performance fit a 30 FPS budget at the 99th percentile in four short scenes. [QA, archive and movie checksums](../TEST_REPORT.md) · [Frame times](../evidence/combat-refinement/performance.md)

**Reproduce.** Run `sh tests/combat_routes.sh build/combat-rc2/UNDERPASS.app` and `sh tools/review_motion.sh build/combat-rc2/UNDERPASS.app /tmp/underpass-review movie`. Use fresh output paths. Build and test offline with isolated user storage. The RC1 comparison traces and authentic gameplay imagery are in `evidence/combat-refinement/`.

**Publication.** The public release points to commit `40f4ce7`. All three assets were downloaded from GitHub and independently matched the local size and SHA-256.

**Remaining validation.** Future testing should include a first-time human playthrough, extended thermal performance and Intel hardware. The app is unnotarized and native Metal emits the documented reflection-probe shutdown warning.
