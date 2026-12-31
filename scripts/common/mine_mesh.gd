class_name MineMesh
extends RefCounted
## Угольная шахта из кубиков: холм с входом, рельсы, вагонетка, куски угля. Начало координат — порог входа, вход смотрит в +z.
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
enum { NO, ROCK, SEAM, GLINT, BEAM, DARK, IRON, DIRT }

static func colors(d: CoalMineDef) -> Array:
	return [Color.BLACK, d.stone, d.coal, d.coal.lightened(0.16), d.wood, d.wood.darkened(0.3), Color(0.33, 0.33, 0.36), d.stone.darkened(0.45).lerp(d.coal, 0.4)]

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

## тот же холм в аниме-стиле (anime_rock.gd): гладкие глыбы, брусья крепи и уголь в глубине
static func hill_smooth(k: int, cols: Array) -> ArrayMesh:
	var vg := hill(k)
	var rock := AnimeRock.build(AnimeRock.pick(vg, [ROCK, DIRT]), [cols[ROCK], cols[ROCK], (cols[ROCK] as Color).darkened(0.12), cols[ROCK]], 34, AnimeRock.mat(), 0.0, func(p: Vector3) -> int:
		if p.y < 0.05 and absf(p.x) < DOOR.x:
			return 0
		if p.z < -DEEP:
			return 3
		return 4 if absf(p.x) < DOOR.x else 1 if p.x < 0.0 else 2)
	var wood := AnimeRock.build(AnimeRock.pick(vg, [BEAM, DARK]), [cols[BEAM], cols[BEAM], cols[DARK], cols[BEAM]], 1, AnimeRock.mat(), 0.0, func(p: Vector3) -> int:
		return (0 if p.z > -0.7 else 3) + (2 if p.y > DOOR.y - 0.1 else 0 if p.x < 0.0 else 1), 0)
	var coal := AnimeRock.build(AnimeRock.pick(vg, [SEAM, GLINT]), [cols[SEAM], cols[GLINT], cols[SEAM], cols[SEAM]], 7, AnimeRock.mat(true))
	return AnimeRock.join([rock, wood, coal])

static func lump_smooth(k: int, cols: Array) -> ArrayMesh:
	return AnimeRock.build(lump(k), [cols[SEAM], cols[GLINT], cols[SEAM], cols[SEAM]], 1, AnimeRock.mat(true), 0.0, Callable(), 11)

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
	_line(vg, Vector3(-0.7, 0.8, -0.8), Vector3(0.7, 0.95, 0.8), SEAM)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 16:   # уголь горкой из отдельных кусков
		var at := Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.6, 0.6))
		at.y = 1.2 - at.length() * 0.35
		vg.blob(at, Vector3(rng.randf_range(0.14, 0.24), rng.randf_range(0.13, 0.2), rng.randf_range(0.14, 0.24)), GLINT if i % 3 == 0 else SEAM)
	return vg

## кусок угля, лежит на земле: угловатый, со сколами
static func lump(k: int) -> VoxGrid:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31 + k
	var vg := VoxGrid.new()
	vg.setup(0.5, 0.6, 0.2, 0.07)
	var r := Vector3(rng.randf_range(0.22, 0.3), rng.randf_range(0.17, 0.24), rng.randf_range(0.19, 0.27))
	var cuts: Array[Plane] = []
	for i in 7:
		cuts.append(Plane(Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 1), rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.68, 0.85)))
	for iy in vg.h:
		for iz in vg.w:
			for ix in vg.w:
				var q := (vg.pos(ix, iy, iz) - Vector3(0, r.y * 0.6, 0)) / r
				if q.length() < 1.0 and cuts.all(func(c: Plane) -> bool: return c.distance_to(q) < 0.0):
					vg.vset(ix, iy, iz, GLINT if cuts[0].distance_to(q) > -0.3 or rng.randf() < 0.06 else SEAM)
	return vg
