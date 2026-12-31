# «Лисица» — девушка (AvatarSample_B): снежно-сиреневые волосы, лисьи уши и хвост, две косы, корсет с золотыми застёжками, шорты, белые чулки.
from parts import *
start(sys.argv[1], sys.argv[2], sys.argv[3], head=1.13, keep=("Body",), eyes=1.12, smile=.35)
SKIN = rgb("ffe3d4"); J = s.J; CO, COD, COL = rgb("7d3558"), rgb("36142c"), rgb("c0708c"); BK, BKD, BKL = rgb("2f2b45"), rgb("141122"), rgb("625c88"); WH, WHD = rgb("f6f4fa"), rgb("a9a9c6"); GOLD = P.GOLD
s.foot = 1.12; s.toe = .012; common(); tile("sling", .95, .040, P.strap); tile("bracer", .24, .16, P.bracer)
AZ = J["R_UpperArm"].z; HZ = J["C_Hips"].z; LZ = J["R_UpperLeg"].z; KZ = J["R_LowerLeg"].z; BUST = AZ - .075; WAIST = J["C_Spine"].z + .045
# ── кожа и чулки ──
bp = B(); skin_base(bp, "Body_00.png", col=SKIN)
leg = (bp.z < LZ - .02) & (bp.ax < .25); STK = KZ + .165; k = leg & (bp.z < STK); bp.cloth(k, WHD * .95, WH, rgb("ffffff"), .5); fr = np.exp(-(bp.la / .8) ** 2); bp.over(SKIN * .98, k * .16 * fr); bp.trim(bp.z - STK + .010, .0045, k); bp.over(CO * .8, k & (bp.z > STK - .007)); bp.trim(bp.z - STK + .030, .0025, k)
q = (bp.la * .055) % .022 - .011; zz = bp.z - STK + .020; bp.over(GOLD, k * (1 - st(.0008, .0016, np.abs(np.hypot(q, zz * 1.3) - .0055)))); bp.over(GOLD, k * (1 - st(.0014, .0022, np.hypot(q, zz))))
lin = (np.abs(bp.la) < .10) & k & (bp.z < STK - .036); bp.over(WHD * .9, lin * .0)
cl = np.exp(-((bp.z - AZ - .018 + .10 * (bp.ax - .06) ** 1) / .0035) ** 2) * (bp.y > .0) * (bp.ax > .012) * (bp.ax < .085); bp.over(SKIN * np.array([.98, .76, .70]), cl * .55)      # ключицы
bp.over(BK, (bp.ax < .16) & (bp.z < WAIST + .03) & (bp.z > LZ - .02) & ~bp.arm); bp.over(BK, (bp.z < LZ) & (bp.z > LZ - .06) & (bp.ax < .16))
# ── корсет ──
v = B(alpha=True); top = BUST + .016 * np.exp(-((v.ax - .048) / .030) ** 2) - .012 * np.exp(-(v.x / .016) ** 2) + np.where(v.y < 0, -.008, 0); BOT = WAIST - .055 - .040 * np.exp(-(v.x / .035) ** 2) * (v.y > 0)
k = (v.ax < .16) & ~v.arm & (v.z < top) & (v.z > BOT) & ~v.hand; v.show(k); a = np.abs(v.ang); v.leather(k, CO, .35)
side = (a > .80) & (a < 2.45); v.cloth(k & side, BKD, BK, BKL, .6, weave=False); cen = (a < .30 + .5 * np.clip(v.z - WAIST, 0, .2)); 
for w0 in (.80, 2.45): v.trim((a - w0) * .105, .0030, k)
for w0 in (.36, .58, 1.05, 1.35, 1.65, 1.95, 2.2, 2.75): v.seam((a - w0) * .105, k); v.stitch((a - w0) * .105 - .003, v.z, rgb("e9cf9a"), k)
f = v.n(.05, .05, .006, 4); v.c = v.c * (1 + .05 * np.sin(v.z * 420 + f * 1.5) * side)[..., None]       # стёжка на боках
v.trim(v.z - top + .0035, .0048, k); v.trim(v.z - BOT - .0035, .0045, k); v.seam(v.z - top + .0095, k)
vine = v.x * 0; X_ = a * .105; vz = v.z - WAIST; d = np.abs(X_ - .052 - .007 * np.sin(vz * 95)); v.over(GOLD, k * (1 - st(.0006, .0013, d)) * (a < .8)); 
for m in range(-3, 8):       # листья вышивки
    zc = m * .0165; xc = .052 + .007 * math.sin(zc * 95); sg = 1 if m % 2 else -1; u_ = (X_ - xc - sg * .0065) / .0055; w_ = (vz - zc - .003 - sg * .3 * (X_ - xc) * .5) / .0026; v.over(rgb("f3cf7c"), k * (a < .8) * (1 - st(.75, 1.1, np.hypot(u_, w_))))
shell("Corset", lambda c: abs(c.x) < .17 and WAIST - .13 < c.z < BUST + .05, lambda c: .0058 + .003 * math.exp(-((c.z - WAIST + .06) / .02) ** 2), v)
# ── шорты ──
v2 = v; BOTS = LZ - .105; b2 = v2
k2 = (v.z < WAIST - .018) & (v.z > BOTS) & (v.ax < .2) & ~v.arm & ~v.hand
def shorts():      # на той же картинке: места на развёртке не пересекаются, кроме пояса — там корсет сверху
    pass
sv = B(alpha=True); k = (sv.z < WAIST) & (sv.z > BOTS) & (sv.ax < .2) & ~sv.arm & ~sv.hand; sv.show(k); sv.cloth(k, BKD, BK, BKL, 1.0, weave=False); sv.gloss(k, .35); lo = sv.z - BOTS; sv.leather(k & (lo < .022), CO); sv.trim(lo - .0025, .004, k); sv.trim(lo - .0225, .0032, k); sv.stitch(lo - .017, sv.la * .07, rgb("e9cf9a"), k); sv.stitch(lo - .008, sv.la * .07, rgb("e9cf9a"), k)
sd = (np.abs(sv.la) - 1.45) * .08; sv.seam(sd, k & (sv.z < LZ + .02)); sv.stitch(np.abs(sd) - .004, sv.z, GOLD, k & (lo > .024)); sv.seam(sv.x, k)
for zc in np.arange(.040, .10, .017): d = np.hypot(sd, lo - zc); sv.over(GOLD, k * (1 - st(.0032, .0040, d))); sv.over(BKD, k * (1 - st(.0014, .0020, d))); sv.gloss((d < .0036) & k, .7, .9)
shell("Shorts", lambda c: abs(c.x) < .2 and BOTS - .03 < c.z < WAIST + .02, lambda c: .0042 + .0045 * float(st(LZ - .03, BOTS, c.z)), sv)
cloth = bvh(); wh = one("C_Hips"); ws = one("C_Spine"); wc = one("C_Chest")
# ── белая оборка над корсетом и под ним ──
def ruf(w, h, p):
    t = T(w, h, p, WH); a = t.v / t.H; fo = np.sin(t.u * .62 + 1.3 * np.sin(t.u * .11)); t.c = mix(mix(WHD * .95, WH, st(-.9, .2, fo)), np.ones(3), st(.4, 1, fo)); t.mul(1 - .18 * st(.45, 1, a)); z = np.abs(t.v - 3.0 - 1.2 * np.sin(t.u * .9)); t.over(WHD * .8, (1 - st(.3, .9, z)) * .8); t.over(WHD * .8, (1 - st(.8, 1.4, np.hypot((t.u % 7) - 3.5, t.v - 6.5))) * .7); return t.out()
def frill(z, drop, out, amp, nw, tl, wfn, zf=None, a0=-math.pi, a1=math.pi, n=150, up=False):
    rows = []; A = np.linspace(a0, a1, n)
    for i in range(6):
        t = i / 5; row = []
        for a in A: z0 = z + (zf(a) if zf else 0); q, d, tx = at(z0, a, .0050, cloth); w = math.sin(a * nw + .8 * math.sin(a * 5)); row.append(q + d * (out * t ** .8 + amp * t * w) + Z * ((1 if up else -1) * drop * t + .15 * amp * t * math.cos(a * nw)))
        rows.append(row)
    sheet(tl, rows, wfn, .0014, flip=not up)
s.J["_"] = 0
FR = tile("frill", .80, .034, ruf); frill(WAIST - .046, .036, .022, .0055, 26, FR, lambda co: soft(co, 6), zf=lambda a: -.030 * math.exp(-(math.sin(a) / .35) ** 2) * (math.cos(a) > 0))
frill(BUST - .006, .017, .006, .0028, 34, FR, lambda co: soft(co, 6), zf=lambda a: (.014 * math.exp(-((abs(math.sin(a)) * .10 - .048) / .030) ** 2) if math.cos(a) > 0 else -.008) , up=True)
# ── застёжки корсета ──
for i in range(5):
    z = WAIST - .050 + i * .032; p, d, tx = at(z, 0, .0095, cloth); w = one("C_Spine") if z < J["C_Chest"].z else one("C_Chest"); tube("gold", [p - tx * .026, p - tx * .019 + Z * .002, p, p + tx * .019 + Z * .002, p + tx * .026], [.0012, .0030, .0022, .0030, .0012], w, n=8)
    for sg in (-1, 1): ring("gold", p + tx * sg * .012, tx, Z, .013, .012, .0016, w, 2); ball("gold", p + tx * sg * .024, .0034, w)
    ball("gold", p + d * .001, .0040, w)
p, d, tx = at(BUST - .012, 0, .008, cloth); disc("gold", p, tx, (Z).normalized(), [(.017, 0), (.017, .002), (.0135, .0045), (.010, .0035)], wc, 20); disc("gem", p + d * .003, tx, Z, [(.0105, 0), (.009, .004), (.005, .0062), (0, .0068)], wc, 14)
for q in range(8): a = 2 * math.pi * q / 8; c = p + (tx * math.cos(a) + Z * math.sin(a)) * .021; ball("gold", c, .0034 if q % 2 else .0048, wc)
# ── ремни и сумка ──
hoop("strap", cloth, WAIST - .098, .024, .0085, tilt=-.020, n=64); p, d, tx = at(WAIST - .098 - .020 * math.sin(-.6), -.6, .014, cloth); buckle(p, d, tx, .034, .034, wh, .003)
pouch(WAIST - .105, 1.75, .074, .078, .042, wh, cloth, off=.008); 
for q in range(3): p, d, tx = at(WAIST - .100, -1.45 - q * .22, .016, cloth); tube(tile("vial", .05, .06, P.glass), [p + Z * .004, p - Z * .004, p - Z * .030, p - Z * .036], [.006, .0085, .0085, .003], wh, n=10, up=Y); tube("gold", [p + Z * .010, p + Z * .009, p + Z * .001, p], [.002, .0075, .0088, .0085], wh, n=10, up=Y)
for z, sg, nm in ((KZ + .20, -1, "L"),):
    w = one("L_UpperLeg"); c0 = J["L_UpperLeg"].lerp(J["L_LowerLeg"], (LZ - z) / (LZ - KZ)); ax = (J["L_UpperLeg"] - J["L_LowerLeg"]).normalized(); lathe("sling", s.leg[-1], c0 - ax * .008, c0 + ax * .008, band(.016, .004), w, n=32, far=.13, mid=True)
# ── ошейник с подвеской ──
NZ = J["C_Neck"].z + .040; wn = one("C_Neck"); lathe(tile("choker", .30, .03, P.belt), s.all, Vector((0, -.010, NZ - .011)), Vector((0, -.006, NZ + .011)), band(.022, .0045), wn, n=40, far=.085); y = (ray(s.all, Vector((0, -.008, NZ)), Y, .085) or .05) - .008 + .006; p = Vector((0, y, NZ - .010)); disc("gold", p, X, Z, [(.0125, 0), (.0125, .002), (.009, .004), (.0075, .003)], wn, 16); disc("gem", p + Y * .002, X, Z, [(.008, 0), (.006, .004), (0, .0055)], wn, 12)
for sg in (-1, 1): tube("gold", [p + X * sg * .010 - Z * .003, p + X * sg * .020 - Z * .016 - Y * .001, p - Z * .024 + Y * .002], .0011, wn, n=6)
tube("gem", [p - Z * .020, p - Z * .026, p - Z * .036, p - Z * .043], [.0015, .0042, .0036, .0004], wn, n=8, up=Y)
# ── нарукавники: пышный белый рукав от локтя и кожаный наруч ──
def sleeve_t(w, h, p):
    t = T(w, h, p, WH); n = noise(h, w, 60, 9) + .5 * noise(h, w, 24, 5); t.c = mix(mix(WHD, WH, st(-1.2, .1, n)), np.ones(3), st(.5, 1.8, n)); a = t.v / t.H; t.mul(1 - .10 * st(.8, 1, a)); return t.out()
for sg, nm in ((-1, "L"), (1, "R")):
    ua, el, wr = J[nm + "_UpperArm"], J[nm + "_LowerArm"], J[nm + "_Hand"]; a0, a1 = ua.lerp(el, .62), el.lerp(wr, .62); L = [(0, -.002), (0, .0035), (.04, .0060), (.07, .0045), (.10, .010), (.22, .019), (.40, .021), (.58, .022), (.78, .024), (.92, .018), (1., .006)]
    ed = lambda co, nm=nm: soft(co, 6, f"_{nm}_"); lathe(tile("sleeve", .30, .24, sleeve_t), s.leg[sg], a0, a1, L, ed, n=40, up=Z, far=.10, extra=lambda k, th: (.0030 * math.sin(th * 9 + 3 * math.sin(k * 6)) + .0022 * math.sin(k * 40 + th * 2)) * float(st(.08, .2, k)) * float(st(1., .85, k)))
    d = (el - ua).normalized(); lathe("choker", s.leg[sg], a0 - d * .004, a0 + d * .012, [(q, o + .006) for q, o in band(.016, .003)], one(nm + "_UpperArm"), n=32, up=Z, far=.10)
bracers(k0=.52, k1=.99, plate=tile("plate", .05, .10, P.plate), flare=.010, straps=(.30, .72))
# ── ботильоны ──
tile("boot", .36, .20, P.boot); tile("cuff", .42, .075, P.cuff); boots(.36, straps=((.38, .016), (.66, .016)), cuff_h=1.7, fat=.002)
# ── волосы ──
R = np.random.RandomState(11); scalp(line=lambda a: float(np.interp(min(a, 360 - a), (0, 30, 60, 85, 100, 130), (38, 34, 22, 0, -35, -42))), off=.006); n = 0
def L_(*a, w, th=.34, var=None, wf=None, **k):
    global n; n += 1; kw = {q: k.pop(q) for q in ("tip", "root", "taper", "curve", "keel") if q in k}; nn = k.pop("nn", 20); return lock(drape(*a, **k), w, th, var=n if var is None else var, n=nn, wfn=wf, **kw)
# длинные волосы сзади: 5 цепочек, пряди качаются
def back(az, L, w, o, el0=72, nm=None, sway=.3, el1=-20, out=.12, bend=(0, 0, 0)):
    pth = drape(az * 1.0, el0, az, el1, L, off0=.006, off1=o, out=out, bend=bend, sway=sway, gravity=.8); pts = [pth[8], pth[8 + (len(pth) - 9) // 3], pth[8 + (len(pth) - 9) * 2 // 3], pth[-1]]; cw = chain("Hair" + nm, pts, "C_Head", .55, .10, .4, .02); ln = [0.]
    for i in range(1, len(pth)): ln.append(ln[-1] + (pth[i] - pth[i - 1]).length)
    t0 = ln[8] / ln[-1]; return pth, lambda co, t: {"J_Bip_C_Head": 1.} if t < t0 else cw((t - t0) / (1 - t0))
i = 0
for o, lst in ((.012, ((128, .40, .070), (154, .46, .076), (180, .48, .080), (206, .46, .076), (232, .40, .070))), (.022, ((112, .33, .056), (141, .42, .064), (167, .45, .066), (193, .45, .066), (219, .42, .064), (248, .33, .056)))):
    for az, L, w in lst: i += 1; pth, wf = back(az, L * R.uniform(.93, 1.05), w, o, nm=f"B{i}_", sway=R.uniform(-.5, .5)); lock(pth, w, .30, var=i, n=30, wfn=wf, taper=2.6, curve=.35)
# макушка
for a0, a1, e1 in ((70, 105, 6), (100, 140, 8), (150, 180, 8), (210, 220, 8), (260, 255, 6), (-70 + 360, 262, 14)): L_(a0, 82, a1, e1, .03, w=.070, th=.22, off0=.010, off1=.017, out=.0, taper=2.4)
# чёлка
for a1, L, w, e1, o in ((-34, .058, .044, 10, .021), (-21, .050, .044, 12, .023), (-8, .046, .042, 13, .024), (6, .048, .042, 13, .023), (19, .050, .044, 12, .023), (32, .058, .044, 10, .021)): L_(a1 * .45, 78, a1, e1, L * R.uniform(.92, 1.1), w=w, th=.34, off0=.014, off1=o, out=-.06, bend=(-.012 * np.sign(a1), -.12, 0), taper=1.8)
for a1, L, w, e1, o in ((-46, .115, .036, 6, .023), (46, .115, .036, 6, .023), (-60, .15, .040, 2, .021), (60, .15, .040, 2, .021), (-76, .13, .050, -4, .018), (76, .13, .050, -4, .018), (-92, .12, .050, -8, .016), (92, .12, .050, -8, .016)): L_(a1 * .5, 76, a1, e1, L, w=w, th=.36, off0=.012, off1=o, out=.02, bend=(-.03 * np.sign(a1), -.02, 0), taper=1.7, sway=.25)
# тонкие прядки
for a0, e0, a1, e1, L, bz in ((4, 84, 14, 48, .02, 1.2), (-10, 80, -26, 40, .03, .9)): L_(a0, e0, a1, e1, L, w=.012, th=.5, off0=.020, off1=.040, out=.8, bend=(0, .2, bz), gravity=.1, taper=1.3)
# две косы вперёд через плечи
for sg in (-1, 1):
    p0 = skull(sph(sg * 100, -22), .012); pz = J["C_Neck"].z; braid(None, "Braid" + ("R" if sg > 0 else "L"), [p0, Vector((sg * .088, .045, pz - .010)), Vector((sg * .086, .098, pz - .11)), Vector((sg * .090, .104, pz - .22)), Vector((sg * .096, .098, pz - .33))], .036, turns=8, tuft=.070, bind="choker")
# ── уши ──
E_ = [(v.co.copy()) for v in s.body.data.vertices]
def ear(sg):
    b0 = skull(sph(sg * 38, 52), .004); up = Vector((sg * .30, -.06, 1)).normalized(); fw = Vector((sg * .28, 1, .06)); fw = (fw - up * fw.dot(up)).normalized(); sd = up.cross(fw).normalized() * (1 if up.cross(fw).x > 0 else -1); H, W, D = .122, .096, .030; w = one("C_Head"); fr, bk = [], []
    def edge(t): return (1 - t ** 1.5) * (1 + .22 * math.sin(t * 3.0)) * (1 - .02) + .02
    lean = lambda t: up * (H * t) + sd * (sg * .016 * t ** 2) - fw * (.010 * t ** 2)
    out, inn = [], []
    for i in range(15):
        t = i / 14; hw = W / 2 * edge(t); c = b0 + lean(t) - up * .010; ro, ri = [], []
        for j in range(17): u = j / 16 * 2 - 1; dp = D * edge(t) * math.sqrt(max(0, 1 - u * u)); ro.append(c + sd * (u * hw) - fw * dp + fw * (.004 * u * u)); ri.append(c + sd * (u * hw * .985) - fw * (dp * .62 - .0015) + fw * (.004 * u * u))
        out.append(ro); inn.append(ri)
    grid(out, tile("earout", .10, .11, earo), w); grid(inn, tile("earin", .08, .11, eari), w, flip=True)
    for q in range(7):      # пушок изнутри
        u = (q / 6 * 2 - 1) * .62; r0 = b0 - up * .010 + sd * (u * W / 2) + fw * .001; tpp = r0 + up * (.085 - .030 * abs(u)) + sd * (-u * .012 + sg * .003) + fw * .010; lock([r0, (r0 + tpp) / 2 + fw * .009, tpp], .020, .4, up=lambda p, fw=fw: fw, var=3, n=9, m=5, taper=1.4, root=.7)
    for sd2 in (-1, 1):      # пучки у основания
        r0 = b0 + sd * (sd2 * W * .46) - up * .012; lock([r0, r0 + up * .018 + sd * sd2 * .006 + fw * .006, r0 + up * .036 + sd * sd2 * .012], .018, .5, up=lambda p, fw=fw: fw, var=1, n=8, m=5, taper=1.4, root=.7)
HC = [rgb("a89cc4"), rgb("8a7cb0"), rgb("dcd3ea"), rgb("f6f0fb"), rgb("6d55a0"), rgb("ffffff")]
def earo(w, h, p): t = T(w, h, p, HC[2]); a = t.v / t.H; t.c = mix(HC[2], HC[3], st(.1, .5, a) * .4); t.over(rgb("6a5aa0"), st(.70, .98, a) * .85); n = noise(h, w, 16, 1.4); t.mul(1 + .07 * n); t.over(HC[1], np.clip(n - .9, 0, 1) * .5); return t.out()
def eari(w, h, p): t = T(w, h, p, rgb("f2b6b4")); a = t.v / t.H; u = np.abs(t.u / t.W * 2 - 1); t.c = mix(rgb("f6b9bd"), rgb("ffe2dc"), st(.1, .8, u)); t.over(HC[2], st(.80, .96, u)); t.mul(1 - .10 * st(.4, 0, a)); t.mul(1 + .05 * noise(h, w, 14, 1.5)); return t.out()
ear(-1); ear(1)
# ── хвост ──
def tail():
    yb = -(ray(cloth, Vector((0, .01, HZ + .01)), -Y) or .1) + .01; pts = [Vector((0, yb - .000, HZ + .010)), Vector((.02, yb - .085, HZ - .035)), Vector((.055, yb - .165, HZ - .135)), Vector((.075, yb - .185, HZ - .265)), Vector((.055, yb - .150, HZ - .385)), Vector((.02, yb - .125, HZ - .470))]; cw = chain("Tail", pts, "C_Hips", .45, .04, .35, .03); path = spline(pts, 40)
    def rad(t): return .020 + .072 * math.sin(math.pi * min(1, t ** .85)) ** 1.1 * (1 - .15 * t)
    near = lambda co: cw(min(range(40), key=lambda q: (path[q] - co).length) / 39)
    fr = []
    for i, p in enumerate(path): d = (path[min(i + 1, 39)] - path[max(i - 1, 0)]).normalized(); e = X - d * X.dot(d); e.normalize(); fr.append((p, e, d.cross(e), d))
    lock_tube([f[0] for f in fr[:38]], [max(rad(i / 39) * .80, .010) for i in range(38)], lambda co, t: cw(t * .95), 0, m=14)
    for lay in range(7):
        m = 9 if lay else 7
        for q in range(m):
            t0 = .02 + lay * .115 + R.uniform(-.02, .02); t1 = min(t0 + .42 + .05 * lay, 1.06 + .05 * (q % 3)); a = 2 * math.pi * (q + .5 * (lay % 2)) / m; pp = []
            for z in range(8):
                t = t0 + (t1 - t0) * z / 7; i = min(int(t * 39), 39); p, e, o, d = fr[i]; ex = max(0, t - 1) * .5; r = rad(min(t, 1)) * (.78 + .30 * math.sin(math.pi * min(1, z / 7 * 1.15)) ** .8); a2 = a + .35 * (z / 7); pp.append(p + d * ex + (e * math.cos(a2) + o * math.sin(a2)) * (r if t < 1 else r * .4))
            cen = [f[0] for f in fr]; lock(pp, .070 - .003 * lay, .30, up=lambda p: p - cen[min(range(40), key=lambda q: (cen[q] - p).length)], var=q + lay, n=14, m=7, wfn=lambda co, t: near(co), taper=1.8, root=.35, vr=(.60 * (1 - min(t0, 1)), .60 * (1 - min(t1, 1)) + .002))
tail()
def face(n):
    if "EyeIris" in n: return eye(s.tex, rgb("4a1a2a"), rgb("d0662a"), rgb("ffd86a"))
    if "FaceBrow" in n: return tint(s.tex, "FaceBrow", rgb("9a86bc"))
    if "FaceEyelash" in n or "FaceEyeline" in n: k_ = "FaceEyelash" if "FaceEyelash" in n else "FaceEyeline"; c = P.load(P.find(s.tex, k_)); L = P.lum(c)[..., None]; return np.dstack([np.clip(L * 1.1 * rgb("8a7aa8") + .02, 0, 1), c[..., 3]])
    if "Face_00_SKIN" in n: return face_pic(s.tex, SKIN, HC[1], bk=.36)
s.bare = .17; s.soft = {'earin': .12}; bd = s.body.data; s.pics[bd.materials[s.skin].name] = [np.dstack([bp.c, bp.a]), bp.m]; finish(face, hair_pic(HC, line=.65))
