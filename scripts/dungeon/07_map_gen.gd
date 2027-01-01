extends "res://scripts/dungeon/06c_light_inv.gd"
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

var _ceil_k := 1.0   # множитель высоты потолков случайных комнат и коридоров (из биома)

func _carve(x: int, y: int, ch: float, cave := false) -> void:
	if not _inb(x, y):
		return
	var i := _idx(x, y)
	var k := 1.0 if corr_carving else _ceil_k
	if grid[i] == ROCK:
		grid[i] = FLOOR
		ceil_h[i] = maxf(ch * k, 2.4)
		cave_map[i] = 1 if cave else 0
		if corr_carving and corr_map.size() == grid.size():
			corr_map[i] = 1
	else:
		ceil_h[i] = maxf(ceil_h[i], maxf(ch * k, 2.4))

func _is_cave(x: int, y: int) -> bool:
	return cave_map[_idx(x, y)] == 1

func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

func _cc(c: Vector2i) -> Vector3:
	return Vector3((float(c.x) + 0.5) * CELL, _fh(c), (float(c.y) + 0.5) * CELL)

# высота пола клетки (у ям и пропастей — край, дно на 7 м ниже)
func _fh(c: Vector2i) -> float:
	if c.x < 0 or c.y < 0 or c.x >= MAP_W or c.y >= MAP_H or floor_h.is_empty():
		return 0.0
	return floor_h[c.y * MAP_W + c.x]

# дно клетки: у дыры/пропасти — глубоко внизу
func _bottom(c: Vector2i) -> float:
	var i := _idx(clampi(c.x, 0, MAP_W - 1), clampi(c.y, 0, MAP_H - 1))
	if hole_map.size() > i and hole_map[i] == 1:
		return _fh(c) - 7.0
	return _fh(c)

# точка на земле под p
func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, _walk_h(p), p.z)

# высота, на которой стоят в точке p: на лестничном марше — по наклону, иначе пол клетки
func _walk_h(p: Vector3) -> float:
	if surface:
		return _surf_h(p)   # надмир: земля по карте высот (07f_surface.gd)
	var c := _cell_of(p)
	if not flight_at.has(c):
		return _fh(c)
	var fl: Dictionary = flight_at[c]
	var d: Vector2i = fl["dir"]
	var fx := p.x / CELL - float(c.x)
	var fz := p.z / CELL - float(c.y)
	var t := fx if d.x > 0 else 1.0 - fx if d.x < 0 else fz if d.y > 0 else 1.0 - fz
	return lerpf(float(fl["top"]), float(fl["bot"]), clampf(t, 0.0, 1.0))

# связь лестницей/лианой между двумя соседними клетками
func _climb_key(a: Vector2i, b: Vector2i) -> Vector4i:
	if a.x < b.x or (a.x == b.x and a.y < b.y):
		return Vector4i(a.x, a.y, b.x, b.y)
	return Vector4i(b.x, b.y, a.x, a.y)

func _linked(a: Vector2i, b: Vector2i) -> bool:
	return climb_links.has(_climb_key(a, b))

# можно ли пройти из a в соседнюю b (up — на сколько можно подняться без лестницы)
func _can_step(a: Vector2i, b: Vector2i, up: float, down := 4.6) -> bool:
	if not _walk(b):
		return false
	var dh := _fh(b) - _fh(a)
	if dh <= up and dh >= -down:
		return true
	return _linked(a, b)

# случайные комнаты «как в Пещерах и залах»: сам стиль или смешанный с такими случайными комнатами
# ───── БИОМЫ ЯРУСОВ ─────
# Ярус клетки — по высоте пола (ярус 0 у старта, каждый следующий на zone_drop ниже).
func _zone_at(c: Vector2i) -> int:
	if zone_themes.size() <= 1:
		return 0
	return clampi(int(round(-_fh(c) / CFG.zone_drop)), 0, zone_themes.size() - 1)

func _theme_at(c: Vector2i) -> Dictionary:
	if surface and surf_bmap.size() == MAP_W * MAP_H and not surf_themes.is_empty():
		var cc := Vector2i(clampi(c.x, 0, MAP_W - 1), clampi(c.y, 0, MAP_H - 1))
		return surf_themes[mini(surf_bmap[_idx(cc.x, cc.y)], surf_themes.size() - 1)]
	return theme if zone_themes.size() <= 1 else zone_themes[_zone_at(c)]

func _biome_at(c: Vector2i) -> Dictionary:
	return biome if zone_biomes.size() <= 1 else zone_biomes[_zone_at(c)]

func _mobs_at(c: Vector2i) -> Array:
	var m: Array = _biome_at(c).get("mobs", [])
	return m if not m.is_empty() else (biome["mobs"] as Array)

# «Залы, а не пещеры» (файл биома → halls): ровные стены с текстурой, прямые коридоры, никаких нор и сосулек
func _halls() -> bool:
	return not surface and bool(biome.get("halls", false))

# стены из маленьких неровных кубиков (game_config → voxel_look); в биоме с залами — ровные
func _vox_walls() -> bool:
	return CFG.voxel_look and not _halls()

func _gen_style() -> int:
	return 1 if _halls() else CFG.gen_style

func _classic() -> bool:
	var g := _gen_style()
	return g == 0 or (g == 2 and CFG.mix_style == 0)

func _gen_map() -> void:
	var rng := gen_rng
	grid = PackedByteArray()
	grid.resize(MAP_W * MAP_H)
	grid.fill(ROCK)
	ceil_h = PackedFloat32Array()
	ceil_h.resize(MAP_W * MAP_H)
	ceil_h.fill(3.6)
	# biome → ceiling_height: высота обычного зала в метрах (3.6); коридоры и пещеры — в той же пропорции
	_ceil_k = float(biome.get("ceil", 3.6)) / 3.6
	cave_map = PackedByteArray()
	cave_map.resize(MAP_W * MAP_H)
	cave_map.fill(0)
	corr_map = PackedByteArray()
	corr_map.resize(MAP_W * MAP_H)
	corr_map.fill(0)
	floor_h = PackedFloat32Array()
	floor_h.resize(MAP_W * MAP_H)
	floor_h.fill(0.0)
	climb_links.clear()
	feats.clear()
	# План этажа: комнаты разных форм и коридоры между ними. Настройки — game_config → «Генератор подземелья».
	# Высоты (ярусы, лестницы, перепады в комнатах) раздаёт 08b_rooms.gd, здесь только план.
	var classic := _classic()
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.09
	var shapes := {"hall": CFG.shape_hall, "pillars": CFG.shape_pillars, "cross": CFG.shape_cross}
	if classic:
		shapes["round"] = CFG.shape_round
		shapes["cave"] = CFG.shape_cave
	var total := 0.0
	for k: String in shapes:
		total += float(shapes[k])
	var gap := CFG.room_gap if classic else maxi(CFG.room_gap, 2)
	var want := CFG.rooms_per_floor - 1 + mini(floor_level, 4)
	var tries := 0
	var boss_floor := _is_boss_floor()
	# «Готовые комнаты»: сцены из res://rooms (07c_prefabs.gd); если их нет — обычный генератор
	# доля prefab_share — готовые, остальное добирается случайными комнатами
	if _gen_style() == 3:
		_gen_noise_map(want)   # «Шумовые пещеры»: 07e_noise_caves.gd
		return
	var prefabs: bool = _prefab_mode() and _place_prefabs(want)
	if not prefabs:
		prefab_mask = PackedByteArray()
	else:
		gap = maxi(CFG.room_gap, 3)   # у готовой комнаты своя стена, между ними нужно место под коридор
	var cavern_tried := false
	while (feats.size() < want or not cavern_tried) and tries < 400:
		Loading.tick()
		tries += 1
		# большая пещера через все ярусы (game_config → «Большая пещера»): ставится второй, после старта
		if not cavern_tried and not feats.is_empty():
			cavern_tried = true
			if CFG.big_cavern and not boss_floor and rng.randf() < CFG.cavern_chance:
				_place_cavern(gap, noise, prefabs)
			continue
		var kind := "hall"
		var roll := rng.randf() * total
		for k: String in shapes:
			roll -= float(shapes[k])
			if roll < 0.0:
				kind = k
				break
		if feats.is_empty() or total <= 0.0:
			kind = "hall"
		var lo := mini(CFG.hall_size_min, CFG.hall_size_max)
		var hi := maxi(CFG.hall_size_min, CFG.hall_size_max)
		var w := rng.randi_range(lo, hi)
		var h := rng.randi_range(lo, hi)
		match kind:
			"cave":
				w = rng.randi_range(mini(CFG.cave_size_min, CFG.cave_size_max), maxi(CFG.cave_size_min, CFG.cave_size_max))
				h = rng.randi_range(mini(CFG.cave_size_min, CFG.cave_size_max), maxi(CFG.cave_size_min, CFG.cave_size_max))
			"round":
				w = rng.randi_range(mini(CFG.round_size_min, CFG.round_size_max), maxi(CFG.round_size_min, CFG.round_size_max))
				h = w
			"pillars":
				w = maxi(w, 8)
				h = maxi(h, 7)
			"cross":
				w = maxi(w, 7)
				h = maxi(h, 7)
		if boss_floor and feats.size() == want - 1 and not prefabs:
			kind = "round" if classic else "hall"
			w = 13
			h = 13
		var x := rng.randi_range(2, MAP_W - w - 3)
		var y := rng.randi_range(2, MAP_H - h - 3)
		var r := Rect2i(x, y, w, h)
		var ok := true
		for f: Dictionary in feats:
			if (f["rect"] as Rect2i).grow(gap).intersects(r):
				ok = false
				break
		if not ok:
			continue
		var f2 := {"rect": r, "kind": kind, "center": r.position + r.size / 2, "cells": 0}
		_carve_feature(f2, noise)
		if prefabs:
			f2["doors"] = [f2["center"]] as Array[Vector2i]   # коридор к случайной комнате идёт в её центр
			f2["ph"] = {}
		feats.append(f2)

	if prefabs:
		_connect_prefabs()

	if not prefabs:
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
		for k in range(rng.randi_range(mini(CFG.extra_loops_min, CFG.extra_loops_max), maxi(CFG.extra_loops_min, CFG.extra_loops_max))):
			var a2 := rng.randi() % feats.size()
			var b2 := rng.randi() % feats.size()
			if a2 != b2:
				_carve_tunnel(feats[a2]["center"], feats[b2]["center"], noise)

	# убираем недостижимые клетки
	start_cell = feats[0]["center"]
	_carve(start_cell.x, start_cell.y, 4.0)
	var dist := _bfs(start_cell, 9999)
	for y2 in range(MAP_H):
		Loading.tick()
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

# Большая пещера: пятно 14–18 клеток с неровным краем и потолком на 6.5 м выше края.
# Высоты (спираль по краю, уступы, дно с озером) раздаёт _shape_cavern в 08b_rooms.gd.
func _place_cavern(gap: int, noise: FastNoiseLite, prefabs: bool) -> bool:
	var lo := mini(CFG.cavern_size_min, CFG.cavern_size_max)
	var hi := maxi(CFG.cavern_size_min, CFG.cavern_size_max)
	for t in range(80):
		var s := gen_rng.randi_range(lo, hi) - t / 20   # не влезает — пробуем поменьше
		var w := s
		var h := s - gen_rng.randi_range(0, 2)
		if MAP_W - w - 3 < 2 or MAP_H - h - 3 < 2:
			continue
		var r := Rect2i(gen_rng.randi_range(2, MAP_W - w - 3), gen_rng.randi_range(2, MAP_H - h - 3), w, h)
		var ok := true
		for f: Dictionary in feats:
			if (f["rect"] as Rect2i).grow(gap).intersects(r):
				ok = false
				break
		if not ok:
			continue
		var cf := Vector2(r.position) + Vector2(r.size) * 0.5
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var e := Vector2((float(x) + 0.5 - cf.x) / (float(w) * 0.5), (float(y) + 0.5 - cf.y) / (float(h) * 0.5)).length()
				if e < 0.97 + noise.get_noise_2d(float(x) * 1.3, float(y) * 1.3) * 0.18:
					_carve(x, y, 6.5, true)
		var f2 := {"rect": r, "kind": "cavern", "center": r.position + r.size / 2, "cells": 0, "fixed_room": "cavern", "emult": 1.3}
		if prefabs:
			f2["doors"] = [f2["center"]] as Array[Vector2i]
			f2["ph"] = {}
		feats.append(f2)
		return true
	return false

func _carve_feature(f: Dictionary, noise: FastNoiseLite) -> void:
	var r: Rect2i = f["rect"]
	var kind: String = f["kind"]
	var rng := gen_rng
	match kind:
		"hall":
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					_carve(x, y, 4.0)
			# ниши и обвалы, чтобы зал не был идеальной коробкой (только «Пещеры и залы»)
			var niches := rng.randi_range(mini(CFG.hall_niches_min, CFG.hall_niches_max), maxi(CFG.hall_niches_min, CFG.hall_niches_max))
			if not _classic():
				niches = 0
			for k in range(niches):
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
			if _classic() and rng.randf() < CFG.hall_rubble_chance:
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
	corr_carving = true
	_carve_tunnel_main(a, b, noise)
	corr_carving = false

# ширина коридора в клетках (3 м → 2 клетки) и на сколько метров стена выступает внутрь с каждой стороны
func _corr_cells() -> int:
	return clampi(ceili(CFG.corridor_width / CELL - 0.001), 1, 3)

func _corr_inset() -> float:
	if not _vox_walls():
		return 0.0
	return clampf((float(_corr_cells()) * CELL - CFG.corridor_width) * 0.5, 0.0, 0.9)

# этаж локации 1..3 (дальше — как 3-й) → индекс для настроек «Этажи»
# длина марша на один ярус в клетках: не меньше flight_cells и такая, чтобы уклон был не круче flight_max_deg
func _flight_n() -> int:
	return maxi(CFG.flight_cells, int(ceil(CFG.zone_drop / (CELL * tan(deg_to_rad(CFG.flight_max_deg))) - 0.001)))

# глаза героя: откуда бьют, стреляют и строят (в виде от 3-го лица камера позади, а глаза — в голове)
func _eye() -> Vector3:
	return head.global_position if tp_on else cam.global_position

func _floor_idx() -> int:
	return clampi(run_floor - 1, 0, 2)

func _zones() -> int:
	if CFG.floor_progression and CFG.zones_by_floor.size() > _floor_idx():
		return clampi(CFG.zones_by_floor[_floor_idx()], 1, 4)
	return CFG.zones

# типы комнат, разрешённые на этом этаже (пусто — весь каталог): сначала список биома, потом game_config
func _floor_rooms() -> Array:
	var bl: Array = biome.get("rooms_f", [])
	if bl.size() > _floor_idx() and not (bl[_floor_idx()] as Array).is_empty():
		return bl[_floor_idx()]
	if not CFG.floor_progression:
		return []
	var cl: PackedStringArray = [CFG.rooms_floor_1, CFG.rooms_floor_2, CFG.rooms_floor_3][_floor_idx()]
	return Array(cl)

func _floor_prefabs() -> Array:
	var bl: Array = biome.get("prefabs_f", [])
	if bl.size() > _floor_idx():
		return bl[_floor_idx()]
	return []

# на сколько выступает стена коридора с этой стороны клетки. В ровной сетке кубы не режутся пополам:
# весь излишек (1 м при 3 м) уходит в сторону +x/+z, с другой стороны стена по клетке
func _corr_side_inset(d: Vector2i) -> float:
	var ins := _corr_inset()
	if ins <= 0.0:
		return 0.0
	if CFG.grid_cubes:
		return ins * 2.0 if (d.x > 0 or d.y > 0) else 0.0
	return ins

func _is_corr(c: Vector2i) -> bool:
	return corr_map.size() == grid.size() and _inb(c.x, c.y) and corr_map[_idx(c.x, c.y)] == 1

func _carve_tunnel_main(a: Vector2i, b: Vector2i, noise: FastNoiseLite) -> void:
	var rng := gen_rng
	if not _classic() or rng.randf() < CFG.straight_tunnels:
		# каменный коридор с поворотом (иногда двойной ширины); в «Коробках» — всегда, в одну клетку
		var ch: float = CFG.tunnel_height
		var wn := _corr_cells()
		var cave := not _classic() and rng.randf() < 0.5 and not _halls()   # в «Коробках» половина коридоров — пещерные (стены, сталактиты)
		var p := a
		var horiz_first := rng.randf() < 0.5
		var steps := 0
		while p != b and steps < 400:
			steps += 1
			for oy in range(wn):
				for ox in range(wn):
					_carve(p.x + ox, p.y + oy, ch, cave)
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
		_carve(b.x, b.y, ch, cave)
	else:
		# извилистая пещерная нора
		var pos := Vector2(a) + Vector2(0.5, 0.5)
		var tgt := Vector2(b) + Vector2(0.5, 0.5)
		var ang := (tgt - pos).angle()
		var guard := 0
		var prev := a
		var wn2 := _corr_cells()
		while pos.distance_to(tgt) > 1.0 and guard < 900:
			guard += 1
			var want := (tgt - pos).angle()
			ang = lerp_angle(ang, want, 0.22) + rng.randf_range(-CFG.burrow_wiggle, CFG.burrow_wiggle)
			pos += Vector2.from_angle(ang) * 0.7
			pos.x = clampf(pos.x, 2.0, float(MAP_W) - 3.0)
			pos.y = clampf(pos.y, 2.0, float(MAP_H) - 3.0)
			var cx := int(pos.x)
			var cy := int(pos.y)
			var hh: float = CFG.cave_tunnel_height + (noise.get_noise_2d(float(cx) * 2.0, float(cy) * 2.0) + 0.5) * CFG.burrow_height_var
			# без диагональных «щелей»: соединяем по стороне клетки
			if cx != prev.x and cy != prev.y:
				_carve(prev.x, cy, hh, true)
			_carve(cx, cy, hh, true)
			prev = Vector2i(cx, cy)
			# ширина норы: ещё клетки сбоку (на 3 м — одна, изредка две: нора неровная)
			var extra := wn2 - 1 + (1 if rng.randf() < 0.15 else 0)
			for e in range(1, extra + 1):
				var side := Vector2.from_angle(ang + PI * 0.5) * float(e) * (1.0 if e % 2 == 1 else -0.5)
				var sx := int(pos.x + side.x)
				var sy := int(pos.y + side.y)
				if sx != cx and sy != cy:
					_carve(sx, cy, hh, true)
				_carve(sx, sy, hh, true)
		_carve(prev.x, b.y, CFG.cave_tunnel_height + 0.2, true)
		var py := b.y
		var px := prev.x
		while px != b.x:
			px += signi(b.x - px)
			_carve(px, py, 4.0, true)
		var qy := prev.y
		while qy != b.y:
			qy += signi(b.y - qy)
			_carve(prev.x, qy, 4.0, true)

func _bfs(from: Vector2i, maxd: int, toward := false, up := 1.05) -> PackedInt32Array:
	# toward=false: куда можно дойти ИЗ from; toward=true: откуда можно прийти В from (поток для врагов)
	# Всё на индексах и локальных массивах: на надмире зовётся при каждом шаге героя на новую клетку,
	# через _walk/_fh/_can_step обход радиуса 34 стоил 10–20 мс кадра.
	var w := MAP_W
	var h := MAP_H
	var d := PackedInt32Array()
	d.resize(w * h)
	d.fill(-1)
	if not _walk(from):
		return d
	var gr := grid
	var fh := floor_h
	var has_fh := fh.size() == w * h
	var links := not climb_links.is_empty()
	var fenced := toward and not nomob_cells.is_empty()
	var rk := _rock_map
	var stones := toward and rk.size() == w * h
	var down := 4.6
	var q := PackedInt32Array()
	q.resize(mini(w * h, (2 * maxd + 1) * (2 * maxd + 1)))
	var qn := 1
	var i0 := from.y * w + from.x
	q[0] = i0
	d[i0] = 0
	var head_i := 0
	while head_i < qn:
		var ci := q[head_i]
		head_i += 1
		var cd := d[ci]
		if cd >= maxd:
			continue
		var cx := ci % w
		var cy := ci / w
		var ch := fh[ci] if has_fh else 0.0
		for k in 4:
			var nx := cx
			var ny := cy
			if k == 0:
				nx += 1
			elif k == 1:
				nx -= 1
			elif k == 2:
				ny += 1
			else:
				ny -= 1
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var ni := ny * w + nx
			if d[ni] >= 0 or gr[ni] != FLOOR:
				continue
			if fenced and nomob_cells.has(Vector2i(nx, ny)) or stones and rk[ni] == 2:
				continue
			var nh := fh[ni] if has_fh else 0.0
			var dh := (ch - nh) if toward else (nh - ch)
			var ok := dh <= up and dh >= -down
			if not ok and toward and surface and dh > up:
				ok = _slope_ok(Vector2i(nx, ny), Vector2i(cx, cy))
			if not ok and links:
				ok = _linked(Vector2i(cx, cy), Vector2i(nx, ny))
			if ok:
				d[ni] = cd + 1
				if qn >= q.size():
					q.resize(q.size() * 2)
				q[qn] = ni
				qn += 1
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
	closet_cells.clear()
	var out: Array[Dictionary] = []
	var want := CFG.closets_base + mini(floor_level, CFG.closets_extra_max)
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
			if not _inb(pc.x, pc.y) or (prefab_mask.size() > 0 and prefab_mask[_idx(pc.x, pc.y)] == 1):
				ok = false
			for s in [-1, 1]:
				if _tile(pc + side * s) != ROCK:
					ok = false
		for yy in range(-2, 3):
			for xx in range(-2, 3):
				var cc := room_c + Vector2i(xx, yy)
				if not _inb(cc.x, cc.y) or _tile(cc) != ROCK:
					ok = false
				elif prefab_mask.size() > 0 and prefab_mask[_idx(cc.x, cc.y)] == 1:
					ok = false   # не врезаться в комнату-заготовку
		if not ok:
			continue
		var secret := rng.randf() < 0.45
		var fh0 := _fh(c)   # тайник на высоте прохода, от которого отходит (в шумовых пещерах пол не на нуле)
		for k in range(1, plen + 1):
			var pc2 := c + d * k
			_carve(pc2.x, pc2.y, 3.0)
			floor_h[_idx(pc2.x, pc2.y)] = fh0
			closet_cells[pc2] = true
		for yy in range(-1, 2):
			for xx in range(-1, 2):
				_carve(room_c.x + xx, room_c.y + yy, 3.2)
				floor_h[_idx(room_c.x + xx, room_c.y + yy)] = fh0
				closet_cells[room_c + Vector2i(xx, yy)] = true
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
	if _vox_walls() or surface:
		_lk_prepare()   # воксельный вид: 07d_voxel_look.gd
	for cy in range(0, MAP_H, 8):
		for cx in range(0, MAP_W, 8):
			Loading.tick()
			_make_chunk(Vector2i(cx, cy))

func _make_chunk(key: Vector2i) -> void:
	if surface:
		_make_chunk_surf(key)   # надмир: свой быстрый построитель (07f_surface.gd)
		return
	if _vox_walls():
		_make_chunk_vox(key)
		return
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

func _wall_face(st: SurfaceTool, x: int, y: int, d: Vector2i, lo: float, hi: float, cavey: bool, wcol: Color, ccol: Color, ore: int, dark_below := -999.0) -> void:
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
		var bc := _shade(ccol if cavey else wcol, x * 4 + d.x, y * 4 + d.y, k + int(band * 3.0 + 40.0), 0.32 if cavey else 0.2)
		if not cavey and k % 2 == 1:
			bc = bc.darkened(0.06)
		if band < dark_below - 0.01:
			bc = bc.darkened(clampf((dark_below - band) / 7.0, 0.0, 1.0) * 0.85)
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

# Каждая открытая клетка — «столб» пустоты от дна до потолка. Стенки рисуем там, где соседний столб
# не перекрывает наш: снизу — уступ (сосед выше), сверху — перемычка (у соседа потолок ниже), камень — целиком.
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
			if zone_themes.size() > 1 or surface:
				var zt := _theme_at(Vector2i(x, y))
				fcol = zt["floor"]
				wcol = zt["wall"]
				ccol = zt["cave"]
			var h := ceil_h[i]
			var f := floor_h[i]
			var cavey := _is_cave(x, y)
			var hole := hole_map.size() > i and hole_map[i] == 1
			var b := f - 7.0 if hole else f
			var x0 := float(x) * CELL
			var z0 := float(y) * CELL
			var x1 := x0 + CELL
			var z1 := z0 + CELL
			if not hole:
				# пол: в залах — плитка, в пещерах — неровный камень
				var fc := _shade(fcol, x, y, 0, 0.25)
				if not cavey and (x + y) % 2 == 0:
					fc = fc.darkened(0.08)
				_quad(st, Vector3(x0, f, z0), Vector3(x1, f, z0), Vector3(x1, f, z1), Vector3(x0, f, z1), Vector3.UP, fc)
			else:
				_quad(st, Vector3(x0, b, z0), Vector3(x1, b, z0), Vector3(x1, b, z1), Vector3(x0, b, z1), Vector3.UP, Color(0.02, 0.015, 0.02))
			var cc := _shade((ccol if cavey else wcol).darkened(0.35), x, y, 1, 0.3)
			if not surface:   # наверху потолка нет — небо
				_quad(st, Vector3(x0, h, z0), Vector3(x0, h, z1), Vector3(x1, h, z1), Vector3(x1, h, z0), Vector3.DOWN, cc)
			for d: Vector2i in N4:
				var nc := Vector2i(x, y) + d
				var nt := _tile(nc)
				if nt == ROCK:
					if vox_cells.has(nc):
						continue   # разбитую стену рисуют её воксели
					var ore := 0
					if _inb(nc.x, nc.y) and ore_map.size() > 0:
						ore = ore_map[_idx(nc.x, nc.y)]
					_wall_face(st, x, y, d, b, h, cavey, wcol, ccol, ore, f if hole else -999.0)
					continue
				var ni := _idx(nc.x, nc.y)
				var nb := _bottom(nc)
				var nh := ceil_h[ni]
				if nb > b + 0.001:
					_wall_face(st, x, y, d, b, minf(nb, h), cavey, wcol, ccol, 0, f if hole else -999.0)
				if nh < h - 0.001:
					_wall_face(st, x, y, d, maxf(nh, b), h, cavey, wcol, ccol, 0)
	return any

func _build_collision() -> void:
	coll_floor.clear()
	if is_instance_valid(coll_body):
		coll_body.queue_free()
	var body := StaticBody3D.new()
	coll_body = body
	world_root.add_child(body)
	# «пол бездны» для обломков (слой 2 — герой и враги его не замечают)
	var fl := StaticBody3D.new()
	fl.collision_layer = 2
	fl.collision_mask = 0
	fl.position.y = -40.0
	var fcs := CollisionShape3D.new()
	fcs.shape = WorldBoundaryShape3D.new()
	fl.add_child(fcs)
	body.add_child(fl)
	for y in range(MAP_H):
		var x := 0
		while x < MAP_W:
			var c := Vector2i(x, y)
			var t := _tile(c)
			if t == ROCK and _touches_open(c):
				# стена: высокий столб
				var x2 := x
				while x2 + 1 < MAP_W and _tile(Vector2i(x2 + 1, y)) == ROCK and _touches_open(Vector2i(x2 + 1, y)):
					x2 += 1
				_coll_box(body, x, x2, y, -40.0, 40.0)
				x = x2 + 1
			elif t != ROCK and not (hole_map.size() > 0 and hole_map[_idx(x, y)] == 1):
				# пол: от глубины до высоты клетки, соседи с той же высотой — одним ящиком
				var fh := _fh(c)
				var x3 := x
				while x3 + 1 < MAP_W:
					var n := Vector2i(x3 + 1, y)
					if _tile(n) == ROCK or hole_map[_idx(n.x, n.y)] == 1 or absf(_fh(n) - fh) > 0.01:
						break
					x3 += 1
				var rcs := _coll_box(body, x, x3, y, -40.0, fh)
				for xx in range(x, x3 + 1):
					coll_floor[Vector2i(xx, y)] = {"cs": rcs, "x0": x, "x1": x3}
				x = x3 + 1
			else:
				x += 1
	_corr_walls(body)

# коридор уже сетки (3 м в двух клетках): у каменных сторон клеток коридора — тонкая стена толщиной corridor_inset
func _corr_walls(body: Node3D) -> void:
	var ins := _corr_inset()
	if ins <= 0.01 or corr_map.size() != grid.size():
		return
	for y in range(MAP_H):
		for x in range(MAP_W):
			var c := Vector2i(x, y)
			if not _is_corr(c) or _tile(c) == ROCK:
				continue
			var cx := (float(x) + 0.5) * CELL
			var cz := (float(y) + 0.5) * CELL
			for d: Vector2i in N4:
				if _tile(c + d) != ROCK:
					continue
				ins = _corr_side_inset(d)
				if ins <= 0.01:
					continue
				var cs := CollisionShape3D.new()
				var sh := BoxShape3D.new()
				if d.x != 0:
					sh.size = Vector3(ins, 80.0, CELL)
					cs.position = Vector3(cx + float(d.x) * (CELL - ins) * 0.5, 0.0, cz)
				else:
					sh.size = Vector3(CELL, 80.0, ins)
					cs.position = Vector3(cx, 0.0, cz + float(d.y) * (CELL - ins) * 0.5)
				cs.shape = sh
				body.add_child(cs)

func _coll_box(body: Node3D, x: int, x2: int, y: int, lo: float, hi: float) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	var span := float(x2 - x + 1) * CELL
	sh.size = Vector3(span, hi - lo, CELL)
	cs.shape = sh
	cs.position = Vector3(float(x) * CELL + span * 0.5, (hi + lo) * 0.5, (float(y) + 0.5) * CELL)
	body.add_child(cs)
	return cs

# пол одной клетки поменял высоту: режем ящик ряда на части (слева, сама клетка, справа) — без полной пересборки
func _coll_set_floor(c: Vector2i) -> void:
	if not coll_floor.has(c) or not is_instance_valid(coll_body):
		_build_collision()
		return
	var info: Dictionary = coll_floor[c]
	var cs: CollisionShape3D = info["cs"]
	var x0: int = info["x0"]
	var x1: int = info["x1"]
	if is_instance_valid(cs):
		cs.queue_free()
	var parts: Array = [[x0, c.x - 1], [c.x, c.x], [c.x + 1, x1]]
	for pr: Array in parts:
		var a: int = pr[0]
		var b: int = pr[1]
		if b < a:
			continue
		var ncs := _coll_box(coll_body, a, b, c.y, -40.0, _fh(Vector2i(a, c.y)))
		for xx in range(a, b + 1):
			coll_floor[Vector2i(xx, c.y)] = {"cs": ncs, "x0": a, "x1": b}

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
	m.mesh = AnimeBuild.small(size, 0.12)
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
	var b := _static_box(Vector3(p.x, p.y + h * 0.5, p.z), Vector3(CELL, h, CELL))
	crack_nodes[c] = b
	if _vox_walls():
		return   # в воксельном виде трещина — кубики чуть светлее камня (07d_voxel_look.gd), здесь только коллизия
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
	if _vox_walls():
		var keys := {}
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var nc := c + Vector2i(dx, dy)
				keys[Vector2i(clampi(nc.x, 0, MAP_W - 1) / 8 * 8, clampi(nc.y, 0, MAP_H - 1) / 8 * 8)] = true
		for key: Vector2i in keys.keys():
			_make_chunk(key)

func _spawn_torch(c: Vector2i, d: Vector2i, col: Color) -> void:
	# факел — сцена scenes/entities/torch.tscn (картинка и свет правятся в ней)
	var p := _cc(c) + Vector3(d.x, 0, d.y) * (CELL * 0.5 - 0.12)
	var root := _inst("res://scenes/entities/torch.tscn")
	if root == null:
		return
	root.position = Vector3(p.x, p.y + 2.0, p.z)
	root.set_meta("fixed_yaw", atan2(-float(d.x), -float(d.y)))
	world_root.add_child(root)
	var l := root.get_node_or_null("Light") as OmniLight3D
	if l != null:
		l.position = Vector3(-d.x, 0.0, -d.y) * l.position.length()
		l.light_color = col
		torch_lights.append(l)

## бочки и ящики стоят строго по сетке: одна на клетку, и никогда две рядом
func _barrel_near(c: Vector2i) -> bool:
	for b: Dictionary in barrels:
		var bc := _cell_of(b["pos"])
		if absi(bc.x - c.x) <= 1 and absi(bc.y - c.y) <= 1:
			return true
	return false

func _spawn_barrel(c: Vector2i, _offset := Vector3.ZERO, crate := false, explosive := false) -> bool:
	if not _walk(c) or _barrel_near(c) or _has_prop(c):
		return false
	var p := _cc(c)
	if not crate and not explosive:
		explosive = randf() < CFG.explosive_share
	var path := "res://scenes/entities/%s.tscn" % ("crate" if crate else ("barrel_explosive" if explosive else "barrel"))
	var b := _inst(path)
	if b == null:
		return false
	b.position = p
	b.rotation.y = randf() * TAU
	world_root.add_child(b)
	barrels.append({"node": b, "pos": p + Vector3(0, 0.5, 0), "explosive": explosive, "crate": crate})
	return true

func _spawn_chest(c: Vector2i, quality: int, _face := Vector2i.ZERO) -> void:
	# сундук — сцена scenes/entities/chest.tscn (Sprite — закрытый, Open — открытый)
	if _has_prop(c):
		c = _spot_near(c, false)   # на месте уже что-то стоит — ставим рядом
		if c.x < 0:
			return
	var p := _cc(c)
	var b := _inst("res://scenes/entities/chest.tscn")
	b.position = p
	world_root.add_child(b)
	var spr := b.get_node_or_null("Sprite") as Sprite3D
	if spr != null and quality >= 2:
		spr.modulate = Color(1.0, 0.85, 1.0)
	interacts.append({
		"kind": "chest", "pos": p + Vector3(0, 0.5, 0), "node": b, "lid": b,
		"sprite": spr, "quality": quality, "open": false
	})

func _spawn_mushrooms(c: Vector2i, col: Color, lit: bool) -> void:
	var base := _cc(c)
	for k in range(randi_range(2, 4)):
		var p := base + Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7))
		var hgt := randf_range(0.15, 0.45)
		_mesh_box(world_root, p + Vector3(0, hgt * 0.5, 0), Vector3(0.1, hgt, 0.1), col.darkened(0.55))   # ножка в цвет шляпки, не белая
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

# клетка занята: ступени, сундук/алтарь/торговец/люк (interacts), бочка, низ или верх лестницы/лианы
func _has_prop(c: Vector2i) -> bool:
	if flight_at.has(c):
		return true   # на ступенях ничего не ставим
	for it: Dictionary in interacts:
		if _cell_of(it["pos"]) == c:
			return true
	for b: Dictionary in barrels:
		if _cell_of(b["pos"]) == c:
			return true
	for cz: Dictionary in climbs:
		if cz.get("a") == c or cz.get("b") == c:
			return true
	return false

# свободная клетка для вещи рядом с c: пол, не лужа, не яма, ничего не стоит, высота как у c (не через обрыв)
func _spot_near(c: Vector2i, avoid_closets := true) -> Vector2i:
	var h := _fh(c) if _inb(c.x, c.y) else 0.0
	for r in range(0, 5):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var n := c + Vector2i(x, y)
				if not _walk(n) or n == start_cell or n == stairs_cell:
					continue
				var i := _idx(n.x, n.y)
				if pool_map[i] == 1 or (hole_map.size() > i and hole_map[i] == 1) or absf(_fh(n) - h) > 0.01:
					continue
				if avoid_closets and closet_cells.has(n) and n != c:
					continue
				if _has_prop(n):   # последней: перебирает все предметы мира
					continue
				return n
	return Vector2i(-1, -1)

func _los(a: Vector3, b: Vector3) -> bool:
	var d := b - a
	var l := Vector2(d.x, d.z).length()
	var steps := int(l / 0.5) + 1
	for i in range(1, steps):
		var t := float(i) / float(steps)
		var p := a + d * t
		var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		var lt := _tile(c)
		if lt != FLOOR and lt != CHASM:
			return false
		# уступы и перемычки тоже закрывают обзор
		if p.y < (_surf_raw(p.x, p.z) if surface else _bottom(c)) - 0.25 or p.y > ceil_h[_idx(c.x, c.y)] + 0.1:
			return false
	return _phys_clear(a, b)

# надмир: дома, скалы, деревья — физические тела; за ними враг не видит и не стреляет
func _phys_clear(a: Vector3, b: Vector3) -> bool:
	if not surface or player == null or a.distance_squared_to(b) < 0.01:
		return true
	var rq := PhysicsRayQueryParameters3D.create(a, b)
	rq.exclude = [player.get_rid()]
	rq.collision_mask = SEE_MASK
	var rh := player.get_world_3d().direct_space_state.intersect_ray(rq)
	return rh.is_empty() or rh["collider"] is CharacterBody3D

# строгая линия выстрела: шаг 0.2 м (не срезает углы клеток по диагонали) и не ближе margin к камню —
# в воксельном виде стены выступают в проход до wall_in, у коридоров уже сетки — ещё на corridor_inset
func _los_shot(a: Vector3, b: Vector3) -> bool:
	var d := b - a
	var l := d.length()
	var steps := int(l / 0.2) + 1
	var m := _shot_margin()
	for i in range(1, steps):
		var p := a + d * (float(i) / float(steps))
		if not _shot_free(p, m):
			return false
	return _phys_clear(a, b)

func _shot_margin() -> float:
	return 0.3 if _vox_walls() else 0.05

# точка свободна для снаряда: клетка открыта, по высоте между полом и потолком и не вплотную к камню
func _shot_free(p: Vector3, m: float) -> bool:
	var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	var lt := _tile(c)
	if lt != FLOOR and lt != CHASM:
		return false
	if p.y < _bottom(c) - 0.25 or p.y > ceil_h[_idx(c.x, c.y)] + 0.1:
		return false
	var lx := p.x - float(c.x) * CELL
	var lz := p.z - float(c.y) * CELL
	var corr := _is_corr(c)
	for dd: Vector2i in N8:
		var nt := _tile(c + dd)
		if nt == FLOOR or nt == CHASM:
			continue
		var ax := 0.0
		var az := 0.0
		if dd.x == 1: ax = CELL - lx
		elif dd.x == -1: ax = lx
		if dd.y == 1: az = CELL - lz
		elif dd.y == -1: az = lz
		var dist := sqrt(ax * ax + az * az) if (dd.x != 0 and dd.y != 0) else ax + az
		if dist < m + (_corr_side_inset(dd) if corr and (dd.x == 0 or dd.y == 0) else 0.0):
			return false
	return true

func _free_at(p: Vector3, rad: float) -> bool:
	for o in [Vector2(-rad, -rad), Vector2(rad, -rad), Vector2(-rad, rad), Vector2(rad, rad)]:
		var q := Vector2(p.x, p.z) + (o as Vector2)
		if not _walk(Vector2i(floori(q.x / CELL), floori(q.y / CELL))):
			return false
	return true

# то же для существа на высоте from_h: не залезает выше climb (кроме лестниц) и не прыгает в обрывы глубже drop
# пол для врагов: в луже/озере — уровень жидкости (бредут по воде и выходят на берег, а не застревают на дне)
func _efh(c: Vector2i) -> float:
	if _inb(c.x, c.y) and pool_map.size() > 0 and pool_map[_idx(c.x, c.y)] == 1 and liquid_lvl.has(c):
		return float(liquid_lvl[c])
	return _fh(c)

func _free_at_h(p: Vector3, rad: float, from_c: Vector2i, climb: float, drop: float) -> bool:
	var fh := _efh(from_c)
	for o in [Vector2(-rad, -rad), Vector2(rad, -rad), Vector2(-rad, rad), Vector2(rad, rad), Vector2.ZERO]:
		var q := Vector2(p.x, p.z) + (o as Vector2)
		var c := Vector2i(floori(q.x / CELL), floori(q.y / CELL))
		if not _walk(c) or (c != from_c and nomob_cells.has(c)):
			return false
		if c == from_c:
			continue
		var dh := _efh(c) - fh
		if (dh > climb and not _slope_ok(from_c, c) or dh < -drop) and not _linked(from_c, c):
			return false
	return true

# НАДМИР: склон между соседними клетками, по которому герой идёт ногами, — не уступ: идут и враги. Высота клетки одна на 2 м,
# поэтому на косогоре соседняя клетка «выше на метр», и враги упирались в ступеньку, которой на земле нет
const SLOPE := 1.15              # подъём на метр пути, ~49°
var _slope_memo := {}            # пара клеток → пологий ли подъём

func _slope_ok(a: Vector2i, b: Vector2i) -> bool:
	if not surface:
		return false
	var key := (_idx(a.x, a.y) << 24) | _idx(b.x, b.y)
	var was: Variant = _slope_memo.get(key)
	if was != null:
		return was
	var p := _cc(a)
	var q := _cc(b)
	var n := 4
	var most := Vector2(q.x - p.x, q.z - p.z).length() / n * SLOPE
	var ok := _fh(b) - _fh(a) <= most * n
	var h := _surf_raw(p.x, p.z)
	for i in range(1, n + 1):
		var g := p.lerp(q, float(i) / n)
		var h2 := _surf_raw(g.x, g.z)
		ok = ok and h2 - h <= most
		h = h2
	_slope_memo[key] = ok
	return ok

func _slide(p: Vector3, mv: Vector3, rad: float, climb := 99.0, drop := 99.0) -> Vector3:
	var fc := _cell_of(p)
	var hcheck := climb < 90.0 or drop < 90.0
	var nx := p + Vector3(mv.x, 0, 0)
	if (_free_at_h(nx, rad, fc, climb, drop) if hcheck else _free_at(nx, rad)):
		p = nx
	var nz := p + Vector3(0, 0, mv.z)
	if (_free_at_h(nz, rad, fc, climb, drop) if hcheck else _free_at(nz, rad)):
		p = nz
	return p

# КАМНИ. В карте клеток их нет, поэтому враги, друзья и зверьки щупают сам камень: шар на высоте пояса.
# Новому большому камню дай слой: body.collision_layer = 1 | ROCK_LAYER, и его начнут обходить.
# Камень ниже ROCK_STEP им не помеха — перешагивают
const ROCK_STEP := 0.45
var _rock_ball: SphereShape3D
var _rock_q: PhysicsShapeQueryParameters3D

func _in_rock(p: Vector3, r: float) -> bool:
	if not surface or player == null:
		return false
	if _rock_q == null:
		_rock_ball = SphereShape3D.new()
		_rock_q = PhysicsShapeQueryParameters3D.new()
		_rock_q.shape = _rock_ball
		_rock_q.collision_mask = ROCK_LAYER
	r = clampf(r, 0.2, 0.7)
	_rock_ball.radius = r
	var h := _surf_raw(p.x, p.z)      # на склоне высота ног запаздывает: считаем от земли, пока он не в прыжке и не на мосту
	_rock_q.transform.origin = Vector3(p.x, (p.y if p.y > h + 1.2 else h) + ROCK_STEP + r, p.z)
	return not player.get_world_3d().direct_space_state.intersect_shape(_rock_q, 1).is_empty()

# клетки, занятые камнем: 0 — ещё не щупали, 1 — свободно, 2 — камень. Щупает понемногу вокруг героя, кольцами от него
var _rock_map := PackedByteArray()
var _rock_i := 0
const ROCK_FAR := 20       # клеток
const ROCK_PER := 24       # проб за кадр: около 0.1 мс

func _rock_tick(pc: Vector2i) -> void:
	if not surface:
		return
	if _rock_map.size() != MAP_W * MAP_H:
		_rock_map.resize(MAP_W * MAP_H)
		_rock_map.fill(0)
	var left := ROCK_PER
	var side := ROCK_FAR * 2 + 1
	for k in 240:      # уже известные пролистывает быстро
		_rock_i = (_rock_i + 1) % (side * side)
		var x := pc.x - ROCK_FAR + _rock_i % side
		var y := pc.y - ROCK_FAR + _rock_i / side
		if x < 0 or y < 0 or x >= MAP_W or y >= MAP_H or _rock_map[y * MAP_W + x] != 0:
			continue
		_rock_map[y * MAP_W + x] = 2 if _in_rock(Vector3((x + 0.5) * CELL, 0.0, (y + 0.5) * CELL), 0.35) else 1
		left -= 1
		if left == 0:
			break

func _update_flow(delta: float) -> void:
	flow_t -= delta
	var pc := _cell_of(player.global_position)
	if flow_from.x == -999:
		_slope_memo.clear()   # мир другой или землю меняли
		_rock_map.clear()
	_rock_tick(pc)
	if pc != flow_from or flow_t <= 0.0:
		flow_from = pc
		flow_t = 0.6
		_flow_old = true   # считаем, только когда кто-то погонится: обход ~5 мс, а гонятся редко

var _flow_old := false

func _path_dir(from: Vector3) -> Vector3:
	if _flow_old:
		_flow_old = false
		flow = _bfs(flow_from, 34, true, 0.7)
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
		if d.x != 0 and d.y != 0 and (absf(_fh(n) - _fh(c)) > 0.01 or absf(_fh(c + Vector2i(d.x, 0)) - _fh(c)) > 0.01 or absf(_fh(c + Vector2i(0, d.y)) - _fh(c)) > 0.01):
			continue
		if not _can_step(c, n, 0.7) and not (_fh(n) > _fh(c) and _slope_ok(c, n)):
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

func _explode(pos: Vector3, who := "взрыв") -> void:
	Audio.play("explosion", pos)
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
		last_hit_by = who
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
		if i >= barrels.size():   # список мог очиститься посреди цикла (смерть героя, новый этаж)
			continue
		var b: Dictionary = barrels[i]
		if b.has("boom"):
			b["boom"] = float(b["boom"]) - delta
			if float(b["boom"]) <= 0.0:
				_break_barrel(i)
				return

func _scatter(pos: Vector3) -> Vector3:
	var c0 := _cell_of(pos)
	for t in range(6):
		var p := pos + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8))
		if _free_at(p, 0.2) and absf(_fh(_cell_of(p)) - _fh(c0)) < 0.1:
			return _ground(p)
	return _ground(pos)

func _burst(pos: Vector3, col: Color, n: int, spd := 4.0) -> void:
	if fx.size() > 240:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	if Vanish.on():
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_fx_add(pos, mat, fx_mesh, n, spd, 0.75, 0.0)
		return
	for i in range(n):
		var m := MeshInstance3D.new()
		m.mesh = fx_mesh
		m.material_override = mat
		m.position = pos
		world_root.add_child(m)
		fx.append({"node": m, "life": 0.55, "max": 0.55,
			"vel": Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) * spd})

# крошки, которые не сжимаются, а гаснут: размер у каждой свой и до конца один. spin — кувыркаются (щепки)
func _fx_add(pos: Vector3, mat: StandardMaterial3D, mesh: Mesh, n: int, spd: float, life: float, spin: float) -> void:
	for i in range(n):
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = mat
		m.position = pos
		m.scale = Vector3.ONE * (randf_range(0.6, 1.2) if spin > 0.0 else randf_range(0.25, 0.65))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(m)
		var f := {"node": m, "life": life, "max": life, "mat": mat,
			"vel": Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) * spd}
		if spin > 0.0:
			m.rotation = Vector3(randf(), randf(), randf()) * TAU
			f["spin"] = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spin
		fx.append(f)

# щепки: плоские лучины летят, кувыркаются, ложатся на землю и ещё лежат
var _chip_mesh: BoxMesh
func _chips(pos: Vector3, col: Color, n: int, spd := 3.0) -> void:
	if not Vanish.on():
		_burst(pos, col, n, spd)
		return
	if fx.size() > 240:
		return
	if _chip_mesh == null:
		_chip_mesh = BoxMesh.new()
		_chip_mesh.size = Vector3(0.05, 0.018, 0.2)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 1.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	_fx_add(pos, mat, _chip_mesh, n, spd, randf_range(3.0, 4.5), 14.0)

# искра живого огня: поднимается, качается и гаснет
func _spark_up(pos: Vector3, col: Color) -> void:
	if not Vanish.on():
		_burst(pos, col, 1, 0.8)
		return
	if fx.size() > 240:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r * 1.6, col.g * 1.6, col.b * 1.6)
	_fx_add(pos, mat, fx_mesh, 1, 0.25, 1.1, 0.0)
	var f: Dictionary = fx.back()
	f["up"] = true
	(f["node"] as Node3D).scale *= 0.35
	f["vel"] = Vector3(randf_range(-0.2, 0.2), randf_range(0.5, 0.9), randf_range(-0.2, 0.2))

func _update_fx(delta: float) -> void:
	for i in range(fx.size() - 1, -1, -1):
		if i >= fx.size():   # список мог очиститься посреди цикла (смерть героя, новый этаж)
			continue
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
		if f.has("up"):
			v.x += sin(_t * 9.0 + n.position.y * 6.0) * delta * 1.5
		else:
			v.y -= 9.0 * delta
		f["vel"] = v
		n.position += v * delta
		var gy := _fh(_cell_of(n.position)) + 0.05
		if n.position.y < gy and n.position.y > gy - 0.6:
			n.position.y = gy
			f["vel"] = Vector3(v.x * 0.5, 0, v.z * 0.5)
			if f.has("spin"):      # легла плашмя
				f.erase("spin")
				n.rotation = Vector3(randf_range(-0.15, 0.15), n.rotation.y, randf_range(-0.15, 0.15))
		if f.has("mat"):
			if f.has("spin"):
				n.rotation += (f["spin"] as Vector3) * delta
			(f["mat"] as StandardMaterial3D).albedo_color.a = smoothstep(0.0, 0.45 if float(f["max"]) < 2.0 else 0.2, float(f["life"]) / float(f["max"]))
			continue
		n.scale = Vector3.ONE * (float(f["life"]) / float(f["max"]))

# сцена из res://scenes/entities (кэшируется)
func _inst(path: String) -> Node3D:
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path) if ResourceLoader.exists(path) else null
	var ps: PackedScene = _scene_cache[path]
	if ps == null:
		return null
	return ps.instantiate() as Node3D

func _dmg_popup(pos: Vector3, text: String, col: Color) -> void:
	if CFG.damage_numbers:
		_popup_raw(pos, text, col)

func _popup(pos: Vector3, text: String, col: Color) -> void:
	# всплывающие надписи выключены по умолчанию (game_config → Интерфейс → text_popups)
	if CFG.text_popups:
		_popup_raw(pos, text, col)

func _popup_raw(pos: Vector3, text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.layers = LAYER_MARKS
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 24
	l.pixel_size = 0.006
	l.no_depth_test = true
	l.outline_size = 6
	WorldText.on_top(l)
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
		var c := Vector2i(gen_rng.randi_range(r.position.x, r.end.x - 1), gen_rng.randi_range(r.position.y, r.end.y - 1))
		if _walk(c):
			return c
	return Vector2i(-1, -1)

# куда целится игрок: от первого лица — взгляд камеры; при свободной камере от третьего лица — луч из камеры
# в точку под прицелом, направление считается от глаз героя (иначе выстрел уходит вбок или назад)
func _aim_dir(exact := false) -> Vector3:
	if _lock_valid():
		return (_lock_point() - _eye()).normalized()   # захват цели: прямо во врага
	if _ro_on():
		return _ro_aim(exact)   # камера как в Ragnarok: к курсору
	if not _orbit_on():
		return -cam.global_transform.basis.z
	var d := -(Basis(Vector3.UP, orb_yaw) * Basis(Vector3.RIGHT, orb_pitch)).z
	var from := orb_pos if orb_pos != Vector3.ZERO else _eye()
	var q := PhysicsRayQueryParameters3D.create(from, from + d * 80.0)
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	var tgt: Vector3 = hit["position"] if not hit.is_empty() else from + d * 80.0
	var a := tgt - _eye()
	if a.length() < 1.0 or a.normalized().dot(d) < 0.2:
		return d   # цель вплотную или за спиной у героя — просто по взгляду камеры
	return a.normalized()

func _look_flat() -> Vector3:
	var l := -player.global_transform.basis.z
	l.y = 0.0
	return l.normalized()

# картинка предмета обстановки из res://sprites/<name>.png (нет файла — null)
func _prop_tex(sname: String) -> Texture2D:
	var path := SPR + sname + ".png"
	if tcache.has(path):
		return tcache[path]
	var tx: Texture2D = load(path) if ResourceLoader.exists(path) else null
	tcache[path] = tx
	return tx
