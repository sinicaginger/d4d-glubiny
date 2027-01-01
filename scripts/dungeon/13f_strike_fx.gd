extends "res://scripts/dungeon/13e4_night_goal.gd"
# ГЛУБИНЫ · подземелье · ЭФФЕКТЫ УДАРОВ (config/strike_fx.tres, StrikeFxDef): когда и где вспыхивает. Рисует scripts/common/strike_fx.gd.
# Цепочка файлов: 01_data → … → 13c_menu → 13d_wheel → 13e_guide → 13e2_next_step → 13e3_goal → 13f_strike_fx → dungeon.gd (каждый расширяет предыдущий).
#
# Здесь только вид: каждая функция сначала зовёт настоящую (super), потом рисует. Новый удар со своим эффектом — так же.
# Тип оружия и вид взмаха берём из боя, если они там есть (_style_id, _fg_form, _chg_now), иначе взмах один на всех — из game_config.

const FX_FILE := "res://config/strike_fx.tres"

var _sfx: StrikeFx
var _sfx_d: StrikeFxDef
var _sfx_sw := 0.0            # swing_t в прошлом кадре
var _sfx_cut := {}            # след, который сейчас ведёт клинок
var _sfx_cut2 := {}           # второй, у завершающего удара
var _sfx_wait := false        # взмах начался, клинок ещё идёт назад
var _sfx_side := 1.0
var _sfx_at := Vector3.ZERO  # где был герой, когда след двигали в последний раз
var _sfx_ms := -9999
var _sfx_hits := 0            # сколько вспышек в этом кадре: по толпе хватит нескольких

func _sfxd() -> StrikeFxDef:
	if _sfx_d == null:
		_sfx_d = load(FX_FILE) as StrikeFxDef if ResourceLoader.exists(FX_FILE) else StrikeFxDef.new()
	return _sfx_d

func _sfx_on() -> bool:
	if not _sfxd().enabled or world_root == null or not world_root.is_inside_tree():
		return false
	if not is_instance_valid(_sfx) or _sfx.is_queued_for_deletion():
		_sfx = StrikeFx.new(_sfxd())
		_sfx.name = "StrikeFx"
		world_root.add_child(_sfx)
		_sfx_cut = {}
		_sfx_cut2 = {}
	_sfx.def = _sfxd()
	return true

func _update_fx(delta: float) -> void:
	super(delta)
	_sfx_hits = 0
	if not _sfx_on():
		if is_instance_valid(_sfx):
			_sfx.clear()
		return
	_sfx.tick(delta)
	_sfx_swing()

# ───── СЛЕД КЛИНКА ─────

func _sfx_kind() -> String:
	if swing_what == "fist":
		return "wide" if combo_step == 2 else "stab"
	var form := int(get("_fg_form")) if get("_fg_form") != null and swing_what == "" else -1
	match form:
		0: return "cut"
		1: return "stab"
		2: return "smash"
		3: return "wide"
	return "smash" if CFG.attack_swing == 0 else "cut"

func _sfx_heavy(w: Dictionary) -> bool:
	return has_method("_style_id") and String(call("_style_id", w)) == "smash" or float(w.get("stun", 0.0)) >= 0.6

func _sfx_last() -> bool:
	return combo_step == 2 and CFG.combo_enabled and CFG.combo_window > 0.0

func _sfx_charge() -> float:
	return float(get("_chg_now")) if get("_chg_now") != null else 0.0

func _sfx_col(w: Dictionary) -> Color:
	var el := String(w.get("ench", ""))
	if el == "" and _mx_lent("") > 0:      # друг поделился стихией (12z9n2_pals.gd)
		el = EL_HIT[_mx_lent("")]
	return _sfx_soft(ELEM[el]) if _sfxd().slash_element and ELEM.has(el) else _sfxd().tint

# цвет стихии — только оттенок, свет остаётся белым
func _sfx_soft(c: Color) -> Color:
	return c.lerp(Color.WHITE, 0.25)

func _sfx_swing() -> void:
	var sw := swing_t
	if sw > _sfx_sw + 0.01:   # новый взмах
		_sfx_drop()
		_sfx_wait = _sfxd().slash and (swing_pending or _sfx_charge() > 0.0) and String(_weapon().get("type", "melee")) == "melee" and _weapon().has("reach")
		var now := Time.get_ticks_msec()
		_sfx_side = -_sfx_side if CFG.strike_alternate and now - _sfx_ms < 1300 else 1.0
		_sfx_ms = now
	_sfx_sw = sw
	var h := clampf(CFG.hero_hit_moment, 0.08, 0.6)
	var p := 1.0 - sw
	# та же кривая, что у руки (hero_strike.gd): след идёт вместе с клинком
	if _sfx_wait and p >= h * 0.55:
		_sfx_wait = false
		_sfx_start()
	if _sfx_cut.is_empty():
		return
	var q := clampf(inverse_lerp(h * 0.55, h, p), 0.0, 1.0)
	var r := clampf(inverse_lerp(h, h * 1.8, p), 0.0, 1.0)
	var go := q * q * 0.55 if p < h else 1.0 - 0.45 * (1.0 - r) * (1.0 - r)
	var step := player.global_position - _sfx_at   # пока клинок идёт, след едет вместе с героем
	_sfx_at = player.global_position
	_sfx.shift(_sfx_cut, step)
	_sfx.shift(_sfx_cut2, step)
	_sfx.lead(_sfx_cut, go)
	_sfx.lead(_sfx_cut2, go * 0.94)
	if go >= 0.999 or sw <= 0.0:
		_sfx_drop()

func _sfx_drop() -> void:
	if is_instance_valid(_sfx):
		_sfx.let_go(_sfx_cut, _sfxd().slash_stay)
		_sfx.let_go(_sfx_cut2, _sfxd().slash_stay * 0.8)
	_sfx_cut = {}
	_sfx_cut2 = {}

func _sfx_rig() -> ProcRig:
	if not is_instance_valid(tp_root) or not tp_root.is_visible_in_tree():
		return null
	for n in tp_root.get_children():
		if n is ProcRig:
			return n
	return null

func _sfx_start() -> void:
	var d := _sfxd()
	var w := _weapon()
	var kind := _sfx_kind()
	var chg := _sfx_charge()
	var last := _sfx_last() or chg > 0.0
	var big := d.slash_finisher if last else 1.0
	var reach := float(w["reach"]) * CFG.hero_reach * d.slash_size * big
	var fwd := _look_flat()
	var up := Vector3.UP
	var right := fwd.cross(up).normalized()
	var at := player.global_position + up * 0.12
	var col := _sfx_col(w)
	_sfx_at = player.global_position
	if kind == "stab":
		if swing_what == "fist":   # кулак идёт на высоте плеча: первый левый, второй правый
			at += up * 0.36 - right * (0.3 if combo_step == 0 else 0.1)
		_sfx_cut = _sfx.stab(at + fwd * 0.3 + right * 0.15, fwd, reach * 1.1, 0.8 if last else 0.6, col)
		_sfx.motes(Transform3D(Basis.IDENTITY, at + fwd * reach), 1, 0.6, 0.6, 0.7, col)
		return
	var rig := _sfx_rig()
	var sd := rig.strike.side if rig != null and rig.strike != null and rig.strike.active() else _sfx_side
	var tilt := 0.0
	var a0 := -2.0
	var a1 := 1.7
	match kind:
		"cut":
			tilt = rig.swing_tilt * 1.2 if rig != null else 0.6
			if CFG.attack_swing == 2:
				tilt = 0.12
		"wide":
			tilt = 0.12
			a0 = -2.3
			a1 = 2.1
		"smash":
			a0 = -1.7
			a1 = 0.75
	var to := -up if kind == "smash" else ((-right if sd > 0.0 else right) * cos(tilt) - up * sin(tilt))   # куда идёт клинок
	var spin := get("_fg_spin") != null and float(get("_fg_spin")) > 0.0
	if spin:   # вихрь: полный круг
		a0 = -PI
		a1 = PI
		to = -right
	var xf := Transform3D(Basis(to, to.cross(fwd) * (-1.0 if to.cross(fwd).y < 0.0 else 1.0), fwd), at)
	_sfx_cut = _sfx.slash(xf, reach, a0, a1, col)
	_sfx.motes(xf, 0, reach, 1.0 if last else 0.7, 1.1 if last else 0.9, col, 0.07, a0, a1)
	if last and not spin:   # завершающий: второй след внутри первого
		_sfx_cut2 = _sfx.slash(xf, reach * 0.74, a0 + 0.2, a1 - 0.15, col)

# ───── ПОПАДАНИЯ ─────

func _hit_enemy(e: Dictionary, base: float, dir: Vector3, push: float, stun := 0.0, elem := "") -> void:
	var en: Variant = e.get("node")
	var at := Vector3.INF
	var hp := float(e.get("hp", 0.0))
	if is_instance_valid(en) and (en as Node3D).is_inside_tree():
		var c := (en as Node3D).global_position + Vector3(0, float(e.get("h", 1.0)) * 0.55, 0)
		var back := player.global_position - c
		back.y = 0.0
		at = c + back.normalized() * minf(float(e.get("rad", 0.4)), back.length() * 0.5)
		at += Vector3(randf_range(-0.12, 0.12), randf_range(-0.12, 0.18), randf_range(-0.12, 0.12))
	super(e, base, dir, push, stun, elem)
	var d := _sfxd()
	var lost := hp - float(e.get("hp", 0.0))
	if at == Vector3.INF or lost <= 0.0 or not d.hit or _sfx_hits >= 5 or not _sfx_on():
		return
	_sfx_hits += 1
	var col := _sfx_soft(ELEM[elem]) if ELEM.has(elem) else d.tint
	var strong := stun >= 0.4 or push >= 9.0
	var s := d.hit_size * (1.35 if strong else 1.0) * clampf(0.75 + float(e.get("h", 1.0)) * 0.2, 0.8, 1.5)
	# игла лежит вдоль удара: дуга слева — в одну сторону, справа — в другую
	_sfx.flash(at, s, d.hit_time * (1.25 if strong else 1.0), col, 0.55 * _sfx_side + randf_range(-0.2, 0.2), 0.6 if strong else 0.3)
	_sfx.motes(Transform3D(Basis.IDENTITY, at), 1, s * 1.1, 0.8 if strong else 0.5, 0.8, col)

func _do_melee_hit() -> void:
	var w := _weapon()
	var heavy := _sfx_heavy(w)
	var go := String(w.get("type", "melee")) == "melee" and w.has("reach") and (heavy or _sfx_last())
	super()
	if go and _sfxd().wave and _live() and player.is_on_floor() and _sfx_on():
		var r := float(w["reach"]) * CFG.hero_reach
		_sfx_wave(_ground(player.global_position + _look_flat() * r * 0.62), (2.5 if heavy else 1.5) * (1.2 if heavy and _sfx_last() else 1.0), heavy)

func _sfx_wave(at: Vector3, r: float, heavy: bool) -> void:
	var d := _sfxd()
	r *= d.wave_size
	_sfx.wave(at, r, 0.35 + r * 0.22, 0.7 if heavy else 0.55, d.tint)
	if heavy:
		_sfx.motes(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.2, 0)), 2, r, 1.0, 1.1, d.tint)

func _hurt_player(amount: float, from_pos: Vector3, src: Dictionary = {}, blockable := true) -> void:
	var hp := player_hp
	super(amount, from_pos, src, blockable)
	if player_hp >= hp - 0.5 or not _sfxd().hurt or not _live() or not _sfx_on():
		return
	var to := from_pos - player.global_position
	to.y = 0.0
	_sfx.flash(player.global_position + to.normalized() * 0.35 + Vector3(0, 0.15, 0), _sfxd().hit_size * 0.8, _sfxd().hit_time, _sfxd().hurt_color, randf_range(-0.8, 0.8), 0.3)

func _kick() -> void:
	var was := kick_cd
	super()
	if kick_cd <= was or not _sfxd().kick or not _live() or not _sfx_on():
		return
	var fwd := _look_flat()
	var at := player.global_position + fwd * 1.1 - Vector3(0, 0.35, 0)
	_sfx.flash(at, 0.8, 0.35, _sfxd().tint, 0.0, 1.0, 0.0)

func _parry_ring() -> void:
	super()
	if _sfxd().hit and _sfx_on():
		var at := player.global_position + _look_flat() * 0.9 + Vector3(0, 0.6, 0)
		_sfx.flash(at, _sfxd().hit_size * 1.5, 0.5, _sfxd().tint, 0.0, 1.0)
		_sfx.motes(Transform3D(Basis.IDENTITY, at), 1, 1.6, 1.0, 1.0, _sfxd().tint)

# ───── ВРАГ ПОБЕЖДЁН ─────

func _death_soft() -> bool:
	return CFG.death_puff and _sfxd().gone < 2 and _sfx_on()

func _death_bits(pos: Vector3, e: Dictionary) -> void:
	if bool(e.get("fell", false)) or not _death_soft():
		super(pos, e)

# тело исчезает чешуйка за чешуйкой в своём размере, а чешуйки подхватывает ветер
func _death_pop(e: Dictionary) -> void:
	if not _death_soft():
		super(e)
		return
	var d := _sfxd()
	var en: Node3D = e["node"]
	var h := float(e["h"]) * en.scale.y
	var feet := Vector3(0, float(e.get("y", 0.0)), 0)
	var wide := clampf(float(e.get("rad", 0.4)) * en.scale.x, h * 0.3, h * 0.7)
	var turn := randf() * TAU
	var wind := Vector3(cos(turn), 0.0, sin(turn))
	var style := 1 - d.gone   # в шейдерах: 0 — лепестки, 1 — пепел
	var mats: Array[ShaderMaterial] = MeltAway.start(en, {"mlt_style": style, "mlt_size": Vector2(wide, h), "mlt_wind": wind, "mlt_at": en.global_position + feet})
	for k: String in ["plate", "hpbar"]:
		if is_instance_valid(e.get(k)):
			(e[k] as Node3D).hide()
	var tw := en.create_tween()
	tw.tween_method(func(k: float) -> void:
		for m in mats:
			m.set_shader_parameter("mlt_k", k)
			m.set_shader_parameter("mlt_at", en.global_position + feet), 0.0, 1.01, d.gone_time)
	tw.tween_callback(en.hide)
	if en.global_position.distance_squared_to(player.global_position) < 80.0 * 80.0:
		_sfx.flakes(en.global_position + feet, Vector2(wide, h), d.gone_time, wind * d.gone_wind, style, e["base_color"])

# ───── ЛЕТЯЩЕЕ И ВЗРЫВЫ ─────

func _spawn_proj(pos: Vector3, dir: Vector3, spd: float, fp: bool, dmg: float, col: Color, big := 1.0, ex: Dictionary = {}) -> void:
	super(pos, dir, spd, fp, dmg, col, big, ex)
	if projectiles.is_empty() or not _sfxd().trail or not _sfx_on():
		return
	var n: Variant = projectiles[-1]["node"]
	if not is_instance_valid(n):
		return
	var arrow := String(ex.get("elem", "")) == "arrow"
	_sfx.trail(n, (0.45 if arrow else 0.75) * clampf(big, 0.6, 2.0), _sfxd().trail_length * (1.0 if arrow else 0.7), _sfxd().tint if arrow and fp else _sfx_soft(col))

func _throw_weapon() -> void:
	var was := _flying.size()
	var it: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	super()
	if _flying.size() > was and _sfxd().trail and _sfx_on():
		_sfx.trail(_flying[-1]["node"], 0.8, _sfxd().trail_length, _sfx_col(it))

func _explode(pos: Vector3, who := "взрыв") -> void:
	_sfx_boom(pos + Vector3(0, 0.5, 0), 3.2, Color(1.0, 0.72, 0.2))
	super(pos, who)

func _blast(pos: Vector3, dmg: float, rad: float, col: Color) -> void:
	_sfx_boom(pos, rad * 0.8, col)
	super(pos, dmg, rad, col)

func _sfx_boom(at: Vector3, r: float, col: Color) -> void:
	if not _sfxd().boom or not _sfx_on():
		return
	var c := _sfx_soft(col)
	var up := at + Vector3(0, r * 0.25, 0)
	_sfx.flash(up, r * 1.5, 1.0, col.lerp(Color.WHITE, 0.1), 0.0, 0.0, 0.0, 3.2)   # тёплое облако света
	_sfx.flash(up, r * 1.7, 0.6, c, 0.0, 1.0, 1.0, 1.6)
	_sfx.wave(_ground(at), r * 1.2, 0.5 + r * 0.3, 0.8, c)
	_sfx.motes(Transform3D(Basis.IDENTITY, at), 1, r * 1.3, 3.0, 1.3, c, 0.10)

# шейдеры эффектов — под экраном загрузки, вместе со всеми
func _fx_list() -> Array:
	return super() + StrikeFx.warm_list() + AskFx.warm_list() + _sfx_melt_list() + SleepRig.warm_list()

# тающие двойники шейдеров, которыми нарисованы враги
func _sfx_melt_list() -> Array:
	var quad := QuadMesh.new()
	var out := []
	for lit: bool in [true, false]:
		out.append([_mob_mat(lit, false), null])
	for f: String in ["anime_mob", "night_beast", "tear_eye"]:
		out.append([load("res://shaders/%s.gdshader" % f), null])
	if AnimeBody.conf().mobs:
		out.append([load("res://shaders/beast.gdshader"), quad])
	return out.map(func(it: Array) -> Array:
		var m := ShaderMaterial.new()
		m.shader = MeltAway.shader_of(it[0] if it[0] is Shader else (it[0] as ShaderMaterial).shader)
		return [m, it[1]])
