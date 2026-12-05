"""Fit independent skinned character parts to the tested gameplay skeleton in Blender."""

import argparse
import copy
from pathlib import Path
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from glb import accessor, read_glb, view_bytes, write_glb


def import_part(path):
    previous = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    return sorted(set(bpy.context.scene.objects) - previous, key=lambda obj: obj.name)


def fit_components(reference, paths, destination):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    original = import_part(reference)
    rig, = [obj for obj in original if obj.type == "ARMATURE"]
    for obj in original:
        if obj != rig:
            bpy.data.objects.remove(obj, do_unlink=True)
    rig.animation_data_clear()
    for bone in rig.pose.bones:
        bone.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    meshes = []
    for path in paths:
        objects = import_part(path)
        # The GLTF importer also creates a mesh used only as a bone widget.
        incoming = [obj for obj in objects if obj.type == "MESH" and obj.find_armature()]
        if not incoming:
            raise ValueError(f"No meshes in {path}")
        for obj in incoming:
            transform = obj.matrix_world.copy()
            used = {g.group for v in obj.data.vertices for g in v.groups if g.weight > 0}
            if not used or any(obj.vertex_groups[i].name not in rig.data.bones for i in used):
                raise ValueError(f"{path}: {obj.name} has missing or incompatible skin weights")
            if any(not any(g.weight > 0 for g in v.groups) for v in obj.data.vertices):
                raise ValueError(f"{path}: {obj.name} has an unweighted vertex")
            obj.animation_data_clear()
            for modifier in list(obj.modifiers):
                if modifier.type == "ARMATURE":
                    obj.modifiers.remove(modifier)
            obj.parent = rig
            obj.parent_type = "OBJECT"
            obj.matrix_parent_inverse = Matrix.Identity(4)
            obj.matrix_world = transform
            obj.modifiers.new("Gameplay skeleton", "ARMATURE").object = rig
            meshes.append(obj)
        for obj in objects:
            if obj not in incoming:
                bpy.data.objects.remove(obj, do_unlink=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in [rig, *meshes]:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(filepath=str(destination), use_selection=True, export_format="GLB",
                              export_animations=False, export_skins=True, export_morph=True,
                              export_tangents=True, export_extras=False, export_yup=True)


def world_poses(doc):
    nodes = doc["nodes"]
    parents = {child: i for i, node in enumerate(nodes) for child in node.get("children", [])}
    poses = {}

    def resolve(i):
        if i not in poses:
            node = nodes[i]
            if "matrix" in node:
                local = Matrix(np.array(node["matrix"]).reshape(4, 4).T)
            else:
                x, y, z, w = node.get("rotation", [0, 0, 0, 1])
                local = Matrix.LocRotScale(Vector(node.get("translation", [0, 0, 0])),
                                           Quaternion((w, x, y, z)), Vector(node.get("scale", [1, 1, 1])))
            poses[i] = resolve(parents[i]) @ local if i in parents else local
        return poses[i]

    return [resolve(i) for i in range(len(nodes))]


def append_view(doc, binary, data, description=None):
    binary.extend(b"\0" * (-len(binary) % 4))
    view = dict(description or {}, buffer=0, byteOffset=len(binary), byteLength=len(data))
    doc["bufferViews"].append(view)
    binary.extend(data)
    return len(doc["bufferViews"]) - 1


def restore_gameplay_motion(reference, appearance, output):
    source, source_binary = read_glb(reference)
    doc, binary = read_glb(appearance)
    source_nodes = source["nodes"]
    nodes = doc["nodes"]
    names = {node.get("name"): i for i, node in enumerate(nodes)}
    old_world = world_poses(doc)
    source_world = world_poses(source)
    joints = source["skins"][0]["joints"]
    first_root, = source["scenes"][source.get("scene", 0)]["nodes"]
    mapping = {i: names[source_nodes[i]["name"]] for i in [first_root, *joints]}
    for i in joints:
        if (old_world[mapping[i]].translation - source_world[i].translation).length > 0.002:
            raise ValueError(f"Rest origin changed for {source_nodes[i]['name']}")
    for i, target in mapping.items():
        for key in ["matrix", "translation", "rotation", "scale"]:
            nodes[target].pop(key, None)
            if key in source_nodes[i]:
                nodes[target][key] = list(source_nodes[i][key])
    new_world = world_poses(doc)
    for skin in doc["skins"]:
        # GLTF inverse binds map mesh coordinates into each joint's bind basis.
        # Blender may reconstruct a different bone roll on import. Restore the
        # gameplay rest orientation while keeping each new surface fixed in space.
        old_binds = accessor(doc, binary, skin["inverseBindMatrices"])
        corrected = []
        for joint, old_bind in zip(skin["joints"], old_binds, strict=True):
            bind = Matrix(old_bind.reshape(4, 4).T)
            final_bind = new_world[joint].inverted() @ old_world[joint] @ bind
            corrected.append(np.asarray(final_bind).T.reshape(16))
        data = np.asarray(corrected, dtype="<f4").tobytes()
        index = append_view(doc, binary, data)
        doc["accessors"].append(dict(bufferView=index, componentType=5126, count=len(corrected), type="MAT4"))
        skin["inverseBindMatrices"] = len(doc["accessors"]) - 1

    accessors = {}
    views = {}

    def motion_accessor(i):
        if i not in accessors:
            item = copy.deepcopy(source["accessors"][i])
            view = item["bufferView"]
            if view not in views:
                views[view] = append_view(doc, binary, view_bytes(source, source_binary, view),
                                          source["bufferViews"][view])
            item["bufferView"] = views[view]
            accessors[i] = len(doc["accessors"])
            doc["accessors"].append(item)
        return accessors[i]

    doc["animations"] = copy.deepcopy(source["animations"])
    for clip in doc["animations"]:
        for channel in clip["channels"]:
            target = channel["target"]
            target["node"] = mapping[target["node"]]
        for sampler in clip["samplers"]:
            for key in ("input", "output"):
                sampler[key] = motion_accessor(sampler[key])
    write_glb(output, doc, binary)
    print(f"Protagonist: {len(doc['meshes'])} replacement meshes, {len(joints)} bones, "
          f"{len(doc['animations'])} gameplay clips, {output.stat().st_size:,} bytes")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reference", type=Path, required=True)
    parser.add_argument("--components", type=Path, nargs="+", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    if args.output.resolve() in [path.resolve() for path in [args.reference, *args.components]]:
        parser.error("Choose a separate output file so every source can be reproduced.")
    with tempfile.TemporaryDirectory(prefix="underpass-hero-") as work:
        appearance = Path(work) / "appearance.glb"
        fit_components(args.reference, args.components, appearance)
        restore_gameplay_motion(args.reference, appearance, args.output)
