"""Молнёнок: лиловый зверёк с длинными ушами и рожками-молниями"""
from toy import *
import eyes
STEP, TRIS = .17, 14000
EYE = dict(c=(3.5, 16.3, 8.75), n=(.42, .0, .91), r=1.72, ry=1.18, up=.88, slope=-.04, sink=.55)
def body(p):
    m = Mix(p); m.add("fur", ell(p, (0, 8.2, -4.4), (4.6, 4.2, 5.6))); m.add("fur", ell(p, (0, 8.8, .8), (4.1, 4.3, 4.0)), 3.0); m.add("fur", tube(p, ((0, 10, 1.2), (0, 12.6, 2.6)), (3.3, 3.0), 3), 2.0)
    for s in (-1, 1): m.add("fur", ell(p, (s * 2.7, 6.9, -6.2), (2.5, 3.2, 3.0)), 1.6)
    puffs(m, p, "ruff", [(np.sin(a) * 2.7, 11.0 - .9 * np.cos(a), 2.0 + np.cos(a) * 2.5, 1.75) for a in np.radians([0, 45, -45, 90, -90, 130, -130])], .6); return m
def head(p):
    m = Mix(p); m.add("fur", ell(p, (0, 16.4, 3.8), (6.9, 5.9, 5.8))); m.add("fur", ell(p, (0, 13.8, 8.2), (2.6, 1.8, 2.0)), 1.8); m.add("nose", ell(p, (0, 14.6, 9.9), (.85, .55, .5)), .1)
    for s in (-1, 1):
        m.add("fur", ell(p, (s * 4.2, 13.8, 5.6), (2.7, 2.2, 2.6)), 2.0); m.add("ear", leaf(p, (s * 4.8, 18.4, 2.6), (s * 14.4, 20.8, .6), 2.9, 1.15, (0, .15, 1), bend=.6, groove=.75, tip=.8), .5)
        m.add("bolt", tube(p, ((s * 2.7, 21.4, 2.8), (s * 4.3, 25.2, 2.4), (s * 2.7, 26.6, 2.2), (s * 6.2, 32.4, 1.2)), (1.45, 1.25, 1.1, .12), 4, sm=False), .2)
    m.add("bang", tube(p, ((.4, 21.0, 5.6), (.2, 22.6, 7.2), (-1.4, 21.6, 9.0), (-2.4, 20.0, 9.2)), (1.9, 1.6, 1.15, .6), 10), .6); eyes.orb(m, p, **EYE); return m
def tail(p):
    m = Mix(p); m.add("fur", tube(p, ((0, 9.4, -8.2), (0, 11.0, -10.6), (0, 13.6, -11.6)), (1.5, 2.2, 2.3), 7)); puffs(m, p, "ruff", [(np.sin(a) * 1.3, 15.0, -11.7 + np.cos(a) * 1.3, 1.6) for a in np.radians([0, 72, 144, 216, 288])], .5)
    m.add("bolt", tube(p, ((0, 15.4, -11.6), (0, 18.4, -13.4), (0, 19.4, -11.4), (0, 24.4, -14.2)), (1.3, 1.1, 1.0, .1), 4, sm=False), .2); return m
PARTS = {"body": (body, (-6.2, 2.9, -10.8), (6.2, 15, 6.8), (0, 0, 0), .26), "head": (head, (-15.6, 10, -2.6), (15.6, 33.4, 11), (0, 11, 2), .48), "tail": (tail, (-3.6, 7.2, -15.4), (3.6, 25.4, -6), (0, 9, -8), .10)}
legs(PARTS, 2.8, (2.0, -6.4), 6.0, 1.8, (3, 4, -2), .08)
def paint(nm, b):
    x, y, z = b.p.T; coat(b, "8f86dc", "b3abf6", "7267c4", "4e42a4", 2, 23, g=.08)
    if nm == "body": dye(b, st(6.6, 5.2, y) * st(.1, -.5, b.n[:, 1]), "e9e3fb"); [dye(b, 1 - st(r, r + .2, np.linalg.norm(b.p - V(s * a, h, c), axis=1)), "dcd6ff") for s in (-1, 1) for a, h, c, r in ((2.4, 11.9, -3.2, .75), (3.7, 10.4, -5.4, .8), (2.2, 11.6, -7.0, .6))]
    if nm == "head": dye(b, round_(b, (0, 12.6, 8.2), (4.2, 2.9, 4.4), .12) * b.on("fur"), "efeafd")
    fold(b); dye(b, b.on("ruff"), "f6f2ff", "ffffff", "d3caf2", 9, 16, g=.08); dye(b, b.on("bang"), "aaa1f2", "c6bffc", body=True, y0=19, y1=23, g=.1); dye(b, b.on("hoof"), "51459c", "6558b4", g=.15); dye(b, b.on("nose"), "3a2a5c", g=.4)
    q = (20.5, 31) if nm == "head" else (15, 24); dye(b, b.on("bolt"), "5fdcff", "d9fdff", "3f8fee", *q, g=.95, lit=.32)
    if nm == "head": dye(b, b.on("ear") * st(0, -.08, b.cv) * (b.n[:, 2] > .1), "f39ccb"); fr = front(b, "fur", z=5); eyes.look(b, iris="3f8fd6", lidc="8f86dc", dark="140f2a", **EYE); eyes.blush(b, 5.2, 13.6, 1.4, fr, "f07ab0"); smile(b, .7, 12.85, .3, .11, fr, rgb("3a2a5c"))
