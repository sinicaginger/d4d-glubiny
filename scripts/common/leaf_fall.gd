class_name LeafFall
extends GPUParticles3D
## ЛИСТОПАД вокруг камеры: листья планируют, кружатся, ложатся на землю и тают. Включается у биома: air_leaves (config/surface_biomes).
## Сколько, размер, ветер и цвета — поля air_* того же биома, сколько частиц всего — air_count в world.tres.
## Движение считает видеокарта (shaders/leaf_fall.gdshader); высоту земли она берёт из маленькой картинки, которую follow() вырезает из карты высот.

const BOX := Vector3(30, 8, 30)   # где летят, м
const SIDE := 128                 # точек карты высот по стороне картинки
const MOVE := 6.0                 # герой отошёл на столько метров — вырезать заново
const LONG := 3.0                 # во сколько раз лист больше точки (air_size)

const MORE := 2.2                # листьев на каждую точку из air_count: больше трети уже лежит на земле

var _pm: ShaderMaterial
var _map: ImageTexture
var _at := Vector2.INF

func _init() -> void:
	name = "LeafFall"
	top_level = true
	local_coords = false
	lifetime = 13.0
	randomness = 0.0
	emitting = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_aabb = AABB(-BOX * 1.5, BOX * 3.0)
	_pm = ShaderMaterial.new()
	_pm.shader = load("res://shaders/leaf_fall.gdshader")
	_pm.set_shader_parameter("box", BOX)
	process_material = _pm
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	q.subdivide_width = 1
	q.subdivide_depth = 2
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/leaf_look.gdshader")
	m.set_shader_parameter("tex", load("res://sprites/fairy/fall.png"))
	q.material = m
	draw_pass_1 = q

## раз в кадр: hm — карта высот мира, hn — её сторона, res — шаг, м; k — сколько листьев, 0…1
func follow(cam: Vector3, b: SurfaceBiomeDef, count: int, k: float, hm: PackedFloat32Array, hn: int, res: float, water: float) -> void:
	count = int(count * MORE)
	if amount != maxi(1, count):
		amount = maxi(1, count)
	global_position = cam
	if hn > 1 and Vector2(cam.x, cam.z).distance_to(_at) > MOVE:
		_cut(Vector2(cam.x, cam.z), hm, hn, res)
	_pm.set_shader_parameter("middle", cam)
	_pm.set_shader_parameter("fall", b.air_fall)
	_pm.set_shader_parameter("wind", Vector2(b.air_wind, b.air_wind * 0.35))
	_pm.set_shader_parameter("leaf", b.air_size * LONG)
	_pm.set_shader_parameter("kind", b.air_leaf)
	_pm.set_shader_parameter("c_one", b.air_color)
	_pm.set_shader_parameter("c_two", b.air_color2)
	_pm.set_shader_parameter("water", water)
	amount_ratio = k
	emitting = true

func _cut(c: Vector2, hm: PackedFloat32Array, hn: int, res: float) -> void:
	_at = c
	var n := mini(SIDE, hn)
	var x := clampi(int(c.x / res) - n / 2, 0, hn - n)
	var z := clampi(int(c.y / res) - n / 2, 0, hn - n)
	var cut := PackedFloat32Array()
	for i in n:
		cut.append_array(hm.slice((z + i) * hn + x, (z + i) * hn + x + n))
	var im := Image.create_from_data(n, n, false, Image.FORMAT_RF, cut.to_byte_array())
	if _map == null:
		_map = ImageTexture.create_from_image(im)
		_pm.set_shader_parameter("ground", _map)
	else:
		_map.update(im)
	_pm.set_shader_parameter("g_box", Vector3((x - 0.5) * res, (z - 0.5) * res, n * res))   # середина точки картинки — точка карты
