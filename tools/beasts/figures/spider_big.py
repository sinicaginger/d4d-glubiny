"""Паук взрослый: высокие лапы, мохнатое брюшко с узором, восемь янтарных глаз"""
from mobkit import *
from wild import *
import lids
BACK, SHUT = False, ""

STEP, TRIS, SCALE = .18, 17000, .042
ES = ((1.35, 11.8, 12.0, 1.15), (3.5, 12.5, 10.8, .82), (2.4, 14.3, 10.0, .60), (4.6, 13.8, 8.4, .52))
def body(p):
    m = Mix(p); m.add("fur", ell(p, (0, 15.0, -8.6), (7.4, 6.8, 9.6))); m.add("fur", ell(p, (0, 11.4, 6.4), (5.2, 4.2, 6.0)), 1.0); m.add("fur", ell(p, (0, 13.6, -17.6), (2.4, 2.2, 3.4)), 1.6)
    R = np.random.RandomState(5)
    tufts(m, p, "mane", [((q[0] * 6.6, 15.0 + q[1] * 6.0, -8.6 + q[2] * 8.8), (q[0] * 8.0, 15.6 + q[1] * 7.4, -12.6 + q[2] * 10.2), 1.15, (0, .3, 0)) for q in [(lambda v: v / np.linalg.norm(v))(V(R.randn(), abs(R.randn()) + .1, R.randn() - .3)) for _ in range(22)]], .7, 7)
    tufts(m, p, "mane", [((x, 14.4, 4.6), (x * 1.6, 18.2 - abs(x) * .4, 2.0), 1.2, (0, .4, 0)) for x in (-2.6, 0, 2.6)], .6)
    for s in (-1, 1):
        m.add("jaw", tube(p, ((s * 1.6, 10.2, 11.6), (s * 2.1, 7.4, 13.4), (s * 1.8, 5.6, 13.4)), (1.5, 1.25, .8), 8), .5); m.add("tooth", tube(p, ((s * 1.8, 5.8, 13.5), (s * 1.6, 3.6, 13.2), (s * .8, 2.2, 12.2)), (.62, .42, .06), 7), .1); m.add("fur", tube(p, ((s * 3.6, 9.6, 10.4), (s * 5.2, 8.8, 14.0), (s * 4.8, 5.6, 16.0)), (.95, .85, .7), 9), .4)
        for x, y, z, r in ES: m.add("eye", ell(p, (s * x, y, z), (r, r, r)), .06)
    return m
PARTS = {"Body": (body, (-10, 1.4, -23), (10, 24.6, 17.4), (0, 0, 0), .68)}
for i in range(8): s = 1 if i % 2 else -1; z, dz = ((9.0, 11.4), (6.6, 4.4), (3.8, -4.4), (1.4, -12.4))[i // 2]; bugleg(PARTS, i, s, ((4.2, 10.8, z), (10.4, 22.4, z + dz * .40), (16.0, 12.0, z + dz * .82), (19.4, .5, z + dz * 1.15)), (1.25, 1.15, .85, .30), .039, 18, False)
def paint(nm, b):
    x, y, z = b.p.T; pelt(b, "4c4274", "292048", "8274ae"); shade(b); area(b, b.on("mane"), "6a5a96", dark="332858", stroke=.6)
    if nm == "Body":
        w = b.on("fur") * (y > 15) * 1.0
        for cz, k in ((-4.0, 1.0), (-8.4, 1.25), (-13.0, .9)): q = np.abs(x) / (2.6 * k) + np.abs(z - cz) / (2.3 * k); b.over(rgb("d9485c"), w * (1 - st(.94, 1.06, q))); b.over(rgb("ffc27a"), w * (1 - st(.42, .52, q)))
        area(b, b.on("jaw"), "332858", stroke=.4); area(b, b.on("tooth"), "e6d4b8", dark="7a4a48", stroke=.2, g=.6); w = b.on("eye") * 1.0; area(b, w, "1c1024", stroke=0, g=1.0)
        for s in (-1, 1):
            for ex, ey, ez, r in ES: o = (b.p - V(s * ex, ey, ez)) / r; k = w * (np.linalg.norm(o, axis=1) < 1.3); d = np.hypot(o[:, 0] - s * .2, o[:, 1]); b.over(rgb("f0a43a"), k * st(.95, .5, d) * (o[:, 2] > -.1)); b.over(rgb("1c1024"), k * (1 - st(.26, .38, d)) * (o[:, 2] > 0)); b.over(np.ones(3), k * (1 - st(.14, .22, np.hypot(o[:, 0] + .30, o[:, 1] - .42)))); b.lit = np.maximum(b.lit, .10 * k)
    else: area(b, st(.1, .4, np.sin(y * .95 + .6)) * (y < 20), "7d3350", .2); area(b, st(2.4, 1.2, y), "1f1838")
