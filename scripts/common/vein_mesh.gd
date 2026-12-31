class_name VeinMesh
extends RefCounted
## Жилы руды и заваленные пещерки из кубиков. Ставит их scripts/dungeon/12z2_mining.gd, настройки — config/mining.tres и config/veins.

const VOX := 0.12
const G_VOX := 0.2
const G_DOOR := Vector2(1.0, 2.0)     # полуширина и высота входа в пещерку, м
const G_DEEP := 2.6                   # глубина ниши, м
const G_LUMPS := [
	[Vector3(0, 0.4, -2.3), Vector3(3.1, 3.4, 2.6)], [Vector3(-2.3, 0.0, -1.7), Vector3(1.9, 2.0, 1.8)],
	[Vector3(2.2, 0.0, -2.2), Vector3(2.0, 2.6, 2.0)], [Vector3(0.6, 0.3, -3.8), Vector3(2.4, 2.4, 1.8)],
]
enum { NO, ROCK, DARK, PALE, ORE, MOSS, DIRT }

## гранёная глыба: столб со скошенным верхом, наклонён наружу
static func _slab(vg: VoxGrid, at: Vector2, half: Vector2, high: float, lean: Vector2, turn: float, tilt: Vector2) -> void:
	var r := half.length() + absf(lean.x) + absf(lean.y) + 0.2
	var a := vg.cell(Vector3(at.x - r, -vg.below, at.y - r))
	var b := vg.cell(Vector3(at.x + r, high + 0.6, at.y + r))
	for iy in range(a.y, b.y + 1):
		for iz in range(a.z, b.z + 1):
			for ix in range(a.x, b.x + 1):
				var p := vg.pos(ix, iy, iz)
				var up := maxf(p.y, 0.0) / high
				var q := (Vector2(p.x, p.z) - at - lean * up).rotated(turn)
				var k := 1.0 - 0.38 * up
				var cut := q.x * tilt.x + q.y * tilt.y
				if absf(q.x) < half.x * k and absf(q.y) < half.y * k and absf(q.x) / half.x + absf(q.y) / half.y < 1.5 * k and p.y < high + cut:
					var v := DARK if posmod(ix * 7 + iy * 3 + iz * 5, 11) == 0 else ROCK
					vg.vset(ix, iy, iz, PALE if p.y > high + cut - VOX * 1.4 else v, false)

## жила: порода и самородки отдельно (у самородков свой блеск). left — какая доля самородков ещё цела
static func vein(k: int, size: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 311 + k * 17
	var vg := VoxGrid.new()
	vg.setup(1.9 * size, 2.7 * size, 0.7, VOX)
	var n := 5
	_slab(vg, Vector2.ZERO, Vector2(0.78, 0.66) * size, 2.0 * size, Vector2(0.12, -0.05) * size, rng.randf() * TAU, Vector2(0.5, 0.3))
	for i in n:
		var a := TAU * (float(i) + rng.randf_range(-0.2, 0.2)) / float(n)
		var o := Vector2.from_angle(a)
		_slab(vg, o * rng.randf_range(0.6, 0.8) * size, Vector2(rng.randf_range(0.42, 0.6), rng.randf_range(0.38, 0.5)) * size,
			rng.randf_range(0.7, 1.45) * size, o * rng.randf_range(0.15, 0.4) * size, rng.randf() * TAU, Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.7, 0.7)))
	# самородки сидят на поверхности гроздьями
	var ore := VoxGrid.new()
	ore.setup(1.9 * size, 2.7 * size, 0.7, VOX)
	var skin: Array[Vector3i] = []
	for q in vg.fill:
		var c := Vector3i(q % vg.w, q / (vg.w * vg.w), (q / vg.w) % vg.w)
		if vg.pos(c.x, c.y, c.z).y > 0.2 and (vg.vget(c.x + 1, c.y, c.z) == 0 or vg.vget(c.x - 1, c.y, c.z) == 0 or vg.vget(c.x, c.y, c.z + 1) == 0 or vg.vget(c.x, c.y, c.z - 1) == 0):
			skin.append(c)
	var hubs: Array[Vector3] = []
	for t in 300:
		if hubs.size() >= 14 or skin.is_empty():
			break
		var c := skin[rng.randi() % skin.size()]
		var p := vg.pos(c.x, c.y, c.z)
		if hubs.any(func(h: Vector3) -> bool: return h.distance_to(p) < 0.5 * size):
			continue
		hubs.append(p)
		var r := rng.randf_range(0.18, 0.31) * size
		ore.blob(p, Vector3(r, r * rng.randf_range(0.8, 1.3), r), ORE)
		for q in 3:   # крошки вокруг
			ore.blob(p + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * r * 1.3, Vector3.ONE * r * 0.5, PALE)
	return [vg, ore]

## что осталось от выработанной жилы
static func rubble(k: int, size: float) -> VoxGrid:
	var rng := RandomNumberGenerator.new()
	rng.seed = 97 + k
	var vg := VoxGrid.new()
	vg.setup(1.6 * size, 0.7, 0.5, VOX)
	for i in 7:
		var o := Vector2.from_angle(TAU * float(i) / 7.0 + rng.randf()) * rng.randf_range(0.15, 1.05) * size
		_slab(vg, o, Vector2.ONE * rng.randf_range(0.17, 0.34) * size, rng.randf_range(0.12, 0.34), Vector2.ZERO, rng.randf() * TAU, Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)))
	return vg

static func rock_cols(rock: Color, ore: Color, grass := Color.GREEN) -> Array:
	return [Color.BLACK, rock, rock.darkened(0.28), rock.lightened(0.2), ore, grass, rock.darkened(0.5)]

## скала с нишей. Порог в начале координат, вход смотрит в +z
static func grot(k: int, moss := false) -> VoxGrid:
	var no := FastNoiseLite.new()
	no.seed = 171 + k
	no.frequency = 0.3
	var vg := VoxGrid.new()
	vg.setup(5.9, 4.4, 1.6, G_VOX)
	var flip := -1.0 if k % 2 == 1 else 1.0
	for iz in vg.w:
		for ix in vg.w:
			var p := vg.pos(ix, 0, iz)
			if p.z > 0.6:
				continue
			var top := -INF
			for l: Array in G_LUMPS:
				var c: Vector3 = l[0]
				var r: Vector3 = l[1]
				var q := Vector2((p.x * flip - c.x) / r.x, (p.z - c.z) / r.z).length_squared()
				if q < 1.0:
					top = maxf(top, c.y + r.y * sqrt(1.0 - q))
			if absf(p.x) < G_DOOR.x + 0.8 and p.z > -1.4 and p.z < 0.2:   # лоб над входом
				top = maxf(top, 2.9 - absf(p.x) * 0.25)
			if top < 0.0:
				continue
			top += no.get_noise_2d(p.x * 1.4, p.z * 1.4) * 0.8
			top = snappedf(top, G_VOX * 2.0)
			var hole := absf(p.x) < G_DOOR.x and p.z > -G_DEEP
			for iy in vg.h:
				var y := vg.pos(ix, iy, iz).y
				if y > top:
					break
				if hole and y > 0.0 and y < G_DOOR.y - (0.4 if absf(p.x) > G_DOOR.x - 0.3 else 0.0):
					continue
				var v: int = ROCK
				if moss and fposmod(y + no.get_noise_3d(p.x, y, p.z) * 0.8, 1.3) < 0.3:
					v = DARK
				if moss and y > top - G_VOX * 1.5 and y > 0.8 and no.get_noise_2d(p.x * 2.0 + 40.0, p.z * 2.0) > -0.15:
					v = MOSS
				if hole and y <= 0.0:
					v = DIRT
				vg.vset(ix, iy, iz, v)
	return vg

## часть скалы с нишей, чтобы гладкие глыбы (anime_rock.gd) не закрыли проём: пол, левый бок, правый, задняя стена, верх
static func grot_part(p: Vector3) -> int:
	if p.y < 0.05:
		return 0
	if p.z < -G_DEEP:
		return 3
	if absf(p.x) < G_DOOR.x:
		return 4
	return 1 if p.x < 0.0 else 2

## завал во входе: глыбы от пола до потолка
static func plug(k: int) -> VoxGrid:
	var rng := RandomNumberGenerator.new()
	rng.seed = 53 + k
	var vg := VoxGrid.new()
	vg.setup(1.6, 2.3, 0.4, VOX)
	var at := [Vector3(-0.5, 0.35, 0), Vector3(0.45, 0.4, 0.1), Vector3(-0.05, 0.95, 0.12), Vector3(-0.66, 1.2, -0.05), Vector3(0.65, 1.2, 0), Vector3(0.0, 1.65, 0), Vector3(0.0, 0.2, 0.35), Vector3(-0.6, 1.75, -0.1), Vector3(0.6, 1.75, -0.1)]
	for i in at.size():
		var r := rng.randf_range(0.42, 0.56)
		vg.blob(at[i], Vector3(r * 1.1, r, r * 0.85), [ROCK, DARK, PALE][i % 3])
	return vg
