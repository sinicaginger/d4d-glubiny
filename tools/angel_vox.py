# Собирает ангела из кубиков: models/angel.vox (объекты body, wing_L, wing_R).
# python3 tools/angel_vox.py [куда.vox] — нужен только чтобы пересобрать с нуля; править фигуру проще в MagicaVoxel.
# Ось u — вправо, h — вверх, f — вперёд (к зрителю). Цвета: число из PAL.
import math, struct, sys

OUT = sys.argv[1] if len(sys.argv) > 1 else "models/angel.vox"
PAL = [(0, 0, 0),
    (244, 240, 232), (222, 217, 214), (188, 184, 194), (150, 147, 166),      # 1–4 платье: свет … складка
    (240, 196, 166), (218, 160, 134), (232, 150, 136), (120, 82, 58),       # 5–8 кожа, тень, румянец, ресницы
    (232, 196, 128), (208, 168, 100), (172, 130, 76), (248, 222, 164),       # 9–12 волосы, пряди, глубина, блик
    (250, 250, 255), (226, 230, 244), (192, 199, 224), (156, 164, 200),      # 13–16 перья
    (232, 190, 96), (190, 142, 62)]                                          # 17–18 золото
body = {}

def put(o, u, h, f, c, both=True):
    o[(u, h, f)] = c
    if both: o[(-1 - u, h, f)] = c

def lerp(a, b, t): return a + (b - a) * t
def curve(pts, h):
    for (a, x), (b, y) in zip(pts, pts[1:]):
        if h <= b: return lerp(x, y, (h - a) / (b - a))
    return pts[-1][1]

# ───── платье: подол складками, выше уже ─────
W = [(0, 9.6), (3, 8.8), (10, 7.4), (18, 6.2), (25, 5.1), (28, 4.8), (32, 5.4), (36, 5.9), (38, 4.6)]
D = [(0, 8.4), (3, 7.6), (10, 6.2), (18, 5.0), (25, 4.0), (28, 3.7), (32, 4.1), (36, 3.7), (38, 3.0)]
for h in range(0, 39):
    w, d = curve(W, h), curve(D, h)
    deep = max(0.0, 1.0 - h / 24.0)
    for u in range(0, 12):
        for f in range(-11, 11):
            x, z = u + 0.5, f + 0.5
            fold = math.cos(math.atan2(x / w, z / d) * 11.0)      # гребни и впадины вокруг подола
            k = math.hypot(x / w, z / d) * (1.0 + 0.075 * deep * (1.0 - fold))
            if k > 1.0: continue
            c = 1 if fold > 0.1 else 2 if fold > -0.6 else 3
            if h > 26: c = 1 if (u + h // 3) % 4 else 2
            if h == 0: c = min(c + 1, 4)
            put(body, u, h, f, c)
# пояс с концами
for h in (27, 28):
    for u in range(0, 7):
        for f in range(-6, 6):
            if math.hypot((u + .5) / 5.6, (f + .5) / 4.5) <= 1.0: put(body, u, h, f, 17 if h == 28 else 18)
for h in range(14, 28):
    f = int(round(curve(D, h) + 0.3))
    put(body, 0, h, f, 17 if h > 15 else 18)
    if h > 24: put(body, 1, h, f, 18)

# ───── руки: рукава колоколом, ладони вместе ─────
def ball(p, r, c):
    for u in range(0, 13):
        for h in range(int(p[1] - r) - 1, int(p[1] + r) + 2):
            for f in range(int(p[2] - r) - 1, int(p[2] + r) + 2):
                if (u + .5 - p[0]) ** 2 + (h + .5 - p[1]) ** 2 + (f + .5 - p[2]) ** 2 <= r * r: put(body, u, h, f, c)
S, E, H = (6.0, 36.0, 0.0), (8.4, 29.5, 2.2), (2.6, 34.0, 7.6)
for i in range(13):
    t = i / 12; ball([lerp(S[k], E[k], t) for k in range(3)], 2.3, 1)
for i in range(25):
    t = i / 24; p = [lerp(E[k], H[k], t) for k in range(3)]
    ball(p, 2.2 - 0.3 * t, 1)
    drop = int(4 + 7.5 * math.sin(math.pi * min(1.0, 0.16 + t * 0.72)))       # свисающий край рукава
    for j in range(drop + 1):
        for o in (0, -1):
            u, h, f = int(p[0] - 0.4), int(p[1]) - 1 - j, int(p[2]) + o
            put(body, u, h, f, 17 if j == drop else 3 if (u + f) % 4 == 0 else 1 if j < drop - 2 else 2)
for h in range(32, 40):       # ладони
    for f in (8, 9) if h < 38 else (8,):
        body[(0, h, f)], body[(-1, h, f)] = 5, 6               # одна ладонь в тени: видно, что их две
    if h < 36: put(body, 1, h, 8, 6)
put(body, 1, 36, 7, 6)

# ───── голова ─────
for h in range(37, 41):
    for u in range(0, 2):
        for f in range(-2, 2): put(body, u, h, f, 6)
for h in range(40, 51):
    w = {40: 3, 41: 4, 49: 4, 50: 4}.get(h, 5)
    for u in range(0, w):
        for f in range(-5, 5):
            if u == 4 and f in (4, -5): continue
            if h == 40 and f < -2: continue
            put(body, u, h, f, 5)
for u in range(0, 3): put(body, u, 40, 4, 6)
put(body, 0, 43, 5, 5)                                        # нос
put(body, 0, 41, 4, 7); put(body, 1, 42, 4, 7)                # губы: уголки выше
for u, h in ((1, 44), (2, 44), (3, 44)): put(body, u, h, 4, 8)  # опущенные веки
put(body, 3, 43, 4, 7); put(body, 3, 42, 4, 7)
# волосы: шапка, пробор посередине, пряди вперёд и назад
for h in range(40, 54):
    for u in range(0, 7):
        for f in range(-7, 6):
            x, z, y = (u + .5) / 6.3, (f + 1.0) / 6.9, (h - 45.5) / 8.0
            if x * x + z * z > 1.0 or (h > 45 and x * x + z * z + y * y > 1.0): continue
            if (u, h, f) in body and (h < 48 or f > 3): continue
            if f >= 3 and h < (49 if u < 2 else 48 if u < 3 else 47 if u < 4 else 39): continue
            put(body, u, h, f, 11 if (u * 2 + (h // 5)) % 5 == 0 else 9 if (u + h) % 6 else 10)
for f in range(-4, 5):
    top = max((h for h in range(40, 56) if (0, h, f) in body), default=0)
    if top: put(body, 0, top, f, 10)
for u in range(1, 5):                                          # блик
    for f in range(0, 6):
        if (u, 51, f) in body: put(body, u, 51, f, 12)
for i, (u0, end, f0) in enumerate(((5, 33, 3), (6, 34, 2), (6, 35, 0), (4, 35, 4))):   # на плечи и грудь
    for h in range(end, 45):
        u = u0; f = f0 + (2 if h < 36 else 1 if h < 39 else 0)
        for df in (0, -1): put(body, u, h, f + df, 11 if i == 1 else 10 if (h // 3 + i) % 3 == 0 else 9)
for h in range(22, 46):                                        # на спину
    w = 6 if h > 30 else 5 if h > 25 else 3
    for u in range(0, w):
        if h < 24 and u % 2: continue
        for f in (-6, -5): put(body, u, h, f, 11 if u % 3 == 2 else 10 if (h // 4 + u) % 3 == 0 else 9)
# обруч
for u in range(0, 8):
    for f in range(-9, 8):
        r = math.hypot((u + .5) / 7.0, (f + 1.0) / 7.7)
        if 0.82 < r <= 1.0: put(body, u, 49, f, 17 if (u + f) % 3 else 18)
put(body, 0, 50, 6, 17)

# ───── крыло (правое; левое — зеркало) ─────
wing = {}
BONE = [(2.0, 33.0), (5.5, 40.0), (9.5, 48.5), (14.0, 53.5), (19.0, 54.0), (23.0, 50.5), (25.5, 45.0)]
def bone(q):
    t = q * (len(BONE) - 1); i = min(int(t), len(BONE) - 2); t -= i
    return lerp(BONE[i][0], BONE[i + 1][0], t), lerp(BONE[i][1], BONE[i + 1][1], t)
def back(u): return -5 - int(round(u * 0.17))                  # крылья чуть отведены назад
def layer(n, q0, q1, L0, L1, a0, a1, wide, up, power, cols):
    row = {}
    for i in range(n):
        q = i / (n - 1); x, y = bone(lerp(q0, q1, q)); a = lerp(a0, a1, q ** 1.3); L = lerp(L0, L1, q ** power)
        dx, dy = math.sin(a), -math.cos(a)
        for u in range(1, 34):
            for h in range(4, 58):
                px, py = u + .5 - x, h + .5 - y
                t = px * dx + py * dy; s = px * dy - py * dx                 # вдоль и поперёк пера
                hw = wide * (1.0 if t < L - 2.0 else 0.62)
                if t < -0.5 or t > L or abs(s) > hw: continue
                c = cols[2] if s > hw - 1.0 and t > 2 else cols[1] if t > L - 1.4 else cols[0]
                row[(u, h)] = c
    for u in range(1, 34):                                     # щели между перьями закрыты: в них видна тень
        hs = [h for (x, h) in row if x == u]
        for h in range(min(hs, default=0) + 3, max(hs, default=0)):
            row.setdefault((u, h), cols[2])
    for (u, h), c in row.items():
        for f in ([up, -1 - up] if up else [0, -1]): wing[(u, h, back(u) + f)] = c
layer(11, .10, 1.0, 21, 38, -.10, .13, 1.55, 0, .8, (14, 13, 16))    # маховые
layer(10, .08, .98, 13, 21, -.08, .16, 1.55, 1, .8, (14, 13, 15))    # второй ряд
layer(10, .06, .97, 7, 11, -.05, .20, 1.55, 2, .8, (13, 13, 15))     # мелкие
for i in range(90):                                            # сгиб
    x, y = bone(i / 89); r = 1.9 if i < 70 else 1.4
    for u in range(0, 30):
        for h in range(28, 58):
            if (u + .5 - x) ** 2 + (h + .5 - y) ** 2 <= r * r:
                for f in range(-3, 3): wing[(u, h, back(u) + f)] = 13 if h + .5 > y - .6 else 14

# ───── запись ─────
def chunk(i, d): return i + struct.pack("<II", len(d), 0) + d
def st(s): b = s.encode(); return struct.pack("<I", len(b)) + b
def dic(d): return struct.pack("<I", len(d)) + b"".join(st(k) + st(v) for k, v in d.items())
def main():
    objs = [("body", body), ("wing_R", wing), ("wing_L", {(-1 - u, h, f): c for (u, h, f), c in wing.items()})]
    out = b""; graph = chunk(b"nTRN", struct.pack("<I", 0) + dic({}) + struct.pack("<IiII", 1, -1, 0xffffffff, 1) + dic({}))
    graph += chunk(b"nGRP", struct.pack("<I", 1) + dic({}) + struct.pack("<I", 3) + struct.pack("<III", 2, 4, 6))
    for n, (name, cells) in enumerate(objs):
        p = [((u, -1 - f, h), c) for (u, h, f), c in cells.items()]          # MagicaVoxel: z вверх, лицом к −y
        lo = [min(q[0][k] for q in p) for k in range(3)]; size = [max(q[0][k] for q in p) - lo[k] + 1 for k in range(3)]
        out += chunk(b"SIZE", struct.pack("<III", *size))
        out += chunk(b"XYZI", struct.pack("<I", len(p)) + b"".join(struct.pack("4B", *[q[k] - lo[k] for k in range(3)], c) for q, c in p))
        at = " ".join(str(lo[k] + size[k] // 2) for k in range(3))
        graph += chunk(b"nTRN", struct.pack("<I", 2 + n * 2) + dic({"_name": name}) + struct.pack("<IiII", 3 + n * 2, -1, 0, 1) + dic({"_t": at}))
        graph += chunk(b"nSHP", struct.pack("<I", 3 + n * 2) + dic({}) + struct.pack("<II", 1, n) + dic({}))
        print(name, len(p), "кубиков, холст", size)
    pal = b"".join(bytes(PAL[k] if k < len(PAL) else (128, 128, 128)) + b"\xff" for k in range(1, 257))
    all_ = out + graph + chunk(b"RGBA", pal)
    open(OUT, "wb").write(b"VOX " + struct.pack("<I", 150) + b"MAIN" + struct.pack("<II", 0, len(all_)) + all_)

if __name__ == "__main__": main()
