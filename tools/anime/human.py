"""Гладкий аниме-человек: тело, одежда и причёски → models/anime/human.bin (читает scripts/common/anime_body.gd).
Запуск: python human.py [только эти части]. Суставы — как у фигуры «Аниме» (config/hero_figures/5_gladkoe.tres)."""
import sys, json, os
import numpy as np
from sdf import *
import fast_simplification as fs

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../models/anime')
BONES = ['hips', 'spine', 'chest', 'head', 'upper_arm.L', 'forearm.L', 'hand.L', 'thigh.L', 'shin.L', 'foot.L',
         'upper_arm.R', 'forearm.R', 'hand.R', 'thigh.R', 'shin.R', 'foot.R']
HIP, SPI, CHE, HEA = 0, 1, 2, 3
SKIN, HAIR, EYES, SHIRT, TRIM, PANTS, BOOTS, GLOVE, BELT, UNDER, PACK, ROLL, SOLE, METAL, SOCK = range(15)
SX, SY, EY_, WY = .1177, 1.3472, 1.0934, .8584      # плечо, локоть, кисть
LX, KY, AY = .068, .496, .08                         # бедро, колено, стопа

pieces = {}

# ───── кости ─────
def pack_w(w):
    """w — (n,16) → 4 кости на вершину"""
    ix = np.argsort(-w, axis=1)[:, :4]
    ww = np.take_along_axis(w, ix, 1)
    return ix, ww / ww.sum(1, keepdims=True)

def w_torso(p):
    w = np.zeros((len(p), 16)); y = p[:, 1]
    a, b, c = ss(.98, 1.09, y), ss(1.13, 1.26, y), ss(1.425, 1.485, y)
    w[:, HIP] = 1 - a; w[:, SPI] = a * (1 - b); w[:, CHE] = b * (1 - c); w[:, HEA] = c
    return w

def w_arm(p):
    """плечо, локоть и кисть; у корня — вместе с грудью"""
    w = np.zeros((len(p), 16)); y = p[:, 1]; ax = np.abs(p[:, 0])
    o = np.where(p[:, 0] > 0, 4, 10); i = np.arange(len(p))
    s = ss(-.034, .036, (ax - .101) - (np.maximum(y, 1.29) - 1.335) * .45)      # от туловища к руке
    q = ss(1.30, 1.21, y)      # ниже подмышки: чьё ближе, то и держит
    s = s * (1 - q) + q * ss(-.006, .006, torso(p) - arms(p))
    e = ss(EY_ + .03, EY_ - .03, y); h = ss(WY + .022, WY - .018, y)
    w[i, CHE] = 1 - s; w[i, o] = s * (1 - e); w[i, o + 1] = s * e * (1 - h); w[i, o + 2] = s * h
    return w

def w_leg(p, loose=False):
    w = np.zeros((len(p), 16)); y = p[:, 1]; x = p[:, 0]; i = np.arange(len(p))
    o = np.where(x > 0, 7, 13)
    s = ss(.965, .85, y) * (ss(0, .03, np.abs(x)) * .5 + .5)
    e = ss(KY + .045, KY - .045, y); h = ss(AY + .05, AY + .0, y)
    w[i, HIP] = 1 - s; w[i, o] = s * (1 - e); w[i, o + 1] = s * e * (1 - h); w[i, o + 2] = s * h
    return w

def w_one(b):
    def f(p):
        w = np.zeros((len(p), 16)); w[:, b] = 1; return w
    return f

def w_skirt(p, much=.62):
    """подол идёт за бёдрами, но мягче"""
    w = np.zeros((len(p), 16)); y = p[:, 1]; x = p[:, 0]
    s = ss(.97, .78, y) * much
    l = ss(-.09, .09, x)
    w[:, HIP] = 1 - s; w[:, 7] = s * l; w[:, 13] = s * (1 - l)
    return w

# ───── сбор частей ─────
def add(name, v, n, t, role, wf, tone=None, uv=None):
    v, n, t = np.asarray(v, float), np.asarray(n, float), np.asarray(t, int)
    b, w = pack_w(wf(v))
    role = np.full(len(v), role) if np.isscalar(role) else role
    tone = np.ones(len(v)) if tone is None else np.asarray(tone) * np.ones(len(v))
    uv = np.zeros((len(v), 2)) if uv is None else uv
    q = pieces.setdefault(name, dict(v=[], n=[], t=[], r=[], s=[], uv=[], b=[], w=[], k=0))
    q['t'].append(t + q['k']); q['k'] += len(v)
    for k, a in zip(('v', 'n', 'r', 's', 'uv', 'b', 'w'), (v, n, role, tone, uv, b, w)):
        q[k].append(a)

def both(name, v, n, t, role, wf, tone=None, uv=None):
    add(name, v, n, t, role, wf, tone, uv)
    m = V(-1, 1, 1)
    add(name, v * m, n * m, np.asarray(t)[:, ::-1], role, wf, tone, uv)

def grid_mesh(P, close=True, flip=False):
    """P — (строки, столбцы, 3)"""
    R, C = P.shape[:2]; t = []
    for i in range(R - 1):
        for j in range(C if close else C - 1):
            a, b = i * C + j, i * C + (j + 1) % C
            c, d = a + C, b + C
            t += [[a, b, d], [a, d, c]] if not flip else [[a, d, b], [a, c, d]]
    return np.array(t)

def grid_norm(P, close=True, flip=False):
    if close:
        du = np.roll(P, -1, 1) - np.roll(P, 1, 1)
    else:
        du = np.gradient(P, axis=1)
    dv = np.gradient(P, axis=0)
    n = np.cross(du, dv)
    n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-12
    return -n if flip else n

def sheet(name, P, role, wf, close=True, tone=None, two=True, thick=.004, inner=UNDER, sym=False):
    """лоскут ткани из колец сверху вниз (обход столбцов — против часовой сверху: +z → +x); two — с изнанкой"""
    P = np.asarray(P, float); C = P.shape[1]
    put = both if sym else add
    role = np.broadcast_to(np.asarray(role), P.shape[:2]).reshape(-1) if not np.isscalar(role) else role
    tone = None if tone is None else np.broadcast_to(tone, P.shape[:2]).reshape(-1)
    # столбцы: +z → +x → −z; строки вниз. du×dv смотрит внутрь → flip
    n = grid_norm(P, close, True); t = grid_mesh(P, close, False)
    g = np.cross(P.reshape(-1, 3)[t[:, 1]] - P.reshape(-1, 3)[t[:, 0]], P.reshape(-1, 3)[t[:, 2]] - P.reshape(-1, 3)[t[:, 0]])
    if np.einsum('ij,ij->', g, n.reshape(-1, 3)[t[:, 0]]) < 0:
        t = t[:, ::-1]
    put(name, P.reshape(-1, 3), n.reshape(-1, 3), t, role, wf, tone)
    if two:
        Q = P - n * thick
        put(name, Q.reshape(-1, 3), -n.reshape(-1, 3), t[:, ::-1], inner, wf, .75)

def ring(f, y, d, k=40, c=(0, 0), a0=0.0, a1=360.0, tilt=None, far=.45):
    """точки на форме f по кругу на высоте y (d — отступ наружу, число или функция угла)"""
    full = abs(a1 - a0) >= 359.9
    a = np.radians(np.linspace(a0, a1, k, endpoint=not full))
    D = np.stack([np.sin(a), np.zeros(k), np.cos(a)], -1)
    O = np.tile(V(c[0], 0, c[1]), (k, 1)); O[:, 1] = y if tilt is None else y + tilt(np.degrees(a))
    r = cast(f, O, D, far)
    dd = d(np.degrees(a)) if callable(d) else d
    return O + D * (r + dd)[:, None]

def band(name, f, rows, role, wf, k=40, c=(0, 0), sym=False, tilt=None, tone=None, **kw):
    """пояс, кант, манжета: rows — [y, отступ]; первый и последний ряд лучше утопить"""
    P = np.stack([ring(f, y, d, k, c, tilt=tilt, **kw) for y, d in rows])
    sheet(name, P, role, wf, abs(kw.get('a1', 360) - kw.get('a0', 0)) >= 359.9, tone, False, sym=sym)

# ───── тело ─────
torso = smin([
    ell((0, 1.292, -.006), (.097, .108, .070)),
    ell((0, 1.292, .018), (.080, .066, .062)),
    ell((0, 1.118, .002), (.0625, .15, .049)),
    ell((0, .935, -.004), (.100, .078, .076)),
    mir(cone((.046, .905, -.026), (.046, .915, -.026), .060, .055)),
], .038)
neck = smin([cone((0, 1.34, -.02), (0, 1.52, .002), .040, .0325),
             mir(cone((0, 1.408, -.022), (.101, 1.353, -.006), .026, .034))], .045)
arm = smin([cone((SX - .006, SY - .006, -.002), (SX, 1.24, 0), .0355, .0305),
            cone((SX, 1.24, 0), (SX, EY_, -.002), .0305, .0250),
            cone((SX, EY_, -.002), (SX, 1.02, .001), .0265, .0275),
            cone((SX, 1.02, .001), (SX, WY + .01, .004), .0275, .0185, (1, 1, 1))], .02)
hand = smin([ell((SX, WY - .036, .006), (.0155, .043, .032)),
             cone((SX, WY + .02, .004), (SX, WY - .02, .005), .0185, .017)] +
            [tube([(SX + .002, WY - .066, z), (SX - .001, WY - .096 - d, z * 1.06 + .003), (SX - .012, WY - .124 - d, z * 1.02 + .004)], [.0088, .0082, .0062])
             for z, d in ((-.017, -.006), (-.002, .002), (.0125, .003), (.027, -.004))] +
            [tube([(SX - .004, WY - .016, .026), (SX - .010, WY - .046, .046), (SX - .013, WY - .074, .050)], [.0105, .0095, .0072])], .009)
leg = smin([cone((LX - .003, .89, -.002), (LX - .001, .70, .004), .0700, .0560),
            cone((LX - .001, .70, .004), (LX - .003, KY + .02, .006), .0560, .0390),
            ell((LX - .003, KY, .009), (.0355, .05, .039)),
            cone((LX - .003, KY, .003), (LX - .001, .36, -.006), .0370, .0385),
            ell((LX + .002, .375, -.016), (.0365, .10, .0365)),
            cone((LX, .36, -.006), (LX, .10, -.006), .0370, .0225)], .022)
arms, legs, hands = mir(arm), mir(leg), mir(hand)
trunk = smin([torso, neck], .04)
def body_up(p):
    a, b = trunk(p), arms(p); k = .001 + .031 * ss(1.225, 1.29, p[..., 1])      # рука срастается только у плеча
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)
low = smin([torso, legs], .03)

# голова: круглый череп, полные щёки, узкий подбородок, чуть заметный нос
HC = V(0, 1.600, -.008)
skull = smin([
    ell((0, 1.602, -.010), (.0800, .092, .094)),
    ell((0, 1.560, .020), (.0665, .066, .066)),
    mir(ell((.023, 1.532, .040), (.028, .032, .037))),
    ell((0, 1.4885, .061), (.0105, .0115, .0145)),
    mir(cone((.053, 1.548, -.008), (.009, 1.489, .054), .012, .008)),
], .036)
# плоскость лица чуть срезана, под глазами впадинки
face_f = sub(skull, mir(ell((.036, 1.561, .112), (.027, .021, .026))), .016)
nose = smin([ell((0, 1.5325, .0905), (.0045, .0045, .0075)), cone((0, 1.556, .0835), (0, 1.535, .0885), .003, .0038)], .008)
ear = sub(ell((.0785, 1.556, -.010), (.0085, .0225, .0140)), ell((.0875, 1.558, -.004), (.0065, .015, .0085)), .004)
head = smin([face_f, nose], .013)
head = smin([head, mir(ear)], .006)
FACE_BOX = (.1, 1.47, .2)      # половина ширины, низ, высота картинки лица

def do_head():
    f = smin([head, cone((0, 1.40, -.016), (0, 1.53, .002), .0335, .032)], .016)
    v, n, t = mesh(f, (-.11, 1.41, -.13), (.11, 1.72, .12), .004, 3400, .0035)
    # тень на лице ровная, без пятен: направления — как у простого овала, нос и скулы света не ломают
    e = ell((0, 1.575, -.02), (.085, .125, .105)); m = grad(e, v)
    k = (ss(1.475, 1.50, v[:, 1]) * ss(.0, .05, v[:, 2]))[:, None] * .85
    nn = n * (1 - k) + m * k; nn /= np.linalg.norm(nn, axis=1, keepdims=True)
    hw, y0, hh = FACE_BOX
    uv = np.stack([(v[:, 0] + hw) / (2 * hw), 1 - (v[:, 1] - y0) / hh], -1)
    bad = (n[:, 2] < .05) | (v[:, 2] < .02) | (v[:, 1] < y0 + .004)
    uv[bad] = 0
    # треугольник с одной выпавшей точкой растянул бы картинку
    tb = bad[t].any(1); mark = np.zeros(len(v), bool); mark[t[tb].reshape(-1)] = True
    keep = ~mark | bad
    # вершины на границе: рисунка там нет, картинка прозрачная — координаты оставляем, а треугольники получают свои копии
    idx = np.where(mark & ~bad)[0]; mp = np.arange(len(v)); mp[idx] = len(v) + np.arange(len(idx))
    t2 = t.copy(); t2[tb] = mp[t[tb]]
    v = np.vstack([v, v[idx]]); nn = np.vstack([nn, nn[idx]]); uv = np.vstack([uv, np.zeros((len(idx), 2))])
    ao = 1 - .30 * ss(1.492, 1.462, v[:, 1]) * ss(.06, .0, np.abs(v[:, 2] - .0) - .02)
    add('head', v, nn, t2, SKIN, lambda p: w_torso(p) if False else w_neck(p), ao, uv)

def w_neck(p):
    w = np.zeros((len(p), 16)); s = ss(1.415, 1.478, p[:, 1] + p[:, 2] * .15)
    w[:, HEA] = s; w[:, CHE] = 1 - s
    return w

def split(v, n, t, parts, wf, role=SKIN, tone=None):
    """разрезать готовую сетку на куски по середине треугольника: щелей не видно"""
    c = v[t].mean(1)
    for name, fn in parts:
        q = t[fn(c)]
        u, inv = np.unique(q.reshape(-1), return_inverse=True)
        add(name, v[u], n[u], inv.reshape(-1, 3), role, wf, None if tone is None else tone[u])

def do_body():
    v, n, t = mesh(body_up, (-.18, WY - .002, -.11), (.18, 1.445, .12), .006, 3200)
    ax = lambda c: np.abs(c[:, 0])
    is_arm = lambda c: (ax(c) > .082) & (arms(c) < torso(c)) & (arms(c) < .004)
    split(v, n, t, [('bust', lambda c: ~is_arm(c) & (c[:, 1] > 1.22)),
                    ('arm_a', lambda c: is_arm(c) & (c[:, 1] > 1.23)),
                    ('arm_b', lambda c: is_arm(c) & (c[:, 1] <= 1.23) & (c[:, 1] > 1.0)),
                    ('arm_c', lambda c: is_arm(c) & (c[:, 1] <= 1.0) & (c[:, 1] > WY + .012))], w_arm_t)
    v, n, t = mesh(hand, (SX - .05, WY - .15, -.06), (SX + .05, WY + .03, .08), .0032, 760)
    k = v[t].mean(1)[:, 1] < WY + .0125
    both('hand', v, n, t[k], SKIN, w_arm)
    v, n, t = mesh(low, (-.17, .09, -.12), (.17, .99, .12), .0075, 2600)
    split(v, n, t, [('leg_a', lambda c: c[:, 1] > .60), ('leg_b', lambda c: (c[:, 1] <= .60) & (c[:, 1] > .36)),
                    ('leg_c', lambda c: (c[:, 1] <= .36) & (c[:, 1] > .10))], w_leg)

def w_arm_t(p):
    a, b = w_torso(p), w_arm(p)
    # у руки — свои кости; грудь из w_arm заменяется всем туловищем
    c = b[:, CHE:CHE + 1].copy(); b[:, CHE] = 0
    a[:, HEA] *= 0; a /= np.maximum(a.sum(1, keepdims=True), 1e-6)
    return a * c + b

# ───── одежда ─────
on_arm = lambda p: ss(-.012, .012, torso(p) - arms(p))

def do_tops():
    slv = {0: 1.205, 1: WY + .035, 2: None}
    for kind, y1 in slv.items():
        wt = w_torso if kind == 2 else w_arm_t
        if y1 is None:
            shape = off(trunk, .0075)
            shape = sub(shape, mir(cone((.150, 1.44, 0), (.150, 1.27, 0), .043, .040, (1, 1, 1.6))), .008)
        elif kind == 0:
            shape = off(body_up, lambda p: .0075 + (.003 + .006 * ss(1.33, 1.20, p[:, 1])) * on_arm(p))
        else:
            fold = lambda p: .0022 * np.sin(p[:, 1] * 95 + p[:, 2] * 30) * ss(.035, .0, np.abs(p[:, 1] - 1.10))
            shape = off(body_up, lambda p: .0075 + on_arm(p) * (.003 + .011 * ss(1.05, .90, p[:, 1]) + fold(p)))
        if y1 is not None:      # рука длиннее рукава — срез
            shape = smax(shape, lambda p: np.where(arms(p) < torso(p), y1 - p[:, 1], -1.))
        shape = smax(shape, lambda p: np.where((arms(p) < .021) & (torso(p) > .0125), -1., 1.012 - p[:, 1]))
        # вырез: мысок спереди, сзади — под шею
        shape = smax(shape, lambda p: p[:, 1] - (1.412 - 1.15 * np.clip(.034 - np.abs(p[:, 0]) * .85, 0, 1) * ss(.0, .04, p[:, 2]) * 1.55))
        v, n, t = mesh(shape, (-.19, .865 if kind == 1 else 1.0, -.12), (.19, 1.44, .13), .005, 3000, .003)
        # закрытое снизу и сверху не нужно
        c = v[t].mean(1); g = n[t].mean(1)
        t = t[~((c[:, 1] < 1.016) & (g[:, 1] < -.7))]
        ao = 1 - .16 * ss(.02, .0, np.abs(np.abs(v[:, 0]) - .088)) * ss(1.30, 1.24, v[:, 1])
        add('top%d' % kind, v, n, t, SHIRT, wt, ao)
        # кант выреза: там, где ткань кончается сверху
        A = np.radians(np.linspace(0, 360, 45)); D = np.stack([np.sin(A), 0 * A, np.cos(A)], -1)
        O = np.tile(V(0, 1.40, -.018), (45, 1)); g0 = off(trunk, .0075) if kind != 1 else off(trunk, .0075)
        r = np.full(45, .05)
        for _ in range(12):
            X = O + D * r[:, None]
            O[:, 1] = O[:, 1] * .4 + .6 * (1.410 - 1.7825 * np.clip(.034 - np.abs(X[:, 0]) * .85, 0, 1) * ss(.0, .04, X[:, 2]))
            r = cast(g0, O, D, .14)
        rope('top%d' % kind, O + D * r[:, None], .0042, TRIM, w_arm_t, 6)
        if kind != 2:
            c0 = (SX, 0.0)
            f = shape_arm(kind)
            for sgn in (0,):
                y = y1
                band('top%d' % kind, f, [[y + .014, -.001], [y + .013, .003], [y - .001, .004], [y - .003, -.004]], TRIM, w_arm, 22, c0, sym=True, far=.1)
        # планка спереди с кантами по краям и пуговицы
        g1 = off(trunk, .0075)
        def strip(x0, x1, d, role, k=5, y0=1.338):
            P = []
            for y in np.linspace(y0, 1.02, 16):
                x = np.linspace(x0, x1, k); o = np.stack([x, np.full(k, y), np.zeros(k)], -1)
                r = cast(g1, o, np.tile(V(0, 0, 1), (k, 1)), .2)
                P.append(o + V(0, 0, 1) * (r + d)[:, None])
            sheet('top%d' % kind, np.array(P), role, w_arm_t, False, two=False)
        strip(-.017, .017, .0030, UNDER)
        for u in (-1, 1):
            strip(u * .0195 - .003, u * .0195 + .003, .0042, TRIM, 3)
            # шов от плеча к поясу
            L = []
            for y in np.linspace(1.375, 1.03, 24):
                x = u * (.062 - .018 * ss(1.36, 1.10, y)); o = V(x, y, 0)[None]
                L.append(o[0] + V(0, 0, 1) * (cast(g1, o, V(0, 0, 1)[None], .2)[0] + .0005))
            rope('top%d' % kind, np.array(L), .0021, UNDER, wt, 4)
        for y in (1.305, 1.25, 1.195, 1.14, 1.085):
            o = V(0, y, 0)[None]; ball('top%d' % kind, V(0, y, cast(g1, o, V(0, 0, 1)[None], .2)[0] + .0045), .0055, METAL, w_arm_t)

def shape_arm(kind):
    if kind == 0:
        return off(arm, .0165)
    return off(arm, lambda p: .0115 + .011 * ss(1.05, .90, p[:, 1]))

def edge_pt(shape, sx, cz):
    """верхний край ткани в направлении (sx, cz) от шеи"""
    D = V(sx, 0, cz)
    # спереди вырез глубже: ищем самую высокую точку поверхности, которая ещё ткань
    best = None
    for y in np.arange(1.425, 1.33, -.002):
        o = V(0, y, -.018)
        r = np.linspace(.01, .12, 90)
        p = o + D * r[:, None]
        ins = shape(p) < 0
        if ins.any():
            best = p[ins][0] * .35 + p[ins][-1] * .65 if ins.sum() < 12 else p[ins][min(6, ins.sum() - 1)]
            break
    return best if best is not None else V(sx * .04, 1.40, cz * .04 - .018)

def rope(name, L, r, role, wf, k=5, tone=None, flat=1.0):
    """кант по ломаной"""
    L = np.asarray(L, float)
    for _ in range(2):
        L[1:-1] = L[1:-1] * .5 + (L[:-2] + L[2:]) * .25
    T = np.gradient(L, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-9
    U = np.cross(T, V(0, 1, .001)); U /= np.linalg.norm(U, axis=1, keepdims=True) + 1e-9
    W = np.cross(T, U)
    a = np.linspace(0, 2 * np.pi, k, endpoint=False)
    N = U[:, None] * np.cos(a)[None, :, None] + W[:, None] * np.sin(a)[None, :, None]
    P = L[:, None] + N * r
    t = grid_mesh(P); q = P.reshape(-1, 3); nn = N.reshape(-1, 3)
    if np.einsum('ij,ij->', np.cross(q[t[:, 1]] - q[t[:, 0]], q[t[:, 2]] - q[t[:, 0]]), nn[t[:, 0]]) < 0:
        t = t[:, ::-1]
    add(name, q, nn, t, role, wf, tone)

def ball(name, c, r, role, wf, k=8, flat=(1, 1, .6)):
    la = np.linspace(0, np.pi, 5); lo = np.linspace(0, 2 * np.pi, k, endpoint=False)
    N = np.stack([np.sin(la)[:, None] * np.sin(lo), np.cos(la)[:, None] * np.ones(k), np.sin(la)[:, None] * np.cos(lo)], -1)
    P = V(*c) + N * r * V(*flat)
    sheet(name, P, role, wf, True, None, False)

def do_bottom():
    waist = smin([torso, legs], .03)
    # фалды: сзади длинные, спереди расходятся
    def tails(name, a0, L0, L1, flare, folds, role, trim, wf, k=56, hem=2):
        A = np.linspace(a0, 360 - a0, k)
        R = 13; P = np.zeros((R, k, 3))
        for i in range(R):
            q = i / (R - 1)
            ln = L0 + (L1 - L0) * ss(a0, 150, np.minimum(A, 360 - A))
            for j, a in enumerate(A):
                y = 1.035 - ln[j] * q
                P[i, j] = (a, y, q)
        a = np.radians(P[..., 0]); D = np.stack([np.sin(a), 0 * a, np.cos(a)], -1)
        O = np.zeros_like(D); O[..., 1] = P[..., 1]
        r = cast(waist, O.reshape(-1, 3), D.reshape(-1, 3)).reshape(R, k)
        r0 = r[0]
        q = P[..., 2]
        # ткань не липнет к ногам: радиус только растёт книзу
        r = np.maximum.accumulate(r, 0)
        r = r + .010 + flare * q ** 1.25 + folds[1] * q * np.sin(a * folds[0])
        P2 = O + D * r[..., None]
        ro = np.full((R, k), role); 
        ro[-hem:] = trim
        if a0 > 1:
            ro[:, :2] = trim; ro[:, -2:] = trim
        # границы цветов — своими рядами, чтобы не размазывались
        P2, ro = crisp(P2, ro, a0 > 1)
        tone = 1 - .10 * (np.sin(np.arctan2(P2[..., 0], P2[..., 2]) * folds[0]) < -.3) * ss(1.0, .85, P2[..., 1])
        sheet(name, P2, ro, wf, a0 <= 1, tone, True)
    tails('tails', 38, .150, .36, .036, (9, .006), SHIRT, TRIM, w_skirt)
    tails('skirt', .0, .285, .285, .105, (18, .0105), TRIM, UNDER, lambda p: w_skirt(p, .5), 108)
    # штаны
    f = off(low, lambda p: .006 + .003 * ss(.62, .5, p[:, 1]) + .0010 * np.sin(p[:, 1] * 120 + p[:, 0] * 60) * ss(.06, .0, np.abs(p[:, 1] - KY)))
    f = smax(f, lambda p: .115 - p[:, 1])
    f = smax(f, lambda p: p[:, 1] - 1.045)
    v, n, t = mesh(f, (-.17, .10, -.12), (.17, 1.06, .12), .0065, 2600)
    add('pants', v, n, t, PANTS, w_leg)
    f = off(low, .006); f = smax(f, lambda p: .765 - p[:, 1]); f = smax(f, lambda p: p[:, 1] - 1.045)
    v, n, t = mesh(f, (-.17, .74, -.12), (.17, 1.06, .12), .0075, 1300)
    add('shorts', v, n, t, UNDER, w_leg)
    # чулки под юбкой
    f = off(leg, .0035); f = smax(f, lambda p: .11 - p[:, 1]); f = smax(f, lambda p: p[:, 1] - .665)
    v, n, t = mesh(f, (LX - .09, .1, -.1), (LX + .09, .69, .1), .006, 1100)
    both('socks', v, n, t, SOCK, w_leg)
    band('socks', leg, [[.672, -.002], [.671, .006], [.652, .006], [.651, .001]], TRIM, w_leg, 24, (LX, 0), sym=True, far=.12)

def crisp(P, ro, cols):
    """раздвоить ряды и столбцы на стыке цветов"""
    def dup(P, ro, ax):
        idx, sec = [], []
        n = P.shape[ax]
        for i in range(n):
            idx.append(i); sec.append(i)
            if i + 1 < n:
                a, b = np.take(ro, i, ax), np.take(ro, i + 1, ax)
                if (a != b).mean() > .5:
                    idx.append(i); sec.append(i + 1)
        return np.take(P, idx, ax), np.take(ro, sec, ax)
    P, ro = dup(P, ro, 0)
    if cols:
        P, ro = dup(P, ro, 1)
    return P, ro

def do_boots():
    sole_y = 0.0
    foot = smin([ell((LX + .001, .038, .054), (.0345, .033, .070)), ell((LX, .048, -.016), (.0295, .046, .036)),
                 cone((LX, .06, -.006), (LX, .16, -.006), .030, .030), ell((LX - .001, .031, .092), (.0295, .026, .040))], .03)
    foot = smax(foot, lambda p: .012 - p[:, 1], .006)
    for nm, y1 in (('boots_low', .20), ('boots_high', .43)):
        up = off(leg, lambda p: .0105 + .003 * np.sin(p[:, 1] * 150) * ss(.17, .12, p[:, 1]) * ss(.08, .11, p[:, 1]))
        f = smin([foot, smax(up, lambda p: .09 - p[:, 1])], .02)
        f = smax(f, lambda p: p[:, 1] - y1)
        v, n, t = mesh(f, (LX - .09, .0, -.1), (LX + .09, y1 + .02, .16), .005, 900)
        ao = 1 - .15 * ss(.05, .02, v[:, 1])
        both(nm, v, n, t, BOOTS, w_leg, ao)
        # подошва с каблуком
        s = smax(off(foot, .004), lambda p: p[:, 1] - .019)
        s = smax(s, lambda p: .0 - p[:, 1])
        s2 = lambda p: foot(p * V(1, 0, 1) + V(0, .028, 0)) - .0035
        s = smax(smax(s2, lambda p: p[:, 1] - .021), lambda p: .0005 - p[:, 1] + .008 * ss(.0, .02, p[:, 2] - .008) * ss(.05, .03, p[:, 2]))
        v, n, t = mesh(s, (LX - .07, -.01, -.09), (LX + .07, .04, .17), .0035, 240)
        both(nm, v, n, t, SOLE, w_leg)
        # отворот и ремешок
        g = off(leg, .010)
        fl = .010 if y1 > .3 else .006
        band(nm, g, [[y1 + .012, -.012], [y1 + .012, fl + .002], [y1 + .004, fl + .004], [y1 - .030, fl], [y1 - .032, -.002]], TRIM, w_leg, 26, (LX, -.004), sym=True, far=.12)
        fr = smin([foot, smax(up, lambda p: .09 - p[:, 1])], .02)
        band(nm, fr, [[.112, -.001], [.111, .004], [.094, .004], [.093, -.001]], BELT, w_leg, 26, (LX, -.004), sym=True, far=.14, tilt=lambda a: .010 * np.cos(np.radians(a)))
        if y1 > .3:
            band(nm, off(leg, .0105), [[.345, -.001], [.344, .0035], [.330, .0035], [.329, -.001]], BELT, w_leg, 26, (LX, -.004), sym=True, far=.12)

def do_gloves():
    f = off(smin([arm, hand], .008), lambda p: .0032 + .003 * ss(.92, .97, p[:, 1]))
    f = smax(f, lambda p: p[:, 1] - 1.0)
    f = smax(f, lambda p: (WY - .088) - p[:, 1] - .15 * np.maximum(p[:, 2] - .03, 0))      # пальцы открыты
    v, n, t = mesh(f, (SX - .06, WY - .13, -.06), (SX + .06, 1.02, .08), .0038, 800)
    both('gloves', v, n, t, GLOVE, w_arm)
    a = off(arm, .006)
    band('glove_cuff', a, [[1.012, -.006], [1.012, .008], [1.004, .0095], [.972, .005], [.970, -.002]], TRIM, w_arm, 22, (SX, 0), sym=True, far=.1)
    band('gloves', a, [[.893, -.002], [.892, .003], [.878, .003], [.877, -.002]], BELT, w_arm, 22, (SX, .003), sym=True, far=.1)

def do_extra():
    waist = off(smin([torso, legs], .03), .0105)
    til = lambda a: -.006 * np.cos(np.radians(a))
    band('belt', waist, [[1.042, -.004], [1.042, .008], [1.036, .0095], [1.012, .0095], [1.006, .008], [1.006, -.004]], BELT, w_torso, 48, tilt=til)
    q = ring(waist, 1.018, .0115, 1, (0, 0), 0, 360)[0]
    # пряжка
    for s, r, z in ((.021, METAL, 0), (.0125, BELT, .0022)):
        P = np.array([[(x * s, 1.018 + y * s * .82, q[2] + z + d) for x, y in ((-1, 1), (-1, -1), (1, -1), (1, 1))][::-1] for d in (.003, .003)])
        P = P[0]
        n = np.tile(V(0, 0, 1), (4, 1)); add('belt', P, n, [[0, 2, 1], [0, 3, 2]] if np.cross(P[2] - P[0], P[1] - P[0])[2] > 0 else [[0, 1, 2], [0, 2, 3]], r, w_torso)
    # сумочка на боку
    pf = lambda p: np.linalg.norm(np.maximum(np.abs((p - V(-.108, .985, .035)) @ rot(-68).T) - V(.022, .026, .010), 0), axis=1) - .008
    v, n, t = mesh(pf, (-.16, .93, -.02), (-.06, 1.04, .09), .004, 320); add('belt', v, n, t, BELT, w_one(HIP))
    pf2 = lambda p: np.linalg.norm(np.maximum(np.abs((p - V(-.108, .9995, .035)) @ rot(-68).T) - V(.0225, .0125, .0115), 0), axis=1) - .009
    v, n, t = mesh(pf2, (-.16, .93, -.02), (-.06, 1.04, .09), .004, 260); add('belt', v, n, t, TRIM, w_one(HIP))
    # воротник-стойка
    c = cone((0, 1.38, -.02), (0, 1.50, -.004), .043, .042)
    k = 40; P = []
    for q_, (y, d) in enumerate(((1.398, .004), (1.410, .004), (1.440, .0065), (1.4405, .0065), (1.452, .009))):
        P.append(ring(c, y, d, k, (0, -.012), 24, 336, tilt=lambda a: .010 * (1 - np.cos(np.radians(a))) * .5 - .0, far=.12))
    P = np.array(P); ro = np.full(P.shape[:2], SHIRT); ro[3:] = TRIM
    sheet('collar', P, ro, w_arm_t, False, None, True, .004, SHIRT)
    # плащ
    R, k = 16, 40; A = np.linspace(62, 298, k); P = np.zeros((R, k, 3))
    for i in range(R):
        s = i / (R - 1); y = 1.398 - .015 * ss(0, .1, s) - .80 * s ** 1.0
        r = .052 + .078 * ss(0, .13, s) + .05 * s + .10 * s ** 2
        a = np.radians(180 + (A - 180) * (1 - .22 * s))
        wv = .013 * s * np.sin(np.radians(A) * 11)
        P[i, :, 0] = np.sin(a) * (r * 1.10 + wv); P[i, :, 1] = y - .05 * ss(.0, .12, s) * np.abs(np.sin(a)) * (1 - s); P[i, :, 2] = np.cos(a) * (r * .85 + wv) - .018
    ro = np.full((R, k), TRIM); ro[-2:] = METAL
    P, ro = crisp(P, ro, False)
    sheet('cape', P, ro, w_cape, False, None, True, .004, UNDER)
    # рюкзак со скаткой
    pk = lambda p: np.linalg.norm(np.maximum(np.abs(p - V(0, 1.225, -.145)) - V(.078, .085, .034), 0), axis=1) - .022
    v, n, t = mesh(pk, (-.13, 1.08, -.23), (.13, 1.37, -.06), .007, 700); add('pack', v, n, t, PACK, w_one(CHE))
    fl = lambda p: np.linalg.norm(np.maximum(np.abs(p - V(0, 1.283, -.149)) - V(.080, .034, .037), 0), axis=1) - .024
    v, n, t = mesh(fl, (-.13, 1.18, -.24), (.13, 1.39, -.06), .007, 600); add('pack', v, n, t, TRIM, w_one(CHE), .9)
    for s in (-1, 1):
        po = lambda p: np.linalg.norm(np.maximum(np.abs(p - V(s * .108, 1.18, -.14)) - V(.008, .03, .022), 0), axis=1) - .012
        v, n, t = mesh(po, (s * .108 - .04, 1.1, -.2), (s * .108 + .04, 1.26, -.08), .006, 240); add('pack', v, n, t, PACK, w_one(CHE), .9)
        # лямки поверх плеч
        L = []
        for q_ in np.linspace(0, 1, 22):
            a = np.radians(-35 + q_ * 250)
            o = V(s * .062, 1.27, -.005); D = V(0, np.sin(a), np.cos(a))
            r = cast(off(body_up, .012), o[None], D[None], .3)[0]
            L.append(o + D * r)
        strap('pack', np.array(L), .012, BELT, w_arm_t)
    ro_ = cone((-.115, 1.375, -.142), (.115, 1.375, -.142), .034, .034)
    ro_ = smax(ro_, lambda p: np.abs(p[:, 0]) - .118, .008)
    v, n, t = mesh(ro_, (-.17, 1.32, -.2), (.17, 1.43, -.09), .006, 460); add('roll', v, n, t, ROLL, w_one(CHE))
    for x in (-.062, .062):
        P = np.stack([np.stack([np.full(16, x + dx), 1.375 + np.cos(b) * .0368, -.142 + np.sin(b) * .0368], -1) for dx in (-.008, .008) for b in [np.linspace(0, 2 * np.pi, 16, endpoint=False)]])
        n = np.stack([np.stack([0 * b, np.cos(b), np.sin(b)], -1) for b in [np.linspace(0, 2 * np.pi, 16, endpoint=False)] * 2])
        t = grid_mesh(P); g = np.cross(P.reshape(-1, 3)[t[:, 1]] - P.reshape(-1, 3)[t[:, 0]], P.reshape(-1, 3)[t[:, 2]] - P.reshape(-1, 3)[t[:, 0]])
        if np.einsum('ij,ij->', g, n.reshape(-1, 3)[t[:, 0]]) < 0: t = t[:, ::-1]
        add('roll', P.reshape(-1, 3), n.reshape(-1, 3), t, BELT, w_one(CHE))

def w_cape(p):
    w = np.zeros((len(p), 16)); s = ss(1.30, .85, p[:, 1])
    w[:, CHE] = 1 - s; w[:, SPI] = s * .45; w[:, HIP] = s * .55
    return w

def strap(name, L, hw, role, wf):
    f = off(body_up, .012); N = grad(f, L)
    X = np.tile(V(1, 0, 0), (len(L), 1))
    P = np.stack([L - X * hw - N * .004, L - X * hw + N * .003, L + X * hw + N * .003, L + X * hw - N * .004], 1)
    t = grid_mesh(P, False); q = P.reshape(-1, 3); nn = np.repeat(N, 4, 0)
    if np.einsum('ij,ij->', np.cross(q[t[:, 1]] - q[t[:, 0]], q[t[:, 2]] - q[t[:, 0]]), nn[t[:, 0]]) < 0: t = t[:, ::-1]
    add(name, q, nn, t, role, wf)

def rot(d):
    a = np.radians(d); c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])

def far(q, part=.22):
    from scipy.spatial import cKDTree
    A = {k: (np.concatenate(q[k]) if k in 'rs' else np.vstack(q[k])) for k in ('v', 'n', 'r', 's', 'uv', 'b', 'w', 't')}
    o = dict(v=[], n=[], t=[], r=[], s=[], uv=[], b=[], w=[], k=0)
    for role in np.unique(A['r']):
        t = A['t'][A['r'][A['t'][:, 0]] == role]
        ix, inv = np.unique(t.reshape(-1), return_inverse=True)
        v0 = A['v'][ix]
        # одинаковые точки швов — вместе, иначе сетка расползётся
        _, a, b = np.unique(np.round(v0, 5), axis=0, return_index=True, return_inverse=True)
        t = b.reshape(-1)[inv.reshape(-1, 3)]; v0 = v0[a]; ix = ix[a]
        t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
        v = v0
        if len(t) > 24:
            v, t = fs.simplify(v0.astype(np.float32), t.astype(np.int32), target_count=max(12, int(len(t) * part)), agg=6)
        if len(t) == 0: continue
        j = ix[cKDTree(v0).query(v)[1]]
        o['v'].append(v); o['t'].append(t + o['k']); o['k'] += len(v)
        for k in ('n', 'r', 's', 'uv', 'b', 'w'): o[k].append(A[k][j])
    return o

def save():
    os.makedirs(OUT, exist_ok=True)
    head_, blob, at = {}, b'', 0
    for k in list(pieces):
        pieces[k + '~'] = far(pieces[k])
    for k, q in pieces.items():
        v, n = np.vstack(q['v']), np.vstack(q['n'])
        t = np.vstack(q['t'])[:, ::-1]        # в Godot снаружи — по часовой стрелке
        r, s = np.concatenate(q['r']), np.concatenate(q['s'])
        uv, b, w = np.vstack(q['uv']), np.vstack(q['b']), np.vstack(q['w'])
        parts = [v.astype('<f4').tobytes(), n.astype('<f4').tobytes(), uv.astype('<f4').tobytes(),
                 np.stack([r, s], -1).astype('<f4').tobytes(), b.astype('<i4').tobytes(), w.astype('<f4').tobytes(), t.astype('<i4').tobytes()]
        data = b''.join(parts)
        head_[k] = [len(v), len(t), len(blob)]
        blob += data
        if '~' not in k: print('%-12s %5d вершин %5d треуг.' % (k, len(v), len(t)))
    json.dump(head_, open('/tmp/t/human.json', 'w')); open('/tmp/t/human.raw', 'wb').write(blob)

if __name__ == '__main__':
    import hair, time
    jobs = dict(head=do_head, body=do_body, tops=do_tops, bottom=do_bottom, boots=do_boots, gloves=do_gloves, extra=do_extra, hair=lambda: hair.run(sys.modules['__main__']))
    for k, f in jobs.items():
        t0 = time.time(); f(); print('—', k, '%.1f с' % (time.time() - t0))
    save()
