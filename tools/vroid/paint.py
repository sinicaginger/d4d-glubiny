# Роспись вещей и основы: кожа, ткань, металл. Каждая плитка — (цвет h×w×3, маска h×w×2: блеск, металл)
import numpy as np, re, glob, os
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt, gaussian_filter1d
R = np.random.RandomState(7)
def rgb(s): return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0
WINE, WINE_D, CREAM, TEAL, TEAL_D = rgb("a5303f"), rgb("5e1a2e"), rgb("ecdcc4"), rgb("34607f"), rgb("1b2f4c")
LEA, LEA_D, LEA_L, GOLD, BROWN = rgb("8a5230"), rgb("4a2719"), rgb("c08a55"), rgb("e6b556"), rgb("5b3524")
def mix(a, b, k): k = np.asarray(k)[..., None] if np.ndim(k) else k; return a * (1 - k) + b * k
def st(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def noise(h, w, sy, sx):
    n = gaussian_filter(R.rand(h, w), (sy, sx), mode='wrap'); n -= n.mean(); return n / (n.std() + 1e-9)
class T:
    def __init__(s, w, h, ppm, c):
        s.w, s.h, s.p = w, h, ppm; s.c = np.ones((h, w, 3)) * c; s.m = np.zeros((h, w, 2))
        s.u = (np.arange(w) + 0.5)[None].repeat(h, 0) / ppm * 1000; s.v = (np.arange(h) + 0.5)[:, None].repeat(w, 1) / ppm * 1000   # мм от края
        s.W, s.H = w / ppm * 1000, h / ppm * 1000; s.e = np.minimum(s.v, s.H - s.v)
    def mul(s, k): s.c = s.c * (np.asarray(k)[..., None] if np.ndim(k) else k)
    def over(s, col, k): s.c = mix(s.c, col, k)
    def leather(s, k=1.0, gl=0.35):
        big = noise(s.h, s.w, 14, 22); mid = noise(s.h, s.w, 3.2, 4.2); fine = noise(s.h, s.w, 0.8, 0.8); st_ = noise(s.h, s.w, 1.0, 12)
        s.mul(1 + k * (0.075 * big + 0.045 * mid + 0.022 * fine + 0.04 * st_)); s.over(s.c * np.array([1.10, 0.96, 0.86]), np.clip(big * 0.35, 0, 0.5))
        s.over(s.c * np.array([0.8, 0.78, 0.92]), np.clip(-big * 0.35, 0, 0.5)); s.m[..., 0] = np.clip(gl + 0.09 * mid, 0, 1)
        scr = np.clip(noise(s.h, s.w, 0.6, 9) - 2.1, 0, 1); s.over(LEA_L, scr * 0.5 * k)
    def cloth(s, k=1.0, thread=2.2):
        big = noise(s.h, s.w, 18, 18); br = noise(s.h, s.w, 14, 2.5); wv = np.sin(s.u * 2 * np.pi / thread) * np.sin(s.v * 2 * np.pi / thread)
        s.mul(1 + k * (0.05 * big + 0.04 * br + 0.030 * wv + 0.015 * noise(s.h, s.w, .7, .7)))
    def line(s, d, at, wd, col, k=1.0): s.over(col, k * (1 - st(wd * 0.5, wd * 0.5 + 0.6, np.abs(d - at))))
    def seam(s, d, at, k=1.0): s.line(d, at, 0.7, s.c * 0.42, k); s.line(d, at + 1.0, 0.7, np.minimum(s.c * 1.28 + 0.03, 1), k * 0.7)
    def stitch(s, d, along, at, col, ln=3.6): s.over(s.c * 0.5, (1 - st(0.45, 1.1, np.abs(d - at))) * 0.45); s.over(col, (1 - st(0.35, 0.8, np.abs(d - at))) * st(0.8, 1.2, along % ln))
    def edge(s, col=None, wd=1.6, k=0.7):       # потёртый край
        n = noise(s.h, s.w, 1.2, 5); s.over(np.minimum(s.c * 1.7 + 0.08, 1) if col is None else col, k * (1 - st(wd * 0.4, wd, s.e + 0.45 * n)))
    def dots(s, x, y, r, col=GOLD):
        for a in x:
            for b in y:
                du = np.abs(s.u - a); du = np.minimum(du, s.W - du); d = np.hypot(du, s.v - b); s.over(LEA_D * 0.6, (1 - st(r, r + 1.5, d)) * 0.8); k = 1 - st(r - 0.5, r, d); s.over(col, k)
                s.over(np.ones(3), k * (1 - st(0, r * 0.55, np.hypot(du + (s.u < a) * 0 - 0.0, s.v - b + r * 0.35))) * 0.8); s.over(col * 0.5, k * st(r * 0.1, r, s.v - b) * 0.7); s.m[..., 1] = np.maximum(s.m[..., 1], k); s.m[..., 0] = np.maximum(s.m[..., 0], k * 0.8)
    def out(s): return np.clip(s.c, 0, 1), np.clip(s.m, 0, 1)
def metal(w, h, p, c, hi):
    t = T(w, h, p, c); a = t.v / t.H; g = 0.72 + 0.36 * np.sin(a * 2 * np.pi * 1.0 + 0.6) + 0.12 * np.sin(a * 2 * np.pi * 3)
    t.mul(g); t.over(hi, np.clip(np.cos(a * 2 * np.pi - 1.0), 0, 1) ** 6 * 0.85); t.over(c * np.array([0.42, 0.32, 0.38]), np.clip(-np.cos(a * 2 * np.pi - 1.4), 0, 1) ** 4 * 0.7)
    t.mul(1 + 0.05 * noise(h, w, 1, 7) + 0.05 * noise(h, w, 5, 5)); t.m[..., 0] = 0.85; t.m[..., 1] = 1; return t
def gold(w, h, p): return metal(w, h, p, GOLD, rgb("fff3c4")).out()
def steel(w, h, p): return metal(w, h, p, rgb("b9c2cf"), rgb("ffffff")).out()
def straps(w, h, p, c, st_c, holes=False, rivets=0):
    t = T(w, h, p, c); t.leather(); a = t.v / t.H; t.mul(1.16 - 0.34 * st(0.45, 1, a)); t.over(LEA_L, 0.30 * np.exp(-((a - 0.36) / 0.09) ** 2)); q = t.H * 0.20
    t.edge(); t.line(t.e, t.H * 0.14, 0.7, t.c * 0.45, .8); t.stitch(t.e, t.u, q + 0.6, st_c); 
    if rivets: t.dots(np.arange(rivets / 2, t.W, rivets), [t.H / 2], 2.2)
    return t
def belt(w, h, p):
    t = straps(w, h, p, LEA, rgb("e9cf9a")); 
    # тиснёный узор: ромбы и завитки
    c = t.v - t.H / 2; x = (t.u % 26) - 13; d = np.abs(np.abs(x) * 0.55 + np.abs(c) - 7.0); k = (1 - st(0.4, 1.1, d)); t.over(t.c * 0.45, k * 0.9); t.over(np.minimum(t.c * 1.5, 1), (1 - st(0.4, 1.0, np.abs(d - 1.4))) * 0.4 * (np.abs(c) < 9)); t.dots(np.arange(13, t.W - 5, 26), [t.H / 2], 2.6)
    return t.out()
def strap(w, h, p): return straps(w, h, p, rgb("6b3d25"), rgb("d8b47c"), rivets=34).out()
def leather_dark(w, h, p): t = T(w, h, p, LEA_D * 1.2); t.leather(); return t.out()
def pouch(w, h, p):
    t = T(w, h, p, rgb("9a5f36")); t.leather(1.2); a = t.v / t.H; t.mul(0.72 + 0.42 * a); t.over(LEA_L, 0.35 * np.exp(-((a - 0.62) / 0.13) ** 2) * (0.6 + 0.4 * np.cos(t.u / t.W * 8 * np.pi)))
    for x in (0.125, 0.375, 0.625, 0.875): t.seam(np.abs(t.u - t.W * x), 0, 1); t.stitch(np.abs(t.u - t.W * x), t.v, 3, rgb("e9cf9a"))
    t.seam(t.v, t.H * 0.16); return t.out()
def flap(w, h, p):
    t = T(w, h, p, rgb("7a4427")); t.leather(1.1); a = t.v / t.H; t.mul(1.18 - 0.35 * st(0.5, 1, 1 - a)); e = np.minimum(np.minimum(t.u, t.W - t.u), t.v); t.e = e; t.edge(rgb("d9a468"), 2.2, 0.8); t.seam(e, 3.0); t.stitch(e, t.u + t.v, 5.6, rgb("f0d9a8"))
    c = np.hypot(t.u - t.W / 2, (t.v - t.H * 0.42)); t.over(t.c * 0.5, (1 - st(.5, 1.2, np.abs(c - 11 - 2.0 * np.cos(6 * np.arctan2(t.v - t.H * .42, t.u - t.W / 2))))) * .9); return t.out()
def glass(w, h, p):
    t = T(w, h, p, rgb("4fb7c9")); a = 1 - t.v / t.H; t.c = mix(rgb("1b6f93"), rgb("bdf3ea"), st(0.15, 0.62, a)); t.over(rgb("e8fbff"), st(0.60, 0.64, a) * 0.7); t.over(rgb("ffffff"), np.exp(-((t.u / t.W - 0.2) / 0.03) ** 2) * st(.2, .3, a) * .8); t.over(rgb("ffd27a"), np.clip(noise(h, w, 3, 3) - 1.6, 0, 1) * (a < .58)); t.m[..., 0] = 1; return t.out()
def cork(w, h, p): t = T(w, h, p, rgb("c99c69")); t.mul(1 + 0.12 * noise(h, w, 1.5, 1.5)); return t.out()
def bracer(w, h, p):
    t = T(w, h, p, rgb("6f3f26")); t.leather(1.2); a = t.v / t.H; t.mul(1.08 - 0.22 * np.abs(a * 2 - 1) ** 2); t.edge(rgb("d9a468"), 2.0)
    for y in (0.13, 0.86): t.seam(t.v, t.H * y); t.stitch(t.v, t.u, t.H * y + 3.5, rgb("e9cf9a"))
    # шнуровка снизу руки
    x = np.minimum(np.abs(t.u - t.W * 0.5), t.W); z = (t.v % 13); t.over(LEA_D * 0.55, (x < 7) * 0.85)
    for sgn in (1, -1): d = np.abs((t.u - t.W * .5) * 0.75 + sgn * (z - 6.5)); k = (1 - st(1.0, 1.7, d)) * (x < 9); t.over(rgb("e8d2a6"), k); t.over(rgb("8c6a44"), k * st(.2, 1.2, d) * .6)
    t.dots([t.W * .5 - 10, t.W * .5 + 10], np.arange(0, t.H, 13) + 0.0, 1.5)
    c = np.cos(t.u / t.W * 4 * np.pi); t.over(LEA_L, .25 * np.clip(c, 0, 1) ** 4); return t.out()
def plate(w, h, p):
    t = metal(w, h, p, GOLD, rgb("fff6d0")); a = np.abs(t.u / t.W * 2 - 1); b = np.abs(t.v / t.H * 2 - 1); t.c = np.ones_like(t.c) * GOLD; t.mul(1.12 - 0.40 * a + 0.05 * noise(h, w, 2, 8)); t.over(rgb("fff6d0"), np.exp(-((t.u / t.W - 0.38) / 0.07) ** 2) * 0.8)
    e = np.minimum(np.minimum(t.u, t.W - t.u), np.minimum(t.v, t.H - t.v)); t.line(e, 2.6, 1.0, GOLD * .35); t.line(e, 3.8, .8, rgb("fff3c4")); 
    x, y = t.u - t.W / 2, t.v - t.H / 2; vine = np.abs(x - 6.0 * np.sin(y * 0.16)); t.over(GOLD * .33, (1 - st(.5, 1.2, vine)) * (e > 5)); 
    for yy in range(-42, 43, 10): l = np.hypot((x + 6 * np.sin(yy * .16) * .5) / 1.5, (y - yy) / 1.0); t.over(GOLD * .4, (1 - st(.3, .9, np.abs(l - 2.6))) * (e > 5) * .8)
    return t.out()
def boot(w, h, p):
    t = T(w, h, p, rgb("6e3d26")); t.leather(1.3, 0.45); a = t.v / t.H; t.mul(1.12 - 0.34 * st(.55, 1, a)); s = t.u / t.W
    fr = np.exp(-((((s + .5) % 1) - .5) / 0.07) ** 2); t.over(rgb("b87c4c"), fr * .42 * (0.7 + .3 * np.sin(t.v * .12)))
    fold = np.sin(t.v * .55 + 3 * np.cos(s * 2 * np.pi)) * st(.68, .85, a); t.mul(1 + .16 * fold)
    for q in (0.25, .75): t.seam(np.abs(t.u - t.W * q), 0); t.stitch(np.abs(t.u - t.W * q), t.v, 3.2, rgb("d8b47c"))
    d = np.abs(t.u - t.W * .5); t.seam(d, 12); t.stitch(d, t.v, 15, rgb("d8b47c")); return t.out()
def cuff(w, h, p):
    t = T(w, h, p, rgb("b07a4a")); t.leather(.9); a = t.v / t.H; t.mul(1.1 - .3 * st(.5, 1, a)); t.edge(rgb("e6c08c"), 2.2, .8); t.seam(t.v, t.H * .20); t.stitch(t.v, t.u, t.H * .20 + 3.4, rgb("fff0cc")); t.seam(t.v, t.H * .80)
    x = (t.u % 21) - 10.5; y = t.v - t.H * .52; d = np.abs(np.hypot(x, y * 1.1) - 6); t.over(LEA_D, (1 - st(.4, 1.2, d)) * .7); d = np.abs(np.abs(x) + np.abs(y) - 3.0); t.over(LEA_D, (1 - st(.4, 1.0, d)) * .7); return t.out()
def scarf(w, h, p):
    t = T(w, h, p, TEAL); s = t.v / t.H * 2 * np.pi; u = t.u / t.W * 2 * np.pi
    f = noise(h, w, 8, 30) + .6 * noise(h, w, 4, 14); t.c = mix(TEAL_D * 1.5, TEAL, st(-1.4, .3, f)); t.over(rgb("7fa9c0"), st(.8, 2.2, f) * .5)
    # вязка: косички
    k = np.abs(((t.u + np.abs((t.v % 5.2) - 2.6) * .9) % 4.4) - 2.2) / 2.2; t.mul(.90 + .18 * k); t.mul(1 + .05 * noise(h, w, 9, 9)); return t.out()
def tail(w, h, p):
    t = T(w, h, p, TEAL); a = t.v / t.H        # v=0 (низ картинки) — у шеи
    a = 1 - (1 - a); y = t.v / t.H; y = 1 - y; f = np.sin(t.u * .16 + 2 * np.sin(y * 7)); t.c = mix(TEAL_D * 1.25, TEAL, st(-1, .5, f)); t.over(rgb("7fa9c0"), st(.55, 1.2, f) * .4)
    k = np.abs(((t.u + np.abs((t.v % 5.2) - 2.6) * .9) % 4.4) - 2.2) / 2.2; t.mul(.90 + .18 * k); ln = y * t.H; e = np.minimum(t.u, t.W - t.u)
    L = t.H - ln if False else ln            # мм от шеи
    B = t.H
    for q, wd, c in ((B - 14, 5, CREAM), (B - 24, 2.4, GOLD), (B - 52, 2.4, GOLD), (B - 60, 5, CREAM)): t.over(c * (0.9 + .15 * k[..., None]), 1 - st(wd / 2, wd / 2 + .8, np.abs(L - q)))
    x = (t.u % 20) - 10; z = L - (B - 38); d = np.abs(np.abs(x) + np.abs(z) - 7.5); t.over(rgb("f0cf83"), 1 - st(.7, 1.5, d)); t.over(CREAM, 1 - st(1.6, 2.4, np.abs(x) + np.abs(z))); t.line(e, 2.5, 1.2, GOLD, .9); return t.out()
def tassel(w, h, p): t = T(w, h, p, GOLD); t.mul(.8 + .3 * np.sin(t.u * 4) ** 2 + .05 * noise(h, w, 6, 1)); return t.out()
def gem(w, h, p):
    t = T(w, h, p, rgb("d4465a")); a = t.v / t.H; t.c = mix(rgb("ff9aa0"), rgb("8a1534"), st(.1, .95, a)); t.mul(1 + .2 * np.sign(np.sin(t.u / t.W * 14 * np.pi)) * (a > .4)); t.over(np.ones(3), np.exp(-((t.u / t.W - .3) / .06) ** 2 - ((a - .35) / .12) ** 2)); t.m[..., 0] = 1; return t.out()
def feather(w, h, p):
    t = T(w, h, p, CREAM); y = 1 - t.v / t.H; x = t.u / t.W * 2 - 1; t.c = mix(CREAM, rgb("4fa3a8"), st(.35, .8, y)); t.over(TEAL_D, st(.78, .98, y) * .8); b = np.sin((t.v * 1.0 + np.abs(x) * 16) * 1.9); t.mul(.93 + .10 * b); t.over(rgb("b98d55"), 1 - st(.05, .12, np.abs(x))); return t.out()

def lock(w, h, p):
    # прядь: низ картинки — корень. Волоски, тёмные края, полоса блика
    t = T(w, h, p, HAIR[1]); y = 1 - t.v / t.H; x = t.u / t.W; g = mix(mix(HAIR[0], HAIR[1], st(.0, .26, y)), HAIR[2], st(.30, .78, y)); g = mix(g, HAIR[3], st(.80, 1, y) * .6)
    f1 = gaussian_filter1d(gaussian_filter1d(R.rand(h, w), .9, axis=1), 70, axis=0); f1 = (f1 - f1.mean()) / f1.std(); f2 = gaussian_filter1d(gaussian_filter1d(R.rand(h, w), 4.5, axis=1), 120, axis=0); f2 = (f2 - f2.mean()) / f2.std()
    g = g * (1 + .06 * f1 + .13 * f2)[..., None]; ln = np.clip(-f2 - .7, 0, 1); g = mix(g, HAIR[0] * .75, ln * .75); g = mix(g, rgb("f9e8c2"), np.clip(f2 + .3 * f1 - .9, 0, 1) * .6)
    e = np.abs(x * 2 - 1); g = mix(g, HAIR[0] * .85, st(.72, 1.0, e) * .75); b = np.exp(-((y - .27 - .025 * f2 - .012 * f1) / .050) ** 2) * (1 - st(.55, .95, e)); g = mix(g, HAIR[4], np.clip(b * 1.1, 0, .92)); b2 = np.exp(-((y - .56 - .02 * f2) / .035) ** 2) * (1 - st(.4, .8, e)); g = mix(g, rgb("fbe3b4"), b2 * .45)
    return np.clip(g, 0, 1), t.m
def braid(w, h, p):
    t = T(w, h, p, HAIR[1]); y = 1 - t.v / t.H; f = lambda q: (lambda a: (a - a.mean()) / a.std())(gaussian_filter1d(gaussian_filter1d(R.rand(h, w), q, axis=1, mode='wrap'), h * .8, axis=0)); f1, f2 = f(.9), f(4)
    g = mix(mix(HAIR[1], HAIR[2], .45), HAIR[2], st(.1, .8, y)) * (1 + .06 * f1 + .07 * f2)[..., None]; g = mix(g, HAIR[1] * .8, np.clip(-f2 - .7, 0, 1) * .7); g = mix(g, rgb("fbe7bd"), np.clip(f2 - .7, 0, 1) * .6); return np.clip(g, 0, 1), t.m
def pauldron(w, h, p):
    t = T(w, h, p, rgb("7c4529")); t.leather(1.3, .5); a = 1 - t.v / t.H; t.mul(1.12 - .40 * (1 - a)); t.over(LEA_L, .5 * np.exp(-((a - .62) / .12) ** 2) * np.exp(-((t.u / t.W - .5) / .24) ** 2)); t.over(rgb("e9b478"), .5 * st(.86, .97, a)); t.seam(t.e, 7); t.stitch(t.e, t.u, 9.6, rgb("f0d9a8"))
    x = np.abs(t.u - t.W / 2); y = t.v - t.H * .46; d = np.abs(np.hypot(x * .62, y) - 9 - 2.4 * np.cos(x * .32)); t.over(LEA_D * .7, (1 - st(.5, 1.3, d)) * .85); t.over(LEA_L, (1 - st(.4, 1.0, np.abs(d - 1.7))) * .5); d = np.abs(x * .8 + np.abs(y) - 4.6); t.over(GOLD, (1 - st(1.0, 1.7, d))); return t.out()
def panel(w, h, p):
    # пола: низ картинки — пояс; золотая кайма, вышитый стебель
    t = T(w, h, p, WINE); y = 1 - t.v / t.H; f = np.sin(t.u * .105 + 1.2 * np.sin(y * 3)) + .3 * noise(h, w, 30, 6); t.c = mix(WINE_D * 1.1, WINE, st(-1.1, .35, f)); t.over(rgb("d4606a"), st(.6, 1.35, f) * .5); t.cloth(1.1); t.mul(1.0 - .25 * st(.75, 1, 1 - y)); L = y * t.H; B = t.H - L; e = np.minimum(np.minimum(t.u, t.W - t.u), B)
    t.over(WINE_D * .8, (1 - st(17, 18, e)) * .85); g = GOLD * (1 + .22 * np.sin((t.u + t.v) * 1.5))[..., None]
    for at, wd in ((3, 3.2), (18, 1.6)): k = 1 - st(wd / 2, wd / 2 + .6, np.abs(e - at)); t.c = mix(t.c, g, k); t.m[..., 1] = np.maximum(t.m[..., 1], k * .6); t.m[..., 0] = np.maximum(t.m[..., 0], k * .5)
    s = np.where(B < np.minimum(t.u, t.W - t.u), t.u, t.v); q = (s % 15) - 7.5; z = e - 10.5; r = np.hypot(q, z)
    for k in ((1 - st(.4, 1.0, np.abs(r - 4.6))), (1 - st(.4, 1.0, np.abs(np.abs(q) + np.abs(z) - 2.6))), (1 - st(.5, 1.1, np.abs(np.hypot(np.abs(q) - 7.5, z) - 1.6)))): t.c = mix(t.c, g, k * (e < 18) * (e > 4.6))
    x = t.u - t.W / 2; sw = 11 * np.sin(L * .045); vine = np.abs(x - sw); m = (B > 26) * (L > 40); t.c = mix(t.c, g, (1 - st(.7, 1.5, vine)) * m)
    for i, yy in enumerate(np.arange(60, t.H - 40, 24)):
        s_ = 1 if i % 2 else -1; cx = 11 * np.sin(yy * .045) + s_ * 12; dx, dy = x - cx, L - yy; a = s_ * .6; u_, v_ = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a); l = np.hypot(u_ / 9.5, v_ / 4.2); t.c = mix(t.c, g, (1 - st(.86, 1.0, l)) * .95); t.over(WINE_D, (1 - st(.35, .9, np.abs(v_))) * (l < .8))
    return t.out()
def normal(c, k):       # рельеф из рисунка: тёмное — глубже
    from scipy.ndimage import sobel
    L = gaussian_filter(lum(c), .8); L = L - gaussian_filter(L, 12) * .85; gx, gy = sobel(L, 1) * k, sobel(L, 0) * k; n = np.dstack([-gx, gy, np.ones_like(L)]); n /= np.linalg.norm(n, axis=2, keepdims=True); return ((n * .5 + .5) * 255 + .5).astype(np.uint8)

# ───── основа ─────
def find(d, k): return sorted(glob.glob(os.path.join(d, "*" + k + ("" if k.endswith(".png") else "*.png"))))[0]
def load(p): return np.asarray(Image.open(p).convert("RGBA")).astype(float) / 255
lum = lambda c: c[..., :3] @ np.array([.3, .59, .11])
def shade(c, ao, k, skin=False, metal=0.0, hatch=1.0):
    a = np.clip(ao + (1 - ao) * np.asarray(metal) * .6, 0, 1)[..., None]; a = np.clip(a * 1.12, 0, 1); t = np.array([1.0, .62, .58]) if skin else np.array([.62, .46, .60]); q = 1 - (1 - a) * k; c = c.copy(); c[..., :3] *= q + (1 - q) * t * .55
    if not skin:            # штриховка кистью в тени
        h, w = ao.shape; yy, xx = np.mgrid[0:h, 0:w]; j = gaussian_filter(R.rand(h, w), 9); j = (j - j.mean()) / j.std(); s = np.sin((xx * .8 + yy) * .62 + j * 1.6); hk = st(.35, .8, s) * st(.92, .62, a[..., 0]) * .34 * hatch * (1 - np.asarray(metal)); c[..., :3] *= (1 - hk[..., None] * (1 - t))
        c[..., :3] = (c[..., :3] - .5) * 1.06 + .5
    return c
def tops(p, pos):
    c = load(p); L = lum(c); h, w = L.shape; al = c[..., 3] > .5; sl = np.abs(pos[..., 0]) > 0.152; sl[np.isnan(pos[..., 0])] = np.arange(h)[:, None].repeat(w, 1)[np.isnan(pos[..., 0])] < 985
    blue = (c[..., 2] - c[..., 0] > .08); blue |= gaussian_filter(blue.astype(float), 5) > .10
    base = L.copy(); base[blue] = np.nan; wgt = (~blue).astype(float) * al; f = gaussian_filter(np.nan_to_num(base) * wgt, 14) / (gaussian_filter(wgt, 14) + 1e-6); L = np.where(blue | (L < .72), f, L)
    r = gaussian_filter(L, 1.2); fold = np.clip((r - np.nanmedian(r[al])) * 5.5, -1, .8)
    yy, xx = np.mgrid[0:h, 0:w]; big = noise(h, w, 22, 14); br = noise(h, w, 16, 2.6); wv = np.sin(xx * 2 * np.pi / 5) * np.sin(yy * 2 * np.pi / 5)
    lin = CREAM * (1 + .16 * fold + .018 * wv + .022 * br)[..., None]; lin = mix(lin, lin * np.array([.86, .82, .92]), np.clip(-fold, 0, 1) * .8)
    z = pos[..., 2]; zf = np.nan_to_num(z, nan=1.0)
    win = mix(WINE_D * 1.25, WINE, st(-.7, .35, fold + .12 * br)); win = mix(win, rgb("d4606a"), st(.25, .9, fold + .1 * big) * .55); win = win * (1 + .030 * wv + .03 * big)[..., None]
    win = mix(win, win * np.array([.72, .62, .80]), st(.93, .83, zf) * .55); o = np.where(sl[..., None], lin, win); m = np.zeros((h, w, 3))
    d = distance_transform_edt(np.pad(al, 1))[1:-1, 1:-1]; body = ~sl & al
    def gl(k, col=GOLD):
        nonlocal o; k = np.clip(k * body, 0, 1); g = col * (1 + .25 * np.sin((xx + yy) * .55) + .06 * br)[..., None]; o = mix(o, g, k); m[..., 1] = np.maximum(m[..., 1], k * .5); m[..., 2] = np.maximum(m[..., 2], k * .7)
    ds = distance_transform_edt(~(sl & al)); edge = d
    o = mix(o, o * .45, body * (1 - st(1.2, 2.4, np.abs(edge - 20)))); gl(1 - st(5.5, 7, np.abs(edge - 12)))
    # кайма подола: золотой узор на тёмной полосе (по высоте на теле)
    B = zf - .782 + 0; band_ = body & (zf < .846); o = np.where(band_[..., None], mix(o, WINE_D * .85, .75), o)
    gl((1 - st(.0012, .0020, np.abs(zf - .846)))); 
    ang = np.arctan2(np.nan_to_num(pos[..., 0]), np.nan_to_num(pos[..., 1])) * .150; q = (ang % .034) - .017; t = zf - .822; r_ = np.hypot(q, t)
    gl((1 - st(.0008, .0016, np.abs(r_ - .0105))) * band_); gl((1 - st(.0008, .0016, np.abs(np.abs(q) + np.abs(t) - .0060))) * band_); gl((1 - st(.0012, .0022, r_)) * band_); q2 = ((ang + .017) % .034) - .017; gl((1 - st(.0007, .0014, np.abs(np.hypot(q2 * 1.8, t) - .0085))) * band_ * (np.abs(q2) < .006))
    # вертикальные швы и вышивка на груди/спине
    X_ = np.nan_to_num(pos[..., 0]); 
    for s in (-.062, .062): dd = np.abs(X_ - s); o = mix(o, o * .5, body * (zf > 1.01) * (1 - st(.0005, .0012, dd))); st_ = body * (zf > 1.01) * (1 - st(.0004, .0009, np.abs(dd - .0030))) * ((zf * 1000 % 5) > 1.6); o = mix(o, rgb("f0c987"), st_ * .9)
    dd = np.abs(np.abs(X_) - .152); o = mix(o, o * .45, al * (1 - st(.0036, .0048, dd))); body_, body = body, al; gl(1 - st(.0020, .0028, dd)); body = body_
    back = body & (np.nan_to_num(pos[..., 1]) < 0); cx = np.hypot(X_, zf - 1.165); th = np.arctan2(X_, zf - 1.165)
    gl((1 - st(.0008, .0018, np.abs(cx - (.030 + .007 * np.cos(8 * th))))) * back); gl((1 - st(.0008, .0016, np.abs(cx - .013))) * back); gl((1 - st(.0008, .0016, np.abs(np.abs(np.sin(4 * th)) * cx - .0))) * back * (cx > .013) * (cx < .023))
    # манжеты и шов рукава
    cu = sl & al & (np.abs(X_) > .50); o = mix(o, o * np.array([.93, .86, .80]), cu * .6)
    return np.dstack([np.clip(o, 0, 1), c[..., 3]]), m
def relight(c, dark, mid, light, lo=.02, hi=.98):
    L = lum(c); al = c[..., 3] > .5; a, b = np.quantile(L[al], [lo, hi]); k = np.clip((L - a) / (b - a + 1e-6), 0, 1); return mix(mix(dark, mid, st(0, .5, k)), light, st(.5, 1, k)), k
def bottoms(p):
    c = load(p); h, w = c.shape[:2]; o, k = relight(c, rgb("2f1d1c"), rgb("6a4634"), rgb("a77a58")); o = o * (1 + .05 * noise(h, w, 8, 8) + .03 * noise(h, w, .8, .8))[..., None]; return np.dstack([np.clip(o, 0, 1), c[..., 3]]), np.zeros((h, w, 3))
def shoes(p, pos):
    c = load(p); h, w = c.shape[:2]; o, k = relight(c, rgb("2a1511"), rgb("6b3b25"), rgb("b87c4c"), .05, .97)
    z = np.nan_to_num(pos[..., 2], nan=.05); o = mix(o, rgb("33201b"), 1 - st(.014, .018, z)); o = mix(o, rgb("d9a468"), (1 - st(.0006, .0016, np.abs(z - .0195))) * .7)
    o = o * (1 + .06 * noise(h, w, 5, 5) + .03 * noise(h, w, .8, .8))[..., None]; m = np.zeros((h, w, 3)); m[..., 1] = .45; return np.dstack([np.clip(o, 0, 1), c[..., 3]]), m
def skin(p, pos):
    c = load(p); h, w = c.shape[:2]; s = h / 2048; o = c[..., :3].copy(); yy, xx = np.mgrid[0:h, 0:w]
    mn, mx = o.min(-1), o.max(-1); L = lum(c); z = np.nan_to_num(pos[..., 2], nan=0); X_ = np.abs(np.nan_to_num(pos[..., 0])); has = ~np.isnan(pos[..., 2])
    scalp = (z > 1.33); hr = (L < .55) & (yy > 1590 * s) & (xx > 760 * s) & (xx < 1290 * s); o = np.where(hr[..., None], mix(HAIR[0], HAIR[1], st(.1, .5, L)), o)
    cami = (L < .62) & (yy < 930 * s) & (xx > 480 * s) & (xx < 1570 * s) & (yy < 940 * s) & (mx - mn < .12)
    k = gaussian_filter(np.clip(L / .33, 0, 1.4), 1.0); bl = rgb("eef0f3") * (.74 + .26 * np.clip(k, 0, 1))[..., None] * (1 + .015 * noise(h, w, 3, 3))[..., None]
    xc = np.abs(xx / s - 1023); pl = np.abs((xc % 26) - 13); bl = mix(bl, rgb("b9c0d2"), ((1 - st(.8, 2.2, pl)) * (xc > 24) * (xc < 150) * .75)); bl = mix(bl, rgb("a9b2c8"), (1 - st(1.0, 2.4, np.abs(xc - 20))) * .9)
    bd = np.hypot(xc, ((yy / s) % 46) - 23); bl = mix(bl, rgb("7d6a4a"), 1 - st(6.5, 8.5, bd)); bl = mix(bl, GOLD, 1 - st(5.0, 6.5, bd)); o = np.where(cami[..., None], bl, o)
    lace = (L < .3) & (yy < 480 * s) & (xx > 480 * s) & (xx < 1570 * s); o = np.where(lace[..., None], rgb("f4f4f6"), o)
    ti = (L < .62) & ~cami & ~hr & has & (z < .95) ; q = gaussian_filter(L, 1); o = np.where(ti[..., None], mix(rgb("2a1c24"), rgb("7a5a5c"), st(.05, .5, q)), o)
    gv = has & (X_ > .548) & (X_ < .618) & (z > 1.1); xx_ = (X_ - .548) / .07; br = noise(h, w, 4, 4); g = mix(LEA_D * 1.25, LEA, st(-3.5, 1.2, br)) * (1.12 - .25 * xx_)[..., None]; g = mix(g, rgb("d9a468"), (1 - st(.02, .05, np.abs(xx_ - .95))) * .9); g = mix(g, LEA_D * .6, 1 - st(.01, .03, np.abs(xx_ - .87))); g = mix(g, rgb("e9cf9a"), (1 - st(.01, .025, np.abs(xx_ - .80))) * ((yy % 9) > 3)); o = np.where(gv[..., None], g, o)
    m = np.zeros((h, w, 3)); o = o * (1 + .008 * noise(h, w, 6, 6))[..., None]; return np.dstack([np.clip(o, 0, 1), c[..., 3]]), m
HAIR = [rgb("62392c"), rgb("b07c4e"), rgb("e2b980"), rgb("e9a9a0"), rgb("fff6e2")]      # корни, основа, светлая, кончики, блик
def hairpic(p):
    c = load(p); h, w = c.shape[:2]; L = gaussian_filter(lum(c), 1); y = (np.arange(h) / h)[:, None].repeat(w, 1)
    hl = st(.55, .80, L); g = mix(mix(HAIR[0], HAIR[1], st(.0, .34, y)), HAIR[2], st(.38, .80, y)); g = mix(g, HAIR[3], st(.78, 1.0, y) * .75)
    loc = np.clip((L - gaussian_filter(L, 40)) * 4, -1, 1); g = g * (1 + .30 * loc)[..., None]
    # пряди: тонкие и крупные мазки вдоль волоса
    f1 = gaussian_filter1d(R.rand(h, w), 1.1, axis=1, mode='wrap'); f1 = gaussian_filter1d(f1, 90, axis=0, mode='wrap'); f1 = (f1 - f1.mean()) / f1.std()
    f2 = gaussian_filter1d(R.rand(h, w), 5.5, axis=1, mode='wrap'); f2 = gaussian_filter1d(f2, 130, axis=0, mode='wrap'); f2 = (f2 - f2.mean()) / f2.std()
    g = g * (1 + .055 * f1 + .13 * f2)[..., None]; g = mix(g, HAIR[0] * .9, np.clip(f2 - .9, 0, 1) * .55 * (1 - hl)); g = mix(g, rgb("f6e3bd"), np.clip(f1 * .5 + f2 * .5 - 1.0, 0, 1) * .6)
    f3 = gaussian_filter1d(gaussian_filter1d(R.rand(h, w), 13, axis=1, mode='wrap'), 170, axis=0, mode='wrap'); f3 = (f3 - f3.mean()) / f3.std(); g = mix(g, g * np.array([.76, .66, .64]), st(.35, 1.1, f3) * .75 * (1 - hl)); g = mix(g, rgb('fbe7bd'), st(.5, 1.3, -f3) * .38)
    g = mix(g, HAIR[4], hl * np.clip(.62 + .22 * f1 + .12 * f2, 0, .9)); return np.dstack([np.clip(g, 0, 1), c[..., 3]])
def hue(c, col, k=1.0):
    L = lum(c)[..., None]; return np.clip(L / max(lum(col[None])[0], .05) * col, 0, 1) * k + c[..., :3] * (1 - k)
def other(name, d):
    f = lambda k: find(d, k)
    if "HAIR" in name: return hairpic(f("Hair_00_" + name[-2:]))
    if "EyeIris" in name:
        c = load(f("EyeIris")); L = lum(c); o = mix(mix(rgb("1a1c40"), rgb("2f7fd0"), st(.05, .42, L)), rgb("a6f0fa"), st(.40, .80, L)); return np.dstack([o, c[..., 3]])
    if "FaceBrow" in name: c = load(f("FaceBrow")); return np.dstack([hue(c, HAIR[1] * .8), c[..., 3]])
    if "Face_00_SKIN" in name:
        c = load(f("Face_00.png")); L = lum(c); h, w = L.shape; yy, xx = np.mgrid[0:h, 0:w] / h; dk = st(.62, .45, L) * ((yy < .68) | (np.abs(xx - .5) > .3)) * ~((np.abs(xx - .5) < .12) & (yy > .6)); o = mix(c[..., :3], mix(HAIR[0], HAIR[1], st(.05, .4, L)), dk)
        for s in (-1, 1):       # румянец мазками
            r = np.hypot((xx - .5 - s * .142) / .055, (yy - .655) / .034); b = np.exp(-r ** 2 * 1.1) * .42; hs = (np.sin((xx * s * 1.2 + yy) * 520) > .55) * (r < .75) * .22; o = mix(o, rgb("ff9a86"), np.clip(b + hs, 0, .6))
        r = np.hypot((xx - .5) / .022, (yy - .662) / .014); o = mix(o, rgb("ff9f8c"), np.exp(-r ** 2) * .32); r = np.hypot((xx - .5) / .030, (yy - .765) / .010); o = mix(o, rgb("f08a80"), np.exp(-r ** 2) * .30)
        return np.dstack([o, c[..., 3]])
    return None
