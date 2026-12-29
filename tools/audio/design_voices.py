#!/usr/bin/env python3
"""Invent the voices of the cast (cast.json) from a description in words.

It uses Qwen3-TTS VoiceDesign (Apache License 2.0). Nobody's voice is copied: the model makes up a
speaker that fits the description. It makes three tries at once and measures how high they speak,
because a deep voice sometimes comes out high. The try that fits best goes to tools/audio/cast/.
A voice that is already there is not made again, so nobody changes their voice by accident.

Setup: a Python environment with torch, qwen-tts and librosa, ffmpeg, and the folder of the model
Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign.
Run:   python design_voices.py MODEL_FOLDER [name ...]
"""
import json
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import librosa
import numpy as np
import soundfile
import torch
from qwen_tts import Qwen3TTSModel

HERE = Path(__file__).resolve().parent
TRIES = 3


def height(sound, rate):
    """The usual pitch, in Hz."""
    found = librosa.pyin(librosa.resample(sound, orig_sr=rate, target_sr=16000), fmin=60, fmax=500, sr=16000, frame_length=1024, hop_length=320)[0]
    return float(np.nanmedian(found))


def main():
    cast = json.loads((HERE / "cast.json").read_text(encoding="utf8"))["voices"]
    engine = Qwen3TTSModel.from_pretrained(sys.argv[1], device_map="cpu", dtype=torch.bfloat16)
    (HERE / "cast").mkdir(exist_ok=True)
    for name, voice in cast.items():
        target = HERE / "cast" / f"{name}.ogg"
        if target.exists() or (sys.argv[2:] and name not in sys.argv[2:]):
            continue
        low, high = voice["pitch"]
        best = None
        for again in range(3):
            start = time.time()
            torch.manual_seed(sum(map(ord, name)) + 77 * again)
            # Sometimes a voice does not stop. 12.5 steps are one second.
            sounds, rate = engine.generate_voice_design(text=[voice["sample"]] * TRIES, language=["Spanish"] * TRIES, instruct=[voice["describe"]] * TRIES, max_new_tokens=170)
            tries = []
            for sound in sounds:
                pitch, long = height(sound, rate), len(sound) / rate
                # Outside of the range, in twelfths of an octave.
                off = 12 * abs(np.log2(np.clip(pitch, low, high) / pitch)) + (100 if long > 13 else 0)
                tries.append((off, abs(np.log2(pitch / (low * high) ** 0.5)), pitch, long, sound))
            best = min(tries + ([best] if best else []), key=lambda each: each[:2])
            print(f"{name}: {', '.join(f'{each[2]:.0f} Hz {each[3]:.1f} s' for each in tries)}, wanted {low}-{high}, made in {time.time() - start:.0f} s", flush=True)
            if best[0] < 1:
                break
        with tempfile.NamedTemporaryFile(suffix=".wav") as raw:
            soundfile.write(raw.name, best[4], rate)
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", raw.name, "-c:a", "libvorbis", "-q:a", "6", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(target)], check=True)
        print(f"{name} speaks at {best[2]:.0f} Hz", flush=True)


main()
