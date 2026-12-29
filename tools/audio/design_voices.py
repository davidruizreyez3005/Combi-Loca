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


def measure(sound, rate):
    """The usual pitch in Hz, and how clear the voice is: 1 is a pure tone, below 0.6 it whispers or growls."""
    sound = librosa.resample(sound, orig_sr=rate, target_sr=16000)
    frames = librosa.util.frame(sound, frame_length=800, hop_length=320).T
    power = (frames ** 2).mean(axis=1)
    frames = frames[power > np.percentile(power, 95) * 0.05]
    window = np.hanning(800)
    # The sound compared with itself a little later. A voice repeats itself at its pitch.
    same = np.fft.irfft(np.abs(np.fft.rfft((frames - frames.mean(axis=1, keepdims=True)) * window, 4096)) ** 2)[:, :800]
    same = same / same[:, :1] / (np.fft.irfft(np.abs(np.fft.rfft(window, 4096)) ** 2)[:800] / np.sum(window ** 2) + 1e-9)
    late = same[:, 40:230]
    return float(np.median(16000 / (late.argmax(axis=1) + 40))), float(np.median(late.max(axis=1)))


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
                (pitch, clear), long = measure(sound, rate), len(sound) / rate
                # Outside of the range, in twelfths of an octave.
                off = 12 * abs(np.log2(np.clip(pitch, low, high) / pitch)) + (100 if long > 13 else 0) + (50 if clear < 0.6 else 0)
                tries.append((off, abs(np.log2(pitch / (low * high) ** 0.5)), pitch, long, sound, clear))
            best = min(tries + ([best] if best else []), key=lambda each: each[:2])
            print(f"{name}: {', '.join(f'{each[2]:.0f} Hz {each[3]:.1f} s clear {each[5]:.2f}' for each in tries)}, wanted {low}-{high}, made in {time.time() - start:.0f} s", flush=True)
            if best[0] < 1:
                break
        with tempfile.NamedTemporaryFile(suffix=".wav") as raw:
            soundfile.write(raw.name, best[4], rate)
            # A little too high or too low: like a tape at another speed, and then the old tempo again.
            turn = np.clip(np.clip(best[2], low, high) / best[2], 0.78, 1.28)
            tape = f"asetrate={int(rate * turn)},aresample={rate},atempo={1 / turn:.4f}"
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", raw.name, "-af", tape, "-c:a", "libvorbis", "-q:a", "6", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(target)], check=True)
        print(f"{name} speaks at {best[2] * turn:.0f} Hz", flush=True)


main()
