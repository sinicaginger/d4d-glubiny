"""Огонёк: капля пламени на угольных башмачках. Языки отдельными частями: пляшут, как у прежней фигурки"""
from toy import *
SHUT = "head"
def fire(b, r, y0, y1, red):
    """жар: в середине лица светлый, к кончикам языков красный. r — насколько далеко от горячего места (0…1)"""
    y = b.p[:, 1]; one = np.ones_like(b.c); c = mix(one * rgb("ff8126"), rgb("ffcf52"), st(1.0, .55, r)); c = mix(c, rgb("ffedaa"), .85 * st(.70, .30, r)); c = mix(c, rgb("f4491f"), .85 * st(y0, y1, y)); c = mix(c, rgb(red), .6 * st(.95, .45, b.ao)); c = mix(c, rgb("ffd466"), .5 * st(.10, .3, b.cv)); b.c[:] = c; b.lit[:] = .24; b.g[:] = .55; b.body[:] = 1
def coal(b, w, k=.9): dye(b, w, "3a303c", "5e4e5e", "1f1824", 0, 4, g=.45); n = noise(b.p / 20, 9, 3); q = w * st(.30, .40, n) * st(.52, .42, n); b.over(rgb("ff8a2c"), k * q); b.lit = np.maximum(b.lit, .4 * k * q)
def head(p):
    m = Mix(p); m.add("fire", ell(p, (0, 9.0, 0), (7.9, 7.3, 7.4))); m.add("fire", tube(p, ((0, 12.6, -.2), (0, 17.6, -1.0), (0, 20.4, -1.4)), (5.6, 3.6, 2.2), 7), 2.6)
    for s in (-1, 1): m.add("fire", tube(p, ((s * 5.6, 7.6, 2.4), (s * 8.4, 7.0, 3.2), (s * 9.6, 8.6, 3.6)), (1.9, 1.5, .5), 7), 1.0)
    for a in (0.35, -1.9, 2.3): m.add("fire", tube(p, ((np.sin(a) * 4.4, 14.6, np.cos(a) * 3.6), (np.sin(a) * 6.2, 17.6, np.cos(a) * 5.0), (np.sin(a) * 5.6, 20.4, np.cos(a) * 4.8)), (2.2, 1.5, .15), 8), 1.4)
    m.d = smax(m.d, 1.9 - p[:, 1], 1.2); return m
def tail(p): m = Mix(p); m.add("fire", tube(p, ((0, 17.4, -1.0), (1.5, 21.6, -1.6), (-.5, 26.2, -2.8), (2.2, 31.0, -3.2)), (3.3, 3.0, 1.9, .12), 16)); return m
def wing(p, s): m = Mix(p); m.add("fire", tube(p, ((s * 5.0, 11.4, -1.6), (s * 8.6, 13.4, -2.0), (s * 8.0, 17.4, -2.4), (s * 9.8, 21.2, -2.2)), (2.5, 2.3, 1.4, .1), 14)); return m
def leg(p, s):
    m = Mix(p); m.add("coal", ell(p, (s * 3.7, 1.9, 1.1), (2.75, 2.0, 3.4))); q = p - V(s * 3.7, 1.9, 1.1)
    for a in range(9): u = V(np.cos(a * 2.4) * .8, .35 + .3 * np.sin(a * 1.7), np.sin(a * 2.4)); u /= np.linalg.norm(u); m.d = smax(m.d, q @ u - 2.15 - .5 * abs(u[2]), .22)
    m.add("coal", tube(p, ((s * 3.4, 4.6, .4), (s * 3.6, 2.4, .6)), (1.5, 1.7), 4), .5); m.d = smax(m.d, .06 - p[:, 1], .25); return m
PARTS = {"head": (head, (-10.6, 1.4, -8.6), (10.6, 23, 8.6), (0, 2.6, 0), .70), "tail": (tail, (-4.4, 13, -6), (5, 32, 3), (0, 17, -1), .10)}
two(PARTS, "wing", wing, (2, 8, -5), (11, 22.4, 2), (5, 12, -1.4), .05); two(PARTS, "leg", leg, (.6, 0, -2.8), (7, 6.6, 5), (3.6, 2.6, .6), .05)
def paint(nm, b):
    x, y, z = b.p.T
    if nm == "head": fire(b, np.linalg.norm((b.p - V(0, 7.6, 7.0)) / V(8.4, 7.6, 9.5), axis=1), 16.5, 24, "e2501f"); fr = front(b, "fire", z=3); face(b, fr, 3.0, 9.4, 1.18, 5.0, 7.2, 1.35, col="ff5a3c", mouth=(1.0, 7.1, .6, .16), line="5a1c12")
    elif nm == "tail": fire(b, np.full(len(x), .8) + .0 * x, 20, 29, "e2501f"); b.over(rgb("ffd45a"), .75 * st(22, 17, y))
    elif nm.startswith("wing"): fire(b, np.full(len(x), .82), 13, 20, "e2501f")
    else: b.c[:] = rgb("3a303c"); b.g[:] = .4; coal(b, b.on("coal"))
