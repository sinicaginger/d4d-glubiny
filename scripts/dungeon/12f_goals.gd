extends "res://scripts/dungeon/12e4_skyway_guard.gd"
# ГЛУБИНЫ · надмир · «Заметки»: что герой замечает вокруг (дым, огонёк, вышка) — справа под заданиями, словами, без цифр.
# Настройки и тексты — world.tres → «Заметки героя», у находок — config/finds → «Заметка».
# Места берутся из surf_marks (те же, что на карте); рисует список _quest_hud (12b) через hud.set_quest_list.

const GOAL_SIDES := ["на востоке", "на юго-востоке", "на юге", "на юго-западе", "на западе", "на северо-западе", "на севере", "на северо-востоке"]

var _goal_t := 0.0
var _goal_last := ""
var _goal_keep: Array = []   # клетки нынешних заметок: держатся, пока там не побываешь, а не меняются на каждом шагу

# заметка об этом месте; "" — там уже нечего делать (или тексты убраны)
func _goal_note(m: Dictionary) -> String:
	var wd := _wdef()
	var c: Vector2i = m["cell"]
	var nm := ""
	var pool: Array[String] = []
	match String(m["kind"]):
		"find":
			var f: Dictionary = m["find"]
			var fd: FindDef = f["def"]
			if not wd.goals_finds or bool(f["done"]) or fd.kind == 3 and int(f.get("told", 0)) >= fd.hints:
				return ""
			pool = fd.notes
		"captured":
			var cp: Dictionary = m["captured"]
			if bool(cp["done"]):
				return ""
			pool = (cp["def"] as CapturedDef).notes
		"cave":
			if not wd.goals_caves:
				return ""
			pool = wd.note_cave
			for cv: Dictionary in surf_caves:
				if cv["cell"] == c and cv.has("it"):
					var l: Dictionary = (cv["it"] as Dictionary).get("loc", {})
					if (sv.get("cleared", {}) as Dictionary).has(String(l.get("id", ""))):
						return ""
					nm = String(l.get("name", ""))
		"tower":
			if not wd.goals_towers or poi_done.has("tw" + _poi_key(c)):
				return ""
			pool = wd.note_tower
		"village":
			var vi := int(m.get("village", -1))
			if not wd.goals_villages or vi < 0 or _village_saved(vi):
				return ""
			pool = wd.note_village
			nm = String((surf_villages[vi] as Dictionary)["name"])
	if pool.is_empty():
		return ""
	var v := c - _cell_of(player.global_position)
	var d := Vector2(v).length() * CELL
	var side: String = GOAL_SIDES[posmod(int(round(Vector2(v).angle() / (PI * 0.25))), 8)]
	var far := "совсем рядом" if d < 50.0 else ("неподалёку" if d < 150.0 else "вдалеке")
	var t := pool[absi(hash(c)) % pool.size()].replace("{side}", side).replace("{far}", far).replace("{name}", nm)
	if wd.note_danger != "" and _goal_level(m) >= _might() + 2:
		t += " " + wd.note_danger
	return t.substr(0, 1).to_upper() + t.substr(1)

# насколько там опасно: у захваченного места — уровень его охраны
func _goal_level(m: Dictionary) -> int:
	return int((m["captured"] as Dictionary)["lvl"]) if m.has("captured") and _path_on() else _land_level(m["cell"])

# о чём заметки сейчас: ближайшие места по силам, сначала разные по виду
func _goals_pick() -> Array:
	var wd := _wdef()
	var pc := _cell_of(player.global_position)
	var all: Array = []
	for m: Dictionary in surf_marks:
		var c: Vector2i = m["cell"]
		var lv := _goal_level(m)
		if lv > _might() + wd.goals_level_ahead:
			continue
		var t := _goal_note(m)
		if t != "":
			all.append({"text": t, "kind": String(m["kind"]), "cell": c, "lvl": lv, "d": Vector2(c - pc).length()})
	var by_d := func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"])
	all.sort_custom(by_d)
	var near := all.filter(func(g: Dictionary) -> bool: return int(g["lvl"]) >= _might() - wd.goals_level_behind)
	var reach := (float((all[0] as Dictionary)["d"]) + 60.0) if not all.is_empty() else 0.0
	var out: Array = []
	for g: Dictionary in all:   # прежние заметки остаются, пока место не осталось далеко позади
		if out.size() < wd.goals_count and _goal_keep.has(g["cell"]) and float(g["d"]) < reach:
			out.append(g)
	for g: Dictionary in near:   # новые — сначала другого вида
		if out.size() < wd.goals_count and not out.any(func(o: Dictionary) -> bool: return o["kind"] == g["kind"]):
			out.append(g)
	for g: Dictionary in near + all:
		if out.size() < wd.goals_count and not out.any(func(o: Dictionary) -> bool: return o["cell"] == g["cell"]):
			out.append(g)
	_goal_keep = out.map(func(g: Dictionary) -> Vector2i: return g["cell"])
	return out

# раздел для списка справа (пусто — показывать нечего)
func _goals_section() -> Dictionary:
	var wd := _wdef()
	if not wd.goals_on or not world_on or not surface or player == null:
		return {}
	var lines: Array = []
	for g: Dictionary in _goals_pick():
		lines.append({"text": g["text"], "state": 3})
	if _pd().enabled and _lv_on():
		var pts := stat_pts + (skill_pts if _skills_on() else 0)
		if wd.goals_points and pts > 0:
			lines.append({"text": "Есть очки развития: %d — нажми K" % pts, "state": 4})
		if wd.goals_next_skill and _skills_on():
			var best: SkillDef = null
			for s: SkillDef in _skills_all():
				if s.action != 0 and s.need_level > level and (best == null or s.need_level < best.need_level):
					best = s
			if best != null:
				lines.append({"text": "На %d уровне: умение «%s»" % [best.need_level, best.name], "state": 3})
	return {} if lines.is_empty() else {"title": wd.goals_title, "lines": lines}

# раз в секунду: заметки изменились — перерисовать список
func _goals_tick(delta: float) -> void:
	_goal_t -= delta
	if _goal_t > 0.0:
		return
	_goal_t = 1.0
	var now := str(_goals_section())
	if now != _goal_last:
		_goal_last = now
		_quest_hud()

func _goal_sides() -> Array:
	return GOAL_SIDES
