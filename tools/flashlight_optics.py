"""Build the linear grayscale reflector pattern for the in-game torch projector."""
import math
from pathlib import Path
from PIL import Image


def smooth_edge(a, b, radius):
    value = min(1.0, max(0.0, (radius - a) / (b - a)))
    return value * value * (3.0 - 2.0 * value)


image = Image.new("RGB", (256, 256))
values = []
for y in range(image.height):
    for x in range(image.width):
        u, v = (x - 127.5) / 127.5, (y - 127.5) / 127.5
        radius = math.hypot(u, v)
        angle = math.atan2(v, u)
        reflector = radius * (1.0 + 0.023 * math.cos(7 * angle) + 0.010 * math.sin(3 * angle))
        hot_spot = 0.78 * math.exp(-3.8 * reflector * reflector)
        spill = 0.22 * (1.0 - smooth_edge(0.60, 1.0, radius))
        ring = 0.032 * math.exp(-((reflector - 0.62) / 0.065) ** 2)
        intensity = min(1.0, hot_spot + spill + ring) * (1.0 - smooth_edge(0.84, 1.0, radius))
        values.append(tuple(round(255 * intensity ** (1 / 2.2) * tint) for tint in (1.0, 0.995, 0.985)))
image.putdata(values)
image.save(Path(__file__).resolve().parents[1] / "gameplay" / "art" / "reflector.png")
