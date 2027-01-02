extends "res://scripts/dungeon/12b2_climate.gd"
# ГЛУБИНЫ · НОЧЬ: палатка и сон, костёр (круг огня, отдых, отвар), ночные монстры
# Настройки: палатка и костёр — config/camp.tres (CampDef), кто выходит ночью — config/night_mobs/*.tres (NightMobDef),
# сами монстры — config/enemies, повадки — scripts/enemy_brains/night_*.gd. Тени-двойники — 12b_world.gd, world.tres «Ночные тени».

const CAMP_FILE := "res://config/camp.tres"
const NIGHT_DIR := "res://config/night_mobs/"

var _camp_d: CampDef
var tent_at: Array = []       # палатка: [x, y, z, поворот, спала ли в ней]; пусто — свёрнута
var tent_node: Node3D
var brew_t := 0.0             # сколько секунд ещё греет отвар
var _ambushed := false        # этой ночью уже будили
var _dark_t := 0.0            # сколько секунд темно
var _beast_t := {}            # файл ночного монстра → через сколько секунд может прийти следующий
var _fires: Array = []        # огни рядом: [точка, радиус круга]
var _fires_t := 0.0

func _camp() -> CampDef:
	if _camp_d == null:
		_camp_d = load(CAMP_FILE) as CampDef if ResourceLoader.exists(CAMP_FILE) else CampDef.new()
	return _camp_d

func _night_defs() -> Array[NightMobDef]:
	var out: Array[NightMobDef] = []
	for r: Resource in _dir_res(NIGHT_DIR):
		if r is NightMobDef and (r as NightMobDef).enabled and Game.enemy_defs.has((r as NightMobDef).enemy):
			out.append(r)
	return out

# ───── СОХРАНЕНИЕ ─────

func _night_save(h: Dictionary) -> void:
	h["tent"] = tent_at.duplicate()
	h["brew"] = brew_t

func _night_load(h: Dictionary) -> void:
	tent_at = (h.get("tent", []) as Array).duplicate()
	brew_t = float(h.get("brew", 0.0))
	_ambushed = false

# мир построен заново
func _respawn_lights() -> void:
	super()
	_fires_t = 0.0
	tent_node = null   # ставит её 12x2_tent.gd, когда мир построен до конца

# ───── ПАЛАТКА ─────

func _tent_pos() -> Vector3:
	return Vector3(float(tent_at[0]), float(tent_at[1]), float(tent_at[2]))

# лечь можно ночью, а днём — если разрешено или время остановлено: ждать ночи тогда бесполезно
func _sleep_ok() -> bool:
	return _is_night() or _camp().tent_day or _time_held() or _rain_nap()

# днём в дождь ложатся, только чтобы его переждать
func _rain_nap() -> bool:
	return _camp().sleep_rain and not _is_night() and not _camp().tent_day and not _time_held() and _rain_now()

func _rain_now() -> bool:
	return _wx_active() and _wx_cur != null and _wx_cur.rain > 0.0

func _sleep_word() -> String:
	return "Переждать дождь" if _rain_nap() else "Спать до утра"

# сколько секунд обычной игры в этой доле суток (day_time от a вперёд на left)
func _day_secs(a: float, left: float) -> float:
	var dc := _cycle()
	var light := clampf(dc.dusk - dc.dawn, 0.05, 0.95)
	var out := 0.0
	for i in 200:
		var t := fmod(a + left * (float(i) + 0.5) / 200.0, 1.0)
		out += left / 200.0 * (dc.night_minutes * 60.0 / (1.0 - light) if t < dc.dawn or t > dc.dusk else dc.day_minutes * 60.0 / light)
	return out

# пока спали, погода шла своим чередом. dry — проснуться уже без дождя
func _sleep_weather(secs: float, dry: bool) -> void:
	if not _wx_active() or _wx_cur == null:
		return
	if not dry and secs < _wx_t:
		_wx_t -= secs
		return
	var defs := _wx_defs().filter(func(w: WeatherDef) -> bool: return w != _wx_cur and w.weight > 0.0 and (not dry or w.rain <= 0.0))
	if defs.is_empty():
		return
	var r: float = randf() * defs.reduce(func(s: float, w: WeatherDef) -> float: return s + w.weight, 0.0)
	var next: WeatherDef = defs[-1]
	for w: WeatherDef in defs:
		r -= w.weight
		if r <= 0.0:
			next = w
			break
	_wx_set(next, true)

func _time_held() -> bool:
	return _cycle().hold_time or time_frozen

func _rl_buildings_real() -> bool:
	return rl_kit != null and _rl_buildings_on()

func _tent_text() -> String:
	var cd := _camp()
	if _time_held():
		return "[E] Отдохнуть  ·  [%s] Свернуть" % CFG.key_tent
	if _sleep_ok():
		return "[E] " + _sleep_word() + ("" if _rain_nap() or _fire_by(_tent_pos(), cd.ambush_fire) or cd.ambush <= 0.0 else "  ·  огня рядом нет")
	return "Спать ещё рано  ·  [%s] Свернуть" % CFG.key_tent

func _tent_use() -> void:
	var cd := _camp()
	if not _sleep_ok():
		_say("Ещё светло. Палатка ждёт ночи%s" % (" или дождя" if cd.sleep_rain and _wx_active() else ""), 2.0)
		return
	for e: Dictionary in enemies:
		if is_instance_valid(e["node"]) and float(e["hp"]) > 0.0 and (e["node"] as Node3D).global_position.distance_to(player.global_position) < cd.tent_enemy_dist:
			_say("Рядом кто-то есть, не до сна", 2.0)
			return
	sitting = false
	player.velocity = Vector3.ZERO
	Audio.play("tent", player.global_position)
	var mm := Input.mouse_mode
	_set_scr("sleep")
	Input.mouse_mode = mm
	if cave_fade != null:
		cave_fade.color = Color(0, 0, 0, 0)
	var tw := create_tween()
	if cave_fade != null:
		tw.tween_property(cave_fade, "color:a", 1.0, cd.tent_fade)
	tw.tween_callback(_sleep_pass)
	tw.tween_interval(0.7)
	tw.tween_callback(_sleep_end)

var _napped := false   # днём пережидали дождь, а не спали до утра
var _woke := {}   # чем кончился сон: {} — утро, иначе ночной монстр, который разбудил

func _sleep_pass() -> void:
	var cd := _camp()
	var dc := _cycle()
	_woke = {}
	var held := _time_held()   # время стоит: силы вернутся, а час останется прежним
	_napped = _rain_nap()
	var left := 0.0 if held else fposmod(dc.day_start - day_time, 1.0)
	if _napped:   # ровно столько, сколько ему ещё идти
		left = minf(_wx_t / maxf(1.0, _day_secs(day_time, 0.01) / 0.01), maxf(0.0, dc.dusk - day_time))
	var full := 1.0
	if not held and _is_night() and not _ambushed and not _fire_by(_tent_pos(), cd.ambush_fire) and randf() < cd.ambush:
		var to_dawn := fposmod(dc.dawn - day_time, 1.0)
		var nd := _beast_pick(_cell_of(_tent_pos()), true)
		if nd != null and to_dawn > 0.03:
			var e := _beast_spawn(nd, _tent_pos(), Vector2(cd.ambush_dist, cd.ambush_dist + 3.0))
			if not e.is_empty():
				_woke = e
				_ambushed = true
				var k := randf_range(0.25, 0.6)
				full = to_dawn * k / maxf(0.01, left)
				left = to_dawn * k
	_sleep_weather(_day_secs(day_time, left), _napped)
	day_time = fmod(day_time + left, 1.0)
	_dn_t = 0.0
	brew_t = 0.0 if _woke.is_empty() else brew_t
	need_rest = minf(100.0, need_rest + 100.0 * full)
	need_warm = minf(100.0, need_warm + 100.0 * full)
	need_cool = 100.0
	_needs_shown = "-"
	player_hp = minf(max_hp, player_hp + max_hp * cd.tent_heal * full)
	mana = max_mana
	stamina = MAX_STAMINA
	if not tent_at.is_empty():
		tent_at[4] = true
		set("_shelter_last", -1)   # очнётся здесь, а не в приюте, где спал раньше (12i_shelters.gd)

func _sleep_end() -> void:
	if scr != "sleep":
		return
	_set_scr("play")
	if _woke.is_empty():
		_title("Дождь прошёл" if _napped else ("Отдых" if _time_held() else "Утро"), 2.5)
	else:
		_title(_camp().ambush_text, 3.0)
		shake = maxf(shake, 0.2)
	_hero_save()

# погибла: очнуться у палатки, в которой спала (config/camp.tres → tent_respawn). true — перенесли
func _tent_wake() -> bool:
	if not _camp().tent_respawn or tent_at.size() < 5 or not bool(tent_at[4]) or not is_instance_valid(tent_node):
		return false
	var p := _tent_wake_at()
	player.global_position = p
	player.velocity = Vector3.ZERO
	return true

# где герой просыпается → 12x2_tent.gd
func _tent_wake_at() -> Vector3:
	return _tent_pos() + Vector3(0, 1.0, 0)

# ───── КОСТЁР: ОТДЫХ И ОТВАР ─────

func _campfire_text() -> String:
	if not sitting:
		return "[E] Присесть к огню"
	var b := _brew_pick()
	return "[E] Встать" if b.is_empty() else "[E] Заварить отвар: %s" % ", ".join(b.map(func(id: String) -> String: return _mat_title(id).to_lower()))

# что пойдёт в отвар: разные травы по одной, не хватает — повторы. Пусто — варить не из чего или ещё греет прошлый
func _brew_pick() -> Array:
	var cd := _camp()
	if not cd.brew_on or brew_t > 60.0:
		return []
	var out: Array = []
	var left := {}
	for id: String in cd.brew_from:
		left[id] = _mat_count(id)
	var went := true
	while out.size() < cd.brew_need and went:
		went = false
		for id: String in cd.brew_from:
			if out.size() < cd.brew_need and int(left[id]) > 0:
				left[id] = int(left[id]) - 1
				out.append(id)
				went = true
	return out if out.size() >= cd.brew_need else []

func _campfire_rest() -> void:
	if not sitting:
		_sit_toggle()
		return
	var b := _brew_pick()
	if b.is_empty():
		_sit_toggle()
		return
	_brew_do()

func _brew_do() -> void:
	for id: String in _brew_pick():
		_mat_take(id, 1)
	brew_t = _camp().brew_minutes * 60.0
	need_warm = 100.0
	_burst(player.global_position + Vector3(0, 0.3, 0), Color(1.0, 0.85, 0.6), 10, 1.2)
	Audio.play("potion", player.global_position)
	_say("Горячий отвар. Холод отступает надолго", 3.0, Color(1.0, 0.85, 0.65))
	_recalc()

func _climate_cold(night_rate: float, cloth: int, dt: float) -> float:
	var r := super(night_rate, cloth, dt)
	return minf(r, 0.0) if brew_t > 0.0 else r

func _climate_items(items: Array) -> void:
	super(items)
	if brew_t > 0.0:
		items.append({"text": "Отвар греет", "frac": brew_t / maxf(1.0, _camp().brew_minutes * 60.0), "col": Color(1.0, 0.72, 0.42)})

func _chill_hero(amount: float) -> float:
	if brew_t > 0.0 or not _wdef().needs_enabled:
		return 100.0 if brew_t > 0.0 else 0.0   # без холода в настройках сразу нападает
	need_warm = maxf(0.0, need_warm - amount)
	return need_warm

# ───── ОГНИ И КРУГ ОГНЯ ─────

func _fires_tick(delta: float) -> void:
	_fires_t -= delta
	if _fires_t > 0.0:
		return
	_fires_t = 0.5
	_fires.clear()
	var cd := _camp()
	var pp := player.global_position
	for it: Dictionary in interacts:
		if String(it["kind"]) == "campfire" and (it["pos"] as Vector3).distance_squared_to(pp) < 6400.0:
			_fires.append([it["pos"], cd.fire_safe])
	for pl: Array in placed_lights:
		var p := Vector3(float(pl[1]), float(pl[2]), float(pl[3]))
		if String(pl[0]) == "torch" and p.distance_squared_to(pp) < 6400.0:
			_fires.append([p, cd.torch_safe])

# горит ли костёр ближе r от точки
func _fire_by(p: Vector3, r: float) -> bool:
	for it: Dictionary in interacts:
		if String(it["kind"]) == "campfire" and (it["pos"] as Vector3).distance_to(p) < r:
			return true
	return false

# внутри ли точка круга огня (add — запас, м)
func _in_firelight(p: Vector3, add := 0.0) -> bool:
	for f: Array in _fires:
		if float(f[1]) > 0.0 and Vector2(p.x - (f[0] as Vector3).x, p.z - (f[0] as Vector3).z).length() < float(f[1]) + add:
			return true
	return false

const EDGE_IN := 0.6   # м: насколько можно оказаться внутри круга, прежде чем отходить

# (так же ходят дневные слизни, 12z2_day_slimes.gd)
# шаг ночной твари: в круг огня и в деревню не заходит — обходит по краю; копатель не выходит со своей земли
func _night_step(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	var len := Vector2(mv.x, mv.z).length()
	if len < 0.00001:
		return mv
	for f: Array in _fires:
		mv = _keep_out(e, pos, mv, len, f[0], float(f[1]))
	var vr := float(_wdef().village_radius) * 2.0 * CELL + 6.0
	mv = _keep_out(e, pos, mv, len, _cc(village_cell), vr)
	for vz: Dictionary in surf_villages:
		mv = _keep_out(e, pos, mv, len, _cc(vz["cell"]), vr)
	if e.has("keep_biome"):
		var c := _cell_of(pos + mv.normalized() * 1.0)
		if not _inb(c.x, c.y) or _surf_biome_at(c) != _surf_biome_at(_cell_of(e["born"] if e.has("born") else e["home"])):
			return Vector3.ZERO
	return mv

# край круга: сторона обхода держится несколько секунд. Раньше её выбирали каждый кадр заново, шаг внутрь
# сменялся шагом наружу, и у костра твари дёргались на месте. Цель внутри круга — постоит, посмотрит и пройдётся вдоль края
func _keep_out(e: Dictionary, pos: Vector3, mv: Vector3, len: float, at: Vector3, r: float) -> Vector3:
	var out := Vector3(pos.x - at.x, 0, pos.z - at.z)
	var d := out.length()
	if r <= 0.0 or d > r + len + 0.5:
		return mv
	out = out / d if d > 0.01 else Vector3.RIGHT
	if d < r - EDGE_IN:
		e["edge_out"] = at
	elif d >= r and e.has("edge_out") and (e["edge_out"] as Vector3).distance_squared_to(at) < 0.01:
		e.erase("edge_out")
	if e.has("edge_out") and (e["edge_out"] as Vector3).distance_squared_to(at) < 0.01:
		return out * len   # огонь зажгли прямо под ним — пятится до самого края
	var into := -mv.dot(out)
	var along := out.cross(Vector3.UP)
	if bool(e.get("nudged", false)):   # подвинул сосед, сам он никуда не шёл: не бодается с ним, а отходит в ту же сторону
		var nk := mv.dot(along)
		if nk * float(e.get("edge_k", 0.0)) < 0.0:
			e["edge_k"] = signf(nk) * 0.6
			e["edge_t"] = _t + randf_range(1.0, 2.0)
		return mv + out * into if into > 0.0 and d - into <= r else mv
	if into <= 0.0 or d - into > r:
		return mv
	var side := mv + out * into
	if _t > float(e.get("edge_t", -1.0)):
		var k := side.dot(along) / len
		if absf(k) > 0.45:   # цель дальше по краю: идёт к ней
			e["edge_k"] = signf(k)
			e["edge_t"] = _t + randf_range(0.8, 1.6)
		elif float(e.get("edge_k", 0.0)) != 0.0:
			e["edge_k"] = 0.0
			e["edge_t"] = _t + randf_range(1.2, 3.5)
		else:
			e["edge_k"] = 0.6 if randf() < 0.5 else -0.6
			e["edge_t"] = _t + randf_range(1.0, 2.5)
	return along * len * float(e["edge_k"])

# ───── ЧТО СЛЫШНО И ВИДНО ─────

func _hero_noise() -> float:
	if driving:
		var cr: Variant = get("car")
		return 2.0 if cr is RigidBody3D and (cr as RigidBody3D).linear_velocity.length() > 1.0 else 0.8
	if swing_t > 0.0:
		return 1.4
	var v := Vector2(player.velocity.x, player.velocity.z).length() / maxf(0.1, float(CFG.move_speed))
	if v < 0.1 or sitting:
		return 0.0
	if riding and not player.is_on_floor():
		return 0.3   # птица летит тихо
	if sneaking:
		return 0.35 * CFG.sneak_noise
	return 0.6 * v if v < 1.15 else 1.2 * minf(v / 1.35, 1.5)

func _night_seen_k(e: Dictionary) -> float:
	if e.has("ears"):
		return _hero_noise() + 0.05
	if e.has("beast") or not surface or not _is_night():
		return 1.0
	var cd := _camp()
	var lit: bool = _in_firelight(player.global_position, 1.0) or (driving and get("_car_lamps") == true)
	return cd.lit_sight if lit else cd.dark_sight

# ───── НОЧНЫЕ МОНСТРЫ ─────

# врагу с глазами-огоньками (EnemyDef → eyes_glow) — сами огоньки
func _spawn_enemy(pos: Vector3, kind: String, lvl := 0) -> Dictionary:
	var e := super(pos, kind, lvl)
	var ed: EnemyDef = Game.enemy_defs.get(kind)
	if ed != null and ed.eyes_glow > 0.0 and e.has("m3d_h"):
		_beast_eyes(e, ed)
	if ed != null and ed.model3d == 9 and ed.model_height > 0.0 and ed.eyes_glow >= 0.0 and ed.brain != null:
		e["h"] = ed.model_height   # попадания — по росту модели
	return e

var _eye_mats := {}
const EYES_SHADER := "shader_type spatial;\nrender_mode unshaded, fog_disabled, shadows_disabled;\nuniform vec3 col : source_color;\nuniform float k = 1.0;\nvoid fragment() { ALBEDO = col * k; }\n"

func _beast_eyes(e: Dictionary, ed: EnemyDef) -> void:
	var H := ed.model_height if ed.model_height > 0.0 else float(e["h"])
	var key := "%s|%.2f" % [ed.model_eyes.to_html(), ed.eyes_glow]
	if not _eye_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = ShaderWarm.shader("eyes", EYES_SHADER)
		m.set_shader_parameter("col", ed.model_eyes)
		m.set_shader_parameter("k", ed.eyes_glow)
		_eye_mats[key] = m
	var hold: Node3D = e["m3d_h"]
	for p: MobPartDef in ed.model_parts:
		if p == null or p.color != 3:
			continue
		for sx: float in ([1.0, -1.0] if p.mirror else [1.0]):
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = maxf(p.size.x, p.size.y) * H * 0.5
			sm.height = p.size.y * H
			sm.radial_segments = 8
			sm.rings = 4
			mi.mesh = sm
			mi.material_override = _eye_mats[key]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = p.pos * Vector3(sx, 1, 1) * H + Vector3(0, 0, p.size.z * H * 0.3)
			mi.set_meta("eye", true)
			mi.visible = float(e.get("sunk", 0.0)) <= 0.0   # врытый в снег глазами не светит
			hold.add_child(mi)

# спрятать под землю / показать
func _beast_show(e: Dictionary, on: bool) -> void:
	if e.has("m3d_h") and is_instance_valid(e["m3d_h"]):
		(e["m3d_h"] as Node3D).visible = on

func _night_tick(delta: float) -> void:
	_fires_tick(delta)
	brew_t = maxf(0.0, brew_t - delta)
	if brew_t > 0.0:
		stamina = minf(MAX_STAMINA, stamina + _camp().brew_stamina * delta)
	if sitting and _in_firelight(player.global_position):
		player_hp = minf(max_hp, player_hp + max_hp * _camp().fire_heal * delta)
	var night := surface and _is_night()
	super(delta)
	if not night:
		_dark_t = 0.0
		_ambushed = false
		_beast_t.clear()
		return
	_dark_t += delta
	_beasts_tick(delta)

func _beasts_tick(delta: float) -> void:
	var pp := player.global_position
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		if not e.has("beast") or not is_instance_valid(e["node"]):
			continue
		var en: Node3D = e["node"]
		var nd: NightMobDef = e["beast"]
		var d := en.global_position.distance_to(pp)
		if bool(e.get("gone", false)) or d > 75.0 or not nd.enabled:
			# ушёл в темноту или отстал: придёт с другой стороны. Галочку сняли — не вернётся
			_burst(en.global_position + Vector3(0, 1.0, 0), Color(0.05, 0.05, 0.08), 12, 1.5)
			en.queue_free()
			enemies.remove_at(i)
			_beast_t[nd] = nd.every * 0.6
			continue
		if nd.sound != "":
			e["snd_t"] = float(e.get("snd_t", randf_range(0.5, 3.0))) - delta
			if float(e["snd_t"]) <= 0.0:
				e["snd_t"] = randf_range(nd.sound_every.x, nd.sound_every.y)
				Audio.play(nd.sound, en.global_position + Vector3(0, float(e["h"]) * 0.7, 0), nd.sound_volume)
		if e.has("ears") and not bool(e["aggro"]):
			var n := _hero_noise()
			if n > 0.25 and d < float(e["sight"]) * n:
				e["aggro"] = true   # слышит и за спиной, и за камнем
			# услышал издалека, но не понял что — идёт проверить
			elif n > 0.25 and d < float(e["sight"]) * n * 1.4:
				e["home"] = Vector3(pp.x, en.global_position.y, pp.z)
				if randf() < delta:
					e["wander_t"] = 0.0
		elif nd.stalk and not sneaking and not timed.has("invis") and not (CFG.test_on and CFG.god_unseen) and not bool(e["aggro"]):
			# чует героя: бредёт в его сторону, пока не увидит. Крадёшься — идёт туда, где чуял в последний раз
			e["home"] = Vector3(pp.x, en.global_position.y, pp.z)
			e["wander"] = e["home"]
			e["wander_t"] = 1.0
			# упёрся в скалу и не приближается — уходит, придёт с другой стороны
			e["far_t"] = float(e.get("far_t", 0.0)) + delta
			if float(e["far_t"]) > 6.0:
				e["far_t"] = 0.0
				if d > float(e.get("far_d", 999.0)) - 1.0 and not _in_firelight(pp, 3.0) and not (cam != null and cam.is_position_in_frustum(en.global_position) and _los(en.global_position + Vector3(0, 1, 0), pp)):
					e["gone"] = true
				e["far_d"] = d
			# днём враг не замечает того, кто подошёл со спины; ночной охотник замечает и так
			if float(e["think"]) <= 0.1 and d < float(e["sight"]) and _los(en.global_position + Vector3(0, 1, 0), pp):
				e["aggro"] = true
	_beast_think -= delta
	if _beast_think > 0.0:
		return
	_beast_think = 1.0
	for k: Variant in _beast_t.keys():
		_beast_t[k] = float(_beast_t[k]) - 1.0
	if _indoors(pp):
		return
	var nd2 := _beast_pick(_cell_of(pp), false)
	if nd2 != null:
		_beast_spawn(nd2, pp, nd2.dist)
		_beast_t[nd2] = nd2.every   # не нашлось места — тоже не спешим

var _beast_think := 0.0

# кто мог бы прийти сюда сейчас; any — не глядя на очередь (будит у палатки)
func _beast_pick(c: Vector2i, any: bool) -> NightMobDef:
	var here := _surf_biome_at(c)
	var bid := here.id if here != null else ""
	# в пятне и там, где у земли сейчас чужой биом, её имя не считается: чудища ходят по биому
	var zl := _land_at(c)
	var land := "" if zl == null or zl.biome != here else _land_name(zl)
	var pool: Array = []
	var sum := 0.0
	for nd: NightMobDef in _night_defs():
		if not nd.biomes.is_empty() and not nd.biomes.has(bid) and (land == "" or not nd.biomes.has(land)):
			continue
		if _village_near(c, float(nd.from_village)):
			continue
		if not any:
			if _dark_t < nd.first or float(_beast_t.get(nd, 0.0)) > 0.0:
				continue
			if enemies.filter(func(e: Dictionary) -> bool: return e.get("beast") == nd).size() >= nd.max_alive:
				continue
		if nd.weight > 0.0:
			pool.append(nd)
			sum += nd.weight
	var r := randf() * sum
	for nd: NightMobDef in pool:
		r -= nd.weight
		if r <= 0.0:
			return nd
	return null

# незаметно перебраться за спину героя, на r м: когда дорогу перегородила скала. false — встать негде
func _beast_slip(e: Dictionary, r: float) -> bool:
	var pp := player.global_position
	var back := Vector3(cam.global_basis.z.x, 0, cam.global_basis.z.z).normalized() if cam != null else Vector3.BACK
	for tr in 12:
		var sp := pp + back.rotated(Vector3.UP, randf_range(-1.1, 1.1)) * r * randf_range(0.9, 1.2)
		var c := _cell_of(sp)
		if not _inb(c.x, c.y) or not _walk(c) or not _reach(c) or pool_map[_idx(c.x, c.y)] == 1 or surf_props.has(c):
			continue
		sp.y = _surf_h(sp)
		if absf(sp.y - pp.y) > 3.0 or _in_firelight(sp, 0.5) or not _free_at(sp, float(e["rad"])):
			continue
		(e["node"] as Node3D).global_position = Vector3(sp.x, sp.y + float(e["y"]), sp.z)
		e["gy"] = sp.y
		return true
	return false

# короткое имя земли — из имени файла: 01_home.tres → home
func _land_name(z: ZoneDef) -> String:
	return z.resource_path.get_file().get_basename().lstrip("0123456789_") if z != null else ""

func _village_near(c: Vector2i, cells: float) -> bool:
	if Vector2(c - village_cell).length() < maxf(cells, hill_r):
		return true
	for vz: Dictionary in surf_villages:
		if Vector2(c - (vz["cell"] as Vector2i)).length() < cells:
			return true
	return false

func _beast_spawn(nd: NightMobDef, at: Vector3, dist: Vector2) -> Dictionary:
	var here := _surf_biome_at(_cell_of(at))
	for tr in 24:
		var a := randf() * TAU
		var sp := at + Vector3(cos(a), 0, sin(a)) * randf_range(dist.x, maxf(dist.x, dist.y))
		var c := _cell_of(sp)
		if not _inb(c.x, c.y) or not _walk(c) or pool_map[_idx(c.x, c.y)] == 1 or not _reach(c) or surf_props.has(c):
			continue
		if _surf_biome_at(c) != here and not nd.anywhere or _in_firelight(sp, 2.0) or _village_near(c, float(nd.from_village)):
			continue
		# не на глазах: в кадре появляется, только если другого места нет
		if tr < 16 and cam != null and cam.is_position_in_frustum(sp + Vector3(0, 1.0, 0)):
			continue
		sp.y = _surf_h(sp)
		var fl0 := floor_level
		floor_level = _land_level(c) + nd.level_add
		var e := _spawn_enemy(sp, nd.enemy)
		floor_level = fl0
		if e.is_empty():
			return {}
		e["night"] = true   # на рассвете исчезает
		e["beast"] = nd
		e["born"] = sp
		if not e.has("leash"):
			e["leash"] = maxf(CFG.aggro_leash, float(e["sight"]) * 1.3)   # заметил издалека — издалека и гонится
		if not nd.show_name:
			e["hush"] = true
		return e
	return {}

# ───── РИСУНОК ЗАРАНЕЕ (scripts/common/shader_warm.gd) ─────
# всё, что появляется в мире не сразу: [материал или файл шейдера, сетка (пусто — как у кубических моделей)]
func _fx_list() -> Array:
	var quad := QuadMesh.new()
	var ball := SphereMesh.new()
	var leaves := LeafFall.new()   # листопад: сами частицы, у них ещё и своё движение
	leaves.emitting = true
	var out := [[leaves]]
	for it: Array in [["cue", CUE_SHADER, quad], ["eyes", EYES_SHADER, ball], ["stars", STARS_SHADER, ball]]:
		var m := ShaderMaterial.new()
		m.shader = ShaderWarm.shader(it[0], it[1])
		out.append([m, it[2]])
	var glow := StandardMaterial3D.new()   # светящиеся части существ и факелов
	glow.emission_enabled = true
	glow.emission = Color.WHITE
	out.append([glow, ball])
	out.append([_glow_mat(), null])   # свет заряженного оружия
	for alpha: bool in [false, true]:
		for lit: bool in [true, false]:
			out.append([_mob_mat(lit, alpha), null])
	for f: String in ["cave_rock", "cave_liquid", "flame_friend", "castle", "castle_glass", "castle_cloth", "great_tree", "chapel_stone", "chapel_window", "chapel_beam", "watch_cone", "chain_link", "ice", "ice_block", "rope", "oil_life", "dread_stalk", "night_beast", "tear_eye", "vein_crack", "old_yard", "anime_toon", "anime_line", "anime_mob", "anime_mob_fade"]:
		out.append(["res://shaders/%s.gdshader" % f, null])
	if AnimeBody.conf().mobs or AnimeBody.conf().friends:
		for f: String in ["beast", "beast_fade"]:
			out.append(["res://shaders/%s.gdshader" % f, quad])
	for f: String in ["campfire", "campfire_smoke", "oil_fire", "oil_lake", "aurora", "keep_beam", "night_root", "keep_spark", "mirage", "smog", "rainbow", "sun_beams", "angel", "rye", "dread_ash", "dread_storm", "ground_mark", "water_shell", "storm_shell", "rain_drop", "cliff_glint", "cliff_grass", "find_glint"]:
		out.append(["res://shaders/%s.gdshader" % f, quad])
	if Vanish.on():      # пыль и то, что тает: чурбаки, обломки, срубленные деревья
		out.append([_dust_mat(), quad])
		if AnimeBuild.on():
			out.append([HomeLook.mat(), LogMesh.chunk_smooth(0.3, LogMesh.cols(Color(0.4, 0.3, 0.2), Color(0.8, 0.6, 0.4), Color(0.3, 0.5, 0.2))), 0.5])
		var bit := DeadTowerMesh.new()
		bit.box(Transform3D(), Vector3.ONE * 0.1, Color.GRAY, 0.0)
		out.append(["res://shaders/old_yard.gdshader", bit.done(), 0.5])
		for m: ShaderMaterial in _fairy_mats():
			out.append([m, FairyMesh.scrap(m.shader.resource_path.contains("wood")), 0.5])
	for m: ShaderMaterial in _fairy_mats():   # сказочные деревья: у их сеток свой набор данных
		out.append([m, FairyMesh.scrap(m.shader.resource_path.contains("wood"))])
	return out
