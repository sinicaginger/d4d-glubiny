extends "res://scripts/dungeon/06_inventory.gd"
# ГЛУБИНЫ · подземелье · генерация карты, геометрия стен/пола, свет, бочки, частицы
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

func _idx(x: int, y: int) -> int:
	return y * MAP_W + x

func _inb(x: int, y: int) -> bool:
	return x >= 1 and y >= 1 and x < MAP_W - 1 and y < MAP_H - 1

func _tile(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= MAP_W or c.y >= MAP_H:
		return ROCK
	return grid[_idx(c.x, c.y)]

func _open(c: Vector2i) -> bool:
	return _tile(c) != ROCK

func _walk(c: Vector2i) -> bool:
	return _tile(c) == FLOOR

func _carve(x: int, y: int, ch: float, cave := false) -> void:
	if not _inb(x, y):
		return
	var i := _idx(x, y)
	if grid[i] == ROCK:
		grid[i] = FLOOR
		ceil_h[i] = ch
		cave_map[i] = 1 if cave else 0
	else:
		ceil_h[i] = maxf(ceil_h[i], ch)

func _is_cave(x: int, y: int) -> bool:
	return cave_map[_idx(x, y)] == 1

func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

func _cc(c: Vector2i) -> Vector3:
	return Vector3((float(c.x) + 0.5) * CELL, 0.0, (float(c.y) + 0.5) * CELL)

func _gen_map() -> void:
	var rng := gen_rng
	grid = PackedByteArray()
	grid.resize(MAP_W * MAP_H)
	grid.fill(ROCK)
	ceil_h = PackedFloat32Array()
	ceil_h.resize(MAP_W * MAP_H)
	ceil_h.fill(3.6 * float(biome.get("ceil", 1.0)))
	cave_map = PackedByteArray()
	cave_map.resize(MAP_W * MAP_H)
	cave_map.fill(0)
	feats.clear()
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.09
	var want := 12 + mini(floor_level, 4)
	var tries := 0
	var boss_floor := _is_boss_floor()
	while feats.size() < want and tries < 400:
		tries += 1
		var kinds: Array[String] = ["hall", "hall", "round", "cave", "cave", "pillars", "cross"]
		var kind: String = kinds[rng.randi() % kinds.size()]
		if feats.is_empty():
			kind = "hall"
		var w := rng.randi_range(5, 9)
		var h := rng.randi_range(5, 9)
		if kind == "cave":
			w = rng.randi_range(10, 17)
			h = rng.randi_range(10, 17)
		elif kind == "round":
			w = rng.randi_range(7, 11)
			h = w
		elif kind == "pillars":
			w = rng.randi_range(8, 11)
			h = rng.randi_range(7, 10)
		if boss_floor and feats.size() == want - 1:
			kind = "round"
			w = 13
			h = 13
		var x := rng.randi_range(2, MAP_W - w - 3)
		var y := rng.randi_range(2, MAP_H - h - 3)
		var r := Rect2i(x, y, w, h)
		var ok := true
		for f: Dictionary in feats:
			if (f["rect"] as Rect2i).grow(1).intersects(r):
				ok = false
				break
		if not ok:
			continue
		var f2 := {"rect": r, "kind": kind, "center": r.position + r.size / 2, "cells": 0}
		_carve_feature(f2, noise)
		feats.append(f2)

	# соединяем: минимальное остовное дерево + пара петель
	var connected: Array[int] = [0]
	var rest: Array[int] = []
	for i in range(1, feats.size()):
		rest.append(i)
	while not rest.is_empty():
		var best_a := 0
		var best_b := 0
		var bd := 1e9
		for a: int in connected:
			for b: int in rest:
				var d := Vector2(feats[a]["center"] - feats[b]["center"]).length()
				if d < bd:
					bd = d
					best_a = a
					best_b = b
		_carve_tunnel(feats[best_a]["center"], feats[best_b]["center"], noise)
		connected.append(best_b)
		rest.erase(best_b)
	for k in range(2 + rng.randi() % 3):
		var a2 := rng.randi() % feats.size()
		var b2 := rng.randi() % feats.size()
		if a2 != b2:
			_carve_tunnel(feats[a2]["center"], feats[b2]["center"], noise)

	# убираем недостижимые клетки
	start_cell = feats[0]["center"]
	_carve(start_cell.x, start_cell.y, 4.0)
	var dist := _bfs(start_cell, 9999)
	for y2 in range(MAP_H):
		for x2 in range(MAP_W):
			if grid[_idx(x2, y2)] != ROCK and dist[_idx(x2, y2)] < 0:
				grid[_idx(x2, y2)] = ROCK
	# пересчитываем клетки фич
	for f3: Dictionary in feats:
		var cnt := 0
		var fr: Rect2i = f3["rect"]
		for yy in range(fr.position.y, fr.end.y):
			for xx in range(fr.position.x, fr.end.x):
				if grid[_idx(xx, yy)] == FLOOR:
					cnt += 1
		f3["cells"] = cnt
		f3["dist"] = dist[_idx(int(f3["center"].x), int(f3["center"].y))]

func _carve_feature(f: Dictionary, noise: FastNoiseLite) -> void:
	var r: Rect2i = f["rect"]
	var kind: String = f["kind"]
	var rng := gen_rng
	match kind:
		"hall":
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					_carve(x, y, 4.0)
			# ниши и обвалы, чтобы зал не был идеальной коробкой
			for k in range(rng.randi_range(2, 5)):
				var side: Vector2i = N4[rng.randi() % 4]
				var ax := rng.randi_range(r.position.x + 1, r.end.x - 2)
				var ay := rng.randi_range(r.position.y + 1, r.end.y - 2)
				var ec := Vector2i(ax, ay)
				if side.x != 0:
					ec.x = r.end.x if side.x > 0 else r.position.x - 1
				else:
					ec.y = r.end.y if side.y > 0 else r.position.y - 1
				_carve(ec.x, ec.y, 3.4)
				if rng.randf() < 0.5:
					var perp := Vector2i(side.y, side.x)
					_carve(ec.x + perp.x, ec.y + perp.y, 3.4)
			if rng.randf() < 0.5:
				# обвал в углу
				var cx0 := r.position.x if rng.randf() < 0.5 else r.end.x - 2
				var cy0 := r.position.y if rng.randf() < 0.5 else r.end.y - 2
				for y in range(cy0, cy0 + 2):
					for x in range(cx0, cx0 + 2):
						if rng.randf() < 0.75:
							grid[_idx(x, y)] = ROCK
		"pillars":
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					_carve(x, y, 4.8)
			for y in range(r.position.y + 2, r.end.y - 2, 3):
				for x in range(r.position.x + 2, r.end.x - 2, 3):
					grid[_idx(x, y)] = ROCK
		"cross":
			var c: Vector2i = f["center"]
			for y in range(r.position.y, r.end.y):
				for x in range(c.x - 1, c.x + 2):
					_carve(x, y, 4.0)
			for x in range(r.position.x, r.end.x):
				for y in range(c.y - 1, c.y + 2):
					_carve(x, y, 4.0)
			for y in range(c.y - 2, c.y + 3):
				for x in range(c.x - 2, c.x + 3):
					_carve(x, y, 4.4)
		"round":
			var cf := Vector2(r.position) + Vector2(r.size) * 0.5
			var rad := float(r.size.x) * 0.5
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					var d := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(cf)
					if d < rad - 0.2 + noise.get_noise_2d(float(x), float(y)) * 1.2:
						_carve(x, y, 5.2 + (1.0 - d / rad) * 1.5, true)
		"cave":
			var w := r.size.x
			var h := r.size.y
			var cells := PackedByteArray()
			cells.resize(w * h)
			var cf2 := Vector2(w, h) * 0.5
			for y in range(h):
				for x in range(w):
					var e := Vector2((float(x) - cf2.x) / cf2.x, (float(y) - cf2.y) / cf2.y).length()
					cells[y * w + x] = 1 if (e < 0.95 and rng.randf() < 0.58) else 0
			for it in range(4):
				var nxt := cells.duplicate()
				for y in range(h):
					for x in range(w):
						var n := 0
						for dy in range(-1, 2):
							for dx in range(-1, 2):
								var xx := x + dx
								var yy := y + dy
								if xx >= 0 and yy >= 0 and xx < w and yy < h and cells[yy * w + xx] == 1:
									n += 1
						nxt[y * w + x] = 1 if n >= 5 else 0
				cells = nxt
			for y in range(h):
				for x in range(w):
					if cells[y * w + x] == 1:
						var gx := r.position.x + x
						var gy := r.position.y + y
						_carve(gx, gy, 4.3 + (noise.get_noise_2d(float(gx) * 1.7, float(gy) * 1.7) + 0.5) * 2.4, true)
			var c2: Vector2i = f["center"]
			for y in range(c2.y - 1, c2.y + 2):
				for x in range(c2.x - 1, c2.x + 2):
					_carve(x, y, 4.6, true)

func _carve_tunnel(a: Vector2i, b: Vector2i, noise: FastNoiseLite) -> void:
	var rng := gen_rng
	if rng.randf() < 0.35:
		# каменный коридор с поворотом (иногда двойной ширины)
		var ch := 3.4
		var w2 := rng.randf() < 0.35
		var p := a
		var horiz_first := rng.randf() < 0.5
		var steps := 0
		while p != b and steps < 400:
			steps += 1
			_carve(p.x, p.y, ch)
			if w2:
				_carve(p.x + 1, p.y + 1, ch)
				_carve(p.x + 1, p.y, ch)
				_carve(p.x, p.y + 1, ch)
			if horiz_first:
				if p.x != b.x:
					p.x += signi(b.x - p.x)
				else:
					p.y += signi(b.y - p.y)
			else:
				if p.y != b.y:
					p.y += signi(b.y - p.y)
				else:
					p.x += signi(b.x - p.x)
		_carve(b.x, b.y, ch)
	else:
		# извилистая пещерная нора
		var pos := Vector2(a) + Vector2(0.5, 0.5)
		var tgt := Vector2(b) + Vector2(0.5, 0.5)
		var ang := (tgt - pos).angle()
		var guard := 0
		var prev := a
		var wide := rng.randf() < 0.45
		while pos.distance_to(tgt) > 1.0 and guard < 900:
			guard += 1
			var want := (tgt - pos).angle()
			ang = lerp_angle(ang, want, 0.22) + rng.randf_range(-0.7, 0.7)
			pos += Vector2.from_angle(ang) * 0.7
			pos.x = clampf(pos.x, 2.0, float(MAP_W) - 3.0)
			pos.y = clampf(pos.y, 2.0, float(MAP_H) - 3.0)
			var cx := int(pos.x)
			var cy := int(pos.y)
			var hh := 3.8 + (noise.get_noise_2d(float(cx) * 2.0, float(cy) * 2.0) + 0.5) * 1.8
			# без диагональных «щелей»: соединяем по стороне клетки
			if cx != prev.x and cy != prev.y:
				_carve(prev.x, cy, hh, true)
			_carve(cx, cy, hh, true)
			prev = Vector2i(cx, cy)
			if wide or rng.randf() < 0.3:
				var side := Vector2.from_angle(ang + PI * 0.5)
				var sx := int(pos.x + side.x)
				var sy := int(pos.y + side.y)
				if sx != cx and sy != cy:
					_carve(sx, cy, hh, true)
				_carve(sx, sy, hh, true)
		_carve(prev.x, b.y, 4.0, true)
		var py := b.y
		var px := prev.x
		while px != b.x:
			px += signi(b.x - px)
			_carve(px, py, 4.0, true)
		var qy := prev.y
		while qy != b.y:
			qy += signi(b.y - qy)
			_carve(prev.x, qy, 4.0, true)

func _bfs(from: Vector2i, maxd: int) -> PackedInt32Array:
	var d := PackedInt32Array()
	d.resize(MAP_W * MAP_H)
	d.fill(-1)
	if not _walk(from):
		return d
	d[_idx(from.x, from.y)] = 0
	var q: Array[Vector2i] = [from]
	var head_i := 0
	while head_i < q.size():
		var c: Vector2i = q[head_i]
		head_i += 1
		var cd := d[_idx(c.x, c.y)]
		if cd >= maxd:
			continue
		for n: Vector2i in N4:
			var nc := c + n
			if _walk(nc) and d[_idx(nc.x, nc.y)] < 0:
				d[_idx(nc.x, nc.y)] = cd + 1
				q.append(nc)
	return d

func _wall_neighbors(c: Vector2i) -> int:
	var n := 0
	for d: Vector2i in N4:
		if _tile(c + d) == ROCK:
			n += 1
	return n

# кладовки: маленькие комнаты-тупики с сундуком, иногда скрытые за хрупкой стеной

func _add_closets() -> Array[Dictionary]:
	var rng := gen_rng
	var out: Array[Dictionary] = []
	var want := 3 + mini(floor_level, 3)
	var tries := 0
	while out.size() < want and tries < 600:
		tries += 1
		var c := Vector2i(rng.randi_range(2, MAP_W - 3), rng.randi_range(2, MAP_H - 3))
		if not _walk(c):
			continue
		var d: Vector2i = N4[rng.randi() % 4]
		if _tile(c + d) != ROCK:
			continue
		var side := Vector2i(d.y, d.x)
		var ok := true
		# проход 1-2 клетки и комната 3x3
		var plen := rng.randi_range(1, 2)
		var room_c := c + d * (plen + 2)
		for k in range(1, plen + 1):
			var pc := c + d * k
			if not _inb(pc.x, pc.y):
				ok = false
			for s in [-1, 1]:
				if _tile(pc + side * s) != ROCK:
					ok = false
		for yy in range(-2, 3):
			for xx in range(-2, 3):
				var cc := room_c + Vector2i(xx, yy)
				if not _inb(cc.x, cc.y) or _tile(cc) != ROCK:
					ok = false
		if not ok:
			continue
		var secret := rng.randf() < 0.45
		for k in range(1, plen + 1):
			var pc2 := c + d * k
			_carve(pc2.x, pc2.y, 3.0)
		for yy in range(-1, 2):
			for xx in range(-1, 2):
				_carve(room_c.x + xx, room_c.y + yy, 3.2)
		if secret:
			var sc := c + d
			grid[_idx(sc.x, sc.y)] = CRACK
		out.append({"cell": room_c, "secret": secret, "dir": d, "crack": c + d})
	return out

func _free_cell_near(c: Vector2i) -> Vector2i:
	if _walk(c):
		return c
	for r in range(1, 6):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if _walk(c + Vector2i(x, y)):
					return c + Vector2i(x, y)
	return c

func _edge_cell_in(f: Dictionary) -> Vector2i:
	var r: Rect2i = f["rect"]
	for t in range(40):
		var c := Vector2i(gen_rng.randi_range(r.position.x, r.end.x - 1), gen_rng.randi_range(r.position.y, r.end.y - 1))
		if _walk(c) and _wall_neighbors(c) >= 1 and _wall_neighbors(c) <= 2 and c.distance_to(stairs_cell) > 2.0:
			return c
	return Vector2i(-1, -1)

func _shade(base: Color, x: int, y: int, k: int, amount: float) -> Color:
	var hsh := absi(hash(Vector3i(x, y, k))) % 1000
	var v := 1.0 + (float(hsh) / 1000.0 - 0.5) * amount
	return Color(base.r * v, base.g * v, base.b * v)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	# Godot считает лицевой стороной обход по часовой стрелке — разворачиваем при необходимости
	if (b - a).cross(c - a).dot(n) > 0.0:
		var tmp := b
		b = d
		d = tmp
	# пол и потолок идут в свои поверхности (у каждой своя текстура биома)
	if n.y > 0.5 and _st_floor != null:
		st = _st_floor
		_n_floor += 1
	elif n.y < -0.5 and _st_ceil != null:
		st = _st_ceil
		_n_ceil += 1
	elif st == _st_wall:
		_n_wall += 1
	st.set_normal(n)
	st.set_color(col)
	for v: Vector3 in [a, b, c, a, c, d]:
		# UV по мировым координатам: текстура повторяется каждую клетку (2 м)
		if absf(n.y) > 0.5:
			st.set_uv(Vector2(v.x, v.z) / CELL)
		elif absf(n.x) > 0.5:
			st.set_uv(Vector2(v.z, -v.y) / CELL)
		else:
			st.set_uv(Vector2(v.x, -v.y) / CELL)
		st.add_vertex(v)

func _geo_material(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.0#0.95
	if tex != null:
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.texture_repeat = true
	return m

func _build_geometry(th: Dictionary) -> void:
	# уровень режется на куски 8x8 клеток: так и отсечение работает, и свет считается точнее
	# у стен, пола и потолка свои материалы: текстуры берутся из биома (BiomeDef в game_config)
	geo_mat = _geo_material(biome.get("wall_tex"))
	floor_mat = _geo_material(biome.get("floor_tex"))
	ceil_mat = _geo_material(biome.get("ceil_tex", biome.get("wall_tex")))
	chunk_nodes.clear()
	for cy in range(0, MAP_H, 8):
		for cx in range(0, MAP_W, 8):
			_make_chunk(Vector2i(cx, cy))

func _make_chunk(key: Vector2i) -> void:
	if chunk_nodes.has(key):
		var old: Node = chunk_nodes[key]
		if is_instance_valid(old):
			old.queue_free()
		chunk_nodes.erase(key)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_wall = st
	_st_floor = SurfaceTool.new()
	_st_floor.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_ceil = SurfaceTool.new()
	_st_ceil.begin(Mesh.PRIMITIVE_TRIANGLES)
	_n_wall = 0
	_n_floor = 0
	_n_ceil = 0
	var any := _build_chunk(st, theme, key.x, key.y, 8)
	if any:
		var mesh := ArrayMesh.new()
		for part: Array in [[st, _n_wall, geo_mat], [_st_floor, _n_floor, floor_mat], [_st_ceil, _n_ceil, ceil_mat]]:
			if int(part[1]) > 0:
				(part[0] as SurfaceTool).commit(mesh)
				mesh.surface_set_material(mesh.get_surface_count() - 1, part[2])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		world_root.add_child(mi)
		chunk_nodes[key] = mi
	_st_wall = null
	_st_floor = null
	_st_ceil = null

func _rebuild_around(c: Vector2i, r := 1) -> void:
	var keys := {}
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var n := c + Vector2i(dx, dy)
			if _inb(n.x, n.y):
				keys[Vector2i((n.x / 8) * 8, (n.y / 8) * 8)] = true
	for key: Vector2i in keys.keys():
		_make_chunk(key)
	_build_collision()
	flow_from = Vector2i(-999, -999)

func _wall_face(st: SurfaceTool, x: int, y: int, d: Vector2i, lo: float, hi: float, cavey: bool, wcol: Color, ccol: Color, ore: int) -> void:
	var x0 := float(x) * CELL
	var z0 := float(y) * CELL
	var x1 := x0 + CELL
	var z1 := z0 + CELL
	var nrm := Vector3(-d.x, 0, -d.y)
	var band := lo
	var k := 0
	while band < hi - 0.001:
		var top := minf(hi, floorf(band + 1.0))
		if top - band < 0.05:
			top = minf(hi, band + 1.0)
		var bc := _shade(ccol if cavey else wcol, x * 4 + d.x, y * 4 + d.y, k + int(band * 3.0 + 9.0), 0.32 if cavey else 0.2)
		if not cavey and k % 2 == 1:
			bc = bc.darkened(0.06)
		if band < -0.01:
			bc = bc.darkened(clampf(-band / 7.0, 0.0, 1.0) * 0.85)
		if ore > 0 and band >= 0.0 and (k + x + y) % 2 == 0:
			bc = Color(1.0, 0.8, 0.25) if ore == 1 else Color(0.4, 0.9, 1.0)
		var ax: float
		var az: float
		var bx: float
		var bz: float
		if d.x == 1:
			ax = x1; az = z0; bx = x1; bz = z1
		elif d.x == -1:
			ax = x0; az = z1; bx = x0; bz = z0
		elif d.y == 1:
			ax = x1; az = z1; bx = x0; bz = z1
		else:
			ax = x0; az = z0; bx = x1; bz = z0
		_quad(st, Vector3(ax, band, az), Vector3(bx, band, bz), Vector3(bx, top, bz), Vector3(ax, top, az), nrm, bc)
		band = top
		k += 1

func _build_chunk(st: SurfaceTool, th: Dictionary, cx: int, cy: int, ch: int) -> bool:
	var fcol: Color = th["floor"]
	var wcol: Color = th["wall"]
	var ccol: Color = th["cave"]
	var any := false
	for y in range(cy, mini(cy + ch, MAP_H)):
		for x in range(cx, mini(cx + ch, MAP_W)):
			var i := _idx(x, y)
			if grid[i] == ROCK:
				if vox_cells.has(Vector2i(x, y)):
					_emit_voxels(st, Vector2i(x, y), wcol, ccol)
					any = true
				continue
			any = true
			var h := ceil_h[i]
			var cavey := _is_cave(x, y)
			var hole := hole_map.size() > i and hole_map[i] == 1
			var x0 := float(x) * CELL
			var z0 := float(y) * CELL
			var x1 := x0 + CELL
			var z1 := z0 + CELL
			if not hole:
				# пол: в залах — плитка, в пещерах — неровный камень
				var fc := _shade(fcol, x, y, 0, 0.25)
				if not cavey and (x + y) % 2 == 0:
					fc = fc.darkened(0.08)
				_quad(st, Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1), Vector3.UP, fc)
			else:
				_quad(st, Vector3(x0, -7, z0), Vector3(x1, -7, z0), Vector3(x1, -7, z1), Vector3(x0, -7, z1), Vector3.UP, Color(0.02, 0.015, 0.02))
			var cc := _shade((ccol if cavey else wcol).darkened(0.35), x, y, 1, 0.3)
			_quad(st, Vector3(x0, h, z0), Vector3(x0, h, z1), Vector3(x1, h, z1), Vector3(x1, h, z0), Vector3.DOWN, cc)
			for d: Vector2i in N4:
				var nc := Vector2i(x, y) + d
				var nt := _tile(nc)
				var nhole := _inb(nc.x, nc.y) and hole_map.size() > 0 and hole_map[_idx(nc.x, nc.y)] == 1
				if hole and not nhole:
					_wall_face(st, x, y, d, -7.0, 0.0, cavey, wcol, ccol, 0)
				if nt == ROCK and vox_cells.has(nc):
					continue   # разбитую стену рисуют её воксели
				var lo := 0.0
				if nt != ROCK:
					var nh := ceil_h[_idx(nc.x, nc.y)]
					if nh >= h:
						continue
					lo = nh
				var ore := 0
				if nt == ROCK and _inb(nc.x, nc.y) and ore_map.size() > 0:
					ore = ore_map[_idx(nc.x, nc.y)]
				_wall_face(st, x, y, d, lo, h, cavey, wcol, ccol, ore)
	return any

func _build_collision() -> void:
	if is_instance_valid(coll_body):
		coll_body.queue_free()
	var body := StaticBody3D.new()
	coll_body = body
	world_root.add_child(body)
	# пол для обломков (слой 2 — герой и враги его не замечают)
	var fl := StaticBody3D.new()
	fl.collision_layer = 2
	fl.collision_mask = 0
	var fcs := CollisionShape3D.new()
	fcs.shape = WorldBoundaryShape3D.new()
	fl.add_child(fcs)
	body.add_child(fl)
	for y in range(MAP_H):
		var x := 0
		while x < MAP_W:
			var c := Vector2i(x, y)
			if _tile(c) == ROCK and _touches_open(c):
				var x2 := x
				while x2 + 1 < MAP_W and _tile(Vector2i(x2 + 1, y)) == ROCK and _touches_open(Vector2i(x2 + 1, y)):
					x2 += 1
				var cs := CollisionShape3D.new()
				var sh := BoxShape3D.new()
				var span := float(x2 - x + 1) * CELL
				sh.size = Vector3(span, 8.0, CELL)
				cs.shape = sh
				cs.position = Vector3(float(x) * CELL + span * 0.5, 2.0, (float(y) + 0.5) * CELL)
				body.add_child(cs)
				x = x2 + 1
			else:
				x += 1

func _touches_open(c: Vector2i) -> bool:
	for d: Vector2i in N8:
		if _open(c + d):
			return true
	return false

func _mat(col: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _mesh_box(parent: Node3D, pos: Vector3, size: Vector3, col: Color, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = _mat(col, glow)
	m.position = pos
	parent.add_child(m)
	return m

func _static_box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	world_root.add_child(b)
	return b

func _spawn_crack(c: Vector2i, th: Dictionary) -> void:
	if _tile(c) != CRACK:
		return
	var p := _cc(c)
	var h := 4.0
	var b := _static_box(Vector3(p.x, h * 0.5, p.z), Vector3(CELL, h, CELL))
	var wc: Color = th["wall"]
	_mesh_box(b, Vector3.ZERO, Vector3(CELL, h, CELL), wc.lightened(0.06))
	for k in range(7):
		var sz := Vector3(randf_range(0.2, 0.7), 0.06, 0.06)
		var cr := _mesh_box(b, Vector3(randf_range(-0.6, 0.6), randf_range(-1.2, 0.8), 0), sz, Color(0.05, 0.04, 0.04))
		cr.rotation.z = randf_range(-1.2, 1.2)
		var cr2 := _mesh_box(b, Vector3(0, randf_range(-1.2, 0.8), randf_range(-0.6, 0.6)), Vector3(0.06, 0.06, sz.x), Color(0.05, 0.04, 0.04))
		cr2.rotation.x = randf_range(-1.2, 1.2)
		cr.position.z = (CELL * 0.5 + 0.01) * (1.0 if k % 2 == 0 else -1.0)
		cr2.position.x = (CELL * 0.5 + 0.01) * (1.0 if k % 2 == 0 else -1.0)
	crack_nodes[c] = b

func _break_crack(c: Vector2i) -> void:
	if not crack_nodes.has(c):
		return
	var b: Node3D = crack_nodes[c]
	crack_nodes.erase(c)
	grid[_idx(c.x, c.y)] = FLOOR
	var p := _cc(c) + Vector3(0, 1.5, 0)
	_burst(p, Color(0.45, 0.4, 0.36), 26, 5.0)
	shake = maxf(shake, 0.35)
	if is_instance_valid(b):
		b.queue_free()
	_say("Тайный проход!", 2.0)
	flow_from = Vector2i(-999, -999)

func _spawn_torch(c: Vector2i, d: Vector2i, col: Color) -> void:
	var p := _cc(c) + Vector3(d.x, 0, d.y) * (CELL * 0.5 - 0.12)
	var root := Node3D.new()
	root.position = Vector3(p.x, 2.1, p.z)
	world_root.add_child(root)
	var stick := _mesh_box(root, Vector3(0, -0.15, 0), Vector3(0.09, 0.45, 0.09), Color(0.3, 0.2, 0.12))
	stick.rotation = Vector3(-d.y * 0.35, 0, d.x * 0.35)
	_mesh_box(root, Vector3(-d.x * 0.08, 0.15, -d.y * 0.08), Vector3(0.16, 0.2, 0.16), col, 4.0)
	var l := OmniLight3D.new()
	l.position = Vector3(-d.x * 0.5, 0.2, -d.y * 0.5)
	l.light_color = col
	l.light_energy = 1.7
	l.omni_range = 9.0
	l.omni_attenuation = 1.2
	root.add_child(l)
	torch_lights.append(l)

#func _spawn_barrel(c: Vector2i, offset: Vector3, crate := false) -> void:
	#var p := _cc(c) + offset
	#var explosive := not crate and randf() < 0.1
	#var b := StaticBody3D.new()
	#b.position = Vector3(p.x, 0.0, p.z)
	#var cs := CollisionShape3D.new()
	#if crate:
		#var bs := BoxShape3D.new()
		#bs.size = Vector3(0.8, 0.8, 0.8)
		#cs.shape = bs
		#cs.position.y = 0.4
		#b.add_child(cs)
		#var m := _mesh_box(b, Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8), Color(0.5, 0.36, 0.2))
		#m.rotation.y = randf() * TAU
		#_mesh_box(m, Vector3(0, 0, 0.41), Vector3(0.82, 0.1, 0.02), Color(0.32, 0.22, 0.12))
		#_mesh_box(m, Vector3(0, 0, -0.41), Vector3(0.82, 0.1, 0.02), Color(0.32, 0.22, 0.12))
	#else:
		#var shp := CylinderShape3D.new()
		#shp.radius = 0.4
		#shp.height = 1.0
		#cs.shape = shp
		#cs.position.y = 0.5
		#b.add_child(cs)
		#var m2 := MeshInstance3D.new()
		#var cyl := CylinderMesh.new()
		#cyl.top_radius = 0.36
		#cyl.bottom_radius = 0.36
		#cyl.height = 1.0
		#cyl.radial_segments = 10
		#m2.mesh = cyl
		#m2.material_override = _mat(Color(0.6, 0.2, 0.15) if explosive else Color(0.48, 0.32, 0.18))
		#m2.position.y = 0.5
		#b.add_child(m2)
		#for yy in [0.2, 0.8]:
			#var ring := MeshInstance3D.new()
			#var rc := CylinderMesh.new()
			#rc.top_radius = 0.39
			#rc.bottom_radius = 0.39
			#rc.height = 0.07
			#rc.radial_segments = 10
			#ring.mesh = rc
			#ring.material_override = _mat(Color(0.2, 0.18, 0.16))
			#ring.position.y = yy
			#b.add_child(ring)
		#if explosive:
			#_mesh_box(b, Vector3(0, 0.55, 0.37), Vector3(0.3, 0.3, 0.02), Color(1.0, 0.85, 0.2), 1.5)
	#world_root.add_child(b)
	#barrels.append({"node": b, "pos": Vector3(p.x, 0.5, p.z), "explosive": explosive, "crate": crate})
#
#func _spawn_chest(c: Vector2i, quality: int, face: Vector2i) -> void:
	#var p := _cc(c)
	#var b := _static_box(Vector3(p.x, 0.35, p.z), Vector3(1.1, 0.7, 0.75))
	#if face != Vector2i.ZERO:
		#b.rotation.y = atan2(float(face.x), float(face.y))
	#var wood := Color(0.45, 0.28, 0.14) if quality < 2 else Color(0.35, 0.2, 0.3)
	#var trim := Color(0.75, 0.6, 0.25) if quality >= 1 else Color(0.3, 0.3, 0.32)
	#_mesh_box(b, Vector3(0, -0.05, 0), Vector3(1.1, 0.6, 0.75), wood)
	#var lid_pivot := Node3D.new()
	#lid_pivot.position = Vector3(0, 0.25, -0.375)
	#b.add_child(lid_pivot)
	#_mesh_box(lid_pivot, Vector3(0, 0.1, 0.375), Vector3(1.14, 0.22, 0.78), wood.lightened(0.08))
	#_mesh_box(lid_pivot, Vector3(0, 0.1, 0.77), Vector3(0.18, 0.2, 0.04), trim, 0.4)
	#_mesh_box(b, Vector3(0.5, -0.05, 0), Vector3(0.08, 0.62, 0.78), trim)
	#_mesh_box(b, Vector3(-0.5, -0.05, 0), Vector3(0.08, 0.62, 0.78), trim)
	#interacts.append({"kind": "chest", "pos": Vector3(p.x, 0.5, p.z), "node": b, "lid": lid_pivot,
		#"quality": quality, "open": false})

func _prop_tex(name: String) -> Texture2D:
	var res_path := "res://sprites/%s.png" % name
	if ResourceLoader.exists(res_path):
		var res := load(res_path)
		if res is Texture2D:
			return res
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

func _spawn_barrel(c: Vector2i, offset: Vector3, crate := false) -> void:
	var p := _cc(c) + offset
	var explosive := not crate and randf() < 0.1
	var b := StaticBody3D.new()
	b.position = Vector3(p.x, 0.0, p.z)
	var cs := CollisionShape3D.new()
	if crate:
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.8, 0.8, 0.8)
		cs.shape = bs
		cs.position.y = 0.4
	else:
		var shp := CylinderShape3D.new()
		shp.radius = 0.4
		shp.height = 1.0
		cs.shape = shp
		cs.position.y = 0.5
	b.add_child(cs)

	var spr := Sprite3D.new()
	var tex_name := "crate" if crate else ("barrel_explosive" if explosive else "barrel")
	var tex := _prop_tex(tex_name)
	if tex == null and explosive:
		tex = _prop_tex("barrel")
	if tex != null:
		spr.texture = tex
		spr.pixel_size = (1.3 if crate else 1.3) / float(maxi(tex.get_height(), 1))
		spr.centered = false
		spr.offset = Vector2(-tex.get_width() * 0.5, 0.0)
	else:
		spr.pixel_size = 1.3 / 32.0
		spr.centered = false
	spr.position = Vector3.ZERO
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.shaded = true
	if explosive and tex_name == "barrel":
		spr.modulate = Color(1.0, 0.45, 0.35)
	b.add_child(spr)

	world_root.add_child(b)
	barrels.append({"node": b, "pos": Vector3(p.x, 0.5, p.z), "explosive": explosive, "crate": crate})

func _spawn_chest(c: Vector2i, quality: int, face: Vector2i) -> void:
	var p := _cc(c)
	var b := _static_box(Vector3(p.x, 0.35, p.z), Vector3(1.1, 0.7, 0.75))
	if face != Vector2i.ZERO:
		b.rotation.y = atan2(float(face.x), float(face.y))

	var lid_pivot := Node3D.new()
	lid_pivot.position = Vector3(0, 0.25, -0.375)
	b.add_child(lid_pivot)

	var spr := Sprite3D.new()
	var tex := _prop_tex("chest_%d" % quality)
	if tex == null:
		tex = _prop_tex("chest")
	if tex != null:
		spr.texture = tex
		spr.pixel_size = 1.0 / float(maxi(tex.get_height(), 1))
		spr.centered = false
		spr.offset = Vector2(-tex.get_width() * 0.5, 0.0)
	else:
		spr.pixel_size = 1.0 / 32.0
		spr.centered = false
	spr.position = Vector3(0.0, -0.35, 0.0)
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.shaded = true
	b.add_child(spr)

	interacts.append({
		"kind": "chest", "pos": Vector3(p.x, 0.5, p.z), "node": b, "lid": lid_pivot,
		"sprite": spr, "quality": quality, "open": false
	})

func _spawn_mushrooms(c: Vector2i, col: Color, lit: bool) -> void:
	var base := _cc(c)
	for k in range(randi_range(2, 4)):
		var p := base + Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7))
		var hgt := randf_range(0.15, 0.45)
		_mesh_box(world_root, p + Vector3(0, hgt * 0.5, 0), Vector3(0.06, hgt, 0.06), Color(0.8, 0.8, 0.7))
		var cap := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = randf_range(0.1, 0.2)
		sm.height = sm.radius
		cap.mesh = sm
		cap.material_override = _mat(col, 2.5)
		cap.position = p + Vector3(0, hgt, 0)
		world_root.add_child(cap)
	if lit:
		var l := OmniLight3D.new()
		l.position = base + Vector3(0, 0.6, 0)
		l.light_color = col
		l.light_energy = 0.8
		l.omni_range = 4.5
		world_root.add_child(l)

func _spawn_stalagmite(c: Vector2i, th: Dictionary) -> void:
	var p := _cc(c)
	var off := Vector3.ZERO
	for d: Vector2i in N4:
		if _tile(c + d) == ROCK:
			off += Vector3(d.x, 0, d.y) * 0.5
	p += off
	var hgt := randf_range(0.8, 2.0)
	var b := StaticBody3D.new()
	b.position = p
	var cs := CollisionShape3D.new()
	var shp := CylinderShape3D.new()
	shp.radius = 0.35
	shp.height = hgt
	cs.shape = shp
	cs.position.y = hgt * 0.5
	b.add_child(cs)
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 0.42
	cm.height = hgt
	cm.radial_segments = 7
	m.mesh = cm
	m.material_override = _mat((th["cave"] as Color).darkened(0.1))
	m.position.y = hgt * 0.5
	b.add_child(m)
	world_root.add_child(b)

func _has_prop(c: Vector2i) -> bool:
	for it: Dictionary in interacts:
		if _cell_of(it["pos"]) == c:
			return true
	return false

func _los(a: Vector3, b: Vector3) -> bool:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var l := d.length()
	var steps := int(l / 0.5) + 1
	for i in range(1, steps):
		var t := float(i) / float(steps)
		var p := Vector2(a.x, a.z) + d * t
		var lt := _tile(Vector2i(floori(p.x / CELL), floori(p.y / CELL)))
		if lt != FLOOR and lt != CHASM:
			return false
	return true

func _free_at(p: Vector3, rad: float) -> bool:
	for o in [Vector2(-rad, -rad), Vector2(rad, -rad), Vector2(-rad, rad), Vector2(rad, rad)]:
		var q := Vector2(p.x, p.z) + (o as Vector2)
		if not _walk(Vector2i(floori(q.x / CELL), floori(q.y / CELL))):
			return false
	return true

func _slide(p: Vector3, mv: Vector3, rad: float) -> Vector3:
	var nx := p + Vector3(mv.x, 0, 0)
	if _free_at(nx, rad):
		p = nx
	var nz := p + Vector3(0, 0, mv.z)
	if _free_at(nz, rad):
		p = nz
	return p

func _update_flow(delta: float) -> void:
	flow_t -= delta
	var pc := _cell_of(player.global_position)
	if pc != flow_from or flow_t <= 0.0:
		flow_from = pc
		flow_t = 0.6
		flow = _bfs(pc, 30)

func _path_dir(from: Vector3) -> Vector3:
	var c := _cell_of(from)
	if flow.is_empty() or not _walk(c):
		return Vector3.ZERO
	var cur := flow[_idx(c.x, c.y)]
	if cur < 0:
		return Vector3.ZERO
	var best := c
	var bd := cur
	for d: Vector2i in N8:
		var n := c + d
		if not _walk(n):
			continue
		if d.x != 0 and d.y != 0 and (not _walk(c + Vector2i(d.x, 0)) or not _walk(c + Vector2i(0, d.y))):
			continue
		var v := flow[_idx(n.x, n.y)]
		if v >= 0 and v < bd:
			bd = v
			best = n
	if best == c:
		return Vector3.ZERO
	var t := _cc(best) - from
	t.y = 0.0
	return t.normalized()

func _explode(pos: Vector3) -> void:
	_burst(pos, Color(1.0, 0.55, 0.15), 30, 8.0)
	_burst(pos, Color(0.3, 0.3, 0.3), 14, 4.0)
	shake = maxf(shake, 0.6)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.2)
	l.light_energy = 6.0
	l.omni_range = 9.0
	l.position = pos + Vector3(0, 1, 0)
	world_root.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.4)
	tw.tween_callback(l.queue_free)
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if is_instance_valid(en) and en.global_position.distance_to(pos) < 4.0:
			_hit_enemy(e, 18.0 + floor_level * 4.0, en.global_position - pos, 10.0)
			e["kicked"] = 0.4
	var pd := player.global_position - pos
	pd.y = 0.0
	if pd.length() < 3.5:
		_hurt_player(8.0 + floor_level * 2.0, pos, {}, false)
	for b: Dictionary in barrels:
		if (b["pos"] as Vector3).distance_to(pos) < 3.5 and not b.has("boom"):
			b["boom"] = 0.25
	# взрыв выбивает стены
	_dig(pos + Vector3(0, 0.8, 0), CFG.blast_dig_radius)
	# взрыв выносит соседние двери
	var ec := _cell_of(pos)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var dc := ec + Vector2i(dx, dy)
			if doors.has(dc):
				_hit_door(dc, 9)

func _update_barrels(delta: float) -> void:
	for i in range(barrels.size() - 1, -1, -1):
		var b: Dictionary = barrels[i]
		if b.has("boom"):
			b["boom"] = float(b["boom"]) - delta
			if float(b["boom"]) <= 0.0:
				_break_barrel(i)
				return

func _scatter(pos: Vector3) -> Vector3:
	for t in range(6):
		var p := pos + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8))
		if _free_at(p, 0.2):
			return p
	return pos

func _burst(pos: Vector3, col: Color, n: int, spd := 4.0) -> void:
	if fx.size() > 240:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	for i in range(n):
		var m := MeshInstance3D.new()
		m.mesh = fx_mesh
		m.material_override = mat
		m.position = pos
		world_root.add_child(m)
		fx.append({"node": m, "life": 0.55, "max": 0.55,
			"vel": Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) * spd})

func _update_fx(delta: float) -> void:
	for i in range(fx.size() - 1, -1, -1):
		var f: Dictionary = fx[i]
		var n: MeshInstance3D = f["node"]
		if not is_instance_valid(n):
			fx.remove_at(i)
			continue
		f["life"] = float(f["life"]) - delta
		if float(f["life"]) <= 0.0:
			n.queue_free()
			fx.remove_at(i)
			continue
		var v: Vector3 = f["vel"]
		v.y -= 9.0 * delta
		f["vel"] = v
		n.position += v * delta
		if n.position.y < 0.05:
			n.position.y = 0.05
			f["vel"] = Vector3(v.x * 0.5, 0, v.z * 0.5)
		n.scale = Vector3.ONE * (float(f["life"]) / float(f["max"]))

func _popup(pos: Vector3, text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 44
	l.pixel_size = 0.008
	l.no_depth_test = true
	l.outline_size = 10
	l.position = pos
	world_root.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", pos.y + 0.9, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)

func _reveal() -> void:
	var pc := _cell_of(player.global_position)
	var r := 7
	for y in range(pc.y - r, pc.y + r + 1):
		for x in range(pc.x - r, pc.x + r + 1):
			if x < 0 or y < 0 or x >= MAP_W or y >= MAP_H:
				continue
			var i := _idx(x, y)
			if explored[i] == 1 or grid[i] == ROCK:
				continue
			if Vector2(x - pc.x, y - pc.y).length() > float(r):
				continue
			if _los(player.global_position, _cc(Vector2i(x, y))):
				explored[i] = 1
			elif grid[i] == CRACK:
				var a := _cc(Vector2i(x, y)) - player.global_position
				if a.length() < 6.0:
					explored[i] = 1

func _rand_cell_in(f: Dictionary) -> Vector2i:
	var r: Rect2i = f["rect"]
	for t in range(30):
		var c := Vector2i(randi_range(r.position.x, r.end.x - 1), randi_range(r.position.y, r.end.y - 1))
		if _walk(c):
			return c
	return Vector2i(-1, -1)

func _look_flat() -> Vector3:
	var l := -player.global_transform.basis.z
	l.y = 0.0
	return l.normalized()
