"""Fit CC0 modular apartment masonry, frames and cornices to a damaged street corner.

Run with Blender --background --python tools/build_apartments.py -- path/to/modules.gltf
Use the original 1K glTF from Poly Haven with its external maps.
"""
import math
from pathlib import Path
import sys
import bpy

source = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(source))
modules = {obj.name: obj for obj in bpy.context.scene.objects}
parts = []


def place(model, x, depth, height, angle=0):
    part = modules[model].copy()
    bpy.context.collection.objects.link(part)
    part.location = (x, depth, height)
    part.rotation_euler.z += angle
    parts.append(part)


def elevation(bays, heights, origin, angle, street):
    cos, sin = math.cos(angle), math.sin(angle)
    for bay in range(bays):
        x = origin[0] + 3 * (bay + 1) * cos
        y = origin[1] + 3 * (bay + 1) * sin
        stories = heights[bay]
        for floor in range(stories):
            bottom = floor * 3
            style = ["window_centered_double_02", "window_offset_small_02", "window_centered_small_01"][(bay + floor) % 3]
            door = street and floor == 0 and bay == 1
            style = "door_centered_large_01" if door else style
            place("wall_" + style, x, y, bottom, angle)
            # The uppermost rooms have lost several window frames and sections of coping.
            if floor < 2 or (bay + floor) % 4:
                place(style, x, y, bottom, angle)
            if floor == 0 and not door:
                place("dado_standard_standard_01", x, y, bottom, angle)
            if floor > 0:
                place("cornice_standard_standard_01", x, y, bottom - 0.18, angle)
        if stories >= 3 or bay % 2 == 0:
            place("crown_standard_standard_01", x, y, stories * 3, angle)

# Positive glTF Z is the street side. Return the shell around two corners so the
# silhouette works when seen obliquely from the southern and northern stairs.
elevation(5, [3, 3, 4, 4, 3], (-7.5, 0), 0, True)
elevation(3, [3, 2, 2], (7.5, 0), math.pi / 2, False)
elevation(3, [2, 2, 3], (-7.5, 9), -math.pi / 2, False)
elevation(5, [2, 2, 2, 3, 2], (7.5, 9), math.pi, False)
# A real interior behind unglazed windows keeps them in shadow. Upper floors
# end short of the damaged corners so a little sky still shows through the ruins.
soot = bpy.data.materials.new("Smoke-stained interior")
soot.diffuse_color = (0.12, 0.091, 0.071, 1.0)
for location, dimensions in [
        ((0, 4.7, 4.35), (13.2, 0.19, 8.7)),
        ((-1.6, 4.5, 4.35), (0.20, 7.9, 8.7)),
        ((3.1, 4.5, 5.7), (0.16, 7.8, 11.4)),
        ((0, 4.5, 3.0), (14.9, 8.94, 0.16)),
        ((0, 4.5, 6.0), (14.9, 8.94, 0.16)),
        ((1.8, 3.7, 9.0), (10.3, 7.35, 0.15))]:
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    slab = bpy.context.object
    slab.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    slab.data.materials.append(soot)
    parts.append(slab)
bpy.ops.object.select_all(action="DESELECT")
for part in parts:
    part.select_set(True)
parts[0].data = parts[0].data.copy()
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
shell = bpy.context.view_layer.objects.active
shell.name = "Evacuated residential block"
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
target = Path(__file__).resolve().parents[1] / "core" / "street_art" / "orrel_apartments.glb"
bpy.ops.export_scene.gltf(filepath=str(target), use_selection=True, export_format="GLB",
                          export_animations=False, export_cameras=False, export_lights=False)
