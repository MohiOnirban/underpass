"""Blender assembly of the fitted characters, props, skin weights and actions."""
import json
import math
import bmesh
import bpy
from mathutils import Quaternion, Vector
STYLES = {'mara': {'morph': {'gender_female': 1,
                    'age_old': 0.5,
                    'corr_gender_female__age_old': 0.5,
                    'muscle_min': 0.09,
                    'face_nose_width_incr': 0.32,
                    'face_lips_decr': 0.17,
                    'face_cheekbones_incr': 0.26,
                    'face_jaw_width_decr': 0.2,
                    'face_eye_size_decr': 0.16},
          'assets': [('clothing_jacket', (1.02, 0.43, 0.2)),
                     ('clothing_jeans', (0.28, 0.29, 0.27)),
                     ('clothing_boots', (0.22, 0.17, 0.12)),
                     ('hair_ponytail01', (0.077, 0.06, 0.05))],
          'skin': 'middleage_caucasian_female',
          'tint': (0.88, 0.7, 0.55),
          'height': 1.68},
 'ivo': {'morph': {'gender_male': 1,
                   'weight_min': 0.4,
                   'corr_gender_male__weight_min': 0.4,
                   'muscle_min': 0.18,
                   'corr_gender_male__muscle_min': 0.18,
                   'face_jaw_width_decr': 0.17,
                   'face_nose_length_incr': 0.32,
                   'face_eye_spacing_incr': 0.17,
                   'face_ear_size_incr': 0.24,
                   'face_mouth_width_incr': 0.19},
         'assets': [('clothing_hoodie', (0.12, 0.57, 0.52)),
                    ('clothing_jeans', (0.35, 0.32, 0.26)),
                    ('clothing_shoes', (0.23, 0.2, 0.16)),
                    ('hair_short04', (0.055, 0.039, 0.03))],
         'skin': 'young_caucasian_male',
         'tint': (0.79, 0.68, 0.57),
         'height': 1.76},
 'intruder': {'morph': {'gender_male': 1,
                        'weight_max': 0.26,
                        'corr_gender_male__weight_max': 0.26,
                        'muscle_max': 0.32,
                        'corr_gender_male__muscle_max': 0.32,
                        'age_old': 0.2,
                        'corr_gender_male__age_old': 0.2,
                        'face_jaw_width_incr': 0.54,
                        'face_nose_width_incr': 0.42,
                        'face_eye_size_decr': 0.24,
                        'face_forehead_incr': 0.2,
                        'face_mouth_width_decr': 0.17},
              'assets': [('clothing_jacket', (0.27, 0.33, 0.3)),
                         ('clothing_jeans', (0.24, 0.26, 0.23)),
                         ('clothing_boots', (0.19, 0.21, 0.18)),
                         ('hair_short02', (0.065, 0.057, 0.044))],
              'skin': 'middleage_caucasian_male',
              'tint': (0.74, 0.58, 0.47),
              'height': 1.83},
 'shade': {'morph': {'gender_male': 1,
                     'weight_min': 0.68,
                     'corr_gender_male__weight_min': 0.68,
                     'muscle_min': 0.6,
                     'corr_gender_male__muscle_min': 0.6,
                     'face_jaw_width_decr': 0.45},
           'assets': [('clothing_hoodie', (0.072, 0.067, 0.089)),
                      ('clothing_jeans', (0.044, 0.041, 0.053)),
                      ('clothing_boots', (0.025, 0.029, 0.036))],
           'skin': 'middleage_caucasian_male',
           'tint': (0.093, 0.102, 0.13),
           'height': 1.96}}


def import_asset(source_dir, name):
    was = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(source_dir / f'{name}.glb'), bone_heuristic='BLENDER')
    return set(bpy.context.scene.objects) - was

def mesh_shape(o, modifiers, keep=()):
    if o.data.shape_keys is None:
        return
    keys = o.data.shape_keys.key_blocks
    basis = keys[0]
    baked = [p.co.copy() for p in basis.data]
    for name, weight in modifiers.items():
        if name in keys:
            for i, p in enumerate(keys[name].data):
                baked[i] += weight * (p.co - basis.data[i].co)
    kept = {name: [p.co - basis.data[i].co for i, p in enumerate(keys[name].data)] for name in keep if name in keys}
    o.shape_key_clear()
    for v, co in zip(o.data.vertices, baked):
        v.co = co
    if kept:
        o.shape_key_add(name='Basis')
        for name, deltas in kept.items():
            k = o.shape_key_add(name=name)
            for i, p in enumerate(k.data):
                p.co = baked[i] + deltas[i]

def lin(color):
    return tuple((max(0.0, c) for c in color)) + (1.0,)

def pbr(name, color, roughness=0.82, metallic=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value = lin(color)
    p.inputs['Roughness'].default_value = roughness
    p.inputs['Metallic'].default_value = metallic
    return m

def tint_material(m, color):
    p = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'))
    s = p.inputs['Base Color']
    if s.is_linked and s.links[0].from_node.type == 'MIX':
        n = s.links[0].from_node
        n.inputs['B'].default_value = lin(color)
    else:
        s.default_value = lin(color)

def override_skin(material, image_path):
    shader = next((node for node in material.node_tree.nodes if node.type == 'BSDF_PRINCIPLED'))
    shader.inputs['Roughness'].default_value = 0.69
    tint = shader.inputs['Base Color'].links[0].from_node
    texture = tint.inputs['A'].links[0].from_node
    texture.image = bpy.data.images.load(str(image_path), check_existing=True)
    if max(texture.image.size) > 2048:
        texture.image.scale(2048, 2048)
        texture.image.pack()
    tint.inputs['B'].default_value = lin((0.94, 0.91, 0.88))
    normal = next((node for node in material.node_tree.nodes if node.type == 'NORMAL_MAP'))
    normal.inputs['Strength'].default_value = 0.32

def is_hand(v, o, handed):
    hand = sum((g.weight for g in v.groups if o.vertex_groups[g.group].name.startswith(('hand_', 'index_', 'middle_', 'ring_', 'pinky_', 'thumb_'))))
    fore = sum((g.weight for g in v.groups if o.vertex_groups[g.group].name.startswith('lowerarm_')))
    return hand + 0.1 * fore >= handed

def remove_faces(o, predicate):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if predicate(f)], context='FACES')
    leftovers = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=leftovers, context='VERTS')
    bm.to_mesh(o.data)
    bm.free()
    o.data.update()

def crop_skin(o, key):
    bottom_neck = min((v.co.z for v in o.data.vertices if v.co.z > 1.31 and v.co.z < 1.43 and (abs(v.co.x) < 0.06)))
    neck_floor = bottom_neck + (0.052 if key == 'ivo' else 0.005)
    keep = [is_hand(v, o, 0.53) or (v.co.z >= neck_floor and abs(v.co.x) < 0.16) for v in o.data.vertices]
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not any((keep[v.index] for v in f.verts))], context='FACES')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bm.to_mesh(o.data)
    bm.free()
    o.data.update()
    # Jaw and lips, with the upper face held fixed. Mesh includes the actual lips.
    candidates = [v for v in o.data.vertices if abs(v.co.x) < 0.037 and v.co.y < -0.118 and (v.co.z > 1.42)]
    if not candidates:
        return
    face_tip = min((v.co.y for v in candidates))
    nose_z = min(candidates, key=lambda v: v.co.y).co.z
    lip_z = nose_z - 0.042
    for shape_name in ('mouth_open', 'mouth_press', 'brow_tense'):
        shape = o.shape_key_add(name=shape_name)
        for i, v in enumerate(o.data.vertices):
            x, y, z = v.co
            front = clamp((-y + face_tip + 0.063) / 0.04)
            if shape_name == 'brow_tense':
                w = math.exp(-((z - nose_z - 0.05) / 0.025) ** 2) * clamp(1.0 - abs(x) / 0.078) * front
                shape.data[i].co.z -= w * 0.006
                continue
            w = clamp(1.0 - abs(x) / 0.05) * clamp(1.0 - abs(z - lip_z + 0.014) / 0.033) * front
            if shape_name == 'mouth_open' and z < lip_z:
                shape.data[i].co.z -= w * 0.014
                shape.data[i].co.y += w * 0.004
            elif shape_name == 'mouth_press':
                shape.data[i].co.x *= 1.0 - w * 0.13
                shape.data[i].co.y -= w * 0.0025

def clamp(x):
    return min(1.0, max(0.0, x))

def skin_mesh(name, vertices, faces, material, rig, bone, uv=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    if uv:
        layer = mesh.uv_layers.new(name='UVMap')
        for loop in mesh.loops:
            layer.data[loop.index].uv = uv[loop.vertex_index]
    o.parent = rig
    group = o.vertex_groups.new(name=bone)
    group.add(list(range(len(vertices))), 1.0, 'REPLACE')
    mod = o.modifiers.new('Armature', 'ARMATURE')
    mod.object = rig
    o.data.materials.append(material)
    for f in mesh.polygons:
        f.use_smooth = True
    return o

def hat(rig, body, key):
    head = [v.co for v in body.data.vertices if v.co.z > 1.54]
    if key == 'intruder':
        top = max((v.z for v in head))
        band = top - 0.086
        xrad = max((abs(v.x) for v in head if v.z > band)) + 0.017
        ybounds = [v.y for v in head if v.z > band]
        yc = (min(ybounds) + max(ybounds)) * 0.5
        yrad = (max(ybounds) - min(ybounds)) * 0.5 + 0.017
        mat = pbr('Cap faded canvas', (0.068, 0.088, 0.085))
        rings = [(band, 1), (band + 0.022, 1.04), (band + 0.06, 0.94), (top + 0.014, 0.6), (top + 0.023, 0.03)]
        ring_mesh('Canvas cap', rings, xrad, yrad, yc, 72, mat, rig, 0.0015)
        verts = []
        for extension in (0.0, 1.0):
            for i in range(29):
                a = math.pi * (1.13 + 0.74 * i / 28)
                reach = extension * math.sin(math.pi * i / 28) * 0.66 + 0.95
                verts.append((math.cos(a) * xrad * reach, yc + math.sin(a) * yrad * reach, band - 0.008 - 0.015 * extension))
        faces = [(i, i + 1, 30 + i, 29 + i) for i in range(28)]
        o = skin_mesh('Canvas visor', verts, faces, mat, rig, 'head')
        solid = o.modifiers.new('Visor edge', 'SOLIDIFY')
        solid.thickness = 0.0035
        return
    top = max((v.z for v in head))
    band = top - 0.098
    xrad = max((abs(v.x) for v in head if v.z > band)) + 0.013
    ybounds = [v.y for v in head if v.z > band]
    yc = (min(ybounds) + max(ybounds)) * 0.5
    yrad = (max(ybounds) - min(ybounds)) * 0.5 + 0.012
    rings = [(band, 0.985), (band + 0.006, 1.04), (band + 0.026, 1.03), (band + 0.032, 1.048), (band + 0.045, 1.047), (band + 0.066, 1.022), (band + 0.092, 0.935), (band + 0.115, 0.767), (band + 0.134, 0.52), (band + 0.143, 0.29), (band + 0.146, 0.047)]
    ring_mesh('Red ribbed wool hat', rings, xrad, yrad, yc, 128, pbr('Rust dyed knit', (0.274, 0.047, 0.022)), rig, 0.0032)

def ring_mesh(name, rings, xrad, yrad, yc, n, mat, rig, rib):
    verts, uv = ([], [])
    for j, (z, s) in enumerate(rings):
        for i in range(n):
            a = math.tau * i / n
            fold = 1.0 + 0.008 * math.sin(7 * a + 0.54 * j) + 0.012 * math.cos(3 * a - 0.35 * j)
            x = (xrad * s * fold + rib * math.cos(a * n / 2)) * math.cos(a)
            y = yc + (yrad * s * fold + rib * math.cos(a * n / 2)) * math.sin(a)
            verts.append((x, y, z + 0.0026 * math.cos(a + 0.3) + 0.0016 * math.sin(7 * a + j * 0.7)))
            uv.append((i / n, j / (len(rings) - 1)))
    faces = []
    for j in range(len(rings) - 1):
        for i in range(n):
            u = j * n + i
            v = j * n + (i + 1) % n
            faces.append((u, v, v + n, u + n))
    faces.append(tuple(range((len(rings) - 1) * n, len(rings) * n)))
    return skin_mesh(name, verts, faces, mat, rig, 'head', uv)

def add_tool(rig, key):
    if key in ('ivo', 'shade'):
        return
    hand = rig.data.bones['hand_r']
    center = hand.head_local.lerp(hand.tail_local, 0.64)
    along = (hand.tail_local - hand.head_local).normalized()
    cross = along.cross(Vector((0, -1, 0))).normalized()
    center += cross * 0.022
    if key == 'mara':
        # Stamped open-ended wrench. The shallow bevel catches the practical light.
        pts = [(-0.009, -0.121), (0.009, -0.121), (0.009, 0.043), (0.026, 0.061), (0.025, 0.083), (0.016, 0.088), (0.011, 0.069), (-0.011, 0.069), (-0.016, 0.088), (-0.025, 0.083), (-0.026, 0.061), (-0.009, 0.043)]
        material = pbr('Brushed wrench steel', (0.28, 0.3, 0.3), 0.52, 0.73)
        thickness = 0.006
    else:
        pts = [(-0.011, -0.038), (0.01, -0.038), (0.012, 0.019), (0.023, 0.028), (0.093, 0.028), (0.093, 0.051), (-0.023, 0.051), (-0.028, 0.029)]
        material = pbr('Blued tool metal', (0.065, 0.07, 0.069), 0.52, 0.55)
        thickness = 0.007
    normal = along.cross(cross).normalized()
    verts = [center + u * along + v * cross + sign * normal * thickness for sign in (-1, 1) for u, v in pts]
    length = len(pts)
    faces = [tuple(range(length - 1, -1, -1)), tuple(range(length, length * 2))]
    faces += [(i, (i + 1) % length, (i + 1) % length + length, i + length) for i in range(length)]
    o = skin_mesh('HeldTool', verts, faces, material, rig, 'hand_r')
    b = o.modifiers.new('Rounded steel edge', 'BEVEL')
    b.width = 0.0022
    b.segments = 2
    for f in o.data.polygons:
        f.use_smooth = False

def add_cuff(rig, jeans, key):
    if key != 'ivo':
        return
    # A folded trouser hem and a dull clip distinguish the courier at the timber.
    leg = [v.co for v in jeans.data.vertices if v.co.x > 0.04 and v.co.z < 0.25]
    bottom = min((v.z for v in leg))
    leg = [v for v in leg if v.z < bottom + 0.028]
    xc = (min((v.x for v in leg)) + max((v.x for v in leg))) / 2
    yc = (min((v.y for v in leg)) + max((v.y for v in leg))) / 2
    rx = (max((v.x for v in leg)) - min((v.x for v in leg))) / 2 + 0.003
    ry = (max((v.y for v in leg)) - min((v.y for v in leg))) / 2 + 0.004
    n = 30
    verts = [(xc + math.cos(i * math.tau / n) * rx, yc + math.sin(i * math.tau / n) * ry, bottom + 0.01 + j * 0.036) for j in range(2) for i in range(n)]
    faces = [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    skin_mesh('Folded ankle cuff', verts, faces, pbr('Frayed cuff canvas', (0.36, 0.3, 0.21)), rig, 'calf_l')
    x = xc + 0.008
    y = yc - ry - 0.003
    z = bottom + 0.037
    verts = [(x + u * 0.01, y + v * 0.003, z + w * 0.015) for v in (-1, 1) for u, w in [(-1, -1), (1, -1), (1, 1), (-1, 1)]]
    faces = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    skin_mesh('Trouser retaining clip', verts, faces, pbr('Dull aluminum clip', (0.29, 0.31, 0.29), 0.55, 0.59), rig, 'calf_l')
CUP_CENTER = Vector((-0.048, -0.37, 1.21))

def enamel_cup(rig):
    n = 64
    cup_shell = [(-0.045, 0.041), (-0.041, 0.045), (0.021, 0.048), (0.044, 0.052), (0.049, 0.051), (0.049, 0.047), (0.039, 0.045), (-0.03, 0.039), (-0.036, 0.035)]
    verts = [CUP_CENTER + Vector((math.cos(i * math.tau / n) * r, math.sin(i * math.tau / n) * r, z)) for z, r in cup_shell for i in range(n)]
    faces = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(len(cup_shell) - 1) for i in range(n)]
    faces.extend([tuple(reversed(range(n))), tuple(range((len(cup_shell) - 1) * n, len(cup_shell) * n))])
    shell_count = len(faces)
    # Swept round metal handle, attached at each end.
    for j in range(21):
        a = math.pi * j / 20
        for i in range(10):
            b = i * math.tau / 10
            verts.append(CUP_CENTER + Vector((0.044 + math.sin(a) * (0.027 + 0.004 * math.cos(b)), 0.004 * math.sin(b), math.cos(a) * (0.027 + 0.004 * math.cos(b)))))
    offset = n * len(cup_shell)
    for j in range(20):
        for i in range(10):
            faces.append((offset + 10 * j + i, offset + 10 * j + (i + 1) % 10, offset + 10 * (j + 1) + (i + 1) % 10, offset + 10 * (j + 1) + i))
    o = skin_mesh('EnamelCup', verts, faces, pbr('Ivory fired enamel', (0.61, 0.58, 0.43), 0.42, 0.24), rig, 'pelvis')
    o.data.materials.append(pbr('Blue steel rim', (0.031, 0.065, 0.079), 0.42, 0.51))
    o.data.materials.append(pbr('Exposed chipped iron', (0.076, 0.061, 0.048), 0.63, 0.44))
    o.data.materials.append(pbr('Tea', (0.109, 0.05, 0.018), 0.24, 0.05))
    for i, f in enumerate(o.data.polygons):
        if 3 * n <= i < 5 * n or i >= shell_count:
            f.material_index = 1
        if i in (12 + n, 13 + n, 14 + n, 45 + 2 * n, 46 + 2 * n, 46 + 3 * n, 27 + 3 * n, 28 + 3 * n, 56 + 4 * n):
            f.material_index = 2
    # Tea surface follows the cup. Its dark surface catches a small lantern reflection.
    verts = [CUP_CENTER + Vector((math.cos(i * math.tau / n) * 0.044, math.sin(i * math.tau / n) * 0.044, 0.019)) for i in range(n)]
    liquid = skin_mesh('CupTea', verts, [tuple(range(n))], o.data.materials[3], rig, 'pelvis')
    # A common mesh instance keeps cup and tea visibility synchronized.
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    liquid.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.join()

def cradle_cup(rig, side, s):
    pelvis = rig.pose.bones['pelvis']
    center = pelvis.matrix @ pelvis.bone.matrix_local.inverted() @ CUP_CENTER
    target = center + Vector((s * (0.067 if s > 0 else 0.047), 0.041, -0.02 - 0.011 * s))
    upper = rig.pose.bones['upperarm_' + side]
    fore = rig.pose.bones['lowerarm_' + side]
    hand = rig.pose.bones['hand_' + side]
    arm = (fore.head - upper.head).length
    forearm = (hand.head - fore.head).length
    ray = (target - upper.head).normalized()
    bend = Vector((s * 0.35, 0.11, -1.0))
    bend = (bend - ray * bend.dot(ray)).normalized()
    distance = min((target - upper.head).length, arm + forearm - 0.006)
    elbow_offset = (arm * arm + distance * distance - forearm * forearm) / (2 * distance)
    elbow = upper.head + ray * elbow_offset + bend * math.sqrt(max(0, arm * arm - elbow_offset * elbow_offset))
    aim(rig, 'upperarm_' + side, 'lowerarm_' + side, elbow - upper.head)
    aim(rig, 'lowerarm_' + side, 'hand_' + side, target - elbow)
    aim(rig, 'hand_' + side, 'middle_01_' + side, (-s * 0.47, -0.84, 0.22 + s * 0.12))
    normal = (rig.pose.bones['index_01_' + side].head - hand.head).cross(rig.pose.bones['pinky_01_' + side].head - hand.head)
    axis = (rig.pose.bones['middle_01_' + side].head - hand.head).normalized()
    normal = (normal - axis * normal.dot(axis)).normalized()
    desired = Vector((s, 0, -0.13))
    desired = (desired - axis * desired.dot(axis)).normalized()
    twist = math.atan2(normal.cross(desired).dot(axis), normal.dot(desired))
    rotate_global(rig, 'hand_' + side, axis, twist)

def deform_shade(point):
    x, y, z = point
    sign = 1 if x > 0 else -1
    arm = clamp((abs(x) - 0.155) / 0.37)
    shoulder = (0.06 if sign > 0 else -0.036) * math.exp(-((z - 1.32) / 0.21) ** 2) * clamp(abs(x) / 0.19)
    x = x * (0.91 if z < 0.77 else 1.0) + sign * (0.047 + 0.028 * (sign > 0)) * arm
    y = y + 0.059 * arm * sign - 0.043 * math.exp(-((z - 1.3) / 0.22) ** 2)
    z = z + shoulder - (0.113 + 0.066 * (sign > 0)) * arm
    return Vector((x, y, z))

def shade_mantle(rig):
    cloth = pbr('Waterlogged black canvas', (0.066, 0.062, 0.07), 0.98)
    ridge = pbr('Salt on raised seams', (0.108, 0.103, 0.118), 0.99)
    dark = pbr('Hood lining', (0.014, 0.015, 0.021), 0.96)
    n = 86
    mantle = [(0.39, 0.236, 0.116, 0.04), (0.53, 0.229, 0.131, 0.039), (0.71, 0.202, 0.132, 0.057), (0.87, 0.219, 0.156, 0.06), (1.06, 0.245, 0.174, 0.055), (1.22, 0.295, 0.182, 0.038), (1.33, 0.302, 0.169, 0.029), (1.43, 0.182, 0.14, 0.018), (1.48, 0.103, 0.101, 0.014)]
    verts = []
    faces = []
    for j, (z, rx, ry, ycenter) in enumerate(mantle):
        for i in range(n):
            # The cloak is open at the front. The ragged hem trails off-center.
            a = math.tau * i / (n - 1)
            a = math.radians(-67) + a * (0.882 + 0.012 * j)
            fold = 1 + 0.046 * math.sin(13 * a + 0.55 * j) + 0.073 * math.sin(6 * a - 0.54 * j) + 0.028 * math.sin(27 * a + 0.22 * j)
            gap = 1.0 if j < 2 else 0.35
            hem = gap * (0.092 * math.sin(a + 1.28) + 0.054 * math.sin(4 * a - 0.1) + 0.026 * math.sin(12 * a + 0.5))
            verts.append((0.022 + 0.024 * (j / 8) ** 3 + rx * fold * math.cos(a), ycenter + ry * fold * math.sin(a), z + hem))
    for j in range(len(mantle) - 1):
        for i in range(n - 1):
            u = j * n + i
            faces.append((u, u + 1, u + n + 1, u + n))
    o = skin_mesh('Continuous woven mantle', verts, faces, cloth, rig, 'pelvis')
    o.data.materials.append(ridge)
    o.data.materials.append(dark)
    for i, f in enumerate(o.data.polygons):
        column = i % (n - 1)
        if column in (1, n - 3, 26, 53) and (i // (n - 1) + column) % 5 != 0:
            f.material_index = 1
    bone_groups = {name: o.vertex_groups.new(name=name) for name in ('spine_02', 'spine_03', 'thigh_l', 'thigh_r', 'upperarm_l', 'upperarm_r', 'neck_01')}
    for j, (z, _, _, _) in enumerate(mantle):
        for i in range(n):
            index = j * n + i
            x, y, _ = verts[index]
            side = 'l' if x > 0 else 'r'
            if z <= 0.71:
                minimum = max(0.05, (z - 0.39) / 0.45)
                weight = (1 - minimum) * min(0.59, abs(x) * 2.7)
                o.vertex_groups['pelvis'].add([index], 1 - weight, 'REPLACE')
                bone_groups['thigh_' + side].add([index], weight, 'REPLACE')
            elif z < 1.3:
                weight = clamp((z - 0.85) / 0.39)
                o.vertex_groups['pelvis'].add([index], 1 - weight, 'REPLACE')
                bone_groups['spine_02'].add([index], weight, 'REPLACE')
            else:
                sleeve = clamp((abs(x) - 0.15) / 0.24) * 0.48
                collar = 0.32 if j >= 7 else 0.0
                o.vertex_groups['pelvis'].remove([index])
                bone_groups['spine_03'].add([index], 1 - sleeve - collar, 'REPLACE')
                bone_groups['upperarm_' + side].add([index], sleeve, 'REPLACE')
                bone_groups['neck_01'].add([index], collar, 'REPLACE')
    # Deep hood. The rim hangs in front of the recessed face.
    hood = [(-0.161, 0.117, 0.138), (-0.154, 0.137, 0.153), (-0.115, 0.151, 0.165), (-0.036, 0.157, 0.165), (0.053, 0.141, 0.152), (0.105, 0.089, 0.108), (0.128, 0.025, 0.033), (0.132, 0.004, 0.006)]
    verts = []
    faces = []
    n = 74
    for j, (y, rx, rz) in enumerate(hood):
        for i in range(n):
            a = math.tau * i / n
            ripple = 1 + 0.038 * math.sin(9 * a + j * 0.41) + 0.055 * math.sin(5 * a + j * 0.34)
            x = 0.018 + rx * ripple * math.cos(a) + 0.02 * math.sin(a)
            z = 1.585 + rz * ripple * math.sin(a) + 0.029 * math.cos(a)
            verts.append((x, y + 0.02 * math.cos(a) + 0.018 * max(0, math.sin(a)), z))
    for j in range(len(hood) - 1):
        for i in range(n):
            a = j * n + i
            b = j * n + (i + 1) % n
            faces.append((a, a + n, b + n, b))
    faces.append(tuple(range((len(hood) - 1) * n, len(hood) * n)))
    o = skin_mesh('Deep double-layer hood', verts, faces, cloth, rig, 'head')
    o.data.materials.append(ridge)
    for i in range(n):
        o.data.polygons[i].material_index = 1 if i % 4 == 0 else 0
    contour = [(0.102, 0.11, -0.126), (0.092, 0.089, -0.113), (0.063, 0.061, -0.109), (0.004, 0.004, -0.102)]
    verts = []
    faces = []
    for j, (rx, rz, y) in enumerate(contour):
        for i in range(n):
            a = math.tau * i / n
            verts.append((0.016 + rx * math.cos(a) + 0.023 * math.sin(a), y + 0.006 * math.cos(6 * a + j), 1.577 + rz * math.sin(a) + 0.023 * math.cos(a)))
    for j in range(len(contour) - 1):
        for i in range(n):
            a = j * n + i
            b = j * n + (i + 1) % n
            faces.append((a, a + n, b + n, b))
    faces.append(tuple(range((len(contour) - 1) * n, len(contour) * n)))
    skin_mesh('Recessed wet hood lining', verts, faces, dark, rig, 'head')

def add_identity_details(rig, body, key):
    if key == 'ivo':
        return
    # A dark inner layer terminates cleanly under the lapels.
    under = pbr('Ribbed undershirt', (0.042, 0.033, 0.026) if key == 'mara' else (0.03, 0.034, 0.027))
    neck = [v.co for v in body.data.vertices if 1.35 < v.co.z < 1.47 and abs(v.co.x) < 0.084]
    z0 = min((v.z for v in neck if v.z > 1.389))
    if key == 'mara':
        ribs = [(z0 - 0.093, 1.53), (z0 - 0.044, 1.11), (z0 - 0.018, 1.038), (z0 + 0.004, 1.007), (z0 + 0.009, 0.996)]
    else:
        ribs = [(z0 - 0.112, 1.52), (z0 - 0.071, 1.41), (z0 - 0.051, 1.28), (z0 - 0.049, 1.27)]
    verts = []
    count = 64
    for layer, (z, scale) in enumerate(ribs):
        for i in range(count):
            a = math.tau * i / count
            rib = 0.0011 * math.cos(a * count / 2)
            verts.append(((0.076 * scale + rib) * math.cos(a), -0.018 + (0.075 * scale + rib) * math.sin(a), z + (0.008 * math.sin(a + 0.6) if key == 'mara' else -0.02 * max(0, -math.sin(a)))))
    faces = [(j * count + i, j * count + (i + 1) % count, (j + 1) * count + (i + 1) % count, (j + 1) * count + i) for j in range(len(ribs) - 1) for i in range(count)]
    material = under
    o = skin_mesh('Knitted collar', verts, faces, material, rig, 'spine_03')
    # Blend the top of the knit into the collar as the head turns.
    g = o.vertex_groups.new(name='neck_01')
    for j in range(1, len(ribs)):
        w = min(0.92, j / (len(ribs) - 1))
        idx = list(range(j * count, (j + 1) * count))
        g.add(idx, w, 'REPLACE')
        o.vertex_groups['spine_03'].add(idx, 1 - w, 'REPLACE')
    if key == 'mara':
        hand = rig.data.bones['hand_l'].head_local
        axis = (rig.data.bones['hand_l'].tail_local - hand).normalized()
        u = axis.cross(Vector((0, 0, 1))).normalized()
        v = axis.cross(u)
        center = hand - axis * 0.002
        verts = []
        for depth in (-0.009, 0.01):
            for i in range(22):
                a = math.tau * i / 22
                verts.append(center + axis * depth + 0.028 * math.cos(a) * u + 0.026 * math.sin(a) * v)
        faces = [(i, (i + 1) % 22, (i + 1) % 22 + 22, i + 22) for i in range(22)]
        skin_mesh('Watch strap', verts, faces, pbr('Worn leather band', (0.034, 0.027, 0.016)), rig, 'hand_l')
        center += v * 0.026
        verts = [center + u * x + axis * y + v * z for z in (0.0, 0.007) for x, y in ((-0.014, -0.013), (0.014, -0.013), (0.014, 0.013), (-0.014, 0.013))]
        faces = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
        o = skin_mesh('Field watch', verts, faces, pbr('Watch steel', (0.18, 0.21, 0.19), 0.55, 0.6), rig, 'hand_l')
        o.data.materials.append(pbr('Clouded watch glass', (0.072, 0.1, 0.097), 0.39, 0.2))
        o.data.polygons[1].material_index = 1

def assemble_character(key, source_dir, makehuman_dir, destination):
    style = STYLES[key]
    skin = style['skin']
    skin_material = makehuman_dir / 'skins' / skin / f'{skin}.mhmat'
    diffuse_line = next((line for line in skin_material.read_text().splitlines() if line.startswith('diffuseTexture ')))
    skin_path = skin_material.parent / diffuse_line.split(maxsplit=1)[1]
    joint_offsets = json.loads((source_dir / 'base_body.joints.json').read_text())['morphs']
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 30
    loaded = import_asset(source_dir, 'base_body_anim')
    rig = next((o for o in loaded if o.type == 'ARMATURE'))
    rig.name = 'CharacterRig'
    rig.animation_data_clear()
    for a in list(bpy.data.actions):
        if a.name not in ('idle', 'walk', 'run'):
            bpy.data.actions.remove(a)
    for o in list(loaded):
        if o.type != 'MESH':
            continue
        if o.parent != rig or o.name in ('Tongue', 'Teeth') or (key == 'shade' and o.name != 'Body'):
            bpy.data.objects.remove(o, do_unlink=True)
            continue
        keep = ('blink_left', 'blink_right') if o.name in ('Body', 'Eyelashes') else ('look_left', 'look_right', 'look_up', 'look_down') if o.name == 'Eyes' else ()
        mesh_shape(o, style['morph'], keep)
        if o.name == 'Body':
            body = o
            override_skin(o.data.materials[0], skin_path)
            crop_skin(o, key)
            if key == 'shade':
                tint_material(o.data.materials[0], style['tint'])
                remove_faces(o, lambda f: f.calc_center_median().z > 1.29 and abs(f.calc_center_median().x) < 0.13)
        elif o.name == 'Eyes':
            tint_material(o.data.materials[1], (0.094, 0.058, 0.028) if key != 'ivo' else (0.07, 0.073, 0.042))
        elif o.name == 'Eyelashes':
            tint_material(o.data.materials[0], (0.045, 0.03, 0.025))
        bpy.context.view_layer.update()
    for name, color in style['assets']:
        clothes = import_asset(source_dir, name)
        imported_rigs = [o for o in clothes if o.type == 'ARMATURE']
        for o in clothes:
            if o.type != 'MESH':
                continue
            if not len(o.data.materials):
                bpy.data.objects.remove(o, do_unlink=True)
                continue
            mesh_shape(o, style['morph'])
            o.parent = rig
            for mod in o.modifiers:
                if mod.type == 'ARMATURE':
                    mod.object = rig
            tint_material(o.data.materials[0], color)
            if name == 'clothing_jeans':
                jeans = o
            if name in ('hair_short04', 'hair_short02'):
                remove_faces(o, lambda f: f.calc_center_median().z > (1.58 if key == 'ivo' else 1.61))
        for o in imported_rigs:
            bpy.data.objects.remove(o, do_unlink=True)
    if key == 'shade':
        for o in rig.children:
            if o.type == 'MESH':
                for v in o.data.vertices:
                    v.co = deform_shade(v.co)
                if o.data.shape_keys:
                    for pose_shape in o.data.shape_keys.key_blocks:
                        for point in pose_shape.data:
                            point.co = deform_shade(point.co)
    # Bake joint-centre shifts into the bind pose. Keep the source bone orientation.
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    for b in rig.data.edit_bones:
        b.use_connect = False
    for b in rig.data.edit_bones:
        d = Vector()
        for name, w in style['morph'].items():
            ox, oy, oz = joint_offsets.get(name, {}).get(b.name, (0, 0, 0))
            d += Vector((ox, -oz, oy)) * w
        b.head += d
        b.tail += d
        if key == 'shade':
            b.head = deform_shade(b.head)
            b.tail = deform_shade(b.tail)
    bpy.ops.object.mode_set(mode='OBJECT')
    if key == 'shade':
        shade_mantle(rig)
    else:
        if key != 'mara':
            hat(rig, body, key)
        add_identity_details(rig, body, key)
    if key == 'mara':
        enamel_cup(rig)
    add_tool(rig, key)
    add_cuff(rig, jeans, key)
    height = 1.68 if key == 'shade' else max((v.co.z for v in body.data.vertices))
    rig.scale = (style['height'] / height,) * 3
    poses(rig, key)
    rig.animation_data.action = None
    scene.frame_set(0)
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(
        filepath=str(destination),
        export_format="GLB",
        export_animation_mode="ACTIONS",
        export_animations=True,
        export_frame_range=False,
        export_yup=True,
        export_all_influences=False,
        export_morph=True,
        export_morph_normal=True,
        export_morph_animation=False,
        export_materials="EXPORT",
        export_apply=False,
        export_extras=False,
        export_image_format="AUTO",
        export_optimize_animation_size=True,
        export_merge_animation="NONE",
    )

def rotate_global(rig, bone, axis, angle):
    p = rig.pose.bones[bone]
    q = Quaternion(Vector(axis), angle)
    m = p.matrix.copy()
    trans = m.translation.copy()
    m = q.to_matrix().to_4x4() @ m
    m.translation = trans
    p.matrix = m
    bpy.context.view_layer.update()

def aim(rig, bone, child, direction):
    bpy.context.view_layer.update()
    p = rig.pose.bones[bone]
    current = (rig.pose.bones[child].head - p.head).normalized()
    desired = Vector(direction).normalized()
    rot = current.rotation_difference(desired)
    mat = p.matrix.copy()
    coord = mat.translation.copy()
    mat = rot.to_matrix().to_4x4() @ mat
    mat.translation = coord
    p.matrix = mat
    bpy.context.view_layer.update()

def plant_foot(rig, side, target):
    thigh = rig.pose.bones['thigh_' + side]
    calf = rig.pose.bones['calf_' + side]
    foot = rig.pose.bones['foot_' + side]
    start = thigh.head
    a = (calf.head - start).length
    b = (foot.head - calf.head).length
    step = Vector(target) - start
    dist = min(step.length, a + b - 0.004)
    ray = step.normalized()
    ahead = Vector((0, -1, 0))
    pole = (ahead - ray * ahead.dot(ray)).normalized()
    d = (a * a + dist * dist - b * b) / (2 * dist)
    knee = start + d * ray + math.sqrt(max(0, a * a - d * d)) * pole
    aim(rig, 'thigh_' + side, 'calf_' + side, knee - start)
    aim(rig, 'calf_' + side, 'foot_' + side, Vector(target) - knee)
    aim(rig, 'foot_' + side, 'ball_' + side, (0.017 if side == 'l' else -0.017, -1, -0.47))

def pose(rig, key, name, t):
    breath = math.sin(math.tau * t)
    lateral = math.cos(math.tau * t)
    pelvis = rig.pose.bones['pelvis']
    bias = 0.021 if key == 'ivo' else -0.011
    dz = 0
    forward = 0
    pitch = 0.23 if key == 'shade' else 0.05
    if name.startswith('sit'):
        dz = -0.374 if key == 'mara' else -0.394
        forward = 0.021
        pitch = 0.15 if name != 'sit_work' else 0.24
    elif name in ('hide', 'flinch'):
        dz = -0.325 if name == 'hide' else -0.23
        forward = -0.07
        pitch = 0.42 if name == 'hide' else 0.22
    elif name == 'brace':
        dz = -0.12
        forward = 0.07
        pitch = 0.2
    elif name == 'work':
        dz = -0.046
        pitch = 0.18
    elif name == 'shade_stalk':
        dz = -0.047 + 0.024 * abs(breath)
        forward = 0.039
        pitch = 0.36 + 0.054 * lateral
    elif name == 'shade_fold':
        pulse = math.sin(t * math.pi * 0.5)
        dz = -0.1 - 0.25 * pulse
        forward = 0.11 * pulse
        pitch = -0.15 + 0.76 * pulse
    elif name == 'kick':
        dz = -0.031 * abs(breath)
    elif name in ('alert', 'recoil'):
        pitch = 0.2 - (0.12 * math.sin(math.pi * t) if name == 'recoil' else 0.0)
    mat = pelvis.matrix.copy()
    mat.translation += Vector((bias, -forward, dz + 0.004 * breath))
    pelvis.matrix = mat
    bpy.context.view_layer.update()
    rotate_global(rig, 'spine_02', (1, 0, 0), pitch * 0.5)
    rotate_global(rig, 'spine_03', (1, 0, 0), pitch * 0.56 + 0.015 * breath)
    rotate_global(rig, 'head', (1, 0, 0), -0.74 * pitch + 0.025 * lateral + (0.095 if name in ('sit_work', 'work') else 0))
    rotate_global(rig, 'head', (0, 0, 1), (0.08 if key == 'mara' else -0.1) * breath)
    if key == 'mara' and name.startswith('sit'):
        rotate_global(rig, 'spine_03', (0, 1, 0), -0.05)
        rotate_global(rig, 'head', (0, 1, 0), 0.063 + 0.019 * lateral)
        rotate_global(rig, 'head', (0, 0, 1), -0.028 + 0.087 * breath)
    if key == 'shade':
        rotate_global(rig, 'spine_03', (0, 1, 0), -0.17 + 0.12 * breath)
        rotate_global(rig, 'head', (0, 1, 0), 0.28 + 0.18 * lateral)
        rotate_global(rig, 'head', (0, 0, 1), -0.15)
    if name == 'flinch':
        rotate_global(rig, 'head', (0, 1, 0), -0.22)
    for side, s in [('l', 1), ('r', -1)]:
        arm = (s * 0.14, 0.1, -0.98)
        fore = (s * 0.02, -0.32, -0.95)
        foot = rig.data.bones['foot_' + side].head_local
        fx, fy, fz = foot
        if name.startswith('sit'):
            fx *= 0.8
            fy -= 0.41 if s > 0 else 0.35
            arm = (s * 0.12, -0.53, -0.82)
            fore = (-s * 0.22, -0.92, -0.3) if name == 'sit' else (-s * 0.35, -0.92, 0.05)
        if name in ('talk', 'sit_talk') and s < 0:
            arm = (s * 0.22, -0.54 - 0.14 * breath, -0.7)
            fore = (-s * 0.43 + 0.09 * lateral, -0.88, 0.28 + 0.21 * breath)
        if name in ('work', 'brace'):
            arm = (s * 0.05, -0.67, -0.71)
            fore = (-s * 0.22, -0.94, 0.17 + 0.15 * breath)
            fy += s * 0.08
        if name in ('hide', 'flinch'):
            fy -= 0.22 if s > 0 else 0.12
            fx *= 0.86
            arm = (s * 0.31, -0.48, -0.67)
            fore = (-s * 0.18, -0.88, 0.56 if name == 'flinch' else -0.47)
        if name in ('alert', 'recoil'):
            arm = (s * 0.15, -0.7, -0.66) if s > 0 else (s * 0.16, -0.93, -0.22)
            fore = (-s * 0.53, -0.68, 0.33) if s > 0 else (-s * 0.03, -1.0, 0.0)
            fy += s * 0.09
            if name == 'recoil' and s < 0:
                fore = (-0.03, -1, 0.45 * math.sin(math.pi * t) ** 2)
        if key == 'shade':
            phase = math.sin(math.tau * t + s * math.pi * 0.5)
            arm = (s * (0.34 - 0.071 * lateral), -0.38 - 0.15 * s, -0.83)
            fore = (s * 0.08, -0.34 - 0.22 * breath, -0.81 + 0.28 * s)
            if name == 'shade_stalk':
                fy += 0.23 * phase
                fz += 0.09 * max(0, phase)
                arm = (arm[0], arm[1] - 0.24 * phase, arm[2])
            elif name == 'shade_fold':
                fold = math.sin(t * math.pi * 0.5)
                fy += 0.1 + 0.14 * s + 0.14 * phase
                fz += 0.1 * max(0.0, phase)
                arm = (s * 0.5, -0.48 - 0.15 * fold, -0.75 + 0.18 * fold)
                fore = (-s * 0.64, -0.31, 0.63 * fold)
        if name == 'kick' and s < 0:
            pulse = math.sin(math.pi * t)
            fy -= 0.63 * pulse
            fz += 0.19 * pulse
            arm = (s * 0.32, 0.45 * pulse, -0.85)
        if key == 'ivo' and name == 'stand':
            fy += 0.075 if s > 0 else -0.025
            fx *= 0.82
        plant_foot(rig, side, (fx, fy, fz))
        aim(rig, 'upperarm_' + side, 'lowerarm_' + side, arm)
        aim(rig, 'lowerarm_' + side, 'hand_' + side, fore)
        if name.startswith('sit') or name in ('talk', 'work', 'brace', 'alert', 'recoil', 'hide', 'flinch'):
            hand_dir = (fore[0] * 0.8, fore[1], fore[2] - 0.04)
            aim(rig, 'hand_' + side, 'middle_01_' + side, hand_dir)
        holding_cup = key == 'mara' and name.startswith('sit')
        if holding_cup:
            cradle_cup(rig, side, s)
        for finger in ('index', 'middle', 'ring', 'pinky'):
            for segment in ('01', '02', '03'):
                p = rig.pose.bones[f'{finger}_{segment}_{side}']
                amount = 0.38 if holding_cup else 0.22 if name in ('alert', 'recoil', 'brace', 'work') else 0.09
                # Flex the distal joints back along each handed palm.
                p.rotation_quaternion = Quaternion((1, 0, 0), amount * (-1 if side == 'r' else 1))
    bpy.context.view_layer.update()

def poses(rig, key):
    specs = {'stand': 90, 'sit': 90, 'sit_talk': 54, 'sit_work': 68, 'talk': 84, 'work': 72, 'brace': 72, 'hide': 66, 'flinch': 26, 'alert': 59, 'recoil': 7, 'kick': 14}
    if key == 'shade':
        specs = {'stand': 78, 'shade_stalk': 38, 'shade_fold': 30}
    base = bpy.data.actions.get('idle')
    if base:
        bpy.data.actions.remove(base)
    anim = rig.animation_data_create()
    all_actions = [bpy.data.actions.get('walk'), bpy.data.actions.get('run')]
    for name, total in specs.items():
        a = bpy.data.actions.new(name)
        a.use_fake_user = True
        anim.action = a
        for fraction in (0, 0.25, 0.5, 0.75, 1):
            for b in rig.pose.bones:
                b.rotation_mode = 'QUATERNION'
                b.matrix_basis.identity()
            bpy.context.view_layer.update()
            pose(rig, key, name, fraction)
            frame = 1 + int(total * fraction)
            for b in rig.pose.bones:
                b.keyframe_insert('rotation_quaternion', frame=frame, group=b.name)
                if b.name == 'pelvis':
                    b.keyframe_insert('location', frame=frame, group=b.name)
        all_actions.append(a)
    for a in all_actions:
        if a and a.slots:
            a.use_fake_user = True
            anim.action = None
            track = anim.nla_tracks.new()
            track.name = a.name
            track.strips.new(a.name, 1, a)
            track.mute = True
