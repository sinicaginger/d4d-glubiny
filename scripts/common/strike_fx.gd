class_name StrikeFx
extends Node3D
## ЭФФЕКТЫ УДАРОВ: рисует (когда и где — scripts/dungeon/13e_strike_fx.gd, числа — config/strike_fx.tres).
## Все вещи созданы заранее и берутся по кругу: в бою ничего не создаётся. Первые кадры они стоят крошечными за спиной камеры —
## видеокарта готовит шейдеры до первого удара, а не во время него.

const COUNT := {"slash": 6, "streak": 28, "star": 26, "wave": 6}
const WARM := 40   # кадров

var def: StrikeFxDef
var _pool := {}      # вид → [узлы]
var _next := {}      # вид → чья очередь
var _live: Array[Dictionary] = []   # {n, m, kind, t, life, …}
var _warm := WARM

func _init(d: StrikeFxDef) -> void:
	def = d
	for k: String in COUNT:
		var mesh := _strip(48) if k == "slash" or k == "wave" else _strip(12 if k == "streak" else 1)
		var sh: Shader = load("res://shaders/fx_%s.gdshader" % k)
		var list := []
		for i in int(COUNT[k]):
			var n := MeshInstance3D.new()
			var m := ShaderMaterial.new()
			m.shader = sh
			m.render_priority = 2 if k == "star" else 1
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

func _take(kind: String, life: float, col: Color, rim: Color) -> Dictionary:
	var list: Array = _pool[kind]
	var n: MeshInstance3D = list[_next[kind]]
	_next[kind] = (int(_next[kind]) + 1) % list.size()
	for i in range(_live.size() - 1, -1, -1):
		if _live[i]["n"] == n:
			_live.remove_at(i)
	var m := n.material_override as ShaderMaterial
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("rim", rim)
	m.set_shader_parameter("glow", def.glow)
	m.set_shader_parameter("pixel", def.pixel)
	m.set_shader_parameter("seed", randf())
	n.visible = true
	var f := {"n": n, "m": m, "kind": kind, "t": 0.0, "life": maxf(0.02, life)}
	_live.append(f)
	return f

static func dark(c: Color) -> Color:
	return Color.from_hsv(c.h, clampf(c.s * 1.25 + 0.15, 0.0, 1.0), c.v * 0.45)

# ───── ЧТО УМЕЕТ ─────

## дуга. basis: z — куда бьёт, x — куда идёт взмах. Клинок ведёт игра: пишет "head" (0…1), в конце зовёт let_go
func slash(at: Transform3D, radius: float, a0: float, a1: float, thick: float, col: Color, rim: Color) -> Dictionary:
	var f := _take("slash", 999.0, col, rim)
	(f["n"] as Node3D).global_transform = at
	var m: ShaderMaterial = f["m"]
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("a0", a0)
	m.set_shader_parameter("a1", a1)
	m.set_shader_parameter("thick", thick)
	m.set_shader_parameter("head", 0.02)
	m.set_shader_parameter("tail", 0.0)
	m.set_shader_parameter("melt", 0.0)
	return f

## укол: полоса от at вперёд по dir
func stab(at: Vector3, dir: Vector3, length: float, width: float, col: Color, rim: Color) -> Dictionary:
	var f := _take("streak", 999.0, col, rim)
	f["from"] = at
	f["dir"] = dir.normalized()
	f["len"] = length
	var m: ShaderMaterial = f["m"]
	m.set_shader_parameter("width", width)
	m.set_shader_parameter("nose", 0.22)
	m.set_shader_parameter("melt", 0.0)
	lead(f, 0.05)
	return f

func lead(f: Dictionary, k: float) -> void:
	if not owns(f):
		return
	var m: ShaderMaterial = f["m"]
	if f["kind"] == "slash":
		m.set_shader_parameter("head", clampf(k, 0.02, 1.0))
		m.set_shader_parameter("tail", clampf(k - 0.9, 0.0, 1.0))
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

func star(at: Vector3, size: float, life: float, col: Color, rim: Color, near := 0.5, spikes := 9.0) -> void:
	var f := _take("star", life, col, rim)
	(f["n"] as Node3D).global_position = at
	var m: ShaderMaterial = f["m"]
	m.set_shader_parameter("mode", 0)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("near", near)
	m.set_shader_parameter("spikes", spikes)
	m.set_shader_parameter("age", 0.0)

func puff(at: Vector3, vel: Vector3, size: float, life: float, col: Color, rim: Color) -> void:
	var f := _take("star", life, col, rim)
	(f["n"] as Node3D).global_position = at
	f["vel"] = vel
	f["size"] = size
	var m: ShaderMaterial = f["m"]
	m.set_shader_parameter("mode", 1)
	m.set_shader_parameter("size", size * 0.5)
	m.set_shader_parameter("near", 0.2)
	m.set_shader_parameter("age", 0.0)

func wave(at: Vector3, radius: float, tall: float, life: float, col: Color, rim: Color) -> void:
	var f := _take("wave", life, col, rim)
	(f["n"] as Node3D).global_position = at
	var m: ShaderMaterial = f["m"]
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("tall", tall)
	m.set_shader_parameter("age", 0.0)

## хвост за летящим: держится за node, пока тот жив, потом тает
func trail(node: Node3D, width: float, length: float, col: Color, rim: Color) -> void:
	var f := _take("streak", 999.0, col, rim)
	f["on"] = node
	f["was"] = node.global_position
	f["way"] = 0.0
	f["len"] = length
	var m: ShaderMaterial = f["m"]
	m.set_shader_parameter("width", width)
	m.set_shader_parameter("nose", 0.06)
	m.set_shader_parameter("melt", 0.0)
	(f["n"] as Node3D).visible = false

static func _aim(n: Node3D, at: Vector3, dir: Vector3) -> void:
	n.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT), at)

# ───── КАЖДЫЙ КАДР ─────

func tick(delta: float, cam: Camera3D) -> void:
	if _warm > 0:
		_warm_up(cam)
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
			let_go(f, 0.16)
			continue
		if k >= 1.0:
			n.visible = false
			_live.remove_at(i)
			continue
		match String(f["kind"]):
			"slash", "streak":
				if f.has("melt"):
					m.set_shader_parameter("melt", k)
			"star":
				m.set_shader_parameter("age", k)
				if f.has("vel"):
					var v: Vector3 = f["vel"]
					n.global_position += v * delta
					f["vel"] = v * exp(-3.5 * delta)
					m.set_shader_parameter("size", float(f["size"]) * (0.5 + 0.5 * sqrt(k)))
			"wave":
				m.set_shader_parameter("age", k)

func _warm_up(cam: Camera3D) -> void:
	_warm -= 1
	for k: String in _pool:
		var n: MeshInstance3D = (_pool[k] as Array)[0]
		if _live.any(func(x: Dictionary) -> bool: return x["n"] == n):
			continue
		n.visible = _warm > 0
		if cam != null:
			n.global_position = cam.global_position + cam.global_basis.z * 5.0
		var m := n.material_override as ShaderMaterial
		for p: String in ["radius", "size", "len", "width", "tall"]:
			m.set_shader_parameter(p, 0.001)

func clear() -> void:
	for f in _live:
		(f["n"] as Node3D).visible = false
	_live.clear()
