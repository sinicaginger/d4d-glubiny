extends PanelContainer
## ОКОШКО ВЕЩИ: крутящаяся модель, под ней название и описание. Вид — scenes/ui/item_card.tscn, размер и скорость — config/icons.tres.
## Что показать, решает scripts/dungeon/06b_item_card.gd. Модель — та же, что на иконке, в руках и на земле (icon_body.gd).

const GAP := 6.0        # отступ от окна или ячейки
const DIST := 4.0        # от камеры до вещи
const FIT := 0.98        # какую часть картинки занимает вещь: ближний край из-за перспективы крупнее

var _body: IconBody
var _fine := ""          # чья настоящая модель стоит вместо кубиков («» — кубики)
var _size := Vector3.ZERO
var _lay := false
var _fit := []           # под что подогнана модель сейчас
var _turn := 0.0
var _last := 0

func _ready() -> void:
	hide()

## texture — иконка вещи; worn — строка о том, что надето сейчас (пусто — нет)
func show_item(texture: Texture2D, title: String, color: Color, kind: String, text: String, worn: String) -> void:
	var b := IconVox.body(texture)
	if b != _body or not visible:
		_turn = IconVox.def().turn   # сначала стоит, как на иконке
	_body = b
	if b != null:
		_dress()
		%Pic.texture = %View.get_texture()
		%Pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:   # иконки выключены или картинка плоская
		IconVox.put(%Pic, texture)
	%Title.text = title
	%Title.add_theme_color_override("font_color", color)
	for p: Array in [[%Kind, kind], [%Text, text], [%Worn, worn]]:
		(p[0] as Label).text = p[1]
		(p[0] as Label).visible = p[1] != ""
	_last = Time.get_ticks_usec()
	show()
	_draw_model()

# что стоит в окошке: настоящая модель (icon_fine.gd), пока она читается или её нет — кубики
func _dress() -> void:
	var nm := _body.path if IconFine.on(_body.path) else ""
	var key := "%s|%d" % [nm, _body.get_instance_id()]
	if nm == "" or not IconFine.loaded(nm):
		if _fine != "":
			IconFine.clear(%Model)
			_fine = ""
		%Model.mesh = _body.mesh if nm == "" else null
		_size = _body.size if nm == "" else Vector3.ZERO
		_lay = _body.lay
	elif _fine != key:
		_fine = key
		%Model.mesh = null
		_size = IconFine.fill(%Model, nm, _body.ov)
		_lay = IconFine.lies(nm, _size)

func _process(_delta: float) -> void:
	if not visible:
		if %View.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			%View.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	# своё время: в замедлении и на паузе вещь крутится так же
	var now := Time.get_ticks_usec()
	_turn = fposmod(_turn + IconVox.def().card_spin * minf(float(now - _last) / 1e6, 0.1), 360.0)
	_last = now
	_draw_model()

func _draw_model() -> void:
	var d := IconVox.def()
	custom_minimum_size.x = d.card_width
	%Pic.custom_minimum_size.y = d.card_model
	if _body == null:
		%View.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var inner := Vector2(d.card_width - get_theme_stylebox("panel").get_minimum_size().x, d.card_model)
	# точек столько, сколько занимает на экране: на Retina и в большом окне модель не мыльная
	var px := Vector2i((inner * clampf(get_viewport().get_screen_transform().get_scale().x, 0.5, 3.0)).round())
	if %View.size != px:
		%View.size = px
	%View.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_dress()
	var fit := [_body, _size, inner, d.card_above, d.card_lean]
	if fit != _fit:
		_fit = fit
		_fit_model(inner.x / inner.y, deg_to_rad(d.card_above), d.card_lean)
	%Spin.rotation.y = deg_to_rad(_turn)

# размер такой, чтобы вещь не выходила за картинку ни в одном повороте
func _fit_model(aspect: float, above: float, lean: float) -> void:
	var half := DIST * tan(deg_to_rad(%Cam.fov * 0.5))
	%Cam.look_at_from_position(Vector3(0.0, sin(above), cos(above)) * DIST, Vector3.ZERO)
	%Model.visible = _size != Vector3.ZERO   # сетка ещё собирается
	if not %Model.visible:
		return
	var b := Basis(Vector3.BACK, -deg_to_rad(lean)) if _lay else Basis.IDENTITY
	var side := 0.0
	var up := 0.0
	for x: float in [-0.5, 0.5]:
		for y: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				var p := b * (_size * Vector3(x, y, z))
				var r := Vector2(p.x, p.z).length()
				side = maxf(side, r)
				up = maxf(up, absf(p.y) * cos(above) + r * sin(above))
	%Model.transform = Transform3D(b.scaled(Vector3.ONE * FIT * minf(half * aspect / side, half / up)), Vector3.ZERO)

## встать рядом с ячейкой cell: у края её окна win, чтобы не закрывать соседние вещи; у хотбара (win пустой) — над ячейкой
func place(cell: Rect2, win: Rect2, left_first: bool, top: float, screen: Vector2) -> void:
	reset_size()
	var at := Vector2(cell.get_center().x - size.x * 0.5, cell.position.y - GAP - size.y)
	if win.has_area():
		at.y = cell.get_center().y - size.y * 0.5
		var left := win.position.x - GAP - size.x
		var right := win.end.x + GAP
		var xs := PackedFloat32Array([left, right] if left_first else [right, left])
		xs.append_array([cell.end.x + GAP, cell.position.x - GAP - size.x])
		at.x = xs[-1]
		for x: float in xs:
			if x >= 0.0 and x + size.x <= screen.x:
				at.x = x
				break
	position = at.clamp(Vector2(4.0, top + 4.0), (screen - size - Vector2(4.0, 4.0)).max(Vector2(4.0, top + 4.0))).round()
