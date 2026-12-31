# Чтение и запись .glb одним numpy: сетки с костями, без Blender.
import json, struct, io, numpy as np
CT = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}; NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
def read(p):
    d = open(p, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; return json.loads(d[20:20 + n]), d[28 + n:]
def acc(j, b, i):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); c = NC[a['type']]; dt = CT[a['componentType']]; st = v.get('byteStride'); w = np.dtype(dt).itemsize * c
    if st and st != w: r = np.frombuffer(b, np.uint8, st * (a['count'] - 1) + w, o); r = np.lib.stride_tricks.as_strided(r, (a['count'], w), (st, 1)); return np.frombuffer(r.tobytes(), dt).reshape(-1, c)
    return np.frombuffer(b, dt, a['count'] * c, o).reshape(-1, c)
def world(j):       # место каждого узла в покое (повороты у моделей VRoid нулевые)
    par = {c: i for i, q in enumerate(j['nodes']) for c in q.get('children', [])}; o = []
    for i in range(len(j['nodes'])):
        t = np.zeros(3); k = i
        while k is not None: t = t + np.array(j['nodes'][k].get('translation', [0, 0, 0])); k = par.get(k)
        o.append(t)
    return np.array(o), par
class Out:
    def __init__(s): s.b = b''; s.v = []; s.a = []; s.j = {"asset": {"version": "2.0", "generator": "d4d maker"}, "scene": 0, "extensionsUsed": []}
    def view(s, raw, target=None):
        s.v.append({"buffer": 0, "byteOffset": len(s.b), "byteLength": len(raw), **({"target": target} if target else {})}); s.b += raw + b'\0' * (-len(raw) % 4); return len(s.v) - 1
    def acc(s, x, typ, target=None, box=False):
        x = np.ascontiguousarray(x); ct = {np.dtype(k): v for v, k in CT.items()}[x.dtype]; s.a.append({"bufferView": s.view(x.tobytes(), target), "componentType": ct, "count": len(x), "type": typ, **({"min": x.min(0).tolist(), "max": x.max(0).tolist()} if box else {})}); return len(s.a) - 1
    def save(s, path, **kw):
        s.j.update(kw); s.j["buffers"] = [{"byteLength": len(s.b)}]; s.j["bufferViews"] = s.v; s.j["accessors"] = s.a
        if not s.j["extensionsUsed"]: s.j.pop("extensionsUsed")
        t = json.dumps(s.j, ensure_ascii=False, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4)
        open(path, "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(t) + len(s.b)) + struct.pack("<II", len(t), 0x4E4F534A) + t + struct.pack("<II", len(s.b), 0x004E4942) + s.b); return 28 + len(t) + len(s.b)
