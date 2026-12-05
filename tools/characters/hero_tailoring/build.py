"""Generate and optionally render the new Crossing outfit with Blender.

Run from any directory:
  Blender -b -t 2 -P tools/characters/hero_tailoring/build.py -- /tmp/hero-outfit --render
"""
import argparse
import math
from pathlib import Path
import sys

sys.dont_write_bytecode = True

import bpy
from mathutils import Vector

SOURCE = Path(__file__).resolve().parent
PROJECT = SOURCE.parents[2]
sys.path.insert(0, str(SOURCE))

from boots import boots
from cutting import Cut
from jacket import hood, sleeves, torso
from satchel import satchel, strap
from textile import build_materials
from trousers import trousers


def take_bind_rig(bind_path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(bind_path))
    rig = next(obj for obj in bpy.data.objects if obj.type == 'ARMATURE')
    bind = rig.matrix_world.copy()
    rig.parent = None
    rig.matrix_world = bind
    rig.animation_data_clear()
    for pose_bone in rig.pose.bones:
        pose_bone.matrix_basis.identity()
    for obj in list(bpy.data.objects):
        if obj != rig:
            bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
    return rig


def build(out,bind_path):
    rig = take_bind_rig(bind_path)
    materials = build_materials(PROJECT/'art_direction/protagonist', out,
                                 PROJECT/'world/environment_art/materials/denim_fabric_04')
    coat = Cut('Cloth_field_jacket')
    torso(coat)
    sleeves(coat)
    hood(coat)
    outfits = [coat, trousers(), boots(), satchel(), strap()]
    objects = [cut.object(rig,materials) for cut in outfits]
    for cut, obj in zip(outfits, objects):
        for p,w in zip(cut.p,cut.w):
            assert all(math.isfinite(i) for i in p), (cut.name,p)
            assert abs(sum(w.values())-1) < 1e-6, (cut.name,w)
            assert all(k in rig.data.bones for k in w), (cut.name,w)
        obj.data.calc_loop_triangles()
        print(obj.name, len(cut.p), 'verts,', len(obj.data.loop_triangles), 'triangles,',
              len(obj.vertex_groups), 'weighted bones')
    assert -0.012 < min(p.z for p in outfits[2].p) < -0.010
    bpy.ops.object.select_all(action='DESELECT')
    for obj in [rig]+objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(filepath=str(out/'outfit.glb'),export_format='GLB',
                              use_selection=True,export_animations=False,export_tangents=True)
    return rig


def review(out, closeups, requested=()):
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 19
    scene.cycles.use_denoising = True
    scene.world = bpy.data.worlds.new('Diffuse studio')
    scene.world.use_nodes = True
    scene.world.node_tree.nodes['Background'].inputs[0].default_value = (.50,.53,.57,1)
    scene.world.node_tree.nodes['Background'].inputs[1].default_value = .33

    def tracking(obj, target):
        obj.rotation_euler = (Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()

    for name, loc, energy, size, tint in [
        ('Large softbox',(-2,-3,3.5),380,3.2,(1,.90,.78)),
        ('Overhead rim',(1.5,1.8,3.2),530,2.8,(.79,.88,1)),
        ('Bounce panel',(2.8,-1,1.5),110,2.6,(.93,.96,1)),
    ]:
        data = bpy.data.lights.new(name,'AREA')
        data.energy=energy
        data.shape='DISK'
        data.size=size
        data.color=tint
        obj=bpy.data.objects.new(name,data)
        bpy.context.collection.objects.link(obj)
        obj.location=loc
        tracking(obj,(0,0,.91))

    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.013))
    plane=bpy.context.object
    matte=bpy.data.materials.new('Neutral studio sweep')
    matte.diffuse_color=(.105,.112,.12,1)
    matte.use_nodes=True
    shader=matte.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=matte.diffuse_color
    shader.inputs['Roughness'].default_value=.95
    plane.data.materials.append(matte)
    lens=bpy.data.cameras.new('Tailoring camera')
    lens.type='ORTHO'
    cam=bpy.data.objects.new('Tailoring camera',lens)
    bpy.context.collection.objects.link(cam)
    scene.camera=cam
    scene.render.image_settings.file_format='PNG'
    scene.view_settings.view_transform='AgX'
    views = [
        ('front',(0,-4,.96),(0,0,.81),1.68,760,920),
        ('threequarter',(2.67,-3.8,1.36),(0,0,.81),1.70,760,920),
        ('rear',(1.98,3.9,1.18),(0,0,.81),1.69,760,920),
    ]
    if closeups or requested:
        views += [
            ('boots',(1.45,-2.6,.73),(0,-.04,.16),.62,980,550),
            ('closure',(1.40,-3,1.49),(0,-.07,1.245),.72,980,620),
            ('satchel',(1.6,2.15,1.375),(.166,.070,.965),.57,890,670),
        ]
    for name,loc,target,scale,width,height in views:
        if requested and name not in requested:
            continue
        cam.location=loc
        tracking(cam,target)
        lens.ortho_scale=scale
        scene.render.resolution_x=width
        scene.render.resolution_y=height
        scene.render.resolution_percentage=100
        scene.render.filepath=str(out/f'{name}.png')
        bpy.ops.render.render(write_still=True)


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('output',type=Path)
    parser.add_argument('--bind',type=Path,default=PROJECT/'actors/combat_art/civilian.glb')
    parser.add_argument('--render',action='store_true')
    parser.add_argument('--closeups',action='store_true')
    parser.add_argument('--view',action='append',choices=('front','threequarter','rear','boots','closure','satchel'))
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    args.output.mkdir(parents=True,exist_ok=True)
    build(args.output,args.bind)
    if args.render or args.view:
        review(args.output,args.closeups,args.view)
