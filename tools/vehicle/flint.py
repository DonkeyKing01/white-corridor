"""Original low-cabin game art. Run python tools/vehicle/flint.py, then bake.gd -- --flint.

Use the same running animation, occlusion, serial masks and Godot LOD pipeline
as forge.py. Only the three flint meshes are emitted by this build.
"""
from math import atan2, pi

import forge as f
from forge import (Mesh, X, Y, Z, black, box, canvas, chalk, color, crate, cyl,
                   dark, dim, glass, grille, grip, iron, layer, leather, line,
                   loft, norm, origin, pipe, profile, roll, rot, silver,
                   stencil, v, wood)

steel = color("515b5c", .90)
shadow = dim(steel, .69)
trim = dim(steel, 1.31)
ink = color("313839")
ivory = color("e0decc", .70)
rust = color("a24a34", .66)
flax = color("998160", .58)


def falcon(o, right, up, size):
    """Split feather insignia, drawn as cut stencils in the panel plane."""
    def plane(coords, paint):
        points = [o + (right * x + up * y) * size for x, y in coords]
        f.m.face(points, paint)
    for s in (-1, 1):
        for wing in [[(.08, .06), (.48, .34), (1, .37), (.62, .09)],
                     [(.09, -.01), (.52, .008), (.24, -.22), (.065, -.26)]]:
            plane([(s * x, y) for x, y in wing[::-s]], ivory)
    plane([(0, -.65), (.158, -.30), (0, -.10), (-.158, -.30)], rust)
    plane([(0, .09), (.16, .28), (0, .5), (-.16, .28)], ivory)


def stripes(o, right, up, height, width=.138):
    """A wide stripe and narrow companion stripe painted across a folded edge."""
    for a, b in [(-.84, .16), (.48, .78)]:
        left = o + right * (a * width)
        end = o + right * (b * width)
        h = up * height * .5
        f.m.face([left - h, end - h, end + h, left + h], ivory)


def bogies(s):
    f.tracks(s)
    # Uneven lip above the wheels, with a missing trailing panel on one side.
    for j in range(4 if s > 0 else 3):
        z = -1.59 + 1.06 * j
        y = .989 + (.034 if j == 3 else 0.)
        r = rot((.016 if j == 1 else -.008) * s, 0) @ rot(.085*s, 2)
        p = v(1.581 * s, y, z)
        box(p, (.046, .448, 1.035), dim(steel, 1.05 - .08 * (j % 3)), .009, r)
        if f.detail < 2:
            for dz in (-.38, .38):
                a = p + v(.021*s, .159, dz)
                box(a, (.029, .095, .122), shadow, .008)
                cyl(a + .021*s*X, X, .024, .022, trim, 6)
    for j in (-1, 1):
        o = v(s * 1.261, 1.117, j * 2.865)
        r = rot(-j * .39, 0)
        box(o, (.611, .256, .048), shadow, .011, r)
        box(o + Y * .107, (.619, .052, .071), steel, .009)
        for step in [-1, 0, 1]:
            cyl(o + Y * .107 + X * step * .216 + Z * j * .037, Z, .019, .027, trim, 6)
    # Small lidded chests over the track runs.
    for z, length in [(-1.273, .742), (-.39, .951), (.641, 1.028)]:
        o = v(1.432*s, 1.332, z)
        box(o, (.256, .218, length), steel, .016)
        box(o+Y*.109, (.267, .037, length+.012), trim, .007)
        for k in [-1, 1]:
            box(o+v(.132*s, .054, .29*k*length), (.026, .081, .063), iron, .005)
    stripes(v(s*1.610,.98,-1.624), -Z*s,rot(.085*s,2)@Y,.407,.128)
    f.taillight(s)


def foredeck():
    loft([layer(.305,.861,-2.295,2.308,.19),
          layer(.644,1.011,-2.731,2.709,.155),
          layer(1.146,1.015,-2.8,2.748,.141)], shadow)
    loft([layer(1.075,1.405,-2.856,2.736,.173),
          layer(1.188,1.418,-2.788,2.724,.158),
          layer(1.394,1.308,-2.391,2.634,.093),
          layer(1.41,1.287,-2.341,2.595,.083)], steel)
    for s in (-1, 1):
        bogies(s)
        # Paired doors, exposed hinges and ringed running lights.
        p = v(s*.716, 1.426, -2.124)
        box(p, (.638, .042, .386), shadow, .016)
        box(p + Y*.027, (.603, .028, .339), steel, .012)
        grip(p + Y*.045 + Z*.066, X, Y, .154, .014, iron)
        for q in [-1,1]:
            cyl(p+v(q*.167,.038,-.167), X, .034, .14, trim, 8)
        o = v(s*1.252, 1.395, -2.556)
        line(o - Y*.185, o, .045, shadow)
        cyl(o, Z, .115, .161, shadow, 16, .016)
        cyl(o-Z*.086, Z, .093, .023, silver, 16)
        cyl(o-Z*.101, Z, .075, .014, color("d9c692", .17), 14)
        box(o-Z*.108, (.174, .024, .026), iron)
        pipe([o-X*.145-Y*.159, o-X*.145+Y*.136, o+X*.145+Y*.136, o+X*.145-Y*.159], .014, iron)
        for z in (-2.785, 2.734):
            d = -Z if z < 0. else Z
            p = v(s*.751,.757,z)
            box(p, (.235,.201,.164), shadow, .032)
            grip(p+d*.061, X, d*2.38, .142, .032, iron)
    # Weathered linked strip under the nose, bounded by two rails.
    if f.detail < 2:
        for i in range(11):
            o = v((i-5)*.143, .963, -2.813)
            box(o, (.134, .244, .078), iron, .016)
            box(o-Z*.042, (.092,.142,.026), dark, .01)
            box(o-Z*.059, (.096,.036,.015), dim(silver,.74))
        for y in (.827, 1.097):
            box([0,y,-2.854], (1.647,.039,.066), shadow, .01)
    # Two longer painted bands continue over the forward slope.
    up = norm(v(0, .206, .397))
    stripes(v(-.646,1.298,-2.594), -X, up, .444, .159)


def luggage():
    # Open rack, two crossed tie-downs, an oiled canvas roll and a wooden crate.
    box([0,1.426,2.38], [2.366,.063,.637], shadow, .018)
    for x in (-1.144, -.36, .36, 1.144):
        box([x,1.586,2.696], (.039,.356,.034), shadow)
    box([0,1.754,2.692], (2.34,.041,.037), trim)
    for s in (-1,1):
        box([s*1.147,1.753,2.353], (.04,.039,.716), trim)
        box([s*1.146,1.582,2.008], (.039,.365,.034), shadow)
    if f.detail == 2:
        box([-.488,1.64,2.369], (.978,.358,.523), wood)
        cyl([-.47,1.93,2.388], X, .137, .932, flax, 8)
        cyl([.549,1.673,2.397], X, .213, 1.042, canvas, 8)
        return
    crate([-.488,1.64,2.369], .978,.521,.33,-.033)
    roll([-.47,1.93,2.388], X, .932,.137,flax)
    roll([.549,1.673,2.397], X, 1.042,.213,dim(canvas,.83))
    for s in [-1, 1]:
        pipe([[s*1.108,1.454,2.71], [s*.765,1.742,2.711],
              [s*.344,1.828 if s>0 else 1.971,2.513],
              [s*.242,1.893 if s>0 else 2.081,2.371],
              [s*.182,1.82 if s>0 else 1.994,2.265],
              [-s*.087,1.446,2.031]], .014, leather)
    # A pair of differently finished travel cans, one attached to each side.
    for s in (-1,1):
        f.can([1.428*s,1.426,1.742], shadow if s>0 else dim(flax,.81), s*1.55)
        f.can([1.428*s,1.426,2.063], trim, s*1.61)
        box([s*1.523,1.384,1.903], (.029,.058,.666), leather, .009)


def aftdeck():
    for s in [-1, 1]:
        grille([s*.538,1.422,1.604], .974,.786,12)
        box([s*1.142,1.424,1.633], (.183,.052,.875), steel, .013)
        for z in [1.322,1.672,1.953]:
            cyl([s*1.139,1.468,z], Y, .061,.042, shadow,12)
            box([s*1.139,1.499,z], (.084,.022,.031), trim)
        o = v(s*.767, 1.043, 2.756)
        box(o, (.41,.456,.133), shadow, .032)
        cyl(o+Z*.124, Z,.145,.189, iron,16,.021)
        cyl(o+Z*.218, Z,.104,.015,black,16)
        box(o+Y*.201, (.419,.03,.321), steel, .009)
    box([0,.991,2.743], (1.169,.754,.113), steel, .021)
    grille([0,.873,2.808], .962,.317,5,rot(pi/2,0))
    if f.detail < 2:
        box([0,1.174,2.814], (.776,.258,.052), ink, .011)
        falcon(v(-.183,1.187,2.848),X,Y,.169)
        stencil(v(.136,1.181,2.848),X,Y,"32",.194,chalk)
        for s in (-1, 1):
            for y in [.733,.966,1.243]:
                cyl([.531*s,y,2.811], Z,.026,.035, trim,6)
    luggage()


def hull():
    foredeck()
    aftdeck()


def roof():
    # Low circular lid with dark glazed insets and one paired, hinged door.
    o = v(.494,.758,.347)
    profile(o, Y, [(-.014,.361),(.038,.354),(.078,.313),(.139,.313),
                   (.147,.328),(.161,.321)], shadow, 24)
    cyl(o+Y*.18,Y,.309,.04,steel,24,.013)
    cyl(o+Y*.201,Y,.261,.018,dim(steel,1.115),24)
    grip(o+Y*.207,X,Y*.54,.212,.014,iron)
    cyl(o+Y*.178+Z*.27,X,.04,.276,trim,12)
    if f.detail < 2:
        for i in range(8):
            r = rot(pi/4 * i)
            box(o+r@v(0,.101,.304), (.161,.084,.04), trim,.01,r)
            box(o+r@v(0,.103,.326), (.126,.051,.015),glass,R=r)
    o = v(-.478,.78,.367)
    box(o, (.732,.063,.702),shadow,.027)
    for s in (-1,1):
        p = o + v(.169*s,.051,0)
        box(p, (.324,.055,.649),steel,.016)
        grip(p-X*.071*s+Y*.073, Z,Y,.189,.016,iron)
        for k in (-1,1):
            cyl(p + v(.158*s,.019,.19*k),Z,.037,.131,trim,10)
        # Exposed side rails and raised blocks at the leading edge.
        grip([.982*s,.751,.06], Z,Y*1.25,.74,.019,shadow)
        grip([.944*s,.751,.824], Z,Y*1.25,.284,.019,shadow)
        q = v(s*.594,.776,-.724)
        box(q, (.336,.123,.217),shadow,.018)
        box(q+v(0,.021,-.108), (.253,.056,.019),glass)
        box(q+v(0,.073,-.024), (.369,.029,.239),trim,.009)
        for j in range(4):
            cyl([s*.943,.768,-.76+j*.509],Y,.019,.022,trim,6)
    # Narrow skylight and asymmetrical vent.
    grille([-.426,.781,-.329], .454,.247,5)
    cyl([.354,.792,-.312],Y,.16,.059,shadow,20)
    cyl([.354,.846,-.312],Y,.14,.067,steel,20,.019)
    grip([0,.767,.875], X,Y,.481,.017,iron)
    stripes(v(0,.769,.992), X,-Z,.286,.146)


def cabin():
    # The fixed cabin shares the game's upper-mesh material and impact history.
    # Keep a continuous lower sill and steep chamfered shoulders in every LOD.
    loft([layer(.001,1.335,-1.61,1.43,.249),
          layer(.068,1.339,-1.61,1.43,.249),
          layer(.713,1.076,-1.165,1.205,.218),
          layer(.76,1.022,-1.112,1.158,.191)], steel)
    loft([layer(.038,1.356,-1.625,1.447,.259),
          layer(.089,1.35,-1.609,1.437,.261)],shadow)
    for s in (-1,1):
        # Lay insignia, join strips and grab rails directly against the slope.
        r = rot(s*atan2(.263,.645),2)
        n, up = r@X*s, r@Y
        center = v(s*1.2075,.3905,-.227)
        box(center+n*.009, (.032,.546,1.091), dim(ink,1.11),.011,r)
        if f.detail < 2:
            stencil(center+n*.034,-Z*s,up,"32",.416,chalk)
            for h in (-1,1):
                for k in (-1,1):
                    cyl(center+n*.031+up*h*.214+Z*k*.485, n,.023,.023, silver,6)
        falcon(center+n*.013-Z*.742, -Z*s, up, .217)
        stripes(center+n*.011+Z*.749,-Z*s,up,.666,.158)
        grip(center+Z*1.069-up*.017, Z,n*1.72,.34,.021,iron)
        grip(center+Z*1.066+up*.216, Z,n*1.18,.349,.018,shadow)
        for z in (-1.097, .418, .708):
            box(center+Z*z+n*.004, (.032,.626,.033),trim,.008,r)
    # Front applique, asymmetric glass block and wing insignia.
    r = rot(atan2(.445,.645),0)
    n, up = r@(-Z), r@Y
    for s in (-1,1):
        p = v(s*.714,.3905,-1.3875)
        box(p+n*.019,(.438,.553,.057),steel,.013,r)
        for i in (-1,1):
            for j in (-1,1):
                cyl(p+n*.055+up*.221*i+X*.176*j,n,.025,.022,trim,6)
        if s < 0:
            box(p+n*.068+up*.041,(.37,.192,.126),shadow,.027,r)
            box(p+n*.137+up*.061,(.287,.092,.027),glass,.008,r)
            box(p+n*.108+up*.156,(.393,.036,.182),trim,.009,r)
        else:
            falcon(p+n*.054,-X,up,.196)
    loft([layer(.071,.537,-1.718,-1.377,.083),
          layer(.157,.544,-1.722,-1.248,.085),
          layer(.679,.484,-1.553,-1.022,.081),
          layer(.75,.417,-1.488,-.944,.061)],shadow)
    for s in (-1,1):
        for i in range(4):
            cyl([s*(.48-.013*i),.161+.156*i,-1.725+.048*i], Z,.032,.032,trim,6)
    # Rear markings remain legible in the chase camera.
    r = rot(-atan2(.225,.645),0)
    n, up = r@Z,r@Y
    p = v(0,.3905,1.3175)
    box(p+n*.013,(1.233,.502,.042),ink,.011,r)
    if f.detail < 2:
        stencil(p+n*.045+X*.233,X,up,"32",.373,chalk)
    falcon(p+n*.047-X*.303+up*.025,X,up,.234)
    for s in (-1,1):
        stripes(p+X*s*.713+n*.012, X,up,.644,.097)
        for j in (-1,1):
            cyl(p+n*.039+X*s*.568+up*j*.192, n,.019,.023,silver,6)
    roof()


def pivot():
    # Rounded moving cover blending into a narrow, banded silhouette.
    if f.detail == 2:
        profile(origin,-Z,[(.019,.21),(.29,.349),(.516,.297),(.8,.146)],steel,8)
        profile(origin,-Z,[(.767,.125),(2.54,.084),(2.9,.107)],steel,8)
        cyl(-Z*2.912,Z,.08,.016,black,8)
        return
    profile(origin,-Z,[(.019,.21),(.154,.331),(.292,.349),(.463,.322),
                       (.594,.239),(.638,.197)], steel,26,2)
    profile(origin,-Z,[(.568,.236),(.632,.212),(.671,.154),(.817,.146),
                       (.877,.139)], shadow,24)
    profile(origin,-Z,[(.85,.121),(.911,.116),(2.493,.081),(2.534,.096),
                       (2.858,.107),(2.895,.093)],steel,24)
    for z,r,c,w in [(.757,.157,trim,.035), (.874,.148,iron,.029),
                    (1.079,.117,trim,.021), (2.296,.091,ivory,.073),
                    (2.384,.089,ivory,.027), (2.581,.104,shadow,.049),
                    (2.865,.11,iron,.043), (2.903,.093,iron,.018),
                    (2.914,.072,black,.013)]:
        cyl(-Z*z,Z,r,w,c,24)
    for s in [-1,1]:
        cyl([s*.31,0,-.307],X,.122,.094,shadow,16,.017)
        cyl([s*.357,0,-.307],X,.076,.021,steel,12)
        for i in (-1,0,1):
            cyl([s*.099,0,-2.708+i*.074],X,.027,.016,dark,8)


def build():
    # Select the paired wheel layout and the two-digit serial mask.
    f.style = "flint"
    f.enemy = False
    f.metal, f.dk, f.edge = steel,shadow,trim
    parts = [("hull",hull,(0,0,0)), ("turret",cabin,(0,1.38,-.28)),
             ("gun",pivot,(0,1.76,-1.5))]
    for detail in range(3):
        f.detail = detail
        meshes = []
        for _, author, offset in parts:
            f.m = Mesh(offset)
            author()
            meshes.append(f.m)
        f.bake(meshes)
        suffix = f"_lod{detail}" if detail else ""
        for (name,_,_), mesh in zip(parts, meshes):
            mesh.add_letters()
            mesh.export(f.base / f"flint_{name}{suffix}.raw")


if __name__ == "__main__":
    build()
