extends "res://scripts/dungeon/12z9l_chapel.gd"
# ДРУГ К МЕСТУ: у стены, у воды, у оврага, в толпе врагов игра сама подсказывает друга, чьё умение сюда подходит.
# Короткое C зовёт его, пока подсказка горит, а выбранный в колесе друг остаётся выбранным (12n4h_friend_ask.gd, ask_last).
# Выбранный сам подходит — подсказан будет он. Запретов нет: пройти можно и без подсказки.
# Кто к чему подходит — FW_ASKS: номера умений (AK_…) по порядку, первый лучше. Настройки — creatures.tres, «Попросить друга», ask_hint….

enum {FW_NO, FW_FOES, FW_WALL, FW_WATER, FW_GAP, FW_JUNK, FW_HILL, FW_ROAD}
const FW_ASKS := {
	FW_FOES: [AK_STORM, AK_COMET, AK_FLASH, AK_ICE, AK_CLOUD, AK_RAM, AK_BALL],
	FW_WALL: [AK_SPROUT, AK_UP, AK_CLOUD, AK_FLY],
	FW_WATER: [AK_WAVE, AK_ICE, AK_LEAP, AK_FLY],
	FW_GAP: [AK_LEAP, AK_FLY, AK_BLINK],
	FW_JUNK: [AK_RAM],
	FW_HILL: [AK_SLED, AK_BALL],
	FW_ROAD: [AK_BALL, AK_WAVE, AK_SLED],
}
const FW_LATE := 0.3         # столько место должно держаться, чтобы подсказка появилась, с
const FW_KEEP := 1.6         # и столько она горит, когда место уже прошло, с
const FW_ROAD_SHOW := 6.0
const FW_ROAD_REST := 100.0  # в дороге не чаще, с

var _fw := {}                # что подсказано: {k — место, id — друг, keep}
var _fw_t := 0.0
var _fw_k := FW_NO           # место, которое видно сейчас
var _fw_for := 0.0           # и сколько оно уже держится
var _fw_mute := FW_NO        # друга выбрали в колесе сами: в этом месте больше не подсказывает
var _fw_quiet := 0.0
var _fw_gave := ""           # кого позвали по подсказке: выбранный от этого не меняется
var _fw_run := 0.0           # сколько бежит без остановок и врагов
var _fw_road := 0.0
var _fw_hop := {}            # место → когда друг в последний раз подпрыгивал

func _fw_on() -> bool:
	return _crd().enabled and _crd().asks and _crd().ask_hint and _crd().ask_tap

# ───── ГДЕ ГЕРОЙ ─────

func _fw_foes() -> Array:
	return _ask_foes(player.global_position, 9.0).filter(func(e: Dictionary) -> bool: return bool(e["aggro"]))

# насколько поднимается скала перед героем; 0 — стены нет
func _fw_wall(p: Vector3, dir: Vector3) -> float:
	var hit := _lift_ray(p + Vector3(0, 0.5, 0), p + Vector3(0, 0.5, 0) + dir * 2.6)
	if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.6 or not (hit["collider"] as Object).has_meta("climb"):
		return 0.0
	var y := 1.6
	while y < 16.0:
		var up := _lift_ray(p + Vector3(0, y, 0), p + Vector3(0, y, 0) + dir * 4.0)
		if up.is_empty() or (up["normal"] as Vector3).y > 0.7:
			break
		y += 1.1
	return y + 0.9 if y > 1.6 else 0.0

func _fw_deep(q: Vector3) -> bool:
	return _car_water(q) - _surf_raw(q.x, q.z) > 0.8

# овраг: земля уходит вниз, а дальше снова поднимается
func _fw_gap(p: Vector3, dir: Vector3) -> bool:
	var low := false
	for d: float in [1.8, 3.0, 4.5, 6.5, 9.0, 12.0, 15.0, 18.0]:
		var q := p + dir * d
		var y := _surf_h(q) - (p.y - 0.9)
		if y < -3.5:
			low = true
		elif low and y > -2.0:
			return true
		elif not low and d > 4.0:
			return false
	return false

func _fw_hill(p: Vector3, dir: Vector3) -> bool:
	var was := p.y - 0.9
	for d: float in [5.0, 10.0, 15.0]:
		var q := p + dir * d
		var y := _surf_h(q)
		if was - y < 0.6 or was - y > 3.5 or _fw_deep(q):
			return false
		was = y
	return true

func _fw_junk(p: Vector3, dir: Vector3) -> bool:
	for nm: String in ["scraps", "logs"]:
		var list: Variant = get(nm)
		if list is Array:
			for s: Dictionary in list:
				if float(s.get("left", 0.0)) > 0.0 and is_instance_valid(s.get("node")):
					var v := (s["node"] as Node3D).global_position - p
					if absf(v.y) < 3.0 and Vector2(v.x, v.z).length() < 6.0 and Vector3(v.x, 0, v.z).normalized().dot(dir) > 0.75:
						return true
	return false

func _fw_look() -> int:
	var p := player.global_position
	var dir := _look_flat()
	var foes := _fw_foes()
	if foes.size() >= _crd().ask_hint_foes or foes.any(func(e: Dictionary) -> bool: return String(e["kind"]) == "boss"):
		return FW_FOES
	if not foes.is_empty():
		_fw_run = 0.0
		return FW_NO
	if surface and not climbing and not wall_on and not rope_on and player.is_on_floor():
		if _fw_wall(p, dir) > 0.0:
			return FW_WALL
		var go := Vector3(player.velocity.x, 0, player.velocity.z)
		if not swimming and not _ask_ice_on() and (go.length() > 1.5 and go.normalized().dot(dir) > 0.6 or _fw_k in [FW_WATER, FW_GAP]):
			if _fw_deep(p + dir * 3.0) and _fw_deep(p + dir * 6.0) or _fw_deep(p + dir * 1.5) and _fw_deep(p + dir * 4.0):
				return FW_WATER
			if _fw_gap(p, dir):
				return FW_GAP
		if _fw_junk(p, dir):
			return FW_JUNK
		if _crd().ask_hint_road and go.length() > 3.0:
			if _fw_run > 1.5 and _fw_hill(p, dir):
				return FW_HILL
			if _fw_run > 12.0 and (_fw_road <= 0.0 or _fw_k == FW_ROAD and _fw_for < FW_ROAD_SHOW):
				return FW_ROAD
	return FW_NO

# ───── КТО ПОДХОДИТ ─────

func _fw_who(k: int) -> String:
	var asks: Array = FW_ASKS[k]
	var wall := _fw_wall(player.global_position, _look_flat()) if k == FW_WALL else 0.0
	var foes := _fw_foes() if k == FW_FOES else []
	var dark := surface and _is_night()
	var best := ""
	var bs := -INF
	for f: Dictionary in _ask_list():
		var id: String = f["id"]
		var t := _ask_def(id)
		var n := asks.find(t.ask)
		if n < 0 or _ask_no(f) != "":
			continue
		if wall > 0.0 and t.ask in [AK_SPROUT, AK_UP] and _ask_far(f, "high") < wall - 0.5 or wall > 0.0 and t.ask == AK_CLOUD and t.far < wall - 0.5:
			continue      # не дотянется
		var s := -float(n) * 0.1
		if id == ask_last:
			s += 0.35 if k == FW_FOES else 10.0
		if not foes.is_empty():
			var el := (f["def"] as CreatureDef).element
			for e: Dictionary in foes:
				s += _el_k(el, e) / float(foes.size())
			if t.ask == AK_FLASH and dark:
				s += 0.6
		if s > bs:
			bs = s
			best = id
	return best

func _fw_tick(delta: float) -> void:
	_fw_quiet -= delta
	_fw_road -= delta
	var go := Vector2(player.velocity.x, player.velocity.z).length()
	_fw_run = _fw_run + delta if go > 3.0 else maxf(0.0, _fw_run - delta * 4.0)
	_fw_for += delta
	if not _fw.is_empty():
		_fw["keep"] = float(_fw["keep"]) - delta
	_fw_t -= delta
	if _fw_t > 0.0:
		return
	_fw_t = 0.2
	if not _fw_on() or driving or riding or sitting or player_hp <= 0.0 or not _ask_ride.is_empty() or _ask_list().is_empty():
		_fw = {}
		_fw_k = FW_NO
		return
	var k := _fw_look()
	if k != _fw_k:
		if _fw_k == FW_ROAD:
			_fw_road = FW_ROAD_REST
		_fw_k = k
		_fw_for = 0.0
	if k == FW_NO:
		if _fw_for > 3.0:
			_fw_mute = FW_NO
	elif k != _fw_mute and _fw_quiet <= 0.0 and _fw_for >= FW_LATE:
		var id := _fw_who(k)
		if id != "":
			if _fw.get("id", "") != id:
				_fw_hello(k, id)
			_fw = {"k": k, "id": id, "keep": FW_KEEP}
			return
		_fw = {}
	# место прошло или друг уже устал
	if not _fw.is_empty() and (float(_fw["keep"]) <= 0.0 or not _ask_list().any(func(f: Dictionary) -> bool: return f["id"] == _fw["id"] and _ask_no(f) == "")):
		_fw = {}

# друг сам показывает, что знает, как быть
func _fw_hello(k: int, id: String) -> void:
	if _t - float(_fw_hop.get(k, -99.0)) < 20.0:
		return
	_fw_hop[k] = _t
	for f: Dictionary in _ask_list():
		if f["id"] == id:
			(f["node"] as CreatureLook).cheer = maxf((f["node"] as CreatureLook).cheer, 0.9)
			_cr_cry(f["def"], (f["node"] as Node3D).global_position, -9.0, 1.15)

# кто подсказан сейчас, "" — никто
func _fw_id() -> String:
	return String(_fw.get("id", "")) if _fw_on() else ""

# строка на месте [E], когда там пусто (13_hud.gd)
func _fw_text() -> String:
	var id := _fw_id()
	if id == "" or _ask_def(id) == null or _dom_mode != "":
		return ""
	var t := tr(_ask_def(id).title)
	return "[%s] %s: %s" % [String(call("_wheel").key), tr(_cr_name(id)), t.left(1).to_lower() + t.substr(1)]

# ───── КОРОТКОЕ C ─────

func _ask_again() -> void:
	var id := _fw_id()
	_fw_gave = id if id != ask_last else ""
	if id == "":
		super()
	else:
		_ask_do(id)
		_fw = {}
		_fw_quiet = 4.0

func _ask_do(id: String) -> void:
	var was := ask_last
	super(id)
	if id == _fw_gave:
		ask_last = was

func _ask_pick(id: String) -> void:
	super(id)
	_fw_gave = ""
	_fw_mute = _fw_k
	_fw = {}

# подсказанный друг и в полосках слева стоит с рамкой и клавишей
func _fr_bars() -> Array:
	var out := super()
	var id := _fw_id()
	if id != "":
		for f: Dictionary in out:
			if f.has("tap"):
				f["tap"] = f["id"] == id
	return out

func _car_frame(delta: float) -> void:
	super(delta)
	if Game.menu_bg or player == null or not world_on or scr != "play" or not is_instance_valid(world_root):
		_fw = {}
		return
	_fw_tick(delta)
