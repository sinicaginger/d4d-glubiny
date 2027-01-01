"""СТРЕМНЫЕ ГОБЛИНЫ: лепка и роспись целиком наши. python3 tools/goblins/sculpt.py thief|archer|thief_big папка [step=0.004] [size=2048]
Фигура лепится уже сутулой, руки в стороны, стоя на скелете (J): выходит <имя>.bin + .json (сетка, суставы, веса) и картинки _c, _m.
В игру их переводит tools/goblins/pack.gd. Мера — метры, +z — куда смотрит, +x — его левая рука."""
import os, sys, json
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "beasts"))
from sculpt import V, ell, cone, tube, smin, smax, noise, st, rgb, mix, raster, curve
from toy import leaf, ring
from scipy.ndimage import map_coordinates, distance_transform_edt, gaussian_filter
from PIL import Image
FAR = .06

class Clay:
    def __init__(s, step, lo, hi):
        s.s = step; s.lo = V(*lo); s.n = np.ceil((V(*hi) - s.lo) / step).astype(int) + 1; s.d = np.full(s.n, FAR, np.float32); s.list = []
    def pts(s, a, b): return np.stack(np.meshgrid(*[s.lo[i] + np.arange(a[i], b[i]) * s.s for i in range(3)], indexing='ij'), -1).reshape(-1, 3)
    def put(s, tag, mat, f, lo, hi, k=0.0, cut=False):
        lo, hi = np.minimum(lo, hi) - FAR * .5 - k, np.maximum(lo, hi) + FAR * .5 + k
        a = np.clip(np.floor((lo - s.lo) / s.s).astype(int), 0, s.n); b = np.clip(np.ceil((hi - s.lo) / s.s).astype(int) + 1, 0, s.n)
        if (b <= a).any(): return
        q = tuple(slice(a[i], b[i]) for i in range(3)); d = np.minimum(f(s.pts(a, b)).reshape(b - a), FAR).astype(np.float32); o = s.d[q]
        s.d[q] = (smax(o, -d, max(k, 1e-4)) if cut else (smin(o, d, k) if k else np.minimum(o, d))); s.list.append((tag, mat, f, lo, hi, cut))
    def ell(s, tag, mat, c, r, k=0.0, cut=False): c, r = V(*c), V(*r); s.put(tag, mat, lambda p: ell(p, c, r), c - r, c + r, k, cut)
    def tube(s, tag, mat, pts, rad, k=0.0, n=9, sm=True, cut=False):
        P = np.array([V(*q) for q in pts]); R = max(rad) * 1.3; C = curve(pts, n) if sm else P; s.put(tag, mat, lambda p: tube(p, pts, rad, n, sm), np.minimum(P.min(0), C.min(0)) - R, np.maximum(P.max(0), C.max(0)) + R, k, cut)
    def at(s, p): return map_coordinates(s.d, ((p - s.lo) / s.s).T, order=1, mode='nearest')
    def grad(s, p, e): return np.stack([s.at(p + np.eye(3)[i] * e) - s.at(p - np.eye(3)[i] * e) for i in range(3)], -1)
    def who(s, p):
        best = np.full(len(p), 1e9); w = np.zeros(len(p), int)
        for i, (_, _, f, lo, hi, cut) in enumerate(s.list):
            m = np.where(((p > lo) & (p < hi)).all(1))[0]
            if len(m) == 0: continue
            d = f(p[m]); d = np.where(np.abs(d) < .0025, -.0005, 1e9) if cut else d; q = d < best[m]; best[m[q]] = d[q]; w[m[q]] = i
        return w

def unit(v): return v / np.linalg.norm(v)

# ═════ кто какой ═════
# b — толщина тела, m — мышцы рук и ног, head — размер головы, nose: hook | flat, ear: длина, teeth: fangs | tusks
WHO = {
 "thief": dict(b=.95, m=.92, head=1.10, nose="hook", ear=(.25, .02, -.09), earw=.050, skin="566379", dark="262b3f", pale="98a0a0", eye="ffd21e", cloth="6a4a3c", cloth2="8a3a30", tall=1.38),
 "archer": dict(b=.86, m=.84, head=1.06, nose="long", ear=(.20, -.075, -.08), earw=.042, skin="5d6f74", dark="293840", pale="a3a896", eye="ff9a1e", cloth="5b5a3c", cloth2="6e5a44", tall=1.42),
 "thief_big": dict(b=1.38, m=1.42, head=1.08, nose="flat", ear=(.135, .01, -.07), earw=.040, skin="4c5369", dark="1f2133", pale="8a8f9c", eye="ff5a1e", cloth="4a3a3e", cloth2="7a2f2c", tall=1.78),
}

def joints(o):
    b = o["b"]; sh = .135 * b + .01; U = sh + .245; W = U + .25
    j = [(0, .58, -.02), (0, .66, -.05), (0, .76, -.075), (0, .87, -.065), (0, .955, .0), (0, .985, .075)]
    for s in (1, -1): j += [(s * .04, .915, -.035), (s * sh, .915, -.04), (s * U, .915, -.04), (s * W, .915, -.03)]
    for s in (1, -1): j += [(s * .078 * (b * .5 + .5), .56, -.01), (s * .10 * (b * .5 + .5), .31, .03), (s * .105 * (b * .5 + .5), .075, -.02), (s * .11 * (b * .5 + .5), .022, .09)]
    return [V(*q) for q in j]

def head(c, o, J):
    h = o["head"]; C = V(0, 1.06, .155); at = lambda x, y, z: C + V(x, y, z) * h; r = lambda *a: V(*a) * h; big = o["nose"] == "flat"
    E = lambda m, p, q, k=0.0, cut=False: c.ell("H", m, at(*p), r(*q), k * h, cut)
    T = lambda m, pts, rad, k=0.0, n=9, cut=False: c.tube("H", m, [at(*q) for q in pts], [x * h for x in rad], k * h, n, cut=cut)
    E("skin", (0, .020, -.030), (.096, .088, .118)); E("skin", (0, .052, .020), (.078, .050, .075), .05)      # череп и покатый лоб
    E("skin", (0, -.050, .038), (.079 if not big else .094, .056, .080), .035)                                 # челюсть
    E("skin", (0, -.096, .088 if not big else .100), (.030 if not big else .050, .022, .030), .035)            # подбородок
    T("skin", ((0, -.03, -.06), (0, -.11, -.13)), (.062, .060), .04)                                           # загривок
    for s in (1, -1):
        E("skin", (s * .066, -.018, .070), (.028, .017, .036), .018)                                           # скула
        E("skin", (s * .062, -.052, .062), (.024, .020, .030), .012, True)                                     # впалая щека
        T("skin", ((s * .004, .020, .118), (s * .030, .030, .112), (s * .062, .043, .086), (s * .088, .034, .040)), (.014, .0175, .0165, .008), .012)      # надбровье
    for s in (1, -1):
        E("socket", (s * .040, .003, .106), (.026, .0165, .034), .010, True)
    for s in (1, -1):
        E("eye", (s * .039, .002, .075), (.0200, .0185, .0200))
        T("skin", ((s * .013, .0060, .104), (s * .034, .0155, .1035), (s * .062, .0190, .084)), (.0065, .0085, .006), .004, 7)           # верхнее веко, нависло
        T("skin", ((s * .016, -.0075, .101), (s * .038, -.0165, .0985), (s * .062, -.006, .083)), (.0045, .0060, .004), .006, 7)         # мешок под глазом
    # рот: широкая щель уголками вверх, внутри темно
    w = .066 if not big else .074; y0 = -.066 if not big else -.060; f = .058
    arc = [(x * w, y0 + .020 * abs(x) ** 2.2 * (1 if not big else -.6), .034 + .088 * np.sqrt(max(1 - (x * w / .088) ** 2, 0)) + (.006 if big else 0)) for x in np.linspace(-1, 1, 9)]
    T("gum", arc, (.004, .0095, .0125, .0125, .0095, .004), .006, 17, True)
    T("gum", [(x, y, z - .016) for x, y, z in arc], (.006, .012, .012, .012, .006), .0, 17)
    T("lip", [(x, y - .0155, z - .003) for x, y, z in arc], (.003, .0055, .0065, .0055, .003), .007, 17)
    T("lip", [(x, y + .0150, z - .004) for x, y, z in arc], (.003, .0050, .0055, .0050, .003), .007, 17)
    R = np.random.RandomState(3 if not big else 8); A = curve(arc, 61)
    for up in (1, -1):
        n = 9 if up > 0 else 8
        for i in range(n):
            t = (i + .5) / n; t = .07 + .86 * t + R.uniform(-.012, .012); q = A[int(t * 60)]; L = R.uniform(.011, .019) * (1.0 - .4 * abs(t * 2 - 1))
            if R.rand() < .14: continue
            if big and up < 0 and abs(abs(t - .5) - .26) < .07: continue
            a = V(q[0], q[1] + up * .0125, q[2] - .005); e = a + V(R.uniform(-.003, .003), -up * L, .003 + R.uniform(0, .002))
            c.put("H", "tooth", (lambda a, e, g: lambda p: cone(p, a, e, g, .0008))(at(*a), at(*e), R.uniform(.0040, .0054) * h), np.minimum(at(*a), at(*e)) - .006, np.maximum(at(*a), at(*e)) + .006)
    if big:
        for s in (1, -1): T("tooth", ((s * .036, y0 - .016, .108), (s * .042, y0 + .010, .121), (s * .045, y0 + .036, .117)), (.0095, .0080, .0012), .002, 8)
    # нос
    if o["nose"] == "flat":
        T("skin", ((0, .022, .112), (0, .000, .128), (0, -.018, .136)), (.013, .017, .019), .014)
        for s in (1, -1): E("skin", (s * .018, -.022, .126), (.0165, .0125, .017), .010); E("pit", (s * .0125, -.025, .1445), (.0070, .0060, .0100), .004, True)
        for i in range(3): T("skin", ((-.016, .006 + i * .010, .124 - i * .004), (0, .010 + i * .010, .131 - i * .004), (.016, .006 + i * .010, .124 - i * .004)), (.002, .0035, .002), .004, 6)
    else:
        L = 1.0 if o["nose"] == "hook" else 1.22
        T("skin", ((0, .020, .108), (0, .018, .108 + .034 * L), (0, -.010, .108 + .072 * L), (0, -.046, .108 + .084 * L), (0, -.062, .108 + .074 * L)), (.013, .0165, .0175, .0135, .005), .014, 14)
        for s in (1, -1): E("skin", (s * .0165, -.022, .140), (.0135, .0115, .020), .010); E("pit", (s * .0145, -.034, .147), (.0060, .0055, .0095), .004, True)
        E("skin", (.012, .012, .108 + .048 * L), (.0062, .0062, .0062), .004)       # бородавка
    for p, q in (((.050, .078, .050), .008), ((-.068, .060, .030), .0065), ((.060, -.040, .098), .0060), ((-.030, -.098, .112), .0055), ((-.022, .088, .020), .0055)): E("skin", p, (q, q * .8, q), .006)
    for i in range(3): T("skin", ((-.045, .050 + i * .014, .088 - i * .012), (0, .046 + i * .014, .099 - i * .012), (.045, .050 + i * .014, .088 - i * .012)), (.002, .0040, .002), .006, 7)       # морщины лба
    for s in (1, -1):        # уши: рваные, длинные
        a, L = at(s * .078, .008, -.010), V(s * o["ear"][0], o["ear"][1] + .05, o["ear"][2]) * h; e = a + L; face = (s * .10, .05, 1); w_ = o["earw"] * h * 1.25
        tg = "E+" if s > 0 else "E-"; c.put(tg, "ear", lambda p, a=a, e=e, face=face, s=s: lug(p, a, e, w_, .0105 * h, face, 1.0 if s > 0 else 2.6), np.minimum(a, e) - w_ * 1.3, np.maximum(a, e) + w_ * 1.3, .012)
        d = unit(L); u = unit(np.cross(d, V(*face))); u = u * (1 if u[1] > 0 else -1)
        if s < 0 or big:
            q = a + L * .30 - u * w_ * .66; B = [q + (u * np.cos(g) + d * np.sin(g)) * .016 * h for g in np.linspace(0, 2 * np.pi, 11)]; c.tube("E+" if s > 0 else "E-", "brass", B, (.0030, .0030), 0, 20)

def lug(p, a, b, w, t, face, seed):
    """рваное острое ухо: широкое у основания, остриё на конце, желоб внутри"""
    L = np.linalg.norm(b - a); d = (b - a) / L; f = V(*face); f = unit(f - d * (f @ d)); u = np.cross(d, f); u = u * (1 if u[1] > 0 else -1); q = p - a; s = q @ d / L; v = q @ u + .05 * L * np.sin(np.clip(s, 0, 1) * np.pi) * -1; h = q @ f + .10 * L * np.clip(s, 0, 1) ** 2
    k = np.clip(s, 0, 1); up = w * (.55 + 1.6 * k) * (1 - k) ** .9 * 1.05; dn = w * (.75 + 1.3 * k) * (1 - k) ** 1.25; dn = dn * (1 - .30 * np.maximum(0, np.sin(k * 19 + seed)) ** 3 * (k > .2)); up = up * (1 - .22 * np.maximum(0, np.sin(k * 13 + seed * 2)) ** 5)
    e = np.where(v > 0, v / np.maximum(up, .002), -v / np.maximum(dn, .002)); T = t * (1 - .50 * k); cup = T * 1.5 * (1 - np.minimum(e, 1) ** 2) * (1 - .5 * k); m = np.maximum((e - 1) * np.minimum(np.minimum(up, dn) + .004, .03), np.maximum(-s, s - 1) * L); return smax(np.abs(h + cup) - T * .62, m, .004) * .75
def claw(c, tag, a, d, L, r): a = V(*a); d = V(*d); c.tube(tag, "nail", (a, a + d * L * .55 + V(0, -.001, 0), a + d * L + V(0, -L * .35, 0)), (r, r * .75, .0008), .002, 7)

def arm(c, o, J, s, grip):
    m = o["m"]; t = "A+" if s > 0 else "A-"; k = 7 if s > 0 else 11; S, U, W = J[k], J[k + 1], J[k + 2]; P = lambda q, *d: q + V(*d)
    c.ell(t, "skin", P(S, s * .012, .004, 0), V(.050, .044, .046) * m, .035)
    c.tube(t, "skin", (S, (S + U) / 2 + V(0, .004, .003), U), (.036 * m, .037 * m, .024 * m), .025); c.ell(t, "skin", (S + U) / 2 + V(0, .012, .006), V(.060, .027, .026) * m, .02)
    c.ell(t, "skin", P(U, 0, 0, -.006), V(.025, .023, .026) * m, .012); c.ell(t, "skin", P(U, 0, 0, -.026 * m), V(.010, .010, .014) * m, .010)
    c.tube(t, "skin", (U, U * .65 + W * .35 + V(0, .003, 0), W), (.024 * m, .034 * m, .0195 * m), .015)
    for z in (-.010, .010): c.tube(t, "skin", (U * .4 + W * .6 + V(0, .012 * m, z), W + V(0, .013 * m, z * .8)), (.007 * m, .006 * m), .008, 4)
    g = .8 + .2 * m; H = W + V(s * .050, -.004, 0) * g; c.ell(t, "skin", H, V(.040, .019, .036) * g, .016)
    for i, z in enumerate((.030, .011, -.009, -.027)):
        a = H + V(s * .026, .004, z) * g; l = (1.0, 1.1, 1.04, .88)[i] * g
        if grip: q = (a, a + V(s * .028, -.004, z * .05) * l, a + V(s * .030, -.034, 0) * l, a + V(s * .004, -.046, 0) * l); d = unit(V(-s * .8, .3, 0))
        else: q = (a, a + V(s * .040, .004, z * .25) * l, a + V(s * .068, -.016, z * .40) * l, a + V(s * .078, -.042, z * .45) * l); d = unit(V(s * .1, -1, 0))
        c.tube(t, "skin", q, (.0115 * g, .0105 * g, .0095 * g, .0070 * g), .006, 10); c.ell(t, "skin", q[1], V(.012, .012, .0118) * g, .004); claw(c, t, q[3], d, .026 * g if not grip else .012, .0066 * g)
    a = H + V(-s * .012, -.004, .030) * g; q = (a, a + V(s * .016, -.014, .020) * g, a + V(s * .034, -.034, .016) * g) if not grip else (a, a + V(s * .010, -.024, .010) * g, a + V(s * .030, -.040, -.004) * g); c.tube(t, "skin", q, (.0135 * g, .0115 * g, .0075 * g), .008, 7)
    if not grip: claw(c, t, q[2], unit(V(s * .7, -.8, -.1)), .022 * g, .0066 * g)
    return H + V(s * .018, -.026, .002) * g      # где рукоять

def leg(c, o, J, s):
    m = o["m"]; t = "L+" if s > 0 else "L-"; k = 14 if s > 0 else 18; A, K, F, T = J[k], J[k + 1], J[k + 2], J[k + 3]
    c.tube(t, "skin", (A, (A + K) / 2 + V(s * .012, 0, .008), K), (.060 * m, .051 * m, .032 * m), .03); c.ell(t, "skin", K + V(0, .004, .010), V(.029, .032, .028) * m, .014)
    c.tube(t, "skin", (K, K * .65 + F * .35 + V(0, 0, -.014), F), (.030 * m, .039 * m, .021 * m), .018); c.ell(t, "skin", F + V(0, -.030, -.022), V(.024, .024, .030) * (m * .5 + .5), .016)
    w = m * .4 + .6; c.ell(t, "skin", F + V(s * .004, -.034, .045), V(.036 * w, .026, .066), .022)
    for i, x in enumerate((-.030, 0, .029)):
        a = V(F[0] + s * .004 + x * w, .026, .070 if i != 1 else .078); e = a + V(x * .35, -.006, .052); c.tube(t, "skin", (a, (a + e) / 2 + V(0, .011, 0), e), (.0165 * w, .0160 * w, .0130 * w), .008, 7); claw(c, t, e + V(0, .003, .006), unit(V(x * 4, -.05, 1)), .030, .0078 * w)

def torso(c, o, J):
    b = o["b"]; B = lambda p, q, k=.05: c.ell("T", "skin", p, q, k); big = b > 1.2
    B((0, .570, -.015), (.088 * b, .062, .072 * b)); B((0, .655, .004 if not big else .012), (.086 * b, .080, .078 * b if not big else .100), .05); B((0, .790, -.045), (.112 * b, .115, .086 * b), .05); B((0, .885, -.078), (.120 * b, .066, .066 * b), .05)
    if big: B((0, .700, .020), (.155, .100, .125), .05); [B((s * .070, .845, .030), (.085, .052, .050), .018) for s in (1, -1)]; [B((s * .125, .76, -.05), (.060, .11, .075), .05) for s in (1, -1)]
    for s in (1, -1):
        B((s * .050 * b, .850, .018 * b - .004), (.050 * b, .036, .030), .022); c.ell("T", "skin", (s * .066 * b, .905, -.100), V(.050, .046, .030) * b, .03)
        c.tube("T", "skin", ((s * .012, .905, .020), (s * .070 * b, .925, .016), (s * .125 * b, .925, -.020)), (.009, .0085, .009), .010, 8)     # ключицы
        if not big:
            for i in range(4): y = .800 - i * .025; c.tube("T", "skin", ((s * .018, y + .012, .042 - i * .001), (s * .070 * b, y, .022), (s * .104 * b, y + .010, -.040)), (.0055, .0068, .0045), .008, 9)     # рёбра
        c.tube("T", "skin", ((s * .020, .910, .010), (s * .030, .965, .060)), (.011, .010), .012, 4)      # жилы шеи
    c.tube("T", "skin", ((0, .880, -.055), (0, .950, .010), (0, 1.0, .085)), (.062 * (b * .5 + .5), .052 * (b * .5 + .5), .050), .04)
    for i in range(9): t = i / 8; y = .64 + .31 * t; z = -.085 * b - .030 * np.sin(t * np.pi) - .006 + (.05 * st(.75, 1, t)); c.ell("T", "skin", (0, y, z), (.0095, .0115, .014), .010)       # хребет

def rags(c, o, J):
    b = o["b"]; big = b > 1.2; rope = "leather"
    def skirt(y1, y0, R, flare, seed, mat, th=.0042, front=True):
        def f(p):
            a = np.arctan2(p[:, 0], p[:, 2]); r = np.hypot(p[:, 0], (p[:, 2] + .012) / .86); q = np.sin(a * 9 + seed) * .0045 + np.sin(a * 5 + seed * 2) * .0055; w = R + flare * (y1 - p[:, 1]) + q * np.clip((y1 - p[:, 1]) * 12, 0, 1)
            saw = np.abs(((a * (11 / (2 * np.pi)) * 1.0 + seed) % 1) - .5) * 2; hem = y0 + .055 * saw ** 1.4 + .030 * np.sin(a * 2 + seed) + .016 * np.sin(a * 7 + seed * 3) + .045 * st(.45, .9, np.abs(np.sin(a)))
            return smax(smax(np.abs(r - w) - th, p[:, 1] - y1, .004), hem - p[:, 1], .004) * .75
        e = R + flare * (y1 - y0) + .03; c.put("C", mat, f, V(-e, y0 - .03, -e), V(e, y1, e))
    skirt(.625, .365 if not big else .33, .094 * b + (.016 if big else 0), .16, .7, "cloth"); skirt(.625, .440, .098 * b + .006 + (.018 if big else 0), .17, 2.1, "cloth2", .0040)
    c.put("T", rope, lambda p: ring(p, (0, .618, -.012), .098 * b + .004 + (.02 if big else 0), .0135, .88), V(-.13 * b - .02, .600, -.15 * b), V(.13 * b + .02, .636, .14 * b), .004)
    c.put("T", rope, lambda p: ring(p, (0, .634, -.012), .097 * b + .003 + (.02 if big else 0), .0075, .88), V(-.13 * b - .02, .620, -.15 * b), V(.13 * b + .02, .646, .14 * b), .003)
    zf = -.012 + (.098 * b + .004 + (.02 if big else 0)) * .88
    if big: skull(c, "T", V(0, .612, zf + .016), .040)
    else: c.ell("T", "brass", (0, .618, zf + .010), (.022, .024, .008), .002); c.ell("T", "pit", (0, .618, zf + .018), (.011, .012, .009), .001, True); c.tube("T", rope, ((.055 * b, .61, zf - .008), (.066 * b, .55, zf + .010), (.060 * b, .52, zf + .014)), (.016, .024, .014), .004, 6)
    for s in (1, -1):      # обмотки
        k = 14 if s > 0 else 18; K, F = J[k + 1], J[k + 2]; m = o["m"]
        for i in range(5): t = .34 + i * .14; q = K + (F - K) * t; r = (.040 - .018 * abs(t - .30) * 1.3) * m; c.put("L+" if s > 0 else "L-", "wrap", lambda p, q=q, r=r, i=i, s=s: (lambda u: np.hypot(np.hypot(u[:, 0], u[:, 2] + .006) - r, (u[:, 1] + u[:, 0] * .35 * (-1) ** i) * .55) - .0062)(p - q), q - r - .02, q + r + .02, .002)
        k = 7 if s > 0 else 11; U, W = J[k + 1], J[k + 2]
        for i in range(4 if not big else 0): t = .42 + i * .145; q = U + (W - U) * t; r = (.033 - .018 * (t - .35)) * m; c.put("A+" if s > 0 else "A-", "wrap", lambda p, q=q, r=r, i=i: (lambda u: np.hypot(np.hypot(u[:, 1], u[:, 2]) - r, (u[:, 0] + u[:, 1] * .4 * (-1) ** i) * .55) - .0060)(p - q), q - r - .02, q + r + .02, .002)

def skull(c, tag, q, r):
    c.ell(tag, "bone", q + V(0, .008, 0) * r / .04, V(r * .80, r * .72, r * .50), .004); c.ell(tag, "bone", q + V(0, -r * .62, r * .12), V(r * .45, r * .40, r * .36), r * .3)
    for s in (1, -1): c.ell(tag, "pit", q + V(s * r * .32, r * .05, r * .46), V(r * .22, r * .20, r * .24), .002, True)
    c.ell(tag, "pit", q + V(0, -r * .30, r * .48), V(r * .09, r * .14, r * .16), .001, True)
    for x in (-.24, 0, .24): c.tube(tag, "pit", (q + V(x * r, -r * .72, r * .50), q + V(x * r, -r * 1.0, r * .44)), (r * .045, r * .045), .001, 3, cut=True)

def spike(c, tag, mat, a, d, L, r, bend=V(0, 0, 0)): a, d = V(*a), unit(V(*d)); c.tube(tag, mat, (a, a + d * L * .5 + bend * .3, a + d * L + bend), (r, r * .7, .001), .003, 8)

def pauldron(c, o, J, s, n=3, mat="bone"):
    S = J[7 if s > 0 else 11]; m = o["m"]; q = S + V(s * .012, .004, 0); R = V(.066, .060, .064) * m; t = "A+" if s > 0 else "A-"
    def f(p):
        d = np.minimum(np.abs(ell(p, q, R)), np.abs(ell(p, q + V(s * .030, -.004, 0) * m, R * .92))) - .0055; return smax(smax(d, (q[1] + .002 - p[:, 1]) * .9 + .008 * np.sin(p[:, 2] * 160), .006), -(ell(p, q, R * .86)), .003) * .8
    c.put(t, "leather", f, q - R * 1.5, q + R * 1.8, .002)
    for i in range(n): x = (i - (n - 1) / 2) * .8; spike(c, t, mat, q + V(s * (.030 + .018 * m * (1 - abs(x))), .046 * m, x * .034 * m), V(s * .55, .9, x * .5), .060 * m * (1 - .25 * abs(x)), .0105 * m, V(s * .006, .004, 0))

def strap(c, o, s, mat="leather"):
    b = o["b"]; P = [(-s * .105 * b, .69, .005), (-s * .050 * b, .745, .050 * b + .018), (s * .025 * b, .825, .048 * b + .014), (s * .085 * b, .915, .010), (s * .080 * b, .948, -.06), (s * .03 * b, .900, -.155 * (b * .6 + .4)), (-s * .06 * b, .78, -.135 * (b * .7 + .3)), (-s * .112 * b, .69, -.06), (-s * .105 * b, .69, .005)]
    C = curve(P, 60)
    for _ in range(12): g = c.grad(C, .006); g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-6); C = C - g * np.clip(c.at(C) - .004, -.03, .03)[:, None] * .6
    for _ in range(3): C[1:-1] = C[1:-1] * .5 + (C[:-2] + C[2:]) * .25
    def f(p):
        d = np.full(len(p), 1e9)
        for i in range(len(C) - 1): d = np.minimum(d, cone(p, C[i], C[i + 1], .0135, .0135))
        return d
    lo, hi = C.min(0) - .02, C.max(0) + .02; c.put("T", mat, f, lo, hi, .004)

# оружие: рукоять в кулаке, клинок вперёд (+z)
def cleaver(c, tag, q, k=1.0):
    F = lambda z, y, x=0: q + V(x, y, z) * k
    c.tube(tag, "wood", (F(-.075, 0), F(0, 0), F(.075, .002)), (.0125 * k, .0110 * k, .0125 * k), .0, 5); c.ell(tag, "bone", F(-.085, 0), V(.016, .018, .016) * k, .004)
    for i in range(5): z = -.05 + i * .022; c.put(tag, "leather", lambda p, z=z: (lambda u: np.hypot(np.hypot(u[:, 0], u[:, 1]) - .0118 * k, u[:, 2] * .7 + u[:, 1] * .3) - .0040 * k)(p - F(z, 0)), F(z, 0) - .02 * k, F(z, 0) + .02 * k)
    def f(p):
        u = (p - q) / k; z = u[:, 2]; y = u[:, 1]; t = np.clip((z - .07) / .36, 0, 1); top = .012 + .030 * t ** 1.5 + .004 * np.sin(z * 90); low = -.016 - .062 * np.sin(np.clip(t * 1.10, 0, 1) * np.pi * .62) ** 1.2; tooth = .012 * np.abs(((z * 21) % 1) - .5) * 2 * (t > .12); low = low + tooth
        tip = .43 - .9 * np.maximum(y + .01, 0) - .35 * np.maximum(-y - .03, 0); th = .0052 * st(low, low + .030, y) + .0012; d = smax(smax(np.abs(u[:, 0]) - th, np.maximum(y - top, low - y), .002), np.maximum(.068 - z, z - tip), .002)
        d = smax(d, -(np.hypot(y - top - .004, z - .20) - .013), .002); d = smax(d, -(np.hypot(y - top - .003, z - .31) - .010), .002); return d * k * .7
    c.put(tag, "iron", f, F(.06, -.10, -.02), F(.45, .07, .02)); c.tube(tag, "iron", (F(.070, -.026), F(.072, .022)), (.010 * k, .010 * k), .004, 3)

def axe(c, tag, q, k=1.0):
    F = lambda z, y, x=0: q + V(x, y, z) * k
    c.tube(tag, "wood", (F(-.30, -.006), F(-.1, .004), F(.15, .000), F(.42, .006)), (.0150 * k, .0135 * k, .0145 * k, .0160 * k), .0, 12)
    for i in range(7): z = -.06 + i * .022; c.put(tag, "leather", lambda p, z=z: (lambda u: np.hypot(np.hypot(u[:, 0], u[:, 1]) - .0140 * k, u[:, 2] * .7 + u[:, 1] * .3) - .0042 * k)(p - F(z, 0)), F(z, 0) - .024 * k, F(z, 0) + .024 * k)
    def f(p):
        u = (p - q) / k; z = u[:, 2] - .345; y = -u[:, 1]; d = np.maximum(np.hypot(y - .030, z) - .145, -(np.hypot(y - .030, z - .165) - .115)); d = np.maximum(d, -(np.hypot(y - .030, z + .165) - .110)); d = np.maximum(d, .012 - y); e = .145 - np.hypot(y - .03, z) ; th = .0016 + .0085 * st(.0, .06, e); d = smax(d, np.abs(u[:, 0]) - th, .003)
        for a, r in ((.45, .016), (-.15, .012), (-.62, .018)): d = smax(d, -(np.hypot(y - .03 - .15 * np.cos(a), z - .15 * np.sin(a)) - r), .002)
        return d * k * .7
    c.put(tag, "iron", f, F(.17, -.19, -.02), F(.52, .0, .02)); c.tube(tag, "iron", (F(.300, 0), F(.395, 0)), (.027 * k, .027 * k), .004, 3)
    spike(c, tag, "iron", F(.345, .015), V(0, 1, .1), .105 * k, .020 * k, V(0, 0, -.03) * k); spike(c, tag, "iron", F(.41, 0), V(0, 0, 1), .09 * k, .014 * k)
    c.tube(tag, "wrap", (F(.265, .016), F(.285, -.018)), (.012 * k, .012 * k), .003, 3); c.tube(tag, "wrap", (F(.265, -.016), F(.285, .018)), (.012 * k, .012 * k), .003, 3)

def bow(c, tag, q, H=.40, D=.13):      # левая ладонь вниз: лук стоит вдоль z, когда рука вытянута вперёд — вертикально; выгиб от стрелка — по +x
    s = np.linspace(-1, 1, 15); P = [q + V(-D * abs(t) ** 1.8 + .30 * D * max(0, abs(t) - .78) / .22, .005 * np.sin(t * 9), t * H) for t in s]; c.tube(tag, "wood", P, (.006, .0125, .0145, .0125, .006), .0, 34)
    for i in (2, 4, 10, 12): spike(c, tag, "bone", P[i] + V(.008, 0, 0), V(1, .1, np.sign(s[i]) * .5), .040, .0070)
    for a in (-.04, -.02, 0, .02, .04, .17, .19, -.17, -.19): w = q + V(-D * abs(a / H) ** 1.8, 0, a); c.ell(tag, "wrap", w, (.0165, .0165, .0085), .002)
    e0, e1 = P[1], P[-2]; c.tube(tag, "string", (e0, e1), (.0022, .0022), 0, 2, sm=False)

def quiver(c, o):
    a, e = V(.045, .735, -.165), V(-.085, .985, -.185); u = unit(e - a); c.tube("T", "leather", (a, (a + e) / 2, e), (.030, .036, .040), .004, 6); c.tube("T", "fur", (e - u * .012, e + u * .006), (.0445, .0445), .003, 3)
    R = np.random.RandomState(2)
    for i in range(5): d = unit(u + V(*R.uniform(-.13, .13, 3))); q = e + V(*R.uniform(-.018, .018, 3)); f = q + d * R.uniform(.07, .11); c.tube("T", "wood", (q, f), (.0036, .0036), 0, 2, sm=False); w = R.uniform(-1, 1, 3); c.put("T", "feather", lambda p, q=q, f=f, d=d, w=w: leaf(p, f - d * .055, f + d * .006, .012, .0035, w, tip=.9), f - .07, f + .03)

def hood(c, o, J):
    h = o["head"]; C = V(0, 1.06, .155); q = C + V(0, .028, -.030) * h; R = V(.118, .108, .152) * h
    def f(p):
        n = .003 * np.sin(p[:, 0] * 70 + p[:, 1] * 40); d = np.abs(ell(p, q, R) + n) - .0052; cutz = C[2] + (.052 + .030 * np.cos(np.clip((p[:, 1] - C[1]) * 14, -2, 2))) * h + .004 * np.sin(p[:, 1] * 130 + p[:, 0] * 90)
        d = smax(d, p[:, 2] - cutz, .006); d = smax(d, C[1] - .060 * h + .012 * np.sin(p[:, 2] * 75) - p[:, 1] - .3 * np.maximum(C[2] - .02 - p[:, 2], 0), .006)
        for s in (1, -1): d = smax(d, -ell(p, C + V(s * .112, .008, -.015) * h, V(.045, .036, .040) * h), .006)
        return d * .8
    c.put("H", "cloth", f, q - R - .05, q + R + .02, .002); c.tube("H", "cloth", (q + V(0, .075, -.085) * h, q + V(0, .085, -.160) * h, q + V(.01, .030, -.215) * h), (.050 * h, .030 * h, .006), .03, 7)
    def g(p):
        u = p - V(0, .945, -.030); a = np.arctan2(u[:, 0], u[:, 2]); r = np.hypot(u[:, 0] / 1.18, u[:, 2]); y = u[:, 1]; w = .088 + .9 * np.maximum(-y, 0) + .006 * np.sin(a * 8); return smax(smax(np.abs(r - w) - .0055, y - .030, .006), -.055 + .018 * np.sin(a * 6) + .012 * np.abs(((a * 2.2) % 1) - .5) - y, .005) * .65
    c.put("T", "cloth", g, V(-.20, .86, -.20), V(.20, .99, .16), .002)

def fur(c, o, J):       # воротник вожака: клочья шкуры
    R = np.random.RandomState(4); b = o["b"]
    for ringn, (y, rr, n, L) in enumerate(((.945, .125, 22, .075), (.960, .100, 18, .065), (.915, .150, 26, .080))):
        for i in range(n):
            a = 2 * np.pi * (i + R.rand() * .6) / n + ringn
            if abs(np.sin(a / 2)) < .30: continue
            q = V(np.sin(a) * rr * b * .98, y - .01 * ringn, -.045 + np.cos(a) * rr * b * .62); d = unit(V(np.sin(a) * .9, -.55 - R.rand() * .5, np.cos(a) * .8)); e = q + d * L * R.uniform(.8, 1.25); c.tube("T", "fur", (q - d * .02, q + d * L * .4 + V(0, .012, 0), e), (.024, .019, .001), .008, 6)

def figure(nm, o, step):
    J = joints(o); W = J[9][0] + .24; c = Clay(step, (-W, -.01, -.30), (W, 1.30, .62)); big = o["b"] > 1.2
    torso(c, o, J); [leg(c, o, J, s) for s in (1, -1)]; gl = arm(c, o, J, 1, nm == "archer"); gr = arm(c, o, J, -1, nm != "archer"); head(c, o, J); rags(c, o, J)
    if nm == "thief": strap(c, o, 1); pauldron(c, o, J, 1); cleaver(c, "WR", gr, .95)
    elif nm == "archer": strap(c, o, -1); quiver(c, o); hood(c, o, J); bow(c, "WL", gl)
    else: fur(c, o, J); strap(c, o, 1); pauldron(c, o, J, -1, 4, "iron"); pauldron(c, o, J, 1, 3, "bone"); axe(c, "WR", gr, .92); bracers(c, o, J); skull(c, "A+", J[7] + V(.045, .020, .078), .034)
    return c, J
def bracers(c, o, J):
    for s in (1, -1):
        k = 7 if s > 0 else 11; U, W = J[k + 1], J[k + 2]; a, e = U + (W - U) * .30, U + (W - U) * .88; m = o["m"]; t = "A+" if s > 0 else "A-"; c.tube(t, "leather", (a, e), (.0410 * m, .0285 * m), .002, 2, sm=False)
        for q, r in ((a, .0415), (e, .0290)): c.tube(t, "iron", (q - V(.008 * 1, 0, 0), q + V(.008, 0, 0)), (r * m * 1.06, r * m * 1.06), .002, 2, sm=False)
        for i in range(3): q = a + (e - a) * (.2 + .3 * i); spike(c, t, "iron", q + V(0, .030 * m - i * .003, 0), V(s * .15, 1, 0), .034, .0085)

# ═════ роспись ═════
def paint(c, o, p, n, ao, cv, J):
    w = c.who(p); tag = np.array([q[0] for q in c.list])[w]; mat = np.array([q[1] for q in c.list])[w]; on = lambda *m: np.isin(mat, m).astype(float); C = np.ones((len(p), 3)) * .5; G = np.zeros(len(p)); L = np.zeros(len(p)); M = np.zeros(len(p))
    skin, dark, pale = rgb(o["skin"]), rgb(o["dark"]), rgb(o["pale"]); x, y, z = p.T; ax = np.abs(x); h = o["head"]; q = (p - V(0, 1.06, .155)) / h; n1, n2, n3 = noise(p, 26, 0), noise(p, 70, 1), noise(p, (140, 60, 140), 2)
    head_ = np.isin(tag, ["H", "E+", "E-"]).astype(float); arm_ = np.isin(tag, ["A+", "A-"]); S = on("skin", "ear", "lip", "socket", "pit")
    s = np.ones((len(p), 1)) * skin; s = mix(s, dark, .50 * st(.0, 1.3, n1)); s = mix(s, pale, .34 * st(.4, 1.6, n2)); s = mix(s, rgb("6a6a4e"), .38 * st(.1, 1.3, noise(p, 19, 5))); s = mix(s, dark, .55 * st(.35, -.7, n[:, 1]) * .35)
    belly = np.exp(-((ax / .085) ** 2)) * st(-.02, .05, z) * st(.54, .62, y) * st(.96, .86, y) * (1 - head_); s = mix(s, pale, .60 * belly); s = mix(s, dark, .65 * st(.15, -.35, n[:, 2]) * (1 - head_) * ~arm_ * st(.5, .6, y))
    arm_far = np.where(arm_, st(J[8][0], J[9][0] + .05, ax), 0); s = mix(s, dark, .60 * arm_far); s = mix(s, dark, .50 * st(.36, .05, y))
    red = rgb("a8566a"); s = mix(s, red, .50 * head_ * np.exp(-((q[:, 2] - .185) / .030) ** 2) * (q[:, 1] < .03)); s = mix(s, red, .35 * np.where(arm_, st(J[9][0] + .07, J[9][0] + .13, ax), 0)); s = mix(s, red, .30 * st(.10, .30, cv) * st(.03, .0, np.abs(y - .31) - .03) * 0)
    ear = on("ear"); s = mix(s, rgb("b0606c"), .62 * ear * st(.15, .5, n[:, 2]) * st(.97, .70, ao)); s = mix(s, dark, .55 * ear * st(.1, -.3, n[:, 2]))
    s = mix(s, rgb("5a2f4a"), .75 * np.maximum(on("socket"), np.exp(-(((ax / h - .040) / .030) ** 2 + ((q[:, 1] + .004) / .020) ** 2)) * head_ * (q[:, 2] > .05) * .8)); s = mix(s, rgb("6e3a48"), .6 * on("lip"))
    spots = st(1.0, 1.35, noise(p, 60, 3)) * st(-.2, .5, noise(p, 14, 4)); s = mix(s, dark * .8, .75 * spots * st(.2, -.4, n[:, 2] - head_ * .4))
    s = mix(s, dark * .55, .85 * st(.90, .42, ao)); s = mix(s, s + (1 - s) * .32, .8 * st(.06, .30, cv)); s = mix(s, dark * .7, .55 * st(-.05, -.30, cv)); C = mix(C, s, S); G += S * .05 + on("lip") * .25 + .30 * S * head_ * np.exp(-((q[:, 2] - .185) / .03) ** 2)
    C = mix(C, rgb("120a14"), on("pit")); C = mix(C, mix(rgb("3a0f1c") * np.ones((len(p), 1)), rgb("14060c"), st(.9, .5, ao)), on("gum"))
    # глаз: жёлтый белок светится, узкий зрачок
    for sd in (1, -1):
        e = on("eye") * (np.sign(x) == sd); u, v = (q[:, 0] - sd * .0365) / .0160, (q[:, 1] - .0010) / .0140; r = np.hypot(u, v); c0 = mix(mix(np.ones((len(p), 1)) * np.minimum(rgb(o["eye"]) * 1.0 + .18, 1), rgb(o["eye"]), st(.15, .6, r)), rgb("7a1c10"), st(.9, 1.6, r)); pup = 1 - st(.85, 1.1, np.hypot(u / .24, v / .78)); c0 = mix(c0, rgb("0a0408"), pup); gl = 1 - st(.9, 1.1, np.hypot((u + .30) / .22, (v - .38) / .22)); c0 = mix(c0, np.ones(3), gl); C = mix(C, c0, e); L = np.maximum(L, e * (1 - pup) * (.85 - .5 * st(.6, 1.3, r))); G = np.maximum(G, e * .6)
    def stuff(m, col, lo, hi, g=.15, metal=0.0, f=(60, 60, 60), wear=.6, k=.5):
        nonlocal C, G, M
        w_ = on(m)
        if not w_.any(): return
        t = np.ones((len(p), 1)) * rgb(col); t = mix(t, rgb(lo), k * st(-.2, 1.4, noise(p, f, 5))); t = mix(t, rgb(hi), k * .7 * st(.3, 1.5, noise(p, V(*f) * 1.7, 2))); t = mix(t, rgb(lo) * .7, .8 * st(.92, .45, ao)); t = mix(t, rgb(hi), wear * st(.05, .28, cv)); C = mix(C, t, w_); G = G * (1 - w_) + g * w_; M = M * (1 - w_) + metal * w_
    d = lambda c_, k: "".join("%02x" % int(np.clip(a * k, 0, 1) * 255) for a in rgb(c_))
    stuff("cloth", o["cloth"], d(o["cloth"], .5), d(o["cloth"], 1.5), f=(90, 22, 90)); stuff("cloth2", o["cloth2"], d(o["cloth2"], .5), d(o["cloth2"], 1.45), f=(90, 22, 90)); stuff("leather", "6e4a33", "35221c", "a87a55", .35); stuff("wrap", "b09d7c", "6b5a45", "d8c8a4", f=(40, 160, 40)); stuff("bone", "d9cba6", "8a7452", "f6edcf", .35, f=(30, 30, 30)); stuff("tooth", "e6d69a", "9a7a40", "fff6d0", .5, f=(40, 40, 40), k=.6); stuff("nail", "3a2e33", "191318", "8d7c74", .5)
    stuff("iron", "7c8088", "4a3a38", "c6ccd4", .75, .9, f=(36, 36, 36)); rust = on("iron") * st(.35, 1.1, noise(p, 30, 4)); C = mix(C, rgb("8a4a2a"), .65 * rust); G *= 1 - .6 * rust; M *= 1 - .7 * rust
    stuff("brass", "c08a3c", "6e4620", "f2cf7c", .8, .9); stuff("wood", "6b4a33", "3a281f", "9a7450", f=(90, 90, 14)); stuff("string", "d8cfb8", "8a8068", "fffbe8"); stuff("fur", "5d4a44", "2a2022", "a08a78", .05, f=(70, 30, 70)); stuff("feather", "a03c34", "4a1c20", "e0a080", f=(120, 60, 120))
    gum = on("tooth") * st(.3, 1.2, noise(p, 60, 1)); C = mix(C, rgb("8a5a30"), .35 * gum)
    return np.clip(C, 0, 1), np.clip(np.c_[L, G, M], 0, 1)

# ═════ веса ═════
def chain(t, B, w):
    o = [1 - st(B[0] - w, B[0] + w, t)]
    for i in range(len(B)): o.append(st(B[i] - w, B[i] + w, t) * (1 - st(B[i + 1] - w, B[i + 1] + w, t) if i + 1 < len(B) else 1))
    return o
def weigh(c, p, t, J):
    who = c.who(p); tag = np.array([q[0] for q in c.list])[who]; W = np.zeros((len(p), 25)); x, y, z = p.T; ax = np.abs(x)
    m = tag == "T"; [W.__setitem__((m, k), q[m]) for k, q in zip((0, 1, 2, 3, 4, 5), chain(y, [.645, .75, .86, .955, 1.0], .035))]
    for s, a, l, e in ((1, 6, 14, 22), (-1, 10, 18, 23)):
        g = "+" if s > 0 else "-"; m = tag == "A" + g; [W.__setitem__((m, k), q[m]) for k, q in zip((3, a + 1, a + 2, a + 3), chain(ax, [J[7][0] - .005, J[8][0], J[9][0]], .035))]
        m = tag == "L" + g; q = chain(-y, [-J[14][1], -J[15][1], -.085], .035); toe = st(.045, .085, z) * (y < .08); [W.__setitem__((m, k), v[m]) for k, v in zip((0, l, l + 1, l + 2, l + 3), (q[0], q[1], q[2], q[3] * (1 - toe), q[3] * toe))]
        m = tag == "E" + g; r = st(.02, .09, ax - .085); W[m, 5] = 1 - r[m]; W[m, e] = r[m]
    W[tag == "H", 5] = 1; W[tag == "WR", 13] = 1; W[tag == "WL", 9] = 1
    m = tag == "C"; k = .75 * st(.60, .42, y); q = st(-.05, .05, x); W[m, 0] = 1 - k[m]; W[m, 14] = (k * q)[m]; W[m, 18] = (k * (1 - q))[m]
    import scipy.sparse as sp
    e = np.vstack([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]); A = sp.coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (len(p),) * 2).tocsr(); A = sp.diags(1 / np.maximum(A.sum(1).A1 if hasattr(A.sum(1), "A1") else np.asarray(A.sum(1)).ravel(), 1)) @ A; hard = np.isin(tag, ["H", "WR", "WL"])[:, None]
    for _ in range(8): W = np.where(hard, W, W * .5 + (A @ W) * .5)
    i = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, i, 1); return i, w / w.sum(1, keepdims=True), tag, np.array([q[1] for q in c.list])[who]

def build(nm, out, step=.004, size=2048, tris=26000):
    import skimage.measure as SM, fast_simplification as FS, xatlas, time
    o = WHO[nm]; T0 = time.time(); c, J = figure(nm, o, step); print("лепка %.0f с" % (time.time() - T0), c.n)
    d = c.d.copy(); d[0] = d[-1] = FAR; d[:, 0] = d[:, -1] = FAR; d[:, :, 0] = d[:, :, -1] = FAR; v, t, _, _ = SM.marching_cubes(d, 0); v = v.astype(float) * c.s + c.lo; t = t[:, ::-1]
    v, t = FS.simplify(v.astype(np.float32), t.astype(np.int32), target_count=tris, agg=3); v = v.astype(float); e = step * .9
    for _ in range(2): g = c.grad(v, e); g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9); v -= g * np.clip(c.at(v), -step * .5, step * .5)[:, None] * .7
    nn = c.grad(v, step); nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9); fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (np.einsum('ij,ij->i', fn, nn[t[:, 0]]) > 0).mean() < .5: t = t[:, ::-1]
    bi, bw, tag, mat = weigh(c, v, t, J)
    at = xatlas.Atlas(); big = v.copy(); hd = np.isin(tag, ["H"]); big[hd] = (big[hd] - V(0, 1.06, .155)) * 1.0 + V(0, 1.06, .155); at.add_mesh(big.astype(np.float32), t.astype(np.uint32), nn.astype(np.float32)); co = xatlas.ChartOptions(); co.max_cost = 6.0; co.normal_seam_weight = 1.0; po = xatlas.PackOptions(); po.resolution = size; po.padding = 4; po.bilinear = True; at.generate(co, po); WH = max(at.width, at.height)
    vm, ix, uv = at[0]; uv = uv * V(at.width, at.height) / WH; print("развёртка %.0f с" % (time.time() - T0), len(v), len(t), at.width, at.height, at.chart_count)
    px, pp, pn = raster(v[vm], nn[vm], uv, ix, size); g = c.grad(pp, step); g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9); pp = pp - g * c.at(pp)[:, None]
    ao = np.zeros(len(pp)); tot = 0
    for h, w in ((.006, .8), (.014, 1.), (.028, .9), (.050, .7)): ao += w * np.clip((h - c.at(pp + g * h)) / h, 0, 1); tot += w
    ao = 1 - ao / tot; r = .0065; cv = np.mean([c.at(pp + a * r) for a in np.vstack([np.eye(3), -np.eye(3)])], axis=0) / r
    C, K = paint(c, o, pp, g, ao, cv, J); I = np.zeros((size, size, 3)); Q = np.zeros((size, size, 3)); ok = np.zeros((size, size), bool); I[px[:, 0], px[:, 1]] = C; Q[px[:, 0], px[:, 1]] = K; ok[px[:, 0], px[:, 1]] = True; ii = distance_transform_edt(~ok, return_distances=False, return_indices=True); I, Q = I[ii[0], ii[1]], Q[ii[0], ii[1]]
    os.makedirs(out, exist_ok=True); sv = lambda a, s: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(out, nm + s)); sv(I, "_c.png"); sv(Q, "_m.png")
    low = v[~np.isin(tag, ["WR", "WL"]), 1].min(); H = 1.06 + .11 * o["head"] - low; f = lambda a: (a - V(0, low, 0)) / H; v = f(v); J = [f(a) for a in J]; J += [f(V(s * .085 * o["head"], 1.06 + .008, .145)) for s in (1, -1)] + [J[5]]
    sk = np.isin(mat, ["skin", "ear", "lip", "socket"]).astype(np.float32)[vm]; data = [v[vm].astype('<f4'), nn[vm].astype('<f4'), uv.astype('<f4'), bi[vm].astype('<i4'), bw[vm].astype('<f4'), sk.astype('<f4'), ix[:, ::-1].astype('<i4')]
    open(os.path.join(out, nm + ".bin"), "wb").write(b"".join(np.ascontiguousarray(a).tobytes() for a in data)); json.dump(dict(n=len(vm), t=len(ix), joints=[list(map(float, a)) for a in J]), open(os.path.join(out, nm + ".json"), "w")); print("готово %.0f с" % (time.time() - T0))
if __name__ == "__main__":
    k = dict(a.split("=") for a in sys.argv[3:]); build(sys.argv[1], sys.argv[2], float(k.get("step", .004)), int(k.get("size", 2048)), int(k.get("tris", 26000)))
