class_name UmbrellaLook
extends Node3D
## Зонтик из кубиков в руке героя: купол из восьми жёстких лепестков, рёбра, светящиеся полосы, раздвижная ручка.
## Начало координат — ладонь, купол — вверх по Y. Раскрытие: pose(0…1). Настройки — game_config → «Зонтик».

const SIDES := 8
const HUB := 0.13          # радиус втулки, к ней крепятся лепестки
const GRIP_CUBE := 0.02    # ручка тонкая: кубик мельче, чем у купола
const METAL := Color(0.17, 0.19, 0.24)
const METAL_LIGHT := Color(0.50, 0.54, 0.62)

var _petals: Array[Node3D] = []
var _head: Node3D          # втулка с лепестками: едет вверх по ручке
var _rod: MeshInstance3D
var _length := 1.3         # от ладони до края купола
var _rise := 0.35          # высота купола от края до втулки

static var _shader: Shader

# прозрачность цвета вершины < 1 — кубик светится
static func _material(glow: float) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type spatial;
render_mode cull_back;
uniform float glow = 1.5;
void fragment() {
	vec3 c = COLOR.rgb;
	c = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	float lamp = 1.0 - step(0.9, COLOR.a);
	ALBEDO = c;
	EMISSION = c * glow * lamp;
	ROUGHNESS = 0.7;
}
"""
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("glow", glow)
	return m

## radius — от ручки до края, cube — размер кубика купола, length — от ладони до края купола (м)
func build(radius: float, cube: float, length: float, color: Color, glow_color: Color, glow: float) -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_petals.clear()
	_length = length
	_rise = radius * 0.34
	var mat := _material(glow)
	var lamp := Color(glow_color, 0.5)
	# номера цветов кубиков купола
	var cols: Array[Color] = [Color.BLACK, color, color.lerp(Color.WHITE, 0.45), color.darkened(0.3), METAL, METAL_LIGHT, lamp]
	_head = Node3D.new()
	_head.name = "Head"
	add_child(_head)
	var grids: Array[VoxGrid] = []
	for i in SIDES:
		var vg := VoxGrid.new()
		vg.setup(radius + cube * 3.0, _rise + 0.2, 0.4, cube)
		vg.boxy = true
		grids.append(vg)
	_canopy(grids, radius, cube)
	for i in SIDES:
		var a := TAU * float(i) / float(SIDES)
		var hinge := Node3D.new()
		hinge.name = "Petal%d" % i
		hinge.position = Vector3(sin(a) * HUB, _rise, cos(a) * HUB)
		_head.add_child(hinge)
		var mi := _mesh_node(grids[i], cols, mat)
		mi.position = -hinge.position
		hinge.add_child(mi)
		_petals.append(hinge)
	_head.add_child(_hub(cube, cols, mat))
	_handle(cols, mat)
	pose(1.0)

# купол: восьмиугольник ступенями, по краю — рама, на стыках лепестков — рёбра, поперёк — светящаяся полоса
func _canopy(grids: Array[VoxGrid], radius: float, cube: float) -> void:
	var g0 := grids[0]
	var step := TAU / float(SIDES)
	for iz in g0.w:
		for ix in g0.w:
			var p := g0.pos(ix, 0, iz)
			var d := Vector2(p.x, p.z).length()
			if d < HUB - cube:
				continue
			var ang := fposmod(atan2(p.x, p.z), TAU)
			var i := int(round(ang / step)) % SIDES
			var off := absf(wrapf(ang - float(i) * step, -PI, PI))   # 0 — середина лепестка, step / 2 — ребро
			var ro := d * cos(off) / radius
			if ro > 1.0:
				continue
			var to_rib := d * sin(step * 0.5 - off)                  # расстояние до ребра, м
			var rib := to_rib < cube * 1.0
			var edge := (1.0 - ro) * radius < cube * 2.0
			var y := _rise * (1.0 - pow(ro, 1.7))
			var top := int(floor((y + g0.below) / cube))
			var v := 1 if i % 2 == 0 else 2
			if absf(ro - 0.40) * radius < cube * 0.5:
				v = 3                                                # шов обшивки
			if absf(ro - 0.72) * radius < cube * 0.5 and to_rib > cube * 3.0:
				v = 6                                                # светящаяся полоса
			if edge or rib:
				v = 4
			var vg := grids[i]
			vg.vset(ix, top, iz, v)
			vg.vset(ix, top - 1, iz, 4 if edge or rib else (6 if v == 6 else 3))
			if rib:
				vg.vset(ix, top + 1, iz, 5 if ro < 0.9 else 4)
			if edge:
				vg.vset(ix, top - 2, iz, 4)
				if to_rib < cube * 2.0:
					# наконечник ребра: фонарик под рамой
					vg.vset(ix, top + 1, iz, 4)
					vg.vset(ix, top - 3, iz, 6)
	# распорки от ползунка на ручке к серединам лепестков
	for i in SIDES:
		var dir := Vector3(sin(float(i) * step), 0, cos(float(i) * step))
		grids[i].line(dir * HUB * 0.6 + Vector3.UP * (_rise - 0.36), dir * radius * 0.52 + Vector3.UP * (_rise * 0.66 - cube), 0.0, 0.0, 5)

# втулка: корпус, светящееся кольцо, острый колпачок; под куполом — ползунок с распорками
func _hub(cube: float, cols: Array[Color], mat: Material) -> MeshInstance3D:
	var vg := VoxGrid.new()
	vg.setup(HUB + 0.08, _rise + 0.4, 0.4, cube)
	for lv: Array in [[-0.38, -0.32, 0.09, 4], [-0.10, 0.06, HUB + 0.03, 4], [0.06, 0.06 + cube, HUB, 6], [0.06 + cube, 0.06 + cube * 2.0, HUB - 0.01, 4],
			[0.06 + cube * 2.0, 0.06 + cube * 4.0, 0.06, 5]]:
		var y0: float = _rise + float(lv[0]) + cube * 0.5
		while y0 < _rise + float(lv[1]) + cube * 0.4:
			vg.blob(Vector3(0, vg.pos(0, vg.cell(Vector3(0, y0, 0)).y, 0).y, 0), Vector3(lv[2], cube * 0.4, lv[2]), int(lv[3]), true)
			y0 += cube
	return _mesh_node(vg, cols, mat)

# ручка в кулаке и раздвижной стержень
func _handle(cols: Array[Color], mat: Material) -> void:
	var grip := VoxGrid.new()
	grip.setup(0.08, 0.3, 0.2, GRIP_CUBE)
	for iy in grip.h:
		var y := grip.pos(0, iy, 0).y
		if y < -0.18 or y > 0.26:
			continue
		var r := 0.036
		var v := 4
		if y < -0.14 or absf(y - 0.12) < 0.02:
			r = 0.052                    # пята и гарда
			v = 5
		elif y > 0.13:
			r = 0.03
			v = 6 if y > 0.18 and y < 0.21 else 4
		grip.blob(Vector3(0, y, 0), Vector3(r, GRIP_CUBE * 0.4, r), v)
	add_child(_mesh_node(grip, cols, mat))
	# стержень собран во всю длину: пока зонтик складывается, он сжимается к ладони
	var rod := VoxGrid.new()
	rod.setup(0.05, _length + _rise, 0.0, GRIP_CUBE)
	for iy in rod.h:
		var y := rod.pos(0, iy, 0).y
		if y < 0.2 or y > _length + _rise:
			continue
		var low := y < _length * 0.55    # нижнее колено толще
		var ring := absf(y - _length * 0.55) < 0.03
		var r := 0.04 if ring else (0.03 if low else 0.02)
		rod.blob(Vector3(0, y, 0), Vector3(r, GRIP_CUBE * 0.4, r), 4 if ring else 5)
	_rod = _mesh_node(rod, cols, mat)
	add_child(_rod)

func _mesh_node(vg: VoxGrid, cols: Array[Color], mat: Material) -> MeshInstance3D:
	var cc := {}
	for q in vg.fill:
		var c := cols[vg.g[q]]
		var k := 1.0 if c.a < 1.0 else 1.0 + (float(absi(hash(q)) % 5) - 2.0) * 0.02   # кубики чуть разные
		cc[q] = Color(c.r * k, c.g * k, c.b * k, c.a)
	var half := float(vg.w) * 0.5 * vg.s
	var mi := MeshInstance3D.new()
	mi.mesh = VoxGrid.greedy(vg.g, vg.fill, vg.w, vg.h, vg.s, Vector3(-half, -vg.below, -half), cc, false, mat, 0.08, 0.08, 0.15)
	return mi

## 0 — сложен (лепестки вдоль ручки, ручка короткая), 1 — раскрыт
func pose(k: float) -> void:
	var slide := smoothstep(0.0, 0.6, k)          # сначала выезжает ручка,
	var fan := smoothstep(0.25, 1.0, k)           # следом расходятся лепестки
	var reach := lerpf(0.45, 1.0, slide)
	_head.position.y = (_length + _rise) * reach - _rise
	_rod.scale.y = reach
	for i in _petals.size():
		var a := TAU * float(i) / float(SIDES)
		var turn := Basis(Vector3.UP, a)
		_petals[i].basis = turn * Basis(Vector3.RIGHT, (1.0 - fan) * 1.2) * Basis.from_scale(Vector3(lerpf(0.25, 1.0, fan), 1.0, 1.0)) * turn.inverse()
