extends "res://scripts/dungeon/07f_surface.gd"
# ГЛУБИНЫ · НАДМИР · ГЛАДКАЯ ЗЕМЛЯ (опыт): вместо кубиков — ровный рельеф с текстурами и травинки.
# Галочка — окно «Графика», настройки — res://config/ground.tres (GroundLookDef), шейдеры — res://shaders/ground_*.
# Свой рельеф здесь не строится: высоты, дороги, вода и биомы берутся готовыми из 07f_surface.gd.
#
# Земля: те же куски 16×16 м, но сеткой по карте высот surf_hm (0.5 м вблизи, до 4 м вдали), цвет считает шейдер.
# Травинки: вокруг камеры стоят плитки 8×8 м с одним и тем же мешем; высоту земли, биом и дорогу каждая травинка
# берёт из картинок-карт прямо на видеокарте, поэтому при ходьбе плитки только переставляются.

const SG_CONFIG := "res://config/ground.tres"
const SG_TILE := 8.0                 # сторона плитки травы, м
const SG_NEAR := 9.0                 # до этого расстояния трава самая густая (near_m в шейдере)
const SG_PARTS := [1.0, 0.45, 0.2]   # меши плитки: доля травинок (вдали остальные всё равно не видны)
const SG_FLOWERS := 2.0              # цветов на м² самое большее

var sg_def: GroundLookDef
var _sg_blade_mat: ShaderMaterial
var _sg_meshes: Array[ArrayMesh] = []
var _sg_tiles := {}                  # плитка → MeshInstance3D
var _sg_pc := Vector2i(-9999, -9999)
var _sg_root: Node3D
var _sg_t := 0.0
var _sg_mtime := 0
var _sg_noise: ImageTexture
var _sg_tex := {}                    # картинка → она же с мипами

# ───── ВКЛЮЧЕНИЕ ─────

func _sg_load() -> void:
	sg_def = load(SG_CONFIG) as GroundLookDef if ResourceLoader.exists(SG_CONFIG) else null
	if sg_def == null:
		sg_def = GroundLookDef.new()

# начало сборки мира (фоновых задач уже нет)
func _sg_begin() -> void:
	_sg_drop()
	sg_on = bool(Gfx.value("ground"))
	if sg_def == null:
		_sg_load()

# галочка в окне «Графика» — на ходу: карта высот та же, меняются только меши земли и сетка под ногами
func _sg_switch() -> void:
	var on := bool(Gfx.value("ground"))
	if on == sg_on:
		if sg_on:
			_sg_params()   # поменялись «Трава и цветы» или «Подробность вдали»
			_sg_build_meshes()
			_sg_pc = Vector2i(-9999, -9999)
		return
	_surf_wait_all()   # фоновые куски читают sg_on
	sg_on = on
	_sg_drop()
	_sg_prepare()
	_surf_collision()
	player.global_position.y += 0.2   # новая земля может быть на полкубика выше
	var pc := _cell_of(player.global_position)
	_surf_redo.clear()
	for k: Vector2i in surf_lod.keys():
		_surf_redo.append(k)
	_surf_redo.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - pc).length_squared() < (b - pc).length_squared())
	_gfx_again = true   # задачи, которые мы прервали, — поставить снова

func _sg_drop() -> void:
	if is_instance_valid(_sg_root):
		_sg_root.queue_free()
	_sg_root = null
	_sg_tiles.clear()
	_sg_pc = Vector2i(-9999, -9999)

# ───── КАРТЫ ДЛЯ ВИДЕОКАРТЫ ─────

func _sg_prepare() -> void:
	if not sg_on:
		_sg_caves()
		return
	if sg_mat == null:
		sg_mat = ShaderMaterial.new()
		sg_mat.shader = load("res://shaders/ground_smooth.gdshader")
		_sg_blade_mat = ShaderMaterial.new()
		_sg_blade_mat.shader = load("res://shaders/ground_blades.gdshader")
	var n := surf_hn
	_sg_blade_mat.set_shader_parameter("heights", ImageTexture.create_from_image(
		Image.create_from_data(n, n, false, Image.FORMAT_RF, surf_hm.to_byte_array())))
	# дороги: 0/1 → 0/255; резкость края смягчает шейдер
	var ri := Image.create(n, n, false, Image.FORMAT_L8)
	if surf_rmask.size() == n * n:
		var rb := surf_rmask.duplicate()
		for i in rb.size():
			if rb[i] != 0:
				rb[i] = 255
		ri = Image.create_from_data(n, n, false, Image.FORMAT_L8, rb)
	var ci := Image.create(n, n, false, Image.FORMAT_L8)
	for r: Rect2 in _surf_cut:
		var a := Vector2i(((r.position) / HM_RES).floor())
		var b := Vector2i(((r.end) / HM_RES).ceil())
		ci.fill_rect(Rect2i(a, b - a + Vector2i.ONE), Color.WHITE)
	_sg_blade_mat.set_shader_parameter("no_grass", ImageTexture.create_from_image(ci))
	_sg_both("roads", ImageTexture.create_from_image(ri))
	_sg_both("road_px", Vector2(float(n) * HM_RES, 0.0))
	_sg_both("map_m", float(MAP_W) * CELL)
	if _sg_noise == null:
		var fn := FastNoiseLite.new()
		fn.seed = 5
		fn.frequency = 0.02
		fn.fractal_octaves = 4
		var im := fn.get_seamless_image(256, 256)
		im.generate_mipmaps()
		_sg_noise = ImageTexture.create_from_image(im)
	_sg_both("noise_t", _sg_noise)
	_sg_root = Node3D.new()
	_sg_root.name = "Blades"
	world_root.add_child(_sg_root)
	_sg_params()
	_sg_build_meshes()
	_sg_caves()

# камень над тоннелем пещеры остаётся столбиками, но красится той же землёй, что и скала вокруг, — без шва
func _sg_caves() -> void:
	for cv: Dictionary in surf_caves:
		var mi := cv["skin"] as MeshInstance3D
		if not is_instance_valid(mi):
			continue
		if not cv.has("skin_vox"):
			if not sg_on:
				continue
			cv["skin_vox"] = mi.mesh
			var arr := mi.mesh.surface_get_arrays(0)
			arr[Mesh.ARRAY_NORMAL] = cv["skin_n"]
			var sm := ArrayMesh.new()
			sm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			sm.surface_set_material(0, sg_mat)
			cv["skin_sm"] = sm
		mi.mesh = cv["skin_sm"] if sg_on else cv["skin_vox"]

func _sg_both(key: String, v: Variant) -> void:
	sg_mat.set_shader_parameter(key, v)
	_sg_blade_mat.set_shader_parameter(key, v)

# сколько травинок в биоме: само — по цвету: зелёный и бирюзовый — трава, песочный, белый и серый — голая земля
static func _sg_green(b: SurfaceBiomeDef) -> float:
	if b.blades >= 0.0:
		return b.blades
	var c := b.grass_color
	# grass_tufts почти выключен (0.02 и меньше) — трава редеет и здесь, 0 — нет совсем
	return clampf((c.g - c.r) / 0.06, 0.0, 1.0) * clampf(b.grass_tufts / 0.02, 0.0, 1.0)

# цвета и настройки: зовётся и при правке ground.tres / world.tres на ходу
func _sg_params() -> void:
	var wd := _wdef()
	var d := sg_def
	var bs := _surf_biomes()
	var a := PackedByteArray()
	var b := PackedByteArray()
	a.resize(MAP_W * MAP_H * 4)
	b.resize(MAP_W * MAP_H * 4)
	var s := PackedByteArray()
	s.resize(MAP_W * MAP_H * 4)
	var ca := PackedInt32Array()
	var cb := PackedInt32Array()
	var cs := PackedInt32Array()
	for x: SurfaceBiomeDef in bs:
		var c1 := x.grass_color
		c1.a = _sg_green(x)
		var c2 := x.cliff_color
		c2.a = clampf(x.flowers * 5.5, 0.0, 1.0)   # flowers — доля мест 0.3×0.3 м; у шейдера 1 — самое большее
		ca.append(c1.to_abgr32())
		cb.append(c2.to_abgr32())
		# цвет берега: свой у биома (beach_color, если такое поле есть и альфа не 0) или общий sand_color
		var c3: Color = x.get("beach_color") if "beach_color" in x else Color(0, 0, 0, 0)
		cs.append(Color(c3 if c3.a > 0.0 else wd.sand_color, 1.0).to_abgr32())
	for i in MAP_W * MAP_H:
		var k := mini(surf_bmap[i], ca.size() - 1)
		a.encode_u32(i * 4, ca[k])
		b.encode_u32(i * 4, cb[k])
		s.encode_u32(i * 4, cs[k])
	_sg_both("biome_a", ImageTexture.create_from_image(Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_RGBA8, a)))
	_sg_both("biome_b", ImageTexture.create_from_image(Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_RGBA8, b)))
	_sg_both("sand_y", wd.water_level + wd.beach_height)
	_sg_both("dry_color", d.dry_color)
	_sg_both("dry_amount", d.dry_amount)
	_sg_both("dry_size", d.dry_size)
	_sg_both("rock_cos", cos(deg_to_rad(d.rock_angle)))
	var m := sg_mat
	m.set_shader_parameter("grass_tex", _sg_mips(d.grass_tex, Color(0.4, 0.5, 0.25)))
	m.set_shader_parameter("road_tex", _sg_mips(d.road_tex, wd.road_color))
	m.set_shader_parameter("sand_tex", _sg_mips(d.sand_tex, wd.sand_color))
	m.set_shader_parameter("rock_tex", _sg_mips(d.rock_tex, Color(0.5, 0.47, 0.43)))
	m.set_shader_parameter("rock_normal", _sg_mips(d.rock_normal, Color(0.5, 0.5, 1.0)))
	m.set_shader_parameter("tex_size", Vector4(d.grass_size, d.road_size, d.sand_size, d.rock_size))
	m.set_shader_parameter("road_color", wd.road_color)
	m.set_shader_parameter("beach", ImageTexture.create_from_image(Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_RGBA8, s)))
	m.set_shader_parameter("own_color", d.own_color)
	m.set_shader_parameter("rock_bumps", d.rock_bumps)
	m.set_shader_parameter("under_blades", 0.68 if _sg_far() > 0.0 else 1.0)
	m.set_shader_parameter("blade_far", maxf(_sg_far(), 1.0) * 0.8)
	var g := _sg_blade_mat
	for key: String in ["height", "height_random", "width", "bend", "tip_light", "root_dark", "wind", "wind_speed", "push", "flower_size"]:
		g.set_shader_parameter(key, d.get(key))
	g.set_shader_parameter("far_m", _sg_far())
	g.set_shader_parameter("near_m", SG_NEAR)
	g.set_shader_parameter("amount", Gfx.grass)
	g.set_shader_parameter("flower_1", wd.flower_color)
	g.set_shader_parameter("flower_2", wd.flower_color_2)

# картинка с уменьшенными копиями (мипами): без них вдали рябит. Свои PNG обычно импортируются без мипов — достроим
func _sg_mips(t: Texture2D, empty: Color) -> Texture2D:
	if t == null:
		var e := Image.create(4, 4, true, Image.FORMAT_RGB8)
		e.fill(empty)
		return ImageTexture.create_from_image(e)
	if _sg_tex.has(t):
		return _sg_tex[t]
	var im := t.get_image()
	var out := t
	if im != null and not im.has_mipmaps():
		if im.is_compressed():
			im.decompress()
		im.generate_mipmaps()
		out = ImageTexture.create_from_image(im)
	_sg_tex[t] = out
	return out

# до какого расстояния видны травинки: ступень «Подробность вдали» его сокращает
func _sg_far() -> float:
	if not sg_def.blades or Gfx.grass <= 0.0:
		return 0.0
	return sg_def.distance * [0.5, 0.75, 1.0][int(Gfx.value("detail"))]

# ───── ЗЕМЛЯ ─────

# высота гладкой земли; под полом домов и пещер чуть ниже, чтобы не торчала сквозь доски
func _sg_h(px: float, pz: float) -> float:
	var h := _surf_raw(px, pz)
	for r: Rect2 in _surf_cut:
		if r.has_point(Vector2(px, pz)):
			return h - _lk_vs
	return h

# кусок 16×16 м. Зовётся из потоков: карту высот только читает
func _sg_chunk(key: Vector2i, step: int, sb: RefCounted) -> void:
	var st: int = {1: 1, 2: 1, 4: 2, 8: 4}.get(step, 8)   # шаг сетки в отсчётах карты высот (0.5 м)
	var k := int(round(CELL / HM_RES))
	var n := 8 * k / st
	var w := n + 1
	var gx := key.x * k
	var gz := key.y * k
	var hn := surf_hn
	var hm := surf_hm
	var ox := float(gx) * HM_RES
	var oz := float(gz) * HM_RES
	var cs := HM_RES * float(st)
	var cuts: Array[Rect2] = []
	var me := Rect2(ox, oz, 16.0, 16.0)
	for r: Rect2 in _surf_cut:
		if r.intersects(me):
			cuts.append(r)
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var ii := PackedInt32Array()
	vv.resize(w * w)
	nn.resize(w * w)
	for j in w:
		var z := mini(gz + j * st, hn - 1)
		var zr := z * hn
		var zu := maxi(z - st, 0) * hn
		var zd := mini(z + st, hn - 1) * hn
		for i in w:
			var x := mini(gx + i * st, hn - 1)
			var h := hm[zr + x]
			var p := Vector3(ox + float(i) * cs, h, oz + float(j) * cs)
			for r: Rect2 in cuts:
				if r.has_point(Vector2(p.x, p.z)):
					p.y -= _lk_vs
					break
			vv[j * w + i] = p
			# наклон — по соседям на карте, а не по граням куска: на стыках кусков свет одинаковый
			nn[j * w + i] = Vector3(hm[zr + maxi(x - st, 0)] - hm[zr + mini(x + st, hn - 1)], 2.0 * cs, hm[zu + x] - hm[zd + x]).normalized()
	# диагональ каждой клетки — вдоль меньшего перепада: края обрывов без зубцов
	for j in n:
		for i in n:
			var a := j * w + i
			var b := a + 1
			var c := a + w
			var d := c + 1
			if absf(vv[a].y - vv[d].y) <= absf(vv[b].y - vv[c].y):
				ii.append_array([a, b, d, a, d, c])
			else:
				ii.append_array([a, b, c, b, d, c])
	# «юбка» по краю: закрывает щели на стыке кусков разной подробности
	var drop := Vector3(0.0, 0.4 + cs, 0.0)
	for side in 4:
		for i in n:
			var p0: int
			var p1: int
			match side:
				0: p0 = i + 1; p1 = i
				1: p0 = n * w + i; p1 = n * w + i + 1
				2: p0 = i * w; p1 = (i + 1) * w
				_: p0 = (i + 1) * w + n; p1 = i * w + n
			var q := vv.size()
			vv.append_array([vv[p0], vv[p1], vv[p1] - drop, vv[p0] - drop])
			nn.append_array([nn[p0], nn[p1], nn[p1], nn[p0]])
			ii.append_array([q, q + 1, q + 2, q, q + 2, q + 3])
	sb.vv = vv
	sb.nn = nn
	sb.ii = ii

# ───── ТРАВИНКИ ─────

func _sg_build_meshes() -> void:
	_sg_meshes.clear()
	if _sg_far() <= 0.0:
		return
	var area := SG_TILE * SG_TILE
	var total := int(sg_def.density * area)
	for k in SG_PARTS.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = 77   # один и тот же порядок: редкая плитка — первые травинки густой
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var ix := PackedInt32Array()
		for i in int(float(total) * float(SG_PARTS[k])):
			var x := rng.randf() * SG_TILE
			var z := rng.randf() * SG_TILE
			var rank := Vector2(float(i) / float(total), 0.0)
			var q := v.size()
			if k == 0:
				# вблизи травинка гнётся: два колена
				for pt: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(-0.8, 0.5), Vector2(0.8, 0.5), Vector2(0, 1)]:
					v.append(Vector3(x, pt.y, z))
					uv.append(Vector2(pt.x, 0))
					uv2.append(rank)
				ix.append_array([q, q + 1, q + 2, q + 1, q + 3, q + 2, q + 2, q + 3, q + 4])
			else:
				for pt: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]:
					v.append(Vector3(x, pt.y, z))
					uv.append(Vector2(pt.x, 0))
					uv2.append(rank)
				ix.append_array([q, q + 1, q + 2])
		if sg_def.flowers:
			var fr := RandomNumberGenerator.new()
			fr.seed = 78
			var fc := int(SG_FLOWERS * area)
			for i in fc:
				_sg_flower(Vector2(fr.randf(), fr.randf()) * SG_TILE, float(i) / float(fc), fr.randf() * TAU, v, uv, uv2, ix)
		if v.is_empty():
			_sg_meshes.append(null)
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, _sg_blade_mat)
		_sg_meshes.append(m)

# стебель, пять лепестков и серединка; все точки стоят в корне, форму по UV раздвигает шейдер
func _sg_flower(at: Vector2, rank: float, a0: float, v: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, ix: PackedInt32Array) -> void:
	var add := func(t: float, off: Vector2, kind: float) -> void:
		v.append(Vector3(at.x, t, at.y))
		uv.append(off)
		uv2.append(Vector2(rank, kind))
	var q := v.size()
	var s := Vector2.from_angle(a0)
	add.call(0.0, -s, 1.0)
	add.call(0.0, s, 1.0)
	add.call(1.0, Vector2.ZERO, 1.0)
	ix.append_array([q, q + 1, q + 2])
	for p in 5:
		var a := a0 + TAU * float(p) / 5.0
		q = v.size()
		add.call(1.0, Vector2.ZERO, 2.0)
		add.call(1.0, Vector2.from_angle(a - 0.5) * 0.75, 2.0)
		add.call(1.0, Vector2.from_angle(a), 2.0)
		add.call(1.0, Vector2.from_angle(a + 0.5) * 0.75, 2.0)
		ix.append_array([q, q + 1, q + 2, q, q + 2, q + 3])
	q = v.size()
	for p in 4:
		add.call(1.0, Vector2.from_angle(a0 + PI * 0.5 * float(p)) * 0.28 , 3.0)
	ix.append_array([q, q + 1, q + 2, q, q + 2, q + 3])

func _sg_part(d: float) -> int:
	var need := pow(SG_NEAR / maxf(d, SG_NEAR), 1.25)   # та же густота, что в шейдере
	for k in range(SG_PARTS.size() - 1, -1, -1):
		if need <= float(SG_PARTS[k]):
			return k
	return 0

# каждый кадр: где герой; при переходе на новую плитку — переставить дальние вперёд
func _sg_tick(delta: float) -> void:
	_sg_hot(delta)
	if not sg_on or not is_instance_valid(_sg_root) or cam == null:
		return
	_sg_blade_mat.set_shader_parameter("hero", player.global_position)
	var cp := cam.global_position
	var pc := Vector2i(int(floor(cp.x / (SG_TILE * 0.5))), int(floor(cp.z / (SG_TILE * 0.5))))
	if pc == _sg_pc:
		return
	_sg_pc = pc
	var far := _sg_far()
	var want := {}
	if far > 0.0 and not _sg_meshes.is_empty():
		var c := Vector2(cp.x, cp.z)
		var r := int(ceil(far / SG_TILE)) + 1
		var t0 := Vector2i((c / SG_TILE).floor())
		var last := int(ceil(float(MAP_W) * CELL / SG_TILE))
		for y in range(maxi(0, t0.y - r), mini(last, t0.y + r + 1)):
			for x in range(maxi(0, t0.x - r), mini(last, t0.x + r + 1)):
				var o := Vector2(x, y) * SG_TILE
				var near := Vector2(maxf(0.0, maxf(o.x - c.x, c.x - o.x - SG_TILE)), maxf(0.0, maxf(o.y - c.y, c.y - o.y - SG_TILE))).length()
				near = maxf(0.0, near - SG_TILE * 0.75)   # запас: до следующей проверки камера успеет подойти
				if near < far:
					want[Vector2i(x, y)] = _sg_part(near)
	var free: Array[MeshInstance3D] = []
	for t: Vector2i in _sg_tiles.keys():
		if not want.has(t):
			free.append(_sg_tiles[t])
			_sg_tiles.erase(t)
	for t: Vector2i in want:
		var mi: MeshInstance3D = _sg_tiles.get(t)
		if mi == null:
			if free.is_empty():
				mi = MeshInstance3D.new()
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_sg_root.add_child(mi)
			else:
				mi = free.pop_back()
			mi.position = Vector3(float(t.x) * SG_TILE, 0.0, float(t.y) * SG_TILE)
			mi.custom_aabb = _sg_box(t)
			_sg_tiles[t] = mi
		var ms := _sg_meshes[int(want[t])]
		if mi.mesh != ms:
			mi.mesh = ms
	for mi in free:
		mi.queue_free()

# коробка плитки по высотам земли: по ней движок отбрасывает плитки за кадром
func _sg_box(t: Vector2i) -> AABB:
	var k := int(SG_TILE / HM_RES)
	var lo := INF
	var hi := -INF
	for j in range(0, k + 1, 2):
		for i in range(0, k + 1, 2):
			var h := surf_hm[mini(t.y * k + j, surf_hn - 1) * surf_hn + mini(t.x * k + i, surf_hn - 1)]
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return AABB(Vector3(-1.0, lo - 1.0, -1.0), Vector3(SG_TILE + 2.0, hi - lo + 2.0 + sg_def.height * 2.0, SG_TILE + 2.0))

# правка config/ground.tres при запущенной из редактора игре
func _sg_hot(delta: float) -> void:
	if not OS.has_feature("editor"):
		return
	_sg_t += delta
	if _sg_t < 1.0:
		return
	_sg_t = 0.0
	var mt := int(FileAccess.get_modified_time(SG_CONFIG))
	if _sg_mtime == 0 or mt == _sg_mtime:
		_sg_mtime = mt
		return
	_sg_mtime = mt
	var nd := ResourceLoader.load(SG_CONFIG, "", ResourceLoader.CACHE_MODE_REPLACE) as GroundLookDef
	if nd == null:
		return
	sg_def = nd
	if not sg_on or not is_instance_valid(_sg_root):
		return
	_sg_params()
	_sg_build_meshes()
	_sg_pc = Vector2i(-9999, -9999)
	_log("Гладкая земля обновлена", Color(0.7, 0.9, 1.0))
