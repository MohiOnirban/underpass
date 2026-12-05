"""Bake worn leather and woven glove details onto the hand scan's UVs."""

import numpy as np

from fit import FINGERS, smooth, unit
from skin import narrow, pad, paint, png, rasterize, variation


ATLAS_SIZE = 1024


def pattern(points, normals, heavy, salt):
    """Evaluate the glove edge, wrist closure, and dorsal panels in scan space."""
    x, y, z = points.T
    dorsal = smooth(-.04, .68, -normals[:, 1])
    wear = variation(points, 454, salt)
    ranges = (.025, .027, .024, .020, .036) if not heavy else (.038, .039, .035, .030, .047)
    distances, openings, guards = [], [], []
    for (digit, chain), extent in zip(FINGERS.items(), ranges, strict=True):
        start, second, third, tip = np.asarray(chain)
        direction = unit(second - start)
        along = (points - start) @ direction
        distance = np.full(len(points), np.inf)
        for base, end in ((start, second), (second, third), (third, tip)):
            axis = end - base
            scaled = np.clip(((points - base) @ axis) / (axis @ axis), 0, 1)
            distance = np.minimum(distance, np.linalg.norm(points - base - scaled[:, None] * axis, axis=1))
        distances.append(distance)
        openings.append(extent - along + .00055 * wear + .00035 * np.sin(y * 520 + salt))
        if digit != 'thumb':
            center = .001 if heavy else -.002
            radius = .018 if heavy else .013
            across = unit(np.cross(np.array((0, 1, 0)), direction))
            width = (points - start) @ across
            outline = (abs((along - center) / radius) ** 3.2 + abs(width / .0095) ** 3.2)
            guards.append((1 - smooth(.83, 1.04, outline)) * dorsal)

    distance = np.stack(distances, axis=1)
    blend = np.exp(-(distance - distance.min(axis=1, keepdims=True)) ** 2 / .0027**2)
    blend /= blend.sum(axis=1, keepdims=True)
    opening = (blend * np.stack(openings, axis=1)).sum(axis=1)
    layer = smooth(-.00055, .00055, opening)
    hem = narrow(opening - .0020, .00155) * layer

    length = .028 if heavy else .017
    wrist = z + (.016 if heavy else .012) + .10 * x
    band = 1 - smooth(length * .50 - .001, length * .50 + .001, abs(wrist))
    closure = (.023 if heavy else .019)
    closure_outline = (abs((x + (.004 if heavy else -.006)) / closure) ** 4
                       + abs(wrist / (length * .45)) ** 4)
    flap = (1 - smooth(.83, 1.02, closure_outline)) * dorsal
    flap_edge = narrow(closure_outline - .91, .12) * dorsal
    band_edge = narrow(abs(wrist) - length * .50, .0010)
    knuckles = np.maximum.reduce(guards)
    panel_start = z + .082 + .16 * x
    panel = (dorsal * smooth(-.003, .0015, panel_start) * smooth(-.018, -.021, z)
             * smooth(.041, .033, abs(x - .002)))
    grip = smooth(.16, .77, normals[:, 1]) * smooth(.003, -.019, z) * smooth(-.141, -.124, z)
    stitching = (.5 + .5 * np.sin(x * 2800 + y * 6500 + .12 * wear)) ** 5
    pad_edge = narrow(knuckles - .50, .17) * dorsal * (1 if heavy else .38)
    thread = stitching * (.70 * hem + .70 * band_edge + .8 * flap_edge + .78 * pad_edge)
    return layer, hem, band, flap, knuckles, panel, grip, thread, band_edge, pad_edge


def loft(points, normals, heavy, salt):
    layer, hem, band, flap, knuckles, panel, _, _, _, _ = pattern(points, normals, heavy, salt)
    dorsal = smooth(.0, .75, -normals[:, 1])
    if heavy:
        bulk = .00038 + .00016 * dorsal + .0023 * knuckles + .00065 * panel + .00145 * flap
    else:
        bulk = .00028 + .00014 * dorsal + .00075 * knuckles + .00022 * panel + .00055 * flap
    thickness = layer * (bulk + .00038 * band + .00036 * hem)
    return points + thickness[:, None] * normals


def material_channels(points, normals, heavy, salt):
    layer, hem, band, flap, knuckles, panel, grip, thread, band_edge, pad_edge = pattern(points, normals, heavy, salt)
    skin, skin_roughness, skin_relief = paint(points, normals, salt)
    ground = variation(points, 105, salt + 3.25)
    scratches = variation(points, 820, salt + 12.4)
    grime = smooth(-.21, .64, ground + .20 * scratches)
    skin *= (1 - .13 * grime[:, None])
    skin *= (.965, .971, .980) if not heavy else (1.03, 1.008, .973)

    x, y, z = points.T
    textile = (np.sin((x + .25 * y) * 5650 + z * 710)
               * np.cos((z - .47 * y) * 4110 + x * 150))
    grain = variation(points, 3950, salt + 4.6)
    scuff = smooth(.16, .71, ground + .35 * scratches) * (.24 + .55 * knuckles + .25 * panel)
    leather = np.maximum.reduce((flap, knuckles, panel * .80, grip * .72, band * .65))
    weave = (.211, .212, .186) if not heavy else (.153, .154, .153)
    hide = (.153, .150, .138) if not heavy else (.108, .101, .092)
    color = (1 - leather[:, None]) * weave + leather[:, None] * hide
    color += textile[:, None] * (.009, .008, .007) * (1 - leather[:, None])
    color += grain[:, None] * (.015, .013, .011) + scuff[:, None] * (.060, .049, .034)
    color += thread[:, None] * (.107, .096, .077) - hem[:, None] * (.018, .014, .012)
    color += band_edge[:, None] * (.030, .025, .018) + grime[:, None] * (.016, .007, -.003)
    color += pad_edge[:, None] * (.046, .039, .029) + flap[:, None] * (.014, .013, .011)
    roughness = .88 - .23 * leather + .10 * scuff + .03 * grain
    relief = (.000033 * textile * (1 - leather) + .000029 * grain + .000052 * scratches
              + .00019 * thread - .00022 * hem - .00007 * band_edge + .00014 * flap + .00013 * pad_edge)
    mix = layer[:, None]
    return (skin * (1 - mix) + color * mix,
            skin_roughness * (1 - layer) + roughness * layer,
            skin_relief * (1 - layer) + relief * layer)


def bake_atlas(directory, points, normals, triangles, uv, heavy):
    width, height = ATLAS_SIZE // 2, ATLAS_SIZE
    surface, mask = rasterize(points, normals, triangles, uv, width, height)
    reference = surface[mask]
    backgrounds = {'color': (47, 46, 43), 'normal': (128, 128, 255), 'roughness': (185, 185, 185)}
    sheets = {name: [] for name in backgrounds}
    for salt in (4.25, 12.17):
        color, roughness, height_map = material_channels(reference[:, :3], reference[:, 3:6], heavy, salt)
        relief = np.zeros(mask.shape, dtype=np.float32)
        relief[mask] = height_map
        pad(relief, mask, 2)
        gradient_v, gradient_u = np.gradient(relief)
        normal = np.column_stack((-gradient_u[mask] / reference[:, 6],
                                  -gradient_v[mask] / reference[:, 7],
                                  np.ones(len(height_map))))
        normal /= np.linalg.norm(normal, axis=1, keepdims=True)
        values = {'color': color, 'roughness': np.repeat(roughness[:, None], 3, axis=1),
                  'normal': normal * .5 + .5}
        for name, background in backgrounds.items():
            atlas = np.empty((*mask.shape, 3), dtype=np.uint8)
            atlas[:] = background
            atlas[mask] = np.rint(np.clip(values[name], 0, 1) * 255).astype(np.uint8)
            pad(atlas, mask, 9)
            sheets[name].append(atlas)
    for name, pair in sheets.items():
        png(directory / f'glove_{name}.png', np.concatenate(pair, axis=1)[::-1])
