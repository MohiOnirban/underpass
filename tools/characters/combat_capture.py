"""Load and retarget the licensed ACCAD locomotion takes in Blender."""

from dataclasses import dataclass, replace
import hashlib
import math
from pathlib import Path
import tempfile
from zipfile import ZipFile

import bpy
from mathutils import Vector

from assemble import aim, rotate_global

ARCHIVE_HASH = '1cd26aeac2ee7f20e3c0fe5082e633201bb136a714ae8f684a4f34c4421f4627'
TAKES = {
    # Left foot contact to the next left foot contact, at the captured 30 Hz.
    'walk': ('Male1_B3_Walk.bvh', 51, 85, 1.0),
    'run': ('Male1_C03_Run.bvh', 19, 39, 0.84),
    'backstep': ('Male1_B6_WalkBackwards.bvh', 67, 104, 0.93),
}
JOINTS = (
    'Hips', 'Neck', 'Head', 'LeftArm', 'LeftForeArm', 'LeftHand',
    'RightArm', 'RightForeArm', 'RightHand', 'LeftUpLeg', 'LeftLeg',
    'LeftFoot', 'LeftToeBase', 'RightUpLeg', 'RightLeg', 'RightFoot', 'RightToeBase',
)


@dataclass(frozen=True)
class Cycle:
    frames: list
    distance: float
    forward_scale: float


def load_cycles(archive: Path):
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    if digest != ARCHIVE_HASH:
        raise ValueError(f'Unexpected ACCAD archive hash: {digest}')
    cycles = {}
    with ZipFile(archive) as source, tempfile.TemporaryDirectory() as work:
        for clip, (file, start, end, forward_scale) in TAKES.items():
            bpy.ops.wm.read_factory_settings(use_empty=True)
            path = Path(work) / file
            path.write_bytes(source.read(file))
            bpy.ops.import_anim.bvh(filepath=str(path), global_scale=0.01,
                                    axis_forward='-Z', axis_up='Y', frame_start=1)
            rig = bpy.context.object
            raw = []
            for i in range(start, end + 1):
                bpy.context.scene.frame_set(i + 1)
                raw.append({name: rig.matrix_world @ rig.pose.bones[name].head for name in JOINTS})
            offset = raw[-1]['Hips'] - raw[0]['Hips']
            offset.z = 0.0
            heading = offset.normalized() * (-1.0 if clip == 'backstep' else 1.0)
            side = Vector((-heading.y, heading.x, 0.0))
            floor_start = raw[0]['LeftToeBase'].z
            floor_end = raw[-1]['LeftToeBase'].z
            frames = []
            for i, sample in enumerate(raw):
                phase = i / (len(raw) - 1)
                origin = raw[0]['Hips'] + offset * phase
                origin.z = floor_start * (1.0 - phase) + floor_end * phase
                frames.append({
                    name: Vector((side.dot(pos - origin), -heading.dot(pos - origin), pos.z - origin.z))
                    for name, pos in sample.items()
                })
            # Spread the small difference between the matching heel strikes so
            # the loop has no seam in either planted toes or swing.
            seam = {name: frames[-1][name] - frames[0][name] for name in JOINTS}
            for i, frame in enumerate(frames):
                phase = i / (len(frames) - 1)
                for name in JOINTS:
                    frame[name] -= seam[name] * (phase - 0.5)
            frames[-1] = {name: value.copy() for name, value in frames[0].items()}
            cycles[clip] = Cycle(frames, offset.length, forward_scale)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    return cycles


def _twist(across):
    return math.atan2(across.y, across.x)


def pose_capture(rig, cycle, frame, clip, guard, role, guide, build_pose, articulate):
    sample = cycle.frames[frame]
    pelvis = sample['Hips']
    height = rig.data.bones['pelvis'].head_local.z
    ratio = height / 1.02
    # Cap the airborne sprint's reach and lift to fit the playable travel speed.
    foot_scale = ratio * cycle.forward_scale
    leg_height = 0.82 if clip == 'run' else 0.94
    across = sample['LeftUpLeg'] - sample['RightUpLeg']
    shoulders = sample['LeftArm'] - sample['RightArm']
    trunk = sample['Neck'] - pelvis
    posture = replace(
        guide,
        lower=(pelvis.z * ratio - height) * 0.85 - (0.075 if guard else 0.025),
        lean=0.21 if guard else math.atan2(-trunk.y, trunk.z) * 0.85,
        yaw=guide.yaw + (_twist(across) + _twist(shoulders)) * (0.24 if guard else 0.59),
        roll=math.atan2(-shoulders.z, abs(shoulders.x)) * 0.68,
        shift=(pelvis.x * ratio, pelvis.y * foot_scale),
    )
    offsets = {}
    for side, prefix in [('l', 'Left'), ('r', 'Right')]:
        source = sample[prefix + 'Foot']
        rest = rig.data.bones['foot_' + side].head_local
        # The minimum ankle height of this take represents a flat weight-bearing foot.
        floor = min(f[prefix + 'Foot'].z for f in cycle.frames)
        offsets[('left' if side == 'l' else 'right') + '_foot'] = (
            (source.x * ratio - rest.x) / (1.14 if role == 'heavy' else 1.0),
            source.y * foot_scale - rest.y,
            max(0.0, source.z - floor) * ratio * leg_height,
        )
    build_pose(rig, replace(posture, **offsets), role)
    for side, prefix in [('l', 'Left'), ('r', 'Right')]:
        ankle = sample[prefix + 'Foot']
        toe = sample[prefix + 'ToeBase']
        foot = toe - ankle
        pitch = math.atan2(-foot.z, math.hypot(foot.x, foot.y)) - 0.15
        toe_yaw = math.atan2(foot.x, -foot.y)
        aim(rig, 'foot_' + side, 'ball_' + side,
            (math.sin(toe_yaw) * math.cos(pitch),
             -math.cos(toe_yaw) * math.cos(pitch), -math.sin(pitch)))
        toe_roll = max(0.0, pitch - 0.59) * 0.74
        if toe_roll > 0.0:
            rotate_global(rig, 'ball_' + side, (1, 0, 0), -toe_roll)
        if not guard:
            elbow = sample[prefix + 'ForeArm'] - sample[prefix + 'Arm']
            wrist = sample[prefix + 'Hand'] - sample[prefix + 'ForeArm']
            # Use the captured upper and lower limb velocities, then restore
            # the game rig's relaxed hand/finger shape.
            aim(rig, 'upperarm_' + side, 'lowerarm_' + side, elbow)
            aim(rig, 'lowerarm_' + side, 'hand_' + side, wrist)
            aim(rig, 'hand_' + side, 'middle_01_' + side, wrist + Vector((0, 0, -0.1)))
            articulate(rig, side, 0.64 if role != 'civilian' and side == 'r' else 0.15)
