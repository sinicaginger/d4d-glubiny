extends "res://scripts/dungeon/12z2b_night_root.gd"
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
	super()

func _death_loss() -> String:
	_death_fresh()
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
# Позу ведёт scripts/common/hero_fall.gd, здесь — место: куда упасть, чтобы не в стену и не с обрыва, и как лечь на склон.

var _fall_turn := 0.0              # на сколько повернуться, падая, рад
var _fall_tilt := Vector2.ZERO     # наклон земли под лежащим: вперёд и вбок, рад
var _fall_drop := 0.0              # сколько лететь до земли, м
var _fall_lift := 0.0              # приподнять, чтобы кочка не прошла сквозь тело, м
var _fall_from := Transform3D()    # откуда смотрела камера
var _fall_side := 0.0              # с какой стороны к нему подъехать, рад
var _fall_dist := 0.0              # и на сколько, м
var _fall_press := Vector4.ZERO    # примятая трава: место и радиус
var _fall_kind := 0                # 0 — на землю, 1 — сидя (руль, седло), 2 — в воде

func _fall_ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()] + cam_exclude
	return player.get_world_3d().direct_space_state.intersect_ray(q)

# земля под лежащим, если упасть в сторону yaw: {bad — насколько плохо, tilt, lift}
func _fall_look(feet: Vector3, yaw: float, size: float) -> Dictionary:
	var b := Basis(Vector3.UP, yaw - HeroFall.SIDE)   # вдоль лежащего тела
	var bad := 0.0
	for h: float in [0.45, 0.95]:
		var a := feet + Vector3.UP * h
		if not _fall_ray(a, a + b.z * HeroFall.LONG * size * 1.05).is_empty():
			bad += 4.0
	var hs: Array[float] = []
	var side := Vector2.ZERO
	for z: float in [0.0, 0.33, 0.66, 1.0]:
		var p := feet + b.z * HeroFall.LONG * size * z
		var hit := _fall_ray(p + Vector3.UP * 0.9, p - Vector3.UP * 1.6)
		if hit.is_empty():
			bad += 3.0
		hs.append(float(hit["position"].y) - feet.y if not hit.is_empty() else -1.6)
	for s: float in [-0.3, 0.3]:
		var p := feet + b.z * HeroFall.LONG * size * 0.6 + b.x * s
		var hit := _fall_ray(p + Vector3.UP * 0.9, p - Vector3.UP * 1.6)
		side[0 if s < 0.0 else 1] = float(hit["position"].y) - feet.y if not hit.is_empty() else hs[2]
	# прямая через точки под телом; что торчит над ней — на столько приподнять
	var n := float(hs.size())
	var mean := 0.0
	for h in hs:
		mean += h / n
	var up := 0.0
	var dn := 0.0
	for i in hs.size():
		var x := (float(i) / (n - 1.0) - 0.5) * HeroFall.LONG * size
		up += x * (hs[i] - mean)
		dn += x * x
	var slope := clampf(up / dn, -0.8, 0.8)
	var lift := -10.0
	for i in hs.size():
		lift = maxf(lift, hs[i] - slope * float(i) / (n - 1.0) * HeroFall.LONG * size)
	bad += absf(slope) * 1.5 + maxf(0.0, lift - (mean - slope * 0.5 * HeroFall.LONG * size)) * 4.0
	return {"bad": bad, "tilt": Vector2(-atan(slope), clampf(atan((side.y - side.x) / 0.6), -0.5, 0.5)), "lift": clampf(lift, -0.6, 0.6)}

func _fall_plan(feet: Vector3, yaw: float, size: float) -> void:
	_death_fall_ready = true
	_fall_from = cam.global_transform
	_fall_dist = 0.0
	_fall_turn = 0.0
	_fall_tilt = Vector2.ZERO
	_fall_drop = 0.0
	_fall_lift = 0.0
	_fall_kind = 1 if driving or riding or sitting else (2 if swimming else 0)
	if _fall_kind != 0:
		return
	var hit := _fall_ray(feet + Vector3.UP * 0.6, feet - Vector3.UP * 60.0)
	if not hit.is_empty():
		_fall_drop = maxf(0.0, feet.y - float(hit["position"].y))
		feet.y = hit["position"].y
	var best := INF
	for t: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]:
		var g := _fall_look(feet, yaw + t, size)
		var bad := float(g["bad"]) + absf(t) * 1.6   # вперёд, если только там не стена и не обрыв
		if bad < best:
			best = bad
			_fall_turn = t
			_fall_tilt = g["tilt"]
			_fall_lift = g["lift"]
		if t == 0.0 and bad < 1.6:
			break   # впереди ровно и свободно

func _death_fall(delta: float) -> void:
	var model := tp_root.get_node_or_null("Model") as Node3D
	var rig := model as ProcRig
	var size := CFG.hero_model_scale if model != null else 1.0
	if not _death_fall_ready:
		_fall_plan(tp_root.global_position, tp_root.global_rotation.y, size)
		if rig != null and rig.fall != null:
			rig.fall_time = maxf(0.1, CFG.death_fall_time)
			rig.fall.limp = _fall_kind == 1
			rig.fall.begin()
	var u := clampf(death_t / maxf(0.1, CFG.death_fall_time), 0.0, 1.0)
	var lay := smoothstep(HeroFall.KNEEL - 0.1, HeroFall.LAND, u)
	if _fall_kind != 1:
		tp_root.global_position.y -= minf(_fall_drop, 11.0 * death_t * death_t)
		tp_root.rotate_y(_fall_turn * smoothstep(0.05, HeroFall.LAND, u))
		tp_root.rotate_object_local(Basis(Vector3.UP, -HeroFall.SIDE) * Vector3.RIGHT, _fall_tilt.x * lay)
		tp_root.rotate_object_local(Basis(Vector3.UP, -HeroFall.SIDE) * Vector3.BACK, _fall_tilt.y * lay)
		tp_root.global_position.y += _fall_lift * lay
	if CFG.death_cam:
		_death_camera(size, lay)
		if surface:
			_sg_tick(delta)   # мир на экране смерти стоит, а трава под телом должна примяться
	if rig != null and rig.fall != null:
		rig.anim_fps = float(CFG.anim_fps)
		rig.fallen = death_t
		rig.drive(delta, Vector3.ZERO, true)
	elif _fall_kind != 1:   # модель без скелета или картинка: просто заваливается вперёд, всё быстрее
		tp_root.rotate_object_local(Vector3.RIGHT, PI * 0.5 * u * u)
		tp_root.global_position += Vector3.UP * 0.15 * u

# камера плавно подъезжает и смотрит сверху-сбоку: видно, как падает, и трава не закрывает
func _death_camera(size: float, lay: float) -> void:
	var at := tp_root.global_position + tp_root.global_basis.z.normalized().rotated(Vector3.UP, -HeroFall.SIDE * lay) * 0.4 * size * lay
	_fall_press = Vector4(at.x, at.y, at.z, 1.5 * size * smoothstep(0.0, 0.6, lay) if _fall_kind == 0 else 0.0)
	if not _orbit_on() or _ro_on() or _fall_kind == 1:
		return
	var eye := at + Vector3.UP * lerpf(0.9, 0.3, lay) * size
	if _fall_dist <= 0.0:   # с какой стороны просторнее; при равных — поближе к тому, как камера стояла
		var best := -1.0
		for s: float in [-1.25, -0.8, -1.7, 0.0, 0.8, 1.5]:   # слева: он ложится на правый бок, лицом туда
			var q := PhysicsRayQueryParameters3D.create(eye, eye + _death_eye(s) * 3.6)
			q.exclude = [player.get_rid()] + cam_exclude + _crown_through() + _house_through()
			q.collision_mask = SEE_MASK
			var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
			var room := 3.6 if hit.is_empty() else eye.distance_to(hit["position"]) - 0.25
			if room > best + 0.3:
				best = room
				_fall_side = s
		_fall_dist = maxf(0.8, best)
	var k := smoothstep(0.0, 1.25, death_t)
	var pos := _fall_from.origin.lerp(eye + _death_eye(_fall_side) * _fall_dist, k)
	var look := Transform3D(Basis(), pos).looking_at(eye, Vector3.UP).basis
	cam.global_transform = Transform3D(Basis(_fall_from.basis.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), smoothstep(0.0, 0.7, death_t))), pos)

# куда от упавшего отъехать камере
func _death_eye(side: float) -> Vector3:
	var back := _fall_from.basis.z
	return (Vector3(back.x, 0.0, back.z).normalized().rotated(Vector3.UP, side) + Vector3.UP * 0.85).normalized()

func _cr_tramplers() -> PackedVector4Array:
	var out := super()
	if scr == "dead" and _fall_press.w > 0.0 and CFG.death_cam and CFG.death_fall:
		out = out.slice(0, 7)
		out.append(_fall_press)
	return out
