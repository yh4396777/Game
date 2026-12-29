"""Cut existing West Lane stems and a dry English harbor bulletin for 停火那晚.

Pass the 8 s broadcast WAV as the only argument. Requires NumPy and SciPy.
The two 32 kHz PCM stems share the picture clock in game/ui/last_shift.gd.
"""
import sys
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, resample_poly, sosfilt


ART = Path(__file__).resolve().parents[1] / "game/art"
RATE = 32000
FRAMES = RATE * 49 + RATE // 4


def read(path):
    rate, audio = wavfile.read(path)
    assert audio.dtype == np.int16
    x = audio.astype(float) / 32768
    return x if rate == RATE else resample_poly(x, RATE, rate)


def lay(dest, at, src, start, length, gain=1., fade=.04):
    first, i, n, m = [round(v * RATE) for v in (at, start, length, fade)]
    x = src[i:i + n].copy() * gain
    ramp = np.sin(np.linspace(0, np.pi / 2, m)) ** 2
    if x.ndim > 1:
        ramp = ramp[:, None]
    x[:m] *= ramp
    x[-m:] *= ramp[::-1]
    dest[first:first + n] += x


def render(bulletin):
    mic = read(bulletin)
    if mic.ndim == 2:
        mic = mic.mean(axis=1)
    assert len(mic) == 8 * RATE
    vic = read(ART / "west_lane/vic_en.wav")
    street = read(ART / "west_lane.wav")
    dialogue = np.zeros(FRAMES)
    foley = np.zeros((FRAMES, 2))
    # The horn faces the listener first. Inside the cab its reflection falls away.
    radio = sosfilt(butter(3, [335, 3820], "bandpass", fs=RATE, output="sos"), mic)
    radio = .58 * np.tanh(4.5 * radio)
    lay(dialogue, 0, radio, 0, 8)
    for lag, level in [(.053, .19), (.174, .12), (.293, .06)]:
        lay(dialogue, lag, radio, 0, 3.14, level)
    lay(dialogue, 8., vic, 30.85, 2.5)
    # Rain, engine, then one drop hitting empty tin after the truck passes.
    for cue in [(0., 0., 3.65, .76), (3.12, 27.41, 4.86, .8),
                (5.28, 0., 6.45, .88), (10.45, 8.18, 2.25, 1.),
                (11.96, 12.9, 2.8, .85), (37.8, 57.56, 3.93, .65)]:
        lay(foley, cue[0], street, *cue[1:], fade=.24)
    for at, start, seconds in [(12.5, 16., 14.75), (27.25, 33.45, 3.5),
                               (30.75, 40.5, 9.25), (40., 68.75, 9.25)]:
        lay(dialogue, at, vic, start, seconds)
        lay(foley, at, street, start, seconds, fade=.10)
    for name, audio in [("en", dialogue), ("foley", foley)]:
        assert np.max(np.abs(audio)) < 1
        wavfile.write(ART / f"west_lane/truce_{name}.wav", RATE, np.rint(audio * 32767).astype("<i2"))


if __name__ == "__main__":
    render(sys.argv[1])
