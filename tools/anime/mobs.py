"""Фигурки из кубиков → гладкие. Вход /tmp/t/mobs_in.json (dump.gd), выход /tmp/t/mobs.json + .raw (дальше pack.gd -- mobs).
Форма: кубики размываются, лишние ступеньки сглаживаются, сетка упрощается. Краски режутся по ровным границам.
Глаза: пара пятен цвета глаз заменяется гладкими овалами с бликами, они лежат на готовой форме."""
import json, base64, sys
import numpy as np
from multiprocessing import Pool
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes
import fast_simplification as fs

UP = 3
PAD = 3
DARK, WHITE = 250, 251
EYES = {"1a1622"}
lum = lambda c: (0.3 * int(c[:2], 16) + 0.59 * int(c[2:4], 16) + 0.11 * int(c[4:6], 16)) / 255

def normals(v, f):
    n = np.zeros_like(v)
    c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for i in range(3):
        np.add.at(n, f[:, i], c)
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-12)

def taubin(v, f, it):
    e = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    e = np.unique(np.sort(e, 1), axis=0)
    from scipy.sparse import coo_matrix
    n = len(v)
    a = coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr()
    d = np.asarray(a.sum(1)).ravel()[:, None] + 1e-9
    for _ in range(it):
        for k in (0.5, -0.52):
            v = v + k * (a @ v / d - v)
    return v

def eyes_of(g, cols, mob):
    """пары пятен глаз: [кубики (n×3), цвет, есть ли блик]"""
    e = (g == 4) if mob else np.isin(g, [i for i, c in enumerate(cols) if i and c in EYES])
    if not e.any():
        return [], e
    white = np.isin(g, [i for i, c in enumerate(cols) if i and lum(c) > 0.93])
    lb, n = nd.label(white, np.ones((3, 3, 3)))
    near = nd.binary_dilation(e, np.ones((3, 3, 3)))
    shine = np.zeros_like(e)
    for i in range(1, n + 1):
        w = lb == i
        if w.sum() <= 12 and (w & near).any():
            shine |= w
    u = e | shine
    lb, n = nd.label(u, np.ones((3, 3, 3)))
    cx = (g.shape[2] - 1) / 2 if mob else None
    cs = [np.argwhere(lb == i) for i in range(1, n + 1)]
    if cx is None:
        fill = np.argwhere(g > 0)
        cx = (fill[:, 2].min() + fill[:, 2].max()) / 2
    out, used = [], np.zeros_like(e)
    for i, a in enumerate(cs):
        m = a.mean(0)
        if len(a) > 150:
            continue
        twin = any(j != i and abs(b.mean(0)[0] - m[0]) < 1.3 and abs(b.mean(0)[1] - m[1]) < 2 and abs((b.mean(0)[2] - cx) + (m[2] - cx)) < 1.3 and abs(m[2] - cx) > 0.6 for j, b in enumerate(cs))
        if not twin:
            continue
        sh = shine[tuple(a.T)]
        lab = np.bincount(g[tuple(a[~sh].T)]).argmax() if (~sh).any() else 0
        out.append((a, int(lab), bool(sh.any())))
        used[tuple(a.T)] = True
    return out, used

def bridge(g):
    """тонкие лапы из кубиков бывают с дырками: соединить куски, между которыми до пяти кубиков"""
    g = g.copy()
    for _ in range(40):
        lb, n = nd.label(g > 0, np.ones((3, 3, 3)))
        if n < 2:
            break
        sz = np.bincount(lb.ravel())[1:]
        done = True
        for i in np.argsort(sz)[:-1]:
            a, b = np.argwhere(lb == i + 1), np.argwhere((lb > 0) & (lb != i + 1))
            d, k = cKDTree(b).query(a)
            j = d.argmin()
            if d[j] <= 5.5:
                p, q = a[j], b[k[j]]
                for t in np.linspace(0, 1, int(np.ceil(d[j])) * 2 + 1):
                    c = tuple(np.round(p + (q - p) * t).astype(int))
                    if g[c] == 0:
                        g[c] = g[tuple(p)]
                done = False
                break
        if done:
            break
    return g

def refine(v, f, field, fv, it=4, size=0.9):
    """мельче треугольники там, где проходит граница красок: рот, румянец и нос не теряются"""
    fl = field(fv).argmax(1) if len(fv) else np.zeros(0, int)
    for _ in range(it):
        e = np.sort(np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1)
        ue, inv = np.unique(e, axis=0, return_inverse=True)
        inv = inv.ravel()
        a, b = v[ue[:, 0]], v[ue[:, 1]]
        ln = np.linalg.norm(a - b, axis=1)
        s = np.stack([field(a * (1 - k) + b * k).argmax(1) for k in (0, 0.25, 0.5, 0.75, 1)], 1)
        mark = (s != s[:, :1]).any(1) & (ln > size * UP)
        w = np.array([[1, 1, 1], [4, 1, 1], [1, 4, 1], [1, 1, 4]]) / np.array([[3], [6], [6], [6]])
        cs = np.stack([field((v[f] * x[None, :, None]).sum(1)).argmax(1) for x in w], 1)
        tri = inv.reshape(3, -1).T
        t = (cs != s[tri[:, 0], :1]).any(1) & (ln[tri].max(1) > size * UP)
        t |= mark[tri].any(1)               # весь такой треугольник, а не одну сторону: иначе границы полосатые
        mark[tri[t].ravel()] = True
        far = fl != field(v).argmax(1)[cKDTree(v).query(fv)[1]] if len(fv) else np.zeros(0, bool)
        if len(fv) and far.any():
            q = np.unique(cKDTree(v[f].mean(1)).query(fv[far])[1])
            q = q[ln[tri[q]].max(1) > size * UP]
            mark[tri[q].ravel()] = True
        mark &= ln > size * UP
        if not mark.any():
            break
        ids = np.full(len(ue), -1); ids[mark] = len(v) + np.arange(mark.sum())
        m = (a[mark] + b[mark]) / 2
        v = np.vstack([v, m])
        out = []
        for (x, y, z), (p, q, r) in zip(f, ids[tri]):     # p: xy, q: yz, r: zx
            n = (p >= 0) + (q >= 0) + (r >= 0)
            if n == 0: out.append((x, y, z)); continue
            if n == 3: out += [(x, p, r), (p, y, q), (r, q, z), (p, q, r)]; continue
            if n == 1:
                while p < 0: x, y, z, p, q, r = y, z, x, q, r, p
                out += [(x, p, z), (p, y, z)]; continue
            while r >= 0: x, y, z, p, q, r = y, z, x, q, r, p
            out += [(p, y, q), (x, p, q), (x, q, z)]
        f = np.array(out)
    return v, f

def cut(v, n, f, t, fl, labs):
    """разрезать треугольники по границам красок"""
    lab = fl.argmax(1)
    V, N, T, L, F, ids = [], [], [], [], [], {}
    def add(p, q, a, l, key):
        k = (key, l)
        if k not in ids:
            ids[k] = len(V)
            V.append(p); N.append(q); T.append(a); L.append(l)
        return ids[k]
    def mid(i, j, a, b):
        if i > j:
            i, j, a, b = j, i, b, a
        x, y = fl[i, a] - fl[i, b], fl[j, a] - fl[j, b]
        k = np.clip(x / (x - y + 1e-12), 0.02, 0.98)
        return v[i] * (1 - k) + v[j] * k, n[i] * (1 - k) + n[j] * k, t[i] * (1 - k) + t[j] * k, (i, j)
    for tri in f:
        l = lab[tri]
        if l[0] == l[1] == l[2]:
            F.append([add(v[i], n[i], t[i], l[0], int(i)) for i in tri]); continue
        if l[0] != l[1] and l[1] != l[2] and l[0] != l[2]:
            # три краски сразу: делим от середины, чтобы края сошлись с соседями
            m = (v[tri].mean(0), n[tri].mean(0), t[tri].mean(), ("c",) + tuple(map(int, tri)))
            for o in range(3):
                i, j = tri[o], tri[(o + 1) % 3]
                a, b = lab[i], lab[j]
                p = mid(i, j, a, b)
                F.append([add(v[i], n[i], t[i], a, int(i)), add(*p[:3], a, p[3]), add(*m[:3], a, m[3])])
                F.append([add(*p[:3], b, p[3]), add(v[j], n[j], t[j], b, int(j)), add(*m[:3], b, m[3])])
            continue
        o = 0 if l[1] == l[2] else (1 if l[0] == l[2] else 2)
        i, j, k = tri[o], tri[(o + 1) % 3], tri[(o + 2) % 3]
        a, b = lab[i], lab[j]
        p, q = mid(i, j, a, b), mid(i, k, a, b)
        F.append([add(v[i], n[i], t[i], a, int(i)), add(*p[:3], a, p[3]), add(*q[:3], a, q[3])])
        pj, qk = add(*p[:3], b, p[3]), add(*q[:3], b, q[3])
        J, K = add(v[j], n[j], t[j], b, int(j)), add(v[k], n[k], t[k], b, int(k))
        F += [[pj, J, K], [pj, K, qk]]
    return np.array(V), np.array(N), np.array(T), np.array([labs[i] for i in L]), np.array(F)

def one(job):
    key, q, mob = job
    w, h = q["w"], q["h"]
    g = np.frombuffer(base64.b64decode(q["g"]), np.uint8).reshape(h, w, w)   # y z x
    if not (g > 0).any():
        return key, None, None, None, None, None
    eyes, used = eyes_of(g, q["c"], mob)
    g = np.pad(g, PAD); used = np.pad(used, PAD)
    g = bridge(g)
    base = g.copy()
    skin = (g > 0) & ~nd.binary_erosion(g > 0)
    fix = (g > 0) & (used | ~skin)      # под глазами и внутри — краска ближайшего кубика снаружи
    if fix.any() and (skin & ~used).any():
        ok = skin & ~used
        ix = nd.distance_transform_edt(~ok, return_distances=False, return_indices=True)
        base[fix] = g[tuple(i[fix] for i in ix)]
        if mob:
            base[used] = 1
    if mob and used.any():                    # глаза-коробки не торчат: останется гладкое место
        rest = (g > 0) & ~used
        ball = np.linalg.norm(np.indices((7, 7, 7)) - 3, axis=0) <= 3.1
        g = np.where(used & ~nd.binary_closing(rest, ball), 0, g)
    solid = (g > 0).astype(np.float32)
    big = lambda a, s: nd.gaussian_filter(np.repeat(np.repeat(np.repeat(a, UP, 0), UP, 1), UP, 2), s * UP)
    d = big(solid, 0.55)
    v, f, _, _ = marching_cubes(d, min(0.3, float(d.max()) * 0.55))
    cell = lambda p: (p + 0.5) / UP - PAD           # точка сетки → в кубиках (угол исходной сетки = 0)
    v = taubin(v, f, 30)
    f = f[:, ::-1]
    n = normals(v, f)
    if (n * (v - v.mean(0))).sum() < 0:
        n = -n; f = f[:, ::-1]
    e = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    for _ in range(7):                   # направления ровнее самой формы: граница тени без зазубрин
        a = n.copy(); np.add.at(a, e[:, 0], n[e[:, 1]]); np.add.at(a, e[:, 1], n[e[:, 0]])
        n = a / (np.linalg.norm(a, axis=1, keepdims=True) + 1e-9)
    occ = nd.map_coordinates(big(solid, 1.9), v.T, order=1)
    tone = np.clip(1.0 - np.clip(occ - 0.52, 0, 1) * 1.5, 0.35, 1)
    labs = [int(i) for i in np.unique(base) if i]
    fine_v, fine_n = v, n
    want = int(np.clip(len(f) * 0.07, 160, 1700))
    if len(f) > want * 1.3:
        v2, f2 = fs.simplify(v.astype(np.float32), f.astype(np.int32), target_count=want)
    else:
        v2, f2 = v, f
    v2 = np.asarray(v2, float)
    tree = cKDTree(fine_v)
    wt = np.ones(base.shape, np.float32)      # мелкое (рот, румянец) — чуть гуще, иначе размоется
    for l in labs:
        lb, k = nd.label(base * skin == l, np.ones((3, 3, 3)))
        sz = np.bincount(lb.ravel()); sz[0] = 999
        wt[sz[lb] <= 14] = 1.7 if mob else 2.2
    fields = [big((base == l) * wt, 0.6 if mob else 0.85) for l in labs]
    field = lambda p: np.stack([nd.map_coordinates(q, p.T, order=1) for q in fields], 1)
    if len(labs) > 1:
        v2, f2 = refine(v2, np.asarray(f2), field, fine_v[nd.map_coordinates(big(wt, 0.3), fine_v.T, order=1) > 1.2], size=0.5 if mob and h <= 24 else 0.8)
    near = tree.query(v2, k=4)[1]
    n2 = n[near].mean(1); n2 /= np.linalg.norm(n2, axis=1, keepdims=True) + 1e-9
    t2 = tone[near].mean(1)
    fl = field(v2)
    V, N, T, L, F = cut(v2, n2, f2, t2, fl, labs)
    # глаза
    P, PN, PT, PL, PF = [V], [N], [T], [L], [F]
    cnt = len(V)
    for cells, lab, sh in eyes:
        c = (cells + PAD + 0.5) * UP - 0.5
        m = c.mean(0)
        _, k = tree.query(m, k=24)
        nn = fine_n[k].mean(0); nn /= np.linalg.norm(nn)
        if abs(nn[1]) < 0.35:             # смотрит вбок (насекомые, тюлени): чуть вперёд не тянем
            pass
        nn[0] *= 0.35; nn /= np.linalg.norm(nn)
        up = np.array([1.0, 0, 0]); up -= nn * (up @ nn); up /= np.linalg.norm(up)
        rt = np.cross(up, nn)
        a, b = (c - m) @ rt, (c - m) @ up
        rx = max((a.max() - a.min() + UP) / 2, 0.8 * UP)
        ry = (b.max() - b.min() + UP) / 2
        ctr = m + rt * (a.max() + a.min()) / 2 + up * (b.max() + b.min()) / 2
        shut = not mob and ry < 0.6 * UP and rx > 0.95 * UP
        ry = 0.33 * UP if shut else max(ry, 0.95 * UP)
        rel = fine_v - ctr
        dep = rel @ nn
        face = (fine_n @ nn > 0.1) & (np.abs(rel @ rt) < rx * 2 + UP) & (np.abs(rel @ up) < ry * 2 + UP) & (np.abs(dep) < 4.5 * UP)
        if face.sum() < 8:
            continue
        ft = cKDTree(np.c_[rel[face] @ rt, rel[face] @ up])
        fd = dep[face]
        def spot(ox, oy, kx, ky, l, lift):
            nonlocal cnt
            seg, ring = 22, 3
            pts = [(ox, oy)] + [(ox + kx * r / ring * np.cos(s), oy + ky * r / ring * np.sin(s)) for r in range(1, ring + 1) for s in np.arange(seg) * 2 * np.pi / seg]
            pts = np.array(pts)
            dd, kk = ft.query(pts, k=6)
            z = (fd[kk] / (dd + 0.3)).sum(1) / (1 / (dd + 0.3)).sum(1)
            up_ = lift * UP * (1 + rx / (5 * UP)) + 0.05 * rx
            z = np.minimum(z, z[0] + 0.5 * UP + 0.45 * rx) + up_
            p = ctr + np.outer(pts[:, 0], rt) + np.outer(pts[:, 1], up) + np.outer(z, nn)
            fa = [[0, 1 + i, 1 + (i + 1) % seg] for i in range(seg)]
            for r in range(ring - 1):
                for i in range(seg):
                    x, y = 1 + r * seg + i, 1 + r * seg + (i + 1) % seg
                    fa += [[x, x + seg, y + seg], [x, y + seg, y]]
            fa = np.array(fa)
            q0 = np.cross(p[fa[:, 1]] - p[fa[:, 0]], p[fa[:, 2]] - p[fa[:, 0]]).sum(0)
            if q0 @ nn < 0:
                fa = fa[:, ::-1]
            P.append(p); PN.append(np.repeat(nn[None], len(p), 0) * 0.7 + 0.3 * fine_n[face][kk[:, 0]]); PT.append(np.ones(len(p)))
            PL.append(np.full(len(p), l)); PF.append(fa + cnt); cnt += len(p)
        dark = lum(q["c"][lab]) < 0.35
        if shut:
            spot(0, 0, rx, ry, DARK, 0.16)
            continue
        if dark:
            spot(0, 0, rx * 1.02, ry * 1.04, lab, 0.14)
        elif len(cells) < 6:             # крошечные светлые глаза просто светятся
            spot(0, 0, rx * 0.8, ry * 1.1, lab, 0.14)
            continue
        else:
            spot(0, 0, rx * 1.18, ry * 1.16, DARK, 0.12)
            spot(0, 0, rx * 0.95, ry * 0.95, lab, 0.17)
            spot(0, -ry * 0.05, rx * 0.42, ry * 0.5, DARK, 0.22)
        if ry > 0.9 * UP:
            s = np.sign(rt[2]) or 1.0
            spot(-s * rx * 0.3, ry * 0.4, rx * 0.34, ry * 0.3, WHITE, 0.27)
            spot(s * rx * 0.32, -ry * 0.42, rx * 0.16, ry * 0.13, WHITE, 0.27)
    V = cell(np.vstack(P))[:, [2, 0, 1]]
    N = np.vstack(PN)[:, [2, 0, 1]]
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    F = np.vstack(PF)
    F = F[:, ::-1]                         # Godot: лицевая сторона — по часовой
    return key, V.astype("<f4"), N.astype("<f4"), np.concatenate(PL).astype(np.uint8), (np.concatenate(PT) * 255).astype(np.uint8), F.astype("<i4")

if __name__ == "__main__":
    src = json.load(open("/tmp/t/mobs_in.json"))
    only = sys.argv[1:]
    jobs, tot = {}, {}
    for who, r in src.items():
        if only and who not in only:
            continue
        for k, q in r.items():
            jobs.setdefault(k, (k, q, who.startswith("m:")))
    head, raw = {}, b""
    size = {}
    with Pool(4) as p:
        for k, v, n, l, t, f in p.imap_unordered(one, jobs.values(), 2):
            if v is None:
                continue
            head[k] = [len(v), len(f), len(raw), "mob"]
            size[k] = len(f)
            raw += v.tobytes() + n.tobytes() + l.tobytes() + t.tobytes() + f.tobytes()
    json.dump(head, open("/tmp/t/mobs.json", "w")); open("/tmp/t/mobs.raw", "wb").write(raw)
    print(len(head), "частей,", len(raw) // 1024, "КБ; треугольников:", {w: sum(size.get(k, 0) for k in r) for w, r in src.items() if not only or w in only})
