"""Bake original Ardennes architecture using meters, y up, negative z street front.
Run materials.py, architecture.py then headless Godot --script <absolute>/tools/village/compile.gd.
Only the resulting single-surface meshes and tile materials ship.
"""
from math import cos,sin,pi,hypot,atan2,sqrt
from pathlib import Path
from functools import lru_cache
import random
import struct
import numpy as np
dst=Path(__file__).resolve().parent
STONE,WOOD,ROOF,PLASTER,SOLID,GLASS,WARM,SNOW=range(8)
white='ffffff'
window='202933'
iron='333536'
stone='958f83'
quoins='ada89e'
lead='414643'
wood='634938'
frost='e0e7ed'
verts,idx=[],[]
@lru_cache(None)
def rgb(c):
    return [(q/255)**2.2 for q in bytes.fromhex(c)]
def tinted(c,t):
    return ''.join(f'{max(0,min(round(t*i),255)):02x}' for i in bytes.fromhex(c))
def unit(p):
    return p/sqrt(float(p@p))
def cross(a,b):
    x,y,z=a
    i,j,k=b
    return np.array([y*k-z*j,z*i-x*k,x*j-y*i])
def rotation(a):
    return np.array([[cos(a),0,-sin(a)],[0,1,0],[sin(a),0,cos(a)]])
def rx(a):
    return np.array([[1,0,0],[0,cos(a),-sin(a)],[0,sin(a),cos(a)]])
def rz(a):
    return np.array([[cos(a),-sin(a),0],[sin(a),cos(a),0],[0,0,1]])
class Frame:
    def __init__(self,pos=(0,0,0),ang=0):
        self.T=np.asarray(pos)
        self.R=rotation(ang)
    def face(self,p,c,mat=SOLID,uv=None,shade=1):
        p=np.array(p)
        normal=unit(cross(p[1]-p[0],p[2]-p[0]))
        if uv is None:
            a,b,d=np.abs(normal)
            if b>.8:
                uv=p[:,[0,2]]
            elif a>d:
                uv=p[:,[2,1]]
            else:
                uv=p[:,[0,1]]
            uv=uv/[4.5,2.85,5.5,4.,2.7,2.,2.,3.5][mat]
        base=len(verts)
        col=[q*shade for q in rgb(c)]
        n=self.R@normal
        world=p@self.R.T+self.T
        for (x,y,z),(u,v) in zip(world,uv):
            # Bake near-ground splash and contact shading into each vertical face.
            t=.78+.22*max(0,min(y/1.6,1)) if mat in (STONE,WOOD,PLASTER) else 1
            verts.append((x,y,z,*n,u,v,*[q*t for q in col],mat/10))
        idx.extend([base,base+2,base+1])
        if len(p)==4:idx.extend([base,base+3,base+2])
    def box(self,x,y,z,a,b,d,c,mat=SOLID,rot=None,front=False):
        points=box_points*np.array([a,b,d])
        if rot is not None:points=points@rot.T
        points+=np.array([x,y,z])
        for i,f in enumerate(faces[:1] if front else faces):
            self.face(points[f],c,mat,shade=.64 if i==5 else 1.)
    def bar(self,x,y,x2,y2,z,b,d,c,mat=SOLID):
        self.box(.5*(x+x2),.5*(y+y2),z,hypot(x-x2,y-y2),b,d,c,mat,rz(atan2(y2-y,x2-x)))
    def disc(self,x,y,z,r,c,m=SOLID,segments=24):
        for i in range(segments):
            a,b=2*pi*i/segments,2*pi*(i+1)/segments
            self.face([[x,y,z],[x+r*sin(a),y+r*cos(a),z],[x+r*sin(b),y+r*cos(b),z]],c,m)
    def archface(self,x,y,z,w,h,c,mat=SOLID):
        self.box(x,y+h*.5,z,w,h,.02,c,mat,front=True)
        for i in range(14):
            a,b=pi*i/14,pi*(i+1)/14
            self.face([[x,y+h,z],[x-w*.5*cos(a),y+h+w*.5*sin(a),z],[x-w*.5*cos(b),y+h+w*.5*sin(b),z]],c,mat)
    def arch(self,x,y,z,w,h,depth=.24,c=quoins):
        for s in [-1,1]:
            self.box(x+s*(w+depth)*.5,y+h/2,z,depth,h,.19,c)
        for i in range(13):
            a,b=pi*i/13,pi*(i+1)/13
            r=(w+depth)*.5
            self.bar(x-r*cos(a),y+h+r*sin(a),x-r*cos(b),y+h+r*sin(b),z,depth,.21,tinted(c,rng.uniform(.85,1.08)))
    def door(self,x,y=0,width=1.28,h=2.31,c=wood):
        w=width
        box=self.box
        box(x,y+h*.5,-.016,w+.21,h+.22,.045,'131718')
        for s in [-1,1]:
            box(x+s*(w/2+.12),y+h*.5,-.08,.18,h+.14,.19,stone)
        box(x,y+h+.11,-.08,w+.49,.22,.21,quoins)
        box(x,y+h+.24,-.1,w+.5,.055,.25,frost,SNOW)
        box(x,y+h*.5,-.052,w,h-.045,.05,c,WOOD)
        for yy in [y+.25,y+h*.56,y+h-.23]:
            box(x,yy,-.086,w,.11,.035,tinted(c,.8))
        for xx in [-.42,.42]: box(x+w*xx,y+h*.5,-.085,.1,h,.05,tinted(c,.87))
        box(x+.33*w,y+h*.46,-.13,.125,.06,.105,'90754c')
        box(x+.35*w,y+h*.455,-.097,.092,.242,.104,'665338')
        # A dark hinged letterbox and an iron lintel cap.
        box(x,y+h*.38,-.11,.37,.106,.062,iron)
        box(x,y+h*.38,-.156,.314,.054,.048,'846a49')
        box(x,y+h+.272,-.111,w+.546,.043,.27,'95908b')
        box(x,y+h+.293,-.123,w+.546,.036,.272,frost,SNOW)
        for yy in [.27,.74]:
            for xx in [-.17,.17]:
                box(x+xx*w,y+h*yy,-.089,w*.289,h*.231,.039,tinted(c,.825),WOOD)
        for i in range(2):
            box(x,y-.2-i*.125,-.2-i*.17,w+.46+i*.26,.53,.5+i*.32,'736f67')
            box(x,y+.075-i*.125,-.2-i*.17,w+.48+i*.26,.04,.52+i*.32,frost,SNOW)
    def window(self,x,y,sw=1.03,sh=1.46,shutter=None,lit=False,ruin=False):
        box=self.box
        box(x,y,-.025,sw+.3,sh+.28,.06,stone if not ruin else '736c63')
        box(x,y,-.066,sw+.11,sh+.105,.04,'171717')
        box(x,y,-.087,sw-.06,sh-.065,.02,'fbc57e' if lit else ('151412' if ruin else window),WARM if lit else GLASS,front=True)
        bar_col='635f55' if not ruin else '373330'
        if not ruin or rng.random()<.6:
            box(x,y,-.106,.061,sh,.066,bar_col)
            for j in [-.17,.17]:
                box(x,y+j*sh,-.104,sw,.05,.05,bar_col)
        box(x,y-sh*.5-.103,-.14,sw+.48,.128,.32,'8e8a7d')
        box(x,y-sh*.5-.029,-.16,sw+.48,.05,.33,frost,SNOW)
        box(x,y+sh*.5+.086,-.074,sw+.41,.17,.16,quoins)
        if shutter:
            for s in [-1,1]:
                sx=x+s*(sw*.8+.075)
                box(sx,y,-.103,sw*.48,sh+.025,.13,shutter,WOOD)
                for yy in [-.34,.34]:
                    box(sx,y+yy*sh,-.184,sw*.46,.073,.047,tinted(shutter,.69))
                box(sx,y+sh/2+.02,-.12,sw*.49,.042,.15,frost,SNOW)
    def buttress(self,x,h):
        self.box(x,h*.5-.68,-.225,.79,h+1.35,.54,'ede8df',STONE)
        for y in [.39,h*.52,h-.16]:
            self.box(x,y,-.285,.93,.23,.63,stone)
            self.box(x,y+.14,-.3,.92,.065,.65,frost,SNOW)
    def corners(self,w,h):
        for xx in [-1,1]:
            self.box(xx*(w/2-.19),h/2-.48,-.036,.39,h+.98,.091,stone)
            for j in range(round(h/.68)):
                self.box(xx*(w/2-.23),j*.68+.38,-.055,.54,.317,.11,tinted(quoins,rng.uniform(.86,1)))
faces=[[0,3,2,1],[4,5,6,7],[0,4,7,3],[1,2,6,5],[3,7,6,2],[0,1,5,4]]
box_points=np.array([[-1,-1,-1],[1,-1,-1],[1,1,-1],[-1,1,-1],[-1,-1,1],[1,-1,1],[1,1,1],[-1,1,1]],float)*.5
world=Frame()
def walls(w,d,h,color,mat=STONE):
    world.box(0,(h-4.2)*.5,0,w,h+4.2,d,color,mat)
    world.box(0,-.57,0,w+.135,2.03,d+.135,'c0beb8',STONE)
    world.box(0,.48,0,w+.16,.144,d+.16,'898780')
def elevations(w,d):
    return [Frame((0,0,-d*.5)),Frame((0,0,d*.5),pi),Frame((-w*.5,0,0),-pi*.5),Frame((w*.5,0,0),pi*.5)]
def pitched(w,d,h,rise,c,mat=STONE,along_z=False,at=(0,0,0)):
    m=Frame(at,pi/2 if along_z else 0)
    half=d*.5+.38
    height=h+rise
    low=h-.38*rise/(d*.5)
    for s in [-1,1]:
        pts=[[s*w/2,h-.05,-d*.5],[s*w/2,height,0],[s*w/2,h-.05,d*.5]]
        m.face(pts[::s],c,mat)
        size=hypot(half,height-low)
        angle=atan2(height-low,half)
        center=np.array([0,(height+low)*.5,s*half*.5])
        rot=rx(s*angle)
        m.box(*center,w+.57,.245,size+.09,'493e37',SOLID,rot)
        layer=center+rot@np.array([0,.151,0])
        m.box(*layer,w+.62,.095,size+.155,'f6f7fb',ROOF,rot)
        m.box(0,low-.045,s*(half+.087),w+.67,.178,.135,iron)
        m.box(0,low+.057,s*(half+.104),w+.67,.06,.164,frost,SNOW)
        m.box(0,h-.23,s*(d*.5+.028),w+.1,.22,.126,'6e6155')
        for xx in [-1,1]:
            m.box(xx*(w*.5-.28),low*.5,s*(d*.5+.145),.11,low+.11,.108,lead)
            m.box(xx*(w*.5+.249),*layer[1:],.156,.18,size+.21,frost,SNOW,rot)
    m.box(0,height+.19,0,w+.71,.23,.31,'ada69a')
    m.box(0,height+.316,0,w+.74,.09,.3,frost,SNOW)
def chimney(x,y,z):
    b=world.box
    b(x,y-1.7,z,.87,3.4,.79,'c0a797',STONE)
    b(x,y-.417,z,.93,.168,.84,'897f75',STONE)
    b(x,y-.358,z,.941,.055,.864,'b3b2ad',SNOW)
    b(x,y-.18,z,1.01,.18,.95,'695b51')
    b(x,y-.045,z,.94,.22,.91,'81776d')
    b(x,y+.08,z,1,.06,.96,frost,SNOW)
    for s in [-1,1]:
        b(x+.213*s,y+.265,z,.291,.39,.32,'774b39')
        b(x+.213*s,y+.459,z,.357,.095,.38,'563e35')
def dormer(x,h,slope,style):
    # Set a projecting gabled window into the street-facing roof.
    z=-2.61
    y=h+slope*1.54+.064
    wall='887666' if style==0 else '726960'
    f=Frame((x,y,z))
    f.box(0,.29,.74,1.62,1.71,1.53,wall,WOOD)
    f.window(0,.47,.78,.81)
    f.box(0,-.077,-.1,1.728,.12,.27,'4f4b45')
    f.box(0,-.01,-.102,1.736,.052,.28,frost,SNOW)
    f.face([[-.815,1.14,-.033],[0,1.92,-.033],[.815,1.14,-.033]],wall,WOOD)
    for q in [-1,1]:
        a=rz(-q*.76)
        f.box(q*.457,1.471,.95,1.37,.156,2.48,'523f32',WOOD,a)
        f.box(q*.465,1.57,.929,1.492,.098,2.51,'eff2f3',ROOF,a)
        f.box(q*.487,1.535,-.316,1.445,.102,.1,'a19c95',SOLID,a)
        f.box(q*.492,1.61,-.331,1.43,.06,.12,frost,SNOW,a)
    f.box(0,2.032,.971,.19,.094,2.61,frost,SNOW)
def house(k):
    w,d=10,8
    h=[5.84,6.28,6.01,5.68][k]
    c=['fffcfb','ffedc8','d4d9d9','dbb79c'][k]
    sh=['46615a', '6a3423',None,'374550'][k]
    mat=[STONE,PLASTER,STONE,PLASTER][k]
    rise=[3.05,3.72,3.66,3.26][k]
    walls(w,d,h,c,mat)
    pitched(w,d,h,rise,c,mat)
    if k==0:dormer(0,h,rise/4,k)
    if k==3:
        for x in [-2.28,2.28]:dormer(x,h,rise/4,k)
    chimney(-3.52,h+rise+.99,.75)
    if k in (0,2):chimney(3.65,h+rise+.62,-.98)
    for i,f in enumerate(elevations(w,d)):
        f.corners(w if i<2 else d,h-.2)
        centers=([-3.17,0.,3.17] if k!=2 else [-3.67,-1.24,1.24,3.67]) if i<2 else [-1.89,1.89]
        main=1 if k!=3 else 0
        for j,x in enumerate(centers):
            if i<2 and j==main:
                f.door(x,c=['654334','4b4742','4a524d','683f31'][k])
            else:f.window(x,1.71,shutter=sh if i<2 else None,lit=(i+j+k*2)%11==0)
            f.window(x,h-1.51,sh=1.32,shutter=sh if i<2 else None,lit=((i*5+j+3*k)%13==6))
        if i>=2:f.window(0,h+.9,.8,1.02)
        elif k==1:
            f.box(0,3.14,-.054,w+.04,.12,.168,stone)
def barn(k):
    w,d,h,rise=14,9,[4.81,5.15][k],3.64
    walls(w,d,h,'dbd7ce',STONE)
    pitched(w,d,h,rise,'876653',WOOD)
    for i,f in enumerate(elevations(w,d)):
        f.corners(w if i<2 else d,h-.2)
        if i<2:
            x=-1.87 if k==0 else 0.
            f.box(x,2.08,-.085,5.05,4.67,.19,'2c221e')
            for s in [-1,1]:
                f.box(x+s*1.2,1.98,-.186,2.358,4.36,.095,'8f6851' if i==0 else '6a4e3a',WOOD)
                for yy in [.47,3.67,1.99]:
                    f.box(x+s*1.18,yy,-.259,2.346,.133,.085,'573c2f')
                    f.box(x+s*2.06,yy,-.315,.71,.105,.053,iron)
                for j in [0,1]:
                    f.bar(x+s*(.15 if j==0 else 2.25),.47+1.52*j,x+s*(2.25 if j==0 else .15),1.99+1.68*j,-.25,.145,.079,'55392c')
            f.box(x,4.32,-.21,5.63,.215,.34,'523d31')
            f.box(x,4.45,-.22,5.68,.097,.38,frost,SNOW)
            for xx in ([-5.57,2.23,5.02] if k==0 else [-4.65,4.65]):
                f.window(xx,2.38,1.15,.86)
        else:
            f.box(0,h-.057,-.06,d+.08,.215,.175,'5b4636')
            f.box(0,h+1.06,-.068,1.47,1.68,.16,'221e19')
            for xx in [-2.75,-.91,.91,2.75]:f.window(xx,2.33,1.03,.75)
            for s in [-1,1]:
                f.bar(s*.9,h+.07,s*.9,h+2.76,-.15,.12,.147,'493a32')
                f.bar(s*.94,h+1.86,s*2.92,h+.06,-.15,.13,.14,'493a32')
def church(_):
    # A grey stone parish church: square western tower, arcaded belfry,
    # steep slate spire, small circular windows and rectangular nave.
    w,d,h,rise=11.1,16.8,8.33,4.32
    c='ebe7e4'
    z=1.16
    b=world.box
    b(0,(h-5)*.5,z,w,h+5,d,c,STONE)
    b(0,-.5,z,w+.26,2.37,d+.26,'c3c2bf',STONE)
    b(0,.73,z,w+.37,.23,d+.37,'7d807a')
    pitched(d,w,h,rise,c,STONE,True,(0,0,z))
    for s in [-1,1]:
        f=Frame((s*w*.5,0,z),s*pi*.5)
        for j in range(5):
            f.buttress(-7.98+j*3.99,7.87)
        for j in range(4):
            x=-5.985+j*3.99
            f.archface(x,2.32,-.063,1.87,3.83,'1f2022')
            f.archface(x,2.43,-.091,1.63,3.68,'3f4b54',GLASS)
            f.arch(x,2.32,-.086,1.88,3.83,.226,'afa99d')
            for i in [-1,0,1]:
                f.box(x+.415*i,4.51,-.124,.078,4.34,.067,'635d58')
            for i in range(1,6):
                f.box(x,2.45+i*.7,-.125,1.67,.05,.08,iron)
            f.disc(x,6.32,-.165,.427,'807464')
            f.disc(x,6.32,-.18,.325,'4e3425',GLASS)
            f.box(x,2.23,-.104,2.48,.23,.31,stone)
            f.box(x,2.37,-.131,2.51,.08,.31,frost,SNOW)
    f=Frame((0,0,z+d/2),pi)
    for x in [-4.99,-2.6,2.6,4.99]:f.buttress(x,h-.42)
    f.disc(0,6.04,-.069,2.174,stone)
    f.disc(0,6.04,-.071,1.884,'27303b',GLASS)
    for j in range(12):
        a=j*pi/6
        f.bar(0,6.04,1.89*cos(a),6.04+1.89*sin(a),-.14,.14,.2,'948e85')
    f.disc(0,6.04,-.263,.654,stone)
    f.disc(0,6.04,-.268,.506,'384450',GLASS)
    f.door(0,width=2.43,h=3.15)
    f=Frame((0,0,z-d/2))
    for x in [-4.99,4.99]:
        f.buttress(x,h-.42)
        x*=.765
        f.archface(x,2.67,-.06,1.03,2.94,'293744',GLASS)
        f.arch(x,2.67,-.09,1.03,2.94)
        f.box(x,4.27,-.155,.072,3.19,.12,lead)
    # Tower
    w=5.49
    t=-7.26
    high=15.72
    b(0,(high-5)*.5,t,w,high+5,w,'f2efe7',STONE)
    for y in [7.27,11.64,15.32,high]:
        b(0,y,t,w+.47,.28,w+.47,'938f83')
        b(0,y+.17,t,w+.51,.084,w+.51,frost,SNOW)
    for i in range(4):
        a=i*pi/2
        f=Frame((w/2*sin(a),0,t-w/2*cos(a)),a)
        for s in [-1,1]:
            f.box(s*(w/2-.22),7.411,-.072,.56,16.76,.15,'a7a395')
            f.box(s*(w/2-.22),7.411,-.141,.19,16.76,.12,'8f8d83')
            xx=s*.93
            f.archface(xx,12.17,-.052,1.21,1.9,'191916')
            f.arch(xx,12.17,-.095,1.21,1.9,.226,'b3ad9f')
            for j in range(10):
                f.box(xx,12.32+j*.217,-.102,1.15,.108,.092,'51463f')
        if i==0:
            f.disc(0,9.57,-.096,1.74,stone,segments=32)
            f.disc(0,9.57,-.117,1.52,'41433f',segments=32)
            f.disc(0,9.57,-.13,1.42,'c6b694',segments=32)
            for k in range(12):
                angle=k*pi/6
                f.bar(sin(angle)*1.081,9.57+cos(angle)*1.081,sin(angle)*1.33,9.57+cos(angle)*1.33,-.173,.092,.075,'423c32')
            f.bar(0,9.57,1.13,9.57,-.203,.087,.086,'292929')
            f.bar(0,9.57,-.49,8.93,-.206,.141,.096,'292929')
            f.disc(0,9.57,-.255,.156,iron)
        if i==0:
            f.archface(0,0,-.079,3.65,3.22,'827d74')
            f.arch(0,0,-.18,3.65,3.22,.34,'bbb6ac')
            f.archface(0,0,-.121,3.04,3.14,'181914')
            f.archface(0,0,-.152,2.786,3.05,'805941',WOOD)
            f.box(0,1.58,-.263,.093,3.2,.2,'352d29')
            for s in [-1,1]:
                for j in [.66,2.66]:
                    f.box(.97*s,j,-.264,.824,.124,.135,iron)
            f.box(0,3.15,-.22,2.89,.18,.166,'4d362a')
            f.disc(0,3.73,-.219,.448,stone)
            f.disc(0,3.73,-.235,.372,window,GLASS)
            f.box(0,3.77,-.299,.071,.84,.1,stone)
            f.box(0,3.75,-.298,.851,.077,.1,stone)
            for j in range(3):
                f.box(0,-.267-j*.168,-.44-j*.18,3.37+j*.305,.83,.76+j*.31,'898477')
                f.box(0,.164-j*.168,-.44-j*.18,3.37+j*.31,.047,.76+j*.31,frost,SNOW)
    # Pitched base transitions from a square belfry to an octagonal cap.
    for i in range(4):
        f=Frame((0,0,t),i*pi/2)
        f.face([[-3.29,15.83,-3.29],[-1.65,17.77,-1.65],[1.65,17.77,-1.65],[3.29,15.83,-3.29]],'d0d0d0',ROOF)
        f.box(0,15.76,-3.177,6.56,.193,.242,'403d38')
        f.box(0,15.89,-3.222,6.54,.071,.221,frost,SNOW)
    for i in range(8):
        f=Frame((0,0,t),i*pi/4)
        f.face([[-.94,16.84,-2.176],[0,25.51,0],[.94,16.84,-2.176]],'766e69',ROOF,[[0,1],[.196,2.7],[.392,1]])
        f.box(-.47,21.175,-1.088,.089,8.977,.093,'928f85',SOLID,rx(.244)@rz(-.108))
    b(0,26.241,t,.136,2.747,.13,'383531')
    b(0,26.91,t,1.452,.131,.139,'383531')
    b(0,25.46,t,.385,.398,.385,'a68f62')
def ruin(k):
    # Open cutaway with broken lintels, projecting rafters and fallen masonry.
    b=world.box
    b(0,-1.95,0,9.94,4.62,7.94,'8b857d',STONE)
    b(0,.37,0,9.64,.128,7.62,'bbbdbf',SNOW)
    c='9b958c' if k==0 else 'bbb7af'
    for i,f in enumerate(elevations(9.46,7.46)):
        full=10 if i<2 else 7.08
        step=full/24
        profile=[]
        # The two adjacent tall elevations share a chimney corner.
        is_high_left=i in ([0,3] if k==0 else [1,2])
        slots=[-3.128,0.,3.128] if i<2 else [-1.86,1.86]
        for j in range(24):
            x=(j-11.5)*step
            u=(j+.5)/24
            if not is_high_left:u=1-u
            h=6.18-5.31*u-2.1*sin(pi*u)**2+(.81 if i==2 else 0)
            if i==k+2:h*=.75
            if k==1:
                if i==1:h*=.61
                if i==0:h=max(h,6.02-4.1*u-.93*sin(2*pi*u)**2)
                if i==3:h=max(h,6.11-5.6*u**2)
            h=max(.39,h+.34*sin(j*1.42+i)+rng.uniform(-.48,.4))
            h=round(h/.235)*.235
            profile.append(h)
            # Damaged door and windows are true voids.
            opening=any(abs(x-p)<.6 for p in slots)
            spans=[(-1.18,h)]
            if opening:
                base=.21 if i<2 and abs(x)<.63 else 1.023
                spans=[(-1.18,min(h,base))]
                if h>2.63:spans.append((2.58,min(h,3.83)))
                if h>5.40:spans.append((5.31,h))
            for y,end in spans:
                if end-y<.01:continue
                f.box(x,.5*(y+end),.018,step,end-y,.5,tinted(c,rng.uniform(.98,1.02)),STONE)
                if opening and end in [1.023,3.83]:
                    f.box(x,end-.043,-.05,step,.118,.677,'8e8277')
                    f.box(x,end+.039,-.12,step,.058,.54,'b9b9b8',SNOW)
                if end==h:
                    for s in [-1,1]:
                        yy=rng.uniform(.076,.312)
                        a=rz(rng.uniform(-.42,.42))
                        f.box(x+s*step*.215,end+.02,-.013,step*.59,yy,.54,'978c81',STONE,a)
                        if rng.random()<.7:f.box(x+s*step*.215,end+.01+yy*.5,-.017,step*.55,.067,.533,'cbd0d1',SNOW,a)
        for x in slots:
            h=profile[int(12+x/step)]
            if h>3.16:
                f.box(x,2.617,-.022,1.66,.221,.564,'736962')
                f.box(x-.52,1.72,-.083,.108,1.49,.23,'302a26')
                f.box(x+.527,1.693,-.069,.098,1.51,.219,'403932')
                f.box(x,2.443,-.086,1.197,.099,.167,'312c29')
                f.bar(x-.54,1.66,x+.02,1.61,-.101,.061,.057,'483d37')
                f.bar(x+.041,2.47,x-.01,1.59,-.1,.06,.07,'423835')
                if i<2 and (k==0 or i==0):
                    t=1 if x<0 else -1
                    f.box(x+.845*t,1.58,-.367,.49,1.39,.15,'434e4a',WOOD,rz(-.241*t))
                    f.box(x+.971*t,2.142,-.444,.48,.074,.042,'302d2b',SOLID,rz(-.241*t))
                    f.box(x+.731*t,1.11,-.444,.48,.074,.042,'302d2b',SOLID,rz(-.241*t))
            elif h>1.24:
                f.bar(x-.51,1.01,x-.48,1.43,-.15,.105,.114,'594d44')
        # Pieces fallen to the street level dress the foot of the wall.
        for j in range(14):
            x=rng.uniform(-full*.47,full*.47)
            z=rng.uniform(-.61,-.33)
            r=rng.uniform(.19,.48)
            a=rotation(rng.uniform(-.68,.69))@rz(rng.uniform(-.32,.28))
            f.box(x,.038,z,r*1.42,r,r*.91,'716a63',STONE,a)
            f.box(x,-.45,z,r*1.25,.924,r*.72,'756a62',STONE)
            if j%2==0:f.box(x,.067+r*.5,z,r*1.4,.062,r*.88,'bfc2c3',SNOW,a)
    sx=-1 if k==0 else 1
    chimney(3.63*sx,7.05,-2.56)
    b(3.63*sx,1.96,-2.56,.895,3.88,.865,'8b8075',STONE)
    for j in range(12):
        x,z=rng.uniform(-2.45,2.45),rng.uniform(-1.4,1.4)
        y=rng.uniform(.83,1.65)
        b(x,y,z,.214,.195,rng.uniform(2.56,3.54),'453934',WOOD,rx(rng.uniform(-.57,.51))@rotation(rng.uniform(-1.3,1.3)))
    for j in range(118):
        x,z=rng.uniform(-3.76,3.76),rng.uniform(-2.69,2.69)
        y=.52+1.05*max(0,1-hypot(.17*x,.232*z))+rng.uniform(-.3,.28)
        rot=rx(rng.uniform(-.75,.63))@rotation(rng.uniform(-1.3,1.3))
        a,d=rng.uniform(.21,1.33),rng.uniform(.24,1.12)
        b(x,y,z,a,.397,d,rng.choice(['918982','b5a59a','7a7471','ac9f8a','948d80']),STONE,rot)
        if rng.random()<.5:b(x,y+.214,z,a,.056,d,'c2c2c2',SNOW,rot)
    for j in range(4):
        z=-2.78+j*1.02
        world.bar(4.73*sx,4.02-j*.667,-1.34*sx,1.38,z,.18,.2,'3e3631',WOOD)
    # A shattered upper floor and an incomplete roof truss.
    b(sx*3.74,3.11,-1.867,1.66,.12,3.21,'5a493e',WOOD)
    for j in range(5):b(sx*(3.04+j*.37),3.22,-1.87,.178,.087,3.22,'8e837a',WOOD)
    f=Frame((3.69*sx,0,-1.98),-pi*.5)
    if k==0:
        f.bar(-1.84,5.26,1.71,4.62,.10,.186,.191,'332b23',WOOD)
        f.bar(-1.81,5.24,1.23,7.12,.107,.226,.198,'312927',WOOD)
        f.bar(-1.84,5.351,1.29,7.23,.11,.067,.211,'b8b7b3',SNOW)
        f.bar(.27,6.49,.12,4.85,.1,.194,.18,'3a312a',WOOD)
    else:
        # A surviving section of roof with the broken eave projecting over a void.
        b(2.18,5.68,-3.831,5.81,.194,.238,'312925',WOOD)
        for j in range(7):
            length=[1.26,1.89,2.68,2.41,3.54,3.21,2.79][j]
            f=Frame((.23+j*.747,0,-2.),-pi*.5)
            f.bar(2.17,5.64,2.17-length,5.64+length*.62,.02,.168,.209,'423631',WOOD)
            f.bar(2.17,5.75,2.17-length,5.75+length*.62,.02,.058,.212,'d5d0cd',SNOW)
        for j in range(10):
            w=3.75-1.14*(j*.126)+rng.uniform(-.28,.19)
            b(4.81-w/2,5.758+j*.143,-4.162+j*.231,w,.137,.295,'bdbcb9',ROOF,rx(-.552))
        b(1.84,4.82,-3.78,.192,2.59,.17,'413732',WOOD,rz(-.16))

def save(name):
    a=np.array(verts,dtype='<f4')
    ix=np.asarray(idx,dtype='<i4')
    assert np.isfinite(a).all()
    with (dst/(name+'.raw')).open('wb') as out:
        out.write(struct.pack('<II',len(a),len(ix)))
        for buf in [a[:,:3],a[:,3:6],a[:,6:8],a[:,8:12],ix]:out.write(buf.tobytes())
    print(name,len(verts),len(idx)//3)
    verts.clear()
    idx.clear()
for model,count in [(house,4),(barn,2),(church,1),(ruin,2)]:
    for k in range(count):
        rng=random.Random(226+k)
        model(k)
        save(model.__name__+str(k))
