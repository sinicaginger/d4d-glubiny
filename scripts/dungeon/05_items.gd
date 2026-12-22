extends "res://scripts/dungeon/04_init_art.gd"
# ГЛУБИНЫ · подземелье · оружие, броня, реликвии, зелья
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── ПРЕДМЕТЫ ─────────────────────────

func _adj(word: String, g: String) -> String:
	if g == "m":
		return word
	if g == "p":
		if word.ends_with("ий") or word.ends_with("ый") or word.ends_with("ой"):
			return word.substr(0, word.length() - 2) + ("ие" if word.ends_with("ий") else "ые")
		return word
	var stem := word.substr(0, word.length() - 2)
	if word.ends_with("ий") and not word.ends_with("кий") and not word.ends_with("гий"):
		return stem + ("яя" if g == "f" else "ее")
	return stem + ("ая" if g == "f" else "ое")

func _tier_bonus() -> int:
	return 0

# редкость вещи; после 4 обычных подряд следующая будет не ниже редкой (жалость)
func _roll_rarity(bonus: int) -> int:
	var r := randf() + float(bonus) * 0.14 + float(floor_level - 1) * 0.05 + float(_tier_bonus()) * 0.06 + float(S.get("luck", 0.0))
	var rar := 0
	if r > 1.08:
		rar = 3
	elif r > 0.9:
		rar = 2
	elif r > 0.6:
		rar = 1
	if rar >= 2:
		rarity_pity = 0
	else:
		rarity_pity += 1
		if rarity_pity >= 5:
			rarity_pity = 0
			rar = 2
	return rar

# оружие другого типа, чем в руках (ближний бой → лук или посох и наоборот)
func _make_weapon_unlike(held_w: Dictionary, rar: int) -> Dictionary:
	var t := String(held_w.get("type", ""))
	var w := _make_weapon(rar)
	for k in range(12):
		if String(w.get("type", "")) != t:
			break
		w = _make_weapon(rar)
	return w

func _power() -> float:
	return 1.0 + 0.16 * float(floor_level - 1)

func _make_weapon(rar: int, kind := "") -> Dictionary:
	var m := _power() + 0.22 * float(rar)
	var w: Array[Dictionary] = [
		{"n": "Кинжал", "g": "m", "icon": "dagger", "type": "melee", "dmg": 5.0, "cd": 0.45, "reach": 2.3, "stam": 7.0, "arc": 0.55},
		{"n": "Рапира", "g": "f", "icon": "sword", "type": "melee", "dmg": 6.0, "cd": 0.5, "reach": 2.9, "stam": 8.0, "arc": 0.75},
		{"n": "Меч", "g": "m", "icon": "sword", "type": "melee", "dmg": 8.0, "cd": 0.72, "reach": 2.7, "stam": 12.0, "arc": 0.45},
		{"n": "Топор", "g": "m", "icon": "axe", "type": "melee", "dmg": 12.0, "cd": 1.0, "reach": 2.6, "stam": 17.0, "arc": 0.35},
		{"n": "Булава", "g": "f", "icon": "mace", "type": "melee", "dmg": 10.0, "cd": 0.88, "reach": 2.5, "stam": 15.0, "arc": 0.45, "stun": 0.5},
		{"n": "Молот", "g": "m", "icon": "hammer", "type": "melee", "dmg": 16.0, "cd": 1.3, "reach": 2.6, "stam": 24.0, "arc": 0.3, "stun": 0.8},
		{"n": "Копьё", "g": "n", "icon": "spear", "type": "melee", "dmg": 9.0, "cd": 0.82, "reach": 3.5, "stam": 13.0, "arc": 0.8},
		{"n": "Короткий лук", "g": "m", "icon": "bow", "type": "bow", "dmg": 6.0, "cd": 0.7, "stam": 6.0, "speed": 26.0},
		{"n": "Длинный лук", "g": "m", "icon": "bow", "type": "bow", "dmg": 10.0, "cd": 1.1, "stam": 10.0, "speed": 34.0, "pierce": 1},
		{"n": "Арбалет", "g": "m", "icon": "crossbow", "type": "bow", "dmg": 15.0, "cd": 1.6, "stam": 8.0, "speed": 42.0, "pierce": 1},
		{"n": "Посох огня", "g": "m", "icon": "staff", "type": "magic", "elem": "fire", "dmg": 10.0, "cd": 1.0, "mana": 12.0, "speed": 15.0},
		{"n": "Посох льда", "g": "m", "icon": "staff", "type": "magic", "elem": "ice", "dmg": 7.0, "cd": 0.6, "mana": 7.0, "speed": 20.0},
		{"n": "Посох молний", "g": "m", "icon": "staff", "type": "magic", "elem": "bolt", "dmg": 9.0, "cd": 0.8, "mana": 10.0, "speed": 40.0},
		{"n": "Жезл тьмы", "g": "m", "icon": "wand", "type": "magic", "elem": "dark", "dmg": 5.0, "cd": 0.38, "mana": 5.0, "speed": 14.0},
		{"n": "Жезл искр", "g": "m", "icon": "wand", "type": "magic", "elem": "spark", "dmg": 3.5, "cd": 0.5, "mana": 6.0, "speed": 22.0},
		{"n": "Сабля", "g": "f", "icon": "sword", "type": "melee", "dmg": 7.0, "cd": 0.55, "reach": 2.7, "stam": 9.0, "arc": 0.4, "tint": Color(0.95, 0.85, 0.5)},
		{"n": "Двуручный меч", "g": "m", "icon": "sword", "type": "melee", "dmg": 14.0, "cd": 1.15, "reach": 3.1, "stam": 20.0, "arc": 0.2, "tint": Color(0.6, 0.6, 0.7)},
		{"n": "Коса", "g": "f", "icon": "axe", "type": "melee", "dmg": 11.0, "cd": 1.05, "reach": 3.2, "stam": 18.0, "arc": 0.05, "tint": Color(0.5, 0.5, 0.55)},
		{"n": "Кистень", "g": "m", "icon": "mace", "type": "melee", "dmg": 12.0, "cd": 0.95, "reach": 2.9, "stam": 16.0, "arc": 0.35, "stun": 0.6, "tint": Color(0.45, 0.45, 0.5)},
		{"n": "Метательные ножи", "g": "p", "icon": "dagger", "type": "bow", "dmg": 4.0, "cd": 0.45, "stam": 5.0, "speed": 24.0, "fan": 3, "noammo": true},
		{"n": "Посох яда", "g": "m", "icon": "staff", "type": "magic", "elem": "poison", "dmg": 5.0, "cd": 0.55, "mana": 6.0, "speed": 18.0},
		{"n": "Посох крови", "g": "m", "icon": "staff", "type": "magic", "elem": "blood", "dmg": 7.0, "cd": 0.65, "mana": 8.0, "speed": 26.0},
		{"n": "Посох бури", "g": "m", "icon": "staff", "type": "magic", "elem": "storm", "dmg": 12.0, "cd": 1.3, "mana": 16.0, "speed": 10.0},
		{"n": "Кнут", "g": "m", "icon": "spear", "type": "melee", "dmg": 5.0, "cd": 0.6, "reach": 4.2, "stam": 8.0, "arc": 0.85, "push": 0.2, "tint": Color(0.5, 0.33, 0.2)},
		{"n": "Глефа", "g": "f", "icon": "spear", "type": "melee", "dmg": 11.0, "cd": 1.05, "reach": 3.7, "stam": 17.0, "arc": 0.1, "tint": Color(0.7, 0.7, 0.75)},
		{"n": "Катана", "g": "f", "icon": "sword", "type": "melee", "dmg": 8.0, "cd": 0.5, "reach": 2.8, "stam": 10.0, "arc": 0.5, "crit": 0.12, "tint": Color(0.85, 0.85, 0.95)},
		{"n": "Кирка", "g": "f", "icon": "axe", "type": "melee", "dmg": 8.0, "cd": 0.9, "reach": 2.4, "stam": 12.0, "arc": 0.45, "dig": 2.4, "tint": Color(0.6, 0.6, 0.62)},
		{"n": "Секира", "g": "f", "icon": "axe", "type": "melee", "dmg": 13.0, "cd": 1.4, "reach": 2.6, "stam": 26.0, "arc": -1.0, "push": 1.6, "tint": Color(0.55, 0.3, 0.25)},
		{"n": "Праща", "g": "f", "icon": "orb", "type": "bow", "dmg": 5.0, "cd": 0.75, "stam": 6.0, "speed": 20.0, "noammo": true, "stun": 0.4},
		{"n": "Духовая трубка", "g": "f", "icon": "wand", "type": "bow", "dmg": 2.5, "cd": 0.5, "stam": 4.0, "speed": 30.0, "noammo": true, "poison": true}]
	var t: Dictionary = w[randi() % w.size()]
	if kind != "":
		for c: Dictionary in w:
			if String(c["n"]) == kind:
				t = c
	var it: Dictionary = {"slot": "weapon", "rarity": rar}
	it.merge(t)
	it["dmg"] = snappedf(float(t["dmg"]) * m, 0.1)
	var typ: String = t["type"]
	var mats: Array[String] = ["Ржавый", "Железный", "Стальной", "Мифриловый"]
	if typ == "magic":
		mats = ["Кривой", "Резной", "Рунный", "Древний"]
		var ec: Color = ELEM[t["elem"]]
		it["ov"] = {"O": ec, "L": ec.lightened(0.7)}
	elif String(t["n"]) == "Метательные ножи":
		mats = ["Ржавые", "Железные", "Стальные", "Мифриловые"]
		it["ov"] = (METALS[rar] as Dictionary).duplicate()
	elif typ == "bow":
		mats = ["Простой", "Охотничий", "Эльфийский", "Древний"]
		var woods := [Color(0.55, 0.38, 0.22), Color(0.6, 0.4, 0.2), Color(0.75, 0.75, 0.6), Color(0.9, 0.7, 0.3)]
		it["ov"] = {"H": woods[rar], "W": (woods[rar] as Color).lightened(0.2)}
	else:
		var mt: Dictionary = METALS[rar]
		it["ov"] = mt.duplicate()
		if t.has("tint"):
			it["ov"]["H"] = t["tint"]
		if String(t["n"]) == "Рапира":
			it["ov"]["G"] = Color(0.9, 0.9, 0.95)
	it["name"] = _adj(mats[rar], String(t["g"])) + " " + String(t["n"]).to_lower()
	if String(t["g"]) == "p":
		it["name"] = mats[rar] + " " + String(t["n"]).to_lower()
	_add_affix(it, rar)
	# зачарованный клинок
	if typ == "melee" and rar >= 1 and randf() < 0.18 + 0.12 * float(rar):
		var ek: Array = ENCH.keys()
		var el: String = ek[randi() % ek.size()]
		it["ench"] = el
		it["name"] = _adj(String(ENCH[el]), String(t["g"])) + " " + String(t["n"]).to_lower()
		it["ov"]["W"] = (ELEM[el] as Color).lightened(0.4)
	# случайный модификатор: из-за них два одинаковых меча играются по-разному
	if randf() < 0.35 + 0.2 * float(rar):
		_weapon_mod(it, String(t["g"]))
	it["value"] = int(18.0 * m * (1.0 + float(rar) * 1.6))
	return it

const WEAPON_MODS := {
	"heavy": ["Тяжёлый", "урон ×1.35, медленнее, сильно отбрасывает"],
	"quick": ["Быстрый", "бьёт на 25% чаще, но слабее"],
	"vamp": ["Вампирский", "вампиризм 6%"],
	"boom": ["Взрывной", "каждый 4-й удар взрывается"],
	"chain": ["Грозовой", "молния перескакивает на соседей"],
	"cursed": ["Проклятый", "урон ×1.6, но −10 здоровья"],
	"long": ["Длинный", "дальше бьёт и летит"],
	"sharp": ["Острый", "+10% крита"],
	"push": ["Таранный", "отшвыривает врагов в стены и пропасти"],
	"digger": ["Шахтёрский", "рушит стены втрое лучше"],
	"multi": ["Многозарядный", "+2 снаряда веером"],
	"pierce": ["Пронзающий", "пробивает врагов насквозь"],
}

func _weapon_mod(it: Dictionary, g: String) -> void:
	var typ: String = it.get("type", "melee")
	var pool: Array = ["heavy", "quick", "vamp", "boom", "chain", "cursed", "long", "sharp"]
	if typ == "melee":
		pool += ["push", "push", "digger"]
	else:
		pool += ["multi", "pierce"]
	var mid: String = pool[randi() % pool.size()]
	it["mod"] = mid
	match mid:
		"heavy":
			it["dmg"] = snappedf(float(it["dmg"]) * 1.35, 0.1)
			it["cd"] = float(it["cd"]) * 1.25
			it["push"] = float(it.get("push", 1.0)) * 1.8
		"quick":
			it["dmg"] = snappedf(float(it["dmg"]) * 0.85, 0.1)
			it["cd"] = float(it["cd"]) * 0.75
		"vamp": it["steal"] = float(it.get("steal", 0.0)) + 0.06
		"boom": it["boom"] = 4
		"chain": it["chain"] = true
		"cursed":
			it["dmg"] = snappedf(float(it["dmg"]) * 1.6, 0.1)
			it["hp"] = float(it.get("hp", 0.0)) - 10.0
		"long":
			if it.has("reach"):
				it["reach"] = float(it["reach"]) + 0.7
			if it.has("speed"):
				it["speed"] = float(it["speed"]) * 1.35
		"sharp": it["crit"] = float(it.get("crit", 0.0)) + 0.1
		"push": it["push"] = float(it.get("push", 1.0)) * 2.5
		"digger": it["dig"] = float(it.get("dig", 1.0)) * 3.0
		"multi": it["fan"] = int(it.get("fan", 1)) + 2
		"pierce": it["pierce"] = int(it.get("pierce", 0)) + 1
	it["name"] = _adj(String(WEAPON_MODS[mid][0]), g) + " " + String(it["name"]).to_lower()

func _make_arrows(n := 10) -> Dictionary:
	return {"slot": "ammo", "name": "Стрелы", "rarity": 0, "count": n, "icon": "arrows", "ov": {}, "value": 1}

func _make_bombs(n := 1) -> Dictionary:
	return {"slot": "bomb", "name": "Бомба", "rarity": 1, "count": n, "icon": "bomb", "ov": {}, "value": 12}

func _bomb_count() -> int:
	var n := 0
	for it: Dictionary in inv:
		if not it.is_empty() and String(it["slot"]) == "bomb":
			n += int(it["count"])
	return n

func _arrow_count() -> int:
	var n := 0
	for it: Dictionary in inv:
		if not it.is_empty() and String(it["slot"]) == "ammo":
			n += int(it["count"])
	return n

func _make_rope(n: int) -> Dictionary:
	return {"slot": "rope", "name": "Верёвка", "rarity": 0, "count": n, "icon": "rope", "ov": {}, "value": 6}

func _take_one(slot: String) -> bool:
	for i in inv.size():
		var it: Dictionary = inv[i]
		if not it.is_empty() and String(it["slot"]) == slot:
			it["count"] = int(it["count"]) - 1
			if int(it["count"]) <= 0:
				inv[i] = {}
			return true
	return false

func _add_affix(it: Dictionary, rar: int) -> void:
	if rar < 2:
		return
	var extras: Array[String] = ["crit", "hp", "speed", "steal"]
	match extras[randi() % extras.size()]:
		"crit": it["crit"] = float(it.get("crit", 0.0)) + 0.05
		"hp": it["hp"] = float(it.get("hp", 0.0)) + 6.0
		"speed": it["speed_b"] = float(it.get("speed_b", 0.0)) + 0.06
		"steal": it["steal"] = float(it.get("steal", 0.0)) + 0.04

func _make_item(slot: String, bonus := 0) -> Dictionary:
	var rar := _roll_rarity(bonus)
	if slot == "weapon":
		return _make_weapon(rar)
	var m := _power() + 0.22 * float(rar)
	var it: Dictionary = {"slot": slot, "rarity": rar}
	match slot:
		"shield":
			var s: Array[Dictionary] = [
				{"n": "Баклер", "block": 0.6, "angle": 65.0, "smult": 1.0, "slow": 0.8, "armor": 1.0},
				{"n": "Деревянный щит", "block": 0.75, "angle": 80.0, "smult": 1.25, "slow": 0.65, "armor": 1.0},
				{"n": "Железный щит", "block": 0.88, "angle": 85.0, "smult": 1.0, "slow": 0.6, "armor": 2.0},
				{"n": "Башенный щит", "block": 1.0, "angle": 105.0, "smult": 0.8, "slow": 0.45, "armor": 3.0}]
			var ts: Dictionary = s[randi() % s.size()]
			it.merge(ts)
			it["block"] = minf(1.0, float(ts["block"]) + 0.03 * float(rar))
			it["smult"] = float(ts["smult"]) * (1.0 - 0.1 * float(rar))
			it["armor"] = snappedf(float(ts["armor"]) * m, 0.1)
			var sn: String = ts["n"]
			it["name"] = sn if rar == 0 else (["", "Крепкий", "Окованный", "Зачарованный"][rar] + " " + sn.to_lower())
			_shield_look(it)
		"head", "body", "feet":
			var opts: Dictionary = {
				"head": [{"n": "Капюшон", "g": "m", "armor": 1.0}, {"n": "Шлем", "g": "m", "armor": 2.5}, {"n": "Шапель", "g": "f", "armor": 2.0, "crit": 0.03}],
				"body": [{"n": "Стёганка", "g": "f", "armor": 2.5}, {"n": "Кольчуга", "g": "f", "armor": 4.5}, {"n": "Латы", "g": "p", "armor": 7.0, "speed_b": -0.06}],
				"feet": [{"n": "Сапоги", "g": "p", "armor": 1.0, "speed_b": 0.04}, {"n": "Поножи", "g": "p", "armor": 2.5}, {"n": "Сапоги-скороходы", "g": "p", "armor": 0.5, "speed_b": 0.12}]}
			var arr: Array = opts[slot]
			var ta: Dictionary = arr[randi() % arr.size()]
			it.merge(ta)
			it["armor"] = snappedf(float(ta["armor"]) * m, 0.1)
			var adjs: Array[String] = ["Потёртый", "Крепкий", "Добротный", "Королевский"]
			it["name"] = _adj(adjs[rar], String(ta["g"])) + " " + String(ta["n"]).to_lower()
			it["icon"] = {"head": "helmet", "body": "chest", "feet": "boots"}[slot]
			it["ov"] = (ARMOR_TINT[rar] as Dictionary).duplicate()
			if slot == "feet":
				it["ov"] = {"W": (ARMOR_TINT[rar]["W"] as Color), "B": (ARMOR_TINT[rar]["B"] as Color), "G": (ARMOR_TINT[rar]["B"] as Color).darkened(0.4)}
		"ring":
			var rr: Array[Dictionary] = [{"n": "Кольцо силы", "dmgp": 0.1, "c": Color(0.95, 0.3, 0.3)}, {"n": "Кольцо жизни", "hp": 8.0, "c": Color(0.3, 0.95, 0.4)}, {"n": "Кольцо точности", "crit": 0.07, "c": Color(0.4, 0.7, 1.0)}]
			var tr: Dictionary = rr[randi() % rr.size()]
			it.merge(tr)
			for k: String in ["dmgp", "hp", "crit"]:
				if it.has(k):
					it[k] = snappedf(float(it[k]) * m, 0.01)
			it["name"] = String(tr["n"]) + (" +%d" % rar if rar > 0 else "")
			it["icon"] = "ring"
			it["ov"] = {"R": tr["c"]}
			it.erase("c")
		"amulet":
			var aa: Array[Dictionary] = [{"n": "Амулет мага", "mana_b": 25.0, "c": Color(0.4, 0.5, 1.0)}, {"n": "Амулет стойкости", "sregen": 5.0, "c": Color(1.0, 0.8, 0.3)}, {"n": "Клык вампира", "steal": 0.06, "c": Color(0.85, 0.1, 0.2)}]
			var tam: Dictionary = aa[randi() % aa.size()]
			it.merge(tam)
			for k2: String in ["mana_b", "sregen", "steal"]:
				if it.has(k2):
					it[k2] = snappedf(float(it[k2]) * m, 0.01)
			it["name"] = String(tam["n"]) + (" +%d" % rar if rar > 0 else "")
			it["icon"] = "amulet"
			it["ov"] = {"R": tam["c"]}
			it.erase("c")
	_add_affix(it, rar)
	it.erase("n")
	it.erase("g")
	it["value"] = int(18.0 * m * (1.0 + float(rar) * 1.6))
	return it

func _shield_look(it: Dictionary) -> void:
	var b := float(it["block"])
	it["icon"] = "shield"
	if b < 0.7:
		it["ov"] = {"B": Color(0.55, 0.58, 0.65), "W": Color(0.4, 0.42, 0.48), "G": Color(0.8, 0.8, 0.85)}
	elif b < 0.8:
		it["ov"] = {"B": Color(0.55, 0.36, 0.2), "W": Color(0.4, 0.4, 0.45), "G": Color(0.45, 0.3, 0.16)}
	elif b < 0.95:
		it["ov"] = {"B": Color(0.6, 0.62, 0.7), "W": Color(0.35, 0.36, 0.42), "G": Color(0.85, 0.7, 0.3)}
	else:
		it["ov"] = {"B": Color(0.55, 0.15, 0.2), "W": Color(0.85, 0.7, 0.3), "G": Color(0.95, 0.85, 0.5)}

func _make_heal(n := 1) -> Dictionary:
	return {"slot": "heal", "name": "Зелье лечения", "rarity": 0, "count": n, "icon": "potion", "ov": {}, "value": 16}

func _make_potion() -> Dictionary:
	var pc := randi() % POTION_COLORS.size()
	var col: Color = POTION_COLORS[pc][1]
	return {"slot": "potion", "pc": pc, "rarity": 1, "count": 1, "icon": "potion", "ov": {"L": col}, "value": 20}

func _potion_name(it: Dictionary) -> String:
	var pc: int = it["pc"]
	var cname: String = POTION_COLORS[pc][0]
	if identified.has(pc):
		return "%s (%s)" % [POTION_FX[potion_map[pc]][0], cname]
	return "Мутное %s зелье" % cname

func _iname(it: Dictionary) -> String:
	if String(it.get("slot", "")) == "potion":
		return _potion_name(it)
	return String(it.get("name", "?"))

func _random_slot() -> String:
	var pool: Array[String] = ["weapon", "weapon", "weapon", "shield", "head", "body", "body", "feet", "ring", "amulet"]
	return pool[randi() % pool.size()]

func _item_desc(it: Dictionary) -> String:
	if it.is_empty():
		return ""
	var slot: String = it["slot"]
	if slot == "relic":
		return "Реликвия: %s — %s\nЦена %d зол." % [RELICS[it["id"]][0], RELICS[it["id"]][1], int(it["value"])]
	if String(it.get("type", "")) == "builder":
		return "%s — всегда с тобой. Клик левой — кубик туда, куда смотришь (к стене, полу или над пропастью). Держи левую — растёт каменный «червь», веди его взглядом; смотришь вниз — столб поднимает тебя. Правая — убрать кубик: свой или стены, пола, потолка." % it["name"]
	if slot == "umbrella":
		return "Зонтик — держи в руке (хотбар) и зажми правую кнопку или F: раскроется. В прыжке и с обрыва медленно спускаешься без урона от падения; на земле закрывает спереди (%d%% урона), а если раскрыть в миг удара — парирование." % int(round(CFG.umbrella_block * 100.0))
	if slot == "pet":
		return "%s — спутник: летает рядом и освещает дорогу ночью и в пещерах. Носи в слоте «Спутник»." % _iname(it)
	if slot == "rope":
		return "Верёвка ×%d — подойди к краю обрыва, возьми в руку и нажми левую кнопку: верёвка повиснет до низа, по ней можно спуститься и подняться (W/S)." % int(it["count"])
	if slot == "ammo":
		return "Стрелы ×%d — для луков и арбалетов. Выпущенные стрелы часто можно подобрать снова." % int(it["count"])
	if slot == "mat":
		var md: Variant = (call("_materials") as Dictionary).get(String(it.get("id", ""))) if has_method("_materials") else null
		var ds: String = String(md.description) if md != null else ""
		return "%s ×%d — материал.%s Нужен для заданий «Принести» в таверне." % [_iname(it), int(it["count"]), (" " + ds) if ds != "" else ""]
	if slot == "bomb":
		return "Бомба ×%d — G или левая кнопка с бомбой в руке: бросить. Через 1.6 с взрывается, ранит всех рядом (и тебя!) и рушит стены." % int(it["count"])
	if slot == "heal":
		return "Зелье лечения ×%d — восстанавливает %d%% здоровья. Пить: H или левая кнопка с зельем в руке." % [int(it["count"]), int(round(CFG.heal_potion * 100.0))]
	if slot == "potion":
		var pc: int = it["pc"]
		if identified.has(pc):
			return "%s ×%d — %s." % [_potion_name(it), int(it["count"]), POTION_FX[potion_map[pc]][1]]
		return "%s ×%d — неизвестно, что будет. Выпей и узнаешь (возьми в руку цифрой, потом левая кнопка)." % [_potion_name(it), int(it["count"])]
	var lines: Array[String] = []
	lines.append("%s  (%s, %s)" % [it["name"], SLOT_NAMES[slot], RARITY_NAMES[int(it["rarity"])]])
	if it.has("dmg"):
		var typ: String = it.get("type", "melee")
		var tname := "ближний бой"
		if typ == "magic":
			tname = "магия: %s, мана %d" % [ELEM_DESC[it["elem"]], int(it["mana"])]
		elif typ == "bow":
			tname = "стрельба, выносливость %d" % int(it["stam"])
		lines.append("Урон %.1f | Перезарядка %.2f с | %s" % [float(it["dmg"]), float(it["cd"]), tname])
		if it.has("reach"):
			lines.append("Дальность %.1f м | Выносливость за удар %d" % [float(it["reach"]), int(it["stam"])])
		if it.has("stun"):
			lines.append("Оглушает врагов")
		if it.has("pierce"):
			lines.append("Пробивает врагов насквозь")
		if it.has("fan"):
			lines.append("Веер из %d снарядов" % int(it["fan"]))
		if it.has("ench"):
			lines.append("Зачарование: %s" % String(ENCH[it["ench"]]).to_lower())
		if it.has("mod"):
			lines.append("%s: %s" % [WEAPON_MODS[it["mod"]][0], WEAPON_MODS[it["mod"]][1]])
		if typ == "bow" and not it.has("noammo"):
			lines.append("Нужны стрелы (сейчас %d)" % _arrow_count())
	if it.has("block"):
		lines.append("Блок %d%% урона | Угол %d° | Расход выносливости x%.2f" % [int(float(it["block"]) * 100.0), int(it["angle"]), float(it["smult"])])
	if it.has("armor"):
		lines.append("Броня +%.1f" % float(it["armor"]))
	if it.has("hp"):
		lines.append("Здоровье +%d" % int(it["hp"]))
	if it.has("dmgp"):
		lines.append("Урон +%d%%" % int(float(it["dmgp"]) * 100.0))
	if it.has("crit"):
		lines.append("Шанс крита +%d%%" % int(round(float(it["crit"]) * 100.0)))
	if it.has("speed_b"):
		lines.append("Скорость %+d%%" % int(round(float(it["speed_b"]) * 100.0)))
	if it.has("mana_b"):
		lines.append("Мана +%d" % int(it["mana_b"]))
	if it.has("sregen"):
		lines.append("Восст. выносливости +%d/с" % int(it["sregen"]))
	if it.has("steal"):
		lines.append("Вампиризм %d%%" % int(round(float(it["steal"]) * 100.0)))
	lines.append("Цена %d зол." % int(it["value"]))
	return "\n".join(lines)

func _recalc() -> void:
	armor = 0.0
	dmg_bonus = float(S.get("dmg", 0.0))
	crit = 0.03 + float(S.get("crit", 0.0))
	speed_bonus = float(S.get("spd", 0.0))
	lifesteal = float(S.get("steal", 0.0))
	stam_regen_bonus = float(S.get("sregen", 0.0))
	var hp_b := float(S.get("hp", 0.0))
	var mana_b := float(S.get("mana", 0.0))
	for s: String in EQ_SLOTS:
		var it: Dictionary = equip.get(s, {})
		if it.is_empty():
			continue
		armor += float(it.get("armor", 0.0))
		hp_b += float(it.get("hp", 0.0))
		dmg_bonus += float(it.get("dmgp", 0.0))
		crit += float(it.get("crit", 0.0))
		speed_bonus += float(it.get("speed_b", 0.0))
		lifesteal += float(it.get("steal", 0.0))
		stam_regen_bonus += float(it.get("sregen", 0.0))
		mana_b += float(it.get("mana_b", 0.0))
	var w := _weapon()
	crit += float(w.get("crit", 0.0))
	lifesteal += float(w.get("steal", 0.0))
	hp_b += float(w.get("hp", 0.0))
	speed_bonus += float(w.get("speed_b", 0.0))
	if timed.has("speed"):
		speed_bonus += 0.4
	if timed.has("strength"):
		dmg_bonus += 0.5
	if timed.has("stone"):
		armor += 12.0
	armor += float(S.get("armor", 0.0))
	if timed.has("berserk"):
		dmg_bonus += 1.0
	dmg_bonus += float(S.get("trophy", 0)) * 0.01
	var pb := _prog_bonus()   # очки за уровень и умения (12c_progress.gd)
	dmg_bonus += float(pb.get("dmg", 0.0))
	hp_b += float(pb.get("hp", 0.0))
	crit += float(pb.get("crit", 0.0))
	speed_bonus += float(pb.get("spd", 0.0))
	stam_regen_bonus += float(pb.get("sregen", 0.0))
	mana_b += float(pb.get("mana", 0.0))
	armor += float(pb.get("armor", 0.0))
	max_hp = (BASE_HP + float(level - 1) * 5.0 + hp_b) * float(S.get("hpmul", 1.0))
	player_hp = minf(player_hp, max_hp)
	max_mana = BASE_MANA + float(level - 1) * 3.0 + mana_b
	mana = minf(mana, max_mana)
	_note_stats()

# Что изменилось после пересчёта: каждая характеристика — строкой слева («+25% урона», «−5 брони»)
func _stat_snapshot() -> Dictionary:
	return {"урона": [dmg_bonus * 100.0, "%"], "к скорости": [speed_bonus * 100.0, "%"], "брони": [armor, ""],
		"к здоровью": [max_hp, ""], "крит": [crit * 100.0, "%"], "вампиризм": [lifesteal * 100.0, "%"],
		"к скорости атаки": [(float(S.get("rate", 1.0)) - 1.0) * 100.0, "%"]}

func _note_stats() -> void:
	var now := _stat_snapshot()
	if not stat_prev.is_empty():
		for k: String in now:
			var dv := float(now[k][0]) - float(stat_prev[k][0])
			if absf(dv) < 0.5:
				continue
			var txt := "%s%d%s %s" % ["+" if dv > 0.0 else "−", int(round(absf(dv))), String(now[k][1]), k]
			stat_notes.append({"text": txt, "col": Color(0.5, 1.0, 0.55) if dv > 0.0 else Color(1.0, 0.45, 0.4), "t": 3.0})
	stat_prev = now
	while stat_notes.size() > 5:
		stat_notes.pop_front()

func _weapon() -> Dictionary:
	if inv.size() > hot_sel:
		var it: Dictionary = inv[hot_sel]
		if not it.is_empty() and String(it["slot"]) == "weapon":
			return it
	return {"name": "Кулаки", "slot": "weapon", "type": "melee", "dmg": 3.0, "cd": 0.5, "reach": 2.0, "stam": 5.0, "arc": 0.5, "rarity": 0}

func _shield() -> Dictionary:
	# зонтик в руке работает вместо щита (правая кнопка / F — раскрыть)
	if CFG.umbrella and inv.size() > hot_sel:
		var it: Dictionary = inv[hot_sel]
		if not it.is_empty() and String(it["slot"]) == "umbrella":
			return {"name": "Зонтик", "slot": "umbrella", "icon": "umbrella", "ov": {}, "angle": CFG.umbrella_angle,
				"block": CFG.umbrella_block, "smult": 1.0, "slow": 0.8 if player.is_on_floor() else 1.0, "umbrella": true, "rarity": 0}
	return equip.get("shield", {})

# спутник (слот «Спутник»): летающий шарик-фонарик (game_config «Спутник»)
func _make_pet() -> Dictionary:
	var c := CFG.pet_color
	return {"slot": "pet", "name": CFG.pet_name, "rarity": 1, "icon": "orb", "ov": {"O": c, "L": c.lightened(0.6), "D": c.darkened(0.4)},
		"value": 40, "pet": "orb"}

func _make_umbrella() -> Dictionary:
	return {"slot": "umbrella", "name": "Зонтик", "rarity": 1, "icon": "umbrella", "ov": {}, "value": 25}

# зонтик раскрыт (для медленного спуска, а позже — укрытия от кислотного дождя)
func _umbrella_open() -> bool:
	return blocking and bool(_shield().get("umbrella", false))

# ───────────────────────── РЕЛИКВИИ И ЗЕЛЬЯ ─────────────────────────

func _apply_relic(id: String) -> void:
	relics.append(id)
	match id:
		"horn": S["dmg"] = float(S["dmg"]) + 0.25
		"coffee": S["spd"] = float(S["spd"]) + 0.15
		"metronome": S["rate"] = float(S["rate"]) + 0.2
		"mushroom":
			S["hp"] = float(S["hp"]) + 10.0
			_recalc()
			player_hp = minf(max_hp, player_hp + 10.0)
		"needle": S["pierce"] = int(S["pierce"]) + 1
		"rubber": S["bounce"] = int(S["bounce"]) + 2
		"lens": S["homing"] = float(S["homing"]) + 4.0
		"fire": S["burn"] = true
		"ice": S["chill"] = true
		"bomb": S["bomb"] = true
		"triple": S["pel"] = int(S["pel"]) + 2
		"fang": S["steal"] = float(S["steal"]) + 0.08
		"orbs": S["orbs"] = int(S["orbs"]) + 1
		"eye": S["crit"] = float(S["crit"]) + 0.15
		"giant":
			S["big"] = float(S["big"]) + 0.6
			S["dmg"] = float(S["dmg"]) + 0.1
		"chalice":
			S["mana"] = float(S["mana"]) + 30.0
			S["mregen"] = float(S["mregen"]) + 1.0
		"rage": S["rage"] = true
		"clover": S["luck"] = float(S["luck"]) + 0.12
		"feather": S["feather"] = true
		"grimoire": S["grimoire"] = true
		"heart2": S["revive"] = int(S["revive"]) + 1
		"whisper": S["whisper"] = true
		"coin": S["goldm"] = float(S["goldm"]) + 0.5
		"thorns": S["thorns"] = float(S.get("thorns", 0.0)) + 5.0
		"contract":
			S["dmg"] = float(S["dmg"]) + 0.4
			S["hpmul"] = float(S.get("hpmul", 1.0)) * 0.8
		"magnet": S["magnet"] = true
		"hourglass": S["eslow"] = float(S.get("eslow", 0.0)) + 0.15
		"storm": S["storm"] = true
		"venom": S["venom"] = true
		"double": S["double"] = float(S.get("double", 0.0)) + 0.25
		"spirit": S["spirit"] = true
		"crystal": S["crystal"] = float(S.get("crystal", 0.0)) + 2.0
		"tmap":
			S["tmap"] = true
			for it: Dictionary in interacts:
				var c: Vector2i = _cell_of(it["pos"])
				explored[_idx(c.x, c.y)] = 1
		"greed":
			S["goldm"] = float(S["goldm"]) + 1.0
			S["ehp"] = float(S.get("ehp", 0.0)) + 0.25
		"glass":
			S["dmg"] = float(S["dmg"]) + 0.8
			S["hpmul"] = float(S.get("hpmul", 1.0)) * 0.5
		"bloodbath": S["bloodbath"] = true
		"trophy": S["trophy_on"] = true
		"bigheart":
			S["hp"] = float(S["hp"]) + 25.0
			_recalc()
			player_hp = minf(max_hp, player_hp + 25.0)
		"sharp": S["melee"] = float(S.get("melee", 0.0)) + 0.3
		"quiver":
			S["quiver"] = true
			S["pierce"] = int(S["pierce"]) + 1
		"chaos":
			var txt: Array[String] = []
			for k in range(2):
				match randi() % 5:
					0:
						var d := randf_range(-0.2, 0.4)
						S["dmg"] = float(S["dmg"]) + d
						txt.append("урон %+d%%" % int(d * 100.0))
					1:
						var sp := randf_range(-0.1, 0.2)
						S["spd"] = float(S["spd"]) + sp
						txt.append("скорость %+d%%" % int(sp * 100.0))
					2:
						var h := randf_range(-8.0, 16.0)
						S["hp"] = float(S["hp"]) + h
						txt.append("здоровье %+d" % int(h))
					3:
						S["crit"] = float(S["crit"]) + 0.1
						txt.append("крит +10%")
					_:
						S["pel"] = int(S["pel"]) + 1
						txt.append("+1 снаряд")
			_say("Кубик хаоса: " + ", ".join(txt), 3.5)
	_recalc()

func _roll_relic() -> String:
	var pool: Array[String] = []
	for id: String in RELICS.keys():
		if not relics.has(id) or id == "chaos":
			pool.append(id)
	if pool.is_empty():
		return "chaos"
	return pool[randi() % pool.size()]

func _drink(it: Dictionary) -> void:
	var slot: String = it["slot"]
	if slot == "heal":
		if player_hp >= max_hp:
			_say("Здоровье и так полное", 1.0)
			return
		player_hp = minf(max_hp, player_hp + max_hp * CFG.heal_potion)
		_burst(player.global_position + _look_flat(), Color(1.0, 0.3, 0.4), 10, 2.0)
	elif slot == "potion":
		var pc: int = it["pc"]
		var eff: String = potion_map[pc]
		var first := not identified.has(pc)
		identified[pc] = true
		_potion_effect(eff)
		var nm: String = POTION_FX[eff][0]
		_say(("Это было: %s!\n%s" if first else "%s\n%s") % [nm, POTION_FX[eff][1]], 3.0)
	else:
		return
	Audio.play("potion", player.global_position)
	it["count"] = int(it["count"]) - 1
	if int(it["count"]) <= 0:
		for i in inv.size():
			if is_same(inv[i], it):
				inv[i] = {}
	_recalc()

func _potion_effect(eff: String) -> void:
	var pp := player.global_position
	match eff:
		"heal_big": player_hp = max_hp
		"poison": timed["poison"] = 6.0
		"speed": timed["speed"] = 20.0
		"strength": timed["strength"] = 20.0
		"stone": timed["stone"] = 20.0
		"invis":
			timed["invis"] = 15.0
			for e: Dictionary in enemies:
				e["aggro"] = false
		"confuse": timed["confuse"] = 10.0
		"blind": timed["blind"] = 12.0
		"xp": _gain_xp(_xp_need() - xp)
		"gold":
			for k in range(8):
				_drop_gold(pp + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), randi_range(2, 6) * floor_level)
		"fire":
			_burst(pp, Color(1.0, 0.5, 0.15), 30, 8.0)
			for e: Dictionary in enemies.duplicate():
				var en: Node3D = e["node"]
				if en.global_position.distance_to(pp) < 6.0:
					_hit_enemy(e, 15.0 * _power(), en.global_position - pp, 8.0)
					e["burn_t"] = 4.0
		"summon":
			for k in range(3):
				var c := _cell_of(pp) + Vector2i(randi_range(-3, 3), randi_range(-3, 3))
				if _walk(c):
					var _se: Dictionary = _spawn_enemy(_cc(c), ["rat", "spider", "skeleton"][randi() % 3])
					_se["aggro"] = true
		"teleport":
			for t in range(200):
				var c2 := Vector2i(randi_range(1, MAP_W - 2), randi_range(1, MAP_H - 2))
				if _walk(c2) and _wall_neighbors(c2) == 0:
					var p2 := _cc(c2)
					player.position = Vector3(p2.x, 1.0, p2.z)
					break
		"map":
			for i in explored.size():
				if grid[i] != ROCK:
					explored[i] = 1
		"mana":
			mana = max_mana
			timed["mana"] = 20.0
		"regen": timed["regen"] = 12.0
		"berserk": timed["berserk"] = 12.0
		"slowtime": timed["slowtime"] = 10.0
		"maxhp":
			S["hp"] = float(S["hp"]) + 5.0
			_recalc()
			player_hp += 5.0
		"curse":
			var lost := mini(int(sv["gold"]), 20 + floor_level * 5)
			sv["gold"] = int(sv["gold"]) - lost
			run_gold -= lost
			_popup(pp + _look_flat() * 1.5 + Vector3(0, 0.8, 0), "−%d зол." % lost, Color(0.7, 0.5, 0.2))
