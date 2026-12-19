extends "res://scripts/dungeon/13_hud.gd"
# ГЛУБИНЫ · подземелье · ВОКСЕЛЬНЫЕ МОБЫ И ПРЕДМЕТЫ (game_config → «Воксельный вид» → voxel_sprites)
# Цепочка файлов: 01_data → 02_api → … → 13_hud → 13b_voxel_sprites → dungeon.gd (каждый расширяет предыдущий).
#
# Каждая картинка-спрайт в мире (враги, предметы, бочки, сундуки, факелы) становится объёмной:
# непрозрачный пиксель — кубик толщиной voxel_sprite_depth пикселей, как предметы в Minecraft.
# Сам Sprite3D остаётся (вся логика — вспышки, анимации, смерть — работает с ним), его просто не видно:
# сетка из кубиков — его дочерний узел, она берёт его картинку, цвет (modulate) и видимость и
# поворачивается к игроку вокруг вертикали. Галочку можно снять — вернутся плоские пиксельные спрайты.
# Своя картинка в sprites/<имя>.png или в сцене врага тоже превращается в кубики.

var _vs_list: Array[Sprite3D] = []
var _vs_mesh_cache := {}      # текстура → ArrayMesh
var _vs_mat_lit: ShaderMaterial
var _vs_mat_flat: ShaderMaterial
var _vs_hooked := false
var _vs_tex := {}          # id спрайта → картинка, по которой построена сетка

func _vs_hook() -> void:
	if _vs_hooked or not CFG.voxel_sprites:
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
	if s.billboard == BaseMaterial3D.BILLBOARD_DISABLED:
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
instance uniform vec4 mod : source_color = vec4(1.0);
void fragment() {
	vec3 c = COLOR.rgb;
	ALBEDO = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045))) * mod.rgb;
	ALPHA = mod.a;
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

# сетка из кубиков по картинке: центр — середина картинки, 1 единица = 1 пиксель
func _vs_mesh(tex: Texture2D) -> ArrayMesh:
	var key := tex.get_rid()
	if _vs_mesh_cache.has(key):
		return _vs_mesh_cache[key]
	var img := tex.get_image()
	if img == null:
		_vs_mesh_cache[key] = null
		return null
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	var dz := float(CFG.voxel_sprite_depth) * 0.5
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var cl := PackedColorArray()
	var ix := PackedInt32Array()
	var solid := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < w and y < h and img.get_pixel(x, y).a > 0.5
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
		if (b - a).cross(c - a).dot(n) > 0.0:
			var t := b
			b = d
			d = t
		var base := v.size()
		v.append_array([a, b, c, d])
		nm.append_array([n, n, n, n])
		cl.append_array([col, col, col, col])
		ix.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	for y in h:
		for x in w:
			if not solid.call(x, y):
				continue
			var col := img.get_pixel(x, y)
			col.a = 1.0
			var x0 := float(x) - float(w) * 0.5
			var x1 := x0 + 1.0
			var y1 := float(h) * 0.5 - float(y)
			var y0 := y1 - 1.0
			quad.call(Vector3(x0, y0, dz), Vector3(x1, y0, dz), Vector3(x1, y1, dz), Vector3(x0, y1, dz), Vector3.BACK, col)
			quad.call(Vector3(x0, y0, -dz), Vector3(x0, y1, -dz), Vector3(x1, y1, -dz), Vector3(x1, y0, -dz), Vector3.FORWARD, col.darkened(0.1))
			var side := col.darkened(0.25)
			if not solid.call(x - 1, y):
				quad.call(Vector3(x0, y0, -dz), Vector3(x0, y0, dz), Vector3(x0, y1, dz), Vector3(x0, y1, -dz), Vector3.LEFT, side)
			if not solid.call(x + 1, y):
				quad.call(Vector3(x1, y0, -dz), Vector3(x1, y1, -dz), Vector3(x1, y1, dz), Vector3(x1, y0, dz), Vector3.RIGHT, side)
			if not solid.call(x, y - 1):
				quad.call(Vector3(x0, y1, -dz), Vector3(x0, y1, dz), Vector3(x1, y1, dz), Vector3(x1, y1, -dz), Vector3.UP, col.lightened(0.08))
			if not solid.call(x, y + 1):
				quad.call(Vector3(x0, y0, -dz), Vector3(x1, y0, -dz), Vector3(x1, y0, dz), Vector3(x0, y0, dz), Vector3.DOWN, col.darkened(0.4))
	if v.is_empty():
		_vs_mesh_cache[key] = null
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_COLOR] = cl
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_vs_mesh_cache[key] = mesh
	return mesh

func _vs_update() -> void:
	if not CFG.voxel_sprites or _vs_list.is_empty() or cam == null:
		return
	var cp := cam.global_position
	if _vs_tex.size() > _vs_list.size() * 2 + 200:
		_vs_tex.clear()   # записи об удалённых спрайтах; сетки пересоберутся из кэша
	var i := 0
	while i < _vs_list.size():
		var s := _vs_list[i]
		if not is_instance_valid(s) or not s.is_inside_tree():
			_vs_list.remove_at(i)
			continue
		i += 1
		var mi := s.get_node_or_null("Vox") as MeshInstance3D
		if mi == null:
			mi = MeshInstance3D.new()
			mi.name = "Vox"
			s.add_child(mi)
			s.layers = 0   # плоскую картинку не рисуем, логика спрайта остаётся
			_vs_tex.erase(s.get_instance_id())
		var tex := s.texture
		var sid := s.get_instance_id()
		if not _vs_tex.has(sid) or _vs_tex[sid] != tex:
			_vs_tex[sid] = tex
			mi.mesh = _vs_mesh(tex) if tex != null else null
			mi.material_override = _vs_material(s.shaded)
		mi.set_instance_shader_parameter("mod", s.modulate)
		# размер пикселя и смещение — как у спрайта; поворот к игроку вокруг вертикали
		var sc := s.pixel_size
		var to := cp - s.global_position
		var yaw := atan2(to.x, to.z)
		if not s.shaded:
			# светящиеся вещи на полу (предметы, реликвии, золото) медленно крутятся — видно, что они объёмные
			yaw = float(Time.get_ticks_msec()) * 0.0015 + float(sid % 97)
		var gb := s.global_basis
		var up_scale := gb.get_scale()
		mi.global_transform = Transform3D(Basis(Vector3.UP, yaw).scaled(up_scale * sc), s.global_position + gb * Vector3(s.offset.x, s.offset.y, 0.0) * sc)
