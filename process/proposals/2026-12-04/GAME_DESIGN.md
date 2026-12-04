# UNDERPASS

*The world above is at war. Below, life goes on.*

A compact, story-driven first-person survival-horror game. One traversable pedestrian underpass in the fictional city of Orrel changes from refuge to home to the last route out. The player learns the place by sharing it with two people, then uses that familiarity under pressure. The story begins with an attempt to save oneself and ends with a decision about whether to risk returning for another person.

## Experience and scope

- Single-player, offline, first-person 3D.
- Target approximately 20–30 minutes for a first complete playthrough, with optional time in the shelter. This is a design target, not a requirement to pad the game or a verified runtime.
- Seven connected chapters, two companions (Mara and Ivo), one supernatural creature, one compact human incursion and two successful ending variants.
- One environment: Passage 14, its two immediate stair mouths, central walkway, inhabited shelter and maintenance wing. No playable ferry, expanded city, connected underpasses or additional maps in this release.
- Godot 4 and GDScript; retain the existing scene, node, signal and runtime architecture. No external services, additional AI APIs, multiplayer or new engine/framework.

The three pillars are **survive, live together, escape**. The core experience is the transition between safety and danger, not the size of the map, number of enemies or volume of content.

## Narrative and interaction design

The radio's question about the number of people in the party, the shared biscuits, recurring knocks, the injured ankle and useful household objects create a connected narrative. Read `STORY.md` and `CHARACTERS.md` as the revised creative canon.

Keep the story mostly linear at the chapter level but give players freedom within each location and encounter. Avoid a long series of highlighted objects that must be interacted with in a predetermined order. Objectives should state an understandable goal, while environmental cues, conversation and usable objects help the player decide how to accomplish it.

| Chapter | Dominant experience | Pacing |
| --- | --- | --- |
| 1. The Arrival | Escape, orientation and immediate safety | Urgent, brief |
| 2. The Strangers | Suspicion, meeting and sharing food | Slower, human |
| 3. A Temporary Home | Conversation, free exploration, recreation and preparation | Untimed, player-controlled |
| 4. Something in the Darkness | Investigation and learning the creature's rule | Suspense, short encounter |
| 5. The Discovery | Human incursion and discovery of the sealing order | Brief, tense |
| 6. Trapped | Cooperation, light and opening the exit | Timed, focused |
| 7. The Escape | Rescue or departure, then emotional resolution | Urgent choice followed by quiet |

Do not interrupt every peaceful scene with danger. A genuinely safe interval makes later damage and loss meaningful. The countdown belongs to the sealing sequence and its consequences, not to the entire game.

## The shelter and companionship

The evening has no deadline. Preserve the existing free-order home beat: the player can listen, rest with Mara, hear Ivo's story, share food, play the board game, revisit stations, prepare supplies or take the watch. Two distinct meaningful social connections unlock the option to advance; the player chooses when to leave the evening. The football does not count toward this gate.

Prioritize simple, complete interactions:

| Activity | Design requirement |
| --- | --- |
| Shared food and conversations | Core. Distinct dialogue and gestures reveal personality. |
| Board game | Preserve the existing playable noughts and crosses (tic-tac-toe). A second game such as chess is optional only after the complete story works and must not delay completion. |
| Old football | Strictly optional, casual environmental interaction. A gentle kick or short return is sufficient. No football match, scores, sports arena, mandatory juggling mechanic or cricket. |
| Exploration and preparations | Optional locker, pantry, radio and crate visits provide meaningful discoveries or practical benefits. |
| Taking the watch | Player-chosen transition after the required connections. |

Keep activities in the context of living with other people. Avoid a visible friendship meter, grinding, compulsory mini-games and repetitive interaction rewards. Give companions a small number of independent routines and reactions using the existing actor system.

## Survival and horror

Keep inventory and health readable. Food, spare cells, dressings, limited ammunition and existing objects are sufficient. Preserve the current practical payoffs: a spare food tin helps Ivo during the lift, arranged supplies give a time benefit and dressing, and spare power supports visibility. Balance these through playtests rather than adding complex survival simulation.

The creature is attracted to the aftermath of death and hides in the maintenance wing. The maintenance encounter teaches the player that sustained direct light repels it. It repeats knocks and short familiar human sounds. Later, the player must distinguish the source of a false call from the real trapped companion using light and visible cues.

Implement suspense primarily through spatial audio, brief repeated cues, light changes and environmental storytelling. If voiced fragments are unavailable, use coherent sound and subtitle presentation with no misleading claim of full voice acting. Imitation is a scripted feature, not a voice-cloning or LLM system. Do not falsify objective markers or accessibility cues to trick the player. Provide fair visual and auditory information, including subtitles where supported. Do not require graphic corpses, multiple creature types, stealth AI overhauls or an elaborate monster origin sequence.

## Human threat and escape

The human incursion is a short civilian survival encounter, not a military campaign. Preserve the existing options for using cover and defending the shelter. The sealing order combines containment of the creatures with enforcement of the ferry cordon; the intruders proceed even when they know civilians remain inside.

The escape reuses existing stations and resources: timber, maintenance work light, brace, winch, north landing and exit. Mara operates and holds the gate; Ivo is trapped when the lifting gear shifts. The player has a clearly communicated opportunity to return with light and timber.

Preparations should help but never make a successful rescue possible only through a hidden earlier requirement. Keep the flashlight recoverable. The countdown must communicate urgency, be consistent with the existing pause/dialogue behavior and not punish a player for reading mandatory dialogue. If the design requires a short final rescue window, use the existing timing system or a minimal compatible extension, with clear feedback. A failed attempt must recover cleanly at a checkpoint.

The player can escape with all three survivors (together) or deliberately leave with Mara (apart). Explicitly confirm the consequence of the latter choice. Both use the same north exit and answer the recurring radio question. No morality labels, hidden scoring or third narrative branch is required.

## Environment, visuals and sound

The underpass should look like an ordinary municipal pedestrian crossing repurposed by civilians. Preserve recognizable stairs, old advertisements, public signage, tile, concrete, the pantry and maintenance fixtures. Make the same environment feel different over time through bedding, lamps, cups, displaced supplies, damage and changes in sound and lighting.

Use a coherent stylized-realistic indie direction appropriate to the current renderer and hardware. Prioritize human-scale proportions, navigation, readable objects, contrast between warm communal light and dark maintenance space, and clear silhouettes for Mara and Ivo. Do not expand scope to achieve photorealism.

Sound is a core storytelling mechanic: distant war ambience, footsteps, electrical hum, machinery, radio, human conversation and the recurring three knocks. Reuse existing original synthesized cues or properly licensed assets. Keep an accurate asset license manifest. No new paid assets or online dependencies are required.

## Implementation continuity

This is a revision to the existing game design, not authorization to restart the project. Preserve working systems, controls, save/checkpoint behavior, menus and the existing chapter progression. Use `ARCHITECTURE.md` as the technical contract; coordinate minimal changes if narrative implementation needs new events or state. The documented runtime already includes `Run`, free-order home connections, the board interaction, ball physics, lighting, dialogue, cooperative handwork panels, countdown and two ending states. Verify the actual code before assuming any of these work as described.

The priority is a coherent finished game. Improve writing, pacing, environmental clues, companion reactions and the creature's imitation with existing tools wherever possible. Do not add feature systems just because they appear in the long-term vision. Preserve the process folder and update its plan, progress, decisions and handoff alongside tested changes.

## Release acceptance

- The player can launch the game and complete all seven chapters in order.
- Chapter 3 remains untimed and free-order, with the watch available after two distinct meaningful social interactions; football is never required.
- The creature's attraction to the dead, its repeated sounds and its light response are understandable through gameplay and environmental evidence.
- The sealing motivation is coherent with the radio, the human incursion and the final escape.
- Both successful endings are reachable through normal gameplay and the apart ending requires explicit confirmation.
- The rescue is understandable and achievable without hidden mandatory preparations; optional preparation makes a measurable difference.
- Controls, interactions, collision, timers, checkpoints and restart paths do not introduce progression blockers.
- The game retains readable HUD, subtitles or equivalent sound cues, consistent visual and audio direction, and accurate asset credits.
- Regression tests cover the revised chapter transitions, optional activities, resource payoffs, encounter rules, countdown and both endings. Document actual results and any unverified manual tests.

Human playtesting is still necessary to judge whether the quiet scenes feel natural, the horror builds effectively and the final decision is emotionally meaningful. Do not claim narrative or gameplay quality is verified solely because automated tests pass.
