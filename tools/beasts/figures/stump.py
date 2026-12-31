"""Пенёк: толстые гладкие валики коры, срез с кольцами, моховая шапка каплями, росток, корни-лапы. Гладкая виниловая игрушка. Рост 1, смотрит на +Z"""
from sculpt import *
UNIT, STEP, SCALE, BACK, TRIS, BUMP = 1.0, .010, 1.0, False, 12000, 0.0
NB = 11
def flute(th): a = th * NB / 2 + np.pi / 2 + .35 * np.sin(th * 2 + 1); return np.abs(np.sin(a))         # 1 — вершина валика, 0 — щель
def rad(y): return .355 + .065 * st(.42, .06, y) + .022 * st(.55, .80, y)
def face_k(th, y): return np.exp(-(th / .82) ** 4) * st(.20, .30, y) * st(.70, .60, y)
def trunk(p):
    m = Mix(p); th = np.arctan2(p[:, 0], p[:, 2]); y = p[:, 1]; r = np.hypot(p[:, 0], p[:, 2]); f = flute(th); fk = face_k(th, y)
    R = rad(y) + .050 * (np.sqrt(f + .02) - .80) * (1 - fk) + .012 * fk
    top = .775 + .030 * np.sqrt(f + .02); d = smax(smax(r - R, y - top, .07), .10 - y, .10) * .8; d = smax(d, -np.maximum(r - (rad(y) - .075), .742 - y), .035); m.add("bark", d)
    rr = r + .012 * np.sin(th * 3); m.add("wood", smax(np.maximum(r - (rad(y) - .070), .60 - y), y - .752 - .010 * np.cos(rr * 58), .02) * .8 if True else 0); m.d = np.maximum(m.d, .09 - y)
    for s in (-1, 1): m.add("bark", ell(p, (s * .235, .345, .30), (.085, .065, .07)), .09); m.add("lid", tube(p, ((s * .095, .640, .372), (s * .165, .660, .362), (s * .225, .640, .335)), (.018, .026, .018), 8), .02)
    m.add("bark", tube(p, ((-.30, .50, -.12), (-.45, .57, -.16)), (.085, .070), 3), .05); m.add("cut", ell(p, (-.468, .578, -.165), (.03, .052, .052)), .012)
    # моховая шапка: толстые капли через край
    for a, l, w in ((.50, .13, .062), (.82, .23, .075), (1.18, .15, .066), (1.52, .27, .078), (1.90, .17, .066), (2.25, .11, .055)):
        s, c = np.sin(a), np.cos(a); m.add("moss", tube(p, ((s * .27, .800, c * .27), (s * .375, .800, c * .375), (s * .415, .80 - l * .5, c * .415), (s * .408, .80 - l, c * .408)), (w * .85, w, w * .80, w * .92), 9), .05)
    # грибочки
    for a, yy, q, h in ((-.98, .60, .088, .355), (-.72, .50, .056, .360)):
        o = V(np.sin(a), 0, np.cos(a)); c = o * h + V(0, yy, 0); m.add("stem", tube(p, (c - o * .03, c + o * .06, c + o * .075 + V(0, .05, 0)), (q * .42, q * .40, q * .38), 6), .012); cc = c + o * .075 + V(0, .055, 0); m.add("cap", smax(ell(p, cc, (q, q * .82, q)), cc[1] - .002 - y, .03), .006)
    # росток с толстыми листьями
    m.add("sprout", tube(p, ((-.03, .74, .02), (-.04, .86, .02), (-.025, .93, .02)), (.034, .024, .024), 7), .03)
    leaf(m, p, V(-.03, .925, .02), V(.86, .42, .16), .235, "leafa"); leaf(m, p, V(-.03, .925, .02), V(-.84, .50, .12), .185, "leafb"); return m
def leaf(m, p, o, d, L, nm):
    d = d / np.linalg.norm(d); s = np.cross(d, V(0, 1, 0)); s /= np.linalg.norm(s); u = np.cross(s, d); q = p - o; t = q @ d; h = q @ u + .9 * t * t; v = q @ s; T = np.stack([t, h, v], -1); m.add(nm, smax(ell(T, (L * .52, 0, 0), (L * .54, L * .15, L * .33)), -(np.hypot(v, h - L * .15) - L * .045), .02) * .8, .012)
def leg(sx, sz):
    ct = V(sx * .215, 0, sz * .20); a = np.arctan2(ct[0], ct[2])
    def f(p):
        m = Mix(p); m.add("bark", tube(p, (ct * .92 + V(0, .20, 0), ct + V(0, .10, 0), ct * 1.10 + V(0, .070, 0)), (.095, .092, .095), 6))
        for t in (-.55, .1, .75) if sx > 0 else (-.75, -.1, .55): o = V(np.sin(a * .7 + t), 0, np.cos(a * .7 + t)) if sz > 0 else V(np.sin(a + t), 0, np.cos(a + t)); m.add("bark", tube(p, (ct * 1.08 + V(0, .06, 0), ct * 1.08 + o * .105 + V(0, .045, 0)), (.055, .042), 3), .035)
        m.d = smax(m.d, .003 - p[:, 1], .01); return m
    return f
def arm(s):
    def f(p):
        m = Mix(p); m.add("bark", tube(p, ((s * .37, .43, .06), (s * .47, .42, .09), (s * .545, .345, .14), (s * .575, .285, .19)), (.072, .060, .054, .056), 9))
        for q in ((.635, .245, .195), (.605, .235, .262), (.545, .225, .235)): m.add("bark", tube(p, ((s * .575, .285, .19), (s * q[0], q[1], q[2])), (.038, .026), 3), .02)
        return m
    return f
PARTS = {"Body": (trunk, (-.60, .06, -.56), (.60, 1.14, .60), (0, 0, 0), .74)}
for i, (sx, sz) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1))): PARTS[f"Leg{i}"] = (leg(sx, sz), (sx * .215 - .26, 0, sz * .20 - .26), (sx * .215 + .26, .32, sz * .20 + .26), (sx * .2, .17, sz * .19), .04)
for i, s in enumerate((1, -1)): PARTS[f"Arm{i + 4}"] = (arm(s), (min(s * .28, s * .70), .17, -.05), (max(s * .28, s * .70), .54, .33), (s * .39, .42, .07), .05)
def paint(nm, b):
    x, y, z = b.p.T; th = np.arctan2(x, z); body = nm == "Body"; fr = st(.05, .2, b.n[:, 2]) * (z > .1) * body; o = b.on("bark", "lid"); r = np.hypot(x, z); one = np.ones_like(b.c)
    b.c[:] = rgb("b98058"); b.over(rgb("d9a878"), .7 * st(.35, .75, y)); b.over(rgb("925b41"), .6 * st(.26, .0, y)); b.g[:] = .28
    if body: k = st(.42, .05, flute(th)) * (1 - face_k(th, y)); b.over(rgb("6f3f30"), .85 * k * o); b.over(rgb("dcae80"), .45 * face_k(th, y) * (z > 0)); b.over(rgb("e6bd90"), .5 * st(.70, .80, y) * o)
    b.over(rgb("8a5238"), 1.0 * b.on("lid")); b.over(rgb("70402f"), .65 * st(.95, .45, b.ao))
    rr = r + .012 * np.sin(th * 3); w = b.on("wood"); c = mix(mix(one * rgb("fbe0ae"), rgb("dba466"), st(.1, -.7, np.cos(rr * 58))), rgb("b87d4c"), .6 * st(.9, .5, b.ao)); b.c[w] = c[w]; w = b.on("cut"); b.c[w] = mix(one * rgb("fbe0ae"), rgb("dba466"), st(.2, -.4, np.cos(np.linalg.norm(b.p - V(-.468, .578, -.165), axis=1) * 190)))[w]
    w = b.on("moss"); b.c[w] = mix(mix(one * rgb("86bf4a"), rgb("b9e066"), st(.0, .9, b.n[:, 1])), rgb("4f8d3f"), .75 * st(.9, .4, b.ao))[w]; b.g[w] = .55
    w = b.on("leafa", "leafb", "sprout"); b.c[w] = mix(mix(one * rgb("7cc64c"), rgb("b4e763"), st(-.1, .9, b.n[:, 1])), rgb("549a44"), .7 * st(.85, .4, b.ao))[w]; b.g[w] = .6
    w = b.on("stem"); b.c[w] = mix(one * rgb("fff0d8"), rgb("dfc09c"), st(.9, .4, b.ao))[w]; w = b.on("cap"); c = mix(one * rgb("ee5a48"), rgb("ff8a63"), st(.2, .95, b.n[:, 1]))
    for a, yy, q, h in ((-.98, .60, .088, .355), (-.72, .50, .056, .360)):
        u = V(np.sin(a), 0, np.cos(a)); cc = u * (h + .075) + V(0, yy + .055, 0); t = V(u[2], 0, -u[0])
        for e, f_, sz in ((0, .62, .22), (.62, .42, .17), (-.62, .40, .19)): d = u * .75 + t * e + V(0, f_, 0); d = d / np.linalg.norm(d) * V(q, q * .82, q)[:] ; c = mix(c, rgb("fff4e2"), 1 - st(.9, 1.05, np.linalg.norm(b.p - cc - d, axis=1) / (q * sz * 1.3)))
    b.c[w] = mix(c, rgb("f7d9bd"), st(-.3, -.6, b.n[:, 1]))[w]; b.g[w] = .7; b.body = o * 1.0
    if body:
        fr = fr * o
        for s in (-1, 1): bead(b, s * .155, .500, .043, .058, fr); cheek(b, s * .245, .385, .052, .031, fr, rgb("ee6a5c"), tilt=-s * 8)
        smile(b, .042, .425, .030, .0085, fr)
