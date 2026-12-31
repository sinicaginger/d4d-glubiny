"""Камнелоб: горный зубр-козёл, каменные плиты на лбу и хребте, кольчатые рога, длинная шерсть снизу"""
from wild import *
import lids
STEP, TRIS = .17, 17000
EYE = dict(c=(3.75, 16.3, 13.0), n=(.80, .04, .60), r=1.35, ry=.94, up=.80, slope=-.04, sink=.55)
def slab(p, c, r, seed, tilt=0.0):
    q = p - V(*c); q = rot(q, (0, 0, 0), (1, 0, 0), tilt); g = np.random.RandomState(seed).randn(12, 3); g[:, 1] = np.abs(g[:, 1]) * .8 + .1; g /= np.linalg.norm(g, axis=1, keepdims=True); k = q / V(*r); d = np.linalg.norm(k, axis=1) - 1
    for u in g: d = smax(d, k @ u - .80, .06)
    return d * min(r) * .9
def body(p):
    m = Mix(p); m.add("fur", ell(p, (0, 13.4, -4.0), (5.9, 5.8, 8.4))); m.add("fur", ell(p, (0, 15.6, 3.0), (6.4, 7.0, 6.0)), 4.0); m.add("fur", ell(p, (0, 18.6, 1.6), (4.6, 4.6, 5.0)), 3.0)
    for s in (-1, 1): m.add("fur", ell(p, (s * 4.2, 12.4, 4.0), (2.8, 5.0, 3.4)), 2.0); m.add("fur", ell(p, (s * 3.8, 12.0, -8.2), (2.8, 4.8, 3.8)), 2.0)
    for i, (z, y, r) in enumerate(((3.4, 22.6, 2.6), (.0, 22.8, 2.9), (-3.4, 20.2, 2.6), (-6.4, 18.8, 2.2), (-9.2, 17.6, 1.7))): m.add("rock", slab(p, (.3 * (-1) ** i, y - .9, z), (r * 1.05, r * .95, r * .95), 5 + i, -14), .35)
    L = []       # шерсть до колен
    for s in (-1, 1):
        for i, z in enumerate(np.linspace(6.6, -9.6, 9)): L.append(((s * 5.0, 11.0, z), (s * 5.3, 5.8 + (i % 2) * 1.3 + .10 * abs(z), z - .9), 1.75, (s * .8, .3, 0)))
    for i, x in enumerate((-3.4, -1.7, 0, 1.7, 3.4)): L.append(((x, 12.0, 8.2 - abs(x) * .3), (x * 1.05, 5.6 + (i % 2) * 1.2, 8.4 - abs(x) * .4), 1.7, (0, 0, .8)))
    tufts(m, p, "shag", L, .8); return m
def head(p):
    m = Mix(p); m.add("fur", ell(p, (0, 16.6, 10.6), (4.3, 4.4, 4.4))); m.add("fur", tube(p, ((0, 15.6, 12.4), (0, 13.4, 15.2), (0, 12.2, 16.8)), (3.5, 2.7, 2.2), 7), 1.8); m.add("nose", ell(p, (0, 13.0, 18.6), (1.7, 1.0, .7)), .4)
    m.add("rock", slab(p, (0, 19.8, 12.0), (3.6, 1.9, 3.2), 21, 26), .3); m.add("rock", slab(p, (0, 17.6, 14.6), (2.0, 1.2, 1.9), 33, 40), .25)
    for s in (-1, 1): m.add("fur", ell(p, (s * 2.9, 17.7, 13.2), (1.4, .9, 1.4)), .8); m.add("horn", tube(p, ((s * 2.8, 19.4, 10.0), (s * 6.4, 22.6, 7.6), (s * 10.6, 21.6, 6.2), (s * 12.4, 17.4, 7.8), (s * 11.4, 14.0, 11.2), (s * 10.0, 13.6, 13.8)), (2.1, 2.1, 1.85, 1.5, 1.0, .25), 22), .4); m.add("ear", leaf(p, (s * 3.6, 17.6, 9.6), (s * 8.2, 14.6, 8.8), 1.5, .7, (0, .3, 1), groove=.7), .4)
    tufts(m, p, "shag", [((x, 13.4, 14.0 - abs(x) * .4), (x * 1.1, 6.6 + abs(x) * 1.1, 14.2), 1.5, (0, 0, .7)) for x in (-1.9, -.9, 0, .9, 1.9)] + [((s * 3.2, 15.4, 10.8), (s * 4.0, 9.6, 11.4), 1.6, (s * .6, 0, .3)) for s in (-1, 1)], .7); lids.orb(m, p, **EYE); return m
def tail(p): m = Mix(p); m.add("fur", tube(p, ((0, 15.6, -12.0), (0, 12.8, -13.8), (0, 10.0, -13.8)), (1.1, .8, .8), 6)); tufts(m, p, "shag", [((x * .5, 10.8, -13.8), (x, 6.4, -13.6), 1.2, (0, 0, -.4)) for x in (-.7, 0, .7)], .5); return m
PARTS = {"body": (body, (-8, 4.6, -13), (8, 26.4, 10.6), (0, 0, 0), .40), "head": (head, (-14.6, 5.6, 4.6), (14.6, 25.4, 19.8), (0, 16.6, 8.4), .38), "tail": (tail, (-2, 5.6, -15.4), (2, 17.4, -10.6), (0, 15.6, -12), .04)}
both(PARTS, (((4.0, 10.6, 4.4), (4.0, 5.6, 4.6), (3.9, 1.8, 4.6)), (2.6, 1.65, 1.45)), (((3.8, 10.6, -8.4), (4.0, 7.0, -7.2), (3.8, 4.6, -9.0), (3.8, 1.8, -8.6)), (2.8, 2.0, 1.5, 1.4)), (4, 10, -2), lambda m, p, x, z, r: hoof(m, p, x, z, r, 1.9), 1.9, .08)
def paint(nm, b):
    x, y, z = b.p.T; n = b.n; pelt(b, "8f7a66", "5c4a40", "b09c84", (20, 6, 9)); area(b, st(18.6, 20.4, y) * (nm == "body") * b.on("fur"), "6b584c", .3)
    if nm == "head": area(b, st(15.4, 16.8, z) * b.on("fur"), "57483f", .2); area(b, st(1.6, .8, np.abs(x)) * (n[:, 1] > 0) * (y < 17) * b.on("fur"), "6b584c", .3)
    shade(b); w = b.on("shag"); area(b, w, "6f5b4c", dark="42342f", stroke=.7, body=True); b.over(rgb("a8957c"), .6 * w * st(.15, .5, b.cv)); b.over(rgb("4a3b3a"), .6 * w * st(.95, .45, b.ao))
    w = b.on("rock"); r = noise(b.p / 20, 16, 4); area(b, w, "8b8c92", dark="62636e", stroke=.6); b.over(rgb("b9bcc2"), .7 * w * st(.10, .35, b.cv)); b.over(rgb("4c4d5a"), .7 * w * st(.9, .45, b.ao)); b.over(rgb("7f9a4e"), .9 * w * st(.55, .9, r + .6 * n[:, 1] - .2)); b.over(rgb("a9bf68"), .6 * w * st(.9, 1.3, r + .6 * n[:, 1] - .2))
    if nm == "head": a = np.hypot(np.abs(x) - 7.0, y - 16.0) * 0 + np.arctan2(y - 17.0, np.abs(x) - 7.4); horn(b, b.on("horn"), "5b4d48", "93826e", 24, 13, a * 17.0)
    area(b, b.on("ear") * st(.03, -.05, b.cv) * (n[:, 2] > 0), "b58f80", .1); area(b, b.on("hoof"), "3c332f", g=.18, stroke=.2); area(b, b.on("nose"), "2a2423", g=.45, stroke=0)
    if nm == "head":
        lids.look(b, iris="9a6a2c", lidc="8f7a66", **EYE)
        b.over(rgb("2a211f"), (1 - st(.08, .2, np.abs(y - 11.9 + .12 * (z - 16)))) * (z > 14.5) * (np.abs(n[:, 0]) > .2)); b.over(rgb("1c1614"), 1 - st(.22, .36, np.hypot((np.abs(x) - .8) / 1.3, y - 13.0) + 9 * (z < 18.4)))
