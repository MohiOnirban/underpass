# Combat rendering on Apple M1

Measured 2026-12-05 CST (Asia/Shanghai) on an Apple M1 MacBook Pro with 16 GB of unified memory, macOS 27.2.1 and Godot 4.7.2 using Forward+ on Metal. The benchmark confirmed a 1920 × 1080 viewport by reading back the rendered image before timing. High uses 2× MSAA. Low turns off MSAA, screen-space ambient occlusion, glow and selected light shadows. A 75% 3D scale shades at 1440 × 810 and keeps the 1920 × 1080 output.

## Packaged v2.0.0-rc1

The final `UNDERPASS.pck` SHA-256 is `3283711aec094ee2170b9ae3ff6e0cf0951f3f05b84c9e2a229b930b794b2fca`. Each cell gives average FPS / 95th-percentile frame time in milliseconds. [All frame-time percentiles and workload counts](performance.csv)

| Output, quality and 3D scale | Street approach | Two opponents | Three opponents | Late arena |
|---|---:|---:|---:|---:|
| 1080p, High, 100% | 40.9 / 28.94 | 37.4 / 31.02 | 36.7 / 32.13 | 33.4 / 34.80 |
| 1080p, Low, 100% | 56.5 / 18.66 | 50.0 / 21.29 | 47.5 / 25.93 | 45.3 / 27.28 |
| 1080p, High, 75% | 54.7 / 19.21 | 51.4 / 20.41 | 49.8 / 21.35 | 45.8 / 26.30 |
| 1080p, Low, 75% | 74.9 / 14.83 | 68.4 / 15.83 | 67.0 / 16.38 | 64.9 / 16.33 |
| 720p, High, 100% (default) | 58.8 / 20.80 | 57.7 / 19.12 | 58.3 / 21.28 | 51.4 / 24.58 |

1080p Low at 75% met the 16.67 ms budget at p95 in these samples. The late sample’s p99 was 19.70 ms. At native 1080p, Low’s slowest sample had a 28.41 ms p99, leaving headroom for the 30 FPS setting. Default 720p High averaged 51–59 FPS with p99 of 21.53–25.91 ms. The samples ran uncapped.

The final pack’s opaque occluders were active. High’s late-arena median fell from 4,124 to 2,498 submitted draws and from 2.39 million to 1.37 million rendered primitives relative to the earlier source run. High at native 1080p averaged 33.4 FPS in that packaged view. Reducing only the render scale raised it to 45.8 FPS with effectively unchanged draw counts, which indicates a substantial cost from work that scales with pixel count. Godot provided no usable GPU timestamp readings on this Metal run, so the measurements do not isolate individual effects.

## Development runs

Each result is average FPS / 95th-percentile frame time in milliseconds. The same run records the median, p99, draw calls and active fighter counts in [the data](performance.csv).

| Quality and 3D scale | Street approach | Two opponents | Three opponents | Late arena |
|---|---:|---:|---:|---:|
| High, 100% | 41.1 / 25.38 | 37.7 / 31.57 | 37.1 / 31.74 | 34.1 / 34.34 |
| Low, 100% | 57.0 / 19.10 | 50.2 / 20.74 | 49.9 / 21.36 | 48.0 / 25.34 |
| High, 75% | 54.7 / 19.13 | 51.6 / 20.59 | 50.7 / 21.54 | 43.9 / 28.55 |
| Low, 75% | 73.6 / 15.10 | 68.1 / 15.73 | 67.8 / 15.87 | 63.0 / 20.62 |

The Low 75% run started after the opaque occluders were added. The other development runs started before they were added. Low at native resolution had frame-time headroom for a 30 FPS cap in all four samples. Low at 75% averaged more than 60 FPS in the late arena, with p95 and p99 above the 16.67 ms budget for sustained 60 FPS.

High at native resolution submitted a median 1,949 draws and 1.74 million rendered primitives in the early three-opponent arena. Adding eight fallen fighters and eight drops raised those counts to 4,124 draws and 2.39 million primitives. Render submission measured 1.4–2.4 ms median on High at native resolution.

## Reproduce

From the source checkout, stop other renderers and use the matching Godot executable with a graphical Mac session.

```sh
sh tools/combat_benchmark.sh source /tmp/underpass-source-results
sh tools/combat_benchmark.sh /path/to/UNDERPASS.app /tmp/underpass-pack-results
sh tools/combat_benchmark.sh /path/to/UNDERPASS.app /tmp/underpass-pack-results high-720
```

The script runs each quality and scale in a fresh temporary profile, loading the configured `core/combat.tscn` from source or the app’s embedded PCK. It disables VSync and the frame cap. It warms each view for at least 1.8 seconds, then records at least four seconds and 120 frames. Frame times use wall-clock intervals between rendered frames. The log also records the display backing scale, submitted primitives, draw calls and gameplay contacts. The packed path prints the PCK SHA-256.

The harness uses the real third-person camera and game input. It plays part of the opening approach and stages two- and three-opponent fights. For the late sample it stages wave five with three opponents, eight corpses and the weapon drops. The benchmark increases health in the staged fights so the sampling window can contain repeated combat without ending the run. It checks visible opponent counts and combat contacts. Complete physical traversal and normal balance are covered by the combat routes in [the test report](../../TEST_REPORT.md).

These short windows measure steady gameplay after warm-up on one Mac. Cold loads, extended-session thermals, high-refresh displays and other hardware require separate measurements. Godot emitted the known Metal reflection-probe texture warning on shutdown, with successful exits. [Diagnostic](../../TEST_REPORT.md#reflection-probe-shutdown-warning)
