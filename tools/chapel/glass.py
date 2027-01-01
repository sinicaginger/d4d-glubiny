"""Витражи храма: sprites/chapel/glass.png. Шесть узких окон по 256×1024 (холмы и солнце, луна, дерево, птица, цветы, ангел), справа круглая роза 1024×1024.
Картинку можно перерисовать руками: размеры и порядок оставить, тёмное — свинцовый переплёт. Тот же рисунок ложится цветными пятнами на пол храма.
    python tools/chapel/glass.py      # нужны numpy, scipy, pillow
"""
import os
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter
from scipy.spatial import cKDTree

rng = np.random.default_rng(11)
W, H = 256, 1024          # окно 1.4 × 5.05 м: точка по высоте чуть мельче, чем по ширине
AY = (5.05 / H) / (1.4 / W)
C = dict(night=(.06, .12, .46), deep=(.03, .22, .62), sky=(.16, .50, .88), pale=(.55, .80, .95), gold=(1., .70, .13), sun=(1., .86, .40), fire=(.98, .36, .08),
         red=(.80, .05, .12), rose=(.95, .32, .52), lilac=(.52, .26, .82), plum=(.30, .08, .48), leaf=(.10, .58, .28), lime=(.50, .80, .20), sea=(.03, .52, .55),
         milk=(.98, .94, .84), skin=(.98, .76, .58), wood=(.50, .24, .10))


class Pane:
    def __init__(self, w, h, ay):
        self.w, self.h, self.ay = w, h, ay
        self.im = Image.new("I", (w, h), 0)
        self.d = ImageDraw.Draw(self.im)
        self.cols, self.size = [], []

    def new(self, c, size):
        self.cols.append(C[c] if isinstance(c, str) else c)
        self.size.append(size)
        return len(self.cols) - 1

    # координаты: x от −1 до 1, y от 0 (низ) до 1 (верх)
    def px(self, p):
        return [((x + 1) / 2 * self.w, (1 - y) * self.h) for x, y in p]

    def poly(self, p, c, size=26):
        self.d.polygon(self.px(p), fill=self.new(c, size))

    def disk(self, x, y, r, c, size=26):
        k = self.w / 2 * r
        X, Y = self.px([(x, y)])[0]
        self.d.ellipse([X - k, Y - k / self.ay, X + k, Y + k / self.ay], fill=self.new(c, size))

    def petal(self, x, y, a, r0, r1, wide, c, size=40):
        """лепесток от r0 до r1 под углом a, в долях полуширины"""
        q = self.w / 2 / self.h / self.ay * 1.0
        pts = []
        for s in (1, -1):
            for t in np.linspace(0, 1, 14)[::s]:
                o = s * wide * np.sin(np.pi * t ** .8)
                r = r0 + (r1 - r0) * t
                pts.append((x + r * np.cos(a) - o * np.sin(a), y + (r * np.sin(a) + o * np.cos(a)) * q))
        self.poly(pts, c, size)

    def done(self):
        lab = np.array(self.im)
        y, x = np.mgrid[0:self.h, 0:self.w].astype(float)
        y *= self.ay
        ids = np.zeros_like(lab)
        rgb = np.zeros((self.h, self.w, 3))
        for k, c in enumerate(self.cols):
            m = lab == k
            if not m.any():
                continue
            s = self.size[k]
            n = max(1, int(self.w * self.h * self.ay / (s * s)))
            pts = np.stack([rng.uniform(0, self.w, n), rng.uniform(0, self.h * self.ay, n)], 1)
            i = cKDTree(pts).query(np.stack([x[m], y[m]], 1))[1]
            ids[m] = i + k * 100000
            sh = np.exp(rng.normal(0, .20, n))[i][:, None]
            hue = rng.normal(0, .045, (n, 3))[i]
            rgb[m] = np.clip((np.array(c) + hue) * sh, .01, 1)
        edge = np.zeros(lab.shape, bool)
        big = np.zeros(lab.shape, bool)
        for a, e in ((ids, edge), (lab, big)):
            e[1:] |= a[1:] != a[:-1]
            e[:, 1:] |= a[:, 1:] != a[:, :-1]
        d1 = distance_transform_edt(~edge, sampling=(self.ay, 1))
        d2 = distance_transform_edt(~big, sampling=(self.ay, 1))
        flow = gaussian_filter(rng.standard_normal(lab.shape), (14, 5))
        flow /= flow.std()
        rgb *= (1 + .09 * flow + .10 * np.clip((d1 - 2) / 9, 0, 1))[..., None]
        lead = np.maximum(np.clip(2.0 - d1, 0, 1), np.clip(3.3 - d2, 0, 1))[..., None]
        rgb = rgb * (1 - lead) + np.array([.018, .016, .022]) * lead
        return np.clip(rgb, 0, 1)


def sky(p, tones, rows):
    for i, c in enumerate(tones):
        p.poly([(-1, rows[i]), (1, rows[i]), (1, rows[i + 1]), (-1, rows[i + 1])], c, 44)


def frame(p):
    """цветная кайма и наконечник, общие у всех окон"""
    for s in (-1, 1):
        for i in range(24):
            p.poly([(s, i / 24), (s * .82, i / 24), (s * .82, (i + 1) / 24), (s, (i + 1) / 24)], ("red", "deep", "gold", "deep")[i % 4], 900)
    p.poly([(-1, 0), (1, 0), (1, .035), (-1, .035)], "red", 40)
    p.poly([(-1, .035), (1, .035), (1, .055), (-1, .055)], "gold", 40)


def hill(p, y, h, a, c, size=40):
    xs = np.linspace(-1, 1, 24)
    p.poly([(-1, 0)] + [(x, y + h * np.sin(x * 1.7 + a)) for x in xs] + [(1, 0)], c, size)


def star(p, x, y, r, c="sun", n=4):
    q = []
    for i in range(n * 2):
        a = np.pi * i / n
        k = r if i % 2 == 0 else r * .32
        q.append((x + k * np.sin(a), y + k * np.cos(a) * .277))
    p.poly(q, c, 900)


def w_sun():
    p = Pane(W, H, AY)
    sky(p, ["rose", "fire", "gold", "sky", "deep", "night"], [0, .34, .44, .52, .66, .82, 1.01])
    for i in range(12):
        p.petal(0, .56, 2 * np.pi * i / 12, .42, .80 if i % 2 else 1.0, .09, "sun" if i % 2 else "gold", 60)
    p.disk(0, .56, .40, "gold", 30)
    p.disk(0, .56, .26, "sun", 900)
    hill(p, .36, .03, .3, "lilac")
    hill(p, .27, .03, 2.4, "sea")
    hill(p, .17, .025, .9, "leaf")
    hill(p, .09, .015, 2.9, "lime")
    frame(p)
    return p.done()


def w_moon():
    p = Pane(W, H, AY)
    sky(p, ["sea", "sky", "deep", "night", "plum"], [0, .18, .36, .58, .80, 1.01])
    p.disk(0, .66, .66, "deep", 34)
    p.disk(0, .66, .50, "milk", 34)
    p.disk(.20, .69, .42, "night", 40)
    for x, y, r in [(-.5, .86, .16), (.45, .84, .13), (.22, .68, .17), (-.55, .47, .13), (.5, .46, .18), (-.15, .40, .12), (0, .93, .15)]:
        star(p, x, y, r)
    for i in range(6):
        hill(p, .30 - .05 * i, .010, i * 1.9, ["pale", "sky", "deep", "sea", "deep", "night"][i], 34)
    frame(p)
    return p.done()


def w_tree():
    p = Pane(W, H, AY)
    sky(p, ["gold", "sun", "pale", "sky", "deep"], [0, .22, .40, .62, .84, 1.01])
    hill(p, .15, .02, .8, "leaf")
    p.poly([(-.26, .06), (-.10, .20), (-.07, .46), (.07, .46), (.10, .20), (.26, .06)], "wood", 30)
    for a, r in [(2.3, .7), (.84, .7), (1.9, .9), (1.2, .9)]:
        p.petal(0, .42, a, 0, r, .05, "wood", 60)
    for x, y, r, c in [(-.42, .56, .36, "leaf"), (.42, .56, .36, "sea"), (-.34, .69, .38, "lime"), (.36, .70, .37, "leaf"), (0, .62, .36, "leaf"), (0, .78, .40, "lime")]:
        p.disk(x, y, r, c, 24)
    for x, y in [(-.5, .58), (.3, .60), (-.2, .70), (.48, .70), (0, .82), (-.34, .77), (.05, .58), (.2, .76)]:
        p.disk(x, y, .085, "red", 900)
    frame(p)
    return p.done()


def w_bird():
    p = Pane(W, H, AY)
    sky(p, ["plum", "lilac", "rose", "pale", "sky", "deep"], [0, .16, .30, .46, .64, .82, 1.01])
    p.disk(0, .56, .68, "sun", 40)
    for s in (-1, 1):
        for i in range(5):
            p.petal(s * .08, .55, np.pi / 2 - s * (.35 + .30 * i), .08, .92 - .07 * i, .085, ["milk", "pale", "sky", "deep", "sea"][i], 60)
    for i in (-1, 0, 1):
        p.petal(0, .50, -np.pi / 2 + .22 * i, 0, .85, .07, "red" if i == 0 else "fire", 50)
    p.petal(0, .47, np.pi / 2, 0, .56, .13, "milk", 50)
    p.disk(0, .612, .11, "milk", 900)
    p.poly([(-.035, .63), (.035, .63), (0, .66)], "gold", 900)
    hill(p, .14, .015, 1.5, "plum")
    hill(p, .09, .015, 3.5, "lilac")
    frame(p)
    return p.done()


def w_flowers():
    p = Pane(W, H, AY)
    sky(p, ["sea", "deep", "sky", "pale", "milk", "sun"], [0, .14, .34, .54, .70, .84, 1.01])
    for x, y, r, c in [(-.34, .36, .30, "rose"), (.36, .46, .28, "lilac"), (-.26, .62, .30, "red"), (.28, .74, .26, "fire"), (-.1, .87, .22, "rose")]:
        p.poly([(x * .3 - .025, .05), (x * .3 + .025, .05), (x + .02, y), (x - .02, y)], "leaf", 50)
        for s in (-1, 1):
            p.petal((x * .3 + x) / 2, y * .55, np.pi / 2 + s * .9, 0, .34, .09, "lime" if s > 0 else "leaf", 900)
    for x, y, r, c in [(-.34, .36, .30, "rose"), (.36, .46, .28, "lilac"), (-.26, .62, .30, "red"), (.28, .74, .26, "fire"), (-.1, .87, .22, "rose")]:
        for i in range(7):
            p.petal(x, y, 2 * np.pi * i / 7, .05, r * 1.15, r * .34, c, 900)
        p.disk(x, y, r * .34, "gold", 900)
    hill(p, .10, .012, 1.0, "leaf", 26)
    frame(p)
    return p.done()


def w_angel():
    p = Pane(W, H, AY)
    sky(p, ["deep", "night", "deep", "night"], [0, .22, .50, .78, 1.01])
    for i in range(16):
        p.petal(0, .735, 2 * np.pi * i / 16, .3, .8, .05, "gold" if i % 2 else "sun", 900)
    for s in (-1, 1):
        for i in range(7):
            p.petal(s * .14, .60, np.pi / 2 - s * (.40 + .36 * i), .10, [.98, .92, .82, .78, .86, .98, 1.15][i] * .84, .09, ["milk", "pale", "milk", "pale", "sky", "pale", "sky"][i], 60)
    p.poly([(-.13, .66), (.13, .66), (.24, .50), (.30, .30), (.46, .075), (-.46, .075), (-.30, .30), (-.24, .50)], "milk", 34)
    p.poly([(-.05, .60), (.05, .60), (.10, .30), (.15, .075), (-.15, .075), (-.10, .30)], "rose", 34)
    p.poly([(-.19, .505), (.19, .505), (.20, .485), (-.20, .485)], "gold", 900)
    for s in (-1, 1):
        p.poly([(s * .12, .645), (s * .25, .60), (s * .22, .535), (0, .565), (0, .59), (s * .12, .58)], "pale", 40)
    p.petal(0, .565, np.pi / 2, 0, .22, .045, "skin", 900)
    p.disk(0, .735, .27, "sun", 30)
    p.petal(0, .655, np.pi / 2, 0, .46, .19, "gold", 30)
    p.disk(0, .722, .115, "skin", 900)
    p.poly([(-.055, .69), (.055, .69), (.09, .66), (-.09, .66)], "skin", 900)
    for x, y, r in [(-.5, .90, .13), (.5, .90, .13), (0, .93, .18), (-.58, .22, .13), (.58, .22, .13)]:
        star(p, x, y, r)
    frame(p)
    return p.done()


def rose():
    p = Pane(1024, 1024, 1.0)
    p.poly([(-1, 0), (1, 0), (1, 1), (-1, 1)], "night", 60)
    n = 12
    for i in range(n):
        a = 2 * np.pi * i / n
        p.petal(0, .5, a, .50, .99, .125, ("red", "deep")[i % 2], 62)
        p.petal(0, .5, a, .58, .92, .07, ("gold", "sky")[i % 2], 70)
        p.disk(.90 * np.cos(a + np.pi / n), .5 + .45 * np.sin(a + np.pi / n), .075, "sun", 900)
    for i in range(n):
        a = 2 * np.pi * (i + .5) / n
        p.petal(0, .5, a, .17, .66, .088, ("lilac", "sea")[i % 2], 50)
        p.petal(0, .5, a, .27, .56, .045, ("rose", "lime")[i % 2], 900)
    p.disk(0, .5, .225, "gold", 36)
    for i in range(8):
        p.petal(0, .5, 2 * np.pi * i / 8, .03, .205, .05, "red" if i % 2 else "milk", 900)
    p.disk(0, .5, .06, "sun", 900)
    return p.done()


out = np.concatenate([f() for f in (w_sun, w_moon, w_tree, w_bird, w_flowers, w_angel)] + [rose()], 1)
to = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../sprites/chapel")
os.makedirs(to, exist_ok=True)
Image.fromarray((out * 255 + .5).astype("uint8")).save(os.path.join(to, "glass.png"), optimize=True)
