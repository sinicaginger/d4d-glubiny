"""Фонарыч: старый фонарь на кривом посохе с кованым крюком. Мера — тонкие кубики прежнего фонаря (0,0175 м), стекло и огонёк вешает lamp_look.gd: стекло y 47…64, середина z = 12"""
from toy import *
UNIT, STEP, SCALE, BACK, TRIS, SHUT = 40.0, .36, .0175, True, 15000, ""
Z, TOP = 12.0, 78.0
def staff(y): return V(-np.sin(y * .075) * .9, y, -(np.cos(y * .06) * .7 - .7 + 7 * st(12., 74., y)))
def box(p, c, h, r=.5): q = np.abs(p - V(*c)) - V(*h) + r; return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r
def hook(m, p, nm="iron", r=(1.35, 1.25, .9)):
    t = staff(72.); zc = (t[2] + Z) / 2; R = (Z - t[2]) / 2; a = np.linspace(0, np.pi, 14); m.add(nm, tube(p, [(t[0], 71, t[2]), (t[0], TOP, t[2])] + [(t[0], TOP + np.sin(q) * R, zc - np.cos(q) * R) for q in a[1:]] + [(t[0], TOP - np.sin(q) * 2.2, Z + 2.2 - np.cos(q) * 2.2) for q in np.linspace(.4, 3.6, 7)], r, 60), .5)
    a = np.linspace(0, 6.9, 16); q = np.linspace(3.9, .9, 16); m.add(nm, tube(p, [(t[0], TOP - 1 + np.sin(u + .4) * k, t[2] + 4.9 - np.cos(u + .4) * k) for u, k in zip(a, q)], (.95, .85, 1.0), 40), .4)
def lantern(m, p, wide=1.0, ly=8, roof=6.0):
    for y, h, t, nm in ((44.4, 6.2, .8, "iron"), (45.6, 8.2, .9, "brass"), (46.7, 7.2, .7, "iron"), (64.6, 7.4, .8, "iron")): m.add(nm, box(p, (0, y, Z), (h, t, h), .6), .1)
    for sx in (-1, 1):
        for sz in (-1, 1): m.add("iron", box(p, (sx * 6.7, 55.5, Z + sz * 6.7), (.8, 9.4, .8), .5), .3); m.add("brass", ell(p, (sx * 5.4, 43.0, Z + sz * 5.4), (1.3, 1.2, 1.3)), .2)
    for s in (-1, 1): m.add("iron", box(p, (0, 60.2, Z + s * 6.8), (6.6, .45, .45), .3), .3); m.add("iron", box(p, (s * 6.8, 60.2, Z), (.45, .45, 6.6), .3), .3)
def head(p):
    m = Mix(p); lantern(m, p); q = np.maximum(np.abs(p[:, 0]), np.abs(p[:, 2] - Z)); y = p[:, 1]; t = np.clip((y - 65.4) / 6.4, 0, 1); m.add("roof", smax(smax((q - (9.4 - 6.2 * t ** .7)) * .75, 65.2 - y, .5), y - 71.4, .5), .2); m.add("brass", box(p, (0, 65.6, Z), (9.3, .55, 9.3), .5), .1)
    m.add("iron", box(p, (0, 71.6, Z), (2.4, 1.0, 2.4), .5), .3); m.add("brass", np.hypot(np.hypot(p[:, 0], y - 75.4) - 2.5, p[:, 2] - Z) - .72, .2)
    m.add("candle", tube(p, ((0, 47, Z), (0, 50.4, Z)), (1.9, 1.7), 3), .2); m.add("brass", ell(p, (0, 47.4, Z), (3.2, .7, 3.2)), .2); return m
def body(p):
    m = Mix(p); y = p[:, 1]; P_ = [tuple(staff(v)) for v in np.linspace(3, 72, 14)]; m.add("wood", tube(p, P_, (2.5, 2.2, 2.3, 2.0, 2.1, 1.8), 40))
    for v, a, r in ((24, 1.2, 1.5), (33, 4.2, 1.3), (52, 2.6, 1.4), (60, 5.4, 1.2)): c = staff(v); m.add("wood", ell(p, tuple(c + V(np.cos(a) * 1.6, 0, np.sin(a) * 1.6)), (r, r * 1.3, r)), 1.2)
    c = staff(30); m.add("wood", tube(p, (tuple(c), tuple(c + V(4.0, 3.4, .6)), tuple(c + V(5.2, 6.2, .8))), (1.2, .85, .7), 6), .8); m.add("leaf", leaf(p, tuple(c + V(5.0, 5.8, .8)), tuple(c + V(9.6, 9.8, 1.6)), 2.0, .5, (.3, -.3, 1), bend=.6, tip=.8), .1); m.add("leaf", leaf(p, tuple(c + V(5.0, 5.8, .8)), tuple(c + V(3.6, 11.4, .6)), 1.7, .5, (.3, -.1, 1), bend=.5, tip=.8), .1)
    m.add("iron", cone(p, (0, 1.6, 0), (0, 7.4, 0), 3.0, 2.7), .2)
    for v in (7.4, 40.4, 69.6): c = staff(v); q = p - c; m.add("brass", np.maximum(np.hypot(q[:, 0], q[:, 2]) - 3.1, np.abs(q[:, 1]) - .9) - .2, .1)
    c = staff(72.); m.add("iron", ell(p, tuple(c), (2.6, 2.6, 2.6)), .4); hook(m, p); m.d = smax(m.d, .1 - y, .4); return m
PARTS = {"body": (body, (-7, 0, -12), (12, 90, 17.4), (0, 0, 0), .5), "head": (head, (-10.6, 41, Z - 10.6), (10.6, 79.4, Z + 10.6), (0, 77, Z), .5)}
def metal(b, w, col, hi, lo): dye(b, w, col, g=.75); b.over(rgb(hi), .75 * w * st(.05, .22, b.cv)); b.over(rgb(lo), .7 * w * st(.96, .45, b.ao))
def woody(b, w, col, dark, light):
    x, y, z = b.p.T; g = np.sin(np.arctan2(x, z + 3) * 5 + y * .16 + 2.2 * noise(b.p / 40, 5, 2)); b.c[:] = rgb(col); b.g[:] = .3; b.body[:] = 1; b.over(rgb(dark), .55 * st(.25, .9, g)); b.over(rgb(light), .6 * st(.3, .95, -g)); b.over(rgb(light), .5 * st(.05, .2, b.cv)); b.over(rgb(dark) * .6, .8 * st(.95, .5, b.ao))
def paint(nm, b):
    x, y, z = b.p.T; woody(b, b.on("wood"), "9a6a45", "6b4430", "cc9a68"); metal(b, b.on("iron"), "4b4656", "8d88a4", "221c2c"); metal(b, b.on("brass"), "d9a044", "ffe09a", "8a5528"); metal(b, b.on("roof"), "58708a", "a9c6d6", "2c3850"); w = b.on("roof"); b.over(rgb("2c3850"), .55 * w * (1 - st(.15, .4, np.abs((y - 65.8) % 2.2 - 1.1)))); dye(b, b.on("candle"), "fff0cf", g=.4, lit=.35); dye(b, b.on("leaf"), "7fbf4e", "b4e070", "4f8a3c", 34, 42, g=.55)
    if nm == "head": k = st(12, 2, np.linalg.norm(b.p - V(0, 53, Z), axis=1)) ; b.over(rgb("ffb14a"), .5 * k * (b.ao < .97)); b.lit = np.maximum(b.lit, .18 * k)
