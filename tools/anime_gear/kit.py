# Набор для своих аниме-вещей: сетки из кривых, роспись, тень в углублениях, запись в .glb.
# Место: метры, x — влево от героя, y — вверх, z — вперёд; руки в стороны (поза покоя). Мерка — mera.json (снята с «Странницы»).
import numpy as np, json, struct, io, sys, os
from PIL import Image, ImageDraw
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter, distance_transform_edt
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "vroid"))
import paint as P
from paint import T, rgb, st, noise, mix, GOLD, WINE, WINE_D, CREAM, TEAL, TEAL_D, LEA, LEA_D

def nz(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def curve(*p):
    a = np.array(sorted(p), float); return PchipInterpolator(a[:, 0], a[:, 1:], extrapolate=True)
def rot(ax, a):
    x, y, z = nz(np.array(ax, float)); c, s = np.cos(a), np.sin(a); C = 1 - c
    return np.array([[c + x*x*C, x*y*C - z*s, x*z*C + y*s], [y*x*C + z*s, c + y*y*C, y*z*C - x*s], [z*x*C - y*s, z*y*C + x*s, c + z*z*C]])

class Kit:
    def __init__(s, name, ppm=1500, size=2048, jpg=False):
        s.jpg = jpg
        s.name, s.ppm, s.size = name, ppm, size; s.parts, s.tiles, s.info = [], {}, {}
    def tile(s, n, w, h, fn):
        if n not in s.tiles: s.tiles[n] = (w, h, fn)
        return n
    # сетка точек [ряд v][столбец u]; out — точка внутри вещи (куда НЕ смотрит лицо)
    def grid(s, node, A, tile, out=None, closed=False, flip=False, uv=None, both=False, N=None):
        A = np.asarray(A, float); nv, nu = A.shape[:2]
        if closed: A = np.concatenate([A, A[:, :1]], 1); nu += 1
        if N is None:
            du = np.gradient(A, axis=1); dv = np.gradient(A, axis=0)
            if closed: du[:, 0] = du[:, -1] = (A[:, 1] - A[:, -2]) / 2
            N = nz(np.cross(du, dv))
            bad = np.linalg.norm(np.cross(du, dv), axis=-1) < 1e-10
            if bad.any(): N[bad] = nz(np.nanmean(N[~bad], 0))
        if out is not None: flip = np.sum(N * (A - np.asarray(out, float))) < 0
        if flip: N = -N
        lu = np.r_[0, np.cumsum(np.linalg.norm(np.diff(A, axis=1), axis=2).mean(0))]; lv = np.r_[0, np.cumsum(np.linalg.norm(np.diff(A, axis=0), axis=2).mean(1))]
        U = np.stack(np.meshgrid(lu / max(lu[-1], 1e-9), lv / max(lv[-1], 1e-9)), -1) if uv is None else uv
        i, j = np.meshgrid(np.arange(nv - 1), np.arange(nu - 1), indexing="ij"); a = (i * nu + j).ravel(); b, c, d = a + 1, a + nu + 1, a + nu
        F = np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])
        q = A.reshape(-1, 3); n = N.reshape(-1, 3)
        g = np.cross(q[F[:, 1]] - q[F[:, 0]], q[F[:, 2]] - q[F[:, 0]]); F = F[np.linalg.norm(g, axis=1) > 1e-11]
        g = np.cross(q[F[:, 1]] - q[F[:, 0]], q[F[:, 2]] - q[F[:, 0]])
        if np.sum(g * n[F[:, 0]]) < 0: F = F[:, ::-1]
        s.parts.append([node, q, n, U.reshape(-1, 2), tile, F]); return N[:, :-1] if closed else N
    # пластина: лицо, изнанка, кромка; gold — толщина ободка, where — где он (t верх, b низ, l r бока)
    def shell(s, node, A, tile, out, th=0.004, closed=False, gold=0.0, where="tblr", inner="lining", trim="gold"):
        A = np.asarray(A, float); N = s.grid(node, A, tile, out, closed); B = A - N * th
        if inner: s.grid(node, B, inner, None, closed, N=np.concatenate([-N, -N[:, :1]], 1) if closed else -N)
        e = {"t": (A[0], B[0]), "b": (A[-1], B[-1])}
        if not closed: e["l"] = (A[:, 0], B[:, 0]); e["r"] = (A[:, -1], B[:, -1])
        for k, (a, b) in e.items():
            s.grid(node, np.stack([a, b]), trim, A.mean((0, 1)), closed and k in "tb")
        if gold:
            if closed or set("tblr") - set(where):
                for k in where:
                    if k in e: s.tube(node, (e[k][0] + e[k][1]) / 2 + 0 * N[0, 0], gold, trim, closed=closed and k in "tb")
            else:
                M = (A + B) / 2; s.tube(node, np.concatenate([M[0, :-1], M[:-1, -1], M[-1, :0:-1], M[:0:-1, 0]]), gold, trim, closed=True)
        return N
    def tube(s, node, path, r, tile, n=5, closed=False, flat=1.0, up=None):
        p = np.asarray(path, float); keep = np.r_[True, np.linalg.norm(np.diff(p, axis=0), axis=1) > 1e-6]; p = p[keep]
        if len(p) > 26 and not np.ndim(r): p = p[::2] if closed else np.concatenate([p[:-1:2], p[-1:]])
        if np.ndim(r): r = np.asarray(r)[keep]
        d = nz(np.roll(p, -1, 0) - np.roll(p, 1, 0)) if closed else nz(np.gradient(p, axis=0))
        u = np.array(up if up is not None else ([0, 1, 0] if abs(d[:, 1]).mean() < 0.8 else [0, 0, 1]), float); e1 = nz(np.cross(np.broadcast_to(u, d.shape), d)); 
        for i in range(1, len(e1)):
            if e1[i] @ e1[i - 1] < 0: e1[i] = -e1[i]
        e2 = np.cross(d, e1); a = np.linspace(0, 2 * np.pi, n, endpoint=False); R = np.broadcast_to(np.asarray(r, float), (len(p),))[:, None, None]
        O = np.cos(a)[None, :, None] * e1[:, None] + np.sin(a)[None, :, None] * e2[:, None] * flat; A = p[:, None] + O * R
        if closed: A = np.concatenate([A, A[:1]]); O = np.concatenate([O, O[:1]])
        O = nz(O); L = max(np.linalg.norm(np.diff(p, axis=0), axis=1).sum(), 1e-6); w = s.tiles.get(tile, (.1,))[0]
        v = np.linspace(0, 1, len(A)) * 1.0; uv = np.stack(np.meshgrid(np.linspace(0, 1, n + 1), (v * L / w) % 1.0 if False else np.abs(((v * L / w) % 2) - 1)), -1)[..., ::-1]
        s.grid(node, A, tile, closed=True, N=np.concatenate([O, O[:, :1]], 1), uv=uv)
    def blob(s, node, c, r, tile, ax=((1, 0, 0), (0, 1, 0), (0, 0, 1)), n=8, m=12, p=1.0):      # r — три радиуса, ax — оси
        f = lambda q: np.sign(q) * abs(q) ** p; r = np.broadcast_to(r, 3); X = np.array(ax, float); a = np.linspace(0, np.pi, n + 1)[:, None]; b = np.linspace(0, 2 * np.pi, m, endpoint=False)[None]
        A = np.stack([f(np.sin(a)) * f(np.cos(b)) * r[0], np.broadcast_to(f(np.cos(a)), (n + 1, m)) * r[1], f(np.sin(a)) * f(np.sin(b)) * r[2]], -1)
        s.grid(node, np.asarray(c) + A @ X, tile, c, True)
    # правая половина из левой: узлы .L → .R, остальные узлы — той же вещи
    def mirror(s, start):
        for nd, q, n, uv, t, F in s.parts[start:]:
            k = np.array([-1, 1, 1.0]); s.parts.append([nd.replace(".L", ".R"), q * k, n * k, uv, t, F[:, ::-1]])
    def turn(s, start, R, c):
        c = np.asarray(c, float)
        for p in s.parts[start:]: p[1] = (p[1] - c) @ R.T + c; p[2] = p[2] @ R.T
    def ao(s, extra=None, far=0.07, rays=48, seed=1):
        import trimesh
        V = np.concatenate([p[1] for p in s.parts]); N = np.concatenate([p[2] for p in s.parts]); o = 0; F = []
        for p in s.parts: F.append(p[5] + o); o += len(p[1])
        if extra is not None: F.append(np.arange(len(extra)).reshape(-1, 3) + o); V2 = np.concatenate([V, extra])
        else: V2 = V
        I = trimesh.ray.ray_pyembree.RayMeshIntersector(trimesh.Trimesh(V2, np.concatenate(F), process=False)); R = np.random.RandomState(seed); hit = np.zeros(len(V))
        for _ in range(rays):
            d = R.normal(size=(len(V), 3)); d = nz(nz(d) + N * 1.02); loc, ri, _t = I.intersects_location(V + N * 0.0012, d, multiple_hits=False)
            ds = np.linalg.norm(loc - V[ri], axis=1); hit[ri] += np.clip(1 - ds / far, 0, 1) ** 0.6
        a = 1 - hit / rays; o = 0
        for p in s.parts: n = len(p[1]); p.append(np.clip(a[o:o + n], 0, 1)); o += n
    def save(s, path):
        order = sorted(s.tiles, key=lambda n: -s.tiles[n][1]); PAD = 6; S = s.size
        while True:
            x = y = PAD; rh = 0; pl = {}; ok = True
            for n in order:
                w, h = max(int(s.tiles[n][0] * s.ppm), 8), max(int(s.tiles[n][1] * s.ppm), 8)
                if x + w + PAD > S: x = PAD; y += rh + PAD * 2; rh = 0
                if y + h + PAD > S or w + 2 * PAD > S: ok = False; break
                pl[n] = (x, y, w, h); x += w + PAD * 2; rh = max(rh, h)
            if ok: break
            s.ppm *= 0.97
        col = np.zeros((S, S, 3)) + 0.3; msk = np.zeros((S, S, 3))
        for n in order:
            x, y, w, h = pl[n]; o = s.tiles[n][2](w, h, s.ppm); c, m = o[:2]; q = PAD - 1; r = o[2] if len(o) > 2 else np.zeros((h, w))
            pd = lambda a: np.pad(a, ((q, q), (q, q)) + ((0, 0),) * (a.ndim - 2), mode="edge"); sl = np.s_[y - q:y + h + q, x - q:x + w + q]
            col[sl] = pd(c); msk[sl + (np.s_[1:],)] = pd(m); msk[sl + (0,)] = pd(r)
        nodes = {}
        for nd, q, n, uv, t, F, a in s.parts:
            x, y, w, h = pl[t]; u = np.stack([(x + 0.5 + uv[:, 0] * (w - 1)) / S, (y + 0.5 + uv[:, 1] * (h - 1)) / S], 1); nodes.setdefault(nd, []).append((q, n, u, a, F, np.full(len(q), 0.0 if t.startswith("glow") else 1.0)))
        buf = b""; views = []; acc = []; meshes = []; nn = []
        def put(d, target=None):
            nonlocal buf
            buf += b"\0" * (-len(buf) % 4); v = {"buffer": 0, "byteOffset": len(buf), "byteLength": len(d)}
            if target: v["target"] = target
            views.append(v); buf += d; return len(views) - 1
        def arr(a, ty, ct, tg, mm=False, n=False):
            o = {"bufferView": put(a.tobytes(), tg), "componentType": ct, "count": len(a), "type": ty}
            if n: o["normalized"] = True
            if mm: o["min"] = a.min(0).tolist(); o["max"] = a.max(0).tolist()
            acc.append(o); return len(acc) - 1
        tris = 0
        for nd, L in nodes.items():
            o = 0; F = []
            for g in L: F.append(g[4] + o); o += len(g[0])
            c = lambda i: np.concatenate([g[i] for g in L]).astype("<f4"); F = np.concatenate(F).astype("<u4").ravel(); a = c(3); tris += len(F) // 3
            C = np.stack([a, a, a, c(5)], 1).astype("<f4")      # прозрачность цвета 0 — светится (плитки glow…)
            meshes.append({"name": nd, "primitives": [{"attributes": {"POSITION": arr(c(0), "VEC3", 5126, 34962, True), "NORMAL": arr(nz(c(1)).astype("<f4"), "VEC3", 5126, 34962), "TEXCOORD_0": arr((np.clip(c(2), 0, 1) * 65535 + .5).astype("<u2"), "VEC2", 5123, 34962, n=True), "COLOR_0": arr((np.clip(C, 0, 1) * 255 + .5).astype("u1"), "VEC4", 5121, 34962, n=True)}, "indices": arr(F, "SCALAR", 5125, 34963) if o > 65535 else arr(F.astype("<u2"), "SCALAR", 5123, 34963), "material": 0}]}); nn.append({"name": nd.replace(".", "_"), "mesh": len(meshes) - 1})
        im = []
        for a in (col, msk):
            f = io.BytesIO(); A8 = Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
            if s.jpg:      # картинки рядом с моделью, а не внутри: в папке нет двойных
                fn = s.name + ("_mask.jpg" if im else "_color.jpg"); (A8.resize((S // 2, S // 2), Image.BOX) if im else A8).save(os.path.join(os.path.dirname(path), fn), quality=90, subsampling=0); im.append({"uri": fn}); continue
            A8.save(f, "PNG", optimize=True); im.append({"bufferView": put(f.getvalue()), "mimeType": "image/png", "name": s.name + ("_mask" if im else "_color")})
        buf += b"\0" * (-len(buf) % 4)
        j = {"asset": {"version": "2.0", "generator": "tools/anime_gear"}, "scene": 0, "scenes": [{"nodes": list(range(len(nn)))}], "nodes": nn, "meshes": meshes, "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(buf)}], "images": im, "samplers": [{}], "textures": [{"source": 0, "sampler": 0}, {"source": 1, "sampler": 0}],
            "materials": [{"name": s.name, "doubleSided": True, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicRoughnessTexture": {"index": 1}}}]}
        d = json.dumps(j).encode(); d += b" " * (-len(d) % 4)
        open(path, "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(d) + len(buf)) + struct.pack("<II", len(d), 0x4E4F534A) + d + struct.pack("<II", len(buf), 0x004E4942) + buf)
        print(s.name, "tris", tris, "ppm", round(s.ppm), "KB", os.path.getsize(path) // 1024)

# ───── роспись ─────
STEEL, STEEL_D, STEEL_L = rgb("b4bac4"), rgb("454a5e"), rgb("f2f5f8")
def lines(t, polys, wd):      # маска тонких линий, координаты в мм
    k = 3; im = Image.new("L", (t.w * k, t.h * k)); d = ImageDraw.Draw(im); f = t.p / 1000 * k
    for p in polys: d.line([(x * f, y * f) for x, y in p], fill=255, width=max(int(round(wd * 1.45 * f)), 1), joint="curve")
    return np.asarray(im.resize((t.w, t.h), Image.LANCZOS)) / 255.0
def scroll(x, y, r, a0, dr=1, turns=1.4, n=40):        # завиток: стебель, свёрнутый в спираль
    q = np.linspace(0, 1, n); a = a0 + dr * q * turns * 2 * np.pi; R = r * (1 - q) ** 0.85 + r * 0.06; cx, cy = x - np.cos(a0) * R[0], y - np.sin(a0) * R[0]
    return list(zip(cx + np.cos(a) * R, cy + np.sin(a) * R))
def inlay(t, m, col=GOLD):     # золотая насечка: тёмный край и светлая середина
    s = max(t.p / 1000 * 0.35, 0.5); t.over(STEEL_D * 0.6, np.clip(gaussian_filter(m, s * 2.4) * 2.2 - m, 0, 1) * 0.8); t.over(col, m); t.over(rgb("fff0bd"), np.clip(np.roll(m, 1, 0) * 1.0 - np.roll(m, -1, 0), 0, 1) * 0.7)
def steel(motif=None, border=5.0, closed=False, base=STEEL, dark=0.32):
    def f(w, h, p):
        t = T(w, h, p, base); a = t.v / t.H
        t.mul(1.10 - dark * st(0.25, 1.0, a)); t.over(STEEL_L, 0.45 * np.exp(-((a - 0.18) / 0.10) ** 2)); t.over(base * np.array([0.74, 0.77, 0.90]), 0.35 * st(.55, 1, a))
        t.mul(1 + 0.022 * noise(h, w, 16, 16) + 0.014 * noise(h, w, 1.2, 14)); t.over(STEEL_L, np.clip(noise(h, w, 0.5, 8) - 2.3, 0, 1) * 0.5)
        e = t.e if closed else np.minimum(t.e, np.minimum(t.u, t.W - t.u))
        t.over(STEEL_D, 0.45 * (1 - st(0, border * 0.9, e))); t.m[..., 0] = 0.72; t.m[..., 1] = 1.0
        if border: t.line(e, border, 0.8, STEEL_D * 0.75); t.line(e, border + 1.0, 0.7, STEEL_L, 0.8)
        if motif: motif(t)
        return t.out()
    return f
def cloth_out(t, k): o = t.out(); return o[0], o[1], k * np.ones((t.h, t.w))
