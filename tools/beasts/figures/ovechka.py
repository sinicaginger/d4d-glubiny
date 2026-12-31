"""Овечка: кудрявое облако с розовыми ушками"""
from toy import *
_r = np.random.RandomState(4); _i = np.arange(34); _y = 1 - 2 * (_i + .5) / 34; _t = _i * 2.39996
C = [(9.0 * .80 * np.sqrt(1 - u * u) * np.sin(t), 11.6 + 6.0 * .80 * u, -4.0 + 9.6 * .80 * np.sqrt(1 - u * u) * np.cos(t), 2.9 + _r.uniform(-.3, .4)) for u, t in zip(_y, _t)]
def body(p): m = Mix(p); m.add("wool", ell(p, (0, 11.6, -4.0), (8.0, 5.8, 8.6))); puffs(m, p, "wool", C, .9); return m
def head(p):
    m = Mix(p); m.add("skin", ell(p, (0, 13.6, 8.6), (5.6, 5.4, 5.2))); m.add("skin", ell(p, (0, 11.2, 12.4), (2.9, 2.1, 2.0)), 1.8); m.add("nose", ell(p, (0, 12.2, 14.2), (.85, .5, .4)), .1)
    puffs(m, p, "wool", [(0, 18.8, 7.6, 3.2), (3.4, 18.0, 6.6, 2.7), (-3.4, 18.0, 6.6, 2.7), (1.8, 18.0, 10.2, 2.1), (-1.8, 18.2, 10.1, 2.2), (0, 20.8, 6.2, 2.4), (4.6, 16.0, 5.0, 2.3), (-4.6, 16.0, 5.0, 2.3)], .7)
    for s in (-1, 1): m.add("ear", leaf(p, (s * 4.6, 15.2, 7.0), (s * 11.4, 12.4, 6.6), 2.1, .95, (0, .3, 1), groove=.7), .4); m.add("skin", ell(p, (s * 3.6, 11.4, 9.8), (2.4, 2.1, 2.4)), 1.8)
    return m
def tail(p): m = Mix(p); puffs(m, p, "wool", [(0, 12.4, -14.0, 2.5), (.8, 13.4, -15.2, 1.7)], .7); return m
PARTS = {"body": (body, (-11, 3, -15.6), (11, 20.4, 7.4), (0, 0, 0), .40), "head": (head, (-12.6, 8, 2), (12.6, 23.8, 15.2), (0, 12, 4), .42), "tail": (tail, (-3, 9.4, -17.4), (3, 15.6, -11), (0, 12, -12), .02)}
legs(PARTS, 3.6, (2.4, -8.4), 6.4, 1.95, (3, 6, -3), .07)
def paint(nm, b):
    x, y, z = b.p.T; coat(b, "faf4e6", "ffffff", "ead6c4", "c79c9c", 4, 20, g=.32); fold(b, .85)
    dye(b, b.on("skin"), "fbcdb2", "ffdcc4", "f0b09a", 8, 18, g=.5); dye(b, b.on("ear"), "fbbfae", "ffd0c0", g=.5); dye(b, b.on("ear") * st(0, -.08, b.cv) * (b.n[:, 2] > .1), "ff97a2"); dye(b, b.on("leg"), "5b4650", "6e5660"); dye(b, b.on("hoof"), "443238", "58434a", g=.7); dye(b, b.on("nose"), "b0585e", g=.8)
    if nm == "head": fr = front(b, "skin", z=7); face(b, fr, 2.9, 13.9, 1.0, 4.2, 11.5, 1.2, mouth=(.7, 10.5, .38, .13))
