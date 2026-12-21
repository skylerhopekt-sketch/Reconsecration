"""Synthesize litter contacts, a broom stroke and the Warden's Survey Bell.

From the project root run python3 Source/Audio/motion.py with NumPy and SciPy.
Writes mono PCM16 WAVs to ../../audio/ relative to this script. The tin,
paper and brush files use 32 kHz, survey uses 24 kHz. Each seed is repeatable.
"""
from pathlib import Path
import wave

import numpy as np
from scipy import signal


RATE = 32000
OUT = Path(__file__).resolve().parents[2] / "audio"


def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def band(x, lo, hi):
    sos = signal.butter(3, [lo, hi], "bandpass", fs=RATE, output="sos")
    return signal.sosfilt(sos, x)


def noise(rng, t, lo, hi):
    x = band(rng.normal(size=len(t)), lo, hi)
    return x / np.std(x)


def rise(t, length):
    return np.sin(np.clip(t / length, 0, 1) * np.pi / 2) ** 2


def hit(t, attack, decay):
    return rise(t, attack) * np.exp(-np.maximum(t, 0) / decay)


def tin(rng, variant):
    # The rim rocks on a flagstone. Dented walls lose the high modes first.
    t = time(.44)
    x = .15 * noise(rng, t, 250, 1650) * hit(t, .008, .081)
    strikes = [0, .082, .136, .174, .201] if variant == 1 else [0, .051, .093, .123]
    pitch = .93 if variant == 1 else 1.09
    for i, onset in enumerate(strikes):
        a = t - onset
        layer = .53 * noise(rng, t, 160, 880) * hit(a, .002, .015)
        layer += .35 * noise(rng, t, 1200, 4300) * hit(a, .001, .009)
        for freq, amp, decay in [(326, .65, .026), (644, .42, .031),
                                 (915, .36, .045), (1470, .29, .033),
                                 (2068, .2, .026), (3181, .13, .014)]:
            f = freq * pitch * rng.uniform(.99, 1.01)
            mode = np.sin(2 * np.pi * f * a + rng.uniform(0, 2 * np.pi))
            layer += amp * rng.uniform(.6, 1.2) * mode * hit(a, .0018, decay)
        x += layer * .66**i
    return x


def paper(rng, variant):
    t = time(.39)
    x = .2 * noise(rng, t, 290, 1140) * hit(t, .023, .095)
    # Creases opening in clusters while a sheet slides.
    folds = [0, .071, .12, .193] if variant == 1 else [0, .036, .134]
    for i, start in enumerate(folds):
        a = t - start
        fold = .4 * noise(rng, t, 730, 1920) * hit(a, .011, .031)
        for _ in range(7):
            tick = hit(a - rng.uniform(0, .031), .002, rng.uniform(.003, .012))
            fold += .27 * noise(rng, t, rng.uniform(1250, 3300), 5490) * tick
        x += fold * .82**i
    return x


def brush(rng):
    t = time(.45)
    # Bristles gather under load, drag over uneven stone, then flex free.
    pressure = rise(t, .09) * rise(.39 - t, .21)
    grain = .85 + .15 * noise(rng, t, 8, 41)
    x = .36 * noise(rng, t, 105, 410) + .57 * noise(rng, t, 460, 1650)
    x += .25 * noise(rng, t, 2100, 4300) * rise(t, .2)
    for start in rng.uniform(.01, .32, 55):
        x += .14 * noise(rng, t, 970, 3200) * hit(t - start, .003, .013)
    return pressure * grain * x


def nave():
    rng = np.random.default_rng(819)
    t = time(.41)
    ir = np.zeros_like(t)
    for delay, gain in [(.025, .15), (.041, -.105), (.054, .088), (.069, .07)]:
        ir[round(delay * RATE)] += gain
    ir += .0035 * noise(rng, t, 150, 3800) * hit(t - .04, .038, .083)
    return band(ir, 85, 3900)


def survey(room):
    rng = np.random.default_rng(387)
    t = time(2.16)
    # The clapper taps once. Two closely spaced modes in the brass rim
    # beat four times a second above the steady fundamental.
    dry = .36 * noise(rng, t, 280, 1350) * hit(t, .0018, .022)
    dry += .23 * noise(rng, t, 1500, 4900) * hit(t, .001, .009)
    for hz, gain, decay in [
        (163.9, .53, .77), (329.6, .89, .66), (392.6, .54, .61),
        (396.6, .49, .59), (492.2, .22, .33), (659.4, .59, .49),
        (867.1, .35, .27), (1009.3, .19, .28), (1332.5, .21, .15),
        (1716, .15, .12), (2090, .14, .085), (2908, .11, .042),
    ]:
        phase = 0 if hz in (392.6, 396.6) else rng.uniform(0, 2 * np.pi)
        dry += gain * np.sin(2 * np.pi * hz * t + phase) * hit(t, .006, decay)
    wet = signal.fftconvolve(dry, room)[:len(t)]
    x = signal.resample_poly(dry + 1.45 * wet, 3, 4)
    x *= rise(np.arange(len(x))[::-1] / 24000, .37)
    return x * (10**(-8 / 20) / np.max(np.abs(x)))


def write_cue(name, x, rate):
    with wave.open(str(OUT / (name + ".wav")), "wb") as out:
        out.setparams((1, 2, rate, 0, "NONE", "NONE"))
        out.writeframes(np.rint(32767 * x).astype("<i2").tobytes())


def main():
    OUT.mkdir(exist_ok=True)
    room = nave()
    for index, name in enumerate(("tin1", "tin2", "paper1", "paper2", "brush")):
        rng = np.random.default_rng(2700 + index)
        if name == "brush":
            dry = brush(rng)
        else:
            synth = tin if name.startswith("tin") else paper
            dry = synth(rng, int(name[-1]))
        dry *= rise(time(len(dry) / RATE)[::-1], .04)
        x = signal.fftconvolve(dry, room)
        x[:len(dry)] += dry
        x = band(x, 85, 5600)
        x = np.tanh(x / (4 * np.std(x)))
        x *= rise(time(len(x) / RATE)[::-1], .055)
        target = -29 if name == "brush" else -31
        x *= min(10**(target / 20) / np.std(x), .19 / np.max(np.abs(x)))
        write_cue(name, x, RATE)
    write_cue("survey", survey(room), 24000)


if __name__ == "__main__":
    main()
