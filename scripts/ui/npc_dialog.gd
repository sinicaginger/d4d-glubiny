extends Control
## РАЗГОВОР С ЖИТЕЛЕМ (scenes/ui/npc_dialog.tscn), как в JRPG: внизу стеклянная плашка — имя и печатающийся текст,
## потом варианты ответа; выбрала задание — карточка по центру (название, просьба, что сделать, принести, награда).
## Плашка растёт вверх под длинный текст, её обычная высота — в сцене.
## Вид, размеры и места — в сцене; узлы ищутся по %Имени. Скорость печати — world.tres «Жители деревни» npc_type_speed.

signal next                ## текст дочитан, вариантов нет — дальше (клик, E, пробел)
signal choice(i: int)      ## выбран вариант ответа (номер в списке)
signal accept              ## «Взять задание» на карточке
signal back                ## «Назад» на карточке

var speed := 45.0          ## букв в секунду
## варианты и кнопки карточки появляются без выбранной кнопки: пробел/Enter, нажатые «чтобы листать дальше»,
## не берут задание случайно. Выбрать — мышью или стрелками (первая стрелка выделяет первую кнопку).
@export var auto_focus := false
@export var choices_wait := true    ## варианты ответа появляются не сразу после текста, а по ещё одному нажатию (успеть прочитать)
@export_range(0.0, 1.5, 0.05) var click_lock := 0.35   ## столько секунд после появления вариантов/карточки клики и клавиши по ним не считаются
var _shown := 0.0
var _total := 0
var _choices: Array = []
var _lock_t := 0.0
var _wait_choices := false

func _ready() -> void:
	%Accept.pressed.connect(func() -> void:
		if _lock_t <= 0.0:
			accept.emit())
	%Back.pressed.connect(func() -> void:
		if _lock_t <= 0.0:
			back.emit())
	if get_node_or_null("%MapBtn") != null:   # карта рядом с карточкой: кнопка её прячет и показывает
		%MapBtn.toggled.connect(func(on: bool) -> void: %MapCard.visible = on)
	(%Box as Control).item_rect_changed.connect(_portrait_sit)
	%Box.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			advance())

## имя, текст (можно [b]bbcode[/b]) и варианты ответа (пусто — «дальше» по клику)
func say(who: String, text: String, choices: Array = []) -> void:
	show()
	%CardCenter.hide()
	%Box.show()
	if get_node_or_null("%Portrait") != null:
		%Portrait.visible = %Portrait.texture != null
	%Name.text = who
	%Text.text = text
	_total = %Text.get_total_character_count()
	_shown = 0.0
	%Text.visible_characters = 0
	_choices = choices
	_wait_choices = false
	for c in %Choices.get_children():
		%Choices.remove_child(c)
		c.queue_free()
	%Choices.hide()
	%Hint.visible = false

func typing() -> bool:
	return %Box.visible and _shown < float(_total)

## клик / E / пробел: допечатать сразу, а если всё видно и вариантов нет — дальше
func advance() -> void:
	if not visible or %CardCenter.visible:
		return
	if typing():
		_shown = float(_total)
		_reveal()
		return
	if _wait_choices:
		if _lock_t > 0.0:
			return
		_wait_choices = false
		_show_choices()
		return
	if _choices.is_empty():
		next.emit()

func _drop_focus() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and is_ancestor_of(f):
		f.release_focus()

## стрелки: если ничего не выделено — выделить первую кнопку (дальше фокус ходит сам)
func _unhandled_key_input(ev: InputEvent) -> void:
	if not visible or not (ev.is_action_pressed("ui_down") or ev.is_action_pressed("ui_up")):
		return
	var f := get_viewport().gui_get_focus_owner()
	if f != null and is_ancestor_of(f):
		return
	if %CardCenter.visible:
		(%Accept if not %Accept.disabled else %Back).grab_focus()
	elif %Choices.visible and %Choices.get_child_count() > 0:
		(%Choices.get_child(0) as Control).grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _lock_t > 0.0:
		_lock_t -= delta
	if not visible or not %Box.visible or _shown >= float(_total):
		return
	_shown = minf(float(_total), _shown + delta * speed)
	%Text.visible_characters = int(_shown)
	if _shown >= float(_total):
		_reveal()

func _reveal() -> void:
	%Text.visible_characters = -1
	%Hint.visible = _choices.is_empty() or choices_wait
	if _choices.is_empty():
		return
	if choices_wait:
		_wait_choices = true
		_lock_t = click_lock
		return
	_show_choices()

func _show_choices() -> void:
	%Hint.visible = false
	%Choices.show()
	for i in _choices.size():
		var b := Button.new()
		b.text = String(_choices[i])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var n := i
		b.pressed.connect(func() -> void:
			if _lock_t <= 0.0:
				choice.emit(n))
		%Choices.add_child(b)
	_lock_t = click_lock
	_drop_focus()
	if auto_focus:
		(%Choices.get_child(0) as Control).grab_focus.call_deferred()

## карточка задания: d — {title, giver, ask, task, bring, reward, map, map_open}; map — что показать на карте рядом (12g _card_map), пусто — без неё; can — можно ли взять; note — почему нельзя
func card(d: Dictionary, can: bool, note := "") -> void:
	show()
	%Box.hide()
	if get_node_or_null("%Portrait") != null:
		%Portrait.hide()
	%CardCenter.show()
	%Title.text = String(d.get("title", ""))
	%Giver.text = String(d.get("giver", ""))
	%Giver.visible = %Giver.text != ""
	%Ask.text = String(d.get("ask", ""))
	%Task.text = String(d.get("task", ""))
	%Bring.text = String(d.get("bring", ""))
	%Bring.visible = %Bring.text != ""
	%BringHead.visible = %Bring.visible
	%Reward.text = String(d.get("reward", ""))
	%Note.text = note
	%Note.visible = note != ""
	%Accept.disabled = not can
	if get_node_or_null("%MapBtn") != null:
		var m: Dictionary = d.get("map", {})
		%MapBtn.visible = not m.is_empty()
		%MapBtn.set_pressed_no_signal(not m.is_empty() and bool(d.get("map_open", true)))
		%MapCard.visible = %MapBtn.button_pressed
		if not m.is_empty():
			%WayMap.put(m)
	_lock_t = click_lock
	_drop_focus()
	if auto_focus:
		(%Accept if can else %Back).grab_focus.call_deferred()

## портрет над плашкой: низ картинки (грудь) стоит на верхнем краю плашки; tex = null — без портрета
func portrait(tex: Texture2D, px := 300.0, pixel := false) -> void:
	var pr := get_node_or_null("%Portrait") as TextureRect
	if pr == null:
		return
	pr.texture = tex
	pr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pixel else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	pr.visible = tex != null
	if tex == null:
		return
	# картинка любой формы: высота = px, ширина по её пропорциям (низ всегда на плашке)
	var ts := tex.get_size()
	pr.offset_right = pr.offset_left + (px * ts.x / ts.y if ts.y > 0.0 else px)
	_portrait_px = px
	_portrait_sit()

# длинный текст растит плашку вверх — портрет поднимается вместе с ней
var _portrait_px := 300.0
func _portrait_sit() -> void:
	var pr := get_node_or_null("%Portrait") as TextureRect
	if pr == null:
		return
	pr.offset_bottom = (%Box as Control).position.y - size.y * pr.anchor_bottom + 1.0
	pr.offset_top = pr.offset_bottom - _portrait_px
