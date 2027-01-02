"""Шест на поляне топотунов: тёсаное дерево, верёвка, на верху резное синее перо в золотом кольце. Высота 120 мер = 6 м"""
from birdkit import *
UNIT, STEP, SCALE, BACK, TRIS, BUMP, SHUT = 40.0, .30, .05, True, 5000, 0.0, ""
STONE = [(np.sin(a) * 4.2, .2, np.cos(a) * 4.2, r) for a, r in ((0, 2.3), (1.1, 1.9), (2.1, 2.5), (3.2, 2.0), (4.2, 2.4), (5.3, 2.1))]
def low(p):
    m = Mix(p); m.add("wood", tube(p, ((0, -6, 0), (.3, 20, .2), (-.25, 41, 0)), (1.85, 1.6, 1.45), 10))
    for i, (x, y, z, r) in enumerate(STONE): m.add("stone", rock(p, (x, y, z), (r * 1.2, r, r * 1.1), i), .1)
    return m
def high(p):
    m = Mix(p); m.add("wood", tube(p, ((-.25, 39, 0), (.1, 80, 0), (0, 117, 0)), (1.45, 1.25, 1.05), 10))
    for y in (74, 75.1, 76.2, 110.5, 111.6, 112.7): m.add("rope", np.hypot(np.hypot(p[:, 0], p[:, 2]) - 1.45, p[:, 1] - y) - .6)
    m.add("gold", ell(p, (0, 117.4, 0), (1.9, 1.3, 1.9)), .3); m.add("gold", np.hypot(np.hypot(p[:, 0], p[:, 1] - 122.3) - 4.0, p[:, 2]) - .62, .3)
    for a, l in ((-.62, 8.5), (.62, 8.5), (0, 11.5)): quill(m, p, "feather", (np.sin(a) * .6, 118.4, 0), (np.sin(a) * l, 118.4 + np.cos(a) * l, 0), 1.75, .5, (0, 0, 1))
    return m
PARTS = {"low": (low, (-8, -6, -8), (8, 42, 8), (0, 0, 0), .45), "high": (high, (-8.5, 38.5, -3), (8.5, 131, 3), (0, 0, 0), .55)}
def paint(nm, b):
    x, y, z = b.p.T; b.sh = rgb("2e1d18"); b.body[:] = 0; b.n1 = noise(b.p, (1.1, .12, 1.1), 1); b.n2 = noise(b.p, (2, .3, 2), 2); area(b, b.on("wood"), "a87847", dark="6a462a", stroke=.6, g=.12)
    for a, c in ((60, "2f78dc"), (63, "fdedcb"), (66, "2f78dc")): b.over(rgb(c), b.on("wood") * (1 - st(1.35, 1.5, np.abs(y - a))))
    area(b, b.on("rope"), "ecd095", dark="b08d4e", stroke=.5, g=.05); area(b, b.on("gold"), "f2bb45", dark="c07f28", stroke=.1, g=.9); w = b.on("feather"); area(b, w, "2f78dc", dark="1b459c", stroke=.3, g=.5); b.over(rgb("a9e0ff"), .9 * w * st(6.5, 10.5, np.hypot(x, y - 118.4)))
    w = b.on("stone"); b.n1 = noise(b.p, (.5, .5, .5), 3); area(b, w, "a7a9b4", dark="6d6f84", stroke=.4, g=.1); b.over(rgb("7fa84e"), .8 * w * st(.45, .8, b.n[:, 1] + .2 * b.n1)); shade(b, .75)
