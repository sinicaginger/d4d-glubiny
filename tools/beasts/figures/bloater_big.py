"""Гнилушка взрослая: болотная жаба-валун. Бородавки, на спине грибы и мох, широкий рот"""
from mobkit import *
from wild import *
import lids
BACK, SHUT = False, ""

STEP, TRIS, SCALE = .22, 18000, .040
EYE = dict(c=(5.6, 17.6, 7.4), n=(.70, .10, .70), r=1.75, ry=.95, up=.72, slope=-.04, sink=.55)
def body(p):
    m = Mix(p); x, y, z = p.T; m.add("fur", ell(p, (0, 9.6, -2.6), (11.6, 8.8, 11.4))); m.add("fur", ell(p, (0, 10.4, 6.4), (9.4, 5.8, 6.8)), 3.0); m.add("fur", ell(p, (0, 6.0, 6.4), (8.4, 4.8, 6.0)), 2.0)
    for s in (-1, 1):
        m.add("fur", ell(p, (s * 5.2, 16.4, 5.8), (2.9, 2.9, 2.9)), 1.6); m.add("fur", ell(p, (s * 10.4, 5.4, -5.0), (4.4, 5.0, 6.4)), 1.4); m.add("fur", tube(p, ((s * 7.6, 7.4, 5.4), (s * 11.0, 4.4, 6.8), (s * 9.6, 1.2, 9.6)), (2.9, 2.2, 1.9), 10), 1.2)
        for X, Z, L, a0 in ((9.6, 9.8, 3.6, 0), (11.4, -.6, 4.4, .3)): [m.add("toe", tube(p, ((s * X, 1.0, Z), (s * X + s * np.sin(a) * L, .7, Z + np.cos(a) * L)), (1.15, .85), 4), .5) for a in (a0 - .55, a0, a0 + .55)]
    for a, b_, c, r in ((3.6, 17.0, -1.0, 1.5), (-4.6, 17.2, -3.4, 1.9), (8.4, 13.4, -1.0, 1.6), (-9.2, 12.4, 0, 1.7), (7.0, 14.8, -7.4, 2.1), (-7.4, 13.8, -8.4, 1.6), (0, 14.6, 9.0, 1.1), (-3.0, 15.0, 7.6, .9), (10.4, 9.4, -8.0, 1.5), (-10.8, 9.0, -6.4, 1.8)): m.add("wart", ell(p, (a, b_, c), (r, r * .8, r)), .8)
    m.add("moss", ell(p, (.6, 17.2, -6.4), (5.6, 1.8, 5.2)), .8); tufts(m, p, "moss", [((np.sin(a) * 4.6 + .6, 17.0, -6.4 + np.cos(a) * 4.2), (np.sin(a) * 7.0 + .6, 13.8, -6.4 + np.cos(a) * 6.6), 1.4, (np.sin(a), .8, np.cos(a))) for a in np.radians(np.arange(20, 380, 45))], .8)
    for a, c, h, q in ((0, -6.6, 7.0, 4.2), (4.2, -4.6, 4.4, 2.6), (-3.6, -8.6, 3.6, 2.4), (-2.4, -3.2, 2.4, 1.6)): m.add("stem", tube(p, ((a, 17.0, c), (a * 1.2 + .3, 17.4 + h, c - .4)), (q * .30, q * .26), 4), .5); cc = (a * 1.2 + .3, 17.4 + h, c - .4); m.add("cap", smax(ell(p, cc, (q, q * .8, q)), cc[1] - .2 - y, .4), .1)
    mouth = np.abs(y - 8.6 - .018 * x * x) - .16; m.d = smax(m.d, -smax(smax(mouth, 6.0 - z, .2), np.abs(x) - 8.4, .2), .25); lids.orb(m, p, **EYE); m.d = smax(m.d, .06 - y, .3); return m
PARTS = {"Body": (body, (-17, 0, -15.6), (17, 29.4, 15.4), (0, 0, 0), 1.0)}
def paint(nm, b):
    x, y, z = b.p.T; n = b.n; pelt(b, "7c8a58", "474f40", "b4bd84", (9, 9, 9), .6); b.g[:] = .6; area(b, st(8.4, 7.2, y - .018 * x * x) * st(.0, .5, n[:, 2]) * (z > 3), "d6cf9c", .2, g=.55); k = noise(b.p / 20, 7, 3); area(b, st(.35, .55, k) * (y > 9), "56613f", .1, g=.6); shade(b, .9); area(b, b.on("wart"), "a8ad6a", dark="6a6c46", stroke=.3, g=.7); b.over(rgb("dfe09a"), .6 * b.on("wart") * st(.1, .3, b.cv)); area(b, b.on("moss"), "6fa03e", dark="3f6a30", stroke=.7, g=.2); area(b, b.on("stem"), "eadcc0", dark="b09a84"); w = b.on("cap"); area(b, w, "b8543e", dark="6e2a30", stroke=.4, g=.6); b.over(rgb("f6d8b0"), .9 * w * st(.45, .55, noise(b.p / 20, 9, 8)) * (n[:, 1] > .1)); area(b, b.on("toe"), "56613f", g=.6)
    b.over(rgb("2e2a26"), (1 - st(.12, .26, np.abs(y - 8.6 - .018 * x * x))) * (z > 6.0) * (np.abs(x) < 8.6)); lids.look(b, iris="e0a840", lidc="6a7550", **EYE)
