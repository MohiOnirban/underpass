"""Register the supplied portrait sheet to the fitted model's existing UVs."""

import subprocess

import bpy
import numpy as np


# Positions in the 820-pixel orthographic review and in the indicated 2× crop
# of the original 1774×887 WebP. The quarter crop is mirrored into review space.
FRONT = (
    ((254,270),(158,219)), ((369,289),(275,185)), ((512,268),(430,225)),
    ((247,378),(153,276)), ((292,365),(215,270)), ((341,370),(277,283)),
    ((410,367),(318,281)), ((447,361),(375,266)), ((504,373),(436,273)),
    ((276,396),(183,308)), ((310,395),(217,305)), ((334,397),(256,307)),
    ((427,392),(338,302)), ((454,389),(376,304)), ((484,391),(416,306)),
    ((381,415),(299,326)), ((380,463),(298,379)), ((352,483),(267,404)),
    ((415,480),(325,402)), ((386,494),(298,412)), ((384,519),(298,436)),
    ((318,543),(232,470)), ((386,542),(301,465)), ((453,537),(371,467)),
    ((386,559),(301,486)), ((223,470),(142,382)), ((527,462),(446,380)),
    ((236,558),(154,474)), ((516,557),(427,473)), ((267,610),(179,523)),
    ((492,615),(416,523)), ((385,674),(301,576)), ((386,692),(302,610)),
)

QUARTER = (
    ((170,275),(56,195)), ((238,267),(153,155)), ((396,274),(296,186)),
    ((160,377),(43,265)), ((256,378),(124,280)), ((287,363),(181,262)),
    ((372,382),(239,264)), ((180,399),(61,301)), ((281,400),(145,299)),
    ((307,396),(186,298)), ((340,396),(226,308)), ((502,397),(390,319)),
    ((215,459),(67,369)), ((202,485),(51,389)), ((267,492),(107,405)),
    ((183,548),(68,464)), ((236,548),(114,459)), ((291,548),(176,488)),
    ((242,568),(126,489)), ((276,676),(110,560)), ((385,611),(262,502)),
    ((442,544),(319,446)), ((523,474),(423,402)),
)


def read_crop(reference, crop, dimensions, *, flip=False, blur=0):
    width, height = dimensions
    filters = [f"crop={crop}", f"scale={width}:{height}:flags=lanczos"]
    if flip:
        filters.append("hflip")
    if blur:
        filters.append(f"gblur=sigma={blur}")
    raw = subprocess.check_output(
        ["ffmpeg","-v","error","-i",str(reference),"-vf",",".join(filters),"-frames:v","1",
         "-f","rawvideo","-pix_fmt","rgb24","-"]
    )
    return np.frombuffer(raw,np.uint8).reshape(height,width,3).astype(np.float32)/255


def smooth(a, b, value):
    t = np.clip((value-a)/(b-a),0,1)
    return t*t*(3-2*t)


def sample(image, x, y):
    x = np.clip(x,0,image.shape[1]-1.001)
    y = np.clip(y,0,image.shape[0]-1.001)
    xi, yi = x.astype(np.int32), y.astype(np.int32)
    fx, fy = (x-xi)[...,None], (y-yi)[...,None]
    bottom = image[yi,xi]*(1-fx)+image[yi,xi+1]*fx
    top = image[yi+1,xi]*(1-fx)+image[yi+1,xi+1]*fx
    return bottom*(1-fy)+top*fy


def registration(landmarks):
    """Make a smooth two-dimensional registration from the measured landmarks."""
    points = np.asarray(landmarks,dtype=np.float64)
    source, target = points[:,0]/820, points[:,1]

    def kernels(xy):
        r2 = np.sum((xy[:,None]-source[None,:])**2,axis=2)
        return r2*np.log(r2+1e-12)

    affine = np.column_stack((np.ones(len(source)), source))
    regularized = kernels(source) + np.eye(len(source))*.00008
    matrix = np.block([[regularized,affine],[affine.T,np.zeros((3,3))]])
    weights = np.linalg.solve(matrix,np.vstack((target,np.zeros((3,2)))))
    yy,xx = np.mgrid[0:257,0:257]/256
    grid = np.column_stack((xx.ravel(),yy.ravel()))
    warped = kernels(grid)@weights[:-3] + np.column_stack((np.ones(len(grid)),grid))@weights[-3:]
    return warped.reshape(257,257,2).astype(np.float32)


def view_coordinates(position, camera):
    center = np.array((0,-.052,1.639))
    forward = center-np.asarray(camera)
    forward /= np.linalg.norm(forward)
    right = np.cross(forward,(0,0,1))
    right /= np.linalg.norm(right)
    up = np.cross(right,forward)
    relative = position-center
    return (410+relative@right*(820/.383), 410-relative@up*(820/.383))


def uv_surface(head, size):
    """Rasterize the neutral head's world positions and normals into its face atlas."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    obj = head.evaluated_get(depsgraph)
    mesh = obj.to_mesh()
    mesh.calc_loop_triangles()
    world = obj.matrix_world
    normal_matrix = world.to_3x3().inverted().transposed()
    coords = np.array([(world@v.co)[:] for v in mesh.vertices],dtype=np.float32)
    norms = np.array([(normal_matrix@v.normal).normalized()[:] for v in mesh.vertices],dtype=np.float32)
    uv = np.array([loop.uv[:] for loop in mesh.uv_layers.active.data],dtype=np.float32)
    uv[:,1] = 1-uv[:,1]
    uv *= size-1
    position = np.zeros((size,size,3),np.float32)
    normal = np.zeros_like(position)
    covered = np.zeros((size,size),bool)
    for tri in mesh.loop_triangles:
        if tri.material_index != 0:
            continue
        vertex_ids = np.array(tri.vertices)
        if coords[vertex_ids,1].min() > -.045:
            continue
        corners = uv[np.array(tri.loops)]
        minimum = np.maximum(0,np.floor(corners.min(0)).astype(int))
        maximum = np.minimum(size-1,np.ceil(corners.max(0)).astype(int))
        if (minimum>maximum).any():
            continue
        a,b = corners[1]-corners[0], corners[2]-corners[0]
        determinant = a[0]*b[1]-a[1]*b[0]
        if abs(determinant)<1e-6:
            continue
        yy,xx = np.mgrid[minimum[1]:maximum[1]+1,minimum[0]:maximum[0]+1]
        x,y = xx-corners[0,0], yy-corners[0,1]
        u = (x*b[1]-y*b[0])/determinant
        v = (a[0]*y-a[1]*x)/determinant
        inside = (u>-.025)&(v>-.025)&(u+v<1.025)
        weights = np.column_stack((1-u[inside]-v[inside],u[inside],v[inside]))
        sample_y,sample_x = yy[inside],xx[inside]
        position[sample_y,sample_x] = weights@coords[vertex_ids]
        normal[sample_y,sample_x] = weights@norms[vertex_ids]
        covered[sample_y,sample_x] = True
    obj.to_mesh_clear()
    return covered,position[covered],normal[covered]


def face_view(reference, crop, dimensions, marks, position, camera, quarter=False):
    colors = read_crop(reference,crop,dimensions,flip=quarter)
    smooth_colors = read_crop(reference,crop,dimensions,flip=quarter,blur=16)
    field = registration(marks)
    x,y = view_coordinates(position,camera)
    warped = sample(field,x*256/820,y*256/820)
    photo = sample(colors,warped[:,0],warped[:,1])
    direct = sample(smooth_colors,warped[:,0],warped[:,1])
    # Mix the sheet's tone and grain into the existing neutral albedo. The
    # reference's broad shadow is lowered, retaining the physical material response.
    grain = photo-direct
    if quarter:
        eyes = [(181,399,20,13),(302,398,35,17)]
        bounds = (163,482,340,677)
    else:
        eyes = [(307,395,33,16),(455,390,35,16)]
        bounds = (209,538,278,699)
    left,right,top,bottom = bounds
    region = (smooth(left,left+22,x)*smooth(-right,-right+22,-x)
              *smooth(top,top+25,y)*smooth(-bottom,-bottom+28,-y))
    if quarter:
        region *= smooth(115,169,warped[:,0])*smooth(-341,-303,-warped[:,0])
        region *= smooth(339,410,warped[:,1])
    else:
        rows = [165,235,285,355,435,485,535,585]
        inner_left = np.interp(warped[:,1],rows,[263,175,153,145,143,164,198,237])
        inner_right = np.interp(warped[:,1],rows,[350,424,438,449,448,427,403,366])
        region *= smooth(0,19,warped[:,0]-inner_left)
        region *= smooth(0,19,inner_right-warped[:,0])
    for ex,ey,w,h in eyes:
        radius = ((x-ex)/w)**2+((y-ey)/h)**2
        region *= .06+.94*smooth(.75,1.82,radius)
    return direct,grain,region


def project_reference(diffuse, head, reference):
    covered,position,normal = uv_surface(head,diffuse.shape[0])
    base = diffuse[covered]
    front, front_grain, front_region = face_view(
        reference,"274:410:0:0",(548,820),FRONT,position,(0,-1.04,1.647)
    )
    mirrored = position.copy()
    mirrored[:,0] = np.abs(mirrored[:,0]-.002)+.002
    quarter, quarter_grain, quarter_region = face_view(
        reference,"256:410:274:0",(512,820),QUARTER,mirrored,(.48,-.83,1.676),quarter=True
    )
    front_weight = front_region * smooth(.15,.70,-normal[:,1])
    quarter_weight = quarter_region * smooth(.22,.79,np.abs(normal[:,0]))
    quarter_weight *= smooth(.075,.112,-position[:,1])
    quarter_weight *= smooth(1.517,1.559,position[:,2])
    # The foreground eye and nostril of the oblique picture are deliberately
    # excluded. Frontal landmarks stay coherent between left and right cheeks.
    quarter_weight *= smooth(.024,.049,np.abs(position[:,0]))
    result = base
    for direct,grain,weight in ((front,front_grain,front_weight),(quarter,quarter_grain,quarter_weight)):
        relit = .71*direct + .29*base + 1.12*grain
        result = result*(1-.93*weight[:,None])+relit*(.93*weight[:,None])
    diffuse[covered] = np.clip(result,.015,.91)
    return diffuse


def hair_swatch(reference, output):
    """Build a seamless texture tile from the dedicated hair detail on sheet 04."""
    swatch = read_crop(reference,"158:198:1091:681",(256,256))
    broad = read_crop(reference,"158:198:1091:681",(256,256),blur=13)
    luminance = np.sum((.48*swatch+.52*broad)*[.25,.62,.13],axis=2)
    detail = (np.sum(swatch*[.25,.62,.13],axis=2)-luminance)
    depth = np.clip((luminance*.63+detail*.60),.040,.29)
    swatch = depth[...,None]*np.array([1.04,.89,.75])
    swatch = np.concatenate((swatch,swatch[:,::-1]),axis=1)
    swatch = np.concatenate((swatch,swatch[::-1]),axis=0)
    path = output/"civilian_hair_detail.jpg"
    encoded = np.clip(swatch*255+.5,0,255).astype(np.uint8).tobytes()
    subprocess.run(
        ["ffmpeg","-y","-v","error","-f","rawvideo","-s","512x512","-pix_fmt","rgb24","-i","-",
         "-frames:v","1","-q:v","2",str(path)],input=encoded,check=True
    )
    return path


def hair_cards_atlas(reference, output):
    """Matte sheet 04's strand colors into reusable tapered RGBA clumps."""
    crops = ("154:186:1098:686","130:129:1380:697",
             "149:188:1600:689","146:159:1117:716")
    rng = np.random.default_rng(23041)
    yy,xx = np.mgrid[0:512,0:256]
    t = yy/511
    u = xx/255
    panels = []
    for index,crop in enumerate(crops):
        swatch = read_crop(reference,crop,(256,512))
        broad = read_crop(reference,crop,(256,512),blur=10)
        gray = swatch@[.24,.64,.12]
        dy,dx = np.gradient(gray)
        _,basis = np.linalg.eigh([[np.mean(dx*dx),np.mean(dx*dy)],
                                  [np.mean(dx*dy),np.mean(dy*dy)]])
        along = basis[:,0]
        if along[1] < 0:
            along = -along
        cross = np.array((along[1],-along[0]))
        px = 127.5+160*(t-.5)*along[0]+132*(u-.5)*cross[0]
        py = 255.5+315*(t-.5)*along[1]+156*(u-.5)*cross[1]
        swatch = sample(swatch,px,py)
        broad = sample(broad,px,py)
        luminance = swatch@[.24,.64,.12]
        detail = luminance-(broad@[.24,.64,.12])
        # Dye preserves the light and dark fibers and removes broad studio glints.
        tone = np.clip(.63*luminance+.50*detail,.047,.22)
        rgb = tone[...,None]*[1.06,.92,.79]
        alpha = np.zeros_like(t)
        density = (130,175,104,71)[index]
        for _ in range(density):
            source = rng.uniform(-.42,.42)
            length = rng.uniform(.54,.997)
            radius = rng.uniform(.0026,.0065)
            # Neighboring roots are dense. Individual strands spread and
            # peel away as their lengths and lateral arcs vary.
            center = .5 + source*(.76+.38*t)*(1-.58*t**1.44)
            center += rng.uniform(-.056,.056)*np.sin(3.5*t+rng.uniform(0,5))*t
            center += .091*np.sin(3.8*t)*t
            strand = np.exp(-((u-center)/(radius*(1-.47*t)))**2)
            strand *= smooth(-.04, .09, t)*smooth(-length, -.78*length, -t)
            alpha = np.maximum(alpha,strand*rng.uniform(.57,1.0))
        body = (1-smooth(.08,.39,np.abs(u-.50)))*(.94-.62*t)
        body *= smooth(-.02,.10,t)*smooth(-.73,-.49,-t)
        alpha = np.maximum(alpha,body)
        alpha *= .82 + .18*smooth(-.08,.12,detail)
        panels.append(np.concatenate((rgb,alpha[...,None]),axis=2))
    atlas = np.concatenate(panels,axis=1)
    path = output/"civilian_hair_cards.png"
    subprocess.run(
        ["ffmpeg","-y","-v","error","-f","rawvideo","-s","1024x512","-pix_fmt","rgba","-i","-",
         "-frames:v","1","-pix_fmt","rgba",str(path)],
        input=np.clip(atlas*255+.5,0,255).astype(np.uint8).tobytes(),check=True
    )
    return path
