"""Щитоносец: скелетик в большом шлеме за круглым щитом"""
from skeleton import *
import skeleton as _s
SCALE, TRIS = .038, 13000
def body(p):
    m = _s.body(p); q = p - V(0, 21.4, .4); h = smax(ell(p, (0, 21.2, .4), (8.5, 7.4, 7.9)), 20.8 - .10 * np.maximum(p[:, 2], -4) - p[:, 1], .4); m.add("steel", h, .1); m.add("brass", np.hypot(np.linalg.norm((p[:, [0, 2]] - V(0, .4)) / V(8.5, 7.9), axis=1) * 8.2 - 8.2, p[:, 1] - 21.0 + .10 * p[:, 2]) - .8, .2); m.add("steel", tube(p, ((0, 21.4, 8.2), (0, 18.4, 8.6)), (.85, .7), 3), .3); m.add("brass", tube(p, ((0, 27.4, 5.0), (0, 29.4, 0), (0, 27.4, -5.6)), (.7, 1.0, .7), 9), .3)
    for s in (-1, 1): m.add("horn", tube(p, ((s * 7.4, 23.4, .4), (s * 11.0, 24.6, .6), (s * 12.0, 28.4, 1.0)), (1.7, 1.3, .2), 10), .3)
    return m
def shield(m, p):
    c = V(-6.6, 7.6, 6.6); n = V(-.42, .04, .9); n = n / np.linalg.norm(n); q = p - c; h = q @ n; r = np.sqrt(np.maximum((q ** 2).sum(1) - h * h, 0)); D = h + .035 * r * r; m.add("wood", smax(np.abs(D) - .55, r - 6.7, .3) * .85, .1); m.add("steel", np.hypot(r - 6.7, D) - .85, .1); m.add("brass", ell(p, tuple(c + n * .6), (1.9, 1.9, 1.9)), .3)
    for a in range(8): u = np.cross(n, V(0, 1, 0)); u = u / np.linalg.norm(u); v = np.cross(u, n); e = c + (u * np.cos(a * .785) + v * np.sin(a * .785)) * 6.7 - n * 1.3; m.add("brass", ell(p, tuple(e), (.55, .55, .55)), .1)
def arm(p, s):
    m = Mix(p); m.add("bone", ell(p, (s * 4.9, 11.8, .3), (1.35, 1.35, 1.35))); m.add("bone", tube(p, ((s * 5.0, 11.6, .3), (s * 6.4, 8.8, .6), (s * 7.0, 6.4, 2.0)), (.85, .8, .85), 7), .4); m.add("bone", ell(p, (s * 7.1, 5.6, 2.6), (1.55, 1.45, 1.55)), .3)
    if s < 0: shield(m, p)
    else: m.add("wood", tube(p, ((7.2, 5.6, 1.4), (7.2, 6.4, 5.4)), (.6, .6), 2), .1); m.add("brass", ell(p, (7.2, 6.5, 5.6), (1.7, .7, .7)), .1); q = p - V(7.2, 6.6, 5.8); L = q @ V(0, .2, .98); W = q @ V(0, .98, -.2); m.add("steel", np.maximum(np.maximum(np.abs(q[:, 0]) - .4, np.abs(W) - 1.25 * np.clip((8.2 - L) / 2.6, 0, 1) ** .7), np.maximum(-L, L - 8.2)) * .8 - .1, .05)
    return m
PARTS = {"Body": (body, (-13.6, 3.6, -9.6), (13.6, 31, 9.8), (0, 0, 0), .68)}
side(PARTS, "Arm", arm, (-1.4, -.4, -2.2), (14.6, 15.6, 15.6), (4.9, 11.8, .3), .11); side(PARTS, "Leg", leg, (.2, 0, -2), (4.8, 6.8, 4), (2.1, 5.4, .2), .05)
def paint(nm, b):
    _s.paint(nm, b); x, y, z = b.p.T; w = b.on("steel"); dye(b, w, "9fb0c8", "d4e0ee", "66769a", 12, 28, g=.95); w = b.on("brass"); dye(b, w, "f0b84a", "ffe08c", "b57a34", 5, 29, g=.95); dye(b, b.on("horn"), "f0e2c4", "fff8e8", "b59a80", 22, 29, g=.6); dye(b, b.on("wood"), "3f74b4" if nm == "ArmL" else "8a5a40", g=.5)
    if nm == "ArmL": c = V(-6.6, 7.6, 6.6); q = b.p - c; a = np.arctan2(q[:, 1], q[:, 0] * .9 + q[:, 2] * .42); b.over(rgb("f2e6cc"), .95 * b.on("wood") * (np.sin(a * 4) > 0))
