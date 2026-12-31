"""Мерцун: ночной мотылёк с пушистым воротником и светящимися усиками"""
from toy import *
def body(p):
    m = Mix(p); m.add("fur", ell(p, (0, 7.4, -2.6), (3.9, 3.8, 5.4)))
    for a in np.linspace(0, 2 * np.pi, 10, endpoint=False): m.add("ruff", ell(p, (np.sin(a) * 3.1, 9.2 + np.cos(a) * 2.5, 1.7), (1.75, 1.75, 1.7)), .7)
    for s in (-1, 1): m.add("paw", ell(p, (s * 2.0, 4.3, .8), (1.15, 1.35, 1.2)), .4); m.add("paw", ell(p, (s * 2.1, 4.0, -3.8), (1.1, 1.3, 1.2)), .4)
    return m
def head(p):
    m = Mix(p); m.add("fur", ell(p, (0, 12.8, 5.0), (6.0, 5.3, 5.2))); m.add("fur", ell(p, (0, 10.9, 9.2), (1.8, 1.2, 1.1)), 1.2); m.add("nose", ell(p, (0, 11.5, 10.1), (.62, .42, .4)), .1)
    for s in (-1, 1): m.add("fur", ell(p, (s * 3.7, 10.7, 6.8), (2.3, 1.9, 2.2)), 1.7); m.add("stem", tube(p, ((s * 2.2, 17.2, 5.2), (s * 3.0, 20.4, 5.8), (s * 5.2, 22.6, 7.2)), (.75, .55, .5), 9), .5); m.add("lamp", ell(p, (s * 5.7, 23.0, 7.5), (1.55, 1.55, 1.55)), .15); m.add("ear", leaf(p, (s * 4.2, 15.8, 3.6), (s * 9.4, 18.6, 2.2), 1.7, .85, (0, .1, 1), groove=.7), .4)
    return m
def wing(p, s): m = Mix(p); m.add("wing", leaf(p, (s * 2.4, 9.4, -1.0), (s * 15.0, 18.0, -3.6), 6.0, .62, (0, .1, 1), bend=.7, tip=1.35)); m.add("wing", leaf(p, (s * 2.6, 8.6, -1.2), (s * 12.0, 3.4, -3.4), 4.2, .58, (0, .1, 1), bend=.5, tip=1.25), .5); return m
def tail(p): m = Mix(p); m.add("fur", tube(p, ((0, 7.2, -6.6), (0, 7.0, -10.0), (0, 8.8, -12.8), (0, 11.4, -13.2)), (2.5, 2.2, 1.7, 1.2), 12)); m.add("lamp", ell(p, (0, 12.4, -13.0), (1.7, 1.8, 1.7)), .2); return m
PARTS = {"body": (body, (-5.6, 2.4, -8.6), (5.6, 14, 4), (0, 0, 0), .20), "head": (head, (-10.2, 7, -.8), (10.2, 25, 11), (0, 9, 2), .44), "tail": (tail, (-3, 4.2, -15.4), (3, 14.6, -4), (0, 7, -7), .08)}
two(PARTS, "wing", wing, (1.4, -1, -5.4), (17, 23.5, 1.2), (3, 9, -1), .14)
def paint(nm, b):
    x, y, z = b.p.T; ax = np.abs(x); coat(b, "6b62a8", "8f86cc", "554c94", "3b3078", 3, 18)
    if nm == "head": dye(b, round_(b, (0, 10.0, 8.6), (3.9, 2.6, 4.0), .14) * b.on("fur"), "e9e4fb")
    if nm == "body": dye(b, st(6.0, 4.8, y) * b.on("fur"), "cfc8f2")
    fold(b); dye(b, b.on("ruff"), "f7f3ff", "ffffff", "d9d0f4", 6, 13); dye(b, b.on("paw"), "4d4488", "5c5398"); dye(b, b.on("nose"), "3a2c5e", g=.8); dye(b, b.on("stem"), "8f86cc"); dye(b, b.on("ear") * st(-.0, -.08, b.cv) * (b.n[:, 2] > 0), "f3b6e0")
    dye(b, b.on("lamp"), "8ff4ff", "d6fdff", g=.9, lit=.85)
    if nm.startswith("wing"):
        up = y > 9.2; r = np.hypot(ax - 9.4, (y - 14.6) * 1.0); r2 = np.hypot(ax - 8.2, y - 5.4); dye(b, np.ones(len(x)), "d9cffb", g=.55); b.over(rgb("f6b9e6"), .8 * st(9.5, 14.5, ax)); b.over(rgb("a89be8"), .7 * st(6.5, 2.5, ax)); b.over(WH, .95 * st(.16, .34, b.cv) * 1.0)
        for q, R in ((r, 2.3), (r2, 1.6)): k = 1 - st(R - .12, R + .12, q); b.over(rgb("ffffff"), k); k = 1 - st(R * .62 - .12, R * .62 + .12, q); b.over(rgb("8ff0ff"), k); b.lit = np.maximum(b.lit, k * .55)
    if nm == "head": fr = front(b, "fur", z=4); face(b, fr, 3.0, 13.4, 1.05, 4.5, 11.0, 1.2, "f58ac0", mouth=(.6, 10.2, .34, .13), line="3a2c5e")
