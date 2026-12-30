class_name MineMesh
extends RefCounted
## Угольная шахта из кубиков: холм с входом, рельсы, вагонетка, кучи угля. Начало координат — порог входа, вход смотрит в +z.
## Ставит её scripts/dungeon/12z_coal_mine.gd, настройки — config/coal_mine.tres (CoalMineDef).

const VOX := 0.2
const ROOT := 2.0            # на столько холм уходит в землю, м
const DOOR := Vector2(1.1, 2.3)      # полуширина и высота входа, м
const DEEP := 3.4            # глубина хода, м
# глыбы холма: середина, полуоси
const LUMPS := [
	[Vector3(0, 0.6, -3.4), Vector3(4.4, 4.6, 3.9)], [Vector3(-3.3, 0.2, -2.6), Vector3(2.7, 2.7, 2.6)],
	[Vector3(3.2, 0.2, -3.2), Vector3(2.7, 3.5, 2.7)], [Vector3(1.3, 0.5, -5.6), Vector3(3.4, 3.2, 2.6)],
]
enum { NO, ROCK, SEAM, MOSS, BEAM, DARK, IRON, DIRT }

static func colors(d: CoalMineDef, grass: Color) -> Array:
	return [Color.BLACK, d.stone, d.coal, grass, d.wood, d.wood.darkened(0.3), Color(0.33, 0.33, 0.36), d.stone.darkened(0.45).lerp(d.coal, 0.4)]

## холм с входом и крепью
static func hill(k: int) -> VoxGrid:
	var no := FastNoiseLite.new()
	no.seed = 71 + k
	no.frequency = 0.28
	var vg := VoxGrid.new()
	vg.setup(8.6, 5.8, ROOT, VOX)
	var flip := -1.0 if k % 2 == 1 else 1.0
	for iz in vg.w:
		for ix in vg.w:
			var p := vg.pos(ix, 0, iz)
			if p.z > 1.0 or p.z < -8.4:
				continue
			var top := -INF          # верх скалы в этом столбце
			for l: Array in LUMPS:
				var c: Vector3 = l[0]
				var r: Vector3 = l[1]
				var q := Vector2((p.x * flip - c.x) / r.x, (p.z - c.z) / r.z).length_squared()
				if q < 1.0:
					top = maxf(top, c.y + r.y * sqrt(1.0 - q))
			if top < 0.0:
				continue
			top += no.get_noise_2d(p.x * 1.3, p.z * 1.3) * 1.1
			top = snappedf(top, VOX * 3.0) + (VOX if no.get_noise_2d(p.x * 4.0, p.z * 4.0) > 0.1 else 0.0)   # уступами
			var hole := absf(p.x) < DOOR.x and p.z > -DEEP
			for iy in vg.h:
				var y := vg.pos(ix, iy, iz).y
				if y > top:
					break
				if hole and y > 0.0 and y < DOOR.y:
					continue
				var v: int = ROCK
				var band := y + p.x * 0.22 * flip + no.get_noise_3d(p.x, y, p.z) * 0.9
				if fposmod(band, 1.7) < 0.42:
					v = SEAM
				if y > top - VOX * 1.5 and y > 1.2 and no.get_noise_2d(p.x * 2.0 + 40.0, p.z * 2.0) > -0.12:
					v = MOSS
				if hole and y <= 0.0:
					v = DIRT
				vg.vset(ix, iy, iz, v)
	# лоб над входом: скала доходит до крепи
	_box(vg, Vector3(-1.9, -ROOT, -1.6), Vector3(-DOOR.x, 2.5, 0.2), ROCK, false)
	_box(vg, Vector3(DOOR.x, -ROOT, -1.6), Vector3(1.9, 2.5, 0.2), ROCK, false)
	_box(vg, Vector3(-1.7, DOOR.y, -1.6), Vector3(1.7, 3.3, 0.0), ROCK, false)
	# крепь: у порога и в глубине
	for z: float in [0.3, -1.7]:
		var out := 0.25 if z > 0.0 else 0.0
		for s: float in [-1.0, 1.0]:
			var x := s * (DOOR.x + out * 0.6)
			_box(vg, Vector3(x - 0.2, -0.8, z - 0.2), Vector3(x + 0.2, DOOR.y, z + 0.2), BEAM)
		_box(vg, Vector3(-DOOR.x - out - 0.4, DOOR.y - 0.1, z - 0.2), Vector3(DOOR.x + out + 0.4, DOOR.y + 0.3, z + 0.2), DARK if z > 0.0 else BEAM)
	# завал в глубине
	vg.blob(Vector3(0, 0.0, -DEEP), Vector3(1.4, 1.5, 1.1), SEAM)
	return vg

static func _box(vg: VoxGrid, a: Vector3, b: Vector3, v: int, over := true) -> void:
	var p := vg.cell(a + Vector3.ONE * VOX * 0.5)
	var q := vg.cell(b - Vector3.ONE * VOX * 0.5)
	for y in range(p.y, q.y + 1):
		for z in range(p.z, q.z + 1):
			for x in range(p.x, q.x + 1):
				vg.vset(x, y, z, v, over)

## кусок пути длиной 0.8 м: шпала и две рельсы
static func rail() -> VoxGrid:
	var vg := VoxGrid.new()
	vg.setup(1.0, 0.4, 0.5, 0.1)
	_line(vg, Vector3(-0.75, -0.1, -0.15), Vector3(0.75, 0.05, 0.1), DARK)
	for s: float in [-0.5, 0.5]:
		_line(vg, Vector3(s - 0.05, 0.05, -0.45), Vector3(s + 0.05, 0.15, 0.45), IRON)
	return vg

static func _line(vg: VoxGrid, a: Vector3, b: Vector3, v: int) -> void:
	var p := vg.cell(a + Vector3.ONE * 0.05)
	var q := vg.cell(b - Vector3.ONE * 0.05)
	for y in range(p.y, q.y + 1):
		for z in range(p.z, q.z + 1):
			for x in range(p.x, q.x + 1):
				vg.vset(x, y, z, v)

## вагонетка с углём
static func cart() -> VoxGrid:
	var vg := VoxGrid.new()
	vg.setup(1.1, 1.5, 0.0, 0.1)
	for s: float in [-0.5, 0.5]:   # колёса
		for z: float in [-0.45, 0.45]:
			for y in 4:
				for q in 4:
					if (y in [1, 2]) or (q in [1, 2]):
						vg.put(Vector3(s, 0.15 + y * 0.1, z - 0.15 + q * 0.1), IRON)
	for i in 6:   # кузов расширяется кверху
		var e := 0.1 * (i / 2)
		_line(vg, Vector3(-0.6 - e, 0.4 + i * 0.1, -0.7 - e), Vector3(0.6 + e, 0.5 + i * 0.1, 0.7 + e), IRON if i in [0, 5] else BEAM)
	vg.blob(Vector3(0, 0.95, 0), Vector3(0.7, 0.36, 0.8), SEAM)
	return vg

## куча угля
static func heap(k: int) -> VoxGrid:
	var vg := VoxGrid.new()
	var r := 1.1 + 0.25 * k
	vg.setup(r + 0.6, r, 0.8, 0.14)
	vg.blob(Vector3.ZERO, Vector3(r, r * 0.62, r * 0.85), SEAM)
	vg.blob(Vector3(r * 0.5, 0, r * 0.3), Vector3(r, r, r) * 0.45, SEAM)
	return vg
