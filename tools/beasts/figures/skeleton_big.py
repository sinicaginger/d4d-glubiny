"""Скелет взрослый: рыцарь. Ржавый шлем с гребнем, наплечник, рваный красный плащ, длинный меч"""
from mobkit import *
from wild import *
import lids
BACK, SHUT = False, ""

STEP, TRIS, SCALE = .19, 19000, .0255
PIT = (1.15, 32.4, 4.2, (.92, .88, 1.6))
def bone_(m, p, a, c, r, nm="bone"): a, c = V(*a), V(*c); m.add(nm, tube(p, (tuple(a), tuple((a + c) / 2), tuple(c)), (r * 1.25, r * .8, r * 1.25), 6), .2); [m.add(nm, ell(p, tuple(e), (r * 1.6, r * 1.4, r * 1.6)), .4) for e in (a, c)]
def body(p):
    m = Mix(p); x, y, z = p.T; m.add("bone", ell(p, (0, 33.4, .6), (3.4, 3.7, 4.0))); m.add("bone", ell(p, (0, 30.4, 2.6), (2.1, 1.6, 2.0)), 1.0)
    for s in (-1, 1): m.add("bone", ell(p, (s * 2.0, 31.2, 3.0), (.8, .6, 1.2)), .5)
    m.d = smax(m.d, -ell(p, (0, 30.9, 4.8), (.5, .75, .8)), .15); m.d = smax(m.d, -smax(np.abs(y - 29.7 - .03 * x * x) - .12, 2.6 - z, .1), .15); m.add("bone", tube(p, ((-1.9, 30.2, .6), (-1.5, 28.7, 3.0), (0, 28.3, 4.2), (1.5, 28.7, 3.0), (1.9, 30.2, .6)), (.55, .6, .75, .6, .55), 14), .2)
    for k in range(9): m.add("bone", ell(p, (0, 27.8 - k * 1.45, -1.0 + .5 * np.sin(k * .5)), (.95, .55, .95)), .25)
    for k, (yy, rx, rz) in enumerate(((25.4, 3.7, 2.7), (23.9, 4.3, 3.2), (22.4, 4.4, 3.3), (20.9, 4.0, 3.0), (19.5, 3.3, 2.5))):
        for s in (-1, 1): m.add("bone", tube(p, [(s * rx * np.sin(a), yy - .9 * (1 - np.cos(a)) * .8, -.6 - rz * np.cos(a) * 1.0 + .2) for a in np.radians((8, 50, 95, 135, 165 - 6 * k))], (.42, .44, .44, .42, .34), 14), .15)
    m.add("bone", ell(p, (0, 23.4, 2.6), (.75, 2.9, .45)), .3); m.add("bone", tube(p, ((-5.0, 26.4, -.2), (0, 26.6, 1.4), (5.0, 26.4, -.2)), (.55, .5, .55), 8), .3)
    for s in (-1, 1): m.add("bone", ell(p, (s * 1.9, 15.2, -.2), (2.0, 1.9, 1.5)), .4)
    d = smax(ell(p, (0, 34.0, .3), (4.1, 4.4, 4.7)), -ell(p, (0, 33.6, .3), (3.45, 3.8, 4.05)), .1); d = smax(d, 33.6 - .9 * st(1.0, -3.0, z) * 3 + .30 * np.maximum(z, 0) - y, .15); m.add("steel", d, .05); m.add("steel", tube(p, ((0, 34.4, 4.9), (0, 32.6, 5.2), (0, 31.4, 5.3)), (.5, .42, .3), 6), .1); m.add("steel", ring(p, (0, 34.2, .3), 4.25, .42, 1.0), .1); m.add("cloth", tube(p, ((0, 38.0, 2.4), (0, 40.6, .4), (0, 40.2, -3.6), (0, 36.6, -6.4), (0, 32.8, -6.6)), (.7, 1.25, 1.4, 1.2, .3), 16), .2)
    th = x / 5.2; hem = 5.0 + 2.6 * np.abs(np.sin(x * .8 + .6)) + 1.0 * np.sin(x * 2.1); t = np.clip((26.4 - y) / 20, 0, 1); zc = -2.6 - 3.4 * t ** 1.3 + .045 * x * x * (1 - .4 * t) + .5 * np.sin(x * 1.5) * t; m.add("cloth", smax(smax(np.abs(z - zc) - .30, np.abs(x) - 4.6 - 1.8 * t, .3), smax(y - 26.8, hem - y, .3), .3) * .75, .2); m.add("cloth", ring(p, (0, 26.9, -.4), 3.5, 1.0, .8), .5)
    m.add("belt", ring(p, (0, 16.8, -.2), 2.5, .6, .8), .2); m.add("cloth", leaf(p, (0, 16.4, 1.6), (.4, 8.4, 2.4), 1.9, .4, (0, 0, 1), tip=1.0), .1); pits(m, p, *PIT, .2); return m
def arm(p, s):
    m = Mix(p); bone_(m, p, (s * 5.6, 25.8, -.2), (s * 7.2, 19.8, -.4), .62); bone_(m, p, (s * 7.2, 19.4, -.2), (s * 7.6, 15.2, 3.6), .52); m.add("bone", ell(p, (s * 7.6, 14.6, 4.6), (.95, .9, 1.1)), .3)
    if s > 0: m.add("steel", smax(ell(p, (6.2, 26.0, -.2), (2.9, 2.5, 2.8)), 24.6 - p[:, 1], .3), .1); m.add("steel", ring(p, (6.4, 24.6, -.2), 2.6, .4), .1); m.add("steel", cone(p, (7.0, 27.8, -.2), (8.6, 30.0, -.2), .8, .08), .3)
    if s > 0:
        q = p - V(7.6, 14.6, 5.0); u = V(0, -.42, .907); v = V(0, .907, .42); L, W = q @ u, q @ v; wd = 1.05 * np.clip((17.4 - L) / 3.0, 0, 1) ** .8; notch = .35 * (np.abs(np.sin(L * 1.4)) > .985); m.add("blade", np.maximum(np.maximum(np.abs(W) - wd + notch, np.abs(q[:, 0]) - .30 * (1 - .55 * np.abs(W))), np.maximum(1.6 - L, L - 17.4)) * .8 - .05); m.add("brass", tube(p, (tuple(V(7.6, 14.6, 5.0) + u * 1.5 - v * 2.5), tuple(V(7.6, 14.6, 5.0) + u * 1.5 + v * 2.5)), (.5, .5), 3), .1); m.add("belt", tube(p, (tuple(V(7.6, 14.6, 5.0) - u * 2.4), tuple(V(7.6, 14.6, 5.0) + u * 1.4)), (.42, .42), 3), .1); m.add("brass", ell(p, tuple(V(7.6, 14.6, 5.0) - u * 2.8), (.75, .75, .75)), .1)
        for k in (-.6, .1, .8): m.add("bone", tube(p, [tuple(V(7.6 + dx, 14.6, 5.0) + u * k + v * dv) for dx, dv in ((.7, .2), (.2, .8), (-.7, .3))], (.32, .32, .25), 6), .1)
    else:
        for k in (-.6, 0, .6): m.add("bone", tube(p, ((-7.6 + k, 14.2, 5.2), (-7.6 + k * 1.4, 12.8, 6.4), (-7.6 + k * 1.2, 11.4, 6.0)), (.36, .30, .16), 7), .15)
        m.add("belt", ring(p, (-7.5, 16.6, 2.2), .8, .5), .15)
    return m
def leg(p, s): m = Mix(p); bone_(m, p, (s * 2.4, 14.2, -.2), (s * 2.8, 8.0, .8), .72); bone_(m, p, (s * 2.8, 7.4, .8), (s * 2.8, 1.8, -.2), .60); m.add("steel", ell(p, (s * 2.8, 7.8, 1.6), (1.3, 1.5, 1.0)), .1); m.add("bone", ell(p, (s * 2.9, .9, 1.0), (1.1, .8, 2.1)), .4); [m.add("bone", ell(p, (s * 2.9 + q, .55, 3.0), (.42, .48, .9)), .15) for q in (-.7, 0, .7)]; m.d = smax(m.d, .06 - p[:, 1], .15); return m
PARTS = {"Body": (body, (-7.6, 4, -9), (7.6, 42.4, 6.6), (0, 0, 0), .62)}
side(PARTS, "Arm", arm, (3.0, 5.6, -3.4), (9.6, 30.6, 22.4), (5.4, 25.8, -.2), .13); side(PARTS, "Leg", leg, (.8, 0, -1.8), (4.8, 15.8, 4.4), (2.4, 14.4, -.2), .06)
def paint(nm, b):
    x, y, z = b.p.T; pelt(b, "e2d3b4", "a28a78", "fbf2dc", (12, 6, 12), .6); b.g[:] = .3; shade(b, 1.0); b.over(rgb("8a7264"), .5 * b.on("bone") * st(.95, .5, b.ao)); w = b.on("steel"); area(b, w, "7c8088", dark="454a5a", stroke=.5, g=.8); b.over(rgb("a4603a"), .75 * w * st(.52, .68, noise(b.p / 20, 10, 9))); b.over(rgb("dfe4ea"), .6 * w * st(.10, .3, b.cv)); w = b.on("cloth"); area(b, w, "a83a44", dark="5e2036", stroke=.7, g=.2); b.over(rgb("d8686a"), .45 * w * st(.10, .3, b.cv)); w = b.on("blade"); area(b, w, "a8b0bc", dark="6c7488", stroke=.5, g=.95); b.over(rgb("a4603a"), .5 * w * st(.6, .72, noise(b.p / 20, 12, 5))); area(b, b.on("brass"), "c8963e", dark="7a5228", g=.8); area(b, b.on("belt"), "5e4034", dark="33242a", g=.3)
    if nm == "Body": glowpits(b, *PIT, "ffb040", "fff2c0", "22161e", .62, .8); b.over(rgb("22161e"), 1 - st(1.0, 1.15, np.linalg.norm((b.p - V(0, 30.9, 4.8)) / V(.5, .75, .8), axis=1))); k = (np.abs(y - 29.7) < .75) * (z > 2.2) * b.on("bone"); b.over(rgb("5a4640"), .85 * k * st(.55, .85, np.abs(np.sin(x * 4.4 + 1.57)) * -1 + 1)); b.over(rgb("2a1c22"), (1 - st(.12, .22, np.abs(y - 29.7 - .03 * x * x))) * (z > 2.4) * b.on("bone"))
