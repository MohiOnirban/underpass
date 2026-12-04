# UNDERPASS handoff
Updated 2026-12-05 07:14 CST (Asia/Shanghai).

**Active milestone** · Turn the default game into the third-person combat crossing. See the Combat edition section of ARCHITECTURE.md, the current checklist in PLAN.md and art_direction/combat/QUALITY_GATE.md. First deliver and inspect one encounter. The previous release remains available during development.

**Playable art release** · [v1.1.0-rc1 on GitHub](https://github.com/MohiOnirban/underpass/releases/tag/v1.1.0-rc1). Open build/art-rc1/UNDERPASS.app locally. Distribution archive: build/UNDERPASS-macOS-1.1.0-rc1.zip. The published tag points to 3f0448c. Its archive size and SHA-256 match the local file. The original and refined seven-chapter games remain tagged v1.0.0-rc1 and v1.0.0-rc2.

**Evidence** · [Final test report](../TEST_REPORT.md#mac-art-release-and-renderer-verification), [ten packaged screenshots](../evidence/), [asset licenses](../ASSET_LICENSES.md), [permanent reference pack](../art_direction/visual_references/README.md). Both endings, lean rescue and a real RC1 chapter save passed. The occupied shelter averaged 68.7 FPS on M1 at 1280 × 720 high. Default Metal Forward+, with a low setting in-game.

**Reproduce** · Use installed Godot 4.7.2. Run `sh tests/run.sh` for source, `sh tests/packed_routes.sh build/art-rc1/UNDERPASS.app` for release routes, and `sh tools/render_review.sh photos build/art-rc1/UNDERPASS.app` for real Mac frames. Each makes an isolated profile. For art changes use the [portable source recipes](../art_direction/DIRECTION.md#comparing-a-build-with-the-concepts).

**Outstanding evidence** · A first-time human playthrough, extended thermal and headphone testing, and an Intel or freshly downloaded quarantined launch. The tabletop highlight, Metal probe shutdown diagnostic, and Gatekeeper command-line rejection of the unnotarized app are documented.
