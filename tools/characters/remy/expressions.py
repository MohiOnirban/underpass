"""Build game expression shapes directly on Remy's fitted lids and eyes."""

import math

from mathutils import Quaternion, Vector


def smooth(start, end, value):
    factor = min(1.0, max(0.0, (value - start) / (end - start)))
    return factor * factor * (3.0 - 2.0 * factor)


def shape(obj, name):
    if obj.data.shape_keys is None:
        obj.shape_key_add(name="Basis", from_mix=False)
    key = obj.shape_key_add(name=name, from_mix=False)
    key.value = 0.0
    return key


def blink_region(point, center, radius):
    offset = point - center
    horizontal = abs(offset.x / radius.x)
    vertical = abs(offset.z / radius.z)
    width = 1.0 - smooth(0.76, 1.75, horizontal)
    band = 1.0 - smooth(0.92, 1.70, vertical)
    front = smooth(0.16, 0.76, -offset.y / radius.y)
    return width * band * front


def fit_expressions(meshes, centers):
    skin = meshes["Remy_Body"]
    eyes = meshes["Remy_Eyes"]
    lashes = meshes["Remy_Lashes"]
    list_by_side = {}
    for side, center in centers.items():
        sign = 1 if side == "left" else -1
        vertices = [vertex for vertex in eyes.data.vertices if vertex.co.x * sign > 0.0]
        radius = Vector(tuple(
            0.5 * (max(v.co[axis] for v in vertices) - min(v.co[axis] for v in vertices))
            for axis in range(3)))
        list_by_side[side] = vertices
        for obj in (skin, lashes):
            key = shape(obj, f"blink_{side}")
            for vertex in obj.data.vertices:
                point = vertex.co
                if point.x * sign <= 0.0:
                    continue
                weight = blink_region(point, center, radius)
                if obj == lashes:
                    weight = max(weight, 0.7 * (1.0 - smooth(0.80, 1.45, abs((point.x - center.x) / radius.x))))
                seam = center.z - radius.z * 0.16
                key.data[vertex.index].co.z = point.z + weight * (seam - point.z)
                key.data[vertex.index].co.y = point.y - 0.002 * weight
        key = shape(eyes, f"blink_{side}")
        for vertex in vertices:
            key.data[vertex.index].co = vertex.co + Vector((0, 1.34 * radius.y, 0))
        print(f"{side} eyelid and gaze fitted around {len(vertices)} original eye vertices", flush=True)

    directions = {
        "look_left": ((0, 0, 1), 0.21),
        "look_right": ((0, 0, 1), -0.21),
        "look_up": ((1, 0, 0), -0.16),
        "look_down": ((1, 0, 0), 0.16),
    }
    for name, (axis, angle) in directions.items():
        key = shape(eyes, name)
        turn = Quaternion(Vector(axis), angle)
        for side, center in centers.items():
            for vertex in list_by_side[side]:
                key.data[vertex.index].co = center + turn @ (vertex.co - center)

    brow = shape(skin, "brow_tense")
    for vertex in skin.data.vertices:
        side = "left" if vertex.co.x > 0.0 else "right"
        center = centers[side]
        p = vertex.co - center
        if p.y > -0.017:
            continue
        region = math.exp(-((p.x / 0.022) ** 2 + ((p.z - 0.026) / 0.014) ** 2))
        brow.data[vertex.index].co.z -= region * 0.0040
        brow.data[vertex.index].co.x -= region * (0.0015 if side == "left" else -0.0015)
