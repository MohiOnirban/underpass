"""Read licensed local Mixamo FBXs through Blender's importer."""

from dataclasses import dataclass
import math

import bpy
from mathutils import Matrix, Vector


@dataclass(frozen=True)
class Take:
    rest: dict
    poses: list
    fps: int


def load_take(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(path), use_anim=True, use_image_search=False)
    rig, = [obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE"
            and obj.animation_data and obj.animation_data.action]
    names = {bone.name.split(":")[-1].removeprefix("mixamorig"): bone for bone in rig.pose.bones}
    left = rig.matrix_world @ names["LeftUpLeg"].bone.head_local
    right = rig.matrix_world @ names["RightUpLeg"].bone.head_local
    across = left - right
    across.z = 0
    across.normalize()
    backward = Vector((-across.y, across.x, 0))
    toe_ray = rig.matrix_world.to_3x3() @ (
        names["LeftToeBase"].bone.head_local - names["LeftFoot"].bone.head_local)
    if backward.dot(toe_ray) > 0:
        raise ValueError(f"{path.name}: capture axes do not face the expected hemisphere")
    basis = Matrix((across, backward, Vector((0, 0, 1)))).to_4x4()
    transform = basis @ rig.matrix_world

    def canonical(matrix):
        pose = transform @ matrix
        loc, rotation, _ = pose.decompose()
        return Matrix.LocRotScale(loc, rotation, None)

    scene = bpy.context.scene
    action = rig.animation_data.action
    frame_start, frame_end = map(round, action.frame_range)
    rest = {name: canonical(bone.bone.matrix_local) for name, bone in names.items()}
    poses = []
    for frame in range(frame_start, frame_end + 1):
        scene.frame_set(frame)
        poses.append({name: canonical(bone.matrix) for name, bone in names.items()})
    print(f"{path.name}: {len(poses)} frames at {scene.render.fps} Hz, {len(names)} joints", flush=True)
    return Take(rest, poses, scene.render.fps)


def reflection():
    return Matrix.Diagonal(Vector((-1, 1, 1, 1)))


def other_side(name):
    if name.startswith("Left"):
        return "Right" + name[4:]
    if name.startswith("Right"):
        return "Left" + name[5:]
    return name


def align_pose(pose, yaw, mirrored):
    if mirrored:
        mirror = reflection()
        return {name: yaw @ mirror @ pose[other_side(name)] @ mirror for name in pose}
    return {name: yaw @ matrix for name, matrix in pose.items()}


def sample_pose(take, source_frame):
    lower = math.floor(source_frame)
    upper = min(lower + 1, len(take.poses) - 1)
    fraction = source_frame - lower
    return {name: matrix.lerp(take.poses[upper][name], fraction)
            for name, matrix in take.poses[lower].items()}
