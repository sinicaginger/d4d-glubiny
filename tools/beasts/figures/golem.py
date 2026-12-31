"""Каменный голем: добряк из валунов, в трещинах мох"""
from mobkit import *
SCALE = .039; _r = np.random.RandomState(3)
def rock(p, c, r, seed, cut=.86):
    q = (p - V(*c)) / V(*r); g = np.random.RandomState(seed).randn(16, 3); g /= np.linalg.norm(g, axis=1, keepdims=True); d = np.linalg.norm(q, axis=1) - 1
    for u in g: d = smax(d, q @ u - cut, .10)
    return d * min(r) * .9
def body(p):
    m = Mix(p); m.add("rock", rock(p, (0, 13.4, -.4), (9.4, 8.6, 7.8), 5)); m.add("rock", rock(p, (0, 21.0, 2.4), (6.6, 5.4, 6.0), 8, .9), .5)
    for s in (-1, 1): m.add("rock2", rock(p, (s * 8.2, 18.6, -.6), (3.9, 3.7, 3.9), 11 + s), .4)
    m.add("moss", ell(p, (-1.0, 25.4, .8), (4.8, 1.9, 4.2)), .5)
    for a, l in ((-1.4, 1.8), (-.6, 1.0), (.5, 1.5), (1.5, 1.0), (2.6, 2.2), (3.6, 1.4)): o = V(np.sin(a) * 4.4 - 1.0, 24.8, np.cos(a) * 3.9 + .8); m.add("moss", tube(p, (o, o * V(1.08, 1, 1.08) + V(0, -l, 0)), (1.15, 1.0), 3), .5)
    m.add("moss", ell(p, (8.4, 21.8, -.8), (3.0, 1.3, 3.0)), .4); m.add("sprout", tube(p, ((-1.4, 26.4, .8), (-1.6, 29.0, .8)), (.55, .42), 3), .2); m.add("sprout", leaf(p, (-1.6, 28.8, .8), (2.0, 31.2, 1.4), 1.2, .45, (0, 1, .4), groove=.5), .1); m.add("sprout", leaf(p, (-1.6, 28.8, .8), (-4.8, 30.6, 1.2), 1.0, .42, (0, 1, .4), groove=.5), .1)
    brow(m, p, 2.7, 23.3, 8.0, 1.6, .7, .6, "rock2"); return m
def arm(p, s): m = Mix(p); m.add("rock2", rock(p, (s * 11.6, 13.8, .4), (2.7, 4.0, 2.7), 21 + s)); m.add("rock", rock(p, (s * 12.6, 7.0, 1.6), (4.3, 4.6, 4.3), 31 + s), .4); return m
def leg(p, s): m = Mix(p); m.add("rock2", rock(p, (s * 4.4, 4.2, 0), (3.5, 4.4, 3.7), 41 + s)); m.add("rock", ell(p, (s * 4.6, 1.5, .9), (4.0, 1.8, 4.6)), .6); m.d = smax(m.d, .06 - p[:, 1], .3); return m
PARTS = {"Body": (body, (-12.6, 4.4, -9), (12.6, 32.4, 9.6), (0, 0, 0), .60)}
side(PARTS, "Arm", arm, (8, 1.8, -4), (17.6, 18.4, 6.6), (10.4, 17.4, 0), .12); side(PARTS, "Leg", leg, (.2, 0, -4.6), (9.2, 9, 6.4), (4.4, 7, 0), .08)
def paint(nm, b):
    x, y, z = b.p.T; coat(b, "9a98ac", "c4c3d2", "7b7893", "4d4968", 1, 26, g=.35); b.over(rgb("d8d6e4"), .55 * st(.06, .30, b.cv)); w = b.on("rock2"); b.over(rgb("7f7c98"), .55 * w); fold(b, .85); w = b.on("moss"); dye(b, w, "86bf4a", "b9e066", "5f9c42", 18, 27, g=.5); dye(b, b.on("sprout"), "7ccb4e", "b7ea68", y0=26, y1=31, g=.65)
    if nm == "Body": fr = front(b, "rock", z=6); face(b, fr, 2.7, 21.3, 1.0, 4.4, 19.2, 1.2, "e59aa0", mouth=(1.0, 18.5, -.25, .17), ring=None, line="3a3450"); k = b.on("rock") * (z > 4) * (1 - st(.16, .30, np.abs(x - 2.6 - .8 * np.sign(np.sin(y * 1.9)) * .5 - .2 * (y - 13)))) * (np.abs(y - 13) < 3.2); b.over(rgb("ffd27a"), k * .0)
