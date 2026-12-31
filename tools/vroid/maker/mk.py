# Общее для частей «Собрать своего»: одна и та же посадка головы и глаз у всех файлов, выгрузка части отдельным .glb.
import sys, os, json
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "heroes"))
import dye as D
import kit as K
from parts import *
FIT = {"girl": dict(head=1.09, eyes=1.12), "boy": dict(head=1.09, eyes=1.20)}
SMILE = {"girl": 0.35, "boy": 0.0}
def begin(sex, src, tex, out, keep=("Body",)):
    start(src, tex, out, keep=keep, smile=SMILE[sex], hair=True, **FIT[sex]); s.sex = sex
    bpy.data.objects.remove(s.hair); s.hair = None; edit()
    for b in list(s.arm.data.edit_bones):
        if "Hair" in b.name: s.arm.data.edit_bones.remove(b)
    done()
    if sex == "boy":      # уголки губ чуть вверх
        fc = s.face; mi = [i for i, m in enumerate(fc.data.materials) if "FaceMouth" in m.name]; mv = np.array([tuple(fc.data.vertices[v].co) for p in fc.data.polygons if p.material_index in mi for v in p.vertices]); mz = float(os.environ.get("MZ", np.quantile(mv[:, 2], .6))); print("MOUTH", mv.min(0), mv.max(0), mz)
        def grin(c): return Vector((c.x, c.y, c.z + .0030 * math.exp(-((abs(c.x) - .0215) / .008) ** 2 - ((c.z - mz) / .010) ** 2))) if c.y > .04 else c
        for k_ in fc.data.shape_keys.key_blocks:
            for q_ in k_.data: q_.co = grin(q_.co)
        for v_ in fc.data.vertices: v_.co = grin(v_.co)

REG = ["torso", "uparm", "loarm", "hand", "thigh", "shin", "foot"]
def region(co, w):       # к какой части тела отнести грань: под сапогом или рукавом её прячут целиком
    n = max(w, key=w.get)
    for k, r in (("UpperArm", "uparm"), ("LowerArm", "loarm"), ("Hand", "hand"), ("Thumb", "hand"), ("Index", "hand"), ("Middle", "hand"), ("Ring", "hand"), ("Little", "hand"), ("UpperLeg", "thigh"), ("LowerLeg", "shin"), ("Foot", "foot"), ("Toe", "foot"), ("Neck", "neck"), ("Head", "neck")):
        if k in n: return r
    return "torso"
def regions():           # кожа тела — отдельными материалами по местам, картинка одна
    b = s.body.data; base = b.materials[s.skin]; ix = {}
    for r in ["neck"] + REG: m = base.copy(); m.name = f"Body_{r}_SKIN"; b.materials.append(m); ix[r] = len(b.materials) - 1
    for p in b.polygons:
        if p.material_index != s.skin: continue
        w = {}
        for v in p.vertices:
            for q, x in s.wt[v].items(): w[q] = w.get(q, 0) + x
        p.material_index = ix[region(None, w)] if w else ix["torso"]
    s.regs = [f"Body_{r}_SKIN" for r in ix]

def save(a, f): Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(f)
def face_base(sex):
    def f(n):
        if "Face_00_SKIN" in n:      # кожа лица: белая, с тенями и румянцем
            c = P.load(P.find(s.tex, "Face_00.png")); h, w = c.shape[:2]; yy, xx = np.mgrid[0:h, 0:w] / h; o = c[..., :3]; md = np.median(o[int(h * .70):int(h * .74), int(w * .4):int(w * .6)].reshape(-1, 3), axis=0); q = np.clip(o / md, 0, 1)
            L = P.lum(q); q = mix(q, np.ones(3), .25 * st(.80, .98, L)); by, bx = .665, .142
            for g in (-1, 1): r = np.hypot((xx - .5 - g * bx) / .055, (yy - by) / .034); b = np.exp(-r ** 2 * 1.1) * .34; hs = (np.sin((xx * g * 1.2 + yy) * 520) > .55) * (r < .75) * .15; q = mix(q, np.array([1., .60, .54]), np.clip(b + hs, 0, .55))
            return np.dstack([q, c[..., 3]])
        if "EyeWhite" in n:         # белок: светлый, под веком прохладная тень
            c = P.load(P.find(s.tex, "EyeWhite")); L = P.lum(c); a, b = np.quantile(L, [.05, .97]); q = np.clip((L - a) / (b - a), 0, 1); return np.dstack([mix(rgb("b9a7bd"), rgb("fffdfb"), st(.15, .85, q)), c[..., 3]])
    return f
def export(face_fn, part, faces=True):
    for m in s.face.data.materials if faces else []:
        q = face_fn(m.name)
        if q is not None: s.pics[m.name] = [q, None]
    if not faces: bpy.data.objects.remove(s.face)
    bname = s.body.data.materials[s.skin].name if s.body else ""; imgs = {}
    for m in bpy.data.materials:
        k0 = bname if m.name in getattr(s, "regs", []) else m.name
        if k0 not in s.pics: continue
        c, k = s.pics[k0]; f = os.path.join(s.tmp, k0 + ".png")
        if k0 not in imgs: save(c, f); imgs[k0] = bpy.data.images.load(f)
        m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); o = nt.nodes.new('ShaderNodeOutputMaterial'); b = nt.nodes.new('ShaderNodeBsdfPrincipled'); nt.links.new(b.outputs[0], o.inputs[0]); t = nt.nodes.new('ShaderNodeTexImage'); t.image = imgs[k0]; nt.links.new(t.outputs['Color'], b.inputs['Base Color'])
    if s.face and faces:         # из форм лица нужны только моргание (13) и улыбка
        kb = s.face.data.shape_keys.key_blocks; bl = kb[{'girl': 14, 'boy': 12}[s.sex]]; keep = {kb[0].name, bl.name}
        for q in [x for x in kb if x.name not in keep]: s.face.shape_key_remove(q)
        [setattr(x, "name", "blink") for x in list(s.face.data.shape_keys.key_blocks)[1:]]
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    json.dump(dict(springs=s.springs, cut=[z[0] + "_CLOTH" for z in s.shells]), open(s.out + ".json", "w"))
    bpy.ops.export_scene.gltf(filepath=s.out, export_format='GLB', export_animations=False, export_morph=True, export_morph_normal=False, export_tangents=False, export_skins=True, export_yup=True, export_all_influences=False, export_def_bones=False); print("DONE", os.path.getsize(s.out) // 1024, "KB")
