extends "res://scripts/dungeon/12z9c_dropped.gd"
# ОБЫЧНАЯ НОЧЬ (config/calm_night.tres, CalmNightDef). Мир не меняется, но в темноте опасно, а у огня и дома спокойно:
# здешние враги выходят к герою (e["prowl"]), светятся цветы, которых днём нет, друзья набираются опыта у костра, дома высыпаешься лучше.
# Своих чудищ и превращений здесь нет: это страшная ночь (12z_dread.gd). Идёт она — здесь всё молчит.
# ДЛЯ ДРУГИХ ФАЙЛОВ: _cn_now() — идёт ли обычная ночь.

const CN_FILE := "res://config/calm_night.tres"
const CN_LAND := 12          # участок цветов, клеток
const CN_OWN := ["fboss", "gboss", "nt", "tear", "watch", "stroll", "nr", "sky", "night", "beast", "escort", "lab", "lab_dummy", "guard", "cap", "keep"]
const CN_SEE := 64.0         # цветы появляются в этом круге, м
const CN_LAMPS := 3          # сколько кучек сразу светит на траву

var _cn_d: CalmNightDef = null
var _cn_md := ""
var _cn_hot := 0.0
var _cn_nd: NightMobDef = null      # посыльный: им пользуется и сон в палатке (12b3_night.gd)
var _cn_t := 0.0                    # через сколько секунд выйдет следующий
var _cn_think := 0.0
var _cn_roam_t := 0.0
var _cn_quiet := true               # герой сейчас в безопасности (или день)
var _cn_told := false
var _cn_calm := false               # идёт обычная ночь (раз в полсекунды)
var _cn_still := false              # и герой у огня или дома: рядовые враги его не трогают
var _cn_spots := {}                 # участок → {at, list: [записи в interacts], lamp}
var _cn_got := {}                   # участки, где этой ночью уже собрали
var _cn_mat: ShaderMaterial = null
var _cn_mesh := {}
var _cn_f_t := 0.0
var _cn_xp := 0.0                   # сколько друзья уже набрали этой ночью у костра
var _cn_xp_t := 0.0
var _cn_was := false
var _cn_nights := 0                 # сколько обычных ночей герой уже видел
var _cn_brave_t := 0.0
var _cn_bold := false               # глухая ночь, а герой только у огня: стоят вокруг, смелые заходят
var _cn_bold_told := false
var _cn_glow_m: ShaderMaterial = null
var _cn_glow := 0.0                 # как сейчас светятся: к рассвету гаснут
var cn_fresh := 0.0                 # сколько секунд ещё бодрость после сна дома

func _cnd() -> CalmNightDef:
	if _cn_d == null:
		_cn_d = load(CN_FILE) as CalmNightDef if ResourceLoader.exists(CN_FILE) else null
		if _cn_d == null:
			_cn_d = CalmNightDef.new()
			_cn_d.enabled = false
	return _cn_d

func _cn_on() -> bool:
	return world_on and surface and _cnd().enabled and try_biome == null and not Game.nature_only()

## идёт обычная, не страшная ночь
func _cn_now() -> bool:
	return _cn_on() and _is_night() and not _dread_tonight() and _night_dread() > 0.35

# ───── КАЖДЫЙ КАДР ─────

func _night_tick(delta: float) -> void:
	super(delta)
	_cn_hot += delta
	if _cn_hot > 1.0:
		_cn_hot = 0.0
		_cn_reread()
	if cn_fresh > 0.0:
		cn_fresh = maxf(0.0, cn_fresh - delta)
		stamina = minf(MAX_STAMINA, stamina + _cnd().home_stamina * delta)
	var now := _cn_now()
	if now and not _cn_was:
		_cn_told = false
		_cn_bold_told = false
		_cn_nights += 1
		_cn_got.clear()
		_cn_xp = 0.0
	_cn_was = now
	_cn_flowers_tick(delta, now)
	if now:
		_cn_fire_tick(delta)

func _update_enemies(delta: float) -> void:
	if world_on and surface:
		_cn_prowl_tick(delta)
	super(delta)

# ───── КТО БРОДИТ В ТЕМНОТЕ ─────

# здесь его не тронут: огонь, дом, палатка, приют, деревня, крыша
func _cn_safe(p: Vector3) -> bool:
	return _in_firelight(p) or _cn_roof(p)

# и без огня: дом, палатка, приют, деревня. Держат всю ночь
func _cn_roof(p: Vector3) -> bool:
	return _indoors(p) or _ds_safe(p, _cnd().home_safe) or _village_near(_cell_of(p), _cn_village())

# у деревни тихо, если в ней кто-то живёт. Дома и жители выключены — это просто поле
func _cn_village() -> float:
	return 12.0 if _wdef().on_houses or _wdef().village_npcs else 0.0

# насколько глухая ночь: 0 — вечер и утро, 1 — самая темнота. Час нарастает, час спадает
func _cn_deep() -> float:
	var d := _cnd()
	if not d.tide or not _cn_now():
		return 0.0
	var len := fposmod(d.tide_hours.y - d.tide_hours.x, 24.0)
	var h := fposmod(day_time * 24.0 - d.tide_hours.x, 24.0)
	return clampf(minf(h, len - h) + 0.001, 0.0, 1.0) if h < len else 0.0

# сколько их сейчас может быть рядом
func _cn_most() -> int:
	var d := _cnd()
	var top := maxi(d.max_alive, d.tide_alive)
	if d.tide_first > 0:
		top = clampi(d.tide_first + maxi(0, _cn_nights - 1), d.max_alive, top)
	return roundi(lerpf(d.max_alive, top, _cn_deep()))

func _cn_rest(pp: Vector3) -> bool:
	return not _cn_now() or not _cnd().prowl or driving or riding or swimming or timed.has("invis") or lab_still \
		or (CFG.test_on and CFG.god_unseen) or _cn_safe(pp) and not _cn_bold

func _cn_prowl_tick(delta: float) -> void:
	var pp := player.global_position
	for e: Dictionary in enemies:   # не заметил — идёт к герою. Герой у огня — бродит вокруг, в круг света не входит
		if e.has("prowl") and not bool(e["aggro"]) and is_instance_valid(e["node"]):
			var ep := (e["node"] as Node3D).global_position
			if e.has("roam"):   # бродит сам по себе, пока не заметит. Рядом зажгли огонь — отходит
				if _in_firelight(ep, 0.5):
					e["home"] = ep + Vector3(ep.x - pp.x, 0, ep.z - pp.z).normalized() * 8.0
					e["wander"] = e["home"]
					e["wander_t"] = 1.0
				elif randf() < delta * 0.25:   # не топчется на месте: понемногу подбирается к герою, а когда тот дома — просто бродит
					var to := atan2(-(pp.z - ep.z), pp.x - ep.x) + randf_range(-1.1, 1.1) if not _cn_quiet else randf() * TAU
					e["home"] = ep + Vector3(randf_range(5.0, 10.0), 0, 0).rotated(Vector3.UP, to)
					e["wander_t"] = 0.0
				continue
			e["wander"] = e["home"] if _cn_quiet else pp
			if _cn_bold and _in_firelight(ep, -0.5):   # костёр зажгли прямо рядом с ним: отходит из света
				e["wander"] = ep + Vector3(ep.x - pp.x, 0, ep.z - pp.z).normalized() * 8.0
			e["wander_t"] = 1.0
	_cn_t -= delta
	_cn_think -= delta
	if _cn_think > 0.0:
		return
	_cn_think = 0.5
	var d := _cnd()
	var deep := _cn_deep()
	_cn_bold = d.brave and deep > 0.5 and _in_firelight(pp) and not _cn_roof(pp)
	var rest := _cn_rest(pp)
	var n := _cn_sweep(pp, rest)
	_cn_shine()
	_cn_brave_tick(pp, rest)
	_cn_hush(pp)
	_cn_roam_tick(pp)
	if rest:
		_cn_quiet = true
		return
	if _cn_quiet:
		_cn_quiet = false
		_cn_t = d.first if n == 0 else minf(d.first, d.every.x)
	if deep > 0.5:
		_cn_t = minf(_cn_t, d.tide_every.y)
	if _cn_t > 0.0 or n >= _cn_most() or deep < 0.5 and _ds_fight(pp) or climbing or wall_on or rope_on or _glade_busy(pp):   # не _wev_free: та закрывает всё начало пути, а дом строят там
		return
	var gap := d.every.lerp(d.tide_every, deep)
	_cn_t = randf_range(gap.x, maxf(gap.x, gap.y))
	var nd := _cn_pick(_cell_of(pp))
	var came := {} if nd == null else _beast_spawn(nd, pp, d.dist)
	if not came.is_empty() and deep > 0.5 and n + 1 < _cn_most():   # второй — с другой стороны
		var at := (came["node"] as Node3D).global_position
		for i in 4:
			var two := _beast_spawn(_cn_pick(_cell_of(pp)), pp, d.dist)
			if two.is_empty():
				break
			if (at - pp).dot((two["node"] as Node3D).global_position - pp) < 0.0 or i == 3:
				break
			_cn_drop_enemy(two)
	if came.is_empty():
		_cn_t = 4.0   # встать негде: попробуем чуть позже
	elif not _cn_told:
		_cn_told = true
		if d.thought != "" and has_method("_tip_say"):
			call("_tip_say", d.thought)

# сколько их сейчас бродит вокруг
func _cn_roam_most() -> int:
	var d := _cnd()
	var n := roundi(lerpf(d.roam_alive.x, maxi(d.roam_alive.x, d.roam_alive.y), _cn_deep()))
	return mini(n, maxi(1, d.tide_first - 1) + maxi(0, _cn_nights - 1)) if d.tide_first > 0 else n   # в первую ночь двое

# ночные враги вокруг: появляются, где бы герой ни был, и когда он сидит дома тоже — их видно из окна
func _cn_roam_tick(pp: Vector3) -> void:
	var d := _cnd()
	_cn_roam_t -= 0.5
	if _cn_roam_t > 0.0 or not d.roam or not d.prowl or not _cn_now() or lab_still or CFG.test_on and CFG.god_unseen:
		return
	var n := 0
	for e: Dictionary in enemies:
		n += int(e.has("roam") and float(e["hp"]) > 0.0)
	if n >= _cn_roam_most():
		return
	_cn_roam_t = 1.5
	var e := _beast_spawn(_cn_pick(_cell_of(pp)), pp, d.roam_dist)
	if e.is_empty():
		return
	e["roam"] = true
	e["sight"] = maxf(float(e["sight"]), d.roam_sight / maxf(0.1, CFG.enemy_sight_mult))
	e["leash"] = maxf(CFG.aggro_leash, d.roam_sight * 1.6)

# сколько их рядом. Отставшие, застрявшие и ненужные днём исчезают, но не на глазах
func _cn_sweep(pp: Vector3, rest: bool) -> int:
	var n := 0
	var d_far := maxf(48.0, _cnd().roam_dist.y + 15.0)
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		if not e.has("prowl") or not is_instance_valid(e["node"]) or float(e["hp"]) <= 0.0:
			continue
		var en: Node3D = e["node"]
		var p := en.global_position
		var far := Vector2(p.x - pp.x, p.z - pp.z).length()
		var seen := cam != null and cam.is_position_in_frustum(p + Vector3(0, 0.6, 0))
		if _cn_bold and not e.has("brave"):
			e["aggro"] = false   # в свет не идёт: стоит у края
		if rest and _cn_roof(p):   # палатку поставили прямо рядом: уходит быстрым шагом
			if not e.has("pace"):
				e["pace"] = 0.9
				e["pw_pace"] = true
		elif e.has("pw_pace"):
			e.erase("pace")
			e.erase("pw_pace")
		if rest:
			e.erase("brave")
			if bool(e["aggro"]) and (_cn_safe(pp) or far > 14.0):
				e["aggro"] = false
			if not _cn_quiet or _cn_roof(p):   # только что стало спокойно или рядом поставили палатку: отходит в темноту
				var away := Vector3(p.x - pp.x, 0, p.z - pp.z).normalized()
				e["home"] = p + away * 12.0
		e["pw_t"] = float(e.get("pw_t", 0.0)) + 0.5
		if float(e["pw_t"]) >= 5.0:   # пять секунд ни на шаг: упёрся
			e["pw_t"] = 0.0
			e["pw_s"] = not bool(e["aggro"]) and p.distance_to(e.get("pw_p", Vector3.INF)) < 1.5
			e["pw_p"] = p
		if e.has("roam"):
			e["pw_s"] = false   # этот может и постоять
		if far > (d_far if e.has("roam") else 48.0) or not seen and far > 14.0 and (not _is_night() or bool(e.get("pw_s", false))):
			if is_same(lock_e, e):
				_lock_clear()
			en.queue_free()
			enemies.remove_at(i)
			continue
		n += int(not e.has("roam"))
	return n

func _cn_drop_enemy(e: Dictionary) -> void:
	(e["node"] as Node3D).queue_free()
	for i in range(enemies.size() - 1, -1, -1):
		if is_same(enemies[i], e):
			enemies.remove_at(i)

# герой в глухую ночь сидит у огня: раз в brave_every секунд ближний решается зайти. Больше одного сразу не бывает
func _cn_brave_tick(pp: Vector3, rest: bool) -> void:
	var d := _cnd()
	if rest or not _cn_bold:
		_cn_brave_t = d.brave_every * 0.5
		return
	_cn_brave_t -= 0.5
	if _cn_brave_t > 0.0:
		return
	var best := {}
	var bd := 26.0
	for e: Dictionary in enemies:
		if not e.has("prowl") or not is_instance_valid(e["node"]) or float(e["hp"]) <= 0.0:
			continue
		if e.has("brave"):
			return
		var r := (e["node"] as Node3D).global_position.distance_to(pp)
		if r < bd:
			bd = r
			best = e
	if best.is_empty():
		return
	_cn_brave_t = d.brave_every
	best["brave"] = true
	best["aggro"] = true
	if not _cn_bold_told:
		_cn_bold_told = true
		if d.brave_thought != "" and has_method("_tip_say"):
			call("_tip_say", d.brave_thought)

# лунный свет по краям: накладка на модель. Обводка цели (target_outline.gd) на время занимает её место
func _cn_shine() -> void:
	var d := _cnd()
	_cn_glow = move_toward(_cn_glow, d.moonlit_power if d.moonlit and _cn_now() else 0.0, 0.25)
	if _cn_glow_m == null:
		_cn_glow_m = ShaderMaterial.new()
		_cn_glow_m.shader = load("res://shaders/moonlit.gdshader")
	_cn_glow_m.set_shader_parameter("col", d.moonlit_color)
	_cn_glow_m.set_shader_parameter("k", _cn_glow)
	for e: Dictionary in enemies:
		if not e.has("prowl") or not e.has("m3d_h") or not is_instance_valid(e["m3d_h"]):
			continue
		for mi: MeshInstance3D in (e["m3d_h"] as Node3D).find_children("*", "MeshInstance3D", true, false):
			if _cn_glow <= 0.0:
				if mi.material_overlay == _cn_glow_m:
					mi.material_overlay = null
			elif mi.material_overlay == null and mi.name != CharInk.NODE:
				mi.material_overlay = _cn_glow_m

# ночью есть за чем выходить: вещи вдвое чаще и лунник
func _lt_from_mob(e: Dictionary, at: Vector3) -> void:
	super(e, at)
	if not e.has("prowl") or not _cnd().tide:
		return
	super(e, at)
	if randf() < _cnd().petal and _materials().has(_cnd().flower):
		_drop_item(at + Vector3(0.3, 0, 0.2), _mat_item(_cnd().flower, 1))

# кто выйдет: ночной или здешний. null — здесь никто не водится
func _cn_pick(c: Vector2i) -> NightMobDef:
	var pool := _mobs_at(c)
	var own_now := false
	if _cnd().roam:
		var own := _cnd().night_kinds.filter(func(k: String) -> bool: return Game.enemy_defs.has(k) and (Game.enemy_defs[k] as EnemyDef).enabled)
		if not own.is_empty() and (pool.is_empty() or randf() < _cnd().night_share):
			pool = own
			own_now = true
	if pool.is_empty():
		return null
	if _cn_nd == null:
		_cn_nd = NightMobDef.new()
		_cn_nd.level_add = 0
		_cn_nd.show_name = true
	_cn_nd.from_village = int(_cn_village())
	_cn_nd.anywhere = own_now   # на узком пляже встать больше негде
	_cn_nd.enemy = pool[randi() % pool.size()]
	return _cn_nd

func _beast_spawn(nd: NightMobDef, at: Vector3, dist: Vector2) -> Dictionary:
	if nd == null:
		return {}
	var e := super(nd, at, dist)
	if e.is_empty() or nd != _cn_nd:
		return e
	for k: String in ["night", "beast", "leash", "born"]:   # это обычный здешний враг, а не ночное чудище
		e.erase(k)
	var d := _cnd()
	if _ds_safe((e["node"] as Node3D).global_position, d.home_safe) and (dist == d.dist or dist == d.roam_dist):
		_cn_drop_enemy(e)
		return {}
	e["prowl"] = true
	var lv := maxi(1, _cn_nights)
	if int(e["lvl"]) > lv and _es_near((e["node"] as Node3D).global_position):   # у начала пути крепчают с каждой ночью, а не сразу
		var hk := _ehp_k(lv) / _ehp_k(int(e["lvl"]))
		e["hp"] = float(e["hp"]) * hk
		e["max_hp"] = float(e["max_hp"]) * hk
		e["dmg"] = float(e["dmg"]) * _edmg_k(lv) / _edmg_k(int(e["lvl"]))
		e["lvl"] = lv
	e["dmg"] = float(e["dmg"]) * d.dmg_k
	e["speed"] = float(e["speed"]) * d.speed_k
	return e

# сон в палатке без огня: разбудить может и здешний враг (12b3_night.gd → _sleep_pass)
func _beast_pick(c: Vector2i, any: bool) -> NightMobDef:
	var nd := super(c, any)
	return _cn_pick(c) if nd == null and any and _cnd().camp_wake and _cnd().prowl and _cn_on() and _is_night() and not _dread_tonight() else nd

func _emove(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	if e.has("prowl"):
		mv = _night_step(e, pos, mv)
	elif _cn_calm and _cn_plain(e):
		mv = _cn_off_light(e, pos, mv)
	return super(e, pos, mv)

# рядовой здешний враг. Боссы, стражи, наблюдатели и ночные твари живут по своим правилам
func _cn_plain(e: Dictionary) -> bool:
	for k: String in CN_OWN:
		if e.has(k):
			return false
	return true

# обычной ночью и они в круг огня, к дому и палатке не заходят
func _cn_off_light(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	var len := Vector2(mv.x, mv.z).length()
	if len < 0.00001:
		return mv
	for f: Array in _fires:
		mv = _keep_out(e, pos, mv, len, f[0], float(f[1]))
	var r := _cnd().home_safe
	for h: Vector3 in _ds_havens():
		if absf(h.x - pos.x) < r + 5.0 and absf(h.z - pos.z) < r + 5.0:
			mv = _keep_out(e, pos, mv, len, h, r)
	return mv

# герой у огня или дома: кто уже гнался, отстаёт и уходит в темноту
func _cn_hush(pp: Vector3) -> void:
	_cn_calm = _cn_now() and _cnd().prowl
	_cn_still = _cn_calm and _cn_safe(pp)
	if not _cn_still:
		return
	for e: Dictionary in enemies:
		if e.has("prowl") or not _cn_plain(e) or not is_instance_valid(e["node"]):
			continue
		var p := (e["node"] as Node3D).global_position
		var out := Vector3(p.x - pp.x, 0, p.z - pp.z)
		if out.length() > 30.0:
			continue
		if bool(e["aggro"]):
			e["aggro"] = false
		if _cn_safe(p):   # стоит в кругу света: отходит
			e["wander"] = p + (out.normalized() if out.length() > 0.1 else Vector3.RIGHT) * 6.0
			e["wander_t"] = 1.0

# к дому, приюту и палатке не подходят. Огонь и деревни — в 12b3_night.gd
func _night_step(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	if e.has("brave"):   # огня уже не боится, остального — да
		var was := _fires
		_fires = []
		mv = super(e, pos, mv)
		_fires = was
	else:
		mv = super(e, pos, mv)
	var len := Vector2(mv.x, mv.z).length()
	if not e.has("prowl") or len < 0.00001:
		return mv
	var r := _cnd().home_safe
	for h: Vector3 in _ds_havens():
		if absf(h.x - pos.x) < r + 5.0 and absf(h.z - pos.z) < r + 5.0:
			mv = _keep_out(e, pos, mv, len, h, r)
	return mv

func _night_seen_k(e: Dictionary) -> float:
	if e.has("prowl"):
		return 0.0 if _cn_quiet or _cn_bold and not e.has("brave") else 1.0 - minf(0.95, _food_k("quiet"))   # темнота ему не мешает
	if _cn_still and _cn_plain(e):
		return 0.0
	var k := super(e)
	return k * (1.0 - minf(0.95, _food_k("quiet"))) if e.has("nt") or e.has("tear") else k   # лунный чай прячет и от страшных

# ───── СВЕТЯЩИЕСЯ ЦВЕТЫ ─────

func _surf_stations_build() -> void:
	super()
	_cn_spots.clear()   # мир построен заново, прежние узлы пропали вместе с ним
	_cn_mesh.clear()

func _cn_flowers_tick(delta: float, now: bool) -> void:
	_cn_f_t -= delta
	if _cn_f_t > 0.0:
		return
	_cn_f_t = 0.4
	var d := _cnd()
	var md: MaterialDef = _materials().get(d.flower)
	var on := now and d.flowers and md != null
	if not on and _cn_spots.is_empty():
		return
	var pp := player.global_position
	for land: Vector2i in _cn_spots.keys():
		var s: Dictionary = _cn_spots[land]
		if not on or (s["at"] as Vector3).distance_to(pp) > CN_SEE + 20.0:
			_cn_close(s, not on)
			_cn_spots.erase(land)
	if not on:
		return
	var o := Vector2i((Vector2(pp.x, pp.z) / (CELL * CN_LAND)).floor())
	var n := int(ceil(CN_SEE / (CELL * CN_LAND)))
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var land := o + Vector2i(x, y)
			if not _cn_spots.has(land) and not _cn_got.has(land):
				_cn_grow(land, md, pp)
	# на траву светят только ближние
	var by := _cn_spots.values()
	by.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["at"] as Vector3).distance_squared_to(pp) < (b["at"] as Vector3).distance_squared_to(pp))
	for i in by.size():
		_cn_lamp(by[i], i < CN_LAMPS and d.flower_light > 0.0 and not (by[i]["list"] as Array).is_empty())

func _cn_material() -> ShaderMaterial:
	if _cn_mat == null:
		_cn_mat = ShaderMaterial.new()
		_cn_mat.shader = load("res://shaders/moon_flower.gdshader")
	_cn_mat.set_shader_parameter("glow", _cnd().flower_glow)
	return _cn_mat

func _fx_list() -> Array:
	var out := super()
	out.append([_cn_material(), null])
	out.append([AnimePlant.mat(), null])       # рисованные растения (AnimePlant)
	out.append(["res://shaders/moonlit.gdshader", null])
	return out

func _cn_grow(land: Vector2i, md: MaterialDef, pp: Vector3) -> void:
	var d := _cnd()
	var r := RandomNumberGenerator.new()
	r.seed = hash([land, _cr_day - int(day_time < 0.5), "moon", int(surf_loc.get("seed", 1))])
	if r.randf() >= d.flower_share:
		return
	var c := land * CN_LAND + Vector2i(r.randi_range(1, CN_LAND - 2), r.randi_range(1, CN_LAND - 2))
	if not _inb(c.x, c.y) or _cc(c).distance_to(Vector3(pp.x, _cc(c).y, pp.z)) > CN_SEE:
		return
	if not _find_free(c) or not _gather_free(c) or _village_near(c, 10.0):
		_cn_got[land] = true   # здесь не растёт: больше сегодня не проверяем
		return
	var s := {"at": _cc(c), "list": [], "lamp": null}
	for i in r.randi_range(mini(d.flower_group.x, d.flower_group.y), maxi(d.flower_group.x, d.flower_group.y)):
		var p := _cc(c) + (Vector3.ZERO if i == 0 else Vector3(r.randf_range(-1.8, 1.8), 0, r.randf_range(-1.8, 1.8)))
		if not _find_free(_cell_of(p)) or _on_road(p, 0.6) or _edge_near(p, 0.3):
			continue
		p.y = _surf_h(p)
		var v := r.randi() % 4
		if not _cn_mesh.has(v):
			var rr := RandomNumberGenerator.new()
			rr.seed = hash("moon%d" % v)
			_cn_mesh[v] = AnimePlant.make(md, rr, _sg_grass(), _cnd().flower_glow * 0.5) if AnimeBuild.on() else PlantGen.build(md, rr, _lk_vs if _lk_vs > 0.0 else 0.25).mesh(PlantGen.colors(md), _cn_material(), 0.06)
		var mi := MeshInstance3D.new()
		mi.mesh = _cn_mesh[v]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = p
		mi.rotation.y = r.randf() * TAU
		world_root.add_child(mi)
		mi.scale = Vector3.ONE * 0.05   # раскрывается
		mi.create_tween().tween_property(mi, "scale", Vector3.ONE, r.randf_range(1.2, 2.6)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var it := {"kind": "plant", "pos": p + Vector3(0, 0.5, 0), "node": mi, "mat": md.id, "used": false, "moon": land}
		interacts.append(it)
		(s["list"] as Array).append(it)
	if (s["list"] as Array).is_empty():
		_cn_got[land] = true
		return
	_cn_spots[land] = s

func _cn_lamp(s: Dictionary, on: bool) -> void:
	var l: OmniLight3D = s["lamp"] if is_instance_valid(s["lamp"]) else null
	if on == (l != null):
		return
	if not on:
		l.queue_free()
		s["lamp"] = null
		return
	l = OmniLight3D.new()
	l.light_color = (_materials()[_cnd().flower] as MaterialDef).plant_color
	l.omni_range = 5.0
	l.omni_attenuation = 1.4
	l.light_energy = 0.0
	l.position = (s["at"] as Vector3) + Vector3(0, 1.0, 0)
	world_root.add_child(l)
	l.create_tween().tween_property(l, "light_energy", _cnd().flower_light, 1.5)
	s["lamp"] = l

func _cn_drop(it: Dictionary) -> void:
	for i in range(interacts.size() - 1, -1, -1):
		if is_same(interacts[i], it):
			interacts.remove_at(i)
	if is_same(cur_interact, it):
		cur_interact = {}

# soft — на рассвете закрываются на глазах, иначе это просто далеко
func _cn_close(s: Dictionary, soft: bool) -> void:
	for it: Dictionary in s["list"]:
		_cn_drop(it)
		if not is_instance_valid(it["node"]):
			continue
		var nd: Node3D = it["node"]
		if soft and surface and Vanish.on():
			Vanish.melt(nd, randf_range(1.5, 3.0))
		elif soft and surface:
			var tw := nd.create_tween()
			tw.tween_property(nd, "scale", Vector3.ONE * 0.05, randf_range(1.0, 2.5))
			tw.tween_callback(nd.queue_free)
		else:
			nd.queue_free()
	if is_instance_valid(s["lamp"]):
		(s["lamp"] as Node).queue_free()

func _plant_take(it: Dictionary) -> void:
	super(it)
	if not it.has("moon") or not bool(it.get("used", false)):
		return
	var land: Vector2i = it["moon"]
	_cn_got[land] = true
	if _cn_spots.has(land):
		var l: Array = _cn_spots[land]["list"]
		for i in range(l.size() - 1, -1, -1):
			if is_same(l[i], it):
				l.remove_at(i)

# ───── НОЧНЫЕ ДРУЗЬЯ ─────

func _cr_time_of(k: CreatureDef) -> int:
	return 2 if _cnd().enabled and _cnd().friends and _cnd().night_only.has(k.id) else super(k)

# ночного жителя в обычную ночь некому побеждать: он остался собой. Тогда — накормить любимым
func _way_of(k: CreatureDef) -> int:
	var w := super(k)
	return WAY_FEED if w == WAY_NIGHT and _cnd().enabled and _cnd().friends and not _dread_tonight() else w

# ───── ДРУЗЬЯ У КОСТРА ─────

func _cn_fire_tick(delta: float) -> void:
	var d := _cnd()
	if not d.fire or not _fc_on() or not bool(_fc["fire"]) or _cn_xp >= d.fire_max:
		return
	_cn_xp_t += delta
	if _cn_xp_t < 1.0:
		return
	_cn_xp_t = 0.0
	var x := minf(d.fire_xp, d.fire_max - _cn_xp)
	_cn_xp += x
	_gr_all(x)

# ───── СОН ДОМА ─────

func _sleep_pass() -> void:
	var home := _dom_sleeping and _cn_on() and _cnd().home
	super()
	if not home or _is_night() or _napped:   # днём переждали дождь — это не ночь дома
		return
	cn_fresh = _cnd().home_minutes * 60.0
	_gr_all(_cnd().home_xp)

func _needs_tick(delta: float) -> void:
	var was := need_rest
	super(delta)
	if cn_fresh > 0.0 and need_rest < was:
		need_rest = lerpf(need_rest, was, _cnd().home_tire)

func _climate_items(items: Array) -> void:
	super(items)
	if cn_fresh > 0.0 and _cnd().home_text != "":
		items.append({"text": _cnd().home_text, "hint": "", "frac": cn_fresh / maxf(1.0, _cnd().home_minutes * 60.0), "col": Color(1.0, 0.88, 0.6), "rest": true})

func _night_save(h: Dictionary) -> void:
	super(h)
	h["fresh"] = cn_fresh
	h["cn_nights"] = _cn_nights
	h["moon_got"] = [_cr_day, _cn_got.keys().map(func(v: Vector2i) -> Array: return [v.x, v.y]), _cn_xp] if _cn_was else []

func _night_load(h: Dictionary) -> void:
	super(h)
	cn_fresh = float(h.get("fresh", 0.0))
	_cn_nights = int(h.get("cn_nights", 0))
	_cn_got.clear()
	_cn_xp = 0.0
	_cn_was = false
	var g: Array = h.get("moon_got", []) if h.get("moon_got") is Array else []
	if g.size() == 3:      # вышли посреди ночи: собранное не вырастает снова
		_cr_day = int(g[0])
		for v: Array in g[1]:
			_cn_got[Vector2i(int(v[0]), int(v[1]))] = true
		_cn_xp = float(g[2])
		_cn_was = true

func _cn_reread() -> void:
	if not OS.has_feature("editor") or not FileAccess.file_exists(CN_FILE):
		return
	var md := FileWatch.md5(CN_FILE)
	if _cn_md != "" and md != _cn_md:
		_cn_d = Game.reread(CN_FILE) as CalmNightDef
		_cn_material()
	_cn_md = md
