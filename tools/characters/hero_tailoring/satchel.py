"""Stowed canvas satchel, lining, bridle tabs and a continuous woven shoulder strap."""
import math
from cutting import Cut, TAU, eased, gauss, mix, pocket, signed, spine, spline, vec
from jacket import BODY, body, bodyfront, interpolate

ORIGIN = vec((.203, .128, .913))
OUT = vec((.591, .806, 0))
ACROSS = vec((-.806, .591, 0))
UP = vec((0, 0, 1))


def world(x, depth, z):
    return ORIGIN + ACROSS*x + OUT*depth + UP*z


def sack(t, v, lift=0):
    # Front and rear panels curve into the gusset. The canvas is fullest low
    # down and compressed asymmetrically under the mass of the closing flap.
    x = signed(math.sin(t), .72) * (.105 + .008*math.sin(math.pi*v))
    y = signed(math.cos(t), .70) * (.038 + .009*math.sin(math.pi*v))
    bulge = .008*gauss(v-.31,.21)*math.cos(t)**2
    x += .006 * (1-v) - .004 * math.sin(3*t+.7)*math.sin(math.pi*v)
    y += bulge*math.cos(t) + .003*math.sin(4*t+v)*math.sin(math.pi*v)
    z = mix(-.115,.102,v) - .019*(1-v)**3*(.7+.3*math.sin(t)) + .011*x/.11
    y += lift*math.cos(t)
    x += lift*math.sin(t)
    return world(x,y,z)


def frame(cut, center, width, height, cross, along, weight):
    # Rounded, bent rectangular wire with a straight keeper crossbar.
    points = []
    radius = min(width, height)*.18
    for corner, angle in (((width/2-radius,height/2-radius),0),
                          ((-width/2+radius,height/2-radius),math.pi/2),
                          ((-width/2+radius,-height/2+radius),math.pi),
                          ((width/2-radius,-height/2+radius),3*math.pi/2)):
        for i in range(5):
            a = angle + math.pi*.5*i/4
            x = corner[0] + radius*math.cos(a)
            z = corner[1] + radius*math.sin(a)
            points.append(center + cross*x + along*z)
    cut.cord('Brass',points+[points[0]],.00185,weight,6)
    cut.cord('Brass',[center-cross*width*.47,center+cross*width*.47],.00135,weight,6)


def satchel():
    cut = Cut('Cloth_satchel')
    belt = 'pelvis'
    cut.grid('Satchel',54,30,lambda u,v:sack(TAU*u,v),belt,
             lambda u,v:(u*2.85,v*1.34))
    for v in (0,1):
        mid = world(.004,0,-.127 if v==0 else .101)
        cut.grid('Satchel' if v==0 else 'Edge',44,5,
                 lambda u,w:mid.lerp(sack(TAU*u,v),w),belt,
                 lambda u,w:(u*2.8,w*.35),out=(0,0,-1 if v==0 else 1))
    for v in (.055,.943):
        ps = [sack(TAU*i/93,v,.0006) for i in range(94)]
        cut.cord('Satchel',ps,.0019,belt)
        cut.dotted(ps,.00058,belt,.0053,'Seam')
    for a in (-1.56,1.57):
        ps = [sack(a+.076*math.sin(i/43*3),i/43,.0013) for i in range(44)]
        cut.cord('Satchel',ps,.0018,belt)
        cut.dotted(ps,.00060,belt,.0049,'Seam')

    def front_patch(u,v):
        x = mix(-.087,.084,u)
        base = world(x,.044+.009*math.sin(math.pi*u),mix(-.102,.018,v)+.008*x/.1)
        return base, OUT
    pocket(cut,'Satchel',front_patch,belt,pleat=False,width=.169,height=.125)

    def flap(u,v, underside=False):
        x = mix(-.112,.108,u)
        arc = mix(-.32,1.27,v)
        z = .041+.076*math.cos(arc) - .040*v**6 + .011*x/.11
        z += .016*gauss(u-.025,.13)*v**3 + .016*gauss(u-.977,.125)*v**3
        z -= .008*math.sin(2.6*math.pi*u+.6)*v**3
        y = .018+.043*math.sin(arc)+.006*math.sin(math.pi*u)**.7
        y += .004*math.sin(3*math.pi*u+3*v)*v
        x *= .99 - .08*gauss(u-.008,.049)*v**4
        return world(x,y-(.0025 if underside else 0),z-(.0025 if underside else 0))

    cut.grid('Satchel flap',32,16,flap,belt,out=OUT+UP)
    cut.grid('Satchel',32,16,lambda u,v:flap(u,v,True),belt,
             lambda u,v:(u*1.46,v*1.03),out=-OUT-UP)
    for u in (.015,.981):
        ps = [flap(u,i/38) for i in range(39)]
        cut.cord('Satchel',ps,.0022,belt)
        cut.dotted(ps,.00065,belt,.0051,'Seam')
    for v in (.95,.994):
        ps = [flap(i/56,v) for i in range(57)]
        cut.cord('Satchel',ps,.0021 if v>.98 else .0011,belt)
        cut.dotted(ps,.00061,belt,.0049,'Stitch')
        if v>.98:
            cut.frayed(ps,belt)

    for x in (-.065,.055):
        def tab(u,v):
            xx = x+(u-.5)*.018
            z = mix(-.082,.050,v) + .009*x/.11
            depth = .051+.012*gauss(v-.55,.23)+.013*eased((v-.66)/.30)
            return world(xx,depth,z)
        cut.grid('Leather',6,14,tab,belt,lambda u,v:(u*.21,v*.91),out=OUT)
        for u in (.09,.90):
            ps = [tab(u,i/25) for i in range(26)]
            cut.cord('Leather',ps,.0013,belt)
            cut.dotted(ps,.00055,belt,.0049,'Seam')
        p = tab(.5,.39)+OUT*.003
        frame(cut,p,.021,.028,ACROSS,UP,belt)
        cut.dome('Brass',tab(.5,.94)+OUT*.001,ACROSS,UP,OUT,.0036,.0036,.0017,belt)

    for sign in (-1,1):
        def gusset(u,v):
            return world(sign*(.108+.005*math.sin(math.pi*v)),mix(-.026,.027,u),mix(-.066,.047,v)), ACROSS*sign
        pocket(cut,'Satchel',gusset,belt,width=.055,height=.114)
        p=world(sign*.095,-.004,.096)
        frame(cut,p,.024,.026,OUT,UP,belt)
        def bridle(u,v):
            return world(sign*(.091+.008*math.sin(math.pi*v)),mix(-.017,.012,u),mix(.057,.117,v))
        cut.grid('Leather',8,13,bridle,belt,lambda u,v:(u*.24,v*.53),out=ACROSS*sign)

    return cut


def strap():
    cut = Cut('Cloth_shoulder_webbing')
    points = [world(-.093,-.003,.108),vec((.251,.018,1.053)),vec((.193,-.081,1.128))]
    for x,z in [(.151,1.186),(.102,1.237),(.045,1.288),(-.023,1.347),
                (-.089,1.396),(-.146,1.445),(-.164,1.476)]:
        overlap = .014*gauss(x-.102,.078)
        p,n = bodyfront(x,z,.018+overlap)
        points.append(p)
    points += [vec((-.173,-.018,1.483)),vec((-.175,.032,1.469)),vec((-.168,.077,1.455))]
    for x,z in [(-.147,1.419),(-.119,1.375),(-.072,1.307),(-.010,1.236),(.066,1.163),(.103,1.090),(.114,1.060)]:
        rx = interpolate(BODY,z)[0]
        theta = math.pi-math.asin(max(-.99,min(.99,x/rx)))
        p = body(theta,z)+vec((math.sin(theta)*.006,-math.cos(theta)*.016,0))
        p.y = max(p.y,.174-.033*eased((1.415-z)/.10)) if z>1.30 else p.y
        points.append(p)
    points += [vec((.122,.162,1.036)),world(.095,-.003,.108)]
    path = spline(points,5)
    centers = len(path)-1
    frames = []
    for i,p in enumerate(path):
        a = (path[min(centers,i+1)]-path[max(0,i-1)]).normalized()
        ref=vec((p.x*2.5,p.y*6,1.7*eased((p.z-1.385)/.100)))
        if i < 8 or i > centers-8:
            ref=ref.lerp(OUT,.44)
        cross = a.cross(ref).normalized()
        frames.append((cross,cross.cross(a).normalized(),a))

    def web(u,v, inside=False):
        i = round(v*centers)
        cross,n,_ = frames[i]
        width = .030+.004*gauss(v-.43,.15)
        return path[i]+cross*width*(u-.5)+n*(.0016*math.sin(math.pi*u)-(.0023 if inside else 0))

    def weight(p):
        if p.z < 1.040:
            return {'pelvis':1}
        return spine(p)

    cut.grid('Webbing',7,centers,web,weight,lambda u,v:(u*.41,v*16.1))
    cut.grid('Webbing',7,centers,lambda u,v:web(u,v,True),weight,lambda u,v:(u*.41,v*16.1),flip=True)
    for u in (.021,.979):
        ps=[web(u,i/centers) for i in range(centers+1)]
        cut.cord('Webbing',ps,.0012,weight)
        marked = [p+frames[i][1]*.00131 for i,p in enumerate(ps)]
        cut.dotted(marked,.00051,weight,.0042,'Seam')
    i = 22
    across,n,vertical = frames[i]
    frame(cut,path[i]+n*.0031,.034,.034,across,vertical,weight)
    return cut
