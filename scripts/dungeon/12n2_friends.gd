extends "res://scripts/dungeon/12n_creatures.gd"
# ДРУЗЬЯ: приручённые существа, которые идут рядом (cr_team), их помощь в дороге и в бою, дружба и альбом.
# Дикие и знакомство — 12n_creatures.gd, окно альбома — scripts/ui/creature_album.gd.
# Хранится в самом герое (переходит с ним между мирами), "friends": {book, team}.

const FR_HELP := ["", "бежать легче", "плыть легче", "лезть легче", "несёт часть груза", "находит растения и тайники", "светит в темноте", "греет в мороз", "освежает в жару", "понемногу лечит"]
const SPARK := preload("res://scripts/creatures/spark_arc.gd")
const FR_FIND := ["plant", "chest", "find", "cargo", "parcel"]

var _fr: Array = []             # {id, def, node, rare, cd, foe, fight_t, walked, find_t, find, light, pet_t}
var _fr_root: Node3D
var _fr_yaw := 0.0             # куда идёт герой, плавно: по нему места рядом. Не взгляд: иначе от каждого движения мыши они бегали бы вокруг
var _fr_stam := -1.0
var _fr_dt := 0.0              # время кадра: машину рисуют плавно между тактами, и то, что внутри неё, шевелится по кадрам, а не по тактам
var _fr_last := Vector3.ZERO
var _fr_walk := 0.0
var _fr_save := 0.0
var album_ui: Control

# ───── ПРОБА ИЗ ПУЛЬТА (scripts/ui/lab_friends.gd) ─────
# Кто отмечен в пульте, идёт рядом вместо своих друзей. Не сохраняется и дружбы не меняет

const FR_TRIAL_MAX := 12
var cr_trial: Variant = null     # null — идут свои (cr_team), иначе список id

func _fr_ids() -> Array:
	return cr_trial if cr_trial != null else cr_team.slice(0, _cr_slots())

func _fr_trial(ids: Array) -> void:
	cr_trial = ids

func _fr_trial_end() -> void:
	cr_trial = null

# false — мест больше нет. Осталось ровно столько же своих, сколько и было, — проба закончилась
func _fr_trial_set(id: String, on: bool) -> bool:
	var ids := _fr_ids().duplicate()
	if on and not ids.has(id):
		if ids.size() >= FR_TRIAL_MAX:
			return false
		ids.append(id)
	elif not on:
		ids.erase(id)
	var own: Array = cr_team.slice(0, _cr_slots())
	cr_trial = null if ids.size() == own.size() and own.all(func(x: String) -> bool: return ids.has(x)) else ids
	return true

# ───── ДРУЖБА ─────

func _cr_step(id: String) -> int:
	var h := int((cr_book.get(id, {}) as Dictionary).get("hearts", 0))
	var n := 0
	for s: int in _crd().bond_steps:
		if h >= s:
			n += 1
	return n

func _cr_k(id: String) -> float:
	return 1.0 + _crd().bond_help * float(_cr_step(id))

func _cr_hearts(id: String, n: int) -> void:
	if not cr_book.has(id) or cr_trial != null and not _cr_making:
		return      # проба из пульта дружбы не прибавляет
	var b: Dictionary = cr_book[id]
	var was := _cr_step(id)
	b["hearts"] = int(b.get("hearts", 0)) + n
	if _cr_step(id) > was:
		var d := _cr_def(id)
		if not _news("creature_bond", "album", _cr_name(id), id, int(id.begins_with("m:"))):
			_say("%s: дружба крепче, ступень %d" % [_cr_name(id), _cr_step(id)], 2.5, Color(1.0, 0.8, 0.85))
		if d != null:
			_log("%s: %s" % [_cr_name(id), _cr_help_text(d, _cr_step(id))], Color(1.0, 0.85, 0.85))
		for f: Dictionary in _fr:
			if f["id"] == id and is_instance_valid(f["node"]):
				(f["node"] as CreatureLook).cheer = 1.5

# «перевозит», «поднимает»: другие слова о помощи (12n4d_friend_paths.gd)
func _fr_path_text(_k: CreatureDef) -> String:
	return ""

func _cr_help_text(k: CreatureDef, st: int) -> String:
	var out: Array[String] = []
	var q := 1.0 + _crd().bond_help * float(st)
	if k.help > 0:
		var t := _fr_path_text(k)
		if t == "":
			t = FR_HELP[k.help]
		if t == FR_HELP[k.help] and k.help in [1, 2, 3, 4]:
			t += " на %d%%" % int(round(100.0 * minf(0.9, k.help_power * q)))
		out.append(t)
	if k.fight > 0.0:
		var t := "в бою бьёт %sна %d%% твоего удара%s" % ["током издали " if k.zap > 0.0 else "",int(round(k.fight * q * 100.0)), ["", ", поджигает", ", морозит", ", травит", "" if k.zap > 0.0 else ", бьёт молнией"][k.element] + (" и оглушает" if k.stun > 0.0 else "")]
		out.append(t + (", ток перескакивает ещё на %d" % k.chain if k.zap > 0.0 and k.chain > 0 else ""))
	return "; ".join(out)

func _cr_purge() -> void:
	super()
	for i in range(_fr.size() - 1, -1, -1):
		if not _cr_alive(_fr[i]):
			_fr.remove_at(i)

# сумма помощи такого вида от тех, кто сейчас рядом
func _fr_help(kind: int) -> float:
	if not _crd().help or not _crd().enabled:
		return 0.0
	var s := 0.0
	for f: Dictionary in _fr:
		var d: CreatureDef = f["def"]
		if d.help == kind and not _fr_out(f):
			s += d.help_power * _cr_k(f["id"]) * _ftree_help(f["id"])
	return s

# умение на ветке усиливает помощь в дороге (12n4g_friend_tree.gd)
func _ftree_help(_id: String) -> float:
	return 1.0

# ───── ДРУГ, КОТОРЫЙ ГРЕЕТ ─────

# кто рядом греет лучше всех. Пусто — никто
func _fr_stove() -> Dictionary:
	var best := {}
	if _crd().help and _crd().enabled:
		for f: Dictionary in _fr:
			if (f["def"] as CreatureDef).help == 7 and not _fr_out(f) and (best.is_empty() or _fr_heat(f) > _fr_heat(best)):
				best = f
	return best

func _fr_heat(f: Dictionary) -> float:
	return (f["def"] as CreatureDef).help_power * _cr_k(f["id"]) * _ftree_help(f["id"])

# вошёл в мороз не один
func _climate_enter(b: SurfaceBiomeDef) -> String:
	var f := _fr_stove()
	if b.climate < 0.0 and not f.is_empty() and _fr_help(7) * 4.0 >= _wdef().frost_rate:
		return "Мороз, но с тобой %s. Рядом тепло." % _cr_name(f["id"])
	return super(b)

func _climate_items(items: Array) -> void:
	super(items)
	var f := _fr_stove()
	if _clim < -0.01 and need_warm < 97.0 and not f.is_empty():
		for i in range(items.size() - 1, -1, -1):
			if String(items[i]["text"]) in ["Холодно", "Прохладно", "Мороз", "Греешься"]:
				items.remove_at(i)
		items.append({"text": "%s греет" % _cr_name(f["id"]), "frac": need_warm / 100.0, "col": Color(1.0, 0.6, 0.35)})

# ───── СОХРАНЕНИЕ ─────

func _prog_save(h: Dictionary) -> void:
	super(h)
	h["friends"] = {"book": cr_book.duplicate(true), "team": cr_team.duplicate()}

func _prog_load(h: Dictionary) -> void:
	super(h)
	var s: Dictionary = h["friends"] if h.get("friends") is Dictionary else {}
	cr_book = (s.get("book", {}) as Dictionary).duplicate(true)
	cr_team = (s.get("team", []) as Array).duplicate()
	cr_trial = null
	_fr_clear()

# ───── РЯДОМ С ГЕРОЕМ ─────

func _fr_clear() -> void:
	for f: Dictionary in _fr:
		if is_instance_valid(f["node"]):
			(f["node"] as Node3D).queue_free()
	_fr = []

# каким он идёт рядом: подрос — другой облик (12n4c_friend_grow.gd)
func _fr_form(id: String) -> CreatureDef:
	return _cr_def(id)

# насколько его стихия подходит против этого врага (12n4c_friend_grow.gd)
func _fr_el(_f: Dictionary, _e: Dictionary) -> float:
	return 1.0

# удар молнией из точки from: деревянное может загореться (12n4e_friend_spark.gd)
func _fr_shock(_from: Vector3, _e: Dictionary) -> void:
	pass

# друг ударил
func _fr_struck(f: Dictionary) -> void:
	_cr_hearts(f["id"], 1 if randf() < 0.34 else 0)

func _fr_add(id: String, at: Vector3, yaw := 0.0) -> void:
	var d := _fr_form(id)
	if d == null:
		return
	var lk := CreatureLook.new()
	_fr_root.add_child(lk)
	_cr_dress(lk, d)
	var b: Dictionary = cr_book.get(id, {})
	lk.build(d, bool(b.get("rare", false)) and bool(b.get("shiny", false)), randf() * 9.0)
	lk.position = at
	lk.rotation.y = yaw
	var f := {"id": id, "def": d, "node": lk, "cd": 1.0, "foe": {}, "find_t": 3.0, "find": {}, "pet_t": 0.0, "light": null, "stuck": 0.0, "idle": 0.0, "cry": randf_range(10.0, 25.0)}
	if d.help == 6:
		if lk.lamp != null:      # второй лампы не надо: та, что ниже, сильнее
			lk.lamp.queue_free()
			lk.lamp = null
		var l := OmniLight3D.new()
		l.light_color = d.glow.lerp(Color.WHITE, 0.4)
		l.light_energy = 0.0
		lk.hold_light(l, lk.top)
		f["light"] = l
	_fr.append(f)

# только что подружились: побежит за тобой прямо с этого места
func _cr_joined(id: String, at: Vector3, yaw: float) -> void:
	_fr_root_make()
	for f: Dictionary in _fr:
		if f["id"] == id:
			(f["node"] as CreatureLook).cheer = 1.6
			return
	if cr_trial != null and cr_team.has(id) and cr_trial.size() < FR_TRIAL_MAX:
		cr_trial.append(id)     # новый настоящий друг идёт и во время пробы
	if _fr_ids().has(id):
		_fr_add(id, at, yaw)
		(_fr[-1]["node"] as CreatureLook).cheer = 2.0

func _fr_root_make() -> void:
	if is_instance_valid(_fr_root):
		return
	_fr_root = Node3D.new()
	_fr_root.name = "Friends"
	world_root.add_child(_fr_root)
	_fr = []

# ───── СТРОЙ: где кому идти ─────
# Два крыла за спиной героя, посередине свободно, чтобы его было видно. В каждом ряду крыла по walk_row друзей, места — по размеру каждого

var _fr_slots: Array = []     # [Vector2(вбок, назад)] по порядку _fr, в осях хода
var _fr_slot_key := 0
var _fr_swap_t := 0.0

# полуширина на земле, м
func _fr_wide(f: Dictionary) -> float:
	if not f.has("wide"):
		f["wide"] = (f["node"] as CreatureLook).ground_r()
	return f["wide"]

func _fr_lay() -> void:
	var d := _crd()
	var lane := 1.9 if driving else (1.1 if riding else 0.7)      # свободная середина, в одну сторону
	var ids: Array = [lane, d.walk_gap, d.walk_back, d.walk_side, d.walk_row]
	for f: Dictionary in _fr:
		ids.append(f["id"])
		ids.append(_fr_wide(f))
	var key := hash(ids)
	if key == _fr_slot_key and _fr_slots.size() == _fr.size():
		return
	_fr_slot_key = key
	_fr_slots = []
	var x := [lane + d.walk_side, lane + d.walk_side]     # до какого места крыло занято
	var y := [d.walk_back, d.walk_back]                    # где начинается ряд
	var deep := [0.0, 0.0]
	var n := [0, 0]
	var by := 0      # кто идёт сбоку (beside): по очереди справа и слева, в крыльях мест не занимает
	for i in _fr.size():
		if (_fr[i]["def"] as CreatureDef).beside:
			_fr_slots.append(Vector2((lane + 0.75 + _fr_wide(_fr[i])) * (1.0 if by % 2 == 0 else -1.0), -0.25 + 1.4 * float(by / 2)))
			by += 1
			continue
		var w := (i - by) % 2
		var r := _fr_wide(_fr[i])
		if int(n[w]) >= d.walk_row:      # следующий ряд
			n[w] = 0
			x[w] = lane + d.walk_side
			y[w] = float(y[w]) + float(deep[w]) + d.walk_gap
			deep[w] = 0.0
		# дальние от середины чуть отстают: клин, а не линейка
		_fr_slots.append(Vector2((float(x[w]) + r) * (1.0 if w == 0 else -1.0), float(y[w]) + r + 0.35 * float(n[w])))
		x[w] = float(x[w]) + r * 2.0 + d.walk_gap
		deep[w] = maxf(deep[w], r * 2.0 + 0.35 * float(n[w]))
		n[w] = int(n[w]) + 1

func _fr_at_slot(v: Vector2) -> Vector3:
	return player.global_position + Basis(Vector3.UP, _fr_yaw) * Vector3(v.x, 0, v.y)

func _fr_spot(i: int) -> Vector3:
	_fr_lay()
	var v: Vector2 = _fr_slots[i] if i < _fr_slots.size() else Vector2(1.5 if i % 2 == 0 else -1.5, 2.0 + 0.6 * float(i))
	# узко: крыло складывается, и друзья идут друг за другом
	for k: float in [1.0, 0.6, 0.25]:
		var p := _fr_at_slot(Vector2(v.x * k, v.y + absf(v.x) * (1.0 - k)))
		if _fr_can(p):
			return p
	return _fr_at_slot(Vector2(0, v.y + absf(v.x)))

# герой резко повернул: кому ближе чужое место, меняются, а не бегут сквозь друг друга
func _fr_swap(delta: float) -> void:
	_fr_swap_t -= delta
	if _fr_swap_t > 0.0 or _fr.size() < 2:
		return
	_fr_swap_t = 0.3
	_fr_lay()
	var at: Array = _fr_slots.map(_fr_at_slot)
	var best := 1.0
	var a := -1
	var b := -1
	for i in _fr.size():
		for j in range(i + 1, _fr.size()):
			if _fr[i].has("sit") or _fr[j].has("sit") or _fr[i].has("roll") or _fr[j].has("roll"):
				continue
			var p: Vector3 = (_fr[i]["node"] as Node3D).position
			var q: Vector3 = (_fr[j]["node"] as Node3D).position
			var win := p.distance_to(at[i]) + q.distance_to(at[j]) - p.distance_to(at[j]) - q.distance_to(at[i])
			if win > best:
				best = win
				a = i
				b = j
	if a >= 0:
		var f: Dictionary = _fr[a]
		_fr[a] = _fr[b]
		_fr[b] = f
		_fr_swap_t = 0.05

# расступиться: скорость прочь от тех, к кому подошёл вплотную
func _fr_apart(f: Dictionary) -> Vector3:
	var lk: CreatureLook = f["node"]
	var out := Vector3.ZERO
	for o: Dictionary in _fr:
		if is_same(o, f) or o.has("sit"):
			continue
		var v := lk.position - (o["node"] as Node3D).position
		var need := _fr_wide(f) + _fr_wide(o) + minf(_crd().walk_gap, 1.0) * 0.5
		v.y = 0.0
		var far := v.length()
		if far < need:
			out += (v / far if far > 0.01 else Vector3.RIGHT.rotated(Vector3.UP, float(hash(f["id"]) % 628) * 0.01)) * (need - far)
	return (out * 4.0).limit_length(5.0)

# скорость того, за кем бегут
func _fr_pace() -> Vector3:
	var v: Vector3 = car.linear_velocity if driving and is_instance_valid(car) else player.velocity
	return Vector3(v.x, 0, v.z)

func _fr_floor(p: Vector3) -> Vector3:
	return _bird_ground(p) if surface and not _sw_on(p) else _ground(p)

func _fr_can(p: Vector3) -> bool:
	var c := _cell_of(p)
	if not _inb(c.x, c.y) or not _walk(c):
		return false
	var g := _fr_floor(p)
	return absf(g.y - (player.global_position.y - 0.9)) < 6.0 and not _in_rock(g, 0.3)

func _car_frame(delta: float) -> void:
	super(delta)
	if Game.menu_bg or player == null or not is_instance_valid(world_root) or not world_on or scr == "create":
		return
	_fr_dt = delta
	_fr_tick(_cr_dt)

func _fr_tick(delta: float) -> void:
	_fr_root_make()
	var pace := _fr_pace()
	if pace.length() > 0.5:
		_fr_yaw = lerp_angle(_fr_yaw, atan2(-pace.x, -pace.z), 1.0 - exp(-3.5 * delta))
	var d := _crd()
	var want: Array = _fr_ids() if d.enabled and (d.ride or not driving and not riding) else []
	for i in range(_fr.size() - 1, -1, -1):
		if not want.has(_fr[i]["id"]):   # отпустили, или ride выключен и герой за рулём
			(_fr[i]["node"] as Node3D).queue_free()
			_fr.remove_at(i)
	for i in want.size():
		if not _fr.any(func(f: Dictionary) -> bool: return f["id"] == want[i]) and _cr_def(want[i]) != null:
			var p := _fr_spot(i)
			_fr_add(want[i], _fr_floor(p if _fr_can(p) else player.global_position))
			_fr[-1]["new"] = true
	if not _live() or _fr.is_empty():
		_fr_stam = stamina
		_fr_last = player.global_position
		if _fr_board() and not _fr.is_empty():
			_fr_ride(0.0)
		return
	if _fr_board():
		_fr_stam = -1.0      # за рулём силы и метры вместе не считаем
		_fr_last = player.global_position
		_fr_body(delta)
		_fr_ride(delta)
	else:
		_fr_body(delta)
	if delta > 0.0:
		_fr_swap(delta)
	for i in _fr.size():
		if _fr[i].has("sit") and _fr_board():
			continue
		_fr[i].erase("new")
		if not _fr_leave(_fr[i], i, delta):
			_fr_live(_fr[i], i, delta)

# → 12n2b_friends_ride.gd
func _fr_board() -> bool:
	return false

func _fr_ride(_delta: float) -> void:
	pass

func _fr_leave(_f: Dictionary, _i: int, _delta: float) -> bool:
	return false

# → 12n2e_friends_hp.gd: друг устал — ни помощи, ни драки
func _fr_out(_f: Dictionary) -> bool:
	return false

# друг ударил врага: тот может на него разозлиться
func _fh_draw(_f: Dictionary, _e: Dictionary) -> void:
	pass

# помощь, которая не зависит от того, где кто стоит
func _fr_body(delta: float) -> void:
	# силы: возвращаем часть того, что ушло за кадр. Рывки (удар, прыжок) не в счёт
	var gone := _fr_stam - stamina
	if _fr_stam >= 0.0 and gone > 0.0 and gone < 60.0 * delta + 0.5 and swing_t <= 0.0:
		var k := _fr_help(2) if swimming else (_fr_help(3) if wall_on or climbing or rope_on else _fr_help(1))
		stamina = minf(MAX_STAMINA, stamina + gone * minf(0.9, k))
	_fr_stam = stamina
	need_warm = minf(100.0, need_warm + _fr_help(7) * 4.0 * delta)
	need_cool = minf(100.0, need_cool + _fr_help(8) * 4.0 * delta)
	var heal := _fr_help(9)
	if heal > 0.0 and player_hp > 0.0 and player_hp < max_hp:
		player_hp = minf(max_hp, player_hp + max_hp * 0.01 * heal * delta)
	# метры вместе — сердечки
	var step := Vector2(player.global_position.x - _fr_last.x, player.global_position.z - _fr_last.z).length()
	_fr_last = player.global_position
	if step < 3.0:
		_fr_walk += step
	if _fr_walk >= _crd().bond_walk:
		_fr_walk = 0.0
		for f: Dictionary in _fr:
			_cr_hearts(f["id"], 1)

func _cargo_weight() -> float:
	return super() * (1.0 - minf(0.9, _fr_help(4)))

# голос, свет и отсчёты: и пешком, и в дороге
func _fr_always(f: Dictionary, delta: float) -> void:
	var lk: CreatureLook = f["node"]
	var d: CreatureDef = f["def"]
	f["cd"] = float(f["cd"]) - delta
	f["pet_t"] = float(f["pet_t"]) - delta
	f["cry"] = float(f["cry"]) - delta
	if float(f["cry"]) < 0.0:
		f["cry"] = randf_range(18.0, 40.0)
		_cr_cry(d, lk.global_position, -12.0)
	_cr_glow(lk, d, delta)
	if f["light"] != null:
		var l: OmniLight3D = f["light"]
		l.light_energy = (1.0 + 0.8 * lk.flash) * (3.0 + 4.0 * d.help_power * _cr_k(f["id"]) * _ftree_help(f["id"])) * (1.0 if not surface or _is_night() else 0.12) if _crd().help else 0.0
		l.omni_range = 9.0 + 6.0 * d.help_power * _cr_k(f["id"]) * _ftree_help(f["id"])

func _fr_live(f: Dictionary, i: int, delta: float) -> void:
	var lk: CreatureLook = f["node"]
	var d: CreatureDef = f["def"]
	var pp := player.global_position
	_fr_always(f, delta)
	lk.eat = 0.0
	var pv := _fr_pace()
	var able := not _fr_out(f)
	if able and _crd().fight and d.fight > 0.0 and pv.length() < 12.0 and _fr_fight(f, delta):
		return
	if able and pv.length() < 12.0 and _fr_job(f, delta):
		return
	if able and not _fr_finds(f).is_empty() and _crd().help and pv.length() < 12.0 and _fr_seek(f, delta):
		return
	# просто рядом: бежит с той же скоростью, что и герой, и понемногу подтягивается к своему месту
	var goal := _fr_spot(i)
	var v := Vector3(goal.x - lk.position.x, 0, goal.z - lk.position.z)
	var far := v.length()
	var fast := driving or riding
	var feet := pp.y - (0.7 if driving else 0.9)
	if far > 60.0 or absf(feet - lk.position.y) > 7.0 and (player.is_on_floor() or driving) or float(f["stuck"]) > (0.8 if fast else 1.5):
		f["stuck"] = 0.0
		if (player.is_on_floor() or swimming or driving) and _fr_can(goal):
			lk.position = _fr_floor(goal)
			_burst(lk.position + Vector3(0, 0.4, 0), Color(1.0, 1.0, 0.9), 5, 1.5)
		return
	var hv := pv.length()
	# с места срывается не сразу, а когда герой отошёл; встаёт, когда герой встал и до места рукой подать
	var on: bool = f.get("on", false)
	on = far > 0.5 or hv > 0.5 if on else far > (1.0 if hv > 0.5 else 2.2)
	var apart := _fr_apart(f)
	on = on or apart.length() > 0.5
	f["on"] = on
	if on:
		f["idle"] = 0.0
		if hv < 0.5 and far < 2.2:      # все стоят, тесно только соседям
			v *= 0.3
		_fr_move(f, (pv + v * 1.8 + apart).limit_length(60.0 if fast else maxf(15.0, far * 1.2)), delta)
		return
	f["vel"] = Vector3.ZERO
	f["idle"] = float(f["idle"]) + delta
	var face := atan2(-(pp.x - lk.position.x), -(pp.z - lk.position.z))
	if sitting:
		lk.rotation.y = lerp_angle(lk.rotation.y, face, minf(1.0, delta * 2.0))
	lk.look_yaw = angle_difference(lk.rotation.y, face) if fmod(float(f["idle"]), 9.0) < 5.0 else 0.0
	lk.eat = 1.0 if d.hover <= 0.0 and fmod(float(f["idle"]), 13.0) > 9.5 else 0.0
	lk.step(delta, 0.0)

# дело, которым он занят сейчас: рубит с героем, откапывает тайник. true — занят → 13i_traits.gd
func _fr_job(_f: Dictionary, _delta: float) -> bool:
	return false

# что он умеет находить: виды из interacts. Пусто — ничего
func _fr_finds(f: Dictionary) -> Array:
	return FR_FIND if (f["def"] as CreatureDef).help == 5 else []

# к точке со скоростью до sp; true — пришёл
func _fr_go(f: Dictionary, goal: Vector3, sp: float, delta: float) -> bool:
	var lk: CreatureLook = f["node"]
	var v := Vector3(goal.x - lk.position.x, 0, goal.z - lk.position.z)
	if v.length() < 0.15:
		f["vel"] = Vector3.ZERO
		lk.step(delta, 0.0)
		return true
	_fr_move(f, v.normalized() * minf(sp, v.length() * 6.0), delta)
	return false

# бежать, куда просят: скорость и поворот меняются плавно
func _fr_move(f: Dictionary, want: Vector3, delta: float) -> void:
	if delta <= 0.0:
		return
	var lk: CreatureLook = f["node"]
	var p := lk.position
	lk.look_yaw = 0.0
	# деревья и камни обходит боком: заранее видит преграду и держится выбранной стороны, пока путь прямо не свободен
	var side := float(f.get("side", 0.0))
	var free := _fr_can(p)
	if free and want.length() > 0.3:
		var see := want.normalized() * clampf(want.length() * 0.25, 0.7, 2.5)
		var s := signf(side) if side != 0.0 else 1.0
		side = 0.0
		for o: float in [0.0, 0.7 * s, 1.3 * s, -0.7 * s, -1.3 * s]:
			if _fr_can(p + see.rotated(Vector3.UP, o)) and _fr_can(p + see.rotated(Vector3.UP, o) * 0.4):
				side = o
				break
	f["side"] = side
	var turn := lerpf(float(f.get("turn", 0.0)), side, 1.0 - exp(-9.0 * delta))   # поворачивает не рывком
	f["turn"] = turn
	var vel: Vector3 = f.get("vel", Vector3.ZERO)
	vel = vel.lerp(want.rotated(Vector3.UP, turn), 1.0 - exp(-10.0 * delta))
	var q := p + vel * delta
	# впритык к преграде скользит вдоль неё
	if free and not _fr_can(q):
		if _fr_can(Vector3(q.x, p.y, p.z)):
			vel.z = 0.0
		elif _fr_can(Vector3(p.x, p.y, q.z)):
			vel.x = 0.0
		else:
			vel = Vector3.ZERO
		q = p + vel * delta
	f["vel"] = vel
	f["stuck"] = float(f["stuck"]) + delta if vel.length() < want.length() * 0.2 and want.length() > 1.0 else 0.0
	if vel.length() > 0.3:
		lk.rotation.y = lerp_angle(lk.rotation.y, atan2(-vel.x, -vel.z), 1.0 - exp(-9.0 * delta))
	lk.step(delta, vel.length())
	var g := _fr_floor(q)
	var c := _cell_of(q)
	if _inb(c.x, c.y) and pool_map.size() > 0 and pool_map[_idx(c.x, c.y)] == 1:
		g.y = maxf(g.y, float(liquid_lvl.get(c, g.y + 0.3)) - 0.25)   # по воде плывёт
	g.y = lerpf(p.y, g.y, 1.0 - exp(-16.0 * delta))
	lk.position = g

# ───── В БОЮ ─────

func _fr_foe(p: Vector3) -> Dictionary:
	var best := {}
	var bd := _crd().fight_from
	for e: Dictionary in enemies:
		if not bool(e["aggro"]) or bool(e.get("under", false)) or bool(e.get("dormant", false)) or float(e["hp"]) <= 0.0 or not is_instance_valid(e["node"]) or float(e.get("weak_t", 0.0)) > _t:
			continue
		var ep := (e["node"] as Node3D).global_position
		if ep.distance_to(player.global_position) > _crd().fight_from or absf(ep.y - p.y) > 4.0:
			continue
		var far := ep.distance_to(p) * (0.6 if is_same(e, focus_enemy) else 1.0)   # того, кого бьёшь ты, — охотнее
		if far < bd:
			bd = far
			best = e
	return best

func _fr_fight(f: Dictionary, delta: float) -> bool:
	var lk: CreatureLook = f["node"]
	var d: CreatureDef = f["def"]
	var e := _fr_foe(lk.position)
	if e.is_empty():
		return false
	var ep := (e["node"] as Node3D).global_position
	var v := Vector3(ep.x - lk.position.x, 0, ep.z - lk.position.z)
	var near := 1.1 + float(e.get("rad", 0.4))
	var zap := d.zap > 0.0
	if zap:
		near = d.zap
	if float(f["cd"]) > 0.0:
		# кружит рядом и ждёт
		var side := ep + (-v.normalized() if v.length() > 0.1 else Vector3.RIGHT).rotated(Vector3.UP, 0.5) * (d.zap * 0.6 if zap else 2.8)
		_fr_go(f, side, d.run * 0.6, delta)
		lk.rotation.y = lerp_angle(lk.rotation.y, atan2(-v.x, -v.z), minf(1.0, delta * 14.0))
		return true
	if v.length() > near or zap and v.length() > 1.5 and not _los(lk.position + Vector3(0, 0.6, 0), ep + Vector3(0, float(e["h"]) * 0.5, 0)):
		_fr_go(f, ep, d.run * 1.4, delta)
		return true
	f["cd"] = d.fight_every * randf_range(0.85, 1.2)
	lk.lunge = 1.0
	var dmg := _fr_power() * d.fight * _cr_k(f["id"])
	_cr_cry(d, lk.position, -6.0, 1.2)
	if zap:
		lk.lunge = 0.0
		_fr_zap(f, e, dmg)
		_fr_struck(f)
		return true
	_hit_enemy(e, dmg * _fr_el(f, e), v.normalized() if v.length() > 0.05 else _look_flat(), 2.5, d.stun, ["", "fire", "ice", "poison", "bolt"][d.element])
	if d.element == 4:
		_burst(ep + Vector3(0, 1.0, 0), ELEM["bolt"], 10, 4.0)
		_fr_shock(lk.position + Vector3(0, 0.6, 0), e)
	_fh_draw(f, e)
	_fr_struck(f)
	return true

# разряд: бьёт издали и перескакивает на соседних. Тех, кто героя не заметил, не трогает: лишней драки не затеет
func _fr_zap(f: Dictionary, e: Dictionary, dmg: float) -> void:
	var lk: CreatureLook = f["node"]
	var d: CreatureDef = f["def"]
	lk.flash = 1.0
	lk.rotation.y = atan2(-((e["node"] as Node3D).global_position.x - lk.position.x), -((e["node"] as Node3D).global_position.z - lk.position.z))
	Audio.play("friend_zap", lk.position)
	var elem: String = ["", "fire", "ice", "poison", "bolt"][d.element]
	var from := lk.global_position + Vector3(0, lk.top * 0.6, 0)
	var hit: Array = []
	var now := e
	for i in d.chain + 1:
		hit.append(now)
		var np := (now["node"] as Node3D).global_position + Vector3(0, float(now["h"]) * 0.5, 0)
		SPARK.shoot(_fr_root, from, np, d.glow)
		_burst(np, d.glow, 6, 3.5)
		var dir := np - from
		dir.y = 0.0
		_hit_enemy(now, dmg * pow(0.7, float(i)) * _fr_el(f, now), dir.normalized() if dir.length() > 0.05 else _look_flat(), 1.2, d.stun, elem)
		if d.element == 4:
			_fr_shock(from, now)
		var next := {}
		var bd := 6.0      # докуда перескакивает, м
		for o: Dictionary in enemies:
			if not bool(o["aggro"]) or bool(o.get("under", false)) or bool(o.get("dormant", false)) or float(o["hp"]) <= 0.0 or not is_instance_valid(o["node"]) \
					or float(o.get("weak_t", 0.0)) > _t or hit.any(func(h: Dictionary) -> bool: return is_same(h, o)):
				continue
			var far := (o["node"] as Node3D).global_position.distance_to(np)
			if far < bd:
				bd = far
				next = o
		if next.is_empty():
			return
		from = np
		now = next

# твой удар: по лучшему оружию в рюкзаке, что бы ни было сейчас в руке
func _fr_power() -> float:
	var w := _weapon()
	for it: Dictionary in inv:
		if not it.is_empty() and String(it["slot"]) == "weapon" and float(it.get("dmg", 0.0)) > float(w.get("dmg", 3.0)):
			w = it
	return (float(w.get("dmg", 3.0)) + _dmg_up(w)) * CFG.hero_damage

# ───── НАХОДКИ ─────

# подбегает к растению, сундуку или находке рядом и прыгает возле неё
func _fr_seek(f: Dictionary, delta: float) -> bool:
	var lk: CreatureLook = f["node"]
	var d: CreatureDef = f["def"]
	var it: Dictionary = f["find"]
	f["find_t"] = float(f["find_t"]) - delta
	var see := 14.0 + 16.0 * d.help_power * _cr_k(f["id"])
	if it.is_empty():
		if float(f["find_t"]) > 0.0 or sneaking:
			return false
		f["find_t"] = 6.0
		var bd := see
		for q: Dictionary in interacts:
			if not _fr_finds(f).has(String(q["kind"])) or bool(q.get("used", false)) or bool(q.get("open", false)) or q.has("fr_told"):
				continue
			var far := (q["pos"] as Vector3).distance_to(player.global_position)
			if far < bd and far > 3.0:
				bd = far
				it = q
		if it.is_empty():
			return false
		f["find"] = it
		f["find_t"] = 9.0
	var at: Vector3 = it["pos"]
	if bool(it.get("used", false)) or bool(it.get("open", false)) or float(f["find_t"]) < 0.0 or at.distance_to(player.global_position) > minf(see + 8.0, 20.0) or at.distance_to(player.global_position) < 2.0:
		it["fr_told"] = true    # уже показано: второй раз туда не зовёт
		f["find"] = {}
		f["find_t"] = 12.0
		return false
	if Vector2(at.x - lk.position.x, at.z - lk.position.z).length() > 1.2:
		_fr_go(f, at, d.run, delta)
		if float(f["stuck"]) > 1.0:
			it["fr_told"] = true
			f["find"] = {}
		return true
	if lk.cheer <= 0.0:
		lk.cheer = 1.2
		_cr_cry(d, lk.position, -3.0, 1.2)
		_popup(lk.position + Vector3(0, lk.top + 0.2, 0), "сюда!", Color(0.8, 1.0, 0.7))
		_burst(at + Vector3(0, 0.4, 0), Color(1.0, 0.95, 0.6), 6, 1.5)
	lk.step(delta, 0.0)
	return true

# ───── ПОГЛАДИТЬ ─────

func _find_interact() -> Dictionary:
	var best := super()
	if not best.is_empty() or driving or riding or _fr.is_empty() or _cr_still < 0.6 and not sitting:
		return best
	for f: Dictionary in _fr:
		var v := (f["node"] as Node3D).position - player.global_position + Vector3(0, 0.9, 0)
		if float(f["pet_t"]) <= 0.0 and (f["foe"] as Dictionary).is_empty() and v.length() < 2.7:
			return {"kind": "friend", "f": f, "pos": (f["node"] as Node3D).position}
	return best

func _interact_text(it: Dictionary) -> String:
	return "[E] Погладить: %s" % _cr_name(it["f"]["id"]) if String(it["kind"]) == "friend" else super(it)

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "friend":
		super()
		return
	var f: Dictionary = cur_interact["f"]
	cur_interact = {}
	if not is_instance_valid(f["node"]):
		return
	var lk: CreatureLook = f["node"]
	if float(f["pet_t"]) <= 0.0:      # выбранного (Z) можно гладить сколько угодно, а сердечки — раз в полторы минуты
		_cr_hearts(f["id"], 2)
		f["pet_t"] = 90.0
	lk.cheer = 1.6
	var to := player.global_position - lk.position
	lk.rotation.y = atan2(-to.x, -to.z)
	_burst(lk.position + Vector3(0, lk.top + 0.1, 0), Color(1.0, 0.55, 0.65), 9, 1.6)
	_cr_cry(f["def"], lk.position, -3.0, 1.15)
	_popup(lk.position + Vector3(0, lk.top + 0.3, 0), "♥", Color(1.0, 0.6, 0.7))

# ───── АЛЬБОМ ─────

func _cr_key(k: int) -> bool:
	if not world_on or not _crd().enabled:
		return false
	if k == _key_code(_crd().key_lure):
		_cr_lure()
		return true
	if k == _key_code(_crd().key_album):
		_open_album()
		return true
	return false

func _album_make() -> void:
	if album_ui == null:
		album_ui = CreatureAlbum.new()
		album_ui.set("g", self)
		hud_layer.add_child(album_ui)

func _open_album() -> void:
	_album_make()
	_cr_meet_end()
	_set_scr("album")
	album_ui.show()
	album_ui.call("open")

func _close_album() -> void:
	if album_ui != null:
		album_ui.hide()
		album_ui.set("page", "")
		album_ui.set("at", -1)
	_set_scr("play")
	_hero_save()

# взять с собой или отпустить погулять. Мест нет — уходит тот, кто идёт дольше всех
func _cr_take(id: String) -> void:
	cr_trial = null         # выбрали в бестиарии — проба закончилась
	if cr_team.has(id):
		cr_team.erase(id)
	elif _cr_friend(id):
		cr_team.append(id)
		while cr_team.size() > _cr_slots():
			cr_team.pop_front()

func _cr_shiny(id: String, on: bool) -> void:
	(cr_book[id] as Dictionary)["shiny"] = on
	for i in range(_fr.size() - 1, -1, -1):
		if _fr[i]["id"] == id:
			(_fr[i]["node"] as Node3D).queue_free()
			_fr.remove_at(i)

func _cr_fresh() -> void:
	super()
	_fr_clear()
