#!/usr/bin/env python3
"""Speak the lines of the radio hosts, the story, the passengers and the songs.

The text comes from game/data/i18n/strings.csv (the Spanish column). After correcting a line
there, run this again and the voice says the new words.

The voices are Chatterbox Multilingual, in its version for Mexican and Latin American Spanish
(Resemble AI, MIT license). Everybody in the game has a voice of their own, which nobody has in real
life: design_voices.py invented it from the description in cast.json, and the sample of it is in
tools/audio/cast. These are computer voices. Only the finished sound files are in the game.

Like in a studio, there are several takes of every line. A speech recognizer (Whisper, small)
listens to them, and the clearest one stays.

Setup: a Python environment with tools/audio/requirements.txt, and ffmpeg.
Run:   python3 tools/audio/make_voices.py MODELS [part of a key ...]
MODELS is a folder with the files that docs/ASSETS.md names.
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
LYRICS = Path(__file__).resolve().parent / "lyrics.json"
PEOPLE_OUT = ROOT / "game/assets/audio/voices"
SHOUTS_OUT = Path(__file__).resolve().parent / "shouts"

# How to say things that are not written the way they sound.
NUMBERS = {"57": "cincuenta y siete", "88": "ochenta y ocho", "101": "ciento uno", "104": "ciento cuatro", "92": "noventa y dos", "97": "noventa y siete", "1210": "mil doscientos diez", "3000": "tres mil", "1857": "mil ochocientos cincuenta y siete"}
SAY = [("1a ", "primera "), ("2a ", "segunda "), ("3a ", "tercera "), ("«", ""), ("»", ""), ("MC ", "eme ce "), ("slam", "eslam"), ("fanzines", "fánsins"), ("Crew", "Cru"), ("Lírika", "Lírica"), ("high energy", "jai énerlli"), ("manche", "manche"), ("Ámonos", "Ámonos"), ("Strike", "Estráic"), ("Mamááá", "Mamáaa"), ("...", ",")]

# Over the drums of the songs, and for the jingle.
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
CAST = json.loads((Path(__file__).resolve().parent / "cast.json").read_text(encoding="utf8"))["voices"]
SAMPLES = Path(__file__).resolve().parent / "cast"
HOSTS = {"polvareda": "bafles", "banqueta": "grenas", "azotea": "chinche", "barda": "tope", "estrobo": "laser", "comadre": "chayo", "fuelle": "chuy"}
# The names in lyrics.json. "gang" is a crowd.
SINGERS = {"rockero": "grenas", "punk": "chinche", "rapero": "tope", "rapera": "trini", "reina": "laser", "dona": "chayo", "norteno": "chuy", "gang": "hombre"}
PASSENGERS = ("hombre", "mujer", "don", "dona")
# Loudness of every line, in LUFS.
LOUD = -15.0
REACTIONS = ("LINE_NEAR", "LINE_DRIFT", "LINE_CRASH", "LINE_SHORTCUT", "LINE_HURRY", "LINE_LATE", "LINE_FAST", "LINE_BYE", "LINE_FLY", "LINE_HIT", "LINE_WISH_DONE", "LINE_TIANGUIS",
             "LINE_RAIN", "LINE_FLOOD", "LINE_SPLASH")

# A microphone, a bit of saturation, and a steady level.
CLEAN = "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse"
HOST = "aresample=44100,highpass=f=80,equalizer=f=160:t=q:w=1:g=2.5,equalizer=f=3400:t=q:w=1:g=3,acompressor=threshold=-22dB:ratio=3.5:attack=5:release=110:makeup=5dB,aecho=0.85:0.5:120:0.1,alimiter=limit=0.85:level=false,apad=pad_dur=0.25"
SHOUT = "aresample=44100,highpass=f=130,equalizer=f=2800:t=q:w=1:g=4,acompressor=threshold=-24dB:ratio=5:attack=3:release=90:makeup=8dB,aecho=0.8:0.5:95|180:0.2|0.1,alimiter=limit=0.9:level=false"
# The same treatment without the echo, and one for an old kitchen radio.
STUDIO = "aresample=44100,highpass=f=85,equalizer=f=170:t=q:w=1:g=2,equalizer=f=3200:t=q:w=1:g=3,acompressor=threshold=-22dB:ratio=3.5:attack=5:release=110:makeup=5dB,alimiter=limit=0.85:level=false,apad=pad_dur=0.15"
KITCHEN = STUDIO + ",highpass=f=240,lowpass=f=5000"
CROWD = "aresample=44100,highpass=f=200,chorus=0.7:0.9:35|55|80|110:0.6|0.6|0.5|0.4:0.4|0.7|0.5|0.6:2|2.6|1.7|3,acompressor=threshold=-24dB:ratio=5:attack=3:release=80:makeup=8dB"
# A loudspeaker on the roof of a combi.
HORN = "aresample=32000,highpass=f=420,lowpass=f=3600,equalizer=f=1700:t=q:w=1:g=8,acompressor=threshold=-28dB:ratio=8:attack=2:release=60:makeup=10dB,aecho=0.8:0.5:85|190:0.3|0.16,alimiter=limit=0.88:level=false"
PERSON = "aresample=32000,highpass=f=110,equalizer=f=3000:t=q:w=1:g=2.5,acompressor=threshold=-22dB:ratio=3:attack=5:release=100:makeup=5dB,alimiter=limit=0.88:level=false"


def lines():
    with open(TEXT, encoding="utf8") as f:
        return {row[0]: row[1] for row in csv.reader(f) if len(row) > 1}


def story_lines():
    """Every line of the story, and the voice of who says it."""
    found, people = {}, {}
    for path in sorted(STORY.glob("act*.json")):
        act = json.loads(path.read_text(encoding="utf8"))
        # Act 2 also uses the people of act 1.
        people.update(act["people"])
        for mission in act["missions"]:
            lines = [*mission["intro"], *mission["outro"], mission["lose"]]
            for step in mission["steps"]:
                lines += step.get("lines", []) + step.get("shouts", [])
                if "runner" in step:
                    found[step["runner"]["shout"]] = step["runner"]["voice"]
            found.update({key: people[who]["voice"][0] for who, key in lines})
    return found


def spoken(text):
    for written, said in SAY:
        text = text.replace(written, said)
    text = re.sub(r"\d+", lambda found: NUMBERS.get(found[0], found[0]), text)
    return re.sub(r'[·"]', "", text)


class Studio:
    """The engine, with all the voices of the cast."""

    def __init__(self, models):
        import torch
        from safetensors.torch import load_file
        from chatterbox import mtl_tts as code
        from chatterbox.models.t3 import T3
        torch.set_num_threads(int(os.environ.get("OMP_NUM_THREADS", 4)))
        self.torch, folder = torch, models / "cb"
        ear, talker, sound = code.VoiceEncoder(), T3(code.T3Config.multilingual()), code.S3Gen()
        ear.load_state_dict(torch.load(folder / "ve.pt", map_location="cpu", weights_only=True))
        talker.load_state_dict(load_file(folder / "t3_es_mx_latam.safetensors"))
        sound.load_state_dict(load_file(folder / "s3gen_v3.safetensors"), strict=False)
        words = code.MTLTokenizer(str(folder / "grapheme_mtl_merged_expanded_v1.json"))
        self.engine = code.ChatterboxMultilingualTTS(talker.eval(), sound.eval(), ear.eval(), words, "cpu")
        # Small numbers for the words and half ones for the sound: ten times faster, and it sounds the same.
        torch.ao.quantization.quantize_dynamic(talker.tfmr, {torch.nn.Linear}, dtype=torch.qint8, inplace=True)
        draw = sound.flow.inference

        def fast(*what, **how):
            with torch.autocast("cpu", dtype=torch.bfloat16):
                done = draw(*what, **how)
            return done[0].float(), *done[1:]

        sound.flow.inference = fast
        # Six seconds of the sample are enough to keep the color of the voice.
        self.engine.DEC_COND_LEN = 6 * self.engine.sr
        self.known = {}

    def say(self, name, text, path, take):
        life = CAST[name]["life"]
        if name not in self.known:
            self.engine.prepare_conditionals(str(SAMPLES / f"{name}.ogg"), exaggeration=life)
            self.known[name] = self.engine.conds
        self.engine.conds = self.known[name]
        # The same line always sounds the same. The later takes are calmer.
        self.torch.manual_seed(sum(map(ord, name + text)) + take * 7919)
        wild, steady, warm = ((0.0, 0.5, 0.8), (-0.05, 0.5, 0.75), (-0.1, 0.45, 0.7), (-0.15, 0.6, 0.65), (-0.25, 0.4, 0.6), (-0.3, 0.5, 0.55))[take]
        sound = self.engine.generate(text, language_id="es", exaggeration=max(life + wild, 0.25), cfg_weight=steady, temperature=warm)[0].numpy()
        with wave.open(str(path), "wb") as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(self.engine.sr)
            f.writeframes((np.clip(sound, -1, 1) * 32767).astype("<i2").tobytes())


class Actor:
    def __init__(self, studio, name):
        self.studio, self.name = studio, name

    def say(self, text, path, take):
        self.studio.say(self.name, text, path, take)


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
    text = re.sub(r"\d+", lambda found: NUMBERS.get(found[0], found[0]), re.sub("[^a-z0-9 ]", "", text))
    return text.replace("estraic", "strike")


def record(who, text, target, effect, ear, takes=4):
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
            # Now and then the engine goes on after the last word.
            with wave.open(str(clean)) as f:
                late = f.getnframes() / f.getframerate() - len(text) / 8.0 - 1.6
            points -= max(late, 0.0) * 0.2
            if points > best:
                best, heard = points, words
                target.write_bytes(done.read_bytes())
            if best > 0.93:
                break
    print(f"{best:.2f} take {take + 1} {target.stem} | {text} | {heard}", flush=True)


def main():
    models = Path(sys.argv[1])
    wanted = sys.argv[2:]
    text = lines()
    jobs = []
    studio, ear = (None, None) if os.environ.get("LIST") else (Studio(models), Ear(models))
    cast = {name: Actor(studio, name) for name in CAST}
    for name, words in SHOUTS.items():
        jobs.append((cast["bafles"], words, SHOUTS_OUT / f"{name}.wav", SHOUT))
    for name, song in json.loads(LYRICS.read_text(encoding="utf8"))["songs"].items():
        for number, words in song["lines"].items():
            singer = song.get("voices", {}).get(number, song["voice"])
            jobs.append((cast[SINGERS[singer]], words, SHOUTS_OUT / ("_".join(part for part in ("song", name, number) if part) + ".wav"), CROWD if singer == "gang" else STUDIO))
    # The one on the stage greets every colonia that takes part in the baile.
    colonias = json.loads((ROOT / "game/data/world/neza/colonias.json").read_text(encoding="utf8"))["colonias"]
    for number, colonia in enumerate(colonias):
        jobs.append((cast["rolas"], text[f"BAILE_SALUDO_{number % 3 + 1}"] % colonia["name"], PEOPLE_OUT / f"saludo_{colonia['id']}.ogg", SHOUT))
    for key, name in story_lines().items():
        effect = HORN if name == "parlante" else STUDIO if name in HOSTS.values() else PERSON
        jobs.append((cast[name], text[key], PEOPLE_OUT / f"{key.lower()}_{name}.ogg", effect))
    riders = json.loads((ROOT / "game/data/fares/fares.json").read_text(encoding="utf8"))["voices"]
    for key, words in text.items():
        if match := re.fullmatch(r"RADIO_([A-Z]+)_(LINE|SONG)_\d+", key):
            station = match[1].lower()
            jobs.append((cast[HOSTS[station]], words, HOST_OUT / f"{key.lower()}.ogg", {"comadre": KITCHEN, "polvareda": HOST}.get(station, STUDIO)))
        elif key.startswith("DJ_"):
            # El Rolas greets the passenger and the crew through the speakers on the roof.
            jobs.append((cast["rolas"], words, PEOPLE_OUT / f"{key.lower()}.ogg", SHOUT))
        elif key.startswith(REACTIONS):
            # Some lines belong to one passenger.
            kind = key.lower().rsplit("_", 2)[1]
            for name in [riders[kind][0]] if key.startswith("LINE_BYE") and kind in riders else PASSENGERS:
                jobs.append((cast[name], words, PEOPLE_OUT / f"{key.lower()}_{name}.ogg", PERSON))
    jobs = [job for job in jobs if not wanted or any(part.lower() in job[2].stem for part in wanted)]
    # One voice after the other.
    jobs.sort(key=lambda job: (job[0].name, job[2].stem))
    if os.environ.get("MISSING"):
        jobs = [job for job in jobs if not job[2].exists()]
    if os.environ.get("LIST"):
        for who, words, target, _ in jobs:
            print(who.name, target.stem, words, sep="\t")
        return
    # "_don" asks for all the lines of Don, "shout" for all the shouts.
    # To share the work between several programs: PART=0/4, PART=1/4 and so on.
    part, parts = map(int, os.environ.get("PART", "0/1").split("/"))
    for who, words, target, effect in jobs[part::parts]:
        record(who, words, target, effect, ear)


if __name__ == "__main__":
    main()
