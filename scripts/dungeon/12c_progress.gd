extends "res://scripts/dungeon/12b_world.gd"
# ГЛУБИНЫ · РАЗВИТИЕ ГЕРОЯ: очки за уровень → характеристики и умения (окно K), умения на клавишах,
# бестиарий, заготовка еженедельных событий. ВСЕ числа и тексты — в config/progress.tres (ProgressDef).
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
var _prog_hud: HBoxContainer
var _prog_tab := 0       # 0 — характеристики и умения, 1 — бестиарий

func _pd() -> ProgressDef:
	if prog == null:
		prog = load(PROGRESS_PATH) as ProgressDef
		if prog == null:
			prog = ProgressDef.new()
	return prog

func _st(k: String) -> int:
	return int(stats.get(k, 0))

func _sk(k: String) -> int:
	return int(skills.get(k, 0))

func _skill_def(id: String) -> SkillDef:
	for s: SkillDef in _pd().skills:
		if s != null and s.id == id:
			return s
	return null

# значение «на ранг r»: база + за ранг × (r − 1)
func _rk(base: float, per: float, r: int) -> float:
	return base + per * float(maxi(0, r - 1))

# прибавки к характеристикам героя (зовётся из _recalc)
func _prog_bonus() -> Dictionary:
	var b := {"dmg": 0.0, "hp": 0.0, "crit": 0.0, "spd": 0.0, "sregen": 0.0, "mana": 0.0, "armor": 0.0}
	var pd := _pd()
	if not pd.enabled:
		return b
	for s: StatDef in pd.stats:
		if s == null:
			continue
		var n := float(_st(s.id))
		b["dmg"] += s.dmg * n
		b["hp"] += s.hp * n
		b["crit"] += s.crit * n
		b["spd"] += s.speed * n
		b["sregen"] += STAMINA_REGEN * s.stamina_regen * n
		b["mana"] += s.mana * n
		b["armor"] += s.armor * n
	for k: SkillDef in pd.skills:
		if k == null or k.action != 0:
			continue
		var r := float(_sk(k.id))
		b["dmg"] += k.p_dmg * r
		b["armor"] += k.p_armor * r
		b["hp"] += k.p_hp * r
		b["crit"] += k.p_crit * r
	if cry_t > 0.0:
		b["dmg"] += cry_pow
		b["sregen"] += STAMINA_REGEN
	return b

func _prog_passive(field: String) -> float:
	var v := 0.0
	for k: SkillDef in _pd().skills:
		if k != null and k.action == 0:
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
	return mini(pd.max_steps, int(beast_kills.get(kind, 0)) / maxi(1, pd.kills_step))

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
		_log("Бестиарий: %s — ступень %d (+%d%% урона по ним)" % [nm, _beast_step(kind), int(round(_beast_bonus(kind) * 100.0))], Color(0.7, 0.9, 1.0))

func _prog_level_up() -> void:
	var pd := _pd()
	if not pd.enabled:
		return
	stat_pts += pd.stat_points
	skill_pts += pd.skill_points
	_log("Новый уровень: +%d очк. характеристик, +%d умений — окно «Развитие» (K)" % [pd.stat_points, pd.skill_points], Color(1.0, 0.9, 0.5))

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

# ───── еженедельное (заготовка) ─────
# неделя по календарю (с понедельника); событие — по кругу из progress.tres → weekly_events

func _week_num() -> int:
	return int(floor((Time.get_unix_time_from_system() / 86400.0 + 3.0) / 7.0))

func _week_event() -> String:
	var pd := _pd()
	if not pd.weekly or pd.weekly_events.is_empty():
		return ""
	return pd.weekly_events[_week_num() % pd.weekly_events.size()]

# ───── умения на клавишах ─────

func _skill_key(k: Key) -> String:
	if not _pd().enabled:
		return ""
	for s: SkillDef in _pd().skills:
		if s != null and s.action != 0 and s.key != "" and k == OS.find_keycode_from_string(s.key):
			return s.id
	return ""

func _skill_use(id: String) -> bool:
	var sd := _skill_def(id)
	var r := _sk(id)
	if sd == null or r <= 0 or sd.action == 0:
		return false
	if scr != "play" or riding or climbing or sitting:
		return true
	if float(skill_cd.get(id, 0.0)) > 0.0:
		_say("%s: ещё %.0f с" % [sd.name, ceilf(float(skill_cd[id]))], 0.8)
		return true
	if stamina < sd.stamina * 0.5:
		_say("Нет сил", 0.8)
		return true
	stamina = maxf(0.0, stamina - sd.stamina)
	var w := _weapon()
	var base := (float(w.get("dmg", 4.0)) + float(level - 1) * 0.5) * _rk(sd.power, sd.power_rank, r)
	var reach := _rk(sd.reach, sd.reach_rank, r)
	var pp := player.global_position
	match sd.action:
		1:   # рывок
			var dir: Vector3 = call("_wish_dir")
			if dir.length() < 0.1:
				dir = _look_flat()
			dir = Vector3(dir.x, 0, dir.z).normalized()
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
					_hit_enemy(e, base, dir, sd.push, sd.stun)
			_burst(pp - Vector3(0, 0.6, 0), Color(0.9, 0.85, 0.7), 10, 4.0)
		2:   # вихрь
			var hit := false
			for e: Dictionary in enemies.duplicate():
				var en: Node3D = e["node"]
				if not is_instance_valid(en):
					continue
				var rel := en.global_position - pp
				rel.y = 0.0
				if rel.length() < reach + float(e["rad"]) and absf(en.global_position.y - float(e["y"]) - (pp.y - 0.9)) < 2.0:
					_hit_enemy(e, base, rel.normalized() if rel.length() > 0.01 else _look_flat(), sd.push, sd.stun)
					hit = true
			for a in 12:
				var ang := float(a) / 12.0 * TAU
				_burst(pp + Vector3(cos(ang), -0.3, sin(ang)) * reach * 0.8, Color(1.0, 0.95, 0.8), 2, 2.0)
			if hit:
				_hitstop(0.08)
			shake = maxf(shake, 0.2)
			swing_t = 1.0
		3:   # клич
			cry_t = _rk(sd.duration, sd.duration_rank, r)
			cry_pow = _rk(sd.power, sd.power_rank, r)
			for e: Dictionary in enemies:
				var en: Node3D = e["node"]
				if is_instance_valid(en) and en.global_position.distance_to(pp) < reach and String(e["kind"]) != "boss":
					e["stun"] = maxf(float(e["stun"]), sd.stun)
					e["state"] = "chase"
			_popup(pp + Vector3(0, 1.2, 0), "За мной!", Color(1.0, 0.6, 0.3))
			_burst(pp, Color(1.0, 0.5, 0.25), 16, 4.0)
			shake = maxf(shake, 0.15)
			_recalc()
	skill_cd[id] = maxf(0.5, _rk(sd.cooldown, sd.cooldown_rank, r))
	return true

func _prog_tick(delta: float) -> void:
	for k: String in skill_cd.keys():
		skill_cd[k] = maxf(0.0, float(skill_cd[k]) - delta)
	if cry_t > 0.0:
		cry_t -= delta
		if cry_t <= 0.0:
			_recalc()
	_prog_hud_update()

# подписи умений над хотбаром: клавиша, имя, перезарядка
func _prog_hud_update() -> void:
	if hud_layer == null:
		return
	if _prog_hud == null:
		_prog_hud = HBoxContainer.new()
		_prog_hud.anchor_left = 0.5
		_prog_hud.anchor_right = 0.5
		_prog_hud.anchor_top = 1.0
		_prog_hud.anchor_bottom = 1.0
		_prog_hud.offset_top = -142
		_prog_hud.offset_bottom = -118
		_prog_hud.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_prog_hud.alignment = BoxContainer.ALIGNMENT_CENTER
		_prog_hud.add_theme_constant_override("separation", 14)
		_prog_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_layer.add_child(_prog_hud)
	_prog_hud.visible = scr == "play" and _pd().enabled
	if not _prog_hud.visible:
		return
	var act: Array = []
	for s: SkillDef in _pd().skills:
		if s != null and s.action != 0 and _sk(s.id) > 0:
			act.append(s)
	while _prog_hud.get_child_count() < act.size():
		var l := Label.new()
		l.add_theme_font_size_override("font_size", Game.ui_px(15))
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", 4)
		_prog_hud.add_child(l)
	for i in _prog_hud.get_child_count():
		var l := _prog_hud.get_child(i) as Label
		l.visible = i < act.size()
		if not l.visible:
			continue
		var s: SkillDef = act[i]
		var cd := float(skill_cd.get(s.id, 0.0))
		l.text = "[%s] %s%s" % [s.key, s.name, (" %.0f" % ceilf(cd)) if cd > 0.0 else ""]
		l.modulate = Color(0.6, 0.6, 0.6) if cd > 0.0 else (Color(1.0, 0.75, 0.4) if s.action == 3 and cry_t > 0.0 else Color.WHITE)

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

func _stat_text(s: StatDef) -> String:
	if s.desc != "":
		return s.desc
	var parts: Array = []
	if s.dmg != 0.0: parts.append("%+g%% урона" % (s.dmg * 100.0))
	if s.hp != 0.0: parts.append("%+g здоровья" % s.hp)
	if s.crit != 0.0: parts.append("%+g%% крита" % (s.crit * 100.0))
	if s.speed != 0.0: parts.append("%+g%% скорости" % (s.speed * 100.0))
	if s.stamina_regen != 0.0: parts.append("%+g%% восстановления сил" % (s.stamina_regen * 100.0))
	if s.mana != 0.0: parts.append("%+g маны" % s.mana)
	if s.armor != 0.0: parts.append("%+g брони" % s.armor)
	return ", ".join(parts) + " за очко"

func _skill_text(s: SkillDef) -> String:
	var t := s.desc
	if s.action == 0 and t == "":
		var parts: Array = []
		if s.p_dmg != 0.0: parts.append("%+g%% урона ближнего боя" % (s.p_dmg * 100.0))
		if s.p_armor != 0.0: parts.append("%+g брони" % s.p_armor)
		if s.p_hp != 0.0: parts.append("%+g здоровья" % s.p_hp)
		if s.p_crit != 0.0: parts.append("%+g%% крита" % (s.p_crit * 100.0))
		if s.p_xp != 0.0: parts.append("%+g%% опыта и золота" % (s.p_xp * 100.0))
		if s.p_night != 0.0: parts.append("%+g%% урона по ночным теням" % (s.p_night * 100.0))
		t = ", ".join(parts) + " за ранг"
	elif s.action != 0:
		var r := maxi(1, _sk(s.id))
		t += " · перезарядка %.0f с" % _rk(s.cooldown, s.cooldown_rank, r)
	return t

func _refresh_prog() -> void:
	for ch in prog_ui.get_children():
		prog_ui.remove_child(ch)
		ch.queue_free()
	prog_ui.size = Vector2.ZERO
	var pd := _pd()
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 22)
	prog_ui.add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	m.add_child(vb)
	var title := Label.new()
	title.text = "Развитие · ур. %d" % level
	title.add_theme_font_size_override("font_size", Game.ui_px(26))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(tabs)
	for ti in 2:
		var tb := Button.new()
		tb.text = ["Характеристики и умения", "Бестиарий"][ti]
		tb.disabled = ti == _prog_tab
		tb.pressed.connect(func() -> void:
			_prog_tab = ti
			_refresh_prog())
		tb.visible = ti == 0 or pd.bestiary
		tabs.add_child(tb)
	if _prog_tab == 1:
		_refresh_bestiary(vb)
	else:
		vb.add_child(_prog_head("Характеристики — очков: %d" % stat_pts))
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
		vb.add_child(_prog_head("Умения — очков: %d" % skill_pts))
		for s: SkillDef in pd.skills:
			if s == null:
				continue
			var kid := s.id
			var r := _sk(kid)
			var need := s.need_level
			var mx := s.max_rank
			var can := skill_pts > 0 and r < mx and level >= need
			var nm := "%s  %d/%d" % [s.name, r, mx]
			if s.action != 0 and s.key != "":
				nm += "  [%s]" % s.key
			var d := _skill_text(s)
			if level < need:
				d = "с %d уровня · " % need + d
			var row := _prog_row(nm, d, can)
			(row.get_node("Btn") as Button).pressed.connect(func() -> void:
				if skill_pts <= 0 or _sk(kid) >= mx or level < need:
					return
				skill_pts -= 1
				skills[kid] = _sk(kid) + 1
				_recalc()
				_refresh_prog())
			vb.add_child(row)
	var we := _week_event()
	var hint := Label.new()
	hint.text = ("Событие недели: %s   ·   " % we if we != "" else "") + "K или Esc — закрыть"
	hint.modulate = Color(1, 1, 1, 0.55)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)
	prog_ui.reset_size()
	await get_tree().process_frame
	if is_instance_valid(prog_ui):
		prog_ui.reset_size()
		prog_ui.position = (get_viewport().get_visible_rect().size - prog_ui.size) * 0.5

func _refresh_bestiary(vb: VBoxContainer) -> void:
	var pd := _pd()
	vb.add_child(_prog_head("Каждые %d убийств вида — ступень, +%d%% урона по нему (до %d ступеней)" % [pd.kills_step, int(round(pd.bonus_step * 100.0)), pd.max_steps]))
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
		var nxt := "" if st >= pd.max_steps else " · до следующей ступени %d" % ((st + 1) * pd.kills_step - int(beast_kills[k]))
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
		if c.x >= 0:
			var gp := _cc(c)
			player.global_position = Vector3(gp.x, _surf_raw(gp.x, gp.z) + 1.0, gp.z)
			player.velocity = Vector3.ZERO
			vel_y = 0.0
			fall_peak = player.global_position.y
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
		while L > 1 and si < sl2.size() and sl2[si] <= L:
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
	_title("Тест: уровень %d" % L, 2.0)
	_test_write(lines)

func _land_name_at(c: Vector2i) -> String:
	var z := _land_at(c)
	return z.title if z != null else "?"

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
