class_name RockView
extends GroundPreview
# Превью страницы «★ Камни» (lab_rocks.gd): три камня одной породы на земле своего биома, рядом герой для масштаба.
# Лепит их та же функция, что и в мире (_rock_mesh), поэтому видно ровно то, что будет лежать в траве.

const MANY := 3

var rock := RockDef.new()      # порода вместе с несохранёнными правками
var _stones: Array[MeshInstance3D] = []
var _wide: Array[float] = []
var _rock_sig := ""
var _make := -1.0               # через сколько секунд перелепить (−1 — не нужно)
var _first := 1

func _init() -> void:
	far_max = 60.0
	grassy = false      # в высокой траве форму камня не видно

func _views(h: HBoxContainer) -> void:
	h.add_child(ui._button("Целиком", func() -> void: _fit()))
	h.add_child(ui._button("Вблизи", func() -> void: look(maxf(2.2, _size() * 1.1), 0.25)))
	var o: Button = ui._button("Другие такие же", func() -> void:
		_first += MANY
		_make = 0.0)
	o.tooltip_text = "Те же настройки, но камни чуть иные: в мире они все немного разные"
	h.add_child(o)
	h.add_child(ui._button("Трава", func() -> void:
		grassy = not grassy
		_dirty = true))

func show_rock(v: Dictionary, who: String) -> void:
	for nm: String in v:
		rock.set(nm, v[nm])
	var f := who + str(v)
	if f != _rock_sig:
		if _rock_sig.get_slice("|", 0) != who:
			_wide.clear()
		_rock_sig = f
		_make = 0.15
	_dirty = true

func _size() -> float:
	return rock.size.y * maxf(1.0, rock.height_ratio.y) * (1.0 + rock.piece_spread * float(rock.pieces.y > 1))

func _fit() -> void:
	look(clampf(_size() * 2.6 + 1.5, 3.5, 60.0), 0.28)

func _process(dt: float) -> void:
	if _make >= 0.0 and is_visible_in_tree() and _bio != null:
		_make -= dt
		if _make < 0.0:
			_remake()
	super(dt)

func _remake() -> void:
	var fresh := _wide.is_empty()
	_wide.clear()
	var many := 0
	for i in MANY:
		if _stones.size() <= i:
			_stones.append(MeshInstance3D.new())
			_vp.add_child(_stones[i])
		var m: ArrayMesh = g._rock_mesh(rock, "view#%d" % (_first + i), _bio)
		_stones[i].mesh = m
		_wide.append(maxf(m.get_aabb().size.x, m.get_aabb().size.z) if m != null else 1.0)
		if m != null:
			many += m.get_faces().size() / 3
	_tell.text = "Тяни — крутить, колесо или два пальца — ближе и дальше. Три камня одной породы: %d треугольников." % many
	if fresh:
		_fit()
	_dirty = true

func _hero_at() -> Vector2:
	return Vector2(SIDE, SIDE) * 0.5 + Vector2(0.0, (_wide[0] if not _wide.is_empty() else 2.0) * 0.5 + 0.9)

func _look_at() -> Vector3:
	var m := Vector2(SIDE, SIDE) * 0.5
	return Vector3(m.x, _h(m) + maxf(0.4, rock.size.y * rock.height_ratio.y * 0.4), m.y)

func _redraw() -> void:
	super()
	if _hm.is_empty():
		return
	_sun.directional_shadow_max_distance = maxf(60.0, _dist * 2.0)
	for i in mini(_stones.size(), _wide.size()):
		var at := Vector2(SIDE, SIDE) * 0.5
		if i > 0:
			at.x += (_wide[0] + _wide[i]) * 0.55 * (1.0 if i == 1 else -1.0) + (0.5 if i == 1 else -0.5)
			at.y -= 0.6
		_stones[i].position = Vector3(at.x, _h(at) - 0.05, at.y)
