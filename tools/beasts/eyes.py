"""Глаз-точка: гладкий тёмный овал с одним бликом. Ложится по форме головы, края ровные. Без радужки, век и ресниц.
c — точка на поверхности, n — куда смотрит, r — полуширина, ry — во сколько раз выше, slope — наклон"""
from sculpt import *
def frame(q, s, c, n, r, ry, slope):
    n = V(s * n[0], n[1], n[2]); n /= np.linalg.norm(n); u = np.cross(V(0, 1, 0), n); u /= np.linalg.norm(u); v = np.cross(n, u); a = slope * s; u, v = u * np.cos(a) + v * np.sin(a), v * np.cos(a) - u * np.sin(a); o = q - V(s * c[0], c[1], c[2]); return o @ u / r, o @ v / (r * ry), o @ n / r
def look(b, c, n, r, ry=1.3, slope=0.0, dark="17110f", warm="6b4030", glow=0.0):
    D = rgb(dark); e = 1.2 / (b.ppm * r)
    for s in (-1, 1):
        U, W, N = frame(b.p, s, c, n, r, ry, slope); q = np.hypot(U, W); near = (np.abs(N) < 1.4) * (b.n @ V(s * n[0], n[1], n[2]) > -.2)
        if getattr(b, 'shut', False): b.over(D, near * (np.abs(U) < 1.05) * (1 - st(.13 - e, .13 + e, np.abs(W + .22 - .40 * U * U)))); continue
        i = near * (1 - st(1 - e, 1 + e, q)); g = mix(np.ones_like(b.c) * D, rgb(warm), .35 * st(-.15, -.85, W) * st(1.05, .75, q)); g = mix(g, np.ones(3), 1 - st(.27, .27 + 2 * e, np.hypot(U + .30, (W - .40) * 1.15)))
        b.c = mix(b.c, g, i); b.g = b.g * (1 - i); b.body *= 1 - i; b.lit = np.maximum(b.lit * (1 - i), glow * i)
def blush(b, x, y, r, fr, col="f0808a", k=.42):          # мягкий румянец без края
    for s in (-1, 1): b.over(rgb(col), k * np.exp(-(((b.p[:, 0] - s * x) / r) ** 2 + ((b.p[:, 1] - y) / (r * .7)) ** 2)) * fr)
