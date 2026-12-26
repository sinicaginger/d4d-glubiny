extends "res://scripts/dungeon/12o_intro.gd"
# ГЛУБИНЫ · НАДМИР: МЕСТО ГЕРОЯ В СОХРАНЕНИИ и кнопка «Сохранить» на паузе. Настройки — game_config «Сохранение».
# «Продолжить» возвращает туда, где герой стоял; машина, мотоцикл и птица ждут там, где их оставили.
# Герой не на земле (падает, висит на верёвке или скале) — берётся последнее твёрдое место. В пещере — место у входа.
# Погиб и вышел с экрана смерти — место не хранится, появится в деревне.

const PLACE_FAR := 60.0          # твёрдое место дальше этого — уже не «здесь», берём как есть
var _resume := {}                # откуда продолжаем: {at: [x, y, z, поворот], size}; пусто — обычный старт
var _keep_last: Array = []      # последнее место на поверхности (пригодится в пещере)
var _keep_size := 0             # и размер мира, где оно было

# ───── ЗАПИСЬ ─────

func _prog_save(h: Dictionary) -> void:
	super(h)
	if not CFG.save_place:
		return
	if surface and is_instance_valid(player) and _resume.is_empty():
		_keep_last = _keep_now()
		_keep_size = MAP_W
	h["at"] = [] if scr == "dead" else _keep_last.duplicate()
	h["at_size"] = _keep_size
	var vs := []
	_veh_each(func() -> void: vs.append(_keep_pack(car.global_transform if surface and is_instance_valid(car) else _car_at) if _car_known else []))
	h["veh_at"] = vs
	var mc: Vector2i = _cell_of(mount_node.global_position) if surface and is_instance_valid(mount_node) else mount_cell
	h["bird_at"] = [mc.x, mc.y] if mc.x >= 0 else []

func _keep_now() -> Array:
	var p := player.global_position
	if driving and is_instance_valid(car):
		p = _car_exit_spot()
	elif not riding and not player.is_on_floor() and not swimming:
		var lp: Vector3 = get("_land_pos")
		if lp != Vector3.INF and lp.distance_to(p) < PLACE_FAR:
			p = lp
	return [p.x, p.y, p.z, orb_yaw if tp_on else player.rotation.y]

func _keep_pack(t: Transform3D) -> Array:
	var q := t.basis.get_rotation_quaternion()
	return [t.origin.x, t.origin.y, t.origin.z, q.x, q.y, q.z, q.w]

# ───── ЧТЕНИЕ ─────

func _hero_load() -> void:
	super()
	_resume = {}
	_keep_last = []
	var hs: Variant = sv.get("heroes")
	var w: Variant = (hs as Dictionary).get(_hero_id(), {}) if hs is Dictionary else {}
	if not CFG.save_place or not (w is Dictionary):
		return
	var h: Dictionary = w
	var at: Array = h.get("at", []) if h.get("at") is Array else []
	if at.size() == 4:
		_keep_last = at.duplicate()
		_keep_size = int(h.get("at_size", 0))
		_resume = {"at": at, "size": _keep_size}
	var vs: Array = h.get("veh_at", []) if h.get("veh_at") is Array else []
	_veh_each(func() -> void:
		var a: Array = vs[_veh_i] if _veh_i < vs.size() else []
		if a.size() == 7:
			_car_at = Transform3D(Basis(Quaternion(a[3], a[4], a[5], a[6]).normalized()), Vector3(a[0], a[1], a[2]))
			_car_known = true)
	var b: Array = h.get("bird_at", []) if h.get("bird_at") is Array else []
	if b.size() == 2:
		mount_cell = Vector2i(int(b[0]), int(b[1]))

func _resume_at() -> Vector3:
	var a: Array = _resume["at"]
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

# зовёт 07f_surface: клетка, вокруг которой строится мир
func _keep_cell(def: Vector2i) -> Vector2i:
	if _resume.is_empty() or Game.nature_only() or try_biome != null:
		return def
	var c := _cell_of(_resume_at())
	if int(_resume["size"]) != MAP_W or not _inb(c.x, c.y):   # мир стал другого размера — место потеряло смысл
		_resume = {}
		return def
	return c

# и ещё раз, когда всё построено: точное место и взгляд
func _keep_start() -> void:
	if _resume.is_empty() or Game.nature_only() or try_biome != null:
		return
	var p := _resume_at()
	p.y = maxf(p.y, _surf_raw(p.x, p.z) + 1.0)
	_keep_put(p)
	player.rotation.y = float((_resume["at"] as Array)[3])
	orb_yaw = player.rotation.y

func _keep_put(p: Vector3) -> void:
	player.global_position = p
	player.velocity = Vector3.ZERO
	vel_y = 0.0
	fall_peak = p.y

# мир уже стоит и столкновения работают: под ногами что-то есть и герой не внутри дерева или стены?
func _keep_check() -> void:
	if _resume.is_empty():
		return
	var p := _resume_at()
	p.y = maxf(p.y, _surf_raw(p.x, p.z) + 1.0)
	iframes = maxf(iframes, 3.0)
	for i in 2:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	if not _keep_fits(p):
		var c := _cell_of(p)
		var g := Vector3(p.x, _surf_raw(p.x, p.z) + 1.0, p.z)
		if not _keep_fits(g):   # рядом выросло дерево, поставили камень — ближайшая свободная клетка
			for r in range(1, 9):
				var ok := false
				for k in r * 8:
					var q := _cc(c + Vector2i((Vector2.from_angle(TAU * float(k) / float(r * 8)) * float(r)).round()))
					q.y = _surf_raw(q.x, q.z) + 1.0
					if _keep_fits(q):
						g = q
						ok = true
						break
				if ok:
					break
		p = g
	_keep_put(p)
	_resume = {}

func _keep_fits(p: Vector3) -> bool:
	var c := _cell_of(p)
	if not _inb(c.x, c.y):
		return false
	var sp := player.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.15, 0))
	q.exclude = [player.get_rid()]
	if not sp.intersect_shape(q, 1).is_empty():
		return false
	if _in_water(c):
		return true
	var rq := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 2.5, 0))
	rq.exclude = [player.get_rid()]
	return not sp.intersect_ray(rq).is_empty()

# ───── КНОПКА «СОХРАНИТЬ» ─────

# сохраняет сейчас же; возвращает, что написать на кнопке
func _save_now() -> String:
	if CFG.test_on and not CFG.test_save:
		return "Не сохранено: включён тестовый режим"
	if try_biome != null:
		return "Не сохранено: это проба биома"
	Game.save_ok = true
	_hero_save()
	if not Game.save_ok:
		return "Не получилось записать файл"
	var t := Time.get_time_dict_from_system()
	return "Сохранено в %d:%02d" % [int(t["hour"]), int(t["minute"])]
