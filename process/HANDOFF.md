# UNDERPASS handoff
Updated 2026-12-05 07:37 CST (Asia/Shanghai).

**Active milestone** · Turn the default game into the third-person combat crossing. See the Combat edition section of ARCHITECTURE.md, the current checklist in PLAN.md and art_direction/combat/QUALITY_GATE.md. First deliver and inspect one encounter. The previous release remains available during development.

**Current playable source** · Godot 4.7.2 now starts core/combat.tscn. Select Enter the crossing. Both staircases and all five groups are integrated, including physical equipment drops and an opening north ferry gate. A focused input route, defeat/retry and one complete central route passed. The first expert run took 85.25 s. Balance, environment lighting, and the weapon grips are being revised. Next run source and packaged tests, capture gameplay with sound, measure 1080p profiles, then publish the Mac build and evidence.

**Reproduce** · Use an isolated UNDERPASS_DATA_DIR for all tests. Run sh tests/combat_routes.sh from the repository. art_direction/combat/QUALITY_GATE.md is the acceptance checklist. The evidence and known limitations belong in TEST_REPORT.md. No combat release has been published yet.

**Prior release** · The original seven-chapter game is available at [v1.1.0-rc1](https://github.com/MohiOnirban/underpass/releases/tag/v1.1.0-rc1) and locally in build/art-rc1/UNDERPASS.app. Its scenes and save schema are preserved.
