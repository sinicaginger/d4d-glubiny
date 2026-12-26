#!/usr/bin/env python3
"""Картинки реалистичного вида: sprites/real/*.png (листья, иголки, цветы, пряди, кора; доски, кладка, штукатурка, черепица).
Запуск из корня проекта: python3 tools/real_textures.py (нужны numpy и Pillow).
Листва серая: цвет ей даёт порода дерева (leaf, leaf2), 0.5 — ровно этот цвет. Свои картинки можно положить вместо
этих или выбрать в config/real_look.tres."""
import os
import numpy as np
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "sprites", "real")
K = 3   # рисуем крупнее и уменьшаем — края ровные


def fbm(n, base, octaves, gain=0.5, sx=1.0, sy=1.0, seed=0):
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.normal(size=(n, n)))
    fy = np.fft.fftfreq(n) * n * sy
    fx = np.fft.fftfreq(n) * n * sx
    d = np.sqrt(fx[None, :] ** 2 + fy[:, None] ** 2)
    amp = np.zeros_like(d)
    for o in range(octaves):
        c = base * 2 ** o
        amp += gain ** o * np.exp(-((d - c) / (c * 0.5)) ** 2) / c
    v = np.real(np.fft.ifft2(f * amp))
    v -= v.mean()
    return v / v.std()


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def save(name, a):
    Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))


class Sheet:
    """Лист с прозрачным фоном: рисуем в K раз крупнее."""

    def __init__(self, w, h, seed):
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w * K, h * K), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)
        self.r = np.random.default_rng(seed)

    def poly(self, pts, c):
        self.d.polygon([(x * K, y * K) for x, y in pts], fill=c)

    def line(self, a, b, wd, c):
        self.d.line([a[0] * K, a[1] * K, b[0] * K, b[1] * K], fill=c, width=max(1, int(wd * K)))

    def done(self, name):
        a = np.asarray(self.im.resize((self.w, self.h), Image.BOX).convert("RGBA"), dtype=np.float64) / 255
        big = np.asarray(self.im, dtype=np.float64) / 255
        al = big[..., 3:]
        mean = (big[..., :3] * al).sum((0, 1)) / al.sum()
        # цвет уменьшаем с учётом прозрачности: у края листа не будет тёмной каймы
        q = big[..., :3] * al + mean * (1 - al)
        q = q.reshape(self.h, K, self.w, K, 3).mean((1, 3))
        q *= 0.5 / mean.mean()
        a = np.concatenate([q, a[..., 3:]], 2)
        save(name, a)
        print(name, "закрыто листвой", round(float((a[..., 3] > 0.5).mean()), 2))


def g(v, warm=0.0):
    v = float(np.clip(v, 0.05, 1))
    return tuple(int(np.clip(x, 0, 1) * 255) for x in (v * (1 + warm), v * (1 + warm * 0.35), v * (1 - warm))) + (255,)


def leaf(s, p, a, ln, wd, v, warm):
    """Лист: две половинки разной яркости, жилка."""
    d = np.array([np.cos(a), np.sin(a)])
    q = np.array([-d[1], d[0]])
    prof = [(0, 0), (0.15, 0.55), (0.38, 1), (0.62, 0.82), (0.84, 0.4), (1, 0)]
    curl = s.r.normal(0, 0.12)
    ax = [p + d * ln * t + q * ln * curl * t * t for t, _ in prof]
    for side, k in ((1, 1.0), (-1, 0.88)):
        pts = [tuple(x) for x in ax] + [tuple(ax[i] + q * side * wd * 0.5 * prof[i][1]) for i in range(len(prof) - 1, -1, -1)]
        s.poly(pts, g(v * k, warm))
    for i in range(len(ax) - 1):
        s.line(ax[i], ax[i + 1], 0.8, g(v * 1.25, warm))


def sprig(name, n, count, ln, wd, seed):
    """Ветка с листьями во весь лист: веточки расходятся от середины, листья сидят на них. Снизу тёмные, сверху светлые."""
    s = Sheet(n, n, seed)
    c = np.array([n / 2, n / 2])
    tips = []
    for i in range(9):
        a = i / 9 * 2 * np.pi + s.r.normal(0, 0.15)
        p = c.copy()
        for j in range(9):
            a += s.r.normal(0, 0.16)
            q = p + np.array([np.cos(a), np.sin(a)]) * n * 0.052
            s.line(p, q, 2.2 - j * 0.2, (70, 56, 44, 255))
            tips.append((q, a, j))
            p = q
            if j in (2, 4, 6):           # развилки, чтобы между веточками не было дыр
                b, f = a + s.r.choice([-1, 1]) * s.r.uniform(0.5, 0.9), q
                for m in range(7 - j // 2 * 2 + 2):
                    b += s.r.normal(0, 0.12)
                    e = f + np.array([np.cos(b), np.sin(b)]) * n * 0.045
                    s.line(f, e, 1.3, (70, 56, 44, 255))
                    tips.append((e, b, j + 1))
                    f = e
    for i in range(count):
        t = i / count
        p, a, j = tips[s.r.integers(len(tips))]
        if s.r.random() < j * 0.03:
            continue
        l = ln * s.r.uniform(0.7, 1.15)
        a2 = a + s.r.choice([-1, 1]) * s.r.uniform(0.25, 1.25)
        e = p + np.array([np.cos(a2), np.sin(a2)]) * l
        if np.hypot(*(e - c)) > n * 0.488:
            continue
        leaf(s, p + s.r.normal(0, 4, 2), a2, l, wd * s.r.uniform(0.8, 1.15), 0.36 + 0.36 * t + s.r.normal(0, 0.04), s.r.normal(0.03, 0.06))
    s.done(name)


def blossom():
    n = 512
    s = Sheet(n, n, 5)
    c = np.array([n / 2, n / 2])
    pts = []
    for i in range(8):
        a = i / 8 * 2 * np.pi + s.r.normal(0, 0.2)
        p = c.copy()
        for j in range(8):
            a += s.r.normal(0, 0.2)
            q = p + np.array([np.cos(a), np.sin(a)]) * n * 0.052
            s.line(p, q, 3 - j * 0.25, (84, 60, 56, 255))
            pts.append(q)
            p = q
            if j in (2, 4):
                b, f = a + s.r.choice([-1, 1]) * 0.7, q
                for _ in range(5):
                    b += s.r.normal(0, 0.15)
                    e = f + np.array([np.cos(b), np.sin(b)]) * n * 0.05
                    s.line(f, e, 1.5, (84, 60, 56, 255))
                    pts.append(e)
                    f = e
    m = 420
    for i in range(m):
        p = pts[s.r.integers(len(pts))] + s.r.normal(0, 17, 2)
        r = s.r.uniform(13, 20)
        if np.hypot(*(p - c)) > n * 0.488 - r:
            continue
        v = 0.55 + 0.4 * i / m + s.r.normal(0, 0.03)
        a0 = s.r.uniform(0, 7)
        sq = s.r.uniform(0.6, 1)      # цветок повёрнут боком
        tl = s.r.uniform(0, 7)
        for k in range(5):
            a = a0 + k * 2 * np.pi / 5
            e = []
            for t, w in [(0.1, 0), (0.45, 0.5), (0.8, 0.52), (1.0, 0.26), (0.9, 0), (1.0, -0.26), (0.8, -0.52), (0.45, -0.5)]:
                x = np.array([np.cos(a) * t - np.sin(a) * w * 0.85, np.sin(a) * t + np.cos(a) * w * 0.85]) * r
                y = np.array([x[0], x[1] * sq])
                e.append(tuple(p + np.array([np.cos(tl) * y[0] - np.sin(tl) * y[1], np.sin(tl) * y[0] + np.cos(tl) * y[1]])))
            s.poly(e, g(v * (0.9 + 0.1 * (k % 2)), 0.0))
        s.d.ellipse([(p[0] - 3) * K, (p[1] - 3) * K, (p[0] + 3) * K, (p[1] + 3) * K], fill=g(v * 0.72, 0.15))
    s.done("blossom")


def needles():
    """Еловая лапа: растёт снизу вверх, основание — внизу картинки."""
    w, h = 512, 512
    s = Sheet(w, h, 7)

    def twig(p, a, ln, nl, dep):
        n = max(3, int(ln / 5))
        for i in range(n):
            t = i / n
            a += s.r.normal(0, 0.02)
            q = p + np.array([np.cos(a), np.sin(a)]) * ln / n
            s.line(p, q, 2.4 * (1 - t) + 0.8, (78, 60, 44, 255))
            for k in range(5):
                for sd in (-1, 1):
                    b = a + sd * s.r.uniform(0.5, 1.05)
                    l = nl * s.r.uniform(0.75, 1.1) * (1 - 0.45 * t ** 3)
                    o = p + (q - p) * s.r.random()
                    s.line(o, o + np.array([np.cos(b), np.sin(b)]) * l, 1.6, g(0.34 + 0.3 * t + 0.1 * dep + s.r.normal(0, 0.07), s.r.normal(0, 0.05)))
            p = q
        for k in range(8):
            b = a + s.r.normal(0, 0.4)
            s.line(p, p + np.array([np.cos(b), np.sin(b)]) * nl * 0.8, 1.6, g(0.75, 0.03))

    up = -np.pi / 2
    for i in range(22):
        t = i / 21
        y = h * (0.97 - 0.80 * t)
        ln = w * 0.46 * (1 - t) ** 0.75 * (0.45 + 0.55 * min(1, t * 5 + 0.35)) + 14
        for sd in (-1, 1):
            twig(np.array([w / 2, y + s.r.normal(0, 4)]), up + sd * (0.98 - 0.25 * t + s.r.normal(0, 0.05)), ln * s.r.uniform(0.85, 1.05), 17, 0)
    twig(np.array([w / 2, h - 1.0]), up, h * 0.93, 18, 1)
    s.done("needles")


def strand():
    """Прядь ивы: свисает сверху вниз, верх картинки — у ветки."""
    w, h = 128, 512
    s = Sheet(w, h, 9)
    for k in range(3):
        p = np.array([w * (0.3 + 0.2 * k), 2.0])
        a = np.pi / 2
        n = 46 - k * 5
        for i in range(n):
            a += s.r.normal(0, 0.05) + (np.pi / 2 - a) * 0.15
            q = p + np.array([np.cos(a), np.sin(a)]) * h * 0.021
            s.line(p, q, 1.6, (92, 84, 50, 255))
            sd = 1 if i % 2 else -1
            leaf(s, q, a + sd * s.r.uniform(0.25, 0.6), s.r.uniform(26, 38), 7.0, 0.42 + 0.3 * i / n + s.r.normal(0, 0.06), s.r.normal(0.03, 0.05))
            p = q
    s.done("strand")


def normal(h, k):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    v = np.stack([-dx, dy, np.ones_like(h)], 2)
    return v / np.linalg.norm(v, axis=2, keepdims=True) * 0.5 + 0.5


def bark():
    n = 512
    warp = fbm(n, 3, 4, sy=1.5, seed=3)
    a = np.abs(fbm(n, 9, 2, sy=4.5, seed=1) + 0.25 * warp)      # вытянутые вверх гребни
    b = np.abs(fbm(n, 16, 2, sy=2.6, seed=2))
    ridge = smooth(-0.15, 0.8, a) * (0.85 + 0.15 * smooth(0.02, 0.6, b))
    fine = fbm(n, 40, 3, sy=2.0, seed=4)
    h = ridge + 0.07 * fine
    v = 0.26 + 0.34 * ridge + 0.05 * fine + 0.03 * warp
    warm = 0.04 + 0.02 * fbm(n, 5, 3, seed=6)
    c = np.stack([v * (1 + warm), v, v * (1 - warm)], 2)
    save("bark", c * 0.5 / c.mean())
    save("bark_n", normal(h, 3.0))


def birch():
    n = 512
    r = np.random.default_rng(12)
    base = 0.5 + 0.018 * fbm(n, 6, 4, sx=0.35, seed=5) + 0.012 * fbm(n, 50, 2, sx=0.25, seed=8)
    k = np.zeros((n, n))
    y, x = np.mgrid[0:n, 0:n]
    ed = fbm(n, 30, 3, seed=9)
    for i in range(150):                    # чечевички — короткие тёмные чёрточки поперёк ствола
        big = i < 9
        cx, cy = r.uniform(0, n, 2)
        rx = r.uniform(40, 75) if big else r.uniform(5, 34)
        ry = r.uniform(9, 20) if big else r.uniform(1.0, 2.8)
        dx = (x - cx + n / 2) % n - n / 2
        dy = (y - cy + n / 2) % n - n / 2
        d = np.sqrt((dx / rx) ** 2 + (dy / ry) ** 2) + ed * 0.12
        k = np.maximum(k, 1 - smooth(0.75, 1.05, d))
    v = base * (1 - 0.8 * k)
    save("birch", np.stack([v * 1.01, v, v * 0.985], 2))
    save("birch_n", normal(base * 2 - k * 0.5, 1.5))


def planks():
    """Восемь досок, волокна вдоль картинки (по U)."""
    n, k = 512, 8
    r = np.random.default_rng(11)
    grain = fbm(n, 5, 5, gain=0.75, sx=9.0, seed=12)      # вытянуты вдоль доски
    fine = fbm(n, 40, 2, sx=14.0, seed=13)
    y = np.arange(n)
    w = n // k
    h = np.zeros((n, n))
    c = np.zeros((n, n))
    for i in range(k):
        s = slice(i * w, (i + 1) * w)
        g1 = np.roll(grain[s], r.integers(n), 1)
        t = (y[s] - i * w + 0.5) / w
        edge = smooth(0.0, 0.05, t) * smooth(0.0, 0.05, 1 - t)
        tone = r.uniform(0.82, 1.15)
        cut = r.integers(n)                               # стык двух досок
        x = np.abs((np.arange(n) - cut + n // 2) % n - n // 2)
        joint = smooth(1.0, 4.0, x)[None, :]
        e = edge[:, None] * (0.25 + 0.75 * joint)
        h[s] = e * (1.0 + 0.10 * g1 + 0.05 * fine[s])
        c[s] = tone * (0.35 + 0.65 * e) * (1 + 0.13 * g1 + 0.07 * fine[s])
    save("planks", np.stack([c * 1.02, c, c * 0.96], 2) * 0.5 / c.mean())
    save("planks_n", normal(h, 2.2))


def masonry():
    """Кладка: ряды камней разной длины со швами."""
    n, rows = 512, 8
    r = np.random.default_rng(21)
    wob = fbm(n, 5, 3, seed=22) * 3.0
    wob2 = fbm(n, 5, 3, seed=23) * 3.0
    yy, xx = np.mgrid[0:n, 0:n].astype(float)
    py = (yy + wob) % n
    row = (py // (n / rows)).astype(int) % rows
    ty = (py % (n / rows)) / (n / rows)
    h = np.zeros((n, n))
    c = np.zeros((n, n))
    for i in range(rows):
        m = row == i
        cuts = np.cumsum(r.uniform(0.7, 1.4, 6))
        cuts = (cuts / cuts[-1] * n + r.uniform(0, n)) % n
        cuts.sort()
        px = (xx + wob2) % n
        idx = np.searchsorted(cuts, px) % 6
        a = cuts[(idx - 1) % 6]
        b = cuts[idx]
        ln = (b - a) % n
        d = np.minimum((px - a) % n, (b - px) % n) / (n / rows)
        e = np.minimum(d, np.minimum(ty, 1 - ty))
        body = smooth(0.03, 0.17, e)
        tone = r.uniform(0.75, 1.2, 6)[idx]
        h[m] = body[m]
        c[m] = (0.62 + (tone - 0.62) * smooth(0.02, 0.09, e))[m]
    rough = fbm(n, 12, 4, gain=0.7, seed=24)
    c = c * (1 + 0.09 * rough)
    save("masonry", np.stack([c * 1.01, c, c * 0.98], 2) * 0.5 / c.mean())
    save("masonry_n", normal(h + 0.10 * rough, 4.0))


def plaster():
    n = 512
    a = fbm(n, 3, 6, gain=0.8, seed=31)
    b = fbm(n, 30, 3, seed=32)
    crack = 1 - smooth(0.0, 0.05, np.abs(fbm(n, 4, 4, gain=0.7, seed=33)))
    crack *= smooth(0.7, 1.6, fbm(n, 2, 2, seed=34))       # трещины только местами
    c = 1 + 0.05 * a + 0.03 * b - 0.3 * crack
    save("plaster", np.stack([c, c, c * 0.985], 2) * 0.5 / c.mean())
    save("plaster_n", normal(0.25 * a + 0.12 * b - 0.4 * crack, 1.6))


def tiles():
    """Черепица: ряды со сдвигом на полплитки, нижний край плиток круглый и лежит на следующем ряду."""
    n, rows, cols = 512, 8, 8
    r = np.random.default_rng(41)
    tone = r.uniform(0.78, 1.18, (rows, cols))
    rh, cw = n / rows, n / cols
    yy, xx = np.mgrid[0:n, 0:n].astype(float)
    h = np.zeros((n, n))
    c = np.zeros((n, n))
    done = np.zeros((n, n), bool)
    base = np.floor(yy / rh).astype(int)
    # каждая плитка заходит вниз на 0.35 ряда поверх следующего: сначала смотрим плитку ряда выше
    for back in (1, 0):
        q = base - back
        ox = (q % 2) * 0.5
        u = xx / cw + ox
        j = np.floor(u).astype(int)
        fx = u - j - 0.5
        v = yy / rh - q                                    # 0 — верх плитки, 1.35 — низ
        low = 1.35 - 0.42 * (1 - np.sqrt(np.clip(1 - (fx / 0.5) ** 2, 0, 1)))
        inside = (v < low) & ~done
        gap = np.minimum(low - v, (0.5 - np.abs(fx)) * cw / rh)
        e = smooth(0.0, 0.07, gap)
        hh = (0.35 + 0.65 * v / 1.35) * (0.5 + 0.5 * e) + 0.12 * np.cos(fx * np.pi)
        cc = tone[q % rows, j % cols] * (0.4 + 0.6 * e) * (0.8 + 0.2 * v / 1.35)
        h = np.where(inside, hh, h)
        c = np.where(inside, cc, c)
        done |= inside
        if back == 1:
            # тень под краем плитки, которая лежит сверху
            under = smooth(0.0, 0.22, v - low)
    c = c * np.where(under > 0, 0.55 + 0.45 * under, 1)
    rough = fbm(n, 14, 4, gain=0.7, seed=42)
    c = c * (1 + 0.08 * rough)
    save("tiles", np.stack([c * 1.01, c, c * 0.98], 2) * 0.5 / c.mean())
    save("tiles_n", normal(h + 0.03 * rough, 5.0))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    sprig("leaves", 512, 900, 50, 27, 1)
    sprig("leaves_small", 512, 1900, 31, 20, 2)
    blossom()
    needles()
    strand()
    bark()
    birch()
    planks()
    masonry()
    plaster()
    tiles()
