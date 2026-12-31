extends "res://scripts/dungeon/12z1b_dread_eye.gd"
# СПЯЩИЕ В НЕБЕ: страшной ночью из темноты спускаются люди, свернувшиеся во сне, каждый висит на проводе от спины. По проводам вверх уходит свет: глаз пьёт их сны.
# Над головой их мало, выше в дымке много. На рассвете их уводит обратно вверх. Отключил вышку — над её землёй спящих отпускает, и они тают светом.
# Настройки — config/dread.tres → «Спящие в небе», рисунок и движение — shaders/dread_sleeper.gdshader, фигуры — tools/sleepers.

var _sl: Node3D = null
var _sl_was := []
var _sl_air := 0.0
var _sl_ground := INF
var _sl_free := {}            # ключ корня → сколько над его землёй уже отпущено, 0..1

func _fx_list() -> Array:
	return super() + [["res://shaders/dread_sleeper.gdshader", load("res://models/sleepers/s01.res")]]

func _dread_tick(delta: float) -> void:
	super(delta)
	_sl_tick(delta)

func _sl_tick(delta: float) -> void:
	var d := _dreadd()
	if not d.sleepers or cam == null or player == null or (_dread_air <= 0.5 and _sl_air <= 0.0):
		if is_instance_valid(_sl):
			_sl.queue_free()
			_sl = null
		_sl_air = 0.0
		_sl_ground = INF
		return
	var now := [d.sleepers_count, d.sleepers_low, d.sleepers_high, d.sleepers_size]
	if not is_instance_valid(_sl) or now != _sl_was:
		_sl_make()
		_sl_was = now
	_sl_air = move_toward(_sl_air, 1.0 if _dread_air > 0.5 else 0.0, delta / 9.0)
	var py := player.global_position.y
	_sl_ground = py if not is_finite(_sl_ground) else lerpf(_sl_ground, py, 1.0 - exp(-delta * 0.25))   # гора под ногами — и они выше, но не рывком
	_sl.visible = not get_tree().root.disable_3d
	var free := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
	var list := _sl_lands(delta)
	for i in mini(4, list.size()):
		free[i] = list[i]
	var look := _eye_dir()
	for c: MultiMeshInstance3D in _sl.get_children():
		var m := c.material_override as ShaderMaterial
		m.set_shader_parameter("eye_at", cam.global_position)
		m.set_shader_parameter("ground", _sl_ground)
		m.set_shader_parameter("air", _sl_air)
		m.set_shader_parameter("sway", d.sleepers_sway)
		m.set_shader_parameter("light", 0.3 / maxf(0.05, _surf_env.tonemap_exposure))
		m.set_shader_parameter("watch", _eye_open if d.eye else 0.6)
		m.set_shader_parameter("watch_dir", look)
		m.set_shader_parameter("color", d.sleepers_color)
		m.set_shader_parameter("pulse", d.sleepers_light)
		m.set_shader_parameter("rim", d.eye_color.lerp(d.eye_rim, 0.5))
		m.set_shader_parameter("mist", _dread_look().cloud_low)
		m.set_shader_parameter("free_at", free)

# земли, где корень усыплён или вышка погашена (12z2b_night_root.gd): ближние к герою, не больше четырёх
func _sl_lands(delta: float) -> Array:
	var out := []
	var roots: Variant = get("night_roots")
	if not roots is Array:
		return out
	var wide: float = (call("_nrd") as NightRootDef).bloom
	var pp := player.global_position
	for r: Dictionary in roots:
		var on: bool = int(call("_nr_state", r)) > 0
		var key: String = str(r["key"])
		if not _sl_free.has(key):
			_sl_free[key] = 1.0 if on else 0.0
		_sl_free[key] = move_toward(_sl_free[key], 1.0, delta / 14.0) if on else 0.0
		if on:
			var o: Vector3 = r["o"]
			out.append(Vector4(o.x, o.z, wide, _sl_free[key]))
	out.sort_custom(func(a: Vector4, b: Vector4) -> bool: return Vector2(a.x - pp.x, a.y - pp.z).length_squared() < Vector2(b.x - pp.x, b.y - pp.z).length_squared())
	return out

# два слоя: ближний — подробные фигуры, их мало; дальний — простые, их много, и чем выше, тем крупнее, иначе не разглядеть
func _sl_make() -> void:
	if is_instance_valid(_sl):
		_sl.queue_free()
	var d := _dreadd()
	_sl = Node3D.new()
	_sl.name = "DreadSleepers"
	world_root.add_child(_sl)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var mid := lerpf(d.sleepers_low, d.sleepers_high, 0.22)
	var near := ceili(d.sleepers_count * 0.12)
	for k in 4:
		var far := k % 2 == 1
		var n := (d.sleepers_count - near if far else near) / 2 + (1 if k < 2 else 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = load("res://models/sleepers/s%d%d.res" % [k / 2, k % 2])
		mm.instance_count = n
		# по одному в каждую клетку, со сдвигом: ни куч, ни дыр
		var side := ceili(sqrt(n))
		var cells := range(side * side)
		for i in n:
			var j := rng.randi_range(i, cells.size() - 1)
			var c: int = cells[j]; cells[j] = cells[i]; cells[i] = c
			var at := Vector3((c % side + rng.randf()) / side, pow(rng.randf(), 0.8 if far else 1.0), (c / side + rng.randf()) / side)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3.ONE * -6000.0, Vector3.ONE * 12000.0)   # места считает шейдер, узел стоит в нуле
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/dread_sleeper.gdshader")
		m.render_priority = -92   # поверх неба, глаза и облаков; за горами их закрывает глубина
		m.set_shader_parameter("tile", 320.0 if far else 120.0)
		m.set_shader_parameter("high", Vector2(mid, d.sleepers_high) if far else Vector2(d.sleepers_low, mid))
		m.set_shader_parameter("size", Vector2(1.5, 3.4) * d.sleepers_size if far else Vector2(1.25, 1.5) * d.sleepers_size)
		m.set_shader_parameter("cable", 90.0 if far else 60.0)
		mi.material_override = m
		_sl.add_child(mi)
