extends Node
## ЗВУК: Audio.play("hit", позиция) — звук события; Audio.set_context(музыка, фон) — что играет в этом месте;
## Audio.hold("fire", громкость, позиция) — звук, который тянется, пока его просят (костёр, дождь, гул вышки).
## Откуда берётся звук, по порядку: поле в config/audio.tres → твоя папка sounds/sfx (music, ambient) → готовые sounds/stock.
## Кто решает, что звучит вокруг героя, — scripts/common/soundscape.gd.
## Шины (Audio Bus): Music, SFX, Ambient, UI — создаются сами, громкость — из audio.tres.

const DEF_PATH := "res://config/audio.tres"
const EXT := ["ogg", "wav", "mp3"]
const ROOTS := ["res://sounds/%s/", "res://sounds/stock/%s/"]
# слышно дальше обычного: [сколько метров, до скольких метров в полную силу]
const FAR := {"thunder": [900.0, 120.0], "alarm": [220.0, 25.0], "tower_off": [260.0, 30.0], "explosion": [140.0, 14.0], "tower_hum": [130.0, 9.0],
	"step": [60.0, 10.0],   # шаги: камера в 5–10 м от героя не должна их глушить
	"surf": [130.0, 16.0], "pump": [70.0, 7.0], "fire": [28.0, 3.5], "lake": [30.0, 5.0]}
const NOW := ["combat", "boss", "menu", "heart"]   # эта музыка вступает сразу, не выжидая music_hold

var def: AudioDef
var _cache := {}             # папка/id → Array[AudioStream]
var _own := {}               # папка/id → true, если звук не из sounds/stock
var _missing := {}
var _mus: Array[AudioStreamPlayer] = []
var _mus_go: Array[float] = [0.0, 0.0]   # к какой громкости идёт каждый из двух
var _mus_i := 0
var _mus_ctx := ""           # что играет: имя трека без номера ("" — тишина)
var _mus_want := ""          # что просят
var _mus_ask: Array = []     # из чего выбирали, от частного к общему
var _mus_wait := 0.0         # сколько ещё выждать перед сменой
var _mus_gap := 0.0          # тишина до следующего трека
var _mus_at := {}            # трек → [секунда, когда замолчал]: вернулся — продолжит с того же места
var _amb: Array[AudioStreamPlayer] = []
var _amb_i := 0
var _amb_ctx := ""
var _amb_ask: Array = []
var _held := {}              # id → {p, go, v, t}
var _pool3: Array[AudioStreamPlayer3D] = []
var _pool2: Array[AudioStreamPlayer] = []
var _last := {}              # id → время, чтобы один звук не гремел 10 раз за кадр
var _watch_t := 0.0
var _watch := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b: String in ["Music", "SFX", "Ambient", "UI"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_linear = 0.0
		add_child(p)
		p.finished.connect(_music_next.bind(i))
		_mus.append(p)
		var a := AudioStreamPlayer.new()
		a.bus = "Ambient"
		a.volume_linear = 0.0
		add_child(a)
		_amb.append(a)
	for i in 24:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		add_child(p3)
		_pool3.append(p3)
	for i in 8:
		var p2 := AudioStreamPlayer.new()
		p2.bus = "SFX"
		add_child(p2)
		_pool2.append(p2)
	# шаг идёт через свою шину: сам проигрыватель не умеет усилить тихую запись сильнее +3 дБ
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, "Step")
	AudioServer.set_bus_send(AudioServer.bus_count - 1, "SFX")
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, "Voice")
	AudioServer.set_bus_send(AudioServer.bus_count - 1, "SFX")
	_mouth = AudioStreamPlayer3D.new()
	_mouth.bus = "Voice"
	_mouth.max_distance = 60.0
	_mouth.unit_size = 10.0   # как шаги: камера в 5–10 м от героя голос не глушит
	add_child(_mouth)
	reload()
	_watch = _stamp()
	get_tree().node_added.connect(_on_node_added)

## перечитать audio.tres и папки (после правки)
func reload() -> void:
	def = load(DEF_PATH) as AudioDef if ResourceLoader.exists(DEF_PATH) else null
	if def == null:
		def = AudioDef.new()
	_cache.clear()
	_own.clear()
	apply_volumes()

func apply_volumes() -> void:
	if def == null:
		return
	_bus_vol("Master", def.master)
	_bus_vol("Music", def.music_volume)
	_bus_vol("SFX", def.sfx_volume)
	_bus_vol("Step", def.step_volume)
	_bus_vol("Voice", def.voice_volume)
	_bus_vol("Ambient", def.ambient_volume)
	_bus_vol("UI", def.ui_volume)

# мир затих: музыка и звуки вокруг тише, шаги и удары слышны (переход в страшную ночь, 12z1_dread_wave.gd)
func hush(k: float) -> void:
	_bus_vol("Music", def.music_volume * (1.0 - k))
	_bus_vol("Ambient", def.ambient_volume * (1.0 - k))

func _bus_vol(b: String, v: float) -> void:
	v *= float(Game.sv.get("vol_" + b.to_lower(), 1.0))   # «Настройки» → «Звук»
	var i := AudioServer.get_bus_index(b)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))

# в редакторе: audio.tres поменяли или в папку положили файл — игра подхватит на ходу
func _stamp() -> String:
	var s := str(FileWatch.time(DEF_PATH))
	for f: String in ["music", "ambient", "sfx", "voice"]:
		var dir := "res://sounds/%s/" % f
		if DirAccess.dir_exists_absolute(dir):
			for n in FileWatch.files(dir):
				if n.ends_with(".import"):   # появляется, когда редактор файл уже принял
					s += n
	return s

func _process(delta: float) -> void:
	var dt := delta / maxf(0.01, Engine.time_scale)   # замедление в бою музыку не тормозит
	_music_tick(dt)
	var k := dt / 2.0
	for i in 2:
		_fade(_amb[i], 1.0 if i == _amb_i and _amb_ctx != "" else 0.0, k)
	for id: String in _held.keys():
		var h: Dictionary = _held[id]
		h["t"] = float(h["t"]) - dt
		if not is_instance_valid(h["p"]):
			_held.erase(id)
			continue
		var go := float(h["go"]) if float(h["t"]) > 0.0 else 0.0
		h["v"] = move_toward(float(h["v"]), go, dt / 0.8)
		h["p"].set("volume_linear", float(h["v"]) * _vol(id))
		if float(h["v"]) <= 0.0 and go <= 0.0:
			(h["p"] as Node).queue_free()
			_held.erase(id)
	if OS.has_feature("editor"):
		_watch_t -= dt
		if _watch_t <= 0.0:
			_watch_t = 1.5
			var s := _stamp()
			if s != _watch:
				_watch = s
				if ResourceLoader.exists(DEF_PATH):
					Game.reread(DEF_PATH)
				reload()
				set_context(_mus_ask, _amb_ask)

func _fade(p: AudioStreamPlayer, go: float, k: float) -> void:
	if not p.playing:
		return
	p.volume_linear = move_toward(p.volume_linear, go, k)
	if go <= 0.0 and p.volume_linear <= 0.0:
		p.stop()

# громкость одного звука из audio.tres → one_by_one
func _vol(id: String) -> float:
	return float(def.one_by_one.get(id, 1.0)) if def != null else 1.0

## пульт: послушать звук, не дожидаясь события
func preview(id: String, folder := "sfx") -> void:
	var arr := streams(id, folder)
	if arr.is_empty():
		return
	var p := _pool2[0]   # один и тот же: новый звук обрывает прежний
	p.bus = "UI" if id.begins_with("ui_") else ("Step" if id == "step" else ("SFX" if folder == "sfx" else "Ambient"))
	p.stream = arr[randi() % arr.size()]
	p.volume_linear = _vol(id)
	p.pitch_scale = 1.0
	p.play()

## пульт: пройтись по этой земле — шагом, бегом и крадучись. kind: 0 — мои, 1 — новые, 2 — вперемешку
func walk(land: String, kind: int) -> void:
	_walk_n += 1
	var me := _walk_n
	for part: Array in [["", 6, 0.42], ["_run", 7, 0.29], ["_sneak", 4, 0.7]]:
		for i in int(part[1]):
			if me != _walk_n:   # нажали другую кнопку
				return
			Soundscape.foot(null, land, part[0], kind, i % 2 == 0, -8.0)
			await get_tree().create_timer(float(part[2]) * randf_range(0.95, 1.05), true, false, true).timeout
		await get_tree().create_timer(0.35, true, false, true).timeout

var _walk_n := 0

## пульт: значение из audio.tres, ещё не записанное в файл
func try_out(nm: String, v: Variant) -> void:
	def.set(nm, v)
	apply_volumes()
	if nm == "stock" or v is Array:
		_cache.clear()
		_own.clear()

# варианты звука события: поле в audio.tres, иначе файлы <папка>/<id>.ext, <id>_2.ext… — сначала твои, потом готовые
func streams(id: String, folder := "sfx") -> Array:
	var key := folder + "/" + id
	if _cache.has(key):
		return _cache[key]
	var out: Array = []
	var field := id if folder == "sfx" else ("music_" + id if folder == "music" else "amb_" + id)
	var v: Variant = def.get(field) if def != null else null
	if v is Array:
		for s in v:
			if s is AudioStream:
				out.append(s)
	for r in ROOTS.size():
		if not out.is_empty() or r == 1 and def != null and not def.stock:
			break
		out = _files(String(ROOTS[r]) % folder, id)
		if r == 1:
			_cache[key] = out
			return out
	_own[key] = not out.is_empty()
	_cache[key] = out
	return out

func _files(dir: String, id: String) -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		var fn := f.trim_suffix(".import").trim_suffix(".remap")   # в собранной игре файлы лежат как .import
		var base := fn.get_basename()
		if not EXT.has(fn.get_extension().to_lower()):
			continue
		if base == id or (base.begins_with(id + "_") and base.substr(id.length() + 1).is_valid_int()):
			var st := load(dir + fn) as AudioStream if ResourceLoader.exists(dir + fn) else null
			if st != null and not out.has(st):
				out.append(st)
	return out

## первое имя из списка, у которого есть звук ("" — ни у кого). Список — от частного к общему: ["snow_night", "night"]
func first(ids: Array, folder: String) -> String:
	for id: String in ids:
		if id != "" and not streams(id, folder).is_empty():
			return id
	return ""

## звук события. pos — где (3D, тише вдали); без pos — просто звук. vol — ±дБ
## tail — особый вариант того же звука (step_grass + _run): нет такого файла — обычный. С ним высоту сверх pitch не разбрасываем
func play(id: String, pos: Variant = null, vol := 0.0, pitch := 1.0, folder := "sfx", tail := "") -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(id, -1000)) < 40:
		return
	_last[id] = now
	var arr := streams(id, folder)
	if tail != "":
		var arr2 := streams(id + tail, folder)
		if not arr2.is_empty() and (_own.get(folder + "/" + id + tail, false) or not _own.get(folder + "/" + id, false)):   # твой step_grass важнее готового step_grass_run
			arr = arr2
	if arr.is_empty():
		if def != null and def.log_missing and not _missing.has(id):
			_missing[id] = true
			print("[звук] нет звука для события «%s» (sounds/sfx/%s.ogg или поле %s в config/audio.tres)" % [id, id, id])
		return
	var st := _any(arr)
	var prn := def.pitch_random if def != null and not id.begins_with("step_") and not id.begins_with("loot_") else 0.0   # у шагов свой разброс — step_vary, ноты добычи должны быть чистыми
	var pr := maxf(0.05, pitch * (1.0 + randf_range(-prn, prn)))
	var db := vol + linear_to_db(maxf(0.0001, _vol(id)))
	if pos is Vector3:
		var p := _free3()
		var far: Array = FAR.get(id, [40.0, 4.0] if folder == "sfx" else [90.0, 12.0])
		if id.begins_with("step"):
			far = FAR["step"]
		p.bus = "Step" if id == "step" else ("SFX" if folder == "sfx" else "Ambient")
		p.max_distance = far[0]
		p.unit_size = far[1]
		p.stream = st
		p.volume_db = db
		p.pitch_scale = pr
		p.global_position = pos
		p.play()
	else:
		var p := _free2()
		p.bus = "UI" if id.begins_with("ui_") else ("Step" if id == "step" else "SFX")
		p.stream = st
		p.volume_db = db
		p.pitch_scale = pr
		p.play()

# случайный вариант, но не один из недавних: повтор подряд ухо замечает сразу
var _late: Array = []

func _any(arr: Array) -> AudioStream:
	var st: AudioStream = arr[randi() % arr.size()]
	for i in 6:
		if arr.size() < 2 or not _late.slice(-mini(arr.size() / 2, _late.size())).has(st) or _late.is_empty():
			break
		st = arr[randi() % arr.size()]
	_late.append(st)
	if _late.size() > 12:
		_late.pop_front()
	return st

# ───── ГОЛОС ГЕРОЯ ─────

var _mouth: AudioStreamPlayer3D   # рот один: новый вскрик обрывает прежний
var _voice_at := {}               # что крикнул → когда
var voice_who := 2                # кто герой: 0 — молчит, 1 — девушка, 2 — парень, 3 — писклявый аниме (ставит 05c_worn.gd)

func voice_set() -> int:
	return 1 if voice_who == 3 else def.voice_girl if voice_who == 1 else def.voice_boy

## вскрик героя: attack, jump, hurt, heal. sure — обязательно (сильный удар), иначе с частотой из audio.tres → «Голос героя»
func voice(kind: String, pos: Vector3, sure := false) -> void:
	if def == null or not def.voice or voice_who == 0:
		return
	var now := Time.get_ticks_msec()
	var often := float(def.get("voice_" + kind))
	if often <= 0.0 or not sure and randf() >= often:
		return
	var rest := def.voice_pause * (2.0 if kind == "hurt" else 1.0)   # в огне больно каждые полсекунды — не визжать без остановки
	if not sure and now - int(_voice_at.get(kind, -100000)) < int(rest * 1000.0):
		return
	if _mouth.playing and kind != "hurt":   # перебить может только боль
		return
	var arr := voices(kind, voice_set())
	if arr.is_empty():
		return
	_voice_at[kind] = now
	_say_it(_any(arr), pos)

func _say_it(st: AudioStream, pos: Vector3) -> void:
	_mouth.stream = st
	_mouth.pitch_scale = def.voice_pitch * randf_range(0.97, 1.03)
	_mouth.global_position = pos
	_mouth.play()

## записи вскрика: сначала твои (sounds/voice/attack.wav), потом готовый голос who
func voices(kind: String, who: int) -> Array:
	var own := streams(kind, "voice")
	return own if not own.is_empty() else streams(kind, "voice/%d" % who)

## пульт: послушать голос who — по одному вскрику каждого вида
var _voice_n := 0

func voice_try(who: int) -> void:
	_voice_n += 1
	var me := _voice_n
	for kind: String in ["attack", "attack", "jump", "hurt", "heal"]:
		var arr := voices(kind, who)
		if arr.is_empty():
			continue
		var p := _pool2[0]
		p.bus = "Voice"
		p.stream = _any(arr)
		p.volume_linear = 1.0
		p.pitch_scale = def.voice_pitch
		p.play()
		await get_tree().create_timer(0.8, true, false, true).timeout
		if me != _voice_n:   # нажали другую кнопку
			return

## звук вида: enemy_alert_rat, а если такого нет — общий enemy_alert. Твой общий звук важнее готового частного
func play_of(id: String, kind: String, pos: Variant = null, vol := 0.0, pitch := 1.0) -> void:
	var one := id + "_" + kind
	if not streams(one).is_empty() and (_own.get("sfx/" + one, false) or not (not streams(id).is_empty() and _own.get("sfx/" + id, false))):
		id = one
	play(id, pos, vol, pitch)

func _free3() -> AudioStreamPlayer3D:
	for p in _pool3:
		if not p.playing:
			return p
	return _pool3[randi() % _pool3.size()]

func _free2() -> AudioStreamPlayer:
	for p in _pool2:
		if not p.playing:
			return p
	return _pool2[randi() % _pool2.size()]

## звук тянется, пока его просят: зови хотя бы раз в секунду. vol 0..1; pos — откуда слышно (без него — отовсюду)
func hold(id: String, vol: float, pos: Variant = null) -> void:
	if not _held.has(id):
		if vol <= 0.01:
			return
		var arr := streams(id, "ambient")
		if arr.is_empty():
			return
		var p: Node
		if pos is Vector3:
			var p3 := AudioStreamPlayer3D.new()
			var far: Array = FAR.get(id, [40.0, 4.0])
			p3.max_distance = far[0]
			p3.unit_size = far[1]
			p = p3
		else:
			p = AudioStreamPlayer.new()
		p.set("bus", "Ambient")
		p.set("stream", _ring(arr[randi() % arr.size()]))
		p.set("volume_linear", 0.0)
		add_child(p)
		if pos is Vector3:
			(p as Node3D).global_position = pos
		p.call("play", randf() * float((arr[0] as AudioStream).get_length()) * 0.9)
		_held[id] = {"p": p, "go": vol, "v": 0.0, "t": 1.2}
	var h: Dictionary = _held[id]
	h["go"] = vol
	h["t"] = 1.2
	if pos is Vector3 and h["p"] is Node3D:
		(h["p"] as Node3D).global_position = pos

# тот же звук, но по кругу без паузы
func _ring(s: AudioStream) -> AudioStream:
	var r := s.duplicate() as AudioStream
	if r is AudioStreamWAV:
		var w := r as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	elif r.get("loop") != null:
		r.set("loop", true)
	return r

# ───── МУЗЫКА И ФОН ПО МЕСТУ ─────

## что должно играть здесь. Имя или список имён от частного к общему — возьмётся первое, у которого есть файл. "" — тишина
func set_context(music: Variant, ambient: Variant) -> void:
	_mus_ask = music if music is Array else [String(music)]
	_amb_ask = ambient if ambient is Array else [String(ambient)]
	var m := first(_mus_ask, "music")
	if m != _mus_want:
		_mus_want = m
		_mus_wait = 0.0 if NOW.has(m) or NOW.has(_mus_ctx) or _mus_ctx == "" or def == null else def.music_hold
	var a := first(_amb_ask, "ambient")
	if a != _amb_ctx:
		_amb_ctx = a
		if a != "":
			_amb_i = 1 - _amb_i
			var arr := streams(a, "ambient")
			_amb[_amb_i].stream = _ring(arr[randi() % arr.size()])
			_amb[_amb_i].volume_linear = 0.0
			_amb[_amb_i].play(randf() * _amb[_amb_i].stream.get_length() * 0.9)

func music_context() -> String:
	return _mus_ctx

## строка для пульта: что играет и чего не хватает
func now_text() -> String:
	var m := "тишина" if _mus_ctx == "" else "sounds/music/%s" % _mus_ctx
	if _mus_ctx != "" and _mus_gap > 0.0:
		m += " (пауза между треками)"
	var t := "Музыка: %s." % m
	if not _mus_ask.is_empty() and String(_mus_ask[0]) != "":
		t += " Здесь подошёл бы трек с именем: %s." % ", ".join(_mus_ask)
	t += "\nФон: %s." % ("тишина" if _amb_ctx == "" else _amb_ctx)
	if not _held.is_empty():
		t += " Рядом слышно: %s." % ", ".join(_held.keys())
	return t

func _music_tick(dt: float) -> void:
	if _mus_want != _mus_ctx:
		_mus_wait -= dt
		if _mus_wait <= 0.0:
			_mus_ctx = _mus_want
			_music_start()
	elif _mus_ctx != "" and _mus_gap > 0.0:
		_mus_gap -= dt
		if _mus_gap <= 0.0:
			_music_put(_mus_i, _pick(_mus[_mus_i].stream), false)
			_mus[_mus_i].volume_linear = 1.0
	var cf := maxf(0.05, def.crossfade if def != null else 2.0)
	for i in 2:
		var p := _mus[i]
		var on := p.playing
		if on and _mus_go[i] <= 0.0 and p.volume_linear - dt / cf <= 0.0:
			_mus_at[p.stream] = [p.get_playback_position(), Time.get_ticks_msec()]
		_fade(p, _mus_go[i], dt / cf)

func _pick(not_this: AudioStream) -> AudioStream:
	var arr := streams(_mus_ctx, "music").duplicate()
	if arr.size() > 1:
		arr.erase(not_this)
	return arr[randi() % arr.size()] if not arr.is_empty() else null

func _music_start() -> void:
	_mus_gap = 0.0
	_mus_go[_mus_i] = 0.0
	if _mus_ctx == "":
		return
	var arr := streams(_mus_ctx, "music")
	# трек этого места ещё не дозатих — пусть играет дальше
	for i in 2:
		if _mus[i].playing and arr.has(_mus[i].stream):
			_mus_i = i
			_mus_go[i] = 1.0
			return
	_mus_i = 1 - _mus_i
	_mus[_mus_i].volume_linear = 0.0
	_mus_go[_mus_i] = 1.0
	_music_put(_mus_i, _pick(null), true)

func _music_put(i: int, st: AudioStream, back: bool) -> void:
	if st == null:
		return
	_mus[i].stream = st
	var at := 0.0
	if back and def != null and def.music_back > 0.0:
		for s: AudioStream in streams(_mus_ctx, "music"):   # недавно отсюда ушёл — продолжить тот же трек
			var w: Array = _mus_at.get(s, [])
			if not w.is_empty() and Time.get_ticks_msec() - int(w[1]) < int(def.music_back * 60000.0):
				_mus[i].stream = s
				at = w[0]
	_mus[i].play(at)

func _music_next(i: int) -> void:
	_mus_at.erase(_mus[i].stream)
	if i != _mus_i or _mus_ctx == "":
		return
	var g := Vector2.ZERO if def == null or NOW.has(_mus_ctx) else def.music_gap
	_mus_gap = maxf(0.001, randf_range(g.x, maxf(g.x, g.y)))

# все кнопки игры щёлкают сами
func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("no_click"):
		(n as BaseButton).pressed.connect(func() -> void:
			if def == null or not def.ui_click_off:
				play("ui_click"))
