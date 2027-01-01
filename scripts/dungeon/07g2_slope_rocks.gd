extends "res://scripts/dungeon/07g_smooth_ground.gd"
# ГЛУБИНЫ · НАДМИР · КАМЕНЬ В СКЛОНАХ: крутые склоны сложены из настоящих глыб, вросших в землю. У камня есть форма: уступы, сколы, щели,
# а между глыбами растёт трава, поэтому среза между травой и камнем нет. Раньше камень был картинкой, натянутой на ровный холм.
# Галочка rock_blocks и настройки рядом — config/ground.tres → «Скалы». Стены плато складывает 07f6d_plat_wall.gd, вид камня общий — AnimeRock.
# Глыбы ставятся при входе в мир по карте высот, в сам мир не записываются: появляются и в старых мирах.

const SR_KINDS := 6
const SR_GROUP := 64.0      # м: сколько склона в одной кучке копий
const SR_S := 4.0           # сторона глыбы-заготовки, м
const SR_TAN := 0.97        # наклон, с которого появляются первые камни (44°): дальше и ходить нельзя

const SR_NEAR := 75.0       # м: дальше глыбы проще и без тени

static var _sr_meshes: Array = []   # [сетка, углы, сетка для дали]

var _sr_root: Node3D
var _sr_sig := ""
var _sr_busy := {}          # клетки, где уже что-то стоит

func _sr_on() -> bool:
	return sg_on and sg_def != null and sg_def.rock_blocks and not sg_def.rock_voxels

func _sr_now() -> String:
	return str([_sr_on(), sg_def.rock_blocks_size, sg_def.rock_blocks_amount, sg_def.rock_blocks_out, sg_def.rock_blocks_pic, sg_def.rock_blocks_grass]) if sg_def != null else ""

# настройки поменялись на ходу
func _sr_refresh() -> void:
	if is_instance_valid(_sr_root) and _sr_now() != _sr_sig:
		_slope_rocks()

func _slope_rocks() -> void:
	if is_instance_valid(_sr_root):
		for mi: Node in _sr_root.get_children():
			_far_mmi.erase(mi)
		_sr_root.queue_free()
	_sr_root = Node3D.new()
	_sr_root.name = "SlopeRocks"
	world_root.add_child(_sr_root)
	_sr_sig = _sr_now()
	_far_now = -1.0e9      # новым кучкам тоже нужна дальность
	if not _sr_on() or surf_hm.is_empty():
		return
	var t0 := Time.get_ticks_msec()
	_sr_things()
	var spots := _sr_spots()
	var d := sg_def
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("slope rocks") + int(surf_loc.get("seed", 1))
	var patch := FastNoiseLite.new()
	patch.seed = rng.seed & 0xffff
	patch.frequency = 0.035
	patch.fractal_octaves = 2
	var body := StaticBody3D.new()
	body.name = "Body"
	body.set_meta("climb", true)
	var look := _surf_biomes().map(func(b: SurfaceBiomeDef) -> Array:
		var l := b.cliff_look if b.cliff_look != null else d.rock_look
		return [_sr_stone(b), _sr_cap(b), l.block_wide if l != null else 1.0, l.block_tall if l != null else 1.0])
	var taken := {}      # квадрат 6 м → [середина, вдоль, ширина, глубина]
	var groups := {}
	var n := 0
	# сначала большие глыбы, потом средние и мелочь между ними и по краям
	for turn in 3:
		var w0: float = [3.8, 2.2, 0.9][turn] * d.rock_blocks_size
		var w1: float = [7.0, 4.0, 2.0][turn] * d.rock_blocks_size
		for q in spots.size():
			if q & 4095 == 0:
				Loading.tick()
			var s := spots[q]
			if turn == 0 and q % 3 != 0:
				continue
			var p := Vector2(s.x, s.y)
			var g := Vector2(s.z, s.w)
			var tan := g.length()
			# камень лежит грядами, между ними трава. Чем круче, тем он плотнее, на пологом краю редеет и мельчает
			var thick := clampf((tan - SR_TAN) / 0.35, 0.0, 1.0)
			var sheer := clampf((tan - 1.5) / 0.8, 0.0, 1.0)
			var want := 0.06 + 0.30 * thick + 0.6 * sheer + patch.get_noise_2d(p.x, p.y) * 1.7 * (1.0 - sheer * 0.7) + (d.rock_blocks_amount - 1.0)
			var bi := surf_bmap[clampi(int(p.y / CELL), 0, MAP_H - 1) * MAP_W + clampi(int(p.x / CELL), 0, MAP_W - 1)]
			if float(look[mini(bi, look.size() - 1)][2]) > 1.2:      # пласты: камень выходит полосами на одной высоте
				want += 0.10 + patch.get_noise_2d(_surf_raw(p.x, p.y) * 5.0 + patch.get_noise_2d(p.y, p.x) * 12.0, 77.0) * 1.3
			if want < [0.36, 0.22, 0.14][turn] or d.rock_blocks_amount <= 0.0:
				continue
			var w := rng.randf_range(w0, w1) * (0.75 + 0.25 * thick)
			n += _sr_block(p, g, tan, w, turn, rng, look, taken, groups, body)
	for k: Array in groups:
		var xs: Array = groups[k]
		var all := AABB(xs[0][0].origin, Vector3.ZERO)
		for x: Array in xs:
			all = all.expand((x[0] as Transform3D).origin)
		for far: bool in [false, true]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = _sr_mesh(k[1])[2 if far else 0]
			mm.instance_count = xs.size()
			for j in xs.size():
				mm.set_instance_transform(j, xs[j][0])
				mm.set_instance_color(j, xs[j][1])
				mm.set_instance_custom_data(j, xs[j][2])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			# дальность считается до середины кучки
			var edge := SR_NEAR + all.size.length() * 0.5
			if far:
				mi.visibility_range_begin = edge
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_far_mmi.append(mi)
			else:
				mi.visibility_range_end = edge
			_sr_root.add_child(mi)
	_sr_mat().set_shader_parameter("pic_on", d.rock_blocks_pic)
	_sr_root.add_child(body)
	_sr_busy = {}
	print("Камень в склонах: крутых мест %d, глыб %d, кучек %d, треугольников в глыбе %d и %d, %d мс" % [spots.size(), n, groups.size(), (_sr_mesh(0)[0] as ArrayMesh).surface_get_array_index_len(0) / 3, (_sr_mesh(0)[2] as ArrayMesh).surface_get_array_index_len(0) / 3, Time.get_ticks_msec() - t0])

# крутые места: x, y — точка, z, w — куда и как сильно поднимается земля
func _sr_spots() -> PackedVector4Array:
	var hm := surf_hm
	var hn := surf_hn
	var plat := plat_b
	var mw := MAP_W
	var low := _wdef().water_level - 2.0
	var lim := SR_TAN * SR_TAN
	var per := int(CELL / HM_RES)      # отсчётов на клетку
	var out := PackedVector4Array()
	# сетка в метр, наклон — по двум метрам: мелкая рябь земли не в счёт
	for part: PackedVector4Array in _par(hn / 2 - 4, func(y0: int, y1: int) -> PackedVector4Array:
		var o := PackedVector4Array()
		var walls := not plat.is_empty()
		for y in range(y0 + 2, y1 + 2):
			var row := y * 2 * hn
			for x in range(2, hn / 2 - 2):
				var i := row + x * 2
				var gx := (hm[i + 2] - hm[i - 2]) * 0.5
				var gz := (hm[i + 2 * hn] - hm[i - 2 * hn]) * 0.5
				if gx * gx + gz * gz < lim or hm[i] < low:
					continue
				if walls and plat[mini(y * 2 / per, mw - 1) * mw + mini(x * 2 / per, mw - 1)] == 1:
					continue
				o.append(Vector4(float(x), float(y), gx, gz))
		return o):
		out.append_array(part)
	# вперемешку: иначе глыбы легли бы рядами
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t := out[i]
		out[i] = out[j]
		out[j] = t
	return out

# где глыбе не место: вещи, дороги, входы в пещеры и дома
func _sr_things() -> void:
	_sr_busy = {}
	var soft := ["near_rock", "under_tree", "mat"]
	for c: Vector2i in surf_props:
		if not soft.has(String(surf_props[c])):
			_sr_busy[c] = true
	var at: Array[Vector2i] = []
	for it: Dictionary in interacts:
		if it.has("pos"):
			at.append(_cell_of(it["pos"]))
	for cv: Dictionary in surf_caves:
		at.append(cv["cell"])
		if cv.has("front"):
			at.append(cv["front"])
	for c in at:
		for y in range(-1, 2):
			for x in range(-1, 2):
				_sr_busy[c + Vector2i(x, y)] = true

func _sr_free(p: Vector2) -> bool:
	return not _sr_busy.has(Vector2i((p / CELL).floor()))

# одна глыба: лицо выступает из склона, верх уходит в землю за ней — получается уступ
func _sr_block(p: Vector2, g: Vector2, tan: float, w: float, turn: int, rng: RandomNumberGenerator, look: Array, taken: Dictionary, groups: Dictionary, body: StaticBody3D) -> int:
	var out := -g / tan
	var side := out.orthogonal()
	var bi := mini(surf_bmap[clampi(int(p.y / CELL), 0, MAP_H - 1) * MAP_W + clampi(int(p.x / CELL), 0, MAP_W - 1)], look.size() - 1)
	w *= float(look[bi][2])
	var high := w / float(look[bi][2]) * float(look[bi][3]) * rng.randf_range(0.5, 1.15) * clampf(tan * 0.75, 0.8, 1.7)
	var stick := minf(w * rng.randf_range(0.14, 0.46) * sg_def.rock_blocks_out, (high - 0.25) / tan)
	var rise := high - stick * tan
	var back := rise / tan              # на столько метров вглубь уходит верх, пока не скроется в земле
	var run := stick + back
	var key := Vector2i((p / 6.0).floor())
	var kin := turn < 2      # мелочь лежит только рядом с большими глыбами, а не россыпью
	for y in range(-1, 2):
		for x in range(-1, 2):
			for t: Array in taken.get(key + Vector2i(x, y), []):
				var v: Vector2 = p - (t[0] as Vector2)
				if absf(v.dot(t[1])) < (w + float(t[2])) * 0.33 and absf(v.dot((t[1] as Vector2).orthogonal())) < (run + float(t[3])) * 0.34:
					return 0
				kin = kin or v.length() < (w + float(t[2])) * 0.75
	if not kin:
		return 0
	# под краями глыбы — тот же склон, и никто там не стоит
	var front := p + out * stick
	var y_low := INF
	for k: float in [-0.5, 0.0, 0.5]:
		var f := front + side * w * k
		if not _sr_free(f) or not _sr_free(f - out * run) or bool(call("_on_road", Vector3(f.x + out.x * 0.5, 0.0, f.y + out.y * 0.5), 0.6)):
			return 0
		if not plat_b.is_empty() and plat_b[clampi(int(f.y / CELL), 0, MAP_H - 1) * MAP_W + clampi(int(f.x / CELL), 0, MAP_W - 1)] == 1:
			return 0
		y_low = minf(y_low, _surf_raw(f.x, f.y))
	var top := _surf_raw(p.x, p.y) + rise
	# склон внизу уже кончился — глыба ниже; наверху тоже: выше кромки не торчит
	top = minf(top, _surf_raw(p.x - out.x * back, p.y - out.y * back) + 0.35 + w * 0.06)
	var root := 0.5 + w * 0.12
	if top - y_low < 0.3 or _sg_away(Vector3(p.x, 0.0, p.y)) < 1.0:
		return 0
	var tall := top - y_low + root
	var deep := run + w * 0.35
	if not taken.has(key):
		taken[key] = []
	(taken[key] as Array).append([p, side, w, run])
	var kind := rng.randi() % SR_KINDS
	if float(look[bi][2]) > 1.2:
		kind = kind / 2 * 2 + 1      # пласт — глыба с ровным лицом
	var s := Vector3(w, tall, deep) / SR_S
	var lean := rng.randf_range(-0.10, 0.10)
	var b := (Basis(Vector3.UP, atan2(out.x, out.y) + rng.randf_range(-0.28, 0.28)) * Basis(Vector3.BACK, lean)).scaled_local(s)
	var mid := front - out * deep * 0.5
	var xf := Transform3D(b, Vector3(mid.x, top - tall, mid.y))
	var stone: Color = look[bi][0]
	var tone := rng.randf_range(0.90, 1.08)
	var moss := sg_def.rock_blocks_grass * rng.randf_range(0.75, 1.15)
	var gi := [Vector2i((mid / SR_GROUP).floor()), kind]
	if not groups.has(gi):
		groups[gi] = []
	(groups[gi] as Array).append([xf, Color(stone.r * tone, stone.g * tone, stone.b * tone, clampf(moss, 0.0, 1.0)), look[bi][1]])
	if turn == 2 and w < 1.5:
		return 1      # мелочь под ногами не мешает
	var pts: PackedVector3Array = (_sr_mesh(kind)[1] as PackedVector3Array).duplicate()
	for j in pts.size():
		pts[j] *= s
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.transform = Transform3D(b.orthonormalized(), xf.origin)
	body.add_child(cs)
	return 1

# цвет камня — средний цвет породы биома, чуть светлее: тени и грани у глыб свои
func _sr_stone(b: SurfaceBiomeDef) -> Color:
	var look := b.cliff_look if b.cliff_look != null else sg_def.rock_look
	var c := b.cliff_color
	if look != null and look.rock_tex != null:
		var im := _sg_pics.image(look.rock_tex)
		if im != null:
			im = im.duplicate() as Image
			im.convert(Image.FORMAT_RGB8)
			im.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
			c = c.lerp(im.get_pixel(0, 0), look.rock_own_color) * look.rock_tint
	return c.lightened(0.10)

func _sr_cap(b: SurfaceBiomeDef) -> Color:
	return b.grass_color.darkened(0.04)

static func _sr_mat() -> ShaderMaterial:
	if not AnimeRock._mats.has("slope"):
		var m := AnimeRock.mat().duplicate() as ShaderMaterial
		m.set_shader_parameter("pic", load("res://sprites/cliffs/paint_facets.png"))
		m.set_shader_parameter("pic_m", 8.0)
		m.set_shader_parameter("cap_own", true)
		AnimeRock._mats["slope"] = m      # там же, где остальной камень: relight() меняет свет и ей
	return AnimeRock._mats["slope"]

static func _sr_mesh(kind: int) -> Array:
	while _sr_meshes.size() <= kind:
		_sr_meshes.append(sr_make(_sr_meshes.size()))
	return _sr_meshes[kind]

## заготовка глыбы: x — вдоль склона, z — наружу, низ в нуле. Возвращает [сетка, углы]
static func sr_make(kind: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + kind * 31
	var h := SR_S * 0.5
	var mid := Vector3(0, h, 0)
	var pl: Array[Plane] = []
	var face := func(d: Vector3, dist: float) -> void:
		var q := d.normalized()
		pl.append(Plane(q, q.dot(mid) + dist))
	# лицо — две большие грани углом, у каждой глыбы ребро на своём месте; кверху чуть завалено назад
	var bend := rng.randf_range(-0.30, 0.30)
	var fold := 0.5 if kind % 2 == 0 else 0.16      # у нечётных лицо почти ровное
	face.call(Vector3(-fold + bend * fold * 2.0, rng.randf_range(0.02, 0.22), 1.0), h * 0.93)
	face.call(Vector3(fold + bend * fold * 2.0, rng.randf_range(0.02, 0.22), 1.0), h * rng.randf_range(0.82, 0.93))
	face.call(Vector3(-1.0, rng.randf_range(0.0, 0.25), rng.randf_range(0.10, 0.45)), h * 0.95)
	face.call(Vector3(1.0, rng.randf_range(0.0, 0.25), rng.randf_range(0.10, 0.45)), h * 0.95)
	face.call(Vector3(0, 0, -1), h)
	# верх — почти ровный уступ, край сколот
	face.call(Vector3(rng.randf_range(-0.22, 0.22), 1.0, rng.randf_range(0.05, 0.25)), h * 0.97)
	face.call(Vector3(rng.randf_range(-0.5, 0.5), 1.0, rng.randf_range(0.9, 1.5)), h * rng.randf_range(0.98, 1.12))
	for j in 7:      # сколы
		var sd := -1.0 if j % 2 == 0 else 1.0
		var d := Vector3(sd * rng.randf_range(0.3, 1.2), rng.randf_range(-0.35, 0.75), 1.0).normalized()
		var at := Vector3(sd * h * rng.randf_range(0.35, 0.85), h + h * rng.randf_range(-0.55, 0.75), h * rng.randf_range(0.42, 0.80))
		pl.append(Plane(d, d.dot(at)))
	pl.append(Plane(Vector3.DOWN, 0.0))
	var faces := AnimeRock._faces(pl)
	var near := _sr_skin(pl, faces, rng, 0.13)
	# вдали — те же большие грани, без сколов и скошенных рёбер
	var plain: Array[Plane] = pl.slice(0, 7)
	plain.append(pl[-1])
	var far := _sr_skin(plain, AnimeRock._faces(plain), rng, 0.0)
	var pts := {}
	for i: int in faces:
		for e: Array in faces[i]:
			pts[(e[0] as Vector3).snapped(Vector3.ONE * 0.01)] = true
	return [near, PackedVector3Array(pts.keys()), far]

static func _sr_skin(pl: Array[Plane], faces: Dictionary, rng: RandomNumberGenerator, bevel: float) -> ArrayMesh:
	var o := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "e": PackedVector2Array()}
	if bevel > 0.0:
		AnimeRock._bevel(o, pl, faces, bevel, rng, Color(1, 1, 1), 1.0)
	else:
		for i: int in faces:
			if pl[i].normal.y < -0.9:
				continue
			for a in range(1, (faces[i] as Array).size() - 1):
				AnimeRock._tri(o, faces[i][0][0], faces[i][a][0], faces[i][a + 1][0], pl[i].normal, pl[i].normal, pl[i].normal, Color.WHITE, Color.WHITE, Color.WHITE, 0, 0, 0)
	# грани в разные стороны — разного тона: и в тени видно, что камень объёмный
	var cs: PackedColorArray = o["c"]
	for i in cs.size():
		var nn: Vector3 = o["n"][i]
		var k := 1.0 + nn.x * 0.22 + nn.y * 0.14
		cs[i] = Color(cs[i].r * k, cs[i].g * k, cs[i].b * k, cs[i].a)
	var u2: PackedVector2Array = o["e"]
	for i in u2.size():
		u2[i] = Vector2(0.0, u2[i].x)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = o["v"]
	arr[Mesh.ARRAY_NORMAL] = o["n"]
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_TEX_UV2] = u2
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.index()
	var m := st.commit()
	m.surface_set_material(0, _sr_mat())
	return m
