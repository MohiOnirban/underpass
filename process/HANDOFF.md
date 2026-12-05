# UNDERPASS handoff

Updated 2026-12-05 15:29 CST (Asia/Shanghai).

Published **v2.0.0-rc4** at `5707bae`. It adds 276 HP for Remy, 46 HP for every opponent, and 20% maximum health restored after each defeat, capped at full. Both ZIPs are in `build/`. The Mac export is open for play. Extract the full archive and select **Enter the crossing**. [Downloads](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc4) · [Controls](../README.md) · [Story edition](https://github.com/MohiOnirban/underpass/releases/tag/v1.1.0-rc1)

Rebuild from the owner's `Mixamo Animation/` folder with `sh tools/prepare_player_skin.sh` and `sh tools/prepare_game_motion.sh`, then import in Godot 4.7.2. Source without the private inputs uses the sheet-based civilian. The Windows preset uses the standard x86-64 release template. Git contains the build recipes and source records. Adobe assets are included in the packaged game.

The ten source routes passed 1,127 checks. Health and full crossing passed again on the signed Mac export. The Windows ZIP passed its archive integrity check. Both public downloads matched their SHA-256 receipts. The published Windows EXE started headlessly and Windows Godot completed 293 checks on the packaged crossing. [Windows run](https://github.com/MohiOnirban/underpass/actions/runs/47494207957) [RC4 test report](../TEST_REPORT.md#remy-health-balance-rc4) · [Previous RC3 release and Remy opening film](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc3)
