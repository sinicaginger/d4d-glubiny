class_name FairyView
extends GroundPreview
# Превью страницы «★ Деревья и кусты» (lab_fairy.gd): растение на земле своего биома, рядом герой для масштаба. Земля, трава, небо
# и солнце — от GroundPreview, то есть ровно те, что в игре. Издалека показывает те же упрощённые сетки, что и игра.

const LOD_M := [32.0, 85.0]      # с каких расстояний сетка попроще
const GROVE := 9                 # сколько растений в «Роще»

var plant := FairyTreeDef.new()  # растение вместе с несохранёнными правками; один объект на всё время: по нему краски узнают своё
var common := FairyLookDef.new()
var _kit: FairyMesh
var _gens: Array[FairyGen] = []
var _made := {}                  # «номер|подробность» → сетка
var _trees: Array[MeshInstance3D] = []
var _seed := 5
var _grove := false
var _grow := false               # форма сменилась: собрать заново в ближайшем кадре
var _size := ""                  # тело растения: сменилось — камера отъезжает сама
var _which := ""

func _init() -> void:
	far_max = 160.0

func _views(h: HBoxContainer) -> void:
	h.add_child(ui._button("Целиком", func() -> void: _fit()))
	h.add_child(ui._button("Вблизи", func() -> void:
		_fit()
		look(maxf(1.6, _dist * 0.42), 0.12)))
	var b: Button = ui._button("Роща", func() -> void:
		_grove = not _grove
		_grow = true
		_fit())
	b.toggle_mode = true
	b.tooltip_text = "Девять таких рядом: в мире они все немного разные"
	h.add_child(b)
	var o: Button = ui._button("Другое такое же", func() -> void:
		_seed = _seed % 997 + 1
		_grow = true
		_dirty = true)
	o.tooltip_text = "Те же настройки, но выросло чуть иначе"
	h.add_child(o)

## показать растение: v — его поля, lk — общие поля, who — чей это файл
func show_plant(v: Dictionary, lk: Dictionary, who: String) -> void:
	var paint := false
	for nm: String in v:
		if not _eq(plant.get(nm), v[nm]):
			plant.set(nm, v[nm])
			if FairyTreeDef.PAINT.has(nm):
				paint = true
			elif not nm in ["title", "lands", "often"]:
				_grow = true
	for nm: String in lk:
		if not _eq(common.get(nm), lk[nm]):
			common.set(nm, lk[nm])
			paint = true
			_grow = _grow or nm == "amount"
	if _kit == null:
		_kit = FairyMesh.new(common)
		_grow = true
	if paint:
		_kit.repaint(plant)
	if who != _which:
		_which = who
		_grow = true
		_size = ""
	_dirty = true

static func _eq(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b

func _process(dt: float) -> void:
	if _grow and is_visible_in_tree() and _kit != null:
		_grow = false
		_regrow()
	super(dt)

func _regrow() -> void:
	_gens.clear()
	_made.clear()
	for i in (GROVE if _grove else 1):
		var r := RandomNumberGenerator.new()
		r.seed = _seed + i * 31
		var gn := FairyGen.new()
		gn.build(plant, r)
		_gens.append(gn)
	_kit.repaint(plant)              # лист или украшение могли смениться
	var s := "%d|%.1f|%.2f|%s" % [plant.plant, plant.tall, plant.crown_wide, _grove]
	if s != _size:
		if _size == "" or absf(float(s.get_slice("|", 1)) - float(_size.get_slice("|", 1))) > 0.2 * plant.tall or s.get_slice("|", 0) != _size.get_slice("|", 0):
			_size = s
			_fit()
	_dirty = true

func _fit() -> void:
	var wide := maxf(1.0, plant.tall * maxf(1.0, plant.crown_wide))
	look(clampf(wide * 1.35 + 2.4, 3.2, 60.0) * (2.1 if _grove else 1.0), 0.13)

func _mid() -> Vector2:
	return Vector2(SIDE, SIDE) * 0.5

func _hero_at() -> Vector2:
	var r := 1.0 if _gens.is_empty() else maxf(_gens[0].r0 * 3.0 + 0.9, _gens[0].crown_r * (0.55 if plant.plant == 0 and plant.tall > 4.0 else 1.0) + 0.5)
	return _mid() + Vector2(cos(0.5), sin(0.5)) * r

func _look_at() -> Vector3:
	var m := _mid()
	return Vector3(m.x, _h(m) + maxf(0.5, plant.tall * (0.46 if _dist > plant.tall else 0.6)), m.y)

func _redraw() -> void:
	super()
	if _kit == null or _hm.is_empty() or _gens.is_empty():
		return
	while _trees.size() < _gens.size():
		var mi := MeshInstance3D.new()
		_vp.add_child(mi)
		_trees.append(mi)
	_sun.directional_shadow_max_distance = maxf(60.0, _dist * 2.0)
	var n := 0
	var near := 0
	for i in _trees.size():
		_trees[i].visible = i < _gens.size()
		if i >= _gens.size():
			continue
		var at := _mid()
		if i > 0:
			var a := float(i) * 2.39996
			var gap := maxf(plant.tall * plant.crown_wide * 0.75, 1.2)
			at += Vector2(cos(a), sin(a)) * gap * sqrt(float(i)) * 1.15
		_trees[i].position = Vector3(at.x, _h(at), at.y)
		_trees[i].rotation.y = float(i) * 1.7
		var d := _cam.position.distance_to(_trees[i].position)
		var lod := 0 if d < LOD_M[0] else 1 if d < LOD_M[1] else 2
		var k := "%d|%d" % [i, lod]
		if not _made.has(k):
			_made[k] = _kit.one(_gens[i], lod)
		_trees[i].mesh = _made[k]
		n += FairyMesh.tris(_made[k])
		if i == 0:
			near = lod
	_tell.text = "Тяни — крутить, колесо или два пальца — ближе и дальше. %s: %s треугольников, %s." % ["Роща" if _grove else "Растение", _thousands(n),
		["вблизи, самый подробный вид", "подальше, вид попроще", "вдали, самый простой вид"][near]]

static func _thousands(n: int) -> String:
	return str(n) if n < 1000 else "%d %03d" % [n / 1000, n % 1000]
