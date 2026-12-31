"""Призрачный жнец: плащ с капюшоном, в темноте горят глаза, в руке маленькая коса"""
from mobkit import *
SCALE = .041
def body(p):
    m = Mix(p); x, y, z = p.T; h = ell(p, (0, 18.4, .4), (7.8, 7.4, 7.2)); h = smin(h, tube(p, ((0, 22.6, -2.0), (0, 25.4, -5.4), (.4, 25.2, -8.4)), (4.0, 2.2, .7), 9), 2.0); h = smax(h, -ell(p, (0, 17.4, 7.2), (5.4, 5.3, 4.6)), .9); m.add("cloak", h)
    m.add("dark", ell(p, (0, 17.6, 1.6), (5.9, 5.7, 5.2))); th = np.arctan2(x, z); r = np.hypot(x, z); t = np.clip((13.6 - y) / 11, 0, 1); R = 4.4 + 3.4 * t ** .8 + (.55 * np.sin(th * 7 + .6)) * t; m.add("cloak", smax(smax(r - R, y - 14, 1.5), 2.6 + 1.0 * np.sin(th * 5) - y, .8) * .8, 1.2)
    m.add("clasp", ell(p, (0, 11.6, 5.0), (1.3, 1.3, .8)), .15); return m
def arm(p, s):
    m = Mix(p); m.add("cloak", tube(p, ((s * 4.6, 12.4, .6), (s * 7.6, 10.4, 2.4), (s * 8.8, 8.8, 5.0)), (1.8, 2.0, 2.5), 8)); m.add("hand", ell(p, (s * 9.0, 8.6, 6.6), (1.55, 1.5, 1.6)), .15)
    if s > 0: m.add("wood", tube(p, ((9.2, 1.4, 7.4), (9.0, 21.6, 7.4)), (.55, .55), 2, sm=False), .05); q = p - V(9.0, 15.6, 7.4); rr = np.hypot(q[:, 1], q[:, 2]); a = np.arctan2(q[:, 1], q[:, 2]); wd = 1.15 * st(-.1, 1.5, a) * (a < 2.0) + .06; m.add("blade", np.maximum(np.hypot(np.maximum(np.abs(rr - 6.2) - wd, 0), np.maximum(np.abs(q[:, 0]) - .08, 0)) - .22, np.maximum(-a - .05, a - 1.62) * 5) * .7, .1)
    return m
PARTS = {"Body": (body, (-8.8, 1, -10), (8.8, 28, 9), (0, 0, 0), .76)}
side(PARTS, "Arm", arm, (2.4, .4, -2.4), (12, 23.6, 15), (5, 12.4, .8), .12)
def paint(nm, b):
    x, y, z = b.p.T; coat(b, "6062b4", "8a8ee0", "4a4596", "2b2768", 3, 25, g=.5); b.over(rgb("9a6fd0"), .7 * st(8, 2, y) * b.on("cloak")); fold(b, .8); dye(b, b.on("cloak") * st(.10, .30, b.cv) * (nm == "Body") * (z > 2) * (y > 11), "b3b4f2"); dye(b, b.on("dark"), "1b1740", g=.3); dye(b, b.on("clasp"), "ffd46a", "ffe79a", g=.9); dye(b, b.on("hand"), "e6e4fa", "ffffff"); dye(b, b.on("wood"), "8a5a48"); dye(b, b.on("blade"), "cfe0f4", "ffffff", "9fb4dc", 14, 23, g=1.0)
    if nm == "Body":
        fr = st(.02, .18, b.n[:, 2]) * (z > 3) * b.on("dark")
        for s in (-1, 1): k = disc(b, s * 2.5, 17.8, 1.15, 1.5) * fr; b.over(rgb("ffd84e"), k); b.over(rgb("fff7c4"), disc(b, s * 2.5, 17.5, .6, .9) * k); b.lit = np.maximum(b.lit, .7 * k); cheek(b, s * 4.0, 15.4, 1.1, .6, fr, rgb("8a5ac8"))
        smile(b, .7, 15.2, .35, .15, fr, rgb("ffd84e"))
