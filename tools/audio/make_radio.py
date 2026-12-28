#!/usr/bin/env python3
"""Compose and record the music of the radio stations, and the PLACEHOLDER voice of their hosts.

The songs are original: the notes are written here and every instrument is made from math.
No recordings, samples or existing songs were used. Needs numpy, and ffmpeg for the ogg files.
Run: python3 tools/audio/make_radio.py
"""
import subprocess
import tempfile
import wave
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache
from pathlib import Path

import numpy as np

RATE = 32000
OUT = Path(__file__).resolve().parents[2] / "game/assets/audio/radio"


def seconds(length):
    return np.arange(int(RATE * length)) / RATE


def envelope(t, attack, release):
    return np.clip(t / attack, 0, 1) * np.clip((t[-1] - t) / release, 0, 1)


def pitch(note):
    return 440.0 * 2 ** ((note - 69) / 12)


# Instruments --------------------------------------------------------------------

@lru_cache(None)
def accordion(note, long):
    """Two reeds, a little out of tune with each other."""
    t = seconds(long)
    out = np.zeros_like(t)
    for detune, level in ((1.0, 1.0), (1.006, 0.8), (0.5, 0.25)):
        f = pitch(note) * detune
        for k in range(1, 13):
            if f * k < RATE * 0.42:
                out += level * np.sin(2 * np.pi * f * k * t + k) / k ** 0.85 * (1.0 if k % 2 else 0.7)
    bellows = 1 + 0.06 * np.sin(2 * np.pi * 5.5 * t)
    return out * bellows * envelope(t, 0.018, 0.05) * 0.3


@lru_cache(None)
def organ(note, long):
    t = seconds(long)
    f = pitch(note)
    shake = 0.35 * np.sin(2 * np.pi * 6.3 * t)
    out = sum(level * np.sin(2 * np.pi * f * k * t + shake * k ** 0.5) for k, level in ((1, 1), (2, 0.8), (3, 0.5), (4, 0.4), (6, 0.25), (8, 0.18)))
    return out * envelope(t, 0.006, 0.04) * 0.36


@lru_cache(None)
def lead(note, long):
    """An old synthesizer with a slow vibrato."""
    t = seconds(long)
    f = pitch(note)
    phase = 2 * np.pi * f * t + 0.5 * np.clip((t - 0.15) / 0.2, 0, 1) * np.sin(2 * np.pi * 5.2 * t)
    out = sum(np.sin(k * phase) / k * np.exp(-0.9 * (k - 1) * np.clip(t, 0, 0.5)) for k in range(1, 10) if f * k < RATE * 0.42)
    return out * envelope(t, 0.012, 0.09) * 0.55


@lru_cache(None)
def bass(note, long):
    t = seconds(long)
    f = pitch(note)
    pluck = np.exp(-3.2 * t)
    out = np.sin(2 * np.pi * f * t) + 0.5 * np.sin(4 * np.pi * f * t) * pluck + 0.25 * np.sin(6 * np.pi * f * t) * pluck ** 2
    return np.tanh(1.5 * out) * envelope(t, 0.006, 0.05) * (0.5 + 0.5 * pluck)


@lru_cache(None)
def guitar(note, long):
    """Short chords on the offbeat."""
    t = seconds(long)
    f = pitch(note)
    return sum(np.sin(2 * np.pi * f * k * t) / k * np.exp(-(7 + 3 * k) * t) for k in range(1, 9) if f * k < RATE * 0.42) * envelope(t, 0.003, 0.03)


@lru_cache(None)
def drum(f, decay, bend, noise):
    t = seconds(0.42)
    rng = np.random.default_rng(int(f * 7 + decay))
    body = np.sin(2 * np.pi * (f * t + f * bend * (1 - np.exp(-28 * t)) / 28)) * np.exp(-decay * t)
    return body + noise * rng.standard_normal(len(t)) * np.exp(-70 * t)


def bands(noise, low, high):
    spectrum = np.fft.rfft(noise)
    f = np.fft.rfftfreq(len(noise), 1 / RATE)
    spectrum *= 1 / (1 + (low / np.maximum(f, 1)) ** 4) / (1 + (f / high) ** 4)
    return np.fft.irfft(spectrum, len(noise))


@lru_cache(None)
def scrape(long, teeth, number):
    """One stroke on the güira."""
    t = seconds(long)
    rng = np.random.default_rng(100 + number)
    ticks = 0.35 + 0.65 * np.abs(np.sin(np.pi * teeth * t / long)) ** 3
    return bands(rng.standard_normal(len(t)), 2600, 9000) * ticks * np.sin(np.pi * np.clip(t / long, 0, 1)) ** 0.6


@lru_cache(None)
def bell(f):
    t = seconds(0.3)
    return (np.sign(np.sin(2 * np.pi * f * t)) * 0.5 + np.sign(np.sin(2 * np.pi * f * 1.503 * t)) * 0.4) * np.exp(-17 * t)


@lru_cache(None)
def cymbal():
    t = seconds(1.6)
    return bands(np.random.default_rng(5).standard_normal(len(t)), 4200, 11000) * np.exp(-3.2 * t)


# Songs --------------------------------------------------------------------------

class Song:
    def __init__(self, tempo, bars):
        self.beat = 60.0 / tempo
        self.dry = np.zeros(int(RATE * (bars * 4 * self.beat + 2.5)))
        self.wet = np.zeros_like(self.dry)

    def add(self, at, signal, level, echo=0.0):
        start = int(at * self.beat * RATE)
        part = signal[:len(self.dry) - start]
        self.dry[start:start + len(part)] += part * level
        if echo:
            self.wet[start:start + len(part)] += part * level * echo

    def rhythm(self, bar, busy, rng):
        """The heart of a cumbia: long, short-short on the güira, and the drums that answer."""
        for beat in range(4):
            at = bar * 4 + beat
            self.add(at, scrape(self.beat * 0.46, 9, beat % 2), 0.20)
            self.add(at + 0.5, scrape(self.beat * 0.17, 4, 2), 0.13)
            self.add(at + 0.75, scrape(self.beat * 0.17, 4, 3), 0.16)
            if beat % 2 == 0:
                self.add(at, drum(58, 11, 1.6, 0.1), 0.62)
            self.add(at + 0.5, drum(196, 17, 0.5, 0.1), 0.2, 0.2)
            if beat % 2 == 1:
                self.add(at, drum(150, 14, 0.4, 0.3), 0.26, 0.2)
                self.add(at + 0.75, drum(232, 18, 0.5, 0.05), 0.2, 0.2)
            if busy:
                self.add(at, bell(540 if beat % 2 == 0 else 800), 0.05)

    def fill(self, bar, rng):
        """Timbales that announce the next part."""
        for i, offset in enumerate((2, 2.25, 2.5, 2.75, 3, 3.25, 3.5)):
            self.add(bar * 4 + offset, drum((420, 420, 360, 360, 300, 300, 250)[i], 13, 0.25, 0.35), 0.24, 0.4)
        self.add(bar * 4 + 4, cymbal(), 0.13, 0.2)

    def chords(self, bar, root, notes, comp, level):
        half = self.beat
        for base in (0, 2):
            at = bar * 4 + base
            self.add(at, bass(root, half * 0.95), 0.42)
            self.add(at + 1, bass(root + 7, half * 0.45), 0.36)
            self.add(at + 1.5, bass(root + 12 if base == 0 else root + 10, half * 0.42), 0.34)
        for beat in range(4):
            for note in notes:
                self.add(bar * 4 + beat + 0.5, comp(note, half * 0.36), level, 0.25)

    def tune(self, bar, notes, voice, level, up=0, echo=0.35):
        for at, note, long in notes:
            self.add(bar * 4 + at, voice(note + up, long * self.beat * 0.93), level, echo)

    def finish(self):
        t = seconds(1.3)
        room = np.random.default_rng(9).standard_normal(len(t)) * np.exp(-5.2 * t)
        room = bands(room, 300, 5200)
        size = len(self.wet) + len(room)
        tail = np.fft.irfft(np.fft.rfft(self.wet, size) * np.fft.rfft(room, size), size)[:len(self.dry)]
        out = self.dry + tail * 0.05
        # Like an old tape: warm, and never too loud.
        out = np.tanh(out / np.percentile(np.abs(out), 99.5) * 1.1)
        out *= np.clip((len(out) - np.arange(len(out))) / (RATE * 1.5), 0, 1)
        return out / np.max(np.abs(out)) * 0.85


MINOR = {"i": (0, (12, 15, 19)), "iv": (5, (12, 17, 20)), "v": (7, (11, 14, 19)), "VI": (8, (12, 15, 20)), "VII": (10, (14, 17, 22)), "III": (3, (15, 19, 22))}


def play(tempo, key, verse, chorus, verse_tune, chorus_tune, comp, voice, answer, seed, busy):
    """Intro, verse, chorus, drums alone, verse with an answer, chorus, chorus one more time."""
    rng = np.random.default_rng(seed)
    plan = [("intro", 4), ("verse", 8), ("chorus", 8), ("drums", 4), ("verse2", 8), ("chorus", 8), ("chorus2", 8)]
    song = Song(tempo, sum(bars for _, bars in plan))
    bar = 0
    for part, bars in plan:
        for i in range(bars):
            song.rhythm(bar + i, busy and part.startswith("chorus") or part == "drums", rng)
            line = chorus if part.startswith("chorus") else verse
            step, notes = MINOR[line[i % len(line)]]
            if part != "drums":
                song.chords(bar + i, key - 12 + step - (12 if step > 7 else 0), [key + n for n in notes], comp, 0.085 if part != "intro" else 0.1)
            else:
                song.add((bar + i) * 4, bass(key - 12, song.beat * 0.9), 0.42)
                song.add((bar + i) * 4 + 1.5, bass(key - 5, song.beat * 0.4), 0.36)
        if part in ("verse", "verse2"):
            song.tune(bar, verse_tune, voice, 0.2, key)
            song.tune(bar + 4, [(a, n, l) for a, n, l in verse_tune if a < 12] + [(12, 12, 1.5), (14, 7, 0.5), (14.5, 10, 0.5), (15, 12, 1)], voice, 0.2, key)
            if part == "verse2":
                song.tune(bar, [(a + 2, n, l * 0.6) for a, n, l in verse_tune if a % 4 < 1.5], answer, 0.09, key + 12)
        elif part.startswith("chorus"):
            for start in (0, 4):
                song.tune(bar + start, chorus_tune, voice, 0.21, key)
                if part == "chorus2":
                    # A second voice, a third below in the scale.
                    song.tune(bar + start, [(a, n - (3 if (n % 12) in (3, 5, 8, 10) else 4), l) for a, n, l in chorus_tune], answer, 0.12, key)
        elif part == "intro":
            song.tune(bar + 2, [(0, 12, 0.5), (0.5, 15, 0.5), (1, 19, 1), (2.5, 17, 0.5), (3, 15, 0.5), (3.5, 14, 0.5), (4, 12, 1.5), (6, 7, 0.5), (6.5, 10, 0.5), (7, 11, 0.75)], voice, 0.19, key)
        song.fill(bar + bars - 1, rng)
        bar += bars
    for note in (0, 12, 15, 19, 24):
        song.add(bar * 4, comp(key + note, 1.6), 0.13, 0.5)
    song.add(bar * 4, bass(key - 12, 1.6), 0.5)
    return song.finish()


def tolvanera():
    """Dust devils of the old lake bed. A quick accordion that turns around itself."""
    verse = [(0, 19, .5), (.5, 17, .5), (1, 15, .5), (1.5, 14, .5), (2, 12, 1), (3.5, 12, .5), (4, 14, .5), (4.5, 15, .5), (5, 17, 1), (6.5, 15, .5), (7, 14, .75),
             (8, 17, .5), (8.5, 15, .5), (9, 14, .5), (9.5, 12, .5), (10, 11, 1), (11.5, 7, .5), (12, 14, .5), (12.5, 15, .5), (13, 14, .5), (13.5, 11, .5), (14, 12, 1.5)]
    chorus = [(0, 24, .75), (.75, 22, .25), (1, 24, .5), (1.5, 19, .5), (2.5, 19, .5), (3, 20, .5), (3.5, 22, .5), (4, 22, .75), (4.75, 20, .25), (5, 22, .5), (5.5, 17, .5), (6.5, 17, .5), (7, 19, .5), (7.5, 20, .5),
              (8, 20, .5), (8.5, 19, .5), (9, 17, .5), (9.5, 15, .5), (10, 17, .5), (10.5, 19, 1), (12, 17, .5), (12.5, 15, .5), (13, 14, .5), (13.5, 11, .5), (14, 12, 1.5)]
    return play(98, 57, ("i", "iv", "v", "i"), ("i", "VII", "VI", "v"), verse, chorus, guitar, accordion, organ, 1, True)


def ultima_combi():
    """The last van of the night. An organ tune that waits at every corner."""
    verse = [(.5, 12, .5), (1, 15, .5), (1.5, 19, .5), (2, 19, 1), (3.5, 17, .5), (4, 15, .5), (4.5, 17, .5), (5, 15, .5), (5.5, 12, 1.5),
             (8.5, 12, .5), (9, 17, .5), (9.5, 20, .5), (10, 20, 1), (11.5, 19, .5), (12, 17, .5), (12.5, 15, .5), (13, 14, .5), (13.5, 15, .5), (14, 14, 1)]
    chorus = [(0, 19, .5), (.5, 19, .5), (1, 20, .5), (1.5, 19, 1), (3, 15, .5), (3.5, 17, .5), (4, 19, .5), (4.5, 17, .5), (5, 15, .5), (5.5, 14, 1), (7, 10, .5), (7.5, 14, .5),
              (8, 15, .5), (8.5, 15, .5), (9, 17, .5), (9.5, 15, 1), (11, 12, .5), (11.5, 14, .5), (12, 15, .5), (12.5, 14, .5), (13, 11, .5), (13.5, 14, .5), (14, 12, 1.5)]
    return play(92, 62, ("i", "i", "iv", "v"), ("III", "VII", "VI", "v"), verse, chorus, guitar, organ, accordion, 2, True)


def paso_mojado():
    """Rain on the avenue. Slowed down, as the sonideros like it."""
    verse = [(0, 12, 1.5), (1.5, 14, .5), (2, 15, 1), (3, 19, 1), (4, 17, 1.5), (5.5, 15, .5), (6, 14, 1.5), (8, 15, 1.5), (9.5, 17, .5), (10, 19, 1), (11, 22, 1), (12, 19, 1), (13, 17, .5), (13.5, 15, .5), (14, 14, 1.5)]
    chorus = [(0, 24, 1), (1, 22, .5), (1.5, 24, 1), (3, 19, 1), (4, 20, 1), (5, 19, .5), (5.5, 20, 1), (7, 15, 1), (8, 17, 1), (9, 15, .5), (9.5, 17, 1), (11, 14, 1), (12, 15, .5), (12.5, 14, .5), (13, 11, 1), (14, 12, 1.75)]
    return play(80, 52, ("i", "VI", "VII", "v"), ("i", "VI", "iv", "v"), verse, chorus, organ, lead, accordion, 3, False)


# The host -------------------------------------------------------------------------

VOWELS = {"a": (760, 1300, 2500), "e": (480, 1900, 2550), "i": (310, 2250, 2950), "o": (500, 920, 2450), "u": (340, 800, 2300)}


def babble(length, seed):
    """Words without meaning, in the voice of a man at a microphone. A stand-in until someone records it."""
    rng = np.random.default_rng(seed)
    out = np.zeros(int(RATE * (length + 0.3)))
    at = 0.05
    while at < length - 0.2:
        word = rng.integers(2, 5)
        for syllable in range(word):
            long = rng.uniform(0.1, 0.17) * (1.4 if syllable == word - 2 else 1.0)
            t = seconds(long)
            f0 = (138 if syllable == word - 2 else 116) * rng.uniform(0.93, 1.1) * (1 - 0.12 * t / long)
            phase = 2 * np.pi * np.cumsum(f0) / RATE
            shape = VOWELS["aeiou"[rng.choice(5, p=(0.3, 0.28, 0.12, 0.22, 0.08))]]
            voice = np.zeros_like(t)
            for k in range(1, 28):
                f = 120.0 * k
                level = sum(gain / (1 + ((f - peak) / wide) ** 2) for peak, wide, gain in zip(shape, (90, 130, 190), (1.0, 0.6, 0.3)))
                voice += level * np.sin(k * phase) / k ** 0.25
            signal = voice * envelope(t, 0.02, 0.04)
            if rng.random() < 0.45:
                hiss = bands(rng.standard_normal(int(RATE * 0.05)), 2500, 7000) * 2.2
                start = int(at * RATE)
                out[start:start + len(hiss)] += hiss * np.hanning(len(hiss))
                at += 0.035
            start = int(at * RATE)
            out[start:start + len(signal)] += signal[:len(out) - start]
            at += long * 0.96
        at += rng.uniform(0.04, 0.16)
    out = bands(out, 220, 3600)
    return np.tanh(out / np.max(np.abs(out)) * 2.0) * 0.6


def jingle():
    """The call sign of the station: four notes and a cymbal."""
    song = Song(120, 2)
    for at, note in ((0, 69), (0.5, 72), (1, 76), (1.5, 81)):
        song.add(at, organ(note, 0.5), 0.3, 0.6)
        song.add(at, accordion(note - 12, 0.4), 0.2, 0.6)
    song.add(2, cymbal(), 0.2, 0.3)
    for note in (57, 69, 76, 81, 85):
        song.add(2, organ(note, 1.1), 0.16, 0.6)
    return song.finish()[:int(RATE * 3.2)]


def save(job):
    name, title, artist, make, args = job
    signal = make(*args)
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav") as raw:
        with wave.open(raw.name, "wb") as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes((np.clip(signal, -1, 1) * 32767).astype("<i2").tobytes())
        target = OUT / f"{name}.ogg"
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", raw.name, "-c:a", "libvorbis", "-q:a", "3", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        "-metadata", f"title={title}", "-metadata", f"artist={artist}", "-metadata", "comment=Original, made by tools/audio/make_radio.py", str(target)], check=True)
    return f"{name}: {len(signal) / RATE:.1f} s, {target.stat().st_size / 1024:.0f} KB, level {np.sqrt(np.mean(signal ** 2)):.3f}"


JOBS = [
    ("tolvanera", "Tolvanera", "Los Bafles del Bordo", tolvanera, ()),
    ("ultima_combi", "Cumbia de la Última Combi", "Grupo Paradero", ultima_combi, ()),
    ("paso_mojado", "Paso Mojado", "Las Hijas del Lago", paso_mojado, ()),
    ("jingle", "La Polvareda 57", "", jingle, ()),
    ("placeholder_host_1", "Placeholder voice", "", babble, (4.2, 11)),
    ("placeholder_host_2", "Placeholder voice", "", babble, (5.0, 12)),
    ("placeholder_host_3", "Placeholder voice", "", babble, (3.4, 13)),
]

if __name__ == "__main__":
    with ProcessPoolExecutor(4) as pool:
        for text in pool.map(save, JOBS):
            print(text)
