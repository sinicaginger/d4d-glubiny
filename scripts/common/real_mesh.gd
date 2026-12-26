@tool
class_name RealMesh
extends RefCounted
## Реалистичный вид: меши деревьев по той же форме, что и из кубиков (TreeGen.real_limbs, real_pads, real_strands).
## Ствол и ветви — гладкие трубки с корой, листва — веточки-картинки по поверхности шапок.
## Настройки — config/real_look.tres (RealLookDef). Пользуются игра (07h_real_look.gd) и превью scenes/tree_preview.tscn.

enum { LEAVES = 1, SMALL, NEEDLES, BLOSSOM, STRAND }

var d: RealLookDef
var pics := PicTex.new()
var _mats := {}        # ключ материала → [ShaderMaterial, картинка, рельеф]
var _shaders := {}

func _init(def: RealLookDef) -> void:
	d = def

# ───── МАТЕРИАЛЫ ─────

func _shader(path: String) -> Shader:
	if not d.pixel_textures:
		return load(path) as Shader
	if not _shaders.has(path):
		var sh := Shader.new()
		sh.code = (load(path) as Shader).code.replace("filter_linear_mipmap_anisotropic", "filter_nearest_mipmap")
		_shaders[path] = sh
	return _shaders[path]

func _leaf_mat(tex: Texture2D) -> ShaderMaterial:
	var key := "leaf|" + _key(tex)
	if not _mats.has(key):
		_mats[key] = [ShaderMaterial.new(), tex, null]
		_params(key)
	return _mats[key][0]

func _bark_mat(tex: Texture2D, nrm: Texture2D) -> ShaderMaterial:
	var key := "bark|%s|%s" % [_key(tex), _key(nrm)]
	if not _mats.has(key):
		_mats[key] = [ShaderMaterial.new(), tex, nrm]
		_params(key)
	return _mats[key][0]

## растения без картинок (RealPlant)
func plant_mat() -> ShaderMaterial:
	if not _mats.has("plant"):
		_mats["plant"] = [ShaderMaterial.new(), null, null]
		_params("plant")
	return _mats["plant"][0]

## дома и постройки (RealBuild): wood, stone, plaster, tiles, rock — с картинкой, остальное — просто цвет
func build_mat(kind: String) -> ShaderMaterial:
	var key := "build|" + kind
	if not _mats.has(key):
		_mats[key] = [ShaderMaterial.new(), null, null]
		_params(key)
	return _mats[key][0]

## камень из общих настроек
func stone_mat() -> ShaderMaterial:
	return _stone_mat(d.rock_tex, d.rock_normal)

func _stone_mat(tex: Texture2D, nrm: Texture2D) -> ShaderMaterial:
	var key := "stone|%s|%s" % [_key(tex), _key(nrm)]
	if not _mats.has(key):
		_mats[key] = [ShaderMaterial.new(), tex, nrm]
		_params(key)
	return _mats[key][0]

static func _key(t: Texture2D) -> String:
	return "-" if t == null else (t.resource_path if t.resource_path != "" else str(t.get_instance_id()))

func _params(key: String) -> void:
	var m: ShaderMaterial = _mats[key][0]
	m.set_shader_parameter("wind", d.wind)
	m.set_shader_parameter("wind_speed", d.wind_speed)
	if key == "plant":
		m.shader = load("res://shaders/real_plant.gdshader")
		return
	if key.begins_with("build"):
		var kind := key.get_slice("|", 1)
		var t: Array = {"wood": [d.planks_tex, d.planks_normal], "stone": [d.masonry_tex, d.masonry_normal], "plaster": [d.plaster_tex, d.plaster_normal],
			"tiles": [d.tiles_tex, d.tiles_normal], "rock": [d.rock_tex, d.rock_normal], "moss": [d.moss_tex, null]}.get(kind, [null, null])
		m.shader = _shader("res://shaders/real_build.gdshader")
		m.set_shader_parameter("tex", pics.mips(t[0], Color(0.5, 0.5, 0.5)))
		m.set_shader_parameter("mean", _mean(t[0]))
		m.set_shader_parameter("nrm", pics.mips(t[1], Color(0.5, 0.5, 1.0)))
		m.set_shader_parameter("size", d.build_size(kind))
		var pre: String = {"wood": "planks", "stone": "masonry", "plaster": "plaster", "tiles": "tiles", "rock": "rock"}.get(kind, "")
		if pre != "":
			_lay(m, pre, true)
		m.set_shader_parameter("own_color", d.build_own_color if t[0] != null else 0.0)
		m.set_shader_parameter("relief", d.build_relief)
		m.set_shader_parameter("shine", {"glass": 1.0, "metal": 0.6}.get(kind, 0.0))
		return
	if key.begins_with("stone"):
		m.shader = _shader("res://shaders/real_stone.gdshader")
		m.set_shader_parameter("tex", pics.mips(_mats[key][1], Color(0.5, 0.5, 0.5)))
		m.set_shader_parameter("mean", _mean(_mats[key][1]))
		m.set_shader_parameter("nrm", pics.mips(_mats[key][2], Color(0.5, 0.5, 1.0)))
		m.set_shader_parameter("moss", pics.mips(d.moss_tex, Color(0.5, 0.5, 0.5)))
		m.set_shader_parameter("moss_mean", _mean(d.moss_tex))
		m.set_shader_parameter("size", d.rock_size)
		_lay(m, "rock", true)
		m.set_shader_parameter("moss_size", d.moss_size)
		m.set_shader_parameter("own_color", d.rock_own_color)
		m.set_shader_parameter("relief", d.rock_relief)
		return
	m.set_shader_parameter("tex", pics.mips(_mats[key][1], Color(0.5, 0.5, 0.5)))
	if key.begins_with("leaf"):
		m.shader = _shader("res://shaders/real_leaf.gdshader")
		m.set_shader_parameter("tint", d.leaf_tint)
		m.set_shader_parameter("own_color", d.leaf_own_color)
		m.set_shader_parameter("cut", d.leaf_cut)
		m.set_shader_parameter("glow", d.leaf_glow)
		m.set_shader_parameter("flutter", d.flutter)
	else:
		m.shader = _shader("res://shaders/real_bark.gdshader")
		m.set_shader_parameter("nrm", pics.mips(_mats[key][2], Color(0.5, 0.5, 1.0)))
		m.set_shader_parameter("size", d.bark_size)
		_lay(m, "bark", false)
		m.set_shader_parameter("own_color", d.bark_own_color)
		m.set_shader_parameter("relief", d.bark_relief)

# поворот, сдвиг и вытянутость картинки: поля pre_turn, pre_shift, pre_stretch
func _lay(m: ShaderMaterial, pre: String, down: bool) -> void:
	var sh: Variant = d.get(pre + "_shift")   # у камней сдвига нет: он и так у каждого свой
	m.set_shader_parameter("lay", PicTex.lay(d.get(pre + "_turn"), sh if sh is Vector2 else Vector2.ZERO, 1.0, down))
	m.set_shader_parameter("stretch", maxf(d.get(pre + "_stretch"), 0.05))

# средний цвет картинки (линейный): на него делим, чтобы в среднем выходил ровно цвет породы
var _means := {}   # отпечаток картинки → её средний цвет
func _mean(t: Texture2D) -> Vector3:
	var im := pics.image(t) if t != null else null
	if im == null:
		return Vector3.ONE * 0.214
	var key := pics.stamp(t)
	if not _means.has(key):
		_means[key] = _mean_of(im)
	return _means[key]

static func _mean_of(im: Image) -> Vector3:
	im = im.duplicate() as Image
	while im.get_width() > 1 and im.get_height() > 1:
		im.shrink_x2()
	var c := im.get_pixel(0, 0).srgb_to_linear()
	return Vector3(maxf(c.r, 0.01), maxf(c.g, 0.01), maxf(c.b, 0.01))

## поля, которые меняют только материал: меши пересобирать не надо
const LOOK := ["leaf_glow", "leaf_cut", "leaf_tint", "leaf_own_color", "wind", "flutter", "wind_speed", "pixel_textures",
	"bark_size", "bark_own_color", "bark_relief",
	"planks_size", "masonry_size", "plaster_size", "tiles_size", "build_own_color", "build_relief",
	"rock_size", "rock_own_color", "rock_relief", "moss_size",
	"bark_stretch", "bark_turn", "bark_shift", "planks_stretch", "planks_turn", "planks_shift", "masonry_stretch", "masonry_turn", "masonry_shift",
	"plaster_stretch", "plaster_turn", "plaster_shift", "tiles_stretch", "tiles_turn", "tiles_shift", "rock_stretch", "rock_turn"]

func refresh() -> void:
	for key: String in _mats:
		_params(key)

# ───── ДЕРЕВО ─────

var _rng := RandomNumberGenerator.new()
var _t: TreeGen
var out_mesh: ArrayMesh      # меш, который сейчас собирается
var _lit := Vector3.ZERO     # середина кроны: от неё идут нормали листвы
# накопленные вершины: [точки, нормали, цвета, UV, UV2, касательные, номера]
var _b: Array
# листва — отдельными массивами: их пополняют тысячи раз
var _lv := PackedVector3Array()
var _ln := PackedVector3Array()
var _lc := PackedColorArray()
var _lu := PackedVector2Array()
var _lw := PackedVector2Array()
var _li := PackedInt32Array()

func _leaf_buf() -> Array:
	var out := [_lv, _ln, _lc, _lu, _lw, PackedFloat32Array(), _li]
	_lv = PackedVector3Array()
	_ln = PackedVector3Array()
	_lc = PackedColorArray()
	_lu = PackedVector2Array()
	_lw = PackedVector2Array()
	_li = PackedInt32Array()
	return out

static func _buf() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array(), PackedFloat32Array(), PackedInt32Array()]

static func leaf_kind(td: TreeDef) -> int:
	if td.real_leaf > 0:
		return td.real_leaf
	if td.crown_style == 1 and td.trunk_to_top:
		return NEEDLES
	if td.leaf.r > td.leaf.g:
		return BLOSSOM
	return SMALL if td.bark_marks > 0.0 else LEAVES

func _leaf_tex(td: TreeDef, kind: int) -> Texture2D:
	if td.real_leaf_tex != null:
		return td.real_leaf_tex
	return [d.leaves_tex, d.leaves_tex, d.small_leaves_tex, d.needles_tex, d.blossom_tex][kind]

## [ближний меш, дальний меш]. tg — уже собранная форма (build), цвета: кора, листва, пятна листвы
func tree(tg: TreeGen, bark: Color, leaf: Color, leaf2: Color, with_far := true) -> Array:
	var td := tg.d
	if td.real_model != null:
		var m := model(td.real_model, tg.H)
		if m != null:
			return [m, null]
	return [_tree(tg, bark, leaf, leaf2, false), _tree(tg, bark, leaf, leaf2, true) if with_far else null]

func _tree(tg: TreeGen, bark: Color, leaf: Color, leaf2: Color, far: bool) -> ArrayMesh:
	_t = tg
	var td := tg.d
	_rng.seed = tg.seed_k
	_b = _buf()
	var kind := leaf_kind(td)
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for p: Array in tg.real_pads:
		lo = lo.min((p[0] as Vector3) - (p[1] as Vector3))
		hi = hi.max((p[0] as Vector3) + (p[1] as Vector3))
	_lit = (lo + hi) * 0.5 if not tg.real_pads.is_empty() else Vector3(0, tg.H, 0)
	_lit.y = lerpf(lo.y, hi.y, 0.3) if not tg.real_pads.is_empty() else tg.H
	var fir := kind == NEEDLES and td.crown_style == 1
	_wood(tg, bark, far, fir)
	if fir:
		_fir(tg, leaf, leaf2, far)
	else:
		for p: Array in tg.real_pads:
			_pad(p[0], p[1], leaf, leaf2, bark, far, kind)
	var out := ArrayMesh.new()
	out_mesh = out
	var bt: Texture2D = td.real_bark_tex if td.real_bark_tex != null else (d.birch_tex if td.bark_marks > 0.0 else d.bark_tex)
	var bn: Texture2D = null if td.real_bark_tex != null else (d.birch_normal if td.bark_marks > 0.0 else d.bark_normal)
	_flush(out, _b, _bark_mat(bt, bn))
	_flush(out, _leaf_buf(), _leaf_mat(_leaf_tex(td, kind)))
	if not tg.real_fronds.is_empty():
		_fronds(tg, leaf, leaf2, far)
	if not tg.real_strands.is_empty():
		_strands(tg, leaf, leaf2, far)
		_flush(out, _leaf_buf(), _leaf_mat(d.strand_tex))
	return out

func _flush(m: ArrayMesh, b: Array, mat: Material) -> void:
	if (b[6] as PackedInt32Array).is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var v: PackedVector3Array = b[0]
	for i in v.size():
		v[i].y -= _t.y0     # форма считается от низа сетки
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = b[1]
	arr[Mesh.ARRAY_COLOR] = b[2]
	arr[Mesh.ARRAY_TEX_UV] = b[3]
	if not (b[4] as PackedVector2Array).is_empty():
		arr[Mesh.ARRAY_TEX_UV2] = b[4]
	if not (b[5] as PackedFloat32Array).is_empty():
		arr[Mesh.ARRAY_TANGENT] = b[5]
	arr[Mesh.ARRAY_INDEX] = b[6]
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(m.get_surface_count() - 1, mat)

# ───── СТВОЛ И ВЕТВИ ─────

# куски, которые продолжают друг друга, — одна труба; остальные начинаются чуть внутри родителя
func _wood(tg: TreeGen, bark: Color, far: bool, fir: bool) -> void:
	var chains: Array = []
	for l: Array in tg.real_limbs:
		if fir and float(l[2]) < tg.r0 * 0.45 and absf((l[1] as Vector3).y - (l[0] as Vector3).y) < (l[1] as Vector3).distance_to(l[0]) * 0.8 and (l[0] as Vector3).y > tg.y0 + tg.r0 * 2.0:
			continue   # ветви ярусов у ели — часть лап
		var a: Vector3 = l[0]
		var b: Vector3 = l[1]
		if a.x == 0.0 and a.z == 0.0 and absf(b.y - (tg.y0 - 0.2)) < 1e-3 and b.y < a.y:
			# корень: сбегает по стволу вниз и стелется по земле
			var m := a.lerp(b, 0.4)
			m.y = lerpf(b.y, a.y, 0.28)
			chains.append([[a, l[2]], [m, float(l[2]) * 0.62], [b, l[3]]])
			continue
		var last: Array = chains.back() if not chains.is_empty() else []
		if not last.is_empty() and (last[-1][0] as Vector3).distance_squared_to(l[0]) < 1e-6 and absf(float(last[-1][1]) - float(l[2])) < 1e-3:
			last.append([l[1], l[3]])
		else:
			chains.append([[l[0], l[2]], [l[1], l[3]]])
	for c: Array in chains:
		_tube(c, bark, far, c == chains[0])

func _tube(c: Array, bark: Color, far: bool, trunk: bool) -> void:
	var r0 := maxf(float(c[0][1]) * d.trunk_width, 0.02)
	if far and not trunk and r0 < _t.r0 * 0.2:
		return
	if not trunk:   # начало прячется в родителе
		var dir := ((c[1][0] as Vector3) - (c[0][0] as Vector3)).normalized()
		c[0] = [(c[0][0] as Vector3) - dir * r0 * 0.6, c[0][1]]
	var sides := maxi(4, int(d.trunk_sides * clampf(sqrt(r0 / 0.5), 0.35, 1.3) * (0.5 if far else 1.0)))
	# точки вдоль: сглаженная ломаная
	var pts := PackedVector3Array()
	var rs := PackedFloat32Array()
	for i in c.size() - 1:
		var a: Vector3 = c[i][0]
		var b: Vector3 = c[i + 1][0]
		var pa: Vector3 = c[i - 1][0] if i > 0 else a * 2.0 - b
		var pb: Vector3 = c[i + 2][0] if i + 2 < c.size() else b * 2.0 - a
		var ln := a.distance_to(b)
		var n := clampi(int(ln / maxf(r0 * 0.7, 0.35)), 1, 14)
		if far:
			n = maxi(1, n / 3)
		for k in n + (1 if i == c.size() - 2 else 0):
			var t := float(k) / float(n)
			pts.append(a.cubic_interpolate(b, pa, pb, t))
			var w := lerpf(float(c[i][1]), float(c[i + 1][1]), t)
			if trunk:   # у земли ствол расширяется плавно, а не конусом
				var all := (float(i) + t) / float(c.size() - 1)
				w = lerpf(_t.r0, float(c[-1][1]), all) + _t.r0 * (_t.d.trunk_flare - 1.0) * exp(-maxf(pts[-1].y - _t.y0, 0.0) / (_t.r0 * 1.2))
			rs.append(maxf(w * d.trunk_width, 0.012))
	if pts.size() < 2:
		return
	# конец сходится в острие: торец не торчит
	var tip := rs[-1]
	var td := (pts[-1] - pts[-2]).normalized()
	pts.append(pts[-1] + td * tip * 0.9)
	rs.append(tip * 0.6)
	pts.append(pts[-1] + td * tip * 0.5)
	rs.append(0.001)
	var v: PackedVector3Array = _b[0]
	var nn: PackedVector3Array = _b[1]
	var cc: PackedColorArray = _b[2]
	var uv: PackedVector2Array = _b[3]
	var tg: PackedFloat32Array = _b[5]
	var ix: PackedInt32Array = _b[6]
	var around := maxf(1.0, roundf(TAU * r0 / d.bark_size)) * d.bark_size   # целое число картинок по кругу — без шва
	var side := (pts[1] - pts[0]).cross(Vector3.FORWARD if absf((pts[1] - pts[0]).normalized().z) < 0.9 else Vector3.RIGHT).normalized()
	var along := 0.0
	var ph := _rng.randf() * TAU
	for i in pts.size():
		var dir := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		side = (side - dir * side.dot(dir)).normalized()
		var up := dir.cross(side)
		if i > 0:
			along += pts[i].distance_to(pts[i - 1])
		var q := v.size()
		var h := pts[i].y - _t.y0
		var shade := lerpf(0.6, 1.0, clampf(h / 1.2, 0.0, 1.0)) if trunk else 0.92   # у земли темнее
		for j in sides + 1:
			var a := TAU * float(j) / float(sides)
			var o := side * cos(a) + up * sin(a)
			# ствол не круглый: рёбра, которые к земле расходятся в корни
			var r := rs[i]
			if d.trunk_bumps > 0.0 and r0 > 0.12:
				var rib := sin(a * 3.0 + ph + h * 0.25) * 0.5 + sin(a * 5.0 + ph * 2.0 - h * 0.4) * 0.3
				r *= 1.0 + d.trunk_bumps * rib * (0.3 + (0.7 * exp(-maxf(h, 0.0) * 0.9) if trunk else 0.0))
			v.append(pts[i] + o * r)
			nn.append(o)
			cc.append(Color(bark, shade))
			uv.append(Vector2(float(j) / float(sides) * around, -along))
			var tn := up * cos(a) - side * sin(a)
			tg.append_array([tn.x, tn.y, tn.z, 1.0])
		if i > 0:
			for j in sides:
				var x := q + j
				var y := x - sides - 1
				ix.append_array([y, x, y + 1, y + 1, x, x + 1])
	_b = [v, nn, cc, uv, _b[4], tg, ix]

# ───── ЛИСТВА ─────

# веточка-картинка: середина, две полуоси, нормаль света, цвет, сколько её треплет ветер
func _card(p: Vector3, x: Vector3, y: Vector3, n: Vector3, col: Color, sway: float) -> void:
	var q := _lv.size()
	_lv.append_array([p - x + y, p + x + y, p + x - y, p - x - y])
	_ln.append_array([n, n, n, n])
	_lc.append_array([col, col, col, col])
	_lu.append_array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var u := Vector2(sway, _rng.randf())
	_lw.append_array([u, u, u, u])
	_li.append_array([q, q + 1, q + 2, q, q + 2, q + 3])

func _rdir() -> Vector3:
	var y := _rng.randf_range(-1, 1)
	var a := _rng.randf() * TAU
	var k := sqrt(1.0 - y * y)
	return Vector3(cos(a) * k, y, sin(a) * k)

func _tone(leaf: Color, leaf2: Color, shade: float) -> Color:
	var c := leaf2 if _rng.randf() < _t.d.leaf_spots else leaf
	return Color(c, shade * (1.0 + (_rng.randf() - 0.5) * d.leaf_color_random * 2.0))

func _pad(c: Vector3, r: Vector3, leaf: Color, leaf2: Color, bark: Color, far: bool, kind: int) -> void:
	var td := _t.d
	var size := d.leaf_size * td.real_leaf_size * (0.8 if kind == SMALL else 1.0)
	size = minf(size, maxf(r.x, 0.4) * 1.3)
	var area := 4.0 * PI * pow((pow(r.x * r.y, 1.6) * 2.0 + pow(r.x * r.z, 1.6)) / 3.0, 1.0 / 1.6)
	var n := area / (size * size) * 3.4 * d.leaf_amount * td.real_leaf_amount * (1.0 - td.leaf_gaps * 0.7)
	if far:
		n *= d.far_leaves
		size *= minf(1.9, 0.85 / sqrt(d.far_leaves))
	for i in maxi(3, int(n)):
		var o := _rdir()
		if o.y < td.leaf_bottom:
			o.y = td.leaf_bottom * _rng.randf()
		var deep := pow(_rng.randf(), 2.0) * 0.6            # большинство — у поверхности шапки
		var p := c + o * r * (0.95 - deep)
		var sz := size * 0.5 * (1.0 + _rng.randf_range(-1, 1) * d.leaf_size_random)
		# картинка лежит примерно вдоль поверхности, но растрёпана
		var face := (o + _rdir() * 0.9).normalized()
		var x := face.cross(_rdir()).normalized()
		var y := face.cross(x)
		var soft := ((p - c) / r * 0.6 + (p - _lit).normalized() * 0.8 + Vector3.UP * 0.25).normalized()
		var nr := (face if face.dot(soft) > 0.0 else -face).lerp(soft, d.leaf_soft).normalized()
		var shade := 1.0 - d.leaf_inner_dark * (deep * 1.3 + clampf(-o.y, 0.0, 1.0) * 0.35)
		_card(p, x * sz, y * sz, nr, _tone(leaf, leaf2, shade), 0.5 + (1.0 - deep) * 0.5)
	if d.twigs and not far and r.x > 0.8:
		for i in 4:
			var o := _rdir()
			o.y = absf(o.y) * 0.7
			var a := c - Vector3.UP * r.y * 0.3
			_tube([[a, 0.05], [a + o * r * 0.45 + _rdir() * r.x * 0.08, 0.035], [a + o * r * 0.85, 0.012]], bark, false, false)

# листья пальмы: жилка и узкие листочки по бокам — без картинок, краской в вершинах (материал растений)
func _fronds(tg: TreeGen, leaf: Color, leaf2: Color, far: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var td := tg.d
	var y0 := Vector3.UP * tg.y0
	var tri := func(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, sa: float, sc: float) -> void:
		for q: Array in [[a, sa], [b, sa], [c, sc]]:
			st.set_color(Color(col, q[1]))
			st.set_normal(n)
			st.set_uv(Vector2(0.12, 0.35))
			st.add_vertex((q[0] as Vector3) - y0)
	for pts: PackedVector3Array in tg.real_fronds:
		var m := pts.size() - 1
		var flat := pts[m] - pts[0]
		var side := Vector3(-flat.z, 0, flat.x).normalized()
		var col := leaf2 if _rng.randf() < td.leaf_spots else leaf
		col = col * (1.0 + (_rng.randf() - 0.5) * d.leaf_color_random)
		var rib := col.lerp(Color(0.75, 0.7, 0.4), 0.35)
		var at := func(t: float) -> Vector3:
			var f := clampf(t, 0.0, 1.0) * float(m)
			var k := mini(int(f), m - 1)
			return pts[k].lerp(pts[k + 1], f - float(k))
		var n := maxi(6, int((14.0 if far else 34.0) * minf(1.5, d.leaf_amount * td.real_leaf_amount)))
		for k in m:   # жилка
			var u0 := 0.05 * (1.0 - float(k) / float(m)) + 0.008
			var u1 := 0.05 * (1.0 - float(k + 1) / float(m)) + 0.008
			var sw := float(k) / float(m)
			tri.call(pts[k] - side * u0, pts[k] + side * u0, pts[k + 1] + side * u1, Vector3.UP, rib, sw, sw)
			tri.call(pts[k] - side * u0, pts[k + 1] + side * u1, pts[k + 1] - side * u1, Vector3.UP, rib, sw, sw)
		for i in n:
			var t := lerpf(0.1, 1.0, float(i) / float(n - 1))
			var p: Vector3 = at.call(t)
			var along := ((at.call(t + 0.05) as Vector3) - (at.call(t - 0.05) as Vector3)).normalized()
			var up := side.cross(along).normalized()
			if up.y < 0.0:
				up = -up
			var ln := td.frond_width * td.real_leaf_size * minf(1.0, 0.45 + t * 2.0) * (1.0 - t * t * 0.7)
			var wd := (0.13 if far else 0.055) * td.real_leaf_size
			for sg: float in [-1.0, 1.0]:
				var tip := p + (side * sg * 0.8 + along * 0.55 - Vector3.UP * (0.45 + _rng.randf() * 0.15)) * ln
				var c := col * (0.88 + _rng.randf() * 0.24)
				tri.call(p - along * wd, p + along * wd, tip, (up + side * sg * 0.35).normalized(), c, t * 0.6, t * 0.6 + 0.6)
	for nt: Array in tg.real_nuts:
		if far:
			break
		var sp := SphereMesh.new()
		sp.radius = nt[1]
		sp.height = float(nt[1]) * 2.2
		sp.radial_segments = 8
		sp.rings = 5
		var arr := sp.get_mesh_arrays()
		for ix: int in arr[Mesh.ARRAY_INDEX]:
			st.set_color(Color(td.coconut_color, 0.0))
			st.set_normal(arr[Mesh.ARRAY_NORMAL][ix])
			st.set_uv(Vector2(0.15, 0.0))
			st.add_vertex((arr[Mesh.ARRAY_VERTEX][ix] as Vector3) + (nt[0] as Vector3) - y0)
	st.commit(out_mesh)
	out_mesh.surface_set_material(out_mesh.get_surface_count() - 1, plant_mat())

# пряди ивы: узкие полосы, согнутые ветром
func _strands(tg: TreeGen, leaf: Color, leaf2: Color, far: bool) -> void:
	var keep := 0.3 if far else minf(1.0, 0.75 * d.leaf_amount)
	for st: Array in tg.real_strands:
		if _rng.randf() > keep or float(st[1]) < 0.4:
			continue
		var p: Vector3 = st[0]
		var ln: float = st[1]
		var a := _rng.randf() * TAU
		var w := Vector3(cos(a), 0, sin(a)) * (0.55 if far else 0.32) * tg.d.real_leaf_size
		var n := ((p - _lit) * Vector3(1, 0.3, 1)).normalized()
		var col := _tone(leaf, leaf2, 1.0)
		var seg := 1 if far else 3
		var out := n * 0.12 * ln
		var q := _lv.size()
		var rnd := _rng.randf()
		for k in seg + 1:
			var t := float(k) / float(seg)
			var o := p + Vector3(out.x * t * (1.0 - t * 0.5), -ln * t, out.z * t * (1.0 - t * 0.5))
			_lv.append_array([o - w, o + w])
			_ln.append_array([n, n])
			_lc.append_array([col, col])
			_lu.append_array([Vector2(0, t), Vector2(1, t)])
			_lw.append_array([Vector2(t * 3.0, rnd), Vector2(t * 3.0, rnd)])
			if k > 0:
				var e := q + k * 2
				_li.append_array([e - 2, e - 1, e, e - 1, e + 1, e])

# ель и сосна: мутовки лап вдоль ствола. Ширина и шаг ярусов — из породы (tier_width, tier_step)
func _fir(tg: TreeGen, leaf: Color, leaf2: Color, far: bool) -> void:
	var td := tg.d
	var bot := tg.y0 + tg.h0
	var top := tg.y0 + tg.H * 0.97
	var step := (0.9 if far else 0.55) / maxf(0.2, d.leaf_amount * td.real_leaf_amount)
	var y := bot
	while y < top:
		var t := (y - bot) / (top - bot)
		var ax := tg.axis_at(y)
		var tier := fposmod((y - bot) / maxf(td.tier_step, 0.3), 1.0)
		var ln := lerpf(tg.H * td.tier_width.x, tg.H * td.tier_width.y, t) * tg.crown * (1.12 - 0.35 * tier)
		var nb := maxi(4, int(lerpf(9.0, 5.0, t)) - (2 if far else 0))
		var a0 := _rng.randf() * TAU
		for i in nb:
			var a := a0 + TAU * float(i) / float(nb) + _rng.randf_range(-0.25, 0.25)
			_bough(ax + Vector3.UP * _rng.randf_range(-0.2, 0.2), a, ln * _rng.randf_range(0.8, 1.12), lerpf(-0.12, 0.75, t * t), leaf, leaf2, far)
		y += step * lerpf(1.0, 0.6, t)
	# макушка
	for i in 3:
		var a := TAU * float(i) / 3.0
		var x := Vector3(cos(a), 0, sin(a)) * 0.35
		_card(tg.axis_at(top) + Vector3.UP * 0.55, x, Vector3.UP * 0.9, (x + Vector3.UP).normalized(), _tone(leaf, leaf2, 1.0), 0.5)

# лапа: изогнутая полоса с картинкой; вблизи — две, крышей
func _bough(p: Vector3, a: float, ln: float, rise: float, leaf: Color, leaf2: Color, far: bool) -> void:
	var td := _t.d
	var fw := Vector3(cos(a), 0, sin(a))
	var sd := Vector3(-fw.z, 0, fw.x)
	var wd := ln * (0.75 if far else 0.5) * td.real_leaf_size
	var col := _tone(leaf, leaf2, 1.0)
	var rnd := _rng.randf()
	var seg := 1 if far else 3
	for roof: float in ([0.0] if far else [-0.45, 0.45]):
		var q := _lv.size()
		var x := (sd * cos(roof) + Vector3.UP * sin(roof)) * wd
		for k in seg + 1:
			var t := float(k) / float(seg)
			var o := p + fw * ln * t + Vector3.UP * ln * (rise * t - td.tier_droop * t * t * 1.1 + 0.08 * t * t * t)
			var n := (fw * 0.55 + Vector3.UP * 0.8 + sd * signf(roof) * 0.25).normalized()
			var c := Color(col, col.a * lerpf(1.0 - d.leaf_inner_dark, 1.0, minf(1.0, t * 1.4)))
			var k0 := x * (0.85 if k == 0 else 1.0)
			_lv.append_array([o - k0, o + k0])
			_ln.append_array([n, n])
			_lc.append_array([c, c])
			_lu.append_array([Vector2(0, 1.0 - t), Vector2(1, 1.0 - t)])
			_lw.append_array([Vector2(t * 1.5, rnd), Vector2(t * 1.5, rnd)])
			if k > 0:
				var e := q + k * 2
				_li.append_array([e - 2, e - 1, e, e - 1, e + 1, e])

## куст: две шапки мелкой листвы
func bush(S: float, leaf: Color, seed_k: int) -> ArrayMesh:
	_t = TreeGen.new()
	_t.d = TreeDef.new()
	_t.y0 = 0.0
	_t.d.real_leaf_size = S * 0.3 / d.leaf_size
	_t.d.leaf_bottom = -0.3
	_rng.seed = seed_k
	_lit = Vector3(0, S * 0.3, 0)
	_b = _buf()
	for e: Array in [[Vector3(0, S * 0.42, 0), 0.5], [Vector3(S * 0.27, S * 0.5, 0), 0.32], [Vector3(-S * 0.2, S * 0.38, S * 0.22), 0.34]]:
		_pad(e[0], Vector3(1, 0.85, 1) * S * float(e[1]), leaf, leaf.lightened(0.12), Color(0.3, 0.22, 0.15), false, SMALL)
	var out := ArrayMesh.new()
	_flush(out, _leaf_buf(), _leaf_mat(d.small_leaves_tex))
	return out

## листва куста с веточками: небольшие пучки (PlantGen.bush_twigs), между ними просвет
func shrub(S: float, tufts: Array, leaf: Color, seed_k: int) -> ArrayMesh:
	_t = TreeGen.new()
	_t.d = TreeDef.new()
	_t.y0 = 0.0
	_t.d.real_leaf_size = S * 0.17 / d.leaf_size
	_t.d.leaf_bottom = -0.8
	_rng.seed = seed_k
	_lit = Vector3(0, S * 0.3, 0)
	_b = _buf()
	for e: Array in tufts:
		_pad(e[0], (e[1] as Vector3) * 1.1, leaf, leaf.lightened(0.14), Color(0.36, 0.26, 0.17), false, SMALL)
	var out := ArrayMesh.new()
	_flush(out, _leaf_buf(), _leaf_mat(d.small_leaves_tex))
	return out

# ───── КАМНИ ─────

## Камень той же породы: RockGen строит его из мелких кубиков, а по ним натягивается гладкая поверхность.
## make: размер кубика → VoxGrid (одна и та же форма при любом размере)
func rock(rd: RockDef, make: Callable, cols: Array) -> ArrayMesh:
	var width := maxf(rd.size.x, rd.size.y)
	if rd.real_model != null:
		var m := model(rd.real_model, width, true)
		if m != null:
			return m
	var vg: VoxGrid = make.call(width / float(d.rock_detail) / maxf(rd.voxel_mul, 0.05))
	return stone(vg, cols, rd.real_tex, rd.style == 1, rd.shade)

## гладкий камень по любой сетке кубиков. Цвета: 1 — камень, 2 — слои и пятна, 3 — мох
func stone(vg: VoxGrid, cols: Array, tex: Texture2D = null, facets := false, shade := 0.12) -> ArrayMesh:
	# только занятая часть сетки с запасом по краям: у VoxGrid вокруг камня много пустого
	var gw := vg.w
	var mn := Vector3i(gw, vg.h, gw)
	var mx := Vector3i(-1, -1, -1)
	for q in vg.fill:
		var c := Vector3i(q % gw, q / (gw * gw), (q / gw) % gw)
		mn = mn.min(c)
		mx = mx.max(c)
	if mx.x < 0:
		return null
	mn -= Vector3i.ONE * 4
	var w := maxi(mx.x - mn.x, mx.z - mn.z) + 5
	var h := mx.y - mn.y + 5
	var sy := w * w
	var f := PackedFloat32Array()
	f.resize(sy * h)
	for q in vg.fill:
		if vg.g[q] != 0:
			f[((q / (gw * gw) - mn.y) * w + (q / gw) % gw - mn.z) * w + q % gw - mn.x] = 1.0
	# размыть: ступеньки кубиков исчезают. Гранёным — один раз, чтобы остались сколы
	for k in (1 if facets else 1 + roundi(d.rock_smooth * 2.0)):
		f = _blur(f, 1)
		f = _blur(f, w)
		f = _blur(f, sy)
	var net := nets(f, w, h)
	var v: PackedVector3Array = net[0]
	var ix: PackedInt32Array = net[1]
	if ix.is_empty():
		return null
	var half := float(gw) * 0.5
	for i in v.size():
		v[i] += Vector3(mn)
	var nn := normals(v, ix)
	var nz := FastNoiseLite.new()
	nz.seed = vg.fill.size()
	nz.frequency = 1.0
	nz.fractal_octaves = 3
	var size := float(w - 8) * vg.s
	var amp := d.rock_rough * minf(0.14, size * 0.035)
	var fq := 6.0 / maxf(size, 0.3)
	var cc := PackedColorArray()
	cc.resize(v.size())
	var top := 0.0
	for i in v.size():
		top = maxf(top, v[i].y * vg.s - vg.below)
	for i in v.size():
		var c := Vector3i(v[i])
		var stone_c: Color = cols[1]
		var moss := 0.0
		var n2 := 0
		var cnt := 0
		for o: Vector3i in [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(0, 1, 1), Vector3i(1, 1, 1)]:
			var t := vg.vget(c.x + o.x, c.y + o.y, c.z + o.z)
			if t == 0:
				continue
			cnt += 1
			if t == 2:
				n2 += 1
			elif t == 3:
				moss += 1.0
		if cnt > 0:
			moss /= float(cnt)
			stone_c = stone_c.lerp(cols[2], float(n2) / float(cnt))
		var p := Vector3((v[i].x + 0.5 - half) * vg.s, (v[i].y + 0.5) * vg.s - vg.below, (v[i].z + 0.5 - half) * vg.s)
		var ns := nz.get_noise_3dv(p * fq)
		v[i] = p + nn[i] * ns * amp * 2.0
		var k := (1.0 + ns * shade * 2.0) * lerpf(1.0 - d.rock_dark, 1.0, smoothstep(-0.1, minf(1.2, maxf(top * 0.6, 0.2)), p.y))
		# мох — в альфе; его цвет — в UV2 и UV (у камня нет развёртки: картинка ложится с трёх сторон)
		cc[i] = Color(clampf(stone_c.r * k, 0, 1), clampf(stone_c.g * k, 0, 1), clampf(stone_c.b * k, 0, 1), moss)
	nn = normals(v, ix)
	var mc: Color = cols[3]
	var u1 := PackedVector2Array()
	var u2 := PackedVector2Array()
	u1.resize(v.size())
	u2.resize(v.size())
	u1.fill(Vector2(mc.r, mc.g))
	u2.fill(Vector2(mc.b, 0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = cc
	arr[Mesh.ARRAY_TEX_UV] = u1
	arr[Mesh.ARRAY_TEX_UV2] = u2
	arr[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.surface_set_material(0, _stone_mat(tex if tex != null else d.rock_tex, null if tex != null else d.rock_normal))
	return out

# среднее с двумя соседями через step номеров (сетка с пустым краем, поэтому перенос строки не мешает)
static func _blur(a: PackedFloat32Array, step: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(a.size())
	for i in range(step, a.size() - step):
		out[i] = a[i] * 0.5 + (a[i - step] + a[i + step]) * 0.25
	return out

## гладкая поверхность по плотности (surface nets): вершина — в каждой клетке, через которую проходит граница 0.5.
## a — плотность в узлах сетки: w по x, h по y, depth по z (0 — тоже w); порядок y, z, x. Возвращает [точки в клетках, треугольники]
static func nets(a: PackedFloat32Array, w: int, h: int, depth := 0) -> Array:
	var dz := depth if depth > 0 else w
	var sy := w * dz
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	var id := PackedInt32Array()
	id.resize(a.size())
	id.fill(-1)
	var off := [0, 1, w, w + 1, sy, sy + 1, sy + w, sy + w + 1]
	for y in h - 1:
		for z in dz - 1:
			var q := y * sy + z * w
			for x in w - 1:
				var s := 0
				for k in 8:
					if a[q + x + off[k]] > 0.5:
						s += 1
				if s == 0 or s == 8:
					continue
				var sum := Vector3.ZERO
				var n := 0
				for e: Array in EDGES:
					var f0 := a[q + x + off[e[0]]]
					var f1 := a[q + x + off[e[1]]]
					if (f0 > 0.5) != (f1 > 0.5):
						sum += (CORNERS[e[0]] as Vector3).lerp(CORNERS[e[1]], (0.5 - f0) / (f1 - f0))
						n += 1
				id[q + x] = v.size()
				v.append(Vector3(x, y, z) + sum / float(n))
	# грань — на каждом ребре сетки, где меняется «камень / воздух»
	for y in range(1, h - 1):
		for z in range(1, dz - 1):
			var q := y * sy + z * w
			for x in range(1, w - 1):
				var i := q + x
				var here := a[i] > 0.5
				if here != (a[i + 1] > 0.5):
					_face(ix, id[i - w - sy], id[i - sy], id[i], id[i - w], not here)
				if here != (a[i + sy] > 0.5):
					_face(ix, id[i - 1 - w], id[i - w], id[i], id[i - 1], not here)
				if here != (a[i + w] > 0.5):
					_face(ix, id[i - 1 - sy], id[i - sy], id[i], id[i - 1], here)
	return [v, ix]

const CORNERS := [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1)]
const EDGES := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]

static func _face(ix: PackedInt32Array, a: int, b: int, c: int, e: int, flip: bool) -> void:
	if a < 0 or b < 0 or c < 0 or e < 0:
		return
	if flip:
		ix.append_array([a, c, b, a, e, c])
	else:
		ix.append_array([a, b, c, a, c, e])

static func normals(v: PackedVector3Array, ix: PackedInt32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(v.size())
	for i in range(0, ix.size(), 3):
		var a := ix[i]
		var b := ix[i + 1]
		var c := ix[i + 2]
		var n := (v[c] - v[a]).cross(v[b] - v[a])
		out[a] += n
		out[b] += n
		out[c] += n
	for i in out.size():
		out[i] = out[i].normalized()
	return out

# ───── СВОЯ МОДЕЛЬ ─────

## все меши сцены — в один, ростом size (0 — как есть; wide — шириной, а не ростом)
static func model(ps: PackedScene, size: float, wide := false) -> ArrayMesh:
	var root := ps.instantiate()
	var list: Array = []
	var box := [AABB(), true]
	_collect(root, Transform3D.IDENTITY, list, box)
	if list.is_empty():
		root.free()
		return null
	var ab: AABB = box[0]
	var k := size / maxf(maxf(ab.size.x, ab.size.z) if wide else ab.end.y, 0.01) if size > 0.0 else 1.0
	var by := {}      # материал → сборщик: поверхности с одним материалом рисуются разом
	for e: Array in list:
		var mi: MeshInstance3D = e[0]
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i)
			if not by.has(mat):
				by[mat] = SurfaceTool.new()
			(by[mat] as SurfaceTool).append_from(mi.mesh, i, (e[1] as Transform3D).scaled(Vector3.ONE * k))
	var out: ArrayMesh = null
	for mat: Variant in by:
		var st: SurfaceTool = by[mat]
		st.set_material(mat)
		out = st.commit(out)
	root.free()
	return out

static func _collect(n: Node, xf: Transform3D, list: Array, box: Array) -> void:
	var x := xf * (n as Node3D).transform if n is Node3D else xf
	var mi := n as MeshInstance3D
	if mi != null and mi.mesh != null:
		list.append([mi, x])
		var ab := x * mi.mesh.get_aabb()
		box[0] = ab if box[1] else (box[0] as AABB).merge(ab)
		box[1] = false
	for ch in n.get_children():
		_collect(ch, x, list, box)
