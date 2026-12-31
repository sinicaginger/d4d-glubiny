"""Звери взрослее: анатомия и пропорции настоящих животных, небольшие глаза с радужкой, матовая шерсть крупными мазками.
Мера и суставы те же, что в toy.py. Без румянца, бусин и пластикового блеска"""
from toy import *
TRIS = 13000
SHINE = .42          # анимешные блики на шерсти
def limb(m, p, nm, s, pts, rad, k=0.0, n=16): return m.add(nm, tube(p, [(s * a, b, c) for a, b, c in pts], rad, n), k)
def tufts(m, p, nm, L, k=.5, n=9):          # пряди: (откуда, куда, толщина, прогиб)
    for a, b, w, h in L: a, b = V(*a), V(*b); m.add(nm, lock(p, (a, (a + b) / 2 + V(*h), b), w, n), k)
def hoof(m, p, x, z, r=1.0, h=1.5):
    for q in (-.42, .42): m.add("hoof", smax(tube(p, ((x + q * r, h, z - .1), (x + q * 1.1 * r, .35, z + .75 * r)), (r * .62, r * .74), 4), -p[:, 1] + .05, .15), .06)
def paw(m, p, x, z, r=1.4):
    m.add("paw", ell(p, (x, r * .62, z + r * .2), (r, r * .72, r * 1.2)), .6)
    for q in (-.62, 0, .62): m.add("paw", ell(p, (x + q * r, r * .42, z + r * (1.15 - .25 * abs(q))), (r * .40, r * .42, r * .5)), .22)
def both(P, front, back, joint, foot, r, share=.09, sock="leg"):
    """ноги одной стороны вместе (друзья). front, back — (точки, толщины) для x > 0"""
    A = np.array(list(front[0]) + list(back[0])); R = max(max(front[1]), max(back[1])) + .6
    for nm, s in (("leg_l", 1), ("leg_r", -1)):
        def f(p, s=s):
            m = Mix(p)
            for pts, rad in (front, back): limb(m, p, sock, s, pts, rad); foot(m, p, s * pts[-1][0], pts[-1][2], r)
            m.d = smax(m.d, .04 - p[:, 1], .1); return m
        lo, hi = A.min(0) - R, A.max(0) + R; P[nm] = (f, (min(s * lo[0], s * hi[0]), 0, lo[2] - .5), (max(s * lo[0], s * hi[0]), hi[1], hi[2] + 1.5), (s * joint[0], joint[1], joint[2]), share)
def four(P, front, back, foot, r, share=.05):       # каждая лапа отдельно (враги)
    for i, (s, (pts, rad)) in enumerate(((1, front), (-1, front), (1, back), (-1, back))):
        def f(p, s=s, pts=pts, rad=rad): m = Mix(p); limb(m, p, "leg", s, pts, rad); foot(m, p, s * pts[-1][0], pts[-1][2], r); m.d = smax(m.d, .04 - p[:, 1], .1); return m
        A = np.array([(s * a, b, c) for a, b, c in pts]); R = max(rad) + .8; lo, hi = A.min(0) - R, A.max(0) + R; P[f"Leg{i}"] = (f, (lo[0], 0, lo[2]), (hi[0], hi[1], hi[2] + 1.6), (s * pts[0][0], pts[0][1], pts[0][2]), share)
# ── роспись ──
def pelt(b, col, dark, light, f=(26, 7, 11), k=.5, y0=4, y1=20):
    """шерсть: сверху темнее, к животу светлее, крупные мягкие мазки вдоль ворса"""
    P = b.p / 20; y = b.p[:, 1]; b.sh = rgb(dark) * V(.62, .55, .70); b.c[:] = rgb(col); b.over(rgb(dark), .55 * st(.15, .95, b.n[:, 1])); b.over(rgb(light), .55 * st(.1, -.8, b.n[:, 1])); b.n1 = noise(P, f, 1); b.n2 = noise(P, tuple(2 * a for a in f), 2); b.n3 = noise(P, 5, 3)
    b.over(rgb(dark), 1.3 * k * st(.15, .75, b.n1 + .5 * b.n2)); b.over(rgb(light), 1.2 * k * st(.25, .9, -b.n1 + .5 * b.n2)); b.g[:] = SHINE; b.body[:] = 1
def area(b, w, col, soft=0.0, body=False, g=None, lit=0.0, stroke=.35, dark=None):
    """участок другого цвета с рваным шерстяным краем: w — 0…1, soft — насколько рвать"""
    g = SHINE if g is None else g; w = np.clip(w, 0, 1); w = st(.35, .65, w + soft * (b.n1 * .6 + b.n2 * .4)) if soft else w; c = np.ones_like(b.c) * rgb(col); d = rgb(dark) if dark else rgb(col) * V(.72, .62, .70); c = mix(c, d, stroke * st(.2, 1.0, b.n1 + .4 * b.n2)); b.c = mix(b.c, c, w); b.g = b.g * (1 - w) + g * w; b.lit = np.maximum(b.lit * (1 - w), lit * w)
    if not body: b.body *= 1 - w
def shade(b, k=.8): b.over(b.sh, k * st(.96, .38, b.ao)); b.over(np.ones(3), .10 * st(.10, .35, b.cv))
def horn(b, w, base, tip, y0, y1, rings=None, g=.18): t = st(y0, y1, b.p[:, 1]); c = mix(np.ones_like(b.c) * rgb(base), rgb(tip), t); c = mix(c, rgb(base) * .55, .55 * st(.35, .95, np.sin(rings)) * (1 - .6 * t)) if rings is not None else c; c = mix(c, rgb(base) * .5, .6 * st(.95, .5, b.ao)); w = np.asarray(w, float); b.c = mix(b.c, c, w); b.g = b.g * (1 - w) + g * w; b.body *= 1 - w
def zeye(b, c, n, rx, ry, iris, side=1, tilt=8.0, lid=.45, line="17110f", glow=0.0, pupil=(.34, .74), rim=None):
    """глаз зверя: миндалевидный, радужка почти во весь глаз, тяжёлое верхнее веко. n — куда смотрит глаз"""
    c = V(side * c[0], c[1], c[2]); n = V(side * n[0], n[1], n[2]); n /= np.linalg.norm(n); u = np.cross(V(0, 1, 0), n); u /= np.linalg.norm(u); v = np.cross(n, u); q = b.p - c; a = np.radians(tilt); U, W = (q @ u) * side, q @ v; U, W = (U * np.cos(a) + W * np.sin(a)) / rx, (-U * np.sin(a) + W * np.cos(a)) / ry
    fr = (b.n @ n > .10) * (np.linalg.norm(q, axis=1) < 2.6 * max(rx, ry)); w = 1.3 / (b.ppm * min(rx, ry)); shp = lambda k, U=U, W=W: 1 - st(1 - w, 1 + w, np.maximum(np.abs(W) / k / np.clip(1 - np.abs(U / k) ** 2.3, .03, 1) ** .62, np.abs(U) / k)); ln = rgb(line)
    if getattr(b, 'shut', False): b.over(ln, (1 - st(.14 - w, .14 + w, np.abs(W + .30 - .40 * U * U))) * (np.abs(U) < 1.1) * fr); return
    if rim: b.over(rgb(rim), shp(1.75) * fr * .85)
    o = shp(1.26) * fr; b.over(ln, o); i = shp(1.0) * fr; I = rgb(iris); g = mix(np.ones_like(b.c) * I * .55, I, st(.6, -.3, W)); g = mix(g, I + (1 - I) * .45, st(-.2, -.9, W) * .8); b.c = mix(b.c, g, i)
    b.over(ln, i * (1 - st(1 - 2 * w, 1 + 2 * w, np.hypot((U + .04) / pupil[0], (W - .02) / pupil[1])))); b.over(ln, i * st(lid, lid + .12, W)); b.over(np.ones(3), .95 * i * (1 - st(.75, 1.15, np.hypot((U + .30 * side) / .24, (W - .24) / .24)))); b.body *= 1 - o; b.g = b.g * (1 - o) + .35 * o; b.lit = np.maximum(b.lit * (1 - o), glow * i)
def nose(m, p, y, z, r=.8, x=0.0): m.add("nose", ell(p, (x, y, z), (r, r * .68, r * .6)), .2)
def mouthline(b, y, z0, k=.08, col="2a211f", w=.15): b.over(rgb(col), (1 - st(w * .4, w, np.abs(b.p[:, 1] - y - k * (b.p[:, 2] - z0)))) * (b.p[:, 2] > z0) * (np.abs(b.n[:, 0]) > .2))
def inner(b, col, k=.15): area(b, b.on("ear") * st(.03, -.05, b.cv) * (b.n[:, 2] > 0), col, k)
def icy(b, y0, y1, nm="ice"): w = b.on(nm); t = st(y0, y1, b.p[:, 1]); c = mix(np.ones_like(b.c) * rgb("5ea4e0"), rgb("a8e6fb"), st(0, .55, t)); c = mix(c, rgb("effcff"), np.maximum(st(.6, 1, t), .7 * st(.15, .4, b.cv))); b.c[w] = c[w]; b.g[w] = .7; b.lit[w] = .14; b.body[w] = 0
# ── взрослые враги ──
def rock(p, c, r, seed, cut=.86):
    q = (p - V(*c)) / V(*r); g = np.random.RandomState(seed).randn(16, 3); g /= np.linalg.norm(g, axis=1, keepdims=True); d = np.linalg.norm(q, axis=1) - 1
    for u in g: d = smax(d, q @ u - cut, .10)
    return d * min(r) * .9
def pits(m, p, x, y, z, r, k=.35):          # пустые глазницы, внутри огонёк: pits лепит, glowpits красит
    for s in (-1, 1): m.d = smax(m.d, -ell(p, (s * x, y, z), r), k)
def glowpits(b, x, y, z, r, col, hot, dark="1a1420", size=.42, lit=.7):
    for s in (-1, 1):
        q = np.linalg.norm((b.p - V(s * x, y, z)) / V(*r), axis=1); k = 1 - st(1.02, 1.14, q); b.over(rgb(dark), k); b.g[k > .5] = 0; b.body *= 1 - k
        h = np.hypot((b.p[:, 0] - s * x) / r[0], (b.p[:, 1] - y) / r[1]) / size; i = k * (1 - st(.75, 1.1, h)); b.over(rgb(col), i); b.over(rgb(hot), k * (1 - st(.35, .7, h))); b.over(rgb(col), .30 * k * st(2.2, 1.0, h)); b.lit = np.maximum(b.lit, lit * i)
