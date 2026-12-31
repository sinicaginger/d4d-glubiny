"""Гоблин-лучник: лопоухий мальчишка в зелёной шапке с пером, лук в руке, колчан за спиной"""
from gobkit import *
SCALE, TRIS = .038, 13000
def body(p):
    m = Mix(p); y_head(m, p); y_body(m, p); h = smax(ell(p, (0, 20.4, .2), (8.3, 5.9, 7.2)), 21.2 + .10 * p[:, 2] - p[:, 1], .5); h = smin(h, tube(p, ((0, 24.4, -1.4), (0, 27.0, -5.0), (0, 26.4, -9.2)), (4.2, 2.4, .5), 8), 1.8); m.add("cloth", h, .1); m.add("trim", np.hypot(np.linalg.norm((p[:, [0, 2]] - V(0, .2)) / V(8.3, 7.2), axis=1) * 7.7 - 7.7, p[:, 1] - 21.5 - .10 * p[:, 2]) - .85, .2)
    m.add("feather", leaf(p, (6.6, 21.8, 2.0), (9.8, 30.2, -2.4), 1.7, .45, (1, .2, .6), bend=.7, tip=.8), .1); quiver(m, p, (2.6, 5.4, -5.2), (-3.4, 13.6, -5.6), 1.7, 1.1); m.d = np.maximum(m.d, 0 * m.d - 9); return m
PARTS = y_parts(body, lambda m, p, c: bow(m, p, c, 8.0, 3.6, .62), None, hi=(17, 31, 10), lo=(-17, 3.4, -11), ah=(10.4, 15.4, 9), al=(3, -.8, -2.6))
def paint(nm, b): y_paint(nm, b, "4f8f58", "e0b04c"); dye(b, b.on("wood"), "a8683e", "cf9058", "7a4830", 2, 12, g=.5); dye(b, b.on("string"), "f4ead6"); dye(b, b.on("wrap"), "e8d4a8"); dye(b, b.on("feather"), "f06a56", "ff9a80", "c04440", 20, 30, g=.5)
