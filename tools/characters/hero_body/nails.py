"""Follow fingertip contours with thin, independently shaded keratin plates."""

from math import cos, pi, sin

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from fit import FINGERS, smooth, unit
from skin import png


def nail_geometry(points, triangles):
    surface = BVHTree.FromPolygons([Vector(value) for value in points], triangles.tolist(), all_triangles=True)
    coordinates, faces, uv = [], [], []
    for name, chain in FINGERS.items():
        _, _, last_joint, tip = np.asarray(chain)
        direction = unit(tip - last_joint)
        across = unit(np.cross(np.array((0, 1, 0)), direction))
        dorsal = unit(np.cross(across, direction))
        if name == 'thumb':
            dorsal = unit(dorsal - .37 * across)
            across = unit(np.cross(direction, dorsal))
        width, length = dict(thumb=(.00715, .0071), index=(.00505, .0063),
                             middle=(.00555, .0067), ring=(.00515, .00625),
                             pinky=(.0040, .0052))[name]
        center = tip - direction * (length + .0018)
        if name == 'thumb':
            center -= .0021 * across

        def make_point(u, v, radius):
            horizontal = 2 * (u - .5) * width * across
            vertical = 2 * (v - .5) * length * direction
            # Keep the tip plate attached if a rim sample reaches a curved edge.
            for shrink, setback in ((1, 0), (.93, .0008), (.85, .0016), (.74, .0024), (.63, .0032)):
                origin = center + shrink * horizontal + vertical + .054 * dorsal - setback * direction
                point, normal, _, distance = surface.ray_cast(Vector(origin), Vector(-dorsal), .077)
                if point is None or np.array(normal) @ dorsal < .23 or abs(distance - .054) > .019:
                    continue
                offset = .00019 + .00027 * (1 - radius * radius) + .00012 * v ** 3
                return tuple(point + normal.normalized() * offset)
            raise ValueError(f'Could not find the {name} nail at UV {(u, v)}')

        start = len(coordinates)
        coordinates.append(make_point(.5, .5, 0))
        uv.append((.5, .5))
        around, rings = 32, 4
        for ring in range(1, rings + 1):
            radius = ring / rings
            for step in range(around):
                angle = 2 * pi * step / around
                cx, cy = cos(angle), sin(angle)
                u = .5 + .5 * radius * np.copysign(abs(cx) ** .77, cx)
                v = .5 + .5 * radius * np.copysign(abs(cy) ** .87, cy)
                coordinates.append(make_point(u, v, radius))
                uv.append((u, v))
        # The surface faces outward on the source side. Left-hand mirroring is
        # handled by reversing these faces and the source hand faces together.
        for i in range(around):
            here, following = i, (i + 1) % around
            faces.append((start, start + 1 + here, start + 1 + following))
            for ring in range(rings - 1):
                inside = start + 1 + ring * around
                outside = inside + around
                faces.extend(((inside + here, outside + here, outside + following),
                              (inside + here, outside + following, inside + following)))
    indices = np.asarray(faces)
    return np.asarray(coordinates), indices, np.asarray(uv)[indices]


def nail_maps(directory):
    with np.errstate(over='raise'):
        v, u = np.mgrid[0:384, 0:384] / 383
        stripe = (.55 * np.sin(u * 570 + 1.7 * np.sin(v * 17))
                  + .28 * np.cos(u * 151 + .7 * np.sin(v * 10)))
        cuticle = np.exp(-((v - .055 - .14 * (u - .50) ** 2) / .055) ** 2)
        crescent = np.exp(-((v - .20 - .33 * (u - .50) ** 2) / .085) ** 2)
        edge = smooth(.81, .972, v + .22 * (u - .5) ** 2)
        translucence = np.exp(-((u - .5) / .34) ** 2)
        bed = np.empty((384, 384, 3))
        bed[:] = (.671, .466, .411)
        bed -= cuticle[..., None] * (.034, .062, .052)
        bed += crescent[..., None] * (.050, .051, .041)
        bed += translucence[..., None] * (.032, .021, .023)
        bed += edge[..., None] * (.131, .157, .147)
        bed += stripe[..., None] * (.007, .007, .006)
        png(directory / 'hero_nails_color.png', np.rint(np.clip(bed, 0, 1) * 255).astype(np.uint8)[::-1])
