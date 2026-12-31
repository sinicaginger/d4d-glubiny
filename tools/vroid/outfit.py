# Собирает героя: основа из VRoid (.vrm) + свои вещи (пояса, сумки, наручи, сапоги, шарф) и своя роспись.
# python outfit.py основа.vrm папка_с_её_картинками итог.glb   (нужны bpy, numpy, pillow, scipy; дальше — vrmfix.py)
import bpy, bmesh, sys, os, shutil, math, glob
import numpy as np
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint as P

SRC, TEX, OUT = sys.argv[1:4]
CHIBI = len(sys.argv) > 4 and sys.argv[4] == "chibi"      # пропорции поменьше: крупная голова, короткие ноги
TMP = os.path.join(os.path.dirname(OUT), "work"); os.makedirs(TMP, exist_ok=True)
HEAD = 1.13           # голова крупнее, чем у основы
AT = 2048             # сторона общей картинки вещей
PPM = 1750.0          # точек на метр вещи

bpy.ops.wm.read_factory_settings(use_empty=True)
g = os.path.join(TMP, "src.glb"); shutil.copy(SRC, g); bpy.ops.import_scene.gltf(filepath=g)
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
body, face, hair = bpy.data.objects["Body"], bpy.data.objects["Face"], bpy.data.objects["Hair001"]
J = {b.name: b.head_local.copy() for b in arm.data.bones}

# ── причёска пышнее: объём и разлёт крупными прядями к концам ──
hz = J["J_Bip_C_Head"].z
for v in hair.data.vertices:
    q = v.co - Vector((0, 0, hz + 0.09)); az = math.atan2(q.x, q.y); lo = min(max((hz + 0.085 - v.co.z) / 0.12, 0), 1); front = max(0, math.cos(az)) ** 2
    rad = Vector((q.x, q.y, 0)); n_ = rad.normalized(); side = 1 - front
    cl = math.sin(az * 7 + 0.7) * 0.6 + math.sin(az * 13 + 2.0) * 0.4
    v.co += q * 0.035 * (0.35 + 0.65 * side) + n_ * (lo ** 1.6 * (0.016 + 0.009 * cl) * side) + Vector((0, 0, 1)) * (lo * 0.012 * cl * side)
hair.data.update()
# ── лёгкая улыбка ──
kb = face.data.shape_keys.key_blocks; sm = kb[1 + 30] if len(kb) > 31 else None      # 30 — «рот: веселье» у всех моделей VRoid этой версии
if sm:
    dl = [(q.co - p.co) * 0.45 for q, p in zip(sm.data, kb[0].data)]
    for k in kb:
        for q, e in zip(k.data, dl): q.co = q.co + e
    for v, e in zip(face.data.vertices, dl): v.co = v.co + e
# ── глаза крупнее: кожа вокруг подтягивается плавно ──
ir = {v for p in face.data.polygons if "EyeIris" in face.data.materials[p.material_index].name for v in p.vertices}; EYE = 1.20 if CHIBI else 1.13
for s in (-1, 1):
    ps = [face.data.vertices[i].co for i in ir if face.data.vertices[i].co.x * s > 0]; ec = sum(ps, Vector()) / len(ps)
    def big(p):
        dx, dz = p.x - ec.x, p.z - ec.z; r = math.hypot(dx, dz * 1.15)
        if p.y < ec.y - 0.035 if ec.y > 0 else p.y > ec.y + 0.035: return p.copy()
        t = min(max((r - 0.017) / 0.021, 0), 1); f = (EYE - 1) * (1 - t * t * (3 - 2 * t)); return Vector((p.x + dx * f, p.y, p.z + dz * f))
    print("EYE", s, tuple(round(q, 4) for q in ec), len(ps))
    for k in face.data.shape_keys.key_blocks:
        for q in k.data: q.co = big(q.co)
    for v in face.data.vertices: v.co = big(v.co)
# ── голова ──
hj = J["J_Bip_C_Head"].copy()
def grow(v, k=1.0): return hj + (v - hj) * (1 + (HEAD - 1) * k)
for o in (face, hair):
    if o.data.shape_keys:
        for kb in o.data.shape_keys.key_blocks:
            for q in kb.data: q.co = grow(q.co)
    for v in o.data.vertices: v.co = grow(v.co)
gh = {i.index for i in body.vertex_groups if i.name in ("J_Bip_C_Head",)}
for v in body.data.vertices:      # затылок и шея — плавно
    k = sum(q.weight for q in v.groups if q.group in gh)
    if k > 0: v.co = grow(v.co, k)
bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
def kids(b):
    for c in b.children: yield c; yield from kids(c)
for b in kids(arm.data.edit_bones["J_Bip_C_Head"]):
    h, t = grow(b.head.copy()), grow(b.tail.copy()); b.use_connect = False; b.head = h; b.tail = t
bpy.ops.object.mode_set(mode='OBJECT')

mi = {m.name: i for i, m in enumerate(body.data.materials)}
SKIN, TOPS, BOT, SHOE = [next(i for n, i in mi.items() if k in n) for k in ("Body", "Tops", "Bottoms", "Shoes")]
vm = {}
for p in body.data.polygons:
    for v in p.vertices: vm.setdefault(v, p.material_index)

# ── кофта становится туникой: затянута в поясе, ниже — колоколом ──
WZ = 0.985
def bvh(mats, side=0):
    vs = [v.co.copy() for v in body.data.vertices]
    return BVHTree.FromPolygons(vs, [tuple(p.vertices) for p in body.data.polygons if p.material_index in mats and (not side or body.data.vertices[p.vertices[0]].co.x * side > 0)])
sk_t = bvh({SKIN}); 
def ray(t, o, d, far=0.45):
    h = t.ray_cast(o + d * far, -d, far)
    return far - h[3] if h[0] is not None else None
for v in body.data.vertices:
    if vm.get(v.index) != TOPS: continue
    c = v.co; ax = Vector((0, 0.012, c.z)); d = c - ax; r = Vector((d.x, d.y, 0)).length
    if abs(c.x) > 0.17 or c.z > 1.16: continue
    dr = Vector((d.x, d.y, 0)).normalized(); rs = ray(sk_t, ax, dr) or r
    k = math.exp(-((c.z - WZ) / 0.062) ** 2) if c.z > WZ else math.exp(-((c.z - WZ) / 0.055) ** 2)
    want = rs + 0.008
    nr = r + (min(want, r) - r) * k
    if c.z < WZ - 0.03:                       # подол шире и волной
        q = min((WZ - 0.03 - c.z) / 0.16, 1.0); a = math.atan2(dr.x, dr.y)
        nr += q * (0.012 + 0.007 * math.sin(a * 9))
        v.co.z -= q * 0.018
    v.co.x = ax.x + dr.x * nr; v.co.y = ax.y + dr.y * nr
# рукав заправлен под наруч: ниже середины предплечья — по руке, выше — пышный
for v in body.data.vertices:
    if vm.get(v.index) != TOPS or abs(v.co.x) < 0.30: continue
    nm = "R" if v.co.x > 0 else "L"; el, wr = J[f"J_Bip_{nm}_LowerArm"], J[f"J_Bip_{nm}_Hand"]; k = (abs(v.co.x) - abs(el.x)) / (abs(wr.x) - abs(el.x)); q = min(max((k - 0.34) / 0.18, 0), 1); q = q * q * (3 - 2 * q)
    c = el.lerp(wr, k); d = Vector((0, v.co.y - c.y, v.co.z - c.z)); r = d.length; d.normalize(); rs = ray(sk_t, c, d, 0.12) or r
    r2 = r + (min(rs + 0.0015, r) - r) * q; r2 *= 1 + 0.10 * math.exp(-((k - 0.27) / 0.12) ** 2); v.co.y = c.y + d.y * r2; v.co.z = c.z + d.z * r2
body.data.update()
cloth = bvh({SKIN, TOPS, BOT}); legs = bvh({SKIN}); leg_ = {-1: bvh({SKIN}, -1), 1: bvh({SKIN}, 1)}

# ── откуда вещи берут веса ──
kd = KDTree(len(body.data.vertices)); wt = {}
gn = {q.index: q.name for q in body.vertex_groups}
for v in body.data.vertices:
    kd.insert(v.co, v.index); wt[v.index] = {gn[q.group]: q.weight for q in v.groups if q.weight > 0.01 and "_Sec_" not in gn[q.group]}
kd.balance()
def soft(co, n=6, only=""):       # only — «_L_» или «_R_»: соседняя нога не тянет
    o = {}
    for c, i, d in kd.find_n(co, n * (4 if only else 1)):
        if only and not any(only in k for k in wt[i]): continue
        for k, w in wt[i].items(): o[k] = o.get(k, 0) + w / (d + 0.004)
    s = sum(o.values()); return {k: w / s for k, w in o.items() if w / s > 0.02}

# ── сборщик вещей: сетка + место на общей картинке ──
V, F, UV, WG, FT = [], [], [], [], []     # вершины, грани, uv граней, веса, номер плитки
tiles = {}                               # имя → (ширина м, высота м, краска)
def tile(name, w, h, fn):
    if name not in tiles: tiles[name] = [w, h, fn]
    return name
def grid(pts, t, wfn, closed=False, flip=False, uvs=None):
    # pts[i][j] — i поперёк (v), j вдоль (u); uv от 0 до 1 по длинам
    nv, nu = len(pts), len(pts[0]); base = len(V)
    A = np.array([[tuple(p) for p in r] for r in pts])
    lv = np.r_[0, np.cumsum(np.linalg.norm(np.diff(A, axis=0), axis=2).mean(1))]; lv /= max(lv[-1], 1e-9)
    for r in pts:
        for p in r: V.append(Vector(p)); WG.append(wfn(Vector(p)))
    m = nu if closed else nu - 1
    for i in range(nv - 1):
        for j in range(m):
            q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
            ids = [base + a * nu + (b % nu) for a, b in q]; uv = [(b / m, lv[a]) for a, b in q]
            if uvs: uv = [uvs(a / (nv - 1), b / m) for a, b in q]
            if flip: ids.reverse(); uv.reverse()
            F.append(ids); UV.append(uv); FT.append(t)
def one(b): return lambda co: {b: 1.0}

def smooth_ring(r, n=2):
    r = np.array(r)
    for _ in range(n): r = (np.roll(r, 1) + r * 2 + np.roll(r, -1)) / 4
    return r
def lathe(t, tree, a, b, prof, wfn=soft, n=40, extra=None, smooth=3, up=None, far=0.45, flip=False, mid=False):
    # оболочка вокруг оси a→b. prof: [(доля вдоль, отступ м)…]; extra(доля, угол) — ещё отступ
    ax = (b - a); L = ax.length; ax.normalize()
    ref = up or Vector((0, 1, 0)); e1 = (ref - ax * ref.dot(ax)).normalized(); e2 = ax.cross(e1)
    keys = sorted({round(p[0], 4) for p in prof}); R = {}; C = {}
    for k in keys:
        o = a + ax * L * min(max(k, -0.2), 1.2); rr = []
        for _ in range(3 if mid else 0):      # ось — в середину ноги или руки
            for e in (e1, e2):
                f, g_ = ray(tree, o, e, far), ray(tree, o, -e, far)
                if f and g_: o = o + e * ((f - g_) / 2)
        C[k] = o
        for j in range(n):
            th = 2 * math.pi * j / n; d = e1 * math.cos(th) + e2 * math.sin(th); rr.append(ray(tree, o, d, far))
        ok = [x for x in rr if x is not None]; md = float(np.median(ok)) if ok else 0.05
        rr = [md if x is None else min(x, md * 1.7) for x in rr]
        R[k] = smooth_ring(np.maximum(rr, smooth_ring(rr, 6) * 0.97), smooth)
    if len(keys) > 3:       # и вдоль — без ступенек
        M = np.array([R[k] for k in keys]); Q = M.copy(); Q[1:-1] = (M[:-2] + M[1:-1] * 2 + M[2:]) / 4
        for i, k in enumerate(keys): R[k] = np.maximum(Q[i], M[i])
    pts = []
    for k, off in prof:
        o = C[round(k, 4)] if mid else a + ax * L * k; row = []
        for j in range(n):
            th = 2 * math.pi * j / n; d = e1 * math.cos(th) + e2 * math.sin(th)
            row.append(o + d * (R[round(k, 4)][j] + off + (extra(k, th) if extra else 0)))
        pts.append(row)
    grid(pts, t, wfn, closed=True, flip=flip)
    return R
def band(w, th, r=0.0015, lo=-0.003):   # сечение ремня шириной w (доля 0..1), толщиной th
    e = min(r / w, 0.2)
    return [(0, lo), (0, th * 0.6), (e, th), (0.5, th * 1.12), (1 - e, th), (1, th * 0.6), (1, lo)]

def box(t, c, x, y, z, sx, sy, sz, wfn, bev=0.18, puff=0.0, n=10, taper=0.0):
    # подушка-коробка: x — ширина, y — наружу, z — вверх; одна сетка по сфере-кубу
    pts = []
    for i in range(n + 1):
        v = i / n; row = []; ph = math.pi * v
        for j in range(4 * n):
            u = j / (4 * n); th = 2 * math.pi * u
            p = 0.28 + bev
            f = lambda q: math.copysign(abs(q) ** p, q)
            sz_ = f(math.cos(ph)); s = abs(math.sin(ph)) ** p
            k = 1 - taper * (0.5 - sz_ * 0.5)
            row.append(c + x * (f(math.sin(th)) * s * sx / 2 * k) + y * (f(math.cos(th)) * s * sy / 2) - z * (-sz_ * sz / 2) + y * (puff * s * max(0, math.cos(th))))
        pts.append(row)
    grid(pts, t, wfn, closed=True)
def tube(t, path, r, wfn, n=8, cap=True, up=Vector((0, 0, 1)), flat=1.0):
    pts = []
    for i, p in enumerate(path):
        d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        e1 = up.cross(d); e1 = e1.normalized() if e1.length > 0.1 else Vector((1, 0, 0)); e2 = d.cross(e1)
        rr = r[i] if isinstance(r, (list, tuple)) else r
        pts.append([p + e1 * (math.cos(2 * math.pi * j / n) * rr) + e2 * (math.sin(2 * math.pi * j / n) * rr * flat) for j in range(n)])
    grid(pts, t, wfn, closed=True)
def ring(t, c, x, z, w, h, r, wfn, k=4):
    # пряжка: скруглённая рамка
    path = []
    for i in range(25):
        a = 2 * math.pi * i / 24; f = lambda q: math.copysign(abs(q) ** (2 / k), q)
        path.append(c + x * (f(math.cos(a)) * w / 2) + z * (f(math.sin(a)) * h / 2))
    y = x.cross(z); tube(t, path, r, wfn, n=8, up=y)
def ball(t, c, r, wfn, y=None, n=6, sq=1.0):
    pts = []; 
    for i in range(n + 1):
        ph = math.pi * i / n; pts.append([c + Vector((math.sin(ph) * math.cos(2 * math.pi * j / 10), math.sin(ph) * math.sin(2 * math.pi * j / 10) , math.cos(ph))) * r for j in range(10)])
    grid(pts, t, wfn, closed=True)
def outward(tree, c, d, far=0.45):
    r = ray(tree, c, d, far); return c + d * (r if r is not None else 0.1)

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
GOLD = tile("gold", 0.10, 0.05, P.gold); STEEL = tile("steel", 0.06, 0.04, P.steel)
def torso_pt(z, a, off=0.0, tree=None, yy=0.012):
    d = Vector((math.sin(a), math.cos(a), 0)); c = Vector((0, yy, z)); return outward(tree or cloth, c, d) + d * off, d

# ── главный пояс ──
a0, a1 = Vector((0, 0.012, 0.958)), Vector((0, 0.012, 1.012))
lathe(tile("belt", 0.58, 0.075, P.belt), cloth, a0, a1, band(0.054, 0.0065), n=56)
p, d = torso_pt(0.985, 0, 0.010); wh = one("J_Bip_C_Spine")
ring(GOLD, p, X, Z, 0.058, 0.060, 0.0042, wh, 5); ring(GOLD, p + d * 0.002, X, Z, 0.034, 0.034, 0.0022, wh, 5)
tube(GOLD, [p + X * -0.024 + d * 0.002, p + d * 0.006, p + X * 0.026 + d * 0.002], 0.0026, wh)
for s in (-1, 1):        # заклёпки по бокам пряжки и хлястики
    for q in (0.42, 0.62, 1.15, 1.35):
        p2, d2 = torso_pt(0.985, s * q, 0.0085); ball(GOLD, p2, 0.0042, wh)
# ── второй пояс, косо на бёдрах ──
cl2 = bvh({SKIN, TOPS, BOT})
def slant(a, z, dz, off, w, tl, n=64):
    rows = []
    prof = band(w, off)
    base = []
    for j in range(n):
        th = 2 * math.pi * j / n; zc = z + dz * math.sin(th); base.append((th, zc))
    for k, o in prof:
        row = []
        rr = smooth_ring([ray(cl2, Vector((0, 0.012, zc)), Vector((math.sin(th), math.cos(th), 0))) or 0.12 for th, zc in base], 3)
        for (th, zc), r in zip(base, rr):
            row.append(Vector((math.sin(th) * (r + o), 0.012 + math.cos(th) * (r + o), zc - (0.5 - k) * w)))
        rows.append(row)
    grid(rows, tl, soft, closed=True, flip=True)
slant(0, 0.915, -0.028, 0.005, 0.026, tile("strap", 0.66, 0.040, P.strap))
hip = one("J_Bip_C_Hips")
def on2(th, off): 
    zc = 0.915 - 0.028 * math.sin(th); q, d = torso_pt(zc, th, off, cl2); return q, d
q, d = on2(0.55, 0.008); tx = Vector((d.y, -d.x, 0)); ring(GOLD, q, tx, Z, 0.036, 0.036, 0.003, hip, 5); tube(GOLD, [q - tx * 0.016 + d * .002, q + tx * 0.016 + d * .002], 0.002, hip)
# ── сумки ──
def pouch(th, w, h, dep, tl, drop=0.0, off=0.0):
    q, d = on2(th, dep * 0.42 + off); tx = Vector((d.y, -d.x, 0)); c = q - Z * (h * 0.42 + drop)
    box(tl, c, tx, d, Z, w, dep, h, hip, 0.12, 0.006, taper=-0.06)
    # клапан
    pts = []
    for i in range(9):
        v = i / 8; row = []
        for j in range(13):
            u = j / 12 * 2 - 1; edge = 0.60 - 0.16 * abs(u) ** 2.5
            y = -dep * 0.46 + (dep * 1.02 + 0.007) * min(v * 2.2, 1.0) ** 0.7
            zz = h * 0.5 + 0.004 - max(0.0, v - 0.30) / 0.7 * h * edge - 0.004 * u * u
            row.append(c + tx * (u * (w / 2 + 0.003)) + d * (y + 0.006 * (1 - u * u) * min(1, v * 2)) + Z * zz)
        pts.append(row)
    grid(pts, tile("flap", 0.10, 0.09, P.flap), hip, flip=True)
    k = c + d * (dep * 0.56 + 0.008) - Z * (h * 0.06)
    box(GOLD, k, tx, d, Z, 0.013, 0.006, 0.016, hip, 0.3, n=6)
    for s in (-1, 1): tube(tile("cord", 0.1, 0.02, P.leather_dark), [c + tx * (s * w * 0.28) - d * dep * 0.2 + Z * (h * 0.5 + 0.020), c + tx * (s * w * 0.28) + d * dep * 0.1 + Z * (h * 0.5 + 0.019), c + tx * (s * w * 0.28) + d * dep * 0.12 + Z * (h * 0.4)], 0.005, hip, n=6, flat=0.5)
pouch(1.45, 0.085, 0.088, 0.046, tile("pouch", 0.26, 0.10, P.pouch))
pouch(2.35, 0.062, 0.066, 0.038, "pouch")
# склянка на другом боку
q, d = on2(-1.25, 0.020); tx = Vector((d.y, -d.x, 0)); c = q - Z * 0.050
pr = [(0.0, 0.0), (0.012, 0.0), (0.0195, 0.006), (0.0215, 0.016), (0.019, 0.028), (0.010, 0.037), (0.0075, 0.042), (0.0075, 0.050), (0.0095, 0.051), (0.0095, 0.054), (0.0, 0.0545)]
grid([[c + (X * math.cos(2 * math.pi * j / 16) + Y * math.sin(2 * math.pi * j / 16)) * r + Z * (z - 0.02) for j in range(16)] for r, z in pr], tile("glass", 0.13, 0.08, P.glass), hip, closed=True)
grid([[c + (X * math.cos(2 * math.pi * j / 10) + Y * math.sin(2 * math.pi * j / 10)) * r + Z * (z - 0.02) for j in range(10)] for r, z in [(0.0068, 0.052), (0.0072, 0.064), (0.0, 0.0645)]], tile("cork", 0.04, 0.02, P.cork), hip, closed=True)
tube("cord", [c + tx * 0.009 + Z * 0.026, c + tx * 0.013 + Z * 0.045 - d * 0.006, c - tx * 0.013 + Z * 0.045 - d * 0.006, c - tx * 0.009 + Z * 0.026], 0.0022, hip, n=6)

# ── ремень через плечо ──
path = []; N = 46
sh, hp_ = Vector((0.088, 0.0, 1.285)), Vector((-0.115, 0.0, 0.99))
for i in range(N):                      # петля: спереди от плеча к бедру, сзади обратно
    t = 2 * math.pi * i / N; k = (1 - math.cos(t)) / 2; m = sh.lerp(hp_, k); path.append((m, t))
rows = [[], [], [], [], []]; nrm = []
ce = (sh + hp_) / 2; ax = (hp_ - sh).normalized(); nn = ax.cross(Y).normalized()
rr = []
for i in range(N):
    t = 2 * math.pi * i / N; d = (ax * -math.cos(t) + Y * math.sin(t)).normalized(); r = ray(cloth, ce, d, 0.5); rr.append(r if r else 0.2)
rr = smooth_ring(np.maximum(rr, smooth_ring(rr, 5) * 0.985), 2)
for i in range(N):
    t = 2 * math.pi * i / N; d = (ax * -math.cos(t) + Y * math.sin(t)).normalized()
    for k, (s, o) in enumerate(((-1, 0.0), (-1, 0.0045), (0, 0.006), (1, 0.0045), (1, 0.0))):
        # ширина ложится по телу: луч и для краёв
        cc = ce + nn * (s * 0.0155); r2 = ray(cloth, cc, d, 0.5) or rr[i]; r2 = min(max(r2, rr[i] - 0.012), rr[i] + 0.012)
        rows[k].append(cc + d * (r2 + o))
for k in range(5):
    A = np.array([tuple(p) for p in rows[k]])
    for _ in range(3): A = (np.roll(A, 1, 0) + A * 2 + np.roll(A, -1, 0)) / 4
    rows[k] = [Vector(p) for p in A]
def upper(co): return soft(co, 8)
grid(rows, tile("sling", 0.95, 0.040, P.strap), upper, closed=True, flip=False)
i = int(N * 0.27); pm = rows[2][i]; dd = (rows[2][i] - ce).normalized(); tt = (rows[2][i + 1] - rows[2][i - 1]).normalized(); w1 = soft(pm); dn = tt.cross(nn).normalized(); dn = dn if dn.dot(dd) > 0 else -dn
wb = lambda co: w1
ring(GOLD, pm + dn * 0.004, nn, tt, 0.042, 0.036, 0.0030, wb, 5); tube(GOLD, [pm + dn * .006 - tt * 0.016, pm + dn * .008 + tt * 0.016], 0.002, wb)

# ── наручи ──
for s, nm in ((-1, "L"), (1, "R")):
    el, wr = J[f"J_Bip_{nm}_LowerArm"], J[f"J_Bip_{nm}_Hand"]
    wa = one(f"J_Bip_{nm}_LowerArm")
    b0 = el.lerp(wr, 0.50); b1 = el.lerp(wr, 1.0)
    n = 9; pr = [(0, -0.004), (0, 0.009), (0.05, 0.0115), (0.11, 0.0085), (0.16, 0.0060)] + [(0.16 + 0.68 * i / n, 0.0045) for i in range(1, n)] + [(0.86, 0.0055), (0.92, 0.0095), (0.99, 0.0105), (1, 0.007), (1, -0.004)]
    skin_arm = legs
    R = lathe(tile("bracer", 0.24, 0.16, P.bracer), skin_arm, b0, b1, pr, wa, n=32, up=Z, extra=lambda k, th: 0.010 * (1 - k) ** 1.5, far=0.12)
    axd = (b1 - b0).normalized()
    for k, wd in ((0.30, 0.016), (0.68, 0.016)):
        c0 = b0.lerp(b1, k); lathe("sling", skin_arm, c0 - axd * wd / 2, c0 + axd * wd / 2, [(q, o + 0.0055 + 0.010 * (1 - k) ** 1.5) for q, o in band(wd, 0.0035)], wa, n=28, up=Z, far=0.12)
        r = max(ray(skin_arm, c0, (Y * 0.8 + Z * 0.6).normalized(), 0.12) or 0.03, 0.02); od = (Y * 0.55 + Z * 0.83).normalized(); tv = od.cross(axd)
        r = (ray(skin_arm, c0, od, 0.12) or 0.03) + 0.013 + 0.010 * (1 - k) ** 1.5
        ring(GOLD, c0 + od * r, axd, tv, 0.022, 0.020, 0.0021, wa, 5)
    # золочёная пластина сверху
    pts = []
    for i in range(9):
        v = i / 8; row = []; hw = 0.017 * (1 - 0.5 * abs(v * 2 - 1) ** 3)
        for j in range(9):
            u = j / 8 * 2 - 1; ang = u * hw / 0.034; od = (Z * math.cos(ang) - Y * math.sin(ang)); c0 = b0.lerp(b1, 0.15 + 0.7 * v)
            r = (ray(skin_arm, c0, od, 0.12) or 0.03) + 0.0125 + 0.010 * (1 - (0.15 + 0.7 * v)) ** 1.5 - 0.005 * abs(u) ** 6
            row.append(c0 + od * r)
        pts.append(row)
    grid(pts, tile("plate", 0.05, 0.10, P.plate), wa, flip=(s < 0))

# ── сапоги ──
for s, nm in ((-1, "L"), (1, "R")):
    kn, an = J[f"J_Bip_{nm}_LowerLeg"], J[f"J_Bip_{nm}_Foot"]
    wl = one(f"J_Bip_{nm}_LowerLeg"); 
    bot, top = Vector((an.x, an.y + 0.004, 0.055)), an.lerp(kn, 0.74)
    n = 16; pr = [(i / n * 0.86, 0.0075 + 0.0035 * math.exp(-((i / n * 0.86 - 0.12) / 0.10) ** 2)) for i in range(n + 1)] + [(0.875, 0.006)]
    wr_ = lambda k, th: 0.0026 * math.sin(k * 62 + math.cos(th) * 2.0) * math.exp(-((k - 0.13) / 0.12) ** 2)
    lathe(tile("boot", 0.36, 0.33, P.boot), leg_[s], bot, top, pr, lambda co, nm=nm: soft(co, 6, f"_{nm}_") if co.z < 0.13 else wl(co), n=32, extra=wr_, far=0.095, mid=True)
    cf = [(0.84, 0.004), (0.835, 0.012), (0.845, 0.0165), (0.90, 0.0175), (0.96, 0.0195), (1.0, 0.021), (1.012, 0.018), (1.005, 0.010), (0.97, 0.004)]
    lathe(tile("cuff", 0.42, 0.075, P.cuff), leg_[s], bot, top, cf, wl, n=32, far=0.095, mid=True, extra=lambda k, th: 0.0016 * math.sin(3 * th + 1))
    L = (top - bot).length; axd = (top - bot).normalized()
    for k, wd in ((0.26, 0.020), (0.52, 0.020), (0.72, 0.016)):
        c0 = bot.lerp(top, k); lathe("sling", leg_[s], c0 - axd * wd / 2, c0 + axd * wd / 2, [(q, o + 0.0075) for q, o in band(wd, 0.0045)], wl, n=30, far=0.095, mid=True)
        od = (Y * 0.75 + X * (s * 0.66)).normalized(); tv = Z.cross(od).normalized(); r = (ray(leg_[s], c0, od, 0.095) or 0.05) + 0.0150
        ring(GOLD, c0 + od * r, tv, Z, 0.026, 0.027, 0.0024, wl, 5); tube(GOLD, [c0 + od * (r + .001) - tv * 0.011, c0 + od * (r + .003) + tv * 0.012], 0.0016, wl)
# ремешок с кармашком на бедре
th_ = one("J_Bip_L_UpperLeg"); a = J["J_Bip_L_UpperLeg"].lerp(J["J_Bip_L_LowerLeg"], 0.44); axd = (J["J_Bip_L_UpperLeg"] - J["J_Bip_L_LowerLeg"]).normalized()
lathe("sling", leg_[-1], a - axd * 0.010, a + axd * 0.010, band(0.020, 0.0045), th_, n=32, far=0.12, mid=True)
od = Vector((-0.9, 0.43, 0)).normalized(); r = ray(legs, a, od, 0.16) or 0.06; tx = Vector((od.y, -od.x, 0))
box("pouch", a + od * (r + 0.013) - Z * 0.012, tx, od, Z, 0.050, 0.024, 0.062, th_, 0.12, 0.003)
box(GOLD, a + od * (r + 0.030) - Z * 0.004, tx, od, Z, 0.012, 0.006, 0.013, th_, 0.3, n=6)
box("flapbox" if False else "belt", a + od * (r + 0.0145) + Z * 0.012, tx, od, Z, 0.054, 0.027, 0.022, th_, 0.10)

# ── шарф ──
wn = lambda co: {"J_Bip_C_UpperChest": 0.75, "J_Bip_C_Neck": 0.25}
SC = tile("scarf", 0.72, 0.24, P.scarf)
def crease(x): return 1 - abs(math.sin(x)) ** 0.7 * 1.0      # острая складка
def wrap(cz0, dip, R0, R1, tr0, ph, tw):
    rows = []; nu, nv = 120, 26
    for i in range(nv + 1):
        v = 2 * math.pi * i / nv; row = []
        for j in range(nu):
            u = 2 * math.pi * j / nu; f = math.cos(u)
            cz = cz0 - dip * f - 0.004 * math.cos(2 * u + ph); Rr = R0 + R1 * f + 0.012 * abs(math.sin(u)); tr = tr0 + 0.004 * f + 0.003 * math.sin(3 * u + ph)
            k = v * 2 + tw * math.sin(u + ph) + u + ph
            fold = -0.0062 * crease(k) - 0.0045 * crease(v * 1.5 - u * 2 + ph * 2) + 0.0025 * math.sin(7 * u + 2 * v + ph)
            r = tr + fold + 0.004
            row.append(Vector((math.sin(u) * (Rr + math.cos(v) * r), -0.010 + math.cos(u) * (Rr * 0.94 + math.cos(v) * r), cz + math.sin(v) * r * 1.10)))
        rows.append(row)
    grid(rows, SC, wn, closed=True, flip=True)
wrap(1.268, 0.024, 0.088, 0.016, 0.026, 0.4, 1.3); wrap(1.306, 0.016, 0.074, 0.012, 0.022, 2.1, -1.1)
def tail(side, x0, x1, L, name, w0, w1, ph):       # концы шарфа сзади, на своих косточках
    rows = []; ch = []
    for i in range(17):
        k = i / 16; z = 1.285 - L * k; w = (w0 + (w1 - w0) * k) / 2; xc = x0 + (x1 - x0) * k
        yb = -0.105 - 0.030 * math.sin(min(k * 2.2, 1.57)) - 0.012 * k; 
        row = []
        for lay in (1, -1):
            for j in range(9):
                u = (j / 8 * 2 - 1) * lay; y = yb + 0.006 * math.sin(u * 4.5 + ph + k * 3) * (0.4 + k) - lay * 0.0022
                row.append(Vector((xc + u * w, y, z - 0.006 * abs(u))))
        rows.append(row)
    names = [f"Scarf{name}{n}" for n in range(1, 5)]
    pts = [Vector((x0 + (x1 - x0) * q, -0.105 - 0.030 * math.sin(min(q * 2.2, 1.57)) - 0.012 * q, 1.285 - L * q)) for q in (0, 0.28, 0.56, 0.84, 1.0)]
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT'); par = arm.data.edit_bones["J_Bip_C_UpperChest"]
    for n in range(4):
        b = arm.data.edit_bones.new(names[n]); b.head = pts[n]; b.tail = pts[n + 1]; b.parent = par; par = b
    b = arm.data.edit_bones.new(f"Scarf{name}_end"); b.head = pts[4]; b.tail = pts[4] - Z * 0.02; b.parent = par
    bpy.ops.object.mode_set(mode='OBJECT')
    def wf(co):
        k = max(0.0, min(0.999, (1.285 - co.z) / L)) / 0.28; n = min(int(k), 3); f = k - n; f = max(0, min(1, (f - 0.25) / 0.75)) if n == 0 else f
        prev = names[n - 1] if n > 0 else "J_Bip_C_UpperChest"
        return {names[n]: 0.5 + 0.5 * f, prev: 0.5 - 0.5 * f} if f < 0.999 else {names[n]: 1.0}
    grid(rows, tile("tail", 0.12, 0.34, P.tail), wf, closed=True, uvs=lambda v, u: ((u * 2) if u <= 0.5 else (2 - u * 2), v), flip=True)
    for j in range(7):       # кисточки
        u = (j / 6 * 2 - 1) * 0.9; q = Vector((x1 + u * w1 / 2, pts[4].y, 1.285 - L)); nb = one(names[3])
        tube(tile("tassel", 0.03, 0.05, P.tassel), [q + Z * .003, q - Z * 0.012, q - Z * 0.036], [0.0030, 0.0042, 0.0016], nb, n=6, up=Y)
pass
tail(1, 0.022, 0.048, 0.36, "A", 0.070, 0.092, 0.0); tail(-1, -0.018, -0.040, 0.27, "B", 0.066, 0.086, 1.7)
# брошь
bp = Vector((0.0, 0.132, 1.252)); c = bp
ring(GOLD, c, X, Z, 0.030, 0.030, 0.0034, wn, 2); 
grid([[c + X * (math.cos(2 * math.pi * j / 14) * r) + Z * (math.sin(2 * math.pi * j / 14) * r) + Y * y for j in range(14)] for r, y in [(0.0135, 0.0), (0.0125, 0.003), (0.009, 0.0062), (0.004, 0.0078), (0.0, 0.008)]], tile("gem", 0.05, 0.03, P.gem), wn, closed=True)

# ── перо в волосах ──
wh = one("J_Bip_C_Head"); fc = grow(Vector((-0.0955, 0.004, 1.497)))
for ang, L, k in ((0.55, 0.115, 0), (0.95, 0.090, 1)):
    dr = Vector((-0.10, -math.cos(ang) * 0.9, -math.sin(ang) * 0.75)).normalized(); up_ = Vector((0, -dr.z, dr.y)).normalized(); no = dr.cross(up_); rows = []
    for i in range(13):
        v = i / 12; w = 0.017 * math.sin(min(1, v * 1.25 + 0.06) * math.pi * 0.95) ** 0.7 if v < 0.95 else 0.002
        rows.append([fc + dr * (L * v) + up_ * (u * w - 0.018 * v * v * L * 8 * 0.3) + no * (0.004 * (1 - u * u) + 0.002 * k) + X * (-0.004 * math.sin(v * 2.4)) for u in np.linspace(-1, 1, 7)])
    grid(rows, tile("feather", 0.032, 0.115, P.feather), wh)
c = fc + X * -0.003; ring(GOLD, c, Y, Z, 0.016, 0.016, 0.0026, wh, 2); ball("gem", c + X * -0.002, 0.0058, wh)

# ── вихор и коса ──
wh = one("J_Bip_C_Head"); HC = grow(Vector((0, -0.004, 1.452)))
def lock(path, outs, wd, th, wfn=None, tip=0.10, n=9):
    # прядь: выпуклая, с ребром посередине, к концу острая
    rows = []; m = len(path)
    for i, (p, o) in enumerate(zip(path, outs)):
        k = i / (m - 1); d = (path[min(i + 1, m - 1)] - path[max(i - 1, 0)]).normalized(); s = d.cross(o).normalized(); q = s.cross(d).normalized()
        w = wd * (0.55 + 0.45 * math.sin(min(k * 2.4, 1.57))) * (1 - max(0, (k - 0.45) / 0.55) ** 1.7 * (1 - tip * 0.3)) + 0.0006; t = th * min(1, w / wd * 1.3) * min(1, k * 6 + 0.25); row = []
        for j in range(n * 2 - 2):
            u = (j / (n - 1) * 2 - 1) if j < n else (1 - (j - n + 1) / (n - 1) * 2); top = j < n
            c = math.cos(u * 1.5708) ** 0.75 if abs(u) < 1 else 0; rib = 0.16 * math.cos(u * 9.4) * (1 - u * u)
            row.append(p + s * (u * w / 2) + q * ((c + rib) * t if top else -0.25 * c * t))
        rows.append(row)
    grid(rows, tile("lock", 0.075, 0.24, P.lock), wfn, closed=True, uvs=lambda v, u: ((u * 2) if u <= 0.5 else (2 - u * 2), v))
ah = []
for i in range(15):
    k = i / 14; t = -0.5 + k * 2.75; ah.append(HC + Vector((0.004 - 0.018 * k, -0.012 + 0.030 * (1 - math.cos(t * 0.9)) + 0.012 * k, 0.108 + 0.036 * math.sin(min(k * 1.35, 1) * 1.57) - 0.016 * k ** 3)))
lock(ah, [Vector((0.5, 0.0, 0.85)).normalized()] * 15, 0.010, 0.004, wh, n=5)
# ── коса через плечо ──
def chain(names, pts, parent):
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT'); par = arm.data.edit_bones[parent]
    for n in range(len(names)):
        b = arm.data.edit_bones.new(names[n]); b.head = pts[n]; b.tail = pts[n + 1]; b.parent = par; par = b
    b = arm.data.edit_bones.new(names[0][:-1] + "_end"); b.head = pts[-1]; b.tail = pts[-1] - Z * 0.02; b.parent = par; bpy.ops.object.mode_set(mode='OBJECT')
def along(names, pts, parent):
    cum = np.r_[0, np.cumsum([(pts[i + 1] - pts[i]).length for i in range(len(pts) - 1)])]
    def f(co):
        best = min(range(len(pts) - 1), key=lambda i: (co - (pts[i] + (pts[i + 1] - pts[i]) * max(0, min(1, (co - pts[i]).dot(pts[i + 1] - pts[i]) / (pts[i + 1] - pts[i]).length_squared)))).length)
        q = max(0, min(1, (co - pts[best]).dot(pts[best + 1] - pts[best]) / (pts[best + 1] - pts[best]).length_squared)); up = names[best - 1] if best else parent
        a = min(1, 0.5 + q); return {names[best]: a, up: 1 - a} if a < 1 else {names[best]: 1.0}
    return f
ctrl = [grow(Vector(q)) if i < 2 else Vector(q) for i, q in enumerate(((0.048, -0.018, 1.405), (0.064, 0.006, 1.350), (0.102, 0.070, 1.292), (0.092, 0.124, 1.225), (0.082, 0.137, 1.140), (0.076, 0.134, 1.060)))]
def cr(t):
    t = t * (len(ctrl) - 1); i = min(int(t), len(ctrl) - 2); f = t - i; P0, P1, P2, P3 = ctrl[max(i - 1, 0)], ctrl[i], ctrl[i + 1], ctrl[min(i + 2, len(ctrl) - 1)]
    return (P1 * 2 + (P2 - P0) * f + (P0 * 2 - P1 * 5 + P2 * 4 - P3) * f * f + (P1 * 3 - P0 - P2 * 3 + P3) * f ** 3) * 0.5
bn = [f"Braid{i}" for i in range(1, 5)]; bp_ = [cr(q) for q in (0.18, 0.40, 0.62, 0.82, 1.0)]; chain(bn, bp_, "J_Bip_C_Head"); wbr = along(bn, bp_, "J_Bip_C_Head"); M = 84
for s in range(3):
    path, rad = [], []
    for i in range(M):
        k = i / (M - 1); c = cr(k); d = (cr(min(k + .01, 1)) - cr(max(k - .01, 0))).normalized(); e2 = Vector((0.45, 0.9, 0.1)); e2 = (e2 - d * e2.dot(d)).normalized(); e1 = d.cross(e2)
        a = k * 2 * math.pi * 4.6 + s * 2 * math.pi / 3; sz = (0.55 + 0.45 * min(1, k * 5)) * (1 - 0.30 * k); path.append(c + e1 * (math.sin(a) * 0.0135 * sz) + e2 * (math.sin(2 * a) * 0.0065 * sz)); rad.append(0.0108 * sz)
    tube(tile("braid", 0.05, 0.30, P.braid), path, rad, wbr, n=10, up=Vector((0.3, 0.9, 0.2)), flat=0.8)
e = cr(1.0); lb = one(bn[3])
lathe_ = [[e + X * (math.cos(2 * math.pi * j / 14) * r) + Y * (math.sin(2 * math.pi * j / 14) * r) + Z * z for j in range(14)] for z, r in ((0.012, 0.009), (0.012, 0.0125), (0.007, 0.0135), (-0.004, 0.0135), (-0.009, 0.0125), (-0.009, 0.009))]
grid(lathe_, GOLD, lb, closed=True)
for a in range(5):
    t = 2 * math.pi * a / 5; o = Vector((math.cos(t), math.sin(t), 0)); lock([e + o * r - Z * z for r, z in ((0.003, 0.004), (0.009, 0.016), (0.012, 0.032), (0.010, 0.048), (0.006, 0.062))], [o] * 5, 0.017, 0.006, lb, n=5)

# ── наплечник: три кожаные пластины с золотым краем ──
wp = {"J_Bip_L_UpperArm": 0.62, "J_Bip_L_Shoulder": 0.38}
for q, (x0, x1, off, span) in enumerate(((0.074, 0.122, 0.020, 1.55), (0.106, 0.158, 0.015, 1.45), (0.142, 0.196, 0.010, 1.35))):
    rows = []; edge = []
    for i in range(9):
        v = i / 8; row = []
        for j in range(17):
            u = j / 16 * 2 - 1; a = u * span; x = x0 + (x1 - x0) * v + 0.012 * (1 - abs(u) ** 2) * v; d = Vector((0, math.sin(a), math.cos(a))); c = Vector((-x, -0.004, 1.243))
            r = ray(cloth, c, d, 0.16) or 0.05; r = min(max(r, 0.040), 0.062); row.append(c + d * (r + off + 0.007 * v ** 3 + 0.004 * math.sin(v * 3.1)))
        rows.append(row)
    A = np.array([[tuple(p) for p in r] for r in rows])
    for _ in range(3): A[:, 1:-1] = (A[:, :-2] + A[:, 1:-1] * 2 + A[:, 2:]) / 4; A[1:-1] = (A[:-2] + A[1:-1] * 2 + A[2:]) / 4
    rows = [[Vector(p) for p in r] for r in A]; grid(rows, tile("pauld", 0.17, 0.062, P.pauldron), lambda co: wp); grid([[p - (p - Vector((p.x, -0.004, 1.243))).normalized() * 0.003 for p in r] for r in rows], "cord", lambda co: wp)
    rim = [r[0] for r in rows] + rows[-1] + [r[-1] for r in rows[::-1]]; tube(GOLD, rim, 0.0026, lambda co: wp, n=6)
    for u in (3, 13): c = rows[2][u]; ball(GOLD, c + (c - Vector((c.x, -0.004, 1.243))).normalized() * 0.001, 0.0036, lambda co: wp)
# ── полы из плотной ткани на бёдрах сзади ──
for sd, nm in ((-1, "L"), (1, "R")):
    names = [f"Panel{nm}{i}" for i in range(1, 4)]; a_mid = sd * math.radians(128); H = 0.335; z0 = 0.952
    def pp(u, v, a_mid=a_mid):
        a = a_mid + u * (0.52 + 0.10 * v); d = Vector((math.sin(a), math.cos(a), 0)); r0 = (ray(cl2, Vector((0, 0.012, 0.93)), d) or 0.13) + 0.006
        z = z0 - H * v - 0.030 * v * (1 - u * u) ; r1 = (ray(cl2, Vector((0, 0.012, max(z, 0.785))), d) or 0) + 0.010; r = max(r1 if z > 0.74 else 0, r0 + 0.060 * v ** 0.9 + (0.010 * math.sin(u * 7.5 + sd) + 0.004 * math.sin(u * 15)) * v); return Vector((d.x * r, 0.012 + d.y * r, z)), d
    pts = [pp(0, v)[0] for v in (0.0, 0.33, 0.66, 1.0)]; chain(names, pts, "J_Bip_C_Hips"); wf = along(names, pts, "J_Bip_C_Hips"); rows = []
    for i in range(17):
        v = i / 16; f = [pp(j / 12 * 2 - 1, v) for j in range(13)]; rows.append([p + d * 0.0016 for p, d in f] + [p - d * 0.0016 for p, d in f[::-1]])
    grid(rows, tile("panel", 0.20, 0.34, P.panel), wf, closed=True, uvs=lambda v, u: ((u * 2) if u <= 0.5 else (2 - u * 2), v), flip=True)

# ── плитки на общей картинке ──
order = sorted(tiles, key=lambda n: -tiles[n][1]); x = y = rowh = 0; place = {}; PAD = 6
while True:
    x = y = PAD; rowh = 0; place = {}; ok = True
    for n in order:
        w, h = int(tiles[n][0] * PPM), int(tiles[n][1] * PPM)
        if x + w + PAD > AT: x = PAD; y += rowh + PAD * 2; rowh = 0
        if y + h + PAD > AT: ok = False; break
        place[n] = (x, y, w, h); x += w + PAD * 2; rowh = max(rowh, h)
    if ok: break
    PPM *= 0.97
print("ATLAS ppm", round(PPM), "used", y + rowh)
col = np.zeros((AT, AT, 3)) + 0.3; msk = np.zeros((AT, AT, 3))
for n in order:
    x, y, w, h = place[n]; c, m = tiles[n][2](w, h, PPM)
    q = PAD - 1
    col[y - q:y + h + q, x - q:x + w + q] = np.pad(c, ((q, q), (q, q), (0, 0)), mode="edge")
    msk[y - q:y + h + q, x - q:x + w + q, 1:] = np.pad(m, ((q, q), (q, q), (0, 0)), mode="edge")

me = bpy.data.meshes.new("Outfit"); me.from_pydata([tuple(v) for v in V], [], F); uvl = me.uv_layers.new(name="UVMap")
for p, uv, t in zip(me.polygons, UV, FT):
    x, y, w, h = place[t]; p.use_smooth = True
    for li, (u, v) in zip(p.loop_indices, uv): uvl.data[li].uv = ((x + 0.5 + u * (w - 1)) / AT, 1 - (y + 0.5 + (1 - v) * (h - 1)) / AT)
of = bpy.data.objects.new("Outfit", me); bpy.context.scene.collection.objects.link(of); of.parent = arm
for i, w in enumerate(WG):
    for k, q in w.items():
        gr = of.vertex_groups.get(k) or of.vertex_groups.new(name=k); gr.add([i], q, 'REPLACE')
of.modifiers.new("Armature", 'ARMATURE').object = arm
bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=bm.edges); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
print("OUTFIT tris", len(me.polygons), "body", len(body.data.polygons), "hair", len(hair.data.polygons))

# ── роспись основы ──
def raster(ob, mats, size):
    # где на картинке какая точка тела: положение в пространстве
    m = ob.data; uv = m.uv_layers[0].data; out = np.full((size, size, 3), np.nan)
    m.calc_loop_triangles()
    for t in m.loop_triangles:
        if t.material_index not in mats: continue
        q = np.array([uv[l].uv for l in t.loops]) * size; q[:, 1] = size - q[:, 1]; w = np.array([m.vertices[v].co for v in t.vertices])
        x0, y0 = np.floor(q.min(0)).astype(int) - 1; x1, y1 = np.ceil(q.max(0)).astype(int) + 1; x0 = max(x0, 0); y0 = max(y0, 0); x1 = min(x1, size); y1 = min(y1, size)
        if x1 <= x0 or y1 <= y0: continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5); T = np.array([q[0] - q[2], q[1] - q[2]]).T
        dt = np.linalg.det(T)
        if abs(dt) < 1e-9: continue
        a, b = np.tensordot(np.linalg.inv(T), np.stack([gx - q[2, 0], gy - q[2, 1]]), 1); c = 1 - a - b; e = -0.02
        ok = (a > e) & (b > e) & (c > e); out[y0:y1, x0:x1][ok] = (a[..., None] * w[0] + b[..., None] * w[1] + c[..., None] * w[2])[ok]
    return out
def tex(k): return P.find(TEX, k)
pics = {}
pics["Tops"] = P.tops(tex("Tops_01"), raster(body, {TOPS}, 2048))
pics["Bottoms"] = P.bottoms(tex("Bottoms_01"))
pics["Shoes"] = P.shoes(tex("Shoes_01"), raster(body, {SHOE}, 512))
pics["Body_00_SKIN"] = P.skin(tex("Body_00.png"), raster(body, {SKIN}, 2048))
pics["Outfit"] = (np.dstack([col, np.ones((AT, AT))]), msk)

# ── тень в складках и под вещами (Cycles, ambient occlusion) ──
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = int(os.environ.get("AO", "24")); sc.cycles.use_denoising = False
w = bpy.data.worlds.new("w"); sc.world = w; w.light_settings.distance = 0.09; sc.render.bake.margin = 6
face.hide_render = False
def bake(ob, key, size):
    im = bpy.data.images.new("ao" + key, size, size, float_buffer=False)
    keep = []
    for m in ob.data.materials:
        nd = m.node_tree.nodes.new('ShaderNodeTexImage'); hit = key in m.name or ob.name == key
        nd.image = im if hit else bpy.data.images.get("void") or bpy.data.images.new("void", 8, 8); m.node_tree.nodes.active = nd; keep.append((m, nd))
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.bake(type='AO')
    for m, nd in keep: m.node_tree.nodes.remove(nd)
    a = np.array(im.pixels[:]).reshape(size, size, 4)[::-1, :, 0]; return a
mo = bpy.data.materials.new("Outfit_CLOTH"); mo.use_nodes = True; me.materials.append(mo)
for m in list(body.data.materials) + list(hair.data.materials) + list(face.data.materials): m.use_nodes = True
from PIL import Image
for key, ob in (("Outfit", of), ("Tops", body), ("Bottoms", body), ("Body_00_SKIN", body), ("Shoes", body)):
    c, m = pics[key]; s = c.shape[0]; a = bake(ob, key, s); from scipy.ndimage import gaussian_filter
    a = gaussian_filter(a, s / 1400.0); pics[key] = (P.shade(c, a, 0.75 if key != "Body_00_SKIN" else 0.6, key == "Body_00_SKIN", m[..., 2], 0.55 if key == "Tops" else 1.0), m)

def put(mat, c, m, name, bump=0.0):
    solid = c[..., 3].min() > 0.99; f = os.path.join(TMP, name + (".jpg" if solid else ".png")); im_ = Image.fromarray((np.clip(c, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
    im_.convert("RGB").save(f, quality=94) if solid else im_.save(f)
    nt = mat.node_tree; nt.nodes.clear(); o = nt.nodes.new('ShaderNodeOutputMaterial'); b = nt.nodes.new('ShaderNodeBsdfPrincipled'); nt.links.new(b.outputs[0], o.inputs[0])
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f); nt.links.new(t.outputs['Color'], b.inputs['Base Color'])
    if bump:
        f3 = os.path.join(TMP, name + "_nml.jpg"); Image.fromarray(P.normal(c, bump), "RGB").save(f3, quality=90); t3 = nt.nodes.new('ShaderNodeTexImage'); t3.image = bpy.data.images.load(f3); t3.image.colorspace_settings.name = 'Non-Color'
        nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(t3.outputs[0], nm.inputs['Color']); nt.links.new(nm.outputs[0], b.inputs['Normal'])
    if m is not None:
        f2 = os.path.join(TMP, name + "_mask.png"); Image.fromarray((np.clip(m, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB").save(f2)
        t2 = nt.nodes.new('ShaderNodeTexImage'); t2.image = bpy.data.images.load(f2); t2.image.colorspace_settings.name = 'Non-Color'
        sp = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(t2.outputs[0], sp.inputs[0]); nt.links.new(sp.outputs[1], b.inputs['Roughness']); nt.links.new(sp.outputs[2], b.inputs['Metallic'])
put(mo, *pics["Outfit"], "outfit", 2.2)
for m in body.data.materials:
    k = next(k for k in pics if k in m.name); put(m, *pics[k], k.lower(), {"Tops": 2.0, "Bottoms": 2.0, "Shoes": 2.0}.get(k, 0.0))
for ob in (hair, face):
    for m in ob.data.materials:
        q = P.other(m.name, TEX)
        if q is None: continue
        if "Face_00_SKIN" in m.name:
            a = gaussian_filter(bake(face, "Face_00_SKIN", q.shape[0]), 5); q = P.shade(q, a, 0.55, True)
        put(m, q, None, m.name)
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
if CHIBI:        # ── пропорции: крупная голова, короткие ноги, большие кисти и обувь ──
    ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(max(0.0, min(1.0, (x - a) / (b - a)))); KL, KA, KH, HP = 0.70, 0.80, 1.30, 0.86; dz = -HP * (1 - KL)
    def warp(p, head=0.0):
        x, y, z = p; s = 1 if x >= 0 else -1
        if z < 0.90 and abs(x) < 0.30:           # ноги: короче и плотнее
            k = ss(0.80, 0.55, z) * 0.14 + ss(0.42, 0.30, z) * 0.20; c = 0.040 + 0.02 * ss(0.3, 0.8, z); x = s * (c + (abs(x) - c) * (1 + k) + 0.012 * ss(0.8, 0.4, z)) if abs(x) < 0.16 else x; y = -0.008 + (y + 0.008) * (1 + k)
        arm_ = ss(1.10, 1.16, z)
        if abs(x) > 0.13 and arm_ > 0:
            w = ss(0.34, 0.45, abs(x)) * 0.22 + ss(0.535, 0.565, abs(x)) * 0.16; a = abs(x); a2 = 0.13 + (min(a, 0.556) - 0.13) * KA + max(0, a - 0.556) * 1.22; x = s * (a + (a2 - a) * arm_); y += (y - 0.008) * w * arm_; z += (z - 1.238) * w * arm_
        z = z * KL if z < HP else z + dz
        q = Vector((x, y, z)); h = hj + Z * dz; return q + (q - h) * ((KH - 1) * head)
    hs = {"J_Bip_C_Head"} | {b.name for b in kids(arm.data.bones["J_Bip_C_Head"])} - {"Braid2", "Braid3", "Braid4", "Braid_end"}
    for o in (face, hair, body, of):
        ids = {i.index for i in o.vertex_groups if i.name in hs}; hd = [min(1.0, sum(q.weight for q in v.groups if q.group in ids)) for v in o.data.vertices]
        if o.data.shape_keys:
            for kb in o.data.shape_keys.key_blocks:
                for q, h in zip(kb.data, hd): q.co = warp(q.co, h)
        for v, h in zip(o.data.vertices, hd): v.co = warp(v.co, h)
        o.data.update()
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
    for b in arm.data.edit_bones: b.use_connect = False
    for b in arm.data.edit_bones:
        h = 1.0 if b.name in hs else 0.0; a_, t_ = warp(b.head, h), warp(b.tail, h); b.head = a_; b.tail = t_ if (t_ - a_).length > 0.002 else a_ + Z * 0.01
    bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(TMP, "hero.blend"))
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=False, export_morph=True, export_morph_normal=False, export_tangents=False, export_skins=True, export_yup=True, export_all_influences=False, export_def_bones=False)
print("DONE", os.path.getsize(OUT) // 1024, "KB")
