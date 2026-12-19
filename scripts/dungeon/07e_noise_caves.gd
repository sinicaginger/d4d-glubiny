extends "res://scripts/dungeon/07d_voxel_look.gd"
# ГЛУБИНЫ · подземелье · «ШУМОВЫЕ ПЕЩЕРЫ» (game_config → gen_style = «Шумовые пещеры»)
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).
#
# Вся карта этажа — из шумов config/cave_gen.tres (CaveGenDef), клетка 2 м:
#   проход = залы (chamber_noise > порога) или ходы-«спагетти» (|tunnel_noise| < ширины), в залах — колонны;
#   пол = height_noise × height_range вниз, ущелья (|ravine_noise| < ширины) проваливаются на ravine_depth;
#   потолок = самый высокий пол в радиусе 3 клеток + высота из ceiling_noise — над ущельем и низиной
#   потолок общий с краем, сверху видно дно. Самые низкие клетки — озёра жидкости биома нижнего яруса.
# Отдельные закутки соединяются ходами с основной пещерой, мелкие засыпаются.
# «Комнаты» для врагов и находок — самые просторные места (центры залов), старт — самый высокий из них.
# Дальше всё как в других стилях: ярус клетки — по высоте пола (свой биом), стремянки и лианы — где не зайти.

var _noise_lake: Array[Vector2i] = []

func _nz(src: FastNoiseLite, s: int) -> FastNoiseLite:
	var n := src.duplicate() as FastNoiseLite
	n.seed = src.seed + s
	return n

func _gen_noise_map(want: int) -> void:
	var cg := _cave_gen()
	var s := gen_rng.randi() % 100000
	var ch := _nz(cg.chamber_noise, s)
	var tu := _nz(cg.tunnel_noise, s + 11)
	var pl := _nz(cg.pillar_noise, s + 22)
	var he := _nz(cg.height_noise, s + 33)
	var ra := _nz(cg.ravine_noise, s + 44)
	var ce := _nz(cg.ceiling_noise, s + 55)
	var n := MAP_W * MAP_H
	grid = PackedByteArray()
	grid.resize(n)
	grid.fill(ROCK)
	ceil_h = PackedFloat32Array()
	ceil_h.resize(n)
	ceil_h.fill(4.0)
	cave_map = PackedByteArray()
	corr_map = PackedByteArray()
	cave_map.resize(n)
	cave_map.fill(0)
	floor_h = PackedFloat32Array()
	floor_h.resize(n)
	floor_h.fill(0.0)
	climb_links.clear()
	feats.clear()
	prefab_mask = PackedByteArray()
	_noise_lake.clear()
	# 1) где проход
	var chv := PackedFloat32Array()
	chv.resize(n)
	for y in range(2, MAP_H - 2):
		for x in range(2, MAP_W - 2):
			var px := (float(x) + 0.5) * CELL
			var pz := (float(y) + 0.5) * CELL
			var v := ch.get_noise_2d(px, pz)
			chv[_idx(x, y)] = v
			var room := v > cg.chamber_threshold
			var o := room or absf(tu.get_noise_2d(px, pz)) < cg.tunnel_width
			if room and pl.get_noise_2d(px, pz) > cg.pillar_threshold:
				o = false
			if o:
				_carve(x, y, 4.0, true)
	# 2) связность: крупные закутки — ходом к основной пещере, мелкие — засыпать
	_noise_connect(cg.min_pocket)
	# 3) высоты (пока сырые), потолок
	var hraw := PackedFloat32Array()
	hraw.resize(n)
	for i in n:
		if grid[i] != ROCK:
			var px2 := (float(i % MAP_W) + 0.5) * CELL
			var pz2 := (float(i / MAP_W) + 0.5) * CELL
			hraw[i] = (he.get_noise_2d(px2, pz2) * 0.5 + 0.5) * -cg.height_range
	# склоны не круче max_slope на клетку (иначе на каждом шагу стремянка): срезаем пики к соседям
	for it in range(96):
		var changed := false
		for i in n:
			if grid[i] == ROCK:
				continue
			var c := Vector2i(i % MAP_W, i / MAP_W)
			for d: Vector2i in N4:
				var nb := c + d
				if _open(nb):
					var lim := hraw[_idx(nb.x, nb.y)] + cg.max_slope
					if hraw[i] > lim + 0.001:
						hraw[i] = lim
						changed = true
		if not changed:
			break
	# ущелья: резкий провал поверх плавного рельефа (через них — стремянки, лианы или прыжок вниз)
	var rav := PackedByteArray()
	rav.resize(n)
	for i in n:
		if grid[i] == ROCK:
			continue
		var px3 := (float(i % MAP_W) + 0.5) * CELL
		var pz3 := (float(i / MAP_W) + 0.5) * CELL
		# только внутри залов: трещина кончается там, где зал сужается, — её можно обойти и заглянуть вниз
		if absf(ra.get_noise_2d(px3, pz3)) < cg.ravine_width and chv[i] > cg.chamber_threshold + cg.ravine_inset:
			rav[i] = 1
	# диагональные шаги трещины соединяем (иначе каждая клетка — отдельная яма со своей стремянкой)
	for y4 in range(1, MAP_H - 1):
		for x4 in range(1, MAP_W - 1):
			if rav[_idx(x4, y4)] == 0:
				continue
			for dd: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1)]:
				var o := Vector2i(x4, y4) + dd
				if rav[_idx(o.x, o.y)] == 1 and rav[_idx(o.x, y4)] == 0 and rav[_idx(x4, o.y)] == 0 and grid[_idx(o.x, y4)] != ROCK:
					rav[_idx(o.x, y4)] = 1
	# короткие обрывки (меньше 5 клеток) — не ущелье
	var seen := PackedByteArray()
	seen.resize(n)
	for i6 in n:
		if rav[i6] == 0 or seen[i6] == 1:
			continue
		var q: Array[int] = [i6]
		seen[i6] = 1
		var qi := 0
		while qi < q.size():
			var j: int = q[qi]
			qi += 1
			for d6: Vector2i in N4:
				var nb := Vector2i(j % MAP_W, j / MAP_W) + d6
				var ni := _idx(nb.x, nb.y)
				if _inb(nb.x, nb.y) and rav[ni] == 1 and seen[ni] == 0:
					seen[ni] = 1
					q.append(ni)
		if q.size() < 5:
			for j2: int in q:
				rav[j2] = 0
	for i7 in n:
		if grid[i7] != ROCK:
			if rav[i7] == 1:
				hraw[i7] -= cg.ravine_depth
			hraw[i7] = snappedf(hraw[i7], 0.5)
	# 4) «комнаты» — самые просторные места, по одной на 9 клеток
	var score := PackedInt32Array()
	score.resize(n)
	var cand: Array[Vector2i] = []
	for y in range(3, MAP_H - 3):
		for x in range(3, MAP_W - 3):
			if grid[_idx(x, y)] == ROCK:
				continue
			var cnt := 0
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					if grid[_idx(x + dx, y + dy)] != ROCK:
						cnt += 1
			score[_idx(x, y)] = cnt
			cand.append(Vector2i(x, y))
	cand.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return score[_idx(a.x, a.y)] > score[_idx(b.x, b.y)])
	var centers: Array[Vector2i] = []
	for c: Vector2i in cand:
		if centers.size() >= want:
			break
		var far := true
		for o2: Vector2i in centers:
			if maxi(absi(o2.x - c.x), absi(o2.y - c.y)) < 9:
				far = false
				break
		if far:
			centers.append(c)
	if centers.is_empty():
		_carve(MAP_W / 2, MAP_H / 2, 4.0, true)
		centers.append(Vector2i(MAP_W / 2, MAP_H / 2))
	# старт — самый высокий центр
	var top := 0
	for k in centers.size():
		if hraw[_idx(centers[k].x, centers[k].y)] > hraw[_idx(centers[top].x, centers[top].y)]:
			top = k
	var tmp := centers[0]
	centers[0] = centers[top]
	centers[top] = tmp
	for c2: Vector2i in centers:
		var r := Rect2i(c2 - Vector2i(3, 3), Vector2i(7, 7)).intersection(Rect2i(1, 1, MAP_W - 2, MAP_H - 2))
		feats.append({"rect": r, "kind": "noise", "center": c2, "cells": 0, "ph": {}})
	# 5) недостижимое (без учёта высот) — в камень; расстояния от старта
	start_cell = feats[0]["center"]
	var dist := _bfs(start_cell, 9999)
	for i2 in n:
		if grid[i2] != ROCK and dist[i2] < 0:
			grid[i2] = ROCK
	for f: Dictionary in feats:
		var cnt2 := 0
		var fr: Rect2i = f["rect"]
		for yy in range(fr.position.y, fr.end.y):
			for xx in range(fr.position.x, fr.end.x):
				if grid[_idx(xx, yy)] == FLOOR:
					cnt2 += 1
		f["cells"] = cnt2
		f["dist"] = dist[_idx(f["center"].x, f["center"].y)]
	# 6) высоты: старт — ноль, остальное ниже или выше него
	var h0 := hraw[_idx(start_cell.x, start_cell.y)]
	for i3 in n:
		if grid[i3] != ROCK:
			floor_h[i3] = hraw[i3] - h0
	# потолок: самый высокий пол в радиусе 3 клеток + высота из шума (относительно своего пола — так считает
	# _finalize_ceilings: он прибавит высоту пола)
	for y3 in range(MAP_H):
		for x3 in range(MAP_W):
			var i4 := _idx(x3, y3)
			if grid[i4] == ROCK:
				continue
			var mx := floor_h[i4]
			for dy3 in range(-3, 4):
				for dx3 in range(-3, 4):
					var c3 := Vector2i(x3 + dx3, y3 + dy3)
					if _open(c3):
						mx = maxf(mx, floor_h[_idx(c3.x, c3.y)])
			var head := lerpf(cg.ceiling_min, maxf(cg.ceiling_min, cg.ceiling_max), ce.get_noise_2d(float(x3) * CELL, float(y3) * CELL) * 0.5 + 0.5)
			ceil_h[i4] = mx - floor_h[i4] + head
	# 7) озёра — потом, когда будет карта луж (_noise_lakes из _shape_rooms)
	if cg.lake_share > 0.0:
		var cells: Array[Vector2i] = []
		for i5 in n:
			if grid[i5] == FLOOR:
				cells.append(Vector2i(i5 % MAP_W, i5 / MAP_W))
		cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return floor_h[_idx(a.x, a.y)] < floor_h[_idx(b.x, b.y)])
		for k2 in range(int(float(cells.size()) * cg.lake_share)):
			_noise_lake.append(cells[k2])

# крупные закутки соединяем ходом с основной пещерой, мелкие засыпаем
func _noise_connect(min_pocket: int) -> void:
	var comp := PackedInt32Array()
	comp.resize(MAP_W * MAP_H)
	comp.fill(-1)
	var sizes: Array[int] = []
	var members: Array = []
	for i in grid.size():
		if grid[i] == ROCK or comp[i] >= 0:
			continue
		var id := sizes.size()
		var q: Array[int] = [i]
		comp[i] = id
		var qi := 0
		while qi < q.size():
			var j: int = q[qi]
			qi += 1
			var c := Vector2i(j % MAP_W, j / MAP_W)
			for d: Vector2i in N4:
				var nb := c + d
				if _open(nb) and comp[_idx(nb.x, nb.y)] < 0:
					comp[_idx(nb.x, nb.y)] = id
					q.append(_idx(nb.x, nb.y))
		sizes.append(q.size())
		members.append(q)
	if sizes.is_empty():
		return
	var main := 0
	for k in sizes.size():
		if sizes[k] > sizes[main]:
			main = k
	for k in sizes.size():
		if k == main:
			continue
		var cells: Array = members[k]
		if sizes[k] < min_pocket:
			for j: int in cells:
				grid[j] = ROCK
			continue
		# ближайшая клетка основной пещеры к середине закутка
		var mid: int = cells[cells.size() / 2]
		var a := Vector2i(mid % MAP_W, mid / MAP_W)
		var best := Vector2i(-1, -1)
		var bd := 1e9
		for j2 in grid.size():
			if comp[j2] == main:
				var b := Vector2i(j2 % MAP_W, j2 / MAP_W)
				var dd := a.distance_squared_to(b)
				if dd < bd:
					bd = dd
					best = b
		if best.x < 0:
			continue
		# извилистый ход: шаг к цели, иногда вбок
		var p := a
		var guard := 0
		while p != best and guard < 400:
			guard += 1
			var dx := signi(best.x - p.x)
			var dy := signi(best.y - p.y)
			if dx != 0 and (dy == 0 or gen_rng.randf() < 0.5):
				p.x += dx
			else:
				p.y += dy
			_carve(p.x, p.y, 3.6, true)
			comp[_idx(p.x, p.y)] = main
		for j3: int in cells:
			comp[j3] = main

# озёра в самых низких местах; если без них куда-то не попасть — озеро убираем
func _noise_lakes() -> void:
	if _noise_lake.is_empty():
		return
	var before := 0
	for v in _bfs(start_cell, 99999):
		if v >= 0:
			before += 1
	var made: Array[Vector2i] = []
	for c: Vector2i in _noise_lake:
		if c.distance_to(start_cell) < 3.0:
			continue
		var pn := String(_theme_at(c).get("pn", "вода"))
		# только в ровной низине: из озера выходишь пешком, без стремянки
		var flat := true
		for d: Vector2i in N4:
			if _open(c + d) and _fh(c + d) > _fh(c) + 0.01 and not _noise_lake.has(c + d):
				flat = false
		if not flat:
			continue
		if pool_map[_idx(c.x, c.y)] == 0:
			_make_pool(c, 0.5, pn)
			if pool_map[_idx(c.x, c.y)] == 1:
				made.append(c)
	var after := 0
	for v2 in _bfs_dry(start_cell):
		if v2 >= 0:
			after += 1
	if after < before - made.size():
		# лава и кислота отрезали путь — оставляем только воду
		for c2: Vector2i in made:
			var k := String(liq_kind.get(c2, ""))
			if k != "вода" and k != "чернила":
				_unpool(c2)
