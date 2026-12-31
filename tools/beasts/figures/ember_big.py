"""Уголёк взрослый: угольный зверь-гора. Мощные передние лапы, трещины с жаром, грива из пламени, каменная челюсть"""
from mobkit import *
from wild import *
import lids
BACK, SHUT = False, ""

STEP, TRIS, SCALE = .24, 19000, .033
PIT = (2.0, 20.4, 12.9, (1.15, .80, 1.8))
def body(p):
    m = Mix(p); m.add("coal", rock(p, (0, 16.0, 0), (8.6, 7.2, 7.4), 5)); m.add("coal", rock(p, (0, 10.6, -6.0), (6.0, 5.0, 6.0), 9), .5); m.add("coal", rock(p, (0, 19.2, 9.0), (5.2, 4.7, 4.9), 8, .9), .5); m.add("coal", rock(p, (0, 16.0, 11.2), (4.3, 2.4, 3.9), 19), .4); m.add("coal", tube(p, ((-4.0, 21.4, 12.0), (0, 22.0, 13.7), (4.0, 21.4, 12.0)), (.8, 1.1, .8), 8), .5)
    for s in (-1, 1): m.add("coal", rock(p, (s * 7.4, 18.2, .8), (4.2, 4.2, 4.4), 11 + s), .4); m.add("coal", tube(p, ((s * 3.4, 22.4, 9.0), (s * 7.4, 24.4, 10.0), (s * 9.0, 28.4, 11.8)), (1.6, 1.25, .12), 9), .4); m.add("coal", cone(p, (s * 2.4, 17.0, 14.2), (s * 2.7, 19.6, 14.8), .65, .08), .2)
    for i, (x, y, z, h, r) in enumerate(((0, 23.0, 7.0, 6.6, 2.4), (-2.8, 21.0, 3.4, 7.6, 2.6), (2.8, 21.0, 3.0, 8.4, 2.6), (0, 21.6, .4, 9.6, 3.0), (-3.0, 20.6, -2.6, 7.4, 2.5), (3.0, 20.2, -3.0, 6.8, 2.4), (0, 18.4, -5.8, 7.0, 2.6), (0, 14.6, -9.4, 5.6, 2.2))): m.add("fire", tube(p, ((x, y - 1.6, z), (x * 1.3 + .6 * (-1) ** i, y + h * .5, z - h * .30), (x * 1.2, y + h, z - h * .62)), (r, r * .75, .12), 10), .8)
    pits(m, p, *PIT, .3); return m
def leg(p, s): m = Mix(p); m.add("coal", rock(p, (s * 4.6, 7.0, -7.4), (3.3, 4.4, 3.9), 41 + s)); m.add("coal", rock(p, (s * 4.9, 2.4, -6.0), (3.4, 2.7, 4.3), 61 + s), .5); m.d = smax(m.d, .06 - p[:, 1], .25); return m
def arm(p, s): m = Mix(p); m.add("coal", rock(p, (s * 9.4, 12.4, 2.4), (3.3, 4.8, 3.5), 21 + s)); m.add("coal", rock(p, (s * 10.2, 5.4, 4.2), (4.3, 5.0, 4.4), 31 + s), .5); [m.add("coal", rock(p, (s * 10.2 + q * 2.3, 1.6, 8.0), (1.5, 1.5, 2.0), 51 + int(q * 3) + s), .3) for q in (-1, 0, 1)]; m.d = smax(m.d, .06 - p[:, 1], .25); return m
PARTS = {"Body": (body, (-13, 4.6, -18), (13, 33.4, 17.4), (0, 0, 0), .64)}
P_ = {}; two(P_, "leg", leg, (.6, 0, -12.4), (9.2, 12.4, -.6), (4.4, 9.6, -7), .08); two(P_, "arm", arm, (5.0, 0, -2.4), (15.6, 18.4, 11), (8.6, 16.0, 1.4), .10)
PARTS["Leg0"], PARTS["Leg1"], PARTS["Arm2"], PARTS["Arm3"] = P_["leg_l"], P_["leg_r"], P_["arm_l"], P_["arm_r"]
def paint(nm, b):
    x, y, z = b.p.T; n = b.n; pelt(b, "3c343e", "1a141e", "6a5c66", (7, 7, 7), .7); b.g[:] = .4; b.over(rgb("8a7884"), .6 * st(.06, .26, b.cv)); q = np.minimum(np.abs(noise(b.p / 20, 5.5, 3)), np.abs(noise(b.p / 20, 7.5, 7))); w = b.on("coal") * st(1.0, .2, n[:, 1]); hot = w * np.maximum(st(.085, .03, q) * st(.1, .5, noise(b.p / 20, 3, 12) + .45), .9 * st(.72, .45, b.ao)); b.over(rgb("ee5a20"), hot); b.over(rgb("ffd060"), hot * st(.045, .012, q)); b.lit = np.maximum(b.lit, .5 * hot); b.body *= 1 - hot
    f = b.on("fire"); t = st(16, 31, y + .35 * z); c = mix(np.ones_like(b.c) * rgb("ffd65c"), rgb("ff8a2c"), st(.15, .6, t)); c = mix(c, rgb("e03c20"), .9 * st(.6, 1, t)); c = mix(c, rgb("fff0a0"), .5 * st(.10, .3, b.cv)); b.c[f] = c[f]; b.lit[f] = .22; b.g[f] = .5; b.body[f] = 0
    if nm == "Body": glowpits(b, *PIT, "ffb83c", "fff4c0", "20100e", .85, .9); k = (1 - st(.12, .28, np.abs(y - 17.8 + .03 * x * x))) * (z > 10.5) * (np.abs(x) < 4.4); b.over(rgb("ff8a2c"), .9 * k); b.lit = np.maximum(b.lit, .4 * k)
