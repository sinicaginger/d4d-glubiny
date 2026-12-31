"""Пенёк: старый лесной дух. Настоящая кора пластами, корни вместо ног, руки-ветки, глаза в тени дупла, мох и росток"""
from wild import *
SCALE, BACK, SHUT, TRIS = .0425, False, "", 14000
def rad(y): return 5.5 + 1.5 * st(8.5, 3.0, y) ** 1.5 + .5 * st(13, 17, y)
def bark(p, th, y):          # продольные пласты коры с трещинами
    u = th * 2.55 + .55 * np.sin(y * .33 + th) + .30 * noise(p, .12, 2); k = np.abs(np.mod(u, 1) - .5) * 2; v = np.mod(y * .085 + .37 * np.floor(u) * 1.7 + .10 * np.sin(u * 6), 1); return np.minimum(st(1.0, .62, k), .45 + .55 * st(.0, .05, np.minimum(v, 1 - v)))
def trunk(p):
    m = Mix(p); r = np.hypot(p[:, 0], p[:, 2]); th = np.arctan2(p[:, 0], p[:, 2]); y = p[:, 1]; f = bark(p, th, y); face = np.exp(-(th / .80) ** 4) * st(7, 9, y) * st(16, 14, y)
    top = 16.6 + 1.1 * noise(p, .28, 1) * st(3, 6, r) + 1.3 * st(.2, 1, np.cos(th - 2.4)) * st(3.5, 6, r)
    d = smax(r - rad(y) - .48 * (f - .6) * (1 - .75 * face) - .22 * noise(p, .30, 4), y - top, .5) * .75; d = smax(d, 3.0 - y, .8); d = smax(d, -np.maximum(r - rad(y) + 1.15, 16.6 - y), .3); m.add("bark", d); m.add("wood", np.maximum(np.maximum(r - rad(y) + 1.0, y - 17.0 - .12 * np.cos(r * 3.2)), 14 - y) * .8, .05)
    for s in (-1, 1):
        m.d = smax(m.d, -ell(p, (s * 2.15, 12.3, 5.9), (1.45, 1.25, 1.5)), .35); m.add("eye", ell(p, (s * 2.10, 12.2, 4.5), (1.25, 1.10, .85)))
        m.add("brow", tube(p, ((s * .8, 13.75, 6.0), (s * 2.1, 13.95, 5.95), (s * 3.8, 12.9, 5.1)), (.40, .66, .42), 9), .4)
    m.add("bark", tube(p, ((0, 12.2, 5.4), (0, 10.8, 6.5), (0, 9.9, 6.3)), (.55, .85, .70), 7), .8)            # нос-сучок
    m.d = smax(m.d, -tube(p, ((-1.9, 8.4, 6.3), (0, 7.9, 6.9), (1.9, 8.5, 6.3)), (.18, .34, .18), 9), .25)
    m.add("bark", tube(p, ((-4.4, 14.2, -2.4), (-7.0, 16.0, -3.4), (-7.6, 18.2, -3.2)), (1.35, .95, .60), 7), .8); m.add("bark", tube(p, ((-7.0, 16.0, -3.4), (-8.8, 16.6, -4.0)), (.6, .3), 4), .3)
    for i, a in enumerate((.95, 1.3, 1.7, 2.1, 2.55, -2.9)):            # мох на плече прядями
        c, s = np.cos(a), np.sin(a); l = (3.4, 5.6, 4.2, 6.2, 3.8, 3.0)[i]; tufts(m, p, "moss", [((s * 5.7, 16.9, c * 5.7), (s * 6.7, 16.6 - l, c * 6.7), 1.6, (s * 1.5, 1.4, c * 1.5))], .6)
    for a, yy, w, h in ((-1.25, 8.6, 2.0, 6.3), (-1.05, 10.6, 1.45, 6.0), (-1.42, 12.3, 1.1, 5.8)): c = V(np.sin(a) * h, yy, np.cos(a) * h); m.add("shelf", smax(ell(p, c, (w, w * .52, w)), c[1] - .15 - y, .15), .1)
    m.add("sprout", tube(p, ((.8, 16.0, -.8), (1.2, 19.4, -.6), (.8, 21.0, -.2)), (.38, .28, .22), 7), .3)
    for e, w in (((4.6, 23.2, .8), 1.05), ((-2.6, 23.4, .4), .95), ((1.4, 23.8, -2.4), .8)): m.add("leaf", leaf(p, (.8, 20.9, -.2), e, w, .24, (.1, 1, .5), bend=.5, groove=.5), .1)
    return m
def leg(sx, sz):
    def f(p):
        m = Mix(p); c = V(sx * 3.9, 0, sz * 3.6); a = np.arctan2(sx, sz); m.add("bark", tube(p, (c * .8 + V(0, 5.4, 0), c + V(0, 3.0, 0), c * 1.22 + V(0, 1.1, 0)), (2.0, 1.55, 1.15), 8))
        for t, l in ((-.75, 2.6), (0, 3.6), (.8, 2.8)): o = V(np.sin(a + t), 0, np.cos(a + t)); m.add("bark", tube(p, (c * 1.12 + V(0, 1.4, 0), c * 1.15 + o * l * .55 + V(0, .95, 0), c * 1.15 + o * l + V(0, .25, 0)), (1.0, .68, .25), 7), .4)
        m.d = smax(m.d + .16 * noise(p, .5, 4), .06 - p[:, 1], .15); return m
    return f
def arm(p, s):
    m = Mix(p); m.add("bark", tube(p, ((s * 5.0, 11.4, .6), (s * 8.0, 11.0, 1.2), (s * 9.4, 7.8, 2.8), (s * 9.8, 5.6, 4.2)), (1.35, .95, .85, .95), 12))
    for q in ((11.2, 3.6, 4.0), (10.2, 2.9, 5.4), (8.8, 3.3, 5.6), (8.2, 4.8, 5.4)): e = V(s * q[0], q[1], q[2]); o = V(s * 9.8, 5.4, 4.3); m.add("bark", tube(p, (o, (o + e) / 2 + V(s * .3, .3, .3), e), (.60, .42, .14), 6), .3)
    m.add("bark", tube(p, ((s * 8.2, 10.6, 1.4), (s * 9.8, 12.4, .8)), (.55, .22), 4), .3); m.d = m.d + .12 * noise(p, .5, 4); return m
PARTS = {"Body": (trunk, (-10.2, 2.4, -9.2), (9.4, 25.4, 9.4), (0, 0, 0), .70)}
for i, (sx, sz) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1))): PARTS[f"Leg{i}"] = (leg(sx, sz), (min(sx * .6, sx * 10), 0, min(sz * .4, sz * 9.4)), (max(sx * .6, sx * 10), 8, max(sz * .4, sz * 9.4)), (sx * 3.6, 4.2, sz * 3.3), .05)
for i, s in enumerate((1, -1)): PARTS[f"Arm{i + 4}"] = ((lambda p, s=s: arm(p, s)), (min(s * 3.2, s * 12), 2, -1.4), (max(s * 3.2, s * 12), 13.6, 7), (s * 5.4, 11.2, .7), .05)
def paint(nm, b):
    x, y, z = b.p.T; n = b.n; r = np.hypot(x, z); th = np.arctan2(x, z); pelt(b, "8a6a50", "5e4437", "b08f6c", (34, 5, 34), .6); shade(b, .9); b.over(rgb("35252a"), .8 * st(.80, .35, b.ao)); b.over(rgb("c9a67e"), .65 * st(.10, .35, b.cv)); g3 = noise(b.p / 20, 9, 5); b.over(rgb("7c8f50"), .6 * st(.45, .85, g3 * .7 + .5 * st(6.5, 1, y)) * b.on("bark") * (1 - np.exp(-(th / 1.0) ** 4) * st(6, 8, y) * (z > 3)))
    if nm != "Body": return
    one = np.ones_like(b.c); k = np.cos((r + .25 * np.sin(th * 3)) * 5.2); w = b.on("wood"); c = mix(mix(one * rgb("dcbb86"), rgb("a67c50"), st(.2, -.6, k)), rgb("6e4c38"), .7 * st(.95, .5, b.ao)); b.c[w] = c[w]; b.body[w] = 0
    w = b.on("moss"); area(b, w, "6f8f42", dark="46652f", stroke=.7); b.over(rgb("a9c25f"), .7 * w * st(.10, .35, b.cv)); b.over(rgb("34502c"), .6 * w * st(.9, .45, b.ao)); w = b.on("leaf", "sprout"); area(b, w, "78a846", dark="4f8136", stroke=.4); b.over(rgb("bddb78"), .7 * w * st(.15, .5, b.cv))
    w = b.on("shelf"); q = st(.1, -.3, n[:, 1]); area(b, w, "b8683c", dark="7f4028", stroke=.5); b.over(rgb("e9cfa0"), w * q); b.over(rgb("f0dcb4"), .8 * w * st(.12, .3, b.cv))
    area(b, b.on("eye"), "1a1218", g=.5, stroke=0); b.over(rgb("241820"), .8 * st(1.5, 1.15, np.hypot((np.abs(x) - 2.1) / 1.2, (y - 12.2) / 1.05)) * (z > 3) * (1 - b.on("brow", "eye")))
    for s in (-1, 1):
        d = np.hypot((x - s * 2.0) / .82, (y - 12.1) / .82); i = b.on("eye") * (1 - st(.92, 1.06, d)); b.over(rgb("f0a93a"), i); b.over(rgb("ffe08a"), i * st(.0, -.8, (y - 12.1) / .82)); b.over(rgb("1a1218"), i * (1 - st(.40, .52, d))); b.over(np.ones(3), b.on("eye") * (1 - st(.16, .25, np.hypot(x - s * 2.0 + .3, y - 12.45)))); b.lit = np.maximum(b.lit, .30 * i)
