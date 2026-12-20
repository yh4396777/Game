"""Rebuild the seven original mono sources for the shop's field recorder.

Optional offline step: Python 3, NumPy, SciPy. No recorded or external samples.
"""

from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, fftconvolve, sosfilt


OUT = Path(__file__).resolve().parents[1] / "game" / "art" / "foley"
RATE = 24000
TAU = np.pi * 2
RNG = np.random.default_rng(1713)


def seconds(length):
    return np.arange(round(RATE * length)) / RATE


def air(t, low, high):
    sos = butter(3, [low, high], btype="band", fs=RATE, output="sos")
    noise = sosfilt(sos, RNG.standard_normal(len(t)))
    return noise / np.std(noise)


def contour(t, *pairs):
    """Raised cosine crossfades between pressure levels."""
    xs, ys = np.array(pairs).T
    phase = np.interp(t, xs, np.arange(len(xs)))
    blend = (1 - np.cos(np.pi * (phase % 1))) * .5
    return np.interp(np.floor(phase) + blend, np.arange(len(xs)), ys)


def ring(track, start, hz, decay, amount, slope=0):
    t = seconds(7 * decay)
    i = round(start * RATE)
    stop = min(len(track), i + len(t))
    if i >= stop:
        return
    t = t[:stop - i]
    track[i:stop] += amount * np.sin(TAU * (hz * t + slope * t**2)) * np.exp(-t / decay)


def write(name, wave, rms):
    # Short, asymmetric iron shed early reflections and a soft tail.
    t = seconds(.36)
    ir = air(t, 150, 4100) * np.exp(-t * 16) * .003
    for delay, amp in [(0, 1), (.031, .17), (.044, -.09), (.059, .06), (.086, .04)]:
        ir[round(delay * RATE)] += amp
    wet = fftconvolve(wave, ir)
    wet *= min(rms / np.sqrt(np.mean(wet[:len(wave)]**2)), .87 / np.max(np.abs(wet)))
    wavfile.write(OUT / (name + ".wav"), RATE, np.int16(wet * 32767))


def fan():
    t = seconds(3.45)
    rpm = 20 + 1.7 * np.sin(t * 1.5) + .08 * np.sin(t * 13) - 4 * np.exp(-t * 8)
    p = np.cumsum(rpm * TAU / RATE)
    head = np.sin(3 * p) + .67 * np.sin(6.004 * p) + .45 * np.sin(9 * p + 1.2)
    pulse = .63 + .3 * np.sin(p / 4) + .09 * np.cos(p / 2)
    wave = head * pulse + .33 * air(t, 68, 205) + .18 * air(t, 350, 790) * pulse
    for when in np.arange(.06, 3.45, .193):
        ring(wave, when + RNG.uniform(0, .012), 390, .025, .34)
    write("fan", wave * contour(t, (0, 0), (.2, 1), (2.25, .84), (3.45, 0)), .119)


def tin():
    t = seconds(2.13)
    wave = .32 * air(t, 110, 580) + .11 * air(t, 800, 4200)
    for _ in range(940):
        when = RNG.uniform(0, 2.1)
        ring(wave, when, RNG.uniform(1700, 6800), RNG.uniform(.0015, .004), .11)
        ring(wave, when, RNG.uniform(511, 542), .008, .052)
    swell = contour(t, (0, 0), (.3, .96), (.75, .52), (1.15, .71), (1.94, .08), (2.13, 0))
    write("rice", wave * swell, .071)


def horn():
    t = seconds(1.89)
    pressure = contour(t, (0, 0), (.19, .92), (.63, 1), (1.37, .92), (1.61, .56), (1.89, 0))
    p = np.cumsum((137 + 11 * pressure + .75 * np.sin(11.9 * t)) * TAU / RATE)
    wave = np.sin(p) + .39 * np.sin(p * 2.003) + .12 * np.sin(3 * p)
    wave += .44 * np.sin(p * 1.488) + .09 * np.sin(p * 4.015) + .033 * air(t, 112, 450)
    wave += .065 * air(t, 600, 2660) * (1 - pressure)
    write("bottle", wave * pressure, .115)


def bell():
    t = seconds(2.35)
    wave = .66 * air(t, 1800, 4900) * np.exp(-t * 340)
    for hz, decay, amp in [(330, .24, .69), (662, .55, 1), (665, .64, .66),
                           (993, .57, .45), (1349, .26, .37), (1817, .12, .48), (2520, .27, .13)]:
        ring(wave, 0, hz, decay, amp)
    write("enamel", wave, .088)


def door():
    t = seconds(1.53)
    wave = .36 * air(t, 68, 180) * contour(t, (0, 0), (.19, 1), (.89, .7), (1.22, 0))
    when = .014
    while when < 1.06:
        impulse = RNG.uniform(.33, .82)
        for hz, decay in [(161, .042), (323, .066), (832, .025), (1150, .022)]:
            ring(wave, when, hz, decay, impulse)
        when += RNG.uniform(.066, .083) + .1 * (when - .65)**2
    for hz in [82, 101, 302, 372, 733]:
        ring(wave, 1.12, hz, .09, .87, -19)
    write("shutter", wave, .085)


def canvas():
    t = seconds(2.47)
    wave = .115 * air(t, 1900, 7200) + .029 * air(t, 240, 1200)
    for _ in range(227):
        when = RNG.uniform(0, 2.45)
        amp = RNG.uniform(.09, .5)
        ring(wave, when, RNG.uniform(310, 655), .009, amp, -1590)
        ring(wave, when, RNG.uniform(1200, 2100), .003, amp * .52)
    write("umbrella", wave * contour(t, (0, 0), (.15, 1), (1.53, .82), (2.47, 0)), .042)


def vinyl():
    # The fourth marker on the theatre platter, isolated by the archivist.
    t = seconds(.78)
    wave = air(t, 320, 2900) * contour(t, (0, 0), (.03, .05), (.38, .04), (.78, 0))
    for when, amp in [(.103, .93), (.122, .23), (.27, .58)]:
        ring(wave, when, 129, .045, amp * .9)
        ring(wave, when, 883, .007, amp)
        ring(wave, when, 1220, .013, amp * .66)
    write("cue", wave, .068)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for source in [fan, tin, horn, bell, door, canvas, vinyl]:
        source()
