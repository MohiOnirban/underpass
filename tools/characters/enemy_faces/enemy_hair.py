"""Create the short fighter crop and the heavy fighter's fitted beard."""
import math
import random
import subprocess

from mathutils import Vector
from groom import cast_skin, material, mesh_object, wave
from portrait import read_crop, smooth


TAU = 2*math.pi


def hair_tile(reference, crop, output, tint):
    import numpy as np

    color = read_crop(reference,crop,(256,256))
    detail = np.clip((color@[.24,.65,.11])*tint,.043,.28)
    data = detail[...,None]*[1.04,.91,.78]
    data = np.concatenate((data,data[:,::-1]),axis=1)
    data = np.concatenate((data,data[::-1]),axis=0)
    return write_picture(data,output,"rgb24")


def crop_cards(reference, crop, output, *, thick=False):
    import numpy as np

    rng = np.random.default_rng(7347 if thick else 7310)
    colors = read_crop(reference,crop,(256,512))
    tones = np.clip((colors@[.24,.65,.11])*(.94 if thick else .67),.039,.275)
    yy,xx = np.mgrid[0:512,0:256]
    t,u = yy/511,xx/255
    alpha = np.zeros((512,256))
    for _ in range(164 if thick else 112):
        root = rng.uniform(-.425,.425)
        terminal = rng.uniform(.51,.99)
        width = rng.uniform(.0029,.0074)
        center = .5+root*(.84+.48*t)*(1-.54*t*t)
        center += rng.uniform(-.04,.04)*np.sin(5.2*t+rng.uniform(0,5))*t
        fiber = np.exp(-((u-center)/(width*(1-.49*t)))**2)
        fiber *= smooth(-.04,.08,t)*smooth(-terminal,-.82*terminal,-t)
        alpha = np.maximum(alpha,fiber*rng.uniform(.55,1.0))
    body = (1-smooth(.13,.39,np.abs(u-.50)))*(.91-.57*t)
    alpha = np.maximum(alpha,body*smooth(-.015,.11,t)*smooth(-.76,-.52,-t))
    rgb = tones[...,None]*np.array([1.05,.91,.77])
    return write_picture(np.concatenate((rgb,alpha[...,None]),axis=2),output,"rgba")


def beard_body_map(reference,crop,output):
    import numpy as np

    swatch = read_crop(reference,crop,(512,512))
    gray = np.clip((swatch@[.24,.64,.12])*.66,.035,.19)
    yy,xx = np.mgrid[0:512,0:512]
    u,v = xx/511,1-yy/511
    side = smooth(.01,.10,u)*smooth(-.99,-.90,-u)
    edge = .84+.012*np.sin(87*u)+.008*np.sin(214*u)
    alpha = side*smooth(-1,-edge,-v)
    rgb = gray[...,None]*[1.05,.91,.78]
    return write_picture(np.concatenate((rgb,alpha[...,None]),axis=2),output,"rgba")


def write_picture(pixels, output, channels):
    import numpy as np

    height,width,_ = pixels.shape
    subprocess.run(["ffmpeg","-v","error","-y","-f","rawvideo","-s",f"{width}x{height}",
                    "-pix_fmt",channels,"-i","-","-frames:v","1",str(output)],
                   input=np.clip(pixels*255+.5,0,255).astype(np.uint8).tobytes(),check=True)
    return output


def eyebrows(head, role, offset):
    rng = random.Random(12 if role=="standard" else 17)
    tree = cast_skin(head)
    vertices,faces,uvs = [],[],[]
    heavy = role=="heavy"
    for direction in (-1,1):
        for _ in range(230):
            t = rng.uniform(.0,1.0)
            x = (.014+.044*t)*(1.15 if heavy else .99)
            z = 1.664+offset+.0065*math.sin(t*math.pi)-.0016*t
            z += rng.gauss(0,.00165 if heavy else .0013)
            start = len(vertices)
            for j in range(4):
                v = j/3
                xx = direction*(x+(.0030+.0012*t)*v)
                zz = z+(.0020-.0023*t)*v
                hit,normal,_,_ = tree.ray_cast(Vector((xx,-.29,zz)),Vector((0,1,0)))
                if hit is None:
                    break
                width = .00030*(1-.82*v)
                for u in (0,1):
                    vertices.append(hit+normal*.00035+Vector(((u*2-1)*width,0,0)))
                    uvs.append((u,v))
            if len(vertices)-start!=8:
                del vertices[start:]
                del uvs[start:]
                continue
            faces.extend((i,i+1,i+3,i+2) for i in range(start,start+6,2))
    shader = material(base_color=(.012,.0082,.0054,1) if heavy else (.0076,.0048,.0032,1))
    shader.name = role.title()+" brow fibers"
    brow = mesh_object(role.title()+" shaped brows",vertices,faces,shader,uvs)
    base = brow.shape_key_add(name="Basis",from_mix=False)
    tense = brow.shape_key_add(name="brow_tense",from_mix=False)
    tense.value = 0.0
    for i,point in enumerate(base.data):
        x,y,z = point.co
        amount = 1-float(smooth(.024,.069,abs(x)))
        tense.data[i].co = (x-math.copysign(.0027*amount,x),y-.0007*amount,z-.0031*amount)
    return brow


def add_card(points, normals, width, vertices, faces, uvs):
    start = len(vertices)
    last = len(points)-1
    for index,(point,normal) in enumerate(zip(points,normals)):
        t = index/last
        travel = points[min(last,index+1)]-points[max(0,index-1)]
        side = travel.normalized().cross(normal).normalized()
        span = width*(.68+.44*wave(t))*(1-.48*t)
        for side_u,u in ((-1,.015),(0,.5),(1,.985)):
            vertices.append(point+side*(span*side_u)+normal*(.11*span*(1-side_u**2)*wave(t)))
            uvs.append((u,1-.985*t-.005))
    for i in range(start,start+last*3,3):
        faces.extend(((i,i+1,i+4,i+3),(i+1,i+2,i+5,i+4)))


def standard_crop(head, reference, output, offset):
    tree = cast_skin(head)
    center = Vector((.001,-.048,1.680+offset))
    rng = random.Random(551)
    native_crop = "122:139:1372:805"
    base_color = hair_tile(reference,native_crop,output/"crop.jpg",.64)
    hair_alpha = crop_cards(reference,native_crop,output/"crop-cards.png")
    underlayer = material(base_color)
    underlayer.name = "Standard dark cropped scalp"
    fibers = material(hair_alpha,clip_alpha=True)
    fibers.name = "Standard clipped crop strands"

    def place(q,phi):
        angle = abs((phi+math.pi)%TAU-math.pi)
        limit = (1.17+.41*float(smooth(.76,1.59,angle))
                 +.44*float(smooth(1.64,2.35,angle)))
        limit += .039*math.sin(5*phi)+.012*math.sin(24*phi)
        limit += .042*max(0,math.cos(phi))*(math.sin(7*phi+.51)+.64*math.sin(11*phi+.91))
        theta = q*limit
        direction = Vector((math.sin(theta)*math.sin(phi)*.83,
                            -math.sin(theta)*math.cos(phi)*.94,math.cos(theta))).normalized()
        co,normal,_,_ = tree.ray_cast(center,direction)
        if co is None:
            co,normal = center+direction*.078,direction
        normal = direction.lerp(normal,.17).normalized()
        bulk = (.0053+.0072*max(0,math.cos(theta))**1.9)*(1-min(1,q)**8)
        bulk += .0005*math.sin(24*phi-7*q)*wave(q)
        return co+normal*(.00065+bulk),normal

    vertices,faces,uvs = [],[],[]
    around,rows = 105,30
    for row in range(rows+1):
        q = max(.007,row/rows)
        for col in range(around):
            phi = TAU*col/around
            point,_ = place(q,phi)
            vertices.append(point)
            uvs.append((((phi-.36*q)%TAU)*2/TAU,.05+.89*q))
    for r in range(rows):
        for c in range(around):
            i = r*around+c
            next_col = r*around+(c+1)%around
            faces.append((i,i+around,next_col+around,next_col))
    i = len(vertices)
    vertices.append(place(0,0)[0])
    uvs.append((1,.05))
    faces.extend((c,(c+1)%around,i) for c in range(around))
    cap = mesh_object("Standard crop scalp",vertices,faces,underlayer,uvs)

    vertices,faces,uvs = [],[],[]
    for index in range(108):
        phi = rng.uniform(-math.pi,math.pi)
        start = rng.uniform(.19,.82) if index<78 else rng.uniform(.73,.90)
        end = min(1.105,start+rng.uniform(.26,.53))
        curl = rng.uniform(-.08,.28)
        width = rng.uniform(.0020,.0052)
        points,normals = [],[]
        for j in range(8):
            t = j/7
            co,normal = place(start+(end-start)*t,phi+curl*t+.048*math.sin(5*t)*wave(t))
            points.append(co+normal*(-.00035+.0028*wave(t)+.0008*t))
            normals.append(normal)
        add_card(points,normals,width,vertices,faces,uvs)
    cards = mesh_object("Standard short crop strands",vertices,faces,fibers,uvs)
    return cap,cards


def heavy_beard(head, reference, output, offset):
    tree = cast_skin(head)
    rng = random.Random(7599)
    cropped = "71:35:499:496"
    base = material(beard_body_map(reference,cropped,output/"beard-body.png"),clip_alpha=True)
    base.name = "Heavy matte beard body"
    hairs = material(crop_cards(reference,cropped,output/"beard-cards.png",thick=True),clip_alpha=True)
    hairs.name = "Heavy clipped beard strands"

    def surface(x,z):
        ray = Vector((x,-.29,z+offset))
        target,normal,_,_ = tree.ray_cast(ray,Vector((0,1,0)))
        if target is None:
            return None,None
        return target,normal

    def limits(x):
        h = min(1,abs(x)/.085)
        high = 1.567+.029*float(smooth(.28,.65,h))+.040*float(smooth(.40,.92,h))
        return 1.515+.035*h**1.53,high

    def beard_point(x,t):
        bottom,top = limits(x)
        phi = (x/.085)*1.38
        direction = Vector((math.sin(phi),-math.cos(phi),0))
        origin = Vector((0,-.046,bottom+(top-bottom)*t+offset))
        point,normal,_,_ = tree.ray_cast(origin,direction)
        if point is None:
            return None,None
        fuller = (1-(min(1,abs(x)/.086))**2)*(.78+.22*math.sin(t*math.pi))
        normal = direction.lerp(normal,.42).normalized()
        point = point+normal*(.0007+.0086*fuller*wave(t)**.62)
        point += Vector((0,0,-.006*fuller*max(0,1-t)**1.1))
        return point,normal

    vertices,faces,uvs = [],[],[]
    lookup = {}
    across,down = 88,30
    for col in range(across+1):
        x = -.085+.170*col/across
        for row in range(down+1):
            t = row/down
            point,_ = beard_point(x,t)
            if point is None:
                continue
            lookup[(col,row)] = len(vertices)
            vertices.append(point)
            uvs.append((col/across,.99*t+.005))
    for col in range(across):
        for row in range(down):
            a = ((col,row),(col+1,row),(col+1,row+1),(col,row+1))
            if all(index in lookup for index in a):
                faces.append(tuple(lookup[index] for index in a))
    body = mesh_object("Heavy shaped beard body",vertices,faces,base,uvs)

    vertices,faces,uvs = [],[],[]
    for index in range(181):
        x = rng.uniform(-.082,.082)
        start = rng.uniform(.40,.99)
        end = max(.0,start-rng.uniform(.32,.83))
        points,normals = [],[]
        bend = rng.uniform(.001,.011)*math.copysign(1,x)
        for j in range(10):
            t = j/9
            xx = x-bend*t
            p,normal = beard_point(xx,start+(end-start)*t)
            if p is None:
                break
            tip = .004*max(0,1-abs(x)/.088) if index<65 else .002
            points.append(p+normal*(-.0002+.0018*wave(t))+Vector((0,0,-tip*t*t)))
            normals.append(normal)
        if len(points)>4:
            add_card(points,normals,rng.uniform(.0015,.0043),vertices,faces,uvs)
    for side in (-1,1):
        for _ in range(67):
            x = rng.uniform(.003,.044)
            distance = x/.044
            root_z = 1.613-.015*distance**.87+rng.uniform(-.002,.002)
            end_z = 1.592-.013*distance**1.2+rng.uniform(-.002,.002)
            points,normals = [],[]
            bend = rng.uniform(.0017,.0063)
            for j in range(7):
                t = j/6
                point,normal = surface(side*(x+bend*t),root_z+(end_z-root_z)*t)
                if point is None:
                    break
                points.append(point+normal*(.0004+.0016*wave(t)+.0006*t))
                normals.append(normal)
            if len(points)>4:
                add_card(points,normals,rng.uniform(.0011,.0021),vertices,faces,uvs)
        for _ in range(24):
            x = side*rng.uniform(.002,.031)
            start = rng.uniform(.90,1.10)
            points,normals = [],[]
            for j in range(7):
                t = j/6
                point,normal = beard_point(x,start-.63*t)
                if point is None:
                    break
                points.append(point+normal*(.0011+.0015*wave(t)))
                normals.append(normal)
            if len(points)>4:
                add_card(points,normals,rng.uniform(.0015,.0029),vertices,faces,uvs)
    beard = mesh_object("Heavy layered beard strands",vertices,faces,hairs,uvs)
    for obj in (body,beard):
        attach_beard_expression(obj,head,tree)
    return body,beard


def attach_beard_expression(obj,head,tree):
    neutral = obj.shape_key_add(name="Basis",from_mix=False)
    for name in ("mouth_open","mouth_press"):
        source = head.data.shape_keys.key_blocks
        target = obj.shape_key_add(name=name,from_mix=False)
        target.value = 0.0
        for index,point in enumerate(neutral.data):
            hit,_,face,_ = tree.find_nearest(point.co)
            if hit is None:
                continue
            displacement = Vector()
            total = 0.0
            for vertex in head.data.polygons[face].vertices:
                w = 1/max(.0004,(hit-source["Basis"].data[vertex].co).length)
                displacement += (source[name].data[vertex].co-source["Basis"].data[vertex].co)*w
                total += w
            target.data[index].co = point.co+displacement/total
