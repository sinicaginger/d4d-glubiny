extends "res://scripts/dungeon/07c_prefabs.gd"
# ГЛУБИНЫ · подземелье · ВОКСЕЛЬНЫЙ ВИД (game_config → «Воксельный вид»)
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).
#
# Меняется только картинка: ходить, падать и сталкиваться можно там же, где и без галочки (коллизия — по клеткам).
# Каждая клетка 2×2 м делится на столбики шириной look_voxel. У столбика — промежуток пустоты [пол, потолок]
# (или несколько). У стен граница неровная: столбик открыт, если он ближе к проходу, чем порог из шума.
# Порог меняется по высоте слоями (strata), поэтому стены выглядят как срез горной породы.
# Все шумы и пределы — в config/cave_gen.tres (CaveGenDef, группы «Кубики: …»): стена выступает в проход
# не больше wall_in (меньше радиуса героя 0.36 м), уходит в камень до wall_out. Выкопанное (lk_digs) — сферы.
# Грани строятся из разности промежутков соседних столбиков: одна грань на весь перепад, а не на каждый кубик.

var _lk_n := 8                         # столбиков на клетку
var _lk_vs := 0.25                     # размер кубика, м
var _lk_ins := 0.0                     # на сколько стены коридора выступают внутрь, м
var _lk_soft := false                  # столбики для гладких стен
var _lk_grid := false                  # ровная сетка (grid_cubes): без шума, стены по клеткам
var _lk_w := 0                         # ширина карт шума в столбиках
var _lk_h := 0
var _lk_edge := PackedByteArray()      # 2D: неровность края
var _lk_off := PackedByteArray()       # 2D: наклон слоёв
var _lk_ceil := PackedByteArray()      # 2D: неровность потолка
var _lk_spike := PackedByteArray()     # 2D: сосульки
var _lk_floor := PackedByteArray()     # 2D: рельеф пола
var _lk_strata := PackedFloat32Array() # 1D: слои по высоте (индекс — кубик по высоте + 512)
var _lk_mat: ShaderMaterial
var _lk_mat_own: ShaderMaterial   # деревья и камни: кубики своего размера, без пестроты сетки рельефа
var _lk_mat_tree: ShaderMaterial  # ближние деревья: то же самое, но в кроне перед камерой бывает окно (10b_ro_camera.gd)
var _lk_cg: CaveGenDef
var _lk_cinfo := {}                    # клетка → соседи (на время сборки куска)
var _lk_cdigs: Array[Vector4] = []     # выбоины, задевающие текущий кусок
var _lk_cfloor: Array[float] = []
# сборка одного куска
var _lk_v := PackedVector3Array()
var _lk_nm := PackedVector3Array()
var _lk_c := PackedColorArray()
var _lk_uv := PackedVector2Array()
var _lk_i := PackedInt32Array()

func _cave_gen() -> CaveGenDef:
	if CFG.cave_gen == null:
		CFG.cave_gen = load("res://config/cave_gen.tres") as CaveGenDef
		if CFG.cave_gen == null:
			CFG.cave_gen = CaveGenDef.new()
	return CFG.cave_gen

# карта шума в столбиках: частота шума — в 1/м, а картинка — в столбиках, поэтому × размер кубика
func _lk_noise(src: FastNoiseLite, seed_add: int) -> PackedByteArray:
	var nz := src.duplicate() as FastNoiseLite
	nz.seed = src.seed + seed_add
	nz.frequency = src.frequency * _lk_vs
	var img := nz.get_image(_lk_w, _lk_h)
	if img.get_format() != Image.FORMAT_L8:
		img.convert(Image.FORMAT_L8)
	return img.get_data()

func _lk_prepare() -> void:
	_lk_cg = _cave_gen()
	_lk_grid = CFG.grid_cubes
	_lk_soft = bool(call("_cv_smooth"))   # рисованные стены (07d2_cave_look.gd): столбики крупнее, высоты без ступенек
	_lk_n = maxi(1, int(round(CELL / (CFG.grid_cube if _lk_grid else float(call("_cv").get("detail")) if _lk_soft else CFG.look_voxel))))
	_lk_vs = CELL / float(_lk_n)
	_lk_ins = _corr_inset()
	_lk_w = MAP_W * _lk_n
	_lk_h = MAP_H * _lk_n
	if surface:
		# надмир: шумы стен не нужны, только размер кубика и материал (07f_surface.gd)
		_lk_w = 0
		_lk_h = 0
		_lk_floor = PackedByteArray()
		_lk_make_mat()
		return
	var s := gen_rng.randi() % 100000
	_lk_edge = _lk_noise(_lk_cg.edge_noise, s)
	_lk_off = _lk_noise(_lk_cg.strata_tilt_noise, s + 1)
	_lk_ceil = _lk_noise(_lk_cg.ceiling_relief_noise, s + 2)
	_lk_spike = _lk_noise(_lk_cg.stalactite_noise, s + 3)
	_lk_floor = _lk_noise(_lk_cg.floor_noise, s + 4)
	_lk_strata.resize(1024)
	var sn := _lk_cg.strata_noise.duplicate() as FastNoiseLite
	sn.seed += s + 5
	for k in 1024:
		_lk_strata[k] = clampf(sn.get_noise_1d(float(k - 512) * _lk_vs) * 0.8 + 0.5, 0.0, 1.0)
	_lk_make_mat()

func _lk_make_mat() -> void:
	if _lk_mat == null:
		# лёгкая пестрота «по кубику»: текстура 16×16, один тексель — один кубик
		var img := Image.create(16, 16, false, Image.FORMAT_RGB8)
		var r := RandomNumberGenerator.new()
		r.seed = 7
		for y in 16:
			for x in 16:
				var v := r.randf_range(0.82, 1.0)
				img.set_pixel(x, y, Color(v, v, v))
		# текстура берётся по мировым координатам (без UV в сетке — так сборка быстрее)
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
// обратные стороны тоже рисуются: в щель между кубиками (пиксель на стыке граней) видна тёмная изнанка
// соседнего кубика, а не яркий фиолетовый туман за стеной — те самые «фиолетовые точки»
render_mode cull_disabled;
#include "res://shaders/blight.gdshaderinc"
uniform sampler2D tex : filter_nearest, repeat_enable;
uniform float cell = 4.0;
uniform float edge = 0.0;   // ровная сетка: тёмные грани между кубами
uniform bool mottle = true;   // пестрота по сетке рельефа; у деревьев и камней свой размер кубика — там выключена (иначе полоски)
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = NORMAL;
}
void fragment() {
	vec3 p = wpos * cell / 16.0;
	vec2 uv = abs(wnrm.y) > 0.5 ? p.xz : (abs(wnrm.x) > 0.5 ? p.zy : p.xy);
	// цвета вершин заданы как в инспекторе (sRGB), а ALBEDO — линейный: переводим, иначе цвета биома бледнеют
	vec3 c = COLOR.rgb;
	vec3 lin = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	ALBEDO = mottle ? lin * texture(tex, uv).rgb : lin;
	if (edge > 0.0) {
		vec2 f = fract(uv * 16.0);
		float e = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		ALBEDO *= mix(1.0, 0.6 + 0.4 * smoothstep(0.0, 0.06, e), edge);
	}
	ALBEDO = blighted(mottle ? bedded(ALBEDO, wpos) : ALBEDO, wpos.xz);
	ROUGHNESS = 0.95;
	if (!FRONT_FACING) {
		ALBEDO *= 0.25;
		NORMAL = -NORMAL;
	}
}
"""
		_lk_mat = ShaderMaterial.new()
		_lk_mat.shader = sh
		_lk_mat.set_shader_parameter("tex", ImageTexture.create_from_image(img))
	_lk_mat.set_shader_parameter("cell", 1.0 / _lk_vs)
	_lk_mat.set_shader_parameter("edge", 1.0 if _lk_grid else 0.0)

# Промежутки пустоты столбика (gx, gz): [низ, верх, низ, верх…]. Пусто — сплошной камень.
func _lk_col(gx: int, gz: int) -> PackedFloat32Array:
	var out := _lk_col_base(gx, gz)
	if _lk_cdigs.is_empty():
		return out
	# выбоины от ударов: шар вычитается из камня
	var px := (float(gx) + 0.5) * _lk_vs
	var pz := (float(gz) + 0.5) * _lk_vs
	for di in _lk_cdigs.size():
		var dg: Vector4 = _lk_cdigs[di]
		var dx := px - dg.x
		var dz := pz - dg.z
		var r2 := dg.w * dg.w - dx * dx - dz * dz
		if r2 <= 0.0:
			continue
		var hh := sqrt(r2)
		var a := maxf(floorf((dg.y - hh) / _lk_vs) * _lk_vs, _lk_cfloor[di])
		var b := ceilf((dg.y + hh) / _lk_vs) * _lk_vs
		if b > a + 0.01:
			out = _lk_union(out, a, b)
	return out

# добавить промежуток [a, b] к отсортированному списку
func _lk_union(iv: PackedFloat32Array, a: float, b: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var placed := false
	var i := 0
	while i < iv.size():
		var x0 := iv[i]
		var x1 := iv[i + 1]
		i += 2
		if x1 < a - 0.001:
			out.append(x0)
			out.append(x1)
		elif x0 > b + 0.001:
			if not placed:
				out.append(a)
				out.append(b)
				placed = true
			out.append(x0)
			out.append(x1)
		else:
			a = minf(a, x0)
			b = maxf(b, x1)
	if not placed:
		out.append(a)
		out.append(b)
	return out

func _lk_col_base(gx: int, gz: int) -> PackedFloat32Array:
	var n := _lk_n
	var vs := _lk_vs
	var c := Vector2i(floori(float(gx) / n), floori(float(gz) / n))
	var t := _lk_t(c)
	var lx := (float(gx - c.x * n) + 0.5) * vs
	var lz := (float(gz - c.y * n) + 0.5) * vs
	if _lk_grid:
		# ровная сетка: камень — сплошной, проход — от пола (или дна ямы) до потолка, без кочек и выступов
		if t == ROCK:
			return PackedFloat32Array()
		if _lk_ins > 0.0 and _is_corr(c):
			for d: Vector2i in N4:
				if _lk_t(c + d) == ROCK and _lk_dist(lx, lz, d) < _corr_side_inset(d):
					return PackedFloat32Array()
		return PackedFloat32Array([_bottom(c), ceil_h[_idx(c.x, c.y)]])
	var ref := c
	var sd := 0.0
	var info: Array = _lk_cinfo.get(c, [])
	if info.is_empty():
		# соседи клетки (для прохода — каменные, для камня — открытые) считаем один раз на кусок
		var dirs: Array[Vector2i] = []
		for d: Vector2i in N8:
			if (_lk_t(c + d) == ROCK) == (t != ROCK):
				dirs.append(d)
		# обрывы: открытые соседи выше (их пол) и ниже (их пол) — чтобы срез обрыва тоже был неровным
		var ups: Array = []
		var downs: Array = []
		var cups: Array = []
		if t != ROCK and not flight_at.has(c):
			var fh0 := _fh(c)
			var ch0 := ceil_h[_idx(c.x, c.y)]
			for d2: Vector2i in N8:
				var n2 := c + d2
				if _lk_t(n2) == ROCK or flight_at.has(n2) or not _inb(n2.x, n2.y):
					continue
				var fh2 := _fh(n2)
				if fh2 > fh0 + 0.3:
					ups.append([d2, fh2])
				elif fh2 < fh0 - 0.3 and _bottom(n2) >= fh2 - 0.01:
					downs.append([d2, fh2])
				var ch2 := ceil_h[_idx(n2.x, n2.y)]
				if ch2 < ch0 - 0.3 and ch2 > fh0 + 2.6:
					cups.append([d2, ch2])
		info = [dirs, ups, downs, cups]
		_lk_cinfo[c] = info
	var nd: Array[Vector2i] = info[0]
	if t != ROCK:
		var dmin := 9.0
		for d: Vector2i in nd:
			dmin = minf(dmin, _lk_dist(lx, lz, d))
		sd = -dmin
		# коридор уже сетки: стены выступают внутрь на corridor_inset (как и столкновения)
		if _lk_ins > 0.0 and _is_corr(c):
			sd += _lk_ins
		if not (info[1] as Array).is_empty() or not (info[2] as Array).is_empty() or not (info[3] as Array).is_empty():
			return _lk_open(gx, gz, ref, sd, lx, lz, info)
	else:
		if nd.is_empty():
			return PackedFloat32Array()
		var dmin2 := 9.0
		for d: Vector2i in nd:
			var dd := _lk_dist(lx, lz, d)
			if dd < dmin2:
				dmin2 = dd
				ref = c + d
		if _lk_ins > 0.0 and _is_corr(ref):
			dmin2 += _lk_ins
		if dmin2 >= _lk_cg.wall_out:
			return PackedFloat32Array()
		sd = dmin2
	return _lk_open(gx, gz, ref, sd)

# расстояние от точки (lx, lz) внутри клетки до соседней клетки в направлении d, м
# клетка для кубиков: трещина (разбиваемая стена) рисуется как камень
func _lk_t(c: Vector2i) -> int:
	var t := _tile(c)
	return ROCK if t == CRACK else t

func _lk_dist(lx: float, lz: float, d: Vector2i) -> float:
	var ax := 0.0
	var az := 0.0
	if d.x == 1:
		ax = CELL - lx
	elif d.x == -1:
		ax = lx
	if d.y == 1:
		az = CELL - lz
	elif d.y == -1:
		az = lz
	if d.x != 0 and d.y != 0:
		return sqrt(ax * ax + az * az)
	return ax + az

# Срез обрыва под верхней площадкой: ниже её пола (с запасом 0.5 м) камень уходит внутрь неровно, как у стен.
# Ходить туда нельзя (коллизия — по клеткам), это только вид: обрыв не выглядит ровной плитой.
func _lk_open(gx: int, gz: int, ref: Vector2i, sd: float, lx := 0.0, lz := 0.0, info: Array = []) -> PackedFloat32Array:
	var out := _lk_open_main(gx, gz, ref, sd, lx, lz, info)
	if info.is_empty() or (info[2] as Array).is_empty():
		return out
	var vs := _lk_vs
	var cg := _lk_cg
	var fh := _fh(ref)
	var top := fh - 0.5
	if not out.is_empty():
		top = minf(top, out[0] - 0.5)
	var lowest := top
	for dn: Array in info[2]:
		lowest = minf(lowest, float(dn[1]))
	if lowest >= top:
		return out
	var pi := clampi(gz, 0, _lk_h - 1) * _lk_w + clampi(gx, 0, _lk_w - 1)
	var base_w := float(_lk_edge[pi]) / 255.0
	var off := int((float(_lk_off[pi]) / 255.0 * 2.0 - 1.0) * cg.strata_tilt / vs)
	var sw := cg.strata_weight
	var below := PackedFloat32Array()
	var start := 1e9
	var k0 := floori(lowest / vs + 0.001)
	var k1 := floori(top / vs + 0.001)
	for k in range(k0, k1):
		var y0 := float(k) * vs
		var w := base_w * (1.0 - sw) + _lk_strata[clampi(k + off + 512, 0, 1023)] * sw
		var thr := lerpf(-cg.wall_in, cg.wall_out, w)
		var op := false
		for dn: Array in info[2]:
			if y0 >= float(dn[1]) - 0.001 and _lk_dist(lx, lz, dn[0]) < thr:
				op = true
				break
		if op and start > 1e8:
			start = y0
		elif not op and start < 1e8:
			below.append(start)
			below.append(y0)
			start = 1e9
	if start < 1e8:
		below.append(start)
		below.append(float(k1) * vs)
	if below.is_empty():
		return out
	below.append_array(out)
	return below

func _lk_open_main(gx: int, gz: int, ref: Vector2i, sd: float, lx := 0.0, lz := 0.0, info: Array = []) -> PackedFloat32Array:
	var vs := _lk_vs
	var cg := _lk_cg
	var ri := _idx(clampi(ref.x, 0, MAP_W - 1), clampi(ref.y, 0, MAP_H - 1))
	var fh := floor_h[ri]
	var lo := _bottom(ref)
	var hi := ceil_h[ri]
	var in_max := cg.wall_in
	var out_max := cg.wall_out
	var pi := clampi(gz, 0, _lk_h - 1) * _lk_w + clampi(gx, 0, _lk_w - 1)
	# пол: кочки по шуму (±floor_relief кубиков) и осыпь у стен; в яме — дно без рельефа
	if lo >= fh - 0.01:
		lo = fh + _lk_bump(pi, sd)
	# потолок: неровный, сосульки; над полом остаётся не меньше 2.6 м
	var drop := cg.ceiling_relief * float(_lk_ceil[pi]) / 255.0
	var sp := float(_lk_spike[pi]) / 255.0
	if sp < cg.stalactite_threshold and cg.stalactite_threshold > 0.0:
		drop += (cg.stalactite_threshold - sp) / cg.stalactite_threshold * cg.stalactite_length
	drop = minf(drop, maxf(0.0, hi - fh - 2.6))
	if hi - fh >= 2.6:
		hi = maxf(fh + 2.6, hi - drop if _lk_soft else floorf((hi - drop) / vs + 0.001) * vs)
	var pi_w := float(_lk_edge[pi]) / 255.0
	# обрывы: край верхней площадки осыпается, с соседнего нижнего потолка свисает неровный край
	var ups: Array = []
	if not info.is_empty():
		ups = info[1]
		for dn: Array in info[2]:
			var dd := _lk_dist(lx, lz, dn[0])
			var reach := 0.1 + pi_w * 0.35
			if dd < reach:
				var er := floorf((reach - dd) / reach * (0.4 + pi_w * 0.9) / vs) * vs
				lo = maxf(float(dn[1]), lo - er)
		for cu: Array in info[3]:
			var dc := _lk_dist(lx, lz, cu[0])
			var reach2 := 0.2 + pi_w * 0.5
			if dc < reach2:
				hi = maxf(fh + 2.6, minf(hi, float(cu[1]) + floorf(dc / reach2 * (hi - float(cu[1])) / vs) * vs))
	if sd <= -in_max and ups.is_empty():
		return PackedFloat32Array([lo, hi])
	if sd >= out_max:
		return PackedFloat32Array()
	var base_w := float(_lk_edge[pi]) / 255.0
	var off := int((float(_lk_off[pi]) / 255.0 * 2.0 - 1.0) * cg.strata_tilt / vs)
	var sw := cg.strata_weight
	var out := PackedFloat32Array()
	var k0 := floori(lo / vs + 0.001)
	var k1 := ceili(hi / vs - 0.001)
	var start := 1e9
	for k in range(k0, k1):
		var y0 := maxf(lo, float(k) * vs)
		var y1 := minf(hi, float(k + 1) * vs)
		var w := base_w * (1.0 - sw) + _lk_strata[clampi(k + off + 512, 0, 1023)] * sw
		var above := y0 - fh
		if above >= 0.0 and above < 0.5:
			w *= 0.55 + above * 0.9   # у пола стена чуть выступает — как осыпь
		var thr := lerpf(-in_max, out_max, w)
		var op := sd < thr
		# ниже пола соседа-обрыва срез ведёт себя как стена: выступает в проход до wall_in
		if op:
			for up: Array in ups:
				if y0 < float(up[1]) - 0.01 and -_lk_dist(lx, lz, up[0]) >= thr:
					op = false
					break
		if op and start > 1e8:
			start = y0
		elif not op and start < 1e8:
			out.append(start)
			out.append(y0)
			start = 1e9
		if k == k1 - 1 and start < 1e8:
			out.append(start)
			out.append(y1)
	return out

# A минус B (оба — отсортированные промежутки)
func _lk_diff(a: PackedFloat32Array, b: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var i := 0
	while i < a.size():
		var cur := a[i]
		var a1 := a[i + 1]
		var j := 0
		while j < b.size() and cur < a1 - 0.001:
			var b0 := b[j]
			var b1 := b[j + 1]
			if b1 > cur and b0 < a1:
				if b0 > cur + 0.001:
					out.append(cur)
					out.append(b0)
				cur = maxf(cur, b1)
			j += 2
		if cur < a1 - 0.001:
			out.append(cur)
			out.append(a1)
		i += 2
	return out

const LK_SEAM := 0.006

# высота видимого пола в точке (кочки и осыпь у стен воксельного вида); без вокселей — пол клетки
func _vis_floor(p: Vector3) -> float:
	if surface:
		return _surf_h(p)
	var c := _cell_of(p)
	var fh := _fh(c)
	if not _vox_walls() or _lk_grid or _lk_floor.is_empty() or _lk_cg == null or _bottom(c) < fh - 0.01 or flight_at.has(c):
		return fh
	var gx := floori(p.x / _lk_vs)
	var gz := floori(p.z / _lk_vs)
	var pi := clampi(gz, 0, _lk_h - 1) * _lk_w + clampi(gx, 0, _lk_w - 1)
	var lx := p.x - float(c.x) * CELL
	var lz := p.z - float(c.y) * CELL
	var dmin := 9.0
	for d: Vector2i in N8:
		if _lk_t(c + d) == ROCK:
			dmin = minf(dmin, _lk_dist(lx, lz, d))
	var sd := -dmin + (_lk_ins if _lk_ins > 0.0 and _is_corr(c) else 0.0)
	return fh + _lk_bump(pi, sd)

# кочка и осыпь у стены, м над полом клетки. sd — сколько до стены (меньше нуля — в проходе)
func _lk_bump(pi: int, sd: float) -> float:
	var k := float(_lk_floor[pi]) / 255.0 * 2.0 - 1.0
	var scree := _lk_cg.floor_scree * clampf((sd + 0.9) / 0.9, 0.0, 1.0)
	if _lk_soft:
		return k * float(call("_cv").get("floor_bumps")) + scree * 0.7
	var bump := clampi(int(round(k * float(_lk_cg.floor_relief) * 1.4)), -_lk_cg.floor_relief, _lk_cg.floor_relief)
	return float(bump) * _lk_vs + floorf(scree / _lk_vs) * _lk_vs

# Боковая грань растёт только вниз (под землю/в пол), верх и пол — только вбок. Раньше боковые грани
# росли во все стороны и торчали на 6 мм над верхом кубика и за его угол — на каждом ребре было «двойное ребро».
func _lk_grow(v: Vector3, m: Vector3, n: Vector3) -> Vector3:
	var e := Vector3(signf(v.x - m.x), signf(v.y - m.y), signf(v.z - m.z)) * LK_SEAM
	if absf(n.y) < 0.5:
		e = Vector3(0.0, minf(e.y, 0.0), 0.0)
	return v + e - n * e.dot(n)

func _lk_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var tmp := b
		b = d
		d = tmp
		var tc := cb
		cb = cd
		cd = tc
	# каждая грань чуть (LK_SEAM) шире своей клетки: иначе в стыках разных по размеру граней (Т-образных)
	# при малом разрешении (scaling 3D) проскакивают пиксели фона — «мерцающие точки», туман за стеной
	var m := (a + b + c + d) * 0.25
	a = _lk_grow(a, m, n)
	b = _lk_grow(b, m, n)
	c = _lk_grow(c, m, n)
	d = _lk_grow(d, m, n)
	var base := _lk_v.size()
	_lk_v.append(a)
	_lk_v.append(b)
	_lk_v.append(c)
	_lk_v.append(d)
	_lk_nm.append(n)
	_lk_nm.append(n)
	_lk_nm.append(n)
	_lk_nm.append(n)
	_lk_c.append(ca)
	_lk_c.append(cb)
	_lk_c.append(cc)
	_lk_c.append(cd)
	_lk_i.append(base)
	_lk_i.append(base + 1)
	_lk_i.append(base + 2)
	_lk_i.append(base)
	_lk_i.append(base + 2)
	_lk_i.append(base + 3)

func _make_chunk_vox(key: Vector2i) -> void:
	if chunk_nodes.has(key):
		var old: Node = chunk_nodes[key]
		if is_instance_valid(old):
			old.queue_free()
		chunk_nodes.erase(key)
	var n := _lk_n
	var vs := _lk_vs
	var x0 := key.x * n
	var z0 := key.y * n
	var w := mini(8, MAP_W - key.x) * n
	var d := mini(8, MAP_H - key.y) * n
	# выбоины, задевающие кусок
	_lk_cdigs.clear()
	_lk_cfloor.clear()
	var bb := Rect2(float(x0) * vs, float(z0) * vs, float(w) * vs, float(d) * vs).grow(vs)
	for di in lk_digs.size():
		var dg: Vector4 = lk_digs[di]
		if bb.grow(dg.w).has_point(Vector2(dg.x, dg.z)):
			_lk_cdigs.append(dg)
			_lk_cfloor.append(lk_dig_floor[di])
	# быстрый выход: в куске только камень
	var anyc := not _lk_cdigs.is_empty()
	for cy in range(key.y, mini(key.y + 8, MAP_H)):
		for cx in range(key.x, mini(key.x + 8, MAP_W)):
			if grid[_idx(cx, cy)] != ROCK or _touches_open(Vector2i(cx, cy)):
				anyc = true
	if not anyc:
		return
	# столбики куска с полосой в один столбик вокруг
	_lk_cinfo.clear()
	var W := w + 2
	var cols: Array = []
	cols.resize(W * (d + 2))
	for z in range(-1, d + 1):
		for x in range(-1, w + 1):
			cols[(z + 1) * W + (x + 1)] = _lk_col(x0 + x, z0 + z)
	_lk_v = PackedVector3Array()
	_lk_nm = PackedVector3Array()
	_lk_c = PackedColorArray()
	_lk_uv = PackedVector2Array()
	_lk_i = PackedInt32Array()
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var cell_th := {}
	for z in range(d):
		# пол и потолок: соседние столбики с тем же промежутком и той же клеткой — одной гранью
		var run_from := -1
		var run_key := PackedFloat32Array()
		for x in range(w + 1):
			var a: Variant = cols[(z + 1) * W + (x + 1)] if x < w else null
			var same: bool = a != null and run_from >= 0 and a == run_key and floori(float(x0 + x) / n) == floori(float(x0 + run_from) / n)
			if same:
				continue
			if run_from >= 0 and run_key.size() > 0:
				_lk_caps(x0 + run_from, x0 + x, z0 + z, run_key, cell_th)
			run_from = x if a != null else -1
			run_key = a if a != null else PackedFloat32Array()
		# стенки
		for x in range(w):
			var a2: Variant = cols[(z + 1) * W + (x + 1)]
			if a2 == null or (a2 as PackedFloat32Array).is_empty():
				continue
			var av: PackedFloat32Array = a2
			var gx := x0 + x
			var gz := z0 + z
			var c := Vector2i(floori(float(gx) / n), floori(float(gz) / n))
			var th := _lk_theme(c, cell_th)
			for dv: Vector2i in dirs:
				var b: Variant = cols[(z + 1 + dv.y) * W + (x + 1 + dv.x)]
				if b == null:
					continue
				var diff := _lk_diff(av, b)
				if diff.is_empty():
					continue
				var nrm := Vector3(-dv.x, 0, -dv.y)
				var px0 := float(gx) * vs
				var pz0 := float(gz) * vs
				var ax: float
				var az: float
				var bx: float
				var bz: float
				if dv.x == 1:
					ax = px0 + vs; az = pz0; bx = ax; bz = pz0 + vs
				elif dv.x == -1:
					ax = px0; az = pz0; bx = px0; bz = pz0 + vs
				elif dv.y == 1:
					ax = px0; az = pz0 + vs; bx = px0 + vs; bz = az
				else:
					ax = px0; az = pz0; bx = px0 + vs; bz = pz0
				var wc: Color = th["c"]
				var fh: float = th["fh"]
				# соседи вдоль стенки (до a и после b): если стенка продолжается, грань чуть заходит к соседу —
				# так в Т-стыках (у соседа другая высота) не проскакивают пиксели фона; на выпуклом углу не растёт
				var tng := Vector2i(0, 1) if dv.x != 0 else Vector2i(1, 0)
				var na: Variant = cols[(z + 1 - tng.y) * W + (x + 1 - tng.x)]
				var nb: Variant = cols[(z + 1 + tng.y) * W + (x + 1 + tng.x)]
				var tv := Vector3(bx - ax, 0.0, bz - az).normalized() * LK_SEAM
				var j := 0
				while j < diff.size():
					var y0 := diff[j]
					var y1 := diff[j + 1]
					j += 2
					var span := PackedFloat32Array([y0, y1])
					var ga := Vector3.ZERO if na == null or not _lk_diff(span, na).is_empty() else -tv
					var gb := Vector3.ZERO if nb == null or not _lk_diff(span, nb).is_empty() else tv
					# снизу темнее (как затенение в углах), ниже пола ямы — почти чёрное
					var cb := _lk_shade(wc, y0, fh)
					var ct := _lk_shade(wc, y1, fh)
					_lk_quad(Vector3(ax, y0, az) + ga, Vector3(bx, y0, bz) + gb, Vector3(bx, y1, bz) + gb, Vector3(ax, y1, az) + ga, nrm, cb, cb, ct, ct)
	if _lk_v.is_empty():
		return
	var mesh := ArrayMesh.new()
	if not _lk_v.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _lk_v
		arr[Mesh.ARRAY_NORMAL] = _lk_nm
		arr[Mesh.ARRAY_COLOR] = _lk_c
		arr[Mesh.ARRAY_INDEX] = _lk_i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(0, _lk_mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	world_root.add_child(mi)
	chunk_nodes[key] = mi

func _lk_shade(wc: Color, y: float, fh: float) -> Color:
	var k := 1.0
	if y < fh - 0.01:
		k = 1.0 - clampf((fh - y) / 7.0, 0.0, 1.0) * 0.85
	return Color(wc.r * k, wc.g * k, wc.b * k)

# цвета клетки (стена/пол/потолок) по биому её яруса; для камня — по ближайшему проходу
func _lk_theme(c: Vector2i, cache: Dictionary) -> Dictionary:
	if cache.has(c):
		return cache[c]
	var ref := c
	if _lk_t(c) == ROCK:
		for d: Vector2i in N8:
			if _open(c + d):
				ref = c + d
				break
	var th := _theme_at(ref)
	var cave := _inb(ref.x, ref.y) and _is_cave(ref.x, ref.y)
	var wc: Color = th["cave"] if cave else th["wall"]
	var fc := _shade(th["floor"] as Color, ref.x, ref.y, 0, 0.25 if cave else 0.12)
	var out := {"c": _shade(wc, ref.x, ref.y, 3, 0.2), "f": fc, "ce": wc.darkened(0.35), "fh": _fh(ref),
		"hole": hole_map.size() > 0 and _inb(ref.x, ref.y) and hole_map[_idx(ref.x, ref.y)] == 1}
	if _tile(c) == CRACK:
		out["c"] = (out["c"] as Color).lightened(0.2)   # разбиваемая стена заметно светлее
	cache[c] = out
	return out

# пол и потолок полосы столбиков [gx_from, gx_to) в ряду gz с одинаковыми промежутками
func _lk_caps(gx_from: int, gx_to: int, gz: int, iv: PackedFloat32Array, cache: Dictionary) -> void:
	var n := _lk_n
	var vs := _lk_vs
	var c := Vector2i(floori(float(gx_from) / n), floori(float(gz) / n))
	var th := _lk_theme(c, cache)
	var xa := float(gx_from) * vs
	var xb := float(gx_to) * vs
	var za := float(gz) * vs
	var zb := za + vs
	var j := 0
	while j < iv.size():
		var lo := iv[j]
		var hi := iv[j + 1]
		j += 2
		var fc: Color = th["f"]
		if bool(th["hole"]) and lo < float(th["fh"]) - 0.5:
			fc = Color(0.02, 0.015, 0.02)
		elif _lk_t(c) == ROCK:
			fc = th["c"]   # уступ из породы у стены
		_lk_quad(Vector3(xa, lo, za), Vector3(xb, lo, za), Vector3(xb, lo, zb), Vector3(xa, lo, zb), Vector3.UP, fc, fc, fc, fc)
		var cc: Color = th["ce"]
		if surface:
			continue   # наверху потолка нет — небо
		_lk_quad(Vector3(xa, hi, za), Vector3(xa, hi, zb), Vector3(xb, hi, zb), Vector3(xb, hi, za), Vector3.DOWN, cc, cc, cc, cc)
