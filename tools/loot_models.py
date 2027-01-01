#!/usr/bin/env python3
"""Модели вещей из сундуков и с врагов: models/icons/lt_*.vox. Запуск: python3 tools/loot_models.py [имена…]
Всё как в icon_models.py: готовый файл НЕ перезаписывается (вдруг он нарисован руками), перезаписать — с --force."""
import math, sys
import icon_models as I
from icon_models import M, haft, shield, shell, torso, pair, boot, hoop, chain, bow

I.ALL.clear()
item = I.item
DARKIN = "#17141c"

# ───── ОРУЖИЕ ─────
@item("lt_skovoroda")
def _():
    m = M().lathe([(0, 0, "P")])
    m.v.clear()
    for x in range(-7, 8):
        for z in range(-7, 8):
            r = math.hypot(x, z)
            if r <= 7.4:
                m.put(x, 1, z + 21, "#2c2d33")
                if r > 6.1:
                    m.box(x, -1, z + 21, x, 0, z + 21, "#4a4c55" if x + z < 2 else "#3a3b43")
                else:
                    m.put(x, 0, z + 21, "#3f414a" if (x * 3 + z * 5) % 11 else "#565964")
    m.box(-1, 0, 8, 0, 1, 14, "#3a3b43").box(-1, 0, 0, 0, 1, 8, "#8a5733")
    # яичница
    m.ell(-1, -.5, 21, 3.6, 1, 2.8, "#fff8ea").ell(-1.4, -1.3, 21.3, 1.4, .9, 1.4, "#ffc23a")
    return m.put(-1, 0, 0, "#5d3920").put(-1, 0, 3, "#5d3920").put(-1, 0, 6, "#5d3920")
@item("lt_znak_stop")
def _():
    m = M()
    for z in range(0, 16):
        m.box(0, 1, z, 1, 2, z, "#8d949e" if z % 5 else "#a3552a")
    for x in range(-6, 8):
        for z in range(-6, 8):
            u, v = abs(x - .5), abs(z - .5)
            if u <= 6.6 and v <= 6.6 and u + v <= 9.6:
                m.put(x, 0, z + 21, "#f4efe6" if u > 5.4 or v > 5.4 or u + v > 8.4 else "#c93a3a").put(x, 1, z + 21, "#7c838d")
    m.box(-3, -1, 20, 4, -1, 22, "#f4efe6").put(-2, 0, 27, "#6b3a22")
    for p in [(6, 24), (6, 23), (5, 25), (-5, 17), (-4, 16)]:
        m.put(p[0], 0, p[1], "#8c4a2a")
    return m.box(-1, 0, 1, 2, 3, 6, "#3b3036").box(-1, 0, 3, 2, 3, 3, "#574650")
@item("lt_kocherga")
def _():
    m = M()
    m.box(0, 0, 0, 1, 1, 21, "#3d3a40").box(-1, -1, 0, 2, 2, 5, "#7a4c2a").box(-1, -1, 2, 2, 2, 2, "#5d3920")
    m.box(0, 0, 22, 5, 1, 23, "#c8451f").box(4, 0, 18, 5, 1, 21, "#ff8a2a").put(5, 0, 17, "#ffd35a").put(4, 0, 17, "#ffb03a")
    m.ell(.5, .5, -1, 1.6, 1.6, 1.2, "#c9a24a")
    return m.box(0, 0, 19, 1, 1, 21, "#7c2f1e")
@item("lt_udochka")
def _():
    m = M()
    for z in range(0, 27):
        w = 1 if z < 14 else 0
        m.box(0, 0, z, w, w, z, "#b58a4e" if z % 5 else "#7c5a30")
    m.box(-1, -1, 0, 2, 2, 4, "#c9b48a").box(-1, -1, 1, 2, 2, 1, "#a58d60")
    m.lathe([(0, 0, "P")]) if False else None
    m.ell(.5, -2, 7, 2.3, 1.4, 2.3, "#8c97a8").put(0, -4, 7, "#c94848").put(1, -4, 7, "#c94848").put(3, -3, 7, "#33343c")
    m.line((0, 0, 26), (6, 0, 13), "#e9eef5")
    m.box(5, 0, 10, 7, 1, 11, "#f6f1e6").box(5, 0, 12, 7, 1, 13, "#d8434a").put(6, 0, 14, "#33343c")
    return m.put(6, 0, 9, "#aab2c0").put(6, 0, 8, "#aab2c0").put(5, 0, 7, "#aab2c0").put(4, 0, 8, "#aab2c0")
@item("lt_garpun")
def _():
    m = haft(M(H="#6f8a92"), 0, 16)
    m.art(["...W...", "..WW...", "..WWb..", ".WWWbb.", "WW.Wbbb", "W..W..b", "...W...", ".WWWbb.", "WW.W.bb", "...W..."], {"W": ("#dfe6ec", 0), "b": ("#9aa6b2", 0)}, -3, 17)
    m.box(-1, -1, 14, 2, 2, 16, "#d9b56a").box(-1, -1, 15, 2, 2, 15, "#b18c45")
    m.line((2, 0, 14), (4, 0, 8), "#d9b56a").line((4, 0, 8), (2, 0, 3), "#b18c45")
    return m.box(-1, -1, 0, 2, 2, 1, "#4f646b")
@item("lt_led_klyk")
def _():
    m = M(W="#eefbff", B="#8fd4f2")
    m.art(["W....", "WW...", "WWB..", ".WBb.", ".WBb.", ".WBBb", "..WBb", "..WBb", "..WBb"], {"W": ("#eefbff", 0), "B": ("#a9e2f7", 1), "b": ("#6bb6de", 0)}, -2, 5)
    m.box(-2, -1, 4, 2, 1, 4, "#4f7fa8").box(0, 0, 0, 1, 1, 3, "#dfe9ef").box(0, 0, 1, 1, 1, 1, "#5a86a8").box(0, 0, 3, 1, 1, 3, "#5a86a8")
    return m.ell(.5, .5, -1, 1.4, 1.4, 1.1, "#6edcff")
@item("lt_zhalo")
def _():
    m = M()
    for z in range(6, 24):
        t = (z - 6) / 17
        x = round(3 * math.sin(t * 2.6))
        w = 1 if t < .45 else 0
        m.box(x - w, -w, z, x + w, w, z, "#5b3a4c" if t < .6 else "#8c4a52" if t < .85 else "#c7e05a")
        m.put(x - w, -w, z, "#8d6076" if t < .6 else "#d6ef74" if t > .85 else "#b46a6a")
    m.ell(0, 0, 5, 3, 2.4, 1.8, "#c79a4e").box(0, 0, 0, 0, 0, 3, "#6e4526").box(-1, 0, 0, 1, 0, 3, "#6e4526").box(-1, 0, 2, 1, 0, 2, "#4d2f19")
    return m.ell(0, 0, -1, 1.5, 1.5, 1.2, "#c79a4e")
@item("lt_kost_mech")
def _():
    B1, B2, B3 = "#f3ead2", "#d8caa6", "#b9a77e"
    m = M()
    for z in range(8, 24):
        m.box(-1, 0, z, 1, 0, z, B1).put(0, -1, z, B2).put(0, 1, z, B2)
        if z % 3 == 0:
            m.box(-3, 0, z, -2, 0, z, B2).put(-3, 0, z + 1, B1).box(2, 0, z, 3, 0, z, B2).put(3, 0, z + 1, B1)
    m.put(0, 0, 24, B1).put(0, 0, 25, B1).box(-1, 0, 23, 1, 0, 23, B2)
    # гарда — челюсть
    m.box(-5, -1, 6, 5, 1, 7, B2)
    for x in range(-5, 6, 2):
        m.put(x, -1, 8, B1)
    m.box(0, 0, 0, 1, 1, 5, "#5b3a2a").box(0, 0, 2, 1, 1, 2, B3).box(0, 0, 4, 1, 1, 4, B3)
    return m.ell(-.5, .5, -1.2, 1.5, 1.3, 1.3, B1).ell(1.5, .5, -1.2, 1.5, 1.3, 1.3, B1)
@item("lt_serp")
def _():
    m = haft(M(H="#4a3f55"), 0, 21)
    for i in range(15):
        t = i / 14.0
        z = 21 + round(3 * math.sin(t * 2.4)) - round(t * t * 8)
        w = 4 if i < 6 else 3 if i < 10 else 2 if i < 13 else 1
        for k in range(w):
            m.put(-i, 0, z - k, "#d9c8ff" if k == w - 1 else "#7a63b8" if k else "#51417f")
        if i < 10:
            m.put(-i, 1, z, "#3d3162")
    m.ell(.5, .5, 21, 2, 2, 2, "#2c2440").put(0, -2, 21, "#c6a2ff").put(1, -2, 21, "#c6a2ff")
    return m.box(2, 0, 9, 4, 1, 9, "#6b5c7c").box(-2, 0, 14, -1, 1, 14, "#6b5c7c").line((1, -1, 18), (4, -1, 12), "#8d7bb0")
@item("lt_luk_lozy")
def _():
    m = bow(M(), 9, 7)
    m.paint(lambda x, y, z: None if m.v[(x, y, z)] in ("S",) or m.v[(x, y, z)][0] == "#" and False else None)
    top = max(p[2] for p in m.v); lo = min(p[2] for p in m.v)
    for p in list(m.v):
        c = m.v[p]
        if c[0] == "H" or c[0] in "GWP":
            m.v[p] = "#5f8f3c" if (p[2] // 2 + p[0]) % 3 else "#3f6b2b"
    ed = {}
    for (x, y, z) in m.v:
        if z not in ed or x < ed[z]:
            ed[z] = x
    for z in range(lo + 1, top, 4):
        x = ed.get(z, 0)
        m.put(x - 1, 0, z, "#8fd05a").put(x - 2, 0, z + 1, "#8fd05a").put(x - 2, 1, z, "#6fb044")
    for z in (lo + 3, top - 4):
        x = ed.get(z, 0)
        m.ell(x - 1.5, -1, z, 1.3, 1, 1.3, "#f3a6c8").put(x - 2, -2, z, "#ffe27a")
    return m
@item("lt_rogatka")
def _():
    W, W2 = "#a8743f", "#7d5229"
    m = M().box(0, 0, 0, 2, 1, 9, W).box(0, 0, 3, 2, 1, 3, W2).box(0, 0, 6, 2, 1, 6, W2)
    for i in range(9):
        m.box(1 - i * .55, 0, 9 + i, 2 - i * .55, 1, 9 + i, W if i % 4 else W2).box(1 + i * .55, 0, 9 + i, 2 + i * .55, 1, 9 + i, W if i % 4 else W2)
    m.box(-4, -1, 16, -2, 2, 17, "#c94848").box(5, -1, 16, 7, 2, 17, "#c94848")
    m.line((-3, -1, 16), (1, -4, 12), "#e2685f").line((6, -1, 16), (2, -4, 12), "#e2685f").box(0, -5, 11, 3, -4, 13, "#5d3920")
    return m.ell(1.5, -5.5, 12, 1.3, 1.2, 1.3, "#9fa6b2")
@item("lt_arfa")
def _():
    m = M(); G, G2, W = "#e0b64a", "#b0862e", "#fff6dc"
    for i in range(80):
        a = math.pi * (.5 + i / 79)
        x, z = math.cos(a) * 8 + 4, math.sin(a) * 13 + 13
        m.ell(x, .5, z, 1.4, 1, 1.4, G if i % 10 else G2)
    m.ell(5, .5, 26, 2, 1.2, 1.6, G).ell(7, .5, 25, 1.4, 1, 1.4, G2).ell(5, .5, 0, 2, 1.2, 1.6, G).ell(7, .5, 1, 1.4, 1, 1.4, G2)
    for k, x in enumerate((-2, 0, 2, 4)):
        zz = math.sqrt(max(0, 1 - ((x - 4) / 8) ** 2)) * 13
        m.box(x, 0, round(13 - zz) + 1, x, 0, round(13 + zz) - 1, W if k < 3 else "#cfe9ff")
    return m.ell(-4, -.6, 13, 1.6, 1.2, 1.6, "#6edcff")
@item("lt_gromootvod")
def _():
    m = M()
    for z in range(0, 20):
        m.box(0, 0, z, 1, 1, z, "#8d949e" if z % 6 else "#5f6670")
    m.box(0, 0, 20, 1, 1, 24, "#d5dbe6").put(0, 0, 25, "#ffffff").put(0, 0, 26, "#ffffff")
    for z, r in ((13, 3), (15, 2.6), (17, 2.2)):
        for x in range(-3, 5):
            for y in range(-3, 5):
                if math.hypot(x - .5, y - .5) <= r + .2:
                    m.put(x, y, z, "#d8794a")
    m.box(-1, -1, 1, 2, 2, 6, "#2f3036").box(-1, -1, 3, 2, 2, 3, "#f0c23a").box(-1, -1, 5, 2, 2, 5, "#f0c23a")
    for a, b in (((-2, -1, 24), (-4, -1, 21)), ((-4, -1, 21), (-2, -1, 20)), ((-2, -1, 20), (-5, -1, 16)), ((3, -1, 25), (5, -1, 22)), ((5, -1, 22), (3, -1, 21)), ((3, -1, 21), (5, -1, 18))):
        m.line(a, b, "#ffe45c")
    return m
@item("lt_pila")
def _():
    m = haft(M(H="#7a4c2a"), 0, 13)
    for x in range(-7, 9):
        for z in range(-7, 9):
            r = math.hypot(x - .5, z - .5); a = math.atan2(z - .5, x - .5)
            if r <= 5.8 or r <= 7.4 and (a * 10 / math.tau) % 1 < .5:
                m.put(x, 0, z + 20, "#c9d0da" if r > 5 else "#a5adb9" if (x + z) % 5 else "#b65a30").put(x, 1, z + 20, "#7d8591")
    m.ell(.5, 0, 20.5, 2, 1.7, 2, "#e08a2c").put(0, -2, 20, "#5b3414").put(1, -2, 21, "#5b3414")
    return m.box(-1, 0, 11, 2, 2, 13, "#4a4c55").box(0, -1, 0, 1, 2, 4, "#2f3036")
@item("lt_podsvechnik")
def _():
    G, G2 = "#d8ab45", "#a67c28"
    m = M().lathe([(z, 1.5 if z % 5 else 2.1, G if z % 5 else G2) for z in range(0, 14)]).lathe([(0, 2.6, G2), (1, 2.6, G)])
    m.lathe([(14, 2.4, G2), (15, 3, G)])
    for sx in (-1, 1):
        for i in range(12):
            a = i / 11 * math.pi / 2
            m.ell(sx * (1 + math.sin(a) * 4), 0, 15 - math.cos(a) * 3 + 1, .8, .8, .8, G)
        m.box(sx * 5 - 1, -1, 16, sx * 5 + 1, 1, 16, G2)
    for x, h in ((0, 5), (-5, 3), (5, 3)):
        z0 = 16 if x == 0 else 17
        m.box(x - 1 if x == 0 else x, -1 if x == 0 else 0, z0, x + 1 if x == 0 else x, 1 if x == 0 else 0, z0 + h, "#fff3dc")
        m.put(x, 0, z0 + h + 1, "#ffb03a").put(x, 0, z0 + h + 2, "#ffe27a").put(x, 0, z0 + h + 3, "#fff6c8")
    return m
@item("lt_grib")
def _():
    m = M()
    for z in range(0, 16):
        m.lathe([(z, 2.2 if z < 3 else 1.6, "#efe2c6" if z % 4 else "#d6c39d")])
    m.ell(0, 0, 16, 7.4, 6, 6.4, lambda x, y, z: "" if z < 0 else "#c94a4a" if z > .6 else "#a33a3c")
    m.lathe([(15, 5, "#f3dfc0")])
    for x, y, z, r in ((0, -5, 18.6, 1.7), (-5, -3, 18, 1.4), (4.6, -3.4, 17.8, 1.3), (1.6, -2.6, 21.6, 1.5), (-2.6, -1, 22, 1.3)):
        m.ell(x, y, z, r, r, r, "#fff4e2")
    return m.box(-2, -2, 2, 2, 2, 3, "#7a4c2a")
@item("lt_oskolok")
def _():
    m = M()
    m.art(["......W", ".....WC", "....WCc", "....WCc", "...WCCc", "...WCCc", "..WCCc.", "..WCCc.", ".WCCCc.", ".WCCc..", ".WCCc..", "WCCCc..", "WCCc...", "WCCc...", ".WCc..."], {"W": ("#f2fffb", 0), "C": ("#8fe0cf", 0), "c": ("#4fae9f", 1)}, -2, 7)
    m.box(-2, -1, 6, 3, 1, 6, "#c79a4e").box(0, 0, 0, 1, 1, 5, "#ece3cf").box(0, 0, 1, 1, 1, 1, "#b7a37b").box(0, 0, 3, 1, 1, 3, "#b7a37b")
    return m.put(1, 1, 16, "#ffffff").put(0, 1, 11, "#ffffff").box(0, 0, -1, 1, 1, -1, "#c79a4e")
@item("lt_slizkisten")
def _():
    m = M().box(0, 0, 0, 1, 1, 11, "#6b4a2c").box(0, 0, 4, 1, 1, 4, "#4a321c").box(-1, -1, 11, 2, 2, 12, "#8d949e")
    m.line((1, 0, 13), (6, 0, 16), "#aab2c0").line((6, 0, 16), (8, 0, 12), "#aab2c0")
    m.ell(9, 0, 7, 3.7, 3.4, 4, lambda x, y, z: "#a5f07a" if z > 2 else "#67c84f" if z > -2 else "#469a3c")
    m.box(8, -3, 7, 8, -3, 8, "#1f3a1c").box(10, -3, 7, 10, -3, 8, "#1f3a1c").put(9, -3, 5, "#1f3a1c")
    return m.put(7, -2, 9, "#f0ffe4").put(9, 0, 2, "#67c84f")

# ───── ЩИТЫ ─────
def disc(R, f, th=1, curve=.03):
    m = M()
    for x in range(-R, R + 1):
        for z in range(-R, R + 1):
            r = math.hypot(x, z)
            if r <= R + .3:
                y = round(r * r * curve)
                m.box(x, y, z, x, y + th, z, f(x, z, r))
    return m
@item("lt_lyuk")
def _():
    m = disc(8, lambda x, z, r: "#4b4e57" if r > 7.1 else "#6b7079" if (x // 2 + z // 2) % 2 == 0 and r < 6 else "#565a63", 1, 0)
    for p in [(6, 4), (5, 5), (-6, -3), (-5, -4), (0, -7), (1, -7)]:
        m.put(p[0], 0, p[1], "#a3552a")
    m.box(-2, -1, -1, 2, -1, 1, "#7d838d").box(-1, -1, 0, 1, -1, 0, "#33353c")
    return m
@item("lt_lepestok")
def _():
    m = M()
    for z in range(-9, 11):
        t = (z + 9) / 19
        w = 7.2 * math.sin(min(1, t * 1.25 + .06) * math.pi / 2) * (1 - max(0, t - .55) ** 2 * 3.4)
        for x in range(-8, 9):
            if abs(x) <= w:
                y = round(x * x * .06)
                m.box(x, y, z, x, y + 1, z, "#f08fb4" if t > .7 else "#f7b3cb" if t > .3 else "#fbd7e0")
        if t < .85:
            m.put(0, -1, z, "#fff0f3")
    for sx in (-1, 1):
        m.line((0, 0, -3), (sx * 4, 1, 4), "#e07fa6").line((0, 0, -6), (sx * 5, 1, -1), "#e8a0bd")
    m.box(-1, -1, -10, 1, 1, -8, "#6fb044")
    return m.ell(3, -1, 3, 1.2, 1, 1.2, "#dff6ff")
@item("lt_led_shchit")
def _():
    m = M()
    for x in range(-7, 8):
        for z in range(-9, 10):
            lim = 7.2 - max(0, -z - 1) * .72 if z < 0 else 7.2 if z < 7 else 7.2 - (z - 6) * 1.8 * (1 if abs(x) > 2 else 0)
            if abs(x) <= lim:
                y = round(x * x * .05)
                m.box(x, y, z, x, y + 1, z, "#eafaff" if abs(x) > lim - 1.2 else "#a9e2f7" if (x + z) % 7 > 2 else "#83c9ea")
    for sx in (-1, 1):
        m.line((0, -1, -5), (sx * 4, -1, 4), "#f6fdff")
    return m.box(0, -1, -7, 0, -1, 7, "#d3f3ff").ell(0, -1, 0, 2, 1.4, 2, "#5aa7d8")
@item("lt_pancir_shchit")
def _():
    m = M()
    for x in range(-7, 8):
        for z in range(-9, 10):
            q = (x / 7.4) ** 2 + (z / 9.4) ** 2
            if q <= 1:
                y = round(q * 4)
                m.box(x, y - 1, z, x, y + 1, z, "#2e6b57" if q > .8 else "#3f9b78" if (z + abs(x) // 2) % 4 else "#2a5a4b")
                if q < .5 and x in (-3, -2) and z > 1:
                    m.put(x, y - 1, z, "#9fe6c4")
    for z in range(-8, 9):
        q = (z / 9.4) ** 2
        m.put(0, round(q * 4) - 2, z, "#1f4539")
    for sx in (-1, 1):
        m.line((sx * 2, 2, 9), (sx * 5, 1, 13), "#1f4539")
    return m
@item("lt_dverca")
def _():
    W, W2, W3 = "#b88a55", "#8f6538", "#d3a872"
    m = M().box(-6, 0, -9, 6, 1, 9, W)
    for x in range(-6, 7):
        for z in range(-9, 10):
            if abs(x) == 6 or abs(z) == 9 or z == 0:
                m.put(x, -1, z, W3 if z > -9 else W2)
            elif (x * 2 + z * 7) % 13 == 0:
                m.put(x, 0, z, W2)
    m.box(-3, 0, 3, 3, 0, 6, "#6fb7c9").box(0, 0, 3, 0, 0, 6, W3).put(-2, 0, 6, "#dff6ff").put(2, 0, 5, "#dff6ff")
    m.box(-7, 0, 5, -7, 1, 7, "#c9a24a").box(-7, 0, -7, -7, 1, -5, "#c9a24a")
    return m.ell(4, -2, -3, 1.2, 1, 1.2, "#e6bf5a")

# ───── ГОЛОВА ─────
def dome(m, r, h, f, base=0, th=1.6, sq=1.0):
    return shell(m, 0, 0, base, r, r * sq, h, f, lambda x, y, z: z >= 0, th)
@item("lt_kastryulya")
def _():
    m = M()
    for z in range(0, 9):
        for x in range(-7, 8):
            for y in range(-7, 8):
                r = math.hypot(x, y)
                if (r <= 6.6 and z == 8) or 5.4 < r <= 6.6:
                    m.put(x, y, z, "#e9efe9" if z < 7 and (x * 5 + y * 3 + z) % 17 else "#5d86a0" if z < 7 else "#d3dcd6")
    for z in (0,):
        for p in [q for q in list(m.v) if q[2] == 0]:
            m.v[p] = "#3d6f8e"
    for sx in (-1, 1):
        m.box(sx * 7, -2, 4, sx * 9, -2, 5, "#3d6f8e").box(sx * 9, -2, 4, sx * 9, 2, 5, "#3d6f8e").box(sx * 7, 2, 4, sx * 9, 2, 5, "#3d6f8e")
    return m.put(-3, -7, 4, "#33353c").put(-2, -7, 5, "#33353c").put(-2, -7, 4, "#33353c").ell(0, 0, 2, 4.8, 4.8, 3, DARKIN)
@item("lt_ochki")
def _():
    L, L2 = "#8a5733", "#6b4226"
    m = dome(M(), 6.4, 6.6, lambda x, y, z: L2 if abs(x) < 1 else L, 4)
    for x in range(-6, 7):
        for y in range(-6, 7):
            r = math.hypot(x, y)
            if 5.2 < r <= 6.5:
                for z in range(-1, 5):
                    if y < -2 and z < 3 and abs(x) < 5:
                        continue
                    m.put(x, y, z, L if abs(x) < 5 or z > 0 else "#e8d9b8")
    for sx in (-1, 1):
        m.ell(sx * 3, -6.4, 5, 2.7, 1.5, 2.5, "#c79a4e").ell(sx * 3, -7.4, 5, 1.8, 1, 1.6, "#7fd0ee").put(sx * 3 - 1, -8, 6, "#eafaff")
    m.box(-1, -7, 5, 1, -7, 5, "#8a6a30").ell(0, 0, 1, 4.8, 4.8, 4, DARKIN)
    return m
@item("lt_solomennaya")
def _():
    S, S2, S3 = "#ecc96c", "#d1a94b", "#f7dd92"
    m = M()
    for x in range(-10, 11):
        for y in range(-10, 11):
            r = math.hypot(x, y * 1.08)
            if r <= 10.2:
                m.put(x, y, 1 + round(math.sin(x * .3) * .6) - (1 if r > 8.8 else 0), [S, S2, S3][int(r * 1.3 + math.atan2(y, x) * 3) % 3])
    dome(m, 5.6, 6, lambda x, y, z: "#c94848" if z < 2 else [S, S2, S3][int(z * 1.5 + math.atan2(y, x) * 3) % 3], 1, 2)
    m.ell(4.4, -4, 3, 1.5, 1.2, 1.5, "#fffaf0").put(4, -6, 3, "#ffc64a")
    return m.lathe([(0, 4.4, DARKIN)])
@item("lt_venok")
def _():
    m = M()
    cols = ["#f3a6c8", "#fff6e6", "#7f9bff", "#ffd35a", "#e2607f", "#fff6e6"]
    for i in range(110):
        a = i / 110 * math.tau
        x, y = math.cos(a) * 7, math.sin(a) * 6.4
        m.ell(x, y, 3 + math.sin(a * 5) * .6, 1.3, 1.3, 1.2, "#5f9a42" if i % 7 else "#83c25a")
    for k in range(11):
        a = k / 11 * math.tau + .28
        x, y, c = math.cos(a) * 7.6, math.sin(a) * 7, cols[k % 6]
        m.ell(x, y, 4, 1.9, 1.9, 1.7, c)
        q = 1.27
        m.ell(math.cos(a) * 7.6 * q, math.sin(a) * 7 * q, 4.2, .9, .9, .9, "#ffc64a" if c != "#ffd35a" else "#8a5733")
    return m
@item("lt_kaska")
def _():
    m = dome(M(), 6.8, 6.6, lambda x, y, z: "#d88f1c" if abs(x) == 2 or abs(x) < 1 else "#f2b134", 2)
    for x in range(-8, 9):
        for y in range(-9, 8):
            r = math.hypot(x, y + (1.2 if y < 0 else 0))
            if r <= 7.7:
                m.put(x, y, 1, "#d88f1c")
    m.box(-2, -8, 4, 2, -7, 7, "#4a4c55").ell(0, -8.6, 5.5, 1.9, 1.2, 1.9, "#fff3b0").put(-1, -10, 6, "#ffffff").put(0, -10, 6, "#ffffff")
    for x, y, z in ((5, -4, 4), (5, -4, 3), (-5, -3, 5)):
        m.put(x, y - 1, z, "#8a5a12")
    return m.lathe([(0, 5.4, DARKIN)])
@item("lt_maska")
def _():
    m = M()
    for x in range(-6, 7):
        for z in range(-7, 8):
            q = (x / (6.4 if z > -1 else 6.4 + z * .45)) ** 2 + (z / 7.6) ** 2
            if q <= 1:
                y = round(q * 3)
                eye = abs(abs(x) - 3) <= 1 and 0 <= z <= 2
                mouth = abs(x) <= 1 and -5 <= z <= -3
                m.box(x, y, z, x, y + 1, z, "#20203a" if eye or mouth else "#dfe6ff" if (x + z) % 9 else "#bcc7f2")
    for x in (-4, 4):
        m.line((x, 0, -1), (x, 1, -4), "#8fb0ff")
    for sx in (-1, 1):
        m.line((sx * 6, 3, 2), (sx * 8, 4, -3), "#7f86b8").line((sx * 8, 4, -3), (sx * 7, 4, -8), "#7f86b8")
    return m.box(-1, 0, 5, 1, 0, 6, "#8fb0ff")
@item("lt_roga")
def _():
    m = dome(M(), 6.4, 6.4, lambda x, y, z: "#8a6f58" if (x * 3 + y * 5 + round(z)) % 4 else "#6e5644", 4)
    for x in range(-7, 8):
        for y in range(-7, 8):
            r = math.hypot(x, y)
            if 5 < r <= 7.2:
                m.box(x, y, 2, x, y, 4, "#f0e8dc" if (x + y) % 3 else "#d5c9b8")
    for sx in (-1, 1):
        for i in range(12):
            t = i / 11
            m.ell(sx * (6 + math.sin(t * 1.9) * 5), 0, 6 + t * 9, 1.7 - t * 1.1, 1.7 - t * 1.1, 1.2, "#cfeaf7" if i > 7 else "#a8c6d8" if i % 3 else "#86a6bb")
    return m.ell(0, 0, 2, 4.9, 4.9, 3, DARKIN)
@item("lt_protivogaz")
def _():
    m = M()
    m.ell(0, 0, 6, 6.2, 6, 7, lambda x, y, z: "#5d6b4c" if (round(x) + round(z)) % 6 else "#4d5a3f")
    for sx in (-1, 1):
        m.ell(sx * 2.8, -5, 8, 2.3, 1.6, 2.3, "#2c3036").ell(sx * 2.8, -6, 8, 1.5, 1.2, 1.5, "#e8c56a").put(sx * 3 - 1, -7, 9, "#fff6d8")
        m.box(sx * 6, -2, 4, sx * 6, 1, 5, "#3a3026")
    m.box(-2, -8, 1, 2, -5, 5, "#3a3f46").box(-2, -9, 1, 2, -9, 5, "#8d949e")
    for x in (-1, 1):
        for z in (2, 4):
            m.put(x, -9, z, "#33353c")
    m.box(-1, -6, 12, 1, 5, 13, "#3a3026")
    return m.ell(0, 1, -1, 4, 3.6, 1.6, DARKIN)

# ───── ТЕЛО ─────
@item("lt_dozhdevik")
def _():
    Y, Y2 = "#f0c43a", "#cf9d24"
    m = torso(M(), lambda x, y, z: Y2 if x == 0 and y < 0 or z == 0 else Y, lambda x, y, z: Y2 if z == 5 else Y, 0)
    for z in range(-5, 0):
        for x in range(-7, 8):
            for y in range(-4, 5):
                if (x / 7.6) ** 2 + (y / 4.6) ** 2 <= 1.05:
                    m.put(x, y, z, Y2 if z == -5 or x == 0 and y < 0 else Y)
    for z in (-2, 2, 6, 10):
        m.box(1, -4 if z >= 0 else -5, z, 1, -4 if z >= 0 else -5, z + 1, "#5b4636")
    m.ell(0, 2, 15, 4.6, 3.6, 3.4, Y).ell(0, 0, 14.6, 3, 2.8, 2.4, DARKIN)
    return m.put(-4, -4, 4, "#fff0b0").put(-4, -4, 5, "#fff0b0")
@item("lt_kurtka")
def _():
    m = torso(M(), lambda x, y, z: "#d9dde4" if x == 0 and y < 0 else "#2f4152" if z < 2 or z == 7 else "#3f5a73", lambda x, y, z: "#e08a2c" if z in (8, 9) else "#2f4152" if z == 5 else "#3f5a73", 0)
    m.box(-4, -4, 8, -2, -4, 10, "#2f4152").put(-3, -4, 11, "#c9d0da").put(-2, -4, 11, "#c94848").box(2, -4, 9, 4, -4, 10, "#f0e6cf").box(2, -4, 9, 3, -4, 9, "#c94848")
    m.box(3, -4, 3, 4, -4, 4, "#1c1a20").put(2, -4, 4, "#1c1a20").put(-4, -4, 2, "#1c1a20")
    return m.lathe([(13, 3.8, "#e08a2c"), (14, 3.6, "#c9741f")]).lathe([(14, 2.3, DARKIN)])
@item("lt_mundir")
def _():
    B, B2, G = "#3e5fae", "#2f4989", "#e6bf5a"
    m = torso(M(), lambda x, y, z: G if z == 0 else B2 if abs(x) == 2 and y < 0 and z > 6 else B, lambda x, y, z: G if z == 6 else B, 0)
    for z in (2, 5, 8, 11):
        m.put(-1, -4, z, G).put(1, -4, z, G)
    # сумка через плечо
    m.line((-5, -4, 12), (4, -5, 1), "#8a5733", .7).box(3, -6, -3, 8, -4, 2, "#a8743f").box(3, -6, 1, 8, -6, 2, "#7d5229").box(5, -7, 0, 6, -7, 1, G).box(4, -6, 3, 6, -5, 4, "#fff6e6")
    return m.lathe([(13, 3.7, B2), (14, 3.5, B2)]).lathe([(14, 2.3, DARKIN)]).box(-5, -4, 9, -4, -4, 10, "#fff6e6")
@item("lt_pancir")
def _():
    m = torso(M(), lambda x, y, z: "#2a5a4b" if z % 4 == 0 or x == 0 else "#3f9b78" if z % 4 < 3 else "#66c79f", lambda x, y, z: "#2a5a4b" if z % 3 == 0 else "#3f9b78", 0)
    for sx in (-1, 1):
        m.ell(sx * 7, 0, 12, 3, 3.6, 2.6, "#2e7a60").ell(sx * 7, -1, 13.4, 1.6, 2, 1.4, "#8fe0ba")
    m.ell(-2.4, -4, 9, 1, .8, 1.6, "#c4f5de")
    return m.lathe([(13, 3.3, "#1f4539")]).lathe([(14, 2.3, DARKIN)]).box(-5, -4, 1, 5, -4, 1, "#c79a4e")
@item("lt_mantiya")
def _():
    N, N2, G = "#3a3576", "#2a2658", "#f0cf6a"
    m = torso(M(), lambda x, y, z: G if abs(x) == 1 and y < 0 else N2 if abs(x) < 1 and y < 0 else N, lambda x, y, z: G if z == 5 else N, 0)
    for z in range(-7, 0):
        w = 6.8 - z * .28
        for x in range(-9, 10):
            for y in range(-5, 6):
                if (x / w) ** 2 + (y / (3.8 - z * .2)) ** 2 <= 1.05:
                    m.put(x, y, z, G if z == -7 or abs(x) == 1 and y < 0 else N2 if x == 0 and y < 0 else N)
    fr = {}
    for (x, y, z) in m.v:
        if (x, z) not in fr or y < fr[(x, z)]:
            fr[(x, z)] = y
    for x, z in ((-4, 9), (4, 6), (-3, 3), (5, 0), (-5, -2), (4, -4), (-3, -5), (7, 9), (-7, 7)):
        if (x, z) in fr:
            m.put(x, fr[(x, z)], z, "#fff6c8")
    m.ell(4, -3.6, 10, 1.8, 1, 1.8, G).ell(5, -4.4, 10.6, 1.3, 1, 1.4, N)
    return m.lathe([(13, 4, G), (14, 3.8, N2), (15, 3.6, N2)]).lathe([(15, 2.4, DARKIN), (14, 2.4, DARKIN)])
@item("lt_shuba")
def _():
    f = lambda x, y, z: ["#ffffff", "#e6f1f7", "#cfe2ec"][(x * 7 + y * 3 + z * 5) % 3]
    m = torso(M(), lambda x, y, z: "#6fa9c9" if x == 0 and y < 0 else f(x, y, z), lambda x, y, z: "#ffffff" if z == 5 else f(x, y, z), 0)
    for z in range(-5, 0):
        for x in range(-8, 9):
            for y in range(-5, 6):
                if (x / 7.8) ** 2 + (y / 4.8) ** 2 <= 1.08:
                    m.put(x, y, z, f(x, y, z))
    m.ell(0, 0, 13.4, 5.4, 4.8, 2.4, "#ffffff").ell(0, 0, 15, 2.8, 2.6, 1.6, DARKIN)
    for z in (0, 4, 8):
        m.box(-1, -5, z, 1, -5, z, "#6fa9c9")
    return m

# ───── НОГИ ─────
@item("lt_kedy")
def _():
    b = boot(M(), lambda x, y, z: "#f6f1e6" if (x == 0 or z % 2 and abs(x) < 2) and y < 0 else "#d8434a", "#d8434a", "#f6f1e6", 7)
    fr = {}
    for (x, y, z) in b.v:
        if z in (1, 2) and ((x, z) not in fr or y < fr[(x, z)]):
            fr[(x, z)] = y
    for (x, z), y in fr.items():
        b.put(x, y, z, "#f6f1e6")
    m = pair(b)
    return m.put(3, 0, 5, "#f6f1e6")
@item("lt_lasty")
def _():
    b = M()
    for y in range(-13, 4):
        w = 2.4 if y > -3 else 2.4 + (-3 - y) * .34
        for x in range(-6, 7):
            if abs(x) <= w and not (y == -13 and x % 2):
                b.put(x, y, 0, "#2f9fb0" if x % 2 == 0 or y > -4 else "#5cc6d2")
    for z in range(1, 6):
        for x in range(-2, 3):
            for y in range(-2, 4):
                if z > 3 and math.hypot(x, y - 1) < 1.6:
                    b.put(x, y, z, DARKIN)
                elif math.hypot(x, y - .6) <= 2.9:
                    b.put(x, y, z, "#247c8b")
    b.box(-2, -2, 4, 2, -2, 4, "#f0c23a")
    m = M().add(b, 0, 3, 0).add(b, 11, 0, 0)
    return m
@item("lt_galoshi")
def _():
    b = boot(M(), lambda x, y, z: "#4b8f5a" if z < 9 else "#2f6b3f", "#4b8f5a", "#2f6b3f", 10)
    b.put(-1, -3, 7, "#c4f5c8").put(-1, -3, 6, "#c4f5c8")
    m = pair(b)
    # лягушка на носке
    return m.ell(8, -5, 4, 1.8, 1.6, 1.4, "#9bdc5a").put(7, -6, 6, "#ffffff").put(9, -6, 6, "#ffffff").put(7, -7, 6, "#1f3a1c").put(9, -7, 6, "#1f3a1c")
@item("lt_koshki")
def _():
    b = boot(M(), lambda x, y, z: "#e8d9b8" if z > 9 else "#4a3f55" if z == 6 else "#6b5a78", "#6b5a78", "#8d949e", 11)
    xs = [p for p in b.v if p[2] == min(q[2] for q in b.v)]
    z0 = xs[0][2]
    for (x, y, z) in xs:
        if (x % 2 == 0) and (y % 3 == 0):
            b.put(x, y, z0 - 1, "#dfe6ec").put(x, y, z0 - 2, "#dfe6ec")
    ymin = min(p[1] for p in xs)
    b.put(-1, ymin - 1, z0, "#dfe6ec").put(1, ymin - 1, z0, "#dfe6ec").put(-1, ymin - 2, z0 - 1, "#ffffff").put(1, ymin - 2, z0 - 1, "#ffffff")
    b.box(-3, -2, 4, 3, -2, 4, "#e08a2c")
    return pair(b)
@item("lt_tapki")
def _():
    b = M()
    b.ell(0, -1, 1, 3.4, 5.4, 1.4, "#b9a4d8").ell(0, -3.4, 2.4, 3.4, 3.4, 2.4, "#d9c8f2").ell(0, 2, 2.4, 2.2, 2.4, 1.2, "#6d5a8c")
    for sx in (-1, 1):
        b.ell(sx * 1.6, -4, 6, .9, .8, 2.4, "#efe4ff").put(sx * 1.6, -5, 6, "#f3a6c8").put(sx * 1, -7, 3, "#33304a")
    b.put(0, -7, 2, "#f3a6c8")
    return M().add(b, 0, 2, 0).add(b, 8, -1, 0)

# ───── КОЛЬЦА ─────
def ring(c, c2, r=5.6):
    return hoop(M(), r, 0, c, c2)
@item("lt_gayka")
def _():
    m = M()
    for x in range(-7, 8):
        for z in range(-7, 8):
            q = max(abs(z), abs(z) * .5 + abs(x) * .866)
            if q <= 6.4 and math.hypot(x, z) > 3.7:
                m.box(x, -2, z, x, 2, z, "#aeb6c2" if q > 5.4 else "#8d949e")
                m.put(x, -2, z, "#c9d0da" if z > x else "#a5adb9")
    for p in [(5, -2), (4, -3), (-5, 1), (-2, -5), (-1, -5)]:
        m.put(p[0], -2, p[1], "#b65a30")
    return m
@item("lt_kol_svet")
def _():
    m = ring("#c79a4e", "#9b7433").ell(0, 0, 9, 3.2, 3, 3.2, "#cdefff").ell(0, -1.4, 9, 2, 2, 2, "#fff27a").ell(0, -2.4, 9, 1, 1, 1, "#ffffff")
    m.box(-2, -1, 6, 2, 1, 6, "#c79a4e").put(0, 0, 13, "#c79a4e").put(0, 0, 12, "#c79a4e")
    return m
@item("lt_kol_koren")
def _():
    m = M()
    for i in range(90):
        a = i / 90 * math.tau
        m.ell(math.cos(a) * 5.8, math.sin(a * 4) * 1, math.sin(a) * 5.8, 1.1, 1.1, 1.1, "#7d5229" if i % 6 < 4 else "#5d3b1c")
        m.ell(math.cos(a) * 5.8, -math.sin(a * 4) * 1, math.sin(a) * 5.8, .9, .9, .9, "#a3733f")
    for sx in (-1, 1):
        m.line((0, 0, 6), (sx * 3, 0, 9), "#6fb044").ell(sx * 4, 0, 10, 1.9, .9, 1.3, "#8fd05a")
    return m.ell(0, -.5, 7.6, 1.2, 1.2, 1.2, "#e2607f")
@item("lt_kol_magnit")
def _():
    m = M()
    for i in range(120):
        a = i / 120 * math.tau
        if abs(math.cos(a)) < .34 and math.sin(a) > 0:
            continue
        m.ell(math.cos(a) * 5.8, 0, math.sin(a) * 5.8, 1.5, 1.5, 1.5, "#e3e8ef" if math.sin(a) > .72 else "#c94848" if math.cos(a) < 0 else "#4f74c9")
    return m.box(0, -1, 9, 1, 0, 10, "#ffcd3b").put(0, -1, 10, "#fff2b8")
@item("lt_kol_ship")
def _():
    m = ring("#5a5a64", "#3e3e47")
    for k in range(7):
        a = math.pi * (k / 6)
        for r in range(6, 11 if k == 3 else 9):
            m.ell(math.cos(a) * r, 0, math.sin(a) * r, .9 if r < 8 else .4, .9 if r < 8 else .4, .9 if r < 8 else .4, "#8b8b99" if r < 8 else "#dfe4ee")
    return m.box(-1, -2, 5, 1, -2, 6, "#c8323e")
@item("lt_kol_led")
def _():
    m = ring("#dfe9ef", "#a9bccb").box(-2, -1, 6, 2, 1, 6, "#dfe9ef")
    m.art(["...W...", "...L...", ".L.L.L.", "..LLL..", "WLLWLLW", "..LLL..", ".L.L.L.", "...L..."], {"W": ("#ffffff", 0), "L": ("#8fdcff", 0)}, -3, 6, -1)
    return m.ell(0, 0, 9, 1.4, 1.4, 1.4, "#5aa7d8")
@item("lt_ugolyok")
def _():
    m = ring("#4a4048", "#322b31").ell(0, 0, 8, 3.4, 2.8, 2.8, lambda x, y, z: "#ff8a2a" if (round(x) * 3 + round(y) + round(z) * 2) % 4 == 0 else "#3a2c2e")
    m.ell(0, -2, 8, 1.6, 1.4, 1.3, "#ffb03a").put(0, -4, 8, "#fff0a8")
    return m.put(-1, 0, 11, "#ff8a2a").put(-1, 0, 12, "#ffd35a").put(1, 0, 11, "#ff8a2a").put(0, 0, 13, "#ffd35a").put(0, 0, 11, "#ff6a1a").put(0, 0, 12, "#ff8a2a")

# ───── НА ШЕЮ ─────
@item("lt_kompas")
def _():
    m = chain(M(G="#c79a4e"))
    for x in range(-5, 6):
        for z in range(-5, 6):
            r = math.hypot(x, z)
            if r <= 5.3:
                m.put(x, 0, z, "#9b7433").put(x, -1, z, "#d8ab45" if r > 4.2 else "#fff6e2")
                if r > 4.2:
                    m.put(x, -2, z, "#e6bf5a")
    m.line((0, -2, 0), (2, -2, 3), "#c8323e").line((0, -2, 0), (-2, -2, -3), "#5a6a8c").put(0, -3, 0, "#33353c")
    return m.line((-3, -2, 3), (-1, -2, 1), "#b7c4cc").put(-1, -2, 2, "#b7c4cc")
@item("lt_pero")
def _():
    m = chain(M(G="#a8743f"))
    for i in range(14):
        t = i / 13
        z, x = 5 - i, round(math.sin(t * 2) * 2)
        w = [1, 2, 2, 3, 3, 3, 3, 3, 2, 2, 2, 1, 1, 0][i]
        m.box(x - w, 0, z, x + w, 0, z, "#eef3fb" if i < 9 else "#8fb4e8").put(x, -1, z, "#c79a4e" if i < 11 else "#8fb4e8")
        if i % 4 == 2:
            m.put(x + w, 0, z, None)
    return m.box(-1, -1, 5, 1, 1, 6, "#e2607f")
@item("lt_klever")
def _():
    m = chain(M(G="#b9c2cc"))
    m.box(-1, -1, 5, 1, 1, 6, "#8a6a4a")
    m.ell(0, 0, -.5, 5.2, 3, 5.4, lambda x, y, z: "#d6f3ee" if y > .5 or x * x / 27 + z * z / 29 > .72 else "")
    for dx, dz in ((-1.6, 1.6), (1.6, 1.6), (-1.6, -1.2), (1.6, -1.2)):
        m.ell(dx, -1, dz, 1.6, 1, 1.5, "#4fae4a").put(round(dx), -2, round(dz), "#8fe070")
    return m.line((0, -1, -2), (1, -1, -5), "#3b8a3a").put(-3, -2, 3, "#ffffff")
@item("lt_zub")
def _():
    m = chain(M(G="#7d5229"))
    m.box(-1, -1, 5, 1, 1, 6, "#c94848")
    for z in range(-7, 5):
        t = (4 - z) / 11
        w = round(2.6 * (1 - t) ** .7)
        x = round(t * t * 3)
        m.box(x - w, -1 if t < .7 else 0, z, x + w, 0, z, "#fff6e4" if t > .2 else "#e6d3a8")
    for sx, c in ((-1, "#5a86a8"), (1, "#e0b64a")):
        m.ell(sx * 3.6, 0, 7, 1.2, 1.2, 1.2, c)
    return m
@item("lt_rakushka")
def _():
    m = chain(M(G="#d9b56a"))
    for z in range(-6, 6):
        t = (5 - z) / 11
        w = 6.2 * math.sin(min(1, t * 1.02) * math.pi * .62)
        if z < -4:
            w *= .8
        for x in range(-7, 8):
            if abs(x) <= w:
                k = int(math.atan2(x, 6 - z) * 9 + 20)
                y = -2 + round(abs(x) * .35)
                m.box(x, y, z, x, 1, z, "#ffd9cf" if k % 2 else "#f2a08f")
    m.box(-2, -1, 5, 2, 1, 6, "#f2a08f")
    return m.ell(0, -3, -2, 1.5, 1.3, 1.5, "#fffaf6").put(-1, -4, -1, "#ffffff")
@item("lt_klyuch")
def _():
    m = chain(M(G="#a3552a"))
    for x in range(-3, 4):
        for z in range(0, 7):
            r = math.hypot(x, z - 3)
            if 1.4 < r <= 3.4:
                m.box(x, -1, z, x, 0, z, "#d8ab45" if x + z < 4 else "#b0862e")
    m.box(0, -1, -9, 0, 0, -1, "#d8ab45").box(-1, -1, -1, 1, 0, 0, "#b0862e").box(1, -1, -9, 3, 0, -8, "#d8ab45").box(1, -1, -6, 2, 0, -5, "#d8ab45")
    return m.put(0, -1, -4, "#7f9a5a").put(0, -1, -7, "#7f9a5a")
@item("lt_batareyka")
def _():
    m = chain(M(G="#2f3036"))
    m.lathe([(z, 2.7, "#d8794a" if z > 0 else "#2f3036") for z in range(-6, 4)]).lathe([(4, 1.3, "#dfe4ee"), (5, 1.3, "#dfe4ee")]).lathe([(3, 2.7, "#aeb6c2"), (-7, 2.7, "#aeb6c2")])
    m.art(["..Y", ".Y.", "YYY", ".Y.", "Y.."], {"Y": ("#ffe45c", 0)}, -1, -4, -3)
    return m.box(-1, -3, 2, 1, -3, 2, "#fff6e4").put(-3, 0, 3, "#6edcff").put(-4, 0, 5, "#6edcff").put(3, 0, 4, "#6edcff")
@item("lt_glaz")
def _():
    m = chain(M(G="#8b8b99"))
    m.ell(0, 0, 0, 4.7, 4.2, 4.7, "#f6f4ee").ell(0, -2.6, 0, 2.7, 2.2, 2.7, "#3fa58c").ell(0, -3.8, 0, 1.5, 1.4, 1.6, "#17141c").put(-1, -5, 1, "#ffffff")
    m.box(-1, -1, 5, 1, 1, 6, "#8b8b99")
    for a, b in (((3, -3, 2), (4, -1, 4)), ((-3, -3, -2), (-4, -1, -3))):
        m.line(a, b, "#d8798a")
    return m
@item("lt_golem")
def _():
    m = chain(M(G="#6b7079"))
    m.art([".SS.SS.", "SSSSSSS", "SSSSSSS", "SSSSSSS", ".SSSSS.", "..SSS..", "...S..."], {"S": ("#8b8f98", 2)}, -3, -2)
    m.paint(lambda x, y, z: "#73777f" if (x * 5 + y * 3 + z * 7) % 6 == 0 and m.v[(x, y, z)] == "#8b8f98" else None)
    m.line((0, -2, 3), (-1, -2, 1), "#ffb03a").line((-1, -2, 1), (1, -2, 0), "#ff8a2a").line((1, -2, 0), (0, -2, -1), "#ffb03a").put(-2, -2, 2, "#ff8a2a").put(2, -2, 2, "#ff8a2a")
    return m.box(-1, -1, 5, 1, 1, 5, "#6b7079").put(-3, -2, 3, "#7fae4d").put(-2, -2, 4, "#7fae4d").put(3, 0, 4, "#7fae4d")
@item("lt_kaplya")
def _():
    m = chain(M(G="#c4c8d8"))
    for z in range(-6, 6):
        t = (z + 6) / 11
        r = 4.2 * math.sqrt(max(0, 1 - ((t - .32) / .36) ** 2)) if t < .32 else 4.2 * (1 - (t - .32) / .72) ** 1.1
        for x in range(-5, 6):
            for y in range(-4, 5):
                if math.hypot(x, y * 1.2) <= r + .2:
                    m.put(x, y, z, "#2a2450" if (x + y * 2 + z * 3) % 7 else "#4a3f8c")
    for x, z in ((-1, 1), (2, -2), (0, -4), (-2, -3), (1, 2)):
        y = min((p[1] for p in m.v if p[0] == x and p[2] == z), default=0)
        m.put(x, y, z, "#e6dcff" if x < 1 else "#a58cff")
    return m.box(-1, -1, 5, 1, 1, 6, "#c4c8d8")


# ───── ВЕЩИ ОДНОЙ ЗЕМЛИ: та же форма, что у похожей вещи, свои краски (тёмная, средняя, светлая) ─────
def like(src, dark, mid, lite, keep=()):
    def f():
        m = I.ALL[src]() if src in I.ALL else None
        cs = {c: sum(I.rgb(c if c[0] == "#" else m.pal[c[0]])) / 765 for c in set(m.v.values())}
        lo, hi = min(cs.values()), max(cs.values())
        for p, c in m.v.items():
            if c not in keep:
                t = (cs[c] - lo) / max(hi - lo, .01)
                a, b, t = (I.rgb(dark), I.rgb(mid), t * 2) if t < .5 else (I.rgb(mid), I.rgb(lite), t * 2 - 1)
                m.v[p] = "#%02x%02x%02x" % tuple(int(x + (y - x) * t) for x, y in zip(a, b))
        return m
    return f
for name, src, *c in (("lt_smol_luk", "lt_luk_lozy", "#4f2f20", "#c8741c", "#ffc85a"), ("lt_yantar", "lt_glaz", "#8a4a12", "#ff9c24", "#fff0c0"), ("lt_tina", "lt_dozhdevik", "#2c4426", "#5f8038", "#a8c460"),
        ("lt_piyavka", "lt_led_klyk", "#4a1424", "#8a2a40", "#f0a878"), ("lt_son_kosa", "lt_serp", "#4a3470", "#a98ae0", "#fff0ff"), ("lt_motylek", "lt_kedy", "#5c3a9c", "#a67be0", "#fff2fb"),
        ("lt_pustota", "lt_mantiya", "#120e24", "#3a2a78", "#b49aff"), ("lt_molot_zv", "lt_grib", "#2c2640", "#6a6288", "#ffb45a"),
        ("lt_zarya_laty", "lt_mundir", "#8492b8", "#cfd6e6", "#ffffff"), ("lt_zarya_plashch", "lt_mantiya", "#5a0f1e", "#b3202c", "#cfa65c"), ("lt_zarya_sapogi", "lt_motylek", "#beb6ca", "#e9e6ee", "#ffffff"), ("lt_zarya_klinok", "lt_oskolok", "#8a94ac", "#d3dcea", "#ffffff")):
    I.ALL[name] = like(src, *c)


if __name__ == "__main__":
    import os
    force = "--force" in sys.argv
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    n = 0
    for name, f in I.ALL.items():
        if (want and name not in want) or (os.path.exists(os.path.join(I.OUT, name + ".vox")) and not force):
            continue
        f().save(name)
        n += 1
    print("Записано моделей: %d из %d" % (n, len(I.ALL)))
