extends "res://scripts/dungeon/12z8_fishing.gd"
# САД И ЯГОДЫ. Настройки — config/garden.tres (GardenDef), растения — config/crops (CropDef).
# Ягоды едят сырыми: что они дают, написано у материала («Съесть сырым»). Для еды материал притворяется рецептом «raw:<id>» (_recipe).
# Грядки помнит мир: sv["garden"] = [{x, z, yaw, crop — имя файла или "", left — сколько минут ещё расти}].
# Дикие кусты встают самыми последними на готовый мир: всё остальное от них не сдвигается.
# ДЛЯ ДРУГИХ ФАЙЛОВ: _mat_eats(вещь) — съедобна ли сырой, _gar_fed(id друга) — сыт ли.

const GAR_FILE := "res://config/garden.tres"
const GAR_DIR := "res://config/crops/"
const GAR_ITEM := "gryadka"
const GAR_SIZE := Vector2(2.0, 1.2)      # ширина и глубина грядки, м
const GAR_HIGH := 0.26

var _gar_d: GardenDef = null
var _gar_crops_a: Array = []
var _gar_all: Array[Dictionary] = []     # стоят в мире: {h — запись в мире, root, it, stage}
var _gar_bare: Array[Dictionary] = []    # собранные дикие кусты: {md, p, turn, variant, node, left}
var _gar_raw := {}                       # id материала → RecipeDef
var _gar_ghost: MeshInstance3D = null
var _gar_plan := {}
var _gar_t := 0.0
var _gar_eat_t := 0.0
var _gar_hot_t := 0.0
var _gar_md := ""
var _gar_was_on := false
var cr_fed := {}                         # id друга → сколько секунд ещё сыт

func _gar() -> GardenDef:
	if _gar_d == null:
		_gar_d = load(GAR_FILE) as GardenDef if ResourceLoader.exists(GAR_FILE) else GardenDef.new()
	return _gar_d

func _gar_on() -> bool:
	return world_on and _gar().enabled and try_biome == null and not Game.nature_only()

func _gar_crops() -> Array:
	if _gar_crops_a.is_empty():
		_gar_crops_a = _dir_res(GAR_DIR).filter(func(r: Resource) -> bool: return r is CropDef)
	return _gar_crops_a.filter(func(c: CropDef) -> bool: return c.enabled and _materials().has(c.seed) and _materials().has(c.crop))

func _gar_id(c: CropDef) -> String:
	return c.resource_path.get_file().get_basename()

func _gar_crop(id: String) -> CropDef:
	for c: CropDef in _gar_crops():
		if _gar_id(c) == id:
			return c
	return null

func _gar_by(field: String, id: String) -> CropDef:
	for c: CropDef in _gar_crops():
		if String(c.get(field)) == id:
			return c
	return null

func _gar_saved() -> Array:
	if not sv.get("garden") is Array:
		sv["garden"] = []
	return sv["garden"]

# что у героя в руке
func _gar_hand() -> String:
	var it: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	return String(it["id"]) if String(it.get("slot", "")) == "mat" else ""

# ───── ЕСТЬ СЫРЫМ ─────

func _mat_eats(it: Dictionary) -> bool:
	return String(it.get("slot", "")) == "mat" and _gar_dish(String(it.get("id", ""))) != null

func _gar_dish(id: String) -> RecipeDef:
	var md: MaterialDef = _materials().get(id)
	if md == null or md.eat_heal <= 0.0 and md.eat_rest <= 0.0 and not md.eat_cool and not md.eat_warm:
		return null
	if not _gar_raw.has(id):
		var r := RecipeDef.new()
		r.set_meta("raw", id)
		r.title = md.title
		r.heal = md.eat_heal
		r.rest = md.eat_rest
		r.cool = md.eat_cool
		r.warm = md.eat_warm
		r.minutes = md.eat_minutes
		_gar_raw[id] = r
	return _gar_raw[id]

func _recipe(id: String) -> RecipeDef:
	return _gar_dish(id.trim_prefix("raw:")) if id.begins_with("raw:") else super(id)

func _recipe_id(r: RecipeDef) -> String:
	return "raw:" + String(r.get_meta("raw")) if r.has_meta("raw") else super(r)

func _drink(it: Dictionary) -> void:
	if not _mat_eats(it):
		super(it)
		return
	if _t < _gar_eat_t or player_hp <= 0.0:
		return
	var r := _gar_dish(String(it["id"]))
	var lasts := _food_lasts(r)
	if not lasts and (r.heal <= 0.0 or player_hp >= max_hp) and (r.rest <= 0.0 or need_rest >= 99.0):
		_say("HP и так полное" if r.heal > 0.0 else "Ты и так не устал", 1.0)
		return
	_gar_eat_t = _t + _gar().eat_pause
	it["count"] = int(it["count"]) - 1
	if int(it["count"]) <= 0:
		for i in inv.size():
			if is_same(inv[i], it):
				inv[i] = {}
	if lasts or r.rest > 0.0:
		_eat(r)
		return
	# просто ягода: без надписи посреди экрана
	var was := player_hp
	player_hp = minf(max_hp, player_hp + max_hp * r.heal * _craft().power)
	_popup(player.global_position + _look_flat() + Vector3(0, 0.5, 0), "+%d HP" % maxi(1, roundi(player_hp - was)), Color(0.7, 1.0, 0.7))
	Audio.play("potion", player.global_position, -4.0, 1.25)
	_recalc()

# H без зелий: ягода, которая лечит лучше всех. false — таких нет
func _berry_heal() -> bool:
	var best := {}
	for it: Dictionary in inv:
		if _mat_eats(it) and _gar_dish(String(it["id"])).heal > 0.0 and not _food_lasts(_gar_dish(String(it["id"]))):
			if best.is_empty() or _gar_dish(String(it["id"])).heal > _gar_dish(String(best["id"])).heal:
				best = it
	if best.is_empty():
		return false
	_drink(best)
	return true

func _attack() -> void:
	var id := _gar_hand()
	if id == "" or driving or riding or rope_on or attack_cd > 0.0 or blocking or guard_break > 0.0 or _dom_mode != "":
		super()
		return
	if id == GAR_ITEM and _gar_on():
		attack_cd = 0.35
		_gar_put()
	elif _mat_eats(inv[hot_sel]):
		attack_cd = 0.35
		swing_t = 0.35
		_drink(inv[hot_sel])
	else:
		super()

func _item_desc(it: Dictionary) -> String:
	var out := super(it)
	if String(it.get("slot", "")) != "mat":
		return out
	if _mat_eats(it):
		out += "\n%s. Правая кнопка — съесть; или возьми в руку и нажми левую." % _food_text(_gar_dish(String(it["id"])))
	if _gar_on() and _gar_by("seed", String(it["id"])) != null:
		out += "\nСажают на грядку: подойди к ней и нажми E."
	if _gar_on() and _gar().feed_on and _crd().enabled and _gar_treat(String(it["id"])):
		out += "\n%s Возьми в руку, подойди к другу и нажми E." % ("Любят все друзья." if (_materials()[it["id"]] as MaterialDef).friends_love else "Едят друзья.")
	return out

# ───── ДИКИЕ КУСТЫ ─────

func _gar_wild_ids() -> Array:
	return _gar_crops().filter(func(c: CropDef) -> bool: return c.wild).map(func(c: CropDef) -> String: return c.crop) if _gar().berries else []

func _surf_car_spawn() -> void:   # после всех
	super()
	_gar_bare.clear()   # узлы ушли вместе с прошлым миром
	if Game.nature_only() or try_biome != null or not _wdef().on_gather or not _gar().berries:
		return
	_surf_wait_all()
	_gar_near_start()
	if not _wild_food():     # с этой галочкой они уже расставлены вместе с остальными травами
		_gather_put(false, _gar_wild_ids().map(func(id: String) -> MaterialDef: return _materials()[id]))

# несколько кустов рядом с началом пути: первая еда
func _gar_near_start() -> void:
	var md: MaterialDef = _materials().get("bilberry")
	if md == null or not _gar_wild_ids().has("bilberry"):
		return
	var d := _gar()
	var from := _cc(wild_cell if wild_cell.x >= 0 else village_cell)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("gar_start") + int(surf_loc.get("seed", 1))
	var n := 0
	for t in 400:
		if n >= d.near_start:
			break
		var a := rng.randf() * TAU
		var p := from + Vector3(cos(a), 0, sin(a)) * rng.randf_range(d.start_far.x, maxf(d.start_far.x, d.start_far.y))
		var c := _cell_of(p)
		if not _inb(c.x, c.y) or not _gather_free(c) or not _reach(c) or _fh(c) < _wdef().water_level + 0.3 or _on_road(p, 0.6) or _edge_near(p, 0.3) or surf_props.get(c) == "mat":
			continue
		p.y = _surf_h(p)
		_plant_spawn(md, p, rng.randf() * TAU, n % 4)
		surf_props[c] = "mat"
		n += 1

func _plant_spawn(md: MaterialDef, p: Vector3, turn: float, variant: int) -> void:
	super(md, p, turn, variant)
	interacts[-1]["look"] = [turn, variant]

# собрали дикий куст: он остаётся без ягод, пока не созреют новые
func _plant_take(it: Dictionary) -> void:
	var id := String(it["mat"])
	var md: MaterialDef = _materials().get(id)
	super(it)
	if not bool(it.get("used", false)) or md == null or not _gar_wild_ids().has(id) or not it.has("look"):
		return
	var c := _gar_by("crop", id)
	if _gar().enabled and randf() < c.wild_seed and _add_to_inv(_mat_item(c.seed)):
		_popup((it["pos"] as Vector3) + Vector3(0, 1.0, 0), "+ %s" % _mat_title(c.seed), Color(1.0, 0.92, 0.6))
		_recalc()
	var p: Vector3 = (it["pos"] as Vector3) - Vector3(0, 0.5, 0)
	var nd := MeshInstance3D.new()
	nd.mesh = _gar_mesh(md, int(it["look"][1]), false)
	nd.position = p
	nd.rotation.y = float(it["look"][0])
	nd.visibility_range_end = 90.0
	world_root.add_child(nd)
	_gar_bare.append({"md": md, "p": p, "turn": it["look"][0], "variant": it["look"][1], "node": nd, "left": _gar().regrow if _gar().regrow > 0.0 else INF})

# зелёный — тот же куст, только ягоды ещё цвета листвы
func _gar_mesh(md: MaterialDef, variant: int, ripe: bool) -> Mesh:
	var key := "%s#%d" % [md.id, variant]
	var memo := key if ripe else key + "|green"
	if not _plant_meshes.has(memo):
		var m := md
		if not ripe:
			m = md.duplicate() as MaterialDef
			m.plant_color = md.plant_color2.lightened(0.12)
		_plant_meshes[memo] = _plant_mesh(m, key)
	return _plant_meshes[memo]

func _plant_mesh(md: MaterialDef, key: String) -> ArrayMesh:
	if md.plant != 7 or AnimeBuild.on():
		return super(md, key)
	var r2 := RandomNumberGenerator.new()     # тыква только из кубиков
	r2.seed = hash("plant" + key)
	return PlantGen.build(md, r2, _lk_vs if _lk_vs > 0.0 else 0.25).mesh(PlantGen.colors(md), _own_mat(), 0.1)

# куст снова с ягодами. Воскрешение (12p_wake.gd) ищет его по своей записи — отдаём ей новый
func _gar_ripen(b: Dictionary) -> void:
	if is_instance_valid(b["node"]):
		(b["node"] as Node).queue_free()
	_plant_spawn(b["md"], b["p"], b["turn"], b["variant"])
	for w: Array in _wk_plants:
		if w[1] == b["md"] and (w[2] as Vector3).is_equal_approx(b["p"]):
			w[0] = interacts[-1]

func _wk_things_back() -> void:
	for b: Dictionary in _gar_bare:      # воскрешение вернёт их само
		if is_instance_valid(b["node"]):
			(b["node"] as Node).queue_free()
	_gar_bare.clear()
	super()

# ───── ГРЯДКА В МИРЕ ─────

func _surf_stations_build() -> void:
	super()
	_gar_all.clear()
	_gar_ghost = null
	_gar_was_on = _gar_on()
	if _gar_was_on:
		for h: Dictionary in _gar_saved():
			_gar_raise(h)

func _gar_at(h: Dictionary) -> Vector3:
	return Vector3(float(h["x"]), _surf_raw(float(h["x"]), float(h["z"])), float(h["z"]))

# углы и середины на земле: [ниже всего, выше всего]
func _gar_lay(p: Vector3, yaw: float) -> Vector2:
	var out := Vector2(INF, -INF)
	for x: float in [-0.5, 0.0, 0.5]:
		for z: float in [-0.5, 0.5]:
			var q := p + Basis(Vector3.UP, yaw) * Vector3(x * GAR_SIZE.x, 0, z * GAR_SIZE.y)
			var y := _surf_raw(q.x, q.z)
			out = Vector2(minf(out.x, y), maxf(out.y, y))
	return out

func _gar_raise(h: Dictionary) -> Dictionary:
	var p := _gar_at(h)
	var lay := _gar_lay(p, float(h["yaw"]))
	p.y = lay.y
	var root := Node3D.new()
	root.name = "Bed"
	world_root.add_child(root)
	root.position = p
	root.rotation.y = float(h["yaw"])
	var box := MeshInstance3D.new()
	box.mesh = _gar_box(lay.y - lay.x)
	root.add_child(box)
	var it := {"kind": "gbed", "pos": p + Vector3(0, 0.5, 0), "node": root}
	var b := {"h": h, "root": root, "it": it, "stage": -1, "plants": [], "box": box, "deep": lay.y - lay.x}
	it["bed"] = b
	interacts.append(it)
	surf_props[_cell_of(p)] = "bed"
	_gar_all.append(b)
	_gar_show(b)
	return b

# ящик: доски по краю, внутри рыхлая земля. deep — на сколько доски уходят вниз на склоне
func _gar_box(deep: float, damp := false) -> ArrayMesh:
	if AnimeBuild.on():
		return AnimePlant.bed(GAR_SIZE, GAR_HIGH, deep, _gar().wood, _gar().soil.darkened(0.45) if damp else _gar().soil)
	var s := 0.08
	var hx := GAR_SIZE.x * 0.5
	var hz := GAR_SIZE.y * 0.5
	var vg := VoxGrid.new()
	vg.setup(hx + s, GAR_HIGH + s * 2.0, deep + 0.15, s)
	for ix in vg.w:
		for iz in vg.w:
			var q := vg.pos(ix, 0, iz)
			if absf(q.x) > hx or absf(q.z) > hz:
				continue
			var rim := absf(q.x) > hx - s * 1.5 or absf(q.z) > hz - s * 1.5
			var post := absf(q.x) > hx - s * 2.5 and absf(q.z) > hz - s * 2.5
			var high := GAR_HIGH + (s if post else (0.0 if rim else -s + (s if absi(hash(Vector2i(ix, iz))) % 5 == 0 else 0.0)))
			for iy in vg.h:
				if vg.pos(ix, iy, iz).y < high:
					vg.vset(ix, iy, iz, 3 if post else ((1 if (iy / 2) % 2 == 0 else 4) if rim else (2 if absi(hash(Vector3i(ix, iy, iz))) % 4 else 5)))
	var d := _gar()
	var soil := d.soil.darkened(0.45) if damp else d.soil
	return vg.mesh([Color.BLACK, d.wood, soil, d.wood.darkened(0.22), d.wood.lightened(0.09), soil.lightened(0.1)], _own_mat(), 0.1, false)

func _gar_left(h: Dictionary) -> float:
	return float(h.get("left", 0.0))

func _gar_ripe(b: Dictionary) -> bool:
	return String(b["h"]["crop"]) != "" and _gar_left(b["h"]) <= 0.0

func _gar_stage(b: Dictionary) -> int:
	var c := _gar_crop(String(b["h"]["crop"]))
	if c == null:
		return 0
	if _gar_ripe(b):
		return 4
	return 1 + clampi(int((1.0 - _gar_left(b["h"]) / maxf(0.01, c.minutes * _gar().grow_time)) * 3.0), 0, 2)

# насколько вырос, доля взрослого
func _gar_grown(b: Dictionary) -> float:
	var c := _gar_crop(String(b["h"]["crop"]))
	return lerpf(0.2, 0.95, 1.0 - clampf(_gar_left(b["h"]) / maxf(0.01, c.minutes * _gar().grow_time), 0.0, 1.0)) if c != null else 0.2

func _gar_show(b: Dictionary) -> void:
	var st := _gar_stage(b)
	if not is_instance_valid(b["root"]):
		return
	var damp := float(b["h"].get("wet", 0.0)) > 0.0
	if damp != bool(b.get("damp", false)):     # политая земля темнее
		b["damp"] = damp
		(b["box"] as MeshInstance3D).mesh = _gar_box(b["deep"], damp)
	if st == int(b["stage"]) or st > 0 and st < 4 and int(b["stage"]) > 0 and int(b["stage"]) < 4:
		if st > 0 and st < 4:      # растёт на глазах, понемногу
			for n: Node3D in b["plants"]:
				n.scale = Vector3.ONE * float(n.get_meta("k")) * _gar_grown(b)
		b["stage"] = st
		return
	var up := int(b["stage"]) > 0 and st > int(b["stage"])
	b["stage"] = st
	for n: Node3D in b["plants"]:
		n.queue_free()
	b["plants"] = []
	if st == 0:
		return
	var c := _gar_crop(String(b["h"]["crop"]))
	var md: MaterialDef = _materials()[c.crop]
	for i in c.plants:
		var mi := MeshInstance3D.new()
		mi.mesh = _gar_mesh(md, i % 4, st == 4)
		var step := (GAR_SIZE.x - 0.3) / float(c.plants)
		mi.position = Vector3((float(i) - float(c.plants - 1) * 0.5) * step, GAR_HIGH - 0.06, 0.1 if i % 2 == 0 else -0.1)
		mi.rotation.y = float(i) * 2.1
		# соседям не тесно: куст не шире своего места
		var fit := minf(1.0, step * 1.25 / maxf(0.1, md.plant_size))
		var k: float = fit * (1.0 if st == 4 else _gar_grown(b))
		mi.set_meta("k", fit)
		mi.scale = Vector3.ONE * k
		mi.visibility_range_end = 120.0
		(b["root"] as Node3D).add_child(mi)
		(b["plants"] as Array).append(mi)
		if up:
			mi.scale = Vector3.ONE * k * 0.7
			mi.create_tween().tween_property(mi, "scale", Vector3.ONE * k, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _gar_drop(b: Dictionary) -> void:
	_surf_wait_all()      # потоки читают surf_props
	surf_props.erase(_cell_of(_gar_at(b["h"])))
	interacts.erase(b["it"])
	if is_instance_valid(b["root"]):
		(b["root"] as Node).queue_free()
	_gar_all.erase(b)

# трава под ящиком
func _lit_grass() -> void:
	if _lit_grass0 == null or _gar_all.is_empty():
		super()
		return
	var was := _lit_grass0
	_lit_grass0 = was.duplicate() as Image
	for b: Dictionary in _gar_all:
		var p := _gar_at(b["h"])
		var sd := Basis(Vector3.UP, float(b["h"]["yaw"])) * Vector3(GAR_SIZE.x * 0.27, 0, 0)
		for q: Vector3 in [p - sd, p, p + sd]:
			_lit_press(_lit_grass0, Vector2(q.x, q.z), GAR_SIZE.y * 0.62)
	super()
	_lit_grass0 = was

# ───── ПОСТАВИТЬ ─────

func _gar_spot() -> Dictionary:
	var fw := _look_flat()
	var p := player.global_position + fw * 2.0
	var yaw := atan2(fw.x, fw.z)
	p.y = _surf_raw(p.x, p.z)
	return {"p": p, "yaw": yaw, "why": _gar_bad(p, yaw)}

func _gar_bad(p: Vector3, yaw: float) -> String:
	if not surface:
		return "Под землёй ничего не вырастет"
	if riding or driving or climbing or wall_on or swimming or player.global_position.y - 0.9 - _surf_raw(player.global_position.x, player.global_position.z) > 0.8:
		return "Встань на землю"
	if _gar_saved().size() >= _gar().beds:
		return "Грядок уже достаточно"
	var lay := _gar_lay(p, yaw)
	if lay.y - lay.x > _gar().slope or absf(p.y - (player.global_position.y - 0.9)) > 1.2:
		return "Здесь слишком круто"
	for x: float in [-0.5, 0.0, 0.5]:
		for z: float in [-0.5, 0.5]:
			var q := p + Basis(Vector3.UP, yaw) * Vector3(x * GAR_SIZE.x, 0, z * GAR_SIZE.y)
			var c := _cell_of(q)
			if not _inb(c.x, c.y) or not _walk(c) or _in_water(c) or pool_map[_idx(c.x, c.y)] == 1:
				return "Здесь грядку не поставить"
			if _on_road(q, 0.1):
				return "Мешает дорога"
			if _on_build(q):
				return "Под крышей ничего не вырастет"
			var what := String(surf_props.get(c, ""))
			if what != "" and not what in ["mat", "bed", "under_tree", "near_rock", "path"]:
				return "Мешает %s" % HM_WHAT.get(what, "то, что здесь стоит")
	for b: Dictionary in _gar_all:
		if _gar_at(b["h"]).distance_to(p) < GAR_SIZE.y + 0.15 or _cell_of(_gar_at(b["h"])) == _cell_of(p):
			return "Тут уже есть грядка"
	for it: Dictionary in interacts:
		var v := (it["pos"] as Vector3) - p
		if String(it["kind"]) != "gbed" and not it.has("pickup") and not bool(it.get("used", false)) and Vector2(v.x, v.z).length() < 1.3 and absf(v.y) < 3.0:
			return "Сначала собери растение" if String(it["kind"]) == "plant" else "Место занято"
	return ""

func _gar_put() -> void:
	var s := _gar_spot()
	if s["why"] != "":
		_say(s["why"], 1.5)
		return
	var p: Vector3 = s["p"]
	_mat_take(GAR_ITEM, 1)
	var h := {"x": p.x, "z": p.z, "yaw": s["yaw"], "crop": "", "left": 0.0}
	_gar_saved().append(h)
	_surf_wait_all()
	_gar_raise(h)
	_lit_grass()
	_burst(p + Vector3(0, 0.3, 0), _gar().soil.lightened(0.2), 14, 2.5)
	Audio.play("crate", p, -4.0, 1.1)
	_recalc()
	_hero_save()

# прозрачная грядка перед героем, пока она в руке: видно, куда встанет
func _gar_ghost_tick() -> void:
	var on := _gar_on() and surface and scr == "play" and _gar_hand() == GAR_ITEM and not driving and not riding and _dom_mode == ""
	if not on:
		if is_instance_valid(_gar_ghost):
			_gar_ghost.hide()
		return
	if not is_instance_valid(_gar_ghost):
		_gar_ghost = MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(GAR_SIZE.x, GAR_HIGH, GAR_SIZE.y)
		var mt := StandardMaterial3D.new()
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.material = mt
		_gar_ghost.mesh = m
		_gar_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(_gar_ghost)
	var s := _gar_spot()
	_gar_ghost.show()
	_gar_ghost.position = Vector3((s["p"] as Vector3).x, _gar_lay(s["p"], s["yaw"]).y + GAR_HIGH * 0.5, (s["p"] as Vector3).z)
	_gar_ghost.rotation.y = s["yaw"]
	((_gar_ghost.mesh as BoxMesh).material as StandardMaterial3D).albedo_color = Color(0.6, 1.0, 0.6, 0.4) if s["why"] == "" else Color(1.0, 0.45, 0.4, 0.35)

# ───── ПОСАДИТЬ, СОБРАТЬ, УГОСТИТЬ ─────

# что посадить: семена в руке, а если их там нет — первые в рюкзаке
func _gar_seed() -> CropDef:
	var c := _gar_by("seed", _gar_hand())
	if c != null:
		return c
	for it: Dictionary in inv:
		if String(it.get("slot", "")) == "mat":
			c = _gar_by("seed", String(it["id"]))
			if c != null:
				return c
	return null

func _gar_treat(id: String) -> bool:
	if id == "" or not _materials().has(id):
		return false
	return (_materials()[id] as MaterialDef).friends_love or _gar_by("crop", id) != null

func _gar_fed(id: String) -> bool:
	return float(cr_fed.get(id, 0.0)) > 0.0

func _cr_loves(k: CreatureDef, food: String) -> bool:
	return super(k, food) or _materials().has(food) and (_materials()[food] as MaterialDef).friends_love

func _cr_food(k: CreatureDef) -> String:
	var food := super(k)
	if k != null and food != "" and _cr_loves(k, food):
		return food
	for md: MaterialDef in _materials().values():
		if md.friends_love and _mat_count(md.id) > 0:
			return md.id
	return food

func _cr_k(id: String) -> float:
	return super(id) * (1.0 + (_gar().feed_power if _gar_fed(id) else 0.0))

# кого можно угостить: кто идёт рядом (и кто живёт во дворе, 12z9e_yard.gd)
func _gar_eaters() -> Array:
	return _fr

func _find_interact() -> Dictionary:
	var best := super()
	var id := _gar_hand()
	if not _gar().feed_on or not _crd().enabled or driving or riding or swimming or not _gar_treat(id) or not String(best.get("kind", "")) in ["", "friend", "rope_plan", "plant", "litter"]:
		return best
	var near := 2.7
	for f: Dictionary in _gar_eaters():
		if f.has("sit") or not is_instance_valid(f["node"]) or _gar_fed(f["id"]):
			continue
		var far := (f["node"] as Node3D).global_position.distance_to(player.global_position - Vector3(0, 0.9, 0))
		if far < near:
			near = far
			best = {"kind": "feed", "f": f, "mat": id, "pos": (f["node"] as Node3D).global_position}
	return best

func _interact_text(it: Dictionary) -> String:
	match String(it["kind"]):
		"feed":
			return "[E] Угостить: %s (%s%s)" % [_cr_name(it["f"]["id"]), _mat_title(it["mat"]).to_lower(), ", любимое" if _cr_loves(it["f"]["def"], it["mat"]) else ""]
		"gbed":
			var b: Dictionary = it["bed"]
			var c := _gar_crop(String(b["h"]["crop"]))
			if c != null:
				return "[E] Собрать: %s" % _mat_title(c.crop) if _gar_ripe(b) else "%s ещё растёт" % _mat_title(c.crop)
			c = _gar_seed() if _gar_hand() != GAR_ITEM else null
			return "[E] Посадить: %s" % _mat_title(c.crop).to_lower() if c != null else "[E] Забрать грядку"
	return super(it)

func _interact() -> void:
	match String(cur_interact.get("kind", "")):
		"feed": _gar_feed(cur_interact["f"], cur_interact["mat"])
		"gbed": _gar_use(cur_interact["bed"])
		_: super()

func _gar_use(b: Dictionary) -> void:
	var h: Dictionary = b["h"]
	var p: Vector3 = b["it"]["pos"]
	var c := _gar_crop(String(h["crop"]))
	if c != null:
		if not _gar_ripe(b):
			return
		var n := randi_range(mini(c.gives.x, c.gives.y), maxi(c.gives.x, c.gives.y))
		if not _add_to_inv(_mat_item(c.crop, n)):
			_say("Рюкзак полон", 1.5)
			return
		h["crop"] = ""
		h["left"] = 0.0
		_popup(p + Vector3(0, 0.6, 0), "+ %s ×%d" % [_mat_title(c.crop), n], Color(0.8, 1.0, 0.8))
		if CFG.log_pickups:
			_log("Собрано: %s ×%d" % [_mat_title(c.crop), n], Color(0.8, 1.0, 0.8))
		if randf() < c.seed_back and not _add_to_inv(_mat_item(c.seed)):
			_drop_item(p, _mat_item(c.seed))
		_burst(p, (_materials()[c.crop] as MaterialDef).plant_color, 14, 2.4)
		Audio.play("gather", p)
	else:
		c = _gar_seed() if _gar_hand() != GAR_ITEM else null
		if c != null:
			_mat_take(c.seed, 1)
			h["crop"] = _gar_id(c)
			h["left"] = c.minutes * _gar().grow_time
			_burst(p, _gar().soil.lightened(0.2), 10, 1.8)
			Audio.play("gather", p, -3.0, 0.8)
		else:
			if not _add_to_inv(_mat_item(GAR_ITEM)):
				_say("Рюкзак полон", 1.5)
				return
			for i in _gar_saved().size():
				if is_same(_gar_saved()[i], h):
					_gar_saved().remove_at(i)
					break
			_gar_drop(b)
			_lit_grass()
			Audio.play("crate", p, -6.0, 1.3)
	cur_interact = {}
	_gar_show(b)
	_recalc()
	_hero_save()

func _gar_feed(f: Dictionary, id: String) -> void:
	cur_interact = {}
	if not is_instance_valid(f["node"]) or _mat_count(id) <= 0 or _gar_fed(f["id"]):
		return
	var d := _gar()
	var k := 1.0 if _cr_loves(f["def"], id) else d.feed_other
	_mat_take(id, 1)
	if _fh_on():
		var r := _fh_rec(f["id"])
		r["k"] = minf(1.0, float(r["k"]) + d.feed_heal * k)
		if k >= 1.0 or float(r["k"]) >= _crd().hp_back:
			r["out"] = false
	cr_fed[f["id"]] = d.feed_minutes * 60.0 * k
	_gr_add(f["id"], d.feed_xp * k)
	_cr_hearts(f["id"], 3 if k >= 1.0 else 1)
	var lk: CreatureLook = f["node"]
	var to := player.global_position - lk.position
	lk.rotation.y = atan2(-to.x, -to.z)
	lk.eat = 1.0
	lk.cheer = 1.6 if k >= 1.0 else 0.6
	_burst(lk.position + Vector3(0, lk.top * 0.6, 0), (_materials()[id] as MaterialDef).plant_color, 10, 1.8)
	_cr_cry(f["def"], lk.position, -3.0, 1.2)
	_popup(lk.position + Vector3(0, lk.top + 0.3, 0), "♥" if k >= 1.0 else "ням", Color(1.0, 0.6, 0.7))
	_recalc()
	_hero_save()

func _prog_save(h: Dictionary) -> void:
	super(h)
	(h["friends"] as Dictionary)["fed"] = cr_fed.duplicate()

func _prog_load(h: Dictionary) -> void:
	super(h)
	var s: Variant = (h["friends"] as Dictionary).get("fed") if h.get("friends") is Dictionary else null
	cr_fed = (s as Dictionary).duplicate() if s is Dictionary else {}

# ───── ВРЕМЯ ИДЁТ ─────

func _gar_pass(minutes: float) -> void:
	for h: Dictionary in _gar_saved():
		if String(h["crop"]) != "" and float(h["left"]) > 0.0:
			var wet := minf(float(h.get("wet", 0.0)), minutes)
			h["left"] = maxf(0.0, float(h["left"]) - minutes - wet * _gar().water_fast)
		if float(h.get("wet", 0.0)) > 0.0:
			h["wet"] = maxf(0.0, float(h["wet"]) - minutes)
	for b: Dictionary in _gar_bare:
		b["left"] = float(b["left"]) - minutes
	if not surface:       # в пещере надмир снят со сцены: догонит, когда выйдешь
		return
	for i in range(_gar_bare.size() - 1, -1, -1):
		if float(_gar_bare[i]["left"]) <= 0.0:
			_gar_ripen(_gar_bare[i])
			_gar_bare.remove_at(i)
	for b: Dictionary in _gar_all:
		_gar_show(b)

func _sleep_pass() -> void:
	var was := day_time
	super()
	_gar_pass(_day_secs(was, fposmod(day_time - was, 1.0)) / 60.0 if _napped else _gar().sleep_minutes)

func _car_frame(delta: float) -> void:
	super(delta)
	if Game.menu_bg or player == null or not world_on or not is_instance_valid(world_root):
		return
	_gar_hot(delta)
	_gar_ghost_tick()
	if scr != "play":
		return
	for id: String in cr_fed.keys():
		cr_fed[id] = float(cr_fed[id]) - delta
		if float(cr_fed[id]) <= 0.0:
			cr_fed.erase(id)
	_gar_t += delta
	if _gar_t >= 1.0:
		_gar_pass(_gar_t / 60.0)
		_gar_t = 0.0

# правили настройки или галочку при открытой игре
func _gar_hot(delta: float) -> void:
	if OS.has_feature("editor"):
		_gar_hot_t += delta
		if _gar_hot_t >= 0.9:
			_gar_hot_t = 0.0
			var md := FileWatch.md5(GAR_FILE)
			for f: String in Array(FileWatch.files(GAR_DIR)):
				md += FileWatch.md5(GAR_DIR + f)
			if _gar_md != "" and md != _gar_md:
				Game.reread(GAR_FILE)
				for f: String in Array(FileWatch.files(GAR_DIR)):
					Game.reread(GAR_DIR + f)
				_gar_d = null
				_gar_crops_a = []
				_gar_was_on = not _gar_on()
			_gar_md = md
	if surface and _gar_was_on != _gar_on() and (scr == "play" or scr == "lab"):
		_gar_was_on = _gar_on()
		for b: Dictionary in _gar_all.duplicate():
			_gar_drop(b)
		if _gar_was_on:
			for h: Dictionary in _gar_saved():
				_gar_raise(h)
		_lit_grass()

func _recipe_on(r: RecipeDef) -> bool:
	return super(r)

# ───── КНОПКИ В P ─────

func _gar_trial() -> String:
	var ok := _add_to_inv(_mat_item("leika"))
	for m: Array in [["wood", 40], ["coal", 4]]:
		ok = _add_to_inv(_mat_item(m[0], m[1])) and ok
	for c: CropDef in _gar_crops():
		ok = _add_to_inv(_mat_item(c.seed, 3)) and ok
		ok = _add_to_inv(_mat_item(c.crop, 3)) and ok
	_recalc()
	_hero_save()
	return "В рюкзаке 40 поленьев, уголь, лейка, семена и плоды. Строят в «Крафте» на вкладке «Дом»" if ok else "В рюкзаке не хватило места на всё"

func _gar_all_ripe() -> String:
	_gar_pass(1.0e6)
	_hero_save()
	return "Всё созрело"
