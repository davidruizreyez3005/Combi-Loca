#!/usr/bin/env python3
"""Synthesize the PLACEHOLDER sound effects in game/assets/audio.

Every sound, the short cumbia too, is made from math only, so it is original. Needs numpy.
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


def pulses(rate, tones, noise, wobble):
    """One second of engine: a small explosion per stroke, each cylinder a bit different."""
    count = RATE
    out = np.zeros(count)
    step = count // rate
    t = np.arange(step * 3) / RATE
    burst = looped_noise(1.0, 500, 5000)[:len(t)]
    for i in range(rate):
        strength = 1 + wobble * (0.0, 0.7, -0.4, 0.3)[i % 4]
        hit = sum(level * np.sin(2 * np.pi * f * t) * np.exp(-decay * t) for f, level, decay in tones)
        hit = (hit + noise * burst * np.exp(-90 * t)) * strength
        where = (i * count // rate + np.arange(len(t))) % count
        out[where] += hit
    return out


def engine():
    """An old four-cylinder engine at rest."""
    return np.tanh(1.4 * pulses(32, ((62, 1.0, 26), (124, 0.7, 34), (248, 0.3, 50)), 0.25, 0.35))


def engine_load():
    """The same engine working hard: brighter and rougher."""
    return np.tanh(2.6 * pulses(32, ((62, 0.8, 22), (124, 0.9, 26), (248, 0.6, 34), (496, 0.35, 50), (870, 0.2, 70)), 0.6, 0.2))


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


def cumbia():
    """An original cumbia of four bars for the walls of speakers. It is not based on any song."""
    beat = 60 / 94
    out = np.zeros(int(RATE * beat * 16))
    note = lambda n: 440 * 2 ** ((n - 69) / 12)

    def scrape(long, level):
        t = seconds(long)
        return level * RNG.standard_normal(len(t)) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 85 * t))) * np.sin(np.pi * t / t[-1])

    def drum(f, level, decay):
        t = seconds(0.3)
        return level * np.sin(2 * np.pi * (f * t + f * 0.12 * np.exp(-30 * t))) * np.exp(-decay * t)

    def keys(n, long, level, bright):
        t = seconds(long)
        tone = sum(np.sin(2 * np.pi * note(n) * k * t) / k ** bright for k in range(1, 7))
        return level * fade(tone, 0.008, 0.05)

    chords = ((45, (57, 60, 64)), (50, (57, 62, 65)), (43, (55, 59, 62)), (45, (57, 60, 64)))
    tune = ((0, 76, .5), (.5, 74, .5), (1, 72, .5), (2, 69, .5), (2.5, 72, .5), (3, 76, 1), (4, 77, .75), (5, 74, .5), (5.5, 69, .5), (6.5, 74, .5), (7, 77, .5),
            (8, 79, .5), (8.5, 77, .5), (9, 74, .5), (9.5, 71, .5), (10.5, 74, 1), (12, 72, .5), (12.5, 71, .5), (13, 69, 1), (14.5, 64, .5), (15, 69, .75))
    for bar, (root, chord) in enumerate(chords):
        for half in (0, 2):
            at = bar * 4 + half
            loop_at(out, at * beat, keys(root, beat * 0.9, 0.55, 1.6))
            loop_at(out, (at + 1) * beat, keys(root + 7, beat * 0.45, 0.45, 1.6))
            loop_at(out, (at + 1.5) * beat, keys(root + 12, beat * 0.4, 0.45, 1.6))
            loop_at(out, at * beat, drum(70, 0.6, 16))
            loop_at(out, (at + 1) * beat, drum(210, 0.3, 22))
            loop_at(out, (at + 1.5) * beat, drum(280, 0.3, 24))
        for k in range(4):
            loop_at(out, (bar * 4 + k) * beat, scrape(beat * 0.42, 0.13))
            for off in (0.5, 0.75):
                loop_at(out, (bar * 4 + k + off) * beat, scrape(beat * 0.16, 0.1))
            for n in chord:
                loop_at(out, (bar * 4 + k + 0.5) * beat, keys(n, beat * 0.28, 0.09, 0.9))
    for start, n, long in tune:
        loop_at(out, start * beat, keys(n, long * beat * 0.92, 0.17, 0.7))
    return np.tanh(1.3 * out)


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


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    save("engine_loop", engine())
    save("engine_load_loop", engine_load())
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
    save("cumbia_loop", cumbia())
    save("cash", cash(), 0.7)
    save("door", door(), 0.7)
    save("trick", trick(), 0.6)
    save("lost", lost(), 0.6)
    save("tick", tick(), 0.5)
    save("late", late(), 0.6)
