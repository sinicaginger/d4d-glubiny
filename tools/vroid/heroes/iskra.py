# «Искра» — девушка (AvatarSample_B): смуглая, свои длинные белые волосы основы с огненными кончиками и двумя хвостами, янтарная куртка, красная юбка в складку, высокие сапоги.
from parts import *
start(sys.argv[1], sys.argv[2], sys.argv[3], head=1.09, keep=("Body", "Bottoms", "Tops"), eyes=1.12, smile=.35, hair=True); drop(s.hair, ("HAIR_03", "HAIR_04"))
SKIN = rgb("eebb96"); J = s.J; AM, AMD, AML = rgb("cf7f2c"), rgb("6e2f1c"), rgb("f6c46a"); RE, RED, REL = rgb("b52f33"), rgb("551226"), rgb("ee7a5e"); WH, WHD = rgb("f6ecdd"), rgb("b29a98"); MA, MAD, MAL = rgb("6a2230"), rgb("2e0f1e"), rgb("a84a4a"); GOLD = P.GOLD; GL = rgb("f6d284")
b = s.body.data; idx = lambda k: next(i for i, m in enumerate(b.materials) if k in m.name); bot, top = idx("Bottoms"), idx("Tops"); AZ, NZ, LZ, KZ = J["R_UpperArm"].z, J["C_Neck"].z, J["R_UpperLeg"].z, J["R_LowerLeg"].z; UA, WR = J["R_UpperArm"].x, J["R_Hand"].x; WA = .992
s.foot = 1.02; s.toe = .006; common(); tile("sling", .95, .040, P.strap)
cloth = bvh(0, {s.skin, bot}); wh, ws, wc, wn = one("C_Hips"), one("C_Spine"), one("C_UpperChest"), one("C_Neck")
# ── кожа и топ: бордовый, до пояса, с золотым солнцем ──
bp = B(); skin_base(bp, "Body_00.png", col=np.minimum(SKIN * np.array([1.05, 1.09, 1.11]), 1)); cl = np.exp(-((bp.z - AZ - .018 + .10 * (bp.ax - .06)) / .0035) ** 2) * (bp.y > 0) * (bp.ax > .012) * (bp.ax < .085); bp.over(SKIN * np.array([.90, .70, .62]), cl * .6)
tz = AZ - .018 - .020 * np.exp(-(bp.x / .040) ** 2) * (bp.y > 0) + .45 * np.clip(bp.ax - .062, 0, .03); k = (bp.z < tz) & (bp.z > LZ - .06) & (bp.ax < .16) & ~bp.arm & ~bp.hand; bp.cloth(k, MAD, MA, MAL, .8); bp.trim(bp.z - tz + .0035, .0050, k); bp.stitch(bp.z - tz + .0100, bp.x, rgb("e9b878"), k)
fr = k & (bp.y > 0); SZ = AZ - .105; r = np.hypot(bp.x, bp.z - SZ); th = np.arctan2(bp.x, bp.z - SZ); ry = np.abs(((th / (2 * np.pi) * 12) % 1) - .5) * 2; bp.over(GL, fr * (1 - st(.0105, .0115, r))); bp.over(MA, fr * (1 - st(.0062, .0070, r))); bp.over(GL, fr * (1 - st(.0032, .0040, r))); odd = (np.floor(th / (2 * np.pi) * 12) % 2); bp.over(GL, fr * (r > .0135) * (r < .024 + .009 * odd) * (1 - st(.0, .20, .50 * (r - .0135) / .020 + .45 - ry * 0 - (1 - ry) * -.55 - .55)) * 0 + fr * (r > .0135) * (r < .024 + .009 * odd) * (ry < .52 * (1 - (r - .0135) / (.0125 + .009 * odd))))
for w0 in (.36, .80, 1.6): a = np.abs(bp.ang); bp.seam((a - w0) * .095, k & (bp.z < AZ - .06)); bp.stitch((a - w0) * .095 - .003, bp.z, rgb("e9b878"), k & (bp.z < AZ - .06))
leg = (bp.z < KZ + .06) & (bp.ax < .2); bp.cloth(leg, WHD, WH, rgb("ffffff"), .5); bp.trim(bp.z - KZ - .056, .004, leg)
# ── куртка: складки основы, янтарная ткань, кремовые рукава, бордовая кожа на плечах и манжетах ──
f, al = folds(s.tex, "Tops_01", 15); n_ = f.shape[0]; c = B(n_, mats={top}); ax, zz = c.ax, c.z; yy, xx = np.mgrid[0:n_, 0:n_] / n_; slv = yy < .215; body = ~slv; on = al > .5
def sh(k, dk, md, lt, amt=1.0, wv=True):
    q = c.n(.05, .05, .07, 1) * .20 + f * amt; o = mix(mix(dk, md, st(-.95, .10, q)), lt, st(.12, 1.0, q) * .62); o = mix(o, dk * .85, np.exp(-((q + .45) / .06) ** 2) * .28); o = o * (1 + .03 * c.n(.004, .004, .02, 3))[..., None]
    if wv: o = o * (1 + .025 * np.sin(zz * 2300) * np.sin((c.x + c.y) * 2300))[..., None]
    c.over(o, k)
def lea(k, q=1.): sh(k, MAD * q, MA * q, MAL * q, .7, False); c.gloss(k, .28); c.over(MAL * 1.1, k * np.clip(c.n(.012, .012, .012, 2) - 1.2, 0, 1) * .3)
sh(body, AMD, AM, AML); sh(slv, WHD * .95, WH * .95, rgb("fffaf0"), 1.5)
def side_(g, lo, hi, last):      # край выкройки в строке: расстояние до него, м
    m = on & body & (xx > lo) & (xx < hi); e = np.where(m.any(1), np.where(last, n_ - 1 - np.argmax(m[:, ::-1], 1), np.argmax(m, 1)), 0); return e
px = np.nanmedian(np.abs(np.gradient(np.where(on & body, zz, np.nan), axis=0))); eR = gaussian_filter1d(side_(0, .19, .47, True).astype(float), 3); eL = gaussian_filter1d(side_(0, .53, .82, False).astype(float), 3); X_ = xx * n_; fe = np.where(xx < .5, (eR[:, None] - X_), (X_ - eL[:, None])) * px; fe = np.where(body, fe, 9)
Bm = on & body; bt = np.where(Bm.any(0), n_ - 1 - np.argmax(Bm[::-1], 0), 0).astype(float); hh = np.where(body, (gaussian_filter1d(bt, 2)[None] - yy * n_) * px, 9)
yk = AZ - .055 + .10 * np.clip(ax - .05, 0, .1); yoke = body & (zz > yk); lea(yoke); c.over(c.c * .5, (body & ~yoke) * np.exp(-((zz - yk) / .010) ** 2) * .6); c.trim(zz - yk, .0055, body); c.stitch(zz - yk - .010, c.x + c.y, GL, yoke)
hm = body & (hh < .060); lea(hm); c.trim(hh - .061, .0050, body); c.trim(hh - .003, .0060, body); u = c.ang * .15; m_ = (u % .034) - .017; w_ = hh - .031; r_ = np.hypot(m_, w_); c.over(GL, hm * (1 - st(.0006, .0013, np.abs(r_ - .0095)))); c.over(GL, hm * (1 - st(.0038, .0045, r_))); c.over(GL, hm * (1 - st(.0014, .0021, np.hypot(np.abs(m_) - .017, w_))))
fp = body & (fe < .022) & (hh > .060); lea(fp); c.trim(fe - .023, .0042, body & (hh > .060)); c.trim(fe - .0025, .0055, body); c.stitch(fe - .017, zz, GL, fp)
for z_ in np.arange(.88, 1.14, .042): c.over(GOLD * .9, body * (1 - st(.0055, .0063, np.hypot(fe - .0115, zz - z_)))); c.over(rgb("fff3c4"), body * (1 - st(.0012, .0024, np.hypot(fe - .0100, zz - z_ - .0016))))
c.seam(np.abs(c.ang) - 1.75, body & ~yoke & ~hm); [c.stitch((np.abs(c.ang) - q) * .14, zz, rgb("ffd98c"), body & ~yoke & (hh > .064)) for q in (1.70, 1.80)]
bt_ = body & (c.y < 0) & ~yoke; SZ = 1.03; r = np.hypot(c.x, zz - SZ); th = np.arctan2(c.x, zz - SZ); [c.over(GL, bt_ * (1 - st(.0010, .0018, np.abs(r - q)))) for q in (.034, .040)]; ry = np.abs(((th / (2 * np.pi) * 16) % 1) - .5) * 2; odd = np.floor(th / (2 * np.pi) * 16) % 2; c.over(GL, bt_ * (r > .044) * (ry < .6 * (1 - (r - .044) / (.018 + .014 * odd)))); c.over(GL, bt_ * (1 - st(.018, .019, r))); c.over(MA, bt_ * (1 - st(.012, .013, r)))      # солнце на спине
# рукава: полоса вдоль, манжета
sv = np.minimum(np.abs(yy - .098), 9); st_ = slv & (sv < .0185); lea(st_, 1.05); c.trim((sv - .0190) * n_ * px, .0045, slv); cf = slv & (ax > WR - .005); lea(cf); c.trim(ax - WR + .006, .0055, slv); c.trim(ax - WR - .050, .0050, slv); m_ = (c.aa * .05) % .024 - .012; w_ = ax - WR - .022; c.over(GL, cf * (1 - st(.0007, .0014, np.abs(np.abs(m_) + np.abs(w_) - .0085)))); c.over(GL, cf * (1 - st(.0026, .0033, np.abs(m_) + np.abs(w_))))
sl0 = slv & (np.abs(xx - .5) < .172); lea(sl0); c.trim((np.abs(xx - .5) - .172) * n_ * px, .0050, slv); nk = (yy > .13) & (yy < .21) & (np.abs(xx - .5) < .125); lea(nk); nz = zz[nk & on]; z0, z1 = np.quantile(nz, [.01, .99]); c.trim(zz - z0 - .003, .0045, nk); c.trim(zz - z1 + .003, .0045, nk); c.stitch(zz - z0 - .010, c.ang * .055, GL, nk); s.extra = {b.materials[top].name: [np.dstack([np.clip(c.c, 0, 1), al]), c.m]}
# ── юбка: родные складки, красная ткань, золотой узор по подолу ──
f2, a2 = folds(s.tex, "Bottoms_01", 5); f2, a2 = up2(f2), np.clip(up2(a2), 0, 1); h2, w2 = f2.shape; yy, xx = np.mgrid[0:h2, 0:w2]; vv = 1 - yy / h2; q = np.clip(f2, -1, 1); o = mix(mix(RED, RE, st(-.85, .0, q)), REL, st(.05, 1, q) * .60); o = o * (1 + .03 * noise(h2, w2, 60, 3) + .02 * noise(h2, w2, .8, .8))[..., None]; o = o * (1.08 - .22 * st(.35, .60, vv))[..., None]
from scipy.ndimage import median_filter
on2 = a2 > .5; eb = (h2 - 1 - np.argmax(on2[::-1], 0)).astype(float); eb = np.minimum(eb, median_filter(eb, 301, mode="wrap") + 9); mp = .27 / (.59 * h2); e = (eb[None] - yy) * mp; a2 = np.where(e < 0, 0, a2); mx = np.zeros((h2, w2, 3))
def ov(col, k): global o; o = mix(o, col, np.clip(k, 0, 1))
ov(MAD, (e < .034) * .62); gs = (.82 + .22 * q)[..., None]
for q_, wd in ((.0045, .0052), (.0350, .0042)): kk = 1 - st(wd / 2, wd / 2 + .0006, np.abs(e - q_)); ov(np.clip(GOLD * gs * (1 + .22 * np.sin(xx * .9 + yy * .5))[..., None], 0, 1), kk); mx[..., 1] = np.maximum(mx[..., 1], kk * .6); mx[..., 2] = np.maximum(mx[..., 2], kk * .7)
u = (xx / w2 * .80) % .025 - .0125; w_ = e - .0195; ov(np.clip(GL * gs, 0, 1), 1 - st(.0006, .0013, np.abs(np.hypot(u, w_) - .0078))); ov(np.clip(GL * gs, 0, 1), 1 - st(.0030, .0037, np.hypot(u, w_))); ov(np.clip(GL * gs, 0, 1), 1 - st(.0009, .0016, np.abs(e - .043)))
s.extra[b.materials[bot].name] = [np.dstack([np.clip(o, 0, 1), a2]), mx]
# ── пояс с солнцем, сумка, ремень на бедре, ошейник ──
hoop("belt", cloth, WA, .050, .0075, n=72); hoop("sling", cloth, WA - .036, .018, .0120, tilt=.010, n=72); p, d, tx = at(WA, 0, .0125, cloth); disc("gold", p, -tx, Z, [(.027, 0), (.027, .003), (.022, .006), (.017, .0045)], ws, 24); disc("gem", p + d * .004, -tx, Z, [(.0165, 0), (.014, .005), (.008, .008), (0, .0095)], ws, 16)
for q in range(12): a = 2 * math.pi * q / 12; u = tx * math.cos(a) + Z * math.sin(a); tube("gold", [p + u * .024 + d * .002, p + u * .031 + d * .003, p + u * (.043 if q % 2 == 0 else .037) + d * .001], [.0044, .0036, .0006], ws, n=6, up=d)
z, sg = LZ - .150, -1; w = one("L_UpperLeg"); c0 = J["L_UpperLeg"].lerp(J["L_LowerLeg"], (LZ - z) / (LZ - KZ)); dx = (J["L_UpperLeg"] - J["L_LowerLeg"]).normalized(); lathe("sling", s.leg[-1], c0 - dx * .009, c0 + dx * .009, band(.018, .0045), w, n=32, far=.13, mid=True); od = (Y * .8 - X * .6).normalized(); r = (ray(s.leg[-1], c0, od, .13) or .07) + .008; buckle(c0 + od * r, od, Z.cross(od).normalized(), .026, .026, w, .0024)
CZ = NZ + .026; nkb = bvh(0, {s.skin}); lathe(tile("choker", .30, .03, P.belt), nkb, Vector((0, -.010, CZ - .010)), Vector((0, -.007, CZ + .010)), band(.020, .0042), wn, n=40, far=.075); y = (ray(nkb, Vector((0, -.008, CZ)), Y, .085) or .05) - .002; p = Vector((0, y + .002, CZ - .006)); disc("gold", p, X, Z, [(.0125, 0), (.0125, .002), (.009, .004), (.0075, .003)], wn, 16); disc("gem", p + Y * .002, X, Z, [(.008, 0), (.006, .004), (0, .0055)], wn, 12)
# ── сапоги ──
def boot2(w, h, p):
    t = T(w, h, p, rgb("7a3a2c")); t.leather(1.2, .45); a = t.v / t.H; t.mul(1.12 - .3 * st(.55, 1, a)); q = np.abs(((t.u / t.W + .5) % 1) - .5); fr = 1 - st(.10, .105, q); t.over(RE * .85, fr * .85); t.mul(1 + .05 * noise(h, w, 3, 3)); t.line(q * t.W, .1025 * t.W, 2.4, GOLD); d = np.abs((t.v % 20) - 10); t.over(GOLD, (1 - st(.7, 1.4, np.abs(d * .9 + q * t.W - 7.5))) * fr); t.over(GL, (1 - st(1.5, 2.2, d * .9 + q * t.W)) * fr); t.stitch(q * t.W, t.v, .1025 * t.W + 5, rgb("e9cf9a")); return t.out()
def cuff2(w, h, p):
    t = T(w, h, p, WH); t.leather(.5, .2); a = t.v / t.H; t.mul(1.08 - .25 * st(.5, 1, a))
    for y in (.10, .90): k = 1 - st(2.4, 3.0, np.abs(t.v - t.H * y)); t.over(GOLD * (.7 + .4 * np.sin((t.u + t.v) * 1.4))[..., None], k); t.m[..., 1] = np.maximum(t.m[..., 1], k * .8); t.m[..., 0] = np.maximum(t.m[..., 0], k * .7)
    x = (t.u % 26) - 13; y = t.v - t.H * .5; d = np.abs(np.abs(x) * .7 + np.abs(y) - 8); t.over(RE, 1 - st(1.0, 1.8, d)); t.over(RE, 1 - st(2.6, 3.4, np.abs(x) * .7 + np.abs(y))); return t.out()
tile("boot", .36, .33, boot2); tile("cuff", .42, .075, cuff2); boots(.74, straps=((.30, .018), (.62, .018)), cuff_h=.95)
HC = [rgb("d9c4b6"), rgb("a98f92"), rgb("efe4da"), rgb("fffaf2"), rgb("f08a4e"), rgb("ffffff")]
def hair(n):
    if "HAIR_05" in n: return rehair(s.tex, "Hair_00_05", [RE, RED, RE * 1.1, rgb("f0744a"), rgb("ffc46a"), rgb("ffd9a0")])
    if "HAIR_06" in n: c_ = P.load(P.find(s.tex, "Hair_00_06")); L = P.lum(c_); q = L / .30; return np.dstack([np.clip(mix(mix(RED, RE, st(.1, .6, q)), GL, st(.95, 1.5, q)), 0, 1), c_[..., 3]])
    k_ = "Hair_00_0" + n.split("HAIR_0")[1][0]; return rehair(s.tex, k_, HC, tip=.86 if k_.endswith("1") else .84, blur=0 if k_.endswith("1") else 40)
def face(n):
    if "EyeIris" in n: return eye(s.tex, rgb("3a0f1a"), rgb("c23a2c"), rgb("ffb65a"))
    if "FaceBrow" in n: return tint(s.tex, "FaceBrow", rgb("a88a80"))
    if "Face_00_SKIN" in n: return face_pic(s.tex, SKIN, HC[1], blush=rgb("e8705a"), bk=.40)
s.bare = .30; s.skin_ao = .28; s.pics[b.materials[s.skin].name] = [np.dstack([bp.c, bp.a]), bp.m]; finish(face, None, back=hair)
