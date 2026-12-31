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
