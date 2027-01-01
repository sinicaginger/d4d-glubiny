#!/usr/bin/env python3
"""Картинки листвы и украшений для сказочных деревьев (scripts/common/fairy_mesh.gd). Всё нарисовано здесь, чужих картинок нет.
Листва: R — тон (серый 128 — ровно цвет дерева, светлее и темнее — светлые и тёмные листья), прозрачность — форма.
Украшения (d_*.png) — в своих цветах. Запуск: python3 tools/fairy/leaves.py (нужны numpy и pillow)."""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "sprites", "fairy")
S, K = 512, 3          # сторона картинки, запас на сглаживание

def bez(p, n=14):
    out = []
    for i in range(0, len(p) - 1, 3):
        a, b, c, d = p[i:i + 4]
        for k in range(n):
            t = k / n; u = 1 - t
            out.append(tuple(u*u*u*a[j] + 3*u*u*t*b[j] + 3*u*t*t*c[j] + t*t*t*d[j] for j in (0, 1)))
    return out
def mirror(right):     # правая половина снизу вверх → весь лист
    return right + [(-x, y) for x, y in reversed(right)]
# формы: основание в (0,0), кончик в (0,1)
def star(n, r, p0=0.0):
    pts = []
    for i in range(n * 2):
        a = math.pi * i / n + p0
        k = 0.5 if i % 2 == 0 else r
        pts.append((math.sin(a) * k, 0.5 - math.cos(a) * k))
    return pts
FORMS = {
    "round": mirror(bez([(0, 0), (.30, .05), (.44, .30), (.42, .55), (.40, .82), (.18, .97), (0, 1)])),
    "sharp": mirror(bez([(0, 0), (.16, .10), (.27, .30), (.24, .50), (.21, .72), (.07, .86), (0, 1.05)])),
    "heart": mirror(bez([(0, .12), (.10, -.06), (.44, -.04), (.47, .28), (.48, .58), (.14, .78), (0, 1.02)])),
    "gingko": mirror(bez([(0, 0), (.03, .20), (.10, .38), (.50, .62), (.52, .84), (.30, 1.0), (.06, .93), (.04, .90), (.02, .82), (0, .74)])),
    "petal": mirror(bez([(0, 0), (.20, .12), (.40, .45), (.36, .72), (.33, .95), (.12, 1.02), (0, .88)])),
}
def maple():
    r = [(0, 0), (.05, .16), (.27, .06), (.24, .20), (.52, .27), (.40, .38), (.52, .60), (.33, .56), (.29, .66), (.17, .56), (.21, .80), (.12, .77), (0, 1.05)]
    return mirror(r)
FORMS["maple"] = maple()

def put(p, x, y, size, ang, wide=1.0):
    c, s = math.cos(ang), math.sin(ang)
    return [((x + (px*wide*c - py*s) * size) * K, (y - (px*wide*s + py*c) * size) * K) for px, py in p]

def tone(v):
    v = max(0, min(255, int(v)))
    return (v, v, v, 255)

def leaf(d, form, x, y, size, ang, v, vein=True, wide=1.0):
    f = FORMS[form]
    d.polygon(put(f, x, y, size, ang, wide), fill=tone(v))
    half = [(max(px, 0), py) for px, py in f[:len(f) // 2 + 1]]
    d.polygon(put(half + [(0, 0)], x, y, size, ang, wide), fill=tone(v - 13))      # одна половина листа темнее — видно, что он согнут
    if vein:
        d.line(put([(0, .06), (0, .84)], x, y, size, ang, wide), fill=tone(v + 24), width=max(2, int(size * .022 * K)))

def fresh():
    im = Image.new("RGBA", (S*K, S*K), (128, 128, 128, 0))
    return im, ImageDraw.Draw(im)
def done(im, name, grow=True):
    im = im.resize((S, S), Image.LANCZOS)
    if grow:                                                     # цвет под прозрачным — как у края, чтобы вдали не было каймы
        a = im.getchannel("A")
        base = im.copy()
        for r in (2, 4, 8, 16, 32):
            b = im.filter(ImageFilter.GaussianBlur(r))
            pr = b.load(); q = base.load(); al = a.load()
            for yy in range(S):
                for xx in range(S):
                    if al[xx, yy] < 8 and q[xx, yy][3] == 0 and pr[xx, yy][3] > 6:
                        q[xx, yy] = pr[xx, yy][:3] + (1,)
        px = base.load(); al = a.load()
        for yy in range(S):
            for xx in range(S):
                px[xx, yy] = px[xx, yy][:3] + (al[xx, yy],)
        im = base
    im.save(os.path.join(OUT, name + ".png"), optimize=True)

# пучок: листья от краёв к середине, верхние светлее; концы смотрят наружу и чуть вниз
def tuft(name, form, n, size, seed, wide=1.0, spread=.36, vein=True, droop=.35):
    rnd = random.Random(seed)
    im, d = fresh()
    items = []
    for i in range(n):
        k = math.sqrt((i + .5) / n)
        a = i * 2.39996 + rnd.uniform(-.3, .3)
        items.append((k, a))
    items.sort(key=lambda t: -t[0])
    for k, a in items:
        r = k * spread * S
        x, y = S/2 + math.cos(a) * r, S/2 + math.sin(a) * r * .92
        out = math.atan2(-math.cos(a), -math.sin(a) * .92 - droop * (1 - k))  # кончик наружу
        sz = size * S * rnd.uniform(.82, 1.12) * (1.08 - .2 * k)
        bx, by = x - (-math.sin(out)) * sz * .5, y + math.cos(out) * sz * .5
        v = 128 + (S/2 - y) / S * 74 + (1 - k) * 12 + rnd.uniform(-16, 16)
        leaf(d, form, bx, by, sz, out, v, vein, wide * rnd.uniform(.85, 1.05))
    done(im, name)

def needles(name, seed):                                         # еловая лапа: слои острых мазков, верхние светлее
    rnd = random.Random(seed)
    im, d = fresh()
    for row in range(6):
        q = row / 5
        oy = S * (.60 - .36 * q); wide = S * (.30 - .16 * q)
        for j in range(17):
            u = rnd.uniform(-1, 1)
            ox = S/2 + u * wide; y0 = oy + abs(u) * S * .07 + rnd.uniform(-8, 8)
            a = u * 1.25 + rnd.uniform(-.22, .22); L = S * rnd.uniform(.17, .27); w = S * rnd.uniform(.020, .032)
            bend = u * .35
            left, right = [], []
            for t in range(9):
                k = t / 8
                aa = a + bend * k
                x = ox + math.sin(aa) * L * k; y = y0 + math.cos(aa) * L * k
                h = w * math.sin(math.pi * min(1, k * .8 + .22)) if t < 8 else 0
                left.append(((x - math.cos(aa) * h) * K, (y + math.sin(aa) * h) * K)); right.append(((x + math.cos(aa) * h) * K, (y - math.sin(aa) * h) * K))
            d.polygon(left + right[::-1], fill=tone(98 + 52 * q + rnd.uniform(-14, 16)))
    done(im, name)

# веточка веером: растёт снизу вверх, листья кончиками наружу. Шейдер поворачивает её верхом от середины купола — край кроны выходит из острых листьев
def sprig(name, form, size, seed, wide=1.0, var=11, pairs=8, side=5):
    rnd = random.Random(seed)
    im, d = fresh()
    twigs = [((.5, .98), (.5, .13), 0.0)]
    for i in range(side):
        sd = -1 if i % 2 else 1
        y0 = .90 - .44 * i / side
        L = .47 - .20 * i / side
        a = sd * rnd.uniform(.62, 1.0)
        twigs.append(((.5, y0), (.5 + math.sin(a) * L, y0 - math.cos(a) * L), a))
    leaves = []
    for (x0, y0), (x1, y1), a in twigs:
        n = pairs if a == 0 else max(3, pairs - 3)
        bend = rnd.uniform(-.05, .05)
        pts = [(x0 + (x1-x0)*k/10 + bend*math.sin(k/10*math.pi), y0 + (y1-y0)*k/10) for k in range(11)]
        d.line([(px*S*K, py*S*K) for px, py in pts], fill=tone(78), width=int(S*.007*K))
        for i in range(n):
            k = .22 + .78 * i / (n - 1) if n > 1 else 1
            q = pts[min(10, int(k * 10))]
            for sd in ((-1, 1) if i < n - 1 else (0,)):
                leaves.append((q[0], q[1], a + sd * rnd.uniform(.55, 1.05) * (1.15 - .4 * k), size * rnd.uniform(.8, 1.15) * (1.08 - .25 * k), k))
    leaves.sort(key=lambda t: -t[1] + rnd.uniform(-.12, .12))
    for x, y, a, sz, k in leaves:
        v = 112 + (1 - y) * 30 + rnd.uniform(-var, var)
        leaf(d, form, x*S, y*S, sz*S, -a, v, False, wide * rnd.uniform(.85, 1.1))
    done(im, name)

def strand(name, form, seed, wide):                              # свисающая прядь, верхом к ветке
    rnd = random.Random(seed)
    im, d = fresh()
    for sx, top, L in ((.30, .02, .80), (.70, .0, .72), (.50, .0, .97)):
        n = 17
        for i in range(n):
            k = i / (n - 1)
            x = S * (sx + math.sin(k * 3 + sx * 9) * .03); y = S * (top + L * k * .88)
            sz = S * .15 * (1 - k * .45)
            for sd in (-1, 1):
                leaf(d, form, x, y, sz, math.pi + sd * rnd.uniform(.5, .85), 134 + 22 * k + rnd.uniform(-16, 14), form != "petal", wide)
        leaf(d, form, S*sx, S*(top+L*.86), S*.1, math.pi, 160, False, wide)
    done(im, name)

# ── украшения, в своих белых тонах: цвет даёт настройка (R — свет, G — сколько цвета, B — сердцевина) ──
def col(r, g, b): return (int(r), int(g), int(b), 255)
def flowers(name, seed):
    rnd = random.Random(seed); im, d = fresh()
    for (x, y, sz) in ((.33, .36, .30), (.67, .33, .27), (.52, .66, .34), (.24, .68, .2), (.80, .64, .2)):
        a0 = rnd.uniform(0, 6)
        for i in range(5):
            a = a0 + math.tau * i / 5
            f = put(FORMS["petal"], x*S, y*S, sz*S*.55, a, 1.15)
            d.polygon(f, fill=col(205, 255, 0))
            d.polygon(put([(px*.62, .30+py*.62) for px, py in FORMS["petal"]], x*S, y*S, sz*S*.55, a, 1.1), fill=col(250, 170, 0))
        r = sz*S*.11
        d.ellipse([(x*S-r)*K, (y*S-r)*K, (x*S+r)*K, (y*S+r)*K], fill=col(230, 0, 255))
    done(im, name)
def ball(d, x, y, r, shine=True):
    n = 22
    for i in range(n):
        k = i / n
        d.ellipse([(x-r*(1-k)-r*.28*k)*K, (y-r*(1-k)-r*.32*k)*K, (x+r*(1-k)-r*.28*k)*K, (y+r*(1-k)-r*.32*k)*K], fill=col(120 + 120*min(1, k*1.25), 255, 0))
    if shine:
        d.ellipse([(x-r*.52)*K, (y-r*.60)*K, (x-r*.12)*K, (y-r*.24)*K], fill=col(255, 60, 0))
def berries(name):
    im, d = fresh()
    for x, y in ((.5, .24), (.34, .40), (.66, .40)):
        d.line([(S*.5*K, S*.03*K), (x*S*K, y*S*K)], fill=col(70, 0, 0), width=5*K)
    for x, y, r in ((.34, .44, .13), (.67, .43, .13), (.50, .33, .12), (.42, .66, .14), (.62, .67, .13), (.51, .85, .11)):
        ball(d, x*S, y*S, r*S)
    done(im, name)
def apple(name):
    im, d = fresh()
    d.line([(S*.5*K, S*.06*K), (S*.52*K, S*.34*K)], fill=col(70, 0, 0), width=11*K)
    ball(d, S*.5, S*.6, S*.33)
    d.polygon(put(FORMS["sharp"], S*.51, S*.27, S*.26, -1.0, 1.3), fill=col(150, 0, 0))
    done(im, name)
def lantern(name):
    im, d = fresh()
    c = S*.5
    d.line([(c*K, 0), (c*K, S*.26*K)], fill=col(60, 0, 0), width=7*K)
    d.polygon([(p[0]*K, p[1]*K) for p in ((c-S*.15, S*.30), (c+S*.15, S*.30), (c+S*.08, S*.23), (c-S*.08, S*.23))], fill=col(70, 0, 0))
    for i in range(24):
        k = i / 23
        w, h = S*(.27 - .20*k), S*(.27 - .19*k)
        d.ellipse([(c-w)*K, (S*.56-h)*K, (c+w)*K, (S*.56+h)*K], fill=col(170 + 85*k, 255 - 150*k, 0))
    for q in (-.5, 0, .5):
        d.arc([(c-S*.27*abs(q)*1.05-2)*K, S*.29*K, (c+S*.27*abs(q)*1.05+2)*K, S*.83*K], 90 if q < 0 else 270, 270 if q < 0 else 90, fill=col(150, 255, 0), width=5*K)
    d.polygon([(p[0]*K, p[1]*K) for p in ((c-S*.11, S*.80), (c+S*.11, S*.80), (c+S*.08, S*.86), (c-S*.08, S*.86))], fill=col(70, 0, 0))
    d.line([(c*K, S*.86*K), (c*K, S*.98*K)], fill=col(210, 255, 0), width=9*K)
    done(im, name)
def stars(name):
    im, d = fresh()
    def st(x, y, r, a):
        for q, kk in ((1.0, 215), (.62, 255)):
            pts = []
            for i in range(10):
                b = a + math.pi * i / 5; rr = r * q * (1 if i % 2 == 0 else .52)
                pts.append(((x + math.sin(b)*rr)*K, (y - math.cos(b)*rr)*K))
            d.polygon(pts, fill=col(kk, 255 if q == 1 else 120, 0))
    d.line([(S*.5*K, 0), (S*.5*K, S*.4*K)], fill=col(120, 40, 0), width=4*K)
    st(S*.5, S*.56, S*.33, .12)
    done(im, name)

# отдельные листья в ряд: клён, гинкго, берёза, узкий (листопад, scripts/common/leaf_fall.gd). Низ картинки — черешок
def falling(name):
    q = 128
    im = Image.new("RGBA", (q*4*K, q*K), (128, 128, 128, 0)); d = ImageDraw.Draw(im)
    for i, (form, wide) in enumerate((("maple", 1.0), ("gingko", 1.0), ("heart", .78), ("sharp", 1.15))):
        x, y, sz = q*(i + .5), q*.80, q*.70
        d.line([(x*K, y*K), ((x + 4)*K, q*.96*K)], fill=tone(92), width=4*K)
        leaf(d, form, x, y, sz, 0, 134, True, wide)
        if form in ("heart", "sharp", "maple"):
            for k in (.28, .46, .62):
                for sd in (-1, 1):
                    d.line(put([(0, k - .08), (sd * .24 * wide * (1.1 - k), k + .10)], x, y, sz, 0), fill=tone(150), width=2*K)
    a = im.resize((q*4, q), Image.LANCZOS).getchannel("A")
    flat = Image.new("RGB", im.size, (124, 124, 124)); flat.paste(im.convert("RGB"), mask=im.getchannel("A"))   # без тёмной каймы
    out = flat.resize((q*4, q), Image.LANCZOS).convert("RGBA"); out.putalpha(a)
    out.save(os.path.join(OUT, name + ".png"), optimize=True)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    sprig("round", "round", .130, 1, .9, 12, 9, 6)
    sprig("sharp", "sharp", .175, 2, 1.0, 12, 9, 6)
    sprig("maple", "maple", .20, 3, 1.0, 13, 7)
    sprig("gingko", "gingko", .17, 4, 1.0, 13, 7)
    sprig("heart", "heart", .16, 5, 1.0, 13, 7)
    sprig("petal", "petal", .115, 6, 1.0, 11, 11, 7)
    needles("needle", 7)
    strand("strand", "sharp", 8, 1.0)
    strand("strand_petal", "petal", 9, 1.0)
    flowers("d_flower", 10); berries("d_berry"); apple("d_apple"); lantern("d_lantern"); stars("d_star")
    falling("fall")
