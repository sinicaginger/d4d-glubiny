"""Объёмный глаз: шар в глазнице, верхнее и нижнее веко из той же шкуры, тень под веком. Не рисунок на морде.
orb — лепит (после шкуры), look — красит. c — точка на поверхности, n — куда смотрит, r — радиус, up/low — край век в долях радиуса"""
from sculpt import *
def frame(q, s, c, n, r, ry, sink, slope):
    n = V(s * n[0], n[1], n[2]); n /= np.linalg.norm(n); u = np.cross(V(0, 1, 0), n); u /= np.linalg.norm(u); v = np.cross(n, u); o = q - V(s * c[0], c[1], c[2]) + n * r * sink; U, W, N = o @ u / r, o @ v / (r * ry), o @ n / r
    return U, W, N, np.sqrt(U * U + W * W + N * N + 1e-9), W - slope * U * s
def orb(m, p, c, n, r, ry=1.0, sink=.5, up=.45, low=-.75, slope=0.0, fur="fur", lid=.15):
    for s in (-1, 1):
        U, W, N, R, T = frame(p, s, c, n, r, ry, sink, slope); m.d = smax(m.d, -(R - 1.10) * r * .9, .22 * r); m.add("eye", (R - 1) * r * .9)
        T = T - .22 * (1 - np.minimum(U * U, 1.5)) ; f = -N * r - .1 * r
        m.add(fur, smax(smax((R - 1 - lid) * r * .9, (up - .22 - T) * r * .8, .08 * r), f, .1 * r), .20 * r); T2 = W + .20 * (1 - np.minimum(U * U, 1.5)); m.add(fur, smax(smax((R - 1 - lid * .8) * r * .9, (T2 - low - .20) * r * .8, .08 * r), f, .1 * r), .20 * r)
def look(b, c, n, r, iris, ry=1.0, sink=.5, up=.45, slope=0.0, dark="150e12", lidc=None, glow=0.0, pupil=.50, low=1.0, rim=.45):
    e = b.on("eye"); D = rgb(dark); I = rgb(iris)
    for s in (-1, 1):
        U, W, N, R, T = frame(b.p, s, c, n, r, ry, sink, slope); near = (R < 1.6) * (N > -.2); i = e * near
        b.over(D, rim * st(1.20, 1.07, R) * near * (1 - i) * (.25 + .75 * st(-.1, .5, W)))            # тёмная кромка век
        if getattr(b, 'shut', False): L = rgb(lidc or "8a7a70"); b.over(L, i); b.over(D, i * (1 - st(.07, .15, np.abs(W + .34 - .22 * U * U)))); b.g[i > 0] = 0; b.body[i > 0] = 0; continue
        q = np.hypot(U, W) / .86; g = mix(np.ones_like(b.c) * I * .30, I * .85, st(.45, -.55, W)); g = mix(g, I + (1 - I) * .35, .75 * st(-.15, -.62, W) * st(.35, .6, q) * low)
        g = mix(g, D, st(pupil + .16, pupil - .10, q)); g = mix(g, D, st(.86, 1.02, q)); g = mix(g, D, .75 * st(up - .40, up + .05, T - .22 * (1 - np.minimum(U * U, 1))))          # зрачок, край, тень века
        g = mix(g, np.ones(3), .95 * st(.20, .13, np.hypot(U + .26, W - .20))); g = mix(g, np.ones(3), .40 * st(.13, .05, np.hypot(U - .30, W + .36)))
        b.c = mix(b.c, g, i); b.g[i > 0] = .30; b.body[i > 0] = 0; b.lit = np.maximum(b.lit * (1 - i), glow * i)
def blush(b, x, y, r, fr, col="f0808a", k=.42):          # мягкий румянец без края
    for s in (-1, 1): b.over(rgb(col), k * np.exp(-(((b.p[:, 0] - s * x) / r) ** 2 + ((b.p[:, 1] - y) / (r * .7)) ** 2)) * fr)
