# UNDERPASS — Combat quality gate

**Goal:** A complete small game that feels cinematic, responsive and believable in real interactive play. Perfection is an ambition, not a score the agent can certify itself. Keep the player in control. All measures below are proposed acceptance targets, not claims about the existing game.

## Scope and priority

- Existing Godot project and existing GitHub repository; no separate project.
- One underpass, one protagonist, two enemy silhouettes (standard and heavy), a small escalating series of encounters and a reachable exit. Start unarmed. Melee only: unarmed, knife, and optional blunt melee item. No full city exploration, multiplayer, firearms or creature systems in this milestone.
- Establish the visual and interactive standard in one representative encounter before propagating it. The combat edition can preserve the narrative work in Git without requiring old story tasks during combat.

## Acceptance checklist

| Area | What good looks like | Evidence to collect |
|---|---|---|
| Movement | Responsive acceleration/deceleration, readable direction changes, convincing walk/run and idle transitions, no obvious foot sliding | Real runtime recordings of traversal, stop/start and turns |
| Character art | Consistent human proportions, rigged bodies, recognizable clothing, realistic materials; no prominent unfinished placeholders | Close and wide runtime screenshots; asset/rig provenance |
| Camera | Wide follow camera with whole-body framing where space permits; smooth rotation and collision recovery, no clipping through geometry | Walk both stairs, corners, wall-adjacent fighting; capture transitions |
| Combat | Clear windup, active and recovery phases; responsive light/heavy actions, block, dodge, stamina and counter mechanics balanced for a short game | Input-to-action observations, repeat tests, actual encounter recording |
| Physics | Consistent collisions and hit registration, grounded characters, sensible prop movement, no tunneling at supported movement speeds, no interpenetration that breaks play | Test contact at different ranges, orientations, slopes and frame rates; log repro cases and fixes |
| Animation | Smooth blending, synchronized contact and hit reactions, natural handling and pickup transitions; characters do not visibly teleport during interactions | Frame-by-frame inspection of actual rendered clips |
| Enemy AI | Real enemies navigate down both stairs during scheduled encounters, pursue and react; readable threats, no permanent stalls or unavoidable pile-ons | Repeated runs including movement around obstacles and both entrances |
| Weapons | Dropped melee items are pickable, equip/unequip works, ownership and visuals agree, no duplicate or phantom items | End-to-end tests of defeat, drop, pickup, switch, put away, retry |
| Feedback | Readable health/stamina state, satisfying but restrained game impact effects and audio, clear arrival cues and damage reactions | Actual gameplay recording with audio; inspect HUD at multiple resolutions |
| Environment | Plausible tiled pedestrian crossing with two stairs, practical fixtures, damaged city glimpses, restrained reflections and detail; clear traversable space | Runtime screenshots from both ends, surface, close props and combat framing |
| Performance | Aim for sustained 60 FPS at 1920×1080 on the development machine if supported; expose quality/render-scale settings and retain stable 30 FPS fallback if necessary | Record hardware, renderer, resolution, quality, representative frame times and FPS; no invented measurements |
| Completion | New game, clear opening, escalation, both exits used for enemy arrivals, reachable escape, defeat/retry, no known blocking bugs | Multiple complete runs, deterministic regression tests, exported build if available |
| Replayability | Fair encounters, varied opponent behavior, no tedious waiting, fast retry | Human playtest observations; don't claim enjoyment verified by unit tests |

## Technical boundaries

Let Codex decide the implementation. Prefer native Godot systems and existing project contracts; use Blender for mesh/rig/animation import and processing. Profile before changing renderers or applying expensive effects. Preserve existing systems until replacement is tested. Keep simulation and animation in sync; separate authoritative gameplay hit resolution from cosmetic reactions. Use collision queries and measured tests rather than assuming physics is perfect. Prioritize readable lighting and camera motion; don't hide poor assets or unclear gameplay behind darkness, bloom, blur or camera shake.

## Completion report

Record implementation and evidence in the existing `process/` folder, link the test report, update `AGENTS.md` only as needed, and keep a concise `HANDOFF.md` with remaining problems, relevant paths, next actions and build location. Log actual tests, runtime screenshots and measured performance. Include licenses and a list of unverified areas. Do not silently overwrite unrelated progress, force-push or purchase assets. If a graphical runner, asset source, export template or human playtest is unavailable, report it and continue with verifiable work where possible.

Final human evaluation should score movement, character models, animation, hit feedback, AI, camera, combat engagement, performance, completion and replayability. Aim for 100/100 but never fabricate scores or evidence.
