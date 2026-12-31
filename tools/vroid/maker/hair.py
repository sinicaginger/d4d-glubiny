# Волосы для «Собрать своего»: из шести моделей VRoid Project, отданных в CC0 (OpenGameArt, «VRoid Studio CC0 models»), — чёлка, затылок и добавка по отдельности.
# Каждая прядь получает свою полосу общей картинки волос (tex.py) и чуть больше объёма. python hair.py папка_cc0 папка_основ итог/
import sys, os, json, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glb import *
CC, BASE, OUT = sys.argv[1:4]
SRC = {"tails": "hairsample_female/HairSample_Female", "wild": "hairsample_male/HairSample_Male", "bob": "avatarsample_d_0/AvatarSample_D", "round": "avatarsample_e/AvatarSample_E", "soft": "avatarsample_f/AvatarSample_F", "long": "avatarsample_g/AvatarSample_G"}
SKIP = {"tails": ["HAIR_02"], "bob": ["HAIR_02"], "round": ["HAIR_03"], "soft": ["HAIR_03"], "long": ["HAIR_03"]}      # уши, заколки, ленты
def head(j, b):      # череп: основание головы и размеры кожи лица выше него
    W, _ = world(j); h = W[next(i for i, n in enumerate(j['nodes']) if n['name'] == 'J_Bip_C_Head')]; V = []
    for m in j['meshes']:
        for p in m['primitives']:
            if "Face_00_SKIN" in j['materials'][p['material']]['name']: V.append(acc(j, b, p['attributes']['POSITION'])[np.unique(acc(j, b, p['indices']))])
    V = np.vstack(V); V = V[V[:, 1] > h[1] + .06]; return h, np.array([V[:, 0].min(), V[:, 1].min(), V[:, 2].min()]), V.max(0), V
def islands(F, n):
    par = np.arange(n)
    def top(a):
        while par[a] != a: par[a] = par[par[a]]; a = par[a]
        return a
    for a, b, c in F:
        r = top(a)
        for x in (b, c): par[top(x)] = r
    return np.array([top(i) for i in range(n)])
T = {}
for sx in ("girl", "boy"): j, b = read(f"{BASE}/{sx}/{sx}.glb"); T[sx] = head(j, b)
fits = {}
for nm, path in SRC.items():
    j, b = read(f"{CC}/{path}.vrm"); W, par = world(j); h, lo, hi, _ = head(j, b); m = next(q for q in j['meshes'] if q['name'].startswith('Hair')); node = next(q for q in j['nodes'] if q.get('mesh') == j['meshes'].index(m)); sk = j['skins'][node['skin']]['joints']
    A = m['primitives'][0]['attributes']; P, N, U, JN, WT = [acc(j, b, A[k]).copy() for k in ('POSITION', 'NORMAL', 'TEXCOORD_0', 'JOINTS_0', 'WEIGHTS_0')]
    F = np.vstack([acc(j, b, p['indices']).reshape(-1, 3) for p in m['primitives'] if not any(k in j['materials'][p['material']]['name'] for k in SKIP.get(nm, []))]).astype(int); isl = islands(F, len(P)); R = np.random.RandomState(4)
    c = np.array([h[0], (lo[1] + hi[1]) / 2 + .02, (lo[2] + hi[2]) / 2]); fits[nm] = {}
    for sx, (h2, lo2, hi2, _) in T.items(): k = (hi2 - lo2) / (hi - lo); k[1] = (hi2[1] - h2[1]) / (hi[1] - h[1]); o = (lo2 + hi2) / 2 - (lo + hi) / 2 * k; o[1] = h2[1] - h[1] * k[1]; fits[nm][sx] = [*map(float, k), *map(float, o)]
    used = np.unique(F); grp = {}
    for r in np.unique(isl[used]):
        v = np.where(isl == r)[0]; u = U[v, 0]; q = R.rand(); col = R.randint(4); U[v, 0] = (col + .03 + .94 * (u - u.min()) / max(u.max() - u.min(), 1e-6)) / 4; U[v, 1] = np.clip(U[v, 1], .003, .997)
        d = P[v] - c; up = np.clip((d[:, 1] + .05) / .11, 0, 1); up = up * up * (3 - 2 * up); P[v] = P[v] + d * (.05 * (.4 + .6 * up) * (.7 + .6 * q))[:, None]
        tip = P[v][np.argsort(P[v][:, 1])[:max(4, len(v) // 3)]].mean(0) - c; mid = P[v].mean(0) - c; az = abs(np.degrees(np.arctan2(tip[0], -tip[2]))); far = np.abs(P[v][:, 0] - c[0]).max()
        g = "front" if az < 83 else "back"
        if nm == "tails" and (far > (hi[0] - lo[0]) / 2 * 1.42 or P[v][:, 1].max() > hi[1] + .035): g = "ears" if P[v][:, 1].max() > hi[1] + .035 else "extra"
        if nm == "round" and far > (hi[0] - lo[0]) / 2 * 1.38 and P[v][:, 1].min() > h[1] + .06: g = "extra"
        if nm == "long" and far > (hi[0] - lo[0]) / 2 * 1.42 and P[v][:, 1].max() > hi[1] - .02: g = "extra"
        grp.setdefault(g, []).append(r)
    grp.pop("ears", None); out = Out(); hi_ = next(i for i, n in enumerate(j['nodes']) if n['name'] == 'J_Bip_C_Head')
    nodes = [{"name": "J_Bip_C_Head", "translation": h.tolist(), "children": []}]; nid = {hi_: 0}; springs = []
    def add(i):
        if i in nid: return nid[i]
        p = add(par[i]); nodes.append({"name": f"H_{nm}_{len(nodes)}", "translation": (W[i] - W[par[i]]).tolist()}); nid[i] = len(nodes) - 1; nodes[p].setdefault("children", []).append(nid[i]); return nid[i]
    grp_sp = {q: g for g in j['extensions']['VRM']['secondaryAnimation']['boneGroups'] for q in g['bones']}; meshes = []
    for g, rs in grp.items():
        fs = F[np.isin(isl[F[:, 0]], rs)]; vs = np.unique(fs); ix = np.full(len(P), -1); ix[vs] = np.arange(len(vs)); jn = JN[vs].astype(int); wt = WT[vs].astype(np.float32)
        for a in np.unique(jn[wt > 0]):
            n_ = sk[a]
            while n_ not in nid and 'Hair' not in j['nodes'][n_]['name'] : n_ = hi_
            i = add(n_)
        mp = np.array([nid.get(sk[a], 0) for a in range(len(sk))]); jj = np.where(wt > 0, mp[jn], 0)
        meshes.append({"name": g, "primitives": [{"attributes": {"POSITION": out.acc(P[vs].astype(np.float32), "VEC3", 34962, True), "NORMAL": out.acc(N[vs].astype(np.float32), "VEC3", 34962), "TEXCOORD_0": out.acc(U[vs].astype(np.float32), "VEC2", 34962), "JOINTS_0": out.acc(jj.astype(np.uint16), "VEC4", 34962), "WEIGHTS_0": out.acc(wt, "VEC4", 34962)}, "indices": out.acc(ix[fs].ravel().astype(np.uint32), "SCALAR", 34963), "material": 0}]})
    # концы цепочек тоже нужны: по ним качается последняя косточка
    for i, q in enumerate(j['nodes']):
        if 'Hair' in q['name'] and par.get(i) in nid and i not in nid: add(i)
    for i, q in grp_sp.items():
        if i in nid and q['comment'] == '':
            e = i
            while j['nodes'][e].get('children'): e = j['nodes'][e]['children'][0]
            if e in nid and e != i: springs.append([nodes[nid[i]]["name"], nodes[nid[e]]["name"], q['stiffiness'], q['gravityPower'], q['dragForce'], q['hitRadius']])
    ns = len(nodes); ibm = []; Wn = {v: W[k] for k, v in nid.items()}
    for i in range(ns): M = np.eye(4, dtype=np.float32); M[3, :3] = -Wn[i]; ibm.append(M.ravel())
    ib = out.acc(np.array(ibm, dtype=np.float32), "MAT4"); roots = [0]
    for k in range(len(meshes)): nodes.append({"name": meshes[k]["name"], "mesh": k, "skin": 0}); roots.append(len(nodes) - 1)
    sz = out.save(f"{OUT}/hair_{nm}.part", nodes=nodes, scenes=[{"nodes": roots}], skins=[{"joints": list(range(ns)), "inverseBindMatrices": ib}], meshes=meshes, materials=[{"name": "HAIR"}], extras={"springs": springs, "fit": fits[nm]})
    print(nm, sz // 1024, "KB", {g: len(r) for g, r in grp.items()}, "bones", ns, "springs", len(springs), fits[nm]["girl"])
