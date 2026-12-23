# Добавляет в hero.aseprite наклонные виды: high_<сторона> (камера сверху под углом) и low_<сторона> (снизу под углом)
# для front, front_left, left, back_left, back (правые — зеркало в игре). Её кадры и слои не трогает (байт в байт),
# новые кадры дописываются в конец: в них копии рисунков обычной стороны, переставленные на свои места при наклоне.
# В hero.json дописываются точки частей для новых видов. Запуск: python3 tools/hero_ase_tilt.py [угол=35]
import os, sys, json, struct, zlib, math
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'sprites', 'hero_parts_pixel')
P = os.path.join(D, 'hero.aseprite'); J = os.path.join(D, 'hero.json')
E = math.radians(float(sys.argv[1]) if len(sys.argv) > 1 else 35.0)
PX = 0.015; W, H = 96, 136; GROUND = 128
POS = {"chest":[0.0,1.325,-0.09],"foot_l":[0.1,0.15,0.0],"foot_r":[-0.1,0.15,0.0],"forearm_l":[0.22,1.045,0.0],"forearm_r":[-0.22,1.045,0.0],"hand_l":[0.22,0.85,0.0],"hand_r":[-0.22,0.85,0.0],"head":[0.0,1.608,-0.022],"hips":[0.0,0.92,0.0],"shin_l":[0.1,0.272,0.0],"shin_r":[-0.1,0.272,0.0],"spine":[0.0,1.142,0.0],"thigh_l":[0.1,0.695,0.0],"thigh_r":[-0.1,0.695,0.0],"upper_arm_l":[0.22,1.318,0.0],"upper_arm_r":[-0.22,1.318,0.0]}
SIDES = {"front":0,"front_left":45,"left":90,"back_left":135,"back":180,"back_right":-135,"right":-90,"front_right":-45}
DRAW = ["front", "front_left", "left", "back_left", "back"]
def anchor(part, side, sgn):
    x, y, z = POS[part]
    a = math.radians(SIDES[side])
    sx = x*math.cos(a) - z*math.sin(a)
    near = x*math.sin(a) + z*math.cos(a)   # ближе к камере
    up = y*math.cos(E) - sgn*near*math.sin(E)
    mid = 0.9*math.cos(E)   # середина роста — на ту же высоту холста, что и в прямом виде
    return [round(W/2 + sx/PX, 2), round(GROUND - 0.9/PX - (up - mid)/PX, 2)]
j = json.load(open(J))
anc = j["anchors"]
for pre, sgn in (("high_", 1), ("low_", -1)):
    for s in SIDES:
        anc[pre + s] = {p: anchor(p, s, sgn) for p in POS}
b = open(P, 'rb').read()
nf = struct.unpack_from('<H', b, 6)[0]
frames = []; pos = 128
for fi in range(nf):
    fsize = struct.unpack_from('<I', b, pos)[0]; frames.append(b[pos:pos+fsize]); pos += fsize
def chunks(fr):
    oldn, newn = struct.unpack_from('<H', fr, 6)[0], struct.unpack_from('<I', fr, 12)[0]
    n = newn or oldn; p = 16; out = []
    for _ in range(n):
        cs, ct = struct.unpack_from('<IH', fr, p); out.append((ct, fr[p:p+cs])); p += cs
    return out
def frame(chs, dur=200):
    data = b"".join(c for _, c in chs)
    return struct.pack("<IHHH2sI", 16 + len(data), 0xF1FA, min(len(chs), 0xFFFF), dur, b"\0\0", len(chs)) + data
def chunk(t, data): return struct.pack("<IH", len(data) + 6, t) + data
def STR(s):
    e = s.encode("utf-8"); return struct.pack("<H", len(e)) + e
c0 = chunks(frames[0])
layers = [ (lambda d: d[24:24+struct.unpack_from('<H', d, 22)[0]].decode())(c) for t, c in c0 if t == 0x2004]
ti = [i for i, (t, _) in enumerate(c0) if t == 0x2018][0]
td = c0[ti][1][6:]
nt = struct.unpack_from('<H', td, 0)[0]
q = 10; tags = []
for k in range(nt):
    a, bb = struct.unpack_from('<HH', td, q); q2 = q + 17; ln = struct.unpack_from('<H', td, q2)[0]
    tags.append((td[q2+2:q2+2+ln].decode(), a)); q = q2 + 2 + ln
have = {n for n, _ in tags}
src = {n: a for n, a in tags}
def cels(fi):   # слой → (x, y, w, h, rgba), связанные кадры разворачиваются
    out = {}
    for t, c in chunks(frames[fi]):
        if t != 0x2005: continue
        d = c[6:]; li, x, y, op, ty = struct.unpack_from('<HhhBH', d, 0)
        if ty == 2:
            w, h = struct.unpack_from('<HH', d, 16); out[li] = (x, y, w, h, zlib.decompress(d[20:]))
        elif ty == 0:
            w, h = struct.unpack_from('<HH', d, 16); out[li] = (x, y, w, h, d[20:20+w*h*4])
        elif ty == 1:
            out[li] = cels(struct.unpack_from('<H', d, 16)[0]).get(li)
    return {k: v for k, v in out.items() if v}
new_tags = b""; ud = b""; added = []
for pre in ("high_", "low_"):
    for s in DRAW:
        name = pre + s
        if name in have: continue
        chs = []
        for li, (x, y, w, h, raw) in sorted(cels(src[s]).items()):
            nm = layers[li] if li < len(layers) else ""
            dx = dy = 0
            if nm in POS and s in anc and nm in anc[s]:
                dx = round(anc[name][nm][0] - anc[s][nm][0]); dy = round(anc[name][nm][1] - anc[s][nm][1])
            chs.append((0x2005, chunk(0x2005, struct.pack("<HhhBHh5s", li, x + dx, y + dy, 255, 2, 0, b"\0"*5) + struct.pack("<HH", w, h) + zlib.compress(raw))))
        fi = len(frames)
        frames.append(frame(chs))
        new_tags += struct.pack("<HHBH6s3sB", fi, fi, 0, 0, b"\0"*6, b"\0\0\0", 0) + STR(name)
        ud += chunk(0x2020, struct.pack("<I", 0))
        added.append(name)
if added:
    td2 = struct.pack("<H", nt + len(added)) + td[2:] + new_tags
    last_ud = ti
    while last_ud + 1 < len(c0) and c0[last_ud + 1][0] == 0x2020: last_ud += 1
    c0 = c0[:ti] + [(0x2018, chunk(0x2018, td2))] + c0[ti+1:last_ud+1] + [(0x2020, ud)] + c0[last_ud+1:]
    dur0 = struct.unpack_from('<H', frames[0], 8)[0]
    # ud — несколько чанков склеены; счётчик чанков считаем честно
    n0 = len(c0) - 1 + len(added)
    data = b"".join(c for _, c in c0)
    frames[0] = struct.pack("<IHHH2sI", 16 + len(data), 0xF1FA, min(n0, 0xFFFF), dur0, b"\0\0", n0) + data
body = b"".join(frames)
hdr = bytearray(b[:128]); struct.pack_into('<I', hdr, 0, 128 + len(body)); struct.pack_into('<H', hdr, 6, len(frames))
open(P, 'wb').write(bytes(hdr) + body)
json.dump(j, open(J, 'w'), ensure_ascii=False, indent=1)
print("добавлено:", added)
