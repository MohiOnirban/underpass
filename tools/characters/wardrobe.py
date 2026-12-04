"""Bake faded seams, grime and fabric relief into the fitted companion garments."""
import math
import numpy as np
from glb import accessor, append_image, read_texture
from image_math import gaussian, linear_to_srgb, mix, smooth, srgb_to_linear
SIZE = 1024

def raster_rest(doc, buf, prim):
    p = accessor(doc, buf, prim['attributes']['POSITION'])
    n = accessor(doc, buf, prim['attributes']['NORMAL'])
    uv = accessor(doc, buf, prim['attributes']['TEXCOORD_0']) * SIZE
    triangles = accessor(doc, buf, prim['indices']).ravel().reshape(-1, 3)
    vertex_data = np.c_[p, n]
    coord = np.zeros((SIZE, SIZE, 6), dtype=np.float32)
    covered = np.zeros((SIZE, SIZE), dtype=bool)
    for idxs in triangles:
        a, b, c = uv[idxs]
        minx, miny = np.maximum(np.floor(np.min([a, b, c], axis=0)).astype(int), 0)
        maxx, maxy = np.minimum(np.ceil(np.max([a, b, c], axis=0)).astype(int), SIZE - 1)
        if maxx < minx or maxy < miny:
            continue
        xx, yy = np.meshgrid(np.arange(minx, maxx + 1) + 0.5, np.arange(miny, maxy + 1) + 0.5)
        ax, ay = b - a
        bx, by = c - a
        determinant = ax * by - bx * ay
        if abs(determinant) < 0.0001:
            continue
        aweight = ((xx - a[0]) * by - (yy - a[1]) * bx) / determinant
        bweight = ((yy - a[1]) * ax - (xx - a[0]) * ay) / determinant
        cweight = 1 - aweight - bweight
        mask = (aweight >= -0.003) & (bweight >= -0.003) & (cweight >= -0.003)
        if not mask.any():
            continue
        i0, i1, i2 = idxs
        sx = coord[miny:maxy + 1, minx:maxx + 1]
        sx[mask] = (vertex_data[i0] * cweight[..., None] + vertex_data[i1] * aweight[..., None] + vertex_data[i2] * bweight[..., None])[mask]
        covered[miny:maxy + 1, minx:maxx + 1] |= mask
    # UV gutter pixels inherit the closest panel's material so mip filtering stays clean.
    for _ in range(10):
        new_covered = covered.copy()
        for dy, dx in [(0, 1), (0, -1), (1, 0), (-1, 0)]:
            neighbour = np.roll(covered, (dy, dx), axis=(0, 1))
            include = neighbour & ~new_covered
            coord[include] = np.roll(coord, (dy, dx), axis=(0, 1))[include]
            new_covered |= include
        covered = new_covered
    return (coord, covered)

def garment_fields(kind, rest, valid):
    """Evaluate weathering in rest-pose meters before baking it into the UV atlas."""
    x, y, z, nx, ny, nz = np.moveaxis(rest, -1, 0)
    side = np.abs(x)
    no1 = 0.5 + 0.5 * np.sin(33 * x + 27 * y + 18 * z + 2 * np.sin(18 * y - 11 * x))
    no2 = 0.5 + 0.5 * np.sin(62 * x - 49 * y + 32 * z + 1.9 * np.sin(24 * z + 20 * x))
    no3 = 0.5 + 0.5 * np.sin(134 * x + 107 * y - 83 * z + 1.9 * np.cos(58 * y - 42 * z))
    no4 = 0.5 + 0.5 * np.sin(17 * x + 9 * y + 29 * z + 1.6 * np.cos(12 * y + 21 * x))
    grime_noise = 0.47 * no1 + 0.22 * no2 + 0.14 * no3 + 0.17 * no4
    front = smooth(0.21, 0.77, nz) * smooth(0.045, 0.11, z)
    elbows = gaussian((side - 0.336) / 0.074) * gaussian((y - 1.131) / 0.097) * (0.35 + 0.65 * smooth(0.05, -0.064, z))
    collar = gaussian((y - 1.398) / 0.039) * gaussian((side - 0.101) / 0.11)
    hem = smooth(0.975, 0.842, y) * smooth(0.39, 0.305, side)
    cuff = smooth(0.398, 0.501, side) * smooth(1.154, 1.002, y)
    shoulder = gaussian((y - 1.295) / 0.077) * gaussian((side - 0.192) / 0.098)
    seams = np.zeros_like(x)
    glints = np.zeros_like(x)
    if kind == 'ivo':
        chest = smooth(0.79, 0.89, y) * smooth(1.414, 1.353, y) * front
        zipped = gaussian((x + 0.003) / 0.0095) * chest
        teeth = gaussian((x + 0.0025) / 0.002) * chest * (0.5 + 0.5 * np.cos(y * math.tau / 0.0035))
        raglan_y = 1.415 - (side - 0.058) * 0.9
        raglan = smooth(0.058, 0.082, side) * smooth(0.275, 0.235, side) * front
        seams = zipped * 0.52 + raglan * gaussian((y - raglan_y) / 0.0034) * 0.34
        glints = teeth * 0.55 + raglan * gaussian((y - raglan_y - 0.0049) / 0.00115) * (0.36 + 0.45 * np.cos(y * math.tau / 0.0065) ** 2) * 0.5
        bottom = smooth(0.804, 0.859, y) * smooth(0.968, 0.91, y) * front
        pouch = smooth(0.13, 0.077, side) * bottom
        pouch_top = 0.969 - (side / 0.18) ** 2 * 0.101
        zipper_pull = gaussian((x + 0.003) / 0.0072) * gaussian((y - 1.321) / 0.018) * front
        seams += gaussian((y - pouch_top) / 0.0025) * smooth(0.164, 0.114, side) * front * 0.31
        glints += pouch * no3 * 0.018 + zipper_pull * 0.43
        grime = (0.3 * hem + 0.22 * cuff + 0.25 * elbows + 0.125 * collar) * smooth(0.27, 0.79, grime_noise)
        fade = (0.32 * elbows + 0.19 * shoulder + 0.15 * collar + 0.19 * cuff) * (0.41 + 0.59 * grime_noise)
        dust = 0.33 * (hem + cuff * 0.72) * smooth(0.36, 0.82, grime_noise)
        patches = gaussian((x - 0.104) / 0.048) * gaussian((y - 0.982) / 0.085) * front * grime_noise
        taper = 0.16 * patches
        base_dirt = np.array([0.033, 0.024, 0.014], dtype=np.float32)
        faded = np.array([0.166, 0.197, 0.155], dtype=np.float32)
    else:
        seam_edge = 1.321 - (side - 0.1) * 0.51
        seams = front * gaussian((y - seam_edge) / 0.0041) * smooth(0.08, 0.113, side) * smooth(0.3, 0.25, side) * 0.23
        glints = front * gaussian((y - seam_edge - 0.0039) / 0.0019) * smooth(0.08, 0.113, side) * smooth(0.29, 0.24, side) * 0.17
        grime = (0.25 * hem + 0.27 * cuff + 0.24 * elbows + 0.17 * collar) * smooth(0.23, 0.83, grime_noise)
        fade = (0.25 * elbows + 0.19 * shoulder + 0.15 * collar + 0.2 * cuff) * (0.42 + 0.58 * grime_noise)
        dust = 0.24 * (hem + cuff * 0.89) * smooth(0.34, 0.86, grime_noise)
        taper = 0.07 * front * gaussian((x + 0.122) / 0.044) * gaussian((y - 0.962) / 0.098) * grime_noise
        base_dirt = np.array([0.061, 0.041, 0.027], dtype=np.float32)
        faded = np.array([0.253, 0.194, 0.134], dtype=np.float32)
    rough = np.clip((0.84 if kind == 'ivo' else 0.81) + 0.08 * grime_noise - 0.2 * fade + 0.1 * dust, 0.61, 0.97)
    return ([a * valid for a in (seams, glints, grime, fade, dust, taper)], rough, grime_noise, base_dirt, faded)

def weather_garment(kind, doc, buf, *, ffmpeg):
    material_name = 'Cloth_hoodie' if kind == 'ivo' else 'Cloth_jacket'
    index = next((i for i, m in enumerate(doc['materials']) if m['name'] == material_name))
    asset = doc['materials'][index]
    prim = next((p for m in doc['meshes'] for p in m['primitives'] if p.get('material') == index))
    pbr = asset['pbrMetallicRoughness']
    source_rgb = read_texture(doc, buf, pbr['baseColorTexture']['index'], size=SIZE, ffmpeg=ffmpeg)
    normal_buffer = read_texture(doc, buf, asset['normalTexture']['index'], size=SIZE, ffmpeg=ffmpeg) if 'normalTexture' in asset else None
    rest, valid = raster_rest(doc, buf, prim)
    fields, rough, noise, base_dirt, faded = garment_fields(kind, rest, valid)
    seams, glints, grime, fade, dust, taper = fields
    base = srgb_to_linear(source_rgb) * np.array(pbr.get('baseColorFactor', [1, 1, 1, 1])[:3], dtype=np.float32)
    base = base * (1 - 0.21 * (noise - 0.5)[..., None] * valid[..., None])
    base = mix(base, faded, np.clip(fade + 0.18 * dust, 0, 0.57))
    base = mix(base, base_dirt, np.clip(grime + 0.49 * dust + taper, 0, 0.45))
    base *= 1 - np.clip(seams[..., None] * 0.63, 0, 0.45)
    base = mix(base, np.array([0.34, 0.3, 0.21], dtype=np.float32), glints * 0.28)
    pbr.pop('baseColorFactor', None)
    pbr['baseColorTexture']['index'] = append_image(doc, buf, f'{kind}_garment_worn_albedo', linear_to_srgb(base), ffmpeg=ffmpeg)
    yy, xx = np.indices((SIZE, SIZE), dtype=np.float32)
    stitch_x = math.tau * xx / 4.1
    stitch_y = math.tau * yy / 5.7
    micro = (0.00044 if kind == 'ivo' else 0.0003) * (np.sin(stitch_x + 0.37 * np.sin(stitch_y)) * 0.58 + np.sin(stitch_y) * 0.37 + np.sin(0.73 * stitch_x + 0.61 * stitch_y) * 0.25)
    relief = micro + (0.0025 if kind == 'ivo' else 0.0014) * seams + 0.0021 * glints + 0.00039 * noise
    dy, dx = np.gradient(relief)
    tangent = np.stack((-dx * 340, dy * 340, np.ones_like(dx)), axis=-1)
    if normal_buffer is not None:
        tangent[:, :, :2] += (normal_buffer[:, :, :2] * 2 - 1) * 0.5
    tangent /= np.linalg.norm(tangent, axis=-1, keepdims=True)
    asset['normalTexture'] = {'index': append_image(doc, buf, f'{kind}_garment_weave_normal', (tangent + 1) / 2, ffmpeg=ffmpeg), 'scale': 0.48 if kind == 'ivo' else 0.6}
    pbr['metallicRoughnessTexture'] = {'index': append_image(doc, buf, f'{kind}_garment_worn_roughness', np.stack((np.ones_like(rough), rough, np.zeros_like(rough)), axis=-1), ffmpeg=ffmpeg)}
    pbr['roughnessFactor'] = 1.0
