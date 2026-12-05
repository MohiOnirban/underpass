# UNDERPASS handoff

Updated 2026-12-05 12:48 CST (Asia/Shanghai).

**Playable build.** Open `build/combat-rc2/UNDERPASS.app` and select **Enter the crossing**. Public deliverables for [v2.0.0-rc2](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc2) are the Mac ZIP, full crossing and 60 FPS movement study. The separate [story release](https://github.com/MohiOnirban/underpass/releases/tag/v1.1.0-rc1) remains playable.

**Verified locally.** The universal ad-hoc signed game launched after ZIP extraction on M1. Nine input routes passed 1,314 checks. The recorded player boarded at 3:02 with two pursuers. The PCK SHA-256 is `04da5d1d647ce18d660547310cad58319d4d835c0822feb36741164b8e508a5d`. Native 1080p Performance fit a 30 FPS budget at the 99th percentile in four short scenes. [QA, archive and movie checksums](../TEST_REPORT.md) · [Frame times](../evidence/combat-refinement/performance.md)

**Reproduce.** Run `sh tests/combat_routes.sh build/combat-rc2/UNDERPASS.app` and `sh tools/review_motion.sh build/combat-rc2/UNDERPASS.app /tmp/underpass-review movie`. Use fresh output paths. Build and test offline with isolated user storage. The RC1 comparison traces and authentic gameplay imagery are in `evidence/combat-refinement/`.

**Remaining.** Verify the published downloads against the local files. Future validation should include a first-time human playthrough, extended thermal performance and Intel hardware. The app is unnotarized and native Metal emits the documented reflection-probe shutdown warning.
