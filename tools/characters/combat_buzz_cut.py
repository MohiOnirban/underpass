"""Fit the standard fighter's buzz cut to the pinned MakeHuman CC0 scalp."""

import argparse
from pathlib import Path
import sys

import numpy as np

sys.dont_write_bytecode = True
from combat_surface_pass import height_normal, image_from, pack, pixels, replace_image, unit
from glb import accessor, buffer_view_indices, material_map_paths, read_glb, view_bytes, write_glb
from image_math import gaussian, mix, smooth
from wardrobe import raster_rest


def coverage(x, y, z):
    """Rest-space hairline with temple recession, softened nape, and ears clear."""
    side = np.abs(x)
    front = smooth(0.063, 0.143, z)
    rear = smooth(0.052, -0.035, z)
    temple = gaussian((side - 0.049 - 0.0017 * np.sign(x)) / 0.021)
    crown_line = 1.723 + 0.017 * temple + 0.003 * np.sin(34 * x)
    ear_line = 1.655 + 0.028 * gaussian((z - 0.026) / 0.052)
    hairline = ear_line * (1 - front) + crown_line * front - 0.048 * rear
    hairline += 0.0014 * np.sin(209 * x + 67 * z) + 0.0008 * np.sin(809 * x - 310 * z)
    fade = smooth(-0.007, 0.012, y - hairline)
    density = smooth(-0.002, 0.047, y - hairline)
    return fade, density


def tone_scalp(doc, buffer, updates, scalp):
    skin = doc['materials'][scalp['material']]
    color_ref = skin['pbrMetallicRoughness']['baseColorTexture']
    normal_ref = skin['normalTexture']
    color = pixels(image_from(doc, buffer, color_ref), 'RGB')
    old_normal = pixels(image_from(doc, buffer, normal_ref), 'RGB')
    rest, valid = raster_rest(doc, buffer, scalp)
    x, y, z = np.moveaxis(rest[..., :3], -1, 0)
    fade, density = coverage(x, y, z)
    grizzle = np.sin(54 * x + 50 * z) * np.sin(44 * y + 39 * z + 0.7)
    specks = np.sin(2298 * x + 657 * y) * np.cos(1755 * z - 802 * x + 360 * y)
    seed = np.random.default_rng(2719).random(x.shape, dtype=np.float32)
    grain = 0.58 * specks + 0.42 * (2 * seed - 1)
    roots = np.array((0.208, 0.183, 0.163), dtype=np.float32)
    roots = roots * (1 + 0.38 * grain + 0.13 * grizzle)[..., None]
    strength = (0.43 + 0.42 * density + 0.07 * grain) * fade * valid
    replace_image(doc, updates, color_ref, mix(color, roots, strength))
    depth = (0.0105 * grain + 0.008 * grizzle) * fade * (0.6 + 0.4 * density) * valid
    normal = height_normal(depth, 10, old_normal)
    replace_image(doc, updates, normal_ref, mix(old_normal, normal, fade * valid))


def stubble(doc, buffer, scalp):
    source = scalp['attributes']
    positions = accessor(doc, buffer, source['POSITION'])
    normals = accessor(doc, buffer, source['NORMAL'])
    joints = accessor(doc, buffer, source['JOINTS_0'])
    weights = accessor(doc, buffer, source['WEIGHTS_0'])
    faces = accessor(doc, buffer, scalp['indices']).reshape(-1, 3)
    faces = faces[np.max(positions[faces, 1], axis=1) > 1.606]
    triangles = positions[faces]
    area = np.linalg.norm(np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0]), axis=1)
    random = np.random.default_rng(169)
    face_index = random.choice(len(faces), 6200, p=area / area.sum())
    first, second = random.random((2, len(face_index)))
    root = np.sqrt(first)
    barycentric = np.stack((1 - root, root * (1 - second), root * second), axis=1)
    face = faces[face_index]
    location = np.sum(positions[face] * barycentric[..., None], axis=1)
    fade, density = coverage(*location.T)
    keep = random.random(len(face)) < (0.15 + 0.85 * density) * fade
    face, barycentric, location, density = (value[keep] for value in (face, barycentric, location, density))
    normal = unit(np.sum(normals[face] * barycentric[..., None], axis=1))
    strand_count = len(location)
    flow = np.array((0.15, -0.30, -0.60)) + random.uniform(-0.8, 0.8, size=(strand_count, 3))
    flow = unit(flow - normal * np.sum(flow * normal, axis=1)[:, None])
    width = random.uniform(0.00013, 0.00032, strand_count)
    length = random.uniform(0.0018, 0.0049, strand_count) * (0.43 + 0.57 * density)
    side = unit(np.cross(normal, flow)) * width[:, None]
    location += normal * 0.00025
    tip = location + normal * length[:, None] + flow * (length * 0.56)[:, None]
    vertices = np.stack((location + side, location - side, tip), axis=1).reshape(-1, 3)
    blended = np.zeros((strand_count, len(doc['skins'][0]['joints'])), dtype=np.float32)
    influences = weights[face] * barycentric[..., None]
    np.add.at(blended, (np.arange(strand_count)[:, None, None], joints[face]), influences)
    bone = np.argsort(blended, axis=1)[:, -4:][:, ::-1]
    weight = np.take_along_axis(blended, bone, axis=1)
    weight /= weight.sum(axis=1, keepdims=True)
    return {
        'POSITION': vertices.astype('<f4'),
        'NORMAL': np.repeat(normal, 3, axis=0).astype('<f4'),
        'TEXCOORD_0': np.tile(np.array([[0, 0], [1, 0], [0.5, 1]], dtype='<f4'), (strand_count, 1)),
        'JOINTS_0': np.repeat(bone, 3, axis=0).astype('u1'),
        'WEIGHTS_0': np.repeat(weight, 3, axis=0).astype('<f4'),
    }


def set_accessor(doc, updates, index, array, buffer_target):
    existing = doc['accessors'][index]
    existing['count'] = len(array)
    view = existing['bufferView']
    doc['bufferViews'][view]['target'] = buffer_target
    if 'min' in existing:
        existing['min'], existing['max'] = array.min(axis=0).tolist(), array.max(axis=0).tolist()
    updates[view] = array.tobytes()


def build(source, destination):
    doc, buffer = read_glb(source)
    updates = {}
    meshes = {node['name']: doc['meshes'][node['mesh']]['primitives'][0] for node in doc['nodes'] if 'mesh' in node}
    scalp, hair = meshes['Body'], meshes['Hair_short02']
    preserved = [sampler[key] for clip in doc['animations'] for sampler in clip['samplers'] for key in ('input', 'output')]
    preserved += [skin['inverseBindMatrices'] for skin in doc['skins']]
    preserved += list(scalp['attributes'].values()) + [scalp['indices']]
    preserved += [index for target in scalp['targets'] for index in target.values()]
    tone_scalp(doc, buffer, updates, scalp)
    geometry = stubble(doc, buffer, scalp)
    count = len(geometry['POSITION'])
    for name, data in geometry.items():
        set_accessor(doc, updates, hair['attributes'][name], data, 34962)
    set_accessor(doc, updates, hair['indices'], np.arange(count, dtype='<u2'), 34963)
    old_material = doc['materials'][hair['material']]
    old_material.clear()
    old_material.update(name='Hair_short02', doubleSided=True, pbrMetallicRoughness={
        'baseColorFactor': [0.026, 0.017, 0.012, 1.0], 'roughnessFactor': 0.74, 'metallicFactor': 0.})
    active = list(material_map_paths(doc['materials']))
    old_textures = sorted({field['index'] for field in active})
    textures = doc['textures'] = [doc['textures'][idx] for idx in old_textures]
    old_images = sorted({texture['source'] for texture in textures})
    doc['images'] = [doc['images'][idx] for idx in old_images]
    for field in active:
        field['index'] = old_textures.index(field['index'])
    for texture in textures:
        texture['source'] = old_images.index(texture['source'])
    referenced = set(buffer_view_indices(doc))
    for i in range(len(doc['bufferViews'])):
        if i not in referenced:
            updates[i] = b'\0' * 4
    assert not set(buffer_view_indices([doc['accessors'][index] for index in preserved])) & updates.keys()
    result = pack(doc, buffer, updates)
    destination.parent.mkdir(parents=True, exist_ok=True)
    write_glb(destination, doc, result)
    print(f'Standard buzz cut: {count // 3:,} skinned bristles, {len(doc["animations"])} unchanged motion clips')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    if args.source.resolve() == args.destination.resolve():
        parser.error('Choose an output file separate from the source GLB.')
    build(args.source, args.destination)


if __name__ == '__main__':
    main()
