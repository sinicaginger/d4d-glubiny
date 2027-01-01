extends "res://scripts/dungeon/12k_roadside.gd"
# МУСОР. Где лежит, сбор и сдача — config/litter.tres (LitterDef), какой бывает — config/litter/*.tres (LitterKindDef),
# вид — scripts/common/litter_look.gd. Кучи ставятся последними и ничего в мире не занимают: выключишь — мир тот же.
# Рядом с героем вещи куч появляются, вдали пропадают; что собрано, помнит число gone (бит — одна вещь).
# Хранится у героя в этом мире, "litter": {bag: вид → штук, gone: куча → биты}.

const LIT_FILE := "res://config/litter.tres"
const LIT_DIR := "res://config/litter/"
const LIT_MAX := 16

var lit_spots: Array = []        # {key, at: Vector2, deck, cap, seed, n, gone, node, parts: [{node, pos, kind, i}], y}
var lit_bag := {}                # имя файла вида → сколько в мешке
var _lit_gone := {}              # ключ кучи → что в ней уже собрано
var _lit_d: LitterDef
var _lit_kit: LitterLook
var _lit_mesh := {}
var _lit_bins: Array = []        # {node, it}
var _lit_t := 0.0
var _lit_hot_t := 0.0
var _lit_md := ""
var _lit_was_real := false
var _lit_full_t := -99.0
var _lit_wait := false           # мир ещё строится: кучи лягут, когда всё остальное уже стоит
var _lit_grass0: Image           # где трава не растёт и без мусора

func _lit_def() -> LitterDef:
	if _lit_d == null:
		_lit_d = load(LIT_FILE) as LitterDef if ResourceLoader.exists(LIT_FILE) else LitterDef.new()
	return _lit_d

func _lit_kinds() -> Array:
	return _dir_res(LIT_DIR).filter(func(r: Resource) -> bool: return r is LitterKindDef and (r as LitterKindDef).enabled and (r as LitterKindDef).often > 0.0 and (_lit_junk() or not _lit_kept(r)))

func _lit_junk() -> bool:
	return (load("res://config/craft.tres") as CraftDef).junk_on

# пригодится или съедобно: в счёт мешка не идёт и в бак не сдаётся
func _lit_kept(k: LitterKindDef) -> bool:
	return k != null and (k.keep or k.food != "")

func _lit_kind(id: String) -> LitterKindDef:
	var p := LIT_DIR + id + ".tres"
	return load(p) as LitterKindDef if ResourceLoader.exists(p) else null

func _lit_id(k: LitterKindDef) -> String:
	return k.resource_path.get_file().get_basename()

func _lit_count() -> int:
	var n := 0
	for k: String in lit_bag:
		if not _lit_kept(_lit_kind(k)):
			n += int(lit_bag[k])
	return n

# ───── СОХРАНЕНИЕ ─────

func _prog_save(h: Dictionary) -> void:
	super(h)
	h["litter"] = {"bag": lit_bag.duplicate(), "gone": _lit_gone.duplicate()}

func _hero_load() -> void:
	super()
	var hs: Variant = sv.get("heroes")
	var w: Variant = (hs as Dictionary).get(_hero_id(), {}) if hs is Dictionary else {}
	var s: Dictionary = (w as Dictionary).get("litter", {}) if w is Dictionary else {}
	lit_bag = (s.get("bag", {}) as Dictionary).duplicate()
	_lit_gone = (s.get("gone", {}) as Dictionary).duplicate()

# ───── РАССТАНОВКА (самой последней: дороги, заправки, автоматы, вышки уже стоят) ─────

func _surf_gather() -> void:
	super()
	_lit_wait = true

func _finish_floor() -> void:
	super()
	if _lit_wait:
		_lit_wait = false
		_lit_place()

# трава вокруг мусора примята, на чистом месте поднимается снова
func _sg_prepare() -> void:
	super()
	_lit_grass0 = null
	var t: Texture2D = _sg_blade_mat.get_shader_parameter("no_grass") if sg_on and _sg_blade_mat != null else null
	if t != null:
		_lit_grass0 = t.get_image()
	_lit_grass()

func _lit_grass() -> void:
	if _lit_grass0 == null:
		return
	var im := _lit_grass0.duplicate() as Image
	if not _lit_wait:
		for s: Dictionary in lit_spots:
			if not bool(s["deck"]) and _lit_left(s) > 0:
				_lit_press(im, s["at"], _lit_def().spread * _lit_def().press)
		for b: Dictionary in _lit_bins:
			if not is_instance_valid(b["node"]):
				continue   # мир перестраивается (выход из пещеры): баки поставит заново _lit_place
			var p := (b["node"] as Node3D).position
			_lit_press(im, Vector2(p.x, p.z), 0.7)
	if _fire_def().fire:   # у костров выгорела
		for e: Dictionary in _fire_all:
			var p: Vector3 = e["pos"]
			_lit_press(im, Vector2(p.x, p.z), _fire_def().bare)
	for vi: int in _grow_at:   # у оживших мест вытоптана: грядки, фонари, стол с урожаем
		for b: Array in _grow_at[vi].get("bare", []):
			_lit_press(im, Vector2((b[0] as Vector3).x, (b[0] as Vector3).z), b[1])
	(_sg_blade_mat.get_shader_parameter("no_grass") as ImageTexture).update(im)

func _lit_press(im: Image, at: Vector2, r: float) -> void:
	if r <= 0.0:
		return
	for y in range(int((at.y - r) / HM_RES), int((at.y + r) / HM_RES) + 1):
		for x in range(int((at.x - r) / HM_RES), int((at.x + r) / HM_RES) + 1):
			if x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height() and (Vector2(x, y) * HM_RES).distance_to(at) < r * (0.8 + 0.4 * float(absi(hash(Vector2i(x, y))) % 100) / 100.0):
				im.set_pixel(x, y, Color.WHITE)

func _lit_place() -> void:
	for s: Dictionary in lit_spots:
		_lit_hide(s)
	lit_spots = []
	for b: Dictionary in _lit_bins:
		interacts.erase(b["it"])
		if is_instance_valid(b["node"]):
			(b["node"] as Node).queue_free()
	_lit_bins = []
	if ["litter", "litter_bin"].has(String(cur_interact.get("kind", ""))):
		cur_interact = {}
	var d := _lit_def()
	if not d.enabled or Game.nature_only() or try_biome != null:
		_lit_grass()
		return
	_lit_was_real = _car_real()
	var sd := int(surf_loc.get("seed", 1))
	if not surf_highway.is_empty():
		_lit_road("h", surf_highway, surf_highway_hw, d.on_highway, sd)
	if d.on_dirt > 0.0:
		for i in surf_road_pts.size():
			if surf_road_pts[i] != surf_highway:
				_lit_road("r%d" % i, surf_road_pts[i], surf_road_hw[i], d.on_dirt, sd)
	_lit_skyway(d, sd)
	for p: Dictionary in captured_places:
		var rng := _lit_rng("c" + String(p["key"]), sd)
		var o: Vector3 = p["o"]
		for k in d.at_captured:
			for t in 12:   # и внутри двора, и вокруг забора
				var q := Vector2(o.x, o.z) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.0, float(CAP_R) * CELL * 1.7)
				if _lit_free(q):
					_lit_add("c%s:%d" % [p["key"], k], q, rng.randi(), true)
					break
	for s: Dictionary in stations:
		var rng := _lit_rng("s" + str(s["cell"]), sd)
		var xf := Transform3D(Basis(Vector3.UP, float(s["yaw"])), s["pos"])
		for k in d.at_station:   # с боков и позади площадки
			var side := [-1.0, 1.0][k % 2] as float
			var q := xf * (Vector3(side * (StationLook.PAD.x * 0.5 + 1.6), 0, rng.randf_range(-2.0, 7.0)) if k % 3 != 2 else Vector3(rng.randf_range(-7.0, 6.0), 0, StationLook.PAD.y * 0.5 + 1.8))
			_lit_add("s%s:%d" % [_poi_key(s["cell"]), k], Vector2(q.x, q.z), rng.randi())
	var stops: Array[Vector3] = []   # автоматы в одном ряду — одна остановка
	for it: Dictionary in side_vends:
		if stops.any(func(v: Vector3) -> bool: return v.distance_to(it["pos"]) < 6.0):
			continue
		stops.append(it["pos"])
		var c := _cell_of(it["pos"])
		var rng := _lit_rng("v" + str(c), sd)
		for k in d.at_vending:
			var q := Vector2((it["pos"] as Vector3).x, (it["pos"] as Vector3).z) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.8, 3.2)
			_lit_add("v%s:%d" % [_poi_key(c), k], q, rng.randi())
	_lit_bins_put(d)
	_lit_grass()
	print("Мусор: куч ", lit_spots.size(), ", баков ", _lit_bins.size())

func _lit_rng(key: String, sd: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()   # свой у каждого места: убавишь в одном — в других всё лежит как лежало
	rng.seed = hash("litter" + key) + sd
	return rng

func _lit_road(key: String, pts: PackedVector2Array, hw: PackedFloat32Array, per_km: float, sd: int) -> void:
	if per_km <= 0.0 or pts.size() < 20:
		return
	var step := 1000.0 / per_km / 0.5   # точки дороги стоят через полметра
	var rng := _lit_rng(key, sd)
	var i := rng.randf() * step
	while int(i) < pts.size() - 4:
		var a := int(i)
		i += step * rng.randf_range(0.5, 1.5)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var off := rng.randf_range(-1.2, 0.9)   # на краю асфальта и у самой обочины: с машины видно
		var sp := rng.randi()
		for s: float in [side, -side]:
			var q := pts[a] + (pts[mini(a + 4, pts.size() - 1)] - pts[a]).normalized().orthogonal() * s * (hw[a] + off)
			if _lit_free(q):
				_lit_add("%s:%d" % [key, a], q, sp)
				break

# у бортика наверху и на земле под полотном
func _lit_skyway(d: LitterDef, sd: int) -> void:
	if d.on_skyway <= 0.0:
		return
	for i in sw_strips.size():
		var s: Dictionary = sw_strips[i]
		if String(s["kind"]) != "main":
			continue
		var pts: PackedVector3Array = s["pts"]
		var ln := 0.0
		for k in pts.size() - 1:
			ln += pts[k].distance_to(pts[k + 1])
		var rng := _lit_rng("w%d" % i, sd)
		for k in int(round(ln / 1000.0 * d.on_skyway)):
			var a := rng.randi_range(2, maxi(2, pts.size() - 4))
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var deck := rng.randf() < 0.5
			var off := float(s["hw"][a]) - 2.2 if deck else rng.randf_range(2.0, float(s["hw"][a]) + 3.0)
			var sp := rng.randi()
			if a + 1 >= pts.size():
				continue
			var dir := Vector2(pts[a + 1].x - pts[a].x, pts[a + 1].z - pts[a].z).normalized()
			var q := Vector2(pts[a].x, pts[a].z) + dir.orthogonal() * side * off
			if deck and _sw_y(q.x, q.y) != -INF or not deck and _lit_free(q):
				_lit_add("w%d:%d" % [i, k], q, sp, false, deck)

# можно ли тут лежать: суша, не стена, не дом и не дерево
func _lit_free(q: Vector2) -> bool:
	var c := _cell_of(Vector3(q.x, 0, q.y))
	return c.x > 3 and c.y > 3 and c.x < MAP_W - 4 and c.y < MAP_H - 4 and _walk(c) and pool_map[_idx(c.x, c.y)] == 0 and _reach(c) \
		and not (surf_props.has(c) and not ["path", "mat", "under_tree", "near_rock"].has(String(surf_props[c])))

# начало игры — светлый мир без следов чужих: у деревни и у места, где герой впервые появляется
func _lit_far(q: Vector2) -> bool:
	var d := _lit_def()
	if not _home_ok(_cell_of(Vector3(q.x, 0, q.y)), _home_far(d.clean_home)):
		return false
	var w := _cc(wild_cell)
	return wild_cell.x < 0 or q.distance_to(Vector2(w.x, w.z)) >= d.clean_start

func _lit_add(key: String, q: Vector2, sp: int, cap := false, deck := false) -> void:
	var d := _lit_def()
	if not _lit_far(q):
		return
	var lo := clampi(mini(d.pieces.x, d.pieces.y), 1, LIT_MAX)
	var n := lo + posmod(sp, clampi(maxi(d.pieces.x, d.pieces.y), 1, LIT_MAX) - lo + 1)
	lit_spots.append({"key": key, "at": q, "deck": deck, "cap": cap, "seed": sp, "n": n, "gone": int(_lit_gone.get(key, 0)), "node": null, "parts": []})

func _lit_left(s: Dictionary) -> int:
	var n := 0
	for i in int(s["n"]):
		if int(s["gone"]) & (1 << i) == 0:
			n += 1
	return n

# ───── БАКИ ─────

func _lit_bins_put(d: LitterDef) -> void:
	if d.bin_home:
		var best := Vector2i(-1, -1)
		for r in range(_wdef().village_radius, _wdef().village_radius + 10):
			for k in 24:
				var c := village_cell + Vector2i((Vector2.from_angle(TAU * float(k) / 24.0 + 0.4) * float(r)).round())
				if best.x < 0 and _inb(c.x, c.y) and _walk(c) and not surf_props.has(c) and surf_road[_idx(c.x, c.y)] == 0 and _lit_bin_ok(_cc(c)):
					best = c
			if best.x >= 0:
				break
		if best.x >= 0:
			var p := _cc(best)
			var v := _cc(village_cell) - p
			_lit_bin(Vector3(p.x, 0, p.z), atan2(-v.x, -v.z))
	if d.bins_highway <= 0.0 or surf_highway.is_empty():
		return
	var step := int(1000.0 / d.bins_highway / 0.5)
	for a in range(mini(step, surf_highway.size()) / 2, surf_highway.size() - 4, step):
		var put := false
		for k in 80:   # занято — чуть дальше по дороге
			var i := a + k * 5
			if put or i > surf_highway.size() - 5:
				break
			var dir := (surf_highway[i + 4] - surf_highway[i]).normalized().orthogonal()
			for s: float in [1.0, -1.0]:
				var q := surf_highway[i] + dir * s * (surf_highway_hw[i] + 0.9)
				if not put and _lit_free(q) and _lit_far(q) and _lit_bin_ok(Vector3(q.x, 0, q.y)):
					_lit_bin(Vector3(q.x, 0, q.y), atan2(dir.x * s, dir.y * s))
					put = true

# ровно и ничего не загораживает
func _lit_bin_ok(p: Vector3) -> bool:
	p.y = _surf_h(p)
	for v: Vector3 in [Vector3(0.7, 0, 0), Vector3(-0.7, 0, 0), Vector3(0, 0, 0.7), Vector3(0, 0, -0.7)]:
		if absf(_surf_h(p + v) - p.y) > 0.3:
			return false
	for it: Dictionary in interacts:
		var q: Vector3 = it["pos"]
		if absf(q.x - p.x) < 3.5 and absf(q.z - p.z) < 3.5:
			return false
	return true

func _lit_bin(p: Vector3, yaw: float) -> void:
	p.y = _surf_h(p) - 0.03
	var b := LitterLook.new()
	world_root.add_child(b)
	b.position = p
	b.rotation.y = yaw
	b.build_bin(_car_real(), _lit_def().sign_bin)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = LitterLook.BIN_SIZE.x * 0.5
	sh.height = LitterLook.BIN_SIZE.y
	cs.shape = sh
	cs.position.y = sh.height * 0.5
	body.add_child(cs)
	b.add_child(body)
	var it := {"kind": "litter_bin", "pos": p + Vector3(0, 0.8, 0), "node": b}
	interacts.append(it)
	_lit_bins.append({"node": b, "it": it})

# ───── ВЕЩИ ─────

func _lit_show(s: Dictionary) -> void:
	var root := Node3D.new()
	world_root.add_child(root)
	s["node"] = root
	s["parts"] = []
	if _lit_left(s) == 0:
		_lit_flowers(s, false)
		return
	var d := _lit_def()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s["seed"])
	var kinds := _lit_kinds().filter(func(k: LitterKindDef) -> bool: return bool(s["cap"]) or not k.only_captured)
	var sum := 0.0
	var far := _lit_to_heart(s["at"])
	var often := {}
	for k: LitterKindDef in kinds:
		often[k] = k.often * lerpf(1.0, k.far_more, far)
		sum += often[k]
	if sum <= 0.0:
		return
	var at: Vector2 = s["at"]
	for i in int(s["n"]):
		var r := rng.randf() * sum
		var kd: LitterKindDef = kinds[-1]
		for k: LitterKindDef in kinds:
			r -= often[k]
			if r <= 0.0:
				kd = k
				break
		var q := at
		for t in 6:   # кучнее к середине; в стену, воду и под дом не кладём
			q = at + Vector2.from_angle(rng.randf() * TAU) * d.spread * rng.randf()
			if bool(s["deck"]) and _sw_y(q.x, q.y) != -INF or not bool(s["deck"]) and _lit_free(q):
				break
			q = at
		var yaw := rng.randf() * TAU
		var v := rng.randi() % maxi(LitterLook.VARIANTS, kd.colors.size())
		var k := d.size * kd.size * rng.randf_range(0.9, 1.12)
		if int(s["gone"]) & (1 << i):
			continue
		var n := _lit_piece(kd, v)
		var up := Vector3.UP
		var p := Vector3(q.x, 0, q.y)
		if bool(s["deck"]):
			p.y = _sw_y(q.x, q.y)
		else:
			p.y = _surf_h(p)
			if sg_on:   # на склоне лежит по склону
				up = Vector3(_surf_h(p - Vector3(0.3, 0, 0)) - _surf_h(p + Vector3(0.3, 0, 0)), 0.6, _surf_h(p - Vector3(0, 0, 0.3)) - _surf_h(p + Vector3(0, 0, 0.3))).normalized()
		var x := up.cross(Vector3(sin(yaw), 0, cos(yaw))).normalized()
		n.transform = Transform3D(Basis(x, up, x.cross(up)).scaled(Vector3.ONE * k), p)
		root.add_child(n)
		(s["parts"] as Array).append({"node": n, "pos": p, "kind": _lit_id(kd), "i": i, "sway": kd.shape == 2, "b": n.basis, "ph": rng.randf() * TAU})

# 0 — у деревни, 1 — у завода (Сердца); нет его в этом мире — у края карты
func _lit_to_heart(q: Vector2) -> float:
	var v := _cc(village_cell)
	var home := Vector2(v.x, v.z)
	var ln := Vector2(MAP_W, MAP_H).length() * 0.5 * CELL
	if final_cell.x >= 0:
		var f := _cc(final_cell)
		ln = home.distance_to(Vector2(f.x, f.z))
	return clampf(home.distance_to(q) / maxf(1.0, ln), 0.0, 1.0)

func _lit_piece(kd: LitterKindDef, v: int) -> Node3D:
	if kd.own_model != null:
		return kd.own_model.instantiate() as Node3D
	var key := "%s#%d" % [_lit_id(kd), v]
	if not _lit_mesh.has(key):
		if _lit_kit == null:
			_lit_kit = LitterLook.new()
			add_child(_lit_kit)
		_lit_mesh[key] = _lit_kit.make(kd, v, _car_real())
	var mi := MeshInstance3D.new()
	mi.mesh = _lit_mesh[key]
	return mi

func _lit_hide(s: Dictionary) -> void:
	if s["node"] != null and is_instance_valid(s["node"]):
		(s["node"] as Node).queue_free()
	s["node"] = null
	s["parts"] = []

# цветы на чистом месте — те же, что растут на лугах (config/materials), но их не сорвать
func _lit_flowers(s: Dictionary, grow: bool) -> void:
	if not _lit_def().flowers or bool(s["deck"]):
		return
	var pool := _materials().values().filter(func(m: MaterialDef) -> bool: return m.plant == 1)
	if pool.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s["seed"]) + 7
	var md: MaterialDef = pool[rng.randi() % pool.size()]
	var want := rng.randi_range(4, 7)
	for i in 30:   # на асфальте не растут
		if want <= 0:
			break
		var q := (s["at"] as Vector2) + Vector2.from_angle(rng.randf() * TAU) * _lit_def().spread * sqrt(rng.randf())
		var c := _cell_of(Vector3(q.x, 0, q.y))
		var yaw := rng.randf() * TAU
		if not _lit_free(q) or _on_road(Vector3(q.x, 0, q.y), md.plant_size * 0.4) or not _surf_biome_at(c).wild_plants:
			continue
		want -= 1
		var key := "%s#%d" % [md.id, i % 4]
		if not _plant_meshes.has(key):
			_plant_meshes[key] = _plant_mesh(md, key)
		var mi := MeshInstance3D.new()
		mi.mesh = _plant_meshes[key]
		mi.position = Vector3(q.x, 0, q.y)
		mi.position.y = _surf_h(mi.position)
		mi.rotation.y = yaw
		(s["node"] as Node3D).add_child(mi)
		if grow:
			mi.scale = Vector3.ONE * 0.01
			var tw := mi.create_tween()
			tw.tween_interval(0.3 + 0.15 * float(want))
			tw.tween_property(mi, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ───── СБОР ─────

# вещи, до которых можно дотянуться
func _lit_near(r: float) -> Array:
	var out: Array = []
	var f := player.global_position - Vector3(0, 0.9, 0)
	for s: Dictionary in lit_spots:
		if (s["parts"] as Array).is_empty() or (s["at"] as Vector2).distance_to(Vector2(f.x, f.z)) > r + _lit_def().spread + 1.0:
			continue
		for p: Dictionary in s["parts"]:
			var v := (p["pos"] as Vector3) - f
			if absf(v.y) < 1.6 and Vector2(v.x, v.z).length() < r:
				out.append([s, p])
	return out

func _find_interact() -> Dictionary:
	var best := super()
	if driving or riding or not surface or not best.is_empty() and String(best["kind"]) != "rope_plan":
		return best
	var near := _lit_near(_lit_def().reach)
	return {"kind": "litter", "pos": near[0][1]["pos"]} if not near.is_empty() else best

func _interact_text(it: Dictionary) -> String:
	var d := _lit_def()
	var n := _lit_count()
	match String(it["kind"]):
		"litter":
			if n >= d.bag and not _lit_near(d.reach).any(func(e: Array) -> bool: return _lit_kept(_lit_kind(e[1]["kind"]))):
				return d.text_full
			return "[E] %s  ·  в мешке %d из %d" % [d.text_take, n, d.bag]
		"litter_bin":
			return "[E] %s: %d" % [d.text_give, n] if n > 0 else "%s  ·  %s" % [d.text_bin, d.text_empty]
		"vending":
			if n > 0 and d.enabled and not bool(it.get("dead", false)):
				return "[E] %s: %d" % [d.text_give, n]
	return super(it)

func _interact() -> void:
	var it := cur_interact
	match String(it.get("kind", "")):
		"litter":
			_lit_take()
			return
		"litter_bin":
			if _lit_count() > 0:
				_lit_give(it)
			return
		"vending":
			if _lit_count() > 0 and _lit_def().enabled and not bool(it.get("dead", false)):
				_lit_give(it)
				return
	super()

# pull — с какого расстояния (0 — на вытянутую руку): магнитная катушка тянет сама, поэтому молча и без записи на диск
func _lit_take(pull := 0.0) -> void:
	var d := _lit_def()
	var room := d.bag - _lit_count()
	var near := _lit_near(pull if pull > 0.0 else d.reach)
	if room <= 0 and not near.any(func(e: Array) -> bool: return _lit_kept(_lit_kind(e[1]["kind"]))):
		if _t - _lit_full_t > 4.0:
			_lit_full_t = _t
			_say(d.text_full, 3.0, Color(1.0, 0.85, 0.6))
		return
	var got := {}
	var full := false
	var spots: Array = []
	for e: Array in near:
		var s: Dictionary = e[0]
		var p: Dictionary = e[1]
		var kd := _lit_kind(p["kind"])
		if not _lit_kept(kd):
			if room <= 0:
				continue
			room -= 1
		elif kd.food != "" and not bool(call("_food_find", kd.food)):
			full = true   # рюкзак полон: пусть лежит
			continue
		var nm := kd.title if kd != null else String(p["kind"])
		got[nm] = int(got.get(nm, 0)) + 1
		if kd == null or kd.food == "":
			lit_bag[p["kind"]] = int(lit_bag.get(p["kind"], 0)) + 1
		s["gone"] = int(s["gone"]) | (1 << int(p["i"]))
		_lit_gone[s["key"]] = s["gone"]
		(s["parts"] as Array).erase(p)
		if not spots.any(func(o: Dictionary) -> bool: return is_same(o, s)):
			spots.append(s)
		_lit_fly(p["node"], 0.05 * float(got.size()))
	if spots.is_empty():
		if full and _t - _lit_full_t > 4.0:
			_lit_full_t = _t
			_say("Рюкзак полон", 2.0, Color(1.0, 0.85, 0.6))
		return
	cur_interact = {}
	Audio.play("pickup", player.global_position)
	var words := PackedStringArray()
	for nm: String in got:
		words.append(nm + (" ×%d" % int(got[nm]) if int(got[nm]) > 1 else ""))
	_log("%s  ·  %d из %d" % [", ".join(words), _lit_count(), d.bag], Color(0.85, 0.9, 0.85))
	for s: Dictionary in spots:
		if _lit_left(s) == 0:
			_lit_clean(s)
	if pull <= 0.0:
		_hero_save()

# вещь прыгает к герою в мешок
func _lit_fly(n: Node3D, wait: float) -> void:
	var from := n.global_position
	var sc := n.scale
	n.reparent(world_root)
	var tw := n.create_tween()
	tw.tween_interval(wait)
	tw.tween_method(func(k: float) -> void:
		var to := player.global_position + Vector3(0, 0.1, 0)
		n.global_position = from.lerp(to, k) + Vector3(0, sin(k * PI) * 0.7, 0)
		if Vanish.on():
			Vanish.dim(n, smoothstep(0.6, 1.0, k))
		else:
			n.scale = sc * (1.0 - 0.7 * k), 0.0, 1.0, 0.32)
	tw.tween_callback(n.queue_free)

func _lit_clean(s: Dictionary) -> void:
	var d := _lit_def()
	if d.clean_xp > 0:
		_gain_xp(d.clean_xp * maxi(1, level), "litter")
	Audio.play("gather", player.global_position)
	_say(d.text_clean, 3.0, Color(0.75, 1.0, 0.75))
	_lit_grass()
	if s["node"] != null:
		_lit_flowers(s, true)

# ───── СДАТЬ ─────

func _lit_give(it: Dictionary) -> void:
	var d := _lit_def()
	var n := _lit_count()
	var gold := 0.0
	var keep := {}
	for id: String in lit_bag:
		var kd := _lit_kind(id)
		if _lit_kept(kd):
			keep[id] = lit_bag[id]
			continue
		gold += float(int(lit_bag[id]) * (kd.gold if kd != null else 1))
	lit_bag = keep
	cur_interact = {}
	var pay := roundi(gold * d.pay)
	sv["gold"] = int(sv.get("gold", 0)) + pay
	Audio.play("gold", it["pos"])
	_say("Сдано вещей: %d" % n + ("  ·  +%d золота" % pay if pay > 0 else ""), 3.0, Color(1.0, 0.9, 0.55))
	if String(it["kind"]) == "vending" and d.drink_for > 0 and n >= d.drink_for:
		_log(d.text_thanks, Color(0.75, 0.95, 1.0))
		_vend_give(it)   # какая банка, автомат скажет сам
	_hero_save()

# ───── КАЖДЫЙ КАДР ─────

func _goals_tick(delta: float) -> void:
	super(delta)
	if surface and _surf_on:
		_lit_tick(delta)

func _lit_tick(delta: float) -> void:
	_lit_hot(delta)
	var pp := player.global_position
	var q := Vector2(pp.x, pp.z)
	_lit_t -= delta
	if _lit_t <= 0.0:
		_lit_t = 0.3
		var d := _lit_def()
		if _lit_was_real != _car_real() and d.enabled:   # переключили реалистичный вид
			_lit_mesh = {}
			_lit_place()
		var t0 := Time.get_ticks_usec()
		for s: Dictionary in lit_spots:
			var dist := (s["at"] as Vector2).distance_to(q)
			if s["node"] == null:
				if dist < d.see_from:
					if Time.get_ticks_usec() - t0 > 1500:   # понемногу за кадр, чтобы не дёргалось; остальные — следом
						_lit_t = 0.0
						break
					_lit_show(s)
			elif dist > d.see_from + 15.0:
				_lit_hide(s)
		if d.by_itself and not driving and not riding and _lit_count() < d.bag and not _lit_near(d.reach).is_empty():
			_lit_take()
	for s: Dictionary in lit_spots:   # пакеты шевелит ветер
		if s["node"] == null or (s["at"] as Vector2).distance_to(q) > 25.0:
			continue
		for p: Dictionary in s["parts"]:
			if bool(p["sway"]):
				var w := sin(_t * 2.3 + float(p["ph"])) * 0.5 + sin(_t * 5.1 + float(p["ph"]) * 2.0) * 0.25
				(p["node"] as Node3D).basis = (p["b"] as Basis) * Basis(Vector3.BACK, 0.16 * w)

# config/litter.tres и файлы видов поменяли — раскладываем заново
func _lit_hot(delta: float) -> void:
	if not OS.has_feature("editor"):
		return
	_lit_hot_t += delta
	if _lit_hot_t < 1.0:
		return
	_lit_hot_t = 0.0
	var fs: Array = [LIT_FILE]
	if DirAccess.dir_exists_absolute(LIT_DIR):
		for f in FileWatch.files(LIT_DIR):
			if f.ends_with(".tres"):
				fs.append(LIT_DIR + f)
	var md := ""
	for f: String in fs:
		md += FileWatch.md5(f)
	if _lit_md != "" and md != _lit_md:
		for f: String in fs:
			Game.reread(f)
		_lit_d = load(LIT_FILE) as LitterDef
		_lit_mesh = {}
		_lit_place()
		_log("Мусор: новые настройки", Color(0.7, 0.9, 1.0))
	_lit_md = md
