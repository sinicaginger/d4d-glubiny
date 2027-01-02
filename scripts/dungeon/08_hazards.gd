extends "res://scripts/dungeon/07j_skyway.gd"
# ГЛУБИНЫ · подземелье · пропасти, мосты, двери, плиты, валуны, сталактиты, обвалы, охотники, пинок
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── ЖИВОЙ МИР: ПРОПАСТИ, ДВЕРИ, ЛОВУШКИ, ОБВАЛЫ, РУДА ─────────────────────────

func _gen_world_features(far_f: Dictionary) -> void:
	hole_map = PackedByteArray()
	hole_map.resize(MAP_W * MAP_H)
	hole_map.fill(0)
	ore_map = PackedByteArray()
	ore_map.resize(MAP_W * MAP_H)
	ore_map.fill(0)
	rock_hp.clear()
	doors.clear()
	plates.clear()
	boulders.clear()
	stalactites.clear()
	weak_floors.clear()
	bridge_cells.clear()
	falling_rocks.clear()
	# пропасти и реки поперёк залов, с мостами
	for f: Dictionary in feats:
		if f == feats[0] or f == far_f or String(f["kind"]) == "cave" or String(f["kind"]) == "cross" or String(f["kind"]) == "prefab":
			continue
		var plain := String(f.get("room", "hall")) == "hall" or String(f.get("room", "hall")) == "pillars"
		if not bool(f.get("force_river", false)) and (not plain or gen_rng.randf() > CFG.river_chance):
			continue
		_try_river(f, far_f, bool(f.get("force_river", false)))
	# проваливающийся пол в коридорах (game_config → «Ловушки» → weak_floors)
	if not _is_boss_floor() and CFG.weak_floors:
		var n := 2 + floor_level / 3
		for t in range(300):
			if n <= 0:
				break
			var c2 := Vector2i(gen_rng.randi_range(1, MAP_W - 2), gen_rng.randi_range(1, MAP_H - 2))
			if not _walk(c2) or _wall_neighbors(c2) < 2 or c2.distance_to(start_cell) < 8.0 or c2 == stairs_cell:
				continue
			if _in_feature(c2) or pool_map[_idx(c2.x, c2.y)] == 1 or _climb_cell(c2) or _near_flight(c2):
				continue
			hole_map[_idx(c2.x, c2.y)] = 1
			weak_floors[c2] = {"t": -1.0}
			n -= 1

# клетка марша или соседняя с ним (площадки): туда не ставим двери и проваливающийся пол
func _near_flight(c: Vector2i) -> bool:
	if flight_at.has(c):
		return true
	for d: Vector2i in N4:
		if flight_at.has(c + d):
			return true
	return false

func _climb_cell(c: Vector2i) -> bool:
	for cz: Dictionary in climbs:
		if cz["a"] == c or cz["b"] == c:
			return true
	return false

func _in_feature(c: Vector2i) -> bool:
	for f: Dictionary in feats:
		if (f["rect"] as Rect2i).has_point(c):
			return true
	return false

func _try_river(f: Dictionary, far_f: Dictionary, force_chasm := false) -> void:
	var r: Rect2i = f["rect"]
	var horiz := gen_rng.randf() < 0.5
	var span := r.size.y if horiz else r.size.x
	if span < 6:
		return
	var mid := (r.position.y if horiz else r.position.x) + span / 2 - 1
	var chasm := force_chasm or gen_rng.randf() < CFG.river_chasm_share
	var pit: String = theme["pn"]
	var changed: Array[Vector2i] = []
	var along := r.size.x if horiz else r.size.y
	var b1 := gen_rng.randi_range(1, along - 2)
	var b2 := -1
	if along > 8 and gen_rng.randf() < 0.5:
		b2 = (b1 + along / 2) % along
	for k in range(along):
		for w in range(2):
			var c := Vector2i(r.position.x + k, mid + w) if horiz else Vector2i(mid + w, r.position.y + k)
			if not _walk(c) or c == start_cell or c == stairs_cell:
				continue
			if k == b1 or k == b2:
				continue
			changed.append(c)
	if changed.size() < 4:
		return
	var saved := []
	var before := 0
	if chasm:
		var d0 := _bfs(start_cell, 9999)
		for v in d0:
			if v >= 0:
				before += 1
	for c: Vector2i in changed:
		saved.append(grid[_idx(c.x, c.y)])
		if chasm:
			grid[_idx(c.x, c.y)] = CHASM
			hole_map[_idx(c.x, c.y)] = 1
		else:
			_make_pool(c, 0.8, String(_theme_at(c).get("pn", "вода")))
	if chasm:
		# проверка: всё, что было достижимо, достижимо и сейчас
		var dist := _bfs(start_cell, 9999)
		var after := 0
		for v2 in dist:
			if v2 >= 0:
				after += 1
		var ok := after >= before - changed.size()
		if not ok:
			for i in changed.size():
				var c2: Vector2i = changed[i]
				grid[_idx(c2.x, c2.y)] = saved[i]
				hole_map[_idx(c2.x, c2.y)] = 0
			return
	# мосты
	for k2 in [b1, b2]:
		if k2 < 0:
			continue
		for w2 in range(2):
			var bc := Vector2i(r.position.x + k2, mid + w2) if horiz else Vector2i(mid + w2, r.position.y + k2)
			if _walk(bc):
				f["bridge_" + str(bc)] = true
				bridge_cells.append([bc, horiz])
	f["river"] = "chasm" if chasm else pit

func _spawn_bridges() -> void:
	for b: Array in bridge_cells:
		var c: Vector2i = b[0]
		var horiz: bool = b[1]
		var p := _cc(c)
		var root := Node3D.new()
		root.position = Vector3(p.x, p.y, p.z)
		world_root.add_child(root)
		for k in range(5):
			var off := -0.8 + float(k) * 0.4
			var pl := _mesh_box(root, Vector3(0, 0.03, off) if horiz else Vector3(off, 0.03, 0), Vector3(1.9, 0.06, 0.34) if horiz else Vector3(0.34, 0.06, 1.9), Color(0.45, 0.3, 0.17).darkened(float(k % 2) * 0.12))
			pl.rotation.y = 0.0
		for s in [-0.95, 0.95]:
			_mesh_box(root, Vector3(s, 0.45, 0) if horiz else Vector3(0, 0.45, s), Vector3(0.08, 0.9, 0.08), Color(0.35, 0.22, 0.12))

func _spawn_weak_floors() -> void:
	for c: Vector2i in weak_floors.keys():
		var p := _cc(c)
		var slab := Node3D.new()
		slab.position = Vector3(p.x, p.y, p.z)
		world_root.add_child(slab)
		var fc: Color = (theme["floor"] as Color)
		for k in range(4):
			var piece := _mesh_box(slab, Vector3(-0.5 + float(k % 2), -0.06, -0.5 + float(k / 2)), Vector3(0.96, 0.12, 0.96), _shade(fc, c.x + k, c.y, 3, 0.15))
			piece.rotation.y = randf_range(-0.04, 0.04)
		for k2 in range(5):
			var cr := _mesh_box(slab, Vector3(randf_range(-0.7, 0.7), 0.005, randf_range(-0.7, 0.7)), Vector3(randf_range(0.3, 0.7), 0.01, 0.05), Color(0.05, 0.04, 0.04))
			cr.rotation.y = randf() * TAU
		weak_floors[c] = {"t": -1.0, "node": slab}

func _spawn_doors() -> void:
	var n := 4 + floor_level / 2
	var cands: Array[Vector2i] = []
	var no_door := {}   # углубление-выход к белому свету (12b) — без двери
	var ex: Dictionary = get("exit_tun")
	if not ex.is_empty():
		for k in range(0, 5):
			no_door[(ex["base"] as Vector2i) + (ex["dir"] as Vector2i) * k] = true
	for y in range(1, MAP_H - 1):
		for x in range(1, MAP_W - 1):
			var c := Vector2i(x, y)
			if not _walk(c) or no_door.has(c) or _in_feature(c) or c.distance_to(start_cell) < 4.0 or weak_floors.has(c) or pool_map[_idx(x, y)] == 1 or _near_flight(c):
				continue
			var ew := _walk(c + Vector2i(1, 0)) and _walk(c + Vector2i(-1, 0)) and _tile(c + Vector2i(0, 1)) == ROCK and _tile(c + Vector2i(0, -1)) == ROCK
			var ns := _walk(c + Vector2i(0, 1)) and _walk(c + Vector2i(0, -1)) and _tile(c + Vector2i(1, 0)) == ROCK and _tile(c + Vector2i(-1, 0)) == ROCK
			if not ew and not ns:
				continue
			var near_room := false
			for d: Vector2i in N4:
				if _in_feature(c + d):
					near_room = true
			if near_room:
				cands.append(c)
	cands.shuffle()
	for c2: Vector2i in cands:
		if n <= 0:
			break
		var too_close := false
		for o: Vector2i in doors.keys():
			if o.distance_to(c2) < 4.0:
				too_close = true
		if too_close:
			continue
		_make_door(c2)
		n -= 1

func _make_door(c: Vector2i) -> void:
	var ew := _walk(c + Vector2i(1, 0))
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, p.y, p.z)
	if ew:
		root.rotation.y = PI * 0.5
	world_root.add_child(root)
	var wood := Color(0.42, 0.27, 0.14)
	_mesh_box(root, Vector3(-0.95, 1.3, 0), Vector3(0.12, 2.6, 0.3), wood.darkened(0.3))
	_mesh_box(root, Vector3(0.95, 1.3, 0), Vector3(0.12, 2.6, 0.3), wood.darkened(0.3))
	_mesh_box(root, Vector3(0, 2.55, 0), Vector3(2.0, 0.14, 0.3), wood.darkened(0.3))
	var hinge := Node3D.new()
	hinge.position = Vector3(-0.88, 0, 0)
	root.add_child(hinge)
	var panel := _mesh_box(hinge, Vector3(0.88, 1.22, 0), Vector3(1.76, 2.44, 0.12), wood)
	for k in range(3):
		_mesh_box(panel, Vector3(0, -0.8 + float(k) * 0.8, 0.07), Vector3(1.7, 0.1, 0.02), Color(0.25, 0.25, 0.27))
	_mesh_box(panel, Vector3(0.65, 0, 0.09), Vector3(0.1, 0.1, 0.06), Color(0.8, 0.7, 0.3))
	var body := _static_box(Vector3(p.x, p.y + 1.2, p.z), Vector3(2.0 if not ew else 0.3, 2.4, 0.3 if not ew else 2.0))
	grid[_idx(c.x, c.y)] = DOOR
	var trap := ""
	if randf() < 0.18 + 0.02 * float(floor_level):
		trap = ["ambush", "rune", "ambush"][randi() % 3]
	var dd := {"cell": c, "node": root, "hinge": hinge, "body": body, "open": false, "hp": 3, "trap": trap, "ew": ew}
	doors[c] = dd
	interacts.append({"kind": "door", "pos": Vector3(p.x, p.y + 0.5, p.z), "node": root, "door": dd})

func _open_door(dd: Dictionary, by_player: bool, smash := false) -> void:
	if bool(dd["open"]):
		return
	dd["open"] = true
	var c: Vector2i = dd["cell"]
	Audio.play("door", _cc(c) + Vector3(0, 1.0, 0))
	grid[_idx(c.x, c.y)] = FLOOR
	flow_from = Vector2i(-999, -999)
	var body: Node = dd["body"]
	if is_instance_valid(body):
		body.queue_free()
	var hinge: Node3D = dd["hinge"]
	if smash:
		hinge.visible = false
		_burst(_cc(c) + Vector3(0, 1.0, 0), Color(0.42, 0.27, 0.14), 22, 6.0)
		shake = maxf(shake, 0.25)
	else:
		var tw := hinge.create_tween()
		var side := 1.0
		if by_player:
			var to_p := player.global_position - _cc(c)
			var root: Node3D = dd["node"]
			var fwd := root.global_transform.basis.z
			side = -1.0 if to_p.dot(fwd) > 0.0 else 1.0
		tw.tween_property(hinge, "rotation:y", 1.6 * side, 0.3).set_trans(Tween.TRANS_BACK)
	for it: Dictionary in interacts:
		if it.has("door") and is_same(it["door"], dd):
			interacts.erase(it)
			break
	_noise_at(_cc(c), 8.0)
	var trap: String = dd["trap"]
	if trap != "" and by_player:
		dd["trap"] = ""
		match trap:
			"ambush":
				var away := _cc(c) - player.global_position
				away.y = 0.0
				var behind := _cc(c) + away.normalized() * 2.2
				_summon(behind, String((biome["mobs"] as Array)[randi() % (biome["mobs"] as Array).size()]), 3)
				_say("Засада!", 1.5)
			"rune":
				_say("Руна на двери вспыхнула!", 1.2)
				var pos := _cc(c)
				var t := get_tree().create_timer(0.7)
				t.timeout.connect(func() -> void:
					if _live() and is_instance_valid(world_root):
						_explode(pos, "руна на двери"))

func _hit_door(c: Vector2i, power: int) -> bool:
	if not doors.has(c):
		return false
	var dd: Dictionary = doors[c]
	if bool(dd["open"]):
		return false
	dd["hp"] = int(dd["hp"]) - power
	_burst(_cc(c) + Vector3(0, 1.0, 0), Color(0.42, 0.27, 0.14), 6, 3.0)
	if int(dd["hp"]) <= 0:
		_open_door(dd, true, true)
	return true

# нажимные плиты: валун или дротики
func _spawn_plates() -> void:
	var n := 2 + floor_level / 3
	for t in range(400):
		if n <= 0:
			break
		var c := Vector2i(gen_rng.randi_range(1, MAP_W - 2), gen_rng.randi_range(1, MAP_H - 2))
		if not _walk(c) or c.distance_to(start_cell) < 7.0 or _has_prop(c) or weak_floors.has(c) or pool_map[_idx(c.x, c.y)] == 1:
			continue
		if _make_plate(c):
			n -= 1

# нажимная плита в клетке c: валун (если есть длинный прямой коридор) или дротики из стены
func _make_plate(c: Vector2i) -> bool:
	if true:
		var kind := ""
		var dir := Vector2i.ZERO
		var far := Vector2i.ZERO
		for d: Vector2i in N4:
			var L := 0
			while L < 14 and _walk(c + d * (L + 1)):
				L += 1
			if L >= 7 and CFG.boulders:
				kind = "boulder"
				dir = d
				far = c + d * L
				break
		if kind == "":
			for d2: Vector2i in N4:
				if _tile(c + d2) == ROCK and _walk(c - d2):
					kind = "darts"
					dir = d2
					break
		if kind == "":
			return false
		var p := _cc(c)
		var plate := _mesh_box(world_root, Vector3(p.x, p.y + 0.03, p.z), Vector3(0.9, 0.06, 0.9), (theme["floor"] as Color).lightened(0.08))
		plates.append({"cell": c, "kind": kind, "dir": dir, "far": far, "node": plate, "used": false})
	return true

func _trigger_plate(pl: Dictionary) -> void:
	pl["used"] = true
	var plate: Node3D = pl["node"]
	plate.position.y -= 0.03
	var c: Vector2i = pl["cell"]
	var d: Vector2i = pl["dir"]
	if String(pl["kind"]) == "boulder":
		var far: Vector2i = pl["far"]
		var fp := _cc(far)
		var m := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.85
		sp.height = 1.7
		sp.radial_segments = 10
		sp.rings = 6
		m.mesh = sp
		m.material_override = _mat((theme["wall"] as Color).lightened(0.1))
		m.position = Vector3(fp.x, fp.y + 3.5, fp.z)
		world_root.add_child(m)
		_burst(Vector3(fp.x, fp.y + 3.0, fp.z), Color(0.5, 0.45, 0.4), 16, 3.0)
		boulders.append({"node": m, "dir": Vector3(-d.x, 0, -d.y), "t": 0.0, "drop": true})
		_say("Щёлк... Сверху что-то грохочет!", 1.5)
	else:
		var wp := _cc(c) + Vector3(d.x, 0, d.y) * (CELL * 0.5 - 0.05)
		for k in range(3):
			var tm := get_tree().create_timer(0.12 * float(k))
			tm.timeout.connect(func() -> void:
				if _live() and is_instance_valid(world_root):
					_spawn_proj(wp + Vector3(0, 0.7 + 0.25 * float(k), 0), Vector3(-d.x, 0, -d.y), 16.0, false, 5.0 + float(floor_level), Color(0.5, 0.9, 0.3), 0.4, {"elem": "arrow", "poison": true}))
		_say("Щёлк!", 0.8)

func _update_traps2(delta: float) -> void:
	var pc := _cell_of(player.global_position)
	for pl: Dictionary in plates:
		if not bool(pl["used"]) and pc == (pl["cell"] as Vector2i):
			_trigger_plate(pl)
	# валуны
	for i in range(boulders.size() - 1, -1, -1):
		var b: Dictionary = boulders[i]
		var m: MeshInstance3D = b["node"]
		if not is_instance_valid(m):
			boulders.remove_at(i)
			continue
		if bool(b["drop"]):
			var gy := _walk_h(m.position) + 0.85
			m.position.y = maxf(gy, m.position.y - 12.0 * delta)
			if m.position.y <= gy + 0.01:
				b["drop"] = false
				shake = maxf(shake, 0.4)
			continue
		var dir: Vector3 = b["dir"]
		var np := m.position + dir * 9.0 * delta
		m.rotate(dir.cross(Vector3.UP).normalized(), -9.0 * delta / 0.85)
		var ahead := _cell_of(np + dir * 0.85)
		if not _walk(ahead) and _tile(ahead) != CHASM:
			_burst(m.position, Color(0.5, 0.45, 0.4), 24, 5.0)
			shake = maxf(shake, 0.5)
			m.queue_free()
			boulders.remove_at(i)
			continue
		np.y = lerpf(np.y, _walk_h(np) + 0.85, minf(1.0, delta * 10.0))
		m.position = np
		var dp := player.global_position - m.position
		dp.y = 0.0
		if dp.length() < 1.3 and iframes <= 0.0:
			knock += dir * 10.0
			last_hit_by = "катящийся валун"
			_hurt_player(22.0 + float(floor_level) * 3.0, m.position - dir, {}, false)
		var pd := dp.length()
		if pd < 12.0:
			shake = maxf(shake, 0.25 * (1.0 - pd / 12.0))
		for e: Dictionary in enemies:
			var en: Node3D = e["node"]
			if is_instance_valid(en) and Vector2(en.global_position.x - m.position.x, en.global_position.z - m.position.z).length() < 1.3 and String(e["kind"]) != "boss":
				e["hp"] = 0.0
				e["vel"] = dir * 8.0
		for bi in range(barrels.size() - 1, -1, -1):
			if (barrels[bi]["pos"] as Vector3).distance_to(m.position - Vector3(0, 0.35, 0)) < 1.2:
				_break_barrel(bi)
	# проваливающийся пол
	for c: Vector2i in weak_floors.keys():
		var wf: Dictionary = weak_floors[c]
		if float(wf["t"]) < 0.0:
			if pc == c:
				wf["t"] = 0.0
				_burst(_cc(c) + Vector3(0, 0.1, 0), Color(0.5, 0.45, 0.4), 8, 2.0)
				_popup(_cc(c) + Vector3(0, 1.2, 0), "трещит!", Color(1.0, 0.8, 0.5))
		else:
			wf["t"] = float(wf["t"]) + delta
			var slab: Node3D = wf["node"]
			slab.position.y = -sin(float(wf["t"]) * 60.0) * 0.02
			if float(wf["t"]) > 0.55:
				grid[_idx(c.x, c.y)] = CHASM
				_burst(_cc(c), Color(0.45, 0.4, 0.36), 18, 3.0)
				var tw := slab.create_tween()
				tw.tween_property(slab, "position:y", -6.0, 0.6)
				tw.tween_callback(slab.queue_free)
				weak_floors.erase(c)
				flow_from = Vector2i(-999, -999)
				return

# сталактиты и обвалы
func _spawn_stalactites() -> void:
	if not CFG.stalactites:
		return
	var n := 5 + floor_level
	for t in range(300):
		if n <= 0:
			break
		var c := Vector2i(gen_rng.randi_range(1, MAP_W - 2), gen_rng.randi_range(1, MAP_H - 2))
		if not _walk(c) or c.distance_to(start_cell) < 5.0 or _has_prop(c) or not _is_cave(c.x, c.y):
			continue
		_make_stalactite(c)
		n -= 1

func _make_stalactite(c: Vector2i, forced := false) -> void:
	if forced or CFG.stalactites:
		var h := ceil_h[_idx(c.x, c.y)]
		var p := _cc(c) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35
		cm.bottom_radius = 0.0
		cm.height = 1.3
		cm.radial_segments = 6
		m.mesh = cm
		m.material_override = _mat((theme["cave"] as Color).darkened(0.1))
		m.position = Vector3(p.x, h - 0.65, p.z)
		call("_cv_fang", m, 1.3, 0.35, theme["cave"], true)
		world_root.add_child(m)
		stalactites.append({"node": m, "state": "idle", "t": 0.0, "base": m.position, "vy": 0.0})

func _update_hazards(delta: float) -> void:
	var pp := player.global_position
	for i in range(stalactites.size() - 1, -1, -1):
		var s: Dictionary = stalactites[i]
		var m: MeshInstance3D = s["node"]
		if not is_instance_valid(m):
			stalactites.remove_at(i)
			continue
		var base: Vector3 = s["base"]
		match String(s["state"]):
			"idle":
				if Vector2(pp.x - base.x, pp.z - base.z).length() < 1.8:
					s["state"] = "shake"
					s["t"] = 0.55
					_burst(base + Vector3(0, -0.5, 0), Color(0.5, 0.45, 0.4), 5, 1.0)
			"shake":
				s["t"] = float(s["t"]) - delta
				m.position = base + Vector3(randf_range(-0.05, 0.05), 0, randf_range(-0.05, 0.05))
				if float(s["t"]) <= 0.0:
					s["state"] = "fall"
			"fall":
				s["vy"] = float(s["vy"]) + 22.0 * delta
				m.position.y -= float(s["vy"]) * delta
				if m.position.y <= _fh(_cell_of(m.position)) + 0.6:
					_rock_impact(m.position, 1.2, 14.0 + float(floor_level) * 2.0)
					m.queue_free()
					stalactites.remove_at(i)
	# обвалы в пещерах: тень на полу, затем камень
	var pc := _cell_of(pp)
	if CFG.cave_ins and _inb(pc.x, pc.y) and _is_cave(pc.x, pc.y):
		cavein_t -= delta
		if cavein_t <= 0.0:
			cavein_t = randf_range(14.0, 28.0) - float(floor_level)
			var tgt := _ground(pp + Vector3(player.velocity.x, 0, player.velocity.z) * 0.7)
			if _walk(_cell_of(tgt)):
				var sh := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 1.1
				cyl.bottom_radius = 1.1
				cyl.height = 0.02
				sh.mesh = cyl
				var mt := StandardMaterial3D.new()
				mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mt.albedo_color = Color(0, 0, 0, 0.55)
				mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				sh.material_override = mt
				sh.position = tgt + Vector3(0, 0.03, 0)
				sh.scale = Vector3(0.3, 1, 0.3)
				world_root.add_child(sh)
				falling_rocks.append({"shadow": sh, "t": 0.9, "pos": tgt})
				_burst(Vector3(tgt.x, ceil_h[_idx(_cell_of(tgt).x, _cell_of(tgt).y)] - 0.3, tgt.z), Color(0.5, 0.45, 0.4), 8, 1.0)
	for i2 in range(falling_rocks.size() - 1, -1, -1):
		var fr: Dictionary = falling_rocks[i2]
		fr["t"] = float(fr["t"]) - delta
		var shn: MeshInstance3D = fr["shadow"]
		var k := clampf(1.0 - float(fr["t"]) / 0.9, 0.0, 1.0)
		shn.scale = Vector3(0.3 + 0.7 * k, 1, 0.3 + 0.7 * k)
		if float(fr["t"]) <= 0.0:
			shn.queue_free()
			_rock_impact(fr["pos"], 1.3, 10.0 + float(floor_level) * 2.0)
			var rb := _mesh_box(world_root, (fr["pos"] as Vector3) + Vector3(0, 0.2, 0), Vector3(0.6, 0.4, 0.5), (theme["cave"] as Color))
			rb.rotation.y = randf() * TAU
			falling_rocks.remove_at(i2)

func _rock_impact(pos: Vector3, rad: float, dmg: float) -> void:
	_burst(pos + Vector3(0, 0.3, 0), Color(0.5, 0.45, 0.4), 22, 5.0)
	var dp := player.global_position - pos
	dp.y = 0.0
	shake = maxf(shake, 0.45 * clampf(1.0 - dp.length() / 10.0, 0.0, 1.0))
	if dp.length() < rad:
		last_hit_by = "камни с потолка"
		_hurt_player(dmg, pos, {}, false)
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if is_instance_valid(en) and Vector2(en.global_position.x - pos.x, en.global_position.z - pos.z).length() < rad:
			e["hp"] = float(e["hp"]) - dmg * 1.5
			e["stun"] = 1.0
			_flash_enemy(e)

# охота: если долго бродить по этажу, один раз выходит стая (game_config → «Темп и враги»)
func _update_hunts(delta: float) -> void:
	if not level_hunters or not CFG.hunters or boss_alive or hunt_n <= 0:
		return
	hunt_t -= delta
	if hunt_t > 0.0:
		return
	if hunt_t > -1.0:
		_say("Где-то далеко завыли. Пора уходить с этажа.", 2.5)
		hunt_t = -1.0
		hunt_warn = 12.0
	hunt_warn -= delta
	if hunt_warn > 0.0:
		return
	var pp := player.global_position
	var mobs: Array = _mobs_at(_cell_of(pp))
	var swarm: Array[String] = []
	for k: String in mobs:
		if Game.enemy_defs.has(k) and (Game.enemy_defs[k] as EnemyDef).pack_size.y > 1:
			swarm.append(k)
	if swarm.is_empty():
		swarm.assign(mobs)
	for t in range(80):
		var c := Vector2i(randi_range(1, MAP_W - 2), randi_range(1, MAP_H - 2))
		var p := _cc(c)
		if _walk(c) and p.distance_to(pp) > 18.0 and p.distance_to(pp) < 40.0 and not _los(p, pp):
			var kind: String = swarm[randi() % swarm.size()]
			for k in range(hunt_n):
				if enemies.size() >= CFG.max_alive:
					break
				var cc := c + Vector2i(randi_range(-1, 1), randi_range(-1, 1))
				if _walk(cc):
					var e: Dictionary = _spawn_enemy(_cc(cc), kind)
					e["aggro"] = true
			hunt_n = 0
			_say("Стая вышла на охоту.", 2.0)
			return

# копание киркой и взрывами
# пинок (как в Barony): отбрасывает врагов в стены, пропасти и лаву, ломает двери и бочки
func _kick() -> void:
	if driving or kick_cd > 0.0 or stamina < CFG.kick_cost:
		return
	kick_cd = CFG.kick_cooldown
	kick_t = 0.25
	stamina -= CFG.kick_cost
	Audio.play("kick", player.global_position)
	var look := _look_flat()
	var pp := player.global_position
	var hit := false
	for e: Dictionary in enemies.duplicate():
		var en: Node3D = e["node"]
		if not is_instance_valid(en):
			continue
		var to_e := en.global_position - pp
		to_e.y = 0.0
		if to_e.length() < 1.9 + float(e["rad"]) and look.dot(to_e.normalized()) > 0.5:
			var heavy := String(e["kind"]) == "boss" or String(e["kind"]) == "golem" or String(e["kind"]) == "ogre"
			_hit_enemy(e, 2.0 + float(_body_lvl()) * 0.3, look, 0.0, CFG.kick_stun)
			e["vel"] = look * CFG.kick_push * (0.27 if heavy else 1.0)
			e["kicked"] = 0.6
			hit = true
	for i in range(barrels.size() - 1, -1, -1):
		if i >= barrels.size():   # список мог очиститься посреди цикла (смерть героя, новый этаж)
			continue
		var tb := (barrels[i]["pos"] as Vector3) - pp
		tb.y = 0.0
		if tb.length() < 2.0 and look.dot(tb.normalized()) > 0.4:
			_break_barrel(i)
			hit = true
	var fc := _cell_of(pp + look * 1.4)
	if doors.has(fc):
		_hit_door(fc, 2)
		hit = true
	else:
		var kp := _ray_solid(pp + Vector3(0, -0.4, 0), look, 2.0)
		if kp != Vector3.INF and _dig(kp + look * 0.2, CFG.kick_dig_radius):
			hit = true
	if hit:
		shake = maxf(shake, 0.15)
		_hitstop(0.05)

# Хитстоп: на долю секунды замедляем игру при попадании, чтобы удар ощущался.
# Скорость возвращает _end_hitstop() каждый кадр (dungeon.gd → _process). Настройки — game_config → «Бой: попадания и приёмы врагов».
const HITSTOP_MAX := 350   # мс

func _hitstop(t: float) -> void:
	if not CFG.hitstop or t <= 0.0:
		return
	var now := Time.get_ticks_msec()
	if now < _hitstop_rest:
		return
	if hitstop_until == 0:
		_hitstop_from = now
	# удары со всех сторон не складываются в долгую остановку: не дольше HITSTOP_MAX подряд, потом столько же без неё
	var until := mini(now + int(t * CFG.hitstop_length * 1000.0), _hitstop_from + HITSTOP_MAX)
	if until >= _hitstop_from + HITSTOP_MAX:
		_hitstop_rest = until + HITSTOP_MAX
	if until <= hitstop_until:
		return
	hitstop_until = until
	Engine.time_scale = CFG.hitstop_speed

func _end_hitstop() -> void:
	if hitstop_until > 0 and Time.get_ticks_msec() >= hitstop_until:
		hitstop_until = 0
		Engine.time_scale = float(call("_time_base"))
	# предохранитель: мир медленнее, чем должен быть сейчас, — значит, замедление кто-то забыл снять
	if hitstop_until == 0 and scr != "dead" and scr != "end" and not get_tree().paused:
		var base := float(call("_time_base"))
		if Engine.time_scale < base - 0.001:
			Engine.time_scale = base

func _fall_through() -> void:
	falling = 0.0
	if surface:
		# надмир: провалиться некуда — ставим обратно на землю там же, без урона
		var gp := player.global_position
		player.global_position = Vector3(gp.x, _surf_raw(gp.x, gp.z) + 1.0, gp.z)
		vel_y = 0.0
		fall_peak = player.global_position.y
		return
	var dmg := max_hp * 0.2
	_say("Пол не выдержал: это уже этаж ниже!", 3.0)
	if run_floor >= last_floor or _is_boss_floor() and boss_alive:
		player_hp = maxf(1.0, player_hp - dmg)
		var sp := _cc(start_cell)
		player.position = Vector3(sp.x, sp.y + 1.0, sp.z)
		vel_y = 0.0
		fall_peak = player.position.y
		return
	_next_floor()
	last_hit_by = "падение в пропасть"
	_hurt_player(dmg, player.global_position + Vector3(0, -1, 0), {}, false)
