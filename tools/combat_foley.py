#!/usr/bin/env python3
"""Build the original UNDERPASS combat foley bank using Python's standard library."""

from array import array
from math import cos, exp, sin, sqrt, tau
from pathlib import Path
from random import Random
import sys
import wave


RATE = 32_000
OUT = Path(__file__).resolve().parents[1] / "ui" / "combat_foley"


def frames(seconds):
    return round(seconds * RATE)


def lowpass(samples, hz):
    """A two-pole Butterworth section."""
    angle = tau * hz / RATE
    alpha = sin(angle) / sqrt(2)
    divisor = 1 + alpha
    b0 = (1 - cos(angle)) / (2 * divisor)
    b1 = 2 * b0
    a1 = -2 * cos(angle) / divisor
    a2 = (1 - alpha) / divisor
    x1 = x2 = y1 = y2 = 0
    result = []
    for sample in samples:
        value = b0 * sample + b1 * x1 + b0 * x2 - a1 * y1 - a2 * y2
        result.append(value)
        x2, x1, y2, y1 = x1, sample, y1, value
    return result


def noise(rng, duration, low, high, loop=False):
    count = frames(duration)
    samples = [rng.uniform(-1, 1) for _ in range(count)]
    if loop:
        preroll = min(count, frames(0.30))
        samples = samples[-preroll:] + samples
    upper = lowpass(samples, high)
    if low:
        bottom = lowpass(samples, low)
        upper = [a - b for a, b in zip(upper, bottom)]
    result = upper[-count:]
    rms = sqrt(sum(sample * sample for sample in result) / count)
    return [sample / max(rms, 0.001) for sample in result]


def put(destination, source, start, gain=1.0):
    offset = frames(start)
    for i, sample in enumerate(source[:max(0, len(destination) - offset)]):
        destination[offset + i] += gain * sample


def burst(rng, duration, low, high, attack, decay):
    samples = noise(rng, duration, low, high)
    return [
        sample * min(1, i / frames(attack)) * exp(-i / frames(decay))
        for i, sample in enumerate(samples)
    ]


def friction(rng, duration, low, high, pulses):
    samples = noise(rng, duration, low, high)
    irregularity = noise(rng, duration, 14, 52)
    result = []
    count = len(samples)
    for i, sample in enumerate(samples):
        t = i / RATE
        envelope = sum(level * exp(-((t - center) / width) ** 2) for center, width, level in pulses)
        edge = min(1, i / 93, (count - 1 - i) / 123)
        grain = max(0.45, min(1.65, 1 + 0.26 * irregularity[i]))
        result.append(sample * envelope * grain * edge)
    return result


def modes(duration, partials, attack=0.002, glide=0.0):
    result = [0.0] * frames(duration)
    for hz, gain, decay in partials:
        for i in range(len(result)):
            t = i / RATE
            phase = tau * (hz * t + glide * (1 - exp(-t * 27)) / 27)
            result[i] += gain * sin(phase) * exp(-t / decay) * min(1, t / attack)
    return result


def slap(rng, weight, bright, duration=0.18):
    low = 96 * bright
    out = modes(duration, [(low, 0.38 * weight, 0.027), (low * 1.51, 0.11, 0.018)], glide=35)
    put(out, burst(rng, duration, 83, 430, 0.001, 0.037), 0, 0.28 * weight)
    put(out, burst(rng, 0.11, 490, 2200, 0.001, 0.012), 0, 0.32)
    put(out, burst(rng, 0.05, 1700, 5400, 0.001, 0.006), 0, 0.15 * bright)
    return out


def metal(rng, material, strike=1.0):
    partials = {
        "knife": [(946, 0.20, 0.093), (1763, 0.19, 0.101), (2921, 0.14, 0.073),
                  (4649, 0.08, 0.042), (6511, 0.058, 0.031)],
        "baton": [(391, 0.22, 0.125), (807, 0.22, 0.113), (1469, 0.14, 0.074),
                  (2917, 0.11, 0.063), (4399, 0.05, 0.034)],
        "gate": [(176, 0.15, 0.18), (327, 0.24, 0.17), (598, 0.17, 0.11),
                 (1259, 0.08, 0.11), (2467, 0.048, 0.07)],
    }[material]
    shift = rng.uniform(0.96, 1.04)
    out = modes(0.56, [(hz * shift, gain * strike, tail) for hz, gain, tail in partials], 0.0007)
    put(out, burst(rng, 0.12, 1040, 6800, 0.0007, 0.018), 0, 0.24 * strike)
    return out


def tile_tail(source, rng, amount=0.25):
    """Create early reflections with a progressively darker late field."""
    dry = source[:]
    result = source + [0.0] * frames(0.31)
    for delay, gain, cutoff in [(0.029, 0.44, 3550), (0.052, 0.32, 2460), (0.081, 0.24, 1860),
                                (0.126, 0.18, 1490), (0.173, 0.115, 1260), (0.224, 0.075, 950)]:
        delay += rng.uniform(-0.004, 0.004)
        put(result, lowpass(dry, cutoff), delay, gain * amount)
    return result


def foot(rng, brisk, surface="tile"):
    out = [0.0] * frames(0.26)
    material = rng.uniform(0.89, 1.12)
    toe = rng.uniform(0.042, 0.068) if brisk else rng.uniform(0.057, 0.092)
    weight = 1.12 if brisk else 0.80
    put(out, slap(rng, weight, material, 0.105), 0.004, 0.69)
    put(out, modes(0.094, [(112 * material, 0.19, 0.022), (234 * material, 0.12, 0.02)], glide=-21), toe)
    put(out, burst(rng, 0.12, 850, 5100, 0.004, 0.027), toe, 0.24)
    fabric = friction(rng, 0.15, 270, 3100, [(0.042, 0.018, 1), (0.077, 0.019, 0.60)])
    put(out, fabric, 0.018, 0.14 if brisk else 0.09)
    grit = friction(rng, 0.15, 1790, 7500, [(0.063, 0.017, 0.75), (0.092, 0.021, 0.58)])
    put(out, grit, 0.037, rng.uniform(0.06, 0.11))
    if surface == "stair":
        # Contact on the ribbed nosing and a short return from the side wall.
        put(out, modes(0.12, [(468 * material, 0.24, 0.032), (1243 * material, 0.08, 0.023)]), 0.008)
        put(out, burst(rng, 0.09, 1380, 4400, 0.003, 0.019), toe, 0.11)
        return tile_tail(out, rng, 0.12)
    if surface == "deck":
        put(out, modes(0.22, [(147 * material, 0.34, 0.083), (329 * material, 0.16, 0.047)]), 0.009)
        return out
    if surface == "street":
        return out
    return tile_tail(out, rng, 0.25)


def surface_steps():
    for surface in ("stair", "deck", "street"):
        for cue, brisk, peak in [("step", False, 0.66), ("sprint", True, 0.72)]:
            bank(cue + "_" + surface, lambda rng: foot(rng, brisk, surface), 3, peak)


def windup(rng):
    cloth = friction(rng, 0.32, 290, 3180, [(0.048, 0.027, 0.87), (0.112, 0.037, 0.42),
                                          (0.166, 0.022, 0.53)])
    out = [0.0] * frames(0.32)
    put(out, cloth, 0.004, 0.22)
    put(out, burst(rng, 0.22, 96, 690, 0.008, 0.056), 0.025, 0.12)
    put(out, friction(rng, 0.18, 970, 5400, [(0.05, 0.022, 0.75)]), 0.043, 0.07)
    return tile_tail(out, rng, 0.13)


def swing(rng, weapon):
    cutoff = {"hands": (230, 2350), "knife": (720, 6300), "baton": (120, 1690)}[weapon]
    crest = {"hands": 0.059, "knife": 0.050, "baton": 0.075}[weapon]
    width = {"hands": 0.034, "knife": 0.019, "baton": 0.045}[weapon]
    crest += rng.uniform(-0.007, 0.007)
    out = [0.0] * frames(0.23)
    put(out, friction(rng, 0.205, *cutoff, [(crest, width, 0.83), (crest + 0.031, 0.018, 0.35)]), 0, 0.35)
    put(out, friction(rng, 0.18, 470, 2550, [(crest + 0.02, 0.022, 0.80)]), 0.007, 0.10)
    if weapon == "knife":
        put(out, burst(rng, 0.08, 2800, 7300, 0.006, 0.028), crest, 0.10)
    return tile_tail(out, rng, 0.18)


def breath(rng, tired):
    duration = 0.53 if tired else 0.29
    out = friction(rng, duration, 210, 1400,
                   [(0.115, 0.082, 0.72), (0.277, 0.092, 0.44)] if tired else [(0.091, 0.055, 0.67)])
    put(out, friction(rng, duration, 630, 2450, [(0.155, 0.088, 0.63)]), 0.0, 0.37)
    shiver = noise(rng, duration, 24, 63)
    return [sample * (0.84 + 0.16 * max(-1, min(1, shiver[i]))) for i, sample in enumerate(out)]


def dodge(rng):
    out = [0.0] * frames(0.44)
    put(out, friction(rng, 0.32, 210, 2680, [(0.071, 0.034, 0.72), (0.16, 0.058, 0.46)]), 0, 0.26)
    put(out, friction(rng, 0.25, 880, 5800, [(0.052, 0.023, 0.72), (0.123, 0.044, 0.94)]), 0.01, 0.21)
    put(out, breath(rng, False), 0.01, 0.15)
    put(out, slap(rng, 0.7, 0.82), 0.234, 0.53)
    return tile_tail(out, rng, 0.26)


def impact(rng, kind, weapon):
    out = [0.0] * frames(0.50)
    weight = {"hit": 0.91, "block": 0.65, "parry": 0.57, "counter": 1.3, "guard_break": 1.16}[kind]
    brightness = {"hands": 1.0, "knife": 1.32, "baton": 0.87}[weapon] * rng.uniform(0.9, 1.11)
    if kind == "parry":
        put(out, burst(rng, 0.095, 1300, 6350, 0.001, 0.02), 0.002, 0.41)
        put(out, modes(0.34, [(452, 0.15, 0.038), (1189, 0.10, 0.06), (2279, 0.07, 0.079)]), 0.011)
    put(out, slap(rng, weight, brightness), 0.004, 0.70)
    fabric = friction(rng, 0.27, 240, 3860, [(0.019, 0.013, 1.0), (0.091, 0.035, 0.55)])
    put(out, fabric, 0.015, 0.25)
    if weapon in ("knife", "baton"):
        strength = 0.57 if kind in ("parry", "block") else 0.16
        put(out, metal(rng, weapon, strength), 0.003)
        if weapon == "knife":
            put(out, burst(rng, 0.12, 1310, 6200, 0.001, 0.016), 0.003, 0.32)
        else:
            put(out, modes(0.23, [(190, 0.25, 0.043), (383, 0.11, 0.027)], glide=41), 0.002)
    if kind in ("counter", "guard_break"):
        put(out, slap(rng, 0.61, 0.88), 0.037 if kind == "counter" else 0.076, 0.45)
        put(out, breath(rng, False), 0.057, 0.15)
    return tile_tail(out, rng, 0.31)


def down(rng):
    out = [0.0] * frames(0.82)
    cloth = friction(rng, 0.47, 250, 2700, [(0.14, 0.037, 0.60), (0.258, 0.067, 0.81),
                                           (0.342, 0.035, 0.73)])
    put(out, cloth, 0.04, 0.19)
    put(out, slap(rng, 1.25, 0.72), 0.302 + rng.uniform(-0.032, 0.032), 0.84)
    put(out, slap(rng, 0.72, 0.88), 0.431 + rng.uniform(-0.028, 0.028), 0.35)
    put(out, burst(rng, 0.26, 440, 2680, 0.009, 0.075), 0.392, 0.18)
    return tile_tail(out, rng, 0.36)


def equipment(rng, weapon, pickup):
    out = [0.0] * frames(0.46)
    contact = 0.192 if pickup else 0.066
    put(out, windup(rng), 0.028 if pickup else 0, 0.75)
    put(out, burst(rng, 0.12, 800, 4460, 0.004, 0.019), contact, 0.31)
    if weapon != "hands":
        put(out, metal(rng, weapon, 0.27), contact + 0.02)
    if pickup:
        put(out, friction(rng, 0.21, 910, 6200, [(0.055, 0.033, 0.92)]), contact - 0.04, 0.19)
    return tile_tail(out, rng, 0.20)


def drop(rng, weapon):
    out = [0.0] * frames(0.96)
    for start, gain in [(0.003, 1), (0.13, 0.58), (0.215, 0.36), (0.264, 0.22), (0.302, 0.14)]:
        put(out, metal(rng, weapon, gain), start + rng.uniform(0, 0.015))
    put(out, friction(rng, 0.42, 710, 5700, [(0.12, 0.07, 1.0), (0.225, 0.083, 0.47)]), 0.062, 0.16)
    if weapon == "baton":
        put(out, slap(rng, 0.87, 0.85), 0.005, 0.43)
    return tile_tail(out, rng, 0.34)


def arrival(rng):
    out = [0.0] * frames(0.92)
    put(out, burst(rng, 0.38, 130, 2500, 0.012, 0.087), 0.04, 0.21)
    put(out, metal(rng, "gate", 0.39), 0.03)
    put(out, metal(rng, "gate", 0.26), 0.23)
    put(out, foot(rng, False), 0.148, 0.35)
    return tile_tail(out, rng, 0.40)


def gate(rng):
    duration = 2.24
    out = [0.0] * frames(duration)
    put(out, metal(rng, "gate", 0.93), 0.017)
    put(out, burst(rng, 0.29, 110, 2750, 0.004, 0.048), 0.07, 0.26)
    motor = friction(rng, 1.91, 48, 237, [(0.39, 0.23, 0.54), (0.88, 0.50, 0.96)])
    rail = friction(rng, 1.72, 520, 3090, [(0.28, 0.16, 0.54), (0.68, 0.37, 0.86), (1.26, 0.23, 0.75)])
    for i in range(len(motor)):
        t = i / RATE
        motor[i] = motor[i] * (0.7 + 0.32 * sin(tau * 18.1 * t)) + (
            0.19 * sin(tau * (71.4 * t + 3.7 * t * t))
            * min(1, t * 7, max(0, 1.55 - t) * 5)
        )
    put(out, motor, 0.16, 0.44)
    put(out, rail, 0.27, 0.21)
    for index in range(12):
        start = 0.24 + index * 0.113 + rng.uniform(-0.023, 0.023)
        put(out, metal(rng, "gate", rng.uniform(0.11, 0.31)), start)
    put(out, slap(rng, 1.15, 0.84), 1.70, 0.57)
    put(out, metal(rng, "gate", 0.55), 1.708)
    return tile_tail(out, rng, 0.36)


def ferry(rng):
    out = [0.0] * frames(4.1)
    for start, length, strength in [(0.22, 1.39, 1.0), (2.13, 0.96, 0.69)]:
        notes = [94.2, 98.6, 141.6, 188.4, 283.1, 376.8]
        phases = [rng.uniform(0, tau) for _ in notes]
        strengths = [0.31, 0.19, 0.20, 0.24, 0.13, 0.045]
        for i in range(frames(length + 0.53)):
            t = i / RATE
            onset = min(1, (t / 0.28) ** 1.7)
            release = exp(-max(0, t - length + 0.10) / 0.18)
            drawl = 3.4 * (1 - exp(-t * 3.8)) - 0.64 * t * t
            value = sum(gain * sin(tau * (hz * t + drawl) + phase)
                        for hz, gain, phase in zip(notes, strengths, phases))
            out[frames(start) + i] += value * onset * release * strength
    put(out, friction(rng, 3.70, 120, 725, [(1.0, 0.85, 0.36), (2.61, 0.47, 0.23)]), 0, 0.15)
    return tile_tail(out, rng, 0.31)


def drip(rng):
    out = [0.0] * frames(0.45)
    for when, gain in [(0.017, 1), (0.123, 0.26)]:
        put(out, modes(0.21, [(901, 0.15, 0.026), (1667, 0.28, 0.047), (2511, 0.14, 0.027)],
                       0.001, glide=-310), when, gain)
        put(out, burst(rng, 0.13, 1200, 6350, 0.001, 0.013), when, gain * 0.29)
    return tile_tail(out, rng, 0.58)


def passing_vehicle(rng):
    duration = 5.30
    out = friction(rng, duration, 27, 248, [(1.62, 0.73, 0.79), (2.59, 1.05, 0.93), (3.52, 0.67, 0.51)])
    tire = friction(rng, duration, 179, 1290, [(2.11, 0.76, 0.70), (2.99, 1.08, 0.41)])
    put(out, tire, 0, 0.33)
    for i in range(len(out)):
        t = i / RATE
        doppler = 62 * t + 9.4 * (1 - exp(-t * 0.78))
        out[i] += 0.20 * sin(tau * doppler) * exp(-((t - 2.15) / 0.94) ** 2)
    return out


def ambience(rng, room):
    duration = 12.0
    bottom = noise(rng, duration, 30 if room else 25, 112 if room else 145, loop=True)
    middle = noise(rng, duration, 152 if room else 114, 620 if room else 855, loop=True)
    air = noise(rng, duration, 455, 1550 if room else 2230, loop=True)
    plain = []
    count = len(bottom)
    for i, (low, mid, upper) in enumerate(zip(bottom, middle, air)):
        phase = tau * i / count
        level = 0.84 + 0.09 * cos(phase * 3) + 0.067 * sin(phase * 7 + 0.8)
        if room:
            vent = 0.045 * sin(phase * 692) + 0.024 * sin(phase * 1049 + sin(phase * 4) * 0.36)
            plain.append((0.215 * low + 0.155 * mid + 0.064 * upper + vent) * level)
        else:
            roll = 0.62 + 0.28 * cos(phase + 1.1) + 0.10 * sin(phase * 2)
            plain.append((0.53 * low + 0.26 * mid + 0.093 * upper) * level * roll)
    if not room:
        return [plain]
    sides = []
    for _ in range(2):
        side = noise(rng, duration, 99, 1650, loop=True)
        sides.append([mid * 0.84 + width * 0.13 for mid, width in zip(plain, side)])
    return sides


def write(name, channels, target):
    gain = target / max(abs(value) for channel in channels for value in channel)
    pcm = array("h", (round(value * gain * 32_767) for frame in zip(*channels) for value in frame))
    if sys.byteorder != "little":
        pcm.byteswap()
    with wave.open(str(OUT / (name + ".wav")), "wb") as wav:
        wav.setparams((len(channels), 2, RATE, 0, "NONE", "not compressed"))
        wav.writeframes(pcm.tobytes())


def bank(name, sample, count, peak):
    for index in range(count):
        rng = Random("underpass-combat-v1/" + name + "/" + str(index))
        data = sample(rng)
        for i in range(min(208, len(data))):
            data[-i - 1] *= i / 207
        write(f"{name}_{index + 1}", [data], peak)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    bank("step", lambda rng: foot(rng, False), 4, 0.66)
    bank("sprint", lambda rng: foot(rng, True), 4, 0.72)
    surface_steps()
    bank("windup", windup, 3, 0.59)
    bank("guard", lambda rng: friction(rng, 0.31, 260, 2690, [(0.047, 0.024, 0.57), (0.108, 0.04, 0.63)]),
         2, 0.48)
    bank("dodge", dodge, 3, 0.71)
    bank("evade", lambda rng: friction(rng, 0.22, 560, 4200, [(0.043, 0.025, 0.61), (0.092, 0.039, 0.34)]),
         2, 0.48)
    bank("tired", lambda rng: breath(rng, True), 3, 0.50)
    bank("down", down, 3, 0.75)
    bank("arrival", arrival, 2, 0.67)
    bank("gate", gate, 1, 0.74)
    bank("ferry", ferry, 1, 0.69)
    bank("drip", drip, 3, 0.63)
    bank("vehicle", passing_vehicle, 2, 0.68)
    for weapon in ("hands", "knife", "baton"):
        bank("swing_" + weapon, lambda rng: swing(rng, weapon), 2, 0.63)
        bank("equip_" + weapon, lambda rng: equipment(rng, weapon, False), 2, 0.60)
        if weapon != "hands":
            bank("pickup_" + weapon, lambda rng: equipment(rng, weapon, True), 2, 0.62)
            bank("drop_" + weapon, lambda rng: drop(rng, weapon), 2, 0.68)
        for kind, target in [("hit", 0.79), ("block", 0.73), ("parry", 0.83),
                             ("counter", 0.85), ("guard_break", 0.83)]:
            bank(kind + "_" + weapon, lambda rng: impact(rng, kind, weapon), 2, target)
    write("tiled_air", ambience(Random("underpass-tiled-air"), True), 0.43)
    write("city", ambience(Random("underpass-city"), False), 0.52)


if __name__ == "__main__":
    main()
