class_name TentLook
extends Node3D
## Палатка в духе зонтика: ткань двух цветов, тёмный каркас, светящиеся полосы. Форма — config/camp.tres → tent_shape:
## прямые (пятистенная, домик, треугольная, куб, пирамида) собраны из ровных полотнищ — TentStraight, купол из восьми лепестков — здесь, из кубиков.
## Начало координат — середина пола, вход смотрит вдоль +Z. Раскрытие: pose(0…1). Настройки — config/camp.tres → «Палатка: вид».

const SIDES := 8
const R := 2.4             # от середины до стены
const H := 2.7             # высота купола
const DOOR := 0.8          # полширины входа
const DOOR_UP := 1.6       # высота прямой части входа, выше — свод
const PORCH := 0.15        # на сколько рама входа выступает из купола
const FLAP := 1.15         # длина полога-козырька
const CUBE := 0.06
const HUB := 0.2
const FLOOR := 0.07        # пол над самой высокой землёй
const DEEP := 0.75         # юбка уходит в землю: закрывает неровности

# номера цветов кубиков
enum {FABRIC = 1, FABRIC2, SEAM, FRAME, STEEL, LAMP, LINING, WINDOW, MAT, MAT2, BED, PILLOW, SLEEVE}

var petals: Array[Node3D] = []
var head: Node3D           # втулка с фонарём
var inside: Node3D         # пол и спальник
var _mat: ShaderMaterial

static var _shader: Shader
static var _kept := {}     # собранные сетки: второй раз палатка встаёт сразу
static var shape := 0       # какая форма собрана (CampDef.tent_shape)
static var _kept_key := [] # для каких цветов
static var _task := -1

## собрать кубики заранее, в другом потоке: тогда палатка встаёт без рывка
static func warm_up(cd: CampDef) -> void:
	var key := [cd.tent_color, cd.tent_color2, cd.tent_glow_color, cd.bed_color, cd.lamp_color, cd.tent_shape]
	if key == _kept_key:
		return
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	_kept_key = key
	shape = cd.tent_shape
	var cc: CampDef = cd.duplicate()
	var st := TentStraight.new()   # скрипт загружается здесь: из потока, которого ждут, он бы завис
	_task = WorkerThreadPool.add_task(func() -> void: _kept = _meshes(cc, st))

# Прозрачность цвета вершины — что это: 1 — краска, 0.75 — ткань (ночью просвечивает), 0.5 — светящаяся полоса, 0.25 — окно
static func _material(glow: float, warm: Color) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type spatial;
render_mode cull_back;
uniform float glow = 1.5;
uniform float lit = 0.0;
uniform vec3 warm : source_color = vec3(1.0, 0.7, 0.4);
void fragment() {
	vec3 c = COLOR.rgb;
	c = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	float a = COLOR.a;
	float cloth = step(0.62, a) * step(a, 0.87);
	float lamp = step(0.37, a) * step(a, 0.62);
	float pane = step(a, 0.37);
	ALBEDO = c;
	EMISSION = c * glow * lamp + (c * 0.5 + 0.03) * warm * lit * cloth + warm * lit * pane;
	ROUGHNESS = 0.75;
}
"""
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("warm", warm)
	return m

const DOME := 4            # номер купола в tent_shape, остальные — прямые

## куда смотрит стенка i из n: 0 — к входу
static func side(i: int, n: int) -> Vector3:
	var a := TAU * float(i) / float(n)
	return Vector3(sin(a), 0, cos(a))

## от середины до стены
static func reach() -> float:
	return TentStraight.HALF5 if shape == TentStraight.PENTA else R

static func high() -> float:
	return H if shape == DOME else TentStraight.high(shape)

## высота крыши над точкой пола
static func roof(p: Vector3) -> float:
	return rise(minf(1.0, apothem(p) / R)) if shape == DOME else TentStraight.roof(shape, p)

# высота купола на доле ro от середины до стены
static func rise(ro: float) -> float:
	return H * pow(maxf(0.0, 1.0 - pow(ro, 2.6)), 0.62)

# верх входа над точкой x
static func door_top(x: float) -> float:
	return DOOR_UP + sqrt(maxf(0.0, DOOR * DOOR - x * x)) * 0.6

func build(cd: CampDef) -> void:
	_mat = _material(cd.tent_glow, cd.lamp_color)
	warm_up(cd)
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	var ms := _kept
	var n := (ms["petals"] as Array).size()
	for i in n:
		var hinge := Node3D.new()
		hinge.name = "Petal%d" % i
		if shape == DOME:
			hinge.position = side(i, n) * HUB + Vector3(0, H, 0)
		add_child(hinge)
		_show(hinge, ms["petals"][i], -hinge.position)
		petals.append(hinge)
	head = Node3D.new()
	head.name = "Head"
	head.position.y = high()
	add_child(head)
	_show(head, ms["hub"], Vector3(0, -high(), 0))
	inside = Node3D.new()
	inside.name = "Inside"
	add_child(inside)
	_show(inside, ms["floor"], Vector3.ZERO)
	if ms.has("bed"):
		_show(inside, ms["bed"], ms["bed_at"])

func _show(to: Node3D, mesh: Mesh, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat
	mi.position = at
	to.add_child(mi)

## как сильно ткань и окна светятся изнутри
func light(k: float) -> void:
	_mat.set_shader_parameter("lit", k)

## 0 — сложена, 1 — раскрыта: втулка поднимается, лепестки расходятся, как у зонтика
func pose(k: float) -> void:
	var up := lerpf(0.35, 1.0, smoothstep(0.0, 0.6, k))
	var fan := smoothstep(0.2, 1.0, k)
	head.position.y = high() * up
	if shape != DOME:   # прямая поднимается во весь рост и растягивается в стороны
		for q: Node3D in petals:
			q.scale = Vector3(lerpf(0.7, 1.0, fan), up, lerpf(0.7, 1.0, fan))
		return
	for i in petals.size():
		var a := TAU * float(i) / float(SIDES)
		var turn := Basis(Vector3.UP, a)
		petals[i].position.y = H * up
		petals[i].basis = turn * Basis(Vector3.RIGHT, (1.0 - fan) * 0.75) * Basis.from_scale(Vector3(lerpf(0.3, 1.0, fan), up, 1.0)) * turn.inverse()

# ───── КУБИКИ ─────

static func _meshes(cd: CampDef, st: TentStraight) -> Dictionary:
	var f := Color(cd.tent_color, 0.75)
	var f2 := Color(cd.tent_color2, 0.75)
	var frame := Color(0.17, 0.19, 0.24)
	var cols: Array[Color] = [Color.BLACK, f, f2, Color(cd.tent_color.darkened(0.3), 0.75), frame, Color(0.50, 0.54, 0.62), Color(cd.tent_glow_color, 0.5),
		Color(cd.tent_color2.darkened(0.12), 0.75), Color(cd.tent_color2.lerp(cd.lamp_color, 0.35), 0.25),
		Color(0.34, 0.35, 0.38), Color(0.40, 0.41, 0.44), cd.bed_color, cd.bed_color.lerp(Color.WHITE, 0.6), cd.bed_color.darkened(0.22)]
	if shape != DOME:
		return st.make(shape, cols, _mesh(_floor(false), cols))
	var grids: Array[VoxGrid] = []
	for i in SIDES:
		grids.append(_grid(H + 0.3))
	_dome(grids)
	_porch(grids[0])
	var ms: Array[Mesh] = []
	for g: VoxGrid in grids:
		ms.append(_mesh(g, cols))
	return {"petals": ms, "hub": _mesh(_hub(), cols), "floor": _mesh(_floor(), cols)}

static func _grid(high: float) -> VoxGrid:
	var vg := VoxGrid.new()
	vg.setup(R + PORCH + FLAP + 0.3, high, DEEP, CUBE)
	vg.boxy = true
	return vg

static func _mesh(vg: VoxGrid, cols: Array[Color]) -> Mesh:
	var half := float(vg.w) * 0.5 * vg.s
	var cc := {}
	for q in vg.fill:
		cc[q] = cols[vg.g[q]]
	return VoxGrid.greedy(vg.g, vg.fill, vg.w, vg.h, vg.s, Vector3(-half, -vg.below, -half), cc, false, null, 0.0, 0.02, 0.1)

# купол: восьмиугольник в плане, стены почти прямые, верх скруглён. Снаружи ткань, изнутри светлая подкладка
static func _dome(grids: Array[VoxGrid]) -> void:
	var g0 := grids[0]
	var turn := TAU / float(SIDES)
	var strip := g0.cell(Vector3(0, 0.42, 0)).y
	var seam := g0.cell(Vector3(0, 1.72, 0)).y
	for iz in g0.w:
		for ix in g0.w:
			var p := g0.pos(ix, 0, iz)
			var d := Vector2(p.x, p.z).length()
			if d < HUB - CUBE or d > R * 1.12:
				continue
			var ang := fposmod(atan2(p.x, p.z), TAU)
			var i := int(round(ang / turn)) % SIDES
			var off := absf(wrapf(ang - float(i) * turn, -PI, PI))
			var ro := d * cos(off) / R
			if ro > 1.0:
				continue
			var to_rib := d * sin(turn * 0.5 - off)
			var rib := to_rib < CUBE
			var side := d * sin(off)
			var yt := rise(ro)
			# столбик до высоты соседнего ряда, иначе в крутой стене были бы щели
			var yb := rise(minf(1.0, ro + CUBE * 2.2 / R)) - CUBE
			var edge := ro + CUBE * 1.5 / R >= 1.0
			if edge:
				yb = -DEEP
			var vg := grids[i]
			var top := vg.cell(Vector3(0, yt, 0)).y
			var skin := rise(minf(1.0, ro + CUBE * 1.2 / R)) - CUBE * 0.5   # выше соседнего ряда — видно снаружи
			var bot := mini(vg.cell(Vector3(0, yb, 0)).y, top - 1)
			for iy in range(maxi(0, bot), top + 1):
				var y := vg.pos(0, iy, 0).y
				if i == 0 and p.z > 0.0 and absf(p.x) < DOOR and y < door_top(p.x):
					continue
				var v := FABRIC if i % 2 == 0 else FABRIC2
				var outer := iy == top or edge or y > skin
				if rib or y < 0.18:
					v = FRAME
				elif iy == strip and to_rib > CUBE * 3.0:
					v = LAMP if outer else LINING
				elif iy == seam or absf(ro - 0.42) * R < CUBE * 0.5:
					v = SEAM
				elif i in [2, 6]:   # окно сбоку: шестиугольник в раме
					var w := maxf(side, side * 0.5 + absf(y - 1.12) * 0.87)
					v = WINDOW if w < 0.36 else (FRAME if w < 0.36 + CUBE * 1.2 else v)
				if not outer and v in [FABRIC, FABRIC2, SEAM]:
					v = LINING
				vg.vset(ix, iy, iz, v)
			if rib:   # ребро выступает наружу
				var o := Vector3(p.x, 0, p.z).normalized() * CUBE
				for iy in range(maxi(0, vg.cell(Vector3(0, maxf(yb, -0.3), 0)).y), top + 1):
					vg.put(Vector3(p.x, vg.pos(0, iy, 0).y, p.z) + o, FRAME, false)
				vg.vset(ix, top + 1, iz, STEEL if ro < 0.8 else FRAME)
	# башмаки рёбер с фонариками
	for i in SIDES:
		var a := (float(i) + 0.5) * turn
		var c := Vector3(sin(a), 0, cos(a)) * (R / cos(turn * 0.5) + 0.04)
		grids[i].blob(c + Vector3(0, 0.02, 0), Vector3(0.12, 0.13, 0.12), FRAME, true)
		grids[i].blob(c + Vector3(0, 0.19, 0), Vector3(0.07, 0.035, 0.07), LAMP, true)

# рама входа со сводом, светящаяся кромка, поднятый полог на двух стойках
static func _porch(vg: VoxGrid) -> void:
	var z1 := R + PORCH
	for ix in vg.w:
		var x := vg.pos(ix, 0, 0).x
		if absf(x) > DOOR + CUBE * 2.0:
			continue
		for iy in vg.h:
			var y := vg.pos(0, iy, 0).y
			var open := absf(x) < DOOR and y < door_top(x)
			var grown := y < DOOR_UP + sqrt(maxf(0.0, pow(DOOR + CUBE * 2.0, 2.0) - x * x)) * 0.68
			if open or not grown:
				continue
			var z0 := 0.0   # рама начинается там, где купол опускается до этой высоты
			for iz in range(vg.w - 1, 0, -1):
				var z := vg.pos(0, 0, iz).z
				if z > z1:
					continue
				z0 = z
				if z / R < 1.0 and rise(z / R) > y - CUBE:
					break
			for iz in range(vg.cell(Vector3(0, 0, z0 - CUBE)).z, vg.cell(Vector3(0, 0, z1)).z + 1):
				vg.vset(ix, iy, iz, FRAME)
			var near := absf(x) < DOOR + CUBE and y < DOOR_UP + sqrt(maxf(0.0, pow(DOOR + CUBE, 2.0) - x * x)) * 0.64
			if near and y > 0.1:
				vg.vset(ix, iy, vg.cell(Vector3(0, 0, z1)).z, LAMP)
	# полог: чуть выгнут, к краю опускается
	var y0 := door_top(0.0) + CUBE * 2.0
	var wide := DOOR + 0.12
	for iz in range(vg.cell(Vector3(0, 0, z1 - 0.12)).z, vg.cell(Vector3(0, 0, z1 + FLAP)).z + 1):
		var z := vg.pos(0, 0, iz).z
		var k := clampf((z - z1) / FLAP, 0.0, 1.0)
		for ix in vg.w:
			var x := vg.pos(ix, 0, 0).x
			if absf(x) > wide:
				continue
			var y := y0 + 0.05 - k * k * 0.16 - pow(absf(x) / wide, 2.0) * lerpf(0.3, 0.1, k)
			var brim := absf(x) > wide - CUBE * 1.2 or k > 1.0 - CUBE * 1.2 / FLAP
			var c := vg.cell(Vector3(x, y, z))
			vg.vset(ix, c.y, iz, FRAME if brim else FABRIC2)
			vg.vset(ix, c.y - 1, iz, FRAME if brim else (LAMP if absf(k - 0.82) * FLAP < CUBE * 0.5 and absf(x) < wide - 0.2 else LINING), false)
	for s: float in [-1.0, 1.0]:
		var x := s * (wide - CUBE)
		var foot := Vector3(x, -DEEP, z1 + FLAP - CUBE)
		for iy in range(0, vg.cell(Vector3(0, y0 - 0.2, 0)).y):
			var c := vg.cell(foot)
			vg.vset(c.x, iy, c.z, STEEL)
		vg.blob(Vector3(x, 0.03, foot.z), Vector3(0.09, 0.07, 0.09), FRAME, true)
		# скатанные шторки по бокам входа
		for y: float in [0.5, 1.0, 1.5]:
			vg.blob(Vector3(s * (DOOR + CUBE * 1.5), y, z1 + CUBE), Vector3(0.09, 0.03, 0.05), STEEL, true)
		vg.blob(Vector3(s * (DOOR + CUBE * 1.5), 0.95, z1 + CUBE), Vector3(0.07, 0.72, 0.05), FABRIC)

# втулка: кольцо, колпачок, под ней фонарь на стержне
static func _hub() -> VoxGrid:
	var vg := VoxGrid.new()
	vg.setup(0.5, H + 0.5, 0.0, CUBE)
	for lv: Array in [[-0.10, 0.06, HUB + 0.08, FRAME], [0.06, 0.12, HUB + 0.02, LAMP], [0.12, 0.18, HUB + 0.04, FRAME], [0.18, 0.36, 0.05, STEEL],
			[-0.40, -0.10, 0.0, STEEL], [-0.46, -0.40, 0.13, FRAME], [-0.70, -0.46, 0.10, WINDOW], [-0.76, -0.70, 0.13, FRAME]]:
		for iy in vg.h:
			var y := vg.pos(0, iy, 0).y - H
			if y < float(lv[0]) or y >= float(lv[1]):
				continue
			for iz in vg.w:
				for ix in vg.w:
					var p := vg.pos(ix, 0, iz)
					if Vector2(p.x, p.z).length() <= maxf(float(lv[2]), CUBE * 0.75):
						vg.vset(ix, iy, iz, int(lv[3]))
	return vg

# пол с порогом, спальник у задней стены
static func _floor(boards := true) -> VoxGrid:
	var vg := _grid(0.6)
	var top := vg.cell(Vector3(0, FLOOR - CUBE * 0.5, 0)).y
	for iz in (vg.w if boards else 0):
		for ix in vg.w:
			var p := vg.pos(ix, 0, iz)
			var ro := apothem(p) / R
			var sill := absf(p.x) < DOOR and p.z > 0.0 and p.z < R + PORCH + 0.3
			if ro > 1.0 - CUBE / R and not sill:
				continue
			var y := top
			if p.z > R + PORCH and sill:
				y -= 1 + int((p.z - R - PORCH) / 0.13)
			var line := int(floor(p.x / 0.36)) % 2 == 0
			for iy in range(y - (8 if sill and p.z > R - 0.2 else 0), y + 1):
				vg.vset(ix, iy, iz, FRAME if sill and p.z > R - 0.1 else (MAT if line else MAT2))
	# спальник: к ногам уже, края скруглены, у подушки отворот
	for iz in vg.w:
		for ix in vg.w:
			var p := vg.pos(ix, 0, iz) - Vector3(0, 0, -1.2)
			var half := lerpf(0.27, 0.45, smoothstep(-1.0, 0.3, p.x)) - maxf(0.0, absf(p.x) - 0.85) * 0.7
			if absf(p.x) > 1.05 or absf(p.z) > half:
				continue
			var hh := 2 if absf(p.z) > half - CUBE or absf(p.x) > 0.99 else 3
			var head_ := p.x > 0.5
			var pil := p.x > 0.62 and p.x < 0.94 and absf(p.z) < 0.3
			if pil:
				hh = 4
			elif head_:
				hh = 1
			for k in range(1, hh + 1):
				var v := PILLOW if pil or (p.x > 0.38 and p.x <= 0.5) else (SLEEVE if absf(p.z - half + CUBE * 2.5) < CUBE * 0.5 or fposmod(p.x + 2.0, 0.36) < CUBE else BED)
				vg.vset(ix, top + k, iz, v)
	return vg

## расстояние от середины с поправкой на форму пола: у стены ровно reach()
static func apothem(p: Vector3) -> float:
	if shape != DOME and shape != TentStraight.PENTA:
		return maxf(absf(p.x), absf(p.z)) * R / TentStraight.HALF
	var turn := TAU / float(SIDES if shape == DOME else 5)
	var ang := atan2(p.x, p.z)
	return Vector2(p.x, p.z).length() * cos(ang - round(ang / turn) * turn)

## из чего сделаны столкновения: пол со скосом по краю, стены и крыша, вход свободен
static func solids() -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	if shape != DOME:
		for pts: PackedVector3Array in _kept["solids"]:
			out.append(pts.duplicate())
		return out
	var turn := TAU / float(SIDES)
	var k := 1.0 / cos(turn * 0.5)
	var at := func(i: int, r: float, y: float) -> Vector3:
		var a := (float(i) - 0.5) * turn
		return Vector3(sin(a) * r * k, y, cos(a) * r * k)
	var fl := PackedVector3Array()
	for i in SIDES:
		fl.append(at.call(i, R + 0.1, FLOOR))
		fl.append(at.call(i, R + 0.75, FLOOR - 0.3))
		fl.append(at.call(i, R + 0.75, -DEEP))
	out.append(fl)
	var ros := [1.0, 0.93, 0.8, 0.55, 0.0]
	for i in SIDES:
		for q in ros.size() - 1:
			var y0 := rise(ros[q]) if q > 0 else 0.0
			var y1 := rise(ros[q + 1])
			if i == 0 and y0 < 1.9:
				continue
			var pts := PackedVector3Array()
			for s in 2:
				for g: Array in [[ros[q], y0], [ros[q + 1], y1]]:
					pts.append(at.call(i + s, float(g[0]) * R, float(g[1])))
					pts.append(at.call(i + s, maxf(0.0, float(g[0]) * R - 0.12), float(g[1]) - (0.12 if q > 1 else 0.0)))
			out.append(pts)
	for s: float in [-1.0, 1.0]:   # простенки у входа
		var pts := PackedVector3Array()
		for x: float in [DOOR + 0.02, R * tan(turn * 0.5)]:
			for z: float in [R - 0.15, R]:
				pts.append(Vector3(s * x, 0, z))
				pts.append(Vector3(s * x, 1.0, z - 0.1))
			pts.append(Vector3(s * x, 2.0, R * 0.68))
			pts.append(Vector3(s * x, 2.0, R * 0.62))
		out.append(pts)
	return out
