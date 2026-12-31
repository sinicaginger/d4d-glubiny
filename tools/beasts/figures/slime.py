"""Слизень: капля крема с завитком, стекает на землю каплями. Рост 1, смотрит на +Z"""
from sculpt import *
UNIT, STEP, SCALE, BACK, TRIS, BUMP = 1.0, .010, 1.0, False, 7000, 2.4
B = rgb("ff99a8"); EY = rgb("2a1220")
DR = [(a, r, y) for a, r, y in zip(np.radians([8, 52, 97, 140, 187, 228, 271, 318]), (.085, .11, .075, .12, .09, .115, .08, .10), (.05, .07, .045, .075, .055, .07, .05, .065))]
def body(p):
    m = Mix(p); th = np.arctan2(p[:, 0], p[:, 2]); m.add("jelly", ell(p, (0, .385, 0), (.475, .385, .455))); m.add("jelly", ell(p, (0, .245, .01), (.53, .245, .51)), .12)
    for a, r, y in DR: m.add("jelly", ell(p, (np.sin(a) * .47, y, np.cos(a) * .45), (r, y * 1.02, r)), .10)
    m.add("jelly", tube(p, ((0, .66, 0), (-.012, .80, -.02), (.02, .895, -.03), (.09, .945, -.025), (.125, .915, -.02)), (.20, .115, .075, .048, .018), 14), .16)
    for s in (-1, 1): m.add("jelly", ell(p, (s * .285, .345, .345), (.10, .075, .08)), .10)      # щёчки
    # складки завитка
    y = p[:, 1]; k = st(.66, .76, y) * st(.96, .88, y); m.d = m.d + .010 * k * np.cos((y * 46 + th * 1.0)); return m
PARTS = {"Body": (body, (-.62, 0, -.60), (.62, 1.0, .60), (0, 0, 0), 1.0)}
def paint(nm, b):
    x, y, z = b.p.T; n = b.n; th = np.arctan2(x, z); fr = (n[:, 2] > .15) * (z > 0); b.body[:] = 1
    br = noise(np.c_[th * 3.2, y * 15 + .8 * np.sin(th * 3), z * 0], 1, 1); br2 = noise(np.c_[th * 7, y * 34, z * 0], 1, 2); soft = noise(b.p, 5, 3)
    b.c[:] = B; b.over(rgb("f2668a"), .85 * st(.42, .92, y + .03 * br)); b.over(rgb("ffd3d2"), .85 * st(.36, .04, y + .03 * br)); b.over(rgb("fff0e6"), .55 * st(.13, .02, y))
    b.over(rgb("ff86a0"), .30 * st(.2, 1.2, br)); b.over(rgb("ffc9d0"), .35 * st(.3, 1.4, -br)); b.over(rgb("ffe4e6"), .22 * st(.8, 1.6, br2))
    b.mul(rgb("d9507e"), .85 * st(.97, .45, b.ao)); b.over(rgb("e2557f"), .55 * st(.0, -.16, b.cv - .0)); b.over(rgb("fff2f2"), .55 * st(.10, .30, b.cv) * st(.5, .7, y))
    # штрихи кистью в тени
    hk = np.sin((th * .42 + y) * 150 + soft * 1.2); b.mul(rgb("cf4a78"), .30 * st(.2, .8, hk) * st(.86, .6, b.ao))
    # свет внутри: полумесяц у дна
    q = np.exp(-((y - .15 - .02 * np.cos(th * 2)) / .035) ** 2) * st(-.2, .5, np.cos(th - .5)); b.over(rgb("fff6ea"), .55 * q)
    # пузырьки
    for a, yy, r in ((-1.05, .56, .030), (-.86, .63, .017), (1.15, .30, .026), (1.32, .38, .014), (2.4, .45, .034), (2.7, .53, .018), (-2.3, .35, .03), (.05, .70, .012), (-.62, .20, .018), (.75, .62, .016)):
        d = np.hypot((np.angle(np.exp(1j * (th - a)))) * .5, y - yy) / r; b.over(rgb("fff4f4"), .75 * (1 - st(.10, .22, np.abs(d - .88)))); b.over(rgb("ffffff"), .9 * (1 - st(.12, .22, np.hypot((np.angle(np.exp(1j * (th - a)))) * .5 / r + .35, (y - yy) / r - .35)))); b.over(rgb("ff6f92"), .20 * (d < .85))
    # блик-окошко
    def win(cx, cy, rx, ry, t, k):
        u = np.angle(np.exp(1j * (th - cx))) * .46; v = y - cy; a = np.radians(t); uu, vv = u * np.cos(a) + v * np.sin(a), -u * np.sin(a) + v * np.cos(a); d = np.sqrt((uu / rx) ** 2 + (vv / ry) ** 2); b.over(np.ones(3), k * (1 - st(.86, 1.04, d + .05 * br2))); return d
    win(-.62, .635, .105, .042, -28, .96); win(-.98, .525, .026, .034, 0, .9); win(.88, .66, .05, .014, 32, .55)
    b.g[:] = .75 - .35 * fr
    # лицо
    s0 = getattr(b, 'shut', False)
    for s in (-1, 1): blush(b, s * .315, .335, .078, fr, rgb("ff5d7c"), .62); eye(b, s * .200, .455, .062, .098, rgb("2b1226"), rgb("7c2f55"), rgb("ff9aa6"), fr, EY, shut=s0, side=s, lash=.11)
    w = 1.6 / b.ppm; mx, my = x / .040, (y - .372) / .040; mo = (np.abs(mx) < 1) * (my < .28 - .18 * np.cos(mx * 3.1)) * (my > -1.0 * np.sqrt(np.clip(1 - mx ** 2, 0, 1))) * fr; b.over(rgb("7a1f3c"), mo.astype(float)); b.over(rgb("ff7d8c"), mo * st(-.35, -.5, my + .25 * mx ** 2))
    ln = np.abs(y - (.383 - .0075 * np.cos(x / .040 * 3.1))); b.over(EY, (1 - st(.0035, .0035 + w, ln)) * (np.abs(x) < .052) * fr)
    b.body = b.body * (1 - np.clip(mo, 0, 1)); 
    for s in (-1, 1): b.body *= st(1.0, 1.25, np.hypot((x - s * .2) / .066, (y - .455) / .104)) * fr + (1 - fr)
