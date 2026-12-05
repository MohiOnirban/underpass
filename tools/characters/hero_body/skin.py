"""Bake original hand colour, roughness and tangent normals in the scan UVs."""

from pathlib import Path
from struct import pack
from zlib import compress, crc32

import numpy as np

from fit import FINGERS, smooth, unit


ATLAS_SIZE = 2048


def png(path, rgb):
    height, width = rgb.shape[:2]

    def chunk(name, data):
        return pack("!I", len(data)) + name + data + pack("!I", crc32(name + data))

    scanlines = b"".join(b"\0" + line.tobytes() for line in rgb)
    path.write_bytes(b"\x89PNG\r\n\x1a\n"
                     + chunk(b"IHDR", pack("!2I5B", width, height, 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", compress(scanlines, 4)) + chunk(b"IEND", b""))


def rasterize(points, normals, face_vertices, face_uv, width, height):
    surface = np.zeros((height, width, 8), dtype=np.float32)
    covered = np.zeros((height, width), dtype=bool)
    for indices, uv in zip(face_vertices, face_uv):
        a, b, c = uv * (width, height)
        lower = np.floor(np.min((a, b, c), axis=0)).astype(int)
        upper = np.ceil(np.max((a, b, c), axis=0)).astype(int)
        i, j = np.meshgrid(np.arange(lower[0], upper[0]), np.arange(lower[1], upper[1]))
        uv_delta = np.stack((b - a, c - a)).T
        determinant = np.linalg.det(uv_delta)
        if abs(determinant) < 1e-9:
            continue
        inverse = np.linalg.inv(uv_delta)
        square = np.stack((i + .5 - a[0], j + .5 - a[1]), axis=-1)
        t, s = np.moveaxis(square @ inverse.T, -1, 0)
        mask = (t >= -1e-6) & (s >= -1e-6) & (t + s <= 1 + 1e-6)
        i, j = i[mask], j[mask]
        blend = np.stack((1 - t[mask] - s[mask], t[mask], s[mask]), axis=1)
        positions = points[indices]
        surface[j, i, :3] = blend @ positions
        surface[j, i, 3:6] = blend @ normals[indices]
        directions = (positions[1:] - positions[0]).T @ inverse
        surface[j, i, 6:8] = np.linalg.norm(directions, axis=0)
        covered[j, i] = True
    return surface, covered


def variation(points, scale, salt):
    """Band-limited, spatially continuous texture, identical across UV seams."""
    x, y, z = points.T * scale
    return (np.sin(x * .91 + z * 1.63 + salt) * np.sin(y * 2.22 - z * 1.23 + salt)
            + .55 * np.sin(x * 1.61 - y * 2.27 + z * .72 + salt * 2)
            + .26 * np.sin(z * 2.62 + y * .55 - x * 1.82 - salt)) / 1.81


def narrow(value, radius):
    return np.exp(-(value / radius) ** 2)


def creases_and_nails(points, normals, salt):
    x, y, z = points.T
    palm = smooth(.05, .72, normals[:, 1])
    pigment = np.zeros_like(x)
    nail = np.zeros_like(x)
    edge = np.zeros_like(x)
    nail_root = np.zeros_like(x)
    height = np.zeros_like(x)
    for digit, raw in FINGERS.items():
        a, b, c, d = np.asarray(raw)
        # Creases sit at skin folds, following the measured joint directions.
        for joint, direction, length, radial in ((a, b - a, .010, .018),
                                                 (b, c - a, .007, .011),
                                                 (c, d - b, .006, .010)):
            direction = unit(direction)
            side = unit(np.cross(np.array((0, 1, 0)), direction))
            local = points - joint
            axis = (local * direction).sum(1)
            cross = (local * side).sum(1)
            vicinity = narrow(axis + cross * .08, length) * narrow(cross, radial)
            pigment = np.maximum(pigment, .48 * vicinity)
            micro_fold = axis + .0004 * variation(points, 600, salt) + cross * .11
            wrinkle = (narrow(micro_fold, .00038)
                       + .65 * narrow(micro_fold - .0018, .00030)
                       + .48 * narrow(micro_fold + .0019, .00026))
            height -= .000140 * vicinity * wrinkle * (.52 + .48 * palm)

        direction = unit(d - c)
        nail_side = unit(np.cross(np.array((0, 1, 0)), direction))
        nail_dorsal = unit(np.cross(nail_side, direction))
        axis = ((points - d) * direction).sum(1)
        width = ((points - d) * nail_side).sum(1)
        tip_length = np.linalg.norm(d - c)
        if digit == "thumb":
            nail_dorsal = unit(nail_dorsal - .48 * nail_side)
            width += .0033
        nail_facing = smooth(.36, .77, (normals * nail_dorsal).sum(1))
        nail_width = .0065
        if digit == "thumb":
            nail_width = .0074
        elif digit == "pinky":
            nail_width = .0047
        depth = tip_length * (0.52 if digit == "thumb" else .43)
        radius = (abs(width / nail_width) ** 3.2
                  + abs((axis + depth * .52 + .0030) / (depth * .55)) ** 3.1)
        patch = (1 - smooth(.69, 1.04, radius)) * nail_facing
        nail = np.maximum(nail, patch)
        edge = np.maximum(edge, patch * smooth(-.0056, -.0017, axis))
        nail_root = np.maximum(nail_root, patch * (1 - smooth(-depth, -depth * .68, axis)))
        streak = .45 + .55 * np.sin(width * 6800 + variation(points, 500, salt))
        height += patch * streak * .000010

    palm_region = palm * smooth(.006, -.027, z) * smooth(-.128, -.096, z)
    for difference, spread, extent, depth in ((z + .078 + .20 * x + 8.5 * (x + .01) ** 2, .00078, .047, .00023),
                                             (z + .061 - .13 * x + 7.0 * (x - .019) ** 2, .00084, .040, .00019),
                                             (x - .025 + 8.3 * (z + .049) ** 2, .00102, .041, .00022)):
        length = narrow(z + .058, extent)
        height -= depth * narrow(difference + .00045 * variation(points, 430, salt), spread) * length * palm_region
    # Fingerprint ridge spacing is sub-millimetric. These are original patterns
    # and are only visible under close lighting, as on physical skin.
    arc = np.sqrt((x + .016) ** 2 + ((z + .061) * .86) ** 2)
    height += .000011 * np.sin(arc * 14500 + .7 * variation(points, 600, salt)) * palm
    return pigment, nail, edge, nail_root, height, palm


def paint(points, normals, salt):
    fine = variation(points, 2870, salt)
    small = variation(points, 765, salt + 2.7)
    mottle = variation(points, 123, salt + 7.1)
    pigment, nail, edge, nail_root, height, palm = creases_and_nails(points, normals, salt)
    # Warm medium olive base, redder pressure points and softly desaturated palm.
    color = np.tile(np.array((.641, .455, .357)), (len(points), 1))
    color += palm[:, None] * (.063, .057, .057)
    color += pigment[:, None] * (.036, -.049, -.044)
    color += mottle[:, None] * (.054, .044, .037)
    color += small[:, None] * (.018, .015, .013)
    color += fine[:, None] * (.015, .012, .011)

    x, y, z = points.T
    dorsal = smooth(.31, .82, -normals[:, 1])
    veins = np.zeros_like(x)
    for side, bias in ((-.014, .2), (.009, 1.2), (.029, 2.5)):
        flow = side + .005 * np.sin(z * 48 + bias + salt * .3) + z * (bias - 1) * .055
        veins += narrow(x - flow, .0027) * narrow(z + .047, .033)
    color += (veins * dorsal)[:, None] * (-.012, -.003, .0005)
    nail_mix = np.array((.675, .502, .432)) + small[:, None] * .011
    color = color * (1 - nail[:, None] * .95) + nail_mix * nail[:, None] * .95
    color += edge[:, None] * (.096, .084, .077) + nail_root[:, None] * (.019, -.007, -.016)
    roughness = .60 + mottle * .028 + small * .032 + palm * .023 - nail * .29
    roughness += fine * .018
    pore = .60 * fine + .25 * small + .15 * variation(points, 4040, salt)
    height += (pore * .000044 + small * .000022) * (1 - nail * .90)
    return color, roughness, height


def pad(data, mask, amount):
    filled = mask.copy()
    for _ in range(amount):
        expanded = filled.copy()
        for offset, axis in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            adjacent = np.roll(filled, offset, axis)
            blank = adjacent & ~expanded
            data[blank] = np.roll(data, offset, axis)[blank]
            expanded |= adjacent
        filled = expanded
    return filled


def bake(directory, points, normals, face_vertices, face_uv):
    output = Path(directory)
    width, height = ATLAS_SIZE // 2, ATLAS_SIZE
    surface, mask = rasterize(points, normals, face_vertices, face_uv, width, height)
    reference = surface[mask]
    sheets = {name: [] for name in ("color", "roughness", "normal")}
    for salt in (3.11, 9.74):
        color, roughness, detail = paint(reference[:, :3], reference[:, 3:6], salt)
        relief = np.zeros(mask.shape, dtype=np.float32)
        relief[mask] = detail
        pad(relief, mask, 2)
        gradient_v, gradient_u = np.gradient(relief)
        tangent_normal = np.column_stack((-gradient_u[mask] / reference[:, 6],
                                           -gradient_v[mask] / reference[:, 7],
                                           np.ones(len(detail))))
        tangent_normal /= np.linalg.norm(tangent_normal, axis=1, keepdims=True)
        pixels = {"color": color, "roughness": np.repeat(roughness[:, None], 3, axis=1),
                  "normal": tangent_normal * .5 + .5}
        for name, values in pixels.items():
            background = (128, 128, 255) if name == "normal" else (155, 155, 155)
            canvas = np.broadcast_to(np.array(background, dtype=np.uint8), (*mask.shape, 3)).copy()
            canvas[mask] = np.rint(np.clip(values, 0, 1) * 255).astype(np.uint8)
            pad(canvas, mask, 12)
            sheets[name].append(canvas)
    for name, pair in sheets.items():
        png(output / f"hero_hands_{name}.png", np.concatenate(pair, axis=1)[::-1])
