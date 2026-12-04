"""Author UNDERPASS camera-local equipment with Blender's Python runtime."""

import argparse
import math
import shutil
import sys
from dataclasses import dataclass
from math import cos, pi, radians, sin
from pathlib import Path
from tempfile import TemporaryDirectory

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

# Blender's --python runner does not put the script directory on sys.path.
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from glb_textures import split_embedded_pngs


SKIN_SIZE = (2048, 2048)
SKIN_CROP = (714, 1, 1169, 449)


@ dataclass
class EquipmentMaterials:
    """Shared Blender materials for the props and posed hands."""

    torch_coat: bpy.types.Material
    black_metal: bpy.types.Material
    steel: bpy.types.Material
    rubber: bpy.types.Material
    slide_mat: bpy.types.Material
    indicator: bpy.types.Material
    glow: bpy.types.Material
    lamp_off: bpy.types.Material
    reflector: bpy.types.Material
    matte_dark: bpy.types.Material
    mark: bpy.types.Material
    canvas: bpy.types.Material
    rib: bpy.types.Material
    thread: bpy.types.Material
    skin: bpy.types.Material


def load_hand(path):
    """Load the original source rig while keeping only its skinned hand."""
    bpy.ops.import_scene.gltf(filepath=str(path))
    rig = next(obj for obj in bpy.context.scene.objects if obj.type == 'ARMATURE')
    hand = next(obj for obj in bpy.context.scene.objects if obj.type == 'MESH' and obj.vertex_groups)
    wrist = rig.matrix_world @ rig.data.bones['hand_r'].head_local
    rig.hide_render = True
    hand.hide_render = True
    for obj in list(bpy.context.scene.objects):
        if obj not in (rig, hand):
            bpy.data.objects.remove(obj, do_unlink=True)
    return rig, hand, wrist


def mat(name, base, roughness, metal=0.0):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    material.diffuse_color = (*base, 1)
    shader = material.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = (*base, 1)
    shader.inputs['Roughness'].default_value = roughness
    shader.inputs['Metallic'].default_value = metal
    return material


def image_map(name, rgb, *, color=True):
    height, width, _ = rgb.shape
    img = bpy.data.images.new(name, width=width, height=height)
    img.colorspace_settings.name = 'sRGB' if color else 'Non-Color'
    rgba = np.concatenate([np.clip(rgb, 0.0, 1.0), np.ones((height, width, 1))], axis=2)
    img.pixels.foreach_set(rgba.astype('float32').ravel())
    img.pack()
    return img


def texture(material, image, socket='Base Color'):
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    tex = nodes.new('ShaderNodeTexImage')
    tex.image = image
    bsdf = nodes.get('Principled BSDF')
    if socket == 'Normal':
        normal = nodes.new('ShaderNodeNormalMap')
        normal.inputs['Strength'].default_value = 0.42
        links.new(tex.outputs['Color'], normal.inputs['Color'])
        links.new(normal.outputs['Normal'], bsdf.inputs[socket])
    else:
        links.new(tex.outputs['Color'], bsdf.inputs[socket])


def color_image(name, base, darkening):
    return image_map(name, np.array(base)[None, None, :] * darkening[:, :, None])


def make_materials(skin_path):
    size = 256
    rng = np.random.default_rng(416)
    u, v = np.meshgrid(np.arange(size) / size, np.arange(size) / size)
    grain = rng.normal(0, .026, (size, size))
    broad = 0.07 * np.sin(2 * pi * (u * 3.0 + .29 * np.sin(v * 2 * pi))) * np.cos(2 * pi * (v * 3 + u * 2))
    mottle = 0.028 * np.sin(2 * pi * (u * 19 + np.sin(v * 2 * pi * 3))) * np.cos(2 * pi * (v * 13 + u * 5))
    weave = .078 * sin(pi / 2) * np.sin(2 * pi * (u * 94 + v * 12)) * np.cos(2 * pi * v * 104) + .046 * np.sin(2 * pi * (v * 98 - u * 18))
    scuff = np.maximum(0, rng.normal(0, .12, (size, size)) - .31) * 1.65
    scuff *= .25 + .75 * (np.sin(2 * pi * (u * 7 + v * 3)) + 1) / 2
    scratch = np.zeros((size, size))
    for _ in range(96):
        x, y = rng.integers(0, size, 2)
        length = rng.integers(3, 50)
        alpha = rng.uniform(.06, .3)
        for r in range(length):
            scratch[(y + r) % size, (x + r // 9) % size] += alpha * (.3 + .7 * sin(pi * r / length))

    torch_coat = mat('Battered enamel • railway olive', (.20, .223, .168), .55, .46)
    texture(torch_coat, color_image('Enamel • abrasion', (.30, .32, .238), .98 + broad + mottle + grain * 2 + .70 * scratch + scuff * 2))
    black_metal = mat('Burnished charcoal metal', (.085, .086, .074), .50, .58)
    texture(black_metal, color_image('Oxide • abrasion', (.17, .162, .141), 1.0 + broad + mottle + grain * 1.8 + scratch + scuff * 2))
    steel = mat('Cold bright worn edges', (.21, .22, .205), .32, .58)
    texture(steel, color_image('Machined steel • streaks', (.25, .29, .285), 1.0 + broad + grain + scratch + .045 * np.cos(v * 2 * pi * 68)))
    rubber = mat('Fiber-reinforced grip', (.059, .06, .044), .84, .08)
    texture(rubber, color_image('Black stipple', (.111, .109, .092), 1.0 + broad + mottle + grain * 2.3 + scuff * 2))
    slide_mat = mat('Parkerized iron • rubbed', (.11, .105, .091), .49, .60)
    texture(slide_mat, color_image('Parkerized iron • wear', (.21, .219, .201), 1.0 + broad + mottle + grain * 1.5 + scratch * .5 + scuff * 1.5))
    indicator = mat('Vermilion inspector paint', (.62, .215, .06), .78)
    glow = mat('Glass-coated lamp face', (.36, .42, .41), .29, .42)
    lamp_off = mat('Lamp core • warm glass', (.64, .50, .28), .26, .36)
    reflector = mat('Fractured silver reflector', (.60, .59, .50), .21, .73)
    matte_dark = mat('Occluded interior', (.016, .018, .015), .96)
    mark = mat('Oxide-yellow technical marks', (.48, .41, .24), .69)
    canvas = mat('Twill • slate olive', (.12, .135, .098), .95)
    texture(canvas, color_image('Twill • worn bias weave', (.275, .280, .222), 1.0 + broad * 1.9 + weave + grain * 1.8 + mottle))
    rib = mat('Wool rib • smoke', (.081, .092, .068), .97)
    texture(rib, color_image('Cuff • wool ribs', (.185, .191, .159), 1.0 + broad + weave * .65 + grain * 1.9 + .062 * np.sin(u * 2 * pi * 72)))
    thread = mat('Cotton stitching • khaki', (.080, .068, .049), .89)
    skin = mat('Weathered human skin', (.39, .225, .156), .63)
    source_skin = bpy.data.images.load(str(skin_path))
    sw, sh = source_skin.size
    if (sw, sh) != SKIN_SIZE:
        raise ValueError(f"Expected the {SKIN_SIZE[0]}×{SKIN_SIZE[1]} MakeHuman source image: {skin_path}")
    source_pixels = np.empty(sw * sh * 4, dtype='float32')
    source_skin.pixels.foreach_get(source_pixels)
    left, bottom, right, top = SKIN_CROP
    crop = source_pixels.reshape(sh, sw, 4)[bottom:top, left:right, :3]
    gy, gx = np.mgrid[0:crop.shape[0], 0:crop.shape[1]]
    skin_noise = rng.normal(0, .014, crop.shape[:2])
    weathering = .017 * np.cos(gx * .075 + gy * .05) * np.sin(gy * .11) + .014 * np.sin(gx * .12 - gy * .09) * np.cos(gy * .081)
    final_skin = crop * np.array([.701, .687, .669])[None, None, :] + (skin_noise + weathering)[:, :, None]
    texture(skin, image_map('Hand albedo', final_skin))
    pores = .019 * np.sin(gx * 1.14 + gy * .38) * np.sin(gy * 1.05) + skin_noise * .65 + weathering * .55
    dx, dy = np.gradient(pores)
    texture(skin, image_map('Skin pores', np.dstack([.5 + dx * 2.4, .5 + dy * 2.4, np.ones_like(dx)]), color=False), 'Normal')
    return EquipmentMaterials(
        torch_coat=torch_coat,
        black_metal=black_metal,
        steel=steel,
        rubber=rubber,
        slide_mat=slide_mat,
        indicator=indicator,
        glow=glow,
        lamp_off=lamp_off,
        reflector=reflector,
        matte_dark=matte_dark,
        mark=mark,
        canvas=canvas,
        rib=rib,
        thread=thread,
        skin=skin,
    )


class Assembly:
    def __init__(self, directory):
        self.directory = directory
        self.objects = []

    def add(self, obj):
        self.objects.append(obj)
        return obj

    def export(self, basename):
        bpy.ops.object.select_all(action='DESELECT')
        for obj in self.objects:
            obj.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str(self.directory / f'{basename}.glb'), export_format='GLB',
                                  use_selection=True, export_yup=True, export_vertex_color='ACTIVE',
                                  export_texcoords=True, export_apply=True, export_animations=False)
        for obj in self.objects:
            bpy.data.objects.remove(obj, do_unlink=True)


def mesh_obj(assembly, name, verts, faces, material, corner_uv=None, smooth=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for p in mesh.polygons:
        p.use_smooth = smooth
    if corner_uv:
        layer = mesh.uv_layers.new()
        for i, coords in enumerate(corner_uv):
            layer.data[i].uv = coords
    obj.data.materials.append(material)
    return assembly.add(obj)


def bake(obj):
    original = obj.matrix_world.copy()
    dg = bpy.context.evaluated_depsgraph_get()
    result = bpy.data.meshes.new_from_object(obj.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    obj.modifiers.clear()
    obj.data = result
    obj.matrix_world = original


def group_mesh_parts(assembly, name, parts):
    bpy.ops.object.select_all(action='DESELECT')
    for part in parts:
        if part.modifiers:
            bake(part)
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    first = parts[0]
    first.name = name
    for p in parts[1:]:
        assembly.objects.remove(p)
    return first


def bevel(obj, amount, segments=3):
    modifier = obj.modifiers.new('Soft finished edges', 'BEVEL')
    modifier.width = amount
    modifier.segments = segments
    modifier.affect = 'EDGES'
    normals = obj.modifiers.new('Weighted surface normals', 'WEIGHTED_NORMAL')
    normals.keep_sharp = True
    return obj


def box(assembly, name, xyz, dimensions, material, radius=.002, rotate_y=0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=xyz, rotation=(0, rotate_y, 0))
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    if radius:
        bevel(obj, radius)
    return assembly.add(obj)


def lathe(assembly, name, profile, material, steps=40, center=(0, 0), caps=True):
    verts = []
    n = len(profile)
    for y, r in profile:
        for j in range(steps):
            a = 2 * pi * j / steps
            verts.append((center[0] + cos(a) * r, y, center[1] + sin(a) * r))
    faces = []
    uv = []
    for i in range(n - 1):
        for j in range(steps):
            k = (j + 1) % steps
            faces.append((i * steps + j, (i + 1) * steps + j, (i + 1) * steps + k, i * steps + k))
            uv.extend([(j / steps, i / (n - 1)), (j / steps, (i + 1) / (n - 1)), ((j + 1) / steps, (i + 1) / (n - 1)), ((j + 1) / steps, i / (n - 1))])
    if caps:
        faces.append(tuple(range(steps)))
        faces.append(tuple(range((n - 1) * steps, n * steps))[::-1])
        circle = [((cos(2 * pi * j / steps) + 1) * .5, (sin(2 * pi * j / steps) + 1) * .5) for j in range(steps)]
        uv.extend(circle)
        uv.extend(circle[::-1])
    obj = mesh_obj(assembly, name, verts, faces, material, uv, True)
    if caps:
        obj.data.polygons[-1].use_smooth = False
        obj.data.polygons[-2].use_smooth = False
    return obj


def beveled_ring(assembly, name, lower, upper, radius, material, thickness=.0017, steps=40):
    return lathe(assembly, name, [(lower, radius - thickness), (lower + thickness, radius), (upper - thickness, radius), (upper, radius - thickness)], material, steps, caps=False)


def label(assembly, name, words, loc, size, material, side=0):
    curve = bpy.data.curves.new(name, 'FONT')
    curve.body = words
    curve.size = size
    curve.extrude = .00006
    curve.align_x = 'CENTER'
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    if side:
        obj.rotation_euler = (pi / 2, 0, side * pi / 2)
    obj.data.materials.append(material)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.ops.object.convert(target='MESH')
    return assembly.add(obj)


def make_torch(directory, materials):
    a = Assembly(directory)
    lathe(a, 'Anodized housing', [(-.060, .0265), (-.059, .029), (-.054, .031), (-.049, .031), (-.045, .030), (.050, .030), (.064, .031), (.069, .032), (.078, .032), (.081, .028)], materials.torch_coat)
    lathe(a, 'Scalloped head', [(.052, .031), (.061, .031), (.066, .035), (.081, .044), (.088, .0455), (.120, .0455), (.126, .045), (.129, .042)], materials.black_metal, 64)
    lathe(a, 'Silver rim wear', [(.119, .0457), (.121, .046), (.124, .046), (.126, .0453)], materials.steel, 64, caps=False)
    lathe(a, 'Optical recess', [(.125, .045), (.130, .0439), (.131, .0388), (.125, .0376), (.106, .035), (.096, .010)], materials.reflector, 64, caps=False)
    lathe(a, 'Optical lens', [(.123, .0368), (.1237, .0372), (.126, .0371), (.1266, .035)], materials.glow, 64)
    bezel = lathe(a, 'Pearled center', [(.1266, .011), (.127, .0111), (.129, .0090)], materials.lamp_off, 40)
    bezel.name = 'LensCore'
    for y in [-.057, -.051, -.045, .086, .104, .111]:
        radius = .0316 if y < 0 else .0459
        beveled_ring(a, 'Machined collar', y - .0025, y + .0025, radius, materials.black_metal if y < 0 else materials.torch_coat, .001)
    beveled_ring(a, 'Anodized retaining collar', .072, .081, .0431, materials.torch_coat, .001)
    for i in range(10):
        phi = i * 2 * pi / 10
        x = .043 * cos(phi)
        z = .043 * sin(phi)
        box(a, 'Cooling slot', (x, .096, z), (.004, .017, .009), materials.rubber, .0012, rotate_y=-phi)
    for i in range(28):
        phi = i * 2 * pi / 28
        x = .0305 * cos(phi)
        z = .0305 * sin(phi)
        box(a, 'Grip splines', (x, -.009, z), (.0018, .062, .0016), materials.rubber, .00045, rotate_y=-phi)
    box(a, 'Switch base', (0, .038, .027), (.026, .035, .009), materials.black_metal, .0032)
    box(a, 'Rubber switch', (0, .040, .034), (.015, .018, .005), materials.rubber, .0024)
    box(a, 'Lamp state mark', (0, .041, .0364), (.004, .006, .001), materials.indicator, .00045)
    box(a, 'Enamel badge', (0, .057, .0314), (.032, .012, .0013), materials.black_metal, .0016)
    label(a, 'Workshop name', 'P-14   /   06', (0, .0549, .0324), .0051, materials.mark)
    group_mesh_parts(a, 'FlashlightHousing', [o for o in a.objects if o != bezel])
    a.export('flashlight')


def make_sidearm(directory, materials):
    a = Assembly(directory)
    fixed = []
    moving = []
    fixed.append(box(a, 'Prop frame', (0, .038, .005), (.044, .149, .021), materials.slide_mat, .0035))
    fixed.append(box(a, 'Front frame', (0, .097, .005), (.045, .032, .020), materials.black_metal, .003))
    # The grip and guard are the outer silhouette of a fictional, nonfunctional prop.
    grip = box(a, 'Raked furniture', (0, -.019, -.047), (.042, .047, .092), materials.rubber, .006)
    grip.rotation_euler.x = radians(-13)
    fixed.append(grip)
    fixed.append(box(a, 'Grip base', (0, -.028, -.092), (.044, .054, .009), materials.black_metal, .0028, rotate_y=.02))
    loop = [(-.012, -.009), (.063, -.007), (.070, -.019), (.060, -.047), (.046, -.058), (.011, -.057), (-.003, -.041)]
    for i, p in enumerate(loop):
        q = loop[(i + 1) % len(loop)]
        dy = q[0] - p[0]
        dz = q[1] - p[1]
        seg = box(a, 'Rounded guard', (0, (p[0] + q[0]) * .5, (p[1] + q[1]) * .5), (.016, math.hypot(dy, dz) + .0074, .0066), materials.black_metal, .0026)
        seg.rotation_euler.x = math.atan2(dz, dy)
        fixed.append(seg)
    for side in (-1, 1):
        panel = box(a, 'Chevron grip panel', (side * .019, -.019, -.047), (.005, .038, .067), materials.rubber, .0032)
        panel.rotation_euler.x = radians(-13)
        fixed.append(panel)
        for row in range(7):
            ridge = box(a, 'Embossed grip line', (side * .0223, -.018 + (row - 3) * .0014, -.025 - row * .0076), (.0018, .030, .0018), materials.steel if row == 3 else materials.black_metal, .00055)
            ridge.rotation_euler.x = radians(-8 + ((-1)**row) * 3)
            fixed.append(ridge)
        fixed.append(box(a, 'Bronze armorer stamp', (side * .0229, -.014, -.056), (.002, .005, .005), materials.indicator, .0014))
        fixed.append(box(a, 'Frame fastener', (side * .021, .002, -.003), (.003, .008, .008), materials.steel, .0026))
    moving.append(box(a, 'Chipped upper slide', (0, .043, .026), (.043, .150, .031), materials.slide_mat, .0045))
    moving.append(box(a, 'Crowned slide', (0, .043, .042), (.037, .147, .009), materials.black_metal, .0038))
    for side in (-1, 1):
        moving.append(box(a, 'Leading polished edge', (side * .018, .046, .0454), (.0011, .128, .0017), materials.steel, .00045))
        moving.append(box(a, 'Guide accent', (side * .0216, .074, .020), (.0015, .060, .0025), materials.black_metal, .0007))
        moving.append(box(a, 'Oxidized panel', (side * .0218, .066, .032), (.0017, .048, .013), materials.black_metal, .0015))
        for i in range(7):
            ribbing = box(a, 'Rear angled grooves', (side * .02145, -.022 + i * .0061, .029), (.0019, .0029, .021), materials.black_metal, .00055)
            ribbing.rotation_euler.x = radians(-16)
            moving.append(ribbing)
    moving.append(label(a, 'Left inspection imprint', 'P.14 / 009', (-.0227, .064, .0302), .0057, materials.mark, side=-1))
    moving.append(label(a, 'Right inspection imprint', 'P.14 / 009', (.0227, .064, .0302), .0057, materials.mark, side=1))
    moving.append(lathe(a, 'Recessed muzzle surround', [(.117, .016), (.121, .0157), (.124, .0147), (.1243, .012), (.120, .0098), (.111, .0082)], materials.steel, 40, (0, .026), False))
    moving.append(lathe(a, 'Muzzle recess', [(.110, .0097), (.111, .0097)], materials.matte_dark, 40, (0, .026)))
    moving.append(box(a, 'Sight blade', (0, .104, .051), (.007, .011, .009), materials.black_metal, .0015))
    moving.append(box(a, 'Paint on blade', (0, .099, .054), (.003, .0018, .0035), materials.mark, .00065))
    moving.append(box(a, 'Rear sight shoe', (0, -.022, .0497), (.029, .016, .006), materials.black_metal, .0015))
    for side in (-1, 1):
        moving.append(box(a, 'Rear sight ear', (side * .012, -.026, .0537), (.006, .012, .009), materials.black_metal, .00135))
        moving.append(box(a, 'Aged rear sight paint', (side * .012, -.032, .0556), (.0028, .001, .0028), materials.mark, .0007))
    group_mesh_parts(a, 'SidearmFrame', fixed)
    slide = group_mesh_parts(a, 'Slide', moving)
    bpy.context.view_layer.objects.active = slide
    bpy.ops.object.select_all(action='DESELECT')
    slide.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    a.export('sidearm')


def hand_pose(a, source, skin, name, curls, thumb, target, angle, mirrored=False, scale=1.0):
    """Bake the skinned source into one camera-local mesh."""
    rig, hand, wrist = source
    sw, sh = SKIN_SIZE
    left, bottom, right, top = SKIN_CROP
    for bone in rig.pose.bones:
        bone.rotation_mode = 'XYZ'
        bone.rotation_euler = (0, 0, 0)
    for digit, values in curls.items():
        for i, flex in enumerate(values, 1):
            rig.pose.bones[f'{digit}_{i:02d}_r'].rotation_euler.z = radians(flex)
    for i, angles in enumerate(thumb, 1):
        rig.pose.bones[f'thumb_{i:02d}_r'].rotation_euler = tuple(radians(x) for x in angles)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    evaluated = hand.evaluated_get(dg)
    data = bpy.data.meshes.new_from_object(evaluated, preserve_all_data_layers=True, depsgraph=dg)
    if data.color_attributes:
        for attr in list(data.color_attributes):
            data.color_attributes.remove(attr)
    data.materials.clear()
    data.materials.append(skin)
    for loop in data.uv_layers.active.data:
        loop.uv = ((loop.uv.x * sw - left) / (right - left), (loop.uv.y * sh - bottom) / (top - bottom))
    if isinstance(angle, Matrix):
        pose_mat = angle
    else:
        pose_mat = Matrix.Rotation(radians(angle[0]), 3, 'X') @ Matrix.Rotation(radians(angle[1]), 3, 'Y') @ Matrix.Rotation(radians(angle[2]), 3, 'Z')
    if mirrored:
        pose_mat = Matrix.Diagonal(Vector((-1, 1, 1))) @ pose_mat
    wrist_point = Vector(target)
    for v in data.vertices:
        v.co = wrist_point + pose_mat @ ((hand.matrix_world @ v.co - wrist) * scale)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    if mirrored:
        bm = bmesh.new()
        bm.from_mesh(data)
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
        bm.to_mesh(data)
        bm.free()
    for poly in data.polygons:
        poly.use_smooth = True
    a.add(obj)


def build_cloth(a, materials, name, wrist, bend, back):
    """Sweep an elliptical, folded canvas sleeve from wrist to upper arm."""
    w = Vector(wrist)
    bend = Vector(bend)
    back = Vector(back)
    direction = (bend - w).normalized()
    shoulder = (back - bend).normalized()
    normal = direction.cross(Vector((0, 0, 1))).normalized()
    up = direction.cross(normal).normalized()
    shoulder_normal = shoulder.cross(Vector((0, 0, 1))).normalized()
    shoulder_up = shoulder.cross(shoulder_normal).normalized()
    sections = [(-.010, .029, .023), (.000, .031, .024), (.010, .034, .028), (.016, .036, .030),
              (.019, .037, .031), (.029, .039, .032), (.041, .042, .032), (.057, .045, .035),
              (.069, .043, .034), (.084, .049, .037), (.102, .046, .037), (.112, .047, .039),
              (.14, .054, .041), (.177, .049, .044), (.21, .056, .048), (.254, .06, .052), (.30, .064, .054)]
    steps = 48
    dist = (bend - w).length
    ring_vertices = []
    for i, (length, wide, tall) in enumerate(sections):
        center = w + direction * min(length, dist) + shoulder * max(0, length - dist)
        if length >= dist:
            across = shoulder_normal
            top = shoulder_up
        else:
            across = normal
            top = up
        for n in range(steps):
            t = 2 * pi * n / steps
            fold = .0027 * sin(t * 7 + i * .61) + .0028 * cos(t * 4 - i * .74) + .00125 * sin(t * 13 + i * .88)
            shift = .0016 * cos(i * .85 + t * 2)
            point = center + across * cos(t) * (wide + fold) + top * sin(t) * (tall + fold) + Vector((0, 0, shift))
            ring_vertices.append(tuple(point))
    faces = []
    uv = []
    for i in range(len(sections) - 1):
        for n in range(steps):
            m = (n + 1) % steps
            faces.append((i * steps + n, i * steps + m, (i + 1) * steps + m, (i + 1) * steps + n))
            uv.extend([(n / steps, i * .22), ((n + 1) / steps, i * .22), ((n + 1) / steps, (i + 1) * .22), (n / steps, (i + 1) * .22)])
    obj = mesh_obj(a, name, ring_vertices, faces, materials.canvas, uv, True)
    obj.data.materials.append(materials.rib)
    obj.data.materials.append(materials.thread)
    for p in obj.data.polygons:
        if p.index < steps * 3:
            p.material_index = 1
        elif p.index < steps * 4 and p.index % 3 == 0:
            p.material_index = 2
        elif p.index % steps == 10 and p.index // steps % 3 != 0:
            p.material_index = 2
    poly = obj.modifiers.new('Natural rolled fabric folds', 'SUBSURF')
    poly.levels = 1


def basis(bone_direction, palm_direction):
    y = Vector(bone_direction).normalized()
    v = Vector(palm_direction)
    z = (v - y * v.dot(y)).normalized()
    return Matrix((y.cross(z), y, z)).transposed()


def make_grips(directory, source, materials):
    torch_orientation = basis((-.86, .19, -.49), (-.47, .14, .88))
    sidearm_orientation = basis((-.45, .866, .105), (-.865, -.426, -.184))
    torch_curl = {'index':(37, 62, 25), 'middle':(42, 69, 29), 'ring':(47, 68, 32), 'pinky':(54, 70, 34)}
    torch_thumb = ((5, -21, 29), (0, 9, 57), (0, 7, 28))
    for mirrored in (False, True):
        a = Assembly(directory)
        name = 'left' if mirrored else 'right'
        hand_base = (.099, -.005, .002)
        sign = -1 if mirrored else 1
        hand_pose(a, source, materials.skin, 'GrippingHand', torch_curl, torch_thumb, (sign * hand_base[0], hand_base[1], hand_base[2]), torch_orientation, mirrored, .96)
        build_cloth(a, materials, 'GatheredCanvasSleeve', (sign * .099, -.007, .002), (sign * .196, -.137, -.081), (sign * .273, -.240, -.139))
        a.export(f'torch_grip_{name}')


    a = Assembly(directory)
    sidearm_curl = {'index':(6, 3, 2), 'middle':(51, 76, 36), 'ring':(57, 73, 40), 'pinky':(60, 64, 43)}
    sidearm_thumb = ((4, -20, 18), (0, 16, 51), (0, 7, 22))
    hand_pose(a, source, materials.skin, 'SidearmHand', sidearm_curl, sidearm_thumb, (.077, -.067, -.083), sidearm_orientation, False, .92)
    build_cloth(a, materials, 'GatheredCanvasSleeve', (.077, -.070, -.083), (.159, -.195, -.173), (.21, -.297, -.227))
    a.export('sidearm_grip')


    a = Assembly(directory)
    reach_curl = {'index':(5, 8, 4), 'middle':(8, 16, 10), 'ring':(14, 23, 15), 'pinky':(26, 32, 25)}
    reach_thumb = ((0, -8, 16), (0, 9, 27), (0, 6, 12))
    hand_pose(a, source, materials.skin, 'OpenHand', reach_curl, reach_thumb, (0, 0, 0), (5, -9, 4), True, .96)
    build_cloth(a, materials, 'GatheredCanvasSleeve', (0, -.002, -.001), (-.046, -.135, -.091), (-.082, -.233, -.142))
    a.export('reach')


def parse_args():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--hand', required=True, type=Path, help='Innerscene hand-posable.glb')
    parser.add_argument('--skin', required=True, type=Path, help='MakeHuman diffuse skin PNG')
    parser.add_argument('--output-dir', required=True, type=Path, help='Destination for GLBs and shared textures')
    script_args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    args = parser.parse_args(script_args)
    for path in (args.hand, args.skin):
        if not path.is_file():
            parser.error(f'Input file does not exist: {path}')
    return args


def main():
    args = parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    hand = load_hand(args.hand.resolve())
    materials = make_materials(args.skin.resolve())

    with TemporaryDirectory(prefix='underpass-equipment-') as work:
        raw = Path(work) / 'embedded'
        final = Path(work) / 'shared'
        raw.mkdir()
        final.mkdir()
        make_grips(raw, hand, materials)
        make_torch(raw, materials)
        make_sidearm(raw, materials)
        split_embedded_pngs(raw, final)
        shutil.copytree(final, args.output_dir, dirs_exist_ok=True)

    print(f'Built six equipment GLBs and shared textures in {args.output_dir.resolve()}')


if __name__ == '__main__':
    main()
