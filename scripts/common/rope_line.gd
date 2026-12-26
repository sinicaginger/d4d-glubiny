class_name RopeLine
extends Node3D
## Одна верёвка: цепочка точек (Верле), падает, ложится на землю и камни, тянется за руками героя.
## Точка 0 — закреплённый конец (колышек или крюк). Все координаты мировые. Настройки — config/rope.tres (RopeDef).

var def: RopeDef
var anchor := Vector3.ZERO     # где закреплена
var out := Vector3.FORWARD     # куда свисает (по горизонтали, от скалы)
var hook := false              # крюк (закинута снизу) или колышек (сброшена сверху)
var seg := 0.3
var length := 25.0
var pts := PackedVector3Array()
var ignore: Array[RID] = []    # тела, которых верёвка не замечает (герой)
var floor_at := Callable()     # высота земли под точкой: спасает точки, оказавшиеся под землёй
var seen_at := Callable()      # сколько от точки наружу до видимой скалы (по ней рисуем)
var _gap := PackedFloat32Array()
var grip := -1                 # точка, которую держит герой; выше неё верёвка натянута по taut
var grip_pos := Vector3.ZERO
var grip_eye := Vector3.ZERO   # насколько герой с этой точкой нарисован в стороне (плавность, выступы скалы)
var taut := PackedVector3Array()
var tail_pin := Vector3.INF    # другой конец в руке (пока крюк летит и пока герой не отошёл)
var flying := false

var _old := PackedVector3Array()
var _was := PackedVector3Array()   # точки на прошлом шаге: кадры рисуются между ним и нынешним
var _seen := {}                # место (клетка 0.25 м) → что ответил seen_at
var _seen_v := -1
var _dirty := true
var _fly_a := Vector3.ZERO
var _fly_b := Vector3.ZERO
var _fly_t := 0.0
var _fly_len := 1.0
var _fly_up := 2.0
var _still := 0.0
var _awake := 0.0
var _mi: MeshInstance3D
var _mesh := ArrayMesh.new()
var _mat: ShaderMaterial
var _tip: Node3D               # колышек или крюк

func setup(d: RopeDef, a: Vector3, o: Vector3, is_hook: bool) -> void:
	def = d
	anchor = a
	out = o
	hook = is_hook
	length = d.length
	var n := maxi(4, int(round(length / d.segment)))
	seg = length / float(n)
	pts.resize(n + 1)
	_gap.resize(n + 1)
	_mi = MeshInstance3D.new()
	_mi.mesh = _mesh
	_mi.top_level = true
	add_child(_mi)
	dress()

# вид: материал и конец. Зовётся и после правки rope.tres
func dress() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/rope.gdshader")
	_mat.set_shader_parameter("color", def.color)
	_mat.set_shader_parameter("color_dark", def.color_dark)
	_mat.set_shader_parameter("twist", def.twist)
	_mat.set_shader_parameter("use_tex", def.texture != null)
	_mat.set_shader_parameter("tex", def.texture)
	_mi.material_override = _mat
	_mi.visibility_range_end = def.visible_dist
	if _tip != null:
		_tip.free()
	var ps := def.hook_scene if hook else def.stake_scene
	_tip = ps.instantiate() as Node3D if ps != null else (_hook_node() if hook else _stake_node())
	add_child(_tip)
	_tip_place()
	_dirty = true

## все точки в одном месте (моток в руках), дальний конец летит со скоростью v
func coil(at: Vector3, v: Vector3, dt: float) -> void:
	_old.resize(pts.size())
	for i in pts.size():
		var k := float(i) / float(pts.size() - 1)
		pts[i] = at + Vector3(sin(i * 1.9), 0.0, cos(i * 1.9)) * 0.12
		_old[i] = pts[i] - v * (0.35 + 0.65 * k) * dt
	pts[0] = anchor
	_old[0] = anchor
	_was = pts.duplicate()
	wake()

## сразу лежит вдоль ломаной path (после загрузки)
func lay(path: PackedVector3Array) -> void:
	for i in pts.size():
		pts[i] = along(path, float(i) * seg)
	_old = pts.duplicate()
	_was = pts.duplicate()
	_awake = 0.0
	_dirty = true

func throw_hook(from: Vector3, to: Vector3) -> void:
	flying = true
	_fly_a = from
	_fly_b = to
	_fly_t = 0.0
	_fly_up = 1.2 + from.distance_to(to) * 0.12
	_fly_len = maxf(0.25, from.distance_to(to) / def.throw_speed)
	anchor = from
	tail_pin = from
	coil(from, Vector3.ZERO, 0.016)

func wake(sec := 9.0) -> void:
	_awake = sec
	_still = 0.0

func is_awake() -> bool:
	return _awake > 0.0 or grip >= 0 or flying

static func along(path: PackedVector3Array, s: float) -> Vector3:
	for i in path.size() - 1:
		var l := path[i].distance_to(path[i + 1])
		if s <= l:
			return path[i].lerp(path[i + 1], s / maxf(l, 0.0001))
		s -= l
	return path[path.size() - 1]

static func path_len(path: PackedVector3Array) -> float:
	var s := 0.0
	for i in path.size() - 1:
		s += path[i].distance_to(path[i + 1])
	return s

## ближайшая к p точка: [номер, расстояние]
func nearest(p: Vector3) -> Array:
	var bi := 0
	var bd := INF
	for i in pts.size():
		var dd := pts[i].distance_squared_to(p)
		if dd < bd:
			bd = dd
			bi = i
	return [bi, sqrt(bd)]

func lowest() -> float:
	var y := INF
	for p in pts:
		y = minf(y, p.y)
	return y

## шаг физики. true — крюк только что долетел
func step(dt: float) -> bool:
	if not is_awake() or dt <= 0.0:
		return false
	_awake -= dt
	var landed := false
	if flying:
		_fly_t += dt
		var k := minf(1.0, _fly_t / _fly_len)
		anchor = _fly_a.lerp(_fly_b, k) + Vector3.UP * sin(k * PI) * _fly_up
		if k >= 1.0:
			flying = false
			landed = true
			wake()
		_tip_place()
	var n := pts.size()
	var was := pts.duplicate()
	_was = was
	var g := Vector3.DOWN * def.gravity * dt * dt
	var keep := 1.0 - def.damping
	var first := 1
	if grip > 0:
		# натянутая часть лежит по ломаной от колышка до рук; ослабла — собирается равномерно вдоль неё
		var tl := path_len(taut)
		for i in grip + 1:
			var want := along(taut, tl * float(i) / float(grip))
			pts[i] = pts[i].lerp(want, 0.45) if i < grip else grip_pos
		first = grip + 1
	else:
		pts[0] = anchor
	for i in range(first, n):
		pts[i] += (pts[i] - _old[i]) * keep + g
	var last := n - 1
	var pin_tail := tail_pin != Vector3.INF
	if pin_tail:
		pts[last] = tail_pin
	for it in def.stiffness:
		for i in range(first, n):
			var d := pts[i] - pts[i - 1]
			var l := d.length()
			if l <= seg or l < 0.0001:
				continue   # верёвка не пружина: сжать её можно, растянуть нельзя
			var c := d * ((l - seg) / l)
			if i == first or (i - 1 == 0):
				pts[i] -= c
			elif i == last and pin_tail:
				pts[i - 1] += c
			else:
				pts[i] -= c * 0.5
				pts[i - 1] += c * 0.5
	var fix := PackedVector3Array()
	fix.resize(n)
	if not pin_tail:
		# последний проход от закреплённого конца: длина точно сохраняется, скорости не добавляет
		for i in range(first, n):
			var d := pts[i] - pts[i - 1]
			var l := d.length()
			if l > seg:
				var to := pts[i - 1] + d * (seg / l)
				fix[i] = to - pts[i]
				pts[i] = to
	# столкновения: каждая точка летит по свободному отрезку от своего прошлого места
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.exclude = ignore
	var r := def.thickness + 0.02
	var mx := 0.0
	for i in range(first, n):
		var a := was[i]
		var mv := pts[i] - a
		var ml := mv.length()
		if ml > 0.0005:
			q.from = a
			q.to = pts[i] + mv * (r / ml)
			var h := space.intersect_ray(q)
			if not h.is_empty():
				var nn: Vector3 = h["normal"]
				var hp: Vector3 = h["position"]
				var rest := pts[i] - hp
				rest -= nn * minf(0.0, rest.dot(nn))   # остаток пути — вдоль поверхности
				var fr := def.friction if nn.y > 0.8 else def.friction * 0.1   # на круче почти не держится — сползает до низа
				pts[i] = hp + nn * r + rest * (1.0 - fr)
				var v := pts[i] - a
				v -= nn * v.dot(nn)
				a = pts[i] - v * (1.0 - fr)
		if floor_at.is_valid():
			var gy: float = floor_at.call(pts[i])
			if pts[i].y < gy - 0.02:
				# похоже, под землёй; точный ответ даёт луч (на обрыве карта высот и столкновения расходятся)
				q.from = Vector3(pts[i].x, gy + 1.0, pts[i].z)
				q.to = pts[i]
				var h2 := space.intersect_ray(q)
				if not h2.is_empty():
					pts[i].y = (h2["position"] as Vector3).y + r
					a = pts[i]
		mx = maxf(mx, pts[i].distance_squared_to(was[i]))
		# скорость: без поправки последнего прохода и не быстрее 15 м/с — иначе верёвка сама себя раскачивает
		var vv := pts[i] - a - fix[i]
		_old[i] = pts[i] - vv.limit_length(15.0 * dt)
	for i in first:
		_old[i] = pts[i]
	_still = _still + dt if mx < 0.00002 else 0.0
	if _still > 0.6 or _awake < dt:
		_awake = 0.0   # дальше не считается: рисуется последний раз, уже начисто
		_was = pts.duplicate()
	_dirty = true
	return landed

## кадр: k — доля шага физики, v — номер вида скал (поменялся — спросить заново)
func frame(k: float, v: int) -> void:
	if v != _seen_v:
		_seen_v = v
		_seen.clear()
		_dirty = true
	if not is_awake() and not _dirty:
		return
	_dirty = false
	_draw(1.0 if not is_awake() else k)

# видимая скала у точки: по восьми углам клетки, ответы запоминаются
func _seen_from(p: Vector3) -> float:
	var g := p / 0.25
	var c := Vector3i(g.floor())
	var f := g - Vector3(c)
	var sum := 0.0
	var ws := 0.0
	for i in 8:
		var o := Vector3i(i & 1, (i >> 1) & 1, i >> 2)
		var w := (f.x if o.x == 1 else 1.0 - f.x) * (f.y if o.y == 1 else 1.0 - f.y) * (f.z if o.z == 1 else 1.0 - f.z)
		if w < 0.02:
			continue
		var q := c + o
		if not _seen.has(q):
			_seen[q] = float(seen_at.call(Vector3(q) * 0.25))
		var s: float = _seen[q]
		if s > -9.0:
			# ответ — от угла клетки; переносим его в саму точку
			sum += (s - (p - Vector3(q) * 0.25).dot(out)) * w
			ws += w
	return sum / ws if ws > 0.3 else -INF

func _tip_place() -> void:
	if _tip == null:
		return
	_tip.global_position = anchor
	var f := out
	if flying:
		f = -(_fly_b - _fly_a)
		f.y = 0.0
	if f.length() > 0.01:
		_tip.global_rotation = Vector3(0.0, atan2(f.x, f.z), 0.0)

const SIDES := 6
func _draw(k0: float) -> void:
	var n := pts.size()
	# где точка видна: между шагами физики и поверх выступов скалы
	var sm := 0.25 if is_awake() else 1.0
	var at := PackedVector3Array()
	at.resize(n)
	var need := PackedFloat32Array()
	need.resize(n)
	for i in n:
		at[i] = _was[i].lerp(pts[i], k0) if _was.size() == n else pts[i]
		if seen_at.is_valid() and i > 0:
			need[i] = clampf(_seen_from(at[i]) + def.thickness * 1.3, 0.0, 2.0)
	if seen_at.is_valid():
		# верёвка не ложится в каждую ямку: между выступами она идёт по прямой
		for i in range(1, n):
			need[i] = maxf(need[i], need[i - 1] - 0.05)
		for i in range(n - 2, -1, -1):
			need[i] = maxf(need[i], need[i + 1] - 0.05)
	need[0] = 0.0
	for i in n:
		_gap[i] = lerpf(_gap[i], need[i], sm)
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	vs.resize(n * (SIDES + 1))
	ns.resize(n * (SIDES + 1))
	uv.resize(n * (SIDES + 1))
	ix.resize((n - 1) * SIDES * 6)
	var side := Vector3.RIGHT
	var k := 0
	for i in n:
		var t := at[mini(i + 1, n - 1)] - at[maxi(i - 1, 0)]
		var c := at[i] + out * _gap[i]
		if grip > 0 and i <= grip + 6:
			# у рук — там же, где нарисованы руки; чем дальше от них, тем больше по скале
			var hk := smoothstep(0.0, 1.0, 1.0 - float(absi(i - grip)) / float(maxi(6, mini(grip, 8)))) if absi(i - grip) < 8 else 0.0
			c = c.lerp(at[i] + grip_eye, hk)
		t = t.normalized() if t.length_squared() > 0.000001 else Vector3.DOWN
		side = side - t * side.dot(t)   # рамка переносится вдоль верёвки — трубка не перекручивается
		if side.length_squared() < 0.0001:
			side = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT)
		side = side.normalized()
		var b := t.cross(side)
		for s in SIDES + 1:
			var a := TAU * float(s) / float(SIDES)
			var nn := side * cos(a) + b * sin(a)
			var vi := i * (SIDES + 1) + s
			vs[vi] = c + nn * def.thickness
			ns[vi] = nn
			uv[vi] = Vector2(float(s) / float(SIDES), float(i) * seg)
			if i < n - 1 and s < SIDES:
				var j := vi + SIDES + 1
				ix[k] = vi
				ix[k + 1] = vi + 1
				ix[k + 2] = j
				ix[k + 3] = vi + 1
				ix[k + 4] = j + 1
				ix[k + 5] = j
				k += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

func _rod(root: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, m: Material) -> void:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = a.distance_to(b)
	c.radial_segments = 6
	c.rings = 1
	c.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.position = (a + b) * 0.5
	mi.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	mi.visibility_range_end = def.visible_dist
	root.add_child(mi)

func _solid(c: Color, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = 0.5 if metal > 0.0 else 0.9
	return m

# крюк-кошка: стержень и три лапы, кончики смотрят в землю. +Z — к обрыву
func _hook_node() -> Node3D:
	var root := Node3D.new()
	var m := _solid(def.metal_color, 0.6)
	_rod(root, Vector3(0, 0.02, 0.0), Vector3(0, 0.12, -0.42), 0.03, 0.035, m)
	for a: float in [-1.0, 0.0, 1.0]:
		var d := Vector3(sin(a * 1.1), 0.0, -0.15 + 0.25 * absf(a)).normalized()
		var p0 := Vector3(0, 0.12, -0.42)
		var p1 := p0 + d * 0.2 + Vector3(0, 0.06, -0.08)
		var p2 := p1 + d * 0.1 + Vector3(0, -0.28, 0.02)
		_rod(root, p0, p1, 0.03, 0.026, m)
		_rod(root, p1, p2, 0.026, 0.004, m)
	return root

# колышек, вбитый наклонно от обрыва, с петлёй
func _stake_node() -> Node3D:
	var root := Node3D.new()
	_rod(root, Vector3(0, -0.3, 0.1), Vector3(0, 0.42, -0.12), 0.035, 0.055, _solid(def.wood_color, 0.0))
	var t := TorusMesh.new()
	t.inner_radius = 0.04
	t.outer_radius = 0.04 + def.thickness * 2.2
	t.rings = 10
	t.ring_segments = 6
	t.material = _solid(def.color, 0.0)
	for y: float in [0.0, 0.05]:
		var mi := MeshInstance3D.new()
		mi.mesh = t
		mi.position = Vector3(0, y, 0.0)
		root.add_child(mi)
	return root
