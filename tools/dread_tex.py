"""Картинка страшной ночи: sprites/ground/dread.png (бесшовная). r — где мясо вырастет раньше, g — жилы, b — складки.
Запуск: python3 tools/dread_tex.py . Можно нарисовать и свою, главное — чтобы края сходились."""
import numpy as np
from PIL import Image
N = 512
rng = np.random.default_rng(66)
y, x = np.mgrid[0:N, 0:N] / N

def noise(cells, dx=0.0, dy=0.0):
	"""плавный шум с повтором: cells клеток на сторону"""
	g = rng.random((cells, cells))
	u, v = ((x + dx) % 1) * cells, ((y + dy) % 1) * cells
	i, j = np.floor(u).astype(int), np.floor(v).astype(int)
	f, h = u - i, v - j
	f, h = f * f * f * (f * (f * 6 - 15) + 10), h * h * h * (h * (h * 6 - 15) + 10)
	i, j = i % cells, j % cells
	a, b = g[j, i], g[j, (i + 1) % cells]
	c, d = g[(j + 1) % cells, i], g[(j + 1) % cells, (i + 1) % cells]
	return (a * (1 - f) + b * f) * (1 - h) + (c * (1 - f) + d * f) * h

def fbm(cells, n, dx=0.0, dy=0.0):
	return sum(noise(cells * 2 ** k, dx, dy) * 0.5 ** k for k in range(n)) / sum(0.5 ** k for k in range(n))

def even(a):
	"""каждой яркости поровну: доля земли под мясом выходит ровно как на ползунке"""
	r = np.empty(N * N); r[np.argsort(a.ravel())] = np.linspace(0, 1, N * N)
	return r.reshape(N, N)

def cells(count, dx, dy):
	"""до ближайшей точки и до второй"""
	pts = rng.random((count, 2))
	u, v = (x + dx) % 1, (y + dy) % 1
	d1 = np.full((N, N), 9.0); d2 = d1.copy()
	for px, py in pts:
		a, b = np.abs(u - px), np.abs(v - py)
		d = np.hypot(np.minimum(a, 1 - a), np.minimum(b, 1 - b))
		d2 = np.where(d < d1, d1, np.minimum(d2, d)); d1 = np.minimum(d1, d)
	return d1, d2

wx, wy = (fbm(5, 4) - 0.5) * 0.16, (fbm(5, 4) - 0.5) * 0.16
r = even(fbm(4, 5, wx, wy))
# жилы: границы искривлённых клеток, толстые и тонкие
g = np.zeros((N, N))
for count, w, top in ((13, 0.05, 1.0), (60, 0.026, 0.9), (200, 0.012, 0.78)):
	d1, d2 = cells(count, wx * 0.9, wy * 0.9)
	thick = 0.45 + 0.9 * fbm(6, 2)
	g = np.maximum(g, np.clip(1 - (d2 - d1) / (w * thick), 0, 1) * top)
# складки: бугры, вытянутые и смятые
d1, d2 = cells(70, wx * 1.3, wy * 1.3)
b = np.clip((d2 - d1) * 14, 0, 1) ** 0.6 * 0.75 + fbm(16, 3) * 0.25
b = (b - b.min()) / (b.max() - b.min())
Image.fromarray((np.stack([r, g, b], -1) * 255 + 0.5).astype(np.uint8)).save("sprites/ground/dread.png")
