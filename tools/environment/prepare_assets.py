#!/usr/bin/env python3
"""Build the UNDERPASS environment assets from pinned, redistributable sources."""

import argparse
import hashlib
import itertools
import json
import struct
import subprocess
import tempfile
from pathlib import Path
from urllib.request import Request, urlopen


TOOL_DIR = Path(__file__).resolve().parent


def load_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def prepare_source(source, entry, download):
    path = source / entry["file"]
    expected = entry["sha256"]
    if path.is_file() and sha256(path.read_bytes()) == expected:
        return
    if not download:
        raise ValueError(f"Missing source or SHA-256 mismatch: {path}. Restore it or pass --download.")
    request = Request(entry["url"], headers={"User-Agent": "UNDERPASS game CC0 asset maintenance"})
    with urlopen(request, timeout=30) as response:
        data = response.read()
    if sha256(data) != expected:
        raise ValueError(f"Downloaded bytes for {path.name} differ from the pinned source: {entry['url']}")
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as temp:
        temp_path = Path(temp.name)
        temp.write(data)
    temp_path.replace(path)


def resize_jpeg(sips, source, destination, limit, quality):
    destination.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [sips, "-s", "format", "jpeg", "-s", "formatOptions", str(quality),
         "-Z", str(limit), str(source), "--out", str(destination)],
        check=True,
        capture_output=True,
    )


def rotate_point(quaternion, point):
    x, y, z, w = quaternion
    a, b, c = point
    m = 2 * (y * c - z * b)
    n = 2 * (z * a - x * c)
    o = 2 * (x * b - y * a)
    return (a + w * m + y * o - z * n, b + w * n + z * m - x * o, c + w * o + x * n - y * m)


def recenter_nodes(document, nodes):
    points = []
    for node in nodes:
        scale = node.get("scale", [1, 1, 1])
        rotation = node.get("rotation", [0, 0, 0, 1])
        translation = node.get("translation", [0, 0, 0])
        for primitive in document["meshes"][node["mesh"]]["primitives"]:
            positions = document["accessors"][primitive["attributes"]["POSITION"]]
            bounds = zip(positions["min"], positions["max"])
            for corner in itertools.product(*bounds):
                rotated = rotate_point(rotation, [value * factor for value, factor in zip(corner, scale)])
                points.append([value + offset for value, offset in zip(rotated, translation)])
    low = [min(point[axis] for point in points) for axis in range(3)]
    high = [max(point[axis] for point in points) for axis in range(3)]
    origin = [(low[0] + high[0]) / 2, low[1], (low[2] + high[2]) / 2]
    for node in nodes:
        node["translation"] = [value - offset for value, offset in zip(node.get("translation", [0, 0, 0]), origin)]


def matches_node(name, selection):
    if "exact" in selection:
        return name == selection["exact"]
    if "suffix" in selection:
        return name.endswith(selection["suffix"])
    if "contains" in selection:
        return selection["contains"] in name
    return True


def material_texture_slots(material):
    pbr = material["pbrMetallicRoughness"]
    return [layer[key] for layer, keys in (
        (pbr, ("baseColorTexture", "metallicRoughnessTexture")),
        (material, ("normalTexture", "occlusionTexture", "emissiveTexture")),
    ) for key in keys if key in layer]


def select_prop(document, recipe):
    nodes = [node for node in document["nodes"] if matches_node(node["name"], recipe.get("node", {}))]
    if not nodes:
        raise ValueError(f"No glTF nodes match {recipe['asset']} selection {recipe.get('node')}")
    if recipe.get("reset_rotation"):
        for node in nodes:
            node["rotation"] = [0, 0, 0, 1]
    recenter_nodes(document, nodes)
    mesh_ids = sorted({node["mesh"] for node in nodes})
    meshes = [document["meshes"][index] for index in mesh_ids]
    material_ids = sorted({primitive["material"] for mesh in meshes for primitive in mesh["primitives"]})
    materials = [document["materials"][index] for index in material_ids]

    if recipe.get("amber_glass"):
        for material in materials:
            if "glass" in material.get("name", ""):
                material["alphaMode"] = "BLEND"
                material["doubleSided"] = False
                material["pbrMetallicRoughness"]["baseColorFactor"] = [0.95, 0.83, 0.62, 0.17]
                material["pbrMetallicRoughness"]["roughnessFactor"] = 0.5
                material.get("extensions", {}).pop("KHR_materials_transmission", None)

    texture_slots = [slot for material in materials for slot in material_texture_slots(material)]
    texture_ids = sorted({slot["index"] for slot in texture_slots})
    textures = [document["textures"][index] for index in texture_ids]
    image_ids = sorted({texture["source"] for texture in textures})
    images = [document["images"][index] for index in image_ids]

    for node in nodes:
        node["mesh"] = mesh_ids.index(node["mesh"])
    for mesh in meshes:
        for primitive in mesh["primitives"]:
            primitive["material"] = material_ids.index(primitive["material"])
    for slot in texture_slots:
        slot["index"] = texture_ids.index(slot["index"])
    for texture in textures:
        texture["source"] = image_ids.index(texture["source"])

    document.update(nodes=nodes, meshes=meshes, materials=materials, images=images, textures=textures,
                    scenes=[{"nodes": list(range(len(nodes)))}], scene=0)


def build_prop(source, destination, recipe, sips):
    asset = recipe["asset"]
    folder = source / asset
    document = load_json(folder / (asset + ".gltf"))
    select_prop(document, recipe)
    if len(document["buffers"]) != 1:
        raise ValueError(f"Expected one geometry buffer for {asset}")
    geometry = document["buffers"][0]
    binary = bytearray((folder / geometry["uri"]).read_bytes())

    limit = recipe.get("max_pixels", 1024)
    with tempfile.TemporaryDirectory(prefix="underpass-prop-") as temporary:
        for picture in document["images"]:
            image = folder / picture.pop("uri")
            if limit < 1024:
                reduced = Path(temporary) / image.name
                resize_jpeg(sips, image, reduced, limit, "best")
                image = reduced
            image_bytes = image.read_bytes()
            binary.extend(b"\x00" * (-len(binary) % 4))
            picture["bufferView"] = len(document["bufferViews"])
            picture["mimeType"] = "image/jpeg"
            document["bufferViews"].append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(image_bytes)})
            binary.extend(image_bytes)

    del geometry["uri"]
    geometry["byteLength"] = len(binary)
    payload = json.dumps(document, separators=(",", ":")).encode("utf-8")
    payload += b" " * (-len(payload) % 4)
    binary.extend(b"\x00" * (-len(binary) % 4))
    destination.parent.mkdir(parents=True, exist_ok=True)
    with destination.open("wb") as stream:
        stream.write(struct.pack("<4sII", b"glTF", 2, 28 + len(payload) + len(binary)))
        stream.write(struct.pack("<I4s", len(payload), b"JSON"))
        stream.write(payload)
        stream.write(struct.pack("<I4s", len(binary), b"BIN\x00"))
        stream.write(binary)


def build_asset(kind, name, recipe, args):
    if kind == "props":
        output = args.output / "props" / (name + ".glb")
        build_prop(args.source, output, recipe, args.sips)
        return
    directory = args.output / "materials" / name
    if kind == "photos":
        directory.mkdir(parents=True, exist_ok=True)
        subprocess.run(
            [args.ffmpeg, "-hide_banner", "-loglevel", "error", "-y", "-i", str(args.source / recipe["source"]),
             "-vf", recipe["filter"], "-frames:v", "1", "-q:v", "3", str(directory / "color.jpg")],
            check=True,
            capture_output=True,
        )
        return
    for name_of_map in recipe.get("maps", ["color", "normal", "arm"]):
        image = name_of_map + ".jpg"
        resize_jpeg(args.sips, args.source / name / image, directory / image, recipe["max_pixels"], 88)


def main():
    recipes = load_json(TOOL_DIR / "recipes.json")
    sources = load_json(TOOL_DIR / "sources.json")
    targets = {name: (kind, recipe) for kind, group in recipes.items() for name, recipe in group.items()}
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, type=Path, help="directory of raw source files")
    parser.add_argument("--output", required=True, type=Path, help="destination with materials/ and props/")
    parser.add_argument("--asset", action="append", choices=sorted(targets),
                        help="runtime asset name, repeat to select several; default is all")
    parser.add_argument("--download", action="store_true", help="fetch missing originals from pinned URLs")
    parser.add_argument("--sips", default="/usr/bin/sips")
    parser.add_argument("--ffmpeg", default="ffmpeg")
    args = parser.parse_args()
    selected = dict.fromkeys(args.asset or targets)
    source_names = {targets[name][1].get("asset", name) for name in selected}

    try:
        for name in sorted(source_names):
            for entry in sources[name]:
                prepare_source(args.source, entry, args.download)
        for name in selected:
            kind, recipe = targets[name]
            build_asset(kind, name, recipe, args)
            print(f"Built {kind}/{name}")
    except subprocess.CalledProcessError as exc:
        parser.exit(1, f"{exc}\n{(exc.stderr or b'').decode(errors='replace')}\n")
    except (OSError, ValueError) as exc:
        parser.exit(1, f"{exc}\n")


if __name__ == "__main__":
    main()
