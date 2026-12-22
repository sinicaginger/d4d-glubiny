extends Control
## РАЗГОВОР С ЖИТЕЛЕМ (scenes/ui/npc_dialog.tscn), как в JRPG: внизу стеклянная плашка — имя и печатающийся текст,
## потом варианты ответа; выбрала задание — карточка по центру (название, просьба, что сделать, принести, награда).
## Вид, размеры и места — в сцене; узлы ищутся по %Имени. Скорость печати — world.tres «Жители деревни» npc_type_speed.

signal next                ## текст дочитан, вариантов нет — дальше (клик, E, пробел)
signal choice(i: int)      ## выбран вариант ответа (номер в списке)
signal accept              ## «Взять задание» на карточке
signal back                ## «Назад» на карточке

var speed := 45.0          ## букв в секунду
var _shown := 0.0
var _total := 0
var _choices: Array = []

func _ready() -> void:
	%Accept.pressed.connect(func() -> void: accept.emit())
	%Back.pressed.connect(func() -> void: back.emit())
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
	if _choices.is_empty():
		next.emit()

func _process(delta: float) -> void:
	if not visible or not %Box.visible or _shown >= float(_total):
		return
	_shown = minf(float(_total), _shown + delta * speed)
	%Text.visible_characters = int(_shown)
	if _shown >= float(_total):
		_reveal()

func _reveal() -> void:
	%Text.visible_characters = -1
	%Hint.visible = _choices.is_empty()
	if _choices.is_empty():
		return
	%Choices.show()
	for i in _choices.size():
		var b := Button.new()
		b.text = String(_choices[i])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var n := i
		b.pressed.connect(func() -> void: choice.emit(n))
		%Choices.add_child(b)
	(%Choices.get_child(0) as Control).grab_focus.call_deferred()

## карточка задания: d — {title, giver, ask, task, bring, reward}; can — можно ли взять; note — почему нельзя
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
	(%Accept if can else %Back).grab_focus.call_deferred()

## портрет над плашкой: низ картинки (грудь) стоит на верхнем краю плашки; tex = null — без портрета
func portrait(tex: Texture2D, px := 300.0) -> void:
	var pr := get_node_or_null("%Portrait") as TextureRect
	if pr == null:
		return
	pr.texture = tex
	pr.visible = tex != null
	if tex == null:
		return
	pr.offset_right = pr.offset_left + px
	pr.offset_bottom = (%Box as Control).offset_top + 1.0
	pr.offset_top = pr.offset_bottom - px
