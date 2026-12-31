# Одежда, шапки и обувь: мягкие вещи поверх героя. Узлы: coat — туловище и полы, cape — накидка, sleeve.L — рукав, boot.L — сапог, head — на голове.
from kit import *
from make import band_, body_ring, fan, fr, J, C, CUIR, HIPS, MID, OUT, leather
pi = np.pi; TW = 2 * pi
RS = np.random.RandomState
# тело с запасом под ткань: полширины, перед, спина
BODY = curve((.30, .150, .110, -.120), (.45, .150, .108, -.118), (.60, .148, .100, -.108), (.70, .145, .092, -.100), (.76, .142, .084, -.090), (.82, .140, .080, -.084), (.88, .132, .087, -.086), (.94, .114, .102, -.074), (1.0, .098, .108, -.044), (1.06, .090, .112, -.032), (1.12, .100, .119, -.048), (1.18, .110, .114, -.064), (1.22, .108, .092, -.068), (1.25, .092, .072, -.066), (1.275, .068, .056, -.060), (1.30, .054, .046, -.056), (1.33, .049, .040, -.058), (1.36, .050, .042, -.060))
SHR, ELB, HND = (np.array(J[k]) for k in ("shoulder", "elbow", "hand"))
def lump(shape, seed, *sg):       # мягкие неровности для меха и складок, −1…1
    n = gaussian_filter(RS(seed).rand(*shape), sg, mode="wrap"); n -= n.mean(); return n / (np.abs(n).max() + 1e-9)

# ───── ткани ─────
def fab(c, kind="cloth", deco=None, dark=None, lite=None, fold=1.0, seed=1):
    c = rgb(c) if isinstance(c, str) else c; dark = c * np.array([.55, .46, .60]) if dark is None else rgb(dark); lite = np.minimum(c * 1.25 + .06, 1) if lite is None else rgb(lite)
    def f(w, h, p):
        t = T(w, h, p, c); k = p / 1000
        if kind == "fur":
            a = noise(h, w, 5 * k, 2.6 * k); b = noise(h, w, 4 * k, 1.1 * k); z = np.abs(((t.v + 5 * np.abs(((t.u + 3 * a) % 9) - 4.5) / 4.5) % 8) - 4) / 4
            t.c = mix(mix(dark, c, st(-1.2, .3, a + .5 * b)), lite, st(.2, 1.6, a * .6 + b * .7)); t.mul(.90 + .16 * z); 
        elif kind == "suede": a = noise(h, w, 34 * k, 13 * k) * fold; t.mul(1 + .025 * noise(h, w, 1, 1) + .03 * noise(h, w, 5, 5)); t.over(dark, .42 * st(.1, 1.9, -a)); t.over(lite, .32 * st(.4, 1.9, a))
        elif kind == "calf": a = noise(h, w, 30 * k, 14 * k) * fold; t.mul(1 + .02 * noise(h, w, 1, 1) + .04 * noise(h, w, 5, 5)); t.over(dark, .34 * st(.2, 1.9, -a)); t.over(lite, .30 * st(.5, 1.9, a)); t.m[..., 0] = .38
        elif kind == "leather": t.leather(1.1, .32); a = noise(h, w, 30 * k, 12 * k) * fold; t.over(dark, .35 * st(.3, 2, -a)); t.over(lite, .30 * st(.5, 2, a))
        elif kind == "rubber": a = noise(h, w, 34 * k, 11 * k) * fold; t.over(dark, .45 * st(.2, 1.8, -a)); t.over(lite, .75 * st(1.0, 1.5, a)); t.m[..., 0] = .6
        elif kind == "steel": o = steel(None, 0, True, base=c)(w, h, p); t.c, t.m = o[0], o[1]
        else: t.cloth(1.0); a = noise(h, w, 38 * k, 10 * k) * fold; t.over(dark, .50 * st(.1, 1.9, -a)); t.over(lite, .40 * st(.4, 1.9, a))
        if deco: deco(t)
        o = t.out(); return o[0], o[1], np.full((h, w), 1.0 if kind in ("cloth", "fur") else 0.0)
    return f
def hem(t, bands, down=True):       # полосы вдоль края: (от края, толщина, цвет)
    y = t.H - t.v if down else t.v
    for q, wd, c in bands: t.over(rgb(c) if isinstance(c, str) else c, 1 - st(wd / 2, wd / 2 + .7, np.abs(y - q)))
def seamv(t, at, thr="e9cf9a", gap=2.6):
    d = np.abs(t.u - at); t.seam(d, 0); t.stitch(d, t.v, gap, rgb(thr))
def tiles(k):
    k.tile("lining", .05, .05, lambda w, h, p: leather(w, h, p, rgb("3a2a2c")))
    k.tile("gold", .10, .05, P.gold); k.tile("silver", .10, .05, P.steel); k.tile("gem", .05, .03, P.gem); k.tile("leather", .30, .05, P.strap); k.tile("dark", .05, .05, lambda w, h, p: leather(w, h, p, rgb("2c2226")))
def new(n, size=1024): k = Kit(n, 1500, size, jpg=True); tiles(k); return k
def done(k, far=.07): k.ao(far=far); k.save(os.path.join(OUT, k.name + ".glb"))

# ───── заготовки ─────
def coat(k, tile, bot, off=.004, neck=1.292, flare=.0, folds=.0, nf=9, nv=30, nu=60, wav=None, rough=0.0, th=.003, top=None, fur=0, node="coat", inner="dark", trim=None):
    a = np.linspace(-pi, pi, nu, endpoint=False); R = []; L = lump((nv, nu), 5, 2, 2) if rough else np.zeros((nv, nu))
    for i, v in enumerate(np.linspace(0, 1, nv)):
        y = neck + ((bot if wav is None else bot + wav(a)) - neck) * v; q = np.clip((.95 - y) / .4, 0, 1.6)
        R.append(body_ring(BODY, y, a, off + flare * q ** .85 + folds * q ** .7 * np.cos(a * nf + 1.5 * np.sin(a * 2)) + rough * L[i], n=2.25))
    A = np.array(R); k.shell(node, A, tile, MID, th, True, 0, "", inner=inner, trim=trim or tile); return A
def at(y, th, off, flare=0.0): return body_ring(BODY, np.asarray(y, float), np.asarray(th, float), off + flare * np.clip((.95 - np.asarray(y, float)) / .4, 0, 1.6) ** .85, n=2.25)
def ringat(y, off, flare=0.0, n=64, dy=None): a = np.linspace(-pi, pi, n, endpoint=False); return at(np.full(n, y) + (dy(a) if dy else 0), a, off, flare)
def sleeve(k, tile, u1=.93, r0=.044, r1=.034, puff=.0, bell=0.0, rough=0.0, crease=.0018, th=.0025, node="sleeve.L", u0=-.20, inner="dark", n=26, m=26):       # u: 0 плечо, 1 кисть
    ln = HND - SHR; L = np.linalg.norm(ln); a = np.linspace(-pi, pi, m, endpoint=False); R = []; N = lump((n, m), 9, 1.2, 2); el = .507
    for i, v in enumerate(np.linspace(0, 1, n)):
        u = u0 * .27 + (u1 - u0 * .27) * v; c = SHR + (ELB - SHR) * (u / el) if u < el else ELB + (HND - ELB) * (u - el) / (1 - el)
        r = r0 + (r1 - r0) * np.clip(u, 0, 1) ** .8 + puff * np.sin(np.clip(u, 0, 1) * pi) ** .8 + bell * np.clip((u - .55) / .4, 0, 1) ** 1.8
        if u < .03: r *= np.sqrt(max(0.0, 1 - ((.03 - u) / (.035 - u0 * .27)) ** 2)) * .98 + .02
        w = r + crease * (np.sin(u * 60 + 2 * np.cos(a)) * np.exp(-((u - el) / .13) ** 2) + .7 * np.sin(u * 45 + 3 * np.sin(a)) * np.exp(-((u - u1 + .08) / .10) ** 2)) + rough * N[i]
        R.append(np.stack([np.full(m, c[0]), c[1] + w * np.cos(a) - bell * .7 * np.clip((u - .55) / .4, 0, 1) ** 1.8, c[2] + w * np.sin(a)], 1))
    A = np.array(R); k.shell(node, A, tile, SHR + ln * .4, th, True, 0, "", inner=inner, trim=tile); return A
def cuffring(A, i, off=.0): c = A[i].mean(0); d = A[i] - c; return c + d * (1 + off / np.linalg.norm(d, axis=1).mean())
def fluff(k, node, path, r, tile="fur", closed=True, seed=3, n=10, dens=1.0):       # меховая опушка
    p = np.asarray(path, float); L = np.linalg.norm(np.diff(p, axis=0), axis=1).sum(); m = max(int(L / .0075 * dens), 8); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.concatenate([p, p[:1]]) if closed else p, axis=0), axis=1))]
    q = np.concatenate([p, p[:1]]) if closed else p; x = np.linspace(0, s[-1], m, endpoint=not closed); p = np.stack([np.interp(x, s, q[:, i]) for i in range(3)], 1)
    d = nz(np.roll(p, -1, 0) - np.roll(p, 1, 0)) if closed else nz(np.gradient(p, axis=0)); up = np.array([0, 1, 0.]) if abs(d[:, 1]).mean() < .8 else np.array([0, 0, 1.]); e1 = nz(np.cross(np.broadcast_to(up, d.shape), d)); e2 = np.cross(d, e1); a = np.linspace(0, TW, n, endpoint=False)
    R = r * (1 + .30 * lump((m, n), seed, .8, .8) + .13 * np.cos(np.arange(m) * 2.1)[:, None]); 
    if not closed: R = R * np.clip(np.sin(np.linspace(.12, pi - .12, m)) * 3, .25, 1)[:, None]
    A = p[:, None] + (np.cos(a)[None, :, None] * e1[:, None] + np.sin(a)[None, :, None] * e2[:, None]) * R[..., None]
    if closed: A = np.concatenate([A, A[:1]])
    N = nz(A - (np.concatenate([p, p[:1]]) if closed else p)[:, None]); w, h = k.tiles[tile][0], k.tiles[tile][1]; V = np.abs((np.linspace(0, 1, len(A)) * s[-1] / h) % 2 - 1); U = np.stack(np.meshgrid(np.abs(np.linspace(0, 2, n + 1) - 1), V), -1)
    k.grid(node, A, tile, closed=True, N=np.concatenate([N, N[:, :1]], 1), uv=U)
def button(k, node, p, n, r=.0075, tile="gold"): n = nz(np.asarray(n, float)); X = nz(np.cross((0, 1, 0.02), n)); Y = np.cross(n, X); k.blob(node, p, (r, r * .5, r), tile, (X, n, Y), n=5, m=12)
def front(k, ys, off, r=.0075, tile="gold", th=0.0, flare=0.0):
    for y in ys: p = at(y, th, off, flare); button(k, "coat", p, at(y, th, off + .01, flare) - p, r, tile)
def strip(k, tile, y0, y1, wd, off, node="coat", th=0.0, flare=0.0, nv=20, thick=.002, taper=1.0, nu=5):      # полоса ткани по телу сверху вниз, wd — полуширина в метрах
    A = np.array([[at(y0 + (y1 - y0) * v, th + u * wd * (taper + (1 - taper) * (1 - v)) / max(BODY(y0 + (y1 - y0) * v)[0], .06), off + .0012 * (1 - u * u), flare) for u in np.linspace(-1, 1, nu)] for v in np.linspace(0, 1, nv)]); k.shell(node, A, tile, MID, thick, trim=tile); return A
def beltw(k, y=.985, off=.012, wd=.030, tile="leather", buckle="gold", node="coat", flare=0.0):
    a = np.linspace(-pi, pi, 56, endpoint=False); A = np.array([at(np.full(56, y + wd / 2 - wd * v), a, off + .0025 * np.sin(v * pi), flare) for v in np.linspace(0, 1, 5)]); k.shell(node, A, tile, (0, y, .03), .003, True, 0, "", inner=None, trim=tile)
    if buckle: z = at(y, 0, off + .005, flare)[2]; q = np.linspace(0, TW, 24, endpoint=False); f = lambda a: np.sign(a) * np.abs(a) ** .45; k.tube(node, np.stack([f(np.cos(q)) * wd * .78, y + f(np.sin(q)) * wd * .72, np.full(24, z)], 1), .0034, buckle, closed=True, n=8); k.tube(node, [(-.002, y, z + .001), (wd * .8, y, z + .003)], .0022, buckle)
def collar(k, tile, h=.045, r=.012, y=1.290, open_=.55, node="coat", lean=.35, th=.003):       # отложной воротник: th от open_ до 2π−open_
    a = np.linspace(open_, TW - open_, 34); up = at(np.full(34, y + .024), a, .006); A = []
    for v in np.linspace(0, 1, 6): o = up + (at(np.full(34, y), a, .02) - at(np.full(34, y), a, 0)) / .02 * (r * (.2 + 1.6 * v)) ; o[:, 1] = y + .024 + .010 * np.sin(v * pi) - h * v ** 1.3 - .018 * np.exp(-((np.minimum(a, TW - a) - open_) / .25) ** 2) * v; A.append(o)
    k.shell(node, np.array(A), tile, (0, y - .02, -.005), th, trim=tile); return A
# сапог: кольца сверху вниз, у щиколотки поворачивают к носку. off — толщина, toe — ширина носка, up — вздёрнут ли носок
SHAFT = curve((.09, .041, .034, .022, -.076), (.13, .041, .034, .012, -.074), (.18, .042, .035, .007, -.078), (.25, .045, .040, .013, -.090), (.32, .048, .045, .022, -.100), (.40, .050, .047, .031, -.098), (.46, .050, .047, .038, -.084), (.52, .049, .049, .046, -.070))
def boot(k, tile, top, off=.003, toe=1.0, tip=0.0, th=.003, wide=.0, rough=0.0, crease=.0022, toelen=0.0, inner="dark", dy=None, m=28):
    a = np.linspace(-pi, pi, m, endpoint=False); R = []; Ls = []
    for y in np.linspace(top, .135, max(int((top - .12) / .016), 2)):
        cx, r, zf, zb = SHAFT(y); g = wide * np.clip((y - .13) / .25, 0, 1.3); yy = y + (dy(a) * np.clip((y - .14) / max(top - .14, .01), 0, 1) if dy else 0); w = off + g + crease * np.sin(y * 210 + 2.0 * np.cos(a)) * np.exp(-((y - .15) / .05) ** 2)
        R.append(np.stack([cx + (r + w) * np.sin(a), yy * np.ones(m), (zf + zb) / 2 + ((zf - zb) / 2 + w) * np.cos(a)], 1))
    # перед (y,z), низ-зад (y,z), полширины, центр x
    for fy, fz, by, bz, w, cx in ((.118, .018, .100, -.074, .034, .041), (.108, .026, .065, -.078, .034, .041), (.100, .033, .032, -.079, .0345, .041), (.092, .040, .008, -.070, .035, .041), (.083, .049, .004, -.040, .036, .041), (.074, .058, .004, -.005, .038, .042), (.065, .069, .004, .030, .040, .043), (.056, .082, .004, .060, .0405, .044), (.048, .096, .004, .085, .039, .045), (.040, .110, .005, .106, .034, .045), (.031, .124, .006, .124, .025, .045), (.022, .134, .009, .136, .013, .045), (.0155, .1385, .0145, .1395, .001, .045)):
        full, off = off, off * min(1.0, w / .013) if w > .002 else 0.0
        s = np.clip((fz - .04) / .09, 0, 1); f = np.array((fy + tip * s ** 2 * 1.2 + off * .6, fz + toelen * s)); b = np.array((by + tip * s ** 2, bz + toelen * s - (off if bz < -.06 else 0))); w_ = (w + off) * (1 + (toe - 1) * s); c = (f + b) / 2; h = (f - b) / 2 * (1 + off / max(np.linalg.norm(f - b) / 2, .004) * .5)
        sq = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** np.where(np.cos(a) < 0, .55, .9); si = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** np.where(np.cos(a) < 0, .8, 1.0); off = full; R.append(np.stack([cx + w_ * si, c[0] + h[0] * sq, c[1] + h[1] * sq], 1))
    A = np.array(R) + (off * .7, 0, 0)
    if rough: A = A + nz(A - A.mean(1, keepdims=True)) * (rough * lump(A.shape[:2], 4, 1.2, 1.2))[..., None]
    A[..., 1] = np.maximum(A[..., 1], .0035)      # не ниже подошвы
    k.shell("boot.L", A, tile, (.045, .10, -.02), th, True, 0, "", inner=inner, trim=tile); return A
def sole(k, tile, h=.012, off=.004, y0=0.0, toe=1.0, toelen=0.0, tip=0.0, z0=-.080, z1=.142, node="boot.L"):
    W = curve((-.082, .010), (-.076, .024), (-.05, .034), (0, .036), (.05, .040), (.085, .040), (.112, .031), (.132, .018), (.144, .004)); z = np.linspace(z0, z1, 26); s = np.clip((z - .04) / .09, 0, 1); cx = .041 + .004 * st(.03, .14, z); w = (W(z)[:, 0] + off) * (1 + (toe - 1) * s); zz = z + toelen * s + np.where(z > .1, off * .6, 0) - np.where(z < -.06, off, 0); y = tip * s ** 2 * 1.1
    cx = cx + off * .7; L = np.stack([cx - w, y, zz], 1); Rr = np.stack([cx + w, y, zz], 1); O = np.concatenate([L, Rr[::-1]]); k.grid(node, np.array([O + (0, q, 0) for q in (y0 + h, y0 + h * .5, y0)]), tile, (.042, .01, .03), True); k.grid(node, np.stack([L, Rr]) + (0, y0, 0), tile, (.042, .1, .03)); k.grid(node, np.stack([L, Rr]) + (0, y0 + h, 0), tile, (.042, -.1, .03))
# шапка по той же форме, под которую приминаются волосы (AnimeGear._press)
CY, TOP = 1.462, 1.606
def hp(y, a, off=0.0, low=0.0):
    y, a = np.broadcast_arrays(np.asarray(y, float), np.asarray(a, float)); q = np.clip((y - CY) / (TOP - CY), 0, 1); r = (1 - q ** 2.15) ** .5; g = 1 - low * st(1.42, 1.28, y); w = (.1235 * r + off) * g; z = np.cos(a); f = (.139 * r + off) * g; b = (.157 * r + off) * g
    return np.stack([w * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .94, y + off * q * 1.1, np.where(z > 0, f, b) * np.sign(z) * np.abs(z) ** .94 - .006 + (y - CY) * -.02], -1)
def rimf(f, s, b): return lambda a: f + (s - f) * st(.70, 1.40, fr(a)) + (b - s) * st(1.8, 2.6, fr(a))
def dome(k, tile, rim, off=.004, nu=60, nv=18, th=.004, rough=0.0, low=0.0, tall=0.0, inner="dark", node="head", trim=None, tip=None):
    a = np.linspace(-pi, pi, nu, endpoint=False); L = lump((nv, nu), 6, 1.3, 1.5); R = []
    for i, v in enumerate(np.linspace(.02, 1, nv)): y = TOP - 1e-5 - (TOP - rim(a)) * v ** 1.8; p = hp(y, a, off + rough * L[i], low); p[:, 1] += tall * (1 - v ** 1.8) ** .7; R.append(p if tip is None else p + tip(v))
    A = np.array(R); k.shell(node, A, tile, (0, 1.45, -.01), th, True, 0, "", inner=inner, trim=trim or tile); return A
def flower(k, node, c, n, r, col, mid="gold", pet=5):
    n = nz(np.asarray(n, float)); X = nz(np.cross((0.1, 1, 0.05), n)); Y = np.cross(n, X); c = np.asarray(c, float)
    for i in range(pet): q = i * TW / pet; D = np.cos(q) * X + np.sin(q) * Y; S = np.cross(n, D); k.blob(node, c + D * r * .55 + n * r * .10, (r * .52, r * .15, r * .40), col, (nz(D + n * .35), nz(n - D * .35), S), n=5, m=8)
    k.blob(node, c + n * r * .2, (r * .26, r * .2, r * .26), mid, (X, n, Y), n=5, m=8)

def lay(A, half=.62):      # точки накидки при опущенных руках → поза «руки в стороны» (веса — как в AnimeGear._soft, cape)
    X = np.asarray(A, float).copy(); T_ = X.copy(); 
    for _ in range(40):
        s = np.sign(X[..., 0:1]); w = (st(.07, .17, np.abs(X[..., 0])) * st(1.02, 1.16, X[..., 1]))[..., None]; c = SHR * np.concatenate([s, s * 0 + 1, s * 0 + 1], -1); d = X - c; an = -s[..., 0] * half; R = np.stack([d[..., 0] * np.cos(an) - d[..., 1] * np.sin(an), d[..., 0] * np.sin(an) + d[..., 1] * np.cos(an), d[..., 2]], -1); now = c + R * w + d * (1 - w); X = X + (T_ - now) * .6
    return X
# ───── НА ТЕЛО ─────
def padded():
    k = new("padded")
    def quilt(t):
        x = np.abs(((t.u + t.v * .62) % 34) - 17); y = np.abs(((t.u - t.v * .62) % 34) - 17); d = np.minimum(x, y); t.mul(.80 + .30 * st(0, 11, d)); t.over(t.c * .42, 1 - st(.5, 1.3, d)); t.over(rgb("e8cf9e"), .9 * (1 - st(.3, .8, np.abs(d - 2.2))) * ((t.v % 5) > 1.8)); hem(t, ((4, 7, "5a3a26"), (8.6, 1, "e6b556")))
    k.tile("q", .72, .47, fab("8a5c3c", deco=quilt, fold=.4)); k.tile("cr", .30, .50, fab("e6d6b8", deco=lambda t: (t.over(rgb("a08a6a"), .8 * (1 - st(.4, 1.1, np.abs((t.v % 26) - 13)))), t.mul(.88 + .16 * np.sin((t.v % 26) / 26 * pi))), fold=.5)); k.tile("pl", .06, .45, fab("e6d6b8", deco=lambda t: (hem(t, ((3, 1, "9a7a50"),)), seamv(t, 5), seamv(t, t.W - 5)), fold=.5))
    coat(k, "q", .80, .009, flare=.022, folds=.003); strip(k, "pl", 1.255, .805, .022, .0125, flare=.022); front(k, (1.21, 1.155, 1.10, 1.045, .91, .855), .017, .0085, flare=.022); beltw(k, .985, .016, .034)
    k.tile("st", .4, .06, fab("6b4228", "leather")); a = np.linspace(-pi, pi, 40, endpoint=False); A = np.array([at(np.full(40, 1.262 + .040 * v), a, .010 - .002 * v) for v in np.linspace(1, 0, 5)]); k.shell("coat", A, "st", (0, 1.28, 0), .004, True, .0022, "t", inner="dark")
    s = len(k.parts); A = sleeve(k, "cr", .92, .046, .033, .006); k.tile("cu", .22, .05, fab("8a5c3c", deco=quilt, fold=.3)); a = [cuffring(A, i, .004) for i in (-5, -4, -3, -2, -1)]; k.shell("sleeve.L", np.array(a), "cu", HND - (.03, 0, 0), .003, True, .0018, "tb", inner=None)
    k.tile("sp", .20, .06, fab("8a5c3c", deco=lambda t: (quilt(t)), fold=.3)); A = np.array([cuffring(A, i, .005) for i in range(1, 9)]); k.shell("sleeve.L", A, "sp", SHR, .003, True, .0018, "b", inner=None); k.mirror(s); done(k)
def m_mail(t):
    u, v = t.u, t.v; r = 5.4; row = np.floor(v / (r * .62)); x = ((u + (row % 2) * r / 2) % r) - r / 2; y = (v % (r * .62)) - r * .31; d = np.abs(np.hypot(x, y * 1.25) - r * .40); t.over(rgb("3a3d4c"), 1.0); t.over(rgb("a9b0bd"), 1 - st(.55, 1.15, d)); t.over(rgb("f4f7fb"), (1 - st(.2, .8, d)) * st(.2, 1.4, -y)); a = noise(t.h, t.w, 60, 16); t.mul(1 + .10 * a); t.m[..., 0] = .55; t.m[..., 1] = .75
def mail():
    k = new("mail"); z = lambda a: .016 * np.abs(((a * 9 / pi) % 2) - 1)
    k.tile("m", .74, .54, fab("a9b0bd", deco=m_mail)); coat(k, "m", .735, .008, flare=.030, folds=.004, wav=z, nu=90); s = len(k.parts); k.tile("ms", .30, .26, fab("a9b0bd", deco=m_mail)); A = sleeve(k, "ms", .50, .048, .060, .0, crease=.001); k.tube("sleeve.L", cuffring(A, -1), .0030, "gold", closed=True); k.mirror(s)
    a = np.linspace(-pi, pi, 90, endpoint=False); k.tube("coat", at(.735 + z(a), a, .009 + .004 * np.cos(a * 9 + 1.5 * np.sin(a * 2)) * .7, .030), .0028, "gold", closed=True)
    k.tile("col", .42, .07, fab("8a2a38", deco=lambda t: (hem(t, ((4, 3, "e6b556"),)), hem(t, ((4, 3, "e6b556"),), False), t.over(rgb("f0cf83"), 1 - st(.6, 1.3, np.abs(np.abs((t.u % 20) - 10) + np.abs(t.v - t.H / 2) - 6)))))); A = np.array([ringat(1.292 - .042 * v, .012 + .010 * v, n=44, dy=lambda q: -.018 * v * np.exp(-(q / .5) ** 2)) for v in np.linspace(0, 1, 6)]); k.shell("coat", A, "col", (0, 1.27, 0), .003, True, .0022, "tb", inner="dark"); button(k, "coat", at(1.235, 0, .026), (0, 0, 1), .012); k.blob("coat", at(1.235, 0, .031), (.007, .007, .005), "gem")
    beltw(k, .985, .015, .036); k.tile("tab", .10, .22, fab("8a2a38", deco=lambda t: (hem(t, ((4, 3, "e6b556"),)), [t.line(np.minimum(t.u, t.W - t.u), 4, 2.4, GOLD)], inlayc(t)))); strip(k, "tab", .966, .72, .042, .020, flare=.036, taper=1.12); done(k)
def inlayc(t):
    c = t.W / 2; L = [[(c, t.H * .25), (c, t.H * .85)]]
    for y in (.38, .55, .72):
        for s in (-1, 1): L.append(scroll(c + s * 3, t.H * y, 9, pi if s > 0 else 0, s, 1.25))
    t.over(rgb("f0cf83"), lines(t, L, 1.2))
def tulup():
    k = new("tulup"); k.tile("fur", .06, .16, fab("efe3cc", "fur", dark="cdb795", lite="fffaf0"))
    def sk(t): [seamv(t, t.W * q, "e8cf9e") for q in (.22, .36, .64, .78)]; t.over(rgb("e8cf9e"), .9 * lines(t, [scroll(t.W * q, t.H * .87, 13, 0 if d > 0 else pi, d, 1.4) for q in (.12, .30, .70, .88) for d in (1, -1)], 1.3))
    k.tile("s", .80, .74, fab("9c623c", "suede", sk, fold=1.3)); k.tile("sl", .26, .50, fab("9c623c", "suede", lambda t: seamv(t, t.W * .5), fold=1.3)); F = .050
    coat(k, "s", .575, .013, flare=F, folds=.004, nv=36); fluff(k, "coat", ringat(.578, .013, F), .019); fluff(k, "coat", np.array([at(y, .0, .017, F) for y in np.linspace(1.225, .60, 40)]), .0165, closed=False); beltw(k, .985, .022, .036)
    a = np.linspace(.30, TW - .30, 50); fluff(k, "coat", at(1.293 - .040 * np.exp(-((np.minimum(a, TW - a) - .30) / .5) ** 2), a, .024), .025, closed=False, n=12)
    for y in (1.17, 1.10, 1.04, .90): 
        for sg in (1, -1): k.tube("coat", [at(y, sg * .10, .026, F), at(y + .006, sg * .34, .017, F), at(y, sg * .58, .015, F)], .0030, "leather", n=6)
        k.blob("coat", at(y, 0, .036, F), (.017, .0055, .0055), "wood", n=6, m=8)
    k.tile("wood", .04, .02, fab("6d4228", "leather")); s = len(k.parts); A = sleeve(k, "sl", .90, .050, .038, .008); fluff(k, "sleeve.L", cuffring(A, -1), .0155); k.mirror(s); done(k)
def nakidka():
    k = new("nakidka"); k.tile("fur", .06, .16, fab("f3ecdf", "fur", dark="cfc6ba", lite="ffffff"))
    def knit(t):
        z = np.abs(((t.u + np.abs((t.v % 9) - 4.5) * .9) % 7.6) - 3.8) / 3.8; t.mul(.84 + .24 * z)
        for y, c in ((.80, "f0e6d2"), (.86, "b8505a"), (.92, "f0e6d2")): t.over(rgb(c), (1 - st(3.0, 3.8, np.abs(t.v - t.H * y))) * (.8 + .2 * z))
        x = (t.u % 28) - 14; d = np.abs(np.abs(x) * .8 + np.abs(t.v - t.H * .70) - 7); t.over(rgb("f0e6d2"), 1 - st(1, 1.9, d))
    k.tile("w", .90, .26, fab("7f8fb0", deco=knit, fold=.6)); k.tile("b", .46, .74, fab("7f8fb0", deco=knit, fold=1.0))
    a = np.linspace(-pi, pi, 72, endpoint=False); R = []
    for v in np.linspace(0, 1, 16):       # пелерина на плечах
        y = 1.296 - .23 * v - .012 * np.sin(v * pi) + .034 * np.sin(v * pi) * 0; sp = st(0, .55, v); w, f, b = BODY(max(y, 1.26)); w2 = .076 + .136 * st(0, .8, v) ** .8 + .012 * v; f2 = .062 + .100 * v ** .6; b2 = .062 + .078 * v ** .55; q = np.stack([w2 * np.sin(a), np.full(72, y) + .012 * v * np.cos(a * 2), np.where(np.cos(a) > 0, f2, b2) * np.cos(a) - .006], 1); q[:, [0, 2]] *= (1 + .028 * v * np.cos(a * 11))[:, None]; R.append(q)
    A = lay(R); k.shell("cape", A, "w", (0, 1.15, 0), .003, True, 0, "", inner="dark", trim="w"); fluff(k, "cape", A[-1], .0125); b = np.linspace(.28, TW - .28, 46); fluff(k, "cape", at(1.297 - .034 * np.exp(-((np.minimum(b, TW - b) - .28) / .5) ** 2), b, .022), .022, closed=False, n=12)
    B = np.array([[at(y, pi + u * (.95 + .25 * v), .026 + .10 * v ** 1.2 + .010 * v * np.cos(u * 9)) for u in np.linspace(-1, 1, 26)] for v, y in ((v, 1.22 - .72 * v) for v in np.linspace(0, 1, 22))]); k.shell("coat", B, "b", (0, .9, .1), .003, trim="b"); fluff(k, "coat", B[-1], .013, closed=False)
    q = at(1.225, 0, .050); 
    for sg in (1, -1): k.blob("cape", q + (sg * .022, 0, 0), (.013, .013, .006), "silver"); k.blob("cape", q + (sg * .022, 0, .005), (.006, .006, .004), "gem")
    k.tube("cape", [q + (-.016, -.002, .004), q + (0, -.008, .006), q + (.016, -.002, .004)], .0024, "silver"); done(k)
def lt_dozhdevik():
    k = new("lt_dozhdevik"); F = .055
    def d(t): [t.seam(np.abs(t.u - t.W * q), 0, .8) for q in (.25, .75)]; hem(t, ((5, 1.2, "a87412"), (11, 1.2, "a87412")))
    k.tile("s", .82, .66, fab("f2bf2c", "rubber", d, dark="c07a18", lite="fff0a0")); k.tile("sl", .28, .50, fab("f2bf2c", "rubber", dark="c07a18", lite="fff0a0")); coat(k, "s", .655, .015, flare=F, folds=.005, nf=8, nv=34)
    k.tile("pl", .06, .60, fab("f2bf2c", "rubber", lambda t: [t.seam(np.abs(t.u - q), 0, .9) for q in (5, t.W - 5)], dark="c07a18")); strip(k, "pl", 1.262, .66, .024, .019, flare=F); k.tile("bk", .03, .03, fab("4a3a34", "rubber"))
    for y in (1.20, 1.12, 1.04, .96, .88): k.blob("coat", at(y, 0, .025, F), (.019, .0062, .006), "bk", n=6, m=10); [k.tube("coat", [at(y, 0, .026, F), at(y, sg * .30, .024, F)], .0022, "bk") for sg in (1, -1)]
    for sg in (1, -1):      # карманы с клапаном
        A = np.array([[at(.88 - .085 * v, sg * .95 + u * .30, .022 + .004 * np.sin(v * pi), F) for u in np.linspace(-1, 1, 7)] for v in np.linspace(0, 1, 5)]); k.shell("coat", A, "pl", (0, .85, 0), .003, trim="pl"); A = np.array([[at(.888 - .030 * v - .006 * (1 - u * u) * v, sg * .95 + u * .32, .026 + .003 * v, F) for u in np.linspace(-1, 1, 7)] for v in np.linspace(0, 1, 4)]); k.shell("coat", A, "pl", (0, .85, 0), .003, trim="bk")
    s = len(k.parts); A = sleeve(k, "sl", .93, .050, .042, .006); k.tube("sleeve.L", cuffring(A, -1), .0038, "sl", closed=True); k.tube("sleeve.L", cuffring(A, -3, .001), .0022, "bk", closed=True); k.mirror(s)
    # откинутый капюшон
    a = np.linspace(-pi, pi, 48, endpoint=False); R = []
    for v in np.linspace(0, 1, 10): b = np.clip(-np.cos(a), 0, 1) ** .7; r = .066 + .050 * np.sin(v * pi * .62) + b * .040 * v; R.append(np.stack([r * 1.05 * np.sin(a), 1.262 + .050 * np.sin(v * pi) ** .8 * (.45 + .75 * b) - .030 * v + .02 * b * v, r * np.cos(a) - .014 - .022 * b * v], 1))
    k.tile("hd", .5, .12, fab("f2bf2c", "rubber", dark="c07a18", lite="fff0a0")); k.shell("coat", np.array(R), "hd", (0, 1.25, -.01), .004, True, .0, "", inner=None, trim="hd"); done(k)
def lt_kurtka():
    k = new("lt_kurtka")
    def d(t):
        y = t.v; t.over(rgb("e98a2c"), 1 - st(14, 15, np.abs(y - t.H * .42))); [hem(t, ((q, 1.4, "f6e4c0"),), False) for q in (t.H * .42 - 14, t.H * .42 + 14)]; [seamv(t, t.W * q, "c9d6e0") for q in (.25, .75)]; t.over(rgb("2a3f52"), 1 - st(14, 15, t.H - y)); t.mul(1 - .18 * (t.H - y < 15) * (np.sin(t.u * 1.6) > .2)); t.over(rgb("23303c"), .5 * st(1.8, 2.4, noise(t.h, t.w, 16, 16)))
    k.tile("s", .74, .42, fab("41627c", "cloth", d, fold=1.2)); k.tile("sl", .27, .50, fab("41627c", "cloth", lambda t: (t.over(rgb("e98a2c"), 1 - st(10, 11, np.abs(t.v - t.H * .34))), [hem(t, ((q, 1.4, "f6e4c0"),), False) for q in (t.H * .34 - 10, t.H * .34 + 10)], t.over(rgb("2a3f52"), 1 - st(16, 17, t.H - t.v))), fold=1.3))
    coat(k, "s", .885, .014, flare=.0, nv=26); k.tile("co", .34, .06, fab("e98a2c", deco=lambda t: hem(t, ((4, 1, "f6e4c0"),)))); collar(k, "co", .050, .016, open_=.42)
    A = strip(k, "zip", 1.262, .888, .0055, .0165) if k.tile("zip", .014, .40, fab("c6ccd6", "steel", lambda t: t.over(rgb("4a5060"), ((t.v % 3) > 1.6) * (np.abs(t.u - t.W / 2) < 5) * .8))) else 0; k.blob("coat", at(1.19, 0, .021), (.0045, .011, .003), "silver")
    for sg, y, c in ((1, 1.165, "patch"), (-1, 1.15, "patch2"), (1, .945, "patch3")): k.tile(c, .05, .05, fab({"patch": "c84a44", "patch2": "e9dcc0", "patch3": "2c3a48"}[c], deco=lambda t: (setattr(t, "e", np.minimum(np.minimum(t.u, t.W - t.u), t.e)), t.stitch(t.e, t.u + t.v, 3, rgb("fff3d6"))))); A = np.array([[at(y + .018 - .036 * v, sg * .52 + u * .19, .0165) for u in np.linspace(-1, 1, 5)] for v in np.linspace(0, 1, 5)]); k.shell("coat", A, c, MID, .0015, trim=c)
    a = np.linspace(-pi, pi, 60, endpoint=False); k.tile("rib", .6, .04, fab("2a3f52", deco=lambda t: t.mul(.8 + .3 * (np.sin(t.u * 1.6) > 0)))); A = np.array([at(np.full(60, .905 - .034 * v), a, .017 + .004 * np.sin(v * pi)) for v in np.linspace(0, 1, 5)]); k.shell("coat", A, "rib", (0, .88, 0), .004, True, 0, "", inner=None, trim="rib")
    s = len(k.parts); A = sleeve(k, "sl", .93, .049, .036, .010); B = np.array([cuffring(A, i, o) for i, o in ((-4, .001), (-3, .003), (-2, .002), (-1, -.001))]); k.shell("sleeve.L", B, "rib", HND - (.03, 0, 0), .003, True, 0, "", inner=None, trim="rib"); k.mirror(s); done(k)
def lt_mantiya():
    k = new("lt_mantiya", 2048); k.ppm = 1200; F = .060
    def stars(t):
        r = RS(4); a = t.v / t.H; t.c = mix(t.c, rgb("5a3f9c"), .55 * st(.35, 1, a)); n = int(t.W * t.H / 900)
        for _ in range(n):
            x, y, s = r.rand() * t.W, r.rand() * (t.H - 40), r.choice([1.0, 1.3, 1.8, 3.6], p=[.45, .3, .17, .08]); i0, i1, j0, j1 = [int(np.clip(q * t.p / 1000, 0, m)) for q, m in ((y - 9, t.h), (y + 9, t.h), (x - 9, t.w), (x + 9, t.w))]; du, dv = np.abs(t.u[i0:i1, j0:j1] - x), np.abs(t.v[i0:i1, j0:j1] - y)
            m = 1 - st(s * .5, s * .5 + .7, np.hypot(du, dv)) if s < 3 else 1 - st(.9, 1.5, (du + .15) ** .55 * (dv + .15) ** .55 + .10 * (du + dv)); t.c[i0:i1, j0:j1] = mix(t.c[i0:i1, j0:j1], rgb("ffe9a8"), m)
        hem(t, ((8, 15, "e6b556"), (8, 9, "31256e"), (20, 1.6, "e6b556"))); x = (t.u % 18) - 9; y = t.H - t.v - 8; t.over(rgb("f6d98c"), 1 - st(.5, 1.1, np.abs(np.hypot(x, y) - 2.8)))
    k.tile("s", .92, .92, fab("33286f", deco=stars, dark="1b1546", lite="6a59b8")); k.tile("sl", .42, .50, fab("33286f", deco=stars, dark="1b1546", lite="6a59b8")); k.tile("in", .1, .1, fab("7a3a62"))
    coat(k, "s", .40, .014, flare=F, folds=.009, nf=8, nv=44, nu=84, inner="in"); k.tile("bd", .055, .90, fab("e6b556", deco=lambda t: ([t.line(np.minimum(t.u, t.W - t.u), 4, 1.2, rgb("7a4c1c"))], t.over(rgb("7a4c1c"), 1 - st(.6, 1.3, np.abs(np.abs(t.u - t.W / 2) + np.abs((t.v % 26) - 13) * .8 - 7)))), fold=.3))
    for sg in (1, -1): strip(k, "bd", 1.262, .405, .017, .018, th=sg * .22, flare=F + .006, nv=40, taper=1.5)
    k.tile("co", .36, .08, fab("e6b556", deco=lambda t: hem(t, ((5, 1.4, "7a4c1c"),)), fold=.3)); collar(k, "co", .058, .020, open_=.30); q = at(1.205, 0, .024); k.blob("coat", q, (.017, .017, .007), "gold"); k.blob("coat", q + (0, 0, .005), (.010, .010, .006), "gem"); beltw(k, .99, .020, .026, "co2" if k.tile("co2", .5, .04, fab("7a3a62", deco=lambda t: hem(t, ((4, 1.4, "e6b556"), (t.H - 4, 1.4, "e6b556"))))) else "", "gold")
    s = len(k.parts); A = sleeve(k, "sl", .95, .048, .040, .004, bell=.050, inner="in", th=.002); k.tube("sleeve.L", cuffring(A, -1), .0030, "gold", closed=True); k.mirror(s); done(k)
def lt_mundir():
    k = new("lt_mundir"); F = .020
    def d(t): hem(t, ((4, 3.4, "e6b556"), (10, 1.2, "e6b556"))); [t.seam(np.abs(t.u - t.W * q), 0, .7) for q in (.25, .40, .60, .75)]
    k.tile("s", .74, .50, fab("3c62b0", deco=d, dark="22386f", lite="6d93d8")); k.tile("sl", .26, .50, fab("3c62b0", deco=lambda t: (hem(t, ((26, 3, "e6b556"), (32, 1.4, "e6b556")))), dark="22386f", lite="6d93d8")); coat(k, "s", .795, .012, flare=F, folds=.003); 
    k.tile("lap", .10, .22, fab("2b4586", deco=lambda t: [t.line(np.minimum(np.minimum(t.u, t.W - t.u), t.H - t.v), 3, 1.8, GOLD)])); A = strip(k, "lap", 1.25, 1.02, .048, .0155, taper=.62)
    for sg in (1, -1): [button(k, "coat", at(y, sg * w, .021), at(y, sg * w, .04) - at(y, sg * w, .02), .0078) for y, w in ((1.21, .36), (1.155, .33), (1.10, .33), (1.045, .32))]
    k.tile("co", .40, .05, fab("2b4586", deco=lambda t: (hem(t, ((3.5, 2, "e6b556"),)), hem(t, ((3.5, 2, "e6b556"),), False)))); a = np.linspace(.18, TW - .18, 40); A = np.array([at(np.full(40, 1.328 - .058 * v), a, .009 + .006 * v) for v in np.linspace(0, 1, 5)]); k.shell("coat", A, "co", (0, 1.29, 0), .003, trim="gold", gold=.0018)
    beltw(k, .985, .018, .032); s = len(k.parts); A = sleeve(k, "sl", .93, .047, .035, .005); k.tube("sleeve.L", cuffring(A, -1), .0026, "gold", closed=True)
    A = np.array([[SHR + np.array((-.022 + .058 * v, .050 - .010 * v ** 2 - .010 * abs(u) ** 2, u * (.020 + .012 * v))) for u in np.linspace(-1, 1, 7)] for v in np.linspace(0, 1, 6)]); k.tile("ep", .06, .06, fab("e6b556", fold=.3)); k.shell("sleeve.L", A, "ep", SHR, .004, False, .0022)
    for q in np.linspace(-1, 1, 9): p = A[-1][3] + (0, -.004 - .006 * q * q, q * .030); k.tube("sleeve.L", [p, p + (.006, -.012, 0), p + (.006, -.026, 0)], [.0032, .0034, .0028], "gold", n=6)
    k.mirror(s)
    # ремень через плечо и сумка с письмом
    P_ = np.array([at(y, th, .019) for y, th in zip(np.linspace(1.280, .93, 24), np.linspace(-.95, 1.50, 24))]); Q = np.array([at(y, th, .019) for y, th in zip(np.linspace(1.280, .93, 24), np.linspace(-.95, -pi * 2 + 1.50, 24))])
    for L in (P_, Q): N = nz(L - np.array((0, 1, .0)) * L); D = nz(np.gradient(L, axis=0)); S = np.cross(D, N); k.shell("coat", np.array([L + S * w + N * .001 for w in (-.013, -.006, .006, .013)]), "leather", MID, .0025, trim="leather")
    c = at(.885, 1.50, .045, F); k.tile("bag", .16, .12, P.pouch); k.tile("flap", .15, .08, P.flap); k.blob("coat", c, (.036, .052, .062), "bag", p=.42, n=12, m=20); k.blob("coat", c + (.006, .022, 0), (.036, .034, .065), "flap", p=.42, n=10, m=20); k.blob("coat", c + (.042, -.004, 0), (.004, .010, .008), "gold"); k.tile("let", .05, .04, fab("f6efdf", deco=lambda t: (t.over(rgb("b9a888"), lines(t, [[(2, 2), (t.W / 2, t.H * .6), (t.W - 2, 2)]], .8)), t.over(rgb("c23a44"), 1 - st(3, 3.8, np.hypot(t.u - t.W / 2, t.v - t.H * .6)))), fold=0)); A = np.array([[c + (.012 - .004 * v, .078 - .05 * v, u * .032 + .008) for u in (-1, 0, 1)] for v in (0, .5, 1)]); k.shell("coat", A, "let", c, .002, trim="let"); done(k)
def m_shell(t):
    c = t.W / 2; t.over(rgb("d8fff0"), .55 * np.exp(-((t.v / t.H - .25) / .10) ** 2) * (.6 + .4 * np.sin(t.u * .08))); t.over(rgb("0d3a30"), .45 * st(.5, 1, t.v / t.H)); t.mul(1 + .05 * np.sin(t.u * .9)); t.m[..., 0] = .85; t.m[..., 1] = .35
def lt_pancir():
    k = new("lt_pancir"); gr = "3a9c7c"; tl = fab(gr, "rubber", m_shell, dark="185846", lite="8fe6c4", fold=.5); k.tile("s", .70, .10, tl); k.tile("p", .24, .12, tl); k.tile("un", .7, .46, fab("5a4636", "suede")); coat(k, "un", .84, .005, nv=20, flare=.01)
    # пластины панциря нахлёстом, снизу вверх
    for i, (a, b, o) in enumerate(((.872, .790, .030), (.925, .850, .026), (1.035, .960, .016), (1.090, 1.012, .016), (1.146, 1.066, .017), (1.215, 1.122, .018))):
        th = np.linspace(-pi, pi, 64, endpoint=False); up = (lambda q: 1.215 + .020 * np.exp(-((fr(q) - .8) / .35) ** 2) - .055 * np.exp(-((fr(q) - 1.57) / .33) ** 2)) if i == 5 else C(a)
        A = np.array([body_ring(BODY, up(th) + (b - .010 * np.cos(th * 2) - up(th)) * v, th, o * .55 + .012 * v ** .7 + (.006 if i < 2 else 0), n=2.3, ridge=.008, rw=.4) for v in np.linspace(0, 1, 7)]); k.shell("coat", A, "s", MID, .004, True, .0030, "b", inner=None, trim="gold" if i in (0, 5) else "ed")
    k.tile("ed", .1, .05, fab("bff2da", "rubber")); beltw(k, .955, .024, .032); s = len(k.parts); k.tile("sl", .26, .50, fab("5a4636", "suede")); sleeve(k, "sl", .90, .042, .030, .002)
    c = SHR + (.012, .002, 0)
    for r, x0, x1 in ((.060, .062, .100), (.068, .030, .078), (.074, -.018, .046)):      # наплечники — надкрылья
        A = np.array([[c + (x0 + (x1 - x0) * v, r * np.cos(f) * (np.sin((.35 + .65 * v) * pi / 2)) * .92, r * np.sin(f) * np.sin((.35 + .65 * v) * pi / 2)) for f in np.linspace(-1.75, 1.75, 21)] for v in np.linspace(0, 1, 7)]); k.shell("sleeve.L", A, "p", c - (.02, .03, 0), .004, False, .0026, trim="ed")
    q = c + (.02, .070, 0); k.tube("sleeve.L", [q, q + (.020, .026, .004), q + (.052, .036, .008)], [.008, .0055, .001], "gold", n=8)
    f = np.linspace(-pi, pi, 28, endpoint=False)
    for u0, u1 in ((.62, .74), (.73, .85), (.84, .97)): A = np.array([np.stack([np.full(28, SHR[0] + .474 * (u0 + (u1 - u0) * v)), 1.236 + (.036 + .007 * v) * np.cos(f), .012 + (.036 + .007 * v) * np.sin(f)], 1) for v in np.linspace(0, 1, 5)]); k.shell("sleeve.L", A, "p", (.45, 1.236, .012), .003, True, .0022, "b", inner=None, trim="ed")
    k.mirror(s); done(k)
def lt_shuba():
    k = new("lt_shuba"); F = .062; k.tile("fur", .06, .16, fab("ffffff", "fur", dark="bfd2e2", lite="ffffff")); k.tile("s", .82, .74, fab("f2f7fb", "fur", dark="d6e3ee", lite="ffffff")); k.tile("sl", .30, .50, fab("f2f7fb", "fur", dark="d6e3ee", lite="ffffff")); k.tile("ice", .05, .05, fab("6fb8e6", "rubber", dark="3b78b8", lite="e2f8ff"))
    coat(k, "s", .565, .019, flare=F, folds=.004, rough=.010, nv=44, nu=72); fluff(k, "coat", ringat(.57, .019, F), .024); fluff(k, "coat", np.array([at(y, 0, .023, F) for y in np.linspace(1.22, .60, 40)]), .017, closed=False); a = np.linspace(.28, TW - .28, 54); fluff(k, "coat", at(1.294 - .040 * np.exp(-((np.minimum(a, TW - a) - .28) / .5) ** 2), a, .030), .031, closed=False, n=14)
    for y in (1.16, 1.075, .99, .905): [k.tube("coat", [at(y, 0, .042, F), at(y + .010, sg * .28, .032, F), at(y, sg * .56, .030, F), at(y - .010, sg * .30, .032, F), at(y, 0, .042, F)], .0034, "ice", n=6) for sg in (1, -1)]; k.blob("coat", at(y, 0, .044, F), (.010, .010, .007), "ice")
    s = len(k.parts); A = sleeve(k, "sl", .88, .056, .046, .010, rough=.007); fluff(k, "sleeve.L", cuffring(A, -1), .019); k.mirror(s); done(k)

# ───── НА ГОЛОВУ ─────
def hood():
    k = new("hood"); r = rimf(1.532, 1.275, 1.262); rr = lambda a: 1.538 - .27 * st(.62, 1.12, fr(a)) - .006 * st(1.2, 2, fr(a)); k.tile("s", .92, .34, fab("7c5436", deco=lambda t: (t.seam(np.abs(t.u - .5), 0), hem(t, ((7, 1.4, "e6b556"),))), fold=1.6)); tp = lambda v: np.array((0, .012, -.030)) * (1 - v) ** 1.3
    A = dome(k, "s", rr, .013, nu=72, nv=26, low=.18, tip=tp); k.tile("ed", .1, .05, fab("a87848", deco=lambda t: t.stitch(np.abs(t.v - t.H / 2), t.u, 0, rgb("f0dcae")))); k.tube("head", A[-1], .0062, "ed", closed=True, n=8)
    for sg in (1, -1): c = hp(1.335, sg * 1.02, .018, .1); k.blob("head", c, (.010, .013, .008), "gold"); k.blob("head", c + nz(c - (0, 1.335, 0)) * .005, (.005, .007, .005), "gem")
    done(k)
def kettle_hat():
    k = new("kettle_hat"); a = np.linspace(-pi, pi, 72, endpoint=False); k.tile("s", .82, .16, steel(None, 4, True, dark=.25)); rim = C(1.512); A = dome(k, "s", rim, .006, nu=72, inner=None, tall=.012); base = A[-1]
    B = np.array([base + np.stack([np.sin(a), a * 0, np.cos(a)], 1) * (.072 * v) + np.stack([a * 0, -.030 * v ** 1.5 + .010 * np.abs(np.cos(a)) * v * v, a * 0], 1) for v in np.linspace(0, 1, 8)]); k.tile("br", .95, .08, steel(lambda t: inlay(t, lines(t, [scroll(x, t.H * .5, 11, 0 if i % 2 else pi, 1 if i % 2 else -1, 1.3) for i, x in enumerate(np.arange(20, t.W - 10, 40))], 1.1)), 4, True)); k.shell("head", B, "br", (0, 1.6, -.01), .0035, True, .0042, "b", inner=None); k.grid("head", B - (0, .0036, 0), "br", (0, 1.7, 0), True)
    k.tube("head", base + (0, .004, 0), .0052, "gold", closed=True, n=8); p = np.array([hp(np.array(TOP - 1e-4 - (TOP - 1.516) * abs(q) ** 1.9), np.array(0.0 if q > 0 else pi), .008) + (0, .012 * (1 - abs(q) ** 1.9) ** .7, 0) for q in np.linspace(1, -1, 40)]); k.tube("head", p, .0058, "s", n=8)
    for q in np.linspace(-pi, pi, 16, endpoint=False): c = base[int((q + pi) / TW * 72) % 72]; k.blob("head", c + nz(c * (1, 0, 1)) * .004 + (0, .018, 0), .0045, "gold", n=5, m=8)
    done(k)
def ushanka():
    k = new("ushanka"); k.tile("s", .80, .20, fab("8a5636", "leather", lambda t: [seamv(t, t.W * q) for q in (.0, .25, .5, .75, 1)])); k.tile("fur", .06, .16, fab("efe3cc", "fur", dark="cdb795", lite="fffaf0")); k.tile("f", .60, .10, fab("efe3cc", "fur", dark="cdb795", lite="fffaf0")); dome(k, "s", C(1.505), .008, tall=.008, rough=.001)
    a = np.linspace(-.92, .92, 26); A = np.array([hp(1.502 + .058 * v, a, .020 + .010 * np.sin(v * pi)) for v in np.linspace(1, 0, 6)]); A += lump(A.shape[:2], 3, .8, .8)[..., None] * np.array((0, .003, .003)); k.shell("head", A, "f", (0, 1.5, 0), .010, trim="f"); fluff(k, "head", hp(1.560, a, .023), .008, closed=False); fluff(k, "head", hp(1.503, a, .023), .010, closed=False)
    for sg in (1, -1):      # уши
        A = np.array([[hp(1.545 - .195 * v, sg * (1.62 + u * (.60 - .26 * v ** 2)), .018 + .008 * np.sin(v * pi) + .010 * v) for u in np.linspace(-1, 1, 11)] for v in np.linspace(0, 1, 11)]); A = A + lump(A.shape[:2], 8, .8, .8)[..., None] * np.array((.004, .002, .002)); k.shell("head", A, "f", (0, 1.45, 0), .010, trim="f"); fluff(k, "head", np.concatenate([A[:, 0], A[-1], A[::-1, -1]]), .011, closed=False); q = A[-1, 5]; k.tube("head", [q, q + (sg * .004, -.03, .004), q + (sg * .002, -.06, .002)], .0028, "leather"); k.blob("head", q + (sg * .002, -.066, .002), .008, "fur", n=6, m=8)
    A = np.array([[hp(1.535 - .085 * v, pi + u * 1.0, .018 + .006 * np.sin(v * pi)) for u in np.linspace(-1, 1, 15)] for v in np.linspace(0, 1, 6)]); k.shell("head", A, "f", (0, 1.45, 0), .010, trim="f"); fluff(k, "head", A[-1], .011, closed=False); c = hp(np.array(1.530), np.array(0.0), .034); k.blob("head", c, (.013, .013, .005), "gold"); k.blob("head", c + (0, 0, .004), (.008, .008, .005), "gem"); done(k)
def lt_kaska():
    k = new("lt_kaska"); k.tile("s", .82, .18, fab("f0a51e", "rubber", dark="b8680f", lite="ffe28a", fold=.3)); A = dome(k, "s", C(1.508), .009, tall=.010, nu=72)
    for w in (-.34, 0, .34): p = np.array([hp(np.array(TOP - 1e-4 - (TOP - 1.530) * abs(q) ** 1.9), np.array((0.0 if q > 0 else pi) + (w if q > 0 else -w)), .010) + (0, .010 * (1 - abs(q) ** 1.9) ** .7, 0) for q in np.linspace(1, -1, 36)]); k.tube("head", p, .0068 if w == 0 else .0050, "s", n=8)
    a = np.linspace(-pi, pi, 72, endpoint=False); B = np.array([A[-1] + np.stack([np.sin(a), a * 0, np.cos(a)], 1) * ((.016 + .040 * np.clip(np.cos(a), 0, 1) ** 1.5) * v)[:, None] + (0, -.010 * v, 0) for v in np.linspace(0, 1, 5)]); k.shell("head", B, "s", (0, 1.6, 0), .004, True, .0036, "b", inner="dark", trim="s"); k.tube("head", A[-1] + (0, .006, 0), .0050, "bk", closed=True); k.tile("bk", .1, .05, fab("3a3438", "rubber"))
    c = hp(np.array(1.548), np.array(0.0), .020) + (0, .004, 0); X, Y, Z = np.eye(3); k.blob("head", c, (.026, .026, .016), "bk", n=8, m=18, p=.7); q = np.linspace(0, TW, 28, endpoint=False); k.tube("head", c + np.stack([np.cos(q) * .021, np.sin(q) * .021, np.full(28, .014)], 1), .0042, "silver", closed=True, n=8); k.tile("lamp", .05, .05, lampt); k.blob("head", c + (0, 0, .012), (.018, .018, .008), "lamp", n=8, m=16); done(k)
def lampt(w, h, p): t = T(w, h, p, rgb("fff3b8")); a = t.v / t.H; t.c = mix(rgb("ffffff"), rgb("ffd45a"), st(.2, 1, np.abs(a - .5) * 2)); t.m[..., 0] = .9; return t.out()
def lt_kastryulya():
    k = new("lt_kastryulya"); a = np.linspace(-pi, pi, 72, endpoint=False)
    def en(t): t.over(rgb("9fc0d8"), .5 * st(.5, 1, t.v / t.H)); t.over(rgb("ffffff"), .8 * np.exp(-((t.u / t.W - .40) / .02) ** 2)); d = np.hypot((t.u - t.W * .60) / 1.3, t.v - t.H * .55) + 2.0 * noise(t.h, t.w, 5, 5); t.over(rgb("2c3444"), 1 - st(7, 8.5, d)); t.m[..., 0] = .85
    k.tile("s", .90, .12, fab("eef4f6", "rubber", en, dark="b8ccd8", fold=.2)); f = lambda w, y: np.stack([w * .131 * np.sin(a), np.full(72, y), w * .152 * np.cos(a) - .014], 1); R = [f(1.0, 1.512), f(1.0, 1.53), f(1.0, 1.56), f(1.0, 1.60), f(1.0, 1.622), f(.985, 1.632), f(.95, 1.638)]; k.shell("head", np.array(R[::-1]), "s", (0, 1.55, -.01), .004, True, 0, "", inner="dark", trim="s"); k.grid("head", np.array([f(q, 1.638 + .001 * (1 - q)) for q in (.95, .7, .4, .02)]), "s", (0, 1.5, 0), True); k.tile("bl", .1, .05, fab("3b7aa6", "rubber", dark="20507a", lite="9fd4f0")); k.tube("head", f(1.01, 1.511), .0062, "bl", closed=True, n=8); k.tube("head", f(.955, 1.638), .0026, "bl", closed=True)
    for sg in (1, -1): q = np.linspace(-1, 1, 14); k.tube("head", np.stack([sg * (.128 + .040 * (1 - np.abs(q) ** 2.6)), np.full(14, 1.585), -.014 + q * .040], 1), .0085, "bl", n=8, flat=.7); [k.blob("head", (sg * .131, 1.585, -.014 + z * .040), (.006, .012, .013), "bl") for z in (1, -1)]
    done(k)
def lt_maska():
    k = new("lt_maska"); c = np.array((-.092, 1.548, .064)); n = nz(np.array((-.62, .42, .66))); X = nz(np.cross((0, 1, 0), n)); X = X @ rot(n, np.radians(-14)).T; Y = np.cross(n, X)
    def face(t):
        a = 2 * (t.u / t.W - .5); b = 2 * (t.v / t.H - .5); t.over(rgb("a8b8ea"), .55 * st(.55, 1.05, np.hypot(a, b)))
        for s in (-1, 1): d = np.hypot((a - s * .36) / .20, (b + .08) / (.25)); t.over(rgb("1c1a30"), 1 - st(.9, 1.0, d)); t.over(rgb("8fb4ff"), 1 - st(.12, .22, np.hypot((a - s * .36 - .05) / 1, (b + .16) / 1))); t.over(rgb("86a2ee"), (1 - st(.03, .05, np.abs(a - s * .36))) * st(.18, .2, b) * (1 - st(.55, .6, b)))
        t.over(rgb("1c1a30"), 1 - st(.9, 1.0, np.hypot(a / .11, (b - .50) / .15))); t.over(rgb("7a92e6"), 1 - st(.8, 1.0, np.abs(a) / .09 + np.abs(b + .62) / .20)); t.m[..., 0] = .7
    k.tile("f", .15, .18, fab("f2f5ff", "rubber", face, fold=.0)); w, h = .068, .084
    A = np.array([[c + X * (u * w * (1 - .12 * max(v, 0) ** 2) * np.sqrt(1 - .5 * v * v) * 1.0) - Y * v * h * np.sqrt(1 - .28 * u * u) + n * (.034 * (1 - u * u) * (1 - .6 * v * v) + .010 * np.exp(-(u / .16) ** 2 - ((v - .12) / .26) ** 2)) for u in np.linspace(-1, 1, 17)] for v in np.linspace(-1, 1, 19)]); k.shell("head", A, "f", c - n * .06, .004, trim="silver", gold=.0024)
    for sg in (1, -1): q = np.linspace(0, 1, 12); p = c + X * sg * w * .93 + n * .002; k.tile("rb", .05, .2, fab("7f94d8", deco=lambda t: t.mul(1.15 - .3 * t.v / t.H))); A = np.array([[p + X * sg * (.012 * np.sin(z * 5)) + np.array((0, -.10 * z, -.01 * z)) + n * (.004 + .006 * np.sin(z * 6)) + X * e for e in (-.007, 0, .007)] for z in q]); k.shell("head", A, "rb", c - n, .0015, trim="rb")
    b = np.linspace(0, TW, 60, endpoint=False); k.tube("head", hp(1.530 + .030 * np.cos(b + .8), b, .004), .0036, "rb", closed=True, flat=.6); done(k)
def lt_ochki():
    k = new("lt_ochki"); k.tile("s", .82, .26, fab("8a5230", "leather", lambda t: ([seamv(t, t.W * q) for q in (.0, .22, .5, .78, 1)], hem(t, ((5, 1.2, "4a2719"),))))); r = rimf(1.512, 1.352, 1.40); dome(k, "s", r, .006, nu=72, nv=22, low=.05); k.tile("fur", .06, .16, fab("efe3cc", "fur", dark="cdb795", lite="fffaf0")); a = np.linspace(-pi, pi, 80, endpoint=False); fluff(k, "head", hp(r(a), a, .008, .05), .0085)
    b = np.linspace(-pi, pi, 60, endpoint=False); y = 1.540 - .030 * st(.6, 2.2, fr(b)); k.shell("head", np.array([hp(y + .012 - .024 * v, b, .010) for v in (0, .5, 1)]), "leather", (0, 1.5, 0), .002, True, 0, "", inner=None, trim="leather"); k.tile("lens", .05, .05, lambda w, h, p: lens(w, h, p)); q = np.linspace(0, TW, 30, endpoint=False)
    for sg in (1, -1):
        c = hp(np.array(1.545), np.array(sg * .30), .020); n = nz(np.array((sg * .30, .28, .95))); X = nz(np.cross((0, 1, 0), n)); Y = np.cross(n, X); O = lambda r, d: c + np.outer(np.cos(q) * r * 1.1, X) + np.outer(np.sin(q) * r, Y) + n * d; k.shell("head", np.array([O(.036, -.012), O(.035, -.002), O(.031, .008), O(.027, .010)]), "dk", c, .003, True, 0, "", inner=None, trim="dk"); k.tube("head", O(.027, .011), .0042, "gold", closed=True, n=8); k.blob("head", c + n * .008, (.0285, .0055, .026), "lens", (X, n, Y), n=8, m=20)
    k.tile("dk", .2, .05, fab("5b3524", "leather")); c = hp(np.array(1.545), np.array(0.0), .022); k.tube("head", [c + (-.010, 0, -.002), c + (0, .003, .002), c + (.010, 0, -.002)], .0048, "gold", n=8)
    for sg in (1, -1): p = hp(np.array(1.356), np.array(sg * 1.55), .010, .05); k.tube("head", [p, p + (sg * .002, -.03, .006), p + (-sg * .002, -.062, .010)], .0042, "leather", n=6); k.blob("head", p + (-sg * .002, -.066, .010), (.007, .010, .004), "gold")
    done(k)
def lens(w, h, p): t = T(w, h, p, rgb("7fd0ee")); a = t.v / t.H; t.c = mix(rgb("d8f8ff"), rgb("3a8cc0"), st(.1, .9, a)); t.over(rgb("ffffff"), .9 * (1 - st(.03, .05, np.abs(t.u / t.W - .3 - .3 * a)))); t.m[..., 0] = .95; return t.out()
def lt_protivogaz():
    k = new("lt_protivogaz"); gn = fab("5c6b45", "rubber", dark="343f2a", lite="9fb07c", fold=.4); k.tile("s", .30, .14, gn); q = np.linspace(0, TW, 30, endpoint=False); b = np.linspace(-pi, pi, 60, endpoint=False)
    # полумаска: нос и рот; глаза видны
    A = np.array([[(.069 * np.sin(f) * (1 - .30 * v ** 2) * (1 + .1 * np.sin(v * pi)), 1.413 - .006 * abs(np.sin(f)) - .080 * v + .012 * np.cos(f) * (1 - v), .024 + (.108 + .020 * np.sin(v * pi * .9)) * np.cos(f) * (1 - .10 * v * v)) for f in np.linspace(-1.30, 1.30, 23)] for v in np.linspace(0, 1, 10)]); k.shell("head", A, "s", (0, 1.40, .0), .004, trim="bk", gold=.0036); k.tile("bk", .1, .05, fab("2e2c30", "rubber"))
    for sg in (1, -1): c = np.array((sg * .050, 1.372, .112)); n = nz(np.array((sg * .72, -.22, .66))); X = nz(np.cross((0, 1, 0), n)); Y = np.cross(n, X); O = lambda r, d: c + np.outer(np.cos(q) * r, X) + np.outer(np.sin(q) * r, Y) + n * d; k.shell("head", np.array([O(.022, -.012), O(.022, .004), O(.0245, .006), O(.0245, .022), O(.021, .024)]), "si", c, .003, True, 0, "", inner=None, trim="si"); k.grid("head", np.array([O(.021, .024), O(.012, .0245), O(.001, .025)]), "gr", c, True)
    k.tile("si", .16, .06, steel(None, 2, True)); k.tile("gr", .05, .05, fab("8a929e", "steel", lambda t: t.over(rgb("22242c"), (1 - st(1.2, 1.9, np.hypot((t.u % 7) - 3.5, (t.v % 7) - 3.5)))))); c = np.array((0, 1.372, .152)); k.blob("head", c, (.013, .013, .008), "bk"); k.blob("head", c + (0, 0, .005), (.008, .008, .006), "si")
    # очки на лбу и ремни
    for y0, y1 in ((1.548, 1.505), (1.400, 1.440)): y = y0 + (y1 - y0) * st(.5, 2.4, fr(b)); m = np.ones(60, bool) if y0 > 1.5 else fr(b) > 1.05; g = hp(y[m], b[m], .006 - .013 * st(.9, 1.7, fr(b[m]))); k.shell("head", np.roll(np.array([g + (0, w, 0) for w in (.009, 0, -.009)]), -int(m.sum() / 2) if False else 0, 1) if y0 > 1.5 else np.array([np.concatenate([g[b[m] > 0], g[b[m] < 0]]) + (0, w, 0) for w in (.008, 0, -.008)]), "bk", (0, 1.48, 0), .002, bool(y0 > 1.5), 0, "", inner=None, trim="bk")
    k.tile("lens", .05, .05, lambda w, h, p: amber(w, h, p))
    for sg in (1, -1): c = hp(np.array(1.548), np.array(sg * .30), .017); n = nz(np.array((sg * .30, .28, .95))); X = nz(np.cross((0, 1, 0), n)); Y = np.cross(n, X); O = lambda r, d: c + np.outer(np.cos(q) * r, X) + np.outer(np.sin(q) * r, Y) + n * d; k.shell("head", np.array([O(.036, -.012), O(.035, 0), O(.030, .010)]), "s", c, .003, True, 0, "", inner=None, trim="s"); k.tube("head", O(.028, .010), .0040, "silver", closed=True, n=8); k.blob("head", c + n * .008, (.027, .005, .027), "lens", (X, n, Y), n=8, m=20)
    done(k)
def amber(w, h, p): t = T(w, h, p, rgb("f2c14a")); a = t.v / t.H; t.c = mix(rgb("fff2b8"), rgb("d8862a"), st(.1, .9, a)); t.over(rgb("ffffff"), .9 * (1 - st(.03, .05, np.abs(t.u / t.W - .3 - .3 * a)))); t.m[..., 0] = .95; return t.out()
def lt_roga():
    k = new("lt_roga"); k.tile("s", .82, .18, fab("7d6150", "fur", dark="4a362e", lite="b3957c")); k.tile("fur", .06, .16, fab("f1ece2", "fur", dark="cbc2b6", lite="ffffff")); r = rimf(1.512, 1.440, 1.430); dome(k, "s", r, .010, rough=.004, nu=72, nv=24); a = np.linspace(-pi, pi, 80, endpoint=False); fluff(k, "head", hp(r(a) + .004, a, .014), .017, n=12)
    def ice(t): a = t.u / t.W; t.c = mix(rgb("6fa6cc"), rgb("f2fcff"), st(0, .9, a)); t.over(rgb("3f739c"), .5 * (1 - st(.6, 1.4, np.abs((t.u % 11) - 5.5))) * (1 - a)); t.m[..., 0] = .9
    k.tile("horn", .24, .10, fab("bfe2f4", "rubber", ice, fold=.2)); s = len(k.parts); b = hp(np.array(1.548), np.array(1.42), .004); q = np.linspace(0, 1, 22); p = b + np.stack([.085 * np.sin(q * 1.9) + .012 * q, -.012 * np.sin(q * pi) + .165 * q ** 1.7, .030 * np.sin(q * 2.2)], 1); k.tube("head", p, .0215 * (1 - q) ** .75 + .0008 + .0012 * np.sin(q * 70) * (1 - q), "horn", n=12); k.tube("head", b + np.stack([np.full(24, .010), np.cos(np.linspace(0, TW, 24, endpoint=False)) * .022, np.sin(np.linspace(0, TW, 24, endpoint=False)) * .022], 1), .0050, "gold", closed=True, n=8); k.mirror(s)
    c = hp(np.array(1.530), np.array(0.0), .030); k.blob("head", c, (.013, .017, .006), "gold"); k.blob("head", c + (0, 0, .004), (.008, .011, .006), "gem"); done(k)
def m_straw(t): x = np.sin(t.u * .85 + .9 * np.sin(t.v * 1.1)) ; y = (t.v % 6.2) / 6.2; t.mul(.80 + .26 * np.sin(y * pi)); t.mul(1 + .10 * x); t.over(rgb("fff0b8"), .35 * st(.6, 1, x) * st(.2, .6, y))
def lt_solomennaya():
    k = new("lt_solomennaya"); a = np.linspace(-pi, pi, 84, endpoint=False); k.tile("s", .85, .17, fab("e6bd5c", deco=m_straw, dark="a8752c", lite="fbe4a0", fold=.4)); A = dome(k, "s", C(1.515), .008, nu=84, tall=.014); D = np.stack([np.sin(a), a * 0, np.cos(a)], 1)
    B = np.array([A[-1] + D * (.128 * v) + np.stack([a * 0, .016 * np.sin(v * pi) - .026 * v ** 1.3 + .013 * v * v * np.sin(a * 3 + .6) + .007 * v * v * np.sin(a * 7), a * 0], 1) for v in np.linspace(0, 1, 10)]); k.tile("br", 1.2, .13, fab("e6bd5c", deco=m_straw, dark="a8752c", lite="fbe4a0", fold=.4)); k.shell("head", B, "br", (0, 1.7, 0), .003, True, 0, "", inner=None, trim="br"); k.grid("head", B - (0, .003, 0), "br", (0, 1.8, 0), True); k.tube("head", B[-1], .0040, "br", closed=True)
    k.tile("rb", .84, .03, fab("c23a44", deco=lambda t: hem(t, ((3, 1, "ff9a90"), (t.H - 3, 1, "ff9a90"))))); k.shell("head", np.array([hp(1.5175 + .026 * v, a, .0115) + (0, .001, 0) for v in np.linspace(1, 0, 4)]), "rb", (0, 1.5, 0), .001, True, 0, "", inner=None, trim="rb")
    c = hp(np.array(1.531), np.array(1.9), .015); n = nz(c - (0, 1.531, 0)); X = nz(np.cross((0, 1, 0), n)); k.tile("bow", .06, .05, fab("c23a44", fold=1.2))
    for sg in (1, -1): k.blob("head", c + X * sg * .022 + n * .004, (.022, .014, .007), "bow", (nz(X + np.array((0, sg * .25, 0))), np.array((0, 1., 0)), n)); A = np.array([[c + X * sg * (.006 + .020 * v) + np.array((0, -.070 * v + .02 * v * v, 0)) + n * (.006 + .034 * v) + X * w for w in (-.008, 0, .008)] for v in np.linspace(0, 1, 8)]); k.shell("head", A, "bow", (0, 1.5, 0), .0015, trim="bow")
    k.blob("head", c + n * .006, (.008, .010, .007), "bow"); flower(k, "head", hp(np.array(1.534), np.array(-.55), .018), hp(np.array(1.534), np.array(-.55), .05) - hp(np.array(1.534), np.array(-.55), .0), .021, "wh"); k.tile("wh", .03, .03, fab("fff8ec", fold=.3)); done(k)
def lt_venok():
    k = new("lt_venok"); a = np.linspace(-pi, pi, 70, endpoint=False); y = lambda q: 1.525 - .022 * st(.6, 2.6, fr(q)); k.tile("st", .1, .05, fab("5f9a44", fold=1)); k.tile("lf", .04, .02, fab("74b04c", deco=lambda t: t.line(np.abs(t.v - t.H / 2), 0, .8, rgb("c6e68a")), dark="3a6e38"))
    for i in range(3): k.tube("head", hp(y(a) + .005 * np.sin(a * 14 + i * 2.1), a, .010 + .005 * np.cos(a * 14 + i * 2.1)), .0034, "st", closed=True)
    for n, c in (("c0", "ffffff"), ("c1", "f58aa8"), ("c2", "7f9df0"), ("c3", "ffd35c"), ("c4", "e85a62"), ("c5", "b583e6")): k.tile(n, .03, .03, fab(c, fold=.35))
    r = RS(11)
    for i, q in enumerate(np.linspace(-pi, pi, 19, endpoint=False) + .02):
        p = hp(np.array(y(q) + .004 * (-1) ** i), np.array(q), .017); n = nz(p - (0, 1.50, -.01)) + (0, .25, 0); flower(k, "head", p, n, (.0225, .0175, .020)[i % 3], "c%d" % ((i * 5 + i // 4) % 6), "gold" if (i * 5 + i // 4) % 6 != 3 else "bk", 5 + i % 2)
        for s in (1, -1): b = hp(np.array(y(q + .11) + s * .012), np.array(q + .11), .014); m = nz(b - (0, 1.50, -.01)); X = nz(np.cross((0, 1, 0), m)); D = nz(X * r.choice([1, -1]) + np.array((0, s * .8, 0)) + m * .3); k.blob("head", b + D * .010, (.017, .0018, .0075), "lf", (D, nz(np.cross(np.cross(D, m), D)), nz(np.cross(D, m))), n=5, m=8)
    k.tile("bk", .03, .03, fab("8a5a2c", fold=.2)); done(k)

# ───── НА НОГИ ─────
def m_boot(t): 
    c = t.W / 2; s = t.u; t.over(rgb("c08a55"), .35 * np.exp(-((s - c) / 9) ** 2)); [seamv(t, t.W * q) for q in (.25, .75)]
def strapb(k, y, off, tile="leather", b="gold", wd=.010):
    a = np.linspace(-pi, pi, 28, endpoint=False); f = lambda yy, o: (lambda s: np.stack([s[0] + (s[1] + o) * np.sin(a), np.full(28, yy), (s[2] + s[3]) / 2 + ((s[2] - s[3]) / 2 + o) * np.cos(a)], 1))(SHAFT(yy)); A = np.array([f(y + wd - 2 * wd * v, off) for v in (0, .5, 1)]); k.shell("boot.L", A, tile, (.045, y, -.03), .003, True, 0, "", inner=None, trim=tile); p = A[1][19]; n = nz((p - (.045, y, -.03)) * (1, 0, 1)); X = np.cross((0, 1, 0), n); q = np.linspace(0, TW, 16, endpoint=False); g = lambda a: np.sign(a) * np.abs(a) ** .5; k.tube("boot.L", p + n * .003 + np.outer(g(np.cos(q)) * .011, X) + np.outer(g(np.sin(q)) * .013, (0, 1, 0)), .0024, b, closed=True)
def bootbase(n, col, kind="calf", top=.42, off=.004, deco=m_boot, **a):
    k = new(n); k.tile("b", .30, .52, fab(col, kind, deco, fold=1.2)); A = boot(k, "b", top, off, **a); k.tile("sole", .5, .03, lambda w, h, p: leather(w, h, p, LEA_D * .85)); return k, A
def boots():
    k, A = bootbase("boots", "7c4a2c", top=.385); sole(k, "sole", .013); k.tile("cuff", .30, .07, P.cuff); B = np.array([cuffring(A, 0, o) + (0, y, 0) for o, y in ((.002, .010), (.008, .012), (.012, .004), (.013, -.020), (.012, -.050))]); k.shell("boot.L", B, "cuff", (.05, .37, -.03), .003, True, 0, "", inner=None, trim="cuff"); strapb(k, .265, .006); strapb(k, .160, .006); k.mirror(0); done(k)
def swift_boots():
    k, A = bootbase("swift_boots", "8c5a34", top=.40, tip=.022, toelen=.012, dy=lambda a: .030 * np.cos(a)); sole(k, "sole", .011, tip=.022, toelen=.012); k.tube("boot.L", A[0], .0050, "gold", closed=True, n=8); strapb(k, .150, .006); k.tile("vine", .20, .20, fab("8c5a34", "leather", inlayc)); k.tile("feather", .034, .13, lambda w, h, p: P.feather(w, h, p))
    r0 = np.array((.082, .165, -.040))
    for i, (an, L, wd) in enumerate(((66, .120, .0145), (48, .135, .0155), (30, .130, .0155), (12, .108, .0145), (-6, .080, .013))):
        an = np.radians(an); D = nz(np.array((.22, np.sin(an), -np.cos(an)))); U = nz(np.cross((1, 0, 0), D)); b = r0 + np.array((.002 + .0014 * (4 - i), .010 - .005 * i, 0)); k.grid("boot.L", np.array([[b + D * L * v + U * (u * wd * np.sin(min(1, v * .96 + .16) * pi * .93) ** .6 + .014 * v * v) + np.array((.014 * v * v + .003 * (1 - u * u), 0, 0)) for u in np.linspace(-1, 1, 5)] for v in np.linspace(1, 0, 10)]), "feather", (0, .16, 0))
    k.blob("boot.L", r0 + (.004, 0, .004), (.007, .015, .015), "gold"); k.blob("boot.L", r0 + (.009, 0, .004), (.005, .008, .008), "gem"); k.mirror(0); done(k)
def valenki():
    k, A = bootbase("valenki", "a49c94", "cloth", .40, .012, deco=lambda t: (t.mul(1 + .05 * noise(t.h, t.w, 2, 2)), t.over(rgb("c23a44"), .95 * snow(t, t.W * .5, t.H * .22, 17)), hem(t, ((8, 5, "c23a44"), (16, 1.6, "f1ece2")), False)), toe=1.12, crease=.003, rough=.0025, th=.006); k.tile("rub", .5, .03, fab("3a3438", "rubber")); sole(k, "rub", .020, off=.013, toe=1.10); k.tube("boot.L", A[0], .0075, "b", closed=True, n=8); k.mirror(0); done(k)
def snow(t, x, y, r):       # вышитая снежинка
    L = []
    for i in range(6): a = i * pi / 3; d = np.array((np.cos(a), np.sin(a))); L.append([(x, y), tuple(np.array((x, y)) + d * r)]); [L.append([tuple(np.array((x, y)) + d * r * q), tuple(np.array((x, y)) + d * r * q + np.array((np.cos(a + s), np.sin(a + s))) * r * .32)]) for q in (.45, .72) for s in (.8, -.8)]
    return lines(t, L, 1.7)
def lt_galoshi():
    k, A = bootbase("lt_galoshi", "3f9a52", "rubber", .275, .008, deco=lambda t: (hem(t, ((6, 9, "2a6e3a"),), False), t.over(rgb("d8ffd0"), .6 * np.exp(-((t.u - t.W * .6) / 3) ** 2) * st(.1, .2, t.v / t.H) * (1 - st(.3, .4, t.v / t.H)))), toe=1.14, wide=.006); k.tile("sl", .5, .03, fab("2a5c34", "rubber")); sole(k, "sl", .017, off=.010, toe=1.12); k.tube("boot.L", A[0], .0052, "sl", closed=True, n=8)
    k.tile("fr", .05, .04, fab("86cf4a", "rubber", dark="4c9434", lite="e2ffae")); k.tile("wh", .02, .02, fab("ffffff", "rubber", fold=0)); k.tile("bl", .02, .02, fab("1c2420", "rubber", fold=0)); c = np.array((.045, .066, .094)); k.blob("boot.L", c, (.026, .016, .022), "fr")      # лягушка на носке
    for s in (1, -1): e = c + (s * .014, .016, .004); k.blob("boot.L", e, .0095, "fr"); k.blob("boot.L", e + (s * .001, .002, .004), .0072, "wh"); k.blob("boot.L", e + (s * .001, .002, .0090), (.0036, .0042, .003), "bl"); k.blob("boot.L", c + (s * .024, -.010, .006), (.010, .006, .012), "fr")
    k.tube("boot.L", [c + (-.012, -.001, .0205), c + (0, -.004, .0235), c + (.012, -.001, .0205)], .0013, "bl"); k.mirror(0); done(k)
def lt_kedy():
    k, A = bootbase("lt_kedy", "d03c40", "cloth", .150, .004, deco=lambda t: (hem(t, ((3.5, 1, "fff3e6"),), False), t.over(rgb("a82830"), .5 * np.exp(-((t.u - t.W / 2) / 11) ** 2))), toe=1.10); k.tile("wh", .5, .03, fab("fbf6ec", "rubber", lambda t: hem(t, ((8, 1.6, "d03c40"),)), fold=.1)); sole(k, "wh", .024, off=.0075, toe=1.10); k.tile("lace", .1, .02, fab("ffffff", fold=.2))
    B = np.array([A[i][:, :] for i in range(-5, 0)]); c = B.mean(1, keepdims=True); k.shell("boot.L", c + (B - c) * 1.10 + (0, .001, .003), "wh", (.045, .02, .09), .002, True, 0, "", inner=None, trim="wh"); m = len(A)      # резиновый носок
    for i in range(m - 11, m - 5): p = A[i]; l, r = p[14 + 4], p[14 - 4]; o = nz(p[14] - p.mean(0)) * .004; l2, r2 = A[i + 1][18], A[i + 1][10]; k.tube("boot.L", [l + o, (l + r2) / 2 + o * 1.9, r2 + o], .0026, "lace"); k.tube("boot.L", [r + o, (r + l2) / 2 + o * 1.7, l2 + o], .0026, "lace")
    t0 = A[m - 11][14] + (0, .004, .004)
    for s in (1, -1): q = np.linspace(0, TW * .92, 14); k.tube("boot.L", t0 + np.stack([s * (.013 * (1 - np.cos(q))), .006 * np.sin(q) - .004 * (1 - np.cos(q)), .004 + .003 * np.sin(q / 2)], 1), .0022, "lace")
    k.tile("sock", .28, .06, fab("fbf6ec", deco=lambda t: (hem(t, ((10, 3, "d03c40"), (16, 3, "3c62b0")), False), t.mul(.92 + .1 * (np.sin(t.u * 1.8) > 0))))); a = np.linspace(-pi, pi, 28, endpoint=False); f = lambda y, o: (lambda s: np.stack([s[0] + (s[1] + o) * np.sin(a), np.full(28, y), (s[2] + s[3]) / 2 + ((s[2] - s[3]) / 2 + o) * np.cos(a)], 1))(SHAFT(y)); k.shell("boot.L", np.array([f(.205 - .06 * v, .000) for v in np.linspace(0, 1, 5)]), "sock", (.045, .18, -.03), .003, True, 0, "", inner="dark", trim="sock"); k.mirror(0); done(k)
def lt_koshki():
    k, A = bootbase("lt_koshki", "5c4a70", "calf", .34, .005); sole(k, "sole", .014); k.tile("fur", .06, .16, fab("efe3cc", "fur", dark="cdb795", lite="fffaf0")); fluff(k, "boot.L", A[0], .013); k.tile("or", .3, .03, fab("e98a2c", "leather", lambda t: t.stitch(np.abs(t.v - t.H / 2), t.u, 0, rgb("fff0cc")))); strapb(k, .235, .008, "or", "silver"); strapb(k, .150, .008, "or", "silver")
    m = len(A); k.shell("boot.L", np.array([cuffring(A, i, .003) for i in (m - 7, m - 6)]), "or", (.045, .04, .05), .002, True, 0, "", inner=None, trim="or")
    for x, z, dx in ((-.022, .118, -.2), (-.004, .130, -.05), (.016, .130, .1), (.034, .116, .3)): b = np.array((.040 + x, .022, z)); q = np.linspace(0, 1, 7); k.tube("boot.L", b + np.stack([dx * .03 * q, .012 * np.sin(q * pi) - .020 * q ** 2, .036 * q], 1), .0068 * (1 - q) ** .7 + .0006, "silver", n=7)
    for x, z in ((.020, .05), (.062, .05), (.022, -.05), (.060, -.05), (.018, .09), (.068, .09)): k.tube("boot.L", [(x, .006, z), (x, -.010, z)], [.005, .0006], "silver", n=6)
    k.mirror(0); done(k)
def lt_lasty():
    k, A = bootbase("lt_lasty", "2a8aa0", "rubber", .150, .005, deco=lambda t: hem(t, ((6, 6, "f2c14a"),), False)); k.tile("fin", .24, .26, fab("35b8cc", "rubber", lambda t: (t.mul(.85 + .22 * np.cos((t.u / t.W - .5) * TW * 3.5)), t.over(rgb("c8fbff"), .35 * st(.6, 1, np.cos((t.u / t.W - .5) * TW * 3.5))), hem(t, ((5, 4, "1c6a84"),))), dark="1c6a84", lite="a8f4f8", fold=.3))
    U = np.linspace(-1, 1, 29); T_ = []
    for v in np.linspace(0, 1, 12): w = .040 + .058 * v ** .8; T_.append([(.045 + .010 * v + u * w, .020 + .004 * np.cos(u * pi * 3.5) * v + .010 * v + .012 * (1 - v), .070 + .165 * v - .030 * v * u * u + .012 * v * np.cos(u * pi * 3.5)) for u in U])
    k.shell("boot.L", np.array(T_), "fin", (.045, -.2, .1), .005, trim="fin"); k.tile("sl", .5, .03, fab("1c6a84", "rubber")); sole(k, "sl", .012, off=.006); m = len(A); k.shell("boot.L", np.array([cuffring(A, i, .003) for i in range(m - 10, m - 8)]), "yl", (.045, .06, .0), .002, True, 0, "", inner=None, trim="yl"); k.tile("yl", .3, .03, fab("f2c14a", "rubber")); k.mirror(0); done(k)
def lt_tapki():
    k = new("lt_tapki"); k.tile("fur", .06, .16, fab("e6daf4", "fur", dark="a898c8", lite="ffffff")); k.tile("b", .30, .30, fab("e6daf4", "fur", dark="a898c8", lite="ffffff")); A = boot(k, "b", .150, .010, toe=1.22, rough=.004, th=.004); k.tile("sl", .5, .03, fab("8d7cb0")); sole(k, "sl", .012, off=.013, toe=1.2); fluff(k, "boot.L", A[0], .012); k.tile("pk", .03, .06, fab("f58aa8")); k.tile("bl", .02, .02, fab("1c1a30", "rubber", fold=0))
    c = np.array((.046, .060, .098)); k.blob("boot.L", c, (.040, .030, .036), "b", n=10, m=16)
    for s in (1, -1):      # уши, глазки
        D = nz(np.array((s * .22, 1, -.42))); X = nz(np.cross(D, (0, 0, 1))); Z = np.cross(X, D); e = c + (s * .017, .052, -.014); k.blob("boot.L", e, (.0110, .036, .0065), "b", (X, D, Z)); k.blob("boot.L", e + Z * np.sign(Z[2]) * .0045, (.0062, .027, .0040), "pk", (X, D, Z)); k.blob("boot.L", c + (s * .016, .010, .031), (.0052, .0068, .004), "bl"); k.blob("boot.L", c + (s * .017, .013, .0345), .0018, "wh")
    k.tile("wh", .02, .02, fab("ffffff", fold=0)); k.blob("boot.L", c + (0, .001, .036), (.0055, .004, .004), "pk"); k.blob("boot.L", (.043, .065, -.088), .017, "fur"); k.mirror(0); done(k)

ALL = {f.__name__: f for f in (padded, mail, tulup, nakidka, lt_dozhdevik, lt_kurtka, lt_mantiya, lt_mundir, lt_pancir, lt_shuba, hood, kettle_hat, ushanka, lt_kaska, lt_kastryulya, lt_maska, lt_ochki, lt_protivogaz, lt_roga, lt_solomennaya, lt_venok, boots, swift_boots, valenki, lt_galoshi, lt_kedy, lt_koshki, lt_lasty, lt_tapki)}
