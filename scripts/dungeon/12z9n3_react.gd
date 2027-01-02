extends "res://scripts/dungeon/12z9n2_pals.gd"
# РЕАКЦИИ РЯДОМ: стихии встречаются сами, в любой драке. Числа — config/mix.tres → «Реакции рядом».
# 1. В стае и в лагере один враг другой стихии (_mx_guest). 2. Враг трогает соседа своей стихией (_mx_rub).
# 3. Погибший выплёскивает стихию на соседей (_mx_last). 4. Простое оружие подхватывает её (_mx_catch). 5. Земля осыпает пыльцой, она вспыхивает от огня.
# Живой огонь — scripts/common/flame_bed.gd.

var _mxb_t := 0.0
var _mxb_mat: ShaderMaterial              # плёнка стихии на клинке
var _mxb_on: MeshInstance3D               # на чём она сейчас
var _mxb_beds: Array[FlameBed] = []      # огонь на клинке

func _flame_alive() -> bool:
	return _mix().fire_alive and _fire_def().fire

func _fx_list() -> Array:
	return super() + FlameBed.warm_list() + [["res://shaders/elem_blade.gdshader", BoxMesh.new()]]

# ───── СМЕШАННЫЕ СТАИ ─────

# встретятся ли стихии этих двоих: один изменит то, что происходит с другим
func _mx_meets(a: EnemyDef, b: EnemyDef) -> bool:
	for p: Array in [[a, b], [b, a]]:
		var x: EnemyDef = p[0]
		var y: EnemyDef = p[1]
		match x.nature:
			1:
				if y.made in [MixDef.WOOD, MixDef.OIL, MixDef.GAS, MixDef.ICE] or y.nature in [2, 3]:
					return true
			4:
				if y.made in [MixDef.METAL, MixDef.JELLY] or y.nature == 2:
					return true
			2:
				if y.nature == 3:
					return true
	return false

func _mx_guest(rec: Dictionary) -> void:
	if rec.has("mx"):
		return
	rec["mx"] = true
	var ms: Array = rec["m"]
	if not _mx_on() or _mix().mixed <= 0.0 or ms.size() < 2 or rec.has("m0") or rec.has("gboss") or rec.has("next"):
		return
	var own: EnemyDef = Game.enemy_defs.get(String(ms[0][1]))
	if own == null or ms.any(func(m: Array) -> bool: return m[1] != ms[0][1]):
		return
	var rng := RandomNumberGenerator.new()      # от места: при каждом заходе гость тот же
	rng.seed = hash([_wdef().world_seed, "mix", (rec["at"] as Vector3).snapped(Vector3.ONE)])
	if rng.randf() >= _mix().mixed:
		return
	var who := _mobs_at(_cell_of(rec["at"])).filter(func(k: String) -> bool: return _mx_meets(own, Game.enemy_defs[k]))
	if not who.is_empty():
		ms[-1][1] = who[rng.randi() % who.size()]

func _pack_ready(rec: Dictionary) -> bool:
	_mx_guest(rec)
	return super(rec)

func _pack_wake(rec: Dictionary) -> bool:
	_mx_guest(rec)
	return super(rec)

# ───── СОСЕДИ ─────

func _mx_one(e: Dictionary, k: int) -> void:
	super(e, k)
	if (_mx_beat + k) % 2 == 0 and _mix().rub > 0.0 and bool(e["aggro"]) and _mx_live(e):
		_mx_rub(e)
	if float(e.get("mx_dust", -1.0)) > _t and _mxn.has(1) and (_mx_beat + k) % 4 == 0 and _mx_at(e).distance_squared_to(player.global_position) < 625.0:
		_mx_fx().dust(_mx_mid(e), float(e["rad"]) + 0.25, 0.45)

func _mx_rub(e: Dictionary) -> void:
	var el := _el_foe(e)
	if el == 0 or el == 3 or el == 1 and (float(e.get("mx_soak", -1.0)) > _t or _mx_in(e)) or el == 4 and float(e.get("mx_earth", -1.0)) > _t:
		return
	for o: Dictionary in enemies:
		if is_same(o, e) or not _mx_live(o) or _mx_at(o).distance_to(_mx_at(e)) > 0.9 + float(e["rad"]) + float(o["rad"]) or randf() >= _mix().rub:
			continue
		match el:
			1:
				if float(o["burn_t"]) <= 0.0 and not _mx_wet(o) and (_mx_made(o) in [MixDef.WOOD, MixDef.OIL, MixDef.GAS] or float(o.get("mx_dust", -1.0)) > _t):
					_mx_fire(o)
			2:
				if float(o["burn_t"]) > 0.0:
					_mx_water(o, false)
			4:
				if _el_foe(o) != 4 and (_mx_wet(o) or _mx_made(o) in [MixDef.METAL, MixDef.JELLY]):
					_mx_storm(o, float(e["dmg"]) * 0.5, 2)
		return

# ───── ВИДНО ТО, ЧТО ПРИГОДИТСЯ ─────

var _mxn := {}      # стихии, которые сейчас под рукой: оружие, друзья, враги рядом, горящая трава. 5 — мороз

func _mxn_look() -> void:
	_mxn.clear()
	_mxn[_el_item(_weapon())] = true
	_mxn[_mx_lent("")] = true
	for el: int in _mx_team:
		_mxn[el] = true
	if not _mg.is_empty():
		_mxn[1] = true
	if _clim < -0.01 or _fr.any(_mx_icy) or _mx_cold_hit("ice"):
		_mxn[5] = true
	for e: Dictionary in enemies:
		if _mx_live(e) and _mx_at(e).distance_squared_to(player.global_position) < 225.0:
			_mxn[_el_foe(e)] = true
			if float(e["burn_t"]) > 0.0:
				_mxn[1] = true

# мокрый: не загорится, током больнее, на морозе замёрзнет. Никого из них рядом — и капать незачем
func _mx_wet_shown() -> bool:
	return _mxn.has(1) or _mxn.has(4) or _mxn.has(5)

# оружие держит стихию — значок тех, кого она бьёт сильнее, дышит
func _plate_update(e: Dictionary, pp: Vector3, delta: float) -> void:
	super(e, pp, delta)
	var s: Variant = e.get("el_pic")
	if is_instance_valid(s):
		var on := _mx_lend_t > _t and _mx_plain() and ElementsDef.beats(_mx_lent("")) == _el_foe(e)
		(s as Sprite3D).scale = Vector3.ONE * (1.2 + 0.12 * sin(_t * 5.0) if on else 1.0)

# мокрого огонь берёт хуже: видно паром
func _hurt_player(amount: float, from_pos: Vector3, src: Dictionary = {}, blockable := true) -> void:
	var was := player_hp
	super(amount, from_pos, src, blockable)
	if player_hp < was and _mx_on() and _mx_hero_wet():
		var e := _mx_who(src)
		if not e.is_empty() and is_instance_valid(e["node"]) and _el_foe(e) == 1:
			_mx_fx().steam(player.global_position + _look_flat() * 0.3, 0.4, 0.5, 1.0)

# ───── ПЫЛЬЦА ─────

func _mx_touch(e: Dictionary, el: int, dmg: float, cold := false, who := 0) -> void:
	super(e, el, dmg, cold, who)
	if el == 3:
		_mx_dust(e)

func _mx_dust(e: Dictionary) -> void:
	if _mix().dust_time <= 0.0 or not _mx_live(e):
		return
	if float(e["burn_t"]) > 0.0:      # уже горит — пыльца вспыхивает сразу
		_mx_puff(e)
		return
	if float(e.get("mx_dust", -1.0)) < _t:
		_mx_fx().dust(_mx_mid(e), float(e["rad"]) + 0.45, 1.0)
		_mx_tell("dust", _mx_at(e))
	e["mx_dust"] = _t + _mix().dust_time

func _mx_fire(e: Dictionary, who := 2) -> void:
	super(e, who)
	if float(e.get("mx_dust", -1.0)) > _t and float(e["burn_t"]) > 0.0:
		_mx_puff(e)

# пыльца вспыхнула: горит дольше, соседи занимаются
func _mx_puff(e: Dictionary) -> void:
	e["mx_dust"] = -1.0
	e["burn_t"] = maxf(float(e["burn_t"]), _mix().burn_wood)
	_mx_flame(e)
	var at := _mx_mid(e)
	_mx_flash(at, 1.5, 1)
	Audio.play("fire", at, -2.0, 1.2)
	_mx_tell("flare", at)
	for o: Dictionary in enemies:
		if not is_same(o, e) and _mx_live(o) and float(o["burn_t"]) <= 0.0 and _el_foe(o) != 1 and _mx_mid(o).distance_to(at) < 2.4:
			_mx_fire.call_deferred(o, 2)

func _mx_k(e: Dictionary, el: int) -> float:
	return super(e, el) + (_mix().poison_flare * 0.5 if el == 1 and float(e.get("mx_dust", -1.0)) > _t else 0.0)

# ───── ПОСЛЕДНИЙ ВСПЛЕСК ─────

func _kill_enemy(i: int) -> void:
	var e: Dictionary = enemies[i]
	var on := _mx_on() and is_instance_valid(e["node"]) and not bool(e.get("fell", false)) and not e.has("small") and not e.has("mx_boom") and _live()
	var at := _mx_mid(e) if on else Vector3.ZERO
	var el := _el_foe(e) if on else 0
	if el == 1 and (float(e.get("mx_soak", -1.0)) > _t or _mx_in(e)):      # потушенный уже не вспыхнет
		el = 0
		_mx_steam(at, float(e["h"]))
	super(i)
	if el > 0 and at.distance_to(player.global_position) < 30.0:
		_mx_last(e, el, at)

func _mx_last(e: Dictionary, el: int, at: Vector3) -> void:
	var m := _mix()
	var low := at - Vector3(0, float(e["h"]) * 0.5, 0)
	if m.burst:
		_mx_flash(at, m.burst_r * 0.55, el)
		match el:
			1:
				if randf() < m.burst_grass:
					_mg_light(low)
			2:
				_mx_fx().drops(at, float(e["rad"]), 1.0, 5.0)
				_mg_wash(low, m.burst_r)
			3:
				_mx_fx().dust(at, m.burst_r * 0.55, 1.0)
			4:
				for k in 5:
					SPARK.shoot(_mx_fx(), at, at + Vector3(randf_range(0.7, 1.0) * m.burst_r * 0.6, randf_range(-0.5, 0.7), 0).rotated(Vector3.UP, (k + randf()) * TAU / 5.0), _elm().color(4).lerp(Color.WHITE, 0.55))
				if _mx_pool(low):
					_mx_current(low, float(e["dmg"]), 0)
		for o: Dictionary in enemies.duplicate():
			if is_same(o, e) or not _mx_live(o) or _el_foe(o) == el or _mx_mid(o).distance_to(at) > m.burst_r + float(o["rad"]):
				continue
			if el == 4:
				_mx_hurt(o, float(e["dmg"]) * 0.5 * _mx_k(o, 4), 0)
			if _mx_live(o):
				_mx_touch(o, el, float(e["dmg"]) * 0.5)
	if at.distance_to(player.global_position) < m.blade_r + float(e["rad"]):
		_mx_catch(el)

# мягкая вспышка цвета стихии (рисует 13f_strike_fx.gd)
func _mx_flash(at: Vector3, r: float, el: int) -> void:
	var fx: Variant = get("_sfx")
	if not is_instance_valid(fx):
		return
	var c := _elm().color(el).lerp(Color.WHITE, 0.45)
	(fx as StrikeFx).flash(at, r, 0.45, c, 0.0, 0.0, 0.15, 1.3)
	(fx as StrikeFx).motes(Transform3D(Basis.IDENTITY, at), 1, r * 0.8, 1.0, 0.9, c)

# ───── СТИХИЯ НА КЛИНКЕ ─────

func _mx_plain() -> bool:      # в руке оружие без своей стихии
	var w := _weapon()
	return w.has("icon") and _el_item(w) == 0 and String(w.get("type", "melee")) in ["melee", "bow"] and not w.has("keep")

func _mx_catch(el: int) -> void:
	if _mix().blade <= 0.0 or not _elm().enabled or not _mx_plain():
		return
	if el == 1 and _mx_hero_in():
		return
	if _mx_lend != el or _mx_lend_t < _t:
		var at := player.global_position
		Audio.play(["fire", "splash", "pickup", "friend_zap"][el - 1], at, -6.0, 1.2)
		_mx_tell("blade%d" % el, at)
		_mx_tell("blade", at)
	_mx_lend = el
	_mx_lend_t = maxf(_mx_lend_t if _mx_lend == el else 0.0, _t + _mix().blade)

func _mx_hero_tick() -> void:
	super()
	if _mx_beat % 2 == 0:
		_mxn_look()
	var on := _mx_lent("") if _mx_plain() else 0
	if on == 1 and (_mx_hero_in() or _mx_raw > 0.5 and _rain_cover(player.global_position) == 0):      # вода гасит огонь на клинке
		_mx_lend_t = -1.0
		_mx_fx().steam(player.global_position + _look_flat() * 0.5, 0.45, 0.6)
		Audio.play("splash", player.global_position, -8.0, 1.5)
	elif swing_t > 0.0 and _mix().blade > 0.0 and _mx_plain():      # взмах сквозь огонь или по воде
		if _mx_hero_in():
			if on != 4:
				_mx_catch(2)
		elif _mx_hot(player.global_position + _look_flat() * 1.1 - Vector3(0, 0.5, 0), 0.7):
			_mx_catch(1)

func _aim_frame(delta: float) -> void:      # оружие уже встало в руку
	super(delta)
	_mx_blade_look(delta)

func _mx_blade_mesh() -> MeshInstance3D:
	var model := tp_root.get_node_or_null("Model") if is_instance_valid(tp_root) else null
	var sk: Skeleton3D = model.get("skel") if model != null else null
	if sk == null:
		return null
	for p: String in ["WeaponHand/Mesh", "WeaponBack/Mesh"]:
		var mi := sk.get_node_or_null(p) as MeshInstance3D
		if mi != null and mi.is_visible_in_tree() and mi.mesh != null:
			return mi
	return null

# огонь на клинке, капли, искры, пыльца
func _mx_blade_look(delta: float) -> void:
	var el := _mx_lent("") if _mx_on() and player != null and _live() and _mx_plain() else 0
	var mi := _mx_blade_mesh() if el > 0 else null
	if mi == null:
		el = 0
	var hand_on := mi != null and mi.get_parent().name == "WeaponHand"      # за спиной остаётся только плёнка: с героя ничего не сыплется
	var left := clampf((_mx_lend_t - _t) / 2.0, 0.0, 1.0)      # последние две секунды слабеет
	for i in 3:
		if el == 1 and _mxb_beds.size() <= i:
			_mxb_beds.append(FlameBed.blade(0.42 - 0.06 * i))
			world_root.add_child(_mxb_beds[i])
		if _mxb_beds.size() > i:
			if not is_instance_valid(_mxb_beds[i]):
				_mxb_beds.clear()
				break
			_mxb_beds[i].visible = el == 1 and hand_on
	_mxb_film(mi, el, left)
	if el == 0 or not hand_on:
		return
	var b := (mi.get_parent() as Node3D).global_position
	var a := mi.global_transform * _mxb_tip(mi, b)
	if el == 1:
		for i in _mxb_beds.size():
			if _mxb_beds[i].get_parent() != mi:      # едет вместе с клинком: во взмахе не отстаёт
				_mxb_beds[i].reparent(mi, false)
			_mxb_beds[i].global_transform = Transform3D(Basis.IDENTITY, a.lerp(b, 0.04 + 0.22 * i))
			_mxb_beds[i].heat(left)
		return
	_mxb_t -= delta
	if _mxb_t > 0.0:
		return
	var p := a.lerp(b, randf() * 0.6)
	match el:
		2:
			_mxb_t = randf_range(0.5, 1.1)
			_mx_fx().drip(a if a.y < b.y else a.lerp(b, randf() * 0.5))
		3:
			_mxb_t = 0.3
			_mx_fx().dust(p, 0.16, 0.55 * left)

# кончик клинка: самая далёкая от руки точка модели. Ищется один раз на модель
var _mxb_tip_of: Mesh
var _mxb_tip_at := Vector3.ZERO
func _mxb_tip(mi: MeshInstance3D, hand: Vector3) -> Vector3:
	if _mxb_tip_of != mi.mesh:
		_mxb_tip_of = mi.mesh
		var h := mi.global_transform.affine_inverse() * hand
		var far := -1.0
		for v: Vector3 in mi.mesh.get_faces():
			var q := v.distance_squared_to(h)
			if q > far:
				far = q
				_mxb_tip_at = v
	return _mxb_tip_at

# плёнка стихии: не трогает чужую накладку (заряд удара)
func _mxb_film(mi: MeshInstance3D, el: int, k: float) -> void:
	if is_instance_valid(_mxb_on) and _mxb_on != mi and _mxb_on.material_overlay == _mxb_mat:
		_mxb_on.material_overlay = null
	_mxb_on = mi
	if mi == null:
		return
	if _mxb_mat == null:
		_mxb_mat = ShaderMaterial.new()
		_mxb_mat.shader = load("res://shaders/elem_blade.gdshader")
		_mxb_mat.render_priority = 2      # материал клинка сам полупрозрачный: без этого рисуется поверх плёнки
	_mxb_mat.set_shader_parameter("el", el)
	_mxb_mat.set_shader_parameter("tint", _elm().color(el).lerp(Color.WHITE, 0.35))
	_mxb_mat.set_shader_parameter("k", k)
	_mxb_mat.set_shader_parameter("lum", _mx_fx().lum)
	if mi.material_overlay == null:
		mi.material_overlay = _mxb_mat

# значок стихии на ячейке, пока она на оружии
func _fill_slot(w: Dictionary, it: Dictionary, sel := false) -> void:
	super(w, it, sel)
	if sel and scr == "play" and _elm().icons_items and not it.is_empty() and _mx_plain() and is_same(it, _weapon()) and _mx_lent("") > 0:
		_el_corner(w["p"], _mx_lent(""), 0.6)

# ───── ОГОНЬ: ЦВЕТА И ВЕТЕР ─────

func _fire_params() -> void:
	super()
	_mx_fire_look()

func _mx_fire_look() -> void:
	var d := _fire_def()
	var mat := FlameBed.material()
	for key: String in ["core_color", "flame_color", "tip_color"]:
		mat.set_shader_parameter(key, d.get(key))
	mat.set_shader_parameter("speed", d.fire_speed)
	mat.set_shader_parameter("bright", d.fire_bright)
	mat.set_shader_parameter("solid", d.fire_solid)
	mat.set_shader_parameter("smoke", 0.34 if d.smoke else 0.0)
	mat.set_shader_parameter("flame_t", _fire_pics.mips(d.flame_tex, Color.BLACK))

func _mg_tick(dt: float) -> void:
	if not _mg.is_empty() or not _sparks.is_empty():
		var wa := deg_to_rad(_wdef().sky_cloud_wind)
		var k := clampf(0.3 + 0.15 * sin(_t * 0.5) + absf(_wx_f("wind", 0.0)) * 0.6, 0.0, 1.0)
		_mg_wind = Vector2(sin(wa), -cos(wa)) * k
		var mat := FlameBed.material()
		if mat.get_shader_parameter("flame_t") == null:
			_mx_fire_look()
		mat.set_shader_parameter("wind", _mg_wind)
		mat.set_shader_parameter("lum", 0.18 if surface and _is_night() else 1.0 if surface else 0.35)
	super(dt)
