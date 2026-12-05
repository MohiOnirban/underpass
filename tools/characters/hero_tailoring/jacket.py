"""Unzipped cotton field jacket, knitted layer, sleeves and hood."""
import math
from cutting import *

# Vertical body sections. Front and back drafts differ across breast, belly and shoulder.
BODY=[(.865,.193,.122,.111,-.002),(.878,.198,.127,.116,-.002),(.905,.196,.132,.113,-.002),
      (.965,.194,.145,.121,-.004),(1.035,.180,.147,.119,-.007),(1.10,.179,.142,.115,-.004),
      (1.18,.187,.143,.12,.002),(1.25,.205,.154,.130,.004),(1.325,.213,.162,.139,.004),
      (1.38,.222,.152,.142,.000),(1.41,.227,.143,.133,-.004),(1.442,.211,.122,.117,-.006),
      (1.465,.176,.105,.101,-.012),(1.49,.116,.084,.087,-.014),(1.506,.073,.072,.072,-.017)]


def body(theta,z,under=False):
    c=math.cos(theta);s=math.sin(theta)
    rx,front,back,cy=eased_profile(BODY,z)
    side=abs(s); fro=max(0,c)
    # Recess the shell inside its set-in sleeve. The shoulder cap supplies
    # the outer volume on this arc while the torso retains the chest and back.
    armhole=gauss(z-1.406,.071)*gauss(c,.36)
    rx-=.028*armhole
    dz=(.005*math.sin(3*theta+.23)+.003*math.sin(7*theta-1.0))*eased((1.04-z)/.14)
    if under:
        rx*=.865;front*=.91;back*=.88
        if z>1.455:
            opening=eased((z-1.455)/.051)
            rx=mix(rx,.073,opening)
            front=mix(front,.077,opening)
            back=mix(back,.073,opening)
            dz-=.032*fro**1.5*opening
        folds=.003*(math.sin(6*theta+z*3)+.5*math.sin(13*theta-z*9))
        folds+=.003*gauss(z-(.984+.007*math.cos(3*theta)),.012)
    else:
        # Gravity and diagonal compression under the armpits. Each crease tapers off.
        folds=(.0037*math.sin(7*theta+.67*math.sin(9*z))+
               .0027*math.sin(13*theta-4.4*z)+.0021*math.sin(19*theta+8*z))*eased((1.51-z)/.09)
        for level,tilt,height,at,width in [
            (1.018,.062,.013,1.32,.63),(1.113,-.078,.016,1.50,.52),
            (1.17,-.092,.009,1.68,.40),(1.224,.061,.018,1.73,.56),
            (1.088,.054,.017,-1.54,.47),(1.19,-.096,.015,-1.48,.71),
            (.968,.05,.009,-2.27,.62),(1.301,-.04,.007,2.72,.68),
            (1.018,.10,.008,-2.77,.56),(.967,-.044,.007,.75,.47)]:
            a=angle(theta-at)
            h=level+a*tilt
            folds+=height*.79*gauss(a,width)*(gauss(z-h,.014)-.61*gauss(z-h-.017,.009))
        # A waxed jacket falls in longitudinal creases beside the two open fronts.
        folds+=fro*(.006*gauss(abs(s)-(.40+.05*math.sin(7*z)),.061)-.006*gauss(abs(s)-.49,.056))*gauss(z-1.13,.17)
    y=cy-c*(front if c>=0 else back)
    n=Vector((s,-c,0))
    return Vector((signed(s,.95)*rx,y,z+dz))+n*folds


def coat_weights(p):
    weights = spine(p)
    underarm = .22*eased((abs(p.x)-.131)/.067)*gauss(p.z-1.403,.074)*gauss(p.y+.018,.095)
    if underarm < .001:
        return weights
    weights = {name: weight*(1-underarm) for name,weight in weights.items()}
    weights['upperarm_l' if p.x>0 else 'upperarm_r'] = underarm
    return weights


def opening(z):
    return interpolate([(.865,.245),(.92,.231),(1.04,.166),(1.17,.149),(1.30,.187),(1.385,.254),(1.44,.38),(1.48,.61),(1.506,1.00)],z)[0]


def bodyfront(x,z,lift=0):
    rx=eased_profile(BODY,z)[0]
    theta=math.asin(clamp(x/max(.001,rx),-.997,.997))
    p=body(theta,z)
    n=Vector((math.sin(theta)*.73,-math.cos(theta),.03)).normalized()
    return p+n*lift,n


def torso(cut):
    for mat,under,lo in [('Pullover',True,.881),('Shell',False,.865)]:
        def pos(u,v):
            z=mix(lo,1.506,v)
            g=0 if under else opening(z)
            return body(mix(g,TAU-g,u),z,under)
        cut.grid(mat,58 if not under else 36,47 if not under else 25,pos,coat_weights,
                 lambda u,v:(u*6.2,v*3.6),out=(0,1,0))
    # The ribbing is knitted in three dimensional welts at the neck and waist.
    for end in ('neck','hem'):
        def welt(u,v):
            t=u*TAU; z=mix(1.492,1.507,v) if end=='neck' else mix(.882,.919,v)
            p=body(t,z,True)
            n=Vector((math.sin(t),-math.cos(t),0))
            rib=.0014*math.cos(TAU*u*58)
            return p+n*(.0035+rib+.0017*math.sin(math.pi*v))
        cut.grid('Pullover',176,3,welt,spine,lambda u,v:(u*3.2,v*.18),out=(0,1,0))
        cut.cord('Edge',[welt(i/100,1) for i in range(101)],.0013,spine)
    for side in (-1,1):
        # Turned edge and cotton zipper tape. It follows the actual opening.
        def edge(u,v):
            z=mix(.868,1.505,v);t=side*(opening(z)+u*.102)
            p=body(t,z);n=Vector((math.sin(t),-math.cos(t),0))
            return p+n*(.0028+.0024*math.sin(math.pi*u))
        cut.grid('Shell',3,64,edge,spine,lambda u,v:(u*.12,v*4),out=(0,-1,0))
        sewn=[edge(.93,i/90) for i in range(91)]
        cut.cord('Seam',sewn,.00135,spine)
        cut.dotted(sewn,.00066,spine,.0064)
        tape=[edge(.03,i/95) for i in range(96)]
        cut.cord('Edge',tape,.00225,spine)
        cut.dotted([p+Vector((0,-.001,.0002)) for p in tape],.00130,spine,.0045,'Brass')
        if side > 0:
            p = tape[18]+Vector((0,-.004,0))
            pull = [p+Vector((x,-.002*math.sin(math.pi*i/5),z))
                    for i,(x,z) in enumerate([(0,0),(.003,-.004),(.004,-.012),
                                              (-.002,-.015),(-.004,-.009),(0,0)])]
            cut.cord('Brass',pull,.00130,spine,5)
        # Breast pockets with pointed flaps, and lower storm pockets.
        for chest in [True,False]:
            def patch(u,v,flap=False):
                if chest:
                    x=mix(.066,.173,u);z=mix(1.214,1.326,v)
                    if flap: z=mix(1.302-.012*(1-abs(2*u-1)),1.341,v)
                else:
                    x=mix(.092,.180,u);z=mix(.912,1.045,v)
                    if flap: z=mix(1.026-.010*(1-abs(2*u-1)),1.062,v)
                z+=.013*(u-.5)
                x+=.004*(1-v)+.003*math.sin(math.pi*v)
                return bodyfront(side*x,z,.002+(.011 if flap else 0))
            pocket(cut,'Shell pocket',patch,spine,pleat=chest)
            pocket(cut,'Shell pocket',lambda u,v:patch(u,v,True),spine,flap=True,snaps=[(.50,.39)])
        # Half-back shoulder yoke and side panel seams.
        for kind in ['side','back','hem']:
            if kind=='side':
                pts=[body(side*(1.73+.07*math.sin(i/40*2.4)),mix(.873,1.37,i/40)) for i in range(41)]
            elif kind=='back':
                pts=[body(side*mix(1.46,math.pi,i/42),1.397-.047*(i/42)**.83) for i in range(43)]
            else:
                pts=[body(side*mix(opening(.887),math.pi,i/60),.887) for i in range(61)]
            cut.cord('Shell',pts,.00182,spine)
            cut.dotted([p+Vector((side*.0007,0,.00085)) for p in pts],.00060,spine,pitch=.0054,mat='Stitch')
            if kind=='hem':
                cut.frayed(pts,spine)
    # Subtle raised upper-back yoke, bounded by its own stitched seam.
    def yoke(u,v):
        t=mix(1.38,TAU-1.38,u)
        z0=1.35+.046*(abs(u-.5)*2)**1.2
        z=mix(z0,1.50,v)
        n=Vector((math.sin(t),-math.cos(t),0))
        return body(t,z)+n*(.0016+.001*math.sin(math.pi*v))
    cut.grid('Shell',34,9,yoke,coat_weights,lambda u,v:(u*2.7,v*.95),out=(0,1,0))


def sleeve(side):
    shoulder=Vector((side*.166,-.013,1.422))
    elbow=Vector((side*.360,-.016,1.217))
    wrist=Vector((side*.497,-.214,1.084))
    path=[
        (0,side*.104,-.017,1.446),(.085,side*.142,-.017,1.421),
        (.17,side*.190,-.018,1.391),(.31,side*.274,-.019,1.332),
        (.45,side*.329,-.033,1.256),(.52,side*.359,-.045,1.224),
        (.62,side*.390,-.065,1.189),(.79,side*.441,-.132,1.139),(1,*wrist)]
    profile=[
        (0,.033,.055),(.066,.045,.066),(.15,.055,.074),(.23,.061,.075),
        (.39,.062,.069),(.48,.065,.069),(.55,.067,.066),(.62,.065,.061),
        (.71,.062,.056),(.84,.051,.051),(.935,.044,.041),(1,.037,.034)]
    sec='l' if side>0 else 'r'
    def weights(p):
        upper=(elbow-shoulder).normalized()
        lower=(wrist-elbow).normalized()
        axial=(p-elbow).dot((upper+lower).normalized())
        if axial>-.118:
            return blend('upperarm_'+sec,'lowerarm_'+sec,eased((axial+.112)/.224))
        cog=(p-shoulder).dot(upper)
        return blend('clavicle_'+sec,'upperarm_'+sec,eased((cog+.051)/.157))
    def tube(t,q):
        ctr=Vector(eased_profile(path,q))
        along=Vector(eased_profile(path,min(1,q+.015)))-Vector(eased_profile(path,max(0,q-.015)))
        along.normalize()
        b=(Y-along*along.dot(Y)).normalized()
        a=along.cross(b).normalized()*side
        outward=a*math.cos(t)+b*math.sin(t)
        ra,rb=eased_profile(profile,q)
        dr=.0016*math.sin(5*t+5*q)+.0016*math.sin(3*t-3*q)
        # Short fabric folds radiate from the compressed inside elbow and the
        # facing at the cuff. Their crests end before crossing the sleeve.
        for start,bias,where,lift in [(.43,.093,-1.28,.0028),(.47,-.083,-.75,.0033),
                                     (.55,.054,1.84,.0035),(.63,-.099,2.00,.0025),
                                     (.73,-.095,-1.38,.003),(.79,.068,.63,.0037),
                                     (.894,.056,2.05,.0028),(.956,-.038,-.70,.003)]:
            at=angle(t-where-.22*side)
            offset=q-start-bias*at
            dr+=lift*gauss(at,.63)*(gauss(offset,.010)-.44*gauss(offset-.016,.008))

        for pos,slant,thick,off in [(.40,.09,.0045,.3),(.50,-.067,.0055,.5),(.582,.105,.0075,2.7),
                                      (.70,-.065,.007,2.33),(.86,.071,.007,-.47),(.93,-.035,.006,-1.2),
                                      (.31,-.084,.004,-1.52)]:
            axial=q-pos-slant*math.sin(t+off)
            band = gauss(angle(t-off),.86) + .24*gauss(angle(t-off-math.pi),.55)
            dr+=thick*(gauss(axial,.021)-.49*gauss(axial-.027,.014))*band
        return ctr+a*math.cos(t)*ra+b*math.sin(t)*rb+outward*dr
    return tube,weights


def sleeves(cut):
    for side in [-1,1]:
        arm,w=sleeve(side)
        cut.grid('Shell',36,46,lambda u,v:arm(TAU*u,v),w,lambda u,v:(u*2.55,v*3.2),flip=side>0)
        # A separate barrel cuff is faced, turned, edge-stitched and buttoned.
        def cuff(u,v):
            t=u*TAU;q=mix(.91,1.0,v)
            p=arm(t,q);ctr=(arm(t+math.pi,q)+p)*.5
            return p+(p-ctr).normalized()*(.0025+.0015*math.sin(math.pi*v))
        cut.grid('Shell',34,5,cuff,w,lambda u,v:(u*1.7,v*.38),flip=side>0)
        def inner_cuff(u,v):
            t = TAU*u
            p = arm(t,1)
            ctr = (arm(t+math.pi,1)+p)*.5
            along = (ctr-(arm(t,.97)+arm(t+math.pi,.97))*.5).normalized()
            return ctr+(p-ctr)*(.76+.019*math.cos(32*t)) + along*mix(-.013,.004,v)
        cut.grid('Pullover',64,4,inner_cuff,w,lambda u,v:(u*1.13,v*.14),flip=side>0)
        for v in [.05,.96]:
            pts=[cuff(i/60,v) for i in range(61)]
            cut.cord('Edge' if v>.9 else 'Shell',pts,.0017,w)
            stitches = [p+(p-cuff((i/60+.5)%1,v)).normalized()*.00182
                        for i,p in enumerate(pts)]
            cut.dotted(stitches,.00058,w,.0051,'Stitch')
            if v>.90:
                cut.frayed(pts,w)
        for t in [.78,3.55]:
            pts=[arm(t+.13*math.sin(2.7*q/56),q/56) for q in range(57)]
            cut.cord('Shell',pts,.00165,w)
            seam = [p+(p-arm(t+math.pi+.13*math.sin(2.7*q/56),q/56)).normalized()*.0018
                    for q,p in enumerate(pts)]
            cut.dotted(seam,.00053,w,.0055,'Seam')
        p=cuff(.12,.53);a=(cuff(.121,.53)-p).normalized();b=(cuff(.12,.535)-p).normalized()
        n=(p-cuff(.62,.53)).normalized()
        cut.dome('Brass',p+n*.001,a,b,n,.0049,.0049,.0024,w)
        pts=[arm(TAU*i/80,.171+.038*math.sin(TAU*i/80+.6)) for i in range(81)]
        cut.cord('Shell',pts,.00167,w)
        stitch = []
        for i,p in enumerate(pts):
            t=TAU*i/80
            q=.171+.038*math.sin(t+.6)
            stitch.append(p+(p-arm(t+math.pi,q)).normalized()*.00186)
        cut.dotted(stitch,.00053,w,.0054,'Stitch')


def hood(cut):
    # Two joined hood halves, collapsed behind the neck. The hood's face edge
    # rolls outward before the shell doubles back down in heavy diagonal folds.
    def wrap(u,v):
        t=mix(.80,TAU-.80,u);s=math.sin(t);c=math.cos(t)
        back=(1-c)/2
        shape=[(0,.080,.081,1.507),(.09,.085,.099,1.527),(.16,.095,.112,1.535),
             (.25,.112,.131,1.518),(.37,.125,.158,1.500),(.52,.149,.181,1.478),
             (.64,.153,.186,1.458),(.76,.149,.181,1.447),(.84,.138,.166,1.450),
             (.94,.127,.151,1.445),(1,.123,.142,1.443)]
        a,b,z=eased_profile(shape,v)
        sag=back**.91*(.006+.106*eased((v-.18)/.82))
        # Low corners are carried by the jacket; the rear center sags farthest.
        folds=(.0038*math.sin(3*t+.8)+.0026*math.sin(7*t-6*v))*math.sin(math.pi*v)
        diag=v-(.49+.085*math.sin(2*t-.6)+.052*math.sin(3*t+.5))
        diag2=v-(.79-.071*math.cos(1.7*t-.9))
        r=(.008*gauss(diag,.052)-.005*gauss(diag-.069,.04)+.008*gauss(diag2,.045))*back
        for center,phase,loft in [(.28,1.1,.0032),(.38,2.2,.0036),(.57,-1.4,.0034),(.67,.8,.0042),(.87,1.7,.0032)]:
            wave=v-center-.046*math.sin(1.5*t+phase)
            r+=loft*back*(gauss(wave,.026)-.70*gauss(wave-.035,.017))*gauss(angle(t-phase-1.86),1.15)
        y=-.011-c*(b+r) + .016*math.sin(math.pi*v)*back
        z-=sag+.046*(max(c,0)**1.1)*(.85+.15*v)
        z+=folds+.005*math.sin(3*t+v)*v
        return Vector((s*(a+r)+.005*math.sin(math.pi*v)*back,y,z+folds))
    cut.grid('Hood',58,34,wrap,spine,lambda u,v:(u*3.2,v*1.15),out=(0,1,0))
    cut.grid('Hood',45,17,lambda u,v:wrap(u,v)-Vector((0,.003,.003)),spine,
             lambda u,v:(u*3.2,v*1.15),out=(0,-1,0))
    for v in [.145,.19,.99]:
        pts=[wrap(i/90,v) for i in range(91)]
        cut.cord('Hood',pts,.0027 if v<.2 else .0022,spine)
        if v!=.145: cut.dotted(pts,.00064,spine,.0068)
    pts=[wrap(.5+.007*math.sin(i/36*3.9),i/36)+Vector((0,.001,0)) for i in range(37)]
    cut.cord('Hood',pts,.0029,spine);cut.dotted(pts,.0008,spine,.0068)
    # High collar points frame the throat separately from the soft hood.
    for side in [-1,1]:
        def collar(u,v):
            t=side*mix(.52,2.62,u)
            base=body(t,mix(1.378,1.462,math.sin(u*math.pi*.62)**.70))
            tip=Vector((side*(.071+.036*math.sin(math.pi*u)),-.008-.091*math.cos(abs(t)),1.488+.027*math.sin(math.pi*u)))
            tip.z+=.021*gauss(u-.185,.095)-.024*gauss(u,.065)
            n=Vector((math.sin(t),-math.cos(t),0))
            return base.lerp(tip,v)+n*.005*math.sin(math.pi*v)
        cut.grid('Shell',24,10,collar,spine,lambda u,v:(u*1.09,v*.60),out=(side,-.2,0))
        lip=[collar(i/38,1) for i in range(39)]
        cut.cord('Shell',lip,.0026,spine);cut.dotted(lip,.00067,spine,.0058)
