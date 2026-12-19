"""Offline intercom mastering. Input UTF-8 script and local 16 kHz voice takes."""
from pathlib import Path
import sys,json,wave
import numpy as np
folder=Path(__file__).resolve().parent
ROOT=folder.parents[1]/'game'/'audio'
SEED=np.random.default_rng(2546)
SR=32000
def band(x,lo,hi):
    hz=np.fft.rfftfreq(len(x),1/SR)
    scale=1/np.sqrt((1+(lo/np.maximum(hz,0.1))**6)*(1+(hz/hi)**10))
    return np.fft.irfft(np.fft.rfft(x)*scale,n=len(x))
def normalize(x):
    return x/(np.max(np.abs(x))+1.e-9)
def noise(n,lo,hi):
    x=band(SEED.standard_normal(n),lo,hi)
    return x/max(np.std(x),.0001)
def delay(x,t):
    n=int(t*SR)
    return np.pad(x,(n,0))[:len(x)]
def save(directory,name,x,peak=.85):
    directory.mkdir(parents=True,exist_ok=True)
    y=normalize(x)*peak
    with wave.open(str(directory/(name+'.wav')),'wb') as w:
        w.setparams((1,2,SR,0,'NONE','not compressed'))
        w.writeframes(np.clip(y*32767,-32766,32766).astype('<i2').tobytes())
    return round(len(y)/SR,3), round(20*np.log10(np.std(y)+1.e-10),2)
def radio(row,takes):
    with wave.open(str(takes/(row['id']+'.wav')),'rb') as w:
        assert w.getnchannels()==1 and w.getsampwidth()==2
        rate=w.getframerate()
        x=np.frombuffer(w.readframes(w.getnframes()),'<i2').astype(float)/32768
    hot=np.flatnonzero(np.abs(x)>.004)
    assert len(hot)>40,row['id']
    x=x[max(0,hot[0]-int(.028*rate)):hot[-1]+int(.048*rate)]
    # Slight variations in timing, not the public recordings of a game.
    shift={'车长':.923,'驾驶员':.992,'炮手':.968,'装填手':.984}[row['who']]
    x=np.interp(np.arange(0,len(x)-1,rate*shift/SR),np.arange(len(x)),x)
    x=np.pad(x,(int(.065*SR),int(.128*SR)))
    voice=band(x,185,4170)
    voice+=.50*band(x,1190,2600)
    voice=np.tanh(voice/max(.04,np.std(voice)*2.24))
    y=band(voice+.085*delay(voice,.011)+.039*delay(voice,.037),185,4380)
    y=normalize(y)+.014*noise(len(y),400,6000)
    t=np.arange(len(y))/SR
    for at,lev,pitch in [(0,.18,810),(.013,.064,1320),(t[-1]-.096,.101,880)]:
        dt=np.maximum(t-at,0)
        y+=(t>=at)*lev*(np.sin(2*np.pi*dt*pitch)+noise(len(y),550,4800)*.79)*np.exp(-dt*129.)
    y*=np.minimum(1,t/.002)*np.clip((t[-1]-t)/.036,0,1)
    return save(ROOT/'crew',row['id'],y,.91)
if __name__=='__main__':
    rows=json.loads((folder/'crew_zh.json').read_text(encoding='utf8'))
    info={row['id']:radio(row,Path(sys.argv[1])) for row in rows}
    print("voice seconds, rms dBFS",info)
