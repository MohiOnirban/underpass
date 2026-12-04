# UNDERPASS release-candidate testing

## Independent gameplay run

2026-12-04 16:29 CST (Asia/Shanghai), macOS, Godot 4.7.2.stable.official.ed1daf0bf.

The headless editor imported the project and the configured main scene launched successfully. Two new games traversed all seven chapters, reached different ferry endings and opened the credits. A third Godot process continued the completed rescue route's chapter-seven checkpoint. All **746 assertions** passed. The import, launch and test logs contained zero engine or script errors.

| Test | Assertions | Observed outcome |
| --- | ---: | --- |
| Board rules, resource death and checkpoint contracts | 34 | Both marks completed each of the eight winning lines. The companion took winning squares and blocked threats. Lethal damage followed by Retry restored the chapter. Corrupt slots were rejected. |
| Leave with Mara | 297 | Completed the shelter evening without touching the football. Hid through the patrol, deliberately lost the first countdown, retried, used the guided winch, confirmed departure and saw two survivors at the stair. |
| Leave with everyone | 391 | Met Ivo and collected pears before speaking with Mara. Sorted supplies, took the spare cell, shared the extra tin, heard Ivo's story, explored eight optional conversation replies, played both table games and received a physical football return. Drove off the patrol, worked the winch manually, turned back at the exit, wedged the timber by torchlight and saw all three survivors escape. |
| Continue in a fresh engine process | 24 | Options loaded from disk. The title offered Continue and restored chapter seven at the winch with the objective to speak to Mara. |

### Reproduce

Run from the repository root.

```sh
./tests/run.sh
```

The runner uses the installed Godot executable at `/Applications/Godot.app/Contents/MacOS/Godot`. Set `GODOT` to test with another compatible executable. Each run prints a new temporary evidence directory. It contains separate import, launch, contract and route logs and isolated game profiles. The two ending routes start from New Game. The persistence route reuses their temporary profile. The runner sets `UNDERPASS_DATA_DIR` and `--log-file` on every engine invocation. The gameplay suite advances physics at a fixed 60 frames per simulated second.

The recorded run's temporary directory was `underpass-qa.il7eAz`. The following excerpts are from its engine logs.

```text
PASS contracts | 34 checks
PASS apart | 297 checks | 78 displayed lines (1147 words) | 138.9 m walked | 10227 physics frames | 1.42 s wall
PASS together | 391 checks | 91 displayed lines (1319 words) | 225.2 m walked | 6262 physics frames | 1.58 s wall
PASS persistence | 24 checks | 0 displayed lines (0 words) | 0.0 m walked | 8 physics frames | 0.56 s wall
```

### What the routes exercised

- The shipping scene provided the player, level, agents, UI and audio. The pilot steered toward a path on the baked navigation mesh, held movement keys, aimed the camera and sent E through the viewport. It walked both stairs and the maintenance wing. World collision stopped the standing player at the south gate, blocked a within-reach ray to the hatch, then allowed the crouched player under the crossbar. The routes used the actual NPC and station colliders for interaction. Chapter progression came entirely from game behavior.
- The rescue route met Ivo and took the tins first. A second E on the depleted shelf awarded nothing. After speaking to Mara it progressed directly to the table. The other route met Mara first.
- Four optional conversations offered eight selectable replies. Each showed the matching response. Each companion awarded at most one conversation connection, including revisits. Last Washer reached both possible losers, reset its pile at replay, and shared its one connection with noughts and crosses.
- The routes checked delayed watch availability, distinct shared activities, repeated conversations, unfinished games, occupied board cells, legal opponent replies and a terminal board state. The rescue route kicked the rigid body through E and observed displacement, Ivo's return cue and the completed pass. Returning the ball left the social-activity count unchanged.
- The lamp consumed charge, R used a replacement cell and H consumed a dressing after damage. Darkness allowed the figure to inflict injury. Sustained aimed light drove it away. A dark, crouched player outlasted the human patrol with health and ammunition intact. An exposed player took damage. A missed shot consumed ammunition, the cooldown blocked a rapid second shot and two aimed hits drove the intruder off.
- The wrong radio frequency and a mismatched work-light circuit left the relevant panel open. Correct settings completed each puzzle. The seal began with 100 seconds on the lean route and 165 with supplies and the shared tin. Reading and pausing suspended the clock. The mechanical panel kept it running through expiry and death. Retry restored the chapter entrance and a fresh clock. The winch accepted three guided pulls on one route and three timed pulls on the other.
- The floor furnishings, damage and barricade changed with the chapters. The north route became traversable after the lift. Stepping away from the departure choice allowed the player to walk back to Ivo. Attempting the rescue without torchlight left him at the brace.
- The title, New Game confirmation, Continue, settings sliders and switches, pause/resume, subtitles, death menu, ending screen and credits were exercised. The audio system created three ambient players, spatial emitters and nonempty generated clips for 17 named cues.

### Defects found and retested

A syntactically valid slot with `health="oops"` and negative remaining time initially passed Continue validation. A subsequent change rejected malformed fields but also rejected genuine Godot `StringName` keys written after optional football or Ivo's delivery story. The final contract run rejects corrupt records. The fresh-process test accepts the actual chapter-seven save produced by the rescue route.

### Timing and verification limits

The rescue run used 104.37 simulated seconds for its scripted traversal and displayed 1,319 words via the subtitle signal. The count includes status messages and excludes the optional panel prose. The other route used 170.45 simulated seconds including deliberate expiry of its 100-second clock. The distance metric covers the navigation helper's movement and excludes the initial direct-input sprint and crawl. Wall-clock timings measure accelerated test execution. A first-time player's route, reading pace, puzzle solving, exploration and comfort remain unmeasured. The requested 15–30 minute playtime still needs a timed human playthrough.

The headless display driver returns visible mouse mode when capture is requested. The suite sets camera orientation directly and invokes the production player's firing routine to check ammunition, raycasts and hit reactions. It uses Godot key events for movement, interaction, dialogue and pause, and activates visible UI controls through their normal signals. Hardware mouse capture, audible balance, visual clarity, motion comfort and rendered frame rates require graphical or manual verification. The gameplay routes used the source project.

## RC1 graphics and package

The Godot Compatibility renderer opened a 1280 × 720 window on Apple M1. Six actual viewport frames from the shipping scene are in evidence/. The photography harness stages chapter and camera positions independently of the walkthrough. Window-level mouse movement turned the camera, and a left-button event spent one round after the HUD's full-screen input filter was corrected.

The universal x86_64/arm64 ZIP was extracted with ditto. Strict code-signature verification passed for the ad-hoc signed app. Its own executable opened the packaged game on the M1 GPU and exited normally after 120 frames without script or engine errors. The ZIP SHA-256 is 9fe3a5db3a46469720f99d0b15fc0f774fb91a5b1f5fe897be509ab7c274057d. Intel hardware, a fresh Internet-quarantine installation, subjective audio balance and first-time human play duration remain untested.
