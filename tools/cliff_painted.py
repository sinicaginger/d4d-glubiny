#!/usr/bin/env python3
"""Рисованный камень для скал: sprites/cliffs/paint_<вид>.png (цвет), _n.png (неровности), _h.png (высота: светлое торчит, тёмное — щель).
Запуск из корня проекта: python3 tools/cliff_painted.py [вид …] (нужны numpy и Pillow).
Камень сложен из глыб, у каждой глыбы несколько ровных граней. Грань закрашена почти одним тоном, рёбра светлые, щели тёмные и чуть синие:
как в рисованных играх, а не как на фотографии. Всё нарисовано этим кодом, чужих картинок нет."""
import os
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from cliff_textures import N, OUT, X, Y, fbm, blur, step, near, ramp   # noqa: E402

FAR = 99.0


def spread(count, seed, ax=1.0, ay=1.0):
    """Точки по картинке примерно на равных расстояниях (ax, ay — как в blocks)."""
    r = np.random.default_rng(seed)
    pts = [r.random(2)]
    while len(pts) < count:
        c = r.random((40, 2))
        d = near(c[:, None] - np.array(pts)[None]) * (ax, ay)
        pts.append(c[np.argmax((d ** 2).sum(2).min(1))])
    return np.array(pts)


def blocks(count, faces, seed, steep=1.0, ax=1.0, ay=1.0, warp=0.004, out=0.35, flat=0.45, x=None, y=None):
    """Глыбы с ровными гранями. ax, ay — во сколько раз глыба уже по этой оси; flat — насколько широкая у глыбы передняя грань.
    Возвращает: высоту, номер глыбы, номер грани, расстояние до ребра и до щели (в долях картинки), наклон грани."""
    r = np.random.default_rng(seed)
    x = (X if x is None else x) + warp * fbm(4, 3, seed=seed + 1)
    y = (Y if y is None else y) + warp * fbm(4, 3, seed=seed + 2)
    size = 1 / np.sqrt(count)
    best = np.full((N, N), -FAR, np.float32)
    second = best.copy()
    ridge = best.copy()
    who = np.zeros((N, N), np.int32)
    face = np.zeros((N, N), np.int32)
    slopes = np.zeros((count * (faces + 1), 2), np.float32)
    for i, (cx, cy) in enumerate(spread(count, seed + 3, ax, ay)):
        top = r.uniform(0, out)
        turn = r.random() * 6.283
        g0 = r.normal(0, 0.16, 2)                                      # передняя грань, почти ровная
        planes = [(top, *g0)]
        for j in range(1, faces + 1):
            a = turn + (j + r.uniform(-0.3, 0.3)) * 6.283 / faces
            k = steep * r.uniform(0.7, 1.5)
            planes.append((top + k * flat * r.uniform(0.45, 1.3), -k * np.cos(a), -k * np.sin(a)))
        slopes[i * (faces + 1):(i + 1) * (faces + 1)] = [p[1:] for p in planes]
        # длинная глыба выходит за край картинки: рисуем и её копии с той стороны
        for sx in ((0,) if ax > 0.7 else (-1, 0, 1)):
            for sy in ((0,) if ay > 0.7 else (-1, 0, 1)):
                dx = ((near(x - cx) + sx) * ax / size).astype(np.float32)
                dy = ((near(y - cy) + sy) * ay / size).astype(np.float32)
                low = np.full((N, N), FAR, np.float32)
                low2 = low.copy()
                mine = np.zeros((N, N), np.int32)
                for j, (v0, gx, gy) in enumerate(planes):
                    v = (v0 + gx * dx + gy * dy).astype(np.float32)
                    under = v < low
                    low2 = np.where(under, low, np.minimum(low2, v))
                    low = np.where(under, v, low)
                    mine[under] = j
                up = low > best
                second = np.where(up, best, np.maximum(second, low))
                ridge = np.where(up, low2 - low, ridge)
                best = np.where(up, low, best)
                who[up] = i
                face[up] = i * (faces + 1) + mine[up]
    return best, who, face, even(ridge), even(best - second), slopes[face]


def even(d):
    """Разницу высот — в расстояние до линии, в долях картинки: линии одной толщины на пологих и крутых гранях."""
    gx = np.minimum(np.abs(np.roll(d, -1, 1) - d), np.abs(d - np.roll(d, 1, 1)))
    gy = np.minimum(np.abs(np.roll(d, -1, 0) - d), np.abs(d - np.roll(d, 1, 0)))
    return np.minimum(d / (np.sqrt(gx ** 2 + gy ** 2) + 1e-5) / N, 1.0).astype(np.float32)


def paint(name, h, face, ridge, gap, slope, cols, metres, depth, seed, contrast=1.0, edge=0.30, dark=0.55, own=0.11, line=1.0, tone=None):
    """Раскраска. cols — от тени к свету; edge — светлые рёбра, dark — тёмные щели, own — разнобой граней, line — толщина линий."""
    r = np.random.default_rng(seed)
    n = face.max() + 1
    lo, hi = np.percentile(h, 0.2), np.percentile(h, 99.8)
    h = np.clip((h - lo) / (hi - lo), 0, 1)
    # свет сверху и чуть слева. У грани один тон, к верху она светлее, мазки кисти едва заметны
    t = 0.50 + contrast * (0.17 * slope[..., 1] + 0.08 * slope[..., 0]) + own * r.normal(size=n)[face]
    brush = fbm(7, 3, 0.55, 0.6, 1.8, seed + 1)
    t = t + 0.030 * brush + 0.045 * np.clip(fbm(2, 2, seed=seed + 2), -2, 2) + 0.16 * (h - 0.5)
    if tone is not None:
        t = t + tone
    col = ramp(blur(t, 0.9), cols)                                             # края граней без зубчиков
    m = 1 / metres * line
    hand = 0.75 + 0.35 * fbm(6, 3, 0.6, seed=seed + 3)                         # нажим кисти: линия то толще, то пропадает
    rim = (1 - step(0.015 * m, 0.075 * m, ridge / np.clip(hand, 0.25, 2))) * np.clip(hand, 0, 1)
    col = col + (np.array(cols[-1]) / 255 * 1.12 - col) * (edge * rim)[..., None]
    soft = 1 - step(0.0, 0.60 * m, gap)
    hard = (1 - step(0.02 * m, 0.10 * m, gap / np.clip(hand, 0.4, 2)))
    # щель видна не везде: местами глыбы срослись, иначе скала похожа на мостовую
    open_ = 0.12 + 0.88 * step(-0.35, 0.75, fbm(3, 3, 0.5, seed=seed + 4))
    soft = soft * open_
    hard = blur(np.maximum.reduce([hard, np.roll(hard, 1, 0), np.roll(hard, 1, 1)]), 1.0) * open_
    shade = np.array(cols[0]) / 255 * np.array([0.42, 0.45, 0.56])
    col = col * (1 - 0.20 * soft[..., None])
    col = col + (shade - col) * (dark * hard)[..., None]
    # под выступами камень темнее, на выступах светлее
    big = blur(h, 26) - h
    col *= np.clip(1 - 0.45 * np.clip(big, 0, 1) + 0.25 * np.clip(-big, 0, 1), 0.4, 1.4)[..., None]
    h = np.clip(h - 0.14 * hard - 0.04 * soft, 0, 1)
    hs = blur(h, 1.2)
    k = depth / metres * N * 0.5
    nx = (np.roll(hs, -1, 1) - np.roll(hs, 1, 1)) * k
    ny = (np.roll(hs, -1, 0) - np.roll(hs, 1, 0)) * k
    nn = np.stack([-nx, ny, np.ones_like(h)], 2)
    nn /= np.linalg.norm(nn, axis=2, keepdims=True)
    os.makedirs(OUT, exist_ok=True)
    for suffix, a in (("", col), ("_n", nn * 0.5 + 0.5), ("_h", h)):
        Image.fromarray(np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "paint_" + name + suffix + ".png"))
    print(name, "средний цвет", (np.clip(col, 0, 1).mean((0, 1)) * 255).astype(int))


GREY = [(70, 76, 92), (104, 110, 122), (142, 145, 150), (178, 177, 172), (212, 207, 194)]     # в тон кирпичу замков
SAND = [(116, 66, 52), (160, 98, 66), (198, 138, 90), (226, 178, 122), (246, 214, 162)]
DARK = [(40, 44, 60), (62, 68, 84), (88, 94, 108), (118, 122, 130), (156, 156, 156)]


def facets():
    """Крупные сколы: большие гранёные глыбы."""
    h, who, face, ridge, gap, s = blocks(13, 6, 300, 0.9, 1.15, 0.85, 0.005, 0.5, 0.40)
    h2, _, f2, r2, g2, s2 = blocks(75, 4, 320, 0.8, 1.2, 0.9, 0.003, 0.3, 0.5)
    paint("facets", h + 0.10 * h2, face, ridge, gap, s + 0.22 * s2, GREY, 14.0, 1.3, 301)


def slabs():
    """Отвесные плиты: высокие узкие глыбы, как на скалах у моря."""
    h, who, face, ridge, gap, s = blocks(17, 5, 340, 0.8, 1.75, 0.55, 0.006, 0.7, 0.42)
    h2, _, f2, r2, g2, s2 = blocks(60, 4, 360, 0.8, 1.5, 0.7, 0.003, 0.3, 0.5)
    paint("slabs", h + 0.09 * h2, face, ridge, gap, s + 0.2 * s2, GREY, 14.0, 1.3, 341)


def ledges():
    """Пласты: широкие плоские глыбы, лежащие рядами."""
    h, who, face, ridge, gap, s = blocks(20, 5, 380, 0.85, 0.52, 1.9, 0.006, 0.8, 0.40)
    h2, _, f2, r2, g2, s2 = blocks(60, 4, 400, 0.8, 0.8, 1.4, 0.003, 0.3, 0.5)
    band = 0.10 * np.random.default_rng(381).normal(size=who.max() + 1)[who]
    paint("ledges", h + 0.09 * h2, face, ridge, gap, s + 0.2 * s2, SAND, 13.0, 1.2, 382, tone=band)


def rounds():
    """Округлые валуны, вросшие друг в друга: мягкий, самый сказочный."""
    h, who, face, ridge, gap, s = blocks(18, 9, 420, 0.75, 1.0, 1.0, 0.007, 0.35, 0.62)
    paint("rounds", blur(h, 9), face, ridge, gap, np.stack([blur(s[..., 0], 14), blur(s[..., 1], 14)], 2), GREY, 12.0, 1.2, 421,
          edge=0.0, own=0.0, contrast=1.25, line=1.2, tone=0.07 * np.random.default_rng(422).normal(size=who.max() + 1)[who])


def columns():
    """Гранёные столбы разной высоты."""
    h, who, face, ridge, gap, s = blocks(26, 4, 440, 1.0, 2.6, 0.36, 0.003, 0.8, 0.36)
    paint("columns", h, face, ridge, gap, s, DARK, 12.0, 1.2, 441, contrast=1.1)


ALL = {"facets": facets, "slabs": slabs, "ledges": ledges, "rounds": rounds, "columns": columns}
if __name__ == "__main__":
    for name in sys.argv[1:] or ALL:
        ALL[name]()
