"""Refit the combat wardrobe and bake original material details into existing GLBs."""

import argparse
from io import BytesIO
from pathlib import Path
import sys

import numpy as np
from PIL import Image

sys.dont_write_bytecode = True
from glb import accessor, buffer_view_indices, read_glb, view_bytes, write_glb
from image_math import gaussian, mix, smooth
from wardrobe import raster_rest

ROLES = ('civilian', 'standard', 'heavy')
HEIGHT_SCALE = {'civilian': 1.0, 'standard': 1.011, 'heavy': 1.101}


def unit(array):
    return array / np.maximum(np.linalg.norm(array, axis=-1, keepdims=True), 1e-9)


def image_from(doc, buffer, reference):
    image = doc['images'][doc['textures'][reference['index']]['source']]
    return Image.open(BytesIO(view_bytes(doc, buffer, image['bufferView'])))


def pixels(image, mode):
    return np.asarray(image.convert(mode), dtype=np.float32) / 255.0


def encode(array):
    result = BytesIO()
    Image.fromarray((np.clip(array, 0, 1) * 255 + 0.5).astype(np.uint8)).save(result, format='PNG', compress_level=5)
    return result.getvalue()


def replace_image(doc, updates, reference, array):
    image = doc['images'][doc['textures'][reference['index']]['source']]
    image['mimeType'] = 'image/png'
    updates[image['bufferView']] = encode(array)


def new_image(doc, updates, name, array):
    view = len(doc['bufferViews'])
    doc['bufferViews'].append({'buffer': 0})
    doc['textures'].append({'source': len(doc['images'])})
    doc['images'].append({'name': name, 'mimeType': 'image/png', 'bufferView': view})
    updates[view] = encode(array)
    return {'index': len(doc['textures']) - 1}


def height_normal(relief, strength, base=None):
    dy, dx = np.gradient(relief)
    tangent = np.stack((-dx * strength, dy * strength, np.ones_like(dx)), axis=-1)
    if base is not None:
        tangent[..., :2] += (base[..., :2] * 2 - 1) * 0.72
    return unit(tangent) * 0.5 + 0.5


def texture_grid(shape):
    row, column = np.indices(shape, dtype=np.float32)
    return (column + 0.5) / shape[1], (row + 0.5) / shape[0]


def weave(u, v, threads, twill=False):
    warp = np.sin(np.pi * 2 * threads * u)
    weft = np.cos(np.pi * 2 * threads * v)
    crossing = (u + (0.56 if twill else 1.0) * v) * threads * np.pi * 2
    return 0.36 * warp + 0.24 * weft + 0.4 * np.sin(crossing + 0.42 * warp)


def crease(phase):
    return np.sin(phase) * (0.55 + 0.45 * np.cos(phase) ** 2)


def folds(name, role, x, y, z):
    side = np.abs(x)
    if name == 'Cloth_jacket':
        elbow = gaussian((side - 0.343) / 0.106) * gaussian((y - 1.174) / 0.103)
        waist = gaussian((y - 1.012) / 0.095) * smooth(0.265, 0.153, side)
        side_panel = smooth(0.054, 0.131, side)
        elbow_fold = crease(137 * x + 74 * y + 22 * z + 1.5 * np.cos(27 * z + 3 * x))
        waist_fold = crease(103 * y + 36 * side - 41 * z + np.cos(16 * x) * 2.4)
        return 0.0062 * elbow * elbow_fold + 0.0048 * waist * side_panel * waist_fold
    if name == 'Cloth_jeans':
        knee = gaussian((y - 0.46 - 0.023 * np.sign(x)) / 0.11)
        cuff = gaussian((y - 0.184) / 0.086)
        bend = crease(111 * y - 46 * z + 2.0 * np.sin(47 * side + 9 * z))
        ankle = crease(128 * y + 77 * z + 2.8 * np.cos(23 * side))
        knee_weight = 0.46 if role == 'heavy' else 1.0
        return 0.0063 * knee * bend * knee_weight + 0.0045 * cuff * ankle
    instep = gaussian((z - 0.097) / 0.061) * smooth(0.049, 0.117, y)
    return 0.0029 * instep * crease(245 * z + 82 * y + 1.8 * np.sin(62 * side))


def dash(phase):
    return smooth(-0.28, 0.65, np.cos(phase * np.pi * 2))


def sewn_line(distance, elapsed, limit):
    welt = gaussian(distance / 0.0031) * limit
    stitches = gaussian((distance - 0.0042) / 0.00125) * dash(elapsed / 0.0069) * limit
    return welt, stitches


def main_cloth(doc, buffer, updates, role, material, primitive):
    name = material['name']
    pbr = material['pbrMetallicRoughness']
    reference = pbr['baseColorTexture']
    color = pixels(image_from(doc, buffer, reference), 'RGB')
    compact = pixels(image_from(doc, buffer, pbr['metallicRoughnessTexture']), 'RGB')
    previous_normal = pixels(image_from(doc, buffer, material['normalTexture']), 'RGB')
    rest, valid = raster_rest(doc, buffer, primitive)
    x, y, z, nx, _, nz = np.moveaxis(rest, -1, 0)
    y /= HEIGHT_SCALE[role]
    side = np.abs(x)
    u, v = texture_grid(valid.shape)
    grain = weave(u, v, 133, twill=True)
    speckle = np.sin(17 * x + 31 * y) * np.cos(26 * z - 7 * y)
    speckle += 0.44 * np.sin(77 * y + 114 * z + 2.2 * np.sin(52 * side))
    scuff = smooth(0.19, 1.18, speckle)
    relief = folds(name, role, x, y, z)
    if name == 'Cloth_jacket':
        coat = smooth(0.05, 0.115, side) * smooth(0.29, 0.225, side)
        backing = smooth(0.07, -0.55, nz)
        welt, stitches = sewn_line(y - (1.362 - 0.37 * side - 0.035 * backing), side, coat)
        torso_hem = smooth(0.30, 0.20, side) * smooth(0.994, 0.901, y)
        cuffs = smooth(0.439, 0.53, side)
        panel = torso_hem + cuffs
        upper_front = smooth(0.18, 0.63, nz) * smooth(0.05, 0.083, side) * smooth(0.183, 0.142, side)
        pocket, pocket_stitch = sewn_line(y - (1.064 + side * 0.36), side, upper_front)
        welt += pocket * (0.9 if role == 'civilian' else 0.38)
        stitches += pocket_stitch * (0.9 if role == 'civilian' else 0.38)
        if role == 'civilian':
            tint = np.array((0.91, 0.99, 1.10), dtype=np.float32)
        elif role == 'heavy':
            tint = np.array((0.83, 0.92, 0.91), dtype=np.float32)
        else:
            tint = np.array((0.97, 0.96, 0.91), dtype=np.float32)
        color *= 1 + (tint - 1) * valid[..., None]
    elif name == 'Cloth_jeans':
        outer = smooth(0.61, 0.94, np.abs(nx)) * smooth(0.17, 0.078, np.abs(z + 0.009))
        welt, stitches = sewn_line(z - (0.014 + 0.018 * np.sin(3.3 * y)), y, outer)
        left_knee = 0.440 + 0.017 * np.sign(x)
        knee_mask = gaussian((y - left_knee) / 0.093) * smooth(0.07, 0.92, nz)
        panel = knee_mask + 0.52 * smooth(0.253, 0.149, y)
        if role == 'civilian':
            color = mix(color, np.array((0.332, 0.353, 0.222), dtype=np.float32), 0.23 * valid)
    else:
        welt, stitches = sewn_line(y - (0.029 + 0.018 * smooth(0.078, 0.158, z)), z, valid)
        toe = smooth(0.119, 0.198, z) * smooth(0.125, 0.066, y)
        panel = toe + 0.85 * smooth(0.078, 0.007, y)
    grit = (0.085 + 0.22 * scuff) * np.clip(panel, 0, 1) * valid
    dust = np.array((0.43, 0.38, 0.29), dtype=np.float32)
    color = mix(color, dust, 0.49 * grit)
    color *= (1 + valid * (0.053 * grain - 0.20 * welt + 0.10 * np.tanh(relief * 190)))[..., None]
    thread = np.array((0.48, 0.45, 0.36), dtype=np.float32)
    color = mix(color, thread, np.clip(stitches * 0.46 * valid, 0, 1))
    height = valid * (0.00029 * grain + 0.53 * relief - 0.0020 * welt + 0.00125 * stitches)
    normal = height_normal(height, 136, previous_normal)
    compact[..., 1] = np.clip(compact[..., 1] + (0.11 * grit - 0.08 * welt + 0.018 * grain) * valid, 0.57, 0.99)
    replace_image(doc, updates, reference, color)
    replace_image(doc, updates, material['normalTexture'], normal)
    replace_image(doc, updates, pbr['metallicRoughnessTexture'], compact)


def detail_cloth(doc, buffer, updates, role, material):
    name = material['name']
    reference = material['pbrMetallicRoughness']['baseColorTexture']
    color = pixels(image_from(doc, buffer, reference), 'RGB')
    u, v = texture_grid(color.shape[:2])
    webbing = 'webbing' in name or 'tape' in name
    knit = 'hood' in name or 'felt' in name
    quilt = name == 'Padded olive canvas' and role == 'heavy'
    cloth = weave(u, v, 21 if knit else 42, twill=not webbing)
    speckle = np.sin(25 * u + 9 * v + np.cos(25 * v)) * np.cos(17 * v - 8 * u)
    flecks = np.sin(418 * u + 314 * v + 2 * np.sin(19 * v)) * np.sin(187 * u - 418 * v)
    if webbing:
        edge_u = np.minimum(u, 1 - u)
        welts = gaussian((edge_u - 0.074) / 0.017) + 0.7 * gaussian((edge_u - 0.13) / 0.02)
        thread = gaussian((edge_u - 0.091) / 0.014) * dash(v * 15)
    elif knit:
        edge_v = np.minimum(v, 1 - v)
        welts = gaussian((edge_v - 0.052) / 0.028)
        thread = gaussian((edge_v - 0.062) / 0.014) * dash(u * 31)
        ribs = np.cos(np.pi * 48 * u + 0.83 * np.cos(np.pi * 68 * v))
        cloth = 0.65 * cloth + 0.35 * ribs
        if role == 'civilian':
            color = color * 0.63 + np.array((0.455, 0.470, 0.477), dtype=np.float32) * 0.37
    else:
        radius = (np.abs(2 * u - 1) ** 5 + np.abs(2 * v - 1) ** 5) ** 0.2
        welts = gaussian((radius - 0.80) / 0.044)
        thread = gaussian((radius - 0.78) / 0.021) * dash(np.arctan2(v - 0.5, u - 0.5) * 8.75)
        if quilt:
            baffle = gaussian((v - (0.48 + 0.052 * np.cos(u * np.pi * 2))) / 0.062)
            welts += 0.87 * baffle
            thread += 0.72 * baffle * dash(u * 26)
        if name.startswith('Sling bag'):
            # The pouch fibers lighten around its lower fold rather than across the whole bag.
            folded_edge = smooth(0.78, 0.16, v) * smooth(0.21, 0.89, 0.6 + 0.39 * speckle)
            color = mix(color, np.array((0.49, 0.44, 0.32), dtype=np.float32), 0.34 * folded_edge)
    litter = 0.085 * speckle + 0.045 * flecks
    color *= (1 + 0.075 * cloth + litter - 0.18 * welts)[..., None]
    color = mix(color, np.array((0.56, 0.50, 0.39), dtype=np.float32), np.clip(0.41 * thread, 0, 1))
    height = 0.0032 * cloth - 0.008 * welts + 0.008 * thread + 0.0011 * flecks
    material['normalTexture'] = new_image(doc, updates, name + ' stitched relief', height_normal(height, 40))
    material['normalTexture']['scale'] = 0.64
    replace_image(doc, updates, reference, color)


def hair_maps(doc, buffer, updates, role, material):
    pbr = material['pbrMetallicRoughness']
    reference = pbr['baseColorTexture']
    color = pixels(image_from(doc, buffer, reference), 'RGBA')
    u, v = texture_grid(color.shape[:2])
    luma = color[..., :3].mean(axis=2)
    inside = smooth(0.18, 0.73, color[..., 3])
    strand = smooth(0.18, 0.91, luma) * inside
    clump = np.sin(18 * u + 28 * v + 1.6 * np.sin(31 * v - 22 * u))
    locks = 0.46 + 0.22 * clump + 0.32 * strand
    tone = np.array({'civilian': (0.245, 0.210, 0.178), 'standard': (0.222, 0.187, 0.158),
                     'heavy': (0.273, 0.260, 0.242)}[role], dtype=np.float32)
    target = (0.28 + 0.88 * luma + 0.09 * locks)[..., None] * tone
    if role == 'heavy':
        frost = smooth(0.50, 0.79, strand * 0.60 + 0.40 * clump) * inside
        target = mix(target, np.array((0.37, 0.35, 0.30), dtype=np.float32), 0.79 * frost)
    color[..., :3] = target
    pbr['baseColorFactor'] = [1, 1, 1, 1]
    material['normalTexture'] = new_image(doc, updates, role + ' hair strand relief',
                                          height_normal(0.019 * strand, 20)[::2, ::2])
    material['normalTexture']['scale'] = 0.59
    replace_image(doc, updates, reference, color)


def replace_accessor(doc, updates, index, array):
    item = doc['accessors'][index]
    view = doc['bufferViews'][item['bufferView']]
    assert 'byteStride' not in view and item.get('byteOffset', 0) == 0 and 'sparse' not in item
    assert item['count'] == len(array) and view['byteLength'] == array.nbytes
    if 'min' in item:
        item['min'] = array.min(axis=0).astype(float).tolist()
        item['max'] = array.max(axis=0).astype(float).tolist()
    updates[item['bufferView']] = array.tobytes()


def mesh_normals(points, triangles):
    faces = points[triangles]
    plane = np.cross(faces[:, 1] - faces[:, 0], faces[:, 2] - faces[:, 0])
    normals = np.zeros_like(points)
    np.add.at(normals, triangles.ravel(), np.repeat(plane, 3, axis=0))
    return unit(normals)


def change_mesh(doc, buffer, updates, primitive, positions, *, axis=None):
    attributes = primitive['attributes']
    original = accessor(doc, buffer, attributes['POSITION'])
    normals = accessor(doc, buffer, attributes['NORMAL'])
    old_indices = accessor(doc, buffer, primitive['indices'])
    new_indices = old_indices.copy().reshape(-1, 3)
    if axis is not None:
        surfaces = positions[new_indices]
        facing = np.cross(surfaces[:, 1] - surfaces[:, 0], surfaces[:, 2] - surfaces[:, 0])[:, 2]
        flip = facing * axis < 0
        new_indices[flip] = new_indices[flip][:, [0, 2, 1]]
        replace_accessor(doc, updates, primitive['indices'], new_indices.reshape(-1, 1))
        normals = mesh_normals(positions, new_indices)
    else:
        # Transfer the change in tangent plane while retaining the source's split normals.
        old_plane = mesh_normals(original, new_indices)
        new_plane = mesh_normals(positions, new_indices)
        normals = unit(normals + 0.84 * (new_plane - old_plane))
    replace_accessor(doc, updates, attributes['POSITION'], positions.astype('<f4'))
    replace_accessor(doc, updates, attributes['NORMAL'], normals.astype('<f4'))


def jacket_depth(projections, x, y):
    """First +Z hit at a rest-space position, or an interpolation across the open zipper."""
    triangle, edge_a, edge_b, determinant = projections
    column, row = x - triangle[:, 0, 0], y - triangle[:, 0, 1]
    u = (column * edge_b[:, 1] - row * edge_b[:, 0]) / determinant
    v = (row * edge_a[:, 0] - column * edge_a[:, 1]) / determinant
    sample = (u >= -0.0002) & (v >= -0.0002) & (u + v <= 1.0002)
    if not sample.any():
        return None
    depth = triangle[:, 0, 2] + edge_a[:, 2] * u + edge_b[:, 2] * v
    front = depth[sample & (depth > 0.01)]
    return float(front.max()) if len(front) else None


def refit_front(doc, buffer, updates, meshes):
    jacket = meshes['Cloth_jacket']
    points = accessor(doc, buffer, jacket['attributes']['POSITION'])
    triangles = points[accessor(doc, buffer, jacket['indices']).ravel().reshape(-1, 3)]
    edge_a, edge_b = triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0]
    determinant = edge_a[:, 0] * edge_b[:, 1] - edge_a[:, 1] * edge_b[:, 0]
    usable = np.abs(determinant) > 1.0e-9
    projections = tuple(item[usable] for item in (triangles, edge_a, edge_b, determinant))
    clearances = {'Jacket zipper tape': 0.005, 'Oxidized zipper teeth': 0.008,
                  'Zipper pull': 0.014, 'Sling strap front': 0.010}
    for name, clearance in clearances.items():
        if name not in meshes:
            continue
        primitive = meshes[name]
        positions = accessor(doc, buffer, primitive['attributes']['POSITION'])
        height = positions[:, 1] if name != 'Zipper pull' else np.full(len(positions), positions[:, 1].mean())
        for i, (x, y) in enumerate(zip(positions[:, 0], height)):
            side = np.copysign(1, x)
            section = (x, side * max(abs(x), 0.041), side * max(abs(x), 0.063))
            hits = [jacket_depth(projections, column, y) for column in section]
            depth = next((hit for hit in hits if hit is not None), None)
            if depth is not None:
                positions[i, 2] = depth + clearance
        round_part = name == 'Zipper pull'
        if round_part:
            original = accessor(doc, buffer, primitive['attributes']['POSITION'])
            positions[:, 2] += original[:, 2] - original[:, 2].mean()
        change_mesh(doc, buffer, updates, primitive, positions, axis=None if round_part else 1)


def shape(doc, buffer, updates, role, name, primitive):
    attributes = primitive['attributes']
    position = accessor(doc, buffer, attributes['POSITION'])
    normal = accessor(doc, buffer, attributes['NORMAL'])
    x, y, z = position.T
    if name.startswith('Hair_'):
        top = float(y.max())
        crown = smooth(top - 0.099, top - 0.027, y)
        twist = np.sin(76 * x + 54 * z + 1.5 * np.cos(61 * x - 40 * z))
        # Keep each card on the same side of the scalp as the fitted source.
        outward = unit(position - np.array((0, top - 0.104, 0.036), dtype=np.float32))
        if role == 'civilian':
            lift = 0.0048 + 0.0044 * twist + np.maximum(0, -x) * 0.10
        elif role == 'heavy':
            lift = 0.0019 + 0.0016 * twist
        else:
            lift = 0.0023 + 0.0020 * twist
        position += outward * (lift * crown)[:, None]
    elif name == 'Draped hood back':
        hang = smooth(1.415, 1.27, y) * smooth(0.132, 0.025, np.abs(x))
        position[:, 1] -= 0.026 * hang
        position[:, 2] -= hang * (0.009 + 0.007 * np.sin(63 * x + 19 * y))
    elif name.startswith('Worn shoulder shell'):
        position[:, 0] += np.sign(x) * 0.013
        position[:, 1] += 0.008 + 0.0028 * np.sin(77 * z)
    else:
        relief = folds(name, role, x, y / HEIGHT_SCALE[role], z)
        position += normal * relief[:, None]
    change_mesh(doc, buffer, updates, primitive, position)


def pack(doc, source, updates):
    packed = bytearray()
    for index, view in enumerate(doc['bufferViews']):
        data = updates.get(index)
        if data is None:
            data = view_bytes(doc, source, index)
        packed.extend(b'\0' * (-len(packed) % 4))
        view['byteOffset'], view['byteLength'] = len(packed), len(data)
        packed.extend(data)
    return packed


def surface_pass(path, destination, role):
    original, _ = read_glb(path)
    doc, source = read_glb(path)
    updates = {}
    meshes = {node['name']: doc['meshes'][node['mesh']]['primitives'][0]
              for node in doc['nodes'] if 'mesh' in node}
    base_garments = ('Cloth_jacket', 'Cloth_jeans', 'Cloth_boots')
    for material in doc['materials']:
        name = material['name']
        if name in base_garments:
            main_cloth(doc, source, updates, role, material, meshes[name])
        elif name.startswith('Hair_'):
            hair_maps(doc, source, updates, role, material)
        elif name.startswith(('Pewter knit', 'Thick felt', 'Padded olive', 'Sling bag', 'Cargo pocket',
                              'Woven flat', 'Creased zipper', 'Faded iron', 'Faded canvas')):
            if 'baseColorTexture' in material['pbrMetallicRoughness']:
                detail_cloth(doc, source, updates, role, material)
    for name, primitive in meshes.items():
        if name in (*base_garments, 'Draped hood back') or name.startswith(('Hair_', 'Worn shoulder shell')):
            shape(doc, source, updates, role, name, primitive)
    refit_front(doc, source, updates, meshes)
    result = pack(doc, source, updates)
    for invariant in ('scenes', 'nodes', 'meshes', 'animations', 'skins'):
        assert original[invariant] == doc[invariant], f'Changed {invariant}'
    rig_accessors = [sampler[k] for clip in doc['animations'] for sampler in clip['samplers'] for k in ('input', 'output')]
    rig_accessors += [skin['inverseBindMatrices'] for skin in doc['skins']]
    rig_accessors += [index for mesh in doc['meshes'] for part in mesh['primitives']
                      for attr, index in part['attributes'].items() if attr.startswith(('WEIGHTS_', 'JOINTS_'))]
    rig_views = set(buffer_view_indices([doc['accessors'][index] for index in rig_accessors]))
    assert not rig_views.intersection(updates), 'Changed original animation samples, binds, or skin weights'
    write_glb(destination, doc, result)
    print(f'{role}: {len(doc["animations"])} unchanged clips, {destination.stat().st_size - path.stat().st_size:+,} bytes')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input-dir', type=Path, required=True)
    parser.add_argument('--output-dir', type=Path, required=True)
    parser.add_argument('--role', choices=ROLES, action='append')
    options = parser.parse_args()
    if options.input_dir.resolve() == options.output_dir.resolve():
        parser.error('Choose a separate output folder for candidate assets.')
    options.output_dir.mkdir(parents=True, exist_ok=True)
    for role in dict.fromkeys(options.role or ROLES):
        name = f'{role}.glb'
        surface_pass(options.input_dir / name, options.output_dir / name, role)


if __name__ == '__main__':
    main()
