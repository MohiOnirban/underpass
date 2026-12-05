# UNDERPASS handoff

Updated 2026-12-05 14:59 CST (Asia/Shanghai).

Published **v2.0.0-rc3**, source commit `3d5addf`. Windows x86-64 and universal Mac ZIPs in `build/` contain the full offline crossing with Remy and all 73 supplied captures. Extract the whole ZIP, open UNDERPASS, and select **Enter the crossing**. [Downloads and opening film](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc3) · [Controls](../README.md) · [Historical story edition](https://github.com/MohiOnirban/underpass/releases/tag/v1.1.0-rc1)

Rebuild from the owner's `Mixamo Animation/` folder with `sh tools/prepare_player_skin.sh` and `sh tools/prepare_game_motion.sh`, then import in Godot 4.7.2. Source without the private inputs uses the sheet-based civilian. The Windows preset uses the standard x86-64 release template. Git contains the build recipes and source records. Adobe assets are included in the packaged game.

The extracted Mac app launched on Apple M1. Nine Mac pack routes passed, as did seven Windows pack routes using host Godot. A separate review checked 243 role variants on both packs. The third-person opening film is from this Remy build. A standard Windows runner downloaded the published ZIP, launched its EXE headlessly, and completed the crossing using Windows Godot and the packaged PCK (364 checks). Both ZIPs and the film matched GitHub’s SHA-256 receipts. The public download links were sampled successfully. Windows GPU and Intel Mac hardware performance remain unmeasured. [Windows run](https://github.com/MohiOnirban/underpass/actions/runs/47491575393) For exact hashes, reproduction and known limits see [RC3 test report](../TEST_REPORT.md#remy-combat-release-rc3).
