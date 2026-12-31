"""Нетопырь взрослый: летучая лисица. Рыжий воротник, лисья морда, огромные перепончатые крылья"""
from mobkit import *
from wild import *
import lids
BACK, SHUT = False, ""

STEP, TRIS, SCALE = .18, 17000, .040
EYE = dict(c=(2.15, 19.0, 6.4), n=(.66, .06, .75), r=1.15, ry=1.0, up=.92, slope=-.02, sink=.55)
def body(p):
    m = Mix(p); m.add("fur", ell(p, (0, 11.6, -.6), (4.0, 6.0, 3.8))); m.add("fur", ell(p, (0, 15.0, .4), (4.2, 4.0, 3.8)), 2.0); m.add("fur", ell(p, (0, 18.6, 3.8), (3.1, 2.9, 3.5)), 1.2); m.add("fur", tube(p, ((0, 18.0, 6.0), (0, 17.1, 8.6), (0, 16.7, 9.8)), (1.9, 1.3, .95), 6), 1.2); nose(m, p, 17.2, 10.6, .7)
    for a in np.radians(np.arange(-165, 180, 30)): s, c = np.sin(a), np.cos(a); tufts(m, p, "ruff", [((s * 2.8, 16.6, .8 + c * 2.4), (s * 5.2, 12.6 + (c > .5) * -1.0, .4 + c * 4.6), 1.5, (s * .7, .3, c * .7))], .6)
    for s in (-1, 1): m.add("ear", leaf(p, (s * 1.9, 20.6, 2.6), (s * 5.0, 28.4, .8), 2.1, .85, (s * .2, .05, 1), groove=.7, tip=.65), .4); m.add("claw", tube(p, ((s * 1.5, 6.8, .2), (s * 1.8, 3.6, 1.0), (s * 1.9, 2.0, 2.4)), (1.0, .6, .5), 6), .4); [m.add("claw", tube(p, ((s * 1.9 + q, 2.2, 2.2), (s * 1.9 + q * 1.5, .9, 3.6)), (.4, .10), 4), .1) for q in (-.7, 0, .7)]
    lids.orb(m, p, **EYE); return m
def wing(p, s):
    x, y, z = p.T; W = V(s * 14.0, 21.4, -1.0); m = Mix(p); tips = [V(s * 34.0, 14.4, -4.6), V(s * 26.4, 4.0, -4.0), V(s * 16.6, 2.6, -3.4), V(s * 7.4, 5.4, -2.6)]; SH = V(s * 3.6, 14.8, -.6)
    pts = [SH[:2], W[:2], tips[0][:2]]                                   # перепонка: многоугольник с вогнутым краем
    for a, b_ in zip(tips, tips[1:] + [V(s * 3.0, 8.0, -1.0)]):
        for t in (.25, .5, .75, 1.0): c = a * (1 - t) + b_ * t; k = 4 * t * (1 - t) * 2.6; o = W - c; o /= np.linalg.norm(o[:2]); pts.append((c + o * k)[:2])
    P = np.array(pts); A = P; B_ = np.roll(P, -1, 0); q = p[:, None, :2] - A[None]; e = B_ - A; t = np.clip((q * e).sum(2) / (e * e).sum(1), 0, 1); d = np.linalg.norm(q - t[..., None] * e, axis=2).min(1); c = np.zeros(len(p), bool)
    for (ax, ay), (bx, by) in zip(A, B_): c ^= ((ay > y) != (by > y)) & (x < (bx - ax) * (y - ay) / (by - ay + 1e-9) + ax)
    d = np.where(c, -d, d); zz = np.abs(z + .8 + .11 * np.maximum(np.abs(x) - 4, 0) - .5 * np.sin(np.abs(x) * .3)) - .26; m.add("web", smax(d, zz, .3) * .8)
    m.add("bone", tube(p, (tuple(SH), tuple(W)), (1.5, .95), 6, sm=False), .3); m.add("claw", cone(p, tuple(W), tuple(W + V(s * .6, 3.0, 1.4)), .6, .08), .2)
    for T in tips: m.add("bone", tube(p, (tuple(W), *[tuple(V(*q[:2], -.8 - .11 * max(abs(q[0]) - 4, 0) + .5 * np.sin(abs(q[0]) * .3))) for q in [W * (1 - t) + T * t + V(s * 1.0, 1.0, 0) * 4 * t * (1 - t) for t in (.25, .5, .75, 1.0)]]), (.72, .6, .5, .4, .28), 14), .25)
    return m
PARTS = {"Body": (body, (-7, .4, -6), (7, 30, 11.6), (0, 0, 0), .60)}
side(PARTS, "Wing", wing, (2.4, 1.4, -8), (35.4, 26, 2), (3.8, 14.6, -.6), .20)
def paint(nm, b):
    x, y, z = b.p.T; ax = np.abs(x); pelt(b, "4a4478", "2a2550", "7d76b4"); shade(b); w = b.on("ruff"); area(b, w, "d98a4a", dark="96502e", stroke=.55); b.over(rgb("ffc88a"), .5 * w * st(.12, .4, b.cv)); w = b.on("web"); area(b, w, "7a4a86", dark="4a2c60", stroke=.5, g=.4); b.over(rgb("c87a9a"), .75 * w * st(22, 5, np.hypot(ax - 14, y - 21.4)) * 1.0); b.over(rgb("4a2c60"), .5 * w * st(14, 24, np.hypot(ax - 14, y - 21.4)))
    area(b, b.on("bone"), "4a4478", dark="2a2550"); area(b, b.on("claw"), "2c2440", g=.5); inner(b, "c87a9a"); area(b, b.on("nose"), "1c1830", g=.7, stroke=0)
    if nm == "Body": area(b, st(18.0, 17.0, y) * (z > 5.4) * b.on("fur"), "b87a5a", .2); lids.look(b, iris="e0a03a", lidc="5a5488", **EYE); mouthline(b, 16.5, 6.6, -.10, "1c1830", .12)
