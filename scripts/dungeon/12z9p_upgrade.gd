extends "res://scripts/dungeon/12z9o_ravine.gd"
# УСИЛЕНИЕ: найденную вещь крепят рудой, и она остаётся с героем. Настройки — config/upgrade.tres (UpgradeDef).
# Вкладка «Усилить» в окне «Крафт»: слева свои вещи, справа одна — ступени, чего не хватает и в какой земле оно лежит, рядом стихия.
# Ступень — it["tier"] (12z5_gear.gd), сила — it["il"]. Стихию даёт _el_give (12z9f_elements.gd), здесь только место для неё.
# ДЛЯ ДРУГИХ ФАЙЛОВ: _up_on(), _up_best(ступень) — что усилить для цели, _up_needs(вещь), _up_do(вещь), _up_place_ok().

const UP_FILE := "res://config/upgrade.tres"
const UP_TAB := 11
const UP_WORDS: Array[String] = ["простая", "медь", "железо", "звёздная руда"]
const UP_STEMS: Array[String] = ["Потёрт", "Крепк", "Добротн", "Королевск", "Окованн", "Зачарованн", "Деревянн", "Медн", "Железн", "Звёздн"]
const UP_GROUPS: Array[String] = ["", "Инструменты", "Оружие и щит", "В дорогу", "От жары и мороза", "Из сердца логова"]

var _up_to := {}          # какой вещи сейчас дают стихию
var _up_made := false     # вещь делают руками: она не «находка»

func _up() -> UpgradeDef:
	var d := _res_at(UP_FILE) as UpgradeDef
	return d if d != null else UpgradeDef.new()

func _up_on() -> bool:
	return _up().enabled and _gear().enabled

# ───── КАКИЕ РЕЦЕПТЫ ОСТАЛИСЬ ─────

func _recipe_on(r: RecipeDef) -> bool:
	if _up_on() and r.at_home and r.gives in [7, 8]:      # меч из меди заново не куют: медью крепят свой
		return false
	if _mng().one_pick and r.gives == 7 and r.item != "" and _weapon_by_file(r.item) != null and _weapon_by_file(r.item).mine > 1:
		return false
	return super(r)

func _craft_order(list: Array, was: Array) -> Array:
	return super(list, was).filter(func(r: RecipeDef) -> bool: return not _up_on() or r.gives != EL_GIVE)

func _craft_row(r: RecipeDef) -> Dictionary:
	var row := super(r)
	if _up_on() and r.where == 1:
		var g := _up_group(r) if _recipe_open(r) else 9
		row["group_at"] = g
		row["group"] = UP_GROUPS[g] if g < 9 else "Пока неизвестно"
	return row

func _up_group(r: RecipeDef) -> int:
	if r.group > 0:
		return r.group
	match r.gives:
		7:
			var w := _weapon_by_file(r.item)
			return 1 if w != null and (w.mine > 0 or w.chop > 0.0 or r.item == "udochka") else 2
		2, 3: return 2
		8: return 2 if r.item == "shield" else 4
		6, 13, 14: return 4
		12: return 5
		10: return 1 if r.item == "leika" else 3
	return 3

# ───── НАХОДКИ: новое, но сырое ─────

func _at_hero_level(f: Callable) -> Dictionary:
	var was := _up_made
	_up_made = true
	var it: Dictionary = super(f)
	_up_made = was
	return it

func _up_raw(it: Dictionary) -> Dictionary:
	if not _up_on() or not _up().find_raw or _up_made or it.has("tier") or not _up_takes(it):
		return it
	var t := maxi(0, _gear_here(floor_level) - (0 if _gear_gift else _up().find_below))
	var was := _gear_tier(it)
	if was > t:
		it["tier"] = t
		if _gear().metals:
			_gear_name(it, t, was)
	return it

func _make_weapon(rar: int, kind := "", clean := false) -> Dictionary:
	var it := super(rar, kind, clean)
	return it if clean else _up_raw(it)

func _make_item(slot: String, bonus := 0) -> Dictionary:
	return _up_raw(super(slot, bonus))

func _lt_make(d: LootThingDef) -> Dictionary:
	return _up_raw(super(d))

# крепость вещи — в любой её карточке, не только на странице «Усилить»
func _item_desc(it: Dictionary) -> String:
	var s := super(it)
	if _up_on() and String(it.get("slot", "")) == "mat":
		return _up_ore_desc(it, s)
	if not _up_on() or not _up_takes(it):
		return s
	var row := "\nКрепость: " + UP_WORDS[_gear_tier(it)]
	return s.replace("\nЦена ", row + "\nЦена ") if s.contains("\nЦена ") else s + row

# ───── УСИЛИТЬ ─────

func _up_takes(it: Dictionary) -> bool:
	match String(it.get("slot", "")):
		"weapon":
			return it.has("n") and float(it.get("dmg", 0.0)) > 0.0 and String(it.get("type", "")) != "builder" and _mng_power(it) == 0 and _axe_power(it) <= 0.0 and not _fish_rod(it)
		"shield", "head", "body", "feet":
			return float(it.get("armor", 0.0)) > 0.0
	return false

# что можно крепить: сперва в руке и надетое, потом рюкзак
func _up_list() -> Array:
	var out: Array = []
	for it: Dictionary in [_weapon()] + ["shield", "head", "body", "feet"].map(func(s: String) -> Dictionary: return equip.get(s, {})) + inv:
		if _up_takes(it) and not out.any(func(o: Dictionary) -> bool: return is_same(o, it)):
			out.append(it)
	return out

func _up_needs(it: Dictionary) -> Dictionary:
	var t := _gear_tier(it)
	var d := _up()
	if t >= mini(3, d.metals.size()):
		return {}
	return {d.metals[t]: maxi(1, roundi(float(d.count(String(it["slot"]), t)) * _craft().cost))}

func _up_place_ok() -> bool:
	match _up().place:
		0: return true
		2: return _hw_home() or not _dom_on()
	return _hw_home() or surface and _craft_by_fire_r(_up().fire_near)

func _craft_by_fire_r(r: float) -> bool:
	return _fire_by(player.global_position, r)

func _up_place_word() -> String:
	return "" if _up_place_ok() else _up().need_home if _up().place == 2 else _up().need_fire

func _up_has(it: Dictionary) -> bool:
	var n := _up_needs(it)
	return not n.is_empty() and n.keys().all(func(id: String) -> bool: return _mat_count(id) >= int(n[id]))

# та же вещь ступенью выше. Сила — не меньше, чем нужна в землях этой ступени
func _up_next(it: Dictionary) -> Dictionary:
	var o := it.duplicate(true)
	var t := _gear_tier(it)
	var at := _gear().foe_level
	var lv := _thing_lvl(it)
	var to := maxf(lv, float(at[mini(t + 1, at.size() - 1)]) if not at.is_empty() else 1.0)
	var r := int(it.get("rarity", 0))      # как считает _make_weapon: сила места и редкость; редкая вещь не должна множить своё дважды
	var k := (1.0 + 0.16 * (to - 1.0) + 0.22 * float(maxi(r, t + 1))) / (1.0 + 0.16 * (lv - 1.0) + 0.22 * float(maxi(r, t)))
	for f: String in ["dmg", "armor"]:
		if it.has(f):
			o[f] = snappedf(float(it[f]) * k, 0.1)
	if it.has("value"):      # по цене считают вес брони (_wear), поэтому растёт вместе с ней
		o["value"] = int(float(it["value"]) * k)
	o["il"] = int(to)
	o["tier"] = t + 1
	if _gear().metals:
		_gear_name(o, t + 1, t)
		_up_armor_name(o, t + 1)
	return o

# «Потёртая кольчуга» → «Медная кольчуга», и цвет металла. Вещи со своим именем остаются при нём
func _up_armor_name(it: Dictionary, t: int) -> void:
	if not it.has("armor") or it.has("keep"):
		return
	var w := String(it["name"]).split(" ")
	var own := UP_STEMS.any(func(s: String) -> bool: return w[0].begins_with(s))
	if own and w.size() > 1:
		var end := w[0].right(2)
		w[0] = _adj(GEAR_WORDS[t], "f" if end == "ая" else "p" if end in ["ые", "ие"] else "m")
		it["name"] = " ".join(w)
	elif w[0] in ["Баклер", "Башенный"]:
		it["name"] = GEAR_WORDS[t] + " " + String(it["name"]).to_lower()
	else:
		return
	if it.get("ov") is Dictionary and String(it["slot"]) != "shield":
		(it["ov"] as Dictionary).merge({"W": (GEAR_METAL[t] as Color).lightened(0.35), "B": GEAR_METAL[t]}, true)

func _up_do(it: Dictionary) -> bool:
	if not _up_place_ok() or not _up_has(it):
		return false
	var n := _up_needs(it)
	for id: String in n:
		_mat_take(id, int(n[id]))
	it.merge(_up_next(it), true)
	_log(_iname(it), GEAR_METAL[_gear_tier(it)])
	Audio.play("quest_done", player.global_position, -6.0)
	_craft_note(_iname(it))
	_quest_hud()
	_recalc()
	_hero_save()
	return true

# оружие, которое крепят для цели: в руке, иначе самое сильное. {} — нечего или уже есть такое
func _up_best(tier: int) -> Dictionary:
	var best := {}
	for it: Dictionary in _up_list():
		if String(it["slot"]) != "weapon":
			continue
		if _gear_tier(it) >= tier:
			return {}
		if best.is_empty() or not is_same(best, _weapon()) and float(_gear_shown(it)["dmg"]) > float(_gear_shown(best)["dmg"]):
			best = it
	return best

# ───── ОКНО ─────

func _craft_tab_on(where: int) -> bool:
	return _up_on() if where == UP_TAB else super(where)

func _craft_tabs() -> Array:
	var t := super()
	if _up_on() and t.has(1):
		t.insert(t.find(1) + 1, UP_TAB)
	return t

func _craft_tab_name(t: int) -> String:
	if _up_on() and t in [1, UP_TAB]:
		return _up().tab if t == UP_TAB else _up().tab_make
	return super(t)

func _craft_ui_make() -> void:
	var fresh := craft_ui == null
	super()
	if fresh:
		craft_ui.element.connect(_up_element)

func _craft_show(keep: bool) -> void:
	craft_ui.kind = 2 if _craft_tab == UP_TAB else _craft().look
	if _craft_tab != UP_TAB:
		super(keep)
		return
	var tabs := _craft_tabs()
	_craft_rows = _up_list()
	craft_ui.look_only(false, _craft_view)
	craft_ui.show_rows(tabs.map(_craft_tab_name), tabs.find(UP_TAB), _craft_rows.map(_up_row),
		"  ·  ".join(range(mini(3, _up().metals.size())).map(func(i: int) -> String: return "%s %d" % [_up_first(UP_WORDS[i + 1]), _mat_count(_up().metals[i])])) if not _craft_rows.is_empty() else _up().empty, keep)

func _up_row(it: Dictionary) -> Dictionary:
	var t := _gear_tier(it)
	var n := _up_needs(it)
	var bad := _up_place_word()
	var row := {"title": _iname(it), "icon": _item_icon(it), "desc": "", "props": [], "effect": "", "can": bad == "" and _up_has(it), "now": false, "do": _up().tab, "el": _elm().icon(_el_item(it)) if _el_item(it) > 0 else null,
		"needs": n.keys().map(func(id: String) -> Dictionary: return _need_row(id, int(n[id]))),
		"steps": {"at": t, "names": ["Простая", "Медь", "Железо", "Звёздная"], "colors": GEAR_METAL}, "change": _up_change(it)}
	if n.is_empty():
		row["effect"] = _up().full
		row.erase("do")
	elif bad != "":
		row["effect"] = bad
	if _elm().enabled and _elm().imbue and _el_takes(it):
		row["elements"] = _up_elements(it)
	return row

# [что, сейчас, станет]
func _up_change(it: Dictionary) -> Array:
	var out: Array = []
	var last := _up_needs(it).is_empty()
	var up := it if last else _up_next(it)
	var d: EnemyDef = Game.enemy_defs.get(_gear_foe)
	var num := func(v: float) -> String: return str(snappedf(v, 0.1)).trim_suffix(".0")
	if it.has("dmg"):
		out.append(["Урон", num.call(_gear_shown(it)["dmg"]), "" if last else num.call(_gear_shown(up)["dmg"])])
		if d != null:
			out.append([d.title, _gear_vs(_gear_kill(it), 0), "" if last else str(_gear_kill(up))])
	else:
		out.append(["Броня", num.call(_gear_armor(it)), "" if last else num.call(_gear_armor(up))])
		if _wear(it).x > 0.0:
			out.append(["HP", "+%d" % int(_wear(it).x), "" if last else "+%d" % int(_wear(up).x)])
	return out

func _up_recipes() -> Array:
	return _recipes(1).filter(func(r: RecipeDef) -> bool: return r.gives == EL_GIVE and _recipe_on(r) and _recipe_open(r))

func _up_elements(it: Dictionary) -> Array:
	_up_to = it
	var out := _up_recipes().map(func(r: RecipeDef) -> Dictionary:
		var n := _recipe_needs(r)
		var el := int(r.item)
		return {"id": el, "icon": _elm().icon(el), "on": _el_item(it) == el, "can": _recipe_can(r), "title": _elm().title(el), "tell": "сильнее против %s" % _elm().against[ElementsDef.beats(el) - 1],
			"needs": n.keys().map(func(id: String) -> Dictionary: return _need_row(id, int(n[id])))})
	_up_to = {}
	return out

func _el_blade() -> Dictionary:
	return _up_to if not _up_to.is_empty() else super()

func _up_element(i: int, el: int) -> void:
	if _craft_tab != UP_TAB or i < 0 or i >= _craft_rows.size():
		return
	_up_to = _craft_rows[i]
	for r: RecipeDef in _up_recipes():
		if int(r.item) == el:
			_recipe_do(r)
	_up_to = {}
	_craft_show(true)

func _craft_make(i: int, now: bool) -> void:
	if _craft_tab != UP_TAB:
		super(i, now)
		return
	if i >= 0 and i < _craft_rows.size() and _up_do(_craft_rows[i]):
		_craft_show(true)

func _craft_warm_list() -> Array[Callable]:
	var out := super()
	if _up_on():
		for id: String in _up().metals:
			out.append(func() -> void: _item_icon(_mat_item(id)))
	return out

# ───── ГДЕ ЛЕЖИТ И ДЛЯ ЧЕГО ─────

# земля жилы — по самому миру, а не словами из файла: «Пески миражей, на юге»
func _mat_where(md: MaterialDef) -> String:
	if surface and _mng().enabled and player != null:
		for v: VeinDef in _mng_kinds():
			if v.material == md.id and v.land != "":
				var c: Vector2i = call("_gd_land", v.land)
				if c.x >= 0:
					var side := Vector2(c - _cell_of(player.global_position))
					var b := _surf_biome_at(c)
					return b.title if _surf_biome_at(_cell_of(player.global_position)).id == v.land else "%s, %s" % [b.title, GOAL_SIDES[posmod(int(round(side.angle() / (PI * 0.25))), 8)]]
	return super(md)

func _up_ore_desc(it: Dictionary, s: String) -> String:
	var i := _up().metals.find(String(it.get("id", "")))
	if i < 0 or i > 2:
		return s
	var rows := Array(s.split("\n"))
	rows.insert(1, "Крепит оружие и броню: %s → %s" % [UP_WORDS[i], UP_WORDS[i + 1]])
	var at := _mat_where(_materials()[it["id"]])
	if at != "":
		rows.insert(2, _up_first(at))
	return "\n".join(rows)
