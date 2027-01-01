# Собирает аниме-вещи: python make.py [armor helmet greaves mech] → models/anime_gear/*.glb   (нужны numpy, scipy, pillow, trimesh, embreex)
from kit import *
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, "..", "..", "models", "anime_gear"); os.makedirs(OUT, exist_ok=True)
J = {"shoulder": (.082, 1.247, -.005), "elbow": (.322, 1.236, -.003), "hand": (.556, 1.235, .016), "knee": (.048, .498, -.005), "ankle": (.038, .092, -.027), "thigh": (.069, .861, .001)}
pi = np.pi
def body_ring(prof, y, th, off=0.0, n=2.35, ridge=0.0, rw=0.5):      # кольцо вокруг туловища: ширина, перед, спина по высоте
    w, f, b = prof(y).T if np.ndim(y) else prof(y); w = w + off; f = f + off; b = b - off; c = (f + b) / 2; h = (f - b) / 2; q = 2 / n
    x = w * np.sign(np.sin(th)) * np.abs(np.sin(th)) ** q; z = c + h * np.sign(np.cos(th)) * np.abs(np.cos(th)) ** q
    a = np.abs((th + pi) % (2 * pi) - pi); return np.stack([x, np.broadcast_to(y, x.shape), z + ridge * np.clip(1 - a / rw, 0, 1) ** 1.3], -1)
def band_(prof, top, bot, nv, nu, off=0.0, th0=-pi, th1=pi, closed=True, bulge=0.0, **k):   # top(θ), bot(θ) — края
    th = np.linspace(th0, th1, nu, endpoint=not closed); a, b = top(th), bot(th); R = []
    for i in range(nv):
        v = i / (nv - 1); R.append(body_ring(prof, a + (b - a) * v, th, off(v) if callable(off) else off + bulge * np.sin(v * pi), **k))
    return np.array(R)
C = lambda v: (lambda th: np.full_like(th, v))
fr = lambda th: np.abs((th + pi) % (2 * pi) - pi)      # угол от переда
MID = (0, 1.1, .03)

def common(k):
    k.tile("gold", .10, .05, P.gold); k.tile("lining", .05, .05, lambda w, h, p: leather(w, h, p, rgb("3a2a2c"))); k.tile("gem", .05, .03, P.gem)
    k.tile("leather", .30, .05, P.strap)
def leather(w, h, p, c, st_=False):
    t = T(w, h, p, c); t.leather(1.1, .3); return t.out()

# ───── роспись частей ─────
def m_breast(t):
    # кираса: раскрыта кольцом, перед — в середине
    c = t.W / 2; L = []
    for s in (-1, 1):
        X = lambda v: c + s * v
        L += [scroll(X(34), t.H * .50, 15, pi if s > 0 else 0, s, 1.3), scroll(X(47), t.H * .30, 10, pi if s > 0 else 0, -s, 1.2), scroll(X(20), t.H * .72, 10, 0 if s > 0 else pi, -s, 1.1), scroll(X(66), t.H * .56, 9, pi if s > 0 else 0, s, 1.2)]
        q = np.linspace(0, 1, 40); L.append([(X(8 + 62 * a), t.H * (.86 - .62 * a + .10 * np.sin(a * 6))) for a in q]); L.append([(X(9 + 30 * a), t.H * (.86 - .15 * a ** .5)) for a in q])
        for a in (.25, .45, .65, .85): x, y = X(8 + 62 * a), t.H * (.86 - .62 * a + .10 * np.sin(a * 6)); L.append([(x, y), (x + s * 3, y - 5), (x + s * 8, y - 6), (x + s * 5, y - 1), (x, y)])
    inlay(t, lines(t, L, 1.1)); d = np.abs(t.u - c); t.over(STEEL_L, .5 * np.exp(-(d / 2.2) ** 2)); t.over(STEEL_D, .28 * np.exp(-((d - 7) / 5) ** 2))
    # спина: киль и две дуги
    b = np.minimum(t.u, t.W - t.u); t.line(b, 0, 1.4, STEEL_D); t.line(np.abs(b - 34 - 8 * np.cos(t.v / t.H * 3)), 0, 1.0, STEEL_D, .8)
def m_belly(t):
    c = t.W / 2; L = []
    for s in (-1, 1): L += [scroll(c + s * 18, t.H * .52, 8, pi if s > 0 else 0, s, 1.2), scroll(c + s * 38, t.H * .58, 7, pi if s > 0 else 0, -s, 1.2), [(c + s * (4 + 70 * q), t.H * (.68 - .02 * np.sin(q * 9))) for q in np.linspace(0, 1, 30)]]
    inlay(t, lines(t, L, 1.0))
def m_tasset(t):
    c = t.W / 2; L = [[(c, t.H * .24), (c, t.H * .80)], [(c, t.H * .40), (c + 7, t.H * .47), (c, t.H * .58), (c - 7, t.H * .47), (c, t.H * .40)]]
    for s in (-1, 1): L += [scroll(c + s * 5, t.H * .30, 9, pi if s > 0 else 0, s, 1.3), scroll(c + s * 5, t.H * .67, 9, pi if s > 0 else 0, -s, 1.3)]
    inlay(t, lines(t, L, 1.1)); t.over(STEEL_L, .35 * np.exp(-((t.u - c) / 3) ** 2))
def m_pad(t):
    c = t.W / 2; L = []
    for s in (-1, 1): L += [scroll(c + s * 12, t.H * .60, 11, pi if s > 0 else 0, s, 1.35), scroll(c + s * 34, t.H * .66, 9, pi if s > 0 else 0, -s, 1.3), scroll(c + s * 56, t.H * .70, 7, pi if s > 0 else 0, s, 1.2)]
    L.append([(q, t.H * .82 + 1.5 * np.sin(q * .25)) for q in np.linspace(6, t.W - 6, 120)]); inlay(t, lines(t, L, 1.1))
def m_arm(t):       # наруч: внешняя сторона — середина плитки
    c = t.W / 2; q = np.linspace(.16, .84, 60); L = [[(c + 6.5 * np.sin(a * 20), t.H * a) for a in q]]
    for i in range(5): a = .22 + i * .14; s = 1 if np.sin(a * 20) < 0 else -1; L.append(scroll(c + s * 3, t.H * a, 6.0, pi if s > 0 else 0, s, 1.2))
    inlay(t, lines(t, L, 1.0)); t.line(np.abs(np.abs(t.u - c) - 15), 0, .9, STEEL_D, .8); t.over(STEEL_L, .4 * np.exp(-((np.abs(t.u - c) - 17) / 2.0) ** 2))
def skirt(w, h, p):
    t = T(w, h, p, WINE * .84); a = t.v / t.H; t.cloth(1.2); f = np.cos(t.u / t.W * 2 * pi * 18); t.mul(1.02 + .20 * f * st(.05, .5, a)); t.over(WINE_D, .5 * st(.2, 1, -f) * st(.1, .7, a)); t.mul(.82 + .25 * st(0, .5, a)); y = t.H - t.v
    for q, wd, c in ((3.2, 3.6, GOLD), (8.0, 1.0, GOLD), (24, 1.0, GOLD)): t.over(c * (1 + .12 * f[..., None]), 1 - st(wd / 2, wd / 2 + .7, np.abs(y - q)))
    x = (t.u % 15) - 7.5; z = y - 16; d = np.abs(np.hypot(x, z) - 4.4); t.over(GOLD * 1.05, 1 - st(.4, 1.0, d)); t.over(CREAM, 1 - st(1.3, 1.9, np.abs(x) + np.abs(z))); t.m[..., 0] = .05; return cloth_out(t, 1 - st(.5, 1, np.zeros_like(a)))
def tabard(w, h, p):
    t = T(w, h, p, TEAL); a = t.v / t.H; t.cloth(1.1); f = np.sin(t.u / t.W * 2 * pi * 1.5 + 1); t.mul(1 + .10 * f); t.over(TEAL_D, .35 * st(.4, 1, a)); e = np.minimum(np.minimum(t.u, t.W - t.u), t.H - t.v)
    t.over(GOLD, 1 - st(1.6, 2.4, np.abs(e - 2.4))); t.over(CREAM * .95, 1 - st(.4, 1.0, np.abs(e - 6.6))); c = t.W / 2; L = [[(c, t.H * .30), (c, t.H * .86)]]
    for i, y in enumerate((.42, .55, .68, .80)):
        for s in (-1, 1): L.append(scroll(c + s * 3, t.H * y, 8.0 - i * .6, pi if s > 0 else 0, s if i % 2 else -s, 1.25))
    m = lines(t, L, 1.2); t.over(TEAL_D * .7, np.clip(gaussian_filter(m, 2) * 1.5 - m, 0, 1) * .6); t.over(rgb("f0cf83"), m); return t.out()

# ───── ЛАТЫ: кираса, набрюшник, пояс, юбка с пластинами, наплечники, локти, наручи ─────
CUIR = curve((.98, .100, .112, -.032), (1.02, .093, .118, -.033), (1.06, .093, .127, -.040), (1.10, .102, .138, -.052), (1.14, .114, .143, -.064), (1.18, .124, .132, -.073), (1.22, .124, .106, -.076), (1.25, .112, .082, -.072), (1.29, .080, .055, -.058))
HIPS = curve((.70, .196, .150, -.168), (.76, .184, .146, -.152), (.82, .168, .138, -.132), (.88, .146, .126, -.106), (.92, .128, .117, -.082), (.96, .110, .113, -.052), (1.0, .099, .112, -.032))
def armor():
    k = Kit("armor", 1450); common(k)
    top = lambda th: 1.232 + .034 * np.exp(-((fr(th) - .80) / .32) ** 2) - .062 * np.exp(-((fr(th) - 1.57) / .33) ** 2) + .022 * st(2.2, 2.9, fr(th))
    A = band_(CUIR, top, C(1.035), 14, 56, ridge=.007, rw=.55); k.tile("breast", .72, .215, steel(m_breast, 5, True)); k.shell("chest", A, "breast", MID, .004, True, .0036, "tb", inner=None)
    A = np.array([body_ring(curve((0, .098, .060, -.072), (.5, .074, .050, -.062), (1, .062, .050, -.056))(np.array(v)) * 0 + 0 if False else curve((1.238, .096, .070, -.070), (1.262, .074, .054, -.062), (1.288, .058, .050, -.054)), 1.288 - .05 * v, np.linspace(-pi, pi, 40, endpoint=False)) for v in np.linspace(0, 1, 6)])
    k.tile("collar", .40, .06, steel(None, 3, True)); k.shell("chest", A, "collar", (0, 1.26, 0), .003, True, .0028, "t", inner=None)
    # набрюшник: стрелкой вверх, поверх кирасы; ниже — узкая полоса
    A = band_(CUIR, lambda th: 1.052 + .058 * np.clip(1 - fr(th) / .75, 0, 1) ** 1.4 + .012 * np.clip(1 - (pi - fr(th)) / .8, 0, 1), C(1.004), 6, 56, .0055, ridge=.0075, rw=.55); k.tile("belly", .66, .085, steel(m_belly, 4, True)); k.shell("spine", A, "belly", MID, .004, True, .0030, "tb", inner=None)
    A = band_(HIPS, C(1.012), C(.972), 3, 48, .003); k.tile("lame", .66, .045, steel(None, 3, True)); k.shell("spine", A, "lame", (0, .99, .03), .003, True, .0, "", inner=None)
    # пояс и пряжка
    A = band_(HIPS, C(.992), C(.962), 5, 48, lambda v: .010 + .003 * np.sin(v * pi)); k.shell("hips", A, "leather", (0, .97, .03), .004, True, 0, "", inner=None, trim="leather")
    z = HIPS(.977)[1] + .016; q = np.linspace(0, 2 * pi, 24, endpoint=False); f = lambda a: np.sign(a) * np.abs(a) ** .45
    k.tube("hips", np.stack([f(np.cos(q)) * .025, .977 + f(np.sin(q)) * .023, np.full(24, z)], 1), .0040, "gold", closed=True, n=8); k.blob("hips", (0, .977, z), (.011, .013, .006), "gem"); k.tube("hips", np.stack([np.cos(q) * .0125, .977 + np.sin(q) * .0145, np.full(24, z + .001)], 1), .0022, "gold", closed=True)
    # юбка (узел skirt: игра сама делит её между тазом и ногами)
    def pl(v, th, off=0.0): return body_ring(HIPS, .962 - .222 * v - .012 * np.cos(th) * v + .0 * th, th, off + .010 * v ** .8 * np.cos(th * 18) + .006 * v * np.sin(th * 5 + 1))
    th = np.linspace(-pi, pi, 108, endpoint=False); A = np.array([pl(v, th) for v in np.linspace(0, 1, 8)]); k.tile("skirt", 1.10, .25, skirt); k.shell("skirt", A, "skirt", (0, .85, 0), .0015, True, 0, "", inner="skirtin", trim="gold"); k.tile("skirtin", .1, .1, lambda w, h, p: cloth_out(T(w, h, p, WINE_D * 1.1), 1))
    # полотнище спереди
    A = np.array([[body_ring(HIPS, .960 - (.262 + .022 * (1 - abs(u))) * v, np.array(u * (.30 - .02 * v)), .016 + .004 * np.sin(v * 5) + .004 * np.sin(u * 4 + v * 3) * v) for u in np.linspace(-1, 1, 7)] for v in np.linspace(0, 1, 9)]); k.tile("tabard", .092, .285, tabard); k.shell("skirt", A, "tabard", (0, .85, 0), .0018, trim="gold")
    # пластины фалды
    for i, (a, b) in enumerate(((.966, .930), (.938, .896))):
        A = band_(HIPS, C(a), lambda th, b=b: b - .010 * np.abs(np.sin(th * 3)) + .0 * th, 4, 72, .012 + .001 * i, th0=.42, th1=2 * pi - .42, closed=False); k.tile("fauld", .80, .050, steel(None, 3.2)); k.shell("hips", A, "fauld", (0, .93, 0), .0035, False, .0026, inner=None)
    # тассеты: на бёдрах спереди и сбоку, у каждой ноги
    s0 = len(k.parts); k.tile("tasset", .105, .165, steel(m_tasset, 5))
    for c, wd, y0, h, nd, o in ((.80, .33, .908, .150, "tas.L", .020), (1.62, .30, .905, .125, "tas.L", .021)):
        A = np.array([[body_ring(HIPS, y0 - h * v * (1 - .26 * abs(u) ** 1.6) - .0 * u, np.array(c + u * wd * (1 - .16 * v)), o + .010 * v + .006 * (1 - u * u)) for u in np.linspace(-1, 1, 9)] for v in np.linspace(0, 1, 8)]); k.shell(nd, A, "tasset", (0, .85, 0), .0035, False, .0032)
        for s in (-.45, .45): p, q_ = (body_ring(HIPS, y0 + dy, np.array(c + s * wd), o + .009) for dy in (.012, -.022)); k.tube(nd, [p, (p + q_) / 2 + (p - (0, .9, 0)) * .02, q_], .0055, "leather", n=6); k.blob(nd, q_ + (p - (0, p[1], 0)) * .02, .0045, "gold")
    # наплечник: лепится при опущенной руке, потом поворачивается
    s1 = len(k.parts); c = np.array((.104, 1.236, -.003)); rx, ry, rz = .064, .062, .072
    def sph(e, f, g=1.0, dy=0.0): return c + np.stack([rx * g * np.cos(e) * np.cos(f), ry * np.sin(e) + dy, rz * g * np.cos(e) * np.sin(f)], -1)
    k.tile("pad", .26, .115, steel(m_pad, 5)); k.tile("lam", .24, .045, steel(None, 3.5))
    for g, y0, y1, F, r in ((.90, -.030, -.074, 1.25, .0), (.97, -.004, -.048, 1.50, .0)):
        A = np.array([[c + (rx * (g + .10 * v) * np.cos(f), y0 + (y1 - y0) * v - .010 * np.cos(f) * v, rz * (g + .06 * v) * np.sin(f)) for f in np.linspace(-F, F, 17)] for v in np.linspace(0, 1, 4)]); k.shell("pad.L", A, "lam", c, .0035, False, .0028)
    E = lambda v, f: 1.45 * (1 - v) + (.02 - .16 * np.cos(f)) * v
    A = np.array([[sph(E(v, f), f, 1.04 + .10 * v ** 3) for f in np.linspace(-1.95, 1.95, 25)] for v in np.linspace(0, 1, 9)]); k.shell("pad.L", A, "pad", c, .004, False, .0042)
    # гребень и розетка
    p = np.array([sph(E(v, 0.0), 0.0, 1.05 + .10 * v ** 3) for v in np.linspace(.12, .95, 14)]); k.tube("pad.L", p, .0045 * np.sin(np.linspace(.35, pi - .2, 14)) + .0012, "gold", n=8)
    o = sph(.62, 0.0, 1.10); n_ = nz(o - c); X = nz(np.cross((0, 1, 0), n_)); Y = np.cross(n_, X); q = np.linspace(0, 2 * pi, 40, endpoint=False)
    k.tube("pad.L", o + n_ * .001 + np.outer(np.cos(q) * (.0135 + .003 * np.cos(6 * q)), X) + np.outer(np.sin(q) * (.0135 + .003 * np.cos(6 * q)), Y), .0026, "gold", closed=True); k.blob("pad.L", o, (.0095, .0095, .0075), "gem", (X, Y, n_))
    k.turn(s1, rot((0, 0, 1), np.radians(41)), J["shoulder"])
    # локоть: чашка назад и крылышко наружу
    el = np.array(J["elbow"]); k.tile("cup", .13, .10, steel(m_belly if False else None, 4)); R = .058
    A = np.array([[el + (.046 * (v * 2 - 1) * (1 - .25 * abs(f) / 1.5), R * np.cos(np.arcsin(np.clip((v * 2 - 1) * .62, -1, 1))) * np.sin(f) * .98, -R * np.cos(np.arcsin(np.clip((v * 2 - 1) * .62, -1, 1))) * np.cos(f) - .010 * np.exp(-(f / .35) ** 2 - ((v - .5) / .22) ** 2)) for f in np.linspace(-1.75, 1.75, 21)] for v in np.linspace(0, 1, 11)]); k.shell("elbow.L", A, "cup", el, .0035, False, .0034)
    fan(k, "elbow.L", el + (0, R + .002, -.004), (0, 1, 0), (0, .10, -1), .034, "fan")
    # наруч
    F = curve((.30, .049, 0), (.36, .0425, 0), (.45, .0385, 0), (.65, .0345, 0), (.84, .0315, 0), (.93, .0335, 0), (1.0, .0400, 0)); E0, H = el, np.array(J["hand"]); f = np.linspace(-pi, pi, 36, endpoint=False)
    def ring(t, off=0.0): r = F(t)[0] + off; return E0 + (H - E0) * t + np.stack([np.zeros(36), (r + .004 * np.exp(-(f / .4) ** 2)) * np.cos(f), r * .98 * np.sin(f)], 1)
    k.tile("arm", .23, .165, steel(m_arm, 5, True)); k.shell("forearm.L", np.array([ring(t) for t in np.linspace(.30, 1.0, 11)]), "arm", (E0 + H) / 2 + (.03, 0, 0), .0035, True, .0036, "tb", inner=None)
    for t in (.44, .88): k.tube("forearm.L", ring(t, .001), .0024, "gold", closed=True)
    # перчатка: пластина на кисти и костяшки
    k.tile("hand", .08, .07, steel(None, 3.5))
    for x0, x1, w0, w1, y, dy in ((.560, .612, .033, .038, 1.2535, .0), (.604, .642, .037, .036, 1.2520, -.004)):
        A = np.array([[(x0 + (x1 - x0) * v + .006 * (1 - u * u) * v, y + dy * v - .016 * abs(u) ** 2.2 + .003 * np.sin(v * pi), .018 + u * (w0 + (w1 - w0) * v)) for u in np.linspace(-1, 1, 11)] for v in np.linspace(0, 1, 6)]); k.shell("hand.L", A, "hand", (.6, 1.2, .018), .003, False, .0024)
    k.tile("glove", .05, .05, lambda w, h, p: leather(w, h, p, rgb("6b4030"))); s2 = len(k.parts); k.blob("glove", (0, 0, 0), .001, "glove", n=3, m=4); sw = k.parts.pop(s2); s.__class__ if False else None
    k.mirror(s0); k.parts.append(sw); k.ao(); k.save(os.path.join(OUT, "armor.glb"))
def fan(k, nd, c, n, up, r, tile):        # крылышко-веер: золотой обод, рёбра
    k.tile("fan", .08, .06, steel(None, 3)); n = nz(np.array(n, float)); up = nz(np.array(up, float)); X = np.cross(up, n); c = np.array(c)
    a = np.linspace(-1.45, 1.45, 17); A = np.array([[c + v * r * (1 + .07 * np.cos(a_ * 8)) * (np.sin(a_) * X * .92 + np.cos(a_) * up) + n * (.008 * (1 - v * v) + .0025 * np.cos(a_ * 8) * v) for a_ in a] for v in np.linspace(.12, 1, 7)]); k.shell(nd, A, "fan", c - n * .05, .003, False, .0028); k.blob(nd, c + n * .008, (.0085, .0085, .006), "gold", (X, up, n))

# ───── ПОНОЖИ: наголенник, колено, башмак из полос ─────
def m_shin(t):
    c = t.W / 2; q = np.linspace(.08, .90, 80); L = [[(c + 7 * np.sin(a * 17), t.H * a) for a in q]]
    for i in range(7): a = .13 + i * .115; s = 1 if np.sin(a * 17) < 0 else -1; L.append(scroll(c + s * 3, t.H * a, 7.5, pi if s > 0 else 0, s, 1.25))
    inlay(t, lines(t, L, 1.1)); t.line(np.abs(np.abs(t.u - c) - 20), 0, 1.0, STEEL_D, .8); t.over(STEEL_L, .4 * np.exp(-((np.abs(t.u - c) - 22.5) / 2.2) ** 2)); b = np.minimum(t.u, t.W - t.u); t.line(b, 0, 1.6, STEEL_D)
    for y in (.22, .5, .78): t.dots([4, t.W - 4], [t.H * y], 2.2)
def m_knee(t):
    c = t.W / 2; L = []
    for s in (-1, 1): L += [scroll(c + s * 9, t.H * .56, 10, pi if s > 0 else 0, s, 1.3), scroll(c + s * 28, t.H * .5, 7, pi if s > 0 else 0, -s, 1.2)]
    inlay(t, lines(t, L, 1.1)); t.over(STEEL_L, .4 * np.exp(-((t.u - c) / 3) ** 2))
def greaves():
    k = Kit("greaves", 1500); common(k); SH = curve((.05, .041, .038, .022, -.076), (.09, .041, .037, .020, -.076), (.13, .041, .034, .010, -.074), (.18, .042, .034, .007, -.078), (.25, .045, .038, .013, -.090), (.32, .048, .043, .022, -.100), (.40, .050, .044, .031, -.098), (.46, .050, .044, .038, -.084), (.52, .049, .045, .046, -.070)); n = 32; th = np.linspace(-pi, pi, n, endpoint=False)
    def ring(y, off=0.0, t=th):
        cx, r, zf, zb = SH(y).T; r = r + off; zf = zf + off; zb = zb - off; a = fr(t); return np.stack([cx + r * np.sign(np.sin(t)) * np.abs(np.sin(t)) ** .92, y * np.ones_like(t), (zf + zb) / 2 + (zf - zb) / 2 * np.sign(np.cos(t)) * np.abs(np.cos(t)) ** .92 + .007 * np.clip(1 - a / .5, 0, 1) ** 1.3], 1)
    top = .452 + .030 * np.cos(th) ** 3; k.tile("shin", .27, .39, steel(m_shin, 5.5, True)); k.shell("shin.L", np.array([ring(top + (.074 - top) * v) for v in np.linspace(0, 1, 16)]), "shin", (.045, .28, -.03), .004, True, .0036, "tb", inner=None)
    for y in (.165, .345): k.tube("shin.L", ring(np.full(n, y), .0012), .0026, "gold", closed=True)
    # колено: чашка с острым ребром, полоса над ней, веер снаружи
    k.tile("knee", .17, .115, steel(m_knee, 5)); c = np.array((.050, .505, -.010))
    def cup(y0, y1, F, r, nv, bulge, tip=0.0): return np.array([[(c[0] + (r + bulge * np.sin(v * pi)) * np.sin(f) * 1.0, y0 + (y1 - y0) * v + tip * np.cos(f) ** 6 * (1 - v) - tip * np.cos(f) ** 6 * v, c[2] + (r * 1.12 + bulge * np.sin(v * pi)) * np.cos(f) + .010 * np.clip(1 - abs(f) / .45, 0, 1) * np.sin(v * pi)) for f in np.linspace(-F, F, 25)] for v in np.linspace(0, 1, nv)])
    k.tile("klam", .16, .04, steel(None, 3.2)); k.shell("knee.L", cup(.585, .545, 1.35, .051, 6, .002, .004), "klam", c, .0035, False, .0026); k.shell("knee.L", cup(.562, .452, 1.62, .0525, 13, .013, .010), "knee", c, .004, False, .0040)
    fan(k, "knee.L", c + (.066, 0, -.006), (1, 0, .1), (0, .25, -1), .040, "fan")
    # башмак
    W = curve((-.082, .012), (-.074, .026), (-.05, .034), (0, .036), (.05, .040), (.085, .039), (.112, .030), (.132, .017), (.146, .003)); Hh = curve((-.082, .040), (-.074, .062), (-.05, .090), (-.01, .100), (.02, .092), (.05, .072), (.08, .056), (.11, .042), (.132, .027), (.146, .012)); cx = lambda z: .041 + .004 * st(.03, .14, z)
    def sect(z, off=0.0, y0=.010): f = np.linspace(-pi / 2, pi / 2, 21); w, h = W(z)[0] + off, Hh(z)[0] + off; return np.stack([cx(z) + w * np.sign(np.sin(f)) * np.abs(np.sin(f)) ** .8, y0 + (h - y0) * np.cos(f) ** .75 * (1 + .05 * np.exp(-(f / .22) ** 2)), np.full(21, z)], 1)
    k.tile("shoe", .20, .13, steel(None, 4)); k.tile("toe", .18, .05, steel(None, 3)); mid = (.042, .02, .02)
    k.shell("foot.L", np.array([sect(-.082) * (0, .75, 1) + (.041, .003, -.003)] + [sect(z) for z in np.linspace(-.082, .036, 10)]), "shoe", mid, .003, False, 0, "", inner=None, trim="lining")
    zs = [.028, .052, .076, .100, .146]
    for i in range(4):
        a, b = zs[i], zs[i + 1] + (.008 if i < 3 else 0); k.shell("foot.L", np.array([sect(a + (b - a) * v, .0042 - .0035 * v if i else .0036 - .003 * v) for v in np.linspace(0, 1, 6 if i < 3 else 10)]), "toe", mid, .003, False, 0, "", inner=None, trim="lining"); k.tube("foot.L", sect(a, .0045 if i else .0038), .0023, "gold")
    # подошва
    z = np.linspace(-.080, .144, 24); L = np.stack([cx(z) - W(z)[:, 0] - .003, np.zeros(24), z], 1); R = np.stack([cx(z) + W(z)[:, 0] + .003, np.zeros(24), z], 1); O = np.concatenate([L, R[::-1]]); k.tile("sole", .5, .02, lambda w, h, p: leather(w, h, p, LEA_D * .9))
    k.grid("foot.L", np.array([O + (0, y, 0) for y in (.014, .011, 0)]), "sole", mid, True); k.grid("foot.L", np.stack([L, R]), "sole", (.04, .05, .02))
    k.mirror(0); k.ao(); k.save(os.path.join(OUT, "greaves.glb"))

# ───── ШЛЕМ: купол поверх волос, венец, крылья ─────
def m_helm(t):
    c = t.W / 2; L = []
    for s in (-1, 1):
        for x, y, r, d in ((26, .70, 12, 1), (52, .66, 10, -1), (78, .62, 10, 1), (104, .55, 10, -1), (132, .60, 11, 1)): L.append(scroll(c + s * x, t.H * y, r, pi if s > 0 else 0, s * d, 1.3))
        L.append([(c + s * (10 + 175 * q), t.H * (.80 - .10 * q + .015 * np.sin(q * 30))) for q in np.linspace(0, 1, 80)])
    inlay(t, lines(t, L, 1.2))
def feather(w, h, p):
    t = T(w, h, p, rgb("f3ead9")); y = t.v / t.H; x = t.u / t.W * 2 - 1; t.c = mix(rgb("fbf6ea"), rgb("6fb3bd"), st(.55, .95, y)); t.over(TEAL, st(.86, 1.0, y) * .8); t.mul(.94 + .08 * np.sin((t.v * 1.1 - np.abs(x) * 9) * 2.0)); t.over(GOLD, 1 - st(.05, .11, np.abs(x))); t.over(rgb("9fb4c4"), .35 * st(.6, 1, np.abs(x))); t.m[..., 0] = .15; return t.out()
def helmet():
    k = Kit("helmet", 1350); common(k); cy, top = 1.462, 1.606
    rim = lambda a: 1.508 - .026 * np.exp(-(a / .16) ** 2) + .004 * np.exp(-((a - .5) / .2) ** 2) - .108 * st(.95, 1.45, a) + .026 * st(1.9, 2.6, a)
    def pt(y, a, off=0.0):
        s = np.sign(a) if np.ndim(a) else (1 if a >= 0 else -1); q = np.clip((y - cy) / (top - cy), 0, 1); r = (1 - q ** 2.15) ** .5; w = .1235 * r + off; f = .139 * r + off; b = .157 * r + off; z = np.cos(a); return np.stack([w * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .94, y + off * q * 1.2, np.where(z > 0, f, b) * np.sign(z) * np.abs(z) ** .94 - .006 + (y - cy) * -.02], -1)
    a = np.linspace(-pi, pi, 80, endpoint=False); s = np.linspace(0, 1, 20); A = np.array([pt(top - 1e-5 - (top - rim(np.abs(a))) * (1 - np.cos(v * pi / 2)) ** 1.0 if False else top - 1e-5 - (top - rim(np.abs(a))) * v ** 1.9, a) for v in np.linspace(.03, 1, 20)]); k.tile("dome", .78, .21, steel(m_helm, 6, True, dark=.25)); mid = (0, 1.47, -.01); k.shell("head", A, "dome", mid, .004, True, 0, "", trim="gold")
    k.tube("head", pt(rim(np.abs(a)), a, -.001), .0046, "gold", closed=True, n=8); k.tube("head", pt(rim(np.abs(a)) + .017, a, .001), .0022, "gold", closed=True)
    # гребень от лба к затылку
    e = np.linspace(-.12, 1.0, 40); P_ = []
    for v in np.linspace(0, 1, 48):
        q = v * 1.86; P_.append(pt(np.array(top - 1e-4 - (top - (rim(0.0) + .012)) * abs(1 - q / .86) ** 1.9), np.array(0.0), .001) if q < .86 else pt(np.array(top - 1e-4 - (top - (rim(pi) + .012)) * ((q - .86)) ** 1.9), np.array(pi), .001))
    P_ = np.array(P_); d = nz(np.gradient(P_, axis=0)); n = np.stack([d[:, 0] * 0, d[:, 2], -d[:, 1]], 1); n *= np.where(np.sum(n * (P_ - mid), 1) < 0, -1, 1)[:, None]; hgt = .006 + .008 * np.sin(np.linspace(0, pi, 48)) ** .7
    sec = [(-.0095, 0), (-.0075, .45), (-.003, .85), (0, 1), (.003, .85), (.0075, .45), (.0095, 0)]; k.tile("crest", .30, .03, lambda w, h, p: P.metal(w, h, p, GOLD, rgb("fff3c4")).out()); k.grid("head", np.array([P_ + np.array((x, 0, 0)) + n * (hgt * y)[:, None] for x, y in sec]), "crest", mid)
    # венец спереди: ромб с камнем и две ветви
    f0 = pt(np.array(1.520), np.array(0.0), .008); o = np.array(f0); q = np.linspace(0, 2 * pi, 32, endpoint=False); rr = .017 / (np.abs(np.cos(q)) ** 1.2 * 1.25 + np.abs(np.sin(q)) ** 1.2 * .72) ** (1 / 1.2)
    k.tube("head", o + np.stack([rr * np.cos(q), rr * np.sin(q), .002 * np.cos(q * 2) + .003], 1), .0032, "gold", closed=True, n=8); k.blob("head", o + (0, 0, .001), (.0125, .0215, .009), "gem", p=1.25)
    for sg in (1, -1):
        for y0, y1, r in ((.004, .036, .0036), (-.004, .012, .0030)): b_ = np.linspace(.10, .92, 18); k.tube("head", np.array([pt(np.array(1.520 + y0 + (y1 - y0) * np.sin((x - .1) / .82 * pi * .62)), np.array(sg * x), .0035) for x in b_]), r * np.sin(np.linspace(.5, pi - .06, 18)) + .0006, "gold", n=6)
    # крылья
    s0 = len(k.parts); k.tile("feather", .036, .15, feather); r0 = pt(np.array(1.512), np.array(1.72), .004)
    for i, (an, L, wd) in enumerate(((78, .098, .017), (62, .128, .0185), (46, .146, .019), (30, .140, .0185), (14, .118, .017), (-2, .088, .015))):
        an = np.radians(an); D = nz(np.array((.30, np.sin(an), -np.cos(an)))); U = nz(np.cross((1, 0, 0), D)); Nn = np.cross(D, U); b = r0 + np.array((.003 + .0016 * (5 - i), .012 - .0045 * i, .004 - .002 * i)); R = []
        for v in np.linspace(0, 1, 15):
            w_ = wd * (np.sin(min(1, v * .96 + .16) * pi * .93) ** .6); R.append([b + D * L * v + U * (u * w_ + .020 * v * v * (1 if i < 6 else 0)) + Nn * (.0035 * (1 - u * u)) + np.array((.016 * v * v, 0, 0)) for u in np.linspace(-1, 1, 7)])
        k.grid("head", R, "feather", mid)
    c = r0 + (.010, -.004, .004); X, Y, Z = np.eye(3); q = np.linspace(0, 2 * pi, 40, endpoint=False)
    k.blob("head", c, (.010, .023, .023), "gold", n=8, m=18); k.tube("head", c + np.stack([np.full(40, .004), np.cos(q) * .021, np.sin(q) * .021], 1), .0032, "gold", closed=True); k.blob("head", c + (.007, 0, 0), (.007, .010, .010), "gem")
    k.mirror(s0); k.ao(); k.save(os.path.join(OUT, "helmet.glb"))

# ───── МЕЧ: остриём вверх, от навершия ─────
def blade(w, h, p):       # u — поперёк от края к краю, v — вдоль, верх плитки у остриё
    t = T(w, h, p, rgb("c4d0df")); c = t.W / 2; d = np.abs(t.u - c); t.mul(1 + .02 * noise(h, w, 20, 2)); s = np.sign(t.u - c); t.mul(1 - .13 * (s > 0) * (d < c * .62)); t.over(rgb("7d8ba8"), .55 * (1 - st(2.4, 3.2, d)) * st(.24, .27, t.v / t.H)); t.over(rgb("ffffff"), .8 * np.exp(-((d - 3.8) / .5) ** 2) * st(.24, .27, t.v / t.H)); t.over(rgb("f4f9ff"), st(c * .62, c * .70, d)); t.line(d, c * .62, .7, rgb("7887a6"), .8)
    q = np.linspace(0, 1, 90); y = lambda a: t.H * (.97 - .22 * a); m = lines(t, [[(c + 2.0 * np.sin(a * 26), y(a)) for a in q]] + [scroll(c + (1.0 if i % 2 else -1.0), y(.08 + i * .11), 2.4, pi if i % 2 else 0, 1, 1.1) for i in range(8)], .7); t.over(GOLD, m); t.m[..., 0] = .9; t.m[..., 1] = 1; return t.out()
def grip(w, h, p):
    t = T(w, h, p, rgb("5a2433")); t.leather(1.0, .3); x = (t.v + t.u / t.W * 9) % 9; t.mul(.72 + .5 * np.sin(x / 9 * pi)); t.over(GOLD, 1 - st(.5, 1.0, np.minimum(x, 9 - x))); return t.out()
def mech():
    k = Kit("mech", 2300, 1024); common(k); k.tile("blade", .046, .40, blade); k.tile("grip", .09, .13, grip); y0 = .185; L = .735; W = curve((0, .0215), (.06, .0195), (.5, .0180), (.80, .0165), (.93, .0110), (.985, .0040), (1.0, .0002)); z = np.array([0, .30, .5, .70, 1.0]) * 2 - 1
    for s in (1, -1):
        v = np.r_[np.linspace(1, .8, 14), np.linspace(.76, 0, 14)]; A = np.array([[(q * W(a)[0], y0 + L * a, s * (.0044 * (1 - .3 * a) * (1 - abs(q) ** 1.6) * (.72 if q == 0 and a < .74 else 1) * min(1, (1.001 - a) * 14))) for q in z] for a in v]); k.grid("blade", A, "blade", (0, .5, -s))
    a = np.linspace(0, 2 * pi, 18, endpoint=False); G = curve((.040, .0125), (.06, .0140), (.09, .0155), (.12, .0140), (.150, .0125)); k.grid("blade", np.array([np.stack([np.cos(a) * G(y)[0], np.full(18, y), np.sin(a) * G(y)[0] * .78], 1) for y in np.linspace(.150, .040, 10)]), "grip", (0, .09, 0), True)
    for y in (.043, .095, .149): k.tube("blade", np.stack([np.cos(a) * .0145, np.full(18, y), np.sin(a) * .0118], 1), .0030, "gold", closed=True)
    k.blob("blade", (0, .022, 0), (.021, .022, .014), "gold", m=16); k.blob("blade", (0, .022, .0), (.0115, .0125, .0175), "gem"); k.blob("blade", (0, .000, 0), (.007, .008, .006), "gold")
    # гарда: крылья
    k.blob("blade", (0, .168, 0), (.026, .021, .014), "gold", m=18, p=.8); k.blob("blade", (0, .168, 0), (.0115, .0135, .0185), "gem"); k.tube("blade", [(0, .16, 0), (0, .20, .0052), (0, .225, .0040)], [.012, .007, .001], "gold", flat=.5, up=(0, 0, 1)); s0 = len(k.parts)
    for j, (l, up, r) in enumerate(((.108, .046, .0074), (.086, .022, .0060), (.062, .004, .0046))):
        q = np.linspace(0, 1, 16); k.tube("blade", np.stack([.014 + l * q, .170 - .011 * j + up * q ** 2.2 - .012 * np.sin(q * pi) * (j == 0), .0 * q], 1), r * (1 - q ** 2.5) ** .7 + .0008, "gold", n=8, up=(0, 0, 1))
        if j < 2: 
            for q in (.42, .62, .82): b = np.array((.014 + l * q, .172 - .011 * j + up * q ** 2.2, 0)); k.tube("blade", [b, b + (.012, .014, 0), b + (.028, .020, 0)], [.0045, .0036, .0006], "gold", n=6, flat=1, up=(0, 0, 1))
    n = len(k.parts); k.mirror(s0)
    for p in k.parts: p[1] = p[1] - (0, .099, 0)      # начало координат — ладонь
    k.ao(far=.04); k.save(os.path.join(OUT, "mech.glb"))
if __name__ == "__main__":
    import clothes, weapons, things, lands, elven
    A = {"armor": armor, "helmet": helmet, "greaves": greaves, "mech": mech, **clothes.ALL, **weapons.ALL, **things.ALL, **lands.ALL, **elven.ALL}
    for n in sys.argv[1:] or A: A[n]()
