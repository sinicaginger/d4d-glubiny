class_name NightRootMesh
extends RefCounted
## Корень кошмара из кубиков: сухой узел днём, живой корень в страшную ночь, цветущее дерево, когда он уснул. Живой и цветущий — одна и та же форма.
## Ставит scripts/dungeon/12z2b_night_root.gd, цвета — config/night_root.tres.

const VOX := 0.17
const HEART := Vector3(0, 5.2, 0)
enum { NO, WOOD, DARK, PALE, MOSS, PINK, WHITE, ROSE }

## изогнутая плеть через точки, толщина от ra к rb
static func _whip(vg: VoxGrid, pts: Array, ra: float, rb: float, seed_: int) -> void:
	var n := (pts.size() - 1) * 6
	var was: Vector3 = pts[0]
	for i in range(1, n + 1):
		var t := float(i) / float(n) * float(pts.size() - 1)
		var k := mini(int(t), pts.size() - 2)
		var p: Vector3 = (pts[k] as Vector3).cubic_interpolate(pts[k + 1], pts[maxi(k - 1, 0)], pts[mini(k + 2, pts.size() - 1)], t - float(k))
		var u := float(i) / float(n)
		vg.line(was, p, lerpf(ra, rb, u), lerpf(ra, rb, u), DARK if (i + seed_) % 5 == 0 else WOOD)
		was = p

static func _strand(a0: float, high: float) -> Array:
	var out := []
	for i in 9:
		var t := float(i) / 8.0
		# снизу широко, потом туго, вокруг сердца — клеткой, наверху сходятся
		var r: float = [1.5, 0.95, 0.6, 0.5, 0.75, 1.25, 1.3, 0.8, 0.35][i]
		var a := a0 + t * 3.4
		out.append(Vector3(cos(a) * r, -0.5 + t * (high + 0.5), sin(a) * r))
	return out

static func _body(vg: VoxGrid, rng: RandomNumberGenerator) -> void:
	for i in 4:
		var a := TAU * float(i) / 4.0
		var pts := _strand(a, 6.9)
		var out := Vector3(cos(a + 3.4), 0, sin(a + 3.4))
		pts.append(Vector3(0, 7.5, 0) + out * 0.9)   # коготь наружу
		pts.append(Vector3(0, 8.3, 0) + out * 1.7)
		_whip(vg, pts, 0.46, 0.1, i)
	for i in 8:   # корни дугами уходят в землю
		var a := TAU * (float(i) + rng.randf_range(-0.25, 0.25)) / 8.0
		var o := Vector3(cos(a), 0, sin(a))
		var sd := Vector3(-o.z, 0, o.x) * rng.randf_range(-0.8, 0.8)
		var far := rng.randf_range(3.0, 4.9)
		var hump := rng.randf_range(0.5, 1.3)
		_whip(vg, [o * 0.7 + Vector3(0, 1.3, 0), o * far * 0.45 + sd * 0.5 + Vector3(0, hump, 0), o * far * 0.75 + sd + Vector3(0, hump * 0.45, 0), o * far + sd * 1.4 + Vector3(0, -0.6, 0)], 0.36, 0.14, i)
		if i % 2 == 0:   # шип
			var b := o * far * 0.45 + sd * 0.5 + Vector3(0, hump, 0)
			vg.line(b, b + o * 0.35 + Vector3(0, 0.75, 0), 0.14, 0.05, DARK)

static func _grid(half: float, high: float) -> VoxGrid:
	var vg := VoxGrid.new()
	vg.setup(half, high, 0.9, VOX)
	return vg

## [тело, то, что светится]
static func awake() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var vg := _grid(5.6, 8.8)
	_body(vg, rng)
	var lit := _grid(5.6, 8.8)
	lit.blob(HEART, Vector3(0.62, 0.85, 0.62), WOOD)
	lit.blob(HEART, Vector3(0.36, 0.55, 0.36), PALE, true)
	for i in 26:   # огоньки в складках
		var p := (_strand(TAU * float(i % 4) / 4.0, 6.9)[rng.randi_range(1, 7)] as Vector3) * Vector3(1.32, 1, 1.32)
		lit.blob(p + Vector3(0, rng.randf_range(-0.4, 0.4), 0), Vector3.ONE * rng.randf_range(0.1, 0.17), WOOD)
	return [vg, lit]

static func bloom() -> VoxGrid:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var vg := _grid(6.6, 11.4)
	_body(vg, rng)
	for q in vg.fill:   # мох сверху на дугах
		var y := q / (vg.w * vg.w)
		if (float(y) + 0.5) * vg.s - vg.below < 1.7 and rng.randf() < 0.6 and (y + 1 >= vg.h or vg.g[q + vg.w * vg.w] == 0):
			vg.g[q] = MOSS
	var crown := [[Vector3(0, 9.0, 0), 1.9]]
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.3
		crown.append([Vector3(cos(a) * 2.7, 7.6 + 0.7 * float(i % 2), sin(a) * 2.7), 1.45 + 0.25 * float(i % 3)])
	for i in 5:   # нижние ветви
		var a := TAU * float(i) / 5.0 + 1.0
		var tip := Vector3(cos(a) * 3.9, 5.6 + 0.5 * float(i % 2), sin(a) * 3.9)
		_whip(vg, [Vector3(cos(a) * 0.9, 4.9, sin(a) * 0.9), tip * Vector3(0.6, 1.0, 0.6), tip], 0.24, 0.1, i)
		crown.append([tip, 1.05])
	for c: Array in crown:
		_cloud(vg, c[0], c[1], rng)
	for i in 12:   # цветы на дугах и под деревом
		var a := rng.randf() * TAU
		_cloud(vg, Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.8, 4.6) + Vector3(0, 0.35, 0), rng.randf_range(0.25, 0.45), rng)
	return vg

## пушистое облако цветов
static func _cloud(vg: VoxGrid, c: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var a := vg.cell(c - Vector3.ONE * r * 1.15)
	var b := vg.cell(c + Vector3.ONE * r * 1.15)
	for iy in range(a.y, b.y + 1):
		for iz in range(a.z, b.z + 1):
			for ix in range(a.x, b.x + 1):
				var p := (vg.pos(ix, iy, iz) - c) / Vector3(r, r * 0.78, r)
				# пучки по 2 кубика: крона не гладкий шар
				var lump := float(posmod(hash(Vector3i(ix >> 1, iy >> 1, iz >> 1)), 100)) * 0.01
				if p.length() < 0.78 + 0.34 * lump:
					var z := rng.randf()
					vg.vset(ix, iy, iz, WHITE if lump > 0.88 or z < 0.05 else (ROSE if p.y < -0.25 or z > 0.9 else PINK), false)

## днём: сухой узел, свернулся и ждёт
static func dry() -> VoxGrid:
	var rng := RandomNumberGenerator.new()
	rng.seed = 43
	var vg := _grid(3.6, 2.6)
	for i in 5:
		var a0 := TAU * float(i) / 5.0
		var pts := []
		for k in 6:
			var t := float(k) / 5.0
			var r: float = [1.1, 1.05, 0.9, 0.65, 0.35, 0.05][k]
			pts.append(Vector3(cos(a0 + t * 2.2) * r, -0.4 + t * 2.4, sin(a0 + t * 2.2) * r))
		_whip(vg, pts, 0.3, 0.12, i)
	for i in 6:
		var a := TAU * (float(i) + rng.randf_range(-0.25, 0.25)) / 6.0
		var o := Vector3(cos(a), 0, sin(a))
		var far := rng.randf_range(1.9, 3.0)
		_whip(vg, [o * 0.6 + Vector3(0, 0.5, 0), o * far * 0.6 + Vector3(0, rng.randf_range(0.2, 0.5), 0), o * far + Vector3(0, -0.4, 0)], 0.24, 0.1, i)
	return vg

static func cols(wood: Color, p1 := Color.WHITE, p2 := Color.WHITE) -> Array:
	return [Color.BLACK, wood, wood.darkened(0.3), wood.lightened(0.18), Color(0.36, 0.5, 0.22), p1, p2, p1.darkened(0.12)]
