extends "res://scripts/dungeon/12n4b_friend_ways.gd"
# ДРУГ РАСТЁТ С ТОБОЙ и СТИХИИ. Настройки — config/creatures.tres («Друг растёт с тобой», «Стихии»), каким станет — у вида («Когда вырастет»).
# Опыт хранится в книге героя: cr_book[id] → xp, grown (уже вырос), young (в бестиарии выбрали прежний облик).
# Сердечки (дружба) остались сами по себе: они за ласку и дорогу пешком, уровень — за любую дорогу и бои.
# Для других файлов: _fr_lvl(id) — уровень, _fr_big(id) — вырос ли, _el_k(стихия друга, враг) — множитель удара.

var cr_trial_grown := false      # проба из пульта: показать всех взрослыми
var _gr_forms := {}              # id → облик взрослого (CreatureDef)
var _gr_last := Vector3.INF
var _gr_m := 0.0                 # метры, ещё не записанные
var _el_told := 0.0
const EL := ["", "огонь", "лёд", "яд", "молния"]
const EL_OF := ["обычный", "огонь", "лёд", "вода", "растение", "камень", "железо"]     # как в EnemyDef.nature
const EL_KEY := ["", "fire", "ice", "poison", "bolt"]

# ───── УРОВЕНЬ ─────

func _gr_need(lv: int) -> float:
	return _crd().grow_first + _crd().grow_more * float(lv - 1)

# [уровень, сколько набрано до следующего, сколько нужно]
func _gr_at(id: String) -> Array:
	var x := float((cr_book.get(id, {}) as Dictionary).get("xp", 0.0))
	var lv := 1
	while lv < _crd().grow_max and x >= _gr_need(lv):
		x -= _gr_need(lv)
		lv += 1
	return [lv, x, _gr_need(lv)]

func _fr_lvl(id: String) -> int:
	return int(_gr_at(id)[0]) if _crd().grow else 1

func _fr_big(id: String) -> bool:
	if cr_trial != null and cr_trial_grown:
		return true
	var b: Dictionary = cr_book.get(id, {})
	return _crd().grow and _crd().grow_look and bool(b.get("grown", false))

func _cr_k(id: String) -> float:
	var k := super(id)
	if _crd().grow and not (cr_trial != null and not cr_book.has(id)):
		k *= 1.0 + _crd().grow_power * float(_fr_lvl(id) - 1)
	return k * (1.0 + (_crd().grown_power if _fr_big(id) else 0.0))

func _gr_add(id: String, x: float) -> void:
	if not _crd().grow or cr_trial != null or not cr_book.has(id) or x <= 0.0:
		return
	var b: Dictionary = cr_book[id]
	var was := _fr_lvl(id)
	b["xp"] = float(b.get("xp", 0.0)) + x
	var now := _fr_lvl(id)
	if now > was:
		_log(_crd().grow_text % [_cr_name(id), now], Color(0.8, 1.0, 0.75))
		_news_mark("album", id, int(id.begins_with("m:")))
		for f: Dictionary in _fr:
			if f["id"] == id and is_instance_valid(f["node"]):
				var lk: CreatureLook = f["node"]
				lk.cheer = maxf(lk.cheer, 1.0)
				if not f.has("sit"):
					_popup(lk.global_position + Vector3(0, lk.top + 0.3, 0), "уровень %d" % now, Color(0.8, 1.0, 0.7))

func _gr_all(x: float) -> void:
	for f: Dictionary in _fr:
		_gr_add(f["id"], x)

func _fr_struck(f: Dictionary) -> void:
	super(f)
	_gr_add(f["id"], _crd().grow_hit)

func _kill_enemy(i: int) -> void:
	var e: Dictionary = enemies[i]
	if bool(e["aggro"]) and not e.has("lab") and not bool(e.get("fell", false)):
		_gr_all(_crd().grow_win)
	super(i)

func _fr_tick(delta: float) -> void:
	super(delta)
	var p := player.global_position
	if _live() and _gr_last != Vector3.INF:
		var m := Vector2(p.x - _gr_last.x, p.z - _gr_last.z).length()
		if m < 3.0:      # больше за кадр не пройти: перенесло
			_gr_m += m * (_crd().grow_ride if driving or riding else 1.0)
	_gr_last = p
	if _gr_m >= 10.0:
		_gr_all(_gr_m)
		_gr_m = 0.0
	_gr_ripe()

# ───── ВЫРАСТАЕТ ─────

# пора: на своих ногах и не в драке, чтобы это было видно
func _gr_ripe() -> void:
	if not _crd().grow or not _crd().grow_look or cr_trial != null or not _live() or driving or riding or swimming:
		return
	for f: Dictionary in _fr:
		var id: String = f["id"]
		if f.has("sit") or f.has("roll") or bool((cr_book.get(id, {}) as Dictionary).get("grown", false)) or _fr_lvl(id) < _crd().grow_at:
			continue
		var lk: CreatureLook = f["node"]
		if lk.global_position.distance_to(player.global_position) > 14.0 or not _fr_foe(lk.global_position).is_empty():
			continue
		_gr_up(f)
		return

func _gr_up(f: Dictionary) -> void:
	var id: String = f["id"]
	var b: Dictionary = cr_book[id]
	var was := _cr_name(id)
	b["grown"] = true
	b.erase("young")
	var d := _fr_form(id)
	_fr_again(id)
	for q: Dictionary in _fr:
		if q["id"] != id:
			continue
		var lk: CreatureLook = q["node"]
		lk.cheer = 2.5
		var at := lk.global_position + Vector3(0, lk.top * 0.5, 0)
		_burst(at, d.glow if d.light > 0.0 or d.glow_power > 1.6 else d.accent, 40, 6.0)
		_burst(at, Color(1.0, 0.95, 0.7), 26, 4.0)
		lk.scale = Vector3.ONE * 0.45
		lk.create_tween().tween_property(lk, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Audio.play("cr_friend", player.global_position, -1.0)
	_title(_crd().grown_text % [was, d.title if d.grown_title != "" else "взрослый " + d.title], 3.5)
	_log(_crd().grown_text % [was, d.title if d.grown_title != "" else "взрослый " + d.title], Color(1.0, 0.9, 0.6))
	_news_mark("album", id, int(id.begins_with("m:")))
	_hero_save()

# тот же друг на том же месте, но в другом облике
func _fr_again(id: String) -> void:
	for i in range(_fr.size() - 1, -1, -1):
		if _fr[i]["id"] != id:
			continue
		var n: Node3D = _fr[i]["node"]
		var at := n.position
		var yaw := n.rotation.y
		var sat: bool = _fr[i].has("sit")
		n.queue_free()
		_fr.remove_at(i)
		if not sat:
			_fr_add(id, at, yaw)
			_fr.insert(i, _fr.pop_back())

func _fr_young(id: String, on: bool) -> void:
	(cr_book[id] as Dictionary)["young"] = on
	_fr_again(id)

func _fr_form(id: String) -> CreatureDef:
	var d := super(id)
	if d == null or not _fr_big(id) or cr_trial == null and bool((cr_book.get(id, {}) as Dictionary).get("young", false)):
		return d
	return _gr_form(d)

func _gr_form(d: CreatureDef) -> CreatureDef:
	if not _gr_forms.has(d.id):
		var g: CreatureDef = d.duplicate()
		g.size = d.size * d.grown_size
		if d.grown_form >= 0 and not d.id.begins_with("m:"):
			g.form = d.grown_form
			g.own_vox = ""
		if d.grown_title != "":
			g.title = d.grown_title
		if not d.id.begins_with("m:"):
			g.set_meta("grown", true)       # расписанной фигуре: брать взрослую
		_gr_forms[d.id] = g
	return _gr_forms[d.id]

func _cr_name(id: String) -> String:
	if String((cr_book.get(id, {}) as Dictionary).get("name", "")) == "" and _fr_big(id):
		var d := _cr_def(id)
		if d != null and d.grown_title != "" and _fr_form(id) != d:
			return d.grown_title
	return super(id)

func _cr_fresh() -> void:
	_gr_forms = {}
	super()

# строчки для бестиария
func _gr_text(id: String) -> String:
	if not _crd().grow:
		return ""
	var a := _gr_at(id)
	var t := "Уровень %d" % a[0]
	if int(a[0]) < _crd().grow_max:
		t += " · до следующего %d" % int(ceil(float(a[2]) - float(a[1])))
	if _crd().grow_look and not bool((cr_book.get(id, {}) as Dictionary).get("grown", false)):
		t += "\nВырастет на уровне %d" % _crd().grow_at
	return t

# ───── СТИХИИ ─────

func _el_nature(e: Dictionary) -> String:
	var d: EnemyDef = Game.enemy_defs.get(String(e["kind"]))
	return EL_OF[d.nature] if d != null else EL_OF[0]

func _el_wet(e: Dictionary) -> bool:
	var p := (e["node"] as Node3D).global_position
	var c := _cell_of(p)
	return surface and _inb(c.x, c.y) and pool_map.size() > 0 and pool_map[_idx(c.x, c.y)] == 1 and p.y < float(liquid_lvl.get(c, -99.0)) + 0.1

# во сколько раз удар стихии element (CreatureDef.element) сильнее или слабее по этому врагу
func _el_k(element: int, e: Dictionary) -> float:
	var d := _crd()
	if not d.elements or element <= 0:
		return 1.0
	var n := _el_nature(e)
	var k := 1.0
	if (d.get(EL_KEY[element] + "_strong") as Array).has(n):
		k = d.el_strong
	elif (d.get(EL_KEY[element] + "_weak") as Array).has(n):
		k = d.el_weak
	if element == 1 and _clim < -0.01 or element == 2 and _clim > 0.01 or element == 4 and _el_wet(e):
		k *= d.el_place
	return k

func _fr_el(f: Dictionary, e: Dictionary) -> float:
	var k := _el_k((f["def"] as CreatureDef).element, e)
	if absf(k - 1.0) > 0.05 and _t > _el_told:
		_el_told = _t + 1.2
		_popup((e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) + 0.6, 0), "сильно!" if k > 1.0 else "слабо", Color(1.0, 0.85, 0.35) if k > 1.0 else Color(0.7, 0.75, 0.85))
	return k

# «огонь: силён против льда…» — о друге
func _el_text(k: CreatureDef) -> String:
	if not _crd().elements or k.element <= 0:
		return ""
	var t := "Стихия: %s. Сильнее против: %s" % [EL[k.element], ", ".join(_crd().get(EL_KEY[k.element] + "_strong"))]
	return t + [""," и на морозе", " и в жару", "", " и по тем, кто в воде"][k.element]

# чего боится враг — для его страницы
func _el_foe_text(d: EnemyDef) -> String:
	if not _crd().elements or d.nature <= 0:
		return ""
	var bad: Array[String] = []
	for i in range(1, 5):
		if (_crd().get(EL_KEY[i] + "_strong") as Array).has(EL_OF[d.nature]):
			bad.append(EL[i])
	return "Стихия: %s%s" % [EL_OF[d.nature], ". Боится: " + ", ".join(bad) if not bad.is_empty() else ""]
