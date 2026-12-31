"""Уголёк: гранёный чёрный камешек, в трещинах жар, на макушке язык пламени. Гладкая виниловая игрушка. Рост 1, смотрит на +Z"""
from sculpt import *
UNIT, STEP, SCALE, BACK, TRIS, BUMP = 1.0, .010, 1.0, False, 11000, 0.0
_r = np.random.RandomState(11); _i = np.arange(26); _y = 1 - 2 * (_i + .5) / 26; _t = _i * 2.39996 + .55
D = np.c_[np.sqrt(1 - _y ** 2) * np.sin(_t), _y, np.sqrt(1 - _y ** 2) * np.cos(_t)] + _r.uniform(-.13, .13, (26, 3)); D /= np.linalg.norm(D, axis=1, keepdims=True)
D = np.array([d for d in D if d @ V(0, -.12, .99) < .74]); D = np.vstack([D, V(0, -.12, .99)])       # впереди одна большая грань — лицо
CN = V(0, .44, 0)
def cells(p):
    q = (p - CN); u = q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-6); c = u @ D.T; c[:, -1] += .24; s = np.sort(c, axis=1); return s[:, -1] - s[:, -2], u
def body(p):
    m = Mix(p); q = (p - CN) / V(1.10, .98, 1.02); g, u = cells(p); e = ell(p, CN, (.425, .375, .395)); f = np.maximum(np.max(q @ D[:-1].T, axis=1) - .378, q @ D[-1] - .345)
    d = smax(e, f, .05) * .85; m.add("coal", d + .030 * st(.085, .0, g) * st(.2, .34, np.linalg.norm(p - CN, axis=1)))
    for s in (-1, 1): m.add("coal", ell(p, (s * .225, .365, .27), (.085, .065, .07)), .07)
    # пламя: толстые языки, загнутые в одну сторону
    for pts, rad in ((((0, .74, 0), (-.05, .88, 0), (.0, .99, 0), (.085, 1.075, 0)), (.175, .135, .075, .018)), (((-.13, .74, .04), (-.20, .84, .05), (-.185, .93, .05)), (.10, .072, .018)), (((.13, .73, .05), (.20, .80, .05), (.25, .88, .05)), (.10, .068, .018)), (((.0, .73, .14), (-.01, .81, .185), (.03, .88, .20)), (.10, .066, .018)), (((.02, .74, -.15), (.0, .83, -.21), (.03, .92, -.22)), (.11, .072, .018))): m.add("fire", tube(p, pts, rad, 10), .045)
    for a, l, w in ((-.95, .10, .052), (-.25, .07, .046), (.55, .125, .054), (1.25, .08, .05), (2.0, .13, .055), (2.8, .09, .05), (-2.5, .12, .055), (-1.75, .07, .05)):
        s, c = np.sin(a), np.cos(a); m.add("fire", tube(p, ((s * .16, .800, c * .16), (s * .255, .755, c * .245), (s * .325, .755 - l, c * .305)), (w, w, w * .85), 7), .05)
    return m
def leg(s):
    def f(p): m = Mix(p); m.add("coal", tube(p, ((s * .15, .16, .02), (s * .165, .075, .03)), (.075, .070), 4)); m.add("coal", ell(p, (s * .17, .055, .065), (.085, .055, .115)), .05); m.d = smax(m.d, .003 - p[:, 1], .01); return m
    return f
def arm(s):
    def f(p): m = Mix(p); m.add("coal", tube(p, ((s * .38, .40, .06), (s * .47, .345, .10), (s * .51, .265, .15)), (.058, .056, .066), 7)); return m
    return f
PARTS = {"Body": (body, (-.52, .04, -.50), (.52, 1.12, .52), (0, 0, 0), .80)}
for i, s in enumerate((1, -1)): PARTS[f"Leg{i}"] = (leg(s), (s * .16 - .13, 0, -.12), (s * .16 + .13, .25, .22), (s * .15, .16, .02), .05)
for i, s in enumerate((1, -1)): PARTS[f"Arm{i + 2}"] = (arm(s), (min(s * .30, s * .60), .18, -.03), (max(s * .30, s * .60), .48, .25), (s * .38, .40, .06), .05)
def paint(nm, b):
    x, y, z = b.p.T; one = np.ones_like(b.c); coal = b.on("coal"); body = nm == "Body"
    b.c[:] = rgb("3a3340"); b.over(rgb("574c5c"), .7 * st(.1, .95, b.n[:, 1])); b.over(rgb("241d2a"), .7 * st(.95, .45, b.ao)); b.g[:] = .5; b.body = coal * 1.0
    if body:
        g, u = cells(b.p); far = coal * st(.2, .34, np.linalg.norm(b.p - CN, axis=1)); hot = st(.055, .022, g) * far * st(.62, .30, y); b.over(rgb("ff7a26"), hot); b.over(rgb("ffd060"), hot * st(.026, .006, g)); b.lit += hot * .55; b.body *= 1 - hot
        w = b.on("fire"); k = st(.66, 1.0, y); c = mix(one * rgb("ff9a2e"), rgb("ffd75a"), st(.72, .90, y)); c = mix(c, rgb("ff6a2c"), .75 * st(.93, 1.07, y)); c = mix(c, rgb("f2601f"), .75 * st(.92, .45, b.ao)); b.c[w] = c[w]; b.lit[w] = .10; b.g[w] = .7
        fr = st(.05, .2, b.n[:, 2]) * (z > .1) * coal
        for s in (-1, 1): bead(b, s * .150, .475, .040, .052, fr, ring=rgb("fff3dc")); cheek(b, s * .245, .365, .050, .030, fr, rgb("ff6a4e"), tilt=-s * 8)
        smile(b, .036, .385, .024, .0085, fr, rgb("ffb35a"))
