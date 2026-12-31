"""Лепка гладких фигур: формы (SDF) → сетка → упрощение. Нужны numpy, scikit-image, fast-simplification."""
import numpy as np
from skimage.measure import marching_cubes
import fast_simplification as fs

V = lambda *a: np.array(a, float)

def ell(c, r):
    c, r = V(*c), V(*r)
    def f(p):
        q = (p - c) / r
        k0 = np.linalg.norm(q, axis=-1)
        k1 = np.linalg.norm(q / r, axis=-1) + 1e-9
        return k0 * (k0 - 1.0) / k1
    return f

def cone(a, b, ra, rb, flat=(1, 1, 1)):
    """капсула с разными концами; flat — сплющить по осям"""
    a, b, fl = V(*a), V(*b), V(*flat)
    def f(p):
        q = (p - a) / fl
        d = (b - a) / fl
        t = np.clip((q @ d) / (d @ d), 0, 1)
        return (np.linalg.norm(q - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)) * fl.min()
    return f

def tube(pts, rs, k=0.0, flat=(1, 1, 1)):
    return smin([cone(pts[i], pts[i + 1], rs[i], rs[i + 1], flat) for i in range(len(pts) - 1)], k)

def smin(fs_, k):
    def f(p):
        d = fs_[0](p)
        for g in fs_[1:]:
            e = g(p)
            if k <= 0:
                d = np.minimum(d, e)
            else:
                h = np.clip(0.5 + 0.5 * (e - d) / k, 0, 1)
                d = e * (1 - h) + d * h - k * h * (1 - h)
        return d
    return f

def smax(a, b, k=0.0):
    def f(p):
        x, y = a(p), b(p)
        if k <= 0:
            return np.maximum(x, y)
        h = np.clip(0.5 - 0.5 * (y - x) / k, 0, 1)
        return y * (1 - h) + x * h + k * h * (1 - h)
    return f

def sub(a, b, k=0.0):
    return smax(a, lambda p: -b(p), k)

def off(a, d):
    if callable(d):
        return lambda p: a(p) - d(p)
    return lambda p: a(p) - d

def mir(f):
    """вторая половина такая же: x → |x|"""
    def g(p):
        q = p.copy(); q[..., 0] = np.abs(q[..., 0]); return f(q)
    return g

def plane(n, d):
    n = V(*n); n = n / np.linalg.norm(n)
    return lambda p: p @ n - d

def grad(f, p, e=0.0025):
    g = np.stack([f(p + V(*o) * e) - f(p - V(*o) * e) for o in ((1, 0, 0), (0, 1, 0), (0, 0, 1))], -1)
    return g / (np.linalg.norm(g, axis=-1, keepdims=True) + 1e-12)

def mesh(f, lo, hi, step, tris=None, ne=0.0025):
    lo, hi = V(*lo), V(*hi)
    n = np.ceil((hi - lo) / step).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * step for i in range(3)]
    P = np.stack(np.meshgrid(*ax, indexing='ij'), -1)
    d = f(P.reshape(-1, 3)).reshape(P.shape[:3])
    v, t, _, _ = marching_cubes(d, 0.0, spacing=(step,) * 3)
    v = v + lo
    # поставить точки ровно на форму
    for _ in range(2):
        v = v - grad(f, v) * np.clip(f(v), -step, step)[:, None]
    if tris and len(t) > tris:
        v, t = fs.simplify(v.astype(np.float32), t.astype(np.int32), target_count=tris, agg=4)
        v = v.astype(float)
        v = v - grad(f, v) * np.clip(f(v), -step, step)[:, None]
    nn = grad(f, v, ne)
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    g = np.cross(b - a, c - a)
    if (np.einsum('ij,ij->i', g, nn[t[:, 0]]) < 0).mean() > 0.5:
        t = t[:, ::-1]
    return v, nn, t.astype(int)       # обход — против часовой стрелки снаружи

def cast(f, o, d, far=0.5):
    """от far внутрь к точке o: где поверхность. o, d — (n,3); ответ — расстояние от o"""
    r = np.full(len(o), far)
    for _ in range(60):
        r = np.maximum(r - f(o + d * r[:, None]) * 0.8, 0.0)
    return r

def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)
