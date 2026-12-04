# Rebuild the Passage 14 environment assets

Run from the repository root on macOS with Python 3 and `sips`. The Kuba rug additionally requires FFmpeg with the perspective filter. The tools directory is excluded from the game export.

```sh
python3 tools/environment/prepare_assets.py \
  --source /path/to/environment-originals \
  --output /path/to/regenerated-environment
```

The converter works offline. Add `--download` to fetch missing originals into the source directory from the pinned URLs. It verifies the SHA-256 of each original before conversion and rejects changed download bytes. Use repeated `--asset` arguments to rebuild individual outputs. For example, `--asset lantern --asset worn_tile_floor --asset kuba_rug` builds one prop, one PBR map set and the rug image. The `--sips` and `--ffmpeg` flags select specific binaries.

`sources.json` records the exact original filenames, download URLs and digests. `recipes.json` records prop-node selection, output dimensions and the rug crop. Asset rights and author credits are in [the environment asset inventory](../../world/environment_art/ASSETS.md).

The output contains `props/*.glb` and `materials/<asset>/*.jpg`. Compare it with [the shipped assets](../../world/environment_art/) before copying files into the project. Reuse the existing Godot `.import` files so that asset UIDs, mipmaps, normal-map compression, and the GLBs' Basis Universal import settings carry over.

The pipeline preserves the release JPEGs and embedded GLB textures when run with the same encoder versions. macOS `sips`, FFmpeg and Godot may encode or transcode differently across versions and platforms. This tool rebuilds the source resources. Godot produces its own imported texture and scene artifacts separately.
