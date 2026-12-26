#!/usr/bin/env python3
"""Залы Ледяной короны: sprites/snow_crown/wall.png (высокие гладкие грани синего льда) и floor.png (ледяные плиты, припорошены снегом).
Запуск из корня проекта: python3 tools/snow_crown_textures.py (нужны numpy и Pillow). Всё нарисовано этим кодом, чужих картинок нет.
Одна картинка — одна клетка, 2 × 2 м; края сходятся."""
import os
import numpy as np
from PIL import Image

N = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "sprites", "snow_crown")
Y, X = np.mgrid[0:N, 0:N].astype(np.float32) / N


def noise(cells, seed):
    """Плавный шум, который повторяется без шва."""
    g = np.random.default_rng(seed).random((cells, cells), dtype=np.float32)
    x, y = X * cells, Y * cells
    i, j = x.astype(int), y.astype(int)
    u, v = x - i, y - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    a, b = i % cells, (i + 1) % cells
    c, d = j % cells, (j + 1) % cells
    return (g[c, a] * (1 - u) + g[c, b] * u) * (1 - v) + (g[d, a] * (1 - u) + g[d, b] * u) * v


def fbm(cells, seed, n=4):
    return sum(noise(cells * 2 ** k, seed + k) * 0.5 ** k for k in range(n)) / sum(0.5 ** k for k in range(n))


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, k):
    return a * (1 - k[..., None]) + b * k[..., None]


def save(name, col):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(col, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + ".png"), optimize=True)
    print(name, (col.mean((0, 1)) * 255).astype(int))


DEEP = np.array([0.13, 0.30, 0.55], np.float32)
MID = np.array([0.36, 0.62, 0.84], np.float32)
PALE = np.array([0.78, 0.91, 0.99], np.float32)
SNOW = np.array([0.93, 0.96, 1.0], np.float32)


def cells(k, seed, wide=1.0):
    """Неровные глыбы (ячейки Вороного без шва): номер глыбы и расстояние до шва."""
    g = np.random.default_rng(seed)
    px, py = (np.arange(k)[None] + 0.15 + 0.7 * g.random((k, k))) / k, (np.arange(k)[:, None] + 0.15 + 0.7 * g.random((k, k))) / k
    d1 = np.full((N, N), 9.0, np.float32)
    d2, who = d1.copy(), np.zeros((N, N), int)
    wx, wy = X + (fbm(8, seed + 1) - 0.5) * 0.03, Y + (fbm(8, seed + 2) - 0.5) * 0.03
    for i in range(k * k):
        dx = np.abs(wx - px.flat[i]) % 1
        dy = np.abs(wy - py.flat[i]) % 1
        d = np.hypot(np.minimum(dx, 1 - dx) * wide, np.minimum(dy, 1 - dy)).astype(np.float32)
        near = d < d1
        d2 = np.where(near, d1, np.minimum(d2, d))
        who = np.where(near, i, who)
        d1 = np.where(near, d, d1)
    return who, d2 - d1, g.random(k * k).astype(np.float32)


def slab(k, seed, wide, seam):
    """Гладкие грани: у каждой свой тон и свой наклон, поэтому свет переливается; между ними тонкая светлая кромка."""
    who, edge, rnd = cells(k, seed, wide)
    g = np.random.default_rng(seed + 50)
    ax, ay = (g.random(k * k) - 0.5).astype(np.float32), (g.random(k * k) - 0.5).astype(np.float32)
    lean = ax[who] * np.sin((X + rnd[who]) * 2 * np.pi) + ay[who] * np.sin((Y + rnd[who]) * 2 * np.pi)
    tone = 0.24 + 0.24 * rnd[who] + 0.22 * lean + 0.22 * (fbm(3, seed + 60) - 0.5)
    col = mix(np.broadcast_to(DEEP, (N, N, 3)), MID, np.clip(tone, 0, 1))
    return mix(col, PALE, (1 - smooth(0.0, seam, edge)) * 0.30 + (1 - smooth(0.0, seam * 5, edge)) * 0.10)


def wall():
    save("wall", slab(3, 8, 1.9, 0.012))      # грани вытянуты вверх, как сами кристаллы


def floor():
    col = slab(2, 21, 1.0, 0.007) * 0.82
    drift = smooth(0.48, 0.80, fbm(2, 90, 5))
    save("floor", mix(col, SNOW * (0.80 + 0.10 * fbm(48, 97)[..., None]), drift * 0.75))


wall()
floor()
