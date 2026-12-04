# UNDERPASS handoff
Updated 2026-12-05 00:05 CST (Asia/Shanghai).

**Playable art release** · v1.1.0-rc1. Open build/art-rc1/UNDERPASS.app locally. Distribution archive: build/UNDERPASS-macOS-1.1.0-rc1.zip. The verified runtime and art are committed at 8ab3255. The original and refined seven-chapter games remain tagged v1.0.0-rc1 and v1.0.0-rc2.

**Evidence** · [Final test report](../TEST_REPORT.md#mac-art-release-and-renderer-verification), [ten packaged screenshots](../evidence/), [asset licenses](../ASSET_LICENSES.md), [permanent reference pack](../art_direction/visual_references/README.md). Both endings, lean rescue and a real RC1 chapter save passed. The occupied shelter averaged 68.7 FPS on M1 at 1280 × 720 high. Default Metal Forward+, with a low setting in-game.

**Reproduce** · Use installed Godot 4.7.2. Run `sh tests/run.sh` for source, `sh tests/packed_routes.sh build/art-rc1/UNDERPASS.app` for release routes, and `sh tools/render_review.sh photos build/art-rc1/UNDERPASS.app` for real Mac frames. Each makes an isolated profile.

**Outstanding evidence** · A first-time human playthrough, extended thermal and headphone testing, and an Intel or freshly downloaded quarantined launch. The bright area left of the board and the Godot Metal probe shutdown diagnostic are documented. The release publication is the last administrative step.
