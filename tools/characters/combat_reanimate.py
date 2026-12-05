"""Bake revised combat motion into the shipping GLBs, preserving meshes and materials."""

import argparse
from collections import defaultdict
from pathlib import Path
import shutil
import sys
import tempfile

import bpy
from mathutils import Matrix, Quaternion, Vector
import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from combat_capture import load_cycles
from combat_motion import author
from glb import read_glb, view_bytes, write_glb

BLENDER_TO_GLTF = Matrix.Rotation(-np.pi / 2.0, 4, 'X')
ROLES = ('civilian', 'standard', 'heavy')


def node_matrix(node):
    if 'matrix' in node:
        return Matrix([node['matrix'][i::4] for i in range(4)])
    rotation = node.get('rotation', (0, 0, 0, 1))
    return Matrix.LocRotScale(Vector(node.get('translation', (0, 0, 0))),
                              Quaternion((rotation[3], *rotation[:3])),
                              Vector(node.get('scale', (1, 1, 1))))


def add_samples(doc, buffer, values, kind):
    values = np.asarray(values, dtype='<f4')
    buffer.extend(b'\0' * (-len(buffer) % 4))
    doc['bufferViews'].append({'buffer': 0, 'byteOffset': len(buffer), 'byteLength': values.nbytes})
    buffer.extend(values.tobytes())
    sample = {'bufferView': len(doc['bufferViews']) - 1, 'componentType': 5126,
              'count': len(values), 'type': kind}
    if kind == 'SCALAR':
        sample.update(min=[float(values[0])], max=[float(values[-1])])
    doc['accessors'].append(sample)
    return len(doc['accessors']) - 1


def strip_old_motion(doc, buffer):
    clips = doc.pop('animations', [])
    motion_accessors = {sampler[key] for clip in clips for sampler in clip['samplers'] for key in ('input', 'output')}
    old = doc['accessors']
    accessors = [i for i in range(len(old)) if i not in motion_accessors]
    remap = {i: new for new, i in enumerate(accessors)}
    for mesh in doc['meshes']:
        for primitive in mesh['primitives']:
            if 'indices' in primitive:
                primitive['indices'] = remap[primitive['indices']]
            for attributes in [primitive['attributes'], *primitive.get('targets', ())]:
                for key, index in attributes.items():
                    attributes[key] = remap[index]
    for skin in doc['skins']:
        skin['inverseBindMatrices'] = remap[skin['inverseBindMatrices']]
    doc['accessors'] = [old[i] for i in accessors]
    return compact_buffer_views(doc, buffer)


def compact_buffer_views(doc, buffer):
    def view_references(value):
        if isinstance(value, dict):
            if 'bufferView' in value:
                yield value
            for item in value.values():
                yield from view_references(item)
        elif isinstance(value, list):
            for item in value:
                yield from view_references(item)

    references = list(view_references(doc))
    active = sorted({item['bufferView'] for item in references})
    view_indices = {i: remapped for remapped, i in enumerate(active)}
    packed = bytearray()
    views = []
    for index in active:
        data = view_bytes(doc, buffer, index)
        view = doc['bufferViews'][index]
        packed.extend(b'\0' * (-len(packed) % 4))
        view['byteOffset'] = len(packed)
        views.append(view)
        packed.extend(data)
    for reference in references:
        reference['bufferView'] = view_indices[reference['bufferView']]
    doc['bufferViews'] = views
    return packed


def reanimate(source, destination, role, captures):
    doc, buffer = read_glb(source)
    buffer = strip_old_motion(doc, buffer)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    rig = next(obj for obj in bpy.context.scene.objects if obj.type == 'ARMATURE')
    for obj in list(bpy.context.scene.objects):
        if obj.type == 'MESH':
            bpy.data.objects.remove(obj, do_unlink=True)
    author(rig, role, captures)
    scene = bpy.context.scene
    scene.render.fps = 30
    names = {bone.name for bone in rig.pose.bones}
    nodes = {node['name']: i for i, node in enumerate(doc['nodes']) if node.get('name') in names}
    parents = {child: i for i, node in enumerate(doc['nodes']) for child in node.get('children', ())}
    rest_nodes = {}

    def world_rest(index):
        if index not in rest_nodes:
            local = node_matrix(doc['nodes'][index])
            rest_nodes[index] = world_rest(parents[index]) @ local if index in parents else local
        return rest_nodes[index]

    rig_to_gltf = BLENDER_TO_GLTF @ rig.matrix_world
    corrections = {i: (rig_to_gltf @ rig.data.bones[name].matrix_local).inverted() @ world_rest(i)
                   for name, i in nodes.items()}
    if len(nodes) != len(names) or max(c.translation.length for c in corrections.values()) > 0.002:
        raise ValueError('Imported bone origins do not match the shipped skeleton')

    doc['animations'] = []
    for action in sorted(bpy.data.actions, key=lambda action: action.name):
        rig.animation_data.action = action
        tracks = defaultdict(list)
        times = []
        start, end = map(round, action.frame_range)
        for frame in range(start, end + 1):
            scene.frame_set(frame)
            times.append((frame - start) / scene.render.fps)
            posed = {i: rig_to_gltf @ rig.pose.bones[name].matrix @ corrections[i]
                     for name, i in nodes.items()}
            for i, world in posed.items():
                parent = parents.get(i)
                local = posed.get(parent, rest_nodes.get(parent, Matrix.Identity(4))).inverted() @ world
                location, rotation, _ = local.decompose()
                key = (i, 'rotation')
                if tracks[key]:
                    x, y, z, w = tracks[key][-1]
                    if rotation.dot(Quaternion((w, x, y, z))) < 0.0:
                        rotation.negate()
                tracks[key].append((rotation.x, rotation.y, rotation.z, rotation.w))
                if i == nodes['pelvis']:
                    tracks[(i, 'translation')].append(tuple(location))
        definition = {'name': action.name, 'samplers': [], 'channels': []}
        times_id = add_samples(doc, buffer, times, 'SCALAR')
        for (node, path), values in tracks.items():
            first = np.asarray(values[0])
            constant = np.max(np.abs(np.asarray(values) - first)) < 1e-6
            implicit = doc['nodes'][node].get(path, (0, 0, 0, 1) if path == 'rotation' else (0, 0, 0))
            if constant and np.allclose(first, implicit, atol=1e-5):
                continue
            output = add_samples(doc, buffer, values, 'VEC4' if path == 'rotation' else 'VEC3')
            definition['channels'].append({'sampler': len(definition['samplers']),
                                           'target': {'node': node, 'path': path}})
            definition['samplers'].append({'input': times_id, 'output': output, 'interpolation': 'LINEAR'})
        doc['animations'].append(definition)
    write_glb(destination, doc, buffer)
    print(f'Baked {len(doc["animations"])} motion clips into {destination.name}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input-dir', type=Path, required=True)
    parser.add_argument('--output-dir', type=Path, required=True)
    parser.add_argument('--mocap-archive', type=Path, required=True)
    parser.add_argument('--role', choices=ROLES, action='append')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    if args.input_dir.resolve() == args.output_dir.resolve():
        parser.error('Choose a separate output directory for review.')
    captures = load_cycles(args.mocap_archive)
    args.output_dir.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=args.output_dir) as staging:
        for role in dict.fromkeys(args.role or ROLES):
            filename = f'{role}.glb'
            reanimate(args.input_dir / filename, Path(staging) / filename, role, captures)
        for candidate in Path(staging).iterdir():
            shutil.move(candidate, args.output_dir / candidate.name)


if __name__ == '__main__':
    main()
