#!/usr/bin/env python3
"""Бесшовные текстуры гладкой земли: sprites/ground/{grass,dirt,sand,rock,rock_n,asphalt}.png
Запуск из корня проекта: python3 tools/ground_textures.py (нужны numpy и Pillow).
Свои картинки можно просто положить вместо этих или выбрать в config/ground.tres."""
import os
import numpy as np
from PIL import Image, ImageDraw

S = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "sprites", "ground")
rng = np.random.default_rng(11)


def fbm(n, base, octaves, gain=0.5, sx=1.0, sy=1.0, seed=0):
    """Бесшовный шум: спектр 1/f в частотной области, поэтому края сходятся сами."""
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.normal(size=(n, n)))
    fy = np.fft.fftfreq(n) * n * sy
    fx = np.fft.fftfreq(n) * n * sx
    d = np.sqrt(fx[None, :] ** 2 + fy[:, None] ** 2)
    amp = np.zeros_like(d)
    for o in range(octaves):
        c = base * 2 ** o
        amp += gain ** o * np.exp(-((d - c) / (c * 0.5)) ** 2) / c
    v = np.real(np.fft.ifft2(f * amp))
    v -= v.mean()
    return v / v.std()


def save(name, a):
    Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))


def wrap_draw(d, n, pts, fn):
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    for ox in (-n, 0, n):
        for oy in (-n, 0, n):
            if max(xs) + ox < 0 or min(xs) + ox > n or max(ys) + oy < 0 or min(ys) + oy > n:
                continue
            fn([(x + ox, y + oy) for x, y in pts])


def grass():
    n = S * 2
    im = Image.new("RGB", (n, n), (44, 52, 26))
    d = ImageDraw.Draw(im)
    count = 15000
    for i in range(count):
        t = i / count                       # снизу вверх: тёмные старые листья, сверху светлые
        x, y = rng.uniform(0, n, 2)
        a = rng.uniform(0, 2 * np.pi)
        ln = rng.uniform(26, 74)
        w = rng.uniform(2.0, 4.6)
        bend = rng.normal(0, 0.5)
        k = 0.42 + 0.58 * t + rng.normal(0, 0.09)
        dry = rng.random() < 0.10
        c = np.array([150, 138, 78] if dry else [98, 132, 52]) * k + rng.normal(0, 5, 3)
        c = tuple(int(v) for v in np.clip(c, 0, 255))
        p0 = np.array([x, y])
        p1 = p0 + ln * 0.5 * np.array([np.cos(a), np.sin(a)])
        p2 = p1 + ln * 0.5 * np.array([np.cos(a + bend), np.sin(a + bend)])
        q = np.array([-np.sin(a), np.cos(a)]) * w
        poly = [tuple(p0 - q * 0.7), tuple(p1 - q), tuple(p2), tuple(p1 + q), tuple(p0 + q * 0.7)]
        wrap_draw(d, n, poly, lambda pp: d.polygon(pp, fill=c))
        lt = tuple(min(255, int(v * 1.16)) for v in c)
        wrap_draw(d, n, [tuple(p0), tuple(p1), tuple(p2)], lambda pp: d.line(pp, fill=lt, width=1))
    a = np.asarray(im.resize((S, S), Image.BOX), dtype=np.float64) / 255
    m = fbm(S, 3, 3, seed=1)[..., None]
    save("grass", a * (1 + 0.05 * m))


def pebbles(n, count, r0, r1, seed):
    """Карта камешков: высота 0..1 и номер камешка (для разброса цвета)."""
    r = np.random.default_rng(seed)
    h = np.zeros((n, n))
    c = np.zeros((n, n))
    for _ in range(count):
        x, y = r.uniform(0, n, 2)
        ra, rb = r.uniform(r0, r1), 0
        rb = ra * r.uniform(0.6, 1.0)
        a = r.uniform(0, np.pi)
        k = int(ra) + 2
        yy, xx = np.mgrid[-k:k + 1, -k:k + 1]
        u = (xx * np.cos(a) + yy * np.sin(a)) / ra
        v = (-xx * np.sin(a) + yy * np.cos(a)) / rb
        e = np.clip(1 - u * u - v * v, 0, 1) ** 0.5
        ix, iy = (xx + int(x)) % n, (yy + int(y)) % n
        m = e > h[iy, ix]
        h[iy[m], ix[m]] = e[m]
        c[iy[m], ix[m]] = r.uniform(-1, 1)
    return h, c


def lit(h, k):
    gx = np.roll(h, -1, 1) - np.roll(h, 1, 1)
    gy = np.roll(h, -1, 0) - np.roll(h, 1, 0)
    return np.clip(1 + k * (gx * 0.6 + gy * 0.8), 0.45, 1.6)


def dirt():
    b = fbm(S, 6, 6, 0.62, seed=2)
    f = fbm(S, 60, 3, 0.8, seed=3)
    h, c = pebbles(S, 190, 1.8, 6, 4)
    base = np.array([0.45, 0.34, 0.23])[None, None] * (1 + 0.10 * b + 0.10 * f)[..., None]
    st = np.array([0.47, 0.39, 0.30])[None, None] * (1 + 0.16 * c + 0.05 * f)[..., None]
    m = np.clip(h * 4 - 0.6, 0, 1)[..., None]
    save("dirt", (base * (1 - m) + st * m) * lit(h * 3 + b * 0.15 + f * 0.1, 0.35)[..., None])


def sand():
    y, x = np.mgrid[0:S, 0:S] / S
    w = fbm(S, 3, 3, seed=5)
    rip = np.sin(2 * np.pi * (14 * y + 0.35 * w))
    f = fbm(S, 90, 2, 0.9, seed=6)
    a = np.array([0.80, 0.70, 0.50])[None, None] * (1 + 0.045 * rip + 0.05 * f + 0.03 * w)[..., None]
    save("sand", a)


def rock():
    # крупные сколы — ступеньки по шуму, вытянутые вдоль слоёв; сверху мелкие трещины и крошка
    a = fbm(S, 3, 5, 0.55, sx=1.0, sy=0.55, seed=7)
    b = fbm(S, 5, 5, 0.6, sx=1.0, sy=0.5, seed=8)
    f = fbm(S, 40, 4, 0.75, seed=9)
    q = np.floor(a * 2.4 + 0.25 * b)
    fr = a * 2.4 + 0.25 * b - q
    crack = np.exp(-(np.abs(b) / 0.045) ** 2) * np.clip(0.6 + 0.6 * fbm(S, 4, 2, seed=10), 0, 1)
    h = q * 0.5 + 0.35 * fr + 0.12 * b - 0.35 * crack + 0.08 * f
    hs = h
    for ax in (0, 1):                       # лёгкое размытие по кругу: край остаётся бесшовным
        hs = (np.roll(hs, 1, ax) + 2 * hs + np.roll(hs, -1, ax)) / 4
    tone = 1 + 0.07 * a + 0.05 * f + 0.08 * (np.sin(q * 5.3) * 0.5)
    col = np.array([0.50, 0.47, 0.43])[None, None] * (tone * (1 - 0.45 * crack))[..., None]
    save("rock", col * lit(hs, 0.55)[..., None])
    gx = (np.roll(hs, -1, 1) - np.roll(hs, 1, 1)) * 2.2
    gy = (np.roll(hs, -1, 0) - np.roll(hs, 1, 0)) * 2.2
    l = np.sqrt(gx ** 2 + gy ** 2 + 1)
    save("rock_n", np.stack([-gx / l, gy / l, 1 / l], -1) * 0.5 + 0.5)


def asphalt():
    # щебёнка в битуме: мелкое светлое и тёмное зерно, старое, выгоревшее
    h, c = pebbles(S, 5200, 1.2, 3.4, 21)
    b = fbm(S, 4, 5, 0.6, seed=22)
    f = fbm(S, 110, 2, 0.9, seed=23)
    base = np.array([0.31, 0.31, 0.315])[None, None] * (1 + 0.05 * b + 0.07 * f)[..., None]
    st = np.array([0.40, 0.395, 0.385])[None, None] * (1 + 0.28 * c)[..., None]
    m = np.clip(h * 3 - 1.0, 0, 1)[..., None] * 0.75
    save("asphalt", (base * (1 - m) + st * m) * lit(h * 1.2, 0.3)[..., None])


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    grass()
    dirt()
    sand()
    rock()
    asphalt()
