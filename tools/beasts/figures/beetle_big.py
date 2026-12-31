"""Жук взрослый: рогач. Длинный гранёный панцирь, могучие жвалы, шипастые лапы"""
from mobkit import *
from wild import *
import lids
BACK, SHUT = False, ""

STEP, TRIS, SCALE = .18, 17000, .050
def body(p):
    m = Mix(p); x, y, z = p.T; m.add("under", ell(p, (0, 6.4, -5.0), (6.0, 3.0, 10.4))); d = smax(ell(p, (0, 6.6, -5.6), (7.6, 7.0, 11.6)), 5.6 - y, .7); d = d + .5 * np.exp(-(x / .45) ** 2) * st(6, 9, y) * (z < 3.6) + .16 * np.cos(np.abs(x) * 2.6) * st(7, 9, y) * (z < 3); m.add("shell", smax(d, z - 3.8, .5) * .9, .3)
    m.add("neck", smax(ell(p, (0, 7.4, 6.0), (6.9, 5.4, 4.0)), 5.0 - y, .5), .3); m.add("head", ell(p, (0, 7.2, 11.0), (4.3, 3.1, 3.4)), .4); m.add("neck", tube(p, ((0, 11.6, 6.4), (0, 14.2, 8.0), (0, 17.0, 8.0)), (1.7, 1.15, .18), 8), .8)
    for s in (-1, 1):
        m.add("horn", tube(p, ((s * 2.0, 7.4, 13.2), (s * 5.4, 9.4, 16.6), (s * 5.6, 12.6, 21.4), (s * 2.0, 15.2, 24.4)), (1.35, 1.25, .95, .12), 18), .3); m.add("horn", tube(p, ((s * 5.6, 11.0, 19.2), (s * 3.2, 11.8, 20.6)), (.75, .10), 4), .3); m.add("horn", tube(p, ((s * 4.6, 9.0, 15.8), (s * 2.6, 9.6, 16.8)), (.65, .10), 4), .3)
        m.add("eye", ell(p, (s * 3.6, 8.2, 11.8), (1.25, 1.2, 1.3)), .08); m.add("lid", ell(p, (s * 3.6, 9.2, 11.7), (1.5, .55, 1.6)), .15); m.add("horn", tube(p, ((s * 1.4, 9.4, 13.4), (s * 3.4, 13.6, 14.6), (s * 7.4, 16.4, 14.6)), (.32, .26, .22), 9), .1); m.add("horn", ell(p, (s * 7.7, 16.6, 14.6), (.8, .6, .6)), .2)
    return m
PARTS = {"Body": (body, (-9.4, 2.6, -18), (9.4, 18.4, 26), (0, 0, 0), .76)}
for i in range(6): s = 1 if i % 2 else -1; z, dz = ((6.4, 5.4), (-1.6, .4), (-8.4, -6.4))[i // 2]; bugleg(PARTS, i, s, ((5.4, 6.4, z), (10.6, 10.4, z + dz * .5), (13.6, 4.6, z + dz * .9), (16.4, .7, z + dz * 1.3)), (1.35, 1.15, .75, .42), .036, 14, False)
def paint(nm, b):
    x, y, z = b.p.T; pelt(b, "2f8f7c", "14474f", "7fe0b4", (8, 8, 16), .4); b.g[:] = .7; b.over(rgb("3f5fc0"), .6 * b.on("shell") * st(-5, -15, z)); b.over(rgb("0c2c38"), .9 * b.on("shell") * np.exp(-(x / .4) ** 2)); shade(b, .9); b.over(rgb("a8f4cc"), .5 * b.on("shell", "neck") * st(.10, .3, b.cv))
    area(b, b.on("under"), "8a5a3c", dark="54332c"); area(b, b.on("head"), "1f5660", dark="0e2c3a", g=.7); area(b, b.on("lid"), "14474f", g=.6); w = b.on("horn"); area(b, w, "a4562c", dark="5a2a22", stroke=.4, g=.75); b.over(rgb("f0b060"), .85 * w * st(16, 24, z)); area(b, b.on("limb"), "1f5660", dark="0e2c3a", g=.65); b.over(rgb("a4562c"), .9 * b.on("limb") * st(4.4, 2.2, y))
    w = b.on("eye") * 1.0; area(b, w, "f2b23c", dark="a8622a", stroke=0, g=1.0); b.over(rgb("2a1410"), w * (1 - st(.50, .62, np.hypot(z - 12.3, y - 8.1)))); b.lit = np.maximum(b.lit, .12 * w)
