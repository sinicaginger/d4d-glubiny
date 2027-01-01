extends Control
## НАЗВАНИЕ ЗЕМЛИ при входе: имя тонкими буквами и тонкая линия под ним. Без слов об опасности:
## насколько здешние сильнее, видно по лёгкому оттенку букв и линии.
## Зовёт hud.gd (land_title). Размер, время и оттенки — config/realms.tres → «Название на экране».

const FONT := "res://scenes/ui/fonts/CormorantGaramond-Regular.ttf"
const IN := 1.1
const OUT := 1.5
const SIDE := 350.0     # по бокам — оповещения, карта и цель: туда имя не заходит
const VEIL := Color(0.16, 0.17, 0.3)
const DIM := 0.3        # сила дымки
const AIR := 0.09       # воздух между буквами, доля размера

var _name := ""
var _col := Color.WHITE
var _high := 0.2
var _px := 46
var _t := 0.0
var _len := 0.0
var _out := OUT
var _font: FontVariation
var _veil: GradientTexture2D

func _init() -> void:
	name = "LandTitle"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = FontVariation.new()
	_font.base_font = load(FONT)
	_font.variation_embolden = 0.28
	var g := Gradient.new()   # лёгкая дымка вокруг всего имени: сама не видна, но белое читается и на песке, и на облаках
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	g.colors = PackedColorArray([Color(VEIL, 1.0), Color(VEIL, 0.72), Color(VEIL, 0.2), Color(VEIL, 0.0)])
	_veil = GradientTexture2D.new()
	_veil.gradient = g
	_veil.fill = GradientTexture2D.FILL_RADIAL
	_veil.fill_from = Vector2(0.5, 0.5)
	_veil.fill_to = Vector2(1.0, 0.5)
	_veil.width = 128
	_veil.height = 128
	hide()

## показать; secs — сколько надпись стоит, не считая появления и ухода
func put(title: String, col: Color, px: int, secs: float, high: float) -> void:
	_name = tr(title)   # рисуем сами, поэтому и переводим сами
	_col = col
	_high = high
	_px = px
	_font.spacing_glyph = roundi(px * AIR)
	var room := maxf(200.0, size.x - SIDE * 2.0)
	var w := _width()
	if w > room:   # длинное имя — буквы поменьше
		_px = maxi(20, int(px * room / w))
		_font.spacing_glyph = roundi(_px * AIR)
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
	return _font.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, _px).x - _font.spacing_glyph

func _draw() -> void:
	var a := smoothstep(0.0, 1.0, _seen())
	var w := _width()
	var h := _font.get_height(_px)
	var y := size.y * _high - h * 0.5
	var big := Vector2(w * 1.7 + 160.0, h * 4.6)
	draw_texture_rect(_veil, Rect2(Vector2(size.x * 0.5, y + h * 0.55) - big * 0.5, big), false, Color(1, 1, 1, DIM * a))
	draw_string(_font, Vector2((size.x - w) * 0.5, y + _font.get_ascent(_px)), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, _px, Color(Color.WHITE.lerp(_col, 0.6), a))
	# линия растёт от середины и тает к краям
	var ly := y + h + 3.0
	var mid := size.x * 0.5
	var half := maxf(w * 0.5, 110.0) * smoothstep(0.0, 1.0, clampf(_t / (IN * 1.5), 0.0, 1.0))
	for side: float in [-1.0, 1.0]:
		draw_polyline_colors([Vector2(mid, ly), Vector2(mid + half * side, ly)], [Color(_col, 0.9 * a), Color(_col, 0.0)], 1.6, true)
