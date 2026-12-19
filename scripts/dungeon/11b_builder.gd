extends "res://scripts/dungeon/11_combat.gd"
# ГЛУБИНЫ · подземелье · СТРОИТЕЛЬНЫЙ ЖЕЗЛ (game_config → «Строительный жезл»)
# Цепочка файлов: 01_data → 02_api → … → 11_combat → 11b_builder → 12_run → … → dungeon.gd.
#
# Жезл всегда лежит в хотбаре (слот 6), выбросить и продать его нельзя. Запас не ограничен.
# Кубики — того же размера и цвета, что стены (в воксельном виде — look_voxel и цвет биома, тот же материал).
# Левая кнопка (держать):
#   • смотришь в стену, пол или потолок — из этой точки к тебе растёт «червь», труба толщиной builder_radius;
#     смотришь в пустоту — труба растёт от тебя вперёд, до builder_reach. Голова трубы всегда на линии прицела:
#     поворачиваешь взгляд — труба гнётся в любую сторону (вверх, вбок, вниз, через пропасть). Скорость builder_speed;
#   • смотришь круто вниз — под ногами растёт столб и поднимает тебя вверх.
# Правая кнопка (держать) — стирает поставленное шаром builder_radius, а если там камень — выкапывает его.
# Коллизия — столбики из кубиков, по кускам 4×4 м: стоять на построенном можно, враги ходят по карте клеток.

const BLD_CH := 16                 # кубиков в куске по каждой оси

var bld_vox := {}                  # Vector3i → Color
var bld_chunks := {}               # Vector3i куска → {"body", "mesh", "keys": {}}
var bld_dirty := {}                # куски, которые надо пересобрать
var bld_ghost: MeshInstance3D
var bld_mat: ShaderMaterial
var bld_t := 0.0
var bld_head := Vector3.ZERO
var bld_growing := false
var bld_dist := 2.5                # на каком расстоянии от глаз голова трубы
var bld_out := true                # труба растёт от героя (true) или к герою (false)
var bld_was_down := false
var bld_warn_t := 0.0
var bld_theme_cache := {}

func _make_builder() -> Dictionary:
	return {"slot": "weapon", "type": "builder", "name": "Строительный жезл", "icon": "wand", "rarity": 0, "value": 0,
		"keep": true, "ov": {"O": Color(0.45, 1.0, 0.75), "L": Color(0.9, 1.0, 0.95)}}

func _bld_active() -> bool:
	return CFG.builder and String(_weapon().get("type", "")) == "builder"

func _bld_vs() -> float:
	return CFG.look_voxel if CFG.voxel_look else CFG.builder_block

func _bld_reset() -> void:
	bld_vox.clear()
	bld_chunks.clear()
	bld_dirty.clear()
	bld_theme_cache.clear()
	bld_ghost = null
	bld_growing = false
	bld_left = 0

func _bld_material() -> Material:
	if CFG.voxel_look and _lk_mat != null:
		return _lk_mat   # тот же материал, что у стен: та же текстура по миру
	if bld_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
void fragment() {
	vec3 c = COLOR.rgb;
	ALBEDO = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	ROUGHNESS = 0.9;
}
"""
		bld_mat = ShaderMaterial.new()
		bld_mat.shader = sh
	return bld_mat

# луч из глаз по прицелу; world_only — не замечать уже построенное (чтобы голова трубы не цеплялась за саму трубу)
func _bld_ray(reach: float, world_only := false) -> Dictionary:
	var dir := -cam.global_transform.basis.z
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * reach)
	var ex: Array[RID] = [player.get_rid()]
	if world_only:
		for ch: Dictionary in bld_chunks.values():
			if ch.has("body") and is_instance_valid(ch["body"]):
				ex.append((ch["body"] as StaticBody3D).get_rid())
	q.exclude = ex
	return player.get_world_3d().direct_space_state.intersect_ray(q)

func _bld_key(p: Vector3) -> Vector3i:
	var vs := _bld_vs()
	return Vector3i(floori(p.x / vs), floori(p.y / vs), floori(p.z / vs))

func _bld_center(k: Vector3i) -> Vector3:
	return (Vector3(k) + Vector3.ONE * 0.5) * _bld_vs()

func _bld_chunk_of(k: Vector3i) -> Vector3i:
	return Vector3i(floori(float(k.x) / BLD_CH), floori(float(k.y) / BLD_CH), floori(float(k.z) / BLD_CH))

func _bld_in_player(c: Vector3, pad := 0.0) -> bool:
	var p := player.global_position
	var r := 0.36 + _bld_vs() * 0.5 + pad
	var h := _bld_vs() * 0.5
	return Vector2(c.x - p.x, c.z - p.z).length() < r and c.y + h > p.y - 0.9 + 0.02 and c.y - h < p.y + 0.9

# цвет кубика — как у стены в этом месте (биом яруса)
func _bld_color(c: Vector3) -> Color:
	var cell := _cell_of(c)
	if not bld_theme_cache.has(cell):
		var th := _theme_at(cell)
		var cave := _inb(cell.x, cell.y) and _is_cave(cell.x, cell.y)
		bld_theme_cache[cell] = th["cave"] if cave else th["wall"]
	return bld_theme_cache[cell]

func _bld_set(k: Vector3i, on: bool) -> bool:
	if on == bld_vox.has(k):
		return false
	var ck := _bld_chunk_of(k)
	if on:
		if bld_vox.size() >= CFG.builder_max:
			return false
		var c := _bld_center(k)
		var base := _bld_color(c)
		var v := 1.0 + (float(absi(hash(k)) % 100) / 100.0 - 0.5) * 0.14
		bld_vox[k] = Color(base.r * v, base.g * v, base.b * v)
		if not bld_chunks.has(ck):
			bld_chunks[ck] = {"keys": {}}
		(bld_chunks[ck]["keys"] as Dictionary)[k] = true
	else:
		bld_vox.erase(k)
		(bld_chunks[ck]["keys"] as Dictionary).erase(k)
	bld_dirty[ck] = true
	# грань у соседнего куска могла открыться или закрыться
	for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var nk := _bld_chunk_of(k + d)
		if nk != ck and bld_chunks.has(nk):
			bld_dirty[nk] = true
	return true

func _bld_ball(center: Vector3, r: float, on: bool) -> int:
	var vs := _bld_vs()
	var n := 0
	var k0 := _bld_key(center - Vector3.ONE * r)
	var k1 := _bld_key(center + Vector3.ONE * r)
	for z in range(k0.z, k1.z + 1):
		for y in range(k0.y, k1.y + 1):
			for x in range(k0.x, k1.x + 1):
				var k := Vector3i(x, y, z)
				var c := _bld_center(k)
				if c.distance_to(center) > r + vs * 0.3:
					continue
				if on and _bld_in_player(c):
					continue
				if _bld_set(k, on):
					n += 1
	return n

func _bld_update(delta: float) -> void:
	bld_warn_t = maxf(0.0, bld_warn_t - delta)
	var active := _bld_active() and scr == "play"
	if bld_ghost != null and is_instance_valid(bld_ghost):
		bld_ghost.visible = false
	if not active:
		bld_growing = false
		_bld_flush()
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var lmb := captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var rmb := captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var steep := head.rotation.x < deg_to_rad(-55.0)
	if not lmb:
		bld_growing = false
	bld_t = maxf(0.0, bld_t - delta)
	if lmb and bld_t <= 0.0:
		bld_t = CFG.builder_rate
		if steep:
			_bld_lift()
		else:
			_bld_worm()
	elif rmb and bld_t <= 0.0:
		bld_t = CFG.builder_rate * 2.0
		_bld_erase()
	_bld_flush()

# столб под ногами: подставляем слой под стопу, поднимаем героя на кубик и сразу подставляем следующий
# (иначе физика за кадр вернёт его вниз)
func _bld_support() -> void:
	var vs := _bld_vs()
	var p := player.global_position
	var layer := floori((p.y - 0.9 + 0.02) / vs) - 1
	var r := maxf(CFG.builder_radius, 0.45)
	var k0 := _bld_key(p - Vector3(r, 0, r))
	var k1 := _bld_key(p + Vector3(r, 0, r))
	for z in range(k0.z, k1.z + 1):
		for x in range(k0.x, k1.x + 1):
			var k := Vector3i(x, layer, z)
			var c := _bld_center(k)
			if Vector2(c.x - p.x, c.z - p.z).length() <= r and c.y > _fh(_cell_of(c)) - 0.01:
				_bld_set(k, true)

func _bld_lift() -> void:
	var vs := _bld_vs()
	_bld_support()
	var p := player.global_position
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.UP * (0.9 + vs + 0.05))
	q.exclude = [player.get_rid()]
	var pc := _cell_of(p)
	var roof := ceil_h[_idx(pc.x, pc.y)] if _inb(pc.x, pc.y) else -INF
	if _tile(pc) == ROCK or p.y + 0.9 + vs > roof - 0.05 or not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		if bld_warn_t <= 0.0:
			_say("Выше некуда — потолок", 1.2)
			bld_warn_t = 1.5
		return
	player.global_position.y += vs
	vel_y = maxf(vel_y, 0.0)
	fall_peak = player.global_position.y
	_bld_support()

# червь: голова трубы всегда на линии прицела, на расстоянии bld_dist от глаз; поворачиваешь взгляд — труба гнётся
# куда угодно (вверх, вбок, вниз). Начал на стене/полу/потолке — труба растёт из неё к тебе (bld_dist убывает до 1.8 м);
# начал в пустоту — растёт от тебя вперёд (bld_dist растёт до builder_reach). В камень голова не уходит.
func _bld_worm() -> void:
	var r: float = CFG.builder_radius
	var dir := -cam.global_transform.basis.z
	var eye := cam.global_position
	var step: float = CFG.builder_speed * CFG.builder_rate
	if not bld_growing:
		bld_growing = true
		var hit := _bld_ray(CFG.builder_reach)
		if not hit.is_empty():
			bld_head = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * r * 0.5
			bld_dist = maxf(1.8, eye.distance_to(bld_head))
			bld_out = false
		else:
			bld_dist = 2.5
			bld_head = eye + dir * bld_dist
			bld_out = true
	else:
		if bld_out:
			bld_dist = minf(CFG.builder_reach, bld_dist + step)
		else:
			bld_dist = maxf(1.8, bld_dist - step)
	var tgt := eye + dir * bld_dist
	var wall := _bld_ray(bld_dist + r, true)
	if not wall.is_empty():
		tgt = (wall["position"] as Vector3) + (wall["normal"] as Vector3) * r * 0.5
	# от старой головы к новой — шарами через полрадиуса, чтобы труба была сплошной при резком повороте
	var from := bld_head
	var dist := from.distance_to(tgt)
	var n := clampi(ceili(dist / maxf(r * 0.5, 0.05)), 1, 24)
	var placed := 0
	for i in range(1, n + 1):
		bld_head = from.lerp(tgt, float(i) / float(n))
		placed += _bld_ball(bld_head, r, true)
	if placed == 0 and bld_vox.size() >= CFG.builder_max and bld_warn_t <= 0.0:
		_say("Слишком много кубиков на этаже — сотри лишнее правой кнопкой", 2.0)
		bld_warn_t = 2.0

func _bld_erase() -> void:
	var hit := _bld_ray(CFG.builder_reach)
	if hit.is_empty():
		return
	var pos := hit["position"] as Vector3
	var removed := _bld_ball(pos - (hit["normal"] as Vector3) * 0.05, CFG.builder_radius + _bld_vs(), false)
	if removed > 0:
		_burst(pos, Color(0.7, 0.7, 0.7), 4, 1.5)
		return
	_dig(pos - (hit["normal"] as Vector3) * 0.1, CFG.builder_dig_radius)

# пересборка изменённых кусков: грани между кубиками не рисуются, коллизия — столбики
func _bld_flush() -> void:
	if bld_dirty.is_empty():
		return
	for ck: Vector3i in bld_dirty.keys():
		_bld_rebuild_chunk(ck)
	bld_dirty.clear()

func _bld_rebuild_chunk(ck: Vector3i) -> void:
	var ch: Dictionary = bld_chunks.get(ck, {})
	if ch.is_empty():
		return
	var keys: Dictionary = ch["keys"]
	if not ch.has("body") or not is_instance_valid(ch["body"]):
		var b := StaticBody3D.new()
		world_root.add_child(b)
		var mi := MeshInstance3D.new()
		world_root.add_child(mi)
		ch["body"] = b
		ch["mesh"] = mi
	var body: StaticBody3D = ch["body"]
	var mesh_i: MeshInstance3D = ch["mesh"]
	for cs in body.get_children():
		cs.queue_free()
	var vs := _bld_vs()
	var h := vs * 0.5
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var cl := PackedColorArray()
	var ix := PackedInt32Array()
	var cols := {}
	for k: Vector3i in keys:
		var col: Color = bld_vox[k]
		var c := _bld_center(k)
		var ckey := Vector2i(k.x, k.z)
		if not cols.has(ckey):
			cols[ckey] = []
		(cols[ckey] as Array).append(k.y)
		for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			if bld_vox.has(k + d):
				continue
			var n := Vector3(d)
			var a := n.cross(Vector3.UP if absf(n.y) < 0.5 else Vector3.RIGHT).normalized()
			var bb := n.cross(a)
			var p0 := c + n * h - a * h - bb * h
			var p1 := c + n * h + a * h - bb * h
			var p2 := c + n * h + a * h + bb * h
			var p3 := c + n * h - a * h + bb * h
			if (p1 - p0).cross(p2 - p0).dot(n) > 0.0:
				var t := p1
				p1 = p3
				p3 = t
			var fc := col.darkened(0.3) if d.y == -1 else (col if d.y == 1 else col.darkened(0.1))
			var base := v.size()
			v.append_array([p0, p1, p2, p3])
			nm.append_array([n, n, n, n])
			cl.append_array([fc, fc, fc, fc])
			ix.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	# коллизия: в каждом столбике — непрерывные отрезки одной коробкой
	for ckey: Vector2i in cols:
		var ys: Array = cols[ckey]
		ys.sort()
		var s0: int = ys[0]
		var prev: int = ys[0]
		for j in range(1, ys.size() + 1):
			var y: int = ys[j] if j < ys.size() else 999999
			if y == prev + 1:
				prev = y
				continue
			var box := BoxShape3D.new()
			box.size = Vector3(vs, float(prev - s0 + 1) * vs, vs)
			var cs2 := CollisionShape3D.new()
			cs2.shape = box
			cs2.position = Vector3((float(ckey.x) + 0.5) * vs, (float(s0 + prev + 1) * 0.5) * vs, (float(ckey.y) + 0.5) * vs)
			body.add_child(cs2)
			s0 = y
			prev = y
	if v.is_empty():
		mesh_i.mesh = null
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_COLOR] = cl
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, _bld_material())
	mesh_i.mesh = mesh
