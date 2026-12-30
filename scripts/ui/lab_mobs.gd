extends RefCounted
## Пульт → «Мир» → «Враги» → «★ Враги по биомам»: кто бродит в каждом биоме, одним списком, и откуда взялся.
## Свой список биома — field_mobs. Пуст — ходят враги «по удалённости от старта» (config/zones → mobs), они внизу этой же страницы.
## Сколько стай: packs биома, −1 — по удалённости. Эти поля больше нигде не показываются (lab_world.gd → owner_of).

const PAGE := "★ Враги по биомам"
const BIOMES := "res://config/surface_biomes/"
const ZONES := "res://config/zones/"
const W := "res://config/world.tres"

static func has(path: String, nm: String) -> bool:
	return path.begins_with(BIOMES) and nm in ["field_mobs", "camp_kinds", "packs"] or path.begins_with(ZONES) and nm in ["mobs", "packs", "from"]

## есть ли биом в мире, где сейчас герой, и будет ли в новых. Словами
static func status(w: Control, b: SurfaceBiomeDef, path: String) -> String:
	var out := here(w, b)
	if w._maker.start_biome() == b:
		out += "В новых мирах он будет: с него начинается мир."
	elif w._maker.has_biome(path):
		out += "В новых мирах он будет."
	else:
		out += "В новых мирах его не будет." + (" Этот мир создан по прежним правилам и не меняется." if part(w, b) > 0.0 else "")
	return out

# какую часть мира занимает: 0 — его нет
static func part(w: Control, b: SurfaceBiomeDef) -> float:
	var g: Node = w.g
	var i: int = g._surf_biomes().find(b)
	return float(g.surf_bmap.count(i)) / maxf(1.0, float(g.surf_bmap.size())) if i >= 0 and g.surface else 0.0

static func here(w: Control, b: SurfaceBiomeDef) -> String:
	var g: Node = w.g
	if not g.surface or g.try_biome != null:
		return ""
	var p := part(w, b)
	if p <= 0.0:
		return "В этом мире его нет. "
	return "В этом мире он есть: %d%% земли%s. " % [maxi(1, roundi(p * 100.0)), ", здесь начало" if g._surf_biomes()[0] == b else ""]

static func fill(w: Control, rows: Control) -> void:
	var ui: Control = w.ui
	var g: Node = w.g
	if g.surface and g.try_biome == null:
		_near(w, rows)
	w._off_boxes([[W, "on_packs"]] if not w.val(W, "on_packs") else [], "стай в полях нет, кто бы ни стоял в списках")
	rows.add_child(w.how_many(W + "|mob_density"))
	var zs := _zones(w)
	var all: Array = Game._list_res(BIOMES.trim_suffix("/"))
	var rank := func(p: String) -> int: return 0 if part(w, load(p)) > 0.0 else 1 if w._maker.has_biome(p) else 2
	var me: SurfaceBiomeDef = g._surf_biome_at(g._cell_of(g.player.global_position)) if g.surface else null
	all.sort_custom(func(a: String, b: String) -> bool: return load(a) == me and load(b) != me)      # где стоишь — первым
	for r in 3:
		for path: String in all:
			if rank.call(path) == r:
				_biome(w, rows, path, zs)
	rows.add_child(ui._label("Враги по удалённости от старта", 17))
	rows.add_child(ui._note("Ходят в тех биомах, у которых своего списка нет: чем дальше от старта, тем ниже список."))
	for z: String in zs:
		rows.add_child(w._row(z, w._prop(z, "from"), "Начиная с какой доли пути до края мира (0 — от самого старта)"))
		rows.add_child(w._row(z, w._prop(z, "mobs"), "Кто ходит"))
		rows.add_child(w._row(z, w._prop(z, "packs"), "Сколько стай"))
		rows.add_child(HSeparator.new())
	rows.add_child(ui._label("Другие враги", 17))
	for x: Array in [["Логова зон: кто там живёт →", "res://config/lairs/"], ["Поляны с монстрами →", "res://config/glades/"], ["Ночные чудища →", "res://config/night_mobs/"]]:
		var i: int = w._topics.find_custom(func(t: Array) -> bool: return t[1] == x[1] and t[2] == "")
		if i >= 0:
			rows.add_child(ui._button(x[0], func() -> void: w._open(i, "")))

# земли по порядку от старта
static func _zones(w: Control) -> Array:
	var zs: Array = Game._list_res(ZONES.trim_suffix("/")).filter(func(p: String) -> bool: return w.val(p, "enabled"))
	zs.sort_custom(func(a: String, b: String) -> bool: return w.val(a, "from") < w.val(b, "from"))
	return zs

static func _names(ids: Array) -> String:
	var out: Array[String] = []
	for id: String in ids:
		var t := String(Game.enemy_defs[id].title) if Game.enemy_defs.has(id) else id
		if not out.has(t):
			out.append(t)
	return ", ".join(out)

static func _biome(w: Control, rows: Control, path: String, zs: Array) -> void:
	var ui: Control = w.ui
	var b := load(path) as SurfaceBiomeDef
	rows.add_child(ui._label(w._title(path), 17))
	rows.add_child(ui._note(status(w, b, path)))
	var own: Array = w.val(path, "field_mobs")
	var none: bool = int(w.val(path, "packs")) == 0
	if none:
		rows.add_child(ui._note("Стай здесь нет. Прийти могут только засада на посылку и логово зоны."))
		rows.add_child(ui._button("Вернуть врагов", func() -> void:
			w.put(path, "packs", -1)
			w.fill.call_deferred()))
	else:
		if own.is_empty():
			var ids: Array = []
			for z: String in zs:
				ids.append_array(w.val(z, "mobs"))
			rows.add_child(ui._note("Своего списка нет, поэтому ходят враги по удалённости от старта (внизу страницы): %s." % _names(ids)))
		rows.add_child(w._row(path, w._prop(path, "field_mobs"), "Кто ходит: свой список биома"))
		rows.add_child(w._row(path, w._prop(path, "packs"), "Сколько стай (−1 — как по удалённости)"))
		rows.add_child(ui._button("Никого здесь", func() -> void:
			w.put(path, "packs", 0)
			w.fill.call_deferred()))
	if w.val(W, "on_camps"):
		rows.add_child(w._row(path, w._prop(path, "camp_kinds"), "Кто в лагерях и руинах"))
	rows.add_child(HSeparator.new())

# кто живой рядом с героем и из какого списка
static func _near(w: Control, rows: Control) -> void:
	var g: Node = w.g
	var ui: Control = w.ui
	var at: Vector3 = g.player.global_position
	var b: SurfaceBiomeDef = g._surf_biome_at(g._cell_of(at))
	rows.add_child(ui._label("Здесь и сейчас: %s" % b.title, 17))
	var by := {}                  # откуда → имена
	var seen := []
	var add := func(why: String, e: Dictionary) -> void:
		if float(e["hp"]) <= 0.0 or not is_instance_valid(e["node"]) or (e["node"] as Node3D).global_position.distance_to(at) > 90.0:
			return
		seen.append(e["node"])
		if not by.has(why):
			by[why] = []
		if not by[why].has(String(e["name"])):
			by[why].append(String(e["name"]))
	for rec: Dictionary in g._packs_live:
		var why := "свой список этого биома"
		if rec.has("glade"):
			why = "логово зоны" if (rec["glade"] as Dictionary).has("realm") else "поляна с монстрами"
		elif rec.has("guard"):
			why = "засада на пути посылки"
		else:
			var there: SurfaceBiomeDef = g._surf_biome_at(g._cell_of(rec["at"]))
			why = "враги по удалённости от старта" if there.field_mobs.is_empty() else "список биома «%s»" % there.title
		for e: Dictionary in rec["live"]:
			add.call(why, e)
	for e: Dictionary in g.enemies:
		if not seen.has(e["node"]) and not e.has("friend"):
			add.call("ночью" if e.has("night") else "другое: пещера, событие или задание", e)
	if by.is_empty():
		rows.add_child(ui._note("Рядом, в 90 метрах, врагов нет."))
	for why: String in by:
		rows.add_child(ui._note("Рядом: %s. Откуда: %s." % [", ".join(by[why]), why]))
