"""Last, welt, tread, stitched leather quarters, and lacing for both boots."""
import math
from cutting import Cut, TAU, boot, eased, gauss, interpolate, mix, signed, spline, vec

# Cross sections are measured from ankle toward heel and toe.
LAST = [
    (-.231, -.004, .004, .025), (-.225, -.003, .032, .043), (-.208, -.001, .047, .055),
    (-.176, .004, .053, .061), (-.140, .004, .055, .070), (-.113, .002, .050, .088),
    (-.083, .001, .045, .111), (-.048, -.001, .045, .122), (-.012, -.001, .047, .118),
    (.021, .000, .046, .104), (.043, .000, .035, .079), (.055, .000, .005, .036),
]


def outline(side, a, inset=0):
    y = -.091 + .143 * math.cos(a)
    center, width, _ = interpolate(LAST, y)
    cluster = eased(abs(math.sin(a))/.20)
    return vec((side * (.202 + center + math.copysign((width*.99-inset)*cluster, math.sin(a))),
                y, 0))


def upper(side, u, v, lift=0):
    y = mix(-.231, .055, v)
    center, width, top = interpolate(LAST, y)
    arc = math.pi * u
    s = math.sin(arc)
    z = .019 + (top-.019) * s**.83
    z += .0066 * s**1.6 * gauss(y+.114+.025*math.cos(arc), .011)
    z -= .0031 * s**1.6 * gauss(y+.092+.025*math.cos(arc), .010)
    return vec((side*(.202+center+math.cos(arc)*(width+lift)), y, z+lift*s))


def shaft(side, a, v, lift=0):
    s, c = math.sin(a), math.cos(a)
    cx = .202 - .005*v
    ry = mix(.064, .052, v)
    rx = mix(.046, .043, v)
    cy = mix(-.011, -.014, v)
    z0 = .046 - .013 * max(0, -c)
    z1 = .206 - .012 * max(0, -c) + .012 * gauss(a, .74)
    z = mix(z0, z1, v)
    loft = (.0038*gauss(v-.41-.13*s,.089)-.0039*gauss(v-.53-.09*s,.064))
    loft += .0039*gauss(v-.73+.14*s,.074) + .0021*math.sin(3*a+4*v)
    return vec((side*(cx+s*(rx+loft+lift)), cy-c*(ry+loft+lift), z))


def tread(cut, side):
    for row, y in enumerate([-.196, -.163, -.130, -.097, -.028, .005, .034]):
        _, width, _ = interpolate(LAST, y)
        for column in (-1, 0, 1):
            if column == 0 and row in (0, 6):
                continue
            x = side * (.203 + column * width * .63)
            z = -.0114 + .0022*gauss(y+.211,.031)
            wx = .011 if column == 0 else width*.247
            wy = .010 if row in (0,6) else .012

            def lug(u, v):
                angle = TAU*u
                t = mix(.78, 1, eased(v))
                a = signed(math.sin(angle), .56) * wx * t
                b = signed(math.cos(angle), .52) * wy * t
                return x+a, y+b+.35*a*side*column, mix(z, .006, v)

            cut.grid('Outsole', 8, 2, lug, boot, flip=True)
            cut.grid('Outsole', 8, 1,
                     lambda u, v: vec((x, y, z)).lerp(vec(lug(u, 0)), v),
                     boot, out=(0, 0, -1))


def boots():
    cut = Cut('Cloth_boots')
    for side in (-1, 1):
        for material, lo, hi, inset in [('Outsole', -.004, .016, -.002),
                                        ('Heel dust', .014, .024, .001),
                                        ('Leather', .022, .028, .0030)]:
            def welt(u, v):
                a = TAU*u
                p = outline(side, a, inset-.0015*math.sin(math.pi*v))
                p.z = mix(lo, hi, v) + .009*gauss(p.y+.235,.024)
                return p
            cut.grid(material, 48, 3, welt, boot, lambda u, v: (u*2.9, v*.22), flip=side>0)
            if material == 'Heel dust':
                pts = [welt(i/98, .76) for i in range(99)]
                cut.dotted(pts, .00074, boot, .0045, 'Stitch')
        def bottom(u, v):
            p = outline(side, TAU*u, -.0002)
            p.x = mix(side*.202, p.x, v)
            p.y = mix(-.086, p.y, v)
            p.z = -.0038 + .009*gauss(p.y+.235,.024)
            return p
        cut.grid('Outsole', 48, 4, bottom, boot, out=(0, 0, -1))
        tread(cut, side)

        cut.grid('Leather', 34, 36, lambda u,v: upper(side,u,v), boot,
                 lambda u,v: (u*1.45,v*2.67), flip=side>0)
        cut.grid('Leather', 35, 23, lambda u,v: shaft(side,TAU*u,v), boot,
                 lambda u,v: (u*2.44,v*1.23), flip=side<0)
        # Folded toe bumper and stitched cap above the rubber welt.
        def cap(u, v):
            finish = .300 + .035*math.sin(math.pi*u)
            return upper(side, u, mix(.01, finish, v), .0019+.0023*math.sin(math.pi*v))
        cut.grid('Toe cap', 32, 11, cap, boot, flip=side>0)
        for q in (.92, .99):
            ps = [cap(i/55, q) for i in range(56)]
            cut.cord('Heel dust' if q>.96 else 'Leather', ps, .0012, boot)
            cut.dotted(ps, .00065, boot, .0045, 'Seam')
        # Reinforced heel counter tapers around the last and bridges the
        # leather-to-rubber join on a boot with low rear toe spring.
        def counter(u,v):
            a = mix(1.67,4.32,u)
            y = -.013-.065*math.cos(a)
            cx,width,_ = interpolate(LAST,y)
            x = side*(.202+cx+math.copysign(width,math.sin(a)))
            quarter = shaft(side,a,mix(.0,.37,v),.0012)
            base = vec((x,y,.022))
            p = base.lerp(quarter,v)
            p.y += .0040*gauss(u-.5,.37)*math.sin(math.pi*v)
            return p
        cut.grid('Leather',28,12,counter,boot,lambda u,v:(u*1.10,v*.42),out=(0,1,0))
        for v in (.90,.98):
            ps = [counter(i/33,v) for i in range(34)]
            cut.cord('Leather',ps,.0011,boot)
            cut.dotted(ps,.00053,boot,.0042,'Seam')
        for a in (1.78, 4.43):
            ps = [shaft(side, a+.32*math.sin(i/35*2.1), i/35, .0014) for i in range(36)]
            cut.cord('Leather', ps, .0019, boot)
            cut.dotted(ps, .00064, boot, .0046, 'Seam')

        # Laces climb the vamp and then continue over the inset bellows tongue.
        rails = [
            (.023,-.142,.068), (.027,-.126,.081), (.028,-.108,.094),
            (.029,-.091,.108), (.029,-.073,.122), (.028,-.067,.139),
            (.028,-.065,.157), (.026,-.065,.176), (.025,-.065,.194),
        ]
        def lace_rail(u,v, hand):
            j = v*(len(rails)-1)
            k = min(int(j), len(rails)-2)
            a = j-k
            x,y,z = (mix(m,n,a) for m,n in zip(rails[k], rails[k+1]))
            return vec((side*.202+hand*(x+mix(-.010,.012,u)), y-.002*math.sin(math.pi*u), z))

        for hand in (-1, 1):
            cut.grid('Leather', 6, 22, lambda u,v: lace_rail(u,v,hand), boot,
                     lambda u,v: (u*.21,v*1.25), out=(hand*.2,-1,.4))
            for u in (.12,.93):
                ps = [lace_rail(u,i/38,hand) for i in range(39)]
                cut.dotted(ps, .00060, boot, .0048, 'Seam')
            for index in range(len(rails)):
                v = index/(len(rails)-1)
                p = lace_rail(.43,v,hand)
                for radius, material in [(.0043,'Brass'),(.0027,'Edge')]:
                    ps = [p+vec((radius*math.cos(TAU*i/10),-.0018,
                                  radius*math.sin(TAU*i/10))) for i in range(11)]
                    cut.cord(material, ps, .0009, boot, sides=5)

        def tongue(u,v):
            left = lace_rail(.12,v,-1)
            right = lace_rail(.12,v,1)
            p = left.lerp(right,u)
            p.y -= .0015+.0031*math.sin(math.pi*u)
            p.z += .0014*gauss(u-.42,.21)
            return p
        cut.grid('Leather', 10, 22, tongue, boot, lambda u,v:(u*.42,v*1.28), out=(0,-1,.6))
        for index in range(len(rails)-1):
            for hand in (-1,1):
                a = lace_rail(.43,index/(len(rails)-1),hand)
                b = lace_rail(.43,(index+1)/(len(rails)-1),-hand)
                mid = (a+b)*.5 + vec((0,-.0055-.0016*(hand>0),.002))
                cut.cord('Waxed cord', spline([a,mid,b],5), .00130, boot, sides=6)
        for v in (.76,.94):
            ps = [shaft(side,TAU*i/64,v,.0011) for i in range(65)]
            cut.cord('Leather',ps,.0017,boot)
            cut.dotted(ps,.0006,boot,.0044,'Seam')
        def pull(u,v):
            p=shaft(side,math.pi+(u-.5)*.42,mix(.64,.88,v),.0018+.004*math.sin(math.pi*v))
            p.z+=.009*math.sin(math.pi*v)
            return p
        cut.grid('Webbing',8,13,pull,boot,lambda u,v:(u*.19,v*.52),out=(0,1,0))
    return cut
