"""Color and falloff operations shared by the two apparel and skin passes."""
import numpy as np

def smooth(a, b, x):
    g = np.clip((x - a) / (b - a), 0, 1)
    return g * g * (3 - 2 * g)

def gaussian(x):
    return np.exp(-np.square(x))

def srgb_to_linear(rgb):
    return np.where(rgb <= 0.04045, rgb / 12.92, np.power((rgb + 0.055) / 1.055, 2.4))

def linear_to_srgb(rgb):
    rgb = np.clip(rgb, 0.0, 1.0)
    return np.where(rgb <= 0.0031308, 12.92 * rgb, 1.055 * np.power(rgb, 1 / 2.4) - 0.055)

def mix(a, b, t):
    return a + (b - a) * t[..., None]
