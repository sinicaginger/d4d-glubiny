"""Призрак: привидение-капелька с хвостом"""
from mobkit import *
SCALE = .043
def body(p):
    m = Mix(p); m.add("veil", ell(p, (0, 15.4, 1.0), (7.0, 6.9, 6.6))); m.add("veil", tube(p, ((0, 13.6, .6), (0, 9.2, -.4), (.8, 5.0, -3.0), (0, 2.6, -7.0), (-1.2, 3.6, -10.4)), (6.6, 5.6, 3.8, 2.1, .9), 18), 2.5); x, y, z = p.T
    for a in np.radians([-70, -25, 25, 70]): m.add("veil", ell(p, (np.sin(a) * 5.0, 7.4, np.cos(a) * 4.4 - .4), (1.9, 2.7, 1.9)), 1.4)
    for s in (-1, 1): m.add("veil", ell(p, (s * 4.2, 13.4, 5.0), (2.4, 2.1, 2.2)), 1.8)
    m.add("curl", tube(p, ((0, 21.6, .8), (-.2, 23.8, .8), (1.2, 25.2, 1.0), (2.8, 24.6, 1.2)), (2.1, 1.4, 1.05, .7), 11), 1.4); return m
def arm(p, s): m = Mix(p); m.add("veil", tube(p, ((s * 6.0, 13.0, 1.2), (s * 8.6, 11.2, 3.2), (s * 9.4, 10.4, 6.0)), (1.7, 1.75, 1.6), 8)); return m
PARTS = {"Body": (body, (-8, 1, -12), (8, 26.6, 8.4), (0, 0, 0), .86)}
side(PARTS, "Arm", arm, (4, 8, -1), (11.6, 15.2, 8), (6.4, 13, 1.2), .07)
def paint(nm, b):
    x, y, z = b.p.T; coat(b, "dfeefc", "ffffff", "a9c4f2", "8a93d8", 2, 20, g=.6); b.over(rgb("b9a8f0"), .7 * st(9, 2, y)); fold(b, .75); b.lit[:] = .10
    if nm == "Body": fr = front(b, "veil", z=3); face(b, fr, 2.9, 16.2, 1.1, 4.7, 13.8, 1.35, "f7a0c4", ry=1.5); k = disc(b, 0, 13.0, 1.15, 1.35) * fr; b.over(rgb("4a3a78"), k); b.over(rgb("f08fb4"), k * disc(b, 0, 12.2, .8, .7)); b.body *= 1 - k
