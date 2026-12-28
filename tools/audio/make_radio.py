#!/usr/bin/env python3
"""Play and mix the music of La Polvareda 57, the cumbia station. The others are in make_stations.py.

The songs are original: the notes are written here. The instruments are the samples of the
FluidR3 GM sound font by Frank Wen (MIT license), played by FluidSynth. No existing songs were
used. The shouts over the music come from make_voices.py, so run that one first.

Needs numpy, ffmpeg, fluidsynth and the sound font (Debian: fluidsynth, fluid-soundfont-gm).
Run: python3 tools/audio/make_radio.py
"""
import struct
import re
import subprocess
import sys
import tempfile
import wave
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

RATE = 44100
FONT = "/usr/share/sounds/sf2/FluidR3_GM.sf2"
OUT = Path(__file__).resolve().parents[2] / "game/assets/audio/radio"
SHOUTS = Path(__file__).resolve().parent / "shouts"

# Instruments of the sound font: program, volume, highs for a phone speaker (dB), place, echo.
ACCORDION = (21, 1.0, 3.0, 0.12, 0.30)
ORGAN = (16, 0.8, 4.0, -0.12, 0.34)
SYNTH = (81, 0.62, 1.0, 0.0, 0.45)
GUITAR = (27, 0.8, 4.0, -0.45, 0.10)
PIANO = (0, 0.7, 3.0, -0.40, 0.10)
BRASS = (61, 0.62, 2.0, 0.38, 0.20)
BASS = (33, 1.15, 5.0, 0.0, 0.0)

KICK, RIM, CLAP, HAT = 36, 37, 39, 42
CRASH, COWBELL = 49, 56
CONGA_MUTE, CONGA_OPEN, CONGA_LOW = 62, 63, 64
TIMBAL_HIGH, TIMBAL_LOW, MARACA = 65, 66, 70
GUIRO_SHORT, GUIRO_LONG = 73, 74

MINOR = {"i": (0, (12, 15, 19)), "iv": (5, (12, 17, 20)), "v": (7, (11, 14, 19)), "VI": (8, (12, 15, 20)), "VII": (10, (14, 17, 22)), "III": (3, (15, 19, 22))}


# Playing ------------------------------------------------------------------------

def number(value):
    """A number the way MIDI files write it."""
    out = [value & 127]
    while value := value >> 7:
        out.insert(0, value & 127 | 128)
    return bytes(out)


class Part:
    """One musician. Nobody plays exactly on the grid, or every note equally loud."""

    def __init__(self, tempo, seed, loose=0.007, drums=False):
        self.tempo, self.drums = tempo, drums
        self.rng = np.random.default_rng(seed)
        self.loose = loose * tempo / 60.0
        self.events = []

    def note(self, at, note, long, force, late=0.0):
        at = max(at + late + self.rng.normal(0, self.loose), 0.0)
        force = int(np.clip(force * 127 * self.rng.normal(1, 0.06), 1, 127))
        channel = 9 if self.drums else 0
        self.events.append((at, 1, bytes((0x90 | channel, int(note), force))))
        self.events.append((at + max(long, 0.05), 0, bytes((0x80 | channel, int(note), 0))))

    def control(self, at, which, value):
        self.events.append((max(at, 0.0), 0, bytes((0xB0, which, int(value)))))

    def sound(self, program, length):
        """Two channels of samples."""
        track = b"\x00\xff\x51\x03" + int(60e6 / self.tempo).to_bytes(3, "big")
        if not self.drums or program:
            track += bytes((0, 0xC9 if self.drums else 0xC0, program))
        now = 0
        for at, _, data in sorted(self.events, key=lambda e: (e[0], e[1])):
            tick = round(at * 480)
            track += number(tick - now) + data
            now = tick
        track += number(480 * 2) + b"\xff\x2f\x00"
        with tempfile.TemporaryDirectory() as folder:
            score, raw = Path(folder) / "part.mid", Path(folder) / "part.wav"
            score.write_bytes(b"MThd" + struct.pack(">IHHH", 6, 0, 1, 480) + b"MTrk" + struct.pack(">I", len(track)) + track)
            subprocess.run(["fluidsynth", "-niq", "-R", "0", "-C", "0", "-g", "0.5", "-r", str(RATE), "-F", str(raw), FONT, str(score)],
                           check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            return fit(read(raw), length)


def read(path):
    with wave.open(str(path)) as f:
        data = np.frombuffer(f.readframes(f.getnframes()), "<i2").reshape(-1, f.getnchannels()).T / 32768.0
        assert f.getframerate() == RATE, path
    return data if len(data) == 2 else np.vstack([data, data])


def nice(length):
    """A length that the Fourier transform likes. With a big prime number it takes minutes."""
    return -(-length // 32768) * 32768


def fit(sound, length):
    out = np.zeros((2, length))
    part = sound[:, :length]
    out[:, :part.shape[1]] = part
    return out


# Mixing -------------------------------------------------------------------------

def shape(sound, low=None, high=None, bright=0.0, body=0.0):
    """Cut the lows and highs, and lift the parts that small speakers can play."""
    original, size = sound.shape[1], nice(sound.shape[1])
    f = np.fft.rfftfreq(size, 1 / RATE)
    gain = np.ones_like(f)
    if low:
        gain *= 1 / np.sqrt(1 + (low / np.maximum(f, 1)) ** 4)
    if high:
        gain *= 1 / np.sqrt(1 + (f / high) ** 4)
    octave = np.log2(np.maximum(f, 1))
    gain *= 10 ** ((bright * np.exp(-((octave - np.log2(3000)) / 1.0) ** 2) + body * np.exp(-((octave - np.log2(450)) / 0.9) ** 2)) / 20)
    return np.fft.irfft(np.fft.rfft(sound, size) * gain, size)[:, :original]


def place(sound, where):
    angle = (where + 1) * np.pi / 4
    middle = sound.mean(axis=0)
    side = sound - middle
    return np.vstack([middle * np.cos(angle), middle * np.sin(angle)]) * 1.41 + side * 0.6


def room(sound, long=1.5, seed=4):
    t = np.arange(nice(int(RATE * long))) / RATE
    noise = np.random.default_rng(seed).standard_normal((2, len(t))) * np.exp(-6.9 * t / long)
    noise[:, :int(0.018 * RATE)] = 0
    noise = shape(noise, 260, 6500)
    size = nice(sound.shape[1] + len(t))
    wet = np.fft.irfft(np.fft.rfft(sound, size) * np.fft.rfft(noise, size), size)[:, :sound.shape[1]]
    return wet / np.sqrt(np.sum(noise[0] ** 2))


def repeat(sound, step, times=4, fade=0.5):
    """The echo of the sonideros, from side to side."""
    out = np.zeros_like(sound)
    hop = int(step * RATE)
    for i in range(1, times + 1):
        shifted = np.zeros_like(sound)
        shifted[:, hop * i:] = sound[:, :-hop * i]
        out += place(shape(shifted, 300, 4200), 0.6 if i % 2 else -0.6) * fade ** i
    return out


# The band -----------------------------------------------------------------------

def rhythm(kit, scraper, bar, part, turn):
    """The heart of a cumbia: long, short-short on the guiro, and the congas that answer."""
    loud = part.startswith("chorus") or part == "drums"
    for beat in range(4):
        at = bar * 4 + beat
        scraper.note(at, GUIRO_LONG, 0.45, 0.80 if beat % 2 == 0 else 0.72)
        scraper.note(at + 0.5, GUIRO_SHORT, 0.2, 0.62, 0.015)
        scraper.note(at + 0.75, GUIRO_SHORT, 0.2, 0.74, 0.008)
        for i in range(4):
            scraper.note(at + i / 4, MARACA, 0.1, 0.44 if i == 2 else 0.24)
        kit.note(at, KICK, 0.3, 0.92 if beat % 2 == 0 else 0.62)
        if beat % 2 == 1:
            kit.note(at, CONGA_MUTE, 0.2, 0.62)
            kit.note(at + 0.5, CONGA_OPEN, 0.3, 0.86)
            kit.note(at + 0.75, CONGA_OPEN, 0.3, 0.72)
        else:
            kit.note(at + 0.5, CONGA_LOW, 0.3, 0.70)
            kit.note(at + 0.75, CONGA_MUTE, 0.2, 0.42)
        kit.note(at + 0.5, HAT, 0.1, 0.42)
        if loud:
            kit.note(at, COWBELL, 0.2, 0.66 if beat % 2 == 0 else 0.5)
            kit.note(at + 0.5, COWBELL, 0.2, 0.36)
            if beat % 2 == 1:
                kit.note(at, CLAP, 0.2, 0.62)
        else:
            kit.note(at + (0 if beat % 2 else 0.5), RIM, 0.1, 0.4)
    if part == "drums":
        for offset, drum in ((0, TIMBAL_HIGH), (0.75, TIMBAL_HIGH), (1.5, TIMBAL_LOW), (2.25, TIMBAL_HIGH), (2.5, TIMBAL_HIGH), (3, TIMBAL_LOW))[turn % 2:]:
            kit.note(bar * 4 + offset, drum, 0.2, 0.74)


def fill(kit, bar, turn):
    """Timbales that announce the next part."""
    ways = (((2, 1), (2.25, 1), (2.5, 1), (2.75, 0), (3, 0), (3.25, 1), (3.5, 0)),
            ((1.5, 1), (2, 1), (2.5, 0), (2.667, 0), (2.833, 0), (3, 1), (3.25, 1), (3.5, 0), (3.75, 0)))
    for offset, high in ways[turn % 2]:
        kit.note(bar * 4 + offset, TIMBAL_HIGH if high else TIMBAL_LOW, 0.2, 0.66 + 0.1 * offset / 2)
    kit.note(bar * 4 + 4, CRASH, 2.0, 0.72)


def play(tempo, key, verse, chorus, verse_tune, chorus_tune, comp, lead, answer, brass, seed, plan=None, shouts=True):
    """Intro, verse, chorus, drums alone, verse with an answer, chorus, and the big chorus."""
    plan = plan or [("intro", 4), ("verse", 8), ("chorus", 8), ("drums", 4), ("verse2", 8), ("chorus", 8), ("chorus2", 8)]
    bars = sum(count for _, count in plan)
    names = ("kit", "scraper", "bass", "comp", "lead", "second", "answer", "brass")
    band = {name: Part(tempo, seed * 100 + i, drums=i < 2, loose=0.004 if name == "bass" else 0.007) for i, name in enumerate(names)}
    # A little vibrato on the long notes.
    for name in ("lead", "second"):
        band[name].control(0, 1, 34)

    def tune(part, start, notes, up=0, force=0.8):
        for at, note, long in notes:
            strong = force * (1.08 if at % 2 == 0 else 0.94)
            # A quick slide up into the long notes, like an accordion player.
            if long >= 1 and part.rng.random() < 0.55:
                part.note(start * 4 + at - 0.09, key + note + up - 1, 0.09, strong * 0.65)
            part.note(start * 4 + at, key + note + up, long * 0.92, strong)

    def below(notes):
        """A second voice, a third below in the scale."""
        return [(a, n - (3 if n % 12 in (3, 5, 8, 10) else 4), l) for a, n, l in notes]

    bar = 0
    breaks = []
    for turn, (part, count) in enumerate(plan):
        for i in range(count):
            here = bar + i
            rhythm(band["kit"], band["scraper"], here, part, i)
            line = chorus if part.startswith("chorus") else verse
            step, notes = MINOR[line[i % len(line)]]
            root = key - 12 + step - (12 if step > 7 else 0)
            while root < 31:
                root += 12
            if part == "drums":
                for at, up, long in ((0, 0, 0.9), (1.5, 7, 0.45), (2, 12, 0.45), (3.5, 7, 0.4)):
                    band["bass"].note(here * 4 + at, key - 12 + up + (12 if key < 55 else 0), long, 0.86)
                continue
            for base in (0, 2):
                at = here * 4 + base
                last = 12 if base == 0 else 10
                for offset, up, long, force in ((0, 0, 0.92, 0.92), (1, 7, 0.45, 0.78), (1.5, last, 0.42, 0.82)):
                    band["bass"].note(at + offset, root + up, long, force)
            for beat in range(4):
                for k, note in enumerate(notes):
                    up = 12 if key < 55 else 0
                    band["comp"].note(here * 4 + beat + 0.5, key + note + up, 0.30, 0.68, k * 0.012)
                    if part.startswith("chorus"):
                        band["comp"].note(here * 4 + beat + 0.75, key + note + up, 0.14, 0.44, k * 0.010)
            if brass and part.startswith("chorus") and i % 2 == 1:
                for at, long in ((2.5, 0.25), (3, 0.25), (3.5, 0.4)):
                    for note in notes:
                        band["brass"].note(here * 4 + at, key + note, long, 0.78)
        if part.startswith("verse"):
            tune(band["lead"], bar, verse_tune)
            tune(band["lead"], bar + 4, [n for n in verse_tune if n[0] < 12] + [(12, 12, 1.5), (14, 7, .5), (14.5, 10, .5), (15, 12, 1)])
            if part == "verse2":
                tune(band["answer"], bar, [(a + 2, n, l * 0.6) for a, n, l in verse_tune if a % 4 < 1.5], 12, 0.62)
        elif part.startswith("chorus"):
            for start in (0, 4):
                tune(band["lead"], bar + start, chorus_tune, 0, 0.88)
                tune(band["second"], bar + start, below(chorus_tune), 0, 0.6)
                if part == "chorus2":
                    tune(band["answer"], bar + start, chorus_tune, 12, 0.62)
        elif part == "intro":
            call = [(0, 12, .5), (.5, 15, .5), (1, 19, 1), (2.5, 17, .5), (3, 15, .5), (3.5, 14, .5), (4, 12, 1.5), (6, 7, .5), (6.5, 10, .5), (7, 11, .75)]
            tune(band["lead"], bar, call)
            tune(band["lead"], bar + 2, call)
            tune(band["second"], bar + 2, below(call), 0, 0.6)
        else:
            breaks.append(bar)
        fill(band["kit"], bar + count - 1, turn)
        bar += count
    for note in (0, 12, 15, 19, 24):
        band["comp"].note(bar * 4, key + note, 2.5, 0.9)
        band["lead"].note(bar * 4, key + note + (12 if key < 55 else 0), 1.6, 0.7)
    band["bass"].note(bar * 4, key - 12 + (12 if key < 55 else 0), 2.5, 0.95)

    beat = 60.0 / tempo
    length = nice(int(RATE * (bars * 4 * beat + 3.0)))
    mix, wet = np.zeros((2, length)), np.zeros((2, length))

    def put(sound, level, where, echo=0.0, air=0.0):
        nonlocal mix, wet
        sound = place(sound, where) * level
        mix += sound
        wet += sound * air
        if echo:
            mix += repeat(sound, beat * 0.75) * echo

    put(shape(band["kit"].sound(0, length), 45, None, 3.0), 1.0, 0.0, 0, 0.12)
    put(shape(band["scraper"].sound(0, length), 500, None, 2.0), 0.95, 0.22, 0, 0.08)
    deep = shape(band["bass"].sound(BASS[0], length), 45, 2600, 0, BASS[2])
    # A bit of distortion adds the overtones that a phone can play.
    deep = deep * 0.6 + shape(np.tanh(deep * 9.0) * 0.12, 130, 2400) * 0.9
    put(deep, BASS[1], 0.0)
    for name, voice, level in (("comp", comp, 0.72), ("lead", lead, 1.0), ("second", lead, 0.55), ("answer", answer, 0.6), ("brass", BRASS, 0.8)):
        if not band[name].events[1:]:
            continue
        where = voice[3] if name != "second" else -voice[3] - 0.15
        put(shape(band[name].sound(voice[0], length), 170, None, voice[2]), voice[1] * level, where, voice[4] if name in ("lead", "answer") else 0, 0.2)
    mix += room(wet) * 0.8

    # The DJ greets the people over the drums, as at every street dance.
    voices = sorted(SHOUTS.glob("shout_*.wav")) if shouts else []
    for i, start in enumerate([1] + breaks):
        if voices:
            shout = read(voices[(seed * 2 + i) % len(voices)])
            at = int((start * 4 + (0 if i else 2)) * beat * RATE)
            line = fit(np.hstack([np.zeros((2, at)), shout]), length)
            line = line / np.max(np.abs(line)) * np.max(np.abs(mix)) * 0.62
            mix *= 1 - 0.35 * np.clip(shape(np.abs(line), None, 3) * 9 / np.max(np.abs(line)), 0, 1)
            mix += line + repeat(line, beat * 0.5, 5, 0.55) * 0.75
    mix *= np.clip((length - np.arange(length)) / (RATE * 1.2), 0, 1)
    return mix


def tolvanera():
    """Dust devils of the old lake bed. A quick accordion that turns around itself."""
    verse = [(0, 19, .5), (.5, 17, .5), (1, 15, .5), (1.5, 14, .5), (2, 12, 1), (3.5, 12, .5), (4, 14, .5), (4.5, 15, .5), (5, 17, 1), (6.5, 15, .5), (7, 14, .75),
             (8, 17, .5), (8.5, 15, .5), (9, 14, .5), (9.5, 12, .5), (10, 11, 1), (11.5, 7, .5), (12, 14, .5), (12.5, 15, .5), (13, 14, .5), (13.5, 11, .5), (14, 12, 1.5)]
    chorus = [(0, 24, .75), (.75, 22, .25), (1, 24, .5), (1.5, 19, .5), (2.5, 19, .5), (3, 20, .5), (3.5, 22, .5), (4, 22, .75), (4.75, 20, .25), (5, 22, .5), (5.5, 17, .5), (6.5, 17, .5), (7, 19, .5), (7.5, 20, .5),
              (8, 20, .5), (8.5, 19, .5), (9, 17, .5), (9.5, 15, .5), (10, 17, .5), (10.5, 19, 1), (12, 17, .5), (12.5, 15, .5), (13, 14, .5), (13.5, 11, .5), (14, 12, 1.5)]
    return play(100, 57, ("i", "iv", "v", "i"), ("i", "VII", "VI", "v"), verse, chorus, comp=GUITAR, lead=ACCORDION, answer=ORGAN, brass=True, seed=1)


def ultima_combi():
    """The last van of the night. An organ tune that waits at every corner."""
    verse = [(.5, 12, .5), (1, 15, .5), (1.5, 19, .5), (2, 19, 1), (3.5, 17, .5), (4, 15, .5), (4.5, 17, .5), (5, 15, .5), (5.5, 12, 1.5),
             (8.5, 12, .5), (9, 17, .5), (9.5, 20, .5), (10, 20, 1), (11.5, 19, .5), (12, 17, .5), (12.5, 15, .5), (13, 14, .5), (13.5, 15, .5), (14, 14, 1)]
    chorus = [(0, 19, .5), (.5, 19, .5), (1, 20, .5), (1.5, 19, 1), (3, 15, .5), (3.5, 17, .5), (4, 19, .5), (4.5, 17, .5), (5, 15, .5), (5.5, 14, 1), (7, 10, .5), (7.5, 14, .5),
              (8, 15, .5), (8.5, 15, .5), (9, 17, .5), (9.5, 15, 1), (11, 12, .5), (11.5, 14, .5), (12, 15, .5), (12.5, 14, .5), (13, 11, .5), (13.5, 14, .5), (14, 12, 1.5)]
    return play(94, 62, ("i", "i", "iv", "v"), ("III", "VII", "VI", "v"), verse, chorus, comp=PIANO, lead=ORGAN, answer=ACCORDION, brass=True, seed=2)


def paso_mojado():
    """Rain on the avenue. Slowed down, as the sonideros like it."""
    verse = [(0, 12, 1.5), (1.5, 14, .5), (2, 15, 1), (3, 19, 1), (4, 17, 1.5), (5.5, 15, .5), (6, 14, 1.5), (8, 15, 1.5), (9.5, 17, .5), (10, 19, 1), (11, 22, 1), (12, 19, 1), (13, 17, .5), (13.5, 15, .5), (14, 14, 1.5)]
    chorus = [(0, 24, 1), (1, 22, .5), (1.5, 24, 1), (3, 19, 1), (4, 20, 1), (5, 19, .5), (5.5, 20, 1), (7, 15, 1), (8, 17, 1), (9, 15, .5), (9.5, 17, 1), (11, 14, 1), (12, 15, .5), (12.5, 14, .5), (13, 11, 1), (14, 12, 1.75)]
    return play(82, 52, ("i", "VI", "VII", "v"), ("i", "VI", "iv", "v"), verse, chorus, comp=GUITAR, lead=SYNTH, answer=ACCORDION, brass=False, seed=3)


def subale():
    """Get in, there is room at the back. Fast, with trumpets that do not wait for their turn."""
    verse = [(0, 12, .5), (.5, 12, .5), (1, 19, .5), (1.5, 15, .5), (2, 17, .5), (2.5, 15, .5), (3, 12, .75), (4, 12, .5), (4.5, 12, .5), (5, 20, .5), (5.5, 17, .5), (6, 19, 1.5),
             (8, 14, .5), (8.5, 14, .5), (9, 22, .5), (9.5, 17, .5), (10, 20, .5), (10.5, 17, .5), (11, 14, .75), (12, 19, .5), (12.5, 17, .5), (13, 14, .5), (13.5, 11, .5), (14, 12, 1.5)]
    chorus = [(0, 19, .75), (.75, 19, .25), (1, 24, 1), (2.5, 22, .25), (2.75, 24, .25), (3, 22, .5), (3.5, 20, .5), (4, 20, .75), (4.75, 20, .25), (5, 24, 1), (6.5, 22, .25), (6.75, 24, .25), (7, 20, .5), (7.5, 19, .5),
              (8, 17, .75), (8.75, 17, .25), (9, 22, 1), (10.5, 20, .25), (10.75, 22, .25), (11, 20, .5), (11.5, 17, .5), (12, 19, .5), (12.5, 14, .5), (13, 17, .5), (13.5, 14, .5), (14, 12, 1.5)]
    return play(108, 60, ("i", "iv", "VII", "v"), ("i", "iv", "VII", "v"), verse, chorus, comp=PIANO, lead=(56, 0.8, 1.0, 0.1, 0.25), answer=ORGAN, brass=True, seed=4)


def baile():
    """The song of the big party, which the player plays along. The beats of the buttons are in
    game/data/story/baile.json: a change of the tempo or of the plan has to be made there too. The
    greetings are not in the song, because every player has other colonias."""
    verse = [(0, 12, .5), (.5, 12, .5), (1, 15, .5), (1.5, 19, 1), (3, 17, .5), (3.5, 15, .5), (4, 17, .5), (4.5, 17, .5), (5, 20, .5), (5.5, 17, 1), (7, 15, .5), (7.5, 14, .5),
             (8, 15, .5), (8.5, 14, .5), (9, 12, .5), (9.5, 15, 1), (11, 19, .5), (11.5, 17, .5), (12, 14, .5), (12.5, 11, .5), (13, 14, .5), (13.5, 17, .5), (14, 12, 1.5)]
    chorus = [(0, 24, .5), (.5, 24, .5), (1, 22, .5), (1.5, 24, 1), (3, 19, .5), (3.5, 22, .5), (4, 20, .5), (4.5, 20, .5), (5, 19, .5), (5.5, 20, 1), (7, 17, .5), (7.5, 19, .5),
              (8, 22, .5), (8.5, 22, .5), (9, 20, .5), (9.5, 22, 1), (11, 17, .5), (11.5, 20, .5), (12, 19, .5), (12.5, 17, .5), (13, 15, .5), (13.5, 14, .5), (14, 12, 1.5)]
    return play(102, 57, ("i", "iv", "i", "v"), ("i", "iv", "VII", "v"), verse, chorus, comp=GUITAR, lead=ACCORDION, answer=ORGAN, brass=True, seed=5,
                plan=[("intro", 4), ("verse", 8), ("chorus", 8), ("drums", 4), ("chorus2", 8)], shouts=False)


def jingle():
    """The call sign of the station: four notes, a crash, and its name with a lot of echo."""
    length = nice(int(RATE * 5.4))
    horns, keys, kit = Part(120, 51), Part(120, 52), Part(120, 53, drums=True)
    for at, note in ((0, 69), (0.5, 72), (1, 76), (1.5, 81)):
        horns.note(at, note, 0.4, 0.95)
        keys.note(at, note - 12, 0.4, 0.8)
        kit.note(at, TIMBAL_HIGH, 0.2, 0.8)
    for note in (57, 69, 72, 76, 81):
        horns.note(2, note, 1.6, 0.9)
        keys.note(2, note, 2.2, 0.8)
    kit.note(2, CRASH, 2, 0.95)
    kit.note(2, KICK, 1, 1.0)
    mix = shape(horns.sound(BRASS[0], length), 170, None, 2) + shape(keys.sound(ORGAN[0], length), 170, None, 3) * 0.7 + kit.sound(0, length)
    mix += room(mix) * 0.25
    if (SHOUTS / "station.wav").exists():
        name = read(SHOUTS / "station.wav")
        line = fit(np.hstack([np.zeros((2, int(1.35 * RATE))), name]), length)
        line = line / np.max(np.abs(line)) * np.max(np.abs(mix)) * 0.95
        mix = mix * 0.55 + line + repeat(line, 0.24, 6, 0.6) * 0.8
    return mix * np.clip((length - np.arange(length)) / (RATE * 0.6), 0, 1)


def speaker_wall():
    """Four bars that go around, for the walls of speakers on the street."""
    whole = subale()
    beat = 60.0 / 108
    from_, to = int(12 * 4 * beat * RATE), int(20 * 4 * beat * RATE)
    loop = whole[:, from_:to].mean(axis=0, keepdims=True)
    blend = int(0.02 * RATE)
    loop[:, :blend] = loop[:, :blend] * np.linspace(0, 1, blend) + whole.mean(axis=0, keepdims=True)[:, to:to + blend] * np.linspace(1, 0, blend)
    return loop


def save(job, quality=3, tool="make_radio.py", loud=None):
    """With "loud", in LUFS, all the songs end up equally loud."""
    name, title, artist, make = job
    signal = make()
    signal = signal / np.max(np.abs(signal)) * 0.9
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav") as raw:
        with wave.open(raw.name, "wb") as f:
            f.setnchannels(len(signal))
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes((signal.T * 32767).astype("<i2").tobytes())
        target = OUT / f"{name}.ogg"
        # The compressor glues the band together, the limiter keeps it loud without breaking.
        glue = "acompressor=threshold=-20dB:ratio=3:attack=12:release=160:makeup=2dB,volume=0dB,alimiter=limit=0.89:attack=4:release=60:level=false"
        if loud is not None:
            heard = subprocess.run(["ffmpeg", "-hide_banner", "-i", raw.name, "-af", glue + ",ebur128", "-f", "null", "-"], capture_output=True, text=True, check=True).stderr
            gain = loud - float(re.findall(r"I:\s+(-?[\d.]+) LUFS", heard)[-1])
            glue = glue.replace("volume=0dB", f"volume={gain:.1f}dB")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", raw.name, "-af", glue, "-ar", str(RATE), "-c:a", "libvorbis", "-q:a", str(quality), "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        "-metadata", f"title={title}", "-metadata", f"artist={artist}", "-metadata", f"comment=Original, made by tools/audio/{tool}", str(target)], check=True)
    return f"{name}: {signal.shape[1] / RATE:.1f} s, {target.stat().st_size / 1024:.0f} KB"


JOBS = [
    ("tolvanera", "Tolvanera", "Los Bafles del Bordo", tolvanera),
    ("ultima_combi", "Cumbia de la Última Combi", "Grupo Paradero", ultima_combi),
    ("paso_mojado", "Paso Mojado", "Las Hijas del Lago", paso_mojado),
    ("subale", "Súbale, Hay Lugares", "Sonora Sin Frenos", subale),
    ("baile", "El Baile de Neza", "Sonido Chispa", baile),
    ("jingle", "La Polvareda 57", "", jingle),
    ("speaker_wall_loop", "Súbale, Hay Lugares (bafles)", "Sonora Sin Frenos", speaker_wall),
]

if __name__ == "__main__":
    wanted = [job for job in JOBS if len(sys.argv) < 2 or job[0] in sys.argv[1:]]
    with ProcessPoolExecutor(4) as pool:
        for text in pool.map(save, wanted):
            print(text)
