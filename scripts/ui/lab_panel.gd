extends PanelContainer
# «Пульт экспериментов» (P в игре). Логика — scripts/dungeon/12d_lab.gd (g — сцена подземелья).
# Ползунки строятся сами: новое поле в game_config / WeaponDef / EnemyDef появится здесь с подписью из комментария ##.

# «★ Главное»: что крутят чаще всего, одним списком. Эти поля показаны только здесь, в своих группах вместо них кнопка сюда
# русские подписи к словам, которые в файлах врагов хранятся латиницей
const WORDS := {"auto": "сам, по виду врага", "melee": "подходит и бьёт", "swarm": "стайный: окружает и кусает с боков", "ranged": "стрелок: держится поодаль", "leaper": "прыгун: прыгает издалека",
	"exploder": "взрывник: подкрадывается и взрывается", "guard": "щитоносец: бить сбоку", "charger": "бьёт с разбега", "caster": "колдун: колдует и зовёт подмогу", "ambusher": "прячется и ждёт",
	"none": "нет", "arrow": "стрела, её можно подобрать", "burn": "поджигает", "poison": "травит", "slow": "замедляет", "homing": "летит за героем",
	"blink": "телепорт к герою", "summon": "призыв", "ring": "кольцо снарядов вокруг", "spray": "веер снарядов в героя", "explode": "взрыв", "spores": "облако спор", "split": "делится на двух маленьких"}
const LabMobs := preload("res://scripts/ui/lab_mobs.gd")
const MAIN := "★ Главное"
const MAIN_ROWS := [
	["Насколько трудно", "enemy_hp_mult", "enemy_damage_mult", "enemy_speed_mult", "max_attackers", "max_shooters"],
	["Как бьют враги (у каждого своё — вкладка «Враг»)", "enemy_aggression", "enemy_windup_mult", "enemy_recover_mult", "enemy_lunge", "heavy_chance", "heavy_damage"],
	["Когда враги замечают и отстают", "enemy_sight_mult", "alert_radius", "aggro_leash"],
	["Герой", "base_hp", "move_speed", "sprint_mult", "max_stamina", "sprint_cost", "sprint_back", "stamina_regen", "jump_velocity", "fall_safe_height", "fall_damage_per_m"],
	["Уворот и парирование", "dodge_cost", "dodge_iframes", "perfect_window", "parry_window"],
	["Лечение, добыча, опыт", "heal_potion", "enemy_heal_drop", "enemy_gear_drop", "gold_mult", "xp_base", "xp_step", "level_cap"],
]

# вкладки «Боя и героя»: группы game_config. Группа, которой здесь нет, соберётся на вкладке «Остальное»
const CFG_TABS := [
	[MAIN, [MAIN]],
	["Бой", ["Бой: удар героя, щит, пинок", "Парирование", "Бой: уворот, серия, ошеломление", "Захват цели (Z)", "Бой: попадания и приёмы врагов", "Сложность", "Темп и враги", "Лечение", "Добыча с врагов", "Смерть"]],
	["Герой", ["Герой", "Движение и падения", "Красться", "Плавание", "Зонтик", "Сидя: отдых и камера", "Умения и хотбар", "Спутник"]],
	["Облик", ["Герой: модель и вещи на нём", "Создание героя", "Воксельный вид", "Герой плоскими картинками (опыт)"]],
	["Камера и экран", ["Камера", "Камера как в Ragnarok Online", "Интерфейс", "Карта и мини-карта", "Сохранение", "Главное меню: кнопки", "Главное меню: фон", "Скорость игры (FPS) и чёткость"]],
	["Подземелья", ["Генератор подземелья", "Этажи", "Биомы на этаже", "Наполнение этажа", "Ловушки", "Генератор пещер (шумы)", "Большая пещера", "Пещеры: темнота и выход", "Разрушаемые стены", "Строительный жезл"]],
	["Тест", ["Тест: прыжок по уровням и бессмертие"]],
]
const REST := "Остальное"
const ALL := "Всё"
const LONG_PAGE := 20   # страница длиннее делится на вкладки по своим группам

var g: Node = null
var sub_open := {}         # какая вкладка открыта внутри длинной страницы: страница → название
var _cfg_tab: String = CFG_TABS[0][0]
var _cfg_strip: OptionButton
var top: HBoxContainer      # верхняя строка: сюда же вкладки кладут свой поиск, чтобы он не занимал отдельную
var _ttl: Label
var _cfg_pick: OptionButton
var _cfg_find: LineEdit
var _arena_tab := "Враги"
var _pick_sub: HFlowContainer   # вкладки внутри «Врага» и «Оружия»
var _tabs: TabContainer
var _arena: VBoxContainer
var _cfg_rows: VBoxContainer
var _en_rows: VBoxContainer
var _we_rows: VBoxContainer
var _group: String = CFG_TABS[0][1][0]
var _find := ""
var _enemy := ""
var _weapon := ""
var _en_pick: OptionButton
var _en_reach: Label
var _set_list: OptionButton
var _set_name: LineEdit
var _status: Label
var _items: VBoxContainer  # вкладка «Вещи» (lab_items.gd)
var _save_btn: Button
var _back_btn: Button
var _bottom: HBoxContainer
var world: VBoxContainer   # вкладка «Мир» (lab_world.gd)

func _ready() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # окно автора: всегда по-русски
	set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	offset_left = -600
	offset_right = -12
	offset_top = 12
	offset_bottom = -12
	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 10)
	add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	m.add_child(vb)
	top = HBoxContainer.new()
	vb.add_child(top)
	_ttl = _label("Пульт экспериментов", 18)
	_ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_ttl)
	var run := CheckBox.new()
	_run = run
	run.text = "игра идёт"
	run.tooltip_text = "Выкл — пока пульт открыт, всё стоит на паузе. Вкл — враги дерутся, и видно, что меняет ползунок"
	run.button_pressed = g.lab_run
	run.focus_mode = Control.FOCUS_NONE
	run.toggled.connect(func(on: bool) -> void: g.lab_run = on)
	top.add_child(run)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.get_tab_bar().focus_mode = Control.FOCUS_NONE
	_tabs.add_theme_font_size_override("font_size", Game.ui_px(14))   # чтобы все семь помещались без стрелок
	for st: String in ["tab_selected", "tab_unselected", "tab_hovered"]:
		var sb := _tabs.get_theme_stylebox(st).duplicate() as StyleBox
		sb.content_margin_left = 7
		sb.content_margin_right = 7
		_tabs.add_theme_stylebox_override(st, sb)
	_quick = HBoxContainer.new()
	vb.add_child(_quick)
	vb.add_child(_tabs)
	_arena = _page("Арена")
	world = (load("res://scripts/ui/lab_world.gd") as GDScript).new()
	world.name = "Мир"
	world.set("g", g)
	world.set("ui", self)
	_build_cfg_tab()
	_build_pick_tab("Враг", true)
	_build_pick_tab("Оружие", false)
	_build_sets_tab()
	_items = _plain_page("Вещи")
	LabItems.build(_items, self)
	_tabs.add_child(world)
	_tabs.move_child(world, 0)
	world.call("setup")
	_tabs.current_tab = 0
	_tabs.tab_changed.connect(func(_i: int) -> void:
		_find = ""
		_cfg_find.text = ""
		refresh())
	_status = _label("", 14)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_status)
	var bot := HBoxContainer.new()
	vb.add_child(bot)
	_bottom = bot
	_save_btn = _button("", func() -> void:
		var want: int = g._lab_changes().size()
		var n: int = g._lab_write()
		refresh()
		_status.text = "Сохранено: %d. Не забудь запушить." % n if n == want else "Сохранено %d из %d: файл занят или защищён" % [n, want])
	_save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot.add_child(_save_btn)
	_back_btn = _button("Забыть несохранённое", func() -> void:
		g._lab_reset_all()
		refresh())
	_back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot.add_child(_back_btn)

# ───── поверх главного меню и окна создания героя (g.lab_at) ─────

const MOTION := "res://config/hero_motion.tres"
const MENU_BG := "Главное меню: фон"
const SPOTS := {"menu": ["Вид меню", "Фон за меню"], "create": ["Поза героя", "Камера и свет"]}
var _quick: HBoxContainer      # кнопки к тому, ради чего пульт здесь открывают
var _run: CheckBox
var _stood := ""

func stand(at: String) -> void:
	_quick.visible = at != ""
	_run.visible = at == ""
	for p: Control in [_arena.get_parent().get_parent(), _items]:      # звать врагов и брать вещи здесь некому
		_tabs.set_tab_hidden(_tabs.get_tab_idx_from_control(p), at != "")
	if _stood != at:
		_stood = at
		_wipe(_quick)
		if at != "":
			for n: String in SPOTS[at]:
				var b := _button(n, go_spot.bind(n))
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				_quick.add_child(b)
			go_spot(SPOTS[at][0])
			return
	refresh()

func go_spot(n: String) -> void:
	_find = ""
	_cfg_find.text = ""
	match n:
		"Вид меню": _go_world(world.LOOKS)
		"Поза героя":
			sub_open[MOTION] = _stance()
			_go_world(MOTION)
		"Фон за меню": _go_cfg("Камера и экран", MENU_BG)
		"Камера и свет": _go_cfg("Облик", "Создание героя")
	refresh()

func _go_world(path: String) -> void:
	_tabs.current_tab = 0
	world.call("_open", world.call("_find_page", path), "")

func _go_cfg(tab: String, group: String) -> void:
	_tabs.current_tab = 2
	_cfg_tab = tab
	_group = group

# у светлых и тёмных стойка своя
func _stance() -> String:
	return "Стойка тёмных" if g.create_ui != null and g.create_ui.call("_val", "mk_race") == 1 else "Стойка светлых"

func race_changed() -> void:
	if String(sub_open.get(MOTION, "")).begins_with("Стойка") and sub_open[MOTION] != _stance():
		sub_open[MOTION] = _stance()
		if _tabs.current_tab == 0:
			refresh()

func _exit_tree() -> void:
	if is_instance_valid(g):
		Game.lab_unsaved = g._lab_changes()

# ───── вкладки ─────

func refresh() -> void:
	var on_world := _tabs.current_tab == 0
	_bottom.visible = not on_world and _tabs.get_current_tab_control() != _items   # у «Мира» свои кнопки записи, вещи в файлы не пишутся
	_status.visible = not on_world
	(world.get("_find_box") as Control).visible = on_world
	_cfg_find.visible = _tabs.current_tab in [2, 3, 4]
	_ttl.visible = not on_world and not _cfg_find.visible
	match _tabs.current_tab:
		0: world.call("fill")
		1: _build_arena()
		2: _fill_cfg()
		3, 4: _fill_found()
		5: _fill_sets("")
		6: (_items.get_meta("show") as Callable).call()
	_count()
	if _tabs.current_tab == 6:
		_status.text = "Нажми на вещь, и она в рюкзаке. Число в углу — сколько уже есть."

func _count() -> void:
	var n: int = g._lab_changes().size()
	_pick_mark(_cfg_strip)
	if is_instance_valid(_pick_sub):
		_strip_mark(_pick_sub)
	_save_btn.text = "Сохранить"
	_save_btn.disabled = n == 0
	_back_btn.disabled = n == 0
	_status.text = "Изменено: %d. Действует сразу, но пропадёт после выхода, если не сохранить." % n if n > 0 else "Всё как в файлах."

func _build_arena() -> void:
	_wipe(_arena)
	var c: Dictionary = g.lab_cfg
	var st := _strip(["Враги", "Оружие", "Мир и герой"], func(n: String) -> void:
		_arena_tab = n
		_build_arena())
	_strip_mark(st, _arena_tab)
	_arena.add_child(st)
	match _arena_tab:
		"Враги": _arena_mobs(c)
		"Оружие": _arena_weapon(c)
		_: _arena_hero()
	_arena.add_child(HSeparator.new())
	var h2 := HBoxContainer.new()
	_arena.add_child(h2)
	var go := _button("В бой! (в игре — %s)" % Game.cfg.lab_repeat_key, func() -> void:
		g._lab_state_save()
		g._set_scr("play")
		g._lab_fight())
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h2.add_child(go)
	h2.add_child(_button("Убрать всех рядом", func() -> void: g._lab_clear(true)))

func _arena_mobs(c: Dictionary) -> void:
	_arena.add_child(_label("Кого поставить", 18))
	var ids: Array = Game.enemy_defs.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return Game.enemy_defs[a].title < Game.enemy_defs[b].title)
	for i in 3:
		var row: Array = c["rows"][i]
		var h := HBoxContainer.new()
		var o := OptionButton.new()
		o.focus_mode = Control.FOCUS_NONE
		o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		o.add_item("— никого —")
		for k in ids.size():
			o.add_item(Game.enemy_defs[ids[k]].title)
			if ids[k] == String(row[0]):
				o.selected = k + 1
		o.item_selected.connect(func(k: int) -> void: row[0] = "" if k == 0 else ids[k - 1])
		h.add_child(o)
		h.add_child(_label("сколько", 14))
		h.add_child(_spin(1, 12, 1, float(row[1]), func(v: float) -> void: row[1] = int(v)))
		_arena.add_child(h)
	_arena.add_child(_line("Уровень врагов (0 — как у тебя, сейчас %d)" % g._might(), _spin(0, 100, 1, float(c["lvl"]), func(v: float) -> void: c["lvl"] = int(v))))
	_arena.add_child(_line("Расстояние, м", _spin(2, 20, 0.5, float(c["dist"]), func(v: float) -> void: c["dist"] = v)))
	_arena.add_child(_check("Манекены: стоят, не бьют и не умирают", c["still"], func(on: bool) -> void: c["still"] = on))
	_arena.add_child(_check("Убирать чужих врагов рядом", c["clear"], func(on: bool) -> void: c["clear"] = on))
	_arena.add_child(_check("Лечить меня перед боем", c["heal"], func(on: bool) -> void: c["heal"] = on))
	_arena.add_child(_check("Показывать замеры боя", c["meter"], func(on: bool) -> void: c["meter"] = on))

func _arena_weapon(c: Dictionary) -> void:
	_arena.add_child(_label("Оружие на пробу", 18))
	var h3 := HBoxContainer.new()
	_arena.add_child(h3)
	var defs: Array = g._weapon_defs()
	var wo := OptionButton.new()
	wo.focus_mode = Control.FOCUS_NONE
	wo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in defs.size():
		wo.add_item(defs[k].title)
		if defs[k].title == String(c["weapon"]):
			wo.selected = k
	wo.item_selected.connect(func(k: int) -> void: c["weapon"] = defs[k].title)
	h3.add_child(wo)
	var ro := OptionButton.new()
	ro.focus_mode = Control.FOCUS_NONE
	for t in ["обычное", "добротное", "редкое", "легендарное"]:
		ro.add_item(t)
	ro.selected = int(c["rar"])
	ro.item_selected.connect(func(k: int) -> void: c["rar"] = k)
	h3.add_child(ro)
	var h4 := HBoxContainer.new()
	_arena.add_child(h4)
	h4.add_child(_button("Взять в руку", func() -> void: g._lab_weapon()))
	h4.add_child(_button("Вернуть своё", func() -> void: g._lab_weapon_back()))

func _arena_hero() -> void:
	_arena.add_child(_label("Мир и герой (только на этот запуск)", 18))
	var sp := HSlider.new()
	sp.min_value = 0.1
	sp.max_value = 1.5
	sp.step = 0.05
	sp.value = g.lab_speed
	sp.custom_minimum_size.x = 180
	sp.focus_mode = Control.FOCUS_NONE
	var spl := _label("×%.2f" % g.lab_speed, 15)
	sp.value_changed.connect(func(v: float) -> void:
		g.lab_speed = v
		spl.text = "×%.2f" % v
		Engine.time_scale = v)
	var h5 := _line("Скорость игры (замедли — рассмотреть удар)", sp)
	h5.add_child(spl)
	_arena.add_child(h5)
	_arena.add_child(_check("Все враги замерли", g.lab_still, func(on: bool) -> void: g.lab_still = on))
	for p: Array in [["god_immortal", "Бессмертие (блок, парирование и уворот работают)"], ["god_stamina", "Бесконечная выносливость"],
			["god_mana", "Бесконечное MP"], ["god_one_hit", "Враги умирают с одного удара"], ["god_unseen", "Враги меня не замечают"]]:
		_arena.add_child(_check(p[1], Game.cfg.test_on and Game.cfg.get(p[0]), func(on: bool) -> void:
			if on and not Game.cfg.test_on:
				# тестовый режим включается только ради этой галочки: остальные «боги» из файла не просыпаются
				for q in ["god_immortal", "god_stamina", "god_mana", "god_one_hit", "god_unseen", "god_no_fall"]:
					Game.cfg.set(q, false)
				Game.cfg.god_speed = 1.0
				g._test_done = true
				Game.cfg.test_on = true
			Game.cfg.set(p[0], on)
			_build_arena()))
	var lv := _spin(1, 100, 1, float(g.level), func(_v: float) -> void: pass)
	var h6 := _line("Стать героем уровня", lv)
	h6.add_child(_button("Стать", func() -> void:
		g._lab_level(int(lv.value))
		_build_arena()))
	h6.visible = g._lv_on()   # без уровней (config/hero_grow.tres) становиться некем
	_arena.add_child(h6)
	_arena.add_child(_note("Тестовый режим включён: герой сейчас не сохраняется, прогресс не испортится." if Game.cfg.test_on and not Game.cfg.test_save
		else "Галочки бога и «Стать» включают тестовый режим: до перезапуска игры герой не сохраняется."))

func _build_cfg_tab() -> void:
	var page := _plain_page("Бой и герой")
	var names: Array = CFG_TABS.map(func(t: Array) -> String: return t[0])
	if not _cfg_groups(REST).is_empty():
		names.append(REST)
	_cfg_strip = _pick_tabs(names, _cfg_go, func(n: String) -> bool:
		var gs := _cfg_groups(n)
		return g._lab_list(g.LAB_GC).any(func(p: Dictionary) -> bool: return (in_main(p["name"]) if n == MAIN else gs.has(p["group"]) and not in_main(p["name"])) and g._lab_is_changed(g.LAB_GC, p["name"])))
	var h := HBoxContainer.new()
	page.add_child(h)
	h.add_child(_cfg_strip)
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.clip_text = true
	o.fit_to_longest_item = false
	o.item_selected.connect(func(i: int) -> void:
		_group = o.get_item_text(i)
		_fill_cfg()
		_to_top(_cfg_rows))
	_cfg_pick = o
	h.add_child(o)
	var f := LineEdit.new()
	f.placeholder_text = "поиск: радиус, урон…"
	f.clear_button_enabled = true
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.text_changed.connect(func(t: String) -> void:
		_find = t.strip_edges().to_lower()
		_fill_found())
	top.add_child(f)
	top.move_child(f, 0)
	_cfg_find = f
	_cfg_rows = _scroll(page)

# группы вкладки, какие есть в game_config
func _cfg_groups(tab: String) -> Array:
	if tab == MAIN:
		return [MAIN]
	var have: Array = []
	for p: Dictionary in g._lab_list(g.LAB_GC):
		if world.owner_of(g.LAB_GC, p["name"]) != "":
			continue
		if not have.has(p["group"]) and p["group"] != "Пульт экспериментов":
			have.append(p["group"])
	for t: Array in CFG_TABS:
		if t[0] == tab:
			return (t[1] as Array).filter(func(x: String) -> bool: return have.has(x))
		have = have.filter(func(x: String) -> bool: return not (t[1] as Array).has(x))
	return have

func _cfg_go(tab: String) -> void:
	_cfg_tab = tab
	_group = _cfg_groups(tab)[0]
	_find = ""
	_cfg_find.text = ""
	_fill_cfg()
	_to_top(_cfg_rows)

func _fill_found() -> void:
	match _tabs.current_tab:
		2: _fill_cfg()
		3: _fill_enemy()
		4: _fill(_we_rows, _weapon_path(), "", _find)

# вкладка «Враг»: сверху — на сколько он достаёт на самом деле и где водится, ниже настройки
func _fill_enemy() -> void:
	_fill(_en_rows, _enemy_path(), "", _find)
	_en_reach.text = _reach_text()

func _reach_text() -> String:
	var d := Game.enemy_defs[_enemy] as EnemyDef
	var ai: String = g._auto_ai(_enemy) if d.ai == "auto" else d.ai
	var t := ""
	if ai == "ranged" or ai == "caster":
		t = "Стреляет с %.1f м." % d.shoot_from
	elif ai == "exploder":
		t = "Взрывается, подойдя на %.1f м." % d.explode_at
	else:
		var l: float = 0.0 if d.flying else d.lunge if d.lunge >= 0.0 else Game.cfg.enemy_lunge
		t = "Бьёт с %.1f м, достаёт до %.1f м: радиус %.1f + запас %.1f + рывок %.1f." % [d.reach, d.reach + d.hit_extra + l, d.reach, d.hit_extra, l]
		if ai == "leaper":
			t += " Ещё прыгает с %.1f–%.1f м." % [d.leap_from.x, d.leap_from.y]
		elif ai == "charger":
			t += " Ещё разбегается с %.1f–%.1f м." % [d.charge_from.x, d.charge_from.y]
	var where: Array = LabMobs.homes(_enemy)
	if _enemy == "galewing":
		return "Бросается сверху. Где живёт, как летает и нападает — P → «Мир» → «Враги» → «Птицы на возвышениях»."
	return t + "\nНа полях: %s." % (", ".join(where) if not where.is_empty() else "ни в одном биоме")

## открыть вкладку «Враг» на этом враге (и найти в ней слово)
func open_enemy(id: String, find := "") -> void:
	_enemy = id
	for k in _en_pick.item_count:
		if _en_pick.get_item_metadata(k) == id:
			_en_pick.selected = k
	_tabs.current_tab = 3
	_cfg_find.text = find
	_find = find.to_lower()
	refresh()
	_to_top(_en_rows)

func _fill_cfg() -> void:
	_cfg_pick.clear()
	for t: String in _cfg_groups(_cfg_tab):
		_cfg_pick.add_item(t)
		if t == _group:
			_cfg_pick.selected = _cfg_pick.item_count - 1
	_pick_mark(_cfg_strip, _cfg_tab)
	if _group == MAIN and _find == "":
		_fill_main()
	else:
		_fill(_cfg_rows, g.LAB_GC, _group, _find)
	if g.lab_at == "menu" and _group == MENU_BG and _find == "":
		_cfg_rows.add_child(_button("Перестроить фон", func() -> void:
			Game.lab_again = "Фон за меню"
			Game.go(Game.SCENE_MENU)))
		_cfg_rows.move_child(_cfg_rows.get_child(-1), 0)
		_cfg_rows.add_child(_note("Камера и час видны сразу. Другой сид и галочки фона — после «Перестроить фон»."))
		_cfg_rows.move_child(_cfg_rows.get_child(-1), 0)

static func in_main(nm: String) -> bool:
	return MAIN_ROWS.any(func(r: Array) -> bool: return r.find(nm) > 0)

func _fill_main() -> void:
	_wipe(_cfg_rows)
	var by := {}
	for p: Dictionary in g._lab_list(g.LAB_GC):
		by[p["name"]] = p
	for r: Array in MAIN_ROWS:
		_cfg_rows.add_child(_label(r[0], 17))
		for nm: String in r.slice(1):
			_cfg_rows.add_child(_prop_row(g.LAB_GC, by[nm]))
	_cfg_rows.add_child(_label("Рядом по смыслу", 17))
	for x: Array in [["Сколько стай и кто где водится →", func() -> void: world.call("_open", world.call("_find_page", "mobs"), "")],
			["Уровни врагов по расстоянию →", func() -> void: world.call("_open", world.call("_find_page", "Мир: Враги: уровни и сколько их"), "")],
			["Что вообще есть в игре: галочки →", func() -> void: world.call("_open", world.call("_find_page", "stuff"), "")]]:
		_cfg_rows.add_child(_button(x[0], func() -> void:
			_tabs.current_tab = 0
			(x[1] as Callable).call()))

func _build_pick_tab(title: String, enemy: bool) -> void:
	var page := _plain_page(title)
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	page.add_child(o)
	if enemy:
		var ids: Array = Game.enemy_defs.keys()
		ids.sort_custom(func(a: String, b: String) -> bool: return Game.enemy_defs[a].title < Game.enemy_defs[b].title)
		_enemy = String(g.lab_cfg["rows"][0][0])
		if not ids.has(_enemy):
			_enemy = ids[0]
		for k in ids.size():
			o.add_item(Game.enemy_defs[ids[k]].title)
			if ids[k] == _enemy:
				o.selected = k
			o.set_item_metadata(k, ids[k])
		o.item_selected.connect(func(k: int) -> void:
			_enemy = ids[k]
			refresh())
		_en_pick = o
		_en_reach = _note("")
		page.add_child(_en_reach)
		_en_rows = _scroll(page)
	else:
		var defs: Array = g._weapon_defs()
		_weapon = String(g._weapon().get("n", defs[0].title))
		for k in defs.size():
			o.add_item(defs[k].title)
			if defs[k].title == _weapon:
				o.selected = k
		o.item_selected.connect(func(k: int) -> void:
			_weapon = defs[k].title
			refresh())
		page.add_child(_note("Меняется сразу и у оружия в руке. Числа — для обычной вещи 1-го уровня."))
		_we_rows = _scroll(page)

func _enemy_path() -> String:
	return (Game.enemy_defs[_enemy] as Resource).resource_path

func _weapon_path() -> String:
	for d: Resource in g._weapon_defs():
		if d.get("title") == _weapon:
			return d.resource_path
	return (g._weapon_defs()[0] as Resource).resource_path

func _build_sets_tab() -> void:
	var page := _plain_page("Наборы")
	page.add_child(_note("Набор запоминает все ползунки боя, героя и сложности, чтобы сравнить два варианта: сохрани «А», покрути, сохрани «Б» и переключайся. Враги и оружие входят, если изменены. Файлы игры набор не трогает, пока не нажмёшь «Сохранить»."))
	_set_name = LineEdit.new()
	_set_name.placeholder_text = "название, например «быстрый бой»"
	page.add_child(_set_name)
	page.add_child(_button("Сохранить как набор", func() -> void:
		var ok: bool = g._lab_set_save(_set_name.text)
		_fill_sets(_set_name.text.strip_edges().validate_filename())
		_status.text = "Набор сохранён." if ok else "Напиши название набора."))
	page.add_child(HSeparator.new())
	_set_list = OptionButton.new()
	_set_list.focus_mode = Control.FOCUS_NONE
	page.add_child(_set_list)
	var h := HBoxContainer.new()
	page.add_child(h)
	h.add_child(_button("Включить", func() -> void:
		if _set_list.selected >= 0:
			var ok: bool = g._lab_set_load(_set_list.get_item_text(_set_list.selected))
			_count()
			if not ok:
				_status.text = "Набор не читается."))
	h.add_child(_button("Удалить", func() -> void:
		if _set_list.selected >= 0:
			g._lab_set_delete(_set_list.get_item_text(_set_list.selected))
			_fill_sets("")))

func _fill_sets(sel: String) -> void:
	var was := _set_list.get_item_text(_set_list.selected) if sel == "" and _set_list.selected >= 0 else sel
	_set_list.clear()
	for s: String in g._lab_sets():
		_set_list.add_item(s)
		if s == was:
			_set_list.selected = _set_list.item_count - 1

# ───── строки настроек ─────

func _fill(box: VBoxContainer, path: String, group: String, find: String) -> void:
	_wipe(box)
	var grp := ""
	var n := 0
	var away := {}
	var list: Array = g._lab_list(path).filter(func(p: Dictionary) -> bool:   # одна настройка — одно место: остальное на вкладке «Мир»
		var o: String = world.owner_of(path, p["name"])
		if o != "" and (group == "" or p["group"] == group):
			away[o] = true
		return o == "")
	if path == g.LAB_GC and find == "":   # самое нужное — на «★ Главное», здесь остальное
		var was := list.size()
		list = list.filter(func(p: Dictionary) -> bool: return p["group"] != group or not in_main(p["name"]))
		if list.size() < was:
			box.add_child(_button("Ещё %d из этой темы — на «%s» →" % [was - list.size(), MAIN], _cfg_go.bind(MAIN)))
	var last := []   # у врага сначала настройки, кнопки в другие места — в конце
	for o: String in away:
		if find == "":
			var b: Control = world._way_to(o, path)
			if b is Button:
				b.pressed.connect(func() -> void: _tabs.current_tab = world.get_parent().get_index())
			box.add_child(b)
			if path.begins_with(g.ENEMIES):
				last.append(b)
	if group == "" and find == "":
		list = list.filter(func(p: Dictionary) -> bool: return not g._lab_temp(p["name"]) and String(p["name"]) != "id")
		var subs := _sub_tabs(path.get_base_dir(), list)
		if not subs.is_empty():
			for p: Dictionary in subs["first"]:
				box.add_child(_prop_row(path, p))
			_pick_sub = _strip(subs["names"], func(nm: String) -> void:
				sub_open[subs["key"]] = nm
				_fill(box, path, group, find)
				_to_top(box), func(nm: String) -> bool:
					return (subs["tabs"] as Dictionary).get(nm, []).any(func(p: Dictionary) -> bool: return g._lab_is_changed(path, p["name"])))
			_strip_mark(_pick_sub, subs["cur"])
			box.add_child(_pick_sub)
			list = subs["list"]
			grp = subs["cur"]
	for p: Dictionary in list:
		if g._lab_temp(p["name"]) or String(p["name"]) == "id":
			continue
		if find != "":
			if not world.found(String(p["desc"]) + " " + String(p["name"]) + " " + String(p["group"]), find):
				continue
		elif group != "" and p["group"] != group:
			continue
		if (group == "" or find != "") and p["group"] != grp:
			grp = p["group"]
			box.add_child(_label(grp, 17))
		box.add_child(_prop_row(path, p))
		n += 1
		if n >= 90:
			break
	for b: Control in last:
		box.move_child(b, -1)
	if n == 0:
		box.add_child(_note("Ничего не нашлось"))

func _prop_row(path: String, p: Dictionary) -> Control:
	var nm: String = p["name"]
	var vb := VBoxContainer.new()
	vb.set_meta("field", path + "|" + String(p["name"]))
	vb.add_theme_constant_override("separation", 0)
	var txt := String(p["desc"]) if String(p["desc"]) != "" else nm
	var d := _label(txt.left(1).to_upper() + txt.substr(1), 15)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.tooltip_text = nm
	d.mouse_filter = Control.MOUSE_FILTER_PASS
	vb.add_child(d)
	var h := HBoxContainer.new()
	vb.add_child(h)
	var back := _button("↺", Callable())
	back.tooltip_text = "Вернуть как в файле"
	var mark := func() -> void:
		var ch: bool = g._lab_is_changed(path, nm)
		back.disabled = not ch
		back.modulate.a = 1.0 if ch else 0.25
		d.modulate = Color(1.0, 0.85, 0.45) if ch else Color.WHITE
	var put := func(v: Variant) -> void:
		g._lab_put([[path, nm, v]])
		mark.call()
		_count()
		if path.begins_with(g.ENEMIES) and _en_reach != null:
			_en_reach.text = _reach_text()
	var v0: Variant = g._lab_res(path).get(nm)
	var w: Control = null
	match int(p["type"]):
		TYPE_BOOL:
			w = _check("включено", v0, put)
		TYPE_INT, TYPE_FLOAT:
			var hs: String = p["hint_string"]
			if int(p["hint"]) == PROPERTY_HINT_ENUM:
				var o := OptionButton.new()
				var i := 0
				for s in hs.split(","):
					var kv := s.split(":")
					i = int(kv[1]) if kv.size() > 1 else i
					o.add_item(kv[0], i)
					i += 1
				o.selected = o.get_item_index(int(v0))
				o.item_selected.connect(func(k: int) -> void: put.call(o.get_item_id(k)))
				w = o
			else:
				w = _slider(p, float(v0), put)
		TYPE_STRING:
			if int(p["hint"]) == PROPERTY_HINT_ENUM:
				var o := OptionButton.new()
				var opts := String(p["hint_string"]).split(",")
				for s in opts:
					o.add_item(WORDS.get(s, s) if path.begins_with(g.ENEMIES) else s)
				o.selected = opts.find(String(v0))
				o.item_selected.connect(func(k: int) -> void: put.call(opts[k]))
				w = o
			elif nm == "summon_id":
				var o := OptionButton.new()
				for id: String in Game.enemy_defs:
					o.add_item(Game.enemy_defs[id].title)
					o.set_item_metadata(o.item_count - 1, id)
					if id == String(v0):
						o.selected = o.item_count - 1
				o.item_selected.connect(func(k: int) -> void: put.call(o.get_item_metadata(k)))
				w = o
			else:
				var l := LineEdit.new()
				l.text = v0
				l.text_changed.connect(put)
				w = l
		TYPE_VECTOR2I:
			var ih := HBoxContainer.new()
			for ax in 2:
				ih.add_child(_spin(1, 12, 1, v0[ax], func(x: float) -> void:
					var cur: Vector2i = g._lab_res(path).get(nm)
					cur[ax] = int(x)
					put.call(cur)))
			w = ih
		TYPE_ARRAY:
			w = _ids_menu(nm, v0, put)
		TYPE_COLOR:
			var cb := ColorPickerButton.new()
			cb.color = v0
			cb.custom_minimum_size = Vector2(120, 28)
			cb.color_changed.connect(put)
			w = cb
		TYPE_VECTOR2, TYPE_VECTOR3:
			var vh := HBoxContainer.new()
			for ax in (2 if int(p["type"]) == TYPE_VECTOR2 else 3):
				vh.add_child(_spin(-360, 360, 0.01, v0[ax], func(x: float) -> void:
					var cur: Variant = g._lab_res(path).get(nm)
					cur[ax] = x
					put.call(cur)))
			w = vh
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if w is BaseButton:
		w.focus_mode = Control.FOCUS_NONE
	h.add_child(w)
	h.add_child(back)
	back.pressed.connect(func() -> void:
		g._lab_put([[path, nm, g.lab_file[path][nm]]])
		var fresh := _prop_row(path, p)
		vb.add_sibling(fresh)
		vb.queue_free()
		_count())
	mark.call()
	return vb

# список id галочками: пещеры врага, любимые угощения
func _ids_menu(nm: String, v0: Array, put: Callable) -> Control:
	var all := {}
	if nm == "appears_in":
		for id: String in Game.biomes:
			all[id] = String(Game.biomes[id].get("name", id))
	else:
		for md: Resource in g._materials().values():
			all[String(md.get("id"))] = String(md.get("title"))
	var now: Array[String] = []
	now.assign(v0)
	var b := MenuButton.new()
	b.flat = false
	b.clip_text = true
	var say := func() -> void:
		b.text = ", ".join(now.map(func(id: String) -> String: return all.get(id, id))) if not now.is_empty() else "никакие"
	var m := b.get_popup()
	m.hide_on_checkable_item_selection = false
	for id: String in all:
		m.add_check_item(all[id])
		m.set_item_checked(m.item_count - 1, now.has(id))
	m.index_pressed.connect(func(i: int) -> void:
		var id: String = all.keys()[i]
		var next: Array[String] = now.duplicate()
		if next.has(id):
			next.erase(id)
		else:
			next.append(id)
		now = next
		m.set_item_checked(i, next.has(id))
		put.call(next)
		say.call())
	say.call()
	return b

func _slider(p: Dictionary, v: float, put: Callable) -> Control:
	var isint := int(p["type"]) == TYPE_INT
	var lo := 0.0
	var hi := maxf(1.0, ceilf(absf(v) * 3.0))
	var st := 1.0 if isint else 0.01
	var hs := String(p["hint_string"]).split(",")
	if int(p["hint"]) == PROPERTY_HINT_RANGE and hs.size() >= 2:
		lo = float(hs[0])
		hi = float(hs[1])
		if hs.size() > 2 and hs[2].is_valid_float():
			st = float(hs[2])
	elif v < 0.0:
		lo = -hi
	elif not isint and hi <= 1.0 and absf(v) < 0.05 and v != 0.0:
		st = 0.0001
		hi = absf(v) * 5.0
	var h := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = st
	s.allow_greater = true
	s.allow_lesser = true
	s.value = v
	s.focus_mode = Control.FOCUS_NONE
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.scrollable = false   # колесо листает список, а не крутит ползунок
	h.add_child(s)
	var b := SpinBox.new()
	b.min_value = lo
	b.max_value = hi
	b.step = st
	b.allow_greater = true
	b.allow_lesser = true
	b.value = v
	b.custom_minimum_size.x = 96
	h.add_child(b)
	# ползунок и число ходят вместе; значение отдаём один раз
	s.value_changed.connect(func(x: float) -> void:
		b.set_value_no_signal(x)
		put.call(int(x) if isint else x))
	b.value_changed.connect(func(x: float) -> void:
		s.set_value_no_signal(x)
		put.call(int(x) if isint else x))
	return h

# ───── полоски вкладок ─────

# вкладки в несколько строк. press(название) — нажали, hot(название) — внутри есть несохранённая правка: вкладка желтеет
func _strip(names: Array, press: Callable, hot := Callable()) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 4)
	f.add_theme_constant_override("v_separation", 4)
	for n: String in names:
		var b := _button(n, func() -> void: press.call(n))
		b.toggle_mode = true
		for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color(1, 1, 1, {"normal": 0.08, "hover": 0.18}.get(st, 0.34))
			box.set_corner_radius_all(7)
			box.content_margin_left = 9
			box.content_margin_right = 9
			box.content_margin_top = 2
			box.content_margin_bottom = 2
			b.add_theme_stylebox_override(st, box)
		f.add_child(b)
	f.set_meta("hot", hot)
	return f

# отметить открытую вкладку (без cur — оставить как есть) и вкладки с несохранённым
func _strip_mark(f: HFlowContainer, cur: Variant = null) -> void:
	if cur != null:
		f.set_meta("cur", cur)
	var hot: Callable = f.get_meta("hot")
	for b: Button in f.get_children():
		b.set_pressed_no_signal(b.text == f.get_meta("cur", ""))
		b.modulate = Color(1.0, 0.85, 0.45) if hot.is_valid() and hot.call(b.text) else Color.WHITE

# то же одной строкой: выпадающий список разделов. Много вкладок в несколько строк съедали место у самих настроек
func _pick_tabs(names: Array, press: Callable, hot := Callable()) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.allow_reselect = true      # из поиска возвращаются тем же разделом
	o.tooltip_text = "Раздел. Жёлтая точка — внутри есть несохранённая правка"
	for n: String in names:
		o.add_item(n)
	o.set_meta("names", names)
	o.set_meta("hot", hot)
	o.item_selected.connect(func(i: int) -> void: press.call(names[i]))
	return o

func _pick_mark(o: OptionButton, cur: Variant = null) -> void:
	var names: Array = o.get_meta("names")
	var hot: Callable = o.get_meta("hot")
	if cur != null:
		o.selected = names.find(cur)
	for i in names.size():
		o.set_item_icon(i, _dot() if hot.is_valid() and hot.call(names[i]) else null)

static var _dot_img: Texture2D
static func _dot() -> Texture2D:
	if _dot_img == null:
		var im := Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
		for y in 12:
			for x in 12:
				im.set_pixel(x, y, Color(1.0, 0.8, 0.35, clampf(5.0 - Vector2(x - 5.5, y - 5.5).length(), 0.0, 1.0)))
		_dot_img = ImageTexture.create_from_image(im)
	return _dot_img

# делит поля длинной страницы на вкладки по группам. Пусто — страница короткая, делить незачем.
# first — пара главных галочек, видны на любой вкладке; list — поля открытой вкладки
func _sub_tabs(key: String, list: Array, extra: Array = []) -> Dictionary:
	if list.size() <= LONG_PAGE:
		return {}
	var tabs := {}
	var top := String(list[0]["group"]).get_slice(" → ", 0)
	var one := list.all(func(p: Dictionary) -> bool: return String(p["group"]).get_slice(" → ", 0) == top)
	for p: Dictionary in list:
		var parts := String(p["group"]).split(" → ")
		var n := parts[0]
		if one:   # вся страница — одна группа: делим по подгруппам
			n = parts[1] if parts.size() > 1 else "Основное"
		if not tabs.has(n):
			tabs[n] = []
		tabs[n].append(p)
	var first: Array = []
	if key.begins_with("res://config/enemies"):   # самое искомое — первым, имя и галочка — своей вкладкой
		var ord := {}
		for t: String in ["Удар", "Сила", "Основное"] + tabs.keys():
			if tabs.has(t):
				ord["Имя и повадки" if t == "Основное" else t] = tabs[t]
		ord.erase("Основное")
		tabs = ord
	if tabs.has("Основное") and (tabs["Основное"] as Array).size() <= 3:
		first = tabs["Основное"]
		tabs.erase("Основное")
	if tabs.size() + extra.size() < 2:
		return {}
	var names: Array = extra + tabs.keys() + [ALL]
	var cur: String = sub_open.get(key, names[0])
	if not names.has(cur):
		cur = names[0]
	var all: Array = []
	for n: String in tabs:
		all.append_array(tabs[n])
	return {"key": key, "names": names, "tabs": tabs, "cur": cur, "first": first, "list": all if cur == ALL else tabs.get(cur, [])}

func _to_top(box: Control) -> void:
	(box.get_parent() as ScrollContainer).scroll_vertical = 0

# ───── мелочи ─────

func _page(title: String) -> VBoxContainer:
	return _scroll(_plain_page(title))

func _plain_page(title: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = title
	v.add_theme_constant_override("separation", 6)
	_tabs.add_child(v)
	return v

func _scroll(page: Control) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(s)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	s.add_child(v)
	return v

func _wipe(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func _label(t: String, px: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", Game.ui_px(px))
	return l

func _note(t: String) -> Label:
	var l := _label(t, 14)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate.a = 0.7
	return l

func _button(t: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", Game.ui_px(15))
	if f.is_valid():
		b.pressed.connect(f)
	return b

func _check(t: String, on: bool, f: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = t
	c.button_pressed = on
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(f)
	return c

func _spin(lo: float, hi: float, st: float, v: float, f: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = st
	s.value = v
	s.value_changed.connect(f)
	return s

func _line(t: String, w: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := _label(t, 15)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	h.add_child(w)
	return h
