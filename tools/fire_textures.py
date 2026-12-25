#!/usr/bin/env python3
"""Картинки костра: sprites/fire/{flame,smoke}.png
Запуск из корня проекта: python3 tools/fire_textures.py [flame|smoke] (нужны numpy, scipy и Pillow; пламя считается несколько минут).
flame.png — 8×8 кадров по кругу: пламя посчитано как настоящий горячий газ. Красный канал — яркость, зелёный — жар (цвета даёт config/fire.tres).
smoke.png — 2×2 клуба дыма. Красный, зелёный, синий — как клуб освещён справа, сверху, слева; прозрачность — густота.
Свои картинки той же раскладки можно положить вместо этих или выбрать в config/fire.tres."""
import os
import sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
from scipy import fft
from scipy.ndimage import gaussian_filter, map_coordinates, zoom

OUT = os.path.join(os.path.dirname(__file__), "..", "sprites", "fire")
CPU = os.cpu_count() or 4
POOL = ThreadPoolExecutor(CPU)


def noise3(shape, size, seed, octaves=4, gain=0.55):
    """Мягкий трёхмерный шум, 0 в среднем, разброс 1. size — размер крупных пятен в клетках."""
    r = np.random.default_rng(seed)
    out = np.zeros(shape, np.float32)
    amp = 1.0
    for _ in range(octaves):
        n = [max(2, int(np.ceil(s / size)) + 3) for s in shape]
        g = r.normal(size=n).astype(np.float32)
        at = np.meshgrid(*[np.arange(s, dtype=np.float32) / size + 1.0 for s in shape], indexing="ij")
        out += amp * map_coordinates(g, at, order=2, mode="nearest", prefilter=False)
        amp *= gain
        size = max(size * 0.5, 1.0)
    return (out - out.mean()) / out.std()


# ───── ПЛАМЯ ─────

NX, NY, NZ = 80, 128, 80      # клетки: вбок, вверх, вглубь
DX = 1.65 / NY                # м на клетку: область высотой 1.65 м
FPS, SUB = 24, 3
FRAMES, BLEND = 64, 18
FW, FH = 128, 192             # кадр
UP = 0.9                      # ровная тяга вверх, м/с: без неё языки сворачиваются грибами
BURN, CURL, PULL, WIDE = 1.55, 0.15, 11.0, 0.29   # как быстро гаснет, завихрения, подъёмная сила, радиус очага, м


def flame():
    dt = 1.0 / (FPS * SUB)
    y, x, z = [a.astype(np.float32) for a in np.meshgrid(np.arange(NY), np.arange(NX), np.arange(NZ), indexing="ij")]
    grid = [y, x, z]
    ky = np.fft.fftfreq(NY)[:, None, None] * 2 * np.pi / DX
    kx = np.fft.fftfreq(NX)[None, :, None] * 2 * np.pi / DX
    kz = np.fft.rfftfreq(NZ)[None, None, :] * 2 * np.pi / DX
    k2 = (ky ** 2 + kx ** 2 + kz ** 2).astype(np.float32)
    k2[0, 0, 0] = 1.0
    ks = [k.astype(np.float32) for k in (ky, kx, kz)]
    vel = [np.zeros((NY, NX, NZ), np.float32) for _ in range(3)]
    fire = np.zeros((NY, NX, NZ), np.float32)      # сколько языку ещё гореть, 1..0
    heat = np.zeros_like(fire)                     # горячий воздух: тянет вверх и после пламени
    cx, cz = (NX - 1) / 2, (NZ - 1) / 2
    rad = np.hypot(x - cx, z - cz) * DX
    # у краёв области воздух успокаивается
    edge = np.minimum.reduce([x, NX - 1 - x, z, NZ - 1 - z, NY - 1 - y, y + 3]) / 8.0
    calm = np.clip(edge, 0, 1).astype(np.float32)
    base = np.clip((WIDE - rad) / 0.06, 0, 1) * (y * DX < 0.1)   # ровный до самого верха: иначе в языках видны слои
    bed = noise3((420, NX, NZ), 13, 3, 3)          # где сейчас разгорелось: первый размер — время
    push = [noise3((NY + 400, NX, NZ), 16, 7 + i, 3) for i in range(2)]
    at = lambda f, c, o=1: map_coordinates(f, c, order=o, mode="nearest", prefilter=False)

    def keen(f, back, fwd):
        """Перенос с поправкой: языки не размываются."""
        a = at(f, back)
        b = at(a, fwd)
        c = a + 0.4 * (f - b)
        lo, hi = at(f, [np.floor(q) for q in back]), at(f, [np.ceil(q) for q in back])
        m = gaussian_filter(a, 0.7)
        return np.clip(c, np.minimum(np.minimum(lo, hi), m), np.maximum(np.maximum(lo, hi), m))

    warm = int(2.2 * FPS)
    shots = []
    for step in range((warm + FRAMES + BLEND) * SUB):
        air = [vel[0] + UP, vel[1], vel[2]]
        back = [g - v * (dt / DX) for g, v in zip(grid, air)]
        fwd = [g + v * (dt / DX) for g, v in zip(grid, air)]
        jobs = [POOL.submit(keen, f, back, fwd) for f in (*vel, fire, heat)]
        vel[0], vel[1], vel[2], fire, heat = [j.result() for j in jobs]
        t = step * 1.4 / SUB
        i = int(t) % 418
        b = bed[i] * (1 - t % 1) + bed[i + 1] * (t % 1)
        src = base * np.clip(0.55 + 0.75 * b, 0, 1)[None]
        fire = np.maximum(fire - dt * (BURN + 1.1 * np.clip(rad / 0.3, 0, 1)), 0)
        fire = np.maximum(fire, src)
        heat = np.maximum(heat * np.exp(-dt * 1.6), np.minimum(fire * 1.6, 1))
        # тяга, завихрения и дрожь воздуха
        w = np.gradient(vel[0], DX), np.gradient(vel[1], DX), np.gradient(vel[2], DX)
        cy = w[1][2] - w[2][1]
        cx_ = w[2][0] - w[0][2]
        cz_ = w[0][1] - w[1][0]
        mag = np.sqrt(cy ** 2 + cx_ ** 2 + cz_ ** 2)
        gy, gx, gz = np.gradient(mag, DX)
        ln = np.sqrt(gy ** 2 + gx ** 2 + gz ** 2) + 1e-3
        gy, gx, gz = gy / ln, gx / ln, gz / ln
        e = CURL * DX * dt * 9
        vel[0] = vel[0] + e * (gz * cx_ - gx * cz_) + dt * PULL * heat
        vel[1] = vel[1] + e * (gy * cz_ - gz * cy)
        vel[2] = vel[2] + e * (gx * cy - gy * cx_)
        o = 399 - int(step * 2.8 / SUB) % 399
        for q, k in ((1, 0), (2, 1)):
            vel[q] = vel[q] + dt * 5.0 * push[k][o:o + NY] * np.clip(heat * 2, 0, 1)
        vel = [v * calm for v in vel]
        # газ не сжимается, но у огня расширяется
        f = [fft.rfftn(v, workers=CPU) for v in vel]
        div = 1j * sum(k * a for k, a in zip(ks, f)) - fft.rfftn(gaussian_filter(src, 1.5) * 5.0, workers=CPU)
        vel = [fft.irfftn(a + 1j * k * div / k2, s=(NY, NX, NZ), workers=CPU).astype(np.float32) for a, k in zip(f, ks)]
        if step % SUB == SUB - 1 and step // SUB >= warm:
            lum = np.clip(fire / 0.3, 0, 1) ** 1.5 * (0.35 + fire)
            total = lum.sum(2)
            shots.append((total * DX, (lum * fire).sum(2) / (total + 1e-4)))
            if len(shots) % 16 == 0:
                print("кадров", len(shots), "жар до", round(float(np.argmax(np.where(total.max(1) > 0.5)[0])) * DX, 2), "м, ветер", round(float(vel[0].max()), 1), flush=True)
    sheet = np.zeros((FH * 8, FW * 8, 3), np.float32)
    for i in range(FRAMES):
        a, h = shots[i]
        if i < BLEND:   # начало вырастает из конца: круг без шва
            k = i / BLEND
            k = k * k * (3 - 2 * k)
            a2, h2 = shots[FRAMES + i]
            h = (h * a * k + h2 * a2 * (1 - k)) / (a * k + a2 * (1 - k) + 1e-5)
            a = a * k + a2 * (1 - k)
        s = (FH / NY, FW / NX)
        a = np.clip(zoom(a, s, order=3), 0, None)
        h = zoom(h, s, order=1)
        lum = 1 - np.exp(-a * 11.0)
        fr = np.dstack([lum, h, np.zeros_like(h)])
        yy, xx = np.mgrid[0:FH, 0:FW]
        rim = np.clip(np.minimum.reduce([xx, FW - 1 - xx, FH - 1 - yy]) / 7.0, 0, 1)
        fr[..., 0] *= rim
        r, c = divmod(i, 8)
        sheet[r * FH:(r + 1) * FH, c * FW:(c + 1) * FW] = fr[::-1]
    save("flame.png", sheet)


# ───── ДЫМ ─────

def smoke():
    n, size = 112, 256
    ax = (np.arange(n, dtype=np.float32) + 0.5) / n * 2 - 1
    y, x, z = np.meshgrid(ax, ax, ax, indexing="ij")
    sheet = np.zeros((size * 2, size * 2, 4), np.float32)
    for i in range(4):
        w = [noise3((n, n, n), 34, 100 + i * 7 + k, 3) * 0.11 for k in range(3)]
        r = np.sqrt((x + w[0]) ** 2 + (y + w[1]) ** 2 + (z + w[2]) ** 2)
        big = 1 - np.abs(noise3((n, n, n), 26, 200 + i, 5, 0.6)) * 0.9      # клубы: круглые бока, острые складки
        d = np.clip((0.62 - r) * 2.6 + big * 0.55 - 0.15, 0, 1) * np.clip((0.97 - np.sqrt(x * x + y * y + z * z)) * 6, 0, 1)
        d = d * 0.11
        through = np.exp(-(np.cumsum(d[:, :, ::-1], 2)[:, :, ::-1]))       # что видно с нашей стороны (z = +1)
        see = through * d
        alpha = 1 - np.exp(-d.sum(2) * 0.8)
        lit = []
        for axis, back in ((1, True), (0, True), (1, False)):                # свет справа, сверху, слева
            q = np.flip(d, axis) if back else d
            q = np.cumsum(q, axis)
            q = np.flip(q, axis) if back else q
            s = np.exp(-gaussian_filter(q, 1.0) * 0.75)
            lit.append((s * see).sum(2) / (see.sum(2) + 1e-5))
        im = np.dstack([*lit, alpha])[::-1]
        k = size / n
        im = np.dstack([zoom(im[..., c], k, order=3) for c in range(4)])
        row, col = divmod(i, 2)
        sheet[row * size:(row + 1) * size, col * size:(col + 1) * size] = im
    save("smoke.png", sheet)


def save(name, a):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name))


if __name__ == "__main__":
    for what in sys.argv[1:] or ["flame", "smoke"]:
        {"flame": flame, "smoke": smoke}[what]()
