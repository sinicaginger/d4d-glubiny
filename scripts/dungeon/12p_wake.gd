extends "res://scripts/dungeon/12p_prologue.gd"
# ВОЗРОЖДЕНИЕ БЕЗ ПЕРЕСТРОЙКИ МИРА. Раньше после смерти надмир строился заново целиком. Теперь он остаётся на месте:
# герой переносится туда, где очнулся бы и раньше, а вернуться должно то же, что возвращала перестройка, —
# убитые враги, собранные растения и материалы; оброненное на земле пропадает, как и прежде.
# Правила смерти (что теряется, где просыпаешься, транспорт) — в 12b_world.gd, 12i_shelters.gd, 12l_transport.gd, здесь их нет.

var _wk_build := false            # надмир строится: запоминать, кого и куда поставили
var _wk_mobs: Array = []          # [где, кто, уровень, floor_level, враг, "guard" ли, ключ места]: лагеря и руины; стаи живут сами (_packs)
var _wk_plants: Array = []        # [что в interacts, материал, точка, поворот, вариант]
var _wk_mats: Array = []          # [что в pickups, предмет, точка]
var _wk_ready := false            # в этом мире есть что возвращать

func _build_surface() -> void:
	_st_drop()
	_wk_ready = false
	_wk_mobs.clear()
	_wk_plants.clear()
	_wk_mats.clear()
	_wk_build = true
	await super()
	_wk_build = false
	if try_biome != null or Game.nature_only():
		return
	var packs := {}
	for rec: Dictionary in _packs_live:
		for e: Dictionary in rec["live"]:
			packs[(e["node"] as Node).get_instance_id()] = true
	var own: Array = []
	for w: Array in _wk_mobs:
		var e: Dictionary = w[4]
		if packs.has((e["node"] as Node).get_instance_id()) or e.has("cap") or e.has("fboss"):
			continue
		w[5] = bool(e.get("guard", false))
		var c := _cell_of(w[0])
		for m: Dictionary in surf_marks:   # руины с открытым сундуком пусты и после перестройки
			if String(m["kind"]) == "ruin" and maxi(absi((m["cell"] as Vector2i).x - c.x), absi((m["cell"] as Vector2i).y - c.y)) <= 3:
				w[6] = String(m["poi"])
				break
		own.append(w)
	_wk_mobs = own
	for post: Dictionary in sky_posts:
		for b: Dictionary in post["booms"]:
			b["at0"] = (b["arm"] as Node3D).transform
	_wk_ready = true

func _spawn_enemy(pos: Vector3, kind: String, lvl := 0) -> Dictionary:
	var e := super(pos, kind, lvl)
	if _wk_build and not e.is_empty():
		_wk_mobs.append([pos, kind, lvl, floor_level, e, false, ""])
	return e

func _plant_spawn(md: MaterialDef, p: Vector3, turn: float, variant: int) -> void:
	super(md, p, turn, variant)
	if _wk_build:
		_wk_plants.append([interacts[-1], md, p, turn, variant])

func _surf_gather() -> void:
	var n := pickups.size()
	super()
	for i in range(n, pickups.size()):
		_wk_mats.append([pickups[i], pickups[i]["item"], (pickups[i]["node"] as Node3D).position])

# ───── ВЕРНУТЬСЯ К ЖИЗНИ ─────

func _wake_up() -> void:
	if not surface or not _wk_ready or try_biome != null or not is_same(loc, surf_loc):
		super()   # гибель в пещере: надмир вернётся из памяти (ниже), а если его там нет — построится
		return
	_wk_out()
	_wk_start()
	_wk_reset()
	_wk_place()
	_set_scr("play")
	call("_title_where", 3.0)
	_quest_hud()
	_hero_save()

# где очнуться: у таверны (или на смотровой вершине), а если ночевала в приюте — там
func _wk_start() -> void:
	start_cell = village_cell + Vector2i(0, 3)
	if hill_r > 0.0 and _wdef().hill_start_view:
		start_cell = hill_look
	start_cell = _wake_cell(start_cell)

# герой отпускает всё, за что держался: руль, седло, верёвку, стену
func _wk_out() -> void:
	_cr_meet_end()
	if driving:
		_veh_pick(_veh_drv)
		_car_out_state()
		car.parked = true
		car.gas = 0.0
		car.turn = 0.0
		_car_at = _car_on_ground(_car_at.origin, _car_at.basis.get_euler().y)
		_car_good = _car_at
		car.place(_car_at)
		_car_it["pos"] = _car_mid()
		interacts.append(_car_it)
	elif riding and is_instance_valid(mount_node):
		mount_node.global_position = _bird_ground(mount_node.global_position)
		_mount_it["pos"] = mount_node.global_position + Vector3(0, 1.2, 0)
		interacts.append(_mount_it)
	riding = false
	head.position.y = 0.7
	rope_on = false
	_rope_cur = null
	_rope_plan = {}
	wall_on = false
	set("_mantle_t", 0.0)   # dungeon.gd
	set("_out_t", 0.0)
	climbing = false
	swimming = false
	sitting = false
	cur_interact = {}

# что вернула бы перестройка мира
func _wk_reset() -> void:
	_skills_clear()
	_lock_clear()
	focus_enemy = {}
	flow_from = Vector2i(-999, -999)
	Engine.time_scale = 1.0
	hitstop_until = 0
	_hitstop_rest = 0
	flurry_until = 0
	set("parry_until", 0)
	_slow_free = 0
	_wev_end(false, true)
	_wev_at = Vector3.INF
	_wev_left = _wev_def().first
	_wev_rest = 0.0
	for p: Dictionary in projectiles:
		if is_instance_valid(p.get("node")):
			(p["node"] as Node).queue_free()
	projectiles.clear()
	webs.clear()
	_wk_mobs_back()
	_wk_things_back()
	if not _guide.is_empty():
		_guide_home()   # проводник не ждёт на полпути: он уже в деревне, и ящик почтальона у почты (12o_intro.gd)
	_intro_after()
	_ways_after()   # груз, стража и тихая дорога (12i_shelters.gd)
	if cargo.is_empty():   # без груза стаи населённых полян не прячутся (так же, как после постройки)
		for q: Vector2i in _packs:
			for rec: Dictionary in _packs[q]:
				if rec.has("glade"):
					rec.erase("quiet")

func _wk_free(e: Dictionary) -> void:
	if is_instance_valid(e.get("node")):
		(e["node"] as Node).queue_free()
	e["hid"] = true

# враг цел и стоит там, где его поставили
func _wk_calm(e: Dictionary) -> bool:
	return is_instance_valid(e["node"]) and not (e["node"] as Node).is_queued_for_deletion() and float(e["hp"]) >= float(e["max_hp"]) \
		and not bool(e["aggro"]) and _wk_far(e) < 12.0

func _wk_far(e: Dictionary) -> float:
	var p := (e["node"] as Node3D).global_position
	return Vector2(p.x - (e["home"] as Vector3).x, p.z - (e["home"] as Vector3).z).length()

func _wk_home(e: Dictionary) -> void:
	e["hp"] = e["max_hp"]
	e["aggro"] = false
	e["token"] = false
	e["state"] = "idle"
	e["vel"] = Vector3.ZERO
	e["stun"] = 0.0
	e["wander"] = e["home"]
	for k: String in ["burn_t", "slow_t", "poison_t"]:
		e[k] = 0.0
	(e["node"] as Node3D).global_position = (e["home"] as Vector3) + Vector3(0, float(e["y"]), 0)
	e["gy"] = (e["home"] as Vector3).y

func _wk_mobs_back() -> void:
	# стаи: снова полные; оживут, когда герой подойдёт
	for q: Vector2i in _packs:
		for rec: Dictionary in _packs[q]:
			_wk_pack(rec)
	for rec: Dictionary in _packs_live:   # и бывшая стража: в _packs её уже нет
		_wk_pack(rec)
	_packs_live = []
	_packs_q = []
	_packs_t = 0.0
	for g: Dictionary in mob_glades:
		g["in"] = false
	var here := {}   # кто ещё в строю: побитый (и приручённый) из enemies уходит сразу, а узел его может ещё дотаивать
	for e: Dictionary in enemies:
		if is_instance_valid(e["node"]):
			here[(e["node"] as Node).get_instance_id()] = true
	# захваченные места и заслоны хайвея: кого побили или подняли по тревоге
	for p: Dictionary in captured_places:
		if not bool(p["done"]) and _wk_stirred(p, _wk_crew_n(p), here):
			_wk_crew_off(p)
			_cap_tower_state(p)
			_cap_crew_put(p)
	for b: Dictionary in sky_bands:
		if bool(b["out"]) and not bool(sky_parts[int(b["part"])]["free"]):
			_wk_crew_off(b)
			b["out"] = false   # выйдут снова, когда герой подъедет
	for post: Dictionary in sky_posts:
		if not bool(sky_parts[int(post["part"])]["free"]):
			for b: Dictionary in post["booms"]:
				if bool(b["gone"]):
					b["gone"] = false
					(b["arm"] as Node3D).transform = b["at0"]
	# лагеря и руины
	var keep := {}
	for w: Array in _wk_mobs:
		var e: Dictionary = w[4]
		if not _wk_calm(e) or not here.has((e["node"] as Node).get_instance_id()):
			_wk_free(e)
			if w[6] != "" and poi_done.has(w[6]):
				continue
			var fl := floor_level
			floor_level = w[3]
			e = _spawn_enemy(w[0], w[1], w[2])
			floor_level = fl
			if w[5]:
				e["guard"] = true
			w[4] = e
		keep[(e["node"] as Node).get_instance_id()] = true
	# остальные: босс земли и разбуженный валун остаются и уходят к себе, ночные твари и засады исчезают
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var ok := not e.has("hid") and is_instance_valid(e["node"]) and not (e["node"] as Node).is_queued_for_deletion()
		if ok and (e.has("fboss") or e.has("find")):
			_wk_home(e)
		elif not ok or not (e.has("cap") or keep.has((e["node"] as Node).get_instance_id())):
			_wk_free(e)
			enemies.remove_at(i)

func _wk_pack(rec: Dictionary) -> void:
	for e: Dictionary in rec["live"]:
		_wk_free(e)
	rec["live"] = []
	for k: String in ["on", "next", "dead_t"]:
		rec.erase(k)
	if rec.has("m0"):
		rec["m"] = (rec["m0"] as Array).duplicate(true)
	if rec.has("gboss") and not _gl().boss_back and poi_done.has(String((rec["glade"] as Dictionary)["key"])):
		rec["m"] = []   # побеждённый хозяин поляны не возвращается

func _wk_crew_n(p: Dictionary) -> int:
	var d: CapturedDef = p["def"]
	return (mini(d.watchers, CAP_PATHS.size()) if Game.enemy_defs.has(d.watcher_enemy) else 0) \
		+ (mini(_cap_guard_n(p), CAP_GUARDS.size()) if Game.enemy_defs.has(d.guard_enemy) else 0)

func _wk_stirred(p: Dictionary, least: int, here: Dictionary) -> bool:
	var all: Array = (p["watch"] as Array) + (p["guards"] as Array)
	return bool(p["alarm"]) or all.size() < least or all.any(func(e: Dictionary) -> bool:
		return not _cap_alive(e) or not here.has((e["node"] as Node).get_instance_id()) or bool(e["aggro"]) or float(e["hp"]) < float(e["max_hp"]))

func _wk_crew_off(p: Dictionary) -> void:
	for e: Dictionary in (p["watch"] as Array) + (p["guards"] as Array):
		_wk_free(e)
	p["watch"] = []
	p["guards"] = []
	p["alarm"] = false
	p["unseen"] = 0.0

func _wk_things_back() -> void:
	# оброненное и не подобранное пропадает; материалы, что лежали с начала, остаются
	var first := {}
	for w: Array in _wk_mats:
		if is_instance_valid(w[0]["node"]) and not (w[0]["node"] as Node).is_queued_for_deletion():
			first[(w[0]["node"] as Node).get_instance_id()] = true
	var gone := {}
	for i in range(pickups.size() - 1, -1, -1):
		var nd: Variant = pickups[i]["node"]
		if is_instance_valid(nd):
			if first.has((nd as Node).get_instance_id()):
				continue
			gone[(nd as Node).get_instance_id()] = true
			(nd as Node).queue_free()
		pickups.remove_at(i)
	if not gone.is_empty():
		interacts = interacts.filter(func(it: Dictionary) -> bool:
			return not it.has("pickup") or (is_instance_valid(it["node"]) and not gone.has((it["node"] as Node).get_instance_id())))
	for w: Array in _wk_mats:
		if is_instance_valid(w[0]["node"]) and not (w[0]["node"] as Node).is_queued_for_deletion():
			continue
		_drop_item(w[2], w[1])
		var pk: Dictionary = pickups[-1]
		(pk["node"] as Node3D).position = w[2]
		interacts[-1]["pos"] = (w[2] as Vector3) + Vector3(0, 0.5, 0)
		w[0] = pk
	for w: Array in _wk_plants:
		if bool(w[0]["used"]):
			_plant_spawn(w[1], w[2], w[3], w[4])
			w[0] = interacts[-1]

# герой — в start_cell, как после постройки мира
func _wk_place() -> void:
	_finish_floor()
	var sp := _cc(start_cell)
	player.global_position = Vector3(sp.x, _surf_raw(sp.x, sp.z) + 1.0, sp.z)
	fall_peak = player.global_position.y
	if hill_r > 0.0 and _wdef().hill_start_view:
		player.rotation.y = atan2(-hill_dir.x, -hill_dir.y)
	if cave_from.x >= 0:   # вышла из пещеры — спиной ко входу
		player.rotation.y = atan2(-float((start_cell - cave_from).x), -float((start_cell - cave_from).y))
	_orbit_reset()
	hunt_t = 1.0e9      # охотников и обвалов на поверхности нет
	cavein_t = 1.0e9
	iframes = maxf(iframes, 3.0)   # столько же, сколько после экрана загрузки
	_surf_near_now(start_cell)
	_packs_tick(0.0, true)
	_cave_fade_make()
	var c := Color.WHITE if cave_from.x >= 0 else Color.BLACK   # из пещеры — из белого света, после смерти — из темноты
	cave_fade.color = c   # светлеет сам (_cave_tunnel_tick)

# ───── НАДМИР ЖДЁТ, ПОКА ГЕРОЙ В ПЕЩЕРЕ ─────
# Спуск не удаляет надмир: его узлы снимаются со сцены целиком, а переменные, которые занимает под себя пещера, запоминаются.
# Какие именно — игра находит сама: сравнивает все переменные до и после постройки каждого этажа. Новой переменной
# записываться сюда не нужно. На обратном пути (вышла, прошла, погибла) всё ставится на место за доли секунды.
# Правка настроек или графики, пока герой внизу, — и надмир построится заново, как раньше.

# это живёт дальше, а не возвращается: герой, задания, общие запасы картинок и сеток, счётчики фоновых кусков
const ST_KEEP: Array[String] = ["_air_was", "_cv_def", "_cv_mat", "_cv_boxes", "_cv_env", "_cv_flame_mm", "_cv_flame_mat", "_story_all", "_icon_memo", "tcache", "_scene_cache", "_mob3d_cache", "_mob3d_todo", "_mob3d_job", "_mob3d_asked", "_vs_mesh_cache", "_liquid_shader", "_liquid_mats",
	"shop_offers", "banner_t", "banner_text", "banner_queue", "vel_y", "fall_peak", "loc", "run_floor", "last_floor", "floor_level", "cave_from", "surface", "_surf_on",
	"_surf_jobs", "_surf_gen", "_big_jobs", "world_root", "lock_e", "pal", "focus_enemy", "_leap", "orb_nodes", "floor_time", "iframes", "player_hp", "mana", "stamina",
	"_st_was", "_st_names", "_st_root", "_st_print", "_st_spr", "_st_veh", "_vs_list", "cur_interact", "_fr_root", "_cr_root", "_veh", "_veh_i", "flow_from", "_t", "gen_rng", "inv", "equip", "quests", "sv", "S"]

var _st_was := {}                     # переменная → значение, каким его оставил надмир
var _st_names := {}               # какие из них пещера заняла
var _st_root: Node3D              # снятые со сцены узлы надмира
var _st_spr: Array = []
var _st_veh: Array = []            # машины: их поля лежат по-своему (12f_car.gd, VEH_KEEP)
var _st_print := 0

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_st_drop()

func _st_drop() -> void:
	_st_was = {}
	_st_names = {}
	if is_instance_valid(_st_root):
		_st_root.free()
	_st_root = null

func _st_vars() -> Dictionary:
	var out := {}
	for p: Dictionary in get_property_list():
		var nm := String(p["name"])
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and not ST_KEEP.has(nm) and not VEH_KEEP.has(nm):
			var v: Variant = get(nm)
			out[nm] = [v, v.duplicate() if v is Array or v is Dictionary or typeof(v) >= TYPE_PACKED_BYTE_ARRAY else v]
	return out

# чем сейчас заданы вид и постройка мира: время правки файлов config и окно «Графика»
func _st_key() -> int:
	var h := [_stage_skey(), hash(Game.sv.get("gfx"))]
	var dirs: Array[String] = ["res://config"]
	while not dirs.is_empty():
		var at: String = dirs.pop_back()
		for f in DirAccess.get_files_at(at):
			h.append(FileAccess.get_modified_time(at + "/" + f))
		for o in DirAccess.get_directories_at(at):
			dirs.append(at + "/" + o)
	return hash(h)

# правка из пульта бывает и без записи в файл
func _lab_shown(on: bool) -> void:
	super(on)
	if on and _st_root != null:
		_st_print = 0

func _build_floor() -> void:
	if bool(loc.get("surface", false)) and not surface and _st_root != null:
		if _st_key() == _st_print:
			_st_back()
			return
		_st_drop()
	await super()

func _build_floor_now() -> void:
	if bool(loc.get("surface", false)):
		await super()
		return
	if surface and _wk_ready and world_on and try_biome == null:
		_st_take()
	var was := _st_vars() if _st_root != null else {}
	await super()
	for nm: String in was:   # что изменила постройка этажа — то и занято
		if not _st_names.has(nm) and _st_differs(was[nm], get(nm)):
			_st_names[nm] = true

func _st_differs(was: Array, v: Variant) -> bool:
	if typeof(v) != typeof(was[0]) or not is_same(v, was[0]):
		return true
	var old: Variant = was[1]
	if typeof(v) >= TYPE_PACKED_BYTE_ARRAY:
		return v != old
	if v is Array:
		return v.size() != old.size() or range(v.size()).any(func(i: int) -> bool: return not is_same(v[i], old[i]))
	if v is Dictionary:
		return v.size() != old.size() or v.keys().any(func(k: Variant) -> bool: return not old.has(k) or not is_same(v[k], old[k]))
	return false

func _st_take() -> void:
	_st_drop()
	_surf_wait_all()
	_cr_meet_end()
	if not _guide.is_empty():
		_guide_home()
	for n: Variant in [_fr_root, _cr_root]:   # друзья идут с героем, дикие существа расселятся заново
		if is_instance_valid(n):
			(n as Node).free()
	_fr_root = null
	_cr_root = null
	_st_print = _st_key()
	_st_veh.clear()
	_veh_each(func() -> void:
		_st_veh.append([car, car_look, _car_snd, _car_skid, _car_it])
		car = null
		car_look = null
		_car_snd = null
		_car_skid = null
		_car_it = {})
	_st_was = _st_vars()
	_st_root = world_root
	# пещера не должна трогать узлы, которых нет на сцене
	for nm: String in _st_was:
		var v: Variant = _st_was[nm][0]
		if is_instance_valid(v) and v is Node and _st_root.is_ancestor_of(v):
			set(nm, null)
			_st_names[nm] = true
	_st_spr = (get("_vs_list") as Array).duplicate()   # объёмные картинки (13b_voxel_sprites.gd): пропавших со сцены список забывает
	world_root = Node3D.new()
	add_child(world_root)
	move_child(world_root, _st_root.get_index())
	remove_child(_st_root)

func _st_back() -> void:
	_surf_wait_all()
	_clear_world()   # чистит на месте: сперва убрать пещеру, потом вернуть своё
	var cave := world_root
	world_root = _st_root
	_st_root = null
	add_child(world_root)
	move_child(world_root, cave.get_index())
	remove_child(cave)
	cave.queue_free()
	for nm: String in _st_names:
		set(nm, _st_was[nm][1])
	var spr: Array = get("_vs_list")
	for o: Variant in _st_spr:
		if is_instance_valid(o) and not spr.has(o):
			spr.append(o)
	_st_spr = []
	_st_was = {}
	_st_names = {}
	surface = true
	_surface_env(true)
	if _wdef().fog_of_war and surf_seen.size() == explored.size():
		explored = surf_seen.duplicate()
	Engine.time_scale = 1.0
	_wk_cave_done()
	# машину и птицу спуск мог переставить ко входу
	_veh_each(func() -> void:
		var v: Array = _st_veh.pop_front()
		if is_instance_valid(v[0]):
			car = v[0]
			car_look = v[1]
			_car_snd = v[2]
			_car_skid = v[3]
			_car_it = v[4]
			_car_at = _car_on_ground(_car_at.origin, _car_at.basis.get_euler().y)
			_car_good = _car_at
			car.place(_car_at)
			car.parked = true
			_car_it["pos"] = _car_mid()
			if not interacts.any(func(it: Dictionary) -> bool: return is_same(it, _car_it)):
				interacts.append(_car_it))
	for it: Dictionary in [_mount_it, _home_it]:
		if is_instance_valid(it.get("node")):
			(it["node"] as Node).queue_free()
			interacts = interacts.filter(func(o: Dictionary) -> bool: return not is_same(o, it))
	_surf_mount_spawn()
	_wk_out()
	_wk_start()
	if cave_from.x >= 0:
		for cv: Dictionary in surf_caves:
			if (cv["cell"] as Vector2i) == cave_from:
				start_cell = cv["front"]
	_wk_reset()
	_wk_place()

# пройденная пещера: галочка на вывеске
func _wk_cave_done() -> void:
	for cv: Dictionary in surf_caves:
		if not Game.is_cleared(cv["loc"]):
			continue
		var name0 := String((cv["it"]["loc"] as Dictionary).get("name", ""))
		for n: Node in world_root.get_children():
			if n is Label3D and name0 != "" and (n as Label3D).text.begins_with(name0 + "\n"):
				(n as Label3D).text = "✓ " + (n as Label3D).text
				(n as Label3D).modulate = Color(0.7, 1.0, 0.7)
