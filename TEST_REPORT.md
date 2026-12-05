# UNDERPASS release-candidate testing

## 2.0.0 RC2 combat regression

At 12:16 CST (Asia/Shanghai) on 2026-12-05, all nine routes passed **1,314 assertions** on the signed Mac app’s 214,677,088-byte PCK, SHA-256 `04da5d1d647ce18d660547310cad58319d4d835c0822feb36741164b8e508a5d`. The runner exited successfully with clean engine logs. Godot 4.7.2 loaded the app’s actual game resources and the external driver, with an isolated profile per route. Reproduce with `sh tests/combat_routes.sh build/combat-rc2/UNDERPASS.app`. Use `sh tests/combat_routes.sh` to test the source. The runner saved the logs in `underpass-combat.RXkMTC`.

| RC2 input route | Checks | Packaged outcome |
| --- | ---: | --- |
| Crossing | 418 | Boarded at 184.82 s with 44.5 health and two opponents active. Nineteen descended, sixteen reached the tunnel floor. |
| Wall and stairs | 469 | Boarded at 185.32 s after facing twenty-two opponents. Took seven hits, blocked three and countered twenty. |
| Unarmed survival | 39 | Boarded at 188.35 s with 39.4 health and three live pursuers. |
| Defeat and retry | 82 | Seven hits caused defeat at 26.27 s. Retry restored an unarmed civilian. Tested pause, settings and keyboard navigation. |
| Interrupted pickup | 45 | A hit left the knife on the floor at 27.33 s. The next reach acquired it exactly once at 28.28 s. |
| Ferry call | 23 | Reaching the north call point and pressing E advanced arrival by 16 s. Repeating E preserved that schedule. |
| Equipment | 148 | Verified both physical drops, pickup, hand poses, stow/switch and ground clearance. |
| Pickup at outer range | 77 | From 1.23 m away, E caused a 0.55 m physical step to the handle and one transfer. |
| Camera distance and low orbit | 13 | The wheel changed the clear boom from 3.384 to 6.307 m. The wall compressed it to 0.554 m. The lowest lens was 0.295 m above the player’s feet, with zero lens overlaps in 145 ticks and zero blocked sightlines in 103 samples. |

The wall route used 30 fixed process frames/s and the others used 60, all with 60 Hz physics. The earliest opponent contact observed on the central and wall routes was 0.300 s after that fighter’s own windup cue. The maximum number of simultaneous attackers was one. The two opening unarmed contacts also placed a hand or finger joint inside the opponent’s capsule on the contact frame.

The current input harness can be run against both releases. `UNDERPASS_ROUTES=encounter sh tests/combat_routes.sh build/combat-rc1/UNDERPASS.app` loads the published RC1 game resources. The `equipment` route in the RC2 suite continues through the first two groups so it can observe the first knife and baton. It snapshots the defeated actor’s held mesh immediately before the director creates the free body. At acquisition it measures the distance between the floor handle and the civilian’s palm on the ownership signal and again after the physics step finishes. It also checks the held mesh’s orientation, the visible equipment on the body, and the fit of each dropped mesh inside its collider.

The RC1 opening knife appeared 0.7045 m and 79.04° from its last held pose. During pickup, the civilian’s palm was 0.3031 m from the handle at ownership transfer. At the end of that step the visible knife had moved 0.2917 m and rotated 136.14° from its floor pose. The first-encounter input produced these measurements on 2026-12-05 CST (Asia/Shanghai), using the RC1 PCK with SHA-256 `3283711aec094ee2170b9ae3ff6e0cf0951f3f05b84c9e2a229b930b794b2fca`.

The same published RC1 pack passed the six original route scenarios and the instrumented opening, 1,199 assertions in all. The central and wall routes boarded in 194.45 and 186.60 s respectively. The runner recognizes this exact PCK by its hash and repeats its seven baseline routes. Logs from the rerun are in `underpass-combat.rmf9sz`.

The `camera` route sends real mouse-wheel input at the south landing, reads the saved setting, and measures the distance to the camera. It then descends the stairs and sweeps the low camera beside the east wall. A 0.10 m radius sphere checks the camera volume on all 145 orbit ticks. The main routes also raycast from the player's pivot and project the player's head and feet into the camera when there is room. Each incoming contact must follow the individual opponent’s own windup cue. The runner gives each route a fresh profile under a newly created temporary evidence directory.

### Pickup grounding

A frame-by-frame review of the opening pickup prompted a second test. It applies the live skeleton and inverse bind transforms to all 1,952 vertices of the imported civilian boots and raycasts the tile beneath each toe. An intermediate source build put the right knee 25.1 cm below the floor with the knife and 30.7 cm below with the baton. The knee spent 0.20 and 0.22 s more than 3 cm below the tile respectively. Checking just the toe joints understated the problem. A first revision grounded both shoes but left a 10–12 cm gap between palm and handle.

The corrected source and final PCK each produced 37–38 samples per reach at 60 Hz. At their lowest point the visible soles stayed 2.5 mm above the tile for the knife and 3.0 mm above it for the baton. The right knee stayed at least 16.8 and 14.3 cm above the floor respectively. At the end of the transfer step the models were 13.8 mm and 0.7 mm from their floor handles, with rotation changes of 0.00° and 0.17°. In the outer-range reach the lowest sole stayed 2.5 mm above the floor and the model transferred within 16.2 mm and 0.06°. At release, both drops began at the previous held model’s pose within 0.1 mm and 0.01°. [All three packaged reach traces, in metres](evidence/combat-refinement/pickup-clearance.csv)

### Story preservation

At 11:46 CST (Asia/Shanghai) on 2026-12-05, Godot 4.7.2 completed 1,251 checks on an isolated copy of the RC2 source. Two fresh games completed the seven chapters, one leaving with Mara and the other rescuing Ivo. A third run rescued Ivo from an unprepared checkpoint. Separate engine processes continued the new save and the original story RC1 chapter-seven checkpoint (SHA-256 `337923f1560d5f6e8f5ab1ed97f61a9f79eefb8edfe2967883751c79ad787794`). The import, launch, contracts and all five gameplay logs passed the runner’s engine-error check. Reproduce with `sh tests/run.sh /path/to/original-QA-profile/chapter.cfg`. The recorded run used evidence directory `underpass-qa.AwSi72`.

### Final Mac recording and movement comparison

The visual comparison used the same three viewpoints in the preserved story release, the first combat release and the revised passage. The new 2K tile maps, wear, practical lights and stair daylight make the crossing easier to read from both ends. Separate character studies caught a misplaced sling and exposed scalp before the outfits were accepted in gameplay. [Passage across three builds](evidence/combat-refinement/passage-comparison.jpg) · [Garment fitting, before the final hair pass](evidence/combat-refinement/wardrobe.jpg) · [Standard fighter's final crop](evidence/combat-refinement/standard-hair.jpg)

The 3:03.600 crossing uses the frozen PCK and an automated keyboard/mouse player in the native Metal renderer. It entered at the south stairs, countered unarmed, collected and used the knife and baton, and boarded at 182.57 s with 40.6 health and two pursuers. The 474 checks in this run are separate from the nine-route regression total. The 5,508-frame movie is 1280 × 720 at 30 FPS with stereo 48 kHz game audio. The decoded mix peaked at −8.5 dBFS. The first recording paused before the exit. A fresh recording completed after the capture window was set to ignore desktop focus. [Full crossing](https://github.com/MohiOnirban/underpass/releases/download/v2.0.0-rc2/UNDERPASS-2.0.0-rc2-gameplay.mp4) · [Recorded events and game times](evidence/combat-refinement/recording-events.tsv)

Review included the south descent, first parry and counter, both pickups, wall-side combat, north stairs and boarding. The pickup now reads as a crouch and recovery. At tight rear angles the civilian's body can briefly conceal the small handle. Character faces retain a stylized finish in close-up. [Counter into pickup](evidence/combat-refinement/counter-to-pickup.jpg) · [South descent](evidence/combat-refinement/south-descent.jpg) · [First counter](evidence/combat-refinement/first-counter.jpg) · [Two opponents](evidence/combat-refinement/south-stair-encounter.jpg) · [North stairs](evidence/combat-refinement/north-stair.jpg) · [Boarding](evidence/combat-refinement/boarding.jpg)

The 60 FPS movement film from the extracted app pack has 1,249 frames (20.817 s). It includes a walk into sprint, release to stop, direction reversals, low-ceiling and wall-side orbit, and changing the camera distance. All 1,198 sampled physics ticks showed the player's head and feet with a clear camera sphere and sightline. The separate low-orbit test above covers close wall compression. The table shows lower-ankle travel during the supporting part of each stride, including heel roll. A negative correlation means the arm and leg on a given side swing in opposite directions. [Movement film](https://github.com/MohiOnirban/underpass/releases/download/v2.0.0-rc2/UNDERPASS-2.0.0-rc2-movement.mp4) · [Sampled frames](evidence/combat-refinement/motion-study.jpg) · [RC1 trace](evidence/combat-refinement/motion-rc1.csv.gz) · [RC2 trace](evidence/combat-refinement/motion-rc2.csv.gz)

| Gait and package | Body speed | Arm/leg correlation | Median supporting ankle speed |
| --- | ---: | ---: | ---: |
| RC1 walk | 3.05 m/s | −0.152 | 0.37 m/s |
| RC2 walk | 1.80 m/s | −0.960 | 0.07 m/s |
| RC1 sprint | 4.60 m/s | +0.462 | 1.42 m/s |
| RC2 sprint | 4.60 m/s | −0.893 | 0.81 m/s |

### Mac distribution

The ZIP passed an integrity test. Extracting it with `ditto` produced an ad-hoc signed arm64/x86_64 application that passed `codesign --verify --deep --strict`. Its own executable launched on Apple M1 and exited cleanly. The HUD check on the extracted PCK found all settings buttons and all four sliders inside both the actual 960 × 540 and 1920 × 1080 viewports. The release remains unnotarized. Intel execution, installation under a fresh macOS quarantine, extended thermal behavior and first-time human play are unverified. Native Metal still emits the previously isolated reflection-probe texture warning on exit. [Frame times and hardware](evidence/combat-refinement/performance.md) · [Reference pack acceptance criteria](art_direction/combat/QUALITY_GATE.md)

| RC2 download | Bytes | SHA-256 |
| --- | ---: | --- |
| Mac ZIP | 257,330,685 | `d7224d8f273ebbf76208e00e6c96337716cdebed1eccc380477b38af7c80c9bb` |
| Complete crossing | 229,975,589 | `07d61029f2ac4aadecdef527bedf8a2f0169728ff50ecec0bfe1ae05d9be0865` |
| Movement study | 32,395,430 | `811900f6c520cab718161e189c935bbd7a60011a1cbd5ee1e020b807d00df0df` |

At 2026-12-05 13:13 CST (Asia/Shanghai), all three public downloads matched the byte counts and SHA-256 values above. The release tag resolves to `40f4ce7`. [Published RC2](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc2)

## 2.0.0 RC1 distribution and rendered inspection

Verified on 2026-12-05 at 08:16 CST (Asia/Shanghai). The Mac archive contains a universal arm64/x86_64 app. It passed ZIP integrity and strict deep code-signature checks, and its own executable launched on the M1. The app is ad-hoc signed, and Gatekeeper’s command-line assessment returned rejected. README.md includes the per-app first-launch option. No Intel run or freshly downloaded quarantined launch was performed.

| Quality gate | Evidence and limits |
| --- | --- |
| Movement, camera and environment | Reviewed the full south descent, melee beside the stairs and north boarding from the exported resources. In the first render an opponent’s hands could disappear behind the civilian. The near-combat camera now moves sideways while preserving the collision-tested boom. Surface wear, local reflections and shadows were adjusted after the first corridor capture. [South descent](evidence/combat/south-stair.jpg) · [Two fighters](evidence/combat/stair-encounter.jpg) · [Gangway](evidence/combat/boarding.jpg) |
| Character art and animation | Three 53-bone rigs have 33 clips per role and 80 embedded image maps in total. Frame inspection led to fitted finger grips, corrected eyes and shirt collars, better coat contrast and a shorter civilian hairstyle. The cast and facial movement retain a visibly stylized finish in close-up. Exact hand or foot contact on every possible slope and strike remains unverified. [First counter](evidence/combat/first-counter.jpg) · [Knife pickup](evidence/combat/knife-pickup.jpg) · [Staged grip detail](evidence/combat/grip-study.jpg) |
| Combat, AI, physics and equipment | Six final-PCK input routes passed 981 checks. Three approaches boarded the moving ferry’s lowered gangway, including an unarmed evasion route with three active opponents. Interruption, ownership, switching, directional defense, slopes, walls, both entrances, defeat and retry are covered below. [Stair contact](evidence/combat/stair-fight.jpg) |
| Presentation and sound | The final PCK recording contains 5,429 frames at 1280 × 720 and 30 FPS, and stereo 48 kHz audio from the game mix. Input reached the gangway at 179.92 s with 57.3 health and three pursuers. The PCM capture peaked at −8.8 dBFS. The final frame shows the Northbound ending. The settings screen was rendered and its button bounds checked at actual 960 × 540 and 1920 × 1080 output. [Recording and release](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc1) · [Capture event times](evidence/combat/recording-events.tsv) · [Ending](evidence/combat/northbound.jpg) |
| Performance and replay | Twenty final-PCK measurements cover five profiles and four views. Native 1080p Cinematic averaged 33.4–40.9 FPS; Performance lighting at 75% 3D scale averaged 64.9–74.9 FPS at the same output size. The independent input runs establish alternative strategies. First-time human enjoyment, preferred difficulty and extended thermal performance are open. [Hardware, percentiles and reproduction](evidence/combat/performance.md) |

The 237,029,035-byte ZIP has SHA-256 `5d4d713b3159d08bd553f0411df330144f48f38309eb7fbd3dedd08cfe8c942e`. The 175,583,715-byte MP4 has SHA-256 `7275f71256850eee79d11cf553a3217a28f1052ae33cfa254bdf064382e994db`. From the repository root, use `sh tools/record_combat.sh build/combat-rc1/UNDERPASS.app crossing /path/to/output` to generate a fresh recording and viewport stills.

The legacy suite also passed 1,166 checks in this checkout across contracts, both story endings, lean rescue and persistence, with isolated save files.

## Combat crossing · input and physics verification

The independent driver loads the project's configured main scene. It uses the title and retry interfaces, physical key events, left/right mouse inputs and relative camera motion. It reads the production simulation to choose directions and log contacts. Fighter positions, damage, equipment transfers and exit access all come from the shipping gameplay code. The source and exported-PCK runners each create a new temporary directory for their profiles and logs.

**Reproduce the full suite** with `sh tests/combat_routes.sh`. For exported resources use `sh tests/combat_routes.sh /path/to/UNDERPASS.app`. The alternate wall route uses 30 fixed process frames/s, the other suite routes use 60, and the game retains its 60 Hz physics tick in all three. Fixed-rate replay tests simulation consistency. Hardware performance is measured separately.

**Capture a playthrough** by setting `UNDERPASS_COMBAT_CAPTURE_DIR` to a fresh output directory. The driver writes simulation times and process-frame numbers to `events.tsv`. With a graphical renderer, it also saves the next drawn viewport at each marked event. Godot's movie writer can capture continuous video and game audio in the same run. Replace `encounter` with `crossing` for the whole route.

```sh
qa_dir=$(mktemp -d)
UNDERPASS_DATA_DIR="$qa_dir/profile" UNDERPASS_COMBAT_CAPTURE_DIR="$qa_dir/frames" \
  /Applications/Godot.app/Contents/MacOS/Godot --path . --fixed-fps 30 \
  --write-movie "$qa_dir/first-encounter.avi" res://tests/combat_route.tscn -- encounter
```

### Scheduled ferry and sustained opposition

At 07:59 CST (Asia/Shanghai) on 2026-12-05, all six isolated Godot 4.7.2 source processes passed, with 981 assertions and clean engine logs in `underpass-combat.sd9KvG`. Three different input paths reached the ferry with opponents still active. Each triggered the physical boarding gate after 172 seconds of passage action and then walked across the lowered gangway. A downward physics ray at the ending identified the ferry's own supporting collider. Final player positions were within 0.02 m of the centerline, past z = −36.5 m.

| Escape route | Checks | Gate opened | Boarded | Health | Admitted / down / still live |
| --- | ---: | ---: | ---: | ---: | ---: |
| Central combat, then withdrawal | 365 | 175.40 s | 194.45 s | 30.0 | 19 / 16 / 3 |
| Wall and stair combat | 455 | 175.98 s | 186.58 s | 1.8 | 22 / 21 / 1 |
| Unarmed movement and sprint | 33 | 175.40 s | 181.80 s | 39.4 | 3 / 0 / 3 |

The first two routes acquired the knife and baton. The central player fought through the scheduled groups, then withdrew from reserve opposition at 134.10 s, dodged pursuit and crossed from the far end when the ferry berthed. The wall route kept fighting until boarding. All 19 and 22 admitted enemies respectively descended their approach, and 16 and 17 reached the tunnel floor. The remainder were intercepted on the approaches. The unarmed civilian completed five laps, steered around pursuers, took three hits and boarded using only movement, mouse look and sprint. That survival route saw three live opponents descend to the passage floor and used no attack, guard, dodge or pickup input.

All three routes sampled a clear follow-camera line throughout traversal and escape. The sample counts were 1,944, 1,865 and 1,818. The largest per-tick displacement over those routes was 0.107 m. Full-boom samples kept both head and feet in the camera frustum. The wall route included a real wall collision, a camera compression/recovery cycle, a strike guarded beside the wall, a collision with solid furniture and successful strikes on the stair slope.

**Other controls.** The defeat/settings/retry route passed 68 checks, including keyboard focus, a game pause, active viewport render scale and engine frame limit, then a new unarmed run after seven incoming hits. The interrupted-pickup route passed 39 checks. A hit during the reaching motion left the knife visible and available for a subsequent E press. The separate north-landing call route passed 21 checks. E moved the scheduled berth forward by exactly 16 seconds, and a second press preserved that schedule. The three complete escapes in the table used the normal berth time. These deterministic input replays establish observed game durations and outcomes. Human first-play pace and difficulty remain unmeasured.

### Final camera and embedded Mac release

At 08:12 CST (Asia/Shanghai) on 2026-12-05, all six routes completed against the final re-exported PCK embedded in `build/combat-rc1/UNDERPASS.app`, including the native audio shutdown fix. Each route used a fresh Godot 4.7.2 process, an external driver and its own temporary profile. The six logs in `underpass-combat.QjA8dE` contain 981 passing checks and zero engine or script errors. The preceding camera candidate also passed the same suite in `underpass-combat.bkhAfO`.

| Verified final file | Bytes | SHA-256 |
| --- | ---: | --- |
| `UNDERPASS-macOS-2.0.0-rc1.zip` | 237,029,035 | `5d4d713b3159d08bd553f0411df330144f48f38309eb7fbd3dedd08cfe8c942e` |
| `UNDERPASS.app/Contents/Resources/UNDERPASS.pck` | 190,509,672 | `3283711aec094ee2170b9ae3ff6e0cf0951f3f05b84c9e2a229b930b794b2fca` |

The PCK streamed directly from the final ZIP matched the exact bytes tested in the app.

The packaged central route boarded at 194.45 seconds with three active enemies. The packaged wall route boarded at 186.60 seconds with one active enemy, and the movement-only route boarded at 181.80 seconds with all three active. Each escape ended over the ferry's own gangway collider. The settings and defeat run, interrupted pickup and one-time call panel also passed. Separate source runs with the final camera passed the wall route and the central crossing. Repeating the central route at 30 fixed process frames/s for the film reproduced its 60-process-frame result of 194.45 seconds and 30.0 health at the ferry.

### Movie-writer audio cleanup

The first 30 FPS encounter movie completed all 21 requested PNGs. The last PNG finished 13 movie frames before shutdown. The engine reported 16 retained objects and five resources. The full packaged movie also reached the ending before reporting nine retained objects and two resources. The title-only native shutdown reported only the separately documented reflection-probe texture warning.

At 08:06 CST, a 320 × 180 native Metal reproduction used just a camera and the game's audio node, playing arrival, ferry and equip cues over the ambient loops. Immediate movie-writer shutdown reproduced the retention with eleven objects. Verbose output named five `AudioStreamWAV` objects and six `AudioStreamPlaybackWAV` objects, including `equip_knife_1.wav`, `arrival_2.wav` and `ferry_1.wav`. Repeating that scene after calling `stop_audio()` and advancing 23 physics ticks before quit exited cleanly. The tiny scene had no gameplay driver, screenshot coroutine or reflection probe. The QA driver now stops audio after its final audible section and advances 24 physics ticks before closing a graphical run. The release also handles the Quit button and window-close request by stopping the sound pool and allowing 0.45 s for the mixer to drain. A 960 × 540 native graphical movie exercised the keyboard Quit path with audio active. Its verbose shutdown log recorded the seven known reflection textures and released the audio streams and playback objects.

### Representative first encounter

At 07:31 CST on 2026-12-05, two offline Godot 4.7.2 headless runs passed against the integrated first encounter with all three imported character rigs. A standard enemy descended the north stairs. The first route guarded an incoming strike at 13.50 game seconds, parried at 15.25, landed an unarmed counter at 15.47 and finished the opponent with a heavy attack at 16.12. E acquired the dropped knife at 17.58, 1 put it away and 2 drew it again. The follow-camera ray was clear in all 188 sampled positions. The second run took seven unblocked hits, reached defeat and restarted through the focused Try Again button. Both processes exited 0 with clean engine logs.

### Five-wave crossing before the scheduled ferry berth

At 07:43 CST (Asia/Shanghai) on 2026-12-05, four independent Godot 4.7.2 source runs completed with 639 passing assertions and clean engine logs. Their isolated evidence directory was `underpass-combat.zJKJx5`. The figures below use elapsed game time.

| Route | Checks | Result |
| --- | ---: | --- |
| Central crossing at 60 process frames/s | 265 | Escaped in 105.93 s with 94.1 health. Acquired the knife at 17.58 s and baton at 31.03 s. |
| Wall and stairs at 30 process frames/s | 275 | Escaped in 109.75 s. Acquired the knife at 22.17 s and baton at 34.47 s. Took a hit beside the east wall and another in the later encounters. Between-wave recovery restored health to 100. |
| Defeat, settings and retry | 60 | Escape froze movement, time and damage for 65 ticks. Keyboard navigation opened Controls and Settings, changed lighting and the actual viewport render scale, then restored both. Seven enemy hits led to defeat at 26.28 s. Try Again created a new unarmed civilian with full health at the south landing. |
| Interrupted pickup | 39 | An enemy struck at 26.15 s while the civilian was reaching. The knife stayed on the floor, visible and available. A second E press transferred exactly one knife and removed the floor copy. |

Both escape runs used a real title-menu mouse click, cleared all five waves and saw all twelve opponents descend from their entrance. Fighters engaged on the stairs and tunnel floor, following arrivals from both directions. The camera's pivot-to-lens ray was clear at all 1,059 central samples and 1,097 wall samples. In clear-boom samples, both head and feet projected inside the camera frustum. The largest per-tick fighter displacement was 0.081 m. The wall route sprinted into the east wall, struck a solid piece of furniture, recovered camera distance and guarded an incoming strike near the wall. Each opponent's committed attack was exclusive. The driver repeated E after each acquisition and checked that hands, belt and held model agreed with the selected slot.

The central route read later windups, moved sideways nine times during recovery and combined light, heavy and counter inputs. In waves 2–5 it took three hits, parried twelve strikes, landed eleven counters and evaded three strikes within their contact windows. Opponents blocked ten strikes, dodged two, and a heavy stayed in its attack after absorbing a frontal light strike. The wall route produced thirteen later parries, twelve counters and four contact-window dodges. Camera and timing checks cover these two paths. Combat enjoyment, first-time input discovery and replay value require human playtesting.

The optional `pressure` route repeats the opening, then closes distance and uses light strikes. Under the earlier tuning, this input strategy cleared twelve opponents and reached the ferry at 85.25 s without damage. Repeated against the revised game, it fell to the second wave at 28.52 s with two opponents down. Later enemies blocked four strikes and a heavy absorbed one. The route printed 84 passing physics and input checks with a defeat outcome. Reproduce with an isolated `UNDERPASS_DATA_DIR`, `--headless --fixed-fps 60 res://tests/combat_route.tscn -- pressure`.

## 1.1.0-rc1 — Passage 14 art, gameplay and asset checks

On 2026-12-05 at 00:03:19 CST (Asia/Shanghai), an isolated copy of the 1.1.0-rc1 release source passed **1,251 assertions** using Godot 4.7.2.stable.official.ed1daf0bf on macOS. The editor import, main scene launch and six test processes completed with zero engine or script errors. The runner used isolated game profiles and a copy of the original RC1 chapter-seven checkpoint. Its SHA-256 matched the RC2 compatibility record below. The test logs were written to `underpass-qa.fwRpZ5`. SHA-256 comparison covered all 264 files in the runtime and test directories and the project settings. Every file matched the release checkout. Reproduce with `sh tests/run.sh /path/to/rc1-qa-profile/chapter.cfg`.

| Route | Checks | Observation |
| --- | ---: | --- |
| Contracts | 34 | Board rules, damage, recovery and malformed-save handling passed. |
| Apart | 410 | Completed all seven chapters and left with Mara after confirming the choice. |
| Unprepared rescue | 94 | Continued the apart route’s chapter-seven checkpoint, recovered from an empty lamp and brought Ivo back. |
| Together | 597 | Played both table games, visited both companions and the two readable documents, played football and rescued Ivo. |
| Fresh-process Continue | 31 | Restored chapter seven, its original objective, spawn and saved options. |
| RC1 checkpoint | 85 | Identified and rescued Ivo using the genuine pre-refinement save. |

**Input and framing.** The route walked to Mara, Ivo and the board, acquired their physical interaction rays and sent E through Godot input. The companions’ faces projected inside the view beside their conversation panels. Both the initial and returning title held the seated, skinned companions and cleared the hostile actors. The board’s nine projected centers each belonged to exactly one button. Mouse presses and releases at those centers placed the player’s washers, triggered Ivo’s replies and updated the pieces on their physical squares. The occupied-cell keyboard check, leaving an unfinished round and both Last Washer outcomes passed.

The first square-viewport run exposed a fixed camera offset that cropped one of the nine Last Washer pieces. After the camera adjustment, the test checked the bounding corners of every visible token against the view and the panel. All nine were visible at the start and on replay. The pile also showed six, four, two and zero pieces after the corresponding turns. A resize to a 1280 × 720 logical viewport and back to 1280 × 1280 during play retained the pile and framing. These tests dispatch engine input. Equipment aiming and audible playback require the separate graphical run.

A later seating change also brought Mara into the direct interaction ray to Ivo after the chapter-four figure encounter. Restoring Ivo’s separate chapter-four position let both routes reach him by walking and pressing E. The two-person route walked 142.1 m in the path helper and the three-person route walked 238.1 m.

**Source and attribution.** All 21 environment prop files and ten surface sets appear in the environment manifest. The 32 distinct Poly Haven source entries across the environment and street manifests matched the provider’s asset identifiers and artist lists. The character source checkout matched the credited CharacterCreator revision. The input hand mesh and photo skin hashes matched the equipment manifest. The runtime model audit found 33 GLBs with valid container lengths and all 6,260 buffer views within bounds, and resolved all 33 external image and buffer references across the model files. All 75 literal resource references checked in runtime scenes, shaders and scripts also resolved. The provider records describe the source art as CC0. [Poly Haven license](https://polyhaven.com/license) · [MakeHuman bundled assets](https://github.com/makehumancommunity/makehuman/blob/master/LICENSE.md#c-the-license-for-the-bundled-assets) · [CharacterCreator output license](https://github.com/kblood/CharacterCreator/blob/852e48f316b90a0937234886630e4fb4cdfd1f78/LICENSE-NOTES.md) · [Innerscene hand listing](https://www.innerscene.com/tools/library/3d-parts/posable-anatomical-right-hand-f6098b4f)

The rug texture derives from The Metropolitan Museum of Art’s public-domain image of accession 30.95.149. The corresponding collection record flags the image as public domain. The museum publishes these images under its CC0 Open Access policy. [Collection record](https://www.metmuseum.org/art/collection/search/448422) · [The Met Open Access](https://www.metmuseum.org/hubs/open-access)

### Reflection probe shutdown warning

At 23:56 CST on 2026-12-04, the M1 reported seven leaked rendering-device texture handles when the title’s Quit button closed the game using Forward+ Metal. In a temporary copy, disabling only the three local reflection probes cleared the warning. Both processes exited successfully.

A separate 640 × 360 project reproduced the same result with one stock `ReflectionProbe`, a camera and a box mesh. The probe produced seven handles at exit on Forward+ Metal and Mobile Metal. The box and camera alone exited cleanly on both, and OpenGL Compatibility exited cleanly with the probe. Explicitly deleting the probe, draining twelve drawn frames, deleting the mesh and camera, and draining another twelve frames still produced seven. Three create/delete cycles in one world also produced seven in total and reported identical texture memory after each cycle.

The 4.7.2 renderer allocates a cubemap color texture and six face views for its reflection atlas. Its cleanup function releases the reflection and depth resources and omits the color buffer. This matches the seven handles observed with the stock nodes. The release retains the local reflections. The experiment covers three cycles in one world and makes no claim about longer sessions or other engine versions. [Godot atlas allocation](https://github.com/godotengine/godot/blob/ed1daf0bf/servers/rendering/renderer_rd/storage_rd/light_storage.cpp#L1613-L1637) · [Godot atlas cleanup](https://github.com/godotengine/godot/blob/ed1daf0bf/servers/rendering/renderer_rd/storage_rd/light_storage.cpp#L1431-L1448)

### Visual review of the packaged game

On 2026-12-05 at 00:04 CST (Asia/Shanghai), the reviewer inspected all ten 1280 × 720 Metal captures from the signed distribution’s PCK. Native-size shelter and conversation views from the preceding lighting check were compared with supplied concept 01. The final board frame was also inspected at native size. The title shows both seated companions beside the lantern. In the shelter, Mara holds her chipped cup near the camera and Ivo faces her across the table. The patterned rug, bedding, hanging curtains, cups and supplies define their living area. The portrait leaves Mara’s eyes, brow, mouth and mug clear of the shelf and the full choice panel. Her coat weave and face have visible detail at this distance.

The street entrance shows cornices, window recesses and stepped rooflines around the broken depot arches. The flashlight casts a concentrated pool over the maintenance figure and over the wall register in their respective frames. The rescue frame separates the real courier from the hooded figure behind him. The red emergency light and overhead pipes frame the north shutter and its closure sign. Distinct hands hold the light and sidearm in the defense frame. All nine board squares and both kinds of pieces are readable.

Reducing the table lantern’s specular contribution to 0.12 brought back wood grain around the highlight. Within the same 455 × 360 pixel sample left of the grid in frame 04 (x 0–454, y 130–489), the count of near-white pixels fell from 25,767 to 8,511, a 67% reduction. Each near-white pixel has all three color channels at or above 250/255. A bright patch remains beside the board. The foreground cup and lamp also have bright highlights in frame 09. Concept 01 brings the people closer together, lights their faces more selectively and gives its walls, clothes and floor more local variation. The game’s passage retains more open floor and uniform repeated surfaces. These are ten staged views. Movement between frames, other camera positions, first-visit discoverability and human comfort require separate observation.


## Mac art release and renderer verification

2026-12-05 00:05 CST (Asia/Shanghai). Godot 4.7.2, Apple M1, 1280 × 720 window. The universal ad-hoc signed app was extracted from the release archive and passed strict signature verification and ZIP integrity verification. Its own executable started with Metal Forward+ and ran for 180 frames. Inspection of the PCK found 221 logical resources and the configured main scene. Private saves, art references, screenshots and developer drivers were excluded.

`UNDERPASS-macOS-1.1.0-rc1.zip` is 205,492,594 bytes, SHA-256 `a0aac2398d30aab3ca48d91fd9c715bff6ed3369a9ffb6d99fe8be75f92ab289`. A public HTTP range request to the GitHub asset returned 206 and the ZIP header. GitHub reported an uploaded asset with identical byte length and SHA-256. The signed bundle passed `codesign --verify --deep --strict`. The read-only `spctl --assess --type execute` returned “rejected” (3) for this unnotarized ad-hoc build. The player guide links the app-specific first-launch procedure. The enclosed PCK SHA-256 is `b9dc203cc9c1943d1a77b5727214c170cd1fcd258cb30540efd70d6934d9a906`.

**Packaged game.** The extracted PCK independently passed the apart route (410 checks), together route (597) and a new-process Continue (31), for 1,038 checks. Log set `underpass-pack.buRi6r`. The ten [captured frames](evidence/) use the shipping PCK and its actual viewport. Graphical input rotated the captured camera, fired one round, and placed a washer that Ivo answered. The master mix produced 5.26 seconds of 48 kHz stereo, peak 0.3933 and RMS 0.03040. The tests used temporary profiles.

**Rendering.** Each cell shows average FPS / 95th-percentile frame time in milliseconds. Four profiles ran sequentially against the same exported PCK. Each view had 90 warm-up frames followed by 240 measured frames with VSync and the frame cap disabled.

| Profile | Occupied shelter | Maintenance with flashlight | South entrance |
| --- | ---: | ---: | ---: |
| Forward+ on Metal, high (default) | 68.7 / 14.74 | 93.4 / 11.83 | 86.4 / 11.69 |
| Forward+ on Metal, low | 131.0 / 7.73 | 200.5 / 5.08 | 183.7 / 5.53 |
| Mobile on Metal, high | 151.1 / 6.81 | 221.1 / 4.59 | 256.5 / 3.96 |
| Compatibility on OpenGL, high | 35.3 / 30.19 | 99.6 / 14.14 | 69.2 / 15.48 |

Forward+ retains room reflections, contact shading, volumetric illumination and shadowed lighting at full resolution in the high setting. Low uses 78% linear 3D render scale, disables the expensive shading options and retains native-resolution text. The published default also enables VSync. The three fixed views cover different loads. Long-session thermals, other display sizes, actual Intel hardware and fresh downloaded-app Gatekeeper behavior remain unmeasured. The Metal shutdown diagnostic is documented above.

From the repository root, after extracting the app:

```sh
sh tests/packed_routes.sh build/art-rc1/UNDERPASS.app
sh tools/render_review.sh photos build/art-rc1/UNDERPASS.app /tmp/underpass-review-photos
sh tools/render_review.sh timings build/art-rc1/UNDERPASS.app /tmp/underpass-review-timings
```

### Rebuilding the art from source

2026-12-05 00:12 CST (Asia/Shanghai). The authoring tools ran against cached, licensed originals in temporary output directories. On this Mac, Blender 5.3 reproduced the four shipping character GLBs byte-for-byte. All 48 environment GLBs and JPEGs also matched. Re-fetching the three pinned rusty-metal inputs reproduced their output maps, and modifying a cached source caused checksum validation to fail. The equipment recipe reproduced the four hand-pose GLBs and nine texture maps byte-for-byte. The flashlight and sidearm had identical positions, normals and indices. Their largest UV difference was 5.96 × 10⁻⁸. Godot 4.7.2 loaded all six regenerated equipment scenes and resolved 27 material texture references. The playable release and its checksum were unchanged by these source-tool checks.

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

## Replacement protagonist in the crossing

On 2026-12-05 the Apple M1 ran the replacement civilian in Godot 4.7.2 Forward+ Metal. The 50,776,196-byte GLB has SHA-256 `bfa87eef72bb3724c33fef29f77f557880c07f887c60815bf720790b30d2d22d`. It contains 13 new visible meshes on the existing 53-joint rig and 34 gameplay clips. The head has 16 expression bindings. [Component licenses and recipes](actors/combat_art/LICENSES.md)

We recorded the opening encounter with actual game input and stereo audio. Its 71 checks included an unarmed counter, the dropped knife and an equipment switch. At pickup the on-screen handle was 13.8 mm from its measured target. The source equipment, edge-pickup and wall-camera routes separately passed 159, 88 and 13 checks. Both pickup poses sampled the 33,736 vertices of all ten boot surfaces, with the lowest sole about 9.5 mm above the floor. The wall orbit had zero lens overlaps and zero obstructed rays across 103 samples.

The recorded movement study kept the full figure in view for all 1,198 sampled ticks, with zero lens overlaps or blocked sight lines. Walk and sprint measured 1.80 and 4.60 m/s. Arm/leg swing correlations were −0.960 and −0.893. Median speed of the lower ankle was 0.07 and 0.81 m/s during support. These are pose measurements from a fixed-rate replay. Live frame rates require the separate benchmark. [Recorded traversal frames](evidence/cast-review/civilian-traversal.jpg)

The close comparison shows RC2 on the left and the replacement on the right under the same street lighting. The characters were looking and blinking independently. A 1600 × 900 review camera was used for the portrait. Skin and clothing carry finer surface detail. The crown and hairline still read in clumps and the jacket drapes more stiffly than the supplied sheets. Specialist lateral-motion sampling also found five left-reversal ticks with 25–40 mm sole penetration. [Daylight comparison](evidence/cast-review/civilian-comparison.jpg) · [Full frame](evidence/cast-review/civilian-daylight.jpg)

Reproduce with `sh tools/review_character.sh source /tmp/underpass-cast`, `sh tools/review_motion.sh source /tmp/underpass-gait movie`, and `python3 tools/analyze_motion.py --check /tmp/underpass-gait/motion.csv`. Both scripts use isolated player data. The replay driver filters the desktop mouse during photographic tests.

## Replacement opponent cast

On 2026-12-05 Godot 4.7.2 rendered the new standard and heavy fighters on the same sunlit street mark as the civilian. These two comparison photographs use a staged review camera and the game’s actual meshes and materials. Standard wears a lighter olive field jacket and equipment webbing. Heavy has a broader vest, knee padding and a fuller beard. Both have fitted gloves and a plain red cloth identifier. Hair, beard edges and fabric drape still look more rigid than the reference portraits. [Faces](evidence/cast-review/opponent-faces.jpg) · [Outfits](evidence/cast-review/opponent-outfits.jpg) · [Six design sheets](art_direction/enemies/README.md)

Each assembled opponent has 10 visible meshes, 53 joints, and the existing 34 base clips. Godot loaded both role-specific rigs and the physical opening and wall-camera routes passed 50 and 13 checks on the staged base cast. The native camera orbit sampled 103 rays with zero obstructions or lens overlaps. The original civilian and enemy models remain available under v2.0.0-rc2.

## Remy combat release RC3

2026-12-05 14:50 CST (Asia/Shanghai). Both standalone ZIPs include Remy's seven textured meshes on the game's 53-joint rig. The packaged game includes 81 named capture clips for each of Remy and the two opponents, adapted from 73 supplied FBXs. A fresh offline Blender rebuild of Remy reproduced the fitted GLB digest `7818e113b0a398ec161c4fd41bf05f30309c33026f43827e16cc93eaecf64c7f`. [Skin sources](actors/hero_art/remy/SOURCES.md) · [Capture inventory and hashes](evidence/cast-review/supplied-motions.tsv)

| Artifact | Bytes | SHA-256 |
| --- | ---: | --- |
| Windows x86-64 ZIP | 299854875 | `f553d342791b2d8f7c24e153fcdc919d612393e4068098d8eee96810d3e8fc13` |
| Universal Mac ZIP | 322505843 | `c92036047d739090e2742e0feb0a415c472bbd891bd748b761790b0ea777df6c` |
| Opening film | 20772845 | `be1934688d7eb96e9796f722a929c80ea0409465dd570f892b182546a51158cc` |

**Mac.** Extracted the ZIP with ditto, verified the ad-hoc signature and launched the exported universal executable on Apple M1 using Forward+ Metal. On the frozen pack (`26078076eb1ea2d96b455289b746bf1b0514c03a8d85ff0866f16f8351b22e9d`), all nine input routes passed 1,274 checks. The crossing reached boarding in 179.23 game seconds with 53.8 HP. The capture review passed 4,312 checks across 243 role variants. Remy's shoes retained at least 9.1 mm clearance during pickups. A pre-release camera study found a 44 cm miss on the inward knife strike. The corrected animation entered the opponent capsule by 13 cm during the native retest. [Remy in daylight](evidence/cast-review/remy-daylight.jpg) · [Opening gameplay](evidence/cast-review/remy-opening.jpg)

**Windows.** Tested ZIP integrity, checked x86-64 PE imports, and matched the archived EXE and PCK to the staged files. The Windows PCK digest is `a52e0b896e51a5fd948870069f9ee1636e344cec099b1c3a2127d2e274741c45`. A payload-by-payload comparison found identical gameplay, motion and character assets. The only platform-pack difference among 582 entries was the expanded Remy attribution text. Seven input routes passed 742 checks on the Windows pack in host Godot on macOS. The independent crossing and survival routes boarded at 179.23 and 188.35 game seconds. All three pursuers were alive in the survival route. The Windows pack also passed the 4,312-check capture review.

**Reproduce.** Run `sh tests/combat_routes.sh /path/to/UNDERPASS.app` and `sh tools/review_mixamo.sh /path/to/UNDERPASS.app /tmp/remy-review`. Both use isolated storage. The 21-second 720p opening movie used game input, the actual Mac pack, and stereo game audio; its encounter route passed 71 checks. Rendering the movie at 30 frames per second is independent of live performance. Mac notarization, Intel Mac hardware and Windows GPU performance remain unverified.

**Live Apple M1 frame times.** On the frozen Mac pack, four-second samples at 1280 × 720 Cinematic and full scale measured 73.5 FPS on the street, 62.9 with two opponents, 57.7 with three, and 56.1 late with three opponents and eight downed actors. The late sample had a 21.66 ms 95th percentile. Reproduce with `sh tools/combat_benchmark.sh /path/to/UNDERPASS.app /tmp/remy-bench high-720`.

At 1920 × 1080 output with Performance lighting and 75% 3D scale, the same four views averaged 89.7, 78.9, 75.3 and 69.4 FPS respectively. The late sample had a 16.84 ms 95th percentile. The short runs used an uncapped frame rate.

**Published-release check, 2026-12-05 14:59 CST (Asia/Shanghai).** The Windows runner downloaded the public ZIP, extracted and launched UNDERPASS.exe headlessly, and checked its startup log and exit code. The matching official Windows Godot 4.7.2 executable then ran an external input replay on that same published PCK. It passed 364 crossing checks. Windows GPU rendering was outside this headless run. GitHub’s size and SHA-256 receipts matched all three artifacts above, and independent public range requests returned the tested first and last 65,536 bytes of every file. [Native Windows run](https://github.com/MohiOnirban/underpass/actions/runs/47491575393) · [Release files](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc3)

## Remy health balance RC4

2026-12-05 15:18 CST (Asia/Shanghai). Every enemy starts at 46 HP and Remy starts at 276 HP. A defeat grants up to 55.2 HP immediately. The health fixture verified the opening, seasoned standard and heavy ratio, no heal on a nonlethal strike, healing with a live enemy present, the health cap, simultaneous weapon-drop feedback, and exactly one heal on the last defeat of a wave.

All ten source routes passed 1,127 checks, including retry after defeat. The Mac export passed its ad-hoc signature check and repeated health (13 checks) and crossing (298 checks) against the shipped pack. The replay boarded at 182.45 game seconds with 242.3 HP, 19 opponents downed and two alive. Opened the packaged Mac app on the Apple M1 for the player. The Windows ZIP passed its integrity check and contains the x86-64 executable and PCK. Both export manifests included Remy and all three role libraries.

| Artifact | Bytes | SHA-256 |
| --- | ---: | --- |
| Windows x86-64 ZIP | 300006085 | `7712f53d71fc67f54a0d364ec16e7a49c31573d2a9a78e07a361a40cba941d9e` |
| Universal Mac ZIP | 322500439 | `9afaa49ff3b86eaaebedd3590f7af4351e32374b52d4b9b903bc0a4bf40ef5c1` |

Reproduce with `sh tests/combat_routes.sh`. Run `UNDERPASS_ROUTES='health crossing' sh tests/combat_routes.sh /path/to/UNDERPASS.app` to verify the Mac package.

**Published release checks, 2026-12-05 15:29 CST (Asia/Shanghai).** Both public ZIPs matched their GitHub SHA-256 receipts. The first and last 64 KiB of each public download matched the local archive. The Windows pack passed all 13 health checks in host Godot. The Windows runner launched the published EXE headlessly, then replayed the crossing against its packaged data using Windows Godot. The replay passed 293 checks. [Windows run](https://github.com/MohiOnirban/underpass/actions/runs/47494207957)
