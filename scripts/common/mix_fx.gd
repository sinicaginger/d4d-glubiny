class_name MixFx
extends Node3D
## СТИХИИ ВСТРЕТИЛИСЬ: пар, капли, ток по воде. Только рисует; когда и где — scripts/dungeon/12z9n_mix.gd.
## Всё создано заранее и берётся по кругу. Шейдеры видеокарта готовит под экраном загрузки (warm_list → _fx_list в 12z9n).

const COUNT := {"steam": 18, "drops": 22, "current": 4}
const PUFFS := 16
const DROPS := 44

var lum := 1.0          # ночью пар и капли темнее
var _pool := {}
var _next := {}
var _live: Array[Dictionary] = []

func _init() -> void:
	for k: String in COUNT:
		var mesh := _mesh(k)
		var sh: Shader = load("res://shaders/fx_%s.gdshader" % k)
		var list := []
		for i in int(COUNT[k]):
			var n := MeshInstance3D.new()
			var m := ShaderMaterial.new()
			m.shader = sh
			m.render_priority = 1
			n.mesh = mesh
			n.material_override = m
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			if k != "current":
				n.custom_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)   # форму строит шейдер
			n.visible = false
			add_child(n)
			list.append(n)
		_pool[k] = list
		_next[k] = 0

static func _mesh(k: String) -> Mesh:
	return AskFx.disc() if k == "current" else StrikeFx._dots(PUFFS if k == "steam" else DROPS)

static func warm_list() -> Array:
	return COUNT.keys().map(func(k: String) -> Array: return ["res://shaders/fx_%s.gdshader" % k, _mesh(k)])

func _take(kind: String, at: Vector3, life: float, set_: Dictionary) -> void:
	var list: Array = _pool[kind]
	var n: MeshInstance3D = list[_next[kind]]
	_next[kind] = (int(_next[kind]) + 1) % list.size()
	for i in range(_live.size() - 1, -1, -1):
		if _live[i]["n"] == n:
			_live.remove_at(i)
	var m := n.material_override as ShaderMaterial
	m.set_shader_parameter("seed", randf())
	m.set_shader_parameter("age" if kind == "current" else "t", 0.0)
	for k: String in set_:
		m.set_shader_parameter(k, set_[k])
	n.global_position = at
	n.visible = true
	_live.append({"n": n, "m": m, "kind": kind, "t": 0.0, "life": life})

## клуб пара. size — половина ширины, k — густота; grey — дымок от травы
func steam(at: Vector3, size: float, k := 1.0, life := 1.7, grey := 0.0) -> void:
	var c := Color.WHITE.lerp(Color(0.42, 0.4, 0.4), grey) * lum
	_take("steam", at, life, {"size": size, "rise": 1.3 + size * 1.2, "life": life, "amount": 1.0, "tint": Color(c.r, c.g, c.b, 0.27 * k)})

## пыльца: золотистое облачко, оседает
func dust(at: Vector3, size: float, k := 1.0) -> void:
	_take("steam", at - Vector3(0, size * 0.3, 0), 1.5, {"size": size, "rise": 0.25, "life": 1.5, "amount": 1.0, "tint": Color(0.93 * lum, 0.9 * lum, 0.52 * lum, 0.3 * k)})

## брызги во все стороны; tall > 0 — капли стекают с мокрого
func drops(at: Vector3, radius: float, k := 1.0, speed := 3.0, tall := 0.0) -> void:
	_take("drops", at, 0.9, {"radius": radius, "amount": k, "speed": speed, "tall": tall, "life": 0.9, "lum": lum, "thin": 1.0})

## одна капля сорвалась и падает
func drip(at: Vector3) -> void:
	_take("drops", at, 0.7, {"radius": 0.0, "amount": 0.5 / DROPS, "speed": 0.0, "tall": 0.0, "life": 0.9, "lum": lum, "thin": 0.7})

## ток по воде
func current(at: Vector3, radius: float, life := 0.8) -> void:
	_take("current", at, life, {"radius": radius})
	(_live[-1]["n"] as Node3D).scale = Vector3(radius, 1.0, radius)

func tick(delta: float) -> void:
	for i in range(_live.size() - 1, -1, -1):
		var f := _live[i]
		f["t"] = float(f["t"]) + delta
		if float(f["t"]) >= float(f["life"]):
			(f["n"] as Node3D).visible = false
			_live.remove_at(i)
		elif f["kind"] == "current":
			(f["m"] as ShaderMaterial).set_shader_parameter("age", float(f["t"]) / float(f["life"]))
		else:
			(f["m"] as ShaderMaterial).set_shader_parameter("t", f["t"])
