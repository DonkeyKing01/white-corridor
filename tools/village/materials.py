"""Deterministic tileable winter materials. RGB is color, alpha stores relief."""
from pathlib import Path
import numpy as np
import scipy.ndimage as nd
from PIL import Image
dst=Path(__file__).resolve().parents[2]/'game'/'village'
dst.mkdir(exist_ok=True,parents=True)
rng=np.random.default_rng(4312)
n=1024
y,x=np.indices((n,n))
def noise(h,w=None):
    return nd.zoom(rng.standard_normal((h,w or h)),(n/h,n/(w or h)),order=2,mode="grid-wrap",grid_mode=True)
def write(f,col,bump):
    data=np.dstack([np.clip(col,0,255),np.clip(bump,0,255)])
    Image.fromarray(data.astype('uint8')).save(dst/(f+'.png'))
def color(a):
    return a[...,None]
def fbm():
    return noise(8)*.48+noise(16)*.38+noise(32)*.32+noise(64)*.26+noise(128)*.25+noise(256)*.22+noise(512)*.14+noise(1024)*.13
a,b=fbm(),fbm()
fine=noise(n)
grit=noise(320)
# Weathered coursed rubble, variable widths and heights, dark mortar with lime flecks.
px=np.mod(x+a*3.1+noise(64)*.8,1024)
py=np.mod(y+b*2.8+noise(64)*.8,1024)
course=[59,46,50,32,51,36,42,64,40,60,52,27,41,49,67,57,32,51,43,57]
course.append(1024-sum(course))
d=np.empty_like(px)
rock=np.empty((n,n,3))
off=0
for height in course:
    mask=(py>=off)&(py<off+height)
    stitch=rng.integers(9,14)
    bound=np.cumsum(rng.uniform(50,140,stitch))
    bound=np.r_[0,bound*1024/bound[-1]]
    xx=np.mod(px[mask]+rng.integers(0,1024),1024)
    index=np.searchsorted(bound,xx,side='right')-1
    dx=np.minimum(xx-bound[index],bound[index+1]-xx)
    dy=np.minimum(py[mask]-off,off+height-py[mask])
    d[mask]=np.minimum(np.minimum(dx,dy),(dx+dy)*.76-1)
    hue=rng.normal(size=(stitch,1))
    rock[mask]=(np.array([144,137,125])+rng.normal(size=(stitch,1))*16+hue*np.array([9,3,-4]))[index]
    off+=height
d+=grit*.76
m=np.clip((d-1.85)/3.,0,1)
bump=52+m*98+np.minimum(d*3,43)+a*13+grit*8+fine*6
cracks=np.clip(1-np.abs(a+.3*b)*16,0,1)*np.clip(noise(32)-.6,0,1)
rock=(rock*color(.76+.24*np.clip((d-3)/5,0,1))) *color(m)+np.array([101,98,91])*color(1-m)
rock+=color(np.clip(b*28,-30,25)+a*20+fine*14+grit*6-38*cracks)
write('limestone',rock,bump-48*cracks)
# Vertical planks with varying grain and nail marks.
grain=noise(8,256)*.65+noise(30,512)*.55+noise(4,1024)*.4
dx=np.abs(((x+a*1.1+32)%64)-32)
groove=np.clip((dx-1.5)/2,0,1)
base=rng.normal(size=(1,16)).repeat(64,axis=1)*14+noise(5,64)*17+grain*17+110+b*18+fine*9
base*=groove*.63+.37
write('timber',color(base)*[1.12,1,.85],75+94*groove+grain*13+fine*4)
# Slate with snow collected along the rows.
row=np.floor((y+b*.9)/64).astype(int)%16
u=(x+a*.6+row*16)%1024
dx=np.minimum(u%32,32-u%32)
dy=(y+b*.9)%64
tile=rng.normal(size=(16,32))[row,(u//32).astype(int)]
m=np.clip((dx-.35)/2.,0,1)*np.clip((dy-.65)/5,0,1)
roof=79+tile*10+b*9+fine*6+grit*5
roof*=.54+.46*m
snow=np.clip((noise(5)+a*.86+dy*.008+.53-.8*(1-m))*2.1,0,1)
write('slate',color(roof*(1-snow))*[.84,.93,1]+color(snow*(204+b*10+grit*5+fine*4))*[.96,.99,1],(81+65*m+dy*1.08+fine*4)*(1-snow)+(208+a*12)*snow)
# Roughcast wall, also used as the base for all solid-color detail materials.
age=159+18*a+9*b+8*grit+10*fine-37*cracks-28*np.clip(noise(4,100)-.96,0,1)
write('render',color(age)*[1.04,1,.93],121+17*a+10*grit+12*fine-44*cracks)
