class_name RecJob
extends RefCounted
## Одна запись видео: очередь кадров и звука, свои потоки сжимают их в JPEG и пишут в .mov. Игра их не ждёт никогда:
## не успевают — кадр пропускается (lost), а время остальных кадров остаётся верным. Кнопка и съёмка — scripts/autoload/recorder.gd.

const THREADS := 2
const QUEUE := 8            # столько кадров ждут сжатия, дальше — пропуск

var path := ""
var size := Vector2i.ZERO
var lost := 0               # не успели сжать
var frames := 0
var ok := false             # файл дописан
var t0 := 0                 # начало, мкс
var _quality := 0.9
var _mov := MovFile.new()
var _threads: Array[Thread] = []
var _jobs: Array[Dictionary] = []
var _ready := {}            # номер → что записать: кадры сжимаются вперемешку, а в файл идут по порядку
var _next_in := 0
var _next_out := 0
var _wait := 0              # кадров в очереди
var _lock := Mutex.new()
var _out := Mutex.new()     # файл
var _sem := Semaphore.new()
var _end := -1.0            # когда остановили, с; −1 — идёт
var _live := 0              # сколько потоков ещё работает
var _cap: AudioEffectCapture
var _rate := 44100
var _got := 0               # звука принято, отсчётов

func start(path_: String, size_: Vector2i, quality: float, cap: AudioEffectCapture) -> bool:
	path = path_
	size = size_
	_quality = quality
	_cap = cap
	_rate = int(AudioServer.get_mix_rate())
	if not _mov.open(path, size, _rate):
		return false
	t0 = Time.get_ticks_usec()
	if _cap != null:
		_cap.clear_buffer()
	_live = THREADS
	for i in THREADS:
		var th := Thread.new()
		th.start(_work.bind(i == 0))
		_threads.append(th)
	return true

func now() -> float:
	return (Time.get_ticks_usec() - t0) / 1000000.0

func bytes() -> int:
	return _mov.bytes() if _end < 0.0 else 0

## есть ли место для ещё одного кадра
func free_slot() -> bool:
	return _wait < QUEUE

func add_frame(rgb: PackedByteArray, t: float) -> void:
	_lock.lock()
	if _end < 0.0:
		_jobs.append({"i": _next_in, "rgb": rgb, "t": t})
		_next_in += 1
		_wait += 1
	_lock.unlock()
	_sem.post()

func stop() -> void:
	_lock.lock()
	if _end < 0.0:
		_end = now()
	_lock.unlock()
	for i in THREADS:
		_sem.post()

func done() -> bool:
	return _live == 0

## дождаться потоков (после done — сразу)
func join() -> void:
	for th in _threads:
		th.wait_to_finish()
	_threads.clear()

func _work(first: bool) -> void:
	while true:
		if first and _cap != null:
			_sound()
			if not _sem.try_wait():
				# звук забираем и без новых кадров: пока грузится мир, картинка стоит, а музыка играет
				OS.delay_msec(4)
				if _end < 0.0:
					continue
		else:
			_sem.wait()
		_lock.lock()
		var j: Dictionary = _jobs.pop_front() if not _jobs.is_empty() else {}
		var over := j.is_empty() and _end >= 0.0
		_lock.unlock()
		if over:
			break
		if j.is_empty():
			continue
		var img := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGB8, j["rgb"])
		j["rgb"] = img.save_jpg_to_buffer(_quality)
		_lock.lock()
		_wait -= 1
		_ready[j["i"]] = j
		_lock.unlock()
		_flush()
	if first and _cap != null:
		_sound()
	_lock.lock()
	_live -= 1
	var last := _live == 0
	if last:
		_live = 1   # done() — только когда файл закрыт
	_lock.unlock()
	if last:
		_flush()
		frames = _mov.frames
		ok = _mov.close(_end)
		_live = 0

func _flush() -> void:
	_out.lock()
	while true:
		_lock.lock()
		var j: Dictionary = _ready.get(_next_out, {})
		_ready.erase(_next_out)
		_lock.unlock()
		if j.is_empty():
			break
		_next_out += 1
		_mov.add_frame(j["rgb"], j["t"])
	_out.unlock()

func _sound() -> void:
	var n := _cap.get_frames_available()
	if n < _rate / 10 and _end < 0.0 and now() - float(_got) / _rate < 0.5:
		return
	var pcm := PackedByteArray()
	if n > 0:
		var src := _cap.get_buffer(n)
		pcm.resize(n * 4)
		for i in n:
			var s := src[i]
			pcm.encode_s16(i * 4, int(clampf(s.x, -1.0, 1.0) * 32767.0))
			pcm.encode_s16(i * 4 + 2, int(clampf(s.y, -1.0, 1.0) * 32767.0))
		_got += n
	# звук пропадал (переключили наушники): тишина на его место, иначе он уедет от картинки
	var gap := int((now() if _end < 0.0 else _end) * _rate) - _got
	if gap > _rate / 3:
		var hush := PackedByteArray()
		hush.resize(gap * 4)
		pcm = hush + pcm
		_got += gap
	_out.lock()
	_mov.add_sound(pcm)
	_out.unlock()
