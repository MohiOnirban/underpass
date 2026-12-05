# Combat audio source record

All WAV files in this directory are original UNDERPASS assets by the project contributors, generated for the combat edition and distributed with the game under its project terms. There are no third-party recordings, sample libraries, trained-model outputs, or required attributions.

| Files | Original source |
| --- | --- |
| `step_*`, `sprint_*`, `down_*` | Layered heel and sole transients, grit and garment friction, with baked tile reflections. |
| `step_stair_*`, `sprint_stair_*`, `*_deck_*`, `*_street_*` | Eighteen surface-specific takes. Metal stair nosings ring briefly, the boarding deck resonates lower, and open pavement has a dry return. |
| `windup_*`, `guard_*`, `dodge_*`, `evade_*`, `tired_*` | Filtered-noise clothing, skids and breath, reinforced by short floor contact where needed. |
| `swing_*`, `hit_*`, `block_*`, `parry_*`, `counter_*`, `guard_break_*` | Independent envelopes and spectral layers for hands, knife and baton, with tuned material resonance and short reflections. |
| `equip_*`, `pickup_*`, `drop_*`, `arrival_*`, `gate_*` | Modal metal and floor transients, handling cloth, contact sequences and rail, motor and latch layers. |
| `city.wav`, `tiled_air.wav`, `drip_*`, `vehicle_*`, `ferry_*` | Continuous band-limited room and street beds, drain droplets, a passing road vehicle and a layered distant ferry horn. |

Run `python3 tools/combat_foley.py` from the repository to regenerate the 32 kHz, 16-bit PCM sources with Python's standard library. The beds are stitched as continuous circular noise textures. The room bed is stereo. The street bed and spot sounds are mono for Godot's 3D panning. [Generation source](../../tools/combat_foley.py)
