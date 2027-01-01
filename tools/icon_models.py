#!/usr/bin/env python3
"""Модели для иконок вещей: models/icons/<имя>.vox (MagicaVoxel). Запуск: python3 tools/icon_models.py [имена…]
Файл, который уже есть, НЕ перезаписывается (вдруг он нарисован руками); перезаписать — добавить --force.
Координаты как в MagicaVoxel: x вправо, y вглубь (перёд — маленькие y), z вверх.
Цвет: буква краски ("B", "B-" темнее, "B+" светлее; перекрашивается игрой, см. scripts/common/icon_vox.gd) или "#rrggbb"."""
import math, os, struct, sys

SLOTS = "WBGHROLDYISCPKEF"
DARK, LIGHT = 0.72, 0.3
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "models", "icons")
BASE = dict(W="#ebf0fa", B="#a0aabe", G="#d6a63c", H="#7a4c2a", R="#e63c5a", O="#5ac8ff", L="#f0faff", D="#4659be",
            Y="#ffcd3b", I="#f0b428", S="#e6e1c8", C="#8c5f37", P="#5a5a64", K="#2a2430", E="#6edcff", F="#ffffff")
rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


class M:
    def __init__(s, **pal):
        s.v = {}
        s.pal = dict(BASE, **pal)

    def put(s, x, y, z, c):
        p = (round(x), round(y), round(z))
        if c is None:
            s.v.pop(p, None)
        else:
            s.v[p] = c
        return s

    def box(s, x0, y0, z0, x1, y1, z1, c):
        x0, y0, z0, x1, y1, z1 = map(round, (x0, y0, z0, x1, y1, z1))
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                for z in range(z0, z1 + 1):
                    s.put(x, y, z, c)
        return s

    def ell(s, cx, cy, cz, rx, ry, rz, c):
        """шар или яйцо; c — цвет или функция (x, y, z) от середины → цвет"""
        for x in range(math.floor(cx - rx), math.ceil(cx + rx) + 1):
            for y in range(math.floor(cy - ry), math.ceil(cy + ry) + 1):
                for z in range(math.floor(cz - rz), math.ceil(cz + rz) + 1):
                    if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + ((z - cz) / rz) ** 2 <= 1.0:
                        k = c(x - cx, y - cy, z - cz) if callable(c) else c
                        if k != "":
                            s.put(x, y, z, k)
        return s

    def lathe(s, prof, cx=0, cy=0):
        """круглое тело: [(z, радиус, цвет)…]"""
        for z, r, c in prof:
            for x in range(-12, 13):
                for y in range(-12, 13):
                    px, py = x - cx % 1, y - cy % 1
                    if px * px + py * py <= r * r:
                        s.put(x + math.floor(cx), y + math.floor(cy), z, c)
        return s

    def line(s, a, b, c, r=0):
        n = int(max(abs(b[i] - a[i]) for i in range(3))) * 2 + 1
        for i in range(n + 1):
            p = [a[k] + (b[k] - a[k]) * i / n for k in range(3)]
            if r:
                s.ell(*p, r, r, r, c)
            else:
                s.put(*p, c)
        return s

    def art(s, rows, key, x=0, z=0, y=0):
        """рисунок спереди, верхняя строка — верх. key: символ → (цвет, полутолщина) или цвет"""
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch in key:
                    c, h = key[ch] if isinstance(key[ch], tuple) else (key[ch], 0)
                    for d in range(-h, h + 1):
                        s.put(x + i, y + d, z + len(rows) - 1 - j, c)
        return s

    def add(s, o, x=0, y=0, z=0):
        for (a, b, c), k in o.v.items():
            s.v[(a + x, b + y, c + z)] = k
        return s

    def paint(s, f):
        for p in list(s.v):
            c = f(*p)
            if c:
                s.v[p] = c
        return s

    def save(s, name):
        pal = [(128, 128, 128)] * 256
        for i, ch in enumerate(SLOTS):
            c = rgb(s.pal[ch])
            pal[1 + i] = c
            pal[17 + i] = tuple(int(v * DARK) for v in c)
            pal[33 + i] = tuple(int(v + (255 - v) * LIGHT) for v in c)
        free, n = {}, 49
        lo = [min(p[k] for p in s.v) for k in range(3)]
        size = [max(p[k] for p in s.v) - lo[k] + 1 for k in range(3)]
        pts = bytearray()
        for p, c in sorted(s.v.items()):
            if c[0] == "#":
                if c not in free:
                    free[c] = n
                    pal[n] = rgb(c)
                    n += 1
                i = free[c]
            else:
                i = 1 + SLOTS.index(c[0]) + {"": 0, "-": 16, "+": 32}[c[1:]]
            pts += bytes([p[0] - lo[0], p[1] - lo[1], p[2] - lo[2], i])
        ch = lambda t, d: t + struct.pack("<II", len(d), 0) + d
        body = ch(b"SIZE", struct.pack("<III", *size)) + ch(b"XYZI", struct.pack("<I", len(pts) // 4) + bytes(pts))
        body += ch(b"RGBA", b"".join(bytes(pal[k % 256]) + b"\xff" for k in range(1, 257)))
        with open(os.path.join(OUT, name + ".vox"), "wb") as f:
            f.write(b"VOX " + struct.pack("<I", 150) + b"MAIN" + struct.pack("<II", 0, len(body)) + body)


ALL = {}
def item(*names):
    def w(f):
        for n in names:
            ALL[n] = f
        return f
    return w


# ───── ОРУЖИЕ (стоит вертикально, игра сама кладёт его по диагонали) ─────
BLADE = {"W": ("W", 0), "B": ("B", 1), "b": ("B-", 0), "w": ("W+", 1), "G": ("G", 1), "g": ("G-", 1), "H": ("H", 1), "h": ("H-", 1),
         "R": ("R", 1), "P": ("P", 1), "p": ("P-", 1), "S": ("S", 0), "s": ("#8d2f3a", 1), "e": ("W", 0)}

@item("mech")
def _():
    return M().art(["...W...", "..WBb.."] + ["..WBb.."] * 11 + ["G.WBb.G", "GGGGGGG", ".g.R.g.", "...H...", "...h...", "...H...", "...h...", "..GGG..", "...g..."], BLADE)
@item("dvuruchnyy_mech")
def _():
    return M().art(["....W....", "...WBb...", "..WWBbb.."] + ["..WWBbb.."] * 12 + ["..WGGGb..", "G..GRG..G", "GGGGGGGGG", ".g..H..g.", "....h....", "....H....", "....h....", "....H....", "....h....", "...GGG...", "...gGg..."], BLADE)
@item("kinzhal")
def _():
    return M().art(["..W..", ".WBb.", ".WBb.", ".WBb.", ".WBb.", ".WBb.", ".WBb.", "GGRGG", "g.H.g", "..h..", "..H..", ".GGG."], BLADE)
@item("katana")
def _():
    m = M(H="#2f3550")
    for z in range(17):
        x = round(-((z / 16.0) ** 2) * 3.4)
        m.put(x, 0, z + 7, "W").put(x + 1, 0, z + 7, "B").put(x + 1, 1, z + 7, "B-").put(x + 1, -1, z + 7, "B-")
    m.box(-1, -2, 6, 2, 2, 6, "G")
    for z in range(6):
        m.box(0, -1, z, 1, 1, z, "H" if z % 2 else "#e8e0d0")
    return m.box(0, -1, -1, 1, 1, -1, "G")
@item("sablya")
def _():
    m = M()
    for z in range(16):
        t = z / 15.0
        x = round(t * t * 5)
        for i in range(3 if z < 13 else 2 if z < 15 else 1):
            m.put(x + i, 0, z + 6, "B" if i == 0 else "W")
        if z < 13:
            m.put(x, 1, z + 6, "B-").put(x, -1, z + 6, "B-")
    m.box(-1, -1, 5, 4, 1, 5, "G").box(0, -1, 0, 1, 1, 4, "H").box(0, -1, 2, 1, 1, 2, "H-")
    for z in range(0, 5):
        m.box(4 if 0 < z else 3, 0, z, 4, 0, z, "G")
    return m.box(0, -1, -1, 3, 1, -1, "G")
@item("rapira")
def _():
    m = M(G="#d9dbe6").art(["W"] * 5 + ["B"] * 12, {"W": "W", "B": "B"}, 0, 7)
    m.box(-3, 0, 6, 3, 0, 6, "G").lathe([(5, 2.6, "G"), (4, 2.9, "G-")])
    m.box(0, 0, 0, 0, 0, 3, "H").box(-1, 0, 0, 1, 0, 3, "H").put(0, -1, 1, "H-").put(0, 1, 1, "H-")
    for p in [(3, 3), (4, 2), (4, 1), (3, 0), (2, -1)]:
        m.put(p[0], 0, p[1], "G")
    return m.ell(0, 0, -1, 1.3, 1.3, 1.1, "G")

def haft(m, z0, z1, x=0, wrap=()):
    for z in range(z0, z1 + 1):
        m.box(x, 0, z, x + 1, 1, z, "H-" if z in wrap or z % 6 == 5 else "H")
    return m
AXE = {"W": ("W", 0), "B": ("B", 0), "b": ("B-", 1), "P": ("P", 1)}

@item("topor")
def _():
    m = haft(M(), 0, 19)
    m.art(["...WW..", "..BBWW.", "bbBBBWW", "bbBBBWW", "bbBBBWW", "..BBBWW", "...BBW.", "....W.."], AXE, 1, 11)
    return m.box(-1, 0, 14, -1, 1, 16, "B-").box(0, -1, 0, 1, 2, 1, "H-")
@item("sekira")
def _():
    m = haft(M(), 0, 21)
    a = ["....WW.", "..BBBWW", "bBBBBBW", "bbBBBBW", "bbBBBBW", "bbBBBBW", "bBBBBBW", "..BBBWW", "....WW."]
    m.art(a, AXE, 2, 11).art([r[::-1] for r in a], AXE, -7, 11)
    return m.box(0, 0, 22, 1, 1, 24, "W").box(-1, -1, 15, 2, 2, 16, "G").box(0, -1, 0, 1, 2, 1, "G")
@item("kirka", "kirka_med", "kirka_zhelezo")
def _():
    m = haft(M(), 0, 18)
    for x in range(-8, 10):
        t = (x - 0.5) / 8.5
        z = 17 - round(t * t * 4.5)
        c = "W" if abs(t) > 0.7 else "B"
        m.box(x, 0, z, x, 1, z + (1 if abs(t) < 0.85 else 0), c)
        if abs(t) < 0.5:
            m.box(x, 0, z, x, 1, z, "B-")
    return m.box(-1, -1, 15, 2, 2, 18, "P")
@item("udochka")
def _():
    """прут с катушкой: ровный, кончик — середина верха (от него идёт леска, 12z8_fishing.gd)"""
    m = M()
    for z in range(0, 44):
        c = "#5b3a22" if z < 8 else "H-" if z % 7 == 0 else "H" if z < 24 else "C+"
        if z < 8:
            m.box(-1, 0, z, 0, 1, z, c)
        else:
            m.put(0, 0, z, c)
    m.box(-1, -2, 9, 0, -1, 10, "P").put(1, -1, 9, "S")
    for z in (18, 27, 36):
        m.put(0, -1, z, "B")
    return m
@item("poplavok")
def _():
    """поплавок: низ белый, верх красный, сверху усик"""
    m = M()
    m.ell(0, 0, 5, 3.3, 3.3, 4.2, lambda x, y, z: "#f4f1e6" if z < 0 else "#2b2530" if z < 1 else "#e2402f")
    return m.box(0, 0, 9, 0, 0, 12, "#ffcf3f").box(0, 0, -1, 0, 0, 1, "P")
@item("kosa")
def _():
    m = haft(M(), 0, 22)
    for i in range(14):
        t = i / 13.0
        z = 21 + round(2.0 * math.sin(t * 2.2)) - round(t * t * 6)
        w = 3 if i < 8 else 2 if i < 12 else 1
        for k in range(w):
            m.put(-i, 0, z - k, "W" if k == w - 1 else "B")
        if i < 9:
            m.put(-i, 1, z, "B-")
    return m.box(2, 0, 9, 4, 1, 9, "H-").box(-2, 0, 14, -1, 1, 14, "H-").box(0, -1, 20, 1, 2, 22, "P")
@item("bulava")
def _():
    m = haft(M(), 0, 12)
    m.ell(0.5, 0.5, 16, 3.4, 3.4, 3.4, "B-")
    for d in [(1, 0, 0), (-1, 0, 0), (0, -1, 0), (0, 1, 0), (0, 0, 1), (.7, -.7, 0), (-.7, -.7, 0), (.6, 0, .75), (-.6, 0, .75), (0, -.7, .7), (.6, 0, -.7), (-.6, 0, -.7)]:
        m.line((.5 + d[0] * 3, .5 + d[1] * 3, 16 + d[2] * 3), (.5 + d[0] * 5.6, .5 + d[1] * 5.6, 16 + d[2] * 5.6), "W")
    return m.box(-1, -1, 11, 2, 2, 12, "P").box(-1, -1, 0, 2, 2, 0, "P")
@item("molot")
def _():
    m = haft(M(), 0, 13)
    m.box(-6, -2, 12, 7, 3, 17, "B").box(-7, -2, 12, -6, 3, 17, "W").box(7, -2, 12, 8, 3, 17, "W")
    m.box(-1, -3, 12, 2, 4, 17, "G").box(-1, -2, 18, 2, 3, 18, "G-")
    return m.box(-1, -1, 0, 2, 2, 1, "G")
@item("kisten")
def _():
    m = haft(M(), 0, 10).box(-1, -1, 10, 2, 2, 11, "P")
    for i, p in enumerate([(0, 12), (1, 13), (2, 14), (3, 15), (4, 15), (5, 14), (6, 13)]):
        m.put(p[0], 0, p[1], "P+" if i % 2 else "P").put(p[0], 1, p[1], "P-")
    m.ell(7, .5, 8.5, 3.1, 3.1, 3.1, "B-")
    for d in [(1, 0, 0), (-1, 0, 0), (0, -1, 0), (0, 0, -1), (.7, -.7, 0), (.7, 0, .7), (.7, 0, -.7), (-.7, 0, -.7), (0, -.7, .7)]:
        m.line((7 + d[0] * 3, .5 + d[1] * 3, 8.5 + d[2] * 3), (7 + d[0] * 4.7, .5 + d[1] * 4.7, 8.5 + d[2] * 4.7), "W")
    return m
@item("kopyo")
def _():
    m = haft(M(H="#825a32"), 0, 18)
    m.art(["..WW..", "..WW..", ".WBBb.", ".WBBb.", "WWBBbb", "WWBBbb", ".WBBb.", "..BB.."], {"W": ("W", 0), "B": ("B", 1), "b": ("B-", 0)}, -2, 18)
    return m.box(-1, -1, 16, 2, 2, 17, "#b8323c").put(-1, -1, 15, "#b8323c").put(2, -1, 14, "#b8323c").put(2, -1, 15, "#b8323c")
@item("glefa")
def _():
    m = haft(M(H="#825a32"), 0, 12)
    m.art(["...W.", "..BW.", "..BWW", ".BBWW", ".BBWW", ".BBWW", ".BBWW", ".BBWW", ".BBW.", "bBBW.", ".BB.."], {"W": "W", "B": ("B", 0), "b": "B-"}, -1, 13)
    return m.box(-1, -1, 12, 2, 2, 13, "G").box(-1, -1, 0, 2, 2, 0, "G")
@item("knut")
def _():
    m = M(H="#6b3d22")
    for i in range(150):
        a = i / 150.0 * math.tau * 1.75 - 1.2
        r = 7.5 - i / 150.0 * 3.4
        m.put(math.cos(a) * r, i // 60, math.sin(a) * r + 9, "H" if (i // 5) % 2 else "H-")
        m.put(math.cos(a) * r, i // 60 + 1, math.sin(a) * r + 9, "H-")
    m.line((3, 0, 2), (9, 0, -5), "#3a2a22", 1.3).ell(9, 0, -5, 1.6, 1.6, 1.6, "G")
    return m.box(2, -1, 1, 4, 1, 2, "G")
@item("metatelnye_nozhi")
def _():
    # три ножа веером, рукояти вместе: их держат в одной руке
    m = M()
    for q, y in ((-1, 2), (1, 0)):
        for i in range(0, 25):
            t = i / 2.0
            x, z = q * t * .62, t * .8
            c = "P" if t < 4 else "#33343f" if t < 5 else None
            if c:
                m.box(round(x), y, round(z), round(x) + 1, y, round(z), c)
            else:
                m.put(x, y, z, "B").put(round(x) + 1, y, z, "W" if q > 0 else "B-").put(round(x) - (t < 10.5), y, z, "W" if q < 0 else "B-")
    k = M().art(["..W..", ".WBb.", ".WBb.", ".WBb.", ".WBb.", ".WBb.", ".WBb.", ".KKK.", "..P..", "..P..", "..P..", "..P..", "..P.."], {"W": "W", "B": "B", "b": "B-", "P": "P", "K": "#33343f"})
    return m.add(k, -2, 1, 0)

def bow(m, n, bend, tip="G"):
    """лук: дуга слева, тетива справа"""
    for z in range(-n, n + 1):
        t = z / n
        x = round(-bend * (1 - t * t))
        w = 1 if abs(t) > 0.65 else 2
        m.box(x, 0, z, x + w - 1, 1, z, "H" if (z // 2) % 2 else "H-" if abs(t) > .3 else "H")
        if abs(z) < n:
            m.put(2, 0, z, "S")
    for q in (-1, 1):
        m.box(0, 0, n * q, 2, 1, n * q, tip)
    return m.box(-bend - 1, -1, -2, -bend + 2, 2, 2, "#5b3a26").box(-bend, 0, -1, -bend + 1, 1, 1, "#c9a36a")
@item("korotkiy_luk")
def _(): return bow(M(), 9, 7)
@item("dlinnyy_luk")
def _(): return bow(M(), 13, 8)
@item("arbalet")
def _():
    m = M().box(-1, 0, -9, 1, 2, 9, "H").box(0, -1, -8, 0, -1, 9, "H-").box(-1, 0, -9, 1, 3, -6, "H-").box(-1, 3, -3, 1, 4, -2, "P")
    for x in range(-9, 10):
        z = 7 - round((x / 9.0) ** 2 * 5)
        m.box(x, 0, z, x, 1, z + (1 if abs(x) < 6 else 0), "P" if abs(x) < 7 else "P+")
        m.put(x, 0, 2 - round((1 - abs(x) / 9.0) * 3), "S")
    return m.box(0, -2, -1, 0, -2, 11, "#c9a36a").art(["w", "W"], {"w": "#eef2fa", "W": "#aab2c0"}, 0, 12, -2)

def staff(m, h=15):
    haft(m, 0, h)
    return m.box(-1, -1, h - 1, 2, 2, h, "G").box(-1, -1, 0, 2, 2, 0, "G").box(-1, -1, 6, 2, 2, 6, "G-")
def prongs(m, z, r=3, h=4):
    for q in (-1, 1):
        x = 0.5 + q * r
        m.line((0.5 + q, .5, z), (x, .5, z + 2), "G").line((x, .5, z + 2), (x - q * .5, .5, z + h), "G")
    return m
def glow(x, y, z):
    return "L" if x < 0 and z > 0 and y < 0 else "O" if z > -1.5 else "O-"
@item("posoh_ognya")
def _():
    m = prongs(staff(M(O="#ff7326", L="#ffd9a0")), 16, 4, 3)
    for z, r, x in [(17, 1.6, 0), (18, 2.6, 0), (19, 3, 0), (20, 2.8, 0), (21, 2.3, 0), (22, 1.7, 1), (23, 1.2, 1), (24, .8, 2)]:
        m.ell(.5 + x, .5, z, r, r, .6, "O" if z < 23 else "O-")
    return m.ell(.5, -1.2, 19, 1.7, 1.6, 2.2, "L")
@item("posoh_lda")
def _():
    m = staff(M(O="#8cebff", L="#eefcff"))
    for x, z0, z1, r in [(0, 15, 24, 1.5), (-3, 15, 20, .9), (4, 15, 21, .9)]:
        for z in range(z0, z1 + 1):
            t = (z - z0) / (z1 - z0)
            m.ell(.5 + x * (.4 + .6 * t), .5, z, r * (1.25 - t * .7), r * (1.25 - t * .7), .6, "L" if z > z1 - 3 or (x == 0 and z % 4 == 0) else "O")
    return m.box(-2, -1, 14, 3, 2, 15, "#5c86a8")
@item("posoh_molniy")
def _():
    m = staff(M(O="#fff259", L="#fffde0"))
    return m.art(["....OO", "...OO.", "..OO..", ".OOOOO", "...OO.", "..OO..", ".OO...", ".O...."], {"O": ("O", 1)}, -2, 16).box(-2, 0, 16, -2, 1, 21, "G").box(4, 0, 16, 4, 1, 19, "G").box(-2, 0, 15, 4, 1, 15, "G-")
@item("posoh_krovi")
def _():
    m = prongs(staff(M(O="#d91a33", L="#ff9aa6", G="#9a9aa8")), 15, 4, 7)
    for z, r in [(16, 1.6), (17, 2.5), (18, 2.9), (19, 2.7), (20, 2), (21, 1.4), (22, .9), (23, .7)]:
        m.ell(.5, .5, z, r, r, .6, "O")
    return m.put(-1, -1, 19, "L").put(-1, -2, 18, "L").put(-1, -2, 19, "L")
@item("posoh_yada")
def _():
    m = staff(M(O="#73ff33", L="#dcffb8", G="#6d7a48", H="#4d4a2a"))
    m.ell(.5, .5, 19, 3.6, 3.6, 3.4, lambda x, y, z: "#e8e4d0" if z > -2.4 else "#cfc8ac").box(-1, -2, 15, 2, 1, 16, "#e8e4d0")
    m.box(-2, -4, 18, -1, -2, 20, "O").box(2, -4, 18, 3, -2, 20, "O").box(0, -3, 17, 1, -2, 17, "#5a5448")
    for x in (-1, 1, 3):
        m.put(x, -3, 15, "#5a5448")
    return m.box(-3, 0, 22, -3, 0, 24, "O-").box(4, 0, 22, 4, 0, 23, "O-").ell(.5, .5, 23, 1.6, 1.6, 1, "O")
@item("posoh_buri")
def _():
    m = staff(M(O="#99d9ff", L="#f2fbff", G="#8a93b0"))
    m.ell(.5, .5, 20, 2.6, 2.6, 2.6, glow)
    for i in range(48):
        a = i / 48 * math.tau
        m.put(.5 + math.cos(a) * 5, .5 + math.sin(a) * 4, 20 + math.sin(a + .7) * 2.2, "G" if i % 6 else "L")
    return m.box(0, 0, 16, 1, 1, 17, "G")
def wand(m):
    return haft(m, 0, 8).box(-1, -1, 8, 2, 2, 8, "G").box(-1, -1, 0, 2, 2, 0, "G")
@item("zhezl_iskr")
def _():
    m = wand(M(O="#66ffcc", L="#e8fff6"))
    m.art(["..O..", "..O..", ".OLO.", "OOLOO", ".OLO.", "..O..", "..O.."], {"O": ("O", 0), "L": ("L", 1)}, -2, 9)
    return m.box(-1, 0, 11, 1, 1, 13, "O").put(3, 0, 16, "L").put(-3, 0, 15, "O").put(4, 0, 9, "O")
@item("zhezl_tmy")
def _():
    m = wand(M(O="#b359ff", L="#ecd2ff", H="#33283f", G="#8f86a8"))
    m.ell(.5, .5, 12, 2.6, 2.6, 2.6, glow)
    for q in (-1, 1):
        for i, (x, z) in enumerate([(2, 9), (3, 10), (4, 11), (4, 12), (4, 13), (3, 14), (3, 15), (2, 16)]):
            m.box(round(.5 + q * x), 0, z, round(.5 + q * x), 1, z, "#4a3a60" if i < 6 else "#7a66a0")
    return m
@item("duhovaya_trubka")
def _():
    m = M(H="#c79a4e")
    for z in range(0, 20):
        m.lathe([(z, 1.5, "#8c5f2c" if z in (0, 5, 6, 12, 19) else "H")])
    m.put(0, 0, 19, "#2a1c14").line((2, 0, 11), (4, 0, 7), "#d8463c").line((2, -1, 11), (3, -1, 6), "#3f8fd0")
    return m.box(-1, -2, 12, 1, -2, 12, "#d8463c")
@item("prascha")
def _():
    m = M()
    for t in range(12):
        m.put(-6 + t * .35, 0, 14 - t, "#a4794a" if t % 3 else "#7c5934").put(6 - t * .35, 0, 14 - t, "#a4794a" if t % 3 else "#7c5934")
    m.put(-6, 0, 15, "#7c5934").put(-7, 0, 16, "#a4794a").put(6, 0, 15, "#7c5934").box(6, 0, 16, 7, 0, 16, "#a4794a")
    m.ell(0, 0, 1.4, 4.2, 3.2, 3.2, lambda x, y, z: "#6e4526" if z < .6 else "")
    return m.ell(0, 0, 3, 2.8, 2.6, 2.6, lambda x, y, z: "#b8bcc6" if z > 0 else "#8f939e")
@item("builder")
def _():
    m = wand(M(G="#c9a24a"))
    return m.box(-2, -2, 10, 3, 3, 15, "#8d8f9b").box(-2, -2, 14, 3, 3, 15, "#7fae4d").box(-2, -2, 13, -1, -2, 13, "#7fae4d").box(2, -2, 13, 2, -2, 13, "#7fae4d").box(0, -2, 11, 1, -2, 11, "#73757f").put(-1, -2, 12, "#73757f")

# ───── ЩИТЫ ─────
def shield(rows, key, curve=.05):
    m = M()
    n = len(rows[0])
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch in key:
                c, h = key[ch] if isinstance(key[ch], tuple) else (key[ch], 0)
                y = round((i - (n - 1) / 2) ** 2 * curve)
                m.box(i, y - h, len(rows) - j, i, y + 1, len(rows) - j, c)
    return m
@item("buckler")
def _():
    m = M(W="#666b7a", B="#8c94a6", G="#ccccd9")
    for x in range(-7, 8):
        for z in range(-7, 8):
            r = math.hypot(x, z)
            if r <= 7.3:
                m.box(x, round(r * r * .05), z, x, round(r * r * .05) + 1, z, "W" if r > 6.1 else "B" if (r > 4.4 or r < 3.2) else "B-")
    m.ell(0, 0, 0, 2.6, 2.6, 2.6, "G")
    for x, z in [(5, 0), (-5, 0), (0, 5), (0, -5)]:
        m.put(x, 0, z, "G")
    return m
@item("wood_shield")
def _():
    m = M(W="#66666f", B="#8c5c33", G="#734d29")
    for x in range(-7, 8):
        for z in range(-7, 8):
            r = math.hypot(x, z)
            if r <= 7.4:
                y = round(r * r * .03)
                m.box(x, y, z, x, y + 1, z, "W" if r > 6.4 else "B-" if x % 4 == 3 else "B" if (x // 4) % 2 else "B+")
    m.ell(0, 0, 0, 2.5, 2.2, 2.5, "W+")
    return m
@item("shield")
def _():
    a = ["WWWWWWWWWWWWW", "WBBBBBGBBBBBW", "WBBBBBGBBBBBW", "WBBBBBGBBBBBW", "WBBBBGGGBBBBW", "WGGGGGRGGGGGW", "WBBBBGGGBBBBW", "WBBBBBGBBBBBW", "WBBBBBGBBBBBW", "WBBBBBGBBBBBW",
         ".WBBBBGBBBBW.", ".WBBBBGBBBBW.", "..WBBBGBBBW..", "...WBBGBBW...", "....WWGWW....", "......W......"]
    return M(W="#59606e", B="#99a0b4", G="#d9b34d").add(shield(a, {"W": ("W", 1), "B": "B", "G": ("G", 1), "R": ("#d8354a", 2)}))
@item("tower_shield")
def _():
    a = ["..WWWWWWW..", ".WWBBBBBWW."] + ["WBBBBBBBBBW"] * 3 + ["WBBBBGBBBBW", "WBBBGGGBBBW", "WBBGGGGGBBW", "WBBBGGGBBBW", "WBBGBGBGBBW", "WBBBBGBBBBW", "WBBBGGGBBBW"] + ["WBBBBBBBBBW"] * 4 + ["WWBBBBBBBWW", "WWWWWWWWWWW"]
    return M(W="#d9b34d", B="#8c2633", G="#f2d980").add(shield(a, {"W": ("W", 1), "B": "B", "G": ("G", 1)}, .09))

# ───── ОДЕЖДА ─────
def shell(m, cx, cy, cz, rx, ry, rz, c, keep, th=1.0):
    """полая скорлупа"""
    return m.ell(cx, cy, cz, rx, ry, rz, lambda x, y, z: (c(x, y, z) if callable(c) else c) if keep(x, y, z) and
                 (abs(x) / max(rx - th, .1)) ** 2 + (abs(y) / max(ry - th, .1)) ** 2 + (max(z, 0) / max(rz - th, .1)) ** 2 > 1 else "")
@item("helmet")
def _():
    m = M()
    dome = lambda x, y, z: z > 0
    shell(m, 0, 0, 6, 6.4, 6.4, 6.6, lambda x, y, z: "W" if abs(x) < 1 else "B", dome, 1.4)
    for x in range(-6, 7):
        for y in range(-6, 7):
            r = math.hypot(x, y)
            if 5.2 < r <= 6.4:
                for z in range(0, 7):
                    if y < -3 and ((abs(x) > 0 and 3 <= z <= 4) or (abs(x) <= 1 and z < 3)):
                        continue
                    m.put(x, y, z, "W" if z in (0, 5, 6) and y < 1 else "B")
    m.box(0, -7, 1, 0, -7, 8, "W").box(0, -2, 13, 0, 5, 13, "#c8323e").box(0, 0, 14, 0, 6, 14, "#c8323e").box(0, 5, 10, 0, 7, 13, "#a3242f")
    return m.ell(0, 0, 3, 4.6, 4.6, 4, "#17141c")
@item("hood")
def _():
    m = M(W="#9e7549", B="#734d2e")
    for z in range(-1, 14):
        r = [7.4, 7, 6.6, 6.2, 6, 6, 6, 6, 5.8, 5.4, 4.8, 4, 3, 2, 1.2][z + 1]
        dy = max(0, z - 7) * .5
        for x in range(-8, 9):
            for y in range(-8, 12):
                d = math.hypot(x, y - dy)
                if d <= r:
                    m.put(x, y, z, "B-" if z == -1 else "B")
    for z in range(1, 11):
        w = [2, 3, 3, 4, 4, 4, 4, 3, 2, 1][z - 1]
        for x in range(-w - 1, w + 2):
            for y in range(-8, 0):
                if (x, y, z) in m.v and y < -2:
                    if abs(x) <= w:
                        m.put(x, y, z, None)
                        m.put(x, -2, z, "#1b1520")
                    elif y < -3:
                        m.v[(x, y, z)] = "W"
    for x in (-1, 0, 1):
        m.box(x, -5, 11, x, -3, 11, "W")
    return m.box(-1, -8, 0, 1, -7, 1, "G")
@item("kettle_hat")
def _():
    m = M()
    m.lathe([(0, 8.6, "B"), (1, 7.9, "W")])
    shell(m, 0, 0, 2, 5.4, 5.4, 6.4, lambda x, y, z: "W" if abs(x) < 1 or z < 1 else "B", lambda x, y, z: z >= 0, 2)
    for a in range(8):
        m.put(math.cos(a * math.tau / 8) * 5.6, math.sin(a * math.tau / 8) * 5.6, 3, "G")
    return m.box(-1, -1, 9, 1, 1, 9, "W").lathe([(-1, 6, "#3a2a22")])

def torso(m, body, sleeve, trim, neck="#1b1520"):
    """кираса или куртка: body(x, y, z), sleeve(…) → цвет"""
    for z in range(0, 14):
        w = 5 if z > 2 else 6
        for x in range(-w, w + 1):
            for y in range(-3, 4):
                if (x / (w + .6)) ** 2 + (y / 3.7) ** 2 <= 1.12:
                    m.put(x, y, z, body(x, y, z))
    for q in (-1, 1):
        for x in range(5, 9):
            for z in range(6 + (8 - x) // 2 if sleeve == 0 else 5, 14 - (x - 5) // 2):
                for y in range(-2, 3):
                    m.put(q * x, y, z, sleeve(x, y, z) if callable(sleeve) else "B")
    m.ell(0, 0, 13.6, 2.6, 2.4, 1.6, neck)
    return m
@item("armor")
def _():
    m = torso(M(), lambda x, y, z: "G" if z == 3 else "W" if abs(x) == 0 or z > 11 else "B-" if z < 3 and x % 3 == 0 else "B", lambda x, y, z: "W" if z > 11 or x == 8 else "B", 0)
    for q in (-1, 1):
        m.ell(q * 7, 0, 12, 2.7, 3.6, 2.6, "W").ell(q * 7, 0, 10.6, 2.9, 3.8, 1.2, "B").put(q * 7, -4, 11, "G")
        m.ell(q * 2.5, -3, 9, 2.6, 1.6, 2.4, "B")
    return m.box(-1, -4, 2, 1, -4, 4, "G").box(0, -4, 5, 0, -4, 11, "W")
@item("mail")
def _():
    ch = lambda x, y, z: "B" if (x + y + z) % 2 else "W"
    m = torso(M(), lambda x, y, z: "#6e4526" if z == 4 else ch(x, y, z), lambda x, y, z: ch(x, y, z), 0)
    m.box(-1, -4, 3, 1, -4, 5, "G").box(0, -4, 4, 0, -4, 4, "#3a2a22")
    for x in range(-6, 7):
        if x % 2:
            m.box(x, -3, -1, x, 3, -1, "B-")
    return m.lathe([(13, 3.4, "G")]).lathe([(14, 2.4, "#1b1520")])
@item("padded")
def _():
    m = torso(M(W="#9e7549", B="#734d2e", G="#c9a24a"), lambda x, y, z: "#4a2f1e" if z == 4 else "B-" if (x + z) % 4 == 0 or (x - z) % 4 == 0 else "B", lambda x, y, z: "B-" if z % 3 == 0 else "B", 0)
    for z in (6, 8, 10, 12):
        m.put(0, -4, z, "G")
    m.lathe([(13, 3.6, "W"), (14, 3.4, "W")]).lathe([(14, 2.3, "#1b1520")]).box(-1, -4, 3, 1, -4, 4, "G")
    return m.box(-6, -3, -1, 6, 3, -1, "W")
@item("tulup")
def _():
    m = torso(M(W="#efe6d2", B="#996b45"), lambda x, y, z: "W" if abs(x) <= 1 and y < 0 or z < 1 else "#4a2f1e" if z == 5 else "B", lambda x, y, z: "W" if x == 8 or z == 5 else "B", 0)
    for z in range(-4, 0):
        for x in range(-7, 8):
            for y in range(-4, 5):
                if (x / 7.5) ** 2 + (y / 4.5) ** 2 <= 1.05:
                    m.put(x, y, z, "W" if z == -4 or (abs(x) <= 1 and y < 0) else "B")
    m.ell(0, 0, 13, 4.6, 4.2, 1.8, "W").ell(0, 0, 14.4, 2.4, 2.2, 1.4, "#1b1520")
    return m.put(1, -4, 3, "#4a2f1e").put(1, -4, 8, "#4a2f1e").put(1, -4, 11, "#4a2f1e")

@item("nakidka")
def _():   # из клоков тёплой шерсти: пушистая, до бёдер, большой белый воротник
    wool = lambda x, y, z: "B-" if (x * 5 + z * 3 + y * 7) % 11 == 0 else "B+" if (x * 3 - z * 5 + y) % 7 == 0 else "B"
    m = torso(M(W="#f2f7ff", B="#9eadd1"), lambda x, y, z: "W" if z < 1 else wool(x, y, z), lambda x, y, z: "W" if x == 8 else wool(x, y, z), 0)
    for z in range(-2, 0):
        for x in range(-7, 8):
            for y in range(-4, 5):
                if (x / 7.5) ** 2 + (y / 4.5) ** 2 <= 1.05:
                    m.put(x, y, z, "W" if z == -2 else wool(x, y, z))
    m.ell(0, 0, 12.6, 5.6, 4.8, 2.4, "W").ell(0, 0, 14.4, 2.4, 2.2, 1.6, "#1b1520")
    return m.put(0, -5, 11, "#d6a63c").put(0, -5, 10, "#d6a63c")

def pair(b, dx=8):
    m = M()
    m.pal = b.pal
    return m.add(b, 0, 2, 0).add(b, dx, -1, 0)
def boot(m, leg, foot, sole, h=11, r=2.6):
    """носком к зрителю"""
    for z in range(1, h + 1):
        for x in range(-3, 4):
            for y in range(-3, 4):
                if x * x + y * y <= r * r + 1.2:
                    m.put(x, y + 2, z, leg(x, y, z))
    m.ell(0, -1.5, 1, 3.2, 5, 3.3, lambda x, y, z: foot if z >= 0 else "")
    for x in range(-3, 4):
        for y in range(-6, 6):
            if (x / 3.4) ** 2 + ((y + .5) / 5.8) ** 2 <= 1:
                m.put(x, y, 0, sole)
    return m.ell(0, 2, h, r - .5, r - .5, .6, "#1b1520")
@item("boots")
def _():
    return pair(boot(M(W="#a07349", B="#6e4b2d", G="#46321f"), lambda x, y, z: "W" if z > 9 else "G" if z == 5 else "B", "B", "G"))
@item("greaves")
def _():
    b = boot(M(G="#5a5f70"), lambda x, y, z: "W" if (x == 0 and y < 0) or z == 11 else "B", "B", "G")
    b.ell(0, 0, 8, 2.3, 1.8, 2.2, "W").box(-3, -4, 2, 3, -4, 2, "B-")
    return pair(b)
@item("swift_boots")
def _():
    b = boot(M(W="#a07349", B="#6e4b2d", G="#46321f"), lambda x, y, z: "W" if z > 7 else "B", "B", "G", 9)
    m = pair(b)
    for i, (z, n) in enumerate([(5, 3), (6, 4), (7, 5), (8, 5), (9, 4)]):
        for k in range(n):
            m.box(8 + 3 + k, 1 + k // 2, z + k // 2 + (1 if k > 2 else 0), 8 + 3 + k, 2 + k // 2, z + k // 2 + (1 if k > 2 else 0), "#ffffff" if k < n - 1 else "#cfe6f5")
    return m
@item("valenki")
def _():
    b = boot(M(B="#737076", W="#a5a2a8"), lambda x, y, z: "W" if z in (11, 12) else "B", "B", "B-", 12, 3)
    return pair(b.put(0, -1, 7, "#c8323e").put(-1, -1, 8, "#c8323e").put(1, -1, 8, "#c8323e").put(0, -1, 9, "#c8323e"), 9)
@item("ushanka")
def _():
    m = M(B="#6b4a33", W="#d8c4a4")
    shell(m, 0, 0, 5, 6.4, 6.2, 6.2, "B", lambda x, y, z: z >= 0, 3)
    for z in range(3, 7):
        m.lathe([(z, 7.2 if z in (4, 5) else 6.8, "W")])
    m.box(-4, -8, 4, 4, -7, 8, "W").box(-3, -8, 9, 3, -7, 9, "W")
    for q in (-1, 1):
        m.ell(q * 6.5, 0, 0, 1.7, 3.2, 5, "W").box(q * 7, -1, -7, q * 7, -1, -5, "B-")
    return m.box(-1, -9, 6, 1, -9, 6, "#c8323e").box(0, -9, 5, 0, -9, 7, "#c8323e").ell(0, 0, 11, 1.5, 1.5, .8, "B-")

# ───── УКРАШЕНИЯ ─────
def hoop(m, r, z0, c, c2):
    for i in range(80):
        a = i / 80 * math.tau
        x, z = math.cos(a) * r, math.sin(a) * r
        m.box(round(x), -1, round(z + z0), round(x), 0, round(z + z0), c if i % 40 < 28 else c2)
        m.box(round(x * .86), -1, round(z * .86 + z0), round(x * .86), 0, round(z * .86 + z0), c2)
    return m
@item("ring")
def _():
    m = hoop(M(), 5.6, 0, "G", "G-")
    m.box(-2, -2, 6, 2, 1, 6, "G")
    return m.box(-2, -2, 7, 2, 1, 8, "R").box(-1, -1, 9, 1, 0, 9, "R+").put(-1, -2, 8, "L").put(-2, -2, 8, "R+").box(-3, -1, 7, -3, 0, 7, "G").box(3, -1, 7, 3, 0, 7, "G")
def chain(m, w=6, top=16, bot=6, c="G"):
    for i in range(60):
        t = i / 59 * 2 - 1
        z = bot + (top - bot) * abs(t) ** 1.7
        x = w * math.sin(t * math.pi / 2)
        m.put(x, 0, z, c if i % 4 < 2 else c + "-")
    for i in range(30):
        t = i / 29 * 2 - 1
        m.put(w * t, 1, top + round(1.5 * (1 - t * t)), c)
    return m
@item("amulet")
def _():
    m = chain(M())
    m.box(-1, -1, 5, 1, 0, 6, "G").ell(0, -.5, 1, 3.8, 1.8, 3.8, "G").ell(0, -2, 1, 2.6, 1.6, 2.6, "R")
    return m.put(-1, -4, 2, "L").put(-1, -3, 2, "L").put(0, -3, 3, "R+")
@item("amulet_mage")
def _():
    m = chain(M(R="#6680ff", G="#c4c8d8"))
    m.art(["...G...", "..GRG..", ".GRRRG.", "GRRLRRG", ".GRRRG.", "..GRG..", "...R...", "...R..."], {"G": ("G", 1), "R": ("R", 1), "L": ("L", 2)}, -3, -2, -1)
    return m
@item("amulet_stamina")
def _():
    m = chain(M(R="#ffcc4d"))
    m.ell(0, -.5, 1, 3.2, 1.6, 3.2, "R")
    for i in range(8):
        a = i * math.tau / 8
        m.line((math.cos(a) * 3, -1, 1 + math.sin(a) * 3), (math.cos(a) * 5, -1, 1 + math.sin(a) * 5), "G")
    return m.put(-1, -2, 2, "L").put(0, -2, 2, "L")
@item("vampire_fang")
def _():
    m = chain(M(R="#cc2233", G="#8a8a98"))
    m.box(-2, -1, 4, 2, 0, 6, "G").box(-1, -2, 5, 1, -2, 5, "R")
    for z, x0, x1 in [(3, -2, 2), (2, -2, 2), (1, -2, 1), (0, -1, 1), (-1, -1, 1), (-2, 0, 1), (-3, 0, 1), (-4, 1, 1)]:
        m.box(x0, -1, z, x1, 0, z, "#fff6e4" if z > -3 else "R")
    return m

# ───── ХЛАМ С ДОРОГИ: оружие, мусор, еда ─────
WD, WD2, WD3 = "#c08a52", "#a87442", "#dba86c"
def bat(m, daisy=False, tape="#2f63a8"):
    for z in range(0, 27):
        r = 2.0 if z < 1 else 1.1 if z < 9 else 1.1 + (z - 9) * .12 if z < 19 else 2.3 if z < 25 else 1.7
        for x in range(-4, 5):
            for y in range(-4, 5):
                if x * x + y * y <= r * r + .3:
                    c = WD3 if x < -1 else WD2 if (x + z // 7) % 3 == 1 else WD
                    if 1 <= z < 8:
                        c = tape if (z + x) % 3 else "#4b86cc"
                    m.put(x, y, z, c)
    return m
def daisy(m, x, y, z):
    for a, b in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        m.put(x + a, y, z + b, "#ffffff")
    return m.put(x, y - 1, z, "#ffc933").put(x, y, z, "#ffc933").put(x + 2, y, z - 1, "#5aa845")
@item("bita")
def _(): return bat(M()).box(-1, -2, 20, 1, -2, 21, "#8d2f3a")
@item("bita_s_gvozdyami")
def _():
    m = bat(M(), tape="#7a3d8c")
    for i, z in enumerate((15, 17, 19, 21, 23)):
        s = 1 if i % 2 else -1
        m.box(min(s * 2, s * 4), 0, z, max(s * 2, s * 4), 0, z, "W").put(s * 4, 0, z, "B")
        m.box(-s, -4, z, -s, -2, z, "W").put(-s, -4, z, "B")
    m.box(0, 0, 27, 0, 0, 28, "W")
    return daisy(m, 0, -2, 10)
@item("truba")
def _():
    m = M()
    for z in range(0, 27):
        m.lathe([(z, 1.6, "B-" if z % 9 == 4 else "B")])
        m.put(-1, -1, z, "W")
    m.lathe([(z, 2.5, "#a3552a" if z in (21, 24) else "#7d3f22") for z in (21, 22, 23, 24)])
    m.lathe([(z, 2.0, "#2f3036" if z % 2 else "#46474f") for z in range(1, 8)])
    for p in [(1, -1, 14), (1, -1, 15), (0, -1, 11), (1, -1, 18)]:
        m.put(*p, "#a3552a")
    return m.box(0, 0, 25, 0, 0, 26, "#1b1520")
@item("neonovaya_trubka")
def _():
    m = M()
    for z in range(0, 11):
        m.lathe([(z, 1.6, "#7f868f" if z % 4 else "#a3552a")])
    for z in range(11, 25):
        m.lathe([(z, 1.6, "O" if z % 5 else "O+")])
        m.put(-1, -1, z, "L")
    m.lathe([(11, 2.4, "#c9a14a"), (18, 2.0, "#c9a14a"), (25, 2.4, "#c9a14a"), (26, 1.2, "#c9a14a")])
    for p in [(-4, 0, 14), (4, 0, 17), (-4, 0, 21), (4, 0, 23)]:
        m.put(*p, "O+")
    for i in range(12):   # провод обвивает рукоять
        m.put(2 * math.cos(i * 1.1), 2 * math.sin(i * 1.1), i, "#d8463c")
    return m
@item("sign_shield")
def _():
    m = M()
    for x in range(-9, 10):
        for z in range(-9, 10):
            r = math.hypot(x, z)
            if r <= 9.3:
                y = round(r * r * .03)
                c = "#e8e4da" if abs(z) <= 1 and abs(x) <= 6 else "#c92f26" if r < 8.4 else "#eeeae0"
                if (x, z) in ((5, 5), (6, 4), (-6, -5), (-5, -6), (4, -7)):
                    c = "#8a5230"
                m.box(x, y, z, x, y + 1, z, c).put(x, y + 1, z, "#8b9098")
    return m.box(-1, 3, -4, 1, 4, 4, "#2f63a8")
def can(m, c, c2, band, h=13):
    m.lathe([(0, 3.4, "#b9bec8")] + [(z, 4.3, c2 if z % 5 == 0 else c) for z in range(1, h)] + [(h, 3.4, "#d5d9e0")])
    m.box(-1, -1, h + 1, 1, 0, h + 1, "#9aa0ac")
    m.box(-3, -3, 2, -3, -3, h - 2, "#ffffff")
    for z in (h // 2, h // 2 + 1):
        m.lathe([(z, 4.4, band)])
    return m
@item("kola")
def _(): return can(M(), "#d3202a", "#b01822", "#ffe9b0")
@item("apelsinovaya")
def _(): return can(M(), "#f58a1f", "#dd7414", "#fff3cf")
@item("persiki")
def _():
    m = M()
    m.lathe([(0, 5.6, "#c3c8d0"), (1, 5.3, "#aeb4be")] + [(z, 5.4, "#f2d9a0") for z in range(2, 9)] + [(9, 5.6, "#c3c8d0"), (10, 4.8, "#e1e5ea")])
    m.ell(0, -4.6, 5.4, 2.6, 1.4, 2.6, "#ff9a4a").put(-1, -6, 7, "#ffc890").put(1, -6, 8, "#5aa845").put(2, -6, 8, "#5aa845")
    return m
@item("shokoladka")
def _():
    m = M().box(-5, -1, 0, 5, 1, 9, "#5b2a72").box(-5, -2, 3, 5, -2, 6, "#ffd466").box(-3, -3, 4, 3, -3, 5, "#5b2a72")
    m.box(-5, -1, 10, 5, 1, 10, "#ffd466").put(-4, -1, 11, "#ffd466").put(0, -1, 11, "#ffe9a8").put(4, -1, 11, "#ffd466")
    for x in (-5, -1, 3):
        for z in (11, 15):
            m.box(x, 0, z, x + 2, 1, z + 2, "#6b3d24").put(x, 0, z + 2, "#8c5636")
    return m.box(-4, 1, 11, 4, 1, 17, "#4a2917").box(3, 0, 15, 5, 1, 17, None)
@item("oreshki")
def _():
    m = M()
    for z in range(0, 14):
        d = 2 if 3 < z < 11 else 1
        m.box(-5, -d, z, 5, d, z, "#1f7a78" if z not in (0, 13) else "#d9dde2")
    m.box(-4, -3, 5, 4, -3, 9, "#ffe2a0")
    for x, z in ((-2, 7), (1, 6), (2, 8)):
        m.ell(x, -4, z, 1.3, .9, 1.1, "#b9773a")
    return m
@item("18_goryachiy_shokolad")
def _(): return steam(cup("#5a3018", "#e6d4f2", "#8a5ab0").ell(-1, -1, 6.4, 2, 2, .6, "#fff6ea"), 10)
@item("19_kola_s_kornem")
def _():
    m = can(M(), "#8f1c2c", "#74131f", "#ffb04a", 11)
    for p in [(-3, 0, 13), (0, 0, 15), (3, 0, 14), (-1, 0, 18)]:
        m.put(*p, "#ffd98a")
    return m.line((2, -1, 12), (6, -1, 17), "#c98a4a", 1)
@item("01_banka")
def _():
    m = M()
    for z in range(0, 12):
        sq = 2.0 if 4 <= z <= 7 else 0.6 if z in (3, 8) else 0
        for x in range(-5, 6):
            for y in range(-5, 6):
                if (x / (4.3 - sq)) ** 2 + (y / (4.3 + sq * .3)) ** 2 <= 1:
                    m.put(x + (z - 5) // 3, y, z, "#c3c8d0" if z in (0, 11) else "#eee6d2" if z in (5, 6) else "#c4252b" if x > -2 else "#e04a48")
    return m
@item("02_butylka")
def _():
    m = M().lathe([(0, 3.4, "#8fc6d2")] + [(z, 4.2, "#b5e2ea" if z % 3 else "#93ccd8") for z in range(1, 12)] + [(12, 3.3, "#b5e2ea"), (13, 2.2, "#b5e2ea"), (14, 1.6, "#b5e2ea"), (15, 2, "#c4252b"), (16, 2, "#c4252b")])
    return m.lathe([(z, 4.4, "#d8463c") for z in (5, 6, 7, 8)]).box(-3, -4, 2, -3, -3, 11, "#f2fdff")
@item("03_paket")
def _():
    m = M()
    for z, r in enumerate((4, 5.4, 6, 6, 5.4, 4.6, 3.4, 2, 1.4)):
        m.ell(0, 0, z, r, r * .8, .6, "#dfe6ea" if z % 3 else "#c3ced6")
    for s in (-1, 1):
        m.box(s * 2, 0, 9, s * 2, 1, 10, "#eef3f6").box(s * 3, 0, 11, s * 4, 1, 12, "#dfe6ea")
    return m.box(-2, -6, 2, 2, -4, 4, "#d8463c")
@item("04_stakan")
def _():
    m = M().lathe([(z, 2.7 + z * .14, "#1f8583" if 3 <= z <= 6 else "#ece2cc") for z in range(0, 11)] + [(11, 4.8, "#f7f2e6"), (12, 3.8, "#f7f2e6")])
    return m.box(1, 0, 13, 1, 0, 17, "#d8463c").box(2, 0, 17, 3, 0, 17, "#d8463c")
@item("05_korobka")
def _():
    m = M().box(-6, -5, 0, 6, 5, 4, "#d9c49c").box(-5, -4, 1, 5, 4, 4, None).box(-5, -4, 1, 5, 4, 1, "#b99b6c")
    m.box(-6, 5, 5, 6, 6, 12, "#e8d7b2").box(-3, 4, 7, 3, 4, 10, "#c4252b")
    return m.ell(1, 0, 1.6, 2.6, 2, .8, "#c4452b")
@item("06_puzyrek")
def _():
    m = M().lathe([(0, 3, "#a5834a"), (1, 3, "#c9a560")] + [(z, 2.6, "#ffb648" if z < 5 else "#d6eaf0") for z in range(2, 11)] + [(11, 3, "#c9a560"), (12, 3, "#a5834a"), (13, 1.2, "#c9a560")])
    m.box(-1, -3, 3, -1, -2, 9, "#ffffff")
    for p in [(5, 0, 5), (-5, 0, 8), (4, 0, 11)]:
        m.put(*p, "#ffd98a")
    return m
@item("07_doska")
def _():
    m = M()
    for i, (x, h) in enumerate(((-3, 15), (-2, 17), (-1, 16), (0, 19), (1, 17), (2, 14), (3, 16))):
        m.box(x, 0, 0, x, 1, h, (WD, WD2, WD3, WD, WD2, WD, WD3)[i])
    return m.box(-1, 0, 6, 0, 0, 7, "#7c5230").box(2, 0, 11, 2, 0, 11, "#7c5230").put(-2, -1, 3, "#8b9098").put(2, -1, 3, "#8b9098")
@item("08_gvozdi")
def _():
    m = M()
    for a, b, c in (((-5, 0, 0), (4, 0, 11), "#a9afba"), ((5, 2, 0), (-4, 2, 10), "#a3552a"), ((0, -2, 0), (1, -2, 13), "#c3c8d2")):
        m.line(a, b, c).line((a[0] + 1, a[1], a[2]), (b[0] + 1, b[1], b[2]), c)
        m.box(round(b[0]) - 1, b[1] - 1, b[2] + 1, round(b[0]) + 2, b[1] + 1, b[2] + 1, "#7f868f" if c != "#a3552a" else "#7d3f22")
    return m
@item("09_truba")
def _():
    m = M()
    for x in range(-9, 10):
        for y in range(-3, 4):
            for z in range(-3, 4):
                r = math.hypot(y, z)
                R = 3.4 if x > 5 else 2.5
                if r <= R:
                    c = "#7d3f22" if x > 5 else "#a3552a" if (x * 7 + z * 3) % 11 < 3 else "#a9b2ba" if z > 1 else "#868f98"
                    m.put(x, y, z, c)
                if x in (-9, 9) and r <= 1.5:
                    m.put(x, y, z, "#1b1520")
    return m
@item("10_izolenta")
def _():
    m = M()
    for x in range(-7, 8):
        for z in range(-7, 8):
            r = math.hypot(x, z)
            if 3 <= r <= 7.2:
                m.box(x, -2, z, x, 2, z, "#d9bd8a" if r < 4.1 else "#2f63a8" if round(r) % 2 else "#4b86cc")
    return m.box(3, -2, -7, 9, 2, -7, "#4b86cc")
@item("11_znak")
def _(): return ALL["sign_shield"]().box(-1, 2, -15, 0, 3, -9, "#8b9098")

# ───── ЗЕЛЬЯ, ПРИПАСЫ ─────
GL, GL2 = "#cfe0ec", "#a9c0d2"
def bottle(m, prof, liquid, level, cork=True):
    for z, r in prof:
        m.lathe([(z, r, liquid if z <= level else GL)])
    return m
@item("potion")
def _():
    m = bottle(M(), [(0, 3.4), (1, 4.6), (2, 5.3), (3, 5.5), (4, 5.5), (5, 5.2), (6, 4.4), (7, 3.3), (8, 2.3), (9, 2), (10, 2)], "L", 6)
    m.lathe([(0, 3.4, "L-"), (7, 3.3, GL), (11, 2.7, GL2), (12, 1.7, "C"), (13, 1.7, "C+")])
    m.box(-3, -5, 3, -3, -5, 5, "F").put(-2, -5, 5, "F").put(-4, -4, 4, "F").put(1, -5, 4, "L+").put(2, -5, 2, "L+")
    return m.lathe([(8, 2.6, "#b98a4a")])
@item("heal")
def _():
    m = bottle(M(L="#e62846"), [(0, 4.6), (1, 5), (2, 5), (3, 5), (4, 5), (5, 5), (6, 4.6), (7, 3.4), (8, 2), (9, 2)], "L", 6)
    m.lathe([(0, 4.6, "L-"), (10, 2.7, GL2), (11, 1.7, "C"), (12, 1.7, "C+")])
    m.box(-1, -6, 1, 1, -5, 5, "F").box(-2, -6, 2, 2, -5, 4, "F")
    return m.box(-4, -4, 4, -4, -3, 5, "L+")
@item("arrows")
def _():
    m = M()
    for dx, dy, dz in [(-4, 1, 0), (0, 0, 2), (4, 1, 0)]:
        m.box(dx, dy, dz, dx, dy, dz + 15, "#b98a55")
        m.art([".W.", ".W.", "WBb", "W.b"], {"W": "#eef2fa", "B": "#aab2c0", "b": "#8a92a2"}, dx - 1, dz + 15, dy)
        for z in range(0, 4):
            c = "#d8463c" if dx else "#f0ece0"
            m.put(dx - 1, dy, dz + z, c).put(dx + 1, dy, dz + z, c).put(dx, dy - 1, dz + z, c)
    return m.box(-5, -1, 7, 5, 2, 8, "#6e4526").box(-1, -2, 7, 1, -2, 8, "#c9a36a")
@item("bomb")
def _():
    m = M().ell(0, 0, 0, 5.6, 5.6, 5.6, lambda x, y, z: "#55586a" if x < -1 and y < -2 and 1 < z < 4.4 and x > -4 else "#33343f")
    m.lathe([(5, 2.5, "#6b6e80"), (6, 2.3, "#6b6e80")])
    for p in [(0, 0, 7), (0, 0, 8), (1, 0, 9), (2, 0, 10), (3, 0, 10)]:
        m.put(*p, "#c9a36a")
    m.ell(4, 0, 11, 1.2, 1.2, 1.2, "#ffb02e").put(4, 0, 13, "#ff6a1e").put(6, 0, 12, "#ff6a1e").put(4, -1, 11, "#fff3b0").put(6, 0, 10, "#ffb02e").put(2, 0, 13, "#ffb02e")
    return m
@item("rope")
def _():
    m = M(H="#c79e61")
    for k in range(3):
        for i in range(90):
            a = i / 90 * math.tau
            r = 6.3
            for dr in (0, 1):
                m.put(math.cos(a) * (r - dr), math.sin(a) * (r - dr) * .95, k * 2, "H" if (i // 5) % 2 else "H-")
                m.put(math.cos(a + .1) * (r - dr), math.sin(a + .1) * (r - dr) * .95, k * 2 + 1, "H+" if (i // 5) % 2 else "H")
    m.box(-1, -7, 0, 1, -5, 6, "H-").box(-1, -7, 2, 1, -7, 3, "H")
    for i, p in enumerate([(5, -6, 0), (6, -7, 0), (7, -7, 0), (8, -6, 0), (9, -6, 0)]):
        m.box(p[0], p[1], 0, p[0], p[1] + 1, 0, "H" if i % 2 else "H+")
    return m
@item("hook")
def _():
    m = M(B="#aeb6c6", H="#c79e61", G="#d6a63c")
    # три лапы кошки, кольцо и моток верёвки
    m.box(-1, -1, -3, 0, 0, 5, "B").box(-1, -2, -1, 0, -2, 3, "B+").box(-2, -1, 5, 1, 0, 6, "G")
    for sx, sy in ((-1, 0), (1, 0), (0, -1)):
        for k, (r, z) in enumerate([(1, 6), (2, 7), (3, 8), (5, 8), (6, 7), (7, 6), (7, 4), (6, 2)]):
            x, y = sx * r, sy * r
            m.box(x - 1, y - 1, z, x, y, z + 1, "B+" if k in (2, 3) else "B" if k < 6 else "B-")
        m.put(sx * 5, sy * 5, 2, "B+")
    for i in range(48):
        a = i / 48 * math.tau
        for dz in (0, 1):
            m.put(math.cos(a) * 3.4, math.sin(a) * 1.4, -7 + math.sin(a) * 3.2 + dz, "H" if i % 4 < 2 else "H-")
    m.box(-1, 0, -5, 0, 0, -3, "H")
    return m
@item("key")
def _():
    m = M(B="#9aa0ad", G="#d6a63c")
    for i in range(40):
        a = i / 40 * math.tau
        for r in (3.2, 4.0):
            m.put(math.cos(a) * r, 0, 5 + math.sin(a) * r, "B")
            m.put(math.cos(a) * r, 1, 5 + math.sin(a) * r, "B-")
    m.box(-1, 0, -9, 0, 1, 1, "B").box(-1, -1, -8, -1, -1, 1, "B+")
    m.box(1, 0, -9, 3, 1, -8, "B").box(1, 0, -6, 2, 1, -5, "B").box(3, 0, -9, 3, 1, -7, "B-")
    m.box(-2, -1, 0, 1, 2, 1, "G")
    return m
@item("umbrella")
def _():
    m = M(R="#db5c85", L="#ffb8d1", H="#808a9e", G="#59ebff")
    for z in range(0, 7):
        r = 9.2 * math.sqrt(max(0, 1 - (z / 7.2) ** 2))
        for x in range(-10, 11):
            for y in range(-10, 11):
                d = math.hypot(x, y)
                if r - 2.4 < d <= r or (z == 6 and d <= r):
                    a = (math.atan2(y, x) / math.tau * 8 + .5) % 8
                    if z == 0 and abs(a % 1 - .5) < .22:
                        continue
                    m.put(x, y, z + 11, "R" if int(a) % 2 else "L")
    m.box(0, 0, 0, 0, 0, 20, "H").put(0, 0, 21, "G").box(0, 0, 18, 0, 0, 19, "R-")
    return m.box(0, 0, -1, 3, 0, -1, "#6e4526").box(3, 0, 0, 3, 0, 1, "#6e4526").box(0, 0, 0, 0, 0, 2, "#6e4526")
@item("torch")
def _():
    m = haft(M(), 0, 10).box(-1, -1, 9, 2, 2, 12, "#5b4636").box(-1, -1, 11, 2, 2, 11, "#8a8f9c")
    for z, r, c in [(13, 2.4, "#ff6a1e"), (14, 2.8, "#ff7a22"), (15, 2.6, "#ff8c28"), (16, 2, "#ff9c2e"), (17, 1.5, "#ff7a22"), (18, 1, "#ff6a1e"), (19, .8, "#e84a14")]:
        m.ell(.5 + (z > 16) * .5, .5, z, r, r, .6, c)
    return m.ell(.5, -1, 14.5, 1.5, 1.5, 1.8, "#ffe680")
@item("steklyannyy_klinok")
def _():
    m = M(O="#6fe0da", L="#e9fffb", D="#2f9aa0")
    for z in range(18):
        w = 2 if z < 11 else 1 if z < 16 else 0
        s = 1 if z in (5, 6, 12) else 0   # сколы по краю
        for x in range(-w, w + 1):
            c = "L" if x == -w else "D" if x == w else "O"
            if not (s and x == w and w):
                m.put(x, 0, z + 7, c)
        if w:
            m.put(0, -1, z + 7, "L" if z % 5 < 2 else "O").put(0, 1, z + 7, "D")
    m.box(-4, -1, 5, 4, 1, 6, "#d9b277").box(-5, 0, 6, -5, 0, 7, "#d9b277").box(5, 0, 6, 5, 0, 7, "#d9b277").box(0, -2, 5, 0, -2, 6, "O+")
    for z in range(5):
        m.box(0, -1, z, 1, 1, z, "#5b3a22" if z % 2 else "#8a5c38")
    return m.box(0, -1, -1, 1, 1, -1, "O")
@item("sandglass")
def _():
    m = M(O="#6fe0da", L="#e9fffb", D="#2f9aa0", C="#d9b277")
    for bx, by, h, r, dx in ((0, 0, 15, 2.6, .05), (-4, 1, 9, 1.9, -.22), (4, 1, 11, 2.0, .2), (1, -3, 6, 1.6, .1), (-2, -3, 5, 1.3, -.2)):
        for z in range(h + 1):
            q = r * min(1.0, (h - z + .6) / (h * .38))
            cx = bx + dx * z
            for x in range(-3, 4):
                for y in range(-3, 4):
                    if abs(x) + abs(y) * .9 <= q:
                        m.put(cx + x, by + y, z, "L" if x < 0 and y <= 0 and z % 6 < 3 else "D" if x > 0 and y > 0 else "O")
    return m.ell(0, 0, 0, 6.5, 4.5, 1.6, "C")
@item("rye")
def _():
    # сноп: стебли пучком, перехвачены верёвкой, сверху колосья
    m = M()
    for i, (dx, dy, h) in enumerate(((-5, 0, 13), (-3, -2, 15), (0, 0, 17), (0, -3, 14), (3, -1, 16), (5, 1, 13), (-2, 2, 15), (2, 2, 14))):
        k = lambda z: abs(z - 5) / 9 if z > 5 else abs(z - 5) / 16
        for z in range(-4, h - 5):
            m.put(round(dx * (.25 + k(z))), round(dy * (.4 + k(z) * .7)), z, "#c99b3c" if i % 2 else "#dcb255")
        for z in range(h - 5, h + 1):
            x, y = round(dx * (.25 + k(z))), round(dy * (.4 + k(z) * .7))
            w = 1 if h - 5 < z < h else 0
            m.box(x - w, y, z, x + w, y, z, "#f2cd68" if z % 2 else "#e0ab42")
    return m.ell(0, 0, 5, 3, 2.6, 1.2, "#a8583c")
@item("flour")
def _():
    m = M().ell(0, 0, 4, 6.6, 5.6, 6, lambda x, y, z: "#c9ae84" if z < -4 else "#dcc49a" if (x + z) % 5 else "#d1b88c")
    m.lathe([(9, 3.2, "#a8583c"), (10, 3.6, "#dcc49a"), (11, 4.4, "#dcc49a"), (12, 4.2, "#fbf6ea")])
    m.ell(0, 0, 13, 3.2, 3.0, 1.4, "#fffaf0")
    for z, x in ((2, 0), (3, -1), (3, 1), (4, 0), (5, -1), (5, 1), (6, 0)):
        for y in range(-7, 0):
            if (x, y, z) in m.v:
                m.put(x, y, z, "#b98a3a")
                break
    return m
@item("21_rzhanoy_hleb")
def _():
    m = M()
    for x in range(-9, 10):
        for y in range(-5, 6):
            for z in range(0, 8):
                if (x / 9.4) ** 2 + (y / 5.4) ** 2 + (max(0, z - 1) / 7) ** 2 <= 1:
                    top = (x / 9.4) ** 2 + (y / 5.4) ** 2 + (z / 7) ** 2 > 1
                    cut = top and (x + y // 2) % 5 == 0 and abs(x) < 8
                    m.put(x, y, z, "#fbe3b0" if cut else "#c97a34" if z > 3 else "#a85c26" if z > 0 else "#7a3f1c")
    return m
@item("sand_board")
def _():
    # длина вверх (z), верх доски — к зрителю (маленькие y); нос и пятка загнуты
    m = M(C="#c98f4e", O="#3fb6b4", L="#fff2cf")
    for z in range(-17, 18):
        k = abs(z) / 17.0
        w = 4 if k < .62 else 4 - round((k - .62) / .38 * 2.6)
        y = 0 if k < .74 else -1 if k < .9 else -2
        for x in range(-w, w + 1):
            c = "O" if abs(x) == w or k > .94 else "C-" if (z + 40) % 9 == 0 else "C"
            m.put(x, y, z, c).put(x, y + 1, z, "O-")
    for z0 in (-7, 6):   # ремни
        m.box(-3, -1, z0, 3, -1, z0 + 1, "#5b3a22")
    for z, w in ((-1, 0), (0, 1), (1, 2), (2, 1), (3, 0)):   # солнце посередине
        m.box(-w, 0, z - 1, w, 0, z - 1, "L")
    return m
@item("warm_lantern")
def _():
    # огонёк в медной клетке, сверху петля
    m = M(C="#7a5230", L="#fff3c4", O="#ffb04a")
    m.box(-5, -5, -10, 5, 5, -9, "C").box(-4, -4, -8, 4, 4, -8, "C-")
    m.ell(0, 0, -1.5, 3.2, 3.2, 5, "O").ell(0, -1.6, -2.5, 1.9, 1.9, 3, "L")
    for x in (-5, 5):
        for y in (-5, 5):
            m.box(x, y, -8, x, y, 5, "C")
    m.box(-5, -5, 6, 5, 5, 7, "C").box(-3, -3, 8, 3, 3, 9, "C-").box(-1, -1, 10, 1, 1, 10, "C")
    for z, w in ((11, 3), (12, 4), (13, 4), (14, 3)):
        m.box(-w, 0, z, -w, 0, z, "C").box(w, 0, z, w, 0, z, "C")
    return m.box(-2, 0, 15, 2, 0, 15, "C")
@item("glowstick")
def _():
    m = M(O="#7dff8a", L="#eafff0")
    for z in range(0, 17):
        m.lathe([(z, 1.6, "#39424a" if z in (0, 1, 15, 16) else "O")])
    m.box(-1, -2, 4, 0, -2, 12, "L").box(0, 0, 17, 0, 0, 18, "#c0c6d4")
    for p in [(-5, 0, 5), (5, 0, 8), (-4, 0, 13), (4, 0, 14), (5, 0, 2)]:
        m.put(*p, "O+")
    return m
@item("pet")
def _():
    m = M(O="#ffe08a", L="#fff8dc", D="#b98a2e").ell(0, 0, 0, 4.6, 4.6, 4.6, lambda x, y, z: "L" if x < 0 and z > 1 and y < 0 else "O" if z > -2.5 else "D")
    m.box(-2, -5, -1, -2, -4, 1, "#3a2a30").box(2, -5, -1, 2, -4, 1, "#3a2a30").put(-3, -4, -2, "#ff9aa0").put(3, -4, -2, "#ff9aa0")
    for q in (-1, 1):
        for k, (x, z0, z1) in enumerate([(5, 0, 3), (6, 1, 5), (7, 2, 6), (8, 4, 6)]):
            m.box(q * x, 1, z0, q * x, 1, z1, "#ffffff" if k < 3 else "#d8ecff")
    return m
@item("coin")
def _():
    m = M()
    for x in range(-7, 8):
        for z in range(-7, 8):
            r = math.hypot(x, z)
            if r <= 7.3:
                m.box(x, -1, z, x, 1, z, "Y" if r > 5.8 else "Y-")
                if r <= 5.8:
                    m.put(x, -1, z, None).put(x, 1, z, None)
    return m.art(["..YY..", ".YYYY.", ".YY...", ".YYYY.", "...YY.", ".YYYY.", "..YY.."], {"Y": ("Y", 1)}, -3, -3).put(-5, -1, 3, "W+").put(-4, -1, 4, "W+").put(-4, -1, 5, "W+")

# ───── МАТЕРИАЛЫ ─────
GRN, GRN2, GRN3 = "#4c9a3c", "#357a30", "#7cc653"
def stem(m, p, q, c=GRN2):
    return m.line(p, q, c)
@item("bilberry")
def _():
    m = M()
    for x, y, z, r in [(-3, 0, 0, 3.2), (3, 1, 1, 3.2), (0, -3, -1, 3), (0, 2, 4, 2.9)]:
        m.ell(x, y, z, r, r, r, lambda a, b, c: "#7d8fe6" if a < 0 and c > .8 and b < 0 else "#3e4fae" if c > -1 else "#2c3885")
        m.put(x, y, round(z + r), "#1e2560")
    m.ell(4, 0, 7, 3.6, 2, 1, GRN).ell(-3, 1, 7, 3.4, 2, 1, GRN3).line((0, 1, 5), (1, 1, 9), "#6e4526")
    return m
def flower(petal, petal2, core, n=6, lean=0):
    m = M().line((0, 1, -11), (0, 1, 0), GRN2).line((1, 1, -11), (1, 1, -2), GRN)
    for i in range(n):
        a = i * math.tau / n + .3
        m.ell(math.cos(a) * 3.9, 0, 3 + math.sin(a) * 3.9, 2.3, 1.1, 2.3, petal if i % 2 else petal2)
    m.ell(0, -1, 3, 2, 1.5, 2, core)
    return m.ell(3.4, 0, -6, 3, 1.4, 1.4, GRN).ell(-3, 1, -8, 3, 1.4, 1.4, GRN3)
@item("daisy")
def _(): return flower("#ffffff", "#e9eef6", "#ffc933", 8)
@item("violet")
def _():
    m = flower("#a56cf0", "#8647d8", "#ffd84a", 5)
    return m.put(0, -2, 1, "#4a2390").put(-1, -2, 1, "#4a2390").put(1, -2, 1, "#4a2390")
@item("moonflower")
def _():
    m = flower("#a8dcff", "#7fbcf5", "#f4fbff", 6)
    for x, z in [(-6, 8), (6, 9), (7, -1), (-7, 0)]:
        m.put(x, -1, z, "#d6f1ff")
    return m
@item("bluebell")
def _():
    m = M()
    pts = [(-1, 1, -9), (-1, 1, 2), (0, 1, 8), (4, 1, 8), (7, 0, 5)]
    for a, b in zip(pts, pts[1:]):
        m.line(a, b, GRN2)
    for x, z in [(-7, 0), (0, 4), (7, 1)]:
        m.line((x, 0, z + 3), (x, 0, z + 2), GRN2)
        for k, r in [(1, 1.2), (0, 2), (-1, 2.2), (-2, 2.3), (-3, 2.9)]:
            m.ell(x, 0, z + k, r, r, .6, "#6f9bff" if k > -3 else "#a8c4ff")
        m.put(x, 0, z - 4, "#ffe88a")
    return m.line((-1, 1, 3), (-4, 1, 6), GRN2).line((-4, 1, 6), (-7, 0, 4), GRN2).ell(3, 1, -6, 3.4, 1.5, 1.4, GRN).ell(-5, 1, -7, 3, 1.5, 1.4, GRN3)
@item("herb")
def _():
    m = M()
    for x0, x1, h, c in [(-2, -7, 7, GRN), (-1, -4, 11, GRN3), (0, 0, 13, GRN), (1, 4, 11, GRN3), (2, 7, 8, GRN), (0, 2, 9, GRN2), (0, -2, 8, GRN2)]:
        for z in range(h):
            t = z / h
            x = x0 + (x1 - x0) * t * t
            m.box(round(x), -1 if t < .5 else 0, z, round(x) + (1 if t < .75 else 0), 0, z, c)
    m.box(-3, -2, 1, 3, 1, 2, "#c9a36a").put(3, -2, 0, "#c9a36a").put(4, -2, -1, "#c9a36a").box(-2, -1, -3, 2, 0, 0, GRN2)
    return m.put(0, 0, 13, "#d9f29a").put(-4, 0, 11, "#d9f29a").put(5, 0, 11, "#d9f29a")
def shroom(cap, cap2, dot, m=None, x=0, y=0, z=0, s=1.0):
    m = m or M()
    for k in range(0, round(6 * s)):
        m.ell(x, y, z + k, (2.4 - k * .1) * s, (2.4 - k * .1) * s, .6, "#f2ead8" if k else "#d8ccb0")
    m.ell(x, y, z + 5 * s, 6.4 * s, 6.4 * s, 5.4 * s, lambda a, b, c: "" if c < 0 else cap if c > .9 else cap2)
    for a, b, c in [(-3, -4.4, 2.6), (2.4, -4.6, 2.2), (0, -2.6, 4.6), (4.6, -1.4, 2.8), (-4.6, 0, 3), (3, 2, 4), (-2, 2, 5)]:
        m.ell(x + a * s, y + b * s, z + (5 + c) * s, 1.25 * s, 1.25 * s, 1.1 * s, lambda p, q, r: dot)
    return m
@item("mushroom")
def _(): return shroom("#4a86e8", "#e4ecff", "#bfe4ff").add(shroom("#5f9bf5", "#e4ecff", "#d6efff", s=.55), 8, -4, 0)
@item("ore")
def _():
    m = M().ell(0, 0, 0, 6.6, 5.4, 4.8, lambda x, y, z: ("#83807f" if z > 1.5 else "#6b6866") if (round(x) * 3 + round(y) * 5 + round(z) * 7) % 5 else "#918e8c")
    m.ell(4, -2, 3, 3.4, 3, 3, "#7a7775")
    for x, y, z in [(-3, -4, 1), (1, -5, -1), (4, -4, 4), (-1, -2, 4), (6, -2, 1), (-5, -1, -1), (2, 0, 5), (-2, -5, -2)]:
        m.ell(x, y, z, 1.4, 1.4, 1.3, "#d08a58").put(x, y, z + 1, "#f2b98c")
    return m
def _ore(rock, dark, spot, shine):
    m = M().ell(0, 0, 0, 6.6, 5.4, 4.8, lambda x, y, z: (rock if z > 1.5 else dark) if (round(x) * 3 + round(y) * 5 + round(z) * 7) % 5 else dark)
    m.ell(4, -2, 3, 3.4, 3, 3, rock)
    for x, y, z in [(-3, -4, 1), (1, -5, -1), (4, -4, 4), (-1, -2, 4), (6, -2, 1), (-5, -1, -1), (2, 0, 5), (-2, -5, -2)]:
        m.ell(x, y, z, 1.7, 1.7, 1.6, spot).put(x, y, z + 1, shine)
    return m
@item("tower_part")
def _():   # шестерня, болт и моток медной проволоки
    m = M()
    for x in range(-9, 10):
        for z in range(-9, 10):
            r, a = math.hypot(x, z), math.atan2(z, x)
            if 2.4 <= r <= (8.6 if math.cos(a * 8) > .1 else 6.7):
                rust = (x * 3 + z * 5) % 11 in (0, 4) or (x * x + z * 3) % 13 == 0
                m.box(x, -1, z, x, 1, z, "#9a5a34" if rust else "#aab0b4" if r > 6 else "#858d92" if r > 4 else "#c3c9cc")
    for i in range(40):
        a = i / 40 * math.tau
        for k in range(4):
            m.ell(4.5 + math.cos(a) * 3.2, -5 + math.sin(a) * 2.6, -7 + k * 1.5, .8, .8, .8, "#e08a3e" if k % 2 else "#b8622a")
    return m.line((-7, -5, -7), (-3, -5, 0), "#d9d2c2", 1).ell(-7.4, -5, -7.6, 2.2, 1.8, 1.4, "#7d8489")
@item("copper")
def _(): return _ore("#8b8683", "#6f6a69", "#e8793a", "#ffc08a")
@item("star")
def _(): return _ore("#4a4d7c", "#373a62", "#7fd8ff", "#eafaff")
@item("wood")
def _():
    m = M()
    for x in range(-9, 10):
        for y in range(-4, 5):
            for z in range(-4, 5):
                r = math.hypot(y, z)
                if r <= 4.3:
                    end = abs(x) == 9
                    c = ("#e0b277" if round(r) % 2 else "#c08e55") if end and r < 3.6 else "#7a5232" if (y * 2 + z * 3 + x // 4) % 5 else "#5f3e26"
                    m.put(x, y, z, c)
    m.line((2, -3, 3), (4, -5, 8), "#7a5232", 1).ell(5, -5, 9, 2.4, 1, 1.4, "#7fb04a")
    return m.ell(-4, -1, 4, 3.4, 2.4, 1.2, "#6d9a3c")
@item("twig")
def _():
    m = M()
    for a, b, c in (((-10, -4, 4), (10, -2, -5), "#8a5e3c"), ((-9, -3, -5), (9, -1, 6), "#7a5232"), ((9, -3, 0), (-9, 3, 1), "#9a6a42")):
        m.line(a, b, c, 1).put(*a, "#e0b277")
    m.line((2, -2, -1), (5, 2, 3), "#8a5e3c", 0).line((-3, 1, 0), (-6, 5, 3), "#9a6a42", 0)
    return m.ell(6, 3, 4, 1.6, 1, 1.2, "#b9a04a").ell(-7, 6, 4, 1.4, 1, 1.1, "#a8923e")
@item("coal")
def _():
    def c(x, y, z):
        k = (round(x) * 5 + round(y) * 3 + round(z) * 7)
        return "#ff8a2a" if abs((x + z * .6) % 6 - 3) < .55 else "#d9481c" if abs((x - y + z) % 7 - 3) < .5 else "#2b282e" if k % 4 else "#3b373f"
    m = M().ell(0, 0, 0, 6.4, 5.2, 5, c).ell(5, -2, -2, 3.6, 3.4, 3, c).ell(-4, -3, -3, 3.4, 3, 2.4, c)
    return m.ell(-1, -1, 5, 2, 1.6, .8, "#8b868d").put(1, 0, 8, "#ffb545").put(-3, 0, 9, "#ff8a2a").put(4, -1, 7, "#ff8a2a")
@item("campfire")
def _():
    m = M()
    for i in range(10):
        a = i / 10 * math.tau
        m.ell(math.cos(a) * 6.6, math.sin(a) * 6.6, .6, 1.7, 1.7, 1.4, "#8d919e" if i % 2 else "#a5a9b6")
    m.ell(0, 0, .8, 4.6, 4.6, 1.2, lambda x, y, z: "#ff7a1f" if (round(x) * 3 + round(y) * 5) % 4 == 0 else "#2f2b31")
    for i in range(5):
        a = i / 5 * math.tau + .3
        x, y = math.cos(a) * 5, math.sin(a) * 5
        m.line((x, y, 1), (-x * .12, -y * .12, 11), "#7a5232" if i % 2 else "#93653f", 1.1).ell(-x * .12, -y * .12, 11.6, 1.1, 1.1, .7, "#e0b277")
    return m
@item("bone")
def _():
    m = M().line((0, 0, -6), (0, 0, 6), "#e8e0cc", 1.7)
    for q in (-1, 1):
        m.ell(-1.8, 0, q * 7.4, 2.2, 1.9, 2.1, "#f4eedd").ell(1.8, 0, q * 7.4, 2.2, 1.9, 2.1, "#f4eedd")
    return m.put(-1, -2, 1, "#bfb59a").put(0, -2, 0, "#bfb59a").put(0, -2, 2, "#bfb59a")
def tooth(m, c, c2, base, z0=0):
    for i in range(14):
        t = i / 13
        r = 3 * (1 - t) ** .75 + .5
        m.ell(t * t * 6 - 1, 0, 13 - i if z0 else -i, r, r * .9, .6, c if i < 10 else c2)
    m.ell(-1, 0, 13 if z0 else 0, 3.6, 3.2, 1.3, base)
    return m
@item("fang")
def _(): return tooth(M(), "#fbf4e2", "#fffdf5", "#c98a80", 1).ell(-1, 0, 15, 2.8, 2.6, 1, "#a8655c")
@item("goo")
def _():
    m = M().ell(0, 0, 1.5, 6, 5.4, 5.2, lambda x, y, z: "" if z < -2.5 else "#c9ffa0" if x < -1 and y < -1 and 1.2 < z < 4 else "#6fd84a" if z > -1 else "#4fae36")
    m.lathe([(-1, 7.2, "#4fae36"), (-2, 7.8, "#418f2d")])
    for p in [(3, -5, 2), (0, -5, 0), (4, -3, 4)]:
        m.put(*p, "#e6ffd2")
    return m.ell(8, -5, -1, 1.7, 1.7, 1.4, "#6fd84a")
@item("cactus")
def _():
    m = M()
    for x, y, z, rx, rz in [(0, 0, 0, 4.2, 5), (-5, 0, 7, 3.3, 4), (4.5, 0, 8, 3.6, 4.4)]:
        m.ell(x, y, z, rx, 1.9, rz, lambda a, b, c: "#5aa84c" if (round(a) + round(c)) % 3 or b > -1 else "#e8f0c8")
    for x, z in [(-6, 11), (3, 12), (7, 12), (-3, 11)]:
        m.ell(x, 0, z + .5, 1.4, 1.4, 1.7, "#e0407a").put(x, 0, z + 2, "#ffb03a")
    return m
@item("snowberry")
def _():
    m = M().line((0, 1, -8), (0, 1, 8), "#7a5238").line((0, 1, 0), (6, 0, 4), "#7a5238").line((0, 1, -3), (-6, 0, 2), "#7a5238")
    for x, y, z, r in [(-6, -1, 0, 2.7), (6, -1, 2, 2.7), (0, -2, 5, 2.9), (0, -3, -3, 2.6)]:
        m.ell(x, y, z, r, r, r, lambda a, b, c: "#ffffff" if a < 1 and c > 0 else "#d4e2f6" if c > -1.5 else "#a9bfe0").put(x, round(y - r), z - 1, "#5f7fae")
    return m.ell(5, 1, 8, 3.6, 1, 1.8, "#4f9c78").ell(-5, 1, 6, 3.6, 1, 1.8, "#7ac0a0").ell(5, 1, -4, 3.2, 1, 1.6, "#4f9c78")
@item("root")
def _():
    m = M()
    for i in range(14):
        m.ell(math.sin(i * .5) * 1.2, 0, -i, 3.4 * (1 - i / 14) ** .8 + .5, 3.2 * (1 - i / 14) ** .8 + .5, .6, "#e05a2c" if i % 4 else "#b8401c")
    m.line((3, 0, -3), (6, 0, -6), "#c84a22").line((-3, 0, -5), (-6, 0, -9), "#c84a22").line((2, -2, -6), (4, -3, -10), "#c84a22")
    for x in (-3, 0, 3):
        m.line((0, 0, 1), (x * 1.3, 0, 5), GRN).ell(x * 1.4, 0, 6, 1.6, 1.1, 1.8, GRN3 if x else GRN)
    return m
@item("mint")
def _():
    m = M().line((0, 0, -11), (0, 0, 8), "#4c8f5c")
    for i, z in enumerate((-7, -2, 3)):
        r = 5.2 - i * .8
        for sx in (-1, 1):
            m.ell(sx * (r * .9), -.6 * sx, z + 1, r * .75, 1, 2.3, lambda a, b, c, z=z: "#bff0cf" if round(c) == z + 1 else "#4fb27a" if (round(a) + z) % 3 else "#6cc890")
    return m.ell(0, 0, 9, 2, 1.8, 2.6, lambda a, b, c: "#dcd0ff" if (round(a) + round(c)) % 2 else "#b6a0f0")
@item("pumpkin")
def _():
    m = M()
    for i in range(8):
        a = i / 8 * math.tau
        m.ell(math.cos(a) * 4.6, math.sin(a) * 4.6, 0, 3.7, 3.7, 5.6, "#f0952e" if i % 2 else "#e0761e")
    m.ell(-3, -7, 2, 1.4, 1, 1.8, "#ffc763").line((0, 0, 4), (1, 0, 9), "#5d8a3a", 1)
    return m.line((1, 0, 7), (6, -2, 7), GRN2).ell(6, -2, 7, 2.8, 2.2, 1, GRN).put(-4, -2, 7, GRN3)
def seedbag(cloth, dark, fruit, fruit2):   # мешочек с завязкой, на боку вышит плод, рядом зёрна
    m = M().ell(0, 0, -3, 6.2, 5, 6, lambda x, y, z: "" if z < -8 else dark if (round(x) * 3 + round(z)) % 9 == 0 else cloth)
    m.add(M().lathe([(3, 3.2, cloth), (4, 2.6, "#8a5a34"), (5, 2.6, "#8a5a34"), (6, 3.4, cloth), (7, 4.2, cloth)]), 0, 0, 0)
    m.ell(0, -4.8, -3, 2.6, 1.2, 2.6, fruit).put(-1, -6, -2, fruit2).put(0, -5, 0, GRN).put(1, -5, 1, GRN3)
    for x, y in ((-6, -5), (6, -4), (4, -7)):
        m.ell(x, y, -8, 1.2, .8, .8, fruit2)
    return m
@item("seed_bilberry")
def _(): return seedbag("#d9cba8", "#bfae86", "#3e4fae", "#7d8fe6")
@item("seed_mint")
def _(): return seedbag("#cfe0cc", "#aac4a8", "#4fb27a", "#bff0cf")
@item("seed_cactus")
def _(): return seedbag("#e2c08a", "#c49c62", "#5aa84c", "#e0407a")
@item("seed_snowberry")
def _(): return seedbag("#b9cbe2", "#93aacb", "#ffffff", "#e6f0ff")
@item("seed_pumpkin")
def _(): return seedbag("#d8b48a", "#b98e60", "#f0952e", "#ffe0a0")
@item("gryadka")
def _():
    m = M().box(-10, -6, -4, 10, 6, 0, "#7a5232").box(-9, -5, -1, 9, 5, 0, "#4a3022")
    for x in range(-10, 11):
        for y in (-6, 6):
            m.put(x, y, -2, "#5f3e26")
    for x in (-10, 10):
        for y in (-6, 6):
            m.line((x, y, -4), (x, y, 2), "#5f3e26")
    for x in (-6, 0, 6):
        m.line((x, 0, 1), (x, 0, 4), GRN2).ell(x - 2, 0, 5, 2, 1.2, 1, GRN).ell(x + 2, 0, 5, 2, 1.2, 1, GRN3)
    return m
@item("hide")
def _():
    a = [".BB.....BB.", ".BBB...BBB.", "..BBBBBBB..", "..BBWWWBB..", "..BWWWWWB..", "..BWWWWWB..", "..BWWWWWB..", "..BBWWWBB..", ".BBBWWWBBB.", "BBBBBBBBBBB", "BB..BBB..BB", ".....B....."]
    m = M().art(a, {"B": "#8a5a34", "W": "#d8b48a"})
    m.add(M().art(a, {"B": "#744826", "W": "#744826"}), 0, 1, 0)
    return m
@item("meat")
def _():
    m = M().ell(0, 0, 0, 6.4, 3, 5, lambda x, y, z: "#ffe6dc" if (x / 6.4) ** 2 + (z / 5) ** 2 > .72 else "#d8445a" if (round(x + z)) % 5 else "#f29aa4")
    m.ell(-2, -2, 1, 1.9, 1.6, 1.9, "#fff6ea").ell(-2, -3, 1, 1, 1, 1, "#d8b48a")
    return m.ell(6, 0, -3, 2, 1.8, 1.8, "#fff6ea")
@item("treat")
def _():
    m = M().ell(0, 0, 0, 5.2, 4, 4, lambda x, y, z: "#c98a4a" if z > -1 else "#a06a32")
    for q in (-1, 1):
        m.ell(q * 5, 0, 2.2, 2.4, 2.2, 2.2, "#d89a58").ell(q * 5, 0, -2.2, 2.4, 2.2, 2.2, "#b87c40")
    for p in [(-2, -4, 1), (1, -4, 2), (2, -4, -1), (-1, -4, -1), (0, -2, 4), (3, -1, 3), (-3, -1, 3)]:
        m.put(*p, "#ff8fb0" if p[0] % 2 else "#fff0c8")
    return m

# ───── ЕДА ─────
def bowl(fill, fill2, c="#a8703c", c2="#7c4f28", rim="#c98f56"):
    m = M()
    m.lathe([(0, 3.4, c2), (1, 4.6, c2), (2, 5.8, c), (3, 6.6, c), (4, 7.1, c), (5, 7.4, rim)])
    for x in range(-7, 8):
        for y in range(-7, 8):
            if math.hypot(x, y) <= 6.3:
                m.put(x, y, 5, fill if (x * 3 + y * 5) % 7 else fill2)
    return m
def steam(m, z=9):
    for x, k in [(-3, 0), (1, 1), (4, 0)]:
        for i in range(4):
            m.put(x + (i // 2 + k) % 2, 0, z + i + k, "#f2f6fa")
    return m
@item("10_kasha_yagodnaya")
def _():
    m = bowl("#f2e2b8", "#fff2d0").ell(0, 0, 5, 5, 5, 1.8, lambda x, y, z: "#f2e2b8" if z > 0 else "")
    for x, y in [(-3, -2), (0, -4), (2, -1), (-1, 1), (4, -3), (-4, 2)]:
        m.ell(x, y, 7, 1.1, 1.1, 1.1, "#4a5cc0")
    return m.line((3, 3, 6), (8, 4, 12), "#8a5a30").box(8, 4, 12, 9, 5, 13, "#8a5a30")
@item("11_pohlebka_gribnaya")
def _():
    m = bowl("#c98a48", "#e0a860")
    shroom("#4a86e8", "#e4ecff", "#bfe4ff", m, -2, -2, 4, .5)
    m.ell(3, -2, 6, 1.6, 1.4, 1, "#f2ead8").ell(1, 3, 6, 1.8, 1.4, 1, "#5f9bf5").put(4, 1, 6, GRN3).put(-4, 2, 6, GRN3).put(0, -5, 6, GRN3)
    return steam(m, 10)
@item("12_lepyoshki")
def _():
    m = M()
    for i, (x, y) in enumerate([(0, 0), (1, 0), (0, 1), (-1, 0)]):
        z = i * 2
        m.add(M().lathe([(0, 6.6, "#b8803c"), (1, 6.4, "#e8bc74")]), x, y, z)
    for a, b in [(-3, -2), (1, -3), (3, 1), (-1, 2), (-4, 1)]:
        m.put(a - 1, b, 7, "#a86c30")
    return m
@item("13_ragu_ostroe")
def _():
    m = bowl("#b83a1e", "#d8582c", "#5a5e6c", "#44475a", "#7a7f90")
    m.ell(-3, -2, 6, 1.9, 1.7, 1.5, "#7a3e22").ell(2, -3, 6, 1.9, 1.7, 1.5, "#8a4a28").ell(1, 2, 6, 1.9, 1.7, 1.5, "#7a3e22")
    m.line((-1, -1, 7), (3, 0, 7), "#ff3a22").put(4, 0, 7, GRN).put(-4, 1, 6, "#ffb03a").put(4, -2, 6, "#ffb03a").put(-1, -5, 6, GRN3)
    return steam(m, 9)
def jar(fill, fill2, lid, z=10):
    m = M()
    for k in range(0, z):
        m.lathe([(k, 5 if 0 < k < z - 1 else 4.4, fill if k < z - 2 else GL)])
    m.lathe([(z, 5.2, lid), (z + 1, 5, lid)])
    m.box(-4, -4, 2, -4, -3, z - 3, fill2).box(-3, -4, z - 4, -3, -4, z - 3, "#ffffff")
    return m
@item("14_kisel_iz_opuncii")
def _():
    m = M()
    for k in range(0, 10):
        m.lathe([(k, 3.4 + k * .16, "#e0407a" if 0 < k < 8 else GL)])
    m.lathe([(9, 4.2, "#f2709c")]).box(-3, -3, 2, -3, -3, 6, "#ff9cc0")
    return m.line((1, 0, 9), (4, 0, 15), "#ffffff").ell(-3, -1, 10, 1.7, 1.5, 1.7, "#5aa84c").put(-3, -1, 12, "#ffb03a")
@item("15_varenye_snezhnoe")
def _():
    m = jar("#dce6ff", "#ffffff", "#5b86d0")
    for p in [(-2, -5, 3), (1, -5, 5), (3, -4, 2), (-1, -5, 6), (4, -3, 5)]:
        m.put(*p, "#8fa6d8")
    return m.box(-2, -6, 3, 2, -5, 5, "#fff6e0").put(0, -6, 4, "#5b86d0")
def cup(tea, body, body2):
    m = M()
    for k in range(0, 7):
        m.lathe([(k, [3, 4, 4.8, 5.2, 5.4, 5.6, 5.6][k], body if k != 4 else body2)])
    for x in range(-5, 6):
        for y in range(-5, 6):
            if math.hypot(x, y) <= 4.5:
                m.put(x, y, 6, tea)
    for p in [(6, 5), (7, 5), (8, 4), (8, 3), (7, 2), (6, 2)]:
        m.box(p[0], 0, p[1], p[0], 1, p[1], body)
    return m.lathe([(-1, 7, body2), (-2, 5, body)])
@item("16_chay_romashkovyy")
def _():
    m = cup("#e0a83a", "#f4f6fa", "#7fb2e0")
    for a in range(6):
        m.put(-1 + math.cos(a * math.tau / 6) * 1.6, -1 + math.sin(a * math.tau / 6) * 1.6, 7, "#ffffff")
    return steam(m.put(-1, -1, 7, "#ffc933"), 10)
@item("33b_lunnyy_chay")
def _():
    m = cup("#9fd8ff", "#3f4f86", "#cfe6ff")
    for a in range(6):
        m.put(-1 + math.cos(a * math.tau / 6) * 1.6, -1 + math.sin(a * math.tau / 6) * 1.6, 7, "#eef9ff")
    return steam(m.put(-1, -1, 7, "#7fbcf5"), 10)
@item("chay_tishiny")
def _():
    m = cup("#6a4ac0", "#3a3f5c", "#c4b4ff")
    m.put(-1, -2, 7, "#dcd0ff").put(2, 0, 7, "#dcd0ff").put(-2, 1, 7, "#a890f0")
    for i, (x, z) in enumerate([(0, 9), (1, 10), (1, 11), (0, 12), (-1, 13), (0, 14)]):
        m.put(x, 0, z, "#c4b4ff" if i % 2 else "#e6deff")
    return m
@item("17_zharkoe")
def _():
    m = M().lathe([(0, 8, "#d8dce6"), (1, 8.6, "#f4f6fa")])
    m.ell(-1, 0, 4.4, 5.4, 4.2, 3.8, lambda x, y, z: "#e09a4a" if x < 0 and z > 1.4 else "#b8642a" if z > -1 else "#8f4a1e")
    m.line((4, 0, 5), (8, 0, 8), "#fff6ea", 1).ell(8, 0, 9, 1.5, 1.4, 1.5, "#fff6ea")
    return m.ell(4, -5, 2.5, 1.6, 1.4, 1.2, GRN).ell(-5, -5, 2.5, 1.5, 1.4, 1.2, "#e05a2c").ell(0, -7, 2.4, 1.4, 1.3, 1.1, GRN3)
@item("pirog_dorozhnyy")
def _():
    m = M()
    for x in range(-8, 9):
        for y in range(-7, 8):
            if math.hypot(x, y) <= 7.6:
                for z in range(0, 5):
                    m.put(x, y, z, "#c98a48" if z in (0, 4) else "#a83a5c" if math.hypot(x, y) < 6.6 else "#b87838")
    for x in range(-7, 8):
        for y in range(-7, 8):
            r = math.hypot(x, y)
            if r <= 6.4:
                m.put(x, y, 5, "#e8b46a" if x % 4 == 0 or y % 4 == 0 else "#8f2a4a")
            elif r <= 7.6:
                m.put(x, y, 5, "#e8b46a" if (x + y) % 3 else "#c98a48")
    for x in range(1, 9):
        for y in range(-8, 0):
            if y < -x * .35 and x > -y * .25:
                for z in range(0, 6):
                    m.put(x, y, z, None)
    return m
@item("brew")
def _():
    m = M().ell(0, 0, 4, 6.4, 6.4, 5, lambda x, y, z: "" if z > 2 else "#3c3e4c")
    m.lathe([(7, 6.6, "#5a5e70")])
    for x in range(-5, 6):
        for y in range(-5, 6):
            if math.hypot(x, y) <= 5.2:
                m.put(x, y, 7, "#e09a40" if (x * 3 + y * 5) % 6 else "#f2bc68")
    m.ell(-2, -1, 8, 1.5, 1.4, .8, GRN).ell(2, 1, 8, 1.4, 1.3, .8, "#4a5cc0")
    for i in range(24):
        a = i / 23 * math.pi
        m.put(math.cos(a) * 6.6, 0, 7 + math.sin(a) * 6, "#8a8fa2")
    return m

# ───── РЕЛИКВИИ ─────
@item("relic_horn")
def _():
    m = M()
    for i in range(16):
        t = i / 15
        r = 3.6 * (1 - t) ** .7 + .5
        m.ell(-6 + 12 * math.sin(t * 1.5), 0, -5 + 12 * (1 - math.cos(t * 1.5)) * .95, r, r, r * .8, "#f6eed8" if i > 10 else "#dcc8a0" if i % 3 else "#c4aa7c")
    return m.ell(-6.5, 0, -5, 1.8, 4, 3.8, "#c9a24a").ell(-7.6, 0, -5, 1.3, 3, 2.8, "#3a2a22")
@item("relic_coffee")
def _(): return steam(cup("#4a2a18", "#e8e2d8", "#b8463a").ell(-1, -1, 6.4, 2, 2, .6, "#a87850"), 10)
@item("relic_metronome")
def _():
    m = M()
    for z in range(0, 14):
        w = 5 - z * .24
        for x in range(-6, 7):
            for y in range(-4, 5):
                if abs(x) <= w and abs(y) <= w * .75:
                    m.put(x, y, z, "#8a4f28" if z > 1 else "#5e3218")
    m.box(-3, -4, 2, 3, -4, 9, "#f4e6c0").box(-3, -3, 3, 3, -3, 9, "#f4e6c0")
    return m.line((0, -5, 2), (5, -5, 14), "#c0c6d4").ell(3, -5, 10, 1.4, 1.1, 1.4, "#ffd94d")
@item("relic_mushroom")
def _(): return shroom("#e0333e", "#f4ead8", "#fff6ea")
@item("relic_needle")
def _():
    m = M().box(0, 0, 0, 0, 0, 19, "#dfe6f2").box(1, 0, 6, 1, 0, 17, "#aab4c6").box(-1, 0, 15, -1, 0, 18, "#dfe6f2").box(1, 0, 15, 1, 0, 18, "#aab4c6").put(0, 0, 16, None).put(0, 0, 17, None)
    for i, p in enumerate([(0, -1, 17), (1, -1, 16), (2, -1, 15), (3, 0, 14), (4, 0, 12), (4, 0, 11), (3, 0, 9), (2, -1, 8), (1, -1, 7), (0, -1, 6), (-1, -1, 6), (-2, 0, 5), (-3, 0, 4), (-3, 0, 2)]):
        m.put(*p, "#e0405a")
    return m
@item("relic_rubber")
def _():
    return M().ell(0, 0, 0, 6.6, 6.6, 6.6, lambda x, y, z: "#ffffff" if abs(z - x * .4) < 1.1 else "#ffd0e4" if x < -2 and z > 2 and y < 0 else "#ff73b3" if z > x * .4 else "#5ab4ff")
@item("relic_lens")
def _():
    m = M()
    for i in range(80):
        a = i / 80 * math.tau
        m.box(round(math.cos(a) * 5.4), -1, round(math.sin(a) * 5.4) + 6, round(math.cos(a) * 5.4), 1, round(math.sin(a) * 5.4) + 6, "#c9a24a")
    m.ell(0, 0, 6, 4.8, 1, 4.8, lambda x, y, z: "#f0dcff" if x + z > 3 or -3.4 < x - z + 0 < -2 else "#bf73ff")
    return m.line((-4, 0, 1), (-8, 0, -4), "#6e4526", 1.2)
def flameheart(c, c2, tip):
    return heart(M(), c, c2)
def heart(m, c, c2, hi="#ffffff", y=2.6):
    a = [".cc...cc.", "chhc.cccc", "chccccccc", "ccccccccc", "ccccccccc", ".ccccccd.", "..ccccd..", "...ccd...", "....d...."]
    n = len(a)
    for j, r in enumerate(a):
        for i, ch in enumerate(r):
            if ch != ".":
                e = min(i - len(r) + len(r.lstrip(".")) + 1, len(r.rstrip(".")) - i, 3)
                h = 1 if e <= 1 or j in (0, n - 1) else 2
                for d in range(-h, h + 1):
                    m.put(i - 4, d, n - j, {"c": c, "h": hi if d == -h else c, "d": c2}[ch])
    return m
@item("relic_fire")
def _():
    m = heart(M(), "#ff5a26", "#c8321a", "#ffd9a0")
    for x, z, h in [(-2, 10, 3), (0, 9, 5), (2, 10, 4), (3, 10, 2)]:
        for k in range(h):
            m.box(x + (k > 1), 0, z + k, x + (k > 1), 1 if k < 2 else 0, z + k, "#ffb02e" if k < h - 1 else "#ffe680")
    return m
def spike(m, x, z0, h, r, c, c2, dx=0):
    for i in range(h):
        t = i / h
        m.ell(x + dx * t, 0, z0 + i, r * (1 - t * .8), r * (1 - t * .8), .6, c2 if i > h * .7 or i % 5 == 2 else c)
    return m
@item("relic_ice")
def _():
    m = spike(M(), 0, 0, 16, 2.6, "#8cf2ff", "#e8fdff")
    spike(m, -3, 0, 9, 1.7, "#74dcf2", "#d8f8ff", -3)
    return spike(m, 3, 0, 10, 1.7, "#74dcf2", "#d8f8ff", 3).lathe([(0, 5, "#b8d4e4"), (-1, 5.8, "#94b4c8")])
@item("relic_bomb")
def _():
    m = M().ell(0, 0, 0, 5.6, 4.8, 5, lambda x, y, z: "#c98a4a" if z > -2 else "#a86e36").lathe([(5, 2.4, "#c98a4a"), (6, 3.2, "#dca464"), (4, 3, "#e0402e")])
    m.box(2, -4, 4, 2, -4, 5, "#e0402e").art([".kkk.", "kkkkk", "kwkwk", ".kkk.", ".k.k."], {"k": ("#2a2430", 0)}, -2, -3, -5)
    return m.put(0, 0, 7, "#c9a36a").put(1, 0, 8, "#c9a36a").ell(2, 0, 10, 1.2, 1.2, 1.2, "#ffb02e")
@item("relic_triple")
def _():
    m = M()
    for x, y, c in [(-4, 1, "#ffe64d"), (4, 1, "#ffd02e"), (0, -2, "#fff080")]:
        for z in range(0, 13):
            m.add(M().lathe([(z, 2.5, "#8a6a20" if z in (0, 6, 12) else c)]), x, y, 0)
        m.add(M().lathe([(12, 1.4, "#2a2430")]), x, y, 0)
    return m
@item("relic_fang")
def _():
    m = tooth(M(), "#fff6ea", "#ff5a66", "#e08a90", 1)
    return m.put(5, 0, -2, "#e0203a").put(5, 0, -3, "#e0203a")
@item("relic_orbs")
def _():
    m = M().ell(0, 0, 0, 3.4, 3.4, 3.4, lambda x, y, z: "#d8ecff" if x < 0 and z > 0 and y < 0 else "#66b3ff")
    for i in range(70):
        a = i / 70 * math.tau
        m.put(math.cos(a) * 7.4, math.sin(a) * 6.6, math.sin(a + .6) * 3, "#c8d4e8")
    return m.ell(6, -4, 0, 1.9, 1.9, 1.9, "#fff0a0")
@item("relic_eye")
def _():
    m = M().ell(0, 0, 0, 6.6, 5, 5, lambda x, y, z: "#ffd94d" if z > -1 else "#d8a82e")
    m.ell(0, -4, 0, 2.9, 1.6, 2.9, "#fff6d8").ell(0, -5, 0, 1.9, 1.2, 1.9, "#b8641e").ell(0, -6, 0, 1, 1, 1, "#1b1520")
    return m.put(-1, -6, 1, "#ffffff")
@item("relic_giant")
def _():
    m = M()
    for z in range(0, 9):
        m.lathe([(z, 4.6, "#c9a24a" if z % 7 else "#9a7830")])
    for z, r in [(9, 4.4), (10, 4.4), (11, 4.1), (12, 3.7), (13, 3), (14, 2.1), (15, 1.1)]:
        m.lathe([(z, r, "#73ff73" if z < 14 else "#c8ffc0")])
    return m.box(-3, -3, 10, -3, -3, 12, "#d8ffd0")
@item("relic_chalice")
def _():
    m = M().lathe([(0, 4.2, "#c9a24a"), (1, 3, "#c9a24a"), (2, 1.5, "#a8842e"), (3, 1.5, "#c9a24a"), (4, 2.2, "#c9a24a"), (5, 1.5, "#a8842e"), (6, 2.6, "#c9a24a"), (7, 4.4, "#e0bc5a"), (8, 5.2, "#e0bc5a"), (9, 5.5, "#e0bc5a"), (10, 5.6, "#e0bc5a"), (11, 5.8, "#fff0a8")])
    m.lathe([(11, 4.7, "#4d80ff")]).ell(-1, -1, 11.4, 1.7, 1.7, .6, "#a8c8ff").put(0, -6, 8, "#4d80ff").put(-3, -5, 8, "#e0405a").put(3, -5, 8, "#e0405a")
    return m
@item("relic_rage")
def _():
    m = heart(M(), "#a81e30", "#6e101e", "#e06070")
    return m.line((-2, -2, 8), (0, -2, 5), "#2a0a10").line((0, -2, 5), (-1, -2, 4), "#2a0a10").line((-1, -2, 4), (1, -2, 2), "#2a0a10")
@item("relic_clover")
def _():
    m = M().line((0, 1, 0), (2, 1, -8), GRN2)
    for sx, sz in [(1, 1), (-1, 1), (1, -1), (-1, -1)]:
        m.ell(sx * 3.4, 0, sz * 3.4 + 1, 3.1, 1.3, 3.1, "#4cc25a").ell(sx * 2.4, -1, sz * 2.4 + 1, 1.3, 1, 1.3, "#a4f08c")
    return m
@item("relic_feather")
def _():
    m = M()
    for i in range(18):
        t = i / 17
        x = round(math.sin(t * 1.4) * 5)
        w = round(3.4 * math.sin(min(1, t * 1.25 + .06) * math.pi) ** .7) if i > 3 else 0
        for k in range(-w, w + 1):
            if (i + abs(k)) % 6 == 0 and abs(k) > 1:
                continue
            m.put(x + k, 0, i, "#ffffff" if k < 0 else "#dfe9f6")
        m.put(x, -1, i, "#a8c4e4")
    return m
def book(c, c2, page="#f4ead0", clasp="#e0bc5a"):
    m = M().box(-5, -2, 0, 5, 2, 13, c).box(-4, -1, 0, 5, 1, 13, page).box(5, -2, 0, 5, -2, 13, c).box(-5, -2, 0, -5, 2, 13, c2)
    m.box(5, -1, 1, 5, 1, 12, page).box(-4, -1, 13, 4, 1, 13, page)
    for x, z in [(-4, 0), (5, 0), (-4, 13), (5, 13)]:
        m.put(x, -2, z, clasp)
    return m
@item("relic_grimoire")
def _():
    m = book("#7a2f9a", "#54206c")
    return m.art(["..G..", ".GOG.", "GOLOG", ".GOG.", "..G.."], {"G": "#e0bc5a", "O": "#66ddff", "L": "#ffffff"}, -2, 4, -3).box(5, -1, 6, 6, 1, 7, "#e0bc5a")
@item("relic_heart2")
def _():
    return heart(M(), "#e62846", "#a81a34").add(heart(M(), "#ff8aa0", "#e0607c"), 5, 4, 3)
def skull(m, c, c2, eye):
    m.ell(0, 0, 5, 5.4, 5.4, 5, lambda x, y, z: c if z > -3 else c2).box(-3, -4, -1, 3, 1, 1, c2)
    for q in (-1, 1):
        m.box(min(q * 2, q * 3), -6, 3, max(q * 2, q * 3), -4, 5, "#1b1520").put(q * 2, -5, 4, eye).put(q * 2, -4, 4, eye)
    m.box(0, -6, 1, 0, -5, 2, "#1b1520")
    for x in (-2, 0, 2):
        m.box(x, -4, -1, x, -4, 0, "#5a5048")
    return m
@item("relic_whisper")
def _():
    m = skull(M(), "#f0e9da", "#d8ceb4", "#8cc8ff")
    return m.put(7, -3, 1, "#b8dcff").put(8, -3, 3, "#b8dcff").put(8, -3, 0, "#b8dcff").put(9, -3, 5, "#dceeff")
@item("relic_trophy")
def _():
    m = skull(M(), "#ffdc9e", "#e0b468", "#ff5a3a")
    m.add(M().lathe([(0, 6, "#6e4526"), (1, 5.4, "#8a5a34")]), 0, 0, -4)
    for q in (-1, 1):
        for i, (x, z) in enumerate([(5, 8), (6, 9), (7, 10), (7, 11), (7, 12), (6, 13)]):
            m.box(q * x, 0, z, q * x, 1 if i < 4 else 0, z, "#f4ead0" if i > 3 else "#d8c49a")
    return m
@item("relic_coin")
def _():
    m = ALL["coin"]()
    return m.art(["G.G", "GGG", ".G."], {"G": "#4cc25a"}, 4, 5, -2).put(5, -2, 4, "#357a30")
@item("relic_chaos")
def _():
    m = M()
    for x in range(-5, 6):
        for y in range(-5, 6):
            for z in range(0, 11):
                if (abs(x) == 5) + (abs(y) == 5) + (z in (0, 10)) < 2:
                    m.put(x, y, z, "#ff4dff" if z == 10 or y == -5 else "#c832d8")
    for x, z in [(-3, 8), (3, 8), (0, 5), (-3, 2), (3, 2)]:
        m.box(x, -5, z, x, -5, z, "#ffffff")
        m.put(x + (1 if x <= 0 else -1), -5, z, "#ffffff")
    for y, z in [(-3, 8), (3, 2), (0, 5)]:
        m.box(5, y, z, 5, y + (1 if y < 1 else -1), z, "#fff07a") if y < 1 else m.box(5, y - 1, z, 5, y, z, "#fff07a")
    return m.box(-1, -1, 10, 1, 1, 10, "#66ffe0")
@item("relic_thorns")
def _():
    m = M().ell(0, 0, 0, 7, 6, 5.6, lambda x, y, z: "" if z < 0 else "#4f8a4a" if (round(x) // 3 + round(y) // 3) % 2 else "#6fae5a").lathe([(0, 7.2, "#d8c49a"), (-1, 6.4, "#b89c68")])
    for x, y, z in [(0, -5, 3), (-4, -3, 4), (4, -3, 4), (0, 0, 6), (-3, 3, 5), (3, 3, 5), (6, 0, 2), (-6, 0, 2), (3, -5, 1), (-3, -5, 1)]:
        m.ell(x, y, z, 1.3, 1.3, 1.3, "#d8c49a").line((x, y, z), (x * 1.3, y * 1.3, z * 1.2 + 1), "#fff6ea")
    return m
def scroll(c, ink, seal):
    m = M()
    for z in range(1, 13):
        for x in range(-5, 6):
            m.put(x, 0, z, c)
    for z in (0, 13):
        m.line((-6, 0, z), (6, 0, z), "#e8d4a0", 1.3).put(-7, 0, z, "#8a4f28").put(7, 0, z, "#8a4f28")
    return m
@item("relic_contract")
def _():
    m = scroll("#f4e6c4", "", "")
    for z, n in [(11, 7), (9, 8), (7, 6)]:
        m.box(-4, -1, z, -4 + n, -1, z, "#5a4436")
    m.ell(2, -1, 4, 2.1, 1.1, 2.1, "#c81e2e").put(2, -2, 4, "#ff7080")
    return m.line((-4, -1, 4), (-1, -1, 5), "#c81e2e").put(-3, -1, 3, "#c81e2e")
@item("relic_tmap")
def _():
    m = scroll("#ecd49a", "", "")
    for p in [(-4, 3), (-3, 4), (-1, 5), (0, 7), (2, 8)]:
        m.put(p[0], -1, p[1], "#8a5a34")
    m.box(-4, 0, 8, -2, 0, 10, "#7cc0a0").box(1, 0, 2, 3, 0, 4, "#8fb86a")
    return m.art(["R.R", ".R.", "R.R"], {"R": "#d8262e"}, 2, 9, -1)
@item("relic_magnet")
def _():
    m = M()
    for i in range(50):
        a = math.pi + i / 49 * math.pi
        for r in (4, 5, 6):
            m.box(round(math.cos(a) * r), -1, round(math.sin(a) * r), round(math.cos(a) * r), 1, round(math.sin(a) * r), "#d8333a")
    for q in (-1, 1):
        m.box(min(q * 4, q * 6), -1, 0, max(q * 4, q * 6), 1, 4, "#d8333a").box(min(q * 4, q * 6), -1, 5, max(q * 4, q * 6), 1, 7, "#e8ecf4")
    return m.put(0, 0, 8, "#ffd94d").put(-2, 0, 10, "#ffd94d").put(3, 0, 11, "#ffd94d")
@item("relic_hourglass")
def _():
    m = M().lathe([(0, 5.4, "#8a5a34"), (1, 5, "#a87444"), (14, 5, "#a87444"), (15, 5.4, "#8a5a34")])
    for z in range(2, 14):
        r = 1.2 + abs(z - 7.5) * .55
        m.lathe([(z, r, "#ffdc8a" if z < 5 or 8 <= z < 11 else GL)])
    m.box(0, -1, 4, 0, -1, 7, "#ffdc8a")
    for x, y in [(-4, -2), (4, -2), (0, 4), (4, 2), (-4, 2)]:
        m.box(x, y, 1, x, y, 14, "#8a5a34")
    return m
@item("relic_storm")
def _():
    m = M().ell(0, 0, 5, 7, 4.4, 4.4, lambda x, y, z: "#8a94b0" if z > 0 else "#66708c").ell(-4, 0, 4, 4, 3.6, 3, "#a8b2cc").ell(4, -1, 4, 4, 3.4, 3, "#98a2be")
    m.ell(0, -4, 5, 2.8, 1.5, 2.4, "#ffffff").ell(0, -5, 5, 1.5, 1.1, 1.6, "#ffd94d").put(0, -6, 5, "#1b1520")
    return m.art(["..YY", ".YY.", "YYYY", "..Y.", ".Y..", ".Y.."], {"Y": ("#fff259", 0)}, -2, -6, -1)
@item("relic_venom")
def _():
    m = tooth(M(), "#f4f6e0", "#73ff4d", "#4a8a3a", 1)
    return m.put(5, 0, -2, "#73ff4d").put(5, 0, -3, "#73ff4d").put(6, 0, -5, "#73ff4d")
@item("relic_double")
def _():
    m = M()
    for q, y in ((-1, -1), (1, 1)):
        for i in range(15):
            x = q * (i - 7) * .8
            c = "#eef2fa" if i > 4 else "#d6a63c" if i == 4 else "#7a4c2a"
            m.box(round(x), y, i, round(x) + 1, y, i, c)
            m.put(round(x) + 1, y, i, "#aab4c8" if i > 4 else c)
        x = q * -2.4
        m.line((x - 2, y, 4 + 2 * q), (x + 3, y, 4 - 2 * q), "#d6a63c")
    return m
@item("relic_spirit")
def _():
    m = M()
    for z in range(0, 13):
        r = 4.6 if z < 8 else 4.6 * math.sqrt(max(0, 1 - ((z - 7) / 6) ** 2))
        for x in range(-5, 6):
            for y in range(-5, 6):
                if math.hypot(x, y) <= r and not (z == 0 and (x + 9) % 3 == 0) and not (z == 1 and (x + 9) % 3 == 0 and abs(x) > 2):
                    m.put(x, y, z, "#eef6ff" if z > 2 else "#c4dcf8")
    m.box(-2, -5, 7, -2, -4, 8, "#3a4a70").box(2, -5, 7, 2, -4, 8, "#3a4a70").put(-3, -4, 6, "#ffb8d0").put(3, -4, 6, "#ffb8d0").put(0, -5, 6, "#3a4a70")
    m.box(-7, -1, 5, -5, 0, 6, "#eef6ff").box(5, -1, 5, 7, 0, 6, "#eef6ff")
    return m
@item("relic_crystal")
def _():
    m = M()
    for z in range(0, 17):
        r = min(z * .8 + .8, 4, (16 - z) * .8 + .8)
        for x in range(-4, 5):
            for y in range(-4, 5):
                if abs(x) + abs(y) <= r * 1.25 and max(abs(x), abs(y)) <= r:
                    m.put(x, y, z, "#a8c4ff" if x < 0 and y < 0 and z > 5 else "#4d80ff" if x < 1 else "#3a62d8")
    return m
@item("relic_greed")
def _():
    m = M()
    for z in range(0, 9):
        for i in range(90):
            a = i / 90 * math.tau
            peak = 3 + 5 * (1 - abs((a / math.tau * 6) % 1 - .5) * 2)
            if z <= peak:
                m.put(math.cos(a) * 6.4, math.sin(a) * 6.4, z, "#ffd84a" if z not in (0, 2) else "#d8a02a")
    for i in range(6):
        a = (i + .5) / 6 * math.tau
        m.ell(math.cos(a) * 6.4, math.sin(a) * 6.4, 9, 1.2, 1.2, 1.2, "#e0405a" if i % 2 else "#5ab4ff")
        m.put(math.cos(a) * 7, math.sin(a) * 7, 1, "#4cc25a")
    return m
@item("relic_glass")
def _():
    m = M()
    for i in range(16):
        r = 3.2 if i not in (0, 15) else 3.8
        for y in range(-4, 5):
            for z in range(-4, 5):
                if math.hypot(y, z) <= r and (math.hypot(y, z) > 1.6 or i < 2):
                    m.put(i - 6, y, z + 6 + round(i * .25), "#ccffff" if (i + z) % 5 else "#ffffff")
    for y in (-4, 4):
        for a in range(40):
            q = a / 40 * math.tau
            m.put(-1 + math.cos(q) * 3.8, y, 3.6 + math.sin(q) * 3.8, "#8a5a34")
        m.line((-4, y, 4), (2, y, 4), "#a87444").line((-1, y, 0), (-1, y, 7), "#a87444").put(-1, y, 4, "#d6a63c")
    return m
@item("relic_bloodbath")
def _():
    m = M()
    for z in range(0, 5):
        for x in range(-8, 9):
            for y in range(-5, 6):
                d = (x / 8.4) ** 2 + (y / 5.4) ** 2
                if d <= 1 and (z == 0 or d > .66):
                    m.put(x, y, z + 1, "#f4f6fa" if z < 4 else "#d8a83a")
                elif d <= .66:
                    m.put(x, y, z + 1, "#c81e38" if (x + y) % 5 else "#f0506a") if z == 3 else None
    for x, y in [(-5, -3), (5, -3), (-5, 3), (5, 3)]:
        m.put(x, y, 0, "#d8a83a")
    return m.ell(1, 0, 6, 1.6, 1.4, 1.6, "#ff8a9c").box(-7, 0, 6, -7, 0, 8, "#c0c6d4").box(-6, 0, 8, -5, 0, 8, "#c0c6d4").put(-5, 0, 6, "#c81e38")
@item("relic_bigheart")
def _():
    m = heart(M(), "#ff8099", "#e05c78", "#ffffff")
    big = M()
    for (x, y, z), c in m.v.items():
        big.box(x * 2, y, z * 2, x * 2 + 1, y, z * 2 + 1, c)
    return big.paint(lambda x, y, z: None).add(M().art([".W.", "WWW", ".W."], {"W": "#ffffff"}, 2, 9, -3))
@item("relic_sharp")
def _():
    m = M().box(-7, -3, 0, 7, 3, 3, "#8f949e").box(-7, -3, 3, 7, 3, 3, "#b8bdc8").box(-7, -3, 0, 7, 3, 0, "#6e4526")
    m.line((-6, -1, 5), (6, -1, 9), "#eef2fa").line((-6, -1, 6), (6, -1, 10), "#aab4c8").line((-6, -1, 4), (3, -1, 7), "#ffffff")
    m.line((-9, -1, 4), (-7, -1, 5), "#7a4c2a", 1)
    return m.put(3, -3, 5, "#ffd94d").put(5, -4, 6, "#fff3b0").put(1, -4, 5, "#ffb02e").put(7, -3, 7, "#ffd94d")
@item("relic_quiver")
def _():
    m = M()
    for z in range(0, 13):
        m.lathe([(z, 3.2 + z * .06, "#c9a24a" if z in (1, 11) else "#7a4a2a" if z % 5 else "#5e361e")])
    m.lathe([(12, 2.6, "#1b1520")])
    for x, y, h, c in [(-2, 0, 5, "#e0405a"), (0, -2, 6, "#f0ece0"), (2, 0, 5, "#5ab4ff"), (0, 1, 7, "#ffd94d")]:
        m.box(x, y, 12, x, y, 12 + h, "#b98a55").box(x - 1, y, 14 + h - 4, x + 1, y, 12 + h, c)
    return m.line((4, 0, 2), (6, 0, 6), "#5e361e").line((6, 0, 6), (4, 0, 11), "#5e361e")

# ───── ПОСЫЛКИ ─────
def parcel(c, band, w=6, d=5, h=9, label=True):
    m = M().box(-w, -d, 0, w, d, h, c)
    dark = "#%02x%02x%02x" % tuple(int(v * .82) for v in rgb(c))
    for z in (0, h):
        m.box(-w, -d, z, w, -d, z, band).box(w, -d, z, w, d, z, band).box(-w, d, z, w, d, z, band).box(-w, -d, z, -w, d, z, band)
    for x in (-w, w):
        m.box(x, -d, 0, x, -d, h, band).box(x, d, 0, x, d, h, band)
    for x in range(-w + 1, w):
        if x % 4 == 0 and x:
            m.box(x, -d, 1, x, -d, h - 1, dark).box(x, -d + 1, h, x, d - 1, h, dark)
    return m
@item("cargo_poteryannaya")
def _():
    m = M().box(-6, -4, 0, 6, 4, 8, "#c4a06c").box(-1, -4, 0, 0, 4, 8, "#d8463c").box(-6, -1, 8, 6, 0, 8, "#d8463c").box(-1, -5, 0, 0, -5, 8, "#d8463c").box(6, -1, 0, 6, 0, 8, "#d8463c")
    m.ell(-3, -1, 10, 2, 1.2, 1.5, "#f0605a").ell(2, -1, 10, 2, 1.2, 1.5, "#f0605a").box(-1, -1, 9, 0, 0, 10, "#b8322c")
    return m.box(2, -5, 2, 4, -5, 4, "#fff6e0").put(3, -5, 3, "#5a4436")
@item("cargo_drova")
def _():
    m = M()
    for k, (y, z) in enumerate(((-3, 2), (1, 2), (4, 3), (-1, 5), (3, 6), (1, 9))):   # поленья лежат вдоль x
        r = 2.1 if k % 2 else 1.8
        for x in range(-8, 9):
            for a in range(-3, 4):
                for b in range(-3, 4):
                    d = math.hypot(a, b)
                    if d <= r:
                        end = x in (-8, 8)
                        m.put(x, y + a, z + b, ("#e2bd84" if d < 1.2 else "#c99a62") if end else ("#6b4a34" if (a + b + x // 3) % 4 else "#7d5940"))
    for x in (-4, 4):
        for (_x, y, z) in [q for q in m.v if q[0] == x]:
            for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if (x, y + a, z + b) not in m.v:
                    m.put(x, y + a, z + b, "#d8b98a")
    return m
@item("cargo_posuda")
def _():
    m = parcel("#b98a55", "#8a6034", 7, 5, 6)
    m.box(-6, -4, 6, 6, 4, 6, "#e8d49a")
    for x in range(-5, 6, 2):
        m.put(x, (x * 3) % 5 - 2, 7, "#f2e4b0")
    m.add(M().lathe([(0, 2.6, "#7fb2e0"), (1, 3, "#ffffff"), (2, 3.2, "#ffffff"), (3, 3.2, "#7fb2e0")]).lathe([(3, 2.2, "#dce6f0")]), -3, 0, 7)
    return m.box(3, -3, 7, 3, 3, 9, "#ffffff").box(3, -2, 10, 3, 2, 11, "#ffffff").box(5, -3, 7, 5, 3, 9, "#7fb2e0").box(5, -2, 10, 5, 2, 11, "#7fb2e0")
@item("cargo_led")
def _():
    m = parcel("#8fb4cc", "#5f8298", 6, 5, 6).box(-5, -4, 6, 5, 4, 6, "#dff6ff")
    m.box(-4, -3, 7, -1, 0, 9, "#a8ecff").box(1, -2, 7, 4, 1, 10, "#c8f6ff").box(-3, 2, 7, 0, 4, 9, "#c8f6ff").put(-4, -3, 9, "#ffffff").put(1, -2, 10, "#ffffff")
    return m.box(-3, -5, 0, -3, -5, -2 + 1, "#a8ecff").put(4, -5, -1, "#a8ecff").put(4, -5, -2, "#a8ecff")
@item("cargo_sazhenec")
def _():
    m = M().lathe([(0, 3.4, "#b8603a"), (1, 3.8, "#c8704a"), (2, 4.2, "#c8704a"), (3, 4.6, "#c8704a"), (4, 5.2, "#d88058"), (5, 5.2, "#d88058")]).lathe([(5, 4.2, "#4a3020")])
    m.box(0, 0, 6, 0, 0, 13, "#7a5238").line((0, 0, 9), (3, 0, 11), "#7a5238").line((0, 0, 8), (-3, 0, 10), "#7a5238")
    m.ell(0, 0, 15, 3.2, 3, 2.8, GRN3).ell(4, 0, 12, 2.2, 2, 1.8, GRN).ell(-4, 0, 11, 2.2, 2, 1.8, GRN)
    return m.box(-1, -5, 2, 1, -5, 3, "#fff6e0")
@item("cargo_zhernov")
def _():
    m = M()
    for x in range(-8, 9):
        for z in range(-8, 9):
            r = math.hypot(x, z)
            if 2 < r <= 8.3:
                a = int((math.atan2(z, x) / math.tau * 12) % 12)
                m.box(x, -2, z, x, 2, z, "#a4a6ae" if r > 7 else "#8d9099")
                if r < 7 and (math.atan2(z, x) / math.tau * 12) % 1 < .3:
                    m.put(x, -2, z, "#6e717a")
    return m
@item("cargo_fonar")
def _():
    m = M().lathe([(0, 5, "#5a5e70"), (1, 4.6, "#6e7388"), (11, 4.8, "#6e7388"), (12, 3.8, "#5a5e70"), (13, 2.2, "#5a5e70")])
    for z in range(2, 11):
        m.lathe([(z, 3.9, "#ffd35a" if 3 < z < 9 else "#ffeaa8")])
    m.ell(0, -2.6, 6, 1.9, 2, 2.6, "#fff8d8").ell(2.6, -.5, 6, 2, 1.9, 2.6, "#fff8d8")
    for x, y in [(-3, -3), (3, -3), (-3, 3), (3, 3)]:
        m.box(x, y, 2, x, y, 10, "#5a5e70")
    for i in range(20):
        a = i / 19 * math.pi
        m.put(math.cos(a) * 3, 0, 13 + math.sin(a) * 4, "#c0c6d4")
    return m
@item("cargo_provodka")
def _():
    m = M().lathe([(0, 7, "#b98a55"), (1, 7, "#a87444"), (9, 7, "#a87444"), (10, 7, "#c99a62")])
    for z in range(2, 9):
        m.lathe([(z, 5.6, "#e07a3a" if z % 2 else "#b85a24")])
    m.lathe([(10, 1.6, "#2a2430")])
    for i, p in enumerate([(5, -3, 3), (6, -4, 2), (7, -5, 1), (8, -5, 0), (9, -4, 0), (10, -4, 0)]):
        m.put(*p, "#e07a3a" if i < 5 else "#ffd94d")
    return m
@item("cargo_pisma")
def _():
    m = M().ell(0, 0, 3, 6.4, 5, 5.4, lambda x, y, z: "" if z < -3 else "#a88a5c" if z > -1 else "#8f7248").lathe([(8, 3.4, "#a88a5c"), (9, 4, "#bfa070"), (7, 3.6, "#7a4a2a")])
    m.box(-3, -1, 9, 1, -1, 13, "#ffffff").box(-1, 1, 9, 4, 1, 12, "#f4ead0").put(-1, -2, 11, "#d8354a").line((-3, -2, 13), (-1, -2, 11), "#c8ccd8").line((1, -2, 13), (-1, -2, 11), "#c8ccd8")
    return m.box(-3, -6, 2, 2, -5, 5, "#ffffff").line((-3, -6, 5), (-1, -6, 3), "#b8bcc8").line((2, -6, 5), (0, -6, 3), "#b8bcc8").put(-0, -6, 3, "#d8354a")
@item("cargo_pech")
def _():
    m = M().box(-5, -4, 2, 5, 4, 10, "#4a4c58").box(-6, -5, 11, 6, 5, 11, "#5e6070").box(-6, -5, 2, 6, 5, 2, "#5e6070")
    for x in (-5, 5):
        for y in (-4, 4):
            m.box(x, y, 0, x, y, 1, "#33343f")
    m.box(-3, -5, 4, 3, -5, 8, "#33343f").box(-2, -5, 5, 2, -5, 7, "#ff8c28").box(-1, -5, 5, 1, -5, 6, "#ffe680").box(0, -5, 5, 0, -5, 7, "#33343f").put(4, -5, 6, "#d6a63c")
    return m.add(M().lathe([(z, 1.6, "#5e6070" if z != 5 else "#33343f") for z in range(0, 7)]), 3, 2, 12)
@item("cargo_semena")
def _():
    m = M()
    for x, y, c, k in [(-4, 1, "#d8c49a", GRN3), (4, 1, "#c4a878", "#ffc933"), (0, -4, "#e4d4b0", "#e0508a")]:
        m.ell(x, y, 2.6, 3.6, 3.2, 3.8, lambda a, b, q, c=c: "" if q < -2.6 else c).add(M().lathe([(6, 1.8, "#8a5a34"), (7, 2.5, c)]), x, y, 0)
        m.box(x - 1, y - 4, 2, x + 1, y - 3, 3, k).put(x, y - 4, 4, k)
    return m.put(3, -7, 0, "#8a5a34").put(-4, -5, 0, "#8a5a34").put(5, -5, 0, "#8a5a34")
@item("cargo_lampy")
def _():
    m = parcel("#b98a55", "#8a6034", 7, 5, 5).box(-6, -4, 5, 6, 4, 5, "#e8d49a")
    for x, y in [(-4, -2), (0, -2), (4, -2), (-2, 2), (2, 2)]:
        m.add(M().lathe([(0, 1.3, "#8a8f9c"), (1, 1.3, "#8a8f9c"), (2, 1.7, "#fff0a8"), (3, 2.2, "#fff6c8"), (4, 2.2, "#ffffff"), (5, 1.4, "#ffffff")]), x, y, 5)
    return m
@item("cargo")
def _(): return parcel("#b98a55", "#8a6034")

# ───── ДЕЛА В КОЛЕСЕ (config/wheel.tres): значки того, чего нет в рюкзаке ─────
@item("do_fire")
def _():
    m = M()
    for i in range(10):
        a = i / 10 * math.tau
        m.ell(math.cos(a) * 6.4, math.sin(a) * 6.4, .6, 1.6, 1.6, 1.3, "#8d919e" if i % 2 else "#a5a9b6")
    for a in (.4, 1.5, 2.6):
        x, y = math.cos(a) * 5, math.sin(a) * 5
        m.line((x, y, 1), (-x, -y, 3), "H" if a > 1 else "C", .9)
    for z in range(3, 15):
        r = 3.9 * math.sin(min(1, (z - 1) / 5) * math.pi / 2) * (1 - (z - 3) / 13) + .3
        dx = math.sin(z * .7) * .8
        m.ell(dx, 0, z, r, r, .6, "#ff7a1f" if z < 12 else "#ffb23a")
        if z < 11:
            m.ell(dx, -1.6, z, r * .66, r * .66, .6, "#ffd34d" if z > 6 else "#fff2b0")
    return m
@item("do_tent", "tent")   # та же палатка: кнопка колеса и готовая вещь
def _():   # прямые скаты, белый перёд и светящийся вход, как в scripts/common/tent_straight.gd
    m = M()
    for z in range(0, 13):
        w = round((13 - z) * .72)
        for y in range(-8, 8):
            for x in (-w, w):
                c = "#2b303d" if y in (-8, 7) or z == 0 else "#ffb352" if z == 2 else "#2b7296"
                m.put(x, y, z, c).put(x - (1 if x > 0 else -1 if x < 0 else 0), y, z, c)
        for x in range(-w + 2, w - 1):
            m.put(x, 6, z, "#dcded6")
            if abs(x) > min(3, (10 - z) * .7):
                m.put(x, -7, z, "#dcded6")
            elif abs(x) > min(3, (10 - z) * .7) - 1:
                m.put(x, -7, z, "#ffb352")
    for y in (-8, 7):
        for x in (-1, 1):
            m.put(x, y, 13, "#2b303d").put(x * 2, y, 14, "#2b303d")
    m.box(0, -8, 13, 0, 7, 13, "#2b303d")
    return m.box(-7, -6, 0, 7, 5, 0, "#565a63").box(-4, 2, 1, 4, 4, 2, "#cc732e")
@item("do_sit")
def _():
    m = M().lathe([(0, 6.6, "#6b4226"), (1, 6, "#7a4c2a"), (2, 5.6, "#8c5a34"), (3, 5.6, "#7a4c2a"), (4, 5.6, "#8c5a34"), (5, 5.7, "#7a4c2a")])
    m.lathe([(6, 5.7, "#8c5a34"), (6, 4.9, "#e6c48c"), (6, 3.6, "#cfa568"), (6, 2.5, "#e6c48c"), (6, 1.2, "#cfa568")])
    m.ell(-6, -3, .6, 2, 1.6, 1.6, "#5f9a48").ell(5, -5, .4, 1.8, 1.4, 1.3, "#74b257")
    return m.put(4, -6, 2, "#ffffff").put(-6, -5, 2, "#ffe27a")
@item("do_album")
def _():
    m = book("#2f7d78", "#1f5a58")
    y = min(p[1] for p in m.v)
    for x, z in [(-1, 6), (0, 6), (1, 6), (-1, 5), (0, 5), (1, 5), (0, 4), (-2, 8), (0, 9), (2, 8)]:   # след лапы
        m.put(x, y, z + 1, "#ffe9b0")
    return m
@item("do_next")
def _():
    m = M().box(-1, 0, 0, 0, 1, 17, "#7a4c2a").box(-1, 0, 5, -1, 0, 17, "#8c5a34")
    for z in range(11, 16):
        k = 2 - abs(z - 13)
        m.box(-5, -1, z, 5 + k, -1, z, "#e6c48c" if z % 2 else "#d8b478")
    for z in range(6, 10):
        k = 1 if z in (7, 8) else 0
        m.box(-6 - k, -1, z, 4, -1, z, "#c99a62" if z % 2 else "#b98a55")
    return m.ell(0, 0, 0, 4, 3, 1.4, "#74b257")
@item("cleaner")
def _():
    m = M().add(M().lathe([(0, 3, "#3f6fb0"), (1, 3.4, "#4a86c8"), (8, 3.4, "#4a86c8"), (9, 3, "#3f6fb0"), (10, 1.2, "#c8ced8")] + [(z, 3.4, "#4a86c8" if z != 5 else "#e8edf5") for z in range(2, 8)]), -4, 0, 0)
    m.line((-4, 0, 11), (0, -1, 12), "#33343f").line((0, -1, 12), (3, -1, 6), "#33343f")
    return m.line((2, -1, 5), (8, -1, 12), "#c8ced8", .8).box(1, -1, 3, 2, -1, 5, "#5a5e70").ell(9, -1, 13, 1.4, 1.4, 1.4, "#6edcff").put(11, -1, 15, "#bff0ff").put(10, -1, 16, "#bff0ff").put(12, -1, 13, "#bff0ff")

# ───── ЧУДЕСА (config/wonders) ─────
@item("wonder_firefly")
def _():
    # банка пустая внутри: стекло — редкими гранями, посередине огонёк
    m = M(O="#8be9ff", L="#eafcff", H="#7a4c2a")
    for z in range(0, 13):
        r = 5.4 if 1 <= z <= 10 else 4.6
        for i in range(56):
            a = i / 56 * math.tau
            x, y = round(math.cos(a) * r), round(math.sin(a) * r)
            if y > 1 or z in (0, 12) or abs(x) >= 5 or (x == -3 and 3 < z < 10):
                m.put(x, y, z, "#d8f2f4" if x == -3 or z in (0, 12) else "#a9d3da")
    m.lathe([(0, 4.6, "#a9d3da"), (13, 4.4, "H"), (14, 4.8, "H+"), (15, 4.8, "H"), (16, 3.6, "H-")])
    m.ell(0, 0, 6, 2.4, 2.2, 2.4, "O").ell(0, -1, 6.5, 1.4, 1.6, 1.4, "L")
    m.put(-2, -2, 10, "O+").put(3, -1, 3, "O+").put(2, -2, 9, "L")
    return m.box(-4, -5, 11, 4, -5, 11, "#e2574c").box(3, -6, 9, 3, -6, 10, "#e2574c").box(4, -6, 8, 4, -6, 9, "#c4463d")
@item("wonder_bell")
def _():
    m = M(G="#e0b04a").lathe([(0, 6.6, "G-"), (1, 6.4, "G"), (2, 5.4, "G"), (3, 4.8, "G"), (4, 4.6, "#7fa7c9"), (5, 4.4, "G"), (6, 4.3, "G"), (7, 4.1, "G"), (8, 3.8, "G"), (9, 3.2, "G+"), (10, 2.2, "G+")])
    m.ell(0, 0, -1, 1.6, 1.6, 1.6, "#8a5a2c").box(-3, -4, 5, -3, -4, 8, "#fff0c0").box(-4, -5, 2, -4, -4, 3, "#fff0c0")
    for i in range(24):
        a = i / 24 * math.tau
        m.put(math.cos(a) * 2.3, 0, 13 + math.sin(a) * 2.3, "G-")
    return m.box(-1, -1, 12, 1, 1, 12, "#4f7fae").line((1, -1, 12), (5, -2, 8), "#4f7fae").line((-1, -1, 12), (-5, -2, 9), "#5f92c4")
@item("wonder_striders")
def _():
    # сапожки, а от подошвы в стороны — тонкие лапки водомерки
    b = boot(M(W="#4fb3b0", B="#2f7f86", G="#1f4f5a"), lambda x, y, z: "W" if z > 8 else "B", "B", "G", 11)
    m = pair(b)
    xs = [p[0] for p in m.v]
    x0, x1 = min(xs), max(xs)
    for sx, x in ((-1, x0), (1, x1)):
        for y in (-3, 2):
            m.line((x, y, 2), (x + sx * 3, y, 4), "#bfeee6").line((x + sx * 3, y, 4), (x + sx * 6, y, 0), "#bfeee6")
            m.box(x + sx * 6 - 1, y, 0, x + sx * 6 + 1, y, 0, "#e8fffa")
    return m
@item("wonder_cloak")
def _():
    m = M()
    for z in range(0, 17):
        w = 3 + round((16 - z) * .34)
        for x in range(-w, w + 1):
            y = round(math.sin(x * 1.1) * .8 + (16 - z) * .1)
            c = "#ffffff" if (x + z // 5) % 4 == 0 else "#dbe9fa" if (x + z // 5) % 4 < 3 else "#b7cdea"
            m.put(x, y, z, c).put(x, y + 1, z, "#9db8dc")
    for cx, r in ((-8, 2.6), (-4, 3.2), (0, 3.4), (4, 3.2), (8, 2.6)):   # понизу облако
        m.ell(cx, 0, 0, r, 2.8, r * .8, lambda x, y, z: "#ffffff" if z > -.6 else "#cfe0f5")
    for x in (-3, -2, 2, 3):
        m.ell(x, 0, 17, 1.6, 1.8, 1.4, "#ffffff")
    return m.box(-1, -2, 16, 1, -2, 17, "#f0c24b")
@item("wonder_mushroom")
def _():
    m = M(R="#e2607f", L="#fff4e8")
    m.lathe([(0, 2.8, "#e9d9c4"), (1, 2.6, "L"), (2, 2.3, "L"), (3, 2.2, "L"), (4, 2.3, "L"), (5, 2.6, "#e9d9c4")])
    m.ell(0, 0, 6, 8, 8, 5.4, lambda x, y, z: "" if z < 0 else "#ffd7c2" if z < 1 else "R")
    for x, y, z in ((-3, -6, 9), (3, -5, 10), (0, -7, 7), (6, -4, 8), (-6, -3, 8), (0, -2, 11), (-3, 1, 11), (4, 1, 11)):
        m.ell(x, y, z, 1.3, 1.3, 1.0, "#fff4e8")
    return m
@item("wonder_springs")
def _():
    m = M(B="#c9ced8", G="#e8a33c")
    for cx in (-4, 4):
        for i in range(150):
            t = i / 150
            a = t * math.tau * 4
            m.put(cx + math.cos(a) * 2.7, math.sin(a) * 2.7, 2 + t * 12, "B+" if math.sin(a) < -.3 else "B" if math.sin(a) < .5 else "B-")
        for z in (0, 1, 15, 16):
            for x in range(-3, 4):
                for y in range(-3, 4):
                    if x * x + y * y <= 10:
                        m.put(cx + x, y, z, "G" if z in (1, 15) else "G-")
        m.box(cx, 0, 2, cx, 0, 14, "#7d8696")
    return m.box(-1, -1, 7, 1, 0, 8, "#7d8696").ell(8, -3, 15, 1.6, 1.2, 1.6, "#fff2b8")
@item("wonder_mirror")
def _():
    m = M(G="#d9ae52")
    for x in range(-7, 8):
        for z in range(-8, 9):
            d = (x / 6.4) ** 2 + (z / 7.6) ** 2
            if d <= 1:
                m.put(x, 0, z + 12, "G" if d > .66 else "#a9d8ee" if x + z > 1 else "#d7f1fb").put(x, 1, z + 12, "G-")
                if d > .66:
                    m.put(x, -1, z + 12, "G+" if z > 0 else "G")
    # в зеркале виден дом с тёплым окном
    m.art(["..R..", ".RRR.", "RRRRR", ".WYW.", ".WWW."], {"R": "#c9584c", "W": "#fff1d6", "Y": "#ffc64a"}, -2, 9, 0)
    m.box(-1, 0, 0, 1, 1, 4, "G").box(-1, -1, 1, 1, -1, 2, "G-").ell(0, 0, -1, 1.8, 1.4, 1.6, "G+")
    return m.ell(0, 0, 21, 1.6, 1.2, 1.4, "#e2607f")
@item("wonder_thread")
def _():
    m = M(R="#d8343f", H="#a8743f")
    for z in (0, 1, 12, 13):
        m.lathe([(z, 4.8, "H" if z in (0, 12) else "H+")])
    for z in range(2, 12):
        r = 3.8 + (.5 if 3 < z < 10 else 0)
        m.lathe([(z, r, "R" if z % 2 else "R-")])
    m.lathe([(14, 1.2, "H-")]).box(-2, -5, 5, -1, -5, 8, "#ff7f86")
    m.line((4, -2, 4), (7, -3, 1), "R").line((7, -3, 1), (9, -2, 5), "R").line((9, -2, 5), (11, -2, 9), "R")
    return m.line((10, -2, 7), (12, -2, 15), "#d5dbe6").put(12, -2, 16, "#ffffff")
@item("wonder_coil")
def _():
    # подкова магнита, обмотанная медью; к концам летят искры
    m = M(R="#c94848", B="#dfe4ec", C="#c67a3c")
    for i in range(60):
        a = i / 59 * math.pi
        for r in (5, 6, 7):
            for y in (-1, 0, 1):
                m.put(math.cos(a) * r, y, 6 - math.sin(a) * r, "R" if r < 7 else "R-")
    for sx in (-1, 1):
        x0, x1 = (5, 7) if sx > 0 else (-7, -5)
        m.box(x0, -1, 6, x1, 1, 10, "R").box(x0, -1, 11, x1, 1, 14, "B")
        for z in range(5, 11, 2):
            m.box(x0 - 1, -2, z, x1 + 1, 2, z, "C").box(x0, -1, z, x1, 1, z, "C-")
    for x, z in ((-2, 14), (1, 12), (0, 17), (3, 16)):
        m.put(x, 0, z, "#9fe8ff")
    return m.put(-2, 0, 15, "#e6fbff").put(1, 0, 13, "#e6fbff")


# ───── СВОЙ ДОМ (config/home_parts, scripts/dungeon/12x_home.gd) ─────
def _hut(roof="#a94f3d"):
    m = M()
    m.box(-7, -6, 0, 7, 6, 0, "#8f8d90").box(-6, -5, 1, 6, 5, 8, "#e0c9a3")
    for x in (-6, 6):
        for y in (-5, 5):
            m.box(x, y, 1, x, y, 8, "#6b452b")
    m.box(-6, -5, 8, 6, 5, 8, "#6b452b")
    for k in range(7):
        m.box(-8 + k, -7 + k, 9 + k, 8 - k, 7 - k, 9 + k, roof if k % 2 else "#c0604c")
    m.box(-1, -6, 1, 1, -5, 5, "#548580").put(1, -6, 3, "#e6b859")
    for x in (-4, 4):
        m.box(x - 1, -6, 4, x + 1, -6, 6, "#6b452b").put(x, -6, 5, "#ffe9a8")
    return m
@item("do_home", "home_0")
def _():
    return _hut()
@item("home_1")
def _():
    m = _hut("#8d8a86")
    m.box(-1, -9, 11, 1, -9, 17, "#7ddf8a").box(-3, -9, 13, 3, -9, 15, "#7ddf8a")
    return m
@item("home_2")
def _():
    m = M()
    m.box(-5, 8, 0, 5, 9, 9, "#6b452b").box(-5, -9, 0, 5, -8, 5, "#6b452b").box(-5, -8, 1, 5, 8, 2, "#99703f")
    m.box(-4, -8, 3, 4, 8, 4, "#f0e6d1").box(-3, 4, 5, 3, 7, 6, "#fffaf0").box(-5, -8, 3, 5, 2, 5, "#6fa39e").box(-5, 1, 3, 5, 3, 5, "#f5e6c7")
    return m
@item("home_3")
def _():
    m = M()
    m.box(-7, -4, 0, 7, 4, 6, "#99703f").box(-7, -4, 7, 7, 4, 7, "#5a3a24").box(-7, -4, 8, 7, 4, 9, "#ab8150").box(-6, -3, 10, 6, 3, 10, "#b78d5b")
    for x in (-5, 5):
        m.box(x, -5, 0, x, 4, 10, "#6b452b")
    return m.box(-1, -5, 5, 1, -5, 8, "G")
@item("home_4")
def _():
    m = M(R="#c94848")
    m.box(-5, -5, 0, 5, 5, 1, "#6b452b").box(-3, -3, 2, 3, 3, 8, "#99703f").box(-5, -5, 9, 5, 5, 10, "#6b452b").box(-4, -4, 11, 4, 4, 11, "R")
    return m.lathe([(12, 2, "G-"), (13, 1, "G"), (14, 2, "G"), (15, 3, "G"), (16, 3, "G+"), (17, 3, "G")])
@item("home_5")
def _():
    m = M()
    for i in range(48):
        a = i / 48 * math.tau
        for z in range(0, 4 + i % 2):
            for r in (7, 8):
                m.put(math.cos(a) * r, math.sin(a) * r, z, "#a97c4c" if (i // 4 + z) % 2 else "#8a6238")
    m.lathe([(0, 6, "#b8ae5e"), (1, 6, "#c9bf6e"), (2, 5, "#eda899")])
    return m
@item("home_6")
def _():
    m = M()
    for k in range(4):
        m.box(-8 + k * 4, -8, 2, -5 + k * 4, 7, 3, "#a97c4c" if k % 2 else "#99703f")
    return m.box(-8, -8, 0, 7, 7, 1, "#8f8d90")
def _wall():
    m = M()
    m.box(-7, -1, 1, 7, 1, 15, "#e0c9a3").box(-8, -2, 0, 8, 2, 1, "#6b452b").box(-8, -2, 15, 8, 2, 16, "#6b452b")
    return m.box(-8, -2, 0, -7, 2, 16, "#6b452b").box(7, -2, 0, 8, 2, 16, "#6b452b")
@item("home_7")
def _():
    return _wall()
@item("home_8")
def _():
    m = _wall().box(-3, -2, 5, 3, 1, 11, "#6b452b").box(-2, -2, 6, 2, 1, 10, "#ffe9a8").box(0, -2, 6, 0, -2, 10, "#6b452b")
    return m.box(-6, -2, 5, -4, -2, 11, "#548580").box(4, -2, 5, 6, -2, 11, "#548580")
@item("home_9")
def _():
    return _wall().box(-4, -2, 1, 4, 1, 13, "#6b452b").box(-3, -3, 1, 3, 1, 12, "#548580").put(2, -4, 6, "#e6b859")
@item("home_10")
def _():
    m = M()
    for k in range(7):
        m.box(-9 + k, -8 + k, k, 9 - k, 8 - k, k, "#a94f3d" if k % 2 else "#c0604c")
    return m
def _picket(m, x, h, c):
    m.box(x - 1, -1, 1, x, 0, h, c).box(x - 1, -1, h + 1, x - 1, 0, h + 1, c)
@item("home_11")
def _():
    m = M()
    m.box(-8, 0, 4, 8, 1, 5, "#8a6238").box(-8, 0, 9, 8, 1, 10, "#8a6238")
    for k, x in enumerate((-4, -1, 2, 5)):
        _picket(m, x, 11 + k % 2, "#d2a877" if k % 2 else "#c39763")
    for x in (-8, 7):
        m.box(x, -1, 0, x + 1, 1, 13, "#99703f")
    return m
@item("home_12")
def _():
    m = M()
    for x in (-9, 8):
        m.box(x, -1, 0, x + 1, 1, 15, "#8a6238").box(x - (x < 0), -2, 16, x + 1 + (x > 0), 2, 16, "#d2a877")
    m.box(-7, 0, 4, 7, 1, 5, "#8a6238").box(-7, 0, 9, 7, 1, 10, "#8a6238")
    for k, x in enumerate((-6, -3, 0, 3, 6)):
        _picket(m, x + 1, 12 - abs(k - 2), "#d2a877" if k % 2 else "#c39763")
    return m.box(5, -3, 7, 6, -2, 8, "#e6b859")
@item("home_13")
def _():
    m = M()
    for cx, cy, r in ((-4, -4, 4), (4, -3, 3), (3, 5, 4), (-5, 5, 3)):
        for x in range(-r, r + 1):
            for y in range(-r, r + 1):
                d = math.hypot(x, y)
                if d <= r + .3:
                    m.box(cx + x, cy + y, 0, cx + x, cy + y, 1, "#7a5232" if d > r - .8 else "#b98a55" if 1 < d < 2.2 else "#d2a877")
    return m
@item("home_14")
def _():
    m = M()
    m.box(-2, -2, 0, 2, 2, 1, "#6b452b").box(0, 0, 2, 1, 1, 17, "#8a6238").box(1, 0, 15, 7, 1, 16, "#8a6238")
    m.box(4, -2, 7, 8, 2, 7, "#3c383c").box(4, -2, 13, 8, 2, 13, "#3c383c").box(5, -1, 8, 7, 1, 12, "#ffd98f")
    for x in (4, 8):
        for y in (-2, 2):
            m.box(x, y, 8, x, y, 12, "#3c383c")
    return m
@item("home_15")
def _():
    m = M()
    for x in (-7, 6):
        m.box(x, -3, 0, x + 1, 3, 4, "#8a6238").box(x, 3, 5, x + 1, 3, 12, "#8a6238")
    m.box(-9, -4, 5, 9, -2, 5, "#d2a877").box(-9, -1, 5, 9, 1, 5, "#c39763").box(-9, 2, 5, 9, 3, 5, "#d2a877")
    return m.box(-9, 2, 7, 9, 2, 9, "#c39763").box(-9, 2, 11, 9, 2, 13, "#d2a877")
@item("home_16")
def _():
    m = M()
    m.box(0, 0, 0, 0, 0, 14, "#8a6238").box(-8, 0, 10, 8, 0, 10, "#8a6238").box(-3, -1, 5, 3, 1, 11, "#5c80b8").box(1, -2, 7, 2, -2, 8, "#db6e5c")
    for s in (-1, 1):
        m.box(min(s * 4, s * 6), -1, 9, max(s * 4, s * 6), 1, 11, "#4f70a4").box(min(s * 7, s * 9), 0, 9, max(s * 7, s * 9), 0, 11, "#edc76b")
    m.box(-2, -1, 3, 2, 1, 4, "#edc76b").box(-2, -2, 12, 2, 2, 16, "#f2dba3").put(-1, -3, 14, "#29211f").put(1, -3, 14, "#29211f")
    return m.box(-5, -5, 17, 5, 5, 17, "#edc76b").box(-3, -3, 18, 3, 3, 18, "#cc5c52").box(-3, -3, 19, 3, 3, 21, "#edc76b")
@item("home_17")
def _():
    m = M()
    m.box(-8, -5, 0, 8, 5, 3, "#99703f").box(-7, -4, 3, 7, 4, 3, "#6a4a36")
    for x in (-4, 0, 4):
        m.box(x, 0, 4, x, 0, 6, "#5da05a").box(x - 1, 0, 7, x + 1, 0, 7, "#7cc474").put(x, -1, 7, "#7cc474").put(x, 1, 7, "#7cc474")
    return m
@item("leika")
def _():
    m = M()
    m.lathe([(z, 5, "#7fb3c4" if z in (0, 9) else "#5f97ab") for z in range(0, 10)]).lathe([(9, 4, "#8fd3f0")])
    m.line((4, 0, 3), (11, 0, 11), "#5f97ab", 1.1).box(11, -2, 11, 12, 2, 13, "#7fb3c4")
    for k in range(13):
        a = k / 12 * math.pi
        m.box(-5 - math.sin(a) * 4, 0, 5 + math.cos(a) * 5, -5 - math.sin(a) * 4, 1, 5 + math.cos(a) * 5, "#c39763")
    return m
@item("home_move")
def _():
    m = M()
    for a in range(4):
        dx, dy = ((1, 0), (0, 1), (-1, 0), (0, -1))[a]
        for k in range(1, 9):
            m.box(dx * k - abs(dy), dy * k - abs(dx), 0, dx * k + abs(dy), dy * k + abs(dx), 2, "#f0c27a")
        for w in range(4):
            q = 9 + w
            m.box(dx * q - abs(dy) * (3 - w), dy * q - abs(dx) * (3 - w), 0, dx * q + abs(dy) * (3 - w), dy * q + abs(dx) * (3 - w), 2, "#ffd98f")
    return m
@item("home_undo")
def _():
    m = M()
    m.line((-6, 0, 0), (4, 0, 12), "H", .9).box(1, -2, 10, 9, 2, 14, "B")
    return m.box(0, -1, 11, 0, 1, 13, "B-").box(-8, -3, 0, 8, 3, 0, "C")

@item("dream_seed")
def _():
    """семя грёз: тёплое зерно в скорлупке с двумя ростками, вокруг три искры"""
    m = M()
    def grain(x, y, z):
        if x * x + y * y + (z - 1) ** 2 < 5:
            return "#fffbe6"
        return "#fff0bd" if z > 2.5 else "#ffd982" if z > -1 else "#f2b45c"
    m.ell(0, 0, 6, 4.2, 4.2, 5.4, grain)
    for x in range(-6, 7):            # чашечка: пять лепестков скорлупы, снизу целая
        for y in range(-6, 7):
            for z in range(0, 7):
                r = math.hypot(x, y) / 5.4
                q = ((z - 6) / 6.6)
                if .80 < r * r + q * q <= 1.12 and z <= 3 + 2.4 * math.cos(math.atan2(y, x) * 5):
                    m.put(x, y, z, "#6f5a9e" if z < 2 else "#8d78c4" if z < 4 else "#b3a2e6")
    m.line((0, 0, 11), (0, 0, 13), "#8fd6a8")
    for sx in (-1, 1):                # два листика
        for k in range(1, 6):
            h = 13 + [0, 1, 2, 2, 1, 0][k]
            w = [0, 0, 1, 1, 1, 0][k]
            for y in range(-w, w + 1):
                m.put(sx * k, y, h, "#c6f5d2" if y == 0 else "#8fe0b4")
    return m


if __name__ == "__main__":
    force = "--force" in sys.argv
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    os.makedirs(OUT, exist_ok=True)
    n = 0
    for name, f in ALL.items():
        if (want and name not in want) or (os.path.exists(os.path.join(OUT, name + ".vox")) and not force):
            continue
        f().save(name)
        n += 1
    print("Записано моделей: %d из %d" % (n, len(ALL)))
