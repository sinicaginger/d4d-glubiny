"""Нетопырь: пушистый шарик с большими ушами и крыльями"""
from mobkit import *
SCALE = .046
def body(p):
    m = Mix(p); m.add("fur", ell(p, (0, 11.4, 0), (6.9, 6.7, 6.3))); m.add("ruff", ell(p, (0, 7.6, 3.4), (4.4, 2.6, 2.9)), .8)
    for x, y, r in ((-2.8, 7.0, 1.5), (0, 6.4, 1.6), (2.8, 7.0, 1.5)): m.add("ruff", ell(p, (x, y, 5.2), (r, r, r * .9)), .5)
    for s in (-1, 1): m.add("ear", leaf(p, (s * 3.6, 15.4, .4), (s * 8.6, 24.0, -.8), 3.4, 1.15, (0, .1, 1), groove=.7, tip=.75), .5); m.add("fur", ell(p, (s * 4.0, 9.8, 3.6), (2.5, 2.1, 2.4)), 1.8); m.add("foot", ell(p, (s * 2.0, 4.6, .6), (1.2, 1.2, 1.5)), .3)
    fangs(m, p, 1.05, 9.7, 6.1, 1.5, .52); brow(m, p, 2.8, 15.0, 5.3, 1.4, .48, .7); m.add("nose", ell(p, (0, 11.6, 6.4), (.9, .6, .5)), .1); return m
def wing(p, s):
    x, y, z = p.T; X = s * x - 5.2; w = 14.0; t = np.clip(X / w, 0, 1); top = 13.6 + 4.6 * np.sin(np.pi * t ** .8) - 1.0 * t; low = 9.2 - 1.6 * np.sin(np.pi * t) + 2.3 * np.abs(np.sin(np.pi * 3 * t + .001)) ** .8 * -1 + 2.2 + 4.4 * t * t
    d = smax(smax(y - top, low - y, 1.2), np.maximum(-X - .6, X - w), 1.2); m = Mix(p); zz = np.abs(z + .8 + .05 * X * X * .4) - .42; m.add("web", smax(d * .7, zz, .5) * .8); pts = [(s * (5.2 + w * q), 13.4 + 4.6 * np.sin(np.pi * q ** .8) - 1.0 * q, -.8 - .02 * (w * q) ** 2) for q in np.linspace(0, .98, 9)]
    m.add("bone", tube(p, pts, (1.15, 1.0, .8), 9, sm=False), .35); return m
PARTS = {"Body": (body, (-9.8, 3, -7), (9.8, 25, 8.2), (0, 0, 0), .72)}
side(PARTS, "Wing", wing, (4.2, 4, -7), (20.4, 20, 2), (5.6, 13, 0), .14)
def paint(nm, b):
    x, y, z = b.p.T; coat(b, "5f5fa8", "8b8cd6", "45447f", "2a2860", 4, 20, g=.45); fold(b); dye(b, b.on("ruff"), "e9e2fa", "ffffff", "c2b8e6", 5, 11, g=.4); dye(b, b.on("web"), "b276c8", "d79be0", "8a55ae", 7, 18, g=.55); a = np.abs(x) - 5.2; b.over(rgb("8a55ae"), .7 * b.on("web") * st(.93, .99, np.abs(np.cos(np.pi * 3 * a / 14))))
    dye(b, b.on("bone"), "5f5fa8", "7d7dc6", body=True); dye(b, b.on("lid"), "2a2860"); dye(b, b.on("tooth"), "fffaf0", g=.8); dye(b, b.on("foot"), "b276c8"); dye(b, b.on("nose"), "2a2048", g=.9)
    if nm == "Body": dye(b, b.on("ear") * st(.03, -.03, b.cv) * (b.n[:, 2] > .1), "f29ac0"); fr = front(b, "fur", z=3); face(b, fr, 2.9, 12.4, 1.1, 4.6, 10.0, 1.25, "f57fa8", ring=rgb("ffe9a8")); smile(b, 1.7, 9.9, -.3, .15, fr, rgb("241c4a"))
