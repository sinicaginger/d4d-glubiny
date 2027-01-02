extends "res://scripts/dungeon/13h_tracks.gd"
# ГЛУБИНЫ · подземелье · ХАРАКТЕР ДРУЗЕЙ: у каждого пойманного одна-две случайные черты (config/friend_traits, FriendTraitDef).
# Настройки — config/creatures.tres → «Характер друга». Цепочка файлов: … → 13h_tracks → 13i_traits → dungeon.gd.
#
# Друзья хранятся по виду (cr_book[id]), и уровень, сердечки, HP, умения у вида общие. Пойманные этого вида — список в той же записи:
# mates: [{tr: [id черт], name, shiny}], mate — кто из них идёт рядом. Имя и окрас того, кто идёт, лежат, как всегда, в самой записи.
# Для других файлов: _trait_pow(id, TRAIT_CHOP) — сила черты у того, кто идёт (0 — нет), _trait_near(TRAIT_CHOP) — кто из друзей рядом с такой чертой.

enum {TRAIT_WARM, TRAIT_COOL, TRAIT_RUN, TRAIT_HEAL, TRAIT_GLOW, TRAIT_NOSE, TRAIT_CHOP, TRAIT_MINE, TRAIT_GUARD, TRAIT_TOUGH, TRAIT_CALM, TRAIT_HERBS}
const TRAIT_DIR := "res://config/friend_traits/"
const TRAIT_HELP := {1: TRAIT_RUN, 7: TRAIT_WARM, 8: TRAIT_COOL, 9: TRAIT_HEAL}   # помощь вида (CreatureDef.help) → черта, которая к ней прибавляет
const TRAIT_COL := Color(1.0, 0.9, 0.62)
const TRAIT_HAND := 3.5            # столько секунд после удара героя друг ещё рубит сам

var _trait_kinds: Array = []
var _trait_memo := {}              # id друга → черты того, кто идёт (FriendTraitDef)
var _trait_next: Array = []        # черты того, с кем знакомятся прямо сейчас
var _trait_busy := false           # бьёт друг, а не герой
var _trait_md := {}
var _trait_hot_t := 0.0
var _trait_ask := ""               # кого показать рядом с прежним, как только станет спокойно
var _trait_ask_t := 0.0
var _trait_asking := false
var _trait_left := 0.0             # сколько метров до следующего тайника
var _trait_last := Vector3.INF

func _trait_on() -> bool:
	return _crd().traits and _crd().enabled

func _trait_all() -> Array:
	if _trait_kinds.is_empty():
		_trait_kinds = _dir_res(TRAIT_DIR).filter(func(r: Resource) -> bool: return r is FriendTraitDef)
	return _trait_kinds

func _trait_def(t: String) -> FriendTraitDef:
	for d: FriendTraitDef in _trait_all():
		if d.id == t:
			return d
	return null

# ───── КОМУ ЧТО ДОСТАЛОСЬ ─────

func _trait_fits(d: FriendTraitDef, k: CreatureDef, has: Array) -> bool:
	return d.enabled and d.often > 0.0 and not has.has(d.id) and not d.not_help.has(k.help) and not (k.element > 0 and d.not_element.has(k.element)) \
		and not (d.fighters and k.fight <= 0.0) and not d.not_with.any(func(o: String) -> bool: return has.has(o))

# own — черты тех, кто у героя уже есть: первая по возможности новая
func _trait_roll(k: CreatureDef, rare: bool, own: Array = []) -> Array:
	var out := []
	for i in 2 if rare or randf() < _crd().traits_two else 1:
		var l := _trait_all().filter(func(d: FriendTraitDef) -> bool: return _trait_fits(d, k, out))
		var fresh := l.filter(func(d: FriendTraitDef) -> bool: return not own.has(d.id))
		if i == 0 and not fresh.is_empty():
			l = fresh
		var sum := 0.0
		for d: FriendTraitDef in l:
			sum += d.often
		var x := randf() * sum
		for d: FriendTraitDef in l:
			x -= d.often
			if x <= 0.0:
				out.append(d.id)
				break
	return out

func _trait_mates(id: String) -> Array:
	if not _trait_on() or not _cr_friend(id):
		return []
	var b: Dictionary = cr_book[id]
	if not b.has("mates"):      # первый такой друг, или он из старого сохранения
		var k := _cr_def(id)
		if k == null:
			return []
		b["mates"] = [{"tr": _trait_next if not _trait_next.is_empty() else _trait_roll(k, bool(b.get("shiny", false)))}]
		b["mate"] = 0
	return b["mates"]

func _trait_defs(ids: Array) -> Array:
	return ids.map(_trait_def).filter(func(d: FriendTraitDef) -> bool: return d != null and d.enabled)

func _trait_of(id: String) -> Array:
	if not _trait_on():
		return []
	if not _trait_memo.has(id):
		var l := _trait_mates(id)
		if l.is_empty():
			return []
		_trait_memo[id] = _trait_defs(l[clampi(int(cr_book[id].get("mate", 0)), 0, l.size() - 1)]["tr"])
	return _trait_memo[id]

func _trait_pow(id: String, does: int) -> float:
	var s := 0.0
	for d: FriendTraitDef in _trait_of(id):
		if d.does == does:
			s = maxf(s, d.power)
	return s

func _trait_near(does: int) -> Array:
	return _fr.filter(func(f: Dictionary) -> bool: return not _fr_out(f) and is_instance_valid(f["node"]) and _trait_pow(f["id"], does) > 0.0)

func _trait_words(l: Array) -> String:
	return ", ".join(l.map(func(d: FriendTraitDef) -> String: return tr(d.title)))

# черты дикого: решаются, когда до них впервые есть дело
func _trait_wild(c: Dictionary) -> Array:
	if not c.has("tr"):
		var k: CreatureDef = c["def"]
		var own := []
		if _crd().traits_new:
			for m: Dictionary in _trait_mates(k.id):
				own.append_array(m["tr"])
		c["tr"] = _trait_roll(k, c["rare"], own)
	return c["tr"]

# ───── ПОЙМАЛИ ─────

func _cr_befriend(c: Dictionary) -> void:
	if not _trait_on():
		super(c)
		return
	var id := (c["def"] as CreatureDef).id
	var was := _cr_friend(id)
	var mine := _trait_wild(c)
	var old: Array = _trait_mates(id)
	var coat: bool = was and bool(cr_book[id].get("shiny", false))
	_trait_next = mine
	super(c)
	_trait_next = []
	var b: Dictionary = cr_book[id]
	if not was:
		_trait_mates(id)
		_trait_memo.erase(id)
		_mx_tell("trait", player.global_position)
		_hero_save()
		return
	b["shiny"] = coat      # редкий — новый, а прежний остаётся какой был
	old.append({"tr": mine, "name": "", "shiny": bool(c["rare"])})
	_news_mark("album", id, int(id.begins_with("m:")))
	if _crd().traits_ask and _trait_can_go(id):
		_trait_ask = id
		_trait_ask_t = 1.4
	_hero_save()

func _cr_again_text(c: Dictionary) -> String:
	var w := _trait_words(_trait_defs(_trait_wild(c))) if _trait_on() else ""
	return tr(_crd().traits_again) % [tr((c["def"] as CreatureDef).title), w] if w != "" else super(c)

# есть ли ему место рядом: этот вид уже идёт или ещё не все места заняты
func _trait_can_go(id: String) -> bool:
	return cr_team.slice(0, _cr_slots()).has(id) or cr_team.size() < _cr_slots()

# пойдёт другой такой же
func _trait_pick(id: String, i: int) -> void:
	var l := _trait_mates(id)
	var b: Dictionary = cr_book[id]
	var was := int(b.get("mate", 0))
	if i == was or i < 0 or i >= l.size():
		return
	l[was]["name"] = String(b.get("name", ""))
	l[was]["shiny"] = bool(b.get("shiny", false))
	b["mate"] = i
	b["name"] = String(l[i].get("name", ""))
	b["shiny"] = bool(l[i].get("shiny", false))
	_trait_memo.erase(id)
	_fr_again(id)
	_hero_save()

func _trait_mate_name(id: String, i: int) -> String:
	if i == int(cr_book[id].get("mate", 0)):
		return _cr_name(id)
	var own := String(_trait_mates(id)[i].get("name", ""))
	return own if own != "" else _fr_form(id).title

func _trait_face(id: String, i: int) -> Texture2D:
	var b: Dictionary = cr_book[id]
	var was: bool = b.get("shiny", false)
	if i != int(b.get("mate", 0)):
		b["shiny"] = bool(_trait_mates(id)[i].get("shiny", false))
	var t := _fh_face({"id": id, "def": _fr_form(id)})
	b["shiny"] = was
	return t

# ───── КТО ПОЙДЁТ: новый и прежний рядом (окно — scripts/ui/friend_name.gd) ─────

func _car_frame(delta: float) -> void:
	super(delta)
	_trait_hot(delta)
	if _trait_ask == "" or scr != "play" or Game.menu_bg:
		return
	_trait_ask_t -= delta
	if _trait_ask_t > 0.0 or driving or riding or not cr_meet.is_empty() or not trk.is_empty() or not _fr_foe(player.global_position).is_empty():
		return
	var id := _trait_ask
	_trait_ask = ""
	var l := _trait_mates(id)
	if l.size() < 2 or _cr_def(id) == null:
		return
	_trait_asking = true
	_fh_window()
	_fh_name_ui.set_meta("id", id)
	_set_scr("frname")
	_fh_name_ui.meet([_trait_card(id, l.size() - 1), _trait_card(id, int(cr_book[id].get("mate", 0)))], _trait_answer)

func _trait_card(id: String, i: int) -> Dictionary:
	return {"name": _trait_mate_name(id, i), "face": _trait_face(id, i), "tr": _trait_notes(_trait_defs(_trait_mates(id)[i]["tr"]))}

func _trait_notes(l: Array) -> Array:
	return l.map(func(d: FriendTraitDef) -> Array: return [d.title, d.text])

func _trait_answer(fresh: bool) -> void:
	_trait_asking = false
	var id := String(_fh_name_ui.get_meta("id"))
	_fh_name_ui.hide()
	_set_scr("play")
	if not fresh or not cr_book.has(id):
		return
	_trait_pick(id, _trait_mates(id).size() - 1)
	if not cr_team.has(id) and cr_team.size() < _cr_slots():
		cr_team.append(id)
	_hero_save()

func _fh_named(t: String) -> void:
	if _trait_asking:      # Esc
		_trait_answer(false)
	else:
		super(t)

func _fh_notes(id: String) -> Array:
	return _trait_notes(_trait_of(id))

# ───── ДИКИЙ ИЗ ЗНАКОМОГО ВИДА: одна черта видна ─────

func _trait_seen(c: Dictionary) -> FriendTraitDef:
	var k: CreatureDef = c["def"]
	if not _trait_on() or not _crd().traits_hint or not _cr_friend(k.id) or c.has("foe") or c.has("tame"):
		return null
	var l := _trait_defs(_trait_wild(c))
	return l[0] if not l.is_empty() else null

func _cr_live(c: Dictionary, pp: Vector3, speed: float, delta: float) -> void:
	var was := float(c["alert"])
	super(c, pp, speed, delta)
	if not _trait_on() or not is_instance_valid(c["node"]):
		return
	if float(c["alert"]) > was:
		for f: Dictionary in _trait_near(TRAIT_CALM):
			c["alert"] = was + (float(c["alert"]) - was) * (1.0 - minf(0.95, _trait_pow(f["id"], TRAIT_CALM)))
			break
	if c.has("tr_told") or int(c["do"]) in [3, 7, 8]:
		return
	var lk: CreatureLook = c["node"]
	if lk.position.distance_to(pp) < 14.0 and cam.is_position_in_frustum(lk.position + Vector3(0, 0.5, 0)):
		c["tr_told"] = true
		var d := _trait_seen(c)
		if d != null:
			_popup(lk.position + Vector3(0, lk.top + 0.5, 0), d.title, TRAIT_COL)

func _interact_text(it: Dictionary) -> String:
	var t := super(it)
	if t == "" or String(it["kind"]) != "creature":
		return t
	var d := _trait_seen(it["c"])
	return t if d == null else tr(t) + "  ·  " + tr(d.title)

# ───── ПОМОЩЬ В ДОРОГЕ ─────

func _fr_help(kind: int) -> float:
	var s := super(kind)
	if TRAIT_HELP.has(kind) and _crd().help and _trait_on():
		for f: Dictionary in _trait_near(TRAIT_HELP[kind]):
			s += _trait_pow(f["id"], TRAIT_HELP[kind]) * _cr_k(f["id"])
	return s

func _fr_heat(f: Dictionary) -> float:
	var s := super(f) if (f["def"] as CreatureDef).help == 7 else 0.0
	return s + _trait_pow(f["id"], TRAIT_WARM) * _cr_k(f["id"])

func _fr_stove() -> Dictionary:
	var best := super()
	if _crd().help and _trait_on():
		for f: Dictionary in _trait_near(TRAIT_WARM):
			if best.is_empty() or _fr_heat(f) > _fr_heat(best):
				best = f
	return best

func _fr_add(id: String, at: Vector3, yaw := 0.0) -> void:
	var n := _fr.size()
	super(id, at, yaw)
	if _fr.size() == n or _fr[-1]["light"] != null or _trait_pow(id, TRAIT_GLOW) <= 0.0:
		return
	var lk: CreatureLook = _fr[-1]["node"]
	var d: CreatureDef = _fr[-1]["def"]
	var l := OmniLight3D.new()
	l.light_color = (d.glow if d.light > 0.0 or d.help == 6 else d.accent).lerp(Color(1.0, 0.93, 0.78), 0.65)
	l.light_energy = 0.0
	l.omni_range = 11.0
	lk.hold_light(l, lk.top)
	_fr[-1]["tr_light"] = l

func _fr_always(f: Dictionary, delta: float) -> void:
	super(f, delta)
	if f.has("tr_light"):
		var p := _trait_pow(f["id"], TRAIT_GLOW) if _crd().help and not _fr_out(f) else 0.0
		var l: OmniLight3D = f["tr_light"]
		l.light_energy = move_toward(l.light_energy, 3.2 * p * (1.0 if not surface or _is_night() else 0.0), delta * 2.0)
		l.visible = l.light_energy > 0.01

# ───── В БОЮ ─────

func _fh_draw(f: Dictionary, e: Dictionary) -> void:
	super(f, e)
	if _fh_on() and _trait_pow(f["id"], TRAIT_GUARD) > 0.0 and not String(e["ai"]) in ["ranged", "caster", "exploder"] and not e.has("brain"):
		e["fr_by"] = f["id"]
		e["fr_t"] = _t + _crd().hp_draw_time * 1.5

func _fr_hurt(f: Dictionary, amount: float, from: Vector3, lvl: int) -> void:
	super(f, amount / maxf(1.0, _trait_pow(f["id"], TRAIT_GUARD)), from, lvl)

func _trait_rise(delta: float) -> void:
	for f: Dictionary in _fr:
		if not _fr_out(f):
			f["tr_out"] = 0.0
			continue
		var p := _trait_pow(f["id"], TRAIT_TOUGH)
		if p <= 0.0 or not is_instance_valid(f["node"]):
			continue
		f["tr_out"] = float(f.get("tr_out", 0.0)) + delta
		if float(f["tr_out"]) < p or not _fr_foe(player.global_position).is_empty():
			continue
		var r := _fh_rec(f["id"])
		r["k"] = maxf(float(r["k"]), _crd().hp_back)
		r["out"] = false
		var lk: CreatureLook = f["node"]
		lk.cheer = 1.6
		_cr_cry(f["def"], lk.global_position, -4.0, 1.2)
		_log(_crd().rested_text % _cr_name(f["id"]), Color(0.75, 1.0, 0.75))

# ───── РАБОТА ВМЕСТЕ С ГЕРОЕМ ─────
# f["tr_job"]: hit — {at, r, fn, till, every, next, goal}: стоит у дерева или камня и бьёт, пока бьёт герой; dig — {at, t, till}: откапывает

func _axe_hit(c: Vector2i, power: float) -> void:
	super(c, power)
	if _trait_busy or not _axe_live.has(c):
		return
	var r: Array = tree_at[c]
	_trait_call(TRAIT_CHOP, (_axe_live[c]["node"] as Node3D).position, float(r[4]), func() -> bool:
		if not _axe_live.has(c) or _axe_power(_weapon()) <= 0.0:
			return false
		_axe_hit(c, 1.0)
		return true)

func _log_hit(l: Dictionary, at: Vector3, power: float) -> void:
	super(l, at, power)
	if not _trait_busy and float(l["left"]) > 0.01:
		_trait_call(TRAIT_CHOP, at, 0.6, func() -> bool:
			if float(l["left"]) <= 0.01 or not is_instance_valid(l["node"]) or _axe_power(_weapon()) <= 0.0:
				return false
			_log_hit(l, at, 1.0)
			return true)

func _mng_hit(t: Dictionary) -> void:
	var was := float(t["left"])
	super(t)
	if not _trait_busy and float(t["left"]) > 0.01 and float(t["left"]) < was:      # кирка берёт
		_trait_call(TRAIT_MINE, t["o"], float(t.get("r", 0.9)), func() -> bool:
			var need := int(t["need"]) if t.has("need") else (t["def"] as VeinDef).need
			if float(t["left"]) <= 0.01 or t.has("need") and t["plug"] == null or _mng_power(_weapon()) < need:
				return false
			_mng_hit(t)
			return true)

func _trait_call(does: int, at: Vector3, r: float, fn: Callable) -> void:
	if not _trait_on() or not _crd().help or driving or riding:
		return
	var n := 0
	for f: Dictionary in _trait_near(does):
		if f.has("sit") or (f["node"] as Node3D).position.distance_to(at) > 16.0:
			continue
		var j: Dictionary = f.get("tr_job", {})
		if String(j.get("k", "")) == "hit" and (j["at"] as Vector3).distance_to(at) < 0.5:
			j["till"] = _t + TRAIT_HAND
			continue
		f["tr_job"] = {"k": "hit", "at": at, "fn": fn, "till": _t + TRAIT_HAND, "every": 1.0 / maxf(0.1, _trait_pow(f["id"], does)), "next": 0.0, "goal": _trait_side(f, at, r, n)}
		n += 1

# место сбоку от героя, вплотную к тому, что бьют
func _trait_side(f: Dictionary, at: Vector3, r: float, n: int) -> Vector3:
	var v := player.global_position - at
	v.y = 0.0
	v = v.normalized() if v.length() > 0.1 else Vector3.BACK
	var p := (f["node"] as Node3D).position - at
	var s := signf(v.cross(p).y) * (1.0 if n % 2 == 0 else -1.0)
	for far: float in [0.3, 0.8, 1.4, 2.2]:
		for a: float in [1.2 * s, -1.2 * s, 0.8 * s, -0.8 * s, 1.9 * s, -1.9 * s]:
			var q := at + v.rotated(Vector3.UP, a) * (r + _fr_wide(f) + far)
			if _fr_can(q):
				return _fr_floor(q)
	return Vector3.INF

func _fr_job(f: Dictionary, delta: float) -> bool:
	var j: Dictionary = f.get("tr_job", {})
	if j.is_empty():
		return false
	if _t > float(j["till"]) or j.get("goal", Vector3.ZERO) == Vector3.INF or not (_trait_hitting(f, j, delta) if j["k"] == "hit" else _trait_digging(f, j, delta)):
		f.erase("tr_job")
		f["stuck"] = 0.0
		return false
	return true

func _trait_face_to(lk: CreatureLook, at: Vector3, delta: float) -> void:
	lk.rotation.y = lerp_angle(lk.rotation.y, atan2(-(at.x - lk.position.x), -(at.z - lk.position.z)), 1.0 - exp(-10.0 * delta))

func _trait_hitting(f: Dictionary, j: Dictionary, delta: float) -> bool:
	var lk: CreatureLook = f["node"]
	var goal: Vector3 = j["goal"]
	j["next"] = float(j["next"]) - delta
	if Vector2(goal.x - lk.position.x, goal.z - lk.position.z).length() > 0.5:
		_fr_go(f, goal, maxf(5.0, (f["def"] as CreatureDef).run), delta)
		return float(f["stuck"]) < 1.0
	_trait_face_to(lk, j["at"], delta)
	lk.step(delta, 0.0)
	if float(j["next"]) > 0.0:
		return true
	j["next"] = float(j["every"])
	lk.lunge = 1.0
	var st := stamina      # силы тратит он, а не герой
	_trait_busy = true
	var ok: bool = (j["fn"] as Callable).call()
	_trait_busy = false
	stamina = st
	if not ok:
		lk.cheer = 1.0
	return ok

# ───── ЧУЕТ ТАЙНИКИ ─────

func _fr_finds(f: Dictionary) -> Array:
	var l := super(f)
	return ["chest", "find", "cargo", "parcel"] if l.is_empty() and _trait_pow(f["id"], TRAIT_NOSE) > 0.0 else l

func _trait_every() -> float:
	return randf_range(_crd().nose_every.x, _crd().nose_every.y)

func _trait_walk() -> void:
	var p := player.global_position
	var m := Vector2(p.x - _trait_last.x, p.z - _trait_last.z).length() if _trait_last != Vector3.INF else 0.0
	_trait_last = p
	if m > 3.0 or driving or riding or swimming or not surface:
		return
	var l := _trait_near(TRAIT_NOSE)
	if l.is_empty():
		return
	if _trait_left <= 0.0:
		_trait_left = _trait_every() * 0.5      # первый — пораньше
	_trait_left -= m * _trait_pow(l[0]["id"], TRAIT_NOSE)
	if _trait_left <= 0.0:
		_trait_left = _trait_every() if _trait_dig_start(l[0]) else 25.0

func _trait_dig_start(f: Dictionary) -> bool:
	var pp := player.global_position
	if f.has("sit") or f.has("tr_job") or not trk.is_empty() or sneaking or _fc_on() or _cr_home_near(_cell_of(pp)) or not _wev_free(pp) or not _fr_foe(pp).is_empty():
		return false
	for i in 14:
		var q := pp + Vector3(0, 0, -1).rotated(Vector3.UP, _fr_yaw + randf_range(-0.9, 0.9)) * randf_range(8.0, 14.0)
		var c := _cell_of(q)
		if not _find_free(c) or not _fr_can(q) or _on_road(q, 1.0) or _edge_near(q, 1.5):
			continue
		f["tr_job"] = {"k": "dig", "at": _fr_floor(q), "t": 0.0, "till": _t + 40.0}
		_cr_cry(f["def"], (f["node"] as Node3D).position, -3.0, 1.25)
		return true
	return false

func _trait_digging(f: Dictionary, j: Dictionary, delta: float) -> bool:
	var lk: CreatureLook = f["node"]
	var d: CreatureDef = f["def"]
	var at: Vector3 = j["at"]
	if at.distance_to(player.global_position) > 30.0:      # ушли: догоняет
		return false
	if Vector2(at.x - lk.position.x, at.z - lk.position.z).length() > 1.1 + _fr_wide(f):
		_fr_go(f, at, maxf(6.0, d.run * 1.2), delta)
		return float(f["stuck"]) < 1.2
	_trait_face_to(lk, at, delta)
	if at.distance_to(player.global_position) > 11.0 and float(j["t"]) <= 0.0:
		if lk.cheer <= 0.0:      # нашёл и ждёт
			lk.cheer = 1.2
			_popup(lk.position + Vector3(0, lk.top + 0.2, 0), "сюда!", Color(0.8, 1.0, 0.7))
			_cr_cry(d, lk.position, -5.0, 1.2)
		lk.step(delta, 0.0)
		return true
	var was := float(j["t"])
	j["t"] = was + delta
	lk.eat = 1.0
	lk.look_yaw = 0.0
	lk.step(delta, 0.0)
	if float(j["t"]) < 1.7:
		if int(float(j["t"]) / 0.3) != int(was / 0.3):
			_burst(at + Vector3(0, 0.15, 0), Color(0.36, 0.27, 0.19), 7, 3.0)
			Audio.play("step", at, -4.0, randf_range(0.7, 0.9))
		return true
	lk.eat = 0.0
	lk.cheer = 1.5
	_burst(at + Vector3(0, 0.2, 0), Color(0.36, 0.27, 0.19), 14, 4.2)
	_cr_cry(d, lk.position, -2.0, 1.15)
	_log(_crd().nose_text % _cr_name(f["id"]), TRAIT_COL)
	_trait_pay(at)
	return false

func _trait_pay(at: Vector3) -> void:
	var n := pickups.size()
	if randf() >= _crd().nose_chest or not _lt_chest({"pos": at}, at, 0):
		var here := _materials().values().filter(func(m: MaterialDef) -> bool:
			return m.gather_count > 0 and (m.gather_biomes.is_empty() or m.gather_biomes.has(_surf_biome_at(_cell_of(at)))) and (not m.for_craft or _craft().craft_on))
		if not here.is_empty():
			_drop_item(at, _mat_item((here.pick_random() as MaterialDef).id, randi_range(1, 3)))
	if _crd().nose_gold > 0:
		_drop_gold(at, int(round(float(_crd().nose_gold) * (1.0 + 0.25 * float(_land_level(_cell_of(at)) - 1)))))
	_jc_pop(n, at + Vector3(0, 0.4, 0), player.global_position - at)

# ───── НАХОДИТ ТРАВЫ ─────

func _plant_take(it: Dictionary) -> void:
	super(it)
	if not bool(it.get("used", false)) or not _trait_on() or not _crd().help:
		return
	for f: Dictionary in _trait_near(TRAIT_HERBS):
		if randf() >= _trait_pow(f["id"], TRAIT_HERBS) or f.has("sit"):
			continue
		var lk: CreatureLook = f["node"]
		if lk.global_position.distance_to(player.global_position) > 12.0:
			continue
		var n := pickups.size()
		lk.cheer = 1.0
		_drop_item(lk.global_position, _mat_item(String(it["mat"])))
		_jc_pop(n, lk.global_position + Vector3(0, lk.top * 0.6, 0), player.global_position - lk.global_position)
		return

# ───── КАЖДЫЙ КАДР, ЗАГРУЗКА, ПРАВКА НА ХОДУ ─────

func _fr_tick(delta: float) -> void:
	super(delta)
	if _trait_on() and _live() and delta > 0.0:
		_trait_rise(delta)
		_trait_walk()

func _prog_load(h: Dictionary) -> void:
	super(h)
	_trait_memo = {}
	_trait_ask = ""
	_trait_asking = false
	_trait_last = Vector3.INF

func _cr_fresh() -> void:
	_trait_kinds = []
	_trait_memo = {}
	super()

func _trait_hot(delta: float) -> void:
	if not OS.has_feature("editor"):
		return
	_trait_hot_t -= delta
	if _trait_hot_t > 0.0:
		return
	_trait_hot_t = 0.9
	var md := {}
	for p: String in FileWatch.res(TRAIT_DIR.trim_suffix("/")):
		md[p] = FileWatch.md5(p)
	if not _trait_md.is_empty() and md != _trait_md:
		for p: String in md:
			if md[p] != _trait_md.get(p, ""):
				Game.reread(p)
		_cr_fresh()
	_trait_md = md
