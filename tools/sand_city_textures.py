#!/usr/bin/env python3
"""Город под песком: sprites/sand_city/wall.png (кирпич песчаника, местами бирюзовая глазурь) и floor.png (плиты с бирюзовыми вставками, занесены песком).
Запуск из корня проекта: python3 tools/sand_city_textures.py (нужны numpy и Pillow). Всё нарисовано этим кодом, чужих картинок нет.
Одна картинка — одна клетка, 2 × 2 м; края сходятся."""
import os
import numpy as np
from PIL import Image

N = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "sprites", "sand_city")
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


def lit(h, col, depth):
    """Свет сверху слева по высоте h: кромки светлее, швы темнее."""
    gx = np.roll(h, -1, 1) - np.roll(h, 1, 1)
    gy = np.roll(h, -1, 0) - np.roll(h, 1, 0)
    return np.clip(col * (1 + depth * (gx + gy))[..., None] * (0.55 + 0.45 * np.clip(h * 1.6, 0, 1))[..., None], 0, 1)


def save(name, col):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(col, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + ".png"), optimize=True)
    print(name, (col.mean((0, 1)) * 255).astype(int))


SAND = np.array([0.93, 0.74, 0.47], np.float32)
STONE = np.array([0.84, 0.62, 0.39], np.float32)
DARK = np.array([0.56, 0.38, 0.23], np.float32)
TEAL = np.array([0.13, 0.60, 0.60], np.float32)


def wall():
    rows, cols = 8, 4
    wob = (fbm(6, 3) - 0.5) * 0.012
    y = (Y + wob) % 1 * rows
    r = y.astype(int) % rows
    x = ((X + (fbm(6, 9) - 0.5) * 0.012) * cols + (r % 2) * 0.5) % cols
    c = x.astype(int) % cols
    rnd = np.random.default_rng(21).random((rows, cols, 3)).astype(np.float32)
    edge = np.minimum(np.minimum(x % 1, 1 - x % 1) / cols, np.minimum(y % 1, 1 - y % 1) / rows)
    h = smooth(0.001, 0.010, edge + (fbm(24, 40) - 0.5) * 0.008)
    one = rnd[r, c]
    col = STONE * (0.82 + 0.34 * one[..., :1]) * (1 + (one[..., 1:2] - 0.5) * np.array([0.1, 0.0, -0.18], np.float32))
    col = col * (0.84 + 0.32 * fbm(16, 60)[..., None])
    glaze = np.zeros((rows, cols), np.float32)
    for a, b in ((1, 0), (5, 2)):
        glaze[a, b] = 1
    chip = smooth(0.42, 0.5, fbm(10, 80))
    col = mix(col, TEAL * (0.8 + 0.5 * fbm(8, 90)[..., None]), glaze[r, c] * chip * smooth(0.2, 0.9, h))
    col = mix(np.broadcast_to(DARK, col.shape), col, h)
    save("wall", lit(h * (0.92 + 0.16 * fbm(32, 70)), col, 1.1))


def floor():
    q = 2
    x, y = X * q % 1, Y * q % 1
    dx, dy = np.minimum(x, 1 - x), np.minimum(y, 1 - y)
    rough = (fbm(24, 5) - 0.5) * 0.02
    small = 0.17 - (dx + dy) + rough          # ромбики на углах плит
    h = np.where(small > -0.008, smooth(0.006, 0.03, small), smooth(0.006, 0.03, np.minimum(np.minimum(dx, dy), -small * 0.7) + rough))
    n = np.random.default_rng(4).random((q, q)).astype(np.float32)
    one = n[(Y * q).astype(int) % q, (X * q).astype(int) % q]
    col = STONE * (0.86 + 0.22 * one[..., None]) * (0.8 + 0.4 * fbm(12, 30)[..., None])
    col = np.where((small > 0)[..., None], TEAL * (0.8 + 0.5 * fbm(9, 33)[..., None]), col)
    col = mix(np.broadcast_to(DARK, col.shape), col, h)
    col = lit(h, col, 1.0)
    # песок: лежит в швах и языками поверх плит
    drift = np.clip(smooth(0.52, 0.64, fbm(4, 50)) + (1 - h) * smooth(0.3, 0.5, fbm(5, 55)), 0, 1)
    save("floor", mix(col, SAND * (0.86 + 0.2 * fbm(48, 57)[..., None]), drift * 0.92))


wall()
floor()
