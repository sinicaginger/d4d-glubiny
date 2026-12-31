"""Воришка: гоблинёнок в фиолетовом капюшоне, маска на глазах, мешок за спиной, короткий ножик"""
from gobkit import *
SCALE, TRIS = .039, 13000
def body(p):
    m = Mix(p); y_head(m, p); y_body(m, p); hood(m, p, (0, 18.9, -.4), (8.7, 7.5, 7.7), (0, 17.4, 7.4), (7.0, 5.9, 6.4), (1.0, 28.4, -8.0), k=.7)
    for s in (-1, 1): m.add("ear", leaf(p, (s * 7.4, 18.4, .2), (s * 16.8, 21.4, -2.0), 3.0, 1.0, (s * .1, .1, 1), bend=-.6, groove=.7, tip=.62), .3)
    m.add("trim", ring(p, (0, 12.4, .4), 4.3, 1.3), .3); m.add("trim", tube(p, ((1.6, 12.0, 4.4), (2.8, 9.8, 5.6), (2.4, 7.8, 5.8)), (1.0, 1.1, .8), 6), .3)
    m.add("sack", ell(p, (-1.6, 9.6, -7.4), (4.7, 5.0, 4.4)), .2); m.add("sack", tube(p, ((-1.0, 13.4, -6.8), (-.4, 15.6, -6.2)), (1.6, 2.0), 4), .8); m.add("belt", ring(p, (-.8, 14.2, -6.6), 1.45, .5), .1); return m
def knife(m, p, c): m.add("belt", tube(p, (tuple(c - V(0, 0, 1.6)), tuple(c + V(0, 0, 1.8))), (.6, .6), 2), .05); m.add("brass", ell(p, tuple(c + V(0, 0, 2.1)), (1.2, 1.4, .5)), .1); q = p - c - V(0, 0, 2.2); L = q[:, 2]; m.add("steel", np.maximum(np.maximum(np.abs(q[:, 1] - .10 * L) - 1.0 * np.clip((7.2 - L) / 4, 0, 1) ** .7, np.abs(q[:, 0]) - .34), np.maximum(-L, L - 7.2)) * .8 - .08, .05)
PARTS = y_parts(body, None, knife, hi=(17.4, 29.6, 10), lo=(-17.4, 3.4, -12.4), ah=(10.4, 13.6, 13.4))
def paint(nm, b):
    x, y, z = b.p.T; y_paint(nm, b, "6a4f94", "e2605a"); dye(b, b.on("steel"), "cfdcec", "ffffff", "94a6c6", 4, 9, g=1.0); dye(b, b.on("sack"), "c9a26c", "e6c894", "94704a", 5, 15, g=.25)
    if nm == "Body": w = b.on("sack") * (np.abs(x + 2.8) < 1.7) * (np.abs(y - 9.2) < 1.6) * (z < -8) ; b.over(rgb("a8543e"), .9 * w); k = (1 - st(.86, 1.0, np.maximum(np.abs(y - 18.6 - .02 * x * x) / 2.1, np.abs(x) / 7.4))) * front(b, "skin", z=2.4); q = np.zeros(len(x)); e = np.hypot((np.abs(x) - 3.3) / 1.75, (y - 18.6) / 1.9); b.over(rgb("33284a"), k * st(.92, 1.08, e))
