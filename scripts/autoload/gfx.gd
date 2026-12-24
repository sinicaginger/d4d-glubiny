extends Node
# ГРАФИКА (автозагрузка «Gfx»): то, что игрок выбрал в окне «Настройки» (scenes/ui/settings_panel.tscn), и применение на ходу.
# Хранится в общем сохранении: Game.sv["gfx"] — только то, что отличается от «Как задумано».
# Пусто — картинка ровно по game_config.tres и world.tres. Ступени и готовые наборы — config/graphics.tres.
# Землю, деревья, облака и окружение перестраивает подземелье по сигналу changed (07f_surface.gd → _gfx_changed).

signal changed(key: String)

const CONFIG := "res://config/graphics.tres"
const KEYS := ["sharpness", "fps", "shadows", "msaa", "detail", "grass", "clouds", "glow", "blur"]
const SUNS := &"gfx_sun"

var def: GraphicsDef
var grass := 1.0        # копия для фоновых потоков, которые строят землю
var _msaa0 := 0         # сглаживание из project.godot
var _pos0 := 4096       # карта теней ламп из project.godot
var _views: Array[SubViewport] = []   # окна с 3D помимо главного (мир на фоне меню)

func _ready() -> void:
	def = load(CONFIG) as GraphicsDef if ResourceLoader.exists(CONFIG) else null
	if def == null:
		def = GraphicsDef.new()
	_msaa0 = get_tree().root.msaa_3d
	_pos0 = get_tree().root.positional_shadow_atlas_size
	apply()

# ───── ЗНАЧЕНИЯ ─────

func _own() -> Dictionary:
	var d: Variant = Game.sv.get("gfx")
	return d if d is Dictionary else {}

## значение «Как задумано»
func base(key: String) -> Variant:
	match key:
		"sharpness", "grass": return 1.0
		"fps": return Game.cfg.fps_limit
		"msaa": return Game.cfg.msaa_3d if Game.cfg.msaa_3d >= 0 else _msaa0
		"glow", "blur": return true
		"ground", "real":
			var g := look_def(key)
			return g != null and bool(g.get(LOOKS[key][1]))
	return 2   # shadows, detail, clouds: полная ступень

## Вид мира — не нагрузка: в готовые наборы не входит, поэтому этих ключей нет в KEYS.
## Галочка одна — в файле config: smooth в ground.tres, real в real_look.tres. При запуске из редактора окно «Настройки»
## пишет прямо в файл, и инспектор показывает то же самое; в собранной игре файл не изменить, поэтому там выбор игрока
## хранится в сохранении.
const LOOKS := {"ground": ["res://config/ground.tres", "smooth"], "real": ["res://config/real_look.tres", "real"]}

func look_def(key: String) -> Resource:
	var path: String = LOOKS[key][0]
	return load(path) if ResourceLoader.exists(path) else null

func _look_put(key: String, on: bool) -> void:
	var g := look_def(key)
	var field: String = LOOKS[key][1]
	if g == null or bool(g.get(field)) == on:
		return
	# в файле может быть правка, которую игра ещё не перечитала: берём свежий и меняем одну галочку
	var f := ResourceLoader.load(LOOKS[key][0], "", ResourceLoader.CACHE_MODE_IGNORE)
	if f != null:
		f.set(field, on)
		ResourceSaver.save(f, LOOKS[key][0])
	g.set(field, on)
	apply(key)

func value(key: String) -> Variant:
	if LOOKS.has(key) and OS.has_feature("editor"):
		return base(key)
	return _own().get(key, base(key))

# доли сравниваем приблизительно: 0.3 из файла и 0.3 с ползунка отличаются в последнем знаке
func _same(a: Variant, b: Variant) -> bool:
	return is_equal_approx(a, b) if a is float and b is float else a == b

func put(key: String, v: Variant) -> void:
	if LOOKS.has(key) and OS.has_feature("editor"):
		_look_put(key, bool(v))
		return
	if _same(value(key), v):
		return
	var d := _own().duplicate()
	if _same(v, base(key)):
		d.erase(key)
	else:
		d[key] = v
	Game.sv["gfx"] = d
	apply(key)

## готовый набор: 0 — «Как задумано», дальше — по списку config/graphics.tres
func preset_values(i: int) -> Dictionary:
	var out := {}
	for key: String in KEYS:
		out[key] = base(key)
	if i > 0 and i <= def.presets.size() and def.presets[i - 1] != null:
		var p := def.presets[i - 1]
		for key: String in KEYS:
			var v: Variant = p.get(key)
			if not ((key == "fps" or key == "msaa") and int(v) < 0):
				out[key] = v
	return out

func use_preset(i: int) -> void:
	var vals := preset_values(i)
	for key: String in KEYS:
		put(key, vals[key])

## какой набор сейчас включён (−1 — свой)
func current_preset() -> int:
	for i in def.presets.size() + 1:
		var vals := preset_values(i)
		if KEYS.all(func(key: String) -> bool: return _same(value(key), vals[key])):
			return i
	return -1

# ───── ПРИМЕНЕНИЕ ─────

## key — что поменялось ("" — всё)
func apply(key := "") -> void:
	grass = float(value("grass"))
	Engine.max_fps = int(value("fps"))
	_view(get_tree().root)
	for vp in _views:
		if is_instance_valid(vp):
			_view(vp)
	if key == "" or key == "shadows":
		var size := int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size"))
		if int(value("shadows")) == 1:
			size = mini(size, def.light_shadow_size)
		RenderingServer.directional_shadow_atlas_set_size(size, bool(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/16_bits")))
		for l: DirectionalLight3D in get_tree().get_nodes_in_group(SUNS):
			sun(l)
	if key == "" or key == "blur":
		Game.set_glass(bool(value("blur")))
	changed.emit(key)

## доля разрешения экрана, в которой 3D рисуется при чёткости 100% (game_config render_scale_3d; 0 = 1/масштаб экрана)
func base_scale() -> float:
	var sc := Game.cfg.render_scale_3d
	if sc <= 0.0:
		sc = 1.0 / maxf(1.0, DisplayServer.screen_get_scale())
	return clampf(sc, 0.25, 1.0)

func _view(vp: Viewport) -> void:
	var k := float(value("sharpness"))
	var main := vp == get_tree().root
	vp.scaling_3d_scale = clampf((base_scale() if main else 1.0) * k, 0.25, 1.0)
	if main:
		vp.msaa_3d = int(value("msaa")) as Viewport.MSAA
	# лампы и фонари: размер их карты теней, 0 — теней от них нет
	vp.positional_shadow_atlas_size = [0, _pos0 / 2, _pos0][int(value("shadows"))]

## ещё одно окно с 3D-миром (фон главного меню)
func add_view(vp: SubViewport) -> void:
	_views = _views.filter(func(v: Variant) -> bool: return is_instance_valid(v))
	_views.append(vp)
	_view(vp)

## солнце: зовёт Game._light_node, когда свет появляется на сцене, и apply, когда меняется ступень теней
func sun(l: DirectionalLight3D) -> void:
	if not l.has_meta("gfx0"):
		l.set_meta("gfx0", [l.shadow_enabled, l.directional_shadow_mode, l.directional_shadow_max_distance])
		l.add_to_group(SUNS)
	var o: Array = l.get_meta("gfx0")
	var lvl := int(value("shadows"))
	l.shadow_enabled = bool(o[0]) and lvl > 0
	l.directional_shadow_mode = o[1] if lvl != 1 else DirectionalLight3D.SHADOW_ORTHOGONAL
	l.directional_shadow_max_distance = float(o[2]) if lvl != 1 else minf(float(o[2]), def.light_shadow_distance)

## свечение окружения и размытие камеры; включено — как настроено в сцене
func environment(e: Environment, c: CameraAttributes) -> void:
	var on := bool(value("glow"))
	if e != null:
		if not e.has_meta("gfx0"):
			e.set_meta("gfx0", e.glow_enabled)
		e.glow_enabled = on and bool(e.get_meta("gfx0"))
	var p := c as CameraAttributesPractical
	if p != null:
		if not p.has_meta("gfx0"):
			p.set_meta("gfx0", [p.dof_blur_far_enabled, p.dof_blur_near_enabled])
		var o: Array = p.get_meta("gfx0")
		p.dof_blur_far_enabled = on and bool(o[0])
		p.dof_blur_near_enabled = on and bool(o[1])

## подробность земли (в кусках: lod_near, lod_mid, lod_far) — не подробнее, чем в world.tres;
## w — дальше него шаг 16 вместо 8 (0 — никогда)
func ground(wd: WorldDef) -> Vector4i:
	var w := Vector3i(wd.lod_near, wd.lod_mid, wd.lod_far)
	match int(value("detail")):
		0: return _v4(w.min(def.low_ground), def.low_far)
		1: return _v4(w.min(def.middle_ground), def.middle_far)
	return _v4(w, 0)

func _v4(v: Vector3i, w: int) -> Vector4i:
	return Vector4i(v.x, v.y, v.z, w)

func trees_m(lod_m: float) -> float:
	match int(value("detail")):
		0: return minf(lod_m, def.low_trees)
		1: return minf(lod_m, def.middle_trees)
	return lod_m

## видно ли облако номер i
func cloud_on(i: int) -> bool:
	match int(value("clouds")):
		0: return false
		1: return int(float(i + 1) * def.clouds_less) > int(float(i) * def.clouds_less)
	return true

# ───── ЗАМЕР для окна ─────

func measure(on: bool) -> void:
	for vp: Viewport in _all_views():
		RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), on)

## сколько видеокарта рисует кадр, мс (0 — система не отдаёт)
func gpu_ms() -> float:
	var ms := 0.0
	for vp: Viewport in _all_views():
		ms += RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
	return ms

func _all_views() -> Array[Viewport]:
	var out: Array[Viewport] = [get_tree().root]
	for v: Variant in _views:
		if is_instance_valid(v):
			out.append(v)
	return out
