# Описание VRM для собранного героя + картинки в WebP (файл в 3–4 раза легче). python vrm.py основа.vrm итог.glb герой.vrm "Имя"
import json, struct, sys, io, os
from PIL import Image
def rd(p): b = open(p, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; return json.loads(b[20:20 + n]), b[28 + n:]
a, _ = rd(sys.argv[1]); j, d = rd(sys.argv[2]); ex = json.load(open(sys.argv[2] + ".json")); v = json.loads(json.dumps(a["extensions"]["VRM"])); nm = {n["name"]: i for i, n in enumerate(j["nodes"])}; m = lambda i: nm.get(a["nodes"][i]["name"], -1)
for b in v["humanoid"]["humanBones"]: b["node"] = m(b["node"])
face = next(i for i, q in enumerate(j["meshes"]) if q["primitives"][0].get("targets"))
for g in v["blendShapeMaster"]["blendShapeGroups"]:
    for b in g["binds"]: b["mesh"] = face
sa = v["secondaryAnimation"]; sa["colliderGroups"] = []; gs = []
for g in sa["boneGroups"]:
    if g["comment"] in ("Bust", "Hood", "HoodString") or "Skirt" in g["comment"]: continue
    g["bones"] = [m(i) for i in g["bones"] if m(i) >= 0]; g["center"] = -1; g["colliderGroups"] = []
    if g["bones"]: gs.append(g)
for q in ex["springs"]: gs.append({"comment": q["name"], "stiffiness": q["stiff"], "gravityPower": q["grav"], "gravityDir": {"x": 0, "y": -1, "z": 0}, "dragForce": q["drag"], "center": -1, "hitRadius": q["rad"], "bones": [nm[q["root"]]], "colliderGroups": []})
sa["boneGroups"] = gs; old = {q["name"]: (q, p) for q, p in zip(a["materials"], v["materialProperties"])}; pr = []
for q in j["materials"]:
    o = old.get(q["name"])
    if o: q["alphaMode"] = o[0].get("alphaMode", "OPAQUE")
    if o and "alphaCutoff" in o[0]: q["alphaCutoff"] = o[0]["alphaCutoff"]
    if q["name"] in ex["cut"]: q["alphaMode"] = "MASK"; q["alphaCutoff"] = 0.5
    q["doubleSided"] = True; pr.append({"name": q["name"], "shader": "VRM_USE_GLTFSHADER", "renderQueue": o[1]["renderQueue"] if o else 2000, "floatProperties": {}, "vectorProperties": {}, "textureProperties": {}, "keywordMap": {}, "tagMap": {}})
v["materialProperties"] = pr; v["firstPerson"] = {}; t0 = v["meta"]["title"]; v["meta"].pop("texture", None); v["meta"]["title"] = f"{sys.argv[4]} (based on {t0}, VRoid Project)"
j.setdefault("extensions", {})["VRM"] = v; j.setdefault("extensionsUsed", []).append("VRM"); im = {i["bufferView"]: i for i in j["images"]}; out = b""
for i, bv in enumerate(j["bufferViews"]):
    c = d[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]]
    if i in im: q = io.BytesIO(); p = Image.open(io.BytesIO(c)); p.save(q, "WEBP", quality=90, method=5, alpha_quality=95, exact=False); c = q.getvalue(); im[i]["mimeType"] = "image/webp"
    bv["byteOffset"] = len(out); bv["byteLength"] = len(c); out += c + b"\0" * (-len(c) % 4)
j["extensionsUsed"].append("EXT_texture_webp")
for q in j["textures"]: q.setdefault("extensions", {})["EXT_texture_webp"] = {"source": q["source"]}
j["buffers"][0]["byteLength"] = len(out); t = json.dumps(j, ensure_ascii=False, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4)
open(sys.argv[3], "wb").write(struct.pack("<III", 0x46546C67, 2, 20 + len(t) + 8 + len(out)) + struct.pack("<II", len(t), 0x4E4F534A) + t + struct.pack("<II", len(out), 0x004E4942) + out); print("VRM", len(out) // 1024, "KB", len(j["images"]), "pics")
