#!/usr/bin/env python3
"""Породы скал: sprites/cliffs/<порода>.png (цвет), _n.png (неровности), _h.png (высота: светлое торчит, тёмное — трещина).
Запуск из корня проекта: python3 tools/cliff_textures.py [порода …] (нужны numpy и Pillow).
Сначала считается форма камня, а цвет, тени в трещинах и карта нормалей берутся из неё — поэтому всё совпадает.
Свою породу можно собрать из любых трёх картинок: config/cliffs."""
import os
import sys
import numpy as np
from PIL import Image

N = 1024
OUT = os.path.join(os.path.dirname(__file__), "..", "sprites", "cliffs")
Y, X = np.mgrid[0:N, 0:N].astype(np.float32) / N   # y — сверху вниз


def fbm(base, octaves, gain=0.5, sx=1.0, sy=1.0, seed=0):
    """Бесшовный шум: средний 0, разброс 1. sx, sy > 1 — вытянут вдоль этой оси, < 1 — сжат."""
    r = np.random.default_rng(seed)
    f = np.fft.rfft2(r.normal(size=(N, N)))
    fy = np.fft.fftfreq(N) * N * sy
    fx = np.fft.rfftfreq(N) * N * sx
    d = np.sqrt(fx[None, :] ** 2 + fy[:, None] ** 2)
    amp = np.zeros_like(d)
    for o in range(octaves):
        c = base * 2 ** o
        amp += gain ** o * np.exp(-((d - c) / (c * 0.5)) ** 2) / c
    v = np.fft.irfft2(f * amp, s=(N, N))
    return ((v - v.mean()) / v.std()).astype(np.float32)


def blur(a, px):
    fy = np.fft.fftfreq(N)[:, None]
    fx = np.fft.rfftfreq(N)[None, :]
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (np.pi * px) ** 2 * (fx ** 2 + fy ** 2)), s=(N, N)).astype(np.float32)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(a):
    lo, hi = np.percentile(a, 0.3), np.percentile(a, 99.7)
    return np.clip((a - lo) / (hi - lo), 0, 1)


def near(d):
    return d - np.round(d)


def chipped(count, tilt, bulge, seed, warp=0.0, ax=1.0, ay=1.0):
    """Сколы: верхняя огибающая наклонных плоскостей — как камень, от которого откалывали куски.
    Возвращает высоту, номер скола и расстояние до ребра между сколами."""
    r = np.random.default_rng(seed)
    x = X + warp * fbm(5, 4, seed=seed + 1)
    y = Y + warp * fbm(5, 4, seed=seed + 2)
    best = np.full((N, N), -9.0, np.float32)
    second = best.copy()
    who = np.zeros((N, N), np.int32)
    k = bulge * count
    for i in range(count):
        cx, cy = r.random(2)
        g = r.normal(0, tilt, 2) * np.sqrt(count)
        dx = near(x - cx)
        dy = near(y - cy)
        v = r.uniform(0, 0.5) + g[0] * dx + g[1] * dy - k * (ax * dx * dx + ay * dy * dy)
        v = v.astype(np.float32)
        top = v > best
        second = np.where(top, best, np.maximum(second, v))
        best = np.where(top, v, best)
        who[top] = i
    return best, who, best - second


def rows(count, seed, jitter=0.6):
    """Неровные ступени 0..1: границы слоёв (сходятся по краям картинки)."""
    r = np.random.default_rng(seed)
    e = (np.arange(count) + r.uniform(-jitter, jitter, count) * 0.5) / count
    return np.sort(np.mod(e, 1.0))


def in_rows(e, t):
    """Номер слоя, доля внутри слоя (0..1) и расстояние до его края."""
    t = np.mod(t, 1.0)
    i = np.searchsorted(e, t, side="right") - 1
    a = e[i]
    b = np.where(i + 1 < len(e), e[(i + 1) % len(e)], e[0] + 1)
    a = np.where(i < 0, e[-1] - 1, a)
    w = b - a
    f = (t - a) / w
    return np.mod(i, len(e)), f.astype(np.float32), (np.minimum(f, 1 - f) * w).astype(np.float32)


def cracks(base, width, seed, sx=1.0, sy=1.0):
    """Тонкие извилистые трещины 0..1 по нулевой линии шума."""
    a = fbm(base, 5, 0.55, sx, sy, seed)
    gy, gx = np.gradient(a)
    d = np.abs(a) / (np.sqrt(gx ** 2 + gy ** 2) + 1e-4)   # до линии, пикселей
    return (1 - step(0, width, d)) * step(-0.3, 0.6, fbm(3, 3, seed=seed + 9))


def ramp(t, cols):
    cols = np.array(cols, np.float32) / 255
    t = np.clip(t, 0, 1) * (len(cols) - 1)
    i = np.minimum(t.astype(int), len(cols) - 2)
    f = (t - i)[..., None]
    return cols[i] * (1 - f) + cols[i + 1] * f


def finish(name, h, col, metres, depth, dark=1.0, edge=0.5):
    """h 0..1, col — цвет без теней; metres — сколько метров занимает картинка, depth — на сколько торчит рельеф."""
    h = unit(h)
    cav = np.zeros((N, N), np.float32)
    for px, k in ((3, 0.9), (9, 0.8), (28, 0.55), (70, 0.3)):
        cav += k * (blur(h, px) - h)
    shade = np.clip(1 - dark * 2.6 * np.clip(cav, 0, 1), 0.16, 1)
    light = 1 + edge * np.clip(-cav, 0, 0.4)
    col = np.clip(col * (shade * light)[..., None], 0, 1)
    k = depth / metres * N
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * k
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * k
    n = np.stack([-gx, gy, np.ones_like(h)], 2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    for suffix, a in (("", col), ("_n", n * 0.5 + 0.5), ("_h", h)):
        Image.fromarray(np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + suffix + ".png"))
    print(name, "средний цвет", (col.mean((0, 1)) * 255).astype(int))


def granite():
    a, who, _ = chipped(44, 0.58, 0.60, 21, 0.003, 1.5, 0.8)
    a2, _, _ = chipped(34, 0.52, 0.60, 31, 0.003, 1.2, 0.9)                      # впадины сколов — то же наоборот
    b, _, _ = chipped(190, 0.62, 0.42, 22, 0.002, 1.3, 0.8)
    b2, _, _ = chipped(160, 0.60, 0.42, 32, 0.002, 1.2, 0.9)
    c, _, _ = chipped(700, 0.40, 0.24, 23, 0.0015)
    fine = fbm(60, 4, 0.7, seed=24)
    # большие глыбы, отколотые друг от друга: у каждой свой вынос, между ними щель
    _, slab, gap = chipped(11, 0.06, 0.9, 33, 0.012, 1.5, 0.7)
    r = np.random.default_rng(34)
    h = a - 0.9 * a2 + 0.42 * b - 0.34 * b2 + 0.15 * c + fine * 0.006 + r.uniform(0, 0.55, 11)[slab] - 0.16 * (1 - step(0, 0.05, gap))
    t = 0.5 + 0.16 * fbm(3, 5, seed=27) + 0.05 * np.random.default_rng(1).normal(size=who.max() + 1)[who]
    col = ramp(t, [(84, 82, 82), (124, 120, 116), (152, 146, 138), (178, 170, 158)])
    grain = fbm(170, 2, 0.8, seed=28)
    col *= (1 + 0.07 * np.clip(grain, -2, 2))[..., None]
    rust = step(0.7, 2.2, fbm(3, 5, 0.6, 0.5, 1.2, 29)) * 0.5
    col = col * (1 - rust[..., None]) + col * np.array([1.18, 0.92, 0.68]) * rust[..., None]
    lich = step(1.5, 2.0, fbm(14, 4, 0.6, seed=30)) * 0.4
    col = col * (1 - lich[..., None]) + np.array([0.66, 0.67, 0.55]) * lich[..., None]
    finish("granite", h, col, 7.0, 0.8)


def sandstone():
    w = 0.020 * fbm(2, 3, 0.45, 1.0, 1.6, 41) + 0.003 * fbm(16, 4, seed=42)
    e = rows(13, 43, 0.9)
    i, f, d = in_rows(e, Y + w)
    r = np.random.default_rng(44)
    out = r.uniform(0, 1, len(e))
    out = np.where(np.arange(len(e)) % 3 == 1, out * 0.25, 0.4 + out * 0.6)     # мягкие слои выдуло, твёрдые торчат
    # в слое — блоки: вертикальные трещины у каждого слоя свои
    x = X + 0.010 * fbm(6, 4, seed=45)
    blk = np.zeros((N, N), np.float32)
    joint = np.ones((N, N), np.float32)
    tone = np.zeros((N, N), np.float32)
    for k in range(len(e)):
        m = i == k
        be = rows(int(r.integers(3, 8)), 460 + k, 0.95)
        bi, bf, bd = in_rows(be, x[m] + r.random())
        blk[m] = r.uniform(-1, 1, len(be))[bi]
        joint[m] = step(0.0, 0.012, bd)
        tone[m] = r.normal() + 0.35 * r.normal(size=len(be))[bi]
    lip = np.clip(1 - (1 - np.clip(f * 5, 0, 1)) ** 2, 0, 1) * np.clip(1 - (1 - np.clip((1 - f) * 2.6, 0, 1)) ** 2, 0, 1)
    lam = fbm(3, 5, 0.8, 6.0, 0.5, 47)                                        # тонкая слоистость
    chip, _, _ = chipped(170, 0.36, 0.22, 48, 0.004, 1.3, 0.8)
    h = out[i] * (0.35 + 0.65 * lip) + 0.14 * blk + 0.035 * lam + 0.34 * chip + 0.03 * fbm(10, 5, 0.6, seed=49)
    h -= 0.22 * (1 - joint) + 0.03 * fbm(60, 3, 0.7, seed=50) * 0.4
    col = ramp(0.5 + 0.17 * tone + 0.07 * lam + 0.05 * fbm(4, 4, seed=51), [(122, 76, 50), (166, 110, 72), (196, 144, 98), (222, 184, 138)])
    col *= (1 + 0.05 * np.clip(fbm(190, 2, 0.8, seed=52), -2, 2))[..., None]
    streak = step(0.6, 2.0, fbm(3, 4, 0.55, 0.4, 3.0, 53)) * 0.30
    col *= (1 - streak)[..., None]
    finish("sandstone", h, col, 8.0, 0.75)


def basalt():
    r = np.random.default_rng(60)
    x = X + 0.0022 * fbm(2, 3, 0.5, 1.0, 1.0, 61)
    e = rows(11, 62, 0.7)
    i, f, d = in_rows(e, x)
    # грань столба: две-три плоскости с рёбрами
    p = r.uniform(0.25, 0.42, len(e))[i]
    q = r.uniform(0.60, 0.80, len(e))[i]
    tilt = r.uniform(-0.25, 0.25, len(e))[i]
    prof = np.where(f < p, f / p, np.where(f < q, 1 + tilt * (f - p), (1 + tilt * (q - p)) * (1 - f) / (1 - q)))
    prof = np.clip(prof, 0, None) ** 0.75
    outw = r.uniform(0, 0.55, len(e))[i]
    seg = np.zeros((N, N), np.float32)
    cut = np.ones((N, N), np.float32)
    tone = np.zeros((N, N), np.float32)
    y = Y + 0.004 * fbm(5, 3, seed=63)
    for k in range(len(e)):
        m = i == k
        se = rows(int(r.integers(3, 7)), 640 + k, 0.9)
        si, sf, sd = in_rows(se, y[m] + r.random() + (f[m] - 0.5) * r.uniform(-0.03, 0.03))
        seg[m] = r.uniform(-1, 1, len(se))[si]
        cut[m] = step(0.0, 0.006, sd)
        tone[m] = r.normal() * 0.7 + 0.5 * r.normal(size=len(se))[si]
    chip, _, _ = chipped(300, 0.34, 0.22, 65, 0.003)
    h = prof * 0.75 + outw + 0.30 * seg + 0.24 * chip + 0.020 * fbm(30, 5, 0.7, seed=66)
    h -= 0.16 * (1 - cut) + 0.15 * (1 - step(0, 0.004, d))
    col = ramp(0.5 + 0.12 * tone + 0.10 * fbm(5, 5, seed=67), [(52, 54, 60), (80, 82, 88), (106, 106, 108), (134, 130, 126)])
    col *= (1 + 0.06 * np.clip(fbm(150, 3, 0.8, seed=68), -2, 2))[..., None]
    lich = step(0.9, 2.0, fbm(7, 5, 0.62, seed=69)) * 0.45
    col = col * (1 - lich[..., None]) + np.array([0.52, 0.50, 0.40]) * lich[..., None]
    finish("basalt", h, col, 6.5, 0.85)


def slate():
    # пласты лежат чуть наклонно: на одну картинку вбок — шестая часть вверх
    t = Y * 1.0 + X * 0.0
    t = t + 0.010 * fbm(2, 3, 0.5, 1.0, 1.0, 71) + 0.0016 * fbm(14, 4, seed=72)
    t = t * 6 + X
    big = rows(4, 73, 0.95)
    i, f, _ = in_rows(big, t)
    turn = np.floor(t).astype(int) % 6
    idx = i + turn * len(big)
    r = np.random.default_rng(74)
    thin = rows(3, 75, 0.9)
    j, g, _ = in_rows(thin, f)
    idj = idx * 3 + j
    ca, wa, ea = chipped(60, 0.46, 0.46, 76, 0.004, 0.6, 1.8)
    cb, _, _ = chipped(420, 0.32, 0.2, 77, 0.002, 0.5, 2.0)
    out = r.uniform(0, 1, len(big) * 6)[idx]
    sub = r.uniform(0, 1, len(big) * 18)[idj]
    h = 0.50 * out * (0.6 + 0.4 * (1 - f)) + 0.14 * sub * (0.6 + 0.4 * (1 - g)) + 0.80 * ca + 0.16 * cb + 0.012 * fbm(40, 4, 0.7, seed=78)
    col = ramp(0.5 + 0.13 * r.normal(size=len(big) * 6)[idx] + 0.07 * r.normal(size=len(big) * 18)[idj] + 0.07 * fbm(5, 5, seed=80),
               [(62, 70, 80), (92, 100, 108), (120, 124, 126), (150, 148, 142)])
    col *= (1 + 0.045 * np.clip(fbm(160, 3, 0.8, seed=81), -2, 2))[..., None]
    rust = step(0.8, 2.2, fbm(4, 5, 0.6, seed=82)) * 0.55
    col = col * (1 - rust[..., None]) + col * np.array([1.28, 0.96, 0.70]) * rust[..., None]
    finish("slate", h, col, 6.0, 0.7)


def limestone():
    warp = 0.03 * fbm(3, 4, seed=91)
    a, _, e1 = chipped(40, 0.36, 0.80, 92, 0.008, 1.4, 0.9)
    flute = -np.abs(fbm(3, 4, 0.5, 0.45, 2.6, 93))                              # вертикальные промоины
    ridge = -np.abs(fbm(12, 5, 0.6, seed=94))
    pits = step(1.0, 2.1, fbm(20, 3, 0.6, 1.2, 1.0, 95))
    h = a * 0.9 + 0.10 * flute + 0.02 * ridge - 0.06 * pits + 0.012 * fbm(60, 4, 0.7, seed=96) + 0.22 * chipped(200, 0.40, 0.35, 97, 0.004)[0]
    t = 0.60 + 0.12 * fbm(3, 5, seed=98) + 0.06 * ridge
    col = ramp(t, [(140, 132, 118), (178, 170, 152), (206, 198, 180), (226, 220, 204)])
    streak = step(0.3, 2.0, fbm(3, 4, 0.55, 0.35, 3.0, 99)) * 0.42
    col = col * (1 - streak[..., None]) + np.array([0.36, 0.34, 0.31]) * streak[..., None]
    warm = step(0.4, 2.0, fbm(4, 4, seed=100)) * 0.5
    col *= 1 + warm[..., None] * np.array([0.05, -0.05, -0.18])
    col *= (1 + 0.04 * np.clip(fbm(180, 2, 0.8, seed=101), -2, 2))[..., None]
    finish("limestone", h, col, 7.5, 0.7)


def boulders():
    a, who, e1 = chipped(30, 0.42, 0.55, 111, 0.008, 0.8, 1.25)                  # глыбы разной величины
    a2, _, _ = chipped(34, 0.40, 0.55, 119, 0.004)
    b, _, _ = chipped(190, 0.50, 0.36, 112, 0.003)
    gap = step(0, 0.13, e1)
    h = a * 1.0 - 0.45 * a2 - 0.20 * (1 - gap) + b * 0.36 * gap + 0.014 * fbm(24, 5, 0.65, seed=113)
    r = np.random.default_rng(115)
    t = 0.5 + 0.17 * r.normal(size=who.max() + 1)[who] + 0.09 * fbm(6, 5, seed=116)
    col = ramp(t, [(92, 88, 80), (124, 118, 106), (150, 142, 128), (172, 166, 152)])
    soil = (1 - gap) * 0.75
    col = col * (1 - soil[..., None]) + np.array([0.27, 0.21, 0.15]) * soil[..., None]
    col *= (1 + 0.06 * np.clip(fbm(150, 3, 0.8, seed=117), -2, 2))[..., None]
    lich = step(1.1, 1.9, fbm(12, 5, 0.62, seed=118)) * gap * 0.4
    col = col * (1 - lich[..., None]) + np.array([0.60, 0.61, 0.46]) * lich[..., None]
    finish("boulders", h, col, 6.0, 0.8)


ALL = {"granite": granite, "sandstone": sandstone, "basalt": basalt, "slate": slate, "limestone": limestone, "boulders": boulders}
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[1:] or ALL:
        ALL[name]()
