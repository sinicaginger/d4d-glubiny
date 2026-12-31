"""Рисунок для аниме-дома: мазки восьми слоёв в одной картинке sprites/home/paint.png (плитки 512, сетка 4×2).
Серое 0.5 — цвет как есть, светлее и темнее — мазки. Порядок слоёв тот же, что в scripts/common/home_look.gd.
    python tools/home/paint.py      # нужны numpy, scipy, pillow
"""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

N = 512
rng = np.random.default_rng(7)


def noise(sx, sy):
    """мягкие пятна без швов, от 0 до 1"""
    a = gaussian_filter(rng.standard_normal((N, N)), (sy, sx), mode="wrap")
    a = np.argsort(np.argsort(a.ravel())).reshape(N, N) / (N * N - 1.0)
    return a


def warp(a, dx, dy):
    y, x = np.mgrid[0:N, 0:N].astype(float)
    return map_coordinates(a, [y + dy, x + dx], order=1, mode="grid-wrap")


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def tint(v, warm):
    """v — светлота вокруг 0.5, warm — куда уходит оттенок (+ теплее, − холоднее)"""
    return np.stack([v * (1 + 0.10 * warm), v * (1 + 0.02 * warm), v * (1 - 0.12 * warm)], -1)


def plaster():
    big = noise(60, 45)
    daub = warp(noise(22, 9), 14 * (noise(40, 40) - .5), 30 * (noise(50, 50) - .5))
    v = .5 + .035 * (big - .5) + .05 * (step(.45, .55, daub) - .5) + .03 * (step(.80, .84, daub)) - .035 * step(.14, .10, daub)
    v += .012 * (noise(1.2, 1.2) - .5)
    return tint(v, .9 * (big - .5) + .3 * (daub - .5))


def wood():
    bend = 26 * (noise(60, 70) - .5)
    g1 = warp(noise(7, 120), bend, 0)
    g2 = warp(noise(2.2, 60), bend, 0)
    g3 = warp(noise(12, 90), bend, 0)
    v = .5 + .14 * (g1 - .5) + .07 * (step(.35, .65, g2) - .5)
    v -= .13 * step(.88, .93, g2) * step(.3, .6, g3)
    v += .09 * step(.86, .92, g1)
    return tint(v, 1.2 * (g3 - .5))


def stone():
    a = warp(noise(26, 22), 20 * (noise(30, 30) - .5), 20 * (noise(30, 30) - .5))
    b = warp(noise(9, 7), 12 * (noise(18, 18) - .5), 12 * (noise(18, 18) - .5))
    v = .5 + .10 * (np.floor(a * 5) / 4 - .5) + .06 * (step(.4, .6, b) - .5)
    v += .06 * step(.86, .9, b) - .08 * step(.10, .06, b)
    return tint(v, 1.6 * (noise(50, 50) - .5))


def tiles():
    a = warp(noise(5, 45), 10 * (noise(40, 40) - .5), 0)
    b = noise(30, 26)
    v = .5 + .10 * (step(.35, .65, a) - .5) + .10 * (b - .5) + .05 * step(.88, .93, a)
    return tint(v, 1.2 * (b - .5))


def cloth():
    y, x = np.mgrid[0:N, 0:N] / N * 2 * np.pi
    fold = warp(noise(40, 14), 20 * (noise(50, 50) - .5), 0)
    v = .5 + .10 * (step(.3, .7, fold) - .5) + .012 * np.sin(x * 64) + .012 * np.sin(y * 64)
    return tint(v, .6 * (fold - .5))


def weave():
    """плетёнка: прутья через один сверху и снизу"""
    y, x = np.mgrid[0:N, 0:N] / N
    r = np.floor(y * 8)
    ph = (x * 8 + (r % 2)) % 2
    over = np.sin(np.pi * (ph % 1)) * np.where(ph < 1, 1, .45)
    rod = np.sin(np.pi * ((y * 8) % 1))
    v = .20 + .42 * over ** .5 * rod ** .6 + .05 * (noise(30, 2) - .5)
    return tint(v, .5 * (noise(20, 20) - .5))


def leaf():
    v = .5 + .10 * (noise(20, 20) - .5)
    return tint(v, 1.5 * (noise(30, 30) - .5))


def plain():
    return tint(np.full((N, N), .5), np.zeros((N, N)))


rows = [[plaster(), wood(), stone(), tiles()], [cloth(), weave(), leaf(), plain()]]
im = np.concatenate([np.concatenate(r, 1) for r in rows], 0)
out = os.path.join(os.path.dirname(__file__), "../../sprites/home")
os.makedirs(out, exist_ok=True)
Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype("uint8")).save(os.path.join(out, "paint.png"), optimize=True)
