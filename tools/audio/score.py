"""Winter corridor. Original procedural score, foley and ambience.

Run from any directory with Python 3 + NumPy + SciPy.
    python tools/audio/score.py [effects|loops|score|battle|scenery|falcon]

All sounds are generated here. No sample packs or network dependencies.
"""
from pathlib import Path
import sys
import wave
import numpy as np
from scipy import signal

OUT = Path(__file__).resolve().parents[2] / "game" / "audio"
OUT.mkdir(parents=True, exist_ok=True)
R = 32000
TAU = 2 * np.pi
rng = np.random.default_rng(19441226)
u = rng.uniform


def timeline(seconds):
    return np.arange(round(seconds * R), dtype=float) / R


def filter_band(x, low, high, order=2):
    f = signal.butter(order, (low, high), fs=R, btype="bandpass", output="sos")
    return signal.sosfilt(f, x, axis=0)


def noise(t, low=30, high=12000, order=2):
    x = filter_band(rng.standard_normal(len(t)), low, high, order)
    return x / (np.std(x) + 1e-9)


def sinphase(f):
    return np.sin(TAU / R * np.cumsum(f))


def shape(t, attack, decay):
    return (1 - np.exp(-t / attack)) * np.exp(-t / decay)


def put(out, start, x, gain=1, pan=0):
    a = round(start * R)
    b = min(len(out), a + len(x))
    if b <= a:
        return
    segment = x[:b-a] * gain
    if out.ndim == 2 and x.ndim == 1:
        out[a:b, 0] += segment * (1 - pan)**.5
        out[a:b, 1] += segment * (1 + pan)**.5
    else:
        out[a:b] += segment


def loop(out, overlap):
    n = int(overlap * R)
    x = out[:-n].copy()
    f = np.linspace(0, 1, n)
    if out.ndim == 2:
        f = f[:, None]
    x[:n] = x[:n] * np.sin(f*np.pi/2) + out[-n:] * np.cos(f*np.pi/2)
    return x


def room(x, delay=.03, tail=.8, air=3600):
    # Early reflections followed by increasingly muffled diffuse returns.
    t = timeline(tail*2)
    ir = (noise(t, 60, air)*np.exp(-t*5/tail) +
          .95*noise(t, 50, air/4)*np.exp(-t*3/tail))
    ir /= np.linalg.norm(ir)
    reverb = signal.oaconvolve(x, ir)[:len(x)]
    reverb *= np.std(x) / (np.std(reverb)+1e-12)
    for d, a in ((0, .56), (17, -.31), (27, .32), (52, .23), (95, .15)):
        put(reverb, d/1000, x, a)
    wet = np.zeros_like(x)
    put(wet, delay, reverb)
    return wet


def save(name, out, overlap=0, peak=.91, drive=0):
    x = filter_band(out, 24, 14200)
    if overlap:
        x = loop(x, overlap)
    else:
        n = min(int(.09*R), len(x)//6)
        x[-n:] *= np.linspace(1, 0, n).reshape((-1,) + (1,)*(x.ndim-1))
    if drive:
        x = np.tanh(drive*x)
    x = x * (peak / (np.abs(x).max()+1e-10))
    with wave.open(str(OUT / (name + ".wav")), "wb") as f:
        f.setparams((1 if x.ndim == 1 else 2, 2, R, len(x), "NONE", ""))
        f.writeframes(np.rint(x*32767).astype("<i2").tobytes())
    rms = 10*np.log10(np.mean(x**2))
    print(f"{name:16} {len(x)/R:6.2f}s rms {rms:5.1f} dB", flush=True)


def metal(pitch=1., sustain=.16, sharp=1.0):
    t = timeline(sustain*4)
    # Inharmonic resonances of a struck steel panel.
    x = (.29*noise(t, 300, 6800)*np.exp(-t/.009) +
         .45*noise(t, 52, 820)*np.exp(-t/.022) +
         .3*noise(t, 3500, 11000)*np.exp(-t/.003)*sharp)
    for i, hz in enumerate((171, 279, 487, 892, 1260, 2235, 2677, 3850, 5417)):
        a = u(.09, .26) * (1 if i<4 else sharp * .41)
        x += a*np.sin(TAU*hz*pitch*t + u(0, TAU))*np.exp(-t/(sustain*u(.3, .9)))
    return x*(1-np.exp(-t/.00025))


def blast(variant):
    far = variant == "far"
    boom = variant == "boom"
    t = timeline(4.5 if boom else 3.2)
    k = 1.85 if boom else 1.28 if far else 1.
    x = np.zeros_like(t)
    x += 1.1*noise(t, 670, 12000)*shape(t, .00028, .023*k)
    x += .69*noise(t, 270, 3500)*shape(t, .0015, .048*k)
    x += .8*noise(t, 92, 510)*shape(t, .002, .083*k)
    x += .77*noise(t, 34, 145)*shape(t, .006, .125*k)
    x += .33*noise(t, 32, 94)*shape(t, .02, .28*k)
    x += .064*noise(t, 40, 480)*shape(t, .055, .51*k)
    x += sinphase(41+121*np.exp(-t/.027))*shape(t, .003, .108*k)
    x = np.tanh(1.5*x)
    if boom:
        for _ in range(28):
            time = u(.05, 1.9)
            put(x, time, metal(u(.7, 2.1), u(.05, .2)), u(.09, .24)*np.exp(-time*1.6))
        for _ in range(4):
            v = timeline(1.2)
            put(x, u(.11, .49), noise(v, 66, 1500)*shape(v,.001,.088), u(.11,.19))
    if not boom and not far:
        put(x, .008, metal(.53, .44, 1.8), .23)
        put(x, .19, metal(.91, .22), .23)
        put(x, .31, metal(.71, .24), .12)
        x += .32*noise(t, 59, 220)*shape(t, .028, .21)
    direct = x.copy()
    x += room(direct, .029, 1.3*k, 3800)*.28
    for d, amp, cutoff in ((.118,.29,2350),(.264,.21,1650),(.419,.14,910),(.635,.085,710)):
        put(x, d*k, filter_band(direct, 45, cutoff), amp)
    if far:
        x = filter_band(x, 42, 1180, 3)
        x += room(x,.034,1.42,1300)*.44
    save(variant, x, drive=1.19)


def effects():
    for key in ("shot", "far", "boom"):
        blast(key)
    t = timeline(2.1)
    x = (.71*metal(.69, .525, .74)[:len(t)]*np.exp(-t/.18) +
         .96*noise(t, 43, 360)*shape(t,.00035,.073) +
         .66*noise(t, 81, 2250)*shape(t,.0005,.029) +
         1.4*sinphase(61+110*np.exp(-t/.021))*shape(t,.001,.082))
    x += .022*np.sin(TAU*t*3185)*shape(t, .056, .39)
    x += .21*noise(t, 52, 155)*shape(t,.034,.232)
    for i in range(10):
        put(x, u(.028,.36), metal(u(.7,1.35),.09), u(.08,.19))
    save("hit", x+.25*room(x, .014, .53), drive=1.17)

    t = timeline(1.52)
    x = np.zeros_like(t)
    put(x,.0,metal(1.23,.39,1.56),1.16)
    put(x,.009,metal(.58,.22,.81),.93)
    f = 730 + 2090*np.exp(-t/.098)+230*np.cos(73*t)*np.exp(-t/.17)
    x += .29*sinphase(f)*shape(t,.007,.125)
    x += .21*noise(t, 1700, 7400)*shape(t,.0007,.014)
    x += .12*noise(t, 450, 1930)*shape(t,.009,.088)
    save("clang", x+.24*room(x,.024,.67), drive=2.0)

    t = timeline(.86)
    x = np.zeros_like(t)
    put(x,.0,metal(.69,.092),.61)
    put(x,.032,metal(1.3,.143),.32)
    x += .072*noise(t, 310, 1980)*(np.sin(220*t)*.24+.8)*np.exp(-((t-.141)/.094)**2)
    put(x,.173,metal(.86,.126),.34)
    put(x,.231,metal(.48,.13,1.45),1.16)
    put(x,.265,metal(1.04,.17),.54)
    put(x,.307,metal(1.73,.06),.18)
    save("load", x+.145*room(x,.014,.4), drive=2.3)

    x = np.zeros_like(timeline(.22))
    put(x,.0,metal(1.46,.036),.63)
    put(x,.031,metal(.88,.027),1.09)
    save("click", x, drive=1.55)

    t = timeline(.68)
    x = noise(t, 520, 3760)*(.12+.12*noise(t, 6, 21))
    x *= (np.exp(-t/.062)+.31*np.exp(-t/.264))
    for at in (.043, .064, .12, .298):
        put(x,at,metal(u(1.3,1.8),.013),u(.12,.32))
    for f, a, d in ((980, .003, .05), (781,.193,.043)):
        v = timeline(d)
        put(x, a, np.sin(TAU*f*v)*np.hanning(len(v))**.43,.09)
    save("radio", filter_band(x,370,4890),drive=2.9)

    t = timeline(1.2)
    x = .34*noise(t, 80, 600)*shape(t,.02,.17)
    x += .075*noise(t,600,4340)*shape(t,.034,.13)
    x += .19*sinphase((335+21*np.sin(t*43))*(1.05-.34*t))*shape(t,.08,.148)
    put(x,.27,metal(.62,.12),.4)
    save("brake", x,drive=2.6)
    save("track", metal(.93,.14),drive=1.5)
    x = np.zeros_like(t)
    for _ in range(17):
        at = u(0,.62)
        put(x,at,metal(u(.88,2.45),u(.043,.18)),u(.17,.46)*np.exp(-at*2.4))
    save("debris",x+.23*room(x,.02,.45),drive=2.1)
    x = (.51*noise(t,130,1200) + .38*noise(t,1000,5500) +
         .39*sinphase(520+900*np.tanh((.27-t)*9)**2-410*np.tanh((t-.27)*18)))
    x *= np.exp(-np.abs(t-.31)*12)
    save("flyby",x+.17*room(x,.013,.46),drive=1.45)


def engine(high=False):
    t = timeline(9)
    # Uneven exhaust pulses, engine vibration, a fan, and gear whine.
    rpm = (54 if high else 37) * (1 + .013*np.sin(TAU*t*2.17) +
          .008*noise(t, .96, 11) + .009*np.sin(TAU*t*.39))
    phase = np.cumsum(rpm/R)
    pulses = np.exp(-np.mod(phase, 1)*4.4)*(1+.25*np.cos(phase*TAU/4))
    x = filter_band(pulses, 37, 850)*1.26
    x += .22*np.sin(phase*TAU*2.0)
    x += .1*np.sin(phase*TAU*3.0+.3)
    x += .07*np.sin(phase*TAU*4.0+1.15)
    x += .22*noise(t,35,168)*(.31+.51*pulses)
    x += .21*noise(t,160,680)*(.35+.91*pulses)
    x += .16*noise(t,750,2700)*(.17+.87*pulses)
    x += .064*noise(t,2900,5900)*(.21+.72*pulses)
    x += (.046 if high else .017)*np.sin(TAU*phase*6.45+.41*np.sin(phase*TAU))
    x += (.023 if high else .009)*np.sin(TAU*phase*12.9)
    x *= 1+.072*noise(t,2,13)
    x = np.tanh(x*1.62)
    x += .088*room(x,.017,.31,2150)
    save("motor" if high else "idle",x,1,drive=1.23)


def loops():
    engine()
    engine(True)
    t = timeline(8)
    x = .127*noise(t, 40, 246) + .061*noise(t, 215, 1100)
    x += .043*noise(t, 850, 4700) * (1+.39*np.sin(TAU*13*t))
    for i in range(116):
        at = i/14.4+u(.0,.008)
        put(x,at,metal(u(.61,1.49),u(.04,.093),.78),u(.17,.58))
        put(x,at+.018,metal(u(.88,1.65),.047,1.2),u(.08,.26))
    save("links",x,1,drive=2.17)
    t = timeline(24)
    x = np.zeros((len(t),2))
    flow = .63+.17*np.sin(t*1.27)+.085*np.sin(t*3.41)+.1*noise(t,.26,.69)
    low = noise(t,68,349)*flow
    for j in range(2):
        arc = .57+.22*np.cos(.87*t+1.99*j)+.18*np.sin(.66*t)
        x[:,j] = .34*low + .34*noise(t,60,275)*arc
        x[:,j] += .19*noise(t,310,1530)*flow
        x[:,j] += .063*noise(t,1870,7600)*arc
        x[:,j] += .091*noise(t,474,511,3)*np.maximum(0,flow-.28)
        x[:,j] += .07*noise(t,711,764,3)*np.maximum(0,arc-.31)
    save("wind",x,3,drive=.89)
    t = timeline(15)
    x = .088*noise(t,32,105)
    for i in range(19):
        for at, vol in ((i*.75,1.),(i*.75+.18,.63)):
            v = timeline(1.2)
            y = (.25*noise(v,45,330) + sinphase(49+68*np.exp(-v/.028)))*shape(v,.009,.091)
            put(x,at,y,vol)
    x += .068*sinphase(147+1.2*np.sin(t*4.3))
    x += .071*sinphase(155.6+1.1*np.cos(t*3.7))
    save("pulse",x+.2*room(x,.025,.78,1300),1.5,drive=1.25)


def hz(n):
    return 440.0*2**((n-69)/12)


def bow(note,seconds,attack,players=4):
    t = timeline(seconds)
    x = np.zeros_like(t)
    f = hz(note)
    env = (1-np.exp(-t/attack))*(1-np.exp(-(seconds-t)/.76))
    for _ in range(players):
        vibrato = np.sin(TAU*u(4.2,5.5)*t + u(0,TAU))
        breath = np.sin(t*u(1.35,2.26)+u(0,TAU))
        instability = .0018*np.cos(t*u(2.,6.) + u(0,TAU))
        p = TAU*np.cumsum(f*(1+u(-.004,.004)+.0025*vibrato+instability))/R
        tone = np.zeros_like(t)
        for h in range(1,min(int(4000/f),20)):
            body = .66+.82*np.exp(-((f*h-442)/178)**2)+.24*np.exp(-((f*h-1180)/244)**2)
            c = body*h**-1.23
            tone += np.sin(h*p + u(0,TAU))*c
        x += tone*(1+.18*breath)
    x = x / np.sqrt(players) + .017*noise(t,950,3170)
    return x*env


def felt(note,seconds=6):
    t = timeline(seconds)
    f = hz(note)
    x = np.zeros_like(t)
    for cents in (-2.6,1.8):
        for h, gain in enumerate((1., .58, .31, .12, .11, .05, .031, .022),1):
            fp = f*h*np.sqrt(1+.00017*h*h)*2**(cents/1200)
            x += gain*np.sin(TAU*fp*t+u(-.47,.47))*shape(t,.003,2.35/h**.83)
    return x+.15*noise(t,232,3110)*shape(t,.002,.032)


def drum():
    t = timeline(3)
    return (sinphase(50+66*np.exp(-t/.048))+.27*noise(t,50,525))*shape(t,.003,.22)


# Sound palettes for the first six profiles. StuG III G has its own envelope.
# Each row controls pitch, tail length, attack brightness and mechanical texture.
PALETTES = ((.91, 1.06, .81, .8), (1.08, .88, 1.1, 1.34),
            (1.14, .81, 1.22, .73), (.82, 1.34, .82, 1.35),
            (1.02, .96, 1.35, 1.07), (.73, 1.59, .90, 1.08))


def panorama(dry, delay, tail, air, amount):
    """Solid centre image with a diffuse stereo field and asymmetric reflections."""
    pair = np.repeat(dry[:, None], 2, axis=1)
    for ear in range(2):
        pair[:, ear] += amount*room(dry, delay + ear*.0067, tail, air)
    return pair


def voice(index, pitch, length, edge, clatter):
    t = timeline(2.3 + length)
    # Transient, low descending kick and airy decay are separate frequency beds.
    dry = (1.22*edge*noise(t, 1150, 11700)*shape(t, .00015, .011) +
           .91*noise(t, 225, 2900)*shape(t, .0007, .034*length) +
           .8*noise(t, 81, 472)*shape(t, .002, .072*length) +
           .98*noise(t, 34, 130)*shape(t, .004, .129*length) +
           .32*noise(t, 32, 120)*shape(t, .016, .26*length) +
           .078*noise(t, 44, 550)*shape(t, .051, .51*length))
    dry += 1.26*sinphase(pitch*(57+135*np.exp(-t/.025)))*shape(t,.002,.108*length)
    dry += .37*sinphase(pitch*(98+45*np.exp(-t/.032)))*shape(t,.004,.12*length)
    dry = np.tanh(1.18*dry)
    wet = panorama(dry, .024, 1.34*length, 4570, .29)
    for at, strength, cutoff, side in ((.123,.28,2640,-.42),(.234,.23,1690,.64),
                                       (.419,.15,1080,-.57),(.651,.083,711,.44),
                                       (.894,.054,590,-.14)):
        put(wet, at*u(.86,1.19), filter_band(dry,46,cutoff), strength, side)
    for at, note, gain, side in ((.006,.67,.35,.12),(.114,.44,.21,-.41),
                                 (.229,.7,.35,.28),(.266,1.37,.18,.32),
                                 (.332,.89,.16,-.61),(.447,.62,.11,-.55)):
        put(wet, at*length**.47, metal(note*pitch, .16, .64), gain*clatter, side)
    save(f"close_{index}", wet, drive=1.18)
    return dry


def strike(grade):
    t = timeline(1.96)
    x = np.zeros_like(t)
    if grade == 0:
        # Glissando with a bright, brief leading edge.
        put(x,0,metal(1.34,.34,1.28),.98)
        x += .38*sinphase(652+2110*np.exp(-t/.104)+77*np.cos(81*t))*shape(t,.01,.127)
        x += .25*noise(t,1610,7210)*shape(t,.001,.028)
        x += .51*noise(t,112,705)*shape(t,.0008,.04)
    elif grade == 1:
        put(x,0,metal(.81,.39,.98),1.03)
        put(x,.012,metal(.47,.17,.71),.94)
        x += .71*noise(t,60,330)*shape(t,.001,.077)
        x += .41*noise(t,510,3700)*shape(t,.0004,.018)
    else:
        # Rough double accent vs a single, more rounded downbeat.
        x += .98*noise(t,80,860)*shape(t,.0004,.047)
        x += .68*noise(t,480,8110)*shape(t,.0002,.026)
        put(x,.006,metal(.68,.32,.8),.66)
        if grade == 2:
            put(x,.072,metal(1.04,.21,1.26),1.22)
            put(x,.088,noise(t,93,1300)*shape(t,.001,.045),.6)
        else:
            x += .92*noise(t,43,244)*shape(t,.001,.131)
            x += 1.13*sinphase(73+120*np.exp(-t/.043))*shape(t,.002,.154)
        for _ in range(7 + grade*2):
            at = u(.041,.36)
            put(x,at,metal(u(.88,2.12),u(.038,.12)),u(.15,.39)*np.exp(-at*3.5))
    outer = x + .23*room(x,.027,.94,3340)
    save(f"strike_{grade}",outer,drive=1.84)
    # Interior resonances are louder, duller, wider and shorter than the field echo.
    scale = (.44,.88,.97,1.28)[grade]
    body = filter_band(x,53,3720)*.91
    body += scale*noise(t,44,306)*shape(t,.0004,.093)
    body += scale*sinphase(64+100*np.exp(-t/.023))*shape(t,.001,.104)
    inner = panorama(body,.009,.43,1790,.28)
    for _ in range(7+grade*3):
        at = u(.026,.38)
        put(inner,at,metal(u(.51,1.22),.126,.54),u(.13,.38)*np.exp(-at*2.8),u(-.86,.86))
    save(f"inside_{grade}",inner,drive=1.3)


def battle():
    voices = [voice(i,*p) for i,p in enumerate(PALETTES)]
    for group, idx in (("mid",1),("deep",5)):
        for label,cutoff,wetness in (("near",5490,.36),("away",1140,.58)):
            x = filter_band(voices[idx],40,cutoff,3)
            x += wetness*room(x,.042,1.59,cutoff)
            put(x,.263,filter_band(voices[idx],46,780),.18)
            save(f"{label}_{group}",x,drive=1.23)
    for grade in range(4):
        strike(grade)
    t = timeline(.85)
    x = np.zeros_like(t)
    put(x,.0,metal(.47,.19,.75),.72)
    x += noise(t,220,2170)*np.exp(-((t-.19)/.11)**2)*(.15+.063*np.sin(t*193))
    for at,pitch,gain in ((.08,1.25,.26),(.198,.81,.24),(.296,.58,.83),(.324,1.19,.48),(.45,.84,.22)):
        put(x,at,metal(pitch,.085),gain)
    save("slide",panorama(x,.013,.38,2290,.22),drive=2.03)
    t = timeline(4.4)
    x = np.zeros_like(t)
    for at, strength, scale in ((0,1.,1.),(.126,.62,.58),(.382,.37,.36),(.794,.26,.4)):
        burst = noise(t,330,9600)*shape(t,.00031,.04*scale)
        burst += noise(t,64,1320)*shape(t,.001,.104*scale)
        burst += noise(t,32,190)*shape(t,.005,.261*scale)
        burst += sinphase(47+96*np.exp(-t/.035))*shape(t,.004,.22*scale)
        put(x,at,np.tanh(burst*1.37),strength)
    for _ in range(39):
        at = u(.054,1.8)
        put(x,at,metal(u(.59,2.),u(.043,.26)),u(.13,.34)*np.exp(-at*1.12))
    x += noise(t,38,255)*shape(t,.048,.63)*.21
    x += room(x,.033,2.34,2190)*.41
    save("cookoff",x,drive=1.31)


def grains(x, count, band, release, spread, gain):
    """An irregular shower of short noise grains after a contact."""
    for _ in range(count):
        decay = u(*release)
        note = u(*band)
        at = .014 + spread*u(0,1)**1.55
        t = timeline(6*decay)
        grain = noise(t, note*.64, note*1.33)*shape(t,.00043,decay)
        put(x,at,grain,gain*u(.2,1.)*np.exp(-1.65*at/spread))


def scattering():
    t = timeline(1.84)
    # A cushion of air, soft low end and a long powdery hiss.
    x = .86*noise(t,49,338)*shape(t,.002,.076)
    x += .39*noise(t,104,940)*shape(t,.004,.11)
    x += .32*noise(t,690,5150)*shape(t,.018,.164)
    x += .13*noise(t,1230,7900)*shape(t,.12,.298)
    grains(x,77,(740,4800),(.006,.026),.67,.093)
    save("snow",x+.18*room(x,.032,.94,2330),drive=1.36)
    # A compact knock, gravel and loose pebbles.
    x = noise(t,52,302)*shape(t,.0007,.062)
    x += .66*noise(t,244,1730)*shape(t,.0005,.047)
    x += .49*noise(t,1560,4930)*shape(t,.001,.019)
    x += .92*sinphase(64+167*np.exp(-t/.013))*shape(t,.001,.078)
    grains(x,51,(220,2900),(.004,.031),.83,.58)
    save("dirt",x+.23*room(x,.026,1.1,2610),drive=1.48)
    # Hard, brittle leading edge and a series of descending rubble knocks.
    x = noise(t,210,10200)*shape(t,.00021,.018)
    x += .88*noise(t,90,1290)*shape(t,.00043,.074)
    x += .55*noise(t,51,332)*shape(t,.003,.114)
    for at,scale in ((.038,.66),(.127,.43),(.219,.33),(.487,.17),(.59,.09)):
        thud = noise(t,146,1150)*shape(t,.00054,.031)
        thud += .53*noise(t,1900,9200)*shape(t,.00018,.015)
        put(x,at,thud,scale)
    grains(x,77,(490,6600),(.003,.024),.94,.48)
    save("wall",x+.38*room(x,.021,1.31,4120),drive=1.55)
    # Thin high cracks punctuate a descending resonance.
    x = .8*noise(t,1230,11400)*shape(t,.00018,.017)
    x += .66*noise(t,54,675)*shape(t,.00041,.082)
    x += .57*sinphase(141+930*np.exp(-t/.056))*shape(t,.001,.096)
    x += .26*sinphase(83+176*np.exp(-t/.118))*shape(t,.006,.181)
    for _ in range(24):
        note = u(1470,6710)
        ping = np.sin(TAU*note*t)*shape(t,.00034,u(.014,.095))
        ping += noise(t,1580,8200)*shape(t,.00023,u(.002,.009))
        at = .008 + .74*u(0,1)**1.83
        put(x,at,ping,u(.067,.29)*np.exp(-at*2.4))
    save("ice",x+.26*room(x,.019,1.09,3970),drive=1.51)
    # Hollow sheet metal, a return clang, then a loose bundle of small rattles.
    x = noise(t,50,410)*shape(t,.00035,.066)
    put(x,0,metal(.46,.41,.86),.94)
    put(x,.008,metal(.91,.18,1.1),.68)
    put(x,.081,metal(.36,.29,.64),.51)
    for _ in range(16):
        at = u(.059,.7)
        put(x,at,metal(u(.63,1.93),u(.038,.17),.62),u(.09,.34)*np.exp(-at*2.2))
    save("wreck",x+.32*room(x,.021,1.14,3710),drive=1.41)


def scenery():
    scattering()
    # A brief swell at the point of passage, a soft whistle and a broad stereo tail.
    for key,focus,glint in (("pass_near",.038,1.),("pass_far",.064,.41)):
        t = timeline(1.22)
        offset = t-focus
        sweep = 1.-.35*np.tanh(offset*36)
        tone = sinphase((643+noise(t,7,44)*17)*sweep)
        rush = .67*noise(t,134,1210)+.29*noise(t,1180,8180)*glint
        rush += .17*tone+.39*noise(t,49,365)
        rush *= np.exp(-np.abs(offset)*np.where(offset<0,42.,16.))*(1.-np.exp(-t/.004))
        put(rush,focus,noise(t,480,8740)*shape(t,.00026,.009),.91*glint)
        put(rush,focus+.007,noise(t,57,840)*shape(t,.0003,.018),.61*glint)
        x = panorama(rush,.026,.72,2660,.28)
        save(key,x,drive=1.37)
    x = np.zeros_like(timeline(.28))
    put(x,0,metal(.71,.049,.62),.89)
    put(x,.046,metal(.43,.034,.62),.51)
    save("dry_click",x,drive=1.43)
    # A second take with different reflections, impacts and air for every vehicle.
    for i,(pitch,length,edge,clatter) in enumerate(PALETTES):
        voice(f"{i}_b",pitch*.984,length*1.047,edge*.91,clatter*1.14)


def falcon():
    """StuG III G in-game mix: boxy snap, descending bass bloom and paired knocks."""
    for key, tuning, swell, width in (("close_6",1.,.039,1.),("close_6_b",.978,.047,1.13)):
        t = timeline(3.55*width)
        snap = 1.32*noise(t,1400,10800)*shape(t,.00017,.012)
        snap += .96*noise(t,180,2100)*shape(t,.00058,.043)
        snap += .79*noise(t,72,498)*shape(t,.001,.081)
        snap += sinphase(tuning*(74+154*np.exp(-t/.023)))*shape(t,.0016,.076)
        # Three short pitched resonances give the initial hit a contained edge.
        for freq, level, decay in ((136,.42,.115),(321,.29,.073),(803,.17,.062)):
            snap += level*np.sin(TAU*freq*tuning*t)*shape(t,.00045,decay)
        body = 1.17*sinphase(tuning*(46+61*np.exp(-t/.028)))*shape(t,.006,.114)
        body += noise(t,37,119)*shape(t,.003,.156)
        body += .46*noise(t,104,571)*shape(t,.008,.087)
        body += .21*noise(t,37,210)*shape(t,.036,.31)
        body += .044*noise(t,71,691)*shape(t,.13,.61)
        dry = snap.copy()
        put(dry, swell, body)
        dry = np.tanh(1.17*dry)
        stereo = panorama(dry,.012,.47,2620,.27)
        for delay, gain, pan in ((.009,.29,-.64),(.017,.21,.71),(.043,.15,-.3)):
            put(stereo, delay*width, filter_band(snap,151,3140), gain, pan)
        # A separate, more distant stereo return carries into the quiet tail.
        for ear in (0,1):
            stereo[:,ear] += .24*room(dry, .138+ear*.022, 1.58*width, 1800)
        for delay, gain, pan in ((.205,.24,.57),(.319,.15,-.65),(.592,.091,-.3)):
            put(stereo, delay*width, filter_band(dry,39,1310), gain, pan)
        for delay, pitch, gain, pan in ((.033,.43,.27,-.13),(.192,.57,.49,-.52),
                                        (.233,1.12,.36,.38),(.422,.64,.19,.24)):
            put(stereo, delay*width, metal(pitch*tuning,.113,.71), gain, pan)
        save(key, stereo, drive=1.13)


def hall(x):
    diff = [room(x[:,j],.064+.009*j,3.6,3060) for j in range(2)]
    x[:,0] += .27*diff[0] + .21*diff[1]
    x[:,1] += .27*diff[1] + .21*diff[0]
    return x


def score():
    # "Ash in the pines" in D minor, eight 2-bar phrases at 64 BPM.
    beat = 60/64
    for name, notes in (("win",(38,45,50,57,64,65,69,74)),
                        ("loss",(34,41,46,53,57,62,60,53))):
        x = np.zeros((R*8,2))
        put(x,.09,drum(),.6)
        for i,n in enumerate(notes):
            if i<5:
                put(x,u(.03,.18),bow(n,6.5,.28),.39,u(-.65,.65))
            else:
                put(x,.34+(i-5)*.83,felt(n),.41,u(-.36,.36))
        x = hall(x)
        x *= np.minimum(1,np.linspace(5,0,len(x)))[:,None]
        save(name,x,drive=.53)
    harmony = (
        (38,45,50,53,64),(34,41,50,53,60),(31,43,50,57,58),(33,45,52,55,62),
        (38,45,53,57,65),(36,43,52,55,62),(34,41,50,57,60),(33,45,52,58,61))
    melody = (
        ((.3,69),(2.9,64),(4.3,65),(6.4,62)),
        ((1.1,60),(4.6,57),(6.1,53)),
        ((.2,62),(3.3,65),(4.8,69),(6.3,70)),
        ((1.2,64),(4.6,61)),
        ((.2,69),(2.9,76),(4.3,77),(6.4,74)),
        ((1.3,72),(3.5,67),(6.1,64)),
        ((.8,65),(3.2,64),(5.1,62),(6.4,57)),
        ((.2,58),(2.2,57),(5.4,52)))
    x = np.zeros((R*74,2))
    for i,chord in enumerate(harmony):
        print("phrase",i+1,flush=True)
        at = i*beat*8
        for j,n in enumerate(chord):
            seconds = u(9.4,11.42)
            vol = (.43,.28,.35,.23,.18)[j]
            put(x,at+u(.04,.42),bow(n,seconds,u(1.16,2.56)),vol,(-.08,.16,-.64,.59,-.41)[j])
        for offset, n in melody[i]:
            put(x,at+offset*beat,felt(n),u(.24,.38),u(-.38,.38))
        put(x,at+.23,drum(),.49)
        if i in (3,4,5,6):
            for offset in (3.45,4.,6.5):
                put(x,at+offset*beat,drum(),u(.19,.31),u(-.4,.4))
    x = hall(x)
    # Wrap the previous chord and reverb into the downbeat.
    x[:R*14] += x[R*60:]
    x = x[:R*60]
    # Circular padding keeps the high-pass filter continuous across the seam.
    y = filter_band(np.concatenate((x[-R:],x)),24,13500)[R:]
    y = np.tanh(y*.56)
    cross = np.linspace(0,np.pi/2,R)
    y[:R] /= (np.cos(cross)+np.sin(cross))[:,None]
    y = np.concatenate((y,y[:R]))
    save("theme",y,1)


if __name__ == "__main__":
    tasks = {"effects":effects,"loops":loops,"score":score,"battle":battle,
             "scenery":scenery,"falcon":falcon}
    for i,(name,fn) in enumerate(tasks.items()):
        if len(sys.argv) == 1 or name in sys.argv[1:]:
            rng = np.random.default_rng(19441226+i)
            u = rng.uniform
            fn()
