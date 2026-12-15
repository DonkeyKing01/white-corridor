"""Original stereo field soundscapes. Run python tools/audio/ambience19.py."""
import wave
import numpy as np
from scipy import signal
from score import OUT, R, TAU, filter_band, loop, noise, put, room, shape, sinphase, timeline, u


def breeze(t, strength, leaves):
    """The low broad wash shares a centre. Gusts wander between the channels."""
    air = np.zeros((len(t), 2))
    base = noise(t, 72, 360) * strength
    for k in range(2):
        drift = .53 + .18 * np.cos(t*.76 + 1.7*k) + .11 * np.sin(t*1.71 - k)
        air[:, k] = .34 * base + .34 * drift * noise(t, 69, 251)
        air[:, k] += .15 * strength * noise(t, 282, 1080)
        air[:, k] += leaves * drift * noise(t, 1020, 4270)
        air[:, k] += .035 * drift * noise(t, 3700, 7100)
    return air


def desert():
    t = timeline(35)
    flow = .55 + .18*np.cos(.52*t) + .13*np.sin(.92*t) + .07*noise(t, .2, .42)
    air = breeze(t, flow, .047)
    for k in range(2):
        # Turbulence across small openings in buildings.
        air[:, k] += .098 * noise(t, 371, 416, 3) * np.maximum(0, flow-.32)
        air[:, k] += .058 * noise(t, 672, 746, 3) * np.maximum(0, .68-flow)
    for n, at in enumerate((.5, 3.9, 9.1, 11.2, 17.4, 23.9, 27.1, 30.6)):
        v = timeline(u(2.8, 5.7))
        pan = (-1)**n * np.cos(np.pi*v/v[-1]) * .86
        swell = np.sin(np.pi*v/v[-1])**2
        grit = noise(v, 1300, 5700) * (.9 + .14*noise(v, 6, 19))
        rush = .104*noise(v, 240, 1100) + .074*grit + .22*noise(v, 94, 180)
        for k in range(2):
            put(air[:, k], at, rush*swell*np.sqrt(1+(-1)**k*pan))
        # Individually timed sand grains against the metalwork.
        p = timeline(.022)
        for _ in range(132):
            moment = u(.21, .81)
            tap = noise(p, 1700, 6200)*shape(p, .00022, u(.0017, .004))
            put(air, at+moment*v[-1], tap, u(.03, .16), .75*np.cos(np.pi*moment)*(-1)**n)
    return air


def song(tape, start, pan, notes, gain):
    """Each note traces a curved whistle with a slightly uneven pitch and a breath tail."""
    motif = timeline(sum(n[0] + n[4] for n in notes) + 1.1)
    offset = 0.
    for seconds, lo, apex, hi, gap in notes:
        t = timeline(seconds)
        a = t/t[-1]
        pitch = np.interp(a, [0, .22, .53, .88, 1], [lo, lo*.91 + apex*.09, apex, hi, hi*.97])
        pitch *= 1 + u(.004, .024)*np.sin(TAU*t*u(17., 31.)) + .004*noise(t, 41, 128)
        body = sinphase(pitch) + .18*sinphase(pitch*2.01) + .075*noise(t, 836, 3100)
        put(motif, offset, body*np.sin(np.pi*a)**.76, u(.66, 1.))
        offset += seconds + gap
    put(tape, start, motif, gain, pan)
    for side in (-1, 1):
        put(tape, start, room(motif, u(.033, .063), .62, 2800), gain*.32, side*.85)


def island():
    t = timeline(42)
    flow = .46 + .11*np.cos(.57*t) + .068*noise(t, .17, .49)
    air = breeze(t, flow, .052)
    for k in range(2):
        # Long surf with separate envelopes on either side of shore.
        tide = .42 + .18*np.sin(t*.87+k*.36) + .17*np.cos(t*1.39+k*.83)
        air[:, k] += (.21*noise(t, 99, 492) + .078*noise(t, 618, 2738)) * tide
        for freq in (2170, 3160, 4140):
            colony = noise(t, freq-140, freq+215, 4)
            buzz = np.maximum(.05, .58+.36*np.sin(t*u(.43, .72)+k) + .15*noise(t, .26, .72))
            chirr = 1+.43*sinphase(u(52, 73) + 3.4*np.sin(t*3.62))
            air[:, k] += .021*colony*buzz*chirr
    # Three distinct calls with varying distance and replies across the canopy.
    for at, pan, gain in ((3.6, -.54, .17), (7.7, .66, .123), (26.1, -.45, .196)):
        song(air, at, pan, [(.31, 632, 834, 784, .12), (.38, 756, 985, 864, .19),
                            (.48, 921, 802, 596, .1)], gain)
    for at, pan in ((.8, .39), (12.2, .65), (22.6, -.71), (36.6, .62)):
        notes = [(u(.089, .14), 1328, u(1670, 1970), 1180, u(.067, .146))
                 for _ in range(int(u(3, 7)))]
        song(air, at, pan, notes, u(.094, .161))
    for at in (5.1, 16.4, 17.8, 31.3, 32.8, 39.3):
        song(air, at, -.19, [(.23, 468, 396, 417, .12), (.37, 449, 597, 401, .03)], .113)
    return air


def pasture():
    t = timeline(45)
    flow = .47 + .15*np.cos(.51*t) + .084*noise(t, .19, .47)
    air = breeze(t, flow, .07)
    for k in range(2):
        rustle = np.maximum(0., .44 + .246*np.sin(t*.88 + k) + .16*noise(t, 1.3, 4.7))
        air[:, k] += .092*rustle*noise(t, 462, 1993)
    for at, pan in ((3.1, -.62), (10.8, .59), (23.7, -.6), (33.2, -.42), (40.3, .47)):
        notes = [(.22, 1390, 1810, 1610, .15), (.16, 1770, 1850, 1442, .08)]
        notes += [(u(.065, .1), 1545, u(1830, 2240), 1673, u(.033, .064))
                  for _ in range(int(u(2, 7)))]
        song(air, at, pan, notes, u(.089, .153))
    for at, pan in ((6.1, .12), (18.5, .53), (27.1, -.44), (38., .06)):
        song(air, at, pan, [(.113, 2180, 1936, 1480, .17), (.13, 2040, 1770, 1580, .19)], .112)
    # Irregular, muted cowbells beyond the hedgerow.
    v = timeline(1.58)
    for at in (8.6, 9.06, 15.1, 15.38, 29.9, 31.3, 31.74, 32.02):
        bell = np.zeros_like(v)
        for hz, decay, weight in ((426, .31, 1.), (679, .25, .78), (940, .16, .37), (1501, .11, .24)):
            bell += weight*np.sin(TAU*v*hz*u(.998, 1.002))*shape(v, .006, decay)
        put(air, at, bell+.51*room(bell, .059, .78, 1350), u(.056, .095), .53)
    return air


def save_bed(name, x, gain):
    # Match the wind slot's playback level. The two-second equal-power overlap
    # and periodic resampling kernel keep even the seam in continuous motion.
    x = np.tanh(loop(filter_band(x, 36, 6950, 3), 2)*gain)
    x = signal.resample_poly(x, 1, 2, axis=0, padtype="wrap")
    x *= .91 / np.max(np.abs(x))
    with wave.open(str(OUT/(name+".wav")), "wb") as f:
        f.setparams((2, 2, R//2, len(x), "NONE", ""))
        f.writeframes(np.rint(x*32767).astype("<i2").tobytes())


if __name__ == "__main__":
    save_bed("desert19", desert(), 1.04)
    save_bed("jungle19", island(), 1.01)
    save_bed("bocage19", pasture(), 1.03)
