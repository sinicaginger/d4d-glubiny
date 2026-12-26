extends "res://scripts/dungeon/12c_progress.gd"
# ГЛУБИНЫ · УМЕНИЯ НА КЛАВИШАХ: что происходит, когда нажата клавиша умения (X C V — класс, R Q B — общие),
# и значки умений внизу экрана. Числа — config/skills/<класс>.tres и config/progress.tres (SkillDef), клавиши — game_config «Умения и хотбар»,
# ранги и улучшения считает _skill_eff в 12c_progress.gd.

var skill_on := {}        # id → [сколько ещё действует, сколько всего], с (рамка на значке)
var guard_t := 0.0        # стойкость: сколько ещё действует
var guard_pow := 0.0      # какую долю урона гасит
var _leap := {}           # прыжок с ударом в полёте: {sd, f, t}
var _areas: Array = []    # град: [{pos, sd, f, t, next}]
var _again: Array = []    # повторы: [{t, sd, f, tgt}]
var _skill_bar: Control
var _skill_mt := {}       # файлы умений: время изменения (правки в инспекторе видны сразу)
var _skill_mt_t := 0.0

func _skills_clear() -> void:
	skill_on.clear()
	guard_t = 0.0
	_leap = {}
	_areas.clear()
	_again.clear()

func _skill_key(k: Key) -> String:
	if not _pd().enabled:
		return ""
	for s: SkillDef in _skills_all():
		if s.action != 0 and _skill_lbl(s) != "" and k == _key_code(_skill_lbl(s)):
			return s.id
	return ""

# клавиша по её имени из настроек: «1», «R», «-», «=», «Space»…
func _key_code(t: String) -> int:
	match t:
		"-": return KEY_MINUS
		"=": return KEY_EQUAL
		"[": return KEY_BRACKETLEFT
		"]": return KEY_BRACKETRIGHT
		",": return KEY_COMMA
		".": return KEY_PERIOD
		"`": return KEY_QUOTELEFT
		";": return KEY_SEMICOLON
		"'": return KEY_APOSTROPHE
	return OS.find_keycode_from_string(t)

# ячейка хотбара для клавиши (game_config hotbar_keys), −1 — не хотбар
func _hot_key(k: int) -> int:
	var ks := CFG.hotbar_keys.split(" ", false)
	for i in mini(ks.size(), HOTBAR):
		if k == _key_code(ks[i]):
			return i
	return -1

func _hot_label(i: int) -> String:
	var ks := CFG.hotbar_keys.split(" ", false)
	return ks[i] if i < ks.size() else ""

# применить умение; false — оно не изучено (клавиша работает как обычно)
func _skill_use(id: String) -> bool:
	var sd := _skill_def(id)
	var r := _sk(id)
	if sd == null or sd.action == 0:
		return false
	if not _skills_on():
		return r > 0   # скиллы выключены: клавиша изученного молчит, а не делает своё старое дело (R — этаж заново, Q — бросить)
	if r <= 0:
		if _hot_key(_key_code(_skill_lbl(sd))) < 0 and _tree() != null and _tree().skills.has(sd):
			_say("«%s» ещё не изучено — %s (окно K)" % [sd.name, _skill_lock(sd) if _skill_lock(sd) != "" else "есть очко умений"], 1.5)
			return true
		return false
	if scr != "play" or riding or climbing or sitting or _no_ground():
		return true
	if float(skill_cd.get(id, 0.0)) > 0.0:
		_say("%s: ещё %.0f с" % [sd.name, ceilf(float(skill_cd[id]))], 0.8)
		return true
	var f := _skill_eff(sd, r)
	if float(f["stamina"]) > 0.0 and stamina < float(f["stamina"]) * _pd().skill_min_stamina:
		_say("Нет сил", 0.8)
		return true
	if mana < float(f["mana"]):
		_say("Нет маны", 0.8)
		return true
	if not _skill_do(sd, f, {}, false):
		return true   # некуда или не в кого: ни сил, ни перезарядки не тратим
	stamina = maxf(0.0, stamina - float(f["stamina"]))
	mana = maxf(0.0, mana - float(f["mana"]))
	skill_cd[id] = f["cd"]
	if float(f["heal"]) > 0.0:
		player_hp = minf(max_hp, player_hp + max_hp * float(f["heal"]))
		_burst(player.global_position, Color(0.5, 1.0, 0.6), 10, 2.5)
	return true

# плывёт или висит на скале (переменные из dungeon.gd)
func _no_ground() -> bool:
	return get("wall_on") == true or get("rope_on") == true or get("swimming") == true

func _skill_base(f: Dictionary) -> float:
	return (float(_weapon().get("dmg", 4.0)) + float(level - 1) * 0.5) * float(f["power"])

func _skill_col(f: Dictionary, def: Color) -> Color:
	return ELEM.get(f["elem"], def)

# враги в круге: удар и отбрасывание от центра. Стены закрывают
func _skill_ring_hit(c: Vector3, rad: float, f: Dictionary, sd_push: float, k := 1.0) -> bool:
	var hit := false
	for e: Dictionary in enemies.duplicate():
		var en: Node3D = e["node"]
		if not is_instance_valid(en) or float(e["hp"]) <= 0.0:
			continue
		var rel := en.global_position - c
		var dy := en.global_position.y - float(e["y"]) - (c.y - 0.9)
		rel.y = 0.0
		if rel.length() < rad + float(e["rad"]) and absf(dy) < 2.2 and _los(c, en.global_position + Vector3(0, float(e["h"]) * 0.5, 0)):
			_hit_enemy(e, _skill_base(f) * k, rel.normalized() if rel.length() > 0.01 else _look_flat(), sd_push, float(f["stun"]), String(f["elem"]))
			hit = true
	return hit

func _skill_ring_fx(c: Vector3, rad: float, col: Color, n := 14) -> void:
	for a in n:
		var ang := float(a) / float(n) * TAU
		_burst(c + Vector3(cos(ang), -0.3, sin(ang)) * rad * 0.85, col, 2, 2.0)

# повернуть героя туда, куда смотрит камера (как при ударе)
func _skill_face() -> void:
	if _orbit_on():
		player.rotation.y = _face_yaw()
		face_t = 0.6

func _skill_dir() -> Vector3:
	var dir := _wish_dir_now()
	if dir.length() < 0.1:
		_skill_face()
		dir = _look_flat()
	return Vector3(dir.x, 0, dir.z).normalized()

func _wish_dir_now() -> Vector3:
	return call("_wish_dir")

# враг для «Шага за спину»: захваченный (Z) или ближайший к прицелу
func _skill_target(reach: float) -> Dictionary:
	if _lock_valid() and (lock_e["node"] as Node3D).global_position.distance_to(player.global_position) <= reach + float(lock_e["rad"]):
		return lock_e
	var best := {}
	var bs := -1.0
	var aim := _aim_dir()
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if not is_instance_valid(en) or float(e["hp"]) <= 0.0:
			continue
		var d := en.global_position + Vector3(0, float(e["h"]) * 0.5, 0) - _eye()
		if d.length() > reach + float(e["rad"]):
			continue
		var s := aim.dot(d.normalized())
		if s > 0.6 and s - d.length() * 0.02 > bs and _los(player.global_position, en.global_position + Vector3(0, float(e["h"]) * 0.5, 0)):
			bs = s - d.length() * 0.02
			best = e
	return best

# куда падает град: захваченный враг или точка под прицелом
func _skill_point(reach: float) -> Vector3:
	var pp := player.global_position
	if _lock_valid():
		var lp := (lock_e["node"] as Node3D).global_position
		if lp.distance_to(pp) <= reach:
			return _ground(lp)
	if _ro_on():
		# камера как в Ragnarok: точка под курсором, не дальше reach
		var off := ro_point - pp
		off.y = 0.0
		return _ground(ro_point if off.length() <= reach else pp + off.limit_length(reach))
	var from := _eye()
	var dir := _aim_dir()
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * reach)
	q.exclude = [player.get_rid()]
	var h := player.get_world_3d().direct_space_state.intersect_ray(q)
	var to: Vector3 = h["position"] - dir * 0.3 if not h.is_empty() else from + dir * reach
	return _ground(to)

# само действие. again — повтор от улучшения (без новых повторов). false — ничего не вышло
func _skill_do(sd: SkillDef, f: Dictionary, tgt: Dictionary, again: bool) -> bool:
	var reach := float(f["reach"])
	var pp := player.global_position
	match sd.action:
		1:   # рывок
			var dir := _skill_dir()
			knock += dir * sqrt(2.0 * 14.0 * reach)
			iframes = maxf(iframes, 0.3)
			for e: Dictionary in enemies.duplicate():
				var en: Node3D = e["node"]
				if not is_instance_valid(en):
					continue
				var rel := en.global_position - pp
				rel.y = 0.0
				var along := rel.dot(dir)
				if along > -0.3 and along < reach + 0.8 and (rel - dir * along).length() < 1.3 + float(e["rad"]):
					_hit_enemy(e, _skill_base(f), dir, float(f["push"]), float(f["stun"]), String(f["elem"]))
			_burst(pp - Vector3(0, 0.6, 0), Color(0.9, 0.85, 0.7), 10, 4.0)
			Audio.play("swing", pp)
		2:   # вихрь / волна вокруг
			if _skill_ring_hit(pp, reach, f, float(f["push"])):
				_hitstop(0.08)
			_skill_ring_fx(pp, reach, _skill_col(f, Color(1.0, 0.95, 0.8)))
			shake = maxf(shake, 0.2)
			swing_t = 1.0
			Audio.play("swing", pp)
		3:   # клич
			cry_t = float(f["dur"])
			cry_pow = float(f["power"])
			skill_on[sd.id] = [cry_t, cry_t]
			for e: Dictionary in enemies:
				var en: Node3D = e["node"]
				if is_instance_valid(en) and en.global_position.distance_to(pp) < reach and String(e["kind"]) != "boss":
					e["stun"] = maxf(float(e["stun"]), float(f["stun"]))
					e["state"] = "chase"
			_popup(pp + Vector3(0, 1.2, 0), "За мной!", Color(1.0, 0.6, 0.3))
			_burst(pp, Color(1.0, 0.5, 0.25), 16, 4.0)
			shake = maxf(shake, 0.15)
			_recalc()
		4:   # удар перед собой: полукруг
			_skill_face()
			var look := _look_flat()
			var hit := false
			for e: Dictionary in enemies.duplicate():
				var en: Node3D = e["node"]
				if not is_instance_valid(en) or float(e["hp"]) <= 0.0:
					continue
				var rel := en.global_position - pp
				var dy := en.global_position.y - float(e["y"]) - (pp.y - 0.9)
				rel.y = 0.0
				if rel.length() < reach + float(e["rad"]) and look.dot(rel.normalized()) > 0.2 and absf(dy) < 2.2 \
						and _los(pp, en.global_position + Vector3(0, float(e["h"]) * 0.5, 0)):
					_hit_enemy(e, _skill_base(f), look, float(f["push"]), float(f["stun"]), String(f["elem"]))
					hit = true
			for k in 5:
				var d := look.rotated(Vector3.UP, (float(k) - 2.0) * 0.35)
				_burst(pp + d * reach * 0.8 + Vector3(0, -0.6, 0), _skill_col(f, Color(0.85, 0.75, 0.6)), 3, 3.0)
			if hit:
				_hitstop(0.08)
			shake = maxf(shake, 0.25)
			swing_t = 1.0
			Audio.play("swing", pp)
		5:   # прыжок с ударом: летим, бьём при приземлении (_leap_tick)
			if again:
				_leap_land(sd, f)
				return true
			if not player.is_on_floor():
				_say("Только с земли", 0.8)
				return false
			var dir := _skill_dir()
			var far := reach
			# враг захвачен (Z) или под прицелом — приземляемся рядом с ним, а не перелетаем
			var le := _skill_target(reach + 1.0) if _lock_valid() or _wish_dir_now().length() < 0.1 else {}
			if not le.is_empty():
				var to := (le["node"] as Node3D).global_position - pp
				to.y = 0.0
				if to.length() > 0.1:
					dir = to.normalized()
					far = clampf(to.length() - float(le["rad"]) - 0.6, 0.0, reach)
			vel_y = CFG.jump_velocity
			var t := 2.0 * vel_y / maxf(1.0, CFG.gravity)
			knock = dir * (far / t + 7.0 * t) if far > 0.3 else Vector3.ZERO   # knock гаснет на 14 м/с² — с запасом на это
			iframes = maxf(iframes, 0.35)
			_leap = {"sd": sd, "f": f, "t": 0.0}
			Audio.play("jump", pp)
		6:   # стойкость
			guard_t = float(f["dur"])
			guard_pow = clampf(float(f["power"]), 0.0, 0.9)
			skill_on[sd.id] = [guard_t, guard_t]
			if float(f["stun"]) > 0.0:
				for e: Dictionary in enemies:
					var en: Node3D = e["node"]
					if is_instance_valid(en) and en.global_position.distance_to(pp) < reach and String(e["kind"]) != "boss":
						e["stun"] = maxf(float(e["stun"]), float(f["stun"]))
						e["state"] = "chase"
			_skill_ring_fx(pp, 1.0, Color(1.0, 0.85, 0.4))
			Audio.play("block", pp)
		7:   # снаряд
			_skill_face()
			_skill_shoot(sd, f, _aim_dir())
		8:   # телепорт: вперёд, пока не упрёмся
			var dir := _skill_dir()
			_burst(pp, _skill_col(f, Color(0.6, 0.8, 1.0)), 14, 3.0)
			player.move_and_collide(Vector3(0, 1.0, 0))
			player.move_and_collide(dir * reach)
			var g := _ground(player.global_position).y + 0.92
			if player.global_position.y < g:
				player.global_position.y = g   # склон поднялся — не под землю
			else:
				player.move_and_collide(Vector3(0, maxf(-1.5, g - player.global_position.y), 0))
			_skill_moved()
			iframes = maxf(iframes, 0.3)
			_burst(player.global_position, _skill_col(f, Color(0.6, 0.8, 1.0)), 14, 3.0)
			Audio.play("shoot", player.global_position, 0.0, 1.5)
		9:   # град по площади
			_skill_face()
			_areas.append({"pos": _skill_point(reach), "sd": sd, "f": f, "t": float(f["dur"]), "next": 0.25})
			swing_t = 0.6
			Audio.play("shoot", pp)
		10:   # скрыться
			timed["invis"] = maxf(float(timed.get("invis", 0.0)), float(f["dur"]))
			skill_on[sd.id] = [float(f["dur"]), float(f["dur"])]
			for e: Dictionary in enemies:
				var en: Node3D = e["node"]
				if is_instance_valid(en) and en.global_position.distance_to(pp) < float(f["radius"]) and String(e["kind"]) != "boss":
					e["stun"] = maxf(float(e["stun"]), float(f["stun"]))
					e["state"] = "chase"
			_skill_ring_fx(pp, float(f["radius"]) * 0.5, Color(0.35, 0.33, 0.4), 10)
			_skill_ring_fx(pp, float(f["radius"]), Color(0.5, 0.48, 0.55), 16)
			Audio.play("bomb", pp)
		11:   # отскок с выстрелом
			_skill_face()
			_skill_shoot(sd, f, _aim_dir())
			if not again:
				vel_y = CFG.jump_velocity * 0.55
				knock = -_look_flat() * sqrt(2.0 * 14.0 * reach)
				iframes = maxf(iframes, 0.35)
		12:   # шаг за спину врагу
			var e: Dictionary = tgt if again else _skill_target(reach)
			if e.is_empty() or not is_instance_valid(e.get("node")) or float(e["hp"]) <= 0.0:
				if not again:
					_say("Нет врага под прицелом", 0.8)
				return again
			var en: Node3D = e["node"]
			var d := en.global_position - pp
			d.y = 0.0
			d = d.normalized() if d.length() > 0.05 else _look_flat()
			if not again:
				_burst(pp, Color(0.35, 0.25, 0.5), 12, 3.0)
				var back := en.global_position + d * (float(e["rad"]) + 1.0)
				var to := _ground(back) + Vector3(0, 0.95, 0)
				# за спиной стена или обрыв — встаём перед врагом
				if absf(to.y - 0.95 - _ground(en.global_position).y) > 1.2 or not _los(en.global_position + Vector3(0, 0.8, 0), to):
					to = _ground(en.global_position - d * (float(e["rad"]) + 1.0)) + Vector3(0, 0.95, 0)
				player.global_position = to
				_skill_moved()
				var fd := en.global_position - to
				player.rotation.y = atan2(-fd.x, -fd.z)
				if _orbit_on() and not ro_on:
					orb_yaw = player.rotation.y
				face_t = 0.6
				iframes = maxf(iframes, 0.35)
			swing_t = 1.0
			Audio.play("swing", player.global_position)
			_hit_enemy(e, _skill_base(f), _look_flat(), float(f["push"]), float(f["stun"]), String(f["elem"]))
			_hitstop(0.06)
			tgt = e
	if not again and int(f["repeat"]) > 0 and sd.action != 5:
		for i in int(f["repeat"]):
			_again.append({"t": _pd().skill_repeat_delay * float(i + 1), "sd": sd, "f": f, "tgt": tgt})
	return true

# после переноса героя: скорость и высота падения — с нуля
func _skill_moved() -> void:
	player.velocity = Vector3.ZERO
	vel_y = 0.0
	knock = Vector3.ZERO
	fall_peak = player.global_position.y

func _skill_shoot(sd: SkillDef, f: Dictionary, dir: Vector3) -> void:
	var from := _eye() + dir * 0.6 + Vector3(0, -0.15, 0)
	var el := String(f["elem"])
	var ex := {"wstun": float(f["stun"])}
	var look := el if el != "" else "spark"
	if sd.arrows:
		# стихия у стрел: яд, молния и взрыв — свойства стрелы (как у зачарованных луков)
		look = "arrow"
		ex["wpoison"] = el == "poison"
		ex["chain"] = el == "bolt" or el == "storm"
		ex["wboom"] = 1 if el == "fire" else 0
	_fire(from, dir, sd.speed, _skill_base(f), _skill_col(f, Color(0.95, 0.9, 0.7)), 0.6 if sd.arrows else 1.3, look, int(f["pierce"]) + int(S.get("pierce", 0)), sd.spread, int(f["count"]), ex)
	swing_t = maxf(swing_t, 0.6)
	_noise_at(player.global_position, 6.0)
	Audio.play("shoot", player.global_position)

func _leap_land(sd: SkillDef, f: Dictionary) -> void:
	var pp := player.global_position
	if _skill_ring_hit(pp, float(f["radius"]), f, float(f["push"])):
		_hitstop(0.09)
	_skill_ring_fx(pp + Vector3(0, -0.5, 0), float(f["radius"]), _skill_col(f, Color(0.7, 0.6, 0.45)), 16)
	shake = maxf(shake, 0.35)
	swing_t = 1.0
	Audio.play("land_hard", pp)

# сколько урона проходит сквозь стойкость (зовётся из _hurt_player)
func _prog_hurt_mul() -> float:
	return 1.0 - guard_pow if guard_t > 0.0 else 1.0

func _prog_tick(delta: float) -> void:
	for k: String in skill_cd.keys():
		skill_cd[k] = maxf(0.0, float(skill_cd[k]) - delta)
	for k: String in skill_on.keys():
		skill_on[k][0] = float(skill_on[k][0]) - delta
		if float(skill_on[k][0]) <= 0.0:
			skill_on.erase(k)
	guard_t = maxf(0.0, guard_t - delta)
	if cry_t > 0.0:
		cry_t -= delta
		if cry_t <= 0.0:
			_recalc()
	if skill_mregen > 0.0:
		mana = minf(max_mana, mana + skill_mregen * delta)
	if not _leap.is_empty():
		_leap["t"] = float(_leap["t"]) + delta
		if float(_leap["t"]) > 0.12 and player.is_on_floor():
			var lp := _leap
			_leap = {}
			knock = Vector3.ZERO
			_leap_land(lp["sd"], lp["f"])
			for i in int(lp["f"]["repeat"]):
				_again.append({"t": _pd().skill_repeat_delay * float(i + 1), "sd": lp["sd"], "f": lp["f"], "tgt": {}})
		elif float(_leap["t"]) > 3.0 or climbing or riding or _no_ground():
			_leap = {}
	for i in range(_again.size() - 1, -1, -1):
		var a: Dictionary = _again[i]
		a["t"] = float(a["t"]) - delta
		if float(a["t"]) <= 0.0:
			_again.remove_at(i)
			_skill_do(a["sd"], a["f"], a["tgt"], true)
	for i in range(_areas.size() - 1, -1, -1):
		_area_tick(_areas[i], delta)
		if i < _areas.size() and float(_areas[i]["t"]) <= 0.0:
			_areas.remove_at(i)
	_skills_hot(delta)
	_skill_bar_update()

# град: раз в tick бьёт по кругу, между ударами сверху падают кубики-стрелы (только вид)
func _area_tick(a: Dictionary, delta: float) -> void:
	var sd: SkillDef = a["sd"]
	var f: Dictionary = a["f"]
	var c: Vector3 = a["pos"]
	var rad := float(f["radius"])
	a["t"] = float(a["t"]) - delta
	a["next"] = float(a["next"]) - delta
	if float(a["next"]) > 0.0:
		return
	a["next"] = sd.tick
	_skill_ring_hit(c + Vector3(0, 0.9, 0), rad, f, float(f["push"]))
	var col := _skill_col(f, Color(0.95, 0.9, 0.7))
	_skill_ring_fx(c + Vector3(0, 0.4, 0), rad, col, 8)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 0.8, 0.06) if sd.arrows else Vector3(0.22, 0.22, 0.22)
	var mat := _mat(col, 0.8)
	for k in 10:
		var m := MeshInstance3D.new()
		m.mesh = bm
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var p := c + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).limit_length(1.0) * rad
		m.position = p + Vector3(0, 2.6, 0)   # невысоко: в пещере потолок рядом
		world_root.add_child(m)
		var tw := m.create_tween()
		tw.tween_interval(randf() * sd.tick * 0.6)
		tw.tween_property(m, "position:y", p.y + 0.2, 0.16)
		tw.tween_interval(0.25)
		tw.tween_callback(m.queue_free)
	Audio.play("shoot", c, -8.0)

# правки config/skills и progress.tres видны в запущенной игре сразу (только из редактора)
func _skills_hot(delta: float) -> void:
	_skill_mt_t -= delta
	if _skill_mt_t > 0.0 or not OS.has_feature("editor"):
		return
	_skill_mt_t = 0.7
	var t := _tree()
	for path: String in [PROGRESS_PATH, t.resource_path if t != null else ""]:
		if path == "":
			continue
		var mt := FileAccess.get_modified_time(path)
		var was := int(_skill_mt.get(path, mt))
		_skill_mt[path] = mt
		if mt == was:
			continue
		var r := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if r is ProgressDef:
			prog = r
			if not prog.skills_on:   # выключили посреди боя
				cry_t = 0.0
				_skills_clear()
		elif r is SkillTreeDef:
			r.take_over_path(path)
			_tree_def = r
		else:
			continue
		_recalc()
		_log("Умения обновлены: %s" % path.get_file(), Color(0.7, 0.9, 1.0))

# ───── значки умений внизу экрана ─────

func _skill_bar_list() -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	var t := _tree()
	for s: SkillDef in _skills_all():
		if s.action != 0 and (_sk(s.id) > 0 or (CFG.skill_bar_locked and t != null and t.skills.has(s))):
			out.append(s)
	return out

func _skill_bar_update() -> void:
	if hud_layer == null:
		return
	if _skill_bar == null:
		_skill_bar = Control.new()
		_skill_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_skill_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_skill_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
		_skill_bar.draw.connect(_skill_bar_draw)
		hud_layer.add_child(_skill_bar)
	_skill_bar.queue_redraw()

func _skill_bar_draw() -> void:
	if scr != "play" or not CFG.skill_bar or not _skills_on() or (big_map and CFG.map_hide_hud):
		return
	var vs := _skill_bar.size
	var sz := CFG.skill_bar_size
	var x := vs.x * 0.5 + (27.0 * HOTBAR if CFG.show_hotbar else 0.0) + CFG.skill_bar_offset.x
	var y := vs.y - 18.0 - sz + CFG.skill_bar_offset.y
	var font := _skill_bar.get_theme_default_font()
	var fs := Game.ui_px(12)
	for s: SkillDef in _skill_bar_list():
		var r := Rect2(x, y, sz, sz)
		x += sz + 4.0
		var known := _sk(s.id) > 0
		var f := _skill_eff(s, maxi(1, _sk(s.id)))
		var cd := float(skill_cd.get(s.id, 0.0))
		var poor := mana < float(f["mana"]) or (float(f["stamina"]) > 0.0 and stamina < float(f["stamina"]) * _pd().skill_min_stamina)
		_skill_bar.draw_rect(r, Color(0, 0, 0, 0.45))
		var tex := _skill_tex(s)
		var mod := Color(0.35, 0.35, 0.4, 0.7) if not known else (Color(0.5, 0.55, 0.9) if poor else Color.WHITE)
		if tex != null:
			_skill_bar.draw_texture_rect(tex, r.grow(-3.0), false, mod)
		else:
			_skill_bar.draw_string(font, r.position + Vector2(0, sz * 0.65), s.name.left(2), HORIZONTAL_ALIGNMENT_CENTER, sz, Game.ui_px(18), mod)
		if cd > 0.0:
			# перезарядка: тень уходит вниз
			var k := clampf(cd / maxf(0.1, float(f["cd"])), 0.0, 1.0)
			_skill_bar.draw_rect(Rect2(r.position + Vector2(0, sz * (1.0 - k)), Vector2(sz, sz * k)), Color(0, 0, 0, 0.65))
			_bar_text(font, r, "%d" % int(ceilf(cd)), Game.ui_px(18), sz * 0.66)
		var on: Array = skill_on.get(s.id, [])
		_skill_bar.draw_rect(r, Color(1.0, 0.8, 0.35) if not on.is_empty() else Color(1, 1, 1, 0.45), false, 1.0)
		if not on.is_empty():   # действует: полоска, сколько осталось
			_skill_bar.draw_rect(Rect2(r.position + Vector2(0, -5), Vector2(sz * clampf(float(on[0]) / maxf(0.1, float(on[1])), 0.0, 1.0), 3)), Color(1.0, 0.8, 0.35))
		if not known:
			_bar_text(font, r, "ур.%d" % s.need_level if level < s.need_level else ("K" if _skill_lock(s) == "" else ""), fs, sz * 0.62)
		_skill_bar.draw_string_outline(font, r.position + Vector2(4, fs), _skill_lbl(s), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.9))
		_skill_bar.draw_string(font, r.position + Vector2(4, fs), _skill_lbl(s), HORIZONTAL_ALIGNMENT_LEFT, -1, fs)

func _bar_text(font: Font, r: Rect2, t: String, fs: int, dy: float) -> void:
	var p := r.position + Vector2(0, dy)
	_skill_bar.draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, 5, Color(0, 0, 0, 0.9))
	_skill_bar.draw_string(font, p, t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs)
