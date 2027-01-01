extends "res://scripts/dungeon/12z1c_dread_sleepers.gd"
# НОЧЬЮ МОБЫ И НЕ ПОЙМАННЫЕ ДРУЗЬЯ СТАНОВЯТСЯ СТРАШНЫМИ. За день нужно построить дом или сделать палатку.
# Включает всё «Страшная ночь»: _dread_on(), а страшная ли эта ночь — _dread_tonight() (12z_dread.gd). Настройки — config/night_turn.tres (NightTurnDef), вид — scripts/common/night_look.gd (NightLook), который час — _night_dread() (12b_world.gd).
# Враг остаётся собой: меняются числа (прежние лежат в e["nt"]) и вид. Дикое существо на ночь уходит из cr_wild и становится врагом
# (e["nt_c"] — его запись), на рассвете или побеждённое возвращается, каким было.
# Туда, где трава осталась живой (_dread_calm: дом, палатка, огонь), не заходят. Героя под крышей не видят и бродят вокруг.
# Страшные тела выключены (beasts) — враги и дикие существа на ночь прячутся (_nt_gone, _nt_shy), остаются летающие глаза (12z_night_tears.gd).

const NT_FILE := "res://config/night_turn.tres"
const NT_TENT := "tent"            # материал из config/materials: палатка в рюкзаке
const NT_KEEP := ["max_hp", "dmg", "speed", "sight", "xp", "gold", "name", "rad", "reach", "h", "base_mod", "leash", "calm", "pace"]
# кто не превращается: хозяева, ночные гости, дозорные, вызванные из пульта и те, у кого своя роль
const NT_NOT := ["fboss", "gboss", "lab", "lab_dummy", "beast", "night", "watch", "escort", "find", "key", "nt"]

var _nt_d: NightTurnDef = null
var _nt_hot_t := 0.0
var _nt_md := ""
var _nt_think := 0.0
var _nt_was := 0.0                 # который час был в прошлом кадре
var _nt_safe := false              # герой под крышей
var _nt_gone: Array = []           # кого на ночь спрятали (share меньше 1): из enemies вынуты, узлы ждут рассвета
var _nt_shy: Array = []            # и дикие существа, спрятанные до рассвета: из cr_wild вынуты
var _nt_x_t := 0.0                 # через сколько секунд придёт следующая из extra
var _nt_dirty := 0.0               # в пульте крутят: через столько секунд переодеть всех
var _nt_n := 0                     # сколько превращённых сейчас

func _ntd() -> NightTurnDef:
	if _nt_d == null:
		_nt_d = load(NT_FILE) as NightTurnDef if ResourceLoader.exists(NT_FILE) else NightTurnDef.new()
		NightLook.look(_nt_d)
	return _nt_d

func _nt_on() -> bool:
	return world_on and surface and _dread_tonight() and not Game.nature_only()

# насколько сейчас ночь для них: 0…1
func _nt_k() -> float:
	return _dread_any() if _nt_on() else 0.0

# превратилось ли место, где он стоит: идёт волна — у каждого места свой миг
func _nt_at(e: Dictionary) -> float:
	return _dread_here((e["node"] as Node3D).position) if _nt_on() else 0.0

# ───── КАЖДЫЙ КАДР ─────

func _update_enemies(delta: float) -> void:
	_nt_tick(delta)
	super(delta)

func _nt_tick(delta: float) -> void:
	if player == null or not surface:
		return
	var d := _ntd()
	var k := _nt_k()
	_nt_words()
	if k <= 0.0 and _nt_n == 0 and _nt_gone.is_empty() and _nt_shy.is_empty():
		return
	var pp := player.global_position
	_nt_safe = _indoors(pp)
	_nt_swap(k, 1)
	_nt_think -= delta
	if _nt_think <= 0.0:
		_nt_think = 0.3
		_nt_hunt(pp)
	_nt_x_t -= delta
	if _nt_x_t <= 0.0 and k >= 0.5:
		_nt_x_t = 1.0
		_nt_more(1, Vector2(24.0, 42.0))

# кто превращается, кто прячется, кому пора обратно; most — скольких превратить за раз
func _nt_swap(k: float, most: int) -> void:
	var d := _ntd()
	var pp := player.global_position
	_nt_n = 0
	var made := 0
	_nt_gone_back(func(e: Dictionary) -> bool: return not is_instance_valid(e["node"]) or _nt_at(e) < _nt_turn_at(e) or not d.mobs or _nt_stays(e))
	_nt_shy_back(func(c: Dictionary) -> bool: return _nt_at(c) < _nt_turn_at(c) or d.beasts or not d.creatures)
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var en: Variant = e["node"]
		if not is_instance_valid(en) or float(e["hp"]) <= 0.0:
			continue
		if not e.has("nt"):
			if e.has("nt_x") and (k <= 0.0 or not _nt_can(e)):   # твари из темноты днём ни к чему
				_nt_drop(i)
				continue
			if k <= 0.0 or made >= most or not (d.mobs or e.has("nt_x")) or (en as Node3D).global_position.distance_squared_to(pp) > 8100.0 or _nt_at(e) < _nt_turn_at(e) or not _nt_can(e):
				continue
			if e.has("nr") and not d.beasts:   # защитник корня: глаза выключены, и он выходит как есть
				continue
			if not e.has("nt_x") and not _nt_stays(e):
				_nt_hide(i)
				continue
			if _nt_turn(e, k):   # по одному за кадр
				made += 1
				_nt_n += 1
			elif e.has("nt_x") and int(e.get("nt_b", 0)) < 0:   # всех тварей сняли галочками
				_nt_drop(i)
			continue
		var wild := e.has("nt_c")
		if (wild or e.has("nt_x")) and (en as Node3D).global_position.distance_to(pp) > CR_AWAKE + 60.0:
			(en as Node).queue_free()   # отстало далеко: вместе с ним и запись, участок заселится заново
			enemies.remove_at(i)
			continue
		if _nt_at(e) < _nt_turn_at(e) or not (d.creatures and d.beasts if wild else e.has("nt_x") or d.mobs and _nt_stays(e)):
			_nt_back(i)
			continue
		_nt_n += 1
		if _nt_safe and bool(e["aggro"]):
			_nt_lose(e)
	if k > 0.0 and made < most and d.creatures and _crd().enabled:
		for c: Dictionary in cr_wild:
			if is_instance_valid(c["node"]) and not (c["def"] as CreatureDef).no_night and _nt_at(c) >= _nt_turn_at(c) and not c.has("nt_free") and not is_same(cr_meet.get("c"), c) \
					and (c["node"] as Node3D).position.distance_squared_to(pp) < 6400.0:
				if _nt_take(c, k):   # список сменился: остальные — в следующий раз
					_nt_n += int(d.beasts)
					break

# у каждого свой миг: превращаются не разом
func _nt_turn_at(e: Dictionary) -> float:
	if not e.has("nt_at"):
		e["nt_at"] = randf_range(0.15, 0.85)
	return e["nt_at"]

func _nt_can(e: Dictionary) -> bool:
	if e.get("m3d") is SleepRig:      # люди, которых ведут во сне, ночью бродят как бродили
		return false
	for k: String in NT_NOT:
		if e.has(k) and (not e[k] is bool or e[k]):
			return false
	if not _ntd().beasts:   # прячутся и те, кто спит или закопался
		return not String(e["kind"]) in ["boss", "mimic"]
	return not String(e["kind"]) in ["boss", "mimic"] and not bool(e.get("dormant", false)) and not bool(e.get("under", false)) and float(e.get("sunk", 0.0)) <= 0.0

# ───── СКОЛЬКО ИХ ─────

# у каждого свой жребий, один на всю жизнь: крутят share — добавляются и прячутся одни и те же
func _nt_stays(e: Dictionary) -> bool:
	if not _ntd().beasts:
		return false
	if not e.has("nt_r"):
		e["nt_r"] = randf()
	return float(e["nt_r"]) < _ntd().share or _ntd().share >= 1.0

func _nt_hide(i: int) -> void:
	var e: Dictionary = enemies[i]
	_nt_lose(e)
	_nt_puff(e["node"])
	_nt_unlock(e)
	e["nt_vis"] = (e["node"] as Node3D).visible
	(e["node"] as Node3D).visible = false
	enemies.remove_at(i)
	_nt_gone.append(e)

func _nt_gone_back(who: Callable) -> void:
	for i in range(_nt_gone.size() - 1, -1, -1):
		var e: Dictionary = _nt_gone[i]
		if not is_instance_valid(e["node"]) or (e["node"] as Node).is_queued_for_deletion():   # стая ушла вместе с местом
			_nt_gone.remove_at(i)
		elif who.call(e):
			_nt_gone.remove_at(i)
			(e["node"] as Node3D).visible = bool(e.get("nt_vis", true))
			enemies.append(e)
			_nt_puff(e["node"])

# дикое существо — в укрытие до рассвета
func _nt_shy_put(c: Dictionary) -> void:
	for i in range(cr_wild.size() - 1, -1, -1):
		if is_same(cr_wild[i], c):
			cr_wild.remove_at(i)
	if c["mark"] != null and is_instance_valid(c["mark"]):
		(c["mark"] as Node).queue_free()
	c["mark"] = null
	_nt_puff(c["node"])
	(c["node"] as Node3D).visible = false
	_nt_shy.append(c)

func _nt_shy_back(who: Callable) -> void:
	for i in range(_nt_shy.size() - 1, -1, -1):
		var c: Dictionary = _nt_shy[i]
		if not _cr_alive(c):   # мир построен заново
			_nt_shy.remove_at(i)
		elif (c["node"] as Node3D).position.distance_to(player.global_position) > CR_AWAKE + 60.0:   # герой ушёл далеко: участок заселится заново
			_nt_shy.remove_at(i)
			(c["node"] as Node).queue_free()
		elif who.call(c):
			_nt_shy.remove_at(i)
			(c["node"] as Node3D).visible = true
			cr_wild.append(c)
			_nt_puff(c["node"])

# герой погиб, и всё встаёт по местам: спрятанные тоже
func _wk_mobs_back() -> void:
	_nt_shy_back(func(_c: Dictionary) -> bool: return true)
	_nt_gone_back(func(_e: Dictionary) -> bool: return true)
	super()

func _nt_unlock(e: Dictionary) -> void:
	if is_same(lock_e, e):
		_lock_clear()
	if is_same(focus_enemy, e):
		focus_enemy = {}

func _nt_drop(i: int) -> void:
	_nt_unlock(enemies[i])
	(enemies[i]["node"] as Node).queue_free()
	enemies.remove_at(i)

# твари сверх дневных врагов (extra): n штук за раз, на таком расстоянии от героя. Лишние уходят
func _nt_more(n: int, dist: Vector2) -> void:
	var d := _ntd()
	var most := d.extra if d.beasts else 0
	var have := 0
	for i in range(enemies.size() - 1, -1, -1):
		if (enemies[i] as Dictionary).has("nt_x") and float(enemies[i]["hp"]) > 0.0 and is_instance_valid(enemies[i]["node"]):
			have += 1
			if have > most:
				_nt_puff(enemies[i]["node"])
				_nt_drop(i)
	for j in mini(n, most - have):
		var p := _nt_spot(dist)
		if p == Vector3.INF or _dread_here(p) < 0.5:   # волна туда ещё не дошла
			return
		var own := _mobs_at(_cell_of(p)).filter(func(m: String) -> bool: return m != "mimic" and (Game.enemy_defs[m] as EnemyDef).brain == null)   # сила и добыча — как у местного врага; у кого свои повадки (зарывается), не зовём
		var kind: String = own.pick_random() if not own.is_empty() else "slime"
		if not Game.enemy_defs.has(kind):
			return
		var b := NightBeast.pick(String((Game.enemy_defs[kind] as EnemyDef).ai), d)
		if b < 0 or NightLook.kit_beast(b).is_empty():
			return   # никого не отмечено, или набор ещё собирается
		var keep_fl := floor_level
		floor_level = mini(_land_level(_cell_of(p)), _wild_cap(p))
		var e := _spawn_enemy(p, kind)
		floor_level = keep_fl
		if e.is_empty():
			return
		e["nt_x"] = true
		e["nt_b"] = b
		e["nt_at"] = 0.3
		if _nt_turn(e, _nt_k()):
			_nt_n += 1

# где встать: на суше, не в деревне, не у приюта, дома, палатки
func _nt_spot(dist: Vector2) -> Vector3:
	var pp := player.global_position
	for t in 30:
		var p := pp + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(dist.x, dist.y)
		var c := _cell_of(p)
		if not _inb(c.x, c.y) or not _reach(c) or surf_props.has(c) or pool_map[_idx(c.x, c.y)] == 1 or _nt_lived() and _village_near(c, 12.0) or _on_build(p) or _nt_green(p, 1.0) != Vector2.ZERO:
			continue
		var near := func(o: Vector3, r: float) -> bool: return Vector2(o.x - p.x, o.z - p.z).length() < r
		if shelters.any(func(s: Dictionary) -> bool: return near.call(s["pos"], 14.0)) or _dom_all.any(func(b: Dictionary) -> bool: return near.call(b["o"], 14.0)) \
				or not tent_at.is_empty() and near.call(_tent_pos(), 12.0) or _ntd().fire_holds and _in_firelight(p, 2.0):
			continue
		p.y = _surf_h(p)
		return p
	return Vector3.INF

# ───── ПРЕВРАЩЕНИЕ ─────

func _nt_turn(e: Dictionary, k: float) -> bool:
	if e.has("m3d"):
		if not e.has("nt_b"):   # кто придёт вместо него этой ночью
			e["nt_b"] = NightBeast.pick(String(e["ai"]), _ntd())
		if int(e["nt_b"]) < 0:
			return false
		var kit := NightLook.kit_beast(int(e["nt_b"]))
		if kit.is_empty():
			return false   # набор ещё собирается
		_nt_strong(e)
		var nm := String(e["nt"]["name"])
		e["name"] = nm.substr(0, nm.rfind(": ") + 2 if ": " in nm else 0) + String(NightBeast.KINDS[int(e["nt_b"])][4])
		_nt_dress(e, e["m3d_h"], kit, e["m3d"])
	else:   # картинка вместо модели: темнеет и растёт
		_nt_strong(e)
		(e["node"] as Node3D).scale *= _ntd().size
		e["nt"]["scale"] = _ntd().size
	_nt_show(e, k)
	return true

# числа: прежние — в e["nt"]
func _nt_strong(e: Dictionary) -> void:
	var d := _ntd()
	var was := {}
	for k: String in NT_KEEP:
		if e.has(k):
			was[k] = e[k]
	e["nt"] = was
	e.erase("calm")
	e["max_hp"] = float(e["max_hp"]) * d.hp
	e["hp"] = float(e["hp"]) * d.hp
	e["dmg"] = float(e["dmg"]) * d.damage
	e["speed"] = float(e["speed"]) * d.speed
	e["sight"] = float(e["sight"]) * d.sight
	e["xp"] = roundi(float(e["xp"]) * d.reward)
	e["gold"] = roundi(float(e["gold"]) * d.reward)
	e["leash"] = maxf(float(e.get("leash", CFG.aggro_leash)), d.hunt * 1.2)
	e["pace"] = 0.55
	e["name"] = d.name_text % String(e["name"]).get_slice(": ", String(e["name"]).get_slice_count(": ") - 1)
	var spr: Sprite3D = e["spr"]
	var bm: Color = e["base_mod"]
	e["base_mod"] = Color(bm.r * d.tint.r, bm.g * d.tint.g, bm.b * d.tint.b, bm.a)
	spr.modulate = e["base_mod"]

# держатель модели — в коробку, которая его увеличивает
func _nt_dress(e: Dictionary, hold: Node3D, kit: Dictionary, was: Node3D) -> void:
	var d := _ntd()
	var root: Node3D = e["node"]
	var tall := NightLook.tall(kit)
	var beast := kit.has("mesh")   # твари своего роста, друзья вырастают
	var s := (1.0 if beast else clampf(maxf(d.size, d.min_height / maxf(0.05, tall)), 0.5, 4.5)) / maxf(0.2, root.scale.x if e.has("small") else 1.0)
	var box := Node3D.new()
	box.name = "Night"
	root.add_child(box)
	hold.reparent(box, false)
	# держатель у парящих опущен на землю: растёт от земли, а не от середины
	var y := -hold.position.y * (s - 1.0)
	var rig := NightLook.new()
	hold.add_child(rig)
	rig.wear(kit, was)
	e["nt"]["box"] = box
	e["nt"]["rig"] = rig
	e["nt"]["hold"] = hold
	e["h"] = tall * s
	e["rad"] = clampf(float(e["rad"]) * sqrt(s), float(e["rad"]), 0.8)
	e["reach"] = float(e["reach"]) + (0.0 if String(e["ai"]) in ["ranged", "caster"] else 0.25 * (s - 1.0))
	if (root.global_position - player.global_position).length_squared() < 4900.0 and _nt_k() < 1.0:
		var tw := box.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(box, "scale", Vector3.ONE * s, 0.7).from(Vector3(s, 0.05, s) if beast else Vector3.ONE)   # твари вырастают из земли
		tw.tween_property(box, "position:y", y, 0.7).from(0.0)
	else:
		box.scale = Vector3.ONE * s
		box.position.y = y

func _nt_show(e: Dictionary, k: float) -> void:
	var p := (e["node"] as Node3D).global_position
	if k >= 1.0 or p.distance_squared_to(player.global_position) > 3600.0:
		return
	_burst(p + Vector3(0, float(e["h"]) * 0.4, 0), _ntd().puff.lightened(0.15), 16, 3.0)
	Audio.play_of("enemy_alert", String(e["kind"]), p, -3.0, 0.55)

# ── дикое существо ──

func _nt_take(c: Dictionary, k: float) -> bool:
	var d := _ntd()
	if not d.beasts:
		_nt_shy_put(c)
		return true
	var cd: CreatureDef = c["def"]
	var lk: CreatureLook = c["node"]
	var kit := NightLook.kit_wild(cd, lk)
	if kit.is_empty():
		return false   # набор ещё собирается
	var at := lk.position
	var yaw := lk.rotation.y
	# враг на одну ночь: в config/enemies его нет, чтобы не путался в списках
	var ed := EnemyDef.new()
	ed.id = "nightling"
	ed.title = cd.title
	ed.ai = ["swarm", "leaper", "charger"][clampi(cd.temper, 0, 2)]
	ed.hp = d.wild_hp * clampf(cd.size, 0.6, 2.0)
	ed.damage = d.wild_damage
	ed.xp = 6
	ed.gold = 0
	ed.reach = 1.7
	ed.windup = 0.55
	ed.speed = clampf(cd.run * 0.6, 3.0, 4.2)
	ed.sight = 14.0
	ed.climb = 1.6
	ed.model3d = 0
	Game.enemy_defs[ed.id] = ed
	var e := _spawn_enemy(at, ed.id)
	Game.enemy_defs.erase(ed.id)
	for i in range(cr_wild.size() - 1, -1, -1):
		if is_same(cr_wild[i], c):
			cr_wild.remove_at(i)
	if c["mark"] != null and is_instance_valid(c["mark"]):
		(c["mark"] as Node).queue_free()
	c["mark"] = null
	e["nt_c"] = c
	e["nt_at"] = _nt_turn_at(c)
	e["base_color"] = d.puff
	var root: Node3D = e["node"]
	var spr: Sprite3D = e["spr"]
	spr.material_override = _mob3d_hide_mat()
	spr.layers = 0
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spr.set_meta("no_vs", true)
	var sh := root.get_node_or_null("Shadow") as Node3D
	if sh != null:
		sh.visible = false
		e["shadow"] = null
	var hold := Node3D.new()
	root.add_child(hold)
	hold.rotation.y = yaw + PI
	lk.calm()
	lk.scared = 0.0
	lk.eat = 0.0
	lk.look_yaw = 0.0
	lk.cheer = 0.0
	var inner := lk.get_child(0) as Node3D
	inner.position = Vector3.ZERO
	inner.rotation = Vector3.ZERO
	inner.scale = Vector3.ONE * lk._size()
	for p: String in lk.parts:
		(lk.parts[p] as Node3D).rotation = Vector3.ZERO
	lk.get_parent().remove_child(lk)
	lk.remove_from_group(CharInk.BEASTS)
	hold.add_child(lk)
	lk.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	_nt_strong(e)
	_nt_dress(e, hold, kit, lk)
	_nt_show(e, k)
	return true

# ───── ОБРАТНО ─────

func _nt_back(i: int, beaten := false, dress := false) -> void:
	var e: Dictionary = enemies[i]
	if e.has("nt_x") and not dress:   # днём её нет вовсе
		_nt_puff(e["node"])
		_nt_drop(i)
		return
	if e.has("nt_c"):
		_nt_awake(e, beaten)
		enemies.remove_at(i)
		return
	var was: Dictionary = e["nt"]
	var part := clampf(float(e["hp"]) / maxf(1.0, float(e["max_hp"])), 0.0, 1.0)
	for k: String in NT_KEEP:
		if was.has(k):
			e[k] = was[k]
		else:
			e.erase(k)
	e["hp"] = float(e["max_hp"]) * part
	e.erase("nt")
	if not dress:
		e.erase("nt_b")
	e.erase("nt_go")
	var spr: Sprite3D = e["spr"]
	spr.modulate = e["base_mod"]
	spr.scale = Vector3.ONE
	if was.has("scale"):
		(e["node"] as Node3D).scale /= float(was["scale"])
	if is_instance_valid(was.get("box")):
		var hold: Node3D = was["hold"]
		(was["rig"] as NightLook).off()
		(was["rig"] as Node).queue_free()
		hold.reparent(e["node"], false)
		(was["box"] as Node).queue_free()
	_nt_lose(e)
	if not dress:
		_nt_puff(e["node"])

func _nt_puff(n: Node3D) -> void:
	if n.global_position.distance_squared_to(player.global_position) < 2500.0:
		_burst(n.global_position + Vector3(0, 0.5, 0), Color(0.75, 0.75, 0.7), 10, 1.6)

func _nt_awake(e: Dictionary, beaten: bool) -> void:
	var c: Dictionary = e["nt_c"]
	var lk: CreatureLook = c["node"]
	var root: Node3D = e["node"]
	if is_same(focus_enemy, e):
		focus_enemy = {}
	if _crd().enabled and is_instance_valid(lk):
		(e["nt"]["rig"] as NightLook).off()
		var yaw := (e["nt"]["hold"] as Node3D).rotation.y - PI
		lk.get_parent().remove_child(lk)
		_cr_root_make()
		_cr_root.add_child(lk)
		lk.transform = Transform3D(Basis(Vector3.UP, yaw), _bird_ground(root.global_position))
		if lk.def.form != CreatureLook.FLAME:
			lk.add_to_group(CharInk.BEASTS)
		c["home"] = lk.position
		c["goal"] = lk.position
		c["do"] = 2
		c["t"] = 3.0
		c["alert"] = 0.0
		c["runs"] = 0
		cr_wild.append(c)
		if beaten:   # до утра больше не превратится и какое-то время не боится: самое время подружиться
			c["nt_free"] = true
			c["trust"] = 1
			c["fed"] = 25.0
			c["t"] = 8.0
			lk.cheer = 0.9
			_burst(lk.position + Vector3(0, lk.top, 0), Color(1.0, 0.9, 0.6), 14, 2.0)
			_cr_cry((c["def"] as CreatureDef), lk.position, -2.0, 1.1)
			_say(_ntd().awake_text % (c["def"] as CreatureDef).title, 3.0, Color(1.0, 0.92, 0.7))
		else:
			_nt_puff(lk)
	root.queue_free()

func _kill_enemy(i: int) -> void:
	var e: Dictionary = enemies[i]
	if e.has("nt_c"):
		kills += 1
		Audio.play("kill", (e["node"] as Node3D).global_position)
		_gain_xp(roundi(float(e["xp"]) * _xp_mul(int(e.get("lvl", level))) * _prog_xp_mul() * _xp_foe_k(e)), "foe", String(e["name"]), not CFG.log_kills)
		_nt_back(i, true)
		return
	if e.has("nt_x"):
		_nt_x_t = _ntd().extra_every
	if not _death_soft() and e.has("nt") and is_instance_valid(e["nt"].get("rig")):   # тело тает само, а куски — нет: сжимаются вместе с ним
		var box: Node3D = e["nt"]["box"]
		box.create_tween().tween_property(box, "scale", Vector3.ONE * 0.05, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	super(i)

# ───── ПОВЕДЕНИЕ ─────

# потерял героя: замах и погоня отменяются
func _nt_lose(e: Dictionary) -> void:
	e["aggro"] = false
	e["token"] = false
	if String(e["state"]) != "leap":
		e["state"] = "idle"
	(e["spr"] as Sprite3D).modulate = e["base_mod"]
	(e["spr"] as Sprite3D).scale = Vector3.ONE

# кто из спокойных идёт к герою; он под крышей — бродят вокруг неё
func _nt_hunt(pp: Vector3) -> void:
	var d := _ntd()
	var near: Array = []
	var blind := timed.has("invis") or (CFG.test_on and CFG.god_unseen)
	for e: Dictionary in enemies:
		if not e.has("nt") or not is_instance_valid(e["node"]):
			continue
		var far := (e["node"] as Node3D).global_position.distance_to(pp)
		if far < d.hunt and not blind:
			near.append([far - (6.0 if e.has("nt_go") else 0.0), e])
		else:
			e.erase("nt_go")
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in near.size():
		var e: Dictionary = near[i][1]
		if i >= d.hunters or sneaking and not _nt_safe:   # крадёшься — теряют след
			e.erase("nt_go")
			continue
		e["nt_go"] = true
		if bool(e["aggro"]):
			continue
		if _nt_safe:
			var a := float(e["slot"]) + _t * 0.12 * (1.0 if float(e["slot"]) > 0.0 else -1.0)
			e["wander"] = pp + Vector3(cos(a), 0, sin(a)) * (8.0 + 3.0 * sin(_t * 0.2 + float(e["ph"])))
		else:
			e["wander"] = pp
		e["wander_t"] = 1.0
		e["zz"] = 0

func _night_seen_k(e: Dictionary) -> float:
	if e.has("nt"):
		return 0.0 if _nt_safe else 1.0   # темнота им не мешает
	return super(e)

func _alert(e: Dictionary) -> void:
	if e.has("nt") and _nt_safe:
		return
	super(e)

func _emove(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	if e.has("nt") and not e.has("night"):
		mv = _nt_step(e, pos, mv)
	return super(e, pos, mv)

# друг со светом рядом: твари в нём вязнут (night_slow у вида)
func _nt_light(pos: Vector3) -> float:
	var k := 1.0
	for f: Dictionary in _fr:
		var d: CreatureDef = f["def"]
		if d.night_slow > 0.0 and not _fr_out(f) and (f["node"] as Node3D).global_position.distance_to(pos) < d.night_far:
			k = minf(k, 1.0 - d.night_slow)
	return k

# в деревне кто-то живёт. Дома и жители выключены — это просто поле
func _nt_lived() -> bool:
	return _wdef().on_houses or _wdef().village_npcs

# точка там, где трава осталась живой (12z_dread.gd, _dread_calm): куда из неё наружу. Ноль — не там
func _nt_green(p: Vector3, add := 0.0) -> Vector2:
	var out := Vector2.ZERO
	for c: Array in _dread_calm.values():
		var v := Vector2(p.x - float(c[0]), p.z - float(c[1]))
		if float(c[2]) > 0.0 and v.length() < float(c[2]) + add:
			out += v.normalized() if v.length() > 0.01 else Vector2.RIGHT
	return out if out == Vector2.ZERO or out.length() > 0.05 else Vector2.RIGHT

# огня не боятся — и земля у него не оживает: живая трава всегда значит «сюда не зайдут»
func _dread_calm_find() -> void:
	super()
	if not _ntd().fire_holds:
		for key: String in _dread_calm:
			if key.begins_with("f"):
				_dread_calm[key][3] = 0.0

# в деревни, приюты и туда, где трава живая, не заходят
func _nt_step(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	var len := Vector2(mv.x, mv.z).length()
	if len < 0.00001:
		return mv
	mv *= _nt_light(pos)
	var out := _nt_green(pos, -EDGE_IN)
	if out != Vector2.ZERO:   # палатку или костёр поставили прямо под ним: отходит, пока трава не кончится
		out = out.normalized() * len * (5.0 if bool(e.get("dormant", false)) else 1.0)
		return Vector3(out.x, mv.y, out.y)
	for c: Array in _dread_calm.values():
		mv = _keep_out(e, pos, mv, len, Vector3(c[0], 0.0, c[1]), float(c[2]))
	if _ntd().fire_holds:
		for f: Array in _fires:
			mv = _keep_out(e, pos, mv, len, f[0], float(f[1]))
	if not tent_at.is_empty() and is_instance_valid(tent_node):   # клетки по 2 м, а палатка круглая: без этого задевали бы стенку
		mv = _keep_out(e, pos, mv, len, tent_node.global_position, TentLook.R * _tent_inv.basis.inverse().get_scale().x * 1.08 + 0.8)
	var vr := float(_wdef().village_radius) * 2.0 * CELL + 6.0
	if _nt_lived():
		mv = _keep_out(e, pos, mv, len, _cc(village_cell), vr)
		for vz: Dictionary in surf_villages:
			mv = _keep_out(e, pos, mv, len, _cc(vz["cell"]), vr)
	for s: Dictionary in shelters:
		mv = _keep_out(e, pos, mv, len, s["pos"], 11.0)
	return mv

func _tame_ok(e: Dictionary) -> bool:
	return not e.has("nt") and super(e)

# участок, чей житель сейчас бродит страшным, не пустует
func _cr_settle(land: Vector2i, w: String) -> void:
	if enemies.any(func(e: Dictionary) -> bool: return e.has("nt_c") and e["nt_c"]["land"] == land) or _nt_shy.any(func(c: Dictionary) -> bool: return c["land"] == land):
		return
	super(land, w)

func _herd_tick(delta: float) -> void:
	if not enemies.any(func(e: Dictionary) -> bool: return e.has("nt_c") and (e["nt_c"] as Dictionary).has("herd")) and not _nt_shy.any(func(c: Dictionary) -> bool: return c.has("herd")):
		super(delta)

# в палатке спят и тогда, когда они бродят у самых стенок
func _tent_use() -> void:
	var cd := _camp()
	var was := cd.tent_enemy_dist
	if _nt_k() > 0.0 and _indoors(player.global_position):
		cd.tent_enemy_dist = 0.0
	super()
	cd.tent_enemy_dist = was

# ───── ДВИЖЕНИЕ КУСКОВ ─────

func _mob3d_update(delta: float) -> void:
	super(delta)
	if _nt_n == 0:
		return
	var pp := player.global_position
	for e: Dictionary in enemies:
		if not e.has("nt") or not e["nt"].has("rig") or not is_instance_valid(e["node"]) or not (e["node"] as Node3D).visible:
			continue
		var nt: Dictionary = e["nt"]
		var p := (e["node"] as Node3D).global_position
		var prev: Vector3 = nt.get("prev", p)
		nt["prev"] = p
		var v := Vector3(p.x - prev.x, 0, p.z - prev.z) / maxf(delta, 0.001)
		var spd := lerpf(float(nt.get("v", 0.0)), minf(v.length(), 12.0), minf(1.0, delta * 10.0))
		nt["v"] = spd
		var st := String(e["state"])
		if e.has("nt_c"):
			var hold: Node3D = nt["hold"]
			var dir := pp - p if bool(e["aggro"]) and st != "charge" and st != "leap" or spd < 0.3 and not _nt_safe else v
			if Vector2(dir.x, dir.z).length() > 0.05:
				hold.rotation.y = lerp_angle(hold.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 9.0))
			hold.scale = (e["spr"] as Sprite3D).scale
		var md := (e["spr"] as Sprite3D).modulate
		(nt["rig"] as NightLook).flash(clampf((md.get_luminance() - (e["base_mod"] as Color).get_luminance()) * 1.3, 0.0, 1.0))
		(nt["rig"] as NightLook).step(delta, spd, 1.0 if st == "windup" or st == "leap" or st == "charge" else (0.35 if bool(e["aggro"]) else 0.0))

# ───── СЛОВА ─────

func _nt_ready() -> bool:
	return not tent_at.is_empty() or not _dom_all.is_empty() or _camp().tent_on and (not _nt_tent_craft() or _mat_count(NT_TENT) > 0)

func _nt_words() -> void:
	var was := _nt_was
	_nt_was = day_time
	var dc := _cycle()
	for c: Dictionary in cr_wild:   # наступил день: следующей страшной ночью снова может превратиться
		if c.has("nt_free") and day_time > dc.dawn and day_time < dc.dusk:
			c.erase("nt_free")
	if not _nt_on() or not (_ntd().mobs or _ntd().creatures or _ntd().tears):
		return
	if was < dc.dusk_start and day_time >= dc.dusk_start and day_time < dc.dusk and was > 0.0 and day_time - was < 0.1:
		_say(_ntd().soon_ready_text if _nt_ready() else _ntd().soon_text if _ntd().beasts else _ntd().soon_eyes_text, 6.0, Color(1.0, 0.75, 0.55))

func _dusk_text() -> String:
	return _ntd().dusk_text if _nt_on() and (_ntd().mobs or _ntd().creatures or _ntd().tears) else super()

# ───── ПАЛАТКУ СНАЧАЛА МАСТЕРЯТ ─────

func _nt_tent_craft() -> bool:
	return _dread_on() and _ntd().tent_craft and _camp().tent_on

func _recipe_on(r: RecipeDef) -> bool:
	return super(r) and (r.item != NT_TENT or r.gives != 10 or _nt_tent_craft())

func _tent_key() -> void:
	var had := not tent_at.is_empty()
	if not had and surface and _nt_tent_craft() and _mat_count(NT_TENT) <= 0:
		_say(_ntd().no_tent_text, 3.0)
		return
	super()
	var has := not tent_at.is_empty()
	if had == has:
		return
	if has:
		if _mat_count(NT_TENT) > 0:
			_mat_take(NT_TENT, 1)
			_recalc()
	elif _nt_tent_craft():
		var it := _mat_item(NT_TENT, 1)
		if not _add_to_inv(it):
			_drop_item(player.global_position, it)
		_recalc()
	_hero_save()

func _craft_row(r: RecipeDef) -> Dictionary:
	var row := super(r)
	if bool(row.get("closed", false)) or r.gives != 10:
		return row
	if r.item == NT_TENT:
		row["effect"] = "Стоит на карте: поставлена" if not tent_at.is_empty() else "Сейчас палаток: %d. Поставить перед собой — [%s]" % [_mat_count(NT_TENT), CFG.key_tent]
	elif r.item == FIRE_KIT and _dread_on() and not _ntd().fire_holds:
		row["effect"] = String(row["effect"]) + "\nКошмаров огонь не остановит"
	return row

# ───── ПРАВКА НА ХОДУ ─────

func _car_frame(delta: float) -> void:
	super(delta)
	if not OS.has_feature("editor"):
		return
	_nt_hot_t += delta
	if _nt_hot_t < 0.9:
		return
	_nt_hot_t = 0.0
	var md := FileWatch.md5(NT_FILE)
	if _nt_md != "" and md != _nt_md:
		Game.reread(NT_FILE)
		_nt_again()
	_nt_md = md

# вид или числа поменялись: все снова собой и превращаются заново, каждый в то же самое
func _nt_again() -> void:
	NightLook.look(_ntd())
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		if e.has("nt"):
			_nt_back(i, false, true)
		if e.has("nt_b") and (int(e["nt_b"]) < 0 or not _ntd().get(NightBeast.KINDS[int(e["nt_b"])][0])):
			e.erase("nt_b")   # эту тварь выключили, или раньше прийти было некому

# крутят в пульте: игра на паузе, а твари за ним уже новые
func _lab_look(path: String, nm: String, v: Variant) -> void:
	super(path, nm, v)
	if path != NT_FILE:
		return
	NightLook.look(_ntd())
	if _nt_n > 0 and nm != "beasts" and not nm.begins_with("tear") and not nm in ["share", "extra", "extra_every", "hunters", "fire_holds", "beast_glow", "beast_color", "puff", "tent_craft"] and (nm == "name_text" or not nm.ends_with("_text")):
		_nt_dirty = 0.25

func _lab_look_tick(delta: float) -> void:
	super(delta)
	if player == null or not surface:
		return
	if _nt_dirty > 0.0:
		_nt_dirty -= delta
		if _nt_dirty <= 0.0:
			_nt_again()
	var k := _nt_k()
	if k <= 0.0 and _nt_n == 0 and _nt_gone.is_empty() and _nt_shy.is_empty():
		return
	_nt_swap(k, 6)
	if k >= 0.5:
		_nt_more(3, Vector2(9.0, 32.0))
	for e: Dictionary in enemies:
		if e.has("nt") and is_instance_valid(e["nt"].get("rig")):
			(e["nt"]["rig"] as NightLook).step(delta, 0.0, 0.0)
