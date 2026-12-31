"""Гоблин-лучник взрослый: лесной разбойник. Плащ из листьев, капюшон, длинный лук, колчан"""
from gobkit import *
BACK, SHUT = False, ""
STEP, TRIS, SCALE = .19, 21000, .0275
def body(p):
    m = Mix(p); g_head(m, p); g_torso(m, p); hood(m, p, (0, 30.4, 3.4), (4.9, 5.3, 5.0), (0, 29.0, 9.2), (4.4, 5.0, 5.6), (.4, 37.4, -4.4), nm="trim", k=.5)
    for s in (-1, 1): m.add("ear", leaf(p, (s * 4.2, 29.9, 4.0), (s * 14.4, 33.0, .4), 2.5, .8, (s * .15, .1, 1), bend=-.7, groove=.7, tip=.55), .2)
    for k, (y0, R, L) in enumerate(((25.8, 3.9, 5.4), (22.8, 4.9, 5.8), (19.4, 5.2, 6.4))):       # плащ из листьев
        for a in np.radians(np.arange(-165 + 12 * (k % 2), 196, 30)):
            if abs(((a + np.pi) % (2 * np.pi)) - np.pi) < 1.35: continue
            s, c = np.sin(a), np.cos(a); m.add("leafy", leaf(p, (s * R, y0, -.6 + c * R * .8), (s * (R + 2.4), y0 - L, -1.2 + c * (R + 2.4) * .85), 1.8, .38, (s, .35, c), bend=.5, tip=.7), .15)
    quiver(m, p, (3.4, 13.6, -5.8), (-4.2, 26.4, -5.6), 1.5, 1.3); m.add("belt", tube(p, ((-3.6, 25.4, 1.6), (0, 21.0, 4.0), (3.6, 16.6, 2.6)), (.55, .55, .55), 9), .1); return m
PARTS = g_parts(body, lambda m, p, c: bow(m, p, c, 14.5, 5.4, .72), None, (-14.8, 9, -9.4), (14.8, 38.4, 13.8), al=(2.6, -1, -5), ah=(12, 29.6, 10))
def paint(nm, b): g_paint(nm, b, "7d5a3e", "453026", "8c4630"); x, y, z = b.p.T; w = b.on("leafy"); area(b, w, "6d9440", dark="3c5e34", stroke=.8, g=.4); b.over(rgb("b9cc62"), .6 * w * st(.08, .3, b.cv)); b.over(rgb("a8763a"), .5 * w * st(.55, .7, noise(b.p / 20, 4, 4) * .3 + .5)); area(b, b.on("string"), "f0e6d0"); area(b, b.on("feather"), "d8604a", dark="8a3438")
