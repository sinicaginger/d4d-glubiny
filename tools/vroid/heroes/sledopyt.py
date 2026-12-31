# «Следопыт» — парень (AvatarSample_C): свои мягкие волосы основы, зелёная куртка-плащ с кожаными плечами, шарф, ремни, сумки, наручи, сапоги.
from parts import *
start(sys.argv[1], sys.argv[2], sys.argv[3], head=1.09, keep=("Body", "Bottoms", "Tops"), eyes=1.20, hair=True); soft_hair(.055)
mi = [i for i, m in enumerate(s.face.data.materials) if "FaceMouth" in m.name]; mv = np.array([tuple(s.face.data.vertices[v].co) for p in s.face.data.polygons if p.material_index in mi for v in p.vertices]); print("MOUTH", mv.min(0), mv.max(0), np.median(mv, 0))
fs_ = [v for v in s.face.data.vertices if v.co.y > .08 and abs(v.co.x) < .03]; MZ = float(os.environ.get("MZ", "1.5445")); mx = .0215
def grin(c): return Vector((c.x, c.y, c.z + .0030 * math.exp(-((abs(c.x) - mx) / .008) ** 2 - ((c.z - MZ) / .010) ** 2))) if c.y > .04 else c      # уголки губ чуть вверх
for k_ in s.face.data.shape_keys.key_blocks:
    for q_ in k_.data: q_.co = grin(q_.co)
for v_ in s.face.data.vertices: v_.co = grin(v_.co)
SKIN = rgb("fddcc6"); GR, GRD, GRL = rgb("4a5a38"), rgb("1f2c26"), rgb("8a9a5c"); SC, SCD, SCL = rgb("b8452f"), rgb("5e1a22"), rgb("e58a58"); LE, LED, LEL = rgb("7d4a2c"), rgb("3a1d16"), rgb("c08a55"); GOLD = P.GOLD; J = s.J
s.foot = 1.10; s.toe = .022; common(); tile("sling", .95, .040, P.strap); tile("bracer", .24, .16, P.bracer); tile("boot", .36, .36, P.boot); tile("cuff", .42, .075, P.cuff)
b = s.body.data; idx = lambda k: next(i for i, m in enumerate(b.materials) if k in m.name); bot, top = idx("Bottoms"), idx("Tops"); KZ, WA, NZ, AZ = J["R_LowerLeg"].z, 1.105, J["C_Neck"].z, J["R_UpperArm"].z
vb = {v for p in b.polygons if p.material_index == bot for v in p.vertices}; vt = {v for p in b.polygons if p.material_index == top for v in p.vertices}; ln_ = {g.index for g in s.body.vertex_groups if '_L_' in g.name}
sk = {q: bvh(q, {s.skin}) for q in (-1, 0, 1)}
# штаны заправлены в сапоги
for i in vb:
    v = b.vertices[i]; c = v.co
    if c.z < KZ + .11:
        sg = -1 if sum(g.weight for g in v.groups if g.group in ln_) > .5 else 1; nm = "R" if sg > 0 else "L"; t = max(0, min(1, (c.z - .127) / (KZ - .127))); ax = J[nm + "_Foot"].lerp(J[nm + "_LowerLeg"], t); d = Vector((c.x - ax.x, c.y - ax.y, 0)); r = d.length; k = float(st(KZ + .10, KZ - .06, c.z)); rs = min((ray(sk[sg], Vector((ax.x, ax.y, c.z)), d.normalized(), .075) or .055) + .003, .056); nr = r + (min(r, rs) - r) * k; v.co.x = ax.x + d.x / r * nr; v.co.y = ax.y + d.y / r * nr
# куртка: талия стянута ремнём, полы расходятся; рукав уходит под наручи
EL, WR = J["R_LowerArm"].x, J["R_Hand"].x
for i in vt:
    v = b.vertices[i]; c = v.co.copy(); ax_ = abs(c.x)
    if ax_ < .24 and c.z < AZ - .06:
        d = Vector((c.x, c.y - .008, 0)); r = d.length; k = math.exp(-((c.z - WA) / (.095 if c.z > WA else .05)) ** 2); rs = (ray(sk[0], Vector((0, .008, c.z)), d.normalized(), .3) or r) + .012; nr = r + (min(r, rs) - r) * k * .97 + .042 * float(st(WA - .03, WA - .19, c.z)) * (1 if r > .06 else 0); v.co.x = d.x / r * nr; v.co.y = .008 + d.y / r * nr
        if c.z < WA: v.co.z = c.z - .055 * float(st(WA, WA - .16, c.z))
    elif ax_ > .16:
        sg = 1 if c.x > 0 else -1; nm = "R" if sg > 0 else "L"; t = max(0, (ax_ - EL) / (WR - EL)); q = J[nm + "_LowerArm"].lerp(J[nm + "_Hand"], min(t, 1)); d = Vector((0, c.y - q.y, c.z - q.z)); r = d.length; k = float(st(EL + .06, EL + .13, ax_)); rs = .037 - .008 * min(1, t); f = (r + (min(r, rs) - r) * k) / max(r, 1e-6) * (1 - .14 * float(st(.17, .26, ax_)) * (1 - k)); v.co.y = q.y + d.y * f; v.co.z = q.z + d.z * f
        if ax_ > WR - .02: v.co.x = sg * (WR - .02 + (ax_ - WR + .02) * .1)
bm = bmesh.new(); bm.from_mesh(b); bmesh.ops.delete(bm, geom=[f for f in bm.faces if (f.material_index == bot and max(v.co.z for v in f.verts) < KZ - .10) or (f.material_index == top and min(v.co.z for v in f.verts) > NZ - .012 and max(abs(v.co.x) for v in f.verts) < .12)], context='FACES'); bm.to_mesh(b); bm.free()
cloth = bvh(); wh, wc, ws = one("C_Hips"), one("C_Chest"), one("C_Spine")
# ── кожа рук ──
bp = B(); skin_base(bp, "Body_00.png", col=SKIN); gl = bp.arm & (bp.t > .80) & (bp.ax < WR + .088); bp.leather(gl, rgb("5d3422")); e = np.where(gl, bp.ax - (WR + .088), 1); bp.trim(e + .002, .004, gl); bp.stitch(e + .008, bp.aa * .03, rgb("e9cf9a"), gl); bp.over(GRD, (bp.z < NZ - .03) & (bp.ax < WR - .10))
# ── роспись куртки: складки основы + свои материалы ──
f, al = folds(s.tex, "Tops_01"); size = f.shape[0]; c = B(size, mats={top}); ax = c.ax; body = (ax < .150) | ((ax < .26) & (c.z < AZ - .13)); on = np.ones_like(ax, bool)
def shade_(k, dk, md, lt, amt=1.0, wv=True):
    n = c.n(.05, .05, .07, 1) * .22 + f * amt; o = mix(mix(dk, md, st(-.85, .05, n)), lt, st(.10, 1.0, n) * .62); o = mix(o, dk * .8, np.exp(-((n + .42) / .06) ** 2) * .30); g = c.n(.004, .004, .02, 3); o = o * (1 + .03 * g)[..., None]
    if wv: o = o * (1 + .028 * np.sin(c.z * 2300) * np.sin((c.x + c.y) * 2300))[..., None]
    c.over(o, k)
hem = WA - .0; zz = c.z; HZ = float(np.quantile(zz[(al > .5) & body & (zz > .8)], .004)); shade_(on, GRD, GR, GRL)
# светлее к плечам, темнее к подолу
c.c = c.c * (1 + .16 * st(1.15, 1.42, zz) - .16 * st(1.02, .90, zz) * body)[..., None]
yk = AZ - .070 - .10 * np.clip(.10 - ax, 0, .1) * (c.y > 0) + .02 * np.cos(ax * 40); yoke = (zz > yk) & (ax < J["R_UpperArm"].x + .10); lea = lambda k, q=1.: (shade_(k, LED * q, LE * q, LEL * q, .8, False), c.gloss(k, .22), c.over(LEL * 1.1, k * np.clip(c.n(.012, .012, .012, 2) - 1.1, 0, 1) * .35))
sl = ax > J["R_UpperArm"].x + .10; edge = np.where(ax < J["R_UpperArm"].x + .02, zz - yk, np.minimum(J["R_UpperArm"].x + .10 - ax, 9)); lea(yoke); c.trim(edge, .0055, body | yoke); c.stitch(edge - .010, c.x + c.y, rgb("efd3a0"), yoke); ub = (np.where(ax < .15, c.x, c.y + c.z) % .030) - .015; wb = edge - .024; db = np.abs(ub) * .8 + np.abs(wb); kb = yoke & (edge < .045); c.over(LED, kb * (1 - st(.0006, .0014, np.abs(edge - .037))) * .9); [c.over(rgb('e0b064'), kb * m__) for m__ in ((1 - st(.0005, .0012, np.abs(db - .0085))), (1 - st(.0026, .0034, db)), (1 - st(.0012, .0019, np.hypot(np.abs(ub) - .015, wb))))]
c.over(c.c * .55, (~yoke & (edge < 0) & body) * np.exp(-((edge) / .010) ** 2) * .7)          # тень под кожей
fr = body & (c.y > .02)
pl = fr & (np.abs(c.x) < .026) & ~yoke; lea(pl); c.trim(np.abs(c.x) - .027, .0042, fr & ~yoke); c.stitch(np.abs(c.x) - .020, zz, rgb("efd3a0"), pl)
for z_ in np.arange(WA + .055, AZ - .085, .052):        # застёжки: ремешок и золотая пуговица
    d = np.abs(zz - z_); k = fr & (np.abs(c.x) < .052); c.over(c.c * .45, k * (1 - st(.007, .013, d + .001))); c.over(LEL * .92, k * (1 - st(.0055, .0062, d))); c.over(LEL * 1.25, k * np.exp(-((zz - z_ - .003) / .0014) ** 2) * .7)
    for q in (-.040, .040): c.dot(q, z_, .0062)
for q in (.074,):       # вертикальные швы-вытачки
    c.seam(np.abs(c.x) - q - .012 * np.cos((zz - 1.2) * 9), body & ~yoke); c.stitch(np.abs(c.x) - q - .012 * np.cos((zz - 1.2) * 9) - .004, zz, rgb("a9bd80"), body & ~yoke)
yy_ = np.arange(size)[:, None].repeat(size, 1); bd_ = np.where((al[int(size * .5):, int(size * .3):int(size * .7)] > .5).any(1))[0][-1] + size * .5; d_ = -np.gradient(zz, axis=0)[int(bd_ - size * .03):int(bd_ - size * .005), int(size * .42):int(size * .58)]; h_ = np.where(yy_ > size * .3, (bd_ - yy_) * float(np.median(d_)), 9); bw = body & (h_ < .062); shade_(bw & (h_ < .055), LED, LE, LEL, .7, False); c.trim(h_ - .056, .005, body); c.trim(h_ - .004, .006, body); u = c.ang * .13; m_ = (u % .036) - .018; w_ = h_ - .030; di = np.abs(m_) * .9 + np.abs(w_); c.over(rgb("f0cf82"), body * (1 - st(.0008, .0016, np.abs(di - .0125)))); c.over(rgb("f0cf82"), body * (1 - st(.0045, .0053, di))); c.over(rgb("f0cf82"), body * (h_ < .05) * (1 - st(.0016, .0024, np.hypot(np.abs(m_) - .018, w_))))
aa = c.ang; c.seam(ax - (J["R_UpperArm"].x + .10), sl)
for t_ in (.17, .205): c.trim(ax - (J["R_UpperArm"].x + t_ * .9), .004, sl)
bnd = sl & (ax > J["R_UpperArm"].x + .153) & (ax < J["R_UpperArm"].x + .1845); lea(bnd)
col = (zz > NZ - .01) & (ax < .11); lea(col); s.extra = {b.materials[top].name: [np.dstack([np.clip(c.c, 0, 1), al]), c.m]}
# ── штаны ──
f2, a2 = folds(s.tex, "Bottoms_01", 3); q_ = np.clip(f2 * .8, -1, 1); hh, ww = f2.shape; o = mix(mix(rgb("2f241f"), rgb("6b5546"), st(-.9, .05, q_)), rgb("a88f74"), st(.1, 1, q_) * .6); src = P.load(P.find(s.tex, "Bottoms_01")); L = P.lum(src); from_ = gaussian_filter(L, 4); o = mix(o, rgb("241814"), st(.012, .05, from_ - L)); o = o * (1 + .04 * noise(hh, ww, 9, 9) + .035 * noise(hh, ww, .8, .8))[..., None]; s.extra[b.materials[bot].name] = [np.dstack([np.clip(o, 0, 1), src[..., 3]]), np.zeros((hh, ww, 3))]
# ── ремни и сумки ──
hoop("belt", cloth, WA, .054, .0085, n=72); p, d, tx = at(WA, 0, .0140, cloth); buckle(p, d, tx, .064, .060, ws, .0044); ring("gold", p + d * .002, tx, Z, .036, .034, .0024, ws, 5)
cloth2 = bvh(); hoop("sling", cloth, WA - .062, .026, .0085, tilt=-.024, n=72); p, d, tx = at(WA - .062 - .024 * math.sin(.5), .5, .014, cloth); buckle(p, d, tx, .036, .036, wh, .0030)
pouch(WA - .070, 1.35, .086, .090, .046, wh, cloth, off=.010); pouch(WA - .066, 2.15, .062, .068, .038, wh, cloth, off=.010); pouch(WA - .070, -2.0, .074, .080, .044, wh, cloth, off=.010)
# портупея: ремень через правое плечо
def sash(tl, w, lift, a0, a1, n=52):
    A = []; D = []; nrm = Vector((.80, .0, .60)).normalized(); c0 = Vector((0, .004, 1.322)); e1 = Y; e2 = nrm.cross(e1).normalized(); 
    for t in np.linspace(a0, a1, n): dd = (e1 * math.cos(t) + e2 * math.sin(t)).normalized(); r = ray(cloth, c0, dd, .34) or .16; A.append(tuple(c0 + dd * r)); D.append(dd)
    A = np.array(A); A = np.vstack([A[-7:-1], A, A[1:7]]); A = gaussian_filter1d(A, 2.2, axis=0)[6:-6]; rows = []
    for off, h in ((-.5, 0), (-.5, .004), (0, .0052), (.5, .004), (.5, 0)): rows.append([Vector(p) + nrm * (off * w) + d * (h + lift) for p, d in zip(A, D)])
    grid(rows, tl, lambda co: soft(co, 8), flip=True); return [Vector(p) for p in A], D
A, D = sash(tile("sash", .95, .046, P.belt), .040, .008, -math.pi, math.pi); i = min(range(len(A)), key=lambda q: (A[q] - Vector((.03, .13, 1.28))).length); wq = one("C_Chest"); t_ = (A[i + 1] - A[i - 1]).normalized(); buckle(A[i] + D[i] * .012, D[i], t_, .046, .050, wq, .0036, up=D[i].cross(t_).normalized())
# ── наручи и сапоги ──
keep_ = s.leg; s.leg = {q: bvh(q) for q in (-1, 1)}; bracers(k0=.26, k1=.98, plate=tile("plate", .05, .10, P.plate), straps=(.32, .72), flare=.005, fat=.0); s.leg = keep_; boots(.76, fat=.003, straps=((.30, .018), (.66, .018)), cuff_h=.95)
# ── шарф ──
def sc_t(w, h, p):
    t = rug(SC, SCD, SCL, ln=(7, 60))(w, h, p); k = np.abs(((t.u + np.abs((t.v % 5.2) - 2.6) * .9) % 4.4) - 2.2) / 2.2; t.mul(.90 + .18 * k); return t.out()
def tail_t(w, h, p):
    t = rug(SC, SCD, SCL, ln=(170, 7), folds=.5)(w, h, p); y = t.v; e = np.minimum(t.u, t.W - t.u)
    for q, wd, c_ in ((t.H - 12, 5, rgb("f0dcb0")), (t.H - 22, 2.2, GOLD), (t.H - 46, 2.2, GOLD), (t.H - 54, 5, rgb("f0dcb0"))): t.over(c_, 1 - st(wd / 2, wd / 2 + .8, np.abs(y - q)))
    x = (t.u % 18) - 9; t.over(GOLD, 1 - st(.7, 1.5, np.abs(np.abs(x) + np.abs(y - t.H + 34) - 7))); t.line(e, 2.2, 1.2, SCL, .9); return t.out()
scarf(tile("scarf", .72, .24, sc_t), z=NZ + .006, sz=1.13, big=1.0, tails=((.03, .07, .50, "A", .080, .110, 0.), (-.03, -.05, .40, "B", .076, .100, 1.7)), tail_tile=tile("tail", .12, .50, tail_t))
HC = [rgb("74331c"), rgb("7c3218"), rgb("c4662a"), rgb("e8984c"), rgb("eda45a"), rgb("ffeec6")]
hp = hair_pic(HC, line=.42, ring_=(.60, .040))
def face(n):
    if "EyeIris" in n: return eye(s.tex, rgb("17301f"), rgb("3f8a4c"), rgb("c9ee8a"))
    if "FaceBrow" in n: return tint(s.tex, "FaceBrow", rgb("8a4222"))
    if "FaceEyelash" in n or "FaceEyeline" in n: k_ = "FaceEyelash" if "FaceEyelash" in n else "FaceEyeline"; c_ = P.load(P.find(s.tex, k_)); return np.dstack([c_[..., :3] * rgb("7a4a3a") * 1.2, c_[..., 3]])
    if "Face_00_SKIN" in n: return face_pic(s.tex, SKIN, HC[1], bk=.34, blush=rgb("f58a70"))
s.bare = .97; s.soft = {"tail": .2}; s.pics[b.materials[s.skin].name] = [np.dstack([bp.c, bp.a]), bp.m]; finish(face, None, back=lambda n: np.dstack([hp, np.ones(hp.shape[:2])]))
