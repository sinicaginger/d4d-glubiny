"""Гоблины: общее тело и лицо. Детёныш — лопоухая игрушка, взрослый — жилистый сутулый разбойник. Одежда и оружие — в своей фигуре"""
from mobkit import *
from wild import *
import lids
BACK, SHUT = False, ""
EYE = dict(c=(2.05, 29.9, 9.0), n=(.50, -.02, .86), r=1.28, ry=.92, up=.72, slope=.26, sink=.55)
# ── детёныш ──
def y_head(m, p, ears=True):
    m.add("skin", ell(p, (0, 18.2, .6), (7.9, 6.3, 6.8))); m.add("skin", ell(p, (0, 15.4, 2.6), (5.8, 3.6, 5.0)), 1.6); m.add("skin", ell(p, (0, 17.0, 7.9), (1.35, 1.15, 1.7)), .8)
    for s in (-1, 1): m.add("ear", leaf(p, (s * 6.6, 18.4, .4), (s * 16.4, 21.6, -2.0), 3.0, 1.0, (s * .1, .1, 1), bend=-.6, groove=.7, tip=.62), .7)
def y_body(m, p, nm="cloth"):
    x, y, z = p.T; r = np.hypot(x, z / .9); th = np.arctan2(x, z); m.add("skin", tube(p, ((0, 13, .2), (0, 10, .2)), (3.0, 3.0), 3), .5); m.add(nm, smax(smax(r - (4.0 + .16 * (12.4 - y) + .22 * np.sin(th * 6)), y - 12.4, 1.6), 4.2 + .5 * np.sin(th * 6) - y, .6) * .85, .3); m.add("belt", ring(p, (0, 7.6, .1), 4.65, .72, .92), .15); m.add("brass", ell(p, (0, 7.6, 5.0), (1.1, .95, .6)), .1)
def y_arm(p, s, hold=None):
    m = Mix(p); m.add("sleeve", tube(p, ((s * 4.0, 11.2, .4), (s * 5.9, 9.4, .9)), (1.6, 1.75), 4)); m.add("skin", tube(p, ((s * 5.8, 9.4, .9), (s * 7.2, 7.2, 2.6)), (1.15, 1.2), 4), .3); m.add("skin", ell(p, (s * 7.4, 6.8, 3.2), (1.55, 1.45, 1.55)), .4)
    if hold: hold(m, p, V(s * 7.4, 6.8, 3.2))
    return m
def y_leg(p, s): m = Mix(p); m.add("pants", tube(p, ((s * 2.2, 5.4, .1), (s * 2.4, 2.4, .2)), (1.75, 1.6), 4)); m.add("boot", ell(p, (s * 2.5, 1.4, 1.1), (1.95, 1.45, 2.8)), .3); m.add("boot", ell(p, (s * 2.5, 1.9, 3.6), (1.0, .95, 1.0)), .8); m.d = smax(m.d, .06 - p[:, 1], .2); return m
def y_parts(body, l, r, hi=(17, 27, 10), lo=(-17, 3.4, -11), al=(3, 2.4, -2.4), ah=(10.4, 13.6, 9), share=.68):
    P = {"Body": (body, lo, hi, (0, 0, 0), share)}; P["ArmR"] = ((lambda p: y_arm(p, 1, r)), al, ah, (4.2, 11.2, .4), .11); P["ArmL"] = ((lambda p: y_arm(p, -1, l)), (-ah[0], al[1], al[2]), (-al[0], ah[1], ah[2]), (-4.2, 11.2, .4), .11); side(P, "Leg", y_leg, (.2, 0, -2), (4.9, 7.2, 5), (2.2, 5.6, .1), .05); return P
def y_paint(nm, b, cloth, trim, skin="7cb84e", mask=None):
    x, y, z = b.p.T; coat(b, skin, "a9dc72", "5f9a48", "356040", 2, 25, g=.5); fold(b, .8); d = rgb(cloth)
    dye(b, b.on("cloth", "sleeve"), cloth, g=.35); b.over(d * .62, .6 * b.on("cloth", "sleeve") * st(.95, .5, b.ao)); b.over(d + (1 - d) * .3, .6 * b.on("cloth", "sleeve") * st(.08, .25, b.cv)); dye(b, b.on("pants"), "6b5140", g=.3); dye(b, b.on("boot"), "8a5638", "ad7448", "5e3a2c", 0, 3, g=.5); dye(b, b.on("belt"), "4f3530", g=.45); dye(b, b.on("brass"), "f0b84a", "ffe08c", "b57a34", 5, 9, g=.9); dye(b, b.on("trim"), trim, g=.4)
    if nm == "Body":
        dye(b, b.on("ear") * st(.03, -.04, b.cv) * (b.n[:, 2] > .1), "f2a08e", g=.4); fr = front(b, "skin", z=3); face(b, fr, 3.3, 18.6, 1.08, 5.2, 16.2, 1.2, col="f08a62", ry=1.25); smile(b, 2.1, 14.3, .7, .15, front(b, "skin", z=3), rgb("27381f"))
        for s, h in ((1, 1.0),): k = (np.abs(x - 1.25) < .42 * np.clip((14.7 - y + .0) / 1.0 + .2, 0, 1)) * (y > 13.95 - .0) * (y < 14.9) * front(b, "skin", z=3) * 0; b.over(np.ones(3), k)
# ── взрослый ──
def limb2(m, p, nm, pts, r, k=.4, n=10): m.add(nm, tube(p, pts, r, n), k)
def g_head(m, p, ears=True):
    m.add("skin", ell(p, (0, 30.0, 5.0), (3.9, 4.1, 4.4))); m.add("skin", ell(p, (0, 27.4, 6.6), (2.9, 2.5, 3.2)), 1.4); m.add("skin", ell(p, (0, 26.0, 8.4), (1.5, 1.0, 1.2)), .9)
    m.add("skin", tube(p, ((0, 30.4, 8.8), (0, 29.2, 11.4), (0, 27.4, 12.6), (0, 26.9, 12.2)), (.75, 1.05, .95, .5), 9), .7)
    for s in (-1, 1): m.add("skin", ell(p, (s * .85, 28.0, 11.2), (.7, .6, .8)), .35); m.add("skin", ell(p, (s * 2.5, 28.0, 7.8), (1.3, 1.0, 1.4)), .9); m.add("skin", tube(p, ((s * .6, 31.3, 9.1), (s * 2.2, 32.0, 8.6), (s * 3.7, 31.4, 6.8)), (.45, .62, .4), 7), .45); m.add("ear", leaf(p, (s * 3.3, 29.8, 4.4), (s * 14.0, 33.0, .6), 2.5, .8, (s * .15, .1, 1), bend=-.7, groove=.7, tip=.55), .6)
    m.d = smax(m.d, ell(p, (0, 26.7, 9.7), (1.9, .10, 1.2)) * -1, .12); m.add("tooth", cone(p, (1.15, 26.5, 9.2), (1.35, 27.8, 9.6), .30, .06), .05); m.add("tooth", cone(p, (-1.15, 26.5, 9.2), (-1.35, 27.5, 9.6), .28, .06), .05); lids.orb(m, p, fur="skin", **EYE)
def g_torso(m, p, nm="cloth", hem=10.5):
    x, y, z = p.T; m.add("skin", tube(p, ((0, 25.0, 1.4), (0, 27.6, 3.6)), (1.9, 1.9), 4), .6); m.add(nm, ell(p, (0, 21.8, -.2), (4.9, 4.2, 3.7))); m.add(nm, ell(p, (0, 24.0, -1.6), (3.9, 2.6, 2.9)), 1.6); m.add(nm, tube(p, ((0, 20, -.2), (0, 15.4, .2)), (3.6, 3.0), 4), 2.0)
    r = np.hypot(x, z / .86); th = np.arctan2(x, z); R = 3.2 + .22 * (16 - y) + .30 * np.sin(th * 7); m.add(nm, smax(smax(np.abs(r - R) - .34, y - 16.4, .3), hem + .9 * np.sin(th * 5 + 1) - y, .3) * .8, .4); m.add("pants", ell(p, (0, 14.4, 0), (3.2, 2.5, 2.7)), .3); m.add("belt", ring(p, (0, 15.9, .1), 3.35, .75, .88), .15); m.add("brass", smax(ell(p, (0, 15.9, 3.3), (1.15, 1.15, .7)), -ell(p, (0, 15.9, 3.8), (.6, .6, .7)), .1), .1)
def g_arm(p, s, hold=None, pose=((5.0, 23.0, -.4), (7.6, 18.0, -1.0), (8.0, 14.0, 3.4))):
    m = Mix(p); a, e, h = [V(s * q[0], q[1], q[2]) for q in pose]; limb2(m, p, "skin", (tuple(a), tuple((a + e) / 2 + V(s * .3, 0, -.3)), tuple(e)), (1.55, 1.35, 1.0)); limb2(m, p, "skin", (tuple(e), tuple((e + h) / 2), tuple(h)), (1.05, 1.2, .8)); m.add("sleeve", tube(p, (tuple(a + V(-s * .6, .6, 0)), tuple(a * .55 + e * .45)), (2.1, 1.75), 4), .3); u = (h - e) / np.linalg.norm(h - e)
    for k in (.42, .60, .78): m.add("wrap", tube(p, (tuple(e + (h - e) * k - u * .4), tuple(e + (h - e) * k + u * .4)), (1.32, 1.32), 2, sm=False), .15)
    c = h + u * 1.0; m.add("skin", ell(p, tuple(c), (1.15, 1.25, 1.3)), .4)
    for k in (-.75, 0, .75): m.add("skin", tube(p, (tuple(c + V(s * .5, k, .7)), tuple(c + V(-s * .2, k * 1.05, 1.7)), tuple(c + V(-s * 1.1, k, 1.1))), (.48, .44, .36), 6), .2)
    if hold: hold(m, p, c)
    return m
def g_leg(p, s):
    m = Mix(p); limb2(m, p, "pants", ((s * 2.1, 14.4, 0), (s * 3.4, 11.4, 1.2), (s * 3.4, 8.0, 1.7)), (2.2, 2.0, 1.45)); limb2(m, p, "skin", ((s * 3.4, 8.2, 1.7), (s * 3.3, 5.0, .2), (s * 3.3, 2.2, -.3)), (1.1, 1.1, .8)); m.add("wrap", tube(p, ((s * 3.3, 5.8, .5), (s * 3.3, 2.0, -.3)), (1.35, 1.15), 3), .2)
    m.add("boot", ell(p, (s * 3.4, 1.2, 1.2), (1.5, 1.2, 3.0)), .5); m.add("boot", tube(p, ((s * 3.4, 1.2, 3.4), (s * 3.4, 1.8, 4.8), (s * 3.4, 3.0, 5.0)), (.95, .6, .2), 6), .6); m.d = smax(m.d, .06 - p[:, 1], .15); return m
def g_parts(body, l, r, lo, hi, al=(2.6, 9, -4), ah=(11, 26, 8), rl=None, rh=None, pl=None, pr=None, share=.64):
    k = dict(pose=pl) if pl else {}; q = dict(pose=pr) if pr else {}; rl, rh = rl or al, rh or ah; P = {"Body": (body, lo, hi, (0, 0, 0), share)}; P["ArmR"] = ((lambda p: g_arm(p, 1, r, **q)), rl, rh, (5.0, 23.0, -.4), .12); P["ArmL"] = ((lambda p: g_arm(p, -1, l, **k)), (-ah[0], al[1], al[2]), (-al[0], ah[1], ah[2]), (-5.0, 23.0, -.4), .12); side(P, "Leg", g_leg, (0, 0, -3), (6, 16.8, 6), (2.1, 14.4, 0), .06); return P
def g_paint(nm, b, cloth, dark, trim, skin="6f9a48", iris="e8b83a"):
    x, y, z = b.p.T; pelt(b, skin, "49703a", "a4c46a", (11, 7, 11), .5); shade(b, 1.0)
    if nm == "Body": b.over(rgb("c07a58"), .45 * np.exp(-((z - 12.0) / 1.6) ** 2 - ((y - 28.2) / 1.6) ** 2) * b.on("skin")); inner(b, "c98a6a")
    w = b.on("cloth", "sleeve"); area(b, w, cloth, dark=dark, stroke=.7, g=.25); d = rgb(cloth); b.over(d + (1 - d) * .3, .5 * w * st(.10, .3, b.cv)); b.over(rgb(dark), .6 * w * st(.95, .5, b.ao)); area(b, b.on("trim"), trim, stroke=.6, g=.3); area(b, b.on("pants"), "5a4a44", dark="342a30", stroke=.7, g=.2); area(b, b.on("wrap"), "c9b48c", dark="86704e", stroke=.8, g=.2); b.over(rgb("6a5640"), .7 * b.on("wrap") * st(.96, .6, b.ao)); area(b, b.on("boot"), "70482f", dark="3e2822", stroke=.6, g=.4); area(b, b.on("belt"), "4a322a", dark="2a1c1e", g=.4); area(b, b.on("brass"), "cf9a42", dark="80562a", g=.85); area(b, b.on("tooth"), "f6ecd2", g=.6); area(b, b.on("wood"), "8a5c3a", dark="54351f", stroke=.8, g=.3); area(b, b.on("steel"), "b4bcc8", dark="727c90", stroke=.4, g=.95); area(b, b.on("feather"), "f0ead8", dark="b8a890", stroke=.6)
    if nm == "Body": lids.look(b, iris=iris, lidc="6a9044", rim=.35, **EYE); b.over(rgb("2a1c1c"), (1 - st(.10, .24, np.abs(y - 26.72 - .06 * x * x))) * (z > 8.4) * (np.abs(x) < 2.2) * b.on("skin"))
def bow(m, p, c, H, D, r, z0=0.0, tilt=0.0):
    """лук: дуга в плоскости y–z, тетива сзади. c — где держит рука"""
    a = np.linspace(-1, 1, 17); f = lambda t: V(tilt * t * H, t * H, -D * abs(t) ** 1.7 + (.9 * D * .55 * max(0, abs(t) - .8) / .2)); m.add("wood", tube(p, [tuple(c + f(t)) for t in a], (r * .55, r, r * 1.15, r, r * .55), 34), .15); m.add("wrap", tube(p, (tuple(c + V(0, -1.3, 0)), tuple(c + V(0, 1.3, 0))), (r * 1.4, r * 1.4), 3), .1); e = f(.93); m.add("string", tube(p, (tuple(c + e), tuple(c + V(-e[0], -e[1], e[2]))), (.16, .16), 2, sm=False))
def quiver(m, p, a, c, r, k=1.0):
    a, c = V(*a), V(*c); u = (c - a) / np.linalg.norm(c - a); m.add("belt", tube(p, (tuple(a), tuple(c)), (r * .85, r), 3), .15); m.add("brass", tube(p, (tuple(c - u * .3), tuple(c + u * .3)), (r * 1.12, r * 1.12), 2, sm=False), .1)
    for i, (dx, dz) in enumerate(((-.45, .2), (.4, .35), (.05, -.45))): o = c + V(dx, 0, dz) * r; t = o + u * (2.6 + .7 * i) * k; m.add("wood", tube(p, (tuple(o), tuple(t)), (.22 * k, .22 * k), 2), .05); m.add("feather", leaf(p, tuple(t - u * 1.2 * k), tuple(t + u * 1.6 * k), .85 * k, .28 * k, (.4, .2, 1), tip=.9), .05)
def hood(m, p, c, r, face_c, face_r, tip, nm="cloth", k=.5):
    h = ell(p, c, r); T = V(*tip); C = V(*c); h = smin(h, tube(p, (tuple(C + (T - C) * .35), tuple(C + (T - C) * .75), tip), (r[0] * .62, r[0] * .32, .25), 8), r[0] * .35); m.add(nm, smax(h, -ell(p, face_c, face_r), k), .15)
