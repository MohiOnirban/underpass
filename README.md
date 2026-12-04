# UNDERPASS

*The world above is at war. Below, life goes on.*

A single-player, offline first-person story set in Orrel’s Passage 14. You find shelter, get to know Mara and Ivo, and decide what to do when the north gate starts to close.

![Mara and Ivo in their shelter, captured in the Mac game](evidence/03-shelter.png)

## Play on macOS

Download **UNDERPASS-macOS-1.1.0-rc1.zip** from the [release page](https://github.com/MohiOnirban/underpass/releases/tag/v1.1.0-rc1). Extract the archive and open **UNDERPASS.app**. This release candidate is ad-hoc signed and unnotarized. Gatekeeper rejected it in a command-line assessment. After attempting to open the downloaded app, use the app-specific **Open Anyway** in **System Settings → Privacy & Security** if macOS blocks it. [Apple’s first-launch instructions](https://support.apple.com/en-us/102445)

Choose **New game** to start at the south stairs. **Continue** restores the start of the most recent chapter. Progress and settings are stored locally. You can return to the title and revisit the last chapter to see the other ending.

The Mac build uses Metal Forward+. For more frame-rate headroom, open **Settings** and turn off **High quality rendering**. The toggle takes effect in the game.

## Controls

| Action | Control |
| --- | --- |
| Walk and look | W A S D or arrow keys, mouse |
| Sprint, crouch | Hold Shift, hold C or Ctrl |
| Interact, talk, kick the ball | Aim at the person or object and press E |
| Flashlight, replace cell or wind dynamo | F, R |
| Use dressing, fire when equipped | H, left mouse button |
| Read next line | Space, Enter, or Continue |
| Board, conversations and machines | Click or use keyboard focus; 1–9 also place board pieces |
| Recall the current objective | Hold Tab |
| Pause, back out of an activity | Esc |

The brass diamond marks a lead when someone needs your help. At home you decide how to spend the evening. Sit with Mara, play a board game, share pears or listen to Ivo. Football is optional. A municipal register and closure order can be read up close. In the maintenance wing, a familiar sound travels from more than one place. Light lets you check who is really there.

## Run the source

Open project.godot in Godot 4.7.2 and press F6 on core/main.tscn or F5 to launch the configured game. From a terminal on this Mac:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

Run the headless suite with `sh tests/run.sh`. Set `GODOT` to select another Godot executable. Test runs isolate their profiles in a temporary directory. To export, install Godot's matching macOS template, create `build/` and run:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --export-release macOS build/UNDERPASS-macOS-1.1.0-rc1.zip
```

The tested archive checksum is recorded in [the release verification](TEST_REPORT.md#mac-art-release-and-renderer-verification). The packaged resources can also be tested with `sh tests/packed_routes.sh /path/to/UNDERPASS.app`.

## Development and verification

[Gameplay screenshots](evidence/) · [Art direction and reference guide](art_direction/DIRECTION.md) · [Game design](GAME_DESIGN.md) · [Story](STORY.md) · [Characters](CHARACTERS.md) · [Architecture](ARCHITECTURE.md) · [Asset credits](ASSET_LICENSES.md) · [Test report](TEST_REPORT.md) · [Current handoff](process/HANDOFF.md)
