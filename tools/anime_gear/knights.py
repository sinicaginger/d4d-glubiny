# Светлые рыцари: стройные латы с золотом, алый плащ до пят, длинный клинок, венец с длинными волосами.
#   python knights.py папка            → kn_laty, kn_ponozhi, kn_plasch, kn_venec, kn_mech .glb
# Наручи, локти, пояс, поножи — те же, что в make.py, но из светлой стали.
import sys, os
import numpy as np
import make, weapons
from kit import *
from clothes import fab, hem, tiles, lump, sleeve, cuffring, T, TW, pi, RS
from make import band_, body_ring, fr, J, C, CUIR, HIPS, MID, common, leather
PEARL = rgb("dfe3ea"); IVORY, SCAR = "f4eee2", "b8121f"
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
steel0 = make.steel
def pearl(m=None, border=5.0, closed=False, base=PEARL, dark=.20): return steel0(m, border, closed, base, dark)
def taken(fn):      # вещь из make.py, собранная, но не записанная
    keep = (Kit.save, Kit.ao, make.steel, make.LEA_D); got = []
    Kit.save = lambda s, p: got.append(s); Kit.ao = lambda s, *a, **k: None; make.steel = pearl
    try: fn()
    finally: Kit.save, Kit.ao, make.steel, _ = keep
    return got[0]
def write(k, far=.07): k.ao(far=far); k.save(os.path.join(OUT, k.name + os.environ.get("TAG", "") + ".glb"))
def leaf(k, node, P, N, wd, tile, trim="gold", r=.0024, keel=.006, out=None, nu=9, sharp=1.0):
    """лист вдоль точек P: N — куда смотрит лицо, wd(v) — полуширина"""
    P = np.asarray(P, float); N = nz(np.asarray(N, float)); D = nz(np.gradient(P, axis=0)); S = nz(np.cross(D, N)); n = len(P); v = np.linspace(0, 1, n)
    w = np.array([wd(x) for x in v]); A = np.array([[P[i] + S[i] * u * w[i] + N[i] * keel * (1 - abs(u)) ** sharp * min(1, w[i] / .012) for u in np.linspace(-1, 1, nu)] for i in range(n)])
    k.shell(node, A, tile, P.mean(0) - N.mean(0) * .2 if out is None else out, .0026, False, r, trim=trim, inner=tile if tile == "gleaf" else "lining"); return A
def GOLDL(w, h, p):      # светлое листовое золото: жилка и перо, без зеркальных полос
    t = T(w, h, p, rgb("f0c864")); c = t.W / 2; d = np.abs(t.u - c); t.mul(1.05 - .18 * (t.u > c)); t.over(rgb("b9812f"), .6 * (1 - st(.25, .5, np.abs((t.v + d * .9) % 5 - 2.5) / 2.5))); t.over(rgb("fff2c0"), 1 - st(.6, 1.4, d)); t.m[..., 0] = .6; t.m[..., 1] = .25; return t.out()
def gold_scroll(t, L, wd=1.2): inlay(t, lines(t, L, wd))

def laty():
    k = taken(make.armor); k.name = "kn_laty"; k.size = 2048
    drop = {"skirt", "skirtin", "tabard", "fauld", "tasset", "pad", "lam", "breast"}
    cut = [i for i, p in enumerate(k.parts) if p[4] in drop or p[0].startswith(("pad", "tas", "skirt")) or (p[0] == "chest" and p[4] in ("gold",)) and abs(p[1][:, 1].mean() - 1.03) < .2 and p[1][:, 1].max() < 1.285]
    k.parts = [p for i, p in enumerate(k.parts) if i not in cut]; [k.tiles.pop(n, None) for n in drop]
    k.tiles["glove"] = (.05, .05, lambda w, h, p: leather(w, h, p, rgb("7d2230"))); k.tiles["leather"] = (.30, .05, lambda w, h, p: leather(w, h, p, rgb("8c1f2c")))
    # кираса
    def breast(t):
        make.m_breast(t); c = t.W / 2
        for s in (-1, 1): gold_scroll(t, [[(c + s * (6 + 92 * q), t.H * (.20 + .60 * (1 - q) ** 1.7)) for q in np.linspace(0, 1, 50)]], 2.2)
    top = lambda th: 1.232 + .034 * np.exp(-((fr(th) - .80) / .32) ** 2) - .062 * np.exp(-((fr(th) - 1.57) / .33) ** 2) + .022 * st(2.2, 2.9, fr(th))
    A = band_(CUIR, top, C(1.035), 14, 56, ridge=.010, rw=.55); k.tile("breast", .72, .215, pearl(breast, 5, True)); k.shell("chest", A, "breast", MID, .004, True, .0034, "tb", inner=None)
    # золотые листья на груди и камень
    k.tile("gleaf", .05, .12, GOLDL)
    for s in (-1, 1):
        for y0, a0, a1, y1, w in ((1.118, .10, .82, 1.205, .017), (1.108, .08, .62, 1.150, .012)):
            q = np.linspace(0, 1, 12); Q = np.array([body_ring(CUIR, y0 + (y1 - y0) * x ** .8, np.array(s * (a0 + (a1 - a0) * x)), .006 + .010 * (1 - min(1, x * 3)) * .6) for x in q]); N = Q - np.array((0, 1, 0)) * Q - np.array((0, 0, .02)); leaf(k, "chest", Q, N, lambda v, w=w: w * np.sin(pi * min(1, v * .93 + .05)) ** .8 + .0005, "gleaf", r=0, keel=.005)
    z = CUIR(1.115)[1] + .014; k.blob("chest", (0, 1.115, z), (.013, .018, .009), "gem"); q = np.linspace(0, TW, 24, endpoint=False); k.tube("chest", np.stack([np.cos(q) * .0145, 1.115 + np.sin(q) * .0195, np.full(24, z + .001)], 1), .0028, "gold", closed=True)
    # платье-туника: белая, разрез спереди, до середины голени; поверх — узкое полотнище с вышивкой
    SK = curve((.28, .205, .165, -.160), (.45, .188, .160, -.155), (.60, .172, .154, -.148), (.74, .158, .144, -.138), (.84, .146, .132, -.126), (.90, .134, .120, -.100), (.96, .112, .114, -.058), (1.0, .101, .113, -.036))
    def cl(t):
        hem(t, ((4, 5.5, "e2b24a"), (11, 1.4, "e2b24a"), (30, 1.2, "e2b24a"))); x = (t.u % 24) - 12; y = t.H - t.v - 20
        t.over(rgb("e2b24a"), 1 - st(.7, 1.4, np.abs(np.hypot(x, y) - 5.4))); t.over(rgb(SCAR), 1 - st(1.6, 2.4, np.abs(x) + np.abs(y)))
        f = np.cos(t.u / t.W * TW * 13); t.mul(1.0 + .07 * f * st(.05, .4, t.v / t.H)); t.over(rgb("b9a9b4"), .35 * st(.25, 1, -f) * st(.05, .5, t.v / t.H)); e = np.minimum(t.u, t.W - t.u); t.over(rgb("e2b24a"), 1 - st(2.4, 3.2, np.abs(e - 2.5)))
    k.tile("sk", .95, .62, fab(IVORY, deco=cl, dark="b7a8b4", lite="ffffff", fold=.5)); k.tile("skin", .1, .1, fab("8c1f2c"))
    th = np.linspace(.42, TW - .42, 110); A = np.array([[body_ring(SK, .965 - .60 * v + .05 * v * np.exp(-((fr(np.array(a)) - .42) / .5) ** 2), np.array(a), .012 * v ** .7 * np.cos(a * 13) + .006 * v * np.sin(a * 5 + 1)) for a in th] for v in np.linspace(0, 1, 20)]); k.shell("skirt", A, "sk", (0, .7, 0), .002, False, 0, "", inner="skin", trim="gold")
    def tab(t):
        e = np.minimum(np.minimum(t.u, t.W - t.u), 99); t.over(rgb("e2b24a"), 1 - st(1.8, 2.6, np.abs(e - 2.6))); t.over(rgb("ffe9a8"), 1 - st(.4, 1, np.abs(e - 7))); c = t.W / 2; L = [[(c, t.H * .10), (c, t.H * .86)]]
        for i, y in enumerate((.18, .29, .40, .51, .62, .73)):
            for s in (-1, 1): L.append(scroll(c + s * 3, t.H * y, 10.5 - i * .7, pi if s > 0 else 0, s if i % 2 else -s, 1.25))
        t.over(rgb("f6cf7a"), lines(t, L, 1.5))
    k.tile("tab", .10, .62, fab(SCAR, deco=tab, dark="6d0a1c", lite="ee4636", fold=.6))
    A = np.array([[body_ring(SK, .962 - (.60 - .10 * abs(u) ** 1.3) * v, np.array(u * (.36 - .06 * v)), .020 + .005 * np.sin(v * 6) * v + .004 * np.sin(u * 4 + v * 3) * v) for u in np.linspace(-1, 1, 9)] for v in np.linspace(0, 1, 18)]); k.shell("skirt", A, "tab", (0, .7, 0), .002, trim="gold", gold=.0016)
    # набедренные листья: длинные, внахлёст
    def mt(t):
        c = t.W / 2; L = [[(c, t.H * .08), (c, t.H * .9)]]
        for i, y in enumerate((.20, .38, .56, .72)):
            for s in (-1, 1): L.append(scroll(c + s * 2.5, t.H * y, 8 - i, pi if s > 0 else 0, -s, 1.3))
        gold_scroll(t, L, 1.1)
    k.tile("tl", .10, .30, pearl(mt, 4)); s0 = len(k.parts)
    for c, y0, L, w, o in ((2.15, .955, .25, .050, .016), (1.05, .955, .25, .050, .018), (1.58, .958, .34, .054, .027)):
        v = np.linspace(0, 1, 16); Q = np.array([body_ring(SK, y0 - L * x, np.array(c), o + .012 * x) for x in v]); N = np.array([(np.sin(c), .10, np.cos(c))] * 16); leaf(k, "tas.L", Q, N, lambda x, w=w: w * (.62 + .38 * np.sin(pi * min(x * 1.15, 1) * .5)) * (1 - st(.45, 1.0, x) ** 1.6) + .0006, "tl", r=.0026, keel=.008)
    # наплечники: три острых листа внахлёст и крыло вверх
    def mp(t):
        c = t.W / 2; L = []
        for s in (-1, 1): L += [scroll(c + s * 12, t.H * .45, 11, pi if s > 0 else 0, s, 1.35), scroll(c + s * 36, t.H * .42, 9, pi if s > 0 else 0, -s, 1.3)]
        gold_scroll(t, L, 1.2)
    k.tile("pd", .24, .13, pearl(mp, 4)); s1 = len(k.parts); c = np.array((.100, 1.238, -.003))
    for g, e0, tip, F in ((.86, -.10, .070, 1.30), (.96, .30, .062, 1.60), (1.08, 1.42, .050, 1.90)):
        def f_(v, f, g=g, e0=e0, tip=tip, F=F):
            low = e0 - (1.00 if e0 < 1 else 1.30) * v; pk = tip * v ** 1.5 * np.clip(1 - abs(f) / (F * .75), 0, 1) ** 1.4; r = g + .12 * v ** 2
            return c + np.array((.066 * r * np.cos(low) * np.cos(f) + pk * .55, .064 * r * np.sin(low) - pk * .55, .074 * r * np.cos(low) * np.sin(f)))
        k.shell("pad.L", np.array([[f_(v, f) for f in np.linspace(-F, F, 27)] for v in np.linspace(0, 1, 10)]), "pd", c, .0036, False, .0036)
    for L, a, w, z in ((.118, 1.02, .021, -.012), (.090, .78, .017, .004), (.064, .52, .013, .018)):      # перья
        q = np.linspace(0, 1, 14); Q = np.stack([.135 + np.cos(a) * L * q + .020 * q ** 2, 1.268 + np.sin(a) * L * q + .012 * np.sin(q * pi), z - .014 * q], 1); leaf(k, "pad.L", Q, [(-.10, .0, 1)] * 14, lambda v, w=w: w * np.sin(pi * (v * .90 + .08)) ** .7 + .0004, "gleaf", r=0, keel=.005)
    k.blob("pad.L", (.142, 1.270, .030), (.013, .013, .009), "gem"); q = np.linspace(0, TW, 20, endpoint=False); k.tube("pad.L", np.stack([.142 + np.cos(q) * .0145, 1.270 + np.sin(q) * .0145, np.full(20, .031)], 1), .0026, "gold", closed=True)
    k.turn(s1, rot((0, 0, 1), np.radians(41)), J["shoulder"])
    k.tile("sl", .30, .36, fab(IVORY, deco=lambda t: hem(t, ((8, 5, "e2b24a"), (15, 1.4, "e2b24a"))), dark="b7a8b4", lite="ffffff", fold=.7)); A = sleeve(k, "sl", .66, .050, .046, .010, inner="skin", th=.002, crease=.003)
    k.mirror(s0); write(k)

def ponozhi(): k = taken(make.greaves); k.name = "kn_ponozhi"; write(k)

def plasch():
    k = Kit("kn_plasch", 1500, 2048); common(k)
    def d(t):
        hem(t, ((6, 9, "e2b24a"), (6, 2.4, "8c0f1c"), (15, 1.6, "e2b24a"), (52, 1.6, "e2b24a"))); e = np.minimum(t.u, t.W - t.u); t.over(rgb("e2b24a"), 1 - st(3.0, 3.8, np.abs(e - 3.4))); L = []
        for i in range(int(t.W // 34)):
            x = 17 + i * 34; y = t.H - 34; L += [scroll(x, y, 11, 0, 1, 1.3), scroll(x, y, 11, pi, 1, 1.3)]
        t.over(rgb("f0c566"), lines(t, L, 1.7)); f = np.cos((t.u / t.W * 2 - 1) * pi * 6.5); t.over(rgb("5c0718"), .55 * st(.1, 1, -f) * st(.02, .35, t.v / t.H)); t.over(rgb("f04a38"), .35 * st(.35, 1, f) * st(.05, .4, t.v / t.H))
    k.tile("cl", .80, 1.20, fab(SCAR, deco=d, dark="5a0718", lite="d92a28", fold=.9)); k.tile("in", .30, .30, fab("7c1026", dark="45061a", fold=.5))
    W = curve((0, .118), (.10, .140), (.30, .170), (.6, .225), (1, .300)); D = curve((0, .060), (.08, .092), (.25, .112), (.42, .168), (.6, .212), (1, .240)); R = []
    for v in np.linspace(0, 1, 40):
        y = 1.288 - 1.215 * v; F = .95 + .55 * v ** .7; row = []
        for u in np.linspace(-1, 1, 105):
            f = u * F; am = .003 + .019 * v ** .9; fo = np.cos(u * pi * 6.5 + .35 * np.sin(u * 7)) * am; row.append(((W(v)[0] + fo) * np.sin(f) / np.sin(min(F, pi / 2)), y + .016 * v * np.cos(u * pi * 6.5) - .03 * v * (1 - abs(u)) + .020 * (1 - v) ** 6 * (1 - abs(u) ** 2), -.018 - (D(v)[0] + fo) * np.cos(f) ** .8 if np.cos(f) > 0 else -.018))
        R.append(row)
    k.shell("mantle", np.array(R), "cl", (0, .8, .15), .0035, False, 0, "", inner="in", trim="gold")
    # ворот-стойка и фибулы с цепью
    a = np.linspace(.95, TW - .95, 40); A = np.array([[(.066 * (1 + .35 * v) * np.sin(t), 1.285 + (.052 + .010 * np.cos(t) * -1) * v, -.010 + .066 * (1 + .30 * v) * np.cos(t)) for t in a] for v in np.linspace(1, 0, 7)]); k.tile("co", .40, .07, fab(SCAR, deco=lambda t: (hem(t, ((4, 3, "e2b24a"),), False)), dark="6d0a1c", lite="e83a30", fold=.3)); k.shell("mantle", A, "co", (0, 1.30, -.01), .003, inner="in", trim="gold", gold=.002)
    for y, sg in ((1.175, .02), (1.150, .034)): q = np.linspace(-1, 1, 24); k.tube("chest", np.stack([q * .070, y + .075 * q ** 2, np.array([body_ring(CUIR, min(y + .075 * x * x, 1.25), np.array(x * .62), .012)[2] for x in q])], 1), .0024, "gold", n=6)
    for s in (-1, 1):
        o = np.array((s * .074, 1.248, .062)); k.blob("chest", o, (.017, .017, .008), "gold"); k.blob("chest", o + (0, 0, .006), (.010, .010, .007), "gem")
    write(k, .10)

HAIR = os.environ.get("HAIR", "f0dcA4")
MAN = bool(os.environ.get("MAN"))      # у мужчин пряди не лежат на груди
def venec():
    k = Kit("kn_venec", 1900, 1024); common(k); cy, top = 1.462, 1.606
    def hairt(w, h, p):
        t = T(w, h, p, rgb(HAIR)); n = noise(h, w, 60, 1.6); m = noise(h, w, 90, 5); t.over(rgb(HAIR) * np.array([.72, .62, .58]), .55 * st(.1, 1.6, -n - .5 * m)); t.over(np.minimum(rgb(HAIR) * 1.2 + .05, 1), .5 * st(.3, 1.6, n)); t.m[..., 0] = .2; return t.out()
    k.tile("hair", .05, .42, hairt); r = RS(3)
    def lock(pts, w, th=.006):
        q = np.linspace(0, 1, 26); from_ = np.array(pts, float); Q = PchipInterpolator(np.linspace(0, 1, len(from_)), from_)(q); N = nz(Q * (1, 0, 1) - (0, 0, .02)); D = nz(np.gradient(Q, axis=0)); S = nz(np.cross(D, N)); ww = w * np.minimum(1, (q * 6 + .3)) * (1 - q ** 3.2) ** .9 + .0004; a = np.linspace(0, TW, 9)[:-1]
        k.grid("mane", np.array([[Q[i] + S[i] * ww[i] * np.cos(x) + N[i] * th * (ww[i] / w) * np.sin(x) for x in a] for i in range(26)]), "hair", Q.mean(0) - (0, 0, 0), True, uv=None)
    for lay_, (n, rr, lo) in enumerate(((15, .0, 0.86), (13, .010, .93))):
        for i in range(n):
            u = (i + .5 * lay_) / (n - 1) * 2 - 1
            if abs(u) > 1: continue
            a = pi + u * 1.45; x, z = np.sin(a), np.cos(a); b = lo + .10 * u * u + r.rand() * .05; j = r.normal(0, .006, 3)
            lock([(x * .088, 1.49, z * .105 - .012), (x * (.105 + rr), 1.42, z * (.118 + rr) - .010), (x * .104 + j[0], 1.30, -.125 + z * (.100 + rr)), (x * .112 + j[1], 1.14, -.215 + z * (.088 + rr)), (x * .105 + j[2], b + .08, -.262 + z * (.088 + rr)), (x * .085 + j[0], b, -.285 + z * (.085 + rr))], .017)
    for s in (-1, 1) if not MAN else ():
        for x, z, b, w in ((.100, .030, 1.02, .0115), (.090, .058, 1.07, .0085)): lock([(s * .100, 1.47, z * .8), (s * (x + .010), 1.40, z), (s * x, 1.31, z + .040), (s * (x - .018), 1.20, z + .090), (s * (x - .020), b + .05, z + .093), (s * (x - .012), b, z + .088)], w)
    def pt(y, a, off=0.0): q = np.clip((y - cy) / (top - cy), 0, 1); r_ = (1 - q ** 2.15) ** .5; z = np.cos(a); return np.stack([(.1235 * r_ + off) * np.sin(a), y * np.ones_like(a), np.where(z > 0, .139 * r_ + off, .157 * r_ + off) * z - .006], -1)
    a = np.linspace(-pi, pi, 72, endpoint=False); f = np.abs(a); y = 1.528 - .020 * np.exp(-(f / .30) ** 2) + .010 * st(.6, 2.2, f); k.tube("mane", pt(y, a, .019), .0036, "gold", closed=True, n=7); k.tube("mane", pt(y + .008 + .004 * np.cos(a * 12), a, .019), .0016, "gold", closed=True, n=5)
    k.tile("gleaf", .05, .12, GOLDL); o = pt(np.array([1.510]), np.array([0.0]), .025)[0]; k.blob("mane", o, (.0085, .0125, .006), "gem"); q = np.linspace(0, TW, 20, endpoint=False); k.tube("mane", o + np.stack([np.cos(q) * .0098, np.sin(q) * .0140, q * 0], 1), .0020, "gold", closed=True)
    for s in (-1, 1):
        for a0, a1, h, w in ((.10, .62, .034, .0070), (.09, .46, .046, .0060)): x = np.linspace(0, 1, 10); ang = s * (a0 + (a1 - a0) * x); Q = pt(1.516 + h * x ** .8, ang, .023); leaf(k, "mane", Q, Q - np.array((0, 1.45, 0)), lambda v, w=w: w * np.sin(pi * (v * .9 + .07)) ** .8 + .0003, "gleaf", r=0, keel=.003)
        for L, el, w in ((.085, .95, .013), (.072, .62, .011), (.056, .30, .009)): x = np.linspace(0, 1, 12); b = pt(np.array([1.525]), np.array([s * 1.25]), .022)[0]; Q = b + np.stack([s * .012 * x, np.sin(el) * L * x, -np.cos(el) * L * x], 1); leaf(k, "mane", Q, [(s, .1, .1)] * 12, lambda v, w=w: w * np.sin(pi * (v * .9 + .08)) ** .7 + .0003, "gleaf", r=0, keel=.004)
    write(k, .05)

def mech():
    from weapons import new, bladep, hilt, guard, bl, wd, B, done
    k = new("kn_mech"); k.tile("b", .066, .62, bladep(full=2.6, ew=.34, eng=.55)); hilt(k, -.125, .060, .0118, "gripb"); n = 40; y = np.linspace(.085, 1.02, n); bl(k, np.stack([np.zeros(n), y], 1), wd(n, (0, .020), (.06, .0165), (.30, .0160), (.62, .0205), (.86, .0165), (.96, .007), (1, .0002)), "b", .0052)
    guard(k, .078, .110, .046, .0080, arms=3); k.tube(B, [(0, .08, 0), (0, .15, .0062), (0, .21, .0045)], [.012, .007, .0008], "gold", flat=.5, up=(0, 0, 1)); k.blob(B, (0, .078, 0), (.010, .013, .017), "gem"); weapons.OUT = OUT
    k.ao(far=.04); k.save(os.path.join(OUT, "kn_mech.glb"))
ALL = {"laty": laty, "ponozhi": ponozhi, "plasch": plasch, "venec": venec, "mech": mech}
if __name__ == "__main__":
    for n in sys.argv[2:] or ALL: ALL[n]()
