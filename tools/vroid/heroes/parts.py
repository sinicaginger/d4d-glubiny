# Вещи, общие для героев: сапоги, наручи, шарф, юбка, пола плаща, хвост, коса, уши.
from kit import *
import kit as K
def boots(top_k=.74, body="boot", cuff="cuff", strap="sling", straps=((.26, .020), (.52, .020), (.72, .016)), fat=.0, cuff_h=1.0, toe=None):
    J = s.J
    for sg, nm in ((-1, "L"), (1, "R")):
        kn, an = J[f"{nm}_LowerLeg"], J[f"{nm}_Foot"]; wl = one(f"{nm}_LowerLeg"); bot, top = Vector((an.x, an.y + .004, .055 + max(0, an.z - .092))), an.lerp(kn, top_k); n = 16
        pr = [(i / n * .86, .0075 + fat + .0035 * math.exp(-((i / n * .86 - .12) / .10) ** 2)) for i in range(n + 1)] + [(.875, .006 + fat)]; wr_ = lambda k, th: .0030 * math.sin(k * 62 + math.cos(th) * 2.0) * math.exp(-((k - .13) / .14) ** 2)
        lathe(body, s.leg[sg], bot, top, pr, lambda co, nm=nm: soft(co, 6, f"_{nm}_") if co.z < an.z + .04 else wl(co), n=32, extra=wr_, far=.095, mid=True)
        if cuff: cf = [(.84, .004), (.835, .012), (.845, .0165), (.90, .0175), (.96, .0195), (1., .021), (1.012, .018), (1.005, .010), (.97, .004)]; lathe(cuff, s.leg[sg], bot, top, [(1 - (1 - a) * cuff_h, b + fat) for a, b in cf], wl, n=32, far=.095, mid=True, extra=lambda k, th: .0016 * math.sin(3 * th + 1))
        L = (top - bot).length; axd = (top - bot).normalized()
        for k, wd in straps:
            c0 = bot.lerp(top, k); lathe(strap, s.leg[sg], c0 - axd * wd / 2, c0 + axd * wd / 2, [(q, o + .0075 + fat) for q, o in band(wd, .0045)], wl, n=30, far=.095, mid=True); od = (Y * .75 + X * (sg * .66)).normalized(); r = (ray(s.leg[sg], c0, od, .095) or .05) + .0150 + fat; buckle(c0 + od * r, od, Z.cross(od).normalized(), .026, .027, wl, .0024)
        # ступня: союзка поверх пальцев, рант и подошва
        shoe(sg, nm, toe or body)
def shoe(sg, nm, tl):
    J = s.J; an, tb, te = J[f"{nm}_Foot"], J[f"{nm}_ToeBase"], J[f"{nm}_ToeBase_end"]; g = s.__dict__.get('foot', 1.0); y0, y1 = an.y - .054 * g, te.y + s.__dict__.get('toe', .030) * g; n = 18; lift = max(0, an.z - .092); x0 = an.x; rows = []; sole = []
    def hw(t): return g * ((.0325 + .0125 * math.exp(-((t - .68) / .30) ** 2)) * (1 if t < .74 else max(.16, 1 - ((t - .74) / .26) ** 2.4) ** .5) - .014 * max(0, (.12 - t) / .12) ** 2)
    def ht(t): return .108 - (.062 - .02 * (g - 1)) * float(st(.22, .72, t)) - .026 * max(0, (t - .84) / .16) ** 2.6
    for i in range(n + 1):
        t = i / n; y = y0 + (y1 - y0) * t; xc = x0 + sg * .010 * float(st(.3, .8, t)); a, h = hw(t), ht(t) + lift; row = []
        for j in range(21): th = math.pi * (j / 20) ; row.append(Vector((xc + math.cos(th) * a * (1.0 if math.sin(th) > .2 else 1.02), y, .012 + (h - .012) * abs(math.sin(th)) ** .72)))
        rows.append(row)
    rows = [[Vector((x0, y0 - .003, .02 + .06 * math.sin(math.pi * j / 20))) for j in range(21)]] + rows + [[Vector((rows[-1][10].x, y1 + .004, .012 + .012 * math.sin(math.pi * j / 20))) for j in range(21)]]
    wf = lambda co: {f"J_Bip_{nm}_ToeBase": min(1.0, max(0.0, (co.y - tb.y + .03) / .05)), f"J_Bip_{nm}_Foot": 1 - min(1.0, max(0.0, (co.y - tb.y + .03) / .05))}
    grid(rows, tl, wf, uvs=lambda v, u: (u, .30 + .62 * v)); out = []
    for off, z in ((0, .017), (.0042, .015), (.0050, .008), (.0040, 0.0), (-.010, 0.0)):
        r = []
        for i in range(40):
            q = i / 40 * 2; back = q > 1; t = q if not back else 2 - q; y = y0 + (y1 - y0) * t; xc = x0 + sg * .010 * float(st(.3, .8, t)); r.append(Vector((xc + (-1 if back else 1) * (max(hw(t), .010) + off), y + (off if t > .93 else (-off if t < .07 else 0)), z)))
        out.append(r)
    grid(out, tile("sole", .55, .030, sole_t), wf, closed=True)
def sole_t(w, h, p): t = T(w, h, p, rgb("3a241c")); t.leather(.8); a = t.v / t.H; t.over(rgb("d9a468"), (np.abs(a - .62) < .07) * .8); t.mul(1.1 - .4 * a); return t.out()
def bracers(k0=.42, k1=1.0, body="bracer", strap="sling", flare=.010, plate=None, straps=(.30, .68), fat=0.0, elbow=None):
    J = s.J
    for sg, nm in ((-1, "L"), (1, "R")):
        el, wr = J[f"{nm}_LowerArm"], J[f"{nm}_Hand"]; wa = one(f"{nm}_LowerArm"); b0, b1 = el.lerp(wr, k0), el.lerp(wr, k1); n = 9; t = s.leg[sg]; ex = lambda k, th: flare * (1 - k) ** 1.5
        pr = [(0, -.004), (0, .009), (.05, .0115), (.11, .0085), (.16, .0060)] + [(.16 + .68 * i / n, .0045) for i in range(1, n)] + [(.86, .0055), (.92, .0095), (.99, .0105), (1, .007), (1, -.004)]; lathe(body, t, b0, b1, [(a, b + fat) for a, b in pr], wa, n=32, up=Z, extra=ex, far=.12); axd = (b1 - b0).normalized()
        for k in straps:
            c0 = b0.lerp(b1, k); wd = .016; lathe(strap, t, c0 - axd * wd / 2, c0 + axd * wd / 2, [(q, o + .0055 + fat + ex(k, 0)) for q, o in band(wd, .0035)], wa, n=28, up=Z, far=.12); od = (Y * .55 + Z * .83).normalized(); r = (ray(t, c0, od, .12) or .03) + .013 + fat + ex(k, 0); ring("gold", c0 + od * r, axd, od.cross(axd), .022, .020, .0021, wa, 5)
        def scale(a0, a1, hw0, lift, tl, bone, tip=.0):      # пластина-лепесток вдоль руки сверху
            pts = []
            for i in range(13):
                v = i / 12; row = []; hw = hw0 * (math.sin(math.pi * min(.5 + v * .62, 1.0)) ** .8 if tip else 1 - .5 * abs(v * 2 - 1) ** 3); c0 = el.lerp(wr, a0 + (a1 - a0) * v)
                for j in range(11): u = j / 10 * 2 - 1; ang = u * max(hw, .001) / .036; od = Z * math.cos(ang) - Y * math.sin(ang); r = (ray(t, c0, od, .12) or .034) + lift - .005 * abs(u) ** 6 + (.012 * (1 - v) if not tip else .014 * v * v + .003 * (1 - u * u)); row.append(c0 + od * r)
                pts.append(row)
            grid(pts, tl, one(bone), flip=(sg < 0))
        if plate: scale(k0 + .12 * (1 - k0), k0 + .82 * (1 - k0), .017, .0125 + fat, plate, f"{nm}_LowerArm")
        if elbow:       # налокотник: две накладки, крупная и поменьше
            c0 = el.lerp(wr, k0 + .06); od = (Z * .93 - Y * .36).normalized(); tz = od.cross(axd).normalized()
            for q, (rw, rl, h, dx) in enumerate(((.040, .052, .012, .0), (.028, .036, .021, .012))):
                rows = []
                for i in range(11):
                    v = i / 10; row = []
                    for j in range(28): a = 2 * math.pi * j / 28; pet = 1 + .10 * math.cos(a * 4); r = v * pet; pp = c0 + axd * (dx - .006 + math.cos(a) * r * rl) + tz * (math.sin(a) * r * rw); bulge = .044 + flare + fat + h - .030 * v ** 2.2 * abs(math.sin(a)) ** 1.5 - .010 * v ** 3; row.append(pp + od * bulge)
                    rows.append(row)
                grid(rows, elbow, wa, closed=True)
def crease(x): return 1 - abs(math.sin(x)) ** .7
def scarf(tl, z=None, sz=1.0, tails=((.022, .048, .36, "A", .070, .092, 0.), (-.018, -.040, .27, "B", .066, .086, 1.7)), tail_tile=None, yc=-.010, big=1.0):
    J = s.J; z = z or J["C_Neck"].z; wn = lambda co: {"J_Bip_C_UpperChest": .75, "J_Bip_C_Neck": .25}
    def wrap(cz0, dip, R0, R1, tr0, ph, tw):
        rows = []; nu, nv = 120, 26
        for i in range(nv + 1):
            v = 2 * math.pi * i / nv; row = []
            for j in range(nu):
                u = 2 * math.pi * j / nu; f = math.cos(u); cz = cz0 - dip * f - .004 * math.cos(2 * u + ph); Rr = (R0 + R1 * f + .012 * abs(math.sin(u))) * sz; tr = (tr0 + .004 * f + .003 * math.sin(3 * u + ph)) * big; k = v * 2 + tw * math.sin(u + ph) + u + ph
                fold = -.0062 * crease(k) - .0045 * crease(v * 1.5 - u * 2 + ph * 2) + .0025 * math.sin(7 * u + 2 * v + ph); r = tr + fold + .004; row.append(Vector((math.sin(u) * (Rr + math.cos(v) * r), yc + math.cos(u) * (Rr * .94 + math.cos(v) * r), cz + math.sin(v) * r * 1.10)))
            rows.append(row)
        grid(rows, tl, wn, closed=True, flip=True)
    wrap(z - .014, .024, .088, .016, .026, .4, 1.3); wrap(z + .024 * big, .016, .074, .012, .022, 2.1, -1.1); ty = yc - .095 * sz
    for x0, x1, L, nm, w0, w1, ph in tails: ribbon("Scarf" + nm, tail_tile, [Vector((x0 + (x1 - x0) * q, ty - .030 * math.sin(min(q * 2.2, 1.57)) - .012 * q, z + .003 - L * q)) for q in (0, .28, .56, .84, 1.)], w0, w1, X, "C_UpperChest", ph, stiff=.35)
def ribbon(name, tl, pts, w0, w1, side, parent, ph=0., stiff=.35, grav=.12, wave=.006, n=17, m=9, thick=.0024, first=.28):
    w = chain(name, pts, parent, stiff, grav, .45, .02); path = spline(pts, n); rows = []; top = pts[0]; ln = [0.]
    for i in range(1, n): ln.append(ln[-1] + (path[i] - path[i - 1]).length)
    for i, p in enumerate(path):
        k = ln[i] / ln[-1]; d = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized(); o = side.cross(d).normalized(); hw = (w0 + (w1 - w0) * k) / 2; rows.append([p + side * (u * hw) + o * (wave * math.sin(u * 4.5 + ph + k * 3) * (.4 + k)) for u in np.linspace(-1, 1, m)])
    P_ = [tuple(p) for p in path]
    def wf(co): i = min(range(n), key=lambda q: (path[q] - co).length); return w(ln[i] / ln[-1])
    sheet(tl, rows, wf, thick)
def skirt(tl, z0, z1, r0, r1, wfn=None, pleat=0, amp=.010, a0=-math.pi, a1=math.pi, n=96, m=14, yy=.006, tree=None, curve=1.4, hem=None, thick=.0024, ease=.004, leg=.75):
    # юбка или пола: от пояса z0 до низа z1; pleat — число складок; hem(a) — на сколько ниже край
    J = s.J; rows = []; tree = tree or s.all; full = abs(a1 - a0 - 2 * math.pi) < .01; A = np.linspace(a0, a1, n); top = np.array([ray(tree, Vector((0, yy, z0)), Vector((math.sin(a), math.cos(a), 0))) or .11 for a in A]); top = smooth_ring(top, 4) if full else gaussian_filter1d(top, 2)
    hipr = np.array([max((ray(tree, Vector((0, yy, z)), Vector((math.sin(a), math.cos(a), 0))) or 0) for z in np.linspace(z0, max(z0 - .16, J["R_UpperLeg"].z - .04), 5)) for a in A]); hipr = smooth_ring(hipr, 5) if full else gaussian_filter1d(hipr, 3)
    for i in range(m):
        t = i / (m - 1); row = []
        for j, a in enumerate(A):
            zb = z1 - (hem(a) if hem else 0); z = z0 + (zb - z0) * t; k = t ** (1 / curve); el = 1.0 - .10 * abs(math.sin(a)) * 0; r = top[j] + ease + r0 * float(st(0, .3, t)) + (r1 - 0) * k; hz = (z0 - z) / max(z0 - (J["R_UpperLeg"].z - .04), .05); r = max(r, (top[j] + (hipr[j] - top[j]) * min(1, hz * 1.2)) + ease)
            if pleat: q = (a / (2 * math.pi) * pleat) % 1; f = (q if q < .82 else (1 - q) / .18 * .82) / .82 - .5; r += amp * f * (0.35 + .9 * t)
            row.append(Vector((math.sin(a) * r, yy + math.cos(a) * r, z)))
        rows.append(row)
    def wf(co):
        t = min(1, max(0, (z0 - co.z) / (z0 - z1))); w = float(st(.12, .9, t)) * leg; b = min(1, max(0, .5 + co.x / .09)); return {"J_Bip_C_Hips": 1 - w, "J_Bip_R_UpperLeg": w * b, "J_Bip_L_UpperLeg": w * (1 - b)}
    if full: rows = [r[:-1] + [r[0].copy()] for r in rows]
    sheet(tl, rows, wfn or wf, thick, flip=True)
def braid(tl, name, pts, w, parent="C_Head", turns=9, stiff=.5, bind="cord", tuft=.10, var=0, w1=None):
    # коса: три пряди переплетены; снизу завязка и кисть
    wf = chain(name, pts, parent, stiff, .12, .45, .018); path = spline(pts, turns * 9 + 1); n = len(path); w1 = w1 or w * .62
    for q in range(3):
        rows = []; pr = []
        for i, p in enumerate(path):
            t = i / (n - 1); d = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized(); o = (Y * (1 if p.y > 0 else 1)); o = (o - d * o.dot(d)).normalized(); e = d.cross(o); a = 2 * math.pi * (t * turns / 1.5 + q / 3); ww = w + (w1 - w) * t; pr.append((p + e * (math.sin(a) * ww * .30) + o * (math.sin(2 * a) * ww * .17), d, e, o, ww, math.cos(a)))
        lock_tube([x[0] for x in pr], [x[4] * .30 for x in pr], lambda co, t: wf(t), var + q)
    e = path[-1]; d = (path[-1] - path[-4]).normalized(); wt = lambda co: wf(.99); 
    if bind: tube(bind, [e - d * .012, e - d * .006, e + d * .006, e + d * .010], [w1 * .30, w1 * .42, w1 * .42, w1 * .30], wt, n=12, up=Y)
    for k in range(5): a = 2 * math.pi * k / 5; v = X * math.cos(a) + Y * math.sin(a); lock([e, e + d * tuft * .45 + v * w1 * .35, e + d * tuft + v * w1 * .10], w1 * .60, .5, up=lambda p, v=v: v, wfn=lambda co, t: wf(1.), var=var + k, n=8, m=5, root=.6)
def lock_tube(path, rad, wfn, var, m=9):       # круглая прядь (для кос)
    n = len(path); base_n = len(getattr(s, "HV", [])); 
    if not hasattr(s, "HV"): s.HV, s.HF, s.HU, s.HW = [], [], [], []
    v0 = (var % 4) / 4; base = len(s.HV)
    for i, p in enumerate(path):
        t = i / (n - 1); d = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized(); e = d.cross(Y); e = e.normalized() if e.length > .1 else X; o = e.cross(d)
        for j in range(m): a = 2 * math.pi * j / m; s.HV.append(p + e * (math.cos(a) * rad[i] * 1.15) + o * (math.sin(a) * rad[i])); s.HW.append(wfn(p, t))
    rep = max(1, n // 14)
    for i in range(n - 1):
        for j in range(m):
            f = lambda i_: 0.72 - .50 * abs(((i_ / (n - 1)) * rep) % 2 - 1); s.HF.append([base + i * m + j, base + i * m + (j + 1) % m, base + (i + 1) * m + (j + 1) % m, base + (i + 1) * m + j]); s.HU.append([(v0 + .02 + .21 * (b / m), f(a)) for a, b in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))])
