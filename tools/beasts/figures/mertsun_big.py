"""Мерцун взрослый: лунный мотылёк. Стройное пушистое тело, перистые усики, широкие крылья с хвостами и глазками"""
from wild import *
import lids
STEP, TRIS = .18, 17000
EYE = {'c': (2.45, 17.2, 7.8), 'n': (0.62, 0.06, 0.78), 'r': 1.6, 'ry': 1.04, 'up': 1.0, 'slope': -0.06, 'sink': 0.55}
def body(p):
    m = Mix(p); m.add("fur", ell(p, (0, 10.4, -1.4), (3.2, 3.4, 4.6))); m.add("fur", ell(p, (0, 8.8, -5.8), (2.6, 2.7, 4.0)), 2.0)
    for a in np.radians(np.arange(-160, 181, 40)): c, s = np.cos(a), np.sin(a); tufts(m, p, "ruff", [((s * 1.8, 13.0 + c * 1.4, 2.6), (s * 4.8, 11.2 + c * 3.6, 1.2), 1.6, (s * .5, 0, 1.4))], .7)
    for s in (-1, 1):
        for x, z, dz in ((1.8, 1.4, 1.6), (2.0, -1.6, -.4), (1.9, -4.2, -2.4)): m.add("limb", tube(p, ((s * x, 8.6, z), (s * (x + 1.6), 5.4, z + dz), (s * (x + .6), 2.0, z + dz * .6)), (.85, .5, .3), 9), .4)
    return m
def head(p):
    m = Mix(p); m.add("fur", ell(p, (0, 16.8, 5.0), (3.9, 3.6, 3.9))); m.add("fur", ell(p, (0, 15.4, 8.0), (1.7, 1.3, 1.5)), 1.2); nose(m, p, 15.8, 9.4, .5)
    for s in (-1, 1):
        A = curve(((s * 1.3, 19.8, 5.4), (s * 2.8, 25.0, 6.4), (s * 6.4, 29.0, 6.4), (s * 10.0, 29.6, 5.4)), 12); m.add("stem", tube(p, [tuple(q) for q in A], (.5, .42, .34, .24), 12), .3)
        for i in range(3, 12): t = A[min(i + 1, 11)] - A[i - 1]; t /= np.linalg.norm(t); o = np.cross(t, V(0, 0, 1)); L = 2.5 * np.sin(np.pi * (i - 1.5) / 11.5); [m.add("stem", tube(p, (tuple(A[i]), tuple(A[i] + o * q * L + t * L * .5)), (.26, .12), 3), .1) for q in (-1, 1)]
        tufts(m, p, "ruff", [((s * 2.4, 19.0, 3.6), (s * 4.6, 21.8, 1.6), 1.2, (0, .2, 0)), ((s * 2.9, 15.6, 5.0), (s * 5.2, 13.6, 3.2), 1.3, (0, 0, 0))], .5)
    lids.orb(m, p, **EYE); return m
def wing(p, s):
    m = Mix(p); m.add("wing", leaf(p, (s * 1.8, 11.4, -.6), (s * 23.0, 25.0, -5.0), 7.6, .5, (0, .1, 1), bend=1.0, tip=1.5)); m.add("wing", leaf(p, (s * 2.0, 10.0, -1.0), (s * 14.6, 4.6, -4.6), 4.6, .46, (0, .1, 1), bend=.7, tip=1.2), .5); m.add("wing", tube(p, ((s * 11.0, 4.6, -3.8), (s * 13.6, 2.6, -7.0), (s * 15.6, 1.8, -10.6), (s * 18.2, 3.0, -13.6)), (1.7, .9, .8, 1.3), 14), 1.0); return m
def tail(p): m = Mix(p); m.add("fur", tube(p, ((0, 8.4, -8.4), (0, 7.0, -12.0), (0, 7.6, -15.6), (0, 10.4, -17.6)), (2.2, 1.8, 1.3, .9), 12)); m.add("lamp", ell(p, (0, 12.0, -18.0), (1.5, 1.9, 1.5)), .3); tufts(m, p, "ruff", [((np.sin(a) * .5, 10.0, -17.4 + np.cos(a) * .5), (np.sin(a) * 2.2, 11.6, -17.6 + np.cos(a) * 2.2), .8, (0, 0, 0)) for a in np.radians([0, 90, 180, 270])], .4); return m
PARTS = {"body": (body, (-6, 1, -10), (6, 18, 5), (0, 0, 0), .20), "head": (head, (-13, 11, 0), (13, 33, 10.6), (0, 13, 2.4), .46), "tail": (tail, (-3.4, 4, -21), (3.4, 14.4, -5.6), (0, 8.4, -8), .06)}
two(PARTS, "wing", wing, (.8, .2, -16), (24.4, 31, 2), (2, 10.8, -.8), .14)
def paint(nm, b):
    x, y, z = b.p.T; ax = np.abs(x); n = b.n; pelt(b, "5c5498", "3a3270", "8b83c8")
    if nm == "head": area(b, st(15.9, 14.9, y) * (z > 5.6), "d9d3f2", .2)
    shade(b); w = b.on("ruff"); area(b, w, "efeafa", dark="b9aee0", stroke=.5); b.over(rgb("8a7fc4"), .6 * w * st(.95, .45, b.ao)); area(b, b.on("limb"), "39316c"); area(b, b.on("stem"), "c9b8ee", dark="9384cc", stroke=.4); area(b, b.on("nose"), "221b3e", g=.5, stroke=0); w = b.on("lamp"); b.c[w] = mix(np.ones_like(b.c) * rgb("8ff0ff"), rgb("f0ffff"), st(.6, 1, n[:, 1] * .5 + .5))[w]; b.lit[w] = .7; b.body[w] = 0
    if nm.startswith("wing"):
        up = y > 9.0 + .10 * ax; t = np.clip(ax / 22, 0, 1); one = np.ones_like(b.c); c = mix(mix(one * rgb("5d55a4"), rgb("a99be4"), st(.05, .55, t)), rgb("ecc0e6"), st(.5, .95, t)); a = np.arctan2(y - 11, ax - 1.5); r = np.hypot(y - 11, ax - 1.5); c = mix(c, rgb("463d86"), .75 * st(.90, .985, np.cos(a * 15)) * st(2, 5, r)); c = mix(c, rgb("f4ecff"), .8 * st(.10, .28, b.cv)); c = mix(c, rgb("463d86"), .7 * st(.35, .8, noise(b.p / 20, 3, 2) + st(15, 21, r) * .7 - .5))
        for cx, cy, R in ((13.2, 19.0, 2.7), (9.4, 5.2, 2.1)): q = np.hypot(ax - cx, y - cy) / R; [(c := mix(c, rgb(k), 1 - st(e - .05, e + .05, q))) for e, k in ((1.0, "f7f0ff"), (.80, "3b3278"), (.55, "7fe4f6"), (.26, "f0ffff"))]; b.lit = np.maximum(b.lit, .45 * (1 - st(.5, .6, q)))
        b.c = c; b.g[:] = .3; b.body[:] = 0
    if nm == "head": lids.look(b, iris="4fc3e0", lidc="6b63a8", dark="120d28", **EYE)
