"""Bake rest-space wear into the combat cast's original UVs."""

import numpy as np

from glb import append_image, read_texture
from image_math import gaussian, linear_to_srgb, mix, smooth, srgb_to_linear
from wardrobe import SIZE, raster_rest


def layer(doc, buf, material, ffmpeg):
    index = doc['materials'].index(material)
    primitive = next(part for mesh in doc['meshes'] for part in mesh['primitives'] if part.get('material') == index)
    pbr = material['pbrMetallicRoughness']
    color = read_texture(doc, buf, pbr['baseColorTexture']['index'], size=SIZE, ffmpeg=ffmpeg)
    coords, valid = raster_rest(doc, buf, primitive)
    return pbr, color, coords, valid


def trace(doc, buf, name, texture, ffmpeg):
    return {'index': append_image(doc, buf, name, texture, ffmpeg=ffmpeg)}


def portrait_finish(role, doc, buf, materials, height, ffmpeg):
    pbr, albedo, coordinates, valid = layer(doc, buf, materials['Skin'], ffmpeg)
    x, y, z, _, _, nz = np.moveaxis(coordinates, -1, 0)
    face_y = y / height
    side = np.abs(x)
    inside_face = valid * smooth(0.035, 0.091, z) * smooth(0.102, 0.076, side)
    pale = smooth(0.861, 0.880, face_y) * smooth(0.945, 0.912, face_y) * inside_face
    noise = np.random.default_rng(430 + int(height * 100)).random(x.shape, dtype=np.float32)
    spot = 0.5 + 0.5 * np.sin(x * 314 + y * 287 + z * 113 + 1.6 * np.sin(z * 374 - y * 159))
    blotch = (0.5 + 0.5 * np.sin(x * 79 - z * 56 + 1.3 * np.sin(38 * y))) * pale
    albedo *= 1.0 - (0.07 * blotch * (spot * 0.55 + noise * 0.45))[..., None]
    # Grow separate cheek, jaw, and moustache fields around the lips.
    upper = 0.882 + 0.018 * smooth(0.024, 0.058, side)
    upper += 0.0026 * np.sin(124 * x + 28 * y)
    lower = (0.857 if role == 'heavy' else 0.862) + 0.008 * smooth(0.024, 0.068, side)
    beard = smooth(lower - 0.005, lower + 0.007, face_y)
    beard *= smooth(upper + 0.004, upper - 0.004, face_y)
    mouth = gaussian((x + 0.001) / 0.030) * gaussian((face_y - 0.883) / 0.0085)
    moustache = gaussian((face_y - 0.898 + 0.072 * side) / 0.0036) * smooth(0.046, 0.019, side)
    whiskers = smooth(0.17, 0.86, noise)
    beard = (beard * (1.0 - 0.94 * mouth) + 0.50 * moustache) * inside_face
    density = {'civilian': 0.17, 'standard': 0.61, 'heavy': 0.79}[role]
    pigment = {
        'civilian': (0.20, 0.148, 0.118),
        'standard': (0.15, 0.117, 0.093),
        'heavy': (0.218, 0.196, 0.176),
    }[role]
    coverage = np.clip(beard * density * (0.71 + 0.29 * whiskers), 0, 0.87)
    albedo = mix(albedo, np.array(pigment, dtype=np.float32), coverage)
    if role == 'heavy':
        gray = smooth(0.65, 0.95, 0.7 * noise + 0.3 * spot)
        albedo = mix(albedo, np.array([0.35, 0.32, 0.28], dtype=np.float32), coverage * 0.62 * gray)
    # Uneven weather and recession around the eyes; the source photograph provides the markings.
    socket = gaussian((face_y - 0.924) / 0.009) * gaussian((side - 0.031) / 0.018) * inside_face
    marks = 0.064 * socket + 0.025 * pale * (1.0 - np.abs(nz))
    albedo *= 1.0 - marks[..., None]
    pbr['baseColorTexture'] = trace(doc, buf, role + '_weathered_face', albedo, ffmpeg)


def material_finish(role, name, doc, buf, materials, ffmpeg):
    material = materials[name]
    pbr, color, coordinates, valid = layer(doc, buf, material, ffmpeg)
    x, y, z, nx, ny, nz = np.moveaxis(coordinates, -1, 0)
    face_out = smooth(0.05, 0.85, nz)
    side = np.abs(x)
    noise = 0.5 + 0.5 * np.sin(57 * x - 33 * y + 11 * z + 1.55 * np.sin(45 * z - 27 * y))
    fine = 0.5 + 0.5 * np.sin(180 * y + 296 * z + np.sin(180 * x) * 2.1)
    runs = 0.37 * noise + 0.28 * fine + 0.35 * (0.5 + 0.5 * np.sin(31 * x + 26 * y - 15 * z))
    base_factor = np.array(pbr.get('baseColorFactor', [1, 1, 1])[:3], dtype=np.float32)
    base = srgb_to_linear(color) * base_factor
    size = {'civilian': 1.0, 'standard': 1.011, 'heavy': 1.079}[role]
    stretch_y = y / size
    if name == 'Cloth_boots':
        toe = smooth(0.082, 0.18, z) * smooth(0.12, 0.029, y)
        sole = smooth(0.092, 0.019, y)
        heel = smooth(0.048, -0.024, z) * smooth(0.14, 0.015, y)
        crease = gaussian((y + 0.45 * z - 0.133) / 0.032)
        folds = (0.5 + 0.5 * np.sin(378 * z + 135 * y + 9.0 * side)) ** 7 * crease * 0.53
        dust = (0.42 * sole + 0.31 * toe + 0.17 * heel) * smooth(0.17, 0.87, runs)
        roughness = np.clip(0.72 + 0.21 * dust + 0.12 * sole, 0.62, 0.94)
        pigment = np.array([0.106, 0.082, 0.054], dtype=np.float32)
    elif name == 'Cloth_jeans':
        knee_height = 0.46 - 0.017 * np.sign(x)
        knees = gaussian((stretch_y - knee_height) / 0.16) * face_out
        cuff = smooth(0.31, 0.095, stretch_y)
        folds = smooth(0.16, 0.46, knees + cuff * 0.58)
        folds *= (0.5 + 0.5 * np.sin(161 * stretch_y - 72 * z + 6.2 * np.sin(5.2 * z + 66 * x))) ** 6
        dust = (0.38 * cuff + 0.18 * knees) * smooth(0.30, 0.83, runs)
        base = mix(base, np.array([0.051, 0.048, 0.032], dtype=np.float32), 0.31 * knees)
        roughness = np.clip(0.82 + 0.16 * dust - 0.09 * folds, 0.65, 0.94)
        pigment = np.array([0.094, 0.074, 0.044], dtype=np.float32)
    else:
        hem = smooth(1.06, 0.86, stretch_y) * smooth(0.29, 0.19, side)
        elbow = gaussian((side - 0.355) / 0.10) * gaussian((stretch_y - 1.135) / 0.095)
        shoulder = gaussian((stretch_y - 1.318 + side * 0.29) / 0.037) * smooth(0.085, 0.25, side)
        cuffs = smooth(0.37, 0.50, side) * smooth(1.17, 1.01, stretch_y)
        sleeve = ((0.5 + 0.5 * np.sin(116 * x + 91 * stretch_y - 43 * z + 2.8 * np.sin(28 * z))) ** 6) * elbow
        back = smooth(0.1, -0.45, nz)
        back_fold = ((0.5 + 0.5 * np.sin(107 * stretch_y + 22 * np.abs(x) + 1.8 * np.sin(24 * x))) ** 8) * hem * back
        folds = 0.74 * sleeve + 0.63 * back_fold + 0.30 * shoulder
        dust = (0.30 * hem + 0.22 * cuffs + 0.14 * shoulder + 0.16 * elbow) * smooth(0.22, 0.84, runs)
        roughness = np.clip(0.81 + 0.08 * runs + 0.11 * dust - 0.12 * folds, 0.63, 0.97)
        pigment = np.array([0.114, 0.092, 0.063], dtype=np.float32)
    base = mix(base, pigment, dust * valid)
    base *= 1.0 - (0.12 * folds * valid)[..., None]
    base *= 1.0 + (0.064 * (runs - 0.5) * valid)[..., None]
    pbr.pop('baseColorFactor', None)
    stem = role + '_' + name.lower()
    pbr['baseColorTexture'] = trace(doc, buf, stem + '_weathering', linear_to_srgb(base), ffmpeg)
    dy, dx = np.gradient((0.010 * folds + 0.0008 * runs) * valid)
    normal = np.stack((-dx * 176, dy * 176, np.ones_like(dx)), axis=-1)
    if 'normalTexture' in material:
        source_normal = read_texture(doc, buf, material['normalTexture']['index'], size=SIZE, ffmpeg=ffmpeg)
        normal[..., :2] += (source_normal[..., :2] * 2.0 - 1.0) * 0.79
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    material['normalTexture'] = trace(doc, buf, stem + '_crease_normal', normal * 0.5 + 0.5, ffmpeg)
    material['normalTexture']['scale'] = 0.79
    pbr['metallicRoughnessTexture'] = trace(doc, buf, stem + '_finish', np.stack((np.ones_like(roughness), roughness, np.zeros_like(roughness)), axis=-1), ffmpeg)
    pbr['roughnessFactor'] = 1.0
    pbr['metallicFactor'] = 0.0


def finish(role, doc, buf, materials, height, ffmpeg):
    portrait_finish(role, doc, buf, materials, height, ffmpeg)
    for name in ('Cloth_jacket', 'Cloth_jeans', 'Cloth_boots'):
        material_finish(role, name, doc, buf, materials, ffmpeg)
    for name, material in materials.items():
        if name.startswith('Hair_'):
            material['pbrMetallicRoughness']['roughnessFactor'] = 0.77
    # The source has a duplicate cornea shell. Give the visible iris its own wet surface finish.
    materials['Cornea']['alphaMode'] = 'MASK'
    materials['Cornea']['alphaCutoff'] = 0.5
    materials['Cornea']['pbrMetallicRoughness']['baseColorFactor'][3] = 0.0
    materials['Iris']['pbrMetallicRoughness']['roughnessFactor'] = 0.34
