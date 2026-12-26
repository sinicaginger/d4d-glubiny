extends "res://scripts/dungeon/12n_riddles.gd"
# ДОРОГА С ПЕРЕДЫШКАМИ: на пути с посылкой тихие куски чередуются с опасными, у приютов стаи не выходят, событие с колёс видно раньше.
# Все числа и галочка — config/rhythm.tres (RhythmDef). Галочка снята — ни одна функция здесь ничего не меняет.

const RHY_FILE := "res://config/rhythm.tres"

var _rhy_d: RhythmDef
var _rhy_md := ""
var _rhy_t := 0.0
var _rhy_doors: Array = []       # стаи, которым выпало стоять у приютов: не появляются

func _rhythm() -> RhythmDef:
	if _rhy_d == null:
		_rhy_d = load(RHY_FILE) as RhythmDef if ResourceLoader.exists(RHY_FILE) else RhythmDef.new()
	return _rhy_d

func _surf_car_spawn() -> void:
	super()
	_riddle_hush()   # приюты уже стоят, а загадок в мире может и не быть

# r = 0 — первые тихие доставки кончились: тишина остаётся кусками
func _dry_hush(way: Array[Vector2i], r: float) -> void:
	var d := _rhythm()
	if r <= 0.0 and d.enabled and not way.is_empty():
		super(_rhy_quiet(way), d.quiet_r)
	else:
		super(way, r)

# тихие куски пути. Счёт — от конца: свернул с дороги, путь посчитан заново, а куски остались там же
func _rhy_quiet(way: Array[Vector2i]) -> Array[Vector2i]:
	var d := _rhythm()
	var out: Array[Vector2i] = []
	if d.quiet_len <= 0.0:
		return out
	var far := 0.0
	for i in range(way.size() - 1, -1, -1):
		if i < way.size() - 1:
			far += Vector2(way[i] - way[i + 1]).length() * CELL
		if fmod(far, d.quiet_len + d.live_len) < d.quiet_len:
			out.append(way[i])
	return out

func _riddle_hush() -> void:
	for rec: Dictionary in _rhy_doors:
		if not _dry_quiet.any(func(o: Dictionary) -> bool: return is_same(o, rec)):
			rec.erase("quiet")
			for e: Dictionary in rec["live"]:
				e.erase("calm")
	_rhy_doors.clear()
	super()
	var d := _rhythm()
	if not d.enabled or d.shelter_r <= 0.0:
		return
	var n := int(ceil(d.shelter_r / PACK_CELL))
	for s: Dictionary in shelters:
		var at := _cc(s["cell"])
		var o := _pack_key(at)
		for y in range(o.y - n, o.y + n + 1):
			for x in range(o.x - n, o.x + n + 1):
				for rec: Dictionary in _packs.get(Vector2i(x, y), []):
					if rec.has("guard") or rec.has("glade") or Vector2((rec["at"] as Vector3).x - at.x, (rec["at"] as Vector3).z - at.z).length() >= d.shelter_r:
						continue
					rec["quiet"] = true
					for e: Dictionary in rec["live"]:
						e["calm"] = true
					_rhy_doors.append(rec)

# во сколько раз дальше появляется событие (12o_way_events.gd)
func _rhy_early() -> float:
	return _rhythm().wheels_early if _rhythm().enabled and (driving or riding) else 1.0

func _car_frame(delta: float) -> void:
	super(delta)
	_rhy_t += delta
	if _rhy_t > 1.0:
		_rhy_t = 0.0
		_rhy_hot()

func _rhy_hot() -> void:
	if not surface or not OS.has_feature("editor") or not FileAccess.file_exists(RHY_FILE):
		return
	var md := FileAccess.get_md5(RHY_FILE)
	if _rhy_md != "" and md != _rhy_md:
		Game.reread(RHY_FILE)
		_rhy_d = null
		if _way_now.is_empty():
			_riddle_hush()   # тропа к первой посылке остаётся тихой
		else:
			_dry_hush(_way_now, _dlv().quiet_m if _dlv_quiet() else 0.0)
	_rhy_md = md
