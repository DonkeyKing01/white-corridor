"""New original game machinery layers. All pitches and envelopes are artistic."""
from intercom import ROOT,SR,SEED,save,normalize,noise,delay,band
import numpy as np
dir=ROOT/'machine'
def clock(length=4):
    return np.arange(round(length*SR))/SR
def sin(hz,t):
    return np.sin(2*np.pi*hz*t)
def hit(t,at,decay,rise=.001):
    u=(t-at).clip(0)
    return np.exp(-u/decay)*(1-np.exp(-u/rise))
def note(t,hz,fall,rate):
    return np.sin(2*np.pi*(hz*t+fall/rate*(1.-np.exp(-t*rate))))
def steel(t,at,f,gain=1,life=1):
    d=t-at
    return gain*(hit(t,at,.031*life)*noise(len(t),850,6300)*.63+sum(
        amp*sin(f*ratio,d)*hit(t,at,length*life) for ratio,amp,length in
        [(1.,.86,.104),(2.146,.46,.085),(3.37,.33,.153),(6.927,.21,.17),(9.572,.13,.076)]))
def write(key,x,loop=False):
    if not loop:
        t=clock(len(x)/SR)
        x=x*np.minimum(1.,t/.0009)*np.minimum(1.,(t[-1]-t)/.029)
    x=band(x,38,9750)
    print(key,*save(dir,key,np.tanh(normalize(x)*1.46)))
t=clock()
phase=t+.0006*sin(1.25,t)+.00018*sin(4.25,t)
burn=(.46*sin(46,phase)+.57*sin(69,phase)+.35*sin(92,phase)+.25*sin(138,phase)+.10*sin(322,phase))
pulse=(.5+.5*sin(23,phase))**3
x=burn*(.66+pulse*.55)+noise(len(t),49,220)*.32+(.05+pulse*.24)*noise(len(t),280,1200)
write('diesel',x,True)
mesh=((.5+.5*sin(16,t))**8)
x=.36*noise(len(t),110,950)+mesh*(noise(len(t),480,4100)*.77+.7*sin(236,t))+.23*noise(len(t),1100,3450)
write('grind',x*(.71+.2*sin(2,t)+.09*sin(3.25,t)),True)
phase=t+.0004*sin(2.25,t)
x=.38*sin(104,phase)+.28*sin(208,phase)+.18*sin(416,phase)+.081*sin(936,phase)
write('servo',x*(.72+.16*sin(9,phase))+.32*noise(len(t),88,790)+.09*noise(len(t),1140,3850),True)
x=.52*noise(len(t),60,352)+noise(len(t),455,1890)*.32+noise(len(t),2100,5300)*.08
spark=(SEED.uniform(size=len(t))>.9988)*SEED.uniform(0,1,len(t))
write('flame',x*(.65+.15*sin(4,t)+.15*sin(2.5,t))+.86*np.convolve(spark,np.exp(-np.arange(80)/22)*sin(3400,np.arange(80)/SR),'full')[:len(t)],True)
t=clock(1.42)
x=.54*noise(len(t),50,318)+.65*note(t,62,87,2.)+.34*note(t,107,170,1.4)
write('start',x*hit(t,.09,.49,.06)+steel(t,.01,158,.42)+hit(t,.15,.4)*noise(len(t),1100,2620)*.12)
t=clock(.74)
write('shift',steel(t,.01,154,.77)+steel(t,.129,98,1.2)+hit(t,.105,.153)*sin(58,t)*.88+hit(t,0,.14)*noise(len(t),640,4550)*.3)
write('lock',steel(t,.018,382,.81,.66)+steel(t,.084,162,1.18,.69)+.7*hit(t,.084,.13)*sin(83,t))
write('breech',steel(t,.007,118,.75)+steel(t,.108,216,.77)+steel(t,.26,106,.8)+noise(len(t),206,1820)*hit(t,0,.105)*.64)
t=clock(1.3)
write('stop',hit(t,0,.18,.01)*(noise(len(t),1080,6500)*.46+note(t,380,390,6)*.23)+steel(t,.192,176,.41))
write('snap',steel(t,.02,186,.87)+steel(t,.109,287,.87)+steel(t,.27,113,.81)+steel(t,.409,215,.48)+.44*hit(t,.04,.23)*noise(len(t),80,970))
write('impact',.62*steel(t,.006,141)+.5*steel(t,.09,276)+.35*steel(t,.215,341)+1.6*hit(t,.01,.115)*note(t,55,114,49)+noise(len(t),130,1450)*hit(t,.017,.125))
write('jam',sum(steel(t,.008+i*.077,222+i*23,.72-i*.06,.61) for i in range(4))+.48*hit(t,.016,.22)*noise(len(t),270,2220))
write('extinguish',steel(t,.018,280,.44)+noise(len(t),620,6400)*hit(t,.07,.32,.035)*.6)
write('alarm',sum(hit(t,a,.091,.01)*(.88*sin(836,t)+.36*sin(1254,t)) for a in [.01,.22,.43]))
for tag,freq in [('ap',69),('he',53)]:
    t=clock(2.21)
    x=note(t,freq,133,31.)*hit(t,.003,.151)*1.84+hit(t,.004,.15)*noise(len(t),50,285)*.89
    x+=noise(len(t),430,5800)*hit(t,0,.032)*1.03
    x+=steel(t,.104,162,.92)+steel(t,.241,134,.78)+steel(t,.34,260,.42)
    x+=noise(len(t),63,682)*hit(t,.16,.48,.045)*(.28 if tag=='he' else .17)
    x+=.16*delay(x,.186)+.12*delay(x,.31)+.08*delay(x,.63)
    write(tag,x)
