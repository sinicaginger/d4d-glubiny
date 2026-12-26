class_name IntroScene
extends CanvasLayer
# СЦЕНА ПЕРЕД ИГРОЙ: общее у завода (prologue.gd) и сна с ангелом (angel_dream.gd). Идёт поверх игры в своём маленьком мире
# (SubViewport), начинается и кончается чёрным экраном, глушит музыку и звуки поля, не пускает клавиши в игру, пропускается.
# Кто и когда её показывает — scripts/dungeon/12p_prologue.gd.

signal ended        ## экран чёрный: пора продолжать под ним

const FONT := "res://scenes/ui/fonts/CormorantGaramond-BoldItalic.ttf"
const FADE := 0.5           # как быстро чернота потом тает, с
const SKIP := 0.3           # пропускают: за сколько темнеет, с

var _t := 0.0
var _over := false          # уже отдали управление, чернота тает
var _skip := -1.0           # пропускают: сколько до полной черноты, с
var _alpha := 1.0
var _box: SubViewportContainer
var _vp: SubViewport
var _black: ColorRect
var _hint: Label
var _mute := {}             # шина → была ли выключена

## один шаг сцены; возвращает, насколько темно (0..1). Кончилась — позвать _finish()
func _play(_delta: float) -> float:
	return 1.0

## нажали клавишу или кнопку мыши (не Esc). true — это «пропустить»
func _press(_ev: InputEvent) -> bool:
	return false

## вот-вот кончится: игру под чернотой пора рисовать
func almost() -> bool:
	return _over or _skip >= 0.0

func _open() -> void:
	layer = 100   # выше игры и её окон, ниже экрана загрузки (128)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box = SubViewportContainer.new()
	_box.stretch = true
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_fill(_box)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.audio_listener_enable_3d = false
	_box.add_child(_vp)

# чернота и подсказка в углу — поверх всего, что уже добавлено
func _cover(hint: String) -> void:
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(_black)
	_hint = _label(20, HORIZONTAL_ALIGNMENT_RIGHT)
	_hint.text = hint
	_hint.modulate = Color(1, 1, 1, 0)

func _fill(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)

func _label(px: int, side: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", load(FONT))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", Color(0.93, 0.93, 0.9))
	l.horizontal_alignment = side
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(l)
	l.offset_right = -40.0 if side == HORIZONTAL_ALIGNMENT_RIGHT else 0.0
	l.offset_bottom = -28.0 if side == HORIZONTAL_ALIGNMENT_RIGHT else -110.0
	return l

func _ready() -> void:
	for b: String in ["Music", "Ambient"]:   # птиц и ветра поля здесь не слышно
		var i := AudioServer.get_bus_index(b)
		if i >= 0:
			_mute[i] = AudioServer.is_bus_mute(i)
			AudioServer.set_bus_mute(i, true)

func _exit_tree() -> void:
	_sound_back()

func _sound_back() -> void:
	for i: int in _mute:
		AudioServer.set_bus_mute(i, _mute[i])
	_mute.clear()

func _process(delta: float) -> void:
	if _over:
		_alpha = move_toward(_alpha, 0.0, delta / FADE)
		_black.color.a = _alpha
		if _alpha <= 0.0:
			queue_free()
		return
	if Loading.is_open():
		return   # экран загрузки ещё тает: под ним чернота
	delta = minf(delta, 0.05)
	_t += delta
	var dark := _play(delta)
	if _over:
		return
	if _skip >= 0.0:
		_skip -= delta
		dark = maxf(dark, 1.0 - _skip / SKIP)
		if _skip <= 0.0:
			_finish()
			return
	_black.color.a = clampf(dark, 0.0, 1.0)

func _finish() -> void:
	_over = true
	_alpha = 1.0
	_black.color.a = 1.0
	_hint.hide()
	_box.hide()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_sound_back()
	ended.emit()

func _input(ev: InputEvent) -> void:
	if _over:
		return
	var key := ev as InputEventKey
	var click := ev as InputEventMouseButton
	if key == null and click == null:
		return
	if key != null and key.physical_keycode >= KEY_F1 and key.physical_keycode <= KEY_F12:
		return   # запись видео, снимок
	if ev.is_pressed() and not ev.is_echo() and _skip < 0.0 and not Loading.is_open():
		if (key != null and key.physical_keycode == KEY_ESCAPE) or _press(ev):
			_skip = SKIP
	get_viewport().set_input_as_handled()
