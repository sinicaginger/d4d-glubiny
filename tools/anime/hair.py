"""Причёски: шапка волос по черепу и пряди — изогнутые клинья с гранью посередине."""
import numpy as np
from sdf import *

H = None
_n = 0
C = V(0, 1.600, -.008)

def surf(az, el, d):
    """точка на черепе: az — вокруг (0 спереди, + влево), el — вверх; d — отступ"""
    a, e = np.radians(az), np.radians(el)
    D = np.stack(np.broadcast_arrays(np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)), -1).reshape(-1, 3)
    r = cast(H.skull, np.tile(C, (len(D), 1)), D, .2)
    return C + D * (r + d)[:, None]

def bez(P, n):
    """плавная кривая через точки (Катмулл-Ром)"""
    P = np.asarray(P, float); Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    out = []; m = len(P) - 1
    for q in np.linspace(0, m, n):
        i = min(int(q), m - 1); t = q - i
        a, b, c, d = Q[i:i + 4]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)

def lock(name, P, w, th=.34, n=11, tipk=1.0, root=.55, wf=None, face=None, tone0=1.0, ridge=.5, peak=.38):
    """прядь: P — точки пути, w — полуширина, th — толщина в долях ширины, root — ширина у корня; к концу сходится в остриё"""
    L = bez(P, n); q = np.linspace(0, 1, n)
    T = np.gradient(L, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-9
    o = L - (C if face is None else V(*face)); o[:, 1] *= .35
    N = o - T * np.einsum('ij,ij->i', o, T)[:, None]; N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    for _ in range(2):
        N[1:-1] = (N[:-2] + N[1:-1] * 2 + N[2:]) / 4
    B = np.cross(T, N)
    W = np.where(q < peak, root + (1 - root) * np.sin(q / peak * np.pi / 2), np.maximum(1 - ((q - peak) / (1 - peak)) ** (1.7 * tipk), 0) ) * w
    W = np.maximum(W, .0006)
    # сечение: снаружи с мягкой гранью, изнутри плоское
    sec = np.array([(-1, 0), (-.62, .62), (0, 1), (.62, .62), (1, 0), (.5, -.45), (-.5, -.45)])
    sn = np.array([(-1, .15), (-.62, .8), (0, 1), (.62, .8), (1, .15), (.35, -1), (-.35, -1)]); sn /= np.linalg.norm(sn, axis=1, keepdims=True)
    P3 = L[:, None] + B[:, None] * (sec[None, :, 0, None] * W[:, None, None]) + N[:, None] * (sec[None, :, 1, None] * (W * th)[:, None, None])
    N3 = B[:, None] * (sn[None, :, 0, None] * .75) + N[:, None] * sn[None, :, 1, None]
    N3 /= np.linalg.norm(N3, axis=-1, keepdims=True)
    # мягче: направление от головы
    R = P3 - C; R /= np.linalg.norm(R, axis=-1, keepdims=True); R[..., 1] += .15
    N3 = N3 * .62 + R * .38; N3 /= np.linalg.norm(N3, axis=-1, keepdims=True)
    t = H.grid_mesh(P3); v = P3.reshape(-1, 3); nn = N3.reshape(-1, 3)
    if np.einsum('ij,ij->', np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), np.repeat(N3.mean(1), 7, 0)[t[:, 0]] * 0 + (v - np.repeat(L, 7, 0))[t[:, 0]]) < 0:
        t = t[:, ::-1]
    # тон: у краёв и к корню темнее — видно каждую прядь
    global _n; _n += 1; tone0 = tone0 * (.80 + .20 * ((_n * 0.618) % 1.0))
    edge = np.array([.72, .95, 1, .95, .72, .5, .5])
    tone = (edge[None] * (tone0 * (.86 + .14 * q))[:, None]).reshape(-1)
    uv = np.stack([np.tile(np.linspace(0, 1, 7), n), np.repeat(q, 7)], -1)
    H.add(name, v, nn, t, H.HAIR, wf or H.w_one(H.HEA), tone)

def w_tail(y0, y1, much=.55, to=None):
    """длинные волосы: ниже плеч идут и за грудью, а не только за головой"""
    def f(p):
        w = np.zeros((len(p), 16)); s = ss(y0, y1, p[:, 1]) * much
        w[:, H.HEA] = 1 - s; w[:, H.CHE] = s
        return w
    return f

def cap(name, front=52, side=4, back=-34, d=.0125, tris=1100):
    """шапка: линия волос спереди высоко, у висков ниже, на затылке до шеи"""
    f = off(H.skull, lambda p: d - .004 * ss(-.02, -.09, p[:, 2]) + .0016 * np.sin(np.arctan2(p[:, 0], p[:, 2] + .03) * 26))
    def line(p):
        q = p - C; az = np.degrees(np.abs(np.arctan2(q[:, 0], q[:, 2]))); el = np.degrees(np.arctan2(q[:, 1], np.hypot(q[:, 0], q[:, 2])))
        lim = np.interp(az, [0, 35, 62, 80, 105, 140, 180], [front, front - 8, front - 26, side, side - 26, back, back - 8])
        return np.radians(lim - el) * .1
    f = smax(f, line, .004)
    v, n, t = mesh(f, (-.12, 1.49, -.14), (.12, 1.74, .12), .005, tris, .004)
    c = v[t].mean(1); inside = H.skull(c) < .002
    H.add(name, v, n, t[~inside], H.HAIR, H.w_one(H.HEA), 1 - .22 * ss(.012, .0, -line(v)))

def fringe(name, kind, vol=1.0):
    d = .017
    if kind == 'bangs':      # чёлка: прядь за прядью до бровей, по бокам длиннее
        for az, end, w, bend in ((-52, -30, .022, -3), (-37, -15, .024, -2), (-22, -8.5, .023, 3), (-6, -13, .022, 3), (9, -7, .022, -3), (24, -12.5, .023, 2), (38, -17, .024, 3), (53, -31, .022, 4)):
            p = [surf(az * .45, 71, d - .006)[0], surf(az * .8, 46, d + .006)[0], surf(az * .98, 20, d + .009)[0], surf(az + bend, end, d - .005)[0]]
            lock(name, p, w * vol, .30, 10)
        lock(name, [surf(-3, 70, d)[0], surf(-6, 44, d + .012)[0], surf(-2, 20, d + .015)[0], surf(5, -9, d + .002)[0]], .012 * vol, .4, 9)
    else:      # косая чёлка: пробор слева, пряди уходят через лоб, с другой стороны лоб чуть открыт
        for a1, a2, end, el, w in ((6, -6, -8, -8, .021), (0, -22, -27, -13, .024), (-10, -38, -43, -20, .024), (-22, -54, -58, -34, .022)):
            lock(name, [surf(24, 72, d - .006)[0], surf(a1, 52, d + .010)[0], surf(a2, 22, d + .012)[0], surf(end, el, d - .004)[0]], w * vol, .30, 11)
        for a1, a2, end, el, w in ((30, 36, 33, -4, .015), (38, 48, 50, -16, .021), (48, 60, 62, -34, .021)):
            lock(name, [surf(25, 72, d - .006)[0], surf(a1, 50, d + .008)[0], surf(a2, 20, d + .011)[0], surf(end, el, d - .003)[0]], w * vol, .30, 11)
        lock(name, [surf(24, 70, d)[0], surf(16, 48, d + .016)[0], surf(4, 20, d + .016)[0], surf(7, -7, d + .002)[0]], .012 * vol, .4, 10)

def ahoge(name):
    a = surf(-6, 84, .010)[0]
    lock(name, [a, a + V(.004, .024, .008), a + V(.018, .036, .022), a + V(.030, .028, .040)], .0055, .5, 9, root=.8)

def side_locks(name, y1, w=.0165, out=.0, az=66):
    """пряди перед ушами"""
    for s in (-1, 1):
        a, b, c = surf(s * (az - 12), 46, .014)[0], surf(s * az, 10, .019)[0], surf(s * (az + 1), -16, .017)[0]
        e = V(s * (.071 + out), y1, .043)
        m = (c + e) / 2 + V(s * .006, 0, .004)
        lock(name, [a, b, c, m, e], w, .36, 13, wf=w_tail(1.47, 1.36, .4))
        lock(name, [surf(s * (az + 2), 40, .013)[0], surf(s * (az + 14), 6, .018)[0], surf(s * (az + 14), -20, .015)[0], V(s * .076, y1 + .035, .018)], w * .9, .34, 11)

def back(name, y1, rows, w=.024, flare=.012, wf=None, mess=0.0, z=-.078, seed=3, spread=.095, d=.02):
    """затылок: слои прядей от макушки; y1 — где кончаются нижние"""
    rnd = np.random.default_rng(seed)
    for r, (el, k, short) in enumerate(rows):
        for i in range(k):
            az = 98 + 164 * (i + .5 * (r % 2) + .25) / k if k > 1 else 180
            j = rnd.uniform(-1, 1, 4)
            x = np.sin(np.radians(az))
            e = V(x * (spread + mess * .03 * j[0]), y1 + short + .02 * (np.abs(x)) + .014 * j[1] * (1 + mess), z * (.55 + .45 * abs(np.cos(np.radians(az)))) - flare + .01 * j[2])
            a = surf(az, el, d - .008)[0]; b = surf(az, max(el - 34, 4), d + .008 - .002 * r)[0]; c = surf(az, min(el - 60, -8), d + .006 - .002 * r)[0]
            pts = [a, b]
            if c[1] > e[1] + .02: pts.append(c)
            m = (pts[-1] + e) / 2; m[2] -= .006
            pts += [m, e]
            lock(name, pts, w * (1 + .15 * j[3]), .30, 12, wf=wf, tone0=1 - .07 * (r == 0))

def run(h):
    global H
    H = h
    T = lambda y: w_tail(1.44, y, .6)
    for b in ('bangs', 'part'):
        fringe('fr_' + b, b)
    # 1 короткие
    n = 'hair1'; cap(n); side_locks(n, 1.520, .0145)
    back(n, 1.500, [(66, 8, .055), (52, 9, .022), (34, 9, .0)], .023, .004, spread=.066, z=-.082)
    # 2 каре
    n = 'hair2'; cap(n); side_locks(n, 1.452, .019, .004)
    back(n, 1.440, [(66, 8, .035), (50, 9, .014), (30, 10, .0)], .026, .010, spread=.084, z=-.088)
    # 3 длинные
    n = 'hair3'; cap(n); side_locks(n, 1.36, .0175, .004)
    back(n, 1.10, [(66, 8, .10), (50, 9, .04), (30, 9, .0)], .028, .030, T(1.15), spread=.098, z=-.095)
    # 4 хвост
    n = 'hair4'; cap(n, back=-30); side_locks(n, 1.44, .0145)
    k = surf(180, 26, .022)[0]
    for az in range(100, 261, 20):
        lock(n, [surf(az, 62 if 120 < az < 240 else 40, .012)[0], surf(180 + (az - 180) * .62, 36 if 120 < az < 240 else 20, .021)[0], k + V(0, 0, .012)], .022, .28, 9, peak=.5)
        lock(n, [surf(az, -24, .010)[0], surf(180 + (az - 180) * .6, 4, .019)[0], k + V(0, -.006, .012)], .019, .28, 9, peak=.5)
    ring_(n, k, .017)
    for i in range(9):
        a = i / 9 * 2 * np.pi; o = V(np.sin(a) * .026, np.cos(a) * .012, np.cos(a) * .018)
        lock(n, [k, k + V(0, .014, -.034) + o * .8, k + V(0, -.05, -.072) + o * 1.4, k + V(0, -.17, -.066) + o * 1.5, k + V(o[0] * .5, -.30 - .03 * np.cos(a * 2), -.040)], .021, .45, 13, wf=T(1.22), face=k + V(0, -.1, -.055), peak=.42)
    # 5 пучок
    n = 'hair5'; cap(n, back=-30); side_locks(n, 1.45, .0135)
    k = surf(180, 62, .024)[0]
    for az in range(0, 360, 24):
        if 40 < az < 320:
            lock(n, [surf(az, -18 if 100 < az < 260 else 12, .010)[0], surf(az, 28, .020)[0], k + V(0, -.004, 0)], .021, .28, 9, peak=.5)
    ring_(n, k + V(0, .006, -.004), .020)
    kb = k + V(0, .034, -.014)
    for i in range(8):
        a = i / 8 * 2 * np.pi; D = V(np.cos(a), 0, np.sin(a)); E = V(-np.sin(a), 0, np.cos(a))
        lock(n, [kb - V(0, .024, 0) + D * .012, kb + D * .034 + V(0, -.008, 0), kb + D * .026 + E * .012 + V(0, .022, 0), kb + E * .014 + V(0, .030, 0)], .019, .5, 9, face=kb, root=.7, peak=.5)
    # 6 две косички
    n = 'hair6'; cap(n)
    back(n, 1.500, [(66, 8, .05), (46, 9, .008)], .025, .0, spread=.066, z=-.075)
    side_locks(n, 1.47, .014)
    for s in (-1, 1):
        a0 = V(s * .072, 1.505, -.030); y = 0
        ring_(n, a0, .013)
        for i in range(8):
            c = a0 + V(s * (.010 + .012 * np.sin(i / 7 * np.pi)), -.016 - i * .031, .026 * ss(0, 5, i) + .002)
            r = .0195 * (1 - .05 * i)
            for u in (-1, 1):
                lock(n, [c + V(u * r * .75, .017, 0), c + V(u * r * .95, 0, .009), c + V(-u * r * .25, -.022, .009)], r * .78, .75, 7, face=c - V(0, 0, .02), root=.7, peak=.45, wf=T(1.22))
        e = a0 + V(s * .012, -.27, .03); ring_(n, e, .010)
        for u in (-1, 0, 1):
            lock(n, [e, e + V(u * .012, -.03, .004), e + V(u * .006, -.065, .002)], .010, .7, 7, face=e - V(0, 0, .03), wf=T(1.22))
    # 7 вихры: назад и вверх
    n = 'hair7'; cap(n); ahoge(n); side_locks(n, 1.510, .014, .008)
    rnd = np.random.default_rng(5)
    for el, k, up in ((72, 7, .030), (50, 9, .018), (26, 9, .002), (2, 8, -.016)):
        for i in range(k):
            az = 72 + 216 * (i + .5 * (el in (50, 2)) + .25) / k; j = rnd.uniform(-1, 1, 3)
            a = surf(az * .97, min(el + 24, 86), .010)[0]; b = surf(az, el, .026)[0]; q = surf(az, el - 14, .050 + .012 * j[0])[0]
            lock(n, [a, b, q + V(0, up + .012 * j[1], -.012)], .025, .42, 10, peak=.42)
    # 8 два хвоста
    n = 'hair8'; cap(n, back=-30); ahoge(n); side_locks(n, 1.45, .014)
    for s in (-1, 1):
        k = surf(s * 112, 34, .022)[0]
        for az, el in ((40, 56), (66, 58), (95, 66), (125, 62), (150, 54), (168, 34), (165, 8), (150, -14), (128, -22), (104, -4)):
            a = surf(s * az, el, .010)[0]
            lock(n, [a, (a + k) / 2 + (((a + k) / 2) - C) * .10, k], .022, .28, 8, peak=.5)
        ring_(n, k, .015, V(s, .25, -.3))
        for i in range(8):
            a = i / 8 * 2 * np.pi; o = V(np.cos(a) * .018, 0, np.sin(a) * .024)
            lock(n, [k, k + V(s * .036, .016, -.012) + o * .7, k + V(s * .072, -.06, -.018) + o * 1.4, k + V(s * .070, -.19, -.006) + o * 1.5, k + V(s * (.052 + .01 * np.cos(a)), -.33 - .025 * np.sin(2 * a), .012)], .020, .46, 13, wf=T(1.22), face=k + V(s * .06, -.12, -.01))
    # 9 растрёпанные
    n = 'hair9'; cap(n); ahoge(n); side_locks(n, 1.500, .0155, .008)
    back(n, 1.468, [(70, 9, .085), (54, 10, .045), (34, 10, .012)], .024, .016, spread=.088, z=-.092, mess=1.0, seed=8)
    for i, az in enumerate((-70, -100, 95, 65, 150, -150)):
        a = surf(az, 60, .012)[0]; b = surf(az * 1.03, 36, .034)[0]
        lock(n, [a, b, surf(az * 1.06, 12, .050)[0] + V(0, .006, 0)], .018, .4, 9)

def ring_(name, c, r, ax=None):
    H.ball(name, c, r, H.TRIM, H.w_one(H.HEA), 12, (1, .8, .8))
