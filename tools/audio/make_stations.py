#!/usr/bin/env python3
"""Play and mix the music of the other radio stations: rock urbano, punk and ska, rap, high
energy, boleros, and norteño.

All songs, words and names of bands are original and were written for this game. The instruments
are the samples of the FluidR3 GM sound font by Frank Wen (MIT license). The amplifier of the
guitars, the scratches and the echoes are computed here. The words come from make_voices.py
(files song_*.wav), so run that one first.

Needs the same as make_radio.py. Run: python3 tools/audio/make_stations.py [name ...]
"""
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

from make_radio import CLAP, COWBELL, CRASH, HAT, KICK, MARACA, RATE, SHOUTS, Part, fit, nice, place, read, repeat, room, save, shape

SNARE, SNARE_2, TOM_LOW, TOM_MID, TOM_HIGH = 38, 40, 41, 45, 48
OPEN_HAT, RIDE, TAMBOURINE, SIDE = 46, 51, 54, 37
BONGO_HIGH, BONGO_LOW = 60, 61

# Programs of the sound font.
PIANO, E_PIANO, HARMONICA, NYLON, STEEL, CLEAN, MUTED = 0, 4, 22, 24, 25, 27, 28
UPRIGHT, FINGER, PICK, SYNTH_BASS, TREMOLO, STRINGS, SYNTH_STRINGS, HIT = 32, 33, 34, 38, 44, 48, 50, 55
TRUMPET, TROMBONE, HORN, SAX, SYNTH_BRASS, OCARINA = 56, 57, 60, 66, 62, 79
SAW, SQUARE, PAD, TAIKO, WOOD, OOH, ROCK_ORGAN = 81, 80, 89, 116, 115, 53, 18

MAJ, MIN, DOM, MIN7, MAJ7 = (0, 4, 7), (0, 3, 7), (0, 4, 7, 10), (0, 3, 7, 10), (0, 4, 7, 11)


def tune(text):
    """"12/1 r/.5 15/.5" is note 12 for a beat, half a beat of rest, and note 15."""
    out, at = [], 0.0
    for word in text.split():
        note, long = word.split("/")
        long = float(long)
        if note != "r":
            out.append((at, int(note), long))
        at += long
    return out


def loud(sound):
    """The level of the parts where something plays."""
    level = np.sqrt(np.mean(sound ** 2, axis=0))
    busy = level > level.max() * 0.02 if level.max() > 0 else np.ones_like(level, bool)
    return np.sqrt(np.mean(sound[:, busy] ** 2)) + 1e-9


class Song:
    def __init__(self, tempo, bars, seed, beats=4, tail=3.0):
        self.tempo, self.bars, self.beats, self.seed = tempo, bars, beats, seed
        self.beat = 60.0 / tempo
        self.length = nice(int(RATE * (bars * beats * self.beat + tail)))
        self.mix = np.zeros((2, self.length))
        self.wet = np.zeros((2, self.length))
        self.count = 0

    def part(self, drums=False, loose=0.006):
        self.count += 1
        return Part(self.tempo, self.seed * 100 + self.count, drums=drums, loose=loose)

    def at(self, bar, beat=0.0):
        return bar * self.beats + beat

    def drum(self, part, bar, patterns, force=1.0):
        """Patterns like {KICK: "X...x..."}: X loud, x normal, o soft. The bar has as many steps as letters."""
        for note, steps in patterns.items():
            for i, step in enumerate(steps):
                if step != ".":
                    part.note(self.at(bar, i * self.beats / len(steps)), note, 0.2, {"X": 0.95, "x": 0.72, "o": 0.42}[step] * force)

    def lead(self, part, bar, notes, key, force=0.8, legato=0.94, slide=0.0):
        for at, note, long in notes:
            if slide and long >= 1 and part.rng.random() < slide:
                part.note(self.at(bar, at) - 0.09, key + note - 1, 0.09, force * 0.6)
            part.note(self.at(bar, at), key + note, long * legato, force * (1.06 if at % 2 == 0 else 0.95))

    def put(self, sound, level, where=0.0, echo=0.0, air=0.1, step=0.75, wide=False):
        """Add a part. The level is in dB, whatever the instrument."""
        sound = sound / loud(sound) * 10 ** (level / 20) * 0.12
        if not wide:
            sound = place(sound, where)
        self.mix += sound
        self.wet += sound * air
        if echo:
            self.mix += repeat(sound, self.beat * step) * echo

    def play(self, part, program, level, where=0.0, echo=0.0, air=0.1, bright=2.0, low=150, high=None, step=0.75):
        if len(part.events) > 2:
            self.put(shape(part.sound(program, self.length), low, high, bright), level, where, echo, air, step)

    def drums(self, part, level, kit=0, air=0.1, bright=3.0):
        if part.events:
            self.put(shape(part.sound(kit, self.length), 40, None, bright), level, 0, 0, air, wide=True)

    def bass(self, part, program, level, grit=0.5):
        deep = shape(part.sound(program, self.length), 42, 2600, 0, 5)
        deep = deep / (np.max(np.abs(deep)) + 1e-9)
        # The overtones that a phone can play.
        self.put(deep + shape(np.tanh(deep * 8) * 0.35, 130, 2400) * grit, level, 0, 0, 0)

    def amp(self, part, gain, level, where=0.0, echo=0.0, air=0.08, program=CLEAN, high=4300, step=0.75):
        """A guitar through a loud amplifier and its speaker."""
        if len(part.events) <= 2:
            return
        dry = shape(part.sound(program, self.length), 110, None, 2).mean(axis=0, keepdims=True)
        dry = dry / (np.percentile(np.abs(dry), 99.5) + 1e-9)
        hot = np.tanh(dry * gain + 0.12) - np.tanh(0.12)
        hot = np.tanh(shape(hot, 95, 5200, 3) * 1.6)
        self.put(np.vstack([shape(hot, 90, high, 2.5, 2)] * 2), level, where, echo, air, step)

    def say(self, name, bar, long, level=3.0, beat=0.0, echo=0.12, effect=None, longest=1.35):
        """Speak a line so that it fits between two beats. The band goes down a little."""
        path = SHOUTS / f"{name}.wav"
        if not path.exists():
            print("no voice for", name)
            return
        voice = read(path)
        room_for = long * self.beat * RATE
        fast = np.clip(voice.shape[1] / room_for, 0.88, longest)
        if voice.shape[1] / room_for > longest:
            print(f"{name} is too long: {voice.shape[1] / room_for:.2f}")
        voice = stretch(voice, fast)
        if effect:
            voice = effect(voice)
        start = int(self.at(bar, beat) * self.beat * RATE)
        line = fit(np.hstack([np.zeros((2, start)), voice]), self.length)
        line = line / loud(line) * 10 ** (level / 20) * 0.12
        envelope = np.clip(shape(np.abs(line), None, 4).mean(axis=0) / 0.10, 0, 1)
        self.mix *= 1 - 0.32 * envelope
        self.mix += line
        if echo:
            self.mix += repeat(line, self.beat * 0.75, 3, 0.45) * echo * 4

    def done(self, air=0.8, long=1.3):
        out = self.mix + room(self.wet, long, self.seed) * air * 2.0
        return out * np.clip((self.length - np.arange(self.length)) / (RATE * 1.2), 0, 1)


def stretch(voice, fast):
    """Faster or slower with the same pitch (overlapping grains that look for the best place)."""
    if abs(fast - 1) < 0.02:
        return voice
    size, hop = 1764, 882
    window = np.hanning(size)
    mono = voice.mean(axis=0)
    count = int(voice.shape[1] / fast / hop)
    out, weight, last = np.zeros((2, count * hop + size)), np.zeros(count * hop + size) + 1e-6, 0
    for i in range(count):
        want = int(i * hop * fast)
        if i:
            follow = mono[last + hop:last + hop + size]
            low = max(want - 400, 0)
            area = mono[low:want + 400 + size]
            if len(follow) == size and len(area) > size:
                want = low + int(np.argmax(np.correlate(area, follow, "valid")))
        grain = voice[:, want:want + size]
        if grain.shape[1] < size:
            break
        out[:, i * hop:i * hop + size] += grain * window
        weight[i * hop:i * hop + size] += window
        last = want
    return out / weight


def robot(voice):
    t = np.arange(voice.shape[1]) / RATE
    return shape(voice * (0.45 + 0.55 * np.sign(np.sin(TAU * 82 * t))), 200, 5000, 4)


def phone(voice):
    return shape(np.tanh(voice * 5), 500, 3000, 4)


TAU = 2 * np.pi


def power(song, part, bar, root, steps, long=0.42, force=0.85, third=None):
    """A power chord wherever the pattern has a letter. "X" rings on over the dashes, "x" is short and soft."""
    size = song.beats / len(steps)
    for i, step in enumerate(steps):
        if step in ".-":
            continue
        rest = steps[i + 1:]
        hold = long if step == "x" else size * (1 + len(rest) - len(rest.lstrip("-")))
        for k, up in enumerate((0, 7, 12) if third is None else (0, 7, 12, 12 + third)):
            part.note(song.at(bar, i * size), root + up, hold * 0.96, force * (1 if step == "X" else 0.75), k * 0.006)


# Rock urbano --------------------------------------------------------------------

def rolando():
    """A boogie for walking down the avenue: twelve bars, a harmonica, and someone who tells his day."""
    song = Song(126, 53, 21)
    kit, bass, left, right, harp, solo = song.part(True), song.part(), song.part(), song.part(), song.part(), song.part()
    key = 45
    blues = [0, 0, 0, 0, 5, 5, 0, 0, 7, 5, 0, 7]
    licks = {0: "15/.67 17/.33 19/1 r/.67 22/.33 19/1", 1: "17/.67 15/.33 12/.67 10/.33 12/1.67 r/.33", 2: "24/.67 22/.33 19/.67 17/.33 18/.33 17/.34 15/.33 12/1",
             3: "12/.33 15/.34 17/.33 18/.67 19/.33 17/.67 15/.33 12/1", 4: "17/.67 20/.33 22/1 24/.67 22/.33 20/.67 17/.33", 5: "20/.33 17/.34 15/.33 17/2 r/1",
             6: "19/.67 22/.33 24/.67 27/.33 24/1.67 r/.33", 7: "22/.33 24/.34 22/.33 19/.67 17/.33 15/.67 17/.33 12/1", 8: "19/.67 23/.33 26/1 23/.67 19/.33 17/.67 16/.33",
             9: "17/.67 20/.33 24/.67 20/.33 17/1 15/.67 14/.33", 10: "12/.67 15/.33 16/.67 19/.33 21/.67 19/.33 16/.67 12/.33", 11: "19/.33 18/.34 17/.33 16/.67 14/.33 11/1.67 r/.33"}

    def boogie(bar, step, stop=False):
        root = key + step - (12 if step == 7 else 0)
        for i in range(4):
            for swing in (0, 2 / 3):
                at = song.at(bar, i + swing)
                if stop and i:
                    continue
                for guitar in (left, right):
                    guitar.note(at, root, 0.3, 0.8)
                    guitar.note(at, root + (7 if i % 2 == 0 else 9), 0.3, 0.8)
                bass.note(at, root - 12 + ((0, 0), (4, 4), (7, 7), (9, 7))[i][int(swing > 0)], 0.6 if swing == 0 else 0.3, 0.85)
        song.drum(kit, bar, {KICK: "X.....x....." if not stop else "X...........", SNARE: "...X.....X.." if not stop else "............",
                             RIDE if bar % 24 >= 12 else HAT: "x.ox.ox.ox.o" if not stop else "x..x..x..x.."})

    for bar in range(4):
        boogie(bar, 0)
        if bar >= 2:
            song.lead(harp, bar, tune(licks[bar - 2]), key + 12, 0.8, slide=0.5)
    for turn in range(4):
        for i, step in enumerate(blues):
            bar = 4 + turn * 12 + i
            talking = turn in (0, 2)
            boogie(bar, step, stop=talking and i < 4 and i % 2 == 0)
            if not talking:
                song.lead(harp if turn == 1 else solo, bar, tune(licks[i]), key + (12 if turn == 1 else 24), 0.86, slide=0.5)
            elif i in (1, 3, 5, 7, 11):
                song.lead(harp, bar, tune(licks[i]), key + 12, 0.6, slide=0.5)
        song.drum(kit, 4 + turn * 12 + 11, {SNARE: "......xoxXxX", TOM_LOW: ".........x.x"})
        kit.note(song.at(4 + turn * 12), CRASH, 2, 0.8)
    for guitar in (left, right):
        power(song, guitar, 52, key, "X---------------", force=0.95, third=4)
    bass.note(song.at(52), key - 12, 4, 0.95)
    song.drum(kit, 52, {KICK: "X...", CRASH: "X..."})
    song.drums(kit, 1.5, 16)
    song.bass(bass, PICK, -0.5)
    song.amp(left, 5, -4, -0.7)
    song.amp(right, 5, -4, 0.7)
    song.amp(solo, 9, 0, 0.15, 0.25, 0.2, high=5200)
    song.play(harp, HARMONICA, 0, -0.1, 0.2, 0.3)
    for turn, verse in ((0, 1), (2, 2)):
        for i in range(6):
            song.say(f"song_rolando_{verse}{i + 1}", 4 + turn * 12 + i * 2, 6.6, 4.5)
    return song.done()


def domingo():
    """A Sunday without electric light. Slow, for the last hour of the party."""
    song = Song(68, 27, 22)
    kit, bass, arp, pad, solo, rhythm = song.part(True), song.part(), song.part(), song.part(), song.part(), song.part()
    key = 57
    verse = [(0, MIN), (-4, MAJ), (3, MAJ), (-2, MAJ), (0, MIN), (-5, MIN), (-4, MAJ), (-5, DOM)]
    chorus = [(-4, MAJ), (-2, MAJ), (0, MIN), (0, MIN), (-4, MAJ), (-2, MAJ), (3, MAJ), (-5, DOM)]
    air = tune("r/1 12/.67 14/.33 15/1.33 14/.33 12/.34 | 12/2 r/.67 10/.33 8/.67 10/.33 | 10/1 7/2 r/1 | 10/.67 12/.33 14/2 r/1".replace("| ", ""))
    air2 = tune("r/1 12/.67 14/.33 15/1 19/1 17/1.33 15/.33 14/.34 14/2 12/1 14/.67 15/.33 17/1.67 15/.33 14/1.67 12/.33 11/2")
    high = tune("20/1.33 19/.33 17/.34 15/1 12/1 14/1.33 15/.33 17/.34 22/2 19/2.67 17/.33 15/.67 17/.33 19/3 r/1 20/1 24/1 22/.67 20/.33 19/.67 17/.33 17/1.33 19/.33 22/.34 26/2 24/1 22/1 19/1 15/1 14/2 11/2")
    plan = [("verse", 2), ("verse", 8), ("chorus", 8), ("verse", 8)]
    bar = 0
    for turn, (part, count) in enumerate(plan):
        for i in range(count):
            root, kind = (verse if part == "verse" else chorus)[i]
            notes = [root, root + kind[2] - 12 + 12, root + 12, root + 12 + kind[1], root + 12 + kind[2], root + 12 + kind[1]]
            for k in range(12):
                arp.note(song.at(bar, k / 3), key - 12 + notes[k % 6 if k % 12 < 6 else 5 - (k % 6)], 1.2, 0.62 if k % 3 else 0.78)
            for up in kind:
                pad.note(song.at(bar), key + root + up, 3.9, 0.5)
            low = key + root - (24 if key + root - 24 >= 28 else 12)
            for at, long in ((0, 1.6), (1.67, 0.3), (2, 1.3), (3.33, 0.6)):
                bass.note(song.at(bar, at), low, long, 0.85)
            if turn:
                song.drum(kit, bar, {KICK: "X....xX.....", SNARE: "...X.....X..", (RIDE if part == "chorus" else HAT): "xooxooxooxoo"})
            if part == "chorus":
                power(song, rhythm, bar, key + root - 12, "X-----------")
            bar += 1
        if turn:
            song.drum(kit, bar - 1, {TOM_HIGH: "......xx....", TOM_MID: "........xx..", TOM_LOW: "..........XX"})
        kit.note(song.at(bar), CRASH, 2, 0.7)
    song.lead(solo, 2, air, key, 0.75, slide=0.6)
    song.lead(solo, 6, air2, key, 0.8, slide=0.6)
    song.lead(solo, 10, high, key, 0.9, slide=0.6)
    song.lead(solo, 18, air, key + 12, 0.8, slide=0.6)
    song.lead(solo, 22, air2, key, 0.85, slide=0.6)
    for note in (0, 7, 12, 15):
        arp.note(song.at(26), key - 12 + note, 3.5, 0.7, note * 0.02)
    bass.note(song.at(26), key - 24, 3.5, 0.8)
    song.drums(kit, 0, 8, 0.25)
    song.bass(bass, FINGER, -1)
    song.play(arp, CLEAN, -2.5, -0.35, 0.15, 0.3)
    song.play(pad, ROCK_ORGAN, -9, 0.4, 0, 0.3)
    song.amp(rhythm, 4, -5, 0.5)
    song.amp(solo, 6, -2, 0.1, 0.3, 0.35, high=4000, step=1.0)
    return song.done(1.0, 1.9)


def micro():
    """The last bus is leaving, and he has to run."""
    song = Song(152, 61, 23)
    kit, bass, left, right, solo, organ = song.part(True), song.part(), song.part(), song.part(), song.part(), song.part()
    key = 40
    verse, chorus = [0, 0, 3, 5], [8, 10, 0, 0, 8, 10, 3, 7]
    riff = "XxxXxxXx"
    run = tune("12/.5 12/.5 15/.5 12/.5 17/.5 15/.5 12/.5 10/.5 12/1 r/.5 10/.5 12/.5 15/.5 17/1 19/.5 17/.5 15/.5 17/.5 15/.5 12/.5 10/1 17/.5 17/.5 20/.5 17/.5 22/.5 20/.5 17/.5 15/.5")
    sing = tune("20/1.5 19/.5 20/1 24/1 22/1.5 20/.5 22/1 26/1 24/3 r/1 19/1 22/1 24/2 27/1.5 24/.5 20/1 24/1 26/1.5 24/.5 22/1 17/1 19/1.5 22/.5 27/2 26/1 23/1 19/2")
    plan = [("riff", 4), ("verse", 8), ("chorus", 8), ("riff", 4), ("verse", 8), ("chorus", 8), ("stop", 4), ("solo", 8), ("chorus", 8)]
    bar = 0
    for turn, (part, count) in enumerate(plan):
        for i in range(count):
            step = chorus[i % 8] if part == "chorus" else verse[i % 4]
            root = key + step - (12 if step > 7 else 0)
            for guitar in (left, right):
                if part == "stop":
                    if i % 2 == 0:
                        power(song, guitar, bar, root, "X.......")
                elif part == "chorus":
                    power(song, guitar, bar, root, "X-X-X-xX" if i % 2 else "X---X-X-")
                else:
                    power(song, guitar, bar, root, riff, 0.36)
            for k in range(8 if part != "stop" or i % 2 == 0 else 0):
                bass.note(song.at(bar, k / 2), root - 12 if root > 39 else root, 0.45, 0.88 if k % 2 == 0 else 0.76)
            if part == "stop":
                song.drum(kit, bar, {TOM_LOW: "x.x.x.x.", TOM_MID: "..x...x.", KICK: "X...X..."})
            elif part == "chorus":
                song.drum(kit, bar, {KICK: "X..xx...", SNARE: "..X...X.", CRASH if i % 4 == 0 else RIDE: "x.x.x.x."})
            else:
                song.drum(kit, bar, {KICK: "X..xX...", SNARE: "..X...X.", HAT: "xoxoxoxo"})
            if part == "chorus":
                for up in (0, 3 if step in (0, 7) else 4, 7):
                    organ.note(song.at(bar), key + 24 + (step - 12 if step > 5 else step) + up, 3.9, 0.6)
            bar += 1
        song.drum(kit, bar - 1, {SNARE: ("....xxXX", "......xxxxXXxXXX")[turn % 2], TOM_LOW: "......x."})
        kit.note(song.at(bar), CRASH, 2, 0.85)
    for start in (4, 24):
        song.lead(solo, start, run, key + 12, 0.75)
        song.lead(solo, start + 4, run, key + 12, 0.8)
    for start in (12, 32, 52):
        song.lead(solo, start, sing, key + 12, 0.9, slide=0.5)
    song.lead(solo, 44, tune("24/.5 27/.5 24/.5 22/.5 24/1 27/1 29/.5 27/.5 24/.5 22/.5 19/2 22/.5 19/.5 17/.5 15/.5 17/1 19/1 17/.33 19/.33 17/.34 15/.5 12/.5 10/2 "
                              "24/.25 27/.25 24/.25 27/.25 24/.25 27/.25 24/.25 27/.25 29/1 27/1 31/.5 29/.5 27/.5 24/.5 27/2 29/.5 27/.5 24/.5 22/.5 24/.5 22/.5 19/.5 17/.5 19/.5 22/.5 23/1 19/2"), key + 12, 0.92, slide=0.5)
    for guitar in (left, right):
        power(song, guitar, 60, key, "X-------", force=0.95)
    bass.note(song.at(60), key, 4, 0.95)
    song.drum(kit, 60, {KICK: "X...", CRASH: "X..."})
    song.drums(kit, 2, 16)
    song.bass(bass, PICK, -0.5, 0.8)
    song.amp(left, 10, -2.5, -0.85)
    song.amp(right, 10, -2.5, 0.85)
    song.amp(solo, 9, 0, 0.1, 0.22, 0.2, high=5200)
    song.play(organ, ROCK_ORGAN, -7, 0.2, 0, 0.2)
    return song.done(0.7)


def chamarra():
    """A denim jacket with patches from every concert. In a major key, with a harmonica."""
    song = Song(104, 41, 24)
    kit, bass, left, right, harp, solo = song.part(True), song.part(), song.part(), song.part(), song.part(), song.part()
    key = 50
    verse, chorus = [0, 0, -2, 5, 0, 0, -2, -5], [5, 0, -2, 0, 5, 0, -5, -5]
    talk = tune("r/1 12/.5 14/.5 16/1 19/1 16/1.5 14/.5 12/1.5 r/.5 14/1 17/1 14/1 12/.5 10/.5 9/2.5 r/1.5 r/1 12/.5 14/.5 16/1 19/1 21/1.5 19/.5 16/1.5 r/.5 17/1 14/1 17/1 19/.5 17/.5 14/2 11/2")
    shout = tune("21/1 24/1 21/.5 19/.5 17/1 19/1.5 16/.5 12/2 14/1 17/1 22/1 21/.5 17/.5 19/3 r/1 21/1 24/1 26/.5 24/.5 21/1 19/1 16/1 19/1.5 21/.5 19/1 16/.5 14/.5 14/2 11/1 14/1 19/2")
    plan = [("verse", 4), ("verse", 8), ("chorus", 8), ("solo", 4), ("verse", 8), ("chorus", 8)]
    bar = 0
    for turn, (part, count) in enumerate(plan):
        for i in range(count):
            step = (chorus if part == "chorus" else verse)[i]
            root = key + step - (12 if step >= 0 else 0)
            for guitar in (left, right):
                if part == "chorus":
                    power(song, guitar, bar, root, "X--xX-X-", third=4)
                else:
                    power(song, guitar, bar, root, "X.x.xX.x" if i % 2 == 0 else "X.x.x.X-")
            low = root - 12 if root - 12 >= 28 else root
            for at, up, long in ((0, 0, 0.9), (1.5, 0, 0.4), (2, 7 if low + 7 < 50 else 0, 0.9), (3, 0, 0.4), (3.5, 0, 0.4)):
                bass.note(song.at(bar, at), low + up, long, 0.86)
            song.drum(kit, bar, {KICK: "X.....x.x.......", SNARE: "....X.......X..o", (OPEN_HAT if part == "chorus" else HAT): "x.o.x.o.x.o.x.o."})
            if turn == 0 and bar < 2:
                kit.events = [e for e in kit.events if e[2][1] in (HAT, OPEN_HAT)]
            bar += 1
        song.drum(kit, bar - 1, {SNARE: "........x.xxXoXX", TOM_LOW: "............x.x."})
        kit.note(song.at(bar), CRASH, 2, 0.8)
    song.lead(harp, 4, talk, key + 12, 0.75, slide=0.4)
    song.lead(harp, 12, shout, key + 12, 0.88, slide=0.5)
    song.lead(solo, 20, tune("24/.5 26/.5 28/1 26/.5 24/.5 21/1 24/1 21/.5 19/.5 16/2 22/.5 21/.5 17/1 14/.5 17/.5 21/1 19/.5 21/.5 23/1 26/2"), key + 12, 0.9, slide=0.6)
    song.lead(harp, 24, talk, key + 12, 0.8, slide=0.4)
    song.lead(harp, 32, shout, key + 12, 0.9, slide=0.5)
    song.lead(solo, 32, shout, key + 12, 0.7)
    for guitar in (left, right):
        power(song, guitar, 40, key - 12, "X-------", force=0.95, third=4)
    bass.note(song.at(40), key - 12, 4, 0.95)
    song.drum(kit, 40, {KICK: "X...", CRASH: "X..."})
    song.drums(kit, 1, 8)
    song.bass(bass, FINGER, -0.5)
    song.amp(left, 4.5, -3, -0.8)
    song.amp(right, 4.5, -3, 0.8)
    song.amp(solo, 8, -1, 0.25, 0.25, 0.2, high=5000)
    song.play(harp, HARMONICA, 0.5, -0.05, 0.2, 0.3)
    return song.done()


# Punk, ska and surf ---------------------------------------------------------------

def pogo():
    """Everybody jumps on the roof. The neighbor below does not complain, she is jumping too."""
    song = Song(184, 73, 31)
    kit, bass, left, right, solo = song.part(True), song.part(), song.part(), song.part(), song.part()
    key = 45
    verse, chorus = [0, 0, 5, 5, 0, 0, 7, 5], [5, 7, 0, 0, 5, 7, 9, 7]
    hook = tune("17/1.5 17/.5 21/1 17/1 19/1.5 19/.5 23/1 19/1 21/1 19/.5 21/.5 24/2 21/1 19/1 16/2 17/1.5 17/.5 21/1 24/1 23/1.5 21/.5 19/1 23/1 21/2 24/2 23/2 r/2")
    plan = [("intro", 4), ("verse", 8), ("verse", 8), ("chorus", 8), ("intro", 4), ("verse", 8), ("chorus", 8), ("stop", 8), ("chorus", 16)]
    bar = 0
    calls = []
    for turn, (part, count) in enumerate(plan):
        for i in range(count):
            step = (chorus if part == "chorus" else verse)[i % 8]
            root = key + step - (12 if step >= 7 else 0)
            for guitar in (left, right):
                if part == "stop":
                    power(song, guitar, bar, key, "X...x..." if i % 2 == 0 else "x.......", 0.3)
                elif part == "intro" and bar < 2 and guitar is right:
                    continue
                else:
                    power(song, guitar, bar, root, "XXXXXXXX" if part != "chorus" else "X-XXX-XX")
            if bar >= 2:
                for k in range(8 if part != "stop" else 2):
                    bass.note(song.at(bar, k / 2), root - 12 if root - 12 >= 28 else root, 0.45, 0.88)
            if part == "stop":
                song.drum(kit, bar, {KICK: "X.......X.......", TOM_LOW: "x.xxx.xxx.xxx.xx"})
                calls.append(bar)
            elif bar >= 2:
                song.drum(kit, bar, {KICK: "X...X.X.", SNARE: "..X...X.", (CRASH if part == "chorus" and i % 2 == 0 else OPEN_HAT if part == "chorus" else HAT): "x.x.x.x."})
            bar += 1
        song.drum(kit, bar - 1, {SNARE: "xxxxXXXX"})
        kit.note(song.at(bar), CRASH, 2, 0.85)
    for start in (20, 40, 56, 64):
        song.lead(solo, start, hook, key + 12, 0.9)
    for guitar in (left, right):
        power(song, guitar, 72, key, "X-------", force=0.95)
    bass.note(song.at(72), key - 12, 4, 0.95)
    song.drum(kit, 72, {KICK: "X...", CRASH: "X..."})
    song.drums(kit, 2, 16)
    song.bass(bass, PICK, 0, 1.0)
    song.amp(left, 14, -2, -0.9)
    song.amp(right, 14, -2, 0.9)
    song.amp(solo, 10, -1, 0, 0.12, 0.15, high=5200)
    for i, bar in enumerate(calls):
        song.say("song_gang_1" if i % 2 == 0 else "song_gang_2", bar, 3.4, 3, 0.0, 0.05)
    for i in range(4):
        song.say(f"song_pogo_{i + 1}", 4 + i * 4, 13.5, 4, 0.5, 0.05)
    return song.done(0.6)


def caracol():
    """A shell trumpet calls from the roof, the old drums answer, and then the guitars fall in."""
    song = Song(164, 61, 32)
    kit, bass, left, right = song.part(True), song.part(), song.part(), song.part()
    shell, drum, wood, flute = song.part(loose=0.01), song.part(), song.part(), song.part()
    key = 40
    beat_a = [(0, 0), (1, 7), (1.5, 7), (2, 0), (3, 7), (3.5, 0)]
    call = tune("12/1 14/.5 12/.5 10/1 7/1 10/1.5 12/.5 7/2 12/1 14/.5 17/.5 19/1 17/1 14/1 12/1 12/2")
    answer = tune("19/.5 17/.5 19/1 22/1 19/1 17/.5 14/.5 17/1 12/2 19/.5 17/.5 19/1 24/1 22/1 19/1 17/.5 14/.5 12/2")
    riff, wall = [0, 0, -2, 0, 0, 0, 3, -2], [0, 3, 5, 3, 0, 3, -2, -2]
    plan = [("drums", 8), ("riff", 8), ("flute", 8), ("wall", 8), ("drums", 4), ("flute", 8), ("riff", 8), ("wall", 8)]
    bar = 0
    for turn, (part, count) in enumerate(plan):
        for i in range(count):
            for at, up in beat_a:
                drum.note(song.at(bar, at), 43 + up, 0.5, 0.95 if at == 0 else 0.75)
                if part != "wall":
                    wood.note(song.at(bar, at), 62 + (5 if up else 0), 0.2, 0.7)
            if part != "drums":
                root = key + (wall if part == "wall" else riff)[i]
                for guitar in (left, right):
                    power(song, guitar, bar, root, {"riff": "X.xXx.X.", "flute": "X---x.x.", "wall": "XXXXXXXX"}[part])
                for at in ((0, 1, 1.5, 2, 3, 3.5) if part != "wall" else [k / 2 for k in range(8)]):
                    bass.note(song.at(bar, at), root if root - 12 < 28 else root - 12, 0.45, 0.88)
                song.drum(kit, bar, {KICK: "X...X...", SNARE: "..X...X." if part == "wall" else "....X...", (CRASH if part == "wall" and i % 2 == 0 else RIDE): "x.x.x.x."})
            bar += 1
        song.drum(kit, bar - 1, {TOM_LOW: "x.xxx.xX", TOM_MID: "..x...x."})
        kit.note(song.at(bar), CRASH, 2, 0.85)
    for start, notes, force in ((0, [(0, 0, 3.4), (4, 0, 1.6), (6, 7, 5)], 0.85), (4, [(0, 0, 3.4), (4, 7, 1.6), (6, 12, 6)], 0.95), (32, [(0, 7, 3), (4, 12, 8)], 0.95), (60, [(0, 0, 4)], 0.95)):
        for at, note, long in notes:
            # A shell slides into its note.
            shell.note(song.at(start, at) - 0.2, 53 + note - 2, 0.2, force * 0.6)
            shell.note(song.at(start, at), 53 + note - 1, 0.12, force * 0.8)
            shell.note(song.at(start, at) + 0.12, 53 + note, long, force)
    for start in (16, 36):
        song.lead(flute, start, call, key + 36, 0.85, slide=0.5)
        song.lead(flute, start + 4, answer, key + 36, 0.9, slide=0.5)
    for guitar in (left, right):
        power(song, guitar, 60, key, "X-------", force=0.95)
    bass.note(song.at(60), key, 4, 0.95)
    song.drum(kit, 60, {KICK: "X...", CRASH: "X..."})
    song.drums(kit, 0.5, 16)
    song.play(drum, TAIKO, 1.5, 0, 0, 0.25, 4, 60)
    song.play(wood, 12, -6, 0.45, 0, 0.2)
    song.bass(bass, PICK, -0.5, 1.0)
    song.amp(left, 11, -2.5, -0.85)
    song.amp(right, 11, -2.5, 0.85)
    song.play(shell, HORN, 2, 0, 0.35, 0.5, 4, 110)
    song.play(flute, OCARINA, 0.5, 0.15, 0.25, 0.4, 0)
    song.say("song_caracol_1", 6, 7, 3.5, 0, 0.2)
    song.say("song_caracol_2", 33, 7, 3.5, 0, 0.2)
    return song.done(0.9, 1.8)


def tamalera():
    """Ska with trumpet, trombone and saxophone. Named after the bicycle that sells tamales."""
    song = Song(158, 61, 33)
    kit, bass, chop, organ = song.part(True), song.part(), song.part(), song.part()
    trumpet, trombone, sax = song.part(), song.part(), song.part()
    key = 60
    verse, chorus = [(0, MIN), (0, MIN), (5, MIN), (0, MIN), (-4, MAJ), (-2, MAJ), (0, MIN), (-5, DOM)], [(-4, MAJ), (-2, MAJ), (3, MAJ), (0, MIN), (5, MIN), (-5, DOM), (0, MIN), (0, MIN)]
    head = tune("7/.5 12/.5 r/.5 12/.5 15/.5 14/.5 12/1 r/.5 12/.5 14/.5 15/.5 14/.5 12/.5 7/1 8/.5 12/.5 r/.5 12/.5 17/.5 15/.5 12/1 15/1.5 14/.5 12/2 "
                "8/.5 12/.5 r/.5 12/.5 15/.5 12/.5 8/1 10/.5 14/.5 r/.5 14/.5 17/.5 14/.5 10/1 12/.5 r/.5 12/.5 14/.5 15/.5 17/.5 19/1 19/.5 17/.5 14/.5 11/.5 7/2")
    big = tune("20/1.5 19/.5 20/1 15/1 22/1.5 20/.5 22/1 17/1 19/1 22/1 27/1.5 26/.5 24/2 r/1 19/.5 22/.5 20/1.5 19/.5 17/1 20/1 19/1.5 17/.5 14/1 17/1 15/.5 12/.5 r/.5 12/.5 14/.5 15/.5 19/.5 r/.5 24/1 r/3")
    plan = [("head", 4), ("head", 8), ("chorus", 8), ("walk", 8), ("head", 8), ("chorus", 8), ("stop", 8), ("chorus", 8)]
    bar = 0
    for turn, (part, count) in enumerate(plan):
        for i in range(count):
            root, kind = (chorus if part == "chorus" else verse)[i]
            if part == "stop":
                song.drum(kit, bar, {KICK: "X.......", SIDE: "..x...x.", HAT: "x.x.x.x."})
                if i % 2 == 0:
                    bass.note(song.at(bar), key - 24, 0.5, 0.9)
            else:
                song.drum(kit, bar, {KICK: "..X...X." if part != "chorus" else "X.X.X.X.", SNARE: "..X...X.", HAT: "oxoxoxox"})
                walk = [0, kind[1], kind[2], kind[1] if i % 2 else kind[2] + 2]
                for k, up in enumerate(walk):
                    low = key + root + up - 24
                    bass.note(song.at(bar, k), low, 0.85, 0.9)
            for k in range(4):
                for n, up in enumerate(kind):
                    chop.note(song.at(bar, k + 0.5), key + root + up + (12 if root < -3 else 0), 0.16, 0.85, n * 0.004)
                    if part != "stop":
                        organ.note(song.at(bar, k + 0.5), key + root + up, 0.2, 0.7)
                        organ.note(song.at(bar, k + 0.75), key + root + up, 0.12, 0.45)
            bar += 1
        song.drum(kit, bar - 1, {SNARE: "....x.xxXXXX", TOM_LOW: "......x.x..."})
        kit.note(song.at(bar), CRASH, 2, 0.75)

    def brass(start, notes, up=0):
        song.lead(trumpet, start, notes, key + up, 0.9, 0.8)
        song.lead(sax, start, [(a, n - 12, l) for a, n, l in notes], key + up, 0.8, 0.8)
        song.lead(trombone, start, [(a, n - 12 - (3 if n % 12 in (3, 5, 8, 10) else 5), l) for a, n, l in notes], key + up, 0.8, 0.75)

    brass(0, [n for n in head if n[0] < 16])
    for start in (4, 28):
        brass(start, head)
    for start in (12, 36, 52):
        brass(start, big)
    song.lead(sax, 20, tune("12/1 15/.5 17/.5 18/.5 17/.5 15/.5 12/.5 15/.5 12/.5 10/.5 7/.5 10/1 12/1 17/1 20/.5 17/.5 24/1 22/.5 20/.5 19/2 r/.5 15/.5 17/.5 19/.5 "
                            "20/.5 19/.5 15/.5 12/.5 20/1 24/1 22/.5 20/.5 17/.5 14/.5 22/1 26/1 24/.5 22/.5 19/.5 15/.5 12/1 15/.5 17/.5 19/.5 r/.5 19/.5 r/.5 23/1 r/1"), key - 12, 0.9, slide=0.4)
    for note in (0, 3, 7, 12):
        for part in (trumpet, trombone):
            part.note(song.at(60), key + note - (12 if part is trombone else 0), 1.2, 0.9)
    bass.note(song.at(60), key - 24, 1.5, 0.95)
    song.drum(kit, 60, {KICK: "X...", CRASH: "X..."})
    song.drums(kit, 1, 0)
    song.bass(bass, FINGER, 0.5)
    song.play(chop, CLEAN, -3, -0.5, 0, 0.1, 4, 300)
    song.play(organ, ROCK_ORGAN, -8, 0.5, 0, 0.15)
    song.play(trumpet, TRUMPET, 0, 0.2, 0.08, 0.25)
    song.play(trombone, TROMBONE, -2.5, -0.35, 0, 0.25)
    song.play(sax, SAX, -2, 0.35, 0.06, 0.2)
    for i in range(4):
        song.say(f"song_tamalera_{i + 1}", 44 + i * 2, 6.6, 4, 0.3, 0.08)
    return song.done()


def ola():
    """Surf music from a place without sea, but with a lake below the streets."""
    song = Song(162, 57, 34)
    kit, bass, rhythm, surf, tremolo = song.part(True), song.part(), song.part(), song.part(), song.part(loose=0.002)
    key = 52
    verse, bridge = [(0, MIN), (0, MIN), (5, MIN), (0, MIN), (1, MAJ), (0, MIN), (-5, DOM), (0, MIN)], [(5, MIN), (5, MIN), (0, MIN), (0, MIN), (1, MAJ), (1, MAJ), (-5, DOM), (-5, DOM)]
    wave_ = tune("12/1 11/.5 12/.5 13/1 16/1 17/.5 16/.5 13/.5 12/.5 11/2 17/1 16/.5 17/.5 19/1 20/1 19/.5 17/.5 16/.5 13/.5 12/2 "
                 "13/1 16/1 17/.5 16/.5 13/1 12/1 16/.5 13/.5 12/2 11/1 13/1 16/.5 13/.5 11/1 12/3 r/1")
    crest = tune("24/2 20/1 17/1 24/1 25/1 24/2 19/2 16/1 12/1 19/1 20/1 19/2 25/2 20/1 17/1 25/1 27/1 28/2 23/2 20/1 23/1 28/3 r/1")
    plan = [("fall", 4), ("wave", 8), ("wave", 8), ("crest", 8), ("wave", 8), ("drums", 4), ("crest", 8), ("wave", 8)]
    bar = 0
    for turn, (part, count) in enumerate(plan):
        for i in range(count):
            root, kind = (bridge if part == "crest" else verse)[i]
            if part == "fall":
                song.drum(kit, bar, {CRASH: "x...", KICK: "X..."})
            elif part == "drums":
                song.drum(kit, bar, {TOM_LOW: "X.xxX.xx", TOM_MID: "..x...x.", KICK: "X...X..."})
            else:
                song.drum(kit, bar, {KICK: "X...X.x.", SNARE: "..X.x.X." if part == "wave" else "..Xx..X.", RIDE: "x.x.x.x."})
            low = key + root - 12
            for k, up in enumerate((0, 0, kind[2] - 12 if low + kind[2] - 12 > 28 else kind[2], 0) if part != "fall" else ()):
                bass.note(song.at(bar, k), low + up, 0.9, 0.88)
            if part not in ("fall", "drums"):
                for k in (0.5, 1.5, 2, 2.5, 3.5):
                    for n, up in enumerate(kind):
                        rhythm.note(song.at(bar, k), key + root + up + 12 - (12 if root > 4 else 0), 0.3, 0.7, n * 0.008)
            bar += 1
        song.drum(kit, bar - 1, {SNARE: "x.xxx.xxXXXXXXXX"})
        kit.note(song.at(bar), CRASH, 2, 0.8)
    # The wave breaks: a long slide down the lowest string.
    for k in range(64):
        surf.note(k * 0.25, key + 24 - k * 24 // 64, 0.24, 0.85)
    for start in (4, 12, 28, 48):
        for at, note, long in wave_:
            for k in range(int(round(long * 4))):
                tremolo.note(song.at(start, at + k / 4), key + note - (0 if start != 48 else -12), 0.24, 0.92 if k == 0 else 0.68)
    for start in (20, 40):
        song.lead(surf, start, crest, key, 0.9, slide=0.5)
    for up in (0, 7, 12, 16, 19, 24):
        rhythm.note(song.at(56), key - 12 + up, 4, 0.9, up * 0.01)
    bass.note(song.at(56), key - 12, 4, 0.95)
    song.drum(kit, 56, {KICK: "X...", CRASH: "X..."})
    song.drums(kit, 0.5, 0, 0.2)
    song.bass(bass, PICK, 0)
    song.play(rhythm, CLEAN, -4, -0.5, 0, 0.5, 4, 220)
    song.amp(tremolo, 2.2, -3.5, 0.15, 0.15, 0.7, high=4000)
    song.amp(surf, 2.5, -4, 0.05, 0.2, 0.7, high=4000)
    return song.done(1.2, 2.2)


# Rap ------------------------------------------------------------------------------

def scratch(song, name, bar, beat, moves, level=0.0):
    """A hand on the record: the needle runs back and forth over a voice."""
    path = SHOUTS / f"{name}.wav"
    if not path.exists():
        return
    voice = read(path)
    size = int(len(moves) * 0.25 * song.beat * RATE)
    where = np.interp(np.linspace(0, len(moves), size), np.arange(len(moves) + 1), np.cumsum([0] + list(moves)))
    where = shape(np.vstack([where, where]), None, 60)[0][:size]
    spot = np.clip((where * 0.09 + 0.25) * RATE, 0, voice.shape[1] - 2)
    sound = np.vstack([np.interp(spot, np.arange(voice.shape[1]), channel) for channel in voice])
    sound *= np.clip(np.minimum(np.arange(size), size - np.arange(size)) / 400, 0, 1)
    start = int(song.at(bar, beat) * song.beat * RATE)
    song.put(fit(np.hstack([np.zeros((2, start)), sound]), song.length), level, 0.3, 0.1, 0.1)


def rap(tempo, seed, key, chords, riff, name, swing=0.08, keys=E_PIANO, extra=None, groove=0, lofi=5200):
    """Two verses of eight bars and a chorus. The words lie on the bars."""
    song = Song(tempo, 41, seed)
    kit, bass, chord, sample, top = song.part(True), song.part(), song.part(), song.part(), song.part()
    grooves = [{KICK: "X..x..x...X.....", SNARE: "....X.......X..o"}, {KICK: "X.....x.x.x.....", SNARE: "....X.......X..."}, {KICK: "X..x...x..X..x..", SNARE: "....X..o....X..."}]
    plan = [("intro", 4), ("verse", 8), ("hook", 4), ("verse", 8), ("hook", 4), ("break", 4), ("hook", 8)]
    bar = 0
    hooks = []
    for turn, (part, count) in enumerate(plan):
        for i in range(count):
            root, kind = chords[i % len(chords)]
            full = part != "intro" or i >= 2
            if full:
                for note, steps in grooves[groove].items():
                    for k, step in enumerate(steps):
                        if step != ".":
                            kit.note(song.at(bar, k / 4 + (swing if k % 2 else 0)), note, 0.2, 0.95 if step == "X" else 0.6)
                for k in range(8):
                    kit.note(song.at(bar, k / 2 + (swing if k % 2 else 0)), OPEN_HAT if k == 7 and i % 4 == 3 else HAT, 0.1, 0.62 if k % 2 == 0 else 0.42)
                low = key + root - 24 if key + root - 24 >= 30 else key + root - 12
                for at, up, long in ((0, 0, 0.7), (0.75 + swing, 0, 0.3), (1.5, 0, 0.8), (2.5, 7 if low < 38 else -5, 0.4), (3.25 + swing, 0, 0.6)):
                    bass.note(song.at(bar, at), low + up, long, 0.9)
            for at, long in ((0, 1.4), (1.5, 0.4), (2.75 + swing, 1.1)):
                for n, up in enumerate(kind):
                    chord.note(song.at(bar, at), key + root + up, long, 0.62, n * 0.01)
            if i % 2 == 0:
                song.lead(sample, bar, riff, key, 0.72)
            if part == "hook":
                for up in kind[:3]:
                    top.note(song.at(bar), key + 12 + root + up, 3.9, 0.55)
            bar += 1
        if part == "hook":
            hooks.append(bar - count)
        kit.note(song.at(bar), CRASH, 2, 0.55)
    song.lead(bass, 40, [(0, chords[0][0] - 24, 3)], key, 0.9)
    for up in chords[0][1]:
        chord.note(song.at(40), key + chords[0][0] + up, 3.5, 0.7)
    song.drums(kit, 2, 0, 0.05, 2)
    song.bass(bass, UPRIGHT if groove != 2 else SYNTH_BASS, 0.5)
    song.play(chord, keys, -4.5, -0.3, 0, 0.15, 2, 180, lofi)
    song.play(sample, extra or PIANO, -3.5, 0.35, 0.12, 0.2, 2, 200, lofi)
    song.play(top, SYNTH_STRINGS, -8, 0, 0, 0.3)
    # The crackle of an old record.
    rng = np.random.default_rng(seed)
    dust = np.zeros((2, song.length))
    spots = rng.integers(0, song.length, song.length // 5200)
    dust[rng.integers(0, 2, len(spots)), spots] = rng.uniform(0.2, 1, len(spots)) * rng.choice([-1, 1], len(spots))
    song.mix += shape(dust, 900, 7000) * 0.10
    for start, verse in ((4, 1), (16, 2)):
        for i in range(8):
            song.say(f"song_{name}_{verse}{i + 1}", start + i, 3.85, 4.5, 0.0, 0.03)
    for start in hooks + [hooks[-1] + 4]:
        for i in range(2):
            song.say(f"song_{name}_h{i + 1}", start + i * 2, 7.0, 4.5, 0.0, 0.10)
    for start, beat in ((2, 2), (3, 0), (28, 0), (29, 2), (30, 0), (31, 1)):
        scratch(song, "song_scratch", start, beat, ((2, -1.5, 2, -2), (1, -1, 1, -1, 3, -2), (3, -3, 1, -1))[(start + int(beat)) % 3], -1)
    return song.done(0.6, 1.0)


def lona():
    """From a canvas roof to a house of concrete, one Sunday at a time."""
    return rap(88, 41, 57, [(0, MIN7), (-4, MAJ7), (5 - 12, MIN7), (-5, DOM)], tune("12/.5 15/.5 19/1 17/.5 15/.5 14/1 12/1.5 10/.5 7/1 r/1"), "lona")


def topes():
    """One speed bump after another."""
    return rap(94, 42, 53, [(0, MIN7), (0, MIN7), (5, DOM), (-2, DOM)], tune("0/.75 3/.25 r/.5 5/.5 6/.5 5/.5 3/1 0/.75 3/.25 r/.5 10/.5 7/1 r/1"), "topes", 0.1, CLEAN, TROMBONE, 1, 6500)


def madrugada():
    """Four in the morning, the first van of the day."""
    return rap(82, 43, 55, [(0, MIN7), (3, MAJ7), (-4, MAJ7), (-2, DOM)], tune("19/1.5 17/.5 15/1 14/1 12/1 14/.5 15/.5 10/2"), "madrugada", 0.09, E_PIANO, NYLON, 2, 4600)


# High energy ----------------------------------------------------------------------

def energy(tempo, seed, key, verse, chorus, verse_tune, chorus_tune, lead_voice, words, stab="..X..X.."):
    """The dance music of the discos on wheels: a bass that jumps, and lots of light."""
    song = Song(tempo, 53, seed)
    kit, bass, pad, stabs, lead, bells, hit = (song.part(True), song.part(loose=0.002), song.part(), song.part(loose=0.003), song.part(loose=0.003), song.part(loose=0.002), song.part())
    plan = [("start", 4), ("bass", 4), ("verse", 8), ("chorus", 8), ("bass", 4), ("verse", 8), ("chorus", 8), ("chorus", 8)]
    bar = 0
    for turn, (part, count) in enumerate(plan):
        for i in range(count):
            root, kind = (chorus if part == "chorus" else verse)[i % 8]
            song.drum(kit, bar, {KICK: "X...X...X...X..."})
            if turn:
                song.drum(kit, bar, {OPEN_HAT: "..x...x...x...x.", CLAP: "....X.......X...", SNARE: "....x.......x..."})
                low = key + root - 24 + (12 if key + root - 24 < 29 else 0)
                for k in range(8):
                    bass.note(song.at(bar, k / 2), low + (12 if k % 2 else 0), 0.4, 0.92 if k % 2 == 0 else 0.8)
                    if part == "chorus" and k in (3, 7):
                        bass.note(song.at(bar, k / 2 + 0.25), low + 12, 0.2, 0.7)
            if part == "chorus":
                song.drum(kit, bar, {TAMBOURINE: "x.ox.ox.x.ox.ox.", COWBELL: "..x..x..x..x..x." if i % 2 else "x...x...x...x..."}, 0.7)
            if part != "start" or i >= 2:
                for up in kind:
                    pad.note(song.at(bar), key + root + up + (12 if root < -5 else 0), 3.95, 0.6)
            if part in ("chorus", "bass"):
                for k, step in enumerate(stab):
                    if step != ".":
                        for up in kind:
                            stabs.note(song.at(bar, k / 2), key + root + up + 12, 0.3, 0.85)
            for k in range(16 if part in ("chorus", "start") else 0):
                order = (0, 1, 2, 1)
                bells.note(song.at(bar, k / 4), key + root + kind[order[k % 4]] + (24 if k % 8 >= 4 else 12), 0.22, 0.6 if k % 4 else 0.8)
            bar += 1
        song.drum(kit, bar - 1, {SNARE: "........x.x.xXxX", TOM_HIGH: "........x...x...", TOM_LOW: "..........x...x."})
        kit.note(song.at(bar), CRASH, 2, 0.75)
        for up in (0, 12, 24):
            hit.note(song.at(bar - count), key - 12 + (chorus if part == "chorus" else verse)[0][0] + up, 1, 0.9)
    for start in (8, 28):
        song.lead(lead, start, verse_tune, key, 0.8)
    for start in (16, 36, 44):
        song.lead(lead, start, chorus_tune, key, 0.95)
        if start == 44:
            song.lead(lead, start, chorus_tune, key + 12, 0.7)
    for up in (0, 3, 7, 12):
        stabs.note(song.at(52), key + up, 0.6, 0.95)
    bass.note(song.at(52), key - 12, 1.5, 0.95)
    song.drum(kit, 52, {KICK: "X...", CRASH: "X..."})
    song.drums(kit, 2.5, 24, 0.1)
    song.bass(bass, SYNTH_BASS, 0.5, 0.8)
    song.play(pad, SYNTH_STRINGS, -6, 0, 0, 0.3)
    song.play(stabs, SYNTH_BRASS, -3, 0.3, 0.12, 0.2)
    song.play(bells, SQUARE, -10, -0.45, 0.2, 0.2, 0, 300, 5000, 0.5)
    song.play(lead, lead_voice, 0, 0.05, 0.28, 0.25, 1, 200, 7000)
    song.play(hit, HIT, -6, 0, 0.1, 0.3)
    for name, bar in words:
        song.say(name, bar, 7, 3, 0.0, 0.3, robot)
    return song.done(0.8, 1.6)


def gis():
    """Chalk light: the lines that a laser draws in the dust."""
    verse = [(0, MIN), (0, MIN), (-4, MAJ), (-4, MAJ), (5, MIN), (5, MIN), (-5, DOM), (-5, DOM)]
    chorus = [(-4, MAJ), (-2, MAJ), (0, MIN), (0, MIN), (-4, MAJ), (-2, MAJ), (3, MAJ), (-5, DOM)]
    return energy(132, 51, 57, verse, chorus,
                  tune("r/.5 12/.5 r/.5 12/.5 15/.5 14/.5 12/1 10/.5 12/1 7/1.5 r/1 r/.5 12/.5 r/.5 12/.5 15/.5 17/.5 19/1 15/2.5 r/1.5 r/.5 17/.5 r/.5 17/.5 20/.5 19/.5 17/1 15/.5 17/1 12/1.5 r/1 11/1 14/1 17/1 16/.5 14/.5 11/3 r/1"),
                  tune("20/1.5 19/.5 20/.5 24/1 20/.5 22/1.5 20/.5 22/.5 26/1 22/.5 24/2 19/1 24/1 24/3 r/1 20/1.5 19/.5 20/.5 24/1 27/.5 26/1.5 24/.5 22/.5 17/1 22/.5 19/1 22/1 27/2 26/1.5 23/.5 20/1 23/1"),
                  SAW, [("song_luz_1", 2), ("song_luz_2", 24)])


def estrobo():
    """A heart that beats with the strobe light."""
    verse = [(0, MIN), (-2, MAJ), (-4, MAJ), (-2, MAJ), (0, MIN), (-2, MAJ), (-4, MAJ), (-5, DOM)]
    chorus = [(0, MIN), (3, MAJ), (-2, MAJ), (5, MIN), (-4, MAJ), (3, MAJ), (-2, MAJ), (-5, DOM)]
    return energy(136, 52, 60, verse, chorus,
                  tune("12/1 12/.5 15/.5 14/1 12/1 10/1 10/.5 14/.5 12/1 10/1 8/1.5 10/.5 12/2 10/3 r/1 12/1 12/.5 15/.5 19/1 15/1 17/1 14/.5 17/.5 22/2 20/1 19/1 17/.5 15/.5 12/1 14/1.5 11/.5 7/2"),
                  tune("19/.75 19/.75 19/.5 24/1 19/1 22/.75 22/.75 22/.5 27/1 22/1 26/.75 24/.75 22/.5 17/1 22/1 24/1 20/1 17/2 24/.75 24/.75 24/.5 27/1 24/1 22/.75 22/.75 22/.5 19/2 26/1 24/.5 22/.5 26/1 29/1 26/2 23/2"),
                  SYNTH_BRASS, [("song_luz_3", 2), ("song_luz_1", 24)], "X..X..X.")


def cerrada():
    """A street closed for the night, with lamps from wall to wall."""
    verse = [(0, MIN7), (0, MIN7), (5, MIN), (5, MIN), (-2, MAJ), (-2, MAJ), (3, MAJ), (-5, DOM)]
    chorus = [(5, MIN), (-2, MAJ), (3, MAJ), (-4, MAJ), (5, MIN), (-5, DOM), (0, MIN), (0, MIN)]
    return energy(126, 53, 62, verse, chorus,
                  tune("7/1 12/1 14/.5 15/1.5 14/.5 12/.5 10/1 7/2 12/1 17/1 19/.5 20/1.5 19/.5 17/.5 15/1 12/2 14/1 17/1 22/.5 17/1.5 14/.5 15/.5 17/1 14/2 15/1 19/1 22/1 19/1 19/1.5 17/.5 14/1 11/1"),
                  tune("20/1.5 17/.5 20/1 24/1 22/1.5 17/.5 22/1 26/1 27/1.5 26/.5 24/.5 22/.5 19/1 20/2 r/.5 19/.5 17/.5 15/.5 17/1.5 20/.5 24/1 20/1 23/1.5 20/.5 19/1 17/1 19/1.5 15/.5 12/2 r/1 12/.5 14/.5 15/1 19/1"),
                  SQUARE, [("song_luz_2", 2), ("song_luz_3", 24)], "x..x.x..".upper())


# Boleros --------------------------------------------------------------------------

def bolero(tempo, seed, key, verse, chorus, verse_tune, chorus_tune, beats=4, second=STRINGS):
    """Three guitars, a bass, maracas and bongos. The high guitar, the requinto, sings."""
    song = Song(tempo, 33 if beats == 4 else 49, seed, beats, 4)
    small, bass, left, right, lead, voice = song.part(True), song.part(), song.part(), song.part(), song.part(), song.part()
    size = len(verse)
    plan = [("intro", 4 if beats == 4 else 8), ("verse", size), ("chorus", size), ("verse", size if beats == 4 else 0), ("chorus", 4 if beats == 4 else 0), ("verse", 0 if beats == 4 else size)]
    if beats == 3:
        plan = [("intro", 8), ("verse", 16), ("chorus", 16), ("verse2", 8)]
    bar = 0
    for turn, (part, count) in enumerate(plan):
        for i in range(count):
            root, kind = (chorus if part == "chorus" else verse)[(i + (len(verse) - count if part in ("intro", "verse2") else 0)) % len(verse)]
            low = key + root - 24 + (12 if key + root - 24 < 33 else 0)
            tones = [root, root + kind[1], root + kind[2], root + 12, root + 12 + kind[1]]
            if beats == 4:
                for at, up, long in ((0, 0, 1.4), (2, 7 if low < 40 else -5, 0.9), (3, 0, 0.9)):
                    bass.note(song.at(bar, at), low + up, long, 0.85)
                for k, tone in enumerate((0, 2, 3, 4, 3, 2, 3, 1)):
                    left.note(song.at(bar, k / 2), key - 12 + tones[tone], 0.8, 0.72 if k % 2 == 0 else 0.6)
                for at in (1, 2.5, 3):
                    for n, up in enumerate(kind):
                        right.note(song.at(bar, at), key + root + up, 0.5, 0.6, n * 0.015)
                song.drum(small, bar, {MARACA: "x.o.o.o.x.o.o.o.", BONGO_HIGH: "x.oox.o.x.oox.o.", BONGO_LOW: "......x.......x."}, 0.8)
                if turn:
                    song.drum(small, bar, {SIDE: "x.....x.....x..."}, 0.6)
            else:
                bass.note(song.at(bar), low + (0 if i % 2 == 0 or low > 42 else 7), 0.95, 0.88)
                for at in (1, 2):
                    for n, up in enumerate(kind):
                        left.note(song.at(bar, at), key - 12 + root + up + 12, 0.6, 0.66, n * 0.012)
                for k in range(6):
                    right.note(song.at(bar, k / 2), key + tones[(0, 2, 3, 4, 3, 2)[k]] - 12, 0.7, 0.5)
                song.drum(small, bar, {MARACA: "x.oxox"}, 0.6)
            bar += 1
    starts = {"verse": verse_tune, "chorus": chorus_tune, "intro": [(a - (len(verse) - plan[0][1]) * beats, n, l) for a, n, l in verse_tune if a >= (len(verse) - plan[0][1]) * beats]}
    bar = 0
    for turn, (part, count) in enumerate(plan):
        notes = [n for n in starts["intro" if part == "verse2" else part] if n[0] < count * beats]
        # The requinto shakes the long notes.
        for at, note, long in notes:
            if long >= 1.5:
                for k in range(int(long * 6)):
                    lead.note(song.at(bar, at + k / 6), key + note + 12, 0.16, 0.85 - 0.02 * k)
            else:
                lead.note(song.at(bar, at), key + note + 12, long * 0.95, 0.85)
            if part != "intro":
                lead.note(song.at(bar, at), key + note + 12 - (3 if note % 12 in (3, 5, 8, 10, 2) else 4), min(long, 1) * 0.9, 0.5)
        if part == "chorus" or turn == len(plan) - 1:
            song.lead(voice, bar, notes, key, 0.7, 0.98)
        bar += count
    for n, up in enumerate((0, 7, 12, 15 if verse[0][1][1] == 3 else 16, 19, 24)):
        left.note(song.at(song.bars - 1), key - 12 + up, 3, 0.7, n * 0.09)
    bass.note(song.at(song.bars - 1), key - 24 + (12 if key < 57 else 0), 3, 0.85)
    song.drums(small, -7, 0, 0.2, 4)
    song.bass(bass, UPRIGHT, -1, 0.35)
    song.play(left, NYLON, -3, -0.45, 0, 0.3, 3)
    song.play(right, NYLON, -5, 0.5, 0, 0.3, 3)
    song.play(lead, NYLON, -1.5, 0.08, 0.05, 0.35, 1.5, 220)
    song.play(voice, second, -6, 0, 0, 0.5)
    # An old radio on the shelf of the kitchen: no deep lows, no sharp highs.
    return shape(song.done(1.0, 1.8), 120, 6500, 1.5, 1)


def lamina():
    """Moon over a tin roof."""
    verse = [(0, MIN), (0, MIN), (5, MIN), (5, MIN), (-5, DOM), (-5, DOM), (0, MIN), (-5, DOM)]
    chorus = [(5, MIN), (-2, MAJ), (3, MAJ), (-4, MAJ), (5, MIN), (-5, DOM), (0, MIN), (0, DOM)]
    return bolero(88, 61, 57, verse, chorus,
                  tune("r/.5 7/.5 12/.5 14/.5 15/1.5 14/.5 12/2 r/.5 7/.5 8/.5 7/.5 r/.5 8/.5 12/.5 15/.5 17/1.5 15/.5 14/1 12/1 8/2 r/.5 7/.5 11/.5 14/.5 17/1.5 15/.5 14/1.5 12/.5 11/2 15/1 14/.5 12/.5 7/2 11/1 14/1 17/1 14/1"),
                  tune("20/1.5 19/.5 17/1 15/1 22/1.5 20/.5 17/1 14/1 19/1.5 22/.5 27/1.5 26/.5 24/3 r/1 20/1 24/.5 20/.5 17/1 20/1 19/1 17/.5 14/.5 11/1 14/1 12/3 r/1 12/.5 16/.5 19/.5 22/.5 24/2"))


def aguacero():
    """The first heavy rain, when the street was mud and everyone danced anyway. A waltz."""
    verse = [(0, MAJ), (0, MAJ), (0, MAJ), (-5, DOM), (-5, DOM), (-5, DOM), (-5, DOM), (0, MAJ), (0, MAJ), (0, DOM), (5, MAJ), (5, MAJ), (5, MIN), (0, MAJ), (-5, DOM), (0, MAJ)]
    chorus = [(5, MAJ), (5, MAJ), (0, MAJ), (0, MAJ), (-5, DOM), (-5, DOM), (0, MAJ), (0, DOM), (5, MAJ), (5, MAJ), (0, MAJ), (-3, MIN), (2, MIN), (-5, DOM), (0, MAJ), (0, MAJ)]
    return bolero(150, 62, 60, verse, chorus,
                  tune("7/1 12/1 16/1 19/2 16/1 16/1 14/.5 12/.5 11/1 14/3 7/1 11/1 14/1 17/2 14/1 14/1 12/.5 11/.5 9/1 12/3 7/1 12/1 16/1 19/2 22/1 21/1 24/1 21/1 17/3 20/1 17/1 14/1 16/2 12/1 14/1 11/1 7/1 12/3"),
                  tune("21/2 17/1 21/1 24/1 21/1 19/2 16/1 19/3 17/2 14/1 17/1 19/1 17/1 16/2 14/1 12/1 16/1 22/1 21/2 17/1 26/1 24/1 21/1 19/2 24/1 21/2 16/1 17/1 21/1 17/1 14/1 11/1 14/1 12/2 16/1 12/3"), 3)


def carta():
    """A letter to the colonia from somebody who works far away."""
    verse = [(0, MAJ7), (-3, MIN7), (2, MIN7), (-5, DOM), (0, MAJ7), (0, DOM), (5, MAJ), (-5, DOM)]
    chorus = [(5, MAJ), (5, MIN), (0, MAJ), (-3, DOM), (2, MIN7), (-5, DOM), (0, MAJ), (-5, DOM)]
    return bolero(82, 63, 55, verse, chorus,
                  tune("r/.5 7/.5 11/.5 12/.5 16/1.5 14/.5 12/1 9/1 9/.5 12/.5 16/1 14/.5 17/.5 21/1.5 19/.5 17/.5 16/.5 14/2 11/1 14/1 16/1 19/.5 16/.5 14/.5 12/1.5 r/.5 12/.5 16/.5 19/.5 22/1.5 21/.5 21/1 17/1 19/.5 17/.5 14/1 11/1 14/1 17/2"),
                  tune("21/1.5 19/.5 17/1 21/1 20/1.5 19/.5 17/1 14/1 16/1 19/1 24/1.5 19/.5 19/1.5 16/.5 13/2 14/.5 17/.5 21/1 24/1 21/1 19/1.5 17/.5 14/1 11/1 12/3 r/1 11/1 14/1 17/1 19/1"))


# Norteño --------------------------------------------------------------------------

ACCORDION = 21


def third(note):
    """The second row of buttons: the note of the major scale two steps below."""
    scale = [0, 2, 4, 5, 7, 9, 11]
    step = note % 12
    if step not in scale:
        return note - 4
    place = scale.index(step) - 2
    return note - step + scale[place % 7] + (12 if place >= 0 else 0) - 12


class Norteno(Song):
    """Accordion with two voices, bajo sexto, tololoche and a snare drum that never sits still."""

    def __init__(self, *args):
        super().__init__(*args)
        self.box, self.sexto, self.low, self.kit = self.part(loose=0.004), self.part(), self.part(), self.part(True)

    def squeeze(self, bar, notes, key, force=0.85):
        for at, note, long in notes:
            # Long notes start with a quick turn, and shake a little at the end.
            if long >= 1.5:
                self.box.note(self.at(bar, at) - 0.12, key + note + 2, 0.1, force * 0.7)
            for voice, soft in ((note, 1.0), (third(note), 0.72)):
                self.box.note(self.at(bar, at), key + voice, long * 0.86, force * soft)

    def strum(self, bar, beat, root, chord, long=0.3, force=0.7):
        for n, up in enumerate((0, *chord[1:], 12, 12 + chord[1])):
            self.sexto.note(self.at(bar, beat), root + up, long, force, n * 0.004)

    def mixed(self):
        self.drums(self.kit, -2.5, 0, 0.12)
        self.bass(self.low, UPRIGHT, 0, 0.8)
        self.play(self.sexto, STEEL, -5, -0.4, 0, 0.12, 4)
        self.play(self.box, ACCORDION, 0.5, 0.15, 0.05, 0.25, 3)


def agua():
    """The corrido of the women who went to ask for the water. A waltz, spoken like the old ones."""
    song = Norteno(172, 82, 81, 3)
    key = 55
    verse = [0, 0, 0, 0, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 0, 0]
    turn = [7, 7, 7, 7, 7, 7, 0, 0]
    chords = turn + verse + turn + verse + turn + verse + turn + [0, 0]
    answer = tune("11/.5 12/.5 14/1 17/1 19/1.5 17/.5 14/1 16/.5 17/.5 14/1 11/1 7/1 11/1 14/1 17/1 16/.5 14/.5 11/1 14/1 12/.5 11/.5 9/1 12/.5 14/.5 16/1 19/1 12/2.5 r/.5")
    second = tune("19/.5 21/.5 19/1 17/1 14/1.5 17/.5 14/1 23/.5 21/.5 19/1 17/1 14/1 17/1 19/1 17/.5 19/.5 17/.5 16/.5 14/1 11/1 14/.5 17/.5 14/1 16/.5 17/.5 19/1 16/1 12/2.5 r/.5")
    for bar, root in enumerate(chords):
        chord = DOM if root == 7 else MAJ
        low = key - 12 + (root if root < 7 else root - 12)
        song.low.note(song.at(bar), low + (7 if bar % 2 and root == 0 else 0), 0.9, 0.9)
        for beat in (1, 2):
            song.strum(bar, beat, key + (root if root < 7 else root - 12), chord)
        song.drum(song.kit, bar, {KICK: "X.....", SNARE: "..o.oo" if bar % 4 < 3 else "..xoxx", HAT: "..x.x."})
    for bar, notes in ((0, answer), (24, second), (48, answer), (72, second)):
        song.squeeze(bar, notes, key + 12)
    # Between the lines the accordion only comments.
    for bar in (8, 32, 56):
        for more in (3, 7, 11):
            song.squeeze(bar + more, tune("r/1 19/.5 17/.5 16/.5 14/.5") if more == 3 else tune("r/1 17/.5 16/.5 14/.5 11/.5"), key + 12, 0.55)
    for up in (0, 4, 7, 12):
        song.box.note(song.at(80), key + 12 + up, 4, 0.9)
    song.mixed()
    for part, first in enumerate((8, 32, 56)):
        for line in range(4):
            song.say(f"song_agua_{part + 1}{line + 1}", first + line * 4, 11.6, 4)
    return song.done(0.7, 1.0)


def redova():
    """No words: an accordion that runs along the Bordo, and a snare drum that tries to catch it."""
    song = Norteno(138, 45, 82)
    key = 60
    runs = {0: ("12/.5 16/.5 19/.5 16/.5 24/.5 19/.5 16/.5 19/.5", "21/.5 19/.5 17/.5 16/.5 14/.5 16/.5 12/1"),
            7: ("11/.5 14/.5 17/.5 14/.5 19/.5 17/.5 14/.5 11/.5", "17/.5 16/.5 14/.5 12/.5 11/.5 14/.5 7/1"),
            5: ("17/.5 21/.5 24/.5 21/.5 29/.5 24/.5 21/.5 24/.5", "26/.5 24/.5 22/.5 21/.5 19/.5 21/.5 17/1")}
    first = [0, 0, 7, 7, 7, 7, 0, 0]
    calm = tune("17/1.5 21/.5 24/2 22/1.5 21/.5 19/2 19/1.5 22/.5 28/2 26/1.5 24/.5 21/2 17/1.5 21/.5 24/2 27/1.5 24/.5 21/2 22/1 21/1 19/1 16/1 17/3 r/1")
    chords = [0, 0, 7, 0] + first * 2 + [5, 0, 0, 5, 5, 5, 0, 5] + first + [5, 0, 0, 5, 5, 5, 0, 5] + first[:]
    chords = chords[:44] + [0]
    for bar, root in enumerate(chords):
        middle = 20 <= bar < 28 or 36 <= bar < 44
        chord = DOM if root == 7 or middle and root == 0 else MAJ
        base = key - 12 + (root if root < 7 else root - 12)
        if bar == 44:
            break
        for beat in range(4):
            song.low.note(song.at(bar, beat), base - 12 + (7 if beat % 2 else 0) + (12 if root == 7 and beat % 2 == 0 else 0), 0.7, 0.9)
            song.strum(bar, beat + 0.5, base, chord, 0.2)
        roll = "xoooxoooxoooxoxx" if bar % 4 == 3 else "..x...x...x...xo"
        song.drum(song.kit, bar, {KICK: "X...X...X...X...", SNARE: roll, HAT: "..x...x...x...x."})
        if not middle and bar >= 4:
            song.squeeze(bar, tune(runs[root][bar % 2]), key)
    song.squeeze(0, tune("19/.5 21/.5 19/.5 16/.5 12/2 19/.5 21/.5 19/.5 16/.5 12/2 17/.5 19/.5 17/.5 14/.5 11/2 12/1 11/1 12/1 r/1"), key)
    for bar in (20, 36):
        song.squeeze(bar, calm, key)
    for up in (0, 4, 7, 12):
        song.box.note(song.at(44), key + up, 1.0, 0.95)
    song.low.note(song.at(44), key - 24, 1.0, 0.95)
    song.kit.note(song.at(44), CRASH, 1, 0.8)
    song.mixed()
    return song.done(0.7, 1.0)


def acordeon():
    """How the accordion came to Neza with someone who only wanted to stay for a week. A cumbia norteña."""
    song = Norteno(98, 36, 83)
    key = 57
    verse, chorus = [0, 0, 7, 7, 7, 7, 0, 0], [5, 5, 0, 0, 7, 7, 0, 0]
    chords = chorus[4:] + verse + chorus + chorus[4:] + verse[:] + chorus[:4]
    hook = tune("r/.5 17/.5 21/.5 24/.5 21/1 17/1 r/.5 17/.5 21/.5 24/.5 26/.5 24/.5 21/1 r/.5 16/.5 19/.5 24/.5 19/1 16/1 r/.5 16/.5 19/.5 21/.5 19/.5 16/.5 12/1 "
                "r/.5 14/.5 17/.5 19/.5 17/1 14/1 r/.5 11/.5 14/.5 17/.5 16/.5 14/.5 11/1 r/.5 12/.5 16/.5 19/.5 24/.5 23/.5 21/.5 19/.5 12/2 r/2")
    short = [note for note in ((at - 16, note, long) for at, note, long in hook) if note[0] >= 0]
    scraper = song.part(True)
    for bar, root in enumerate(chords):
        chord = DOM if root == 7 else MAJ
        base = key - 12 + (root if root < 7 else root - 12)
        for at, up, long in ((0, 0, 0.9), (1, 7, 0.45), (1.5, 4, 0.45), (2, 0, 0.9), (3, 7, 0.45), (3.5, 4, 0.45)):
            song.low.note(song.at(bar, at), base - 12 + up + (12 if root == 7 else 0), long, 0.85)
        for beat in (0.5, 1.5, 2.5, 3.5):
            song.strum(bar, beat, base + 12, chord, 0.22, 0.65)
        song.drum(song.kit, bar, {KICK: "X.......X.......", SNARE: "....o.......o.xx" if bar % 4 == 3 else "....o.......o...", COWBELL: "x...x...x...x..."})
        song.drum(scraper, bar, {73: "..x...x...x...x.", 74: "X...X...X...X..."}, 0.8)
    song.squeeze(0, short, key + 12)
    song.squeeze(12, hook, key + 12)
    song.squeeze(20, short, key + 12)
    song.squeeze(32, hook, key + 12)
    for bar in (4, 24):
        for more in (1, 3, 5, 7):
            song.squeeze(bar + more, tune("r/2.5 19/.5 17/.5 16/.5") if more in (1, 7) else tune("r/2.5 17/.5 16/.5 14/.5"), key + 12, 0.5)
    song.drums(scraper, -13, 0, 0.1)
    song.mixed()
    for part, first in enumerate((4, 24)):
        for line in range(4):
            song.say(f"song_acordeon_{part + 1}{line + 1}", first + line * 2, 7.4, 4)
    for bar in (12, 32):
        song.say("song_acordeon_h1", bar + 1, 3, 3, 1)
        song.say("song_acordeon_h2", bar + 3, 3, 3, 1)
    return song.done(0.7, 1.0)


# Call signs -----------------------------------------------------------------------

def sign(voice, seed, make):
    """The name of a station over a few seconds of its music."""
    song = make(seed)
    song.say(voice, 0, 6.0 / song.beat, 5, 1.6 / song.beat * 0.6, 0.35, None, 1.2)
    return song.done(0.8)


def sign_rock(seed):
    song = Song(132, 2, seed, 4, 3.0)
    kit, bass, guitar = song.part(True), song.part(), song.part()
    for i, (at, root) in enumerate(((0, 45), (0.5, 45), (1, 48), (1.5, 50), (2.5, 45), (3, 43), (4, 45))):
        for up in (0, 7, 12):
            guitar.note(at, root + up, 0.45 if i < 6 else 3.6, 0.95)
        bass.note(at, root - 12, 0.45 if i < 6 else 3.6, 0.9)
        kit.note(at, KICK, 0.2, 0.9)
    kit.note(1, SNARE, 0.2, 0.95)
    kit.note(3, SNARE, 0.2, 0.95)
    kit.note(4, CRASH, 2, 0.95)
    song.drums(kit, 1, 16)
    song.bass(bass, PICK, -1)
    song.amp(guitar, 9, 0)
    return song


def sign_punk(seed):
    song = Song(180, 3, seed, 4, 2.4)
    kit, guitar, shell = song.part(True), song.part(), song.part()
    shell.note(0, 60, 3.8, 0.95)
    for k in range(16):
        for up in (0, 7, 12):
            guitar.note(4 + k / 2, (45, 45, 50, 52)[k // 4] + up, 0.4, 0.9)
    for bar in (1, 2):
        song.drum(kit, bar, {KICK: "X...X.X.", SNARE: "..X...X.", CRASH: "x..."})
    for up in (0, 7, 12):
        guitar.note(12, 45 + up, 3, 0.95)
    kit.note(12, CRASH, 2, 0.95)
    song.drums(kit, 1, 16)
    song.play(shell, HORN, 2, 0, 0.3, 0.5, 4, 110)
    song.amp(guitar, 12, 0)
    return song


def sign_rap(seed):
    song = Song(90, 2, seed, 4, 1.6)
    kit, bass, keys = song.part(True), song.part(), song.part()
    for bar in (0, 1):
        song.drum(kit, bar, {KICK: "X..x..x...X.....", SNARE: "....X.......X...", HAT: "x.x.x.x.x.x.x.x."})
        for up in MIN7:
            keys.note(song.at(bar), 57 + up, 1.4, 0.7)
            keys.note(song.at(bar, 2.5), 53 + up, 1.2, 0.7)
        bass.note(song.at(bar), 33, 1.2, 0.9)
        bass.note(song.at(bar, 2.5), 41, 1.0, 0.9)
    song.drums(kit, 2)
    song.bass(bass, UPRIGHT, 0)
    song.play(keys, E_PIANO, -3, 0, 0.15)
    scratch(song, "song_scratch", 0, 0, (2, -1.5, 2, -2), 0)
    return song


def sign_energy(seed):
    song = Song(132, 2, seed, 4, 3.0)
    kit, bass, brass = song.part(True), song.part(loose=0.002), song.part(loose=0.002)
    for bar in (0, 1):
        song.drum(kit, bar, {KICK: "X...X...X...X...", OPEN_HAT: "..x...x...x...x.", CLAP: "....X.......X..."})
        for k in range(8):
            bass.note(song.at(bar, k / 2), 33 + (12 if k % 2 else 0), 0.4, 0.9)
    for at, note in ((0, 69), (0.75, 72), (1.5, 76), (2, 81), (2.75, 79), (3.5, 76), (4, 81)):
        brass.note(at, note, 0.5 if at < 4 else 3.4, 0.95)
        brass.note(at, note - 12, 0.5 if at < 4 else 3.4, 0.8)
    kit.note(8, CRASH, 2, 0.9)
    song.drums(kit, 2, 24)
    song.bass(bass, SYNTH_BASS, 0)
    song.play(brass, SYNTH_BRASS, 1, 0, 0.3, 0.3)
    return song


def sign_bolero(seed):
    song = Song(92, 2, seed, 4, 2.0)
    guitar, bells = song.part(), song.part()
    for at, note in ((0, 64), (.5, 67), (1, 72), (1.5, 76), (2, 79), (2.5, 76), (3, 74), (3.5, 71)):
        guitar.note(at, note, 0.6, 0.85)
        guitar.note(at, note - 4 if note % 12 in (4, 11) else note - 5, 0.6, 0.6)
    for n, note in enumerate((48, 55, 60, 64, 67, 72)):
        guitar.note(4, note, 3.5, 0.8, n * 0.08)
    for at, note in ((4.5, 84), (5, 88), (5.5, 91), (6, 96)):
        bells.note(at, note, 1.2, 0.7)
    song.play(guitar, NYLON, 0, 0, 0.1, 0.4, 4)
    song.play(bells, 10, -4, 0.2, 0.2, 0.4)
    return song


def sign_norteno(seed):
    song = Norteno(138, 3, seed, 4, 1.8)
    for bar, notes in enumerate(("12/.5 16/.5 19/.5 16/.5 24/1 19/1", "21/.5 19/.5 17/.5 14/.5 11/1 14/1")):
        song.squeeze(bar, tune(notes), 60)
        song.drum(song.kit, bar, {KICK: "X...X...X...X...", SNARE: "..x...x...x.xxxx"})
        for beat in range(4):
            song.low.note(song.at(bar, beat), (36, 43)[(bar + beat) % 2], 0.7, 0.9)
            song.strum(bar, beat + 0.5, (48, 43)[bar], (MAJ, DOM)[bar], 0.2)
    for up in (0, 4, 7, 12):
        song.box.note(song.at(2), 72 + up, 2.5, 0.95)
    song.low.note(song.at(2), 36, 2, 0.95)
    song.mixed()
    return song


def tuning():
    """The noise between two stations: hiss, a whistle that falls, and a bit of somebody else."""
    count = nice(int(RATE * 0.7))
    t = np.arange(count) / RATE
    rng = np.random.default_rng(76)
    hiss = shape(rng.standard_normal((2, count)), 700, 6000) * (0.6 + 0.4 * np.sin(TAU * 7 * t))
    whistle = np.sin(TAU * np.cumsum(2600 * np.exp(-3.5 * t) + 260 + 60 * np.sin(TAU * 11 * t)) / RATE)
    return (hiss * 0.3 + whistle * 0.35) * np.clip(np.minimum(t * 60, (0.62 - t) * 20), 0, 1)


JOBS = [
    ("rolando", "Rolando en la Avenida", "Los Hijos del Adobe", rolando),
    ("domingo", "Domingo Sin Luz", "Cemento y Flor", domingo),
    ("micro", "El Último Micro", "Tinaco Vacío", micro),
    ("chamarra", "Chamarra de Mezclilla", "Los Hijos del Adobe", chamarra),
    ("pogo", "Pogo en la Azotea", "Perras Flacas", pogo),
    ("caracol", "Caracol de Cemento", "Tezontle Eléctrico", caracol),
    ("tamalera", "La Tamalera", "Orquesta Diablito Rojo", tamalera),
    ("ola", "Ola en el Bordo", "Los Buzos del Canal", ola),
    ("lona", "De la Lona al Concreto", "Cuadrícula Crew", lona),
    ("topes", "Tope Tras Tope", "MC Suspensión", topes),
    ("madrugada", "Madrugada en la Combi", "Lírika de Adobe", madrugada),
    ("gis", "Luz de Gis", "Neón Perdido", gis),
    ("estrobo", "Corazón de Estrobo", "Vértice 3000", estrobo),
    ("cerrada", "Noche en la Cerrada", "Laika Láser", cerrada),
    ("lamina", "Luna de Lámina", "Trío Los de Antes", lamina),
    ("aguacero", "Vals del Primer Aguacero", "Rondalla del Lago", aguacero),
    ("carta", "Carta a la Colonia", "Trío Los de Antes", carta),
    ("agua", "El Corrido del Agua", "Los Hermanos Tezontle", agua),
    ("redova", "Redova del Bordo", "Dueto Polvo y Paja", redova),
    ("acordeon", "Me Traje el Acordeón", "Conjunto Recién Llegados", acordeon),
    ("tuning", "Between two stations", "", tuning),
    ("jingle_banqueta", "Banqueta 88", "", lambda: sign("song_station_banqueta", 71, sign_rock)),
    ("jingle_azotea", "Azotea Libre 101", "", lambda: sign("song_station_azotea", 72, sign_punk)),
    ("jingle_barda", "La Barda 104", "", lambda: sign("song_station_barda", 73, sign_rap)),
    ("jingle_estrobo", "Estrobo 92", "", lambda: sign("song_station_estrobo", 74, sign_energy)),
    ("jingle_comadre", "Radio Comadre", "", lambda: sign("song_station_comadre", 75, sign_bolero)),
    ("jingle_fuelle", "La del Fuelle 97", "", lambda: sign("song_station_fuelle", 76, sign_norteno)),
]


def one(name):
    return save(next(job for job in JOBS if job[0] == name), 1.5, "make_stations.py", -16.5)


if __name__ == "__main__":
    wanted = [job[0] for job in JOBS if len(sys.argv) < 2 or job[0] in sys.argv[1:]]
    with ProcessPoolExecutor(3) as pool:
        for text in pool.map(one, wanted):
            print(text, flush=True)
