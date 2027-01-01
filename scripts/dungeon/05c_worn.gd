extends "res://scripts/dungeon/05b_icons.gd"
# ГЛУБИНЫ · подземелье · НАДЕТОЕ ВИДНО НА ГЕРОЕ: какие вещи показать и когда переодеть
# Цепочка файлов: 01_data → … → 05b_icons → 05c_worn → 06_inventory → … → dungeon.gd (каждый расширяет предыдущий).
#
# Шьёт вещи по фигуре scripts/common/worn_vox.gd, настройки — config/worn.tres и config/worn/<модель>.tres.
# Новой вещи ничего писать не надо: какая модель у неё на иконке, та и на герое. Как рисовать — ВЕЩИ_НА_ГЕРОЕ.md.

const WORN_SLOTS := ["head", "body", "feet", "amulet"]
var _worn_wait := false

## что сейчас видно на герое: [{"slot", "model", "ov"}] — для HeroVox.apply (мета "worn" у модели)
func _worn_list() -> Array:
	var out := []
	var c := WornVox.all()
	if c == null or not c.enabled or scr == "create":   # при создании выбирают внешность: её вещи не прячут
		return out
	for s: String in WORN_SLOTS:
		var it: Dictionary = equip.get(s, {})
		if it.is_empty() or not c.get(s):
			continue
		var nm := ""
		for q: String in _icon_names(it):
			if q != "" and IconVox.has_model(q):
				nm = q
				break
		if nm == "":
			nm = WornVox.PLAIN[s]
		if WornVox.def_of(nm).show:
			out.append({"slot": s, "model": nm, "ov": {} if it.has("look") else it.get("ov", {})})
	return out

# перед HeroVox.apply: сказать модели, что надето
func _worn_put(model: Node) -> void:
	var l := _worn_list()
	model.set_meta("worn", l)
	model.set_meta("worn_sig", hash(l))   # отметка у каждой модели своя: кукла в инвентаре переодевается раньше героя
	model.set_meta("hero_self", true)   # это сам герой: ему можно модель из файла (VrmHero)
	model.set_meta("look", call("_hero_look"))
	Audio.voice_who = _voice_who(call("_hero_look"), VrmHero.want(model))

# чей голос у героя: 0 — молчит, 1 — девушка, 2 — парень, 3 — писклявый аниме. Выбранный при создании важнее вида; doll — модель из файла .vrm
func _voice_who(d: HeroLookDef, doll: String) -> int:
	if d != null and d.voice > 0:
		return [0, 1, 2, 0, 3][clampi(d.voice, 0, 4)]   # по порядку списка в HeroLookDef.voice
	if doll == HeroMaker.NAME:
		return 1 + d.mk_sex
	if doll != "":
		return 2 if AnimeBody.conf().men.has(doll) else 1
	return 1 if d != null and (d.skirt or d.hair_style in [2, 3, 4, 5, 6, 8]) else 2

# надели, сняли, нашли: переодеть, если видимое поменялось (зовёт _recalc; за кадр — один раз)
func _worn_check() -> void:
	if _worn_wait:
		return
	_worn_wait = true
	(func() -> void:
		_worn_wait = false
		var model := tp_root.get_node_or_null("Model") if tp_root != null and is_instance_valid(tp_root) else null
		if model != null and hash(_worn_list()) != int(model.get_meta("worn_sig", 0)):
			call("_hero_relook")).call_deferred()

# имя аниме-модели вещи (models/anime_gear), «» — нет
func _anime_name(it: Dictionary) -> String:
	for q: String in _icon_names(it):
		if AnimeGear.has(q):
			return q
	return ""

# поправили посадку или модель вещи
func _worn_hot() -> void:
	WornVox.reset()
	AnimeGear.reset()
	call("_hero_relook")
