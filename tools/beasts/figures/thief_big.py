"""Воришка взрослый: ночной вор. Капюшон, повязка на лице, рваный плащ, два кинжала, сумки на поясе"""
from gobkit import *
BACK, SHUT = False, ""
STEP, TRIS, SCALE = .19, 21000, .0275
def blade(sg):
    def f(m, p, c):
        u = V(0, .16, .987); v = V(0, .987, -.16); m.add("belt", tube(p, (tuple(c - u * 1.8), tuple(c + u * 1.5)), (.42, .42), 2), .05); m.add("brass", tube(p, (tuple(c + u * 1.6 - v * 1.5), tuple(c + u * 1.6 + v * 1.5)), (.42, .42), 2), .1); m.add("brass", ell(p, tuple(c - u * 2.1), (.65, .65, .65)), .1); q = p - c; L = q @ u; W = q @ v - .035 * np.maximum(L - 2, 0) ** 2; m.add("steel", np.maximum(np.maximum(np.abs(W) - .95 * np.clip((11.6 - L) / 6.5, 0, 1) ** .8, np.abs(q[:, 0]) - .26 * (1 - .5 * np.abs(W))), np.maximum(1.6 - L, L - 11.6)) * .75 - .05, .05)
    return f
def body(p):
    m = Mix(p); x, y, z = p.T; g_head(m, p); g_torso(m, p, hem=11.6); hood(m, p, (0, 30.4, 3.2), (4.9, 5.4, 5.0), (0, 29.6, 9.0), (4.2, 4.6, 5.2), (-.6, 36.6, -4.8), k=.5)
    for s in (-1, 1): m.add("ear", leaf(p, (s * 4.2, 29.9, 4.0), (s * 14.4, 33.0, .4), 2.5, .8, (s * .15, .1, 1), bend=-.7, groove=.7, tip=.55), .2)
    m.add("trim", smax(smax(ell(p, (0, 27.0, 7.0), (3.9, 3.6, 5.2)), y - 28.0 - .12 * (z - 6), .3), 4.0 - z, .4), .3); m.add("trim", ring(p, (0, 25.2, 1.6), 3.5, 1.35, .95), .6); m.add("trim", tube(p, ((-1.6, 25.6, -2.0), (-3.6, 23.4, -5.6), (-3.0, 18.6, -7.6)), (1.1, 1.3, .3), 9), .4); m.add("trim", tube(p, ((-1.2, 25.6, -2.0), (-.8, 22.6, -6.0), (.6, 19.6, -8.2)), (1.0, 1.1, .3), 9), .4)
    t = np.clip((25.4 - y) / 19, 0, 1); zc = -3.4 - 3.2 * t ** 1.2 + .055 * x * x * (1 - .35 * t) + .5 * np.sin(x * 1.4) * t; hem = 5.2 + 2.4 * np.abs(np.sin(x * .75 + .4)) + .9 * np.sin(x * 2.2); m.add("cloth", smax(smax(np.abs(z - zc) - .30, np.abs(x) - 4.4 - 2.6 * t, .3), smax(y - 25.6, hem - y, .3), .3) * .75, .3)
    m.add("sack", ell(p, (4.0, 14.2, 1.8), (1.7, 1.8, 1.6)), .2); m.add("sack", smax(ell(p, (4.0, 15.2, 1.8), (1.9, 1.2, 1.8)), 14.9 - y, .2), .1); m.add("sack", ell(p, (-3.8, 14.0, 2.2), (1.4, 1.6, 1.3)), .2); m.add("brass", ell(p, (4.6, 14.8, 3.3), (.45, .45, .4)), .1); return m
PARTS = g_parts(body, blade(-1), blade(1), (-14.8, 4, -10), (14.8, 37.6, 13.8), al=(2.6, 9, -4), ah=(11, 26, 19))
def paint(nm, b): g_paint(nm, b, "4c3e6c", "271f42", "a83e48"); area(b, b.on("sack"), "9a6c44", dark="5c3c2c", stroke=.7, g=.3)
