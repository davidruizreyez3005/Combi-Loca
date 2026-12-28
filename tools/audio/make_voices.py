#!/usr/bin/env python3
"""Speak the lines of the radio host and the reactions of the passengers.

The text comes from game/data/i18n/strings.csv (the Spanish column). After correcting a line
there, run this again and the voice says the new words.

Voices:
  - The radio host: Piper voice es_MX-ald-medium, trained on recordings that a Mexican
    speaker gave to the public domain (dataset "Ald Mexican Spanish", Unlicense).
  - The passengers: Kokoro-82M, voices ef_dora and em_alex (Apache License 2.0).
Both are computer voices. Only the finished sound files are in the game.

Like in a studio, there are several takes of every line. A speech recognizer (Whisper, small)
listens to them, and the clearest one stays.

Setup: pip install -r tools/audio/requirements.txt, and ffmpeg.
Run:   python3 tools/audio/make_voices.py MODELS [part of a key ...]
MODELS is a folder with es_MX-ald-medium.onnx, its .json, kokoro.onnx, ef_dora.bin and em_alex.bin. The
addresses are in docs/ASSETS.md.
"""
import csv
import difflib
import json
import os
import re
import subprocess
import sys
import tempfile
import unicodedata
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
TEXT = ROOT / "game/data/i18n/strings.csv"
HOST_OUT = ROOT / "game/assets/audio/radio/voice"
STORY = ROOT / "game/data/story"
PEOPLE_OUT = ROOT / "game/assets/audio/voices"
SHOUTS_OUT = Path(__file__).resolve().parent / "shouts"

# How to say things that are not written the way they sound.
SAY = [("57", "cincuenta y siete"), ("manche", "manche"), ("Ámonos", "Ámonos"), ("Strike", "Estráic"), ("Mamááá", "Mamáaa"), ("...", ",")]

# Over the drums of the songs, and for the jingle. Nobody needs to read these.
OWN = {"line_bye_abuelita": "f", "line_bye_mama": "f", "line_bye_quinceanera": "f", "line_bye_tamalero": "m", "line_bye_sonidero": "m", "line_bye_luchador": "m"}
SHOUTS = {
    "station": "Esta es... ¡La Polvareda cincuenta y siete!",
    "shout_1": "¡Un saludo para toda la banda de Neza!",
    "shout_2": "¡Y arriba la colonia, arriba!",
    "shout_3": "¡Súbale, súbale, hay lugares!",
    "shout_4": "¡Esto sí es cumbia, señores!",
    "shout_5": "¡Que suenen fuerte esos bafles!",
    "shout_6": "¡Esto es puro barrio!",
    "shout_7": "¡Échale sabor, sonidero!",
    "shout_8": "¡Agárrense, que ahí vamos!",
}
# Loudness of every line, in LUFS.
LOUD = -15.0
REACTIONS = ("LINE_NEAR", "LINE_DRIFT", "LINE_CRASH", "LINE_SHORTCUT", "LINE_HURRY", "LINE_LATE", "LINE_FAST", "LINE_BYE", "LINE_FLY", "LINE_HIT", "LINE_WISH_DONE", "LINE_TIANGUIS")

# A microphone, a bit of saturation, and a steady level.
CLEAN = "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse"
HOST = "asetrate={rate}*0.95,aresample=44100,atempo=1.07,highpass=f=110,equalizer=f=170:t=q:w=1:g=4,equalizer=f=3200:t=q:w=1:g=5,acompressor=threshold=-24dB:ratio=5:attack=4:release=90:makeup=7dB,aecho=0.8:0.55:110|220:0.22|0.12,alimiter=limit=0.85:level=false,apad=pad_dur=0.25"
SHOUT = "asetrate={rate}*0.97,aresample=44100,highpass=f=160,equalizer=f=2600:t=q:w=1:g=6,acompressor=threshold=-26dB:ratio=6:attack=3:release=80:makeup=9dB,alimiter=limit=0.9:level=false"
PERSON = "aresample=32000,highpass=f=170,equalizer=f=2800:t=q:w=1:g=5,acompressor=threshold=-24dB:ratio=5:attack=3:release=80:makeup=8dB,alimiter=limit=0.88:level=false"


def lines():
    with open(TEXT, encoding="utf8") as f:
        return {row[0]: row[1] for row in csv.reader(f) if len(row) > 1}


def story_lines():
    """Every line of the story, and whether a woman or a man says it."""
    found = {}
    for path in sorted(STORY.glob("*.json")):
        act = json.loads(path.read_text(encoding="utf8"))
        for mission in act["missions"]:
            lines = [*mission["intro"], *mission["outro"], mission["lose"]]
            for step in mission["steps"]:
                lines += step.get("lines", [])
                if "runner" in step:
                    found[step["runner"]["shout"]] = "m"
            found.update({key: act["people"][who]["voice"][0] for who, key in lines})
    return found


def spoken(text):
    for written, said in SAY:
        text = text.replace(written, said)
    return re.sub(r'[·"]', "", text)


class Host:
    def __init__(self, models):
        from piper import PiperVoice, SynthesisConfig
        self.voice = PiperVoice.load(str(models / "es_MX-ald-medium.onnx"))
        self.config = SynthesisConfig

    def say(self, text, path, take):
        # Every take is different. The later ones are slower and calmer.
        slow, noise = ((0.95, 0.75), (1.0, 0.667), (1.0, 0.6), (1.06, 0.6), (1.1, 0.5), (1.14, 0.45), (1.2, 0.4))[take]
        with wave.open(str(path), "wb") as f:
            self.voice.synthesize_wav(text, f, syn_config=self.config(length_scale=slow, noise_scale=noise, noise_w_scale=0.8 - take * 0.06))


class Passengers:
    def __init__(self, models, name):
        from kokoro_onnx import Kokoro
        table = models / f"{name}_{os.getpid()}.npz"
        np.savez(table, **{name: np.fromfile(models / f"{name}.bin", np.float32).reshape(-1, 1, 256)})
        self.name = name
        self.voice = Kokoro(str(models / "kokoro.onnx"), str(table))

    def say(self, text, path, take):
        sound, rate = self.voice.create(text, voice=self.name, speed=(1.1, 1.0, 1.05, 0.95, 0.9, 1.15, 0.85)[take], lang="es-419")
        sound = np.asarray(sound).reshape(-1)
        with wave.open(str(path), "wb") as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(rate)
            f.writeframes((np.clip(sound, -1, 1) * 32767).astype("<i2").tobytes())


def loudness(path):
    """How loud it is for a person, in LUFS."""
    report = subprocess.run(["ffmpeg", "-nostats", "-i", str(path), "-af", "apad=pad_dur=0.5,ebur128", "-f", "null", "-"], capture_output=True, text=True).stderr
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", report)[-1])


class Ear:
    """Writes down what it hears, and says how close that is to the text. From 0 to 1."""

    def __init__(self, folder):
        from faster_whisper import WhisperModel
        self.model = WhisperModel("small", device="cpu", compute_type="int8", cpu_threads=1, download_root=str(folder / "whisper"))

    def score(self, path, text):
        raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(path), "-f", "f32le", "-ac", "1", "-ar", "16000", "-"], check=True, capture_output=True).stdout
        parts, _ = self.model.transcribe(np.frombuffer(raw, np.float32), language="es", beam_size=1, temperature=0.0)
        heard = " ".join(part.text.strip() for part in parts)
        return difflib.SequenceMatcher(None, plain(text), plain(heard)).ratio(), heard


def plain(text):
    text = "".join(c for c in unicodedata.normalize("NFD", text.lower()) if unicodedata.category(c) != "Mn")
    return re.sub("[^a-z0-9 ]", "", text).replace("57", "cincuenta y siete").replace("estraic", "strike")


def record(who, text, target, effect, ear, takes=7):
    target.parent.mkdir(parents=True, exist_ok=True)
    best, heard = -1.0, ""
    with tempfile.TemporaryDirectory() as folder:
        raw, clean, done = Path(folder) / "raw.wav", Path(folder) / "clean.wav", Path(folder) / f"done{target.suffix}"
        for take in range(takes):
            who.say(spoken(text), raw, take)
            with wave.open(str(raw)) as f:
                rate = f.getframerate()
            # Shouts are wav files for the music tool, the rest goes into the game.
            form = ["-ac", "1"] if target.suffix == ".wav" else ["-ac", "1", "-c:a", "libvorbis", "-q:a", "2", "-fflags", "+bitexact", "-flags:a", "+bitexact"]
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(raw), "-af", CLEAN + "," + effect.format(rate=rate), str(clean)], check=True)
            # All the lines are equally loud, and the limiter catches the peaks.
            gain = LOUD - loudness(clean)
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(clean), "-af", f"volume={gain:.1f}dB,alimiter=limit=0.89:attack=2:release=50:level=false", *form, str(done)], check=True)
            points, words = ear.score(done, text)
            if points > best:
                best, heard = points, words
                target.write_bytes(done.read_bytes())
            if best > 0.96:
                break
    print(f"{best:.2f} take {take + 1} {target.stem} | {text} | {heard}", flush=True)


def main():
    models = Path(sys.argv[1])
    wanted = sys.argv[2:]
    text = lines()
    jobs = []
    host, man, woman, ear = Host(models), Passengers(models, "em_alex"), Passengers(models, "ef_dora"), Ear(models)
    for name, words in SHOUTS.items():
        jobs.append((host, words, SHOUTS_OUT / f"{name}.wav", SHOUT))
    for key, letter in story_lines().items():
        jobs.append(({"m": man, "f": woman}[letter], text[key], PEOPLE_OUT / f"{key.lower()}_{letter}.ogg", PERSON))
    for key, words in text.items():
        if key.startswith(("RADIO_POLVAREDA_LINE", "RADIO_POLVAREDA_SONG")):
            jobs.append((host, words, HOST_OUT / f"{key.lower()}.ogg", HOST))
        elif key.startswith(REACTIONS):
            for who, letter in ((man, "m"), (woman, "f")):
                # Some lines belong to one passenger.
                if OWN.get(key.lower().rsplit("_", 1)[0], letter) == letter:
                    jobs.append((who, words, PEOPLE_OUT / f"{key.lower()}_{letter}.ogg", PERSON))
    jobs = [job for job in jobs if not wanted or any(part.lower() in job[2].stem for part in wanted)]
    # "_m" asks for all the men, "shout" for all the shouts.
    # To share the work between several programs: PART=0/4, PART=1/4 and so on.
    part, parts = map(int, os.environ.get("PART", "0/1").split("/"))
    for who, words, target, effect in jobs[part::parts]:
        record(who, words, target, effect, ear)


if __name__ == "__main__":
    main()
