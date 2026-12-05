"""Map costume drafts to the original role-specific rest joints."""
from cutting import clamp, eased, interpolate, mix, vec

REFERENCE = {
    'upperarm_l':(.1905,-.0182,1.4113),
    'lowerarm_l':(.3597,-.0160,1.2172),
    'hand_l':(.49724,-.21188,1.08599),
    'thigh_l':(.1111,.0074,.9397),
    'calf_l':(.155,-.0276,.5158),
    'foot_l':(.2029,-.0152,.0732),
    'ball_l':(.207,-.1436,.0084),
    'pelvis':(0,-.0034,.9451),
    'spine_01':(0,.0291,1.0338),
    'spine_02':(0,.0196,1.1052),
    'spine_03':(0,.0281,1.1672),
    'clavicle_l':(.0234,-.0238,1.4414),
    'neck_01':(0,-.0117,1.5175),
}


class Fitter:
    def __init__(self,rig,heavy):
        self.heavy=heavy
        self.current={name:rig.matrix_world @ rig.data.bones[name].head_local for name in REFERENCE}
        self.original={name:vec(coords) for name,coords in REFERENCE.items()}
        self.torso_profile=[(REFERENCE[key][2],self.current[key].z-REFERENCE[key][2])
                            for key in ('pelvis','spine_01','spine_02','spine_03','clavicle_l','neck_01')]
        self.leg_profile=[
            (.112,(self.current['foot_l'].z-self.original['foot_l'].z)*3.1),
            (.516,self.current['calf_l'].z-self.original['calf_l'].z),
            (.940,self.current['thigh_l'].z-self.original['thigh_l'].z),
            (1.035,self.current['spine_01'].z-self.original['spine_01'].z),
        ]

    def torso(self,p):
        dz,=interpolate(self.torso_profile,p.z)
        upper=eased((p.z-1.1)/.27)
        width=(1.093+.045*upper) if self.heavy else (.964+.016*upper)
        depth=1.13 if self.heavy else .97
        return vec((p.x*width,p.y*depth,p.z+dz))

    def arms(self,p):
        side=1 if p.x>0 else -1
        q=vec((abs(p.x),p.y,p.z))
        keys=('upperarm_l','lowerarm_l','hand_l')
        closest=None
        for a,b in zip(keys,keys[1:]):
            start,end=self.original[a],self.original[b]
            segment=end-start
            t=clamp((q-start).dot(segment)/segment.length_squared)
            point=start.lerp(end,t)
            radius=q-point
            distance=radius.length_squared
            if closest is None or distance<closest[0]:
                closest=(distance,self.current[a].lerp(self.current[b],t),radius)
        _, axis, radius=closest
        growth=1.105 if self.heavy else .990
        p=axis+radius*growth
        p.x*=side
        return p

    def legs(self,p):
        side=1 if p.x>0 else -1
        dz,=interpolate(self.leg_profile,p.z)
        ankle_shift=self.current['foot_l'].x-self.original['foot_l'].x
        load=eased((p.z-.22)/.63)
        widen=1+( .127 if self.heavy else -.027)*load
        x=p.x*widen+side*ankle_shift*(1-eased((p.z-.16)/.59))
        y=p.y*(1.119 if self.heavy else .981)
        return vec((x,y,p.z+dz))

    def boots(self,p):
        side=1 if p.x>0 else -1
        center=self.current['foot_l'].x
        width=1.136 if self.heavy else 1.014
        x=side*(center+(abs(p.x)-.202)*width)
        y=p.y*(1.051 if self.heavy else .994)+.002
        z=p.z+.023*eased((p.z-.027)/.17) if self.heavy else p.z
        return vec((x,y,z))
