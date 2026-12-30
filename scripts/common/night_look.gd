class_name NightLook
extends Node3D
## СТРАШНЫЙ ВИД НОЧЬЮ (config/night_turn.tres): вместо моба — тварь с щупальцами (NightBeast), дикий друг — злая версия себя (NightFriend).
## Дневная фигурка на ночь прячется, вместо неё стоит этот узел, лицом к +Z. Набор на вид — один на всех (_kits), собирается в стороннем потоке.
## Кто и когда превращается — 12z_night_turn.gd.

static var _kits := {}       # вид → набор
static var _jobs := {}       # вид → [номер задачи, {куда положить}]: кадр сборку не ждёт
static var _mat: ShaderMaterial
static var _white: StandardMaterial3D

var kit := {}
var _body: MeshInstance3D    # тварь
var _pal: CreatureLook       # злой друг
var _was: Node3D             # спрятанная дневная фигурка
var _t := randf() * 90.0
var _ph := randf() * TAU
var _open := 0.0
var _flash := 0.0

static func forget() -> void:
	for k: String in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
	_jobs.clear()
	_kits.clear()

static func look(d: NightTurnDef) -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/night_beast.gdshader")
		_white = StandardMaterial3D.new()
		_white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_white.albedo_color = Color(1, 1, 1, 0.55)
	_mat.set_shader_parameter("glow", d.beast_glow)

# готовый набор; {} — ещё нет (спросить в следующем кадре). Не больше двух сборок сразу: потоки нужны и миру
static func _get_kit(key: String, make: Callable) -> Dictionary:
	if _kits.has(key):
		return _kits[key]
	if _jobs.has(key):
		if WorkerThreadPool.is_task_completed(_jobs[key][0]):
			WorkerThreadPool.wait_for_task_completion(_jobs[key][0])
			_kits[key] = _jobs[key][1]["kit"]
			_jobs.erase(key)
			return _kits[key]
		return {}
	if _jobs.values().filter(func(j: Array) -> bool: return not WorkerThreadPool.is_task_completed(j[0])).size() < 2:
		var out := {}
		_jobs[key] = [WorkerThreadPool.add_task(func() -> void: out["kit"] = make.call()), out]
	return {}

static func kit_beast(kind: int) -> Dictionary:
	return _get_kit("b|%d" % kind, NightBeast.kit.bind(kind))

static func kit_wild(cd: CreatureDef, lk: CreatureLook) -> Dictionary:
	var cols: Array = []
	for f: String in CreatureLook.FIELDS:
		cols.append(lk.rare_col(f))
	return _get_kit("c|%s|%s" % [cd.id, lk.rare], NightFriend.kit.bind(cd, cols))

## встать вместо фигурки was
func wear(k: Dictionary, was: Node3D) -> void:
	kit = k
	_was = was
	was.visible = false
	if k.has("mesh"):
		_body = MeshInstance3D.new()
		_body.name = "NightBeast"      # щупальца гнёт видеокарта: обводка за ними не успела бы
		_body.mesh = k["mesh"]
		_body.material_override = _mat
		_body.rotation.y = PI
		_body.scale = Vector3.ONE * float(k["scale"])
		_body.visibility_range_end = 130.0
		_body.extra_cull_margin = 0.3
		_body.set_instance_shader_parameter("mid", k["mid"])
		_body.set_instance_shader_parameter("core", k["core"])
		add_child(_body)
		return
	_pal = CreatureLook.new()
	_pal.own_kit = k["pieces"]
	add_child(_pal)
	_pal.build(k["def"], false, randf() * 9.0)
	_pal.remove_from_group(CharInk.BEASTS)      # обводит его владелец — враг
	_pal.rotation.y = PI

## снова прежняя фигурка
func off() -> void:
	if is_instance_valid(_was):
		_was.visible = true

## рост, м (до увеличения из настроек)
static func tall(k: Dictionary) -> float:
	if k.has("tall"):
		return k["tall"]
	var y := 0.0
	for p: String in k["pieces"]:
		for i: int in [0, 2]:
			if k["pieces"][p][i] != null:
				y = maxf(y, (k["pieces"][p][1] as Vector3).y + (k["pieces"][p][i] as Mesh).get_aabb().end.y)
	return y * (k["def"] as CreatureDef).size * CreatureLook.big

## вспышка от удара и перед замахом, 0…1
func flash(k: float) -> void:
	if absf(k - _flash) < 0.02:
		return
	var was := _flash > 0.3
	_flash = k
	if _body != null:
		_body.set_instance_shader_parameter("flash", k)
	elif was != (k > 0.3):
		for p: String in _pal.parts:
			(_pal.parts[p] as MeshInstance3D).material_overlay = _white if k > 0.3 else null

## v — скорость, м/с; bite — замах
func step(delta: float, v: float, bite: float) -> void:
	_open = move_toward(_open, bite, delta * (8.0 if bite > _open else 3.0))
	var go := clampf(v / 1.5, 0.0, 1.0)
	if _pal != null:
		_pal.scared = 1.0 if bite >= 1.0 else 0.0      # перед ударом вытягивается
		_pal.step(delta, v)
		rotation.x = 0.2 * _open * (1.0 if bite < 1.0 else -1.0)
		return
	_t += delta * (1.0 + 1.6 * go + 2.0 * _open)
	_ph += delta * minf(3.0 + v * 1.8, 14.0) * go
	_body.set_instance_shader_parameter("phase", _t)
	_body.set_instance_shader_parameter("sway", 0.8 + 0.5 * go + 0.7 * _open)
	_body.position.y = absf(sin(_ph)) * 0.05 * go
	rotation = Vector3(0.05 * go + 0.22 * _open, 0.0, sin(_ph) * 0.05 * go)
