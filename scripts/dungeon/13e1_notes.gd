extends "res://scripts/dungeon/13e_guide.gd"
# ГЛУБИНЫ · подземелье · ОБЪЯСНЕНИЯ и вкладка «ЗАМЕТКИ»
# Цепочка файлов: 01_data → … → 13e_guide → 13e1_notes → 13e2_next_step → … → dungeon.gd (каждый расширяет предыдущий).
#
# Впервые случилось непонятное (силы заштрихованы, мокнешь, у врага стихия, друг отдыхает) — справа внизу строчка, что это.
# Увиденное остаётся в меню: вкладка «Заметки», там подробнее и по темам; последней темой — всё, что недавно говорила игра.
# Всё это — файлы config/guide_tips (moment «Объяснить…», группа «Заметка»). Новая заметка = новый файл.

const NOTES_UI := preload("res://scripts/ui/notes_panel.gd")
var notes_ui: Control
var _nt_el := 0        # стихия врага, о котором подсказка
var _nt_calm := 0.0    # сколько секунд никто не нападает
var _nt_wait := 0.0    # только что объяснили: следующее объяснение подождёт

func _guide_tick(delta: float) -> void:
	_nt_wait = maxf(0.0, _nt_wait - delta)
	super(delta)

func _gd_look(d: GuideDef) -> void:
	super(d)
	_nt_calm = 0.0 if _gd_fight() else _nt_calm + 0.5
	if d.explain and scr == "play" and _nt_wait <= 0.0:
		_nt_explain()

func _nt_explain() -> void:
	for t: GuideTipDef in _gd_tips:
		var id := t.resource_path.get_file().get_basename()
		var silent := t.text == "" or not CFG.hint_on or not _hints()
		if not t.enabled or t.moment < GD_EXPLAIN or float(_gd_after.get(id, 0.0)) > 0.0 or int(_gd_seen.get(id, 0)) >= (1 if silent else maxi(1, t.times)) or not _nt_fits(t):
			continue
		var page := t.opens if t.opens != "" else id
		if not _nt_seen(page) and (t.note != "" or t.opens != ""):
			_news_mark("notes", page)
		_gd_seen[id] = int(_gd_seen.get(id, 0)) + 1
		_gd_after[id] = t.gap * 60.0
		if silent:
			continue
		var by := _elm().title(ElementsDef.beaten_by(_nt_el)).to_lower() if _nt_el > 0 else ""
		_log(t.text.format({"name": _gd_who, "el": _elm().title(_nt_el).to_lower(), "by": by, "sit": CFG.key_sit, "throw": _phys().key_throw, "wheel": String(call("_wheel").key)}), Color(1.0, 0.95, 0.8))
		_nt_wait = CFG.hint_time
		return

func _nt_fits(t: GuideTipDef) -> bool:
	match t.moment:
		10:
			return _st_cap() < MAX_STAMINA * 0.93
		11:
			for f: Dictionary in _fr:
				if _ask_cd.has(f["id"]) and _ask_left(f["id"]) <= 0:
					_gd_who = _cr_name(f["id"])
					return true
		12:
			if _lock_valid() and _elm().enabled and _elm().icons_foes and _el_foe(lock_e) > 0:
				_gd_who = String(lock_e["name"])
				_nt_el = _el_foe(lock_e)
				return true
		13:
			return Array(t.state.split(",")).any(func(s: String) -> bool: return _t - float(_needs_now.get(s.strip_edges(), -99.0)) < 1.0)
		14:
			return _wx_warn_t >= 0.0
		15:
			return not _fr.is_empty()   # текста нет, только запись: её ищут раньше, чем друг выдохнется
		16:
			return CFG.sit_enabled and CFG.sit_regen > 0.0 and not sitting and not driving and not riding and player_hp > 0.0 and player_hp < max_hp * 0.5 and _nt_calm > 3.0
		17:
			return surface and world_on and (_is_night() or need_warm < 50.0) and not _in_firelight(player.global_position, 4.0) and _wdef().warm_fire > 0.0 and not _indoors(player.global_position) and _dom_near(1.0).is_empty()
		18:
			var p := player.global_position
			# ночная тварь (prowl, в жуткую ночь nt_x) у края света уже не нападает, а стоит и ждёт
			return surface and _is_night() and _in_firelight(p) and enemies.any(func(e: Dictionary) -> bool:
				if not (bool(e.get("aggro", false)) or e.has("prowl") or e.has("nt_x")) or not is_instance_valid(e.get("node")) or e.has("brave") or String(e["kind"]) == "boss":
					return false
				var q := (e["node"] as Node3D).global_position
				return q.distance_squared_to(p) < 196.0 and not _in_firelight(q) and _in_firelight(q, 3.0))
		19:
			return _throw_hint_now()
		20:
			return _dt_short_near()
		21:
			return _fj_at_home() and cr_jobs.is_empty() and _fr_ids().size() > 1
		22:
			for f: Dictionary in _fr:
				if f["id"] == _fw_id():
					_gd_who = _cr_name(f["id"])
					return true
	return false

# про бросок сказала клавиша у вещи, а не строчка: запись всё равно есть
func _throw_known() -> void:
	super()
	if not _gd_read:
		_gd_look(_guided())
	for t: GuideTipDef in _gd_tips:
		var id := t.resource_path.get_file().get_basename()
		if t.moment == 19 and t.enabled and t.note != "" and not _nt_seen(id):
			_gd_seen[id] = 1
			_news_mark("notes", id)

# ───── ВКЛАДКА ─────

# открыта ли запись: увидел её подсказку или ту, что на неё ссылается (opens)
func _nt_seen(id: String) -> bool:
	return int(_gd_seen.get(id, 0)) > 0 or _gd_tips.any(func(t: GuideTipDef) -> bool:
		return t.opens == id and int(_gd_seen.get(t.resource_path.get_file().get_basename(), 0)) > 0)

# увиденное по темам: [[тема, [записи]]…]; последняя — недавнее
func _nt_list() -> Array:
	var out: Array = []
	for topic: String in NOTES_UI.TOPICS:
		var ts := _gd_tips.filter(func(t: GuideTipDef) -> bool:
			return t.note != "" and t.enabled and t.topic == topic and _nt_seen(t.resource_path.get_file().get_basename()))
		if not ts.is_empty():
			out.append([topic, ts.map(func(t: GuideTipDef) -> Dictionary:
				return {"title": t.title, "text": t.note.replace("{sit}", CFG.key_sit).replace("{throw}", _phys().key_throw).replace("{wheel}", String(call("_wheel").key)), "chain": t.chain,
					"new": _news_fresh("notes").has(t.resource_path.get_file().get_basename()),
					"pics": Array(t.pics).map(func(p: String) -> Texture2D: return load(p) if p.begins_with("res://") else _wheel_icon(p))})])
	return out

func _open_notes() -> void:
	if not _gd_read:
		_gd_look(_guided())
	if notes_ui == null:
		notes_ui = NOTES_UI.new()
		pause_ui.get_parent().add_child(notes_ui)
		notes_ui.connect("closed", _menu_close)
	_set_scr("notes")
	notes_ui.call("show_notes", _nt_list(), hud_ui.call("recent", NOTES_UI.LINES))
	notes_ui.show()

func _menu_now() -> String:
	return "notes" if scr == "notes" and CFG.menu_on else super()

func _menu_has(id: String) -> bool:
	return CFG.menu_on and CFG.menu_tabs.has(id) and world_on and _guided().explain if id == "notes" else super(id)

func _menu_go(id: String) -> void:
	var was := _menu_now()
	super(id)
	if id == "notes" and was != "notes" and _menu_has(id):
		_open_notes()

func _menu_close() -> void:
	if _menu_now() == "notes":
		_set_scr("play")
	else:
		super()
