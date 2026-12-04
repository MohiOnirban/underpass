"""Extract the equipment's shared PNGs and keep each mesh in a binary glTF."""

import json
import struct


IMAGE_NAMES = {
    'Hand albedo': 'hand_albedo.png',
    'Skin pores': 'skin_normal.png',
    'Twill • worn bias weave': 'sleeve_albedo.png',
    'Cuff • wool ribs': 'cuff_albedo.png',
    'Black stipple': 'rubber_albedo.png',
    'Enamel • abrasion': 'enamel_albedo.png',
    'Machined steel • streaks': 'steel_albedo.png',
    'Oxide • abrasion': 'oxide_albedo.png',
    'Parkerized iron • wear': 'sidearm_albedo.png',
}


def aligned(data, padding):
    return data + padding * (-len(data) % 4)


def read_glb(path):
    data = path.read_bytes()
    magic, version, length, json_size, json_tag = struct.unpack_from('<4sIII4s', data)
    json_end = 20 + json_size
    bin_size, bin_tag = struct.unpack_from('<I4s', data, json_end)
    if (magic, version, length, json_tag, bin_tag) != (b'glTF', 2, len(data), b'JSON', b'BIN\0'):
        raise ValueError(f'Expected a Blender-exported GLB with a single binary buffer: {path}')
    if json_end + 8 + bin_size != length:
        raise ValueError(f'Incorrect binary chunk length: {path}')
    return json.loads(data[20:json_end]), data[json_end + 8:]


def write_glb(path, scene, binary):
    metadata = aligned(json.dumps(scene, separators=(',', ':'), ensure_ascii=False).encode(), b' ')
    with path.open('wb') as output:
        output.write(struct.pack('<4sII', b'glTF', 2, 28 + len(metadata) + len(binary)))
        output.write(struct.pack('<I4s', len(metadata), b'JSON'))
        output.write(metadata)
        output.write(struct.pack('<I4s', len(binary), b'BIN\0'))
        output.write(binary)


def split_embedded_pngs(source_dir, destination_dir):
    """Reuse the same URI when two scenes export an identical named image."""
    (destination_dir / 'textures').mkdir()
    written = {}
    for model in sorted(source_dir.glob('*.glb')):
        scene, binary = read_glb(model)
        if len(scene['buffers']) != 1:
            raise ValueError(f'Expected one binary buffer: {model}')

        image_views = set()
        for image in scene['images']:
            index = image.pop('bufferView')
            image_views.add(index)
            view = scene['bufferViews'][index]
            start = view.get('byteOffset', 0)
            png = binary[start:start + view['byteLength']]
            uri = 'textures/' + IMAGE_NAMES[image['name']]
            if uri in written:
                if written[uri] != png:
                    raise ValueError(f'Different images share the texture name {uri}')
            else:
                (destination_dir / uri).write_bytes(png)
                written[uri] = png
            image['uri'] = uri

        # Rebuild the offsets for the mesh buffer after discarding image contents.
        geometry = bytearray()
        geometry_views = []
        new_indices = {}
        for index, view in enumerate(scene['bufferViews']):
            if index in image_views:
                continue
            start = view.get('byteOffset', 0)
            view['byteOffset'] = len(geometry)
            geometry += aligned(binary[start:start + view['byteLength']], b'\0')
            new_indices[index] = len(geometry_views)
            geometry_views.append(view)
        for accessor in scene['accessors']:
            accessor['bufferView'] = new_indices[accessor['bufferView']]
        scene['bufferViews'] = geometry_views
        scene['buffers'][0]['byteLength'] = len(geometry)
        write_glb(destination_dir / model.name, scene, geometry)
