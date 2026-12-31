"""Паук: круглое брюшко с ромбом, четыре глаза, полосатые лапки"""
from mobkit import *
SCALE = .050
def body(p):
    m = Mix(p); m.add("fur", ell(p, (0, 10.6, -7.0), (8.2, 7.6, 8.2))); m.add("fur", ell(p, (0, 8.0, 4.6), (6.4, 5.6, 5.6)), 1.2); m.add("fur", ell(p, (0, 11.4, -14.4), (2.0, 1.8, 2.0)), 1.2)
    for s in (-1, 1): m.add("fur", ell(p, (s * 3.6, 6.0, 6.8), (2.5, 2.1, 2.4)), 1.6)
    fangs(m, p, 1.1, 5.4, 9.6, 1.6, .62); brow(m, p, 2.7, 11.3, 8.6, 1.4, .42, .6)
    for a, c in (((0, 13.0, 3.4), (0, 15.4, 4.4)), ((-1.2, 12.8, 3.2), (-2.6, 14.6, 3.8)), ((1.2, 12.8, 3.2), (2.6, 14.6, 3.8))): m.add("tuft", cone(p, a, c, 1.1, .45), .4)
    return m
PARTS = {"Body": (body, (-9, 2.4, -17), (9, 19, 11.4), (0, 0, 0), .74)}
for i in range(8): s = 1 if i % 2 else -1; k = i // 2; z, dz = ((5.0, 5.4), (2.0, 2.2), (-1.4, -2.4), (-4.4, -6.0))[k]; bugleg(PARTS, i, s, ((4.6, 7.6, z), (9.0, 13.2, z + dz * .45), (12.6, 9.0, z + dz * .85), (14.2, .9, z + dz * 1.1)), (1.15, 1.10, .95, .85), .0325, 14)
def paint(nm, b):
    x, y, z = b.p.T; coat(b, "5a4a96", "8876cc", "40347a", "261d58", 3, 18, g=.55); fold(b)
    if nm == "Body": k = np.abs(x) / 3.4 + np.abs(z + 7.6) / 4.6; w = (y > 13) * b.on("fur"); e = .05; dye(b, w * (1 - st(1 - e, 1 + e, k)), "ff6f7c", "ff8d92", g=.6); dye(b, w * (1 - st(1 - .1, 1 + .1, k * 1.9)), "ffe0a0", g=.6); dye(b, w * (z > -4) * (1 - st(.9, 1.1, np.hypot(x, z + 1.6) / 1.0)), "ff6f7c", g=.6); dye(b, round_(b, (0, 5.0, 8.2), (4.2, 2.4, 3.6), .14) * b.on("fur"), "cfc2f4")
    dye(b, b.on("tooth"), "fff8ea", g=.8); dye(b, b.on("lid"), "261d58"); dye(b, b.on("tuft"), "ff6f7c", "ff9a98")
    if nm != "Body": dye(b, b.on("limb") * st(-.2, .1, np.sin(y * 1.55 + 1.0)) * (np.abs(x) > 7.5), "ff6f7c", g=.6); dye(b, b.on("sock"), "ff6f7c", "ff8d92", g=.6)
    else:
        fr = front(b, "fur", z=6); face(b, fr, 2.6, 8.7, 1.05, 4.4, 6.4, 1.25, "ff7f9c")
        for s in (-1, 1): bead(b, s * 4.75, 10.3, .55, .68, st(.02, .18, b.n[:, 2]) * (z > 5) * b.on("fur"))
