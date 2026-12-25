"""Bake the Kinmen field from the OpenStreetMap coastline and SRTM elevation.

    python3 -I tools/kinmen/bake.py <coast.json> <osm.json> <N24E118.hgt.gz> [--view out.png]

Writes game/kinmen/ground.bin (deflated grids) and game/kinmen_layout.gd.
Map data (c) OpenStreetMap contributors, ODbL 1.0. Elevation: NASA SRTM.
World X points east and Z south. One game metre is 20 m on the ground, so all
islands keep their real outline, position and distance. Heights are drawn at
1:13, because hills at 1:20 would hardly hide a tank.
"""
import gzip
import json
import math
import struct
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[2]
LON0, LAT0, SCALE, RISE = 118.3175, 24.488, 20., 13.
KX = 111320*math.cos(math.radians(LAT0))/SCALE
KZ = 110780/SCALE
EX, EZ = 820, 640                   # driving limits
GX, GZ, CELL = 880, 700, 4          # mesh grid, half size
FX, FZ, FAR = 1600, 1280, 16        # coarse surroundings up to the horizon
RES = 2                             # raster cells per metre
SITES = [(-403, 311), (418, 178), (-428, -350), (95, -333)]
BASES = [(196, 226), (40, -580)]
# (x, z) of the anchorages: Shuitou on Kinmen, and the bay west of Dadeng.
PORTS = [(-162, 228), (-228, -300)]
rng = np.random.default_rng(1958)


def xy(g):
    return np.array([[(p['lon']-LON0)*KX, -(p['lat']-LAT0)*KZ] for p in g])


# ------------------------------------------------------------------ coastline
# OSM draws a coast with land on its left. Join the pieces, close the open
# ends around the frame with the sea on the right, and fill.
coast = [xy(e['geometry']) for e in json.load(open(sys.argv[1]))['elements'] if e.get('geometry')]
W, H = 2*FX*RES, 2*FZ*RES


def px(p):
    return [((x+FX)*RES, (z+FZ)*RES) for x, z in p]


lines = Image.new('L', (W, H))
d = ImageDraw.Draw(lines)
for p in coast:
    d.line(px(p), fill=255, width=2)
wall = np.asarray(lines) > 0
parts, count = nd.label(~wall)
# Vote for every region with sample points on both sides of each segment.
vote = np.zeros(count+1)
for p in coast:
    v = np.diff(p, axis=0)
    n = np.hypot(v[:, 0], v[:, 1])
    ok = n > .4
    if not ok.any():
        continue
    a, v, n = p[:-1][ok], v[ok], n[ok]
    mid = a+v/2
    normal = np.c_[v[:, 1], -v[:, 0]]/n[:, None]    # left of travel, Z points south
    for s in (1, -1):
        for off in (1.6, 2.4):
            q = mid+normal*s*off
            i = ((q[:, 0]+FX)*RES).astype(int)
            j = ((q[:, 1]+FZ)*RES).astype(int)
            k = (i >= 0) & (j >= 0) & (i < W) & (j < H)
            np.add.at(vote, parts[j[k], i[k]], s*n[k])
vote[0] = 0
land = vote[parts] > 0
land = nd.binary_closing(land | (wall & nd.binary_dilation(land, iterations=2)), iterations=1)
print('regions', count, 'land share', land.mean().round(3))

# Jetties, breakwaters and rocks would only catch hulls at this scale.
disc = lambda r: np.hypot(*np.mgrid[-r:r+1, -r:r+1]) <= r+.3
land = nd.binary_closing(nd.binary_opening(land, disc(4*RES)), disc(3*RES))
lab, n = nd.label(land)
size = nd.sum(land, lab, range(1, n+1))/RES**2
land = np.isin(lab, 1+np.flatnonzero(size > 330))
lab, n = nd.label(~land)
size = nd.sum(~land, lab, range(1, n+1))/RES**2
land |= np.isin(lab, 1+np.flatnonzero(size < 9000))     # inland lagoons and docks
dist = (nd.distance_transform_edt(land)-nd.distance_transform_edt(~land))/RES
dist = nd.gaussian_filter(dist, 3.2*RES)

# ------------------------------------------------------------------ grids


def axis(half, cell):
    return np.arange(-half, half+1, cell, dtype=float)


def sample(field, X, Z):
    return nd.map_coordinates(field, [(Z+FZ)*RES-.5, (X+FX)*RES-.5], order=1, mode='nearest')


with gzip.open(sys.argv[3]) as s:
    hgt = np.frombuffer(s.read(), '>i2').reshape(3601, 3601).astype(float)
hgt = np.maximum(hgt, 0)


def relief(X, Z, cell):
    lon, lat = X/KX+LON0, LAT0-Z/KZ
    r = nd.map_coordinates(hgt, [(25-lat)*3600, (lon-118)*3600], order=1, mode='nearest')
    return nd.gaussian_filter(r, 9./cell)/RISE


smooth = lambda a, b, v: np.clip((v-a)/(b-a), 0, 1)**2*(3-2*np.clip((v-a)/(b-a), 0, 1))


def height(X, Z, D, cell):
    up = relief(X, Z, cell)
    # Coastal lowland is almost flat at this scale: add low dunes for cover.
    dune = 1.05+.62*np.cos(X*.041)*np.cos(Z*.037)+.5*np.cos(X*.027-Z*.053)
    y = -.36+.52*smooth(-4, 4, D)+.83*smooth(2, 22, D)+smooth(8, 44, D)*(dune+up)
    return np.where(D <= -4, -.36, y)


gx, gz = axis(GX, CELL), axis(GZ, CELL)
X, Z = np.meshgrid(gx, gz)
D = sample(dist, X, Z)
Y = height(X, Z, D, CELL)
for q, r in [(s, 48) for s in SITES]+[(s, 62) for s in BASES]:
    away = np.hypot(X-q[0], Z-q[1])
    k = np.clip((r-away)/(r*.5), 0, 1)*np.clip(D/10., 0, 1)
    Y += (Y[(away < 26) & (D > 4)].mean()-Y)*k*.93
fx, fz = axis(FX, FAR), axis(FZ, FAR)
U, V = np.meshgrid(fx, fz)
FD = sample(dist, U, V)
FY = height(U, V, FD, FAR)

# ------------------------------------------------------------------ roads and places
osm = json.load(open(sys.argv[2]))['elements']
roads = []
for e in osm:
    t = e.get('tags', {})
    if t.get('highway') not in ('trunk', 'primary', 'secondary', 'tertiary') or not e.get('geometry'):
        continue
    if t.get('bridge') or t.get('tunnel'):
        continue
    p = xy(e['geometry'])
    if p[:, 0].max() < -GX or p[:, 0].min() > GX or p[:, 1].max() < -GZ or p[:, 1].min() > GZ:
        continue
    roads.append((t['highway'], p))


def join(ways):
    """Chain ways end to end so that short links survive the length filter."""
    chains = [p for _, p in ways]
    merged = True
    while merged:
        merged = False
        ends = {}
        for i, p in enumerate(chains):
            for tail in (0, -1):
                ends.setdefault(tuple(np.round(p[tail], 2)), []).append((i, tail))
        used = set()
        out = []
        for spot, hits in ends.items():
            if len(hits) != 2 or hits[0][0] == hits[1][0] or hits[0][0] in used or hits[1][0] in used:
                continue
            (i, a), (j, b) = hits
            left = chains[i] if a == -1 else chains[i][::-1]
            right = chains[j] if b == 0 else chains[j][::-1]
            out.append(np.r_[left, right[1:]])
            used |= {i, j}
            merged = True
        chains = out+[p for i, p in enumerate(chains) if i not in used]
    return chains


def simplify(p, tol):
    keep = [0, len(p)-1]
    stack = [(0, len(p)-1)]
    while stack:
        a, b = stack.pop()
        if b-a < 2:
            continue
        v = p[b]-p[a]
        n = np.hypot(*v)
        q = p[a+1:b]-p[a]
        off = np.abs(q[:, 0]*v[1]-q[:, 1]*v[0])/n if n > 1e-6 else np.hypot(q[:, 0], q[:, 1])
        i = int(off.argmax())
        if off[i] > tol:
            keep.append(a+1+i)
            stack += [(a, a+1+i), (a+1+i, b)]
    return p[sorted(keep)]


# At 1:20 a carriageway is wider than the gap between parallel streets. Take
# whole roads by rank and length, and skip any that mostly repeats another.
taken = np.zeros((2*GZ//4+1, 2*GX//4+1), bool)
lanes = []
rank = {'trunk': 0, 'primary': 0, 'secondary': 1, 'tertiary': 2}
for level in range(3):
    chains = [(np.hypot(*np.diff(p, axis=0).T).sum(), i, p) for i, p in enumerate(join([r for r in roads if rank[r[0]] == level]))]
    for length, _, p in sorted(chains, key=lambda c: (-c[0], c[1])):
        if length < (55, 70, 110)[level]:
            continue
        seg = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
        s = np.arange(0, seg[-1], 4.)
        q = np.c_[np.interp(s, seg, p[:, 0]), np.interp(s, seg, p[:, 1])]
        ok = (sample(dist, q[:, 0], q[:, 1]) > 7) & (np.abs(q[:, 0]) < GX) & (np.abs(q[:, 1]) < GZ)
        i = np.clip(((q[:, 0]+GX)/4).round().astype(int), 0, taken.shape[1]-1)
        j = np.clip(((q[:, 1]+GZ)/4).round().astype(int), 0, taken.shape[0]-1)
        if not ok.any() or taken[j[ok], i[ok]].mean() > (.45, .33, .22)[level]:
            continue
        fresh = np.zeros_like(taken)
        run = []
        for k in range(len(q)+1):
            if k < len(q) and ok[k]:
                run.append(k)
                continue
            if len(run) >= 10:
                lanes.append(simplify(q[run], 1.3))
                fresh[j[run], i[run]] = True
            run = []
        taken |= nd.binary_dilation(fresh, disc((5, 6, 8)[level]))


def reach(q):
    """Spur from an objective to the closest road."""
    best = min((np.hypot(*(np.asarray(q)-r)), tuple(r)) for p in lanes for r in p)
    return best


for q in SITES+BASES:
    gap, end = reach(q)
    if 8 < gap < 150 and all(sample(dist, np.array([q[0]+(end[0]-q[0])*t]), np.array([q[1]+(end[1]-q[1])*t]))[0] > 6 for t in np.linspace(0, 1, 12)):
        lanes.append(np.array([q, end], float))
print('lanes', len(lanes), 'points', sum(map(len, lanes)))
R = np.full(X.shape, 40.)
for p in lanes:
    for a, b in zip(p[:-1], p[1:]):
        v = b-a
        t = np.clip(((X-a[0])*v[0]+(Z-a[1])*v[1])/max(1e-6, v@v), 0, 1)
        np.minimum(R, np.hypot(X-a[0]-t*v[0], Z-a[1]-t*v[1]), out=R)

towns = []
for e in osm:
    t = e.get('tags', {})
    if e['type'] == 'node' and t.get('place') in ('town', 'village', 'hamlet', 'suburb', 'quarter'):
        x, z = xy([e])[0]
        if abs(x) < EX-20 and abs(z) < EZ-20 and sample(dist, np.array([x]), np.array([z]))[0] > 20:
            if all(math.hypot(x-a, z-b) > 62 for a, b in towns):
                towns.append((round(float(x), 1), round(float(z), 1)))
print('towns', len(towns))

# ------------------------------------------------------------------ report
for name, spots in (('sites', SITES), ('bases', BASES), ('ports', PORTS)):
    print(name, [(q, round(float(sample(dist, np.array([q[0]*1.]), np.array([q[1]*1.]))[0]), 1)) for q in spots])
print('height', Y.min().round(2), Y.max().round(2), 'slope', (np.abs(np.diff(Y, axis=1)).max()/CELL).round(2))

if '--view' in sys.argv:
    k = 2
    vx, vz = np.meshgrid(np.arange(-FX, FX, k)+k/2, np.arange(-FZ, FZ, k)+k/2)
    s = sample(dist, vx, vz)
    img = np.zeros(s.shape+(3,), np.uint8)
    img[:] = (92, 150, 178)
    img[s > -9] = (140, 190, 190)
    img[s > 0] = (243, 214, 153)
    img[s > 13] = (179, 191, 137)
    im = Image.fromarray(img)
    g = ImageDraw.Draw(im)
    f = lambda q: ((q[0]+FX)/k, (q[1]+FZ)/k)
    for p in lanes:
        g.line([f(q) for q in p], fill=(120, 90, 60), width=2)
    for q in towns:
        x, z = f(q)
        g.ellipse((x-3, z-3, x+3, z+3), fill=(90, 90, 90))
    for spots, c in ((SITES, 'red'), (BASES, 'blue'), (PORTS, 'purple')):
        for i, q in enumerate(spots):
            x, z = f(q)
            r = 20 if spots is not PORTS else 60
            g.ellipse((x-r, z-r, x+r, z+r), outline=c, width=3)
            g.text((x, z), 'ABCD'[i], fill=c)
    g.rectangle((*f((-EX, -EZ)), *f((EX, EZ))), outline='black', width=2)
    im.save(sys.argv[sys.argv.index('--view')+1])

# ------------------------------------------------------------------ output
pack = lambda a, k: np.clip(np.round(a*k), -32768, 32767).astype('<i2').tobytes()
# Paper chart, 2 m to the pixel. It reaches past the driving limits.
PX, PZ = 870, 1140
cx, cz = np.meshgrid(np.arange(-PX, PX, 2)+1., np.arange(-PZ, PZ, 2)+1.)
cd = sample(dist, cx, cz)
up = relief(cx, cz, 2)
paint = np.zeros(cd.shape+(3,))
paint[:] = (0x55, 0x93, 0x9c)
for edge, tone in ((-26, (0x64, 0xa3, 0xa9)), (-9, (0x78, 0xb8, 0xb4)), (0, (0xf3, 0xd6, 0x99)), (13, (0xb3, 0xbf, 0x89))):
    k = np.clip((cd-edge)/2+.5, 0, 1)[..., None]
    paint = paint*(1-k)+np.array(tone, float)*k
inland = np.clip((cd-13)/8, 0, 1)
for level in (2.5, 6, 10, 15):
    k = (np.clip((up-level)*1.2+.5, 0, 1)*inland)[..., None]
    paint = paint*(1-k*.17)+np.array((0x8d, 0x7a, 0x4e), float)*k*.17
gzz, gxx = np.gradient(up, 2.)
paint *= (1+np.clip((gxx+gzz)*.55, -.16, .13)*inland)[..., None]
chart = np.clip(np.round(paint), 0, 255).astype(np.uint8)
blobs = [pack(D, 64), pack(Y, 256), pack(np.minimum(R, 40), 64), pack(FD, 16), pack(FY, 128), chart.tobytes()]
head = struct.pack('<10I', len(gx), len(gz), CELL, len(fx), len(fz), FAR, len(blobs), chart.shape[1], chart.shape[0], 2)
out = ROOT/'game/kinmen/ground.bin'
out.parent.mkdir(exist_ok=True)
with open(out, 'wb') as f:
    f.write(head)
    for b in blobs:
        z = zlib.compress(b, 9)
        f.write(struct.pack('<2I', len(b), len(z)))
        f.write(z)
print('ground.bin', out.stat().st_size)
v = lambda q: f'Vector2({q[0]:g},{q[1]:g})'
text = ['extends RefCounted',
        '## Generated by tools/kinmen/bake.py from OpenStreetMap data, (c) OpenStreetMap',
        '## contributors, ODbL 1.0. Metres in the game, 1:20.',
        'const SITES=['+','.join(map(v, SITES))+']',
        'const BASES=['+','.join(map(v, BASES))+']',
        'const PORTS=['+','.join(map(v, PORTS))+']',
        'const TOWNS=['+','.join(map(v, towns))+']',
        'const ROADS=[']
for p in lanes:
    text.append('\t['+','.join(f'Vector2({x:.1f},{z:.1f})' for x, z in p)+'],')
(ROOT/'game/kinmen_layout.gd').write_text('\n'.join(text+[']', '']))
