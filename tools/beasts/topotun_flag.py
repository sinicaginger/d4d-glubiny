"""Полотнище флага топотунов: синяя ткань с золотой каймой и вышитым крылом. python3 tools/beasts/topotun_flag.py models/anime/beasts/topotun_flag.png
Слева — древко. Раздвоенный хвост вырезан прозрачностью"""
import sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter
S = 3; W, H = 1024 * S, 384 * S
im = Image.new("RGB", (W, H)); px = np.zeros((H, W, 3)); u = np.linspace(0, 1, W)[None, :, None]
a, b, c = (np.array(q, float) for q in ((27, 69, 156), (47, 120, 220), (126, 200, 250))); px = np.where(u < .55, a + (b - a) * u / .55, b + (c - b) * (u - .55) / .45) * np.ones((H, 1, 1)); im = Image.fromarray(px.astype(np.uint8)); d = ImageDraw.Draw(im)
notch = .76; edge = lambda m: [(m, m), (W - m * 2.6, m), (W * notch - m * 1.5, H / 2), (W - m * 2.6, H - m), (m, H - m)]
def line(m, w, col): q = [(x * S, y * S) for x, y in [(p[0] / S, p[1] / S) for p in edge(m * S)]]; d.line(q + [q[0], q[1]], fill=col, width=w * S, joint="curve")
line(26, 13, (247, 190, 72)); line(44, 4, (255, 244, 216))
def feather(x, y, L, w, ang, col):          # перо: гладкий лист с темнеющим стержнем
    t = np.linspace(0, 1, 40); r = w * np.sin(np.pi * t ** .8) ** .7; ca, sa = np.cos(ang), np.sin(ang); up = [(x + (t_ * L) * ca - r_ * sa, y + (t_ * L) * sa + r_ * ca) for t_, r_ in zip(t, r)]; dn = [(x + (t_ * L) * ca + r_ * sa, y + (t_ * L) * sa - r_ * ca) for t_, r_ in zip(t, r)]
    d.polygon([(p * S, q * S) for p, q in up + dn[::-1]], fill=col, outline=(27, 69, 156), width=2 * S); d.line([((x + L * .05 * ca) * S, (y + L * .05 * sa) * S), ((x + L * .8 * ca) * S, (y + L * .8 * sa) * S)], fill=(178, 205, 236), width=2 * S)
for i in range(6): feather(210 + i * 4, 240 - i * 7, 285 - i * 23, 18, np.radians(8 - i * 13), (253, 240, 214))
for i in range(5): feather(206 + i * 4, 236 - i * 7, 176 - i * 15, 16, np.radians(4 - i * 15), (255, 250, 236))
d.ellipse([(184 * S), (196 * S), (252 * S), (264 * S)], fill=(247, 190, 72), outline=(255, 244, 216), width=5 * S)
al = Image.new("L", (W, H), 0); ImageDraw.Draw(al).polygon([(0, 8 * S), (W - 12 * S, 8 * S), (W * notch, H / 2), (W - 12 * S, H - 8 * S), (0, H - 8 * S)], fill=255); im.putalpha(al)
im.resize((1024, 384), Image.LANCZOS).save(sys.argv[1])
