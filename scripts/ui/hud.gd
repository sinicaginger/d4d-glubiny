extends Control
## HUD ПОДЗЕМЕЛЬЯ (scenes/ui/hud.tscn): полоски, надписи, прицел.
## Подземелье каждый кадр вызывает update_*; внешний вид полосок — в теме или прямо у узлов
## (ProgressBar → Theme Overrides → Styles: fill/background; можно поставить StyleBoxTexture со своей картинкой).

## Деления на полоске опыта (%Xp), как в WoW: xp_ticks — включить, xp_segments — на сколько частей.
## Полоску можно перетащить в hud.tscn куда угодно (например вниз на всю ширину) — деления подстроятся.
@export var xp_ticks := false
@export_range(2, 40, 1) var xp_segments := 20

## белая рамка поверх полосок HP, ST и MP — как у опыта (рамка берётся из темы: ProgressBar → background)
@export var bar_outline := true

# Стекло портрета размывает то, что под ним. Без этого узла движок каждый кадр копирует и размывает ради него весь экран,
# с ним — только угол вокруг портрета. Портрет — единственное стекло в этом слое
func _glass_copy() -> void:
	var box := $PortraitBox as Control
	var bc := BackBufferCopy.new()
	bc.name = "PortraitBack"
	bc.copy_mode = BackBufferCopy.COPY_MODE_RECT
	add_child(bc)
	move_child(bc, box.get_index())
	var fit := func() -> void: bc.rect = box.get_rect().grow(32.0)
	box.item_rect_changed.connect(fit)
	fit.call()

var light: HudLight = null   # светлый вид (config/ui_look.tres); прежний — он ничего не рисует
var spent := false           # выносливость вышла вся

func _ready() -> void:
	_glass_copy()
	light = HudLight.new(self)
	add_child(light)
	move_child(light, 0)
	%HealthText.add_theme_font_override("font", _bar_font())
	if bar_outline:
		for bar: ProgressBar in [%Health, %Stamina, %Mana, %Xp]:
			var bg := bar.get_theme_stylebox("background") as StyleBoxFlat
			if bg == null:
				continue
			var ol := bg.duplicate() as StyleBoxFlat
			ol.draw_center = false
			var p := Panel.new()
			p.name = "Outline"
			p.set_anchors_preset(Control.PRESET_FULL_RECT)
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p.add_theme_stylebox_override("panel", ol)
			p.set_meta("no_glass", true)
			bar.add_child(p)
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

func set_bars(hp: float, max_hp: float, stamina: float, max_stamina: float, mana: float, max_mana: float, xp_ratio: float, tired: bool, xp_text := "") -> void:
	_hp_lost(hp, max_hp)
	%Health.max_value = max_hp
	%Health.value = hp
	%HealthText.text = "HP  %d / %d" % [int(ceil(hp)), int(max_hp)]
	%Stamina.max_value = max_stamina
	%Stamina.value = stamina
	spent = tired
	%Stamina.modulate = Color(Color(0.6, 0.55, 0.5) if tired else Color.WHITE, %Mana.modulate.a)
	%Mana.max_value = max_mana
	%Mana.value = mana
	%Xp.value = xp_ratio * 100.0
	%Xp.visible = xp_on
	_grow_tick(%HealthBox if has_node("%HealthBox") else %Health.get_parent(), %Health, grow.x, 0)
	_grow_tick(%Stamina, %Stamina, grow.y, 1)
	%Mana.size_flags_horizontal = Control.SIZE_FILL if grow == Vector2.ZERO else Control.SIZE_SHRINK_BEGIN   # маны не прибавилось: за чужой длиной не тянется
	_bar_note(%Stamina, "ST", "%d / %d" % [int(ceil(stamina)), int(max_stamina)])
	_bar_note(%Mana, "MP", "%d / %d" % [int(mana), int(max_mana)])
	_bar_note(%Xp, "XP", xp_text)

## Усталость съела часть выносливости: конец полоски ST заштрихован. k — какая доля, 0..1
var _tired_k := 0.0
var _tired_cv: Control = null
func set_tired(k: float) -> void:
	k = snappedf(clampf(k, 0.0, 1.0), 0.01)
	if k == _tired_k:
		return
	_tired_k = k
	if _tired_cv == null:
		_tired_cv = Control.new()
		_tired_cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tired_cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tired_cv.clip_contents = true
		_tired_cv.draw.connect(func() -> void:
			var s := _tired_cv.size
			var x := s.x * (1.0 - _tired_k)
			if _tired_k <= 0.0:
				return
			_tired_cv.draw_rect(Rect2(x, 0, s.x - x, s.y), Color(0.06, 0.06, 0.09, 0.6))
			var i := x - s.y
			while i < s.x:   # косая штриховка, срезанная по левому краю
				var a := maxf(i, x)
				if i + s.y > x:
					_tired_cv.draw_line(Vector2(a, s.y - (a - i)), Vector2(i + s.y, 0), Color(1.0, 0.85, 0.55, 0.35), 1.0)
				i += 6.0
			_tired_cv.draw_line(Vector2(x, 0), Vector2(x, s.y), Color(1.0, 0.85, 0.55, 0.7), 1.0)
			var h := minf(s.y - 3.0, 13.0)   # знак сна: эту часть вернёт сон
			if h >= 7.0:
				StateBars.zz(_tired_cv, Vector2(clampf(x + 5.0, 0.0, s.x - h * 1.1 - 5.0), (s.y - h) * 0.5), h, Color(1.0, 0.93, 0.75)))
		_tired_cv.resized.connect(_tired_cv.queue_redraw)
		%Stamina.add_child(_tired_cv)
		%Stamina.move_child(_tired_cv, 0)   # под цифрами
	_tired_cv.queue_redraw()

## Без уровней (config/hero_grow.tres): полоски опыта нет, а полоски HP и ST удлиняются от находок.
## grow — сколько HP и выносливости прибавили находки; grow_px — на сколько пикселей длиннее за единицу, не больше grow_max
var xp_on := true
var grow := Vector2.ZERO
@export_range(0.0, 4.0, 0.1) var grow_px := 1.2
@export_range(0.0, 600.0, 10.0) var grow_max := 260.0
var _grow_w := [-1.0, -1.0]     # какой длины сейчас
var _grow_hot := [0.0, 0.0]     # только что выросла: светится
var _grow_was := [0.0, 0.0]
var _grow_cv := [null, null]
func _grow_tick(box: Control, bar: Control, up: float, i: int) -> void:
	if not box.has_meta("w0"):
		box.set_meta("w0", box.custom_minimum_size.x)
	var want := float(box.get_meta("w0")) + minf(up * grow_px, grow_max)
	if _grow_w[i] < 0.0:
		_grow_w[i] = want
	elif up > _grow_was[i] + 0.1:
		_grow_hot[i] = 1.0
	_grow_was[i] = up
	var dt := get_process_delta_time()
	_grow_w[i] = move_toward(_grow_w[i], want, maxf(40.0, absf(want - _grow_w[i]) * 3.0) * dt)
	if not is_equal_approx(box.custom_minimum_size.x, _grow_w[i]):
		box.custom_minimum_size.x = _grow_w[i]
		if box != bar:
			bar.custom_minimum_size.x = 0.0   # тянется за своей коробкой
	box.size_flags_horizontal = Control.SIZE_FILL if up <= 0.0 else Control.SIZE_SHRINK_BEGIN
	if _grow_hot[i] <= 0.0:
		return
	var cv: Control = _grow_cv[i]
	if cv == null:
		cv = Control.new()
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.draw.connect(func() -> void:
			var k: float = _grow_hot[i]
			if k > 0.0:
				cv.draw_rect(Rect2(Vector2.ZERO, cv.size), Color(1.0, 0.97, 0.85, 0.55 * k))
				cv.draw_rect(Rect2(Vector2.ZERO, cv.size).grow(2.0), Color(1.0, 0.95, 0.75, k), false, 2.0))
		bar.add_child(cv)
		_grow_cv[i] = cv
	_grow_hot[i] = maxf(0.0, _grow_hot[i] - dt * 0.5)
	cv.queue_redraw()

## Подписи и цифры на полосках сил, маны и опыта (HP подписан всегда). Выключены — полоски тонкие, как в hud.tscn
var bar_text := true
@export_range(10, 30, 1) var note_height := 17   ## высота подписанной полоски
@export_range(8, 24, 1) var note_font := 15
var _bar_h := {}
func _bar_note(bar: ProgressBar, name_: String, nums: String) -> void:
	var l := bar.get_node_or_null("Note") as Label
	if l == null:
		if not bar_text:
			return
		_bar_h[bar] = bar.custom_minimum_size.y
		l = _bar_label(note_font)
		l.name = "Note"
		bar.add_child(l)
	if l.visible != bar_text or bar.custom_minimum_size.y != (float(note_height) if bar_text else float(_bar_h[bar])):
		l.visible = bar_text
		bar.custom_minimum_size.y = float(note_height) if bar_text else float(_bar_h[bar])
	var t := "%s  %s" % [name_, nums]
	if l.text != t:
		l.text = t

# цифры на полосках — ровные, во весь рост: у шрифта игры они обычно «пляшут» и мелкие
var _num_font: FontVariation = null
func _bar_font() -> Font:
	if _num_font == null:
		_num_font = FontVariation.new()
		_num_font.base_font = load("res://scenes/ui/fonts/CormorantGaramond-Bold.ttf")
		_num_font.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1}
	return _num_font

func _bar_label(px: int) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"SmallLabel"
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 8.0
	l.offset_right = -6.0
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", _bar_font())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l

## ДРУЗЬЯ — мордочка, имя и уровень, под ними полоска HP и тонкая полоска опыта: [{id, name, hp, max, face, out, lvl, xp, ask, tap, points}]. Уставший — серый.
## Дуга вокруг мордочки — большое умение: полная — можно просить. Буква — кого позовёт короткое нажатие. Звёздочка — есть очко умений
@export var friend_bar := Vector2(190, 15)
@export_range(16, 64, 1) var friend_face := 42       ## мордочка, px
@export_range(8, 24, 1) var friend_name_font := 18
@export_range(8, 20, 1) var friend_font := 13        ## цифры на полоске
@export_range(1, 12, 1) var friend_rows := 6         ## больше стольких — вторым столбцом
@export var friend_fill := Color(0.75, 0.2, 0.27)
@export var friend_tired := Color(0.42, 0.44, 0.52)
@export_range(0, 12, 1) var friend_xp_tall := 4      ## полоска опыта, px. 0 — без неё
@export var friend_xp := Color(0.98, 0.84, 0.42)
@export var friend_ask := Color(1.0, 0.93, 0.7)
var friend_key := "C"
var _frs: GridContainer = null
var _frs_at: Control = null      # место под друзей в столбце полосок; сами они могут стоять со сдвигом
var _fr_k := 1.0                 # во сколько раз увеличены
func set_friends(list: Array) -> void:
	if _frs == null:
		if list.is_empty():
			return
		_frs = GridContainer.new()
		_frs.name = "Friends"
		_frs.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_frs.add_theme_constant_override("h_separation", 14)
		_frs_at = Control.new()
		_frs_at.name = "FriendsAt"
		_frs_at.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_frs_at.add_child(_frs)
		%Bars.add_child(_frs_at)
		%Bars.move_child(_frs_at, %Effects.get_index())
		_frs.minimum_size_changed.connect(_friends_fit)
		UiLook.me.changed.connect(_friends_look)
		_friends_look()
	_frs_at.visible = not list.is_empty()
	_frs.columns = 1 if list.size() <= friend_rows else 2
	while _frs.get_child_count() < list.size():
		_frs.add_child(_friend_row())
	for i in _frs.get_child_count():
		var row := _frs.get_child(i) as Control
		row.visible = i < list.size()
		if not row.visible:
			continue
		var f: Dictionary = list[i]
		var r := clampf(float(f["hp"]) / maxf(1.0, float(f["max"])), 0.0, 1.0)
		var out := bool(f["out"])
		var bar := row.get_node("Bar") as Control
		var was: Array = row.get_meta("st")      # [id, доля, докуда светится потерянный кусок, устал]
		var g := r if was[0] != f["id"] or not hp_flash else maxf(r, float(was[2]) - get_process_delta_time() * 0.5)
		var st: Array = [f["id"], r, g, out, snappedf(float(f.get("xp", -1.0)), 0.005)]
		if st != was:
			row.set_meta("st", st)
			bar.queue_redraw()
		var face := row.get_node("Face") as TextureRect
		if face.texture != f["face"]:
			face.texture = f["face"]
		var ask: Array = [snappedf(float(f.get("ask", -1.0)), 0.01) if not out else -1.0, bool(f.get("tap", false)), bool(f.get("points", false)), friend_key,
			bool(f.get("can", true)), int(f.get("deny", 0))]
		var had: Array = row.get_meta("ask")
		if had != ask:
			row.set_meta("ask", ask)
			(row.get_node("Ring") as Control).queue_redraw()
			(row.get_node("Rest") as Control).queue_redraw()
			if was[0] == f["id"]:
				if float(had[0]) >= 0.0 and float(had[0]) < 1.0 and float(ask[0]) >= 1.0:
					_friend_ready(row)
				if int(ask[5]) > int(had[5]):
					_friend_deny(row)
		_put_text(row.get_node("Lvl"), "ур. %d" % int(f["lvl"]) if f.has("lvl") else "")
		face.modulate = Color(0.6, 0.62, 0.72) if out else Color.WHITE
		_put_text(row.get_node("Name"), String(f["name"]))
		var el := row.get_node("El") as TextureRect      # стихия друга (12z9f_elements.gd)
		if el.texture != f.get("el"):
			el.texture = f.get("el")
		_put_text(bar.get_node("Num"), "%s  %d / %d" % [tr(String(f.get("rest", "устал"))), int(f["hp"]), roundi(float(f["max"]))] if out else "%d / %d" % [mini(ceili(float(f["hp"])), roundi(float(f["max"]))), roundi(float(f["max"]))])

# сдвиг, размер и просвет — config/ui_look.tres, «Полоски друзей»
func _friends_look() -> void:
	var d := UiLook.def()
	_frs.add_theme_constant_override("v_separation", d.friends_gap)
	if not is_equal_approx(d.friends_size, _fr_k):
		var k := d.friends_size / _fr_k
		_fr_k = d.friends_size
		friend_bar *= k
		friend_face = roundi(friend_face * k)
		friend_name_font = roundi(friend_name_font * k)
		friend_font = roundi(friend_font * k)
		friend_xp_tall = roundi(friend_xp_tall * k)
		for row in _frs.get_children():   # строки соберутся заново в новом размере
			_frs.remove_child(row)
			row.queue_free()
	_friends_fit()

func _friends_fit() -> void:
	var by := UiLook.def().friends_move
	var s := _frs.get_combined_minimum_size()
	_frs.size = s
	_frs.position = Vector2(by)
	_frs_at.custom_minimum_size = (s + Vector2(by)).max(Vector2.ZERO)

func _put_text(l: Label, t: String) -> void:
	if l.text != t:
		l.text = t

func _friend_row() -> Control:
	var row := Control.new()
	var bar_y := friend_face - 8.0     # мордочка выглядывает из-за полоски
	row.custom_minimum_size = Vector2(friend_bar.x, bar_y + friend_bar.y + (friend_xp_tall + 1.0 if friend_xp_tall > 0 else 0.0))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_meta("st", ["", 1.0, 1.0, false, -1.0])
	row.set_meta("ask", [-1.0, false, false, "", true, 0])
	row.add_child(_friend_ring(row))
	var face := TextureRect.new()
	face.name = "Face"
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.position = Vector2(4, 0)
	face.size = Vector2(friend_face, friend_face)
	row.add_child(face)
	row.add_child(_friend_rest(row))
	var a := _bar_label(friend_name_font)
	a.name = "Name"
	a.set_anchors_preset(Control.PRESET_TOP_LEFT)
	a.position = Vector2(friend_face + 10.0, 2)
	a.size = Vector2(friend_bar.x - friend_face - 10.0 - 48.0 * _fr_k, bar_y - 3.0)
	a.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	a.clip_text = true
	a.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(a)
	var lv := _bar_label(friend_font)
	lv.name = "Lvl"
	lv.set_anchors_preset(Control.PRESET_TOP_LEFT)
	lv.position = Vector2(friend_bar.x - 80.0 * _fr_k, 2)
	lv.size = Vector2(59.0 * _fr_k, bar_y - 4.0)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lv.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	lv.modulate = friend_xp.lightened(0.35)
	row.add_child(lv)
	var el := TextureRect.new()
	el.name = "El"
	el.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	el.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	el.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	el.mouse_filter = Control.MOUSE_FILTER_IGNORE
	el.size = Vector2(18, 18) * _fr_k
	el.position = Vector2(friend_bar.x - 18.0 * _fr_k, bar_y - 2.0 - 18.0 * _fr_k)
	row.add_child(el)
	var bar := Control.new()
	bar.name = "Bar"
	bar.position = Vector2(0, bar_y)
	bar.size = friend_bar
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void:
		var st: Array = row.get_meta("st")
		var s := bar.size
		var r := float(st[1])
		bar.draw_rect(Rect2(Vector2.ZERO, s), Color(0.05, 0.05, 0.07, 0.8))
		if float(st[2]) > r:
			bar.draw_rect(Rect2(s.x * r, 0, s.x * (float(st[2]) - r), s.y), Color(1.0, 0.82, 0.6, 0.9))
		bar.draw_rect(Rect2(0, 0, s.x * r, s.y), friend_tired if bool(st[3]) else friend_fill)
		if bar_outline:
			bar.draw_rect(Rect2(Vector2(0.5, 0.5), s - Vector2.ONE), Color(1, 1, 1, 0.8), false, 1.0)
		if float(st[4]) >= 0.0 and friend_xp_tall > 0:
			bar.draw_rect(Rect2(0, s.y + 1.0, s.x, friend_xp_tall), Color(0.05, 0.05, 0.07, 0.8))
			bar.draw_rect(Rect2(0, s.y + 1.0, s.x * float(st[4]), friend_xp_tall), friend_xp))
	row.add_child(bar)
	var b := _bar_label(friend_font)
	b.name = "Num"
	bar.add_child(b)
	return row

# круг за мордочкой: сколько осталось до большого умения
func _friend_ring(row: Control) -> Control:
	var c := Control.new()
	c.name = "Ring"
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = Vector2(4, 0)
	c.size = Vector2(friend_face, friend_face)
	var pick := StyleBoxFlat.new()
	pick.bg_color = Color(friend_ask, 0.16)
	pick.border_color = Color(friend_ask, 0.85)
	pick.set_border_width_all(1)
	pick.set_corner_radius_all(7)
	pick.anti_aliasing = true
	c.draw.connect(func() -> void:
		var a: Array = row.get_meta("ask")
		var mid := c.size * 0.5
		var r := friend_face * 0.5 + 1.0
		if bool(a[1]):      # выбранный друг: рамка вокруг всей строки
			c.draw_style_box(pick, Rect2(Vector2(-10, -4), Vector2(friend_bar.x + 12.0, row.custom_minimum_size.y + 7.0)))
		if float(a[0]) >= 0.0:
			var full := float(a[0]) >= 1.0 and bool(a[4])
			if full:      # готов: мягкий свет вокруг портрета
				for i in 3:
					c.draw_arc(mid, r + 1.5 + i * 1.6, 0.0, TAU, 40, Color(friend_ask, 0.3 - i * 0.09), 2.2, true)
			c.draw_circle(mid, r, Color(0.05, 0.05, 0.07, 0.35))
			c.draw_arc(mid, r, 0.0, TAU, 40, Color(1, 1, 1, 0.16), 2.0, true)
			c.draw_arc(mid, r, -PI * 0.5, -PI * 0.5 + TAU * float(a[0]), 40, friend_ask if full else Color(friend_ask, 0.6), 2.5 if full else 2.0, true)
		if bool(a[1]):
			var at := Vector2(friend_bar.x - 1.0 + 12.0, friend_face * 0.5)
			c.draw_circle(at, 10.0, Color(0.05, 0.05, 0.07, 0.6))
			c.draw_arc(at, 10.0, 0.0, TAU, 28, Color(1, 1, 1, 0.75), 1.2, true)
			var px := friend_font
			var w := _bar_font().get_string_size(String(a[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			c.draw_string(_bar_font(), at + Vector2(-w * 0.5, px * 0.36), String(a[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
		if bool(a[2]):
			var pts := PackedVector2Array()
			for i in 8:
				pts.append(Vector2(friend_face - 5.0, 7.0) + Vector2.from_angle(i * TAU / 8.0) * (7.0 if i % 2 == 0 else 2.4))
			c.draw_colored_polygon(pts, friend_xp.lightened(0.3)))
	return c

# тень поверх мордочки, пока друг отдыхает: уходит по кругу
func _friend_rest(row: Control) -> Control:
	var c := Control.new()
	c.name = "Rest"
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = Vector2(4, 0)
	c.size = Vector2(friend_face, friend_face)
	c.draw.connect(func() -> void:
		var a: Array = row.get_meta("ask")
		var k := float(a[0])
		if k < 0.0 or k >= 1.0:
			return
		var mid := c.size * 0.5
		var r := friend_face * 0.5
		var pts := PackedVector2Array([mid])
		var n := maxi(2, ceili(40.0 * (1.0 - k)))
		for i in n + 1:
			pts.append(mid + Vector2.from_angle(-PI * 0.5 + TAU * lerpf(k, 1.0, float(i) / n)) * r)
		if 1.0 - k > 0.004:
			c.draw_colored_polygon(pts, Color(0.04, 0.05, 0.09, 0.66)))
	return c

# отдохнул: от портрета расходится светлое кольцо
func _friend_ready(row: Control) -> void:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = Vector2(4, 0) + Vector2.ONE * friend_face * 0.5
	c.draw.connect(func() -> void: c.draw_arc(Vector2.ZERO, friend_face * 0.5 + 2.0, 0.0, TAU, 40, friend_ask, 2.5, true))
	row.add_child(c)
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "scale", Vector2.ONE * 1.7, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(c, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(c.queue_free)

# позвали, а он не может: портрет качает головой
func _friend_deny(row: Control) -> void:
	for nm: String in ["Face", "Rest"]:
		var c := row.get_node(nm) as Control
		var tw := c.create_tween()
		for x: float in [5.0, -5.0, 3.0, 0.0]:
			tw.tween_property(c, "position:x", 4.0 + x, 0.05)

## где кончается всё, что под полосками героя
func bars_end() -> float:
	return %Bars.position.y + %Bars.get_combined_minimum_size().y + (10.0 if light.on() else 0.0) if %Bars.visible else 0.0

## Потеря здоровья видна сразу: полоска вспыхивает, а потерянный кусок светится и стекает (hp_flash — включить)
var hp_flash := true
var _hp_was := -1.0
var _hp_ghost := 0.0   # докуда доходила полоска, доля
var _hp_hold := 0.0
var _hp_k := 0.0       # вспышка 1 → 0
var _hp_cv: Control = null
func _hp_lost(hp: float, max_hp: float) -> void:
	var r := hp / maxf(1.0, max_hp)
	if _hp_was >= 0.0 and r < _hp_was - 0.002 and hp_flash:
		_hp_ghost = maxf(_hp_ghost, _hp_was)
		_hp_hold = 0.5
		_hp_k = 1.0
	_hp_was = r

func _hp_ghost_tick(delta: float) -> void:
	if _hp_k <= 0.0 and _hp_ghost <= _hp_was:
		return
	if _hp_cv == null:
		_hp_cv = Control.new()
		_hp_cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		_hp_cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hp_cv.draw.connect(func() -> void:
			var s := _hp_cv.size
			if _hp_ghost > _hp_was:
				_hp_cv.draw_rect(Rect2(s.x * _hp_was, 0, s.x * (_hp_ghost - _hp_was), s.y), Color(1.0, 0.82, 0.6, 0.9))
			_hp_cv.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, 0.45 * _hp_k)))
		%Health.add_child(_hp_cv)
	_hp_k = maxf(0.0, _hp_k - delta * 3.0)
	_hp_hold -= delta
	if _hp_hold <= 0.0:
		_hp_ghost = maxf(_hp_was, _hp_ghost - delta * 0.6)
	_hp_cv.queue_redraw()

func set_info(text: String) -> void:
	%Info.text = text
	%Info.visible = text != ""

func set_weapon(text: String, col: Color, blocking: bool) -> void:
	%Weapon.text = text
	%Weapon.add_theme_color_override("font_color", col)
	%Block.visible = blocking

func set_interact(text: String) -> void:
	%Interact.text = text
	%Interact.visible = text != ""

## ЛОГ слева внизу (узел %Log, VBoxContainer): видно log_lines строк, новая — снизу.
## Чем выше строка, тем прозрачнее; самая верхняя исчезает, когда приходит новая.
## Новая строка показывает и прежние: гаснут все вместе через log_time секунд после последней (0 — не гаснут).
## Шрифт/цвет — тема, вариант SmallLabel.
var log_lines := 5
var log_time := 12.0
var log_wrap := 2   ## на сколько строк экрана переносится длинное сообщение
## подложка строки лога (альфа 0 — без подложки)
var log_bg := Color(0, 0, 0, 0)
var _log_quiet := 0.0   # сколько секунд нет новых сообщений

## Вместо журнала — подсказка справа внизу (scripts/ui/hint_box.gd); всё сказанное остаётся в полном журнале на Y
const HintBox := preload("res://scripts/ui/hint_box.gd")
var hint_on := false
var hints: HintBox = null
func hint(text: String, col := Color.WHITE, key := "", at_least := 0.0) -> void:
	if hints == null:
		hints = HintBox.new()
		add_child(hints)
	hints.say(text, col, key, at_least)

func set_hints(on: bool, secs: float, most: int, dark: float) -> void:
	if on and not hint_on:
		for c in %Log.get_children():
			c.queue_free()
	hint_on = on
	if hints != null:
		hints.secs = secs
		hints.most = most
		hints.dark = dark
		if not on:
			hints.wipe()
	elif on:
		hints = HintBox.new()
		add_child(hints)
		set_hints(on, secs, most, dark)

# quiet — только в журнал
func add_log(text: String, col := Color.WHITE, merge_key := "", quiet := false) -> void:
	if hint_on:
		_remember(text, col, merge_key)
		if not quiet:
			hint(text, col, merge_key)
		return
	var box := get_node_or_null("%Log") as VBoxContainer
	if box == null:
		return
	# merge_key: строка с тем же ключом, если она последняя, заменяется (золото не спамит лог)
	if merge_key != "" and box.get_child_count() > 0:
		var last := box.get_child(box.get_child_count() - 1) as Label
		if last != null and String(last.get_meta("mk", "")) == merge_key:
			last.text = text
			last.add_theme_color_override("font_color", col)
			_log_quiet = 0.0
			_log_fade()
			return
	_remember(text, col, merge_key)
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
		# длинная строка не залезает под хотбар: переносится, а что не вошло — в логе по Y
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if log_wrap > 1 else TextServer.AUTOWRAP_OFF
		l.max_lines_visible = log_wrap
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.custom_minimum_size.x = 1.0
		box.add_child(l)
	while box.get_child_count() > log_lines:
		var old := box.get_child(0)
		box.remove_child(old)
		old.queue_free()
	_log_quiet = 0.0
	_log_fade()

## последние n сообщений: [[строка, цвет]…]
func recent(n: int) -> Array:
	return _log_hist.slice(maxi(0, _log_hist.size() - n))

func _remember(text: String, col: Color, key: String) -> void:
	if key != "" and not _log_hist.is_empty() and String(_log_hist[-1][2]) == key:   # «Золото: +5» выросло до «+8» — строка одна
		_log_hist[-1] = [text, col, key]
		if log_full_open() and _log_full_box.get_child_count() > 1:
			(_log_full_box.get_child(-1) as Label).text = text
		return
	for line in text.split("\n", false):
		_log_hist.append([line, col, key])
		if _log_hist.size() > log_history:
			_log_hist.pop_front()
		if log_full_open():
			_log_full_add(line, col)

# ключ последней строки: в неё ещё можно дописать (merge_key), пока под ней не появилась новая
func log_last_key() -> String:
	if hint_on:
		return hints.last_key() if hints != null else ""
	var box := get_node_or_null("%Log") as VBoxContainer
	return String(box.get_child(-1).get_meta("mk", "")) if box != null and box.get_child_count() > 0 else ""

## ВЕСЬ ЛОГ (клавиша Y): окно на месте лога, выше; колесо мыши над ним листает назад. Хранится log_history строк.
@export_range(20, 1000, 10) var log_history := 300
@export_range(0.2, 0.9, 0.05) var log_full_height := 0.5   ## высота окна — доля экрана
var _log_hist: Array = []
var _log_full: PanelContainer = null
var _log_full_box: VBoxContainer = null

func log_full_open() -> bool:
	return _log_full != null and _log_full.visible

func toggle_log_full() -> bool:
	if _log_full == null:
		_log_full = PanelContainer.new()
		_log_full.name = "LogFull"
		_log_full.visible = false
		_log_full.mouse_filter = Control.MOUSE_FILTER_STOP
		var sc := ScrollContainer.new()
		sc.name = "Scroll"
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_log_full.add_child(sc)
		_log_full_box = VBoxContainer.new()
		_log_full_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_log_full_box.add_theme_constant_override("separation", 2)
		sc.add_child(_log_full_box)
		var t := Label.new()
		t.theme_type_variation = &"SmallLabel"
		t.text = "Лог  ·  колесо мыши — листать  ·  Y — закрыть"
		t.modulate = Color(1, 1, 1, 0.6)
		_log_full_box.add_child(t)
		add_child(_log_full)
	var lg := get_node_or_null("%Log") as Control
	_log_full.visible = not _log_full.visible
	if _log_full.visible:
		while _log_full_box.get_child_count() > 1:
			var c := _log_full_box.get_child(1)
			_log_full_box.remove_child(c)
			c.queue_free()
		for e: Array in _log_hist:
			_log_full_add(String(e[0]), e[1])
		_log_low = true
		_log_still = 4
		_log_full_put()
	if lg != null:
		lg.visible = not _log_full.visible
	return _log_full.visible

# Окно лога встаёт в свободное место левого столбца: ни на полоски с друзьями, ни на слова состояния («Мокнешь»), ни на нижний ряд
# и карту, куда бы их ни сдвинули («★ Вид меню и окон»). Каждый кадр: слова появляются и уходят, пока оно открыто
var log_notes := 0.0    # высота строк «+10 HP» под полосками (13_hud.gd)
var _log_low := true    # лог пролистан до конца
var _log_max := 0.0
var _log_still := 0     # столько кадров окно ещё перекладывается
func _log_full_put() -> void:
	var lg := get_node_or_null("%Log") as Control
	var r := lg.get_global_rect() if lg != null else Rect2(18, size.y - 150, 480, 134)
	var x := r.position.x - 6.0
	var w := r.size.x + 12.0   # ширина — как у лога (он уже обходит хотбар)
	var busy: Array[Rect2] = [_log_hot, light.map_at]
	var bars := %Bars as Control
	busy.append(Rect2(bars.global_position, bars.get_combined_minimum_size() + Vector2(0, log_notes)).grow(14.0))   # с плашкой и строками «+10 HP» под ними
	if _nbox != null and _nbox.modulate.a > 0.01:
		var nh := _nbox.get_combined_minimum_size()
		busy.append(Rect2(_nbox.global_position.x, _nbox.get_global_rect().end.y - nh.y, nh.x, nh.y))
	if _states != null and _states.visible and _states.modulate.a > 0.01:
		busy.append(_states.get_global_rect())
	busy = busy.filter(func(b: Rect2) -> bool: return b.size.x > 0.0 and b.size.y > 0.0 and b.position.x < x + w and b.end.x > x)
	busy.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.y < b.position.y)
	busy.append(Rect2(x, size.y, w, 1.0))
	# самый высокий просвет между ними
	var y := 0.0
	var gap := Vector2(0, 0)   # верх и низ
	for b in busy:
		if b.position.y - y > gap.y - gap.x:
			gap = Vector2(y, b.position.y)
		y = maxf(y, b.end.y)
	var h := minf(size.y * log_full_height, gap.y - gap.x - 20.0)
	var sc := _log_full.get_node("Scroll") as ScrollContainer
	var bar := sc.get_v_scroll_bar()
	if bar.max_value != _log_max:   # пришла новая строка или окно переложилось
		_log_max = bar.max_value
		_log_still = maxi(_log_still, 2)
	if _log_still > 0:
		_log_still -= 1
		if _log_low:   # видны последние строки — они и остаются видны
			sc.scroll_vertical = int(bar.max_value)
	else:
		_log_low = bar.value >= bar.max_value - bar.page - 2.0
	var sb := _log_full.get_theme_stylebox("panel")
	var need := maxf(20.0, h - (sb.get_minimum_size().y if sb != null else 0.0))
	if not is_equal_approx(sc.custom_minimum_size.y, need):
		sc.custom_minimum_size = Vector2(0, need)
		_log_still = 4
	_log_full.size = Vector2(w, 0)
	_log_full.global_position = Vector2(x, gap.y - 10.0 - h)

func _log_full_add(line: String, col: Color) -> void:
	var l := Label.new()
	l.theme_type_variation = &"SmallLabel"
	l.text = line
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	_log_full_box.add_child(l)

## лог не залезает под хотбар: правый край — левее хотбара; если места мало — лог поднимается над ним.
## wall — левый край открытого окна, правее лог не идёт
var _log_r0 := -1.0
var _log_b0 := 0.0
var _log_h0 := 0.0
var _log_at := 0.0        # низ лога, пока слов состояния под ним нет
var _log_hot := Rect2()   # нижний ряд: раскрытый лог его обходит
func log_avoid(hot: Rect2, wall := INF) -> void:
	var lg := get_node_or_null("%Log") as Control
	_log_hot = hot
	if lg == null:
		return
	if _log_r0 < 0.0:
		_log_r0 = lg.offset_right
		_log_b0 = lg.offset_bottom
		_log_h0 = lg.offset_bottom - lg.offset_top
	if hot.size.x <= 0.0:
		lg.offset_right = _log_r0
		_log_at = _log_b0
		_needs_put()
		return
	var room := hot.position.x - 16.0 - lg.offset_left
	if room >= 260.0:
		lg.offset_right = minf(_log_r0, lg.offset_left + room)
		lg.offset_bottom = _log_b0
	else:
		lg.offset_right = _log_r0
		lg.offset_bottom = minf(_log_b0, hot.position.y - size.y - 8.0)
	lg.offset_right = minf(lg.offset_right, maxf(lg.offset_left + 220.0, wall - 12.0))
	_log_at = lg.offset_bottom
	_needs_put()

func clear_log() -> void:
	if hints != null:
		hints.wipe()
	var box := get_node_or_null("%Log") as VBoxContainer
	if box == null:
		return
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()

func _log_fade() -> void:
	var box := get_node_or_null("%Log") as VBoxContainer
	if box == null:
		return
	var n := box.get_child_count()
	var k := clampf((log_time - _log_quiet) / 2.0, 0.0, 1.0) if log_time > 0.0 else 1.0   # последние две секунды — гаснут
	for i in n:
		var from_bottom := n - 1 - i
		var a := (1.0 - float(from_bottom) / float(maxi(1, log_lines)) * 0.4) * k   # снизу 1.0, сверху ~0.7
		var l := box.get_child(i) as Control
		if from_bottom > 0 and box.position.y + l.position.y < log_ceil:
			a = 0.0   # выше — плашки оповещений: старые строки уступают им место
		l.modulate.a = a

## ниже этой высоты начинается место журнала: выше — плашки оповещений (0 — их нет)
var log_ceil := 0.0
# слова состояния — в самом левом нижнем углу, лог стоит над ними. Экран узкий и нижний ряд доходит до угла — слова над ним
func _needs_put() -> void:
	var h := 0.0
	if _nbox != null and _nbox.modulate.a > 0.01:
		var ms := _nbox.get_combined_minimum_size()
		var low := size.y - 16.0
		if _log_hot.size.x > 0.0 and Rect2(_nbox.offset_left, low - ms.y, ms.x + 12.0, ms.y).intersects(_log_hot):
			low = _log_hot.position.y - 12.0
		_nbox.offset_bottom = low - size.y
		_nbox.offset_top = low - size.y - ms.y
		h = size.y - 16.0 - low + ms.y + 8.0
	var lg := get_node_or_null("%Log") as Control
	if lg != null and _log_r0 >= 0.0:   # строки прежнего лога (hint_on выключен)
		lg.offset_bottom = minf(_log_at, _log_b0 - h)
		lg.offset_top = lg.offset_bottom - _log_h0

func _process(delta: float) -> void:
	_hp_ghost_tick(delta)
	_needs_put()
	if log_full_open():
		_log_full_put()
	if log_time <= 0.0 or _log_quiet > log_time:
		return
	_log_quiet += delta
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

## Список заданий справа под картой: «Задания», тонкая полоса, затем разделы — заголовок (глава цепочки, «Охота»…)
## и пункты под ним. sections — [{title, lines: [{text, state}]}]; state: 0 сделано, 1 текущий шаг, 2 впереди, 3 обычный, 4 готово
@export var quest_done_color := Color(1.0, 0.84, 0.3)   ## готовое задание (пора сдавать) в списке справа
var QUEST_COLS := [Color(0.62, 0.62, 0.6, 0.8), Color(1.0, 0.97, 0.88), Color(0.75, 0.73, 0.7, 0.55), Color(0.9, 0.88, 0.82), Color(0.7, 1.0, 0.7)]
var _qbox: VBoxContainer = null
func set_quest_list(sections: Array) -> void:
	var old := get_node_or_null("%Quests")
	if old != null:
		old.visible = false
	if _qbox == null:
		_qbox = VBoxContainer.new()
		_qbox.name = "QuestList"
		_qbox.anchor_left = 1.0
		_qbox.anchor_right = 1.0
		_qbox.offset_left = -430.0
		_qbox.offset_right = -16.0
		_qbox.offset_top = 196.0
		_qbox.add_theme_constant_override("separation", 0)
		_qbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_qbox)
	for c in _qbox.get_children():
		c.queue_free()
	_qbox.visible = not sections.is_empty()
	if sections.is_empty():
		return
	_qbox.add_child(_ql("Задания", Color(1, 1, 1), "", 0))
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.55)
	line.custom_minimum_size = Vector2(220, 1)
	line.size_flags_horizontal = Control.SIZE_SHRINK_END
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_qbox.add_child(line)
	var shade := ColorRect.new()   # тень под полосой — видна и на белых облаках
	shade.color = Color(0, 0, 0, 0.45)
	shade.custom_minimum_size = Vector2(220, 1)
	shade.size_flags_horizontal = Control.SIZE_SHRINK_END
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_qbox.add_child(shade)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 4)
	_qbox.add_child(sp)
	for si in sections.size():
		var sec: Dictionary = sections[si]
		if si > 0:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(0, 6)
			_qbox.add_child(gap)
		_qbox.add_child(_ql(String(sec.get("title", "")), Color(1.0, 0.9, 0.65), "bold", 0))
		for l: Dictionary in sec.get("lines", []):
			var st := int(l.get("state", 3))
			var t := String(l.get("text", ""))
			if st == 0:
				t = "✓ " + t
			_qbox.add_child(_ql(t, quest_done_color if st == 4 else QUEST_COLS[clampi(st, 0, 4)], "small", st))

## Мысль героя или значок справа под картой (config/guide.tres, 13e_guide.gd): text тает по a, pic — картинка без слов.
## top — где кончается карта; есть список заданий — встают под ним
var _gbox: HBoxContainer = null
func set_guide(d: GuideDef, text: String, a: float, pic: Texture2D, top: float) -> void:
	if _gbox == null:
		if text == "" and pic == null:
			return
		_gbox = HBoxContainer.new()
		_gbox.name = "Guide"
		_gbox.alignment = BoxContainer.ALIGNMENT_END
		_gbox.add_theme_constant_override("separation", 10)
		_gbox.anchor_left = 1.0
		_gbox.anchor_right = 1.0
		_gbox.offset_right = -20.0
		_gbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := _ql("", Color.WHITE, "small", 1)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))   # читается и на листве, и на облаках
		l.add_theme_constant_override("outline_size", 4)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_gbox.add_child(l)
		var t := TextureRect.new()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.size_flags_horizontal = Control.SIZE_SHRINK_END
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.modulate.a = 0.0
		_gbox.add_child(t)
		add_child(_gbox)
	var word := _gbox.get_child(0) as Label
	var img := _gbox.get_child(1) as TextureRect
	# старый значок сперва гаснет, потом проступает новый
	img.modulate.a = move_toward(img.modulate.a, d.icon_alpha if pic != null and img.texture == pic else 0.0, get_process_delta_time() * 0.6)
	if img.texture != pic and (img.modulate.a <= 0.0 or img.texture == null):
		img.texture = pic
		if pic != null:
			img.texture_filter = IconVox.filter(pic)
	_gbox.visible = top > 0.0 and (text != "" or img.texture != null)
	if not _gbox.visible:
		return
	_gbox.offset_left = -20.0 - d.width
	_gbox.offset_top = maxf(top, _qbox.position.y + _qbox.get_combined_minimum_size().y + 10.0 if _qbox != null and _qbox.visible else 0.0)
	img.visible = img.texture != null
	img.custom_minimum_size = Vector2.ONE * d.icon_size
	word.visible = text != ""
	word.text = text
	word.modulate.a = a
	if word.get_theme_font_size("font_size") != d.size:
		word.add_theme_font_size_override("font_size", d.size)
	if word.get_theme_color("font_color") != d.color:
		word.add_theme_color_override("font_color", d.color)

func _ql(text: String, col: Color, kind: String, st: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	if kind == "small":
		l.theme_type_variation = &"SmallLabel"
		if st == 0 or st == 2:
			l.add_theme_font_size_override("font_size", int(get_theme_font_size("font_size", &"SmallLabel") * 0.9))
	elif kind == "bold":
		var f := load("res://scenes/ui/fonts/CormorantGaramond-Bold.ttf") as Font
		if f != null:
			l.add_theme_font_override("font", f)
	return l

## Усталость и холод — тихая строка слева внизу над логом: [{text, hint, frac 0..1, col, mid — frac от середины −1..1, line — рисовать ли полоску}]; пусто — плавно исчезает
const NeedLine := preload("res://scripts/ui/need_line.gd")
const StateBars := preload("res://scripts/ui/state_bars.gd")
var _states: StateBars = null
## полоски без слов (scripts/ui/state_bars.gd); mode < 0 — не показывать
func set_states(list: Array, mode: int) -> void:
	if _states == null:
		if mode < 0:
			return
		_states = StateBars.new()
		add_child(_states)
	_states.mode = mode
	_states.put(list if mode >= 0 else [])

var _nbox: VBoxContainer = null
var _ntw: Tween = null
func set_needs(items: Array) -> void:
	if _nbox == null:
		_nbox = VBoxContainer.new()
		_nbox.name = "Needs"
		_nbox.anchor_top = 1.0
		_nbox.anchor_bottom = 1.0
		_nbox.offset_left = 18.0
		_nbox.offset_right = 360.0
		_nbox.offset_top = -16.0
		_nbox.offset_bottom = -16.0
		_nbox.alignment = BoxContainer.ALIGNMENT_END
		_nbox.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_nbox.add_theme_constant_override("separation", 4)
		_nbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nbox.modulate.a = 0.0
		add_child(_nbox)
	if _ntw != null:
		_ntw.kill()
	_ntw = create_tween()
	if items.is_empty():
		_ntw.tween_property(_nbox, "modulate:a", 0.0, 1.2)
		return
	for c in _nbox.get_children():
		c.queue_free()
	for it: Dictionary in items:
		var col: Color = it.get("col", Color.WHITE)
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 1)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := Label.new()
		l.text = String(it.get("text", ""))
		l.theme_type_variation = &"SmallLabel"
		l.add_theme_color_override("font_color", col)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l)
		if bool(it.get("line", true)):
			var bar := NeedLine.new()
			bar.put(float(it.get("frac", 1.0)), bool(it.get("mid", false)))
			row.add_child(bar)
		_nbox.add_child(row)
	_ntw.tween_property(_nbox, "modulate:a", 1.0, 0.8)

## Время, погода, биом и место — одна строка вверху экрана (узел создаётся сам). Пустые части пропускаются.
## side: 0 — по центру, 1 — слева от мини-карты шириной map_w. Полоска босса при строке по центру съезжает ниже
## Градусы среди частей строки: word — та самая часть, way — стрелка (−1 холодает, 1 теплеет), bad — во вред, цифра цветная. Звать перед set_place
var _air_way := 0
var _air_word := ""
func set_air(word: String, way: int, bad: bool) -> void:
	_air_word = word
	_air_way = way
	light.air = word
	light.air_way = way
	light.air_bad = bad

var _pl: Label = null
var _boss_top := -1.0
func set_place(parts: Array[String], side: int, map_w: float, px: int, col: Color) -> void:
	if _boss_top < 0.0:
		_boss_top = %Boss.offset_top
	light.place_on = light.on() and side == 0
	if light.place_on:   # в светлом виде строку рисует hud_light.gd: место крупно, время и погода под ним
		light.parts = parts
		light.place_px = px
		light.alarm = col.r - col.b > 0.4
		if _pl != null:
			_pl.visible = false
		%Boss.offset_bottom += _boss_top + place_height() - %Boss.offset_top
		%Boss.offset_top = _boss_top + place_height()
		return
	var text := ""
	for p in parts:
		if p != "":
			text += ("   ·   " if text != "" else "") + p + (["↓", "", "↑"][_air_way + 1] if p == _air_word else "")
	if _pl == null:
		if text == "":
			return
		_pl = Label.new()
		_pl.name = "Place"
		_pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pl.anchor_right = 1.0
		_pl.offset_top = 10.0
		var f := load("res://scenes/ui/fonts/CormorantGaramond-Bold.ttf") as Font
		if f != null and get_theme_default_font() != ThemeDB.fallback_font:
			_pl.add_theme_font_override("font", f)
		_pl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		_pl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.35))
		_pl.add_theme_constant_override("outline_size", 4)
		add_child(_pl)
	if _pl.text != text:
		_pl.text = text
	_pl.visible = text != ""
	if not _pl.has_theme_font_size_override("font_size") or _pl.get_theme_font_size("font_size") != px:
		_pl.add_theme_font_size_override("font_size", px)
	if _pl.get_theme_color("font_color") != col:
		_pl.add_theme_color_override("font_color", col)
	_pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if side == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	_pl.offset_right = 0.0 if side == 0 else -map_w - 34.0
	var down := place_height()
	%Boss.offset_bottom += _boss_top + down - %Boss.offset_top
	%Boss.offset_top = _boss_top + down

## сколько места сверху по центру заняла строка (0 — её там нет)
func place_height() -> float:
	if light.place_on:
		return light.place_height()
	return _pl.get_minimum_size().y if _pl != null and _pl.visible and _pl.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else 0.0

## Название земли (scripts/ui/land_title.gd)
const LandTitle := preload("res://scripts/ui/land_title.gd")
var _land: LandTitle = null
func land_title(title: String, col: Color, px: int, secs: float, high: float) -> void:
	if _land == null:
		_land = LandTitle.new()
		add_child(_land)
	_land.put(title, col, px, secs, high)

func land_leave() -> bool:
	return _land != null and _land.leave()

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
	%Effects.visible = t != ""

func set_play_visible(on: bool) -> void:
	%Bars.visible = on
	%Crosshair.visible = on
	%Bottom.visible = on
	if _pl != null and not on:
		_pl.visible = false
	light.visible = on
	if not on:
		light.place_on = false
	if _land != null:
		_land.modulate.a = 1.0 if on else 0.0
	var lg := get_node_or_null("%Log")
	if lg != null:
		lg.visible = on and not log_full_open()
	if not on and log_full_open():
		_log_full.hide()
	if hints != null:
		hints.visible = on and hint_on
	if _states != null:
		_states.modulate.a = 1.0 if on else 0.0
	if not on:
		%Interact.visible = false
		%Boss.visible = false

## портрет героя в рамке слева вверху (как в старых данжн-кроулерах); узел %Portrait в hud.tscn
func set_portrait(tex: Texture2D) -> void:
	var pr := get_node_or_null("%Portrait") as TextureRect
	if pr != null:
		pr.texture = tex

## портрет героя есть или нет (game_config hero_portrait); без него полоски стоят на его месте, у края экрана
var _bars_x := -1.0
func show_portrait(on: bool) -> void:
	var box := $PortraitBox as Control
	var bars := %Bars as Control
	if _bars_x < 0.0:
		_bars_x = bars.position.x
	if box.visible == on:
		return
	box.visible = on
	($PortraitBack as CanvasItem).visible = on   # нет стекла — незачем копировать экран под ним
	bars.position.x = (_bars_x if on else box.position.x) + float((bars.get_meta("look_by", Vector2i.ZERO) as Vector2i).x)
