"""Build the derelict riverside depot as a low-draw-call prop in Blender (background mode)."""
from pathlib import Path
from math import cos, sin, pi
import random
import bpy
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
rand = random.Random(1406)
vertices, faces, kinds = [], [], []
surfaces = ["Brick", "Stone", "Metal", "Dark", "Timber", "Glass"]


def poly(points, kind):
    index = len(vertices)
    vertices.extend(points)
    faces.append(list(range(index, index+len(points))))
    kinds.append(surfaces.index(kind))


def masonry(outline, depth, kind, y=0):
    """Extrude a cut silhouette in the plane of the facade."""
    outer = [(x,y,z) for x,z in outline]
    inner = [(x,y+depth,z) for x,z in outline]
    poly(outer,kind)
    poly(inner[::-1],kind)
    for a in range(len(outer)):
        b=(a+1)%len(outer)
        poly([outer[b],outer[a],inner[a],inner[b]],kind)


def slab(x1,x2,z1,z2,y1,y2,kind):
    masonry([(x1,z1),(x2,z1),(x2,z2),(x1,z2)],y2-y1,kind,y1)


def beam(a,b,width,kind,sides=8):
    origin, end = Vector(a),Vector(b)
    direction = (end-origin).normalized()
    u=direction.cross(Vector((0,1,0)))
    if u.length < 0.1: u=direction.cross(Vector((1,0,0)))
    u.normalize()
    v=direction.cross(u).normalized()
    rings=[[tuple(point + width*(u*cos(i*2*pi/sides)+v*sin(i*2*pi/sides))) for i in range(sides)] for point in [origin,end]]
    for i in range(sides): poly([rings[0][i],rings[1][i],rings[1][(i+1)%sides],rings[0][(i+1)%sides]],kind)


def arch(left,right,bottom,spring,high):
    center=(left+right)/2
    radius=(right-left)/2
    crown=0.54
    for i in range(12):
        a=i*pi/12
        b=(i+1)*pi/12
        front=[(center+radius*cos(a),spring+crown*sin(a)),
               (center+radius*cos(b),spring+crown*sin(b))]
        masonry([*front,(front[1][0],high),(front[0][0],high)],0.37,"Brick")
        band=[(center+(radius+0.16)*cos(t),spring+(crown+0.17)*sin(t)) for t in (b,a)]
        masonry([*front,*band],0.075,"Stone",-0.065)
    slab(left-0.13,right+0.13,bottom-0.10,bottom,-0.14,0.48,"Stone")


# Street elevation with open arched bays, charred steel casements and projecting sills.
bays=7
fronts=[3,3,3,2,2,2,1]
for i in range(bays):
    x=i*2.45-8.6
    rooms=fronts[i]
    slab(x,x+2.45,0,0.65,0,0.45,"Brick")
    for floor in range(rooms):
        z=floor*2.66+0.65
        lo,hi=x+0.40,x+2.07
        slab(x,lo,z,z+2.66,0,0.43,"Brick")
        slab(hi,x+2.45,z,z+2.66,0,0.43,"Brick")
        slab(lo,hi,z,z+0.38,0,0.43,"Brick")
        arch(lo,hi,z+0.38,z+1.73,z+2.66)
        slab(x,x+2.45,z+2.55,z+2.66,-0.07,0.51,"Stone")
        if (floor+i)%4:
            beam((lo+0.82,0.15,z+0.4),(lo+0.82,0.15,z+2.11),0.025,"Metal",4)
            beam((lo,0.15,z+1.38),(hi,0.15,z+1.38),0.025,"Metal",4)
        # A few shards still sit in the lower sash, reflecting the sky.
        if (i+floor)%3==0:
            poly([(lo+0.02,0.17,z+0.41),(lo+0.77,0.17,z+0.41),(lo+0.72,0.17,z+0.70),(lo+0.45,0.17,z+0.64),(lo+0.17,0.17,z+1.22)],"Glass")
        # Slabs are fractured at the rear where the roof fell away.
        reach=rand.uniform(1.2,3.9)
        poly([(x,0.3,z),(x+2.45,0.3,z),(x+2.45,reach,z+0.015),(x+1.15,reach+0.38,z),(x,reach-0.32,z-0.03)],"Stone")
        if i in [0,2,5]:
            slab(x,x+0.18,z,z+2.59,0.4,3.6,"Dark")
    top=rooms*2.66+0.65
    peaks=[rand.randint(1,8)*0.12 for j in range(8)]
    for j,h in enumerate(peaks):
        masonry([(x+j*0.306,top),(x+(j+1)*0.306,top),(x+(j+1)*0.306,top+h),(x+j*0.306,top+h)],0.37,"Brick")
    if i in [0,3,5]:
        beam((x+0.2,2.0,top),(x+1.5,0.1,top+rand.uniform(0.6,1.35)),0.068,"Timber",4)
        beam((x+0.4,0.1,top),(x+0.48,0.13,top+0.85),0.024,"Metal",6)
slab(-8.8,-8.55,0,8.7,0,3.8,"Brick")
slab(-8.3,7.9,0,5.0,3.7,3.98,"Dark")
# Exposed gutter, downpipe, anchors and a small defunct aerial.
for x in [-5.9,3.1,6.4]:
    h = 6.15 if x<4 else 3.7
    beam((x,-0.19,0.12),(x,-0.19,h),0.065,"Metal")
    for z in [0.65,2.22,3.60]:
        slab(x-0.09,x+0.09,z,z+0.055,-0.22,0.02,"Metal")
beam((-6.3,0.9,8.3),(-6.17,0.94,10.5),0.025,"Metal")
for j in range(4):
    z=9.85+j*0.16
    beam((-6.62,0.92,z),(-5.77+j*0.07,0.94,z+0.02),0.012,"Metal")
mesh=bpy.data.meshes.new("Depot bays")
mesh.from_pydata(vertices,[],faces)
mesh.update()
obj=bpy.data.objects.new("Quayside repair depot",mesh)
bpy.context.collection.objects.link(obj)
for k in surfaces: mesh.materials.append(bpy.data.materials.new(k))
uv=mesh.uv_layers.new(name="Masonry metres")
for p,k in zip(mesh.polygons,kinds):
    p.material_index=k
    major=max(range(3),key=lambda ix:abs(p.normal[ix]))
    for li in p.loop_indices:
        v=mesh.vertices[mesh.loops[li].vertex_index].co
        uv.data[li].uv=((v.y if major==0 else v.x)*0.64,(v.y if major==2 else v.z)*0.64)
out=Path(__file__).resolve().parents[1]/"core"/"street_art"/"quayside_depot.glb"
bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB",export_animations=False,export_cameras=False,export_lights=False)
