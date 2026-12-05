"""Relaxed cargo trousers cut in two fronts, backs, and a pressed waistband."""
import math
from cutting import Cut, TAU, angle, clamp, eased, eased_profile, gauss, leg, mix, pocket, vec

PROFILE = [
    (.103, .202, -.021, .062, .074), (.126, .198, -.020, .068, .074),
    (.182, .192, -.019, .063, .075), (.247, .187, -.016, .064, .073),
    (.345, .175, -.027, .065, .073), (.444, .163, -.030, .062, .065),
    (.520, .151, -.034, .066, .066), (.599, .143, -.025, .070, .074),
    (.696, .130, -.016, .078, .087), (.767, .120, -.009, .086, .100),
    (.813, .105, -.001, .105, .102), (.874, .100, -.003, .100, .106),
    (.940, .099, -.007, .093, .104), (1.011, .090, -.011, .086, .096),
]

# Height, angle, diagonal tension, short and long radius, and fold loft.
FOLDS = [
    (.128, 1.1, -.026, .009, .92, .010), (.146, 4.12, .033, .009, .99, .012),
    (.173, 2.15, -.036, .012, .92, .016), (.204, 3.42, .043, .012, .77, .012),
    (.208, .88, .036, .011, .68, .010), (.246, 1.31, -.052, .012, .92, .016),
    (.273, 4.28, -.035, .016, .72, .010), (.325, 1.47, -.030, .015, .65, .008),
    (.447, 5.24, .034, .013, .59, .009), (.486, 4.09, -.043, .018, .76, .016),
    (.506, .89, .041, .013, .62, .014), (.536, 1.71, -.052, .016, .76, .018),
    (.568, 4.46, -.037, .013, .64, .013), (.600, .75, .043, .015, .63, .011),
    (.726, .82, .049, .024, .75, .008), (.779, 5.12, -.044, .019, .63, .011),
    (.823, 1.57, .034, .017, .48, .011), (.872, 5.19, .052, .016, .73, .010),
    (.119, 2.32, .019, .006, .62, .006), (.165, 5.10, .022, .007, .58, .007),
    (.183, .78, .023, .007, .43, .005), (.225, 2.33, -.014, .008, .67, .006),
    (.489, 1.39, .026, .008, .62, .006), (.55, 5.72, .034, .007, .37, .006),
]


def trouser(side, t, z, lift=0):
    xc, cy, rx, ry = eased_profile(PROFILE, z)
    rise = eased((z - .778) / .095)
    x = mix(xc - rx * math.cos(t), 2 * rx * math.sin(t / 2), rise)
    y = cy - ry * mix(math.sin(t), math.cos(t / 2), rise)
    n = vec((-side*math.cos(t), -math.sin(t), 0)).lerp(
        vec((side*math.sin(t/2), -math.cos(t/2), 0)), rise).normalized()
    loft = .002 * math.sin(3*t + 7*z + .6*side)
    for index, (level, center, tilt, thin, spread, height) in enumerate(FOLDS):
        offset = angle(t - center - .17 * side * math.sin(index * 1.21))
        dz = z - level - offset * tilt - side * .007 * math.cos(index * 2.14)
        loft += height * (.74 if z < .25 else .84) * gauss(offset, spread) * (gauss(dz, thin) - .63 * gauss(dz+thin*1.37, thin*.71))
    # The rise is sewn at the two center edges. Creases stop before the join.
    if rise > 0:
        loft *= mix(1, eased(min(t, TAU-t)/.21), rise)
    return vec((side*x, y, z)) + n * (loft+lift), n


def trousers():
    cut = Cut('Cloth_cargos')
    for side in (-1, 1):
        def panel(u, v):
            t = TAU * u
            # Small, asymmetric break where the hem settles onto each boot.
            hem = .107 + .009 * math.sin(t - .6) + .004 * side * math.cos(2*t)
            return trouser(side, t, mix(hem, 1.011, v))[0]

        cut.grid('Trousers', 46, 79, panel, leg,
                 lambda u, v: (u * 3.31, v * 5.68), flip=side < 0)
        for t in (.025, 3.26):
            def sewn(z):
                return trouser(side, t + .065 * math.sin((z-.11)*5), z, .00095)[0]
            pts = [sewn(mix(.12, .995, i/85)) for i in range(86)]
            cut.cord('Trousers', pts, .00163, leg)
            cut.dotted(pts, .00052, leg, .0058, 'Seam')
        for v in (.002, .021):
            pts = [panel(i/80, v) for i in range(81)]
            cut.cord('Trousers', pts, .0019 if v < .01 else .00135, leg)
            if v > .01:
                cut.dotted(pts, .00060, leg, .0052, 'Stitch')
            if v < .01:
                cut.frayed(pts,leg)

        def cargo(u, v, flap=False):
            t = mix(2.27-.13*v, 4.01+.13*v, u)
            z = mix(.588 + .013*abs(u-.47)**1.8 + .006*math.sin(2*math.pi*u), .755, v)
            if flap:
                z = mix(.737 - .012 * math.sin(math.pi*u)**.72 + .009*gauss(u-.03,.10), .787, v)
                t = mix(2.15, 4.19, u)
            z += .018 * (u - .5) + side * .003
            t += .12 * (1-v)
            return trouser(side, t, z, .003 + (.011 if flap else 0))

        place = pocket(cut, 'Cargo pocket', cargo, leg, pleat=True, width=.150, height=.166)
        crease = [place(.544+.029*math.sin(i/20*2.6),.08+i*.031) for i in range(21)]
        cut.cord('Trousers', crease, .00125, leg)
        cut.dotted(crease, .00045, leg, .0055, 'Seam')
        pocket(cut, 'Cargo pocket', lambda u, v: cargo(u, v, True), leg,
               flap=True, snaps=[(.506, .41)], width=.156, height=.055)

        # Diagonal hand pocket, double-stitched against the outside seam.
        for offset in (0, .013):
            points = [trouser(side, mix(1.08, 2.57, i/32)+offset,
                              mix(.960, .835, i/32), .0015)[0] for i in range(33)]
            cut.cord('Edge' if offset == 0 else 'Trousers', points, .0015, leg)
            cut.dotted(points, .00052, leg, .0051, 'Seam')

        for t in (.68, 2.22, 4.09, 5.48):
            def loop(u, v):
                lift = .003 + .004 * math.sin(math.pi*v)**.7
                return trouser(side, t + (u-.5)*.17, mix(.969, 1.010, v), lift)[0]
            cut.grid('Trousers', 4, 9, loop, leg, flip=side < 0)
            for u in (.12, .88):
                cut.dotted([loop(u, i/12) for i in range(13)], .00052, leg, .0055, 'Seam')
        cut.grid('Trousers', 44, 3, lambda u, v: trouser(side, TAU*u, mix(.965, 1.011, v), .0023)[0],
                 leg, lambda u, v: (u*3.31, v*.30), flip=side < 0)
    return cut
