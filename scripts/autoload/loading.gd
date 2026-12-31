extends CanvasLayer
# ЭКРАН ЗАГРУЗКИ (автозагрузка «Loading»): чёрный фон, справа внизу тонкая полоска, над ней — что сейчас делается и проценты.
# Вид — game_config «Интерфейс» → «Экран загрузки».
# Мир собирается за один заход, кадры сами в это время не идут. Поэтому сборка по дороге зовёт step («начался такой-то этап»)
# и tick («я ещё жива»), а экран рисует себя прямо оттуда (_draw_now) — полоска едет, и система не считает игру зависшей.
# Проценты — по времени: сколько длился каждый этап в прошлый раз, лежит в user://load_times.cfg. Пока замеров нет — TIMES.

const FILE := "user://load_times.cfg"
const DRAW_MS := 50        # чаще не рисуем: каждый кадр отнимает время у самой загрузки
const BEFORE := ["scene", "hero"]   # этапы до самой постройки мира
const BEFORE_MAX := 0.1    # дальше этого полоска до постройки не заходит, что бы ни говорили замеры
const SETTLE_MS := 2500    # дольше стольки не ждём, пока за чёрным экраном доделается земля вокруг героя

# доли этапов, пока на этом компьютере такой загрузки ещё не было (замер мира 1024, мс; важно только соотношение)
const TIMES := {
	"world": {"scene": 3400, "hero": 130, "land": 13200, "climate": 1900, "heights": 7000, "dunes": 5000, "reach": 800, "relief": 250, "villages": 1150, "caves": 6900, "roads": 15300, "stations": 680,
		"captured": 1060, "trees": 1670, "rocks": 1400, "props": 290, "water": 200, "ground": 1500, "collision": 1360, "chunks": 130, "people": 1490,
		"places": 2240, "signs": 60, "bosses": 30, "finds": 5300, "skyway": 610, "gather": 230, "stations2": 950, "cars": 4600, "end": 2800},
	"back": {"land": 90, "reach": 900, "relief": 260, "villages": 1400, "caves": 3000, "roads": 70, "stations": 1500, "captured": 890, "trees": 2160,
		"rocks": 1570, "props": 280, "water": 190, "ground": 1260, "collision": 1440, "chunks": 120, "people": 1500, "places": 2380, "signs": 70, "bosses": 50,
		"finds": 5990, "skyway": 590, "gather": 260, "stations2": 1000, "cars": 2900, "end": 2380},
	"ready": {"scene": 3400, "hero": 130, "land": 60, "relief": 190, "villages": 310, "caves": 2060, "roads": 150, "stations": 840, "captured": 1160, "trees": 1330,
		"rocks": 1120, "props": 190, "water": 480, "ground": 870, "collision": 1440, "chunks": 150, "people": 1330, "places": 1070, "signs": 50, "bosses": 40,
		"finds": 1130, "skyway": 600, "gather": 620, "stations2": 860, "cars": 2370, "end": 290},
	"menu": {"scene": 3000, "hero": 150, "land": 800, "climate": 160, "heights": 580, "dunes": 500, "reach": 80, "relief": 120, "villages": 10, "trees": 800, "rocks": 720, "props": 290, "water": 90,
		"ground": 230, "collision": 150, "chunks": 80, "skyway": 280, "gather": 40, "end": 20},
	"cave": {"map": 10, "rooms": 380, "walls": 10200, "collision": 130, "inside": 210, "mobs": 130, "cave_end": 20},
}

var _on := false
var _live := false         # сборка закончена, под чёрным экраном уже идут кадры
var _vp: Viewport          # окно с миром: пока мир собирается, 3D в нём не рисуется
var _kind := ""
var _want := {}            # этап → сколько мс он обычно идёт
var _was := {}             # этап → сколько шёл сейчас
var _stage := ""
var _text := ""            # подпись над полоской: game_config load_texts по имени этапа
var _stage_t := 0
var _shown := 0.0          # сколько нарисовано, 0…1: назад полоска не ходит
var _from := 0.0           # с какого места полоска идёт по замерам _want: вид загрузки уточняется уже на ходу (begin во второй раз)
var _from_part := 0.0      # и какая доля этих замеров к тому месту уже пройдена
var _alpha := 1.0
var _drawn := 0
var _built := 0
var _frames := 0
var _item: RID
var _font: Font
var _main := OS.get_main_thread_id()

func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_item = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_item, get_canvas())

func _exit_tree() -> void:
	RenderingServer.free_rid(_item)

# ───── ЧТО ЗОВЁТ СБОРКА МИРА ─────

## начать загрузку. kind — какая это загрузка: у каждой свои замеры времени. vp — окно, в котором появится мир.
## Повторный вызов до finish продолжает ту же полоску
func begin(kind: String, vp: Viewport = null) -> void:
	if not Game.cfg.load_screen or DisplayServer.get_name() == "headless":
		return
	if not _on or _live:
		_on = true
		_live = false
		_shown = 0.0
		_alpha = 1.0
		_was = {}
		_stage = ""
		_text = ""
		_font = null
		_frames = 0
		set_process(true)
		get_tree().root.gui_disable_input = true   # нажатия во время сборки попали бы в наполовину собранный мир
	_kind = kind
	_want = _times(kind)
	_from = _shown
	_from_part = minf(_part(), 0.99)
	if vp != null and vp != _vp:
		_show_3d()
		_vp = vp
		_vp.disable_3d = true
	_draw_now()

## начался этап: имя любое, лишь бы у той же загрузки оно было тем же. Из фоновых потоков (превью мира) ничего не делает
func step(stage: String) -> void:
	if not _on or _live or OS.get_thread_caller_id() != _main:
		return
	_close_stage()
	_stage = stage
	_stage_t = Time.get_ticks_msec()
	var t := String(Game.cfg.load_texts.get(stage, ""))
	if t != "" and t != _text:
		_text = t
		_draw_now()   # сразу: внутри этапа до первого tick может пройти секунда
	else:
		tick()

## звать из долгих циклов сколько угодно часто: рисует не чаще DRAW_MS. Из фоновых потоков ничего не делает
func tick() -> void:
	if _on and not _live and Time.get_ticks_msec() - _drawn >= DRAW_MS and OS.get_thread_caller_id() == _main:
		_draw_now()

## дождаться группы фоновых задач, не останавливая полоску
func wait_group(id: int) -> void:
	if _on and not _live and OS.get_thread_caller_id() == _main:
		while not WorkerThreadPool.is_group_task_completed(id):
			tick()
			OS.delay_usec(500)
	WorkerThreadPool.wait_for_group_task_completion(id)

## прочитать ресурс с диска, не останавливая полоску; null — экран выключен или не вышло, читай как обычно
func fetch(path: String) -> Resource:
	if not _on or _live or ResourceLoader.load_threaded_request(path) != OK:
		return null
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		tick()
		OS.delay_usec(500)
	return ResourceLoader.load_threaded_get(path)

## мир собран: дальше экран сам ждёт первых кадров и плавно уходит
func finish() -> void:
	if not _on or _live:
		return
	_close_stage()
	_stage = ""
	_save_times()
	_live = true
	_built = Time.get_ticks_msec()
	_frames = 0
	_show_3d()
	set_process(true)

func is_open() -> bool:
	return _on

# ───── ПОСЛЕ СБОРКИ ─────

func _process(delta: float) -> void:
	_frames += 1
	if not _live:
		if _frames > 120:   # мир так и не начал собираться (ошибка в скрипте или сцене) — не оставаться навсегда в черноте
			_was = {}
			finish()
		return
	var waited := Time.get_ticks_msec() - _built
	if _shown < 1.0 or _alpha >= 1.0:
		_shown = move_toward(_shown, 1.0, delta * 2.0)
		_paint()
		# первые кадры — самые долгие (видеокарта готовит материалы), а земля рядом ещё грубая: всё это — за чёрным экраном
		if _shown < 1.0 or _frames < 8 or (not _kind.begins_with("menu") and ShaderWarm.busy(_vp)) or (waited < SETTLE_MS and _busy()):
			return
		get_tree().root.gui_disable_input = false
	_alpha = move_toward(_alpha, 0.0, delta / maxf(0.01, Game.cfg.load_fade))
	_paint()
	if _alpha <= 0.0:
		_on = false
		_live = false
		_vp = null
		RenderingServer.canvas_item_clear(_item)
		set_process(false)

func _show_3d() -> void:
	if is_instance_valid(_vp):
		_vp.disable_3d = false

# достраивается ли ещё земля вокруг (07f_surface.gd)
func _busy() -> bool:
	if not is_instance_valid(_vp):
		return false
	for n: Node in _vp.get_children():
		if "_surf_jobs" in n:
			return bool(n.get("surface")) and not ((n.get("_surf_queue") as Array).is_empty() and (n.get("_surf_jobs") as Dictionary).is_empty())
	return false

# ───── СКОЛЬКО ПРОШЛО ─────

func _close_stage() -> void:
	if _stage != "":
		_was[_stage] = int(_was.get(_stage, 0)) + Time.get_ticks_msec() - _stage_t

func _part() -> float:
	var all := 0.0
	var done := 0.0
	var known := 0.0
	var real := 0.0
	for s: String in _want:
		all += float(_want[s])
		if _was.has(s) and s != _stage:
			done += float(_want[s])
			if s != "scene" and s != "hero":   # чтение с диска: второй раз за запуск — мгновенно, по нему о скорости не судят
				known += float(_want[s])
				real += float(_was[s])
	if all <= 0.0:
		return 0.0
	if _want.has(_stage):
		# этот компьютер может быть быстрее того, где меряли: поправка — по уже пройденным этапам
		var k := real / known if known > all * 0.1 else 1.0
		var x := float(Time.get_ticks_msec() - _stage_t) / maxf(1.0, float(_want[_stage]) * k)
		# этап затянулся — полоска замедляется, но не стоит
		done += float(_want[_stage]) * (x if x < 0.8 else 1.0 - 0.2 * exp(-(x - 0.8) / 0.2))
	return done / all

func _times(kind: String) -> Dictionary:
	var f := ConfigFile.new()
	f.load(FILE)
	var own: Variant = f.get_value("times", kind, null)
	if own is Dictionary and _whole(own):
		return own
	# меряли на медленном компьютере, обычный раза в два-три быстрее
	var out := {}
	var d: Dictionary = TIMES.get(kind.get_slice(" ", 0), {})
	for s: String in d:
		out[s] = float(d[s]) * 0.4
	return out

# замеры целой загрузки, от первого этапа постройки до последнего. По обрывку (загрузка сорвалась или экран появился
# посреди постройки) полоска доходила до 99% в самом начале и стояла там до конца
func _whole(t: Dictionary) -> bool:
	return t.has("land") and t.has("end") or t.has("map") and t.has("cave_end")

func _save_times() -> void:
	if not _whole(_was):
		return
	var f := ConfigFile.new()
	f.load(FILE)
	f.set_value("times", _kind, _was)
	f.save(FILE)

# ───── РИСОВАНИЕ ─────

# показать экран прямо сейчас, посреди сборки
func _draw_now() -> void:
	var x := _from + (1.0 - _from) * (_part() - _from_part) / (1.0 - _from_part)
	_shown = maxf(_shown, minf(x, BEFORE_MAX if _stage in BEFORE else 0.99))
	_paint()
	DisplayServer.process_events()   # иначе macOS решит, что игра не отвечает
	RenderingServer.force_draw()
	_drawn = Time.get_ticks_msec()

func _paint() -> void:
	var cfg := Game.cfg
	var ci := _item
	RenderingServer.canvas_item_clear(ci)
	RenderingServer.canvas_item_set_modulate(ci, Color(1, 1, 1, _alpha))
	var size := get_viewport().get_visible_rect().size
	RenderingServer.canvas_item_add_rect(ci, Rect2(Vector2.ZERO, size).grow(4.0), cfg.load_back)
	var w := minf(cfg.load_width, size.x - cfg.load_margin.x * 2.0)
	var p := size - cfg.load_margin - Vector2(w, cfg.load_thick)
	var c := cfg.load_color
	RenderingServer.canvas_item_add_rect(ci, Rect2(p, Vector2(w, cfg.load_thick)), Color(c, c.a * 0.22))
	RenderingServer.canvas_item_add_rect(ci, Rect2(p, Vector2(w * _shown, cfg.load_thick)), c)
	if _font == null:
		_font = _make_font()
	var right := p.x + w   # где кончается место для подписи
	if cfg.load_percent:
		var num := "%d%%" % int(_shown * 100.0)
		right -= _font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, cfg.load_font_size).x
		_write(num, right, cfg.load_font_size, c)
		right -= 14.0
	if cfg.load_status and _text != "":
		# подпись — от левого края полоски; длинная не налезает на проценты, а выступает влево
		var word := tr(_text)
		var long := _font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, cfg.load_status_size).x
		_write(word, minf(p.x, right - long), cfg.load_status_size, Color(c, c.a * 0.7))

# строка над полоской, x — левый край
func _write(text: String, x: float, px: int, c: Color) -> void:
	var y := get_viewport().get_visible_rect().size.y - Game.cfg.load_margin.y - Game.cfg.load_thick - 10.0 - _font.get_descent(Game.cfg.load_font_size)
	# вне _draw плотность экрана надо назвать самим, иначе на Retina буквы мыльные
	_font.draw_string(_item, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c,
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, get_viewport().get_oversampling())

func _make_font() -> Font:
	var th := ThemeDB.get_project_theme()
	var fv := FontVariation.new()
	fv.base_font = th.default_font if th != null and th.default_font != null else ThemeDB.fallback_font
	# у Cormorant цифры по умолчанию разного роста и ширины: просим ровные, чтобы проценты не прыгали
	var ts := TextServerManager.get_primary_interface()
	fv.opentype_features = {ts.name_to_tag("lnum"): 1, ts.name_to_tag("tnum"): 1}
	return fv
