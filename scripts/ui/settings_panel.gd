extends Control
## Окно «Настройки» (scenes/ui/settings_panel.tscn): в главном меню и на паузе. Мышь, экран и графика; меняется сразу, на ходу.
## Внешний вид меняй в сцене; узлы ищутся по уникальным именам (%Имя), их можно двигать как угодно.
## Графика: значения и применение — autoload Gfx, готовые наборы и ступени — config/graphics.tres.

signal closed

const AirWindow := preload("res://scripts/ui/air_window.gd")

@export var allow_reset := true   ## показывать кнопку «Сбросить прогресс»

# списки: ключ Gfx → [узел, [[надпись, значение], …]]
const LISTS := {
	"fps": ["Fps", [["Без лимита", 0], ["60", 60], ["40", 40], ["30", 30]]],
	"shadows": ["Shadows", [["Полные", 2], ["Лёгкие", 1], ["Выкл", 0]]],
	"msaa": ["Msaa", [["Выкл", 0], ["2×", 1], ["4×", 2]]],
	"detail": ["Detail", [["Полная", 2], ["Средняя", 1], ["Низкая", 0]]],
	"clouds": ["Clouds", [["Все", 2], ["Меньше", 1], ["Выкл", 0]]],
}
# разделы, как обычно в играх: [название, строки списка]
const TABS := [
	["Игра", ["LangRow", "SensRow", "Hints", "Credits", "Reset"]],
	["Видео", ["Fullscreen", "PresetRow", "SharpnessRow", "FpsRow", "Steady"]],
	["Графика", ["ShadowsRow", "MsaaRow", "DetailRow", "GrassRow", "CloudsRow", "Ground", "Real", "Glow", "Rays", "Blur"]],
	["Звук", ["MasterRow", "MusicRow", "SfxRow", "AmbientRow"]],
	["Запись", ["RecRow", "Videos"]],
]
# громкость: [имя узла и ключ в сохранении, надпись]. Это доля от громкости из config/audio.tres
const VOLUMES := [["Master", "Общая громкость"], ["Music", "Музыка"], ["Sfx", "Звуки"], ["Ambient", "Природа"]]
const HINTS := {
	"Sens": "Как быстро поворачивается камера от движения мыши.",
	"Lang": "Язык всех надписей и разговоров. Меняется сразу. / Language of all texts, changes at once.",
	"Fullscreen": "Игра на весь экран или в окне.",
	"Hints": "Справа под картой видно, что делать дальше, а над нужным стоит значок.",
	"RecMode": "«Рилс» — вертикальное видео, герой в середине, края кадра видны линиями. «Рилс, чётче» — на время записи экран сужается до кадра, зато картинка в видео резче.",
	"Videos": "Здесь лежат записи экрана. Начать и остановить запись — F2 (клавиша key_rec в game_config).",
	"Preset": "«Как задумано» — полная картинка. Остальные легче для компьютера.",
	"Sharpness": "Разрешение 3D. Ниже — мягче картинка и заметно меньше работы видеокарте. Интерфейс остаётся чётким.",
	"Fps": "Меньше кадров — меньше греется. 30 кадров — примерно вдвое меньше работы, чем 60.",
	"Steady": "Когда видеокарта не успевает: сначала реже трава вдали, потом чуть мягче картинка, потом ближе тени. Станет легче — всё вернётся.",
	"Shadows": "Для теней вся сцена рисуется ещё раз. «Лёгкие» — короче и мягче.",
	"Msaa": "Убирает лесенки на краях кубиков.",
	"Detail": "Как близко земля и деревья становятся из крупных кубиков.",
	"Grass": "Пучки травы и цветы рядом с героем.",
	"Clouds": "«Выкл» убирает и объёмные облака, и слой облаков на небе.",
	"Ground": "Вместо кубиков — ровная земля с текстурами и травинками. То же, что smooth в config/ground.tres.",
	"Real": "Деревья с корой и листвой вместо кубиков. То же, что real в config/real_look.tres.",
	"Glow": "Свечение ярких мест (сейчас оно в пещерах) и размытие дали, если оно включено в сцене вида.",
	"Rays": "Свет солнца и луны пробивается между деревьями, скалами и облаками. Считается, только когда солнце в кадре или у его края.",
	"Blur": "Без него окна темнее и плотнее, а ячейки внизу просто полупрозрачные.",
}

static var _tab := 0   # раздел помнится, пока игра запущена
var _tabs: Array[Button] = []
var _t := 0   # когда обновили строку замера, мс

func _ready() -> void:
	%Sens.value_changed.connect(func(v: float) -> void:
		Game.sv["sens"] = v
		_sync())
	%Fullscreen.toggled.connect(func(on: bool) -> void:
		Game.sv["full"] = on
		Game.apply_settings())
	%Lang.item_selected.connect(func(i: int) -> void:
		Game.sv["lang"] = "en" if i == 1 else "ru"
		Game.apply_settings()
		Game.save_game()
		_sync())
	%Hints.toggled.connect(func(on: bool) -> void: Game.sv["hints"] = on)
	for t: String in ["Рилс 9:16", "Рилс 9:16, чётче", "Весь экран"]:   # порядок — как Rec.MODES
		%RecMode.add_item(t)
	%RecMode.item_selected.connect(func(i: int) -> void: Game.sv["rec_mode"] = Rec.MODES[i])
	%Videos.pressed.connect(Rec.open_folder)
	%Credits.visible = Game.cfg.menu_credits
	%Credits.text = %CreditsPanel.button_text()
	%Credits.pressed.connect(func() -> void:
		%Margin.hide()
		%CreditsPanel.show())
	%CreditsPanel.closed.connect(func() -> void:
		%Margin.show()
		_focus.call_deferred(%Credits))
	%Reset.visible = allow_reset
	%Line2.visible = allow_reset
	%Reset.pressed.connect(func() -> void: %ResetConfirm.popup_centered())
	%ResetConfirm.confirmed.connect(func() -> void:
		Game.reset_progress()
		_sync())
	%Preset.add_item("Как задумано", 0)
	for i in Gfx.def.presets.size():
		%Preset.add_item(Gfx.def.presets[i].title if Gfx.def.presets[i] != null else "—", i + 1)
	%Preset.add_item("Свой", 100)
	%Preset.set_item_disabled(%Preset.item_count - 1, true)   # включается сам, когда меняешь что-то ниже
	%Preset.item_selected.connect(func(i: int) -> void:
		Gfx.use_preset(i)
		_sync())
	for key: String in LISTS:
		var ob := _node(LISTS[key][0]) as OptionButton
		for it: Array in LISTS[key][1]:
			ob.add_item(it[0], it[1])
		ob.item_selected.connect(func(i: int) -> void: _put(key, ob.get_item_id(i)))
	%Sharpness.value_changed.connect(func(v: float) -> void: _put("sharpness", snappedf(v, 0.05)))
	%Grass.value_changed.connect(func(v: float) -> void: _put("grass", snappedf(v, 0.1)))
	%Steady.toggled.connect(func(on: bool) -> void: _put("steady", on))
	%Ground.toggled.connect(func(on: bool) -> void: _put("ground", on))
	%Real.toggled.connect(func(on: bool) -> void: _put("real", on))
	%Glow.toggled.connect(func(on: bool) -> void: _put("glow", on))
	%Rays.toggled.connect(func(on: bool) -> void: _put("rays", on))
	%Blur.toggled.connect(func(on: bool) -> void: _put("blur", on))
	%Back.pressed.connect(func() -> void:
		hide()
		closed.emit())
	_volumes()
	_sections()
	for n: String in HINTS:
		var c := _node(n)
		c.mouse_entered.connect(_hint.bind(n))
		c.focus_entered.connect(_hint.bind(n))
	AirWindow.make($Margin/Panel, "right")
	AirWindow.make(%CreditsPanel.get_node("Center/Panel"), "both")
	$Margin/Panel/VBox.resized.connect(_hint_room)
	UiLook.me.changed.connect(_space)
	_space()
	visibility_changed.connect(_shown)
	_shown()

## Esc: из «Создателей» — назад в настройки. false — закрывать нечего
func back() -> bool:
	if not %CreditsPanel.visible:
		return false
	%CreditsPanel.back()
	return true

func _node(n: String) -> Control:
	return get_node("%" + n) as Control

# ───── РАЗДЕЛЫ ─────

func _list() -> VBoxContainer:
	return $Margin/Panel/VBox/Scroll/Pad/List

# расстояния — config/ui_look.tres
func _space() -> void:
	var d := UiLook.def()
	%Margin.add_theme_constant_override("margin_right", d.set_side)
	%Margin.offset_top = d.set_down
	%Margin.offset_bottom = d.set_down
	($Margin/Panel as Control).custom_minimum_size.x = d.set_wide
	_list().add_theme_constant_override("separation", d.set_rows)
	$Margin/Panel/VBox/Tabs.add_theme_constant_override("separation", d.set_tabs)

func _sections() -> void:
	var row := HBoxContainer.new()
	row.name = "Tabs"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 0)
	var box := $Margin/Panel/VBox
	box.add_child(row)
	box.move_child(row, 1)
	var group := ButtonGroup.new()
	for i in TABS.size():
		var b := Button.new()
		b.text = TABS[i][0]
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size.y = 42
		b.pressed.connect(_open_tab.bind(i))
		row.add_child(b)
		_tabs.append(b)
	for n: String in ["Line1", "GraphicsTitle", "Line2"]:
		(_list().get_node(n) as Control).hide()

func _open_tab(i: int) -> void:
	_tab = i
	for k in TABS.size():
		for n: String in TABS[k][1]:
			(_list().get_node(n) as Control).visible = k == i and (n != "Reset" or allow_reset) and (n != "Credits" or Game.cfg.menu_credits)
	%Load.modulate.a = 1.0 if TABS[i][0] in ["Видео", "Графика"] else 0.0   # скорость нужна там, где её меняют; место под строку остаётся
	%Hint.text = ""
	($Margin/Panel/VBox/Scroll as ScrollContainer).scroll_vertical = 0
	for k in _tabs.size():
		_tabs[k].set_pressed_no_signal(k == i)
		_tabs[k].queue_redraw()

# строки громкости — такие же, как «Чувствительность мыши»
func _volumes() -> void:
	for v: Array in VOLUMES:
		var row := _list().get_node("SensRow").duplicate(0) as Control
		row.name = v[0] + "Row"
		(row.get_node("Label") as Label).text = v[1]
		var sl := row.get_node("Sens") as HSlider
		sl.name = "Vol"
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		(row.get_node("SensValue") as Label).name = "Value"
		_list().add_child(row)
		sl.value_changed.connect(func(x: float) -> void:
			Game.sv["vol_" + String(v[0]).to_lower()] = x
			Audio.apply_volumes()
			_sync())

# под описание всегда занято место самого длинного: окно не прыгает, на что ни наведи. Список на столько же ниже
func _hint_room() -> void:
	var l := %Hint as Label
	var f := l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	var w := ($Margin/Panel/VBox as Control).size.x
	if w < 50.0:
		return
	var h := 52.0
	for n: String in HINTS:
		var lines := ceilf(f.get_multiline_string_size(tr(HINTS[n]), HORIZONTAL_ALIGNMENT_LEFT, w, px).y / f.get_height(px) - 0.01)
		h = maxf(h, lines * l.get_line_height() + (lines - 1.0) * l.get_theme_constant("line_spacing"))
	l.custom_minimum_size.y = ceilf(h)
	($Margin/Panel/VBox/Scroll as Control).custom_minimum_size.y = 532.0 - ceilf(h)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_hint_room.call_deferred()

func _hint(n: String) -> void:
	%Hint.text = HINTS[n]

func _put(key: String, v: Variant) -> void:
	Gfx.put(key, v)
	_sync()

var _open := false
func _shown() -> void:
	var on := is_visible_in_tree()
	if on == _open:
		return
	_open = on
	%CreditsPanel.hide()
	%Margin.show()
	Gfx.measure(on)
	if not on:
		Game.save_game()   # закрыли как угодно (кнопка, Esc) — выбор сохранён
		return
	_t = 0
	%Load.text = "Замер…"
	Gfx.look()
	_sync()
	_open_tab(_tab)
	_focus.call_deferred(%Back)

func _sync() -> void:
	%Lang.select(1 if String(Game.sv.get("lang", "ru")) == "en" else 0)
	%Sens.set_value_no_signal(float(Game.sv.get("sens", 1.0)))
	%SensValue.text = "%.2f" % float(Game.sv.get("sens", 1.0))
	for v: Array in VOLUMES:
		var row := _list().get_node(v[0] + "Row")
		var x := float(Game.sv.get("vol_" + String(v[0]).to_lower(), 1.0))
		(row.get_node("Vol") as HSlider).set_value_no_signal(x)
		(row.get_node("Value") as Label).text = "%d%%" % roundi(x * 100.0)
	%Fullscreen.set_pressed_no_signal(bool(Game.sv.get("full", false)))
	%Hints.set_pressed_no_signal(bool(Game.sv.get("hints", true)))
	%RecMode.select(Rec.MODES.find(Rec.mode()))
	%RecMode.disabled = Rec.recording()
	var p := Gfx.current_preset()
	%Preset.select(p if p >= 0 else %Preset.item_count - 1)
	for key: String in LISTS:
		var ob := _node(LISTS[key][0]) as OptionButton
		var v := int(Gfx.value(key))
		var i := ob.get_item_index(v)
		if i < 0:   # в game_config стоит число не из списка (например, fps_limit 75)
			ob.add_item(str(v), v)
			i = ob.item_count - 1
		ob.select(i)
	# на Retina 100% — это половина экрана (game_config render_scale_3d): можно и чётче
	%Sharpness.max_value = snappedf(1.0 / Gfx.base_scale(), 0.05)
	%Sharpness.set_value_no_signal(float(Gfx.value("sharpness")))
	var px := Vector2(get_tree().root.size) * clampf(Gfx.base_scale() * float(Gfx.value("sharpness")), 0.25, 1.0)
	%SharpnessValue.text = "%d%% · %d×%d" % [roundi(float(Gfx.value("sharpness")) * 100.0), roundi(px.x), roundi(px.y)]
	%Grass.set_value_no_signal(float(Gfx.value("grass")))
	%GrassValue.text = "%d%%" % roundi(float(Gfx.value("grass")) * 100.0)
	%Steady.set_pressed_no_signal(bool(Gfx.value("steady")))
	%Steady.text = "Держать плавность" + ("  ·  " + Gfx.steady_text() if Gfx.value("steady") else "")
	%Ground.set_pressed_no_signal(bool(Gfx.value("ground")))
	%Real.set_pressed_no_signal(bool(Gfx.value("real")))
	%Glow.set_pressed_no_signal(bool(Gfx.value("glow")))
	%Rays.set_pressed_no_signal(bool(Gfx.value("rays")))
	%Blur.set_pressed_no_signal(bool(Gfx.value("blur")))

func _process(_delta: float) -> void:
	if not _open:
		return
	var now := Time.get_ticks_msec()   # не delta: на паузе время игры стоит
	if _t == 0:
		_t = now
	if now - _t < 500:
		return
	_t = now
	# мир за окном стоит: показываем, с какой скоростью он рисовался, пока был живым, а не скорость самого меню
	var still := Gfx.holding()
	var ms := Gfx.live_ms if still else Gfx.gpu_ms()
	if not still:
		var n := Engine.get_frames_per_second()
		%Load.text = "Кадров в секунду сейчас: %d  ·  видеокарта %.1f мс на кадр" % [n, ms] if ms > 0.01 else "Кадров в секунду сейчас: %d" % n
	elif Gfx.live_fps > 0.0:
		var top := float(Gfx.value("fps"))
		var n := roundi(minf(Gfx.live_fps, top) if top > 0.0 else Gfx.live_fps)
		%Load.text = "В игре примерно %d кадров в секунду  ·  видеокарта %.1f мс на кадр" % [n, ms] if ms > 0.01 else "В игре примерно %d кадров в секунду" % n
	else:
		%Load.text = "Замер…"

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
