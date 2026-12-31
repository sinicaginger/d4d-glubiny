# Набор для сборки героев: основа VRoid + свои вещи, волосы и роспись. Каждый герой — свой файл рядом (sledopyt.py …), запуск — build.sh.
# Ткань, что лежит по телу, — «оболочка»: грани тела, отодвинутые наружу, с той же развёрткой; край вырезает прозрачность картинки.
# Краска считается по месту на теле (x — вправо, y — вперёд, z — вверх, метры), поэтому на швах развёртки рисунок не рвётся.
import bpy, bmesh, sys, os, math, glob, shutil
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d, distance_transform_edt, map_coordinates
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import paint as P
from paint import rgb, mix, st, T, noise
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
AT = 2048
class S: pass
s = S()

# ───── основа ─────
def start(src, tex, out, head=1.10, keep=("Body",), eyes=1.0, smile=0.0, hair=False):
    s.src, s.tex, s.out = src, tex, out; s.tmp = os.path.join(os.path.dirname(out), "work"); os.makedirs(s.tmp, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True); g = os.path.join(s.tmp, "src.glb"); shutil.copy(src, g); bpy.ops.import_scene.gltf(filepath=g)
    s.arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]; s.body, s.face, s.hair = bpy.data.objects["Body"], bpy.data.objects["Face"], bpy.data.objects["Hair001"]
    bpy.data.objects.remove(bpy.data.objects["Icosphere"])
    s.J = {b.name.replace("J_Bip_", ""): b.head_local.copy() for b in s.arm.data.bones}
    kb = s.face.data.shape_keys.key_blocks
    def every(f):       # одна правка — всем формам лица
        for k in kb:
            for q in k.data: q.co = f(q.co)
        for v in s.face.data.vertices: v.co = f(v.co)
    if smile:
        dl = [(q.co - p.co) * smile for q, p in zip(kb[31].data, kb[0].data)]
        for k in kb:
            for q, e in zip(k.data, dl): q.co = q.co + e
        for v, e in zip(s.face.data.vertices, dl): v.co = v.co + e
    if eyes != 1.0:
        i = next(i for i, m in enumerate(s.face.data.materials) if "EyeIris" in m.name); vs = [s.face.data.vertices[v].co for p in s.face.data.polygons if p.material_index == i for v in p.vertices]
        vs = [v for v in vs if v.x > 0]; ec = Vector((sum(v.x for v in vs) / len(vs), 0, sum(v.z for v in vs) / len(vs)))
        def f(c):
            sg = 1 if c.x > 0 else -1; dx, dz = c.x * sg - ec.x, c.z - ec.z
            if c.y < 0.02: return c
            k = (eyes - 1) * math.exp(-((dx / 0.030) ** 2 + (dz / 0.026) ** 2) ** 1.6); return Vector((c.x + sg * dx * k * 0.75, c.y, c.z + dz * k))
        every(f)
    hj = s.J["C_Head"].copy(); s.grow = lambda v, k=1.0: hj + (v - hj) * (1 + (head - 1) * k); every(lambda c: s.grow(c))
    for v in s.hair.data.vertices: v.co = s.grow(v.co)
    gh = {i.index for i in s.body.vertex_groups if i.name == "J_Bip_C_Head"}
    for v in s.body.data.vertices:
        k = sum(q.weight for q in v.groups if q.group in gh)
        if k > 0: v.co = s.grow(v.co, k)
    edit()
    def kids(b):
        for c in b.children: yield c; yield from kids(c)
    for b in kids(s.arm.data.edit_bones["J_Bip_C_Head"]): h, t = s.grow(b.head.copy()), s.grow(b.tail.copy()); b.use_connect = False; b.head = h; b.tail = t
    done()
    if not hair:
        bpy.data.objects.remove(s.hair); s.hair = None; edit()
        for b in list(kids(s.arm.data.edit_bones["J_Bip_C_Head"])):
            if "Hair" in b.name: s.arm.data.edit_bones.remove(b)
        done()
    bm = bmesh.new(); bm.from_mesh(s.body.data); bad = {i for i, m in enumerate(s.body.data.materials) if not any("_" + k + "_" in m.name for k in keep)}
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in bad], context='FACES'); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bm.to_mesh(s.body.data); bm.free()
    s.skin = next(i for i, m in enumerate(s.body.data.materials) if "Body" in m.name)
    s.V, s.F, s.UV, s.WG, s.FT, s.tiles, s.shells, s.springs, s.pics, s.strs = [], [], [], [], [], {}, [], [], {}, []
    s.all = bvh(); s.leg = {-1: bvh(-1, {s.skin}), 1: bvh(1, {s.skin})}; _weights()
    ys = [v.co for v in s.body.data.vertices]; s.hc = s.grow(hj + Vector((0, -0.012, 0.085)))        # середина черепа
def edit(): bpy.context.view_layer.objects.active = s.arm; bpy.ops.object.mode_set(mode='EDIT')
def done(): bpy.ops.object.mode_set(mode='OBJECT')
def bvh(side=0, mats=None):
    b = s.body.data; vs = [v.co.copy() for v in b.vertices]
    return BVHTree.FromPolygons(vs, [tuple(p.vertices) for p in b.polygons if (mats is None or p.material_index in mats) and (not side or b.vertices[p.vertices[0]].co.x * side > 0)])
def ray(t, o, d, far=0.45):
    h = t.ray_cast(o + d * far, -d, far); return far - h[3] if h[0] is not None else None
def _weights():
    b = s.body; s.kd = KDTree(len(b.data.vertices)); s.wt = {}; gn = {q.index: q.name for q in b.vertex_groups}
    for v in b.data.vertices: s.kd.insert(v.co, v.index); s.wt[v.index] = {gn[q.group]: q.weight for q in v.groups if q.weight > 0.01 and "_Sec_" not in gn[q.group]}
    s.kd.balance()
def soft(co, n=6, only=""):
    o = {}
    for c, i, d in s.kd.find_n(co, n * (4 if only else 1)):
        if only and not any(only in k for k in s.wt[i]): continue
        for k, w in s.wt[i].items(): o[k] = o.get(k, 0) + w / (d + 0.004)
    q = sum(o.values()); return {k: w / q for k, w in o.items() if w / q > 0.02}
def one(b): return lambda co: {"J_Bip_" + b: 1.0}
def chain(name, pts, parent, stiff=0.5, grav=0.1, drag=0.4, rad=0.02):
    # качающиеся косточки по точкам; возвращает веса(доля пути 0..1)
    edit(); eb = s.arm.data.edit_bones; par = eb["J_Bip_" + parent]; nm = []
    for i in range(len(pts) - 1):
        b = eb.new(f"{name}{i + 1}"); b.head = pts[i]; b.tail = pts[i + 1]; b.parent = par; par = b; nm.append(b.name)
    b = eb.new(f"{name}_end"); b.head = pts[-1]; b.tail = pts[-1] + (pts[-1] - pts[-2]) * 0.2; b.parent = par; done()
    s.springs.append(dict(name=name, root=nm[0], stiff=stiff, grav=grav, drag=drag, rad=rad)); n = len(nm)
    def w(t):
        k = max(0.0, min(0.9999, t)) * n; i = int(k); f = k - i; pr = nm[i - 1] if i else "J_Bip_" + parent
        return {nm[i]: 0.5 + 0.5 * f, pr: 0.5 - 0.5 * f} if f < 0.98 else {nm[i]: 1.0}
    return w

# ───── сетки вещей ─────
def tile(name, w, h, fn):
    if name not in s.tiles: s.tiles[name] = [w, h, fn]
    return name
def grid(pts, t, wfn, closed=False, flip=False, uvs=None):
    nv, nu = len(pts), len(pts[0]); base = len(s.V); A = np.array([[tuple(p) for p in r] for r in pts])
    lv = np.r_[0, np.cumsum(np.linalg.norm(np.diff(A, axis=0), axis=2).mean(1))]; lv /= max(lv[-1], 1e-9)
    for r in pts:
        for p in r: s.V.append(Vector(p)); s.WG.append(wfn(Vector(p)))
    m = nu if closed else nu - 1
    for i in range(nv - 1):
        for j in range(m):
            q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]; ids = [base + a * nu + (b % nu) for a, b in q]; uv = [(b / m, lv[a]) for a, b in q]
            if uvs: uv = [uvs(a / (nv - 1), b / m) for a, b in q]
            if flip: ids.reverse(); uv.reverse()
            s.F.append(ids); s.UV.append(uv); s.FT.append(t); s.__dict__.setdefault("FG", []).append(s.__dict__.get("group", "Outfit"))
def smooth_ring(r, n=2):
    r = np.array(r)
    for _ in range(n): r = (np.roll(r, 1) + r * 2 + np.roll(r, -1)) / 4
    return r
def lathe(t, tree, a, b, prof, wfn=soft, n=40, extra=None, smooth=3, up=None, far=0.45, flip=False, mid=False):
    ax = (b - a); L = ax.length; ax.normalize(); ref = up or Y; e1 = (ref - ax * ref.dot(ax)).normalized(); e2 = ax.cross(e1); keys = sorted({round(p[0], 4) for p in prof}); R = {}; C = {}
    for k in keys:
        o = a + ax * L * min(max(k, -0.2), 1.2); rr = []
        for _ in range(3 if mid else 0):
            for e in (e1, e2):
                f, g_ = ray(tree, o, e, far), ray(tree, o, -e, far)
                if f and g_: o = o + e * ((f - g_) / 2)
        C[k] = o
        for j in range(n): th = 2 * math.pi * j / n; rr.append(ray(tree, o, e1 * math.cos(th) + e2 * math.sin(th), far))
        ok = [x for x in rr if x is not None]; md = float(np.median(ok)) if ok else 0.05; rr = [md if x is None else min(x, md * 1.7) for x in rr]; R[k] = smooth_ring(np.maximum(rr, smooth_ring(rr, 6) * 0.97), smooth)
    if len(keys) > 3:
        M = np.array([R[k] for k in keys]); Q = M.copy(); Q[1:-1] = (M[:-2] + M[1:-1] * 2 + M[2:]) / 4
        for i, k in enumerate(keys): R[k] = np.maximum(Q[i], M[i])
    pts = []
    for k, off in prof:
        o = C[round(k, 4)] if mid else a + ax * L * k; row = []
        for j in range(n): th = 2 * math.pi * j / n; row.append(o + (e1 * math.cos(th) + e2 * math.sin(th)) * (R[round(k, 4)][j] + off + (extra(k, th) if extra else 0)))
        pts.append(row)
    grid(pts, t, wfn, closed=True, flip=flip)
def band(w, th, r=0.0015, lo=-0.003): e = min(r / w, 0.2); return [(0, lo), (0, th * 0.6), (e, th), (0.5, th * 1.12), (1 - e, th), (1, th * 0.6), (1, lo)]
def hoop(t, tree, z, w, th, wfn=soft, tilt=0.0, n=60, yy=0.012, flip=True):     # ремень вокруг тела, tilt — наклон вбок
    base = [(2 * math.pi * j / n, z + tilt * math.sin(2 * math.pi * j / n)) for j in range(n)]; rows = []
    for k, o in band(w, th):
        rr = [ray(tree, Vector((0, yy, zc + (k - 0.5) * w * 0.6)), Vector((math.sin(a), math.cos(a), 0))) or 0.12 for a, zc in base]; rr = smooth_ring(np.maximum(rr, smooth_ring(rr, 5) * 0.985), 3)
        rows.append([Vector((math.sin(a) * (r + o), yy + math.cos(a) * (r + o), zc - (0.5 - k) * w)) for (a, zc), r in zip(base, rr)])
    grid(rows, t, wfn, closed=True, flip=flip)
def box(t, c, x, y, z, sx, sy, sz, wfn, bev=0.18, puff=0.0, n=10, taper=0.0):
    pts = []; p = 0.28 + bev; f = lambda q: math.copysign(abs(q) ** p, q)
    for i in range(n + 1):
        ph = math.pi * i / n; row = []
        for j in range(4 * n):
            th = 2 * math.pi * j / (4 * n); sz_ = f(math.cos(ph)); q = abs(math.sin(ph)) ** p; k = 1 - taper * (0.5 - sz_ * 0.5)
            row.append(c + x * (f(math.sin(th)) * q * sx / 2 * k) + y * (f(math.cos(th)) * q * sy / 2) - z * (-sz_ * sz / 2) + y * (puff * q * max(0, math.cos(th))))
        pts.append(row)
    grid(pts, t, wfn, closed=True)
def tube(t, path, r, wfn, n=8, up=Z, flat=1.0, uvs=None):
    pts = []
    for i, p in enumerate(path):
        d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized(); e1 = up.cross(d); e1 = e1.normalized() if e1.length > 0.1 else Vector((1, 0, 0)); e2 = d.cross(e1); rr = r[i] if isinstance(r, (list, tuple)) else r
        pts.append([p + e1 * (math.cos(2 * math.pi * j / n) * rr) + e2 * (math.sin(2 * math.pi * j / n) * rr * flat) for j in range(n)])
    grid(pts, t, wfn, closed=True, uvs=uvs)
def ring(t, c, x, z, w, h, r, wfn, k=4):
    f = lambda q: math.copysign(abs(q) ** (2 / k), q); tube(t, [c + x * (f(math.cos(2 * math.pi * i / 24)) * w / 2) + z * (f(math.sin(2 * math.pi * i / 24)) * h / 2) for i in range(25)], r, wfn, n=8, up=x.cross(z))
def ball(t, c, r, wfn, n=6, sq=(1, 1, 1)):
    grid([[c + Vector((math.sin(math.pi * i / n) * math.cos(2 * math.pi * j / 10) * sq[0], math.sin(math.pi * i / n) * math.sin(2 * math.pi * j / 10) * sq[1], math.cos(math.pi * i / n) * sq[2])) * r for j in range(10)] for i in range(n + 1)], t, wfn, closed=True)
def disc(t, c, x, z, prof, wfn, n=18):      # круглая накладка: prof [(радиус, высота)…]
    y = x.cross(z); grid([[c + x * (math.cos(2 * math.pi * j / n) * r) + z * (math.sin(2 * math.pi * j / n) * r) + y * h for j in range(n)] for r, h in prof], t, wfn, closed=True)
def at(z, a, off=0.0, tree=None, yy=0.012):     # точка на теле: высота, угол (0 — спереди), отступ → точка, наружу, вбок
    d = Vector((math.sin(a), math.cos(a), 0)); c = Vector((0, yy, z)); r = ray(tree or s.all, c, d); return c + d * ((r or 0.1) + off), d, Vector((d.y, -d.x, 0))
def buckle(p, d, tx, w, h, wfn, r=0.0032, up=Z): ring("gold", p, tx, up, w, h, r, wfn, 5); tube("gold", [p - tx * w * 0.42 + d * .001, p + d * .004, p + tx * w * 0.42 + d * .001], r * 0.62, wfn)
def pouch(z, th, w, h, dep, wfn, tree=None, tl="pouch", fl="flap", off=0.0, loops=True):
    q, d, tx = at(z, th, dep * 0.42 + off, tree); c = q - Z * (h * 0.42); box(tl, c, tx, d, Z, w, dep, h, wfn, 0.12, 0.006, taper=-0.06); pts = []
    for i in range(9):
        v = i / 8; row = []
        for j in range(13):
            u = j / 12 * 2 - 1; ed = 0.60 - 0.16 * abs(u) ** 2.5; y = -dep * 0.46 + (dep * 1.02 + 0.007) * min(v * 2.2, 1.0) ** 0.7; zz = h * 0.5 + 0.004 - max(0.0, v - 0.30) / 0.7 * h * ed - 0.004 * u * u
            row.append(c + tx * (u * (w / 2 + 0.003)) + d * (y + 0.006 * (1 - u * u) * min(1, v * 2)) + Z * zz)
        pts.append(row)
    grid(pts, fl, wfn, flip=True); box("gold", c + d * (dep * 0.56 + 0.008) - Z * (h * 0.06), tx, d, Z, 0.013, 0.006, 0.016, wfn, 0.3, n=6)
    return c, d, tx
def sheet(t, rows, wfn, thick=0.0022, flip=False):     # двусторонняя ткань: rows[i][j] сверху вниз; лицо и изнанка — та же картинка
    A = np.array([[tuple(p) for p in r] for r in rows]); du = np.gradient(A, axis=1); dv = np.gradient(A, axis=0); n = np.cross(dv, du); n /= np.linalg.norm(n, axis=2, keepdims=True) + 1e-9
    if flip: n = -n
    a, b = A + n * thick / 2, A - n * thick / 2; ro = [[Vector(p) for p in np.concatenate([x, y[::-1]])] for x, y in zip(a, b)]; m = A.shape[1]
    U = np.linspace(0, 1, m); u2 = np.concatenate([U, U[::-1], [0]]); grid(ro, t, wfn, closed=True, uvs=lambda v, u: (u2[int(round(u * 2 * m))], 1 - v), flip=not flip)
def spline(pts, n):
    P_ = np.array([tuple(p) for p in pts]); k = len(P_); t = np.linspace(0, k - 1, n); Q = np.vstack([2 * P_[0] - P_[1], P_, 2 * P_[-1] - P_[-2]]); o = []
    for x in t:
        i = min(int(x), k - 2); f = x - i; a, b, c, d = Q[i], Q[i + 1], Q[i + 2], Q[i + 3]; o.append(Vector(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3)))
    return o

# ───── волосы: крупные лепные пряди ─────
def skull(d, off=0.0):       # точка на черепе по направлению
    return s.hc + d * (skull_r(d) + off)
def skull_r(d):
    if not hasattr(s, "sk_"):
        s.sk_ = {}; vs = [v.co.copy() for v in s.body.data.vertices] ; n0 = len(vs); pol = [tuple(p.vertices) for p in s.body.data.polygons if min(vs[i].z for i in p.vertices) > s.J["C_Head"].z - 0.03]
        i = next(i for i, m in enumerate(s.face.data.materials) if "Face_00_SKIN" in m.name); vs += [v.co.copy() for v in s.face.data.vertices]; pol += [tuple(q + n0 for q in p.vertices) for p in s.face.data.polygons if p.material_index == i]; s.skt = BVHTree.FromPolygons(vs, pol)
    k = tuple(round(x, 2) for x in d)
    if k not in s.sk_: r = [ray(s.skt, s.hc, (d + e * 0.12).normalized(), 0.3) or 0.1 for e in (Vector((0, 0, 0)), X, -X, Y, -Y, Z, -Z)]; s.sk_[k] = min(sum(r) / 7, 0.135)
    return s.sk_[k]
def sph(az, el): az, el = math.radians(az), math.radians(el); return Vector((math.sin(az) * math.cos(el), math.cos(az) * math.cos(el), math.sin(el)))     # 0 — вперёд, 90 — вправо от зрителя-героя (+x), el вверх
def lock(path, w, thick=0.35, up=None, wfn=None, curve=0.25, var=0, tip=1.0, root=0.22, n=18, m=9, kind="hair", taper=1.5, keel=0.3, vr=None):
    # прядь: широкая лепёшка с выпуклой спинкой и острым концом. up(p) — куда «наружу»
    pts = spline(path, n) if len(path) < n else path; n = len(pts); rows = []; ln = [0.0]
    for i in range(1, n): ln.append(ln[-1] + (pts[i] - pts[i - 1]).length)
    for i, p in enumerate(pts):
        t = ln[i] / ln[-1]; d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized(); o = (up(p) if up else (p - s.hc)).normalized(); o = (o - d * o.dot(d)).normalized(); e = d.cross(o)
        a = root + (1 - root) * st(0, 0.28, t) if t < 0.28 else (1 - ((t - 0.28) / 0.72) ** taper * tip); a = max(a, 0.015); hw = w / 2 * a; row = []
        for j in range(m): u = j / (m - 1) * 2 - 1; row.append(p + e * (u * hw) + o * (hw * thick * 2 * (1 - abs(u) ** 1.8) * (1 + keel * math.exp(-(u / 0.25) ** 2)) - curve * hw * u * u))
        for j in range(m - 2, 0, -2): u = j / (m - 1) * 2 - 1; row.append(p + e * (u * hw * 0.96) - o * (hw * thick * 0.7 * (1 - u * u) + curve * hw * u * u))
        rows.append(row)
    M = m + len(range(m - 2, 0, -2)); us = [j / (m - 1) for j in range(m)] + [j / (m - 1) for j in range(m - 2, 0, -2)] + [0.0]; v0 = (var % 4) / 4
    wf = wfn or (lambda co, t: {"J_Bip_C_Head": 1.0}); base = len(s.HV) if hasattr(s, "HV") else 0
    if not hasattr(s, "HV"): s.HV, s.HF, s.HU, s.HW = [], [], [], []
    for i, r in enumerate(rows):
        for p in r: s.HV.append(p); s.HW.append(wf(p, ln[i] / ln[-1]))
    for i in range(n - 1):
        for j in range(M): ids = [base + i * M + j, base + i * M + (j + 1) % M, base + (i + 1) * M + (j + 1) % M, base + (i + 1) * M + j]; s.HF.append(ids[::-1]); s.HU.append([(v0 + 0.004 + (b * 0.242), (1 - ln[a] / ln[-1] * 0.996 - 0.002) if not vr else vr[0] + (vr[1] - vr[0]) * ln[a] / ln[-1]) for a, b in ((i, us[j]), (i, us[j + 1]), (i + 1, us[j + 1]), (i + 1, us[j]))][::-1])
    return pts
def drape(az0, el0, az1, el1, L, off0=0.006, off1=0.016, n=16, out=0.35, gravity=1.0, bend=(0, 0, 0), sway=0.0):
    # путь пряди: по черепу от (az0,el0) к (az1,el1), дальше свободно вниз ещё L метров
    a, b = sph(az0, el0), sph(az1, el1); pts = []; m = 9
    ang = a.angle(b) if a.angle(b) > 1e-3 else 1e-3
    for i in range(m): k = i / (m - 1); d = (a * math.sin((1 - k) * ang) + b * math.sin(k * ang)) / math.sin(ang); d.normalize(); pts.append(skull(d, off0 + (off1 - off0) * k + 0.010 * math.sin(k * math.pi)))
    if L > 0:
        v = (pts[-1] - pts[-2]).normalized(); p = pts[-1]; o = Vector((b.x, b.y, 0)); o = o.normalized() if o.length > 0.01 else Y; q = max(int(L / 0.018), 3); bd = Vector(bend); side = Vector((o.y, -o.x, 0))
        for i in range(q): k = (i + 1) / q; v = (v + (Vector((0, 0, -1)) * 0.45 * gravity + o * out * (0.12 - 0.25 * k) + bd * k * 0.5 + side * sway * math.cos(k * 6.0) * 0.4)).normalized(); p = p + v * (L / q); pts.append(p.copy())
    return pts
def scalp(el_front=20, el_back=-42, off=0.0045, n=40, line=None):      # подложка под прядями; line(az) — нижний край, градусы
    rows = []; m = 16
    for i in range(m + 1):
        row = []
        for j in range(n):
            az = 360 * j / n; c = (1 + math.cos(math.radians(az))) / 2; e1 = line(az) if line else el_back + (el_front - el_back) * c ** 0.8; el = 90 - (90 - e1) * i / m; row.append(skull(sph(az, min(el, 89.5)), off * (1 if i < m else 0.1)))
        rows.append(row)
    if not hasattr(s, "HV"): s.HV, s.HF, s.HU, s.HW = [], [], [], []
    base = len(s.HV)
    for r in rows:
        for p in r: s.HV.append(p); s.HW.append({"J_Bip_C_Head": 1.0})
    for i in range(m):
        for j in range(n): q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]; s.HF.append([base + a * n + b % n for a, b in q]); s.HU.append([(0.30 + 0.15 * abs((b / n * 8) % 2 - 1), 0.96 - 0.55 * a / m) for a, b in q])
def hair_pic(cols, line=0.75, ring_=(0.70, 0.05), seed=3):       # cols: корни, тень, основа, светлая, кончик, блик
    h, w = 1024, 1024; R = np.random.RandomState(seed); y = (np.arange(h) / h)[:, None].repeat(w, 1); xx = (np.arange(w) / w)[None].repeat(h, 0); u = (xx * 4) % 1; t = y      # y=0 — верх картинки: v=1, корень
    root, dark, base, light, tipc, shine = cols; g = mix(mix(root, base, st(0.0, .28, t)), base, st(.2, .5, t)); g = mix(g, light, st(.45, .85, t) * .55); g = mix(g, tipc, st(.78, 1, t) * .85)
    c = np.abs(u * 2 - 1); g = mix(g, dark, st(.55, 1.0, c) * .60)
    def streak(sx, sy): f = gaussian_filter1d(gaussian_filter1d(R.rand(h, w), sx, axis=1, mode='wrap'), sy, axis=0, mode='wrap'); f -= f.mean(); return f / f.std()
    a, b, d = streak(1.4, 120), streak(7, 170), streak(3.0, 90); wob = streak(20, 60) * 0.010
    g = g * (1 + .035 * a + .08 * b)[..., None]; g = mix(g, dark, np.clip(b - .55, 0, 1) * .75); ln = np.zeros((h, w))      # прорисованные волоски сходятся к кончику
    for q in range(4):
        for k in range(9): x0 = .10 + .80 * (k + R.rand() * .7) / 9; x = .5 + (x0 - .5) * (1 - .55 * st(.3, 1, t[:, 0])) + .012 * np.sin(t[:, 0] * (5 + 4 * R.rand()) + R.rand() * 6); a0, a1 = R.rand() * .3, .55 + R.rand() * .45; wd = .010 + .012 * R.rand(); e = np.abs(u - x[:, None]) * (np.floor(xx * 4) == q) + 9 * (np.floor(xx * 4) != q); ln = np.maximum(ln, (1 - st(wd * .4, wd, e)) * st(a0, a0 + .12, t) * (1 - st(a1 - .15, a1, t)) * (.5 + .5 * R.rand()))
    g = mix(g, dark * .82, ln * line); g = mix(g, light, np.clip(np.roll(ln, 9, axis=1) - ln, 0, 1) * line * .55)
    sh = np.exp(-(((1 - t) - ring_[0] - wob + .035 * (1 - c) - .035) / ring_[1]) ** 4) * st(1.0, .35, c); g = mix(g, shine, np.clip(sh * (.40 + .30 * d), 0, .70)); return np.clip(g, 0, 1)
def wisp(root, tip, bend, w, **k): m = (root + tip) / 2 + Vector(bend); return lock([root, m, tip], w, **k)

# ───── краска по месту на теле ─────
def raster(ob, mats, size):
    m = ob.data; uv = m.uv_layers[0].data; out = np.full((size, size, 3), np.nan); m.calc_loop_triangles()
    for t in m.loop_triangles:
        if t.material_index not in mats: continue
        q = np.array([uv[l].uv for l in t.loops]) * size; q[:, 1] = size - q[:, 1]; w = np.array([m.vertices[v].co for v in t.vertices]); x0, y0 = np.maximum(np.floor(q.min(0)).astype(int) - 1, 0); x1, y1 = np.minimum(np.ceil(q.max(0)).astype(int) + 1, size)
        if x1 <= x0 or y1 <= y0: continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5); M = np.array([q[0] - q[2], q[1] - q[2]]).T
        if abs(np.linalg.det(M)) < 1e-9: continue
        a, b = np.tensordot(np.linalg.inv(M), np.stack([gx - q[2, 0], gy - q[2, 1]]), 1); c = 1 - a - b; ok = (a > -.001) & (b > -.001) & (c > -.001); out[y0:y1, x0:x1][ok] = (a[..., None] * w[0] + b[..., None] * w[1] + c[..., None] * w[2])[ok]
    bad = np.isnan(out[..., 0]); d, ix = distance_transform_edt(bad, return_indices=True); return out[ix[0], ix[1]], d < 14
_G = [gaussian_filter(np.random.RandomState(k).rand(40, 40, 40), .9, mode='wrap') for k in range(6)]; _G = [(g - g.mean()) / g.std() for g in _G]
class B:        # картинка тела или оболочки
    def __init__(b, size=2048, alpha=False, mats=None):
        pos, b.on = raster(s.body, mats or {s.skin}, size); b.x, b.y, b.z = pos[..., 0], pos[..., 1], pos[..., 2]; b.size = size; b.c = np.zeros((size, size, 3)) + .5; b.a = np.zeros((size, size)) if alpha else np.ones((size, size)); b.m = np.zeros((size, size, 3)); b.ax = np.abs(b.x)
        J = s.J; b.ang = np.arctan2(b.x, b.y - .012); ua, wr, el = J["R_UpperArm"].x, J["R_Hand"].x, J["R_LowerArm"].x; b.arm = (b.ax > ua + .035) & (b.z > J["R_UpperArm"].z - .09); b.t = (b.ax - ua) / (wr - ua); b.aa = np.arctan2(b.y - (J["R_UpperArm"].y + (J["R_Hand"].y - J["R_UpperArm"].y) * np.clip(b.t, 0, 1)), b.z - J["R_UpperArm"].z)
        b.legz = b.z; b.lc = np.where(b.x > 0, 1, -1); hk = np.clip((b.z - J["R_LowerLeg"].z) / (J["R_UpperLeg"].z - J["R_LowerLeg"].z), 0, 1); lx = J["R_LowerLeg"].x + (J["R_UpperLeg"].x - J["R_LowerLeg"].x) * hk; b.la = np.arctan2((b.ax - lx), b.y); b.hand = b.ax > wr + .004
    def n(b, sx, sy, sz, k=0): q = np.stack([b.x / sx, b.y / sy, b.z / sz]) + 7.3 * k; return map_coordinates(_G[k % 6], q * 1.0, order=1, mode='grid-wrap')
    def over(b, col, k): b.c = mix(b.c, col, np.clip(np.broadcast_to(k, b.a.shape), 0, 1))
    def show(b, k): b.a = np.maximum(b.a, k)
    def gloss(b, k, g=.5, m=0.0): b.m[..., 1] = np.where(k > .5, g, b.m[..., 1]); b.m[..., 2] = np.where(k > .5, m, b.m[..., 2])
    def cloth(b, k, dark, mid, light, fold=1.0, along="z", weave=True):     # ткань со складками
        r = (.030, .030, .11) if along == "z" else ((.10, .028, .028) if along == "x" else (.05, .05, .035)); f = b.n(*r, 1) + .6 * b.n(r[0] * .45, r[1] * .45, r[2] * .5, 2); g = b.n(.004, .004, .02, 3) if along == "z" else b.n(.02, .004, .004, 3)
        f = f * fold * .8; c = mix(mix(dark, mid, st(-1.5, .1, f)), light, st(.35, 1.7, f) * .75); cr = np.exp(-(np.abs(f + .35) / .07) ** 2) * fold; c = mix(c, dark * .85, cr * .28); c = c * (1 + .025 * g)[..., None]
        if weave: c = c * (1 + .022 * np.sin(b.z * 2600) * np.sin((b.ax + b.y) * 2600))[..., None]
        b.over(c, k)
    def leather(b, k, col, gl=.4): f = b.n(.03, .03, .03, 2); g = b.n(.006, .006, .006, 3); c = col * (1 + .11 * f + .06 * g)[..., None]; c = mix(c, col * 1.45, np.clip(f - .8, 0, 1) * .35); c = mix(c, col * .55, np.clip(-g - 1.1, 0, 1) * .5); b.over(c, k); b.gloss(k, gl)
    def line(b, d, w, col, k=1.0): b.over(col, (1 - st(w * .5, w * .5 + .0006, np.abs(d))) * k)
    def seam(b, d, k=1.0): b.line(d, .0009, b.c * .42, k); b.line(d - .0013, .0008, np.minimum(b.c * 1.3 + .03, 1), k * .6)
    def stitch(b, d, along, col, k=1.0, ln=.0052): b.over(b.c * .55, (1 - st(.0007, .0014, np.abs(d))) * .5 * k); b.over(col, (1 - st(.0005, .0009, np.abs(d))) * st(.0012, .0018, along % ln) * k)
    def trim(b, d, w, k=1.0, col=P.GOLD, rope=None):        # кант: золотой шнур шириной w
        q = (1 - st(w * .5, w * .5 + .0005, np.abs(d))) * k; h = 1 - (np.abs(d) / (w * .5)).clip(0, 1) ** 2; c = col * (.62 + .55 * h)[..., None]; c = c * (1 + .22 * np.sin((rope if rope is not None else b.x + b.z) * 1500))[..., None]; b.over(b.c * .45, (1 - st(w * .5, w * .5 + .0022, np.abs(d))) * k); b.over(np.clip(c, 0, 1), q); b.gloss(q, .6, .8)
    def dot(b, x, y, r, front=1, col=P.GOLD): d = np.hypot(b.x - x, b.z - y); k = (b.y * front > 0.02); b.over(b.c * .4, (1 - st(r, r + .0018, d)) * k); q = (1 - st(r - .0004, r, d)) * k; hl = np.exp(-np.hypot(b.x - x + r * .3, b.z - y - r * .35) ** 2 / (r * .4) ** 2); b.over(np.clip(col * .8 + hl[..., None] * .5, 0, 1), q); b.gloss(q, .7, .9)
def skin_base(b, src, tone=(1.0, 1.0, 1.0), col=None, nails=True):     # чистая кожа: своя краска, пальцы — с картинки основы
    c = P.load(P.find(s.tex, src)); 
    if c.shape[0] != b.size: c = np.asarray(Image.fromarray((c * 255).astype(np.uint8)).resize((b.size, b.size), Image.LANCZOS)).astype(float) / 255
    f = b.n(.05, .05, .09, 1); base = col * (1 + .010 * f)[..., None]; base = mix(base, col * np.array([1.0, .84, .79]), np.clip(f * .22, 0, .3)); knee = np.exp(-((b.z - s.J["R_LowerLeg"].z - .01) / .035) ** 2) * (b.y > 0) * (b.ax < .2); elb = np.exp(-((b.ax - s.J["R_LowerArm"].x) / .03) ** 2) * (b.y < -.0) * b.arm
    base = mix(base, col * np.array([1.0, .80, .75]), np.clip(knee + elb, 0, 1) * .5); b.c = base; L = P.lum(c); h = b.hand & (c[..., 0] > .5) & (c[..., 0] - c[..., 2] > .06) & (c[..., 3] > .9)
    if h.any(): md = np.median(c[h][:, :3], axis=0); b.c = np.where(h[..., None], np.clip(c[..., :3] / md * col, 0, 1), b.c)
def shell(name, sel, off, pic, warp=None, relax=0):       # оболочка: sel(co) — где лежит, off(co) — отступ, м
    s.shells.append((name, sel, off, pic, warp, relax))

# ───── сборка ─────
def finish(face_fn, hair_pics, ao=None, back=None):
    sc = bpy.context.scene; me = bpy.data.meshes
    # плитки
    PPM = 1750.0; PAD = 6; q0 = 5; order = sorted(s.tiles, key=lambda n: -s.tiles[n][1]); used = set(s.FT); order = [o for o in order if o in used]
    while True:
        x = y = PAD; rowh = 0; place = {}; ok = True
        for n in order:
            w, h = int(s.tiles[n][0] * PPM), int(s.tiles[n][1] * PPM)
            if x + w + PAD > AT: x = PAD; y += rowh + PAD * 2; rowh = 0
            if y + h + PAD > AT or w + PAD * 2 > AT: ok = False; break
            place[n] = (x, y, w, h); x += w + PAD * 2; rowh = max(rowh, h)
        if ok: break
        PPM *= 0.97
    print("ATLAS ppm", round(PPM), "used", y + rowh); col = np.zeros((AT, AT, 3)) + .3; msk = np.zeros((AT, AT, 3)); q = PAD - 1
    for n in order:
        x, y, w, h = place[n]; r_ = s.tiles[n][2](w, h, PPM); c, m = r_.out() if isinstance(r_, T) else r_; col[y - q:y + h + q, x - q:x + w + q] = np.pad(c, ((q, q), (q, q), (0, 0)), mode="edge"); msk[y - q:y + h + q, x - q:x + w + q, 1:] = np.pad(m, ((q, q), (q, q), (0, 0)), mode="edge")
    def make(name, V, F, UV, WG):
        m = me.new(name); m.from_pydata([tuple(v) for v in V], [], F); ul = m.uv_layers.new(name="UVMap"); ul.data.foreach_set("uv", np.array([c for f in UV for c in f], dtype=np.float32).ravel()); m.polygons.foreach_set("use_smooth", [True] * len(m.polygons)); o = bpy.data.objects.new(name, m); sc.collection.objects.link(o); o.parent = s.arm
        for i, w in enumerate(WG):
            for k, v in w.items(): (o.vertex_groups.get(k) or o.vertex_groups.new(name=k)).add([i], v, 'REPLACE')
        o.modifiers.new("Armature", 'ARMATURE').object = s.arm; mt = bpy.data.materials.new(name); mt.use_nodes = True; m.materials.append(mt); return o
    U2 = []
    for uv, t in zip(s.UV, s.FT): x, y, w, h = place[t]; U2.append([((x + .5 + u * (w - 1)) / AT, 1 - (y + .5 + (1 - v) * (h - 1)) / AT) for u, v in uv])
    obs = {}; of = make("Outfit_CLOTH", s.V, s.F, U2, s.WG); obs["Outfit_CLOTH"] = of; gn_ = sorted(set(s.FG)); of.data.attributes.new("grp", 'INT', 'FACE').data.foreach_set("value", [gn_.index(g) for g in s.FG]); s.gnames = gn_; s.outfit = of; bm = bmesh.new(); bm.from_mesh(of.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=bm.edges); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(of.data); bm.free()
    s.pics["Outfit_CLOTH"] = [np.dstack([col, np.ones((AT, AT))]), msk]
    bd = s.body.data; uvl = bd.uv_layers[0].data; wall = {v.index: [(s.body.vertex_groups[g.group].name, g.weight) for g in v.groups] for v in bd.vertices}
    for name, sel, off, pic, warp, relax in s.shells:
        fs = [p for p in bd.polygons if p.material_index == s.skin and any(sel(bd.vertices[v].co) for v in p.vertices)]; ids = {}; V = []; WG = []
        # общий сдвиг у точек, что лежат в одном месте (шов развёртки)
        nr = {}
        for p in fs:
            for v in p.vertices: k = tuple(round(x, 4) for x in bd.vertices[v].co); nr.setdefault(k, Vector((0, 0, 0))); nr[k] = nr[k] + bd.vertices[v].normal
        for p in fs:
            for v in p.vertices:
                if v not in ids: c = bd.vertices[v].co; ids[v] = len(V); n = nr[tuple(round(x, 4) for x in c)].normalized(); q = c + n * off(c); V.append(warp(q, c, n) if warp else q); WG.append({k: w for k, w in wall[v] if "_Sec_" not in k})
        if relax:      # ткань натянута поверх впадин, а не облегает
            key = {}; ix = np.array([key.setdefault(tuple(round(x, 4) for x in bd.vertices[v].co), len(key)) for v in ids]); Q = np.zeros((len(key), 3)); NN = np.zeros((len(key), 3)); vs = list(ids)
            for a_, v in enumerate(vs): Q[ix[a_]] = tuple(V[a_]); NN[ix[a_]] = tuple(nr[tuple(round(x, 4) for x in bd.vertices[v].co)].normalized())
            ed = np.array([(ix[ids[x]], ix[ids[y]]) for p in fs for x, y in zip(p.vertices, list(p.vertices)[1:] + [p.vertices[0]])]); ed = np.vstack([ed, ed[:, ::-1]]); cn = np.bincount(ed[:, 0], minlength=len(key))[:, None]; S_ = Q.copy()
            for _ in range(relax):
                A_ = np.zeros_like(S_); np.add.at(A_, ed[:, 0], S_[ed[:, 1]]); S_ = S_ + .6 * (A_ / cn - S_); S_ += NN * np.maximum(0, ((Q - S_) * NN).sum(1))[:, None]
            V = [Vector(S_[i]) for i in ix]
        o = make(name + "_CLOTH", V, [[ids[v] for v in p.vertices] for p in fs], [[tuple(uvl[l].uv) for l in p.loop_indices] for p in fs], WG); obs[name + "_CLOTH"] = o; s.pics[name + "_CLOTH"] = [np.dstack([pic.c, pic.a]), pic.m]
    if hasattr(s, "HV"):
        o = make("Hair_HAIR", s.HV, s.HF, s.HU, s.HW); obs["Hair_HAIR"] = o; s.pics["Hair_HAIR"] = [np.dstack([hair_pics, np.ones(hair_pics.shape[:2])]), None]
    if getattr(s, "bare", None):      # под сапогами тела нет: не торчит и легче
        bm = bmesh.new(); bm.from_mesh(bd); bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == s.skin and all(v.co.z < s.bare and abs(v.co.x) < .25 for v in f.verts)], context='FACES'); bm.to_mesh(bd); bm.free()
    print("TRIS", {k: len(o.data.polygons) for k, o in obs.items()}, "body", len(bd.polygons))
    bname = bd.materials[s.skin].name; obs[bname] = s.body
    # тень в складках и под вещами
    sc.render.engine = 'CYCLES'; sc.cycles.samples = int(os.environ.get("AO", "10")); sc.cycles.use_denoising = False; w = bpy.data.worlds.new("w"); sc.world = w; w.light_settings.distance = 0.07; sc.render.bake.margin = 6
    for m in [q for o in obs.values() for q in o.data.materials]: m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); nt.links.new(nt.nodes.new('ShaderNodeBsdfDiffuse').outputs[0], nt.nodes.new('ShaderNodeOutputMaterial').inputs[0])      # всё непрозрачное: иначе вырезы основы дают пятна
    def bake(ob, mt, size):
        im = bpy.data.images.new("ao", size, size); void = bpy.data.images.get("void") or bpy.data.images.new("void", 8, 8); keep = []
        for m in ob.data.materials: nd = m.node_tree.nodes.new('ShaderNodeTexImage'); nd.image = im if m.name == mt else void; m.node_tree.nodes.active = nd; keep.append((m, nd))
        bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob; bpy.ops.object.bake(type='AO')
        for m, nd in keep: m.node_tree.nodes.remove(nd)
        a = np.array(im.pixels[:]).reshape(size, size, 4)[::-1, :, 0]; bpy.data.images.remove(im); return gaussian_filter(a, size / 700.0)
    for k, o in obs.items():
        c, m = s.pics[k]; n = c.shape[0]
        # оболочка с вырезом не затеняет кожу там, где её нет: печём тело без оболочек, тень от края рисуем сами
        hid = [q for kk, q in obs.items() if q is not o and kk[:-6] in [z[0] for z in s.shells]] if k == bname else []
        for q in hid: q.hide_render = True
        if k == "Hair_HAIR" or k == bname and s.__dict__.get("noskin"): continue
        a = bake(o, k, 1024); a = np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)) / 255.0
        for q in hid: q.hide_render = False
        if k == bname:
            for z in s.shells: e = distance_transform_edt(z[3].a < .5); al = gaussian_filter((z[3].a > .5).astype(float), 9 * n / 2048); a = a * (1 - .55 * np.clip(al * 1.5, 0, 1))
        if k == "Outfit_CLOTH":      # s.soft: плитка → сколько тени оставить
            a = a.copy()
            for z, kf in s.__dict__.get("soft", {}).items(): x, y, w_, h_ = place[z]; a[y - q0:y + h_ + q0, x - q0:x + w_ + q0] = 1 - (1 - a[y - q0:y + h_ + q0, x - q0:x + w_ + q0]) * kf
        s.pics[k][0] = P.shade(c, a, .72 if k != bname else s.__dict__.get("skin_ao", .62), k == bname)
    for k, (c, m) in getattr(s, "extra", {}).items():
        n = c.shape[0]; a = bake(s.body, k, n); a = gaussian_filter(a, n / 230); a = a if a.shape == c.shape[:2] else np.asarray(Image.fromarray(a.astype(np.float32)).resize((c.shape[1], c.shape[0]), Image.BICUBIC)); s.pics[k] = [P.shade(c, a, .75), m]
    for m in s.face.data.materials:
        q = face_fn(m.name)
        if q is not None: s.pics[m.name] = [q, None]
    if s.hair:
        for m in s.hair.data.materials:
            q = back(m.name)
            if q is not None: s.pics[m.name] = [q, None]
    def save(a, f): Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(f)
    for m in bpy.data.materials:
        if m.name not in s.pics: continue
        c, k = s.pics[m.name]; f = os.path.join(s.tmp, m.name + ".png"); save(c, f); nt = m.node_tree; nt.nodes.clear(); o = nt.nodes.new('ShaderNodeOutputMaterial'); b = nt.nodes.new('ShaderNodeBsdfPrincipled'); nt.links.new(b.outputs[0], o.inputs[0]); t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f); nt.links.new(t.outputs['Color'], b.inputs['Base Color'])
        if k is not None: k = k[::2, ::2]; f2 = f[:-4] + "_mask.png"; save(k, f2); t2 = nt.nodes.new('ShaderNodeTexImage'); t2.image = bpy.data.images.load(f2); t2.image.colorspace_settings.name = 'Non-Color'; sp = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(t2.outputs[0], sp.inputs[0]); nt.links.new(sp.outputs[1], b.inputs['Roughness']); nt.links.new(sp.outputs[2], b.inputs['Metallic'])
    if hasattr(s, "pre_export"): s.pre_export()
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    import json; json.dump(dict(springs=s.springs, cut=[z[0] + "_CLOTH" for z in s.shells]), open(s.out + ".json", "w"))
    bpy.ops.export_scene.gltf(filepath=s.out, export_format='GLB', export_animations=False, export_morph=True, export_morph_normal=False, export_tangents=False, export_skins=True, export_yup=True, export_all_influences=False, export_def_bones=False); print("DONE", os.path.getsize(s.out) // 1024, "KB")

# ───── общие краски ─────
def common(lea="9a5f36", lea2="7a4427", strap="6b3d25"):
    tile("gold", .10, .05, P.gold); tile("steel", .06, .04, P.steel); tile("belt", .58, .075, P.belt); tile("strap", .66, .040, P.strap); tile("pouch", .26, .10, P.pouch); tile("flap", .10, .09, P.flap); tile("cord", .1, .02, P.leather_dark); tile("gem", .05, .03, P.gem)
def rug(c, dark, light, tw=3.2, folds=.7, ln=(60, 9)):        # ткань-плитка; ln — длина складки вдоль v и ширина вдоль u, точки
    def f(w, h, p):
        t = T(w, h, p, c); n = noise(h, w, *ln) + .4 * noise(h, w, ln[0] * .5, ln[1] * .5); t.c = mix(mix(dark, c, st(-1.3, .2, n * folds)), light, st(.6, 2.0, n * folds) * .6); t.cloth(.7, tw); return t
    return f
def eye(tex, top, mid, low):        # радужка: тёмный верх, яркий низ
    c = P.load(P.find(tex, "EyeIris")); L = P.lum(c); al = c[..., 3] > .5; a, b = np.quantile(L[al], [.02, .98]); L = np.clip((L - a) / (b - a), 0, 1); h = L.shape[0]; yy = np.arange(h)[:, None].repeat(L.shape[1], 1); y0, y1 = np.where(al.any(1))[0][[0, -1]]; t = np.clip((yy - y0) / (y1 - y0), 0, 1); k = np.clip(L * .55 + t * .5, 0, 1); o = mix(mix(top, mid, st(.10, .52, k)), low, st(.55, .95, k)); o = mix(o, top * .6, st(.25, .08, L) * .8); return np.dstack([o, c[..., 3]])
def tint(tex, key, col, k=1.0): c = P.load(P.find(tex, key)); return np.dstack([P.hue(c, col, k), c[..., 3]])
def face_pic(tex, tone, hair, blush=rgb("ff9a86"), bk=.42, by=.655, bx=.142, src=None):       # лицо: тон кожи, волосы у корней, румянец
    c = P.load(P.find(tex, "Face_00.png")); L = P.lum(c); h, w = L.shape; yy, xx = np.mgrid[0:h, 0:w] / h; o = c[..., :3]; md = np.median(o[int(h * .72):int(h * .8), int(w * .4):int(w * .6)].reshape(-1, 3), axis=0) if src is None else src
    hr = (np.abs(o - np.median(o[int(h * .03):int(h * .07), int(w * .45):int(w * .55)].reshape(-1, 3), axis=0)).sum(-1) < .22) & ((yy < .55) | (np.abs(xx - .5) > .33)); hr = gaussian_filter(hr.astype(float), 1.2); white = st(.90, .97, o.min(-1)) * (np.abs(yy - .56) < .06)
    n = np.clip(o / md * tone, 0, 1); n = mix(n, o, white); n = mix(n, hair, hr)
    for q in (-1, 1): r = np.hypot((xx - .5 - q * bx) / .055, (yy - by) / .034); b = np.exp(-r ** 2 * 1.1) * bk; hs = (np.sin((xx * q * 1.2 + yy) * 520) > .55) * (r < .75) * bk * .5; n = mix(n, blush, np.clip(b + hs, 0, .6))
    return np.dstack([n, c[..., 3]])

def soft_hair(vol=.05, seed=4):      # родные волосы основы: своя картинка на каждую прядь, чуть больше объёма
    h = s.hair.data; uv = h.uv_layers[0].data; par = list(range(len(h.vertices)))
    def top(a):
        while par[a] != a: par[a] = par[par[a]]; a = par[a]
        return a
    for p in h.polygons:
        for v in p.vertices[1:]: par[top(v)] = top(p.vertices[0])
    R = np.random.RandomState(seed); box_ = {}
    for p in h.polygons:
        r = top(p.vertices[0]); b = box_.setdefault(r, [9, -9, R.randint(4), R.rand(), R.rand()])
        for l in p.loop_indices: u = uv[l].uv.x; b[0] = min(b[0], u); b[1] = max(b[1], u)
    for p in h.polygons:
        a, b, c, q, e = box_[top(p.vertices[0])]
        for l in p.loop_indices: u, v = uv[l].uv; uv[l].uv = ((c + .03 + .94 * (u - a) / max(b - a, 1e-6)) / 4, min(max(v, .003), .997))
    for v in h.vertices:
        q, e = box_[top(v.index)][3:]; d = v.co - s.hc; up = float(st(-.05, .06, d.z)); v.co = v.co + d * vol * (.4 + .6 * up) * (.7 + .6 * q)
    return len(box_)
def rehair(tex, key, cols, line=.5, tip=.80, seed=5, blur=0):      # родная картинка волос с вырезанными кончиками — в свои цвета: корни, тень, основа, светлая, кончик, блик
    c = P.load(P.find(tex, key)); h, w = c.shape[:2]; c = np.asarray(Image.fromarray((c * 255).astype(np.uint8)).resize((w * 2, h * 2), Image.BICUBIC)).astype(float) / 255; h, w = h * 2, w * 2; L = P.lum(c); on = c[..., 3] > .5; L = gaussian_filter(L, (blur, blur * .15)) if blur else L; a, b = np.quantile(L[on], [.03, .93]); q = np.clip((L - a) / (b - a), 0, 1.25); y = (np.arange(h) / h)[:, None].repeat(w, 1); root, dark, base, light, tipc, shine = cols
    n = noise(h, w, 90, 2.2); m = noise(h, w, 130, 7); q = q * .75 + .16 * st(.1, .7, y) + .05 * m; g = mix(mix(dark, base, st(.0, .34, q)), light, st(.45, .95, q)); g = mix(root, g, st(.0, .16, y) * .7 + .3); g = mix(g, tipc, st(tip - .22, 1., y + .03 * m) * .9); g = g * (1 + .035 * n)[..., None]; g = mix(g, dark * .9, np.clip(-n - 1.0, 0, 1) * line); g = mix(g, light, np.clip(n - 1.2, 0, 1) * line * .7); g = mix(g, shine, st(1.02, 1.2, L / b) * (0 if blur else .75)); return np.dstack([np.clip(g, 0, 1), c[..., 3]])
def graft_back(src, z_low=.95, seed=2):      # длинные пряди с затылка другой основы (AvatarSample_B): точки, грани, развёртка по прядям; место — как у хозяйки, от основания головы
    old = set(bpy.data.objects); g = os.path.join(s.tmp, "src2.glb"); shutil.copy(src, g); bpy.ops.import_scene.gltf(filepath=g); new = [o for o in bpy.data.objects if o not in old]; h = next(o for o in new if o.type == 'MESH' and o.name.startswith("Hair")).data; ar = next(o for o in new if o.type == 'ARMATURE'); hb = ar.data.bones["J_Bip_C_Head"].head_local.copy(); par = list(range(len(h.vertices))); uv = h.uv_layers[0].data
    def top(a):
        while par[a] != a: par[a] = par[par[a]]; a = par[a]
        return a
    for p in h.polygons:
        for v in p.vertices[1:]: par[top(v)] = top(p.vertices[0])
    isl = {}; R = np.random.RandomState(seed); V, F, U = [], [], []
    for p in h.polygons: isl.setdefault(top(p.vertices[0]), []).append(p)
    for ps in isl.values():
        if min(h.vertices[v].co.z for p in ps for v in p.vertices) > z_low: continue
        us = [uv[l].uv.x for p in ps for l in p.loop_indices]; a, b = min(us), max(us); c = R.randint(4); ids = {}
        for p in ps:
            for v in p.vertices:
                if v not in ids: ids[v] = len(V); V.append(h.vertices[v].co - hb)
            F.append([ids[v] for v in p.vertices]); U.append([((c + .03 + .94 * (uv[l].uv.x - a) / max(b - a, 1e-6)) / 4, min(max(uv[l].uv.y, .003), .997)) for l in p.loop_indices])
    for o in new: bpy.data.objects.remove(o)
    return V, F, U
def drop(ob, keys):      # убрать части с такими материалами
    bm = bmesh.new(); bm.from_mesh(ob.data); bad = {i for i, m in enumerate(ob.data.materials) if any(k in m.name for k in keys)}; bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in bad], context='FACES'); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bm.to_mesh(ob.data); bm.free()
def up2(a, k=2): return np.dstack([np.asarray(Image.fromarray(a[..., i].astype(np.float32)).resize((a.shape[1] * k, a.shape[0] * k), Image.BICUBIC)) for i in range(a.shape[2])]) if a.ndim == 3 else np.asarray(Image.fromarray(a.astype(np.float32)).resize((a.shape[1] * k, a.shape[0] * k), Image.BICUBIC))
def folds(tex, key, line=11):      # складки ткани с картинки основы: без линий, молний и надписей; −1 … 1
    from scipy.ndimage import grey_opening, grey_closing
    c = P.load(P.find(tex, key)); L = P.lum(c); L = grey_opening(grey_closing(L, line), line); a = (c[..., 3] > .5).astype(float); L = gaussian_filter(L, 2.5); base = gaussian_filter(L * a, 60) / (gaussian_filter(a, 60) + 1e-4); q = (L / (base + .02) - 1) * a
    return np.clip(q / (np.quantile(np.abs(q[a > .5]), .93) + 1e-6), -1, 1), c[..., 3]
