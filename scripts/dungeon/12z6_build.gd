extends "res://scripts/dungeon/12z5_gear.gd"
# НАБОР ГЕРОЯ: без уровней сила — это то, что надето, и друзья, которых взял с собой. Настройки — config/hero_grow.tres.
# Надетое на голову, тело и ноги: тяжёлое прибавляет больше HP, лёгкое — больше выносливости. Ступень вещи важнее всего.
# Друг прибавляет своё (perk, perk_power в config/creatures), пока он в отряде, и чем выше его уровень, тем больше.
# ДЛЯ ДРУГИХ ФАЙЛОВ: _wear(вещь) — Vector2(HP, выносливость), _pal_sum() — {вид прибавки: сколько} от отряда.

const WEAR_PART := {"head": 0.25, "body": 0.5, "feet": 0.25}
const PERK_WORD: Array[String] = ["", "HP", "ST", "урона", "брони", "скорости", "крит", "MP", "ST в секунду"]
const PERK_KEY: Array[String] = ["", "hp", "", "dmg", "armor", "spd", "crit", "mana", "sregen"]   # как в _prog_bonus

var _bd_t := 0.0
var _bd_sig := ""
var _bd_least := 0      # с какой силы делается вещь из этого металла

# ───── НАДЕТОЕ ─────

func _wear(it: Dictionary) -> Vector2:
	var part := float(WEAR_PART.get(String(it.get("slot", "")), 0.0))
	if _lv_on() or part == 0.0 or it.is_empty():
		return Vector2.ZERO
	if it.has("wear"):      # копия для показа: броня в ней уже умножена, вес по ней не понять
		return it["wear"]
	var d := _hgd()
	var t := _gear_tier(it)
	var most := 0.1
	for row: Dictionary in GEAR[it["slot"]]:
		most = maxf(most, float(row["armor"]))
	var r := float(it.get("rarity", 0))
	var m := maxf(1.0, float(it.get("value", 18)) / (18.0 * (1.0 + r * 1.6)))
	var heavy := clampf(float(it.get("armor", 0.0)) / (most * m), 0.0, 1.0)
	var at := _gear().foe_level
	var more := 1.0 + d.wear_more * maxf(0.0, _thing_lvl(it) - (float(at[mini(t, at.size() - 1)]) if not at.is_empty() else 1.0))
	return (Vector2(_gear_at(d.wear_hp, t) * lerpf(d.light_hp, 1.0, heavy), _gear_at(d.wear_stamina, t) * lerpf(1.0, d.heavy_stamina, heavy)) * part * more).round()

func _wear_sum() -> Vector2:
	var s := Vector2.ZERO
	for k: String in WEAR_PART:
		s += _wear(equip.get(k, {}))
	return s

# ───── ДРУЗЬЯ ─────

func _pal_perk(k: CreatureDef) -> Vector2:      # (вид, сколько у друга первого уровня)
	if k == null or _lv_on() or not _hgd().from_friends:
		return Vector2.ZERO
	if k.id.begins_with("m:"):      # приручённый враг: боец — урон, остальные — HP
		return Vector2(3, _hgd().tamed_damage) if k.fight >= 0.3 else Vector2(1, _hgd().tamed_hp)
	return Vector2(k.perk, k.perk_power)

func _pal_k(id: String) -> float:
	return 1.0 + _hgd().friend_level * float(maxi(0, _fr_lvl(id) - 1))

func _pal_sum() -> Dictionary:
	var s := {}
	if _lv_on() or not _crd().enabled:
		return s
	for id: String in _fr_ids():
		var p := _pal_perk(_cr_def(id))
		if p.x > 0.0:
			s[int(p.x)] = float(s.get(int(p.x), 0.0)) + p.y * _pal_k(id)
	return s

func _cr_help_text(k: CreatureDef, st: int) -> String:
	var t := super(k, st)
	var p := _pal_perk(k)
	if p.x <= 0.0 or p.y <= 0.0:
		return t
	var n := p.y * (_pal_k(k.id) if _cr_friend(k.id) else 1.0)
	var w := "+%d%s %s" % [roundi(n * (100.0 if int(p.x) in [3, 5, 6] else 1.0)), "%" if int(p.x) in [3, 5, 6] else "", PERK_WORD[int(p.x)]]
	return w + ("; " + t if t != "" else "")

# ───── СЧЁТ ─────

func _prog_bonus() -> Dictionary:
	var b := super()
	if _lv_on():
		return b
	b["hp"] = float(b["hp"]) + _wear_sum().x
	var s := _pal_sum()
	for i: int in s:
		if PERK_KEY[i] != "":
			b[PERK_KEY[i]] = float(b.get(PERK_KEY[i], 0.0)) + float(s[i])
	return b

func _recalc() -> void:
	super()
	if not _lv_on():
		MAX_STAMINA += _wear_sum().y + roundf(float(_pal_sum().get(2, 0.0)))
		stamina = minf(stamina, MAX_STAMINA)

func _bar_grow() -> Vector2:
	return Vector2.ZERO if _lv_on() else Vector2(maxf(0.0, max_hp - BASE_HP), maxf(0.0, MAX_STAMINA - CFG.max_stamina))

# ───── ПОДЕЛКИ ─────

# без уровней вещь из металла делается сразу под те земли, где этот металл нужен
func _recipe_make(r: RecipeDef) -> Dictionary:
	_bd_least = _bd_need(r)
	var it := super(r)
	_bd_least = 0
	return it

func _craft_row(r: RecipeDef) -> Dictionary:
	_bd_least = _bd_need(r)
	var row := super(r)
	_bd_least = 0
	return row

func _bd_need(r: RecipeDef) -> int:
	var at := _gear().foe_level
	return 0 if _lv_on() or at.is_empty() or r.basic and r.metal_word == "" and r.gives != 8 else at[clampi(r.rarity, 0, at.size() - 1)]

func _craft_lvl() -> int:
	return maxi(super(), _bd_least)

# ───── ЧТО НАПИСАНО ─────

func _gear_shown(it: Dictionary) -> Dictionary:
	var o := super(it)
	var w := _wear(it)
	if w == Vector2.ZERO:
		return o
	if is_same(o, it):
		o = it.duplicate()
	o["wear"] = w
	return o

func _item_desc(it: Dictionary) -> String:
	var w := _wear(it)
	if w == Vector2.ZERO:
		return super(it)
	var o := it.duplicate()
	o["wear"] = w
	o["hp"] = float(it.get("hp", 0.0)) + w.x
	return super(o).replace("\nЦена ", "\nST +%d\nЦена " % int(w.y))

func _worn_hp(it: Dictionary) -> float:
	return super(it) + _wear(it).x

# отряд сменился или друг вырос
func _car_frame(delta: float) -> void:
	super(delta)
	_bd_t += delta
	if _bd_t < 0.5 or player == null or _lv_on():
		return
	_bd_t = 0.0
	var sig := str(_pal_sum())
	if sig != _bd_sig:
		_bd_sig = sig
		_recalc()
