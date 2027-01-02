"""Топотун: высокая ездовая птица с синими крыльями, хохлом и хвостом. Мера — 5 см, смотрит на +Z (в игре развернётся).
Куски и суставы — как в scripts/birds/bird_look.gd: тело, шея, голова, хохол, нога из трёх частей, сложенное и раскрытое (open) крыло, хвост, седло"""
from birdkit import *
import lids
UNIT, STEP, SCALE, BACK, TRIS, BUMP, SHUT = 46.0, .36, .05, True, 30000, 0.0, "head"
EYE = dict(c=(4.2, 56.6, 19.3), n=(.88, .06, .44), r=2.15, ry=1.10, up=1.02, low=-.95, slope=-.08, sink=.55, lid=.12)
IV, IVD, IVL = "fdedcb", "e8c68e", "fffbee"
BL, BLD, BLL, SKY, GOLD = "2f78dc", "1b459c", "5fb0f5", "a9e0ff", "f7b23c"
def trunk(p): return smin(smin(ell(p, (0, 28.2, -2), (8.8, 8.0, 13)), ell(p, (0, 29.3, 7.2), (8.3, 9.2, 7.6)), 5), ell(p, (0, 31, -11.5), (5.6, 5.0, 5.5)), 4)
def body(p):
    m = Mix(p); m.add("fur", trunk(p))
    for i, (y, z, n, w) in enumerate(((32.4, 15.0, 5, 1.9), (28.4, 14.8, 6, 2.0), (24.4, 12.6, 5, 1.9))):       # пух на груди рядами
        for a in np.linspace(-1, 1, n): x = a * (5.2 + i * .5); zz = z - a * a * 3.6; tufts(m, p, "ruff", [((x * .9, y + 1.5, zz - 2.2), (x * 1.08, y - 3.8, zz + .5 - i * .9), w, (0, .2, 1.0))], .5)
    for s in (-1, 1): tufts(m, p, "fur", [((s * 4.5, 25, -6), (s * 5.2, 20.5, -11.5), 1.9, (0, -.6, 0)), ((s * 2.2, 24, -9), (s * 2.6, 20.8, -15), 1.8, (0, -.7, 0)), ((s * 3.4, 29, -14), (s * 4.2, 27, -19.5), 1.7, (0, -.4, 0))], 1.2)
    return m
NK = ((0, 30, 9), (0, 36.6, 14.0), (0, 43, 14.6), (0, 49, 13.3), (0, 54, 15.0))
def neck(p):
    m = Mix(p); m.add("fur", tube(p, NK, (7.8, 6.7, 4.9, 3.9, 4.0), 18))
    for y, z, r in ((43.0, 14.4, 5.0), (39.0, 14.0, 6.0), (35.0, 12.4, 7.0)):
        for a in np.radians((-64, -38, -13, 13, 38, 64)): s, c = np.sin(a), np.cos(a); tufts(m, p, "ruff", [((s * r * .8, y + 2, z + c * r * .72), (s * r * 1.06, y - 4.0, z + c * r * 1.12 - .6), 1.6, (s * .5, 0, c * .5))], .65)
    for s in (-1, 1): tufts(m, p, "mane", [((s * 1.0, 51 - i * 4, 10.6 + .1 * i - i * i * .15), (s * 1.5, 47 - i * 4.2, 7.4 - i * .55), 1.25, (0, .5, -.5)) for i in range(4)], .7)
    return m
def head(p):
    m = Mix(p); m.add("fur", ell(p, (0, 55.6, 16.6), (4.9, 4.9, 5.9))); m.add("fur", ell(p, (0, 53.2, 18.2), (4.5, 3.2, 4.6)), 1.5)
    for s in (-1, 1): tufts(m, p, "cheek", [((s * 3.9, 54.2, 17.2), (s * 5.6, 51.6, 11.8), 1.35, (s * .6, 0, 0)), ((s * 3.9, 55.8, 15.6), (s * 5.9, 54.4, 10.4), 1.2, (s * .6, .2, 0)), ((s * 3.0, 52.4, 17.0), (s * 4.2, 49.4, 12.8), 1.2, (s * .5, 0, 0))], .6)
    sq = p * V(.94, 1, 1); ml = 53.55 - .05 * (p[:, 2] - 21)          # линия рта
    top = tube(sq, ((0, 56.0, 19.5), (0, 56.2, 23.0), (0, 55.6, 27.0), (0, 54.4, 30.4), (0, 53.0, 32.3)), (2.9, 2.6, 2.0, 1.15, .2), 16); m.add("beak", smax(top, ml - p[:, 1] - .9 * st(29.5, 32.3, p[:, 2]), .25), .45)
    m.add("under", smax(tube(sq, ((0, 53.9, 19.5), (0, 53.3, 24.0), (0, 52.6, 28.6)), (2.3, 1.7, .5), 10), p[:, 1] - ml - .5, .2), .05)
    for s in (-1, 1): m.d = smax(m.d, -ell(p, (s * 2.35, 56.9, 24.2), (.55, .36, .9)), .2)
    lids.orb(m, p, **EYE); return m
def plume(m, p, nm, pts, w, face, tip=.9, n=14, t=.34, k=.15):        # длинное перо по дуге: стержень и опахало
    C = curve(pts, n); d = None; L = len(C) - 1
    for i in range(L):
        a, b = C[i], C[i + 1]; ax = b - a; ln = np.linalg.norm(ax); ax /= ln; f = V(*face); f = f - ax * (f @ ax); f /= np.linalg.norm(f); u = np.cross(ax, f); q = p - a; s = np.clip(q @ ax, 0, ln); v = np.abs(q @ u); h = q @ f; g = (i + s / ln) / L
        W = w * (np.sin(np.pi * np.clip(g, .02, .985) ** tip) ** .6) + .05; over = np.maximum(-(q @ ax), q @ ax - ln); over = np.maximum(over, 0); e = np.hypot(np.hypot(np.maximum(v - W + t, 0), h * np.where(v < .3, .7, 1)), over) - t; d = e if d is None else np.minimum(d, e)
    m.add(nm, d * .85, k)
def crest(p):
    m = Mix(p)
    for x, y, l, w in ((0, 1.6, 1.12, 1.25), (1.2, .7, 1.0, 1.15), (-1.2, .7, 1.0, 1.15), (2.2, -.6, .8, 1.0), (-2.2, -.6, .8, 1.0)): plume(m, p, "crest", ((x * .7, 59.0, 18.6 - abs(x) * .5), (x * 1.2, 62.5 + y, 15.8), (x * 1.9, 65.0 + y * 1.8, 11.2 - l), (x * 2.5, 65.4 + y * 2.2, 15 - 9.5 * l - 3), (x * 2.9, 67.2 + y * 2.0, 13 - 12.5 * l - 3)), w, (1, .0, 0) if abs(x) > .1 else (1, 0, 0), 1.25)
    m.add("crest", ell(p, (0, 59.2, 16.8), (2.6, 1.4, 3.0)), .8); return m
def leg(p, s):
    m = Mix(p); m.add("fur", tube(p, ((s * 5, 25.5, .6), (s * 5.3, 20, -1.6), (s * 5, 14.2, -4.8)), (5.6, 4.6, 2.3), 12))
    for a in np.radians(range(0, 360, 45)): tufts(m, p, "ruff", [((s * 5 + np.sin(a) * 2.9, 19.5, -2.0 + np.cos(a) * 2.9), (s * 5 + np.sin(a) * 2.7, 13.4, -4.9 + np.cos(a) * 2.5), 1.25, (np.sin(a) * .7, 0, np.cos(a) * .7))], .8)
    return m
def shin(p, s):
    m = Mix(p); m.add("scale", tube(p, ((s * 5, 14.6, -4.9), (s * 5, 8, -2.6), (s * 5, 1.9, 0)), (2.0, 1.4, 1.6), 10)); m.add("scale", ell(p, (s * 5, 13.9, -4.9), (2.0, 2.1, 2.1)), .6); m.add("claw", cone(p, (s * 5, 4.6, -2.0), (s * 5, 5.4, -3.7), .5, .08), .2); return m
def foot(p, s):
    m = Mix(p); m.add("scale", ell(p, (s * 5, 1.7, 0), (1.65, 1.5, 1.9)))
    for q, l in ((-.52, 7.0), (0, 8.2), (.52, 7.0)): d = V(np.sin(q), 0, np.cos(q)); o = V(s * 5, 0, .4); m.add("scale", tube(p, (o + V(0, 1.5, 0), o + d * l * .45 + V(0, 1.55, 0), o + d * l * .8 + V(0, .95, 0)), (1.15, .95, .95), 7), .5); e = o + d * l * .8; m.add("claw", tube(p, (e + V(0, 1.15, 0), e + d * 1.6 + V(0, 1.05, 0), e + d * 3.0 + V(0, .28, 0)), (.72, .55, .1), 6), .15)
    m.add("scale", tube(p, ((s * 5, 1.5, -.6), (s * 5, 1.0, -3.4)), (1.0, .75), 4), .4); m.add("claw", cone(p, (s * 5, 1.05, -3.4), (s * 5, .35, -5.0), .6, .1), .15); m.d = smax(m.d, .05 - p[:, 1], .15); return m
def wing(p, s):         # сложенное: маховые уходят к хвосту, сверху три ряда кроющих
    m = Mix(p)
    def feather(nm, a, b, w, t=.42, bend=-.5, k=.14, tip=.66): m.add(nm, leaf(p, (s * a[0], *a[1:]), (s * b[0], *b[1:]), w, t, (s, .12, .05), bend=bend, tip=tip), k)
    for i in range(7): feather("prim", (8.5 + i * .10, 33.6 - i * 1.1, -2.5), (6.4 + i * .22, 36.4 - i * 2.15, -25.5 + i * 2.1), 1.75)
    for i in range(7): feather("sec", (9.1 + i * .07, 34.0 - i * 1.55, 1.5 - i * .1), (8.6 + i * .09, 32.8 - i * 1.9, -15.5 + i * 1.15), 1.75)
    for i in range(6): feather("cov", (9.5 + .05 * i, 34.4 - i * 1.85, 4.6 - .22 * (i - 1.5) ** 2), (9.9, 33.0 - i * 2.15, -7.6 + i * .7), 1.8)
    for i in range(6): feather("cov2", (9.5, 34.6 - i * 1.8, 7.4 - .32 * (i - 2) ** 2), (10.35, 33.3 - i * 2.0, -1.4 - .30 * (i - 2) ** 2 + i * .5), 1.75)
    for j, (z, n) in enumerate(((9.4, 5), (11.3, 4))):
        for i in range(n): feather("cov3", (8.9 - j * .7, 34.4 - j * .9 - i * 1.9, z - .75 * (i - 1.9 + j * .5) ** 2), (10.75 - j * .2, 33.2 - j * .8 - i * 2.05, z - 6.4 - .55 * (i - 1.9 + j * .5) ** 2), 1.6)
    m.add("arm", ell(p, (s * 7.9, 30.6, 5.6), (1.8, 4.6, 5.0)), .8); return m
def open_(p, s):        # раскрытое, лежит плоско: плечо, локоть, кисть
    m = Mix(p); SH, EL, WR, EN = (6.5, 34, 3), (16, 35.2, 5.5), (26, 35.6, 8.5), (40, 35.8, 5)
    F = lambda L, nm, w=None: fan(p, s, m, L, nm)
    F(row((8.5, 33.9, .5), (24.5, 35.4, 6.5), (9.5, 33.4, -13.5), (29.5, 35.0, -13.5), 9, 2.0, 2.0, .05), "sec"); F(row((25, 35.3, 6.5), (38.5, 35.8, 5.0), (32, 35.1, -14.5), (54.5, 36.2, 1.0), 9, 2.0, 1.7, .16), "prim")
    F(row((8, 34.5, 2.2), (25, 35.9, 7.6), (9.0, 34.0, -6.0), (28, 35.5, -4.5), 9, 1.9, 1.9), "cov"); F(row((25.5, 35.9, 7.6), (38, 36.2, 5.4), (30, 35.6, -5.0), (46.5, 36.3, 2.0), 7, 1.9, 1.5, .1), "cov"); F(row((8, 35.0, 3.4), (37, 36.5, 6.2), (8.6, 34.7, -1.4), (41, 36.3, 2.2), 14, 1.7, 1.4), "cov2")
    m.add("arm", tube(p, tuple((s * a, b, c) for a, b, c in (SH, EL, WR, EN)), (2.5, 1.9, 1.5, .5), 14), .6); return m
def tail(p):
    m = Mix(p); m.add("fur", ell(p, (0, 31.6, -14.4), (3.6, 3.0, 4.0)))
    for i, (a, l) in enumerate(((-1.0, .72), (1.0, .72), (-.68, .86), (.68, .86), (-.35, .96), (.35, .96), (0, 1.05))):
        s, c = np.sin(a * .62), np.cos(a * .62); R = lambda r, y: (s * r * l * (1 + .25 * abs(a)), 31.8 + y * l * (1 - .28 * abs(a)) + .12 * i, -14 - c * r * l); plume(m, p, "tail", (R(0, 0), R(8, 7.5), R(17, 11.5), R(25, 11), R(31, 7.5)), 2.5, (-s * .3, 1, c * .25), 1.25, 16, .36)
    return m
def saddle(p):
    m = Mix(p); T = trunk(p); x, y, z = p.T; ax = np.abs(x)
    cl = smax(np.abs(T - .55) - .42, np.maximum(np.maximum(np.abs(z + .6) - 7.4 + .05 * (36 - y), 26.4 + .10 * np.abs(z) - y), -9), .5); m.add("cloth", cl)
    seat = smax(np.abs(T - 1.5) - .95, np.maximum(np.abs(z + .8) - 5.6, 31.6 - y + .05 * z * z), .8); m.add("seat", seat, .3)
    m.add("seat", tube(p, ((-4.2, 35.6, -6.0), (-2.4, 38.6, -7.0), (0, 39.4, -7.2), (2.4, 38.6, -7.0), (4.2, 35.6, -6.0)), (.9, 1.25, 1.35, 1.25, .9), 12), 1.2); m.add("seat", tube(p, ((-2.6, 36.8, 4.4), (0, 39.3, 5.3), (2.6, 36.8, 4.4)), (1.0, 1.1, 1.0), 10), 1.0)
    m.add("strap", smax(np.abs(T - .55) - .45, np.abs(z + 1.0) - 1.05, .3), .1)
    for s in (-1, 1): m.add("strap", tube(p, ((s * 7.6, 35.6, 1.4), (s * 11.2, 34.0, 1.9), (s * 12.4, 31.6, 2.2)), (.42, .42, .42), 8), .1); m.add("metal", np.hypot(np.hypot(p[:, 2] - 2.2, (p[:, 1] - 30.2) * 1.0) - 1.7, (p[:, 0] - s * 12.4)) - .36, .1)
    return m
PARTS = {"body": (body, (-10, 18, -21), (10, 39, 18), (0, 0, 0), .115), "neck": (neck, (-8.5, 22.5, 0), (8.5, 58, 21), (0, 32, 9), .095), "head": (head, (-7.2, 47.5, 8.5), (7.2, 61.5, 33.4), (0, 52, 15), .15),
    "crest": (crest, (-9, 56, -5), (9, 73, 21), (0, 58, 16), .06), "tail": (tail, (-25, 27, -49), (25, 47, -8), (0, 31, -13), .09), "saddle": (saddle, (-14, 18, -10), (14, 42, 9), (0, 0, 0), .07)}
two(PARTS, "leg", leg, (-1, 10.5, -9.5), (11.5, 31.5, 7), (5, 26, 0), .03); two(PARTS, "shin", shin, (2, 0, -8), (8, 17, 2.6), (5, 14, -5), .014); two(PARTS, "foot", foot, (-1.2, 0, -6), (11.2, 4, 10.8), (5, 2, 0), .022)
two(PARTS, "wing", wing, (4.5, 18.5, -28), (12.8, 39, 13.5), (7, 34, 0), .07); two(PARTS, "open", open_, (3.5, 30.5, -19.5), (57, 39, 12), (7, 34, 0), .08)
def scallop(b, u, v, w, h):        # чешуйки пера краской: 0 у корня, 1 на кромке
    r = np.floor(v / h); f = v / h - r; q = (u / w + .5 * (r % 2)) % 1 - .5; return np.clip(f + 1.3 * q * q, 0, 1.3)
def blue(b, w, lo, hi, edge, t, k=.5):      # синее перо: к концу темнее, кромка светится
    area(b, w, BL, dark=BLD, stroke=.22, g=.5, body=True); b.over(rgb(hi), .85 * w * st(lo, hi_(lo), t)); b.over(rgb(edge), k * w * st(.10, .32, b.cv)); b.over(rgb(BLD), .55 * w * st(.05, .35, -b.cv))
hi_ = lambda a: a + 1
def paint(nm, b):
    x, y, z = b.p.T; ax = np.abs(x); pelt(b, IV, IVD, IVL, f=(9, 3, 4), k=.16); shade(b, .62); b.body[:] = 1; part = nm.split("_")[0]
    rough = b.on("ruff", "mane", "cheek"); b.over(rgb(IVL), .7 * rough * st(.04, .22, b.cv)); b.over(rgb(IVD), .6 * rough * st(.05, .3, -b.cv))
    if part == "body": b.over(rgb(IVL), .5 * st(4, 12, z) * st(33, 26, y))
    if part == "neck": w = b.on("mane") * 1.0 ; area(b, np.maximum(w, st(1.2, -.6, z - np.interp(y, [30, 37, 44, 50, 54], [3.2, 9.4, 11.6, 10.6, 12.0])) * st(33, 38, y)), BL, .18, dark=BLD, stroke=.25, g=.5); b.over(rgb(BLL), .6 * w * st(.05, .25, b.cv))
    if part == "head":
        cap = b.on("fur") * st(58.3, 59.0, y - .7 * st(17, 21, z) + 5.5 * st(14.5, 10.6, z)); area(b, cap, BL, .10, dark=BLD, stroke=.2, g=.5)
        for s in (-1, 1): b.over(rgb("ffb4a0"), .38 * np.exp(-(((z - 20.0) / 1.9) ** 2 + ((y - 53.3) / 1.2) ** 2)) * (x * s > 2) * b.on("fur"))
        w = b.on("beak", "under"); area(b, w, GOLD, dark="e08a2c", g=.85, stroke=.06); b.over(rgb("ffdb84"), .8 * w * st(56.0, 58.0, y)); b.over(rgb("e2762c"), .75 * w * st(28.0, 32.0, z)); b.over(rgb("e8862e"), .55 * b.on("under")); b.over(rgb("7c3a1c"), .85 * w * st(.88, .45, b.ao)); b.over(rgb("6b3018"), w * (1 - st(.75, 1.15, np.linalg.norm((np.c_[ax, y, z] - V(2.45, 56.9, 24.2)) / V(.9, .40, .95), axis=1))))
        lids.look(b, iris="3c8be8", lidc="e9d3b4", dark="141a33", rim=.7, **{k: v for k, v in EYE.items() if k not in ("low", "lid")})
    if part == "crest": t = np.hypot(y - 58, z - 17) / 20; area(b, t > -1, BL, dark=BLD, stroke=.22, g=.5, body=True); b.over(rgb(BLL), .7 * st(.35, .75, t)); b.over(rgb(SKY), .95 * st(.80, 1.02, t)); b.over(rgb(BLD), .5 * st(.3, .05, t))
    if part == "tail":
        w = b.on("tail"); r = np.hypot(x * .9, z + 14); area(b, w, BL, dark=BLD, stroke=.22, g=.5, body=True); b.over(rgb(BLD), .6 * w * st(14, 3, r)); b.over(rgb(BLL), .75 * w * st(15, 25, r)); b.over(rgb(SKY), .95 * w * st(25.5, 30.5, r)); b.body *= w
    if part == "leg": pass
    if part in ("shin", "foot"):
        b.body[:] = 0; w = b.on("scale"); area(b, w, "f0a03c", dark="cf7428", g=.55, stroke=.1); t = (y if part == "shin" else np.hypot(ax - 5, z)); b.over(rgb("c9692a"), .5 * w * st(.72, .95, np.sin(t * 4.2)) * (b.n[:, 2] > .0 if part == "shin" else b.n[:, 1] > .2)); b.over(rgb("ffcf7a"), .4 * w * st(.3, .9, b.n[:, 1 if part == "foot" else 2])); area(b, b.on("claw"), "4a3f58", g=.8, stroke=0)
    if part in ("wing", "open"):
        out = b.on("arm", "cov2"); b.c[:] = rgb(BL); b.body[:] = 1; under = st(.0, -.4, b.n[:, 1]) * (part == "open")
        for n_, c, e in (("prim", BLD, BLL), ("sec", "2560bd", BLL), ("cov", BL, SKY), ("cov2", "4b98ee", "d8f3ff"), ("cov3", "6fbcfa", "eafaff"), ("arm", "6fbcfa", "d8f3ff")): w = b.on(n_); area(b, w, c, dark=BLD, stroke=.16, g=.5, body=True); b.over(rgb(e), .6 * w * st(.05, .22, b.cv)); b.over(rgb(BLD), .45 * w * st(.04, .25, -b.cv))
        b.over(rgb(BLD) * .8, .5 * st(.95, .45, b.ao))
        if part == "wing": w = b.on("prim"); b.over(rgb(SKY), .8 * w * st(-17, -24, z)); w = b.on("sec"); b.over(rgb(SKY), .55 * w * st(-10.5, -15.5, z + .6 * np.maximum(33 - y, 0) * 0))
        else: w = b.on("prim"); b.over(rgb(SKY), .8 * w * st(12, 20, np.hypot((ax - 28) * .62, z - 6))); w = b.on("sec"); b.over(rgb(SKY), .8 * w * st(-9, -13.5, z)); b.over(rgb("d8efff"), .40 * under)
    if part == "saddle":
        b.body[:] = 0; w = b.on("cloth"); zz = np.abs(z + .6); edge = np.maximum(zz - 7.0 + .05 * (36 - y), 27.1 + .10 * np.abs(z) - y); area(b, w, "28529f", dark="1c3b7c", stroke=.15, g=.1); b.over(rgb("f7c765"), w * (1 - st(.28, .42, np.abs(edge + 1.0)))); b.over(rgb("fff3d8"), w * (1 - st(.10, .2, np.abs(edge + 1.9))))
        area(b, b.on("seat"), "9a5a34", dark="6d3a24", stroke=.3, g=.45); b.over(rgb("c98550"), .6 * b.on("seat") * st(.08, .3, b.cv)); area(b, b.on("strap"), "6b3d28", g=.3, stroke=.2); area(b, b.on("metal"), "f3c765", g=.95, stroke=0); b.over(rgb("2c1a20"), .5 * st(.9, .4, b.ao))
