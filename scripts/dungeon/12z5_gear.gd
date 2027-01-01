extends "res://scripts/dungeon/12z4_hero_grow.gd"
# ВЕЩИ ОЩУТИМЫ. Настройки — config/gear.tres (GearDef). Галочка снята — все числа прежние.
# Ступень вещи (редкость: простое, медь, железо, звёздное) умножает её урон и броню. Враги дальних земель крепче настолько же:
# со своей ступенью бой такой же, как был, с прежней — дольше и больнее.
# В самой вещи число прежнее (it["dmg"], it["armor"]), множитель добавляется при счёте: старые вещи тоже становятся разными.
# ДЛЯ ДРУГИХ ФАЙЛОВ: _gear_tier(вещь) — ступень 0..3, _gear_dmg(оружие) — урон одного удара со всем вместе.

const GEAR_ROW := {"head": 1, "body": 1, "feet": 1, "shield": 2}   # какая строка GEAR куётся из руды
const GEAR_FILE := "res://config/gear.tres"
const GEAR_WORDS: Array[String] = ["Простой", "Медный", "Железный", "Звёздный"]
const GEAR_METAL := [Color(0.62, 0.5, 0.42), Color(0.95, 0.52, 0.28), Color(0.78, 0.82, 0.9), Color(0.42, 0.72, 1.0)]   # как в рецептах 55a…55c

var _gear_d: GearDef = null
var _gear_md := ""
var _gear_hot := 0.0
var _gear_pal := false      # сейчас бьют друзья
var _gear_junk := false
var _gear_gift := false     # собирается награда логова
var _gear_foe := "slime"    # с кем дрались последним: по нему сравниваем вещи

func _gear() -> GearDef:
	if _gear_d == null:
		_gear_d = load(GEAR_FILE) as GearDef if ResourceLoader.exists(GEAR_FILE) else null
		if _gear_d == null:
			_gear_d = GearDef.new()
			_gear_d.enabled = false
	return _gear_d

# ───── СТУПЕНЬ ─────

func _gear_tier(it: Dictionary) -> int:
	if it.has("tier"):
		return clampi(int(it["tier"]), 0, 3)
	var p := _mng_power(it)      # кирка: порода, которую она берёт
	return clampi(p - 1 if p > 0 else int(it.get("rarity", 0)), 0, 3)

func _gear_at(list: Array, i: int) -> float:
	return float(list[mini(i, list.size() - 1)]) if not list.is_empty() else 1.0

# множитель для врагов такого уровня: между ступенями плавно
func _gear_foe_k(list: Array, lv: int) -> float:
	var at := _gear().foe_level
	for i in range(1, at.size()):
		if lv < at[i]:
			return lerpf(_gear_at(list, i - 1), _gear_at(list, i), clampf(float(lv - at[i - 1]) / maxf(1.0, float(at[i] - at[i - 1])), 0.0, 1.0))
	return _gear_at(list, at.size() - 1)

# ступень, которая нужна в местах такого уровня
func _gear_here(lv: int) -> int:
	var n := 0
	for i in _gear().foe_level.size():
		if lv >= _gear().foe_level[i]:
			n = i
	return n

func _dmg_up(w: Dictionary) -> float:
	var up := super(w)
	return up if not _gear().enabled else up + (float(w.get("dmg", 0.0)) + up) * (_gear_at(_gear().damage, _gear_tier(w)) - 1.0)

func _gear_armor(it: Dictionary) -> float:
	var a := float(it.get("armor", 0.0))
	return a * _gear_at(_gear().armor, _gear_tier(it)) if _gear().enabled and a > 0.0 else a

# прибавка ступеней к броне идёт вместе с прочими прибавками, чтобы заметка «+N брони» была верной
func _prog_bonus() -> Dictionary:
	var b := super()
	if _gear().enabled:
		for s: String in EQ_SLOTS:
			var it: Dictionary = equip.get(s, {})
			b["armor"] = float(b.get("armor", 0.0)) + _gear_armor(it) - float(it.get("armor", 0.0))
	return b

func _ehp_k(lv: int) -> float:
	return super(lv) * (_gear_foe_k(_gear().foe_hp, lv) if _gear().enabled else 1.0)

func _edmg_k(lv: int) -> float:
	return super(lv) * (_gear_foe_k(_gear().foe_damage, lv) if _gear().enabled else 1.0)

# ───── ЧТО ПОПАДАЕТСЯ ─────

func _roll_rarity(bonus: int) -> int:
	var r := super(bonus)
	return mini(r, _gear_here(floor_level) + _gear().find_ahead) if _gear().enabled else r

func _rm_gift(r: Dictionary, k: int) -> Dictionary:
	_gear_gift = true
	var it := super(r, k)
	_gear_gift = false
	return it

func _rm_score(it: Dictionary) -> float:
	return super(_gear_shown(it)) if _gear().enabled else super(it)

func _make_weapon(rar: int, kind := "", clean := false) -> Dictionary:
	if _gear().enabled and _gear_gift:
		rar = mini(rar, _gear_here(floor_level) + _gear().find_ahead)
	var it := super(rar, kind, clean)
	if _gear().enabled and _gear().metals:
		_gear_name(it, rar)
	return it

# «Ржавый меч» → «Простой меч», «Стальной» → «Железный»: слово и цвет металла говорят о ступени
func _gear_name(it: Dictionary, rar: int, from := -1) -> void:
	if String(it.get("type", "")) != "melee" or _mng_power(it) > 0:
		return
	for d in _weapon_defs():
		if d.title == String(it.get("n", "")) and not d.ranks.is_empty():
			return
	var g := String(it.get("g", "m"))
	var was := _adj(["Ржавый", "Железный", "Стальной", "Мифриловый"][rar] if from < 0 else GEAR_WORDS[from], g)
	var now := _adj(GEAR_WORDS[rar], g)
	var t := String(it["name"])
	if not t.to_lower().contains(was.to_lower()):
		return      # зачарованное: у него своё имя и свой цвет
	it["name"] = t.replace(was, now).replace(was.to_lower(), now.to_lower())
	if it.get("ov") is Dictionary and not it.has("ench"):
		(it["ov"] as Dictionary).merge({"W": (GEAR_METAL[rar] as Color).lightened(0.35), "B": GEAR_METAL[rar]}, true)

# топор из полена — простая ступень; доспех из металла всегда кольчуга, щит железный, шлем и сапоги тяжёлые: без везения
func _recipe_make(r: RecipeDef) -> Dictionary:
	if not _gear().enabled:
		return super(r)
	_gear_junk = r.junk      # сапоги из хлама остаются какими выйдут
	var it := super(r)
	_gear_junk = false
	if r.gives == 7 and r.basic and r.metal_word == "" and not it.is_empty() and _mng_power(it) == 0:
		it["tier"] = 0
		if _gear().metals and int(it["rarity"]) > 0:
			_gear_name(it, 0, int(it["rarity"]))
	return it

func _forge_armor(slot: String, rar: int) -> Dictionary:
	if not _gear().enabled or not slot in GEAR_ROW or _gear_junk and slot in ["head", "feet"]:
		return super(slot, rar)
	return _make_gear(slot, GEAR[slot][GEAR_ROW[slot]], rar)

# ───── ДРУЗЬЯ ─────

func _gear_pals() -> int:
	var n := 0
	for f: Dictionary in _fr:
		if (f["def"] as CreatureDef).fight > 0.0 and not _fr_out(f):
			n += 1
	return maxi(1, n)

# во сколько раз слабее бьёт друг: чем больше их и чем крепче дружба, тем меньше прибавляет каждый. Способностям дружба помогает полностью
func _gear_pal_k() -> float:
	var s := 0.0
	for f: Dictionary in _fr:
		s += _cr_k(f["id"])
	return _gear().friend_hit / sqrt(float(_gear_pals()) * maxf(1.0, s / maxf(1.0, float(_fr.size()))))

func _fr_power() -> float:
	if not _gear().enabled:
		return super()
	var top := 0.0
	for it: Dictionary in inv + [_weapon()]:
		if not it.is_empty() and String(it["slot"]) == "weapon" and it.has("dmg"):
			top = maxf(top, float(it["dmg"]) + _dmg_up(it))
	return top * CFG.hero_damage * _gear_pal_k()

func _cr_help_text(k: CreatureDef, st: int) -> String:
	if not _gear().enabled or k.fight <= 0.0:
		return super(k, st)
	var q: CreatureDef = k.duplicate()
	q.fight *= _gear_pal_k()
	return super(q, st)

func _fr_tick(delta: float) -> void:
	if not _gear().enabled:
		super(delta)
		return
	_gear_pal = true
	super(delta)
	_gear_pal = false
	for e: Dictionary in enemies:      # огонь и яд друзей тоже их доля. Твой огонь горит дальше
		if (float(e["burn_t"]) > 0.0 or float(e["poison_t"]) > 0.0) and not e.has("own_fire") and _gear_full(e):
			e["burn_t"] = 0.0
			e["poison_t"] = 0.0

# друзья своё уже сняли
func _gear_full(e: Dictionary) -> bool:
	return _gear_left(e) <= 0.0

# сколько HP друзья ещё могут снять с этого врага
func _gear_left(e: Dictionary) -> float:
	if int(e.get("lvl", 1)) <= _might() - _gear().friend_easy:
		return INF
	return float(e["max_hp"]) * _gear().friend_part - (float(e["max_hp"]) - float(e["hp"]) - float(e.get("own_dmg", 0.0)))

func _hit_enemy(e: Dictionary, base: float, dir: Vector3, push: float, stun := 0.0, elem := "") -> void:
	if not _gear().enabled:
		super(e, base, dir, push, stun, elem)
		return
	if not _gear_pal:
		var was := float(e["hp"])
		super(e, base, dir, push, stun, elem)
		e["own_dmg"] = float(e.get("own_dmg", 0.0)) + maxf(0.0, was - float(e["hp"]))
		if Game.enemy_defs.has(String(e["kind"])):
			_gear_foe = String(e["kind"])
		if elem in ["fire", "poison"] or bool(S.get("burn", false)) or bool(S.get("venom", false)):
			e["own_fire"] = true
		return
	if _gear_full(e):
		super(e, base * _gear().friend_after, dir, push, stun, "" if elem in ["fire", "poison"] else elem)
		return
	super(e, minf(base, maxf(_gear_left(e), base * _gear().friend_after)), dir, push, stun, elem)

# сильного приручить труднее
func _interact() -> void:
	var fresh := cr_meet.is_empty()
	super()
	if fresh and not cr_meet.is_empty() and _gear().enabled:
		var k: CreatureDef = cr_meet["c"]["def"]
		if k.fight >= _gear().hard_from and not k.id.begins_with("m:"):
			cr_meet["need"] = int(cr_meet["need"]) + _gear().hard_hits
			cr_meet["band"] = float(cr_meet["band"]) * _gear().hard_band

# ───── ЧТО НАПИСАНО О ВЕЩИ ─────

# та же вещь с настоящими числами: такой её показываем
func _gear_shown(it: Dictionary) -> Dictionary:
	if it.is_empty() or not (it.has("dmg") or it.has("armor")):
		return it
	var o := it.duplicate()
	if it.has("dmg"):
		o["dmg"] = snappedf(float(it["dmg"]) * _gear_at(_gear().damage, _gear_tier(it)), 0.1)
	if it.has("armor"):
		o["armor"] = snappedf(_gear_armor(it), 0.1)
	return o

func _item_desc(it: Dictionary) -> String:
	return super(_gear_shown(it)) if _gear().enabled else super(it)

func _inv_rows() -> Array:
	var rows := super()
	if _gear().enabled:
		for r: Array in rows:
			if r[0] == "Урон":
				r[1] = "%.1f  (+%d%%)" % [float(_gear_shown(_weapon())["dmg"]), int(dmg_bonus * 100.0)]
	return rows

func _weapon_text(d: WeaponDef, rar: int) -> String:
	var t := super(d, rar)
	if not _gear().enabled:
		return t
	var it := _at_hero_level(_make_weapon.bind(rar, d.title, true))
	if d.mine == 0:
		it["tier"] = 0      # оружие по своему файлу — из простых рецептов
	return t.replace("урон " + str(it["dmg"]).trim_suffix(".0"), "урон " + str(_gear_shown(it)["dmg"]).trim_suffix(".0"))

# урон одного удара по врагу такого уровня
func _gear_dmg(w: Dictionary, lv: int) -> float:
	return (float(w.get("dmg", 3.0)) + _dmg_up(w)) * CFG.hero_damage * (1.0 + dmg_bonus) * _gap_k(lv, CFG.level_gap_dmg, true)

func _gear_lvl() -> int:
	return _land_level(_cell_of(player.global_position)) if surface and player != null else floor_level

# сколько ударов до победы над тем, с кем дрался последним
func _gear_kill(w: Dictionary) -> int:
	var d: EnemyDef = Game.enemy_defs.get(_gear_foe)
	var lv := _gear_lvl()
	return ceili(d.hp * _ehp_k(lv) * CFG.enemy_hp_mult / maxf(0.01, _gear_dmg(w, lv) * (1.0 - d.armor)) - 0.001)

# сколько его ударов выдержишь с такой бронёй
func _gear_hold(arm: float, hp: float) -> int:
	var d: EnemyDef = Game.enemy_defs.get(_gear_foe)
	var lv := _gear_lvl()
	var ak := _armor_k_at(lv)
	return ceili(hp / maxf(0.01, d.damage * _edmg_k(lv) * CFG.enemy_damage_mult * ak / (ak + maxf(0.0, arm)) * _gap_k(lv, CFG.level_gap_hurt, false)) - 0.001)

func _gear_word(n: int) -> String:
	var a := n % 10
	return "удар" if a == 1 and n % 100 != 11 else ("удара" if a in [2, 3, 4] and not n % 100 in [12, 13, 14] else "ударов")

func _gear_vs(now: int, was: int) -> String:
	return "%d %s" % [now, _gear_word(now)] + (" вместо %d" % was if was > 0 and was != now else "")

# «Слизень: 3 удара вместо 5»
func _gear_line(it: Dictionary) -> String:
	var d: EnemyDef = Game.enemy_defs.get(_gear_foe)
	if d == null or player == null:
		return ""
	if it.has("dmg") and String(it.get("type", "")) != "builder":
		var w := _weapon()
		return "%s: %s" % [d.title, _gear_vs(_gear_kill(it), 0 if is_same(it, w) else _gear_kill(w))]
	if it.has("armor") and EQ_SLOTS.has(String(it["slot"])):
		var worn: Dictionary = equip.get(String(it["slot"]), {})
		if is_same(it, worn):
			return "%s: держишь %s" % [d.title, _gear_vs(_gear_hold(armor, max_hp), 0)]
		return "%s: держишь %s" % [d.title, _gear_vs(_gear_hold(armor + _gear_armor(it) - _gear_armor(worn), max_hp + _worn_hp(it) - _worn_hp(worn)), _gear_hold(armor, max_hp))]
	return ""

func _worn_hp(it: Dictionary) -> float:
	return float(it.get("hp", 0.0))

# для чего вещь — двумя словами: то, чем она отличается от соседних
func _gear_role(it: Dictionary) -> String:
	if it.has("dmg"):
		if _mng_power(it) > 0:
			return "Добывает руду"
		if _axe_power(it) > 0.0:
			return "Рубит деревья"
		match String(it.get("type", "melee")):
			"magic": return "Колдует"
			"bow": return "Бьёт издали"
			"builder": return ""
		return {"thrust": "Достаёт дальше", "quick": "Бьёт чаще", "smash": "Оглушает", "great": "Бьёт широко", "whip": "Бьёт издали"}.get(_style_id(it), "")
	var d := _lt_def(String(it.get("thing", "")))
	if d != null:
		for q: Array in [["swim", "Легче плыть"], ["climb", "Легче лезть"], ["jump", "Выше прыгать"], ["fall", "Мягче падать"], ["light", "Светит"], ["thorns", "Колется в ответ"], ["regen", "Лечит"], ["cool", "Спасает от жары"], ["luck", "Приносит удачу"], ["gold", "Больше золота"]]:
			if float(d.get(q[0]) if d.get(q[0]) != null else 0.0) > 0.0:
				return q[1]
	for q: Array in [["warm", "Греет"], ["dmgp", "Бьёшь сильнее"], ["steal", "Лечит в бою"], ["crit", "Чаще бьёшь в больное место"], ["mana_b", "Больше маны"], ["sregen", "Меньше устаёшь"]]:
		if float(it.get(q[0], 0.0)) > 0.0:
			return q[1]
	if float(it.get("speed_b", 0.0)) > 0.0:
		return "Быстрее бег"
	return "Держит удар" if it.has("armor") else ("Больше HP" if it.has("hp") else "")

func _card_text(it: Dictionary, shop := false) -> Array[String]:
	var t := super(it, shop)
	if not _gear().enabled or not _gear().compare or not EQ_SLOTS.has(String(it.get("slot", ""))) and not it.has("dmg"):
		return t
	var rows: Array[String] = []
	for s: String in [_gear_role(it), _gear_line(it)]:
		if s != "":
			rows.append(s)
	if not rows.is_empty():
		t[2] = "\n".join(rows) + "\n\n" + t[2]
	return t

# в списке поделок: что даст металл
func _craft_row(r: RecipeDef) -> Dictionary:
	var row := super(r)
	if not _gear().enabled or not _gear().compare or not _recipe_open(r) or not (r.gives == 8 or r.gives == 7 and r.metal_word != ""):
		return row
	var it := {}
	if r.gives == 7:
		var like := _mng_alike()
		it = _at_hero_level(_make_weapon.bind(r.rarity, like if like != "" else String(_weapon().get("n", "Меч")), true))
	elif r.item in ["body", "shield"]:
		it = _recipe_make(r)
	var s := _gear_line(it) if not it.is_empty() else ""
	if s != "":
		row["effect"] = (s + ". " + String(row["effect"])).trim_suffix(". ")
	return row

# ───── ПРАВКА НА ХОДУ ─────

func _car_frame(delta: float) -> void:
	super(delta)
	if not OS.has_feature("editor"):
		return
	_gear_hot += delta
	if _gear_hot < 1.0:
		return
	_gear_hot = 0.0
	var md := FileWatch.md5(GEAR_FILE)
	if _gear_md != "" and md != _gear_md:
		Game.reread(GEAR_FILE)
		_gear_d = null
		if player != null:
			_recalc()
	_gear_md = md
