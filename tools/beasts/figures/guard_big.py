"""Щитоносец взрослый: скелет-латник за высоким щитом. Шлем с забралом и рогами, булава"""
from skeleton_big import *
import skeleton_big as _s
STEP, TRIS, SCALE = .19, 22000, .0255
def body(p):
    m = Mix(p); x, y, z = p.T; b = _s.body(p); keep = ~np.isin(b.id, [b.names.index(q) for q in ("cloth",) if q in b.names]) ; m = b
    for s in (-1, 1): m.add("horn", tube(p, ((s * 3.6, 36.0, .4), (s * 6.8, 37.0, .8), (s * 8.0, 40.2, 1.6), (s * 7.0, 43.0, 2.4)), (1.3, 1.1, .7, .08), 14), .3); m.add("steel", smax(ell(p, (s * 6.0, 26.4, -.2), (3.0, 2.6, 2.9)), 24.8 - y, .3), .1); m.add("steel", ring(p, (s * 6.2, 24.8, -.2), 2.7, .42), .1)
    q = ell(p, (0, 22.6, -.2), (4.9, 4.7, 3.9)); m.add("steel", smax(smax(np.abs(q) - .32, 18.8 - y, .3), y - 26.0, .3), .15); m.add("brass", tube(p, ((0, 25.6, 3.4), (0, 19.2, 3.4)), (.35, .35), 3), .2); return m
def shield(m, p):
    c = V(-8.6, 16.4, 7.6); n = V(-.34, .02, .94); n = n / np.linalg.norm(n); u = np.cross(V(0, 1, 0), n); u /= np.linalg.norm(u); v = np.cross(n, u); q = p - c; X, Y, H = q @ u, q @ v, q @ n; H = H + .030 * X * X + .004 * Y * Y; w = 6.6 * np.where(Y > -1, 1.0, np.clip(1 - ((-1 - Y) / 11.6) ** 2.1, 0, 1)); e = smax(np.abs(X) - w, Y - 10.4 + .035 * X * X, .4); m.add("wood", smax(np.abs(H) - .42, e, .3) * .7, .1); m.add("steel", np.hypot(e, H) * .75 - .55, .1); m.add("steel", smax(np.abs(H - .3) - .45, np.minimum(np.abs(X), np.abs(Y - 2.0)) - .75, .2) .clip(-9, 9) * .7 + 9 * (e > 0), .1); m.add("brass", ell(p, tuple(c + v * 2.0 + n * .7), (1.9, 1.9, 1.5)), .3)
    for a, h in ((-4.6, 8.0), (4.6, 8.0), (-4.6, -3.6), (4.6, -3.6)): m.add("brass", ell(p, tuple(c + u * a + v * h - n * .2), (.6, .6, .6)), .1)
def arm(p, s):
    m = Mix(p); bone_(m, p, (s * 5.6, 25.8, -.2), (s * 7.2, 19.8, -.4), .62); bone_(m, p, (s * 7.2, 19.4, -.2), (s * 7.6, 15.2, 3.6), .52); m.add("bone", ell(p, (s * 7.6, 14.6, 4.6), (.95, .9, 1.1)), .3); m.add("steel", tube(p, ((s * 7.3, 18.4, .8), (s * 7.55, 16.0, 2.9)), (1.25, 1.0), 3), .15)
    if s < 0: shield(m, p); return m
    c = V(7.6, 14.6, 5.0); u = V(0, .45, .893); m.add("belt", tube(p, (tuple(c - u * 3.0), tuple(c + u * 9.4)), (.5, .55), 3), .1); m.add("brass", ell(p, tuple(c - u * 3.2), (.8, .8, .8)), .1); h = c + u * 10.8; m.add("steel", ell(p, tuple(h), (1.9, 1.9, 1.9)), .1)
    for a in range(6): r_ = V(1, 0, 0) * np.cos(a * 1.047) + np.cross(u, V(1, 0, 0)) * np.sin(a * 1.047); m.add("steel", leaf(p, tuple(h - u * 2.2 + r_ * 1.4), tuple(h + u * 2.4 + r_ * 1.4), 1.6, .32, tuple(np.cross(u, r_)), tip=.8), .1)
    m.add("steel", cone(p, tuple(h + u * 1.4), tuple(h + u * 3.6), .8, .08), .2)
    for k in (-.6, .1, .8): m.add("bone", tube(p, [tuple(c + V(dx, 0, 0) + u * k + V(0, .893, -.45) * dv) for dx, dv in ((.7, .2), (.2, .8), (-.7, .3))], (.32, .32, .25), 6), .1)
    return m
PARTS = {"Body": (body, (-9.4, 4, -9), (9.4, 44, 6.6), (0, 0, 0), .60)}
side(PARTS, "Arm", arm, (1.0, 2.4, -3.4), (17.0, 30.6, 20), (5.4, 25.8, -.2), .14); side(PARTS, "Leg", leg, (.8, 0, -1.8), (4.8, 15.8, 4.4), (2.4, 14.4, -.2), .06)
def paint(nm, b):
    _s.paint(nm, b); x, y, z = b.p.T; w = b.on("cloth"); area(b, w, "35608e", dark="1c3358", stroke=.7, g=.2); b.over(rgb("7fb0d4"), .45 * w * st(.10, .3, b.cv)); horn(b, b.on("horn"), "8a7868", "f2e6cc", 36, 42, y * 3.2); w = b.on("wood"); area(b, w, "35608e", dark="1f3a62", stroke=.8, g=.35); b.over(rgb("d8c9a0"), .9 * w * (x * .94 + z * .34 > (-8.6 * .94 + 7.6 * .34)) * (nm == "ArmL")); b.over(rgb("5a3a2a"), .6 * w * st(.62, .75, noise(b.p / 20, 9, 2) * .3 + .5))
