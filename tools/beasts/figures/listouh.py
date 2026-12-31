"""Листоух: оленёнок с ушами-листьями и хвостом-ростком"""
from toy import *
import eyes
STEP, TRIS = .17, 14000
EYE = dict(c=(3.55, 17.0, 9.65), n=(.42, .0, .91), r=1.75, ry=1.22, up=.92, slope=-.10, sink=.55)
def body(p):
    m = Mix(p); m.add("fur", ell(p, (0, 8.4, -3.0), (4.7, 4.5, 5.8))); m.add("fur", ell(p, (0, 9.2, 1.8), (4.2, 4.5, 4.0)), 3.0); m.add("fur", tube(p, ((0, 10, 2), (0, 13.5, 3.4)), (3.4, 3.0), 3), 2.0)
    for s in (-1, 1): m.add("fur", ell(p, (s * 2.7, 7.0, -5.4), (2.5, 3.2, 3.0)), 1.6)
    return m
def head(p):
    m = Mix(p); m.add("fur", ell(p, (0, 17.4, 4.4), (7.1, 6.3, 6.2))); m.add("fur", ell(p, (0, 14.6, 9.0), (2.9, 2.1, 2.3)), 2.0); m.add("nose", ell(p, (0, 15.4, 11.0), (1.0, .70, .6)), .1)
    for s in (-1, 1):
        m.add("fur", ell(p, (s * 4.3, 14.8, 6.2), (2.8, 2.4, 2.8)), 2.0); m.add("fur", ell(p, (s * 4.4, 21.6, 2.6), (1.5, 1.8, 1.3)), 1.2)
        m.add("leaf", leaf(p, (s * 4.2, 21.6, 2.6), (s * 10.6, 30.0, .6), 3.3, .95, (0, .15, 1), bend=-.9, groove=.75, tip=.85), .35)
        m.add("bud", ell(p, (s * 1.7, 23.6, 5.0), (.95, 1.35, .95)), .4)
    eyes.orb(m, p, **EYE); return m
def tail(p): m = Mix(p); m.add("stem", tube(p, ((0, 9.0, -7.6), (0, 11.4, -9.6), (0, 13.4, -10.2)), (1.3, .9, .7), 7)); m.add("leaf", leaf(p, (0, 12.8, -10.1), (0, 21.0, -13.8), 2.8, .85, (0, .5, 1), bend=.7, groove=.7), .3); m.add("leaf", leaf(p, (0, 12.6, -10.1), (3.4, 16.6, -11.4), 1.5, .6, (0, .3, 1), bend=.3, groove=.7), .2); return m
PARTS = {"body": (body, (-6, 3, -9.6), (6, 16.6, 6.6), (0, 0, 0), .22), "head": (head, (-12, 11, -2.6), (12, 31, 12.2), (0, 12, 2), .50), "tail": (tail, (-3.2, 7.4, -15), (4.4, 22, -5.8), (0, 9, -8), .10)}
legs(PARTS, 2.7, (2.4, -5.4), 6.2, 1.75, (3, 6, -3), .09)
def green(b, w, y0, y1): dye(b, w, "7ccb4e", "b7ea68", "58a94a", y0, y1, g=.25)
def paint(nm, b):
    x, y, z = b.p.T; n = b.n; coat(b, "d8b98c", "ecd3a8", "c7986e", "9a6250", 2, 23, g=.08)
    if nm == "body":
        dye(b, st(7.2, 5.6, y + .8 * (z > 0) * 0) * st(.1, -.5, n[:, 1]), "fff1da"); dye(b, round_(b, (0, 8.6, 6.0), (2.9, 4.2, 3.4), .2), "fff1da")
        for sx, yy, zz, r in ((2.2, 12.4, -2.0, .72), (3.6, 11.0, -4.6, .80), (1.7, 12.6, -5.6, .62), (3.9, 9.4, -2.4, .62), (3.6, 9.8, -7.2, .58)):
            for s in (-1, 1): dye(b, 1 - st(r, r + .22, np.linalg.norm(b.p - V(s * sx, yy, zz), axis=1)), "fff1da")
    if nm == "head": dye(b, round_(b, (0, 13.0, 9.0), (4.6, 3.5, 5.0), .12) * b.on("fur"), "fff1da")
    fold(b); dye(b, b.on("hoof"), "a8674a", "b97a58", "8e5140", 0, 3, g=.15); dye(b, b.on("nose"), "6b3a34", g=.4)
    green(b, b.on("leaf", "stem"), 11 if nm == "tail" else 21, 20 if nm == "tail" else 29); w = b.on("leaf"); b.over(rgb("e4f9a6"), .75 * w * st(.03, .16, b.cv)); dye(b, b.on("bud"), "f7a6b8", "ffc7cf", g=.2)
    if nm == "head": fr = front(b, "fur", z=4); eyes.look(b, iris="8a5230", lidc="d8b98c", **EYE); eyes.blush(b, 5.4, 14.2, 1.5, fr); smile(b, .7, 13.7, .32, .11, fr, rgb("5a3630"))
