# Светлый наряд для героя: тонкая кираса-лепесток, шёлковые полы, лёгкий алый плащ, высокие сапоги, изящный клинок.
#   python elven.py [lt_zarya_laty lt_zarya_plashch lt_zarya_sapogi lt_zarya_klinok]   → models/anime_gear/*.glb
import sys, os
import numpy as np
import weapons
from kit import *
from clothes import fab, hem, lump, sleeve, coat, boot, sole, cuffring, at, T, TW, pi, BODY, SHR
from make import band_, body_ring, fr, J, C, CUIR
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models", "anime_gear")
SILK, PEARL, PALE, SCAR = "f6f2ee", rgb("e6eaf2"), "cfa65c", "9c1a2a"
UNDER = "a9b9d8"      # поддёвка: дымчато-голубая, чтобы сталь читалась
def leaf(k, node, P, N, wd, tile, trim="gold", r=.0024, keel=.006, out=None, nu=9, sharp=1.0):
    """лист вдоль точек P: N — куда смотрит лицо, wd(v) — полуширина"""
    P = np.asarray(P, float); N = nz(np.asarray(N, float)); D = nz(np.gradient(P, axis=0)); S = nz(np.cross(D, N)); n = len(P); v = np.linspace(0, 1, n)
    w = np.array([wd(x) for x in v]); A = np.array([[P[i] + S[i] * u * w[i] + N[i] * keel * (1 - abs(u)) ** sharp * min(1, w[i] / .012) for u in np.linspace(-1, 1, nu)] for i in range(n)])
    k.shell(node, A, tile, P.mean(0) - N.mean(0) * .2 if out is None else out, .0026, False, r, trim=trim, inner="lining"); return A
def new(n, size=2048):
    k = Kit(n, 1500, size, jpg=True); k.tile("gold", .10, .03, palegold); k.tile("gem", .05, .03, P.gem); k.tile("lining", .05, .05, fab("cfc8d2")); k.tile("dark", .05, .05, fab("cfc8d2")); return k
def palegold(w, h, p): t = T(w, h, p, rgb(PALE)); t.mul(1 + .08 * np.cos(t.v / t.H * TW)); t.m[..., 0] = .7; t.m[..., 1] = .35; return t.out()
def write(k, far=.06): k.ao(far=far); k.save(os.path.join(OUT, k.name + ".glb"))
def smooth(m=None, c=rgb("cfd6e6")):      # гладкая светлая сталь: мягкий перелив, без заклёпок и каймы
    def f(w, h, p):
        t = T(w, h, p, c); a = t.v / t.H; t.mul(1.05 - .13 * st(.3, 1, a)); t.over(rgb("c9d2e6"), .35 * st(.5, 1, a)); t.m[..., 0] = .8; t.m[..., 1] = .65
        if m: m(t)
        return t.out()
    return f
def thin(t, L, wd=.9, c=PALE): t.over(rgb(c), .9 * lines(t, L, wd))

def lt_zarya_laty():
    k = new("lt_zarya_laty"); k.tile("s", .74, .46, fab(UNDER, fold=.06, dark="8492b8", lite="c8d4ea")); k.tile("sl", .28, .52, fab(UNDER, fold=.10, dark="8492b8", lite="c8d4ea", deco=lambda t: hem(t, ((5, 2.2, PALE),))))
    coat(k, "s", .935, .0035, neck=1.306, nv=16, nu=44, trim="gold", inner="dark")
    # кираса: вырез сердцем, низ мысом
    top = lambda th: 1.196 + .026 * np.exp(-((fr(th) - .55) / .34) ** 2) - .040 * np.exp(-((fr(th) - 1.57) / .42) ** 2) + .030 * st(2.1, 3.0, fr(th))
    bot = lambda th: 1.010 - .052 * np.clip(1 - fr(th) / .95, 0, 1) ** 1.25 - .022 * np.clip(1 - (pi - fr(th)) / .8, 0, 1)
    def m(t):
        c = t.W / 2; L = []
        for s in (-1, 1):
            q = np.linspace(0, 1, 60); L += [[(c + s * (2 + 74 * x ** 1.3), t.H * (.90 - .72 * x ** .62)) for x in q], [(c + s * (2 + 50 * x ** 1.2), t.H * (.90 - .46 * x ** .6)) for x in q[:52]], scroll(c + s * 60, t.H * .36, 6, pi if s > 0 else 0, s, 1.1)]
        thin(t, L, 1.7); d = np.abs(t.u - c); t.over(rgb("ffffff"), .5 * np.exp(-(d / 2.5) ** 2))
    k.tile("br", .72, .22, smooth(m)); A = band_(CUIR, top, bot, 12, 48, .0055, ridge=.006, rw=.5); k.shell("chest", A, "br", (0, 1.1, .03), .003, True, .0024, "tb", inner=None)
    z = body_ring(CUIR, 1.190, np.array(0.0), .012); k.blob("chest", z, (.0055, .0095, .005), "gem"); k.tube("chest", z + np.stack([np.cos(q := np.linspace(0, TW, 20, endpoint=False)) * .0068, np.sin(q) * .0108, q * 0], 1), .0012, "gold", closed=True)
    a = np.linspace(-pi, pi, 72, endpoint=False); k.tile("sash", .60, .05, fab(SILK, deco=lambda t: (hem(t, ((3, 1.6, PALE),)), hem(t, ((3, 1.6, PALE),), False)), dark="beb7cc", lite="ffffff", fold=.03)); yy = .982 - .020 * np.exp(-(a / .7) ** 2)
    k.shell("hips", np.array([at(yy - .044 * v, a, .0175 + .003 * np.sin(v * pi)) for v in np.linspace(0, 1, 6)]), "sash", (0, .96, .03), .002, True, 0, "", inner=None, trim="gold")
    # тонкая цепочка-пояс
    a = np.linspace(-pi, pi, 60, endpoint=False); y = .964 - .024 * np.exp(-(a / .8) ** 2)
    k.tube("hips", np.array([at(y[i], a[i], .0225) for i in range(60)]), .0020, "gold", closed=True); o = at(.940, 0, .026); k.blob("hips", o, (.0055, .0085, .005), "gem")
    # наплечник: два узких листа по руке
    def mp(t):
        c = t.W / 2; thin(t, [[(c, t.H * .06), (c, t.H * .94)]] + [[(c + s * t.W * .30 * np.sin(x * pi), t.H * (.08 + .82 * x)) for x in np.linspace(0, 1, 40)] for s in (-1, 1)], 1.5)
    k.tile("pd", .15, .15, smooth(mp)); s0 = len(k.parts); c0 = np.array((.094, 1.236, -.004))
    for r, L, F, off in ((.049, .128, 1.15, .000), (.053, .088, 1.45, .006)):      # лист лежит сверху на руке, остриё к локтю
        R = []
        for v in np.linspace(0, 1, 16):
            f = np.linspace(-1, 1, 21) * F * (1 - v ** 2.6) ** .75 + np.linspace(-1e-3, 1e-3, 21); x = -.030 + (L + .030) * v; rr = (r + off) * np.sqrt(np.clip(1 - np.clip((.022 - x) / .060, 0, 1) ** 2, .05, 1)) - .004 * v; lift = .010 * v ** 3
            R.append(np.stack([c0[0] + x * np.ones(21), c0[1] + (rr + lift + .003 * np.exp(-(f / .18) ** 2)) * np.cos(f), c0[2] + rr * 1.06 * np.sin(f)], 1))
        k.shell("sleeve.L", np.array(R), "pd", c0, .0026, False, .0022)
    # рукав и наруч листом
    A = sleeve(k, "sl", .95, .044, .029, .002, u0=-.62, bell=.006, th=.0018, crease=.0015, n=18, m=20); E0, H = np.array(J["elbow"]), np.array(J["hand"])
    def ma(t): c = t.W / 2; thin(t, [[(c, t.H * .05), (c, t.H * .97)]] + [[(c + s * 9 * np.sin(x * pi), t.H * (.12 + .76 * x)) for x in np.linspace(0, 1, 40)] for s in (-1, 1)], 1.5)
    k.tile("vb", .20, .20, smooth(ma)); R = []
    for v in np.linspace(0, 1, 14):
        f = np.linspace(-pi * .80, pi * .80, 27); g = np.clip(1 - np.abs(f) / (pi * .8), 0, 1); t_ = (.22 - .16 * g ** 1.6) * (1 - v) + (.84 + .12 * g ** 2) * v; rr = .0405 - .0095 * t_ + .0015 * np.exp(-(f / .2) ** 2); R.append(E0 + (H - E0) * t_[:, None] + np.stack([0 * f, rr * np.cos(f), rr * np.sin(f)], 1))
    k.shell("forearm.L", np.array(R), "vb", (E0 + H) / 2, .0022, False, .0020, inner=None); k.mirror(s0)
    # шёлковые полы: сзади длинные, спереди лепестки короче
    SK = curve((.20, .205, .150, -.170), (.45, .172, .138, -.155), (.60, .156, .130, -.145), (.74, .143, .120, -.130), (.84, .134, .110, -.114), (.90, .125, .106, -.094), (.96, .107, .108, -.055), (1.0, .096, .108, -.034))
    def ds(t):
        t.over(rgb("dfe6f6"), .55 * st(.25, .95, t.v / t.H)); e = np.minimum(np.minimum(t.u, t.W - t.u), 99); hem(t, ((4, 2.2, PALE), (10, 1.2, PALE))); t.over(rgb(PALE), 1 - st(1.0, 1.7, np.abs(e - 3)))
    k.tile("bk", .60, .70, fab(SILK, deco=ds, dark="beb7cc", lite="ffffff", fold=.05)); k.tile("pt", .24, .48, fab(SILK, deco=ds, dark="beb7cc", lite="ffffff", fold=.05))
    def panel(tile, c, wd, y0, L, o, nf, am, tip, nu=29, top=.80):
        R = []
        for v in np.linspace(0, 1, 18):
            u = np.linspace(-1, 1, nu); th = c + u * wd * (top + (1 - top) * v); yy = y0 - L * v * (1 - tip * np.abs(u) ** 1.7 * v); R.append(np.array([body_ring(SK, yy[i], np.array(th[i]), o + am * v ** .8 * np.cos(u[i] * pi * nf + .4)) for i in range(nu)]))
        k.shell("skirt", np.array(R), tile, (0, .7, 0), .0016, trim="gold", inner="lining")
    panel("bk", pi, 1.50, .962, .70, .004, 5.5, .012, .30, 69)
    for s in (-1, 1): panel("pt", s * 1.04, .66, .962, .44, .011, 2.5, .007, .38, top=1.0); 
    k.tile("fr", .10, .50, fab(SILK, deco=lambda t: (ds(t), thin(t, [[(t.W / 2, t.H * .30), (t.W / 2, t.H * .86)]] + [scroll(t.W / 2 + s * 3, t.H * y, 7, pi if s > 0 else 0, -s, 1.2) for y in (.52, .64, .76) for s in (-1, 1)], 1.5)), dark="beb7cc", lite="ffffff", fold=.03)); panel("fr", 0, .42, .955, .46, .017, .8, .003, .30, 17, top=1.35)
    # малый лист на бедре
    k.tile("tl", .08, .17, smooth(mp)); s0 = len(k.parts); v = np.linspace(0, 1, 14); c = 1.45; Q = np.array([body_ring(SK, .958 - .155 * x, np.array(c), .018 + .006 * x) for x in v]); leaf(k, "tas.L", Q, [(np.sin(c), .1, np.cos(c))] * 14, lambda x: .036 * np.sin(pi * (.22 + .78 * x)) ** .8 + .0005, "tl", r=.0014, keel=.006); k.mirror(s0); write(k)

def lt_zarya_plashch():
    k = new("lt_zarya_plashch")
    def d(t): hem(t, ((6, 2.6, PALE), (13, 1.3, PALE))); e = np.minimum(t.u, t.W - t.u); t.over(rgb(PALE), 1 - st(1.2, 1.9, np.abs(e - 3.4))); f = np.cos((t.u / t.W * 2 - 1) * pi * 8.5); t.over(rgb("6e1024"), .40 * st(.0, 1, -f) * st(.0, .3, t.v / t.H)); t.over(rgb("c44450"), .40 * st(.3, 1, f) * st(.0, .4, t.v / t.H)); t.over(rgb("c44450"), .25 * st(.6, 1, t.v / t.H))
    k.tile("cl", .62, 1.18, fab(SCAR, deco=d, dark="74122a", lite="bb3440", fold=.12)); k.tile("in", .2, .2, fab("8a2036", fold=.4)); W = curve((0, .096), (.12, .108), (.35, .130), (.6, .165), (1, .225)); D = curve((0, .066), (.08, .086), (.22, .098), (.42, .140), (.6, .172), (1, .215)); R = []
    for v in np.linspace(0, 1, 30):
        F = .92 + .40 * v ** .8; row = []
        for u in np.linspace(-1, 1, 93):
            f = u * F; fo = (np.cos(u * pi * 8.5 + .5 * np.sin(u * 6 + v * 1.5)) * (.0025 + .013 * v ** .8)); y = 1.276 + .006 * np.exp(-((abs(u) - .6) / .25) ** 2) - .045 * abs(u) ** 7 * (1 - v) ** 3 - (1.17 - .16 * np.exp(-(u / .10) ** 2) - .12 * abs(u) ** 3) * v; row.append(((W(v)[0] + fo) * np.sin(f) / np.sin(min(F, pi / 2)), y, -.016 - (D(v)[0] + fo) * max(np.cos(f), 0) ** .85 - .03 * v ** 3))
        R.append(row)
    k.shell("mantle", np.array(R), "cl", (0, .8, .15), .002, False, 0, "", inner="in", trim="gold")
    for s in (-1, 1):      # застёжка-листок и лента через ключицу
        x = np.linspace(0, 1, 10); Q = np.array([at(1.252 - .030 * q, s * (.95 - .55 * q), .012) for q in x]); leaf(k, "chest", Q, Q - np.array((0, 1.24, 0)), lambda v: .0095 * np.sin(pi * (v * .9 + .07)) ** .8 + .0004, "gold", r=0, keel=.003)
        q = np.linspace(0, 1, 16); k.tube("chest", np.array([at(1.256 + .024 * x_, s * (.95 + .9 * x_), .010) for x_ in q]), .0030, "cl", n=6)
    k.tube("chest", np.array([at(1.222 - .022 * (1 - (x / .40) ** 2), x, .013) for x in np.linspace(-.40, .40, 24)]), .0013, "gold"); write(k, .09)

def lt_zarya_sapogi():
    k = new("lt_zarya_sapogi", 1024); k.tile("b", .30, .62, fab("e9e6ee", deco=lambda t: thin(t, [[(t.W / 2 + s * 11 * np.sin(x * pi), t.H * (.03 + .50 * x)) for x in np.linspace(0, 1, 50)] for s in (-1, 1)], 1.6), fold=.08, dark="c9c4d6", lite="ffffff")); k.tile("so", .5, .02, fab("8a7468", "leather"))
    A = boot(k, "b", .450, .002, .90, .004, .0025, toelen=.014, crease=.0012, dy=lambda a: .062 * np.clip(1 - np.abs(a) / 1.0, 0, 1) ** 1.3 - .020 * st(1.8, 3, np.abs(a))); k.tube("boot.L", A[0], .0028, "gold", closed=True); sole(k, "so", .008, toe=.90, toelen=.014, tip=.004, off=.002); k.mirror(0); write(k)

def lt_zarya_klinok():
    from weapons import new as wn, bl, wd, bladep, hilt, ring, sp, B
    k = wn("lt_zarya_klinok"); k.tiles["gold"] = (.10, .03, palegold); k.tile("gp", .09, .13, weapons.wrap("efe8ea", PALE, 8)); k.tile("b", .040, .62, bladep(c="d3dcea", full=1.0, ew=.40)); n = 44; q = np.linspace(0, 1, n); y = .070 + .90 * q; x = .030 * np.sin(q * pi) - .020 * q ** 2
    hilt(k, -.085, .052, .0098, "gp", pom=None, gem=None); k.blob(B, (0, -.098, 0), (.0085, .016, .0080), "gold"); k.blob(B, (0, -.100, 0), (.0050, .008, .0092), "gem")
    bl(k, np.stack([x, y], 1), wd(n, (0, .0120), (.10, .0098), (.45, .0112), (.75, .0120), (.93, .0062), (1, .0002)), "b", .0040); k.blob(B, (0, .060, 0), (.012, .014, .010), "gold", p=.9)
    for s in (-1, 1): k.tube(B, sp([(0, .058, 0), (s * .026, .054, 0), (s * .050, .068, 0), (s * .062, .098, 0)], 18), .0046 * (1 - np.linspace(0, 1, 18) ** 2) ** .7 + .0006, "gold", n=8); k.tube(B, sp([(0, .062, 0), (s * .014, .082, 0), (s * .013, .112, 0), (s * .002, .140, 0)], 14), .0026 * (1 - np.linspace(0, 1, 14) ** 2) ** .7 + .0005, "gold", n=7)
    k.tiles = {n_: v for n_, v in k.tiles.items() if n_ in {p[4] for p in k.parts}}; k.ao(far=.04); k.save(os.path.join(OUT, "lt_zarya_klinok.glb"))
ALL = {f.__name__: f for f in (lt_zarya_laty, lt_zarya_plashch, lt_zarya_sapogi, lt_zarya_klinok)}
if __name__ == "__main__":
    for n in sys.argv[1:] or ALL: ALL[n]()
