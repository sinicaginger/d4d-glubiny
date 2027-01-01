extends Control
## ПОЛОСА ВКЛАДОК МЕНЮ (scenes/ui/menu_tabs.tscn): сверху, над любым окном меню. Вид кнопок — из темы, отступ и размер — в сцене.
## Сама ничего не открывает: нажатие даёт сигнал picked, окна меняет подземелье (13c_menu.gd).

signal picked(id: String)

var _was := []   # что уже нарисовано: полоса обновляется каждый кадр, кнопки пересобираются только при переменах

func _ready() -> void:
	draw.connect(func() -> void:
		if UiLook.mode("win") == UiLook.GLASS:
			var s: Vector2 = %Row.get_combined_minimum_size()
			draw_style_box(UiLook.pane(30.0, UiLook.def().paper_solid), Rect2(%Row.position + Vector2((%Row.size.x - s.x) * 0.5, 0), s).grow_individual(24, 2, 24, 4)))
	set_meta("look_self", false)
	material = null
	UiLook.me.changed.connect(_look)
	_look()
	%Row.resized.connect(queue_redraw)
	%Row.minimum_size_changed.connect(queue_redraw)

func _look() -> void:
	_was = []
	%Row.offset_top = float(UiLook.def().tabs_top)
	%Tabs.add_theme_constant_override("separation", UiLook.def().tabs_gap)
	queue_redraw()

func put(ids: Array, names: Dictionary, now: String, prev: String, next: String, fresh := [], dot := Color.WHITE) -> void:
	var want := [ids, ids.map(func(id: String) -> String: return names[id]), now, prev, next, fresh, dot]
	if want == _was:
		return
	_was = want
	%Row.set_meta("look_glass", UiLook.mode("win") == UiLook.GLASS)
	UiLook.me.again(%Row)
	queue_redraw()
	%Prev.text = prev
	%Next.text = next
	for c in %Tabs.get_children():
		%Tabs.remove_child(c)
		c.queue_free()
	for id: String in ids:
		var b := Button.new()
		b.text = String(names[id])
		b.toggle_mode = true
		b.button_pressed = id == now
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.self_modulate.a = 1.0 if id == now else 0.75
		b.pressed.connect(func() -> void:
			b.set_pressed_no_signal(true)   # открытая вкладка не «отжимается»
			picked.emit(id))
		if UiLook.mode("win") != UiLook.OLD:
			FlatButton.put(b, "win", true)
			b.self_modulate.a = 1.0
		%Tabs.add_child(b)
		if fresh.has(id):   # на вкладке есть новое
			var p := Panel.new()
			p.set_meta("no_glass", true)
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var st := StyleBoxFlat.new()
			st.bg_color = dot
			st.set_corner_radius_all(6)
			p.add_theme_stylebox_override("panel", st)
			p.anchor_left = 1.0
			p.anchor_right = 1.0
			p.offset_left = -9.0
			p.offset_right = 3.0
			p.offset_top = -3.0
			p.offset_bottom = 9.0
			b.add_child(p)

## нижний край полосы с зазором, px
func bottom() -> float:
	return %Row.offset_top + %Row.get_combined_minimum_size().y + UiLook.def().tabs_under

## полоски героя слева сверху стоят на своём месте: вкладки по центру, а если заходят на них — встают правее.
## x — докуда полоски. false — места нет ни там, ни там
func clear_of(x: float) -> bool:
	var w: float = %Row.get_combined_minimum_size().x
	var free := size.x - x - 24.0
	var fits := free >= w
	%Row.offset_left = maxf(0.0, 2.0 * (x + 12.0) + w - size.x) if fits else 0.0   # строка по центру остатка: сдвиг вдвое меньше отступа
	return fits
