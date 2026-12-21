extends Control
## HUD ПОДЗЕМЕЛЬЯ (scenes/ui/hud.tscn): полоски, надписи, прицел.
## Подземелье каждый кадр вызывает update_*; внешний вид полосок — в теме или прямо у узлов
## (ProgressBar → Theme Overrides → Styles: fill/background; можно поставить StyleBoxTexture со своей картинкой).

## Деления на полоске опыта (%Xp), как в WoW: xp_ticks — включить, xp_segments — на сколько частей.
## Полоску можно перетащить в hud.tscn куда угодно (например вниз на всю ширину) — деления подстроятся.
@export var xp_ticks := false
@export_range(2, 40, 1) var xp_segments := 20

func _ready() -> void:
	if not xp_ticks:
		return
	var ticks := Control.new()
	ticks.name = "XpTicks"
	ticks.set_anchors_preset(Control.PRESET_FULL_RECT)
	ticks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ticks.draw.connect(func() -> void:
		if xp_segments < 2:
			return
		var w := ticks.size.x
		for i in range(1, xp_segments):
			var x := roundf(w * float(i) / float(xp_segments))
			ticks.draw_line(Vector2(x, 1), Vector2(x, ticks.size.y - 1), Color(0, 0, 0, 0.55), 1.0))
	ticks.resized.connect(ticks.queue_redraw)
	%Xp.add_child(ticks)

func set_bars(hp: float, max_hp: float, stamina: float, max_stamina: float, mana: float, max_mana: float, xp_ratio: float, tired: bool) -> void:
	%Health.max_value = max_hp
	%Health.value = hp
	%HealthText.text = "Здоровье %d / %d" % [int(ceil(hp)), int(max_hp)]
	%Stamina.max_value = max_stamina
	%Stamina.value = stamina
	%Stamina.modulate = Color(0.6, 0.55, 0.5) if tired else Color.WHITE
	%Mana.max_value = max_mana
	%Mana.value = mana
	%Xp.value = xp_ratio * 100.0

func set_info(text: String) -> void:
	%Info.text = text

func set_weapon(text: String, col: Color, blocking: bool) -> void:
	%Weapon.text = text
	%Weapon.add_theme_color_override("font_color", col)
	%Block.visible = blocking

func set_interact(text: String) -> void:
	%Interact.text = text
	%Interact.visible = text != ""

## ЛОГ слева внизу (узел %Log, VBoxContainer): видно log_lines строк, новая — снизу.
## Чем выше строка, тем прозрачнее; самая верхняя исчезает, когда приходит новая.
## Строка ещё и гаснет сама через log_time секунд (0 — не гаснет). Шрифт/цвет — тема, вариант SmallLabel.
var log_lines := 5
var log_time := 8.0
## подложка строки лога (альфа 0 — без подложки)
var log_bg := Color(0, 0, 0, 0)
var _log_age: Array[float] = []

func add_log(text: String, col := Color.WHITE, merge_key := "") -> void:
	var box := get_node_or_null("%Log") as VBoxContainer
	if box == null:
		return
	# merge_key: строка с тем же ключом, если она последняя, заменяется (золото не спамит лог)
	if merge_key != "" and box.get_child_count() > 0:
		var last := box.get_child(box.get_child_count() - 1) as Label
		if last != null and String(last.get_meta("mk", "")) == merge_key:
			last.text = text
			last.add_theme_color_override("font_color", col)
			_log_age[_log_age.size() - 1] = 0.0
			_log_fade()
			return
	for line in text.split("\n", false):
		var l := Label.new()
		l.theme_type_variation = &"SmallLabel"
		l.text = line
		l.set_meta("mk", merge_key)
		l.add_theme_color_override("font_color", col)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 1)
		# тёмная подложка под строкой, чтобы текст читался поверх рук и светлого пола
		if log_bg.a > 0.0:
			var bg := StyleBoxFlat.new()
			bg.bg_color = log_bg
			bg.content_margin_left = 6
			bg.content_margin_right = 6
			bg.content_margin_top = 1
			bg.content_margin_bottom = 1
			l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			l.add_theme_stylebox_override("normal", bg)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
		_log_age.append(0.0)
	while box.get_child_count() > log_lines:
		var old := box.get_child(0)
		box.remove_child(old)
		old.queue_free()
		_log_age.pop_front()
	_log_fade()

func clear_log() -> void:
	var box := get_node_or_null("%Log") as VBoxContainer
	if box == null:
		return
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()
	_log_age.clear()

func _log_fade() -> void:
	var box := get_node_or_null("%Log") as VBoxContainer
	if box == null:
		return
	var n := box.get_child_count()
	for i in n:
		var from_bottom := n - 1 - i
		var a := 1.0 - float(from_bottom) / float(maxi(1, log_lines)) * 0.85   # снизу 1.0, сверху ~0.3
		if log_time > 0.0 and i < _log_age.size():
			a *= clampf((log_time - _log_age[i]) / 1.0, 0.0, 1.0)            # последняя секунда — гаснет
		(box.get_child(i) as CanvasItem).modulate.a = a

func _process(delta: float) -> void:
	if _log_age.is_empty():
		return
	for i in _log_age.size():
		_log_age[i] += delta
	_log_fade()

## задания надмира справа вверху, под картой (узел %Quests в hud.tscn; если его нет — создаётся)
func set_quests(text: String) -> void:
	var l := get_node_or_null("%Quests") as Label
	if l == null:
		l = Label.new()
		l.name = "Quests"
		l.theme_type_variation = &"SmallLabel"
		l.anchor_left = 1.0
		l.anchor_right = 1.0
		l.offset_left = -430.0
		l.offset_right = -16.0
		l.offset_top = 196.0
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		l.unique_name_in_owner = true
		l.owner = self
	l.text = text
	l.visible = text != ""

func set_banner(text: String, alpha: float) -> void:
	%Banner.text = text
	%Banner.modulate.a = clampf(alpha, 0.0, 1.0)
	%Banner.visible = alpha > 0.0 and text != ""

func set_boss(name_: String, ratio: float, col: Color, show_: bool) -> void:
	%Boss.visible = show_
	if show_:
		%BossName.text = name_
		%BossBar.value = ratio * 100.0
		%BossBar.self_modulate = col

func set_effects(lines: Array) -> void:
	var t := ""
	for l in lines:
		t += String(l) + "\n"
	%Effects.text = t

func set_play_visible(on: bool) -> void:
	%Bars.visible = on
	%Crosshair.visible = on
	%Bottom.visible = on
	var lg := get_node_or_null("%Log")
	if lg != null:
		lg.visible = on
	if not on:
		%Interact.visible = false
		%Boss.visible = false

## портрет героя в рамке слева вверху (как в старых данжн-кроулерах); узел %Portrait в hud.tscn
func set_portrait(tex: Texture2D) -> void:
	var pr := get_node_or_null("%Portrait") as TextureRect
	if pr != null:
		pr.texture = tex
