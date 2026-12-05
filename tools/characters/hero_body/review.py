"""Render scan hands under studio light in the real imported combat actions."""

import argparse
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector


SAMPLES = (
    ('rest-dorsal', None, 0, 'l', -1.0, .20),
    ('rest-palm', None, 0, 'r', 1.0, .22),
    ('guard', 'guard', 7.2, 'l', -.80, .70),
    ('heavy', 'heavy', 14.8, 'r', -.78, .52),
    ('pickup', 'pickup', 13, 'r', 1.0, .26),
    ('equip', 'equip', 8, 'r', -.69, .50),
)


def look_at(obj, target):
    obj.rotation_euler = (target - obj.location).to_track_quat('-Z', 'Y').to_euler()


def add_light(name, size, energy, color):
    lamp = bpy.data.lights.new(name, type='AREA')
    lamp.size = size
    lamp.energy = energy
    lamp.color = color
    obj = bpy.data.objects.new(name, lamp)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def coordinates(obj):
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    return np.array([tuple(obj.matrix_world @ v.co) for v in evaluated.data.vertices])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    cli = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    cli.output.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    rig, = [obj for obj in scene.objects if obj.type == 'ARMATURE']
    hands = {side: bpy.data.objects[f'Protagonist_Hand_{side.upper()}'] for side in ('l', 'r')}
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 20
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.view_settings.view_transform = 'AgX'
    scene.world = bpy.data.worlds.new('Studio charcoal')
    scene.world.use_nodes = True
    scene.world.node_tree.nodes.get('Background').inputs[0].default_value = (.040, .047, .059, 1)
    scene.world.node_tree.nodes.get('Background').inputs[1].default_value = .25
    camera_data = bpy.data.cameras.new('Hand study')
    camera = bpy.data.objects.new('Hand study', camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera_data.type = 'ORTHO'
    key = add_light('Soft neutral key', .20, 5.0, (1.0, .90, .79))
    bounce = add_light('Soft ambient bounce', .27, 1.7, (.77, .88, 1.0))
    rim = add_light('Narrow side highlight', .15, 3.0, (1.0, .95, .88))
    rest = {side: coordinates(obj) for side, obj in hands.items()}
    results = {}
    for name, action, frame, side, normal_amount, spread_amount in SAMPLES:
        rig.data.pose_position = 'POSE' if action else 'REST'
        animation = rig.animation_data
        animation.action = bpy.data.actions[action] if action else None
        if action:
            animation.action_slot = next(iter(animation.action.slots))
        scene.frame_set(math.floor(frame), subframe=frame % 1)
        bpy.context.view_layer.update()
        obj = hands[side]
        other = hands['r' if side == 'l' else 'l']
        other.hide_render = True
        obj.hide_render = False

        def joint(name):
            return rig.matrix_world @ rig.pose.bones[f'{name}_{side}'].head

        wrist = joint('hand')
        base = [joint(digit) for digit in ('index_01', 'middle_01', 'ring_01', 'pinky_01')]
        path = (sum(base, Vector()) / len(base) - wrist).normalized()
        width = base[0] - base[-1]
        width = (width - width.dot(path) * path).normalized()
        palm = width.cross(path) * (-1 if side == 'l' else 1)
        view = (palm * normal_amount + width * spread_amount + path * .13).normalized()
        up = -path
        right = view.cross(up).normalized()
        up = right.cross(view).normalized()
        vertices = coordinates(obj)
        points = [Vector(row) for row in vertices]
        local = [p - wrist for p in points]
        x_extent = [p.dot(right) for p in local]
        y_extent = [p.dot(up) for p in local]
        center = wrist + right * .5 * (min(x_extent) + max(x_extent)) + up * .5 * (min(y_extent) + max(y_extent))
        camera.location = center + view * .64
        camera.rotation_mode = 'QUATERNION'
        camera.rotation_quaternion = view.to_track_quat('Z', 'Y')
        roll = (camera.rotation_quaternion @ Vector((0, 1, 0))).rotation_difference(up)
        camera.rotation_quaternion = roll @ camera.rotation_quaternion
        camera_data.ortho_scale = max(np.ptp(x_extent), np.ptp(y_extent)) * 1.16
        for lamp, offset in ((key, view * .20 + up * .28 - right * .23),
                             (bounce, view * .25 - up * .08 + right * .24),
                             (rim, -view * .20 + up * .18 + right * .19)):
            lamp.location = center + offset
            look_at(lamp, center)
        edges = np.array([tuple(edge.vertices) for edge in obj.data.edges])
        unposed = rest[side]
        rest_lengths = np.linalg.norm(unposed[edges[:, 0]] - unposed[edges[:, 1]], axis=1)
        posed_lengths = np.linalg.norm(vertices[edges[:, 0]] - vertices[edges[:, 1]], axis=1)
        ratio = posed_lengths[rest_lengths > 1e-5] / rest_lengths[rest_lengths > 1e-5]
        results[name] = {'action': action, 'frame': frame, 'side': side,
                         'edge_scale_p01_p50_p99': np.quantile(ratio, (.01, .50, .99)).round(4).tolist()}
        scene.render.filepath = str(cli.output / f'{name}.png')
        bpy.ops.render.render(write_still=True)
    (cli.output / 'hand_pose_review.json').write_text(json.dumps(results, indent=2) + '\n')


if __name__ == '__main__':
    main()
