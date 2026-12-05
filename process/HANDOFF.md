# UNDERPASS handoff

Updated 2026-12-05 08:20 CST (Asia/Shanghai).

The default game is the third-person combat crossing. The [2.0.0 RC1 release](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc1) ships commit 9368b70. The local ad-hoc signed Mac app is build/combat-rc1/UNDERPASS.app. Its ZIP is build/UNDERPASS-macOS-2.0.0-rc1.zip, 237,029,035 bytes, SHA-256 5d4d713b3159d08bd553f0411df330144f48f38309eb7fbd3dedd08cfe8c942e. Choose Enter the crossing, defend or evade until the ferry berths, then take the north gangway. The original story remains available at [v1.1.0-rc1](https://github.com/MohiOnirban/underpass/releases/tag/v1.1.0-rc1).

The final PCK passed all 981 checks across six routes. Three headless escapes took 3:02–3:14. The final recorded crossing boarded at 179.92 s with three pursuers. Its 1280 × 720 stereo movie is build/UNDERPASS-2.0.0-rc1-gameplay.mp4. Final PCK SHA-256 is 3283711aec094ee2170b9ae3ff6e0cf0951f3f05b84c9e2a229b930b794b2fca. Default 720p Cinematic averaged 51–59 FPS on M1. The 1080p Performance setting with 75% 3D scale averaged 65–75 FPS. GitHub serves both release downloads. Their sizes and SHA-256 digests match the tested files.

Reproduce using sh tests/combat_routes.sh build/combat-rc1/UNDERPASS.app, sh tools/combat_benchmark.sh build/combat-rc1/UNDERPASS.app, and sh tools/record_combat.sh build/combat-rc1/UNDERPASS.app crossing OUTPUT. All isolate user storage. See [test report](../TEST_REPORT.md), [performance evidence](../evidence/combat/performance.md) and [acceptance criteria](../art_direction/combat/QUALITY_GATE.md). Pending human observations include feel, first-time control discovery and extended thermal performance. Native Metal reports a bounded texture warning at shutdown.
