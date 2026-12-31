"""Жнец взрослый: высокий, сутулый, рваный плащ, под капюшоном огни, рога из ветвей, большая коса"""
from mobkit import *
from wild import *
import lids
BACK, SHUT = False, ""

STEP, TRIS, SCALE = .22, 18000, .024
PIT = (1.45, 31.4, 7.0, (.95, .75, 2.0))
def body(p):
    m = Mix(p); x, y, z = p.T; h = ell(p, (0, 32.0, 2.6), (4.9, 5.4, 5.2)); h = smin(h, tube(p, ((0, 34.6, .4), (0, 35.0, -3.6), (0, 31.6, -7.4)), (3.6, 2.2, .6), 9), 2.0); h = smax(h, -ell(p, (0, 30.8, 8.6), (3.2, 4.2, 3.2)), .7); m.add("cloak", h); m.add("dark", ell(p, (0, 31.0, 3.2), (3.8, 4.4, 4.0)))
    m.add("cloak", ell(p, (0, 25.8, -.6), (7.2, 3.8, 4.8)), 1.6); th = np.arctan2(x, z + .6); r = np.hypot(x, (z + .6) * 1.15); t = np.clip((26 - y) / 24, 0, 1); R = 4.4 + 5.2 * t ** 1.3 + .7 * np.sin(th * 9 + .8 * np.sin(y * .2)) * t ** .6; rag = 1.0 + 4.6 * np.abs(np.sin(th * 3.5 + .7)) ** 1.5 + 1.2 * np.sin(th * 11); m.add("cloak", smax(smax(r - R, y - 26, 1.4), rag - y, .5) * .7, 1.2)
    for i, a in enumerate(np.radians(np.arange(-150, 181, 30))): s, c = np.sin(a), np.cos(a); m.add("mantle", leaf(p, (s * 4.4, 27.6, c * 3.2 - .4), (s * 9.2, 19.4 - 2.4 * (i % 2), c * 6.6 - .6), 2.5, .55, (s, .5, c), tip=.7), .5)
    m.add("clasp", ell(p, (0, 26.0, 4.9), (1.2, 1.2, .7)), .1)
    for s in (-1, 1):
        A = ((s * 2.6, 36.0, 2.0), (s * 6.0, 39.4, .6), (s * 6.8, 43.6, 1.6), (s * 10.0, 46.4, .6)); m.add("horn", tube(p, A, (1.05, .85, .6, .15), 14), .4); m.add("horn", tube(p, ((s * 6.2, 40.4, .8), (s * 9.4, 41.0, 1.8), (s * 11.2, 43.0, 2.4)), (.65, .45, .12), 8), .2); m.add("horn", tube(p, ((s * 6.8, 43.6, 1.6), (s * 5.4, 46.6, 2.6)), (.55, .12), 5), .2)
    pits(m, p, *PIT, .3); return m
def arm(p, s):
    m = Mix(p); m.add("cloak", tube(p, ((s * 5.8, 25.6, 0), (s * 9.6, 20.4, 1.6), (s * 9.8, 17.8, 6.0)), (2.0, 2.1, 2.7), 10)); tufts(m, p, "cloak", [((s * 9.6, 18.8, 3.4), (s * 10.6, 9.6, 2.0), 1.9, (0, 0, .5)), ((s * 9.8, 17.6, 5.4), (s * 11.0, 11.6, 5.6), 1.5, (0, 0, .3))], 1.0); m.add("hand", ell(p, (s * 9.8, 17.6, 8.2), (1.2, 1.3, 1.3)), .2)
    if s > 0:
        X, Z = 9.8, 9.2; m.add("wood", tube(p, ((X, .6, Z), (X + .5, 14.0, Z + .3), (X - .3, 28.0, Z), (X, 38.4, Z)), (.62, .55, .6, .7), 14), .05); q = p - V(X, 25.4, Z + .4); rr = np.hypot(q[:, 1], q[:, 2]); a = np.arctan2(q[:, 2], q[:, 1]); wd = 1.9 * np.clip(1 - a / 1.55, 0, 1) ** .75; m.add("blade", smax(np.hypot(np.maximum(np.abs(rr - 12.4 + wd * .4) - wd, 0), np.maximum(np.abs(q[:, 0]) - .10, 0)) - .20, np.maximum(-a - .02, a - 1.55) * rr, .1), .05); m.add("clasp", ell(p, (X, 37.6, Z), (1.15, 1.5, 1.15)), .1)
        for k in range(3): m.add("hand", tube(p, ((X - 1.0, 16.8 + k * .8, 8.6), (X, 16.8 + k * .8, 10.2), (X + 1.0, 16.8 + k * .8, 9.4)), (.38, .38, .3), 6), .1)
    else:
        for k in (-.8, 0, .8): m.add("hand", tube(p, ((-9.8 + k * .8, 17.2, 9.0), (-9.8 + k * 1.5, 16.0, 11.4), (-9.8 + k * 1.4, 13.6, 12.2)), (.5, .36, .08), 8), .2)
    return m
PARTS = {"Body": (body, (-12, .2, -11), (12, 47.4, 10.6), (0, 0, 0), .72)}
side(PARTS, "Arm", arm, (3.2, .2, -2.8), (13.4, 40, 23), (5.8, 25.2, 0), .14)
def paint(nm, b):
    x, y, z = b.p.T; pelt(b, "3f4180", "20204c", "7274b8", (18, 3, 18), .55); b.g[:] = .28; b.over(rgb("5a3a8a"), .8 * st(14, 2, y) * b.on("cloak")); shade(b); area(b, b.on("mantle"), "55508e", dark="2c2858", stroke=.6, g=.3); b.over(rgb("9a98dc"), .55 * b.on("mantle", "cloak") * st(.12, .4, b.cv)); area(b, b.on("dark"), "120f28", g=0, stroke=0); area(b, b.on("hand"), "d8d2e6", dark="8a82a8", g=.4); w = b.on("clasp"); area(b, w, "e8b04a", dark="8a5a2c", stroke=.3, g=.9); area(b, b.on("wood"), "5a4038", dark="2f2226", stroke=.7, g=.25)
    w = b.on("blade"); area(b, w, "a9b4d0", dark="66719a", stroke=.4, g=.95); b.over(rgb("f0f6ff"), .8 * w * st(.06, .2, b.cv)); w = b.on("horn"); area(b, w, "8a7468", dark="4a3c40", stroke=.6, g=.3); b.over(rgb("e2d2b8"), .7 * w * st(40, 46, y))
    if nm == "Body": glowpits(b, *PIT, "ffb83c", "fff4c0", "120f28", .72, .9)
