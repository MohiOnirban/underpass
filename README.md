# UNDERPASS

Orrel is under curfew. The last ferry is coming into the north quay. You enter Passage 14 unarmed, just as footsteps start coming down the other staircase.

UNDERPASS is a compact, offline third-person survival game for keyboard and mouse. Fight for a dropped weapon, make room by dodging, or keep moving until the ferry docks. You can board with fighters still behind you.

![The civilian and two fighters at the south stairs, captured from the packaged Mac game](evidence/combat/stair-encounter.jpg)

[Watch a complete crossing with game audio](https://github.com/MohiOnirban/underpass/releases/download/v2.0.0-rc1/UNDERPASS-2.0.0-rc1-gameplay.mp4)

## Play on Mac

Download **UNDERPASS-macOS-2.0.0-rc1.zip** from the [combat release](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc1). Extract it, open **UNDERPASS.app**, and choose **Enter the crossing**. The app is ad-hoc signed. If Gatekeeper blocks this unnotarized build after your first launch attempt, use the app-specific **Open Anyway** in **System Settings → Privacy & Security**. [Apple’s first-launch instructions](https://support.apple.com/en-us/102445)

Descend the south stairs. Hold right click to guard. Guard just before contact and strike while your opponent recoils for a counter. Press **E** near a fallen weapon to take it. Listen for the ferry horns and head up the north stairs when the boarding lights come on. The crossing has a fast retry and stores display, sound and control settings locally.

| Action | Control |
| --- | --- |
| Move and look | WASD or arrows, mouse |
| Sprint | Shift |
| Strike / heavy strike | Left click / Q |
| Guard / parry | Hold right click / press it just before contact |
| Dodge | Space with a direction, or Space to step back |
| Pick up / use ferry call | E near the object |
| Empty hands / knife / baton | 1 / 2 / 3 |
| Pause | Esc |

**Settings** offers lighting quality, display size, render scale, frame limit, mouse sensitivity and volume. On the tested Apple M1, the default 1280 × 720 Cinematic setting averaged 51–59 FPS across four scenes. For a 1920 × 1080 window near 60 FPS, choose Performance lighting and 75% render scale. [Measured frame times](evidence/combat/performance.md)

## Run the source

Use Godot 4.7.2. Open project.godot and press **F5**. On this Mac the following command launches the default game from the repository root.

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

Run `sh tests/combat_routes.sh` for isolated physical-input regression. To check a macOS export instead, pass the extracted app path as its argument. The video driver records the actual renderer and stereo game output. [Testing and evidence](TEST_REPORT.md) · [Development handoff](process/HANDOFF.md) · [Asset licenses](ASSET_LICENSES.md) · [Combat concept pack and quality gate](art_direction/combat/README.md)

## Story edition

The seven-chapter first-person story with Mara and Ivo remains playable from core/main.tscn and its published Mac build. Its chapters, activities, two endings and saves are independent of the combat crossing. [Story edition, v1.1.0-rc1](https://github.com/MohiOnirban/underpass/releases/tag/v1.1.0-rc1) · [Story and characters](STORY.md)
