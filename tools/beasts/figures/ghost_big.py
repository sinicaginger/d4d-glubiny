"""Призрак взрослый: высокая фигура в длинном покрывале, вместо лица тень с двумя огоньками, рукава и шлейф летят назад"""
from mobkit import *
from wild import *
import lids
BACK, SHUT = False, ""

STEP, TRIS, SCALE = .20, 17000, .029
PIT = (1.45, 29.6, 4.9, (.95, 1.25, 2.0))
def body(p):
    m = Mix(p); x, y, z = p.T; h = ell(p, (0, 29.6, .6), (5.0, 5.6, 5.2)); h = smin(h, tube(p, ((0, 32.4, -1.4), (0, 33.4, -5.0), (0, 31.0, -8.6)), (3.4, 1.9, .5), 9), 2.0); h = smax(h, -ell(p, (0, 29.0, 6.4), (3.3, 4.3, 3.0)), .8); m.add("veil", h); m.add("dark", ell(p, (0, 29.2, 1.4), (3.9, 4.6, 3.7)))
    m.add("veil", tube(p, ((0, 25.6, 0), (0, 21.6, -.2), (0, 16.0, -.6)), (3.4, 4.2, 3.4), 8), 2.0); th = np.arctan2(x, z + 1.0); t = np.clip((18 - y) / 18, 0, 1); zc = -1.0 - 9.0 * t ** 2.2; r = np.hypot(x, z - zc); R = 3.2 + 4.4 * t ** .8 * (1 - .55 * t ** 3) + .55 * np.sin(th * 8) * t; m.add("veil", smax(smax(r - R, y - 18.4, 1.0), 1.4 + 2.4 * np.abs(np.sin(th * 2.5 + .4)) - y, .8) * .72, 1.6)
    tufts(m, p, "ribbon", [((s * 3.0, 24.4, -2.6), (s * (6.4 + i * 2), 15.0 - i * 4.6, -11.0 - i * 2.4), 1.0, (s * 1.2, -1.0, -2.6)) for s in (-1, 1) for i in (0, 1)], .6, 14); m.add("gem", ell(p, (0, 23.6, 3.9), (.95, 1.25, .7)), .1); pits(m, p, *PIT); return m
def arm(p, s):
    m = Mix(p); m.add("veil", tube(p, ((s * 3.6, 24.0, 0), (s * 6.8, 19.4, 1.2), (s * 7.6, 16.4, 5.0)), (1.8, 1.9, 2.4), 10)); tufts(m, p, "veil", [((s * 7.2, 17.4, 3.6), (s * 8.4, 9.4, 1.6), 1.7, (0, 0, .6)), ((s * 7.6, 16.4, 5.0), (s * 8.4, 11.0, 5.4), 1.4, (0, 0, .3))], 1.0)
    for q in (-.7, 0, .7): m.add("hand", tube(p, ((s * 7.6 + q * .8, 16.6, 6.4), (s * 7.6 + q * 1.4, 15.8, 9.0), (s * 7.6 + q * 1.4, 13.8, 10.0)), (.62, .42, .12), 8), .2)
    return m
PARTS = {"Body": (body, (-11.6, .6, -17.4), (11.6, 36.4, 8), (0, 0, 0), .84)}
side(PARTS, "Arm", arm, (1.4, 8, -2.6), (11, 26.4, 11.2), (3.8, 23.8, 0), .08)
def paint(nm, b):
    x, y, z = b.p.T; pelt(b, "cddcf6", "8f9edc", "ffffff", (16, 4, 16), .45); b.over(rgb("8f7ad8"), .8 * st(12, 2, y) * b.on("veil", "ribbon")); b.over(rgb("ffffff"), .5 * st(.10, .3, b.cv)); b.sh = rgb("6a6cc4"); shade(b, .8); b.lit[:] = .10; area(b, b.on("ribbon"), "a99af0", dark="6f62c4", stroke=.4); area(b, b.on("dark"), "191538", g=0, stroke=0); area(b, b.on("hand"), "e6ecff", stroke=.2); w = b.on("gem"); area(b, w, "7fe8f4", stroke=0, g=1.0); b.lit[w] = .5
    if nm == "Body": glowpits(b, *PIT, "7fe8f4", "f4ffff", "191538", .62)
