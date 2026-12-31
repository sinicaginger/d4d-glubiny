extends "res://scripts/dungeon/13d_wheel.gd"
# ГЛУБИНЫ · подземелье · МЫСЛИ ГЕРОЯ: чем стоит заняться, без советов
# Цепочка файлов: 01_data → … → 13c_menu → 13d_wheel → 13e_guide → … → dungeon.gd (каждый расширяет предыдущий).
#
# Справа под картой, где раньше были задачи, едва заметно. Две части, у каждой своя галочка (config/guide.tres):
# мысль героя — пара слов при входе и при перемене, через несколько секунд тает; значок — маленькая картинка без слов, пока дело не сделано.
# Дела по порядку — config/guide_steps, мысли к случаю — config/guide_tips. Из чего и где взять, здесь не пишем: это есть в меню на Tab.
# Подумать своё:  _tip_say("Гроза близко")

const GD_FILE := "res://config/guide.tres"
const GD_STEPS := "res://config/guide_steps/"
const GD_TIPS := "res://config/guide_tips/"

var _gd_steps: Array = []
var _gd_tips: Array = []
var _gd_read := false
var _gd_t := 0.0
var _gd_goal: GuideStepDef = null  # первое несделанное дело
var _gd_told := ""                 # о каком деле герой уже подумал
var _gd_again := 0.0               # через сколько секунд подумать о нём снова
var _gd_line: Array = []           # ждут показа: [текст, секунд]
var _gd_tip := ""
var _gd_tip_t := 0.0               # сколько уже висит
var _gd_tip_len := 0.0
var _gd_calm := 15.0               # сколько ещё молчать
var _gd_after := {}                # имя подсказки → сколько ещё не повторять, с
var _gd_seen := {}                 # имя подсказки → сколько раз показана (хранится у героя)
var _gd_died := false
var _gd_who := ""
var _gd_hearts := 0                # сколько сердец было, когда герой уже смотрел, что из них выходит

var _gd_def: GuideDef = null       # держим, иначе файл читался бы каждый кадр

func _guided() -> GuideDef:
	if _gd_def == null:
		_gd_def = load(GD_FILE) as GuideDef if ResourceLoader.exists(GD_FILE) else GuideDef.new()
	return _gd_def

## «Подсказки» в настройках игры: выключены — ни цели, ни значков, ни мыслей
func _hints() -> bool:
	return bool(Game.sv.get("hints", true))

func _gd_top() -> float:   # где под картой свободно
	var row := floori((CFG.minimap_size - 22.0) / 26.0) + 1   # реликвий в ряду, см. 13_hud.gd
	return 18.0 + CFG.minimap_size + 12.0 + 26.0 * ceilf(relics.size() / float(row))

func _world_begin() -> void:
	super()
	_gd_read = false
	_gd_t = 0.0
	_gd_calm = _guided().first
	_gd_told = ""

func _night_save(h: Dictionary) -> void:
	super(h)
	h["tips"] = _gd_seen.duplicate()

func _night_load(h: Dictionary) -> void:
	super(h)
	_gd_seen = (h.get("tips", {}) as Dictionary).duplicate()

func _death_loss() -> String:
	var t := super()
	_gd_died = _dth_bare
	return t

# ───── ЧЕМ СТОИТ ЗАНЯТЬСЯ ─────

func _gd_home() -> bool:
	return _dom_on() and _dom_saved().any(func(h: Dictionary) -> bool:
		return not (h.get("rooms", []) as Array).is_empty() or not (h.get("tiles", []) as Array).is_empty() and not (h.get("roof", []) as Array).is_empty())

func _gd_weapon() -> bool:
	return inv.any(func(it: Dictionary) -> bool: return String(it.get("slot", "")) == "weapon" and it.has("n"))

# сделана ли вещь по этому рецепту: лежит у героя, надета или стоит в мире
func _gd_made(id: String) -> bool:
	var r := _recipe(id)
	if r == null:
		return false
	match r.gives:
		5:
			return torches > 0
		7 when r.item == "":   # из металла, любого вида: такое или лучше
			return inv.any(func(it: Dictionary) -> bool: return String(it.get("slot", "")) == "weapon" and it.has("n") and _mng_power(it) == 0 and (int(it.get("rarity", 0)) > r.rarity or String(it.get("name", "")).begins_with(r.metal_word.left(3))))
		7:
			var n := _weapon_title(r.item)
			return inv.any(func(it: Dictionary) -> bool: return String(it.get("slot", "")) == "weapon" and String(it.get("n", "")) == n)
		12:
			return _wd_has(r.item)
		10:
			if r.item == "tent" and not tent_at.is_empty():
				return true
			if r.item == FIRE_KIT and placed_lights.any(func(l: Array) -> bool: return String(l[0]) == "fire"):
				return true
			return _mat_count(r.item) > 0
	return inv.any(func(it: Dictionary) -> bool: return String(it.get("name", "")) == r.title) or r.gives == 8 and equip.has(r.item)

# ждёт ли это дело; нет — сделано или в игре такого нет
func _gd_open(s: GuideStepDef) -> bool:
	if not s.enabled or s.or_home and _gd_home():
		return false
	match s.kind:
		0:
			var r := _recipe(s.recipe)
			return r != null and r.enabled and _recipe_on(r) and _recipe_open(r) and not (s.any_weapon and _gd_weapon()) and not _gd_made(s.recipe) and not s.also.any(_gd_made)
		1:
			return _crd().enabled and cr_team.is_empty() and not cr_book.keys().any(_cr_friend) and _cr_all().any(func(k: CreatureDef) -> bool: return k.enabled)
		2:
			return _dom_on() and not _gd_home()
		3:
			return not _gd_lair().is_empty()
		4:
			_gd_hearts = mini(_gd_hearts, _mat_count(HRT_MAT))   # потратил — следующее снова новость
			return _hrt().on_goal and _hrt_can() and _mat_count(HRT_MAT) > _gd_hearts
	return false

func _gd_words(s: GuideStepDef) -> String:
	if s.kind != 3 or not s.text.contains("{"):
		return s.text
	var r := _gd_lair()
	if r.is_empty():
		return ""
	var v: Vector2i = (r["lair"]["cell"] as Vector2i) - _cell_of(player.global_position)
	return s.text.format({"name": r["name"], "side": GOAL_SIDES[posmod(int(round(Vector2(v).angle() / (PI * 0.25))), 8)]})

# логово по силе: сначала в зоне, где герой, потом слабейшее из оставшихся, из равных — ближнее
func _gd_lair() -> Dictionary:
	if not _rm_on() or not _rmd().lairs:
		return {}
	var here := _cell_of(player.global_position)
	var best := {}
	var bk := INF
	for r: Dictionary in realms:
		var lair: Dictionary = r["lair"]
		if bool(r["tiny"]) or not lair.has("cell") or _rm_clear_done(r):
			continue
		var k := float(int(r["lvl"])) * 100000.0 + Vector2((lair["cell"] as Vector2i) - here).length()
		if k < bk:
			bk = k
			best = r
	return best

# ───── МЫСЛИ К СЛУЧАЮ ─────

## подумать что-то своё. true — герой подумает; false — мысли выключены, скажи иначе
func _tip_say(text: String, secs := 0.0) -> bool:
	if not _guided().enabled or not _guided().thoughts or not _hints() or not hud_ui.has_method("set_guide"):
		return false
	_gd_line.append([text, secs if secs > 0.0 else _guided().show_time])
	return true

func _gd_fight() -> bool:
	var p := player.global_position
	return enemies.any(func(e: Dictionary) -> bool:
		return bool(e.get("aggro", false)) and is_instance_valid(e.get("node")) and (e["node"] as Node3D).global_position.distance_squared_to(p) < 400.0)

func _gd_fits(t: GuideTipDef) -> bool:
	match t.moment:
		0:
			var dc := _cycle()
			return surface and _wdef().day_night and not _time_held() and day_time > dc.dusk_start - 0.05 and day_time < dc.dusk and not _gd_home() and not _gd_made("30_palatka") and not _gd_made("29_koster")
		1:
			return surface and _dread_tonight() and _night_dread() > 0.3 and not _tent_inside() and _dom_near(1.0).is_empty() and _light_near_any(18.0) == false
		2:
			return need_warm < 50.0
		3:
			return need_cool < 60.0
		4:
			return need_rest < 30.0
		5:
			return player_hp > 0.0 and player_hp < max_hp * 0.4
		6:
			return _gd_died
		7:
			if not surface or not _crd().enabled:
				return false
			for c: Dictionary in cr_wild:
				var k: CreatureDef = c["def"]
				if _cr_alive(c) and not _cr_friend(k.id) and (c["node"] as Node3D).global_position.distance_squared_to(player.global_position) < 324.0:
					_gd_who = k.title
					return true
		8:
			var vs: Variant = get("veins")   # добыча киркой (12z2_mining.gd)
			if not surface or not vs is Array or not _recipe_ready("28a_kirka") or ["28a_kirka", "28b_kirka_mednaya", "28c_kirka_zheleznaya"].any(_gd_made):
				return false
			var here := _cell_of(player.global_position)
			return (vs as Array).any(func(v: Dictionary) -> bool: return int(v.get("left", 0)) > 0 and Vector2((v["cell"] as Vector2i) - here).length() * CELL < 12.0)
		9:
			return _pd().enabled and stat_pts > 0 and _menu_has("prog")
	return false

func _recipe_ready(id: String) -> bool:
	var r := _recipe(id)
	return r != null and r.enabled and _recipe_on(r)

func _light_near_any(r: float) -> bool:
	return placed_lights.any(func(l: Array) -> bool: return String(l[0]) == "fire" and Vector3(l[1], l[2], l[3]).distance_to(player.global_position) < r)

func _gd_pick(d: GuideDef) -> void:
	if _gd_goal != null and not d.next_goal:   # большая цель и так на виду (13e3_goal.gd)
		var g := _gd_goal.resource_path
		if g != _gd_told or d.again > 0.0 and _gd_again <= 0.0:
			_gd_told = g
			_gd_again = d.again * 60.0
			_gd_line.append([_gd_words(_gd_goal), d.show_time])
			return
	if not d.tips:
		return
	for t: GuideTipDef in _gd_tips:
		var id := t.resource_path.get_file().get_basename()
		if not t.enabled or t.text == "" or float(_gd_after.get(id, 0.0)) > 0.0 or t.times > 0 and int(_gd_seen.get(id, 0)) >= t.times or not _gd_fits(t):
			continue
		_gd_seen[id] = int(_gd_seen.get(id, 0)) + 1
		_gd_after[id] = t.gap * 60.0
		_gd_line.append([t.text.replace("{name}", _gd_who), d.show_time])
		break
	_gd_died = false

# ───── КАЖДЫЙ КАДР ─────

func _guide_tick(delta: float) -> void:
	if not hud_ui.has_method("set_guide"):
		return
	var d := _guided()
	if scr == "lab":
		_gd_read = false   # в пульте могли поправить слова
	if not d.enabled or not world_on or scr != "play" or big_map or player == null or Game.menu_bg or try_biome != null:
		hud_ui.set_guide(d, "", 0.0, null, 0.0)
		return
	_gd_calm = maxf(0.0, _gd_calm - delta)
	_gd_again = maxf(0.0, _gd_again - delta)
	for id: String in _gd_after:
		_gd_after[id] = maxf(0.0, float(_gd_after[id]) - delta)
	_gd_t -= delta
	if _gd_t <= 0.0:
		_gd_t = 0.5
		_gd_look(d)
	if _gd_tip != "":
		_gd_tip_t += delta
		if _gd_tip_t >= _gd_tip_len:
			_gd_tip = ""
			_gd_calm = d.pause
	elif not _gd_line.is_empty():
		_gd_tip = _gd_line[0][0]
		_gd_tip_len = _gd_line[0][1]
		_gd_line.pop_front()
		_gd_tip_t = 0.0
	var a := clampf(minf(_gd_tip_t / 0.8, (_gd_tip_len - _gd_tip_t) / 1.6), 0.0, 1.0) if _gd_tip != "" else 0.0
	var pic: Texture2D = _wheel_icon(_gd_goal.icon) if d.icon and _hints() and _gd_goal != null and _gd_goal.icon != "" else null
	hud_ui.set_guide(d, _gd_tip if d.thoughts and _hints() else "", a, pic, _gd_top())

func _gd_look(d: GuideDef) -> void:
	if not _gd_read:
		_gd_read = true
		_gd_steps = _dir_res(GD_STEPS).filter(func(r: Resource) -> bool: return r is GuideStepDef)
		_gd_tips = _dir_res(GD_TIPS).filter(func(r: Resource) -> bool: return r is GuideTipDef)
	_gd_goal = null
	# задания, история и посылки сами говорят, что делать; в пещере не до того
	if surface and (quests.is_empty() or not _quests_on()) and _story_step() == null and _cargos().is_empty():
		for s: GuideStepDef in _gd_steps:
			if _gd_open(s):
				_gd_goal = s
				break
	if d.thoughts and _hints() and _gd_tip == "" and _gd_line.is_empty() and _gd_calm <= 0.0 and not (d.quiet_in_fight and _gd_fight()):
		_gd_pick(d)
