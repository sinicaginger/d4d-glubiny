extends Node
## ЗАПИСЬ ВИДЕО (F2, game_config → «Интерфейс» → «Запись видео»). Работает везде: в мире, на паузе, в меню; интерфейс спрятан (F1) — его нет и в видео.
## Почему не тормозит: снимается уже готовый кадр игры, видеокарта сама уменьшает его и отдаёт, когда ей удобно (ждать её не нужно),
## сжимают кадры отдельные потоки (RecJob). После остановки система Mac сама переводит запись в обычный .mp4 в фоне.
## Метка записи и сообщение видны только на экране: они кладутся поверх окна отдельно и в видео не попадают.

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
	if size.x < 16 or size.y < 16:
		return false
	if Game.cfg.rec_sound:
		_cap = AudioEffectCapture.new()
		_cap.buffer_length = 2.0
		AudioServer.add_bus_effect(0, _cap)
	var j := RecJob.new()
	var stamp := Time.get_datetime_string_from_system().replace("T", " ").replace(":", "-")
	if not j.start(dir.path_join(stamp + ".mov"), size, Game.cfg.rec_quality, _cap):
		_sound_off()
		_say("Не получилось создать файл в папке %s" % dir, 6.0)
		return false
	job = j
	_next = 0.0
	_sent = 0
	_check = 0
	_note = ""
	RenderingServer.frame_post_draw.connect(_shot)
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
	RenderingServer.call_on_render_thread(_grab.bind(job, tex, get_tree().root.size, t))

func _warm() -> void:
	if _pipe.is_valid():
		return
	_shader = _rd.shader_create_from_spirv((load(GLSL) as RDShaderFile).get_spirv())
	_pipe = _rd.compute_pipeline_create(_shader)
	var st := RDSamplerState.new()
	st.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	st.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_samp = _rd.sampler_create(st)

func _grab(j: RecJob, tex: RID, win: Vector2i, t: float) -> void:
	var src := RenderingServer.texture_get_rd_texture(tex)
	if not src.is_valid() or win.x < 1 or win.y < 1:
		_sent -= 1
		return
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
		text = "%d:%02d" % [s / 60, s % 60]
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
