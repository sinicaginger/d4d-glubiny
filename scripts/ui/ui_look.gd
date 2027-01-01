class_name UiLook
extends Node
## ВИД МЕНЮ И ОКОН (config/ui_look.tres): переводит готовые тёмные окна в светлые и обратно, на ходу.
## Каждому новому узлу интерфейса даёт материал по месту: главное меню, окно или игровой экран. Сами окна ничего не знают:
## новое окно, собранное из обычных Panel, Label и Button, станет светлым само.
##
## Метки узлов (set_meta), если угадалось не то:
##   look = "menu" | "win" | "hud" | "off"  — чьё это место; "off" — светлый вид сюда не заходит (пульт P, редактор)
##   look_glass = true | false               — буквы лежат на стекле (тёмные) или прямо на мире (белые)
##   look_self = false                       — сам узел не трогать, только то, что внутри

const FILE := "res://config/ui_look.tres"
const GAME_GLASS := preload("res://scenes/ui/glass.tres")
enum {OLD, AIR, GLASS}
## картинки внутри этих тоже перекрашиваются: галочки, стрелки, ползунки
const WHOLE: Array[StringName] = [&"CheckBox", &"CheckButton", &"HSlider", &"VSlider", &"OptionButton", &"SpinBox"]

signal changed          ## поменяли вид или цвета

static var me: UiLook
static var _d: UiLookDef

var _mats := {}         # ключ → ShaderMaterial
var _late: Array = []   # окна, которым осталось дать свечение: рамку ставят уже после add_child
var _sig := 0
var _shape := []
var _t := 0.0

static func def() -> UiLookDef:
	if _d == null:
		_d = load(FILE) as UiLookDef if ResourceLoader.exists(FILE) else UiLookDef.new()
		if _d == null:
			_d = UiLookDef.new()
	return _d

## какой вид у места: OLD, AIR или GLASS. place: "menu", "win", "hud"
static func mode(place: String) -> int:
	var d := def()
	if not d.enabled or me == null:
		return OLD
	return d.menu if place == "menu" else d.hud if place == "hud" else d.windows

func _init() -> void:
	me = self
	name = "UiLook"
	process_mode = Node.PROCESS_MODE_ALWAYS

func _enter_tree() -> void:
	get_tree().node_added.connect(_seen)
	_shape = _shape_now()
	_sig = _sign()

# ───── ЦВЕТА ─────

static func _lit(c: Color) -> Color:
	var b := def().bright
	var o := c.lerp(Color(1, 1, 1, c.a), clampf((b - 1.0) * 2.0, 0.0, 1.0)) if b > 1.0 else Color(c.r * b, c.g * b, c.b * b, c.a)
	return Color(o, c.a)

static func paper() -> Color:
	return _lit(def().paper)

## окна темнее букв: выбран чёрный фон и белые буквы
static func dark() -> bool:
	return def().ink.get_luminance() > def().paper.get_luminance()

## свечение и тонкие линии на стекле: у тёмных окон — светлые, но слабее
static func glow(a: float) -> Color:
	return Color(0.86, 0.92, 1.0, a * 0.4) if dark() else Color(paper(), a)

## буквы этого места
static func ink(place: String) -> Color:
	return def().air_ink if mode(place) == AIR else def().ink

## плашка «молочного стекла» для того, что рисуется само
static func pane(radius := 16.0, solid := -1.0, glow_px := 14.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(paper(), def().hud_solid if solid < 0.0 else solid)
	s.border_color = Color(1, 1, 1, 0.4 if dark() else 0.95)
	s.set_border_width_all(1)
	s.set_corner_radius_all(int(radius))
	s.corner_detail = 12
	s.anti_aliasing_size = 0.8
	s.shadow_color = glow(0.3 * def().glow)
	s.shadow_size = int(glow_px)
	return s

## линия, тающая к концам
static func fade_line(ci: CanvasItem, mid: Vector2, half: float, c: Color, w := 1.5) -> void:
	var z := Color(c, 0.0)
	for k: float in [-1.0, 1.0]:
		var e := mid + Vector2(half * k, 0)
		var h := Vector2(0, w * 0.5)
		ci.draw_polygon(PackedVector2Array([mid - h, e - h, e + h, mid + h]), PackedColorArray([c, z, z, c]))

static func diamond(ci: CanvasItem, at: Vector2, r: float, c: Color, rim := true) -> void:
	for k: float in [2.4, 1.7]:
		ci.draw_colored_polygon(_rhomb(at, r * k), Color(c, 0.16))
	ci.draw_colored_polygon(_rhomb(at, r), c)
	if not rim:
		return
	ci.draw_polyline(_rhomb(at, r) + PackedVector2Array([at + Vector2(0, -r)]), Color(1, 1, 1, 0.85), 1.0, true)

static func _rhomb(at: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])

## тонкая светящаяся линия с ромбиком под названием игры: в «Воздухе», в главном меню и на паузе
static func title_line(t: Label, place: String) -> void:
	var l := Control.new()
	l.set_meta("look_self", false)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.add_child(l)
	me.changed.connect(l.queue_redraw)
	l.draw.connect(func() -> void:
		if mode(place) != AIR or not def().title_line:
			return
		var px := t.get_theme_font_size("font_size")
		var half := t.get_theme_font("font").get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
		var mid := Vector2(l.size.x * 0.5, l.size.y * 0.5 + px * 0.56)
		var c := def().air_ink
		_even_line(l, mid + Vector2(0, 1), half, Color(def().air_shadow, 0.16), 7.0)
		_even_line(l, mid, half, Color(c, 0.2), 5.0)
		_even_line(l, mid, half, c, 2.0)
		diamond(l, mid, 6.0, c))

# линия ровная посередине, тает только у концов
static func _even_line(ci: CanvasItem, mid: Vector2, half: float, c: Color, w: float) -> void:
	var z := Color(c, 0.0)
	var h := Vector2(0, w * 0.5)
	var a := Vector2(half, 0)
	var b := Vector2(half * 0.64, 0)
	ci.draw_rect(Rect2(mid - b - h, b * 2.0 + h * 2.0), c)
	for k: float in [-1.0, 1.0]:
		ci.draw_polygon(PackedVector2Array([mid + b * k - h, mid + a * k - h, mid + a * k + h, mid + b * k + h]), PackedColorArray([c, z, z, c]))

## цвет ромбика: на стекле — из настройки, в «Воздухе» — белый
static func accent(place: String) -> Color:
	return def().air_ink if mode(place) == AIR else def().accent

# kind: "ink", "all", "panel", "flat"
# soft — буквы «Воздуха» внутри окна: фон под ними уже приглушён, густая тень только мылит
func mat(kind: String, air: bool, place: String, soft := false) -> ShaderMaterial:
	var hud := place == "hud"
	var key := "%s%s%s%s" % [kind, "|air" if air else "", "|hud" if hud and kind in ["panel", "flat"] else "", "|soft" if soft else ""]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		var f := {"ink": "light_ink", "all": "light_ink", "panel": "light_glass", "flat": "light_panel"}[kind] as String
		m.shader = load("res://scenes/ui/%s.gdshader" % f)
		m.set_shader_parameter("air", air)
		if kind == "all":
			m.set_shader_parameter("everything", true)
		if soft:
			m.set_shader_parameter("soft", true)
		_mats[key] = m
		_paint(key, m)
	return _mats[key]

func _paint(key: String, m: ShaderMaterial) -> void:
	var d := def()
	m.set_shader_parameter("ink", d.ink)
	m.set_shader_parameter("paper", paper())
	m.set_shader_parameter("gold", d.gold)
	m.set_shader_parameter("air_ink", d.air_ink)
	m.set_shader_parameter("air_shadow", d.air_shadow)
	m.set_shader_parameter("solid", d.hud_solid if key.contains("hud") else d.paper_solid)
	if Game.cfg != null and key.begins_with("panel"):
		m.set_shader_parameter("blur_amount", Game.cfg.ui_blur)

# ───── УЗЛЫ ─────

func _seen(n: Node) -> void:
	if def().enabled and n is CanvasItem:
		_dress(n as CanvasItem)
	elif def().enabled and n is Window:
		_dress_window(n as Window)

# чьё место и лежит ли узел на стекле: [место, на стекле]
func _where(n: Node) -> Array:
	var glass: Variant = null
	var win := false
	var p := n
	while p != null:
		if p.has_meta("look_glass") and glass == null:
			glass = bool(p.get_meta("look_glass"))
		if glass == null and p != n and (p is Panel or p is PanelContainer):
			glass = true
		if p.has_meta("look"):
			return [p.get_meta("look"), glass == true, win]
		if p is PopupMenu or p is ColorPicker or p is SubViewport and p != n:
			return ["off", false, win]
		if p is Window and p.get_parent() != null:
			win = true
		var up := p.get_parent()
		if up == get_tree().root:
			var s := p.get_script() as Script
			if s != null and (s.resource_path.begins_with("res://scripts/editor/") or s.resource_path.contains("level_editor")):
				return ["off", false, win]
		p = up
	return ["win", glass == true, win]

func _ours(m: Material) -> bool:
	return m is ShaderMaterial and _mats.values().has(m)

func _free_mat(c: CanvasItem) -> bool:
	var m := c.material
	return m == null or m == GAME_GLASS or m == Game._no_blur or _ours(m)

func _dress(c: CanvasItem) -> void:
	if not c is Control or not _free_mat(c) or c.get_meta("look_self", true) == false:
		return
	var is_panel := c is Panel or c is PanelContainer
	var kind := ""
	if is_panel:
		kind = "flat" if c.has_meta("no_glass") or c.has_meta("glass_slot") else "panel"
	elif c is ColorRect:
		kind = "veil" if c.name in [&"Dim"] or c.has_meta("glass") else "line"
	elif c is TextureRect or c is TextureButton or c is ColorPickerButton or c is ColorPicker or c is SubViewportContainer:
		return
	elif WHOLE.has(StringName(c.get_class())):
		kind = "all"
	elif c is Label or c is RichTextLabel or c is BaseButton or c is LineEdit or c is TextEdit or c is ItemList or c is TabBar or c is Tree or c is Range or c is Separator:
		kind = "ink"
	elif c.get_class() == "Control" or c.get_script() != null:
		kind = "ink"   # рисует сам
	if kind == "":
		return
	var w := _where(c)
	if w[0] == "off":
		return
	var m := mode(w[0])
	if m == OLD:
		_undress(c)
		return
	if kind == "line":
		if not w[1]:
			return   # сплошные заливки экрана (вспышка, загрузка) остаются какие были
		kind = "ink"
	c.set_meta("look_on", true)
	if kind == "veil":
		c.material = null
		if not c.has_meta("look_c"):
			c.set_meta("look_c", (c as ColorRect).color)
		(c as ColorRect).color = Color(paper(), def().veil) if m == GLASS else Color(def().air_shadow, def().veil * 1.6)
		if Game.cfg != null and Game.cfg.ui_glass and Game.cfg.get("ui_blur_backdrop") == true and Game._glass_on:
			c.material = GAME_GLASS
		return
	if kind == "panel" and (w[0] == "hud" or w[2] or not Game._glass_on or Game.cfg == null or not Game.cfg.ui_glass):
		kind = "flat"   # размытие под игровым экраном каждый кадр — дорого; внутри отдельного окна размывать нечего
	c.material = mat(kind, m == AIR or not is_panel and not w[1], w[0], m == AIR and w[1] and w[0] != "hud" and not is_panel)
	if c is CheckBox or c is CheckButton:
		_pill(c as Button, true)
	if is_panel and (not c.has_meta("no_glass") or w[0] == "hud") and not c.has_meta("glass_slot"):
		if _late.is_empty():
			_shine.call_deferred()
		_late.append(c)

# свечение вокруг окна: тень StyleBox особым цветом, его узнаёт light_panel.gdshader
func _shine() -> void:
	var list := _late
	_late = []
	for v: Variant in list:
		if not is_instance_valid(v) or not (v as Node).is_inside_tree() or not (v as Node).has_meta("look_on"):
			continue
		var c := v as Control
		var sb := c.get_theme_stylebox("panel") as StyleBoxFlat
		if sb == null or sb.shadow_size > 0 and not sb.has_meta("look_glow") or sb.bg_color.a < 0.05:
			continue
		# рамка может быть общей на много окон (и на пульт): свечение — только на своей копии. Плашки игрового экрана
		# (no_glass) держат свою рамку в руках и меняют её каждый кадр, им свечение ставим прямо в неё
		if not (c.has_meta("no_glass") and c.has_theme_stylebox_override("panel")) and not c.has_meta("look_sb"):
			c.set_meta("look_sb", [sb] if c.has_theme_stylebox_override("panel") else [])
			sb = sb.duplicate() as StyleBoxFlat
			c.add_theme_stylebox_override("panel", sb)
		sb.set_meta("look_glow", true)
		sb.shadow_color = Color(1, 0, 1, 0.32 * def().glow)
		sb.shadow_size = 14

static var _pills := {}   # картинки выключателя: включён, выключен

# один выключатель на все окна, и вместо галочек-квадратиков: пилюля с тонкой рамкой, видна и выключенной
func _pill(b: Button, on: bool) -> void:
	if b is CheckBox and (b as CheckBox).button_group != null or b.has_meta("look_pill") == on:
		return
	if _pills.is_empty():
		for k: bool in [true, false]:
			var body := '<path fill="#fff" fill-opacity=".9" fill-rule="evenodd" d="M10 2h18a8 8 0 0 1 0 16H10a8 8 0 0 1 0-16zM28 5a5 5 0 1 0 0 10a5 5 0 0 0 0-10z"/>' if k \
				else '<rect x="2.6" y="2.6" width="32.8" height="14.8" rx="7.4" fill="#fff" fill-opacity=".06" stroke="#fff" stroke-opacity=".6" stroke-width="1.2"/><circle cx="10" cy="10" r="4.4" fill="#fff" fill-opacity=".75"/>'
			var im := Image.new()
			im.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="38" height="20">%s</svg>' % body, 3.0)
			im.generate_mipmaps()
			var t := ImageTexture.create_from_image(im)
			t.set_size_override(Vector2i(38, 20))
			_pills[k] = t
	for nm: String in ["checked", "unchecked", "checked_disabled", "unchecked_disabled"]:
		if on:
			b.add_theme_icon_override(nm, _pills[not nm.begins_with("un")])
		else:
			b.remove_theme_icon_override(nm)
	if on:
		b.set_meta("look_pill", true)
	else:
		b.remove_meta("look_pill")

func _undress(c: CanvasItem) -> void:
	if not c.has_meta("look_on"):
		return
	if c is CheckBox or c is CheckButton:
		_pill(c as Button, false)
	c.remove_meta("look_on")
	c.material = null
	if c.has_meta("look_c"):
		(c as ColorRect).color = c.get_meta("look_c")
		c.remove_meta("look_c")
	if c is Panel or c is PanelContainer:
		if c.has_meta("look_sb"):
			var old: Array = c.get_meta("look_sb")
			c.remove_meta("look_sb")
			if old.is_empty():
				(c as Control).remove_theme_stylebox_override("panel")
			else:
				(c as Control).add_theme_stylebox_override("panel", old[0])
		else:
			var sb := (c as Control).get_theme_stylebox("panel") as StyleBoxFlat
			if sb != null and sb.has_meta("look_glow"):
				sb.remove_meta("look_glow")
				sb.shadow_size = 0
	Game._glass_node(c)

# выпадающие списки и вопросы «точно?» — отдельные окна, шейдер к ним не цепляется: цвета задаём темой
func _dress_window(w: Window) -> void:
	if not w is PopupMenu:
		return
	var at := _where(w.get_parent() if w.get_parent() != null else w)
	if at[0] == "off" or mode(at[0]) == OLD:
		if w.has_meta("look_on"):
			w.remove_meta("look_on")
			w.remove_theme_stylebox_override("panel")
			w.remove_theme_stylebox_override("hover")
			for k: String in ["font_color", "font_hover_color", "font_outline_color"]:
				w.remove_theme_color_override(k)
		return
	w.set_meta("look_on", true)
	var airy := mode(at[0]) == AIR
	var s := pane(8.0, 1.0, 0.0)
	if airy:   # список поверх букв окна: цвет тени «Воздуха», почти плотный
		s.bg_color = Color(def().air_shadow, 0.9)
		s.border_color = Color(def().air_ink, 0.5)
	s.set_content_margin_all(8.0)
	w.add_theme_stylebox_override("panel", s)
	var h := StyleBoxFlat.new()
	h.bg_color = Color(def().accent, 0.25)
	h.set_corner_radius_all(5)
	w.add_theme_stylebox_override("hover", h)
	w.add_theme_color_override("font_color", ink(at[0]))
	w.add_theme_color_override("font_hover_color", ink(at[0]))
	w.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0))

## узел переехал или сменил метки: пересмотреть его и всё внутри
func again(n: Node) -> void:
	if not def().enabled:
		return
	_seen(n)
	for c in n.get_children(true):
		again(c)

# ───── НА ХОДУ ─────

func _shape_now() -> Array:
	var d := def()
	return [d.enabled, d.menu, d.windows, d.hud, Game._glass_on, Game.cfg != null and Game.cfg.ui_glass]

func _sign() -> int:
	var d := def()
	var a := []
	for p: Dictionary in d.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(p["usage"]) & PROPERTY_USAGE_STORAGE:
			a.append(d.get(p["name"]))
	return a.hash()

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.15
	var shape := _shape_now()
	var sg := _sign()
	if shape == _shape and sg == _sig:
		return
	refresh(shape != _shape)

## перечитать настройки; whole — сменился сам вид, обойти все узлы
func refresh(_whole := true) -> void:
	_shape = _shape_now()
	_sig = _sign()
	for k: String in _mats:
		_paint(k, _mats[k])
	_all(get_tree().root)
	changed.emit()

func _all(n: Node) -> void:
	if n is CanvasItem:
		if def().enabled:
			_dress(n as CanvasItem)
		else:
			_undress(n as CanvasItem)
	elif n is PopupMenu:
		_dress_window(n as Window)
	for c in n.get_children(true):
		_all(c)
