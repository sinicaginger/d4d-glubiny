#!/usr/bin/env python3
"""Камень замков: sprites/castle/<что>.png (цвет), _n.png (неровности), у кладки и плит ещё _h.png (высота: светлое торчит, тёмное — шов).
Запуск из корня проекта: python3 tools/castle_textures.py [brick stone slate flags] (нужны numpy и Pillow).
Всё нарисовано этим кодом, чужих картинок нет. Кладка: 12 рядов на 3.6 м — столько же рядов у зубцов, углов и выступающих камней
в scripts/common/castle_mesh.gd (ROW), поэтому швы совпадают."""
import os
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from cliff_textures import N, X, Y, fbm, blur, step, unit, near, chipped, cracks, ramp   # noqa: E402

OUT = os.path.join(os.path.dirname(__file__), "..", "sprites", "castle")


def finish(name, h, col, metres, depth, dark=1.0, edge=0.5, height=True, widths=((2, 0.8), (6, 0.8), (18, 0.5))):
    """h — высота 0..1, col — цвет без теней: тень в швах и светлые кромки берутся из высоты."""
    h = np.clip(h, 0, 1).astype(np.float32)
    cav = np.zeros((N, N), np.float32)
    for px, k in widths:
        cav += k * (blur(h, px) - h)
    shade = np.clip(1 - dark * 1.5 * np.clip(cav, 0, 1), 0.2, 1)
    light = 1 + edge * np.clip(-cav, 0, 0.3)
    col = np.clip(col * (shade * light)[..., None], 0, 1)
    k = depth / metres * N
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * k
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * k
    n = np.stack([-gx, gy, np.ones_like(h)], 2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    os.makedirs(OUT, exist_ok=True)
    for suffix, a in (("", col), ("_n", n * 0.5 + 0.5)) + ((("_h", h),) if height else ()):
        Image.fromarray(np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + suffix + ".png"), optimize=True)
    print(name, "средний цвет", (col.mean((0, 1)) * 255).astype(int))


def courses(count, seed, wmin, wmax, metres, sway):
    """Ряды кирпичей разной длины. Возвращает для каждой точки: номер кирпича, расстояние до его края (м), место внутри него (-1..1)."""
    r = np.random.default_rng(seed)
    wx = sway * fbm(9, 3, seed=seed + 1)
    wy = sway * fbm(9, 3, seed=seed + 2)
    y = np.mod(Y + wy, 1.0) * count
    row = np.minimum(y.astype(int), count - 1)
    fy = y - row
    dy = np.minimum(fy, 1 - fy) / count * metres
    who = np.zeros((N, N), np.int32)
    dx = np.zeros((N, N), np.float32)
    px = np.zeros((N, N), np.float32)
    total = 0
    prev = np.array([-1.0])
    for k in range(count):
        for _ in range(60):   # швы соседних рядов не совпадают
            w = []
            while sum(w) < metres - wmin * 0.6:
                w.append(r.uniform(wmin, wmax))
            e = np.cumsum(w) / sum(w)
            e = np.mod(e + r.random(), 1.0)
            if np.abs(near(e[:, None] - prev[None, :])).min() > 0.09 / metres:
                break
        prev = e
        e = np.sort(e)
        m = row == k
        x = np.mod(X[m] + wx[m], 1.0)
        i = np.searchsorted(e, x, side="right") - 1
        a = np.where(i < 0, e[-1] - 1, e[i])
        b = np.where(i + 1 < len(e), e[(i + 1) % len(e)], e[0] + 1)
        who[m] = total + np.mod(i, len(e))
        dx[m] = np.minimum(x - a, b - x) * metres
        px[m] = (x - a) / (b - a) * 2 - 1
        total += len(e)
    # скруглённые углы: расстояние до края прямоугольника со срезанными углами
    rad = 0.035
    qx = np.maximum(rad - dx, 0)
    qy = np.maximum(rad - dy, 0)
    d = np.where((dx < rad) & (dy < rad), rad - np.sqrt(qx ** 2 + qy ** 2), np.minimum(dx, dy))
    return who, d.astype(np.float32), px, (fy * 2 - 1).astype(np.float32), total


def brick():
    metres = 3.6
    who, d, px, py, n = courses(12, 210, 0.38, 0.78, metres, 0.0011)
    r = np.random.default_rng(211)
    ragged = d + 0.004 * fbm(40, 4, 0.65, seed=212) - 0.006 * np.clip(fbm(14, 4, 0.6, seed=213) - 0.8, 0, 2)
    body = step(0.004, 0.030, ragged)                     # кирпич с завалившимися кромками
    base = r.uniform(0.62, 0.92, n)[who]
    tilt = r.normal(0, 0.07, (n, 2))
    face = base + tilt[who, 0] * px + tilt[who, 1] * py
    pillow = 0.05 * (1 - px ** 4) * (1 - py ** 4)
    chip, _, _ = chipped(420, 0.30, 0.22, 214, 0.003)
    chip2, _, _ = chipped(2200, 0.24, 0.18, 219, 0.002)
    pits = step(1.5, 2.4, fbm(70, 3, 0.7, seed=215))
    crack = cracks(5, 1.6, 216)
    stone = face + pillow + 0.12 * chip + 0.06 * chip2 + 0.018 * fbm(60, 4, 0.7, seed=217) - 0.08 * pits - 0.05 * crack
    lost = (r.random(n) < 0.035)[who]                     # кое-где камень выкрошился глубже соседей
    stone = np.where(lost, stone * 0.45, stone)
    mortar = 0.13 + 0.03 * fbm(50, 4, 0.7, seed=218)
    h = mortar * (1 - body) + stone * body
    # серый: от холодного сизого до тёплого пыльного, у каждого кирпича свой
    t = np.clip(r.normal(0.5, 0.19, n), 0, 1)[who] + 0.06 * fbm(6, 5, seed=220)
    col = ramp(t, [(92, 94, 99), (117, 119, 123), (140, 141, 142), (164, 162, 158)])
    warm = (r.random(n) < 0.16)[who] * 0.6
    col *= 1 + warm[..., None] * np.array([0.05, 0.0, -0.08])
    cool = (r.random(n) < 0.18)[who] * 0.6
    col *= 1 + cool[..., None] * np.array([-0.045, -0.005, 0.045])
    col *= (1 + 0.055 * np.clip(fbm(170, 2, 0.8, seed=221), -2, 2) + 0.05 * np.clip(fbm(24, 4, 0.6, seed=222), -2, 2))[..., None]
    lich = step(1.3, 2.2, fbm(12, 5, 0.62, seed=223)) * 0.35
    col = col * (1 - lich[..., None]) + np.array([0.66, 0.67, 0.60]) * lich[..., None]
    mc = np.array([0.50, 0.49, 0.47]) * (1 + 0.06 * fbm(80, 3, 0.7, seed=224))[..., None]
    col = mc * (1 - body[..., None]) + col * body[..., None]
    finish("brick", h, col, metres, 0.075, dark=0.62)


def stone():
    # тёсаный камень без швов: углы, пояса, зубцы, рамы
    metres = 2.4
    chip, _, _ = chipped(260, 0.26, 0.26, 230, 0.004)
    chip2, _, _ = chipped(1800, 0.24, 0.18, 231, 0.002)
    tool = fbm(26, 3, 0.7, 0.7, 2.2, 232)                   # следы резца
    pits = step(1.3, 2.3, fbm(52, 3, 0.7, seed=233))
    h = 0.6 + 0.16 * chip + 0.08 * chip2 + 0.018 * tool + 0.02 * fbm(9, 5, 0.6, seed=234) - 0.07 * pits
    t = 0.55 + 0.13 * fbm(4, 5, seed=236)
    col = ramp(t, [(102, 105, 111), (130, 132, 136), (154, 154, 153), (178, 175, 169)])
    col *= (1 + 0.06 * np.clip(fbm(150, 2, 0.8, seed=237), -2, 2))[..., None]
    lich = step(1.1, 2.1, fbm(9, 5, 0.62, seed=238)) * 0.4
    col = col * (1 - lich[..., None]) + np.array([0.68, 0.69, 0.60]) * lich[..., None]
    finish("stone", unit(h), col, metres, 0.05, dark=0.6, height=False)


def slate():
    # сланцевая черепица: ряды внахлёст, низ каждой плитки торчит и бросает тень
    metres = 3.0
    count = 14
    r = np.random.default_rng(240)
    y = np.mod(Y + 0.0010 * fbm(12, 3, seed=241), 1.0) * count
    row = np.minimum(y.astype(int), count - 1)
    fy = y - row                                          # 0 — верх плитки (под соседней), 1 — нижний край
    n_in = 13
    x = np.mod(X + 0.0008 * fbm(12, 3, seed=242) + row * 0.5 / n_in, 1.0) * n_in
    i = np.minimum(x.astype(int), n_in - 1)
    shift = r.uniform(-0.13, 0.13, (count, n_in + 1))
    shift[:, -1] = shift[:, 0]
    fx = x - i
    lo = shift[row, i]
    hi = 1 + shift[row, i + 1]
    i2 = np.where(fx < lo, i - 1, np.where(fx > hi, i + 1, i)) % n_in
    dx = np.minimum(np.abs(fx - lo), np.abs(fx - hi)) / n_in * metres
    who = row * n_in + i2
    n = count * n_in
    drop = r.uniform(0.0, 0.10, n)[who]
    low = (1 - drop - fy) / count * metres + 0.003 * fbm(60, 3, 0.7, seed=243)
    tile = step(0.0, 0.010, low) * step(0.001, 0.008, dx)
    body = 0.30 + 0.5 * fy + r.uniform(-0.09, 0.09, n)[who] + 0.012 * fbm(20, 5, 0.7, 2.0, 0.6, 244)
    under = 0.22 + r.uniform(-0.03, 0.03, n)[who]
    h = body * tile + under * (1 - tile)
    t = np.clip(r.normal(0.48, 0.2, n), 0, 1)[who] + 0.06 * fbm(6, 4, seed=245)
    col = ramp(t, [(56, 62, 74), (80, 87, 100), (102, 108, 118), (128, 130, 134)])
    col *= (1 + 0.05 * np.clip(fbm(140, 3, 0.8, seed=246), -2, 2))[..., None]
    lich = step(1.2, 2.2, fbm(8, 5, 0.62, seed=247)) * 0.4
    col = col * (1 - lich[..., None]) + np.array([0.50, 0.52, 0.44]) * lich[..., None]
    finish("slate", h, col, metres, 0.05, height=False, widths=((2, 0.9), (7, 0.7)))


def flags():
    # каменные плиты двора и полов: неровные многоугольники, в щелях земля и мох
    metres = 4.0
    r = np.random.default_rng(250)
    k = 6
    pts = []
    for a in range(k):
        for b in range(k):
            pts.append(((a + 0.5 + r.uniform(-0.38, 0.38) + (b % 2) * 0.5) / k % 1.0, (b + 0.5 + r.uniform(-0.38, 0.38)) / k))
    x = X + 0.004 * fbm(8, 4, seed=251)
    y = Y + 0.004 * fbm(8, 4, seed=252)
    d1 = np.full((N, N), 9.0, np.float32)
    d2 = d1.copy()
    who = np.zeros((N, N), np.int32)
    for i, (cx, cy) in enumerate(pts):
        d = np.sqrt(near(x - cx) ** 2 + near(y - cy) ** 2).astype(np.float32)
        near1 = d < d1
        d2 = np.where(near1, d1, np.minimum(d2, d))
        d1 = np.where(near1, d, d1)
        who[near1] = i
    gap = (d2 - d1) * 0.5 * metres
    body = step(0.012, 0.05, gap + 0.006 * fbm(30, 4, 0.7, seed=253))
    chip, _, _ = chipped(300, 0.2, 0.18, 254, 0.003)
    top = r.uniform(0.62, 0.86, len(pts))[who] + 0.10 * chip + 0.015 * fbm(50, 4, 0.7, seed=255)
    h = body * top + (1 - body) * (0.14 + 0.03 * fbm(40, 4, seed=257))
    t = np.clip(r.normal(0.5, 0.16, len(pts)), 0, 1)[who] + 0.07 * fbm(5, 5, seed=258)
    col = ramp(t, [(86, 88, 92), (112, 113, 115), (136, 135, 132), (158, 154, 147)])
    col *= (1 + 0.06 * np.clip(fbm(160, 2, 0.8, seed=259), -2, 2))[..., None]
    moss = np.clip(fbm(5, 4, seed=260) * 0.4 + 0.5, 0, 1)[..., None]
    soil = np.array([0.24, 0.22, 0.18]) * (1 - moss) + np.array([0.24, 0.29, 0.14]) * moss
    col = col * body[..., None] + soil * (1 - body[..., None])
    finish("flags", h, col, metres, 0.06, dark=0.75)


ALL = {"brick": brick, "stone": stone, "slate": slate, "flags": flags}
if __name__ == "__main__":
    for name in sys.argv[1:] or ALL:
        ALL[name]()
