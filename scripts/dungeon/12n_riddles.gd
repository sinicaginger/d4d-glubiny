extends "res://scripts/dungeon/12n6_purpose.gd"
# ЗАГАДКИ: песня камней, каменные близнецы, каменные звери, каменная голова. Это находки (config/finds, FindDef.kind от FIND_RIDDLE):
# значок, заметка, сундук и память о решённом у них общие с остальными (12e_finds.gd).
# Ставятся самыми последними, со своим счётчиком случайностей и запоминаются в мире: всё, что стояло раньше, остаётся на местах.

const RIDDLE_NOTES := [261.6, 329.6, 392.0, 440.0, 523.3, 587.3, 659.3, 784.0, 880.0, 1046.5, 1174.7, 1318.5]   # лад без резких сочетаний
const RIDDLE_BEAT := 0.62        # между нотами песни, с
const RIDDLE_START := 230.0      # первая загадка каждого вида — не дальше этого от места старта, м

static var _bells := {}          # высота → звук колокольчика

# ───── РАССТАНОВКА ─────

func _surf_car_spawn() -> void:
	super()
	_riddles_place()

func _riddles_place() -> void:
	var wd := _wdef()
	if not wd.on_finds or not wd.on_riddles or wd.finds_density <= 0.0 or try_biome != null:
		return
	var t0 := Time.get_ticks_msec()
	var cells: Array = []
	for d: FindDef in _find_defs():
		Loading.tick()
		if d.kind < FIND_RIDDLE:
			continue
		if d.count <= 0:
			continue
		# до 640 м — с площадью карты, дальше со стороной: на двух километрах их десятки, а не сотни, и загадки головы не повторяются
		var many := float(_ak(d.count)) / _big_k()
		var n := maxi(1, int(round(many * wd.finds_density)))
		var id := d.resource_path.get_file()
		for c: Vector2i in _ways_get("r:" + id, n, _riddle_fits.bind(d), func() -> Array: return _riddle_cells(d, n, id)):
			_find_make(d, c)
			cells.append(c)
	if not cells.is_empty() and dry_map.size() == MAP_W * MAP_H:
		_dry_patch(cells)
	_riddle_hush()
	print("Загадки: %d, %d мс" % [cells.size(), Time.get_ticks_msec() - t0])

# у нерешённой загадки можно спокойно подумать: стаи рядом с ней не появляются (world.tres → riddle_calm). Решил — всё как везде
var _riddle_quiet: Array = []

func _riddle_hush() -> void:
	for rec: Dictionary in _riddle_quiet:
		if not _dry_quiet.any(func(o: Dictionary) -> bool: return is_same(o, rec)):
			rec.erase("quiet")
			for e: Dictionary in rec["live"]:
				e.erase("calm")
	_riddle_quiet.clear()
	var r := _wdef().riddle_calm
	var at := finds.filter(func(f: Dictionary) -> bool: return (f["def"] as FindDef).kind >= FIND_RIDDLE and not bool(f["done"]))
	if r <= 0.0 or at.is_empty():
		return
	for q: Vector2i in _packs:
		for rec: Dictionary in _packs[q]:
			if rec.has("guard") or rec.has("glade"):
				continue
			var p := Vector2((rec["at"] as Vector3).x, (rec["at"] as Vector3).z)
			for f: Dictionary in at:
				if p.distance_to(Vector2((f["pos"] as Vector3).x, (f["pos"] as Vector3).z)) < r:
					rec["quiet"] = true
					for e: Dictionary in rec["live"]:
						e["calm"] = true
					_riddle_quiet.append(rec)
					break

func _dry_hush(way: Array[Vector2i], r: float) -> void:
	super(way, r)
	_riddle_hush()

func _find_solved(f: Dictionary) -> void:
	super(f)
	if (f["def"] as FindDef).kind >= FIND_RIDDLE:
		_riddle_hush()

func _riddle_cells(d: FindDef, n: int, id: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["riddle", id, int(surf_loc.get("seed", 1))])
	var taken: Array = _busy_cells()
	for m: Dictionary in surf_marks:
		if String(m["kind"]) != "boss":
			taken.append(m["cell"])
	var home := wild_cell if wild_cell.x >= 0 else village_cell
	var ways := _ways() if d.by_way else []
	var out: Array = []
	for k in n:
		Loading.tick()
		for t in 9000:   # ровный круг нужного размера попадается один раз на сотни проб
			var c := Vector2i(rng.randi_range(10, MAP_W - 11), rng.randi_range(10, MAP_H - 11))
			if k == 0 and t < 3000:   # первая — недалеко от старта, чтобы с загадками познакомиться сразу
				c = home + Vector2i((Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50.0, RIDDLE_START) / CELL).round())
			elif not ways.is_empty() and t < 900:
				c = _way_cell(rng, ways)
			if _riddle_fits(c, d) and _surf_far(c, taken, _wdef().finds_gap * 0.8) and _way_clear(c, false):
				out.append(c)
				taken.append(c)
				break
	return out

# что займёт загадка, кроме середины
func _riddle_spots(d: FindDef, c: Vector2i) -> Array[Vector2i]:
	if d.kind == 8:
		var out: Array[Vector2i] = [c + _twin_side(c).orth * 3]
		out.append_array(_twin_cells(c, -1))
		out.append_array(_twin_cells(c, 1))
		return out
	if d.kind == 10:
		return [c + _head_face(c) * 3] as Array[Vector2i]
	return _find_ring(d, c)

func _riddle_fits(c: Vector2i, d: FindDef) -> bool:
	if c.x < 10 or c.y < 10 or c.x > MAP_W - 11 or c.y > MAP_H - 11 or not _reach(c) or _valley_floor(c) or not _surf_free3(c, 0.9):
		return false
	var t := _journey_t(c)
	if t < d.from or t > d.to or _highway_dist(c) * CELL < _wdef().highway_quiet or (dry_map.size() == MAP_W * MAP_H and not _dry_ok(c)):
		return false
	if not _glade_at(_cc(c)).is_empty():   # на поляне с монстрами не подумаешь
		return false
	for q: Vector2i in _riddle_spots(d, c):
		if not _find_free(q) or absf(_fh(q) - _fh(c)) > (1.6 if d.kind != 8 else 2.2):
			return false
	return true

func _riddle_make(f: Dictionary, rng: RandomNumberGenerator) -> void:
	for q: Vector2i in _riddle_spots(f["def"], f["cell"]):
		surf_props[q] = "find"
	match (f["def"] as FindDef).kind:
		7: _song_make(f, rng)
		8: _twins_make(f, rng)
		9: _beasts_make(f, rng)
		10: _head_make(f, rng)

func _riddle_text(it: Dictionary) -> String:
	var f: Dictionary = it["find"]
	match (f["def"] as FindDef).kind:
		7:
			if float(f["play"]) >= 0.0:
				return ""
			return "[E] Послушать песню" if not it.has("stone") else "[E] Коснуться камня"
		8: return "[E] Поднять камень" if it.has("loose") else "[E] Поставить камень сюда"
		9: return "[E] Повернуть зверя"
		10: return "[E] Поговорить с камнем" if _t >= float(f.get("mute", 0.0)) else "Камень молчит"
	return ""

func _riddle_use(it: Dictionary) -> void:
	var f: Dictionary = it["find"]
	match (f["def"] as FindDef).kind:
		7: _song_touch(f, it)
		8: _twins_use(f, it)
		9: _beast_turn(f, int(it["beast"]))
		10: _head_ask(f)

func _riddle_tick(f: Dictionary, delta: float) -> void:
	match (f["def"] as FindDef).kind:
		7: _song_tick(f, delta)
		8: _twins_tick(f)
		10: _head_tick(f)

# ── общее: каменная тумба и колокольчик ──

func _riddle_block(p: Vector3, w: float, h: float, col: Color, moss: Color) -> void:
	_vox_begin()
	_rl_part(["stone", p, w, h, col, moss])
	_rl_as("-")
	_vox_box(p + Vector3(-w * 1.2, -2.0, -w), p + Vector3(w * 1.2, h * 0.3, w), col.darkened(0.1))
	_vox_box(p + Vector3(-w, h * 0.3, -w * 0.85), p + Vector3(w, h, w * 0.85), col)
	_vox_box(p + Vector3(-w * 0.8, h, -w * 0.7), p + Vector3(w * 0.4, h + 0.1, w * 0.7), moss)
	_vox_flush()

# камень, который носят и переставляют: из кубиков, свой узел
func _riddle_loose(parent: Node3D, p: Vector3, w: float, h: float, col: Color) -> Node3D:
	var n := Node3D.new()
	n.position = p
	parent.add_child(n)
	_mesh_box(n, Vector3(0, h * 0.18, 0), Vector3(w * 2.2, h * 0.36, w * 2.0), col.darkened(0.12))
	_mesh_box(n, Vector3(0, h * 0.65, 0), Vector3(w * 1.8, h * 0.7, w * 1.6), col)
	return n

func _riddle_glow(mi: MeshInstance3D, col: Color, on: bool) -> void:
	mi.material_override = _mat(col, 2.6) if on else _mat(col.lerp(Color(0.3, 0.3, 0.32), 0.75))

# звук колокольчика нужной высоты: считается один раз
func _bell(at: Vector3, hz: float, vol := 0.0) -> void:
	if not _bells.has(hz):
		var rate := 22050
		var n := int(rate * 1.1)
		var b := PackedByteArray()
		b.resize(n * 2)
		for i in n:
			var t := float(i) / float(rate)
			var v := sin(TAU * hz * t) * exp(-3.6 * t) + 0.4 * sin(TAU * hz * 2.0 * t) * exp(-5.5 * t) + 0.18 * sin(TAU * hz * 3.01 * t) * exp(-9.0 * t)
			b.encode_s16(i * 2, int(clampf(v * 0.5 * minf(1.0, t * 180.0) * minf(1.0, (1.1 - t) * 20.0), -1.0, 1.0) * 32000.0))
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = rate
		w.data = b
		_bells[hz] = w
	var p: AudioStreamPlayer3D = Audio._free3()
	p.stream = _bells[hz]
	p.volume_db = vol
	p.pitch_scale = 1.0
	p.global_position = at
	p.play()

# ───── ПЕСНЯ КАМНЕЙ ─────

func _song_make(f: Dictionary, rng: RandomNumberGenerator) -> void:
	var d: FindDef = f["def"]
	var gray := Color(0.52, 0.52, 0.56)
	var moss := _surf_biome_at(f["cell"]).grass_color.darkened(0.15)
	f["stones"] = []
	f["song"] = []
	f["got"] = 0
	f["play"] = -1.0
	var ring := _find_ring(d, f["cell"])
	for k in ring.size():
		var p := _cc(ring[k])
		p.y = _surf_h(p)
		var h := (3.0 - 1.5 * float(k) / maxf(1.0, float(ring.size() - 1))) * d.size   # чем ниже камень, тем выше голос
		_riddle_block(p, 0.42 * d.size, h, gray, moss)
		_static_box(p + Vector3(0, h * 0.5, 0), Vector3(1.0 * d.size, h, 0.9 * d.size))
		var col := Color.from_hsv(float(k) / float(ring.size()), 0.45, 1.0)
		var belt := Node3D.new()
		belt.position = p
		world_root.add_child(belt)
		var s := {"node": belt, "pos": p, "h": h, "col": col, "off": 0.0,
			"mi": _mesh_box(belt, Vector3(0, h * 0.72, 0), Vector3(0.9 * d.size, 0.22, 0.8 * d.size), col)}
		_riddle_glow(s["mi"], col, bool(f["done"]))
		(f["stones"] as Array).append(s)
		if not bool(f["done"]):
			interacts.append({"kind": "find", "pos": p + Vector3(0, 0.9, 0), "find": f, "stone": k, "node": belt})
	var last := -1
	for k in d.song:   # подряд одна и та же нота не звучит: её легко пропустить
		var i := rng.randi() % ring.size()
		if i == last:
			i = (i + 1 + rng.randi() % maxi(1, ring.size() - 1)) % ring.size()
		(f["song"] as Array).append(i)
		last = i
	if bool(f["done"]):
		return
	# запевала — низкий камень в середине
	var root: Node3D = f["node"]
	f["lead"] = _riddle_loose(root, Vector3(0, -0.1, 0), 0.5 * d.size, 0.7, gray.lightened(0.05))
	f["lead_mi"] = _mesh_box(root, Vector3(0, 0.66, 0), Vector3(0.5, 0.1, 0.5) * d.size, d.color)
	_riddle_glow(f["lead_mi"], d.color, true)
	interacts.append({"kind": "find", "pos": (f["pos"] as Vector3) + Vector3(0, 0.6, 0), "find": f, "node": root})

func _song_note(f: Dictionary, i: int) -> void:
	var s: Dictionary = f["stones"][i]
	_riddle_glow(s["mi"], s["col"], true)
	s["off"] = _t + RIDDLE_BEAT * 0.8
	_bell((s["pos"] as Vector3) + Vector3(0, 1.5, 0), RIDDLE_NOTES[i % RIDDLE_NOTES.size()])

func _song_touch(f: Dictionary, it: Dictionary) -> void:
	if float(f["play"]) >= 0.0:
		return   # пока песня звучит, слушаем
	if not it.has("stone"):
		f["play"] = 0.0
		f["got"] = 0
		f["next"] = 0
		if not f.has("heard"):
			f["heard"] = true
			_say("Камень поёт. Повтори за ним", 3.0, (f["def"] as FindDef).color)
		return
	var i := int(it["stone"])
	_song_note(f, i)
	if not f.has("heard"):
		_say("Отзывается. А песню знает камень в середине", 3.0)
		return
	var song: Array = f["song"]
	if int(song[int(f["got"])]) != i:
		f["got"] = 0
		_say("Не та песня. Послушай ещё раз", 2.0)
		return
	f["got"] = int(f["got"]) + 1
	if int(f["got"]) >= song.size():
		_find_solved(f)
		for s: Dictionary in f["stones"]:
			_riddle_glow(s["mi"], s["col"], true)
		if is_instance_valid(f.get("lead")):
			(f["lead"] as Node).queue_free()   # на его месте встаёт сундук
			(f["lead_mi"] as Node).queue_free()

func _song_tick(f: Dictionary, delta: float) -> void:
	for s: Dictionary in f["stones"]:
		if float(s["off"]) > 0.0 and _t >= float(s["off"]):
			s["off"] = 0.0
			_riddle_glow(s["mi"], s["col"], false)
	if float(f["play"]) < 0.0:
		return
	f["play"] = float(f["play"]) + delta
	var n := int(f["next"])
	if n >= (f["song"] as Array).size():
		if float(f["play"]) >= float(n) * RIDDLE_BEAT + 0.35:
			f["play"] = -1.0
	elif float(f["play"]) >= float(n) * RIDDLE_BEAT + 0.35:
		_song_note(f, f["song"][n])
		f["next"] = n + 1

# ───── КАМЕННЫЕ БЛИЗНЕЦЫ ─────

# в какую сторону от середины разложены узоры: along — к узорам, orth — к лежащему камню
func _twin_side(c: Vector2i) -> Dictionary:
	return {"along": Vector2i(1, 0), "orth": Vector2i(0, 1)} if (c.x + c.y) % 2 == 0 else {"along": Vector2i(0, 1), "orth": Vector2i(1, 0)}

func _twin_cells(c: Vector2i, side: int) -> Array[Vector2i]:
	var m: Vector2i = c + (_twin_side(c).along as Vector2i) * 3 * side
	var out: Array[Vector2i] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			out.append(m + Vector2i(x, y))
	return out

func _twins_make(f: Dictionary, rng: RandomNumberGenerator) -> void:
	var d: FindDef = f["def"]
	var root: Node3D = f["node"]
	var o: Vector3 = f["pos"]
	var gray := Color(0.6, 0.58, 0.54)
	var idx := range(9)
	for k in range(8, 0, -1):   # перемешать своим счётчиком: узор у места всегда один
		var j := rng.randi() % (k + 1)
		var v: int = idx[k]
		idx[k] = idx[j]
		idx[j] = v
	var full: Array = idx.slice(0, d.stones)
	f["miss"] = int(full[0])
	f["at"] = -1        # где сейчас лежащий камень: −1 — на земле, −2 — в руках, иначе место второго узора
	f["spots"] = []
	for side: int in [-1, 1]:
		var cs := _twin_cells(f["cell"], side)
		for k in 9:
			var p := _cc(cs[k])
			p.y = _surf_h(p)
			_mesh_box(root, p - o + Vector3(0, 0.02, 0), Vector3(1.3, 0.16, 1.3), gray.darkened(0.35))
			if side == 1:
				(f["spots"] as Array).append(p)
			if full.has(k) and (side == -1 or k != int(f["miss"]) or bool(f["done"])):
				var h := 1.15 * d.size
				_riddle_loose(root, p - o, 0.38 * d.size, h, gray)
				_static_box(p + Vector3(0, h * 0.5, 0), Vector3(0.8 * d.size, h, 0.75 * d.size))
			elif side == 1 and not bool(f["done"]):
				interacts.append({"kind": "find", "pos": p + Vector3(0, 0.5, 0), "find": f, "spot": k, "node": root, "used": true})
	if bool(f["done"]):
		return
	var lp := _cc((f["cell"] as Vector2i) + (_twin_side(f["cell"]).orth as Vector2i) * 3)
	lp.y = _surf_h(lp)
	f["lay"] = lp
	f["loose"] = _riddle_loose(root, lp - o, 0.38 * d.size, 1.15 * d.size, gray.lightened(0.12))
	(f["loose"] as Node3D).rotation = Vector3(0, 0.6, PI * 0.5)
	f["mark"] = _mesh_box(f["loose"], Vector3(0, 0.7 * d.size, 0), Vector3(0.72, 0.16, 0.66) * d.size, d.color, 1.8)
	f["lit"] = {"kind": "find", "pos": lp + Vector3(0, 0.6, 0), "find": f, "loose": true, "node": root}
	interacts.append(f["lit"])

func _twins_use(f: Dictionary, it: Dictionary) -> void:
	var stone: Node3D = f["loose"]
	if it.has("loose"):
		f["at"] = -2
		stone.rotation = Vector3.ZERO
		_twins_spots(f, true)
		Audio.play("pickup", player.global_position)
		if not f.has("told"):
			f["told"] = true
			_say("Рядом два узора. В одном не хватает камня", 3.0, (f["def"] as FindDef).color)
		return
	var k := int(it["spot"])
	var p: Vector3 = f["spots"][k]
	f["at"] = k
	stone.position = p - (f["pos"] as Vector3)
	_twins_spots(f, false)
	(f["lit"] as Dictionary)["pos"] = p + Vector3(0, 0.6, 0)
	_burst(p + Vector3(0, 0.3, 0), Color(0.6, 0.58, 0.54), 8, 2.0)
	if k == int(f["miss"]):
		_static_box(p + Vector3(0, 0.6, 0), Vector3(0.8, 1.2, 0.75))
		_bell(p, RIDDLE_NOTES[4])
		_find_solved(f)
	else:
		_bell(p, RIDDLE_NOTES[0] * 0.5)
		_say("Встал, но узоры не сошлись", 2.0)

# пустые места отзываются, только пока камень в руках
func _twins_spots(f: Dictionary, held: bool) -> void:
	for o: Dictionary in interacts:
		if o.has("find") and is_same(o["find"], f):
			o["used"] = (not held) if o.has("spot") else held
	cur_interact = {}

func _twins_tick(f: Dictionary) -> void:
	if int(f["at"]) != -2:
		return
	var stone: Node3D = f["loose"]
	if player.global_position.distance_to(f["pos"]) > 32.0 or driving or riding:   # унести его нельзя
		f["at"] = -1
		stone.position = (f["lay"] as Vector3) - (f["pos"] as Vector3)
		stone.rotation = Vector3(0, 0.6, PI * 0.5)
		(f["lit"] as Dictionary)["pos"] = (f["lay"] as Vector3) + Vector3(0, 0.6, 0)
		_twins_spots(f, false)
		_say("Камень остался там, где лежал", 2.0)
		return
	stone.global_position = player.global_position + Vector3(0, 1.15, 0)
	stone.rotation.y = player.rotation.y

# ───── КАМЕННЫЕ ЗВЕРИ ─────

func _beasts_make(f: Dictionary, rng: RandomNumberGenerator) -> void:
	var d: FindDef = f["def"]
	var ring := _find_ring(d, f["cell"])
	f["beasts"] = []
	var turns: Array[int] = []
	turns.resize(ring.size())
	turns.fill(0)
	if not bool(f["done"]):   # запутываем теми же поворотами, какими распутывают, — значит, решение всегда есть
		while turns.all(func(t: int) -> bool: return t == 0):
			for k in ring.size():
				for j in rng.randi() % 4:
					for q: int in _beast_pair(d, k, ring.size()):
						turns[q] = (turns[q] + 1) % 4
	for k in ring.size():
		var p := _cc(ring[k])
		p.y = _surf_h(p)
		var n := Node3D.new()
		n.position = p
		world_root.add_child(n)
		var s := d.size
		var gray := Color(0.6, 0.57, 0.53).darkened(0.06 * float(k % 3))
		_mesh_box(n, Vector3(0, 0.05, 0), Vector3(1.5, 0.5, 1.5) * s, gray.darkened(0.25))
		_mesh_box(n, Vector3(0, 0.75, 0.12) * s, Vector3(0.85, 0.95, 1.0) * s, gray)             # туловище; морда смотрит по −Z
		_mesh_box(n, Vector3(0, 0.62, -0.45) * s, Vector3(0.6, 0.6, 0.25) * s, gray.lightened(0.06))   # грудь
		_mesh_box(n, Vector3(0, 1.5, -0.25) * s, Vector3(0.72, 0.62, 0.7) * s, gray.lightened(0.04))    # голова
		_mesh_box(n, Vector3(0, 1.36, -0.72) * s, Vector3(0.34, 0.28, 0.34) * s, gray.darkened(0.12))   # морда
		for sx: float in [-1.0, 1.0]:
			_mesh_box(n, Vector3(0.24 * sx, 1.93, -0.1) * s, Vector3(0.2, 0.36, 0.16) * s, gray.darkened(0.08))
		_mesh_box(n, Vector3(0, 0.9, 0.78) * s, Vector3(0.24, 0.9, 0.3) * s, gray.darkened(0.08))      # хвост
		var eyes: Array = []
		for sx: float in [-1.0, 1.0]:
			eyes.append(_mesh_box(n, Vector3(0.19 * sx, 1.58, -0.61) * s, Vector3(0.14, 0.12, 0.06) * s, d.color))
		_static_box(p + Vector3(0, 0.9 * s, 0), Vector3(1.4, 1.8, 1.4) * s)
		var to := (f["pos"] as Vector3) - p
		var b := {"node": n, "turn": turns[k], "spun": turns[k], "yaw": atan2(-to.x, -to.z), "eyes": eyes}
		n.rotation.y = float(b["yaw"]) + PI * 0.5 * float(turns[k])
		(f["beasts"] as Array).append(b)
		_beast_eyes_lit(f, b)
		if not bool(f["done"]):
			interacts.append({"kind": "find", "pos": p + Vector3(0, 0.9, 0), "find": f, "beast": k, "node": n})

# кто поворачивается, когда тронули зверя k
func _beast_pair(d: FindDef, k: int, n: int) -> Array:
	return [k, (k + 1) % n] if d.linked and n > 1 else [k]

func _beast_eyes_lit(f: Dictionary, b: Dictionary) -> void:
	for e: MeshInstance3D in b["eyes"]:
		_riddle_glow(e, (f["def"] as FindDef).color, int(b["turn"]) == 0)

func _beast_turn(f: Dictionary, k: int) -> void:
	var bs: Array = f["beasts"]
	for q: int in _beast_pair(f["def"], k, bs.size()):
		var b: Dictionary = bs[q]
		b["turn"] = (int(b["turn"]) + 1) % 4
		b["spun"] = int(b["spun"]) + 1   # угол только растёт: зверь не крутится назад через весь круг
		var tw := (b["node"] as Node3D).create_tween()
		tw.tween_property(b["node"], "rotation:y", float(b["yaw"]) + PI * 0.5 * float(b["spun"]), 0.45).set_trans(Tween.TRANS_CUBIC)
		_beast_eyes_lit(f, b)
		_burst((b["node"] as Node3D).global_position + Vector3(0, 0.2, 0), Color(0.6, 0.57, 0.53), 5, 1.6)
		_bell((b["node"] as Node3D).global_position, RIDDLE_NOTES[5] if int(b["turn"]) == 0 else RIDDLE_NOTES[1] * 0.5, -4.0)
	if not f.has("told"):
		f["told"] = true
		_say("Глаза горят у тех, кто смотрит в середину" , 3.5, (f["def"] as FindDef).color)
	if bs.all(func(b: Dictionary) -> bool: return int(b["turn"]) == 0):
		_find_solved(f)

# ───── КАМЕННАЯ ГОЛОВА ─────

# куда смотрит голова: к старту, чтобы подходили с лица
func _head_face(c: Vector2i) -> Vector2i:
	var v := (wild_cell if wild_cell.x >= 0 else village_cell) - c
	return Vector2i(signi(v.x), 0) if absi(v.x) > absi(v.y) else Vector2i(0, 1 if v.y >= 0 else -1)

func _head_make(f: Dictionary, _rng: RandomNumberGenerator) -> void:
	var d: FindDef = f["def"]
	var root: Node3D = f["node"]
	var fc := _head_face(f["cell"])
	f["cell_end"] = (f["cell"] as Vector2i) + fc * 3   # сундук — перед лицом
	var s := d.size
	var gray := Color(0.55, 0.55, 0.54)
	var moss := _surf_biome_at(f["cell"]).grass_color.darkened(0.12)
	var h := Node3D.new()
	h.rotation = Vector3(0.0, atan2(-float(fc.x), -float(fc.y)), 0.07)   # вросла в землю чуть набок
	root.add_child(h)
	_mesh_box(h, Vector3(0, 0.9, 0.1) * s, Vector3(2.3, 3.0, 2.1) * s, gray)
	_mesh_box(h, Vector3(0, 2.5, 0.15) * s, Vector3(2.0, 0.5, 1.8) * s, gray.lightened(0.05))
	_mesh_box(h, Vector3(-0.2, 2.8, 0.25) * s, Vector3(1.5, 0.16, 1.4) * s, moss)
	_mesh_box(h, Vector3(0.9, 2.55, 0.5) * s, Vector3(0.6, 0.4, 0.9) * s, moss.darkened(0.1))
	_mesh_box(h, Vector3(0, 1.95, -1.0) * s, Vector3(2.1, 0.32, 0.4) * s, gray.darkened(0.12))      # брови
	_mesh_box(h, Vector3(0, 1.3, -1.15) * s, Vector3(0.44, 1.0, 0.5) * s, gray.darkened(0.05))      # нос
	_mesh_box(h, Vector3(0, 0.52, -0.98) * s, Vector3(1.2, 0.2, 0.2) * s, gray.darkened(0.45))      # рот
	_mesh_box(h, Vector3(0, 0.3, -1.0) * s, Vector3(1.3, 0.2, 0.3) * s, gray.darkened(0.05))
	for sx: float in [-1.0, 1.0]:
		_mesh_box(h, Vector3(1.22 * sx, 1.4, 0.0) * s, Vector3(0.24, 0.9, 0.6) * s, gray.darkened(0.1))   # уши
	var eyes: Array = []
	for sx: float in [-1.0, 1.0]:
		eyes.append(_mesh_box(h, Vector3(0.58 * sx, 1.62, -0.97) * s, Vector3(0.42, 0.24, 0.12) * s, d.color))
	f["eyes"] = eyes
	f["awake"] = false
	for e: MeshInstance3D in eyes:
		_riddle_glow(e, d.color, false)
	_static_box((f["pos"] as Vector3) + Vector3(0, 1.4 * s, 0), Vector3(2.4, 2.9, 2.4) * s)
	if not bool(f["done"]):
		var at := (f["pos"] as Vector3) + Vector3(fc.x, 0, fc.y) * 1.7 * s
		interacts.append({"kind": "find", "pos": Vector3(at.x, _surf_h(at) + 0.9, at.z), "find": f, "node": root})

func _head_tick(f: Dictionary) -> void:
	var on := _t >= float(f.get("mute", 0.0)) and player.global_position.distance_to(f["pos"]) < 11.0
	if on == bool(f["awake"]):
		return
	f["awake"] = on
	for e: MeshInstance3D in f["eyes"]:
		_riddle_glow(e, (f["def"] as FindDef).color, on)
	if on:
		_bell(f["pos"], RIDDLE_NOTES[0] * 0.25, 2.0)

var _head_f := {}            # с какой головой говорим
var _head_ways: Array = []   # ответы в том порядке, в каком показаны: [слова, верно ли]

# какая загадка у этой головы: у соседних — разные
func _head_riddle(f: Dictionary) -> PackedStringArray:
	var d: FindDef = f["def"]
	var good := d.riddles.filter(func(r: String) -> bool: return r.split("|", false).size() >= 3)
	if good.is_empty():
		return PackedStringArray()
	var i := 0
	for o: Dictionary in finds:
		if is_same(o, f):
			break
		if is_same(o["def"], d):
			i += 1
	return String(good[(i + int(surf_loc.get("seed", 1))) % good.size()]).split("|", false)

func _head_ask(f: Dictionary) -> void:
	if _t < float(f.get("mute", 0.0)):
		return
	var r := _head_riddle(f)
	if r.is_empty() or talk_ui == null:   # загадок нет — отдаёт сундук так
		_find_solved(f)
		return
	_head_f = f
	_head_ways = []
	for k in range(1, r.size()):
		_head_ways.append([r[k].strip_edges(), k == 1])
	_head_ways.shuffle()
	var ch: Array = _head_ways.map(func(w: Array) -> String: return w[0])
	ch.append("Уйти")
	_post_say("riddle", (f["def"] as FindDef).title, r[0].strip_edges(), ch)

func _talk_choice(i: int) -> void:
	if _post_mode != "riddle":
		super(i)
		return
	var f := _head_f
	if i < 0 or i >= _head_ways.size():
		_talk_close()
		return
	var d: FindDef = f["def"]
	if bool(_head_ways[i][1]):
		_post_say("bye", d.title, d.riddle_right)
		_find_solved(f)
	else:
		f["mute"] = _t + d.riddle_wait
		_post_say("bye", d.title, d.riddle_wrong)
