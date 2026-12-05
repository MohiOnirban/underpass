"""Fit the Vitruvian topology, expression targets and original groom to the combat rig."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import random
import subprocess
import sys

import bpy
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from groom import build_hair, cast_skin, material as hair_material, mesh_object


def ease(a, b, x):
    t = max(0.0, min(1.0, (x-a)/(b-a)))
    return t*t*(3-2*t)


def gaussian(v, center, width):
    return math.exp(-((v-center)/width)**2)


def fit(point):
    """Model proportions edited by face region, then placed in the game rest space."""
    x, y, z = point
    center = abs(x)
    face = 1-ease(-.045, -.008, y)
    jaw = gaussian(z, 1.568, .032)
    chin = gaussian(z, 1.527, .024)*face
    temple = gaussian(z, 1.666, .043)
    ear = ease(.070,.095,center)*gaussian(z,1.629,.026)
    jaw_corner = gaussian(z,1.551,.027)*gaussian(center,.048,.027)*face
    jaw_angle = gaussian(z,1.555,.024)*gaussian(center,.054,.023)*gaussian(y,-.014,.033)
    cheek_width = gaussian(z,1.611,.023)*gaussian(center,.059,.024)*face
    mouth_corner = gaussian(z,1.563,.014)*gaussian(center,.024,.018)*face
    x *= 1.01 + .09*jaw + .30*chin + .11*jaw_corner + .105*jaw_angle + .026*cheek_width
    x *= 1-.026*temple-.071*ear
    x *= 1+.081*mouth_corner
    x *= .83 + .17*ease(1.486,1.555,z)
    x += .0025*face*gaussian(z,1.615,.059)
    y -= .075 - .016*(1-ease(1.49,1.565,z))
    # The nose has a straighter, stronger bridge. Give the lower face and
    # cheekbone a squarer silhouette and keep the orbit naturally recessed.
    bridge = gaussian(center,.001,.012)*gaussian(z,1.614,.026)*face
    y -= .0088*bridge
    y += .0032*gaussian(center,.008,.010)*gaussian(z,1.596,.010)*face
    y -= .0058*gaussian(center,.051,.020)*gaussian(z,1.610,.014)*face
    y -= .0044*gaussian(center,.032,.030)*gaussian(z,1.649,.011)*face
    # Pull in the soft tissue below the cheek and ease the resting lip
    # projection. Preserve the cheekbone and the projection of the chin.
    y += .0051*gaussian(center,.049,.024)*gaussian(z,1.577,.020)*face
    y += .0035*gaussian(center,.013,.017)*gaussian(z,1.559,.010)*face
    y -= .0038*chin + .0026*chin*gaussian(center,.018,.019)
    y -= .0024*jaw_corner
    y += .0033*gaussian(center,.027,.014)*gaussian(z,1.584,.011)*face
    z += .0285*ease(1.479,1.568,z) - .0135*(1-ease(1.482,1.548,z))
    z += .0032*gaussian(center,.051,.016)*gaussian(z,1.613,.026)*face
    z += .015*chin + .0024*chin*gaussian(center,.010,.016) - .0015*jaw_corner
    z -= .0033*jaw_angle + .17*(z-1.625)*ear
    z -= .0018*gaussian(center,.02,.020)*gaussian(z,1.648,.012)*face
    return Vector((x,y,z))


def load_mesh(path):
    previous = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    return [ob for ob in bpy.data.objects if ob not in previous]


def head_facs(head):
    keys = head.data.shape_keys.key_blocks
    deltas = {
        "mouth_open": (("Jaw_Lower", .36), ("Mouth_Large_Opened", .50)),
        "mouth_press": (("p_b_m_21", .52),),
        "brow_tense": (("Eyebrows_Frown_Left", .72), ("Eyebrows_Frown_Right", .72)),
        "blink_left": (("Eyes_Closed_Max", 1.0),),
        "blink_right": (("Eyes_Closed_Max", 1.0),),
    }
    basis = [point.co.copy() for point in keys[0].data]
    squint = [
        (key.co-co)*(.56*gaussian(co.z,1.637,.016)*gaussian(abs(co.x),.034,.025))
        for co,key in zip(basis,keys["Eyes_Squint"].data)
    ]
    keys[0].name = "Basis"
    for index, co in enumerate(basis):
        fitted = fit(co + squint[index])
        keys[0].data[index].co = fitted
        head.data.vertices[index].co = fitted
    source = [key for key in keys if key.name != "Basis"]
    for name, sources in deltas.items():
        combined = head.shape_key_add(name=name, from_mix=False)
        for index, co in enumerate(basis):
            target = co + squint[index]
            for key, weight in sources:
                if name == "blink_left":
                    weight *= 1-ease(-.010,.010,co.x)
                elif name == "blink_right":
                    weight *= ease(-.010,.010,co.x)
                if name.startswith("blink_"):
                    target -= squint[index]*weight
                target += (keys[key].data[index].co-co)*weight
            combined.data[index].co = fit(target)
    for key in reversed(source):
        head.shape_key_remove(key)
    for key in head.data.shape_keys.key_blocks:
        key.value = 0.0


def set_texture(mat, path, input_name, *, non_color=False, normal_strength=1.0):
    nodes = mat.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(str(path), check_existing=True)
    if non_color:
        tex.image.colorspace_settings.name = "Non-Color"
    if input_name == "Normal":
        normal = nodes.new("ShaderNodeNormalMap")
        normal.inputs["Strength"].default_value = normal_strength
        mat.node_tree.links.new(tex.outputs["Color"],normal.inputs["Color"])
        mat.node_tree.links.new(normal.outputs["Normal"],shader.inputs["Normal"])
    else:
        mat.node_tree.links.new(tex.outputs["Color"],shader.inputs[input_name])


def look_shapes(eye, center, side):
    base = eye.shape_key_add(name="Basis",from_mix=False)
    for name,axis,angle in (("look_left","Z",.21),("look_right","Z",-.21),
                            ("look_up","X",-.16),("look_down","X",.16)):
        shape = eye.shape_key_add(name=name,from_mix=False)
        shape.value = 0.0
        rotation = Matrix.Rotation(angle,3,axis)
        for i,point in enumerate(base.data):
            shape.data[i].co = center + rotation@(point.co-center)
    # A tiny backward motion keeps the curved iris and pupil behind the
    # closed eyelid. The shared blink value closes and retracts together.
    blink = eye.shape_key_add(name=f"blink_{side}",from_mix=False)
    blink.value = 0.0
    retreat = Vector((0,.0054,0))
    for i,point in enumerate(base.data):
        blink.data[i].co = point.co + retreat


def gaze_eye(eye, maps, shared_materials):
    """Keep the textured sclera and iris and fit the pupillary disk to their opening."""
    import bmesh
    center = eye.matrix_world.translation.copy()
    transform = eye.matrix_world.copy()
    mesh = bmesh.new()
    mesh.from_mesh(eye.data)
    bmesh.ops.delete(mesh, geom=[face for face in mesh.faces if face.material_index == 3],
                     context="FACES")
    mesh.to_mesh(eye.data)
    mesh.free()
    eye.matrix_world = Matrix.Identity(4)
    iris = {i for poly in eye.data.polygons if poly.material_index == 1 for i in poly.vertices}
    pupil = {i for poly in eye.data.polygons if poly.material_index == 2 for i in poly.vertices}
    for v in eye.data.vertices:
        co = v.co.copy()
        if v.index in iris:
            co.y -= .00498
        if v.index in pupil:
            co.x *= .378
            co.z *= .378
            co.y -= .00560
        v.co = fit(transform@co)
    eye.data.materials.pop(index=3)
    for index, (name, file, roughness) in enumerate(
        (("Civilian sclera", maps[0], .38), ("Civilian umber iris", maps[1], .42),
         ("Civilian pupil", None, .33))
    ):
        if name in shared_materials:
            eye.data.materials[index] = shared_materials[name]
            continue
        material = eye.data.materials[index]
        material.name = name
        for node in list(material.node_tree.nodes):
            if node.type not in {"BSDF_PRINCIPLED","OUTPUT_MATERIAL"}:
                material.node_tree.nodes.remove(node)
        shader = material.node_tree.nodes.get("Principled BSDF")
        if file:
            set_texture(material,file,"Base Color")
        else:
            shader.inputs["Base Color"].default_value = (.0015,.0011,.0009,1)
        shader.inputs["Roughness"].default_value = roughness
        shader.inputs["Metallic"].default_value = 0
        shader.inputs["Specular IOR Level"].default_value = .23 if index==0 else .09
        shared_materials[name] = material
    side = "left" if center.x < 0 else "right"
    look_shapes(eye,fit(center),side)
    eye.name = f"Civilian {side} eye"
    return eye


def material_face(head, diffuse, normal, mouth):
    skin, cavity = head.data.materials
    for mat in (skin,cavity):
        for node in list(mat.node_tree.nodes):
            if node.type not in {"BSDF_PRINCIPLED","OUTPUT_MATERIAL"}:
                mat.node_tree.nodes.remove(node)
    skin.name = "Civilian weathered complexion"
    cavity.name = "Civilian inner mouth and teeth"
    for mat, path, gloss in ((skin,diffuse,.59),(cavity,mouth,.65)):
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Roughness"].default_value = gloss
        shader.inputs["Metallic"].default_value = 0.0
        shader.inputs["Specular IOR Level"].default_value = .33
        set_texture(mat,path,"Base Color")
    set_texture(skin,normal,"Normal",non_color=True,normal_strength=.60)


def read_rgb(path, size):
    import numpy as np
    data = subprocess.check_output(["ffmpeg","-v","error","-i",str(path),"-vf",f"scale={size}:{size}:flags=lanczos",
                                    "-frames:v","1","-f","rawvideo","-pix_fmt","rgb24","-"])
    return np.frombuffer(data, np.uint8).reshape(size,size,3).astype(np.float32) / 255


def save_jpg(rgb, path):
    import numpy as np
    size = rgb.shape[0]
    cmd = ["ffmpeg","-y","-v","error","-f","rawvideo","-pix_fmt","rgb24","-s",f"{size}x{size}",
           "-i","-","-frames:v","1","-q:v","2",str(path)]
    subprocess.run(cmd,input=np.clip(rgb*255+.5,0,255).astype(np.uint8).tobytes(),check=True)
    return path


def eye_maps(vendor, output):
    sclera = read_rgb(vendor/"vit_sclera.png", 768)
    iris = read_rgb(vendor/"vit_iris.png", 768)
    return (save_jpg(sclera*[.89,.86,.85], output/"civilian_sclera.jpg"),
            save_jpg(iris*[.43,.43,.48], output/"civilian_iris.jpg"))


def portrait_maps(vendor, output, head, reference):
    """Grade diffuse color and add fine, irregular stubble to the source UV layout."""
    import numpy as np
    from portrait import project_reference

    size = 2048
    rgb = read_rgb(vendor/"vit_face_bc.png", size)
    yy, xx = np.ogrid[:size,:size]
    u, v = xx/(size-1), yy/(size-1)
    a = np.abs(u-.5)
    rng = np.random.default_rng(22018)
    diffuse = rgb * np.array([.83,.78,.716],dtype=np.float32)
    # Ground-in beard shadow runs below cheekbones, over upper lip and around
    # the chin. Dark tapered dots bias down and outward from the mouth.
    jawline = .666 - .52*a
    beard = .80*np.exp(-((v-jawline)/(.042+.26*a))**2)*np.exp(-((a-.157)/.11)**2)
    goatee = .81*np.exp(-((v-.647)/.039)**2)*np.exp(-(a/.073)**2)
    mustache = .85*np.exp(-((v-(.531+.27*a))/.016)**2)*np.exp(-((a-.045)/.036)**2)
    sideburn = .59*np.exp(-((v-.459)/.12)**2)*np.exp(-((a-.25)/.034)**2)
    shadow = np.minimum(1,beard+goatee+mustache+sideburn)
    hair = rng.uniform(0,1,(size,size)).astype(np.float32)
    roots = np.clip((hair-.956)*21.5,0,1)
    stubble = np.maximum(roots*.78, np.roll(roots,1,axis=0)*.58)
    stubble = np.maximum(stubble,np.roll(roots,(2,1),axis=(0,1))*.38)
    diffuse *= (1-(.15+.62*stubble)*shadow)[...,None]
    diffuse += (rng.uniform(-.009,.009,(size,size)).astype(np.float32)*(.35+shadow))[...,None]
    lifted_neck = np.clip((v-.752)*4,0,1)
    diffuse = diffuse*(1-lifted_neck[...,None]*.09)+lifted_neck[...,None]*np.array([.036,.027,.020])
    diffuse = project_reference(diffuse,head,reference)
    jpg = save_jpg(diffuse,output/"civilian_complexion.jpg")
    normal = output/"civilian_pores.png"
    subprocess.run(["ffmpeg","-y","-v","error","-i",str(vendor/"vit_face_n.png"),
                    "-vf",f"scale={size}:{size}:flags=lanczos","-frames:v","1",str(normal)],check=True)
    mouth = output/"civilian_mouth.jpg"
    subprocess.run(["ffmpeg","-y","-v","error","-i",str(vendor/"vit_mouth.png"),
                    "-vf","scale=768:768:flags=lanczos","-frames:v","1","-q:v","3",str(mouth)],check=True)
    return jpg,normal,mouth


def eyebrows(head):
    tree = cast_skin(head)
    rng = random.Random(750)
    positions, faces, uvs = [], [], []
    for side in (-1,1):
        for _ in range(720):
            t = rng.uniform(.025,.98)
            root_x = .015+.045*t
            root_z = 1.669 + .0044*math.sin((t+.03)*math.pi) - .0024*t*t
            root_z += max(-2.0, min(2.0,rng.gauss(0,1)))*(.0022-.0010*t)
            length = rng.uniform(.0016,.0046)*(1-.34*t)
            start = len(positions)
            for k in range(4):
                d = k/3
                x = root_x+length*(.13*d+.71*d*d)
                z = root_z+length*((1.0-t)*d-.43*d*d)
                hit,n,_,_ = tree.ray_cast(Vector((side*x,-.27,z)),Vector((0,1,0)))
                if hit is None:
                    hit = Vector((side*x,-.125,z))
                    n = Vector((0,-1,0))
                position = hit+n*(.00055+.00024*math.sin(d*math.pi))
                width = .00025*(1-.77*d)
                for u,dx in ((0,-width),(1,width)):
                    positions.append(position+Vector((dx,0,0)))
                    uvs.append((u,d))
            for k in range(3):
                i = start+k*2
                faces.append((i,i+1,i+3,i+2))
    mat = hair_material(base_color=(.009,.0059,.0043,1.0))
    mat.name = "Civilian dark eyebrows"
    mat.use_backface_culling = False
    brow = mesh_object("Civilian shaped brows",positions,faces,mat,uvs)
    base = brow.shape_key_add(name="Basis",from_mix=False)
    shape = brow.shape_key_add(name="brow_tense",from_mix=False)
    shape.value = 0.0
    for i, point in enumerate(base.data):
        x,y,z = point.co
        magnitude = 1-ease(.025,.060,abs(x))
        shape.data[i].co = (x-math.copysign(.0020*magnitude,x),y-.0008*magnitude,z-.0032*magnitude)
    return brow


def skin_to_rig(obj, rig, neck=False):
    obj.parent = rig
    obj.matrix_parent_inverse = Matrix.Identity(4)
    obj.matrix_basis = rig.matrix_world.inverted()
    armature = obj.modifiers.new("Combat skeleton", "ARMATURE")
    armature.object = rig
    head = obj.vertex_groups.new(name="head")
    if neck:
        neck_group = obj.vertex_groups.new(name="neck_01")
        for v in obj.data.vertices:
            amount = ease(1.516,1.607,v.co.z)
            head.add([v.index], max(.0001,amount), "REPLACE")
            neck_group.add([v.index], max(.0001,1-amount), "REPLACE")
    else:
        head.add(list(range(len(obj.data.vertices))), 1, "REPLACE")


def render(output, head, expression, eyes, daylight=False):
    def aim(obj, target):
        obj.rotation_euler = (Vector(target)-obj.location).to_track_quat("-Z","Y").to_euler()

    if not expression:
        scene = bpy.context.scene
        scene.render.engine = "CYCLES"
        scene.cycles.samples = 17
        scene.cycles.use_denoising = True
        scene.render.resolution_x = 820
        scene.render.resolution_y = 820
        scene.render.resolution_percentage = 100
        scene.world = bpy.data.worlds.new("Neutral review studio")
        scene.world.use_nodes = True
        scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (
            (.23,.27,.32,1) if daylight else (.13,.15,.18,1)
        )
        scene.view_settings.view_transform = "AgX"
        light_specs = [
            ((-.34,-.51,1.97), 21,.38,(1.0,.93,.86)),
            (( .31,-.34,1.68), 11,.33,(.79,.88,1.0)),
            (( .14, .36,1.91), 12,.39,(1.0,.91,.81)),
        ]
        if daylight:
            light_specs = [
                ((-.37,-.46,2.12),23,.52,(1.0,.94,.87)),
                (( .38,-.25,1.88),12,.61,(.80,.88,1.0)),
                (( .08, .41,2.10),15,.60,(.92,.96,1.0)),
            ]
        for location, power, size, color in light_specs:
            bpy.ops.object.light_add(type="AREA",location=location)
            light = bpy.context.object
            light.data.energy = power
            light.data.shape = "DISK"
            light.data.size = size
            light.data.color = color
            aim(light,(0,-.035,1.654))
        bpy.ops.object.camera_add()
        camera = bpy.context.object
        camera.name = "Character close-up"
        scene.camera = camera
        camera.data.type = "ORTHO"
        camera.data.ortho_scale = .383
    else:
        scene = bpy.context.scene
        camera = scene.camera
    views = [
        ("front", (0,-1.04,1.647)),
        ("three-quarter", (.48,-.83,1.676)),
        ("profile", (1.0,-.027,1.657)),
        ("rear", (.11,.93,1.656)),
    ]
    if expression:
        camera.location = views[1][1]
        aim(camera,(0,-.052,1.639))
        for label, candidates in expression.items():
            targets = [head, *eyes, bpy.data.objects["Civilian shaped brows"]]
            for obj in targets:
                for key in obj.data.shape_keys.key_blocks:
                    key.value = candidates.get(key.name,0)
            path = output/f"head-{label}.png"
            scene.render.filepath = str(path)
            bpy.ops.render.render(write_still=True)
        return
    for name, location in views:
        camera.location = location
        aim(camera,(0,-.052,1.639))
        scene.render.filepath = str(output/f"head-{name}.png")
        bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source",required=True,type=Path)
    parser.add_argument("--rig",required=True,type=Path)
    parser.add_argument("--output",required=True,type=Path)
    parser.add_argument("--reference",required=True,type=Path)
    parser.add_argument("--render",action="store_true")
    parser.add_argument("--daylight",action="store_true",help="Use a broad daylight-style key in the review renders")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    vendor = args.source.resolve()
    output = args.output.resolve()
    output.mkdir(parents=True,exist_ok=True)
    for file, digest in json.loads((HERE/"inputs.json").read_text()).items():
        path = vendor/file
        with path.open("rb") as handle:
            actual = hashlib.file_digest(handle,"sha256").hexdigest()
        if actual != digest:
            raise ValueError(f"Unexpected source file digest for {file}: {actual}")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    reference = load_mesh(args.rig.resolve())
    rig, = [ob for ob in reference if ob.type == "ARMATURE"]
    for ob in reference:
        if ob != rig:
            bpy.data.objects.remove(ob,do_unlink=True)
    rig.animation_data_clear()
    bpy.context.view_layer.update()
    actor = load_mesh(vendor/"vitruvian_head.glb")
    head = next(obj for obj in actor if obj.name == "cm_vitruvian")
    eye_textures = eye_maps(vendor, output)
    eye_materials = {}
    eyes = [gaze_eye(eye,eye_textures,eye_materials)
            for eye in sorted(actor,key=lambda obj:obj.name) if eye.name.endswith("_eyeball")]
    for obj in actor:
        if obj not in [head,*eyes]:
            bpy.data.objects.remove(obj,do_unlink=True)
    head.name = "Civilian head and neck"
    head_facs(head)
    brows = eyebrows(head)
    groom = build_hair(head, Vector((.001,-.048,1.676)), args.reference, output)
    for obj in (head,*eyes,brows,*groom):
        skin_to_rig(obj,rig,neck=(obj==head))
    bpy.context.view_layer.update()
    material_face(head,*portrait_maps(vendor,output,head,args.reference))

    bpy.ops.export_scene.gltf(filepath=str(output/"hero_head.glb"),export_format="GLB",
        export_animations=False, export_yup=True, export_morph=True,
        export_tangents=True, export_all_vertex_colors=True, export_attributes=False,
        export_image_format="AUTO", export_apply=False, export_optimize_animation_size=False)
    if args.render:
        render(output,head,None,eyes,args.daylight)
        render(output,head,{"blink":{"blink_left":1,"blink_right":1},
                            "alert":{"brow_tense":.90,"mouth_open":.60,"look_right":.57}},eyes)


if __name__ == "__main__":
    main()
