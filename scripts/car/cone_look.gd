class_name ConeLook
extends PartKit
## ОРАНЖЕВЫЙ КОНУС: резиновое основание, две светлые полосы. Сетка одна на все конусы. (0,0,0) — середина низа.

const H := 0.75   # высота, на которую рассчитаны размеры ниже, м

static func make(realistic: bool, d: RoadsideDef) -> ArrayMesh:
	var k := ConeLook.new()
	k.real = realistic
	var m := k._cone(d)
	k.free()
	return m

func _cone(d: RoadsideDef) -> ArrayMesh:
	_mat("base", Color(0.07, 0.07, 0.075), 0.9)
	_mat("cone", d.cone_color, 0.6)
	_mat("stripe", d.stripe_color, 0.45)
	_mat("hole", Color(0.05, 0.02, 0.01), 1.0)
	var k := d.cone_height / H
	cube_m = 0.05 * k
	var n := 1 if real else 15   # кубики не умеют сужаться: набираем слоями
	for q: Array in [["cone", 0.045, 0.27], ["stripe", 0.27, 0.41], ["cone", 0.41, 0.5], ["stripe", 0.5, 0.59], ["cone", 0.59, H]]:
		for i in n:
			var a := lerpf(q[1], q[2], float(i) / n) * k
			var b := lerpf(q[1], q[2], float(i + 1) / n) * k
			_cyl(q[0], Vector3(0, (a + b) * 0.5, 0), Vector3.UP, _r(a / k) * k, b - a, _r(b / k) * k)
	_box("base", -0.21 * k, 0.21 * k, 0.0, 0.045 * k, -0.21 * k, 0.21 * k, 0.01 * k)   # после конуса: у кубиков в общей клетке остаётся последняя деталь
	if real:
		_cyl("cone", Vector3(0, 0.06 * k, 0), Vector3.UP, 0.175 * k, 0.03 * k, 0.155 * k)
		_cyl("hole", Vector3(0, H * k, 0), Vector3.UP, 0.022 * k, 0.004 * k)
	return _smooth(_parts) if real else _cubes(_parts)

func _r(y: float) -> float:
	return lerpf(0.15, 0.034, clampf((y - 0.045) / (H - 0.045), 0.0, 1.0))
