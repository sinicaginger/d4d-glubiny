# Тестовые пиксельные рисунки для «Всё в пикселях»: sprites/pixel_view/<имя>.aseprite — тег = сторона
# (front, front_left, left, back_left, back, top, bottom; правые — зеркало в игре), слои складываются в одну картинку.
# Основа — существующие картинки игры (спрайты мобов, иконки оружия, сундук), житель — твой герой из hero.aseprite,
# птица — нарисована здесь. Уже существующие файлы НЕ трогает (твои рисунки не пропадут).
# Запуск: python3 tools/pixel_view_ase.py <папка с картинками-основами>
import os, sys, struct, zlib
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from aseread import read
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'sprites', 'pixel_view')
SEED = sys.argv[1] if len(sys.argv) > 1 else '/tmp/seed'
TAGS = ["front", "front_left", "left", "back_left", "back", "top", "bottom"]
os.makedirs(OUT, exist_ok=True)

def STR(s):
    b = s.encode("utf-8"); return struct.pack("<H", len(b)) + b
def chunk(t, data): return struct.pack("<IH", len(data) + 6, t) + data
def write(path, W, H, frames):   # frames: [(tag, Image W×H)]
    body = b""
    for fi, (tag, im) in enumerate(frames):
        ch = []
        if fi == 0:
            ch.append(chunk(0x2019, struct.pack("<III", 1, 0, 0) + b"\0"*8 + struct.pack("<HBBBB", 0, 0, 0, 0, 0)))
            ch.append(chunk(0x2004, struct.pack("<HHHHHHB3s", 3, 0, 0, 0, 0, 0, 255, b"\0"*3) + STR("body")))
            td = struct.pack("<H8s", len(frames), b"\0"*8)
            for k, (t, _) in enumerate(frames):
                td += struct.pack("<HHBH6s3sB", k, k, 0, 0, b"\0"*6, b"\0\0\0", 0) + STR(t)
            ch.append(chunk(0x2018, td))
        bb = im.getbbox()
        if bb:
            c = im.crop(bb)
            ch.append(chunk(0x2005, struct.pack("<HhhBHh5s", 0, bb[0], bb[1], 255, 2, 0, b"\0"*5) + struct.pack("<HH", c.width, c.height) + zlib.compress(c.tobytes())))
        data = b"".join(ch)
        body += struct.pack("<IHHH2sI", 16 + len(data), 0xF1FA, len(ch), 200, b"\0\0", len(ch)) + data
    hdr = struct.pack("<IHHHHHIH II B3s H BB hhHH 84s", 128 + len(body), 0xA5E0, len(frames), W, H, 32, 1, 100, 0, 0, 0, b"\0"*3, 0, 1, 1, 0, 0, 16, 16, b"\0"*84)
    open(path, "wb").write(hdr + body)

def lum(p): return (p[0]*0.3 + p[1]*0.59 + p[2]*0.11) / 255.0
def body_color(im):
    cnt = {}
    for p in im.getdata():
        if p[3] > 128 and lum(p) > 0.22:
            cnt[p[:3]] = cnt.get(p[:3], 0) + 1
    return max(cnt, key=cnt.get) if cnt else (128, 128, 128)
def back_of(im):   # сзади: контур тот же, внутри — основной цвет (без лица и деталей), чуть темнее
    bc = body_color(im); out = im.copy(); px = out.load()
    for y in range(im.height):
        for x in range(im.width):
            p = px[x, y]
            if p[3] > 128 and lum(p) > 0.22:
                k = 0.85 + 0.15 * (1.0 - y / max(1, im.height))
                px[x, y] = (int(bc[0]*k), int(bc[1]*k), int(bc[2]*k), 255)
    return out
def sx(im, k):   # сжать по ширине (поворот боком), по центру
    w = max(1, round(im.width * k)); return im.resize((w, im.height), Image.NEAREST)
def sy(im, k):
    h = max(1, round(im.height * k)); return im.resize((im.width, h), Image.NEAREST)
def put(W, H, im, bottom=True):
    c = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    c.alpha_composite(im, ((W - im.width) // 2, (H - im.height) if bottom else (H - im.height) // 2))
    return c
def from_seed(base):
    base = base.convert("RGBA"); bb = base.getbbox()
    if bb: base = base.crop(bb)
    W = base.width + 4; H = base.height + 2
    bk = back_of(base)
    fr = {"front": base, "front_left": sx(base, 0.8), "left": sx(base, 0.55), "back_left": sx(bk, 0.8), "back": bk,
          "top": sy(bk, 0.5), "bottom": sy(base, 0.5)}
    return W, H, [(t, put(W, H, fr[t], t not in ("top", "bottom"))) for t in TAGS]

def hero_npc():   # житель — твой герой (все стороны уже нарисованы)
    a = read(os.path.join(ROOT, 'sprites', 'hero_parts_pixel', 'hero.aseprite'))
    frames = []
    for t in TAGS:
        fi = [g['a'] for g in a['tags'] if g['name'] == t][0]
        c = Image.new("RGBA", (a['w'], a['h']), (0, 0, 0, 0))
        for li, cel in sorted(a['frames'][fi]['cels'].items()):
            L = a['layers'][li]
            if not (L['flags'] & 1) or L['name'].startswith('_') or L['type'] == 1: continue
            im = Image.frombytes('RGBA', (cel['w'], cel['h']), cel['data'])
            tmp = Image.new("RGBA", c.size, (0, 0, 0, 0)); tmp.paste(im, (cel['x'], cel['y'])); c.alpha_composite(tmp)
        frames.append((t, c))
    return a['w'], a['h'], frames

def bird():   # ездовая птица: жёлтая, с клювом, ногами; профиль и анфас нарисованы отдельно
    Y, Yd, O, K, Wt, B = (236, 196, 60, 255), (190, 140, 40, 255), (240, 140, 40, 255), (40, 28, 20, 255), (250, 250, 240, 255), (30, 30, 40, 255)
    W, H = 40, 48
    def side():
        im = Image.new("RGBA", (W, H)); p = im.load()
        def ell(cx, cy, rx, ry, col):
            for y in range(H):
                for x in range(W):
                    if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1: p[x, y] = col
        ell(18, 26, 11, 8, Yd); ell(18, 25, 10, 7, Y)          # тело
        ell(8, 21, 5, 4, Yd)                                   # хвост
        for y in range(8, 22): 
            for x in range(25, 29): p[x, y] = Y                # шея
        ell(28, 8, 5, 4, Y)                                    # голова
        for x in range(32, 37): p[x, 9] = O; p[x - 1, 10] = O  # клюв
        p[29, 7] = B
        for y in range(32, 46):
            p[16, y] = O; p[21, y] = O                         # ноги
        for x in range(14, 19): p[x, 46] = O
        for x in range(19, 24): p[x, 46] = O
        return im
    def front():
        im = Image.new("RGBA", (W, H)); p = im.load()
        def ell(cx, cy, rx, ry, col):
            for y in range(H):
                for x in range(W):
                    if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1: p[x, y] = col
        ell(20, 26, 9, 8, Yd); ell(20, 25, 8, 7, Y)
        for y in range(8, 22):
            for x in range(18, 23): p[x, y] = Y
        ell(20, 8, 5, 4, Y)
        for y in range(9, 12): p[20, y] = O; p[19, y] = O
        p[17, 7] = B; p[23, 7] = B
        for y in range(32, 46): p[16, y] = O; p[24, y] = O
        for x in range(14, 19): p[x, 46] = O
        for x in range(22, 27): p[x, 46] = O
        return im
    f, s = front(), side()
    bk = back_of(f)
    fr = {"front": f, "front_left": s, "left": s, "back_left": s.transpose(Image.FLIP_LEFT_RIGHT), "back": bk,
          "top": sy(bk, 0.5), "bottom": sy(f, 0.5)}
    return W, H, [(t, put(W, H, fr[t], t not in ("top", "bottom"))) for t in TAGS]

made = []
jobs = {"npc": hero_npc, "mount": bird}
for fn in sorted(os.listdir(SEED)):
    if fn.endswith(".png"):
        jobs.setdefault(fn[:-4], (lambda p=os.path.join(SEED, fn): from_seed(Image.open(p))))
for name, job in jobs.items():
    path = os.path.join(OUT, name + ".aseprite")
    if os.path.exists(path):
        continue
    W, H, frames = job()
    write(path, W, H, frames)
    made.append(name)
print("сделано:", made)
