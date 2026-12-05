"""Create the protagonist's short, layered wave as exportable geometry."""
import math
import random

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

TAU = 2 * math.pi


def wave(t):
    return math.sin(math.pi * max(0.0, min(1.0, t)))


def mesh_object(name, vertices, faces, material, uv):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    for face in mesh.polygons:
        face.use_smooth = True
    layer = mesh.uv_layers.new(name="Strand direction")
    for polygon in mesh.polygons:
        coordinates = [uv[i] for i in polygon.vertices]
        wrap = max(p[0] for p in coordinates)-min(p[0] for p in coordinates) > 1.0
        for i,(u,v) in zip(polygon.loop_indices,coordinates):
            layer.data[i].uv = (u+2.0 if wrap and u<1.0 else u,v)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    return obj


def material(texture=None, base_color=None, clip_alpha=False):
    mat = bpy.data.materials.new("Near-black brown hair fibers")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .84 if texture else .68
    shader.inputs["Specular IOR Level"].default_value = 0.043
    if base_color is not None:
        shader.inputs["Base Color"].default_value = base_color
        return mat
    color = nodes.new("ShaderNodeTexImage")
    color.image = bpy.data.images.load(str(texture),check_existing=True)
    mat.node_tree.links.new(color.outputs["Color"], shader.inputs["Base Color"])
    if clip_alpha:
        clip = nodes.new("ShaderNodeMath")
        clip.operation = "GREATER_THAN"
        clip.inputs[1].default_value = .32
        mat.node_tree.links.new(color.outputs["Alpha"],clip.inputs[0])
        mat.node_tree.links.new(clip.outputs[0],shader.inputs["Alpha"])
        mat.use_backface_culling = False
    return mat


def cast_skin(head):
    mesh = head.data
    return BVHTree.FromPolygons([v.co for v in mesh.vertices], [p.vertices for p in mesh.polygons])


def roots_limit(phi):
    """Hairline rises at the temples, follows the top of the ear and drops at the nape."""
    angle = abs((phi + math.pi) % TAU - math.pi)
    controls = [(0, 1.115), (.35, 1.15), (.64, 1.17), (.88, 1.20), (1.08, 1.36),
                (1.25, 1.56), (1.42, 1.60), (1.68, 1.59), (1.87, 1.77),
                (2.15, 1.96), (2.59, 2.14), (math.pi, 2.18)]
    for (a0, t0), (a1, t1) in zip(controls, controls[1:]):
        if a0 <= angle <= a1:
            u = (angle-a0)/(a1-a0)
            fringe = .12*math.exp(-((phi+.56)/.31)**2) -.14*math.exp(-((phi-.24)/.34)**2)
            return t0 + (t1-t0)*u*u*(3-2*u) + fringe + .018*math.sin(3*phi+.25)
    return controls[-1][1]


def build_hair(head, center, reference, output):
    from portrait import hair_cards_atlas, hair_swatch

    tree = cast_skin(head)
    shade = material(hair_swatch(reference, output))
    card_material = material(hair_cards_atlas(reference,output),clip_alpha=True)
    card_material.name = "Civilian clipped hair strands"
    rng = random.Random(12978)
    vertices, faces = [], []
    cap_uv = []

    def surface(theta, phi):
        unit = Vector((math.sin(theta)*math.sin(phi)*.83,
                       -math.sin(theta)*math.cos(phi)*.95, math.cos(theta))).normalized()
        co, normal, _, _ = tree.ray_cast(center, unit)
        if co is None:
            return center + unit*.086, unit
        return co, unit.lerp(normal, .20).normalized()

    def flow(q, phi):
        side = math.sin(phi)
        front = max(0.0,math.cos(phi))
        return .56*q + .30*q*q*(1.0 + .39*side) + .16*math.sin(4.8*q+.56*side)*q \
            + .44*front*math.sin(.95*math.pi*q)

    def ridges(q, phi):
        phase = phi - flow(q,phi)
        body = math.sin(18*phase + 1.5*math.sin(6*phase) + .9*math.sin(6*q+2*phi))
        fine = math.sin(72*phase + 1.6*math.sin(7*q) + .95*math.sin(13*phase))
        return body, fine

    def bed(q, phi):
        limit = roots_limit(phi) + .006*math.sin(33*phi) + .004*math.cos(59*phi)
        theta = q*limit
        co, normal = surface(theta, phi)
        crest = max(0., math.cos(phi-.23))**3
        bulk = .006 + .013*max(0., math.cos(theta))**1.4
        bulk += .018*crest*math.exp(-((q-.56)/.30)**2)
        bulk += .004*math.sin(phi)**2*math.exp(-((q-.76)/.31)**2)
        bulk *= 1-min(1.0,q)**9
        body, fine = ridges(q,phi)
        relief = (.00055*body + .00028*fine) * min(1.0, 4*q) * (1-min(1.0,q)**5)
        depth = .0007 + bulk + relief
        return co+normal*depth, normal

    # Dense underlying hair follows the fitted skull. The first and last rows are kept
    # small to avoid degenerate pole vertices and a straight edge at the hairline.
    around, rows = 160, 49
    for row in range(rows+1):
        q = max(.004, row/rows)
        for col in range(around):
            phi = TAU*col/around
            co,_ = bed(q,phi)
            vertices.append(co)
            cap_uv.append((((phi - flow(q,phi)) % TAU) * 2/TAU,.07+.87*q))
    for row in range(rows):
        for col in range(around):
            i = row*around+col
            nxt = row*around+(col+1)%around
            faces.append((i,i+around,nxt+around,nxt))
    cap_center = len(vertices)
    center_co,_ = bed(.001,0)
    vertices.append(center_co)
    cap_uv.append((1.0,.075))
    for col in range(around):
        faces.append((col,(col+1)%around,cap_center))
    cap = mesh_object("Civilian hair underlayer",vertices,faces,shade,cap_uv)
    vertices,faces,uvs = [],[],[]

    def card(start,end,phi,travel,width,lift,tile,phase,sweep_weight=.60):
        sections = 13
        points,normals = [],[]
        for index in range(sections):
            t = index/(sections-1)
            q = start + (end-start)*t + .022*math.sin(6.4*t+phase)*wave(t)
            sweep = phi + travel*t
            angle = sweep + sweep_weight*(flow(q,sweep)-flow(start,phi))
            angle += .058*math.sin(6.8*t+phase)*wave(t)
            co,normal = bed(q,angle)
            offset = -.00045 + lift*wave(t)**.86 + .00155*t
            points.append(co+normal*offset)
            normals.append(normal)
        first = len(vertices)
        for index,(co,normal) in enumerate(zip(points,normals)):
            t = index/(sections-1)
            direction = points[min(index+1,sections-1)]-points[max(index-1,0)]
            side = direction.normalized().cross(normal).normalized()
            span = width*(.66+.48*wave(t))*(1-.45*t)
            for lane,u in enumerate((-1.0,0.0,1.0)):
                crown = .17*span*(1-u*u)*wave(t)
                vertices.append(co+side*(span*u)+normal*crown)
                uvs.append(((tile+.025+.475*lane)/4,1-.985*t-.005))
        for index in range(sections-1):
            for lane in range(2):
                i = first+index*3+lane
                faces.append((i,i+1,i+4,i+3))

    # Closely laid cards blend the solid roots into the textured surface.
    for _ in range(126):
        phi = rng.uniform(-math.pi,math.pi)
        start = rng.uniform(.24,.82)
        card(start,min(1.05,start+rng.uniform(.28,.64)),phi,rng.uniform(-.12,.18),
             rng.uniform(.0033,.0084),rng.uniform(.0012,.0034),rng.randrange(4),rng.uniform(0,TAU))
    # Longer asymmetric locks travel across the front of the skull.
    for index in range(19):
        start = rng.uniform(.41,.80)
        phi = rng.uniform(-1.02,-.35)
        card(start,rng.uniform(.89,1.08),phi,rng.uniform(.35,.84),
             rng.uniform(.0033,.0057),rng.uniform(.0010,.0026),index%3,rng.uniform(0,TAU))
    for index in range(5):
        card(.76+.012*index,1.19-.012*index,-.53-.021*index,.208+.030*index,
             .0018+.00021*index,.0025,(index%2)+2,rng.uniform(0,TAU))
    for _ in range(16):
        phi = rng.uniform(-.73,.54)
        card(rng.uniform(.80,.93),rng.uniform(1.04,1.13),phi,rng.uniform(-.04,.18),
             rng.uniform(.0012,.0023),rng.uniform(.0009,.0025),3,rng.uniform(0,TAU),.32)
    # Temple locks sweep in front of the ears. Hair behind the ears follows
    # the neck instead of traversing the opening in one continuous strip.
    for direction in (-1,1):
        for _ in range(28):
            phi = direction*rng.uniform(.81,1.19)
            card(rng.uniform(.73,.92),rng.uniform(1.066,1.26),phi,direction*rng.uniform(-.07,.068),
                 rng.uniform(.0028,.0051),rng.uniform(.0012,.004),rng.randrange(4),rng.uniform(0,TAU))
        for _ in range(13):
            phi = direction*rng.uniform(1.015,1.14)
            card(rng.uniform(.86,.97),rng.uniform(1.26,1.39),phi,direction*rng.uniform(-.03,.05),
                 rng.uniform(.0017,.0031),rng.uniform(.0005,.0018),rng.randrange(4),rng.uniform(0,TAU),.15)
        for _ in range(15):
            phi = direction*rng.uniform(1.18,1.55)
            card(rng.uniform(.70,.88),rng.uniform(1.015,1.080),phi,direction*rng.uniform(-.068,.105),
                 rng.uniform(.0023,.0051),rng.uniform(.0013,.0022),rng.randrange(4),rng.uniform(0,TAU),.35)
        for _ in range(29):
            phi = direction*rng.uniform(1.73,2.21)
            card(rng.uniform(.64,.88),rng.uniform(1.015,1.14),phi,direction*rng.uniform(.04,.23),
                 rng.uniform(.0027,.0060),rng.uniform(.0014,.0041),rng.randrange(4),rng.uniform(0,TAU))
        for _ in range(24):
            phi = direction*rng.uniform(2.20,math.pi)
            card(rng.uniform(.73,.91),rng.uniform(1.04,1.20),phi,direction*rng.uniform(-.11,.12),
                 rng.uniform(.0028,.0063),rng.uniform(.0013,.0032),rng.randrange(4),rng.uniform(0,TAU))
    locks = mesh_object("Civilian layered wavy hair",vertices,faces,card_material,uvs)
    return cap, locks
