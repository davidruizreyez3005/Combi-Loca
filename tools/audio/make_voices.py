#!/usr/bin/env python3
"""Speak the lines of the radio hosts, the story, the passengers and the songs.

The text comes from game/data/i18n/strings.csv (the Spanish column). After correcting a line
there, run this again and the voice says the new words.

The voices are Chatterbox Multilingual, in its version for Mexican and Latin American Spanish
(Resemble AI, MIT license). Everybody in the game has a voice of their own, which nobody has in real
life: design_voices.py invented it from the description in cast.json, and the sample of it is in
tools/audio/cast. Most of them follow a guide for the Mexican accent, see tools/audio/guides. These are
computer voices. Only the finished sound files are in the game.

Like in a studio, there are several takes of every line. A speech recognizer (Whisper, small)
listens to them, and the clearest one stays.

Setup: a Python environment with tools/audio/requirements.txt, and ffmpeg.
Run:   python3 tools/audio/make_voices.py MODELS [part of a key ...]
MODELS is a folder with the files that docs/ASSETS.md names. For all the lines use
MISSING=1 LIMIT=50 until it says "all done". AGAIN=1 repeats lines that are hard to understand,
and HURRY=1 the lines of a song that are too long.
"""
import csv
import ctypes
import difflib
import gc
import json
import multiprocessing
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
GUIDES = Path(__file__).resolve().parent / "guides"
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
# A verse has no time for pauses between its words.
TIGHT = "silenceremove=stop_periods=-1:stop_duration=0.09:stop_threshold=-36dB,"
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
    # The engine does not know the opening marks, and babbles when it sees one.
    return re.sub(r'[·"¡¿]', "", text)


def pause(path):
    """Where the sample can end, in seconds: in the longest silence between second 3.5 and 6. When it ends
    in the middle of a word, the engine says the rest of that word before every line."""
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(path), "-f", "f32le", "-ac", "1", "-ar", "16000", "-"], check=True, capture_output=True).stdout
    sound = np.frombuffer(raw, np.float32)
    # The mean of 0.16 s, every 0.01 s.
    level = np.convolve(sound ** 2, np.ones(2560) / 2560, "same")[::160]
    part = level[350:600]
    return 3.5 + int(np.argmin(part)) / 100 if len(level) > 600 else len(sound) / 16000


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
        # "assign" uses the numbers right in the file, so several programs share them in the memory.
        talker.load_state_dict(load_file(folder / "t3_es_mx_latam.safetensors"), assign=True)
        sound.load_state_dict(load_file(folder / "s3gen_v3.safetensors"), strict=False, assign=True)
        words = code.MTLTokenizer(str(folder / "grapheme_mtl_merged_expanded_v1.json"))
        self.engine = code.ChatterboxMultilingualTTS(talker.eval(), sound.eval(), ear.eval(), words, "cpu")
        # Half precision (bfloat16) speaks as well as full precision. It is faster on a processor that
        # knows it, and much slower on one that does not. Eight bit numbers are faster still, but they
        # swallow sounds and make up words: do not use them.
        info = Path("/proc/cpuinfo")
        if info.exists() and re.search("avx512_bf16|amx_bf16", info.read_text()):
            self.halve(talker, sound)
        self.known = {}

    def halve(self, talker, sound):
        torch = self.torch
        model = talker.tfmr.to(torch.bfloat16)
        think = model.forward

        def half(*what, **how):
            done = think(*what, **{**how, "inputs_embeds": how["inputs_embeds"].to(torch.bfloat16)})
            done.last_hidden_state = done.last_hidden_state.float()
            if done.hidden_states is not None:
                done.hidden_states = tuple(state.float() for state in done.hidden_states)
            return done

        model.forward = half
        draw = sound.flow.inference

        def fast(*what, **how):
            with torch.autocast("cpu", dtype=torch.bfloat16):
                done = draw(*what, **how)
            return done[0].float(), *done[1:]

        sound.flow.inference = fast

    def example(self, path, life):
        with tempfile.NamedTemporaryFile(suffix=".wav") as short:
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(path), "-f", "wav", "-ac", "1", "-ar", "24000", "-af", f"atrim=end={pause(path):.2f},apad=pad_dur=0.3", short.name], check=True)
            self.engine.prepare_conditionals(short.name, exaggeration=life)
        return self.engine.conds

    def say(self, name, text, path, take):
        life = CAST[name]["life"]
        if name not in self.known:
            # The engine has two halves. The first one decides how the words are spoken, and takes the
            # accent from its example. The second one makes the sound of the voice. So everybody can
            # speak like in Mexico and still have a voice of their own.
            voice = self.example(SAMPLES / f"{name}.ogg", life)
            if "guide" in CAST[name]:
                voice.t3 = self.example(GUIDES / f"{CAST[name]['guide']}.ogg", life).t3
            self.known[name] = voice
        self.engine.conds = self.known[name]
        # The engine forgets to take away its listeners after each line, and they eat the memory.
        for layer in self.engine.t3.tfmr.layers:
            layer.self_attn._forward_hooks.clear()
        # The same line always sounds the same. The later takes are calmer.
        self.torch.manual_seed(sum(map(ord, name + text)) + take * 7919)
        wild, steady, warm = ((0.0, 0.5, 0.65), (-0.1, 0.5, 0.55), (-0.15, 0.6, 0.5), (-0.2, 0.5, 0.6), (-0.3, 0.5, 0.5), (0.0, 0.4, 0.55), (-0.2, 0.7, 0.5), (-0.1, 0.5, 0.7))[take]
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


def listen(folder, wire):
    """The speech recognizer, in a program of its own: next to the engine both are three times slower."""
    from faster_whisper import WhisperModel
    model = WhisperModel("small", device="cpu", compute_type="int8", cpu_threads=2, download_root=str(folder / "whisper"))
    while True:
        path = wire.recv()
        raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(path), "-f", "f32le", "-ac", "1", "-ar", "16000", "-"], check=True, capture_output=True).stdout
        parts, _ = model.transcribe(np.frombuffer(raw, np.float32), language="es", beam_size=1, temperature=0.0)
        wire.send(" ".join(part.text.strip() for part in parts))


class Ear:
    """Writes down what it hears, and says how close that is to the text. From 0 to 1."""

    def __init__(self, folder):
        start = multiprocessing.get_context("spawn")
        self.wire, other = start.Pipe()
        start.Process(target=listen, args=(folder, other), daemon=True).start()

    def score(self, path, text):
        self.wire.send(path)
        heard = self.wire.recv()
        return difflib.SequenceMatcher(None, plain(text), plain(heard)).ratio(), heard


def plain(text):
    text = "".join(c for c in unicodedata.normalize("NFD", text.lower()) if unicodedata.category(c) != "Mn")
    text = re.sub(r"\d+", lambda found: NUMBERS.get(found[0], found[0]), re.sub("[^a-z0-9 ]", "", text))
    return text.replace("estraic", "strike")


def record(who, text, target, effect, ear, takes=range(3), hurry=False):
    target.parent.mkdir(parents=True, exist_ok=True)
    # A second session only counts when it is better than the first.
    best, heard = ear.score(target, text) if target.exists() and takes[0] and not hurry else (-1.0, "")
    if best > 0.9:
        return
    with tempfile.TemporaryDirectory() as folder:
        raw, clean, done = Path(folder) / "raw.wav", Path(folder) / "clean.wav", Path(folder) / f"done{target.suffix}"
        for take in takes:
            try:
                who.say(spoken(text), raw, take)
            except IndexError:
                # It did not stop talking.
                continue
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
            if hurry:
                # Of the takes that one understands, the fastest.
                with wave.open(str(clean)) as f:
                    points = min(points, 0.86) - f.getnframes() / f.getframerate() * 0.01 if points > 0.8 else points - 1
            if points > best:
                best, heard = points, words
                target.write_bytes(done.read_bytes())
            if best > 0.9:
                break
    print(f"{best:.2f} take {take + 1} {target.stem} | {text} | {heard}", flush=True)


def main():
    models = Path(sys.argv[1])
    wanted = sys.argv[2:]
    text = lines()
    jobs = []
    cast = {name: Actor(None, name) for name in CAST}
    for name, words in SHOUTS.items():
        jobs.append((cast["bafles"], words, SHOUTS_OUT / f"{name}.wav", SHOUT))
    for name, song in json.loads(LYRICS.read_text(encoding="utf8"))["songs"].items():
        for number, words in song["lines"].items():
            singer = song.get("voices", {}).get(number, song["voice"])
            jobs.append((cast[SINGERS[singer]], words, SHOUTS_OUT / ("_".join(part for part in ("song", name, number) if part) + ".wav"), TIGHT + (CROWD if singer == "gang" else STUDIO)))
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
    if os.environ.get("LIST"):
        for who, words, target, _ in jobs:
            print(who.name, target.stem, words, sep="\t")
        return
    # "_don" asks for all the lines of Don, "shout" for all the shouts.
    # To share the work between several programs: PART=0/2 and PART=1/2.
    part, parts = map(int, os.environ.get("PART", "0/1").split("/"))
    jobs = jobs[part::parts]
    # To go on after a break. The engine leaks memory, so for all the lines start it again every
    # 50 lines: MISSING=1 LIMIT=50. It says "all done" when nothing is left.
    if os.environ.get("MISSING"):
        jobs = [job for job in jobs if not job[2].exists()]
    if not jobs:
        print("all done")
        return
    studio, ear = Studio(models), Ear(models)
    for who, words, target, effect in jobs[:int(os.environ.get("LIMIT", len(jobs)))]:
        who.studio = studio
        # AGAIN=1 is a second and calmer session for the lines that are hard to understand.
        # HURRY=1 looks for a fast take, for the lines of a song that make_stations.py calls too long.
        hurry = "HURRY" in os.environ
        record(who, words, target, effect, ear, range(8) if hurry else range(3, 8) if "AGAIN" in os.environ else range(3), hurry)
        gc.collect()
        ctypes.CDLL(None).malloc_trim(0)


if __name__ == "__main__":
    main()
