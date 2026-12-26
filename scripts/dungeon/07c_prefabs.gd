extends "res://scripts/dungeon/07b_voxel_walls.gd"
# ГЛУБИНЫ · подземелье · ГОТОВЫЕ КОМНАТЫ (стиль генератора «Готовые комнаты»)
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).
#
# Комнаты рисуются в редакторе Godot: сцены RoomPrefab в папке res://rooms (scripts/levels/room_prefab.gd).
# Генератор: стартовая комната → комната выхода подальше от неё → остальные случайно, с поворотом и отражением.
# Коридоры прокладываются поиском пути от прохода «+» одной комнаты к проходу другой, в обход чужих комнат.
# Высоты пола из сцены прибавляются к высоте яруса в _shape_rooms (08b_rooms.gd), объекты ставятся
# после геометрии (_spawn_prefab_marks), пропасти и мосты — после пропастей генератора (_apply_prefab_holes).

const PREFAB_FURNISH := ["hall", "nest", "gauntlet", "vault", "arena", "barracks", "library", "shrine", "collapsed", "grove"]

func _prefab_mode() -> bool:
	return CFG.gen_style == 2 or Game.test_room != ""

# все комнаты из папки (разбор сцен — один раз за игру)
func _prefab_list() -> Array[Dictionary]:
	if not prefab_cache.is_empty():
		return prefab_cache
	for path in Game._list_res(CFG.prefab_folder):
		if path.get_file().begins_with("_") or not path.ends_with(".tscn"):
			continue
		var ps := load(path) as PackedScene
		if ps == null:
			continue
		var n := ps.instantiate()
		if n is RoomPrefab:
			var d: Dictionary = (n as RoomPrefab).to_prefab()
			if not d.is_empty():
				prefab_cache.append(d)
		n.free()
	return prefab_cache

func _prefab_by_path(path: String) -> Dictionary:
	for d: Dictionary in _prefab_list():
		if String(d["path"]) == path:
			return d
	var ps := load(path) as PackedScene
	if ps != null:
		var n := ps.instantiate()
		var d2: Dictionary = (n as RoomPrefab).to_prefab() if n is RoomPrefab else {}
		n.free()
		return d2
	return {}

# поворот/отражение клетки внутри комнаты размера sz
func _prefab_xf(c: Vector2i, sz: Vector2i, rot: int, flip: bool) -> Vector2i:
	var p := Vector2i(sz.x - 1 - c.x, c.y) if flip else c
	match rot:
		1: return Vector2i(sz.y - 1 - p.y, p.x)
		2: return Vector2i(sz.x - 1 - p.x, sz.y - 1 - p.y)
		3: return Vector2i(p.y, sz.x - 1 - p.x)
	return p

func _prefab_fits(pf: Dictionary, used: Dictionary) -> bool:
	if float(pf["weight"]) <= 0.0 or floor_level < int(pf["min_floor"]) or int(used.get(pf["path"], 0)) >= int(pf["max"]):
		return false
	var bl: Array = pf["biomes"]
	return bl.is_empty() or bl.has(String(biome.get("id", "")))

func _pick_prefab(pool: Array[Dictionary], used: Dictionary) -> Dictionary:
	var total := 0.0
	for pf: Dictionary in pool:
		if _prefab_fits(pf, used):
			total += float(pf["weight"])
	if total <= 0.0:
		return {}
	var roll := gen_rng.randf() * total
	for pf2: Dictionary in pool:
		if _prefab_fits(pf2, used):
			roll -= float(pf2["weight"])
			if roll < 0.0:
				return pf2
	return {}

# Ставит комнату в позицию pos (левый верхний угол). Возвращает запись комнаты (feat) или {} если не влезла.
func _stamp_prefab(pf: Dictionary, pos: Vector2i, rot: int, flip: bool, gap: int) -> Dictionary:
	var sz: Vector2i = pf["size"]
	var rsz := Vector2i(sz.y, sz.x) if rot % 2 == 1 else sz
	var r := Rect2i(pos, rsz)
	if r.position.x < 2 or r.position.y < 2 or r.end.x > MAP_W - 2 or r.end.y > MAP_H - 2:
		return {}
	for f: Dictionary in feats:
		if (f["rect"] as Rect2i).grow(gap).intersects(r):
			return {}
	var ph := {}
	var marks := {}
	var doors: Array[Vector2i] = []
	var cells: Dictionary = pf["cells"]
	for c: Vector2i in cells:
		var w := pos + _prefab_xf(c, sz, rot, flip)
		var i := _idx(w.x, w.y)
		var ch := String(cells[c][0])
		grid[i] = FLOOR
		ceil_h[i] = float(pf["ceiling"])
		cave_map[i] = 1 if ch == "," else 0
		ph[w] = float(cells[c][1])
		if ch == "+":
			doors.append(w)
		elif ch != "." and ch != ",":
			marks[w] = ch          # жидкость, пропасть, мост, хрупкий пол, хрупкая стена
	var pm: Dictionary = pf["marks"]
	for c2: Vector2i in pm:
		marks[pos + _prefab_xf(c2, sz, rot, flip)] = String(pm[c2])
	# без «+» проходом считается любая клетка края комнаты
	if doors.is_empty():
		for w2: Vector2i in ph:
			for d: Vector2i in N4:
				if not ph.has(w2 + d) and not r.has_point(w2 + d):
					doors.append(w2)
					break
	for y in range(r.position.y - 1, r.end.y + 1):
		for x in range(r.position.x - 1, r.end.x + 1):
			prefab_mask[_idx(x, y)] = 1
	var center := r.position + r.size / 2
	var bd := 1e9
	for w3: Vector2i in ph:
		var dd := Vector2(w3 - (r.position + r.size / 2)).length()
		if dd < bd and not marks.has(w3) and not doors.has(w3):
			bd = dd
			center = w3
	# старт и люк из сцены
	for w4: Vector2i in marks:
		if String(marks[w4]) == "P" or String(marks[w4]) == "X":
			center = w4
	var f2 := {"rect": r, "kind": "prefab", "center": center, "cells": ph.size(), "prefab": pf, "ph": ph,
		"marks": marks, "doors": doors, "role": String(pf["role"])}
	if String(pf["room_type"]) != "auto":
		f2["fixed_room"] = String(pf["room_type"])
	if not bool(pf["auto_enemies"]):
		f2["no_mobs"] = true
	if not bool(pf["auto_decor"]):
		f2["no_decor"] = true
	feats.append(f2)
	return f2

# Пытается поставить комнату куда-нибудь. far_from — ставить как можно дальше от этой клетки.
func _place_one(pf: Dictionary, gap: int, far_from := Vector2i(-1, -1)) -> bool:
	var best := {}
	var best_d := -1.0
	for t in range(80 if far_from.x >= 0 else 60):
		var rot := gen_rng.randi() % 4 if bool(pf["rotate"]) else 0
		var flip := bool(pf["rotate"]) and gen_rng.randf() < 0.5
		var sz: Vector2i = pf["size"]
		var rsz := Vector2i(sz.y, sz.x) if rot % 2 == 1 else sz
		if rsz.x > MAP_W - 6 or rsz.y > MAP_H - 6:
			return false
		var pos := Vector2i(gen_rng.randi_range(2, MAP_W - rsz.x - 3), gen_rng.randi_range(2, MAP_H - rsz.y - 3))
		var r := Rect2i(pos, rsz)
		var ok := true
		for f: Dictionary in feats:
			if (f["rect"] as Rect2i).grow(gap).intersects(r):
				ok = false
				break
		if not ok:
			continue
		if far_from.x < 0:
			return not _stamp_prefab(pf, pos, rot, flip, gap).is_empty()
		var d := Vector2(r.get_center() - Vector2i(far_from)).length()
		if d > best_d:
			best_d = d
			best = {"pos": pos, "rot": rot, "flip": flip}
	if best.is_empty():
		return false
	return not _stamp_prefab(pf, best["pos"], best["rot"], best["flip"], gap).is_empty()

# Расставляет комнаты-заготовки. false — заготовок нет, пусть работает обычный генератор.
func _place_prefabs(want: int) -> bool:
	var all := _prefab_list()
	if all.is_empty() and Game.test_room == "":
		push_warning("Стиль «Готовые комнаты»: в %s нет комнат — работает обычный генератор" % CFG.prefab_folder)
		return false
	prefab_mask = PackedByteArray()
	prefab_mask.resize(MAP_W * MAP_H)
	prefab_mask.fill(0)
	var gap := maxi(CFG.room_gap, 3)   # между стенами двух комнат остаётся место под коридор
	var used := {}
	var by_role := {"any": [] as Array[Dictionary], "start": [] as Array[Dictionary], "exit": [] as Array[Dictionary], "boss": [] as Array[Dictionary]}
	var only := _floor_prefabs()   # биом → «Комнаты по этажам» → prefabs_floor_N (пусто — все)
	for pf: Dictionary in all:
		if String(pf["role"]) == "any" and not only.is_empty() and not only.has(String(pf["path"])):
			continue
		(by_role[String(pf["role"])] as Array).append(pf)
	# старт: комната для F6, иначе комната со стартом, иначе любая
	var first: Dictionary = {}
	if Game.test_room != "":
		first = _prefab_by_path(Game.test_room)
	if first.is_empty():
		first = _pick_prefab(by_role["start"], used)
	if first.is_empty():
		first = _pick_prefab(by_role["any"], used)
	if first.is_empty() or not _place_one(first, gap):
		return false
	used[first["path"]] = 1
	# выход (или босс) — подальше от старта
	var last_pool: Array[Dictionary] = by_role["boss"] if _is_boss_floor() and not (by_role["boss"] as Array).is_empty() else by_role["exit"]
	var last := _pick_prefab(last_pool, used)
	if not last.is_empty() and _place_one(last, gap, feats[0]["center"]):
		used[last["path"]] = int(used.get(last["path"], 0)) + 1
		feats[feats.size() - 1]["is_last"] = true
	# сколько готовых: старт и выход всегда, из остальных — доля prefab_share (для F6 — тоже)
	var n_pref := feats.size() + int(round(float(maxi(0, want - feats.size())) * CFG.prefab_share))
	var tries := 0
	while feats.size() < n_pref and tries < 120:
		tries += 1
		var pf2 := _pick_prefab(by_role["any"], used)
		if pf2.is_empty():
			break
		if _place_one(pf2, gap):
			used[pf2["path"]] = int(used.get(pf2["path"], 0)) + 1
	return true   # остальное доберёт _gen_map случайными комнатами, потом _connect_prefabs

# коридоры: остовное дерево между комнатами + петли; путь в обход чужих комнат (AStarGrid2D)
func _connect_prefabs() -> void:
	var astar := AStarGrid2D.new()
	astar.region = Rect2i(1, 1, MAP_W - 2, MAP_H - 2)
	astar.cell_size = Vector2.ONE
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()
	var noise := FastNoiseLite.new()
	noise.seed = gen_rng.randi()
	noise.frequency = 0.15
	for y in range(1, MAP_H - 1):
		for x in range(1, MAP_W - 1):
			if prefab_mask[_idx(x, y)] == 1:
				astar.set_point_solid(Vector2i(x, y), true)
			else:
				# извилистость: шум делает часть клеток «дороже», коридор их обходит
				astar.set_point_weight_scale(Vector2i(x, y), 1.0 + (noise.get_noise_2d(x, y) + 1.0) * CFG.burrow_wiggle * 3.0)
	var connected: Array[int] = [0]
	var rest: Array[int] = []
	for i in range(1, feats.size()):
		rest.append(i)
	while not rest.is_empty():
		# ближайшая к уже связанным комната; если к ближайшей соседке пути нет — пробуем следующих
		var best_b := rest[0]
		var bd := 1e9
		for a: int in connected:
			for b: int in rest:
				var d := Vector2(feats[a]["center"] - feats[b]["center"]).length()
				if d < bd:
					bd = d
					best_b = b
		var order := connected.duplicate()
		order.sort_custom(func(x: int, y: int) -> bool:
			return Vector2(feats[x]["center"] - feats[best_b]["center"]).length() < Vector2(feats[y]["center"] - feats[best_b]["center"]).length())
		for a2: int in order:
			if _prefab_corridor(astar, feats[a2], feats[best_b]):
				break
		connected.append(best_b)
		rest.erase(best_b)
	for k in range(gen_rng.randi_range(mini(CFG.extra_loops_min, CFG.extra_loops_max), maxi(CFG.extra_loops_min, CFG.extra_loops_max))):
		var a2 := gen_rng.randi() % feats.size()
		var b2 := gen_rng.randi() % feats.size()
		if a2 != b2:
			_prefab_corridor(astar, feats[a2], feats[b2])

# клетка сразу за проходом, снаружи комнаты
func _door_out(f: Dictionary, door: Vector2i) -> Vector2i:
	var ph: Dictionary = f["ph"]
	for d: Vector2i in N4:
		if not ph.has(door + d) and not (f["rect"] as Rect2i).has_point(door + d):
			return door + d
	return door

func _prefab_corridor(astar: AStarGrid2D, fa: Dictionary, fb: Dictionary) -> bool:
	# пары проходов от ближайшей; первая, между которыми есть путь
	var pairs: Array[Vector4i] = []
	var dist: Array[float] = []
	for da: Vector2i in fa["doors"]:
		for db: Vector2i in fb["doors"]:
			pairs.append(Vector4i(da.x, da.y, db.x, db.y))
			dist.append(Vector2(da - db).length() + gen_rng.randf() * 3.0)
	var idx: Array = range(pairs.size())
	idx.sort_custom(func(x: int, y: int) -> bool: return dist[x] < dist[y])
	for t in range(mini(idx.size(), 10)):
		var p: Vector4i = pairs[idx[t]]
		var a := _door_out(fa, Vector2i(p.x, p.y))
		var b := _door_out(fb, Vector2i(p.z, p.w))
		if not astar.is_in_boundsv(a) or not astar.is_in_boundsv(b):
			continue
		astar.set_point_solid(a, false)
		astar.set_point_solid(b, false)
		var path := astar.get_id_path(a, b)
		if path.is_empty():
			continue
		var cave := gen_rng.randf() >= CFG.straight_tunnels
		var ch: float = CFG.cave_tunnel_height if cave else CFG.tunnel_height
		var w: int = _corr_cells()
		corr_carving = true
		for c2: Vector2i in path:
			_carve(c2.x, c2.y, ch, cave)
			prefab_mask[_idx(c2.x, c2.y)] = 0
			astar.set_point_solid(c2, false)
			# шире одной клетки: соседние клетки, но не стены готовых комнат
			for oy in range(-(w - 1) / 2, w / 2 + 1):
				for ox in range(-(w - 1) / 2, w / 2 + 1):
					var e := c2 + Vector2i(ox, oy)
					if (ox != 0 or oy != 0) and _inb(e.x, e.y) and e.x > 1 and e.y > 1 and e.x < MAP_W - 2 and e.y < MAP_H - 2 and prefab_mask[_idx(e.x, e.y)] == 0:
						_carve(e.x, e.y, ch, cave)
		corr_carving = false
		return true
	return false

# высоты комнат-заготовок: высота яруса + высота пола из сцены; жидкость из сцены
func _shape_prefab(f: Dictionary, base: float) -> void:
	var ph: Dictionary = f["ph"]
	var marks: Dictionary = f["marks"]
	for c: Vector2i in ph:
		if _inb(c.x, c.y) and grid[_idx(c.x, c.y)] != ROCK:
			floor_h[_idx(c.x, c.y)] = base + float(ph[c])
	for c2: Vector2i in marks:
		if String(marks[c2]) == "~":
			_make_pool(c2, 0.6, String(_theme_at(c2).get("pn", "вода")))

# пропасти, мосты, проваливающийся пол и хрупкие стены из сцен (после пропастей генератора — те всё сбрасывают)
func _apply_prefab_holes() -> void:
	for f: Dictionary in feats:
		if String(f["kind"]) != "prefab":
			continue
		var marks: Dictionary = f["marks"]
		for c: Vector2i in marks:
			var i := _idx(c.x, c.y)
			if grid[i] == ROCK:
				continue
			match String(marks[c]):
				"_":
					grid[i] = CHASM
					hole_map[i] = 1
				"=":
					hole_map[i] = 1
					var vert: bool = marks.get(c + Vector2i(-1, 0), "") == "_" or marks.get(c + Vector2i(1, 0), "") == "_"
					bridge_cells.append([c, vert])
				"x":
					hole_map[i] = 1
					weak_floors[c] = {"t": -1.0}
				"%":
					grid[i] = CRACK

# объекты из сцен (после геометрии): сундуки, факелы, ловушки, враги
func _spawn_prefab_marks(th: Dictionary) -> void:
	for f: Dictionary in feats:
		if String(f["kind"]) != "prefab":
			continue
		var marks: Dictionary = f["marks"]
		for c: Vector2i in marks:
			var ch := String(marks[c])
			if ch == "P" or ch == "X" or ch == "~" or ch == "_" or ch == "=" or ch == "x":
				continue
			if not _walk(c) and ch != "%":
				continue
			_spawn_mark(c, ch, th)
