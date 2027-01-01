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

# ───── АНИМЕ-ВИД (галочка things в config/anime.tres) ─────

## кусок пути 0.8 м: шпала и два рельса с подошвой и головкой
static func rail_smooth(cols: Array) -> ArrayMesh:
	var h := HomeLook.new(HomeDef.new())
	h._r.seed = 4
	var wood: Color = (cols[BEAM] as Color).lerp(cols[DARK], 0.45)
	var iron: Color = (cols[IRON] as Color).lerp(Color(0.62, 0.6, 0.62), 0.35)
	h.bar(Vector3(-0.78, -0.1, -0.14), Vector3(0.78, 0.045, 0.1), HomeLook.WOOD, wood, 0.03, 0.012)
	for s: float in [-0.5, 0.5]:
		h.bar(Vector3(s - 0.075, 0.04, -0.41), Vector3(s + 0.075, 0.07, 0.41), HomeLook.STONE, iron.darkened(0.25), 0.01)
		h.bar(Vector3(s - 0.022, 0.06, -0.41), Vector3(s + 0.022, 0.13, 0.41), HomeLook.STONE, iron.darkened(0.15), 0.006)
		h.bar(Vector3(s - 0.045, 0.12, -0.41), Vector3(s + 0.045, 0.165, 0.41), HomeLook.STONE, iron.lightened(0.18), 0.015)
		for e: float in [-0.1, 0.1]:         # костыли
			h.box(Transform3D(Basis(Vector3.UP, 0.3), Vector3(s + e, 0.065, -0.02)), Vector3(0.045, 0.05, 0.045), HomeLook.STONE, iron.darkened(0.1), 0.012)
	return LogMesh._done(h)

## вагонетка: дощатый кузов в железных полосах, круглые колёса, уголь горкой
static func cart_smooth(cols: Array) -> ArrayMesh:
	var h := HomeLook.new(HomeDef.new())
	h._r.seed = 9
	var iron: Color = (cols[IRON] as Color).lerp(Color(0.55, 0.54, 0.58), 0.3)
	var wood: Color = cols[BEAM]
	var b := AnimeBuild.new()
	b.h = h
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.45, 0.45]:
			var o := Vector3(s * 0.44, 0.31, z)
			b._lathe("metal", o, [Vector2(0.0, -0.02), Vector2(0.07, -0.02), Vector2(0.075, 0.02), Vector2(0.17, 0.02), Vector2(0.18, -0.0), Vector2(0.235, 0.0), Vector2(0.24, 0.02), Vector2(0.21, 0.05), Vector2(0.205, 0.11), Vector2(0.16, 0.12), Vector2(0.15, 0.08), Vector2(0.07, 0.08), Vector2(0.06, 0.15), Vector2(0.0, 0.155)], 22, [iron.darkened(0.1), iron, iron.darkened(0.2)], Vector3(s, 0, 0))
			for i in 5:
				var a := TAU * float(i) / 5.0
				h.box(Transform3D(Basis(Vector3.RIGHT, a), o + Vector3(s * 0.085, cos(a) * 0.11, sin(a) * 0.11)), Vector3(0.03, 0.12, 0.04), HomeLook.STONE, iron.lightened(0.05), 0.01)
	for z: float in [-0.45, 0.45]:
		h.bar(Vector3(-0.5, 0.28, z - 0.03), Vector3(0.5, 0.34, z + 0.03), HomeLook.STONE, iron.darkened(0.25), 0.012)
	h.bar(Vector3(-0.42, 0.33, -0.72), Vector3(0.42, 0.43, 0.72), HomeLook.WOOD, wood.darkened(0.3), 0.03)
	# стенки: доски, расходятся кверху
	var y0 := 0.42
	var y1 := 1.02
	var w0 := Vector2(0.58, 0.7)
	var w1 := Vector2(0.78, 0.9)
	for side in 4:
		var long := side < 2
		var s := 1.0 if side % 2 == 0 else -1.0
		for i in 3:
			var t0 := float(i) / 3.0
			var t1 := float(i + 1) / 3.0
			var m := (t0 + t1) * 0.5
			var e := w0.lerp(w1, m)
			var tilt := atan2(w1.x - w0.x, y1 - y0)
			var hh := (y1 - y0) / 3.0 / cos(tilt) - 0.012
			var y := lerpf(y0, y1, m)
			if long:
				h.box(Transform3D(Basis(Vector3(0, 0, 1), -tilt * s), Vector3(e.x * s, y, 0)), Vector3(0.06, hh, e.y * 2.0), HomeLook.WOOD, h._vary(wood, 0.14), 0.018, 0.005)
			else:
				h.box(Transform3D(Basis(Vector3(1, 0, 0), tilt * s), Vector3(0, y, e.y * s)), Vector3(e.x * 2.0, hh, 0.06), HomeLook.WOOD, h._vary(wood, 0.14), 0.018, 0.005)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			h.sweep(PackedVector3Array([Vector3(w0.x * sx, y0 - 0.02, w0.y * sz), Vector3(w1.x * sx, y1 + 0.02, w1.y * sz)]), Vector3(sx, 0, -sz).normalized(), 0.16, 0.13, HomeLook.STONE, iron)
	for q: Array in [[0.44, 0.0], [1.0, 0.97]]:
		var e := w0.lerp(w1, q[1]) + Vector2.ONE * 0.035
		for s: float in [-1.0, 1.0]:
			h.bar(Vector3(s * e.x - 0.035, float(q[0]) - 0.04, -e.y - 0.03), Vector3(s * e.x + 0.035, float(q[0]) + 0.04, e.y + 0.03), HomeLook.STONE, iron, 0.015)
			h.bar(Vector3(-e.x - 0.03, float(q[0]) - 0.04, s * e.y - 0.035), Vector3(e.x + 0.03, float(q[0]) + 0.04, s * e.y + 0.035), HomeLook.STONE, iron, 0.015)
	for i in 5:         # заклёпки
		for s: float in [-1.0, 1.0]:
			h.box(Transform3D(Basis.IDENTITY, Vector3(s * (w1.x + 0.07), 1.0, -0.72 + 0.36 * float(i))), Vector3(0.03, 0.045, 0.045), HomeLook.STONE, iron.lightened(0.25), 0.012)
	var out := LogMesh._done(h)
	var coal := AnimeRock.build(AnimeRock.pick(cart(), [SEAM, GLINT]), [cols[SEAM], cols[GLINT], cols[SEAM], cols[SEAM]], 9, AnimeRock.mat(true))
	if coal != null:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, coal.surface_get_arrays(0))
		out.surface_set_material(out.get_surface_count() - 1, coal.surface_get_material(0))
	return out
