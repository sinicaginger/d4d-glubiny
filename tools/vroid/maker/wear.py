# Сами вещи (выполняется внутри outfit.py). A — главный цвет, B2 — второй, кожа — LE; золото и нитки не красятся.
if what == "boots": boots(.76 if sex == "boy" else .66, fat=.003, straps=((.30, .018), (.66, .018)), cuff_h=.95)
elif what == "bracers":
    group("Bracers"); s.leg = {q: bvh(q) for q in (-1, 1)}; bracers(k0=.30 if sex == "boy" else .50, k1=.98, plate=tile("plate", .05, .10, P.plate), straps=(.32, .72), flare=.006, fat=.0035)
elif what == "scarf":
    SC, SCD, SCL = trio("A"); run("def sc_t" + take("sledopyt", "шарф").split("def sc_t", 1)[1].split("\nscarf(")[0]); big = sex == "boy"
    scarf(tile("scarf", .72, .24, sc_t), z=NZ + .006, sz=1.10 if big else .98, big=1., tails=((.03, .07, .50, "A", .080, .110, 0.), (-.03, -.05, .40, "B", .076, .100, 1.7)) if big else ((.022, .048, .36, "A", .070, .092, 0.), (-.018, -.040, .27, "B", .066, .086, 1.7)), tail_tile=tile("tail", .12, .50, tail_t))
elif what == "choker": NZ0 = NZ; run(take("lisica", "ошейник")) if sex == "girl" else run(take("lisica", "ошейник"), rep=[(".040", ".046")])
elif what.startswith(("ears", "tail")):
    HC = [dye("A", .80), dye("A", .62), dye("A"), dye("A", 1.12, .12), dye("A", .55), fix("ffffff")]; R = np.random.RandomState(11); BT = []; code = take("lisica", "уши"); n_ = what[-1]
    if what[:4] == "ears":
        size = {"1": "H, W, D = .088, .086, .026", "2": "H, W, D = .112, .088, .028", "3": "H, W, D = .235, .060, .022"}[n_]; rep = [("H, W, D = .112, .088, .028", size), ('rgb("6a5aa0")', 'dye("A", .55)')]
        if n_ == "3": rep += [("sph(sg * 38, 52)", "sph(sg * 44, 56)"), ("(1 - t ** 1.5)", "(1 - t ** 5) ** .6 * (.62 + .38 * math.sin(math.pi * min(1, t * .9 + .1)))"), ("Vector((sg * .30, -.06, 1))", "Vector((sg * .20, -.10, 1))"), ("range(7):      # пушок", "range(0):      # пушок")]
        run(code, rep=rep)
    else:
        code = take("lisica", "хвост").split("\ndef face")[0]
        if n_ == "1":      # кошачий: тонкий, с загнутым кончиком
            code = code.replace("def rad(t): return .020 + .072 * math.sin(math.pi * min(1, t ** .85)) ** 1.1 * (1 - .15 * t)", "def rad(t): return .021 * (1 - .25 * t) * float(st(1.04, .93, t)) + .002"); assert ".021 * (1 - .25" in code; a_, z_ = code.index("    for lay in range(7):"), code.index("\ntail()"); code = code[:a_] + code[z_:]; code = code.replace("* .80, .010)", "* 1.0, .004)").replace("range(38)", "range(40)").replace("path]" , "path]").replace("fr[:38]", "fr[:40]")
        run(code)
elif what == "corset":
    CO, COD, COL = A, AD, AL; BK, BKD, BKL = trio("A", .3, .8, .05); BK, BKD, BKL = BK * .45, BKD * .45, BKL * .45; WH, WHD = B2L, B2D; BUST = AZ - .075; WAIST = J["C_Spine"].z + .045; s.J["_"] = 0
    run(take("lisica", "корсет"), rep=[("v.leather(k, CO, .35)", "v.leather(k, CO, .12)")]); run(take("lisica", "белая оборка", "застёжки корсета")); 
    group("Belts"); run(take("lisica", "ремни и сумка").split("for z, sg, nm in")[0]); group("Neck"); run(take("lisica", "ошейник")); group("Sleeves"); run(take("lisica", "нарукавники").split("\nbracers(")[0]); group("Outfit")
elif what == "shorts":
    CO, COD, COL = dye("C"), dye("C", .4), dye("C", 1.2, .05); BK, BKD, BKL = A, AD, AL; WAIST = J["C_Spine"].z + .045; BOTS = LZ - .105; v = B(alpha=True); run("sv = B(alpha=True)" + take("lisica", "шорты").split("sv = B(alpha=True)", 1)[1].split("\ncloth = bvh()")[0], rep=[("sv.gloss(k, .35); ", "")])
elif what in ("jacket", "shirt", "robe"):
    KEY = "Tops_01"; top, vt = cloth_mesh("Tops"); WA = 1.105 if what != "robe" else 1.115; WAIST = WA; sk = {q: bvh(q, {s.skin}) for q in (-1, 0, 1)}; size = 2048
    bot = -1; hero = "zvezdochet" if what == "robe" else "sledopyt"; src = open(os.path.join(HERE, hero + ".py")).read()
    warp = re.search(r"(?m)^for i in vt:\n(?:    .*\n)+", src).group(0); run(warp)
    low = WAIST - .035 if what == "robe" else -9
    bm = bmesh.new(); bm.from_mesh(b); bmesh.ops.delete(bm, geom=[f_ for f_ in bm.faces if f_.material_index == top and (max(v.co.z for v in f_.verts) < low or min(v.co.z for v in f_.verts) > NZ - .012 and max(abs(v.co.x) for v in f_.verts) < .16 or max(v.co.z for v in f_.verts) > NZ - .05 and min(v.co.y for v in f_.verts) < -.11)], context='FACES'); bm.to_mesh(b); bm.free(); cloth = bvh()
    if what == "jacket":
        GR, GRD, GRL = A, AD, AL; run(take("sledopyt", "роспись куртки"), rep=[("c = B(size, mats={top});", "c = B(size, mats={top}); al = al * c.on;"), ("h_ = np.where(yy_ > size * .3, (bd_ - yy_) * float(np.median(d_)), 9)", "h_ = np.where(body, zz - HZ, 9)")]); s.extra = {k_: v_ for k_, v_ in s.extra.items()}; belts(WA)
        group("Sash"); q_ = take("sledopyt", "ремни и сумки").split("# портупея: ремень через правое плечо\n")[1]; cl_ = cloth; run(q_); group("Outfit")
    elif what == "robe":
        NV, NVD, NVL = A, AD, AL; TE, TED, TEL = trio("B", .5, 1.1, .12); IV, IVD = fix("f0e8da"), fix("a89cae"); ST = fix("ffe59a")
        run("def star" + src.split("\ndef star", 1)[1].split("# ── роспись куртки")[0])
        def galaxy(t, seed, dens=1.0, top=.35):      # то же, что у Звездочёта, но каждая звезда рисуется в своём окошке: быстро
            R = np.random.RandomState(seed); px = t.W / t.w
            for q in range(int(t.W * t.H / 420 * dens)):
                x0, y0 = R.rand() * t.W, t.H * (1 - R.rand() ** 1.5 * (1 - top * .3)); r = 1.3 + 5.5 * R.rand() ** 4; n = int(r * 2 / px) + 3; X, Y_ = int(x0 / px), int(y0 / px); w = (slice(max(Y_ - n, 0), Y_ + n), slice(max(X - n, 0), X + n)); a, d = np.abs(t.u[w] - x0), np.abs(t.v[w] - y0)
                k = 1 - st(r * 1.5 - .8, r * 1.5 + .3, (a ** .5 + d ** .5) ** 2) if r > 2.6 else (1 - st(.45, 1., np.hypot(a, d))) * (.5 + .5 * R.rand()); t.c[w] = mix(t.c[w], ST, k)
        run(take("zvezdochet", "роспись куртки").split("\nf2, a2 =")[0], rep=[("c = B(n_, mats={top});", "c = B(n_, mats={top}); al = al * c.on;")]); cloth = bvh(); run(re.sub(r"(?m)^boots\(.*$", "", take("zvezdochet", "длинные полы", "застёжка-звезда"))); group("Belts"); run(take("zvezdochet", "пояс, книга")); group("Outfit")
    else:           # рубаха с жилетом
        ground(top); body = (ax < .150) | ((ax < .26) & (zz < AZ - .13)); sl = ~body; sh(on, B2D, B2, B2L); fr = c.y > .02; hw = .020 + .34 * np.clip(zz - (WA + .10), 0, .2); vk = body & ((ax < .158) | (zz < AZ - .16)) & ~(fr & (ax < hw)) ; sh(vk, AD, A, AL); e = np.where(fr, ax - hw, 9); c.trim(e, .0055, body & fr); c.stitch(e - .010, zz, rgb("efd3a0"), vk & fr); c.over(c.c * .5, (body & ~vk) * np.exp(-(e / .012) ** 2) * .7)
        eh = np.abs(ax - .158); c.trim(eh, .0052, (zz > AZ - .16)); c.stitch(ax - .148, zz, rgb("efd3a0"), vk & (zz > AZ - .16))
        for z_ in np.arange(WA + .02, WA + .13, .030):
            for q in (-1, 1): c.dot(q * (.036 + .34 * max(0, z_ - WA - .10)), z_, .0055)
        for z_ in np.arange(WA + .13, AZ - .02, .022): d = np.abs(zz - z_ - .25 * (c.x)); c.over(LED, fr * (np.abs(c.x) < .014) * (1 - st(.0011, .0018, d))); d = np.abs(zz - z_ + .25 * (c.x)); c.over(LED, fr * (np.abs(c.x) < .014) * (1 - st(.0011, .0018, d)))
        for q in (-.075, .075): c.seam(c.x - q - .010 * np.cos((zz - 1.2) * 9), vk); c.stitch(c.x - q - .010 * np.cos((zz - 1.2) * 9) - .004, zz, rgb("efd3a0"), vk)
        yy_ = np.arange(size)[:, None].repeat(size, 1); z0 = float(np.quantile(zz[(al > .5) & body & (zz > .8)], .004)); h_ = zz - z0; bw = body & (h_ < .045); c.trim(h_ - .044, .0045, body); c.trim(h_ - .004, .0055, body); m_ = ((c.ang * .13) % .036) - .018; w_ = h_ - .024; di = np.abs(m_) * .9 + np.abs(w_); c.over(rgb("f0cf82"), bw * (1 - st(.0008, .0016, np.abs(di - .0105)))); c.over(rgb("f0cf82"), bw * (1 - st(.0035, .0043, di)))
        xe = float(np.quantile(ax[al > .5], .997)); cf = sl & (ax > UA + .155) & (ax < UA + .185); sh(cf, AD, A, AL); c.trim(ax - UA - .155, .004, sl); c.trim(ax - UA - .185, .004, sl); picture(top); belts(WA)
elif what in ("pants", "breeches"):
    KEY = "Bottoms_01"; bot, vb = cloth_mesh("Bottoms"); src = open(os.path.join(HERE, "sledopyt.py")).read(); sk = {q: bvh(q, {s.skin}) for q in (-1, 0, 1)}; ln_ = {g.index for g in s.body.vertex_groups if '_L_' in g.name}
    if os.environ.get("TUCK"): run(re.search(r"(?m)^for i in vb:\n(?:    .*\n)+", src).group(0))
    f, al = folds(s.tex, KEY, 3); c = B(f.shape[1], mats={bot}); ax, zz = c.ax, c.z; f = np.clip(f * .8, -1, 1); on = np.ones_like(ax); raw = P.load(P.find(s.tex, KEY)); L = P.lum(raw); sh(on, AD * .8, A * .85, AL * .9); c.over(AD * .55, st(.012, .05, gaussian_filter(L, 4) - L)); al = al * 1.
    for q in (1.45, -1.45): d = (np.abs(c.la) - 1.45) * .08; c.seam(d, on * (zz < LZ + .02)); c.stitch(np.abs(d) - .004, zz, fix("e9cf9a"), on * (zz < LZ + .02))
    bz = float(zz[al > .5].max()); beltk = zz > bz - .034; c.leather(beltk, LE); c.stitch(zz - bz + .005, c.x + c.y, rgb("efd3a0"), beltk); c.stitch(zz - bz + .030, c.x + c.y, rgb("efd3a0"), beltk)
    for sg in (-1, 1):      # заплата на колене
        r = np.maximum(np.abs(c.x - sg * J["R_LowerLeg"].x) / .036, np.abs(zz - KZ - .015) / .050); k = (r < 1) & (c.y > 0); c.leather(k, LE); c.stitch((r - .90) * .036, c.x + zz, rgb("efd3a0"), k)
    if what == "breeches":
        cut = KZ + .045; al = al * (zz > cut); h_ = zz - cut; c.leather(h_ < .022, LE); c.trim(h_ - .0225, .0035); c.trim(h_ - .0025, .004); HIDE.append(cut)
        bm = bmesh.new(); bm.from_mesh(b); bmesh.ops.delete(bm, geom=[f_ for f_ in bm.faces if f_.material_index == bot and max(v.co.z for v in f_.verts) < cut - .002], context='FACES'); bm.to_mesh(b); bm.free()
    elif os.environ.get("TUCK"): bm = bmesh.new(); bm.from_mesh(b); bmesh.ops.delete(bm, geom=[f_ for f_ in bm.faces if f_.material_index == bot and max(v.co.z for v in f_.verts) < KZ - .10], context='FACES'); bm.to_mesh(b); bm.free()
    picture(bot)
elif what == "skirt":
    KEY = "Bottoms_01"; bot, vb = cloth_mesh("Bottoms"); raw = P.load(P.find(s.tex, KEY)); L = P.lum(raw); c = B(raw.shape[1], mats={bot}); hh = raw.shape[0]
    for k_ in ("x", "y", "z", "ax", "ang", "a", "on", "la", "aa", "t", "arm", "hand", "legz", "lc"): setattr(c, k_, np.asarray(Image.fromarray(getattr(c, k_).astype(np.float32)).resize((raw.shape[1], hh), Image.NEAREST)))
    c.c = np.zeros((hh, raw.shape[1], 3)) + .5; c.m = np.zeros((hh, raw.shape[1], 3)); ax, zz = c.ax, c.z; al = raw[..., 3]; on_ = (al > .5) & (L > .01); f = gaussian_filter(L, 1.2) / (gaussian_filter(L, 30) + .02) - 1; f = np.clip(f / np.quantile(np.abs(f[on_]), .93), -1, 1); on = np.ones_like(ax); sh(on, AD, A, AL, 1.)
    z0 = float(np.quantile(zz[on_], .004)); z1 = float(zz[on_].max()); h_ = zz - z0; bw = h_ < .046; sh(bw & (h_ < .040), B2D, B2, B2L, .8); c.trim(h_ - .042, .004); c.trim(h_ - .003, .004); w_ = h_ - .022; m_ = ((c.ang * .15) % .030) - .015; c.over(GOLD, bw * (1 - st(.0008, .0016, np.abs(np.abs(m_) * .9 + np.abs(w_) - .0085)))); c.over(GOLD, bw * (1 - st(.0028, .0036, np.abs(m_) * .9 + np.abs(w_)))); k = zz > z1 - .030; c.leather(k, LE); picture(bot)
elif what in ("dress", "vest"):
    KEY = "Tops_01"; top, vt = cloth_mesh("Tops"); ground(top); WA = J["C_Spine"].z + .030; body = (ax < .135) | (zz < AZ - .10); sl = ~body; fr = c.y > .0; yy, xx = np.mgrid[0:f.shape[0], 0:f.shape[0]]; raw = P.load(P.find(s.tex, KEY)); L = P.lum(raw)
    if what == "dress":
        # рукав к кисти сужен: под наручи
        for i in vt:
            v = b.vertices[i]; q = abs(v.co.x)
            if q > EL and v.co.z > AZ - .12: nm = "R" if v.co.x > 0 else "L"; t = min(1, (q - EL) / (WR - EL)); ce = J[nm + "_LowerArm"].lerp(J[nm + "_Hand"], t); dy, dz = v.co.y - ce.y, v.co.z - ce.z; r = math.hypot(dy, dz); k = float(st(EL + .05, EL + .13, q)); rn = r + (min(r, .036 - .006 * t) - r) * k; v.co.y = ce.y + dy / max(r, 1e-6) * rn; v.co.z = ce.z + dz / max(r, 1e-6) * rn
        sh(on, B2D, B2, B2L); up = body & (zz > WA - .01); dn = body & ~up; sh(dn, AD, A, AL); yk = AZ - .055 + .012 * np.cos(ax * 50); bo = up & (zz < yk); sh(bo, AD, A, AL, .8); e = zz - yk; c.trim(np.where(body, e, 9), .0050); 
        pl = bo & fr & (ax < .024); sh(pl, B2D, B2, B2L, .5); c.trim(np.where(bo & fr, ax - .025, 9), .0042); 
        for z_ in np.arange(WA + .030, AZ - .070, .026): c.dot(0, z_, .0050)
        for q in (-.066, .066): d = c.x - q - .010 * np.cos((zz - WA) * 14); c.seam(d, bo); c.stitch(d - .004, zz, rgb("efd3a0"), bo)
        z0 = float(np.quantile(zz[(al > .5) & dn], .004)); h_ = np.where(dn, zz - z0, 9); bw = h_ < .064; sh(bw & (h_ < .058), B2D, B2, B2L, .8); c.trim(h_ - .060, .0050); c.trim(h_ - .004, .0060); c.trim(h_ - .074, .0022); m_ = ((c.ang * .16) % .040) - .020; w_ = h_ - .032; r_ = np.hypot(m_, w_); th = np.arctan2(m_, w_); c.over(A if W else AL * 0, bw * (1 - st(.0008, .0018, np.abs(r_ - .0105 - .0035 * np.cos(6 * th))))); c.over(GOLD, bw * (1 - st(.0030, .0040, r_))); m2 = np.abs(m_) - .020; c.over(GOLD, bw * (1 - st(.0022, .0032, np.abs(m2) + np.abs(w_))))
        ln = dn & fr & (ax > .050) & (ax < .056 + .3 * np.clip(WA - zz, 0, .3) * .18 + .002) ; c.trim(np.where(dn & fr, ax - .052 - .10 * np.clip(WA - zz, 0, .4), 9), .0042)
        cu = sl & (ax > WR - .055); sh(cu, AD, A, AL, .7); c.trim(np.where(sl, ax - WR + .056, 9), .0045); c.trim(np.where(sl, ax - UA - .085, 9), .0042); picture(top); belts(WA + .004)
    else:           # рубашка и вязаный жилет → дорожный жилет
        shirt = (P.lum(raw) > .30) | sl; shirt = gaussian_filter(shirt.astype(float), 2) > .5; sh(on, AD, A, AL, .9); f1 = f; f = np.clip((gaussian_filter(L, 1.5) - .72) * 3.2, -1, 1); sh(shirt, B2D, B2, B2L, .9); f = f1; ed = distance_transform_edt(~shirt) - .5; k = ~shirt & (al > .5); px = 1.9 * 2048 / f.shape[0] * .0003
        c.trim(ed * .00045 - .0040, .0050, k); c.stitch(ed * .00045 - .0100, c.x + zz, rgb("efd3a0"), k)
        for q in (-.060, .060): d = c.x - q - .010 * np.cos((zz - WA) * 14); c.seam(d, k & (zz < AZ - .07)); c.stitch(d - .004, zz, rgb("efd3a0"), k & (zz < AZ - .07))
        for z_ in np.arange(WA + .010, AZ - .105, .026):
            for q in (-.016, .016): c.dot(q, z_, .0046)
        c.seam(c.x, k & fr); z0 = float(np.quantile(zz[(al > .5) & (ax < .2)], .02)); h_ = np.where(ax < .2, zz - z0, 9); sh((h_ < .036) & k, AD * .7, A * .7, AL * .7); c.trim(h_ - .036, .0042, k); c.trim(h_ - .006, .0050, k); m_ = ((c.ang * .13) % .028) - .014; w_ = h_ - .021; c.over(GOLD, k * (h_ < .034) * (1 - st(.0008, .0016, np.abs(np.abs(m_) * .9 + np.abs(w_) - .0080)))); picture(top)
        ac = idx("Accessory"); ra = P.load(P.find(s.tex, "Accessory_01")); L2 = P.lum(ra); q = np.clip((L2 - np.quantile(L2, .05)) / (np.quantile(L2, .95) - np.quantile(L2, .05)), 0, 1); s.extra[b.materials[ac].name] = [np.dstack([mix(mix(AD, A, st(0, .5, q)), AL, st(.5, 1, q)), ra[..., 3]]), None]; belts(WA - .010)
elif what in ("loafers", "shoes"):
    i_ = idx("Shoes"); ra = P.load(P.find(s.tex, "Shoes_01")); L2 = P.lum(ra); a_ = ra[..., 3] > .5; q0, q1 = np.quantile(L2[a_], [.04, .97]); q = np.clip((L2 - q0) / (q1 - q0), 0, 1); h_, w_ = L2.shape; n_ = noise(h_, w_, 5, 5) * .05 + noise(h_, w_, .8, .8) * .025; o = mix(mix(LED, LE, st(0, .45, q)), LEL * 1.1, st(.45, 1, q)) * (1 + n_)[..., None]; c = B(h_, mats={i_}); z_ = c.z; o = mix(o, LED * .9, 1 - st(.016, .020, z_ - np.nanmin(z_))); s.extra[b.materials[i_].name] = [np.dstack([np.clip(o, 0, 1), ra[..., 3]]), np.dstack([np.zeros((h_, w_)), np.ones((h_, w_)) * .45, np.zeros((h_, w_))])]
