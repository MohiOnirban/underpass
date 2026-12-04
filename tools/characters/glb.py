"""Read embedded GLB maps and replace them without touching mesh or rig data."""

import json
import struct
import subprocess

import numpy as np


TYPES = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
COMPONENTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
STRUCTURAL_KEYS = ("scenes", "nodes", "meshes", "skins", "animations", "accessors")


def read_glb(path):
    data = path.read_bytes()
    magic, version, length = struct.unpack_from("<4sII", data)
    if magic != b"glTF" or version != 2 or length != len(data):
        raise ValueError(f"Invalid GLB 2.0 file: {path}")
    json_length, json_type = struct.unpack_from("<I4s", data, 12)
    bin_offset = 20 + json_length
    bin_length, bin_type = struct.unpack_from("<I4s", data, bin_offset)
    if json_type != b"JSON" or bin_type != b"BIN\0" or bin_offset + 8 + bin_length != length:
        raise ValueError(f"Expected a GLB with embedded buffers: {path}")
    document = json.loads(data[20:bin_offset])
    return document, bytearray(data[bin_offset + 8 :])


def write_glb(path, document, buffer):
    document["buffers"][0]["byteLength"] = len(buffer)
    header = json.dumps(document, ensure_ascii=True, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    buffer += b"\0" * (-len(buffer) % 4)
    data = struct.pack("<4sII", b"glTF", 2, 28 + len(header) + len(buffer))
    data += struct.pack("<I4s", len(header), b"JSON") + header
    data += struct.pack("<I4s", len(buffer), b"BIN\0") + buffer
    path.write_bytes(data)


def accessor(document, buffer, index):
    item = document["accessors"][index]
    view = document["bufferViews"][item["bufferView"]]
    dtype = np.dtype(TYPES[item["componentType"]])
    components = COMPONENTS[item["type"]]
    return np.ndarray(
        shape=(item["count"], components),
        buffer=buffer,
        dtype=dtype,
        offset=item.get("byteOffset", 0) + view.get("byteOffset", 0),
        strides=(view.get("byteStride", dtype.itemsize * components), dtype.itemsize),
    ).copy()


def view_bytes(document, buffer, index):
    view = document["bufferViews"][index]
    start = view.get("byteOffset", 0)
    return buffer[start : start + view["byteLength"]]


def read_texture(document, buffer, texture_index, *, size, ffmpeg):
    image_index = document["textures"][texture_index]["source"]
    image = document["images"][image_index]
    raw = view_bytes(document, buffer, image["bufferView"])
    rgb = transcode(
        ffmpeg,
        ["-i", "pipe:0", "-vf", f"scale={size}:{size}:flags=bicubic", "-pix_fmt", "rgb24", "-f", "rawvideo"],
        raw,
    )
    return np.frombuffer(rgb, dtype=np.uint8).reshape((size, size, 3)).astype(np.float32) / 255


def append_image(document, buffer, name, pixels, *, ffmpeg):
    height, width, _ = pixels.shape
    rgb = np.clip(255 * pixels + 0.5, 0, 255).astype(np.uint8)
    image = transcode(
        ffmpeg,
        ["-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{width}x{height}", "-i", "pipe:0", "-c:v", "png", "-f", "image2pipe"],
        rgb.tobytes(),
    )
    buffer.extend(b"\0" * (-len(buffer) % 4))
    document["bufferViews"].append({"buffer": 0, "byteOffset": len(buffer), "byteLength": len(image)})
    buffer.extend(image)
    document["images"].append({"name": name, "mimeType": "image/png", "bufferView": len(document["bufferViews"]) - 1})
    document["textures"].append({"source": len(document["images"]) - 1})
    return len(document["textures"]) - 1


def transcode(ffmpeg, arguments, data):
    command = [ffmpeg, "-v", "error", "-threads", "2", *arguments, "-frames:v", "1", "pipe:1"]
    result = subprocess.run(command, input=data, capture_output=True)
    if result.returncode:
        raise RuntimeError(result.stderr.decode(errors="replace").strip())
    return result.stdout


def material_map_paths(value):
    if isinstance(value, dict):
        for key, child in value.items():
            if key.endswith("Texture") and isinstance(child, dict) and "index" in child:
                yield child
            else:
                yield from material_map_paths(child)
    elif isinstance(value, list):
        for child in value:
            yield from material_map_paths(child)


def buffer_view_indices(value):
    if isinstance(value, dict):
        for key, child in value.items():
            if key == "bufferView":
                yield child
            else:
                yield from buffer_view_indices(child)
    elif isinstance(value, list):
        for child in value:
            yield from buffer_view_indices(child)


def compact_images(document, buffer, *, ffmpeg):
    """Drop replaced image data and retain accessor indices, including sparse morphs."""
    references = list(material_map_paths(document["materials"]))
    textures = sorted({reference["index"] for reference in references})
    images = sorted({document["textures"][index]["source"] for index in textures})
    texture_indices = {old: new for new, old in enumerate(textures)}
    image_indices = {old: new for new, old in enumerate(images)}
    for reference in references:
        reference["index"] = texture_indices[reference["index"]]
    document["textures"] = [document["textures"][index] for index in textures]
    document["images"] = [document["images"][index] for index in images]
    for texture in document["textures"]:
        texture["source"] = image_indices[texture["source"]]

    image_views = {image["bufferView"]: image["name"] for image in document["images"]}
    active_views = set(buffer_view_indices(document))
    packed = bytearray()
    for index, view in enumerate(document["bufferViews"]):
        if index not in active_views:
            document["bufferViews"][index] = {"buffer": 0, "byteOffset": 0, "byteLength": 4}
            continue
        data = view_bytes(document, buffer, index)
        name = image_views.get(index, "")
        if name.endswith(("eye_detail", "photo_skin_normal")):
            size = 512 if name.endswith("eye_detail") else 1024
            data = transcode(
                ffmpeg,
                ["-i", "pipe:0", "-vf", f"scale={size}:{size}:flags=lanczos", "-c:v", "png", "-f", "image2pipe"],
                data,
            )
        packed.extend(b"\0" * (-len(packed) % 4))
        view["byteOffset"], view["byteLength"] = len(packed), len(data)
        packed.extend(data)
    return packed


def verify_structure(original, source_buffer, document, output_buffer):
    if any(original[key] != document[key] for key in STRUCTURAL_KEYS):
        raise ValueError("A material pass changed the scene, mesh, or animation structure.")
    for index in set(buffer_view_indices(document["accessors"])):
        if view_bytes(original, source_buffer, index) != view_bytes(document, output_buffer, index):
            raise ValueError(f"A material pass changed geometry or animation data in buffer view {index}.")
