"""Общее для врагов-игрушек. Мера та же, что у друзей; SCALE подобран так, чтобы рост был около 1 (в игре умножится на рост врага)"""
from toy import *
SCALE, BACK, TRIS, SHUT = .045, False, 9000, ""
def brow(m, p, x, y, z, w=1.5, r=.42, drop=.8, nm="lid"):       # хмурая бровка-валик: к носу ниже
    for s in (-1, 1): m.add(nm, tube(p, ((s * (x - w), y - drop, z + .25), (s * x, y + .1, z + .1), (s * (x + w), y + .35, z - .55)), (r * .8, r * 1.15, r * .7), 7), .12)
def fangs(m, p, x, y, z, h=1.1, r=.42, nm="tooth"):
    for s in (-1, 1): m.add(nm, cone(p, (s * x, y, z), (s * x, y - h, z + .1), r, r * .3), .05)
def single(P, i, s, x, z, top, r, share=.045, foot=1.22, h=1.5, k=.8):         # отдельная лапа
    f = feet(s, x, (z,), top, r, foot, h, k); R = r * 1.6 + .4; P[f"Leg{i}"] = (f, (s * x - R, 0, z - R), (s * x + R, top + r * 1.1, z + R * 1.3), (s * x, top, z), share)
def quad(P, x, zf, zb, top, r, **k):
    for i, (s, z) in enumerate(((1, zf), (-1, zf), (1, zb), (-1, zb))): single(P, i, s, x, z, top, r, **k)
def bugleg(P, i, s, pts, rad, share=.035, n=12, sock=True):      # гнутая лапка жука и паука, pts для правой стороны
    q = [(s * a, b, c) for a, b, c in pts]; A = np.array(q); R = max(rad) + .8
    def f(p):
        m = Mix(p); m.add("limb", tube(p, q, rad, n))
        if sock: m.add("sock", ell(p, (q[-1][0], max(q[-1][1], .9), q[-1][2]), (rad[-1] * 1.45, rad[-1] * 1.2, rad[-1] * 1.45)), .3)
        m.d = smax(m.d, .06 - p[:, 1], .15); return m
    P[f"Leg{i}"] = (f, tuple(A.min(0) - R), tuple(A.max(0) + R), q[0], share)
def side(P, nm, fn, lo, hi, joint, share): P2 = {}; two(P2, "q", fn, lo, hi, joint, share); P[nm + "R"], P[nm + "L"] = P2["q_l"], P2["q_r"]       # L — где x < 0
def dots(b, w, L, col="fff6ea"):
    for x, y, z, r in L: dye(b, w * (1 - st(r - .12, r + .12, np.linalg.norm(b.p - V(x, y, z), axis=1))), col, g=.6)
