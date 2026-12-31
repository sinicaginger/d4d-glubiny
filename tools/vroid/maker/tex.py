# Краски для «Собрать своего»: не цвет, а доли — сколько тени (R), светлого (G) и блика (B); цвет даёт игра. python tex.py итог/
import sys, os, numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "heroes"))
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d
OUT = sys.argv[1]
def mix(a, b, k): k = np.asarray(k)[..., None] if np.ndim(k) else k; return a * (1 - k) + b * k
def st(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
D, L, S, O = np.array([1., 0, 0]), np.array([0, 1., 0]), np.array([0, 0, 1.]), np.zeros(3)
def save(nm, g, a=None): g = np.clip(g, 0, 1); a = np.ones(g.shape[:2]) if a is None else a; Image.fromarray((np.dstack([g, a]) * 255 + .5).astype(np.uint8)).save(f"{OUT}/{nm}.tex", "WEBP", quality=92, method=6, exact=True)
def hair(line=.45, ring_=(.62, .042), seed=3):      # четыре полосы прядей, как у готовых героев (kit.hair_pic)
    h = w = 1024; R = np.random.RandomState(seed); y = (np.arange(h) / h)[:, None].repeat(w, 1); xx = (np.arange(w) / w)[None].repeat(h, 0); u = (xx * 4) % 1; t = y
    g = mix(D * .55, O, st(0., .32, t)[..., None].repeat(1, 2)[..., 0]); g = mix(g, L, st(.45, .85, t) * .45); c = np.abs(u * 2 - 1); g = mix(g, D, st(.55, 1., c) * .60)
    def streak(sx, sy): f = gaussian_filter1d(gaussian_filter1d(R.rand(h, w), sx, axis=1, mode='wrap'), sy, axis=0, mode='wrap'); f -= f.mean(); return f / f.std()
    a, b, d = streak(1.4, 120), streak(7, 170), streak(3., 90); wob = streak(20, 60) * .010
    g = mix(g, D, np.clip(-(.5 * a + .9 * b) * .09, 0, .3)); g = mix(g, L, np.clip((.5 * a + .9 * b) * .10, 0, .3)); g = mix(g, D, np.clip(b - .55, 0, 1) * .55); ln = np.zeros((h, w))
    for q in range(4):
        for k in range(9): x0 = .10 + .80 * (k + R.rand() * .7) / 9; x = .5 + (x0 - .5) * (1 - .55 * st(.3, 1, t[:, 0])) + .012 * np.sin(t[:, 0] * (5 + 4 * R.rand()) + R.rand() * 6); a0, a1 = R.rand() * .3, .55 + R.rand() * .45; wd = .010 + .012 * R.rand(); e = np.abs(u - x[:, None]) * (np.floor(xx * 4) == q) + 9 * (np.floor(xx * 4) != q); ln = np.maximum(ln, (1 - st(wd * .4, wd, e)) * st(a0, a0 + .12, t) * (1 - st(a1 - .15, a1, t)) * (.5 + .5 * R.rand()))
    g = mix(g, D, ln * line); g = mix(g, L, np.clip(np.roll(ln, 9, axis=1) - ln, 0, 1) * line * .55)
    sh = np.exp(-(((1 - t) - ring_[0] - wob + .035 * (1 - c) - .035) / ring_[1]) ** 4) * st(1., .35, c); g = mix(g, S, np.clip(sh * (.40 + .30 * d), 0, .70)); save("hair", g)
def eyes():      # радужка: место и размер — как у основы (два глаза на картинке 1024x512), рисунок свой
    H, W = 1024, 2048; yy, xx = np.mgrid[0:H, 0:W].astype(float)
    for kind in ("clear", "deep", "star", "cat", "ring"):
        g = np.zeros((H, W, 3)); al = np.zeros((H, W))
        for sg, cx in ((-1, EX[0]), (1, EX[1])):
            u = (xx - cx * 2) / (RX * 2); v = (yy - EY * 2) / (RY * 2); r = np.hypot(u, v); th = np.arctan2(u, v); on = 1 - st(.985, 1.0, r); m = np.abs(xx - cx * 2) < 250; R = np.random.RandomState(7)
            fib = sum(np.sin(th * k + R.rand() * 6) * a for k, a in ((23, .5), (37, .35), (61, .25))); q = np.zeros((H, W, 3)); up = st(.35, -.75, v)      # верх тёмный — тень века
            q = mix(q, L, st(.05, .85, v) * st(1.05, .55, r) * .85); q = mix(q, L, np.clip(fib * .20, 0, .3) * st(.30, .55, r) * st(1., .75, r) * st(-.2, .4, v)); q = mix(q, D, np.clip(-fib * .22, 0, .3) * st(.30, .6, r))
            q = mix(q, D, up * .85); q = mix(q, D, st(.80, .97, r) * .95)
            if kind == "cat": pr = np.hypot(u / .16, v / .62); q = mix(q, D, 1 - st(.85, 1.05, pr)); q = mix(q, L, np.exp(-((pr - 1.18) / .12) ** 2) * .5 * st(-.3, .4, v))
            elif kind == "ring": q = mix(q, D, 1 - st(.30, .34, r)); q = mix(q, L, np.exp(-((r - .52) / .045) ** 2) * .8); q = mix(q, D, np.exp(-((r - .64) / .03) ** 2) * .6)
            elif kind == "deep": q = mix(q, D, (1 - st(.40, .62, np.hypot(u, v + .05))) * .92)
            else: q = mix(q, D, 1 - st(.28, .36, np.hypot(u, (v + .02) * .92))); q = mix(q, L, np.exp(-((r - .44) / .06) ** 2) * .35 * st(-.2, .3, v))
            q = mix(q, L, np.exp(-(np.hypot(u / .60, (v - .62) / .24)) ** 2.5) * .75)      # свет снизу
            def spot(x, y, a, b, k=1.): return (1 - st(.80, 1.1, np.hypot((u - x) / a, (v - y) / b))) * k
            def spark(x, y, z): return 1 - st(z * .75, z * 1.1, (np.abs(u - x) ** .5 + np.abs(v - y) ** .5) ** 2)
            q = mix(q, S, spot(-.30, -.38, .20, .17)); q = mix(q, S, spot(.36, .34, .085, .075, .85))
            if kind == "star":
                for x, y, z in ((-.30, .38, .26), (.42, -.08, .20), (.08, .66, .20)): q = mix(q, S, spark(x, y, z))
            if kind == "deep": q = mix(q, S, spot(.12, .56, .30, .07, .45))
            g[m] = q[m]; al = np.maximum(al, on * m)
        save("iris_" + kind, g, al)
def iris_box(p):
    a = np.asarray(Image.open(p).convert("RGBA"))[..., 3] > 128; h, w = a.shape; o = []
    for q in (a[:, :w // 2], a[:, w // 2:]): ys, xs = np.where(q); o.append((xs.min(), xs.max(), ys.min(), ys.max()))
    return o, w
hair()
bx, w_ = iris_box(sys.argv[2]); print(bx, w_); EX = [(bx[0][0] + bx[0][1]) / 2, w_ / 2 + (bx[1][0] + bx[1][1]) / 2]; RX = (bx[0][1] - bx[0][0]) / 2 + .5; EY = (bx[0][2] + bx[0][3]) / 2; RY = (bx[0][3] - bx[0][2]) / 2 + .5
eyes()
