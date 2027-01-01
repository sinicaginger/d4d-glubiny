extends "res://scripts/dungeon/12z9i_dangers.gd"
# ПАЛАТКА ДЛЯ ДОРОГИ, ДОМ ДЛЯ НАСТОЯЩЕГО ОТДЫХА.
# Палатка: бодрость возвращается не вся (camp.tres → tent_rest), а на морозе без костра рядом не уснуть (tent_cold).
# Дом: высыпаешься полностью и без костра; только там куют вещи из металла (home.tres → craft_only, RecipeDef.at_home)
# и приходят в себя друзья, у которых кончилось HP (heal_only). Дома выключены — эти два правила молчат.

const HW_NEAR := 6.0         # «дома» — внутри или не дальше этого от стен, м

var hw_slept := false        # герой хоть раз провёл ночь в палатке

func _night_save(h: Dictionary) -> void:
	super(h)
	h["tent_slept"] = hw_slept

func _night_load(h: Dictionary) -> void:
	super(h)
	hw_slept = bool(h.get("tent_slept", tent_at.size() > 4 and bool(tent_at[4])))

func _hw_home() -> bool:   # герой у себя дома
	if not surface or not _dom_on() or player == null:
		return false
	var b := _dom_near(HW_NEAR)
	return not b.is_empty() and _dom_shelter(b)

# ───── ПАЛАТКА ─────

# мороз, а костра рядом с палаткой нет
func _hw_cold() -> bool:
	return _camp().tent_cold and surface and not tent_at.is_empty() and _climate_on() and _clim < -0.01 and not _fire_by(_tent_pos(), _camp().ambush_fire)

func _tent_text() -> String:
	return _camp().tent_cold_text + "  ·  [%s] Свернуть" % CFG.key_tent if _sleep_ok() and _hw_cold() else super()

func _tent_use() -> void:
	if not _dom_sleeping and _sleep_ok() and _hw_cold():
		_say(_camp().tent_cold_text, 2.5)
		return
	super()

func _sleep_pass() -> void:
	if _dom_sleeping:
		super()
		return
	var was := need_rest
	var out := _hw_hold()
	super()
	_hw_back(out)
	need_rest = minf(need_rest, maxf(was, _camp().tent_rest))
	hw_slept = hw_slept or not _napped

# ───── ДРУЗЬЯ БЕЗ СИЛ ─────

func _hw_heal() -> bool:
	return _domd().heal_only and _fh_on() and _dom_on()

# кто сейчас без сил и сколько у него HP; пусто — правило молчит
func _hw_hold() -> Dictionary:
	var out := {}
	if _hw_heal():
		for id: String in cr_hp:
			if bool(cr_hp[id]["out"]):
				cr_hp[id]["k"] = minf(float(cr_hp[id]["k"]), _crd().hp_back * 0.5)   # иначе отдых в пути каждый раз объявлял бы его здоровым
				out[id] = float(cr_hp[id]["k"])
	return out

func _hw_back(was: Dictionary) -> void:
	for id: String in was:
		cr_hp[id]["k"] = was[id]
		cr_hp[id]["out"] = true

func _fh_heal(dt: float) -> void:
	var out := {} if _hw_home() else _hw_hold()
	super(dt)
	_hw_back(out)

func _gar_feed(f: Dictionary, id: String) -> void:
	var out := {} if _hw_home() else _hw_hold()
	super(f, id)
	_hw_back(out)

func _ask_gifts(f: Dictionary) -> void:
	var out := {} if _hw_home() else _hw_hold()
	super(f)
	_hw_back(out)

func _fh_tired_text() -> String:
	return _domd().heal_text if _hw_heal() else super()

func _fh_rest_word() -> String:
	if not _hw_heal():
		return super()
	return _crd().resting_word if _hw_home() and _fh_rest else _domd().heal_word

# ───── МЕТАЛЛ КУЮТ ДОМА ─────

func _hw_forge(r: RecipeDef) -> bool:   # сейчас это не сделать: герой не дома
	return r.at_home and _domd().craft_only and _dom_on() and not _hw_home()

func _recipe_can(r: RecipeDef) -> bool:
	return super(r) and not _hw_forge(r)

func _craft_row(r: RecipeDef) -> Dictionary:
	var row := super(r)
	if _recipe_open(r) and _hw_forge(r):
		row["can"] = false
		row["effect"] = (_domd().craft_text + "\n" + String(row["effect"])).trim_suffix("\n")
	return row

# ───── ЗАЧЕМ ДОМ ПРЯМО СЕЙЧАС (цель под картой, 13e3_goal.gd) ─────

# "" — пока незачем
func _hw_why() -> String:
	if _hw_heal() and _fr.any(_fr_out):
		return _domd().why_friend
	if _domd().craft_only and _recipes().any(func(r: RecipeDef) -> bool: return r.at_home and _recipe_on(r) and _recipe_open(r) and _recipe_needs(r).keys().all(func(id: String) -> bool: return _mat_count(id) >= int(_recipe_needs(r)[id]))):
		return _domd().why_metal
	var tent := _camp().tent_on and _camp().tent_rest < 100.0 and _wdef().needs_enabled
	return _domd().why_sleep if hw_slept or not tent else ""

func _hw_bed() -> bool:   # хоть в одном доме есть кровать
	return _dom_saved().any(func(h: Dictionary) -> bool: return (h.get("items", []) as Array).any(func(it: Dictionary) -> bool: return int(it["k"]) == 2))
