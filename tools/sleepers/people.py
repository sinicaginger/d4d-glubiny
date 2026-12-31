"""Спящие в небе страшной ночи: силуэты незнакомых людей, сложены как наши герои. Висят на проводе за спину, руки, ноги, голова и волосы свободно свисают.
Тела — AvatarSample_A, B, C, от которых пошли и герои (VRoid Project, npm @v-idol/vidol-agent-sample-{a,b,c}, права — models/vroid/ПРОЧТИ.md):
поставлены в позу и упрощены, от цвета осталась только тень в складках.
python3 tools/sleepers/people.py ПАПКА_С_sa_sb_sc /tmp/sl   → *.bin, потом godot --headless --script tools/sleepers/pack.gd -- /tmp/sl → models/sleepers
Точка 0 — место, куда входит провод. Цвет вершины: rgb — тень в складках, a — 0 провод, 1 тело."""
import io, json, struct, sys
import numpy as np
from PIL import Image
import fast_simplification

TY = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

def rot(ax, deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a)
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[ax])

def between(a, b, k):
    """доля k пути от поворота a к повороту b"""
    r = b @ a.T; w = np.arccos(np.clip((np.trace(r) - 1) / 2, -1, 1))
    if w < 1e-5: return a
    x = np.array([r[2, 1] - r[1, 2], r[0, 2] - r[2, 0], r[1, 0] - r[0, 1]]); x /= np.linalg.norm(x) + 1e-9
    K = np.array([[0, -x[2], x[1]], [x[2], 0, -x[0]], [-x[1], x[0], 0]]); w *= k
    return (np.eye(3) + np.sin(w) * K + (1 - np.cos(w)) * K @ K) @ a

class Vrm:
    def __init__(s, path):
        b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]
        s.j = json.loads(b[20:20 + n]); s.d = b[28 + n:]; s.v = s.j["extensions"]["VRM"]
        s.bone = {h["bone"]: h["node"] for h in s.v["humanoid"]["humanBones"]}
        s.nodes = s.j["nodes"]; s.par = {c: i for i, q in enumerate(s.nodes) for c in q.get("children", [])}
        s.pos, s.rest = {}, {}
        for i in range(len(s.nodes)): s.where(i)
        s.tex = {}
    def where(s, i):
        if i not in s.pos:
            t = np.array(s.nodes[i].get("translation", [0, 0, 0]), float); x, y, z, w = s.nodes[i].get("rotation", [0, 0, 0, 1])
            q = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
            if i in s.par: s.where(s.par[i]); t = s.pos[s.par[i]] + s.rest[s.par[i]] @ t; q = s.rest[s.par[i]] @ q
            s.pos[i], s.rest[i] = t, q
        return s.pos[i]
    def acc(s, i):
        a = s.j["accessors"][i]; bv = s.j["bufferViews"][a["bufferView"]]; t = TY[a["componentType"]]; c = NC[a["type"]]
        o = bv.get("byteOffset", 0) + a.get("byteOffset", 0); st = bv.get("byteStride", 0); sz = np.dtype(t).itemsize * c
        if st and st != sz:
            return np.stack([np.frombuffer(s.d, t, c, o + k * st) for k in range(a["count"])])
        return np.frombuffer(s.d, t, a["count"] * c, o).reshape(-1, c)
    def colour(s, mat, uv):
        m = s.j["materials"][mat]; p = m.get("pbrMetallicRoughness", {}); f = np.array(p.get("baseColorFactor", [1, 1, 1, 1]))
        mp = s.v["materialProperties"][mat]; f = np.array(mp["vectorProperties"].get("_Color", f))
        ti = mp["textureProperties"].get("_MainTex", p.get("baseColorTexture", {}).get("index"))
        if ti is None: return np.tile(f, (len(uv), 1))
        if ti not in s.tex:
            q = s.j["images"][s.j["textures"][ti]["source"]]; bv = s.j["bufferViews"][q["bufferView"]]; o = bv.get("byteOffset", 0)
            im = Image.open(io.BytesIO(s.d[o:o + bv["byteLength"]])).convert("RGBA")
            s.tex[ti] = np.asarray(im.resize((512, 512), Image.BOX)) / 255.0
        t = s.tex[ti]; h = len(t); x = (np.floor((uv % 1.0) * h)).astype(int) % h
        return t[x[:, 1], x[:, 0]] * f
    def pose(s, rots):
        """rots: узел → поворот в мире; остальные повторяют родителя"""
        R, P = {}, {}
        def go(i):
            if i in R: return
            if i in s.par:
                p = s.par[i]; go(p); P[i] = P[p] + R[p] @ (s.pos[i] - s.pos[p]); r = R[p]
            else: P[i] = s.pos[i].copy(); r = np.eye(3)
            q = rots.get(i); R[i] = r if q is None else q(r) if callable(q) else q
        for i in range(len(s.nodes)): go(i)
        return R, P

def body(m, rots):
    R, P = m.pose(rots); V, N, C, F, HAIR, SKIN = [], [], [], [], [], []; k = 0
    for nd in m.nodes:
        if "mesh" not in nd: continue
        sk = m.j["skins"][nd["skin"]]; J = sk["joints"]
        M = np.stack([R[q] for q in J]); T = np.stack([P[q] - R[q] @ m.pos[q] for q in J])
        for pr in m.j["meshes"][nd["mesh"]]["primitives"]:
            a = pr["attributes"]; name = m.j["materials"][pr["material"]]["name"]
            if any(w in name for w in ("EyeHighlight", "EyeIris", "EyeWhite", "FaceMouth", "Eyelash", "Eyeline", "FaceBrow", "EyeExtra")): continue
            v = m.acc(a["POSITION"]).astype(float); n = m.acc(a["NORMAL"]).astype(float)
            j = m.acc(a["JOINTS_0"]).astype(int); w = m.acc(a["WEIGHTS_0"]).astype(float); w /= w.sum(1, keepdims=True)
            v2 = sum(w[:, q, None] * (np.einsum("nij,nj->ni", M[j[:, q]], v) + T[j[:, q]]) for q in range(4))
            n2 = sum(w[:, q, None] * np.einsum("nij,nj->ni", M[j[:, q]], n) for q in range(4))
            c = m.colour(pr["material"], m.acc(a["TEXCOORD_0"]).astype(float)); f = m.acc(pr["indices"]).reshape(-1, 3).astype(int)
            f = f[c[f, 3].mean(1) > .5]
            V.append(v2); N.append(n2); C.append(c[:, :3]); F.append(f + k); SKIN.append(np.full(len(v2), "Body" in name and "SKIN" in name.upper())); HAIR.append(np.full(len(v2), "HAIR" in name.upper())); k += len(v2)
    return R, P, np.concatenate(V), np.concatenate(N), np.concatenate(C), np.concatenate(F), np.concatenate(HAIR), np.concatenate(SKIN)

def light(v, n, f, dirs=96, res=300):
    """доля неба, видная из точки: карты глубины с многих сторон"""
    rng = np.random.default_rng(3); area = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1)
    pick = rng.choice(len(f), 900000, p=area / area.sum()); r = rng.random((len(pick), 2)); r[r.sum(1) > 1] = 1 - r[r.sum(1) > 1]
    t = f[pick]; pts = v[t[:, 0]] + r[:, :1] * (v[t[:, 1]] - v[t[:, 0]]) + r[:, 1:] * (v[t[:, 2]] - v[t[:, 0]])
    sm = np.zeros(len(v)); al = np.zeros(len(v)); seen = np.zeros(len(v), int); mid = v.mean(0); wide = np.abs(v - mid).max() * 1.8
    for i in range(dirs):
        z = 1 - 2 * (i + .5) / dirs; ph = i * 2.39996; q = np.sqrt(1 - z * z); d = np.array([q * np.cos(ph), z, q * np.sin(ph)])
        x = np.cross(d, [0, 1, .01]); x /= np.linalg.norm(x); y = np.cross(d, x)
        ij = lambda p: ((((p - mid) @ x) / wide * .5 + .5) * res).astype(int) * res + ((((p - mid) @ y) / wide * .5 + .5) * res).astype(int)
        top = np.full(res * res, -1e9); np.maximum.at(top, ij(pts), pts @ d)
        ok = v @ d > top[ij(v)] - .014; co = np.clip(n @ d, 0, 1); sm += ok * co; al += co; seen += ok
    return sm / np.maximum(al, 1e-6), seen

def thin_out(v, c, f, n, goal):
    """упростить и вернуть цвет и нормали от ближайших точек"""
    key = np.round(v / 2e-4).astype(np.int64); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel()
    f2 = inv[f]; f2 = f2[(f2[:, 0] != f2[:, 1]) & (f2[:, 1] != f2[:, 2]) & (f2[:, 0] != f2[:, 2])]
    o, t = fast_simplification.simplify(v[first].astype(np.float32), f2.astype(np.int32), target_count=goal, agg=4)
    from scipy.spatial import cKDTree
    live = np.unique(f); v, c, n = v[live], c[live], n[live]
    near = cKDTree(v).query(o, k=3)[1]
    fn = np.cross(o[t[:, 1]] - o[t[:, 0]], o[t[:, 2]] - o[t[:, 0]]); own = np.zeros_like(o); 
    for q in range(3): np.add.at(own, t[:, q], fn)
    own /= np.linalg.norm(own, axis=1, keepdims=True) + 1e-12
    w = np.clip(np.einsum("nki,ni->nk", n[near], own), .02, 1)[..., None]
    nn = (n[near] * w).sum(1); nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9
    return o.astype(float), (c[near] * w).sum(1) / w.sum(1), nn, t

def cable(sides, parts):
    """трубка 0..1 по высоте; x и z — направление, толщину даёт шейдер"""
    v = np.array([(np.cos(2 * np.pi * j / sides), i / parts, np.sin(2 * np.pi * j / sides)) for i in range(parts + 1) for j in range(sides)])
    t = []
    for i in range(parts):
        for j in range(sides):
            a, b = i * sides + j, i * sides + (j + 1) % sides
            t += [(a, a + sides, b), (b, a + sides, b + sides)]
    return v, v * [1, 0, 1], np.array(t)

# что у кого висит как: голова и кисти тяжелее, колени чуть согнуты, левое и правое не одинаковы
MEN = {
    "a": dict(lay=56, at=.35, bend=(10, 16), head=(46, 8, 10), arm=((8, 6), (-4, 10)), fore=(14, 22), thigh=((26, 5), (12, 4)), shin=(-22, -34), foot=48),
    "b": dict(lay=44, at=.75, bend=(8, 12), head=(44, -14, -8), arm=((14, 12), (4, 7)), fore=(30, 16), thigh=((10, 4), (24, 7)), shin=(-18, -42), foot=52),
    "c": dict(lay=66, at=.10, bend=(12, 20), head=(34, 12, 6), arm=((-2, 9), (10, 6)), fore=(18, 10), thigh=((30, 7), (18, 5)), shin=(-40, -24), foot=44),
    "a2": dict(lay=60, at=.40, bend=(12, 14), head=(40, -10, 8), arm=((2, 14), (16, 8)), fore=(12, 26), thigh=((16, 8), (34, 4)), shin=(-30, -48), foot=50),
    "c2": dict(lay=50, at=.55, bend=(10, 18), head=(46, 6, -10), arm=((10, 8), (0, 12)), fore=(24, 12), thigh=((20, 4), (6, 7)), shin=(-46, -20), foot=46),
}

def person(path, q):
    m = Vrm(path); B = m.bone; z = np.sign(m.pos[B["leftToes"]][2] - m.pos[B["leftFoot"]][2])      # куда смотрит
    turn = np.eye(3) if z > 0 else rot("y", 180)
    lx = np.sign((turn @ (m.pos[B["leftHand"]] - m.pos[B["hips"]]))[0])        # левая рука — в +x или −x
    def rots(lay):       # lay — насколько лежит грудь: 0 стоя, 90 лицом вниз. Конечности меряются от отвеса
        r = {}; put = lambda b, M: r.__setitem__(B[b], M @ turn) if b in B else None
        X = lambda a: rot("x", a)
        put("hips", X(lay - q["bend"][1])); put("spine", X(lay - q["bend"][0] * .5)); put("chest", X(lay)); put("upperChest", X(lay + 5))
        put("neck", rot("y", q["head"][1] * .4) @ X(lay + q["head"][0] * .5)); put("head", rot("z", q["head"][2]) @ rot("y", q["head"][1]) @ X(min(lay + q["head"][0] * 1.35, 118)))
        for i, s in enumerate(("left", "right")):
            sg = lx if i == 0 else -lx; fw, out = q["arm"][i]
            hang = lambda f_, o_: X(-f_) @ rot("z", -sg * (90 - o_)) @ rot("x", 25)
            put(s + "Shoulder", X(lay + 5) @ rot("y", -sg * 14)); put(s + "UpperArm", hang(fw, out)); put(s + "LowerArm", hang(fw + q["fore"][i], out * .3)); put(s + "Hand", hang(fw + q["fore"][i] - 14, 0))
            for fg in ("Thumb", "Index", "Middle", "Ring", "Little"):
                for k_, seg in enumerate(("Proximal", "Intermediate", "Distal")):
                    cu = (12 + 5 * k_) * (.4 if fg == "Thumb" else 1)
                    if s + fg + seg in B: r[B[s + fg + seg]] = lambda p, cu=cu, sg=sg: p @ turn.T @ rot("z", -sg * cu) @ turn
            tf, to = q["thigh"][i]
            put(s + "UpperLeg", rot("z", sg * to) @ X(-tf)); put(s + "LowerLeg", rot("z", sg * to * .3) @ X(-tf - q["shin"][i])); put(s + "Foot", X(-tf - q["shin"][i] + q["foot"])); put(s + "Toes", X(-tf - q["shin"][i] + q["foot"] + 12))
        for i, nd in enumerate(m.nodes):        # волосы и подол тянет вниз
            nm = nd.get("name", "")
            k = next((k for w, k in (("Hair", .34), ("Braid", .5), ("Scarf", .5), ("Skirt", .30), ("Tail", .25)) if w in nm), 0)
            if k and i not in r: r[i] = lambda p, k=k: between(p, turn, k)
        return r
    def hold(P, R, v, n):      # точка на спине между chest и шеей
        a, b = P[B["spine"]], P[B["neck"]]; c = a + (b - a) * (.38 + .22 * q["at"]); back = R[B["chest"]] @ turn.T @ np.array([0, 0, -1.0]); d = v - c
        s = d @ back; ok = (np.linalg.norm(d - s[:, None] * back, axis=1) < .025) & (s > 0) & (s < .25); return c + back * s[ok].max(), back
    lay = q["lay"]; R, P, v, n, c, f, hr, sk = body(m, rots(lay)); at, back = hold(P, R, v[~hr], n)
    w = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1); cg = (v[f].mean(1) * w[:, None]).sum(0) / w.sum()
    print(path[-24:], "наклон", round(lay), "точка", at.round(2), "тяжесть", cg.round(2))
    return v - at, n, c, f, sk

if __name__ == "__main__":
    src, out = sys.argv[1:3]
    for i, (nm, q) in enumerate(MEN.items()):
        v, n, c, f, sk = person(f"{src}/s{nm[0]}/package/model.vrm", q)
        sky, seen = light(v, n, f); f = f[seen[f].max(1) >= np.where(sk[f[:, 0]], 14, 2)]     # тело под одеждой убрать
        col = np.repeat(np.clip(sky * 1.5, 0, 1)[:, None], 3, 1)
        for far, goal, cab in ((0, 3400, (6, 24)), (1, 520, (3, 6))):
            o, k, nn, t = thin_out(v, col, f, n, goal); cv, cn, ct = cable(*cab)
            t = np.concatenate([t, ct + len(o)]); O = np.concatenate([o, cv]); nn = np.concatenate([nn, cn])
            k = np.concatenate([np.c_[k, np.ones(len(k))], np.tile([.5, .5, .5, 0], (len(cv), 1))])
            print(i, far, len(O), len(t), o.min(0).round(2), o.max(0).round(2))
            with open(f"{out}/s{i}{far}.bin", "wb") as w:
                w.write(np.array([len(O), len(t)], np.int32).tobytes())
                for a_ in (O, nn, k): w.write(a_.astype(np.float32).tobytes())
                w.write(t[:, ::-1].astype(np.int32).tobytes())     # у движка лицо — по часовой стрелке
