extends "res://scripts/dungeon/12n2d_friends_alive.gd"
# HP ДРУЗЕЙ: кого друг ударил, тот может развернуться к нему и бить в ответ; размашистый удар и выстрел мимо героя тоже достают друзей.
# HP кончилось — друг не гибнет, а устаёт: идёт рядом понурый, не дерётся и не помогает. Привал, палатка, дом и сон возвращают силы.
# Полоски под полосками героя рисует hud.gd (set_friends). Настройки — config/creatures.tres → «HP друзей», запас вида — CreatureDef.hp.
# Хранится в герое вместе с дружбой: "friends": {hp}.

const FH_SAFE := 5.0         # столько секунд после удара силы не возвращаются
const FH_FAR := 7.0          # дальше этого враг за другом не гонится, м

var cr_hp := {}              # id → {k: 0…1, out: устал}. Нет записи — цел
var _fh_t := 0.0
var _fh_rest := false        # отдыхаем: привал, палатка, дом

func _fh_on() -> bool:
	return _crd().enabled and _crd().hp_on

func _fh_rec(id: String) -> Dictionary:
	if not cr_hp.has(id):
		cr_hp[id] = {"k": 1.0, "out": false}
	return cr_hp[id]

func _fh_max(f: Dictionary) -> float:
	return maxf(1.0, max_hp * _crd().hp_share * (f["def"] as CreatureDef).hp * (1.0 + _crd().hp_bond * float(_cr_step(f["id"]))))

func _fr_out(f: Dictionary) -> bool:
	return _fh_on() and cr_hp.has(f["id"]) and bool(cr_hp[f["id"]]["out"])

# ───── УДАР ПО ДРУГУ ─────

func _fr_hurt(f: Dictionary, amount: float, from: Vector3, lvl: int) -> void:
	if not _fh_on() or not _live() or _fr_out(f) or f.has("sit") or not is_instance_valid(f["node"]) or _t < float(f.get("safe_t", 0.0)):
		return
	f["safe_t"] = _t + 0.5
	f["hurt_t"] = _t
	var lk: CreatureLook = f["node"]
	var r := _fh_rec(f["id"])
	var dmg := amount * _crd().hp_hurt * _gap_k(lvl, CFG.level_gap_hurt, false)
	if not (CFG.test_on and CFG.god_immortal):
		r["k"] = maxf(0.0, float(r["k"]) - dmg / _fh_max(f))
	var at := lk.global_position + Vector3(0, lk.top, 0)
	_dmg_friend(at, dmg)
	_burst(at - Vector3(0, lk.top * 0.5, 0), (f["def"] as CreatureDef).coat, 5, 2.5)
	_cr_cry(f["def"], lk.global_position, -6.0, 0.8)
	var kb := lk.global_position - from
	kb.y = 0.0
	f["vel"] = (f.get("vel", Vector3.ZERO) as Vector3) + kb.normalized() * 4.0
	if float(r["k"]) <= 0.0:
		r["out"] = true
		f["find"] = {}
		_burst(at, Color(0.8, 0.85, 1.0), 14, 2.5)
		_log(_fh_tired_text() % _cr_name(f["id"]), Color(1.0, 0.7, 0.55))

func _fh_tired_text() -> String:   # где отдыхать → 12z9i2_home_worth.gd
	return _crd().tired_text

func _fh_rest_word() -> String:   # то же коротко, на полоске уставшего друга
	return _crd().resting_word if _fh_rest else _crd().rest_word

# друзья, до которых достаёт удар из точки p в сторону dir
func _fh_sweep(p: Vector3, dir: Vector3, reach: float, dmg: float, lvl: int) -> void:
	for f: Dictionary in _fr:
		if not is_instance_valid(f["node"]):
			continue
		var v := (f["node"] as Node3D).global_position - p
		if absf(v.y) > 1.8:
			continue
		v.y = 0.0
		if v.length() < reach + _fr_wide(f) and (v.length() < 0.3 or v.normalized().dot(dir) > 0.4):
			_fr_hurt(f, dmg, p, lvl)

func _enemy_strike(e: Dictionary, en: Node3D, pos: Vector3, dir: Vector3, dist: float) -> void:
	var melee := not bool(e.get("pending_charge", false)) and not bool(e.get("pending_leap", false)) and not String(e["ai"]) in ["ranged", "caster", "exploder"]
	var k := CFG.heavy_damage if bool(e.get("heavy", false)) else 1.0
	super(e, en, pos, dir, dist)
	if melee and _fh_on():
		_fh_sweep(pos, dir, float(e["reach"]) + float(e["hit_extra"]), float(e["dmg"]) * k, int(e.get("lvl", floor_level)))

# вражеский снаряд долетел до друга (11_combat.gd). true — попал
func _fr_shot(p: Dictionary, pos: Vector3) -> bool:
	if not _fh_on():
		return false
	for f: Dictionary in _fr:
		if f.has("sit") or _fr_out(f) or not is_instance_valid(f["node"]):
			continue
		var lk: CreatureLook = f["node"]
		var v := pos - lk.global_position
		if Vector2(v.x, v.z).length() < _fr_wide(f) + 0.15 and v.y > -0.3 and v.y < lk.top + 0.3:
			_fr_hurt(f, float(p["dmg"]), pos - (p["vel"] as Vector3 if p.get("vel") is Vector3 else Vector3.ZERO), floor_level)
			return true
	return false

# ───── ВРАГ РАЗВОРАЧИВАЕТСЯ К ДРУГУ ─────

func _fh_draw(f: Dictionary, e: Dictionary) -> void:
	if _fh_on() and not String(e["ai"]) in ["ranged", "caster", "exploder"] and not e.has("brain") and randf() < _crd().hp_draw:
		e["fr_by"] = f["id"]
		e["fr_t"] = _t + _crd().hp_draw_time

func _enemy_ai(e: Dictionary, en: Node3D, pos: Vector3, dir: Vector3, dist: float, delta: float) -> void:
	if e.has("fr_by") and _fh_turn(e, en, pos, delta):
		return
	super(e, en, pos, dir, dist, delta)

func _fh_calm(e: Dictionary) -> void:
	if e.has("fr_w"):
		var spr: Sprite3D = e["spr"]
		spr.modulate = e["base_mod"]
		spr.scale = Vector3.ONE
		e.erase("fr_w")

func _fh_forget(e: Dictionary) -> bool:
	_fh_calm(e)
	e.erase("fr_by")
	return false

# ход врага против друга, пока он на него зол. false — враг снова занят героем
func _fh_turn(e: Dictionary, en: Node3D, pos: Vector3, delta: float) -> bool:
	if String(e["state"]) != "chase":
		return false                                      # начатый по герою удар доводит до конца
	if e.has("fr_w") and _t - float(e["fr_seen"]) > 0.15:
		_fh_calm(e)                                       # оглушили посреди замаха
	e["fr_seen"] = _t
	if not _fh_on() or not e.has("fr_w") and _t > float(e["fr_t"]):
		return _fh_forget(e)
	var f := {}
	for o: Dictionary in _fr:
		if o["id"] == e["fr_by"]:
			f = o
	if f.is_empty() or not is_instance_valid(f["node"]) or f.has("sit") or _fr_out(f):
		return _fh_forget(e)
	var fp := (f["node"] as Node3D).global_position
	var v := Vector3(fp.x - pos.x, 0, fp.z - pos.z)
	var far := v.length()
	if far > FH_FAR or absf(fp.y - float(e["gy"])) > 2.0 and not bool(e["flying"]):
		return _fh_forget(e)
	var dir := v / far if far > 0.05 else Vector3.FORWARD
	var reach := float(e["reach"]) + _fr_wide(f)
	e["face"] = dir
	e["token"] = false                                    # место в очереди к герою свободно
	if e.has("fr_w"):
		e["fr_w"] = float(e["fr_w"]) - delta
		var all := maxf(0.01, float(e["windup"]) * CFG.enemy_windup_mult)
		var spr: Sprite3D = e["spr"]
		var bm: Color = e["base_mod"]
		spr.modulate = Color(1.0, 0.95, 0.5, bm.a) if int(_t * 14.0) % 2 == 0 else bm
		spr.scale = Vector3.ONE * (1.0 + 0.08 * (1.0 - float(e["fr_w"]) / all))
		if float(e["fr_w"]) <= 0.0:
			_fh_calm(e)
			var lunge := 0.0 if bool(e["flying"]) else clampf(far - reach * 0.6, 0.0, _lunge_of(e))
			if lunge > 0.15:
				e["vel"] = dir * sqrt(2.0 * 18.0 * lunge)
			if far - lunge < reach + float(e["hit_extra"]):
				_fr_hurt(f, float(e["dmg"]), pos, int(e.get("lvl", floor_level)))
			e["cd"] = randf_range(0.8, 1.5) / float(e["aggr"])
		return true
	if far > reach * 0.8:
		var np := _emove(e, pos, dir * float(e["speed"]) * delta)
		en.global_position = Vector3(np.x, en.global_position.y, np.z)
	if far < reach + _lunge_of(e) * 0.5 and float(e["cd"]) <= 0.0:
		e["fr_w"] = float(e["windup"]) * CFG.enemy_windup_mult
	return true

# ───── СИЛЫ ВОЗВРАЩАЮТСЯ ─────

func _fr_tick(delta: float) -> void:
	super(delta)
	if _live() and _fh_on():
		_fh_t += delta
		if _fh_t >= 0.25:
			_fh_heal(_fh_t)
			_fh_t = 0.0

func _fh_heal(dt: float) -> void:
	_fh_rest = _fc_on() or sitting or _indoors(player.global_position)
	var add := _crd().hp_rest if _fh_rest else _crd().hp_walk
	add += _fr_help(9)                                    # кто лечит героя, лечит и друзей
	var near := {}
	for f: Dictionary in _fr:
		near[f["id"]] = f
	for id: String in cr_hp.keys():
		var r: Dictionary = cr_hp[id]
		if float(r["k"]) >= 1.0 and not bool(r["out"]):
			continue
		var f: Dictionary = near.get(id, {})
		if not f.is_empty() and _t - float(f.get("hurt_t", -99.0)) < FH_SAFE:
			continue
		r["k"] = minf(1.0, float(r["k"]) + (_crd().hp_rest if f.is_empty() else add) * 0.01 * dt)     # кого с собой нет — отдыхает
		if bool(r["out"]) and float(r["k"]) >= _crd().hp_back:
			r["out"] = false
			if not f.is_empty():
				(f["node"] as CreatureLook).cheer = 1.4
				_cr_cry(f["def"], (f["node"] as Node3D).global_position, -4.0, 1.2)
				_log(_crd().rested_text % _cr_name(id), Color(0.75, 1.0, 0.75))

func _sleep_pass() -> void:
	super()
	for r: Dictionary in cr_hp.values():
		r["k"] = 1.0
		r["out"] = false

# усталый идёт с опущенной головой и прикрытыми глазами
func _fa_mood(f: Dictionary, delta: float) -> void:
	var was: float = (f["node"] as CreatureLook).doze
	super(f, delta)
	if _live() and _fr_out(f) and not f.has("sit") and not f.has("fc"):
		(f["node"] as CreatureLook).doze = move_toward(was, 0.5, delta)

# ───── СОХРАНЕНИЕ И ПОЛОСКИ ─────

func _prog_save(h: Dictionary) -> void:
	super(h)
	(h["friends"] as Dictionary)["hp"] = cr_hp.duplicate(true)

func _prog_load(h: Dictionary) -> void:
	super(h)
	cr_hp = {}
	var s: Variant = (h["friends"] as Dictionary).get("hp") if h.get("friends") is Dictionary else null
	if s is Dictionary:
		for id: String in s:
			cr_hp[id] = {"k": clampf(float(s[id]["k"]), 0.0, 1.0), "out": bool(s[id]["out"])}

# строки для hud.gd: [{id, name, hp, max, face, out}] — в том порядке, в каком друзей брали с собой
func _fr_bars() -> Array:
	var out: Array = []
	if not _fh_on() or not _crd().hp_bars:
		return out
	for id: String in _fr_ids():
		for f: Dictionary in _fr:
			if f["id"] != id:
				continue
			var r: Dictionary = cr_hp.get(id, {"k": 1.0, "out": false})
			if _crd().hp_bars_hurt and float(r["k"]) >= 1.0:
				break
			var m := _fh_max(f)
			out.append({"id": id, "name": _cr_name(id), "hp": float(r["k"]) * m, "max": m, "face": _fh_face(f), "out": bool(r["out"]), "rest": _fh_rest_word() if bool(r["out"]) else ""})
			break
	return out

# ───── МОРДОЧКА И ИМЯ ─────

var _fh_faces := {}          # id и окрас → SubViewport со снимком
var _fh_name_ui: FriendName
var _fh_ask := ""            # кого назвать, как только станет спокойно
var _fh_ask_t := 0.0

func _fh_face(f: Dictionary) -> Texture2D:
	var d: CreatureDef = f["def"]
	var b: Dictionary = cr_book.get(f["id"], {})
	var rare := bool(b.get("rare", false)) and bool(b.get("shiny", false))
	var key := "%s|%s|%d" % [f["id"], rare, d.get_instance_id()]
	if not _fh_faces.has(key):
		var lk := CreatureLook.new()
		_cr_dress(lk, d)
		lk.build(d, rare)
		var v := FriendFace.shoot(lk, 96)
		hud_layer.add_child(v)
		_fh_faces[key] = v
	return (_fh_faces[key] as SubViewport).get_texture()

# правили существо в пульте — мордочки снимаются заново
func _cr_fresh() -> void:
	super()
	for v: SubViewport in _fh_faces.values():
		v.queue_free()
	_fh_faces = {}

func _cr_joined(id: String, at: Vector3, yaw: float) -> void:
	super(id, at, yaw)
	var b: Dictionary = cr_book.get(id, {})
	if _crd().name_ask and int(b.get("n", 0)) == 1 and String(b.get("name", "")) == "":
		_fh_ask = id
		_fh_ask_t = 1.6      # сначала порадоваться

func _car_frame(delta: float) -> void:
	super(delta)
	if _fh_ask == "" or scr != "play" or Game.menu_bg:
		return
	_fh_ask_t -= delta
	if _fh_ask_t > 0.0 or driving or riding or not cr_meet.is_empty() or not _fr_foe(player.global_position).is_empty():
		return
	var id := _fh_ask
	_fh_ask = ""
	var d := _cr_def(id)
	if d == null or not cr_book.has(id):
		return
	_fh_window()
	_fh_name_ui.set_meta("id", id)
	var f := {"id": id, "def": d}
	var pic := _fh_face(f)
	_set_scr("frname")
	_fh_name_ui.ask(d.title, pic, _fh_notes(id))

func _fh_window() -> void:
	if _fh_name_ui == null:
		_fh_name_ui = FriendName.new()
		hud_layer.add_child(_fh_name_ui)
		_fh_name_ui.done.connect(_fh_named)

# что ещё рассказать о новом друге: [[слово, пояснение]] → 13i_traits.gd
func _fh_notes(_id: String) -> Array:
	return []

func _fh_named(t: String) -> void:
	if scr != "frname":
		return
	var id := String(_fh_name_ui.get_meta("id"))
	var d := _cr_def(id)
	if t != "" and d != null and t != d.title and cr_book.has(id):
		cr_book[id]["name"] = t
		_log("%s теперь зовут %s" % [d.title, t], Color(1.0, 0.9, 0.7))
	_fh_name_ui.hide()
	_set_scr("play")
	_hero_save()
