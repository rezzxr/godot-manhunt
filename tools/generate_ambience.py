#!/usr/bin/env python3
"""Procedural 60-second rain/thunder ambience for the St. Jude courtyard."""
from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "audio" / "night_ambience.wav"
RATE = 22050
SECONDS = 60
rng = np.random.default_rng(20061031)
n = RATE * SECONDS
t = np.arange(n, dtype=np.float32) / RATE

# filtered rain hiss
white = rng.standard_normal(n).astype(np.float32)
kernel = np.exp(-np.arange(90) / 18.0).astype(np.float32)
kernel /= kernel.sum()
rain = np.convolve(white, kernel, mode="same")
rain = rain * 0.55 + np.convolve(rng.standard_normal(n).astype(np.float32),
                                 np.ones(5) / 5.0, mode="same") * 0.2
rain *= 0.65 + 0.35 * np.sin(2 * math.pi * 0.07 * t) ** 2

# low wind bed
wind = np.sin(2 * math.pi * 0.045 * t + 0.8) * 0.06
wind += np.sin(2 * math.pi * 0.021 * t + 2.1) * 0.04

# thunder rumbles
thunder = np.zeros(n, dtype=np.float32)
for start, gain in ((3.8, 1.0), (19.4, 0.7), (41.2, 0.9)):
    length = int(RATE * 7.0)
    idx = np.arange(length, dtype=np.float32) / RATE
    env = np.exp(-idx * 0.55) * (1 - np.exp(-idx * 12.0))
    rumble = rng.standard_normal(length).astype(np.float32)
    rumble = np.convolve(rumble, np.exp(-np.arange(800) / 140.0).astype(np.float32),
                         mode="same")
    rumble /= max(np.abs(rumble).max(), 1e-6)
    boom = np.sin(2 * math.pi * (28 + 8 * np.exp(-idx * 2)) * idx) * env * 0.7
    sig = (rumble * 0.6 + boom) * env * gain
    s = int(start * RATE)
    e = min(n, s + length)
    thunder[s:e] += sig[:e - s] * 0.45

mix = rain * 0.5 + wind + thunder
mix = np.tanh(mix * 1.4)
mix *= 0.72 / max(np.abs(mix).max(), 1e-6)
pcm = np.int16(np.clip(mix, -1, 1) * 32767)
OUT.parent.mkdir(parents=True, exist_ok=True)
with wave.open(str(OUT), "wb") as wf:
    wf.setnchannels(1)
    wf.setsampwidth(2)
    wf.setframerate(RATE)
    wf.writeframes(pcm.tobytes())
print(f"WROTE {OUT.relative_to(ROOT)} {OUT.stat().st_size} bytes")
