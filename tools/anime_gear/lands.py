# Вещи, которые есть только в одной земле: янтарь, топи, лиловые поля, пустоши (config/loot, only_here). Правила те же, что в weapons.py и clothes.py.
import numpy as np
import clothes as C, things as H
from clothes import fab, hem, fluff, flower, coat, strip, sleeve, cuffring, collar, beltw, ringat, at, lay, lump, bootbase, sole, BODY, MID, HND, RS, pi, TW
from weapons import new as wnew, done as wdone, sp, lathe, ring, rod, bl, wd, bladep, ice, glow, spike, wrap, grain, bow, bowgrip, ring_at, B
from kit import *
V = lambda *p: np.array(p, float)

# ───── ЯНТАРНЫЙ ЛЕС ─────
def resin(w, h, p):      # смола: густая, с искрами и пузырьками
    t = T(w, h, p, rgb("f5951c")); t.over(rgb("b04f08"), .55 * st(.2, 1.8, noise(h, w, 16, 9))); t.over(rgb("ffd264"), .70 * st(.5, 1.9, noise(h, w, 10, 12))); r = RS(3)
    for _ in range(16): d = np.hypot(t.u - r.rand() * t.W, t.v - r.rand() * t.H); q = .6 + 1.2 * r.rand(); t.over(rgb("fff4c8"), .8 * (1 - st(q - .4, q + .3, d)))
    t.m[..., 0] = .95; return t.out()
def lt_smol_luk():      # лук, облитый смолой: в потёках застыли искры
    k = wnew("lt_smol_luk"); k.tile("glowr", .06, .06, resin); k.tile("bark", .12, .05, fab("5a3626", "leather", grain, lite="a8744a")); P_ = bow(k, .37, .130, .0150, "bark", rec=.08, tip=False); i = np.arange(len(P_))
    for c, w, r in ((9, 5, .0215), (34, 6, .0225), (42, 2.5, .016), (2, 2.5, .016)):      # натёки на плечах
        j = np.linspace(max(c - w, 0), min(c + w, len(P_) - 1), 16); Q = np.stack([np.interp(j, i, P_[:, n]) for n in range(3)], 1); k.tube(B, Q, r * np.sin(np.linspace(.25, pi - .25, 16)) ** .6, "glowr", n=10)
    for c, L in ((7, .050), (12, .034), (31, .060), (36, .042), (39, .030)): p = P_[c]; q = np.linspace(0, 1, 9); k.tube(B, p + np.stack([q * 0 - .004, -.008 - L * q, q * 0 + .006], 1), .0062 * (1 - q) ** .6 + .0018 + .0050 * np.exp(-((q - .93) / .10) ** 2), "glowr", n=8)
    s = P_[22] + V(-.016, .060, 0); k.blob(B, s, (.014, .020, .014), "glowr"); k.blob(B, s + V(-.004, 0, .010), (.004, .007, .004), "woodd"); bowgrip(k, .0185, "gripb", .045); wdone(k)
def fluffy(w, h, p):      # янтарь, внутри пушинка одуванчика
    t = T(w, h, p, rgb("ffa52a")); x, y = (t.u / t.W - .25) * TW, (t.v / t.H - .5) * pi; x = (x + pi) % TW - pi; r = np.hypot(x * .9, y); a = np.arctan2(y, x); t.c = mix(rgb("ffcf5a"), rgb("c8620e"), st(.2, 1.5, r)); t.mul(1 + .03 * noise(t.h, t.w, 14, 14)); t.over(rgb("fff3c4"), .5 * np.exp(-(r / .55) ** 2))
    for n, R_, c in ((22, .74, .95), (14, .46, .8)): s = np.abs(((a / TW * n) % 1) - .5) / n * TW * r; t.over(rgb("fffdf2"), c * (1 - st(.006, .020, s)) * (r < R_) * (r > .08)); d = np.hypot(r - R_, s); t.over(rgb("ffffff"), 1 - st(.030, .055, d))
    t.over(rgb("6b3a12"), 1 - st(.06, .09, r)); t.over(rgb("ffffff"), .85 * (1 - st(.10, .16, np.hypot(x + .62, (y + .72) * 1.5)))); t.m[..., 0] = .95; return t.out()
def lt_yantar():
    k = wnew("lt_yantar", 2400); H.cord(k, "rope", .0034, link=False); k.tile("glowy", .20, .10, fluffy); k.blob(B, (0, -.048, 0), (.034, .040, .019), "glowy", n=22, m=44, p=.96); k.tile("wr", .10, .05, wrap("7a5230", "d8b070", 5))
    k.tube(B, sp([(.0, -.004, .006), (-.014, -.016, .019), (-.034, -.040, .004), (-.024, -.072, .008)], 20), np.linspace(.0042, .0016, 20), "wood", n=7); k.tube(B, sp([(.002, -.004, .006), (.018, -.018, .016), (.033, -.038, .003), (.030, -.060, .006)], 20), np.linspace(.0042, .0014, 20), "wood", n=7); k.blob(B, (0, -.004, .002), (.010, .008, .009), "wr")
    lf = k.tile("lf", .03, .05, fab("8fb34a", deco=lambda t: t.over(rgb("e6f2b0"), 1 - st(.3, .9, np.abs(t.u - t.W / 2))), fold=.4)); H.leaf(k, (.006, .0, .008), (.8, .15, .25), .030, .010, lf); H.leaf(k, (-.006, -.002, .008), (-.8, .25, .25), .024, .008, lf); H.end(k)

# ───── ТОПИ ─────
def weed(t):      # тина: нити, ряска, капли
    a = noise(t.h, t.w, 46, 3.2); b = noise(t.h, t.w, 30, 1.6); t.over(rgb("26401f"), .55 * st(.2, 1.6, a)); t.over(rgb("9db84e"), .55 * st(.7, 1.9, b)); r = RS(7); n = int(t.W * t.H / 420)
    for _ in range(n): x, y, s = r.rand() * t.W, t.H * r.rand() ** .7, r.choice([1.8, 2.5, 3.4]); d = np.hypot((t.u - x), (t.v - y) * 1.15); t.over(rgb("3c5a22"), .6 * (1 - st(s, s + 1.3, d))); t.over(rgb("a8cf52"), 1 - st(s - .7, s, d)); t.over(rgb("dcf08a"), .8 * (1 - st(.3, .9, np.hypot(t.u - x + s * .3, t.v - y + s * .3))))
def lt_tina():
    k = C.new("lt_tina", 2048); k.ppm = 1200; k.tile("fur", .06, .16, fab("6f9140", "fur", dark="2e4a22", lite="c4dc76")); k.tile("w", .90, .26, fab("5b7a38", deco=weed, fold=.8, dark="2c4426", lite="a4bf5a")); k.tile("b", .46, .74, fab("4f6e36", deco=weed, fold=1.2, dark="26401f", lite="98b454")); k.tile("st", .03, .20, fab("4a6a30", deco=lambda t: (t.over(rgb("b4d060"), .8 * (1 - st(.5, 1.2, np.abs(t.u - t.W / 2)))), t.mul(1.15 - .35 * t.v / t.H)), fold=.5)); k.tile("in", .1, .1, fab("3a3426"))
    a = np.linspace(-pi, pi, 72, endpoint=False); R = []; J = lump((16, 72), 11, 1.6, 2.2)
    for i, v in enumerate(np.linspace(0, 1, 16)):
        y = 1.296 - .25 * v + .020 * v * np.cos(a * 9) + .014 * v * np.cos(a * 4 + 1); w2 = .076 + .136 * st(0, .8, v) ** .8 + .012 * v; f2 = .062 + .100 * v ** .6; b2 = .062 + .078 * v ** .55; q = np.stack([w2 * np.sin(a), y, np.where(np.cos(a) > 0, f2, b2) * np.cos(a) - .006], 1); q[:, [0, 2]] *= (1 + .034 * v * np.cos(a * 9) + .05 * v * J[i])[:, None]; R.append(q)
    A = lay(R); k.shell("cape", A, "w", (0, 1.15, 0), .003, True, 0, "", inner="in", trim="w"); b = np.linspace(.20, TW - .20, 46); fluff(k, "cape", at(1.300 - .034 * np.exp(-((np.minimum(b, TW - b) - .2) / .5) ** 2), b, .024), .024, closed=False, n=12)
    Bk = np.array([[at(y + .03 * v * np.cos(u * 11), pi + u * (.95 + .28 * v), .026 + .10 * v ** 1.2 + .012 * v * np.cos(u * 9)) for u in np.linspace(-1, 1, 34)] for v, y in ((v, 1.22 - .74 * v) for v in np.linspace(0, 1, 24))]); k.shell("coat", Bk, "b", (0, .9, .1), .003, trim="b", inner="in")
    def strand(node, p, out, L, w, r):      # висячая водоросль
        out = nz(out * V(1, 0, 1)); S = np.cross((0, 1, 0), out); v = np.linspace(1, 0, 9); k.grid(node, np.array([[p + V(0, -L * x, 0) + out * (.006 + .018 * np.sin(x * 4 + r)) * (x > 0) + S * (u * w * (1 - x ** 2.2) ** .7 + .010 * np.sin(x * 6 + r) * x) + out * .003 * (1 - u * u) for u in (-1, 0, 1)] for x in v]), "st", p - out * 9)
    r = RS(5)
    for j in range(0, 72, 2): strand("cape", A[-1][j] + V(0, .006, 0), A[-1][j] - V(0, 1.05, 0), .045 + .065 * r.rand(), .0075 + .004 * r.rand(), r.rand() * 6)
    for u in range(1, 33, 1): p = Bk[-1][u]; strand("coat", p + V(0, .006, 0), p - V(0, 0, .1), .05 + .09 * r.rand(), .0085 + .004 * r.rand(), r.rand() * 6)
    for u, v in ((6, 9), (14, 13), (22, 8), (27, 14), (11, 18), (19, 18)): p = Bk[v][u]; strand("coat", p, p - V(0, 0, .1), .10, .010, u * 1.0)
    # кувшинка-застёжка и улитка на плече
    k.tile("pet", .03, .03, fab("fff4f8", fold=.3)); q = A[5][36] + V(0, 0, .003); flower(k, "cape", q + V(0, 0, .004), (0, .15, 1), .030, "pet", "gold", 8); flower(k, "cape", q + V(0, 0, .009), (0, .15, 1), .019, "pet", "gold", 6); k.blob("cape", q + V(0, -.004, -.001), (.036, .030, .004), k.tile("pad", .05, .05, fab("6fa03c", "rubber")))
    s = A[6][np.argmin(np.abs(a - 1.50))] + V(.002, .027, 0); sh = k.tile("sh", .05, .05, fab("c98a4e", "rubber", lambda t: t.mul(.8 + .35 * np.abs(np.sin(t.v * .32))))); bd = k.tile("bd", .03, .03, fab("e6d2a0", "rubber")); q = np.linspace(0, 1, 34); aa = q * 9.5; rr = .021 * (1 - q) ** .8; k.tube("cape", s + np.stack([.006 * q, .010 + np.sin(aa) * rr, np.cos(aa) * rr - .004], 1), .0125 * (1 - q * .75), sh, n=8); k.tube("cape", s + np.array([(0, -.010, -.034), (0, -.011, 0), (0, -.008, .030), (0, .006, .042)]), [.002, .010, .009, .0065], bd, n=8); [k.tube("cape", s + np.array([(x, .008, .042), (x * 2.4, .026, .050)]), [.0022, .0026], bd, n=5) for x in (.004, -.004)]; C.done(k)
def lt_piyavka():      # клинок — пиявка, держится за гарду присоской
    k = wnew("lt_piyavka", 2200); k.tile("b", .05, .30, lambda w, h, p: (lambda t: (t.mul(1 - .25 * np.abs(np.sin(t.v * .30)) ** 6), t.over(rgb("e8a04a"), 1 - st(1.0, 1.7, np.abs(np.abs(t.u - t.W / 2) - t.W * .17 - .8 * np.sin(t.v * .3)))), t.over(rgb("f4d8c8"), st(.40, .44, np.abs(t.u / t.W - .5))), t.over(rgb("ff8a9a"), .5 * (1 - st(.02, .06, np.abs(t.u / t.W - .5)))), t.m.__setitem__((Ellipsis, 0), .95), t.out())[-1])(T(w, h, p, rgb("7a2036")))); q = np.linspace(0, 1, 34)
    bl(k, np.stack([.016 * np.sin(q * 5.2) * (1 - .3 * q), .066 + .30 * q], 1), wd(34, (0, .017), (.12, .023), (.45, .0255), (.78, .017), (.94, .007), (1, .0002)), "b", .0105); lathe(k, [(-.052, .0125), (-.018, .0145), (.020, .0140), (.060, .0135)], "gr", flat=.85, smooth=10) if k.tile("gr", .09, .13, wrap("2f4a44", "a8c86a")) else 0
    sk = k.tile("sk", .05, .05, fab("a83a50", "rubber", lite="ffb0b4")); H.tor(k, (0, .060, 0), .0225, .0085, sk, (0, 1, 0), 26, flat=.9); [spike(k, (np.cos(a) * .024, .060, np.sin(a) * .020), (np.cos(a) * .6, .9, np.sin(a) * .6), .016, .0042, "cream") for a in np.arange(7) * TW / 7]; H.tor(k, (0, -.060, 0), .0135, .0060, sk, (0, 1, 0), 20); k.tile("glowd", .03, .03, glow("ff4a68", "ffd0d8")); k.blob(B, (0, -.068, 0), (.0105, .0110, .0105), "glowd"); wdone(k)
def tina_kochka():      # во что превращается герой в плаще: кочка с камышом, в метрах
    k = wnew("tina_kochka", 420); r = RS(12); k.tile("m", .9, .6, fab("5f8038", deco=weed, dark="2c4426", lite="a8c460")); rd = k.tile("rd", .05, .5, fab("7fa23e", deco=lambda t: (t.over(rgb("d2e07a"), .8 * (1 - st(1.5, 4, np.abs(t.u - t.W / 2)))), t.c.__imul__((1.1 - .45 * t.v / t.H)[..., None])), fold=.4)); ct = k.tile("ct", .2, .2, fab("7a4826", "fur", dark="4a2a18", lite="a86a3a")); J = lump((9, 40), 4, 1, 2); a = np.linspace(0, TW, 40, endpoint=False)
    k.grid(B, np.array([np.stack([np.cos(a) * R * (1 + .16 * J[i]), np.full(40, y) + .03 * J[i], np.sin(a) * R * (1 + .16 * J[i])], 1) for i, (R, y) in enumerate(((.001, .30), (.20, .295), (.36, .26), (.50, .20), (.60, .13), (.67, .06), (.70, .0), (.71, -.08), (.71, -.20)))]), "m", (0, -.3, 0), True)
    def reed(p, L, w, ln, dr):
        S = V(np.cos(dr), 0, np.sin(dr)); D = V(-np.sin(dr), 0, np.cos(dr)); v = np.linspace(1, 0, 12); k.grid(B, np.array([[p + V(0, L * x * (1 - .10 * ln * x), 0) + D * ln * L * x ** 2.2 + S * u * w * (1 - x ** 3) ** .8 + D * w * .5 * (1 - u * u) for u in (-1, 0, 1)] for x in v]), rd, p - D * 9); k.grid(B, np.array([[p + V(0, L * x * (1 - .10 * ln * x), 0) + D * ln * L * x ** 2.2 + S * u * w * (1 - x ** 3) ** .8 + D * (w * .5 * (1 - u * u) - .004) for u in (-1, 0, 1)] for x in v]), rd, p + D * 9)
    for i in range(120): an = i * 2.4; R = .28 + .34 * ((i * .618) % 1); reed(V(np.cos(an) * R, .12, np.sin(an) * R), 1.05 + .80 * r.rand(), .026 + .014 * r.rand(), .10 + .34 * r.rand(), an - pi / 2 + .5 * (r.rand() - .5))
    for i in range(9): an = i * TW / 9 + .3 * r.rand(); R = .34 + .2 * r.rand(); L = 1.35 + .45 * r.rand(); b = V(np.cos(an) * R, .12, np.sin(an) * R); o = V(np.cos(an), 0, np.sin(an)) * .10; P_ = sp([b, b + o * .4 + V(0, L * .5, 0), b + o + V(0, L, 0)], 12); k.tube(B, P_, np.linspace(.011, .008, 12), rd, n=6); d = nz(P_[-1] - P_[-2]); k.tube(B, P_[-1] + np.outer(np.linspace(-.02, .19, 9), d), .030 * np.sin(np.linspace(.35, pi - .35, 9)) ** .4, ct, n=9); k.tube(B, P_[-1] + np.outer(np.linspace(.18, .27, 4), d), np.linspace(.006, .001, 4), rd, n=5)
    k.tile("pet", .1, .1, fab("fff0f6", fold=.3)); k.tile("pad", .2, .2, fab("78a840", "rubber"))
    for an, R in ((.9, .60), (3.4, .64)): c = V(np.cos(an) * R, .13, np.sin(an) * R); k.blob(B, c, (.15, .012, .13), "pad"); flower(k, B, c + V(0, .02, 0), (0, 1, .1), .085, "pet", "gold", 8)
    wdone(k, .25)

# ───── ЛИЛОВЫЕ ПОЛЯ ─────
def lt_son_kosa():      # лезвие — молодой месяц, на древке спят цветы
    k = wnew("lt_son_kosa"); k.tile("b", .09, .52, bladep("b9a6ee", edge=-1, ew=.30, lite="fff8ff", dark="6a4fb0")); k.tile("pw", .10, .06, fab("8a6ab0", "leather", grain, lite="d8c0f0", dark="4a3470")); P_ = sp([(.030, -.44, 0), (.010, -.20, 0), (0, .05, 0), (.014, .30, 0), (.004, .50, 0)], 28); k.tube(B, P_, .0135, "pw", n=10); lathe(k, [(-.075, .0150), (0, .0165), (.075, .0155)], "gr", smooth=8) if k.tile("gr", .09, .13, wrap("4a3470", "f0c8f4")) else 0; [ring(k, y, .0160, .0034, "silver") for y in (-.075, .075)]; spike(k, (.030, -.43, 0), (.12, -1, 0), .05, .0125, "silver")
    q = np.linspace(0, 1, 40); a = -.35 + q * 3.1; bl(k, np.stack([-.205 + np.cos(a) * .215, .420 + np.sin(a) * .165], 1), np.stack([wd(40, (0, .0002), (.10, .016), (.45, .046), (.85, .020), (1, .0002)), wd(40, (0, .0002), (.2, .012), (.6, .013), (1, .0002))], 1), "b", .0062, -1); k.tile("glowm", .04, .04, glow("c99aff", "fff4ff")); k.blob(B, (.004, .498, 0), (.023, .027, .019), "silver", p=.75); k.blob(B, (.004, .498, 0), (.0115, .013, .0240), "glowm")
    k.tube(B, sp([(-.205, .420 + .115, 0), (-.215, .46, 0), (-.205, .42, 0)], 8), .0018, "silver", n=5); q = np.arange(10) * TW / 10; [bl(k, np.array([(-.205, .395), (-.205 + np.sin(a) * L, .395 + np.cos(a) * L)]), (.0062, .0003), "glowm", .004, nu=5) for a, L in zip(q, [.028, .012] * 5)]      # звёздочка внутри месяца
    k.tile("p1", .03, .03, fab("c48af0", fold=.3)); k.tile("p2", .03, .03, fab("f0b0e8", fold=.3)); lf = k.tile("lf", .03, .06, fab("7f9a6a", deco=lambda t: t.over(rgb("dcecc0"), 1 - st(.4, 1.0, np.abs(t.u - t.W / 2))), fold=.4)); i = np.linspace(0, 1, 60); Y = .12 + .34 * i; X = np.interp(Y, P_[:, 1], P_[:, 0]); k.tube(B, np.stack([X + np.cos(i * 15) * .0165, Y, np.sin(i * 15) * .0165], 1), .0030, lf, n=5)
    for y, a, c, r in ((.17, .4, "p1", .026), (.25, 2.2, "p2", .022), (.33, .9, "p1", .030), (.41, 2.7, "p2", .026), (.455, .7, "p2", .020)): x = np.interp(y, P_[:, 1], P_[:, 0]); n = V(np.cos(a), .2, abs(np.sin(a)) + .4); flower(k, B, V(x, y, 0) + nz(n) * .019, n, r, c); H.leaf(k, (x, y - .012, .010), n * V(1, -.6, 1), .040, .012, lf)
    wdone(k)
def moth(w, h, p):      # крыло мотылька: u поперёк, v от корня к краю (верх плитки — край)
    t = T(w, h, p, rgb("f4e6ff")); y = 1 - t.v / t.H; x = t.u / t.W * 2 - 1; t.c = mix(rgb("fff2fb"), rgb("a67be0"), st(.25, 1, y)); t.over(rgb("5c3a9c"), .9 * st(.86, .93, y + .05 * np.abs(np.sin(x * 9)))); t.over(rgb("ffe9a8"), .9 * (1 - st(.012, .03, np.abs(y - .80 - .02 * np.sin(x * 12))))); [t.over(rgb("7a54b8"), .45 * (1 - st(.02, .05, np.abs(x - q * y)))) for q in (-.8, -.4, 0, .4, .8)]
    r = np.hypot(x * .62, (y - .56) * 1.5); [t.over(rgb(c), 1 - st(R, R + .03, r)) for R, c in ((.27, "5c3a9c"), (.21, "ffd98a"), (.14, "3a2468"))]; t.over(rgb("ffffff"), 1 - st(.04, .07, np.hypot(x * .62 + .05, (y - .60) * 1.5))); t.m[..., 0] = .3; return t.out()
def lt_motylek():
    k, A = bootbase("lt_motylek", "7a5aa8", "suede", top=.37, tip=.016, toelen=.006, deco=lambda t: None, dy=lambda a: .018 * np.cos(a)); sole(k, "sole", .012, tip=.016, toelen=.006); k.tile("fur", .06, .16, fab("fbeefa", "fur", dark="c8aede", lite="ffffff")); fluff(k, "boot.L", A[0], .019, "fur"); fluff(k, "boot.L", ringb(.150, .008), .010, "fur"); k.tile("wg", .12, .15, moth); r0 = V(.088, .235, -.055)
    for an, L, W in ((58, .185, .068), (-12, .125, .050)):      # верхнее и нижнее крыло
        an = np.radians(an); D = nz(V(.55, np.sin(an), -np.cos(an))); U = nz(np.cross((1, 0, 0), D)); N_ = nz(np.cross(D, U)); G = np.array([[r0 + D * L * v * (1 - .16 * u * u) + U * (u * W * np.sin(min(1, v * .80 + .06) * pi * .78) ** .75) + N_ * (.010 * np.sin(v * pi) * (1 - u * u)) for u in np.linspace(-1, 1, 11)] for v in np.linspace(1, 0, 14)])
        k.grid("boot.L", G, "wg", r0 - N_ * 9); k.grid("boot.L", G - N_ * .0022, "wg", r0 + N_ * 9)
    k.blob("boot.L", r0 + V(.002, -.006, .004), (.012, .026, .013), "fur"); k.tile("glowm", .03, .03, glow("ffd070", "fffbe0")); k.blob("boot.L", r0 + V(.010, .004, .006), (.007, .009, .008), "glowm"); [k.tube("boot.L", sp([r0 + V(.004, .018, .008), r0 + V(.016, .044, .022 + z), r0 + V(.026, .050, .040 + z)], 9), np.linspace(.0022, .0016, 9), "gold", n=5) for z in (0, .016)]; k.mirror(0); C.done(k)
def ringb(y, off, n=30): a = np.linspace(-pi, pi, n, endpoint=False); cx, r, zf, zb = C.SHAFT(y); return np.stack([cx + (r + off) * np.sin(a), np.full(n, y), (zf + zb) / 2 + ((zf - zb) / 2 + off) * np.cos(a)], 1)

# ───── ПУСТОШИ ─────
def cosmos(seed, n=900):
    def f(t):      # ночь без дна: туманность, звёзды, понизу рваный свет
        r = RS(seed); a = noise(t.h, t.w, 60, 60); b = noise(t.h, t.w, 26, 40); t.over(rgb("4a2c8a"), .60 * st(.1, 1.7, a)); t.over(rgb("1f6a9a"), .45 * st(.5, 1.9, b)); t.over(rgb("c45ac8"), .35 * st(1.1, 2.2, a + .4 * b))
        for _ in range(int(t.W * t.H / n)): x, y, s = r.rand() * t.W, r.rand() * t.H, r.choice([.8, 1.1, 1.6], p=[.5, .35, .15]); i0, i1, j0, j1 = [int(np.clip(q * t.p / 1000, 0, m)) for q, m in ((y - 6, t.h), (y + 6, t.h), (x - 6, t.w), (x + 6, t.w))]; t.c[i0:i1, j0:j1] = mix(t.c[i0:i1, j0:j1], rgb("f4f0ff"), 1 - st(s * .5, s * .5 + .7, np.hypot(t.u[i0:i1, j0:j1] - x, t.v[i0:i1, j0:j1] - y)))
    return f
def lt_pustota():
    k = C.new("lt_pustota", 2048); k.ppm = 1200; F = .050; k.tile("s", .92, .86, fab("17122c", deco=cosmos(3), dark="0a0716", lite="3a2f6a", fold=.8)); k.tile("sl", .42, .50, fab("17122c", deco=cosmos(8), dark="0a0716", lite="3a2f6a", fold=.8)); k.tile("glowi", .10, .10, glow("5a3ad0", "9a7aff", 0)); k.tile("glowv", .05, .05, glow("8a5cff", "f0e6ff"))
    wav = lambda a: .034 * np.cos(a * 11) + .030 * np.cos(a * 6 + 2) + .022 * np.cos(a * 17 + 1); A = coat(k, "s", .50, .014, flare=F, folds=.011, nf=8, nv=32, nu=80, wav=wav, inner="glowi"); k.tube("coat", A[-1], .0042, "glowv", closed=True, n=6)
    a = np.linspace(-pi, pi, 72, endpoint=False); R = []      # пелерина с рваным краем
    for v in np.linspace(0, 1, 14): y = 1.300 - .21 * v + v * (.022 * np.cos(a * 11) + .016 * np.cos(a * 7 + 1)); w2 = .078 + .146 * st(0, .7, v) ** .8 + .012 * v; f2 = .064 + .100 * v ** .6; b2 = .064 + .082 * v ** .55; q = np.stack([w2 * np.sin(a), y, np.where(np.cos(a) > 0, f2, b2) * np.cos(a) - .006], 1); q[:, [0, 2]] *= (1 + .03 * v * np.cos(a * 11))[:, None]; R.append(q)
    R = lay(R); k.tile("w", .90, .24, fab("241b44", deco=cosmos(5, 700), dark="0e0a20", lite="4a3c86", fold=.6)); k.shell("cape", R, "w", (0, 1.15, 0), .003, True, 0, "", inner="glowi", trim="w"); k.tube("cape", R[-1], .0036, "glowv", closed=True, n=6)
    k.tile("co", .36, .08, fab("2c2054", deco=cosmos(9, 500), dark="0e0a20", lite="4a3c86", fold=.4)); A = collar(k, "co", .050, .018, open_=.34); k.tube("coat", A[-1], .0030, "glowv", n=6)
    q = R[5][36] + V(0, 0, .003); k.blob("cape", q, (.019, .019, .006), "silver"); [k.tube("cape", q + V(0, 0, .006) + np.outer(np.linspace(-1, 1, 9) * L, (np.cos(g), np.sin(g), 0)), .0042 * (1 - np.abs(np.linspace(-1, 1, 9))) + .0004, "glowv", n=6) for g, L in ((0, .030), (pi / 2, .036), (pi / 4, .016), (-pi / 4, .016))]; beltw(k, .985, .022, .022, "bt" if k.tile("bt", .5, .04, fab("2c2440", "leather")) else "", "silver")
    s = len(k.parts); A = sleeve(k, "sl", .95, .043, .038, .003, bell=.046, inner="glowi", th=.002); k.tube("sleeve.L", cuffring(A, -1), .0030, "glowv", closed=True); k.mirror(s); C.done(k)
def lt_molot_zv():      # кусок звезды, прикованный к рукояти
    k = wnew("lt_molot_zv"); k.tile("glowh", .30, .20, lambda w, h, p: cracked(w, h, p)); k.tile("dk", .12, .05, fab("3a3450", "leather", grain, lite="7a70a0")); k.tube(B, sp([(0, -.20, 0), (.003, .0, 0), (-.002, .36, 0)], 20), .0155, "dk", n=10); k.blob(B, (0, -.205, 0), (.021, .018, .021), "silver"); lathe(k, [(-.075, .0165), (0, .0178), (.075, .0168)], "gr", smooth=8) if k.tile("gr", .09, .13, wrap("2a2440", "c9a8ff")) else 0; [ring(k, y, .0172, .0036, "silver") for y in (-.15, -.075, .075, .24, .30)]
    c = V(0, .41, 0); J = lump((15, 22), 8, 1.3, 1.5); th = np.linspace(0, TW, 22, endpoint=False); G = []
    for i, f in enumerate(np.linspace(.04, pi - .04, 15)): r = 1 + .30 * J[i]; x = np.cos(f); G.append(np.stack([c[0] + x * .135 * r, c[1] + np.sin(f) * np.cos(th) * .082 * r, np.sin(f) * np.sin(th) * .074 * r], 1))
    k.grid(B, G, "glowh", c, True); k.tile("glows", .05, .05, ice("ffd27a", "ff8a3a", "fffbe8", 2))
    for p, d, L, r in (((.10, .45, .02), (1, .6, .2), .075, .018), ((.12, .39, -.01), (1, -.1, -.2), .060, .016), ((-.09, .46, .01), (-.7, 1, .2), .065, .017), ((-.12, .40, .02), (-1, .1, .3), .055, .015), ((.02, .48, -.01), (.2, 1, -.1), .070, .017), ((-.06, .35, .05), (-.4, -.5, 1), .040, .013), ((.05, .42, .06), (.3, .2, 1), .045, .014)): (lambda c_, d_: __import__("weapons").crystal(k, c_, L, r, "glows", d_, 6, .35))(V(*p), V(*d))
    for y, z in ((.0, .0),): [k.tube(B, sp([(s * .030, .335, .028), (s * .044, .37, .078), (s * .038, .42, .088), (s * .034, .48, .050), (s * .030, .495, 0), (s * .034, .48, -.050), (s * .038, .42, -.088), (s * .044, .37, -.078), (s * .030, .335, -.028)], 40), .0062, "iron", n=7) for s in (1, -1)]
    lathe(k, [(.318, .018), (.326, .034), (.344, .036), (.350, .020)], "iron", smooth=10); wdone(k)
def cracked(w, h, p):      # остывший камень, в трещинах жар
    from scipy.spatial import cKDTree
    t = T(w, h, p, rgb("4c4560")); r = RS(6); s = r.rand(34, 2) * (t.W, t.H); s = np.concatenate([s + (d, 0) for d in (-t.W, 0, t.W)]); e, i = cKDTree(s).query(np.stack([t.u, t.v], -1).reshape(-1, 2), 2); g = r.rand(34)[i[:, 0] % 34].reshape(h, w); e = (e[:, 1] - e[:, 0]).reshape(h, w); t.c = mix(rgb("2c2640"), rgb("6a6288"), g); t.mul(1 + .06 * noise(h, w, 4, 4)); t.over(rgb("a89cc8"), .35 * np.exp(-((e - 6.5) / 1.6) ** 2)); t.over(rgb("ff7a2a"), 1 - st(1.6, 4.2, e)); t.over(rgb("ffe9a0"), 1 - st(.5, 2.0, e)); return t.out()

ALL = {f.__name__: f for f in (lt_smol_luk, lt_yantar, lt_tina, lt_piyavka, tina_kochka, lt_son_kosa, lt_motylek, lt_pustota, lt_molot_zv)}
