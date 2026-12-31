class_name TearEye
extends Node3D
## СЛЕЗА: летающий глаз страшной ночи, капля с большого глаза в небе. Из кубиков, узел стоит в самом низу капли, смотрит по −Z.
## Веки не крутятся, а собраны заранее в LIDS положениях: закрыт → щёлка → открыт. Радужка отдельно и следит за героем.
## Кто, где и когда — scripts/dungeon/12z_night_tears.gd, веки и размер — config/night_turn.tres (NightTurnDef, «Слёзы»), белок и радужка — как у большого глаза.

const WHITE := 1
const IRIS := 2
const PUPIL := 3
const LID := 4
const EDGE := 5
const LASH := 6
const TIP := 7
const RIM := 8
const MIDDLE := 9
const S := 0.05
const LIDS := 6
const C := Vector3(0, 9, 0)      # середина глаза, в кубиках
const TALL := 31.0               # высота капли с хвостиком, в кубиках

static var _mat: ShaderMaterial

var _kit := {}
var _body: MeshInstance3D
var _iris: MeshInstance3D
var _drop: MeshInstance3D
var _t := randf() * 60.0
var _open := 0.0
var _at := -1
var _blink := randf_range(2.0, 6.0)
var _dart := Vector2.ZERO        # куда скосился зрачок
var _dart_to := Vector2.ZERO
var _dart_t := 0.0
var _flash := 0.0

## набор на эти цвета; {} — ещё собирается. white, iris, rim — белок, радужка у зрачка и её край
static func kit(d: NightTurnDef, white: Color, iris: Color, rim: Color) -> Dictionary:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/night_beast.gdshader")
	_mat.set_shader_parameter("glow", d.tear_glow)
	var pal := [Color.BLACK, white, Color(iris, 0.5), Color(0.02, 0.015, 0.03), d.tear_lid, d.tear_lid.darkened(0.45), d.tear_lid.darkened(0.7), Color(iris.lerp(white, 0.25), 0.6), Color(rim, 0.55), Color(iris.lerp(rim, 0.5), 0.5)]
	return NightLook._get_kit("t|" + "|".join(pal.map(func(c: Color) -> String: return c.to_html())), _make.bind(pal))

static func _make(pal: Array) -> Dictionary:
	var lids := []
	for i in LIDS:
		lids.append(BirdLook._mesh(_shape(i / (LIDS - 1.0)), Vector3i.ZERO, pal, S))
	var iris := {}
	for y in range(-5, 5):
		for x in range(-5, 5):
			var r := Vector2(x + 0.5, y + 0.5).length()
			if r > 4.6:
				continue
			var z := -int(round(sqrt(maxf(0.0, 68.0 - r * r))))
			var v := RIM if r > 3.7 else (PUPIL if r < 2.1 else (IRIS if r < 3.0 else MIDDLE))
			for k in 2:
				iris[Vector3i(x, y, z + k)] = v
	var drop := {}
	BirdLook._ball(drop, Vector3(0.5, 1.5, 0.5), Vector3(1.6, 1.6, 1.6), TIP)
	drop[Vector3i(0, 3, 0)] = TIP
	drop[Vector3i(0, 4, 0)] = TIP
	return {"lids": lids, "iris": BirdLook._mesh(iris, Vector3i.ZERO, pal, S), "drop": BirdLook._mesh(drop, Vector3i.ZERO, pal, S)}

# o: 0 — закрыт, 1 — открыт
static func _shape(o: float) -> Dictionary:
	var d := {}
	BirdLook._ball(d, C, Vector3.ONE * 7.6, WHITE)
	# хвостик капли: вверх и чуть назад, на конце светится
	for i in 40:
		var t := i / 39.0
		var c := C + Vector3(sin(t * 4.0) * 1.3 * t, 5.0 + t * 16.0, 1.0 + t * t * 5.0)
		BirdLook._ball(d, c, Vector3.ONE * maxf(0.8, 5.8 * pow(1.0 - t, 1.25)), TIP if t > 0.86 else (EDGE if t > 0.6 else LID))
	# веки: оболочка поверх глаза, в ней прорезь
	for y in range(-10, 11):
		for z in range(-10, 11):
			for x in range(-10, 11):
				var p := Vector3(x + 0.5, y + 0.5, z + 0.5)
				var r := p.length()
				if r > 9.7 or r < 7.7:
					continue
				var az := atan2(p.x, -p.z)
				var el := asin(clampf(p.y / r, -1.0, 1.0))
				var w := 1.0 - pow(absf(az) / 1.12, 2.0)      # прорезь сужается к уголкам
				var mid := -0.2 * maxf(0.0, w) * (1.0 - o)    # закрытое веко провисает, как у спящего
				var up := mid + 0.74 * o * maxf(0.0, w)
				var low := mid - 0.62 * o * maxf(0.0, w)
				var v := LID
				if w > 0.0:
					if el < up and el > low:
						continue
					if o <= 0.0 and absf(el - mid) < 0.075 or o > 0.0 and (el - up < 0.13 and el >= up or low - el < 0.1 and el <= low):
						v = EDGE
				elif w > -0.12 and absf(el) < 0.1:
					v = EDGE
				d[Vector3i((C + p).floor())] = v
	# ресницы: у закрытого свисают, у открытого торчат вверх
	for i in 4:
		var az := -0.78 + 0.52 * i
		var w := 1.0 - pow(absf(az) / 1.12, 2.0)
		var el := (0.74 * o + 0.1) * w if o > 0.0 else -0.2 * w
		var u := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
		NightFriend.spike(d, C + u * 9.4, C + u * 9.6 + Vector3(sin(az) * 3.0, 3.6 if o > 0.0 else -3.4, -1.6), 0.9, LASH)
	return d

func wear(k: Dictionary) -> void:
	_kit = k
	for n in get_children():
		n.queue_free()
	_body = _part(k["lids"][0])
	_body.set_instance_shader_parameter("mid", C.y * S)
	_body.set_instance_shader_parameter("core", 9.5 * S)
	_iris = _part(k["iris"])
	_iris.position = C * S + Vector3(0, 0, -0.4 * S)   # чуть впереди белка
	_drop = _part(k["drop"])
	for m: MeshInstance3D in [_iris, _drop]:
		m.set_instance_shader_parameter("sway", 0.0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_at = -1
	_lids()

func _part(m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Tear"
	mi.mesh = m
	mi.material_override = _mat
	mi.visibility_range_end = 120.0
	add_child(mi)
	return mi

func _lids(k := _open) -> void:
	var i := clampi(roundi(k * (LIDS - 1)), 0, LIDS - 1)
	if i == _at:
		return
	_at = i
	_body.mesh = _kit["lids"][i]
	_iris.visible = i > 0

## вспышка от удара и перед броском, 0…1
func flash(k: float) -> void:
	if absf(k - _flash) < 0.02:
		return
	_flash = k
	_body.set_instance_shader_parameter("flash", k)
	_iris.set_instance_shader_parameter("flash", k)

## open — насколько открыт 0…1, v — скорость, м/с, wild — готовится к броску: глаз распахнут, зрачок не бегает
func step(delta: float, open: float, v: float, wild := false) -> void:
	_t += delta
	_open = open
	_blink -= delta
	if _blink < -0.22:
		_blink = randf_range(2.5, 7.0)
	var k := open
	if _blink < 0.0 and open >= 1.0 and not wild:      # моргает
		k = absf(_blink + 0.11) / 0.11
	_lids(k)
	_body.set_instance_shader_parameter("phase", _t * (1.2 + v * 0.25))
	_body.set_instance_shader_parameter("sway", 0.7 + minf(v * 0.12, 0.8))
	_dart_t -= delta
	if _dart_t <= 0.0:
		_dart_t = randf_range(0.3, 1.4)
		_dart_to = Vector2(randf_range(-0.3, 0.3), randf_range(-0.16, 0.16)) if open < 1.0 or randf() < 0.35 else Vector2.ZERO
	_dart = _dart.lerp(Vector2.ZERO if wild else _dart_to, minf(1.0, delta * 14.0))
	_iris.rotation = Vector3(_dart.y, _dart.x, 0.0)
	# спящий роняет светящуюся слезу: по ней его и видно в темноте
	var q := fmod(_t * 0.4, 1.0) * 2.5
	_drop.visible = open <= 0.0 and q < 1.0
	if _drop.visible:
		_drop.position = Vector3(0.0, -0.1 - q * q * 1.7, -0.12)
		_drop.scale = Vector3.ONE * minf(1.0, q * 5.0) * (1.0 - q * q)
