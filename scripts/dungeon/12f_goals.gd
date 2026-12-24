extends "res://scripts/dungeon/12e_finds.gd"
# ГЛУБИНЫ · надмир · «Куда пойти»: список ближайших дел справа под заданиями, чтобы всегда было понятно, чем заняться.
# Настройки — world.tres → «Куда пойти: цели справа». Это подсказка: ничего не берут и не сдают.
# Места берутся из surf_marks (те же, что на карте); рисует список _quest_hud (12b) через hud.set_quest_list.

const GOAL_SIDES := ["на восток", "на юго-восток", "на юг", "на юго-запад", "на запад", "на северо-запад", "на север", "на северо-восток"]

var _goal_t := 0.0
var _goal_last := ""

# место ещё не пройдено? "" — уже нечего делать, иначе название
func _goal_name(m: Dictionary) -> String:
	var wd := _wdef()
	var c: Vector2i = m["cell"]
	match String(m["kind"]):
		"find":
			var f: Dictionary = m["find"]
			if not wd.goals_finds or bool(f["done"]) or (f["def"] as FindDef).kind == 3 and int(f.get("told", 0)) >= (f["def"] as FindDef).hints:
				return ""
			return (f["def"] as FindDef).title if _find_known(f) else "Что-то на поляне"
		"cave":
			if not wd.goals_caves:
				return ""
			for cv: Dictionary in surf_caves:
				if cv["cell"] == c and cv.has("it"):
					var l: Dictionary = (cv["it"] as Dictionary).get("loc", {})
					if (sv.get("cleared", {}) as Dictionary).has(String(l.get("id", ""))):
						return ""
					return "Пещера «%s»" % String(l.get("name", ""))
			return "Пещера"
		"tower":
			return "" if not wd.goals_towers or poi_done.has("tw" + _poi_key(c)) else "Смотровая вышка"
		"village":
			var vi := int(m.get("village", -1))
			if not wd.goals_villages or vi < 0 or _village_saved(vi):
				return ""
			return "Деревня %s" % String((surf_villages[vi] as Dictionary)["name"])
	return ""

# ближайшие места по силам, сначала разные по виду: [{name, cell, lvl, d}]
func _goals_pick() -> Array:
	var wd := _wdef()
	var pc := _cell_of(player.global_position)
	var all: Array = []
	for m: Dictionary in surf_marks:
		var c: Vector2i = m["cell"]
		var lv := _land_level(c)
		if lv > level + wd.goals_level_ahead:
			continue
		var nm := _goal_name(m)
		if nm != "":
			all.append({"name": nm, "kind": String(m["kind"]), "cell": c, "lvl": lv, "d": Vector2(c - pc).length()})
	# сначала те, где враги близки к уровню героя; совсем слабые — только если других не хватило
	var near := all.filter(func(g: Dictionary) -> bool: return int(g["lvl"]) >= level - wd.goals_level_behind)
	var by_d := func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"])
	near.sort_custom(by_d)
	var out: Array = []
	var kinds := {}
	for g: Dictionary in near:   # по одному каждого вида
		if out.size() < wd.goals_count and not kinds.has(g["kind"]):
			kinds[g["kind"]] = true
			out.append(g)
	all.sort_custom(by_d)
	for g: Dictionary in near + all:
		if out.size() < wd.goals_count and not out.has(g):
			out.append(g)
	out.sort_custom(by_d)
	return out

# раздел для списка справа (пусто — показывать нечего)
func _goals_section() -> Dictionary:
	var wd := _wdef()
	if not wd.goals_on or not world_on or not surface or player == null:
		return {}
	var lines: Array = []
	var pc := _cell_of(player.global_position)
	for g: Dictionary in _goals_pick():
		var v: Vector2i = (g["cell"] as Vector2i) - pc
		var side: String = GOAL_SIDES[posmod(int(round(Vector2(v).angle() / (PI * 0.25))), 8)]
		var m := int(round(float(g["d"]) * CELL / 10.0)) * 10
		lines.append({"text": "%s · ур. %d · %s" % [g["name"], g["lvl"], "рядом" if m < 10 else "%d м %s" % [m, side]], "state": 3})
	if _pd().enabled:
		if wd.goals_points and stat_pts + skill_pts > 0:
			lines.append({"text": "Есть очки развития: %d — нажми K" % (stat_pts + skill_pts), "state": 4})
		if wd.goals_next_skill:
			var best: SkillDef = null
			for s: SkillDef in _skills_all():
				if s.action != 0 and s.need_level > level and (best == null or s.need_level < best.need_level):
					best = s
			if best != null:
				lines.append({"text": "На %d уровне: умение «%s»" % [best.need_level, best.name], "state": 3})
	return {} if lines.is_empty() else {"title": wd.goals_title, "lines": lines}

# раз в секунду: расстояния изменились — перерисовать список
func _goals_tick(delta: float) -> void:
	_goal_t -= delta
	if _goal_t > 0.0:
		return
	_goal_t = 1.0
	var now := str(_goals_section())
	if now != _goal_last:
		_goal_last = now
		_quest_hud()
