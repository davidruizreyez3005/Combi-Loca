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


def engine():
    """One second of a clattering four-cylinder idle. All partials fit the loop."""
    t = seconds(1.0)
    tone = sum(np.sin(2 * np.pi * 40 * k * t + k * k) / k for k in range(1, 14))
    lope = 1 + 0.25 * np.sin(2 * np.pi * 10 * t) + 0.12 * np.sin(2 * np.pi * 20 * t)
    rattle = looped_noise(1.0, 700, 3500) * (0.5 + 0.5 * np.sin(2 * np.pi * 40 * t)) ** 4
    return np.tanh(tone * lope * 1.2) + 0.25 * rattle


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


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    save("engine_loop", engine())
    save("skid_loop", skid())
    save("horn", horn(), 0.6)
    save("thump", thump())
