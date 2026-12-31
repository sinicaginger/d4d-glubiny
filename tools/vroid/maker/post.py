# Готовая часть героя: прозрачность материалов как у исходника, картинки в WebP, качание и посадка — в extras. python post.py исходник.vrm часть.glb итог.part [папка картинок прогона DYE=W] [основа.part — чьи кости]
import json, struct, sys, io, os
from PIL import Image
def rd(p): b = open(p, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; return json.loads(b[20:20 + n]), b[28 + n:]
a, _ = rd(sys.argv[1]); j, d = rd(sys.argv[2]); old = {q["name"]: q for q in a["materials"]}
ex = json.load(open(sys.argv[2] + ".json")) if os.path.exists(sys.argv[2] + ".json") else {}
for q in j["materials"]:
    n = q["name"]; o = old.get(n) or (next((v for k, v in old.items() if "Body_00_SKIN" in k), None) if n.startswith("Body_") else None)
    if o:
        q["alphaMode"] = o.get("alphaMode", "OPAQUE")
        if "alphaCutoff" in o: q["alphaCutoff"] = o["alphaCutoff"]
    if n in ex.get("cut", []): q["alphaMode"] = "MASK"; q["alphaCutoff"] = .5
    q["doubleSided"] = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import numpy as np
if len(sys.argv) > 4:      # места, которые красит игра: вторая картинка у материала (лежит как emissiveTexture)
    done = {}
    for q in j["materials"]:
        n = q["name"]; f = os.path.join(sys.argv[4], n + ".png"); f = f if os.path.exists(f) else os.path.join(sys.argv[4], "Outfit_CLOTH.png")
        if "_CLOTH" not in n or not os.path.exists(f): continue
        if f not in done:
            w = np.asarray(Image.open(f).convert("RGB")).astype(int); w = w - w.min(2, keepdims=True); b = io.BytesIO(); Image.fromarray(w.astype(np.uint8)).save(b, "PNG"); b = b.getvalue()
            j["bufferViews"].append({"buffer": 0, "byteOffset": len(d), "byteLength": len(b)}); d += b + b"\0" * (-len(b) % 4); j["images"].append({"bufferView": len(j["bufferViews"]) - 1, "mimeType": "image/png", "name": "zones"}); j["textures"].append({"source": len(j["images"]) - 1}); done[f] = len(j["textures"]) - 1
        q["emissiveTexture"] = {"index": done[f]}
if len(sys.argv) > 5:      # модель с другими длинами костей — на кости нашей основы
    from glb import acc, world
    bj, bd = rd(sys.argv[5]); BW, _ = world(bj); to = {n["name"]: BW[i] for i, n in enumerate(bj["nodes"])}; W_, par = world(j); sh = {}
    def shift(i):
        if i in sh: return sh[i]
        n = j["nodes"][i]["name"]; sh[i] = to[n] - W_[i] if n in to and n.startswith("J_Bip") else (shift(par[i]) if i in par else np.zeros(3)); return sh[i]
    d = bytearray(d); far = 0
    def put(i, a): v = j["bufferViews"][j["accessors"][i]["bufferView"]]; o = v.get("byteOffset", 0) + j["accessors"][i].get("byteOffset", 0); d[o:o + a.nbytes] = a.tobytes()
    for n in j["nodes"]:
        if "mesh" not in n or "skin" not in n: continue
        S = np.array([shift(i) for i in j["skins"][n["skin"]]["joints"]]); seen = set()
        for p in j["meshes"][n["mesh"]]["primitives"]:
            a = p["attributes"]
            if a["POSITION"] in seen: continue
            seen.add(a["POSITION"]); X = acc(j, bytes(d), a["POSITION"]).copy(); K = acc(j, bytes(d), a["JOINTS_0"]); G = acc(j, bytes(d), a["WEIGHTS_0"]); m = (S[K] * G[..., None]).sum(1); far = max(far, np.abs(m).max()); X = (X + m).astype(np.float32); put(a["POSITION"], X); j["accessors"][a["POSITION"]].update(min=X.min(0).tolist(), max=X.max(0).tolist())
    if far > .001:
        print("REFIT", round(float(far), 3)); assert all("rotation" not in n or abs(n["rotation"][3]) > .9999 for n in j["nodes"] if n["name"].startswith("J_Bip")), "повороты костей"
        for i, n in enumerate(j["nodes"]):
            if "mesh" in n: continue
            p = shift(par[i]) if i in par else np.zeros(3); n["translation"] = (np.array(n.get("translation", [0, 0, 0])) + shift(i) - p).tolist()
        for q in j["skins"]:
            M = acc(j, bytes(d), q["inverseBindMatrices"]).copy().reshape(-1, 4, 4)
            for k, i in enumerate(q["joints"]): T_ = np.eye(4); T_[3, :3] = -shift(i); M[k] = T_ @ M[k]
            put(q["inverseBindMatrices"], M.astype(np.float32))
    d = bytes(d)
im = {i["bufferView"]: i for i in j.get("images", [])}; out = b""; SIZE = int(os.environ.get("SIZE", 2048))
for i, bv in enumerate(j["bufferViews"]):
    c = d[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]]
    if i in im:
        p = Image.open(io.BytesIO(c)); q = io.BytesIO()
        if max(p.size) > SIZE: p = p.resize((p.width * SIZE // max(p.size), p.height * SIZE // max(p.size)), Image.LANCZOS)
        p.save(q, "WEBP", quality=90, method=5, alpha_quality=95); c = q.getvalue(); im[i]["mimeType"] = "image/webp"
    bv["byteOffset"] = len(out); bv["byteLength"] = len(c); out += c + b"\0" * (-len(c) % 4)
if im:
    j.setdefault("extensionsUsed", []).append("EXT_texture_webp")
    for q in j["textures"]: q.setdefault("extensions", {})["EXT_texture_webp"] = {"source": q["source"]}
j["extras"] = {**j.get("extras", {}), **{k: v for k, v in ex.items() if k != "cut"}}
if j["extras"].get("springs") and isinstance(j["extras"]["springs"][0], dict): j["extras"]["springs"] = []
j["buffers"][0]["byteLength"] = len(out); t = json.dumps(j, ensure_ascii=False, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4)
open(sys.argv[3], "wb").write(struct.pack("<III", 0x46546C67, 2, 20 + len(t) + 8 + len(out)) + struct.pack("<II", len(t), 0x4E4F534A) + t + struct.pack("<II", len(out), 0x004E4942) + out); print(sys.argv[3], len(out) // 1024, "KB", [(m["name"], m.get("alphaMode")) for m in j["materials"]], [(m["name"], len(m["primitives"])) for m in j["meshes"]])
