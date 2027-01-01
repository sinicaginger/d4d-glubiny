extends Node
## ЗАПИСЬ ВИДЕО (F2, game_config → «Интерфейс» → «Запись видео»). Работает везде: в мире, на паузе, в меню; интерфейс спрятан (F1) — его нет и в видео.
## Почему не тормозит: снимается уже готовый кадр игры, видеокарта сама уменьшает его и отдаёт, когда ей удобно (ждать её не нужно),
## сжимают кадры отдельные потоки (RecJob). После остановки система Mac сама переводит запись в обычный .mp4 в фоне.
## РИЛС (окно «Настройки» → «Запись», хранится в Game.sv["rec_mode"]): в видео идёт середина окна 9:16, герой посередине, интерфейс прячется сам.
## reel — играешь во весь экран, границы кадра видны двумя линиями; sharp — игра сама рисует только этот кадр, и вся чёткость достаётся ему; wide — весь экран.
## Метка записи, линии и сообщение видны только на экране: они кладутся поверх окна отдельно и в видео не попадают.

const GLSL := "res://shaders/rec_frame.glsl"
const FOLDER := "Dreamfields"
const MIN_FREE := 3 << 30   # меньше стольких байт на диске — запись останавливается сама
# avconvert есть в каждом Mac. taskpolicy -b — на экономных ядрах, чтобы игра не заметила. Не вышло — остаётся .mov
const PACK := "taskpolicy -b avconvert --source \"$1\" --output \"$2\" --preset %s --replace && mv -f \"$2\" \"$3\" && rm -f \"$1\"; rm -f \"$2\""

var job: RecJob
var _old: Array[RecJob] = []        # дописываются
var _packs: Array[Dictionary] = []  # переводятся в mp4: {pid, src, dst, note}
var _cap: AudioEffectCapture
var _next := 0.0
var _check := 0
var _sent := 0          # кадров попросили у видеокарты и ещё не получили
# видеокарта
var _rd: RenderingDevice
var _shader := RID()
var _pipe := RID()
var _buf := RID()
var _samp := RID()
var _buf_size := 0
# рилс
const REEL := 9.0 / 16.0
const MODES := ["reel", "sharp", "wide"]
var reel := false                   # идущая запись — вертикальная
var _sharp := false                 # и окно на это время сужено до кадра
var _own := 0                       # сцена, где интерфейс спрятали мы
var _was_hidden := false
var _win0 := []                     # каким было окно до сужения
var _lines: Array[SubViewport] = []
# метка
var _vp: SubViewport
var _lbl: Label
var _dot: Panel
var _note := ""
var _note_till := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	set_process(false)
	# подготовить видеокарту заранее, пока открывается меню: иначе первая запись начиналась бы с заминки
	await get_tree().create_timer(1.0, true, false, true).timeout
	_rd = RenderingServer.get_rendering_device()
	if _rd != null:
		RenderingServer.call_on_render_thread(_warm)

static func mode() -> String:
	var m := String(Game.sv.get("rec_mode", MODES[0]))
	return m if m in MODES else MODES[0]

func recording() -> bool:
	return job != null

static func folder() -> String:
	var base := OS.get_system_dir(OS.SYSTEM_DIR_MOVIES)
	if base == "" or not DirAccess.dir_exists_absolute(base):
		base = OS.get_user_data_dir()
	return base.path_join(FOLDER)

func open_folder() -> void:
	DirAccess.make_dir_recursive_absolute(folder())
	OS.shell_open(folder())

func _input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if k == null or not k.pressed or k.echo or Game.cfg.key_rec == "":
		return
	if k.physical_keycode != OS.find_keycode_from_string(Game.cfg.key_rec):
		return
	var f := get_viewport().gui_get_focus_owner()
	if (f is LineEdit or f is TextEdit) and k.unicode != 0:
		return   # пишут имя мира, а запись стоит на букве
	get_viewport().set_input_as_handled()
	toggle()

func toggle() -> void:
	if job != null:
		stop()
	else:
		start()

func start() -> bool:
	if job != null:
		return false
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		_say("Запись работает только с обычной графикой игры (Forward+)", 5.0)
		return false
	var dir := folder()
	DirAccess.make_dir_recursive_absolute(dir)
	if _low_disk(dir):
		_say("Для записи мало места на диске", 5.0)
		return false
	var win := get_tree().root.size
	var h := mini(Game.cfg.rec_height, win.y)
	var size := Vector2i(roundi(float(h) * win.x / win.y / 4.0) * 4, h & ~1)
	reel = mode() != "wide"
	if reel:   # ровно столько, сколько ждут Reels, TikTok и Shorts: 1080×1920
		size = Vector2i(Game.cfg.rec_height, Game.cfg.rec_height * 16 / 9)
	if size.x < 16 or size.y < 16:
		return false
	if Game.cfg.rec_sound:
		_cap = AudioEffectCapture.new()
		_cap.buffer_length = 2.0
		AudioServer.add_bus_effect(0, _cap)
	var j := RecJob.new()
	var stamp := Time.get_datetime_string_from_system().replace("T", " ").replace(":", "-")
	if not j.start(dir.path_join(stamp + (" 9x16" if reel else "") + ".mov"), size, Game.cfg.rec_quality, _cap):
		_sound_off()
		_say("Не получилось создать файл в папке %s" % dir, 6.0)
		return false
	job = j
	_next = 0.15 if reel else 0.0   # интерфейс прячется к следующему кадру
	_sent = 0
	_check = 0
	_note = ""
	RenderingServer.frame_post_draw.connect(_shot)
	_reel_tick()
	set_process(true)
	return true

func stop(note := "") -> void:
	if job == null:
		return
	if RenderingServer.frame_post_draw.is_connected(_shot):
		RenderingServer.frame_post_draw.disconnect(_shot)
	job.stop()
	job.set_meta("note", note)
	_old.append(job)
	job = null
	_reel_off()
	_sound_off()
	_say("Сохраняю видео…", 600.0)

func _sound_off() -> void:
	if _cap == null:
		return
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _cap:
			AudioServer.remove_bus_effect(0, i)
			break
	_cap = null

func _low_disk(dir: String) -> bool:
	var d := DirAccess.open(dir)
	var left := d.get_space_left() if d != null else 0
	return left > 0 and left < MIN_FREE

# ───── РИЛС ─────

# каждый кадр: сцену могли сменить, открыть меню или карту, нажать F1
func _reel_tick() -> void:
	if job == null or not reel:
		return
	var sc := get_tree().current_scene
	var game := sc != null and "ui_hidden" in sc and "scr" in sc
	if game and (Game.cfg.rec_reel_clean or mode() == "sharp") and _own != sc.get_instance_id():
		_own = sc.get_instance_id()
		_was_hidden = sc.ui_hidden
		sc.ui_hidden = true   # F1 посреди записи вернёт
	# в узкое окно интерфейс не поместится: с ним, в меню и на карте окно обычное, а в видео идёт его середина
	_narrow(mode() == "sharp" and game and sc.ui_hidden and sc.scr == "play" and not sc.big_map)
	_lines_put()

# открывается меню: не ждать своего кадра
func widen() -> void:
	_narrow(false)

func _reel_off() -> void:
	_narrow(false)
	_lines_off()
	var sc := instance_from_id(_own) if _own != 0 else null
	if is_instance_valid(sc) and not _was_hidden:
		sc.ui_hidden = false
	_own = 0

func _narrow(on: bool) -> void:
	if on == _sharp:
		return
	_sharp = on
	var w := get_tree().root
	if on:
		_win0 = [w.content_scale_aspect, w.content_scale_size]
		# точек в кадре втрое меньше, чем в окне, — на столько же чётче его можно нарисовать, видеокарте не тяжелее
		Gfx.reel_k = sqrt(maxf(float(w.size.x) / w.size.y / REEL, 1.0)) * 0.95
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		w.content_scale_size = Vector2i(roundi(w.content_scale_size.y * REEL), w.content_scale_size.y)
	else:
		Gfx.reel_k = 1.0
		w.content_scale_aspect = _win0[0]
		w.content_scale_size = _win0[1]
	Gfx.view_again()

# две тонкие линии сразу за краями кадра: тоже поверх окна, в видео их нет
func _lines_put() -> void:
	var win := get_tree().root.size
	var part := roundi(win.y * REEL)
	if not Game.cfg.rec_reel_lines or _sharp or part >= win.x:
		_lines_off()
		return
	var wide := maxi(2, roundi(win.y / 600.0))
	if _lines.is_empty():
		for i in 2:
			var v := SubViewport.new()
			v.disable_3d = true
			v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			var c := ColorRect.new()
			c.color = Color(0.93, 0.95, 1.0)
			c.set_anchors_preset(Control.PRESET_FULL_RECT)
			v.add_child(c)
			add_child(v)
			RenderingServer.viewport_set_parent_viewport(v.get_viewport_rid(), RID())
			_lines.append(v)
	var left := (win.x - part) / 2
	for i in 2:
		_lines[i].size = Vector2i(wide, win.y)
		RenderingServer.viewport_attach_to_screen(_lines[i].get_viewport_rid(), Rect2(left - wide if i == 0 else left + part, 0, wide, win.y), get_tree().root.get_window_id())

func _lines_off() -> void:
	for v in _lines:
		RenderingServer.viewport_attach_to_screen(v.get_viewport_rid(), Rect2(), DisplayServer.INVALID_WINDOW_ID)
		v.queue_free()
	_lines.clear()

# ───── КАДР ─────

func _shot() -> void:
	if job == null:
		return
	var t := job.now()
	var step := 1.0 / maxf(Game.cfg.rec_fps, 1.0)
	if t < _next - step * 0.3:
		return
	_next = t if t > _next + step else _next + step
	if _sent + job._wait >= RecJob.QUEUE:
		job.lost += 1
		return
	_sent += 1
	var tex := get_tree().root.get_texture().get_rid()
	RenderingServer.call_on_render_thread(_grab.bind(job, tex, reel, t))

func _warm() -> void:
	if _pipe.is_valid():
		return
	_shader = _rd.shader_create_from_spirv((load(GLSL) as RDShaderFile).get_spirv())
	_pipe = _rd.compute_pipeline_create(_shader)
	var st := RDSamplerState.new()
	st.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	st.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_samp = _rd.sampler_create(st)

func _grab(j: RecJob, tex: RID, fill: bool, t: float) -> void:
	var src := RenderingServer.texture_get_rd_texture(tex)
	if not src.is_valid():
		_sent -= 1
		return
	var fmt := _rd.texture_get_format(src)
	var win := Vector2i(fmt.width, fmt.height)
	_warm()
	var need := j.size.x * j.size.y * 3
	if _buf_size != need:
		if _buf.is_valid():
			_rd.free_rid(_buf)
		_buf = _rd.storage_buffer_create(need)
		_buf_size = need
	var u0 := RDUniform.new()
	u0.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u0.binding = 0
	u0.add_id(_samp)
	u0.add_id(src)
	var u1 := RDUniform.new()
	u1.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	u1.binding = 1
	u1.add_id(_buf)
	var uset := UniformSetCacheRD.get_cache(_shader, 0, [u0, u1])
	# окно поменяло форму посреди записи — картинка вписывается целиком
	var zoom := minf(float(j.size.x) / win.x, float(j.size.y) / win.y)
	if fill:   # рилс: картинка закрывает кадр целиком, лишнее по бокам отрезано
		zoom = maxf(float(j.size.x) / win.x, float(j.size.y) / win.y)
	var part := Vector2(win) * zoom / Vector2(j.size)
	if absf(part.x - 1.0) < 0.004 and absf(part.y - 1.0) < 0.004:
		part = Vector2.ONE
	var tap := Vector2.ONE * maxf(1.0 / zoom - 1.0, 0.0) * 0.25 / Vector2(win)
	var pc := PackedInt32Array([j.size.x, j.size.y]).to_byte_array() + PackedFloat32Array([part.x, part.y, tap.x, tap.y, 0.0, 0.0]).to_byte_array()
	var cl := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, _pipe)
	_rd.compute_list_bind_uniform_set(cl, uset, 0)
	_rd.compute_list_set_push_constant(cl, pc, pc.size())
	_rd.compute_list_dispatch(cl, ceili(j.size.x / 32.0), ceili(j.size.y / 8.0), 1)
	_rd.compute_list_end()
	if _rd.buffer_get_data_async(_buf, _come.bind(j, t)) != OK:
		_sent -= 1

func _come(rgb: PackedByteArray, j: RecJob, t: float) -> void:
	if j != job:
		return
	_sent -= 1
	j.add_frame(rgb, t)

# ───── ПОСЛЕ ОСТАНОВКИ ─────

func _process(_d: float) -> void:
	var ms := Time.get_ticks_msec()
	if job != null and ms > _check:
		_check = ms + 5000
		if _low_disk(folder()):
			stop("на диске кончается место")
	for j: RecJob in _old.duplicate():
		if j.done():
			j.join()
			_old.erase(j)
			_saved(j)
	for p: Dictionary in _packs.duplicate():
		if not OS.is_process_running(p["pid"]):
			_packs.erase(p)
			var fine := FileAccess.file_exists(p["dst"])
			_say(_where(p["dst"] if fine else p["src"], p["note"]), 7.0)
	_reel_tick()
	_mark(ms)
	if job == null and _old.is_empty() and _packs.is_empty() and ms > _note_till:
		_mark_off()
		set_process(false)

func _saved(j: RecJob) -> void:
	var note := String(j.get_meta("note", ""))
	if not j.ok:
		DirAccess.remove_absolute(j.path)
		_say("Видео не получилось сохранить", 6.0)
		return
	if j.lost > 0 and j.lost * 20 > j.frames:
		note += ("; " if note != "" else "") + "пропущено кадров: %d из %d" % [j.lost, j.lost + j.frames]
	if not _pack(j.path, note):
		_say(_where(j.path, note), 7.0)

func _pack(src: String, note: String) -> bool:
	if OS.get_name() != "macOS" or not FileAccess.file_exists("/usr/bin/avconvert"):
		return false
	var dst := src.get_basename() + ".mp4"
	var tmp := src.get_base_dir().path_join("." + dst.get_file())
	var pid := OS.create_process("/bin/sh", ["-c", PACK % "PresetHighestQuality", "sh", src, tmp, dst])
	if pid <= 0:
		return false
	_packs.append({"pid": pid, "src": src, "dst": dst, "note": note})
	return true

func _where(path: String, note: String) -> String:
	var base := path.get_base_dir().get_base_dir()
	var at := "Фильмы → " + FOLDER if base == OS.get_system_dir(OS.SYSTEM_DIR_MOVIES) else path.get_base_dir()
	return "Видео готово: %s → %s" % [at, path.get_file()] + (" (%s)" % note if note != "" else "")

# игру закрыли посреди записи: дописать файл, в mp4 его переведёт система уже без игры
func _exit_tree() -> void:
	stop()
	for j in _old:
		j.join()
		if j.ok:
			_pack(j.path, "")
	_old.clear()
	_mark_off()
	for r: RID in [_buf, _samp, _shader]:
		if r.is_valid():
			_rd.free_rid(r)

# ───── МЕТКА: свой маленький экран поверх окна, в видео его нет ─────

func _say(text: String, sec: float) -> void:
	_note = text
	_note_till = Time.get_ticks_msec() + int(sec * 1000.0)
	set_process(true)

func _mark(ms: int) -> void:
	var text := ""
	if job != null and Game.cfg.rec_mark:
		var s := int(job.now())
		text = ("9:16   " if reel else "") + "%d:%02d" % [s / 60, s % 60]
	elif job == null and ms < _note_till:
		text = _note
	if text == "":
		_mark_off()
		return
	if _vp == null:
		_mark_build()
	_dot.visible = job != null
	_dot.modulate.a = 1.0 if ms % 1400 < 900 else 0.35
	_lbl.text = text
	var root := get_tree().root
	var k := maxf(root.get_final_transform().get_scale().y, 0.5)
	_lbl.add_theme_font_size_override("font_size", roundi(16 * k))
	var left := 26.0 * k if job != null else 12.0 * k
	var box := Vector2i(Vector2(left + _lbl.get_minimum_size().x + 12.0 * k, 28.0 * k).ceil())
	_vp.size = box
	_lbl.position = Vector2(left, 0)
	_lbl.size = Vector2(box.x - left, box.y)
	_dot.size = Vector2.ONE * 10.0 * k
	_dot.position = Vector2(10.0 * k, (box.y - _dot.size.y) * 0.5)
	var at := root.size - box - Vector2i.ONE * int(14.0 * k)
	RenderingServer.viewport_attach_to_screen(_vp.get_viewport_rid(), Rect2(at, box), root.get_window_id())

func _mark_build() -> void:
	_vp = SubViewport.new()
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp.add_child(bg)
	_dot = Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1.0, 0.22, 0.2)
	st.set_corner_radius_all(64)
	_dot.add_theme_stylebox_override("panel", st)
	_vp.add_child(_dot)
	_lbl = Label.new()
	_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vp.add_child(_lbl)
	add_child(_vp)
	RenderingServer.viewport_set_parent_viewport(_vp.get_viewport_rid(), RID())

func _mark_off() -> void:
	if _vp == null:
		return
	RenderingServer.viewport_attach_to_screen(_vp.get_viewport_rid(), Rect2(), DisplayServer.INVALID_WINDOW_ID)
	_vp.queue_free()
	_vp = null
