"""Build the new opponent heads for the two existing crossing binds."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import subprocess
import sys

import bpy
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
HERO_TOOLS = HERE.parent/"hero_head"
sys.path[:0] = [str(HERE),str(HERO_TOOLS)]
from build_head import gaze_eye, gaussian, head_facs, load_mesh, material_face, read_rgb, save_jpg, skin_to_rig
from portrait import read_crop, registration, sample, smooth, uv_surface, view_coordinates
from enemy_hair import eyebrows, standard_crop, heavy_beard


PROFILES = {
    "standard": {
        "height": .008,
        "sheet": "01_Enemy_Face_Hair_Expressions.webp",
        "crop": "296:415:257:0",
        "size": (592,830),
        "marks": (
            ((234,319),(83,223)),((385,300),(271,204)),((524,316),(455,216)),
            ((250,375),(106,326)),((309,363),(172,314)),((343,372),(240,339)),
            ((411,367),(305,331)),((451,358),(375,310)),((503,367),(445,329)),
            ((279,398),(124,357)),((310,395),(174,355)),((335,398),(226,364)),
            ((427,393),(329,360)),((455,391),(374,354)),((481,394),(422,357)),
            ((382,421),(272,402)),((352,485),(220,491)),((414,482),(320,490)),
            ((386,492),(274,506)),((320,544),(189,570)),((386,543),(268,575)),
            ((453,541),(344,571)),((385,563),(269,603)),((229,483),(77,471)),
            ((526,479),(463,470)),((245,566),(102,569)),((514,565),(435,564)),
            ((267,612),(123,654)),((494,609),(416,651)),((388,671),(271,731)),
            ((387,702),(275,771)),
        ),
    },
    "heavy": {
        "height": .129,
        "sheet": "05_Standard_Veteran_Heavy_Comparison.webp",
        "crop": "142:140:462:389",
        "size": (568,560),
        "marks": (
            ((232,275),(115,110)),((389,250),(292,81)),((546,275),(454,118)),
            ((247,376),(157,169)),((305,358),(230,150)),((350,366),(274,169)),
            ((414,362),(340,171)),((464,351),(388,162)),((528,368),(449,182)),
            ((273,400),(188,199)),((314,398),(233,195)),((339,399),(264,201)),
            ((430,394),(354,193)),((462,392),(385,199)),((492,396),(434,209)),
            ((389,421),(313,214)),((350,475),(267,266)),((416,476),(359,274)),
            ((387,497),(318,280)),((316,546),(249,346)),((389,545),(320,339)),
            ((461,544),(390,349)),((388,566),(319,363)),((226,483),(137,277)),
            ((551,484),(453,305)),((233,579),(138,390)),((542,581),(451,423)),
            ((265,626),(178,452)),((513,619),(433,464)),((395,683),(309,523)),
            ((392,713),(312,540)),
        ),
    },
}


def sculpt(co, role, z_offset):
    """Shape the brow, cheek, mandible and bridge independently of the bind height."""
    x,y,z = co
    ax = abs(x-.002)
    front = 1-smooth(-.115,-.035,y)
    brow = gaussian(ax,.041,.038)*gaussian(z,1.676,.016)*front
    jaw = gaussian(z,1.568,.040)*gaussian(ax,.055,.038)
    cheek = gaussian(ax,.046,.025)*gaussian(z,1.611,.037)*front
    nose = gaussian(ax,.013,.017)*gaussian(z,1.610,.028)*front
    if role=="standard":
        x = x*(.983+.041*jaw-.030*gaussian(z,1.692,.047))
        x *= 1-.165*gaussian(z,1.582,.039)*gaussian(ax,.058,.028)*front
        y -= .0030*brow + .0030*nose
        y += .0048*gaussian(ax,.057,.024)*gaussian(z,1.585,.023)*front
        y += .0034*gaussian(ax,.055,.028)*gaussian(z,1.568,.024)*front
        z += .0027*cheek -.0035*brow
        z -= .0024*gaussian(z,1.616,.019)*nose
    else:
        x *= 1.094 + .112*jaw + .075*cheek + .132*nose
        y += .0063*nose
        y -= .0090*brow + .0030*cheek
        y -= .0060*gaussian(ax,.031,.037)*gaussian(z,1.548,.026)*front
        z -= .0050*brow + .0060*jaw
        z = 1.658 + .975*(z-1.658)
    return Vector((x,y,z+z_offset))


def deform_mesh(obj, role, offset):
    for vert in obj.data.vertices:
        vert.co = sculpt(vert.co,role,offset)
    if obj.data.shape_keys:
        for key in obj.data.shape_keys.key_blocks:
            for vert in key.data:
                vert.co = sculpt(vert.co,role,offset)


def paint_face(head, vendor, reference, output, role, profile):
    import numpy as np

    size = 1024
    original = read_rgb(vendor/"vit_face_bc.png", size)
    diffuse = original*np.array([.79,.72,.668] if role=="standard" else [.72,.66,.61])
    yy,xx = np.ogrid[:size,:size]
    y,x = yy/(size-1),xx/(size-1)
    center = np.abs(x-.5)
    beard = .58*np.exp(-((y-(.67-.50*center))/.059)**2)*np.exp(-((center-.13)/.12)**2)
    beard += .70*np.exp(-((y-.646)/.046)**2)*np.exp(-(center/.077)**2)
    beard += .55*np.exp(-((y-(.531+.25*center))/.020)**2)*np.exp(-((center-.043)/.038)**2)
    rng = np.random.default_rng(6305 if role=="standard" else 8117)
    roots = np.clip((rng.random((size,size))-.855)*6.8,0,1)
    diffuse *= (1-(.22+.58*roots)*np.minimum(1,beard))[...,None]
    covered,points,normals = uv_surface(head,size)
    points[:,2] -= profile["height"]
    px,py = view_coordinates(points,(0,-1.04,1.647))
    mapping = registration(profile["marks"])
    warped = sample(mapping,px*256/820,py*256/820)
    photo = read_crop(reference,profile["crop"],profile["size"])
    softened = read_crop(reference,profile["crop"],profile["size"],blur=13)
    direct = sample(photo,warped[:,0],warped[:,1])
    local = sample(softened,warped[:,0],warped[:,1])
    base = diffuse[covered]
    if role=="heavy":
        mustache = .53*np.exp(-((y-(.535+.30*center))/.018)**2)*np.exp(-((center-.040)/.042)**2)
        diffuse *= (1-mustache[...,None])
        base = diffuse[covered]
        relit = (local*[1.20,1.19,1.21])*.24 + .76*base + .52*(direct-local)
    else:
        relit = (local*[1.23,1.22,1.24])*.35 + .65*base + .72*(direct-local)
    mask = smooth(207,278,px)*smooth(-558,-490,-px)*smooth(262,340,py)*smooth(-698,-654,-py)
    for ex,ey,ew,eh in ((309,396,35,15),(454,392,35,15)):
        distance = ((px-ex)/ew)**2+((py-ey)/eh)**2
        mask *= .09+.91*smooth(.78,2.15,distance)
    # Keep the source eyes, nostrils and lip crease registered to the
    # physical mesh. A photographed mouth line would otherwise be doubled.
    lip = ((px-385)/97)**4+((py-549)/55)**4
    nose = ((px-385)/43)**4+((py-488)/24)**4
    mask *= smooth(.47,1.40,lip)*(.12+.88*smooth(.51,1.67,nose))
    mask *= smooth(.12,.72,-normals[:,1])
    diffuse[covered] = np.clip(base*(1-mask[:,None])+relit*mask[:,None],.02,.94)

    face = save_jpg(diffuse,output/"face.jpg")
    normal = output/"pores.png"
    mouth = save_jpg(read_rgb(vendor/"vit_mouth.png",512),output/"mouth.jpg")
    subprocess.run(["ffmpeg","-v","error","-y","-i",str(vendor/"vit_face_n.png"),"-vf",
                    "scale=1024:1024:flags=lanczos","-frames:v","1",str(normal)],check=True)
    return face,normal,mouth


def studio(output, head, props, role, z_offset):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 12
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 720
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.world = bpy.data.worlds.new("Face review world")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (.14,.16,.19,1)
    target = Vector((0,-.052,1.639+z_offset))
    for x,y,z,power,size in ((-.33,-.48,2.08,18,.46),(.36,-.38,1.77,12,.39),(.23,.45,1.91,15,.40)):
        bpy.ops.object.light_add(type="AREA", location=(x,y,z+z_offset))
        lamp = bpy.context.object
        lamp.rotation_euler = (target-lamp.location).to_track_quat("-Z","Y").to_euler()
        lamp.data.energy, lamp.data.size = power, size
    bpy.ops.object.camera_add()
    camera = bpy.context.object
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = .383
    scene.camera = camera
    views = (
        ("front",(0,-1.04,1.647),{}),
        ("quarter",(.48,-.83,1.676),{}),
        ("profile",(1,-.027,1.657),{}),
        ("rear",(.11,.93,1.656),{}),
        ("alert",(.48,-.83,1.676),{"brow_tense":.68,"mouth_open":.55,"look_right":.37}),
        ("blink",(.48,-.83,1.676),{"blink_left":1,"blink_right":1}),
    )
    for view,(x,y,z),expression in views:
        for obj in (head,*props):
            if obj.data.shape_keys:
                for key in obj.data.shape_keys.key_blocks:
                    key.value = expression.get(key.name,0)
        camera.location = (x,y,z+z_offset)
        camera.rotation_euler = (target-camera.location).to_track_quat("-Z","Y").to_euler()
        scene.render.filepath = str(output/f"{role}-{view}.png")
        bpy.ops.render.render(write_still=True)


def build(role, vendor, rig_path, reference_dir, output, renders):
    profile = PROFILES[role]
    z_offset = profile["height"]
    reference = reference_dir/profile["sheet"]
    out = output/role
    out.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    original = load_mesh(rig_path)
    rig, = [item for item in original if item.type=="ARMATURE"]
    for item in original:
        if item!=rig:
            bpy.data.objects.remove(item,do_unlink=True)
    rig.animation_data_clear()
    bpy.context.view_layer.update()
    donor = load_mesh(vendor/"vitruvian_head.glb")
    head = next(item for item in donor if item.name=="cm_vitruvian")
    head_facs(head)
    head.name = f"{role.title()} head and neck"
    colors = [.40,.42,.40] if role=="standard" else [.36,.36,.41]
    eye_textures = (save_jpg(read_rgb(vendor/"vit_sclera.png",384)*[.87,.84,.80],out/"sclera.jpg"),
                    save_jpg(read_rgb(vendor/"vit_iris.png",384)*colors,out/"iris.jpg"))
    materials = {}
    eyes = [gaze_eye(item,eye_textures,materials)
            for item in sorted(donor,key=lambda obj:obj.name) if item.name.endswith("_eyeball")]
    for item in donor:
        if item not in (head,*eyes):
            bpy.data.objects.remove(item,do_unlink=True)
    for item in (head,*eyes):
        deform_mesh(item,role,z_offset)
    for eye in eyes:
        eye.name = eye.name.replace("Civilian",role.title())
    for material in materials.values():
        material.name = material.name.replace("Civilian",role.title())
    bpy.context.view_layer.update()
    brows = eyebrows(head,role,z_offset)
    if role=="standard":
        hair = standard_crop(head,reference,out,z_offset)
    else:
        hair = heavy_beard(head,reference,out,z_offset)
    for item in (head,*eyes,brows,*hair):
        if item==head:
            # The existing weighting scheme is evaluated in the civilian's
            # anatomical height range, then applied in the role's bind.
            lift = Matrix.Translation((0,0,-z_offset))
            for vert in head.data.vertices:
                vert.co = lift@vert.co
            skin_to_rig(item,rig,neck=True)
            rise = lift.inverted()
            for vert in head.data.vertices:
                vert.co = rise@vert.co
        else:
            skin_to_rig(item,rig)
    bpy.context.view_layer.update()
    material_face(head,*paint_face(head,vendor,reference,out,role,profile))
    for material in head.data.materials:
        material.name = material.name.replace("Civilian",role.title())
    bpy.ops.export_scene.gltf(filepath=str(output/f"{role}.glb"),export_format="GLB",
        export_animations=False,export_yup=True,export_morph=True,export_tangents=True,
        export_attributes=False,export_image_format="AUTO",export_apply=False)
    if renders:
        studio(output,head,(*eyes,brows,*hair),role,z_offset)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--source",required=True,type=Path)
    cli.add_argument("--rig-dir",required=True,type=Path)
    cli.add_argument("--references",required=True,type=Path)
    cli.add_argument("--output",required=True,type=Path)
    cli.add_argument("--role",choices=("standard","heavy","both"),default="both")
    cli.add_argument("--render",action="store_true")
    args = cli.parse_args(sys.argv[sys.argv.index("--")+1:])
    args.output.mkdir(parents=True,exist_ok=True)
    for name,digest in json.loads((HERO_TOOLS/"inputs.json").read_text()).items():
        with (args.source/name).open("rb") as source:
            if hashlib.file_digest(source,"sha256").hexdigest()!=digest:
                raise ValueError(f"Unexpected input digest for {name}")
    roles = ("standard","heavy") if args.role=="both" else (args.role,)
    for role in roles:
        build(role,args.source.resolve(),(args.rig_dir/f"rc2-{role}.glb").resolve(),
              args.references.resolve(),args.output.resolve(),args.render)


if __name__=="__main__":
    main()
