#!/usr/bin/env python3
"""Synthesize the PLACEHOLDER sound effects in game/assets/audio.

Every sound is made from math only, so it is original. Needs numpy.
Run: python3 tools/audio/make_placeholders.py
"""
import wave
from pathlib import Path

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parents[2] / "game/assets/audio"
RNG = np.random.default_rng(57000)


def seconds(length):
    return np.arange(int(RATE * length)) / RATE


def save(name, signal, peak=0.8):
    signal = signal / np.max(np.abs(signal)) * peak
    with wave.open(str(OUT / f"placeholder_{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((signal * 32767).astype("<i2").tobytes())


def looped_noise(length, low, high):
    """Band-limited noise that repeats without a click."""
    count = int(RATE * length)
    spectrum = np.zeros(count // 2 + 1, complex)
    freqs = np.fft.rfftfreq(count, 1 / RATE)
    band = (freqs > low) & (freqs < high)
    spectrum[band] = np.exp(2j * np.pi * RNG.random(band.sum()))
    noise = np.fft.irfft(spectrum, count)
    return noise / np.max(np.abs(noise))


def engine(rate, load, seed):
    """One second of an old air-cooled four-cylinder engine, at "rate" explosions a second.

    Every stroke is a pressure pulse with its own strength. The pulses go through the exhaust
    pipe, which rings at its own notes whatever the speed is. That is why there is one recording
    for each speed: playing one recording faster would also move the ringing, like a toy.
    """
    rng = np.random.default_rng(seed)
    count = RATE
    train = np.zeros(count)
    cylinders = (1.0, 0.72, 0.9, 0.6)
    cycles = rate // 4 * 4
    for i in range(cycles):
        at = int((i + rng.normal(0, 0.012)) * count / cycles) % count
        strength = cylinders[i % 4] * rng.normal(1, 0.10 if load else 0.16)
        width = int(RATE * (0.0016 if load else 0.0026))
        pulse = np.hanning(width * 2) * strength
        np.add.at(train, (at + np.arange(len(pulse))) % count, pulse)
        # The valve closes and sucks a bit back.
        np.add.at(train, (at + width * 2 + np.arange(len(pulse))) % count, -0.55 * pulse)
    f = np.fft.rfftfreq(count, 1 / RATE)
    pipe = 0.25 + sum(level / (1 + ((f - peak) / wide) ** 2) for peak, wide, level in
                      ((92, 34, 2.2), (184, 45, 1.7), (345, 80, 1.3 if load else 0.7), (690, 150, 1.0 if load else 0.35), (1250, 300, 0.75 if load else 0.18), (2300, 700, 0.5 if load else 0.08)))
    sound = np.fft.irfft(np.fft.rfft(train) * pipe * (f > 28), count)
    sound /= np.max(np.abs(sound))
    # Air, belts and valves.
    beat = np.abs(np.fft.irfft(np.fft.rfft(np.abs(train)) / (1 + (f / 60) ** 2), count))
    air = looped_noise(1.0, 700, 6500) * (0.35 + beat / np.max(beat))
    clatter = looped_noise(1.0, 2800, 5200) * (np.abs(np.sin(np.pi * cycles / 2 * np.arange(count) / count)) ** 14)
    return np.tanh((2.6 if load else 1.5) * sound) + air * (0.20 if load else 0.07) + clatter * (0.06 if load else 0.12)


def starve():
    """The engine almost dies: it coughs four times and catches again."""
    t = seconds(0.75)
    out = np.zeros_like(t)
    for start, tone, level in ((0.02, 70, 1.0), (0.17, 58, 0.8), (0.36, 50, 0.9), (0.50, 62, 0.8), (0.58, 74, 0.9), (0.65, 88, 1.0)):
        k = t - start
        hit = np.where(k > 0, np.exp(-26 * np.maximum(k, 0)), 0)
        out += level * hit * (np.sin(2 * np.pi * tone * k) + 0.6 * np.sin(2 * np.pi * tone * 2.7 * k) + 0.45 * RNG.standard_normal(len(t)) * np.exp(-30 * np.maximum(k, 0)))
    return fade(np.tanh(1.8 * out))


def gear():
    """The lever goes in: a click, a clunk, and a bit of grinding."""
    t = seconds(0.24)
    k = np.maximum(t - 0.07, 0)
    grind = bandpass(RNG.standard_normal(len(t)), 900, 3600) * (np.sin(2 * np.pi * 74 * t) > 0) * np.clip(1 - np.abs(t - 0.045) / 0.045, 0, 1)
    clunk = np.where(t > 0.07, np.sin(2 * np.pi * 105 * k) * np.exp(-32 * k) + 0.6 * np.sin(2 * np.pi * 430 * k) * np.exp(-55 * k) + 0.25 * np.sin(2 * np.pi * 1270 * k) * np.exp(-75 * k), 0)
    return fade(clunk + 0.35 * grind, 0.002)


def pop():
    """Unburned gas goes off in the exhaust pipe, twice."""
    t = seconds(0.4)
    out = np.zeros_like(t)
    for start, level in ((0.0, 1.0), (0.13, 0.65)):
        k = np.maximum(t - start, 0)
        out += (t >= start) * level * (np.sin(2 * np.pi * 88 * k) * np.exp(-20 * k) + bandpass(RNG.standard_normal(len(t)), 250, 3500) * np.exp(-38 * k))
    return fade(np.tanh(2 * out), 0.001)


def smash():
    """Wood, plastic and tin fly away and come down somewhere."""
    t = seconds(0.7)
    out = bandpass(RNG.standard_normal(len(t)), 300, 6000) * np.exp(-24 * t) * 1.4
    for start, tone, level in ((0, 380, 1.0), (0.02, 910, 0.6), (0.21, 520, 0.5), (0.33, 760, 0.35), (0.44, 640, 0.25)):
        k = np.maximum(t - start, 0)
        out += (t >= start) * level * sum(np.sin(2 * np.pi * tone * m * k) / m for m in (1, 1.51, 2.37)) * np.exp(-30 * k)
    return fade(np.tanh(out), 0.001)


def bang():
    """Sheet metal against sheet metal. Loud, but nobody gets hurt."""
    t = seconds(0.6)
    body = np.sin(2 * np.pi * (120 * t - 110 * t * t)) * np.exp(-13 * t) * 1.3
    tin = sum(np.sin(2 * np.pi * f * t + p) * np.exp(-d * t) for f, p, d in ((310, 0, 15), (523, 1, 18), (871, 2, 21), (1390, 0.5, 26), (2210, 1.5, 32))) * 0.35
    crunch = bandpass(RNG.standard_normal(len(t)), 500, 5500) * (np.exp(-26 * t) + 0.35 * np.exp(-90 * np.abs(t - 0.11)))
    return fade(np.tanh(1.7 * (body + tin + crunch)), 0.001)


def drop():
    """El Sonido starts: a sweep up, then a very fat bass."""
    t = seconds(1.3)
    rise = np.clip(t / 0.3, 0, 1) * (t < 0.3) * bandpass(RNG.standard_normal(len(t)), 600, 7000)
    k = np.maximum(t - 0.3, 0)
    f = 48 + 90 * np.exp(-11 * k)
    boom = (t >= 0.3) * np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-3.0 * k)
    # Overtones, or a phone plays nothing at all.
    return fade(np.tanh(3.2 * boom) + 0.35 * rise, 0.002, 0.15)


def bandpass(noise, low, high):
    spectrum = np.fft.rfft(noise)
    f = np.fft.rfftfreq(len(noise), 1 / RATE)
    spectrum[(f < low) | (f > high)] = 0
    out = np.fft.irfft(spectrum, len(noise))
    return out / np.max(np.abs(out))


def skid():
    t = seconds(1.0)
    squeal = sum(np.sin(2 * np.pi * f * t + 2.5 * np.sin(2 * np.pi * 9 * t)) for f in (820, 1130, 1490))
    return squeal * 0.3 + looped_noise(1.0, 500, 2600)


def horn():
    """A cheerful two-note horn."""
    t = seconds(0.85)
    out = np.zeros_like(t)
    for start, end, notes in ((0.0, 0.2, (392, 494)), (0.27, 0.85, (523, 659))):
        gate = np.clip((t - start) / 0.01, 0, 1) * np.clip((end - t) / 0.05, 0, 1)
        voice = sum(np.tanh(3 * np.sin(2 * np.pi * n * t)) for n in notes)
        out += gate * voice
    return out


def thump():
    t = seconds(0.35)
    body = np.sin(2 * np.pi * (90 * t - 60 * t * t)) * np.exp(-14 * t)
    return body + 0.5 * RNG.standard_normal(len(t)) * np.exp(-45 * t)


def fade(signal, start=0.005, end=0.05):
    t = np.arange(len(signal)) / RATE
    return signal * np.clip(t / start, 0, 1) * np.clip((t[-1] - t) / end, 0, 1)


def loop_at(out, start, signal):
    """Add a sound to a loop. What does not fit continues at the beginning."""
    np.add.at(out, (int(start * RATE) + np.arange(len(signal))) % len(out), signal)


def city():
    """Far traffic: a low rumble that comes and goes, with a few distant horns."""
    length = 9.0
    t = seconds(length)
    out = looped_noise(length, 40, 320) * (1 + 0.35 * np.sin(2 * np.pi * t / length)) + 0.16 * looped_noise(length, 320, 1500)
    for start, notes, long in ((1.6, (420, 530), 0.22), (5.1, (350, 440), 0.4), (5.7, (350, 440), 0.16)):
        h = seconds(long)
        loop_at(out, start, 0.05 * fade(sum(np.tanh(2 * np.sin(2 * np.pi * n * h)) for n in notes), 0.03, 0.08))
    return out


def birds():
    """Sparrows and a grackle in the trees of a camellón."""
    length = 7.0
    out = np.zeros(int(RATE * length))
    for start in np.sort(RNG.random(26)) * length:
        for k in range(RNG.integers(1, 5)):
            t = seconds(RNG.uniform(0.05, 0.1))
            f = RNG.uniform(3000, 4700)
            chirp = np.sin(2 * np.pi * (f * t + RNG.uniform(-9000, 9000) * t * t))
            loop_at(out, start + k * 0.12, chirp * np.sin(np.pi * t / t[-1]) ** 2 * RNG.uniform(0.2, 0.8))
    t = seconds(0.7)
    loop_at(out, 3.3, 0.7 * np.sin(2 * np.pi * (1700 * t + 1500 * t * t)) * np.sin(np.pi * t / t[-1]))
    return out


def dog():
    out = np.zeros(int(RATE * 1.5))
    for start, pitch in ((0.0, 1.0), (0.32, 1.06), (0.92, 0.95)):
        t = seconds(0.2)
        f = pitch * (430 + 260 * np.sin(np.pi * t / 0.2))
        phase = 2 * np.pi * np.cumsum(f) / RATE
        bark = sum(np.sin(k * phase) / k ** 0.8 for k in range(1, 7)) + 0.9 * RNG.standard_normal(len(t))
        loop_at(out, start, np.convolve(fade(bark * np.exp(-9 * t), 0.012, 0.06), np.ones(4) / 4, "same"))
    return out


def camotes():
    """The steam whistle of a sweet potato cart: it climbs, holds, and dies as the steam ends."""
    t = seconds(3.2)
    f = 1500 + 520 * np.clip(t / 0.35, 0, 1) - 700 * np.clip((t - 2.0) / 1.2, 0, 1) ** 1.6 + 9 * np.sin(2 * np.pi * 7 * t)
    phase = 2 * np.pi * np.cumsum(f) / RATE
    steam = looped_noise(3.2, 1800, 7000)
    return fade(np.sin(phase) + 0.35 * np.sin(2 * phase) + 0.6 * steam, 0.18, 1.1)


def ringing(partials, length):
    t = seconds(length)
    return fade(sum(level * np.sin(2 * np.pi * f * t) * np.exp(-decay * t) for f, level, decay in partials), 0.002, 0.1)


def paletas():
    """The row of little bells on an ice cream cart."""
    out = np.zeros(int(RATE * 1.9))
    for i, start in enumerate((0.0, 0.16, 0.31, 0.5, 0.85, 1.0, 1.16)):
        f = (2350, 2620, 2480)[i % 3]
        loop_at(out, start, ringing(((f, 1, 9), (f * 2.41, 0.5, 14), (f * 3.9, 0.25, 22)), 0.7))
    return out


def church():
    """Two strokes of a big bell."""
    out = np.zeros(int(RATE * 5.0))
    for start, level in ((0.0, 1.0), (1.7, 0.8)):
        loop_at(out, start, level * ringing(((130, 0.7, 0.9), (262, 1.0, 1.2), (312, 0.7, 1.7), (394, 0.4, 2.2), (525, 0.6, 2.6), (790, 0.3, 4.0), (1180, 0.15, 7.0)), 3.2))
    return out


def click():
    t = seconds(0.07)
    return np.sin(2 * np.pi * (900 * t - 3000 * t * t)) * np.exp(-55 * t) + 0.3 * RNG.standard_normal(len(t)) * np.exp(-300 * t)


def cash():
    """Coins on the dashboard and a little bell."""
    out = np.zeros(int(RATE * 0.9))
    for start, f, level in ((0.0, 2100, 0.6), (0.07, 2650, 0.7), (0.16, 1760, 1.0), (0.24, 2217, 1.0)):
        loop_at(out, start, level * ringing(((f, 1, 10), (f * 1.51, 0.5, 14), (f * 2.76, 0.3, 24)), 0.6))
    return out


def door():
    """The sliding door: it rolls, and slams."""
    t = seconds(0.32)
    roll = looped_noise(0.32, 300, 1700) * (0.3 + 0.7 * t / 0.32) * (1 + 0.5 * np.sin(2 * np.pi * 34 * t))
    slam = seconds(0.3)
    hit = np.sin(2 * np.pi * (120 * slam - 90 * slam * slam)) * np.exp(-17 * slam) + 0.6 * RNG.standard_normal(len(slam)) * np.exp(-40 * slam)
    return np.concatenate([0.4 * roll, hit])


def trick():
    out = np.zeros(int(RATE * 0.3))
    for start, f in ((0.0, 880), (0.06, 1318)):
        loop_at(out, start, ringing(((f, 1, 16), (f * 2, 0.4, 22), (f * 3, 0.2, 30)), 0.22))
    return out


def lost():
    """Coins that roll away, and a sad slide."""
    t = seconds(0.55)
    slide = np.sin(2 * np.pi * np.cumsum(520 - 560 * t) / RATE) * envelope_down(t, 5)
    out = 0.8 * slide
    for start, f in ((0.05, 2400), (0.17, 2100), (0.27, 1900), (0.35, 1700)):
        loop_at(out, start, 0.3 * ringing(((f, 1, 25), (f * 2.7, 0.4, 35)), 0.15))
    return out


def envelope_down(t, rate):
    return np.clip(t / 0.01, 0, 1) * np.exp(-rate * t)


def tick():
    t = seconds(0.09)
    return (np.sin(2 * np.pi * 1250 * t) + 0.5 * np.sin(2 * np.pi * 2500 * t)) * np.exp(-60 * t)


def late():
    """Two low notes of a tired horn."""
    out = np.zeros(int(RATE * 1.1))
    for start, f, long in ((0.0, 233, 0.32), (0.38, 175, 0.65)):
        t = seconds(long)
        wah = 1 + 0.25 * np.sin(2 * np.pi * 6 * t)
        tone = sum(np.sin(2 * np.pi * f * k * (1 - 0.03 * t / long) * t) / k for k in range(1, 9))
        loop_at(out, start, fade(tone * wah, 0.02, 0.12))
    return out


def pedals():
    """One second of a tricycle: the chain over the sprocket, and a dry bearing twice a turn."""
    out = np.zeros(RATE)
    for i in range(20):
        t = seconds(0.03)
        tick_ = (np.sin(2 * np.pi * (2900 + 260 * (i % 3)) * t) + 0.7 * RNG.standard_normal(len(t))) * np.exp(-190 * t)
        loop_at(out, i / 20, (0.5 + 0.25 * (i % 2)) * tick_)
    for start in (0.0, 0.5):
        t = seconds(0.22)
        squeak = np.sin(2 * np.pi * np.cumsum(760 + 240 * np.sin(np.pi * t / 0.22)) / RATE) * np.sin(np.pi * t / 0.22) ** 2
        loop_at(out, start, 0.16 * squeak)
    return out


def bell():
    """The bell of a bicycle: ring, ring."""
    out = np.zeros(int(RATE * 0.75))
    for start in (0.0, 0.05, 0.1, 0.27, 0.32, 0.37):
        loop_at(out, start, ringing(((2350, 1, 9), (2411, 0.8, 9), (5120, 0.4, 16), (7300, 0.15, 25)), 0.36))
    return out


def fanfare():
    """A new star of respeto: three notes and a splash."""
    out = np.zeros(int(RATE * 1.0))
    for start, f, long in ((0.0, 523, 0.13), (0.13, 659, 0.13), (0.26, 784, 0.6)):
        t = seconds(long)
        tone = sum(np.sin(2 * np.pi * f * k * t) / k ** 1.2 for k in range(1, 8)) + 0.5 * sum(np.sin(2 * np.pi * f * 0.75 * k * t) / k ** 1.3 for k in range(1, 7))
        loop_at(out, start, fade(tone, 0.008, 0.06))
    t = seconds(0.6)
    loop_at(out, 0.26, 0.5 * looped_noise(0.6, 4000, 9500) * np.exp(-7 * t))
    return out


def rain():
    """Rain on the street and on tin roofs: a hiss, and many small drops close by."""
    length = 4.0
    out = 0.5 * looped_noise(length, 900, 9000) + 0.35 * looped_noise(length, 200, 900)
    for start in RNG.random(420) * length:
        t = seconds(0.02)
        tone = np.sin(2 * np.pi * RNG.uniform(1800, 6500) * t) * np.exp(-RNG.uniform(180, 420) * t)
        loop_at(out, start, RNG.uniform(0.05, 0.32) * tone)
    return out


def wade():
    """Wheels that push through deep water: a deep swash with bubbles."""
    length = 2.0
    t = seconds(length)
    out = looped_noise(length, 150, 1100) * (1 + 0.4 * np.sin(2 * np.pi * 3 * t)) + 0.4 * looped_noise(length, 1100, 5000) * (1 + 0.5 * np.sin(2 * np.pi * 4 * t + 1))
    for start in RNG.random(34) * length:
        h = seconds(0.06)
        loop_at(out, start, 0.3 * np.sin(2 * np.pi * (RNG.uniform(260, 700) * h + 2600 * h * h)) * np.sin(np.pi * h / h[-1]))
    return out


def splash():
    """A wave to both sides, and what falls back."""
    t = seconds(0.95)
    out = looped_noise(0.95, 300, 7500) * (1 - np.exp(-60 * t)) * np.exp(-4.6 * t)
    out += 0.8 * np.sin(2 * np.pi * (150 * t - 70 * t * t)) * np.exp(-13 * t)
    for start in 0.25 + RNG.random(26) * 0.55:
        h = seconds(0.03)
        loop_at(out, start, 0.14 * np.sin(2 * np.pi * RNG.uniform(900, 3200) * h) * np.exp(-130 * h))
    return fade(out, 0.004, 0.15)


def thunder():
    """Far away: a crack without edges, and a long roll."""
    length = 4.2
    t = seconds(length)
    roll = np.interp(t, (0, 0.12, 0.5, 0.9, 1.4, 2.0, 2.7, 4.2), (0, 1, 0.45, 0.8, 0.35, 0.5, 0.2, 0))
    return (looped_noise(length, 28, 150) + 0.35 * looped_noise(length, 150, 520)) * roll


def plane():
    """A jet that lands: a wide roar, a thin whistle of the engines, and a slow wobble in the air."""
    length = 5.0
    t = seconds(length)
    wobble = 1 + 0.22 * np.sin(2 * np.pi * 0.6 * t) + 0.12 * np.sin(2 * np.pi * 1.4 * t + 2)
    out = looped_noise(length, 60, 420) * wobble + 0.55 * looped_noise(length, 420, 2600) * (2 - wobble)
    for f, loud in ((1240, 0.05), (1246, 0.05), (2480, 0.025)):
        out += loud * np.sin(2 * np.pi * f * t)
    return out


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, rate in (("low", 40), ("mid", 88), ("high", 168)):
        save(f"engine_{name}_loop", engine(rate, False, rate))
        save(f"engine_{name}_load_loop", engine(rate, True, rate + 1))
    save("starve", starve())
    save("gear", gear())
    save("pop", pop())
    save("smash", smash())
    save("bang", bang())
    save("drop", drop(), 0.9)
    save("skid_loop", skid())
    save("horn", horn(), 0.6)
    save("thump", thump())
    save("city_loop", city())
    save("birds_loop", birds())
    save("dog", dog())
    save("camotes", camotes())
    save("paletas", paletas())
    save("church", church())
    save("click", click())
    save("cash", cash(), 0.7)
    save("door", door(), 0.7)
    save("trick", trick(), 0.6)
    save("lost", lost(), 0.6)
    save("tick", tick(), 0.5)
    save("late", late(), 0.6)
    # Later sounds go last, so the random numbers of the others stay the same.
    save("pedals_loop", pedals(), 0.5)
    save("bell", bell(), 0.6)
    save("fanfare", fanfare(), 0.6)
    save("rain_loop", rain(), 0.6)
    save("wade_loop", wade(), 0.6)
    save("splash", splash(), 0.7)
    save("thunder", thunder(), 0.8)
    save("plane_loop", plane(), 0.7)
