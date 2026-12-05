# Combat refinement performance on Apple M1

Measured 2026-12-05 CST (Asia/Shanghai) on the Apple M1 development Mac with 16 GB of unified memory, macOS 27.2.1 and Godot 4.7.2 Forward+ on Metal. The benchmark confirms each output by reading back the rendered viewport. Performance disables MSAA, screen-space ambient occlusion, glow and selected shadows. At 75% scale, 1920 × 1080 output uses a 1440 × 810 3D render.

## Packaged v2.0.0-rc2

The embedded `UNDERPASS.pck` SHA-256 is `04da5d1d647ce18d660547310cad58319d4d835c0822feb36741164b8e508a5d`. Each result gives average FPS / p95 frame time in milliseconds. [Packaged frame times](performance.csv)

| Output and mode | Street approach | Two opponents | Three opponents | Late arena |
|---|---:|---:|---:|---:|
| 1080p Performance, 75% · initial run | 55.3 / 31.54 | 47.7 / 24.10 | 49.6 / 22.53 | 47.9 / 24.53 |
| 1080p Performance, native | 54.2 / 23.02 | 45.0 / 28.09 | 48.8 / 23.09 | 43.9 / 29.02 |
| 1080p Cinematic, native | 39.4 / 28.45 | 35.4 / 31.12 | 35.0 / 31.32 | 33.1 / 32.91 |
| 720p Cinematic, native (default) | 62.6 / 19.13 | 53.7 / 24.86 | 53.7 / 23.34 | 45.0 / 28.24 |
| 1080p Performance, 60% | 94.2 / 13.51 | 79.0 / 18.40 | 68.8 / 21.57 | 58.2 / 21.89 |
| 1080p Performance, 50% | 90.4 / 14.31 | 79.5 / 17.11 | 83.1 / 17.42 | 56.7 / 25.81 |

The 1080p Performance 75% run missed the 16.67 ms budget at p95 in all four scenes. Native 1080p Performance stayed within the 33.33 ms budget for a 30 FPS cap at p99 in every sample, reaching 33.11 ms in the late arena. At 50% Performance scale, the highest p99 across the samples was 30.17 ms. Under 1080p Cinematic, late p99 reached 35.13 ms. At 60% Performance scale, late p99 was 26.14 ms and the three-opponent sample reached 37.02 ms. These uncapped samples support 1080p Performance at native scale with the 30 FPS limit as a quality-preserving starting point. They do not establish sustained 60 FPS on the packaged build.

The initial 75% run finished before the observed iOS Simulator test started. The subsequent profiles ran while other development processes were active. Initial native and 720p attempts stopped advancing before their first samples and were ended by a watchdog. Later runs completed in a real native window with a temporary display-awake assertion and explicit benchmark-window focus. The change in host conditions limits comparisons among profiles and with the earlier source runs.

## Development source at 11:54 CST

Each result is average FPS / 95th-percentile frame time in milliseconds. [Frame-time percentiles and workload counts](performance.csv)

| 1080p output | Street approach | Two opponents | Three opponents | Late arena |
|---|---:|---:|---:|---:|
| Performance, 75% | 111.9 / 9.63 | 70.6 / 13.90 | 65.1 / 21.97 | 62.9 / 22.66 |
| Performance, native | 59.6 / 20.20 | 54.1 / 21.58 | 53.9 / 21.07 | 47.3 / 27.02 |

Performance at 75% averaged at least 60 FPS in each view. The three-opponent and late arena samples exceeded the 16.67 ms budget at p95. The two-opponent sample had a 144.90 ms p99 in this run. Native Performance peaked at a 28.55 ms p99 across the four views, inside the 33.33 ms budget for a 30 FPS cap.

The late arena retained all eight corpses and eight floor items, with three living opponents visible and four combat contacts in each sample. The 75% late arena submitted a median 2,545 draws and 1.80 million rendered primitives. Native samples include different per-frame draw counts in the live arena, where camera movement and occlusion affect visibility. The street submitted a matching 1,419 draws and 1.25 million primitives at both scales. Godot reported no usable GPU timestamps on this Metal run, so individual effects remain unmeasured. The [published RC1 pack measurements](../combat/performance.md) remain available for release context. The camera, lighting, shaders and character rigs changed between that pack and this development run.

## Directional shadow test at 11:59 CST

On a later source snapshot, one process staged the 1080p Performance 75% late arena four times in order. The trial moved 269 roof-shaded character meshes to a render layer excluded from the directional sun's shadow casters. The sun's lighting mask and the local shadowed lamps were unchanged.

| Sample | Average FPS | p95 frame time | p99 frame time | Median draws | Median primitives |
|---|---:|---:|---:|---:|---:|
| Baseline 1 | 92.9 | 11.54 ms | 11.84 ms | 2,159 | 1,460,344 |
| Masked 1 | 91.7 | 11.79 ms | 12.12 ms | 1,875 | 1,231,252 |
| Masked 2 | 95.7 | 10.83 ms | 11.18 ms | 1,876 | 1,231,180 |
| Baseline 2 | 95.0 | 10.87 ms | 11.24 ms | 2,160 | 1,460,344 |

The trial reduced submitted draws by about 13% and primitives by about 16%. Its frame times overlapped the baseline runs. Physics took 2.01–2.89 ms at p95 across all four samples. A frozen gameplay view rendered before and after the mask produced byte-identical 1920 × 1080 PNGs. The release keeps the original shadow caster masks because the timing difference fell within the variation across runs. The 11:54 and 11:59 source runs used different snapshots and staging sequences, so their FPS difference does not isolate a single change. [All trial samples](performance.csv)

## Reproduce

Run the benchmark sequentially in a graphical Mac session with the matching Godot executable. Each profile uses a fresh isolated `UNDERPASS_DATA_DIR`. The harness plays the shipping combat scene with real game input after staging each workload, turns off VSync and the frame cap, warms each view for at least 1.8 seconds and measures at least four seconds and 120 frames. The app path prints the embedded PCK's SHA-256.

```sh
sh tools/combat_benchmark.sh source /tmp/underpass-rc2-source performance-1080p
sh tools/combat_benchmark.sh /path/to/UNDERPASS.app /tmp/underpass-rc2-pack performance-1080p
sh tools/combat_benchmark.sh /path/to/UNDERPASS.app /tmp/underpass-rc2-pack high-100
sh tools/combat_benchmark.sh /path/to/UNDERPASS.app /tmp/underpass-rc2-pack high-720
sh tools/combat_benchmark.sh /path/to/UNDERPASS.app /tmp/underpass-rc2-pack low-60
sh tools/combat_benchmark.sh /path/to/UNDERPASS.app /tmp/underpass-rc2-pack low-50
```

Samples represent short runs after warm-up on the development Mac. Cold loads, long-session thermals and other hardware remain unmeasured. Godot emitted the known reflection-probe texture warning on shutdown and exited successfully. [Warning reproduction](../../TEST_REPORT.md#reflection-probe-shutdown-warning)
