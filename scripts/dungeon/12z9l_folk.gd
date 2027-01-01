extends "res://scripts/dungeon/12z9k_throw_things.gd"
# ЖИТЕЛИ ДВУХ РАС (config/folk.tres — FolkDef): стоянки у костра, светлые на полянах, тёмные в мрачных землях.
# Встают последними на готовый мир, места помнит sv["folk"]: {key, at: [[x, y, раса]…]}. Сами люди — тот же сборщик, что и «Свой герой» (HeroMaker),
# живут в общем списке people (07f_surface.gd): фигура есть только рядом с героем.

const FOLK_FILE := "res://config/folk.tres"
# облики: [светлые, тёмные]; чего тут нет — из HeroMaker.RACES и обычного вида. Их немного нарочно: одинаковые люди делят одну собранную модель
const LOOKS := [
	[{"mk_sex": 0, "mk_front": 1, "mk_back": 2, "mk_top": 3, "mk_hair": "e9c46a", "mk_eyes": "4aa37a", "mk_cloth": "f0e6d6", "mk_cloth2": "7fae6a", "mk_smile": 0.3, "mk_bracers": false},
	{"mk_sex": 1, "mk_front": 1, "mk_back": 3, "mk_top": 1, "mk_hair": "a8683a", "mk_eyes": "3f8fd6", "mk_cloth": "5f8f58", "mk_cloth2": "f2ead8", "mk_low": "6b5138", "mk_smile": 0.25, "mk_height": 1.06},
	{"mk_sex": 0, "mk_front": 3, "mk_back": 5, "mk_top": 2, "mk_hair": "f2e2b0", "mk_eyes": "5aa9e0", "mk_cloth": "6fa3c9", "mk_cloth2": "f6f0e2", "mk_low": "7a5c40", "mk_smile": 0.2},
	{"mk_sex": 1, "mk_front": 2, "mk_back": 1, "mk_top": 3, "mk_hair": "d9a24a", "mk_eyes": "6aa84a", "mk_cloth": "e8dcc0", "mk_cloth2": "c9962f", "mk_smile": 0.2, "mk_height": 1.04}],
	[{"mk_sex": 1, "mk_front": 5, "mk_back": 5, "mk_top": 3, "mk_hair": "d8dcf0", "mk_eyes": "b06cff", "mk_skin": "7f88b4", "mk_cloth": "231b33", "mk_cloth2": "5a2140", "mk_height": 1.08},
	{"mk_sex": 0, "mk_front": 4, "mk_back": 5, "mk_top": 1, "mk_neck": 2, "mk_socks": 1, "mk_height": 1.03},
	{"mk_sex": 1, "mk_front": 3, "mk_back": 3, "mk_top": 2, "mk_hair": "3a3550", "mk_eyes": "ffc02e", "mk_skin": "9a93b4", "mk_cloth": "1c1f3a", "mk_cloth2": "4a1626", "mk_height": 1.06},
	{"mk_sex": 0, "mk_front": 2, "mk_back": 4, "mk_top": 3, "mk_hair": "c9cfe6", "mk_eyes": "6fd8ff", "mk_eye_shape": 7, "mk_skin": "8f96bf", "mk_cloth": "2a2f4a", "mk_cloth2": "6d6f8c", "mk_height": 1.04}]]

var folk: Array[Dictionary] = []     # {race, pos, node, words}
var _folk_d: FolkDef = null
var _folk_looks := {}

func _folkd() -> FolkDef:
	if _folk_d == null:
		_folk_d = load(FOLK_FILE) as FolkDef if ResourceLoader.exists(FOLK_FILE) else null
		if _folk_d == null:
			_folk_d = FolkDef.new()
			_folk_d.enabled = false
	return _folk_d

func _surf_car_spawn() -> void:   # после всех
	super()
	_folk_build()

func _folk_land(c: Vector2i) -> String:
	return _surf_biome_at(c).id

func _folk_find() -> Array:
	var d := _folkd()
	var start := _cell_of(_es_from())
	var taken: Array = _busy_cells().map(func(c: Vector2i) -> Array: return [c, 18.0])
	for m: Dictionary in surf_marks:
		taken.append([m["cell"], float(m.get("radius", 5)) + 8.0])
	for s: Dictionary in scraps:
		taken.append([_cell_of(s["o"]), 10.0])
	var by := {}      # земля → клетки
	for y in range(10, MAP_H - 10, 4):
		Loading.tick()
		for x in range(10, MAP_W - 10, 4):
			var c := Vector2i(x, y)
			var land := _folk_land(c)
			if not (land in d.light_lands or land in d.dark_lands) or not _find_free(c) or Vector2(c - start).length() * CELL < d.from_start:
				continue
			if taken.all(func(t: Array) -> bool: return Vector2(c - (t[0] as Vector2i)).length() >= float(t[1])):
				if not by.has(land):
					by[land] = []
				(by[land] as Array).append(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("folk") + int(surf_loc.get("seed", 1))
	var used: Array[Vector2i] = []
	var out: Array = []
	for land: String in d.light_lands + d.dark_lands:
		var spots: Array = by.get(land, [])
		var n := 0
		for q in spots.size():
			if n >= d.per_land:
				break
			var w := rng.randi_range(q, spots.size() - 1)
			var c: Vector2i = spots[w]
			spots[w] = spots[q]
			if _surf_far(c, used, d.gap / CELL) and not _valley_floor(c) and _scr_even(c):
				used.append(c)
				out.append([c.x, c.y, 1 if land in d.dark_lands else 0])
				n += 1
	return out

func _folk_build() -> void:
	folk.clear()
	var d := _folkd()
	if not d.enabled or d.per_land <= 0 or Game.nature_only() or try_biome != null or not HeroMaker.ready():
		return
	var key := str([MAP_W, d.per_land, d.light_lands, d.dark_lands, d.from_start, d.gap])
	if not sv.get("folk") is Dictionary:
		sv["folk"] = {}
	var s: Dictionary = sv["folk"]
	if String(s.get("key", "")) != key:
		s["at"] = _folk_find()
		s["key"] = key
	for a: Array in s["at"]:
		Loading.tick()
		_folk_camp(Vector2i(int(a[0]), int(a[1])), int(a[2]))
	for l: HeroLookDef in _folk_looks.values():      # собираются здесь, на экране загрузки: рядом с героем на это нет времени
		Loading.tick()
		HeroMaker.src(l)
	print("Стоянки людей: %d, жителей %d" % [(s["at"] as Array).size(), folk.size()])

func _folk_camp(c: Vector2i, race: int) -> void:
	var d := _folkd()
	var rng := RandomNumberGenerator.new()   # стоянка всегда одна и та же
	rng.seed = hash([c, int(surf_loc.get("seed", 1)), "folk"])
	var o := _cc(c)
	o.y = _surf_h(o)
	_light_node("fire", o)
	var fire: Dictionary = _fire_all[-1]
	fire["energy"] = float(fire["energy"]) * (d.fire_dark if race == 1 else d.fire_light)
	if race == 1:
		(fire["light"] as OmniLight3D).light_color = (fire["light"] as OmniLight3D).light_color.lerp(Color.WHITE, 0.5)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			surf_props[c + Vector2i(dx, dy)] = "folk"
	var n := clampi(rng.randi_range(mini(d.people.x, d.people.y), maxi(d.people.x, d.people.y)), 1, 4)
	var a0 := rng.randf() * TAU
	var first := rng.randi() % 4
	for i in n:
		var v := Vector2.from_angle(a0 + (float(i) - (n - 1) * 0.5) * 1.05)
		var p := o + Vector3(v.x, 0, v.y) * rng.randf_range(2.1, 2.5)
		p.y = _surf_h(p)
		_folk_person(p, Vector3(-v.x, 0, -v.y), race, (first + i) % 4, rng.randi())

func _folk_person(p: Vector3, face: Vector3, race: int, k: int, word: int) -> void:
	var root := Node3D.new()
	root.position = p
	world_root.add_child(root)
	var body := _static_box(p + Vector3(0, 0.9, 0), Vector3(0.6, 1.8, 0.6))
	body.reparent(root)
	var look := _folk_look(race, k)
	_person_add(root, body, look, face, look.mk_sex == 0)
	people[-1]["see"] = _folkd().see
	var f := {"kind": "folk", "race": race, "pos": p + Vector3(0, 1.0, 0), "node": root, "word": word}
	folk.append(f)
	interacts.append(f)

func _folk_look(race: int, k: int) -> HeroLookDef:
	var key := race * 10 + k
	if not _folk_looks.has(key):
		var l := HeroLookDef.new()
		l.doll = HeroMaker.NAME
		l.set_meta("folk", key)
		for from: Dictionary in [HeroMaker.RACES[race], LOOKS[race][k]]:
			for f: String in from:
				l.set(f, Color(String(from[f])) if from[f] is String else from[f])
		l.mk_race = race
		_folk_looks[key] = l
	return _folk_looks[key]

# ───── РАЗГОВОР ─────

func _interact_text(it: Dictionary) -> String:
	return "[E] Поговорить" if it.get("kind") == "folk" else super(it)

func _interact() -> void:
	if cur_interact.get("kind") != "folk":
		super()
		return
	var w := _folkd().dark_words if int(cur_interact["race"]) == 1 else _folkd().light_words
	if not w.is_empty():
		_say(w[posmod(int(cur_interact["word"]), w.size())], 3.5)
		cur_interact["word"] = int(cur_interact["word"]) + 1
