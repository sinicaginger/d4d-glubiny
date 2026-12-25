#!/usr/bin/env python3
"""Бесшовные картинки воды: sprites/water/{ripples_n,foam,caustics}.png
Запуск из корня проекта: python3 tools/water_textures.py (нужны numpy и Pillow).
Свои картинки можно просто положить вместо этих или выбрать в config/water.tres."""
import os
import numpy as np
from PIL import Image

S = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "sprites", "water")


def waves(n, lo, hi, power, spread, seed):
    """Бесшовная рябь: волны длиной от n/hi до n/lo, в основном вдоль одной стороны. spread: 1 — во все стороны."""
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.normal(size=(n, n)))
    k = np.fft.fftfreq(n) * n
    kx, ky = np.meshgrid(k, k)
    d = np.hypot(kx, ky)
    d[0, 0] = 1.0
    along = np.abs(kx * 0.8 + ky * 0.6) / d
    amp = d ** -power * np.exp(-(lo / d) ** 4) * np.exp(-(d / hi) ** 2) * (spread + (1.0 - spread) * along ** 2)
    amp[0, 0] = 0.0
    v = np.real(np.fft.ifft2(f * amp))
    return v / v.std()


def slopes(h):
    return (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5


def blur(a, s):
    k = np.fft.fftfreq(a.shape[0])
    g = np.exp(-2.0 * (np.pi * s) ** 2 * (k[None, :] ** 2 + k[:, None] ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def ripples():
    """Карта нормалей: острые гребни, широкие впадины — как рябь от ветра."""
    h = np.exp(waves(S, 4.0, 40.0, 1.9, 0.3, 5) * 0.45)
    h = blur(h, 1.0)
    gx, gy = slopes(h)
    k = 0.42 / max(gx.std(), gy.std())
    n = np.dstack([-gx * k, -gy * k, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def caustics():
    """Свет на дне: лучи, преломлённые рябью, собираются в светлые нити."""
    m = 3
    n = S * m
    h = np.array(Image.fromarray(waves(S, 3.0, 9.0, 1.2, 1.0, 21).astype(np.float32)).resize((n, n), Image.BICUBIC))
    h = blur(h, 4.0)
    gx, gy = slopes(h)
    k = n * 0.021 / gx.std()
    y, x = np.mgrid[0:n, 0:n]
    px = ((x + gx * k) / m) % S
    py = ((y + gy * k) / m) % S
    d = np.zeros((S, S))
    ix, iy = px.astype(int) % S, py.astype(int) % S
    fx, fy = px - np.floor(px), py - np.floor(py)
    for ox, oy, w in [(0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)]:
        np.add.at(d, ((iy + oy) % S, (ix + ox) % S), w)
    d = blur(d / (m * m), 1.0)
    return np.clip((d - 0.75) / 3.2, 0, 1) ** 0.8


def foam():
    """Кружево пены: стенки неровных пузырей двух размеров."""
    y, x = np.mgrid[0:S, 0:S].astype(float)
    wx, wy = waves(S, 3, 14, 1.4, 1.0, 31) * 5.0, waves(S, 3, 14, 1.4, 1.0, 32) * 5.0
    out = np.zeros((S, S))
    for cells, k, w, seed in [(9, 0.2, 1.0, 1), (21, 0.24, 0.6, 2)]:
        r = np.random.default_rng(seed)
        px, py = ((x + wx) / S * cells) % cells, ((y + wy) / S * cells) % cells
        pts = r.random((cells, cells, 2))
        f1, f2 = np.full((S, S), 9.0), np.full((S, S), 9.0)
        for oy in (-1, 0, 1):
            for ox in (-1, 0, 1):
                cx, cy = np.floor(px).astype(int) + ox, np.floor(py).astype(int) + oy
                p = pts[cy % cells, cx % cells]
                d = np.hypot(cx + p[..., 0] - px, cy + p[..., 1] - py)
                f2 = np.where(d < f1, f1, np.minimum(f2, d))
                f1 = np.minimum(f1, d)
        out = np.maximum(out, np.clip(1.0 - (f2 - f1) / k, 0, 1) * w)
    patch = waves(S, 2, 6, 1.0, 1.0, 40)
    return np.clip(blur(out, 0.8) * (0.72 + 0.22 * patch), 0, 1)


def save(name, a):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    save("ripples_n.png", ripples())
    save("caustics.png", caustics())
    save("foam.png", foam())
