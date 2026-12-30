class_name GroundMark
extends RefCounted
## Пятно на земле: круг, полоса или веер. Рисует shaders/ground_mark.gdshader наклейкой поверх земли и травы.
## Форма: {"k": 0 круг / 1 полоса / 2 веер, "c": центр или начало, "d": куда, "r": радиус или длина, "w": ширина полосы, "a": половина раствора веера, рад}

const SHADER := preload("res://shaders/ground_mark.gdshader")
const N := 12   # карта высот под пятном: N×N точек

## точка внутри формы; pad — запас (размер того, кто стоит)
static func inside(s: Dictionary, p: Vector3, pad := 0.0) -> bool:
	var c: Vector3 = s["c"]
	var v := Vector2(p.x - c.x, p.z - c.z)
	var r := float(s["r"])
	if int(s["k"]) == 0:
		return v.length() <= r + pad
	var d3: Vector3 = s["d"]
	var d := Vector2(d3.x, d3.z).normalized()
	if int(s["k"]) == 1:
		var f := v.dot(d)
		return f >= -pad and f <= r + pad and absf(v.cross(d)) <= float(s["w"]) * 0.5 + pad
	if v.length() <= pad:
		return true
	return v.length() <= r + pad and absf(d.angle_to(v)) <= float(s["a"]) + pad / maxf(0.5, v.length())

## точка формы: u — от середины (начала) к краю, v — вокруг (поперёк)
static func at(s: Dictionary, u: float, v: float) -> Vector3:
	var c: Vector3 = s["c"]
	var d: Vector3 = s["d"]
	match int(s["k"]):
		0:
			return c + Vector3(cos(v * TAU), 0, sin(v * TAU)) * u * float(s["r"])
		1:
			return c + d * u * float(s["r"]) + d.cross(Vector3.UP) * (v - 0.5) * float(s["w"])
	return c + d.rotated(Vector3.UP, (0.5 - v) * 2.0 * float(s["a"])) * u * float(s["r"])

## h(Vector3) -> float: высота земли
static func build(s: Dictionary, h: Callable, col: Color) -> MeshInstance3D:
	var r := float(s["r"])
	var c: Vector3 = s["c"]
	var half := (r if int(s["k"]) != 1 else Vector2(r, float(s["w"]) * 0.5).length()) + 0.3
	var base := float(h.call(c))
	var data := PackedFloat32Array()
	var low := 0.0
	var high := 0.0
	for j in N:
		for i in N:
			var p := c + Vector3((float(i) + 0.5) / N * 2.0 - 1.0, 0, (float(j) + 0.5) / N * 2.0 - 1.0) * half
			var y := clampf(float(h.call(p)) - base, -3.0, 3.0)
			low = minf(low, y)
			high = maxf(high, y)
			data.append(y)
	var img := Image.create_from_data(N, N, false, Image.FORMAT_RF, data.to_byte_array())
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(half * 2.0, high - low + 2.0, half * 2.0)
	m.mesh = box
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = 1
	var d: Vector3 = s["d"]
	for q: Array in [["col", col], ["h_tex", ImageTexture.create_from_image(img)], ["dir", Vector2(d.x, d.z).normalized()], ["kind", int(s["k"])], ["r", r],
			["w", float(s["w"]) * 0.5], ["fan", float(s["a"])], ["half_size", half]]:
		mat.set_shader_parameter(q[0], q[1])
	m.material_override = mat
	m.set_meta("mid", (low + high) * 0.5)
	move(m, Vector3(c.x, base, c.z))
	return m

## переставить (вихрь идёт вместе с хозяином)
static func move(m: MeshInstance3D, to: Vector3) -> void:
	m.position = to + Vector3(0, float(m.get_meta("mid")), 0)
	(m.material_override as ShaderMaterial).set_shader_parameter("at", to)

static func fill(m: MeshInstance3D, k: float, a := 1.0) -> void:
	var mat := m.material_override as ShaderMaterial
	mat.set_shader_parameter("k", k)
	mat.set_shader_parameter("a", a)

## вспыхнуть и погаснуть
static func flash(m: MeshInstance3D, time := 0.4) -> void:
	var mat := m.material_override as ShaderMaterial
	mat.set_shader_parameter("k", 1.0)
	var tw := m.create_tween()
	tw.tween_method(func(x: float) -> void:
		mat.set_shader_parameter("hit", x)
		mat.set_shader_parameter("a", minf(1.0, x * 1.4)), 1.0, 0.0, time)
	tw.tween_callback(m.queue_free)

static func drop(m: MeshInstance3D, time := 0.2) -> void:
	var mat := m.material_override as ShaderMaterial
	var tw := m.create_tween()
	tw.tween_method(func(x: float) -> void: mat.set_shader_parameter("a", x), 0.8, 0.0, time)
	tw.tween_callback(m.queue_free)
