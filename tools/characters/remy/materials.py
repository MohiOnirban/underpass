"""Retain the embedded Remy textures in game-ready glTF materials."""

from pathlib import Path
import subprocess

import bpy
import numpy as np

MATERIALS = {
    "Bodymat": ("Remy Skin", None),
    "Bottommat": ("Remy Bottoms", None),
    "Eyelashmat": ("Remy Lashes", 0.28),
    "Hairmat": ("Remy Hair", 0.32),
    "Shoesmat": ("Remy Shoes", None),
    "Topmat": ("Remy Top", None),
}


def source_map(principled, socket):
    link = principled.inputs[socket].links[0]
    return link.from_node.image


def packed_source(image, folder):
    if not image.packed_file:
        raise ValueError(f"The FBX did not embed {image.name}")
    path = folder / (image.name + ".png")
    path.write_bytes(bytes(image.packed_file.data))
    return path


def transcode(*args):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *map(str, args)], check=True)


def alpha_texture(diffuse, opacity, folder):
    color = packed_source(diffuse, folder)
    mask = packed_source(opacity, folder)
    output = folder / f"{diffuse.name}_RGBA.png"
    texels = np.empty(opacity.size[0] * opacity.size[1] * 4, dtype=np.float32)
    opacity.pixels.foreach_get(texels)
    alpha = texels[3::4]
    channel = "alphaextract" if np.ptp(alpha) > 0.1 else "format=gray"
    transcode("-i", color, "-i", mask, "-filter_complex_threads", "1", "-filter_complex",
              f"[1:v]{channel}[mask];[0:v][mask]alphamerge,format=rgba",
              "-frames:v", "1", "-update", "1", output)
    result = bpy.data.images.load(str(output), check_existing=True)
    result.pack()
    return result


def roughness_texture(gloss, folder):
    source = packed_source(gloss, folder)
    destination = folder / f"{gloss.name.replace('Gloss', 'Roughness')}.png"
    transcode("-i", source, "-vf", "format=gray,negate", "-frames:v", "1", "-update", "1", destination)
    result = bpy.data.images.load(str(destination), check_existing=True)
    result.colorspace_settings.name = "Non-Color"
    result.pack()
    return result


def finish_materials(materials, folder: Path):
    cutoffs = {}
    for material in materials:
        name, cutoff = MATERIALS[material.name]
        tree = material.node_tree
        shader = next(node for node in tree.nodes if node.type == "BSDF_PRINCIPLED")
        roughness = shader.inputs["Roughness"]
        roughness.links[0].from_node.image = roughness_texture(source_map(shader, "Roughness"), folder)
        shader.inputs["Metallic"].default_value = 0.0
        if cutoff is not None:
            diffuse = shader.inputs["Base Color"].links[0].from_node
            opacity = source_map(shader, "Alpha")
            diffuse.image = alpha_texture(diffuse.image, opacity, folder)
            tree.links.remove(shader.inputs["Alpha"].links[0])
            tree.links.new(diffuse.outputs["Alpha"], shader.inputs["Alpha"])
            material.use_backface_culling = False
            cutoffs[name] = cutoff
        material.name = name
    return cutoffs
