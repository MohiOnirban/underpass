"""Enhance MakeHuman's photographed features using their original atlas coordinates."""
import numpy as np
from glb import append_image, read_texture
from image_math import gaussian, linear_to_srgb, smooth, srgb_to_linear
SIZE = 1536

def boxblur(a, radius):
    radius = int(radius)
    for axis in (0, 1):
        b = np.swapaxes(a, 0, axis)
        pad = np.pad(b, [(radius + 1, radius)] + [(0, 0)] * (b.ndim - 1), mode='edge')
        cs = np.cumsum(pad, axis=0, dtype=np.float64)
        a = np.swapaxes((cs[2 * radius + 1:] - cs[:-(2 * radius + 1)]) / (2 * radius + 1), 0, axis).astype(np.float32)
    return a

def masks():
    v, u = np.indices((SIZE, SIZE), dtype=np.float32) / SIZE
    face = smooth(0.765, 0.821, u) * smooth(0.971, 0.941, u) * smooth(0.377, 0.434, v) * smooth(0.653, 0.6, v)
    eye_map = gaussian((u - 0.842) / 0.025) * (gaussian((v - 0.482) / 0.028) + gaussian((v - 0.554) / 0.026))
    nasal_map = gaussian((u - 0.875) / 0.026) * gaussian((v - 0.517) / 0.046)
    lip_map = gaussian((u - 0.91) / 0.025) * gaussian((v - 0.517) / 0.029)
    cheeks = gaussian((u - 0.871) / 0.035) * (gaussian((v - 0.456) / 0.027) + gaussian((v - 0.579) / 0.027))
    return (face, eye_map, nasal_map, lip_map, cheeks, u, v)

def skin_maps(kind, doc, buf, m, *, ffmpeg):
    p = m['pbrMetallicRoughness']
    color = read_texture(doc, buf, p['baseColorTexture']['index'], size=SIZE, ffmpeg=ffmpeg)
    original_normal = read_texture(doc, buf, m['normalTexture']['index'], size=SIZE, ffmpeg=ffmpeg)
    factor = np.array(p.get('baseColorFactor', [1, 1, 1])[:3], dtype=np.float32)
    face, eyes, nasal, lips, cheeks, u, v = masks()
    luma = color @ np.array([0.23, 0.66, 0.11], dtype=np.float32)
    fine = luma - boxblur(luma, 4)
    lines = boxblur(luma, 3) - boxblur(luma, 16)
    sculpt = luma - boxblur(luma, 35)
    local = face * (eyes * 0.56 + nasal * 0.59 + lips * 0.76)
    contrast = (0.36 * sculpt + 0.54 * lines + 0.36 * fine) * face
    contrast += np.minimum(sculpt, 0) * (0.59 if kind == 'mara' else 0.44) * local
    contrast += np.minimum(lines, 0) * (0.73 if kind == 'mara' else 0.54) * local
    shaded = color + contrast[..., None]
    blush = cheeks * (0.4 + 0.6 * smooth(0.1, 0.8, u))
    complexion_shifts = np.stack((0.008 * blush + 0.008 * lips, -0.017 * blush - 0.022 * lips, -0.01 * blush - 0.013 * lips), axis=-1)
    lips_tone = smooth(0.036, 0.098, color[:, :, 0] - color[:, :, 1]) * lips
    complexion_shifts[:, :, 0] += lips_tone * 0.017
    complexion_shifts[:, :, 1] -= lips_tone * 0.011
    complexion_shifts[:, :, 2] += lips_tone * 0.008
    shaded = np.clip(shaded + complexion_shifts, 0, 1)
    chroma = (0.91, 0.895, 0.897) if kind == 'mara' else (0.91, 0.895, 0.89)
    material_color = srgb_to_linear(shaded) * factor
    material_color = material_color * (1 + (np.array(chroma) - 1) * face[..., None])
    p.pop('baseColorFactor', None)
    p['baseColorTexture']['index'] = append_image(doc, buf, f'{kind}_photo_skin_grade', linear_to_srgb(material_color), ffmpeg=ffmpeg)
    relief = (0.0032 * sculpt + 0.0042 * lines + 0.0017 * fine) * face
    dy, dx = np.gradient(relief)
    normal = np.stack((-dx * 250, dy * 250, np.ones_like(dx)), axis=-1)
    normal[:, :, :2] += (original_normal[:, :, :2] * 2 - 1) * (0.41 + 0.29 * face[..., None])
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    m['normalTexture'] = {'index': append_image(doc, buf, f'{kind}_photo_skin_normal', (normal + 1) / 2, ffmpeg=ffmpeg), 'scale': 0.64}
    midrough = 0.69 - 0.128 * face - 0.056 * nasal - 0.066 * lips + 0.06 * eyes + 0.045 * face * np.clip(fine * 7.0, -1, 1)
    rough = midrough.clip(0.45, 0.78)
    p['metallicRoughnessTexture'] = {'index': append_image(doc, buf, f'{kind}_photo_skin_roughness', np.stack((np.ones_like(rough), rough, np.zeros_like(rough)), axis=-1), ffmpeg=ffmpeg)}
    p['roughnessFactor'] = 1.0

def iris_map(kind, doc, buf, m, *, ffmpeg):
    source = read_texture(doc, buf, m['Eye']['pbrMetallicRoughness']['baseColorTexture']['index'], size=SIZE, ffmpeg=ffmpeg)
    yy, xx = np.indices((SIZE, SIZE), dtype=np.float32) / SIZE
    limbal = np.zeros_like(xx)
    central = np.zeros_like(xx)
    for cx, cy in ((0.705, 0.295), (0.295, 0.703)):
        radius = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
        limbal += gaussian((radius - 0.119) / 0.01)
        central += smooth(0.031, 0.041, radius) * smooth(0.129, 0.107, radius)
    sharpen = source - boxblur(source, 3)
    atlas = (source + 0.34 * sharpen) * 1.045
    atlas = atlas * (1 - 0.085 * limbal[..., None] + 0.03 * central[..., None])
    atlas = atlas - 0.009 * (1 - central[..., None])
    index = append_image(doc, buf, f'{kind}_eye_detail', atlas.clip(0, 1), ffmpeg=ffmpeg)
    eye, m_iris, cornea = (m[key]['pbrMetallicRoughness'] for key in ('Eye', 'Iris', 'Cornea'))
    eye['baseColorTexture']['index'] = index
    eye['roughnessFactor'] = 0.27
    m_iris['baseColorTexture']['index'] = index
    m_iris['baseColorFactor'] = [0.156, 0.086, 0.044, 1.0] if kind == 'mara' else [0.126, 0.15, 0.084, 1.0]
    m_iris['roughnessFactor'] = 0.22
    cornea['baseColorFactor'] = [0.87, 0.91, 1.0, 0.14]
    cornea['roughnessFactor'] = 0.08

def grade_portrait(kind, doc, buf, *, ffmpeg):
    materials = {m['name']: m for m in doc['materials']}
    skin_maps(kind, doc, buf, materials['Skin'], ffmpeg=ffmpeg)
    iris_map(kind, doc, buf, materials, ffmpeg=ffmpeg)
    brow = materials['Eyebrow']
    brow['alphaCutoff'] = 0.18 if kind == 'mara' else 0.22
    brow['pbrMetallicRoughness']['baseColorFactor'] = [0.063, 0.036, 0.025, 1.0] if kind == 'mara' else [0.055, 0.034, 0.023, 1.0]
    lash = materials['Eyelash']
    lash['alphaCutoff'] = 0.22
    lash['pbrMetallicRoughness']['baseColorFactor'] = [0.035, 0.025, 0.021, 1.0]
    cloth = materials['Cloth_hoodie' if kind == 'ivo' else 'Cloth_jacket']
    cloth['pbrMetallicRoughness']['baseColorFactor'] = [0.95, 0.755, 0.81, 1] if kind == 'ivo' else [0.78, 0.85, 0.9, 1]
