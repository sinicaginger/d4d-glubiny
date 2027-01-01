extends "res://scripts/dungeon/12z2c_dead_tower.gd"
# СМЕРТЬ НИ С ЧЕМ: погиб — рюкзак, нижний ряд, надетое, золото и факелы пропадают. Настройки — config/death.tres (DeathDef).
# Где герой просыпается — 12b_world.gd (_world_end_run), 12i_shelters.gd, 12p_angel.gd, 12x_home.gd; кто оживает вместе с ним — 12p_wake.gd.
# Простые вещи, с которыми встают на ноги, — рецепты с галочкой simple (config/recipes), показывает их 12m2_craft.gd.

const DEATH_FILE := "res://config/death.tres"
const DEATH_KEEP := ["pet"]        # из надетого остаётся: спутник — друг, а не вещь

var _dth_md := ""
var _dth_bare := false             # этой смертью что-то отняло

func _death() -> DeathDef:
	return load(DEATH_FILE) as DeathDef if ResourceLoader.exists(DEATH_FILE) else DeathDef.new()

# ───── ЧТО ПРОПАДАЕТ ─────

# файл правили при открытой игре: перечитать. Смотрим только в миг смерти — чтение по часам даёт рывки
func _death_fresh() -> void:
	if not OS.has_feature("editor") or not FileAccess.file_exists(DEATH_FILE):
		return
	var md := FileAccess.get_md5(DEATH_FILE)
	if md != _dth_md and _dth_md != "":
		Game.reread(DEATH_FILE)
	_dth_md = md

func _world_begin() -> void:
	_death_fresh()
	await super()

# новая жизнь — с чистого листа: тепло, прохлада, бодрость, всё, что действовало на героя. Новое состояние героя добавляй сюда
# (или в такую же функцию ниже по цепочке). Отравление, ожог и прочее из timed снимает _world_end_run в 12b_world.gd
func _death_calm() -> void:
	_needs_full()
	_wet = 0.0
	knock = Vector3.ZERO

func _death_loss() -> String:
	_death_fresh()
	_death_calm()
	var d := _death()
	var gold := roundi(float(int(sv.get("gold", 0))) * (d.lose_gold if d.enabled else d.soft_gold))
	sv["gold"] = int(sv.get("gold", 0)) - gold
	var n := 0
	for i in inv.size():
		if (i >= HOTBAR and (d.lose_bag if d.enabled else d.soft_bag)) or (i < HOTBAR and d.enabled and d.lose_belt):
			n += 0 if (inv[i] as Dictionary).is_empty() else 1
			inv[i] = {}
	if not d.enabled:
		return "" if gold <= 0 and n == 0 else "Потеряно: %d золота%s" % [gold, ", вещей из рюкзака: %d" % n if n > 0 else ""]
	held = {}
	food = {}
	brew_t = 0.0
	if d.lose_worn:
		for k: String in equip.keys():
			if not k in DEATH_KEEP and not (equip[k] as Dictionary).is_empty():
				equip.erase(k)
				n += 1
	if d.lose_torches:
		n += torches
		torches = 0
	if d.lose_litter:
		n += lit_bag.size()
		lit_bag = {}
	if d.lose_wonders:
		n += wonders.size()
		wonders = {}
		wd_sleep = {}
	if d.lose_relics:
		n += relics.size()
		_death_relics()
	# подарки «один раз»: выданное однажды само не вернётся при следующем входе в мир
	_umb_given = true
	_bow_given = true
	_rope_given = true
	_glow_given = true
	_death_morning()
	_dth_bare = n > 0 or gold > 0
	return d.text_lost if _dth_bare else ""

# сила реликвий копится в S: собрать его заново без них
func _death_relics() -> void:
	relics.clear()
	_s_base()
	for k: String in surf_bless:
		S[k] = float(S.get(k, 0.0)) + float(surf_bless[k])

# по галочке morning: ночь и вечер пережидает без сознания. Без неё смерть часы не трогает
func _death_morning() -> void:
	var d := _death()
	var dc := _cycle()
	if not d.morning or not _wdef().day_night or _time_held():
		return
	if not _is_night() and dc.dusk - day_time >= d.need_hours / 24.0:
		return
	day_time = dc.day_start
	_dn_t = 0.0

func _world_end_run(won: bool) -> bool:
	_dth_bare = false
	var r := super(won)
	if _dth_bare and _craft().menu_on and _craft().simple_on and _death().text_next != "":
		_log(_death().text_next, Color(1.0, 0.88, 0.6))
	_dth_bare = false
	return r

# ───── КУЛАКИ ─────

func _weapon() -> Dictionary:
	var w := super()
	if not w.has("n") and _body_lvl() > 1 and w["name"] == "Кулаки" and _death().fists_grow:
		w["dmg"] = float(w["dmg"]) * (1.0 + 0.16 * float(_body_lvl() - 1))   # как у оружия: _power в 05_items.gd
	return w

# ───── ПАДЕНИЕ ─────
# Как падает тело — scripts/common/hero_fall.gd: подломились колени, дальше физика. Здесь — в какую сторону, с какой скоростью и камера.

var _fall_from := Transform3D()    # откуда смотрела камера
var _fall_side := 0.0              # с какой стороны к нему подъехать, рад
var _fall_dist := 0.0              # и на сколько, м
var _fall_at := Vector3.INF        # на что смотрит камера
var _fall_press := Vector4.ZERO    # примятая трава: место и радиус
var _fall_kind := 0                # 0 — на землю, 1 — сидя (руль, седло), 2 — в воде

func _fall_begin(rig: ProcRig) -> void:
	_death_fall_ready = true
	_fall_from = cam.global_transform
	_fall_dist = 0.0
	_fall_at = Vector3.INF
	_fall_kind = 1 if driving or riding or sitting else (2 if swimming else 0)
	if rig == null or rig.fall == null:
		return
	var v := player.velocity
	var f := rig.fall
	f.limp = _fall_kind == 1
	f.wet = _fall_kind == 2
	f.carry = Vector3(v.x, clampf(v.y, -8.0, 4.0), v.z) * 0.7 + knock.limit_length(4.0) * 0.5
	f.push = CFG.death_push
	f.skip.assign([player.get_rid()] + cam_exclude)
	match CFG.death_side:
		0: f.side = 1.0 if randf() < 0.5 else -1.0
		1: f.side = 0.0
		_: f.side = [0.0, 1.0, -1.0].pick_random()
	# на бегу, в прыжке и в воде колени не подгибаются: тело отпускается почти сразу
	var quick := not player.is_on_floor() or _fall_kind == 2 or Vector2(v.x, v.z).length() > 2.0
	rig.fall_time = 0.12 if quick else CFG.death_fall_time
	f.begin()

func _death_fall(delta: float) -> void:
	var model := tp_root.get_node_or_null("Model") as Node3D
	var rig := model as ProcRig
	if not _death_fall_ready:
		_fall_begin(rig)
	if rig != null and rig.fall != null:
		rig.anim_fps = float(CFG.anim_fps)
		rig.fallen = death_t
		rig.drive(delta, Vector3.ZERO, true)
	elif _fall_kind != 1:   # модель без скелета или картинка: просто заваливается вперёд, всё быстрее
		var u := clampf(death_t / 0.8, 0.0, 1.0)
		tp_root.rotate_object_local(Vector3.RIGHT, PI * 0.5 * u * u)
		tp_root.global_position += Vector3.UP * 0.15 * u
	if CFG.death_cam:
		_death_camera(delta, rig.fall.chest() if rig != null and rig.fall != null else tp_root.global_position + Vector3.UP * 0.3)
		if surface:
			_sg_tick(delta)   # мир на экране смерти стоит, а трава под телом должна примяться

# камера плавно подъезжает и смотрит сверху-сбоку: видно, как падает, и трава не закрывает
func _death_camera(delta: float, at: Vector3) -> void:
	var size := CFG.hero_model_scale
	_fall_press = Vector4(at.x, at.y, at.z, 1.5 * size * smoothstep(0.35, 0.8, death_t) if _fall_kind == 0 else 0.0)
	if not _orbit_on() or _ro_on() or _fall_kind == 1:
		return
	_fall_at = at if _fall_at == Vector3.INF else _fall_at.lerp(at, 1.0 - exp(-delta * 7.0))   # за рывками тела не дёргается
	var eye := _fall_at
	if _fall_dist <= 0.0:   # с какой стороны просторнее; при равных — слева, лицом к нему
		var best := -1.0
		for s: float in [-0.9, 0.9, -0.4, 0.4, -1.5, 1.5]:
			var q := PhysicsRayQueryParameters3D.create(eye, eye + _death_eye(s) * 3.6)
			q.exclude = [player.get_rid()] + cam_exclude + _crown_through() + _house_through()
			q.collision_mask = SEE_MASK
			var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
			var room := 3.6 if hit.is_empty() else eye.distance_to(hit["position"]) - 0.25
			if room > best + 0.3:
				best = room
				_fall_side = s
		_fall_dist = maxf(0.8, best)
	var k := smoothstep(0.0, 1.1, death_t)
	var pos := _fall_from.origin.lerp(eye + _death_eye(_fall_side) * _fall_dist, k)
	var look := Transform3D(Basis(), pos).looking_at(eye, Vector3.UP).basis
	cam.global_transform = Transform3D(Basis(_fall_from.basis.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), smoothstep(0.0, 0.7, death_t))), pos)

# куда от упавшего отъехать камере
func _death_eye(side: float) -> Vector3:
	var back := _fall_from.basis.z
	return (Vector3(back.x, 0.0, back.z).normalized().rotated(Vector3.UP, side) + Vector3.UP * 0.7).normalized()

func _cr_tramplers() -> PackedVector4Array:
	var out := super()
	if scr == "dead" and _fall_press.w > 0.0 and CFG.death_cam and CFG.death_fall:
		out = out.slice(0, 7)
		out.append(_fall_press)
	return out
