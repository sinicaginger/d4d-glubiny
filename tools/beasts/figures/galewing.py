"""Ветрокрыл-птенец: пуховый шар с короткими крыльями, светлая мордочка, хохолок из трёх перьев"""
from birdkit import *
BACK, SHUT = False, ""
STEP, TRIS, SCALE = .22, 11000, .046
def body(p):
    m = Mix(p); m.add("fur", ell(p, (0, 11.2, -.4), (6.0, 5.7, 6.2))); m.add("fur", ell(p, (0, 15.0, 2.2), (4.9, 4.5, 4.7)), 2.2)
    for a, h, w in ((-40, 0, 1.1), (0, -.6, 1.3), (40, 0, 1.1)): s, c = np.sin(np.radians(a)), np.cos(np.radians(a)); tufts(m, p, "bib", [((s * 3.4, 12.0, 2.4 + c * 2.6), (s * 4.6, 8.6 + h, 1.4 + c * 4.6), w, (s * .5, .1, c * .5))], 1.4)
    for x, h, w in ((0, 5.0, .95), (1.1, 3.6, .8), (-1.1, 3.6, .8)): m.add("crest", tube(p, ((x * .6, 18.6, 2.6), (x * 1.7, 18.8 + h * .62, .8), (x * 2.5, 18.2 + h * .8, -2.2)), (w * .8, w * 1.1, .12), 10), .3)
    m.add("beak", tube(p, ((0, 14.3, 6.0), (0, 14.1, 7.7), (0, 13.0, 8.5)), (1.35, .95, .14), 8), .25); m.add("beak", tube(p, ((0, 13.2, 6.0), (0, 12.9, 7.4)), (.75, .25), 5), .2); return m
def leg(p, s):
    m = Mix(p); m.add("claw", tube(p, ((s * 2.2, 7.2, -.6), (s * 2.2, 4.6, -.8)), (.75, .6), 4))
    for q in (-.9, 0, .9): m.add("claw", tube(p, ((s * 2.2, 4.6, -.8), (s * 2.2 + q, 3.9, .7), (s * 2.2 + q * 1.3, 3.2, 1.7)), (.55, .5, .28), 6), .15)
    return m
SH, WR = (4.6, 13.0, .8), (10.2, 14.0, 1.4)
def wing(p, s):
    m = Mix(p); fan(p, s, m, row((4.8, 12.7, -.2), (10.0, 13.7, .6), (6.2, 12.0, -6.0), (11.6, 13.2, -5.6), 5, 1.35, 1.4), "prim"); m.add("fur", tube(p, tuple((s * a, b, c) for a, b, c in (SH, WR)), (1.9, 1.5), 5), .6); return m
def tip(p, s):
    m = Mix(p); fan(p, s, m, row((10.2, 13.7, .4), (14.2, 14.2, .8), (12.0, 13.2, -5.4), (18.6, 14.4, -1.2), 5, 1.4, 1.1, .06), "prim"); m.add("fur", tube(p, tuple((s * a, b, c) for a, b, c in (WR, (15.4, 14.4, .9))), (1.5, .6), 6), .5); return m
def tail(p):
    m = Mix(p)
    for i, a in enumerate(np.radians((-36, 36, -18, 18, 0))): quill(m, p, "tail", (np.sin(a) * .8, 11.6 + .14 * i, -5.0), (np.sin(a) * 6.2, 12.6 + .14 * i, -5.0 - np.cos(a) * 6.4), 1.45, bend=-.2)
    return m
PARTS = {"Body": (body, (-7.2, 4.6, -7.2), (7.2, 24.6, 9.2), (0, 0, 0), .46), "Tail": (tail, (-5.6, 10.6, -12), (5.6, 14.2, -3.6), (0, 11.8, -5.0), .10)}
side(PARTS, "Wing", wing, (2.4, 10.2, -7.6), (13.4, 16, 3.4), SH, .10); side(PARTS, "Tip", tip, (8.4, 12, -7), (20, 16.2, 3.4), WR, .09); side(PARTS, "Leg", leg, (.4, 2.8, -2), (4.2, 8.2, 2.4), (2.2, 7.2, -.6), .03)
def paint(nm, b):
    x, y, z = b.p.T; ax = np.abs(x); coat(b, "f4e6cc", "fffaf0", "d9bd97", "b08a68", 5, 20, g=.45); fold(b); under = st(.05, -.45, b.n[:, 1])
    if nm == "Body":
        fur = b.on("fur"); dye(b, fur * st(1.6, .4, z - .25 * (y - 12)) * st(8.2, 9.4, y), "cdbfa4", "ddd2ba", "a8977c", 8, 18, g=.4); dye(b, fur * st(17.2, 17.8, y - .32 * np.minimum(z - 4, 0) - .20 * ax), "1f5563", "3a7886", "10343f", 16, 20, g=.45)
        dye(b, b.on("crest"), "f0804f", "ffd08a", "cf5a3c", 19, 23, g=.5); dye(b, b.on("beak"), "f0b04a", "ffd27a", "cf8232", 12.5, 15, g=.75); fr = front(b, "fur", z=2.5); face(b, fr, 2.5, 15.2, 1.05, 3.8, 12.9, 1.3, "f28a6a")
    w = b.on("prim", "tail"); r = np.hypot(x, z + 5) if nm == "Tail" else np.maximum(-z, ax - 12.2) if nm.startswith("Tip") else -z; k = 4.6 if nm == "Tail" else 2.9
    dye(b, w, "f4e6cc", "fffaf0", "d9bd97", 11, 15, g=.45); dye(b, w * st(k, k + .3, r), "f0804f", g=.5); dye(b, w * st(k + .8, k + 1.1, r), "1f5563", "3a7886", "10343f", 11, 15, g=.5); dye(b, b.on("claw"), "f0b04a", lo="cf8232", y0=3, y1=7)
