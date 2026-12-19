extends "res://scripts/dungeon/07c_prefabs.gd"
# ГЛУБИНЫ · подземелье · ВОКСЕЛЬНЫЙ ВИД (game_config → «Воксельный вид»)
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).
#
# Меняется только картинка: ходить, падать и сталкиваться можно там же, где и без галочки (коллизия — по клеткам).
# Каждая клетка 2×2 м делится на столбики шириной look_voxel. У столбика — промежуток пустоты [пол, потолок]
# (или несколько). У стен граница неровная: столбик открыт, если он ближе к проходу, чем порог из шума.
# Порог меняется по высоте слоями (strata), поэтому стены выглядят как срез горной породы.
# Внутрь прохода стена выступает не больше чем на 0.3 м × look_roughness (меньше радиуса героя 0.36 м),
# наружу уходит до 0.7 м × look_roughness. В залах (не пещерах) неровность × look_halls.
# Грани строятся из разности промежутков соседних столбиков: одна грань на весь перепад, а не на каждый кубик.

var _lk_n := 8                         # столбиков на клетку
var _lk_vs := 0.25                     # размер кубика, м
var _lk_w := 0                         # ширина карт шума в столбиках
var _lk_h := 0
var _lk_edge := PackedByteArray()      # 2D: неровность края
var _lk_off := PackedByteArray()       # 2D: наклон слоёв
var _lk_ceil := PackedByteArray()      # 2D: неровность потолка
var _lk_spike := PackedByteArray()     # 2D: сосульки
var _lk_strata := PackedFloat32Array() # 1D: слои по высоте
var _lk_mat: StandardMaterial3D
# сборка одного куска
var _lk_v := PackedVector3Array()
var _lk_nm := PackedVector3Array()
var _lk_c := PackedColorArray()
var _lk_uv := PackedVector2Array()
var _lk_i := PackedInt32Array()

func _lk_noise(seed_: int, freq: float, ntype := FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> PackedByteArray:
	var nz := FastNoiseLite.new()
	nz.seed = seed_
	nz.noise_type = ntype
	nz.frequency = freq
	var img := nz.get_image(_lk_w, _lk_h)
	if img.get_format() != Image.FORMAT_L8:
		img.convert(Image.FORMAT_L8)
	return img.get_data()

func _lk_prepare() -> void:
	_lk_n = maxi(1, int(round(CELL / CFG.look_voxel)))
	_lk_vs = CELL / float(_lk_n)
	_lk_w = MAP_W * _lk_n
	_lk_h = MAP_H * _lk_n
	var s := gen_rng.randi()
	# частоты — в столбиках: пятна по краю ~1.5 м, слои наклонены на масштабе ~5 м
	_lk_edge = _lk_noise(s, _lk_vs / 1.5)
	_lk_off = _lk_noise(s + 1, _lk_vs / 5.0)
	_lk_ceil = _lk_noise(s + 2, _lk_vs / 2.0)
	_lk_spike = _lk_noise(s + 3, _lk_vs / 0.9, FastNoiseLite.TYPE_CELLULAR)
	_lk_strata.resize(256)
	var nz := FastNoiseLite.new()
	nz.seed = s + 4
	nz.frequency = 0.35
	for k in 256:
		_lk_strata[k] = clampf(nz.get_noise_1d(float(k)) * 0.8 + 0.5, 0.0, 1.0)
	if _lk_mat == null:
		# лёгкая пестрота «по кубику»: текстура 16×16, один тексель — один кубик
		var img := Image.create(16, 16, false, Image.FORMAT_RGB8)
		var r := RandomNumberGenerator.new()
		r.seed = 7
		for y in 16:
			for x in 16:
				var v := r.randf_range(0.82, 1.0)
				img.set_pixel(x, y, Color(v, v, v))
		_lk_mat = StandardMaterial3D.new()
		_lk_mat.albedo_texture = ImageTexture.create_from_image(img)
		_lk_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_lk_mat.texture_repeat = true
		_lk_mat.vertex_color_use_as_albedo = true
		_lk_mat.roughness = 0.95

# Промежутки пустоты столбика (gx, gz): [низ, верх, низ, верх…]. Пусто — сплошной камень.
# null — столбик в разбитой стене (её рисуют воксели 07b): соседи к нему граней не ставят.
func _lk_col(gx: int, gz: int) -> Variant:
	var n := _lk_n
	var vs := _lk_vs
	var c := Vector2i(floori(float(gx) / n), floori(float(gz) / n))
	var t := _tile(c)
	var lx := (float(gx - c.x * n) + 0.5) * vs
	var lz := (float(gz - c.y * n) + 0.5) * vs
	var ref := c
	var sd := 0.0
	if t != ROCK:
		var dmin := 9.0
		for d: Vector2i in N8:
			if _tile(c + d) == ROCK and not vox_cells.has(c + d):
				dmin = minf(dmin, _lk_dist(lx, lz, d))
		sd = -dmin
		if dmin > 1.0:
			return _lk_open(gx, gz, c, -9.0)
	else:
		if vox_cells.has(c):
			return null
		var dmin2 := 9.0
		for d: Vector2i in N8:
			if _open(c + d):
				var dd := _lk_dist(lx, lz, d)
				if dd < dmin2:
					dmin2 = dd
					ref = c + d
		if dmin2 > 0.75:
			return PackedFloat32Array()
		sd = dmin2
	return _lk_open(gx, gz, ref, sd)

# расстояние от точки (lx, lz) внутри клетки до соседней клетки в направлении d, м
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

func _lk_open(gx: int, gz: int, ref: Vector2i, sd: float) -> PackedFloat32Array:
	var vs := _lk_vs
	var ri := _idx(clampi(ref.x, 0, MAP_W - 1), clampi(ref.y, 0, MAP_H - 1))
	var fh := floor_h[ri]
	var lo := _bottom(ref)
	var hi := ceil_h[ri]
	var cave := cave_map[ri] == 1
	var rough := CFG.look_roughness * (1.0 if cave else CFG.look_halls)
	var in_max := 0.3 * rough
	var out_max := 0.7 * rough
	var pi := clampi(gz, 0, _lk_h - 1) * _lk_w + clampi(gx, 0, _lk_w - 1)
	# потолок: неровный, в пещерах — сосульки; над полом остаётся не меньше 2.6 м
	var drop := rough * float(_lk_ceil[pi]) / 255.0 * 0.9
	if cave and CFG.look_stalactites > 0.0:
		var sp := float(_lk_spike[pi]) / 255.0
		if sp < 0.22:
			drop += (0.22 - sp) / 0.22 * CFG.look_stalactites
	drop = minf(drop, maxf(0.0, hi - fh - 2.6))
	hi = maxf(fh + 2.6, floorf((hi - drop) / vs + 0.001) * vs) if hi - fh >= 2.6 else hi
	if sd <= -in_max:
		return PackedFloat32Array([lo, hi])
	if sd >= out_max:
		return PackedFloat32Array()
	var base_w := float(_lk_edge[pi]) / 255.0
	var off := int(float(_lk_off[pi]) / 255.0 * 40.0)
	var out := PackedFloat32Array()
	var k0 := floori(lo / vs + 0.001)
	var k1 := ceili(hi / vs - 0.001)
	var start := 1e9
	for k in range(k0, k1):
		var y0 := maxf(lo, float(k) * vs)
		var y1 := minf(hi, float(k + 1) * vs)
		var w := base_w * 0.55 + _lk_strata[(k + off) & 255] * 0.45
		var above := y0 - fh
		if above >= 0.0 and above < 0.5:
			w *= 0.55 + above * 0.9   # у пола стена чуть выступает — как осыпь
		var op := sd < lerpf(-in_max, out_max, w)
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

func _lk_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var tmp := b
		b = d
		d = tmp
		var tc := cb
		cb = cd
		cd = tc
	var base := _lk_v.size()
	var inv := 1.0 / (_lk_vs * 16.0)
	for p: Vector3 in [a, b, c, d]:
		_lk_v.append(p)
		_lk_nm.append(n)
		if absf(n.y) > 0.5:
			_lk_uv.append(Vector2(p.x, p.z) * inv)
		elif absf(n.x) > 0.5:
			_lk_uv.append(Vector2(p.z, -p.y) * inv)
		else:
			_lk_uv.append(Vector2(p.x, -p.y) * inv)
	_lk_c.append(ca)
	_lk_c.append(cb)
	_lk_c.append(cc)
	_lk_c.append(cd)
	_lk_i.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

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
	# быстрый выход: в куске только камень
	var anyc := false
	for cy in range(key.y, mini(key.y + 8, MAP_H)):
		for cx in range(key.x, mini(key.x + 8, MAP_W)):
			if grid[_idx(cx, cy)] != ROCK or vox_cells.has(Vector2i(cx, cy)) or _touches_open(Vector2i(cx, cy)):
				anyc = true
	if not anyc:
		return
	# столбики куска с полосой в один столбик вокруг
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
				var j := 0
				while j < diff.size():
					var y0 := diff[j]
					var y1 := diff[j + 1]
					j += 2
					# снизу темнее (как затенение в углах), ниже пола ямы — почти чёрное
					var cb := _lk_shade(wc, y0, fh)
					var ct := _lk_shade(wc, y1, fh)
					_lk_quad(Vector3(ax, y0, az), Vector3(bx, y0, bz), Vector3(bx, y1, bz), Vector3(ax, y1, az), nrm, cb, cb, ct, ct)
	# разбитые стены (07b) — своими вокселями
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_wall = st
	_st_floor = null
	_st_ceil = null
	_n_wall = 0
	for cy in range(key.y, mini(key.y + 8, MAP_H)):
		for cx in range(key.x, mini(key.x + 8, MAP_W)):
			var vc := Vector2i(cx, cy)
			if vox_cells.has(vc):
				var vt := _lk_theme(vc, cell_th)
				_emit_voxels(st, vc, vt["c"], vt["c"])
				_n_wall += 1
	_st_wall = null
	if _lk_v.is_empty() and _n_wall == 0:
		return
	var mesh := ArrayMesh.new()
	if not _lk_v.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _lk_v
		arr[Mesh.ARRAY_NORMAL] = _lk_nm
		arr[Mesh.ARRAY_COLOR] = _lk_c
		arr[Mesh.ARRAY_TEX_UV] = _lk_uv
		arr[Mesh.ARRAY_INDEX] = _lk_i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(0, _lk_mat)
	if _n_wall > 0:
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, geo_mat)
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
	if _tile(c) == ROCK:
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
		elif _tile(c) == ROCK:
			fc = th["c"]   # уступ из породы у стены
		_lk_quad(Vector3(xa, lo, za), Vector3(xb, lo, za), Vector3(xb, lo, zb), Vector3(xa, lo, zb), Vector3.UP, fc, fc, fc, fc)
		var cc: Color = th["ce"]
		_lk_quad(Vector3(xa, hi, za), Vector3(xa, hi, zb), Vector3(xb, hi, zb), Vector3(xb, hi, za), Vector3.DOWN, cc, cc, cc, cc)
