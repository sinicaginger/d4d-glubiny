#!/usr/bin/env python3
"""Сундуки: models/chest/*.vox (MagicaVoxel). Объекты: box — короб, lid — крышка (закрытая, на своём месте),
coins — монеты: видны, пока крышка открывается. В каждом файле три объекта.
Запуск: python3 tools/chest_models.py. Готовый файл не перезаписывается, перезаписать — с --force."""
import math, os, struct, sys

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "models", "chest")
W, D, H, L = 30, 20, 13, 9          # ширина, глубина, высота короба и крышки, кубиков
rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def save(name, parts):
    pal, num = [(128, 128, 128)] * 256, {}
    chunks, nodes = b"", b""
    ch = lambda t, d: t + struct.pack("<II", len(d), 0) + d
    st = lambda s: struct.pack("<I", len(s.encode())) + s.encode()
    dic = lambda d: struct.pack("<I", len(d)) + b"".join(st(k) + st(v) for k, v in d.items())
    trn = lambda i, child, attr, fr: ch(b"nTRN", struct.pack("<I", i) + dic(attr) + struct.pack("<iiiI", child, -1, 0, 1) + dic(fr))
    nodes += trn(0, 1, {}, {}) + ch(b"nGRP", struct.pack("<I", 1) + dic({}) + struct.pack("<I", len(parts)) + b"".join(struct.pack("<I", 2 + k * 2) for k in range(len(parts))))
    for k, (nm, v) in enumerate(parts):
        lo = [min(p[a] for p in v) for a in range(3)]
        size = [max(p[a] for p in v) - lo[a] + 1 for a in range(3)]
        pts = b""
        for p, c in sorted(v.items()):
            if c not in num:
                num[c] = len(num) + 1
                pal[num[c]] = rgb(c)
            pts += bytes([p[0] - lo[0], p[1] - lo[1], p[2] - lo[2], num[c]])
        chunks += ch(b"SIZE", struct.pack("<III", *size)) + ch(b"XYZI", struct.pack("<I", len(v)) + pts)
        nodes += trn(2 + k * 2, 3 + k * 2, {"_name": nm}, {"_t": "%d %d %d" % tuple(lo[a] + size[a] // 2 for a in range(3))})
        nodes += ch(b"nSHP", struct.pack("<I", 3 + k * 2) + dic({}) + struct.pack("<II", 1, k) + dic({}))
    body = chunks + nodes + ch(b"RGBA", b"".join(bytes(pal[k % 256]) + b"\xff" for k in range(1, 257)))
    with open(os.path.join(OUT, name + ".vox"), "wb") as f:
        f.write(b"VOX " + struct.pack("<I", 150) + b"MAIN" + struct.pack("<II", 0, len(body)) + body)


def chest(wood, seam, band, band2, lock, keyhole, bands, gem=None, wide=1, rough=True, inside="#2a1c16"):
    x0, x1, y0, y1 = -W // 2, W // 2 - 1, -D // 2, D // 2 - 1
    def plank(u, k):
        # доски: у каждой свой тон, волокна — редкие тёмные штрихи
        if k % 4 == 3:
            return seam
        t = (k // 4 * 7 + 3) % len(wood)
        return wood[(t + 1) % len(wood)] if (u * 5 + k * 11 + (u // 5) * 3) % 13 == 0 else wood[t]
    isband = lambda x: any(b <= x < b + 1 + wide for b in bands)
    box, lid = {}, {}
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            for z in range(0, H):
                edge = x in (x0, x1) or y in (y0, y1)
                if not edge and not (x in (x0 + 1, x1 - 1) or y in (y0 + 1, y1 - 1)) and z > 2:
                    continue
                if not edge:
                    box[(x, y, z)] = inside
                    continue
                u = y if x in (x0, x1) else x
                c = plank(u, z)
                corner = x in (x0, x1) and y in (y0, y1)
                if z in (0, H - 1) or isband(x) or corner:
                    c = band
                    if z == 0:
                        c = band2
                box[(x, y, z)] = c
    # обручи и углы выступают на кубик
    for b in bands:
        for x in range(b, b + 1 + wide):
            for z in range(1, H):
                box[(x, y0 - 1, z)] = box[(x, y1 + 1, z)] = band if (z + x) % 5 else band2
    for sx, xx in ((-1, x0), (1, x1)):
        for sy, yy in ((-1, y0), (1, y1)):
            for z in (0, 1, 2, H - 2, H - 1):
                for d in range(0, 3 if z in (0, H - 1) else 2):
                    box[(xx - sx * d, yy + sy, z)] = band2 if d == 0 and z in (1, H - 2) else band
                    box[(xx + sx, yy - sy * d, z)] = band
        # ручки
        if wide:
            for y in range(-3, 3):
                box[(xx + sx * 2, y, 6)] = band2
            for y in (-3, 2):
                box[(xx + sx, y, 7)] = box[(xx + sx, y, 6)] = box[(xx + sx * 2, y, 7)] = band
    # ножки
    # крышка: полукруглый свод
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            for z in range(0, L + 1):
                q = ((y + .5) / (D / 2 + .1)) ** 2 + (z / (L + .1)) ** 2
                q2 = ((y + .5) / (D / 2 - 1.1)) ** 2 + (z / (L - 1.1)) ** 2
                if q > 1 or (q2 <= 1 and x not in (x0, x1)):
                    continue
                a = int(math.degrees(math.atan2(z, y + .5)) / 180 * 23.9)
                outer = ((y + .5) / (D / 2 - .9)) ** 2 + (z / (L - .9)) ** 2 > 1
                c = plank(x, a) if outer else inside
                if x in (x0, x1):
                    c = band if outer else plank(y, z + 1)
                if z == 0 and outer or isband(x) and outer:
                    c = band
                lid[(x, y, z + H)] = c
    for b in bands:
        for x in range(b, b + 1 + wide):
            for y in range(y0 - 1, y1 + 2):
                for z in range(0, L + 2):
                    r = ((y + .5) / (D / 2 + 1.1)) ** 2 + (z / (L + 1.1)) ** 2
                    if r <= 1 and (x, y, z + H) not in lid and r > .8:
                        lid[(x, y, z + H)] = band2 if (y + z) % 6 == 0 else band
    for x in range(x0, x1 + 1):
        lid[(x, y0 - 1, H)] = band if x % 6 else band2
        lid[(x, y1 + 1, H)] = band
    # замок: накладка на коробе и язычок на крышке
    for x in range(-3, 3):
        for z in range(H - 6, H):
            if not (x in (-3, 2) and z == H - 6):
                box[(x, y0 - 1, z)] = lock
    for x in range(-2, 2):
        for z in range(H - 5, H - 1):
            box[(x, y0 - 2, z)] = lock
    for z in (H - 4, H - 3):
        box[(-1, y0 - 2, z)] = box[(0, y0 - 2, z)] = keyhole
    for x in range(-2, 2):
        for z in (H, H + 1, H + 2):
            lid[(x, y0 - 2 if z < H + 2 else y0 - 1, z)] = lock
            lid[(x, y0 - 1, z)] = lock
    if gem:
        for x, z in ((-1, H + 3), (0, H + 3), (-1, H + 4), (0, H + 4)):
            lid[(x, y0 - 1, z)] = gem[0]
        lid[(-1, y0 - 1, H + 4)] = gem[1]
        for x, z in ((-2, H + 3), (1, H + 3), (-2, H + 4), (1, H + 4), (-1, H + 5), (0, H + 5)):
            lid[(x, y0 - 1, z)] = lock
    # монеты на дне
    coins = {}
    for x in range(x0 + 2, x1 - 1):
        for y in range(y0 + 2, y1 - 1):
            h = 3 + round(3.2 * math.cos((x + .5) / 13 * 1.5) * math.cos((y + .5) / 9 * 1.5) + ((x * 7 + y * 13) % 5) * .3)
            for z in range(3, h):
                coins[(x, y, z)] = ["#ffcd3b", "#f0b428", "#ffe27a", "#d9942a"][(x * 3 + y * 5 + z) % 4]
    return [("box", box), ("lid", lid), ("coins", coins)]


ALL = {
    # простой: светлые доски, тонкие тёмные полосы
    "1_prostoy": lambda: chest(["#a8703c", "#b57d47", "#9a6433"], "#6f4422", "#5b5048", "#443b36", "#b59a5a", "#2a2320", (-10, 9), wide=0),
    # окованный: тёмное дерево, широкие стальные обручи
    "2_okovannyy": lambda: chest(["#7d4a2c", "#8a5534", "#6f4026"], "#4a2a1a", "#9aa3b0", "#d3dae4", "#d9ab45", "#2a2320", (-11, 9), wide=1),
    # тайник: синее дерево, золото, камень на замке
    "3_zolotoy": lambda: chest(["#3f4f8f", "#4a5ca3", "#35437c"], "#262f5c", "#e3b34a", "#fbe08a", "#f2c95a", "#3a2a1a", (-11, -1, 9), ("#e2607f", "#ffd0dc"), wide=1),
}

if __name__ == "__main__":
    force = "--force" in sys.argv
    os.makedirs(OUT, exist_ok=True)
    for nm, f in ALL.items():
        if force or not os.path.exists(os.path.join(OUT, nm + ".vox")):
            save(nm, f())
            print(nm)
