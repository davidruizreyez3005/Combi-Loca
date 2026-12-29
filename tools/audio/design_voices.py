#!/usr/bin/env python3
"""Invent the voices of the cast (cast.json) from a description in words.

It uses Qwen3-TTS VoiceDesign (Apache License 2.0). Nobody's voice is copied: the model makes up a
speaker that fits the description. There are several tries of each voice, and pick_voices.py or a
person chooses one. The chosen samples stay in tools/audio/cast/, so a voice never changes.

Setup: a Python environment with torch and qwen-tts, and the model Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign.
Run:   python design_voices.py MODEL_FOLDER OUT_FOLDER TRIES [name ...]
"""
import json
import sys
import time
from pathlib import Path

import soundfile
import torch
from qwen_tts import Qwen3TTSModel

CAST = json.loads((Path(__file__).parent / "cast.json").read_text(encoding="utf8"))["voices"]

model, out, tries = sys.argv[1], Path(sys.argv[2]), int(sys.argv[3])
out.mkdir(parents=True, exist_ok=True)
engine = Qwen3TTSModel.from_pretrained(model, device_map="cpu", dtype=torch.bfloat16)
for number in range(tries):
    for name, voice in CAST.items():
        target = out / f"{name}_{number}.wav"
        if target.exists() or (sys.argv[4:] and name not in sys.argv[4:]):
            continue
        start = time.time()
        # Sometimes a voice does not stop. 12.5 steps are one second.
        for again in range(5):
            torch.manual_seed(1000 * number + sum(map(ord, name)) + 77 * again)
            sound, rate = engine.generate_voice_design(text=voice["sample"], language="Spanish", instruct=voice["describe"], max_new_tokens=190)
            if len(sound[0]) / rate < 14.5:
                break
        soundfile.write(target, sound[0], rate)
        print(f"{target.name} {len(sound[0]) / rate:.1f} s, made in {time.time() - start:.0f} s", flush=True)
