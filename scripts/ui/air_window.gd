extends Node
## ОКНО БЕЗ РАМКИ для вида «Воздух» (config/ui_look.tres → windows): пауза, настройки и «Создатели» как главное меню.
## Рамки нет, буквы белые прямо на мире, кнопки без рамок (flat_button.gd), под буквами — тающая тень. В других видах окно прежнее.

const SHADE := 0.42     # густота тени под буквами
const FADE := 420.0     # на сколько пикселей она тает вбок

var _panel: PanelContainer
var _shade_kind := ""
var _hidden: Array[Control] = []

## shade: "" — без тени (мир и так размыт), "right" — от окна до правого края экрана, "both" — тает в обе стороны.
## Помощник живёт внутри окна и уходит вместе с ним: сцену сменили — менять вид уже некому
static func make(panel: PanelContainer, shade := "", hidden: Array[Control] = []) -> void:
	var w := (load("res://scripts/ui/air_window.gd") as GDScript).new() as Node
	w.name = "AirWindow"
	w._panel = panel
	w._shade_kind = shade
	w._hidden = hidden
	panel.add_child(w)

func _ready() -> void:
	_panel.draw.connect(_draw_shade)
	_panel.item_rect_changed.connect(_panel.queue_redraw)   # окно сдвинулось — тень остаётся у краёв экрана
	UiLook.me.changed.connect(_look)
	_look()

func _look() -> void:
	_put(_panel, _hidden, _shade_kind)

func _draw_shade() -> void:
	if _panel.has_meta("air_win") and _shade_kind != "":
		_shade(_panel, _shade_kind)

static func _put(panel: PanelContainer, hidden: Array[Control], shade: String) -> void:
	var on := UiLook.mode("win") == UiLook.AIR
	if on == panel.has_meta("air_win"):
		return
	if on:
		UiLook.me._undress(panel)
		var e := StyleBoxEmpty.new()
		var was := panel.get_theme_stylebox("panel")
		for s in 4:
			e.set_content_margin(s, was.get_margin(s))
		panel.add_theme_stylebox_override("panel", e)
		panel.set_meta("air_win", true)
		panel.set_meta("look_self", false)
		panel.set_meta("look_glass", shade != "")   # на тени обводка букв тоньше, прямо на мире — как в главном меню
		panel.material = null
	else:
		panel.remove_theme_stylebox_override("panel")
		for m: String in ["air_win", "look_self", "look_glass"]:
			panel.remove_meta(m)
	for b: Node in panel.find_children("*", "Button", true, false):
		if not b is CheckBox and not b is CheckButton:
			FlatButton.put(b as Button, "win", on)
	for c in hidden:
		c.visible = not on
	UiLook.me.again(panel)
	panel.queue_redraw()

static func _shade(p: Control, kind: String) -> void:
	var c := Color(UiLook.def().air_shadow, SHADE)
	var top := -p.global_position.y
	var bot := top + p.get_viewport_rect().size.y
	var end := p.get_viewport_rect().size.x - p.global_position.x if kind == "right" else p.size.x
	p.draw_rect(Rect2(0, top, end, bot - top), c)
	_fade(p, 0.0, -1.0, top, bot, c)
	if kind == "both":
		_fade(p, end, 1.0, top, bot, c)

# плавно, без видимого края: густота идёт по кривой, а не по прямой
static func _fade(p: Control, x: float, dir: float, top: float, bot: float, c: Color) -> void:
	const N := 16
	for i in N:
		var x0 := x + dir * FADE * i / N
		var x1 := x + dir * FADE * (i + 1) / N
		var c0 := Color(c, c.a * (1.0 - smoothstep(0.0, 1.0, float(i) / N)))
		var c1 := Color(c, c.a * (1.0 - smoothstep(0.0, 1.0, float(i + 1) / N)))
		p.draw_polygon(PackedVector2Array([Vector2(x0, top), Vector2(x1, top), Vector2(x1, bot), Vector2(x0, bot)]), PackedColorArray([c0, c1, c1, c0]))
