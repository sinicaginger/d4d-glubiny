extends "res://scripts/dungeon/07_map_gen.gd"
# ГЛУБИНЫ · подземелье · РАЗРУШАЕМЫЕ СТЕНЫ ИЗ ВОКСЕЛЕЙ
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).
#
# Пока стену не трогали, она рисуется обычными гранями (быстро). Первый удар превращает клетку стены
# в набор вокселей (по умолчанию 0.5 м: 4×4 в ширину и до потолка в высоту). Оружие, пинок и взрывы
# выбивают воксели шаром; когда выбита большая часть нижних слоёв — клетка становится проходом.
# Настройки — группа «Разрушаемые стены» в res://config/game_config.tres.

func _vn() -> int:
	return maxi(1, int(round(CELL / CFG.voxel_size)))

func _vs() -> float:
	return CELL / float(_vn())

# превратить клетку стены в воксели (все заполнены)
func _voxelize(c: Vector2i) -> bool:
	if vox_cells.has(c):
		return true
	if not _inb(c.x, c.y) or _tile(c) != ROCK:
		return false
	var h := 2.0
	for d: Vector2i in N8:
		var nc := c + d
		if _open(nc):
			h = maxf(h, ceil_h[_idx(nc.x, nc.y)])
	var n := _vn()
	var layers := int(ceil((h - VOX_BASE) / _vs()))
	var arr := PackedByteArray()
	arr.resize(n * n * layers)
	arr.fill(1)
	vox_cells[c] = arr
	vox_layers[c] = layers
	return true

func _vget(c: Vector2i, i: int, j: int, k: int) -> bool:
	var n := _vn()
	if k < 0:
		return true
	# соседняя клетка
	if i < 0 or j < 0 or i >= n or j >= n:
		var dc := Vector2i(floori(float(i) / n), floori(float(j) / n))
		var nc := c + dc
		var t := _tile(nc)
		if t == ROCK:
			if not vox_cells.has(nc):
				return true
			return _vget(nc, posmod(i, n), posmod(j, n), k)
		# открытая клетка: пусто между дном и потолком, остальное — камень
		var wy := VOX_BASE + float(k) * _vs()
		return wy >= ceil_h[_idx(nc.x, nc.y)] - 0.001 or wy + _vs() <= _bottom(nc) + 0.001
	var layers: int = vox_layers[c]
	if k >= layers:
		return true
	return (vox_cells[c] as PackedByteArray)[(k * n + j) * n + i] == 1

const _VDIRS: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]

func _emit_voxels(st: SurfaceTool, c: Vector2i, wcol: Color, ccol: Color) -> void:
	var n := _vn()
	var vs := _vs()
	var layers: int = vox_layers[c]
	var arr: PackedByteArray = vox_cells[c]
	var cavey := false
	for d: Vector2i in N4:
		var nc := c + d
		if _open(nc) and _is_cave(nc.x, nc.y):
			cavey = true
	var base := ccol if cavey else wcol
	var x0 := float(c.x) * CELL
	var z0 := float(c.y) * CELL
	for k in layers:
		for j in n:
			for i in n:
				if arr[(k * n + j) * n + i] == 0:
					continue
				var col := _shade(base, c.x * n + i, c.y * n + j, k, 0.3)
				var p0 := Vector3(x0 + float(i) * vs, VOX_BASE + float(k) * vs, z0 + float(j) * vs)
				var p1 := p0 + Vector3(vs, vs, vs)
				for dv: Vector3i in _VDIRS:
					# вокселю нужна грань с этой стороны, только если сосед пуст (y: dv.y — слой, z: dv.z — j)
					if _vget(c, i + dv.x, j + dv.z, k + dv.y):
						continue
					var nrm := Vector3(dv.x, dv.y, dv.z)
					var shade := col.darkened(0.12) if dv.y == 0 and (dv.x + dv.z) < 0 else col
					if dv.x == 1:
						_quad(st, Vector3(p1.x, p0.y, p0.z), Vector3(p1.x, p0.y, p1.z), Vector3(p1.x, p1.y, p1.z), Vector3(p1.x, p1.y, p0.z), nrm, shade)
					elif dv.x == -1:
						_quad(st, Vector3(p0.x, p0.y, p0.z), Vector3(p0.x, p0.y, p1.z), Vector3(p0.x, p1.y, p1.z), Vector3(p0.x, p1.y, p0.z), nrm, shade)
					elif dv.z == 1:
						_quad(st, Vector3(p0.x, p0.y, p1.z), Vector3(p1.x, p0.y, p1.z), Vector3(p1.x, p1.y, p1.z), Vector3(p0.x, p1.y, p1.z), nrm, shade)
					elif dv.z == -1:
						_quad(st, Vector3(p0.x, p0.y, p0.z), Vector3(p1.x, p0.y, p0.z), Vector3(p1.x, p1.y, p0.z), Vector3(p0.x, p1.y, p0.z), nrm, shade)
					elif dv.y == 1:
						_quad(st, Vector3(p0.x, p1.y, p0.z), Vector3(p1.x, p1.y, p0.z), Vector3(p1.x, p1.y, p1.z), Vector3(p0.x, p1.y, p1.z), nrm, shade)
					else:
						_quad(st, Vector3(p0.x, p0.y, p0.z), Vector3(p1.x, p0.y, p0.z), Vector3(p1.x, p0.y, p1.z), Vector3(p0.x, p0.y, p1.z), nrm, shade.darkened(0.3))

# есть ли камень в точке (с учётом выбитых вокселей)
func _solid_at(p: Vector3) -> bool:
	var c := _cell_of(p)
	if _tile(c) != ROCK:
		return p.y >= ceil_h[_idx(clampi(c.x, 0, MAP_W - 1), clampi(c.y, 0, MAP_H - 1))] or p.y < _bottom(c)
	if not vox_cells.has(c):
		return true
	var n := _vn()
	var vs := _vs()
	var i := clampi(int((p.x - float(c.x) * CELL) / vs), 0, n - 1)
	var j := clampi(int((p.z - float(c.y) * CELL) / vs), 0, n - 1)
	var k := floori((p.y - VOX_BASE) / vs)
	return _vget(c, i, j, k)

# луч до первого камня; Vector3.INF — не попали
func _ray_solid(from: Vector3, dir: Vector3, max_dist: float) -> Vector3:
	var d := 0.0
	dir = dir.normalized()
	while d <= max_dist:
		var p := from + dir * d
		if _solid_at(p):
			return p
		d += 0.08
	return Vector3.INF

# выбить воксели шаром; true — что-то выбили
func _dig(pos: Vector3, radius: float) -> bool:
	if not CFG.destructible_walls:
		return false
	var n := _vn()
	var vs := _vs()
	var c0 := _cell_of(pos)
	var r := int(ceil(radius / CELL)) + 1
	var changed: Array[Vector2i] = []
	var opened := false
	var removed := 0
	var dcol: Color = theme.get("wall", Color(0.4, 0.4, 0.4))
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := c0 + Vector2i(dx, dy)
			if _tile(c) != ROCK or not _inb(c.x, c.y):
				continue
			# ближайшая точка клетки к центру взрыва
			var cp := Vector3(clampf(pos.x, float(c.x) * CELL, float(c.x + 1) * CELL), pos.y, clampf(pos.z, float(c.y) * CELL, float(c.y + 1) * CELL))
			if Vector2(cp.x - pos.x, cp.z - pos.z).length() > radius:
				continue
			_voxelize(c)
			var arr: PackedByteArray = vox_cells[c]
			var layers: int = vox_layers[c]
			var hit := 0
			for k in layers:
				for j in n:
					for i in n:
						var idx := (k * n + j) * n + i
						if arr[idx] == 0:
							continue
						var vc := Vector3(float(c.x) * CELL + (float(i) + 0.5) * vs, VOX_BASE + (float(k) + 0.5) * vs, float(c.y) * CELL + (float(j) + 0.5) * vs)
						if vc.distance_to(pos) <= radius:
							arr[idx] = 0
							hit += 1
							if CFG.debris and randf() < 0.35:
								_debris(vc, _shade(dcol, i, j, k, 0.3), vs)
			if hit == 0:
				continue
			removed += hit
			vox_cells[c] = arr
			changed.append(c)
			# проход открылся, если выбита большая часть «роста человека» (2.4 м над полом соседа)
			var ref := _dig_floor_ref(c)
			var k0 := clampi(floori((ref - VOX_BASE) / vs), 0, layers - 1)
			var body := mini(layers - k0, int(ceil(2.4 / vs)))
			var empty := 0
			for k in range(k0, k0 + body):
				for j in n:
					for i in n:
						if arr[(k * n + j) * n + i] == 0:
							empty += 1
			if float(empty) / float(maxi(1, body * n * n)) >= CFG.open_at:
				_open_cell(c)
				opened = true
	if removed == 0:
		return false
	if _vox_walls():
		# воксельный вид рисует выбоину сам (07d_voxel_look.gd): шар, не ниже пола прохода рядом
		lk_digs.append(Vector4(pos.x, pos.y, pos.z, radius))
		var ref := 999.0
		for dd in range(-1, 2):
			for de in range(-1, 2):
				var oc := c0 + Vector2i(dd, de)
				if _open(oc):
					ref = minf(ref, _fh(oc))
		lk_dig_floor.append(ref if ref < 900.0 else pos.y - radius)
	var keys := {}
	for c in changed:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var nc := c + Vector2i(dx, dy)
				keys[Vector2i(clampi(nc.x, 0, MAP_W - 1) / 8 * 8, clampi(nc.y, 0, MAP_H - 1) / 8 * 8)] = true
	for key: Vector2i in keys.keys():
		_make_chunk(key)
	if opened:
		_build_collision()
		flow_from = Vector2i(-999, -999)
	shake = maxf(shake, 0.12 + minf(0.4, float(removed) * 0.01))
	return true

# клетка стены стала проходом
func _dig_floor_ref(c: Vector2i) -> float:
	var ref := 999.0
	for d: Vector2i in N4:
		var nc := c + d
		if _open(nc):
			ref = minf(ref, _fh(nc))
	return ref if ref < 900.0 else 0.0

func _open_cell(c: Vector2i) -> void:
	var i := _idx(c.x, c.y)
	var f := _dig_floor_ref(c)
	var h := f + 3.0
	var cave := false
	for d: Vector2i in N4:
		var nc := c + d
		if _open(nc):
			h = maxf(h, ceil_h[_idx(nc.x, nc.y)])
			cave = cave or _is_cave(nc.x, nc.y)
	grid[i] = FLOOR
	floor_h[i] = f
	ceil_h[i] = h
	cave_map[i] = 1 if cave else 0
	vox_cells.erase(c)
	vox_layers.erase(c)
	_burst(_cc(c) + Vector3(0, 1.2, 0), (theme.get("wall", Color.GRAY) as Color).lightened(0.1), 14, 4.0)

# разлетающийся кубик-обломок (настоящая физика)
func _debris(pos: Vector3, col: Color, sz: float) -> void:
	while debris_nodes.size() > 48:
		var old = debris_nodes.pop_front()
		if is_instance_valid(old):
			(old as Node3D).queue_free()
	var b := RigidBody3D.new()
	b.mass = 0.3
	b.collision_layer = 0
	b.collision_mask = 3
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	var s := sz * randf_range(0.35, 0.6)
	sh.size = Vector3(s, s, s)
	cs.shape = sh
	b.add_child(cs)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sh.size
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	m.material_override = mat
	b.add_child(m)
	b.position = pos
	world_root.add_child(b)
	b.linear_velocity = Vector3(randf_range(-2, 2), randf_range(0.5, 3.0), randf_range(-2, 2))
	b.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	debris_nodes.append(b)
	b.tree_exiting.connect(func(): debris_nodes.erase(b), CONNECT_ONE_SHOT)
	var tw := b.create_tween()
	tw.tween_interval(randf_range(2.5, 4.0))
	if Vanish.on():
		tw.tween_callback(Vanish.lie.bind(b))
		return
	tw.tween_property(m, "scale", Vector3(0.01, 0.01, 0.01), 0.5)
	tw.tween_callback(b.queue_free)
