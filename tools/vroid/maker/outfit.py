# Одежда для «Собрать своего»: python outfit.py вещь girl|boy основа.vrm папка_картинок итог.glb. Код росписи берём у готовых героев (heroes/*.py)
# по заголовкам «# ── … ──», краски подменяет dye.py. Запуск — build.sh: два раза, DYE=F и DYE=W.
import re
from mk import *
from dye import trio, dye, fix, rgb, W
what, sex = sys.argv[1:3]; SRC, TEX, OUT = sys.argv[3:6]; HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "heroes")
KEEP = dict(dress=("Body", "Tops"), vest=("Body", "Tops", "Accessory"), skirt=("Body", "Bottoms"), jacket=("Body", "Tops"), robe=("Body", "Tops"), shirt=("Body", "Tops"), pants=("Body", "Bottoms"), breeches=("Body", "Bottoms"), loafers=("Body", "Shoes"), shoes=("Body", "Shoes")).get(what, ("Body",))
begin(sex, SRC, TEX, OUT, keep=KEEP); J = s.J; b = s.body.data
A, AD, AL = trio("A"); B2, B2D, B2L = trio("B", .76, 1.0, .10); GOLD = P.GOLD; LE, LED, LEL = rgb("7d4a2c"), rgb("3a1d16"), rgb("c08a55")
def take(hero, *heads, stop=None):      # куски скрипта героя между заголовками
    q = re.split(r"(?m)^# ── (.+?) ──.*$", open(os.path.join(HERE, hero + ".py")).read()); d = {q[i]: q[i + 1] for i in range(1, len(q), 2)}
    return "\n".join(next(v for k, v in d.items() if k.startswith(h)) for h in heads)
def run(code, **sub):
    for a_, b_ in sub.get("rep", []): assert a_ in code, a_; code = code.replace(a_, b_)
    exec(code, globals())
idx = lambda k: next(i for i, m in enumerate(b.materials) if k in m.name)
def cloth_mesh(k): i = idx(k); return i, {v for p in b.polygons if p.material_index == i for v in p.vertices}
AZ, NZ, HZ, LZ, KZ = J["R_UpperArm"].z, J["C_Neck"].z, J["C_Hips"].z, J["R_UpperLeg"].z, J["R_LowerLeg"].z; UA, EL, WR = J["R_UpperArm"].x, J["R_LowerArm"].x, J["R_Hand"].x
wh, ws, wc, wn = one("C_Hips"), one("C_Spine"), one("C_Chest"), one("C_Neck"); cloth = bvh(); s.extra = {}; HIDE = []
common(); tile("sling", .95, .040, P.strap); tile("bracer", .24, .16, P.bracer); tile("boot", .36, .36, P.boot); tile("cuff", .42, .075, P.cuff); s.foot = 1.10 if sex == "boy" else .98; s.toe = .022 if sex == "boy" else .004
def group(n): s.group = n
def ground(top, k=1.):          # ткань из картинки основы: складки → краска
    global f, al, c, ax, zz, body, on, sl, fr
    f, al = folds(s.tex, k_ := KEY); c = B(f.shape[0], mats={top}); al = al * c.on; ax, zz = c.ax, c.z; on = np.ones_like(ax); return c
def sh(k, dk, md, lt, amt=1., wv=True):
    q = c.n(.05, .05, .07, 1) * .22 + f * amt; o = mix(mix(dk, md, st(-.9, .05, q)), lt, st(.10, 1., q) * .6); o = mix(o, dk * .85, np.exp(-((q + .42) / .06) ** 2) * .28); o = o * (1 + .03 * c.n(.004, .004, .02, 3))[..., None]
    if wv: o = o * (1 + .022 * np.sin(zz * 2300) * np.sin((c.x + c.y) * 2300))[..., None]
    c.over(o, k)
def picture(i): s.extra[b.materials[i].name] = [np.dstack([np.clip(c.c, 0, 1), al]), c.m]
def belts(z, sashy=True, r=.0085):
    global cloth; group("Belts"); cloth = bvh(); hoop("belt", cloth, z, .040 if sex == "girl" else .054, r, n=72); p, d, tx = at(z, 0, r + .0055, cloth); buckle(p, d, tx, .050, .050, ws, .0040); ring("gold", p + d * .002, tx, Z, .028, .028, .0022, ws, 5)
    hoop("sling", cloth, z - .052, .024, r, tilt=-.024, n=72); p, d, tx = at(z - .052 - .024 * math.sin(.5), .5, r + .0055, cloth); buckle(p, d, tx, .034, .034, wh, .0030)
    pouch(z - .062, 1.45, .076, .082, .043, wh, cloth, off=.010); pouch(z - .062, -1.9, .066, .072, .040, wh, cloth, off=.010); group("Outfit")
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "wear.py")).read())
def pre():
    bpy.data.objects.remove(s.face); s.face = None; of = s.outfit; m0 = of.data.materials[0]; m0.name = "old"; g = np.zeros(len(of.data.polygons), int); of.data.attributes["grp"].data.foreach_get("value", g)
    of.data.materials.clear()
    for n in s.gnames: m = m0.copy(); m.name = n + "_CLOTH"; of.data.materials.append(m)
    of.data.polygons.foreach_set("material_index", g)
    bm = bmesh.new(); bm.from_mesh(b); bmesh.ops.delete(bm, geom=[f_ for f_ in bm.faces if f_.material_index == s.skin], context='FACES'); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bm.to_mesh(b); bm.free()
    if not len(b.polygons): bpy.data.objects.remove(s.body)
    for o_ in bpy.data.objects:
        if o_.type == 'MESH' and "grp" in o_.data.attributes: o_.data.attributes.remove(o_.data.attributes["grp"])
s.pre_export = pre; s.noskin = True
if not s.V: s.V = [Vector((0, 0, -9)), Vector((0, .001, -9)), Vector((.001, 0, -9))]; s.F = [[0, 1, 2]]; s.UV = [[(0, 0), (1, 0), (0, 1)]]; s.FT = ["gold"]; s.WG = [{"J_Bip_C_Hips": 1.}] * 3; s.FG = ["Null"]
s.pics[b.materials[s.skin].name] = [np.ones((256, 256, 4)), None]
finish(lambda n: None, np.ones((64, 64, 3)))
