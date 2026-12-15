"""Offline mesh authoring for Godot 4.5. Run from this directory using Python
with numpy, scipy, embreex, then run bake.gd from the project via godot -s.
Geometry, markings, material noise and vertex occlusion are all procedural.
"""
from pathlib import Path
import math, sys, struct
sys.path.insert(0, str(Path(__file__).parent / 'deps'))
import numpy as np
from math import sin, cos, pi, atan2
from scipy.ndimage import gaussian_filter

from embreex.rtcore_scene import EmbreeScene
from embreex.mesh_construction import TriangleMesh
base=Path(__file__).parent
detail=0
style="olive"
v=lambda *x: np.asarray(x,float)
X,Y,Z=np.eye(3)
origin=0*X
def norm(a):
    return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-9)
def rot(angle,axis=1):
    a,b=(axis+1)%3,(axis+2)%3
    m=np.eye(3);m[a,a]=m[b,b]=cos(angle);m[a,b]=-sin(angle);m[b,a]=sin(angle)
    return m
def color(s,tag=.5):
    return [x/255 for x in bytes.fromhex(s)]+[tag]
def dim(c,s):
    return [min(1,k*s) for k in c[:3]]+c[3:]
iron=color('504941',.3);dark=color('292925',.2);black=color('151718',.1)
rubber=color('322e28',.25);silver=color('978e81',.37)
canvas=color('847355',.58);leather=color('513722',.53)
wood=color('805738',.54);gold=color('bc9653',.6)
glass=color('192a30',.17);light=color('cc3421',.15)
chalk=color('f3edcf',.7);red=color('8a3221',.65)

class Mesh:
    def __init__(self,offset=(0,0,0)):
        self.offset=np.asarray(offset)
        self.p=[];self.n=[];self.c=[];self.uv=[];self.f=[]
        self.motion=(0,0,0,0)
        self.extra_letters=None
    def face(self,points,c,normal=None,reverse=False):
        p=np.asarray(points)
        if normal is None:
            normal=norm(np.cross(p[1]-p[0],p[-1]-p[0]))
            if reverse:normal=-normal
        n=np.broadcast_to(normal,p.shape)
        i=len(self.p)
        self.p.extend(p);self.n.extend(n)
        self.c.extend([c]*len(p));self.uv.extend([self.motion]*len(p))
        if reverse:self.f.extend((i,i+j,i+j+1) for j in range(1,len(p)-1))
        else:self.f.extend((i,i+j+1,i+j) for j in range(1,len(p)-1))
    def data(self):
        self.p=np.array(self.p);self.n=np.array(self.n);self.c=np.array(self.c)
        self.uv=np.array(self.uv);self.f=np.array(self.f)
    def refine(self):
        # Enrich only broad, static panels for the vertex occlusion pass.
        data=np.column_stack((self.p,self.n,self.c,self.uv))
        tri=self.f
        out=[]
        for _ in range(7):
            p=data[tri,0:3]
            a,b,c=p[:,0],p[:,1],p[:,2]
            large=(np.linalg.norm(np.cross(b-a,c-a),axis=1)>.039)
            large &= (data[tri[:,0],12]==0)
            if not large.any():break
            out.append(tri[~large])
            t=tri[large]
            edges=data[t,0:3]-np.roll(data[t,0:3],-1,axis=1)
            k=(edges*edges).sum(axis=2).argmax(axis=1)
            i=np.arange(len(k))
            a,b,c=t[i,k],t[i,(k+1)%3],t[i,(k+2)%3]
            mid=(data[a]+data[b])*.5
            mid[:,3:6]=norm(mid[:,3:6])
            d=i+len(data)
            tri=np.vstack([np.column_stack((a,d,c)),np.column_stack((d,b,c))])
            data=np.vstack([data,mid])
        self.f=np.vstack(out+[tri])
        self.p,self.n,self.c,self.uv=data[:,:3],data[:,3:6],data[:,6:10],data[:,10:]
    def add_letters(self):
        # Alternative glyphs use the same panels. Bake only the original 32
        # to keep its occlusion and avoid printing every number into the paint.
        extra=self.extra_letters
        if extra is None:return
        extra.data()
        self.f=np.vstack([self.f,extra.f+len(self.p)])
        for attr in ['p','n','c','uv']:
            setattr(self,attr,np.vstack([getattr(self,attr),getattr(extra,attr)]))
    def export(self,path):
        # Each brush has its own hard edges; share identical vertices.
        a=np.hstack((self.p,self.n,self.c,self.uv)).round(6).astype('f')
        uniq,re=np.unique(a,axis=0,return_inverse=True)
        inds=re.reshape(-1)[self.f].astype('i')
        print(path.name,len(uniq),'verts',len(inds),'triangles')
        with path.open('wb') as out:
            out.write(struct.pack('II',len(uniq),len(inds)*3))
            for sel in [slice(0,3),slice(3,6),slice(6,10),slice(10,12),slice(12,14)]:
                out.write(uniq[:,sel].tobytes())
            out.write(inds.tobytes())

def loft(rings,c,smooth=False,cap=True):
    rings=np.array(rings)
    if cap:
        m.face(rings[0],c);m.face(rings[-1],c,reverse=True)
    edges=np.roll(rings,-1,axis=1)-rings
    sides=np.diff(rings,axis=0)
    fn=norm(np.cross(sides,edges[:-1]))
    if smooth:
        ns=norm(fn+np.roll(fn,1,axis=1))
        if smooth==2:
            ns=norm(np.vstack([ns[:1],ns])+np.vstack([ns,ns[-1:]]))
    for i,(r,s) in enumerate(zip(rings,rings[1:])):
        for j in range(len(r)):
            n=None
            if smooth:
                k=i+1 if smooth==2 else i
                n=[ns[i,j-1],ns[k,j-1],ns[k,j],ns[i,j]]
            m.face([r[j-1],s[j-1],s[j],r[j]],c,n)
def frame(direction):
    y=norm(np.asarray(direction))
    x=norm(np.cross(y,Z if abs(y[2])<.98 else X));z=np.cross(x,y)
    return np.array([x,y,z]).T
def profile(o,axis,keys,c,n=12,soft=True,cap=True):
    if detail:
        radius=max(t[1] for t in keys)
        if radius < (.018 if detail==1 else .058):return
        n=min(n,12 if detail==1 else 8)
    M=frame(axis)
    angle=np.arange(n)*2*pi/n
    circ=np.outer(np.cos(angle),M[:,0])+np.outer(np.sin(angle),M[:,2])
    loft([o+dist*M[:,1]+r*circ for dist,r in keys],c,soft,cap)
def cyl(o,axis,r,h,c,n=12,b=0):
    keys=[(-h*.5,r),(h*.5,r)]
    if b>0 and not detail:keys=[(-h*.5,r-b),(-h*.5+b,r),(h*.5-b,r),(h*.5,r-b)]
    profile(o,axis,keys,c,n,n>=10)
def line(a,b,r,c,n=8):
    a=np.array(a);b=np.array(b);cyl((a+b)*.5,b-a,r,np.linalg.norm(b-a),c,n)
def pipe(p,r,c,n=8):
    for a,b in zip(p,p[1:]):line(a,b,r,c,n)
def rect(x,z,bevel=0,shift=0):
    if bevel==0:return np.array([[-x,-z],[x,-z],[x,z],[-x,z]])+[0,shift]
    return np.array([[-x+bevel,-z],[x-bevel,-z],[x,-z+bevel],[x,z-bevel],[x-bevel,z],[-x+bevel,z],[-x,z-bevel],[-x,-z+bevel]])+[0,shift]
def layer(y,x,f,b,k):
    p=rect(x,(b-f)*.5,k,(f+b)*.5)
    return np.column_stack((p[:,0],np.full(len(p),y),p[:,1]))
def box(o,d,c,b=0,R=None):
    if detail:
        if m.motion[2]>=0 and sorted(d)[1] < (.046 if detail==1 else .123):return
        if detail==2 or b<.04:b=0
    x,y,z=np.array(d)*.5
    b=min(b,x*.78,y*.78,z*.78)
    if b:
        rings=[layer(-y,x-b,-z+b,z-b,b*.4),layer(-y+b,x,-z,z,b),layer(y-b,x,-z,z,b),layer(y,x-b,-z+b,z-b,b*.4)]
    else:rings=[layer(-y,x,-z,z,0),layer(y,x,-z,z,0)]
    r=np.array(rings)
    if R is not None:r=r@R.T
    loft(np.array(o)+r,c)
def star(o,right,up,size):
    o=np.array(o)
    def at(i):
        a=i*pi/5
        return o+(sin(a)*right+cos(a)*up)*size*(1 if i%2==0 else .385)
    def at2(i,r):
        a=2*pi*i/50
        return o+(sin(a)*right+cos(a)*up)*size*r
    for i in range(10):
        m.face([o,at(i+1),at(i)],chalk)
    for i in range(50):
        if i%10>0 and size>=.18:m.face([at2(i,1.15),at2(i+1,1.15),at2(i+1,1.045),at2(i,1.045)],chalk,reverse=True)
GLYPHS={
'0':'27,0 14,0 0,14 0,86 14,100 27,100 27,83 22,83 19,80 19,20 22,17 27,17/33,0 46,0 60,14 60,86 46,100 33,100 33,83 38,83 41,80 41,20 38,17 33,17',
'1':'10,11 26,0 41,0 41,83 53,83 53,100 8,100 8,83 21,83 21,23 10,25',
'2':'0,31 0,14 14,0 46,0 60,14 60,42 47,55 29,49 41,38 41,21 37,17 23,17 19,21 19,31/25,53 43,59 19,81 19,83 44,83 44,75 60,75 60,100 0,100 0,77',
'3':'0,0 60,0 60,15 32,41 46,41 60,55 60,65 41,65 41,61 37,57 17,57 17,44 38,17 17,17 17,25 0,25/41,70 60,70 60,86 46,100 14,100 0,86 0,69 19,69 19,79 23,83 37,83 41,79',
'4':'30,0 40,0 40,27 20,60 29,60 29,76 0,76 0,56/35,33 53,33 53,60 62,60 62,76 53,76 53,100 35,100',
'5':'0,0 60,0 60,17 19,17 19,36 46,36 60,50 60,61 41,61 41,57 37,53 0,53/41,66 60,66 60,86 46,100 14,100 0,86 0,69 19,69 19,79 23,83 37,83 41,79',
'6':'0,14 14,0 46,0 60,14 60,27 41,27 41,21 37,17 23,17 19,21 19,79 23,83 26,83 26,100 14,100 0,86/24,38 46,38 60,52 60,86 46,100 32,100 32,83 37,83 41,79 41,59 37,55 24,55',
'7':'0,0 60,0 60,17 34,100 12,100 39,17 17,17 17,29 0,29',
'8':'27,0 14,0 0,14 0,40 9,49 0,58 0,86 14,100 27,100 27,83 23,83 19,79 19,62 23,58 27,58 27,41 23,41 19,37 19,21 23,17 27,17/33,0 46,0 60,14 60,40 51,49 60,58 60,86 46,100 33,100 33,83 37,83 41,79 41,62 37,58 33,58 33,41 37,41 41,37 41,21 37,17 33,17',
'9':'33,0 46,0 60,14 60,86 46,100 14,100 0,86 0,74 19,74 19,79 23,83 37,83 41,79 41,21 37,17 33,17/27,0 14,0 0,14 0,47 14,61 36,61 36,44 23,44 19,40 19,21 23,17 27,17',
'U':'0,0 19,0 19,79 23,83 37,83 41,79 41,0 60,0 60,86 46,100 14,100 0,86',
'S':'41,30 41,21 37,17 23,17 19,21 19,34 46,47 30,59 0,45 0,14 14,0 46,0 60,14 60,30/50,50 60,55 60,86 46,100 14,100 0,86 0,70 19,70 19,79 23,83 37,83 41,79 41,65 35,62',
'A':'19,0 40,0 63,100 43,100 40,80 26,80 26,63 36,63 30,25 17,100 -3,100',
'-':'6,43 54,43 54,57 6,57',
' ':''
}

def stencil(o,x,y,s,h,c):
    def letter(d,center,mesh=m):
        for shape in GLYPHS[d].split('/'):
            if not shape:continue
            poly=[list(map(int,pt.split(','))) for pt in shape.split()]
            ys=sorted({k[1] for k in poly})
            for top,bot in zip(ys,ys[1:]):
                spans=[]
                for u,w in zip(poly[-1:]+poly[:-1],poly):
                    if min(u[1],w[1])>top or max(u[1],w[1])<bot:continue
                    l=lambda yy: u[0]+(yy-u[1])*(w[0]-u[0])/(w[1]-u[1])
                    spans.append((l(top),l(bot)))
                spans.sort(key=lambda z:sum(z))
                point=lambda xx,yy:center+x*(xx-30)*h*.01+y*(50-yy)*h*.01
                for (a,b),(d,e) in zip(spans[::2],spans[1::2]):
                    pts=[point(b,bot),point(e,bot),point(d,top),point(a,top)]
                    if abs(a-d)<1e-5:pts.pop()
                    if abs(b-e)<1e-5:pts.pop(0)
                    if len(pts)>=3:mesh.face(pts,c)
    for i,d in enumerate(s):
        center=o+(i-(len(s)-1)/2)*.754*h*x
        if enemy and s=='41':
            for j in range(10):
                m.motion=(0,0,i-2,j)
                letter(str(j),center)
            m.motion=(0,0,0,0)
        elif not enemy and s in ('32','4A - 32') and i>=len(s)-2:
            if m.extra_letters is None:m.extra_letters=Mesh(m.offset)
            for j in range(10):
                target=m if j==int(d) else m.extra_letters
                target.motion=(0,0,i-len(s),j)
                letter(str(j),center,target)
            m.motion=(0,0,0,0)
        else:letter(d,center)

def bake(meshes):
    P=[];N=[];F=[];off=0
    for elem in meshes:
        elem.data()
        if not detail:elem.refine()
        P.append(elem.p+elem.offset);N.append(elem.n);F.append(elem.f+off);off+=len(elem.p)
    ps=np.vstack(P).astype('f');ns=np.vstack(N).astype('f')
    scene=EmbreeScene();geo=TriangleMesh(scene,ps,np.vstack(F).astype('i'))
    rng=np.random.default_rng(877);k=24
    occ=np.zeros(len(ps));ori=ps+ns*.009
    for _ in range(k):
        rays=norm(ns+norm(rng.standard_normal(ps.shape,dtype='f')))
        dist=rng.uniform(.03,.78,len(ps)).astype('f')
        result=scene.run(ori,rays,dist)
        occ+=result>=0
    cursor=0
    for elem in meshes:
        ao=occ[cursor:cursor+len(elem.p)]/k
        elem.c[:,:3]*=1-ao[:,None]*.58
        cursor+=len(elem.p)
def weather_map():
    rng=np.random.default_rng(913)
    def noise(scale):
        a=gaussian_filter(rng.standard_normal((1024,1024)),scale,mode='wrap')
        return a/a.std()
    f=noise(.1);b=noise(1.5);d=noise(7);g=noise(32);h=noise(80)
    cloud=(g+h*.8+d*.6+b*.32+f*.27)*.58
    paint=(d*.9+b*.54+f*.7+g*.2)*.76
    rust=(noise((27,1))*.55+noise((8,.6))*.56+f*.73)
    tex=(np.dstack([cloud,paint,rust,f])*.188+.5).clip(0,1)
    (base/'weather.raw').write_bytes(np.uint8(tex*255).tobytes())
def wheel(x,y,z,r,s,gear=False,kind=0):
    m.motion=(y,z,r,0)
    o=np.array([x,y,z]);A=s*X
    if detail:
        cyl(o,A,r,.36,iron if gear else rubber,12)
        cyl(o+.192*A,A,r*.85,.04,metal,12)
        cyl(o+.221*A,A,r*.25,.03,edge,8)
        m.motion=(0,0,0,0)
        return
    n=20 if kind<2 else 12
    profile(o,A,[(-.19,r*.8),(-.17,r*.975),(-.13,r),(-.05,r),(-.036,.89*r),(.034,.89*r),(.05,r),(.16,r),(.18,r*.93)],iron if gear else rubber,n)
    profile(o,A,[(.169,r*.855),(.19,r*.88),(.202,r*.82),(.187,r*.65),(.19,r*.53),(.22,r*.35),(.22,r*.25),(.236,r*.23)],metal,n)
    cyl(o+.234*A,A,r*.222,.024,edge,8)
    cyl(o+.247*A,A,r*.131,.012,iron,8)
    for i in range(6 if not gear else 8):
        a=i*2*pi/(6 if not gear else 8)
        D=Y*cos(a)+Z*sin(a)
        if kind<2:
            cyl(o+.219*A+D*.32*r,A,.019,.026,silver,6)
            cyl(o+.192*A+D*.625*r,A,r*.14,.015,dark,8)
    if gear:
        for i in range(14):
            a=i*2*pi/14
            box(o+(Y*cos(a)+Z*sin(a))*r,(.37,.052,.075),iron,R=rot(a,0))
    m.motion=(0,0,0,0)
def make_path():
    r=.36
    parts=[]
    def track(y,z,a,b):
        if a!=b:
            length=(b-a)*r
            parts.append((length,lambda l:(y-r*cos(a+l/r),z+r*sin(a+l/r),a+l/r)))
    def straight(y,z,a,length):
        parts.append((length,lambda l:(y+l*sin(a),z+l*cos(a),a)))
    c=atan2(.295,.62)
    d=math.hypot(.295,.62)
    straight(.06,-1.86,0,3.72)
    track(.42,1.86,0,c)
    straight(.42-r*cos(c),1.86+r*sin(c),c,d)
    track(.715,2.48,c,pi)
    straight(1.075,2.48,pi,4.96)
    track(.715,-2.48,pi,2*pi-c)
    straight(.715-r*cos(c),-2.48-r*sin(c),2*pi-c,d)
    track(.42,-1.86,2*pi-c,2*pi)
    return parts
def tracks(s, *, running_only=False, lift=0., links=80):
    x=s*1.255
    parts=make_path()
    pitch=sum(d for d,_ in parts)/links
    def around(t):
        for d,f in parts:
            if t<d:return f(t)
            t-=d
    for i in range(links):
        y,z,a=around(i*pitch);ny,nz,na=around(((i+1)%links)*pitch)
        if lift:
            # Elevated top runs keep the lower row of pads on the ground.
            y += lift * (y-.06)/1.015
            ny += lift * (ny-.06)/1.015
        R=rot(-a,0);o=v(x,y,z)
        m.motion=(ny-y,nz-z,1,1/pitch)
        start=len(m.p)
        box(o,(.515,.073,pitch*.975),iron,R=R)
        if detail<2:box(o-R[:,1]*.043,(.4,.028,pitch*.8),rubber,R=R)
        for side in ([] if detail else [-1,1]):
            box(o+X*.245*side,(.063,.105,pitch*.65),dim(iron,1.25),R=R)
            box(o-R[:,1]*.052+X*.104*side,(.218,.023,.029),dim(silver,.86),R=R@rot(.36*side))
        p=np.array(m.p[start:])
        dp=(p-o)@(rot(a-na,0).T)-p+o+v(0,ny-y,nz-z)
        m.uv[start:]=[(k[1],k[2],1,1/pitch) for k in dp]
    m.motion=(0,0,0,0)
    if running_only:return
    for z in [-2.48,2.48]:
        wheel(x,.715,z,.299,s,True)
        line([x,.715,z],[0.8*s,.8,z*.86],.16,dk,10)
    for z in [-1.5,0,1.5]:
        wheel(x,.87,z,.167,s,False,2)
        line([x,.87,z],[x-s*.32,.87,z],.087,dk)
    if style in ('cedar','birch','slate'):
        count={'cedar':5,'birch':6,'slate':7}[style]
        for j in range(count):
            z=-1.81+j*3.62/(count-1)
            radius=.433 if count==5 else (.378 if count==6 else .361)
            wheel(x-.07*s*(j%2),.103+radius,z,radius,s)
            line([x-s*.22,.47,z],[s*.92,.73,z+.14],.081,dk)
    elif enemy:
        for j in range(8):
            z=-1.84+j*(3.68/7)
            wheel(x-.065*s*(j%2),.422,z,.321,s)
            line([x-s*.24,.422,z],[s*.92,.7,z+.25],.081,dk)
    else:
        for z in [-1.47,0,1.47]:
            for q in [-1,1]:wheel(x,.42,z+.352*q,.314,s)
            box([x,.735,z],(.446,.32,.476),dk,.046)
            for q in [-1,1]:
                line([x+.198*s,.62,z+.087*q],[x+.198*s,.42,z+.353*q],.072,metal,6)
            box([x+.205*s,.709,z],(.094,.18,.455),metal,.025)
            for q in [-1,1]:
                cyl([x+.26*s,.71,z+.145*q],X,.037,.025,edge,6)
    box([x,1.175,0],(.627,.08,5.72),metal,.027)
    box([x+s*.315,1.203,.03],(.034,.092,5.6),edge)
    if style=='slate':
        for j in range(4):
            z=-1.92+j*1.28
            box([s*1.571,1.144,z],(.054,.227,1.259),metal,.016)
            for q in (-1,1):cyl([s*1.607,1.187,z+q*.55],X,.024,.02,edge,6)
    elif enemy:
        for j in range(5):
            z=-1.85+j*.93
            box([s*1.561,1.025,z],(.044,.512,.915),metal,.011,rot(-.07*s,2))
            for q in [-1,1]:
                cyl([s*1.603,1.194,z+q*.311],X,.027,.032,edge,6)
    else:
        for j in range(8):
            z=-2.30+j*.65
            line([x+s*.285,1.188,z],[s*1.24,1.336,z],.027,dk,5)
def grille(o,w,h,n,R=np.eye(3)):
    o=np.array(o)
    box(o,(w,.035,h),dk,.01,R)
    box(o+R[:,1]*.018,(w-.054,.022,h-.054),black,R=R)
    for i in range(n):
        p=o+R[:,1]*.041+R[:,2]*((i+.5)/n-.5)*(h-.061)
        box(p,[w-.061,.018,(h-.061)*.69/n],dim(metal,.82),R=R@rot(.32,0))
    box(o+R[:,1]*.056,(.032,.016,h),edge,R=R)
def grip(o,u,v,l=.15,r=.013,c=None):
    if c is None:c=dk
    a=np.array(o)-u*l*.5;b=np.array(o)+u*l*.5
    pipe([a,a+v*.058,b+v*.058,b],r,c)
def roll(o,axis,length,r,c):
    o=np.array(o);a=norm(axis)
    ks=[]
    for i in range(24):
        t=i/23-.5
        k=1+.035*sin(i*1.61)-.16*(abs(t)*2)**6
        if i in [4,19]:k=.86
        ks.append((t*length,r*k))
    profile(o,a,ks,c,16,2)
    for s in [-1,1]:
        cyl(o+a*length*.326*s,a,r*1.023,length*.069,leather,16)
        for j in range(3):
            cyl(o+a*s*(length*.5+j*.003),a,r*(.77-j*.245),.006,dim(c,[.56,.8,.58][j]),16)
        box(o+a*length*.326*s+Y*r*.97,[.056,.024,.063],gold,.004)
def crate(o,w,d,h,a):
    R=rot(a)
    o=np.array(o)
    def b(co,di,c):box(o+R@np.array(co),di,c,R=R)
    b((0,0,0),(w,h,d),wood)
    for s in [-1,1]:
        b((s*w*.39,0,0),(.06,h+.036,d+.04),dim(wood,1.27))
        b((0,h*.35,s*d*.505),(w,.05,.018),dim(wood,1.12))
        b((0,-h*.35,s*d*.505),(w,.05,.018),dim(wood,1.12))
        b((s*w*.278,0,0),(.029,h+.022,d+.032),iron)
    for j in [-1,0,1]:b((0,h*.5,j*d*.22),(w,.012,.006),dark)
def can(o,c,a):
    R=rot(a)
    o=np.array(o)
    box(o,(.288,.405,.162),c,.036,R)
    for s in [-1,1]:
        line(o+R@v(-.103,-.12*s,.078),o+R@v(.103,.12*s,.078),.012,dim(c,1.17),6)
    grip(o+Y*.19,R[:,0],Y,.13,.019,c)
    cyl(o+R[:,0]*.1+Y*.196,Y,.042,.036,dark,8)
def taillight(s):
    o=v(s*1.246,1.295,2.793)
    box(o,[.175,.18,.102],dk,.025)
    cyl(o+Z*.059,Z,.071,.041,black,14)
    cyl(o+Z*.076,Z,.054,.019,light,14,.006)
    box(o+Z*.088,[.13,.013,.014],iron)
    box(o+Y*.093,[.192,.015,.164],dk)
def front_pack():
    # Detail on the sloped forward casting, plus a braided tow cable.
    if enemy:
        a=.594
        mid=v(0,1.384,-2.527)
        w=.832
    else:
        a=.598
        mid=v(0,1.405,-2.525)
        w=.681
    R=rot(pi/2-a,0)
    up=R[:,1];n=-R[:,2]
    # Local Z faces the vehicle interior, local Y runs up the sloping plate.
    def plate(x,h,d):
        return mid+X*x+up*h+n*d
    for sign in [-1,1]:
        x=w*sign
        for j in [-1,0,1]:
            o=plate(x,j*.134,.045)
            box(o,(.409,.125,.055),iron,R=R)
            box(o+n*.036,(.284,.104,.028),rubber,R=R)
            box(o+n*.056,(.254,.024,.018),dim(silver,.77),R=R)
            for q in [-1,1]:
                box(o+X*q*.179+n*.027,(.039,.082,.041),dim(iron,1.28),R=R)
                cyl(o+X*q*.181+n*.049,n,.018,.012,iron,6)
        box(plate(x,-.221,.045),(.473,.047,.124),dk,R=R)
        for q in [-1,1]:
            box(plate(x+q*.166,.016,.102),(.029,.514,.037),edge,R=R)
            cyl(plate(x+q*.166,.243,.123),n,.019,.013,iron,6)
    if not enemy:
        # The edge trim follows the lower casting.
        for x in [-.94,-.75,-.56,-.37,-.18,0,.18,.37,.56,.75,.94]:
            cyl([x,1.031,-2.847],Z,.027,.038,edge,6)
        box([0,1.035,-2.819],(1.948,.075,.071),dk,.016)
        rope=[v(.739,.779,-2.938),v(.595,.708,-2.901),v(.363,.676,-2.861),v(.004,.646,-2.832),v(-.311,.674,-2.848),v(-.6,.719,-2.891),v(-.731,.773,-2.932)]
        pipe(rope,.028,dim(silver,.66),8)
        for q in [-1,1]:
            cyl([q*.664,.736,-2.917],X,.042,.088,iron,8)
    else:
        # Distinctive winter stowage and asymmetric spare wheels.
        for x in [-.416,.416]:
            o=v(x,1.085,-2.857)
            cyl(o,Z,.294,.119,rubber,22,.024)
            cyl(o-Z*.059,Z,.233,.074,metal,22,.014)
            cyl(o-Z*.105,Z,.086,.044,dk,10)
            cyl(o-Z*.126,Z,.05,.024,iron,6)
            for j in range(8):
                a=j*pi/4
                cyl(o+v(cos(a)*.166,sin(a)*.166,-.098),Z,.036,.008,dark,8)
        for s in [-1,1]:
            line([1.343*s,1.358,.129],[1.343*s,1.358,2.592],.104,wood,12)
            for z in [.113,2.615]:
                cyl([1.343*s,1.358,z],Z,.094,.071,dim(canvas,1.055),12)
                cyl([1.343*s,1.358,z+.038*(1 if z>1. else -1)],Z,.067,.011,dim(wood,.82),10)
            for z in [.547,2.127]:
                cyl([1.343*s,1.359,z],Z,.115,.068,iron,14)
            for z in [-2.079,-1.185,-.236,.697,1.618,2.184]:
                box([1.58*s,1.223,z],(.045,.087,.094),iron)
                cyl([1.61*s,1.224,z],X,.018,.023,edge,6)
def rear_trim():
    # Rear vent frames, hinged covers, and small metal tie-downs.
    for s in [-1,1]:
        box([.548*s,.992,2.914],[.022,.324,.031],iron)
        for j in range(5):
            box([.274*s,.99+(j-2)*.052,2.92],[.527,.021,.04],dim(metal,.78),R=rot(.135,0))
        for x in [s*.347]:
            cyl([x,1.473,2.863],X,.036,.246,dim(metal,.71),10)
            box([x,1.449,2.882],(.085,.081,.03),edge,.007)
        for z in [1.16,1.97]:
            grip([1.254*s,1.288,z],Z,X*s,.187,.014,dk)
        # Rear lamps sit on their own mounts.
        box([s*1.216,1.268,2.726],(.155,.143,.129),dk,.011)
        line([1.264*s,1.157,2.735],[1.264*s,1.31,2.841],.017,iron)
        for q in [-1,1]:
            cyl([s*1.228+q*.047,1.332,2.866],Z,.011,.013,silver,6)
        line([.887*s,1.181,2.898],[.887*s,1.087,2.888],.036,dim(iron,.8))
        # Tie straps over the stowage, hanging loop on the shelf.
        grip([s*.824,1.663,2.751],X,Z,.104,.012,iron)
        if style=='olive' and s==1:
            for x in [.328,.793]:
                pipe([[x,1.689,2.754],[x,2.116,2.644],[x,2.218,2.51],[x,2.164,2.36],[x,1.697,2.12]],.013,leather,6)
        if style=='olive' and s==-1:
            box([-.656,1.789,2.566],(.706,.053,.025),leather)
            box([-.561,1.789,2.582],(.067,.046,.024),iron)

def red_star(o,right,up,r):
    for scale,shade,depth in [(1.1,chalk,.0),(1.,color('bd3225',.7),.005)]:
        center=o+np.cross(right,up)*depth
        def pt(i):
            a=i*pi/5
            return center+(sin(a)*right+cos(a)*up)*r*scale*(1 if i%2==0 else .405)
        for i in range(10):m.face([center,pt(i+1),pt(i)],shade)

def field_pack():
    # Folded blanket bundles, roof rack and a loose coil of rope.
    if style=='slate':
        box([0,1.369,-2.554],(2.616,.437,.389),metal,.038)
        box([0,1.591,-2.476],(2.63,.037,.566),edge,.008)
        box([0,1.298,-2.761],(1.1,.239,.042),dk,.014)
        stencil(v(0,1.302,-2.786),-X,Y,'41',.204,chalk)
        for side in [-1,1]:
            for j in range(4):
                x=side*(.63+.149*j)
                box((x,1.323,-2.76),(.136,.303,.072),iron,.013)
                box((x,1.329,-2.801),(.091,.239,.023),dark,.008)
            box((side*1.488,1.391,.15),(.14,.29,4.1),dk,.032)
            for j in range(4):
                box((side*1.555,1.394,-1.53+1.09*j),(.041,.303,.985),metal,.009)
        for j in range(4):
            can([-.518+j*.342,1.857,1.69],dim(metal,.82+.08*j),.042)
    else:
        for side in [-1,1]:
            for j in range(2 if style=='birch' else 1):
                o=v(side*1.403,1.467,1.98-1.23*j)
                cyl(o,Z,.237,1.17,metal,22,.021)
                for t in (-1,1):
                    cyl(o+Z*.582*t,Z,.241,.032,edge,22)
                    cyl(o+Z*.599*t,Z,.197,.014,dk,22)
                    cyl(o+Z*.611*t+Y*.121,Z,.039,.031,metal,10)
                    cyl(o+Z*.35*t,Z,.245,.064,iron,22)
            crate([side*1.308,1.378,-1.37],.366,.844,.327,0)
        if style=='cedar':
            roll([1.368,1.428,.014],Z,1.83,.176,canvas)
            line([-1.38,1.354,-.85],[-1.38,1.354,1.19],.124,wood,16)
            for z in (-.521,.923):cyl([-1.38,1.354,z],Z,.131,.063,iron,16)
        else:
            roll([0,1.817,1.627],X,1.688,.178,dim(canvas,.74))
        for j in range(3):
            pipe([[-.92,1.124+j*.029,-2.84],[-.44,1.006+j*.029,-2.842],[.29,1.038+j*.029,-2.84],[.91,1.154+j*.029,-2.84]],.021,iron,8)
        for side in [-1,1]:
            for j in range(3):
                box([side*.775,1.27+j*.095,-2.645+j*.132],(.428,.136,.077),iron,.009,rot(.93,0))
        red_star(v(0,1.396,-2.546),-X,v(0,.579,.815),.212)

def hull(loan=False):
    if style in ('olive','winter'):front_pack()
    else:field_pack()
    rear_trim()
    for s in [-1,1]:tracks(s)
    loft([layer(.305,.851,-2.311,2.313,.23),layer(.63,1.009,-2.726,2.726,.175),layer(1.165,1.015,-2.793,2.73,.133)],dk)
    if style=='slate':
        loft([layer(1.11,1.478,-2.769,2.712,.103),layer(1.613,1.445,-2.383,2.672,.076),layer(1.651,1.385,-2.339,2.601,.052)],metal)
    elif style in ('cedar','birch'):
        loft([layer(1.088,1.437,-2.914,2.726,.119),layer(1.618,1.102,-2.181,2.557,.19),layer(1.641,1.064,-2.138,2.528,.18)],metal)
    elif enemy:
        loft([layer(1.118,1.45,-2.889,2.75,.126),layer(1.615,1.232,-2.155,2.56,.096),layer(1.645,1.195,-2.135,2.519,.096)],metal)
    else:
        loft([layer(.987,1.013,-2.84,2.702,.2),layer(1.22,1.306,-2.782,2.725,.157),layer(1.585,1.284,-2.247,2.562,.147),layer(1.635,1.232,-2.177,2.511,.136)],metal)
    cyl([0,1.638,-.28],Y,1.082,.134,dk,44,.032)
    # Forward crew hatches, lamps and flared mud shields.
    for s in [-1,1]:
        x=s*.6
        profile([x,1.635,-1.651],Y,[(0,.323),(.055,.315),(.082,.281)],dk,20)
        cyl([x,1.725,-1.651],Y,.265,.035,metal,20,.012)
        grip([x,1.746,-1.598],X,Y)
        box([x,1.773,-1.819],(.22,.111,.089),dk,.018)
        box([x,1.778,-1.865],(.17,.061,.015),glass)
        box([x,1.833,-1.84],(.251,.017,.142),edge)
        a=v(s*1.1,1.543,-2.478)
        line(a,a-Y*.234,.036,dk)
        cyl(a,Z,.111,.162,dk,16,.019)
        cyl(a-Z*.08,Z,.088,.023,silver,16)
        cyl(a-Z*.091,Z,.072,.012,color('d4c8a5',.17),16)
        pipe([a-X*.14-Y*.158,a-X*.14+Y*.121,a+X*.14+Y*.121,a+X*.14-Y*.158],.015,iron)
        for z in [-2.88,2.88]:
            box([s*1.252,1.084,z],(.622,.303,.051),dim(metal,.88),.01,rot((1 if z>0 else -1)*.33,0))
            for q in [-1,0,1]:cyl([s*1.252+q*.195,1.173,z*1.003],Z,.021,.032,edge,6)
        # Side stowage and markings.
        if style in ('cedar','birch'):
            for k in range(4):
                grip([s*1.301,1.307,-.91+k*.589],Z,X*s,.176,.019)
        elif style=='slate':
            box([s*1.584,1.363,-.44],(.045,.322,.733),dk,.012)
            stencil(v(s*1.612,1.363,-.44),-Z*s,Y,'41',.263,chalk)
        elif not enemy:
            box([s*1.309,1.398,-.041],(.034,.333,2.031),metal,.009)
            stencil(v(s*1.332,1.437,.0),-Z*s,Y,'32' if loan else 'USA 303852',.218 if loan else .151,chalk)
            box([s*1.312,1.396,-1.48],(.041,.341,.449),metal,.01)
            star(v(s*1.338,1.396,-1.48),-Z*s,Y,.142)
        else:
            box([s*1.569,1.014,-.02],(.04,.43,.62),dk)
            stencil(v(s*1.595,1.014,-.02),-Z*s,Y,'41',.258,chalk)
        taillight(s)
        # Rear grill & hinges.
        grille([s*.454,1.642,1.613],.813,1.126,15)
        box([s*1.063,1.658,1.705],(.284,.049,1.455),dim(metal,.87),.01)
        for z in [1.128,1.784,2.31]:
            cyl([s*1.062,1.692,z],Y,.092,.033,dk,10)
            box([s*1.062,1.711,z],(.107,.032,.033),edge)
        box([s*.867,1.243,2.769],(.31,.332,.187),dk,.03)
        cyl([s*.867,1.252,2.871],Z,.123,.122,iron,14)
        cyl([s*.867,1.252,2.935],Z,.089,.009,black,14)
        # Towing loops and cable run.
        for z in [-2.765,2.735]:
            p=v(.711*s,.779,z)
            box(p,(.252,.208,.214),dk,.039)
            grip(p+Z*.087*np.sign(z),X,Z*np.sign(z)*2.26,.164,.033,iron)
        for j in range(7):cyl([s*(.08+j*.139),.614,2.733],Z,.022,.027,edge,6)
    box((0,1.129,2.766),(1.349,.788,.194),dim(metal,.89),.046)
    grille([0,.992,2.859],1.098,.312,5,rot(pi/2,0))
    if style=='olive':
        stencil(v(0,1.323,2.874),X,Y,'4A - 32',.145,chalk)
        # Sloped plate star.
        star(v(0,1.415,-2.515),-X,v(0,.57,.821),.243)
    for k in [-1,1]:
        for j in range(4):
            cyl([k*.611,.862+j*.183,2.864],Z,.026,.026,edge,6)
    # Stowage carried on rear deck.
    box([0,1.638,2.477],[2.12,.083,.583],dk,.019)
    if style in ('cedar','birch'):
        stencil(v(0,1.32,2.879),X,Y,'32',.183,chalk)
        crate([-.553,1.833,2.391],.774,.483,.294,-.041)
        roll([.436,1.827,2.43],X,1.052,.164,dim(canvas,.91))
        if style=='birch':
            roll([-.529,2.077,2.39],X,.764,.113,canvas)
    elif not enemy:
        crate([.559,1.824,2.438],.752,.454,.286,-.053)
        roll([.568,2.094,2.479],X,.698,.132,dim(canvas,.84))
        for i in range(2):can([-.817+.342*i,1.881,2.472],dim(metal,1.11 if i else .72),.069-i*.139)
        roll([-.041,1.819,2.47],Z,.433,.145,canvas)
        for j in [1.351,1.952]:
            grip([1.177,1.69,j],X,Y,.164,.016,iron)
        line([1.177,1.729,1.023],[1.177,1.729,2.186],.031,wood)
        box([1.177,1.725,1.146],(.215,.051,.373),iron,.014)
        roll([-1.057,1.826,1.603],Z,1.121,.149,dim(canvas,.84))
    else:
        roll([-.522,1.847,2.433],X,.823,.175,canvas)
        crate([.477,1.852,2.45],.844,.478,.326,.031)
    # Rear retaining rail and diagonal tie-down.
    for x in [-.99,-.327,.225,.995]:box([x,1.777,2.746],(.041,.288,.036),dk)
    box([0,1.89,2.748],[2.037,.048,.039],edge)
    if style in ('cedar','birch'):
        for x in (.159,.752):
            pipe([[x,1.672,2.233],[x,1.894,2.263],[x,1.988,2.389],[x,1.992,2.467],[x,1.911,2.605],[x,1.663,2.685]],.012,leather)
        cap=2.191 if style=='birch' else 2.002
        pipe([[-.805,1.688,2.129],[-.731,1.974,2.158],[-.603,cap,2.343],[-.556,cap,2.418],[-.423,1.981,2.656],[-.357,1.677,2.701]],.014,leather)
        return
    pipe([[-1,1.685,2.757],[-.52,1.811,2.781],[.877,2.048,2.66],[1,1.696,2.74]],.016,leather)
    pipe([[-1.033,1.716,2.161],[-.823,2.14,2.477],[-.46,1.903,2.76],[.925,1.718,2.764]],.011,canvas)
def turret():
    cyl((0,.086,0),Y,1.013,.101,dk,42,.031)
    if style=='slate':
        loft([layer(.103,1.169,-1.013,1.268,.36),layer(.157,1.23,-1.061,1.317,.39),layer(.833,1.216,-1.028,1.295,.384),layer(.878,1.17,-.974,1.246,.38)],metal)
        box([0,.492,1.448],(1.704,.579,.469),dk,.036)
        box([0,.783,1.448],(1.761,.056,.493),edge,.012)
        stencil(v(0,.526,1.689),X,Y,'41',.35,chalk)
        for side in (-1,1):
            box([side*1.23,.493,-.027],(.039,.547,1.067),metal,.009)
            stencil(v(side*1.259,.505,-.027),-Z*side,Y,'41',.428,chalk)
            for z in (-.474,.423):box([side*1.254,.49,z],(.014,.389,.037),red)

            for j in range(3):
                box([side*1.255,.488,.571+j*.134],(.089,.37,.121),iron,.016)
                box([side*1.304,.49,.571+j*.134],(.029,.26,.097),dark,.01)
            box([side*.553,.475,1.699],(.065,.531,.042),leather,.008)
            grip([side*.646,.819,1.424],Z,Y,.288,.02)
    elif style in ('cedar','birch'):
        wide=style=='birch'
        count=32 if not detail else 16
        a=np.arange(count)*2*pi/count
        rings=[]
        for h,w,front,back in [(.09,.951,-.849,1.104),(.158,1.061,-.944,1.293),(.32,1.13,-1.013,1.459),(.497,1.113,-1.026,1.468),(.715,1.001,-.962,1.362),(.829,.89,-.813,1.243),(.863,.811,-.753,1.13)]:
            power=.702 if wide else .796
            cs=np.sign(np.cos(a))*abs(np.cos(a))**power
            sn=np.sign(np.sin(a))*abs(np.sin(a))**power
            rings.append(np.column_stack([cs*w*(1.125 if wide else .951),np.full(len(a),h),sn*(back-front)*.5+(back+front)*.5]))
        loft(rings,metal,2)
        for side in (-1,1):
            x=1.209 if wide else 1.017
            o=v(side*x,.46,.221)
            normal=X*side
            box(o,(.112,.504,1.156),metal,.044)
            red_star(o+normal*.065-Z*side*.28,-Z*side,Y,.199)
            stencil(o+normal*.065+Z*side*.245,-Z*side,Y,'32',.364,chalk)
            for z in [-.541,.88]:
                grip([side*(x-.06),.498,z],Y,X*side*2.35,.217,.019)
            grip([side*x,.242,.192],Z,X*side*1.67,.932,.021)
        box([0,.451,1.402],(1.027,.44,.187),metal,.043)
        red_star(v(-.249,.452,1.502),X,Y,.175)
        stencil(v(.206,.452,1.501),X,Y,'32',.326,chalk)
        if wide:
            for side in [-1,1]:
                roll([side*.828,.435,1.242],Y,.516,.127,dim(canvas,.82))
        else:
            grip([0,.74,1.341],X,Z,.608,.017)
    elif enemy:
        loft([layer(.108,1.191,-1.034,1.355,.425),layer(.223,1.228,-1.068,1.373,.425),layer(.806,.991,-.911,1.23,.386),layer(.844,.943,-.87,1.177,.37)],metal)
        for s in [-1,1]:
            basis=rot(s*.386,2);o=v(s*1.117,.497,.139)
            n=basis@X*s;up=basis@Y
            box(o+n*.015,(.034,.402,1.019),metal,.011,basis)
            stencil(o+n*.041,-Z*s,up,'41',.32,dk)
            stencil(o+n*.048,-Z*s,up,'41',.276,red)
        box([0,.367,1.382],(1.305,.44,.373),dk,.051)
        box([0,.595,1.382],(1.34,.055,.397),edge,.015)
        stencil(v(0,.373,1.576),X,Y,'41',.213,chalk)
    else:
        # A broad, smoothly cast silhouette with a raised tail.
        a=np.arange(44)*pi/22
        rings=[]
        for h,w,f,b,shape in [(.103,.845,-.814,.98,.96),(.137,1,-.998,1.218,.81),(.232,1.101,-1.044,1.295,.81),(.348,1.136,-1.039,1.311,.81),(.579,1.08,-.992,1.298,.8),(.736,.985,-.891,1.178,.83),(.802,.938,-.804,1.114,.81),(.851,.862,-.718,1.036,.8),(.866,.76,-.655,.909,.8)]:
            cs=np.sign(np.cos(a))*abs(np.cos(a))**shape
            sn=np.sign(np.sin(a))*abs(np.sin(a))**shape
            rings.append(np.column_stack([cs*w*(1-.129*np.maximum(sn,0)**2),np.full(len(a),h),sn*(b-f)*.5+(b+f)*.5]))
        loft(rings,metal,2)
        # White star and stencilled number on the rear-facing bustle.
        box((0,.472,1.276),(1.018,.472,.138),metal,.042)
        star(v(-.239,.471,1.351),X,Y,.177)
        stencil(v(.207,.473,1.352),X,Y,'32',.306,chalk)
        for s in [-1,1]:
            basis=rot(s*.209,2)
            n=basis@X*s;up=basis@Y;o=v(s*1.075,.462,.065)
            box(o,(.137,.536,.812),metal,.042,basis)
            star(o+n*.074,-Z*s,up,.223)
            for z in [-.266,.424]:
                for h in [-.179,.18]:
                    cyl(o+Z*(z-.065)+up*h+n*.073,n,.022,.021,edge,6)
        # Rear radio, cable and fabric kit.
        box([.61,.618,.998],(.294,.246,.322),dk,.039)
        cyl([.626,.791,1.031],Y,.084,.145,dk,12)
        for i in range(5):cyl([.626,.877+.026*i,1.031],Y,.059-.004*i,.022,iron,12)
        pipe([[.626,.952,1.031],[.64,1.568,1.096],[.673,2.253,1.259],[.723,2.761,1.438]],.008,black,6)
        box([.724,2.736,1.429],(.025,.075,.029),dk)
        roll([-.646,.402,1.131],Y,.472,.145,dim(canvas,.89))
        pipe([[-.869,.564,.876],[-.816,.625,1.238],[-.599,.647,1.33],[-.483,.616,1.166]],.014,leather)
        # Commander hatch handles and side rails.
        for s in [-1,1]:
            pipe([[.968*s,.521,-.627],[1.16*s,.55,-.614],[1.17*s,.61,-.333],[1.042*s,.599,-.306]],.019,dk)
            pipe([[.924*s,.584,.627],[1.091*s,.601,.699],[.864*s,.633,1.077],[.721*s,.597,1.023]],.016,edge)
            box([.935*s,.486,.801],(.182,.264,.376),dk,.031,rot(.537*s))
    # Roof details shared by the vehicles.
    h=.878 if style=="slate" else (.842 if enemy else .865)
    for s in [-1,1]:
        o=v(.394*s,h,.295 if s>0 else .246)
        if s>0:
            profile(o,Y,[(-.047,.401),(.041,.38),(.063,.328),(.162,.328),(.181,.353),(.2,.322)],dk,26)
            for j in range(8):
                a=pi*j/4
                R=rot(a)
                box(o+R@v(0,.12,.325),(.159,.089,.049),metal,.012,R)
                box(o+R@v(0,.128,.349),(.111,.043,.019),glass,R=R)
            cyl(o+Y*.221,Y,.322,.064,metal,28,.014)
            cyl(o+Y*.256,Y,.265,.016,dim(metal,.93),28)
            grip(o+Y*.264,X,Y,.218,.017)
            box(o+Y*.229+Z*.265,(.29,.101,.111),edge,.018)
            cyl(o+Y*.261+Z*.288,X,.043,.314,dk,10)
        else:
            cyl(o+Y*.023,Y,.353,.061,dk,28,.016)
            cyl(o+Y*.069,Y,.329,.038,metal,28,.013)
            grip(o+Y*.092+Z*.204,X,Y,.181,.015)
            if style=="olive":star(o+Y*.09,X,-Z,.198)
            if style in ("cedar","birch"):red_star(o+Y*.09,X,-Z,.204)
            cyl(o+Y*.089-Z*.29,X,.038,.254,edge,10)
            for q in [-1,1]:box(o+Y*.059+X*.099*q-Z*.298,[.059,.092,.088],dk)
        box([.357*s,h+.029,-.32],(.265,.11,.176),dk,.016)
        box([.357*s,h+.053,-.41],(.164,.045,.021),glass)
        box([.357*s,h+.091,-.348],(.286,.028,.186),edge,.007)
        grip([.627*s,h-.028,-.139],Z,Y,.196,.015,dk)
        for j in range(4):
            cyl([.739*s,h-.012,-.216+j*.19],Y,.021,.043,edge,6)
    cyl([0,h+.012,-.535],Y,.155,.043,dk,18)
    cyl([0,h+.049,-.535],Y,.146,.046,metal,18,.017)
    # Raised reinforcing cast around the forward joint.
    box([0,.468,-.961],(1.391,.633,.316),dk,.078)
    for s in [-1,1]:
        for i in range(4):cyl([.635*s,.264+i*.132,-1.112],Z,.033,.043,edge,6)
        for j in range(3):cyl([(.144+.168*j)*s,.785,-.933],Y,.027,.037,edge,6)
def barrel():
    cyl([0,0,-.239],X,.292,1.118,metal,22,.056)
    box([0,.018,-.375],(.788,.426,.245),metal,.061)
    profile(origin,-Z,[(.384,.226),(.505,.224),(.541,.189),(.758,.142),(.787,.149),(.826,.148),(.868,.115)],dk,24)
    profile(origin,-Z,[(.805,.116),(.978,.113),(2.659,.085),(2.677,.094),(2.897,.091)],metal,24)
    for d,r,c in [(.818,.156,edge),(.957,.121,edge),(2.682,.095,dk),(2.719,.095,edge)]:
        cyl(-Z*d,Z,r,.026,c,24)
    cyl(-Z*2.9,Z,.093,.011,iron,24)
    cyl(-Z*2.907,Z,.071,.012,black,24)
    if enemy:
        for i in range(3):box([0,.035,-2.716-i*.079],(.244,.075,.05),dk,.014)
    else:
        for i in range(2):cyl(-Z*(2.391+i*.052),Z,.091,.024,dim(chalk,.71),24)
    for s in [-1,1]:
        for i in range(3):cyl([s*.325,.134-i*.124,-.5],Z,.029,.025,edge,6)

if __name__=='__main__':
    numbers_only='--allied-numbers' in sys.argv
    if not numbers_only and not (base/'weather.raw').exists():weather_map()
    styles={'olive':'646c47','winter':'82694a','slate':'625c50','cedar':'485836','birch':'3c4c41'}
    if numbers_only:styles={'olive':styles['olive']}
    if '--variants' in sys.argv:styles={k:v for k,v in styles.items() if k not in ('olive','winter')}
    for detail in ([1,2] if "--lod-only" in sys.argv else [0,1,2]):
        for style,paint in styles.items():
            enemy=style in ("winter","slate")
            metal=color(paint,.9)
            dk=dim(metal,.71);edge=dim(metal,1.24)
            meshes=[]
            for func,offset in [(hull,(0,0,0)),(turret,(0,1.64,-.28)),(barrel,(0,2.10,-1.22))]:
                m=Mesh(offset);func();meshes.append(m)
            bake(meshes)
            for name,part in zip(['hull','turret','gun'],meshes):
                if numbers_only and name=='gun':continue
                part.add_letters()
                part.export(base/(style+'_'+name+('' if not detail else '_lod'+str(detail))+'.raw'))


