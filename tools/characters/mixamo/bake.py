"""Bake trimmed Mixamo motion into copies of the fitted UNDERPASS cast."""

import argparse
from collections import defaultdict
import copy
import hashlib
import json
import math
from pathlib import Path
import sys

from mathutils import Matrix, Quaternion, Vector

sys.dont_write_bytecode = True
sys.path[:0] = [str(Path(__file__).resolve().parent), str(Path(__file__).resolve().parents[1])]

from combat_reanimate import BLENDER_TO_GLTF, add_samples, node_matrix
from glb import accessor, read_glb, write_glb
from plan import ACTIONS
from source import align_pose, load_take, other_side, sample_pose
from skin_floor import SkinFloor

ROLES = ("civilian", "standard", "heavy")
CONTACT_JOINTS = {
    "LeftHand": "hand_l", "RightHand": "hand_r",
    "LeftForeArm": "lowerarm_l", "RightForeArm": "lowerarm_r",
    "LeftLeg": "calf_l", "RightLeg": "calf_r",
    "LeftToeBase": "ball_l", "RightToeBase": "ball_r",
}
SIDE_LINKS = {
    "clavicle": ("Shoulder", "Arm", "upperarm"),
    "upperarm": ("Arm", "ForeArm", "lowerarm"),
    "lowerarm": ("ForeArm", "Hand", "hand"),
    "hand": ("Hand", "HandMiddle1", "middle_01"),
    "thigh": ("UpLeg", "Leg", "calf"),
    "calf": ("Leg", "Foot", "foot"),
    "foot": ("Foot", "ToeBase", "ball"),
    "ball": ("ToeBase", "Toe_End", None),
}
LINKS = {
    "pelvis": ("Hips", None, None),
    "spine_01": ("Spine", "Spine1", "spine_02"),
    "spine_02": ("Spine1", "Spine2", "spine_03"),
    "spine_03": ("Spine2", "Neck", "neck_01"),
    "neck_01": ("Neck", "Head", "head"),
    "head": ("Head", "HeadTop_End", None),
}
for side, prefix in (("l", "Left"), ("r", "Right")):
    for target, (src, tip, child) in SIDE_LINKS.items():
        LINKS[f"{target}_{side}"] = prefix + src, prefix + tip, f"{child}_{side}" if child else None


def smooth(start, end, value):
    x = min(1.0, max(0.0, (value - start) / (end - start)))
    return x * x * (3.0 - 2.0 * x)


def mapped_frame(plan, phase, name):
    if plan.marker:
        knots = ((0.0, plan.start), (0.42, plan.entry), (0.49, plan.peak),
                 (0.59, plan.exit), (1.0, plan.end))
    elif name.startswith("down"):
        knots = ((0.0, plan.start), (0.15, plan.entry), (0.52, plan.peak),
                 (0.72, plan.exit), (1.0, plan.end))
    elif name.startswith("equip_draw"):
        knots = ((0.0, plan.start), (0.20, plan.entry), (0.44, plan.peak),
                 (0.72, plan.exit), (1.0, plan.end))
    elif name.startswith(("turn", "dodge")):
        knots = ((0.0, plan.start), (0.19, plan.entry), (0.45, plan.peak),
                 (0.70, plan.exit), (1.0, plan.end))
    elif name.startswith(("idle_", "run_", "side_", "walk_")) or name == "guard_idle":
        knots = ((0.0, plan.start), (1.0, plan.end))
    else:
        knots = ((0.0, plan.start), (0.12, plan.entry), (0.32, plan.peak),
                 (0.53, plan.exit), (1.0, plan.end))
    for (start, first), (end, last) in zip(knots, knots[1:]):
        if phase <= end:
            return first + (last - first) * (phase - start) / (end - start)
    return float(plan.end)


def retarget_yaw(take, plan):
    if not plan.marker:
        return Matrix.Identity(4)
    marker = other_side(plan.marker) if plan.mirror else plan.marker
    focus = take.poses[plan.peak]
    line = focus[marker].translation - focus["Hips"].translation
    if plan.mirror:
        line.x *= -1
    turn = math.atan2(line.x, -line.y)
    return Matrix.Rotation(-turn, 4, "Z")


def aim_offset(target, child, source, tip):
    if child is None:
        return Quaternion()
    target_ray = child.translation - target.translation
    source_ray = tip.translation - source.translation
    return target_ray.rotation_difference(source_ray)


def as_quat(values):
    x, y, z, w = values
    return Quaternion((w, x, y, z))


def quat_values(value):
    return (value.x, value.y, value.z, value.w)


class Skeleton:
    def __init__(self, doc):
        self.parents = {child: parent for parent, node in enumerate(doc["nodes"])
                        for child in node.get("children", ())}
        self.rest = [node_matrix(node) for node in doc["nodes"]]
        self.joints = {doc["nodes"][idx]["name"]: idx for idx in doc["skins"][0]["joints"]}
        self.names = {idx: name for name, idx in self.joints.items()}
        if len(self.joints) != 53 or not LINKS.keys() <= self.joints.keys():
            raise ValueError("Expected the shipped 53-joint combat skeleton")
        self.to_blender = BLENDER_TO_GLTF.inverted()
        self.world_rest = self.posed_world({})
        self.ordered = sorted(self.names, key=self.depth)
        self.root = self.joints["pelvis"]

    def depth(self, index):
        parent = self.parents.get(index)
        return 0 if parent is None else 1 + self.depth(parent)

    def posed_world(self, changes):
        poses = {}

        def resolve(index):
            if index not in poses:
                parent = self.parents.get(index)
                previous = self.to_blender if parent is None else resolve(parent)
                poses[index] = previous @ changes.get(index, self.rest[index])
            return poses[index]

        return {index: resolve(index) for index in self.names}

    def reference(self, original, frame):
        motions = {}
        for index, channels in original.items():
            bind_position, bind_rotation, scale = self.rest[index].decompose()
            if "translation" in channels:
                bind_position = Vector(channels["translation"][frame])
            if "rotation" in channels:
                bind_rotation = as_quat(channels["rotation"][frame])
            motions[index] = Matrix.LocRotScale(bind_position, bind_rotation, scale)
        return motions

    def calibration(self, capture_rest, yaw):
        corrections = {}
        for bone, (src, tip, child) in LINKS.items():
            target = self.world_rest[self.joints[bone]]
            turn_adjusted_target = yaw.inverted() @ target
            target_tip = yaw.inverted() @ self.world_rest[self.joints[child]] if child else None
            align = aim_offset(turn_adjusted_target, target_tip, capture_rest[src], capture_rest.get(tip))
            corrections[bone] = (capture_rest[src].to_quaternion().inverted()
                                 @ align @ turn_adjusted_target.to_quaternion())
        return corrections

    def fit(self, ref, capture, corrections, position, weight, name, marker, phase):
        posed = dict(ref)
        world = self.posed_world(posed)
        for index in self.ordered:
            bone_name = self.names[index]
            parent = self.parents.get(index)
            if bone_name in LINKS:
                src = LINKS[bone_name][0]
                incoming = capture[src].to_quaternion() @ corrections[bone_name]
                basis = world[parent].to_quaternion().inverted() @ incoming
                translation, old_rotation, scale = posed.get(index, self.rest[index]).decompose()
                if index == self.root:
                    translation = translation.lerp(world[parent].inverted() @ position, weight)
                posed[index] = Matrix.LocRotScale(translation, old_rotation.slerp(basis, weight), scale)
            if parent in world:
                world[index] = world[parent] @ posed.get(index, self.rest[index])
        contact = smooth(0.29, 0.42, phase) * (1.0 - smooth(0.59, 0.75, phase))
        if marker.endswith("ToeBase"):
            side = "l" if marker.startswith("Left") else "r"
            self.fit_boot_contact(posed, world, side, contact)
            world = self.posed_world(posed)
        if name == "counter_knife" and contact > 0.0:
            world = self.step_over_plants(posed, world, contact)
        if "_knife" in name and contact > 0.0:
            self.fit_knife_contact(posed, world, contact)
            world = self.posed_world(posed)
        if weight > 0.0:
            self.keep_floor(posed, world, weight, name.startswith("down"))
        return posed

    def fit_boot_contact(self, posed, world, side, amount):
        # Keep the recorded chamber and recovery. Fit only the in-game contact
        # region to the height of the standing opponent capsule.
        thigh, knee, ankle, ball = (self.joints[f"{bone}_{side}"]
                                   for bone in ("thigh", "calf", "foot", "ball"))
        tip = world[ball].translation
        clipped = Vector((min(0.34, max(-0.34, tip.x)), max(-1.08, tip.y), min(1.38, tip.z)))
        endpoint = world[ankle].translation + amount * (clipped - tip)
        self.fit_chain(posed, world, (thigh, knee, ankle), endpoint)

    def step_over_plants(self, posed, world, amount):
        # The short inward counter needs more torso travel on the fitted rig.
        # Keep both captured ankles where they landed as the body closes space.
        parent = self.parents[self.root]
        advance = world[parent].to_3x3().inverted() @ Vector((0, -0.10 * amount, 0))
        posed[self.root].translation += advance
        stepped = self.posed_world(posed)
        for side in "lr":
            leg = tuple(self.joints[f"{bone}_{side}"] for bone in ("thigh", "calf", "foot"))
            self.fit_chain(posed, stepped, leg, world[leg[-1]].translation)
        return self.posed_world(posed)

    def fit_knife_contact(self, posed, world, amount):
        # combat_visual.gd uses the index-to-pinky axis as the weapon's +Z.
        # Match the displayed knife tip while retaining the rig's grip curl.
        shoulder, elbow, wrist = (self.joints[name] for name in ("upperarm_r", "lowerarm_r", "hand_r"))
        hand = world[wrist].translation
        target = Vector((min(0.18, max(-0.18, hand.x)), min(-0.70, hand.y),
                         min(1.42, max(1.04, hand.z))))
        self.fit_chain(posed, world, (shoulder, elbow, wrist), hand.lerp(target, amount))
        world = self.posed_world(posed)
        index = self.world_rest[self.joints["index_01_r"]].translation
        pinky = self.world_rest[self.joints["pinky_01_r"]].translation
        across = (index - pinky).normalized()
        hand_basis = world[wrist].to_quaternion()
        current = hand_basis @ self.world_rest[wrist].to_quaternion().inverted() @ across
        tip_guide = Vector((-target.x * 0.38, -1, -0.10)).normalized()
        corrected = Quaternion().slerp(current.rotation_difference(tip_guide), amount) @ hand_basis
        location, _, scale = posed[wrist].decompose()
        posed[wrist] = Matrix.LocRotScale(location, world[elbow].to_quaternion().inverted() @ corrected, scale)

    def fit_chain(self, posed, world, chain, endpoint):
        thigh, knee, ankle = chain
        start = world[thigh].translation
        middle = world[knee].translation
        end = world[ankle].translation
        if (endpoint - end).length < 0.00001:
            return
        upper = middle - start
        lower = end - middle
        first_length, second_length = upper.length, lower.length
        ray = (endpoint - start).normalized()
        original_ray = (end - start).normalized()
        bend = upper - original_ray * upper.dot(original_ray)
        if bend.length < 0.001:
            bend = Vector((0, 0, 1))
        toward = original_ray.rotation_difference(ray) @ bend.normalized()
        distance = max(abs(first_length - second_length) + 0.005,
                       min(first_length + second_length - 0.005, (endpoint - start).length))
        projected = (first_length ** 2 + distance ** 2 - second_length ** 2) / (2 * distance)
        new_upper = projected * ray + math.sqrt(max(0.0, first_length ** 2 - projected ** 2)) * toward
        new_lower = distance * ray - new_upper
        thigh_world = upper.rotation_difference(new_upper) @ world[thigh].to_quaternion()
        knee_world = lower.rotation_difference(new_lower) @ world[knee].to_quaternion()
        parent_world = world[self.parents[thigh]].to_quaternion()
        rotations = [(thigh, parent_world.inverted() @ thigh_world),
                     (knee, thigh_world.inverted() @ knee_world),
                     (ankle, knee_world.inverted() @ world[ankle].to_quaternion())]
        for index, rotation in rotations:
            position, _, scale = posed[index].decompose()
            posed[index] = Matrix.LocRotScale(position, rotation, scale)

    def keep_floor(self, posed, world, weight, down):
        bottom = []
        for side in "lr":
            foot, ball = (self.joints[f"{bone}_{side}"] for bone in ("foot", "ball"))
            toe = self.world_rest[ball].translation
            ankle = self.world_rest[foot].translation
            heel = Vector((ankle.x, ankle.y + 0.035, 0.002))
            toe_tip = Vector((toe.x, toe.y - 0.075, 0.002))
            bottom.extend([
                (world[foot] @ self.world_rest[foot].inverted() @ heel).z,
                (world[ball] @ self.world_rest[ball].inverted() @ toe_tip).z,
            ])
        if down:
            radii = {"head": .10, "spine_03": .14, "pelvis": .12, "calf_l": .075, "calf_r": .075,
                     "hand_l": .035, "hand_r": .035, "lowerarm_l": .045, "lowerarm_r": .045}
            bottom.extend(world[self.joints[bone]].translation.z - radius for bone, radius in radii.items())
        lift = weight * max(0.0, min(0.32, 0.004 - min(bottom)))
        parent = self.parents[self.root]
        posed[self.root].translation += world[parent].to_3x3().inverted() @ Vector((0, 0, lift))


def source_position(skeleton, take_rest, capture, origin, anchor, name):
    ratio = skeleton.world_rest[skeleton.root].translation.z / take_rest["Hips"].translation.z
    motion = (capture["Hips"].translation - origin) * ratio
    down = name.startswith("down")
    side_limit, forward_limit = (0.53, 0.22) if down else (0.23, 0.29)
    if name.startswith(("dodge_", "turn_", "run_", "side_", "walk_")):
        side_limit, forward_limit = 0.08, 0.05
    motion.x = min(side_limit, max(-side_limit, motion.x * (0.72 if down else 0.55)))
    motion.y = min(forward_limit, max(-forward_limit, motion.y * (0.78 if down else 0.46)))
    if down:
        motion.z = max(-0.78, motion.z)
    elif name in ("dodge_hop", "dodge_vault"):
        motion.z = min(0.23, max(-0.24, motion.z))
    return anchor + motion


def clip_samples(skeleton, original, times, take, plan, name, skin_floor):
    if take.fps != 30 or not 0 <= plan.start <= plan.entry <= plan.peak <= plan.exit <= plan.end < len(take.poses):
        raise ValueError(f"{name}: invalid frame slice for {plan.file} at {take.fps} Hz")
    yaw = retarget_yaw(take, plan)
    mirrored_rest = align_pose(take.rest, Matrix.Identity(4), plan.mirror)
    calibration = skeleton.calibration(mirrored_rest, yaw)
    first = align_pose(take.poses[plan.start], yaw, plan.mirror)
    origin = first["Hips"].translation
    final = align_pose(take.poses[plan.end], yaw, plan.mirror)["Hips"].translation
    travel = final - origin
    travel.z = 0
    first_reference = skeleton.posed_world(skeleton.reference(original, 0))
    anchor = first_reference[skeleton.root].translation
    samples = defaultdict(list)
    down = name.startswith("down")
    starts_turn = name.startswith("turn_")
    first_hip_axis = first["LeftUpLeg"].translation - first["RightUpLeg"].translation
    for frame, seconds in enumerate(times):
        phase = float(seconds / times[-1])
        capture = align_pose(sample_pose(take, mapped_frame(plan, phase, name)), yaw, plan.mirror)
        if starts_turn:
            hip_axis = capture["LeftUpLeg"].translation - capture["RightUpLeg"].translation
            turn = math.atan2(hip_axis.y, hip_axis.x) - math.atan2(first_hip_axis.y, first_hip_axis.x)
            center = capture["Hips"].translation
            spent = Matrix.Translation(center) @ Matrix.Rotation(-turn, 4, "Z") @ Matrix.Translation(-center)
            capture = {bone: spent @ matrix for bone, matrix in capture.items()}
        ref = skeleton.reference(original, frame)
        weight = smooth(0.0, 0.20 if plan.marker else 0.10, phase)
        if not down:
            weight *= 1.0 - smooth(0.73, 1.0, phase)
        position_origin = origin + travel * phase if name.startswith(("run_", "side_", "walk_")) else origin
        position = source_position(skeleton, mirrored_rest, capture, position_origin, anchor, name)
        if name == "guard_idle":
            weight = 1.0
        if name == "guard":
            weight *= 0.65
        result = skeleton.fit(ref, capture, calibration, position, weight, name, plan.marker, phase)
        if down and phase > 0.58:
            world = skeleton.posed_world(result)
            heights = skin_floor.heights(world)
            body = [height for mesh, height in heights.items()
                    if "satchel" not in mesh.lower() and "webbing" not in mesh.lower()]
            if body:
                settle = smooth(0.58, 0.76, phase) * max(-0.09, min(0.12, 0.003 - min(body)))
                parent = skeleton.parents[skeleton.root]
                result[skeleton.root].translation += world[parent].to_3x3().inverted() @ Vector((0, 0, settle))
        for bone in LINKS:
            index = skeleton.joints[bone]
            pose = result[index]
            rotations = samples[index, "rotation"]
            quaternion = pose.to_quaternion().normalized()
            if rotations and quaternion.dot(as_quat(rotations[-1])) < 0:
                quaternion.negate()
            rotations.append(quat_values(quaternion))
        samples[skeleton.root, "translation"].append(tuple(result[skeleton.root].translation))
    return samples


def convert_clip(doc, buffer, skeleton, skin_floor, clip, take, action):
    original = defaultdict(dict)
    calendar = clip["samplers"][0]["input"]
    index_by_track = {}
    times = accessor(doc, buffer, calendar).ravel()
    for channel in clip["channels"]:
        target = channel["target"]
        node, path = target["node"], target["path"]
        sampler = clip["samplers"][channel["sampler"]]
        if node not in skeleton.names or path not in ("translation", "rotation"):
            continue
        if sampler["input"] != calendar or sampler.get("interpolation", "LINEAR") != "LINEAR":
            raise ValueError(f"{clip['name']} has unsupported skeleton track sampling")
        original[node][path] = accessor(doc, buffer, sampler["output"])
        index_by_track[node, path] = channel["sampler"]
    samples = clip_samples(skeleton, original, times, take, action, clip["name"], skin_floor)
    for (node, path), values in samples.items():
        index = index_by_track.get((node, path))
        if index is None:
            index = len(clip["samplers"])
            clip["samplers"].append({"input": calendar, "interpolation": "LINEAR"})
            clip["channels"].append({"sampler": index, "target": {"node": node, "path": path}})
        clip["samplers"][index]["output"] = add_samples(
            doc, buffer, values, "VEC4" if path == "rotation" else "VEC3")
    clip["extras"] = dict(clip.get("extras", {}), mixamo_source=action.file, mixamo_peak=action.peak)
    print(f"  {clip['name']:>15}  {action.file}  source {action.start}–{action.end}", flush=True)


def bake_role(base, destination, takes, actions):
    doc, buffer = read_glb(base)
    skeleton = Skeleton(doc)
    skin_floor = SkinFloor(doc, buffer) if any(name.startswith("down") for name in actions) else None
    by_name = {clip["name"]: clip for clip in doc["animations"]}
    if len(by_name) != 34:
        raise ValueError(f"{base} must contain the 34 baseline clips")
    templates = {action.template: copy.deepcopy(by_name[action.template])
                 for action in actions.values() if action.template}
    for name, action in actions.items():
        clip = by_name.get(name)
        if clip is None:
            clip = copy.deepcopy(templates[action.template])
            clip["name"] = name
            doc["animations"].append(clip)
        convert_clip(doc, buffer, skeleton, skin_floor, clip, takes[action.file], action)
    write_glb(destination, doc, buffer)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, required=True)
    parser.add_argument("--cast-dir", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    parser.add_argument("--role", choices=ROLES, action="append")
    parser.add_argument("--action", choices=ACTIONS, action="append")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    if args.cast_dir.resolve() == args.output_dir.resolve():
        parser.error("Use a separate output directory for the temporary cast.")
    actions = {name: ACTIONS[name] for name in (args.action or ACTIONS)}
    files = {file: args.source_dir / (file + ".fbx")
             for file in dict.fromkeys(plan.file for plan in actions.values())}
    if not args.action:
        unused = sorted(path.name for path in args.source_dir.glob("*.fbx") if path not in files.values())
        if unused:
            print("Captures without a reviewed action mapping: " + ", ".join(unused), flush=True)
    takes = {name: load_take(path) for name, path in files.items()}
    hashes = {name: hashlib.sha256(path.read_bytes()).hexdigest() for name, path in files.items()}
    args.output_dir.mkdir(parents=True, exist_ok=True)
    for role in dict.fromkeys(args.role or ROLES):
        base = args.cast_dir / f"{role}.glb"
        output = args.output_dir / f"{role}.glb"
        partial = output.with_suffix(".partial")
        print(f"Embedding captured motion in {role}", flush=True)
        bake_role(base, partial, takes, actions)
        partial.replace(output)
        clips = args.output_dir / f"{role}-clips.txt"
        clips.write_text("".join(name + "\n" for name in actions))
        metadata = {name: {"mixamo_source": action.file, "mixamo_peak": action.peak,
                           "source_marker": action.marker, "source_sha256": hashes[action.file],
                           "gameplay_marker": "weapon_tip" if any(
                               equipment in name for equipment in ("_knife", "_baton")) else
                           CONTACT_JOINTS.get(action.marker, ""),
                           "source_slice": [action.start, action.end],
                           "strike_phase": [0.42, 0.49, 0.59] if action.marker else None}
                    for name, action in actions.items()}
        clips.with_suffix(".json").write_text(json.dumps(metadata, indent=2) + "\n")


if __name__ == "__main__":
    main()
