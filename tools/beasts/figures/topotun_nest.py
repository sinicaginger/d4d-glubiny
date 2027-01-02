"""Гнездо топотуна: чаша из веток и соломы, синие перья и пух внутри, три голубоватых яйца в крапинку. Мера — 5 см, вокруг (0, 0, 0)"""
from birdkit import *
UNIT, STEP, SCALE, BACK, TRIS, BUMP, SHUT = 30.0, .30, .05, True, 14000, 0.0, ""
_r = np.random.RandomState(4)
TW = []
for k in range(130):        # ветки лежат по валику: снаружи, сверху и внутри
    a = _r.rand() * 2 * np.pi; f = -.9 + 3.6 * _r.rand(); L = .5 + .45 * _r.rand(); q = [f + d for d in np.array((-.5, 0, .5)) * _r.randn() * .9]; o = 1 + .10 * abs(_r.randn())
    TW.append((k % 3 if _r.rand() < .8 else 1, [(np.sin(a + t * L) * (13.6 + np.cos(g) * 3.4 * o), 4.1 + np.sin(g) * 3.7 * o, np.cos(a + t * L) * (13.6 + np.cos(g) * 3.4 * o)) for t, g in zip((0, .5, 1), q)], .42 + .36 * _r.rand()))
EGG = ((-4.0, 1.6, (.22, .10), 1.0), (3.9, 2.2, (-.16, .22), .95), (.2, -4.0, (.10, -.26), 1.04))
def egg(p, x, z, t, k): q = p - V(x, 6.2, z); q = np.c_[q[:, 0] - t[0] * q[:, 1], q[:, 1], q[:, 2] - t[1] * q[:, 1]] / k; w = 3.5 - .16 * q[:, 1]; return (np.sqrt((q[:, 0] / w) ** 2 + (q[:, 1] / 4.7) ** 2 + (q[:, 2] / w) ** 2 + 1e-9) - 1) * 3.0 * k
def nest(p):
    m = Mix(p); r = np.hypot(p[:, 0], p[:, 2]); y = p[:, 1]; bowl = np.hypot(r - 13.6 - .22 * (y - 4), (y - 3.6) * .85) - 2.7; m.add("base", bowl * .9); m.add("down", np.maximum(r - 13.5, np.abs(y - 1.4 - .016 * r * r) - .9) * .8, .6)
    for c, q, w in TW: m.add(("twig", "straw", "dark")[c], tube(p, q, (w * .7, w, w * .5), 8), .12)
    for a, h in ((.5, 0), (2.3, .6), (3.9, .2), (5.3, .5)): s, c = np.sin(a), np.cos(a); quill(m, p, "feather", (s * 9.0, 5.6, c * 9.0), (s * 17.5 + c * 2.5, 10.0 + h, c * 17.5 - s * 2.5), 1.5, .28, (-s * .5, 1, -c * .5), bend=.8)
    for i, a in enumerate(np.arange(0, 6.2, .33)): s, c = np.sin(a), np.cos(a); quill(m, p, "down", (s * 5.6, 2.6, c * 5.6), (s * 11.8 + c * 1.6 * (-1) ** i, 5.2 + .8 * (i % 2), c * 11.8 - s * 1.6 * (-1) ** i), 1.5, .4, (-s * .5, 1, -c * .5), bend=.6, k=.3)
    for e in EGG: m.add("egg", egg(p, *e), .0)
    m.d = smax(m.d, -.9 - y, .1); return m
PARTS = {"nest": (nest, (-21, -1, -21), (21, 12.4, 21), (0, 0, 0), 1.0)}
def paint(nm, b):
    x, y, z = b.p.T; b.sh = rgb("3a2418"); b.g[:] = .12; b.body[:] = 0; n = noise(b.p, (.5, .5, .5), 1); b.n1 = n; b.n2 = noise(b.p, (1.3, .6, 1.3), 2)
    for k, c, d in (("base", "8a6236", "4f3420"), ("twig", "a9783f", "6d4726"), ("straw", "e2bd6a", "a97f3a"), ("dark", "7c5636", "4a3020")): area(b, b.on(k), c, dark=d, stroke=.5, g=.12)
    b.over(rgb("fff0c0"), .35 * b.on("twig", "straw") * st(.1, .5, b.cv)); w = b.on("down"); area(b, w, "fdf0d2", dark="dcb887", stroke=.3, g=.1)
    w = b.on("feather"); r = np.hypot(x, z); area(b, w, "2f78dc", dark="1b459c", stroke=.3, g=.5); b.over(rgb("a9e0ff"), .9 * w * st(14.5, 17.5, r))
    w = b.on("egg"); area(b, w, "bfe6f4", stroke=0, g=.75); b.over(rgb("f2fbfb"), .7 * w * st(7, 10.5, y)); b.over(rgb("7fbfe0"), .5 * w * st(6, 3, y)); s1 = st(1.15, 1.45, noise(b.p, (2.0, 2.0, 2.0), 4)); s2 = st(1.5, 1.75, noise(b.p, (4.2, 4.2, 4.2), 5)); b.over(rgb("2f62b4"), .9 * w * np.maximum(s1, s2)); shade(b, .75)
