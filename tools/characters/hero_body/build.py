"""Assemble the UNDERPASS protagonist's scan-based hands and fit shell offline."""

import argparse
import json
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from fit import WRIST, fit_body, fit_hand, palm_basis
from nails import nail_geometry, nail_maps
from skin import bake


SOURCES = {"hands": "Hand  - Realistic", "body": "GEO-body_male_realistic"}


def import_source(path):
    with bpy.data.libraries.load(str(path), link=False) as (source, local):
        missing = set(SOURCES.values()) - set(source.objects)
        if missing:
            raise ValueError(f"Source bundle is missing {sorted(missing)}")
        local.objects = list(SOURCES.values())
    scene = bpy.context.scene
    sources = dict(zip(SOURCES, local.objects))
    for obj in sources.values():
        scene.collection.objects.link(obj)
    sources["hands"].modifiers[0].levels = 1
    sources["body"].modifiers[0].levels = 0
    bpy.context.view_layer.update()
    return sources


def arrays(obj):
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = evaluated.to_mesh()
    points = np.array([tuple(vertex.co) for vertex in mesh.vertices])
    normals = np.array([tuple(vertex.normal) for vertex in mesh.vertices])
    mesh.calc_loop_triangles()
    triangles = np.array([tuple(face.vertices) for face in mesh.loop_triangles])
    loops = np.array([tuple(face.loops) for face in mesh.loop_triangles])
    uv = np.array([tuple(pair.vector) for pair in mesh.uv_layers.active.uv])
    evaluated.to_mesh_clear()
    return points, normals, triangles, uv[loops]


def attach(name, rig, points, polygons, groups, materials, uv=None, nail_start=None):
    inverse = rig.matrix_world.inverted()
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([inverse @ Vector(point) for point in points], [], polygons)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = rig
    for material in materials:
        mesh.materials.append(material)
    for polygon in mesh.polygons:
        polygon.use_smooth = True
        if nail_start is not None and polygon.index >= nail_start:
            polygon.material_index = 1
    if uv is not None:
        channel = mesh.uv_layers.new(name="Skin UV")
        for loop, position in zip(channel.uv, uv.reshape(-1, 2)):
            loop.vector = position

    weight_table = np.stack(list(groups.values()), axis=1)
    order = np.argsort(weight_table, axis=1)
    indices = order[:, -4:]
    rows = np.arange(len(points))[:, None]
    selected = weight_table[rows, indices]
    selected[selected < .0003] = 0
    total = selected.sum(axis=1)
    if min(total) <= 0:
        raise ValueError(f"{name}: discovered vertices without an armature weight")
    selected /= total[:, None]
    names = [obj.vertex_groups.new(name=key) for key in groups]
    for vertex, (bones, weights) in enumerate(zip(indices, selected)):
        for bone, amount in zip(bones, weights):
            if amount > 0:
                names[bone].add([vertex], amount, 'REPLACE')
    deform = obj.modifiers.new(name="Civilian rest rig", type='ARMATURE')
    deform.object = rig
    return obj


def submesh(points, triangles, groups, faces):
    cut = triangles[faces]
    active, local = np.unique(cut, return_inverse=True)
    return points[active], local.reshape(cut.shape), {name: data[active] for name, data in groups.items()}


def textured_skin(output):
    skin = bpy.data.materials.new("Protagonist hand skin and nails")
    skin.use_nodes = True
    graph = skin.node_tree
    shader = graph.nodes.get("Principled BSDF")
    shader.inputs['IOR'].default_value = 1.42
    shader.inputs['Specular IOR Level'].default_value = .36

    def image(name):
        node = graph.nodes.new('ShaderNodeTexImage')
        node.label = name.title()
        node.image = bpy.data.images.load(str(output / f"hero_hands_{name}.png"), check_existing=True)
        node.image.colorspace_settings.name = 'sRGB' if name == 'color' else 'Non-Color'
        node.image.pack()
        return node

    graph.links.new(image('color').outputs['Color'], shader.inputs['Base Color'])
    graph.links.new(image('roughness').outputs['Color'], shader.inputs['Roughness'])
    normal = graph.nodes.new('ShaderNodeNormalMap')
    normal.inputs['Strength'].default_value = .8
    graph.links.new(image('normal').outputs['Color'], normal.inputs['Color'])
    graph.links.new(normal.outputs['Normal'], shader.inputs['Normal'])
    return skin


def keratin_material(output):
    nail = bpy.data.materials.new("Protagonist natural fingernails")
    nail.use_nodes = True
    graph = nail.node_tree
    shader = graph.nodes.get("Principled BSDF")
    shader.inputs['IOR'].default_value = 1.47
    shader.inputs['Roughness'].default_value = .38
    shader.inputs['Specular IOR Level'].default_value = .39
    pigment = graph.nodes.new('ShaderNodeTexImage')
    pigment.image = bpy.data.images.load(str(output / 'hero_nails_color.png'))
    pigment.image.pack()
    graph.links.new(pigment.outputs['Color'], shader.inputs['Base Color'])
    return nail


def export(path, rig, objects):
    bpy.ops.object.select_all(action='DESELECT')
    rig.select_set(True)
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(filepath=str(path), use_selection=True,
                              export_animations=False, export_normals=True,
                              export_tangents=True, export_yup=True)


def describe(points):
    return {"vertex_count": len(points), "min": np.round(points.min(0), 6).tolist(),
            "max": np.round(points.max(0), 6).tolist()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--vendor', required=True, type=Path, help='Blender Studio asset bundle .blend')
    parser.add_argument('--civilian', required=True, type=Path, help='Runtime rest skeleton source GLB')
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--review-scene', action='store_true', help='Save a Blender scene for offline pose captures')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    args.output.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(args.civilian.resolve()), bone_heuristic='BLENDER')
    rig, = [obj for obj in bpy.context.scene.objects if obj.type == 'ARMATURE']
    if rig.animation_data:
        rig.animation_data.action = None
        for track in rig.animation_data.nla_tracks:
            track.mute = True
    rig.data.pose_position = 'REST'
    bpy.context.view_layer.update()
    for obj in list(bpy.context.scene.objects):
        if obj.type == 'MESH':
            bpy.data.objects.remove(obj, do_unlink=True)
    joints = {bone.name: np.array(rig.matrix_world @ bone.head_local) for bone in rig.data.bones}
    tails = {bone.name: np.array(rig.matrix_world @ bone.tail_local) for bone in rig.data.bones}

    source = import_source(args.vendor.resolve())
    hand, normals, triangles, uv = arrays(source['hands'])
    bake(args.output, hand, normals, triangles, uv)
    nail_source, nail_triangles, nail_uv = nail_geometry(hand, triangles)
    nail_maps(args.output)
    materials = (textured_skin(args.output), keratin_material(args.output))
    hands = []
    bounds = {}
    faces = (hand[triangles, 2] <= .043).all(1)
    for side in ('l', 'r'):
        name = f"Protagonist_Hand_{side.upper()}"
        fitted, groups = fit_hand(hand, joints, tails, side)
        nail_positions, nail_groups = fit_hand(nail_source, joints, tails, side)
        positions, indices, groups = submesh(fitted, triangles, groups, faces)
        nail_start = len(indices)
        indices = np.concatenate((indices, nail_triangles + len(positions)))
        positions = np.concatenate((positions, nail_positions))
        groups = {name: np.concatenate((weights, nail_groups[name])) for name, weights in groups.items()}
        mapping = uv[faces].copy()
        mapping[:, :, 0] = (mapping[:, :, 0] + (side == 'r')) / 2
        mapping = np.concatenate((mapping, nail_uv))
        if side == 'l':
            indices = indices[:, ::-1]
            mapping = mapping[:, ::-1]
        hands.append(attach(name, rig, positions, indices, groups, materials, mapping, nail_start))
        across, palm, along = palm_basis(joints, side)
        wrist = joints[f"hand_{side}"]
        wrist_region = abs(hand[:, 2] - WRIST[2]) < .003
        cuff = (fitted[wrist_region] - wrist) @ np.stack((across, palm, along), axis=1)
        body_length = (positions - wrist) @ ((joints[f"lowerarm_{side}"] - wrist)
                                             / np.linalg.norm(joints[f"lowerarm_{side}"] - wrist))
        bounds[name] = {**describe(positions), "wrist": wrist.tolist(),
                        "wrist_width_m": round(np.ptp(cuff[:, 0]), 6),
                        "wrist_thickness_m": round(np.ptp(cuff[:, 1]), 6),
                        "forearm_overlap_m": round(max(body_length), 6)}

    points, _, triangles, _ = arrays(source['body'])
    fitted, body_weights = fit_body(points, joints)
    faces = ((points[triangles, 2] < 1.501).all(1)
             & (((np.abs(points[triangles, 0]) < .337) | (points[triangles, 2] > .912)).all(1)))
    positions, indices, body_weights = submesh(fitted, triangles, body_weights, faces)
    shell_material = bpy.data.materials.new("Protagonist fitting shell")
    shell_material.diffuse_color = (.369, .176, .104, 1)
    shell = attach("Protagonist_Body_Fitting_Shell", rig, positions, indices, body_weights, (shell_material,))
    bounds[shell.name] = describe(positions)
    bounds["neck_01"] = joints["neck_01"].tolist()
    bounds["head"] = joints["head"].tolist()
    for obj in source.values():
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.context.view_layer.update()
    export(args.output / 'hero_body.glb', rig, hands)
    export(args.output / 'hero_body_fit.glb', rig, hands + [shell])
    (args.output / 'body_fit.json').write_text(json.dumps(bounds, indent=2) + '\n')
    if args.review_scene:
        shell.hide_render = True
        bpy.ops.wm.save_as_mainfile(filepath=str(args.output / 'hero_body_review.blend'))


if __name__ == '__main__':
    main()
