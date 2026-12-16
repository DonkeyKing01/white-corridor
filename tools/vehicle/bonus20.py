"""Two playful silhouettes for White Corridor. All lengths are in art space.
Run python -B tools/vehicle/bonus20.py then bake.gd -- --bonus20.
"""
import numpy as np
import columns as art
import forge as f
from forge import (X, Y, Z, v, box, cyl, profile, loft, layer, line, color,
                   dim, rot, pipe, grip, grille, stencil, chalk, canvas, leather,
                   silver, iron, dark, black, glass, light, origin, rubber)

amber = color("efad43", .70)
leaf = color("c2cf71", .72)
brick = color("bb5240", .69)


def emblem(o, right, up, scale):
    """Two overlapping round ears or a bean and its first pair of leaves."""
    n = np.cross(right, up)
    def dot(x, y, r, ink, depth):
        cyl(o + (x*right + y*up)*scale + depth*n, n, r*scale, .009, ink, 16)
    if big:
        for s in (-1, 1):
            dot(s*.57, .47, .48, chalk, .005)
            dot(s*.57, .47, .31, brick, .011)
        dot(0, -.08, .68, chalk, .019)
        dot(0, -.13, .51, dark, .027)
        for s in (-1, 1):
            dot(s*.24, -.03, .087, chalk, .034)
        dot(0, -.35, .103, amber, .036)
    else:
        dot(-.22, -.3, .53, amber, .007)
        dot(.23, -.11, .55, amber, .011)
        dot(.075, .47, .138, leaf, .016)
        dot(.35, .7, .257, leaf, .021)
        dot(-.27, .65, .284, leaf, .021)


def rolling(s):
    x = 1.255*s
    f.tracks(s, running_only=True, links=((86, 66, 46) if big else (66, 52, 38))[f.detail])
    for z in (-2.48, 2.48):
        f.wheel(x, .715, z, .303, s, True)
        line([x, .715, z], [.85*s, .8, z*.95], .17, shade, 8)
    # Shallow, tightly-spaced dark wheels behind the mammoth aprons.
    # Five bright round faces and visible spokes for the little sprout.
    count, r = (10, .201) if big else (5, .423)
    for i, z in enumerate(np.linspace(-1.84, 1.84, count)):
        y = .104 + r
        if big or f.detail == 2:
            f.m.motion = (y, z, r, 0)
            cyl([x, y, z], X, r, .392, rubber, 10)
            cyl([x+.21*s, y, z], X, .72*r, .04, metal, 10)
            cyl([x+.24*s, y, z], X, .32*r, .048, iron, 8)
            f.m.motion = (0, 0, 0, 0)
        else:
            f.wheel(x, y, z, r, s)
            f.m.motion = (y, z, r, 0)
            cyl([x+.26*s, y, z], X, .116, .033, amber, 14)
            f.m.motion = (0, 0, 0, 0)
        line([x-.16*s, y, z], [.9*s, .72, z+.12], .095, shade, 6)
    if big:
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
            box([s*1.588, 1.123, k*2.315], [.062, .59, .132], amber)
    else:
        box([x, 1.173, 0], [.586, .085, 5.39], metal, .024)
        for k in (-1, 1):
            box([x, 1.075, k*2.76], [.576, .094, .41], edge, .012, rot(k*.55, 0))
        for z in [1.063, 2.06]:
            p = v(x, 1.355, z)
            box(p, [.531, .314, .91], shade, .047)
            box(p+Y*.156, [.544, .049, .923], metal, .017)
            grip(p+Y*.179, Z, Y, .35, .015, iron)
            for k in (-1, 1):
                box(p+Z*k*.33, [.558, .291, .055], leather)
        art.bundled(v(x, 1.403, -.61), Z, 1.69, .194, canvas)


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
    loft([layer(.312, .9, -2.46, 2.51, .16), layer(.62, 1., -2.8, 2.79, .12),
          layer(1.23, .985, -2.74, 2.71, .19)], shade)
    if big:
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
        art.mould([(.752, 1.036, -2.76, 2.648), (1.117, 1.254, -2.847, 2.79),
                   (1.36, 1.148, -2.593, 2.611), (1.571, .983, -1.901, 2.33)], metal, .295)
        for s in (-1, 1):
            lamp(v(s*.71, 1.205, -2.615), .181)
            box([s*.72, 1.155, 2.607], [.237, .195, .224], shade, .03)
            cyl([s*.72, 1.148, 2.731], Z, .075, .037, light, 14)
            grille([s*.439, 1.584, 1.437], .691, .947, 7)
        box([0, 1.408, -2.373], [.63, .159, .243], shade, .031)
        box([0, 1.432, -2.499], [.416, .072, .048], glass)
        cyl([0, 1.606, -.356], Y, .859, .087, iron, 24)
        art.bundled(v(0, 1.259, 2.714), X, 1.042, .179, canvas)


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
        emblem(v(s*1.645, .594, -.668), -Z*s, Y, .321)
        if f.detail<2:
            stencil(v(s*1.648, .59, .371), -Z*s, Y, "32", .511, chalk)
        box([s*1.644, .601, 1.081], [.064, .72, .103], amber)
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
    emblem(v(-.632, .599, 1.786), X, Y, .296)
    if f.detail<2:
        stencil(v(.371, .585, 1.787), X, Y, "32", .428, chalk)
    for s in (-1, 1):
        grip(v(s*1.237, .626, 1.705), Y, Z, .331, .022, iron)


def sprout():
    cyl([0, .032, .04], Y, .57, .121, shade, 24)
    art.mould([(.06, .588, -.594, .667), (.146, .688, -.667, .751),
               (.411, .691, -.675, .758), (.592, .635, -.621, .713),
               (.68, .539, -.474, .589), (.727, .414, -.322, .438)], metal, .902)
    cyl([0, .716, .06], Y, .383, .067, shade, 24)
    cyl([0, .773, .06], Y, .34, .073, metal, 24, .032)
    grip(v(0, .805, .047), X, Y, .197, .018, iron)
    for s in (-1, 1):
        box([s*.687, .334, .118], [.078, .383, .474], shade, .026)
        emblem(v(s*.735, .337, .118), -Z*s, Y, .163)
        box([s*.344, .458, -.556], [.222, .135, .136], shade, .034)
        box([s*.344, .467, -.629], [.159, .06, .037], glass)
    box([0, .343, .731], [.668, .341, .126], shade, .046)
    if f.detail<2:
        stencil(v(0, .349, .806), X, Y, "32", .226, chalk)
    # Two high slits in the rounded cap and a light fabric bundle at the back.
    box([0, .695, -.31], [.332, .107, .143], shade, .017)
    box([0, .709, -.392], [.243, .051, .033], glass)
    art.bundled(v(-.02, .585, .637), X, .491, .087, canvas)


def tube():
    if big:
        profile(origin, -Z, [(-.065,.394),(.249,.557),(.493,.539),(.76,.296),(.878,.217)], metal, 28, 2)
        profile(origin, -Z, [(.8,.195),(1.53,.181),(1.613,.156),(4.28,.123),(4.38,.135),(4.724,.138)], metal, 24)
        for z, r, h, ink in [(.846,.247,.099,shade),(1.51,.192,.106,edge),
                             (4.11,.132,.083,amber),(4.281,.132,.074,amber),(4.732,.144,.029,iron)]:
            cyl(-Z*z, Z, r, h, ink, 20)
        cyl(-Z*4.752, Z, .104, .02, black, 20)
    else:
        profile(origin, -Z, [(-.062,.164),(.078,.217),(.159,.213),(.33,.106),(.417,.09)], metal, 22, 2)
        profile(origin, -Z, [(.382,.079),(.956,.063),(1.125,.074),(1.292,.074)], metal, 20)
        cyl(-Z*1.177, Z, .078, .066, amber, 18)
        cyl(-Z*1.303, Z, .079, .036, iron, 18)
        cyl(-Z*1.325, Z, .054, .014, black, 16)


def build(key):
    global big, metal, shade, edge
    big = key=="mammoth"
    art.configure(key,"635e51" if big else "71844e")
    metal, shade, edge = art.metal, art.shadow, art.edge
    turret = v(0,2.03,1.08) if big else v(0,1.245,-.21)
    pivot = v(0,.676,-1.46) if big else v(0,.351,-.595)
    scale = v(1.28,1.24,1.36) if big else v(.68,.76,.59)
    for lod in range(3):
        f.detail = lod
        meshes = []
        for fn, offset in [(body,origin),(mammoth if big else sprout,turret),(tube,turret+pivot)]:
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
