"""Author game-only combat actions using heel and wrist targets on the source rig."""
import math
from dataclasses import dataclass, replace

import bpy
from mathutils import Matrix, Quaternion, Vector

from assemble import aim, plant_foot, rotate_global
from combat_capture import pose_capture


@dataclass(frozen=True)
class Pose:
    lower: float = -0.015
    lean: float = 0.065
    yaw: float = -0.07
    roll: float = 0.0
    shift: tuple = (0.0, 0.0)
    left_foot: tuple = (0.024, -0.13, 0.0)
    right_foot: tuple = (-0.032, 0.098, 0.0)
    left_hand: tuple = (0.25, -0.13, 1.04)
    right_hand: tuple = (-0.25, -0.09, 1.02)
    grip: tuple = (0.10, 0.10)
    look: float = 0.0
    weapon_line: tuple | None = None


READY = Pose(
    lower=-0.055, lean=0.17, yaw=-0.24,
    left_foot=(0.058, -0.19, 0.0), right_foot=(-0.052, 0.15, 0.0),
    left_hand=(0.19, -0.29, 1.25), right_hand=(-0.20, -0.20, 1.17), grip=(0.64, 0.68),
)
GUARD = replace(
    READY, lower=-0.08, lean=0.24, yaw=-0.16,
    left_hand=(0.092, -0.30, 1.45), right_hand=(-0.104, -0.28, 1.36), grip=(0.66, 0.64),
)


def arm_targets(rig, side, target, grip, weapon_line=None):
    sign = 1 if side == 'l' else -1
    wrist = Vector(target)
    upper = rig.pose.bones['upperarm_' + side]
    fore = rig.pose.bones['lowerarm_' + side]
    hand = rig.pose.bones['hand_' + side]
    start = upper.head.copy()
    a, b = (fore.head - start).length, (hand.head - fore.head).length
    offset = wrist - start
    ray = offset.normalized()
    reach = min(offset.length, a + b - 0.008)
    inward = Vector((sign * (0.28 + grip * 0.42), 0.23, -0.84))
    pole = (inward - ray * inward.dot(ray)).normalized()
    length = (a * a + reach * reach - b * b) / (2 * reach)
    elbow = start + length * ray + math.sqrt(max(0, a * a - length * length)) * pole
    aim(rig, 'upperarm_' + side, 'lowerarm_' + side, elbow - start)
    aim(rig, 'lowerarm_' + side, 'hand_' + side, start + reach * ray - elbow)
    palm = (hand.head - fore.head).normalized()
    fingers = palm + Vector((-sign * 0.08, -0.14, -0.04))
    if weapon_line is not None:
        direction = Vector(weapon_line).normalized()
        fingers = fingers.lerp(Vector((-sign * 0.13, -0.36, -0.88)), 0.43)
        fingers -= direction * fingers.dot(direction)
        if fingers.length_squared < 0.025:
            fingers = Vector((-sign * 0.5, 0.0, -0.85))
            fingers -= direction * fingers.dot(direction)
    aim(rig, 'hand_' + side, 'middle_01_' + side, fingers)
    # Keep the side of the hand turned toward the body with relaxed fingers.
    width = rig.pose.bones['index_01_' + side].head - rig.pose.bones['pinky_01_' + side].head
    axis = (rig.pose.bones['middle_01_' + side].head - hand.head).normalized()
    reference = (Vector(weapon_line) if weapon_line is not None else
                 Vector((0.0, -0.68, 0.62 + (0.2 if grip > 0.5 else 0))))
    projected = (reference - axis * reference.dot(axis)).normalized()
    width = (width - axis * width.dot(axis)).normalized()
    tilt = math.atan2(axis.dot(width.cross(projected)), width.dot(projected))
    rotate_global(rig, 'hand_' + side, axis, tilt * (1.0 if weapon_line is not None else 0.87))
    articulate_hand(rig, side, grip)


def articulate_hand(rig, side, amount):
    sign = 1 if side == 'r' else -1
    bones = rig.data.bones
    wrist = bones['hand_' + side].head_local
    palm = (bones['middle_01_' + side].head_local - wrist).normalized()
    spread = (bones['index_01_' + side].head_local - bones['pinky_01_' + side].head_local).normalized()
    palm_normal = spread.cross(palm).normalized() * sign
    closure = min(1.0, 0.12 + amount * 1.12)
    for finger in ('index', 'middle', 'ring', 'pinky'):
        root = bones[f'{finger}_01_{side}'].head_local
        mid = bones[f'{finger}_02_{side}'].head_local
        curl = (mid - root).normalized().cross(palm_normal).normalized()
        for segment, maximum in [('01', 0.99), ('02', 1.52), ('03', 0.92)]:
            key = f'{finger}_{segment}_{side}'
            local_curl = bones[key].matrix_local.to_quaternion().inverted() @ curl
            rig.pose.bones[key].rotation_quaternion = Quaternion(local_curl, closure * maximum)
    hand = rig.pose.bones['hand_' + side]
    transform = hand.matrix @ bones['hand_' + side].matrix_local.inverted()
    center = wrist + 0.091 * palm + 0.022 * palm_normal
    for segment, child, offset in [
        ('01', '02', 0.030 * spread - 0.018 * palm + 0.008 * palm_normal),
        ('02', '03', 0.020 * spread + 0.016 * palm + 0.003 * palm_normal),
    ]:
        key = f'thumb_{segment}_{side}'
        next_key = f'thumb_{child}_{side}'
        here = rig.pose.bones[key].head
        current = (rig.pose.bones[next_key].head - here).normalized()
        target = (transform @ (center + offset) - here).normalized()
        aim(rig, key, next_key, current.lerp(target, closure * 0.88))
    distal_key = f'thumb_03_{side}'
    axis = palm.cross(-spread).normalized()
    local_axis = bones[distal_key].matrix_local.to_quaternion().inverted() @ axis
    rig.pose.bones[distal_key].rotation_quaternion = Quaternion(local_axis, closure * 0.36)


def build_pose(rig, state, role):
    for bone in rig.pose.bones:
        bone.rotation_mode = 'QUATERNION'
        bone.matrix_basis.identity()
    bpy.context.view_layer.update()
    pelvis = rig.pose.bones['pelvis']
    matrix = pelvis.matrix.copy()
    bias = 1.14 if role == 'heavy' else 1.0
    matrix.translation += Vector((state.shift[0] * bias, state.shift[1], state.lower))
    pelvis.matrix = matrix
    bpy.context.view_layer.update()
    rotate_global(rig, 'pelvis', (0, 0, 1), state.yaw * 0.31)
    rotate_global(rig, 'pelvis', (0, 1, 0), state.roll * 0.30)
    rotate_global(rig, 'spine_02', (0, 0, 1), state.yaw * 0.38)
    rotate_global(rig, 'spine_03', (0, 0, 1), state.yaw * 0.31)
    rotate_global(rig, 'spine_02', (1, 0, 0), state.lean * 0.51)
    rotate_global(rig, 'spine_03', (1, 0, 0), state.lean * 0.49)
    rotate_global(rig, 'spine_03', (0, 1, 0), state.roll * 0.70)
    rotate_global(rig, 'head', (1, 0, 0), state.look - state.lean * 0.56)
    rotate_global(rig, 'head', (0, 0, 1), state.yaw * -0.47)
    for side, heel, target, grip in [
        ('l', state.left_foot, state.left_hand, state.grip[0]),
        ('r', state.right_foot, state.right_hand, state.grip[1]),
    ]:
        origin = rig.data.bones['foot_' + side].head_local
        dx, dy, dz = heel
        plant_foot(rig, side, (origin.x + dx * bias, origin.y + dy, origin.z + dz + 0.007))
        x, y, z = target
        if role == 'heavy':
            x *= 1.13
            z += 0.015
        arm_targets(rig, side, (x, y, z), grip, state.weapon_line if side == 'r' else None)
    bpy.context.view_layer.update()


def gait(phase, clip, role):
    running = clip == 'run'
    lateral = clip.startswith('side')
    axis = {
        'side_l': (1, 0), 'side_r': (-1, 0), 'backstep': (0, 1),
        'walk': (0, -1), 'run': (0, -1),
    }[clip]
    speed_scale = 0.91 if role == 'heavy' else 1.0
    step_length = (1.04 if running else 0.81) * speed_scale
    if lateral or clip == 'backstep':
        step_length *= 0.69
    stance = 0.35 if running else 0.55

    def foot(t, sign):
        t %= 1
        if t <= stance:
            stride = (0.5 - t / stance) * step_length
            lift = 0.0
        else:
            swing = (t - stance) / (1 - stance)
            stride = (-0.5 + swing * swing * (3 - 2 * swing)) * step_length
            lift = math.sin(swing * math.pi) ** 1.3 * (0.144 if running else 0.084)
        return (axis[0] * stride + sign * (0.10 if lateral else 0.029), axis[1] * stride, lift)

    rotation = math.sin(phase * math.tau - 0.4)
    bob = 0.5 - 0.5 * math.cos(phase * math.tau * 2)
    elbow = 0.092 if running else 0.16
    fore = 0.17 if running else 0.13
    height = 1.18 if running else 0.99
    lean = 0.31 if running else (-0.085 if clip == 'backstep' else 0.085)
    if lateral:
        height += 0.11
        fore *= 0.42
    left_foot = foot(phase, 1)
    right_foot = foot(phase + 0.5, -1)
    return Pose(
        lower=-0.102 + (bob * 0.043 if running else bob * 0.022),
        lean=lean, yaw=0.17 * rotation, roll=0.079 * rotation + axis[0] * 0.12,
        shift=(rotation * (0.026 if not lateral else 0.045), -0.105 if running else -0.038),
        left_foot=left_foot, right_foot=right_foot,
        left_hand=(0.29 - elbow * 0.26, -0.11 + right_foot[1] * fore, height - rotation * 0.026),
        right_hand=(-0.30 + elbow * 0.25, -0.11 + left_foot[1] * fore, height + rotation * 0.029),
        grip=(0.21, 0.24 if role == 'civilian' else 0.75),
    )


def idle(phase, role):
    breath = math.sin(phase * math.tau)
    weight = math.cos(phase * math.tau)
    if role != 'civilian':
        return replace(
            READY, lower=-0.067 + breath * 0.006,
            lean=0.16 + breath * 0.025, roll=weight * 0.018,
            shift=(weight * 0.014, -0.02),
            left_hand=(0.24, -0.25, 1.14 + breath * 0.008),
            right_hand=(-0.28, -0.11, 1.10 + breath * 0.013),
        )
    return Pose(
        roll=weight * 0.025, shift=(weight * 0.012, -0.009),
        left_hand=(0.25, -0.089 + weight * 0.022, 0.91 + breath * 0.01),
        right_hand=(-0.25, -0.080 - weight * 0.017, 0.91 - breath * 0.012),
    )


def attack(which, gear, role):
    reverse = which == 'light2'
    heavy = which == 'heavy'
    counter = which == 'counter'
    armed = gear != 'hands'
    swing = -1 if reverse else 1
    lead = 'left' if reverse and not armed else 'right'
    off = 'right' if lead == 'left' else 'left'
    mass = 1.08 if role == 'heavy' else 1.0
    chest = 1.21 if gear == 'knife' else 1.28
    reach = 0.67 if armed else 0.76
    width = {'hands': 0.23, 'knife': 0.34, 'baton': 0.43}[gear] + (0.075 if heavy else 0.0)
    start = replace(READY, grip=(0.53, 0.94), weapon_line=(0.22, -0.54, 0.8)) if armed else READY
    windup = replace(
        start, lower=-0.10 if heavy else -0.079, lean=-0.11 if heavy else 0.065,
        yaw=-swing * (0.95 if heavy else 0.55) * mass, roll=(0.15 if heavy else 0.10) * swing,
        shift=(-0.067 * swing, 0.039 if heavy else 0.009),
        weapon_line=(-0.54 * swing, 0.45, 0.71) if armed else None,
        **{lead + '_hand': (-swing * (0.29 if reverse and armed else 0.38), 0.08 if heavy else -0.015,
                            chest + (0.29 if heavy else 0.02))},
    )
    planting = replace(windup, left_foot=(0.050, -0.25, 0.052), lower=-0.098)
    entry = replace(
        start, lower=-0.106, lean=0.22, yaw=-swing * 0.27, roll=0.04 * swing,
        shift=(-0.03 * swing, -0.066), left_foot=(0.056, -0.33, 0.0),
        weapon_line=(-0.75 * swing, -0.63, 0.19) if armed else None,
        **{lead + '_hand': (-width * swing, -reach * 0.71, chest + (0.11 if heavy else 0.035))},
    )
    contact = replace(
        entry, lower=-0.13 if heavy else -0.103, lean=0.39 if heavy else 0.28,
        yaw=swing * (0.56 if heavy else 0.31), roll=-swing * 0.128,
        shift=(swing * 0.027, -0.139 if heavy else -0.111),
        weapon_line=(0.08 * swing, -1.0, -0.11 if heavy else 0.14) if armed else None,
        **{lead + '_hand': (-swing * 0.032, -reach, chest),
           off + '_hand': (0.27 if off == 'left' else -0.27, -0.20, 1.24)},
    )
    follow = replace(
        contact, lower=-0.15 if heavy else -0.112, yaw=swing * (0.91 if heavy else 0.61) * mass,
        roll=-swing * 0.22, shift=(swing * 0.060, -0.13),
        weapon_line=(swing * 0.90, -0.41, -0.28 if heavy else -0.02) if armed else None,
        **{lead + '_hand': (swing * width, -reach * 0.71, chest - (0.17 if heavy else 0.05))},
    )
    release = replace(
        start, lower=-0.066, yaw=start.yaw + swing * 0.17, shift=(swing * 0.018, -0.042),
        left_foot=(0.055, -0.29, 0.030),
    )
    return [(0.0, start), (0.24 if counter else 0.29, windup), (0.35, planting), (0.42, entry),
            (0.505, contact), (0.59, follow), (0.72, release), (0.93, start), (1.0, start)]


def evade(direction):
    dx, dy = direction
    preload = replace(
        READY, lower=-0.16, roll=dx * 0.23, lean=0.30,
        left_hand=(0.13, -0.28, 1.26), right_hand=(-0.23, -0.23, 1.15),
    )
    sidestep = replace(
        preload, lower=-0.36, lean=0.54 if dy <= 0 else -0.06, yaw=dx * 0.44, roll=dx * 0.72,
        shift=(dx * 0.14, dy * 0.14),
        left_foot=(0.084 + dx * 0.14, -0.12 + dy * 0.28, 0.065 if dx < 0 else 0.02),
        right_foot=(-0.096 + dx * 0.06, 0.12 + dy * 0.24, 0.055 if dx > 0 else 0.025),
        left_hand=(0.26 + dx * 0.075, -0.23 + dy * 0.09, 0.94),
        right_hand=(-0.266 + dx * 0.15, -0.27 + dy * 0.09, 1.02),
    )
    return [(0.0, READY), (0.19, preload), (0.44, sidestep), (0.68, preload), (1.0, READY)]


def reactions():
    hit = replace(
        READY, lower=-0.085, lean=-0.40, yaw=0.44, roll=-0.41, shift=(0.047, 0.115), look=-0.32,
        left_hand=(0.33, -0.16, 1.12), right_hand=(-0.31, -0.06, 1.11),
        right_foot=(-0.062, 0.32, 0.045),
    )
    stumble = replace(
        hit, lower=-0.20, lean=-0.59, yaw=0.64, roll=-0.38, shift=(0.046, 0.24),
        left_hand=(0.43, -0.07, 1.07), right_hand=(-0.42, 0.20, 0.93),
        left_foot=(0.061, -0.10, 0.05), right_foot=(-0.07, 0.39, 0.015),
    )
    catch = replace(
        stumble, lower=-0.46, lean=-0.59, yaw=0.58, roll=-0.44, shift=(0.07, 0.35),
        left_hand=(0.34, -0.04, 0.73), right_hand=(-0.29, 0.56, 0.24),
        left_foot=(0.056, -0.22, 0.02), right_foot=(-0.11, 0.18, 0.015),
    )
    floor = replace(
        catch, lower=-0.79, lean=-0.25, yaw=-0.2, roll=-0.04, shift=(0.025, 0.04),
        left_hand=(0.34, 0.58, 0.105), right_hand=(-0.38, 0.53, 0.115), look=0.22,
        left_foot=(0.09, -0.47, 0.035), right_foot=(-0.095, -0.41, 0.022),
    )
    return hit, stumble, catch, floor


def fall_to_floor(rig, state, amount, role):
    if amount <= 0:
        build_pose(rig, state, role)
        return
    pelvis = rig.pose.bones['pelvis']
    if amount >= 0.68:
        # Pose the legs and chest in world-space after rotating the hips onto the floor.
        for bone in rig.pose.bones:
            bone.rotation_mode = 'QUATERNION'
            bone.matrix_basis.identity()
        bpy.context.view_layer.update()
        mat = pelvis.matrix.copy()
        mat.translation = Vector((0.035, 0.15 + amount * 0.10, 0.22 - amount * 0.05))
        pelvis.matrix = mat
        bpy.context.view_layer.update()
        rotate_global(rig, 'pelvis', (1, 0, 0), -1.26 - amount * 0.24)
        rotate_global(rig, 'pelvis', (0, 0, 1), 0.32 + amount * 0.13)
        rotate_global(rig, 'spine_02', (1, 0, 0), 0.03)
        rotate_global(rig, 'head', (0, 0, 1), -0.35)
        for side, s in [('l', 1), ('r', -1)]:
            plant_foot(rig, side, (s * 0.13 - 0.07, -0.53 + s * 0.085, 0.115 if s < 0 else 0.084))
            arm_targets(rig, side, (s * 0.48 + 0.16, 0.59, 0.075), 0.16)
        return
    build_pose(rig, state, role)
    rotate_global(rig, 'pelvis', (1, 0, 0), -amount * 1.24)


def _write_keys(rig, frame):
    for bone in rig.pose.bones:
        bone.keyframe_insert('rotation_quaternion', frame=frame, group=bone.name)
        if bone.name == 'pelvis':
            bone.keyframe_insert('location', frame=frame, group=bone.name)


def author(rig, role, captures=None):
    for action in list(bpy.data.actions):
        bpy.data.actions.remove(action)
    animation = rig.animation_data_create()
    armed_actions = {
        which + gear: (40, attack(which, gear.lstrip('_') or 'hands', role))
        for which in ('light', 'light2', 'heavy', 'counter')
        for gear in ('', '_knife', '_baton')
    }
    hit, stumble, catch, floor = reactions()
    receive = replace(hit, lean=-0.16, yaw=0.25, right_foot=READY.right_foot)
    gather = replace(
        READY, lower=-0.56, lean=0.79, yaw=-0.36, roll=-0.21, shift=(-0.055, -0.07), look=0.68,
        left_hand=(0.23, -0.19, 0.64), right_hand=(-0.067, -0.61, 0.104),
        left_foot=(0.030, -0.29, 0.0), right_foot=(-0.060, 0.18, 0.0), grip=(0.24, 0.12),
    )
    get_up = replace(gather, lower=-0.26, lean=0.59, right_hand=(-0.25, -0.38, 0.72))
    belt = replace(
        READY, lower=-0.042, lean=0.19, yaw=-0.17, roll=-0.08, grip=(0.26, 0.85),
        left_hand=(0.27, -0.18, 1.09), right_hand=(-0.29, 0.005, 0.86),
    )
    actions = armed_actions | {
        'guard': (9, [(0.0, READY), (0.48, replace(GUARD, lower=-0.091)), (1.0, GUARD)]),
        'guard_hit': (18, [(0.0, GUARD),
                           (0.18, replace(GUARD, lower=-0.13, lean=0.044, yaw=0.16, roll=0.13,
                                          shift=(0.015, 0.055), left_hand=(0.11, -0.23, 1.46))),
                           (0.53, replace(GUARD, lower=-0.11, lean=0.22)), (1.0, GUARD)]),
        'parry': (15, [(0.0, GUARD), (0.28, replace(GUARD, left_hand=(0.29, -0.48, 1.46))),
                       (0.56, replace(GUARD, yaw=0.32, right_hand=(-0.27, -0.36, 1.38))), (1.0, READY)]),
        'hit': (25, [(0.0, READY), (0.14, hit), (0.39, receive),
                     (0.72, replace(READY, lower=-0.113, lean=0.24, shift=(-0.016, 0.013))), (1.0, READY)]),
        'dodge': (22, evade((0, -1))), 'dodge_back': (22, evade((0, 1))),
        'dodge_l': (22, evade((1, 0))), 'dodge_r': (22, evade((-1, 0))),
        'pickup': (32, [(0.0, READY), (0.20, get_up), (0.44, gather),
                        (0.57, replace(gather, lower=-0.52, right_hand=(-0.113, -0.48, 0.22), grip=(0.25, 0.94))),
                        (0.81, replace(get_up, grip=(0.25, 0.94))), (1.0, READY)]),
        'equip': (21, [(0.0, READY), (0.20, belt), (0.45, belt),
                      (0.69, replace(READY, right_hand=(-0.28, -0.12, 1.0))), (1.0, READY)]),
    }
    samples = tuple(frame / 24 for frame in range(25))
    captures = captures or {}
    for clip, frames in [('walk', 24), ('run', 22), ('backstep', 26), ('side_l', 26), ('side_r', 26)]:
        if clip in captures:
            actions[clip] = (len(captures[clip].frames) - 1, [])
            if clip != 'run':
                actions['guard_' + clip] = actions[clip]
            continue
        actions[clip] = (frames, [(phase, gait(phase, clip, role)) for phase in samples])
        if clip != 'run':
            guard_steps = []
            for phase in samples:
                step = gait(phase, clip, role)
                guard_steps.append((phase, replace(
                    GUARD, lower=step.lower - 0.082, yaw=GUARD.yaw + step.yaw * 0.24,
                    roll=step.roll * 0.45, shift=step.shift,
                    left_foot=tuple(value * 0.80 for value in step.left_foot),
                    right_foot=tuple(value * 0.80 for value in step.right_foot),
                )))
            actions['guard_' + clip] = (frames, guard_steps)
    actions['idle'] = (96, [(phase, idle(phase, role)) for phase in (0, 0.25, 0.5, 0.75, 1)])
    actions['idle_armed'] = (96, [(phase, replace(idle(phase, role), grip=(0.23, 0.87)))
                                  for phase in (0, 0.25, 0.5, 0.75, 1)])
    actions['down'] = (26, [])
    for name, (frames, keys) in actions.items():
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        animation.action = action
        if name.removeprefix('guard_') in captures:
            clip = name.removeprefix('guard_')
            guarded = name.startswith('guard_')
            for frame in range(frames + 1):
                pose_capture(rig, captures[clip], frame, clip, guarded, role,
                             GUARD if guarded else Pose(), build_pose, articulate_hand)
                _write_keys(rig, 1 + frame)
        elif name == 'down':
            for phase, state, settle in [(0.0, READY, 0.0), (0.20, hit, 0.0), (0.39, stumble, 0.0),
                                         (0.57, catch, 0.0), (0.70, floor, 0.68), (0.91, floor, 1.0), (1.0, floor, 1.03)]:
                fall_to_floor(rig, state, settle, role)
                _write_keys(rig, 1 + round(frames * phase))
        else:
            for phase, state in keys:
                build_pose(rig, state, role)
                _write_keys(rig, 1 + round(frames * phase))
        animation.action = None
        track = animation.nla_tracks.new()
        track.name = name
        track.strips.new(name, 1, action)
        track.mute = True
    for bone in rig.pose.bones:
        bone.matrix_basis = Matrix.Identity(4)
