"""Bake the Sudzha field from OpenStreetMap ways and SRTM elevation.

    python3 -I tools/border/bake.py <overpass.json> <N51E035.hgt.gz> [--view out.png]

Writes game/border/ground.bin (deflated grids) and game/border_layout.gd.
Map data (c) OpenStreetMap contributors, ODbL 1.0. Elevation: NASA SRTM.
World X points east and Z south. One game metre is 3.2 m on the ground, in all
three axes, so distances, bends and slopes keep their real proportions.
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
LAT0, LON0, SCALE = 51.1935, 35.2745, 3.2
SHIFT = 60.                         # centre the frame between the old town and the station
KX = 111320*math.cos(math.radians(LAT0))/SCALE
KZ = 111132/SCALE
EX, EZ = 680, 840                   # driving limits
GX, GZ = 760, 920                   # height grid, half size
CELL = 4
NX, NZ = 2*GX//CELL+1, 2*GZ//CELL+1
rng = np.random.default_rng(2408)
SITES = [(-150, 118), (210, 335), (-342, -262), (522, -392)]
BASES = [(-300, 660), (-250, -672)]
RIVER_WIDTH = {'Суджа': 15., 'Локня': 12.5, 'Смердица': 12.}

osm = json.load(open(sys.argv[1]))['elements']


def xy(g):
    return np.array([[(p['lon']-LON0)*KX-SHIFT, -(p['lat']-LAT0)*KZ] for p in g])


ways = []
for e in osm:
    t, g = e.get('tags', {}), e.get('geometry')
    if g:
        ways.append((t, xy(g)))
    elif 'lat' in e:
        ways.append((t, xy([e])))


def near(p, pad=0):
    return p[:, 0].max() > -GX-pad and p[:, 0].min() < GX+pad and p[:, 1].max() > -GZ-pad and p[:, 1].min() < GZ+pad


# ---------------------------------------------------------------- rasters, 1 m
W, H = 2*GX, 2*GZ


def paint(polys, lines=(), res=1.):
    im = Image.new('L', (int(W*res), int(H*res)))
    d = ImageDraw.Draw(im)
    f = lambda p: [((x+GX)*res, (z+GZ)*res) for x, z in p]
    for p in polys:
        if len(p) > 2:
            d.polygon(f(p), fill=255)
    for p, w in lines:
        d.line(f(p), fill=255, width=max(1, round(w*res)), joint='curve')
        for x, z in f(p):
            r = w*res/2
            d.ellipse((x-r, z-r, x+r, z+r), fill=255)
    return np.asarray(im) > 127


def distance(mask):
    """Signed distance in metres, positive outside the mask."""
    return nd.distance_transform_edt(~mask)-nd.distance_transform_edt(mask)


def line_distance(lines, reach):
    """Exact distance to polylines less their half width, within reach metres."""
    out = np.full((H, W), float(reach), np.float32)
    for p, width in lines:
        for a, b in zip(p[:-1], p[1:]):
            c0, c1 = sorted((a[0], b[0]))
            r0, r1 = sorted((a[1], b[1]))
            pad = reach+width/2+1
            c0, c1 = max(0, int(c0+GX-pad)), min(W, int(c1+GX+pad)+1)
            r0, r1 = max(0, int(r0+GZ-pad)), min(H, int(r1+GZ+pad)+1)
            if c0 >= c1 or r0 >= r1:
                continue
            x = np.arange(c0, c1, dtype=np.float32)[None]+.5-GX
            z = np.arange(r0, r1, dtype=np.float32)[:, None]+.5-GZ
            v = b-a
            t = np.clip(((x-a[0])*v[0]+(z-a[1])*v[1])/max(1e-6, v@v), 0, 1)
            d = np.hypot(x-a[0]-t*v[0], z-a[1]-t*v[1])-width/2
            np.minimum(out[r0:r1, c0:c1], d, out=out[r0:r1, c0:c1])
    return out


def smooth_line(p, step=5.):
    """Chaikin once, then resample: enough to hide survey corners."""
    if len(p) > 2:
        q = [p[0]]
        for a, b in zip(p[:-1], p[1:]):
            q += [a*.75+b*.25, a*.25+b*.75]
        p = np.array(q+[p[-1]])
    seg = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    n = max(2, int(seg[-1]/step)+1)
    s = np.linspace(0, seg[-1], n)
    return np.c_[np.interp(s, seg, p[:, 0]), np.interp(s, seg, p[:, 1])]


rivers, streams, ponds = [], [], []
for t, p in ways:
    if t.get('waterway') == 'river' and near(p, 60):
        rivers.append((smooth_line(p), RIVER_WIDTH.get(t.get('name'), 11.)))
    elif t.get('waterway') == 'stream' and near(p, 60):
        streams.append((smooth_line(p), 8.5 if t.get('name') == 'Олешня' else 5.5))
    elif t.get('natural') == 'water' and near(p) and len(p) > 3:
        ponds.append(p)
deep_mask = paint(ponds, rivers)
# Narrow necks of lakes and stray puddles only trap vehicles.
lab, n = nd.label(deep_mask)
size = nd.sum(deep_mask, lab, range(1, n+1))
deep_mask = np.isin(lab, 1+np.flatnonzero(size > 420))
stream_mask = paint([], streams) & ~deep_mask
deep_d = distance(deep_mask)
stream_d = distance(stream_mask)
# Replace the stepped raster edge by the exact bank wherever a course makes it.
for name, lines in (('deep', rivers), ('ford', streams)):
    exact = line_distance(lines, 24.)
    if name == 'deep':
        lakes = distance(paint(ponds) & deep_mask)
        near_course = exact < 23.
        deep_d = np.where(near_course, np.minimum(exact, np.where(lakes < 23, lakes, 1e3)), deep_d)
    else:
        stream_d = np.where(exact < 23., np.maximum(exact, np.where(deep_d < 0, -deep_d, -1e3)), stream_d)
water_d = np.minimum(deep_d, stream_d)

# ---------------------------------------------------------------- roads
KIND = {'primary': 0, 'trunk': 0, 'secondary': 0, 'tertiary': 1, 'unclassified': 2, 'residential': 2}
raw = sorted(((KIND[t['highway']], -np.hypot(*np.diff(p, axis=0).T).sum(), i, p)
              for i, (t, p) in enumerate(ways)
              if t.get('highway') in KIND and near(p) and len(p) > 1), key=lambda r: r[:3])
roads = []
taken = []


def inside(p, mx=EX+70, mz=EZ+70):
    return (np.abs(p[:, 0]) < mx) & (np.abs(p[:, 1]) < mz)


def runs(ok):
    lab, n = nd.label(ok)
    return [np.flatnonzero(lab == k+1) for k in range(n)]


for kind, _, _, p in raw:
    p = smooth_line(p, 6.)
    ok = inside(p)
    if kind == 2 and taken:
        # At this scale back lanes would merge. Keep a lane where it opens new ground.
        tree = np.concatenate(taken)
        d = np.array([np.min((tree[:, 0]-x)**2+(tree[:, 1]-z)**2) for x, z in p])**.5
        ok &= nd.binary_dilation(d > 25., iterations=4)
    for r in runs(ok):
        if len(r) < 2 or (kind == 2 and len(r) < 3):
            continue
        q = p[r]
        if kind == 2 and np.hypot(*np.diff(q, axis=0).T).sum() < 34.:
            continue
        roads.append((kind, q))
        taken.append(q)
# Field tracks that carry each base to its nearest street, and the military crossings.
roads += [
    (3, smooth_line(np.array([[-300., 800.], [-300, 660], [-352, 560], [-412, 455], [-452, 330], [-505, 262]]), 6.)),
    (3, smooth_line(np.array([[-300., 660.], [-190, 575], [-60, 516], [52, 498], [128, 470], [190, 420], [210, 335]]), 6.)),
    (3, smooth_line(np.array([[-250., -672.], [-160, -640], [-70, -612], [40, -590], [150, -556], [225, -505], [330, -442], [430, -404], [522, -392]]), 6.)),
    (3, smooth_line(np.array([[-250., -800.], [-250, -672], [-262, -560], [-300, -450], [-342, -262]]), 6.)),
]


def simplify(p, tol):
    """Douglas-Peucker"""
    if len(p) < 3:
        return p
    a, b = p[0], p[-1]
    v = b-a
    n = math.hypot(*v)
    d = np.abs(v[0]*(p[:, 1]-a[1])-v[1]*(p[:, 0]-a[0]))/n if n > 1e-6 else np.hypot(*(p-a).T)
    k = int(d.argmax())
    if d[k] < tol:
        return np.array([a, b])
    return np.concatenate([simplify(p[:k+1], tol)[:-1], simplify(p[k:], tol)])


# ---------------------------------------------------------------- elevation
with gzip.open(sys.argv[2]) as s:
    hgt = np.frombuffer(s.read(), '>i2').reshape(3601, 3601).astype(float)
gx = np.arange(NX)*CELL-GX
gz = np.arange(NZ)*CELL-GZ
X, Z = np.meshgrid(gx, gz)
lon = (X+SHIFT)/KX+LON0
lat = LAT0-Z/KZ
base = nd.map_coordinates(hgt, [(52-lat)*3600, (lon-35)*3600], order=3)/SCALE
base = nd.gaussian_filter(base, 24/CELL)


def grid(field):
    """Sample a 1 m raster on the height grid."""
    return nd.map_coordinates(field, [Z+GZ-.5, X+GX-.5], order=1, mode='nearest')


# Heights are stored above the local river level: the water stays a level plane.
wd = grid(deep_d)
sd = grid(stream_d)
chan = grid(water_d)
w = (wd < 2.).astype(float)
near_w, far_w = nd.gaussian_filter(w, 40/CELL), nd.gaussian_filter(w, 150/CELL)+1e-7
level = (nd.gaussian_filter(base*w, 40/CELL)+nd.gaussian_filter(base*w, 150/CELL)*.02)/(near_w+(far_w-1e-7)*.02+1e-9)
wide = nd.gaussian_filter(base*w, 400/CELL)/(nd.gaussian_filter(w, 400/CELL)+1e-9)
trust = np.clip(near_w*40, 0, 1)
level = nd.gaussian_filter(level*trust+wide*(1-trust), 60/CELL)
relief = np.maximum(base-level, 0)
land = 1.25+1.12*relief+.22*nd.gaussian_filter(rng.standard_normal(base.shape), 5)*5
bank = np.clip(chan/20., 0, 1)
bank = bank*bank*(3-2*bank)
height = .62+np.clip(chan/4., 0, 1)*.42+(land-1.04)*bank
height = np.where(wd < 0, np.maximum(-2.3, -.25+wd*.62), np.where(sd < 0, np.maximum(-.52, -.18+sd*.25), height))

# ---------------------------------------------------------------- bridges
bridges = []
all_water = [(p, w, 0) for p, w in rivers]+[(p, w, 1) for p, w in streams]


def cross(a, b, c, d):
    r, s = b-a, d-c
    k = r[0]*s[1]-r[1]*s[0]
    if abs(k) < 1e-9:
        return None
    t = ((c-a)[0]*s[1]-(c-a)[1]*s[0])/k
    u = ((c-a)[0]*r[1]-(c-a)[1]*r[0])/k
    return a+t*r if 0 <= t <= 1 and 0 <= u <= 1 else None


def at(field, q):
    return float(nd.map_coordinates(field, [[q[1]+GZ-.5], [q[0]+GX-.5]], order=1, mode='nearest')[0])


for kind, p in roads:
    for w, width, shallow in all_water:
        if w[:, 0].min() > p[:, 0].max()+5 or w[:, 0].max() < p[:, 0].min()-5:
            continue
        for a, b in zip(p[:-1], p[1:]):
            for c, d in zip(w[:-1], w[1:]):
                q = cross(a, b, c, d)
                if q is None or abs(q[0]) > EX+30 or abs(q[1]) > EZ+30:
                    continue
                if any(math.hypot(q[0]-r[0], q[1]-r[1]) < 26. for r in bridges):
                    continue
                v = (b-a)/np.hypot(*(b-a))
                ends = []
                for s in (-1, 1):
                    k = 2.
                    while k < 46 and at(water_d, q+v*s*k) < 4.6:
                        k += .5
                    ends.append(k+2.)
                mid = q+v*(ends[1]-ends[0])/2
                bridges.append([mid[0], mid[1], v[0], v[1], (ends[0]+ends[1])/2, kind, shallow])
print('bridges', len(bridges))
for b in bridges:
    for s in (-1, 1):
        e = np.array(b[:2])+np.array(b[2:4])*s*b[4]
        d = np.hypot(X-e[0], Z-e[1])
        lift = np.clip((26-d)/18, 0, 1)
        dry = np.clip((chan-.5)/3., 0, 1)
        height = np.maximum(height, 1.95*lift*dry+height*(1-lift*dry))
# Level pads under the objectives, bases and streets keep hulls steady.
for q, r in [(s, 46) for s in SITES]+[(s, 60) for s in BASES]:
    d = np.hypot(X-q[0], Z-q[1])
    k = np.clip((r-d)/(r*.55), 0, 1)*np.clip(chan/9., 0, 1)
    height += (height[d < 26].mean()-height)*k*.9
print('height', height.min().round(2), height.max().round(2), 'slope max',
      np.abs(np.diff(height, axis=1)).max().round(2)/CELL)

# ---------------------------------------------------------------- land cover
def area(**want):
    out = []
    for t, p in ways:
        if len(p) > 3 and near(p) and any(t.get(k) in v for k, v in want.items()):
            out.append(p)
    return out


wood = paint(area(natural=('wood',), landuse=('forest',)))
marsh = paint(area(natural=('wetland',)))
town = paint(area(landuse=('residential', 'retail', 'commercial', 'allotments', 'garages', 'cemetery', 'orchard')))
works = paint(area(landuse=('industrial', 'farmyard', 'brownfield', 'construction', 'railway')))
road_d = line_distance([(p, 0.) for _, p in roads], 24.)
paved = np.zeros((H, W), np.float32)
order = sorted(roads, key=lambda r: -r[0])
for kind, p in order:
    m = paint([], [(p, 24.)])
    paved[m] = [1., .8, .38, 0.][kind]
paved = nd.gaussian_filter(paved, 2.)
rail_lines = [smooth_line(p, 6.) for t, p in ways if t.get('railway') == 'rail' and near(p)]

# ---------------------------------------------------------------- buildings
# At 1:3.2 a cottage is three metres wide. Place full-size houses on a sample of
# the surveyed footprints, so streets keep their real plan and density.
SPEC = {  # w, d, height
    'cottage': (10., 8., 5.6), 'manor': (14., 9., 6.6), 'flat': (25., 11., 13.4), 'hall': (20., 11., 8.6),
    'shed': (25., 13., 7.4), 'church': (11., 18., 11.), 'elevator': (22., 11., 21.), 'ruin': (11., 9., 3.4),
    'garage': (13., 6., 3.2),
}
placed = []
real = []
for t, p in ways:
    if 'building' not in t or len(p) < 4 or not inside(p, EX+50, EZ+50).any():
        continue
    a = .5*abs(np.dot(p[:, 0], np.roll(p[:, 1], 1))-np.dot(p[:, 1], np.roll(p[:, 0], 1)))*SCALE**2
    q = p[:-1].mean(0)
    e = np.diff(p, axis=0)
    e = e[np.hypot(*e.T).argmax()]
    real.append((a, q[0], q[1], abs(e[0]) >= abs(e[1]), t))
lots = np.zeros((H, W), bool)


def fits(x, z, w, d, gap):
    if abs(x) > EX+46 or abs(z) > EZ+46:
        return False
    for q, r in [(s, 33) for s in SITES]+[(s, 38) for s in BASES]:
        if abs(x-q[0]) < r+w/2 and abs(z-q[1]) < r+d/2 and math.hypot(max(0, abs(x-q[0])-w/2), max(0, abs(z-q[1])-d/2)) < r:
            return False
    for b in bridges:
        if math.hypot(x-b[0], z-b[1]) < b[4]+20:
            return False
    a, b = int(z-d/2+GZ), int(z+d/2+GZ)+1
    c, e = int(x-w/2+GX), int(x+w/2+GX)+1
    if a < 0 or c < 0 or b > H or e > W:
        return False
    g = int(gap)
    return (road_d[a:b, c:e].min() > 6.7 and water_d[a:b, c:e].min() > 7.
            and not lots[max(0, a-g):b+g, max(0, c-g):e+g].any())


def put(kind, x, z, turn, gap=5., spread=((0, 0),)):
    w, d, _ = SPEC[kind]
    if turn % 2:
        w, d = d, w
    for dx, dz in spread:
        if fits(x+dx, z+dz, w, d, gap):
            x, z = x+dx, z+dz
            lots[int(z-d/2+GZ):int(z+d/2+GZ)+1, int(x-w/2+GX):int(x+w/2+GX)+1] = True
            placed.append((kind, round(float(x), 1), round(float(z), 1), turn))
            return True
    return False


ring = [(0, 0)]+[(r*math.cos(k*math.pi/6), r*math.sin(k*math.pi/6)) for r in (4, 8, 12, 17, 23, 30, 38, 46) for k in range(12)]
close = [q for q in ring if math.hypot(*q) < 14]


def face(x, z, wide):
    """Quarter turn whose +Z front looks at the nearest street."""
    a, c = int(np.clip(z+GZ, 8, H-9)), int(np.clip(x+GX, 8, W-9))
    dx, dz = road_d[a, c+7]-road_d[a, c-7], road_d[a+7, c]-road_d[a-7, c]
    if wide:
        return 0 if dz < 0 else 2
    return 1 if dx < 0 else 3


churches = []
for t, p in ways:
    if t.get('amenity') == 'place_of_worship' or t.get('building') == 'church':
        q = p.mean(0)
        if inside(q[None], EX, EZ)[0] and not any(math.hypot(q[0]-c[0], q[1]-c[1]) < 60 for c in churches):
            if put('church', q[0], q[1], 0, 5., ring):
                churches.append(placed[-1][1:3])
station = next((p.mean(0) for t, p in ways if t.get('building') == 'train_station'), None)
if station is not None:
    print('station', station)
    put('hall', station[0], station[1], 1, 4., ring)
silos = [p.mean(0) for t, p in ways if t.get('man_made') == 'silo' or t.get('building') == 'silo']
for q in silos:
    if inside(q[None], EX, EZ)[0]:
        put('elevator', q[0], q[1], 1, 6., ring[:40])
for a, x, z, wide, t in sorted(real, key=lambda r: -r[0]):
    if a < 420 or abs(x) > EX+20 or abs(z) > EZ+20:
        continue
    industrial = works[int(np.clip(z+GZ, 0, H-1)), int(np.clip(x+GX, 0, W-1))]
    kind = 'shed' if industrial or a > 1900 else ('flat' if a > 620 else 'hall')
    put(kind, x, z, 0 if wide else 1, 7. if kind == 'shed' else 6., close)
big = len(placed)
rest = [r for r in real if 35 < r[0] < 420]
for i in rng.permutation(len(rest)):
    a, x, z, wide, t = rest[i]
    kind = 'manor' if a > 190 else 'cottage'
    centre = math.hypot(x-SITES[0][0], z-SITES[0][1])
    fire = .30*math.exp(-centre/260)+.10+.16*math.exp(-min(math.hypot(x-s[0], z-s[1]) for s in SITES)/90)
    if t.get('building') == 'ruins' or rng.random() < fire:
        kind = 'ruin'
    put(kind, x, z, face(x, z, wide), 4., close[:13])
# The survey is empty along some streets. Line the residential blocks there too.
homes = town
for kind, p in roads:
    if kind == 3:
        continue
    for a, b in zip(p[:-1:2], p[1::2]):
        v = (b-a)/np.hypot(*(b-a))
        for s in (-1, 1):
            q = a+np.array([-v[1], v[0]])*s*13.
            i, j = int(np.clip(q[1]+GZ, 0, H-1)), int(np.clip(q[0]+GX, 0, W-1))
            if homes[i, j] and rng.random() < .62:
                put('ruin' if rng.random() < .16 else 'cottage', q[0], q[1], face(q[0], q[1], abs(v[0]) > abs(v[1])), 7.)
count = {}
for b in placed:
    count[b[0]] = count.get(b[0], 0)+1
print('buildings', len(real), '->', len(placed), 'large', big, count)

# ---------------------------------------------------------------- textures
def soft(mask, r):
    return nd.gaussian_filter(mask.astype(np.float32), r)


byte = lambda f: (np.clip(f, 0, 1)*255+.5).astype(np.uint8)
route = np.dstack([byte(road_d/20.), byte(paved), byte(.5+water_d/40.), byte(np.maximum(soft(wood, 5), soft(lots, 2.)*.0))])
# Farm parcels: long strips between tracks, each with one crop.
ang = math.radians(24)
yy, xx = np.mgrid[0:H:4, 0:W:4]
px, pz = xx-GX+0., yy-GZ+0.
u, v = px*math.cos(ang)+pz*math.sin(ang), -px*math.sin(ang)+pz*math.cos(ang)
col = np.floor(u/172).astype(int)
row = np.floor((v+col*37)/118).astype(int)
crop = np.array([[rng.integers(0, 5) for _ in range(64)] for _ in range(64)])[(col+32) % 64, (row+32) % 64]
cover = np.dstack([byte(soft(town, 6)[::4, ::4]), byte(soft(works, 6)[::4, ::4]), byte(soft(marsh, 5)[::4, ::4]), (crop*51+25).astype(np.uint8)])

blobs = [np.round(np.clip(height, -8, 120)*256).astype('<i2').tobytes(),
         np.round(np.clip(grid(deep_d), -60, 60)*256).astype('<i2').tobytes(),
         np.round(np.clip(grid(stream_d), -60, 60)*256).astype('<i2').tobytes(),
         route.tobytes(), cover.tobytes()]
out = b'WCBF'+struct.pack('<9I', NX, NZ, CELL, W, H, cover.shape[1], cover.shape[0], len(blobs), 0)
for b in blobs:
    z = zlib.compress(b, 7)
    out += struct.pack('<2I', len(b), len(z))+z
(ROOT/'game/border').mkdir(exist_ok=True)
(ROOT/'game/border/ground.bin').write_bytes(out)
print('ground.bin', len(out))


# ---------------------------------------------------------------- layout script
def v2(p):
    return '['+','.join(f'Vector2({x:.1f},{z:.1f})' for x, z in p)+']'


def patches(mask, step, keep):
    pts = []
    for z in range(-GZ+step//2, GZ, step):
        for x in range(-GX+step//2, GX, step):
            jx, jz = rng.uniform(-step*.45, step*.45, 2)
            i, j = int(np.clip(z+jz+GZ, 0, H-1)), int(np.clip(x+jx+GX, 0, W-1))
            if mask[i, j] and road_d[i, j] > 7. and water_d[i, j] > 2.2 and not lots[max(0, i-4):i+5, max(0, j-4):j+5].any() and rng.random() < keep:
                pts.append((x+jx, z+jz))
    return pts


trees = patches(wood, 9, .86)
# Shelter belts beside the open roads, and willows along the banks.
belt = []
for kind, p in roads:
    if kind > 1:
        continue
    for a, b in zip(p[:-1], p[1:]):
        v = (b-a)/np.hypot(*(b-a))
        for s in (-1, 1):
            q = a+np.array([-v[1], v[0]])*s*rng.uniform(13, 16)
            i, j = int(np.clip(q[1]+GZ, 0, H-1)), int(np.clip(q[0]+GX, 0, W-1))
            if not town[i, j] and not works[i, j] and road_d[i, j] > 11 and water_d[i, j] > 8 and rng.random() < .62:
                belt.append(tuple(q))
willow = patches((water_d > 3) & (water_d < 12) & ~town, 11, .42)
garden = patches(town, 13, .40)
reeds = patches(marsh, 6, .8)+patches((water_d > 2.2) & (water_d < 5.5), 5, .5)
print('trees', len(trees), 'belt', len(belt), 'willow', len(willow), 'garden', len(garden), 'reeds', len(reeds))


def packed(points):
    return 'PackedVector2Array(['+','.join(f'{x:.0f},{z:.0f}' for x, z in points)+'])'


def flat(points):
    return '['+','.join(f'{x:.0f},{z:.0f}' for x, z in points)+']'


KINDS = list(SPEC)
lines = ['extends RefCounted',
         '## Baked by tools/border/bake.py. Do not edit by hand.',
         '## Map data (c) OpenStreetMap contributors, ODbL 1.0. Elevation: NASA SRTM.',
         'const SITES='+v2(SITES), 'const BASES='+v2(BASES),
         'const KINDS='+json.dumps(KINDS),
         'const SPEC=['+','.join(f'Vector3({w},{h},{d})' for w, d, h in SPEC.values())+']']
lines.append('# class (0 highway, 1 street, 2 lane, 3 field track), points')
lines.append('const ROADS=[\n\t'+',\n\t'.join(f'[{k},{v2(simplify(p, .8))}]' for k, p in roads)+'\n]')
lines.append('const RIVERS=[\n\t'+',\n\t'.join(f'[{w:.1f},{v2(simplify(p, .9))}]' for p, w in rivers)+'\n]')
lines.append('const STREAMS=[\n\t'+',\n\t'.join(f'[{w:.1f},{v2(simplify(p, .9))}]' for p, w in streams)+'\n]')
lines.append('const PONDS=['+','.join(v2(simplify(p[:-1], .8)) for p in ponds)+']')
lines.append('const WOODS=['+','.join(v2(simplify(p[:-1], 2.)) for p in area(natural=('wood',), landuse=('forest',)) if len(simplify(p[:-1], 2.)) > 2)+']')
lines.append('const RAILS=['+','.join(v2(simplify(p, .6)) for p in rail_lines)+']')
lines.append('# x, z, direction x, direction z, half length, road class, over a shallow stream')
lines.append('const BRIDGES=[\n\t'+',\n\t'.join('['+','.join(f'{x:.3f}' for x in b[:5])+f',{b[5]},{b[6]}]' for b in bridges)+'\n]')
lines.append('# kind, x, z, quarter turns')
lines.append('const HOUSES=[\n\t'+',\n\t'.join(','.join(f'[{KINDS.index(k)},{x},{z},{t}]' for k, x, z, t in placed[i:i+8]) for i in range(0, len(placed), 8))+'\n]')
for name, pts in (('TREES', trees), ('BELT', belt), ('WILLOW', willow), ('GARDEN', garden), ('REEDS', reeds)):
    lines.append(f'const {name}={flat(pts)}')
(ROOT/'game/border_layout.gd').write_text('\n'.join(lines)+'\n', encoding='utf-8')
print('layout', sum(map(len, lines)))

if '--view' in sys.argv:
    im = np.zeros((H, W, 3), np.uint8)
    hh = nd.zoom(height, (H/NZ, W/NX), order=1)[:H, :W]
    g = np.clip(hh/40, 0, 1)
    im[:] = np.dstack([170+g*60, 178+g*40, 130+g*30]).astype(np.uint8)
    im[town] = im[town]*.85+np.array([30, 24, 24])*.9
    im[wood] = (90, 135, 80)
    im[marsh] = (150, 180, 150)
    im[stream_mask] = (120, 170, 210)
    im[deep_mask] = (50, 105, 170)
    im[(road_d < 3.5)] = (240, 235, 215)
    im[(road_d < 3.5) & (paved > .7)] = (250, 190, 90)
    im[lots] = (60, 45, 45)
    pic = Image.fromarray(im)
    d = ImageDraw.Draw(pic)
    for b in bridges:
        a = (b[0]-b[2]*b[4]+GX, b[1]-b[3]*b[4]+GZ)
        e = (b[0]+b[2]*b[4]+GX, b[1]+b[3]*b[4]+GZ)
        d.line([a, e], fill=(220, 30, 30), width=7)
    for q, c in [(s, (0, 80, 220)) for s in SITES]+[(s, (200, 0, 160)) for s in BASES]:
        d.ellipse([q[0]+GX-40, q[1]+GZ-40, q[0]+GX+40, q[1]+GZ+40], outline=c, width=4)
    d.rectangle([GX-EX, GZ-EZ, GX+EX, GZ+EZ], outline=(0, 0, 0), width=2)
    pic.save(sys.argv[sys.argv.index('--view')+1])
