class_name IconBody
extends RefCounted
## ТА ЖЕ ВЕЩЬ, ЧТО НА ИКОНКЕ, НО НАСТОЯЩЕЙ ФИГУРОЙ: в руке, за спиной, на земле, при броске. Берётся у иконки: IconVox.body(картинка).
## Сетка собирается один раз в фоновом потоке и общая для всех одинаковых вещей. Пока не готова (кадр-другой), она пустая.
## Поменяли модель .vox или настройки иконок — та же сетка наполняется заново, и вещи в мире меняются сами.

signal filled   # сетка готова или переделана (может измениться размер)

var mesh := ArrayMesh.new()     # середина фигуры — в начале координат, 1 единица = 1 кубик, перёд — к +Z
var size := Vector3.ZERO        # сколько кубиков: ширина, высота, толщина (ноль — ещё не готово)
var haft := Vector3.ZERO        # где рукоять у длинной вещи (середина низа), от середины фигуры: у косы и сабли она сбоку
var lay := false                # длинная: на иконке лежит по диагонали
var path := ""
var pic: Image
var ov := {}
var _n := 0

## фигура ростом с иконку: самая длинная сторона — 1. lean — наклон длинной вещи, градусы
func pose(lean: float) -> Transform3D:
	return stand(size, lay, lean)

static func stand(size: Vector3, lay: bool, lean: float) -> Transform3D:
	if size == Vector3.ZERO:
		return Transform3D.IDENTITY
	var k := 1.0 / maxf(size.x, maxf(size.y, size.z))
	return Transform3D(Basis(Vector3.BACK, -deg_to_rad(lean)).scaled(Vector3.ONE * k * 1.2) if lay else Basis.from_scale(Vector3.ONE * k), Vector3.ZERO)

func order() -> void:
	_n += 1
	var n := _n
	var id := [0]
	var p := path
	var pc := pic
	var o := ov
	var d := IconVox.def()
	var speckle := d.speckle
	var corners := d.corners
	id[0] = WorkerThreadPool.add_task(func() -> void:
		var cells := IconVox.cells_of(p, pc, o)
		_ready.call_deferred(n, build(cells, speckle, corners), id), false, "вещь из кубиков")

func _ready(n: int, r: Dictionary, id: Array) -> void:
	WorkerThreadPool.wait_for_task_completion(int(id[0]))
	if n != _n or r.is_empty():
		return
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r["arr"])
	CharInk.keep(mesh, r["arr"])
	size = r["size"]
	haft = r["haft"]
	lay = IconVox.lies(path) or size.y > float(int(2.3 * maxf(size.x, size.z)))
	filled.emit()

## кубики (Vector3i: вправо, вглубь, вверх → цвет) → массивы сетки
static func build(cells: Dictionary, speckle: float, corners: float) -> Dictionary:
	# одинокие кубики — искры вокруг вещи: они только для иконки
	var solid := {}
	for p: Vector3i in cells:
		if _has_near(cells, p):
			solid[p] = cells[p]
	if solid.is_empty():
		solid = cells
	if solid.is_empty():
		return {}
	var lo := Vector3i.MAX
	var hi := Vector3i.MIN
	for p: Vector3i in solid:
		lo = lo.min(p)
		hi = hi.max(p)
	var sz := hi - lo + Vector3i.ONE
	var mid := Vector3(lo + hi) * 0.5
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var cl := PackedColorArray()
	var ix := PackedInt32Array()
	for ax in 3:
		for s: int in [1, -1]:
			var dir := Vector3i.ZERO
			dir[ax] = s
			var tu := Vector3i.ZERO
			var tv := Vector3i.ZERO
			tu[(ax + 1) % 3] = 1
			tv[(ax + 2) % 3] = 1
			var n := _turn(Vector3(dir))
			var u := _turn(Vector3(tu)) * 0.5
			var w := _turn(Vector3(tv)) * 0.5
			var tone := 1.0
			match ax:   # грани чуть разные и там, где света нет: вещь на земле светится сама
				0: tone = 0.84
				1: tone = 1.0 if s < 0 else 0.92
				2: tone = 1.08 if s > 0 else 0.7
			if u.cross(w).dot(n) > 0.0:   # лицевая сторона — по часовой стрелке
				var t := u
				u = w
				w = t
			var t4: Array[Vector3i] = [tu, -tu, tv, -tv]
			for p: Vector3i in solid:
				var q := p + dir
				if solid.has(q):
					continue
				var sh := (1.0 + (float(hash(p) & 255) / 127.5 - 1.0) * speckle)
				for t: Vector3i in t4:
					if solid.has(q + t):
						sh -= 0.16 * corners
					elif not solid.has(p + t):
						sh += 0.05 * corners
				sh *= tone
				var c: Color = solid[p]
				c = Color(minf(c.r * sh, 1.0), minf(c.g * sh, 1.0), minf(c.b * sh, 1.0))
				var o := _turn(Vector3(p) - mid) + n * 0.5
				var b := v.size()
				v.append_array([o - u - w, o + u - w, o + u + w, o - u + w])
				nm.append_array([n, n, n, n])
				cl.append_array([c, c, c, c])
				ix.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_COLOR] = cl
	arr[Mesh.ARRAY_INDEX] = ix
	var low := Vector3.ZERO
	var cnt := 0
	for p: Vector3i in solid:
		if p.z <= lo.z + sz.z / 6:
			low += Vector3(p)
			cnt += 1
	low = _turn(low / float(cnt) - mid)
	low.y = 0.0
	return {"arr": arr, "haft": low, "size": Vector3(sz.x, sz.z, sz.y)}

# оси MagicaVoxel (вправо, вглубь, вверх) → Godot
static func _turn(a: Vector3) -> Vector3:
	return Vector3(a.x, a.z, -a.y)

static func _has_near(cells: Dictionary, p: Vector3i) -> bool:
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				if (x != 0 or y != 0 or z != 0) and cells.has(p + Vector3i(x, y, z)):
					return true
	return false
