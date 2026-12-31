"""Приливень: взрослый Каплюш. Широкая плоская спина, на ней едут по воде; лебединая шея, хохол каплей, плавники-паруса"""
from wild import *
import lids
STEP, TRIS = .20, 17000
EYE = {'c': (3.1, 22.0, 14.0), 'n': (0.8, 0.06, 0.6), 'r': 1.35, 'ry': 0.98, 'up': 0.95, 'slope': -0.08, 'sink': 0.55}
def body(p):
    m = Mix(p); m.add("fur", ell(p, (0, 6.4, -4.4), (11.0, 5.8, 13.6))); m.add("fur", ell(p, (0, 6.8, 5.6), (7.2, 5.6, 5.4)), 4.0); m.d = smax(m.d, p[:, 1] - 11.6, 2.0)
    for i, z in enumerate((5.0, 1.6, -2.2, -6.0, -9.8, -13.0)): 
        for s in (-1, 1): r = 10.6 * np.sqrt(max(1 - ((z + 4.4) / 14.4) ** 2, .1)); m.add("scale", leaf(p, (s * r * .86, 9.0, z), (s * (r + 1.8), 6.6, z - 3.6), 2.2, .7, (s * .5, 1, 0), bend=.3), .4)
    m.d = np.maximum(m.d, .4 - p[:, 1]); return m
def head(p):
    m = Mix(p); m.add("fur", tube(p, ((0, 7.6, 5.4), (0, 12.6, 9.0), (0, 17.0, 9.0), (0, 21.0, 10.6)), (5.0, 3.3, 2.5, 2.6), 14)); m.add("fur", ell(p, (0, 21.6, 12.0), (3.9, 3.4, 4.2)), 1.6); m.add("beak", tube(p, ((0, 20.8, 14.6), (0, 20.3, 17.6), (0, 19.7, 19.6)), (1.9, 1.35, .75), 7), .7)
    m.add("crest", tube(p, ((0, 24.0, 12.0), (0, 27.4, 9.6), (0, 30.0, 6.0), (0, 29.4, 2.6), (0, 27.4, 2.4)), (2.1, 1.9, 1.4, .9, .3), 16), 1.0)
    for s in (-1, 1): m.add("fin", leaf(p, (s * 2.8, 22.4, 10.2), (s * 9.4, 27.0, 4.6), 2.5, .75, (s * .5, .1, 1), bend=.4, groove=.5, tip=.7), .5); m.add("fin", leaf(p, (s * 2.6, 20.6, 10.0), (s * 7.6, 20.4, 4.8), 1.7, .6, (s * .5, .1, 1), bend=.3, groove=.5, tip=.7), .4)
    for y, z in ((18.6, 6.8), (15.6, 6.0), (12.6, 5.4)): m.add("fin", leaf(p, (0, y, z), (0, y + 1.0, z - 4.2), 1.6, .55, (1, 0, 0)), .4)
    lids.orb(m, p, **EYE); return m
def wing(p, s): m = Mix(p); m.add("fin", leaf(p, (s * 8.0, 6.0, 1.6), (s * 23.0, 3.4, -5.4), 4.6, .95, (0, 1, .1), bend=-1.2, groove=.4, tip=.75)); return m
def flip(p, s):
    m = Mix(p); m.add("fin", leaf(p, (s * 5.4, 2.6, 6.8), (s * 10.6, .9, 11.8), 2.0, .8, (0, 1, 0))); m.add("fin", leaf(p, (s * 6.0, 2.4, -11.6), (s * 11.4, .9, -16.4), 2.2, .8, (0, 1, 0))); m.d = smax(m.d, .06 - p[:, 1], .2); return m
def tail(p):
    m = Mix(p); m.add("fur", tube(p, ((0, 5.6, -15.4), (0, 4.6, -20.0), (0, 5.6, -24.4)), (4.0, 2.4, 1.5), 8))
    for s in (-1, 1): m.add("fin", leaf(p, (s * .4, 5.4, -23.4), (s * 9.6, 8.0, -31.4), 3.3, .8, (0, 1, .3), bend=.5, groove=.4), .5)
    return m
PARTS = {"body": (body, (-13.6, .2, -19), (13.6, 13, 12), (0, 0, 0), .30), "head": (head, (-10.4, 3, .6), (10.4, 32.4, 21), (0, 8, 6), .40), "tail": (tail, (-11, 1, -33), (11, 10.6, -12), (0, 5, -17), .09)}
two(PARTS, "wing", wing, (6.4, .4, -11), (24, 9, 7), (8, 6, -1), .07); two(PARTS, "leg", flip, (3.4, 0, -18.4), (13, 5, 14), (6, 2, -3), .04)
def paint(nm, b):
    x, y, z = b.p.T; n = b.n; pelt(b, "4d9fcb", "2c679f", "8fd2ea", (14, 9, 14), .55); b.g[:] = .55
    if nm == "body": area(b, st(5.2, 3.8, y), "e6f6fa", .12, g=.5)
    if nm == "head": area(b, st(.35, .75, n[:, 2] - .25 * n[:, 1]) * (y < 20.4) * b.on("fur"), "e6f6fa", .18, g=.5); area(b, (1 - st(.8, 1.1, np.hypot((np.abs(x) - 2.2) / 2.0, (y - 19.8) / 1.3))) * (z > 11), "e6f6fa", .15, g=.5)
    shade(b); w = b.on("scale"); area(b, w, "3a7fb4", dark="27588f", stroke=.5, g=.55); b.over(rgb("9adcf0"), .6 * w * st(.12, .4, b.cv)); w = b.on("fin") * 1.0; area(b, w, "3f8fc4", dark="2b659f", stroke=.4, g=.55); tip = {"head": np.maximum(st(5.4, 8.2, np.abs(x)), 0), "tail": st(26, 30, -z), "body": 0 * x}.get(nm, st(14, 21, np.abs(x)) if nm.startswith("wing") else st(8.4, 11, np.abs(x))); b.over(rgb("ffd98a"), .9 * w * tip); b.over(rgb("b8ecf6"), .45 * w * st(.12, .4, b.cv))
    w = b.on("crest"); area(b, w, "6cc4e4", dark="3f8fc4", stroke=.4, g=.7); b.over(rgb("ffe2a0"), .95 * w * st(6.4, 3.4, z)); area(b, b.on("beak"), "eda84a", dark="c4742e", stroke=.4, g=.5)
    if nm == "head": lids.look(b, iris="d39a34", lidc="4d9fcb", dark="0f1626", **EYE); mouthline(b, 20.2, 14.6, -.16, "8a4e22", .13)
