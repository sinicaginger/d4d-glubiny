extends "res://scripts/dungeon/12z2b_night_root.gd"
# СМЕРТЬ НИ С ЧЕМ: погиб — рюкзак, нижний ряд, надетое, золото и факелы пропадают. Настройки — config/death.tres (DeathDef).
# Где герой просыпается — 12b_world.gd (_world_end_run), 12i_shelters.gd, 12p_angel.gd, 12x_home.gd; кто оживает вместе с ним — 12p_wake.gd.
# Простые вещи, с которыми встают на ноги, — рецепты с галочкой simple (config/recipes), показывает их 12m2_craft.gd.

const DEATH_FILE := "res://config/death.tres"
const DEATH_KEEP := ["pet"]        # из надетого остаётся: спутник — друг, а не вещь

var _dth_md := ""
var _dth_bare := false             # этой смертью что-то отняло

func _death() -> DeathDef:
	return load(DEATH_FILE) as DeathDef if ResourceLoader.exists(DEATH_FILE) else DeathDef.new()

# ───── ЧТО ПРОПАДАЕТ ─────

# файл правили при открытой игре: перечитать. Смотрим только в миг смерти — чтение по часам даёт рывки
func _death_fresh() -> void:
	if not OS.has_feature("editor") or not FileAccess.file_exists(DEATH_FILE):
		return
	var md := FileAccess.get_md5(DEATH_FILE)
	if md != _dth_md and _dth_md != "":
		Game.reread(DEATH_FILE)
	_dth_md = md

func _world_begin() -> void:
	_death_fresh()
	super()

func _death_loss() -> String:
	_death_fresh()
	var d := _death()
	var gold := roundi(float(int(sv.get("gold", 0))) * (d.lose_gold if d.enabled else d.soft_gold))
	sv["gold"] = int(sv.get("gold", 0)) - gold
	var n := 0
	for i in inv.size():
		if (i >= HOTBAR and (d.lose_bag if d.enabled else d.soft_bag)) or (i < HOTBAR and d.enabled and d.lose_belt):
			n += 0 if (inv[i] as Dictionary).is_empty() else 1
			inv[i] = {}
	if not d.enabled:
		return "" if gold <= 0 and n == 0 else "Потеряно: %d золота%s" % [gold, ", вещей из рюкзака: %d" % n if n > 0 else ""]
	held = {}
	food = {}
	brew_t = 0.0
	if d.lose_worn:
		for k: String in equip.keys():
			if not k in DEATH_KEEP and not (equip[k] as Dictionary).is_empty():
				equip.erase(k)
				n += 1
	if d.lose_torches:
		n += torches
		torches = 0
	if d.lose_litter:
		n += lit_bag.size()
		lit_bag = {}
	if d.lose_wonders:
		n += wonders.size()
		wonders = {}
		wd_sleep = {}
	if d.lose_relics:
		n += relics.size()
		_death_relics()
	# подарки «один раз»: выданное однажды само не вернётся при следующем входе в мир
	_umb_given = true
	_bow_given = true
	_rope_given = true
	_glow_given = true
	_death_morning()
	_dth_bare = n > 0 or gold > 0
	return d.text_lost if _dth_bare else ""

# сила реликвий копится в S: собрать его заново без них
func _death_relics() -> void:
	relics.clear()
	_s_base()
	for k: String in surf_bless:
		S[k] = float(S.get(k, 0.0)) + float(surf_bless[k])

# по галочке morning: ночь и вечер пережидает без сознания. Без неё смерть часы не трогает
func _death_morning() -> void:
	var d := _death()
	var dc := _cycle()
	if not d.morning or not _wdef().day_night or _time_held():
		return
	if not _is_night() and dc.dusk - day_time >= d.need_hours / 24.0:
		return
	day_time = dc.day_start
	_dn_t = 0.0

func _world_end_run(won: bool) -> bool:
	_dth_bare = false
	var r := super(won)
	if _dth_bare and _craft().menu_on and _craft().simple_on and _death().text_next != "":
		_log(_death().text_next, Color(1.0, 0.88, 0.6))
	_dth_bare = false
	return r

# ───── КУЛАКИ ─────

func _weapon() -> Dictionary:
	var w := super()
	if not w.has("n") and _body_lvl() > 1 and w["name"] == "Кулаки" and _death().fists_grow:
		w["dmg"] = float(w["dmg"]) * (1.0 + 0.16 * float(_body_lvl() - 1))   # как у оружия: _power в 05_items.gd
	return w
