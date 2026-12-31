"""Панцирный жук: блестящий купол, рог-рогатка"""
from mobkit import *
SCALE = .052
def body(p):
    m = Mix(p); x, y, z = p.T; m.add("under", ell(p, (0, 5.6, -2.4), (7.2, 3.6, 8.6))); d = smax(ell(p, (0, 5.4, -3.2), (9.2, 9.6, 10.2)), 4.8 - y, .9); d = d + .55 * np.exp(-(x / .55) ** 2) * st(5, 8, y) * (z < 4.5)
    m.add("shell", d * .9, .3); m.add("neck", ell(p, (0, 7.6, 4.8), (6.6, 5.4, 3.4)), .4); m.add("head", ell(p, (0, 7.4, 8.6), (5.5, 4.9, 4.6)), .3); brow(m, p, 2.4, 10.0, 12.2, 1.3, .42, .55)
    m.add("horn", tube(p, ((0, 11.0, 9.6), (0, 14.4, 11.4), (0, 16.6, 11.0)), (1.6, 1.25, 1.1), 9), .5)
    for s in (-1, 1): m.add("horn", tube(p, ((0, 16.2, 11.1), (s * 1.9, 17.6, 10.9), (s * 2.9, 19.6, 11.4)), (1.1, .95, .55), 8), .3); m.add("head", ell(p, (s * 3.4, 5.6, 10.0), (2.2, 1.9, 2.2)), 1.4)
    return m
PARTS = {"Body": (body, (-10, 1.4, -14.2), (10, 21, 14), (0, 0, 0), .80)}
for i in range(6): s = 1 if i % 2 else -1; z = (4.0, -2.4, -8.6)[i // 2]; bugleg(PARTS, i, s, ((5.4, 4.8, z), (9.4, 6.0, z * 1.25), (11.4, 3.6, z * 1.4), (12.0, 1.0, z * 1.5)), (1.45, 1.35, 1.2, 1.1))
def paint(nm, b):
    x, y, z = b.p.T; coat(b, "43a985", "7ee0b4", "2a7f78", "174c55", 4, 15, g=1.0); w = b.on("shell"); b.over(rgb("4f7fd0"), .55 * w * st(-4, -13, z)); b.over(rgb("123c48"), .9 * w * np.exp(-(x / .42) ** 2) * (z < 5)); fold(b)
    for a, h, c, r in ((4.6, 12.4, -1.6, 1.5), (6.2, 10.4, -7.0, 1.7), (3.2, 12.8, -8.0, 1.1)):
        for s in (-1, 1): dye(b, w * (1 - st(r - .12, r + .12, np.linalg.norm(b.p - V(s * a, h, c), axis=1))), "ffe07a", g=1.0)
    dye(b, b.on("under"), "f3c47c", "ffd894", "d99a5c", 2, 8); dye(b, b.on("neck"), "2c5f68", "3f8084", g=.8); dye(b, b.on("head"), "ffdf9a", "ffeab8", "f0b970", 3, 12, g=.6); dye(b, b.on("lid"), "2c5f68", g=.8); dye(b, b.on("horn"), "f2a03c", "ffc862", "d97f30", 10, 19, g=.95)
    dye(b, b.on("limb"), "2c5f68", "3f8084", g=.8); dye(b, b.on("sock"), "f2a03c", "ffc05a", g=.8)
    if nm == "Body": fr = front(b, "head", z=9); face(b, fr, 2.4, 7.9, 1.0, 3.9, 5.9, 1.2, "f5876c", mouth=(.7, 5.3, -.30, .15))
