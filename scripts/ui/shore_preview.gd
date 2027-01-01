class_name ShorePreview
extends GroundPreview
# Превью страницы «★ Песок у озёр» (lab_shore.gd): пруд на земле своего биома. Земля, трава, вода, небо и солнце — те же, что в игре.
# Слева берег пологий, справа круче: видно, как одна и та же настройка ложится на разные склоны.

const PLAIN_UP := 3.0         # на столько выше воды земля вокруг, м
const POND := Vector2(64.0, 46.0)
const POND_R := 17.0
const DEEP := 1.6             # глубина посередине, м

var _sand := Color.WHITE      # общий цвет песка и высота полосы вместе с несохранёнными правками
var _high := 0.6
var _water: MeshInstance3D
var _wmat := ShaderMaterial.new()
var _bend := FastNoiseLite.new()

func _init() -> void:
	_dist = 9.0
	_pitch = 0.5
	_yaw = PI - 0.75      # с воды на берег: видно и мокрый край, и песок, и где начинается трава
	_bend.seed = 9
	_bend.frequency = 0.035
	_bend.fractal_octaves = 2

func _views(h: HBoxContainer) -> void:
	for it: Array in [["У воды", 4.5, 0.55], ["Берег", 9.0, 0.5], ["Весь пруд", 36.0, 0.95]]:
		h.add_child(ui._button(it[0], func() -> void: look(it[1], it[2])))

func _level() -> float:
	return PLAIN_UP

# метров от кромки воды: внутри пруда меньше нуля
func _off(p: Vector2) -> float:
	return p.distance_to(POND) - POND_R - _bend.get_noise_2dv(p) * 9.0

func _form(p: Vector2, h: float) -> float:
	var wl: float = g._wdef().water_level
	var d := _off(p)
	var steep := lerpf(0.1, 0.42, smoothstep(-14.0, 18.0, p.x - POND.x))
	if d <= 0.0:
		return wl - DEEP * (1.0 - exp(d * maxf(steep, 0.16) / DEEP))
	var up := d * steep
	return lerpf(wl + up, h, smoothstep(PLAIN_UP * 0.45, PLAIN_UP * 1.3, up))

func _hero_at() -> Vector2:
	var p := Vector2(POND.x, POND.y + POND_R)
	while _off(p) < 1.8 and p.y < SIDE - 8.0:   # на песке, в паре метров от воды
		p.y += 0.25
	return p

func _look_at() -> Vector3:
	var m := _hero_at() - Vector2(0.0, 0.8)
	return Vector3(m.x, g._wdef().water_level + 0.5, m.y)

func _floor(p: Vector2) -> float:
	return maxf(super(p), g._wdef().water_level + 0.3)

func show_shore(b: SurfaceBiomeDef, src: SurfaceBiomeDef, sand: Color, high: float) -> void:
	_sand = sand
	_high = high
	show_bio(b, src)

func _process(dt: float) -> void:
	super(dt)
	if is_visible_in_tree() and not _hm.is_empty():   # вода движется: рисуем каждый кадр, игра в это время не рисуется
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _redraw() -> void:
	super()
	if g.sg_mat == null or not g.sg_on or not g.surface:
		return
	var wl: float = g._wdef().water_level
	_mat.set_shader_parameter("beach", _dot(Color(_bio.beach_color if _bio.beach_color.a > 0.0 else _sand, g._sg_sandy(_bio))))
	for m: ShaderMaterial in [_mat, _blade]:
		m.set_shader_parameter("sand_y", wl + _high)
	_pond(wl)

func _pond(wl: float) -> void:
	var from: ShaderMaterial = g._wat_mat
	if from == null:
		return
	if _water == null:
		_water = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE * (POND_R + 14.0) * 2.0
		_water.mesh = pm
		_water.material_override = _wmat
		_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vp.add_child(_water)
	_water.position = Vector3(POND.x, wl - 0.05, POND.y)
	_wmat.shader = from.shader
	for u: Dictionary in from.shader.get_shader_uniform_list():
		_wmat.set_shader_parameter(u["name"], from.get_shader_parameter(u["name"]))
	_wmat.set_shader_parameter("map_m", SIDE)
	_wmat.set_shader_parameter("has_sea", false)
	_wmat.set_shader_parameter("hero", Vector4(0.0, -1000.0, 0.0, 0.0))
	_wmat.set_shader_parameter("ground", _blade.get_shader_parameter("heights"))
