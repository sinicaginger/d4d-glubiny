"""Фонарыч взрослый: посох врос корнями и пустил ветви. Крюк — живая ветка с листьями, у фонаря пагода-крыша с колокольчиками"""
from fonarych import *
STEP, TRIS = .36, 23000
def head(p):
    m = Mix(p); lantern(m, p); ax, az = np.abs(p[:, 0]), np.abs(p[:, 2] - Z); q = np.maximum(ax, az); dg = np.minimum(ax, az) / np.maximum(q, 1e-3); y = p[:, 1]
    for y0, R, h in ((65.0, 12.4, 6.0), (69.6, 7.6, 3.4)): lift = 2.6 * (R / 12) * dg ** 3 * st(R * .45, R, q); t = np.clip((y - y0 - lift) / h, 0, 1); m.add("roof", smax(smax((q - (R - (R - 2.6) * t ** .62)) * .6, y0 + lift - y, .5), y - y0 - h - .4, .5) * .85, .3)
    for sx in (-1, 1):
        for sz in (-1, 1): c = V(sx * 11.6, 66.4, Z + sz * 11.6); m.add("brass", tube(p, (tuple(c + V(0, .6, 0)), tuple(c - V(0, 2.4, 0))), (.32, .32), 3), .1); m.add("brass", smax(ell(p, tuple(c - V(0, 3.9, 0)), (1.5, 1.8, 1.5)), c[1] - 5.0 - y, .3), .2); m.add("brass", ell(p, tuple(c - V(0, 5.3, 0)), (.55, .55, .55)), .1)
    m.add("iron", tube(p, ((0, 72.4, Z), (0, 74, Z)), (1.5, 1.1), 3), .3); m.add("brass", np.hypot(np.hypot(p[:, 0], y - 75.4) - 2.5, p[:, 2] - Z) - .72, .2)
    for s in (-1, 1):       # узор решётки
        for u in (-1, 1): m.add("iron", tube(p, ((u * 6.4, 52.0, Z + s * 6.9), (u * 3.4, 49.6, Z + s * 6.9), (u * 3.2, 47.4, Z + s * 6.9)), (.45, .4, .4), 7), .2); m.add("iron", tube(p, ((s * 6.9, 52.0, Z + u * 6.4), (s * 6.9, 49.6, Z + u * 3.4), (s * 6.9, 47.4, Z + u * 3.2)), (.45, .4, .4), 7), .2)
    m.add("candle", tube(p, ((0, 47, Z), (0, 50.4, Z)), (2.4, 2.1), 3), .2); m.add("brass", ell(p, (0, 47.4, Z), (3.6, .7, 3.6)), .2); return m
def body(p):
    m = Mix(p); y = p[:, 1]; v = np.linspace(4, 74, 20)
    for k in (0, 1, 2): m.add("wood", tube(p, [tuple(staff(q) + 1.35 * V(np.cos(q * .085 + k * 2.09), 0, np.sin(q * .085 + k * 2.09))) for q in v], (2.6, 1.9, 1.8, 1.6), 44), .9)
    for i, a in enumerate(np.radians((10, 82, 150, 220, 292))): s, c = np.sin(a), np.cos(a); m.add("wood", tube(p, ((s * 1.2, 9, c * 1.2), (s * 3.6, 3.4, c * 3.6), (s * (7.4 + i % 2 * 1.6), 1.1, c * (7.4 + i % 2 * 1.6)), (s * (10.4 + i % 2 * 2), .7, c * (10.4 + i % 2 * 2))), (2.0, 1.7, 1.1, .4), 12), 1.2)
    t = staff(74.); zc = (t[2] + Z) / 2; R = (Z - t[2]) / 2; a = np.linspace(0, np.pi, 12); m.add("wood", tube(p, [tuple(staff(68.)), tuple(t), (t[0], TOP, t[2])] + [(t[0] + .5 * np.sin(q * 5), TOP + np.sin(q) * (R + 1.0), zc - np.cos(q) * R) for q in a[1:]] + [(t[0], TOP - np.sin(q) * 2.4, Z + 2.4 - np.cos(q) * 2.4) for q in np.linspace(.5, 3.4, 6)], (2.4, 2.1, 1.7, 1.3, 1.0), 60), 1.0)
    tw = lambda a, b_, c, r=(1.2, .85, .4): m.add("wood", tube(p, (tuple(a), tuple(b_), tuple(c)), r, 8), .9)
    lf = lambda a, d, L=5.4, w=2.0: m.add("leaf", leaf(p, tuple(a), tuple(V(*a) + V(*d) / np.linalg.norm(d) * L), w, .5, (d[1] * .5 + .3, -.4, 1), bend=.6, tip=.8), .1)
    A = [((t[0], 84, t[2] + 1.6), (3.0, 90, t[2] - 1.0), (4.6, 95.6, t[2] - 3.0)), ((t[0], TOP + R, zc), (-2.6, TOP + R + 5, zc + .6), (-3.8, TOP + R + 9.0, zc + 3.4)), (tuple(staff(48)), tuple(staff(48) + V(5, 4.4, -1)), tuple(staff(48) + V(7.4, 9, -1.4))), (tuple(staff(29)), tuple(staff(29) + V(-4.4, 3.6, -1)), tuple(staff(29) + V(-6.4, 7.4, -1.0)))]
    for i, q in enumerate(A):
        tw(*q); e, mi = V(*q[2]), V(*q[1]); s = 1 if i % 2 == 0 else -1
        for d in ((s * 1.0, .9, .2), (-s * .7, 1.2, -.1), (s * .3, 1.3, .9)): lf(e - V(0, .5, 0), d)
        lf(mi, (s * 1.0, -.1, .7), 4.6, 1.7)
    for x_, y_, z_, r in ((-1.8, 17, 2.4, 2.4), (2.4, 21, 1.0, 1.9), (-2.0, 24.4, -1.6, 1.5)): c = V(x_, y_, z_) + V(0, 0, staff(y_)[2]); m.add("mini", smax(ell(p, tuple(c), (r, r * .75, r)), c[1] - .25 - y, .4), .2)
    for v_ in (40.4, 69.0): c = staff(v_); q = p - c; m.add("brass", np.maximum(np.hypot(q[:, 0], q[:, 2]) - 3.9, np.abs(q[:, 1]) - 1.2) - .2, .1)
    m.add("moss", smax(ell(p, tuple(staff(12)), (3.7, 5.6, 3.7)), .9 * noise(p / 40, 14, 4) - .3, .6), .5); m.d = smax(m.d, .1 - y, .4); return m
PARTS = {"body": (body, (-14, 0, -18), (16, 103, 18.4), (0, 0, 0), .55), "head": (head, (-14, 41, Z - 14), (14, 79.4, Z + 14), (0, 77, Z), .45)}
import fonarych as _y
def paint(nm, b):
    _y.paint(nm, b); x, y, z = b.p.T; dye(b, b.on("moss"), "7a9a4a", "a8c464", "4f6e3a", 6, 18, g=.2); dye(b, b.on("mini"), "e8894e", "ffc07a", "b45a38", 15, 26, g=.6); w = b.on("roof"); metal(b, w, "8a4a52", "e09a86", "44222e"); b.over(rgb("44222e"), .5 * w * (1 - st(.15, .45, np.abs((np.where(np.abs(x) > np.abs(z - Z), z, x)) % 2.6 - 1.3)))); b.over(rgb("e0b45a"), w * st(.10, .24, b.cv) * .7)
