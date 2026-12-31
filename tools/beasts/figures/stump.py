"""Пенёк: кора пластами, срез с кольцами, мох, росток, ножки-корни. Рост 1 (без ростка .84), смотрит на +Z"""
from sculpt import *
UNIT, STEP, SCALE, BACK, TRIS, BUMP = 1.0, .0085, 1.0, False, 11000, 4.0
def ridge(th, y):
    q = np.stack([np.sin(th) * 1.6, y * 1.5, np.cos(th) * 1.6], -1); a = th * 13 / 1.0 + 1.3 * noise(q, 1.6, 1) + .5 * noise(q, 4, 2); f = np.abs(np.sin(a * .5)) ; c = np.sin(y * 21 + 2.2 * np.sin(np.floor(a / np.pi / 2 * 1.0) * 2.4) + noise(q, 3, 3)); return f, c
def rad(th, y): return .365 + .05 * st(.45, .05, y) + .018 * np.sin(th * 3 + .6) + .012 * np.sin(th * 5 + 2) + .015 * st(.6, .85, y)
def trunk(p):
    m = Mix(p); th = np.arctan2(p[:, 0], p[:, 2]); y = p[:, 1]; r = np.hypot(p[:, 0], p[:, 2] * 1.03); f, c = ridge(th, y); face = np.exp(-(th / .85) ** 2) * st(.22, .32, y) * st(.70, .60, y)
    R = rad(th, y) + (.036 * (st(.0, .55, f) - .55) - .010 * st(.80, .97, c)) * (1 - .78 * face)
    top = .795 + .030 * noise(np.stack([np.sin(th), 0 * th, np.cos(th)], -1), 3.2, 4) * st(.26, .34, r); d = smax(smax(r - R, y - top - .02, .03), .115 + .02 * np.cos(th * 5) - y, .06) * .85
    inn = np.maximum(r - (rad(th, y) - .048), .775 + .015 * np.cos(r * 9) - y); d = smax(d, -np.maximum(inn, -1), .015); m.add("bark", d)
    m.add("wood", smax(r - (rad(th, y) - .035), np.abs(y - .745) - .042 - .012 * np.cos(r * 9), .02) * .9)
    for s in (-1, 1):
        m.add("bark", tube(p, ((s * .325, .355, .235), (s * .27, .350, .285)), (.05, .050), 4), .10)      # щёчки
        m.add("lid", tube(p, ((s * .100, .612, .365), (s * .165, .632, .362), (s * .235, .610, .330)), (.013, .022, .012), 8), .03)     # брови из коры
    m.add("cut", tube(p, ((-.30, .50, -.14), (-.43, .56, -.17)), (.062, .055), 3), .03)                    # сучок
    # корни у земли
    for a in np.radians([22, -24, 95, -92, 150, -148]): m.add("bark", tube(p, ((np.sin(a) * .30, .26, np.cos(a) * .30), (np.sin(a) * .40, .155, np.cos(a) * .39), (np.sin(a) * .46, .125, np.cos(a) * .45)), (.075, .055, .022), 7), .06)
    # мох
    rs = np.random.RandomState(3)
    for a, yy, k in [(.55 + .16 * i, .80 + .012 * np.sin(i * 2), 1 - abs(i - 5) / 7) for i in range(11)] + [(1.05, .72, .8), (1.3, .69, .9), (1.55, .71, .7), (1.2, .62, .55), (-2.6, .80, .7), (-2.45, .79, .8), (-2.3, .80, .5), (-2.42, .72, .5)]:
        rr = .355 + rs.uniform(-.015, .015); m.add("moss", ell(p, (np.sin(a) * rr, yy, np.cos(a) * rr), (.066 * k + .02, .046 * k + .014, .066 * k + .02)), .022)
    # грибочки
    for a, yy, rr, h in ((-1.02, .60, .066, .345), (-.80, .545, .044, .350)):
        c = V(np.sin(a) * h, yy, np.cos(a) * h); o = V(np.sin(a), 0, np.cos(a)); m.add("stem", tube(p, (c - o * .03, c + o * .05 + V(0, .01, 0), c + o * .062 + V(0, .05, 0)), (rr * .42, rr * .34, rr * .30), 6), .008); cc = c + o * .062 + V(0, .048, 0); m.add("cap", smax(ell(p, cc, (rr, rr * .85, rr)), cc[1] - .004 - p[:, 1], .012))
    # росток
    m.add("sprout", tube(p, ((.03, .76, .02), (.02, .86, .02), (.035, .955, .015)), (.026, .017, .015), 7), .02)
    leaf(m, p, V(.035, .95, .015), V(.86, .34, .10), .235, .078, "leafa"); leaf(m, p, V(.032, .945, .015), V(-.80, .52, .18), .185, .062, "leafb"); return m
LF = {}
def leaf(m, p, o, d, L, w, nm):
    d = d / np.linalg.norm(d); s = np.cross(d, V(0, 1, 0)); s /= np.linalg.norm(s); u = np.cross(s, d); q = p - o; t = q @ d / L; tc = np.clip(t, 0, 1); bend = -.24 * L * tc ** 2 + .05 * L * np.sin(tc * 3.1); v = q @ s; h = q @ u - bend + .0; W = w * np.sin(np.pi * tc ** .72) ** .8 * (1 - .15 * tc) + .002; h = h - .22 * np.abs(v) - .0; e = np.maximum(np.abs(v) - W, np.maximum(-t, t - 1) * L); LF[nm] = (o, d, s, L, w)
    m.add(nm, smax(e, np.abs(h) - .0085, .010) * .85)
def leg(sx, sz):
    a = np.arctan2(sx * .2, sz * .19); ct = V(sx * .205, 0, sz * .19)
    def f(p):
        m = Mix(p); th = np.arctan2(p[:, 0] - ct[0], p[:, 2] - ct[2]); m.add("bark", tube(p, ((ct[0] * .95, .20, ct[2] * .95), (ct[0] * 1.02, .10, ct[2] * 1.02), (ct[0] * 1.08, .055, ct[2] * 1.10)), (.088, .083, .085), 6))
        for t in (-.62, 0, .62):
            g = a * .55 + t + (0 if sz > 0 else np.pi * .0); o = V(np.sin(g), 0, np.cos(g)) if sz > 0 else V(np.sin(a + t), 0, np.cos(a + t)); m.add("bark", tube(p, (ct * 1.06 + V(0, .055, 0), ct * 1.06 + o * .075 + V(0, .040, 0), ct * 1.06 + o * .118 + V(0, .020, 0)), (.052, .038, .017), 5), .03)
        m.d = np.maximum(m.d + .006 * np.cos(th * 9) * st(.03, .09, p[:, 1]), -p[:, 1]); return m
    return f
def arm(s):
    def f(p):
        m = Mix(p); m.add("bark", tube(p, ((s * .37, .425, .06), (s * .45, .40, .09), (s * .515, .325, .14), (s * .555, .275, .19)), (.062, .050, .040, .034), 9))
        for q in ((.60, .235, .20), (.59, .255, .245), (.555, .215, .225)): m.add("bark", tube(p, ((s * .55, .28, .185), (s * q[0], q[1], q[2])), (.028, .012), 3), .015)
        m.add("bark", tube(p, ((s * .47, .385, .10), (s * .50, .435, .10), (s * .525, .455, .11)), (.022, .014, .010), 4), .015); leaf(m, p, V(s * .52, .45, .11), V(s * .75, .55, .25), .085, .030, "leafa" if s > 0 else "leafb"); return m
    return f
PARTS = {"Body": (trunk, (-.56, .08, -.56), (.56, 1.12, .56), (0, 0, 0), .72)}
for i, (sx, sz) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1))): PARTS[f"Leg{i}"] = (leg(sx, sz), (sx * .205 - .24, 0, sz * .19 - .24), (sx * .205 + .24, .30, sz * .19 + .24), (sx * .2, .17, sz * .19), .045)
for i, s in enumerate((1, -1)): PARTS[f"Arm{i + 4}"] = (arm(s), (min(s * .28, s * .68), .18, -.05), (max(s * .28, s * .68), .56, .32), (s * .39, .42, .07), .05)
BK, BKD, BKL = rgb("a8714a"), rgb("4e2b2a"), rgb("dfae78")
def paint(nm, b):
    x, y, z = b.p.T; th = np.arctan2(x, z); body = nm == "Body"; fr = (b.n[:, 2] > .1) * (z > .1) * body; o = b.on("bark", "lid", "cut"); f, c = ridge(th, y); n1 = noise(b.p, (26, 5, 26), 1); n2 = noise(b.p, (60, 9, 60), 2); n3 = noise(b.p, 7, 3); n4 = noise(b.p, 40, 4)
    b.c[:] = BK; b.over(rgb("8a5640"), .55 * st(.2, 1.3, n3)); b.over(rgb("c48a5a"), .45 * st(.2, 1.3, -n3)); b.over(BKL, .55 * st(.35, 1.4, n1)); b.over(rgb("7d4a38"), .55 * st(.5, 1.5, -n1)); b.over(BKD, .55 * st(1.0, 1.7, n2)); b.over(rgb("f0c994"), .35 * st(1.2, 1.9, -n2))
    if body: face = np.exp(-(th / .8) ** 2) * st(.24, .34, y) * st(.70, .60, y) * (z > 0); b.over(BKD, st(.34, .06, f) * .85 * (1 - .75 * face)); b.over(BKL, st(.75, .98, f) * .35 * (1 - .5 * face)); b.over(BKD, st(.86, .98, c) * .45 * (1 - face)); b.over(rgb("c99266"), .35 * face)
    b.over(rgb("6d8a45"), .55 * st(.30, .02, y + .05 * n3) * st(-.2, .8, n4 + n3)); b.over(BKD, .85 * st(-.03, -.20, b.cv)); b.over(rgb("f3d09a"), .75 * st(.12, .34, b.cv) * st(-.9, .6, n1))
    w = b.on("wood")
    if w.any():
        r = np.hypot(x - .02, z + .01) + .010 * noise(b.p, 6, 2) + .003 * noise(b.p, 22, 3); wc = np.ones_like(b.c) * rgb("f3cf96"); wc = mix(wc, rgb("d79a5f"), st(-.1, .9, np.sin(r * 118)) * .65); wc = mix(wc, rgb("b8733f"), st(.55, 1.0, np.sin(r * 118 + .3)) * .6); wc = mix(wc, rgb("c98a50"), st(.10, .0, r) * .7); wc = mix(wc, rgb("fff0c8"), .5 * st(.27, .31, r)); wc = mix(wc, rgb("fff0c8"), .28 * st(.4, 1.4, noise(np.c_[th * 14, r * 6, 0 * r], 1, 5)))
        for a, l in ((.4, .27), (2.0, .20), (3.3, .29), (4.6, .16), (5.5, .24)): k = np.abs(np.angle(np.exp(1j * (th - a - .15 * np.sin(r * 30))))) * r; wc = mix(wc, rgb("6b3a26"), (1 - st(.002, .007, k + .010 * st(l * .5, l, r))) * (r < l) * (r > .02) * .85)
        b.c[w] = wc[w]
    w = b.on("cut")
    if w.any(): q = b.p - V(-.43, .56, -.17); e = b.n @ (V(-.13, .06, -.03) / np.linalg.norm(V(-.13, .06, -.03))); r = np.linalg.norm(q - np.outer(q @ V(-.89, .41, -.2), V(-.89, .41, -.2)), axis=1); k = w * st(.62, .8, e); b.over(rgb("f0c78c"), k); b.over(rgb("b8733f"), k * st(.3, .9, np.sin(r * 260)) * .7)
    for nm_, big in (("leafa", 1), ("leafb", 1)):
        w = b.on(nm_)
        if w.any() and nm_ in LF:
            o_, d, s, L, W = LF[nm_] if body else (V(np.sign(x.mean()) * .52, .45, .11), *[q for q in (V(np.sign(x.mean()) * .75, .55, .25) / np.linalg.norm(V(.75, .55, .25)),)], None, .085, .03)
            if s is None: s = np.cross(d, V(0, 1, 0)); s /= np.linalg.norm(s)
            q = b.p - o_; t = q @ d / L; v = np.abs(q @ s) / W; lc = mix(np.ones_like(b.c) * rgb("5fa83a"), rgb("b7dc58"), st(.1, 1.0, t)); lc = mix(lc, rgb("3b7f3f"), .55 * st(.35, .0, t)); lc = mix(lc, rgb("d8ef8c"), .6 * st(.72, .95, v)); vn = np.abs(((t * 1.0 - v * .22) * 7) % 1 - .5); lc = mix(lc, rgb("3f8a3c"), .45 * st(.18, .05, vn) * (v < .85)); lc = mix(lc, rgb("e6f7a4"), .9 * (1 - st(.05, .13, v))); lc = mix(lc, rgb("4b9a4a"), .5 * st(.1, -.4, b.n[:, 1])); b.c[w] = lc[w]
    w = b.on("sprout"); b.c[w] = mix(np.ones_like(b.c) * rgb("6ea63f"), rgb("b5d862"), st(.8, .95, y))[w]
    w = b.on("moss"); mc = np.ones_like(b.c) * rgb("6f9d3a"); mc = mix(mc, rgb("a9cf52"), st(.0, 1.1, n4) * .8); mc = mix(mc, rgb("3f6b32"), st(.2, 1.3, noise(b.p, 34, 5)) * .7); mc = mix(mc, rgb("dcee86"), st(1.2, 1.8, n4) * .8); mc = mix(mc, rgb("35593a"), .8 * st(-.02, -.18, b.cv)); b.c[w] = mc[w]; n5 = noise(b.p, 70, 1); b.c[w] = mix(b.c, rgb('2f5a30'), .6 * st(.3, 1.2, n5))[w]; b.c[w] = mix(b.c, rgb('d3ec7a'), .75 * st(.5, 1.3, -n5) * st(-.3, .5, b.n[:, 1]))[w]; b.h[w] += -n5[w] * .10
    w = b.on("stem"); b.c[w] = mix(np.ones_like(b.c) * rgb("fbecd2"), rgb("dcb890"), st(.0, 1.2, n1) * .7)[w]
    w = b.on("cap"); cc = mix(np.ones_like(b.c) * rgb("e2603f"), rgb("f79a5e"), st(.2, .95, b.n[:, 1])); sp = noise(b.p, 30, 2); cc = mix(cc, rgb("fff3dc"), st(.95, 1.2, sp)); cc = mix(cc, rgb("f6dcc0"), st(-.3, -.6, b.n[:, 1])); b.c[w] = cc[w]
    # тень: тёплая сиреневая, со штрихом
    lf = b.on('leafa', 'leafb', 'sprout', 'moss'); b.mul(rgb("5b3450"), .85 * st(.95, .35, b.ao) * (1 - .6 * lf) * (1 - .7 * b.on('stem', 'cap'))); hk = np.sin((x * .8 + z * .8 + y * 1.0) * 170 + n3 * 1.4); b.mul(rgb("4a2a44"), .38 * st(.25, .8, hk) * st(.82, .55, b.ao) * (1 - lf) * ~b.on('stem', 'cap')); b.g[:] = .05; b.g[b.on("leafa", "leafb", "cap")] = .35
    b.body = (o * 1.0)
    if body:
        for s in (-1, 1):
            blush(b, s * .285, .350, .062, fr, rgb("f77b66"), .75); b.over(rgb("f3cfa0"), .30 * fr * (1 - st(.85, 1.35, np.hypot((x - s * .165) / .085, (y - .49) / .10))) * (y < .585)); eye(b, s * .165, .485, .058, .078, rgb("1f1014"), rgb("6b3420"), rgb("f2a24a"), fr, rgb("1c0e10"), side=s, lash=.12)
        w = 1.4 / b.ppm; ln = np.abs(y - (.395 - .012 * np.cos(x / .045 * 1.5))); b.over(rgb("3a1a18"), (1 - st(.004, .004 + w, ln)) * (np.abs(x) < .042) * fr)
        k = np.zeros(len(x))
        for s in (-1, 1): k = np.maximum(k, (np.hypot((x - s * .165) / .066, (y - .485) / .088) < 1.15) * fr)
        b.body *= 1 - k
