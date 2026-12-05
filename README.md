# UNDERPASS

Orrel is under curfew. The last ferry is coming into the north quay. You enter Passage 14 unarmed, just as footsteps start coming down the other staircase.

UNDERPASS is a compact, offline third-person survival game for keyboard and mouse. Fight for a dropped weapon, make room by dodging, or keep moving until the ferry docks. You can board with fighters still behind you.

![Remy in the opening encounter, recorded in the RC3 Mac game](evidence/cast-review/remy-opening.jpg)

## Play on Windows or Mac

- **Windows x86-64** — Extract the entire ZIP and launch **UNDERPASS.exe** from its folder. Keep **UNDERPASS.pck** beside the executable. [Download Windows](https://github.com/MohiOnirban/underpass/releases/download/v2.0.0-rc4/UNDERPASS-Windows-x86_64-2.0.0-rc4.zip)
- **Mac** — Extract the ZIP and open **UNDERPASS.app**. The universal app is ad-hoc signed. If macOS blocks its first launch, use **Open Anyway** in **System Settings → Privacy & Security**. [Download Mac](https://github.com/MohiOnirban/underpass/releases/download/v2.0.0-rc4/UNDERPASS-macOS-2.0.0-rc4.zip) · [Apple’s first-launch instructions](https://support.apple.com/en-us/102445)

Choose **Enter the crossing**. Both downloads contain the complete offline game with Remy and the captured performances. [Watch the opening encounter with game audio](https://github.com/MohiOnirban/underpass/releases/download/v2.0.0-rc3/UNDERPASS-2.0.0-rc3-opening.mp4)

Descend the south stairs. Hold right click to guard. Guard just before contact and strike while your opponent recoils for a counter. Press **E** near a fallen weapon to take it. Listen for the ferry horns and head up the north stairs when the boarding lights come on. Remy has 276 HP and each enemy has 46 HP. Each opponent defeated restores 20% of Remy’s maximum health, capped at full. The crossing has a fast retry and stores display, sound and control settings locally.

| Action | Control |
| --- | --- |
| Walk and look | WASD or arrows, mouse |
| Adjust camera distance | Mouse wheel |
| Sprint | Shift |
| Strike / heavy strike | Left click / Q |
| Guard / parry | Hold right click / press it just before contact |
| Dodge | Space with a direction, or Space to step back |
| Pick up / use ferry call | E near the object |
| Empty hands / knife / baton | 1 / 2 / 3 |
| Pause | Esc |

**Settings** offers lighting quality, display size, render scale, frame limit, camera distance, mouse sensitivity and volume. The default is 1280 × 720 Cinematic. On a slower GPU, try **Performance** lighting or reduce the render scale. The camera extends from 3.25 to 6.25 m where the tunnel allows. Display presets reach 2560 × 1440 and 3840 × 2160 on compatible displays. [Previous RC2 frame-time comparison](evidence/combat-refinement/performance.md)

## Run the source

Use Godot 4.7.2. With the owner’s original FBXs in `Mixamo Animation/`, run `sh tools/prepare_player_skin.sh` and `sh tools/prepare_game_motion.sh` to include the release appearance and captured actions. A fresh source checkout can also play using the original sheet-based character and base animations. Open project.godot and press **F5**. On this Mac the following command launches the default game from the repository root.

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

Run `sh tests/combat_routes.sh` for isolated physical-input regression. To check a macOS export instead, pass the extracted app path as its argument. The video driver records the actual renderer and stereo game output. [Testing and evidence](TEST_REPORT.md) · [Development handoff](process/HANDOFF.md) · [Asset licenses](ASSET_LICENSES.md) · [Combat concept pack and quality gate](art_direction/combat/README.md)

## Story edition

The seven-chapter first-person story with Mara and Ivo remains playable from core/main.tscn and its published Mac build. Its chapters, activities, two endings and saves are independent of the combat crossing. [Story edition, v1.1.0-rc1](https://github.com/MohiOnirban/underpass/releases/tag/v1.1.0-rc1) · [Story and characters](STORY.md)
