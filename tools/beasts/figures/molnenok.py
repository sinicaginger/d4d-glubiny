"""Молнёнок: зверёк с рожками-молниями. Мера — клетки прежней фигурки (рост около 31), смотрит на +Z (в игре развернётся)"""
from sculpt import *
UNIT, STEP, SCALE, BACK, TRIS, BUMP, SHUT = 22.0, .20, .035, True, 12000, 3.0, "head"
CO, DK, LI, PK = rgb("8f86dc"), rgb("5f54b4"), rgb("e9e3fb"), rgb("e58fc0")
RUFF = [(a, l, k) for a, l, k in zip(np.radians([0, 26, -26, 50, -50, 76, -76, 104, -104, 14, -14, 38, -38, 64, -64]), (6.6, 6.2, 6.2, 5.6, 5.6, 5.0, 5.0, 4.4, 4.4, 5.0, 5.0, 4.6, 4.6, 4.2, 4.2), [0] * 9 + [1] * 6)]
def body(p):
    m = Mix(p); m.add("fur", ell(p, (0, 8.4, -4.6), (4.3, 4.2, 5.2))); m.add("fur", ell(p, (0, 8.9, .6), (3.9, 4.2, 4.0)), 3.0); m.add("fur", tube(p, ((0, 10, 1.2), (0, 12.6, 2.6)), (3.2, 3.0), 4), 2.0)
    for s in (-1, 1): m.add("fur", ell(p, (s * 2.6, 6.9, -6.4), (2.4, 3.3, 3.0)), 1.2); m.add("fur", ell(p, (s * 2.5, 7.2, 1.0), (1.9, 3.0, 2.2)), 1.2)
    for a, l, k in RUFF:       # пушистая грудка
        o = V(np.sin(a), 0, np.cos(a)); c = V(0, 12.0 - k * 1.0, 2.2) + o * (2.2 + k * .5); m.add("ruff", lock(p, (c, c + o * 1.9 + V(0, -l * .30, 0), c + o * 2.0 + V(0, -l * .68, 0), c + o * 1.2 + V(0, -l, 0)), 1.55 - .15 * k), .45)
    for z, h in ((-1.0, 1.0), (-3.4, 1.1), (-5.8, .9)): m.add("fur", lock(p, ((0, 11.8, z + 1.2), (0, 12.9 * 1.0, z), (0, 13.3, z - 1.8)), .9 * h), .8)       # хохолки вдоль спины
    for s in (-1, 1): m.add("fur", lock(p, ((s * 4.0, 7.6, -6.2), (s * 4.9, 6.2, -7.2), (s * 4.9, 4.9, -8.6)), 1.2), .8); m.add("fur", lock(p, ((s * 4.0, 9.0, -5.4), (s * 4.9, 7.9, -6.6), (s * 5.0, 6.8, -8.2)), 1.1), .8)
    return m
def head(p):
    m = Mix(p); m.add("fur", ell(p, (0, 16.2, 3.8), (6.3, 5.5, 5.4))); m.add("fur", ell(p, (0, 13.7, 7.4), (2.7, 1.9, 2.4)), 1.8)
    for s in (-1, 1):
        m.add("fur", ell(p, (s * 3.7, 13.6, 5.0), (2.7, 2.3, 2.7)), 1.6)
        for c, d in (((s * 5.4, 14.4, 4.0), (s * 7.9, 13.4, 3.4)), ((s * 5.0, 13.2, 4.2), (s * 7.2, 11.6, 3.8)), ((s * 4.4, 12.2, 4.4), (s * 5.6, 10.2, 4.4))): c, d = V(*c), V(*d); m.add("fur", lock(p, (c, (c + d) / 2 + V(0, .3, 0), d), 1.25), .7)
        # ухо: лист с углублением
        a, b = V(s * 4.6, 18.6, 2.2), V(s * 12.6, 20.6, .6); ax = (b - a) / np.linalg.norm(b - a); q = p - a; t = q @ ax / np.linalg.norm(b - a); f = V(0, .25, 1.0); f = f - ax * (f @ ax); f /= np.linalg.norm(f); u = np.cross(ax, f); v = q @ u + .9 * np.sin(np.clip(t, 0, 1) * 3.0); h = q @ f; W = 2.75 * np.sin(np.pi * np.clip(t, 0.02, 1) ** .78) ** .75 + .05; e = np.sqrt((v / W) ** 2 + (h / 1.25) ** 2 + .0001); d = np.maximum((e - 1) * np.minimum(W, 1.25), np.maximum(-t - .08, t - 1) * 8.0) * .75
        cup = (np.sqrt((v / (W * .72)) ** 2 + ((h - 1.0) / 1.25) ** 2) - 1) * .9; d = smax(d, -np.maximum(cup, np.maximum(.08 - t, t - .90) * 8), .3); m.add("ear", d, .5)
        for tt, vv, l in ((.16, -.9, 2.6), (.14, .1, 3.0), (.18, 1.0, 2.4)): c = a + ax * tt * 8.2 + u * vv + f * .1; m.add("earfluff", lock(p, (c, c + ax * l * .5 + f * .8, c + ax * l + f * .5), .62), .25)
        # рожки: прозрачная молния
        for pts, rr in ((((s * 2.3, 20.4, 2.6), (s * 3.5, 24.2, 2.2), (s * 2.3, 26.2, 2.0), (s * 5.9, 32.0, 1.0)), (1.15, .95, .80, .05)), (((s * 3.4, 23.8, 2.2), (s * 6.2, 25.3, 2.2), (s * 8.2, 29.0, 2.0)), (.80, .66, .05)), (((s * 3.0, 26.9, 1.9), (s * 1.6, 28.4, 1.8), (s * 1.5, 30.4, 1.8)), (.55, .42, .04))): m.add("horn", tube(p, pts, rr, len(pts), sm=False))
        for i in range(5): g = i * 1.257; o = V(np.cos(g), 0, np.sin(g)); c = V(s * 2.3, 20.7, 2.6) + o * .9; m.add("fur", lock(p, (c, c + o * .9 + V(0, .7, 0), c + o * 1.3 + V(0, 1.6, 0)), .75), .4)
    # чёлка
    for pts, w in ((((-.4, 21.3, 4.2), (-.9, 21.6, 7.2), (-1.8, 19.8, 9.2), (-2.0, 18.2, 9.4)), 1.35), (((.5, 21.4, 4.2), (.9, 22.0, 7.0), (1.0, 20.2, 9.4), (.5, 18.0, 9.7)), 1.5), (((.6, 21.3, 3.6), (2.4, 21.6, 6.4), (3.3, 20.2, 8.2), (3.6, 18.9, 8.2)), 1.1), (((0, 21.2, 3.4), (.2, 23.2, 3.4), (1.2, 24.2, 2.2)), .9)): m.add("bang", lock(p, pts, w, 12), .35)
    m.add("nose", ell(p, (0, 14.25, 9.75), (.78, .52, .5)), .1); return m
def tail(p):
    m = Mix(p); m.add("fur", tube(p, ((0, 9.6, -8.2), (0, 11.2, -10.4), (0, 13.2, -11.4)), (1.4, 2.5, 2.6), 6))
    for i in range(9): g = i * .698; o = V(np.cos(g), 0, np.sin(g)); c = V(0, 13.0, -11.3) + o * 1.5; m.add("tip", lock(p, (c, c + o * 1.2 + V(0, 1.6, 0), c + o * .9 + V(0, 3.6, 0)), 1.35), .5)
    m.add("horn", tube(p, ((0, 14, -11.4), (0, 17.0, -13.0), (0, 17.8, -11.2), (0, 23.0, -13.6)), (1.05, .9, .75, .05), 4, sm=False)); return m
def leg(s, z):
    def f(p):
        m = Mix(p); b = z < 0; m.add("fur", tube(p, ((s * 2.7, 6.2, z), (s * 2.8, 4.0, z - (.7 if b else 0)), (s * 2.8, 1.7, z + (.1 if b else 0))), (2.0, 1.45, 1.25), 7))
        for i in range(7): g = i * .898; o = V(np.cos(g), 0, np.sin(g)); c = V(s * 2.8, 3.3, z - (.4 if b else 0)) + o * .9; m.add("cuff", lock(p, (c, c + o * .75 + V(0, -.9, 0), c + o * .8 + V(0, -2.1, 0)), .85), .35)
        for q in (-.62, .62): m.add("hoof", ell(p, (s * 2.8 + q, .85, z + .45), (.88, 1.05, 1.5)), .12)
        m.d = np.maximum(m.d, -p[:, 1]); return m
    return f
PARTS = {"body": (body, (-6.2, 2.5, -11), (6.2, 14.6, 8.4), (0, 0, 0), .27), "head": (head, (-13.6, 9.4, -2.6), (13.6, 33, 11.2), (0, 11, 2), .47), "tail": (tail, (-4.6, 7.4, -15), (4.6, 24, -6.6), (0, 9, -8), .10)}
def pair(s):         # передняя и задняя с одной стороны качаются вместе, как и прежде
    a, b = leg(s, 2.0), leg(s, -6.6)
    def f(p):
        q, w = a(p), b(p); k = w.d < q.d; q.id = np.where(k, w.id, q.id); q.d = np.minimum(q.d, w.d); return q
    return f
for nm, s in (("leg_l", 1), ("leg_r", -1)): PARTS[nm] = (pair(s), (s * 2.8 - 3.2, 0, -9.8), (s * 2.8 + 3.2, 7.6, 5.2), (s * 3, 4, -2), .08)
def paint(nm, b):
    x, y, z = b.p.T; n = b.n; P = b.p / 20; n1 = noise(P, (30, 7, 12), 1); n2 = noise(P, (46, 14, 18), 2); n3 = noise(P, 6, 3); hd = nm == "head"
    b.c[:] = CO; up = st(-.2, .9, n[:, 1])
    if nm == "body":
        b.over(DK, .75 * st(1.6, .3, np.abs(x)) * st(.3, .9, n[:, 1])); b.over(LI, .95 * st(7.4, 5.2, y + .5 * n3) * st(.4, -.4, n[:, 1])); b.over(rgb("a9a0ee"), .5 * st(.2, .9, np.abs(n[:, 0])))
        for sx, zz, yy, r in ((2.4, -3.0, 11.6, .75), (3.6, -5.2, 10.2, .85), (2.2, -6.6, 11.6, .62), (4.0, -2.2, 9.4, .60), (3.4, -8.0, 9.6, .60), (1.4, -4.8, 12.4, .5)):
            for s in (-1, 1): d = np.linalg.norm(b.p - V(sx * s, yy, zz), axis=1) + .12 * n2; b.over(rgb("dcd6ff"), .95 * st(r + .55, r + .30, d))
    if hd:
        b.over(DK, .55 * st(2.4, .4, np.abs(x)) * st(17.5, 20.5, y) * (z < 6)); b.over(LI, .95 * st(1.25, .85, np.sqrt((x / 4.4) ** 2 + ((y - 13.0) / 2.9) ** 2) + .05 * n3) * (z > 4)); b.over(LI, .9 * st(14.2, 12.6, y)); b.over(rgb("aca4f2"), .55 * st(1.1, .7, np.hypot((np.abs(x) - 3.2) / 2.6, (y - 19.4) / 1.6)) * (z > 3))
    if nm.startswith("leg"): b.over(DK, .85 * st(4.6, 1.8, y))
    # пряди шерсти: тёмные и светлые мазки
    b.over(DK, .42 * st(.4, 1.5, n1)); b.over(rgb("c3bcfb"), .50 * st(.5, 1.5, -n1)); b.over(rgb("4a3f9c"), .40 * st(1.0, 1.8, n2)); b.over(rgb("efeaff"), .45 * st(1.1, 1.9, -n2)); b.h += -.05 * n2
    for k_, base, lo, hi in (("ruff", "f6f2ff", "b9ade6", "ffffff"), ("earfluff", "fff1fb", "d9a9d6", "ffffff"), ("cuff", "cfc8fb", "8076cf", "f1eeff"), ("bang", "a79ef0", "5b50b2", "e4dfff"), ("tip", "e6e0ff", "9a90e4", "ffffff")):
        w = b.on(k_)
        if w.any(): c = np.ones_like(b.c) * rgb(base); c = mix(c, rgb(lo), .8 * st(.15, -.55, b.cv * 4 + .25 * n1)); c = mix(c, rgb(lo), .45 * st(.6, 1.5, n2)); c = mix(c, rgb(hi), .8 * st(.25, .9, b.cv * 3 + .2 * n2)); b.c[w] = c[w]
    w = b.on("ear")
    if w.any(): inn = st(.15, .75, n @ (V(0, .2, 1) / 1.02)) * st(-.02, -.12, b.cv - .06); b.c[w] = mix(b.c, mix(np.ones_like(b.c) * PK, rgb("b9558f"), st(.3, 1.4, n1) * .5), .95 * inn)[w]; b.c[w] = mix(b.c, rgb("efeaff"), .7 * st(.14, .34, b.cv))[w]
    w = b.on("hoof"); hc = mix(np.ones_like(b.c) * rgb("473c86"), rgb("8d83d6"), st(.5, 1.9, y)); hc = mix(hc, rgb("d9d3ff"), .7 * st(.12, .3, b.cv)); b.c[w] = hc[w]; b.g[w] = .5
    w = b.on("horn")
    if w.any():
        q = st(20.5, 29, y) if hd else st(14.5, 21, y); fc = noise(P, (9, 3, 9), 4); c = mix(np.ones_like(b.c) * rgb("3a78dc"), rgb("66e4ff"), st(.05, .6, q)); c = mix(c, rgb("d8fdff"), st(.55, 1.1, q)); c = mix(c, rgb("ffffff"), .8 * st(.16, .40, b.cv)); c = mix(c, rgb("5a63e6"), .55 * st(.5, 1.1, fc)); b.c[w] = c[w]; b.lit[w] = (.12 + .38 * q)[w]; b.g[w] = .9
    b.over(DK * .85, .75 * st(-.04, -.22, b.cv) * ~b.on("horn", "ruff", "tip", "earfluff"))
    dark = ~b.on("horn"); b.mul(rgb("6a4fae"), .75 * st(.95, .35, b.ao) * dark); hk = np.sin((x * .7 + z * .5 + y) * 6.2 + n3 * 1.3); b.mul(rgb("6a55b8"), .32 * st(.25, .8, hk) * st(.80, .5, b.ao) * dark)
    b.body = 1.0 * b.on("fur", "bang", "cuff", "ear", "hoof")
    if hd:
        fr = (n[:, 2] > .02) * (z > 3.5) * b.on("fur"); sh = getattr(b, 'shut', False)
        for s in (-1, 1): blush(b, s * 4.55, 13.75, 1.15, fr, rgb("ff86b4"), .75); eye(b, s * 3.35, 16.15, 1.42, 1.95, rgb("1d1748"), rgb("4a49c8"), rgb("7df0ff"), fr, rgb("191238"), side=s, lash=.13, shut=sh)
        w = b.on("nose"); b.c[w] = mix(np.ones_like(b.c) * rgb("3a2a5c"), rgb("a48ad0"), st(.35, .8, n[:, 1]))[w]; b.g[w] = .8
        pw = 2.0 / b.ppm; f2 = (z > 7.5) * b.on("fur"); b.over(rgb("4a356e"), (1 - st(.07, .07 + pw, np.abs(y - (12.95 + .32 * np.cos(np.abs(x) * 2.6 - 3.14 + 0)) ))) * (np.abs(x) < 1.35) * f2); b.over(rgb("4a356e"), (1 - st(.06, .06 + pw, np.abs(x))) * (y < 13.9) * (y > 13.2) * f2)
        k = np.zeros(len(x))
        for s in (-1, 1): k = np.maximum(k, st(1.3, 1.05, np.hypot((x - s * 3.35) / 1.5, (y - 16.15) / 2.05)) * fr)
        b.body *= (1 - k) * (1 - .8 * st(1.2, .9, np.sqrt((x / 4.4) ** 2 + ((y - 13.0) / 2.9) ** 2)))
