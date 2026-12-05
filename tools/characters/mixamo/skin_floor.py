"""Measure contact between the posed skinned geometry and the level floor."""

from collections import namedtuple

import numpy as np

from glb import accessor

Surface = namedtuple("Surface", "name skin positions influences")


def vertex_weights(values):
    if np.issubdtype(values.dtype, np.integer):
        return values.astype(np.float32) / np.iinfo(values.dtype).max
    return values


class SkinFloor:
    def __init__(self, doc, buffer):
        self.skins = []
        for skin in doc["skins"]:
            binds = accessor(doc, buffer, skin["inverseBindMatrices"]).reshape(-1, 4, 4)
            self.skins.append((skin["joints"], binds.transpose(0, 2, 1)))
        self.surfaces = []
        for node in doc["nodes"]:
            if "mesh" not in node or "skin" not in node:
                continue
            mesh = doc["meshes"][node["mesh"]]
            for primitive in mesh["primitives"]:
                attrs = primitive["attributes"]
                if "JOINTS_0" not in attrs or "WEIGHTS_0" not in attrs:
                    continue
                vertices = accessor(doc, buffer, attrs["POSITION"])
                if len(vertices) == 0:
                    continue
                xyz = np.column_stack((vertices, np.ones(len(vertices), dtype=np.float32)))
                influences = []
                for key in attrs:
                    if key.startswith("JOINTS_"):
                        joints = accessor(doc, buffer, attrs[key])
                        weights = vertex_weights(accessor(doc, buffer, attrs[key.replace("JOINTS", "WEIGHTS")]))
                        influences.append((joints, weights))
                self.surfaces.append(Surface(node["name"], node["skin"], xyz, influences))

    def heights(self, world):
        # glTF skin coordinates are converted to Blender Z-up by the posed joints.
        vertical = [np.einsum("ki,kij->kj", np.asarray([world[i][2] for i in joints]), binds)
                    for joints, binds in self.skins]
        result = {}
        for surface in self.surfaces:
            matrix = vertical[surface.skin]
            height = np.zeros(len(surface.positions), dtype=np.float32)
            for joints, weights in surface.influences:
                linked = np.einsum("nki,ni->nk", matrix[joints], surface.positions)
                height += np.sum(linked * weights, axis=1)
            result[surface.name] = min(result.get(surface.name, float("inf")), float(height.min()))
        return result
