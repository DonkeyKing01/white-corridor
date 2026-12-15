"""Original theatre variants. Geometry is in game coordinates.

Run python tools/vehicle/columns.py, then run bake.gd -- --columns.
Named arguments select individual variants for local art iteration.
"""
import sys
from math import cos, pi, sin

import numpy as np

import forge as f
from forge import (Mesh, X, Y, Z, black, box, can, canvas, chalk, color, crate,
                   cyl, dark, dim, glass, grille, grip, iron, layer, leather,
                   line, loft, norm, origin, pipe, profile, roll, rot, rubber,
                   silver, stencil, v, wood)

NAMES = {
    # Base enamel, width of upper silhouette, forward and rear limits.
    "thorn": ("535c40", 1.158, -1.04, 1.42),
    "swift": ("706c4c", 1.15, -1.065, 1.315),
    "reed":  ("75643c", .915, -.982, 1.222),
    "dune":  ("9e8055", .944, -.961, 1.221),
    "iris":  ("506262", .977, -1.034, 1.218),
}
ink = color("333833", .47)
red = color("c43523", .67)
blue = color("314e7e", .69)
saffron = color("f1b03d", .72)
white = color("efe8d5", .71)
canvas2 = color("788271", .58)
rust = color("694331", .34)


def patch(o, u, t, w, h, paint):
    dx, dy = u*w*.5, t*h*.5
    f.m.face([o-dx-dy, o+dx-dy, o+dx+dy, o-dx+dy], paint)


def emblem(o, right, up, r):
    """Painted emblems have no draw call or texture of their own."""
    n = np.cross(right, up)
    if name == "thorn":
        for i, c in enumerate([white, red, white]):
            patch(o + (i-1)*right*r*.65, right, up, r*.65, r*1.37, c)
    elif name == "swift":
        for side in (-1, 1):
            a = (up + right*side) * .7071
            b = (right - up*side) * .7071
            for j in (-1, 1):
                patch(o+a*j*r*.74, b, a, r*1.58, r*.32, saffron)
    elif name == "reed":
        patch(o, right, up, 1.92*r, 1.38*r, white)
        cyl(o+n*.009, n, r*.536, .016, red, 24)
    elif name == "dune":
        patch(o, right, up, 1.88*r, 1.29*r, red)
        for i in (-1, 1):
            patch(o+right*(i*.356*r)+n*.007, right, up, .244*r, 1.295*r, white)
    elif name == "iris":
        for i, c in enumerate([red, white, blue]):
            cyl(o+n*i*.006, n, r*(1-i*.332), .008, c, 24)


def bolt(o, n, r=.019):
    if not f.detail:
        cyl(o, n, r, r*1.2, edge, 6)


def mould(rows, paint, power=.785, soft=True):
    # Cross sections range from a rounded rectangle to a near ellipse.
    sides = (32, 16, 12)[f.detail]
    theta = np.arange(sides) * 2*pi / sides
    x = np.sign(np.cos(theta))*abs(np.cos(theta))**power
    z = np.sign(np.sin(theta))*abs(np.sin(theta))**power
    rings = []
    for y, width, front, back in rows:
        rings.append(np.column_stack([width*x, np.full(sides,y), (back+front)*.5 + z*(back-front)*.5]))
    loft(rings, paint, 2 if soft else False)


def bundled(o, axis, length, radius, paint):
    if not f.detail:
        roll(o, axis, length, radius, paint)
    else:
        cyl(o, axis, radius, length, paint, 10)
        if f.detail == 1:
            for s in (-1,1):
                cyl(o + s*axis*length*.326, axis, radius*1.028, length*.066, leather, 10)


def running(s):
    # A narrow line of bogies, five large wheels, a paired rocker assembly
    # and a shrouded wheel train give the families distinct moving profiles.
    x = s*1.255
    lift = .385 if name == "thorn" else 0.
    f.tracks(s, running_only=True, lift=lift, links=(82,66,46)[f.detail])
    for z in (-2.48, 2.48):
        y = .715+lift*.64
        f.wheel(x, y, z, .3+lift*.145, s, True)
        line([x,y,z], [s*.845,.825,z*.86], .171, shadow, 10)
    if name not in ("thorn","swift","iris"):
        for z in [-1.51,0.,1.51]:
            f.wheel(x,.891,z,.134,s,False,2)
            line([x,.891,z],[x-s*.35,.891,z],.077,shadow)
    count, r = {"thorn":(10,.192), "swift":(5,.433), "reed":(6,.338),
                "dune":(8,.233), "iris":(8,.255)}[name]
    for j in range(count):
        z = -1.856 + j*3.712/(count-1)
        if name == "dune":
            z += .016 if j%2 == 0 else -.016
        y = .101+r
        if f.detail == 2:
            f.m.motion = (y,z,r,0)
            cyl([x,y,z],X,r,.395,rubber,8)
            cyl([x+s*.211,y,z],X,r*.79,.03,metal,8)
            f.m.motion = (0,0,0,0)
        else:
            f.wheel(x,y,z,r,s,False,2 if name in ("iris","thorn") else 0)
        line([x-s*.213,y,z],[s*.944,.68,z+.113],.088,shadow)
        if name in ("dune","iris","reed"):
            shift = .229 if j%2==0 else -.229
            line([s*1.49,y,z],[s*1.49,.693,z+shift],.059,metal,6)
            cyl([s*1.52,y,z],X,.069,.062,edge,8)
            if j%2==0:
                box([s*1.46,.745,z+shift],(.183,.166,.361),shadow,.031)
                cyl([s*1.548,.75,z+shift],X,.066,.051,edge,8)
        if name == "thorn":
            box([s*1.428,.513,z],(.163,.422,.194),shadow,.037)
            cyl([s*1.505,y,z],X,.07,.081,edge,8)
            box([s*1.53,.579,z],(.04,.174,.108),metal,.012)
    if name == "thorn":
        box([s*1.281,1.024,0],(.464,.814,4.603),shadow,.053)
        box([s*1.261,1.561,0],(.618,.082,5.142),metal,.022)
        for q in (-1,1):
            box([s*1.264,1.442,q*2.668],(.616,.069,.378),metal,.013,rot(.552*q,0))
        for j in range(7):
            z = (j-3)*.632
            p = v(s*1.53,1.042,z)
            box(p, (.11,.721,.621), dim(metal,.89+.07*(j%3)), .018)
            if j != 3:
                for side in (-1,1):
                    bolt(p+v(.06*s,.262,.229*side),X,.022)
                    bolt(p+v(.06*s,-.227,.229*side),X,.022)
        o = v(s*1.583,1.119,0)
        box(o, (.062,.766,.823),shadow,.026)
        box(o+X*s*.032,(.039,.684,.743),metal,.014)
        box(o+X*s*.067+Y*.159,(.087,.106,.329),shadow,.016)
        grip(o+X*s*.064-Y*.041, Z,X*s,.184,.017,iron)
        for k in (-1,1):
            cyl(o+v(.053*s,-.121,k*.368),Y,.043,.186,trim,8)
            emblem(v(s*1.6,1.057,k*1.89),-Z*s,Y,.233)
        return
    box([x,1.167,0],(.602,.07,5.689),metal,.017)
    box([s*1.551,1.185,.003],(.046,.103,5.571),edge,.009)
    for h in (-1,1):
        box([x,1.052,h*2.859],(.611,.299,.044),shadow,.016,rot(-h*.43,0))
    if name == "swift":
        for j in (-1,1):
            p = v(s*1.381,1.367,j*1.071)
            box(p,(.332,.358,1.917),metal,.027)
            box(p+Y*.184,(.349,.046,1.933),trim,.011)
            for k in (-1,1):
                box(p+v(s*.166,.09,.619*k),(.044,.133,.074),iron,.009)
        emblem(v(s*1.563,1.365,-1.353),-Z*s,Y,.138)
    elif name == "iris":
        for j in range(5):
            o = v(s*1.565,.942,(j-2)*.881)
            box(o,(.071,.601,.871), dim(metal,1.08-.055*(j%2)),.021)
            grip(o+v(.037*s,.153,0),Z,X*s,.247,.019,shadow)
            for k in (-1,1):
                bolt(o+v(.039*s,-.215,.352*k),X,.026)
        emblem(v(s*1.612,.905,-1.76),-Z*s,Y,.191)
    else:
        for j in range(6):
            z = -2.145+.852*j
            line([s*1.51,1.216,z],[s*1.119,1.444,z+.116],.024,edge,6)
        if name == "reed":
            # Curved luggage lids and faded canvas packs over the tracks.
            for z in (1.24,2.196):
                o = v(s*1.323,1.412,z)
                cyl(o,Z,.203,.869,shadow,18,.012)
                for h in (-1,1):
                    cyl(o+Z*h*.303,Z,.209,.064,iron,14)
                    cyl(o+Z*h*.441,Z,.189,.025,edge,16)
            bundled(v(s*1.346,1.392,-.409),Z,1.886,.152,canvas2)
        else:
            box([s*1.391,1.303,-.439],(.322,.194,2.301),shadow,.024)
            for z in (.203,-1.103):
                box([s*1.387,1.418,z],(.337,.049,.884),metal,.012)
                grip([s*1.397,1.447,z],Z,Y,.172,.013,iron)
            for z in (1.205,1.561,1.917):
                can([s*1.352,1.405,z],dim(metal,.89),s*1.559)


def hull():
    loft([layer(.298,.855,-2.36,2.302,.206),layer(.573,.989,-2.759,2.741,.108),
          layer(1.208,1.018,-2.807,2.748,.115)],shadow)
    if name == "iris":
        mould([(1.097,1.421,-2.868,2.77),(1.291,1.416,-2.846,2.746),
               (1.604,1.166,-2.333,2.564),(1.642,1.071,-2.263,2.472)],metal,.29)
    elif name == "thorn":
        loft([layer(1.036,1.149,-2.785,2.714,.089),layer(1.574,1.093,-2.641,2.655,.099),
              layer(1.635,1.062,-2.591,2.588,.098)],metal)
    elif name == "swift":
        loft([layer(1.065,1.318,-2.814,2.778,.12),layer(1.209,1.313,-2.759,2.742,.116),
              layer(1.601,1.267,-2.506,2.658,.103),layer(1.641,1.225,-2.475,2.612,.087)],metal)
    elif name == "reed":
        loft([layer(1.043,1.371,-2.87,2.731,.139),layer(1.57,1.063,-2.291,2.536,.22),
              layer(1.639,1.007,-2.198,2.476,.221)],metal)
    else:
        loft([layer(1.084,1.281,-2.768,2.715,.148),layer(1.59,1.148,-2.501,2.603,.163),
              layer(1.637,1.095,-2.449,2.546,.174)],metal)
    cyl([0,1.626,-.28],Y,min(.992,width*.903),.143,shadow,38,.026)
    for s in (-1,1):
        running(s)
        f.taillight(s)
        # Rear lids, grilles, trim and a pair of small polished lamps.
        grille([s*.493,1.65,1.653],.856,1.04,13)
        for z in [-2.774,2.734]:
            p = v(s*.739,.729,z)
            box(p,(.226,.202,.217),shadow,.036)
            grip(p+Z*.076*np.sign(z),X,Z*2.47*np.sign(z),.134,.032,iron)
        for z in (1.217,1.968):
            cyl([s*.944,1.665,z],Y,.071,.069,shadow,12)
            box([s*.944,1.714,z],(.088,.033,.039),edge)
        lamp = v(s*(.868 if name=="thorn" else 1.246),
                 1.464 if name=="thorn" else 1.439,-2.715 if name=="thorn" else -2.504)
        line(lamp-Y*.227,lamp,.041,shadow)
        cyl(lamp,Z,.116,.173,shadow,16,.014)
        cyl(lamp-Z*.094,Z,.094,.025,silver,16)
        cyl(lamp-Z*.109,Z,.076,.014,color("e3cea3",.17),16)
        box(lamp-Z*.126,(.167,.014,.024),iron)
        if name!="thorn":
            pipe([lamp-X*.145-Y*.194,lamp-X*.145+Y*.136,
                  lamp+X*.145+Y*.136,lamp+X*.145-Y*.194],.014,iron)
        p = v(s*.768,1.123,2.754)
        box(p,(.334,.383,.151),shadow,.044)
        cyl(p+Z*.071,Z,.143,.201,iron,16,.017)
        cyl(p+Z*.17,Z,.093,.029,black,16)
    nose = {"thorn":-2.621, "swift":-2.549, "reed":-2.321, "dune":-2.537, "iris":-2.347}[name]
    for k in (-1,1):
        o = v(k*.507,1.557,nose)
        if name in ("reed","iris"):
            cyl(o+Y*.04+Z*.238,Y,.263,.164,shadow,18,.032)
            cyl(o+Y*.134+Z*.238,Y,.241,.065,metal,18,.025)
            grip(o+Y*.169+Z*.251,X,Y,.177,.015,iron)
        else:
            box(o+Z*.163,(.611,.232,.428),metal,.031)
            box(o+Z*.155+Y*.121,(.637,.029,.443),trim,.011)
            grip(o+Z*.227+Y*.143,X,Y,.197,.017,iron)
        box(o+Y*.013,(.377,.131,.213),shadow,.017)
        box(o+v(0,.029,-.112),(.292,.046,.012),glass)
        box(o+v(0,.091,-.033),(.409,.026,.232),edge,.008)
    for i in range(11):
        bolt(v((i-5)*.168,.67,-2.778),Z,.026)
    box([0,.991,-2.814],(1.468,.187,.077),shadow,.018)
    for i in range(9):
        p = v(.153*(i-4),1.003,-2.889)
        box(p,(.134,.233,.094),iron,.016)
        box(p-Z*.049,(.096,.166,.014),dark)
    box([0,1.08,2.764],(1.222,.712,.129),shadow,.032)
    grille([0,.965,2.824],1.076,.331,6,rot(pi/2,0))
    emblem(v(-.289,1.285,2.842),X,Y,.122)
    if f.detail < 2:
        stencil(v(.12,1.286,2.843),X,Y,"32",.18,chalk)
    luggage()


def luggage():
    box([0,1.65,2.419], (2.137,.076,.612),shadow,.019)
    if name=="thorn":
        box([0,1.82,2.391],(1.846,.278,.507),metal,.036)
        box([0,1.966,2.391],(1.906,.052,.543),trim,.013)
        bundled(v(-.328,2.118,2.408),X,1.024,.132,canvas)
        for s in (-1,1):
            grip([s*.843,1.826,2.642],Y,Z,.162,.013,iron)
    elif name=="swift":
        crate([-.493,1.838,2.401],.934,.509,.289,-.035)
        for i in range(3):
            can([.229+i*.314,1.883,2.446],dim(metal,1.+i*.104),.037*(i-1))
        bundled(v(-.498,2.118,2.376),X,.877,.125,canvas2)
    elif name=="reed":
        bundled(v(.11,1.911,2.411),X,1.682,.227,dim(canvas,.87))
        bundled(v(-.274,2.217,2.397),X,.822,.113,canvas2)
    elif name=="dune":
        crate([.457,1.842,2.408],.917,.485,.278,-.037)
        crate([-.493,1.851,2.408],.833,.491,.296,.027)
        bundled(v(.476,2.105,2.393),X,.791,.112,dim(canvas,1.15))
    else:
        bundled(v(-.47,1.837,2.382),X,.998,.148,canvas2)
        for i in (0,1):
            cyl([.479,1.81+.137*i,2.407],Y,.285,.13,rubber,22,.02)
        cyl([.479,2.03,2.407],Y,.222,.043,metal,18)
        cyl([.479,2.068,2.407],Y,.084,.053,iron,12)
    for s in [-1,1]:
        for x in (.374,.981):
            box([s*x,1.769,2.732],(.038,.258,.039),shadow)
        pipe([[s*.985,1.706,2.759],[s*.623,1.829,2.727],
              [s*.417,1.896,2.678],[s*.233,1.895,2.709]],.016,leather)
    box([0,1.89,2.729],(2.025,.042,.039),edge)


def hatch(o, r, raised=False):
    if raised:
        profile(o,Y,[(-.034,1.13*r),(.052,1.08*r),(.087,.978*r),(.179,.978*r),
                     (.198,1.03*r),(.213,.955*r)],shadow,26)
        for j in range(8):
            a = rot(j*pi/4)
            p = o+a@v(0,.131,r*.971)
            box(p,(r*.512,.091,.045),edge,.009,a)
            box(p+a@v(0,.003,.02),(r*.345,.045,.023),glass,R=a)
        o = o+Y*.21
    cyl(o+Y*.022,Y,r,.071,shadow,24,.017)
    cyl(o+Y*.073,Y,.916*r,.044,metal,24,.016)
    grip(o+Y*.095-Z*r*.15,X,Y,.18,.017,iron)
    cyl(o+Y*.071+Z*r*.828,X,.041,r*.89,edge,10)
    if f.detail==0:
        for j in range(8):
            bolt(o+v(sin(j*pi/4)*r*.76,.093,cos(j*pi/4)*r*.76),Y,.013)


def roof():
    if name == "thorn":
        hatch(v(.375,.865,.083),.326,True)
        hatch(v(-.452,.865,.24),.299)
        box([0,.75,1.234],(1.36,.307,.455),shadow,.034)
        box([0,.914,1.227],(1.39,.041,.47),trim,.012)
        bundled(v(-.04,1.047,1.229),X,1.168,.139,canvas2)
        for s in (-1,1):
            grip([s*.746,.796,.633],Z,Y*2.14,.445,.021,iron)
            cyl([s*.684,.876,-.255],Y,.137,.112,metal,16,.025)
    elif name == "swift":
        hatch(v(.453,.873,.223),.319,True)
        o = v(-.371,.875,.213)
        box(o+Y*.027,(.691,.067,.756),shadow,.017)
        for k in (-1,1):
            p = o+v(k*.171,.079,0)
            box(p,(.323,.052,.709),metal,.013)
            grip(p-X*k*.087+Y*.029,Z,Y,.171,.014,iron)
            cyl(p+X*k*.142,Z,.041,.331,edge,10)
        grille([0,.903,.951],1.069,.352,5)
        for s in (-1,1):
            grip([s*.924,.874,.806],Z,Y,.313,.018,shadow)
            cyl([s*.846,.922,-.362],Y,.121,.112,shadow,16,.012)
    elif name == "reed":
        hatch(v(.118,.851,.188),.331,True)
        # A fine ring above the roof carried by six little brackets.
        arc = [v(.904*sin(j*pi/16), .978, .175+1.054*cos(j*pi/16)) for j in range(-11,12)]
        if f.detail < 2:
            pipe(arc,.022,iron,8)
            for j in [0,4,8,14,18,22]:
                p = arc[j]
                base = p*v(.757,1.,.746)-Y*.265
                line(p,base,.021,trim,8)
                cyl(p,Y,.034,.059,shadow,8)
        cyl([-.429,.859,-.153],Y,.153,.154,shadow,16,.016)
        cyl([-.429,.957,-.153],Y,.163,.039,metal,18,.011)
    elif name == "dune":
        o = v(.052,.875,.079)
        box(o,(1.221,.072,.943),shadow,.028)
        for s in (-1,1):
            p = o+v(.304*s,.053,0)
            box(p,(.575,.057,.87),metal,.018)
            grip(p+Y*.034-X*.124*s,Z,Y,.178,.014,iron)
            cyl(p+X*.274*s,Z,.043,.362,edge,10)
            for i in range(5):
                bolt(p+v(s*.222,.035,.172*(i-2)),Y,.019)
        cyl([-.182,.893,.771],Y,.149,.122,shadow,16,.027)
        cyl([-.182,.96,.771],Y,.151,.041,trim,16,.011)
    else:
        o = v(.023,.799,.135)
        profile(o,Y,[(-.025,.397),(.081,.392),(.154,.326),(.283,.312),
                     (.358,.255),(.38,.208),(.396,.139)],metal,26,2)
        cyl(o+Y*.204,Y,.321,.097,shadow,22)
        for i in range(6):
            a = rot(i*pi/3)
            box(o+a@v(0,.205,.317),(.157,.062,.032),glass,.008,a)
        grip(o+Y*.396,X,Y,.161,.013,iron)
        for s in (-1,1):
            cyl([s*.483,.814,.136],Y,.118,.109,shadow,12,.02)
    for sign in (-1,1):
        p = v(sign*.379,.886,-.566)
        box(p,(.263,.134,.145),shadow,.018)
        box(p+v(0,.012,-.07),(.172,.067,.019),glass)
        box(p+v(0,.076,-.022),(.303,.028,.164),trim,.008)


def turret():
    cyl([0,.092,0],Y,width*.834,.141,shadow,36,.028)
    if name == "thorn":
        mould([(.084,.977,-.876,1.256),(.179,width,front,back),
               (.697,1.141,-1.031,1.391),(.807,1.072,-.943,1.223),
               (.865,.986,-.855,1.162)],metal,.385)
    elif name == "swift":
        loft([layer(.084,width-.043,front+.039,back-.039,.188),
              layer(.127,width,front,back,.211),layer(.832,width,front,back,.211),
              layer(.882,width-.049,front+.049,back-.049,.194)],metal)
    elif name == "reed":
        mould([(.082,.783,-.823,1.107),(.147,width,front,back),
               (.329,.91,-.967,1.215),(.779,.776,-.813,1.045),
               (.85,.704,-.762,.98)],metal,.661,False)
    elif name == "dune":
        loft([layer(.079,.892,-.899,1.149,.308),layer(.138,width,front,back,.307),
              layer(.816,.859,-.874,1.132,.278),layer(.88,.789,-.819,1.084,.256)],metal)
    else:
        mould([(.074,.791,-.85,1.049),(.163,.936,-.997,1.192),
               (.368,width,front,back),(.612,.921,-.979,1.181),
               (.777,.747,-.787,.999),(.846,.64,-.733,.892)],metal,.789)
    for s in (-1,1):
        # The side badge fits a clean panel between the forward and rear seams.
        angle = {"thorn":.033,"swift":0.,"reed":.248,"dune":.126,"iris":.141}[name]
        radius = {"thorn":1.133,"swift":1.161,"reed":.844,"dune":.909,"iris":.914}[name]
        a = rot(s*angle,2)
        n, up = a@X*s, a@Y
        right = -Z*s
        p = v(s*radius,.481,.116)
        deep = .189 if name in ("iris","reed") else .079
        length = 1.061 if name in ("iris","reed","dune") else 1.268
        box(p,(deep,.512,length),dim(metal,.761),.016,a)
        face = p + n*(deep*.5+.009)
        emblem(face-right*length*.286,right,up,length*.153)
        if f.detail < 2:
            stencil(face+right*length*.147,right,up,"32",length*.301,chalk)
        for k in (-1,1):
            for j in (-1,1):
                bolt(face+up*.207*k+Z*(length*.456*j),n,.018)
        if name == "thorn":
            for z in (-.653,.882):
                grip([s*1.088,.475,z],Y,X*s*2.09,.216,.017,iron)
        elif name == "swift":
            for z in (-.783, .976):
                box([s*1.167,.474,z],(.073,.711,.143),trim,.014)
                for j in range(4):
                    bolt(v(s*1.206,.211+.17*j,z),X,.036)
            grip([s*1.127,.767,-.161],Z,X*s*1.91,.424,.018,shadow)
        elif name == "reed":
            for j in range(5):
                bolt(v(s*.905,.21,-.325+.222*j),X)
        elif name == "dune":
            for j in range(8):
                bolt(v(s*.946,.171,-.526+.185*j),X,.027)
                bolt(v(s*.865,.775,-.496+.171*j),X,.024)
        else:
            grip([s*.818,.583,.629],Y,X*s*2.09,.179,.022,shadow)
    # Raised back plate keeps the number visible in a chase camera.
    depth = .223 if name in ("iris","reed") else .116
    rear = back-.02
    p = v(0,.434,rear)
    box(p,(1.003,.408,depth),dim(metal,.747),.031)
    face = p + Z*(depth*.5+.011)
    emblem(face-X*.269,X,Y,.167)
    if f.detail < 2:
        stencil(face+X*.153,X,Y,"32",.303,chalk)
    for s in (-1,1):
        grip([s*.406,.337,rear+depth*.427],Y,Z,.159,.014,iron)
    if name == "swift":
        box([0,.473,-1.059],(1.45,.659,.243),shadow,.034)
        for s in (-1,1):
            for i in range(4):
                bolt(v(s*.635,.236+.151*i,-1.185),Z,.04)
    else:
        box([0,.442,-.898],(1.163,.672,.353),shadow,.069)
        for s in (-1,1):
            for i in range(3):
                bolt(v(s*.491,.295+.156*i,-1.076),Z,.031)
    roof()


def barrel():
    if f.detail == 2:
        profile(origin,-Z,[(.038,.236),(.195,.312),(.58,.197),(.73,.147)],metal,8)
        profile(origin,-Z,[(.718,.113),(2.68,.083),(2.885,.096)],metal,8)
        cyl(-Z*2.901,Z,.074,.027,black,8)
        return
    size = {"thorn":1.075,"swift":1.,"reed":.792,"dune":.817,"iris":.873}[name]
    if name in ("thorn","iris"):
        profile(origin,-Z,[(.03,.268),(.198,.336),(.348,.306),(.593,.204)],metal,26,2)
        cyl([0,0,-.216],X,.234,.852,metal,20,.053)
    elif name == "swift":
        box([0,.013,-.25],(.914,.569,.414),metal,.038)
        for j in (-1,1):
            for s in (-1,1):
                bolt(v(s*.361,j*.188,-.459),Z,.034)
    else:
        cyl([0,0,-.173],X,.279,.813,metal,20,.044)
        box([0,0,-.276],(.517,.437,.337),metal,.06)
    profile(origin,-Z,[(.374,.219),(.591,.204),(.63,.166),(.815,.127)],shadow,22)
    profile(origin,-Z,[(.787,.121*size),(.954,.119*size),(2.588,.079*size),
                       (2.649,.096*size),(2.885,.096*size)],metal,24)
    for z, r, c in [(.729,.157,trim),(.817,.131,iron),(2.646,.099*size,shadow),
                    (2.886,.097*size,iron),(2.906,.069*size,black)]:
        cyl(-Z*z,Z,r,.024,c,20)
    if name in ("swift","reed","dune"):
        for j in range(2 if name=="swift" else 1):
            cyl(-Z*(2.352+j*.068),Z,.094*size,.042,dim(white,.866),20)


def build(key):
    global name, width, front, back, metal, shadow, edge, trim
    name = key
    tone, width, front, back = NAMES[name]
    configure(name,tone)
    parts = [("hull",hull,(0,0,0)), ("turret",turret,(0,1.64,-.28)),
             ("gun",barrel,(0,2.10,-1.22))]
    export(name,parts)


def configure(key,tone):
    global name, metal, shadow, edge, trim
    name = key
    f.style, f.enemy = key, False
    f.metal = metal = color(tone,.90)
    f.dk = shadow = dim(metal,.706)
    f.edge = edge = dim(metal,1.304)
    trim = dim(metal,1.127)


def export(name,parts):
    for detail in range(3):
        f.detail = detail
        meshes = []
        for _, author, offset in parts:
            f.m = Mesh(offset)
            author()
            meshes.append(f.m)
        f.bake(meshes)
        suffix = f"_lod{detail}" if detail else ""
        for (part,_,_), mesh in zip(parts,meshes):
            if part is None:
                continue
            mesh.add_letters()
            mesh.export(f.base/f"{name}_{part}{suffix}.raw")


if __name__ == "__main__":
    for key in (sys.argv[1:] or NAMES):
        build(key)
