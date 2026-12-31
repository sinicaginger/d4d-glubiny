# «Звездочёт» — парень (AvatarSample_C): свои мягкие волосы основы и длинный хвост ниже пояса, синий плащ со звёздами, широкие рукава, пояс с книгой и свитками.
from parts import *
start(sys.argv[1], sys.argv[2], sys.argv[3], head=1.09, keep=("Body", "Bottoms", "Tops"), eyes=1.18, hair=True); soft_hair(.055, 7)
def grin(c): return Vector((c.x, c.y, c.z + .0030 * math.exp(-((abs(c.x) - .0215) / .008) ** 2 - ((c.z - 1.5445) / .010) ** 2))) if c.y > .04 else c      # уголки губ чуть вверх
for k_ in s.face.data.shape_keys.key_blocks:
    for q_ in k_.data: q_.co = grin(q_.co)
for v_ in s.face.data.vertices: v_.co = grin(v_.co)
SKIN = rgb("f8dccb"); J = s.J; NV, NVD, NVL = rgb("3a4f94"), rgb("1a2150"), rgb("86a2e0"); TE, TED, TEL = rgb("3f9aa6"), rgb("1b4a66"), rgb("a2e6e0"); IV, IVD = rgb("f0e8da"), rgb("a89cae"); GOLD = P.GOLD; ST = rgb("ffe59a"); LE, LED, LEL = rgb("6b3f2c"), rgb("331a18"), rgb("b07c50")
b = s.body.data; idx = lambda k: next(i for i, m in enumerate(b.materials) if k in m.name); bot, top = idx("Bottoms"), idx("Tops"); vb = {v for p in b.polygons if p.material_index == bot for v in p.vertices}; vt = {v for p in b.polygons if p.material_index == top for v in p.vertices}
s.foot = 1.08; s.toe = .018; common(); tile("boot", .36, .36, P.boot); tile("cuff", .42, .075, P.cuff); tile("sling", .95, .040, P.strap); AZ = J["R_UpperArm"].z; LZ = J["R_UpperLeg"].z; KZ = J["R_LowerLeg"].z; WAIST = 1.115; NZ = J["C_Neck"].z; UA, EL, WR = J["R_UpperArm"].x, J["R_LowerArm"].x, J["R_Hand"].x
sk = {q: bvh(q, {s.skin}) for q in (-1, 0, 1)}
ln_ = {g.index for g in s.body.vertex_groups if '_L_' in g.name}
for i in vb:
    v = b.vertices[i]; c = v.co
    if c.z < KZ + .11:
        sg = -1 if sum(g.weight for g in v.groups if g.group in ln_) > .5 else 1; nm = "R" if sg > 0 else "L"; t = max(0, min(1, (c.z - .127) / (KZ - .127))); ax = J[nm + "_Foot"].lerp(J[nm + "_LowerLeg"], t); d = Vector((c.x - ax.x, c.y - ax.y, 0)); r = d.length; k = float(st(KZ + .11, KZ - .05, c.z)); rs = (ray(s.leg[sg], Vector((ax.x, ax.y, c.z)), d.normalized(), .075) or .055); rs = min(rs + .003, .056); nr = r + (min(r, rs) - r) * k; v.co.x = ax.x + d.x / r * nr; v.co.y = ax.y + d.y / r * nr
# куртка основы: стянута поясом, рукав расходится к кисти
for i in vt:
    v = b.vertices[i]; c = v.co.copy(); ax_ = abs(c.x)
    if ax_ < .24 and c.z < AZ - .06: d = Vector((c.x, c.y - .008, 0)); r = d.length; k = math.exp(-((c.z - WAIST) / (.10 if c.z > WAIST else .3)) ** 2); rs = (ray(sk[0], Vector((0, .008, c.z)), d.normalized(), .3) or r) + .012; nr = r + (min(r, rs) - r) * k * .97; v.co.x = d.x / r * nr; v.co.y = .008 + d.y / r * nr
    elif ax_ > .16:
        sg = 1 if c.x > 0 else -1; nm = "R" if sg > 0 else "L"; t = max(0, (ax_ - EL) / (WR - EL)); q = J[nm + "_LowerArm"].lerp(J[nm + "_Hand"], min(t, 1)); dy, dz = c.y - q.y, c.z - q.z; r = math.hypot(dy, dz); f = 1 - .12 * float(st(.17, .27, ax_)) * (1 - float(st(EL, WR, ax_))); g = float(st(EL + .02, WR, ax_)); rn = (r * (1 - g) + max(r, .062) * g) * f * (1 + .30 * g); v.co.y = q.y + dy / max(r, 1e-6) * rn; v.co.z = q.z + dz / max(r, 1e-6) * rn - g * g * .030 * max(0, -dz / max(r, 1e-6)); v.co.x = c.x + sg * .012 * g
bm = bmesh.new(); bm.from_mesh(b); bmesh.ops.delete(bm, geom=[f for f in bm.faces if (f.material_index == bot and max(v.co.z for v in f.verts) < KZ - .10) or (f.material_index == top and max(v.co.z for v in f.verts) < WAIST - .035 and max(abs(v.co.x) for v in f.verts) < .3)], context='FACES'); bm.to_mesh(b); bm.free()
bp = B(); skin_base(bp, "Body_00.png", col=SKIN); k = bp.arm & (bp.t > .10) & (bp.ax < WR + .010); bp.cloth(k, IVD, IV, rgb("ffffff"), .5); bp.trim(np.where(k, bp.ax - WR - .006, 1), .004, k); bp.over(NVD, (bp.z < NZ - .03) & (bp.ax < UA + .1))
def star(t, x, y, r, c=ST, k=1.0): d = np.maximum(np.abs(x), np.abs(y)) * .0 + (np.abs(x) ** .5 + np.abs(y) ** .5) ** 2; t.over(c, (1 - st(r - .8, r + .3, d)) * k)
def galaxy(t, seed, dens=1.0, top=.35):      # россыпь звёзд гуще к низу
    R = np.random.RandomState(seed); 
    for q in range(int(t.W * t.H / 420 * dens)):
        x0, y0 = R.rand() * t.W, t.H * (1 - R.rand() ** 1.5 * (1 - top * .3)); r = 1.3 + 5.5 * R.rand() ** 4
        if r > 2.6: star(t, t.u - x0, t.v - y0, r * 1.5)
        else: t.over(ST, (1 - st(.45, 1.0, np.hypot(t.u - x0, t.v - y0))) * (.5 + .5 * R.rand()))
def rope(t, e, y, wd): k = 1 - st(wd / 2, wd / 2 + .6, np.abs(e - y)); t.over(GOLD * (.72 + .34 * np.sin((t.u + t.v) * 1.7))[..., None], k); t.m[..., 1] = np.maximum(t.m[..., 1], k * .8); t.m[..., 0] = np.maximum(t.m[..., 0], k * .7)
# ── роспись куртки: складки основы, звёздная ткань, бирюзовая кокетка, белая планка ──
f, al = folds(s.tex, "Tops_01"); n_ = f.shape[0]; c = B(n_, mats={top}); ax, zz = c.ax, c.z; yy, xx = np.mgrid[0:n_, 0:n_]; on = al > .5; body = (ax < .150) | ((ax < .26) & (zz < AZ - .13)); full = np.ones_like(on)
def sh(k, dk, md, lt, amt=1.0, wv=True):
    q = c.n(.05, .05, .07, 1) * .22 + f * amt; o = mix(mix(dk, md, st(-.9, .05, q)), lt, st(.10, 1.0, q) * .55); o = mix(o, dk * .85, np.exp(-((q + .42) / .06) ** 2) * .28); o = o * (1 + .03 * c.n(.004, .004, .02, 3))[..., None]
    if wv: o = o * (1 + .022 * np.sin(zz * 2300) * np.sin((c.x + c.y) * 2300))[..., None]
    c.over(o, k)
fb = body & (c.y > .0); sh(full, NVD, NV, NVL); sh(fb, NVD, NV, NVL, .40); sl = ~body; low = st(EL - .03, WR, ax) * sl; c.over(mix(c.c, TED * 1.25, .75), low * .55)
px = float(np.nanmedian(np.abs(np.gradient(np.where(on & body, zz, np.nan), axis=0)))); R = np.random.RandomState(5); ys, xs = np.where(on); 
for q in range(420):       # звёзды
    i = R.randint(len(ys)); y0, x0 = ys[i], xs[i]; r = (.0010 + .0062 * R.rand() ** 5) / px; w = int(r * 2.6) + 3; Y0, Y1, X0, X1 = max(y0 - w, 0), y0 + w, max(x0 - w, 0), x0 + w; a, d = np.abs(xx[Y0:Y1, X0:X1] - x0), np.abs(yy[Y0:Y1, X0:X1] - y0)
    kk = (1 - st(r * 2.2 - 1, r * 2.2 + .4, (a ** .5 + d ** .5) ** 2)) if r * px > .0022 else (1 - st(r - .6, r + .6, np.hypot(a, d))) * (.5 + .5 * R.rand()); c.c[Y0:Y1, X0:X1] = mix(c.c[Y0:Y1, X0:X1], ST, np.clip(kk, 0, 1))
yk = AZ - .080 - .55 * np.clip(.07 - ax, 0, .07) * (c.y > 0); yoke = (zz > yk) & (ax < UA + .055) & (zz < NZ + .5); ed = np.where(ax < UA + .01, zz - yk, np.minimum(UA + .055 - ax, 9)); ed = np.where(yoke | body, ed, 9); sh(yoke, TED * .9, TE * .80, TEL * .85, .22); c.over(c.c * .5, (body & ~yoke) * np.exp(-((zz - yk) / .010) ** 2) * .7); c.trim(ed, .0062, body | yoke); c.trim(ed - .034, .0036, yoke)
ub = (np.where(ax < .15, c.x, c.y + c.z) % .030) - .015; wb = ed - .018; kb = yoke & (ed < .034); rr = np.hypot(ub, wb); c.over(ST, kb * (1 - st(.0098, .0110, (np.abs(ub) ** .5 + np.abs(wb) ** .5) ** 2))); u2 = np.abs(ub) - .015; c.over(ST, kb * (1 - st(.0016, .0024, np.hypot(u2, wb))))
fr = body & (c.y > .02); pw = .034 + .10 * np.clip(zz - WAIST - .1, 0, .2) * 0; pl = fr & (np.abs(c.x) < pw) & ~yoke; sh(pl, IVD, IV, rgb("ffffff"), .7); c.trim(np.abs(c.x) - pw, .0060, fr & ~yoke)
for z_ in np.arange(WAIST + .045, AZ - .11, .034): c.over(c.c * .55, pl * (1 - st(.0060, .0085, np.hypot(c.x, zz - z_ + .001)))); c.over(GOLD, pl * (1 - st(.0052, .0060, np.hypot(c.x, zz - z_)))); c.over(rgb("fff6cf"), pl * (1 - st(.0012, .0024, np.hypot(c.x + .0014, zz - z_ - .0016)))); [c.over(TE, pl * (1 - st(.0008, .0016, np.abs(np.abs(c.x) * .8 + np.abs(zz - z_) - .0135))))]
nk = (yy < n_ * .21) & (np.abs(xx / n_ - .5) < .108); sh(nk, NVD, NV, NVL, .6); nz = zz[nk & on]; z1 = np.quantile(nz, .985); c.trim(zz - z1 + .002, .0060, nk); z0 = np.quantile(nz, .02); c.trim(zz - z0 - .004, .0050, nk); m_ = (c.ang * .07) % .026 - .013; w_ = zz - (z1 + z0) / 2 - .001; c.over(ST, nk * (1 - st(.0098, .0110, (np.abs(m_) ** .5 + np.abs(w_) ** .5) ** 2)))
xe = float(np.quantile(ax[on], .997)); e = xe - ax; cf = sl & (e < .052); sh(cf, TED, TE, TEL, .7); c.trim(e - .053, .0050, sl); c.trim(e - .004, .0070, sl); m_ = (c.aa * .07) % .032 - .016; w_ = e - .028; c.over(ST, cf * (1 - st(.0125, .0138, (np.abs(m_) ** .5 + np.abs(w_) ** .5) ** 2))); c.over(ST, cf * (1 - st(.0018, .0026, np.hypot(np.abs(m_) - .016, w_))))
s.extra = {b.materials[top].name: [np.dstack([np.clip(c.c, 0, 1), al]), c.m]}
f2, a2 = folds(s.tex, "Bottoms_01", 3); q_ = np.clip(f2 * .8, -1, 1); hh, ww = f2.shape; o = mix(mix(rgb("1c1f3c"), rgb("454c78"), st(-.9, .05, q_)), rgb("8b96c8"), st(.1, 1, q_) * .6); src = P.load(P.find(s.tex, "Bottoms_01")); L = P.lum(src); o = mix(o, rgb("14152a"), st(.012, .05, gaussian_filter(L, 4) - L)); o = o * (1 + .04 * noise(hh, ww, 9, 9) + .03 * noise(hh, ww, .8, .8))[..., None]; s.extra[b.materials[bot].name] = [np.dstack([np.clip(o, 0, 1), src[..., 3]]), np.zeros((hh, ww, 3))]
cloth = bvh(); wh = one("C_Hips"); ws = one("C_Spine"); wc = one("C_UpperChest"); wn = one("C_Neck")
# ── длинные полы плаща: распашной спереди, до щиколоток ──
def coat(w, h, p):
    t = rug(NV, NVD, NVL, ln=(80, 12))(w, h, p); y = t.v; a = y / t.H; n = noise(h, w, 80, 50); t.c = mix(t.c, TED * 1.1, st(.45, 1, a) * .55 * (1 + .2 * n)); t.c = mix(t.c, rgb("7a5fb8"), st(.62, 1, a) * np.clip(.35 + .25 * n, 0, .6)); galaxy(t, 4, .8); e = np.minimum(np.minimum(t.u, t.W - t.u), t.H - y)
    t.over(NVD, (e < 20) * .75); rope(t, e, 3, 4.5); rope(t, e, 21, 2.8); s_ = np.where(t.H - y <= e + .5, t.u, y); x = (s_ % 26) - 13; star(t, x, e - 12, 8); star(t, ((s_ + 13) % 26) - 13, e - 12, 3); return t.out()
tile("coat", 1.15, .80, coat); TOPZ = WAIST - .004; BZ = .20; nR, nA = 26, 90; GAP = .42; Cx = {}
def coat_p(t, a, off=0.0):     # t: 0 пояс → 1 подол; a: угол от переда по кругу
    z = TOPZ + (BZ - TOPZ) * t; zb = max(z, LZ - .02); 
    if a not in Cx: Cx[a] = {}
    q0, d, tx = at(TOPZ, a, .010, cloth); r0 = (Vector((q0.x, q0.y - .012, 0))).length; q1, _, _ = at(LZ + .01, a, .012, cloth); r1 = Vector((q1.x, q1.y - .012, 0)).length; u = min(1, t / .13); r = r0 + (max(r0, r1) - r0 + .022) * float(st(0, 1, u)) + .125 * max(0, t - .12) ** 1.15; fold = (math.sin(a * 11) + .5 * math.sin(a * 17 + 1)) * .013 * float(st(.25, .9, t)); return Vector((d.x * (r + fold + off) * 1.0, .012 + d.y * (r + fold + off) * .92 - .035 * t * t, z))
rows, inn = [], []
angs = [GAP * .55 + (2 * math.pi - GAP * 1.1) * j / (nA - 1) for j in range(nA)]
for i in range(nR):
    t = i / (nR - 1); open_ = .30 * float(st(.05, 1, t)); an_ = [math.pi + (x - math.pi) * (1 - open_ / math.pi) for x in angs]; rows.append([coat_p(t, x) for x in an_]); inn.append([coat_p(t, x, -.0035) for x in an_])
def wcoat(co): t = min(1, max(0, (TOPZ - co.z) / (TOPZ - KZ))); w = float(st(.02, .62, t)) * .92; bb = min(1, max(0, .5 + co.x / .14)); low = float(st(KZ + .06, KZ - .16, co.z)) * .80; o = {"J_Bip_C_Hips": 1 - w}; o.update({f"J_Bip_{n_}_UpperLeg": w * q * (1 - low) for n_, q in (("R", bb), ("L", 1 - bb))}); o.update({f"J_Bip_{n_}_LowerLeg": w * q * low for n_, q in (("R", bb), ("L", 1 - bb))}); return o
grid(rows, "coat", wcoat, uvs=lambda v_, u_: (u_, 1 - v_)); grid(inn, tile("coatin", .9, .6, rug(TE * .8, TED, TEL, ln=(80, 12))), wcoat, flip=True)
# ── пояс, книга, свитки, фляга-звезда ──
hoop("belt", cloth, WAIST + .004, .062, .012, n=64); hoop("sling", cloth, WAIST - .034, .018, .019, tilt=.014, n=64)
for z_ in (WAIST + .038, WAIST - .030): hoop(tile("goldband", .62, .012, P.gold), cloth, z_, .007, .013, n=64)
p, d, tx = at(WAIST + .004, 0, .019, cloth); disc("gold", p, -tx, Z, [(.030, 0), (.030, .003), (.025, .006), (.019, .0045)], ws, 24); disc("gem", p + d * .004, -tx, Z, [(.0185, 0), (.016, .005), (.010, .009), (0, .0105)], ws, 16)
for q in range(8): a_ = math.pi * q / 4; u = tx * math.cos(a_) + Z * math.sin(a_); tube("gold", [p + u * .026 + d * .002, p + u * .034 + d * .003, p + u * (.054 if q % 2 == 0 else .042) + d * .001], [.0060, .0045, .0006], ws, n=6, up=d)
def book(w, h, p): t = T(w, h, p, rgb("5a2030")); t.leather(1.1, .5); e = np.minimum(np.minimum(t.u, t.W - t.u), np.minimum(t.v, t.H - t.v)); rope(t, e, 5, 2.6); star(t, t.u - t.W / 2, t.v - t.H / 2, 24); t.over(ST, 1 - st(.7, 1.4, np.abs(np.hypot(t.u - t.W / 2, t.v - t.H / 2) - 17))); return t.out()
q, d, tx = at(WAIST - .085, 1.62, .046, cloth); box(tile("book", .10, .13, book), q, tx, d, Z, .100, .034, .130, wh, .10, .004); box(tile("pages", .09, .12, rug(rgb("e8dcc0"), rgb("b09a78"), rgb("fff6e0"), ln=(2, 90))), q - d * .0 + tx * .006, tx, d, Z, .100, .024, .120, wh, .05, .002); tube("cord", [q + Z * .066 - tx * .02, q + Z * .10 - d * .02], .0042, wh); tube("cord", [q + Z * .066 + tx * .02, q + Z * .10 - d * .02], .0042, wh)
q, d, tx = at(WAIST - .060, -1.62, .044, cloth)
for k_, (dx, L, c) in enumerate(((-.020, .15, 0), (.012, .17, 1))): c0 = q + tx * dx + d * (.008 * k_); tube(tile("scroll", .10, .16, rug(rgb("ead9b0"), rgb("a88858"), rgb("fff2cf"), ln=(60, 3))), [c0 - Z * L / 2, c0 + Z * L / 2], .0135, wh, n=12, up=d); [tube("gold", [c0 + Z * (sg_ * L / 2 - .006), c0 + Z * (sg_ * L / 2 + .008)], .0155, wh, n=12, up=d) for sg_ in (-1, 1)]; tube(tile("rband", .10, .03, rug(TE, TED, TEL)), [c0 - Z * .012, c0 + Z * .012], .0150, wh, n=12, up=d)
# ── застёжка-звезда у ворота ──
p, d, tx = at(AZ - .098, 0, .004, cloth); disc("gold", p, -tx, Z, [(.019, 0), (.019, .003), (.015, .0055), (.011, .004)], wc, 20); disc("gem", p + d * .003, -tx, Z, [(.0110, 0), (.009, .004), (.005, .0065), (0, .0075)], wc, 14)
for q in range(8): a_ = math.pi * q / 4; u = tx * math.cos(a_) + Z * math.sin(a_); tube("gold", [p + u * .017 + d * .002, p + u * .024 + d * .002, p + u * (.040 if q % 2 == 0 else .030) + d * .001], [.0045, .0034, .0005], wc, n=6, up=d)
boots(.78, fat=.004, straps=((.30, .018), (.64, .018)), cuff_h=.9)
# ── волосы: хвост из длинных прядей, у шеи перехвачен золотым кольцом ──
V_, F_, U_ = graft_back(sys.argv[1].replace("/sc/", "/sb/")); hb0 = J["C_Head"]; Zt = NZ + .050; Yt = -.118; cz = [0.0] * 0; za = np.array([v.z for v in V_]); ya = np.array([v.y for v in V_]); bins = np.linspace(za.min(), za.max(), 24); mid = np.array([np.median(ya[np.abs(za - q) < .04]) for q in bins]); top_ = za.max()
pts = [Vector((0, Yt, Zt)), Vector((0, Yt - .035, Zt - .12)), Vector((0, Yt - .050, Zt - .28)), Vector((0, Yt - .050, Zt - .44)), Vector((0, Yt - .035, Zt - .60)), Vector((0, Yt - .010, Zt - .72))]; cw = chain("HairTail", pts, "C_Head", .55, .10, .40, .03); pz = [p.z for p in pts][::-1]; py = [p.y for p in pts][::-1]; zlo = Zt - .72
s.HV, s.HF, s.HU, s.HW = [], [], [], []
for v in V_:
    q = v * 1.17; z = hb0.z + .010 + q.z; zl0 = hb0.z + .010 + za.min() * 1.17; z = z if z > Zt else Zt - (Zt - z) / (Zt - zl0) * (Zt - zlo); k = float(st(Zt + .015, Zt + .125, z)); dn = max(0, (Zt - z) / (Zt - zlo)); m = float(np.interp(v.z, bins, mid)); fx = k + (1 - k) * (.17 + .30 * math.sin(math.pi * min(1, dn * 1.15 + .02)) ** .8 * (1 if dn > 0 else 0)); yy_ = (hb0.y + q.y * 1.04 - .004); yp = float(np.interp(z, pz, py)) + (v.y - m) * (.30 + .25 * min(1, dn * 4)); P0 = Vector((q.x * fx, yy_ * k + yp * (1 - k), z)); d_ = P0 - s.hc; rh = d_.length; d_.normalize(); hi = float(st(hb0.z + .010 + (za.max() - .155) * 1.17, hb0.z + .010 + (za.max() - .012) * 1.17, z)); P1 = s.hc + d_ * (skull_r(d_) + .023 * (1 - hi) + .002 + .12 * min(max(rh - skull_r(d_) - .01, 0), .05)); s.HV.append(P0.lerp(P1, k)); s.HW.append(cw(min(dn, .999)) if dn > .02 else {"J_Bip_C_Head": 1.0})
s.HF, s.HU = F_, U_; whd = one("C_Head"); tube(tile("goldring", .16, .03, P.gold), [Vector((0, Yt + .002, Zt + .016)), Vector((0, Yt, Zt + .013)), Vector((0, Yt - .001, Zt - .010)), Vector((0, Yt - .002, Zt - .013))], [.020, .0265, .0265, .020], whd, n=20, up=Y)
HC = [rgb("20243c"), rgb("171a30"), rgb("3a4468"), rgb("6a7cae"), rgb("4fa6b4"), rgb("cfe0ff")]; hp = hair_pic(HC, line=.45, ring_=(.60, .040)); hp2 = hair_pic([HC[2]] + HC[1:5] + [HC[3]], line=.45)
def face(n):
    if "EyeIris" in n: return eye(s.tex, rgb("0e2a3a"), rgb("2f9aa8"), rgb("b4fff0"))
    if "FaceBrow" in n: return tint(s.tex, "FaceBrow", rgb("2a3050"))
    if "Face_00_SKIN" in n: return face_pic(s.tex, SKIN, HC[1], bk=.30, blush=rgb("f59a8a"))
s.bare = .97; s.soft = {"coat": .8}; s.pics[b.materials[s.skin].name] = [np.dstack([bp.c, bp.a]), bp.m]; finish(face, hp2, back=lambda n: np.dstack([hp, np.ones(hp.shape[:2])]))
