extends Node
## ЗВУК: Audio.play("hit", позиция) — звук события; Audio.set_context("day", "day") — музыка и фон.
## Звуки берутся из config/audio.tres (AudioDef) или из папок sounds/sfx, sounds/music, sounds/ambient по имени события.
## Шины (Audio Bus): Music, SFX, Ambient, UI — создаются сами, громкость — из audio.tres.

const DEF_PATH := "res://config/audio.tres"
const EXT := ["ogg", "wav", "mp3"]

var def: AudioDef
var _cache := {}             # id → Array[AudioStream]
var _missing := {}
var _mus: Array[AudioStreamPlayer] = []
var _mus_i := 0
var _mus_ctx := ""
var _amb: AudioStreamPlayer
var _amb_ctx := ""
var _pool3: Array[AudioStreamPlayer3D] = []
var _pool2: Array[AudioStreamPlayer] = []
var _last := {}              # id → время, чтобы один звук не гремел 10 раз за кадр

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reload()
	for b: String in ["Music", "SFX", "Ambient", "UI"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -80.0
		add_child(p)
		p.finished.connect(_music_next.bind(p))
		_mus.append(p)
	_amb = AudioStreamPlayer.new()
	_amb.bus = "Ambient"
	add_child(_amb)
	_amb.finished.connect(func() -> void:
		if _amb.stream != null:
			_amb.play())
	for i in 24:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.max_distance = 40.0
		p3.unit_size = 4.0
		add_child(p3)
		_pool3.append(p3)
	for i in 8:
		var p2 := AudioStreamPlayer.new()
		p2.bus = "SFX"
		add_child(p2)
		_pool2.append(p2)
	apply_volumes()
	get_tree().node_added.connect(_on_node_added)

## перечитать audio.tres и папки (после правки)
func reload() -> void:
	def = load(DEF_PATH) as AudioDef if ResourceLoader.exists(DEF_PATH) else null
	if def == null:
		def = AudioDef.new()
	_cache.clear()
	apply_volumes()

func apply_volumes() -> void:
	if def == null:
		return
	_bus_vol("Master", def.master)
	_bus_vol("Music", def.music_volume)
	_bus_vol("SFX", def.sfx_volume)
	_bus_vol("Ambient", def.ambient_volume)
	_bus_vol("UI", def.ui_volume)

func _bus_vol(b: String, v: float) -> void:
	var i := AudioServer.get_bus_index(b)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))

# варианты звука события: поле в audio.tres, иначе файлы <папка>/<id>.ext, <id>_2.ext…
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
	if out.is_empty():
		var dir := "res://sounds/%s/" % folder
		if DirAccess.dir_exists_absolute(dir):
			for f in DirAccess.get_files_at(dir):
				var fn := f.trim_suffix(".import").trim_suffix(".remap")   # в собранной игре файлы лежат как .import
				var base := fn.get_basename()
				if not EXT.has(fn.get_extension().to_lower()):
					continue
				if base == id or (base.begins_with(id + "_") and base.substr(id.length() + 1).is_valid_int()):
					var st := load(dir + fn) as AudioStream
					if st != null and not out.has(st):
						out.append(st)
	_cache[key] = out
	return out

## звук события. pos — где (3D, тише вдали); без pos — просто звук. vol — ±дБ
func play(id: String, pos: Variant = null, vol := 0.0, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(id, -1000)) < 40:
		return
	_last[id] = now
	var arr := streams(id)
	if arr.is_empty():
		if def != null and def.log_missing and not _missing.has(id):
			_missing[id] = true
			print("[звук] нет звука для события «%s» (sounds/sfx/%s.ogg или поле %s в config/audio.tres)" % [id, id, id])
		return
	var st: AudioStream = arr[randi() % arr.size()]
	var prn := def.pitch_random if def != null else 0.0
	var pr := pitch * (1.0 + randf_range(-prn, prn))
	if pos is Vector3:
		var p := _free3()
		p.stream = st
		p.volume_db = vol
		p.pitch_scale = pr
		p.global_position = pos
		p.play()
	else:
		var p := _free2()
		p.bus = "UI" if id.begins_with("ui_") else "SFX"
		p.stream = st
		p.volume_db = vol
		p.pitch_scale = pr
		p.play()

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

## музыка и фон по месту: menu, village, day, night, cave, combat, boss. "" — тишина
func set_context(music: String, ambient: String) -> void:
	if music != _mus_ctx:
		_mus_ctx = music
		_music_start()
	if ambient != _amb_ctx:
		_amb_ctx = ambient
		var arr := streams(ambient, "ambient") if ambient != "" else []
		var tw := create_tween()
		tw.tween_property(_amb, "volume_db", -40.0, 1.0)
		tw.tween_callback(func() -> void:
			_amb.stream = arr[randi() % arr.size()] if not arr.is_empty() else null
			if _amb.stream != null:
				_amb.play()
			else:
				_amb.stop())
		tw.tween_property(_amb, "volume_db", 0.0, 1.5)

func music_context() -> String:
	return _mus_ctx

func _music_start() -> void:
	var arr := streams(_mus_ctx, "music") if _mus_ctx != "" else []
	var old := _mus[_mus_i]
	_mus_i = 1 - _mus_i
	var nw := _mus[_mus_i]
	var cf := def.crossfade if def != null else 2.0
	var st: AudioStream = arr[randi() % arr.size()] if not arr.is_empty() else null
	if old.playing and st != null and old.stream == st:
		_mus_i = 1 - _mus_i   # тот же трек — пусть играет
		old.volume_db = 0.0
		return
	if old.playing:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -80.0, cf)
		tw.tween_callback(old.stop)
	if st == null:
		nw.stop()
		return
	nw.stream = st
	nw.volume_db = -40.0
	nw.play()
	var tw2 := create_tween()
	tw2.tween_property(nw, "volume_db", 0.0, cf)

func _music_next(p: AudioStreamPlayer) -> void:
	if p != _mus[_mus_i]:
		return
	var arr := streams(_mus_ctx, "music") if _mus_ctx != "" else []
	if arr.is_empty():
		return
	p.stream = arr[randi() % arr.size()]
	p.play()

# все кнопки игры щёлкают сами
func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("no_click"):
		(n as BaseButton).pressed.connect(func() -> void:
			if def == null or not def.ui_click_off:
				play("ui_click"))
