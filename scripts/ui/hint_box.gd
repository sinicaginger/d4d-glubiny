extends VBoxContainer
## ПОДСКАЗКИ СПРАВА ВНИЗУ вместо журнала: маленький полупрозрачный прямоугольник на несколько секунд.
## Видно не больше most; новая — снизу. Та же мысль или тот же ключ подряд не плодит новых, а обновляет прежнюю.
## Зовёт hud.gd (hint, add_log). Настройки — game_config → «Подсказки справа внизу».

const INK := Color(1.0, 0.97, 0.9)
const W := 300.0          # шире не бывает: длинное переносится
const EDGE := Vector2(20.0, 20.0)
const IN := 0.25
const OUT := 0.7

var secs := 5.0
var most := 2
var dark := 0.45
var _all: Array = []      # {node, key, text, t, len}

func _init() -> void:
	name = "Hints"
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)

func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_right = -EDGE.x
	offset_bottom = -EDGE.y
	offset_left = -EDGE.x - W
	offset_top = -EDGE.y - 10.0
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	UiLook.me.changed.connect(_move)
	_move()

# сдвиг из config/ui_look.tres
func _move() -> void:
	HudLight.shift(self, UiLook.def().hints_move if UiLook.mode("hud") != UiLook.OLD else Vector2i.ZERO)

func say(text: String, col := INK, key := "", at_least := 0.0) -> void:
	text = text.strip_edges()
	if text == "":
		return
	var stay := maxf(maxf(secs, at_least), 1.5 + text.length() / 14.0)   # длинное успеваешь дочитать
	for h: Dictionary in _all:
		if h["text"] == text or key != "" and h["key"] == key:
			h["text"] = text
			h["t"] = minf(float(h["t"]), IN)
			h["len"] = stay
			_fit(h["node"], text)
			return
	while _all.size() >= maxi(1, most):
		(_all.pop_front()["node"] as Node).queue_free()
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.set_meta("no_glass", true)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.05, 0.08, dark)
	st.set_corner_radius_all(8)
	st.content_margin_left = 12.0
	st.content_margin_right = 12.0
	st.content_margin_top = 5.0
	st.content_margin_bottom = 6.0
	p.add_theme_stylebox_override("panel", st)
	var l := Label.new()
	l.theme_type_variation = &"SmallLabel"
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color", col.lerp(INK, 0.55))   # цвет только намёком: слова важнее
	p.add_child(l)
	p.modulate.a = 0.0
	add_child(p)
	_fit(p, text)
	_all.append({"node": p, "key": key, "text": text, "t": 0.0, "len": stay})

# короткое — по ширине слов, длинное переносится
func _fit(p: PanelContainer, text: String) -> void:
	var l := p.get_child(0) as Label
	l.text = text
	var f := l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	var wide := 0.0
	for line in tr(text).split("\n"):
		wide = maxf(wide, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var long := wide > W - 26.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if long else TextServer.AUTOWRAP_OFF
	l.custom_minimum_size.x = W - 24.0 if long else 0.0

## ключ последней: в неё ещё можно дописать
func last_key() -> String:
	return String(_all[-1]["key"]) if not _all.is_empty() else ""

func wipe() -> void:
	for h: Dictionary in _all:
		(h["node"] as Node).queue_free()
	_all.clear()

func _process(delta: float) -> void:
	if not visible:
		return
	for i in range(_all.size() - 1, -1, -1):
		var h: Dictionary = _all[i]
		h["t"] = float(h["t"]) + delta
		var left: float = h["len"] - h["t"]
		(h["node"] as Control).modulate.a = clampf(minf(float(h["t"]) / IN, left / OUT), 0.0, 1.0)
		if left <= 0.0:
			(h["node"] as Node).queue_free()
			_all.remove_at(i)
