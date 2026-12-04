"""Rebuild UNDERPASS character source assets from checked, offline inputs."""

import argparse
import json
import shutil
import sys
import tempfile
from hashlib import file_digest
from pathlib import Path


def verified_directory(path, expected_files):
    directory = path.expanduser().resolve()
    errors = []
    for relative_path, expected in expected_files.items():
        file = directory / relative_path
        if not file.is_file():
            errors.append(f"Missing pinned input: {file}")
            continue
        with file.open("rb") as stream:
            actual = file_digest(stream, "sha256").hexdigest()
        if actual != expected:
            errors.append(f"SHA-256 mismatch for {file}. Expected {expected}, got {actual}.")
    if errors:
        raise ValueError("\n".join(errors))
    return directory


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--charactercreator-dir", type=Path, required=True, help="Pinned CharacterCreator output directory")
    parser.add_argument("--makehuman-dir", type=Path, required=True, help="Extracted MakeHuman asset pack containing skins/")
    parser.add_argument("--output-dir", type=Path, required=True, help="Directory for finished GLB files")
    parser.add_argument("--ffmpeg", default="ffmpeg", help="FFmpeg executable or its path")
    parser.add_argument("--actor", choices=("mara", "ivo", "intruder", "shade"), action="append", help="Limit the build to one or more actors")
    args = parser.parse_args(argv)

    location = Path(__file__).resolve().parent
    output = args.output_dir.expanduser().resolve()
    inputs = json.loads((location / "inputs.json").read_text())
    source = verified_directory(args.charactercreator_dir, inputs["charactercreator"]["files"])
    makehuman = verified_directory(args.makehuman_dir, inputs["makehuman"]["files"])
    if output.is_relative_to(source) or output.is_relative_to(makehuman):
        parser.error("Choose an output directory outside either source directory.")
    actors = args.actor or ["mara", "ivo", "intruder", "shade"]
    weathered_companions = {"mara", "ivo"}
    ffmpeg = shutil.which(args.ffmpeg)
    if not ffmpeg and weathered_companions.intersection(actors):
        parser.error("FFmpeg is required to bake the Mara and Ivo materials. Use --ffmpeg to select it.")

    # Blender executes this file directly. Keep imports local and avoid bytecode files in the project.
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(location))
    from assemble import assemble_character
    from glb import compact_images, read_glb, verify_structure, write_glb
    from portrait import grade_portrait
    from wardrobe import weather_garment

    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output, prefix=".character-build-") as staging:
        staging = Path(staging)
        for actor in dict.fromkeys(actors):
            destination = staging / f"{actor}.glb"
            assemble_character(actor, source, makehuman, destination)
            if actor in weathered_companions:
                original, source_buffer = read_glb(destination)
                document, texture_buffer = read_glb(destination)
                weather_garment(actor, document, texture_buffer, ffmpeg=ffmpeg)
                grade_portrait(actor, document, texture_buffer, ffmpeg=ffmpeg)
                packed = compact_images(document, texture_buffer, ffmpeg=ffmpeg)
                verify_structure(original, source_buffer, document, packed)
                write_glb(destination, document, packed)
        for actor in dict.fromkeys(actors):
            target = output / f"{actor}.glb"
            (staging / target.name).replace(target)
            print(f"Built {target} ({target.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:])
