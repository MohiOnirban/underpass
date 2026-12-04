"""Build the combat cast with the pinned Passage 14 source rig and fitted garments."""
import argparse
import json
from pathlib import Path
import shutil
import sys
import tempfile

sys.dont_write_bytecode = True
WORKFLOW = Path(__file__).resolve().parent
sys.path.insert(0, str(WORKFLOW))

import assemble
from build import verified_directory
from combat_motion import author
from combat_wardrobe import dress
from glb import compact_images, read_glb, verify_structure, write_glb
from portrait import iris_map, skin_maps
from wardrobe import weather_garment

SHIRT_INPUT = {'clothing_tshirt.glb': 'f77eaea89354ad57bcce48a877bec314e82d71de84700810e7c8290b20886063'}
JACKET_GRADE = {
    'civilian': [0.36, 0.31, 0.27, 1.0],
    'standard': [0.59, 0.48, 0.33, 1.0],
    'heavy': [0.45, 0.37, 0.29, 1.0],
}

STYLES = {
    'civilian': {
        'height': 1.77,
        'skin': 'young_caucasian_male',
        'skin_tint': (0.89, 0.82, 0.77),
        'morph': {
            'gender_male': 1, 'weight_min': 0.12, 'corr_gender_male__weight_min': 0.12,
            'muscle_max': 0.19, 'corr_gender_male__muscle_max': 0.19,
            'face_jaw_width_incr': 0.21, 'face_nose_width_incr': 0.13,
            'face_eye_size_decr': 0.10, 'face_mouth_width_incr': 0.13,
        },
        'assets': [
            ('clothing_tshirt', (0.23, 0.21, 0.195)),
            ('clothing_jacket', (0.32, 0.35, 0.37)),
            ('clothing_jeans', (0.23, 0.28, 0.153)),
            ('clothing_boots', (0.30, 0.25, 0.20)),
            ('hair_short04', (0.041, 0.034, 0.027)),
        ],
    },
    'standard': {
        'height': 1.79,
        'skin': 'middleage_caucasian_male',
        'skin_tint': (0.78, 0.68, 0.61),
        'morph': {
            'gender_male': 1, 'age_old': 0.16, 'corr_gender_male__age_old': 0.16,
            'weight_min': 0.12, 'muscle_max': 0.31, 'corr_gender_male__muscle_max': 0.31,
            'face_jaw_width_incr': 0.37, 'face_nose_length_incr': 0.36,
            'face_nose_width_incr': 0.33, 'face_eye_size_decr': 0.14,
            'face_forehead_incr': 0.25, 'face_mouth_width_decr': 0.11,
        },
        'assets': [
            ('clothing_tshirt', (0.24, 0.195, 0.15)),
            ('clothing_jacket', (0.49, 0.46, 0.33)),
            ('clothing_jeans', (0.28, 0.23, 0.15)),
            ('clothing_boots', (0.29, 0.26, 0.20)),
            ('hair_short02', (0.045, 0.037, 0.030)),
        ],
    },
    'heavy': {
        'height': 1.91,
        'skin': 'middleage_caucasian_male',
        'skin_tint': (0.76, 0.63, 0.58),
        'morph': {
            'gender_male': 1, 'age_old': 0.31, 'corr_gender_male__age_old': 0.31,
            'weight_max': 0.52, 'corr_gender_male__weight_max': 0.52,
            'muscle_max': 0.65, 'corr_gender_male__muscle_max': 0.65,
            'face_jaw_width_incr': 0.60, 'face_chin_width_incr': 0.40,
            'face_nose_width_incr': 0.52, 'face_nose_length_decr': 0.20,
            'face_eye_size_decr': 0.22, 'face_mouth_width_incr': 0.22,
        },
        'assets': [
            ('clothing_tshirt', (0.21, 0.19, 0.165)),
            ('clothing_jacket', (0.36, 0.35, 0.30)),
            ('clothing_jeans', (0.25, 0.24, 0.16)),
            ('clothing_boots', (0.25, 0.24, 0.21)),
            ('hair_short04', (0.035, 0.031, 0.025)),
        ],
    },
}


def combat_assembly():
    def omit_story_prop(*unused):
        return

    def keep_hair(mesh, predicate):
        if not mesh.name.startswith('Hair_'):
            prune(mesh, predicate)

    prune = assemble.remove_faces
    assemble.STYLES = STYLES
    assemble.add_tool = omit_story_prop
    assemble.add_cuff = omit_story_prop
    assemble.hat = dress
    assemble.add_identity_details = omit_story_prop
    assemble.remove_faces = keep_hair
    assemble.poses = author


def enhance_maps(role, destination, ffmpeg):
    orig, original = read_glb(destination)
    doc, buf = read_glb(destination)
    materials = {m['name']: m for m in doc['materials']}
    materials['Skin']['pbrMetallicRoughness']['baseColorFactor'] = [*STYLES[role]['skin_tint'], 1.0]
    skin_maps(role, doc, buf, materials['Skin'], ffmpeg=ffmpeg)
    iris_map(role, doc, buf, materials, ffmpeg=ffmpeg)
    materials['Eyebrow']['alphaCutoff'] = 0.20
    materials['Eyelash']['alphaCutoff'] = 0.22
    weather_garment(role, doc, buf, ffmpeg=ffmpeg)
    materials['Cloth_jacket']['pbrMetallicRoughness']['baseColorFactor'] = JACKET_GRADE[role]
    compact = compact_images(doc, buf, ffmpeg=ffmpeg)
    verify_structure(orig, original, doc, compact)
    write_glb(destination, doc, compact)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--charactercreator-dir', required=True, type=Path)
    parser.add_argument('--makehuman-dir', required=True, type=Path)
    parser.add_argument('--output-dir', required=True, type=Path)
    parser.add_argument('--ffmpeg', default='ffmpeg')
    parser.add_argument('--role', choices=tuple(STYLES), action='append')
    arguments = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    hashes = json.loads((WORKFLOW / 'inputs.json').read_text())
    source = verified_directory(arguments.charactercreator_dir, hashes['charactercreator']['files'] | SHIRT_INPUT)
    makehuman = verified_directory(arguments.makehuman_dir, hashes['makehuman']['files'])
    ffmpeg = shutil.which(arguments.ffmpeg)
    if ffmpeg is None:
        parser.error('FFmpeg is required to build embedded material textures.')
    output = arguments.output_dir.expanduser().resolve()
    if output.is_relative_to(source) or output.is_relative_to(makehuman):
        parser.error('Choose a separate output directory.')
    output.mkdir(parents=True, exist_ok=True)
    combat_assembly()
    with tempfile.TemporaryDirectory(dir=output, prefix='.combat-build-') as temp:
        for role in dict.fromkeys(arguments.role or STYLES):
            destination = Path(temp) / f'{role}.glb'
            assemble.assemble_character(role, source, makehuman, destination)
            enhance_maps(role, destination, ffmpeg)
            target = output / destination.name
            destination.replace(target)
            print(f'Built {target} ({target.stat().st_size:,} bytes)')


if __name__ == '__main__':
    main()
