"""Make closed, skinned, scan-based gloves for UNDERPASS's two enemy roles."""

import argparse
from collections import Counter
import json
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Matrix

sys.dont_write_bytecode = True
THIS = Path(__file__).resolve().parent
sys.path.insert(0, str(THIS))
sys.path.insert(0, str(THIS.parent))
sys.path.insert(0, str(THIS.parent / 'hero_body'))
from build import arrays, attach, export, submesh
from fit import WRIST, fit_hand, palm_basis, smooth, unit
from glb import accessor, read_glb
from gloves import bake_atlas, loft
from nails import nail_geometry, nail_maps


SCAN = 'Hand  - Realistic'


def vendor_scan(vendor):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with bpy.data.libraries.load(str(vendor), link=False) as (available, loaded):
        if SCAN not in available.objects:
            raise ValueError(f'{vendor} lacks {SCAN}')
        loaded.objects = [SCAN]
    hand, = loaded.objects
    bpy.context.scene.collection.objects.link(hand)
    hand.modifiers[0].levels = 1
    bpy.context.view_layer.update()
    return arrays(hand)


def gameplay_rig(reference):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(reference), bone_heuristic='BLENDER')
    rig, = [obj for obj in bpy.context.scene.objects if obj.type == 'ARMATURE']
    rig.animation_data_clear()
    for pose in rig.pose.bones:
        pose.matrix_basis = Matrix.Identity(4)
    for obj in list(bpy.context.scene.objects):
        if obj != rig:
            bpy.data.objects.remove(obj, do_unlink=True)
    rig.data.pose_position = 'REST'
    bpy.context.view_layer.update()
    joints = {bone.name: np.array(rig.matrix_world @ bone.head_local) for bone in rig.data.bones}
    tails = {bone.name: np.array(rig.matrix_world @ bone.tail_local) for bone in rig.data.bones}
    return rig, joints, tails


def wrist_plug(points, triangles, weights, uv, joints, side):
    """Continue the last scan ring into the sleeve with a sealed, forearm-weighted plug."""
    directed = [(a, b) for triangle in triangles for a, b in zip(triangle, np.roll(triangle, -1))]
    incidence = Counter(tuple(sorted(edge)) for edge in directed)
    boundary = {a: b for a, b in directed if incidence[tuple(sorted((a, b)))] == 1}
    if not boundary or set(boundary) != set(boundary.values()):
        raise ValueError('The scan wrist requires one simple open ring')
    start = min(boundary)
    ring = [start]
    while boundary[ring[-1]] != start:
        ring.append(boundary[ring[-1]])
    if len(ring) != len(boundary):
        raise ValueError('The wrist cut found disconnected open boundaries')

    wrist = joints[f'hand_{side}']
    elbow = joints[f'lowerarm_{side}']
    along = unit(elbow - wrist)
    across, palm, _ = palm_basis(joints, side)
    cross = unit(across - (across @ along) * along)
    depth = unit(palm - (palm @ cross) * cross - (palm @ along) * along)
    center = wrist + along * .063
    outer = points[ring] - wrist
    reach = ((outer @ cross)[:, None] * cross + (outer @ depth)[:, None] * depth)
    added = center + reach * .94
    base_uv = .034 + np.stack((outer @ cross, outer @ depth), axis=1) * .74
    ring_uv = .034 + np.stack((outer @ cross, outer @ depth), axis=1) * .56
    faces, face_uv = [], []
    first = len(points)
    end = first + len(ring)
    for i, a in enumerate(ring):
        j = (i + 1) % len(ring)
        b = ring[j]
        faces.extend(((b, a, first + i), (b, first + i, first + j), (first + j, first + i, end)))
        face_uv.extend(((base_uv[j], base_uv[i], ring_uv[i]), (base_uv[j], ring_uv[i], ring_uv[j]),
                        (ring_uv[j], ring_uv[i], (.034, .034))))
    triangles = np.concatenate((triangles, faces))
    incidence = Counter(tuple(sorted((a, b))) for face in triangles for a, b in zip(face, np.roll(face, -1)))
    if set(incidence.values()) != {2}:
        raise ValueError(f'Hand {side}: wrist closure introduced open or nonmanifold edges')
    for name in weights:
        finish = np.full(len(ring) + 1, float(name == f'lowerarm_{side}'))
        weights[name] = np.concatenate((weights[name], finish))
    return np.concatenate((points, added, center[None])), triangles, weights, np.concatenate((uv, face_uv))


def textured_material(name, directory, mapping, roughness):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    graph = material.node_tree
    shader = graph.nodes.get('Principled BSDF')
    shader.inputs['IOR'].default_value = 1.45
    shader.inputs['Roughness'].default_value = roughness
    shader.inputs['Specular IOR Level'].default_value = .37
    for channel, filename in mapping.items():
        node = graph.nodes.new('ShaderNodeTexImage')
        node.image = bpy.data.images.load(str(directory / filename), check_existing=True)
        node.image.colorspace_settings.name = 'sRGB' if channel == 'Base Color' else 'Non-Color'
        node.image.pack()
        if channel == 'Normal':
            normal = graph.nodes.new('ShaderNodeNormalMap')
            normal.inputs['Strength'].default_value = .74
            graph.links.new(node.outputs['Color'], normal.inputs['Color'])
            graph.links.new(normal.outputs['Normal'], shader.inputs['Normal'])
        else:
            graph.links.new(node.outputs['Color'], shader.inputs[channel])
    return material


def verify(reference, donor):
    source, source_buffer = read_glb(reference)
    output, buffer = read_glb(donor)

    def by_joint(doc, binary):
        the_skin, = doc['skins']
        binds = accessor(doc, binary, the_skin['inverseBindMatrices'])
        return {doc['nodes'][index]['name']: bind for index, bind in zip(the_skin['joints'], binds, strict=True)}

    source_bind, target_bind = by_joint(source, source_buffer), by_joint(output, buffer)
    if source_bind.keys() != target_bind.keys():
        raise ValueError('Hand export changed the existing skeleton names')
    max_delta = max(float(np.max(abs(source_bind[name] - matrix))) for name, matrix in target_bind.items())
    if max_delta > 4e-6:
        raise ValueError(f'Hand export differs from the shipping inverse binds by {max_delta:.2g}')
    if len(output['meshes']) != 2 or output.get('animations'):
        raise ValueError('Hand donor should contain two meshes and no motion clips')
    vertices, triangles, max_weight_error = 0, 0, 0.0
    bone_names = tuple(target_bind)
    for mesh in output['meshes']:
        side = mesh['name'][-1].lower()
        for primitive in mesh['primitives']:
            weights = accessor(output, buffer, primitive['attributes']['WEIGHTS_0'])
            joints = accessor(output, buffer, primitive['attributes']['JOINTS_0'])
            if not np.isfinite(weights).all() or np.any(weights < 0):
                raise ValueError(f'{mesh["name"]} has invalid skin weights')
            names = {bone_names[index] for index in np.unique(joints[weights > 0])}
            if not all(name.endswith('_' + side) for name in names):
                raise ValueError(f'{mesh["name"]} has weights across sides: {names}')
            max_weight_error = max(max_weight_error, float(np.max(abs(weights.sum(axis=1) - 1))))
            vertices += len(weights)
            triangles += output['accessors'][primitive['indices']]['count'] // 3
    if max_weight_error > 2e-6:
        raise ValueError(f'Hand export weights fail normalization by {max_weight_error:.2g}')
    return {'bytes': donor.stat().st_size, 'joints': len(target_bind), 'triangles': triangles,
            'vertices': vertices, 'max_inverse_bind_delta': max_delta, 'max_weight_error': max_weight_error}


def build_role(role, reference, output, scan):
    points, normals, faces, uv, nail_points, nail_triangles, nail_uv = scan
    rig, joints, tails = gameplay_rig(reference)
    maps = output / role
    maps.mkdir(exist_ok=True)
    heavy = role == 'heavy'
    bake_atlas(maps, points, normals, faces, uv, heavy)
    nail_maps(maps)
    prefix = role.title()
    materials = (textured_material(f'{prefix} glove and finger skin', maps,
                                  {'Base Color': 'glove_color.png', 'Normal': 'glove_normal.png',
                                   'Roughness': 'glove_roughness.png'}, .74),
                 textured_material(f'{prefix} fingernails', maps,
                                   {'Base Color': 'hero_nails_color.png'}, .41))
    trim = (points[faces, 2] <= .043).all(1)
    objects, dimensions = [], {}
    for side, salt in (('l', 4.25), ('r', 12.17)):
        fitted, weights = fit_hand(loft(points, normals, heavy, salt), joints, tails, side)
        fitted_nails, nail_weights = fit_hand(nail_points, joints, tails, side)
        forearm, hand = f'lowerarm_{side}', f'hand_{side}'
        wrist_weights = weights[forearm] + weights[hand]
        tuck = smooth(.010, .043, points[:, 2])
        weights[forearm] = wrist_weights * tuck
        weights[hand] = wrist_weights - weights[forearm]
        positions, triangles, weights = submesh(fitted, faces, weights, trim)
        positions, triangles, weights, mapping = wrist_plug(positions, triangles, weights, uv[trim], joints, side)
        mapping[:, :, 0] = (mapping[:, :, 0] + (side == 'r')) / 2
        nail_start = len(triangles)
        triangles = np.concatenate((triangles, nail_triangles + len(positions)))
        positions = np.concatenate((positions, fitted_nails))
        mapping = np.concatenate((mapping, nail_uv))
        weights = {name: np.concatenate((values, nail_weights[name])) for name, values in weights.items()}
        if side == 'l':
            triangles = triangles[:, ::-1]
            mapping = mapping[:, ::-1]
        name = f'{prefix}_Hand_{side.upper()}'
        objects.append(attach(name, rig, positions, triangles, weights, materials, mapping, nail_start))
        across, palm, _ = palm_basis(joints, side)
        wrist = joints[f'hand_{side}']
        forearm_axis = unit(joints[f'lowerarm_{side}'] - wrist)
        nearby = abs(points[:, 2] - WRIST[2]) < .003
        profile = (fitted[nearby] - wrist) @ np.stack((across, palm), axis=1)
        dimensions[name] = {'wrist': wrist.tolist(), 'section_m': np.ptp(profile, axis=0).tolist(),
                            'overlap_m': float(max((positions - wrist) @ forearm_axis))}

    path = output / f'{role}.glb'
    export(path, rig, objects)
    report = {'role': role, 'hands': dimensions, **verify(reference, path)}
    (output / f'{role}.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--vendor', required=True, type=Path)
    parser.add_argument('--standard', type=Path)
    parser.add_argument('--heavy', type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    if args.standard is None and args.heavy is None:
        parser.error('At least one of --standard and --heavy is required')
    args.output = args.output.resolve()
    inputs = {role: path.resolve() for role in ('standard', 'heavy') if (path := getattr(args, role)) is not None}
    for role in inputs:
        if (args.output / f'{role}.glb') in inputs.values():
            parser.error('Choose an output folder separate from the enemy reference rigs')
    args.output.mkdir(parents=True, exist_ok=True)
    points, normals, faces, uv = vendor_scan(args.vendor.resolve())
    nail_points, nail_triangles, nail_uv = nail_geometry(points, faces)
    for role, reference in inputs.items():
        build_role(role, reference, args.output, (points, normals, faces, uv, nail_points, nail_triangles, nail_uv))


if __name__ == '__main__':
    main()
