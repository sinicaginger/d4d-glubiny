extends Control
## КРУПНОЕ НАЗВАНИЕ ЗЕМЛИ при входе: имя, тонкая линия, строчка настроения. Опасность — только цветом свечения вокруг букв.
## Зовёт hud.gd (land_title). Слова, размер, время и цвета — config/realms.tres → «Слова» и «Название на экране».
##
## Свечение — те же буквы, нарисованные один раз в крошечную картинку и положенные под надпись много раз со сдвигом:
## получается мягкий свет без своего шейдера, видеокарте нечего готовить на ходу.

const FONT := "res://scenes/ui/fonts/CormorantGaramond-SemiBold.ttf"
const INK := Color(1.0, 0.995, 0.98)
const DARK := Color(0.05, 0.07, 0.14)   # тень под светом: белое читается и на небе, и на снегу
const IN := 1.1
const OUT := 1.5
const SMALL := 6.0      # во сколько раз картинка для свечения меньше надписи
const PAD := 72.0       # поле вокруг букв под свечение
const SIDE := 350.0     # по бокам — оповещения, карта и цель: туда имя не заходит
const AIR := 0.05       # воздух между буквами, доля размера

var _name := ""
var _mood := ""
var _col := Color.WHITE
var _power := 1.0
var _high := 0.24
var _px := 76
var _t := 0.0
var _len := 0.0
var _out := OUT
var _big: FontVariation
var _low: FontVariation   # тот же шрифт для маленькой картинки
var _vp: SubViewport
var _ink: Control

func _init() -> void:
	name = "LandTitle"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()

func _ready() -> void:
	_big = FontVariation.new()
	_big.base_font = load(FONT)
	_low = FontVariation.new()
	_low.base_font = load(FONT)
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_ink = Control.new()
	_ink.draw.connect(_draw_ink)
	_vp.add_child(_ink)

## показать; secs — сколько надпись стоит, не считая появления и ухода
func put(title: String, mood: String, col: Color, power: float, px: int, secs: float, high: float) -> void:
	_name = tr(title)   # рисуем сами, поэтому и переводим сами
	_mood = tr(mood)
	_col = col
	_power = power
	_high = high
	_px = px
	_big.spacing_glyph = roundi(px * AIR)
	var room := maxf(200.0, size.x - SIDE * 2.0)
	var w := _width()
	if w > room:   # длинное имя — буквы поменьше
		_px = maxi(20, int(px * room / w))
		_big.spacing_glyph = roundi(_px * AIR)
	_low.spacing_glyph = roundi(_px * AIR / SMALL)
	_vp.size = Vector2i((Vector2(_width(), _big.get_height(_px)) + Vector2.ONE * PAD * 2.0) / SMALL)
	_ink.size = _vp.size
	_ink.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_t = 0.0
	_len = IN + secs + OUT
	_out = OUT
	show()
	queue_redraw()

## важнее сказать другое: уйти быстро. true — имя не успели прочитать
func leave() -> bool:
	var early := visible and _t < IN + 1.2
	if visible and _len - _t > 0.4:
		_out = 0.4
		_len = _t + 0.4 * _seen()
	return early

func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	if _t >= _len:
		hide()
		return
	queue_redraw()

func _seen() -> float:
	return clampf(minf(_t / IN, (_len - _t) / _out), 0.0, 1.0)

func _width() -> float:
	return _big.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, _px).x - _big.spacing_glyph

func _draw_ink() -> void:
	var px := maxi(4, roundi(_px / SMALL))
	var w := _low.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var want := _width() / SMALL
	_ink.draw_set_transform(Vector2(PAD / SMALL, PAD / SMALL), 0.0, Vector2(want / maxf(1.0, w), 1.0))   # ширина точно как у крупной надписи
	_ink.draw_string_outline(_low, Vector2(0, _big.get_ascent(_px) / SMALL), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 2, Color.WHITE)
	_ink.draw_string(_low, Vector2(0, _big.get_ascent(_px) / SMALL), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)

func _halo(box: Rect2, col: Color, wide: float, a: float) -> void:
	var tex := _vp.get_texture()
	for ring in 3:
		var r := wide * float(ring + 1) / 3.0
		for k in 8:
			var at := Vector2.from_angle(TAU * (float(k) + 0.5 * ring) / 8.0) * r
			draw_texture_rect(tex, Rect2(box.position + at, box.size), false, Color(col, a * (1.0 - 0.22 * ring)))

func _draw() -> void:
	var a := smoothstep(0.0, 1.0, _seen())
	var w := _width()
	var h := _big.get_height(_px)
	var x := (size.x - w) * 0.5
	var y := size.y * _high - h * 0.5
	var box := Rect2(Vector2(x, y) - Vector2.ONE * PAD, Vector2(w, h) + Vector2.ONE * PAD * 2.0)
	var breath := 0.9 + 0.1 * sin(_t * 1.8)
	_halo(box, DARK, 7.0, 0.032 * a)
	_halo(box, _col, 46.0, 0.038 * a * _power * breath)
	_halo(box, _col, 20.0, 0.04 * a * _power * breath)
	draw_string(_big, Vector2(x, y + _big.get_ascent(_px)), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, _px, Color(INK, a))
	# линия растёт от середины и тает к краям
	var ly := y + h + 4.0
	var half := minf(size.x * 0.4, maxf(w * 0.5, 150.0) + 40.0) * smoothstep(0.0, 1.0, clampf(_t / (IN * 1.5), 0.0, 1.0))
	var mid := size.x * 0.5
	for side: float in [-1.0, 1.0]:
		draw_polyline_colors([Vector2(mid, ly + 1.0), Vector2(mid + half * side, ly + 1.0)], [Color(DARK, 0.35 * a), Color(DARK, 0.0)], 3.0)
		draw_polyline_colors([Vector2(mid, ly), Vector2(mid + half * side, ly)], [Color(INK, 0.9 * a), Color(INK, 0.0)], 1.5, true)
	if _mood == "":
		return
	var late := a * smoothstep(0.0, 1.0, clampf((_t - IN * 0.6) / IN, 0.0, 1.0))   # настроение — чуть позже имени
	var f := _big.base_font
	var mp := maxi(18, roundi(_px * 0.36))
	var mw := f.get_string_size(_mood, HORIZONTAL_ALIGNMENT_LEFT, -1, mp).x
	var at := Vector2((size.x - mw) * 0.5, ly + 10.0 + f.get_ascent(mp))
	for o: int in [14, 9, 4]:   # мягкая тень: строка читается и на песке, и на снегу
		draw_string_outline(f, at, _mood, HORIZONTAL_ALIGNMENT_LEFT, -1, mp, o, Color(DARK, 0.17 * late))
	draw_string(f, at, _mood, HORIZONTAL_ALIGNMENT_LEFT, -1, mp, Color(INK.lerp(_col, 0.15), 0.95 * late))
