"""Distinctive upper silhouettes and deck variants for the shared game meshes.

Run python tools/vehicle/escorts.py, then bake.gd -- --escorts.
Only the unique parts are written, keeping the rolling assemblies shared.
"""
import sys
from math import atan2, pi

import columns as c
import forge as f
from forge import (X, Y, Z, black, box, canvas, chalk, color, cyl, dark, dim,
                   glass, grille, grip, iron, layer, leather, line, loft,
                   pipe, profile, rot, rubber, silver, stencil, v, wood)


def plate(p, s, angle, length, marker, depth=.073, height=.468):
    a = rot(s*angle,2)
    n, up = a@X*s, a@Y
    right = -Z*s
    box(p,(depth,height,length),c.ink,.013,a)
    face = p+n*(depth*.5+.012)
    marker(face-right*length*.278,right,up,length*.151)
    if f.detail < 2:
        stencil(face+right*length*.143,right,up,"32",min(height*.764,length*.318),chalk)
    for k in (-1,1):
        for j in (-1,1):
            c.bolt(face+up*height*.388*k+Z*(length*.449*j),n,.018)


def backplate(o, marker):
    box(o,(1.028,.398,.129),c.ink,.017)
    face = o+Z*.081
    marker(face-X*.267,X,Y,.169)
    if f.detail < 2:
        stencil(face+X*.145,X,Y,"32",.296,chalk)
    for s in (-1,1):
        grip(o+X*s*.432+Z*.046,Y,Z,.148,.015,iron)


def blocks(y=.86):
    for s in (-1,1):
        o = v(s*.397,y,-.585)
        box(o,(.28,.143,.168),f.dk,.014)
        box(o+v(0,.019,-.086),(.204,.064,.014),glass)
        box(o+v(0,.081,-.018),(.32,.032,.207),f.edge,.009)


def rush():
    # Compact angular roof and raised rear basket, sharing Reed's running gear.
    cyl([0,.074,0],Y,.799,.142,f.dk,30,.02)
    loft([layer(.086,.854,-.889,1.126,.285),
          layer(.153,.936,-.991,1.221,.317),
          layer(.841,.894,-.949,1.159,.369),
          layer(.879,.867,-.922,1.128,.354)],f.metal)
    for s in (-1,1):
        plate(v(s*.914,.488,.065),s,.062,1.027,c.emblem)
        for z in (-.544,.683):
            grip([s*.886,.508,z],Y,X*s*1.478,.184,.019,iron)
        for j in range(8):
            c.bolt(v(s*.915,.782,-.523+.179*j),X,.02)
    box([0,.54,1.174],(1.427,.518,.298),f.dk,.034)
    box([0,.805,1.189],(1.428,.046,.337),f.edge,.012)
    backplate(v(.039,.537,1.309),c.emblem)
    c.hatch(v(-.255,.881,.247),.303,True)
    c.hatch(v(.386,.875,.127),.219)
    blocks()
    box([0,.48,-.97],(1.122,.641,.294),f.dk,.061)
    for s in (-1,1):
        for j in range(3):
            c.bolt(v(.477*s,.247+j*.177,-1.127),Z,.032)


def sand():
    # Squat stepped cabin with large square covers, paired seams and canvas.
    loft([layer(.0,1.344,-1.626,1.429,.16),
          layer(.137,1.337,-1.566,1.367,.178),
          layer(.712,1.167,-1.373,1.277,.185),
          layer(.759,1.132,-1.326,1.234,.165)],f.metal)
    loft([layer(.026,1.365,-1.637,1.444,.166),
          layer(.084,1.358,-1.618,1.413,.169)],f.dk)
    for s in (-1,1):
        plate(v(s*1.254,.423,-.271),s,.286,1.041,c.emblem,.058,.416)
        for z in (-1.123,.421,.863):
            r = rot(.286*s,2)
            p = v(s*1.255,.423,z)
            box(p,(.054,.621,.078),f.dk,.012,r)
            for k in range(4):
                c.bolt(p+r@v(.034*s,(k-1.5)*.158,0),r@X*s,.021)
        for row in (0,1):
            for j in range(12):
                c.bolt(v(s*(1.338-.147*row),.154+.486*row,-.959+j*.178),X,.02)
        r = rot(atan2(.193,.575),0)
        o = v(s*.795,.43,-1.468)
        box(o,(.423,.35,.091),f.dk,.027,r)
        box(o+r@v(0,.031,-.064),(.313,.119,.062),glass,.011,r)
        box(o+r@v(0,.107,-.077),(.394,.045,.158),f.edge,.009,r)
        o = v(s*.44,.763,-.142)
        box(o,(.817,.063,1.072),f.dk,.022)
        box(o+Y*.048,(.753,.048,.978),f.metal,.016)
        grip(o+v(-s*.212,.069,.136),Z,Y,.237,.016,iron)
        for j in (-1,1):
            cyl(o+v(s*.363,.055,.298*j),Z,.038,.199,f.edge,10)
        grip([s*.944,.743,.57],Z,Y*1.29,.466,.019,iron)
        cyl([s*.692,.792,-.87],Y,.174,.104,f.dk,16,.019)
        cyl([s*.692,.863,-.87],Y,.154,.036,f.edge,16,.014)
    c.bundled(v(.048,.887,.816),X,1.429,.127,dim(canvas,1.093))
    backplate(v(0,.436,1.331),c.emblem)
    box([0,.396,-1.441],(1.068,.644,.456),f.dk,.093)
    for s in (-1,1):
        for j in range(3):
            c.bolt(v(.461*s,.199+j*.179,-1.673),Z,.031)


def elm():
    # A rounded French-style crown over a broad, high running train.
    cyl([0,.078,0],Y,.963,.146,f.dk,36,.016)
    c.mould([(.076,.911,-.877,1.168),(.16,1.126,-1.037,1.378),
             (.452,1.135,-1.044,1.387),(.737,1.079,-.851,1.266),
             (.836,.887,-.721,1.05),(.864,.73,-.623,.911)],f.metal,.689)
    for s in (-1,1):
        plate(v(s*1.071,.46,.097),s,.102,1.135,c.emblem,.192)
        grip([s*.797,.572,.923],Z,X*s*2.36,.319,.023,iron)
        grip([s*.805,.691,-.151],Z,Y*2.792,.321,.019,iron)
    backplate(v(0,.436,1.379),c.emblem)
    o = v(-.082,.808,.257)
    profile(o,Y,[(-.025,.483),(.095,.411),(.224,.358),(.331,.347),
                 (.417,.261),(.459,.172)],f.metal,26,2)
    cyl(o+Y*.228,Y,.362,.096,f.dk,24)
    for j in range(7):
        a = rot(j*2*pi/7)
        box(o+a@v(0,.239,.366),(.176,.056,.033),glass,.008,a)
    grip(o+Y*.456,X,Y,.198,.014,iron)
    for s in (-1,1):
        cyl([s*.503,.814,-.324],Y,.141,.153,f.dk,16,.031)
    box([0,.427,-1.017],(1.071,.644,.318),f.dk,.07)


def open_shell(rows, rim):
    # A shallow hollow rim with explicit inward-facing panels.
    outer = [layer(*row) for row in rows]
    inner = [layer(y,w-rim,a+rim,b-rim,k-.035) for y,w,a,b,k in rows]
    loft(outer,f.metal,cap=False)
    loft(inner[::-1],f.dk,cap=False)
    loft([outer[-1],inner[-1]],f.edge,cap=False)
    f.m.face(inner[0],dark,reverse=True)
    f.m.face(outer[0],f.dk)


def interior(y, z, extent):
    box([0,y,z],(1.301,.042,extent),ink_dark)
    for s in (-1,1):
        p = v(s*.563,y+.108,z)
        box(p,(.288,.186,extent*.823),dim(wood,.59),.035)
        for k in (-1,1):
            box(p+Z*.268*extent*k,(.313,.218,.061),iron,.018)
        box([s*.407,y+.243,z+.238],(.352,.288,.235),dim(leather,.81),.036)
        line(p+Y*.209-Z*.196,p+Y*.209+Z*.199,.031,iron,8)


ink_dark = color("201f1a",.21)


def moss():
    # Open aft silhouette. The gameplay volume remains the shared cabin.
    open_shell([(.001,1.348,-1.619,1.387,.248),(.139,1.294,-1.531,1.369,.221),
                (.732,1.119,-1.123,1.221,.152)],.084)
    loft([layer(.025,1.359,-1.622,1.398,.246),layer(.081,1.342,-1.581,1.395,.239)],f.dk)
    interior(.147,.23,1.49)
    box([0,.387,-.722],(1.534,.669,.874),f.dk,.065)
    loft([layer(.164,.618,-1.644,-.752,.086),
          layer(.687,.533,-1.443,-.711,.083),layer(.762,.453,-1.355,-.754,.069)],f.metal)
    box([0,.738,-.842],(2.102,.061,.514),f.metal,.023)
    for s in (-1,1):
        plate(v(s*1.211,.417,-.206),s,.287,1.144,f.red_star,.073,.451)
        o = v(.749*s,.757,-.841)
        box(o,(.309,.124,.176),f.dk,.018)
        box(o+v(0,.027,-.097),(.231,.069,.029),glass)
        grip([s*1.176,.549,.716],Z,X*s,.361,.021,iron)
        pipe([[s*.767,.706,-.139],[s*.822,.935,.087],[s*.859,.937,.619],[s*.917,.73,.771]],.02,iron)
        box([s*.694,.361,1.354],(.24,.315,.095),f.dk,.016)
    c.bundled(v(-.038,.859,1.126),X,1.877,.148,dim(c.canvas2,.84))
    backplate(v(0,.404,1.309),f.red_star)


def oak():
    cyl([0,.062,0],Y,.955,.146,f.dk,32,.02)
    open_shell([(.097,.957,-1.034,1.162,.397),
                (.244,1.098,-1.224,1.344,.421),(.841,.985,-1.141,1.237,.522)],.066)
    interior(.187,.077,1.423)
    box([0,.49,-.891],(1.296,.653,.579),f.dk,.063)
    for s in (-1,1):
        plate(v(s*1.044,.516,.082),s,.19,1.12,f.star,.051,.442)
        box([s*.768,.721,.995],(.481,.429,.547),f.metal,.047,rot(-s*.521))
        grip([s*.92,.78,.288],Z,Y*2.15,.266,.018,iron)
        cyl([s*.748,.803,-.512],Y,.057,.217,f.edge,10)
        c.bolt(v(s*.702,.741,-1.127),Z,.042)
    box([0,.527,1.289],(1.218,.419,.276),f.metal,.038)
    backplate(v(0,.524,1.408),f.star)
    c.bundled(v(-.137,.812,1.183),X,1.162,.137,c.canvas2)


def twin(o,right,up,r):
    for s in (-1,1):
        c.patch(o+right*s*r*.411,right,up,.435*r,1.394*r,c.white)


def amber():
    cyl([0,.087,0],Y,1.022,.127,f.dk,34,.024)
    loft([layer(.086,1.145,-.972,1.226,.297),layer(.169,1.242,-1.099,1.307,.343),
          layer(.836,1.036,-.903,1.185,.286),layer(.887,.984,-.861,1.136,.244)],f.metal)
    for s in (-1,1):
        plate(v(s*1.14,.494,-.194),s,.301,1.137,twin,.049,.517)
        a = rot(s*.303,2)
        for i in range(3):
            p = v(1.158*s,.497,.478+.148*i)
            box(p,(.099,.428,.132),iron,.016,a)
            box(p+a@v(.057*s,0,0),(.026,.297,.077),dark,.009,a)
        grip([s*.918,.864,.417],Z,Y*1.64,.536,.021,iron)
        for j in range(3):
            c.bolt(v(s*.831,.893,-.563+j*.146),Y,.032)
    box([0,.467,-.962],(1.513,.618,.331),f.dk,.045)
    cyl([0,.468,-1.103],X,.307,1.338,f.metal,24,.037)
    c.hatch(v(.456,.883,.388),.337,True)
    o = v(-.383,.885,.293)
    box(o,(.636,.066,.61),f.dk,.023)
    box(o+Y*.047,(.556,.058,.535),f.metal,.018)
    grip(o+Y*.078,X,Y,.195,.014,iron)
    blocks()
    backplate(v(.0,.444,1.27),twin)
    c.bundled(v(.0,.799,1.273),X,1.315,.111,canvas)


def amber_hull():
    loft([layer(.311,.857,-2.341,2.357,.211),layer(.604,1.023,-2.707,2.731,.174),
          layer(1.174,1.035,-2.809,2.744,.146)],f.dk)
    loft([layer(1.076,1.435,-2.876,2.753,.126),layer(1.597,1.283,-2.123,2.492,.134),
          layer(1.642,1.236,-2.093,2.432,.129)],f.metal)
    cyl([0,1.626,-.28],Y,1.055,.143,f.dk,38,.026)
    for s in (-1,1):
        f.tracks(s,running_only=True,links=(82,66,46)[f.detail])
        for z in (-2.48,2.48):
            f.wheel(s*1.255,.715,z,.297,s,True)
        for j in range(8):
            z = -1.86+j*3.72/7
            x = (1.199+.11*(j%2))*s
            f.wheel(x,.501,z,.401,s)
            line([x,.507,z],[.911*s,.676,z+.172],.105,f.dk)
        box([1.262*s,1.155,.0],(.591,.063,5.723),f.metal,.016)
        for i in range(5):
            o = v(s*1.579,.993,-2.045+i*1.013)
            box(o,(.044,.411,.994),dim(f.metal,.91+.067*(i%3)),.014)
            for j in [-1,1]:
                c.bolt(o+v(.026*s,.137,j*.348),X,.024)
        for h in (-1,1):
            o = v(1.249*s,1.044,h*2.873)
            box(o,(.607,.257,.05),f.metal,.017,rot(-h*.479,0))
            grip([.738*s,.792,2.783*h],X,Z*h*2.36,.169,.034,iron)
        for j in range(4):
            p = v(1.429*s,1.341,.568+.366*j)
            box(p,(.135,.332,.328),f.dk,.021)
            box(p+X*.068*s,(.033,.216,.267),iron,.006)
        c.bundled(v(1.424*s,1.338,-.725),Z,1.721,.127,canvas)
        p = v(.586*s,1.668,-1.766)
        cyl(p,Y,.249,.081,f.dk,20,.011)
        cyl(p+Y*.047,Y,.219,.043,f.metal,20,.011)
        grip(p+Y*.079,X,Y,.163,.014,iron)
        grille([s*.543,1.644,1.544],.921,.94,12)
        cyl([s*.544,1.701,1.537],Y,.347,.052,f.dk,22,.011)
        for j in range(8):
            a = rot(pi*j/4)
            box(v(s*.544,1.742,1.537)+a@v(0,0,.169),(.051,.021,.297),f.edge,R=a)
        f.taillight(s)
        p = v(s*.613,1.282,2.789)
        cyl(p,Y,.117,.671,rust,12,.013)
        cyl(p+Y*.348,Y,.096,.031,black,12)
        box(p-Y*.148,(.41,.292,.296),f.dk,.032)
    c.luggage()
    r = rot(atan2(.753,.521),0)
    for j in range(7):
        p = v((j-3)*.174,1.337,-2.569)
        box(p,(.158,.306,.084),iron,.017,r)
        box(p-r[:,2]*.047,(.11,.214,.024),dark,.009,r)


rust = color("714630",.31)


def fern():
    f.hull(loan=True)
    for s in (-1,1):
        c.emblem(v(s*1.332,1.401,-.576),-Z*s,Y,.157)
        c.emblem(v(s*1.332,1.401,.576),-Z*s,Y,.157)
        p = v(s*1.409,1.361,1.311)
        box(p,(.276,.268,1.181),f.metal,.024)
        box(p+Y*.147,(.284,.049,1.204),f.edge,.011)
        c.bundled(p+Y*.26,Z,.984,.109,c.canvas2)
        for j in (-1,1):
            box(p+v(.143*s,.042,.367*j),(.024,.128,.068),iron,.009)
        # A small box on the nose, kept clear of the painted upper deck.
        p = v(s*.293,1.064,-2.872)
        box(p,(.533,.263,.184),f.dk,.027)
        for i in range(3):
            box(p+v(.155*(i-1),0,-.094),(.126,.198,.034),iron,.009)


# Entries without a new hull or turret reuse an installed mesh. Baked ambient
# occlusion on a shared part stays independent of the selected paint.
variants = {
    "rush": ("reed","75643c",None,rush),
    "sand": ("dune","515b5c",None,sand),
    "elm": ("iris","535c40",None,elm),
    "moss": ("cedar","515b5c",None,moss),
    "oak": ("olive","646c47",None,oak),
    "amber": ("slate","625c50",amber_hull,amber),
    "fern": ("thorn","646c47",fern,None),
}


if __name__ == "__main__":
    for alias in (sys.argv[1:] or variants):
        style,tone,body,top = variants[alias]
        c.configure(style,tone)
        if alias=="fern":
            f.style="olive"
        parts = []
        if body:
            parts.append(("hull",body,(0,0,0)))
        if top:
            offset = (0,1.38,-.28) if alias in ("sand","moss") else (0,1.64,-.28)
            parts.append(("turret",top,offset))
        c.export(alias,parts)
