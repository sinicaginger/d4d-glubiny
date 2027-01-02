"""Кормушка топотунов: выдолбленное бревно на рогатинах, внутри зелень и ягоды. Мера — 5 см, вдоль X"""
from birdkit import *
UNIT, STEP, SCALE, BACK, TRIS, BUMP, SHUT = 36.0, .32, .05, True, 8000, 0.0, ""
_r = np.random.RandomState(9); BER = [(x, 16.0 + _r.rand() * .9, (_r.rand() - .5) * 5.4, .95 + .45 * _r.rand()) for x in np.linspace(-20, 20, 30)]
LEAF = [(x, (_r.rand() - .5) * 4, _r.rand() * 6.28, _r.rand()) for x in np.linspace(-21, 21, 30)]
def feeder(p):
    m = Mix(p); x, y, z = p.T; R = 6.0 + .25 * np.sin(x * .35) ; r = np.hypot(y - 13.6, z); log = np.maximum(r - R, np.abs(x) - 25); log = smax(log, y - 16.6 - .25 * np.sin(x * .5), .5); m.add("wood", smax(log, -np.maximum(np.hypot(y - 14.4, z) - 4.5, np.abs(x) - 22.6), .5) * .9)
    for s in (-1, 1):
        for q in (-1, 1): m.add("leg", tube(p, ((s * 17, -2, q * 7.2), (s * 17, 7, q * 4.6), (s * 17.3, 18.5, q * 7.4)), (1.35, 1.25, .95), 9), .35)
        m.add("leg", cone(p, (s * 17, 7.4, -6), (s * 17, 7.4, 6), .8, .8), .3); m.add("rope", np.maximum(np.abs(r - R - .3) - .5, np.abs(np.abs(x - s * 21.6) - .55) - .45) * .8, .1)
    m.add("green", np.maximum(np.hypot(y - 12.4, z * 1.05) - 4.6, np.abs(x) - 22) * .8)
    for X, Z, a, h in LEAF: d = V(np.sin(a), 0, np.cos(a)); quill(m, p, "green", (X, 14.6, Z), (X + d[0] * 4.2, 17.2 + h * 1.6, np.clip(Z + d[2] * 4.2, -5.6, 5.6)), 1.25, .28, (0, 1, .2), bend=.6)
    for X, Y, Z, q in BER: m.add("berry", ell(p, (X, Y, Z), (q, q, q)))
    return m
PARTS = {"feeder": (feeder, (-26.5, -2, -9.5), (26.5, 21, 9.5), (0, 0, 0), 1.0)}
def paint(nm, b):
    x, y, z = b.p.T; b.sh = rgb("2e1d18"); b.body[:] = 0; b.n1 = noise(b.p, (.10, .9, .9), 1); b.n2 = noise(b.p, (.2, 1.8, 1.8), 2); w = b.on("wood"); r = np.hypot(y - 13.6, z); area(b, w, "8e6239", dark="5b3b24", stroke=.7, g=.12); cut = w * np.maximum(st(24.4, 24.9, np.abs(x)), st(16.0, 16.35, y)); cut = np.maximum(cut, w * st(5.0, 4.6, r)); area(b, cut, "d9ab6c", dark="b07f48", stroke=.4, g=.1); b.over(rgb("a06f3c"), .6 * w * st(24.6, 24.9, np.abs(x)) * st(.3, .8, np.sin(r * 5)))
    b.n1 = noise(b.p, (.9, .15, .9), 3); area(b, b.on("leg"), "76502f", dark="4a3020", stroke=.6, g=.1); area(b, b.on("rope"), "e6c987", dark="b08d4e", stroke=.5, g=.05); w = b.on("green"); area(b, w, "5fa83c", dark="2f6b2c", stroke=.4, g=.3); b.over(rgb("a8dc62"), .7 * w * st(.05, .3, b.cv)); w = b.on("berry"); area(b, w, "d8354f", dark="8e1b3c", stroke=.2, g=.9); b.over(rgb("ff8a7a"), .5 * w * st(.3, .9, b.n[:, 1])); shade(b, .8)
