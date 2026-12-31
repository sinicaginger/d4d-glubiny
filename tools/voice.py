#!/usr/bin/env python3
"""ГОЛОС ГЕРОЯ: собирает sounds/stock/voice из набора RPG Voice Starter Pack (автор Cici Fyre, CC0).
  python3 tools/voice.py <папка набора, где лежат Type 1, Type 2, Type 3>      нужны ffmpeg и numpy
Тишина по краям срезана, громкость всех вскриков одинаковая. Свой голос: sounds/voice/attack.wav, jump.wav, hurt.wav, heal.wav
(варианты — attack_2.wav…), он важнее этих."""
import subprocess, sys, wave
from pathlib import Path
import numpy as np

OUT = Path(__file__).resolve().parent.parent / "sounds" / "stock" / "voice"
SR = 44100
KINDS = {"attack": "attack", "jump": "jump", "damaged": "hurt", "healed": "heal"}
LOUD = 0.22     # громкость самого громкого места (в среднем за 23 мс)

def read(p: Path) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(p), "-af", "highpass=f=90", "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(float)

def tidy(x: np.ndarray) -> np.ndarray:
    n = 1024
    e = np.array([np.sqrt(np.mean(x[i:i + n] ** 2)) for i in range(0, max(1, len(x) - n), n // 4)])
    on = np.nonzero(e > e.max() * 0.03)[0]
    x = x[max(0, on[0] * n // 4 - 200): on[-1] * n // 4 + n + 1500].copy()
    x *= LOUD / e.max()
    top = np.abs(x).max()
    if top > 0.9:
        x *= 0.9 / top
    a, b = 130, min(1500, len(x) // 3)
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.cos(np.linspace(0, np.pi / 2, b))
    return x

def main() -> None:
    src = Path(sys.argv[1])
    for t in (1, 2, 3):
        (OUT / str(t)).mkdir(parents=True, exist_ok=True)
        for a, b in KINDS.items():
            for i in (1, 2, 3):
                x = tidy(read(src / f"Type {t}" / f"{a}{i}.wav"))
                with wave.open(str(OUT / str(t) / f"{b}_{i}.wav"), "wb") as w:
                    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
                    w.writeframes((x * 32767).astype("<i2").tobytes())
                print(t, b, i, "%.2f с" % (len(x) / SR), "пик %.2f" % np.abs(x).max())

main()
