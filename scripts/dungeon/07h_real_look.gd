extends "res://scripts/dungeon/07g_smooth_ground.gd"
# ГЛУБИНЫ · РЕАЛИСТИЧНЫЙ ВИД надмира: деревья не из кубиков, а с корой и листвой.
# Галочка (real) и настройки — res://config/real_look.tres (RealLookDef); та же галочка — в окне «Графика» (Gfx, ключ real).
# Меши собирает RealMesh (scripts/common/real_mesh.gd). Где что стоит, размеры и столкновения — те же, что у кубиков:
# при переключении в уже расставленных копиях (MultiMesh) меняется только меш.

const RL_CONFIG := "res://config/real_look.tres"

var rl_def: RealLookDef
var rl_kit: RealMesh
var _rl_on := false
var _rl_mtime := 0
var _rl_t := 0.0

func _rl_trees_on() -> bool:
	return _rl_on and rl_def.trees

# начало сборки мира
func _rl_begin() -> void:
	if rl_def == null:
		rl_def = Gfx.look_def("real") as RealLookDef
		if rl_def == null:
			rl_def = RealLookDef.new()
		rl_kit = RealMesh.new(rl_def)
		_rl_mtime = _rl_time()
	elif _rl_changed():
		_rl_reload()
	_rl_on = bool(Gfx.value("real"))
	_rl_trees.clear()

func _rl_time() -> int:
	return int(FileAccess.get_modified_time(RL_CONFIG)) if OS.has_feature("editor") else 0

func _rl_changed() -> bool:
	var mt := _rl_time()
	if mt == _rl_mtime:
		return false
	_rl_mtime = mt
	return true

# файл поменяли в инспекторе. true — поменялась форма, меши собрать заново
func _rl_reload() -> bool:
	var f := ResourceLoader.load(RL_CONFIG, "", ResourceLoader.CACHE_MODE_IGNORE) as RealLookDef
	var shape := false
	if f == null:
		return false
	for p: Dictionary in f.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(p["usage"]) & PROPERTY_USAGE_STORAGE:
			var key: String = p["name"]
			if rl_def.get(key) != f.get(key):
				shape = shape or not key in RealMesh.LOOK
				rl_def.set(key, f.get(key))
	return shape

# ───── ДЕРЕВЬЯ ─────

# меши породы: [ближний, дальний]
func _rl_tree_pair(tg: TreeGen, cl: Array, far: bool) -> Array:
	return rl_kit.tree(tg, cl[0], cl[1], cl[2], far)

func _rl_swap() -> void:
	for mkey: String in _rl_trees:
		var e: Dictionary = _rl_trees[mkey]
		var pair := _tree_pair(_tree_shape(e["def"], e["shape"]), e["biome"], not (e["far"] as Array).is_empty())
		for i in 2:
			for mm: MultiMesh in e[["near", "far"][i]]:
				mm.mesh = pair[i] if pair[i] != null else pair[0]

# галочка — на ходу
func _rl_switch() -> void:
	var on := bool(Gfx.value("real"))
	if on == _rl_on:
		return
	_rl_on = on
	_rl_swap()

func _rl_tick(delta: float) -> void:
	if not OS.has_feature("editor") or rl_def == null:
		return
	_rl_t += delta
	if _rl_t < 1.0:
		return
	_rl_t = 0.0
	var painted := _rl_on and rl_kit.pics.painted()
	var changed := _rl_changed()
	if not changed and not painted:
		return
	var shape := _rl_reload() if changed else false
	rl_kit.refresh()
	if _rl_on != bool(Gfx.value("real")):
		_rl_switch()
	elif _rl_on and shape:
		_rl_swap()
	_log("Реалистичный вид обновлён" if _rl_on else "Мир из кубиков", Color(0.7, 0.9, 1.0))
