"""Fit all visible Remy surfaces to UNDERPASS' original civilian armature."""

import argparse
from collections import defaultdict
from pathlib import Path
import sys
import tempfile

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]

from assemble_protagonist import restore_gameplay_motion
from expressions import fit_expressions
from glb import read_glb, write_glb
from materials import finish_materials

OBJECT_NAMES = {
    "Body": "Remy_Body",
    "Bottoms": "Remy_Bottoms",
    "Tops": "Remy_Top",
    "Shoes": "Cloth_boots",
    "Hair": "Remy_Hair",
    "Eyes": "Remy_Eyes",
    "Eyelashes": "Remy_Lashes",
}
BODY_BONES = {
    "Hips": "pelvis",
    "Spine": "spine_01",
    "Spine1": "spine_02",
    "Spine2": "spine_03",
    "Neck": "neck_01",
    "Head": "head",
    "HeadTop_End": "head",
    "LeftEye": "head",
    "RightEye": "head",
}
TORSO = {"Hips", "Spine", "Spine1", "Spine2"}
LIMBS = {
    "Shoulder": ("clavicle", "Arm", "upperarm"),
    "Arm": ("upperarm", "ForeArm", "lowerarm"),
    "ForeArm": ("lowerarm", "Hand", "hand"),
    "Hand": ("hand", "HandMiddle1", "middle_01"),
    "UpLeg": ("thigh", "Leg", "calf"),
    "Leg": ("calf", "Foot", "foot"),
    "Foot": ("foot", "ToeBase", "ball"),
    "ToeBase": ("ball", None, None),
    "Toe_End": ("ball", None, None),
}
FINGERS = ("Thumb", "Index", "Middle", "Ring", "Pinky")


def source_bone(name):
    return name.rsplit(":", 1)[-1].removeprefix("mixamorig")


def bone_points(armature, label):
    return {label(bone.name): armature.matrix_world @ bone.head_local for bone in armature.data.bones}


def local_palm(points, wrist, index, middle, pinky):
    across = (points[index] - points[pinky]).normalized()
    along = (points[middle] - points[wrist]).normalized()
    normal = across.cross(along).normalized()
    across = along.cross(normal).normalized()
    return Matrix((across, along, normal)).transposed()


def bone_mapping(src, dst, origin, ratio):
    maps = {}
    for bone, target in BODY_BONES.items():
        if bone not in src:
            continue
        target_point = dst[target]
        if bone in TORSO:
            # Retain the original shape of the chest across legacy rigs whose
            # chest joints sit lower than the garment's collar.
            t = (src[bone].z - src["Hips"].z) / (src["Neck"].z - src["Hips"].z)
            target_point = dst["pelvis"].lerp(dst["neck_01"], t)
        if bone in ("LeftEye", "RightEye", "HeadTop_End"):
            target_point = dst["head"] + (src[bone] - src["Head"]) * ratio
        maps[bone] = target, src[bone], target_point, Quaternion()
    for prefix, side in (("Left", "l"), ("Right", "r")):
        names = lambda *parts: [prefix + item for item in parts]
        old_palm = local_palm(src, *names("Hand", "HandIndex1", "HandMiddle1", "HandPinky1"))
        new_palm = local_palm(dst, *[f"{name}_{side}" for name in ("hand", "index_01", "middle_01", "pinky_01")])
        wrist_rotation = (new_palm @ old_palm.inverted()).to_quaternion()
        for limb, (target, source_child, target_child) in LIMBS.items():
            key = prefix + limb
            joint = f"{target}_{side}"
            if key not in src:
                continue
            rotation = Quaternion()
            if limb == "Hand":
                rotation = wrist_rotation
            elif source_child and limb not in ("Foot", "Shoulder"):
                aim = src[prefix + source_child] - src[key]
                goal = dst[f"{target_child}_{side}"] - dst[joint]
                rotation = aim.rotation_difference(goal)
            target_point = dst[joint]
            if limb in ("ToeBase", "Toe_End"):
                foot = dst[f"foot_{side}"]
                source_foot = src[prefix + "Foot"]
                offset = (src[key] - source_foot) * ratio
                target_point = Vector((foot.x + offset.x, foot.y + offset.y, offset.z + ratio * (source_foot.z - origin.z)))
            if limb == "Foot":
                target_point = Vector((target_point.x, target_point.y, ratio * (src[key].z - origin.z)))
            maps[key] = joint, src[key], target_point, rotation
        for finger in FINGERS:
            for number in range(1, 5):
                key = f"{prefix}Hand{finger}{number}"
                joint = f"{finger.lower()}_{min(number, 3):02}_{side}"
                next_key = f"{prefix}Hand{finger}{number + 1}"
                rotation = wrist_rotation
                target_point = dst[joint]
                if number < 3:
                    target_next = dst[f"{finger.lower()}_{number + 1:02}_{side}"]
                    direction = wrist_rotation @ (src[next_key] - src[key])
                    rotation = direction.rotation_difference(target_next - target_point) @ wrist_rotation
                elif number == 4:
                    previous = src[f"{prefix}Hand{finger}3"]
                    target_point += wrist_rotation @ ((src[key] - previous) * ratio)
                maps[key] = joint, src[key], target_point, rotation
    return maps


def fit_mesh(obj, target, maps, ratio):
    source_matrix = obj.matrix_world.copy()
    incoming = {group.index: source_bone(group.name) for group in obj.vertex_groups}
    groups = defaultdict(list)
    for vert in obj.data.vertices:
        position = source_matrix @ vert.co
        weighted = Vector()
        assignments = defaultdict(float)
        for reference in vert.groups:
            if reference.weight <= 0.0:
                continue
            source = incoming[reference.group]
            if source not in maps:
                raise ValueError(f"{obj.name}: unrecognized weighted joint {source}")
            name, before, after, turn = maps[source]
            amount = reference.weight
            assignments[name] += amount
            weighted += amount * (after + turn @ ((position - before) * ratio))
        total = sum(assignments.values())
        if total < 0.00001:
            raise ValueError(f"{obj.name}: unbound vertex {vert.index}")
        vert.co = weighted / total
        for name, amount in assignments.items():
            groups[name].append((vert.index, amount / total))
    obj.vertex_groups.clear()
    for name, assignments in groups.items():
        group = obj.vertex_groups.new(name=name)
        for index, weight in assignments:
            group.add([index], weight, "REPLACE")
    for modifier in list(obj.modifiers):
        if modifier.type == "ARMATURE":
            obj.modifiers.remove(modifier)
    obj.animation_data_clear()
    obj.parent = target
    obj.matrix_parent_inverse = target.matrix_world.inverted()
    obj.matrix_world = Matrix.Identity(4)
    obj.modifiers.new("UNDERPASS skin", "ARMATURE").object = target
    original_name = obj.name
    obj.name = OBJECT_NAMES[original_name]
    obj.data.name = obj.name
    obj.data.update()
    print(f"{original_name}: fitted all {len(obj.data.vertices)} vertices", flush=True)


def fit(source, reference, output, work):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(source), use_anim=False, use_image_search=False)
    source_rig, = [obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE"]
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.find_armature() == source_rig]
    if {obj.name for obj in meshes} != OBJECT_NAMES.keys():
        raise ValueError(f"Expected the seven Remy surfaces, found {[obj.name for obj in meshes]}")
    old = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(reference))
    target, = [obj for obj in bpy.context.scene.objects if obj not in old and obj.type == "ARMATURE"]
    for obj in list(bpy.context.scene.objects):
        if obj not in old and obj != target:
            bpy.data.objects.remove(obj, do_unlink=True)
    target.animation_data_clear()
    for bone in target.pose.bones:
        bone.matrix_basis.identity()
    bpy.context.view_layer.update()
    src = bone_points(source_rig, source_bone)
    dst = bone_points(target, str)
    shoes = next(obj for obj in meshes if obj.name == "Shoes")
    floor = min((shoes.matrix_world @ vertex.co).z for vertex in shoes.data.vertices)
    origin = Vector((0, 0, floor))
    ratio = (dst["pelvis"].z - 0.025) / (src["Hips"].z - floor)
    maps = bone_mapping(src, dst, origin, ratio)
    cutoffs = finish_materials({material for obj in meshes for material in obj.data.materials}, work)
    for obj in meshes:
        fit_mesh(obj, target, maps, ratio)
    fit_expressions({obj.name: obj for obj in meshes},
                    {"left": maps["LeftEye"][2], "right": maps["RightEye"][2]})
    bpy.context.view_layer.update()
    bpy.data.objects.remove(source_rig, do_unlink=True)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in [target, *meshes]:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = target
    staged = work / "remy-fitted.glb"
    bpy.ops.export_scene.gltf(filepath=str(staged), export_format="GLB", use_selection=True,
                              export_animations=False, export_skins=True, export_morph=True,
                              export_all_influences=True, export_tangents=True, export_yup=True)
    doc, payload = read_glb(staged)
    for material in doc["materials"]:
        if material["name"] in cutoffs:
            material.update(alphaMode="MASK", alphaCutoff=cutoffs[material["name"]], doubleSided=True)
    write_glb(staged, doc, payload)
    restore_gameplay_motion(reference, staged, output)
    print(f"Remy: {len(meshes)} visible pieces, source scale fit {ratio:.4f}", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--reference", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    if args.output.resolve() in (args.source.resolve(), args.reference.resolve()):
        parser.error("Use a separate output path for the fitted game model.")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="underpass-remy-") as folder:
        fit(args.source, args.reference, args.output, Path(folder))


if __name__ == "__main__":
    main()
