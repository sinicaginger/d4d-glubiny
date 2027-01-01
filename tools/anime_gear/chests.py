# Сундуки: простой, окованный, золотой. Узлы box, lid, coins — те же имена, что у моделей из кубиков (models/chest).
# Перёд к +z, низ коробa на y = 0. Ширина .20 — игра сама растянет до chest_size. python chests.py [имя…]
import sys
from things import *
W_, D_, H_, R_ = .200, .136, .078, .068      # ширина, глубина, высота короба, половина глубины крышки
UP = .056                                     # насколько крышка выпуклая
def planks(c, n, seed=1, dark="2a160c"):      # доски вдоль u
    def f(w, h, p):
        t = T(w, h, p, rgb(c)); t.mul(1 + .09 * noise(h, w, 1.6, 46)); y = t.v / t.H * n; r = RS_(seed).rand(n + 1); t.mul(.90 + .22 * r[np.clip(y.astype(int), 0, n)]); e = np.minimum(y % 1, 1 - y % 1) * t.H / n
        t.over(rgb(dark), .35 * st(1.0, 2.0, np.abs(noise(h, w, 1.2, 60)))); t.over(np.minimum(rgb(c) * 1.45 + .05, 1), .55 * (1 - st(.8, 1.6, np.abs(e - 1.6)))); t.over(rgb(dark), 1 - st(.35, .9, e)); t.m[..., 0] = .3; return t.out()
    return f
def bandp(c, riv, lite="ffffff", kind="steel"):      # полоса металла с заклёпками, вдоль u
    def f(w, h, p):
        t = T(w, h, p, rgb(c)); e = np.minimum(t.v, t.H - t.v); t.mul(1 + .03 * noise(h, w, 2, 14)); t.mul(1.10 - .22 * t.v / t.H); t.over(rgb(lite), .55 * (1 - st(.5, 1.1, np.abs(e - .9)))); t.over(rgb(c) * .45, 1 - st(.2, .6, e))
        d = np.hypot((t.u % 17) - 8.5, t.v - t.H / 2); t.over(rgb(c) * .42, 1 - st(2.5, 3.1, d)); t.over(rgb(riv), 1 - st(1.9, 2.3, d)); t.over(np.ones(3), .8 * (1 - st(.3, 1.0, np.hypot((t.u % 17) - 7.9, t.v - t.H / 2 + .7)))); t.m[..., 0] = .8; t.m[..., 1] = .55; return t.out()
    return f
def cap(z0=0.0, r=R_, up=UP, n=13): a = np.linspace(0, pi, n); return np.stack([np.sin(a) ** .85 * up, -np.cos(a) * r], 1)      # дуга крышки: (y, z), сзади вперёд
def chest(n, wood, band, trim, lock, gemc, fancy, inside="4a2a1a", seed=1):
    k = new(n, 2300, 1024); K = lambda q_: [p.__setitem__(0, q_) for p in k.parts[mark[0]:]] and mark.__setitem__(0, len(k.parts)); mark = [0]
    k.tile("side", W_, H_, planks(wood, 3, seed)); k.tile("end", D_, H_, planks(wood, 3, seed + 3)); k.tile("dome", W_, .17, planks(wood, 6, seed + 5)); k.tile("in", .10, .06, planks(inside, 2, seed + 7)); k.tile("band", .17, .016, bandp(*band)); k.tile("trim", .12, .014, bandp(*trim)); q(k, gemc)
    w, d = W_ / 2, D_ / 2; b = .82      # к низу короб чуть уже
    # короб: стенки снаружи и внутри, дно
    c4 = lambda y, s, m=0.0: V((-w * s + m, y, d * s - m), (w * s - m, y, d * s - m), (w * s - m, y, -d * s + m), (-w * s + m, y, -d * s + m)); s0, s1 = .94, 1.0; t_ = .008
    lo, hi, il, ih = c4(.004, s0), c4(H_, s1), c4(.012, s0, t_), c4(H_, s1, t_)
    for i in range(4):
        j = (i + 1) % 4; tl = "side" if i % 2 == 0 else "end"; mid = V(0, H_ / 2, 0); ln = lambda a, b_, m: a + (b_ - a) * np.linspace(0, 1, m)[:, None]
        k.grid(B, np.array([ln(hi[i], hi[j], 7), ln((hi[i] + lo[i]) / 2, (hi[j] + lo[j]) / 2, 7), ln(lo[i], lo[j], 7)]), tl, mid)
        A = np.array([ln(ih[i], ih[j], 3), ln(il[i], il[j], 3)]); k.grid(B, A, "in", ((ih[i] + ih[j]) / 2) * 1.6 - V(0, H_ * .5, 0)); k.grid(B, np.array([[hi[i], hi[j]], [ih[i], ih[j]]]), "woodd", (0, -1, 0))
        # угол и обод
        R = .0085 if fancy else .0070; k.tube(B, [lo[i] * V(1.0, 1, 1.0), hi[i]], R, "trim", n=6); k.tube(B, [hi[i] - (0, .005, 0), hi[j] - (0, .005, 0)], .0062, "trim", n=6); k.tube(B, [lo[i] + (0, .004, 0), lo[j] + (0, .004, 0)], .0070, "trim", n=6)
        k.blob(B, lo[i] + (0, .000, 0), (.0125, .0095, .0125), "trim", n=6, m=10, p=.7); k.blob(B, hi[i] - (0, .005, 0), (.0100, .0085, .0100), "trim", n=6, m=10, p=.7)
    k.grid(B, np.array([[il[0], il[1]], [il[3], il[2]]]), "in", (0, -1, 0))
    xs = (-.056, .056)
    for x in xs:      # полосы по передней и задней стенке
        for z in (1, -1): k.shell(B, np.array([[(x - .0085, y, z * (d * (s0 + (s1 - s0) * (y / H_)) + .0028)), (x + .0085, y, z * (d * (s0 + (s1 - s0) * (y / H_)) + .0028))][::1] for y in np.linspace(H_, .004, 4)]), "band", (x, H_ / 2, 0), .003, inner=None, trim="band")
    K("box")
    # монеты горкой: внутри короба
    k.tile("rimg", .05, .03, fab("ffd04a", "rubber")); k.tile("cf", .06, .06, coinp()); r = RS_(5); x = np.linspace(-1, 1, 11); z = np.linspace(-1, 1, 9); A = np.array([[(u * (w - .010), H_ * .60 + .018 * (1 - u * u * .8) * (1 - v * v * .8), v * (d - .010)) for u in x] for v in z]); k.grid(B, A, "rimg", (0, -9, 0))
    for i in range(30):
        u, v = r.uniform(-.84, .84, 2); c = V(u * (w - .010), H_ * .62 + .020 * (1 - u * u * .8) * (1 - v * v * .8), v * (d - .012)); ax = nz(V(r.normal() * .5, 1, r.normal() * .5)); rr = .0135; m = 14; lathe(k, [(-.0020, rr), (.0014, rr), (.0024, rr * .84)], "rimg", c, n=m, ax=ax); top(k, c, rr * .86, "cf", .0022, ax, m)
    if fancy:
        for i, cc in enumerate(("e2323e", "3f86e0", "57b84a", "c060e0")): u, v = r.uniform(-.6, .6, 2); crystal(k, (u * w, H_ * .78, v * d), .011, .008, q(k, cc), (r.normal() * .4, 1, r.normal() * .4))
    K("coins")
    # крышка: дуга, торцы, полосы дугой, обод и замок
    P_ = cap(); e = H_ + .001; arc = lambda x, o=0.0, z=1.0: np.stack([np.full(len(P_), x), e + P_[:, 0] * (1 + o / UP) , P_[:, 1] * (1 + o / R_)], 1)
    dm = np.array([arc(x) for x in np.linspace(-w, w, 7)]).transpose(1, 0, 2); k.shell(B, dm, "dome", (0, e, 0), .006, inner="in", trim="woodd")
    for x in (-w, w): a = arc(x - np.sign(x) * .0015); k.grid(B, np.array([a, a * (1, 0, 0) + (0, e, 0) + (a - (0, e, 0)) * (0, .5, .5), a * (1, 0, 0) + (0, e, 0)]), "end", (0, e, 0)); k.tube(B, arc(x, .001), .0070 if not fancy else .0082, "trim", n=6, up=(1, 0, 0))
    for x in xs: o = arc(x, .0026); k.shell(B, np.stack([o - (.0085, 0, 0), o + (.0085, 0, 0)], 1), "band", (x, e, 0), .003, inner=None, trim="band")
    for z in (1, -1): k.tube(B, [(-w, e + .003, z * (d + .0005)), (w, e + .003, z * (d + .0005))], .0062, "trim", n=6)
    [k.blob(B, (x, e + .003, z * d), (.0100, .0085, .0100), "trim", n=6, m=10, p=.7) for x in (-w, w) for z in (1, -1)]
    if fancy:      # гребень с самоцветом
        k.tube(B, sp([(-.050, e + UP + .001, 0), (-.022, e + UP + .009, 0), (0, e + UP + .016, 0), (.022, e + UP + .009, 0), (.050, e + UP + .001, 0)], 18), .0055, lock, n=7); k.blob(B, (0, e + UP + .017, 0), (.0110, .0120, .0095), q(k, gemc)); [k.blob(B, (x * .050, e + UP + .002, 0), (.007, .007, .007), lock) for x in (1, -1)]
    s = len(k.parts); z = d + .006      # замок: щит со скважиной
    O = np.array([(-.019, .016), (.019, .016), (.020, -.006), (.012, -.020), (0, -.027), (-.012, -.020), (-.020, -.006)]); O = np.concatenate([np.linspace(O[i], O[(i + 1) % 7], 5)[:-1] for i in range(7)]); puff(k, O, .0055, lock, (0, e - .006, z))
    if fancy: k.blob(B, (0, e - .004, z + .005), (.0085, .0100, .0060), q(k, gemc))
    else: k.blob(B, (0, e - .003, z + .0052), (.0036, .0036, .0018), "black"); k.blob(B, (0, e - .0095, z + .0050), (.0020, .0060, .0016), "black")
    K("lid"); done(k, .05)
CH = {
    "chest_1": lambda: chest("chest_1", "b06a34", ("8a5a34", "f0c878", "d8a468"), ("9a6236", "f0c878", "e0ac70"), "gold", "57b84a", False),
    "chest_2": lambda: chest("chest_2", "7d4a30", ("5d6880", "c8d2e2", "a8b6cc"), ("66728c", "d4deec", "b4c2d8"), "silver", "3f86e0", False, seed=4),
    "chest_3": lambda: chest("chest_3", "2f4a9a", ("f0b83a", "fff0b0", "fff0b0"), ("f0b83a", "fff0b0", "fff0b0"), "gold", "e2323e", True, "5a1e34", 9)}
if __name__ == "__main__": [CH[n]() for n in sys.argv[1:] or CH]
