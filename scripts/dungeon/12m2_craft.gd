extends "res://scripts/dungeon/12m_birds.gd"
# ГОТОВКА И КРАФТ: котелок и поделки у костра, ковка у кузнеца, действие съеденного.
# Правила — config/craft.tres (CraftDef), рецепты — config/recipes/*.tres (RecipeDef), из чего — config/materials/*.tres (MaterialDef).
# Окно — scenes/ui/craft_panel.tscn. Еда лежит в рюкзаке предметом {"slot": "food", "id": имя файла рецепта}.
# Открыть герою рецепт из любого места: call("_recipe_learn", "имя_файла").

const CRAFT_FILE := "res://config/craft.tres"
const RECIPE_DIR := "res://config/recipes/"
const BREW_ID := "*brew"          # отвар из config/camp.tres — первой строкой котелка, а без котелка — после поделок

var craft_ui: Control = null
var food := {}                    # что действует: {id, t — секунд осталось}
var recipes_known: Array = []     # открытые закрытые рецепты
var _craft_d: CraftDef
var _craft_tab := 0               # RecipeDef.where: 0 котелок, 1 поделки, 2 наковальня
var _craft_rows: Array = []       # рецепты текущей вкладки, "" — отвар
var _craft_forge := false

func _craft() -> CraftDef:
	if _craft_d == null:
		_craft_d = load(CRAFT_FILE) as CraftDef if ResourceLoader.exists(CRAFT_FILE) else CraftDef.new()
	return _craft_d

func _wild_food() -> bool:
	return _craft().wild_food

func _recipe_id(r: RecipeDef) -> String:
	return r.resource_path.get_file().get_basename()

func _recipe(id: String) -> RecipeDef:
	return _res_at(RECIPE_DIR + id + ".tres") as RecipeDef if id != "" else null

func _recipes(where := -1) -> Array:
	return _dir_res(RECIPE_DIR).filter(func(r: Resource) -> bool: return r is RecipeDef and (r as RecipeDef).enabled and (_craft().junk_on or not (r as RecipeDef).junk) and (where < 0 or (r as RecipeDef).where == where))

# ───── СОХРАНЕНИЕ: рецепты и еда — у героя, во всех мирах ─────

func _prog_save(h: Dictionary) -> void:
	super(h)
	h["recipes"] = recipes_known.duplicate()
	h["food"] = food.duplicate()

func _hero_load() -> void:
	super()
	var g := Game.hero_get(_hero_id())
	recipes_known = (g.get("recipes", []) as Array).duplicate()
	food = (g.get("food", {}) as Dictionary).duplicate()
	_recalc()

# ───── ЧТО ОТКРЫТО ─────

func _recipe_open(r: RecipeDef) -> bool:
	return r.known or recipes_known.has(_recipe_id(r))

# рассказать герою закрытый рецепт. true — это новость
func _recipe_learn(id: String) -> bool:
	var r := _recipe(id)
	if r == null or not r.enabled or r.junk and not _craft().junk_on or _recipe_open(r):
		return false
	recipes_known.append(id)
	if not _news_recipe(r, id):
		_say(_craft().learned.replace("{what}", r.title), 4.0, Color(1.0, 0.9, 0.6))
	Audio.play("quest_take")
	return true

func _news_recipe(r: RecipeDef, id: String) -> bool:
	return (load("res://config/news.tres") as NewsDef).recipes and _news("recipe", "craft", r.title, id, r.where, _craft().learned.replace("{what}", "{name}"))

# ───── ИЗ ЧЕГО ─────

# id материала → сколько нужно
func _recipe_needs(r: RecipeDef) -> Dictionary:
	var out := {}
	for i in range(1, 5):
		var id := String(r.get("need_%d" % i))
		var n := int(r.get("count_%d" % i))
		if id != "" and n > 0:
			out[id] = int(out.get(id, 0)) + maxi(1, roundi(float(n) * _craft().cost))
	return out

# мастерят ли это сейчас где-нибудь: вкладка включена, а поделка — главная или включены и остальные
func _recipe_on(r: RecipeDef) -> bool:
	return _craft_tab_on(r.where) and (r.where != 1 or _craft().craft_on or _craft().menu_on and (r.basic or r.simple and _craft().simple_on))

func _recipe_can(r: RecipeDef) -> bool:
	if int(sv.get("gold", 0)) < r.gold:
		return false
	var needs := _recipe_needs(r)
	for id: String in needs:
		if _mat_count(id) < int(needs[id]):
			return false
	return true

# Кроме материалов в дело идут мусор из мешка (id — имя файла из config/litter) и еда из рюкзака (имя файла рецепта)
func _need_litter(id: String) -> LitterKindDef:
	return null if _materials().has(id) else _lit_kind(id)

func _need_food(id: String) -> RecipeDef:
	return null if _materials().has(id) else _recipe(id)

func _mat_count(id: String) -> int:
	if _need_litter(id) != null:
		return int(lit_bag.get(id, 0))
	if _need_food(id) == null:
		return super(id)
	var n := 0
	for it: Dictionary in inv:
		if String(it.get("slot", "")) == "food" and String(it.get("id", "")) == id:
			n += int(it.get("count", 1))
	return n

func _mat_take(id: String, n: int) -> void:
	if _need_litter(id) != null:
		lit_bag[id] = int(lit_bag.get(id, 0)) - n
		if int(lit_bag[id]) <= 0:
			lit_bag.erase(id)
		return
	if _need_food(id) == null:
		super(id, n)
		return
	for i in inv.size():
		var it: Dictionary = inv[i]
		if n > 0 and String(it.get("slot", "")) == "food" and String(it.get("id", "")) == id:
			var k := mini(n, int(it.get("count", 1)))
			it["count"] = int(it["count"]) - k
			n -= k
			if int(it["count"]) <= 0:
				inv[i] = {}

func _mat_title(id: String) -> String:
	var k := _need_litter(id)
	var r := _need_food(id)
	return k.title if k != null else (r.title if r != null else super(id))

func _mat_item(id: String, n := 1) -> Dictionary:
	var k := _need_litter(id)
	if k != null:   # только для картинки: сам мусор лежит в мешке, а не в рюкзаке
		return {"slot": "mat", "id": id, "name": k.title, "icon": "gem", "count": n, "value": k.gold, "rarity": 0}
	var r := _need_food(id)
	return _food_item(r, n) if r != null else super(id, n)

func _need_where(id: String) -> String:
	if _materials().has(id):
		return _mat_where(_materials()[id])
	var k := _need_litter(id)
	if k != null:
		return "в мусоре у захваченных мест" if k.only_captured else ("в мусоре у шоссе, ближе к заводу чаще" if k.far_more > 1.0 else "в мусоре у шоссе и вышек")
	var r := _need_food(id)
	return "" if r == null else ("в автоматах и в мусоре у шоссе" if r.where == 3 else "готовят у костра")

# где искать материал: словами из файла или по биомам, дальности и врагам
func _mat_where(md: MaterialDef) -> String:
	if md.where_text != "":
		return md.where_text
	var w: Array[String] = []
	if md.gather_count > 0 and (not md.for_craft or _wild_food() or _gar_wild_ids().has(md.id)):
		if not md.gather_biomes.is_empty():
			w.append(", ".join(md.gather_biomes.filter(func(b: SurfaceBiomeDef) -> bool: return b != null).map(func(b: SurfaceBiomeDef) -> String: return b.title.to_lower())))
		else:
			w.append("недалеко от дома" if md.gather_to < 0.6 else ("подальше от дома" if md.gather_from > 0.1 else "растёт повсюду"))
	var mobs: Array[String] = []
	for k: String in md.drop_from:
		if Game.enemy_defs.has(k) and mobs.size() < 3:
			mobs.append(String(Game.enemy_defs[k].title).to_lower())
	if not mobs.is_empty():
		w.append("бывает у врагов: " + ", ".join(mobs))
	return "; ".join(w)

# ───── ЧТО ПОЛУЧИТСЯ ─────

func _food_item(r: RecipeDef, n: int) -> Dictionary:
	var it := {"slot": "food", "id": _recipe_id(r), "name": r.title, "icon": "potion", "count": n, "value": 8, "rarity": 1}
	if r.icon != null:
		it["tex"] = r.icon.resource_path
	return it

# вещи, которые дал бы рецепт (образец — без случайных свойств). Факелы и посылка в рюкзак не кладутся: []
func _recipe_make(r: RecipeDef) -> Dictionary:
	match r.gives:
		0: return _food_item(r, r.amount)
		1: return _make_heal(r.amount)
		2: return _make_arrows(r.amount)
		3: return _make_bombs(r.amount)
		4: return _make_rope(r.amount)
		6:
			var p := "res://config/clothes/%s.tres" % r.item
			return _at_hero_level(func() -> Dictionary: return _make_cloth(load(p))) if ResourceLoader.exists(p) else {}
		7: return _at_hero_level(_forge_weapon.bind(r.rarity, _weapon_title(r.item), r.plain))
		8:
			if r.plain and r.item == "shield":
				return _plain_shield(r.rarity)
			var it := _at_hero_level(_forge_armor.bind(r.item, r.rarity))
			if r.item_name != "":
				it["name"] = r.item_name
			return it
		10: return _mat_item(r.item, r.amount)
		11: return _make_glow(r.amount)
	return {}

# сила вещей считается от floor_level: в деревне это 1, а куём под героя
# какой силы выходит вещь, сделанная своими руками
func _craft_lvl() -> int:
	return _body_lvl()

func _at_hero_level(f: Callable) -> Dictionary:
	var was := floor_level
	floor_level = maxi(1, _craft_lvl())
	var it: Dictionary = f.call()
	floor_level = was
	return it

# kind — какое; пусто — того же вида, что в руке, а с пустыми руками — какое выйдет
func _forge_weapon(rar: int, kind := "", clean := false) -> Dictionary:
	return _make_weapon(rar, kind if kind != "" else String(_weapon().get("n", "")), clean)

func _weapon_title(file: String) -> String:
	var w := _weapon_by_file(file)
	return w.title if w != null else ""

func _weapon_by_file(file: String) -> WeaponDef:
	var p := "res://config/weapons/%s.tres" % file
	return load(p) as WeaponDef if file != "" and ResourceLoader.exists(p) else null

func _forge_armor(slot: String, rar: int) -> Dictionary:
	var pity := rarity_pity
	var best := {}
	for k in 60:   # редкость у брони случайная: берём первую подходящую
		var it := _make_item(slot, rar)
		if best.is_empty() or absi(int(it["rarity"]) - rar) < absi(int(best["rarity"]) - rar):
			best = it
		if int(best["rarity"]) == rar and not best.has("warm"):
			break
	rarity_pity = pity
	return best

func _recipe_do(r: RecipeDef) -> bool:
	if not _recipe_can(r):
		return false
	var needs := _recipe_needs(r)
	var was := inv.duplicate(true)
	var bag := lit_bag.duplicate()
	var it := {}
	if r.gives == 9:
		if not _cargo_mend(float(r.amount)):
			return false
	elif r.gives != 5:
		it = _recipe_make(r)
		if it.is_empty():
			return false
	for id: String in needs:   # сперва забрать материалы: освободится место
		_mat_take(id, int(needs[id]))
	if not it.is_empty() and not _add_to_inv(it):
		for i in was.size():
			inv[i] = was[i]
		lit_bag = bag
		_craft_note(_craft().no_room)
		return false
	if r.gives == 5:
		torches += r.amount
	sv["gold"] = int(sv.get("gold", 0)) - r.gold
	var what := "%s ×%d" % [_iname(it), int(it["count"])] if int(it.get("count", 1)) > 1 else (_iname(it) if not it.is_empty() else r.title)
	_log(what, Color(1.0, 0.88, 0.6))
	Audio.play("potion" if r.where == 0 else "gather", player.global_position)
	_craft_note(what)
	_quest_hud()
	_recalc()
	_hero_save()
	return true

# ───── ЕДА ─────

func _food_def() -> RecipeDef:
	return _recipe(String(food.get("id", ""))) if not food.is_empty() else null

func _food_k(field: String) -> float:
	var r := _food_def()
	return float(r.get(field)) * _craft().power if r != null else 0.0

func _food_is(field: String) -> bool:
	var r := _food_def()
	return r != null and bool(r.get(field))

func _food_lure(id: String) -> bool:
	var r := _need_food(id)
	return r != null and r.lure

## нашлась целая еда: в рюкзак. false — некуда
func _food_find(id: String) -> bool:
	var r := _recipe(id)
	return r != null and _add_to_inv(_food_item(r, 1))

# автомат выдаёт банку в рюкзак; некуда или хлам выключен — выпивается сразу, как раньше
func _vend_give(it: Dictionary) -> String:
	var v: VendingDef = it["def"]
	var r := _recipe(v.food)
	if bool(it["dead"]) or not _craft().junk_on or r == null or not r.enabled or not _add_to_inv(_food_item(r, 1)):
		return super(it)
	Audio.play("block", it["pos"], -6.0, 0.7)   # банка стукнула о лоток
	Audio.play("pickup", player.global_position)
	_say("%s — в рюкзаке" % r.title, 2.2)
	_hero_save()
	return r.title

# что даёт блюдо, словами
func _food_text(r: RecipeDef) -> String:
	var p := _food_parts(r)
	var n: int = p.find_custom(func(s: String) -> bool: return s.begins_with("хватает на "))
	var out := ", ".join(p if n < 0 else p.slice(0, n))
	if n >= 0:
		out += ("; " if out != "" else "") + p[n].trim_prefix("хватает на ") + ": " + ", ".join(p.slice(n + 1))
	if r.lure:
		out += ("; " if out != "" else "") + "любят все существа"
	return _up_first(out)

func _up_first(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)

# то же по одному свойству: сразу, потом «хватает на … мин» и что всё это время действует
func _food_parts(r: RecipeDef) -> Array[String]:
	var k := _craft().power
	var now: Array[String] = []
	if r.heal > 0.0:
		now.append("HP +%d%%" % roundi(minf(1.0, r.heal * k) * 100.0))
	if r.rest > 0.0 and _wdef().needs_enabled:
		now.append("бодрость")
	if r.cure:
		now.append("проходят яд и дурман")
	var w: Array[String] = []
	if r.regen > 0.0:
		w.append("раны затягиваются")
	if r.stamina > 0.0:
		w.append("силы возвращаются быстрее")
	if r.carry > 0.0:
		w.append("груз легче на %d кг" % roundi(r.carry * k))
	if r.speed > 0.0:
		w.append("шаг быстрее на %d%%" % roundi(r.speed * k * 100.0))
	if r.damage > 0.0:
		w.append("удар сильнее на %d%%" % roundi(r.damage * k * 100.0))
	if r.armor > 0.0:
		w.append("броня +%d" % roundi(r.armor * k))
	if r.warm:
		w.append("мороз не страшен")
	if r.cool:
		w.append("жара не страшна")
	if r.quiet > 0.0:
		w.append("тебя труднее заметить")
	if not w.is_empty():
		now.append("хватает на %s мин" % str(snappedf(r.minutes * _craft().last, 0.1)).trim_suffix(".0"))
	return now + w

func _eat(r: RecipeDef) -> void:
	player_hp = minf(max_hp, player_hp + max_hp * r.heal * _craft().power)
	need_rest = minf(100.0, need_rest + r.rest)
	if r.warm:
		need_warm = 100.0
	if r.cool:
		need_cool = 100.0
	if r.cure:
		for k: String in ["poison", "confuse", "blind"]:
			timed.erase(k)
	if _food_lasts(r):
		food = {"id": _recipe_id(r), "t": r.minutes * _craft().last * 60.0}
	if _craft().junk_on and _lit_def().enabled and _lit_kind(r.leaves) != null:
		lit_bag[r.leaves] = int(lit_bag.get(r.leaves, 0)) + 1
	_needs_shown = "-"
	Audio.play("potion", player.global_position)
	_say(_craft().eaten.replace("{what}", r.title).replace("{effect}", _food_text(r)), 3.5, Color(1.0, 0.88, 0.65))
	_recalc()

## кнопка в пульте (P → «Мир» → «Готовка и крафт»): всего понемногу, чтобы попробовать поделки сразу
func _junk_trial() -> String:
	if not _craft().junk_on:
		return "Хлам с дороги выключен: сначала поставь галочку и сохрани"
	for k: LitterKindDef in _lit_kinds():
		if k.food == "":
			lit_bag[_lit_id(k)] = maxi(10, int(lit_bag.get(_lit_id(k), 0)))
	var room := true
	for id: String in ["kola", "shokoladka"]:
		room = room and _add_to_inv(_food_item(_recipe(id), 3))
	for id: String in ["daisy", "herb", "mushroom", "root"]:
		room = room and (_mat_count(id) >= 4 or _add_to_inv(_mat_item(id, 4)))
	_recalc()
	_hero_save()
	return "Хлам в мешке. Закрой пульт, сядь у костра (E, ещё раз E) — вкладка «%s»%s" % [_craft().tab_craft, "" if room else ". Рюкзак полон: трав или еды влезло не всё"]

# есть ли у блюда действие на время; у шоколадки — только сразу, и прежнего блюда она не сбивает
func _food_lasts(r: RecipeDef) -> bool:
	return r.regen > 0.0 or r.stamina > 0.0 or r.carry > 0.0 or r.speed > 0.0 or r.damage > 0.0 or r.armor > 0.0 or r.quiet > 0.0 or r.warm or r.cool

func _drink(it: Dictionary) -> void:
	if String(it["slot"]) != "food":
		super(it)
		return
	var r := _recipe(String(it.get("id", "")))
	if r == null:
		_say("Это уже не съесть", 1.5)   # рецепт убрали из config/recipes
		return
	it["count"] = int(it["count"]) - 1
	if int(it["count"]) <= 0:
		for i in inv.size():
			if is_same(inv[i], it):
				inv[i] = {}
	_eat(r)

func _item_desc(it: Dictionary) -> String:
	match String(it.get("slot", "")):
		"food":
			var r := _recipe(String(it.get("id", "")))
			return "%s ×%d. %s\n%s. Правая кнопка — съесть; или возьми в руку и нажми левую." % [_iname(it), int(it["count"]), r.description, _food_text(r)] if r != null else _iname(it)
		"mat":
			var md: MaterialDef = _materials().get(String(it.get("id", "")))
			if md == null:
				return super(it)
			var uses: Array[String] = []
			for r: RecipeDef in _recipes():
				if _recipe_open(r) and _recipe_needs(r).has(md.id) and _recipe_on(r):
					uses.append(r.title.to_lower())
			var out := "%s ×%d. %s" % [_iname(it), int(it["count"]), md.description]
			if not uses.is_empty():
				out += "\nИдёт в дело: %s." % ", ".join(uses)
			if md.id == FIRE_KIT:
				out += "\nПоставить перед собой — [%s]. Там же и сложить обратно." % CFG.key_fire
			if md.quests:
				out += "\nЭто просят принести в заданиях."
			return out
	return super(it)

func _food_tick(delta: float) -> void:
	if food.is_empty():
		return
	if player_hp > 0.0:
		player_hp = minf(max_hp, player_hp + max_hp * _food_k("regen") * delta / 60.0)
	food["t"] = float(food["t"]) - delta
	if float(food["t"]) <= 0.0 or _food_def() == null:
		food = {}
		_recalc()

# зовётся, пока игра идёт: и на поверхности, и в пещерах
func _needs_tick(delta: float) -> void:
	_food_tick(delta)
	super(delta)

func _prog_bonus() -> Dictionary:
	var b := super()
	if _food_def() != null:
		b["dmg"] = float(b.get("dmg", 0.0)) + _food_k("damage")
		b["spd"] = float(b.get("spd", 0.0)) + _food_k("speed")
		b["sregen"] = float(b.get("sregen", 0.0)) + _food_k("stamina")
		b["armor"] = float(b.get("armor", 0.0)) + _food_k("armor")
	return b

func _cargo_weight() -> float:
	return maxf(0.0, super() - _food_k("carry"))

func _night_seen_k(e: Dictionary) -> float:
	return super(e) * (1.0 - minf(0.95, _food_k("quiet")))

func _climate_cold(night_rate: float, cloth: int, dt: float) -> float:
	var r := super(night_rate, cloth, dt)
	return minf(r, 0.0) if _food_is("warm") else r

func _chill_hero(amount: float) -> float:
	return 100.0 if _food_is("warm") else super(amount)

func _climate_heat_tick(dt: float) -> void:
	var was := need_cool
	super(dt)
	if _food_is("cool"):
		need_cool = maxf(was, need_cool)

# нечем зажечь: что нужно и где это взять
func _light_none(kind: String, cost: int) -> String:
	var t := "Нет факелов" if kind == "torch" else "Для костра нужно факелов: %d" % cost
	return t + (". Их делают в меню: Tab, вкладка «%s»" % _craft().menu_title if kind == "torch" else ". Или сделай костёр в меню: Tab, вкладка «%s»" % _craft().menu_title) if _craft().menu_on and CFG.menu_on else t

# ───── ОКНО ─────

func _craft_tab_on(where: int) -> bool:
	var d := _craft()
	return where < 3 and bool([d.cook_on, d.craft_on or d.menu_on, d.smith_on][where])

func _fire_tabs() -> Array:
	return [0, 1].filter(func(t: int) -> bool: return _craft_tab_on(t))

func _campfire_text() -> String:
	if not sitting or _fire_tabs().is_empty():
		return super()
	var d := _craft()
	var t := d.fire_text if _fire_tabs().size() > 1 else (d.tab_cook if _fire_tabs()[0] == 0 else d.menu_title)
	return "[E] %s  ·  [%s] Встать" % [t, CFG.key_sit]

func _campfire_rest() -> void:
	if not sitting or _fire_tabs().is_empty():
		super()
		return
	_craft_open(false)

# у кузнеца: строка в его окне
func _forge_rows(rows: Array) -> void:
	if _craft_tab_on(2) and not _recipes(2).is_empty():
		rows.append({"text": "Выковать новое из твоей руды", "button": "Показать", "enabled": true})
		_tavern_actions.append(["forge", {}])

var _craft_view := false   # открыто вкладкой меню

# рядом с костром котелок и отвар работают и из меню на Tab
func _craft_by_fire() -> bool:
	return _fire_by(player.global_position, 4.0)

# в меню мастерят только поделки и только с галочкой menu_on; еда — если рядом костёр; остальное там посмотреть
func _craft_look() -> bool:
	return _craft_view and not (_craft_tab == 1 and _craft().menu_on or _craft_tab == 0 and _craft_by_fire())

func _craft_ui_make() -> void:
	if craft_ui == null:
		craft_ui = (load("res://scenes/ui/craft_panel.tscn") as PackedScene).instantiate()
		pause_ui.get_parent().add_child(craft_ui)
		craft_ui.hide()
		craft_ui.make.connect(_craft_make)
		craft_ui.tab_changed.connect(func(i: int) -> void:
			_craft_tab = _craft_tabs()[i]
			_craft_note("")
			_craft_show(false))
		craft_ui.closed.connect(_craft_close)

func _craft_open(forge: bool, view := false) -> void:
	_craft_ui_make()
	_craft_forge = forge
	_craft_view = view
	var tabs := _craft_tabs()
	if not tabs.has(_craft_tab):
		_craft_tab = tabs[0]
	if _craft().menu_on and view and not craft_ui.visible and tabs.has(1):
		_craft_tab = 1   # меню открывается там, где можно мастерить
	if _craft().guess and (not view or _craft().menu_on):
		for r: RecipeDef in _recipes():
			if not _recipe_open(r) and r.where in tabs and (not view or r.where == 1) and _recipe_on(r) and _recipe_can(r):
				_recipe_learn(_recipe_id(r))
	_set_scr("craft")
	craft_ui.kind = _craft().look
	craft_ui.top = float(call("_menu_top"))
	_craft_note("")
	_craft_show(false)
	craft_ui.show()

func _craft_tabs() -> Array:
	if _craft_view:
		return [0, 1, 2].filter(func(t: int) -> bool: return _craft_tab_on(t))
	return [2] if _craft_forge else _fire_tabs()

func _craft_close() -> void:
	_set_scr("play")
	if _craft_forge and not _smith_npc.is_empty():
		_open_smith(_smith_npc)   # назад к кузнецу

func _craft_note(t: String) -> void:
	if craft_ui != null:
		craft_ui.note(t)

func _craft_tab_name(t: int) -> String:   # «Дом» добавляет 12x_home.gd
	return [_craft().tab_cook, _craft().tab_craft, _craft().tab_smith][t]

func _craft_show(keep: bool) -> void:
	var d := _craft()
	var tabs := _craft_tabs()
	var was := _craft_rows if keep else []
	_craft_rows = []
	var rows: Array = []
	_craft_first(rows)
	if _craft_tab == 0:
		_brew_add(rows)
	var list := _craft_order(_recipes(_craft_tab).filter(_recipe_on), was)
	for pass_i in 2:   # закрытые — в конце
		for r: RecipeDef in list:
			if _recipe_open(r) == (pass_i == 0):
				_craft_rows.append(_recipe_id(r))
				var row := _craft_row(r)
				row["props"] = _craft_props(r)
				rows.append(row)
		if pass_i == 0 and _craft_tab == 1 and (not _craft_view or _craft_by_fire()) and not tabs.has(0):   # у костра без котелка отвар — среди поделок
			_brew_add(rows)
	craft_ui.look_only(_craft_look(), _craft_view)
	craft_ui.show_rows(tabs.map(_craft_tab_name), tabs.find(_craft_tab), rows,
		("Готовят у костра, куют у кузнеца" if _craft().menu_on else "Готовят и мастерят у костра, куют у кузнеца") if _craft_look() else "Золото %d  ·  факелов %d  ·  костров %d" % [int(sv.get("gold", 0)), torches, _mat_count(FIRE_KIT)], keep)

# в каком порядке показать (13e2_next_step.gd). was — строки, пока окно открыто: порядок не меняется
func _craft_order(list: Array, _was: Array) -> Array:
	return list

func _need_row(id: String, n: int) -> Dictionary:
	var it := _mat_item(id)
	return {"icon": _item_icon(it) if not it.is_empty() else null, "name": _mat_title(id), "have": _mat_count(id), "need": n, "where": _need_where(id)}

func _craft_row(r: RecipeDef) -> Dictionary:
	if not _recipe_open(r):
		return {"title": _craft().closed_title, "icon": null, "desc": r.hint, "closed": true, "needs": [], "effect": "", "can": false, "now": false}
	var needs := _recipe_needs(r)
	var row := {"title": r.title + (" ×%d" % r.amount if r.amount > 1 and r.gives != 9 else ""), "desc": r.description, "can": _recipe_can(r), "now": r.gives == 0, "effect": "", "gold": r.gold,
		"needs": needs.keys().map(func(id: String) -> Dictionary: return _need_row(id, int(needs[id]))), "do": ["Приготовить", "Сделать", "Выковать"][r.where]}
	row["icon"] = _recipe_icon(r)
	match r.gives:
		0:
			row["effect"] = "\n".join(_food_parts(r).map(_up_first))
		5:
			row["effect"] = "Сейчас факелов: %d. Два факела — это костёр" % torches if _wdef().campfire_cost == 2 else "Сейчас факелов: %d" % torches
		10 when r.item == FIRE_KIT:
			row["effect"] = "Сейчас костров: %d. Поставить перед собой — [%s]" % [_mat_count(FIRE_KIT), CFG.key_fire]
		7:
			var w := _weapon()
			var wd := _weapon_by_file(r.item)
			row["effect"] = _weapon_text(wd) if wd != null else "Выйдет %s: «%s»" % [["обычное", "добротное", "редкое", "легендарное"][r.rarity], String(w["n"])] if w.has("n") else "Какое выйдет, такое выйдет. Возьми в руку оружие, и новое будет того же вида"
		9:
			row["effect"] = "Целость посылки +%d%%" % r.amount
			var worst := _cargo_worst()
			if worst < 0.0 or worst >= 99.5:
				row["can"] = false
				row["effect"] = "Сейчас чинить нечего" if worst >= 0.0 else "Ты ничего не несёшь"
	if _news_fresh("craft").has(_recipe_id(r)):
		row["title"] = String(row["title"]) + " · новое"
	return row

# чем это оружие отличается, словами из его файла; числа — _craft_props
func _weapon_text(d: WeaponDef) -> String:
	var w: Array[String] = []
	if d.kind == "magic":
		w.append(_up_first(ELEM_DESC[_make_weapon(0, d.title, true)["elem"]]))
		w.append("MP %d" % int(d.mana))
	if d.push >= 2.0:
		w.append("Враги улетают")
	if d.stun >= 0.3:
		w.append("Оглушает")
	if d.crit > 0.0:
		w.append("Чаще бьёт в больное место")
	return "\n".join(w)

# числа вещи (урон, броня, блок…) по одному: те же, что потом в рюкзаке. Случайное у вещи не показываем: в двух образцах оно разное
func _craft_props(r: RecipeDef) -> Array[String]:
	var out: Array[String] = []
	if not _recipe_open(r):
		return out
	var it := _craft_sample(r)
	if it.is_empty():
		return out
	var twin := _item_desc(_craft_sample(r)).replace(" | ", "\n").split("\n")
	var rows := _item_desc(it).replace(" | ", "\n").split("\n")
	for s: String in rows.slice(1):
		if s in twin and not s.begins_with("Цена") and _craft_num.search(s) != null:
			out.append(s)
	return out

var _craft_num := RegEx.create_from_string("^[^\\d,.:—(]{2,26} [+x−-]?\\d[^,.]*(?:\\.\\d+[^,.]*)?$")

# вещь, какой она выйдет (пусто — чисел у неё нет)
func _craft_sample(r: RecipeDef) -> Dictionary:
	match r.gives:
		6, 8, 13:
			return _recipe_make(r)
		7:
			var kind := _weapon_title(r.item) if r.item != "" else _craft_alike()
			return _at_hero_level(_make_weapon.bind(r.rarity, kind, true)) if kind != "" else {}
	return {}

# какого вида выйдет оружие без своего файла
func _craft_alike() -> String:
	return String(_weapon().get("n", ""))

# ───── ИКОНКИ ЗАРАНЕЕ: по одной, пока игрок гуляет, чтобы окно открывалось уже с картинками ─────

const WARM_GAP := 0.25      # секунд между иконками

var _warm_list: Array[Callable] = []
var _warm_at := 0
var _warm_t := 3.0

func _card_tick() -> void:
	super()
	if scr != "play" or not IconVox.def().enabled:
		return
	_warm_t -= get_process_delta_time()
	if _warm_t > 0.0 or not IconFine.idle():
		return
	_warm_t = WARM_GAP
	if _warm_at >= _warm_list.size():      # круг пройден: через минуту ещё раз, могли открыться новые рецепты
		_warm_t = 60.0 if not _warm_list.is_empty() else WARM_GAP
		_warm_list = _craft_warm_list()
		_warm_at = 0
		return
	_warm_list[_warm_at].call()
	_warm_at += 1

func _craft_warm_list() -> Array[Callable]:
	var out: Array[Callable] = []
	var mats := {}
	for r: RecipeDef in _recipes():
		if _recipe_open(r) and _recipe_on(r):
			out.append(_recipe_icon.bind(r))
			mats.merge(_recipe_needs(r))
	for id: String in mats:
		out.append(func() -> void: _item_icon(_mat_item(id)))
	return out

# картинка вещи, которую не жалко показать: сама вещь случайная, поэтому только вид
func _recipe_icon(r: RecipeDef) -> Texture2D:
	if r.icon != null:
		return IconVox.icon([_recipe_id(r)], {}, r.icon, IconVox.redrawn(r.icon))
	match r.gives:
		5: return IconVox.icon(["torch"], {}, _tex("torch"), IconVox.redrawn(_tex("torch")))
		7 when r.item != "": return _item_icon(_at_hero_level(_make_weapon.bind(r.rarity, _weapon_title(r.item), true)))
		7: return _item_icon(_weapon()) if _weapon().has("n") else _item_icon({"slot": "weapon", "n": "Меч", "icon": "sword"})
		8: return _item_icon({"slot": r.item, "name": r.item_name, "icon": {"shield": "shield", "head": "helmet", "body": "chest", "feet": "boots"}.get(r.item, "shield")})
		9: return IconVox.icon(["cargo"], {}, _tex("crate"), IconVox.redrawn(_tex("crate")))
	return _item_icon(_recipe_make(r))

# строки раньше всех рецептов: сон у костра (12z9m_fire_night.gd)
func _craft_first(_rows: Array) -> void:
	pass

func _brew_add(rows: Array) -> void:
	if _camp().brew_on:
		_craft_rows.append(BREW_ID)
		rows.append(_brew_row())

func _brew_row() -> Dictionary:
	var cd := _camp()
	var have := 0
	var names: Array[String] = []
	for id: String in cd.brew_from:
		have += _mat_count(id)
		names.append(_mat_title(id).to_lower())
	return {"title": "Горячий отвар", "icon": IconVox.icon(["brew"], {}, _tex("potion", {"L": Color(0.9, 0.6, 0.25)})), "desc": "Любые травы, ягоды и грибы, лишь бы горячее.", "can": not _brew_pick().is_empty(), "now": false,
		"effect": ("Прошлый отвар ещё греет" if brew_t > 60.0 else "%s мин: холод не страшен, силы возвращаются быстрее. Не мешает другой еде" % str(cd.brew_minutes).trim_suffix(".0")),
		"needs": [{"icon": null, "name": "Что найдётся в сумке", "have": have, "need": cd.brew_need, "where": ", ".join(names)}], "do": "Заварить"}

func _craft_make(i: int, now: bool) -> void:
	if _craft_look() or i < 0 or i >= _craft_rows.size():
		return
	var id := String(_craft_rows[i])
	if id == BREW_ID:
		if not _brew_pick().is_empty():
			_brew_do()
			_craft_note("Горячий отвар. Холод отступает надолго")
			_hero_save()
	else:
		var r := _recipe(id)
		if r != null and _recipe_open(r) and _recipe_do(r) and now:
			for it: Dictionary in inv:
				if String(it.get("slot", "")) == "food" and String(it.get("id", "")) == id:
					_drink(it)
					break
			_craft_note("%s: съедено" % r.title)
			_hero_save()
	_craft_show(true)
