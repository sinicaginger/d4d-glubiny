extends "res://scripts/dungeon/11a2_parry_cue.gd"
# ГЛУБИНЫ · БОЙ КАК В CUBE WORLD, сторона героя (config/fight.tres, FightDef): заряженный удар из синей полоски, дешёвые удары,
# своя серия у каждого типа оружия (config/weapon_styles), счётчик попаданий. Приёмы врагов — 11a4_moves.gd.
# Каждая часть выключается своей галочкой, тогда здесь всё пропускает дальше, как было.

const FIGHT_FILE := "res://config/fight.tres"
const STYLES := "res://config/weapon_styles/%s.tres"
const STYLE_IDS := ["", "blade", "thrust", "quick", "smash", "great", "whip"]   # по порядку WeaponDef.style
const BY_ICON := {"spear": "thrust", "dagger": "quick", "mace": "smash", "hammer": "smash", "axe": "great"}
const VORTEX := 0
const DASH := 1
const FLURRY := 2
const SLAM := 3
const WAVE := 4
const PULL := 5

var chg_k := 0.0            # сколько заряжено, доля полоски 0…1
var chg_on := false         # заряжает прямо сейчас
var _chg_vis := 0.0         # поза и свет замаха, плавно
var _chg_was := false       # левая кнопка была нажата в прошлом кадре
var _chg_latch := false     # это нажатие умеет заряжать (полоска была не пустая)
var _chg_lock := false      # обычный удар этого нажатия уже был
var _chg_at := -9            # в каком кадре начался последний обычный удар
var _chg_now := 0.0         # заряд удара, который сейчас летит
var _chg_from := Vector3.ZERO
var _chg_dir := Vector3.FORWARD
var _chg_more := 0          # сколько ударов «града» осталось
var _chg_more_t := 0.0
var _chg_part := 0.0
var _chg_told := false
var _fg_on := false         # идёт расчёт удара героя: урон, счёт и заряд считаются здесь
var _fg_k := 1.0
var _fg_chg := 0.0
var _fg_seen := {}          # кого этот удар уже задел
var _w_over := {}           # оружие с поправкой на шаг серии
var _fg_time := 1.0         # во сколько раз быстрее идёт взмах
var _fg_form := -1          # вид взмаха (hero_strike.gd), −1 — как в game_config
var _fg_spin := 0.0         # сколько оборотов сделать за взмах
var streak := 0
var _streak_t := 0.0
var _streak_pop := 0.0
var _streak_ago := 9.0    # сколько прошло с последнего попадания
var _streak_a := 0.0      # насколько счёт виден
var _streak_lost := 0.0
var _streak_cv: Control
var _glow_m: StandardMaterial3D
var _fight_d: FightDef
var _fight_off: FightDef
var _fight_md := ""
var _fight_t := 0.0
var _sty_by := {}           # название оружия → тип

func _fd() -> FightDef:
	if _fight_d == null:
		_fight_d = load(FIGHT_FILE) as FightDef if ResourceLoader.exists(FIGHT_FILE) else FightDef.new()
	if _fight_d.on:
		return _fight_d
	if _fight_off == null:   # общая галочка снята: прежний бой
		_fight_off = FightDef.new()
		for k: String in ["charge_on", "light_on", "moves_on", "styles_on", "streak_on", "live_on"]:
			_fight_off.set(k, false)
		_fight_off.moves_small = true
	return _fight_off

# fight.tres поменяли в редакторе при запущенной игре (из P он меняется сразу)
func _fight_hot(delta: float) -> void:
	_fight_t += delta
	if _fight_t < 1.0:
		return
	_fight_t = 0.0
	if not OS.has_feature("editor"):
		return
	var md := FileWatch.md5(FIGHT_FILE)
	if _fight_md != "" and md != _fight_md:
		Game.reread(FIGHT_FILE)
	_fight_md = md

# ───── ТИП ОРУЖИЯ ─────

func _style_id(w: Dictionary) -> String:
	if _sty_by.is_empty():
		for f: String in Game._list_res("res://config/weapons"):
			var d := load(f) as WeaponDef
			if d != null:
				_sty_by[d.title] = d
	if not w.has("n"):
		return "quick" if not w.has("icon") else BY_ICON.get(String(w["icon"]), "blade")   # кулаки
	var wd: WeaponDef = _sty_by.get(String(w["n"]))
	if wd != null and wd.style > 0:
		return STYLE_IDS[wd.style]
	return BY_ICON.get(wd.icon if wd != null else String(w.get("icon", "")), "blade")

func _style(w: Dictionary) -> WeaponStyleDef:
	if not _fd().styles_on:
		return null
	var p := STYLES % _style_id(w)
	return load(p) as WeaponStyleDef if ResourceLoader.exists(p) else null

func _weapon() -> Dictionary:
	return _w_over if not _w_over.is_empty() else super()

# чем можно ударить с зарядом: "melee", "bow" или ""
func _chg_what() -> String:
	if not _fd().charge_on or _ro_on() or driving or riding or climbing or wall_on or swimming or sitting or get("rope_on") == true or scr != "play" or big_map or player_hp <= 0.0:
		return ""
	var it: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	if it.is_empty():
		return "melee"
	if String(it["slot"]) != "weapon" or it.has("keep"):
		return ""
	var t := String(it.get("type", "melee"))
	return t if t == "melee" or (t == "bow" and _phys().enabled) else ""

# перед героем дерево или жила, а врагов рядом нет
func _chg_work(w: Dictionary) -> bool:   # кнопку держат, чтобы работать подряд, — заряд не мешает
	if not w.has("reach") or not surface or not world_on or not lock_e.is_empty() or _foe_near(8.0):
		return false
	var reach := float(w["reach"])
	if not (call("_mng_aim", reach * CFG.hero_reach + float(call("_mng").reach)) as Dictionary).is_empty():
		return true
	return bool(call("_axe_on")) and float(call("_axe_power", w)) > 0.0 and (call("_axe_find", reach * CFG.hero_reach + float(call("_axed").reach)) as Vector2i).x >= 0

# ───── ПОЛОСКА И ВЫНОСЛИВОСТЬ (зовёт dungeon.gd) ─────

# сама синяя полоска растёт, только когда она нужна посоху или умениям; иначе её наполняют попадания
func _mana_own() -> float:
	if not _fd().charge_on or bool(call("_skills_on")):
		return 1.0
	var it: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	return 1.0 if String(it.get("type", "")) == "magic" else 0.0

func _tire_k() -> float:
	return _fd().light_cost if _fd().light_on else 1.0

func _tire_free() -> bool:
	return _fd().light_on

func _chg_walk() -> float:
	return _fd().charge_walk if chg_on and aim_k <= 0.0 else 1.0

func _swing_k() -> float:
	return _fg_time

# полоска показывает, сколько останется
func _mana_shown() -> float:
	return maxf(0.0, mana - (chg_k * max_mana if chg_on else 0.0))

func _fill(k: float) -> void:
	var was := mana / maxf(1.0, max_mana)
	mana = minf(max_mana, mana + k * max_mana)
	if not _chg_told and was < _fd().charge_from and mana / maxf(1.0, max_mana) >= _fd().charge_from and _phys().hints:
		_chg_told = true
		_say("Синяя полоска полна. Долгое нажатие левой кнопки: сильный удар, он оглушает", 5.0)

# ───── ВВОД ─────

func _aim_tick(delta: float, lmb: bool, rmb: bool, f: bool) -> bool:
	_fight_hot(delta)
	var fd := _fd()
	var hk := _hero_k()
	var what := _chg_what()
	var part := mana / maxf(1.0, max_mana)
	_streak_t = maxf(0.0, _streak_t - delta)
	if _streak_t <= 0.0:
		streak = 0
	if lmb and not _chg_was:
		_chg_latch = what == "melee" and part >= fd.charge_from and _throw_t < 0.0 and not _chg_work(super._weapon())
		_chg_lock = _chg_latch and Engine.get_physics_frames() - _chg_at <= 1   # удар уже начался по самому нажатию
	_chg_was = lmb
	if not lmb and not chg_on:
		_chg_latch = false
		_chg_lock = false
	var free := what != "" and dodge_t <= 0.0 and guard_break <= 0.0
	var go := false
	if what == "melee":
		if rmb or f or blocking:
			_chg_latch = false   # поднял щит — передумал, полоска цела
		go = free and lmb and _chg_latch and _chg_lock and swing_t <= 0.0 and not swing_pending and _chg_more <= 0
		if free and lmb and _chg_latch and _chg_lock and swing_t > 0.0 and not swing_pending:
			_fg_time = 3.0   # держит дальше — рука быстрее возвращается в новый замах
	elif what == "bow":
		go = free and _drawing and draw_k >= 1.0 and part >= fd.charge_from and lmb and not f
	if go:
		if not chg_on:
			chg_on = true
			chg_k = 0.0
			Audio.play("enemy_windup", player.global_position, -10.0, 1.6)
		var top := minf(1.0, part)
		var was := chg_k
		chg_k = minf(top, chg_k + delta * hk / maxf(0.05, fd.charge_time))
		if was < top and chg_k >= top:
			_full_draw()
			Audio.play("spark", player.global_position, -8.0, 1.3)
		if what == "melee" and not _own_way():
			face_t = maxf(face_t, 0.12)
	elif chg_on and what == "melee" and free and not lmb and _chg_latch:
		chg_on = false
		if chg_k >= fd.charge_from * 0.6:
			_chg_strike(chg_k)
		_chg_latch = false
		chg_k = 0.0
	var on := chg_on
	var out := super(delta, lmb, rmb, f)   # здесь же вылетает стрела, пока chg_k ещё помнит заряд
	if on and not go:
		chg_on = false
		chg_k = 0.0
	_chg_vis = move_toward(_chg_vis, 1.0 if chg_on and what == "melee" else 0.0, delta * hk * 7.0)
	if _chg_more > 0:
		_chg_more_t -= delta * hk
		if _chg_more_t <= 0.0:
			_chg_stab()
	if swing_t <= 0.0 and not swing_pending and _chg_more <= 0:
		_fg_time = 1.0
		_fg_spin = 0.0
	return out

func _attack() -> void:
	if _chg_lock or chg_on or _chg_more > 0:
		return   # этим нажатием уже ударил: дальше — заряд
	var held: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	var mine := (held.is_empty() or String(held["slot"]) == "weapon") and String(super._weapon().get("type", "melee")) == "melee"
	var was := attack_cd
	if mine:
		var step := (combo_step + 1) % 3 if CFG.combo_enabled and CFG.combo_window > 0.0 and Time.get_ticks_msec() <= combo_last else 0
		_w_over = _styled(super._weapon(), step)
	super()
	_w_over = {}
	if mine and swing_pending and attack_cd > was:
		_chg_now = 0.0
		_fg_look(combo_step)
		_chg_lock = _chg_latch
		_chg_at = Engine.get_physics_frames()

# вид и скорость взмаха по шагу серии
func _fg_look(step: int) -> void:
	_fg_form = -1
	_fg_time = 1.0
	_fg_spin = 0.0
	var s := _style(super._weapon())
	if s == null:
		return
	var l := "abc"[clampi(step, 0, 2)]
	_fg_form = int(s.get(l + "_look"))
	_fg_time = 1.0 / maxf(0.2, float(s.get(l + "_time")))
	_fg_spin = 1.0 if _fg_form == 4 else 0.0

func _styled(w: Dictionary, step: int) -> Dictionary:
	var s := _style(w)
	if s == null:
		return {}
	var l := "abc"[clampi(step, 0, 2)]
	var o := w.duplicate()
	o["cd"] = float(w["cd"]) * float(s.get(l + "_time"))
	o["reach"] = float(w.get("reach", 2.0)) * float(s.get(l + "_reach"))
	o["arc"] = clampf(float(w.get("arc", 0.45)) - float(s.get(l + "_wide")), -1.0, 0.95)
	if step == 2 and float(o["arc"]) > 0.0:
		o["arc"] = minf(0.9, float(o["arc"])) / 1.3   # третий удар в 11_combat.gd сужает дугу в 1.3 раза: узким уколом не попасть
	o["push"] = float(w.get("push", 1.0)) * float(s.get(l + "_push"))
	o["stun"] = float(w.get("stun", 0.0)) + float(s.get(l + "_stun"))
	return o

# ───── УДАР ─────

func _streak_k() -> float:
	return 1.0 + minf(_fd().streak_max, float(streak) * _fd().streak_add) if _fd().streak_on else 1.0

func _streak_up() -> void:
	if not _fd().streak_on:
		return
	streak += 1
	_streak_t = _fd().streak_time
	_streak_pop = 1.0
	_streak_ago = 0.0
	_streak_a = 1.0

func _streak_miss() -> void:
	if streak > 1:
		_streak_lost = 1.0
	streak = 0

func _chg_power(k: float) -> float:
	return lerpf(_fd().charge_low, _fd().charge_full, clampf(k, 0.0, 1.0))

# отпустил кнопку: замах уже набран, летит заряженный удар
func _chg_strike(k: float) -> void:
	var w := super._weapon()
	var s := _style(w)
	mana = maxf(0.0, mana - k * max_mana)
	face_own = NAN
	if _own_way():
		_turn_to_hit(maxf(float(w.get("reach", 2.0)) * CFG.hero_reach, s.charge_reach if s != null else 3.0))
	else:
		if _orbit_on() and CFG.tp_face_on_attack:
			player.rotation.y = _face_yaw()
		face_t = 0.6
	_chg_now = k
	_chg_dir = _look_flat()
	_chg_from = player.global_position
	combo_step = 0
	combo_last = 0
	var kind := s.charge if s != null else SLAM
	_fg_form = {VORTEX: 3, DASH: 1, FLURRY: 1, SLAM: 2, WAVE: 2, PULL: 3}[kind]
	_fg_spin = 1.0 if kind == VORTEX else 0.0
	_fg_time = 1.0
	_chg_part = 1.0
	attack_cd = maxf(0.45, float(w["cd"]) * 0.9)
	swing_t = 1.0
	Audio.play("swing", player.global_position, 2.0, 0.75)
	Audio.voice("attack", player.global_position, true)
	if kind == DASH:
		knock += _chg_dir * sqrt(2.0 * 14.0 * s.charge_reach * 0.75)
		iframes = maxf(iframes, 0.3)
	if kind == FLURRY:
		_chg_more = 5
		_chg_more_t = 0.0
		_chg_part = 1.0 / 5.0
		attack_cd = 0.7
		return
	swing_pending = true

# один удар из «града»
func _chg_stab() -> void:
	_chg_more -= 1
	_chg_more_t = 0.09
	_fg_form = 1 if _chg_more % 2 == 0 else 0
	_fg_time = 2.2
	swing_t = 1.0
	_do_melee_hit()
	if _chg_more <= 0:
		_chg_now = 0.0

func _do_melee_hit() -> void:
	var w := super._weapon()
	if String(w.get("type", "melee")) != "melee" or not w.has("reach"):
		super()
		return
	var s := _style(w)
	var k := _chg_now
	_fg_seen = {}
	_fg_chg = k
	_fg_k = _streak_k()
	if k > 0.0:
		_fg_k *= _chg_power(k) * (s.charge_damage if s != null else 1.0) * _chg_part
		_w_over = w.duplicate()
		_w_over["stun"] = maxf(0.01, float(w.get("stun", 0.0)))
		if s != null and s.charge == VORTEX:
			_w_over["arc"] = -1.0
			_w_over["reach"] = s.charge_reach
	else:
		_w_over = _styled(w, combo_step)
		var l := "abc"[clampi(combo_step, 0, 2)]
		_fg_k *= float(s.get(l + "_damage")) if s != null else 1.0
	_fg_on = true
	super()
	if k > 0.0 and _live():
		_chg_land(w, s, k)
	_fg_on = false
	_w_over = {}
	if _chg_more <= 0:
		_chg_now = 0.0
	if not _fg_seen.is_empty():
		_streak_up()
		if k <= 0.0 and _fd().charge_on:
			_fill(_fd().hit_fills * clampf(float(w["cd"]) / 0.7, 0.6, 1.6))
	elif streak > 0 and k <= 0.0 and _foe_near(8.0):
		_streak_miss()   # рубишь дерево или машешь в пустом поле — не промах
	_fg_chg = 0.0
	_fg_k = 1.0

func _foe_near(r: float) -> bool:
	for e: Dictionary in enemies:
		if is_instance_valid(e["node"]) and bool(e["aggro"]) and float(e["hp"]) > 0.0 and (e["node"] as Node3D).global_position.distance_to(player.global_position) < r:
			return true
	return false

# по кому прошёлся заряд дальше обычного взмаха и какой след остался на земле
func _chg_land(w: Dictionary, s: WeaponStyleDef, k: float) -> void:
	var kind := s.charge if s != null else SLAM
	var reach := s.charge_reach if s != null else 3.0
	var pp := player.global_position
	var look := _look_flat()
	var sh := {"k": 0, "c": pp, "d": look, "r": reach, "w": 1.6, "a": 0.6}
	match kind:
		DASH:
			sh = {"k": 1, "c": _chg_from, "d": _chg_dir, "r": reach, "w": s.charge_width, "a": 0.0}
		FLURRY:
			sh = {"k": 2, "c": pp, "d": look, "r": reach, "w": 0.0, "a": 0.5}
		SLAM:
			sh["c"] = pp + look * minf(1.6, reach * 0.4)
		WAVE:
			sh = {"k": 1, "c": pp, "d": look, "r": reach, "w": s.charge_width, "a": 0.0}
		PULL:
			sh = {"k": 2, "c": pp, "d": look, "r": reach, "w": 0.0, "a": 0.75}
	var dmg := (float(w["dmg"]) + _dmg_up(w)) * CFG.hero_damage * (1.0 + float(S.get("melee", 0.0)))
	for e: Dictionary in enemies.duplicate():
		if not is_instance_valid(e["node"]) or _fg_seen.has((e["node"] as Node3D).get_instance_id()) or bool(e.get("under", false)):
			continue
		var ep := (e["node"] as Node3D).global_position
		if absf(ep.y - float(e["y"]) - (pp.y - 0.9)) < 2.4 and GroundMark.inside(sh, ep, float(e["rad"])) and _los(pp, ep + Vector3(0, float(e["h"]) * 0.5, 0)):
			_hit_enemy(e, dmg, ep - (pp if kind != SLAM else sh["c"] as Vector3), 6.0, 0.01, String(w.get("ench", "")))
	var col := s.charge_color if s != null else Color(0.62, 0.86, 1.0)
	var foot := pp - Vector3(0, 0.9, 0)
	if kind != FLURRY or _chg_more % 2 == 0:
		var h := func(p: Vector3) -> float: return _ground(Vector3(p.x, foot.y, p.z)).y
		var m := GroundMark.build(sh, h, col)
		world_root.add_child(m)
		GroundMark.flash(m, 0.3 + 0.25 * k)
	for i in int(6 + 12 * k):
		var p := GroundMark.at(sh, sqrt(randf()), randf())
		_burst(Vector3(p.x, foot.y + 0.3, p.z), col, 2, 3.0 + 2.0 * k)
	if kind == SLAM or kind == WAVE:
		Audio.play("land_hard", pp, 0.0, 0.8)
	if not _fg_seen.is_empty():
		_hitstop(0.05 + 0.05 * k if kind != FLURRY else 0.02)
	shake = maxf(shake, (0.14 + 0.2 * k) * (0.4 if kind == FLURRY else 1.0))

func _hit_enemy(e: Dictionary, base: float, dir: Vector3, push: float, stun := 0.0, elem := "") -> void:
	if not _fg_on or bool(e.get("under", false)):
		super(e, base, dir, push, stun, elem)
		return
	var en: Node3D = e["node"]
	_fg_seen[en.get_instance_id()] = true
	base *= _fg_k
	if _fg_chg <= 0.0:
		super(e, base, dir, push, stun, elem)
		return
	var fd := _fd()
	var s := _style(super._weapon())
	var bow := String(super._weapon().get("type", "melee")) == "bow"
	stun = maxf(stun, fd.charge_stun * lerpf(0.35, 1.0, _fg_chg) * (s.charge_stun if s != null and not bow else 1.0))
	push = 6.0
	if s != null and not bow:
		push = s.charge_push
		if s.charge == PULL:   # к себе, но не в себя
			dir = player.global_position - en.global_position
			dir.y = 0.0
			push = sqrt(2.0 * 18.0 * maxf(0.0, dir.length() - 1.4 - float(e["rad"]))) / maxf(0.2, 1.0 - float(e.get("poise", 0.0)) * 0.8)
	e["guard_down"] = maxf(float(e.get("guard_down", 0.0)), 2.0)   # щит врага заряд сносит
	_shell_break(e)
	super(e, base, dir, push, stun, elem)
	# огромные и хозяева от обычного оглушения не останавливаются, а от заряда — ненадолго
	if (float(e.get("poise", 0.0)) >= 0.75 or String(e["kind"]) == "boss") and float(e.get("chg_rest", 0.0)) <= _t:
		e["chg_rest"] = _t + fd.big_rest
		e["stun"] = maxf(float(e["stun"]), fd.charge_stun_big * lerpf(0.4, 1.0, _fg_chg))
		e["state"] = "chase"
		e["token"] = false

func _shell_break(_e: Dictionary) -> void:
	pass   # → 11a4_moves.gd

# ───── ЛУК ─────

func _fire(from: Vector3, dir: Vector3, spd: float, dmg: float, col: Color, size: float, elem: String, pierce: int, spread: float, n: int, extra: Dictionary = {}) -> void:
	if elem == "arrow" and n > 1:
		extra = extra.merged({"many": true})
	if _shot_k > 0.0 and chg_on and chg_k >= _fd().charge_from * 0.6:
		mana = maxf(0.0, mana - chg_k * max_mana)
		dmg *= lerpf(1.0, _chg_power(chg_k), 0.8)
		pierce += 3
		size *= 1.8
		spd *= 1.15
		col = Color(0.55, 0.85, 1.0)
		extra = extra.merged({"chg": chg_k})
		Audio.play("shoot", player.global_position, 2.0, 0.7)
		shake = maxf(shake, 0.14)
	super(from, dir, spd, dmg, col, size, elem, pierce, spread, n, extra)

func _arrow_hit(p: Dictionary, e: Dictionary, at: Vector3, vel: Vector3) -> void:
	var first := not p.has("s_hit")
	p["s_hit"] = true
	_fg_on = true
	_fg_seen = {}
	_fg_k = _streak_k()
	_fg_chg = float(p.get("chg", 0.0))
	super(p, e, at, vel)
	if _fg_chg > 0.0:
		_burst(at, Color(0.55, 0.85, 1.0), 14, 5.0)
		_hitstop(0.05)
	_fg_on = false
	if first and not _fg_seen.is_empty():
		_streak_up()
		if _fg_chg <= 0.0 and _fd().charge_on:
			_fill(_fd().arrow_fills * (0.5 if p.has("many") else 1.0))
	_fg_k = 1.0
	_fg_chg = 0.0

func _stick_arrow(p: Dictionary, pos: Vector3, vel: Vector3) -> void:
	if p.has("aimed") and not p.has("s_hit") and not p.has("many") and streak > 0:
		_streak_miss()
	super(p, pos, vel)

# ───── ВИД ─────

# что показать телом героя (hero_strike.gd): вид взмаха и набранный замах. Зовёт dungeon.gd
func _fight_pose(st: HeroStrike) -> void:
	st.form = _fg_form if swing_t > 0.0 else -1
	st.charge = _chg_vis
	if _chg_vis > 0.0 and swing_t <= 0.0:
		var s := _style(super._weapon())
		st.kind = HeroStrike.SLASH
		st.form = {VORTEX: 3, DASH: 1, FLURRY: 1, SLAM: 2, WAVE: 2, PULL: 3}[s.charge if s != null else SLAM]
	if _chg_now > 0.0:
		st.power = maxf(st.power, 1.0 + 0.7 * _chg_now)

func _weapon_out() -> bool:
	return _chg_vis > 0.0

# оборот вокруг себя во время взмаха, рад
func _spin_yaw() -> float:
	if _fg_spin <= 0.0 or swing_t <= 0.0:
		return 0.0
	return TAU * _fg_spin * smoothstep(0.08, 0.62, 1.0 - swing_t)

func _aim_grip(mi: MeshInstance3D, hand: Node3D, fit: Transform3D, size: float, mirror: bool, bow: bool) -> void:
	super(mi, hand, fit, size, mirror, bow)
	# укол: остриё смотрит вперёд, а не вверх
	var form := _fg_form if swing_t > 0.0 else -1
	if _chg_vis > 0.0 and swing_t <= 0.0:
		var s := _style(super._weapon())
		form = 1 if s != null and s.charge in [DASH, FLURRY] else -1
	var on := aim_k <= 0.0 and not bow and form == 1
	if on:
		var p := 1.0 - swing_t
		var k := _chg_vis if swing_t <= 0.0 else smoothstep(0.0, 0.1, p) * (1.0 - smoothstep(0.65, 0.95, p))
		var f := (_look_flat() + Vector3(0, -0.12, 0)).normalized()
		var side := f.cross(Vector3.UP).normalized()
		var m := -1.0 if mirror else 1.0
		var pic := Basis(Vector3(m, 1, 0).normalized(), Vector3(-1, m, 0).normalized(), Vector3.BACK)
		var b := Basis(f, side, f.cross(side)) * pic.transposed()
		var q := (mi.global_transform * fit.affine_inverse()).basis.orthonormalized().get_rotation_quaternion().slerp(b.orthonormalized().get_rotation_quaternion(), k)
		mi.global_transform = Transform3D(Basis(q).scaled(Vector3.ONE * size), hand.global_position) * fit

func _glow_mat() -> StandardMaterial3D:
	if _glow_m == null:
		_glow_m = StandardMaterial3D.new()
		_glow_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glow_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_glow_m.grow = true
	return _glow_m

# оружие светится, пока заряжаешь
func _glow_frame() -> void:
	var sk: Skeleton3D = null
	if tp_root != null and is_instance_valid(tp_root) and tp_root.get_node_or_null("Model") != null:
		sk = tp_root.get_node("Model").get("skel")
	if sk == null:
		return
	var mi := sk.get_node_or_null("WeaponHand/Mesh") as MeshInstance3D
	var k := maxf(_chg_vis * (0.35 + 0.65 * chg_k), _chg_now if swing_t > 0.0 else 0.0)
	if chg_on and aim_k > 0.0:
		k = chg_k
	if mi == null:
		return
	if k <= 0.01:
		if mi.material_overlay == _glow_m and _glow_m != null:
			mi.material_overlay = null
		return
	_glow_mat()
	var s := _style(super._weapon())
	var col := s.charge_color if s != null and String(super._weapon().get("type", "melee")) == "melee" else Color(0.55, 0.85, 1.0)
	_glow_m.albedo_color = Color(col, k * (0.75 + 0.25 * sin(_t * 22.0) if chg_k >= 0.99 else 0.8))
	# чуть толще самого оружия, иначе у длинного древка свет прячется под его же гранями
	_glow_m.grow_amount = mi.get_aabb().get_longest_axis_size() * 0.008
	mi.material_overlay = _glow_m
	if chg_on and randf() < 0.35 + 0.5 * chg_k:
		_burst(mi.global_transform * mi.get_aabb().get_center(), col, 1, 1.2)

func _aim_frame(delta: float) -> void:
	super(delta)
	_glow_frame()
	_streak_pop = maxf(0.0, _streak_pop - delta * 5.0)
	_streak_lost = maxf(0.0, _streak_lost - delta * 2.0)
	# надпись гаснет раньше, чем забывается сам счёт: вскоре после удара, а если врагов рядом не осталось — сразу
	_streak_ago += delta
	if _streak_ago > 0.4 and _streak_a > 0.0 and (_streak_ago > _fd().streak_seen or not _foe_near(14.0)):
		_streak_a = maxf(0.0, _streak_a - delta * 4.0)
	if hud_layer == null:
		return
	if _streak_cv == null:
		_streak_cv = Control.new()
		_streak_cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_streak_cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		_streak_cv.draw.connect(_streak_draw)
		hud_layer.add_child(_streak_cv)
	var show_it := scr == "play" and not ui_hidden and ((streak > 1 and _streak_a > 0.0 and _fd().streak_show and _fd().streak_on) or chg_on)
	_streak_cv.visible = show_it
	if show_it:
		_streak_cv.queue_redraw()

func _streak_draw() -> void:
	var sz := _streak_cv.size
	if chg_on:   # дуга заряда: у лука вокруг прицела, у меча рядом с героем
		var c := sz * 0.5
		var r := _phys().cross_size + 12.0
		if aim_k <= 0.0 and tp_on:
			var at := player.global_position + Vector3(0, 0.75, 0) + cam.global_transform.basis.x * 0.75
			if not cam.is_position_behind(at):
				c = cam.unproject_position(at) * sz / get_viewport().get_visible_rect().size
				r = clampf(sz.y * 0.13 / maxf(1.5, cam.global_position.distance_to(at)), 13.0, 26.0)
		var full := chg_k >= minf(1.0, mana / maxf(1.0, max_mana)) - 0.001
		var col := Color(0.6, 0.86, 1.0, 0.95) if not full else Color(1.0, 0.96, 0.75, 0.8 + 0.2 * sin(_t * 18.0))
		_streak_cv.draw_arc(c, r, -PI * 0.5, PI * 1.5, 56, Color(0, 0, 0, 0.22), 5.0, true)
		_streak_cv.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * chg_k, 56, col, 3.0 + _full_t * 3.0, true)
	if streak > 1 and _streak_a > 0.0 and _fd().streak_show and _fd().streak_on:
		var font := _streak_cv.get_theme_default_font()
		var a := minf(_streak_a, clampf(_streak_t, 0.0, 1.0))
		var big := int(Game.ui_px(34) * (1.0 + 0.35 * _streak_pop))
		var at := Vector2(sz.x * 0.63, sz.y * 0.4)
		var warm := clampf((_streak_k() - 1.0) / maxf(0.01, _fd().streak_max), 0.0, 1.0)
		var col := Color(1.0, 1.0, 1.0).lerp(Color(1.0, 0.72, 0.25), warm)
		var t := "×%d" % streak
		_streak_cv.draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 6, Color(0, 0, 0, 0.45 * a))
		_streak_cv.draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(col, a))
		var small := Game.ui_px(15)
		var p2 := at + Vector2(2, small * 1.35)
		var t2 := tr("урон +%d%%" % roundi((_streak_k() - 1.0) * 100.0))
		_streak_cv.draw_string_outline(font, p2, t2, HORIZONTAL_ALIGNMENT_LEFT, -1, small, 5, Color(0, 0, 0, 0.45 * a))
		_streak_cv.draw_string(font, p2, t2, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(1, 1, 1, 0.9 * a))
