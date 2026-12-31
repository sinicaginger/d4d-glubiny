"""Каплюш: капелька с хохолком-завитком и плавничками"""
from toy import *
def head(p):
    m = Mix(p); m.add("fur", ell(p, (0, 9.4, 0), (9.0, 8.3, 8.6))); m.add("fur", tube(p, ((0, 13.5, 0), (0, 19.0, -.6), (.4, 23.6, -1.0), (2.6, 25.8, -.8), (4.6, 24.8, -.4)), (6.4, 3.7, 2.1, 1.5, .95), 16), 4.0)
    for s in (-1, 1): m.add("fur", ell(p, (s * 5.2, 7.2, 6.0), (3.0, 2.3, 2.6)), 2.6)
    m.add("beak", ell(p, (0, 8.6, 8.9), (1.75, 1.05, 1.5)), .3); m.d = np.maximum(m.d, 1.1 - p[:, 1]); return m
def wing(p, s): m = Mix(p); m.add("fin", leaf(p, (s * 7.4, 9.6, 0), (s * 14.6, 6.6, -2.4), 2.7, 1.15, (0, .35, 1), bend=-.4)); return m
def tail(p):
    m = Mix(p); m.add("fin", ell(p, (0, 5.4, -8.4), (2.4, 1.9, 2.4)))
    for s in (-1, 1): m.add("fin", leaf(p, (s * .6, 5.4, -8.8), (s * 5.8, 8.8, -14.6), 2.5, 1.0, (0, 1, .3), bend=.3), .8)
    return m
def foot(p, s): m = Mix(p); m.add("foot", ell(p, (s * 4.0, 1.0, 3.2), (2.5, 1.05, 3.3))); m.d = smax(m.d, .06 - p[:, 1], .2); return m
PARTS = {"head": (head, (-10, .9, -9.4), (10, 27.8, 11), (0, 2, 0), .76), "tail": (tail, (-7.4, 2.6, -16), (7.4, 10.6, -5), (0, 5, -8), .08)}
two(PARTS, "wing", wing, (6, 3, -4.6), (15.4, 12.6, 2), (8, 9, 0), .04); two(PARTS, "leg", foot, (1, 0, -.8), (7, 2.6, 7), (4, 1, 0), .04)
def paint(nm, b):
    x, y, z = b.p.T; coat(b, "6fc3ea", "a6e4fb", "4fa2dd", "3a76c0", 2, 24, g=.75)
    if nm == "head": dye(b, round_(b, (0, 4.4, 6.6), (7.4, 6.6, 7.6), .10) * (z > 0), "f4fcff", g=.7); dye(b, b.on("fur") * st(22.2, 23.2, y + .5 * x), "ffd76a", "ffe895", "f7b64e", 22, 27, g=.75)
    fold(b); dye(b, b.on("beak"), "ffb347", "ffcf6a", "f0913c", 7.6, 9.8, g=.8); dye(b, b.on("foot"), "ffb347", "ffc65e", "ee943e", 0, 2.4)
    if nm == "tail": dye(b, st(11.6, 12.6, -z), "ffd76a", g=.75)
    if nm.startswith("wing"): dye(b, st(11.6, 12.4, np.abs(x)), "ffd76a", g=.75)
    if nm == "head": fr = front(b, "fur", z=4); face(b, fr, 3.9, 10.8, 1.2, 6.0, 7.8, 1.55, "ff8fa6")
