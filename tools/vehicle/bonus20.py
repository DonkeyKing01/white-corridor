"""Three original silhouettes for White Corridor. All lengths are in art space.
Run python -B tools/vehicle/bonus20.py then bake.gd -- --bonus20.
"""
import numpy as np
import columns as art
import forge as f
from forge import (X, Y, Z, v, box, cyl, profile, loft, layer, line, color,
                   dim, rot, pipe, grip, grille, stencil, chalk, canvas, leather,
                   silver, iron, dark, black, glass, light, origin, rubber)


def number(o, right, height):
    """All twenty glyphs are decals. Keep them out of the occlusion bake
    so the example number cannot leave a permanent shadow under other IDs.
    """
    if f.detail == 2:
        return
    target = f.m
    if target.extra_letters is None:
        target.extra_letters = f.Mesh(target.offset)
    f.m = target.extra_letters
    f.m.extra_letters = f.m
    try:
        stencil(o, right, Y, "32", height, dim(chalk, .88))
    finally:
        f.m.extra_letters = None
        f.m = target


def small_running(s):
    """Narrow paired discs. The high gap between pairs stays readable at LOD 2."""
    x = s*1.255
    start = len(f.m.p)
    f.tracks(s, running_only=True, links=(66,52,38)[f.detail])
    for z in (-2.48,2.48):
        f.wheel(x,.715,z,.302,s,True)
    for z in (-1.77,-.91,.91,1.77):
        f.wheel(x,.452,z,.349,s,False,2)
    # Only the cross section changes. The drive animation uses the YZ plane.
    points = np.array(f.m.p[start:])
    points[:,0] = x+(points[:,0]-x)*.81
    f.m.p[start:] = list(points)
    for center in (-1.34,1.34):
        p=v(x+s*.174,.792,center)
        for direction in (-1,1):
            end=p+v(0,-.34,direction*.43)
            line(p,end,.067,metal,6)
            cyl(end+X*s*.019,X,.082,.104,shade,8)
            line(end-X*s*.27,end-X*s*.515+Y*.24,.085,shade,6)
        cyl(p,X,.113,.109,edge,12)
        cyl(p+X*s*.068,X,.064,.058,iron,8)
        line(p-X*s*.102,p-X*s*.482,.106,shade,9)
    for z in (-2.48,2.48):
        line([x,.715,z],[.886*s,.744,z*.961],.131,shade,8)
    box([x,.816,0],[.251,.116,2.85],shade,.036)
    for z in (-.652,.652):
        f.wheel(x,.921,z,.122,s,False,2)
    # A curved lip over each end leaves the short nose visible between them.
    box([x,1.175,0],[.502,.078,4.94],metal,.022)
    for k in (-1,1):
        p=v(x,1.175,k*2.47)
        for a in (.25,.69,1.12):
            along=rot(a*k,0)
            delta=along@Z*.22*k
            box(p+delta*.5,[.511,.076,.237],metal,.014,along)
            p+=delta
        box(p-Y*.055,[.508,.157,.056],shade)
    for z in (-1.497,-.484,.57,1.555):
        line([s*1.475,1.201,z],[s*1.019,1.367,z],.026,edge,5)
    box([x,1.305,1.816],[.428,.281,.894],dim(metal,.815),.048)
    box([x,1.469,1.816],[.44,.054,.913],metal,.018)
    grip(v(x,1.492,1.816),Z,Y,.236,.017,iron)
    for k in (-1,1):
        box([s*1.468,1.377,1.816+k*.292],[.058,.152,.084],iron,.015)
    if s==1:
        art.bundled(v(x,1.339,.71),Z,.847,.134,canvas)
    else:
        cyl([x,1.318,.63],Z,.137,1.072,iron,16,.015)
        for z in (.32,.94):
            cyl([x,1.318,z],Z,.157,.071,shade,12)


def rolling(s):
    if not big:
        small_running(s)
        return
    x = 1.255*s
    f.tracks(s, running_only=True, links=(86,66,46)[f.detail])
    for z in (-2.48, 2.48):
        f.wheel(x, .715, z, .303, s, True)
        line([x, .715, z], [.85*s, .8, z*.95], .17, shade, 8)
    # Shallow, tightly-spaced dark wheels behind the mammoth aprons.
    count, r = 10,.201
    for i, z in enumerate(np.linspace(-1.84, 1.84, count)):
        y = .104 + r
        f.m.motion = (y, z, r, 0)
        cyl([x, y, z], X, r, .392, rubber, 10)
        cyl([x+.21*s, y, z], X, .72*r, .04, metal, 10)
        cyl([x+.24*s, y, z], X, .32*r, .048, iron, 8)
        f.m.motion = (0, 0, 0, 0)
        line([x-.16*s, y, z], [.9*s, .72, z+.12], .095, shade, 6)
    box([s*1.34, .969, 0], [.39, .956, 5.26], shade, .036)
    box([s*1.271, 1.511, 0], [.604, .13, 5.38], metal, .021)
    for i in range(6):
        p = v(s*1.536, .959, (i-2.5)*.881)
        box(p, [.143, 1.142, .863], dim(metal, .917+.054*(i%3)), .023)
        box(p+Y*.473, [.178, .043, .786], edge, .009)
        if not f.detail:
            for j in (-1, 1):
                for k in (-1, 1):
                    cyl(p+v(s*.079, .388*j, .315*k), X, .029, .031, silver, 6)
    for k in (-1, 1):
        box([s*1.53, .99, k*2.736], [.133, .789, .271], shade, .034, rot(.21*k, 0))


def lamp(o, r):
    cyl(o, Z, r, r*1.15, shade, 16, .019)
    cyl(o-Z*r*.61, Z, r*.83, .043, silver, 16)
    cyl(o-Z*r*.78, Z, r*.68, .027, chalk, 16)
    if not f.detail:
        for y in (-.37, .37):
            box(o+v(0, y*r, -r*.945), [1.67*r, .017, .023], iron)


def body():
    for s in (-1, 1):
        rolling(s)
    if big:
        loft([layer(.312, .9, -2.46, 2.51, .16), layer(.62, 1., -2.8, 2.79, .12),
              layer(1.23, .985, -2.74, 2.71, .19)], shade)
        loft([layer(.679, 1.291, -2.74, 2.73, .17), layer(1.083, 1.38, -2.873, 2.87, .16),
              layer(1.515, 1.37, -2.508, 2.63, .13), layer(1.574, 1.316, -2.47, 2.56, .145)], metal)
        for s in (-1, 1):
            grille([s*.826, 1.585, -1.365], .735, 1.69, (15, 8, 4)[f.detail])
            box([s*.992, 1.067, 2.829], [.28, .452, .135], shade, .022)
            box([s*.992, 1.18, 2.906], [.17, .073, .045], light, .012)
            lamp(v(s*.974, 1.131, -2.836), .093)
            for k in range(4):
                p = v(s*(.394+.207*k), 1.404, -2.612)
                cyl(p, Y-Z, .032, .051, silver, 8)
        cyl([0, 1.594, -1.8], Y, .37, .058, shade, 22)
        cyl([0, 1.632, -1.8], Y, .318, .052, metal, 22)
        box([0, 1.67, -1.94], [.413, .12, .212], shade, .024)
        box([0, 1.681, -2.054], [.307, .057, .046], glass)
        grille([0, 1.02, 2.876], 1.46, .481, 6, rot(1.571, 0))
        cyl([0, 1.593, .794], Y, 1.127, .086, iron, 24)
    else:
        # Low tapered bonnet with a separate raised cab on one side.
        loft([layer(.302,.822,-2.433,2.449,.277),layer(.76,.989,-2.812,2.755,.20),
              layer(.959,.986,-2.774,2.758,.181)],shade)
        loft([layer(.863,.974,-2.798,2.757,.159),layer(1.171,.986,-2.346,2.644,.19),
              layer(1.297,1.021,-1.988,2.495,.177),layer(1.501,.801,-1.453,2.132,.142)],metal)
        loft([layer(1.33,.918,-1.321,1.012,.298),layer(1.571,.814,-1.209,.844,.243)],metal)
        loft([ring+X*.511 for ring in [layer(1.154,.436,-2.417,-1.331,.154),
              layer(1.575,.394,-2.105,-1.358,.134),layer(1.782,.342,-1.953,-1.39,.126)]],metal)
        box([.508,1.796,-1.674],[.696,.058,.582],edge,.024)
        box([.508,1.658,-2.058],[.452,.156,.103],shade,.016,rot(-.58,0))
        box([.508,1.659,-2.126],[.361,.054,.032],glass)
        box([.508,1.741,-2.082],[.584,.044,.184],metal,.014)
        box([.898,1.546,-1.738],[.066,.133,.369],shade,.019)
        box([.939,1.557,-1.743],[.025,.046,.268],glass)
        grille([-.455,1.346,-1.967],.637,.81,7,rot(-.384,0))
        box([0,.966,-2.681],[1.373,.16,.146],dim(metal,.94),.046,rot(-.49,0))
        for s in (-1, 1):
            line([s*1.163,1.197,-2.324],[s*1.163,1.373,-2.394],.038,iron,8)
            lamp(v(s*1.163,1.373,-2.409),.113)
            grip(v(s*.662,.76,-2.814),X,-Z,.203,.022,iron)
            box([s*.748,1.166,2.602],[.186,.135,.156],shade,.029)
            cyl([s*.748,1.168,2.691],Z,.058,.031,light,14)
            grille([s*.365,1.518,1.661],.571,.613,6)
            if not f.detail:
                for z in np.linspace(-1.812,2.389,10):
                    cyl([s*1.014,1.288,z],X,.024,.05,edge,6)
        cyl([0,1.604,-.356],Y,.737,.095,iron,24)
        box([0,1.099,2.692],[1.048,.409,.091],shade,.026)
        art.bundled(v(0,1.159,2.791),X,.937,.131,canvas)


def mammoth():
    cyl([0, .048, 0], Y, 1.27, .168, shade, 28)
    loft([layer(.087, 1.52, -1.481, 1.602, .271),
          layer(.236, 1.635, -1.607, 1.695, .321),
          layer(.946, 1.635, -1.57, 1.695, .321),
          layer(1.26, 1.528, -1.291, 1.61, .342),
          layer(1.335, 1.464, -1.133, 1.545, .321)], metal)
    box([0, .662, -1.562], [1.678, .845, .295], shade, .12)
    for s in (-1, 1):
        axis = X*s
        number(v(s*1.642, .59, .056), -Z*s, .558)
        pipe([v(s*1.504, 1.25, -.86), v(s*1.581, 1.321, -.86),
              v(s*1.581, 1.321, 1.035), v(s*1.504, 1.25, 1.035)], .026, iron)
        for i in range(5):
            p = v(s*1.603, 1.013, -.938+i*.496)
            cyl(p, axis, .031, .068, edge, 8)
        center = v(s*.851, 1.362, .507)
        cyl(center, Y, .478, .112, shade, 28)
        cyl(center+Y*.077, Y, .435, .093, metal, 28, .016)
        grip(center+Y*.119, X, Y, .231, .019, iron)
        box([s*.828, 1.396, -.547], [.545, .179, .285], shade, .037)
        box([s*.828, 1.418, -.701], [.408, .103, .064], glass)
        for z in (-.843, -.189, .979):
            grip(v(s*1.239, 1.345, z), Z, Y, .215, .019, iron)
    box([0, .592, 1.709], [2.263, .683, .132], shade, .032)
    number(v(0, .585, 1.786), X, .428)
    for s in (-1, 1):
        grip(v(s*1.237, .626, 1.705), Y, Z, .331, .022, iron)


def sprout():
    # A thin collar and a low, tapered cap broad enough for the painted ID.
    cyl([0,.034,.023],Y,.514,.111,shade,24)
    art.mould([(.066,.513,-.54,.565),(.116,.576,-.579,.624),
               (.227,.569,-.561,.613),(.481,.544,-.537,.576),
               (.537,.498,-.475,.522),(.563,.438,-.427,.471)],metal,.976)
    cyl([0,.569,.027],Y,.362,.034,shade,24)
    cyl([0,.607,.027],Y,.324,.049,metal,24,.018)
    grip(v(.043,.629,.047),X,Y,.153,.015,iron)
    for s in (-1, 1):
        box([s*.535,.313,.022],[.079,.292,.331],metal,.021)
        number(v(s*.583,.313,.022),-Z*s,.184)
        box([s*.288,.418,-.45],[.193,.107,.128],shade,.018)
        box([s*.28,.424,-.52],[.136,.042,.024],glass)
        if not f.detail:
            for i in range(8):
                out = rot((i+.5)*np.pi/8.)@(s*X)
                cyl(out*.573+v(0,.152,.018),out,.014,.027,edge,6)
    box([0,.296,.576],[.434,.266,.11],shade,.023)
    number(v(0,.296,.639),X,.182)
    box([0,.548,-.36],[.261,.12,.15],shade,.017)
    box([0,.567,-.438],[.223,.035,.025],glass)
    grip(v(.332,.308,.458),Y,Z,.138,.017,iron)
    box([0,.331,-.521],[.336,.322,.168],shade,.038)


def tube():
    if big:
        profile(origin, -Z, [(-.065,.394),(.249,.557),(.493,.539),(.76,.296),(.878,.217)], metal, 28, 2)
        profile(origin, -Z, [(.8,.195),(1.53,.181),(1.613,.156),(4.28,.123),(4.38,.135),(4.724,.138)], metal, 24)
        for z, r, h, ink in [(.846,.247,.099,shade),(1.51,.192,.106,edge),(4.732,.144,.029,iron)]:
            cyl(-Z*z, Z, r, h, ink, 20)
        cyl(-Z*4.752, Z, .104, .02, black, 20)
    else:
        profile(origin,-Z,[(-.072,.117),(.041,.134),(.117,.122),(.193,.082)],metal,18,2)
        profile(origin,-Z,[(.171,.081),(.269,.072),(.314,.044),(.745,.033),
                           (1.294,.028),(1.331,.033)],iron,14)
        cyl(-Z*.299,Z,.058,.047,shade,12)
        cyl(-Z*1.331,Z,.023,.011,black,12)


def taiga_deck():
    """Long green deck, six broad discs and uneven canvas luggage."""
    loft([layer(.312, .893, -2.56, 2.52, .17), layer(.79, 1.035, -2.877, 2.82, .16),
          layer(1.18, 1.013, -2.81, 2.76, .13)], shade)
    loft([layer(.92, 1.026, -2.882, 2.76, .22), layer(1.224, 1.312, -2.477, 2.72, .18),
          layer(1.301, 1.312, -2.356, 2.651, .158), layer(1.57, 1.146, -1.979, 2.463, .146)],
         metal)
    cyl([0, 1.578, -.326], Y, 1.068, .139, shade, 32)
    for s in (-1, 1):
        x = 1.255*s
        f.tracks(s, running_only=True, links=(78, 60, 44)[f.detail])
        for z in (-2.48, 2.48):
            f.wheel(x, .715, z, .298, s, True)
            line([x,.715,z], [s*.824,.786,z*.92], .15, shade, 9)
        for z in np.linspace(-1.816, 1.816, 6):
            p = v(x,.443,z)
            line(p-X*s*.17, p+v(-s*.399,.186,.215), .085, shade, 7)
            f.m.motion = (.443,z,.341,0)
            cyl(p,X,.341,.407,rubber,18)
            cyl(p+X*s*.204,X,.309,.068,metal,18,.016)
            cyl(p+X*s*.239,X,.23,.021,shade,16)
            cyl(p+X*s*.25,X,.13,.071,metal,14,.013)
            if not f.detail:
                for i in range(8):
                    radial = rot(i*np.pi*.25,0) @ Y
                    cyl(p+X*s*.251+radial*.185,X,.028,.017,dark,8)
                    cyl(p+X*s*.29+radial*.09,X,.014,.024,silver,6)
            f.m.motion = (0,0,0,0)
        for z in (-1.39,0,1.39):
            f.wheel(x,.917,z,.114,s,False,2)
        box([x,1.147,.012],[.626,.072,5.583],metal,.017)
        box([s*1.55,1.154,.012],[.036,.116,5.521],edge,.008)
        for z in (-2.177,-1.26,-.34,.58,1.49,2.398):
            line([s*1.542,1.163,z],[s*1.237,1.396,z],.024,shade,5)
        for sign_z in (-1,1):
            box([x,1.039,sign_z*2.831],[.62,.273,.071],shade,.021,rot(-sign_z*.39,0))
        grille([s*.644,1.589,1.894],.673,.884,(10,6,3)[f.detail])
        for z in ([1.989,1.047] if s==1 else [2.021]):
            c=v(s*1.36,1.334,z)
            box(c,[.411,.331,.847],dim(metal,.86),.027)
            box(c+Y*.163,[.436,.064,.867],metal,.014)
            grip(c+Y*.205,Z,Y,.257,.016,iron)
            for t in (-1,1):
                box(c+v(s*.21,.066,.287*t),[.055,.162,.069],iron,.009)
        box([s*.902,1.182,2.717],[.193,.143,.12],shade,.021)
        cyl([s*.902,1.187,2.793],Z,.042,.047,light,12)
        for y in (.773,1.008):
            grip(v(s*.763,y,2.758),X,Z,.273,.028,iron)
    art.bundled(v(-1.381,1.368,.46),Z,1.746,.164,canvas)
    art.bundled(v(1.394,1.362,-.857),Z,1.942,.142,leather)
    box([0,1.365,-2.326],[.71,.313,.196],shade,.047,rot(-.49,0))
    box([0,1.398,-2.43],[.519,.091,.059],glass,.012)
    box([0,1.503,-2.39],[.796,.049,.164],metal)
    lamp(v(-.831,1.345,-2.327),.129)
    box([.718,1.278,-2.407],[.331,.111,.094],shade,.025)
    for k in range(5):
        cyl([-.873+.432*k,1.018,-2.764], Y-Z, .026,.06,edge,6)
    box([0,1.588,1.918],[.78,.048,.882],shade,.03)
    box([0,1.621,1.918],[.683,.046,.795],metal,.023)
    grip(v(0,1.647,2.157),X,Y,.26,.015,iron)


def taiga_tower():
    """Square, top-heavy silhouette, tall flat sides and oversized rear panel."""
    cyl([0,.037,0],Y,1.136,.176,shade,30)
    loft([layer(.103,1.156,-1.126,1.541,.275),
          layer(.215,1.27,-1.24,1.662,.228),
          layer(1.517,1.27,-1.24,1.662,.228),
          layer(1.66,1.19,-1.116,1.551,.224)], metal)
    loft([layer(1.659,1.204,-1.121,1.557,.236),
          layer(1.687,1.188,-1.103,1.544,.227)],dim(metal,1.076))
    # Inset door, frame, hinges, and a large pair of off-white numerals.
    box([0,.849,1.665],[1.443,1.134,.048],shade,.022)
    box([0,.846,1.704],[1.349,1.044,.05],dim(metal,.955),.021)
    number(v(0,.878,1.741),X,.489)
    for s in (-1,1):
        number(v(s*1.278,.867,.253),-Z*s,.623)
        for z in (-.892,1.282):
            grip(v(s*1.276,.638,z),Y,X*s,.416,.027,iron)
        box([s*1.281,1.183,-.676],[.054,.19,.406],shade,.019)
        box([s*1.311,1.189,-.676],[.017,.069,.314],glass)
        box([s*1.308,1.287,-.676],[.105,.032,.431],edge)
        for i in range(3):
            grip(v(s*1.28,1.412,-.39+.666*i),Z,X*s,.384,.023,iron)
        for y in (.534,1.157):
            box([s*.676,y,1.736],[.294,.098,.075],metal,.016)
            cyl([s*.73,y,1.791],Y,.059,.171,iron,12)
            grip(v(s*.949,y,1.671),Y,Z,.197,.025,shade)
        box([s*.791,.867,-1.277],[.27,1.258,.232],shade,.053)
        box([s*.777,.867,-1.41],[.313,1.051,.094],metal,.03)
        if not f.detail:
            for y in np.linspace(.416,1.302,6):
                cyl([s*.779,y,-1.468],Z,.031,.032,edge,6)
            for y in (.266,1.475):
                for z in np.linspace(-.83,1.271,8):
                    cyl([s*1.281,y,z],X,.019,.021,edge,7)
        box([s*.711,1.727,-.626],[.346,.094,.278],shade,.02)
        box([s*.711,1.763,-.693],[.334,.097,.184],metal,.019)
        box([s*.711,1.758,-.793],[.22,.039,.039],glass)
        for z in (.19,.986):
            grip(v(s*.985,1.686,z),Z,Y,.245,.019,iron)
    cyl([-.46,1.699,.728],Y,.45,.052,shade,24)
    cyl([-.46,1.752,.728],Y,.408,.055,metal,24,.019)
    grip(v(-.46,1.781,.813),X,Y,.264,.018,iron)
    cyl([.442,1.721,.69],Y,.244,.087,shade,20)
    cyl([.442,1.788,.69],Y,.282,.068,metal,20,.02)
    box([0,.873,-1.247],[1.389,1.252,.12],dark,.045)


def taiga_tube():
    cyl([0,0,-.24],X,.488,1.334,metal,24,.039)
    box([0,.007,-.556],[.988,.886,.342],shade,.095)
    box([0,.007,-.739],[.896,.822,.144],metal,.055)
    profile(origin,-Z,[(.729,.288),(.868,.278),(.964,.203),(1.128,.185),
                       (2.288,.149),(2.367,.152)],metal,24)
    cyl(-Z*.939,Z,.237,.064,shade,20)
    cyl(-Z*2.366,Z,.153,.037,iron,20)
    cyl(-Z*2.389,Z,.106,.018,black,20)


def build(key):
    global big, metal, shade, edge
    big = key=="mammoth"
    if key=="taiga":
        tone,parts = "505d41",(taiga_deck,taiga_tower,taiga_tube)
        turret,pivot,scale = v(0,1.7,-.37),v(0,.87,-1.12),v(1.08,1.04,1.13)
    elif big:
        tone,parts = "635e51",(body,mammoth,tube)
        turret,pivot,scale = v(0,2.03,1.08),v(0,.676,-1.46),v(1.28,1.24,1.36)
    else:
        tone,parts = "686449",(body,sprout,tube)
        turret,pivot,scale = v(0,1.245,-.21),v(0,.351,-.595),v(.68,.76,.59)
    art.configure(key,tone)
    metal, shade, edge = art.metal, art.shadow, art.edge
    for lod in range(3):
        f.detail = lod
        meshes = []
        for fn, offset in zip(parts,(origin,turret,turret+pivot)):
            f.m = f.Mesh(offset)
            fn()
            meshes.append(f.m)
        # Bake occlusion in the same pose as the in-game model. Wheel centres,
        # link motion and the shared hull proxy remain in local coordinates.
        meshes[0].p = np.asarray(meshes[0].p)*scale
        meshes[0].n = f.norm(np.asarray(meshes[0].n)/scale)
        f.bake(meshes)
        meshes[0].p /= scale
        meshes[0].n = f.norm(meshes[0].n*scale)
        for suffix, mesh in zip(("hull","turret","gun"),meshes):
            mesh.add_letters()
            mesh.export(f.base/(key+"_"+suffix+("_lod"+str(lod) if lod else "")+".raw"))


if __name__=="__main__":
    build("mammoth")
    build("sprout")
    build("taiga")
