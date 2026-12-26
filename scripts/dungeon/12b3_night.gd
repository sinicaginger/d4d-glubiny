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
var _tent_lamp: OmniLight3D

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

# мир построен заново: палатка стоит, где стояла
func _respawn_lights() -> void:
	super()
	_fires_t = 0.0
	tent_node = null
	if not tent_at.is_empty():
		_tent_show()

# ───── ПАЛАТКА ─────

func _tent_pos() -> Vector3:
	return Vector3(float(tent_at[0]), float(tent_at[1]), float(tent_at[2]))

# клавиша key_tent: рядом со своей палаткой — свернуть, иначе — поставить перед собой
func _tent_key() -> void:
	var cd := _camp()
	if not cd.tent_on:
		return
	if not surface:
		_say("Под землёй палатку не поставить", 1.5)
		return
	if riding or climbing or wall_on or swimming or not player.is_on_floor():
		return
	var near := not tent_at.is_empty() and _tent_pos().distance_to(player.global_position) < 5.0
	if near:
		_tent_remove()
		_log("Палатка свёрнута", Color(1.0, 0.85, 0.6))
		_hero_save()
		return
	if not tent_at.is_empty() and not cd.tent_anywhere:
		_say("Палатка осталась на прошлой стоянке, она отмечена на карте", 2.5)
		return
	var fw := _look_flat()
	var p := player.global_position + fw * (2.6 * cd.tent_size)
	p.y = _surf_h(p)
	var bad := _tent_bad(p, fw)
	if bad != "":
		_say(bad, 1.8)
		return
	_tent_remove()
	# вход — к герою
	tent_at = [p.x, p.y, p.z, atan2(-fw.x, -fw.z), false]
	_tent_show()
	_burst(p + Vector3(0, 0.3, 0), Color(0.7, 0.62, 0.45), 10, 2.0)
	Audio.play("tent", p)
	_log("Палатка поставлена", Color(1.0, 0.85, 0.6))
	_hero_save()

# почему здесь не поставить; "" — можно
func _tent_bad(p: Vector3, fw: Vector3) -> String:
	var cd := _camp()
	var c := _cell_of(p)
	if not _inb(c.x, c.y) or not _walk(c) or _in_water(c) or pool_map[_idx(c.x, c.y)] == 1:
		return "Здесь палатку не поставить"
	if _indoors(p) or _indoors(player.global_position):
		return "Под крышей палатка ни к чему"
	var rt := fw.cross(Vector3.UP)
	var lo := INF
	var hi := -INF
	for q: Vector2 in [Vector2(-1.2, -1.2), Vector2(1.2, -1.2), Vector2(-1.2, 1.2), Vector2(1.2, 1.2), Vector2.ZERO]:
		var w := p + (rt * q.x + fw * q.y) * cd.tent_size
		var y := _surf_h(w)
		lo = minf(lo, y)
		hi = maxf(hi, y)
		if surf_props.has(_cell_of(w)):
			return "Тут тесно, что-то мешает"
	if absf(p.y - (player.global_position.y - 0.9)) > 1.6:
		return "Здесь палатку не поставить"
	if hi - lo > cd.tent_slope * cd.tent_size:
		return "Слишком круто, нужно место поровнее"
	return ""

func _tent_remove() -> void:
	interacts = interacts.filter(func(it: Dictionary) -> bool: return String(it["kind"]) != "tent")
	if is_instance_valid(tent_node):
		tent_node.queue_free()
	tent_node = null
	_tent_lamp = null
	tent_at = []

func _tent_show() -> void:
	var cd := _camp()
	var p := _tent_pos()
	var s := cd.tent_size
	var root := StaticBody3D.new()
	root.name = "Tent"
	world_root.add_child(root)
	tent_node = root
	# по склону: пол ложится на землю
	var f := Vector3(sin(float(tent_at[3])), 0, cos(float(tent_at[3])))
	var r := Vector3.UP.cross(f)
	var a := p + f * s
	var b := p - f * s
	var c := p + r * s
	var d := p - r * s
	var up := (Vector3(a.x, _surf_h(a), a.z) - Vector3(b.x, _surf_h(b), b.z)).cross(Vector3(c.x, _surf_h(c), c.z) - Vector3(d.x, _surf_h(d), d.z)).normalized()
	if up.y < 0.0:
		up = -up
	r = up.cross(f).normalized()
	root.global_transform = Transform3D(Basis(r, up, r.cross(up)), p)
	if cd.tent_scene != null:
		var own := cd.tent_scene.instantiate() as Node3D
		own.scale = Vector3.ONE * s
		root.add_child(own)
	else:
		root.add_child(_tent_model(cd))
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = PackedVector3Array([Vector3(-1.2, 0, -1.3) * s, Vector3(1.2, 0, -1.3) * s, Vector3(-1.2, 0, 1.0) * s, Vector3(1.2, 0, 1.0) * s, Vector3(0, 1.55, -1.3) * s, Vector3(0, 1.55, 1.0) * s])
	cs.shape = sh
	root.add_child(cs)
	if cd.lamp > 0.0:
		_tent_lamp = OmniLight3D.new()
		_tent_lamp.light_color = cd.lamp_color
		_tent_lamp.omni_range = 5.0 * s
		_tent_lamp.position = Vector3(0.0, 0.9, 0.55) * s
		_tent_lamp.light_energy = 0.0
		root.add_child(_tent_lamp)
	interacts.append({"kind": "tent", "pos": root.global_position + root.global_basis.z * (1.5 * s) + Vector3(0, 0.6, 0)})

func _tent_model(cd: CampDef) -> Node3D:
	if _rl_buildings_real():
		var n := RealBuild.build([["camptent", Vector3.ZERO, cd.tent_color, cd.bed_color]], rl_kit)
		n.scale = Vector3.ONE * cd.tent_size
		return n
	# кубиками: два ската ступеньками, задняя стенка, спальник
	var n2 := Node3D.new()
	n2.scale = Vector3.ONE * cd.tent_size
	_vox_begin()
	var k := 8
	for i in k:
		var t := float(i) / float(k)
		var x := lerpf(1.25, 0.06, t)
		var y := t * 1.6
		var col := cd.tent_color.darkened(0.08 * float(i % 2))
		for sd: float in [-1.0, 1.0]:
			_vox_box(Vector3(sd * x - 0.09, y - 0.1, -1.25), Vector3(sd * x + 0.09, y + 0.2, 1.25), col)
		_vox_box(Vector3(-x, y - 0.1, -1.25), Vector3(x, y + 0.2, -1.15), col.darkened(0.25))
	for z: float in [-1.3, 1.25]:
		_vox_box(Vector3(-0.05, 0, z), Vector3(0.05, 1.85, z + 0.1), Color(0.4, 0.28, 0.17))
	_vox_box(Vector3(-0.4, 0.02, -1.0), Vector3(0.4, 0.2, 0.9), cd.bed_color)
	_vox_box(Vector3(-0.3, 0.2, -1.0), Vector3(0.3, 0.32, -0.65), cd.bed_color.lightened(0.5))
	_rl_parts = []   # не постройка мира: при смене вида палатку не пересобираем
	_vox_flush(n2)
	return n2

func _rl_buildings_real() -> bool:
	return rl_kit != null and _rl_buildings_on()

func _tent_text() -> String:
	var cd := _camp()
	if _is_night() or cd.tent_day:
		return "[E] Спать до утра" + ("" if _fire_by(_tent_pos(), cd.ambush_fire) or cd.ambush <= 0.0 else "  ·  огня рядом нет")
	return "Спать ещё рано  ·  [%s] Свернуть" % CFG.key_tent

func _tent_use() -> void:
	var cd := _camp()
	if not _is_night() and not cd.tent_day:
		_say("Ещё светло. Палатка дождётся ночи", 2.0)
		return
	for e: Dictionary in enemies:
		if is_instance_valid(e["node"]) and float(e["hp"]) > 0.0 and (e["node"] as Node3D).global_position.distance_to(player.global_position) < cd.tent_enemy_dist:
			_say("Рядом кто-то есть, не до сна", 2.0)
			return
	if _cycle().hold_time or time_frozen:
		_say("Время остановлено (day_cycle → hold_time или F8), утро не наступит", 4.0)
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

var _woke := {}   # чем кончился сон: {} — утро, иначе ночной монстр, который разбудил

func _sleep_pass() -> void:
	var cd := _camp()
	var dc := _cycle()
	_woke = {}
	var left := fposmod(dc.day_start - day_time, 1.0)
	var full := 1.0
	if _is_night() and not _ambushed and not _fire_by(_tent_pos(), cd.ambush_fire) and randf() < cd.ambush:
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
		_title("Утро", 2.5)
	else:
		_title(_camp().ambush_text, 3.0)
		shake = maxf(shake, 0.2)
	_hero_save()

# погибла: очнуться у палатки, в которой спала (config/camp.tres → tent_respawn). true — перенесли
func _tent_wake() -> bool:
	if not _camp().tent_respawn or tent_at.size() < 5 or not bool(tent_at[4]) or not is_instance_valid(tent_node):
		return false
	var p := tent_node.global_position + tent_node.global_basis.z * (2.2 * _camp().tent_size)
	p.y = _surf_h(p) + 1.0
	player.global_position = p
	player.velocity = Vector3.ZERO
	return true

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
		items.append({"text": "Отвар греет", "hint": "", "frac": brew_t / maxf(1.0, _camp().brew_minutes * 60.0), "col": Color(1.0, 0.72, 0.42)})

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

func _keep_out(e: Dictionary, pos: Vector3, mv: Vector3, len: float, at: Vector3, r: float) -> Vector3:
	var out := Vector3(pos.x - at.x, 0, pos.z - at.z)
	var d := out.length()
	if r <= 0.0 or d > r + len + 0.5:
		return mv
	out = out / d if d > 0.01 else Vector3.RIGHT
	if d < r:
		return out * len   # огонь зажгли прямо под ним — пятится
	var into := -mv.dot(out)
	if into <= 0.0 or d - into > r:
		return mv
	var side := mv + out * into
	if side.length() < len * 0.4:
		side = out.cross(Vector3.UP) * (len * 0.6 * (1.0 if float(e["slot"]) > 0.0 else -1.0))
	return side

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

func _beast_eyes(e: Dictionary, ed: EnemyDef) -> void:
	var H := ed.model_height if ed.model_height > 0.0 else float(e["h"])
	var key := "%s|%.2f" % [ed.model_eyes.to_html(), ed.eyes_glow]
	if not _eye_mats.has(key):
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled, shadows_disabled;\nuniform vec3 col : source_color;\nuniform float k = 1.0;\nvoid fragment() { ALBEDO = col * k; }\n"
		var m := ShaderMaterial.new()
		m.shader = sh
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
	if _tent_lamp != null and is_instance_valid(_tent_lamp):
		_tent_lamp.light_energy = _camp().lamp * (1.5 + 0.1 * sin(_t * 7.0)) if night else 0.0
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
		if _surf_biome_at(c) != here or _in_firelight(sp, 2.0) or _village_near(c, float(nd.from_village)):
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
