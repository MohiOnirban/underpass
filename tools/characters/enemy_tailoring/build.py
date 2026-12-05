"""Author both enemy wardrobes while retaining the original armature per role."""
import argparse
import math
from pathlib import Path
import sys

sys.dont_write_bytecode = True
import bpy
from mathutils import Vector

SOURCE=Path(__file__).resolve().parent
PROJECT=SOURCE.parents[2]
sys.path.insert(0,str(SOURCE.parent/'hero_tailoring'))
sys.path.insert(0,str(SOURCE))

from cutting import Cut
from fit import Fitter
from materials import wardrobe
from patterns import arms, footwear, kit, slacks, tracks


def bind(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    rig,=[obj for obj in bpy.data.objects if obj.type=='ARMATURE']
    bind_world=rig.matrix_world.copy()
    rig.parent=None
    rig.matrix_world=bind_world
    rig.animation_data_clear()
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()
    for obj in list(bpy.data.objects):
        if obj!=rig:
            bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.orphans_purge(do_local_ids=True,do_linked_ids=True,do_recursive=True)
    return rig


def coalesce(cut):
    equivalent={'Stitch':'Seam','Fuzz':'Seam','Brass':'Hardware','Edge':'Knit','Outsole':'Sole'}
    names=[]
    mapping=[]
    for name in cut.mats:
        key=equivalent.get(name,name)
        if key not in names:
            names.append(key)
        mapping.append(names.index(key))
    cut.mats=names
    cut.slots=[mapping[item] for item in cut.slots]


def merge(cuts):
    whole=Cut('Cloth_field_kit')
    for cut in cuts:
        offset=len(whole.p)
        target_slots=[]
        for name in cut.mats:
            if name not in whole.mats:
                whole.mats.append(name)
            target_slots.append(whole.mats.index(name))
        whole.p.extend(cut.p)
        whole.uv.extend(cut.uv)
        whole.w.extend(cut.w)
        whole.f.extend(tuple(index+offset for index in face) for face in cut.f)
        whole.slots.extend(target_slots[index] for index in cut.slots)
    return whole


def create(role,reference,output):
    heavy = role=='heavy'
    rig=bind(reference)
    fitter=Fitter(rig,heavy)
    materials=wardrobe(PROJECT/'art_direction/enemies',
                      PROJECT/'world/environment_art/materials/denim_fabric_04',
                      output/f'{role}-pbr',heavy)
    torso=Cut('Cloth_outerwear')
    tracks(torso,heavy)
    kit(torso,heavy)
    parts=[(torso,fitter.torso),(arms(heavy),fitter.arms),(slacks(heavy),fitter.legs),
           (footwear(heavy),fitter.boots)]
    for cut,transform in parts:
        cut.p=[transform(point) for point in cut.p]
        coalesce(cut)
    objects=[]
    for cut in [merge([item[0] for item in parts[:-1]]),parts[-1][0]]:
        assert all(all(math.isfinite(c) for c in p) for p in cut.p)
        for weights in cut.w:
            assert abs(sum(weights.values())-1)<1e-5
            assert all(b in rig.data.bones for b in weights)
        if cut.name=='Cloth_boots':
            assert -.012 < min(p.z for p in cut.p) < -.009
        obj=cut.object(rig,materials)
        obj.data.calc_loop_triangles()
        objects.append(obj)
        print(role,obj.name,len(obj.data.loop_triangles),'triangles',len(obj.data.materials),'surfaces')
    bpy.ops.object.select_all(action='DESELECT')
    for obj in [rig]+objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.export_scene.gltf(filepath=str(output/f'{role}.glb'),export_format='GLB',
                              export_animations=False,use_selection=True,export_tangents=True)


def render(role,output):
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.cycles.samples=12
    scene.cycles.use_denoising=True
    scene.world=bpy.data.worlds.new('Workshop')
    scene.world.color=(.23,.24,.27)
    scene.view_settings.view_transform='AgX'

    def aim(obj,point):
        obj.rotation_euler=(Vector(point)-obj.location).to_track_quat('-Z','Y').to_euler()

    for loc,energy,size,tint in [
        ((1.1,-3.3,3.9),420,3.6,(1,.92,.81)),
        ((-3.2,-.1,2.3),178,3.4,(.84,.91,1)),
        ((1.9,2.8,2.7),390,2.7,(.90,.93,1)),
    ]:
        data=bpy.data.lights.new('Area','AREA')
        data.energy=energy
        data.size=size
        data.color=tint
        light=bpy.data.objects.new('Area',data)
        bpy.context.collection.objects.link(light)
        light.location=loc
        aim(light,(0,0,.94))
    cam_data=bpy.data.cameras.new('Camera')
    cam_data.type='ORTHO'
    cam_data.ortho_scale=1.75 if role=='standard' else 1.89
    cam=bpy.data.objects.new('Camera',cam_data)
    bpy.context.collection.objects.link(cam)
    scene.camera=cam
    scene.render.resolution_x=700
    scene.render.resolution_y=810
    scene.render.resolution_percentage=100
    views=[('quarter',(1.49,-4.30,1.35)),('rear',(1.85,4,1.38))]
    for name,loc in views:
        cam.location=loc
        aim(cam,(0,0,.825 if role=='standard' else .880))
        scene.render.filepath=str(output/f'{role}-{name}.png')
        bpy.ops.render.render(write_still=True)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output',type=Path)
    parser.add_argument('--standard',type=Path)
    parser.add_argument('--heavy',type=Path)
    parser.add_argument('--render',action='store_true')
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    args.output.mkdir(parents=True,exist_ok=True)
    roles=[(role,path) for role,path in (('standard',args.standard),('heavy',args.heavy)) if path]
    for role,path in roles:
        create(role,path,args.output)
    if args.render:
        for role,path in roles:
            bpy.ops.wm.read_factory_settings(use_empty=True)
            bpy.ops.import_scene.gltf(filepath=str(args.output/f'{role}.glb'))
            render(role,args.output)
