"""Replace the protagonist's lateral gait with phased ACCAD sidesteps."""

from collections import defaultdict
import argparse
import hashlib
import math
from pathlib import Path
import sys
import tempfile
from zipfile import ZipFile

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from combat_capture import ARCHIVE_HASH, Cycle, JOINTS, pose_capture
from combat_motion import GUARD, Pose, articulate_hand, build_pose
from combat_reanimate import BLENDER_TO_GLTF, add_samples, compact_buffer_views, node_matrix
from glb import accessor, read_glb, write_glb


# Each half spans support on the named foot, with the other foot travelling.
# Source frames are zero-based. Blender's BVH import begins at frame 1.
TAKES = {
    "side_l": ("Male1_B22_SideStepLeft.bvh", (83, 100), (57, 83), 1),
    "side_r": ("Male1_B23_SideStepRight.bvh", (15, 37), (37, 53), -1),
}
STEPS = 26
CYCLE_DISTANCE = 1.02
FACE_AND_FINGERS = ("jaw", "eye", "thumb", "index", "middle", "ring", "pinky")


def capture_frames(source, filename):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / filename
        path.write_bytes(source.read(filename))
        bpy.ops.import_anim.bvh(filepath=str(path), global_scale=0.01,
                                axis_forward="-Z", axis_up="Y", frame_start=1)
    rig = bpy.context.object
    scene = bpy.context.scene
    end = round(rig.animation_data.action.frame_range[1])
    frames = []
    for frame in range(1, end + 1):
        scene.frame_set(frame)
        frames.append({name: rig.matrix_world @ rig.pose.bones[name].head for name in JOINTS})
    return frames


def close_halves(halves, advance):
    """Share each contact pose across both adjacent halves without a snap."""
    first, second = halves
    seam = {name: (first[0][name] + second[-1][name] - advance) / 2 for name in JOINTS}
    center = {name: (first[-1][name] + second[0][name]) / 2 for name in JOINTS}
    end = {name: value + advance for name, value in seam.items()}
    for frames, start, finish in [(first, seam, center), (second, center, end)]:
        lead = {name: start[name] - frames[0][name] for name in JOINTS}
        tail = {name: finish[name] - frames[-1][name] for name in JOINTS}
        for index, sample in enumerate(frames):
            phase = index / (len(frames) - 1)
            sample.update({name: value + lead[name].lerp(tail[name], phase)
                           for name, value in sample.items()})
    return first[:-1] + second


def normalize_cycle(raw, support_left, support_right, direction):
    bind = raw[0]
    across = bind["LeftUpLeg"] - bind["RightUpLeg"]
    across.z = 0.0
    across.normalize()
    backward = Vector((across.y, -across.x, 0.0))
    floor = min(sample[name].z for sample in raw for name in ("LeftToeBase", "RightToeBase"))
    ref_floor = (bind["LeftToeBase"].z + bind["RightToeBase"].z) / 2
    origin = Vector((bind["Hips"].x, bind["Hips"].y, max(floor, ref_floor - 0.022)))
    if direction > 0:
        # This recording leads on the left. Its second half is carried into
        # the next step so phase zero still shares the contract's left plant.
        travel = across.dot(raw[support_left[1]]["Hips"] - raw[support_right[0]]["Hips"])
        shifts = [0.0, travel]
    else:
        travel = across.dot(raw[support_right[1]]["Hips"] - raw[support_left[0]]["Hips"])
        shifts = [0.0, 0.0]
    # Shorten the subject's very wide pass while leaving room for the
    # runtime foot lock to follow the installed 1.02 m cycle distance.
    ratio = 0.82 * CYCLE_DISTANCE / abs(travel)
    halves = []
    for (start, end), shift in zip((support_left, support_right), shifts):
        frames = []
        for index in range(STEPS // 2 + 1):
            frame = start + (end - start) * index / (STEPS // 2)
            lower = int(frame)
            sample = {name: raw[lower][name].lerp(raw[lower + 1][name], frame - lower) - origin
                      for name in JOINTS}
            frames.append({name: Vector(((across.dot(value) + shift) * ratio,
                                          backward.dot(value), value.z))
                           for name, value in sample.items()})
        halves.append(frames)
    advance = Vector((travel * ratio, 0.0, 0.0))
    frames = close_halves(halves, advance)
    center = frames[0]["Hips"].x
    for index, frame in enumerate(frames):
        motion = Vector((center + advance.x * index / STEPS, 0.0, 0.0))
        for name in frame:
            frame[name] -= motion
        # Fit the sole corridor to the wider boots. Near the gathering step,
        # retain extra separation for a foot that is still locked in world space.
        width = frame["LeftFoot"].x - frame["RightFoot"].x
        clearance = 0.072 + 0.070 * max(0.0, 1.0 - width / 0.52) ** 2
        for side, sign in [("Left", 1), ("Right", -1)]:
            for tip in ("Foot", "ToeBase"):
                frame[side + tip].x += sign * clearance
        # Reduce the root offset while keeping the source's weight transfer.
        shift = frame["Hips"].x * 0.60
        for name in ("Hips", "Neck", "Head", "LeftUpLeg", "RightUpLeg",
                     "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand"):
            frame[name].x -= shift
    frames[-1] = {name: vector.copy() for name, vector in frames[0].items()}
    return Cycle(frames, CYCLE_DISTANCE, 1.0)


def orient_boots(rig, cycle, frame):
    """Keep the contact sole aligned to the bind plane as the legs move laterally."""
    samples = cycle.frames[frame]
    for side, source, interval in [("l", "Left", 0.0), ("r", "Right", 0.5)]:
        ankle = rig.pose.bones[f"foot_{side}"]
        ball = rig.pose.bones[f"ball_{side}"]
        rest_vector = ball.bone.head_local - ankle.bone.head_local
        source_vector = samples[source + "ToeBase"] - samples[source + "Foot"]
        bind_yaw = math.atan2(rest_vector.x, -rest_vector.y)
        source_yaw = math.atan2(source_vector.x, -source_vector.y)
        authored_pitch = math.atan2(-source_vector.z, math.hypot(source_vector.x, source_vector.y))
        phase = (frame / STEPS + interval) % 1.0
        swing = max(0.0, (phase - 0.52) / 0.48)
        pitch = max(-0.14, min(0.14, authored_pitch - 0.56)) * math.sin(math.pi * swing) ** 2
        orientation = (Matrix.Rotation(source_yaw - bind_yaw, 4, "Z")
                       @ Matrix.Rotation(pitch, 4, "X") @ ankle.bone.matrix_local)
        orientation.translation = ankle.head
        ankle.matrix = orientation
        ball.rotation_quaternion.identity()
    bpy.context.view_layer.update()


def bake(source, output, cycles):
    doc, buffer = read_glb(source)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    rig, = (obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
    rig.animation_data_clear()
    for obj in list(bpy.context.scene.objects):
        if obj.type == "MESH":
            bpy.data.objects.remove(obj, do_unlink=True)
    names = {bone.name for bone in rig.pose.bones}
    nodes = {i: node["name"] for i, node in enumerate(doc["nodes"]) if node.get("name") in names}
    parents = {child: i for i, node in enumerate(doc["nodes"]) for child in node.get("children", ())}
    rest = {}

    def world_rest(index):
        if index not in rest:
            local = node_matrix(doc["nodes"][index])
            rest[index] = world_rest(parents[index]) @ local if index in parents else local
        return rest[index]

    rig_to_gltf = BLENDER_TO_GLTF @ rig.matrix_world
    corrections = {i: (rig_to_gltf @ rig.data.bones[name].matrix_local).inverted() @ world_rest(i)
                   for i, name in nodes.items()}
    if len(nodes) != 53 or max(c.translation.length for c in corrections.values()) > 0.002:
        raise ValueError("Civilian bind skeleton does not match the 53-bone runtime rig.")
    for clip in doc["animations"]:
        name = clip["name"]
        if name.removeprefix("guard_") not in cycles:
            continue
        guarded = name.startswith("guard_")
        old_time = clip["samplers"][0]["input"]
        times = accessor(doc, buffer, old_time).ravel()
        if len(times) != STEPS + 1:
            raise ValueError(f"The source {name} has unexpected sample timing.")
        tracks = defaultdict(list)
        for frame in range(len(times)):
            base = name.removeprefix("guard_")
            pose_capture(rig, cycles[base], frame, base, guarded, "civilian",
                         GUARD if guarded else Pose(), build_pose, articulate_hand)
            orient_boots(rig, cycles[base], frame)
            posed = {i: rig_to_gltf @ rig.pose.bones[bone].matrix @ corrections[i] for i, bone in nodes.items()}
            for index, world in posed.items():
                parent = parents.get(index)
                local = posed.get(parent, rest.get(parent, Matrix.Identity(4))).inverted() @ world
                location, rotation, _ = local.decompose()
                previous = tracks[index, "rotation"]
                if previous and rotation.dot(Quaternion((previous[-1][3], *previous[-1][:3]))) < 0:
                    rotation.negate()
                previous.append((rotation.x, rotation.y, rotation.z, rotation.w))
                if nodes[index] == "pelvis":
                    tracks[index, "translation"].append(location)
        channels = {(channel["target"]["node"], channel["target"]["path"]): channel["sampler"]
                    for channel in clip["channels"]}
        for (index, path), values in tracks.items():
            bone = nodes[index]
            if bone.startswith(FACE_AND_FINGERS):
                continue
            channel = channels.get((index, path))
            if channel is None:
                if not bone.startswith("ball_"):
                    continue
                channel = len(clip["samplers"])
                clip["channels"].append({"sampler": channel, "target": {"node": index, "path": path}})
                clip["samplers"].append({"input": old_time, "interpolation": "LINEAR"})
            sampler = clip["samplers"][channel]
            if sampler["input"] != old_time or sampler["interpolation"] != "LINEAR":
                raise ValueError(f"Inconsistent sample timing for {name}.")
            sampler["output"] = add_samples(doc, buffer, values, "VEC4" if path == "rotation" else "VEC3")
        print(f"Retargeted {name} with {len(times)} samples through {times[-1]:.6f} s")
    prune_motion_samples(doc)
    write_glb(output, doc, compact_buffer_views(doc, buffer))


def prune_motion_samples(doc):
    references = []
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            references.append((primitive, "indices"))
            for attributes in [primitive["attributes"], *primitive.get("targets", ())]:
                references.extend((attributes, key) for key in attributes)
    references.extend((skin, "inverseBindMatrices") for skin in doc["skins"])
    for clip in doc["animations"]:
        for sampler in clip["samplers"]:
            references.extend((sampler, key) for key in ("input", "output"))
    used = sorted({object_[key] for object_, key in references})
    remap = {old: new for new, old in enumerate(used)}
    doc["accessors"] = [doc["accessors"][index] for index in used]
    for object_, key in references:
        object_[key] = remap[object_[key]]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("capture", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    if args.source.resolve() == args.output.resolve():
        parser.error("Select a separate output donor.")
    digest = hashlib.sha256(args.capture.read_bytes()).hexdigest()
    if digest != ARCHIVE_HASH:
        raise ValueError(f"Unexpected ACCAD archive hash: {digest}")
    with ZipFile(args.capture) as capture:
        cycles = {clip: normalize_cycle(capture_frames(capture, filename), left, right, direction)
                  for clip, (filename, left, right, direction) in TAKES.items()}
    bake(args.source, args.output, cycles)


if __name__ == "__main__":
    main()
