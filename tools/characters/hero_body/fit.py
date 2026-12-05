"""Fit the Blender Studio scans to the shipping civilian armature in rest space."""

import numpy as np


# Measured internal joint centers in Hand - Realistic's local scan coordinates,
# from the wrist towards the finger ends. The fourth point extends to the skin tip.
FINGERS = {
    "index": ((.0379, -.0012, -.100), (.0430, -.0019, -.132),
              (.0478, .0027, -.156), (.0540, .0152, -.189)),
    "middle": ((.0127, -.0018, -.108), (.0166, -.0029, -.140),
               (.0178, .0036, -.170), (.0190, .0160, -.204)),
    "ring": ((-.0099, .0021, -.102), (-.0141, -.0001, -.135),
             (-.0142, .0088, -.163), (-.0110, .0230, -.192)),
    "pinky": ((-.0292, .0076, -.094), (-.0448, .0096, -.126),
              (-.0488, .0154, -.145), (-.0501, .0215, -.166)),
    "thumb": ((.0288, .0098, -.033), (.0577, .0151, -.059),
              (.0727, .0220, -.084), (.0880, .0267, -.111)),
}
WRIST = (0.001, -0.003, 0.004)


def unit(vector):
    return vector / np.linalg.norm(vector)


def smooth(low, high, value):
    fraction = np.clip((value - low) / (high - low), 0, 1)
    return fraction * fraction * (3.0 - 2.0 * fraction)


def segment_frame(start, end, front):
    along = unit(end - start)
    palm = unit(front - (front @ along) * along)
    return np.stack((np.cross(palm, along), palm, along), axis=1)


def palm_basis(joints, side):
    points = [joints[f"{finger}_01_{side}"] for finger in tuple(FINGERS)[:4]]
    wrist = joints[f"hand_{side}"]
    along = unit(np.mean(points, axis=0) - wrist)
    across = points[0] - points[3]
    across = unit(across - (across @ along) * along)
    palm = np.cross(across, along) * (-1 if side == "l" else 1)
    return across, palm, along


def fit_palm(vertices, joints, side, basis):
    across, palm, along = basis
    wrist = joints[f"hand_{side}"]
    elbow = joints[f"lowerarm_{side}"]
    upper = unit(elbow - wrist)
    origin = np.array(WRIST)

    def nominal(points):
        offset = points - origin
        crossing = points[:, 2:3] - origin[2]
        upper_blend = smooth(-.020, .025, crossing)
        forearm = upper_blend * upper + (1 - upper_blend) * -along
        return (wrist + offset[:, :1] * across * .90
                + offset[:, 1:2] * palm * .88 + crossing * forearm)

    keys = np.array([WRIST, (-.019, -.003, .012), (.021, -.003, .012),
                     (-.024, .000, .039), (.026, .000, .039)]
                    + [chain[0] for chain in FINGERS.values()])
    shifts = np.zeros_like(keys)
    targets = np.array([joints[f"{digit}_01_{side}"] for digit in FINGERS])
    shifts[5:] = targets - nominal(keys[5:])

    def kernel(a, b):
        planar = a[:, None, (0, 2)] - b[None, :, (0, 2)]
        return np.exp(-(planar * planar).sum(axis=-1) / .032**2)

    coefficients = np.linalg.solve(kernel(keys, keys), shifts)
    return nominal(vertices) + kernel(vertices, keys) @ coefficients


def finger_fit(vertices, source, target, palm_normal, mirror):
    """Map phalange lengths to the rig while carrying the original scan section."""
    transforms, distances, longitudinal = [], [], []
    for i in range(3):
        local = segment_frame(source[i], source[i + 1], np.array((0, 1, 0)))
        posed = segment_frame(target[i], target[i + 1], palm_normal)
        posed[:, 0] *= mirror
        local_coordinates = (vertices - source[i]) @ local
        a = np.linalg.norm(source[i + 1] - source[i])
        b = np.linalg.norm(target[i + 1] - target[i])
        run = local_coordinates[:, 2]
        radial = np.array((.88, .87, b / a))
        transforms.append(target[i] + (local_coordinates * radial) @ posed.T)
        distances.append((local_coordinates[:, :2] ** 2).sum(1)
                         + (run - np.clip(run, 0, a)) ** 2)
        longitudinal.append(run)
    first_joint = smooth(-.007, .007, longitudinal[1])
    second_joint = smooth(-.006, .006, longitudinal[2])
    weights = np.stack((1 - first_joint, first_joint * (1 - second_joint),
                        first_joint * second_joint), axis=1)
    result = (np.stack(transforms, axis=1) * weights[..., None]).sum(1)
    return result, np.sqrt(np.min(distances, axis=0)), longitudinal[0], weights


def fit_hand(vertices, joints, tails, side):
    basis = palm_basis(joints, side)
    fitted = fit_palm(vertices, joints, side, basis)
    results, distances, axes, phalanges = [], [], [], []
    for finger, source in FINGERS.items():
        labels = [f"{finger}_{i:02}_{side}" for i in (1, 2, 3)]
        target = np.array([joints[name] for name in labels] + [tails[labels[-1]]])
        result = finger_fit(vertices, np.array(source), target, basis[1],
                            -1 if side == "l" else 1)
        for bucket, value in zip((results, distances, axes, phalanges), result):
            bucket.append(value)
    distances = np.stack(distances, axis=1)
    axes = np.stack(axes, axis=1)
    closest = distances.min(axis=1, keepdims=True)
    membership = np.exp(-(distances - closest) ** 2 / .0033**2)
    membership /= membership.sum(axis=1, keepdims=True)
    activation = smooth(-.012, .021, axes)
    activation[:, -1] = smooth(-.010, .036, axes[:, -1])
    influence = membership * activation

    hand_weight = 1 - influence.sum(axis=1)
    fitted *= hand_weight[:, None]
    fitted += (np.stack(results, axis=1) * influence[..., None]).sum(1)
    forearm = smooth(-.008, .035, vertices[:, 2]) * hand_weight
    groups = {f"lowerarm_{side}": forearm, f"hand_{side}": hand_weight - forearm}
    for i, finger in enumerate(FINGERS):
        for segment in range(3):
            group = f"{finger}_{segment + 1:02}_{side}"
            groups[group] = influence[:, i] * phalanges[i][:, segment]
    return fitted, groups


# Central body landmarks measured on the male scan. Body dimensions are in metres.
BODY_LANDMARKS = {
    "pelvis": (0, .010, .891), "spine_01": (0, .017, .970),
    "spine_02": (0, .013, 1.040), "spine_03": (0, .022, 1.107),
    "neck_01": (0, -.011, 1.443), "head": (0, -.045, 1.526),
    "clavicle": (.024, -.013, 1.377), "upperarm": (.187, .020, 1.340),
    "lowerarm": (.298, -.021, 1.060), "hand": (.376, -.063, .858),
    "thigh": (.103, .023, .900), "calf": (.149, .016, .452),
    "foot": (.169, .058, .081), "ball": (.198, -.074, .026),
}


def leg_groups(points, side, share):
    height = points[:, 2]
    hip = smooth(.755, .969, height)
    knee = smooth(.376, .512, height)
    ankle = smooth(.060, .132, height)
    toe = smooth(-.043, -.095, points[:, 1]) * (1 - ankle)
    return {"pelvis": share * hip, f"thigh_{side}": share * (knee - hip),
            f"calf_{side}": share * (ankle - knee),
            f"foot_{side}": share * (1 - ankle - toe), f"ball_{side}": share * toe}


def body_regions(points):
    x, _, z = points.T
    shoulder_distance = np.abs(x) - np.interp(z, (.87, 1.10, 1.39), (.25, .179, .127))
    arm = smooth(-.018, .046, shoulder_distance) * smooth(.81, .95, z)
    # Keep the low forearm attached to the same shoulder branch, outside each leg.
    arm = np.maximum(arm, smooth(.260, .318, np.abs(x)) * smooth(.76, .86, z))
    leg = (1 - smooth(.78, .97, z)) * (1 - arm)
    trunk = 1 - arm - leg
    rises = [smooth(a, b, z) for a, b in ((.915, 1.035), (1.004, 1.098),
                                            (1.070, 1.174), (1.377, 1.490),
                                            (1.479, 1.548))]
    names = ("pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head")
    groups = {name: trunk * (lo - hi) for name, lo, hi in
              zip(names, [1] + rises, rises + [0])}
    for side, mask in (("l", x >= 0), ("r", x < 0)):
        leg_group = leg_groups(points, side, mask * leg)
        groups["pelvis"] += leg_group.pop("pelvis")
        groups.update(leg_group)
        wrist = smooth(1.005, .861, z)
        elbow = smooth(1.157, 1.000, z)
        shoulder = smooth(.024, -.018, shoulder_distance)
        groups[f"clavicle_{side}"] = mask * arm * shoulder
        groups[f"upperarm_{side}"] = mask * arm * (1 - elbow) * (1 - shoulder)
        groups[f"lowerarm_{side}"] = mask * arm * elbow * (1 - wrist) * (1 - shoulder)
        groups[f"hand_{side}"] = mask * arm * elbow * wrist * (1 - shoulder)
    return groups


def fit_body(points, joints):
    groups = body_regions(points)
    result = np.zeros_like(points)
    for name, weight in groups.items():
        if name in BODY_LANDMARKS:
            pivot = np.array(BODY_LANDMARKS[name])
            relative = (points - pivot) * (1.06, .95, 1.045)
        else:
            stem, side = name.rsplit("_", 1)
            sign = 1 if side == "l" else -1
            pivot = np.array(BODY_LANDMARKS[stem]) * (sign, 1, 1)
            child = {"upperarm": "lowerarm", "lowerarm": "hand", "thigh": "calf",
                     "calf": "foot", "foot": "ball"}.get(stem)
            if child is None:
                relative = (points - pivot) * (1.04, .95, 1.045)
            else:
                source_tip = np.array(BODY_LANDMARKS[child]) * (sign, 1, 1)
                target_tip = joints[f"{child}_{side}"]
                local = segment_frame(pivot, source_tip, np.array((0, -1, 0)))
                posed = segment_frame(joints[name], target_tip, np.array((0, -1, 0)))
                length = np.linalg.norm(target_tip - joints[name]) / np.linalg.norm(source_tip - pivot)
                relative = ((((points - pivot) @ local) * (.99, .96, length)) @ posed.T)
        result += (joints[name] + relative) * weight[:, None]
    return result, groups
