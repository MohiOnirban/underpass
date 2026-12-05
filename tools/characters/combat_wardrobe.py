"""Original folds, cargo seams, canvas equipment and padded clothing for the combat cast."""
import math

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

from assemble import pbr, remove_faces, skin_mesh


def fabric(name, color, roughness=0.83):
    material = pbr(name, color, roughness)
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    shader = nodes.get('Principled BSDF')
    side = 256
    y, x = np.indices((side, side), dtype=np.float32)
    diagonal = 0.39 * np.sin((x + 0.5 * y) * math.tau / 3.0) + 0.32 * np.cos(y * math.tau / 4.0)
    warp = np.sin(x * math.tau / 5.1) * np.cos(y * math.tau / 4.8)
    abrasion = 0.065 * (np.sin(0.14 * x + 0.08 * y) + np.cos(0.04 * x - 0.16 * y) + np.sin(0.083 * x) * np.cos(0.09 * y))
    noise = np.random.default_rng(893).random((side, side), dtype=np.float32) - 0.5
    wear = 1.0 + diagonal * 0.12 + warp * 0.056 + abrasion * 0.42 + noise * 0.10
    albedo = bpy.data.images.new(name + ' color', width=side, height=side, alpha=False)
    rgba = np.ones((side, side, 4), dtype=np.float32)
    for channel in range(3):
        rgba[..., channel] = (color[channel] ** (1 / 2.2) * wear).clip(0.0, 1.0)
    albedo.pixels.foreach_set(rgba.ravel())
    albedo.pack()
    diffuse = nodes.new('ShaderNodeTexImage')
    diffuse.image = albedo
    links.new(diffuse.outputs['Color'], shader.inputs['Base Color'])
    normal_image = bpy.data.images.get('Combat canvas weave')
    if normal_image is None:
        normal_image = bpy.data.images.new('Combat canvas weave', width=side, height=side, alpha=False)
        normal_image.colorspace_settings.name = 'Non-Color'
        dy, dx = np.gradient(diagonal * 0.38 + warp * 0.29 + noise * 0.21)
        normal = np.stack((-dx, -dy, np.ones_like(dx)), axis=-1)
        normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
        rgba[..., :3] = (normal + 1) * 0.5
        normal_image.pixels.foreach_set(rgba.ravel())
        normal_image.pack()
    texture = nodes.new('ShaderNodeTexImage')
    texture.image = normal_image
    relief = nodes.new('ShaderNodeNormalMap')
    relief.inputs['Strength'].default_value = 0.44
    links.new(texture.outputs['Color'], relief.inputs['Color'])
    links.new(relief.outputs['Normal'], shader.inputs['Normal'])
    return material


class Surface:
    def __init__(self, mesh):
        self.mesh = mesh
        vertices = mesh.data.vertices
        self.tree = BVHTree.FromPolygons([v.co for v in vertices], [p.vertices for p in mesh.data.polygons])
        self.nearest = KDTree(len(vertices))
        for vertex in vertices:
            self.nearest.insert(vertex.co, vertex.index)
        self.nearest.balance()

    def face(self, x, z, direction, gap=0.008):
        source = Vector((x, 0.65 * direction, z))
        found, _, _, _ = self.tree.ray_cast(source, (0, -direction, 0))
        if found is None:
            found, _, _, _ = self.tree.find_nearest((x, 0.11 * direction, z))
            found.x, found.z = x, z
        return (found.x, found.y + gap * direction, found.z)

    def skin_weights(self, obj):
        obj.vertex_groups.clear()
        groups = [obj.vertex_groups.new(name=group.name) for group in self.mesh.vertex_groups]
        for vert in obj.data.vertices:
            blend = {}
            for _, index, dist in self.nearest.find_n(vert.co, 4):
                scale = 1.0 / (0.0036 + dist ** 2)
                for item in self.mesh.data.vertices[index].groups:
                    blend[item.group] = blend.get(item.group, 0.0) + item.weight * scale
            candidates = sorted(blend.items(), key=lambda item: item[1], reverse=True)[:4]
            total = sum(weight for _, weight in candidates)
            for index, weight in candidates:
                if weight > total * 0.008:
                    groups[index].add([vert.index], weight / total, 'REPLACE')


def padded(name, rig, skin, material, center, size, yaw=0.0, surface=None):
    """Closed sewn pouch or pad with a rounded stitched edge and uneven soft sides."""
    vertices, uv = [], []
    points = 24
    for ring, (depth, scale) in enumerate([(-1.0, 0.72), (-0.70, 0.93), (0.50, 1.0), (0.94, 0.90), (1.0, 0.75)]):
        for i in range(points):
            t = math.tau * i / points
            x = math.copysign(abs(math.cos(t)) ** 0.42, math.cos(t))
            z = math.copysign(abs(math.sin(t)) ** 0.49, math.sin(t))
            x *= size[0] * 0.5 * scale
            z *= size[2] * 0.5 * scale
            y = depth * size[1] * 0.5
            y += math.sin(6 * t + ring * 0.7) * size[1] * 0.041
            vertices.append((
                center[0] + x * math.cos(yaw) - y * math.sin(yaw),
                center[1] + x * math.sin(yaw) + y * math.cos(yaw),
                center[2] + z,
            ))
            uv.append((0.5 + x / size[0], 0.5 + z / size[2]))
    faces = [tuple(reversed(range(points)))]
    for j in range(4):
        for i in range(points):
            next_index = (i + 1) % points
            faces.append((j * points + i, j * points + next_index, (j + 1) * points + next_index, (j + 1) * points + i))
    faces.append(tuple(range(4 * points, 5 * points)))
    obj = skin_mesh(name, vertices, faces, material, rig, skin, uv)
    # The front and back faces have opposite winding after rotation, independent of the chosen side.
    flip_normals(obj)
    if surface is not None:
        surface.skin_weights(obj)
    return obj


def flip_normals(obj):
    import bmesh
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))
    mesh.to_mesh(obj.data)
    mesh.free()


def ribbon(name, rig, surface, cloth, points, width, side, gap=0.009):
    # Inset ridged edges catch the light without relying on a view-facing plane.
    vertices, mapping, faces = [], [], []
    segments = len(points)
    for i, point in enumerate(points):
        origin = Vector(point)
        start = Vector(points[max(0, i - 1)])
        end = Vector(points[min(segments - 1, i + 1)])
        along = (end - start).normalized()
        across = Vector((-along.y, along.x))
        for j, displacement in enumerate((-0.5, -0.40, 0.40, 0.5)):
            x, z = origin + across * width * displacement
            vertices.append(surface.face(x, z, side, gap + (0.003 if j in (1, 2) else 0)))
            mapping.append((j / 3, i * 0.22))
    for i in range(segments - 1):
        for j in range(3):
            k = i * 4 + j
            face = (k, k + 1, k + 5, k + 4)
            faces.append(face if side > 0 or points[-1][1] > points[0][1] else tuple(reversed(face)))
    obj = skin_mesh(name, vertices, faces, cloth, rig, 'spine_03', mapping)
    for polygon in obj.data.polygons:
        if polygon.normal.y * side < 0:
            polygon.flip()
    surface.skin_weights(obj)
    return obj


def interpolate(points, steps=7):
    result = [points[0]]
    for a, b in zip(points, points[1:]):
        for i in range(1, steps + 1):
            t = i / steps
            result.append(((1 - t) * a[0] + t * b[0], (1 - t) * a[1] + t * b[1]))
    return result


def folded_hood(rig, jacket, wide=False):
    textile = fabric('Pewter knit hood' if not wide else 'Thick felt collar', (0.095, 0.102, 0.106) if not wide else (0.063, 0.061, 0.047))
    vertices, faces, uv = [], [], []
    ring_size = 72
    for j, (z, scale, spread) in enumerate((
        (1.321, 1.24, 0.068), (1.345, 1.30, 0.076), (1.37, 1.18, 0.088),
        (1.392, 1.12, 0.082), (1.405, 1.09, 0.070), (1.405, 1.02, 0.064),
        (1.397, 0.99, 0.063), (1.384, 0.96, 0.057),
    )):
        for i in range(ring_size + 1):
            t = math.tau * i / ring_size
            back = max(0, math.sin(t))
            side = math.cos(t)
            droop = back ** 1.5 * (0.057 if not wide else 0.028)
            fold = 0.006 * math.cos(6 * t + j * 0.81) + 0.0045 * math.sin(8 * t - j * 0.67)
            width = 0.111 if not wide else 0.122
            vertices.append((side * (width * scale + fold), 0.006 + math.sin(t) * (spread + 0.077 * back), z - droop + fold))
            uv.append((i / ring_size * 4, j / 7))
    stride = ring_size + 1
    for j in range(7):
        for i in range(ring_size):
            k = j * stride + i
            faces.append((k, k + 1, k + stride + 1, k + stride))
    obj = skin_mesh('Folded knit hood' if not wide else 'Raised padded neck', vertices, faces, textile, rig, 'spine_03', uv)
    jacket.skin_weights(obj)
    if wide:
        return
    # The folded hood trails down the back from the rolled collar.
    vertices, faces, uv = [], [], []
    width, rows = 31, 11
    for row in range(rows):
        t = row / (rows - 1)
        for column in range(width):
            u = 2 * column / (width - 1) - 1
            x = u * (0.131 - 0.063 * t ** 2) + 0.006 * t
            z = 1.375 - t * (0.156 - 0.074 * abs(u) ** 2.3) + 0.005 * math.sin(8.0 * u + 2.0 * t)
            gap = 0.011 + 0.011 * math.sin(t * math.pi) + 0.006 * math.cos(u * 11.0 + t * 2.2)
            vertices.append(jacket.face(x, z, 1, gap))
            uv.append((0.5 + 0.5 * u, t))
    for row in range(rows - 1):
        for column in range(width - 1):
            i = row * width + column
            faces.append((i, i + 1, i + width + 1, i + width))
    loose = skin_mesh('Draped hood back', vertices, faces, textile, rig, 'spine_03', uv)
    jacket.skin_weights(loose)


def zipper(rig, jacket, tape, steel):
    guide = interpolate([(-0.004, 0.89), (0.0, 1.10), (-0.008, 1.33)], 11)
    ribbon('Jacket zipper tape', rig, jacket, tape, guide, 0.022, -1, 0.0054)
    points, faces, uv = [], [], []
    for i in range(65):
        z = 0.904 + i * 0.0064
        x = -0.002 + (0.0014 if i % 2 else -0.0014)
        x, y, z = jacket.face(x, z, -1, 0.011)
        base = len(points)
        points.extend([(x - 0.004, y, z), (x + 0.004, y, z), (x + 0.004, y - 0.001, z + 0.002), (x - 0.004, y - 0.001, z + 0.002)])
        faces.append((base, base + 1, base + 2, base + 3))
        uv.extend([(0, 0), (1, 0), (1, 1), (0, 1)])
    obj = skin_mesh('Oxidized zipper teeth', points, faces, steel, rig, 'spine_02', uv)
    jacket.skin_weights(obj)
    x, y, z = jacket.face(-0.001, 1.32, -1, 0.016)
    padded('Zipper pull', rig, 'spine_03', steel, (x, y, z - 0.016), (0.012, 0.013, 0.033), surface=jacket)


def sleeve_band(rig, jacket):
    textile = fabric('Faded iron-red arm cloth', (0.235, 0.051, 0.035))
    upper = rig.data.bones['upperarm_l'].head_local
    arm = (rig.data.bones['lowerarm_l'].head_local - upper).normalized()
    radial = arm.cross(Vector((0, -1, 0))).normalized()
    orthogonal = arm.cross(radial).normalized()
    vertices, uv, faces = [], [], []
    rings, points = 5, 48
    for j in range(rings):
        for i in range(points + 1):
            angle = math.tau * i / points
            out = radial * math.cos(angle) + orthogonal * math.sin(angle)
            center = upper + arm * (0.086 + j * 0.016 + 0.005 * math.cos(angle * 3.0))
            hit, _, _, _ = jacket.tree.ray_cast(center + out * 0.25, -out, 0.25)
            vertices.append((hit if hit is not None else center + out * 0.07) + out * (0.006 if j in (0, rings - 1) else 0.010))
            uv.append((i / points * 2.0, j / (rings - 1)))
    for j in range(rings - 1):
        for i in range(points):
            k = j * (points + 1) + i
            faces.append((k, k + points + 1, k + points + 2, k + 1))
    obj = skin_mesh('Rusted-cloth sleeve identifier', vertices, faces, textile, rig, 'upperarm_l', uv)
    jacket.skin_weights(obj)


def knee_cover(rig, jeans, side, center_x, textile):
    vertices, uv, faces = [], [], []
    edge = 32
    for row in range(5):
        radius = (row + 1) / 5
        for i in range(edge):
            t = i * math.tau / edge
            u = math.copysign(abs(math.cos(t)) ** 0.69, math.cos(t)) * radius
            v = math.copysign(abs(math.sin(t)) ** 0.69, math.sin(t)) * radius
            x, z = center_x + 0.056 * u, 0.471 + 0.071 * v
            vertices.append(jeans.face(x, z, -1, 0.010 + 0.011 * (1 - radius) + 0.002 * math.cos(v * 17)))
            uv.append((0.5 + 0.5 * u, 0.5 + 0.5 * v))
    faces.append(tuple(range(edge)))
    for row in range(4):
        for i in range(edge):
            next_index = (i + 1) % edge
            faces.append((row * edge + next_index, row * edge + i, (row + 1) * edge + i, (row + 1) * edge + next_index))
    cover = skin_mesh('Fitted quilted knee cover ' + side, vertices, faces, textile, rig, 'calf_' + side, uv)
    jeans.skin_weights(cover)


def cargo(rig, jeans, role, fabric_color):
    cloth = fabric('Cargo pocket cotton', fabric_color)
    flap = fabric('Cargo pocket flap', tuple(channel * 0.70 for channel in fabric_color))
    for sign, side in [(1, 'l'), (-1, 'r')]:
        offset = 0.012 if role == 'heavy' else 0.0
        heel = rig.data.bones['thigh_' + side].head_local
        x = heel.x + sign * (0.103 + offset)
        y = heel.y - 0.020 if role == 'civilian' else heel.y - 0.040
        z = 0.67 if role == 'civilian' else 0.633
        padded('Gusseted cargo pocket ' + side, rig, 'thigh_' + side, cloth, (x, y, z), (0.13, 0.067, 0.163), sign * 1.30)
        padded('Folded cargo flap ' + side, rig, 'thigh_' + side, flap, (x + sign * 0.014, y, z + 0.064), (0.146, 0.039, 0.041), sign * 1.30)
        if role == 'heavy':
            knee_cover(rig, jeans, side, sign * 0.114, flap)


def field_kit(rig, jacket, role):
    padded_fabric = fabric('Padded olive canvas', (0.085, 0.082, 0.059))
    webbing = fabric('Woven flat webbing', (0.046, 0.044, 0.032))
    binding = fabric('Faded canvas binding', (0.139, 0.125, 0.081))
    clasp = pbr('Blackened zinc buckles', (0.073, 0.080, 0.075), 0.55, 0.62)
    for sign, side in [(-1, 'r'), (1, 'l')]:
        for direction in [-1, 1]:
            strap = interpolate([(0.134 * sign, 0.895), (0.129 * sign, 1.098), (0.142 * sign, 1.277), (0.139 * sign, 1.375)])
            ribbon('Utility harness ' + side, rig, jacket, webbing, strap, 0.046 if role == 'heavy' else 0.036, direction)
        if role == 'heavy':
            for z in (1.145, 1.214, 1.277):
                x, y, z = jacket.face(sign * 0.092, z, -1, 0.011)
                padded('Layered chest quilting ' + side, rig, 'spine_03', padded_fabric, (x, y, z), (0.185, 0.042, 0.085), surface=jacket)
            x, y, z = jacket.face(sign * 0.209, 1.283, -1, 0.013)
            padded('Worn shoulder shell ' + side, rig, 'upperarm_' + side, padded_fabric, (x, y + 0.011, z), (0.147, 0.105, 0.134), -sign * 0.28, jacket)
        for i, z in enumerate((0.981, 1.060)):
            x, y, z = jacket.face(sign * (0.144 if i else 0.080), z, -1, 0.023 if i else 0.011)
            padded('Field pocket ' + side, rig, 'spine_02', padded_fabric, (x, y - 0.021, z), (0.09, 0.071, 0.108), -sign * 0.14, jacket)
            padded('Utility pocket flap ' + side, rig, 'spine_02', binding, (x, y - 0.042, z + 0.040), (0.090, 0.034, 0.034), -sign * 0.13, jacket)
            padded('Field pocket clip ' + side, rig, 'spine_02', clasp, (x, y - 0.061, z + 0.017), (0.021, 0.006, 0.022), surface=jacket)
    sleeve_band(rig, jacket)


def sling_bag(rig, jacket):
    canvas = fabric('Sling bag weathered olive canvas', (0.117, 0.104, 0.065))
    flap = fabric('Sling bag pale top flap', (0.145, 0.124, 0.079))
    strap = fabric('Sling bag faded webbing', (0.103, 0.094, 0.059))
    binding = fabric('Sling bag rubbed dark trim', (0.066, 0.059, 0.040))
    clasp = pbr('Sling bag hardware', (0.14, 0.139, 0.114), 0.56, 0.55)
    route_front = interpolate([(0.190, 0.914), (0.08, 1.068), (-0.025, 1.190), (-0.116, 1.302), (-0.148, 1.397)])
    route_back = interpolate([(0.191, 0.931), (0.085, 1.088), (-0.055, 1.230), (-0.140, 1.327), (-0.148, 1.397)])
    ribbon('Sling strap front', rig, jacket, strap, route_front, 0.041, -1)
    ribbon('Sling strap back', rig, jacket, strap, route_back, 0.043, 1)
    x, y, z = jacket.face(-0.088, 1.268, 1, 0.013)
    padded('Sling keeper', rig, 'spine_03', clasp, (x, y, z), (0.043, 0.009, 0.029), 0.11, jacket)
    padded('Soft canvas sling bag', rig, 'pelvis', canvas, (0.216, 0.139, 0.897), (0.267, 0.123, 0.222), 0.37)
    padded('Sling bag gusset bottom', rig, 'pelvis', binding, (0.217, 0.149, 0.816), (0.253, 0.12, 0.061), 0.36)
    padded('Sling bag outer pocket', rig, 'pelvis', binding, (0.204, 0.202, 0.858), (0.19, 0.025, 0.093), 0.37)
    padded('Sling bag folding flap', rig, 'pelvis', flap, (0.203, 0.200, 0.935), (0.262, 0.05, 0.112), 0.37)
    for i in (-1, 1):
        x, y, z = 0.195 + i * 0.072, 0.225 + i * 0.017, 0.897
        padded('Sling bag tab', rig, 'pelvis', strap, (x, y, z), (0.021, 0.011, 0.064), 0.37)
        padded('Sling bag snap', rig, 'pelvis', clasp, (x, y + 0.005, z - 0.011), (0.014, 0.007, 0.014), 0.37)


def dress(rig, body, role):
    jacket_mesh = next(obj for obj in rig.children if obj.name == 'Cloth_jacket')
    jeans_mesh = next(obj for obj in rig.children if obj.name == 'Cloth_jeans')
    shirt = next(obj for obj in rig.children if obj.name == 'Cloth_tshirt')
    remove_faces(shirt, lambda face: abs(face.calc_center_median().x) > 0.124 or face.calc_center_median().y > -0.021)
    if role == 'civilian':
        hair = next(obj for obj in rig.children if obj.name == 'Hair_short04')
        for vertex in hair.data.vertices:
            x, y, z = vertex.co
            crown = max(0.0, min(1.0, (z - 1.60) / 0.09))
            vertex.co.x = x + 0.003 * crown
            vertex.co.z = z + crown * (0.005 + 0.004 * math.sin(114 * x + 83 * y))
    for vertex in jeans_mesh.data.vertices:
        x, y, z = vertex.co
        if 0.24 < z < 0.83:
            weight = math.sin(math.pi * (z - 0.24) / 0.59)
            vertex.co.x += x * weight * (0.09 if role == 'heavy' else 0.055)
            vertex.co.y += (y + 0.01) * weight * 0.06
    jacket, jeans = Surface(jacket_mesh), Surface(jeans_mesh)
    if role in ('civilian', 'heavy'):
        folded_hood(rig, jacket, wide=role == 'heavy')
    zipper(rig, jacket, fabric('Creased zipper tape', (0.045, 0.044, 0.039)),
           pbr('Mottled zip metal', (0.155, 0.146, 0.124), 0.51, 0.52))
    if role == 'civilian':
        sling_bag(rig, jacket)
        cargo(rig, jeans, role, (0.107, 0.122, 0.070))
    else:
        field_kit(rig, jacket, role)
        cargo(rig, jeans, role, (0.099, 0.088, 0.057))
