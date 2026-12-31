"""Ветрокрыл взрослый: ветровой хищник с высот. Цвета слоновой кости, концы маховых — тёмная морская вода с полосой заката, такие же хохол и две ленты в хвосте"""
from birdkit import *
import lids
BACK, SHUT = False, ""
STEP, TRIS, SCALE = .20, 19000, .040
EYE = dict(c=(1.72, 16.55, 10.1), n=(.80, .10, .55), r=1.18, ry=1.0, up=.95, slope=-.10, sink=.50)
def body(p):
    m = Mix(p); m.add("fur", tube(p, ((0, 11.0, -8.5), (0, 11.2, -4.0), (0, 11.4, 1.0), (0, 12.6, 5.0), (0, 14.8, 7.6)), (1.3, 3.1, 4.2, 3.5, 2.3), 14)); m.add("fur", ell(p, (0, 16.2, 9.2), (2.35, 2.25, 2.7)), 1.2)
    for a in np.radians(np.arange(-150, 181, 30)): s, c = np.sin(a), np.cos(a); tufts(m, p, "ruff", [((s * 1.9, 14.6 - c * 1.5, 7.2 + c * .3), (s * 4.3, 12.5 - c * 3.6, 2.6 + c * 1.2), 1.25, (s * .7, -c * .7, .3))], .5)
    for x, y, h, w in ((0, 18.0, 1.0, .62), (.75, 17.7, .1, .52), (-.75, 17.7, .1, .52)): m.add("crest", tube(p, ((x, y - .3, 9.6), (x * 1.9, y + .7 + h * .7, 6.4), (x * 3.0, y + .7 + h, 2.2), (x * 3.8, y + 1.5 + h, -2.6 - h * 1.4)), (w * .8, w, w * .8, .06), 16), .25)
    m.add("beak", tube(p, ((0, 15.9, 11.2), (0, 15.8, 12.7), (0, 15.1, 13.7), (0, 14.0, 13.9)), (1.25, .95, .60, .08), 10), .25); m.add("beak", tube(p, ((0, 15.0, 11.0), (0, 14.7, 12.9)), (.75, .25), 5), .2)
    for s in (-1, 1): m.add("brow", tube(p, ((s * 1.2, 17.55, 11.4), (s * 2.05, 18.0, 9.9), (s * 2.3, 17.7, 8.0)), (.30, .42, .12), 8), .35)
    lids.orb(m, p, **EYE); return m
def leg(p, s):
    m = Mix(p); m.add("fur", tube(p, ((s * 2.0, 9.4, -1.6), (s * 2.1, 7.6, -3.4), (s * 2.0, 6.7, -5.4)), (1.9, 1.35, .75), 8)); m.add("claw", tube(p, ((s * 2.0, 6.8, -5.0), (s * 2.0, 6.2, -7.2)), (.62, .55), 5), .2)
    for q, l in ((-.9, 1.7), (0, 2.1), (.9, 1.7)): m.add("claw", tube(p, ((s * 2.0, 6.2, -7.1), (s * 2.0 + q * .8, 5.9, -7.1 - l * .7), (s * 2.0 + q, 5.0, -7.2 - l)), (.50, .42, .32), 6), .15); m.add("talon", tube(p, ((s * 2.0 + q, 5.1, -7.1 - l), (s * 2.0 + q, 4.3, -7.5 - l), (s * 2.0 + q, 3.6, -7.0 - l)), (.34, .24, .05), 6), .08)
    m.add("claw", tube(p, ((s * 2.0, 6.2, -7.0), (s * 2.0, 5.2, -6.0)), (.45, .3), 4), .15); m.add("talon", tube(p, ((s * 2.0, 5.3, -6.1), (s * 2.0, 4.4, -5.6), (s * 2.0, 3.8, -6.0)), (.3, .2, .05), 5), .08); return m
SH, WR, END = (2.6, 12.6, 3.2), (13.2, 13.6, 6.4), (24.5, 13.9, 3.2)
def wing(p, s):
    m = Mix(p); fan(p, s, m, row((3.4, 12.2, 1.2), (13.2, 13.2, 4.6), (4.2, 11.5, -8.4), (14.6, 12.9, -7.6), 9, 1.15, 1.25, .04), "prim"); fan(p, s, m, row((3.0, 12.6, 2.4), (13.0, 13.5, 5.6), (3.9, 12.2, -3.2), (13.8, 13.3, -1.6), 9, 1.15, 1.2), "cov")
    m.add("fur", tube(p, tuple((s * a, b, c) for a, b, c in (SH, (7.6, 13.1, 4.2), WR)), (1.75, 1.35, 1.15), 10), .5); return m
def tip(p, s):
    m = Mix(p); fan(p, s, m, row((13.4, 13.2, 4.8), (23.2, 13.7, 3.4), (15.6, 12.9, -7.6), (33.2, 13.5, -2.6), 9, 1.25, .92, .10), "prim"); fan(p, s, m, row((13.2, 13.5, 5.8), (22.6, 13.9, 3.8), (14.8, 13.3, -1.6), (27.0, 13.8, .2), 8, 1.2, .95), "cov")
    m.add("fur", tube(p, tuple((s * a, b, c) for a, b, c in (WR, (18.6, 13.9, 5.6), END)), (1.15, .85, .35), 10), .4); return m
def tail(p):
    m = Mix(p)
    for i, a in enumerate(np.radians((-34, 34, -23, 23, -11.5, 11.5, 0))): L = 9.2 + i * .35; y = 10.9 + .12 * i; quill(m, p, "tail", (np.sin(a) * 1.2, y, -7.2), (np.sin(a) * L, y - .5, -7.2 - np.cos(a) * L), 1.35, bend=-.3)
    for s in (-1, 1): m.add("rib", tube(p, ((s * .8, 11.6, -7.6), (s * 2.2, 11.9, -15), (s * 4.4, 11.2, -21), (s * 4.0, 11.6, -26)), (.34, .28, .26, .24), 14), .15); quill(m, p, "rib", (s * 4.2, 11.5, -23.5), (s * 3.4, 11.8, -31.5), 1.5, .30, tip=1.15)
    return m
PARTS = {"Body": (body, (-6, 5, -11), (6, 23.5, 14.6), (0, 0, 0), .30), "Tail": (tail, (-8.2, 9.6, -32.2), (8.2, 13, -5.8), (0, 11.2, -7.2), .16)}
side(PARTS, "Wing", wing, (.6, 9.8, -10), (16.4, 15.4, 8), SH, .11); side(PARTS, "Tip", tip, (11.8, 11.6, -10.5), (35, 15.2, 7.8), WR, .12); side(PARTS, "Leg", leg, (-.2, 3.2, -10.6), (4.4, 11.6, .6), (2.0, 9.4, -1.6), .04)
INK, INKD, INKL, IV, IVD, SUN = "1f5563", "10343f", "4f93a0", "f6ecd8", "cfae86", "ee7a4a"
def paint(nm, b):
    x, y, z = b.p.T; ax = np.abs(x); pelt(b, IV, "dcc3a0", "fffaf0", k=.30); shade(b, .7); under = st(.05, -.45, b.n[:, 1])
    if nm == "Body":
        w = b.on("fur") * (z < 5); b.over(rgb("b9c4bd"), .45 * w * st(.1, .8, b.n[:, 1])); w = b.on("ruff"); b.over(rgb("e9a273"), .55 * w * st(5.0, 1.8, z)); b.over(rgb(IVD), .5 * w * st(.12, .4, -b.cv))
        area(b, b.on("fur", "eye") * (1 - st(.62, 1.0, np.abs(y - 16.75 + .20 * (z - 10)) / (.55 + .11 * (11.4 - z)))) * (z > 5.6) * (z < 11.5) * (ax > .8), INK, .1, dark=INKD)     # тёмная полоса через глаз
        area(b, b.on("fur") * st(17.55, 18.0, y) * (z > 7.2), INK, .15, dark=INKD); w = b.on("crest"); area(b, w, SUN, dark="b8483a", stroke=.4); b.over(rgb("ffd08a"), .9 * w * st(3.5, -3, z)); area(b, b.on("brow"), IV, dark=IVD, stroke=.2)
        w = b.on("beak"); area(b, w, "e6a53c", g=.7, stroke=0); b.over(rgb("3a3338"), w * st(12.8, 13.8, z)); b.over(rgb("7a4a2a"), .6 * w * st(.9, .5, b.ao)); lids.look(b, iris="ffb52e", lidc=INK, **EYE)
    wing_, tip_ = nm.startswith("Wing"), nm.startswith("Tip")
    if wing_ or tip_:
        w = b.on("prim"); area(b, w, INK, dark=INKD, stroke=.35); b.over(rgb(INKL), .5 * w * st(.06, .3, b.cv)); e = z if wing_ else np.minimum(z, 21.2 - ax)
        b.over(rgb(SUN), .95 * w * (1 - st(.55, .75, np.abs(e + 3.4)))); b.over(rgb("ffd79a"), .8 * w * (1 - st(.10, .25, np.abs(e + 2.75)))); b.over(rgb(IV), .35 * w * under)
        w = b.on("cov"); area(b, w, IV, dark="d9c09c", stroke=.4); b.over(rgb("a8bdb6"), .55 * w * (1 - under) * st(1.5, -2.5, z)); b.over(rgb("ffffff"), .5 * w * st(.08, .3, b.cv)); b.over(rgb("e3c7a2"), .5 * b.on("fur") * under)
    if nm == "Tail":
        w = b.on("tail"); r = np.hypot(x, z + 7.2); area(b, w, IV, dark="d9c09c", stroke=.3); b.over(rgb(INK), .97 * w * st(7.4, 7.7, r)); b.over(rgb(SUN), .95 * w * (1 - st(.35, .5, np.abs(r - 7.0)))); w = b.on("rib"); area(b, w, SUN, dark="c65a40", stroke=.2); b.over(rgb("ffd58c"), w * st(-25.5, -29.5, z))
    if nm.startswith("Leg"): area(b, b.on("claw"), "e6a53c", dark="a8682a", g=.5); area(b, b.on("talon"), "2c2a34", g=.7, stroke=0)
