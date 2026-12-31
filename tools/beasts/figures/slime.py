"""Слизень: пухлая капля с хвостиком-завитком, внизу наплыв. Гладкая виниловая игрушка. Рост 1, смотрит на +Z"""
from sculpt import *
UNIT, STEP, SCALE, BACK, TRIS, BUMP = 1.0, .011, 1.0, False, 7000, 0.0
B = rgb("ff99a8")
DR = [(a, r, y) for a, r, y in zip(np.radians([24, 84, 138, 196, 250, 318]), (.15, .12, .16, .13, .15, .13), (.075, .055, .08, .06, .075, .06))]
def body(p):
    m = Mix(p); m.add("jelly", ell(p, (0, .375, 0), (.51, .365, .48)))
    for a, r, y in DR: m.add("jelly", ell(p, (np.sin(a) * .40, y, np.cos(a) * .375), (r, y, r)), .13)     # наплыв у земли
    m.add("jelly", tube(p, ((0, .64, 0), (-.015, .79, -.01), (.01, .885, -.01), (.085, .935, -.005), (.15, .895, 0)), (.20, .125, .088, .070, .050), 14), .20)
    for s in (-1, 1): m.add("jelly", ell(p, (s * .30, .30, .31), (.13, .10, .11)), .14)      # щёки
    m.d = np.maximum(m.d, .004 - p[:, 1]); return m
PARTS = {"Body": (body, (-.62, 0, -.60), (.62, 1.03, .60), (0, 0, 0), 1.0)}
def paint(nm, b):
    x, y, z = b.p.T; fr = st(.05, .2, b.n[:, 2]) * (z > 0); b.body[:] = 1
    b.c[:] = B; b.over(rgb("f77796"), .75 * st(.45, .95, y)); b.over(rgb("ffc2c4"), .8 * st(.38, .03, y)); b.mul(rgb("e0688c"), .6 * st(.95, .5, b.ao)); b.g[:] = .62
    for s in (-1, 1): bead(b, s * .205, .455, .046, .062, fr); cheek(b, s * .325, .345, .062, .036, fr, tilt=-s * 8)
    # открытый рот с язычком и одним зубиком
    mx, my = x / .058, (y - .362) / .075; e = 1.3 / (b.ppm * .06); r = np.maximum(np.sqrt(mx ** 2 + np.minimum(my, 0) ** 2), 0); k = (1 - st(1 - e, 1 + e, r)) * (1 - st(.10 - e, .10 + e, my + .12 * mx ** 2)) * fr
    b.over(rgb("6d1830"), k); b.over(rgb("ff6f7c"), k * (1 - st(.85, .95, np.hypot(mx / .72, (my + .95) / .55)))); b.over(rgb("fffaf0"), k * (np.abs(mx - .42) < .20 * np.clip(1 + (my + .02) / .40, 0, 1)) * (my > -.42)); b.body *= 1 - k
