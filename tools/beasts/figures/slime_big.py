"""Слизень взрослый: большой студенистый зверь. Наплывы складками, рожки-усики, на спине прилипли листья и ягоды, спокойные глаза"""
from mobkit import *
from wild import *
import lids
BACK, SHUT = False, ""

STEP, TRIS, SCALE = .22, 16000, .042
EYE = dict(c=(4.1, 12.4, 8.5), n=(.46, .04, .88), r=1.85, ry=1.0, up=1.08, slope=-.08, sink=.55)
def body(p):
    m = Mix(p); x, y, z = p.T; m.add("fur", ell(p, (0, 10.0, -.6), (10.0, 9.8, 9.6))); m.add("fur", ell(p, (0, 16.0, -2.0), (6.6, 5.4, 6.4)), 3.0)
    for i, a in enumerate(np.radians(np.arange(0, 360, 36))): s, c = np.sin(a), np.cos(a); r = 2.6 + .9 * (i % 3); m.add("fur", tube(p, ((s * 7.6, 6.0 - (i % 3), c * 7.2), (s * 9.8, 2.8, c * 9.4), (s * (11.0 + (i % 2) * 1.6), .8, c * (10.6 + (i % 2) * 1.6))), (r * .8, r, r * .8), 8), 3.6)
    for s in (-1, 1): m.add("fur", tube(p, ((s * 3.2, 19.0, -.4), (s * 5.0, 23.4, 1.0), (s * 8.0, 24.6, 3.0), (s * 9.4, 22.8, 4.4)), (2.0, 1.25, 1.0, 1.0), 14), 1.4); m.add("drop", ell(p, (s * 9.6, 22.0, 4.8), (1.7, 1.7, 1.7)), .4)
    for c_, r in (((-3.0, 20.2, -5.4), 1.6), ((-1.0, 21.0, -5.8), 1.3), ((-2.4, 21.8, -4.6), 1.2)): m.add("berry", ell(p, c_, (r, r, r)), .1)
    for a, b_, w, up in (((-2.0, 20.4, -5.0), (-7.6, 22.0, -8.0), 2.0, (0, 1, .3)), ((-1.4, 20.6, -5.8), (3.4, 21.8, -9.4), 1.8, (0, 1, .3)), ((5.4, 16.4, -6.0), (9.4, 17.4, -9.4), 1.7, (.4, 1, -.3))): m.add("leaf", leaf(p, a, b_, w, .32, up, bend=.6, groove=.35), .1)
    lids.orb(m, p, **EYE); m.d = smax(m.d, .06 - y, .3); return m
PARTS = {"Body": (body, (-15.4, 0, -15.4), (15.4, 26.4, 15.4), (0, 0, 0), 1.0)}
def paint(nm, b):
    x, y, z = b.p.T; n = b.n; pelt(b, "f4899c", "c04e78", "ffc4c0", (5, 5, 5), .4); b.g[:] = .85; b.over(rgb("d85f8c"), .6 * st(13, 22, y)); b.over(rgb("ffd0c4"), .65 * st(7, 0, y)); b.sh = rgb("b8447a"); shade(b, 1.0); b.over(rgb("ffe4dc"), .5 * st(.08, .3, b.cv)); area(b, b.on("drop"), "ffd27a", dark="f09a5a", stroke=.4, g=1.0); area(b, b.on("berry"), "7a3fa0", dark="4a2468", stroke=.3, g=.95); area(b, b.on("leaf"), "7fae48", dark="4a7836", stroke=.5, g=.4)
    lids.look(b, rim=.0, iris="c04a80", lidc="ee8298", dark="3a1028", **EYE); w = st(.2, .5, n[:, 2]) * (z > 5); b.over(rgb("7a2448"), w * (1 - st(.13, .26, np.abs(y - 8.2 - .06 * x * x))) * (np.abs(x) < 2.6))
