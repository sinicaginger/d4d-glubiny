# Собирает девушку-пастушку из кубиков: models/hero/body/_pastushka@20.vox (кости как у героя, см. ЧАСТИ_ГЕРОЯ.md).
# python3 tools/pastushka_vox.py [куда.vox] — нужен только чтобы пересобрать с нуля; править фигуру проще в MagicaVoxel.
# Ось x — вправо, y — вверх от земли, z — вперёд (к зрителю), кубик 2 см. Рисуется правая половина, левая — зеркалом.
import math, struct, sys

OUT = sys.argv[1] if len(sys.argv) > 1 else "models/hero/body/_pastushka@20.vox"
PAL = [(0, 0, 0)]
NAMES = {}
def col(name, *rgb):
    PAL.append(rgb); NAMES[name] = len(PAL) - 1
for n, c in {
    "skin": (253, 222, 200), "skin2": (240, 196, 174), "blush": (250, 178, 170), "mouth": (206, 104, 108),
    "white": (255, 255, 255), "lash": (86, 56, 70), "eye1": (44, 92, 104), "eye2": (66, 148, 150), "eye3": (134, 212, 198),
    "hair": (238, 178, 184), "hair_l": (250, 204, 204), "hair_d": (214, 146, 160), "hair_dd": (180, 116, 136),
    "wool": (250, 244, 232), "wool2": (232, 222, 206), "cloth": (252, 250, 244), "cloth2": (226, 224, 224),
    "dress": (112, 148, 170), "dress_l": (134, 170, 188), "dress_d": (88, 120, 146), "band": (246, 214, 150),
    "boot": (142, 96, 68), "boot_d": (106, 70, 52), "boot_l": (172, 122, 86), "sole": (74, 50, 42),
    "ribbon": (226, 98, 104), "ribbon_d": (186, 72, 84), "bell": (244, 196, 84), "bell_d": (200, 146, 52),
    "petal": (255, 252, 246), "pollen": (250, 200, 80), "leaf": (126, 168, 110)}.items():
    col(n, *c)
parts = {}

def put(p, x, y, z, c, both=True):
    o = parts.setdefault(p, {})
    o[(x, y, z)] = NAMES[c]
    if both: o[(-1 - x, y, z)] = NAMES[c]

def lerp(a, b, t): return a + (b - a) * t
def curve(pts, y):
    if y <= pts[0][0]: return pts[0][1]
    for (a, u), (b, v) in zip(pts, pts[1:]):
        if y <= b: return lerp(u, v, (y - a) / (b - a))
    return pts[-1][1]

def tube(p, y0, y1, w, d, paint, zc=0.0, n=2.8, xc=0.0, both=True):
    for y in range(y0, y1):
        a, b = curve(w, y), curve(d, y)
        for x in range(0 if both and xc == 0 else -14, 16):
            for z in range(-16, 16):
                u, v = abs(x + .5 - xc) / a, abs(z + .5 - zc) / b
                if u ** n + v ** n <= 1.0: put(p, x, y, z, paint(x, y, z, u, v), both and xc == 0)

def ball(p, cx, cy, cz, r, paint, both=True, sq=(1, 1, 1)):
    for x in range(int(cx - r * sq[0]) - 2, int(cx + r * sq[0]) + 3):
        for y in range(int(cy - r * sq[1]) - 2, int(cy + r * sq[1]) + 3):
            for z in range(int(cz - r * sq[2]) - 2, int(cz + r * sq[2]) + 3):
                if ((x + .5 - cx) / sq[0]) ** 2 + ((y + .5 - cy) / sq[1]) ** 2 + ((z + .5 - cz) / sq[2]) ** 2 <= r * r:
                    put(p, x, y, z, paint(x, y, z) if callable(paint) else paint, both)

# ───── голова ─────
HW = [(74, 3.4), (75, 4.4), (76, 5.4), (78, 6.8), (81, 7.7), (86, 7.9), (89, 7.0), (91, 5.0)]
HD = [(74, 4.0), (76, 5.8), (79, 6.9), (84, 7.3), (89, 6.2), (91, 4.4)]
tube("head", 74, 92, HW, HD, lambda x, y, z, u, v: "skin2" if y < 75 else "skin")
for y in range(75, 89):                                        # лицо плоское: на ступеньках обводка рисует лишние линии
    for x in range(-7, 7):
        if (x, y, 0) in parts["head"]:
            for z in range(0, 9): parts["head"].pop((x, y, z), None)
            for z in range(0, 7 if y > 75 else 6): put("head", x, y, z, "skin", False)
def face(x, y, c, both=True):
    for s in ([x, -1 - x] if both else [x]):
        z = max((k[2] for k in parts["head"] if k[0] == s and k[1] == y), default=None)
        if z is not None: parts["head"][(s, y, z)] = NAMES[c]
EYE = [".llll", "lddml", "wddmw", "wdmmw", "wmbbw", ".bbb."]            # сверху вниз, от носа к виску
for r, row in enumerate(EYE):
    for i, ch in enumerate(row):
        if ch != ".": face(2 + i, 84 - r, {"l": "lash", "w": "white", "d": "eye1", "m": "eye2", "b": "eye3"}[ch])
for s in (3, -5): face(s, 83, "white", False); face(s, 82, "white", False)                  # блики с одной стороны у обоих глаз
face(7, 84, "lash")
for x in (3, 4, 5): face(x, 86, "hair_dd")                     # брови
for x in (5, 6): face(x, 78, "blush")
face(0, 76, "mouth"); face(1, 77, "skin2")
for x in (4,): face(x, 78, "blush")

# ───── волосы: шапка, чёлка набок, пряди у щёк, сзади до лопаток, одна коса через плечо ─────
def tone(x, y, z):
    k = (abs(x) * 7 + z * 3 + (y // 6)) % 11
    if y == 88 and z > -4 and (x + z) % 5: return "hair_l"
    return "hair_d" if k == 0 else "hair_l" if k == 5 else "hair"
CW = [(56, 6.4), (66, 8.4), (74, 8.6), (80, 9.0), (86, 9.4), (90, 8.4), (93, 5.8), (94, 4.0)]
CD = [(56, 7.2), (66, 7.6), (74, 7.8), (84, 8.8), (90, 7.8), (93, 5.4), (94, 3.6)]
def bang(x):                                                    # докуда свисает чёлка: пробор справа
    q = x - 2.5
    return 89 - abs(q) * (0.3 if q < 0 else 0.55) - (3 if abs(q) > 8.4 else 0) - (8 if x >= 7 or x <= -8 else 0)
for y in range(56, 95):
    a, b = curve(CW, y), curve(CD, y)
    for x in range(-11, 11):
        X = abs(x + .5)
        for z in range(-11, 11):
            if (X / a) ** 2.3 + (abs(z + .5) / b) ** 2.3 > 1 or (x, y, z) in parts["head"]: continue
            if z >= 3 and y < bang(x): continue
            if -2 <= z < 3 and y < 75: continue
            if y < 74 and z > -5: continue                      # спина: волосы лежат поверх платья
            if y < 58 + (x * 3) % 4: continue
            put("hair", x, y, z, tone(x, y, z), False)
for y in range(68, 82):                                         # пряди у щёк
    for z in (3, 4) if y > 72 else (4,): put("hair", 8 if y > 77 else 7, y, z, tone(z, y, 1))
for i in range(8):                                              # коса: клубки один под другим
    t = i / 7
    cy, r = 74.0 - i * 3.0, 2.5 - 0.1 * i
    ball("hair", 6.9 - 0.3 * i, cy, 5.2 + 1.9 * math.sin(min(1, t * 1.6) * 1.57), r,
         lambda x, y, z, cy=cy: "hair_dd" if y + .5 < cy - 1.2 else "hair_l" if y + .5 > cy + .9 else "hair", False)
for x in range(3, 7):
    for z in range(5, 9): put("hair", x, 51, z, "ribbon" if (x + z) % 3 else "ribbon_d", False)
for x, y in ((2, 52), (2, 50), (7, 52), (7, 50), (1, 53), (8, 53)): put("hair", x, y, 8, "ribbon", False)
for y in range(47, 51):
    for x in range(4, 6):
        for z in range(6, 8): put("hair", x, y, z, "hair" if y > 47 else "hair_l", False)
def daisy(x, y, z, side):                                       # ромашки в волосах
    ds = ((1, 0), (-1, 0), (0, 1), (0, -1))
    for a, b in ds: put("hair", *((x, y + a, z + b) if side else (x + a, y + b, z)), "petal", False)
    put("hair", x + (1 if side else 0), y, z + (0 if side else 1), "pollen", False)
    put("hair", x, y, z, "petal", False)
daisy(-9, 86, 5, False); daisy(-7, 88, 7, False)
put("hair", -9, 88, 6, "leaf", False); put("hair", -10, 84, 5, "leaf", False)

# ───── туловище: блузка, сарафан, шерстяной воротник с бубенчиком ─────
W = [(52, 5.6), (56, 5.0), (58, 5.0), (62, 5.9), (66, 6.5), (70, 6.8), (73, 5.6)]
D = [(52, 4.6), (57, 4.0), (62, 4.7), (66, 5.2), (70, 4.4), (73, 3.6)]
def top(x, y, z, u, v):
    if y in (56, 57): return "band"
    if y < 66 or (3 <= x <= 4 and y < 73): return "dress_l" if (x == 3 and y >= 66) else "dress"
    return "cloth" if (x + y) % 7 else "cloth2"
tube("spine", 54, 62, W, D, top)
tube("chest", 62, 74, W, D, top)
tube("chest", 71, 76, [(71, 2.7), (76, 2.5)], [(71, 2.7), (76, 2.5)], lambda x, y, z, u, v: "skin2")
for a in range(0, 40):
    t = math.pi * a / 39
    ball("chest", 6.3 * math.sin(t), 72.2 - 0.6 * math.cos(t), 4.6 * math.cos(t), 1.75, lambda x, y, z: "wool" if (x * 3 + y * 5 + z * 7) % 4 else "wool2")
for x in range(0, 2):
    for y in range(67, 70):
        for z in range(6, 8): put("chest", x if x == 0 else 0, y, z, "bell" if y > 67 else "bell_d")
put("chest", 1, 70, 6, "ribbon"); put("chest", 2, 71, 6, "ribbon"); put("chest", 2, 69, 6, "ribbon"); put("chest", 0, 70, 6, "ribbon_d")

# ───── юбка складками, передник, вышивка по краю ─────
SW = [(18, 11.4), (28, 10.2), (38, 8.8), (46, 7.4), (51, 6.0), (54, 5.3)]
SD = [(18, 11.0), (28, 9.6), (38, 7.8), (46, 6.2), (51, 5.0), (54, 4.3)]
for y in range(18, 54):
    a, b = curve(SW, y), curve(SD, y)
    for x in range(0, 14):
        for z in range(-13, 13):
            X, Z = x + .5, z + .5
            f = math.cos(math.atan2(X / a, Z / b) * 9.0)
            k = math.hypot(X / a, Z / b)
            if k > 1 or (k < 0.72 and y < 44): continue
            c = "dress_l" if f > 0.75 else "dress" if f > -0.5 else "dress_d"
            if y in (18, 19): c = "cloth" if (x + y) % 2 or y == 18 else "cloth2"
            elif y == 22: c = "band"
            if z > 0 and x < 5 and y > 27 and k > 0.8: c = "cloth" if y > 29 else ("cloth2" if x % 2 else "cloth")
            if z > 0 and x == 4 and y > 27 and k > .8: c = "cloth2"
            put("hips", x, y, z, c)
for s in range(6):                                              # бант сзади
    for y in range(54 - s // 2, 58 + s // 2): put("spine", s, y, -6, "cloth" if s else "cloth2")

# ───── руки (сустав в 9 кубиках от середины) ─────
A = 9.0
def arm(p, y0, y1, r, paint):
    for y in range(y0, y1):
        q = curve(r, y)
        for x in range(4, 15):
            for z in range(-6, 6):
                if ((x + .5 - A) / q) ** 2 + ((z + .5) / q) ** 2 <= 1: put(p, x, y, z, paint(x, y, z), False)
arm("upper_arm_L", 62, 74, [(62, 2.4), (64, 3.0), (68, 3.5), (72, 3.0), (74, 1.9)], lambda x, y, z: "cloth2" if y < 64 or (x + z) % 5 == 0 else "cloth")
arm("upper_arm_L", 57, 62, [(57, 2.0), (62, 2.1)], lambda x, y, z: "skin")
arm("forearm_L", 45, 59, [(45, 1.7), (52, 2.0), (58, 2.1)], lambda x, y, z: "wool" if y < 48 else "skin")
for z in range(-3, 3):
    for x in range(6, 12):
        if ((x + .5 - A) / 2.4) ** 2 + ((z + .5) / 2.4) ** 2 <= 1:
            for y in (46, 47): put("forearm_L", x, y, z, "wool" if (x + y + z) % 3 else "wool2", False)
arm("hand_L", 40, 46, [(40, 1.5), (43, 2.1), (46, 1.8)], lambda x, y, z: "skin" if y > 40 else "skin2")
put("hand_L", 8, 43, 2, "skin", False); put("hand_L", 8, 42, 2, "skin", False)

# ───── ноги: чулки и сапожки с шерстью ─────
L = 5.0
def leg(p, y0, y1, r, paint):
    for y in range(y0, y1):
        q = curve(r, y)
        for x in range(0, 11):
            for z in range(-6, 6):
                if ((x + .5 - L) / q) ** 2 + ((z + .5) / q) ** 2 <= 1: put(p, x, y, z, paint(x, y, z), False)
leg("thigh_L", 23, 46, [(23, 2.6), (34, 3.1), (46, 3.4)], lambda x, y, z: "cloth" if y < 33 else "skin")
leg("shin_L", 14, 26, [(14, 2.3), (20, 2.7), (26, 2.6)], lambda x, y, z: "cloth")
leg("shin_L", 3, 16, [(3, 2.7), (15, 3.1)], lambda x, y, z: "boot_d" if (x == 7 or z == -3) else "boot")
leg("shin_L", 15, 18, [(15, 3.6), (18, 3.4)], lambda x, y, z: "wool" if (x + y * 2 + z) % 3 else "wool2")
for y in range(0, 5):
    for x in range(2, 8):
        for z in range(-3, 8 - max(0, y - 2) * 2):
            if (x in (2, 7) and z > 6) or (y == 4 and x in (2, 7) and z > 2): continue
            put("foot_L", x, y, z, "sole" if y == 0 else "boot_l" if z > 5 and y > 1 else "boot", False)

# ───── файл .vox ─────
def chunk(i, d): return i + struct.pack("<II", len(d), 0) + d
def st(s): b = s.encode(); return struct.pack("<I", len(b)) + b
def dic(d): return struct.pack("<I", len(d)) + b"".join(st(k) + st(v) for k, v in d.items())
def main():
    out = b""; ids = []
    graph = chunk(b"nTRN", struct.pack("<I", 0) + dic({}) + struct.pack("<IiII", 1, -1, 0xffffffff, 1) + dic({}))
    graph += chunk(b"nGRP", struct.pack("<I", 1) + dic({}) + struct.pack("<I", len(parts)) + b"".join(struct.pack("<I", 2 + n * 2) for n in range(len(parts))))
    for n, (name, o) in enumerate(parts.items()):
        mv = {(x, -z - 1, y): c for (x, y, z), c in o.items()}
        lo = [min(k[a] for k in mv) for a in range(3)]; hi = [max(k[a] for k in mv) for a in range(3)]
        sz = [hi[a] - lo[a] + 1 for a in range(3)]
        out += chunk(b"SIZE", struct.pack("<III", *sz))
        out += chunk(b"XYZI", struct.pack("<I", len(mv)) + b"".join(struct.pack("<BBBB", *(k[a] - lo[a] for a in range(3)), c) for k, c in mv.items()))
        at = " ".join(str(lo[a] + sz[a] // 2) for a in range(3))
        graph += chunk(b"nTRN", struct.pack("<I", 2 + n * 2) + dic({"_name": name}) + struct.pack("<IiII", 3 + n * 2, -1, 0, 1) + dic({"_t": at}))
        graph += chunk(b"nSHP", struct.pack("<I", 3 + n * 2) + dic({}) + struct.pack("<II", 1, n) + dic({}))
    rgba = b"".join(struct.pack("<BBBB", *(PAL[i] if i < len(PAL) else (0, 0, 0)), 255) for i in range(1, 256)) + b"\0\0\0\0"
    body = out + graph + chunk(b"RGBA", rgba)
    open(OUT, "wb").write(b"VOX " + struct.pack("<I", 200) + b"MAIN" + struct.pack("<II", 0, len(body)) + body)
    print(OUT, {k: len(v) for k, v in parts.items()})
if __name__ == "__main__": main()
