class_name LampLook
extends RefCounted
## ФОНАРЬ НА ПАЛКЕ: облики и прыжок на одной ноге. Кубики собирает shape(), стекло и огонь — fit(), движение считает step() для CreatureLook.
## Лица нет, живой он только в движении. Прыгает как на пружинящей палке: приземлился, присел, качнулся через опору вперёд и оттолкнулся.
## Опора в это время стоит на месте, а не скользит. Голова качается сама по себе, маятником: у «С крючком» свободно висит, у уличного только кивает.
## Огонёк за стеклом настоящий: тянется вверх, как ни наклони фонарь, и отстаёт от рывков.

const STREET := 13      # уличный: чугунный столбик, гранёное стекло кверху шире
const HOOK := 14        # с крючком: посох с кованым крюком, фонарик висит и качается
const FINE := 0.0175    # кубик вдвое мельче, чем у существ: тонкая ковка
const CROUCH := 0.3     # какую часть прыжка стоит на земле

## сложенная палка: доля своей длины. Висячему фонарику нужно место до земли
static func folded(f: int) -> float:
	return 0.6 if f == HOOK else 0.34

static func has(f: int) -> bool:
	return f == STREET or f == HOOK

# состояние прыжка
var ph := 0.0               # 0…1: сначала на земле, потом в воздухе
var hop := false
var fold := 0.0             # 1 — палка сложена, как подзорная труба: сидит в машине, на птице, у костра
var bow := 0.0              # поклон, 1 → 0
var ran := 0.0              # сколько секунд уже прыгает
var sw := Vector2.ZERO      # куда качнуло голову: x — вперёд-назад, y — вбок
var sv := Vector2.ZERO
var last_v := 0.0
var foot := 0.0

# ───── КУБИКИ ─────
# краски: 1 — дерево, 2 — латунь, 5 — чугун, 6 — тёмное дерево

static func _ring(d: Dictionary, y: int, r: float, v: int, at := Vector2.ZERO) -> void:
	var n := int(ceil(r)) + 1
	for z in range(-n, n):
		for x in range(-n, n):
			if Vector2(x + 0.5, z + 0.5).length() <= r:
				d[Vector3i(x + int(at.x), y, z + int(at.y))] = v

# квадратная плита с полустороной r
static func _slab(d: Dictionary, y: int, r: int, v: int, z0 := 0) -> void:
	for z in range(-r, r):
		for x in range(-r, r):
			d[Vector3i(x, y, z + z0)] = v

# рамка: только край плиты
static func _rim(d: Dictionary, y: int, r: int, v: int, z0 := 0) -> void:
	for i in range(-r, r):
		for q: Vector2i in [Vector2i(i, -r), Vector2i(i, r - 1), Vector2i(-r, i), Vector2i(r - 1, i)]:
			d[Vector3i(q.x, y, q.y + z0)] = v

static func _posts(d: Dictionary, y: int, r: int, v: int, z0 := 0) -> void:
	for x: int in [-r, r - 1]:
		for z: int in [-r, r - 1]:
			d[Vector3i(x, y, z + z0)] = v

# свеча под огоньком
static func _candle(h: Dictionary, y: int, tall: int, z0 := 0) -> void:
	_ring(h, y, 2.3, 2, Vector2(0, z0))
	for i in tall:
		_ring(h, y + 1 + i, 1.5, 8, Vector2(0, z0))

# стекло: низ, верх (y), полустороны внизу и вверху, где середина по z. Огонёк — где фитиль
static func _panes(form: int) -> Dictionary:
	if form == STREET:
		return {"y0": 71.0, "y1": 92.0, "r0": 5.5, "r1": 9.5, "z": 0.0, "fire": 76.0, "k": 1.25}
	return {"y0": 47.0, "y1": 64.0, "r0": 6.5, "r1": 6.5, "z": -12.0, "fire": 51.5, "k": 1.0}

# b — палка, h — голова с огнём; вернёт, где голова крепится
static func shape(form: int, b: Dictionary, h: Dictionary) -> Vector3i:
	if form == STREET:
		# литая опора: ступенями сужается, с желобками
		for y in range(0, 3):
			_ring(b, y, 7.4 - y * 0.5, 5)
		for y in range(3, 15):
			_ring(b, y, 2.6 + 3.2 * pow(1.0 - (y - 3) / 12.0, 1.6), 5)
		for y in range(15, 64):
			_ring(b, y, 1.5, 5)
		for q: Array in [[3, 5.9, 2], [15, 3.3, 5], [16, 3.3, 2], [17, 2.4, 5], [36, 2.4, 5], [37, 2.9, 2], [38, 2.4, 5], [58, 2.4, 5], [59, 3.0, 2], [60, 2.4, 5]]:
			_ring(b, q[0], q[1], q[2])
		# перекладина для лесенки фонарщика
		for x in range(-9, 9):
			b[Vector3i(x, 55, 0)] = 5
			b[Vector3i(x, 55, -1)] = 5
		for sx: int in [-11, 9]:
			BirdLook._brick(b, Vector3i(sx, 54, -1), Vector3i(sx + 2, 57, 1), 2)
		# чаша и четыре кованые лапки держат фонарь
		for y in range(64, 67):
			_ring(h, y, 1.6 + (y - 64) * 0.8, 5)
		for i in 5:
			for x: int in [-2 - i, 1 + i]:
				for z: int in [-2 - i, 1 + i]:
					h[Vector3i(x, 64 + i, z)] = 5
					h[Vector3i(x, 65 + i, z)] = 5
		_slab(h, 69, 7, 5)
		_slab(h, 70, 6, 2)
		var p := _panes(form)
		for y in range(71, 92):
			_posts(h, y, int(round(lerpf(6.0, 10.0, (y - 71) / 21.0))), 5)
		_rim(h, 86, 9, 5)      # перекладинка на стекле
		_candle(h, 71, 3)
		_rim(h, 92, 10, 5)
		_rim(h, 92, 11, 5)
		_rim(h, 93, 12, 2)
		# крыша вогнутая, наверху дымник с прорезями и шишечка
		for i in 9:
			var r := int(round(3.0 + 8.0 * pow(1.0 - i / 8.0, 1.5)))
			_slab(h, 93 + i, r, 5)
		_rim(h, 93, 12, 2)
		for sx: int in [-12, 11]:
			for sz: int in [-12, 11]:
				h[Vector3i(sx, 94, sz)] = 2
		for y in range(102, 105):
			_posts(h, y, 3, 5)
			_ring(h, y, 1.5, 5)
		_slab(h, 105, 4, 5)
		_slab(h, 106, 3, 5)
		_ring(h, 107, 1.0, 2)
		_ring(h, 108, 1.6, 2)
		_ring(h, 109, 1.0, 2)
		return Vector3i(0, 64, 0)
	# ПОСОХ: чуть кривой, снизу железный наконечник, наверху дерево кончается и продолжается кованым крюком
	for i in 90:
		var y := float(i) * 0.8
		var at := _staff(y)
		CreatureLook._b(b, at.x, y, at.z, lerpf(1.9, 1.5, y / 72.0), 1.2, lerpf(1.9, 1.5, y / 72.0), 1)
	for c: Vector3i in b.keys():      # волокна и сучки
		if posmod(hash(Vector2i(c.x, c.z)) + c.y / 9, 5) == 0:
			b[c] = 6
	for y in range(0, 8):
		_ring(b, y, 2.6 - 0.1 * absf(y - 5.0) if y > 2 else 3.4 - y * 0.3, 5)
	for y: int in [40, 41, 68, 69, 70, 71, 72]:
		var at := _staff(y)
		_ring(b, y, 2.7, 2 if y in [40, 41, 70] else 5, Vector2(round(at.x), round(at.z)))
	var t0 := _staff(72)
	var top := Vector3(round(t0.x), 78, round(t0.z))
	for y in range(72, 79):
		_dot(b, Vector3(top.x, y, top.z))
	var z1 := -12.0      # над чем висит
	var r := (top.z - z1) * 0.5
	for i in 61:
		var a := i / 60.0 * PI
		_dot(b, Vector3(top.x, top.y + sin(a) * r, top.z - r + cos(a) * r))
	for i in 25:      # кончик крюка завёрнут, на нём кольцо
		var a := i / 24.0 * PI * 0.85
		_dot(b, Vector3(top.x, 78.0 - sin(a) * 2.4, z1 - 2.4 + cos(a) * 2.4))
	for i in 49:      # завиток под крюком
		var a := i / 48.0 * TAU * 1.1
		var q := lerpf(3.8, 1.2, i / 48.0)
		_dot(b, Vector3(top.x, 77.0 + sin(a + 0.4) * q, top.z - 4.6 + cos(a + 0.4) * q), 1)
	# ФОНАРИК: как тёплый, что плывёт у плеча, только ковка тоньше
	var z := int(z1)
	for i in 20:      # кольцо
		var a := i / 20.0 * TAU
		h[Vector3i(int(floor(cos(a) * 2.6)), int(floor(75.5 + sin(a) * 2.6)), z)] = 2
	_ring(h, 72, 1.5, 5, Vector2(0, z))
	_slab(h, 71, 2, 5, z)
	for y in range(68, 71):      # дымник с прорезями
		_slab(h, y, 3, 5, z)
		if y == 69:
			for x: int in [-1, 0]:
				h.erase(Vector3i(x, y, z - 3))
				h.erase(Vector3i(x, y, z + 2))
				h.erase(Vector3i(-3, y, z + x))
				h.erase(Vector3i(2, y, z + x))
	_slab(h, 67, 5, 5, z)
	_slab(h, 66, 7, 5, z)
	_slab(h, 65, 8, 5, z)
	_rim(h, 65, 8, 2, z)
	for y in range(47, 65):
		_posts(h, y, 7, 5, z)
	_rim(h, 64, 7, 5, z)
	_rim(h, 60, 7, 5, z)
	_slab(h, 46, 7, 5, z)
	_slab(h, 45, 8, 5, z)
	_rim(h, 45, 8, 2, z)
	_slab(h, 44, 6, 5, z)
	for x: int in [-6, 4]:      # ножки
		for zz: int in [-6, 4]:
			BirdLook._brick(h, Vector3i(x, 43, z + zz), Vector3i(x + 2, 44, z + zz + 2), 2)
	_candle(h, 47, 2, z)
	return Vector3i(0, 77, z)

static func _staff(y: float) -> Vector3:
	return Vector3(sin(y * 0.075) * 0.9, y, cos(y * 0.06) * 0.7 - 0.7 + 7.0 * smoothstep(12.0, 74.0, y))

# прут толщиной в два кубика
static func _dot(d: Dictionary, c: Vector3, n := 2) -> void:
	for x in range(-1, n - 1):
		for y in n:
			for z in n:
				d[Vector3i(int(round(c.x)) + x, int(round(c.y)) + y, int(round(c.z)) + z)] = 5

# ───── СТЕКЛО И ОГОНЬ ─────

static var _made := {}      # облик → [стекло, огонёк]
static var _glow_tex: GradientTexture2D
var glass: StandardMaterial3D
var fire: StandardMaterial3D
var halo: StandardMaterial3D
var tongue: Node3D
var lean := Vector2.ZERO     # куда клонится огонёк
var lv := Vector2.ZERO

# языки из кубиков: снизу светлый, к кончику и краям рыжий
static func _flame_mesh() -> Mesh:
	var c := {}
	for y in 13:
		var r := 2.7 * sin(clampf((y + 2.0) / 9.0, 0.0, 1.0) * PI * 0.62) if y < 6 else 2.6 * pow(1.0 - (y - 6) / 7.5, 0.8)
		for z in range(-3, 3):
			for x in range(-3, 3):
				var l := Vector2(x + 0.5, z + 0.5).length()
				if l <= maxf(r, 0.75):
					var edge := maxf(minf(absf(x + 0.5), absf(z + 0.5)) * 0.35, (y - 3.0) / 9.0) + 0.12 * (posmod(hash(Vector3i(x, y, z)), 3) - 1)
					c[Vector3i(x, y, z)] = 1 if edge < 0.3 else (2 if edge < 0.62 else 3)
	return BirdLook._mesh(c, Vector3i.ZERO, [Color.BLACK, Color(1, 0.93, 0.62), Color(1, 0.7, 0.24), Color(1, 0.42, 0.09)], FINE)

# четыре стекла: в середине прозрачнее, у рамок гуще
static func _glass_mesh(p: Dictionary, at: Vector3) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var n := Vector3.FORWARD.rotated(Vector3.UP, i * PI * 0.5)
		var u := n.cross(Vector3.UP)
		var q: Array[Vector3] = []
		for e: Array in [[-1, "y0", "r0"], [1, "y0", "r0"], [1, "y1", "r1"], [-1, "y1", "r1"]]:
			var r: float = p[e[2]]
			q.append((n * r + u * r * float(e[0]) + Vector3(0, p[e[1]], p["z"]) - at) * FINE)
		var mid := (q[0] + q[1] + q[2] + q[3]) * 0.25
		for k in 4:
			for v: Array in [[mid, 0.35], [q[k], 1.0], [q[(k + 1) % 4], 1.0]]:
				st.set_normal(n)
				st.set_color(Color(1, 1, 1, v[1]))
				st.add_vertex(v[0])
	return st.commit()

## повесить в голову стекло, огонёк и сияние вокруг него
func fit(lk: CreatureLook) -> void:
	var f := lk.def.form
	var h: MeshInstance3D = lk.parts["head"]
	var at := h.position / FINE
	var p := _panes(f)
	if not _made.has(f):
		_made[f] = [_glass_mesh(p, at), _flame_mesh()]
	glass = StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.vertex_color_use_as_albedo = true
	glass.roughness = 0.12
	glass.emission_enabled = true
	glass.emission = lk.def.glow
	_hang(h, _made[f][0], glass)
	tongue = Node3D.new()
	tongue.position = (Vector3(0, p["fire"], p["z"]) - at) * FINE
	h.add_child(tongue)
	fire = StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.vertex_color_use_as_albedo = true
	fire.vertex_color_is_srgb = true
	_hang(tongue, _made[f][1], fire).scale = Vector3.ONE * float(p["k"])
	if _glow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.3))
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = g
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
	halo = StandardMaterial3D.new()
	halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo.albedo_texture = _glow_tex
	halo.disable_fog = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 44.0 * FINE
	var ho := _hang(tongue, q, halo)
	ho.position.y = 6.0 * FINE
	ho.name = "Shadow"      # без обводки

func _hang(to: Node3D, m: Mesh, mt: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 120.0
	to.add_child(mi)
	return mi

## огонь живёт: дрожит, тянется вверх, отстаёт от рывков. night — насколько он сейчас нужен, 0…1
func burn(lk: CreatureLook, delta: float, tilt: float, night: float) -> void:
	if tongue == null:
		return
	var t := lk._t
	var left := minf(delta, 0.1)
	var to := Vector2(-tilt - sw.x, -sw.y) - sv * 0.13
	while left > 0.0:
		var dt := minf(left, 0.016)
		left -= dt
		lv += ((to - lean) * 120.0 - lv * 11.0) * dt
		lean += lv * dt
	lean = lean.limit_length(0.75)
	var w := sin(t * 11.0) * 0.5 + sin(t * 17.3 + 1.0) * 0.3 + sin(t * 5.1) * 0.4
	tongue.rotation = Vector3(lean.x + 0.05 * sin(t * 7.3), t * 0.6, lean.y + 0.05 * sin(t * 6.1 + 2.0))
	tongue.rotation_order = EULER_ORDER_XZY
	tongue.scale = Vector3(1.0 - 0.06 * w, (1.0 + 0.13 * w) * (1.25 if lk.cheer > 0.0 else 1.0) * (1.0 - 0.35 * lk.doze), 1.0 - 0.06 * w)
	var g := lk.def.glow
	fire.albedo_color = Color.WHITE * (1.0 + 0.7 * night + 0.06 * w)
	glass.albedo_color = Color(g.lerp(Color.WHITE, 0.15), 0.2)
	glass.emission_energy_multiplier = lk.def.glow_power * (0.12 + 0.75 * night) * (1.0 + 0.08 * w)
	halo.albedo_color = Color(g.r, g.g, g.b, 1.0) * (0.1 + 0.36 * night) * (1.0 + 0.08 * w)

# ───── ДВИЖЕНИЕ ─────

## вернёт позу тела: y — высота, off — где опора относительно середины (вперёд — плюс), tilt — наклон, s — сжатие
func step(lk: CreatureLook, delta: float, v: float) -> Dictionary:
	fold = move_toward(fold, 0.0, delta * 3.5)
	bow = maxf(0.0, bow - delta / 1.3)
	var go := v > 0.25 or lk.cheer > 0.0
	if go and not hop:
		hop = true
		ph = 0.0
	if hop:
		var was := ph
		ph += delta * lerpf(1.75, 2.9, clampf(v / 9.0, 0.0, 1.0))
		ran += delta
		if was < CROUCH and ph >= CROUCH:
			sv.x += 1.0
		if ph >= 1.0:      # приземлился
			ph -= 1.0
			sv += Vector2(-2.4 - 0.15 * minf(v, 8.0), randf_range(-1.8, 1.8))
			if not go:
				hop = false
				ph = 0.0
				if ran > 2.5:      # пришли — поклонился
					bow = 1.0
				ran = 0.0
	var out := {"y": 0.0, "off": 0.0, "tilt": 0.0, "s": 1.0}
	var reach := clampf(v * CROUCH / lerpf(1.75, 2.9, clampf(v / 9.0, 0.0, 1.0)), 0.0, 0.8) * 0.5
	foot = lerpf(foot, reach, minf(1.0, delta * 6.0))
	if hop and ph < CROUCH:
		var q := ph / CROUCH
		out["s"] = 1.0 - 0.15 * sin(q * PI)
		out["off"] = lerpf(foot, -foot, q)
	elif hop:
		var q := (ph - CROUCH) / (1.0 - CROUCH)
		out["y"] = 4.0 * q * (1.0 - q) * (0.34 + 0.045 * minf(v, 9.0)) * sqrt(maxf(0.4, lk._size()))
		out["s"] = 1.0 + 0.05 * sin(q * PI)
		out["off"] = lerpf(-foot, foot, smoothstep(0.0, 1.0, q))
	# опора позади — наклонён вперёд, впереди — откинут
	out["tilt"] = clampf(float(out["off"]) / maxf(0.6, lk.top) * 1.1, -0.35, 0.35) - 0.5 * sin(bow * PI) - 0.16 * lk.eat + sin(lk._t * 1.1) * 0.02
	swing(lk, delta, float(out["tilt"]), v)
	return out

## голова-маятник. tilt — наклон палки: висячая остаётся отвесной
func swing(lk: CreatureLook, delta: float, tilt: float, v: float) -> void:
	var free := lk.def.form == HOOK
	var push := clampf((v - last_v) / maxf(delta, 0.004), -14.0, 14.0)
	last_v = v
	var k := 24.0 if free else 90.0
	var to := Vector2(-tilt if free else -0.3 * tilt, 0.0)
	var amp := 1.0 if free else 0.35
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 0.016)
		left -= dt
		sv += ((to - sw) * k - sv * (1.5 if free else 7.0) + Vector2(push * 0.5 + sin(lk._t * 1.3) * 1.1, cos(lk._t * 0.9) * 1.3) * amp) * dt
		sw += sv * dt
	if free and sw.x < -0.33:      # стукнулся о посох и отскочил
		sw.x = -0.33
		sv.x = absf(sv.x) * 0.45
	if sw.length() > 1.0:
		sw = sw.limit_length(1.0)
		sv *= 0.5
