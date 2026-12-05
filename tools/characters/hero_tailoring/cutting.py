"""A small pattern cutter. Coordinates passed to cuts are world-space meters."""
import math
from collections import defaultdict
from mathutils import Vector, noise
import bpy

TAU=math.tau
Z=Vector((0,0,1))
X=Vector((1,0,0))
Y=Vector((0,1,0))


def clamp(x,a=0,b=1): return max(a,min(b,x))
def eased(x):
    x=clamp(x); return x*x*(3-2*x)

def mix(a,b,t): return a*(1-t)+b*t
def vec(a): return Vector(a)
def signed(x,e): return math.copysign(abs(x)**e,x)
def gauss(x,spread): return math.exp(-.5*(x/spread)**2)
def angle(a): return math.atan2(math.sin(a),math.cos(a))


def interpolate(profile,q):
    if q<=profile[0][0]: return profile[0][1:]
    for a,b in zip(profile,profile[1:]):
        if q<=b[0]:
            t=(q-a[0])/(b[0]-a[0])
            return tuple(mix(i,j,t) for i,j in zip(a[1:],b[1:]))
    return profile[-1][1:]


def eased_profile(profile, q):
    if q <= profile[0][0] or q >= profile[-1][0]:
        return interpolate(profile,q)
    for i in range(len(profile)-1):
        a,b = profile[i:i+2]
        if q <= b[0]:
            prev = profile[max(0,i-1)]
            later = profile[min(i+2,len(profile)-1)]
            dt = b[0]-a[0]
            t = (q-a[0])/dt
            return tuple(
                u*(2*t**3-3*t*t+1) + (v-p)*dt/(b[0]-prev[0])*(t**3-2*t*t+t)
                + v*(3*t*t-2*t**3) + (n-u)*dt/(later[0]-a[0])*(t**3-t*t)
                for p,u,v,n in zip(prev[1:],a[1:],b[1:],later[1:])
            )


def burnish(p, name):
    x,y,z = p
    coarse = noise.noise((x*7,y*7,z*7),noise_basis='PERLIN_ORIGINAL')
    scale = .88 + .10*coarse
    if name == 'Cloth_field_jacket':
        cuff = eased((abs(x)-.36)/.16)*eased((1.27-z)/.17)
        hem = gauss(z-.878,.035)
        shoulder = gauss(z-1.41,.073)*eased((abs(x)-.10)/.18)
        scale = .78 + .09*coarse + .10*cuff + .08*hem + .075*shoulder
    elif name == 'Cloth_cargos':
        knee = gauss(z-.510,.085)*eased((-.048-y)/.057)
        hem = gauss(z-.136,.048)
        scale = .83 + .08*coarse + knee*.12 + hem*.12
    elif name == 'Cloth_boots':
        scale = .72 + .07*coarse + .19*gauss(z-.025,.043)
    return scale, scale*.98, scale*.944, 1


def spline(points,n=5):
    ps=[Vector(p) for p in points]
    res=[]
    for i,(a,b) in enumerate(zip(ps,ps[1:])):
        m1=(b-ps[max(0,i-1)])*.5
        m2=(ps[min(i+2,len(ps)-1)]-a)*.5
        for k in range(n):
            t=k/n; t2=t*t;t3=t*t2
            res.append(a*(2*t3-3*t2+1)+m1*(t3-2*t2+t)+b*(-2*t3+3*t2)+m2*(t3-t2))
    return res+[ps[-1]]


def blend(a,b,t):
    t=clamp(t)
    if t<.001: return {a:1}
    if t>.999: return {b:1}
    return {a:1-t,b:t}


def spine(p):
    z=p.z
    anchors=[(.979,'pelvis'),(1.080,'spine_01'),(1.167,'spine_02'),(1.29,'spine_03')]
    for (za,a),(zb,b) in zip(anchors,anchors[1:]):
        if z<zb: return blend(a,b,eased((z-za)/(zb-za)))
    w=eased((abs(p.x)-.085)/.125)*eased((z-1.285)/.13)*.63
    return blend('spine_03','clavicle_'+('l' if p.x>0 else 'r'),w)


def leg(p):
    s='l' if p.x>0 else 'r'
    if p.z>.85: return blend('thigh_'+s,'pelvis',eased((p.z-.85)/.15))
    return blend('calf_'+s,'thigh_'+s,eased((p.z-.44)/.155))


def boot(p):
    s='l' if p.x>0 else 'r'
    if p.y<-.095:
        return blend('foot_'+s,'ball_'+s,eased((-.095-p.y)/.11)*max(.40,1-eased((p.z-.035)/.10)))
    return blend('foot_'+s,'calf_'+s,.67*eased((p.z-.065)/.135))


class Cut:
    def __init__(self,name):
        self.name=name
        self.p=[];self.uv=[];self.w=[];self.f=[];self.slots=[];self.mats=[]

    def grid(self,mat,nu,nv,fn,weights,uv=None,out=None,flip=False):
        """Cut a patch, keeping independent UV vertices at each perimeter."""
        start=len(self.p)
        if mat not in self.mats: self.mats.append(mat)
        slot=self.mats.index(mat)
        for j in range(nv+1):
            v=j/nv
            for i in range(nu+1):
                u=i/nu
                p=Vector(fn(u,v))
                self.p.append(p)
                self.uv.append(uv(u,v) if uv else (u,v))
                self.w.append(weights(p) if callable(weights) else {weights:1})
        if out is not None:
            a=start+(nv//2)*(nu+1)+min(nu//2,nu-1)
            norm=(self.p[a+1]-self.p[a]).cross(self.p[a+nu+1]-self.p[a])
            flip=norm.dot(Vector(out))<0
        for j in range(nv):
            for i in range(nu):
                a=start+j*(nu+1)+i
                face=(a,a+1,a+nu+2,a+nu+1)
                self.f.append(face[::-1] if flip else face);self.slots.append(slot)

    def cord(self,mat,points,r,weight,sides=4):
        ps=[Vector(p) for p in points]
        if len(ps)<2: return
        frames=[]
        for i,p in enumerate(ps):
            t=(ps[min(i+1,len(ps)-1)]-ps[max(i-1,0)]).normalized()
            if i==0: a=t.cross(X if abs(t.dot(X))<.8 else Y).normalized()
            else: a=(frames[-1][0]-t*t.dot(frames[-1][0])).normalized()
            b=t.cross(a)
            frames.append((a,b))
        def pos(u,v):
            i=round(v*(len(ps)-1)); a,b=frames[i]
            return ps[i]+(a*math.cos(TAU*u)+b*math.sin(TAU*u))*r
        self.grid(mat,sides,len(ps)-1,pos,weight,uv=lambda u,v:(u*.45,v*3),flip=False)

    def dotted(self,points,r,weight,pitch=.006,mat='Stitch'):
        ps=[Vector(p) for p in points]
        walked=0;next_at=pitch*.5
        for a,b in zip(ps,ps[1:]):
            d=(b-a).length
            if d<1e-7: continue
            while next_at<walked+d:
                t=(next_at-walked)/d;p=a+(b-a)*t;along=(b-a).normalized()*pitch*.24
                self.cord(mat,[p-along,p+along],r,weight,sides=3)
                next_at+=pitch
            walked+=d

    def frayed(self,points,weight):
        # A few broken threads bunch along points that rub. Vary their length
        # and direction while keeping the weathering stable across builds.
        for i,(a,b) in enumerate(zip(points,points[1:])):
            if i%19 not in (0,2,3,5):
                continue
            tangent=(b-a).normalized()
            tilt=tangent.cross(Z).normalized()
            grain=math.sin(i*15.794)
            delta=tilt*(.0017+.0016*abs(grain))+tangent*.0021*grain
            for s in (-.0006,.0011):
                base=(a+b)*.5+tangent*s
                tip=base+delta+Z*.0007*grain
                self.cord('Fuzz',[base,base+delta*.51,tip],.00021,weight,3)

    def dome(self,mat,center,axis1,axis2,normal,rx,ry,rz,weight,segments=10):
        p=Vector(center);a=Vector(axis1).normalized();b=Vector(axis2).normalized();n=Vector(normal).normalized()
        def pos(u,v):
            az=TAU*u;al=-.34+v*(1.57+.34)
            return p+a*(rx*math.cos(az)*math.cos(al))+b*(ry*math.sin(az)*math.cos(al))+n*(rz*math.sin(al))
        self.grid(mat,segments,4,pos,weight,out=(a*-1))

    def object(self,rig,materials):
        if not self.p: return
        inv=rig.matrix_world.inverted()
        mesh=bpy.data.meshes.new(self.name)
        mesh.from_pydata([tuple(inv@v) for v in self.p],[],self.f);mesh.update()
        obj=bpy.data.objects.new(self.name,mesh)
        bpy.context.collection.objects.link(obj);obj.parent=rig
        for material in self.mats: mesh.materials.append(materials[material])
        uv=mesh.uv_layers.new(name='Cut grain')
        wear=mesh.color_attributes.new(name='Wear',type='BYTE_COLOR',domain='POINT')
        for entry, point in zip(wear.data,self.p):
            entry.color = burnish(point,self.name)
        groups={}
        for i,ww in enumerate(self.w):
            for key,value in ww.items():
                if key not in groups: groups[key]=obj.vertex_groups.new(name=key)
                groups[key].add([i],value,'REPLACE')
        for face,slot in zip(mesh.polygons,self.slots):
            face.material_index=slot;face.use_smooth=True
            for idx in face.loop_indices: uv.data[idx].uv=self.uv[mesh.loops[idx].vertex_index]
        mod=obj.modifiers.new('Armature','ARMATURE');mod.object=rig
        return obj


def pocket(cut,mat,shape,weights,flap=False,pleat=False,snaps=(),width=.080,height=.110):
    """Sewn patch pocket over its garment, including an eased bellows and bound hems.
    shape(u,v) returns the point on the garment and its outward normal.
    """
    def place(u,v):
        p,n=shape(u,v)
        edge=min(u,1-u,v,1-v)
        bevel=eased(edge/.078)
        puff=(math.sin(math.pi*u)*math.sin(math.pi*v))**.6
        depth=.001+bevel*(.0035 if flap else .006)+(.005 if flap else .009)*puff
        if pleat: depth+=bevel*.010*(gauss(u-.42,.080)-.58*gauss(u-.505,.035))*math.sin(math.pi*v)**.3
        if flap: depth+=.007*gauss(v-.08,.22)*math.sin(math.pi*u)**.6
        return Vector(p)+Vector(n)*depth
    _,n=shape(.5,.5)
    grain = None if mat in ('Shell pocket','Cargo pocket') else lambda u,v:(u*width/.16,v*height/.16)
    cut.grid(mat,14,10,place,weights,grain,out=n)
    border=[(mix(.03,.97,i/12),.035) for i in range(13)]
    border += [(.97,mix(.035,.965,i/9)) for i in range(1,10)]
    border += [(mix(.97,.03,i/12),.965) for i in range(1,13)]
    border += [(.03,mix(.965,.035,i/9)) for i in range(1,10)]
    points=[place(u,v)+Vector(shape(u,v)[1])*.00055 for u,v in border]
    cord = {'Shell pocket':'Shell','Cargo pocket':'Trousers'}.get(mat,mat)
    cut.cord(cord,points,.00125,weights)
    stitches = [place(u,v)+Vector(shape(u,v)[1])*.00166 for u,v in border]
    cut.dotted(stitches,.00054,weights,.0053,'Stitch' if flap else 'Seam')
    if flap:
        cut.frayed(points[:13],weights)
    for u,v in snaps:
        p=place(u,v);n=Vector(shape(u,v)[1])
        a=(place(u+.01,v)-p).normalized();b=n.cross(a).normalized()
        cut.dome('Edge',p+n*.0008,a,b,n,.0052,.0052,.0025,weights,12)
        cut.dome('Brass',p+n*.0024,a,b,n,.0039,.0039,.0025,weights,12)
    return place
