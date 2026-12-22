extends "res://scripts/dungeon/12b_world.gd"
# ГЛУБИНЫ · РАЗВИТИЕ ГЕРОЯ: очки за уровень → характеристики и умения (окно K), умения на клавишах.
# Настройки — game_config «Развитие». Сохраняется в герое: stats, skills, spts, kpts.

# характеристики: что даёт одно очко
const STATS := {
	"str": {"n": "Сила", "d": "+3% урона"},
	"vit": {"n": "Живучесть", "d": "+8 здоровья"},
	"agi": {"n": "Ловкость", "d": "+0.6% крита, +1% скорости"},
	"end": {"n": "Выносливость", "d": "+5% восстановления сил"},
	"spi": {"n": "Дух", "d": "+4 маны"},
}
const STAT_ORDER := ["str", "vit", "agi", "end", "spi"]

# умения: active — на клавише; lvl — с какого уровня героя можно взять; ранги 1–5
const SKILLS := {
	"dash": {"n": "Рывок", "active": true, "lvl": 2, "d": "бросок вперёд сквозь врагов: урон всем на пути, на миг неуязвим"},
	"whirl": {"n": "Вихрь", "active": true, "lvl": 4, "d": "круговой удар: бьёт и отбрасывает всех вокруг"},
	"cry": {"n": "Боевой клич", "active": true, "lvl": 6, "d": "на время больше урона и вдвое быстрее силы; враги рядом пугаются"},
	"blade": {"n": "Мастер клинка", "active": false, "lvl": 1, "d": "+6% урона ближнего боя за ранг"},
	"skin": {"n": "Толстая шкура", "active": false, "lvl": 1, "d": "+3 брони за ранг"},
	"hunter": {"n": "Охотник", "active": false, "lvl": 3, "d": "+8% опыта и золота за ранг"},
	"warden": {"n": "Ночной страж", "active": false, "lvl": 5, "d": "+15% урона по ночным теням за ранг"},
}
const SKILL_ORDER := ["dash", "whirl", "cry", "blade", "skin", "hunter", "warden"]
const SKILL_MAX := 5

var stats := {}          # str/vit/agi/end/spi → очки
var skills := {}         # id → ранг
var stat_pts := 0
var skill_pts := 0
var skill_cd := {}       # id → сколько ждать, с
var cry_t := 0.0
var prog_ui: Control
var _prog_hud: HBoxContainer

func _st(k: String) -> int:
	return int(stats.get(k, 0))

func _sk(k: String) -> int:
	return int(skills.get(k, 0))

# прибавки к характеристикам героя (зовётся из _recalc)
func _prog_bonus() -> Dictionary:
	return {
		"dmg": _st("str") * 0.03 + _sk("blade") * 0.06 + ((0.2 + 0.08 * float(_sk("cry"))) if cry_t > 0.0 else 0.0),
		"hp": _st("vit") * 8.0,
		"crit": _st("agi") * 0.006,
		"spd": _st("agi") * 0.01,
		"sregen": STAMINA_REGEN * (_st("end") * 0.05 + (1.0 if cry_t > 0.0 else 0.0)),
		"mana": _st("spi") * 4.0,
		"armor": _sk("skin") * 3.0,
	}

func _prog_xp_mul() -> float:
	return 1.0 + _sk("hunter") * 0.08

func _prog_vs(e: Dictionary) -> float:
	return 1.0 + (_sk("warden") * 0.15 if bool(e.get("night", false)) else 0.0)

func _prog_level_up() -> void:
	stat_pts += CFG.stat_points
	skill_pts += CFG.skill_points
	_log("Новый уровень: +%d очк. характеристик, +%d умений — окно «Развитие» (K)" % [CFG.stat_points, CFG.skill_points], Color(1.0, 0.9, 0.5))

func _prog_save(h: Dictionary) -> void:
	h["stats"] = stats.duplicate()
	h["skills"] = skills.duplicate()
	h["spts"] = stat_pts
	h["kpts"] = skill_pts

func _prog_load(h: Dictionary) -> void:
	stats = (h.get("stats", {}) as Dictionary).duplicate() if h.get("stats") is Dictionary else {}
	skills = (h.get("skills", {}) as Dictionary).duplicate() if h.get("skills") is Dictionary else {}
	if h.has("spts"):
		stat_pts = int(h["spts"])
		skill_pts = int(h["kpts"])
	else:   # старое сохранение: очки за уже набранные уровни
		stat_pts = (level - 1) * CFG.stat_points
		skill_pts = (level - 1) * CFG.skill_points
	skill_cd.clear()
	cry_t = 0.0

# ───── умения на клавишах ─────

func _skill_key(k: Key) -> String:
	if k == OS.find_keycode_from_string(CFG.key_dash):
		return "dash"
	if k == OS.find_keycode_from_string(CFG.key_whirl):
		return "whirl"
	if k == OS.find_keycode_from_string(CFG.key_cry):
		return "cry"
	return ""

func _skill_use(id: String) -> bool:
	var r := _sk(id)
	if r <= 0 or not CFG.skills_enabled:
		return false
	if scr != "play" or riding or climbing or sitting:
		return true
	if float(skill_cd.get(id, 0.0)) > 0.0:
		_say("%s: ещё %.0f с" % [SKILLS[id]["n"], ceilf(float(skill_cd[id]))], 0.8)
		return true
	var cost := {"dash": 14.0, "whirl": 20.0, "cry": 10.0}[id] as float
	if stamina < cost * 0.5:
		_say("Нет сил", 0.8)
		return true
	stamina = maxf(0.0, stamina - cost)
	var w := _weapon()
	var base := float(w.get("dmg", 4.0)) + float(level - 1) * 0.5
	var pp := player.global_position
	match id:
		"dash":
			var dir: Vector3 = call("_wish_dir")
			if dir.length() < 0.1:
				dir = _look_flat()
			dir = Vector3(dir.x, 0, dir.z).normalized()
			var dist := 4.0 + 0.5 * float(r)
			knock += dir * sqrt(2.0 * 14.0 * dist)
			iframes = maxf(iframes, 0.3)
			for e: Dictionary in enemies.duplicate():
				var en: Node3D = e["node"]
				if not is_instance_valid(en):
					continue
				var rel := en.global_position - pp
				rel.y = 0.0
				var along := rel.dot(dir)
				if along > -0.3 and along < dist + 0.8 and (rel - dir * along).length() < 1.3 + float(e["rad"]):
					_hit_enemy(e, base * (1.0 + 0.25 * float(r)), dir, 5.0, 0.3)
			_burst(pp - Vector3(0, 0.6, 0), Color(0.9, 0.85, 0.7), 10, 4.0)
			skill_cd[id] = maxf(2.0, 7.0 - 0.6 * float(r))
		"whirl":
			var rad := 2.8 + 0.2 * float(r)
			var hit := false
			for e: Dictionary in enemies.duplicate():
				var en: Node3D = e["node"]
				if not is_instance_valid(en):
					continue
				var rel := en.global_position - pp
				rel.y = 0.0
				if rel.length() < rad + float(e["rad"]) and absf(en.global_position.y - float(e["y"]) - (pp.y - 0.9)) < 2.0:
					_hit_enemy(e, base * (0.8 + 0.2 * float(r)), rel.normalized() if rel.length() > 0.01 else _look_flat(), 9.0, 0.25)
					hit = true
			for a in 12:
				var ang := float(a) / 12.0 * TAU
				_burst(pp + Vector3(cos(ang), -0.3, sin(ang)) * rad * 0.8, Color(1.0, 0.95, 0.8), 2, 2.0)
			if hit:
				_hitstop(0.08)
			shake = maxf(shake, 0.2)
			swing_t = 1.0   # герой делает замах
			skill_cd[id] = maxf(3.0, 9.0 - 0.8 * float(r))
		"cry":
			cry_t = 8.0 + float(r)
			for e: Dictionary in enemies:
				var en: Node3D = e["node"]
				if is_instance_valid(en) and en.global_position.distance_to(pp) < 6.0 and String(e["kind"]) != "boss":
					e["stun"] = maxf(float(e["stun"]), 0.6)
					e["state"] = "chase"
			_popup(pp + Vector3(0, 1.2, 0), "За мной!", Color(1.0, 0.6, 0.3))
			_burst(pp, Color(1.0, 0.5, 0.25), 16, 4.0)
			shake = maxf(shake, 0.15)
			_recalc()
			skill_cd[id] = maxf(10.0, 25.0 - 2.0 * float(r))
	return true

func _prog_tick(delta: float) -> void:
	for k: String in skill_cd.keys():
		skill_cd[k] = maxf(0.0, float(skill_cd[k]) - delta)
	if cry_t > 0.0:
		cry_t -= delta
		if cry_t <= 0.0:
			_recalc()
	_prog_hud_update()

# значки умений над хотбаром: клавиша, имя, перезарядка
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
		for id: String in ["dash", "whirl", "cry"]:
			var l := Label.new()
			l.name = id
			l.add_theme_font_size_override("font_size", Game.ui_px(15))
			l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
			l.add_theme_constant_override("outline_size", 4)
			_prog_hud.add_child(l)
	_prog_hud.visible = scr == "play" and CFG.skills_enabled
	var keys := {"dash": CFG.key_dash, "whirl": CFG.key_whirl, "cry": CFG.key_cry}
	for id: String in ["dash", "whirl", "cry"]:
		var l := _prog_hud.get_node(id) as Label
		l.visible = _sk(id) > 0
		var cd := float(skill_cd.get(id, 0.0))
		l.text = "[%s] %s%s" % [keys[id], SKILLS[id]["n"], (" %.0f" % ceilf(cd)) if cd > 0.0 else ""]
		l.modulate = Color(0.6, 0.6, 0.6) if cd > 0.0 else (Color(1.0, 0.75, 0.4) if id == "cry" and cry_t > 0.0 else Color.WHITE)

# ───── окно «Развитие» (K) ─────

func _open_prog() -> void:
	if prog_ui == null:
		prog_ui = PanelContainer.new()
		prog_ui.set_anchors_preset(Control.PRESET_CENTER)
		hud_layer.add_child(prog_ui)
	_set_scr("prog")
	prog_ui.show()
	_refresh_prog()

func _close_prog() -> void:
	if prog_ui != null:
		prog_ui.hide()
	_set_scr("play")
	_hero_save()

func _refresh_prog() -> void:
	for ch in prog_ui.get_children():
		ch.queue_free()
	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 22)
	prog_ui.add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	m.add_child(vb)
	var title := Label.new()
	title.text = "Развитие · ур. %d" % level
	title.add_theme_font_size_override("font_size", Game.ui_px(26))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	vb.add_child(_prog_head("Характеристики — очков: %d" % stat_pts))
	for k: String in STAT_ORDER:
		var row := _prog_row("%s  %d" % [STATS[k]["n"], _st(k)], String(STATS[k]["d"]) + " за очко", stat_pts > 0)
		(row.get_node("Btn") as Button).pressed.connect(func() -> void:
			if stat_pts <= 0:
				return
			stat_pts -= 1
			stats[k] = _st(k) + 1
			_recalc()
			_refresh_prog())
		vb.add_child(row)
	vb.add_child(_prog_head("Умения — очков: %d" % skill_pts))
	var keys := {"dash": CFG.key_dash, "whirl": CFG.key_whirl, "cry": CFG.key_cry}
	for id: String in SKILL_ORDER:
		var sd: Dictionary = SKILLS[id]
		var r := _sk(id)
		var need := int(sd["lvl"])
		var can := skill_pts > 0 and r < SKILL_MAX and level >= need
		var nm := "%s  %d/%d" % [sd["n"], r, SKILL_MAX]
		if bool(sd["active"]):
			nm += "  [%s]" % keys[id]
		var d := String(sd["d"])
		if level < need:
			d = "с %d уровня · " % need + d
		var row := _prog_row(nm, d, can)
		(row.get_node("Btn") as Button).pressed.connect(func() -> void:
			if skill_pts <= 0 or _sk(id) >= SKILL_MAX or level < need:
				return
			skill_pts -= 1
			skills[id] = _sk(id) + 1
			_recalc()
			_refresh_prog())
		vb.add_child(row)
	var hint := Label.new()
	hint.text = "K или Esc — закрыть"
	hint.modulate = Color(1, 1, 1, 0.55)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)
	prog_ui.reset_size()
	await get_tree().process_frame
	if is_instance_valid(prog_ui):
		prog_ui.reset_size()
		prog_ui.position = (get_viewport().get_visible_rect().size - prog_ui.size) * 0.5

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
