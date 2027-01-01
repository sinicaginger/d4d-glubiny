class_name HudLight
extends Control
## ИГРОВОЙ ЭКРАН В СВЕТЛОМ ВИДЕ (config/ui_look.tres → hud): плашки под полосками, строкой места и нижним рядом, кольцо карты,
## тонкие полоски с цифрой справа. Лежит под остальным экраном (первым ребёнком hud.tscn), сам экран о нём почти не знает:
## значения берёт у тех же узлов, что и раньше, а они в это время прозрачны. Здесь же сдвиги частей экрана (…_move).

const BarStyles := preload("res://scripts/ui/bar_styles.gd")

var hud: Control
var map_at := Rect2()       # мини-карта на экране; пусто — её нет
var hot_at := Rect2()       # нижний ряд
var parts: Array[String] = []   # время, погода, биом, место
var air := ""                   # какая из частей — градусы
var air_way := 0                # стрелка за ними: −1 — герой теряет тепло, 1 — теплеет, 0 — нет её
var air_bad := false            # во вред: и цифра цветная
var alarm := false              # строка места краснеет перед страшной ночью
var place_on := false
var place_px := 20
var quiet := false              # открыт инвентарь: сверху вкладки, время и место не нужны
var _bold: Font = load("res://scenes/ui/fonts/CormorantGaramond-Bold.ttf")
var _semi: Font = load("res://scenes/ui/fonts/CormorantGaramond-SemiBold.ttf")
var _pane: StyleBoxFlat
var _pill: StyleBoxFlat
var _right := 0.0           # правый край цифр у полосок

func _init(h: Control) -> void:
	hud = h
	name = "Light"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_meta("look_self", false)

func _ready() -> void:
	UiLook.me.changed.connect(_restyle)
	_restyle()

func on() -> bool:
	return UiLook.mode("hud") != UiLook.OLD

func _restyle() -> void:
	_pane = UiLook.pane(14.0)
	_pill = UiLook.pane(30.0)
	var d := UiLook.def()
	_move("%Bars", d.bars_move)
	var bars := hud.get_node("%Bars") as Control
	bars.set_meta("look_glass", UiLook.mode("hud") == UiLook.GLASS)
	UiLook.me.again(bars)
	for nm: String in ["%HealthText", "%Health", "%Stamina", "%Mana", "%Xp"]:
		(hud.get_node(nm) as Control).modulate.a = 0.0 if on() else 1.0
	# плашка нижнего ряда выше самих ячеек: подпись над ней поднимается
	_move("%Bottom", Vector2i(d.hotbar_move.x, d.hotbar_move.y - 12) if on() else Vector2i.ZERO)
	queue_redraw()

## сдвинуть узел на столько от его места в сцене
func _move(path: String, by: Vector2i) -> void:
	var c := hud.get_node_or_null(path) as Control
	shift(c, by if on() else Vector2i.ZERO)

static func shift(c: Control, by: Vector2i) -> void:
	if c == null:
		return
	var was: Vector2i = c.get_meta("look_by", Vector2i.ZERO)
	if was != by:
		c.set_meta("look_by", by)
		c.position += Vector2(by - was)

static func moved(by: Vector2i) -> Vector2:
	return Vector2(by) if UiLook.mode("hud") != UiLook.OLD else Vector2.ZERO

func _process(_dt: float) -> void:
	if on():
		queue_redraw()

func _text(at: Vector2, t: String, px: int, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, bold := true) -> void:
	var f: Font = hud.call("_bar_font") if bold else _semi
	if UiLook.mode("hud") == UiLook.AIR:
		var sh := UiLook.def().air_shadow
		draw_string_outline(f, at, t, al, w, px, 7, Color(sh, sh.a * 0.35))
		draw_string_outline(f, at, t, al, w, px, 4, Color(sh, sh.a * 0.7))
	draw_string(f, at, t, al, w, px, c)

func _draw() -> void:
	if not on():
		return
	var glass := UiLook.mode("hud") == UiLook.GLASS
	_bars(glass)
	_place(glass)
	_map(glass)
	if hot_at.size.x > 0.0:
		var r := Rect2(hot_at.position - global_position, hot_at.size)
		if glass:
			draw_style_box(_pill, r.grow_individual(18, 7, 18, 9))
		else:
			UiLook.fade_line(self, Vector2(r.get_center().x, r.end.y + 4.0), r.size.x * 0.56, Color(UiLook.def().air_ink, 0.9))

# ───── ПОЛОСКИ ─────

func _bars(glass: bool) -> void:
	var box := hud.get_node("%Bars") as Control
	if not box.visible:
		return
	var d := UiLook.def()
	if glass:
		var s := box.get_combined_minimum_size()
		draw_style_box(_pane, Rect2(box.position, s).grow_individual(14, 9, 14, 10))
	var ink := UiLook.ink("hud")
	var hp := hud.get_node("%Health") as ProgressBar
	var low := hp.value < hp.max_value * 0.3
	var hpc := d.hp if not low else d.hp.lerp(Color(1.0, 0.1, 0.15), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006))
	_right = 0.0
	for nm: String in ["%Health", "%Stamina", "%Mana"]:
		var b := hud.get_node(nm) as Control
		_right = maxf(_right, b.global_position.x - global_position.x + b.size.x)
	_bar(hp, "HP", str(ceili(hp.value)), hpc, ink, glass, float(hud.get("_hp_ghost")), 0.0)
	var st := hud.get_node("%Stamina") as ProgressBar
	_bar(st, "ST", str(ceili(st.value)), d.st if not hud.get("spent") else d.st.lerp(Color(0.55, 0.55, 0.6), 0.65), ink, glass, 0.0, float(hud.get("_tired_k")))
	var mp := hud.get_node("%Mana") as ProgressBar
	_bar(mp, "MP", str(int(mp.value)), d.mp, ink, glass)
	var xp := hud.get_node("%Xp") as ProgressBar
	if xp.visible:
		_bar(xp, "XP", "%d%%" % int(xp.value), d.xp, ink, glass)

# ghost — докуда полоска была до удара; asleep — какую долю съела усталость
func _bar(b: ProgressBar, word: String, num: String, c: Color, ink: Color, glass: bool, ghost := 0.0, asleep := 0.0) -> void:
	var d := UiLook.def()
	var r := Rect2(b.global_position - global_position, b.size)
	var y := r.get_center().y
	var px := d.bar_font
	var base := y + px * 0.34
	_text(Vector2(r.position.x, base), word, px, ink)
	# цифры столбиком, даже когда полоски разной длины (находки удлиняют HP и ST)
	_text(Vector2(_right - 46.0, base), num, px, ink, HORIZONTAL_ALIGNMENT_RIGHT, 46.0)
	var x0 := r.position.x + px * 1.9
	var x1 := r.end.x - 54.0
	var w := x1 - x0
	var k := clampf(b.value / maxf(0.001, b.max_value), 0.0, 1.0)
	BarStyles.draw(self, d.bar_style, x0, x1, y, d.bar, k, ghost, c, Color(ink, 0.2) if glass else Color(d.air_shadow, 0.4), not glass)
	if asleep > 0.0:
		var xs := x1 - w * asleep
		var i := xs
		while i < x1:   # уснувшая часть: штрихи и знак сна
			draw_line(Vector2(i, y + d.bar * 0.9), Vector2(minf(i + d.bar * 1.8, x1), y - d.bar * 0.9), Color(ink, 0.55), 1.2, true)
			i += 6.0
		if w * asleep > 22.0:
			preload("res://scripts/ui/state_bars.gd").zz(self, Vector2(x1 - 16.0, y - d.bar - 11.0), 11.0, ink)

# ───── ВРЕМЯ И МЕСТО ─────

func _lines() -> Array:
	var p: Array = parts.filter(func(s: String) -> bool: return s != "").map(func(s: String) -> String: return tr(s))
	if p.size() < 2:
		return ["", "   ".join(p)]
	return [p[-1], "  ·  ".join(p.slice(0, -1))]

## сколько места сверху занято
func place_height() -> float:
	if not place_on or parts.is_empty():
		return 0.0
	return 66.0 + maxf(0.0, UiLook.def().place_move.y)

func _place(glass: bool) -> void:
	if not place_on or quiet:
		return
	var l := _lines()
	if l[1] == "":
		return
	var big := place_px + 3
	var small := maxi(13, place_px - 3)
	var w0 := _bold.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var w1 := (hud.call("_bar_font") as Font).get_string_size(l[1], HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
	var w := maxf(w0, w1)
	var c := Vector2(size.x * 0.5, 10.0) + Vector2(UiLook.def().place_move)
	var ink := UiLook.ink("hud")
	var h := 58.0 if l[0] != "" else 30.0
	if glass:
		draw_style_box(_pill, Rect2(c.x - w * 0.5 - 30.0, c.y, w + 60.0, h))
	var y := c.y + 2.0
	if l[0] != "":
		y += big * 0.86
		_text(Vector2(c.x - w * 0.5 - 10.0, y), l[0], big, ink, HORIZONTAL_ALIGNMENT_CENTER, w + 20.0)
		if not glass:
			UiLook.fade_line(self, Vector2(c.x, y + 7.0), w * 0.75, ink)
			y += 5.0
		y += 3.0
	var col := Color(0.8, 0.12, 0.2) if alarm and glass and not UiLook.dark() else Color(1.0, 0.6, 0.55) if alarm else ink
	var line: String = l[1]
	var at := line.find(air) if air != "" and air_way != 0 else -1
	if at < 0:
		_text(Vector2(c.x - w * 0.5 - 10.0, y + small * 0.95), l[1], small, col, HORIZONTAL_ALIGNMENT_CENTER, w + 20.0)
		return
	# строка по кускам: до градусов, сами градусы, стрелка, остальное
	var f := hud.call("_bar_font") as Font
	var tint := _air_tint(glass)
	var gap := small * 0.62
	var x := c.x - (w1 + gap) * 0.5
	y += small * 0.95
	for q: Array in [[line.substr(0, at), col], [air, tint if air_bad else col], [line.substr(at + air.length()), col]]:
		if q[0] == "":
			continue
		_text(Vector2(x, y), q[0], small, q[1])
		x += f.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		if q[0] == air:
			_air_arrow(Vector2(x + gap * 0.55, y - small * 0.32), small * 0.27, tint)
			x += gap

func _air_tint(glass: bool) -> Color:
	var light_bg := glass and not UiLook.dark()
	if air_way < 0:
		return Color(0.1, 0.42, 0.8) if light_bg else Color(0.62, 0.84, 1.0)
	return Color(0.85, 0.36, 0.05) if light_bg else Color(1.0, 0.7, 0.36)

# тонкая стрелка: вниз — тепло уходит, вверх — прибывает
func _air_arrow(c: Vector2, r: float, col: Color) -> void:
	var tip := c + Vector2(0, -r * air_way)
	var back := Vector2(0, r * 0.85 * air_way)
	var wing := PackedVector2Array([tip + back + Vector2(-r * 0.7, 0), tip, tip + back + Vector2(r * 0.7, 0)])
	var tail := c + Vector2(0, r * air_way)
	if UiLook.mode("hud") == UiLook.AIR:
		var sh := UiLook.def().air_shadow
		for k: Array in [[6.0, 0.35], [4.0, 0.7]]:
			draw_polyline(wing, Color(sh, sh.a * k[1]), k[0], true)
			draw_line(tip, tail, Color(sh, sh.a * k[1]), k[0], true)
	draw_polyline(wing, col, 1.8, true)
	draw_line(tip, tail, col, 1.8, true)

# ───── КАРТА ─────

func _map(glass: bool) -> void:
	if map_at.size.x <= 0.0:
		return
	var c := map_at.get_center() - global_position
	var r := map_at.size.x * 0.5 - 2.0
	var p := UiLook.paper() if glass else UiLook.def().air_ink
	for i in 4:
		draw_arc(c, r + 5.0 + i * 2.5, 0.0, TAU, 96, UiLook.glow(0.1 * UiLook.def().glow) if glass else Color(p, 0.1 * UiLook.def().glow), 3.0, true)
	if glass:
		draw_arc(c, r, 0.0, TAU, 96, Color(p, 0.95), 7.0, true)
		draw_arc(c, r - 4.0, 0.0, TAU, 96, Color(UiLook.def().ink, 0.3), 1.0, true)
	else:
		draw_arc(c, r, 0.0, TAU, 96, Color(p, 0.95), 2.0, true)
	UiLook.diamond(self, c - Vector2(0, r), 5.0, UiLook.accent("hud"))
