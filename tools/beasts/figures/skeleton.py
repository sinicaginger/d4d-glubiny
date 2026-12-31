"""Скелет: большой круглый череп и маленькие косточки"""
from mobkit import *
SCALE = .038
def body(p):
    m = Mix(p); m.add("bone", ell(p, (0, 20.4, .6), (7.6, 6.8, 7.0))); m.add("bone", ell(p, (0, 15.4, 3.6), (4.9, 3.0, 3.9)), 1.6)
    for s in (-1, 1): m.d = smax(m.d, -ell(p, (s * 2.95, 19.6, 7.4), (1.95, 2.2, 1.9)), .35); m.add("bone", ell(p, (s * 5.0, 17.0, 4.2), (2.2, 1.7, 2.2)), 1.2)
    m.add("spine", tube(p, ((0, 13.4, 0), (0, 5.8, 0)), (1.3, 1.3), 3), .4)
    for y, r in ((11.6, 3.9), (9.4, 3.5)): m.add("bone", ring(p, (0, y, .4), r, .82, .82), .3)
    m.add("bone", ell(p, (0, 6.0, .2), (3.6, 1.8, 2.7)), .5); m.add("scarf", ring(p, (0, 13.4, .4), 3.3, 1.25), .2); m.add("scarf", tube(p, ((-1.6, 13.0, -3.4), (-2.6, 11.0, -5.6), (-2.2, 8.6, -7.4)), (1.1, 1.3, 1.5), 7), .3); return m
def arm(p, s):
    m = Mix(p); m.add("bone", ell(p, (s * 4.9, 11.8, .3), (1.35, 1.35, 1.35))); m.add("bone", tube(p, ((s * 5.0, 11.6, .3), (s * 6.4, 8.8, .6), (s * 7.0, 6.4, 2.0)), (.85, .8, .85), 7), .4); m.add("bone", ell(p, (s * 7.1, 5.6, 2.6), (1.55, 1.45, 1.55)), .3)
    if s > 0: m.add("bat", tube(p, ((7.3, 5.4, .2), (7.3, 6.4, 4.6), (7.3, 8.2, 11.6)), (.75, .95, 1.75), 7), .1); m.add("bat", ell(p, (7.3, 8.4, 12.0), (1.9, 1.9, 1.6)), .3)
    return m
def leg(p, s): m = Mix(p); m.add("bone", ell(p, (s * 2.1, 5.2, .2), (1.2, 1.2, 1.2))); m.add("bone", tube(p, ((s * 2.1, 5.0, .2), (s * 2.3, 1.8, .2)), (.9, .85), 3), .4); m.add("bone", ell(p, (s * 2.4, 1.1, 1.0), (1.75, 1.15, 2.5)), .4); m.d = smax(m.d, .06 - p[:, 1], .2); return m
PARTS = {"Body": (body, (-8.6, 3.6, -9.6), (8.6, 28, 9), (0, 0, 0), .72)}
side(PARTS, "Arm", arm, (3, 3.4, -2.2), (9.8, 13.8, 14.4), (4.9, 11.8, .3), .09); side(PARTS, "Leg", leg, (.2, 0, -2), (4.8, 6.8, 4), (2.1, 5.4, .2), .05)
def paint(nm, b):
    x, y, z = b.p.T; coat(b, "f4ead6", "fffaf0", "dfc6b0", "a98292", 1, 26, g=.5); fold(b, .8); dye(b, b.on("spine"), "d9c3b4"); w = b.on("scarf"); dye(b, w, "e0596a", "f47c84", "b83e58", 8, 15, g=.4); dye(b, b.on("bat"), "a8714e", "c58c62", "7f503c", 4, 10, g=.4)
    if nm == "Body":
        k = np.zeros(len(x))
        for s in (-1, 1): q = np.linalg.norm((b.p - V(s * 2.95, 19.6, 6.9)) / V(2.1, 2.35, 2.2), axis=1); k = np.maximum(k, 1 - st(.92, 1.04, q)); 
        dye(b, k * (z > 3), "2a1c34", g=.35)
        for s in (-1, 1): e = disc(b, s * 2.75, 19.4, .72, .85) * (z > 3) * k; b.over(rgb("ffd76a"), e); b.over(rgb("fff6cc"), disc(b, s * 2.75 - .2, 19.75, .26, .26) * e); b.lit = np.maximum(b.lit, .6 * e)
        fr = front(b, "bone", z=5); [cheek(b, s * 5.2, 16.7, 1.2, .7, fr, rgb("f59aa0")) for s in (-1, 1)]; b.over(rgb("2a1c34"), disc(b, 0, 17.3, .55, .5) * fr); smile(b, 2.3, 15.2, .55, .14, fr, rgb("4a3040")); [b.over(rgb("4a3040"), (1 - st(.10, .22, np.abs(x - c))) * (np.abs(y - 15.0 - .10 * (c * c - 2)) < .75) * fr) for c in (-1.5, -.5, .5, 1.5)]
        b.over(rgb("b99a94"), .9 * (1 - st(.10, .24, np.abs(x + 3.4 - .5 * np.sin(y * 2.6)))) * st(22.6, 23.2, y) * st(26.4, 25.6, y) * (z > 0) * b.on("bone"))
