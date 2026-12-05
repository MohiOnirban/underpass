# Development journal

## Foundation
The project began empty. Godot 4.7.2 stable is installed. Created an independent repository and agreed on subsystem ownership, input, encounter and progression contracts in ARCHITECTURE.md. See PLAN.md for remaining milestones.

## 2026-12-04 16:01 CST (Asia/Shanghai)
Story content and interaction contract now exist. Verified Godot version and fetched the matching macOS template from the official archive, checking its CRC and inner ZIP. Runtime integration, playable tests and release evidence remain pending.

## 2026-12-04 16:11 CST (Asia/Shanghai)
World and first-person systems are implemented. Isolated Godot checks exercised all 14 stationary interaction rays, navigation to the service wing and north stairs, standing versus crouched capsule clearance, physical descent and E interaction at the hatch, and the ball traveling out and back. The director now supports a free-order shelter, optional football, guided or manual winch operation, radio tuning, work-light selectors and an explicit departure choice. A focused Godot load of the director and panel completed without script errors. Integrated cast and UI/audio testing is next.

## 2026-12-04 16:22 CST (Asia/Shanghai)
Pushed the first implementation and memory checkpoint (57103fb) to GitHub main. The verified macOS export template is installed. Isolated graphical UI review covered menu, settings and board; the UI's actual engine license notices are accessible in credits. QA reproduced and we fixed malformed save acceptance; 34 isolated board, recovery and save assertions passed. The street approach now has a sweeping searchlight. Integrated release testing continues.

## 2026-12-04 16:28 CST (Asia/Shanghai)
Both physical source routes completed. Graphical testing on Apple M1 caught a HUD input blocker that headless tests missed. The corrected HUD lets captured mouse motion turn the camera and left-click spend ammunition. Six real engine frames were captured and reviewed. The opening now permits Ivo and the tins to be discovered before speaking to Mara. The evening also supports Last Washer and four optional conversation topics. Stored the three supplied proposals without changing their text or replacing the live design notes; see the adjacent IMPACT.md. Finish baseline packaging before refinement.

## 2026-12-04 17:15 CST (Asia/Shanghai)
RC1 passed 746 independent assertions, including two complete routes and fresh-process Continue. Exported the universal macOS ZIP, verified its strict ad-hoc signature and launched its embedded game for 120 graphical frames. The standalone archive checksum and graphical evidence are in TEST_REPORT.md.

## 2026-12-04 17:24 CST (Asia/Shanghai)
The revised story, readable documents, source-specific calls, light-based identification and both ferry responses are integrated. Independent QA traversed both branches, including an empty-inventory rescue using the crank and a real RC1 chapter-seven checkpoint. Graphical verification captured outgoing stereo audio on the M1 and exercised captured camera movement and firing. Inspecting final evidence and packaging RC2.

## 2026-12-04 17:27 CST (Asia/Shanghai)
RC2 passed 1,081 independent source assertions, plus both routes and Continue against the exact exported resources (356, 481 and 31 repeated checks). The extracted universal app passed signature and archive validation and launched on Apple M1. Reviewed eight gameplay frames and measured active stereo master output. A real-render A/B isolated flashlight shadow striping; the corrected final captures retain shadows. Release hash and reproduction commands are in TEST_REPORT.md.

## 2026-12-04 23:23 CST (Asia/Shanghai)
Stored and byte-compared six concept frames and their guide. The pre-overhaul RC2 gameplay frame shows large empty spaces, simplified standing figures and intrusive text panels. Assigned environment, cast and first-person artists. Confirmed Blender at /Applications/Blender.app/Contents/MacOS/Blender. RC2 remains available for comparison.

## 2026-12-04 23:35 CST (Asia/Shanghai)
The first rendered shelter now has real scanned furnishings, textured masonry and separate seated skinned actors. Reviewed its wide gameplay frame and table close-up against Image 01. Requested stronger wear and layered personal possessions, drier neutral floors, better shadow falloff and a visible cup in Mara's hands. Approved carrying the materials into the passage. A Metal play capture verified mouse selection on the physical board. Before integrating the new models, the UI/board changes passed 1,081 source assertions. Integrated asset and performance verification is in progress.

## 2026-12-04 23:40 CST (Asia/Shanghai)
First-person equipment now uses posed anatomical hands, shared cropped skin maps, tailored sleeves and the new 3D flashlight and sidearm. Seven hardware renders covered grip, recoil and charging. Source and asset provenance are in gameplay/art/. The character artist also fixed a seated collision intercepting the bench. QA is now checking the integrated level, both games and saves.

## 2026-12-04 23:59 CST (Asia/Shanghai)
Independent QA completed 1,251 source checks on the first exported art candidate, including the original RC1 save. The matching packaged route checks passed (410 apart, 597 together and 31 Continue). The ten Metal frames exposed flat residential facades, a low-contrast face, a dark empty band beyond Ivo and a service room without a distinct beam. The second pass assembled a CC0 apartment kit in Blender, built an optical reflector and emergency gate beacon, fitted a raised sleeping area and damaged industrial overheads, and refined the actors’ face maps. A new export, final gameplay replay and renderer comparison are underway.

## 2026-12-05 00:05 CST (Asia/Shanghai)
The final signed build passed signature and archive checks, launched its own executable on M1, and passed another 1,038 checks against its PCK. Independent source QA passed 1,251 checks including the genuine RC1 save. Reviewed ten fresh 1280 × 720 game frames and compared all three renderers and the low profile on the same PCK. A measured lantern adjustment reduced near-white pixels beside the playing grid by 67%. The archive checksum, frame timings, input, audio and known visual limitations are in [the final test report](../TEST_REPORT.md#mac-art-release-and-renderer-verification). Assets, code and the art-direction checkpoint are on main at 8ab3255. Release candidate v1.1.0-rc1 is ready for GitHub publication.

## 2026-12-05 00:07 CST (Asia/Shanghai)
Published [v1.1.0-rc1](https://github.com/MohiOnirban/underpass/releases/tag/v1.1.0-rc1) at 3f0448c. GitHub reports the Mac ZIP uploaded with the same SHA-256 and all 205,492,594 bytes as the locally tested bundle. A separate source-only checkpoint will retain the portable Blender and material preparation recipes for later art work.

## 2026-12-05 00:12 CST (Asia/Shanghai)
Retained the Blender and scan preparation recipes in tools/characters/, tools/environment/ and tools/equipment/. The regenerated cast and 48 environment resources matched the release bytes. Godot independently loaded all regenerated equipment, with only sub-texel floating-point differences on the flashlight and sidearm UVs. See [the authoring verification](../TEST_REPORT.md#rebuilding-the-art-from-source). Verified that the public release link serves ZIP bytes without authentication. The unnotarized app passes strict signing validation and is rejected by a Gatekeeper command-line assessment. README.md now includes Apple’s per-app first-launch instructions.

## 2026-12-05 07:14 CST (Asia/Shanghai)
Read the complete combat pack, reviewed the ten concept sheets and established the subsystem contract. The current published Mac game is still v1.1.0-rc1. Independent specialists are implementing the fighter and camera, the three character rigs and combat animations, and the enemy approach and attack behavior. The lead is integrating the open crossing, shelter scenery, director and presentation. No combat route or quality gate has passed yet.


## 2026-12-05 07:37 CST (Asia/Shanghai)
Captured the first fight from the actual player camera on Apple M1 Metal. Fixed an offscreen title menu and widened the camera shoulder. Independent input QA completed block → parry → counter → knife pickup → holster → redraw and defeat → retry. Both enemy entrances work in the real level. All 63 rig checks passed. The new audio mix captured in Godot peaks at −9.4 dBFS in the staged fight. The first full crossing took an expert input driver 85.25 seconds. Repeated light attacks beat the later groups too easily. Refinement is underway on that balance, the floor and shadows, weapon grips, and close character detail. See [combat QA](../TEST_REPORT.md).

## 2026-12-05 07:53 CST (Asia/Shanghai)
The first playable combat checkpoint is on GitHub at d0f3a96. Fresh native close-ups prompted changes to hand grips, eyes, skin, hair and fabric. The three final rigs passed 75 structural and grip checks. Revised later opponents can brace or recover into guard. A repeat of the original light-only tactic now loses in wave two. The ferry berths after sustained passage action and its crew can take a nearer berth if signalled. A defensive wall route boarded in 186.58 s with a fighter still pursuing; a movement-only route boarded in 182.03 s. The QA team is rerunning the suite with the gangway, and the performance engineer is timing 1080p on M1.

## 2026-12-05 08:09 CST (Asia/Shanghai)
Verified all six input routes with 981 assertions on the first Mac PCK, recorded the entire 194.45-second route with stereo audio, and regression-tested both original story endings. The render prompted a wider near-combat camera so an opponent's hands remain visible over the civilian's shoulder. The final cast has individual facial details, fitted grips and 33 motions per role. An isolated movie exposed live audio buffers retained during immediate shutdown. Waiting for the mixer before quitting resolved the ObjectDB/stream diagnostics in the actual Quit test. Re-exported the app and verified its signature. Final package hash and reproduction commands are in HANDOFF.md.


## 2026-12-05 08:16 CST (Asia/Shanghai)
The final signed PCK passed all 981 input checks. Its full graphical crossing completed in 179.92 s with 3 fighters still active. Recorded all 5,429 rendered frames and stereo audio, inspected the final gangway, first counter, stair fight and picked-up equipment, and confirmed unclipped Settings layouts at 960 × 540 and 1920 × 1080. Final M1 results across four views averaged 51.4–58.8 FPS at default 720p Cinematic and 64.9–74.9 at 1080p Performance with 75% scale. [Test evidence](../TEST_REPORT.md) · [Benchmark](../evidence/combat/performance.md).

## 2026-12-05 08:20 CST (Asia/Shanghai)
Published [The Last Ferry RC1](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc1) from commit 9368b70. GitHub reports the same full SHA-256 digests as the tested 237,029,035-byte Mac ZIP and the 175,583,715-byte stereo recording. Anonymous HTTP range requests returned 206 for both assets and matched the local file headers.

## 2026-12-05 11:32 CST (Asia/Shanghai)
Fetched the story art release tag and replayed the signed combat RC1 on the M1. A new Metal traversal film and per-tick rig trace captured 790 physics samples. RC1's clear views passed the silhouette check, but the ordinary 3.05 m/s movement outpaced the authored walk, the camera had a fixed boom, and the floor item spawned at a generic torso offset. Began a dedicated motion, combat and environment pass. The revised source and art have not yet been accepted against the final gate.

## 2026-12-05 11:53 CST (Asia/Shanghai)
The three rigs now have captured locomotion and 34 clips each. A repeated input study on Metal measured opposite arm and leg phasing during sprint (correlation −0.893, previously +0.462), with median support-ankle speed falling from 1.42 to 0.81 m/s at the same 4.60 m/s travel speed. The first fight exposed a 14 cm handoff jump in an intermediate pass. The updated pickup follows the real floor handle through the wrist pose and respects interruptions. Physical release, stakeout, evasive escape and story regressions have passed on source. Native 2K floor/wall materials and primary cast shadows have been reviewed against both earlier releases. The candidate still needs final character finishes, package QA, frame timings and public downloads.

## 2026-12-05 12:10 CST (Asia/Shanghai)
The first integrated checkpoint is b86ce91 on GitHub. Native encounter footage led to a tighter combat composition and a gentler shoulder shift while reaching. A studio comparison caught exposed scalp on an early hair pass and overly strong weave. Corrected the skin coverage, repaired the civilian sling and jacket zip, and fitted the standard fighter with a short crop. A separate pickup review caught a serious crouch defect after the visible weapon transfer was already within 0.1 mm. On the previous candidate, the right knee entered the floor by 25–31 cm. The fighter now steps closer; acceptance also measures both knees and the skinned soles during pickup.

## 2026-12-05 12:24 CST (Asia/Shanghai)

Froze the universal RC2 package after the crouch, handoff and garment fixes. The extracted ZIP passed strict signature verification and the embedded PCK matched the tested export byte for byte. Independent QA ran all nine combat routes on that PCK, including three successful boardings with active pursuers. The full recording was interrupted at a pause on its first attempt. Added a capture-only window flag to keep desktop input out of the recording and started a fresh run. [QA results and source-only story check](../TEST_REPORT.md)

## 2026-12-05 12:37 CST (Asia/Shanghai)

The Mac ZIP launched after extraction. Its movie completed the crossing at 182.57 s with two opponents still pursuing. The 60 FPS movement run kept the entire body in frame across 1,198 measured ticks. The standalone menu and four settings sliders fit both 960 × 540 and 1920 × 1080. Code, character finishes and the nine-route QA gate are on GitHub at 2a2a7fd. The initial final-package 1080p Performance profile missed a 16.67 ms p95 at 75% 3D scale. Additional presets and the lower-scale fallback are being measured. [Gameplay evidence](../TEST_REPORT.md#final-mac-recording-and-movement-comparison) · [Performance figures](../evidence/combat-refinement/performance.md)

## 2026-12-05 12:48 CST (Asia/Shanghai)

Measured the frozen game at native 720p Cinematic, native 1080p Cinematic and Performance, and scaled 1080p Performance. Default 720p averaged 45.0–62.6 FPS across four views. At native 1080p, Performance kept p99 at or below 33.11 ms across all four scenes. The 60%-scale late fight averaged 58.2 FPS. Added the fixed-camera Git comparison, gait traces, both release films' checksums, packaged screenshots and per-event timing to the test record. [Release evidence](../TEST_REPORT.md#final-mac-recording-and-movement-comparison) · [Benchmark conditions](../evidence/combat-refinement/performance.md)

## 2026-12-05 13:08 CST (Asia/Shanghai)

Archived the six character references, preserving their bytes under their actual WebP file type. Separate head, anatomy, and tailoring workstreams are fitting new source material to the protagonist's existing bind skeleton. The first scanned-head candidate had closed eyelids and mismatched texture landmarks, so a different base is being evaluated for sheet 04 and working expressions. RC2 is the public comparison build.

## 2026-12-05 13:13 CST (Asia/Shanghai)

Published v2.0.0-rc2 at commit `40f4ce7`. Downloaded all three public assets, 519,701,704 bytes in total. Each size and SHA-256 matched GitHub’s release receipt and the locally tested file. The existing story and combat tags are intact. [Play or watch RC2](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc2) · [Hashes and reproduction](../TEST_REPORT.md#mac-distribution)

## 2026-12-05 13:35 CST (Asia/Shanghai)

The public RC2 checksum verification completed for all three downloads. The new civilian now runs in a separate copy of Passage 14 with new Vitruvian anatomy and expressions, scanned Blender Studio hands, skin/fabric textures and fitted clothing. The first native camera views caught untextured white hair, hidden irises and visible sleeve ridges. Subsequent builds restored dark hair in Godot and the team is reviewing finer cards, the jaw and the shoulder in neutral, guard and movement poses. The skinned footwear test now includes every material surface. On the staged game it sampled 33,736 vertices on eight surfaces and passed both pickups, an outer reach and a camera orbit. Enemy references have been archived. [Protagonist sheets](../art_direction/protagonist/README.md) · [Enemy sheets](../art_direction/enemies/README.md)

## 2026-12-05 13:50 CST (Asia/Shanghai)

Promoted the replacement civilian from the staged crossing into the playable source. Daylight, movement and the opening combat recording caught and helped correct hair import, eyelid, shoulder and sleeve defects before promotion. The final native traversal kept the whole body in frame across 1,198 samples. Re-ran both pickup routes and the wall orbit against the promoted source. Three Sol High specialists are fitting the two existing enemy roles to their own skeletons using the newly supplied six sheets. [Evidence and remaining visual limits](../TEST_REPORT.md#replacement-protagonist-in-the-crossing)

## 2026-12-05 14:12 CST (Asia/Shanghai)

The protagonist checkpoint reached GitHub at `52ea03a`. Integrated both replacement opponents, photographed them in street daylight, and checked the opening fight in the existing crossing. The first Mixamo batch imported 33 role-specific actions per fighter. A native side view exposed a knife swing that fell 44 cm short despite a registered hit. The rig and gameplay specialists are correcting it and testing the other actions as sources arrive in the local project folder. [Cast evidence](../TEST_REPORT.md#replacement-opponent-cast)

## 2026-12-05 14:50 CST (Asia/Shanghai)

Built the complete crossing for Windows x86-64 and universal macOS with the owner's Remy as the playable civilian. Adapted all 73 supplied captures for the three cast roles, including lighter and heavier reactions, defeat and held equipment. The measured knife strike now intersects the opponent capsule. A full input replay reached the ferry on each packaged game data file. Recorded Remy in the exported opening with stereo game audio. [Release tests](../TEST_REPORT.md#remy-combat-release-rc3) · [Motion inventory](../evidence/cast-review/supplied-motions.tsv)

## 2026-12-05 14:59 CST (Asia/Shanghai)

Published both playable ZIPs and the opening film at tag v2.0.0-rc3, commit `3d5addf`. All three GitHub file sizes and SHA-256 receipts matched local artifacts. Verified the first and last 64 KiB of each public download. A native Windows runner extracted the actual public ZIP, started the game headlessly, and replayed the full crossing against the included PCK. The late M1 fight averaged 56.1 FPS at 720p Cinematic and 69.4 FPS at 1080p output with Performance lighting and 75% 3D scale. [Windows QA](https://github.com/MohiOnirban/underpass/actions/runs/47491575393) · [Release](https://github.com/MohiOnirban/underpass/releases/tag/v2.0.0-rc3)

## 2026-12-05 15:18 CST (Asia/Shanghai)

Implemented the requested 1:6 enemy-to-Remy health ratio and healing after each defeat. All ten source routes passed 1,127 checks. The signed Mac ZIP passed health and crossing on its frozen pack. Exported and checked the Windows ZIP. [RC4 test report](../TEST_REPORT.md#remy-health-balance-rc4)

## 2026-12-05 15:29 CST (Asia/Shanghai)

Both public ZIPs matched their GitHub SHA-256 receipts. The first and last 64 KiB of each public download matched the local archive. The Windows pack passed all 13 health checks in host Godot. The Windows runner launched the published EXE headlessly, then replayed the crossing against its packaged data using Windows Godot. The replay passed 293 checks. [Windows run](https://github.com/MohiOnirban/underpass/actions/runs/47494207957)
