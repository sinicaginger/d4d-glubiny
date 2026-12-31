# Возвращает файлу из Blender описание VRM (кости человека, моргание, качание, материалы), взятое у основы.
# python vrmfix.py основа.vrm итог.glb герой.vrm
import json, struct, sys
def rd(p):
    b = open(p, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; return json.loads(b[20:20 + n]), b[28 + n:]
a, _ = rd(sys.argv[1]); j, d = rd(sys.argv[2]); v = json.loads(json.dumps(a["extensions"]["VRM"]))
nm = {n["name"]: i for i, n in enumerate(j["nodes"])}; m = lambda i: nm.get(a["nodes"][i]["name"], -1)
for b in v["humanoid"]["humanBones"]: b["node"] = m(b["node"])
face = next(i for i, q in enumerate(j["meshes"]) if q["primitives"][0].get("targets"))
for g in v["blendShapeMaster"]["blendShapeGroups"]:
    for b in g["binds"]: b["mesh"] = face
sa = v["secondaryAnimation"]; sa["colliderGroups"] = []; gs = []
for g in sa["boneGroups"]:
    if g["comment"] in ("Bust", "Hood", "HoodString"): continue
    g["bones"] = [m(i) for i in g["bones"]]; g["center"] = -1; g["colliderGroups"] = []; gs.append(g)
gs.append({"comment": "Scarf", "stiffiness": 0.35, "gravityPower": 0.12, "gravityDir": {"x": 0, "y": -1, "z": 0}, "dragForce": 0.45, "center": -1, "hitRadius": 0.02, "bones": [nm["ScarfA1"], nm["ScarfB1"]], "colliderGroups": []})
for c, st, gr, bs in (("Braid", 0.55, 0.10, ["Braid1"]), ("Panel", 0.55, 0.10, ["PanelL1", "PanelR1"])):
    gs.append({"comment": c, "stiffiness": st, "gravityPower": gr, "gravityDir": {"x": 0, "y": -1, "z": 0}, "dragForce": 0.45, "center": -1, "hitRadius": 0.02, "bones": [nm[q] for q in bs], "colliderGroups": []})
sa["boneGroups"] = gs
old = {q["name"]: (q, p) for q, p in zip(a["materials"], v["materialProperties"])}; pr = []
for q in j["materials"]:
    o = old.get(q["name"])
    if o: q["alphaMode"] = o[0].get("alphaMode", "OPAQUE")
    if o and "alphaCutoff" in o[0]: q["alphaCutoff"] = o[0]["alphaCutoff"]
    q["doubleSided"] = True; pr.append({"name": q["name"], "shader": "VRM_USE_GLTFSHADER", "renderQueue": o[1]["renderQueue"] if o else 2000, "floatProperties": {}, "vectorProperties": {}, "textureProperties": {}, "keywordMap": {}, "tagMap": {}})
v["materialProperties"] = pr; v["firstPerson"] = {}; v["meta"].pop("texture", None); v["meta"]["title"] = "Hero (based on AvatarSample_A, VRoid Project)"
j.setdefault("extensions", {})["VRM"] = v; j.setdefault("extensionsUsed", []).append("VRM")
t = json.dumps(j, ensure_ascii=False, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4)
open(sys.argv[3], "wb").write(struct.pack("<III", 0x46546C67, 2, 20 + len(t) + 8 + len(d)) + struct.pack("<II", len(t), 0x4E4F534A) + t + struct.pack("<II", len(d), 0x004E4942) + d)
print([(q["name"], q.get("alphaMode")) for q in j["materials"]], len(d) // 1024, "KB")
