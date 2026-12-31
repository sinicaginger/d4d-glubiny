extends "res://scripts/dungeon/12b3_night.gd"
# ГЛУБИНЫ · РАЗВИТИЕ ГЕРОЯ: очки за уровень → характеристики и умения (окно K), бестиарий, заготовка
# еженедельных событий. Общие числа и умения — config/progress.tres (ProgressDef), деревья умений классов —
# config/skills/<класс>.tres (SkillTreeDef). Сами умения (что происходит по клавише) — 12d_skills.gd.
# Сохраняется в герое: stats, skills, spts, kpts, beast_kills.

const PROGRESS_PATH := "res://config/progress.tres"

var prog: ProgressDef
var stats := {}          # id характеристики → очки
var skills := {}         # id умения → ранг
var stat_pts := 0
var skill_pts := 0
var beast_kills := {}          # вид врага → сколько убито (бестиарий)
var skill_cd := {}       # id → сколько ждать, с
var cry_t := 0.0
var cry_pow := 0.0
var prog_ui: Control
var skill_mregen := 0.0  # маны в секунду от умений (считает _prog_bonus)
var _prog_tab := 0       # 0 — дерево класса, 1 — характеристики, 2 — общие умения, 3 — бестиарий
var _tree_def: SkillTreeDef    # дерево умений текущего класса
var _tree_cls := -1

func _pd() -> ProgressDef:
	if prog == null:
		prog = load(PROGRESS_PATH) as ProgressDef
		if prog == null:
			prog = ProgressDef.new()
	return prog

func _st(k: String) -> int:
	return int(stats.get(k, 0))

# ранг умения: сколько изучено, но не меньше бесплатного стартового
func _sk(k: String) -> int:
	var sd := _skill_def(k)
	return maxi(int(skills.get(k, 0)), sd.start_rank) if sd != null else 0

func _tree() -> SkillTreeDef:
	if _tree_cls != cls:
		_tree_cls = cls
		_tree_def = (CLASSES[cls]["def"] as HeroClassDef).skill_tree if cls < CLASSES.size() else null
	return _tree_def

# умения есть в игре (progress.tres → skills_on)
func _skills_on() -> bool:
	return _pd().enabled and _pd().skills_on

# все умения героя: дерево его класса и общие
func _skills_all() -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	var t := _tree()
	for src: Array in [t.skills if t != null else [], _pd().skills]:
		for s: SkillDef in src:
			if s != null:
				out.append(s)
	return out

func _skill_def(id: String) -> SkillDef:
	var t := _tree()
	if t != null:
		for s: SkillDef in t.skills:
			if s != null and s.id == id:
				return s
	for s: SkillDef in _pd().skills:
		if s != null and s.id == id:
			return s
	return null

# что мешает взять ещё один ранг; "" — можно
func _skill_lock(s: SkillDef) -> String:
	if _sk(s.id) >= s.max_rank:
		return "изучено полностью"
	if level < s.need_level:
		return "нужен %d уровень" % s.need_level
	if not _skill_open(s):
		var nm: Array[String] = []
		for n in s.needs:
			var nd := _skill_def(n)
			nm.append("«%s»" % (nd.name if nd != null else n))
		return "сначала изучи " + " или ".join(nm) + (" до %d ранга" % s.needs_rank if s.needs_rank > 1 else "")
	if skill_pts <= 0:
		return "нет очков умений"
	return ""

func _skill_open(s: SkillDef) -> bool:
	if s.needs.is_empty():
		return true
	for n in s.needs:
		if _sk(n) >= s.needs_rank:
			return true
	return false

func _skill_learn(id: String) -> void:
	var s := _skill_def(id)
	if s == null or _skill_lock(s) != "":
		return
	skill_pts -= 1
	skills[id] = _sk(id) + 1
	_recalc()
	_refresh_prog()

# сбросить умения: все вложенные очки назад (стартовые ранги бесплатные — за них не возвращаем)
func _skills_reset() -> void:
	var cost := _pd().reset_gold
	if int(sv.get("gold", 0)) < cost:
		_say("Не хватает золота: нужно %d" % cost, 1.5)
		return
	var back := 0
	for s: SkillDef in _skills_all():
		back += maxi(0, int(skills.get(s.id, 0)) - s.start_rank)
		skills.erase(s.id)
	if back == 0:
		return
	sv["gold"] = int(sv.get("gold", 0)) - cost
	skill_pts += back
	_recalc()
	_refresh_prog()

# умение на ранге r со всеми улучшениями из дерева
func _skill_eff(s: SkillDef, r: int) -> Dictionary:
	var f := {"power": _rk(s.power, s.power_rank, r), "cd": _rk(s.cooldown, s.cooldown_rank, r), "reach": _rk(s.reach, s.reach_rank, r),
		"radius": _rk(s.radius, s.radius_rank, r), "dur": _rk(s.duration, s.duration_rank, r), "stun": s.stun, "push": s.push,
		"count": s.count, "pierce": s.pierce, "elem": s.elem, "repeat": 0, "heal": 0.0, "stamina": s.stamina, "mana": s.mana}
	for u: SkillDef in _skills_all():
		if u.boosts != s.id:
			continue
		var n := _sk(u.id)
		if n <= 0:
			continue
		var k := float(n)
		f["power"] += u.b_power * k
		f["cd"] += u.b_cooldown * k
		f["reach"] += u.b_reach * k
		f["radius"] += u.b_radius * k
		f["dur"] += u.b_duration * k
		f["stun"] += u.b_stun * k
		f["count"] += u.b_count * n
		f["pierce"] += u.b_pierce * n
		f["repeat"] += u.b_repeat * n
		f["heal"] += u.b_heal * k
		if u.b_elem != "":
			f["elem"] = u.b_elem
		for c: String in ["stamina", "mana"]:
			if float(f[c]) > 0.0:
				f[c] = maxf(0.0, float(f[c]) + u.b_cost * k)
	f["cd"] = maxf(0.5, f["cd"])
	f["stun"] = maxf(0.0, f["stun"])
	f["reach"] = maxf(0.5, f["reach"])
	return f

# значение «на ранг r»: база + за ранг × (r − 1)
func _rk(base: float, per: float, r: int) -> float:
	return base + per * float(maxi(0, r - 1))

# прибавки к характеристикам героя (зовётся из _recalc)
func _prog_bonus() -> Dictionary:
	var b := {"dmg": 0.0, "hp": 0.0, "crit": 0.0, "spd": 0.0, "sregen": 0.0, "mana": 0.0, "armor": 0.0}
	var pd := _pd()
	skill_mregen = 0.0
	if not pd.enabled:
		return b
	for s: StatDef in pd.stats:
		if s == null or not _lv_on():      # без уровней характеристик нет, вложенные очки ждут в сохранении
			continue
		var n := float(_st(s.id))
		b["dmg"] += s.dmg * n
		b["hp"] += s.hp * n
		b["crit"] += s.crit * n
		b["spd"] += s.speed * n
		b["sregen"] += STAMINA_REGEN * s.stamina_regen * n
		b["mana"] += s.mana * n
		b["armor"] += s.armor * n
	for k: SkillDef in _skills_all():
		if k.action != 0 or not pd.skills_on:
			continue
		var r := float(_sk(k.id))
		b["dmg"] += k.p_dmg * r
		b["armor"] += k.p_armor * r
		b["hp"] += k.p_hp * r
		b["crit"] += k.p_crit * r
		b["spd"] += k.p_speed * r
		b["sregen"] += STAMINA_REGEN * k.p_stamina * r
		b["mana"] += k.p_mana * r
		skill_mregen += k.p_mana_regen * r
	if cry_t > 0.0:
		b["dmg"] += cry_pow
		b["sregen"] += STAMINA_REGEN
	return b

func _prog_passive(field: String) -> float:
	var v := 0.0
	if not _skills_on():
		return v
	for k: SkillDef in _skills_all():
		if k.action == 0:
			v += float(k.get(field)) * float(_sk(k.id))
	return v

func _prog_xp_mul() -> float:
	return 1.0 + _prog_passive("p_xp")

# множитель урона по врагу: ночные тени (умение) и бестиарий (знание вида)
func _prog_vs(e: Dictionary) -> float:
	var m := 1.0
	if bool(e.get("night", false)):
		m += _prog_passive("p_night")
	m += _beast_bonus(String(e.get("kind", "")))
	return m

func _beast_step(kind: String) -> int:
	var pd := _pd()
	if not pd.bestiary or kind == "":
		return 0
	return mini(pd.max_steps, int(beast_kills.get(kind, 0)) / maxi(1, _beast_every()))

# сколько побед — ступень
func _beast_every() -> int:
	return _pd().kills_step

func _beast_bonus(kind: String) -> float:
	return float(_beast_step(kind)) * _pd().bonus_step

func _prog_kill(e: Dictionary) -> void:
	var kind := String(e.get("kind", ""))
	if kind == "" or kind == "boss" or not _pd().bestiary:
		return
	var before := _beast_step(kind)
	beast_kills[kind] = int(beast_kills.get(kind, 0)) + 1
	if _beast_step(kind) > before:
		var nm := String(e.get("name", kind)).replace("Тень: ", "").replace("Элитный: ", "")
		if not _news("foe_step", "album", nm, kind, 1):
			_log("Бестиарий: %s — ступень %d (+%d%% урона по ним)" % [nm, _beast_step(kind), int(round(_beast_bonus(kind) * 100.0))], Color(0.7, 0.9, 1.0))

func _prog_level_up() -> void:
	var pd := _pd()
	if not pd.enabled:
		return
	stat_pts += pd.stat_points
	skill_pts += pd.skill_points
	if pd.stat_points + pd.skill_points > 0 and _news("level", "prog"):
		return
	_log("Новый уровень: +%d очк. характеристик%s — окно «Развитие» (K)" % [pd.stat_points, ", +%d умений" % pd.skill_points if pd.skills_on else ""], Color(1.0, 0.9, 0.5))

func _prog_save(h: Dictionary) -> void:
	h["stats"] = stats.duplicate()
	h["skills"] = skills.duplicate()
	h["spts"] = stat_pts
	h["kpts"] = skill_pts
	h["kills"] = beast_kills.duplicate()

func _prog_load(h: Dictionary) -> void:
	var pd := _pd()
	stats = (h.get("stats", {}) as Dictionary).duplicate() if h.get("stats") is Dictionary else {}
	skills = (h.get("skills", {}) as Dictionary).duplicate() if h.get("skills") is Dictionary else {}
	beast_kills = (h.get("kills", {}) as Dictionary).duplicate() if h.get("kills") is Dictionary else {}
	if h.has("spts"):
		stat_pts = int(h["spts"])
		skill_pts = int(h["kpts"])
	else:   # старое сохранение: очки за уже набранные уровни
		stat_pts = (level - 1) * pd.stat_points
		skill_pts = (level - 1) * pd.skill_points
	skill_cd.clear()
	cry_t = 0.0
	_skills_clear()

# ───── еженедельное (заготовка) ─────
# неделя по календарю (с понедельника); событие — по кругу из progress.tres → weekly_events

func _week_num() -> int:
	return int(floor((Time.get_unix_time_from_system() / 86400.0 + 3.0) / 7.0))

func _week_event() -> String:
	var pd := _pd()
	if not pd.weekly or pd.weekly_events.is_empty():
		return ""
	return pd.weekly_events[_week_num() % pd.weekly_events.size()]

# ───── окно «Развитие» (K) ─────

func _open_prog() -> void:
	if prog_ui == null:
		prog_ui = PanelContainer.new()
		hud_layer.add_child(prog_ui)
	_set_scr("prog")
	prog_ui.show()
	_refresh_prog()

func _close_prog() -> void:
	if prog_ui != null:
		prog_ui.hide()
	_set_scr("play")
	_hero_save()

# «+3», «−1.5», «+0.6»: число со знаком без лишних нулей
func _pm(v: float) -> String:
	return ("+" if v >= 0.0 else "−") + _num(absf(v))

func _num(v: float) -> String:
	var t := "%.2f" % v
	return t.rstrip("0").rstrip(".") if t.contains(".") else t

func _stat_text(s: StatDef) -> String:
	if s.desc != "":
		return s.desc
	var parts: Array = []
	if s.dmg != 0.0: parts.append(_pm(s.dmg * 100.0) + "% урона")
	if s.hp != 0.0: parts.append(_pm(s.hp) + " HP")
	if s.crit != 0.0: parts.append(_pm(s.crit * 100.0) + "% крита")
	if s.speed != 0.0: parts.append(_pm(s.speed * 100.0) + "% скорости")
	if s.stamina_regen != 0.0: parts.append(_pm(s.stamina_regen * 100.0) + "% восстановления сил")
	if s.mana != 0.0: parts.append(_pm(s.mana) + " MP")
	if s.armor != 0.0: parts.append(_pm(s.armor) + " брони")
	return ", ".join(parts) + " за очко"

# прибавки пассивного умения или улучшения за ранг
func _skill_gains(s: SkillDef) -> Array:
	var p: Array = []
	if s.p_dmg != 0.0: p.append(_pm(s.p_dmg * 100.0) + "% урона")
	if s.p_armor != 0.0: p.append(_pm(s.p_armor) + " брони")
	if s.p_hp != 0.0: p.append(_pm(s.p_hp) + " HP")
	if s.p_crit != 0.0: p.append(_pm(s.p_crit * 100.0) + "% крита")
	if s.p_speed != 0.0: p.append(_pm(s.p_speed * 100.0) + "% скорости")
	if s.p_stamina != 0.0: p.append(_pm(s.p_stamina * 100.0) + "% восстановления сил")
	if s.p_mana != 0.0: p.append(_pm(s.p_mana) + " MP")
	if s.p_mana_regen != 0.0: p.append(_pm(s.p_mana_regen) + " MP в секунду")
	if s.p_xp != 0.0: p.append(_pm(s.p_xp * 100.0) + "% опыта и золота")
	if s.p_night != 0.0: p.append(_pm(s.p_night * 100.0) + "% урона по ночным теням")
	if s.boosts != "":
		var t := _skill_def(s.boosts)
		if s.b_power != 0.0: p.append(_pm(s.b_power * 100.0) + ("% к силе" if t != null and (t.action == 3 or t.action == 6) else "% урона оружия"))
		if s.b_cooldown != 0.0: p.append(_pm(s.b_cooldown) + " с перезарядки")
		if s.b_cost != 0.0: p.append(_pm(s.b_cost) + " к цене")
		if s.b_reach != 0.0: p.append(_pm(s.b_reach) + (" м радиуса" if t != null and t.action in [2, 3, 6] else " м дальности"))
		if s.b_radius != 0.0: p.append(_pm(s.b_radius) + " м радиуса")
		if s.b_duration != 0.0: p.append(_pm(s.b_duration) + " с действия")
		if s.b_stun != 0.0: p.append(_pm(s.b_stun) + " с оглушения")
		if s.b_count != 0: p.append(_pm(s.b_count) + " снаряд.")
		if s.b_pierce != 0: p.append("пробивает ещё %d врага" % s.b_pierce if s.b_pierce == 1 else "пробивает ещё %d врагов" % s.b_pierce)
		if s.b_repeat != 0: p.append("срабатывает ещё %d раз" % s.b_repeat)
		if s.b_heal != 0.0: p.append("лечит %s%% HP" % _num(s.b_heal * 100.0))
		if s.b_elem != "": p.append("стихия: " + String(ELEM_NAMES.get(s.b_elem, s.b_elem)))
	return p

const ELEM_NAMES := {"fire": "огонь", "ice": "лёд", "poison": "яд", "bolt": "молния", "dark": "тьма", "spark": "искры", "blood": "кровь", "storm": "буря"}

# числа активного умения на ранге r (с улучшениями): [[подпись, значение]…]
func _skill_nums(s: SkillDef, r: int) -> Array:
	var f := _skill_eff(s, r)
	var o: Array = []
	var pc := "%d%%" % int(round(float(f["power"]) * 100.0))
	match s.action:
		3:
			o.append(["Прибавка урона", "+" + pc])
		6:
			o.append(["Гасит урона", "%d%%" % int(round(clampf(float(f["power"]), 0.0, 0.9) * 100.0))])
		8, 10:
			pass
		_:
			o.append(["Урон от оружия", pc + (" ×%d" % int(f["count"]) if int(f["count"]) > 1 else "") + (" каждые %s с" % _num(s.tick) if s.action == 9 else "")])
	if s.action in [2, 3, 6]:
		o.append(["Радиус", _num(f["reach"]) + " м"])
	elif s.action != 7 and s.action != 10:
		o.append(["Дальность", _num(f["reach"]) + " м"])
	if s.action in [5, 9, 10]:
		o.append(["Радиус", _num(f["radius"]) + " м"])
	if s.action in [3, 6, 9, 10]:
		o.append(["Длится", _num(f["dur"]) + " с"])
	if float(f["stun"]) > 0.0 and s.action != 8:
		o.append(["Оглушает", _num(f["stun"]) + " с"])
	if int(f["pierce"]) > 0:
		o.append(["Пробивает", "%d" % int(f["pierce"])])
	if String(f["elem"]) != "":
		o.append(["Стихия", ELEM_NAMES.get(f["elem"], f["elem"])])
	if float(f["heal"]) > 0.0:
		o.append(["Лечит", "%s%%" % _num(float(f["heal"]) * 100.0)])
	if int(f["repeat"]) > 0:
		o.append(["Повторов", "+%d" % int(f["repeat"])])
	if float(f["stamina"]) > 0.0:
		o.append(["Выносливость", _num(f["stamina"])])
	if float(f["mana"]) > 0.0:
		o.append(["MP", _num(f["mana"])])
	o.append(["Перезарядка", _num(f["cd"]) + " с"])
	return o

func _skill_text(s: SkillDef) -> String:
	var g := _skill_gains(s)
	var t := s.desc
	if s.action == 0:
		if not g.is_empty():
			t += (" · " if t != "" else "") + ", ".join(g) + " за ранг"
	else:
		t += " · перезарядка %s с" % _num(_skill_eff(s, maxi(1, _sk(s.id)))["cd"])
	return t

func _refresh_prog() -> void:
	if prog_ui == null:
		return
	for ch in prog_ui.get_children():
		prog_ui.remove_child(ch)
		ch.queue_free()
	prog_ui.size = Vector2.ZERO
	var pd := _pd()
	var tr := _tree() if pd.skills_on else null
	var beasts := pd.bestiary and not bool(call("_menu_has", "album"))   # в меню для бестиария своя вкладка
	if _prog_tab == 0 and tr == null or _prog_tab == 2 and not pd.skills_on or _prog_tab == 3 and not beasts:
		_prog_tab = 1
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 18)
	prog_ui.add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	m.add_child(vb)
	var title := Label.new()
	title.text = "Развитие · %s · ур. %d" % [_hero_title(), level]
	title.add_theme_font_size_override("font_size", Game.ui_px(22))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(tabs)
	for ti in 4:
		var tb := Button.new()
		tb.text = [tr.title if tr != null else "", "Характеристики" + (" · %d" % stat_pts if stat_pts > 0 else ""), "Общие умения", "Бестиарий"][ti]
		tb.disabled = ti == _prog_tab
		tb.focus_mode = Control.FOCUS_NONE
		tb.pressed.connect(func() -> void:
			_prog_tab = ti
			_refresh_prog())
		tb.visible = [tr != null, true, pd.skills_on and not pd.skills.is_empty(), beasts][ti]
		tabs.add_child(tb)
	match _prog_tab:
		0:
			_refresh_tree(vb, tr)
		1:
			vb.add_child(_prog_head("Очков характеристик: %d" % stat_pts))
			for s: StatDef in pd.stats:
				if s == null:
					continue
				var sid := s.id
				var row := _prog_row("%s  %d" % [s.name, _st(sid)], _stat_text(s), stat_pts > 0)
				(row.get_node("Btn") as Button).pressed.connect(func() -> void:
					if stat_pts <= 0:
						return
					stat_pts -= 1
					stats[sid] = _st(sid) + 1
					_recalc()
					_refresh_prog())
				vb.add_child(row)
		2:
			vb.add_child(_prog_head("Очков умений: %d" % skill_pts))
			for s: SkillDef in pd.skills:
				if s == null:
					continue
				var kid := s.id
				var nm := "%s  %d/%d" % [s.name, _sk(kid), s.max_rank]
				if s.action != 0 and _skill_lbl(s) != "":
					nm += "  [%s]" % _skill_lbl(s)
				var d := _skill_text(s)
				if level < s.need_level:
					d = "с %d уровня · " % s.need_level + d
				var row := _prog_row(nm, d, _skill_lock(s) == "")
				(row.get_node("Btn") as Button).pressed.connect(_skill_learn.bind(kid))
				vb.add_child(row)
			vb.add_child(_reset_btn())
		3:
			_refresh_bestiary(vb)
	var we := _week_event()
	var hint := Label.new()
	hint.text = ("Событие недели: %s   ·   " % we if we != "" else "") + "K или Esc — закрыть"
	hint.modulate = Color(1, 1, 1, 0.55)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)
	_prog_center()
	await get_tree().process_frame
	_prog_center()

func _prog_center() -> void:
	if is_instance_valid(prog_ui):
		prog_ui.reset_size()
		prog_ui.position = (get_viewport().get_visible_rect().size - prog_ui.size) * 0.5
		prog_ui.position.y = maxf(prog_ui.position.y, float(call("_menu_top")))

func _reset_btn() -> Button:
	var b := Button.new()
	b.text = "Сбросить умения" + (" (%d золота)" % _pd().reset_gold if _pd().reset_gold > 0 else "")
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(_skills_reset)
	return b

# вкладка «дерево класса»: слева дерево (scripts/ui/skill_tree_view.gd), справа — про узел под мышкой
var _tree_sel := ""
# клавиша умения: своя (key) или по порядку среди активных умений класса — game_config skill_keys
func _skill_lbl(sd: SkillDef) -> String:
	if sd.key != "" or _tree() == null:
		return sd.key
	var ks := CFG.skill_keys.split(" ", false)
	var i := 0
	for s: SkillDef in _tree().skills:
		if s == null or s.action == 0 or s.key != "":
			continue
		if s == sd:
			return ks[i] if i < ks.size() else ""
		i += 1
	return ""

func _refresh_tree(vb: VBoxContainer, tr: SkillTreeDef) -> void:
	vb.add_child(_prog_head("Очков умений: %d   ·   клик по узлу — изучить" % skill_pts))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 20)
	vb.add_child(hb)
	var view := SkillTreeView.new()
	var nodes: Array = []
	for s: SkillDef in tr.skills:
		if s != null:
			nodes.append({"id": s.id, "pos": s.tree_pos, "needs": s.needs, "rank": _sk(s.id), "max": s.max_rank, "tex": _skill_tex(s),
				"active": s.action != 0, "key": _skill_lbl(s) if s.action != 0 else "", "can": _skill_lock(s) == "", "open": _skill_open(s) and level >= s.need_level,
				"lvl": s.need_level if level < s.need_level else 0, "name": s.name})
	view.setup(nodes, tr, _pd())
	hb.add_child(view)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(300, 0)
	hb.add_child(side)
	var info := RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = false
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.scroll_active = true
	for fk in ["normal_font_size", "bold_font_size"]:
		info.add_theme_font_size_override(fk, Game.ui_px(14))
	info.add_theme_constant_override("line_separation", -2)
	side.add_child(info)
	var lock := Label.new()
	lock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lock.add_theme_font_size_override("font_size", Game.ui_px(14))
	side.add_child(lock)
	side.add_child(_reset_btn())
	if _skill_def(_tree_sel) == null or not tr.skills.has(_skill_def(_tree_sel)):
		_tree_sel = (nodes[0] as Dictionary)["id"] if not nodes.is_empty() else ""
	view.selected = _tree_sel
	info.text = _tree_info(_tree_sel)
	_tree_lock(lock, _tree_sel)
	view.hovered.connect(func(id: String) -> void:
		_tree_sel = id
		view.selected = id
		info.text = _tree_info(id)
		_tree_lock(lock, id))
	view.picked.connect(_skill_learn)

func _tree_lock(l: Label, id: String) -> void:
	var s := _skill_def(id)
	var t := _skill_lock(s) if s != null else ""
	l.text = "Клик — изучить за 1 очко" if t == "" else t.left(1).to_upper() + t.substr(1)
	l.modulate = Color(0.63, 1.0, 0.66) if t == "" else Color(1.0, 0.81, 0.5)

func _tree_info(id: String) -> String:
	var s := _skill_def(id)
	if s == null:
		return ""
	var r := _sk(id)
	var t := "[font_size=%d]%s[/font_size]\n" % [Game.ui_px(20), s.name]
	t += "[color=#ffffff90]%s · ранг %d из %d[/color]\n" % [("клавиша " + _skill_lbl(s)) if s.action != 0 and _skill_lbl(s) != "" else ("улучшает «%s»" % _skill_def(s.boosts).name if _skill_def(s.boosts) != null else "действует всегда"), r, s.max_rank]
	if s.desc != "":
		t += "\n%s\n" % s.desc
	if s.action != 0:
		# «сейчас → следующий ранг»: что изменится, видно сразу
		var a := _skill_nums(s, maxi(1, r))
		var b := _skill_nums(s, r + 1) if r > 0 and r < s.max_rank else a
		t += "\n"
		for i in a.size():
			t += "[color=#ffffff90]%s:[/color] %s" % [a[i][0], a[i][1]]
			if String(a[i][1]) != String(b[i][1]):
				t += " [color=#a0ffa8]→ %s[/color]" % b[i][1]
			t += "\n"
	else:
		t += "\nЗа ранг: %s\n" % ", ".join(_skill_gains(s))
	return t

# значок: свой → sprites/skills/<id>.png → значок того, что усиливает
func _skill_tex(s: SkillDef) -> Texture2D:
	if s.icon != null:
		return s.icon
	var t := _prop_tex("skills/" + s.id)
	if t == null and s.boosts != "" and s.boosts != s.id:
		var b := _skill_def(s.boosts)
		if b != null:
			return b.icon if b.icon != null else _prop_tex("skills/" + b.id)
	return t

func _refresh_bestiary(vb: VBoxContainer) -> void:
	var pd := _pd()
	vb.add_child(_prog_head("Побед над видом на ступень: %d, за ступень +%d%% урона по нему (до %d ступеней)" % [_beast_every(), int(round(pd.bonus_step * 100.0)), pd.max_steps]))
	var ks: Array = beast_kills.keys()
	ks.sort_custom(func(a: String, b: String) -> bool: return int(beast_kills[a]) > int(beast_kills[b]))
	if ks.is_empty():
		var l := Label.new()
		l.text = "Пока никого — бей врагов, и они появятся здесь"
		l.modulate = Color(1, 1, 1, 0.6)
		vb.add_child(l)
	for k: String in ks:
		var ed: EnemyDef = Game.enemy_defs.get(k)
		var nm: String = ed.title if ed != null and ed.title != "" else k
		var st := _beast_step(k)
		var nxt := "" if st >= pd.max_steps else " · до следующей ступени %d" % ((st + 1) * _beast_every() - int(beast_kills[k]))
		var row := _prog_row("%s  ×%d" % [nm, int(beast_kills[k])], "ступень %d/%d, +%d%% урона%s" % [st, pd.max_steps, int(round(_beast_bonus(k) * 100.0)), nxt], false)
		row.get_node("Btn").queue_free()
		vb.add_child(row)

func _prog_head(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", Game.ui_px(19))
	l.modulate = Color(1.0, 0.88, 0.6)
	return l

func _prog_row(name_t: String, desc: String, can: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = name_t
	l.custom_minimum_size.x = 250
	row.add_child(l)
	var d := Label.new()
	d.text = desc
	d.modulate = Color(1, 1, 1, 0.65)
	d.custom_minimum_size.x = 430
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(d)
	var b := Button.new()
	b.name = "Btn"
	b.text = "+"
	b.custom_minimum_size = Vector2(40, 0)
	b.disabled = not can
	row.add_child(b)
	return row


# ───── ТЕСТ (game_config «Тест: прыжок по уровням и бессмертие»): герой как на уровне N + режим бога ─────

var _test_done := false
func _test_tick() -> void:
	if not CFG.test_on or not world_on or Game.menu_bg or Game.create_backdrop or Game.hero_only or scr == "create":
		return
	if CFG.god_immortal and player_hp < max_hp:
		player_hp = max_hp
	if CFG.god_stamina:
		stamina = MAX_STAMINA
	if CFG.god_mana:
		mana = max_mana
	if CFG.test_on_start and not _test_done and surface and scr == "play" and _t > 0.5:
		_test_done = true
		_test_jump()

# уровень, к которому шаг истории обычно пройден
func _test_story_levels() -> Array[int]:
	var out: Array[int] = []
	var d := _story()
	if d == null:
		return out
	var n := d.steps.size()
	# опоры: свой test_level у шага или шаг «Уровень N»
	var anchor: Array[int] = []
	anchor.resize(n)
	for i in n:
		var s: StoryStepDef = d.steps[i]
		anchor[i] = s.test_level if s.test_level > 0 else (s.count if s.kind == 8 else 0)
	# между опорами — поровну; после последней — до test_story_end
	var prev_i := -1
	var prev_l := 1
	for i in n + 1:
		var l := CFG.test_story_end if i == n else anchor[i]
		if i < n and l <= 0:
			continue
		var gap := i - prev_i
		for j in range(prev_i + 1, mini(i, n)):
			out.append(int(ceil(lerpf(float(prev_l), float(l), float(j - prev_i) / float(gap)))))
		if i < n:
			out.append(l)
		prev_i = i
		prev_l = l
	return out

func _test_jump() -> void:
	var L := CFG.test_level
	var lines: Array[String] = []
	var was := level
	# уровень: как будто набирал по одному — с очками развития за каждый
	level = 1
	xp = 0
	stat_pts = 0
	skill_pts = 0
	stats = {}
	skills = {}
	var pd := _pd()
	for i in L - 1:
		level += 1
		if pd.enabled:
			stat_pts += pd.stat_points
			skill_pts += pd.skill_points
	lines.append("уровень %d → %d (очков характеристик %d, умений %d)" % [was, level, stat_pts, skill_pts])
	if CFG.test_stats_auto and pd.enabled and not pd.stats.is_empty():
		var k := 0
		while stat_pts > 0:
			var sd: StatDef = pd.stats[k % pd.stats.size()]
			stats[sd.id] = int(stats.get(sd.id, 0)) + 1
			stat_pts -= 1
			k += 1
		lines.append("характеристики поровну: %s" % str(stats))
	# куда: земля этого уровня
	var keep_fl := floor_level
	if CFG.test_move and surface:
		var want := clampi(L + CFG.test_land_offset, 1, 999)
		var c := _test_cell(want) if want > 1 else _cell_of(player.global_position)
		if CFG.test_where == 1:
			c = _spot_near(village_cell + Vector2i(3, 3))
		elif CFG.test_where == 2:
			c = call("_cap_test_cell")
		if c.x >= 0:
			var gp := _cc(c)
			player.global_position = Vector3(gp.x, _surf_raw(gp.x, gp.z) + 1.0, gp.z)
			player.velocity = Vector3.ZERO
			vel_y = 0.0
			fall_peak = player.global_position.y
			call("_car_bring", c)   # машина — следом
			lines.append("место: клетка %s, земля %d ур. (%s), от дома %d кл." % [str(c), _land_level(c), _land_name_at(c), int(Vector2(c - village_cell).length())])
		else:
			lines.append("место: земли %d ур. на карте нет — остался где был" % want)
	# вещи под уровень
	if CFG.test_gear:
		floor_level = maxi(1, L)
		var rar := func() -> int: return _roll_rarity(0) if CFG.test_gear_rarity < 0 else CFG.test_gear_rarity
		for i in HOTBAR:
			var it: Dictionary = inv[i]
			if it.is_empty() or String(it.get("slot", "")) != "weapon":
				continue
			var t := String(it.get("type", ""))
			var w := _make_weapon(rar.call())
			for tries in 30:
				if String(w.get("type", "")) == t:
					break
				w = _make_weapon(rar.call())
			inv[i] = w
			lines.append("оружие: %s" % _iname(w))
		for sl: String in EQ_SLOTS:
			if sl == "pet":
				continue
			var it := _make_item(sl, 0)
			if CFG.test_gear_rarity >= 0:
				it = _make_item(sl, 0)
				for tries in 30:
					if int(it.get("rarity", 0)) == CFG.test_gear_rarity:
						break
					it = _make_item(sl, 0)
			equip[sl] = it
			lines.append("%s: %s" % [{"head": "голова", "body": "тело", "feet": "ноги", "shield": "щит", "ring": "кольцо", "amulet": "амулет"}.get(sl, sl), _iname(it)])
		floor_level = keep_fl
		if CFG.test_potions > 0:
			_add_to_inv(_make_heal(CFG.test_potions))
	# золото
	if CFG.test_gold_per_level > 0:
		sv["gold"] = CFG.test_gold_per_level * L
		lines.append("золото: %d" % int(sv["gold"]))
	# история
	if CFG.test_story and _story() != null:
		var sl2 := _test_story_levels()
		var si := 0
		while L > 1 and CFG.test_where == 0 and si < sl2.size() and sl2[si] <= L:
			si += 1
		story_i = si
		story_n = 0
		_story_shown = -1
		var st := _story_step()
		lines.append("история: пройдено шагов %d из %d%s" % [si, sl2.size(), (", сейчас «%s»" % _story_fmt(st.title)) if st != null else " — вся"])
	_recalc()
	player_hp = max_hp
	mana = max_mana
	stamina = MAX_STAMINA
	_hp_dirty = true
	_quest_hud()
	_title("Тест: уровень %d%s" % [L, "\nначало истории пропущено; играть с нуля — game_config → test_on выкл." if CFG.test_story and L > 1 and CFG.test_where == 0 else ""], 5.0)
	_test_write(lines)

func _land_name_at(c: Vector2i) -> String:
	return _surf_biome_at(c).title

# клетка, где уровень земли = want: ищем по кольцам от дома, ровная сухая, куда можно дойти
func _test_cell(want: int) -> Vector2i:
	var wd := _wdef()
	var best := Vector2i(-1, -1)
	var best_d := 1 << 30
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Time.get_ticks_usec())
	for tries in 4000:
		var c := Vector2i(rng.randi_range(4, MAP_W - 5), rng.randi_range(4, MAP_H - 5))
		if _fh(c) < wd.water_level + 0.8 or not _walk(c) or not _reach(c) or surf_props.has(c):
			continue
		var d := absi(_land_level(c) - want)
		if d < best_d:
			best_d = d
			best = c
			if d == 0:
				break
	return best

func _test_write(lines: Array[String]) -> void:
	_log("ТЕСТ: " + lines[0], Color(1.0, 0.6, 1.0))
	for i in range(1, lines.size()):
		_log("  " + lines[i], Color(0.95, 0.75, 1.0))
	if CFG.test_log == "":
		return
	var path := CFG.test_log
	var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line("── %s · мир «%s» · герой «%s» · прыжок на уровень %d" % [Time.get_datetime_string_from_system(false, true), Game.world_slot, hero_name, CFG.test_level])
	for l in lines:
		f.store_line("   " + l)
	f.close()
