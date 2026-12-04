# UNDERPASS release-candidate testing

## RC2 independent gameplay run

2026-12-04 17:23 CST (Asia/Shanghai), macOS, Godot 4.7.2.stable.official.ed1daf0bf.

The editor imported the revised project and the configured main scene launched. Two new games completed all seven chapters. A third route rescued Ivo from the unprepared party's own checkpoint. A separate engine process continued from a copy of the chapter-seven checkpoint produced during the original RC1 test run and completed the revised rescue. The isolated run passed **1,081 assertions**, including the compatibility run. Its engine logs contained no script or engine errors.

| Run | Checks | What happened |
| --- | ---: | --- |
| Contracts | 34 | Board rules, damage, recovery and malformed-slot rejection passed. |
| New game, apart | 356 | Skipped the collection register, closure notice, optional preparations and football. Survived in cover, retried the expired seal and confirmed departure with Mara. The radio prompted for party size. Mara began “Thre—”, answered “Two.” and heard the three knocks. |
| Unprepared chapter-seven rescue | 94 | Continued the preceding route's own chapter checkpoint. Used the last cell, let the lamp drain completely, hand-cranked it and returned to Ivo. Mara reported three. |
| New game, together | 481 | Read both world documents, played both games and the optional football, defended the group, identified Ivo in the service wing and freed him. Mara reported three. |
| Fresh-process Continue | 31 | Reloaded the new rescue route's chapter entrance, options, spawn and objective. |
| Published RC1 checkpoint | 85 | An original RC1 save loaded at the winch with the original objective. The returning figure appeared, the player identified and freed Ivo, and the revised radio exchange completed. |

**Story and environment.** Both street signs read 14. The collection register and closure order were mounted Label3D text with separate physical interaction targets. E opened their matching readable panels. The mounted register, close-up and fuse dialogue agreed on eight received and eight collected or transferred. During integration, the physical register initially recorded six. That mismatch was corrected and retested. The order recorded an empty register, three reported civilians and closure through the ferry cordon. The other route skipped both papers and still reached the ending. The mandatory meal taught Ivo's phrase and shared the biscuits three ways. In the shelter, the player heard the disagreement about staying, Mara's response to Ivo's injury, her last conversation with her daughter and Ivo's memory of his brother.

**Two sound sources.** The harness observed the meal cue at Ivo's position and the returning courier's chapter-seven call at the lifting gear. In chapters four and seven, the repeated fragment appeared in a directional caption and reached a spatial audio emitter at the figure. The recorded source lay more than three metres from the real Ivo. Sustained light repelled the hostile chapter-four figure. On the return to Ivo, directing light at the figure dispersed it without identifying the courier or granting rescue. The alternate waypoint lay nearer to Ivo than to the sound decoy. Interacting in darkness and shining light away from the courier left him unidentified. Aiming at Ivo's visible upper body set the identification flag before E freed him at the brace.

**Checkpoints and resource recovery.** The harness loaded the on-disk save at every chapter transition. All seven chapter starts retained RC1's schema version, beat index and spawn anchor. During the unprepared rescue, the player used no extra food, spare cell pickup or shelf preparation. Waiting out the full lamp charge in chapter seven left the escape open and the seal clock unchanged. An R press restored charge with zero inventory cells. The exit confirmation explained that Ivo remained below and returning for him was possible before departure.

To run the current walkthrough, use `./tests/run.sh`. To include legacy compatibility, pass the path to a **previously generated RC1 chapter-seven QA checkpoint**. The runner copies it into a separate temporary profile.

```sh
./tests/run.sh /path/to/rc1-qa-profile/chapter.cfg
```

The legacy input used here came from the isolated RC1 run `underpass-qa.il7eAz`, SHA-256 `337923f1560d5f6e8f5ab1ed97f61a9f79eefb8edfe2967883751c79ad787794`. The final RC2 run printed evidence directory `underpass-qa.2QIGRh`. Each route log recorded its assertion count.

```text
PASS contracts | 34 checks
PASS apart | 356 checks | 90 displayed lines (1387 words) | 138.9 m walked | 10257 physics frames | 1.62 s wall
PASS lean-rescue | 94 checks | 17 displayed lines (225 words) | 66.2 m walked | 30321 physics frames | 4.48 s wall
PASS together | 481 checks | 103 displayed lines (1562 words) | 235.4 m walked | 6897 physics frames | 2.06 s wall
PASS persistence | 31 checks | 0 displayed lines (0 words) | 0.0 m walked | 8 physics frames | 0.82 s wall
PASS legacy | 85 checks | 14 displayed lines (204 words) | 66.2 m walked | 1746 physics frames | 1.17 s wall
```

The full rescue route took 114.95 simulated seconds with immediate dialogue advancement. Its 1,562 subtitle words exclude close-up panels. These figures measure an automated traversal. A timed first play with a human, subjective audibility and directional recognition, comfort, and emotional pacing remain unverified. The sound checks observed clip generation, captions and world-space routing. The legacy end-to-end run used a chapter-seven RC1 save; the seven-entry compatibility checks observed newly written RC2 slots.

## RC2 exported build and graphical review

On 2026-12-04 at 17:27 CST (Asia/Shanghai), the universal macOS archive passed the ZIP integrity test and its extracted app passed strict ad-hoc code-signature verification. Its own executable launched the embedded game on the M1 GPU, rendered 120 frames and exited cleanly. The archive contains x86_64 and arm64 code, occupies 60,698,743 bytes, and has SHA-256 `d1b7762ee91006d4d31920e172092bc5f2cc01b93416bcdfc564a2f9eaad41ab`.

The matching Godot engine then loaded the extracted app's actual PCK from a separate temporary directory. The external walkthrough driver exercised both complete branches and fresh-process Continue against those packaged resources. All 356 apart, 481 together and 31 persistence checks passed. Reproduce with `sh tests/packed_routes.sh build/rc2/UNDERPASS.app`. The release executable itself disallows external scene overrides; its graphical launch was verified separately.

Eight 1280 × 720 game-window captures were inspected in [evidence/](evidence/). Controlled comparisons isolated diagonal striping on the gate and maintenance wall to the flashlight's shadow bias. Increasing it removed the bands while retaining shadows. A captured mouse-motion event rotated the view and a left-button event spent one round. The master bus produced 6.04 seconds of 48 kHz stereo audio in this graphical run, with peak 0.4226 and RMS 0.02786 relative to full scale.

The captures use reproducible chapter and camera placement in the shipping scene. Actual progression is covered by the separate walking tests. First-time human play duration, emotional pacing, headphone localization, motion comfort, Intel hardware and downloaded-app Gatekeeper behavior remain manual verification items.

## RC1 independent gameplay run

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
