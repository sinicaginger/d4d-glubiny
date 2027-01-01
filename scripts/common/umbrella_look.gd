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
	if AnimeBuild.on():
		_smooth(radius, color, glow_color, glow)
		pose(1.0)
		return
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

# ───── АНИМЕ-ВИД (галочка things в config/anime.tres) ─────

const GOLD := Color(0.93, 0.73, 0.36)
const STEEL := Color(0.80, 0.83, 0.90)

# тканевый купол: клинья двух тонов провисают между золотыми спицами, край волной, светящаяся лента. Петли те же, что у кубиков
func _smooth(R: float, color: Color, glow_color: Color, glow: float) -> void:
	var mat := AnimePlant.mat().duplicate() as ShaderMaterial
	mat.set_shader_parameter("glow", glow * 0.8)
	_head = Node3D.new()
	_head.name = "Head"
	add_child(_head)
	var step := TAU / float(SIDES)
	var far := R * 1.05
	var at := func(ro: float, f: float, up: float) -> Vector3:       # f: −1…1 поперёк клина
		var mid := cos(f * PI * 0.5)
		var r := maxf(HUB * 0.6, ro * far * (1.0 - 0.075 * mid * ro * ro))
		return Vector3(sin(f * step * 0.5) * r, _rise * (1.0 - pow(ro, 1.7)) - R * 0.035 * mid * sin(PI * minf(ro * 0.9, 1.0)) + up, cos(f * step * 0.5) * r)
	for i in SIDES:
		var p := AnimePlant.new()
		var col := color if i % 2 == 0 else color.lerp(Color.WHITE, 0.5)
		var light := Color.WHITE.lerp(color, 0.12)
		for side: float in [1.0, -1.0]:                              # лицо и подкладка
			var q := p.v.size()
			for a in 13:
				var ro := float(a) / 12.0
				for b in 9:
					var f := float(b) / 4.0 - 1.0
					var o: Vector3 = at.call(ro, f, 0.0 if side > 0.0 else -0.012)
					var du: Vector3 = at.call(ro + 0.03, f, 0.0) - at.call(maxf(ro - 0.03, 0.0), f, 0.0)
					var dv: Vector3 = at.call(ro, f + 0.05, 0.0) - at.call(ro, f - 0.05, 0.0)
					var nn := dv.cross(du).normalized()
					if nn.y < 0.0:
						nn = -nn
					var c := col if side > 0.0 else col.darkened(0.12)
					p._put(o, nn * side, c.darkened(0.1 * (1.0 - ro)), 0.0, Vector2(0, 0.6))
					if a > 0 and b > 0:
						var k := q + a * 9 + b
						p.ix.append_array([k - 10, k - 9, k, k - 10, k, k - 1] if side > 0.0 else [k - 10, k, k - 9, k - 10, k - 1, k])
		var line := func(ro: float, up: float, f0: float, f1: float) -> PackedVector3Array:
			var out := PackedVector3Array()
			for b in 9:
				out.append(at.call(ro, lerpf(f0, f1, float(b) / 8.0), up))
			return out
		p._stem(line.call(1.0, -0.004, -1.0, 1.0), R * 0.013, light, 0.0)          # кайма
		p.kind = AnimePlant.PETAL                                               # светящаяся лента
		p.shine = 1.0
		for up: float in [0.006, -0.018]:
			p._sheet(line.call(0.74, up, -0.86, 0.86), Vector3(0, -0.45, 1).normalized(), PackedFloat32Array([0.4, 1, 1, 1, 1, 1, 1, 1, 0.4].map(func(e: float) -> float: return e * R * 0.014)), glow_color, glow_color, 0.0, 0.0, 0.0)
		p.kind = AnimePlant.BODY
		p.shine = 0.0
		var rib := PackedVector3Array()
		for a in 9:
			rib.append(at.call(float(a) / 8.0, 1.0, 0.006))
		p._stem(rib, R * 0.012, GOLD, 0.0)
		var tip: Vector3 = at.call(1.0, 1.0, 0.0)
		p._ball(tip, R * 0.024, GOLD, 0.0)
		p._stem(PackedVector3Array([Vector3(0, _rise - 0.34, HUB * 0.5), at.call(0.5, 0.0, -0.02)]), 0.008, STEEL, 0.0)     # распорка
		var hinge := Node3D.new()
		hinge.name = "Petal%d" % i
		var turn := Basis(Vector3.UP, float(i) * step)
		hinge.position = turn * Vector3(0, _rise, HUB)
		_head.add_child(hinge)
		var mi := MeshInstance3D.new()
		mi.mesh = p.done()
		mi.material_override = mat
		mi.transform = Transform3D(turn, -hinge.position)
		hinge.add_child(mi)
		_petals.append(hinge)
	var hub := AnimePlant.new()
	hub._lathe(Vector3(0, _rise, 0), Vector3.UP, [Vector2(0.0, -0.05), Vector2(HUB * 0.8, -0.05), Vector2(HUB * 0.85, 0.0), Vector2(HUB * 0.72, 0.035), Vector2(0.035, 0.055), Vector2(0.03, 0.09), Vector2(0.045, 0.115), Vector2(0.03, 0.15), Vector2(0.008, 0.25), Vector2(0.0, 0.26)], [GOLD.darkened(0.2), GOLD, GOLD, GOLD.lightened(0.15)], 20, 0.0)
	hub._lathe(Vector3(0, _rise - 0.36, 0), Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.05, 0.0), Vector2(0.055, 0.03), Vector2(0.05, 0.06), Vector2(0.0, 0.06)], [STEEL], 14, 0.0)
	_head.add_child(_part(hub, mat))
	var wood := Color(0.56, 0.35, 0.22)
	var grip := AnimePlant.new()
	grip._lathe(Vector3.ZERO, Vector3.UP, [Vector2(0.024, -0.16), Vector2(0.034, -0.12), Vector2(0.034, 0.1), Vector2(0.028, 0.14)], [wood.darkened(0.15), wood, wood, wood.lightened(0.1)], 14, 0.0)
	grip._lathe(Vector3(0, 0.15, 0), Vector3.UP, [Vector2(0.02, -0.02), Vector2(0.043, -0.012), Vector2(0.046, 0.0), Vector2(0.043, 0.014), Vector2(0.02, 0.03)], [GOLD], 16, 0.0)
	var bend := PackedVector3Array()                                            # крючок ручки
	for i in 11:
		var a := PI * float(i) / 10.0
		bend.append(Vector3(0.055 * (1.0 - cos(a)), -0.15 - 0.065 * sin(a), 0))
	grip._stem(bend, 0.028, wood, 0.0)
	grip._ball(bend[-1], 0.021, GOLD, 0.0)
	add_child(_part(grip, mat))
	var rod := AnimePlant.new()
	var top := _length + _rise
	rod._lathe(Vector3.ZERO, Vector3.UP, [Vector2(0.018, 0.16), Vector2(0.018, _length * 0.54)], [STEEL.darkened(0.1), STEEL], 12, 0.0)
	rod._lathe(Vector3(0, _length * 0.55, 0), Vector3.UP, [Vector2(0.018, -0.03), Vector2(0.027, -0.02), Vector2(0.027, 0.02), Vector2(0.014, 0.03)], [GOLD], 12, 0.0)
	rod._lathe(Vector3.ZERO, Vector3.UP, [Vector2(0.013, _length * 0.56), Vector2(0.013, top)], [STEEL], 10, 0.0)
	_rod = _part(rod, mat)
	add_child(_rod)

func _part(p: AnimePlant, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = p.done()
	mi.material_override = mat
	return mi
