"""Тюлюня: тюленёнок со льдинками на макушке"""
from toy import *
def body(p): m = Mix(p); m.add("fur", ell(p, (0, 6.6, -1.6), (7.5, 6.4, 8.4))); m.add("fur", ell(p, (0, 4.6, -9.0), (4.2, 3.4, 6.0)), 4.0); m.add("fur", ell(p, (0, 8.2, 2.4), (6.6, 6.2, 5.2)), 3.0); m.d = smax(m.d, .1 - p[:, 1], .4); return m
def head(p):
    m = Mix(p); m.add("fur", ell(p, (0, 14.0, 4.6), (7.6, 6.4, 6.6)))
    for s in (-1, 1): m.add("muz", ell(p, (s * 1.65, 11.9, 10.4), (2.2, 1.75, 1.6)), .7); m.add("fur", ell(p, (s * 4.7, 11.4, 7.2), (2.9, 2.4, 2.7)), 2.2)
    m.add("nose", ell(p, (0, 13.2, 11.7), (1.15, .75, .65)), .12)
    for a, c, r in (((0, 18.8, 4.6), (.2, 24.0, 3.8), 1.35), ((-1.8, 18.6, 4.4), (-3.4, 21.8, 3.6), 1.05), ((1.8, 18.6, 4.4), (3.5, 22.2, 3.8), 1.05)): m.add("ice", gem(p, a, c, r), .15)
    return m
def fin(p, s): m = Mix(p); m.add("fin", leaf(p, (s * 4.8, 5.0, 2.0), (s * 14.0, 1.6, 5.6), 3.0, 1.15, (0, 1, .15), bend=-.6)); m.d = smax(m.d, .1 - p[:, 1], .2); return m
def tail(p):
    m = Mix(p); m.add("fin", ell(p, (0, 3.4, -13.0), (2.6, 1.7, 2.6)))
    for s in (-1, 1): m.add("fin", leaf(p, (s * .6, 3.2, -13.4), (s * 6.8, 3.8, -20.0), 2.6, 1.0, (0, 1, 0)), .8)
    return m
PARTS = {"body": (body, (-8.4, 0, -15.6), (8.4, 15, 8.4), (0, 0, 0), .32), "head": (head, (-8.6, 7, -2.8), (8.6, 25, 13), (0, 9, 3), .46), "tail": (tail, (-8.4, .8, -21.4), (8.4, 6.2, -9.8), (0, 4, -11), .08)}
two(PARTS, "wing", fin, (3.4, 0, -2), (15.4, 7.4, 9.8), (5, 5, 1), .07)
def paint(nm, b):
    x, y, z = b.p.T; coat(b, "e6edfa", "f8fbff", "c6d4f2", "8f9fd6", 0, 20, g=.7)
    if nm == "body": dye(b, round_(b, (0, 5.4, 6.0), (5.2, 6.4, 5.4), .12), "ffffff", g=.7); [dye(b, 1 - st(r, r + .2, np.linalg.norm(b.p - V(s * a, h, c), axis=1)), "a9bae6", g=.7) for s in (-1, 1) for a, h, c, r in ((3.0, 12.2, -3.4, .8), (4.8, 10.4, -5.4, .7), (2.0, 11.6, -6.4, .6))]
    fold(b); dye(b, b.on("muz"), "ffffff", g=.7, lo="dfe7f8", y0=9, y1=14); dye(b, b.on("nose"), "2f3858", g=.9); dye(b, b.on("ice"), "9fe6ff", "e2faff", "74bdf2", 18, 24, g=.95, lit=.30)
    if nm.startswith("wing"): dye(b, st(10.6, 11.4, np.abs(x)), "a9bcf0", g=.7)
    if nm == "tail": dye(b, st(16.8, 17.6, -z), "ffb6cc", g=.7)
    if nm == "head":
        for s in (-1, 1):
            for q in ((1.5, 12.2), (2.4, 11.7), (1.7, 11.2)): b.over(rgb("8f9dc4"), disc(b, s * q[0], q[1], .17, .17) * (z > 9))
        fr = front(b, "fur", z=6); face(b, fr, 3.8, 14.8, 1.25, 5.6, 12.0, 1.5, "ff9fb4", line="2f3858")
