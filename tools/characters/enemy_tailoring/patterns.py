"""Original role-specific combat costume patterns in canonical bind space."""
import math

from boots import outline, shaft, tread, upper
from cutting import Cut, TAU, boot, clamp, eased, gauss, leg, mix, spline, vec
from jacket import body, bodyfront, coat_weights, sleeve
from trousers import trouser


def stitch(cut, points, weights, outward, material='Seam', pitch=.009):
    line = [p + outward(p)*.0011 for p in points]
    cut.dotted(line, .00064, weights, max(.0085,pitch), material)


def pocket(cut,material,shape,weights,flap=False,pleat=False,snaps=(),width=.1,height=.11):
    def patch(u,v):
        p,n=shape(u,v)
        face=(math.sin(math.pi*u)*math.sin(math.pi*v))**.63
        fold=.0044*gauss(u-.41,.072)-.0029*gauss(u-.51,.052) if pleat else 0
        lift=.0014+face*(.011 if not flap else .006+ .002*gauss(v-.13,.15))
        return p+n*(lift+face*fold)
    _,n=shape(.5,.5)
    cut.grid(material,11,8,patch,weights,lambda u,v:(u*width/.126,v*height/.126),out=n)
    border=[(u/10,.053) for u in range(1,10)]
    border += [(.95,v/9) for v in range(1,9)]
    border += [(u/10,.947) for u in range(9,0,-1)]
    border += [(.05,v/9) for v in range(8,0,-1)]
    p=[patch(u,v)+shape(u,v)[1]*.00114 for u,v in border]
    cut.cord(material,p+[p[0]],.00107,weights,3)
    seam=[patch(u,v)+shape(u,v)[1]*.0024 for u,v in border]
    stitch(cut,seam+[seam[0]],weights,lambda point:vec((0,0,0)),pitch=.010)
    for u,v in snaps:
        p=patch(u,v)
        _,n=shape(u,v)
        a=(patch(u+.015,v)-p).normalized()
        b=n.cross(a).normalized()
        cut.dome('Hardware',p+n*.0009,a,b,n,.0048,.0048,.0025,weights,8)


def radius(p):
    return vec((p.x*2.0, p.y, 0)).normalized()


def opening(z):
    return .10 + .49*eased((z-1.289)/.21)


def tracks(cut, heavy):
    # The two front edges frame a crewneck. The field jacket's front is
    # substantially narrower than the older shoulder-to-waist sling costume.
    if heavy:
        bottom=.910
    else:
        bottom=.880

    def knit(u,v):
        return body(TAU*u,mix(bottom+.009,1.507,v),True)
    cut.grid('Knit',26,17,knit,coat_weights,lambda u,v:(u*4.4,v*3.2),out=(0,1,0))
    for side in (-1,1):
        def front(u,v):
            z=mix(bottom,1.505,v)
            t=side*mix(opening(z),math.pi,u)
            p=body(t,z)
            # Vertical easing off the chest patch and the front hem.
            channel = .003*gauss(t-side*.46,.16)*gauss(z-1.15,.18)
            return p+vec((math.sin(t),-math.cos(t),0))*channel
        cut.grid('Jacket',34,31,front,coat_weights,lambda u,v:(u*3.5,v*3.3),flip=side<0)
        ps=[front(.01,i/39) for i in range(40)]
        cut.cord('Knit',ps,.0019,coat_weights,4)
        stitch(cut,ps,coat_weights,lambda p:vec((0,-1,0)),'Hardware',.0063)
        for at in (.02,.045):
            hem=[front(i/30,at) for i in range(31)]
            if at<.03:
                cut.cord('Jacket',hem,.0014,coat_weights,4)
            stitch(cut,hem,coat_weights,radius)
        seam=[front(.55,i/29) for i in range(30)]
        cut.cord('Jacket',seam,.0012,coat_weights,4)
        stitch(cut,seam,coat_weights,radius)
        if not heavy:
            def chest(u,v,flap=False):
                x=side*mix(.077,.179,u)
                z=mix(1.230,1.339,v) if not flap else mix(1.313-.012*math.sin(math.pi*u),1.352,v)
                z+=.009*(u-.5)
                return bodyfront(x,z,.002+(.008 if flap else 0))
            pocket(cut,'Jacket',chest,coat_weights,pleat=True,width=.086,height=.107)
            pocket(cut,'Jacket',lambda u,v:chest(u,v,True),coat_weights,flap=True,snaps=[(.56,.41)],
                   width=.088,height=.039)

    if heavy:
        padded_collar(cut)
    else:
        scarf(cut)


def scarf(cut):
    # A short woven neck wrap, open at the top and gathered into the neckline.
    def wrap(u,v):
        t=TAU*u
        center=-.012
        z=mix(1.461,1.538,v)-.026*max(0,math.cos(t))**1.4
        z+=.007*math.sin(t+.7)+.004*math.sin(4*t+2*v)
        roll=.004*math.cos(v*8+t)+.003*gauss(v-.18,.07)
        ax=mix(.096,.073,v)+roll
        ay=mix(.089,.074,v)+roll
        return vec((math.sin(t)*ax,center-math.cos(t)*ay,z))
    cut.grid('Scarf',36,11,wrap,coat_weights,lambda u,v:(u*2.9,v*.47),out=(0,1,0))
    for v in (.16,.52,.85):
        cut.cord('Scarf',[wrap(i/43,v) for i in range(44)],.0023,coat_weights,4)
    drop=[wrap(i/42,.04) for i in range(25)]
    cut.frayed(drop,coat_weights)


def padded_collar(cut):
    def collar(u,v):
        t=mix(.58,TAU-.58,u)
        outer=(.006*math.sin(math.pi*v)+.007*math.sin(t*2)*v)
        x=math.sin(t)*mix(.142,.087,v)
        y=-.013-math.cos(t)*mix(.133,.080,v)
        z=mix(1.454,1.548,v)-.036*max(0,math.cos(t))**1.2
        z+=.008*math.sin(t+.7)*v
        return vec((x+math.sin(t)*outer,y-math.cos(t)*outer,z))
    cut.grid('Armor',34,9,collar,coat_weights,lambda u,v:(u*2.3,v*.49),out=(0,1,0))
    cut.grid('Knit',28,6,lambda u,v:collar(u,v)-vec((0,0,.003)),coat_weights,
             lambda u,v:(u*2.3,v*.49),out=(0,-1,0))
    for v in (.91,.99):
        ps=[collar(i/54,v) for i in range(55)]
        cut.cord('Knit' if v>.95 else 'Armor',ps,.00135,coat_weights)
        stitch(cut,ps,coat_weights,lambda p:vec((0,0,1)),pitch=.006)


def arms(heavy):
    cut=Cut('Cloth_sleeves')
    for side in (-1,1):
        tube,weights=sleeve(side)
        def p(t,q,lift=0):
            point=tube(t,q)
            center=(point+tube(t+math.pi,q))*.5
            return point+(point-center).normalized()*lift
        cut.grid('Jacket',31,35,lambda u,v:p(TAU*u,v),weights,
                 lambda u,v:(u*3.8,v*2.8),flip=side>0)
        for v in (.165,.938,.994):
            def cross(u):
                t=TAU*u
                q=v+.027*math.sin(t+.4) if v<.2 else v
                return p(t,q,.0008)
            seam=[cross(i/42) for i in range(43)]
            cut.cord('Jacket',seam,.00146,weights)
            stitch(cut,seam,weights,radius,pitch=.007)
        def cuff(t,q):
            return p(t,q,-.009)+vec((side,0,-.4))*.003
        cut.grid('Knit',28,4,lambda u,v:cuff(TAU*u,mix(.961,1,v)),weights,
                 lambda u,v:(u*1.9,v*.27),flip=side>0)

        if side>0:
            def band(u,v):
                t=TAU*u
                start=.306+.015*math.sin(t-.43)+.013*math.sin(2*t+.5)
                end=.482+.017*math.sin(t+.9)+.008*math.sin(3*t)
                q=mix(start,end,v)
                lift=.0025+.0017*math.sin(math.pi*v)**.63
                lift+=.0015*gauss(v-.22-.14*math.sin(t+.4),.14)
                return p(t,q,lift)
            cut.grid('Red',30,13,band,weights,lambda u,v:(u*3.1,v*.44),flip=side>0)
            for v in (.07,.96):
                seam=[band(i/47,v) for i in range(48)]
                cut.cord('Red',seam,.0014,weights)
                stitch(cut,seam,weights,radius,'Seam',.0077)
                if v>.9:
                    cut.frayed(seam,weights)

        if heavy:
            # Padded caps have fabric-bound edges and leave the elbow free.
            def shell(u,v):
                t=mix(-1.28,1.37,u)
                lower=.19+.112*math.sin(math.pi*u)**.7
                q=mix(.120,lower,v)
                profile=math.sin(math.pi*u)**.67*math.sin(math.pi*v)**.59
                return p(t,q,.0027+.013*profile)
            cut.grid('Armor',17,11,shell,weights,lambda u,v:(u*.98,v*.51),flip=side>0)
            for v in (.10,.92):
                seam=[shell(i/30,v) for i in range(31)]
                cut.cord('Knit',seam,.0019,weights)
                stitch(cut,seam,weights,radius)
    return cut


def kit(cut, heavy):
    lift=.0
    if heavy:
        # Main vest mesh interrupted at the sides so the rib cage can deform.
        def carrier(u,v):
            t=mix(-1.30,1.30,u)
            low=.942+.027*abs(u-.5)*2
            high=1.368+.029*math.sin(math.pi*u)
            z=mix(low,high,v)
            p=body(t,z)
            n=vec((math.sin(t),-math.cos(t),0))
            face=.012+.012*math.sin(math.pi*u)**.6*math.sin(math.pi*v)**.78
            return p+n*face
        cut.grid('Armor',28,18,carrier,coat_weights,lambda u,v:(u*2.35,v*2.48),out=(0,-1,0))
        for v in (.05,.27,.49,.72,.93):
            points=[carrier(i/29,v) for i in range(30)]
            cut.cord('Knit',points,.0019,coat_weights)
            stitch(cut,points,coat_weights,lambda p:vec((0,-1,0)))
        # Rear padding follows the rib cage and stops short of the collar.
        def back(u,v):
            cutback=.115*(1-math.sin(math.pi*v)**.38)
            t=mix(2.00+cutback,TAU-2.00-cutback,u)
            z=mix(.973,1.405,v)-.022*abs(u-.5)*2
            p=body(t,z)
            return p+vec((math.sin(t),-math.cos(t),0))*(.009+.010*math.sin(math.pi*u)*math.sin(math.pi*v))
        cut.grid('Armor',24,16,back,coat_weights,lambda u,v:(u*2.0,v*2.31),out=(0,1,0))
        lift=.017
    def belt(u,v):
        t=TAU*u
        z=mix(.947 if heavy else .950,.978 if heavy else .980,v)
        z+=.009*math.sin(t-.41)
        base=body(t,z)
        n=vec((math.sin(t),-math.cos(t),0))
        return base+n*((.019 if heavy else .014)+.0012*math.sin(math.pi*v))
    cut.grid('Webbing',45,5,belt,coat_weights,lambda u,v:(u*7.4,v*.36),out=(0,1,0))
    for v in (.09,.89):
        edge=[belt(i/55,v) for i in range(56)]
        stitch(cut,edge,coat_weights,radius,pitch=.010)
    buckle=belt(0,.48)+vec((0,-.002,0))
    left,right=.016,.016
    points=[buckle+vec((x,-.002,z)) for x,z in [(-left,-.010),(right,-.010),
                                                  (right,.010),(-left,.010),(-left,-.010)]]
    cut.cord('Hardware',points,.00155,coat_weights,4)
    cut.cord('Hardware',[buckle+vec((-.014,-.002,0)),buckle+vec((.014,-.002,0))],.00115,coat_weights,4)
    for side in (-1,1):
        def harness(u,v):
            band_width=.046 if heavy else .034
            x=side*(.128+band_width*(u-.5))
            # A continuous strap rises on the chest and lays across the yoke.
            if v<.42:
                z=mix(.949,1.459,v/.42)
                point,n=bodyfront(x,z,.031 if heavy else .013)
                return point
            if v<.57:
                t=(v-.42)/.15
                return vec((x,mix(-.070,.071,t),1.465+.018*math.sin(math.pi*t)))
            z=mix(1.459,.960,(v-.57)/.43)
            a=math.pi-math.asin(clamp(x/(.195 if z<1.442 else .21),-.98,.98))
            point=body(a,z)
            point.y+=.029 if heavy else .014
            return point
        cut.grid('Webbing',4,33,harness,coat_weights,lambda u,v:(u*.35,v*8.5),flip=side<0)
        for u in (.06,.94):
            points=[harness(u,i/34) for i in range(35)]
            stitch(cut,points,coat_weights,radius,pitch=.006)
        for index in range(2):
            def cargo(u,v,flap=False):
                lo=.023+index*(.083 if heavy else .082)
                hi=lo+(.074 if heavy else .067)
                x=side*mix(lo,hi,u)
                z=mix(.949,.993 if not heavy else 1.001,v)
                z+=v*.087+index*.032
                if flap:
                    z=mix(1.046 if heavy else 1.050,1.092 if heavy else 1.092,v)
                    z+=index*.032-.013*math.sin(math.pi*u)*(1-v)
                return bodyfront(x,z,lift+.015+(.013 if flap else 0))
            pocket(cut,'Webbing',cargo,coat_weights,pleat=False,width=.076,height=.126)
            pocket(cut,'Webbing',lambda u,v:cargo(u,v,True),coat_weights,flap=True,
                   snaps=[(.52,.39)],width=.078,height=.038)


def slacks(heavy):
    cut=Cut('Cloth_cargos')
    for side in (-1,1):
        hem=.122 if heavy else .137
        def panel(u,v):
            t=TAU*u
            z=mix(hem+.010*math.sin(t+side*.45),1.012,v)
            return trouser(side,t,z)[0]
        cut.grid('Pants',37,56,panel,leg,lambda u,v:(u*3.5,v*5.4),flip=side<0)
        for theta in (3.23,.045):
            seam=[trouser(side,theta+.06*math.sin(i/44*2.8),mix(hem,.987,i/44),.0010)[0] for i in range(45)]
            cut.cord('Pants',seam,.00145,leg)
            stitch(cut,seam,leg,radius,pitch=.0077)
        for v in (.009,.029):
            seam=[panel(i/41,v) for i in range(42)]
            cut.cord('Pants',seam,.00145,leg)
            stitch(cut,seam,leg,radius,pitch=.0067)
        def cargo(u,v,flap=False):
            t=mix(2.14,4.04,u)+.12*(1-v)
            z=mix(.578,.746,v)+.010*math.sin(math.pi*u)+.013*(u-.5)
            if flap:
                t=mix(2.10,4.14,u)
                z=mix(.724-.010*math.sin(math.pi*u),.778,v)+.013*(u-.5)
            return trouser(side,t,z,.003+(.011 if flap else 0))
        pocket(cut,'Pants',cargo,leg,pleat=True,width=.152,height=.169)
        pocket(cut,'Pants',lambda u,v:cargo(u,v,True),leg,flap=True,snaps=[(.50,.48)],width=.158,height=.050)

        if heavy:
            def pad(u,v):
                # Oval and bevel in the actual fabric coordinates. The sewn
                # flex layer under the cap covers the whole bent knee.
                rx=math.sin(math.pi*v)**.29
                t=1.48+(1.34*u-.67)*rx
                z=mix(.439,.594,v)
                loft=.006+.013*math.sin(math.pi*u)**.77*math.sin(math.pi*v)**.65
                return trouser(side,t,z,loft)[0]
            cut.grid('Armor',18,14,pad,leg,lambda u,v:(u*.68,v*.93),out=(0,-1,0))
            outline_pts=[pad(.06,i/29) for i in range(30)]+[pad(.94,1-i/29) for i in range(1,30)]
            outline_pts.append(outline_pts[0])
            cut.cord('Pants',outline_pts,.0021,leg)
            stitch(cut,outline_pts,leg,lambda p:vec((0,-1,0)))
            for v in (.15,.82):
                points=[pad(i/22,v) for i in range(23)]
                cut.cord('Knit',points,.0010,leg)
    return cut


def footwear(heavy):
    cut=Cut('Cloth_boots')
    for side in (-1,1):
        for material,z0,z1,lip in [('Sole',-.0034,.017,-.0005),('Leather',.017,.025,.0028)]:
            def rand(u,v):
                p=outline(side,TAU*u,lip)
                p.z=mix(z0,z1,v)+.008*gauss(p.y+.235,.024)
                return p
            cut.grid(material,45,3,rand,boot,lambda u,v:(u*3.0,v*.17),flip=side>0)
            if material=='Leather':
                ps=[rand(i/39,.5) for i in range(40)]
                stitch(cut,ps,boot,radius,pitch=.008)
        def sole(u,v):
            p=outline(side,TAU*u,.000)
            p.x=mix(side*.202,p.x,v)
            p.y=mix(-.091,p.y,v)
            p.z=-.0032+.008*gauss(p.y+.235,.024)
            return p
        cut.grid('Sole',39,3,sole,boot,out=(0,0,-1))
        tread(cut,side)
        cut.grid('Leather',24,25,lambda u,v:upper(side,u,v),boot,
                 lambda u,v:(u*1.3,v*2.1),flip=side>0)
        cut.grid('Leather',28,20,lambda u,v:shaft(side,TAU*u,v),boot,
                 lambda u,v:(u*2.31,v*1.16),flip=side<0)
        # A fitted heel counter hides the curved join around the soft shaft.
        def counter(u,v):
            a=mix(1.84,4.39,u)
            outer=shaft(side,a,.34,.0018)
            low=shaft(side,a,0,.0012)
            low.z=.0215
            point=low.lerp(outer,v)
            point.y+=.0025*math.sin(math.pi*u)*math.sin(math.pi*v)
            return point
        cut.grid('Leather',21,8,counter,boot,lambda u,v:(u*.90,v*.39),out=(0,1,0))
        ps=[counter(i/32,.93) for i in range(33)]
        stitch(cut,ps,boot,lambda p:vec((0,1,0)),pitch=.0087)
        for v in (.31,.34):
            ps=[upper(side,i/27,v,.0015) for i in range(28)]
            cut.cord('Leather',ps,.0015,boot)
            stitch(cut,ps,boot,lambda p:vec((0,-.2,1)).normalized(),pitch=.007)
        for v in (.42,.86):
            ps=[shaft(side,TAU*i/41,v,.0019) for i in range(42)]
            if v>.8:
                cut.cord('Leather',ps,.0014,boot)
            stitch(cut,ps,boot,radius,pitch=.008)
        stations=[(-.145,.069),(-.123,.084),(-.103,.093),(-.086,.108),
                  (-.075,.124),(-.067,.143),(-.064,.164),(-.060,.185)]
        def lace_rail(u,v,hand):
            s=v*(len(stations)-1)
            i=min(int(s),len(stations)-2)
            y=mix(stations[i][0],stations[i+1][0],s-i)
            z=mix(stations[i][1],stations[i+1][1],s-i)
            return vec((side*.202+hand*mix(.018,.038,u),y-.002,z))
        for hand in (-1,1):
            cut.grid('Leather',5,22,lambda u,v:lace_rail(u,v,hand),boot,
                     lambda u,v:(u*.24,v*1.1),out=(0,-1,.7))
            for k in range(len(stations)):
                p=lace_rail(.43,k/(len(stations)-1),hand)
                eyelet=[p+vec((.0034*math.cos(TAU*i/8),-.0017,.0034*math.sin(TAU*i/8))) for i in range(9)]
                cut.cord('Hardware',eyelet,.00093,boot,4)
                if k<len(stations)-1:
                    q=lace_rail(.43,(k+1)/(len(stations)-1),-hand)
                    middle=(p+q)*.5+vec((0,-.0056,.0034))
                    cut.cord('Laces',spline([p,middle,q],3),.00125,boot,4)
    return cut
