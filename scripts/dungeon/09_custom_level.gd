extends "res://scripts/dungeon/08b_rooms.gd"
# ГЛУБИНЫ · подземелье · загрузка своих уровней из редактора
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── СВОИ УРОВНИ (из редактора) ─────────────────────────

func _build_custom_floor(path: String) -> void:
	var lv := LevelFile.load_level(path)
	if lv.is_empty() or (lv["rows"] as Array).is_empty():
		push_warning("Уровень не найден или пуст: " + path)
		lv = LevelFile.empty_level()
	if String(lv.get("name", "")) != "":
		loc["name"] = String(lv["name"])
	var bid := String(lv.get("biome", loc.get("biome", "crypt")))
	if BIOMES.has(bid):
		loc["biome"] = bid
	theme = _make_theme()
	call("_biome_air")
	var th := theme
	traps.clear()
	boss_alive = false
	level_boss = false
	level_hunters = int(lv.get("hunters", 1)) != 0
	Engine.time_scale = 1.0
	var n := MAP_W * MAP_H
	grid = PackedByteArray()
	grid.resize(n)
	grid.fill(ROCK)
	ceil_h = PackedFloat32Array()
	ceil_h.resize(n)
	ceil_h.fill(float(lv.get("ceiling", 3.6)))
	cave_map = PackedByteArray()
	corr_map = PackedByteArray()
	cave_map.resize(n)
	cave_map.fill(0)
	pool_map = PackedByteArray()
	pool_map.resize(n)
	pool_map.fill(0)
	hole_map = PackedByteArray()
	hole_map.resize(n)
	hole_map.fill(0)
	ore_map = PackedByteArray()
	ore_map.resize(n)
	ore_map.fill(0)
	floor_h = PackedFloat32Array()
	floor_h.resize(n)
	floor_h.fill(0.0)
	climb_links.clear()
	climbs.clear()
	liq_kind.clear()
	liquid_lvl.clear()
	waterfalls.clear()
	decks.clear()
	ambush_spots.clear()
	waves.clear()
	webs.clear()
	rock_hp.clear()
	doors.clear()
	plates.clear()
	boulders.clear()
	stalactites.clear()
	weak_floors.clear()
	bridge_cells.clear()
	falling_rocks.clear()
	feats.clear()
	start_cell = Vector2i(2, 2)
	stairs_cell = Vector2i(-1, -1)
	merchant_cell = Vector2i(-1, -1)
	var spawns: Array = []
	var pools_later: Array[Vector2i] = []
	var cells := 0
	# в пещере надмира у старта нужен выход к белому свету (12b _exit_tunnel_carve): уровень нарисован вплотную
	# к краю карты — отодвигаем его, чтобы за стеной хватило камня
	var sh := Vector2i.ZERO
	if bool(call("_exit_tunnel_wanted")):
		var lw := 0
		for r: String in lv["rows"]:
			lw = maxi(lw, r.strip_edges(false, true).length())
		sh = Vector2i(clampi(MAP_W - 1 - lw, 0, 5), clampi(MAP_H - 1 - (lv["rows"] as Array).size(), 0, 5))
		start_cell += sh
	for y in range(1, MAP_H - 1):
		for x in range(1, MAP_W - 1):
			var ch := LevelFile.cell(lv, x - sh.x, y - sh.y)
			var c := Vector2i(x, y)
			var i := _idx(x, y)
			match ch:
				"#", " ":
					continue
				"%":
					grid[i] = CRACK
					spawns.append([c, ch])
					continue
				"~":
					pools_later.append(c)
				"_":
					grid[i] = CHASM
					hole_map[i] = 1
					continue
				"=":
					hole_map[i] = 1
					var vert := LevelFile.cell(lv, x - sh.x - 1, y - sh.y) == "_" or LevelFile.cell(lv, x - sh.x + 1, y - sh.y) == "_"
					bridge_cells.append([c, vert])
				"x":
					hole_map[i] = 1
					weak_floors[c] = {"t": -1.0}
				",":
					cave_map[i] = 1
				"P":
					start_cell = c
				"X":
					stairs_cell = c
				"Z":
					level_boss = true
					spawns.append([c, ch])
				".":
					pass
				_:
					spawns.append([c, ch])
			grid[i] = FLOOR
			cells += 1
	if not _walk(start_cell):
		for y2 in range(MAP_H):
			for x2 in range(MAP_W):
				if _walk(Vector2i(x2, y2)) and not _walk(start_cell):
					start_cell = Vector2i(x2, y2)
	for pc: Vector2i in pools_later:
		_make_pool(pc, 0.6, String(theme.get("pn", "вода")))
	feats.append({"rect": Rect2i(0, 0, MAP_W, MAP_H), "kind": "hall", "center": start_cell, "cells": cells, "dist": 0, "room": "custom"})
	call("_exit_tunnel_carve")
	explored = PackedByteArray()
	explored.resize(n)
	explored.fill(0)
	if bool(S.get("map", false)):
		for k in explored.size():
			if grid[k] != ROCK:
				explored[k] = 1
	flow_from = Vector2i(-999, -999)
	if not own_env:
		env.background_color = th["fog"]
		env.fog_light_color = th["fog"]
	_build_geometry(th)
	_build_collision()
	for sp: Array in spawns:
		_spawn_mark(sp[0], sp[1], th)
	_spawn_bridges()
	_spawn_weak_floors()
	_spawn_liquids()
	if stairs_cell.x >= 0 and not level_boss:
		_spawn_hatch(stairs_cell)
	_decorate(th, int(lv.get("decor", 0)) != 0)
	_finish_floor()
	call("_exit_tunnel_build")

# объект на клетке по символу палитры (свои уровни и комнаты-заготовки)
func _spawn_mark(c: Vector2i, ch: String, th: Dictionary) -> void:
	var mobs: Array = biome["mobs"]
	match ch:
		"%": _spawn_crack(c, th)
		"D", "d":
			_make_door(c)
			if doors.has(c):
				(doors[c] as Dictionary)["trap"] = "" if ch == "D" else ["ambush", "rune"][randi() % 2]
		"C": _spawn_chest(c, 1, Vector2i.ZERO)
		"G": _spawn_chest(c, 2, Vector2i.ZERO)
		"B": _spawn_barrel(c, Vector3.ZERO, randf() < 0.3)
		"T":
			var placed := false
			for d: Vector2i in N4:
				if not placed and _tile(c + d) == ROCK:
					_spawn_torch(c, d, th["light"])
					placed = true
			if not placed:
				var l := OmniLight3D.new()
				l.light_color = th["light"]
				l.light_energy = 1.6
				l.omni_range = 9.0
				l.position = _cc(c) + Vector3(0, 2.2, 0)
				world_root.add_child(l)
		"M":
			merchant_cell = c
			_spawn_merchant(c)
		"A": _spawn_altar(c, _roll_relic())
		"E": _spawn_event(c, ["devil", "fountain", "wheel", "shrine"][randi() % 4])
		"^": _make_spikes(c)
		"o":
			if not _make_plate(c):
				_make_spikes(c)
		"v": _make_stalactite(c, true)
		"Z":
			_spawn_enemy(_cc(c), "boss")
			boss_alive = true
		"1": _spawn_enemy(_cc(c), String(mobs[randi() % mobs.size()]))
		"2":
			var k2: String = mobs[randi() % mobs.size()]
			for q in range(randi_range(3, 4)):
				_spawn_enemy(_cc(c) + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), k2)
		_:
			if LevelFile.ENEMIES.has(ch):
				_spawn_enemy(_cc(c), String(LevelFile.ENEMIES[ch]))
