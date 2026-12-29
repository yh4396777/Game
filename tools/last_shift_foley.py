"""Render the West Lane cut's environmental track. No samples, music or speech.

Run with Python 3, NumPy and SciPy. Cue times are absolute seconds in the cut.
"""
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, oaconvolve, sosfilt


OUT = Path(__file__).resolve().parents[1] / "game" / "art" / "west_lane.wav"
RATE = 32000
DURATION = 78
TAU = 2 * np.pi
RNG = np.random.default_rng(92051)
MIX = np.zeros((DURATION * RATE, 2))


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


def strike(start, level, pan, modes, contact, duration=.48, attack=.0007):
    """Each mode is a material resonance in Hz, decay per second and gain."""
    t = time(duration)
    lo, hi, decay, weight = contact
    sound = weight * air(t, lo, hi) * np.exp(-decay * t)
    for hz, loss, gain in modes:
        sound += gain * np.sin(TAU * hz * t) * np.exp(-loss * t)
    put(start, level * sound * fade(t, 0, attack) * fade(t, duration, duration - .06), pan)


def rain(start, stop, level, cutoff, density, transition=.55):
    t = time(stop - start)
    swell = fade(t, 0, transition) * fade(t, stop - start, stop - start - transition)
    for side in (-.85, .85):
        gust = .94 + .18 * np.sin(1.17 * t + side) + .06 * np.cos(4.1 * t)
        wash = .85 * air(t, 91, cutoff) + .41 * air(t, 86, 417)
        wash += .38 * air(t, 330, cutoff * 1.93) + .37 * air(t, 48, 208)
        put(start, level * swell * gust * wash, side)
    # A few nearby drops stand out from the diffuse bed. Vary the surface
    # resonance, contact time and apparent direction independently.
    u = time(.112)
    surface = butter(2, (590, cutoff * 1.75), fs=RATE, btype="band", output="sos")
    for at in RNG.uniform(.05, t[-1] - .08, round(t[-1] * density)):
        hz = RNG.uniform(570, min(3300, cutoff))
        hit = sosfilt(surface, RNG.normal(size=len(u)))
        hit += .34 * np.sin(TAU * hz * u * (1 + u * RNG.uniform(.4, 4.3)))
        hit *= fade(u, 0, .0014) * np.exp(-u * RNG.uniform(61, 174))
        put(start + at, swell[round(at * RATE)] * level * RNG.uniform(.7, 2.7) * hit,
            RNG.uniform(-.9, .9))


def horn(at, length, level, pan):
    # A distant ship's diaphragm takes a moment to reach full pressure. The
    # reflection off the far bank persists after the steam valve closes.
    t = time(length + 2.7)
    pressure = fade(t, .07, .45) * fade(t, length + .46, length)
    phase = np.cumsum(TAU * (89 + 5.5 * pressure + .26 * np.sin(t * 7)) / RATE)
    tone = np.sin(phase) + .54 * np.sin(2 * phase - .8) + .28 * np.sin(3 * phase + .5)
    tone += .16 * np.sin(4 * phase) + .065 * air(t, 180, 580)
    put(at, level * (tone * pressure + .055 * air(t, 490, 1230)
                     * fade(t, 0, .04) * fade(t, length + .24, length)), pan)
    for lag, side in [(.31, -.69), (.53, .78)]:
        tail = fade(t, .14, .54) * np.exp(-1.85 * np.maximum(t - length, 0))
        put(at + lag, level * .21 * tone * tail * fade(t, t[-1], t[-1] - .2), side)


def diesel(t, rpm):
    # Three exhaust pulses per revolution of a four-stroke six-cylinder.
    angle = np.cumsum(TAU * rpm / (60 * RATE))
    pulses = np.sin(3 * angle) + .74 * np.sin(6 * angle + .8) + .37 * np.sin(9 * angle)
    rattle = air(t, 117, 380) * (.4 + .29 * np.sin(3 * angle))
    return pulses * (1 + .15 * np.cos(angle / 2)) + rattle + .47 * air(t, 45, 122)


def quay():
    rain(0, 6.79, .02, 4210, 81)
    horn(.53, 1.94, .05, -.42)
    t = time(6.97)
    x = (4.1 - t) * 13.4
    distance = np.hypot(x, 5.7)
    side = x / distance
    approach = (5.7 / distance) ** .94 * fade(t, 0, .48) * fade(t, 6.97, 6.44)
    rpm = (1440 + 21 * np.sin(t * 3.2)) * 343 / (343 - 13.4 * side)
    put(0, .092 * approach * diesel(t, rpm), .78 * side)
    # Wet tyre spray follows the cab. The two rear axles cross the puddle later.
    for offset, level in [(0, .035), (.46, .027), (.57, .022)]:
        d = (4.1 + offset - t) * 2.5
        spray = air(t, 246, 1300) + .39 * air(t, 930, 3900)
        put(0, level * spray * approach / np.hypot(1, d), .85 * np.tanh(d))


BUCKET = [(189, 9, .29), (382, 6.7, .57), (673, 5.6, .42), (1233, 9, .25),
          (1829, 14, .16), (3135, 18, .11)]


def kitchen():
    rain(6.16, 11.46, .008, 1090, 6)
    # An empty riser shudders behind the wall, then goes dead.
    for at, level in [(6.89, .068), (7.24, .042), (7.32, .026)]:
        strike(at, level, -.42, [(134, 9, .93), (290, 13, .46), (649, 31, .24)],
               (220, 740, 18, .58), attack=.008)
    t = time(.71)
    put(6.97, .025 * air(t, 450, 2220) * fade(t, 0, .04) * fade(t, .71, .18), -.28)
    # Water cavity closes almost instantly. The empty enamel pail rings on.
    t = time(.095)
    bubble = np.sin(TAU * (841 * t + 4521 * t * t))
    put(8.65, .19 * (bubble + .52 * air(t, 1350, 4480)) * np.exp(-55 * t)
        * fade(t, 0, .0005), .1)
    strike(8.65, .093, .12, BUCKET, (890, 5450, 236, .44), 1.3)
    for at, power in [(8.693, .023), (8.756, .011)]:
        strike(at, power, .23, BUCKET, (1050, 4700, 192, .72), .81)


def queue():
    rain(10.54, 16.95, .016, 3460, 54)
    # A short gust of wind rattles the closed shutter in its runners.
    t = time(1.49)
    gust = fade(t, 0, .52) * fade(t, 1.49, .6)
    put(11.16, .029 * gust * (air(t, 50, 176) + .34 * air(t, 220, 670)), -.53)
    for offset in [.24, .39, .52, .61, .74, .86, 1.08, 1.15]:
        strike(11.16 + offset, .07 * gust[round(offset * RATE)], -.48,
               [(116, 17, .7), (272, 27, .41), (477, 32, .22)], (325, 2630, 60, .71))
    # Several different pails on stone. A swinging bail ticks the rim twice.
    for at, ratio, side in [(12.87, .82, .54), (14.35, 1., -.18), (15.58, .68, .36)]:
        modes = [(freq * ratio, loss * 1.3, gain) for freq, loss, gain in BUCKET]
        strike(at, .081, side, modes, (110, 840, 52, 1.18), .96)
        for lag, gain in [(.18, .045), (.266, .018)]:
            strike(at + lag, gain, side, modes[2:], (1430, 4970, 162, .77), .65)


def shop():
    rain(16.03, 26.52, .011, 1440, 10)
    # A loose clapper swings several times in the same bronze bell.
    bell = [(751, 2.6, .59), (757, 3.2, .22), (1576, 3.9, .32),
            (2647, 5.3, .12), (4203, 12, .07)]
    for at, level in [(17., .102), (17.26, .068), (17.59, .024)]:
        strike(at, level, -.33, bell, (880, 3840, 140, .35), 2.37)
    wood = [(166, 18, .8), (314, 24, .54), (502, 46, .38)]
    strike(17.83, .082, -.47, wood, (134, 824, 43, .72))
    # Cash drawer pawl, rack sliding out and stop. Two coins bounce on wood.
    for at, level in [(20.92, .066), (21., .105), (21.34, .12), (21.385, .052)]:
        strike(at, level, .35, wood, (373, 2710, 87, .82))
    t = time(.36)
    put(21., .028 * air(t, 160, 1170) * fade(t, 0, .04) * fade(t, .353, .265), .32)
    for at, ratio in [(21.71, 1.), (22.13, .86)]:
        for lag, level in [(0, .108), (.079, .054), (.113, .027), (.128, .017)]:
            strike(at + lag, level, .24 - lag, [(207, 57, .86), (2672 * ratio, 19, .52),
                   (3124 * ratio, 36, .4), (5021 * ratio, 45, .23)], (913, 5470, 205, .47))


def cab():
    rain(25.19, 35.89, .011, 1720, 25)
    t = time(12.07)
    sway = np.sin(3.21 * t + .4) + .32 * np.sin(t * 6.7)
    cut = fade(t, 0, 2.95) * fade(t, 12.07, 11.94)
    rpm = 1418 + 26 * sway - 179 * fade(t, 7.91, 9.34) - 487 * fade(t, 11.1, 12.07)
    put(23.84, cut * (.05 * diesel(t, rpm) + .02 * air(t, 52, 190)), .13 * sway)
    # Front and rear suspension compress in turn. The last bump is higher.
    for at, force in [(26.39, .66), (29.62, .72), (31.46, .63), (33.41, 1.48)]:
        for lag, strength in [(0, .124), (.325, .089)]:
            u = time(.47)
            thud = np.sin(TAU * u * (106 - 96 * u)) + .53 * air(u, 62, 240)
            put(at + lag, force * strength * thud * np.exp(-17 * u)
                * fade(u, 0, .005), -.2 + lag)
            strike(at + lag + .064, force * .043, .27, [(362, 24, .59), (788, 34, .28)],
                   (514, 2840, 67, .94))
    # A single loaded wiper arm drags on damp glass and flips at each end.
    for start, length, direction in [(28.1, .83, 1), (28.97, .93, -1)]:
        u = time(length)
        path = fade(u, 0, length)
        speed = np.sin(np.pi * u / length)
        drag = air(u, 315, 1240) + .22 * air(u, 1280, 3300)
        rubber = np.sin(np.cumsum(TAU * (183 + speed * 92 + 8 * np.sin(39 * u)) / RATE))
        put(start, (.028 * drag + .023 * rubber) * speed ** .64, direction * (path - .5))
        click = time(.21)
        put(start + length, .061 * air(click, 140, 636) * np.exp(-34 * click),
            direction * .48)
    # Tyre hiss and brakes cut together. The pneumatic valve exhaust survives
    # the cut, then matches the short release of the prosthetic's ratchet.
    t = time(1.02)
    press = fade(t, 0, .19) * fade(t, 1.02, .965)
    pitch = 848 - 247 * t + 28 * np.sin(19 * t) + 7 * air(t, 22, 52)
    squeal = np.sin(np.cumsum(TAU * pitch / RATE))
    put(34.94, press * (.047 * air(t, 240, 1920) + .018 * air(t, 1020, 3570)
        + .036 * squeal * (1 + .39 * np.sin(34 * t))), -.27)
    t = time(.68)
    put(35.79, .074 * air(t, 963, 4490) * fade(t, 0, .027) * np.exp(-9 * t), .42)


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


def desk():
    rain(35.95, 44.88, .009, 1180, 11)
    # A loaded ratchet slips a few teeth and the joint locks against the stop.
    for at, level in [(36.6, .119), (36.693, .067), (36.764, .057), (36.818, .054),
                      (36.86, .039), (36.89, .032), (37.07, .094)]:
        strike(at, level, -.24, [(248, 41, .86), (698, 27, .48), (1493, 39, .28),
               (2538, 48, .17)], (987, 4780, 118, .79))
    t = time(.51)
    put(36.58, .026 * (air(t, 286, 895) + .26 * air(t, 1384, 3410))
        * fade(t, 0, .09) * fade(t, .51, .31), -.24)
    for at, strength, pos in [(42.25, .205, -.08), (42.278, .082, -.05),
                              (42.48, .153, .05), (42.531, .071, .08),
                              (42.567, .034, .09), (42.61, .015, .09)]:
        key_strike(at, strength, pos)


def room():
    rain(43.71, 56.48, .012, 1680, 27)
    for i in range(11):
        strike(44.53 + i, .057, -.54, [(627, 78, .71), (1803 + 427 * (i % 2), 92, .53)],
               (1405, 5130, 158, .81), .13)
        strike(44.542 + i, .022, -.49, [(1163, 109, .73)], (840, 3270, 147, .83), .12)
    horn(54.53, 1.82, .039, .41)


def alley():
    rain(55.5, 63.52, .018, 3680, 69)
    t = time(7)
    hum = np.sin(TAU * 100 * t) + .37 * np.sin(TAU * 200 * t) + .3 * air(t, 480, 615)
    put(56, .012 * hum * fade(t, 0, .16) * fade(t, 7, 6.41)
        * (1 + .09 * np.cos(t * 28)), .46)
    # Two distinct walking cadences. Foreground boot heel, then wet toe.
    for first, stride, gain in [(55.93, .61, .131), (56.37, .564, .071)]:
        for i in range(12):
            at = first + i * stride + RNG.uniform(-.032, .032)
            side = .86 * np.tanh((i - 5.5) * .31)
            strength = gain * (1 - side ** 2) * RNG.uniform(.86, 1.1)
            for lag, factor in [(0, 1), (.091, .55)]:
                u = time(.35)
                sole = air(u, 92, 318) + .29 * air(u, 390, 1110)
                splash = air(u, 840, 3200) * fade(u, .01, .043) * np.exp(-21 * u)
                step = sole * np.exp(-27 * u) + 1.02 * splash
                put(at + lag, strength * factor * step * fade(u, 0, .008), side)


def window():
    rain(62.56, 72.76, .014, 2430, 45)
    # Water taps the windowpane at irregular intervals, in small gusts.
    for at in RNG.uniform(63., 71.6, 32):
        strike(at, RNG.uniform(.016, .044), RNG.uniform(.19, .72),
               [(442, 32, .73), (870, 43, .26)], (372, 1590, 101, .85), .24)
    t = time(8.58)
    path = np.tanh((t - 3.8) * .56)
    street = diesel(t, 1320 - 91 * path) + .42 * air(t, 104, 550)
    put(63.34, .018 * street * (1 - path ** 2) * fade(t, 0, .38)
        * fade(t, 8.58, 8.19), .53 * path)
    rain(71.43, DURATION, .0095, 1210, 15)
    for at, length in [(73.25, .47), (74.05, .51)]:
        t = time(length + .26)
        rev = fade(t, 0, .048) * np.exp(-23 * np.maximum(t - length, 0))
        angle = np.cumsum(TAU * (187 * rev + 2.4 * np.sin(52 * t)) / RATE)
        # Eccentric motor against a wood nightstand. The case loses contact
        # briefly on each turn, exciting a short noisy rattle.
        contact = np.maximum(np.sin(angle) - .49, 0)
        buzz = np.sin(angle) + .37 * np.sin(2 * angle + .4) + .15 * np.sin(3 * angle)
        put(at, .066 * rev ** 2 * (buzz + 2.19 * contact * air(t, 203, 2230)), -.15)


def reflections():
    # Diffuse short reflections on walls and wet stone. Decouple the two
    # sides, keeping low engine noise and close attacks in the direct path.
    dry = MIX.mean(axis=1)
    t = time(.67)
    for channel in range(2):
        ir = air(t, 280, 4560) * np.exp(-10.5 * t) * fade(t, .016, .038)
        ir *= .093 / np.linalg.norm(ir)
        MIX[:, channel] += oaconvolve(dry, ir)[:len(dry)]


if __name__ == "__main__":
    quay()
    kitchen()
    queue()
    shop()
    cab()
    desk()
    room()
    alley()
    window()
    reflections()
    # Leave headroom for the independently adjustable dialogue bus.
    t = time(DURATION)
    MIX *= (fade(t, 0, .48) * fade(t, DURATION - .11, DURATION - 1.84))[:, None]
    MIX *= min(1., .48 / np.max(np.abs(MIX)))
    wavfile.write(OUT, RATE, np.rint(MIX * 32767).astype("<i2"))
