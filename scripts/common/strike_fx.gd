class_name StrikeFx
extends Node3D
## ЭФФЕКТЫ УДАРОВ: рисует (когда и где — scripts/dungeon/13f_strike_fx.gd, числа — config/strike_fx.tres).
## Все вещи созданы заранее и берутся по кругу: в бою ничего не создаётся.
## Шейдеры видеокарта готовит под экраном загрузки (warm_list → _fx_list в 13f → ShaderWarm), а не во время первого удара.

const COUNT := {"slash": 8, "streak": 28, "flash": 14, "wave": 6, "motes": 12, "flakes": 6}
const FLAKES := 300   # чешуек с одного побеждённого
const MOTES := 56   # огоньков в одной сетке
## виды (StrikeFxDef.look): кромка, вуаль, нити, ширина вуали, искры
const LOOKS := [
	{"edge": 1.0, "veil": 1.35, "threads": 1.0, "wide": 0.42, "motes": 0.35},
	{"edge": 1.35, "veil": 0.25, "threads": 0.0, "wide": 0.16, "motes": 0.2},
	{"edge": 0.8, "veil": 0.55, "threads": 0.4, "wide": 0.3, "motes": 1.5},
]

var def: StrikeFxDef
var _pool := {}      # вид → [узлы]
var _next := {}      # вид → чья очередь
var _live: Array[Dictionary] = []   # {n, m, kind, t, life, …}

func _init(d: StrikeFxDef) -> void:
	def = d
	for k: String in COUNT:
		var mesh := _mesh(k)
		var sh: Shader = load("res://shaders/fx_%s.gdshader" % k)
		var list := []
		for i in int(COUNT[k]):
			var n := MeshInstance3D.new()
			var m := ShaderMaterial.new()
			m.shader = sh
			m.render_priority = 2 if k == "flash" or k == "motes" else 1
			n.mesh = mesh
			n.material_override = m
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			n.custom_aabb = AABB(Vector3.ONE * -7.0, Vector3.ONE * 14.0)   # форму строит шейдер
			n.visible = false
			add_child(n)
			list.append(n)
		_pool[k] = list
		_next[k] = 0

static func _mesh(k: String) -> ArrayMesh:
	return _dots(MOTES) if k == "motes" else _dots(FLAKES) if k == "flakes" else _strip(48 if k == "slash" or k == "wave" else (12 if k == "streak" else 1))

## всё, что надо подготовить до первого удара: [шейдер, сетка]
static func warm_list() -> Array:
	return COUNT.keys().map(func(k: String) -> Array: return ["res://shaders/fx_%s.gdshader" % k, _mesh(k)])

# полоска из n кусков, вся форма — в шейдере
static func _strip(n: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for i in n + 1:
		for y in 5:
			uv.append(Vector2(float(i) / n, float(y) / 4.0))
			v.append(Vector3(uv[-1].x - 0.5, uv[-1].y - 0.5, 0))
	for i in n:
		for y in 4:
			var a := i * 5 + y
			ix.append_array([a, a + 1, a + 5, a + 1, a + 6, a + 5])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func _dots(n: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	for i in n:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(Vector3(c.x - 0.5, c.y - 0.5, 0))
			uv.append(c)
			uv2.append(Vector2((float(i) + 0.5) / n, 0))
		ix.append_array([i * 4, i * 4 + 1, i * 4 + 2, i * 4, i * 4 + 2, i * 4 + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func look() -> Dictionary:
	return LOOKS[clampi(def.look, 0, LOOKS.size() - 1)]

func _take(kind: String, life: float, col: Color) -> Dictionary:
	var list: Array = _pool[kind]
	var n: MeshInstance3D = list[_next[kind]]
	_next[kind] = (int(_next[kind]) + 1) % list.size()
	for i in range(_live.size() - 1, -1, -1):
		if _live[i]["n"] == n:
			_live.remove_at(i)
	var m := n.material_override as ShaderMaterial
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("glow", def.glow)
	m.set_shader_parameter("seed", randf())
	n.visible = true
	var f := {"n": n, "m": m, "kind": kind, "t": 0.0, "life": maxf(0.02, life)}
	_live.append(f)
	return f

# ───── ЧТО УМЕЕТ ─────

## дуга. basis: z — куда бьёт, x — куда идёт взмах. Клинок ведёт игра: пишет "head" (0…1), в конце зовёт let_go
func slash(at: Transform3D, radius: float, a0: float, a1: float, col: Color) -> Dictionary:
	var f := _take("slash", 999.0, col)
	(f["n"] as Node3D).global_transform = at
	var m: ShaderMaterial = f["m"]
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("a0", a0)
	m.set_shader_parameter("a1", a1)
	for p: String in ["edge", "veil", "threads", "wide"]:
		m.set_shader_parameter(p, look()[p])
	m.set_shader_parameter("head", 0.02)
	m.set_shader_parameter("melt", 0.0)
	return f

## укол: полоса от at вперёд по dir
func stab(at: Vector3, dir: Vector3, length: float, width: float, col: Color) -> Dictionary:
	var f := _take("streak", 999.0, col)
	f["from"] = at
	f["dir"] = dir.normalized()
	f["len"] = length
	var m: ShaderMaterial = f["m"]
	m.set_shader_parameter("width", width)
	_beam(m)
	m.set_shader_parameter("melt", 0.0)
	lead(f, 0.05)
	return f

func lead(f: Dictionary, k: float) -> void:
	if not owns(f):
		return
	var m: ShaderMaterial = f["m"]
	if f["kind"] == "slash":
		m.set_shader_parameter("head", clampf(k, 0.02, 1.0))
	else:
		var l := maxf(0.05, float(f["len"]) * k)
		_aim(f["n"], (f["from"] as Vector3) + (f["dir"] as Vector3) * l, f["dir"])
		m.set_shader_parameter("len", l)

func shift(f: Dictionary, by: Vector3) -> void:
	if owns(f):
		if f.has("from"):
			f["from"] = (f["from"] as Vector3) + by
		else:
			(f["n"] as Node3D).global_position += by

## взмах кончился: след тает
func let_go(f: Dictionary, stay: float) -> void:
	if owns(f) and not f.has("melt"):
		f["melt"] = true
		f["t"] = 0.0
		f["life"] = maxf(0.02, stay)

func owns(f: Dictionary) -> bool:
	return not f.is_empty() and _live.any(func(x: Dictionary) -> bool: return is_same(x, f))

func _beam(m: ShaderMaterial) -> void:
	m.set_shader_parameter("veil", look()["veil"])
	m.set_shader_parameter("threads", look()["threads"])

## вспышка света; turn — наклон длинной иглы на экране, ring — яркость кольца
func flash(at: Vector3, size: float, life: float, col: Color, turn := 0.0, ring := 0.5, needle := 1.0, haze := 1.0) -> void:
	var f := _take("flash", life, col)
	(f["n"] as Node3D).global_position = at
	var m: ShaderMaterial = f["m"]
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("near", minf(0.9, size * 0.7))
	m.set_shader_parameter("turn", turn)
	m.set_shader_parameter("ring", ring)
	m.set_shader_parameter("needle", needle)
	m.set_shader_parameter("haze", haze)
	m.set_shader_parameter("age", 0.0)

## искры. mode: 0 — с дуги (a0, a1), 1 — из точки, 2 — с круга на земле; k — сколько, доля сетки
func motes(at: Transform3D, mode: int, radius: float, k: float, life: float, col: Color, size := 0.07, a0 := 0.0, a1 := 1.0) -> Dictionary:
	k *= def.motes * float(look()["motes"])
	if k <= 0.01:
		return {}
	var f := _take("motes", life, col)
	(f["n"] as Node3D).global_transform = at
	var m: ShaderMaterial = f["m"]
	for p: Array in [["mode", mode], ["radius", radius], ["amount", minf(1.0, k)], ["life", life], ["size", size], ["a0", a0], ["a1", a1], ["t", 0.0]]:
		m.set_shader_parameter(p[0], p[1])
	return f

func wave(at: Vector3, radius: float, tall: float, life: float, col: Color) -> void:
	var f := _take("wave", life, col)
	(f["n"] as Node3D).global_position = at
	var m: ShaderMaterial = f["m"]
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("tall", tall)
	m.set_shader_parameter("age", 0.0)

## чешуйки с побеждённого: style 0 — лепестки, 1 — пепел. at — подошва, body — половина ширины и рост, melt — за сколько секунд тает тело (MeltAway)
func flakes(at: Vector3, body: Vector2, melt: float, wind: Vector3, style: int, col: Color) -> void:
	var f := _take("flakes", melt + 1.4, col)
	(f["n"] as Node3D).global_position = at
	var m: ShaderMaterial = f["m"]
	for p: Array in [["style", style], ["body", body], ["melt", melt], ["wind", wind], ["t", 0.0]]:
		m.set_shader_parameter(p[0], p[1])

## хвост за летящим: держится за node, пока тот жив, потом тает
func trail(node: Node3D, width: float, length: float, col: Color) -> void:
	var f := _take("streak", 999.0, col)
	f["on"] = node
	f["was"] = node.global_position
	f["way"] = 0.0
	f["len"] = length
	var m: ShaderMaterial = f["m"]
	m.set_shader_parameter("width", width)
	_beam(m)
	m.set_shader_parameter("melt", 0.0)
	(f["n"] as Node3D).visible = false

static func _aim(n: Node3D, at: Vector3, dir: Vector3) -> void:
	n.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT), at)

# ───── КАЖДЫЙ КАДР ─────

func tick(delta: float) -> void:
	for i in range(_live.size() - 1, -1, -1):
		var f := _live[i]
		var n: MeshInstance3D = f["n"]
		var m: ShaderMaterial = f["m"]
		f["t"] = float(f["t"]) + delta
		var k := float(f["t"]) / float(f["life"])
		if f.has("on"):
			var on: Variant = f["on"]
			if is_instance_valid(on) and not (on as Node).is_queued_for_deletion():
				var at := (on as Node3D).global_position
				var d := at - (f["was"] as Vector3)
				if d.length() > 0.02:
					f["was"] = at
					f["way"] = float(f["way"]) + d.length()
					_aim(n, at, d.normalized())
					m.set_shader_parameter("len", minf(float(f["way"]), float(f["len"])))
					n.visible = true
				continue
			f.erase("on")
			let_go(f, 0.35)
			continue
		if k >= 1.0:
			n.visible = false
			_live.remove_at(i)
			continue
		match String(f["kind"]):
			"slash", "streak":
				if f.has("melt"):
					m.set_shader_parameter("melt", k)
			"motes", "flakes":
				m.set_shader_parameter("t", f["t"])
			"wave", "flash":
				m.set_shader_parameter("age", k)

func clear() -> void:
	for f in _live:
		(f["n"] as Node3D).visible = false
	_live.clear()
