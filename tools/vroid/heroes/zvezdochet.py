# «Звездочёт» — мужчина (AvatarSample_C): длинные чёрно-синие волосы, тёмно-синий плащ с золотыми звёздами, пелерина с высоким воротом, пояс с книгой и свитками.
from parts import *
start(sys.argv[1], sys.argv[2], sys.argv[3], head=1.14, keep=("Body", "Bottoms"), eyes=1.08, smile=.25)
b = s.body.data; bot = next(i for i, m in enumerate(b.materials) if "Bottoms" in m.name); vb = {i for p in b.polygons if p.material_index == bot for i in p.vertices}; 
SKIN = rgb("f4d9c9"); J = s.J; NV, NVD, NVL = rgb("2b3358"), rgb("12142e"), rgb("6c7cae"); TE, TED, TEL = rgb("4aa3a8"), rgb("1c4a5c"), rgb("a6e2dc"); IV, IVD = rgb("ece4d4"), rgb("9a90a4"); GOLD = P.GOLD; ST = rgb("f6dc8e")
s.foot = 1.18; s.toe = .022; common(); tile("bracer", .24, .16, P.bracer); tile("boot", .36, .36, P.boot); tile("cuff", .42, .075, P.cuff); tile("sling", .95, .040, P.strap); AZ = J["R_UpperArm"].z; LZ = J["R_UpperLeg"].z; KZ = J["R_LowerLeg"].z; WAIST = J["C_Spine"].z + .035; NZ = J["C_Neck"].z
ln_ = {g.index for g in s.body.vertex_groups if '_L_' in g.name}
for i in vb:
    v = b.vertices[i]; c = v.co
    if c.z < KZ + .11:
        sg = -1 if sum(g.weight for g in v.groups if g.group in ln_) > .5 else 1; nm = "R" if sg > 0 else "L"; t = max(0, min(1, (c.z - .127) / (KZ - .127))); ax = J[nm + "_Foot"].lerp(J[nm + "_LowerLeg"], t); d = Vector((c.x - ax.x, c.y - ax.y, 0)); r = d.length; k = float(st(KZ + .11, KZ - .05, c.z)); rs = (ray(s.leg[sg], Vector((ax.x, ax.y, c.z)), d.normalized(), .075) or .055); rs = min(rs + .003, .056); nr = r + (min(r, rs) - r) * k; v.co.x = ax.x + d.x / r * nr; v.co.y = ax.y + d.y / r * nr
bm = bmesh.new(); bm.from_mesh(b); bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == bot and max(v.co.z for v in f.verts) < KZ - .10], context='FACES'); bm.to_mesh(b); bm.free()
bp = B(); skin_base(bp, "Body_00.png", col=SKIN); bp.cloth(bp.arm & (bp.t < .92), NVD, NV, NVL, .6)
def star(t, x, y, r, c=ST, k=1.0): d = np.maximum(np.abs(x), np.abs(y)) * .0 + (np.abs(x) ** .5 + np.abs(y) ** .5) ** 2; t.over(c, (1 - st(r - .8, r + .3, d)) * k)
def galaxy(t, seed, dens=1.0, top=.35):      # россыпь звёзд гуще к низу
    R = np.random.RandomState(seed); 
    for q in range(int(t.W * t.H / 420 * dens)):
        x0, y0 = R.rand() * t.W, t.H * (1 - R.rand() ** 1.5 * (1 - top * .3)); r = 1.3 + 5.5 * R.rand() ** 4
        if r > 2.6: star(t, t.u - x0, t.v - y0, r * 1.5)
        else: t.over(ST, (1 - st(.45, 1.0, np.hypot(t.u - x0, t.v - y0))) * (.5 + .5 * R.rand()))
def rope(t, e, y, wd): k = 1 - st(wd / 2, wd / 2 + .6, np.abs(e - y)); t.over(GOLD * (.72 + .34 * np.sin((t.u + t.v) * 1.7))[..., None], k); t.m[..., 1] = np.maximum(t.m[..., 1], k * .8); t.m[..., 0] = np.maximum(t.m[..., 0], k * .7)
# ── рубаха и жилет (оболочки по телу) ──
v = B(alpha=True); a = np.abs(v.ang); k = (v.z > WAIST - .19) & (v.z < NZ + .02) & ~v.hand & ~v.arm; v.show(k); v.cloth(k, NVD, NV, NVL, .7); fr = k & (v.y > 0) & (v.ax < .050 + .35 * np.clip(v.z - AZ + .10, 0, 1)); v.cloth(fr, IVD, IV, rgb("ffffff"), .7); v.trim(v.ax - .050 - .35 * np.clip(v.z - AZ + .10, 0, 1), .0055, k & (v.y > 0))
for zc in np.arange(WAIST - .17, NZ - .02, .030): v.dot(v.ax, v.z - zc, .0052, GOLD, fr) if False else v.over(GOLD, fr * (1 - st(.0042, .0052, np.hypot(v.x, v.z - zc)))); v.over(rgb("c9bfae"), fr * (1 - st(.0008, .0016, np.abs(v.z - zc - .015 + .15 * v.ax))) * .7)
shell("Vest", lambda c: abs(c.x) < .20 and WAIST - .22 < c.z < NZ + .05, lambda c: .0055, v, relax=30)
cloth = bvh(); wh = one("C_Hips"); ws = one("C_Spine"); wc = one("C_UpperChest"); wn = one("C_Neck")
# ── рукава: узкий к локтю, широкий раструб к кисти ──
def slv(w, h, p):
    t = rug(NV, NVD, NVL, ln=(9, 60))(w, h, p); e = t.H - t.v; t.over(TED, (e < 26) * .85); rope(t, e, 3, 4); rope(t, e, 27, 2.6); x = (t.u % 30) - 15; star(t, x, e - 15, 9); star(t, ((t.u + 15) % 30) - 15, e - 15, 3.5); return t.out()
tile("sleeve", .62, .50, slv)
for sg, nm in ((-1, "L"), (1, "R")):
    sh, el, wr = J[nm + "_UpperArm"], J[nm + "_LowerArm"], J[nm + "_Hand"]; ua, la = one(nm + "_UpperArm"), one(nm + "_LowerArm"); sec = 34; rows = []; L1 = (el - sh).length; L2 = (wr - el).length; tot = L1 + L2 * 1.02
    for i in range(24):
        t = i / 23; d_ = t * tot; c = sh.lerp(el, d_ / L1) if d_ < L1 else el.lerp(wr, (d_ - L1) / L2); c = c + Z * 0; q = max(0, (t - .52) / .48); row = []
        ax = ((el - sh) if d_ < L1 else (wr - el)).normalized(); u1 = Y; u2 = ax.cross(u1).normalized(); u2 = u2 if u2.z > 0 else -u2; r0 = .056 - .010 * float(st(0, .3, t)) + .006 * math.exp(-((t - .5) / .07) ** 2)
        for j in range(sec): th = 2 * math.pi * j / sec; r = r0 + .0022 * math.sin(5 * th + 9 * t) + q ** 1.4 * (.026 + .006 * math.sin(4 * th + 1)); dn = q ** 1.6 * .050 * max(0, -math.sin(th)); cap = max(.08, min(1, t / .13)) ** .5; r *= cap; row.append(c + u1 * (math.cos(th) * r) + u2 * (math.sin(th) * r) - Z * dn)
        rows.append(row)
    inner = [[c0 + (sum(rows[-1], Vector((0, 0, 0))) / sec - c0) * f + (rows[-3][0] - rows[-1][0]) * 0 - (wr - el).normalized() * d2 for c0 in rows[-1]] for f, d2 in ((.05, .0), (.12, .03), (.45, .09))]
    def wf(co, sh=sh, el=el, wr=wr, nm=nm): x = (co - sh).dot((wr - sh).normalized()) / (wr - sh).length; kk = (el - sh).length / (wr - sh).length; w = float(st(kk - .09, kk + .09, x)); return {f"J_Bip_{nm}_UpperArm": 1 - w, f"J_Bip_{nm}_LowerArm": w}
    grid(rows, "sleeve", wf, closed=True, uvs=lambda v_, u_: (u_, 1 - v_)); grid([rows[-1]] + inner, tile("lining", .4, .10, rug(TE, TED, TEL)), wf, closed=True, uvs=lambda v_, u_: (u_, v_))
bracers(k0=.60, k1=1.02, plate=None, straps=(.5,), flare=.002)
# ── длинные полы плаща: распашной спереди, до щиколоток ──
def coat(w, h, p):
    t = rug(NV, NVD, NVL, ln=(80, 12))(w, h, p); y = t.v; a = y / t.H; n = noise(h, w, 80, 50); t.c = mix(t.c, TED * 1.1, st(.45, 1, a) * .55 * (1 + .2 * n)); t.c = mix(t.c, rgb("7a5fb8"), st(.62, 1, a) * np.clip(.35 + .25 * n, 0, .6)); galaxy(t, 4, .8); e = np.minimum(np.minimum(t.u, t.W - t.u), t.H - y)
    t.over(NVD, (e < 20) * .75); rope(t, e, 3, 4.5); rope(t, e, 21, 2.8); s_ = np.where(t.H - y <= e + .5, t.u, y); x = (s_ % 26) - 13; star(t, x, e - 12, 8); star(t, ((s_ + 13) % 26) - 13, e - 12, 3); return t.out()
tile("coat", 1.15, .80, coat); TOPZ = WAIST - .004; BZ = .135; nR, nA = 26, 90; GAP = .42; Cx = {}
def coat_p(t, a, off=0.0):     # t: 0 пояс → 1 подол; a: угол от переда по кругу
    z = TOPZ + (BZ - TOPZ) * t; zb = max(z, LZ - .02); 
    if a not in Cx: Cx[a] = {}
    q0, d, tx = at(TOPZ, a, .010, cloth); r0 = (Vector((q0.x, q0.y - .012, 0))).length; q1, _, _ = at(LZ + .01, a, .012, cloth); r1 = Vector((q1.x, q1.y - .012, 0)).length; u = min(1, t / .13); r = r0 + (max(r0, r1) - r0 + .022) * float(st(0, 1, u)) + .125 * max(0, t - .12) ** 1.15; fold = (math.sin(a * 11) + .5 * math.sin(a * 17 + 1)) * .013 * float(st(.25, .9, t)); return Vector((d.x * (r + fold + off) * 1.0, .012 + d.y * (r + fold + off) * .92 - .035 * t * t, z))
rows, inn = [], []
angs = [GAP * .55 + (2 * math.pi - GAP * 1.1) * j / (nA - 1) for j in range(nA)]
for i in range(nR):
    t = i / (nR - 1); open_ = .30 * float(st(.05, 1, t)); an_ = [math.pi + (x - math.pi) * (1 - open_ / math.pi) for x in angs]; rows.append([coat_p(t, x) for x in an_]); inn.append([coat_p(t, x, -.0035) for x in an_])
def wcoat(co): t = min(1, max(0, (TOPZ - co.z) / (TOPZ - KZ))); w = float(st(.02, .62, t)) * .92; bb = min(1, max(0, .5 + co.x / .14)); low = float(st(KZ + .06, KZ - .16, co.z)) * .55; o = {"J_Bip_C_Hips": 1 - w}; o.update({f"J_Bip_{n_}_UpperLeg": w * q * (1 - low) for n_, q in (("R", bb), ("L", 1 - bb))}); o.update({f"J_Bip_{n_}_LowerLeg": w * q * low for n_, q in (("R", bb), ("L", 1 - bb))}); return o
grid(rows, "coat", wcoat, uvs=lambda v_, u_: (u_, 1 - v_)); grid(inn, tile("coatin", .9, .6, rug(TE * .8, TED, TEL, ln=(80, 12))), wcoat, flip=True)
# ── пояс, книга, свитки, фляга-звезда ──
hoop("belt", cloth, WAIST + .004, .062, .012, n=64); hoop("sling", cloth, WAIST - .034, .018, .019, tilt=.014, n=64)
for z_ in (WAIST + .038, WAIST - .030): hoop(tile("goldband", .62, .012, P.gold), cloth, z_, .007, .013, n=64)
p, d, tx = at(WAIST + .004, 0, .019, cloth); disc("gold", p, -tx, Z, [(.030, 0), (.030, .003), (.025, .006), (.019, .0045)], ws, 24); disc("gem", p + d * .004, -tx, Z, [(.0185, 0), (.016, .005), (.010, .009), (0, .0105)], ws, 16)
for q in range(8): a_ = math.pi * q / 4; u = tx * math.cos(a_) + Z * math.sin(a_); tube("gold", [p + u * .026 + d * .002, p + u * .034 + d * .003, p + u * (.054 if q % 2 == 0 else .042) + d * .001], [.0060, .0045, .0006], ws, n=6, up=d)
def book(w, h, p): t = T(w, h, p, rgb("5a2030")); t.leather(1.1, .5); e = np.minimum(np.minimum(t.u, t.W - t.u), np.minimum(t.v, t.H - t.v)); rope(t, e, 5, 2.6); star(t, t.u - t.W / 2, t.v - t.H / 2, 24); t.over(ST, 1 - st(.7, 1.4, np.abs(np.hypot(t.u - t.W / 2, t.v - t.H / 2) - 17))); return t.out()
q, d, tx = at(WAIST - .08, 1.75, .060, cloth); box(tile("book", .10, .13, book), q, tx, d, Z, .100, .034, .130, wh, .10, .004); box(tile("pages", .09, .12, rug(rgb("e8dcc0"), rgb("b09a78"), rgb("fff6e0"), ln=(2, 90))), q - d * .0 + tx * .006, tx, d, Z, .100, .024, .120, wh, .05, .002); tube("cord", [q + Z * .066 - tx * .02, q + Z * .10 - d * .02], .0042, wh); tube("cord", [q + Z * .066 + tx * .02, q + Z * .10 - d * .02], .0042, wh)
q, d, tx = at(WAIST - .055, -1.7, .050, cloth)
for k_, (dx, L, c) in enumerate(((-.020, .15, 0), (.012, .17, 1))): c0 = q + tx * dx + d * (.008 * k_); tube(tile("scroll", .10, .16, rug(rgb("ead9b0"), rgb("a88858"), rgb("fff2cf"), ln=(60, 3))), [c0 - Z * L / 2, c0 + Z * L / 2], .0135, wh, n=12, up=d); [tube("gold", [c0 + Z * (sg_ * L / 2 - .006), c0 + Z * (sg_ * L / 2 + .008)], .0155, wh, n=12, up=d) for sg_ in (-1, 1)]; tube(tile("rband", .10, .03, rug(TE, TED, TEL)), [c0 - Z * .012, c0 + Z * .012], .0150, wh, n=12, up=d)
# ── пелерина и высокий ворот ──
def cape_t(w, h, p):
    t = rug(NV, NVD, NVL, ln=(60, 9))(w, h, p); t.c = mix(t.c, TED, st(.4, 1, t.v / t.H) * .35); galaxy(t, 9, .7); e = t.H - t.v; t.over(TED, (e < 24) * .8); rope(t, e, 3, 5); rope(t, e, 25, 3); x = (t.u % 34) - 17; star(t, x, e - 14, 11); x2 = ((t.u + 17) % 34) - 17; t.over(ST, 1 - st(.6, 1.3, np.abs(np.hypot(x2, e - 14) - 5))); t.over(TED, 1 - st(3.6, 4.4, np.hypot(x2 - 1.8, e - 14))); return t.out()
tile("mantle", 1.30, .20, cape_t); rows, inn = [], []; nJ = 72
for i in range(15):
    t = i / 14; row, ri = [], []
    for j in range(nJ):
        a_ = 2 * math.pi * j / nJ; dx, dy = math.sin(a_), math.cos(a_); sx = .070 + (.250 - .070) * t ** .72; sy = .062 + (.150 - .062) * t ** .85; z = NZ + .018 - .030 * t - (.128 + .035 * max(0, dy) ** 6 * 1.6 + .02 * max(0, -dy) ** 4) * t ** 1.9; f = 1 + .025 * math.sin(a_ * 9) * t; P0 = Vector((dx * sx * f, -.012 + dy * sy * f, z)); row.append(P0); ri.append(P0 - Vector((dx, dy, -.3)) * .004)
    rows.append(row); inn.append(ri)
def wman(co): sh = float(st(.12, .20, abs(co.x))) * .40; n_ = "R" if co.x > 0 else "L"; ne = float(st(.085, .06, math.hypot(co.x, co.y + .012))) * .4; return {f"J_Bip_{n_}_UpperArm": sh, f"J_Bip_{n_}_Shoulder": sh * .5, "J_Bip_C_Neck": ne * (1 - 1.5 * sh), "J_Bip_C_UpperChest": (1 - ne) * (1 - 1.5 * sh)}
rows_m = rows; grid(rows, "mantle", wman, closed=True, uvs=lambda v_, u_: (u_, 1 - v_)); grid(inn, "lining", wman, closed=True, flip=True)
def coll(w, h, p): t = rug(NV, NVD, NVL)(w, h, p); e = np.minimum(t.v, np.minimum(t.u, t.W - t.u)); rope(t, e, 3, 5); x = (t.u % 24) - 12; star(t, x, t.v - t.H * .5, 8); return t.out()
rows, inn = [], []
for i in range(8):
    t = 1 - i / 7; row, ri = [], []
    for j in range(41): a_ = .50 + (2 * math.pi - 1.0) * j / 40; dx, dy = math.sin(a_), math.cos(a_); r = .066 + .020 * t ** 1.5; hgt = .078 * (.62 + .38 * float(st(.5, 1.5, min(a_, 2 * math.pi - a_)))); P0 = Vector((dx * r * 1.05, -.014 + dy * r, NZ + .010 + hgt * t)); row.append(P0); ri.append(P0 - Vector((dx, dy, 0)) * .004)
    rows.append(row); inn.append(ri)
wco = lambda co: {"J_Bip_C_UpperChest": .6, "J_Bip_C_Neck": .4}
grid(rows, tile("collar", .45, .085, coll), wco); grid(inn, "lining", wco, flip=True)
man = lambda a_, t_, o_=.006: rows_m[round(t_ * 14)][round(a_ / (2 * math.pi) * nJ) % nJ] + Vector((math.sin(a_), math.cos(a_), .5)) * o_
for sg in (-1, 1): p = man(sg * .62, .14); disc("gold", p, -X, (Z - Y * .6).normalized(), [(.016, 0), (.016, .004), (.011, .007), (0, .008)], wc, 18)
tube("gold", [man(-.62, .14, .009), man(-.35, .21, .009), man(0, .21, .010), man(.35, .21, .009), man(.62, .14, .009)], .0028, wc, n=6); p = man(0, .28, .010); disc("gem", p, -X, Z, [(.014, 0), (.012, .005), (.006, .008), (0, .0085)], wc, 14); ring("gold", p, X, Z, .030, .030, .0032, wc, 2)
# ── сапоги ──
boots(.80, fat=.007, straps=((.30, .018), (.62, .018)), cuff_h=.8)
# ── волосы: длинные, прямые, на пробор, хвост за спиной ──
R = np.random.RandomState(8); scalp(line=lambda a: float(np.interp(min(a, 360 - a), (0, 30, 60, 85, 100, 130), (38, 34, 20, -2, -30, -40))), off=.006); n = 0
def L_(*a, w, th=.32, var=None, wf=None, **k):
    global n; n += 1; kw = {q: k.pop(q) for q in ("tip", "root", "taper", "curve", "keel", "vr") if q in k}; return lock(drape(*a, **k), w, th, var=n if var is None else var, n=22, wfn=wf, **kw)
hb = skull(sph(180, 10), .006); pts = [hb, hb - Y * .030 - Z * .06, hb - Y * .050 - Z * .17, hb - Y * .062 - Z * .32, hb - Y * .066 - Z * .47, hb - Y * .060 - Z * .60]; cw = chain("HairBack", pts, "C_Head", .55, .10, .40, .03); pth = spline(pts, 30)
for ly, (rx, ry, L) in enumerate(((.095, .010, .86), (.085, .026, 1.0), (.055, .036, .92))):
    m = (9, 7, 5)[ly]
    for q in range(m):
        u = q / (m - 1) * 2 - 1; Lk = L * R.uniform(.84, 1.06); pp = []
        for i in range(14): t = i / 13 * min(Lk, 1); x = t * 29; j = min(int(x), 28); c = pth[j].lerp(pth[j + 1], x - j); sp = rx * (1 - .55 * t ** 1.3) * (1 + .15 * math.sin(math.pi * t)); pp.append(c + X * (u * sp + .006 * math.sin(6 * t + q)) - Y * (ry * math.sqrt(max(0, 1 - u * u * .8)) - .012 + .004 * math.sin(5 * t + q * 2)) + Y * (.050 * u * u * (1 - t) ** 2 + (.055 * (1 - t) ** 6)))
        lock(pp, .046, .32, up=lambda p_, u=u: (-Y + X * u * .7).normalized(), var=q + ly, n=24, m=7, wfn=lambda co, t, k_=Lk: cw(t * min(k_, 1)), taper=2.4, root=.6, vr=(.60, .002))
for el0, el1, L, w, o in ((84, -4, .11, .070, .020), (60, -18, .10, .064, .014)):
    for az in np.arange(96, 268, 19): L_(az + R.uniform(-4, 4), el0, az + R.uniform(-3, 3), el1, L * R.uniform(.75, 1.35), w=w, off0=.010, off1=o, out=.0, taper=1.6, vr=(.98, .002) if el0 > 70 else (.60, .002))
for sg in (-1, 1):      # лицо обрамляют длинные пряди
    for a0, a1, e1, L, w, o in ((12, 34, 14, .030, .042, .024), (18, 48, 6, .100, .046, .026), (26, 62, 0, .170, .048, .025), (36, 76, -4, .200, .050, .022), (50, 90, -8, .150, .056, .018)): L_(sg * a0, 80, sg * a1, e1, L * R.uniform(.92, 1.08), w=w, th=.36, off0=.016, off1=o, out=.02, bend=(-.02 * sg, -.03, 0), taper=1.9, sway=.3 if L > .1 else 0)
for a0, e0, a1, e1, L, w, o in ((4, 80, -14, 12, .045, .038, .028), (-2, 82, 3, 18, .030, .026, .030), (8, 78, 18, 16, .034, .034, .026)): L_(a0, e0, a1, e1, L, w=w, th=.36, off0=.018, off1=o, out=-.02, bend=(0, -.10, 0), taper=1.8)
for a0, e0, a1, e1, L, bz in ((170, 86, 178, 50, .03, .9), (-20, 86, -40, 46, .02, .8)): L_(a0, e0, a1, e1, L, w=.016, th=.5, off0=.020, off1=.036, out=.8, bend=(0, .1, bz), gravity=.1, taper=1.3)
HC = [rgb("12121e"), rgb("0c0c18"), rgb("272a40"), rgb("4c5474"), rgb("3c7484"), rgb("a8bce0")]
def face(n):
    if "EyeIris" in n: return eye(s.tex, rgb("0e2a3a"), rgb("2f9aa8"), rgb("b4fff0"))
    if "FaceBrow" in n: return tint(s.tex, "FaceBrow", rgb("12121c"))
    if "Face_00_SKIN" in n: return face_pic(s.tex, SKIN, HC[1], bk=.40)
c = P.load(P.find(s.tex, "Bottoms_01")); o, kk = P.relight(c, rgb("14162c"), rgb("2e3354"), rgb("6d78a8"), .03, .985); hh, ww = kk.shape; o = o * (1 + .05 * noise(hh, ww, 9, 9) + .03 * noise(hh, ww, .8, .8))[..., None]
s.extra = {b.materials[bot].name: [np.dstack([np.clip(o, 0, 1), c[..., 3]]), np.zeros((hh, ww, 3))]}
s.bare = .97; s.pics[b.materials[s.skin].name] = [np.dstack([bp.c, bp.a]), bp.m]; finish(face, hair_pic(HC, line=.6))
