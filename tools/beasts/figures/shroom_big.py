"""Гриб взрослый: лесной старожил. Высокая ножка с юбкой, широкая обвисшая шляпа, корни вместо ног, спокойные глаза в тени шляпы"""
from mobkit import *
from wild import *
import lids
BACK, SHUT = False, ""

STEP, TRIS, SCALE = .20, 17000, .028
EYE = dict(c=(2.5, 15.4, 5.0), n=(.50, .0, .87), r=1.55, ry=1.02, up=1.0, slope=-.05, sink=.55)
def body(p):
    m = Mix(p); x, y, z = p.T; r = np.hypot(x, z); th = np.arctan2(x, z); m.add("fur", tube(p, ((0, 1.6, 0), (0, 8.0, 0), (0, 15.0, .4), (0, 21.0, 0)), (4.8, 4.4, 5.4, 4.6), 12)); m.add("fur", ell(p, (0, 14.2, 3.0), (3.6, 3.2, 3.4)), 2.0)
    for i, a in enumerate(np.radians([20, 75, 130, 180, 232, 288, 338])): s, c = np.sin(a), np.cos(a); m.add("root", tube(p, ((s * 3.0, 3.4, c * 3.0), (s * 6.2, 1.6, c * 6.2), (s * (8.6 + i % 2), .5, c * (8.6 + i % 2))), (1.9, 1.15, .45), 8), 1.0)
    sk = np.abs(r - (5.0 + (12.0 - y) * .62 + .5 * np.sin(th * 9))) - .30; m.add("skirt", smax(smax(sk, y - 12.2, .3), 7.4 + .7 * np.sin(th * 9 + 1) - y, .3) * .7, .3)
    for s in (-1, 1): m.add("fur", tube(p, ((s * 4.6, 12.0, .6), (s * 8.4, 9.0, 2.2), (s * 8.6, 5.6, 5.0)), (1.5, 1.15, 1.3), 9), .8)
    top = 33.6 - .010 * r * r - 6.0 * st(9, 17, r) + .45 * np.sin(th * 6 + .5) * st(8, 15, r); low = 23.6 - 3.0 * st(7, 17, r) + .5 * np.sin(th * 6 + .5) * st(8, 15, r); m.add("cap", smax(smax(smax(y - top, low - y, 1.4), r - 17.0, 3.0), ell(p, (0, 22, 0), (18.0, 14.0, 18.0)), 2.0) * .62, .3); m.add("cap", ell(p, (1.2, 33.4, -.4), (3.4, 3.0, 3.4)), 3.0)
    for a, b_, c, h, q in ((9.0, 29.4, -3.0, 3.4, 1.9), (10.8, 27.8, .6, 2.2, 1.4), (-8.4, 29.8, -5.0, 2.8, 1.7)): m.add("stem", tube(p, ((a, b_ - 1.4, c), (a * 1.05, b_ + h * .6, c)), (.55, .5), 3), .3); cc = (a * 1.05, b_ + h * .6, c); m.add("mini", smax(ell(p, cc, (q, q * .9, q)), cc[1] - .1 - y, .3), .1)
    lids.orb(m, p, **EYE); m.d = smax(m.d, .06 - y, .2); return m
PARTS = {"Body": (body, (-18.6, 0, -18.6), (18.6, 37.6, 18.6), (0, 0, 0), 1.0)}
def paint(nm, b):
    x, y, z = b.p.T; r = np.hypot(x, z); th = np.arctan2(x, z); pelt(b, "e6d3b4", "b08e78", "f8ecd4", (14, 5, 14)); shade(b); w = b.on("cap"); under = w * st(.1, -.3, b.n[:, 1]); area(b, w, "7d4ba8", dark="4c2c78", stroke=.6, g=.55); b.over(rgb("b070d8"), .7 * w * st(26, 34, y)); b.over(rgb("4c2c78"), .6 * w * st(13, 17, r))
    [b.over(rgb("f6e6f4"), .92 * w * (1 - under) * (1 - st(.86, 1.0, np.hypot(x - a, z - c) / q))) for a, c, q in ((2.0, 11.4, 2.3), (-6.8, 9.0, 1.7), (9.4, 7.6, 1.8), (-12.0, 2.6, 2.1), (12.8, -1.4, 1.6), (-4.0, 4.4, 1.2), (5.6, 3.2, 1.4), (-10.4, -6.4, 2.0), (4.6, -9.4, 2.4), (-3.4, -12.2, 1.7), (11.0, -8.4, 1.5), (-1.6, -5.4, 1.3))]; b.over(rgb("cda6d8"), under); b.over(rgb("7a4a94"), .75 * under * st(.1, .8, np.sin(th * 46))); area(b, b.on("skirt"), "f3e6f0", dark="b592bc", stroke=.5); area(b, b.on("root"), "a98574", dark="6e5058", stroke=.6); area(b, b.on("mini"), "e59a5a", dark="b0603a", g=.5); area(b, b.on("stem"), "f0e2cc")
    lids.look(b, iris="8a5ac0", lidc="cdb498", **EYE); b.over(rgb("6a4a4c"), (1 - st(.06, .16, np.abs(y - 12.7 - .05 * x * x))) * (z > 3.5) * (np.abs(x) < 1.5) * b.on("fur"))
