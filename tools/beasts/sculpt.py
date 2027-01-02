"""Лепка и роспись фигур: форма — функция расстояния (мягко слитые шары, трубки, пряди), сетка — marching cubes,
картинка — роспись прямо по точкам поверхности (место, нормаль, тень, выпуклость). Фигура — модуль figures/<имя>.py"""
import numpy as np, os, sys, json
from scipy.ndimage import gaussian_filter, map_coordinates, distance_transform_edt
from PIL import Image
V = lambda *a: np.array(a, float)

# ── форма ──
def ell(p, c, r):
    q = (p - V(*c)) / V(*r); k0 = np.linalg.norm(q, axis=-1); k1 = np.linalg.norm(q / V(*r), axis=-1); return np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -min(r))
def cone(p, a, b, ra, rb):
    a, b = V(*a), V(*b); d = b - a; t = np.clip(((p - a) @ d) / (d @ d), 0, 1); return np.linalg.norm(p - a - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)
def curve(pts, n):
    P = [V(*q) for q in pts]; o = []
    for t in np.linspace(0, len(P) - 1, n):
        i = min(int(t), len(P) - 2); f = t - i; a, b, c, d = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, len(P) - 1)]
        o.append(.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(o)
def tube(p, pts, rad, n=9, sm=True):
    C = curve(pts, n) if sm else np.array([V(*q) for q in pts]); t = np.linspace(0, 1, len(C)); R = np.interp(t, np.linspace(0, 1, len(rad)), rad); lo, hi = C.min(0) - max(rad), C.max(0) + max(rad)
    far = np.linalg.norm(np.maximum(np.maximum(lo - p, p - hi), 0), axis=-1); d = far + max(rad) * .5; m = far < max(rad) * 2
    if m.any():
        q = p[m]; e = np.full(len(q), 1e9)
        for i in range(len(C) - 1): e = np.minimum(e, cone(q, C[i], C[i + 1], R[i], R[i + 1]))
        d[m] = e
    return d
def lock(p, pts, w, n=9, flat=1.0): return tube(p, pts, [w * .75, w, w * .8, w * .45, w * .04], n)
def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k; return np.minimum(a, b) - h * h * k * .25
def smax(a, b, k): return -smin(-a, -b, k)
def rot(p, c, axis, deg):
    a = np.radians(deg); ax = V(*axis) / np.linalg.norm(axis); q = p - V(*c); return q * np.cos(-a) + np.cross(ax, q) * np.sin(-a) + ax * (q @ ax)[..., None] * (1 - np.cos(a)) + V(*c)
class Mix:            # слитые куски, помнит, какой ближе: краска берётся по имени
    def __init__(s, p): s.p = p; s.d = None; s.best = np.full(p.shape[:-1], 1e9); s.id = np.zeros(p.shape[:-1], int); s.names = []
    def add(s, name, d, k=0.0):
        if name not in s.names: s.names.append(name)
        i = s.names.index(name); m = d < s.best; s.id[m] = i; s.best = np.minimum(s.best, d); s.d = d if s.d is None else (smin(s.d, d, k) if k else np.minimum(s.d, d)); return s

# ── шум и помощники росписи ──
_R = np.random.RandomState(5); _G = []
for _s in range(6):
    g = gaussian_filter(_R.rand(48, 48, 48), .9, mode='wrap'); _G.append((g - g.mean()) / g.std())
def noise(p, f, seed=0): return map_coordinates(_G[seed % 6], (np.moveaxis(p * np.array(f) + seed * 7.3, -1, 0)), order=1, mode='grid-wrap')
st = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def rgb(h): return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255
def mix(a, b, k): k = np.asarray(k)[..., None]; return a * (1 - k) + b * k
def srgb(c): return np.array(c, float)
class Brush:
    def __init__(s, p, n, ao, cv, ids, names): s.p, s.n, s.ao, s.cv = p, n, ao, cv; s.ids, s.names = ids, names; s.c = np.ones_like(p) * .5; s.g = np.zeros(len(p)); s.body = np.zeros(len(p)); s.lit = np.zeros(len(p)); s.h = np.zeros(len(p))
    def on(s, *nm): return np.isin(s.ids, [s.names.index(q) for q in nm if q in s.names])
    def over(s, col, k): s.c = mix(s.c, col, np.clip(k, 0, 1))
    def mul(s, col, k): s.c = s.c * (1 - np.clip(k, 0, 1)[..., None] * (1 - col))
    def bump(s, h): s.h = s.h + h

def eye(b, cx, cy, rx, ry, top, mid, low, front, line=None, tilt=0.0, lash=.16, shine=1.0, shut=False, side=1):
    """аниме-глаз: тёмный верх, светящийся низ, зрачок, ресница, блики. front — где лицо"""
    line = top * .45 if line is None else line
    dx, dy = b.p[:, 0] - cx, b.p[:, 1] - cy; a = np.radians(tilt * side); u = (dx * np.cos(a) + dy * np.sin(a)) / rx; v = (-dx * np.sin(a) + dy * np.cos(a)) / ry; w = 2.2 / (b.ppm * rx)
    if shut:
        y = v + .25 - .45 * (1 - u * u); b.over(line, (1 - st(.10, .10 + w * 2, np.abs(y))) * (np.abs(u) < 1.15) * front); b.eye = np.zeros(len(u)); return
    r = np.sqrt(u * u + np.abs(v) ** 2.2); inn = (1 - st(1 - w, 1 + w, r)) * front
    b.over(line, (1 - st(1.10 - w, 1.10 + w, np.sqrt(u * u + np.abs(v - .02) ** 2.2))) * front)
    g = mix(mix(np.ones_like(b.c) * low, mid, st(-.75, .0, v)), top, st(-.1, .75, v)); b.c = mix(b.c, g, inn)
    ry_ = np.sin(np.arctan2(v + .1, u) * 17) * .5 + .5; b.over(low, inn * ry_ * st(.92, .6, r) * st(.45, .75, r) * st(.1, -.5, v) * .5)
    b.over(line, inn * (1 - st(.95, 1.05, np.sqrt((u / .34) ** 2 + ((v - .02) / .44) ** 2))) * .85)
    b.over(low * .5 + .5, inn * (1 - st(.6, 1.1, np.sqrt((u / .55) ** 2 + ((v + .68) / .20) ** 2))) * .75)
    l = np.abs(np.sqrt(u * u + np.abs(v) ** 2.2) - 1.05); b.over(line, (1 - st(lash * .8, lash * .8 + 2 * w, l / np.clip(.25 + v, .05, 1.1))) * (v > -.05) * front)
    fx = u * side; f = (1 - st(.12, .12 + 2 * w, np.abs(v - .52 - (fx - 1.0) * .8))) * (fx > .82) * (fx < 1.36) ; b.over(line, f * front)
    wh = np.ones(3); b.over(wh, shine * front * (1 - st(1 - 3 * w, 1 + 3 * w, np.sqrt(((u + .30) / .30) ** 2 + ((v - .46) / .27) ** 2)))); b.over(wh, shine * front * (1 - st(1 - 4 * w, 1 + 4 * w, np.sqrt(((u - .34) / .14) ** 2 + ((v + .30) / .12) ** 2))))
    b.g = b.g * st(1.0, 1.5, r) * front + b.g * (1 - front); b.h = b.h * (1 - inn)
def blush(b, cx, cy, r, front, col=rgb("ff7f86"), k=.6, hatch=True):
    dx, dy = (b.p[:, 0] - cx) / r, (b.p[:, 1] - cy) / (r * .62); q = np.hypot(dx, dy); b.over(col, k * np.exp(-(q * 1.25) ** 2) * front)
    if hatch: s = np.abs(((dx * 1.0 + dy * .28) % .5) - .25); b.over(col * .82, (1 - st(.05, .10, s)) * st(.75, .55, np.abs(dx)) * st(.62, .5, np.abs(dy)) * front * .75)

# ── лицо виниловой игрушки: бусина с бликом, овальный румянец, простой рот ──
def disc(b, x, y, rx, ry, tilt=0.0):
    dx, dy = b.p[:, 0] - x, b.p[:, 1] - y; a = np.radians(tilt); u, v = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a); r = np.sqrt((u / rx) ** 2 + (v / ry) ** 2); w = 1.3 / (b.ppm * min(rx, ry)); return 1 - st(1 - w, 1 + w, r)
def bead(b, cx, cy, rx, ry, front, col=rgb("0d090f"), ring=None, side=1):
    if getattr(b, 'shut', False):       # закрытый глаз — дужка
        u, v = (b.p[:, 0] - cx) / (rx * 1.15), (b.p[:, 1] - cy) / ry; e = 1.3 / (b.ppm * ry); b.over(col, (1 - st(.13 - e, .13 + e, np.abs(v + .30 - .42 * np.minimum(u * u, 1.2)))) * (np.abs(u) < 1) * front); return
    if ring is not None: k = disc(b, cx, cy, rx * 1.42, ry * 1.38) * front; b.over(ring, k); b.g = b.g * (1 - k) + .8 * k; b.body *= 1 - k; b.lit *= 1 - k
    k = disc(b, cx, cy, rx, ry) * front; b.over(col, k); b.over(col + (1 - col) * .12, k * st(-.1, -1.0, (b.p[:, 1] - cy) / ry) * .7)
    b.over(np.ones(3), disc(b, cx - rx * .28, cy + ry * .40, rx * .36, ry * .32) * front); b.g = b.g * (1 - k) + .5 * k; b.body *= 1 - k; b.lit *= 1 - k
def cheek(b, cx, cy, rx, ry, front, col=rgb("f0566a"), tilt=0.0): k = disc(b, cx, cy, rx, ry, tilt) * front; b.over(col, k * .92); b.body *= 1 - k * .9; b.lit *= 1 - k
def smile(b, w, y0, dip, th, front, col=rgb("2a1720")):
    x, y = b.p[:, 0], b.p[:, 1]; e = 1.3 / b.ppm; c = np.clip(x, -w, w); d = np.hypot(x - c, y - (y0 + dip * ((c / w) ** 2 - 1))) * .96; k = (1 - st(th - e, th + e, d)) * front; b.over(col, k); b.body *= 1 - k; b.lit *= 1 - k

# ── сборка ──
def spread(fn, items):          # каждая часть в своём процессе; порядок сохраняется
    import multiprocessing as mp; global _job; _job = fn; items = list(items)
    if len(items) < 2 or 'fork' not in mp.get_all_start_methods() or sys.platform == 'darwin': return [fn(i) for i in items]
    with mp.get_context('fork').Pool(min(len(items), os.cpu_count() or 1)) as pool: return pool.map(_run, items, 1)
def _run(i): return _job(i)
def build(fig, out, size=1536, tris=9000, step=None):
    import skimage.measure as M, fast_simplification as FS, xatlas
    parts = fig.PARTS; whole = lambda p: np.min([f(p).d for f, *_ in parts.values()], axis=0); Vs, Fs, info = [], [], []
    def shape(nm):
        f, lo, hi, joint, share = parts[nm]
        s = step or fig.STEP; lo, hi = V(*lo) - 2 * s, V(*hi) + 2 * s; n = np.ceil((hi - lo) / s).astype(int) + 1; G = np.stack(np.meshgrid(*[lo[i] + np.arange(n[i]) * s for i in range(3)], indexing='ij'), -1)
        d = f(G.reshape(-1, 3)).d.reshape(n); d[0], d[-1] = 1, 1; d[:, 0], d[:, -1] = 1, 1; d[:, :, 0], d[:, :, -1] = 1, 1
        v, t, _, _ = M.marching_cubes(d, 0); v = lo + v * s; t = t[:, ::-1] if True else t
        want = int(tris * share); 
        if len(t) > want: v, t = FS.simplify(v.astype(np.float32), t.astype(np.int32), target_count=want); v = v.astype(float)
        e = fig.STEP * .6
        for _ in range(2): nn, dd = grad(f, v, e); v = v - nn * np.clip(dd, -s, s)[:, None] * .8
        nn, _ = grad(f, v, e); fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); 
        if (np.einsum('ij,ij->i', fn, nn[t[:, 0]]) > 0).mean() < .5: t = t[:, ::-1]
        return nm, joint, v, t, nn
    for q in spread(shape, list(parts)): info.append(q); print(q[0], len(q[2]), len(q[3]), flush=True)
    at = xatlas.Atlas()
    for _, _, v, t, nn in info: at.add_mesh(v.astype(np.float32), t.astype(np.uint32), nn.astype(np.float32))
    co = xatlas.ChartOptions(); co.max_cost = 6.0; co.normal_seam_weight = 1.0; po = xatlas.PackOptions(); po.resolution = size; po.padding = 4; po.bilinear = True; at.generate(co, po)
    W = max(at.width, at.height); print("atlas", at.width, at.height, at.chart_count)
    C = np.zeros((size, size, 3)); H = np.zeros((size, size)); K = np.zeros((size, size, 3)); C2 = None; done = np.zeros((size, size), bool); meshes = []
    def brush(i):
        nm, joint, v, t, nn = info[i]; m, ix, uv = at[i]; uv = uv * V(at.width, at.height) / W; f = parts[nm][0]; px, pp, pn = raster(v[m], nn[m], uv, ix, size)
        area = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1).sum() / 2; ppm = np.sqrt(len(px) / max(area, 1e-9))
        q = f(pp); n2, dd = grad(f, pp, fig.STEP * .5); pp = pp - n2 * dd[:, None]; U = fig.UNIT
        ao = np.zeros(len(pp)); tot = 0
        for h, w in ((.03, 1.), (.08, .8), (.16, .6), (.30, .45)): ao += w * np.clip((h * U - whole(pp + n2 * h * U)) / (h * U), 0, 1); tot += w
        ao = 1 - ao / tot; e = .018 * U; cv = np.mean([f(pp + a * e).d for a in np.vstack([np.eye(3), -np.eye(3)])], axis=0) / e
        def go(shut=False):
            b = Brush(pp, n2, ao, cv, q.id, q.names); b.ppm = ppm; b.U = U
            if shut: b.shut = True
            fig.paint(nm, b); return b
        b = go(); return (nm, joint, v[m], nn[m], uv, ix), px, np.clip(b.c, 0, 1), b.h, np.clip(np.c_[b.body, b.g, b.lit], 0, 1), np.clip(go(True).c, 0, 1) if getattr(fig, 'SHUT', '') == nm else None
    lids_ = []
    for me, px, c, h, k, c2 in spread(brush, range(len(info))):
        meshes.append(me); y, x = px[:, 0], px[:, 1]; C[y, x] = c; H[y, x] = h; K[y, x] = k; done[y, x] = True
        if c2 is not None: lids_.append((y, x, c2))
    for y, x, c2 in lids_: C2 = C.copy(); C2[y, x] = c2
    ii = distance_transform_edt(~done, return_distances=False, return_indices=True); fill = lambda a: a[ii[0], ii[1]]; C, H, K = fill(C), fill(H), fill(K)
    L = C @ V(.3, .59, .11); L = L - gaussian_filter(L, 9); hh = gaussian_filter(L * .8 * (1 - K[..., 2]) + H, .7); gx, gy = np.gradient(hh, axis=1), np.gradient(hh, axis=0); k = fig.BUMP; N = np.dstack([-gx * k, gy * k, np.ones_like(hh)]); N /= np.linalg.norm(N, axis=2, keepdims=True)
    os.makedirs(os.path.dirname(out), exist_ok=True); sv = lambda a, s: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(out + s)
    sv(C, "_c.png"); sv(K, "_m.png")
    if fig.BUMP: sv(N * .5 + .5, "_n.png")
    if C2 is not None: sv(fill(C2), "_shut.png")
    glb(meshes, out + ".glb", fig)
def grad(f, v, e):
    d = f(v).d; g = np.stack([f(v + V(*(np.eye(3)[i] * e))).d - f(v - V(*(np.eye(3)[i] * e))).d for i in range(3)], -1); return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9), d
def raster(v, n, uv, ix, size):
    P = uv * size - .5; px, pp, pn = [], [], []
    for t in ix:
        a, b, c = P[t]; x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 1; x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 1; X, Y = np.meshgrid(np.arange(max(x0, 0), min(x1, size - 1) + 1), np.arange(max(y0, 0), min(y1, size - 1) + 1)); D = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(D) < 1e-9: continue
        w0 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / D; w1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / D; w2 = 1 - w0 - w1; s = 1.0 / max(np.sqrt(abs(D)), 1); m = (w0 > -s) & (w1 > -s) & (w2 > -s)
        w = np.stack([w0[m], w1[m], w2[m]], -1); px.append(np.c_[Y[m], X[m]]); pp.append(w @ v[t]); pn.append(w @ n[t])
    px, pp, pn = np.vstack(px), np.vstack(pp), np.vstack(pn); _, u = np.unique(px[:, 0] * size + px[:, 1], return_index=True); return px[u], pp[u], pn[u]
def glb(meshes, path, fig):
    import trimesh; s = trimesh.Scene(); k = fig.SCALE
    for nm, joint, v, n, uv, ix in meshes:
        j = V(*joint); v = (v - j) * k; j = j * k
        if fig.BACK: v = v * V(-1, 1, -1); n = n * V(-1, 1, -1); j = j * V(-1, 1, -1)
        T = np.eye(4); T[:3, 3] = j; m = trimesh.Trimesh(v, ix, vertex_normals=n, process=False); m.visual = trimesh.visual.TextureVisuals(uv=np.c_[uv[:, 0], 1 - uv[:, 1]], material=trimesh.visual.material.PBRMaterial(name="beast")); s.add_geometry(m, node_name=nm, geom_name=nm, transform=T)
    open(path, 'wb').write(trimesh.exchange.gltf.export_glb(s, include_normals=True))
if __name__ == "__main__":
    import importlib; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "figures")); fig = importlib.import_module(sys.argv[1]); o = dict(a.split("=") for a in sys.argv[3:]); build(fig, os.path.join(sys.argv[2], sys.argv[1]), int(o.get("size", 1536)), int(o.get("tris", fig.TRIS)), fig.STEP * float(o["rough"]) if "rough" in o else None)
