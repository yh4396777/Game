"""Render the four six-second shots in Last Shift. No samples, music or speech.

Run with Python 3, NumPy and SciPy. Cue times are absolute seconds in the cut.
"""
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt


OUT = Path(__file__).resolve().parents[1] / "game" / "art" / "last_shift.wav"
RATE = 32000
TAU = 2 * np.pi
RNG = np.random.default_rng(92051)
MIX = np.zeros((24 * RATE, 2))


def time(duration):
    return np.arange(round(duration * RATE)) / RATE


def air(t, lo, hi):
    filt = butter(3, (lo, hi), fs=RATE, btype="band", output="sos")
    signal = sosfilt(filt, RNG.standard_normal(len(t)))
    return signal / signal.std()


def fade(t, start, end):
    return .5 - .5 * np.cos(np.pi * np.clip((t - start) / (end - start), 0, 1))


def put(start, signal, pan=0):
    """Place a mono source along a continuous equal-power left-right path."""
    i = round(start * RATE)
    angle = (1 + pan) * np.pi / 4
    MIX[i:i + len(signal), 0] += signal * np.cos(angle)
    MIX[i:i + len(signal), 1] += signal * np.sin(angle)


def rain(start, stop, level, cutoff, density):
    t = time(stop - start)
    swell = fade(t, 0, .19) * fade(t, stop - start, stop - start - .24)
    for side in (-.85, .85):
        gust = .93 + .09 * np.sin(2.8 * t + side) + .05 * np.cos(5.8 * t)
        wash = .9 * air(t, 150, 590) + .86 * air(t, 540, cutoff) + .4 * air(t, 81, 234)
        put(start, level * swell * gust * wash, side)
    # A few nearby drops stand out from the diffuse bed. Vary the surface
    # resonance, contact time and apparent direction independently.
    u = time(.073)
    surface = butter(2, (610, cutoff * 1.42), fs=RATE, btype="band", output="sos")
    for at in RNG.uniform(.05, t[-1] - .08, round(t[-1] * density)):
        hz = RNG.uniform(410, min(2550, cutoff))
        hit = sosfilt(surface, RNG.normal(size=len(u))) + .15 * np.sin(TAU * hz * u)
        hit *= fade(u, 0, .0005) * np.exp(-u * RNG.uniform(120, 325))
        put(start + at, level * RNG.uniform(.6, 3.3) * hit, RNG.uniform(-.9, .9))


def diesel(t, rpm):
    # Three exhaust pulses per revolution of a four-stroke six-cylinder.
    angle = np.cumsum(TAU * rpm / (60 * RATE))
    pulses = np.sin(3 * angle) + .74 * np.sin(6 * angle + .8) + .37 * np.sin(9 * angle)
    rattle = air(t, 117, 380) * (.4 + .29 * np.sin(3 * angle))
    return pulses * (1 + .15 * np.cos(angle / 2)) + rattle + .47 * air(t, 45, 122)


def quay():
    rain(0, 6.13, .014, 3650, 49)
    t = time(6.1)
    x = (3 - t) * 13.4
    distance = np.hypot(x, 5.7)
    side = x / distance
    approach = (5.7 / distance) ** .94 * fade(t, 0, .48) * fade(t, 6.1, 5.87)
    rpm = (1440 + 21 * np.sin(t * 3.2)) * 343 / (343 - 13.4 * side)
    put(0, .092 * approach * diesel(t, rpm), .78 * side)
    # Wet tyre spray follows the cab. The two rear axles cross the puddle later.
    for offset, level in [(0, .035), (.46, .027), (.57, .022)]:
        d = (3 + offset - t) * 2.5
        spray = air(t, 246, 1300) + .39 * air(t, 930, 3900)
        put(0, level * spray * approach / np.hypot(1, d), .85 * np.tanh(d))


def cab():
    rain(5.95, 12.08, .008, 1720, 21)
    t = time(6.16)
    sway = np.sin(3.21 * t + .4) + .32 * np.sin(t * 6.7)
    cut = fade(t, 0, .16) * fade(t, 6.16, 6.03)
    motor = diesel(t, 1418 + 26 * sway - 109 * fade(t, 3.2, 5.2))
    put(5.92, cut * (.055 * motor + .019 * air(t, 52, 190)), .13 * sway)
    # Bridge expansion joints, front wheels first, then rear.
    for at in [6.39, 8.24, 10.36, 11.51]:
        for lag, strength in [(0, .095), (.285, .061)]:
            u = time(.31)
            thud = np.sin(TAU * u * (112 - 185 * u)) + .53 * air(u, 62, 240)
            put(at + lag, strength * thud * np.exp(-23 * u) * fade(u, 0, .005), -.2 + lag)
    # A single loaded wiper arm drags on damp glass and flips at each end.
    for start, length, direction in [(7.12, .83, 1), (8.01, .96, -1)]:
        u = time(length)
        path = fade(u, 0, length)
        speed = np.sin(np.pi * u / length)
        drag = air(u, 315, 1240) + .22 * air(u, 1280, 3300)
        rubber = np.sin(np.cumsum(TAU * (183 + speed * 92 + 8 * np.sin(39 * u)) / RATE))
        put(start, (.028 * drag + .023 * rubber) * speed ** .64, direction * (path - .5))
        click = time(.21)
        put(start + length, .061 * air(click, 140, 636) * np.exp(-34 * click),
            direction * .48)


def key_strike(start, level, pan):
    t = time(.55)
    wood = np.exp(-38 * t) * (np.sin(TAU * 197 * t) + .6 * np.sin(TAU * 381 * t))
    hit = .81 * wood + .64 * air(t, 580, 3500) * np.exp(-155 * t)
    # Two small irregular brass plates and a loose steel split ring.
    for hz, decay, gain in [(1267, 48, .32), (2183, 27, .26), (3094, 32, .19),
                            (4063, 39, .11), (4917, 43, .074)]:
        hit += gain * np.exp(-decay * t) * np.sin(TAU * hz * t)
    ring = np.maximum(t - RNG.uniform(.007, .018), 0)
    hit += .23 * (np.sin(1774 * TAU * ring) + np.sin(3457 * TAU * ring)) * np.exp(-46 * ring)
    hit *= level * fade(t, 0, .00047)
    put(start, hit, pan)
    put(start + .013, .16 * hit, -.41)
    put(start + .032, .094 * hit, .59)


def room():
    rain(11.92, 18.16, .0035, 960, 5)
    for at, strength, pos in [(14.25, .24, -.08), (14.278, .082, -.05),
                              (14.48, .153, .05), (14.531, .071, .08),
                              (14.567, .034, .09), (14.61, .015, .09)]:
        key_strike(at, strength, pos)
    rain(14.89, 18.09, .009, 2100, 37)
    for at in [15.21, 15.66, 15.74, 16.31, 17.14, 17.49]:
        t = time(.23)
        tap = air(t, 330, 1040) * np.exp(-67 * t) + np.sin(TAU * 444 * t) * np.exp(-32 * t)
        put(at, .037 * tap, RNG.uniform(.22, .69))


def alley():
    rain(17.88, 24, .012, 3100, 32)
    t = time(6)
    hum = np.sin(TAU * 100 * t) + .37 * np.sin(TAU * 200 * t) + .3 * air(t, 480, 615)
    put(18, .011 * hum * fade(t, 0, .16) * (1 + .09 * np.cos(t * 28)), .46)
    for at in [18.43, 19.08, 19.65, 20.27, 20.86, 21.55, 22.14, 22.82, 23.51]:
        side = (at - 20.96) * .32
        strength = .078 * (1 - .64 * side ** 2) * RNG.uniform(.86, 1.1)
        for lag, factor in [(0, 1), (.091, .55)]:
            u = time(.35)
            sole = air(u, 92, 318) + .29 * air(u, 390, 1110)
            splash = air(u, 840, 3200) * fade(u, .01, .043) * np.exp(-21 * u)
            step = sole * np.exp(-31 * u) + .73 * splash
            put(at + lag, strength * factor * step * fade(u, 0, .008), side)


if __name__ == "__main__":
    quay()
    cab()
    room()
    alley()
    # Keep the brass attack and leave headroom for the game's title ambience.
    t = time(24)
    MIX *= (fade(t, 0, .22) * fade(t, 23.94, 22.94))[:, None]
    MIX *= min(1., .43 / np.max(np.abs(MIX)))
    wavfile.write(OUT, RATE, np.rint(MIX * 32767).astype("<i2"))
