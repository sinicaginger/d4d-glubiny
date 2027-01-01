class_name LogMesh
extends RefCounted
## Большое бревно из кубиков, лежит вдоль x. Ставит его scripts/dungeon/12z9b_logs.gd, настройки — config/logs.tres.

const VOX := 0.12
const LONG := 4.8      # длина, м
const R := 0.62        # радиус, м
enum { NO, BARK, DARK, LIGHT, CUT, RING, MOSS, MOSS2 }

static func cols(bark: Color, cut: Color, grass: Color) -> Array:
	bark = bark.lerp(Color(0.56, 0.41, 0.27), 0.65)   # лежалая кора светлее живой, и бревно видно в траве
	return [Color.BLACK, bark, bark.darkened(0.26), bark.lightened(0.14), cut, cut.darkened(0.3), grass.darkened(0.12), grass.lightened(0.1)]

## радиус ствола в точке x: комель толще, верхушка тоньше
static func radius(x: float, size: float) -> float:
	return R * size * (1.08 - 0.16 * (x / (LONG * size) + 0.5) + 0.2 * smoothstep(0.32, 0.5, -x / (LONG * size)))

static func build(k: int, size: float, moss: float) -> VoxGrid:
	var no := FastNoiseLite.new()
	no.seed = 401 + k * 13
	no.frequency = 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + k * 31
	var half := LONG * size * 0.5
	var vg := VoxGrid.new()
	vg.setup(half + 0.3, R * size * 2.9, 0.5, VOX)
	# сучья: обломаны, на конце светлый слом
	for i in 3:
		var x: float = half * [-0.35, 0.2, 0.62][i] + rng.randf_range(-0.2, 0.2)
		var a: float = [0.75, -0.9, 0.35][i] * (1.0 if k % 2 == 0 else -1.0)
		var o := Vector3(0.35, cos(a), sin(a)).normalized()
		var from := Vector3(x, R * size * 0.9, 0)
		var far := radius(x, size) + rng.randf_range(0.3, 0.6) * size
		vg.line(from, from + o * far, 0.2 * size, 0.13 * size, BARK, true)
		vg.blob(from + o * (far + 0.04), Vector3.ONE * 0.12 * size, CUT, true)
	var a0 := vg.cell(Vector3(-half, -0.45, 0))
	var a1 := vg.cell(Vector3(half, 0, 0))
	for ix in range(a0.x, a1.x + 1):
		var x := vg.pos(ix, 0, 0).x
		var r := radius(x, size)
		var cy := R * size * 0.9      # чуть врос в землю
		for iy in range(a0.y, vg.h):
			for iz in vg.w:
				var p := vg.pos(ix, iy, iz)
				var q := Vector2(p.y - cy, p.z)
				var ang := q.angle()
				var groove := no.get_noise_3d(x * 0.7, cos(ang) * 4.0, sin(ang) * 4.0)   # борозды коры тянутся вдоль ствола
				var l := q.length()
				if l > r + (0.05 if groove > 0.05 else -0.06):
					continue
				var end := minf(x + half, half - x) - no.get_noise_2d(p.y * 3.0, p.z * 3.0) * 0.12   # спил неровный
				if end < 0.0:
					continue
				var v := BARK
				if end < VOX * 1.5 and l < r - 0.1:
					v = RING if posmod(int(l / VOX), 3) == 2 or l < VOX * 0.7 else CUT
				elif groove < -0.12:
					v = DARK
				elif groove > 0.24:
					v = LIGHT
				if l > r - VOX * 1.6 and q.x > r * 0.35 and no.get_noise_2d(x * 1.5 + 30.0, p.z * 2.0) > 0.55 - moss * 1.0:
					v = MOSS if posmod(ix * 5 + iz * 3 + iy, 7) > 1 else MOSS2
				vg.vset(ix, iy, iz, v)
	return vg

## чурбак, на такие бревно распадается: лежит вдоль x, середина в начале координат
static func chunk(size: float) -> VoxGrid:
	var vg := VoxGrid.new()
	var r := R * size * 0.95
	vg.setup(maxf(r, 0.6 * size) + 0.1, r * 2.0, r, VOX)
	var h := 0.55 * size
	for iy in vg.h:
		for iz in vg.w:
			for ix in vg.w:
				var p := vg.pos(ix, iy, iz)
				var l := Vector2(p.y, p.z).length()
				if absf(p.x) > h or l > r:
					continue
				var v := CUT if posmod(int(l / VOX), 3) != 2 else RING
				vg.vset(ix, iy, iz, v if l < r - VOX * 1.1 else (BARK if posmod(iy * 3 + iz * 5, 4) == 0 else LIGHT))
	return vg

## чурбак катится, поэтому тени по сторонам на нём не нарисованы: у VoxGrid.mesh низ тёмный, и перевёрнутый он был бы чёрным
static func chunk_mesh(size: float, colors: Array, mat: Material) -> ArrayMesh:
	var vg := chunk(size)
	var cc := {}
	for q in vg.fill:
		cc[q] = VoxGrid._shade(colors[vg.g[q]], q % vg.w, q / vg.w, vg.g[q], 0.14)
	var half := float(vg.w) * 0.5 * vg.s
	return VoxGrid.greedy(vg.g, vg.fill, vg.w, vg.h, vg.s, Vector3(-half, -vg.below, -half), cc, false, mat, 0.0, 0.0, 0.0)

# ───── АНИМЕ-ВИД (галочка things в config/anime.tres) ─────

## то же бревно гладким: борозды коры, годовые кольца на спилах, обломанные сучья, мох и грибы сверху
static func smooth(k: int, size: float, moss: float, col: Array) -> ArrayMesh:
	var h := HomeLook.new(HomeDef.new())
	h._r.seed = 77 + k * 31
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + k * 31
	var half := LONG * size * 0.5
	var cy := R * size * 0.9
	for i in 3:
		var x: float = half * [-0.35, 0.2, 0.62][i] + rng.randf_range(-0.2, 0.2)
		var a: float = [0.75, -0.9, 0.35][i] * (1.0 if k % 2 == 0 else -1.0)
		var o := Vector3(0.35, cos(a), sin(a)).normalized()
		var from := Vector3(x, cy, 0)
		var far := radius(x, size) + rng.randf_range(0.3, 0.6) * size
		_trunk(h, from, o, far, func(t: float) -> float: return lerpf(0.26, 0.13, smoothstep(0.45, 1.0, t)) * size, col, 0.0, k + i, false)
	_trunk(h, Vector3(-half, cy, 0), Vector3.RIGHT, half * 2.0, func(t: float) -> float: return radius(lerpf(-half, half, t), size), col, moss, k, true)
	# грибы-полочки на боку и кустики папоротника на мху
	for i in 5:
		var x := lerpf(-half, half, 0.18 + 0.16 * float(i) + rng.randf_range(-0.04, 0.04))
		var s := (1.0 if i % 2 == 0 else -1.0)
		var a := rng.randf_range(0.9, 1.35) * s
		var d := Vector3(0, cos(a), sin(a))
		var r := size * rng.randf_range(0.1, 0.17)
		var poly := PackedVector2Array()
		for j in 9:
			var q := PI * float(j) / 8.0
			poly.append(Vector2(cos(q) * r * 1.2, sin(q) * r - r * 0.3))
		h.plate(Transform3D(Basis(Vector3.RIGHT * s, Vector3(0, 0, s), Vector3.DOWN), Vector3(x, cy, 0) + d * radius(x, size)), poly, -0.03, 0.03, HomeLook.PLASTER, h._vary(Color(0.93, 0.66, 0.4), 0.1), 0.02)
	for i in int(5.0 * clampf(moss * 2.0, 0.0, 1.4)):
		var x := lerpf(-half, half, rng.randf_range(0.12, 0.88))
		for j in 7:
			var a := TAU * float(j) / 7.0
			h._leaf(Transform3D.IDENTITY, Vector3(x, cy + radius(x, size) + 0.05, 0) + Vector3(cos(a), 0.3, sin(a)) * 0.1 * size, Vector3(cos(a), 0.9, sin(a)), 0.2 * size, col[MOSS2])
	return _done(h)

## чурбак вдоль x, середина в начале координат
static func chunk_smooth(size: float, col: Array) -> ArrayMesh:
	var h := HomeLook.new(HomeDef.new())
	var r := R * size * 0.95
	_trunk(h, Vector3(-0.55 * size, 0, 0), Vector3.RIGHT, 1.1 * size, func(_t: float) -> float: return r, col, 0.0, 3, true)
	return _done(h)

static func _done(h: HomeLook) -> ArrayMesh:
	var hub := Node3D.new()
	var out := h.flush(hub).mesh as ArrayMesh
	hub.free()
	return out

static func _trunk(h: HomeLook, o: Vector3, ax: Vector3, ln: float, rad: Callable, col: Array, moss: float, k: int, big: bool) -> void:
	var no := FastNoiseLite.new()
	no.seed = 401 + k * 13
	no.frequency = 0.6
	var side := (40 if ln > 2.0 else 24) if big else 12
	var segs := clampi(int(ln / 0.22), 3, 26) if big else 4
	var x := ax.cross(Vector3.BACK if absf(ax.z) < 0.9 else Vector3.RIGHT).normalized()
	if x.y < 0.0:
		x = -x
	var z := ax.cross(x)
	var at := func(i: int, j: int) -> Vector3:
		var t := float(i) / float(segs)
		var a := TAU * float(j % side) / float(side)
		var d := x * cos(a) + z * sin(a)
		var r: float = rad.call(t)
		var g := no.get_noise_3d(t * ln * 0.45, cos(a) * 5.0, sin(a) * 5.0)
		var wob := no.get_noise_3d(t * ln * 0.9 + 40.0, cos(a) * 0.8, sin(a) * 0.8)
		return o + ax * ln * t + d * r * (1.0 + 0.11 * g + 0.1 * wob)
	var grid := []
	for i in segs + 1:
		var row := PackedVector3Array()
		for j in side + 1:
			row.append(at.call(i, j))
		grid.append(row)
	var nn := []
	for i in segs + 1:
		var row := PackedVector3Array()
		for j in side + 1:
			var du: Vector3 = grid[mini(i + 1, segs)][j] - grid[maxi(i - 1, 0)][j]
			var dv: Vector3 = grid[i][(j + 1) % side] - grid[i][(j - 1 + side) % side]
			var q := du.cross(dv).normalized()
			row.append(q if q.dot((grid[i][j] as Vector3) - o - ax * ln * float(i) / float(segs)) > 0.0 else -q)
		nn.append(row)
	var tone := func(i: int, j: int) -> Color:
		var a := TAU * float(j % side) / float(side)
		var g := no.get_noise_3d(float(i) / float(segs) * ln * 0.45, cos(a) * 5.0, sin(a) * 5.0)
		var c: Color = (col[BARK] as Color).lerp(col[DARK], smoothstep(0.02, -0.25, g)).lerp(col[LIGHT], smoothstep(0.1, 0.35, g) * 0.8)
		if moss > 0.0:
			var p: Vector3 = grid[i][j]
			var up: float = (nn[i][j] as Vector3).y
			var m := no.get_noise_2d(p.x * 1.3 + 30.0, p.z * 2.4) + moss * 1.1 - 0.42 + (up - 0.75) * 0.9
			c = c.lerp((col[MOSS] as Color).lerp(col[MOSS2], 0.5 + g), smoothstep(-0.02, 0.1, m))
		return h._col(c, HomeLook.WOOD)
	for i in segs:
		for j in side:
			var from := h._v.size()
			var u0 := float(j) / float(side) * 2.6
			var u1 := float(j + 1) / float(side) * 2.6
			var v0 := float(i) / float(segs) * ln
			var v1 := float(i + 1) / float(segs) * ln
			h._tri(grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], nn[i][j], nn[i][j + 1], nn[i + 1][j + 1], Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Color.WHITE)
			h._tri(grid[i][j], grid[i + 1][j + 1], grid[i + 1][j], nn[i][j], nn[i + 1][j + 1], nn[i + 1][j], Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), Color.WHITE)
			var cs := {grid[i][j]: tone.call(i, j), grid[i][j + 1]: tone.call(i, j + 1), grid[i + 1][j]: tone.call(i + 1, j), grid[i + 1][j + 1]: tone.call(i + 1, j + 1)}
			for q in range(from, h._v.size()):
				h._c[q] = cs[h._v[q]]
	# спилы: светлое дерево, кольца, тёмная кора по краю
	for e: Array in [[0, -1.0], [segs, 1.0]]:
		var i: int = e[0]
		var f: float = e[1]
		if not big and i == 0:
			continue
		var mid := o + ax * ln * float(i) / float(segs)
		var rings := [[1.0, 0.0, col[DARK]], [0.9, 0.035, col[LIGHT]], [0.86, 0.02, col[CUT]], [0.66, 0.02, col[RING]], [0.61, 0.02, col[CUT]], [0.42, 0.025, col[RING]], [0.37, 0.025, col[CUT]], [0.16, 0.03, col[RING]], [0.1, 0.03, (col[RING] as Color).darkened(0.1)], [0.0, 0.03, col[RING]]]
		if not big:
			rings = [[1.0, 0.0, col[DARK]], [0.85, 0.02, col[CUT]], [0.4, 0.03, col[CUT]], [0.0, 0.03, col[RING]]]
		for r in range(1, rings.size()):
			for j in side:
				var p := []
				for q: Array in [[r - 1, j], [r - 1, j + 1], [r, j + 1], [r, j]]:
					var w: float = rings[q[0]][0]
					p.append(mid + ((grid[i][q[1]] as Vector3) - mid) * w * (1.0 + (0.03 * sin(float(int(q[1]) % side) * 0.9 + float(q[0])) if w < 0.9 and w > 0.0 else 0.0)) + ax * f * float(rings[q[0]][1]) * (1.0 if big else 0.6))
				var uv := p.map(func(q: Vector3) -> Vector2: return Vector2((q - mid).dot(x), (q - mid).dot(z)) * 0.6)
				var c := h._col(rings[r][2], HomeLook.WOOD)
				h._tri(p[0], p[1], p[2], ax * f, ax * f, ax * f, uv[0], uv[1], uv[2], c)
				if r < rings.size() - 1:
					h._tri(p[0], p[2], p[3], ax * f, ax * f, ax * f, uv[0], uv[2], uv[3], c)
