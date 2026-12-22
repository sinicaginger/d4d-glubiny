# Собирает sprites/hero_parts_pixel/hero.aseprite из картинок частей (<часть>_<сторона>.png):
#   слой = часть (head, chest, upper_arm_l…), герой собран целиком на холсте;
#   тег = сторона (front, front_left, left, back_left, back, back_right, right, front_right, top, bottom) — 1 кадр «стоит»;
#   тег walk/<сторона> — 4 кадра шага (пока копии, перерисуй). Можно добавлять свои: run/<сторона>, air/<сторона>…
# Рядом пишет hero.json — где на холсте середина каждой части (по ней картинка встаёт на кость).
# Запуск: python3 tools/hero_aseprite.py   (затирает hero.aseprite! — нужен только для первой сборки)
import os, json, struct, zlib, math
from PIL import Image
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'sprites', 'hero_parts_pixel')
PX = 0.015
OUT = os.environ.get('ASE_OUT', 'hero')
SHIFT = int(os.environ.get('ASE_SHIFT', '0'))
W, H = 96, 136
GROUND = 128
POS = {"chest":[0.0,1.325,-0.09],"foot_l":[0.1,0.15,0.0],"foot_r":[-0.1,0.15,0.0],"forearm_l":[0.22,1.045,0.0],"forearm_r":[-0.22,1.045,0.0],"hand_l":[0.22,0.85,0.0],"hand_r":[-0.22,0.85,0.0],"head":[0.0,1.608,-0.022],"hips":[0.0,0.92,0.0],"shin_l":[0.1,0.272,0.0],"shin_r":[-0.1,0.272,0.0],"spine":[0.0,1.142,0.0],"thigh_l":[0.1,0.695,0.0],"thigh_r":[-0.1,0.695,0.0],"upper_arm_l":[0.22,1.318,0.0],"upper_arm_r":[-0.22,1.318,0.0]}
# слои снизу вверх (в Aseprite порядок один на все кадры)
LAYERS = ["upper_arm_r","forearm_r","hand_r","thigh_r","shin_r","foot_r","thigh_l","shin_l","foot_l","hips","spine","chest","upper_arm_l","forearm_l","hand_l","head"]
SIDES = {"front":0,"front_left":45,"left":90,"back_left":135,"back":180,"back_right":-135,"right":-90,"front_right":-45}
def anchor(part, side):
    x, y, z = POS[part]
    if side == "top": return [W/2 + x/PX, H/2 + z/PX]
    if side == "bottom": return [W/2 + x/PX, H/2 - z/PX]
    a = math.radians(SIDES[side])
    r = (math.cos(a), -math.sin(a))      # вправо на картинке, в плоскости xz
    return [W/2 + (x*r[0] + z*r[1])/PX, GROUND - y/PX]
ALL = list(SIDES) + ["top", "bottom"]
anchors = {s: {p: [round(v, 2) for v in anchor(p, s)] for p in LAYERS} for s in ALL}
# кадры: стороны по 1 кадру, потом walk/<сторона> по 4
frames = []   # (tagname, [ (layer_idx, x, y, Image) ])
tags = []
def cels_for(side):
    out = []
    for li, p in enumerate(LAYERS):
        f = os.path.join(D, f"{p}_{side}.png")
        if not os.path.exists(f): continue
        im = Image.open(f).convert("RGBA")
        ax, ay = anchors[side][p]
        out.append((li, int(round(ax - im.width/2)) + (SHIFT if p == 'head' else 0), int(round(ay - im.height/2)) - (SHIFT if p == 'head' else 0), im))
    return out
for s in ALL:
    tags.append((s, len(frames), len(frames))); frames.append((200, cels_for(s)))
for s in SIDES:
    t0 = len(frames)
    for k in range(4): frames.append((150, cels_for(s)))
    tags.append(("walk/" + s, t0, len(frames) - 1))
def STR(s):
    b = s.encode("utf-8"); return struct.pack("<H", len(b)) + b
def chunk(t, data): return struct.pack("<IH", len(data) + 6, t) + data
body = b""
for fi, (dur, cels) in enumerate(frames):
    ch = []
    if fi == 0:
        ch.append(chunk(0x2019, struct.pack("<III", 1, 0, 0) + b"\0"*8 + struct.pack("<HBBBB", 0, 0, 0, 0, 0)))  # палитра (для RGBA не нужна, но пусть будет)
        for name in LAYERS:
            ch.append(chunk(0x2004, struct.pack("<HHHHHHB3s", 3, 0, 0, 0, 0, 0, 255, b"\0"*3) + STR(name)))
        td = struct.pack("<H8s", len(tags), b"\0"*8)
        for name, a, b in tags:
            td += struct.pack("<HHBH6s3sB", a, b, 0, 0, b"\0"*6, b"\0\0\0", 0) + STR(name)
        ch.append(chunk(0x2018, td))
    for li, x, y, im in cels:
        raw = zlib.compress(im.tobytes())
        ch.append(chunk(0x2005, struct.pack("<HhhBHh5s", li, x, y, 255, 2, 0, b"\0"*5) + struct.pack("<HH", im.width, im.height) + raw))
    data = b"".join(ch)
    body += struct.pack("<IHHH2sI", 16 + len(data), 0xF1FA, min(len(ch), 0xFFFF), dur, b"\0\0", len(ch)) + data
hdr = struct.pack("<IHHHHHIH II B3s H BB hhHH 84s", 128 + len(body), 0xA5E0, len(frames), W, H, 32, 1, 100, 0, 0, 0, b"\0"*3, 0, 1, 1, 0, 0, 16, 16, b"\0"*84)
assert len(hdr) == 128, len(hdr)
open(os.path.join(D, OUT + ".aseprite"), "wb").write(hdr + body)
json.dump({"pixel": PX, "anchors": anchors, "about": "середина каждой части на холсте hero.aseprite, по стороне; не трогай, если не двигаешь части"}, open(os.path.join(D, OUT + ".json"), "w"), ensure_ascii=False, indent=1)
print("frames", len(frames), "tags", len(tags))
