# «Искра» — девушка (AvatarSample_A): смуглая, белые вихры с хвостиком набок, белый топ, красная юбка в складку с солнцем, большие золочёные наручи и сапоги.
from parts import *
start(sys.argv[1], sys.argv[2], sys.argv[3], head=1.20, keep=("Body",), eyes=1.12, smile=.55)
SKIN = rgb("eebb98"); J = s.J; RE, RED, REL = rgb("b8322f"), rgb("5e1422"), rgb("e8705a"); WH, WHD = rgb("f7efe2"), rgb("b9a6a0"); GOLD = P.GOLD; LE = rgb("8a5230")
s.foot = 1.45; s.toe = .040; common(); tile("sling", .95, .040, P.strap); AZ = J["R_UpperArm"].z; LZ = J["R_UpperLeg"].z; KZ = J["R_LowerLeg"].z; WAIST = J["C_Spine"].z + .040
bp = B(); skin_base(bp, "Body_00.png", col=SKIN); cl = np.exp(-((bp.z - AZ - .018 + .10 * (bp.ax - .06)) / .0035) ** 2) * (bp.y > 0) * (bp.ax > .012) * (bp.ax < .085); bp.over(SKIN * np.array([.92, .72, .66]), cl * .6)
k = (bp.z < LZ + .05) & (bp.z > LZ - .13) & (bp.ax < .2) & ~bp.arm & ~bp.hand; bp.cloth(k, rgb("3a1a22"), rgb("5a2a30"), rgb("8a4a48"), .6); bp.trim(bp.z - LZ + .127, .003, k); bp.over(rgb("5a2a30"), (bp.z > LZ) & (bp.z < WAIST) & (bp.ax < .16) & ~bp.arm & ~bp.hand)
gl = bp.arm & (bp.t > .86) & (bp.ax < J["R_Hand"].x + .070); bp.leather(gl, rgb("7a4026")); e = np.where(gl, bp.ax - (J["R_Hand"].x + .070), 1); bp.trim(e + .002, .004, gl)
# ── топ ──
v = B(alpha=True); r0 = np.hypot(v.x, v.y + .012); k = (v.z > WAIST - .03) & (v.z < J["C_Neck"].z + .014) & (v.ax < .108 - .22 * np.clip(v.z - AZ + .03, -.02, .1)) & ~v.hand; v.show(k); v.cloth(k, WHD, WH, rgb("ffffff"), .8); a = np.abs(v.ang)
yoke = v.z > AZ - .022 + .30 * v.ax; v.over(RE, 0); v.cloth(k & yoke, RED, RE, REL, .7); v.trim(v.z - (AZ - .022 + .30 * v.ax), .0045, k); edge = (.108 - .22 * np.clip(v.z - AZ + .03, -.02, .1)) - v.ax; v.trim(edge - .0032, .0050, k); v.trim(v.z - J["C_Neck"].z - .010, .0050, k)
for w0 in (.42, .95): v.seam((a - w0) * .105, k & ~yoke); v.stitch((a - w0) * .105 - .003, v.z, rgb("d9b27a"), k & ~yoke)
fr = k & ~yoke & (v.y > 0); 
for zc in np.arange(WAIST + .02, AZ - .03, .022): d = np.abs(v.z - zc - .30 * v.ax * .4); v.over(rgb("d9b27a"), fr * (v.ax < .040) * (1 - st(.0006, .0012, np.abs(np.abs(v.x) * .55 + np.abs(v.z - zc) - .0085)))); v.over(RE, fr * (1 - st(.0026, .0034, np.abs(v.x) * .55 + np.abs(v.z - zc))))
shell("Top", lambda c: abs(c.x) < .13 and WAIST - .06 < c.z < J["C_Neck"].z + .05, lambda c: .0050, v, relax=70)
cloth = bvh(); wh = one("C_Hips"); ws = one("C_Spine"); wc = one("C_UpperChest"); wn = one("C_Neck")
# ── юбка в складку и передник с солнцем ──
def sk_t(w, h, p):
    t = rug(RE, RED, REL, ln=(90, 7))(w, h, p); y = t.v; pl = (t.u / t.W * 22) % 1; t.mul(1.10 - .42 * st(.70, 1.0, pl)); t.over(REL, np.exp(-((pl - .30) / .10) ** 2) * .30); e = t.H - y
    t.over(RED, (e < 24) * .75)
    for q, wd in ((4, 3.4), (22, 2.6)): t.over(GOLD * (.75 + .3 * np.sin(t.u * 1.8 + y))[..., None], 1 - st(wd / 2, wd / 2 + .7, np.abs(e - q)))
    x = (t.u % 15) - 7.5; d = np.abs(np.hypot(x, (e - 13)) - 4.4); t.over(rgb("f3cf7c"), 1 - st(.5, 1.2, d)); t.over(rgb("f3cf7c"), 1 - st(1.2, 1.9, np.hypot(x, e - 13))); return t.out()
skirt(tile("skirt", .98, .20, sk_t), WAIST - .012, LZ - .125, .012, .070, pleat=22, amp=.016, n=221, m=12, curve=1.2, leg=.62)
def ap_t(w, h, p):
    t = T(w, h, p, WH); n = noise(h, w, 60, 9); t.c = mix(mix(WHD * 1.1, WH, st(-1.3, .1, n)), np.ones(3), st(.8, 2, n) * .6); t.cloth(.6, 2.6); x, y = t.u - t.W / 2, t.v; tip = t.H - 26 * (1 - np.abs(x) / (t.W / 2)) * 0; e = np.minimum(np.minimum(t.u, t.W - t.u), t.H - y)
    t.over(RE, (1 - st(9, 9.8, e))); t.over(GOLD * (.75 + .3 * np.sin((t.u + y) * 1.8))[..., None], 1 - st(1.2, 1.9, np.abs(e - 2.0))); t.over(GOLD * .95, 1 - st(.8, 1.4, np.abs(e - 10.2)))
    cy = t.H * .54; r = np.hypot(x, y - cy); th = np.arctan2(x, y - cy); t.over(RE, 1 - st(10.5, 11.2, r)); t.over(rgb("f3cf7c"), 1 - st(.8, 1.5, np.abs(r - 11))); t.over(rgb("f3cf7c"), 1 - st(4.5, 5.2, r)); ry = np.abs(((th / (2 * np.pi) * 12) % 1) - .5) * 2; t.over(rgb("f3cf7c"), (r > 13) * (r < 21 + 3 * (np.round(th / (2 * np.pi) * 12) % 2)) * (1 - st(.0, .16, np.abs(ry - 1) - .42 * (1 - (r - 13) / 9))))
    sp = np.abs(np.sin(2 * th + r * .55)); t.over(GOLD, (r > 5.5) * (r < 10) * (1 - st(.2, .5, sp)) * .9); d = np.abs(np.abs(x) * .8 + np.abs(y - t.H * .20) - 6); t.over(RE, 1 - st(.6, 1.3, d)); t.over(RE, 1 - st(1.6, 2.4, np.abs(x) * .8 + np.abs(y - t.H * .20))); return t.out()
def flap_(a0, z0, z1, w0, w1, out, tl):
    rows = []
    for i in range(12):
        t = i / 11; z = z0 + (z1 - z0) * t; row = []
        for j in range(11): u = j / 10 * 2 - 1; hw = (w0 + (w1 - w0) * t) / 2; q, d, tx = at(z0, a0, .020, cloth); row.append(q + tx * (-u * hw) * -1 + d * (out * t ** .8 + .010 * t * (1 - u * u) + .0035 * math.sin(u * 5 + t * 4) * t) + Z * (z - z0 - .010 * t * (1 - abs(u))))
        rows.append(row)
    def wf(co): t = min(1, max(0, (z0 - co.z) / (z0 - z1))); w = float(st(.15, 1, t)) * .62; b = min(1, max(0, .5 + co.x / .09)); return {"J_Bip_C_Hips": 1 - w, "J_Bip_R_UpperLeg": w * b, "J_Bip_L_UpperLeg": w * (1 - b)}
    sheet(tl, rows, wf, .003)
flap_(0, WAIST - .006, LZ - .185, .092, .108, .125, tile("apron", .11, .27, ap_t)); flap_(math.pi, WAIST - .006, LZ - .165, .100, .124, .120, "apron")
# ── широкий пояс, пряжка-солнце, сумка ──
hoop("belt", cloth, WAIST + .008, .058, .0085, n=64); hoop("sling", cloth, WAIST - .030, .018, .0135, tilt=.010, n=64); hoop(tile("goldband", .62, .012, P.gold), cloth, WAIST + .041, .008, .0095, n=64)
p, d, tx = at(WAIST + .006, 0, .0135, cloth); disc("gold", p, -tx, Z, [(.031, 0), (.031, .003), (.026, .006), (.020, .0045)], ws, 24); disc("gem", p + d * .004, -tx, Z, [(.0195, 0), (.017, .005), (.010, .009), (0, .0105)], ws, 16)
for q in range(12): a = 2 * math.pi * q / 12; u = tx * math.cos(a) + Z * math.sin(a); tube("gold", [p + u * .028 + d * .002, p + u * .036 + d * .003, p + u * (.050 if q % 2 == 0 else .043) + d * .001], [.0050, .0042, .0006], ws, n=6, up=d)
pouch(WAIST - .030, 1.85, .078, .080, .044, wh, cloth, off=.030); pouch(WAIST - .030, -1.95, .062, .066, .038, wh, cloth, off=.030)
# ── ожерелье-ворот ──
NZ = J["C_Neck"].z + .018; lathe(tile("choker", .30, .03, P.gold), s.all, Vector((0, -.012, NZ - .010)), Vector((0, -.008, NZ + .010)), band(.020, .0095), wn, n=40, far=.085)
p, d, tx = at(AZ + .018, 0, .010, cloth); disc("gem", p, -tx, Z, [(.012, 0), (.010, .004), (.005, .0065), (0, .007)], wc, 14); ring("gold", p, tx, Z, .026, .026, .0030, wc, 2)
# ── большие наручи ──
def gaunt(w, h, p):
    t = T(w, h, p, RE); t.c = mix(RE, RED, .35) * np.ones_like(t.c); t.leather(1.0, .4); a = t.v / t.H; t.mul(1.12 - .30 * np.abs(a * 2 - 1) ** 2); 
    for y, wd in ((.06, 6.5), (.94, 6.5), (.24, 2.4), (.78, 2.4)): k = 1 - st(wd / 2, wd / 2 + .6, np.abs(t.v - t.H * y)); g = 1 - (np.abs(t.v - t.H * y) / (wd / 2)).clip(0, 1) ** 2; t.over(LEA_, k * 0); t.over(GOLD * (.62 + .55 * g)[..., None], k); t.m[..., 1] = np.maximum(t.m[..., 1], k); t.m[..., 0] = np.maximum(t.m[..., 0], k * .8)
    x = (t.u % 24) - 12; y = t.v - t.H * .51; d = np.abs(np.hypot(x, y) - 8); t.over(rgb("f3cf7c"), 1 - st(.6, 1.3, d)); th = np.arctan2(x, y); t.over(rgb("f3cf7c"), (np.hypot(x, y) < 6.5) * (1 - st(.1, .4, np.abs(np.sin(2 * th)) * np.hypot(x, y) * .3))); return t.out()
LEA_ = P.LEA
bracers(k0=.22, k1=1.0, body=tile("gaunt", .28, .20, gaunt), flare=.020, straps=(), fat=.006, plate=tile("plate", .05, .10, P.plate))
for sg, nm in ((-1, "L"), (1, "R")):       # алые ленты на плечах
    ua, el = J[nm + "_UpperArm"], J[nm + "_LowerArm"]; c = ua.lerp(el, .55); d = (el - ua).normalized(); lathe(tile("rband", .30, .03, rug(RE, RED, REL, ln=(8, 40))), s.leg[sg], c - d * .012, c + d * .012, [(0, -.002), (0, .004), (.3, .0060), (.6, .0048), (1, .0040), (1, -.002)], one(nm + "_UpperArm"), n=32, up=Z, far=.10)
    lathe("goldband", s.leg[sg], c - d * .020, c - d * .013, [(0, -.002), (.2, .0055), (.8, .0055), (1, -.002)], one(nm + "_UpperArm"), n=32, up=Z, far=.10)
# ── сапоги ──
def boot2(w, h, p):
    t = T(w, h, p, rgb("7a3f28")); t.leather(1.2, .45); a = t.v / t.H; t.mul(1.12 - .3 * st(.55, 1, a)); s_ = t.u / t.W; q = np.abs(((s_ + .5) % 1) - .5); fr = 1 - st(.10, .105, q); t.over(RE * .85, fr * .85); t.mul(1 + .05 * noise(h, w, 3, 3)); t.line(q * t.W, .1025 * t.W, 2.4, GOLD); d = np.abs(((t.v % 20) - 10)); t.over(GOLD, (1 - st(.7, 1.4, np.abs(d * .9 + q * t.W - 7.5))) * fr); t.over(rgb("f3cf7c"), (1 - st(1.5, 2.2, d * .9 + q * t.W)) * fr); t.stitch(q * t.W, t.v, .1025 * t.W + 5, rgb("e9cf9a")); return t.out()
def cuff2(w, h, p):
    t = T(w, h, p, WH); t.leather(.5, .2); a = t.v / t.H; t.mul(1.08 - .25 * st(.5, 1, a)); 
    for y in (.10, .90): k = 1 - st(2.4, 3.0, np.abs(t.v - t.H * y)); t.over(GOLD * (.7 + .4 * np.sin((t.u + t.v) * 1.4))[..., None], k); t.m[..., 1] = np.maximum(t.m[..., 1], k * .8); t.m[..., 0] = np.maximum(t.m[..., 0], k * .7)
    x = (t.u % 26) - 13; y = t.v - t.H * .5; d = np.abs(np.abs(x) * .7 + np.abs(y) - 8); t.over(RE, 1 - st(1.0, 1.8, d)); t.over(RE, 1 - st(2.6, 3.4, np.abs(x) * .7 + np.abs(y))); return t.out()
tile("boot", .36, .33, boot2); tile("cuff", .42, .075, cuff2); boots(.60, fat=.012, straps=((.30, .020), (.55, .020)), cuff_h=1.35)
# ── накидка-хвосты сзади ──
def cape(w, h, p):
    t = rug(RE, RED, REL, ln=(90, 10))(w, h, p); e = np.minimum(np.minimum(t.u, t.W - t.u), t.H - t.v); t.over(GOLD * (.75 + .3 * np.sin((t.u + t.v) * 1.8))[..., None], 1 - st(1.1, 1.8, np.abs(e - 2.2))); y = t.H - t.v; x = (t.u % 20) - 10; t.over(rgb("f3cf7c"), 1 - st(.7, 1.5, np.abs(np.abs(x) + np.abs(y - 22) - 7))); t.over(rgb("f3cf7c"), 1 - st(1., 1.8, np.abs(y - 34))); return t.out()
yb = -(ray(cloth, Vector((0, 0, AZ)), -Y) or .08) - .012
for sg in (-1, 1): ribbon("Cape" + ("R" if sg > 0 else "L"), tile("cape", .13, .40, cape), [Vector((sg * .040, yb + .004, AZ + .016)), Vector((sg * .046, yb - .016, AZ - .09)), Vector((sg * .056, yb - .036, AZ - .20)), Vector((sg * .070, yb - .055, AZ - .32)), Vector((sg * .082, yb - .070, AZ - .42))], .070, .125, X, "C_UpperChest", ph=sg, wave=.009)
for sg in (-1, 1): p = Vector((sg * .040, yb - .000, AZ + .012)); disc("gold", p, X, Z, [(.014, 0), (.014, .003), (.010, .006), (0, .0065)], wc, 16)
# ── волосы: белые вихры, хвост набок с красной лентой ──
R = np.random.RandomState(21); scalp(line=lambda a: float(np.interp(min(a, 360 - a), (0, 30, 60, 85, 100, 130), (38, 34, 22, 0, -30, -38))), off=.006); n = 0
def L_(*a, w, th=.36, var=None, wf=None, **k):
    global n; n += 1; kw = {q: k.pop(q) for q in ("tip", "root", "taper", "curve", "keel", "vr") if q in k}; return lock(drape(*a, **k), w, th, var=n if var is None else var, n=20, wfn=wf, **kw)
for el0, el1, L, w, o, ou in ((40, -30, .055, .058, .010, .35), (62, -12, .060, .062, .017, .5), (80, 8, .050, .066, .023, .6)):
    for az in np.arange(80, 285, 22): L_(az + R.uniform(-6, 6), el0, az + R.uniform(-5, 5), el1, L * R.uniform(.8, 1.35), w=w, off0=.004, off1=o, out=ou * R.uniform(.5, 1.3), bend=(0, -.1, .55), taper=1.8, vr=(.60, .002))
for a1, L, w, e1, o in ((-40, .066, .046, 6, .022), (-26, .056, .048, 9, .024), (-11, .060, .048, 9, .026), (3, .040, .040, 14, .024), (15, .058, .048, 9, .025), (30, .062, .048, 7, .024)): L_(a1 * .4 + 8, 80, a1, e1, L * R.uniform(.92, 1.1), w=w, off0=.014, off1=o, out=.02, bend=(.05 * np.sign(a1), -.02, .15), taper=2.0)
for a1, L, w, e1, o in ((-55, .12, .040, 2, .022), (52, .115, .040, 2, .022), (-70, .115, .054, -2, .020), (68, .11, .054, -2, .020), (-62, .10, .044, 4, .016), (60, .10, .044, 4, .016), (-88, .085, .048, -6, .017), (88, .08, .048, -6, .017)): L_(a1 * .5, 76, a1, e1, L, w=w, off0=.012, off1=o, out=.05, bend=(.02 * np.sign(a1), -.02, .12), taper=2.0, sway=.3)
for a0, e0, a1, e1, L, bz, w in ((10, 86, 30, 40, .035, 1.5, .020), (-20, 84, -50, 38, .03, 1.2, .018), (180, 84, 170, 46, .03, 1.2, .022), (120, 80, 110, 34, .04, 1.1, .022), (-120, 80, -112, 30, .04, 1.1, .022)): L_(a0, e0, a1, e1, L, w=w, th=.5, off0=.018, off1=.038, out=1.0, bend=(0, .1, bz), gravity=.1, taper=1.3)
hb = skull(sph(-104, 38), .016); o_ = (hb - s.hc).normalized(); pts = [hb, hb + o_ * .045 + Z * .022, hb + o_ * .078 - Z * .020 - Y * .012, hb + o_ * .085 - Z * .110 - Y * .020, hb + o_ * .070 - Z * .200 - Y * .015]; cw = chain("HairTail", pts, "C_Head", .5, .12, .38, .02); pth = spline(pts, 22)
for q in range(9):
    a = 2 * math.pi * q / 9; e1 = Y * math.cos(a) + (o_.cross(Y)).normalized() * math.sin(a); L_k = R.uniform(.82, 1.08); pp = []
    for i in range(12): t = i / 11 * min(L_k, 1); j = min(int(t * 21), 21); r = .006 + .026 * math.sin(math.pi * min(1, t * .9 + .05)) ** .9; pp.append(pth[j] + e1 * r)
    lock(pp, .040, .42, up=lambda p, e1=e1: e1, var=q, n=18, m=7, wfn=lambda co, t, k=L_k: cw(t * min(k, 1)), taper=1.7, root=.5)
wh_ = one("C_Head"); d = (pth[2] - pth[0]).normalized(); c = pth[1]; tube(tile("goldring", .12, .02, P.gold), [c - d * .008, c - d * .006, c + d * .006, c + d * .008], [.010, .0165, .0165, .010], wh_, n=14, up=Y)
def bow_t(w, h, p): t = rug(RE, RED, REL, ln=(8, 40))(w, h, p); t.over(GOLD, 1 - st(1.0, 1.7, np.abs(t.e - 2.4))); return t.out()
for sg in (-1, 1):       # бант: две петли и концы
    f = Y * sg; rows = []
    for i in range(12):
        t = i / 11 * 2 * math.pi; k = math.sin(t / 2); pt = c + f * (.052 * k) + (o_ * .010 + Z * .016) * math.sin(t) * 1.0; wd = .010 + .016 * k; rows.append([pt + d * (u * wd) for u in np.linspace(-1, 1, 5)])
    sheet(tile("bow", .06, .13, bow_t), rows, wh_, .0016); rows = []
    for i in range(9): t = i / 8; pt = c + f * (.008 + .034 * t) - Z * (.075 * t) + o_ * (.012 + .008 * math.sin(t * 5)); wd = .008 + .010 * t; rows.append([pt + Y * (u * wd) * .4 + d * (u * wd) for u in np.linspace(-1, 1, 5)])
    sheet("bow", rows, wh_, .0016)
ball("gold", c + o_ * .004, .011, wh_)
HC = [rgb("b7a59c"), rgb("a08a8c"), rgb("efe6dc"), rgb("fffaf0"), rgb("e8b89a"), rgb("ffffff")]
def face(n):
    if "EyeIris" in n: return eye(s.tex, rgb("3a0f1a"), rgb("c23a2c"), rgb("ffb65a"))
    if "FaceBrow" in n: return tint(s.tex, "FaceBrow", rgb("a88a80"))
    if "Face_00_SKIN" in n: return face_pic(s.tex, SKIN, HC[1], blush=rgb("e8705a"), bk=.40)
s.bare = .30; s.soft = {'apron': .25, 'cape': .35}; bd = s.body.data; s.pics[bd.materials[s.skin].name] = [np.dstack([bp.c, bp.a]), bp.m]; finish(face, hair_pic(HC, line=.60))
