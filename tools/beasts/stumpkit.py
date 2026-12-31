"""Пеньки: лесной дух живёт внутри. Лица нет: тёмное дупло, а в глубине два тихих огонька. Маленький и большой собираются отсюда"""
import wild; wild.SHINE = 0.0          # кора и мох матовые
from wild import *
class Stump:
    """h — высота среза, r — радиус, hy/hx/hh — дупло (центр, полуширина, полувысота), ex/er — огоньки"""
    def __init__(s, h, r, flare, hy, hx, hh, ex, er, leg, extra=None, moss=(), arm=None, seed=0.0): s.__dict__.update(locals()); s.s = None
    def rad(s, y): return s.r + s.flare * st(s.h * .45, 1.0, y) ** 1.6 + .10 * s.r * st(s.h * .7, s.h, y)
    def bark(s, p, th, y): u = th * 2.23 + .5 * np.sin(y * .30 + th + s.seed) + .28 * noise(p, .12, 2); k = np.abs(np.mod(u, 1) - .5) * 2; return st(1.0, .60, k)
    def hole(s, p): return ell(p, (0, s.hy, s.r), (s.hx, s.hh, s.r * .85))
    def trunk(s, p):
        m = Mix(p); r = np.hypot(p[:, 0], p[:, 2]); th = np.arctan2(p[:, 0], p[:, 2]); y = p[:, 1]; H = s.hole(p); calm = st(2.0, .4, H)
        top = s.h + .7 * noise(p, .30, 1) + .9 * st(.2, 1, np.cos(th - 2.5)); d = smax(r - s.rad(y) - .42 * (s.bark(p, th, y) - .6) * (1 - .8 * calm) - .16 * noise(p, .30, 4), y - top, .5) * .75; d = smax(d, 1.6 - y, .8); d = smax(d, -np.maximum(r - s.rad(y) + 1.0, s.h - .5 - y), .3)
        m.add("bark", d); m.add("wood", np.maximum(np.maximum(r - s.rad(y) + .9, y - s.h + .1 - .10 * np.cos(r * 3.2)), s.h - 3 - y) * .8, .05)
        a = np.linspace(0, 2 * np.pi, 15); pts = [(s.hx * 1.04 * np.cos(t), s.hy + s.hh * 1.04 * np.sin(t), np.sqrt(max(s.rad(np.array([s.hy + s.hh * np.sin(t)]))[0] ** 2 - (s.hx * np.cos(t)) ** 2, 1)) - .05) for t in a]; m.add("lip", tube(p, pts, [.52] * 15, 40), .7)
        m.d = smax(m.d, -s.hole(p), .35); m.best = np.maximum(m.best, -s.hole(p))
        for q in (-1, 1): m.add("eye", ell(p, (q * s.ex, s.hy + s.hh * .02, s.r - 1.35), (s.er, s.er * 1.25, s.er * .8)))
        for a, l, w in [(a0 + e, l0 * f, w0 * .78) for a0, l0, w0 in s.moss for e, f in ((-.12, 1.0), (.13, .66))]: c, k = np.cos(a), np.sin(a); R = s.r * 1.08; tufts(m, p, "moss", [((k * R, s.h + .2, c * R), (k * (R + 1.0), s.h - l, c * (R + 1.0)), w, (k * 1.3, 1.0, c * 1.3))], .6)
        if s.extra: s.extra(m, p)
        return m
    def root(s, sx, sz):
        x, t, L = s.leg
        def f(p):
            m = Mix(p); c = V(sx * x, 0, sz * x * .92); a = np.arctan2(sx, sz); m.add("bark", tube(p, (c * .75 + V(0, t, 0), c + V(0, t * .55, 0), c * 1.2 + V(0, 1.0, 0)), (x * .46, x * .38, x * .28), 8))
            for q, l in ((-.75, .72), (0, 1.0), (.8, .78)): o = V(np.sin(a + q), 0, np.cos(a + q)) * L * l; m.add("bark", tube(p, (c * 1.1 + V(0, 1.2, 0), c * 1.14 + o * .55 + V(0, .85, 0), c * 1.14 + o + V(0, .2, 0)), (x * .25, x * .17, .22), 7), .4)
            m.d = smax(m.d + .13 * noise(p, .5, 4), .06 - p[:, 1], .15); return m
        R = x + L + 2.2; return f, (min(sx * .4, sx * R), 0, min(sz * .3, sz * R)), (max(sx * .4, sx * R), t + x * .6, max(sz * .3, sz * R)), (sx * x * .9, t * .8, sz * x * .85), .05
    def hand(s, q):
        pts, rad, L = s.arm; e = V(*pts[-1])
        def f(p):
            m = Mix(p); m.add("bark", tube(p, [(q * a, b, c) for a, b, c in pts], rad, 12)); o = V(q * e[0], e[1], e[2])
            for a, b, c in ((.75, -.75, 0), (.2, -1, .55), (-.45, -.8, .5)): d = V(q * a, b, c) * L; m.add("bark", tube(p, (o, o + d * .5 + V(q * .2, .1, .2), o + d), (rad[-1] * .62, rad[-1] * .42, .14), 6), .3)
            m.d = m.d + .10 * noise(p, .5, 4); return m
        A = np.array(pts); R = max(rad) + L + .4; return f, (min(q * (A[:, 0].min() - 1.6), q * (A[:, 0].max() + R)), A[:, 1].min() - R, A[:, 2].min() - R), (max(q * (A[:, 0].min() - 1.6), q * (A[:, 0].max() + R)), A[:, 1].max() + 1.6, A[:, 2].max() + R), (q * pts[0][0], pts[0][1], pts[0][2]), .05
    def parts(s, box):
        P = {"Body": (s.trunk, *box, (0, 0, 0), .70)}
        for i, (a, b) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1))): P[f"Leg{i}"] = s.root(a, b)
        for i, q in enumerate((1, -1)): P[f"Arm{i + 4}"] = s.hand(q)
        return P
    def paint(s, nm, b):
        x, y, z = b.p.T; n = b.n; r = np.hypot(x, z); th = np.arctan2(x, z); pelt(b, "94714f", "664936", "b8956c", (34, 5, 34), .55); shade(b, .85); b.over(rgb("3a282a"), .75 * st(.80, .35, b.ao)); b.over(rgb("cdaa80"), .65 * st(.10, .35, b.cv)); g3 = noise(b.p / 20, 9, 5); b.over(rgb("7c9550"), .6 * st(.45, .85, g3 * .7 + .5 * st(s.h * .4, .5, y)) * b.on("bark"))
        if nm != "Body": return
        one = np.ones_like(b.c); w = b.on("wood"); k = np.cos((r + .22 * np.sin(th * 3)) * 5.6); b.c[w] = mix(mix(one * rgb("e6c891"), rgb("b58a5a"), st(.2, -.6, k)), rgb("6e4c38"), .6 * st(.95, .5, b.ao))[w]; b.body[w] = 0
        H = s.hole(b.p); w = st(.30, .02, H) * (z > 0) * (1 - b.on("eye")) * (1 - b.on("moss", "leaf")); dep = st(s.r + .3, s.r - 2.2, z); b.c = mix(b.c, mix(one * rgb("5a3d30"), rgb("120c12"), dep), w * st(0, .35, dep + .2)); b.body *= 1 - w
        for q in (-1, 1): b.over(rgb("d9a24a"), .30 * w * np.exp(-(((x - q * s.ex) / (s.er * 1.9)) ** 2 + ((y - s.hy) / (s.er * 2.2)) ** 2)))          # свет огоньков на стенках
        w = b.on("lip"); b.over(rgb("b8946a"), .6 * w * st(.0, .3, b.cv)); w = b.on("moss"); area(b, w, "78994a", dark="4b6c34", stroke=.6); b.over(rgb("b2cb66"), .7 * w * st(.10, .35, b.cv)); b.over(rgb("34502c"), .5 * w * st(.9, .45, b.ao)); w = b.on("leaf", "sprout"); area(b, w, "7fb04a", dark="548a3a", stroke=.4); b.over(rgb("c6e480"), .7 * w * st(.15, .5, b.cv)); w = b.on("shelf"); area(b, w, "c4774a", dark="8c4c30", stroke=.5); b.over(rgb("f0dcb4"), w * np.maximum(st(.1, -.3, n[:, 1]), .8 * st(.12, .3, b.cv)))
        w = b.on("eye") * 1.0; e = np.hypot((np.abs(x) - s.ex) / s.er, (y - s.hy - s.hh * .02) / (s.er * 1.25)); c = mix(one * rgb("fff3c4"), rgb("f2b552"), st(.35, 1.0, e)); shut = getattr(b, 'shut', False); b.c = mix(b.c, c, w); b.g[w > 0] = 0; b.body[w > 0] = 0; b.lit = np.maximum(b.lit, .55 * w)
