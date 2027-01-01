extends Node
# ГРАФИКА (автозагрузка «Gfx»): то, что игрок выбрал в окне «Настройки» (scenes/ui/settings_panel.tscn), и применение на ходу.
# Хранится в общем сохранении: Game.sv["gfx"] — только то, что отличается от «Как задумано».
# Пусто — картинка ровно по game_config.tres и world.tres. Ступени и готовые наборы — config/graphics.tres.
# Землю, деревья, облака и окружение перестраивает подземелье по сигналу changed (07f_surface.gd → _gfx_changed).

signal changed(key: String)

const CONFIG := "res://config/graphics.tres"
const KEYS := ["sharpness", "fps", "shadows", "msaa", "detail", "grass", "clouds", "glow", "rays", "blur"]
const SUNS := &"gfx_sun"

var def: GraphicsDef
var grass := 1.0        # копия для фоновых потоков, которые строят землю
var _msaa0 := 0         # сглаживание из project.godot
var _pos0 := 4096       # карта теней ламп из project.godot
var _mode0 := Viewport.SCALING_3D_MODE_BILINEAR   # чем увеличивается 3D до размера окна, из project.godot
var _views: Array[SubViewport] = []   # окна с 3D помимо главного (мир на фоне меню)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # стоп-кадр живёт и на паузе
	get_tree().root.size_changed.connect(_wake.bind(0.3))
	def = load(CONFIG) as GraphicsDef if ResourceLoader.exists(CONFIG) else null
	if def == null:
		def = GraphicsDef.new()
	_msaa0 = get_tree().root.msaa_3d
	_mode0 = get_tree().root.scaling_3d_mode
	_pos0 = get_tree().root.positional_shadow_atlas_size
	RenderingServer.frame_pre_draw.connect(func() -> void: _code_us = Time.get_ticks_usec() - _begin_us)
	get_tree().physics_frame.connect(func() -> void:
		if _phys_us == 0:
			_phys_us = Time.get_ticks_usec())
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
		"glow", "rays", "blur": return true
		"steady": return false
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
		FileWatch.forget()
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
	if key == "" or key == "steady" or key == "sharpness" or key == "fps":
		_steady_reset()
	_view(get_tree().root)
	for vp in _views:
		if is_instance_valid(vp):
			_view(vp)
	if key == "" or key == "shadows":
		var size := int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size"))
		if int(value("shadows")) == 1:
			size = mini(size, def.light_shadow_size)
		sun_size = size
		RenderingServer.directional_shadow_atlas_set_size(size, bool(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/16_bits")))
		for l: DirectionalLight3D in get_tree().get_nodes_in_group(SUNS):
			sun(l)
	if key == "" or key == "blur":
		Game.set_glass(bool(value("blur")))
	if key != "fps" and key != "blur" and key != "steady":
		_wake(1.0)   # стоп-кадр: показать, что поменялось
	changed.emit(key)

## доля разрешения экрана, в которой 3D рисуется при чёткости 100% (game_config render_scale_3d; 0 = 1/масштаб экрана)
func base_scale() -> float:
	var sc := Game.cfg.render_scale_3d
	if sc <= 0.0:
		sc = 1.0 / maxf(1.0, DisplayServer.screen_get_scale())
	return clampf(sc, 0.25, 1.0)

## рилс рисует только узкий кадр (Rec): точек в нём мало, и каждую можно нарисовать чётче
var reel_k := 1.0
func view_again() -> void:
	_steady_clear()
	_view(get_tree().root)

func _view(vp: Viewport) -> void:
	var k := float(value("sharpness"))
	var main := vp == get_tree().root
	vp.scaling_3d_scale = clampf((base_scale() * steady_k * reel_k if main else 1.0) * k, 0.25, 1.0)
	if main:
		# режим плавности снизил чёткость: картинку увеличивает умный фильтр (на Mac — MetalFX), и она почти не мягче
		var smart := def.steady_smart and steady_k < 0.999 and vp.scaling_3d_scale < 0.999
		vp.scaling_3d_mode = (Viewport.SCALING_3D_MODE_METALFX_SPATIAL if OS.get_name() == "macOS" else Viewport.SCALING_3D_MODE_FSR) if smart else _mode0
	var aa := int(value("msaa"))
	if not main and aa > 0:   # мир за меню: камера стоит в самой траве, ей сглаживания нужно больше. «Выкл» выключает и здесь
		aa = maxi(aa, Game.cfg.menu_msaa)
	vp.msaa_3d = aa as Viewport.MSAA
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
	l.directional_shadow_max_distance = sun_far(l)

var sun_size := 4096   # карта теней солнца, точек

## докуда от камеры видны тени солнца, м
func sun_far(l: DirectionalLight3D) -> float:
	var full := float(l.get_meta("gfx0")[2]) if l.has_meta("gfx0") else l.directional_shadow_max_distance
	return (full if int(value("shadows")) != 1 else minf(full, def.light_shadow_distance)) * steady_near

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

# ───── СТОП-КАДР ─────
# Пауза и окна главного меню: мир стоит, поэтому заново его не рисуем — на экране последний кадр, а интерфейс живой.
# Поменялась настройка или размер окна — мир ненадолго рисуется вживую (заодно и замер скорости) и снова замирает.

var live_fps := 0.0        # скорость, пока мир рисовался вживую в последний раз (0 — ещё не мерили)
var live_ms := 0.0         # и сколько это стоило видеокарте
var _hold: Viewport = null
var _hold_busy := Callable()   # (секунд с прошлого кадра) -> bool: мир ещё достраивается, замирать рано
var _frozen := false
var _wake_t := 0.0
var _live_n := 0
var _live_us := 0
var _tick_us := 0
var _still: CanvasLayer = null

## остановить картинку: vp — главное окно или окно с миром за меню
func hold(vp: Viewport, busy := Callable()) -> void:
	if vp == _hold:
		return
	release()
	_hold = vp
	_hold_busy = busy
	_tick_us = Time.get_ticks_usec()
	_wake(0.0)

func release() -> void:
	if is_instance_valid(_hold):
		_thaw()
	_hold = null
	_hold_busy = Callable()
	live_fps = 0.0
	live_ms = 0.0

func holding() -> bool:
	return is_instance_valid(_hold) and Game.cfg.pause_still

## порисовать мир вживую и замерить скорость (окно «Настройки» открылось)
func look() -> void:
	live_fps = 0.0
	_wake(0.7)

func _wake(sec: float) -> void:
	if not is_instance_valid(_hold):
		return
	_wake_t = maxf(_wake_t, sec)
	_live_n = 0
	if _frozen:
		_thaw()

func _process(_d: float) -> void:
	_steady_tick(_d)
	if _hold == null:
		return
	if not is_instance_valid(_hold):
		_hold = null
		_frozen = false
		return
	# по часам, а не по delta: на паузе время игры стоит
	var now := Time.get_ticks_usec()
	var dt := (now - _tick_us) / 1000000.0
	_tick_us = now
	var busy: bool = _hold_busy.is_valid() and _hold_busy.call(dt)
	_wake_t -= dt
	if _frozen:
		# правишь config в редакторе, а игра на паузе рядом — раз в секунду свежий кадр
		if busy or (_wake_t < -1.0 and OS.has_feature("editor") and not get_tree().root.has_focus()):
			_wake_t = 0.0
			_wake(0.0)
		return
	_live_n += 1
	if _live_n == 2:
		_live_us = now   # первые кадры после смены настройки не показательны
	if busy or _wake_t > 0.0 or _live_n < 5 or not Game.cfg.pause_still:
		return
	live_fps = (_live_n - 2) * 1000000.0 / maxf(1.0, now - _live_us)
	live_ms = gpu_ms()
	_freeze()

func _freeze() -> void:
	_wake_t = 0.0
	var sub := _hold as SubViewport
	if sub != null:
		sub.render_target_update_mode = SubViewport.UPDATE_DISABLED   # последний кадр остаётся в текстуре
		sub.process_mode = Node.PROCESS_MODE_DISABLED
		_frozen = true
		return
	# снимок мира без интерфейса; на экран этот кадр не выводится
	var rid := _hold.get_viewport_rid()
	RenderingServer.viewport_set_disable_2d(rid, true)
	RenderingServer.force_draw(false)
	var img := _hold.get_texture().get_image()
	RenderingServer.viewport_set_disable_2d(rid, false)
	_frozen = true
	if img == null or img.is_empty():
		return   # без экрана (--headless)
	if _still == null:
		_still = CanvasLayer.new()
		_still.layer = -100   # под всем интерфейсом
		var tr := TextureRect.new()
		tr.name = "Picture"
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_still.add_child(tr)
		add_child(_still)
	(_still.get_node("Picture") as TextureRect).texture = ImageTexture.create_from_image(img)
	_still.show()
	_hold.disable_3d = true

func _thaw() -> void:
	_frozen = false
	var sub := _hold as SubViewport
	if sub != null:
		sub.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		sub.process_mode = Node.PROCESS_MODE_INHERIT
		return
	_hold.disable_3d = false
	if _still != null:
		_still.hide()
		(_still.get_node("Picture") as TextureRect).texture = null

# ───── ДЕРЖАТЬ ПЛАВНОСТЬ ─────
# Галочка в «Настройках» (сама не включается). Пока кадр успевает — картинка как выбрано. Пропускает кадры, и дело в видеокарте,
# а не в коде, — режим уступает понемногу, от незаметного к заметному (steady_ease, 0…3):
#   0…1 — дальняя трава реже, оставшиеся травинки шире; 1…2 — чёткость 3D до steady_min; 2…3 — тени от солнца ближе.
# Стало легче — возвращает в обратном порядке, чёткость — пока камера поворачивается: так перемены не видно.
# Насколько уступать — config/graphics.tres → «Держать плавность».
# Mac (Metal) не сообщает, сколько работала видеокарта, поэтому там судим по остатку: кадр минус работа процессора.

var steady_ease := 0.0     # сколько сейчас уступлено, 0…3
var steady_k := 1.0        # во сколько раз снижена чёткость (1 — не снижена)
var steady_thin := 1.0     # во сколько раз быстрее редеет трава вдали: читает 07g_smooth_ground.gd
var steady_near := 1.0     # во сколько раз ближе кончаются тени от солнца
var steady_skip := 100.0   # кадр дольше этого — подгрузка, а не скорость, мс
var _begin_us := 0         # когда начался кадр
var _code_us := 0          # сколько в нём заняли скрипты
var _phys_us := 0          # когда в этом кадре началась физика (0 — её не было)
var _st_n := 0
var _st_late := 0          # сколько кадров пропущено из-за видеокарты
var _st_ms := 0.0
var _st_gpu := 0.0
var _st_blind := 0         # сколько ближайших кадров не мерить: только что сами поменяли картинку
var _st_slow := 0          # сколько замеров подряд не успеваем
var _st_rare := 0          # то же, но пропуски редкие: копится, пока они повторяются
var _st_calm := 0.0        # сколько секунд подряд успеваем
var _st_wait := STEADY_WAIT   # через сколько спокойных секунд вернуть немного; не вышло — вдвое дольше
var _st_since := 99.0      # секунд с последнего возврата
var _st_heavy := 0.0       # сколько было на экране, когда возврат не удался
var _st_look := Vector3.ZERO
var _st_turn := 0.0        # сколько секунд назад камера поворачивалась

var _hz := 60.0            # частота экрана
var _hz_at := 0

const STEADY_WAIT := 5.0

func _steady_reset() -> void:
	steady_ease = 0.0
	steady_k = 1.0
	_steady_clear()
	_st_slow = 0
	_st_rare = 0
	_st_calm = 0.0
	_st_wait = STEADY_WAIT
	_st_since = 99.0
	_st_heavy = 0.0
	measure(false)

func _steady_clear() -> void:
	_st_n = 0
	_st_late = 0
	_st_ms = 0.0
	_st_gpu = 0.0

func _steady_need() -> float:
	var now := Time.get_ticks_msec()
	if now > _hz_at:   # спрашивать систему каждый кадр незачем
		_hz_at = now + 2000
		_hz = DisplayServer.screen_get_refresh_rate()
	var hz := _hz
	var goal := minf(60.0, hz if hz > 1.0 else 60.0)
	if int(value("fps")) > 0:
		goal = minf(goal, float(value("fps")))
	return 1000.0 / goal

func _steady_tick(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _begin_us) / 1000.0
	var phys := (now - _phys_us) / 1000.0 if _phys_us > 0 else 0.0
	_begin_us = now
	_phys_us = 0
	_steady_glide(delta)
	if not bool(value("steady")):
		return
	var root := get_tree().root
	if _hold != null or root.disable_3d or get_tree().paused or not root.has_focus() or ms > steady_skip:
		_steady_clear()    # пауза, загрузка, окно не на виду: такой замер ничего не говорит
		return
	var cam := root.get_camera_3d()
	_st_turn += delta
	if cam != null:
		var to := -cam.global_basis.z
		if to.dot(_st_look) < 0.9998:   # быстрее ~1° за кадр
			_st_turn = 0.0
		_st_look = to
	if _st_blind > 0:
		_st_blind -= 1
		return
	var need := _steady_need()
	var gpu := gpu_ms()
	# кадр опоздал. Если скрипты и подготовка сами заняли почти всё время — картинку снижать бесполезно
	var cpu := _code_us / 1000.0 + phys + RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu()
	if ms > need * 1.3 and (gpu > need * 0.9 if gpu > 0.01 else cpu < need * 0.85):
		_st_late += 1
	_st_n += 1
	_st_ms += ms
	_st_gpu += gpu
	if _st_ms < 500.0:
		return
	var was := steady_ease
	steady_ease = steady_step(float(_st_late) / _st_n, _st_gpu / _st_n / need, _st_ms / 1000.0, _steady_weight(), _st_turn < 0.15)
	_steady_clear()
	if steady_ease == was:
		return
	_st_blind = 3
	if minf(was, steady_ease) < 1.0:
		_st_blind = 70     # трава меняется плавно, около секунды: судить раньше рано
	# чёткость — ступенями по 5 %: каждая перемена заново выделяет память под кадр
	var k := maxf(minf(def.steady_min, 1.0), snappedf(lerpf(1.0, def.steady_min, clampf(steady_ease - 1.0, 0.0, 1.0)), 0.05))
	if not is_equal_approx(k, steady_k):
		steady_k = k
		_view(root)

## сколько уступить после замера. late — доля кадров, пропущенных из-за видеокарты; load — занятость видеокарты (1 — весь кадр, 0 — неизвестно);
## sec — сколько длился замер; weight — сколько всего на экране; turning — камера поворачивается
func steady_step(late: float, load: float, sec: float, weight: float, turning: bool) -> float:
	_st_since += sec
	_st_rare = _st_rare + 1 if late > 0.0 else maxi(0, _st_rare - 1)
	if late >= 0.07 or _st_rare >= 5:   # пропуск-другой в каждом замере — тоже рывки, просто заметны не сразу
		_st_calm = 0.0
		if _st_rare >= 5:
			_st_slow = 1
		_st_rare = 0
		_st_slow += 1
		if _st_slow < 2 and late < 0.35:
			return steady_ease   # одиночная заминка
		_st_slow = 0
		if _st_since < 8.0:      # вернули — и сразу не успеваем: в следующий раз подождать дольше
			_st_wait = minf(_st_wait * 2.0, 120.0)
			_st_since = 99.0
			_st_heavy = weight
		if steady_ease < 1.0:
			return 1.0 if late < 0.6 else 1.4
		return minf(3.0, steady_ease + (0.6 if late > 0.6 else 0.2))
	_st_slow = 0
	if late > 0.0:
		return steady_ease
	_st_calm += sec
	if _st_heavy > 0.0 and weight < _st_heavy * 0.8:
		_st_heavy = 0.0          # ушли из тяжёлого места: можно пробовать снова
		_st_wait = STEADY_WAIT
	if steady_ease <= 0.0 or _st_calm < _st_wait or (not turning and _st_calm < _st_wait + 8.0) or load > 0.8:
		return steady_ease
	_st_calm = 0.0
	_st_since = 0.0
	return 0.0 if steady_ease <= 1.0 else maxf(1.0, steady_ease - 0.2)

# сколько всего на экране: треугольники и вызовы, вместе с тенями
func _steady_weight() -> float:
	var vp := get_tree().root.get_viewport_rid()
	var out := 0.0
	for t: int in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		out += RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		out += 300.0 * RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	return out

func steady_thin_to() -> float:
	return lerpf(1.0, maxf(1.0, def.steady_grass), clampf(steady_ease, 0.0, 1.0))

# трава и тени меняются не ступенью, а понемногу каждый кадр
func _steady_glide(delta: float) -> void:
	steady_thin = move_toward(steady_thin, steady_thin_to(), delta * absf(def.steady_grass - 1.0))
	var near := lerpf(1.0, minf(1.0, def.steady_shadows), clampf(steady_ease - 2.0, 0.0, 1.0))
	if steady_near != near:
		steady_near = move_toward(steady_near, near, delta * 0.15)
		for l: DirectionalLight3D in get_tree().get_nodes_in_group(SUNS):
			sun(l)

## что режим делает сейчас, для «Настроек» и F3
func steady_text() -> String:
	if steady_ease <= 0.0:
		return "полная картинка"
	var out: Array[String] = []
	if def.steady_grass > 1.0:
		out.append("трава")
	if steady_k < 0.999:
		out.append("чёткость %d%%" % roundi(steady_k * 100.0))
	if steady_ease > 2.0 and def.steady_shadows < 1.0:
		out.append("тени")
	return "легче: " + ", ".join(out)

# ───── ЗАМЕР для окна ─────

func measure(on: bool) -> void:
	on = on or bool(value("steady"))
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
