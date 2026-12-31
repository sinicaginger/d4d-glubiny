"""Общее для друзей-игрушек. Мера — клетки прежней фигурки (рост 20–30), смотрит на +Z (в игре развернётся).
Суставы и имена частей как у прежней фигурки: ходьба, хвост и крылья работают прежним кодом"""
from sculpt import *
UNIT, STEP, SCALE, BACK, TRIS, BUMP, SHUT = 22.0, .22, .035, True, 9000, 0.0, "head"
WH = rgb("fffaf2")
def leaf(p, a, b, w, t, face, bend=0.0, groove=0.0, tip=.75):
    """лист, ухо, крыло, плавник: от a до b, полуширина w, полутолщина t, плоской стороной к face"""
    a, b = V(*a), V(*b); L = np.linalg.norm(b - a); ax = (b - a) / L; f = V(*face); f = f - ax * (f @ ax); f /= np.linalg.norm(f); u = np.cross(ax, f); q = p - a; s = (q @ ax) / L; v = q @ u; h = q @ f + bend * np.sin(np.clip(s, 0, 1) * np.pi)
    W = w * (np.sin(np.pi * np.clip(s, .015, .985) ** tip) ** .62) + .02; e = np.sqrt((v / W) ** 2 + (h / t) ** 2 + 1e-6); d = np.maximum((e - 1) * np.minimum(W, t), np.maximum(-s, s - 1) * L * .8)
    if groove: d = smax(d, -(np.sqrt((v / (W * .66)) ** 2 + ((h - t * 1.05) / (t * groove)) ** 2 + 1e-6) - 1) * t * groove, t * .35)
    return d * .8
def ring(p, c, R, r, sq=1.0): q = p - V(*c); return np.hypot(np.hypot(q[:, 0], q[:, 2] / sq) - R, q[:, 1]) - r
def gem(p, a, b, r, n=5):       # гранёный кристалл с мягкими рёбрами
    a, b = V(*a), V(*b); L = np.linalg.norm(b - a); ax = (b - a) / L; u = np.cross(ax, V(.3, .2, 1)); u /= np.linalg.norm(u); w = np.cross(ax, u); q = p - a; s = q @ ax; d = None
    for i in range(n): g = i * 2 * np.pi / n; k = q @ (u * np.cos(g) + w * np.sin(g)); e = np.maximum(k - r, k * .9 + (s - L * .55) * r / (L * .45) * .9 - r * .9); d = e if d is None else smax(d, e, r * .16)
    return np.maximum(d, -s) * .8
def puffs(m, p, nm, L, k=1.0):
    for c in L: m.add(nm, ell(p, c[:3], (c[3], c[3] * .95, c[3])), k)
def feet(s, x, zs, top, r, foot=1.22, h=1.5, k=.8):
    """ноги одной стороны (передняя и задняя качаются вместе)"""
    def f(p):
        m = Mix(p)
        for z in zs: m.add("leg", tube(p, ((s * x, top, z), (s * x, top * .5, z), (s * x, 1.4, z)), (r * 1.05, r * .92, r * .95), 5)); m.add("hoof", ell(p, (s * x, h * .8, z + r * .25), (r * foot, h, r * foot * 1.15)), k)
        m.d = smax(m.d, .06 - p[:, 1], .25); return m
    return f
def legs(P, x, zs, top, r, joint, share=.07, **k):
    for nm, s in (("leg_l", 1), ("leg_r", -1)): R = r * 1.5 + .4; P[nm] = (feet(s, x, zs, top, r, **k), (s * x - R, 0, min(zs) - R), (s * x + R, top + r * 1.1, max(zs) + R * 1.2), (s * joint[0], joint[1], joint[2]), share)
def two(P, nm, fn, lo, hi, joint, share):       # левая и правая: fn(p, s), коробка для правой руки зрителя
    for q, s in (("_l", 1), ("_r", -1)): P[nm + q] = ((lambda p, s=s: fn(p, s)), (min(s * lo[0], s * hi[0]), lo[1], lo[2]), (max(s * lo[0], s * hi[0]), hi[1], hi[2]), (s * joint[0], joint[1], joint[2]), share)
def coat(b, col, hi=None, lo=None, sh=None, y0=4, y1=22, g=.5):
    """окрас игрушки: сверху светлее, снизу и в складках теплее и темнее"""
    col = rgb(col); y = b.p[:, 1]; b.c[:] = col; b.over(rgb(hi) if hi else col + (1 - col) * .35, .6 * st((y0 + y1) / 2, y1, y) * st(-.2, .8, b.n[:, 1])); b.over(rgb(lo) if lo else col * V(.90, .80, .84), .55 * st((y0 + y1) / 2, y0, y)); b.sh = rgb(sh) if sh else col * V(.72, .55, .66); b.g[:] = g; b.body[:] = 1
def fold(b, k=.7): b.over(b.sh, k * st(.95, .42, b.ao))
def dye(b, w, col, hi=None, lo=None, y0=0, y1=20, g=.55, lit=0.0, body=False, k=1.0):
    """закрасить место другим цветом (этот цвет не меняется вместе со шкуркой)"""
    w = np.asarray(w, float) * k; y = b.p[:, 1]; c = np.ones_like(b.c) * rgb(col)
    if hi: c = mix(c, rgb(hi), st((y0 + y1) / 2, y1, y))
    if lo: c = mix(c, rgb(lo), st((y0 + y1) / 2, y0, y))
    c = mix(c, c * V(.74, .60, .70), .7 * st(.92, .42, b.ao)); b.c = mix(b.c, c, w); b.g = b.g * (1 - w) + g * w; b.lit = np.maximum(b.lit * (1 - w), lit * w)
    if not body: b.body *= 1 - w
def face(b, fr, ex, ey, r, cx, cy, cr, col="f4788a", mouth=None, line="3a2028", ry=1.32, ring=None):
    import eyes          # глаз-точка: ложится по форме головы в том месте, где раньше была бусина
    q = np.hypot(b.p[:, 0] - ex, b.p[:, 1] - ey) + 9 * (fr < .3) - .05 * b.p[:, 2]; k = q < q.min() + .5 * r; c = b.p[k].mean(0); n = b.n[k].mean(0) + V(0, 0, .5); n[1] *= .4
    eyes.look(b, c, n / np.linalg.norm(n), r * .98, min(ry, 1.34)); eyes.blush(b, cx, cy, cr * 1.05, fr, col)
    if mouth: w, y, dip, th = mouth; smile(b, w, y, dip, th, fr, rgb(line))
def front(b, *nm, z=2.0): return st(.02, .18, b.n[:, 2]) * (b.p[:, 2] > z) * b.on(*nm)
def round_(b, c, r, soft=.12): q = (b.p - V(*c)) / V(*r); return 1 - st(1 - soft, 1 + soft, np.linalg.norm(q, axis=1))
