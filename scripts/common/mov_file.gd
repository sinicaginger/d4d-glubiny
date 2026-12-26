class_name MovFile
extends RefCounted
## Видеофайл .mov: кадры — готовые JPEG, у каждого своё время, звук — 16 бит стерео без сжатия. Открывается QuickTime.
## Кадры и звук дописываются по ходу дела, оглавление — в конце (close). Пишет один поток за раз: за этим следит вызывающий.

const SCALE := 10000   # делений в секунде у времени кадров

var frames := 0
var samples := 0
var _f: FileAccess
var _size := Vector2i.ZERO
var _rate := 44100
var _v_at := PackedInt64Array()
var _v_len := PackedInt32Array()
var _v_t := PackedInt64Array()
var _a_at := PackedInt64Array()
var _a_n := PackedInt32Array()

func open(path: String, size: Vector2i, rate: int) -> bool:
	_f = FileAccess.open(path, FileAccess.WRITE)
	if _f == null:
		return false
	_f.big_endian = true
	_size = size
	_rate = rate
	_f.store_buffer(_atom("ftyp", "qt  ".to_ascii_buffer() + _u32([0x200]) + "qt  ".to_ascii_buffer()))
	_f.store_32(1)   # настоящая длина — следом, 64 бита: файл может перерасти 4 ГБ
	_f.store_buffer("mdat".to_ascii_buffer())
	_f.store_64(0)
	return true

## t — время кадра от начала записи, секунды
func add_frame(jpg: PackedByteArray, t: float) -> void:
	_v_at.append(_f.get_position())
	_v_len.append(jpg.size())
	_v_t.append(maxi(roundi(t * SCALE), _v_t[-1] + 1) if frames > 0 else 0)   # первый — с нуля, как и звук
	_f.store_buffer(jpg)
	frames += 1

func add_sound(pcm: PackedByteArray) -> void:
	if pcm.is_empty():
		return
	_a_at.append(_f.get_position())
	_a_n.append(pcm.size() / 4)
	_f.store_buffer(pcm)
	samples += pcm.size() / 4

func bytes() -> int:
	return _f.get_position() if _f != null else 0

## Дописать оглавление. t_end — когда запись остановили: до этого момента держится последний кадр
func close(t_end: float) -> bool:
	if _f == null:
		return false
	var data_end := _f.get_position()
	if frames > 0:
		_f.store_buffer(_moov(maxi(roundi(t_end * SCALE), _v_t[-1] + 1)))
	_f.seek(20 + 8)
	_f.store_64(data_end - 20)
	var ok := _f.get_error() == OK and frames > 0
	_f.close()
	_f = null
	return ok

func _moov(end: int) -> PackedByteArray:
	var a_len := int(samples * float(SCALE) / _rate)
	var body := _atom("mvhd", _u32([0, 0, 0, SCALE, maxi(end, a_len), 0x10000]) + _u16([0x100, 0, 0, 0, 0, 0]) + _matrix() + _u32([0, 0, 0, 0, 0, 0, 3]))
	# время кадров: подряд идущие одинаковые промежутки — одной записью
	var tt := PackedInt32Array()
	for i in frames:
		var d := int((_v_t[i + 1] if i + 1 < frames else end) - _v_t[i])
		if tt.size() > 0 and tt[-1] == d:
			tt[-2] += 1
		else:
			tt.append_array([1, d])
	var entry := _u32([0]) + _u16([0, 1]) + _u32([0, 0, 0, 0x300]) + _u16([_size.x, _size.y]) + _u32([0x480000, 0x480000, 0]) + _u16([1])
	var nm := PackedByteArray()
	nm.resize(32)
	entry += nm + _u16([24, 0xFFFF]) + _atom("colr", "nclc".to_ascii_buffer() + _u16([1, 1, 6]))
	var stbl := _atom("stsd", _u32([0, 1]) + _atom("jpeg", entry))
	stbl += _atom("stts", _u32([0, tt.size() / 2]) + _u32(tt))
	stbl += _atom("stsc", _u32([0, 1, 1, 1, 1]))
	stbl += _atom("stsz", _u32([0, 0, frames]) + _u32(_v_len))
	stbl += _atom("co64", _u32([0, frames]) + _u64(_v_at))
	body += _trak(1, end, SCALE, end, "vide", _atom("vmhd", _u32([1]) + _u16([0x40, 0x8000, 0x8000, 0x8000])), stbl, _size)
	if samples > 0:
		var snd := _u32([0]) + _u16([0, 1]) + _u16([0, 0]) + _u32([0]) + _u16([2, 16, 0, 0]) + _u32([_rate << 16])
		var sc := PackedInt32Array()
		for i in _a_n.size():
			if sc.is_empty() or sc[-2] != _a_n[i]:
				sc.append_array([i + 1, _a_n[i], 1])
		var st := _atom("stsd", _u32([0, 1]) + _atom("sowt", snd))
		st += _atom("stts", _u32([0, 1, samples, 1]))
		st += _atom("stsc", _u32([0, sc.size() / 3]) + _u32(sc))
		st += _atom("stsz", _u32([0, 4, samples]))
		st += _atom("co64", _u32([0, _a_at.size()]) + _u64(_a_at))
		body += _trak(2, a_len, _rate, samples, "soun", _atom("smhd", _u32([0, 0])), st, Vector2i.ZERO)
	return _atom("moov", body)

func _trak(id: int, dur: int, scale: int, len_: int, kind: String, head: PackedByteArray, stbl: PackedByteArray, size: Vector2i) -> PackedByteArray:
	var vol := 0 if kind == "vide" else 0x100
	var t := _atom("tkhd", _u32([3, 0, 0, id, 0, dur, 0, 0]) + _u16([0, 0, vol, 0]) + _matrix() + _u32([size.x << 16, size.y << 16]))
	var dinf := _atom("dinf", _atom("dref", _u32([0, 1]) + _atom("url ", _u32([1]))))
	var md := _atom("mdhd", _u32([0, 0, 0, scale, len_]) + _u16([0x7FFF, 0]))
	md += _atom("hdlr", _u32([0]) + "mhlr".to_ascii_buffer() + kind.to_ascii_buffer() + _u32([0, 0, 0]) + PackedByteArray([0]))
	md += _atom("minf", head + dinf + _atom("stbl", stbl))
	return _atom("trak", t + _atom("mdia", md))

func _matrix() -> PackedByteArray:
	return _u32([0x10000, 0, 0, 0, 0x10000, 0, 0, 0, 0x40000000])

func _atom(kind: String, body: PackedByteArray) -> PackedByteArray:
	return _u32([body.size() + 8]) + kind.to_ascii_buffer() + body

func _u16(v: Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	for x: int in v:
		b.put_u16(x)
	return b.data_array

func _u32(v: Variant) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	for x: int in v:
		b.put_u32(x & 0xFFFFFFFF)
	return b.data_array

func _u64(v: PackedInt64Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	for x in v:
		b.put_u64(x)
	return b.data_array
