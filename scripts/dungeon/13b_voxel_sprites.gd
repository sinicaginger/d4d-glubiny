extends "res://scripts/dungeon/13_hud.gd"
# ГЛУБИНЫ · подземелье · ВИД ВРАГОВ И ПРЕДМЕТОВ (game_config → «Воксельный вид» → sprite_look)
# Цепочка файлов: 01_data → 02_api → … → 13_hud → 13b_voxel_sprites → 13b2_news → 13c_menu → dungeon.gd (каждый расширяет предыдущий).
#
# Три варианта для всех картинок в мире (враги, предметы, бочки, сундуки, факелы) и для вещей в руках:
#   0 «Пиксели»            — плоские спрайты, как нарисованы;
#   1 «Объёмные спрайты»   — каждый пиксель — кубик толщиной voxel_sprite_depth (как предметы в руках в Minecraft);
#   2 «Воксельные модели»  — настоящая объёмная фигура: своя модель models/<имя картинки>.vox (MagicaVoxel),
#                            а если её нет — фигура «надувается» из картинки: в середине толще, к краям тоньше.
# Вещи (на земле, на алтаре, в руках от первого лица) в вариантах 1 и 2 — та же модель, что на их иконке (05b_icons.gd → _item_look).
# Сам Sprite3D остаётся (вспышки, анимации, смерть работают с ним), его делаем невидимым (transparency = 1),
# а сетка из кубиков — его дочерний узел: берёт картинку, цвет (modulate) и видимость спрайта.
# Враги поворачиваются к игроку, вещи на полу крутятся, в варианте 2 бочки и сундуки стоят как поставлены.

var _vs_list: Array[Sprite3D] = []
var _vs_mesh_cache := {}      # "rid|режим|флип" → ArrayMesh
var _vs_tex := {}             # id спрайта → ключ сетки, по которой она построена
var _vs_mat_lit: ShaderMaterial
var _vs_mat_flat: ShaderMaterial
var _vs_hooked := false

func _vs_mode() -> int:
	return CFG.sprite_look

func _vs_hook() -> void:
	if _vs_hooked or _vs_mode() == 0:
		return
	_vs_hooked = true
	get_tree().node_added.connect(_vs_node_added)
	if world_root != null:   # то, что появилось до подключения
		for n in world_root.find_children("*", "Sprite3D", true, false):
			_vs_node_added(n)

func _vs_node_added(n: Node) -> void:
	if not (n is Sprite3D) or world_root == null or not world_root.is_ancestor_of(n):
		return
	var s := n as Sprite3D
	if s.billboard == BaseMaterial3D.BILLBOARD_DISABLED or s.has_meta("no_vs"):
		return   # тени и плоские наклейки на полу остаются как есть
	_vs_list.append(s)

func _vs_material(lit: bool) -> ShaderMaterial:
	if lit and _vs_mat_lit != null:
		return _vs_mat_lit
	if not lit and _vs_mat_flat != null:
		return _vs_mat_flat
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode depth_prepass_alpha, cull_back%s;
instance uniform vec4 mod = vec4(1.0);
instance uniform float glow = 0.0;   // светятся только светлые кубики (фонарь, палочка)
void fragment() {
	vec3 c = COLOR.rgb;
	ALBEDO = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045))) * mod.rgb;
	ALPHA = clamp(mod.a, 0.0, 1.0);
	EMISSION = ALBEDO * glow * smoothstep(0.7, 0.95, max(c.r, max(c.g, c.b)));
	ROUGHNESS = 0.9;
}
""" % ("" if lit else ", unshaded")
	var m := ShaderMaterial.new()
	m.shader = sh
	if lit:
		_vs_mat_lit = m
	else:
		_vs_mat_flat = m
	return m

# имя картинки: файл sprites/<имя>.png или имя рисунка из кода (04_init_art.gd → _tex)
func _vs_name(tex: Texture2D) -> String:
	if tex.resource_path != "":
		return tex.resource_path.get_file().get_basename()
	return tex.resource_name

func _vs_mesh(tex: Texture2D, mode: int, flip: bool, hand := false) -> ArrayMesh:
	var key := "%s|%d|%d|%d" % [tex.get_rid().get_id(), mode, int(flip), int(hand)]
	if _vs_mesh_cache.has(key):
		return _vs_mesh_cache[key]
	var mesh: ArrayMesh = null
	var img := tex.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		if mode == 2:
			var vox_path := CFG.model_folder.path_join(_vs_name(tex) + ".vox")
			if _vs_name(tex) != "" and FileAccess.file_exists(vox_path):
				mesh = _vs_vox_mesh(vox_path, float(img.get_height()), flip)
			if mesh == null:
				mesh = _vs_inflate(img, flip, 0.3 if hand else 1.0)   # в руке тоньше, иначе закроет пол-экрана
		else:
			mesh = _vs_extrude(img, flip)
	_vs_mesh_cache[key] = mesh
	return mesh

# сетка по сетке кубиков: cols[(z * h + y) * w + x], alpha 0 — пусто. y = 0 — верх картинки.
# Центр — середина; 1 единица = 1 пиксель картинки (потом масштаб pixel_size спрайта).
func _vs_grid_mesh(w: int, h: int, d: int, cols: PackedColorArray, k: float, flip: bool) -> ArrayMesh:
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var cl := PackedColorArray()
	var ix := PackedInt32Array()
	var fx := -1.0 if flip else 1.0
	var filled := func(x: int, y: int, z: int) -> bool:
		return x >= 0 and y >= 0 and z >= 0 and x < w and y < h and z < d and cols[(z * h + y) * w + x].a > 0.5
	var quad := func(a: Vector3, b: Vector3, c: Vector3, e: Vector3, n: Vector3, col: Color) -> void:
		a.x *= fx; b.x *= fx; c.x *= fx; e.x *= fx; n.x *= fx
		if (b - a).cross(c - a).dot(n) > 0.0:
			var t := b
			b = e
			e = t
		var base := v.size()
		v.append_array([a * k, b * k, c * k, e * k])
		nm.append_array([n, n, n, n])
		cl.append_array([col, col, col, col])
		ix.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var hw := float(w) * 0.5
	var hh := float(h) * 0.5
	var hd := float(d) * 0.5
	for z in d:
		for y in h:
			for x in w:
				if not filled.call(x, y, z):
					continue
				var col := cols[(z * h + y) * w + x]
				col.a = 1.0
				var x0 := float(x) - hw
				var x1 := x0 + 1.0
				var y1 := hh - float(y)
				var y0 := y1 - 1.0
				var z0 := float(z) - hd
				var z1 := z0 + 1.0
				if not filled.call(x, y, z + 1):
					quad.call(Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.BACK, col)
				if not filled.call(x, y, z - 1):
					quad.call(Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3.FORWARD, col.darkened(0.08))
				if not filled.call(x - 1, y, z):
					quad.call(Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3.LEFT, col.darkened(0.2))
				if not filled.call(x + 1, y, z):
					quad.call(Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3.RIGHT, col.darkened(0.2))
				if not filled.call(x, y - 1, z):
					quad.call(Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3.UP, col.lightened(0.08))
				if not filled.call(x, y + 1, z):
					quad.call(Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3.DOWN, col.darkened(0.35))
	if v.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_COLOR] = cl
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	CharInk.keep(mesh, arr)
	return mesh

# лестница/лиана/верёвка объёмными кубиками: картинка повторена tiles раз по высоте и выдавлена
func _vs_climb_mesh(tex: Texture2D, tiles: int) -> ArrayMesh:
	var key := "climb|%d|%d" % [tex.get_rid().get_id(), tiles]
	if _vs_mesh_cache.has(key):
		return _vs_mesh_cache[key]
	var img := tex.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	var big := Image.create(w, h * tiles, false, Image.FORMAT_RGBA8)
	img.convert(Image.FORMAT_RGBA8)
	for t in tiles:
		big.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(0, t * h))
	var mesh := _vs_extrude(big, false)
	_vs_mesh_cache[key] = mesh
	return mesh

func _vs_solid(img: Image, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and img.get_pixel(x, y).a > 0.5

# вариант 1: картинка толщиной voxel_sprite_depth
func _vs_extrude(img: Image, flip: bool) -> ArrayMesh:
	var w := img.get_width()
	var h := img.get_height()
	var d: int = CFG.voxel_sprite_depth
	var cols := PackedColorArray()
	cols.resize(w * h * d)
	cols.fill(Color(0, 0, 0, 0))   # по умолчанию Color() непрозрачный
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				for z in d:
					cols[(z * h + y) * w + x] = c
	return _vs_grid_mesh(w, h, d, cols, 1.0, flip)

# вариант 2 без своей модели: толщина пикселя = расстояние до края фигуры × model_thickness (в середине толще)
func _vs_inflate(img: Image, flip: bool, k := 1.0) -> ArrayMesh:
	var w := img.get_width()
	var h := img.get_height()
	var dist := PackedInt32Array()
	dist.resize(w * h)
	var q: Array[Vector2i] = []
	for y in h:
		for x in w:
			if not _vs_solid(img, x, y):
				dist[y * w + x] = 0
				continue
			dist[y * w + x] = -1
			if not _vs_solid(img, x - 1, y) or not _vs_solid(img, x + 1, y) or not _vs_solid(img, x, y - 1) or not _vs_solid(img, x, y + 1):
				dist[y * w + x] = 1
				q.append(Vector2i(x, y))
	var qi := 0
	while qi < q.size():
		var p := q[qi]
		qi += 1
		for dv: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := p + dv
			if n.x >= 0 and n.y >= 0 and n.x < w and n.y < h and dist[n.y * w + n.x] == -1:
				dist[n.y * w + n.x] = dist[p.y * w + p.x] + 1
				q.append(n)
	var tmax := 0
	var half := PackedInt32Array()
	half.resize(w * h)
	for i in w * h:
		var t := int(round(float(maxi(dist[i], 0)) * CFG.model_thickness * k)) if dist[i] > 0 else -1
		half[i] = t
		tmax = maxi(tmax, t)
	var d := tmax * 2 + 1
	var cols := PackedColorArray()
	cols.resize(w * h * d)
	cols.fill(Color(0, 0, 0, 0))   # по умолчанию Color() непрозрачный
	for y in h:
		for x in w:
			var t2 := half[y * w + x]
			if t2 < 0:
				continue
			var c := img.get_pixel(x, y)
			for z in range(tmax - t2, tmax + t2 + 1):
				cols[(z * h + y) * w + x] = c
	return _vs_grid_mesh(w, h, d, cols, 1.0, flip)

# своя модель MagicaVoxel (.vox): высота подгоняется под высоту картинки, «вперёд» модели — к игроку
func _vs_vox_mesh(path: String, want_h: float, flip: bool) -> ArrayMesh:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "VOX ":
		return null
	f.get_32()
	var sx := 0
	var sy := 0
	var sz := 0
	var pts := PackedByteArray()
	var pal := PackedColorArray()
	while f.get_position() + 12 <= f.get_length():
		var id := f.get_buffer(4).get_string_from_ascii()
		var n := f.get_32()
		var m := f.get_32()
		var start := f.get_position()
		match id:
			"SIZE":
				if sx == 0:
					sx = f.get_32(); sy = f.get_32(); sz = f.get_32()
			"XYZI":
				if pts.is_empty():
					var cnt := f.get_32()
					pts = f.get_buffer(cnt * 4)
			"RGBA":
				for k in 256:
					pal.append(Color8(f.get_8(), f.get_8(), f.get_8(), f.get_8()))
		if id != "MAIN":
			f.seek(start + n)
		if id == "MAIN":
			f.seek(start + n)   # у MAIN своих данных нет, дальше идут дети
		var _unused := m
	if sx == 0 or pts.is_empty():
		return null
	if pal.is_empty():
		for k in 256:
			pal.append(Color(0.7, 0.7, 0.7))
	# в MagicaVoxel z — вверх: у нас x → x, z → вверх (строки сверху вниз), y → глубина
	var w := sx
	var h := sz
	var d := sy
	var cols := PackedColorArray()
	cols.resize(w * h * d)
	cols.fill(Color(0, 0, 0, 0))   # по умолчанию Color() непрозрачный
	for k in range(0, pts.size(), 4):
		var x := pts[k]
		var y := pts[k + 1]
		var z := pts[k + 2]
		var ci := pts[k + 3]
		cols[(y * h + (h - 1 - z)) * w + x] = pal[(ci - 1) & 255]
	return _vs_grid_mesh(w, h, d, cols, want_h / float(h), flip)

# далёкие и спрятанные ничего не показывают: каждый кадр обходим только те, что рядом (_vs_near), а весь список —
# четыре раза в секунду, при новом спрайте и при телепорте
const VS_SEE := 80.0        # дальше — за туманом
var _vs_near: Array[Sprite3D] = []
var _vs_ms := -1000
var _vs_n := -1
var _vs_at := Vector3.INF

func _vs_update() -> void:
	var mode := _vs_mode()
	if mode == 0 or cam == null:
		return
	# вещи в руках — тем же стилем
	for hs: Sprite3D in [_hand_weapon, _hand_shield]:
		if hs != null and is_instance_valid(hs) and not hs.has_meta("vs_hand"):
			hs.set_meta("vs_hand", true)
			_vs_list.append(hs)
	if _vs_list.is_empty():
		return
	var cp := cam.global_position
	if _vs_tex.size() > _vs_list.size() * 2 + 200:
		_vs_tex.clear()   # записи об удалённых спрайтах; сетки пересоберутся из кэша
	var all := _vs_n != _vs_list.size() or Time.get_ticks_msec() - _vs_ms > 250 or cp.distance_squared_to(_vs_at) > 64.0
	if all:
		_vs_ms = Time.get_ticks_msec()
		_vs_at = cp
		_vs_near.clear()
	var list := _vs_list if all else _vs_near
	var i := 0
	while i < list.size():
		var s := list[i]
		if not is_instance_valid(s) or not s.is_inside_tree():
			list.remove_at(i)
			continue
		i += 1
		if s.has_meta("no_vs"):
			var vx := s.get_node_or_null("Vox")
			if vx != null:
				vx.queue_free()
			list.remove_at(i - 1)
			i -= 1
			continue
		var hand := s.has_meta("vs_hand")
		if all and (hand or cp.distance_squared_to(s.global_position) < (VS_SEE + 25.0) * (VS_SEE + 25.0)):
			_vs_near.append(s)
		if not hand and not s.is_visible_in_tree():
			continue   # спрятан (далёкий враг) — не пересчитываем
		var mi := s.get_node_or_null("Vox") as MeshInstance3D
		if mi == null:
			mi = MeshInstance3D.new()
			mi.name = "Vox"
			s.add_child(mi)
			# плоскую картинку не рисуем (слои не трогаем: смена слоёв ломает связь со светом в Godot)
			s.transparency = 1.0
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if hand:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			s.set_meta("vs_yaw", NAN)
		if not hand:
			var far := cp.distance_squared_to(s.global_position) > VS_SEE * VS_SEE
			if mi.visible == far:
				mi.visible = not far
			if far:
				continue
		var tex := s.texture
		var sid := s.get_instance_id()
		var body := IconVox.body(tex)   # вещь с иконкой из кубиков: та же модель
		var key := "%s|%d" % [tex.get_rid().get_id() if tex != null else 0, int(s.flip_h)]
		var fine := body != null and not CFG.pixel_view and IconFine.on(body.path)   # настоящая модель вместо кубиков (icon_fine.gd)
		if fine:
			key += "f"
			if String(_vs_tex.get(sid, "")) != key and not IconFine.loaded(body.path):
				mi.mesh = null
				IconFine.clear(mi)
				continue
		if not _vs_tex.has(sid) or _vs_tex[sid] != key:
			_vs_tex[sid] = key
			if fine:
				mi.set_meta("fine", IconFine.fill(mi, body.path, body.ov, 0.25))
			else:
				IconFine.clear(mi)
			mi.mesh = null if fine else body.mesh if body != null else _vs_mesh(tex, mode, s.flip_h, hand) if tex != null else null
			mi.material_override = _vs_material(s.shaded)
		mi.set_instance_shader_parameter("mod", s.modulate)
		var sc := s.pixel_size
		var fit := Transform3D.IDENTITY
		if fine:
			fit = IconBody.stand(mi.get_meta("fine"), IconFine.lies(body.path, mi.get_meta("fine")), IconVox.def().lean * (-1.0 if s.flip_h else 1.0))
			sc = float(s.get_meta("vox_m", 0.45))
		elif body != null:
			fit = body.pose(IconVox.def().lean * (-1.0 if s.flip_h else 1.0))
			if body.size == Vector3.ZERO:
				fit = Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO)   # сетка ещё собирается: наполнится уже после этого кадра и не мелькнёт огромной
			sc = float(s.get_meta("vox_m", 0.45))
		var gb := s.global_basis
		var pos := s.global_position + gb * Vector3(s.offset.x, s.offset.y, 0.0) * sc
		if hand:
			# в руке — как спрайт, но чуть боком, чтобы было видно толщину
			mi.global_transform = Transform3D(gb * Basis(Vector3.UP, -0.45 if s.flip_h else 0.45) * Basis.from_scale(Vector3.ONE * sc), pos) * fit
			continue
		var to := cp - s.global_position
		var yaw := atan2(to.x, to.z)
		if s.get_parent() != null and s.get_parent().has_meta("fixed_yaw"):
			yaw = float(s.get_parent().get_meta("fixed_yaw"))   # факел на стене смотрит в комнату и не крутится
		elif not s.shaded:
			# светящиеся вещи на полу (предметы, реликвии, золото) медленно крутятся
			yaw = float(Time.get_ticks_msec()) * 0.0015 + float(sid % 97)
		elif mode == 2 and not s.get_parent().has_meta("enemy"):
			# бочки, сундуки, факелы — модель стоит, как её поставили (к игроку в момент появления)
			var y0: float = s.get_meta("vs_yaw", NAN)
			if is_nan(y0):
				s.set_meta("vs_yaw", yaw)
			else:
				yaw = y0
		var bs := Basis(Vector3.UP, yaw)
		if CFG.sprite_tilt and not (s.get_parent() != null and s.get_parent().has_meta("fixed_yaw")):
			# наклон к камере: смотришь сверху — модель поворачивается лицом вверх
			var pitch := atan2(to.y, Vector2(to.x, to.z).length()) * CFG.sprite_tilt_amount
			bs = bs * Basis(Vector3.RIGHT, -pitch)
		mi.global_transform = Transform3D(bs.scaled(gb.get_scale() * sc), pos) * fit
	if all:
		_vs_n = _vs_list.size()

# ── «Всё в пикселях» (game_config pixel_view): модели → пиксельные картинки со всех сторон (PixelView) ──
var _pv_t := 0.0
var _pv_was := false
var _pv_hs := false
var _pv_hs_set := false
func _pv_tick(dt: float) -> void:
	_pv_t -= dt
	if _pv_t > 0.0:
		return
	_pv_t = 0.3
	# герой картинками или кубиками — пересобрать, как только поменялось (галочки pixel_view / hero_sprites)
	var hspr: bool = CFG.hero_spr()
	if hspr != _pv_hs:
		var first := _pv_hs_set
		_pv_hs = hspr
		_pv_hs_set = true
		if first:
			call("_hero_relook")
	var on: bool = CFG.pixel_view
	if not on and not _pv_was:
		return
	_pv_was = on
	var px: float = CFG.pixel_view_px
	var vert: float = CFG.hero_sprites_vertical
	# герой: оружие, щит… (и кубики тела, если не спрайты)
	if tp_root != null and is_instance_valid(tp_root):
		for ch in tp_root.get_children():
			var is_body := ch.name == "Model"
			var want := on and CFG.pixel_view_gear and not is_body and ch.name != "Umbrella"   # тело героя — своими картинками (hero_sprites); зонтик всегда объёмный
			if want:
				PixelView.apply(ch, px, vert)
			else:
				PixelView.revert(ch)
	for e: Dictionary in enemies:
		var m: Variant = e.get("m3d")
		if m == null or not is_instance_valid(m):
			continue
		if on and CFG.pixel_view_mobs:
			PixelView.apply(m, px, vert, String(e.get("kind", "")))
		else:
			PixelView.revert(m)
	for s: Sprite3D in _vs_list:
		if not is_instance_valid(s):
			continue
		var vx := s.get_node_or_null("Vox")
		if vx == null:
			continue
		if on and CFG.pixel_view_things:
			PixelView.apply(s, px, vert, _vs_name(s.texture) if s.texture != null else "")
		else:
			PixelView.revert(s)
	for n: Dictionary in village_npcs + _people_live:
		var nd: Variant = n.get("node")
		if nd == null or not is_instance_valid(nd):
			continue
		if on and CFG.pixel_view_npcs:
			PixelView.apply(nd, px, vert, "npc")
		else:
			PixelView.revert(nd)
	var mn: Variant = get("mount_node")
	if mn != null and is_instance_valid(mn):
		if on and CFG.pixel_view_npcs:
			PixelView.apply(mn, px, vert, "mount")
		else:
			PixelView.revert(mn)
	for hs: Variant in [_hand_weapon, _hand_shield]:
		if hs != null and is_instance_valid(hs):
			if on and CFG.pixel_view_gear:
				PixelView.apply(hs, px, vert)
			else:
				PixelView.revert(hs)

