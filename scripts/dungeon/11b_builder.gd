extends "res://scripts/dungeon/11_combat.gd"
# ГЛУБИНЫ · подземелье · СТРОИТЕЛЬНЫЙ ЖЕЗЛ (game_config → «Строительный жезл»)
# Цепочка файлов: 01_data → 02_api → … → 11_combat → 11b_builder → 12_run → … → dungeon.gd.
#
# Жезл всегда лежит в хотбаре (слот 6), выбросить и продать его нельзя.
# Левая кнопка (держать) — ставит кубики builder_block: к поверхности, куда смотришь; если смотришь в пустоту —
# в воздух перед собой (так строится мост над пропастью); если смотришь круто вниз — под ноги (столб, мост на ходу).
# Правая кнопка (держать) — убирает поставленный кубик (он возвращается в запас) или выкапывает стену.
# Кубики — свои: у них коллизия по кубику (StaticBody с коробками), на карту клеток они не влияют.
# Запас — builder_blocks на этаж; убранные кубики возвращаются.

var bld_blocks := {}            # Vector3i → Color
var bld_shapes := {}            # Vector3i → CollisionShape3D
var bld_body: StaticBody3D
var bld_mesh: MeshInstance3D
var bld_ghost: MeshInstance3D
var bld_box: BoxShape3D
var bld_mat: ShaderMaterial
var bld_t := 0.0
var bld_dirty := false
var bld_warn_t := 0.0

func _make_builder() -> Dictionary:
	return {"slot": "weapon", "type": "builder", "name": "Строительный жезл", "icon": "wand", "rarity": 0, "value": 0,
		"keep": true, "ov": {"O": Color(0.45, 1.0, 0.75), "L": Color(0.9, 1.0, 0.95)}}

func _bld_active() -> bool:
	return CFG.builder and String(_weapon().get("type", "")) == "builder"

func _bld_reset() -> void:
	bld_blocks.clear()
	bld_shapes.clear()
	bld_body = null
	bld_mesh = null
	bld_ghost = null
	bld_left = CFG.builder_blocks
	bld_dirty = false

func _bld_nodes() -> void:
	if bld_body != null and is_instance_valid(bld_body):
		return
	bld_body = StaticBody3D.new()
	world_root.add_child(bld_body)
	bld_mesh = MeshInstance3D.new()
	world_root.add_child(bld_mesh)
	bld_box = BoxShape3D.new()
	bld_box.size = Vector3.ONE * CFG.builder_block
	if bld_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
uniform float cell = 2.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	vec3 c = COLOR.rgb;
	vec3 lin = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	// тёмная кромка по краям кубика — видно, из чего собран мост
	vec3 f = abs(fract(lp * cell + 0.5) - 0.5);
	float e = max(max(min(f.x, f.y), min(f.y, f.z)), min(f.x, f.z));
	ALBEDO = lin * (e > 0.42 ? 0.6 : 1.0);
	ROUGHNESS = 0.85;
}
"""
		bld_mat = ShaderMaterial.new()
		bld_mat.shader = sh
	bld_mat.set_shader_parameter("cell", 1.0 / CFG.builder_block)
	bld_mesh.material_override = bld_mat
	bld_ghost = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * CFG.builder_block * 1.02
	bld_ghost.mesh = bm
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.5, 1.0, 0.8, 0.22)
	gm.no_depth_test = true
	bld_ghost.material_override = gm
	bld_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bld_ghost.visible = false
	world_root.add_child(bld_ghost)

func _bld_ray(reach: float) -> Dictionary:
	var dir := -cam.global_transform.basis.z
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * reach)
	q.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_ray(q)

func _bld_key(p: Vector3) -> Vector3i:
	var bs: float = CFG.builder_block
	return Vector3i(floori(p.x / bs), floori(p.y / bs), floori(p.z / bs))

func _bld_center(k: Vector3i) -> Vector3:
	var bs: float = CFG.builder_block
	return (Vector3(k) + Vector3.ONE * 0.5) * bs

# куда встанет кубик: к поверхности / в воздух перед собой / под ноги
func _bld_target() -> Vector3i:
	var bs: float = CFG.builder_block
	var hit := _bld_ray(CFG.builder_reach)
	var dir := -cam.global_transform.basis.z
	if head.rotation.x < deg_to_rad(-55.0) and (hit.is_empty() or cam.global_position.distance_to(hit["position"]) > 2.6):
		var feet := player.global_position - Vector3(0, 0.9 + bs * 0.5, 0)
		return _bld_key(feet + _look_flat() * bs * 0.6)
	if not hit.is_empty():
		return _bld_key((hit["position"] as Vector3) + (hit["normal"] as Vector3) * bs * 0.5)
	return _bld_key(cam.global_position + dir * minf(CFG.builder_reach, 3.0))

func _bld_overlaps_player(k: Vector3i) -> bool:
	var bs: float = CFG.builder_block
	var c := _bld_center(k)
	var p := player.global_position
	var r := 0.36 + bs * 0.5
	return absf(c.x - p.x) < r and absf(c.z - p.z) < r and c.y + bs * 0.5 > p.y - 0.9 and c.y - bs * 0.5 < p.y + 0.9

func _bld_update(delta: float) -> void:
	bld_warn_t = maxf(0.0, bld_warn_t - delta)
	var active := _bld_active() and scr == "play"
	if bld_ghost != null and is_instance_valid(bld_ghost):
		bld_ghost.visible = false
	if not active:
		return
	_bld_nodes()
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var tk := _bld_target()
	if not bld_blocks.has(tk) and not _bld_overlaps_player(tk):
		bld_ghost.visible = true
		bld_ghost.global_position = _bld_center(tk)
	bld_t = maxf(0.0, bld_t - delta)
	if captured and bld_t <= 0.0:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_bld_place(tk)
			bld_t = CFG.builder_rate
		elif Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_bld_remove()
			bld_t = CFG.builder_rate * 1.6
	if bld_dirty:
		bld_dirty = false
		_bld_rebuild()

func _bld_place(k: Vector3i) -> void:
	if bld_blocks.has(k) or _bld_overlaps_player(k):
		return
	if bld_left <= 0:
		if bld_warn_t <= 0.0:
			_say("Кубики кончились: правая кнопка забирает поставленные обратно", 2.0)
			bld_warn_t = 2.0
		return
	var base: Color = (_theme_at(_cell_of(_bld_center(k)))["wall"] as Color).lightened(0.25)
	var v := 1.0 + (float(absi(hash(k)) % 100) / 100.0 - 0.5) * 0.16
	bld_blocks[k] = Color(base.r * v, base.g * v, base.b * v)
	var cs := CollisionShape3D.new()
	cs.shape = bld_box
	cs.position = _bld_center(k)
	bld_body.add_child(cs)
	bld_shapes[k] = cs
	bld_left -= 1
	bld_dirty = true

func _bld_remove() -> void:
	var bs: float = CFG.builder_block
	var hit := _bld_ray(CFG.builder_reach)
	if hit.is_empty():
		return
	if hit["collider"] == bld_body:
		# попадание на ребре может дать соседнюю ячейку — берём ближайший существующий кубик
		var inside := (hit["position"] as Vector3) - (hit["normal"] as Vector3) * bs * 0.5
		var k0 := _bld_key(inside)
		var k := k0
		var bd := INF
		for dz in range(-1, 2):
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var kk := k0 + Vector3i(dx, dy, dz)
					if bld_blocks.has(kk) and _bld_center(kk).distance_to(inside) < bd:
						bd = _bld_center(kk).distance_to(inside)
						k = kk
		if bld_blocks.has(k):
			bld_blocks.erase(k)
			(bld_shapes[k] as Node).queue_free()
			bld_shapes.erase(k)
			bld_left += 1
			bld_dirty = true
			_burst(_bld_center(k), Color(0.6, 1.0, 0.8), 4, 1.5)
		return
	# стена или пол — копаем, как ударом, только аккуратнее
	_dig((hit["position"] as Vector3) - (hit["normal"] as Vector3) * 0.1, CFG.builder_dig_radius)

func _bld_rebuild() -> void:
	var bs: float = CFG.builder_block
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var cl := PackedColorArray()
	var ix := PackedInt32Array()
	var dirs := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	for k: Vector3i in bld_blocks:
		var col: Color = bld_blocks[k]
		var c := _bld_center(k)
		for d: Vector3i in dirs:
			if bld_blocks.has(k + d):
				continue
			var n := Vector3(d)
			var a := n.cross(Vector3.UP if absf(n.y) < 0.5 else Vector3.RIGHT).normalized()
			var b := n.cross(a)
			var h := bs * 0.5
			var p0 := c + n * h - a * h - b * h
			var p1 := c + n * h + a * h - b * h
			var p2 := c + n * h + a * h + b * h
			var p3 := c + n * h - a * h + b * h
			if (p1 - p0).cross(p2 - p0).dot(n) > 0.0:
				var t := p1
				p1 = p3
				p3 = t
			var fc := col.darkened(0.25) if d.y == -1 else (col.lightened(0.06) if d.y == 1 else col)
			var base := v.size()
			v.append_array([p0, p1, p2, p3])
			nm.append_array([n, n, n, n])
			cl.append_array([fc, fc, fc, fc])
			ix.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	if v.is_empty():
		bld_mesh.mesh = null
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_COLOR] = cl
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	bld_mesh.mesh = mesh
