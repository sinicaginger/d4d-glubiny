# «Следопыт» — парень (AvatarSample_C): рыжие лепные пряди на один бок, зелёный шарф и жилет, кожаные лямки с сумками, наручи.
from parts import *
start(sys.argv[1], sys.argv[2], sys.argv[3], head=1.17, keep=("Body", "Bottoms"), eyes=1.55, smile=.05)
SKIN = rgb("ffe0cd"); GR, GRD, GRL = rgb("5f7a45"), rgb("2c4030"), rgb("9bb06a"); SC, SCD, SCL = rgb("2f6a50"), rgb("153a34"), rgb("6fa680"); J = s.J; ARM = J["R_UpperArm"]
s.foot = 1.3; common(); tile("sling", .95, .040, P.strap); tile("bracer", .24, .16, P.bracer); tile("boot", .36, .36, P.boot); tile("cuff", .42, .075, P.cuff)
# ── штаны: свободные, заправлены в сапоги ──
b = s.body.data; bot = next(i for i, m in enumerate(b.materials) if "Bottoms" in m.name); vb = {v for p in b.polygons if p.material_index == bot for v in p.vertices}; KZ = J["R_LowerLeg"].z
ln_ = {g.index for g in s.body.vertex_groups if '_L_' in g.name}
for i in vb:
    v = b.vertices[i]; c = v.co
    if c.z < KZ + .11:
        sg = -1 if sum(g.weight for g in v.groups if g.group in ln_) > .5 else 1; nm = "R" if sg > 0 else "L"; t = max(0, min(1, (c.z - .127) / (KZ - .127))); ax = J[nm + "_Foot"].lerp(J[nm + "_LowerLeg"], t); d = Vector((c.x - ax.x, c.y - ax.y, 0)); r = d.length; k = float(st(KZ + .11, KZ - .05, c.z)); rs = (ray(s.leg[sg], Vector((ax.x, ax.y, c.z)), d.normalized(), .075) or .055); rs = min(rs + .003, .056); nr = r + (min(r, rs) - r) * k; v.co.x = ax.x + d.x / r * nr; v.co.y = ax.y + d.y / r * nr
bm = bmesh.new(); bm.from_mesh(b); bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == bot and max(v.co.z for v in f.verts) < KZ - .10], context='FACES'); bm.to_mesh(b); bm.free()
cloth = bvh(); skin_t = bvh(mats={s.skin})
# ── кожа и рубаха ──
bp = B(); skin_base(bp, "Body_00.png", col=SKIN)
sh = (bp.ax < .15) & (bp.z > 1.195 + .004 * np.sin(bp.ang * 9)) & (bp.z < 1.47); sh = sh & ~bp.hand; bp.cloth(sh, rgb("a9a6bd"), rgb("eceaf0"), rgb("ffffff"), 1.0); bp.stitch((bp.z - 1.203) * 1.0, bp.ang * .12, rgb("b7b2c6"), sh)
bp.over(rgb("d98f80"), np.exp(-((bp.x / .006) ** 2 + ((bp.z - 1.135) / .009) ** 2)) * (bp.y > 0) * .75)            # пупок
bp.over(SKIN * np.array([1, .80, .74]), np.exp(-(np.abs(bp.x) / .006) ** 2) * (bp.y > 0) * (bp.z > 1.10) * (bp.z < 1.2) * .5)
gl = bp.arm & (bp.t > .80) & (bp.ax < J["R_Hand"].x + .088); bp.leather(gl, rgb("6a3b24")); e = np.where(gl, bp.ax - (J["R_Hand"].x + .088), 1); bp.trim(e + .002, .004, gl); bp.stitch(e + .008, bp.aa * .03, rgb("e9cf9a"), gl)
bp.over(rgb("55613a"), (bp.z < .95) & (bp.ax < .2))
# ── жилет: стёганый, без рукавов ──
v = B(alpha=True); HEM = 1.232; neck = 1.462
k = (v.ax < .150) & (v.z > HEM) & (v.z < 1.50) & ~v.hand; v.show(k); q = v.ang * .115; 
v.cloth(k, GRD, GR, GRL, .8); rib = (v.x % .021) - .0105; v.c = v.c * (1 + .16 * np.cos(rib / .0105 * math.pi))[..., None]; v.over(v.c * .45, (1 - st(.0004, .0013, np.abs(np.abs(rib) - .0105))) * k); v.stitch(np.abs(rib) - .0085, v.z, GRL * 1.1, k)
v.over(rgb("3d2a20"), k * (v.z < HEM + .013)); v.leather(k * (v.z < HEM + .013), rgb("7a4a2c")); v.trim(v.z - HEM - .0145, .0032, k); v.stitch(v.z - HEM - .005, v.ang * .12, rgb("e9cf9a"), k); arm = .150 - v.ax; v.leather(k & (arm < .012), rgb("7a4a2c")); v.stitch(arm - .006, v.z + v.y, rgb("e9cf9a"), k); v.trim(arm - .013, .003, k)
shell("Vest", lambda c: abs(c.x) < .17 and 1.20 < c.z < 1.53, lambda c: .0065 + .004 * math.exp(-((c.z - HEM) / .02) ** 2), v)
# ── лямки через плечи и ремень на груди ──
def over_shoulder(x0, x1, w, tl, zf, zb, lift=.0125):
    pts = []; ce = 1.36
    for t in np.linspace(0, 1, 40):
        a = math.pi * (t * 1.0); x = x0 + (x1 - x0) * math.sin(a); f = math.cos(a); z = (zf if f > 0 else zb) + (ce - (zf if f > 0 else zb)) * (1 - abs(f)) ** .6; o = Vector((x, .0, min(z, ce))); d = Vector((0, f, max(0.0, 1 - abs(f) ** .8) * 1.3 + 1e-4)).normalized(); r = ray(cloth, o, d, .135) or .08; pts.append((o + d * (r + lift), d))
    A = np.array([tuple(p) for p, d in pts]); A[1:-1] = gaussian_filter1d(A, 2.0, axis=0, mode="nearest")[1:-1]; rows = []
    for off, h in ((-.5, 0), (-.5, .004), (0, .0052), (.5, .004), (.5, 0)): rows.append([Vector(p) + X * (off * w) + d * h for p, (_, d) in zip(A, pts)])
    grid(rows, tl, lambda co: soft(co, 8), flip=True); return [Vector(p) for p in A], [d for _, d in pts]
for sg in (-1, 1):
    A, D = over_shoulder(sg * .068, sg * .080, .030, tile("shoulder", .52, .040, P.belt), 1.245, 1.245)
    for i in (13, 16, 26): disc("gold", A[i] + D[i] * .0055, X, D[i].cross(X), [(.0085, 0), (.0085, .0015), (.006, .0035), (0, .0045)], lambda co: soft(co, 8))
hoop("sling", cloth, 1.288, .020, .0125, n=64, flip=True); p, d, tx = at(1.288, 0, .0185, cloth); wc = one("C_Chest"); box("gold", p, tx, d, Z, .030, .006, .017, wc, .35, n=6); box("gem", p + d * .003, tx, d, Z, .012, .005, .009, wc, .3, n=6)
for sg in (-1, 1): pouch(1.318, sg * .62, .064, .074, .034, wc, cloth, off=.010)
# ── пояса, сумки, нож ──
hoop("belt", cloth, 1.085, .056, .0075, n=64); p, d, tx = at(1.085, 0, .0125, cloth); wh = one("C_Hips"); buckle(p, d, tx, .066, .060, wh, .0044); ring("gold", p + d * .002, tx, Z, .038, .034, .0024, wh, 5)
hoop("strap", cloth, 1.030, .030, .0065, tilt=-.030, n=64); p, d, tx = at(1.030 - .030 * math.sin(.5), .5, .012, cloth); buckle(p, d, tx, .040, .040, wh, .0032)
pouch(1.040, 1.50, .088, .092, .048, wh, cloth, off=.006); pouch(1.045, 2.30, .064, .070, .040, wh, cloth, off=.006); pouch(1.040, -2.05, .074, .080, .044, wh, cloth, off=.006)
q, d, tx = at(1.02, -1.42, .022, cloth); wl = one("L_UpperLeg"); dn = (Z * -1 + d * .10 + Y * -.10).normalized()
tube(tile("sheath", .10, .22, P.boot), [q + dn * t for t in (0, .02, .10, .17, .20)], [.013, .0165, .0150, .0100, .004], wl, n=12, up=Y, flat=.55); tube("gold", [q + dn * t for t in (.0, .004, .016, .020)], [.0165, .0180, .0180, .0165], wl, n=12, up=Y, flat=.6); tube("gold", [q + dn * t for t in (.182, .186, .203, .208)], [.0085, .0095, .006, .001], wl, n=12, up=Y, flat=.6)
tube("cord", [q - dn * t for t in (0, .02, .06, .075)], [.009, .0095, .0085, .010], wl, n=10, up=Y, flat=.7); ball("gold", q - dn * .083, .011, wl); tube("gold", [q - tx * .026, q - tx * .012, q + tx * .012, q + tx * .026], [.0045, .0052, .0052, .0045], wl, n=8)
# ── повязки на плечах, наручи с сапоги ──
gtile = tile("band", .26, .05, rug(SC, SCD, SCL))
def bandage(w, h, p): t = rug(SC, SCD, SCL)(w, h, p); t.seam(t.e, 3); return t.out()
s.tiles["band"][2] = bandage
for sg, nm in ((-1, "L"), (1, "R")):
    a, e = J[nm + "_UpperArm"], J[nm + "_LowerArm"]; c0, c1 = a.lerp(e, .50), a.lerp(e, .68); lathe("band", s.leg[sg], c0, c1, [(0, -.003), (0, .004), (.15, .0065), (.5, .0052), (.85, .0068), (1, .0045), (1, -.003)], one(nm + "_UpperArm"), n=32, up=Z, far=.12, extra=lambda k, th: .0012 * math.sin(5 * th + 8 * k))
bracers(k0=.10, k1=.96, plate=None, straps=(.42, .74), flare=.014, fat=.001); boots(.80, fat=.007)
# ── шарф ──
def sc_t(w, h, p):
    t = rug(SC, SCD, SCL, ln=(7, 60))(w, h, p); k = np.abs(((t.u + np.abs((t.v % 5.2) - 2.6) * .9) % 4.4) - 2.2) / 2.2; t.mul(.90 + .18 * k); return t.out()
def tail_t(w, h, p):
    t = rug(SC, SCD, SCL)(w, h, p); y = t.v; e = np.minimum(t.u, t.W - t.u)
    for q, wd, c in ((t.H - 12, 5, rgb("e7dcb8")), (t.H - 22, 2.2, P.GOLD), (t.H - 46, 2.2, P.GOLD), (t.H - 54, 5, rgb("e7dcb8"))): t.over(c, 1 - st(wd / 2, wd / 2 + .8, np.abs(y - q)))
    x = (t.u % 18) - 9; t.over(P.GOLD, 1 - st(.7, 1.5, np.abs(np.abs(x) + np.abs(y - t.H + 34) - 7))); t.line(e, 2.2, 1.2, SCL, .9); return t.out()
scarf(tile("scarf", .72, .24, sc_t), z=1.462, sz=1.16, big=1.12, tails=((.03, .07, .42, "A", .085, .115, 0.), (-.03, -.05, .33, "B", .080, .105, 1.7)), tail_tile=tile("tail", .12, .42, tail_t))
# ── волосы ──
R = np.random.RandomState(5); scalp(line=lambda a: float(np.interp(min(a, 360 - a), (0, 30, 60, 78, 95, 120), (36, 33, 20, 0, -30, -40))), off=.006)
part = 28          # пробор у его левого виска; всё зачёсано вправо от зрителя-героя
n = 0
def L_(*a, w, th=.34, var=None, **k):
    global n; n += 1; kw = {q: k.pop(q) for q in ("tip", "root", "taper", "curve", "keel", "vr") if q in k}; lock(drape(*a, **k), w, th, var=n if var is None else var, n=20, **kw)
# затылок: три яруса коротких прядей вниз
for el0, el1, L, w, o in ((40, -34, .045, .060, .010), (62, -14, .050, .062, .017), (78, 10, .055, .064, .024)):
    for az in np.arange(74, 290, 21): L_(az + R.uniform(-6, 6), el0, az + R.uniform(-5, 5), el1, L * R.uniform(.8, 1.25), w=w, off0=.004, off1=o, out=.10 + R.uniform(0, .25), bend=(0, -.1, .15), taper=1.9, vr=(.60, .002))
# виски
for az, L in ((66, .055), (82, .050), (98, .045), (-66, .060), (-82, .055), (-98, .045)): L_(az * .8, 60, az, -4, L, w=.040, off0=.012, off1=.018, out=.05, taper=1.7)
# верх: от пробора через темя назад — объёмная волна
for i, (a0, a1, e1) in enumerate(((60, 120, 30), (75, 150, 34), (95, 185, 36), (120, 215, 34), (-60, -112, 30), (-85, -140, 33))): L_(a0, 74, a1, e1, .030, w=.074, th=.42, off0=.014, off1=.025, out=.2, taper=2.2)
# чёлка: большие пряди от пробора в сторону и вниз, закрывает правый глаз наполовину
for a0, e0, a1, e1, L, w, o in ((26, 70, 2, 14, .050, .056, .024), (25, 74, -13, 8, .070, .064, .029), (22, 78, -29, 4, .078, .066, .032), (16, 82, -47, 2, .085, .062, .032), (10, 84, -66, 2, .090, .056, .028), (28, 64, 15, 18, .034, .042, .020)):
    L_(a0, e0, a1, e1, L, w=w, th=.40, off0=.020, off1=o, out=-.02, bend=(.10, -.10, 0), taper=1.9)
for a0, e0, a1, e1, L, w, o in ((29, 68, 30, 16, .040, .046, .019), (31, 70, 43, 10, .050, .048, .021), (34, 74, 57, 2, .066, .052, .024), (36, 76, 74, -2, .072, .050, .025)): L_(a0, e0, a1, e1, L, w=w, th=.40, off0=.018, off1=o, out=.0, bend=(-.05, -.05, 0), taper=1.8)
# вихры
for a0, e0, a1, e1, L in ((180, 80, 200, 50, .03), (150, 70, 128, 34, .035), (-150, 66, -126, 26, .04), (100, 60, 104, 14, .045)): L_(a0, e0, a1, e1, L, w=.030, th=.5, off0=.026, off1=.036, out=.9, bend=(0, -.2, .8), gravity=.2, taper=1.3)
HC = [rgb("8a3f1c"), rgb("9c4418"), rgb("e98a34"), rgb("f8b45c"), rgb("d9682a"), rgb("fff0c4")]
def face(n):
    if "EyeIris" in n: return eye(s.tex, rgb("2a1a18"), rgb("7d5236"), rgb("d9a26a"))
    if "FaceBrow" in n: return tint(s.tex, "FaceBrow", rgb("7a3a1c"))
    if "Face_00_SKIN" in n: return face_pic(s.tex, SKIN, HC[1], bk=.40)
# штаны: перекраска
c = P.load(P.find(s.tex, "Bottoms_01")); o, kk = P.relight(c, rgb("3b472f"), rgb("5d6b3e"), rgb("a3ab68"), .03, .985); hh, ww = kk.shape; o = o * (1 + .05 * noise(hh, ww, 9, 9) + .03 * noise(hh, ww, 6, 1.2) + .02 * noise(hh, ww, .8, .8))[..., None]
s.extra = {b.materials[bot].name: [np.dstack([np.clip(o, 0, 1), c[..., 3]]), np.zeros((hh, ww, 3))]}
s.bare = .97; s.pics[b.materials[s.skin].name] = [np.dstack([bp.c, bp.a]), bp.m]; finish(face, hair_pic(HC))
