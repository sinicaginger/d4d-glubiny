extends "res://scripts/dungeon/12s2_wonder_powers.gd"
# ДОБЫЧА ПО СПИСКУ: много простых вещей, у каждой свои места и свои враги. И сундук моделью, с крышкой.
# Общее — config/loot.tres (LootDef), вещи — config/loot/*.tres (LootThingDef), модели сундуков — models/chest (tools/chest_models.py).
# Вещь в рюкзаке обычная, только с тремя ключами: "thing" — имя файла, "look" — модель, "desc" — слова.
# Прыжок, свет, тепло и прочее (LootThingDef «Что даёт») берутся из файла надетой вещи: поправили число — сразу действует.

const LT_FILE := "res://config/loot.tres"
const LT_DIR := "res://config/loot/"
const LT_ODDS := [[1.0, 0.5, 0.15, 0.04], [0.7, 0.9, 0.4, 0.12], [0.3, 0.8, 0.9, 0.4]]   # какой сундук → какая редкость
const LT_FX := {"jump": "Прыжок выше", "fall": "Падать мягче", "swim": "Плывёшь быстрее", "climb": "Карабкаться легче", "cool": "Спасает от жары", "dust": "В пыльную бурю видно и не больно", "air": "Дышать можно и в ядовитом тумане",
	"rain": "Под дождём сухо", "light": "Светит вокруг", "regen": "Раны затягиваются сами", "thorns": "Кто ударил, поранится сам", "gold": "Золота больше", "luck": "Вещи попадаются чаще", "magnet": "Монеты летят к тебе",
	"hide": "Постоишь не шевелясь, и враги тебя теряют", "blink": "Уворот переносит сквозь врагов", "pal": "Выбранный друг сильнее и отдыхает меньше"}

var _lt_c: LootDef
var _lt_list: Array[LootThingDef] = []
var _lt_md := {}
var _lt_t := 0.0
var _lt_sum := {}          # что даёт надетое: слово → сколько
var _lt_here := {}         # какие места есть в этом мире
var _lt_lamp: OmniLight3D
var _lt_mesh := {}         # файл сундука → {box, lid, coins: [сетка, где стоит], hinge, k}

# во сколько раз крупнее выпавшее с врага и из хлама (mob_size в config/loot.tres). Монета моделью везде одна и та же, 13 см
func _pick_k(nd: Node3D) -> float:
	return 1.0 if nd.has_meta("spin") else float(_ltc().mob_size)

func _ltc() -> LootDef:
	if _lt_c == null:
		_lt_c = load(LT_FILE) as LootDef if ResourceLoader.exists(LT_FILE) else null
		if _lt_c == null:
			_lt_c = LootDef.new()
			_lt_c.enabled = false
	return _lt_c

func _lt_things() -> Array[LootThingDef]:
	if _lt_list.is_empty():
		for d: Resource in _dir_res(LT_DIR):
			if d is LootThingDef and d.enabled:
				_lt_list.append(d)
				if d.kind == 0 and IconVox.lies(d.base):
					IconVox.lie[d.icon] = true
	return _lt_list

func _lt_on() -> bool:
	return _ltc().enabled

func _lt_shine() -> bool:
	return _ltc().shine

# ───── СДЕЛАТЬ ВЕЩЬ ─────

func _lt_make(d: LootThingDef) -> Dictionary:
	if d.kind == 7:
		return _lt_supply(d)
	var m := _power() + 0.22 * float(d.rarity)
	var it := {}
	if d.kind == 0:
		var wp := "res://config/weapons/%s.tres" % d.base
		var w := load(wp) as WeaponDef if ResourceLoader.exists(wp) else null
		if w == null:
			push_warning("Вещь %s: нет оружия config/weapons/%s.tres" % [d.id(), d.base])
			return {}
		it = _make_weapon(d.rarity, w.title, true)
		it["dmg"] = snappedf(float(it["dmg"]) * d.power, 0.1)
		it["cd"] = float(it["cd"]) * d.pause
		if d.trick > 0:
			_weapon_mod(it, "m", LootThingDef.TRICKS[d.trick])
		if d.element > 0:
			var el: String = LootThingDef.ELEMS[d.element]
			it["ench"] = el
			if ELEM.has(el) and it.get("ov") is Dictionary:
				it["ov"]["W"] = (ELEM[el] as Color).lightened(0.4)
	else:
		it = {"slot": d.slot(), "rarity": d.rarity, "ov": {}, "value": int(18.0 * m * (1.0 + float(d.rarity) * 1.6)),
			"icon": {1: "shield", 2: "helmet", 3: "chest", 4: "boots", 5: "ring", 6: "amulet"}[d.kind]}
		if d.kind == 1:
			it.merge({"block": d.block, "angle": d.angle, "smult": 1.25 - 0.4 * d.block, "slow": clampf(1.2 - 0.65 * d.block, 0.45, 0.8)})
			_shield_look(it)
	for e: Array in [["armor", d.armor * m, 0.1], ["hp", d.hp * m, 1.0], ["dmgp", d.damage * m, 0.01], ["mana_b", d.mana * m, 1.0],
			["crit", d.crit, 0.01], ["speed_b", d.speed, 0.01], ["steal", d.steal, 0.01], ["sregen", d.stamina, 0.5], ["warm", d.warm, 0.01]]:
		if absf(float(e[1])) > 0.0001:
			it[e[0]] = snappedf(float(it.get(e[0], 0.0)) + float(e[1]), float(e[2]))
	it["name"] = d.title
	it["thing"] = d.id()
	it["look"] = d.icon
	if d.description != "":
		it["desc"] = d.description
	return it

func _lt_supply(d: LootThingDef) -> Dictionary:
	var n := randi_range(mini(d.count.x, d.count.y), maxi(d.count.x, d.count.y))
	match d.stack:
		"arrows": return _make_arrows(n)
		"bomb": return _make_bombs(n)
		"heal": return _make_heal(n)
		"rope": return _make_rope(n)
		"glow": return _make_glow(n) if _glow_def().enabled else {}
		"potion": return _make_potion()
	return _mat_item(d.stack, n)

func _lt_def(id: String) -> LootThingDef:
	for d in _lt_things():
		if d.id() == id:
			return d
	# выключенная вещь новой не попадётся, но у кого есть — работает
	var p := LT_DIR + id + ".tres"
	return load(p) as LootThingDef if id != "" and ResourceLoader.exists(p) else null

func _lt_owned(id: String) -> bool:
	return inv.any(func(it: Dictionary) -> bool: return String(it.get("thing", "")) == id) \
			or equip.values().any(func(it: Dictionary) -> bool: return String(it.get("thing", "")) == id)

# ───── ГДЕ МЫ ─────

# места, которые есть в этом мире: вещь, чьих мест в нём нет, лежит в любых сундуках
func _lt_world() -> Dictionary:
	if _lt_here.is_empty() and surf_bmap.size() == MAP_W * MAP_H:
		var bs := _surf_biomes()
		for i in bs.size():
			if surf_bmap.has(i):
				_lt_here[bs[i].id] = true
		for cv: Dictionary in surf_caves:
			_lt_here[String(cv["loc"])] = true
		if not castles.is_empty():
			_lt_here["keep"] = true
	return _lt_here

## все места, где бывают сундуки: слово → как зовётся (для списка в пульте)
func _lt_place_names() -> Dictionary:
	var out := {}
	for dir: String in ["res://config/surface_biomes", "res://config/locations", "res://config/biomes"]:
		for f: String in Game._list_res(dir):
			var r := load(f)
			var k := String(r.get("id"))
			if not out.has(k) and not k.begins_with("keep"):
				out[k] = String(r.get("title"))
	out["keep"] = "Замок и что под ним"
	return out

func _lt_place(at: Vector3) -> Array[String]:
	var out: Array[String] = []
	if surface:
		var c := _cell_of(at)
		for k: Dictionary in castles:
			if Vector2(k["cell"] as Vector2i).distance_to(Vector2(c)) * CELL < 30.0:
				out.append("keep")
				return out
		out.append(_surf_biome_at(c).id)
	else:
		var b := String(biome.get("id", ""))
		if b.begins_with("keep"):
			b = "keep"
		out.append(b)
		if String(loc.get("id", "")) != b:
			out.append(String(loc.get("id", "")))
	return out

func _lt_fits(places: Array[String], here: Array[String]) -> bool:
	if places.is_empty() or here.any(func(p: String) -> bool: return places.has(p)):
		return true
	var w := _lt_world()
	return not w.is_empty() and not places.any(func(p: String) -> bool: return w.has(p))

# вещь одной земли: больше нигде её нет
func _lt_home(d: LootThingDef, here: Array[String]) -> bool:
	return here.any(func(p: String) -> bool: return d.places.has(p))

# выбрать из вещей этих мест; skip — что уже положено
func _lt_pick(here: Array[String], q: int, supply: bool, skip: Array) -> LootThingDef:
	var pool: Array = []
	var sum := 0.0
	var luck := _lt_fx("luck") + float(S.get("luck", 0.0))
	for d in _lt_things():
		if (d.kind == 7) != supply or d.weight <= 0.0 or skip.has(d) or not _lt_fits(d.places, here) or d.only_here and not _lt_home(d, here):
			continue
		var w := d.weight
		if not supply:
			w *= float(LT_ODDS[clampi(q, 0, 2)][d.rarity]) * (1.0 + luck * float(d.rarity))
			if _lt_owned(d.id()):
				w *= _ltc().again
		if w > 0.0:
			pool.append([d, w])
			sum += w
	var r := randf() * sum
	for e: Array in pool:
		r -= float(e[1])
		if r <= 0.0:
			return e[0]
	return pool[-1][0] if not pool.is_empty() else null

# ───── СУНДУК ─────

func _lt_chest(it: Dictionary, at: Vector3, q: int) -> bool:
	var c := _ltc()
	if not c.enabled or _lt_things().is_empty():
		return false
	var here := _lt_place(it["pos"])
	var was: Array = []
	for i in randi_range(c.chest_things.x, maxi(c.chest_things.x, c.chest_things.y)) + q:
		if it.has("weapon") and i == 0:
			continue   # в оружейном одно место уже занято оружием
		var d := _lt_pick(here, q, false, was) if randf() >= c.random_share else null
		if d == null:
			_drop_item(at, _make_item(_random_slot(), q + 1))
			continue
		was.append(d)
		_drop_item(at, _lt_make(d))
	for i in randi_range(c.chest_supplies.x, maxi(c.chest_supplies.x, c.chest_supplies.y)):
		var d := _lt_pick(here, q, true, was)
		if d != null:
			was.append(d)
			_drop_item(at, _lt_make(d))
	if randf() < c.wonder_chance * [1.0, 2.0, 4.0][clampi(q, 0, 2)]:
		_lt_wonder(at, here)
	return true

# чудо, которого у героя ещё нет
func _lt_wonder(at: Vector3, here: Array[String]) -> void:
	if not _wdc().enabled or _wdc().way in [0, 3]:
		return
	var pool := _wd_defs().filter(func(e: Array) -> bool:
		return (e[1] as WonderDef).enabled and not _wd_has(e[0]) and _lt_fits((e[1] as WonderDef).in_chests, here) and not _lt_lies(e[0]))
	if not pool.is_empty():
		_drop_item(at, _make_wonder(pool.pick_random()[0]))

# это чудо уже выпало и лежит неподобранным
func _lt_lies(id: String) -> bool:
	return pickups.any(func(pk: Dictionary) -> bool: return pk.get("item") is Dictionary and String(pk["item"].get("slot", "")) == "wonder" and String(pk["item"]["id"]) == id)

func _interact() -> void:
	var it := cur_interact
	if String(it.get("kind", "")) != "chest" or bool(it.get("open", false)) or it.get("mimic") != null:
		super()
		return
	var n := pickups.size()
	super()
	if bool(it.get("open", false)):
		_lt_open(it, n)

# крышка откидывается, вещи выпрыгивают
func _lt_open(it: Dictionary, n: int) -> void:
	var root := it.get("node") as Node3D
	var from: Vector3 = it["pos"]
	var m := root.get_node_or_null("Model") if root != null else null
	var wait := 0.0
	if m != null:
		wait = 0.16
		var tw := m.create_tween()
		tw.tween_property(m.get_node("Lid"), "rotation:x", deg_to_rad(-112.0), 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var coins := m.get_node_or_null("Coins") as Node3D
		if coins != null:
			tw.tween_property(coins, "scale:y", 0.02, 0.3).set_delay(0.5)
			tw.tween_callback(coins.hide)
	for i in range(n, pickups.size()):
		var nd := pickups[i]["node"] as Node3D
		if not is_instance_valid(nd):
			continue
		var to := nd.position
		nd.position = from
		nd.visible = m == null
		pickups[i]["t"] = maxf(float(pickups[i].get("t", 0.0)), 0.75)
		var tw := nd.create_tween()
		tw.tween_interval(wait + 0.03 * float(i - n))
		tw.tween_callback(nd.show)
		tw.tween_method(func(k: float) -> void: nd.position = from.lerp(to, k) + Vector3(0, sin(k * PI) * 0.9, 0), 0.0, 1.0, 0.45)

# ───── ВИД СУНДУКА ─────

func _lt_chest_file(q: int) -> String:
	if AnimeBuild.on() and AnimeGear.has("chest_%d" % (clampi(q, 0, 2) + 1)):
		return "anime:chest_%d" % (clampi(q, 0, 2) + 1)
	return [_ltc().chest_plain, _ltc().chest_iron, _ltc().chest_gold][clampi(q, 0, 2)]

func _lt_chest_mesh(path: String) -> Dictionary:
	if _lt_mesh.has(path):
		return _lt_mesh[path]
	_lt_mesh[path] = {}
	if path.begins_with("anime:"):        # рисованный сундук: петля крышки — в мерке модели (tools/anime_gear/chests.py)
		var nm := path.trim_prefix("anime:")
		var g := {"k": _ltc().chest_size / 0.22, "hinge": Vector3(0, 0.078, -0.068), "mat": AnimeGear.material(nm)}
		var nodes: Dictionary = AnimeGear._file(nm)["nodes"]
		for part: String in nodes:
			g[part] = [nodes[part], Vector3.ZERO]
		_lt_mesh[path] = g
		return g
	var v := VoxFile.read(path) if path != "" and FileAccess.file_exists(path) else {"error": "нет файла"}
	if v.has("error"):
		push_warning("Сундук %s: %s" % [path, v["error"]])
		return {}
	var parts := {}
	for o: Dictionary in v["objects"]:
		if not bool(o["hidden"]) and not (o["cells"] as Dictionary).is_empty():
			var nm := String(o["name"]) if String(o["name"]) in ["lid", "coins"] else "box"   # всё без имени — короб
			(parts.get_or_add(nm, {}) as Dictionary).merge(o["cells"])
	if not parts.has("box"):
		return {}
	var lim := func(cells: Dictionary) -> Array:
		var lo := Vector3i.MAX
		var hi := Vector3i.MIN
		for p: Vector3i in cells:
			lo = lo.min(p)
			hi = hi.max(p)
		return [lo, hi]
	var bl: Array = lim.call(parts["box"])
	var o0 := Vector3(Vector3i(bl[0]) + Vector3i(bl[1])) * 0.5
	o0.z = float(bl[0].z) - 0.5
	var out := {"k": _ltc().chest_size / float(bl[1].x - bl[0].x + 1), "hinge": Vector3.ZERO}
	if parts.has("lid"):
		var ll: Array = lim.call(parts["lid"])
		out["hinge"] = IconBody._turn(Vector3((ll[0].x + ll[1].x) * 0.5, float(ll[1].y) + 0.5, float(ll[0].z) - 0.5) - o0)
	var d := IconVox.def()
	for nm: String in parts:
		var cells := {}
		for p: Vector3i in parts[nm]:
			cells[p] = v["palette"][int(parts[nm][p])]
		var r := IconBody.build(cells, d.speckle, d.corners)
		var l: Array = lim.call(cells)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r["arr"])
		out[nm] = [mesh, IconBody._turn(Vector3(Vector3i(l[0]) + Vector3i(l[1])) * 0.5 - o0)]
	_lt_mesh[path] = out
	return out

# надеть модель на сундук (сцена chest.tscn) или мимика; false — остаётся картинка
func _lt_dress(root: Node3D, q: int, yaw: float) -> bool:
	var was := root.get_node_or_null("Model")
	if was != null:
		root.remove_child(was)
		was.queue_free()
	var g := _lt_chest_mesh(_lt_chest_file(q)) if _ltc().chest_model else {}
	for nm: String in ["Sprite", "Open", "Shadow"]:
		var s := root.get_node_or_null(nm) as Sprite3D
		if s != null and not g.is_empty():
			root.remove_child(s)
			s.queue_free()
	if g.is_empty():
		return false
	var m := Node3D.new()
	m.name = "Model"
	m.rotation.y = yaw
	m.scale = Vector3.ONE * float(g["k"])
	m.set_meta("q", q)
	root.add_child(m)
	for nm: String in ["box", "coins", "lid"]:
		if not g.has(nm):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = g[nm][0]
		mi.material_override = g.get("mat", _vs_material(true))
		mi.visibility_range_end = 140.0
		mi.position = g[nm][1]
		if nm == "lid":
			var h := Node3D.new()
			h.name = "Lid"
			h.position = g["hinge"]
			mi.position -= h.position
			h.add_child(mi)
			m.add_child(h)
		else:
			mi.name = nm.capitalize()
			m.add_child(mi)
	if m.get_node_or_null("Lid") == null:   # своя модель без крышки
		var h := Node3D.new()
		h.name = "Lid"
		m.add_child(h)
	return true

# лицом от стены; в чистом поле — куда придётся, но всегда одинаково
func _lt_yaw(c: Vector2i, face: Vector2i) -> float:
	if face == Vector2i.ZERO and not surface:
		for d: Vector2i in N4:
			if _tile(c + d) == ROCK:
				face -= d
	if face != Vector2i.ZERO:
		return atan2(float(face.x), float(face.y))
	return float(posmod(hash(c), 628)) * 0.01

func _spawn_chest(c: Vector2i, quality: int, face := Vector2i.ZERO) -> void:
	var n := interacts.size()
	super(c, quality, face)
	if interacts.size() > n:
		var it: Dictionary = interacts[-1]
		if _lt_dress(it["node"], quality, _lt_yaw(_cell_of(it["pos"]), face)):
			it["sprite"] = null

# на склоне сундук лежит вдоль земли
func _poi_chest(c: Vector2i, q: int) -> void:
	if wild_cell.x >= 0 and Vector2(c - wild_cell).length() * CELL < _wdef().start_empty:
		return   # в начале чисто (world.tres start_empty)
	var n := interacts.size()
	super(c, q)
	if interacts.size() == n:
		return
	var nd := interacts[-1]["node"] as Node3D
	var p := nd.position
	var up := Vector3(_surf_raw(p.x - 0.5, p.z) - _surf_raw(p.x + 0.5, p.z), 1.0, _surf_raw(p.x, p.z - 0.5) - _surf_raw(p.x, p.z + 0.5)).normalized()
	if up.y > 0.8 and up.y < 0.9999:
		nd.basis = Basis(Quaternion(Vector3.UP, up)) * nd.basis

func _spawn_mimic(c: Vector2i) -> void:
	super(c)
	var it: Dictionary = interacts[-1]
	if not _ltc().chest_model or it.get("mimic") == null:
		return
	var root := Node3D.new()
	root.position = _cc(c)
	world_root.add_child(root)
	if _lt_dress(root, 2, _lt_yaw(c, Vector2i.ZERO)):
		it["mimic"]["chest_node"] = root   # исчезнет, когда он проснётся (_wake)
		(it["mimic"]["spr"] as Sprite3D).visible = false
	else:
		root.queue_free()

# качество поменяли уже после расстановки (12_run.gd, по длине обхода)
func _finish_floor() -> void:
	super()
	_lt_redress(false)

func _lt_redress(all: bool) -> void:
	for it: Dictionary in interacts:
		if String(it.get("kind", "")) != "chest" or not is_instance_valid(it.get("node")):
			continue
		var root := (it["mimic"].get("chest_node") if it.get("mimic") != null else it["node"]) as Node3D
		var m := root.get_node_or_null("Model") as Node3D if root != null else null
		if m != null and (all or int(m.get_meta("q")) != int(it["quality"])):
			var lid := (m.get_node("Lid") as Node3D).rotation.x
			var yaw := m.rotation.y
			if _lt_dress(root, int(it["quality"]), yaw):
				(root.get_node("Model/Lid") as Node3D).rotation.x = lid

# ───── ЕЩЁ СУНДУКИ В МИРЕ ─────

# самыми последними и своей случайностью: всё прежнее остаётся на местах. Где стоят, помнит мир
func _surf_stations_build() -> void:
	super()
	_lt_here = {}
	if _lt_on() and not Game.nature_only() and try_biome == null:
		_lt_place_chests()
	_lt_bare()

# внутри сундука трава не растёт
func _lt_bare() -> void:
	var img := _sg_bare
	_sg_bare = null
	var t := _sg_blade_mat.get_shader_parameter("no_grass") as ImageTexture if _sg_blade_mat != null else null
	if img == null or t == null:
		return
	_fairy_bare(img)
	for it: Dictionary in interacts:
		if _ltc().chest_model and String(it.get("kind", "")) == "chest" and not String(it.get("poi", "")).begins_with("sky"):
			_angel_bare(img, it["pos"], maxf(0.5, _ltc().chest_size * 0.62))
	t.update(img)

func _lt_place_chests() -> void:
	var t0 := Time.get_ticks_msec()
	var c := _ltc()
	var want := int(round(float(c.more_chests) * float(MAP_W * MAP_H) * CELL * CELL / 1e6)) if c.enabled else 0   # выключили в «Что есть в игре» — и сундуков этих нет
	var was: Dictionary = sv.get("loot", {})
	if int(was.get("w", 0)) != MAP_W or not is_equal_approx(float(was.get("gap", 0.0)), c.chest_gap):
		was = {"w": MAP_W, "gap": c.chest_gap, "at": []}
	var list: Array = was["at"]
	if list.size() < want:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["loot", int(surf_loc.get("seed", 1)), list.size()])
		var used: Array[Vector2] = []
		for it: Dictionary in interacts:
			if String(it.get("kind", "")) == "chest":
				used.append(Vector2(_cell_of(it["pos"])))
		for e: Array in list:
			used.append(Vector2(float(e[0]), float(e[1])))
		var gap := c.chest_gap / CELL
		var home := float(_wdef().village_radius + 8)
		for t in want * 160:
			if list.size() >= want:
				break
			if t % 400 == 0:
				Loading.tick()
			var q := Vector2i(rng.randi_range(5, MAP_W - 6), rng.randi_range(5, MAP_H - 6))
			if not _reach(q) or not _surf_free3(q, 0.6) or not (t > want * 120 or _lt_tucked(q)):
				continue
			var v := Vector2(q)
			if v.distance_to(Vector2(village_cell)) < home or _on_road(_cc(q), 3.0) or used.any(func(u: Vector2) -> bool: return u.distance_to(v) < gap):
				continue
			used.append(v)
			var far := minf(1.0, v.distance_to(Vector2(village_cell)) / (float(MAP_W) * 0.5))   # дальше от дома сундуки лучше
			var luck := rng.randf()
			list.append([q.x, q.y, 2 if luck < 0.03 + 0.12 * far else 1 if luck < 0.15 + 0.45 * far else 0])
	sv["loot"] = was
	var n := 0
	for e: Array in list.slice(0, want):
		var q := Vector2i(int(e[0]), int(e[1]))
		if not _surf_free3(q, 2.0):
			continue   # здесь уже что-то построили
		_poi_chest(q, int(e[2]))
		surf_props.erase(q)   # поляны монстров ищут место после нас: для них здесь по-прежнему свободно
		n += 1
	print("Сундуки: ещё %d, %d мс" % [n, Time.get_ticks_msec() - t0])

# рядом дерево или камень: сундук не посреди чистого поля
func _lt_tucked(c: Vector2i) -> bool:
	for y in range(-3, 4):
		for x in range(-3, 4):
			if surf_props.has(c + Vector2i(x, y)):
				return true
	return false

# ───── С ВРАГОВ ─────

func _kill_enemy(i: int) -> void:
	var e: Dictionary = enemies[i]
	var at := (e["node"] as Node3D).global_position
	var n := pickups.size()
	super(i)
	if _lt_on() and not e.has("lab") and not e.has("small") and not bool(e.get("fell", false)):
		_lt_from_mob(e, _ground(at))
	_lt_hop(n, at, float(e.get("y", 0.0)) + float(e["h"]) * 0.6)

# всё, что выпало с врага (pickups с номера n), выпрыгивает из него и падает рядом. at — где стоял, up — на какой высоте середина тела
func _lt_hop(n: int, at: Vector3, up: float) -> void:
	var c := _ltc()
	var turn := randf() * TAU
	var k := 0
	for j in range(n, pickups.size()):
		var pk: Dictionary = pickups[j]
		var nd := pk["node"] as Node3D
		if pk.has("hop") or not is_instance_valid(nd) or Vector2(nd.position.x - at.x, nd.position.z - at.z).length() > 4.0:
			continue   # уже летит с другого врага или это награда в другом месте
		pk["hop"] = true
		var sc := _pick_k(nd)
		nd.scale = Vector3.ONE * sc
		if not c.mob_hop:
			continue
		var to := _lt_land(at, nd.position, turn + float(k) * 2.4)   # 2.4 — золотой угол: вещи не ложатся в кучу
		nd.position = to
		for it: Dictionary in interacts:
			if it.has("pickup") and is_same(it["pickup"], pk):
				it["pos"] = to + Vector3(0, 0.5, 0)
				break
		var from := at + Vector3(0, up, 0)
		var wait := 0.07 * float(k) + (PUFF_AT if CFG.death_puff and not Vanish.on() else 0.0)   # вещи вылетают из облачка
		pk["t"] = wait + c.mob_hop_time + 0.2 + c.mob_lie
		k += 1
		var shade := nd.get_node_or_null("Shadow") as Node3D   # тень живёт на земле: в полёте её не видно
		if shade != null:
			shade.hide()
		nd.position = from
		nd.hide()
		var tw := nd.create_tween()
		tw.tween_interval(wait)
		tw.tween_callback(nd.show)
		tw.tween_method(func(q: float) -> void:
			nd.position = from.lerp(to, q) + Vector3(0, sin(q * PI) * c.mob_hop_height, 0)
			nd.scale = Vector3.ONE * sc * minf(1.0, 0.4 + q * 2.0), 0.0, 1.0, c.mob_hop_time)
		tw.tween_callback(func() -> void:
			if shade != null:
				shade.show()
			_burst(to + Vector3(0, 0.1, 0), Color(0.86, 0.82, 0.72), 4, 1.3))
		tw.tween_method(func(q: float) -> void: nd.position = to + Vector3(0, sin(q * PI) * _hop_back(), 0), 0.0, 1.0, 0.2)

# насколько подскочит, упав, м (сочная добыча — мягче, 13g_juicy.gd)
func _hop_back() -> float:
	return 0.18

# куда упасть: в метре от тела и не под ноги герою. Нет места — туда, куда легло бы и так
func _lt_land(at: Vector3, was: Vector3, turn: float) -> Vector3:
	if Vector2(was.x - at.x, was.z - at.z).length() > 1.2:
		return was   # разбросано нарочно (хозяева полян)
	var h := _fh(_cell_of(at))
	for j in 8:
		var p := at + Vector3(randf_range(0.9, 1.4), 0, 0).rotated(Vector3.UP, turn + float(j) * TAU / 8.0)
		if Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length() > 1.2 and _free_at(p, 0.2) and absf(_fh(_cell_of(p)) - h) < 0.6:
			return _ground(p)
	return was

func _lt_from_mob(e: Dictionary, at: Vector3) -> void:
	var c := _ltc()
	var kind := String(e["kind"])
	var k := c.mob_k * (1.0 + _lt_fx("luck"))
	var got := false
	var here := _lt_place(at)
	var pool := _lt_things().filter(func(d: LootThingDef) -> bool: return d.mobs.has(kind) and (not d.only_here or _lt_home(d, here)))
	pool.shuffle()
	for d: LootThingDef in pool:
		if randf() < d.mob_chance * k * (c.again if d.kind != 7 and _lt_owned(d.id()) else 1.0):
			_drop_item(at + Vector3(-0.3, 0, -0.3), _lt_make(d))
			got = true
			break
	var boss := e.has("fboss") or e.has("gboss") or kind == "boss"
	if boss and c.boss_sure and not got:
		var d := _lt_pick(_lt_place(at), 2, false, [])
		if d != null:
			_drop_item(at, _lt_make(d))
	if _wdc().enabled and not _wdc().way in [0, 3]:
		for w: Array in _wd_defs():
			var wd: WonderDef = w[1]
			if wd.enabled and wd.mobs.has(kind) and not _wd_has(w[0]) and randf() < wd.mob_chance * k and not _lt_lies(w[0]):
				_drop_item(at, _make_wonder(w[0]))
				return
		if boss and randf() < c.wonder_chance * 4.0:
			_lt_wonder(at, _lt_place(at))

# ───── ЧТО ДАЁТ НАДЕТОЕ ─────

func _recalc() -> void:
	_lt_sum = {}
	_lt_things()
	for s: String in ["shield", "head", "body", "feet", "ring", "amulet"]:
		var d := _lt_def(String((equip.get(s, {}) as Dictionary).get("thing", "")))
		if d == null:
			continue
		for k: String in LootThingDef.FX:
			_lt_sum[k] = float(_lt_sum.get(k, 0.0)) + float(d.get(k))
		if d.magnet:
			_lt_sum["magnet"] = 1.0
	super()

func _lt_fx(k: String) -> float:
	return float(_lt_sum.get(k, 0.0))

func _drop_gold(pos: Vector3, amount: int) -> void:
	super(pos, int(round(float(amount) * (1.0 + _lt_fx("gold")))))

func _wx_climb_cost() -> float:
	return super() * maxf(0.1, 1.0 - _lt_fx("climb"))

# кольцо и то, что на шее, тоже могут греть
func _warm_worn() -> float:
	return minf(1.0, super() + float((equip.get("ring", {}) as Dictionary).get("warm", 0.0)) + float((equip.get("amulet", {}) as Dictionary).get("warm", 0.0)))

func _rope_tick(delta: float) -> void:
	super(delta)
	var r := _lt_fx("regen")
	if r > 0.0 and player_hp > 0.0 and player_hp < max_hp and _live():
		player_hp = minf(max_hp, player_hp + r * max_hp / BASE_HP * delta)
	var l := _lt_fx("light")
	if l > 0.0 and not is_instance_valid(_lt_lamp):
		_lt_lamp = OmniLight3D.new()
		_lt_lamp.light_color = Color(1.0, 0.88, 0.62)
		_lt_lamp.position = Vector3(0, 0.9, 0)
		player.add_child(_lt_lamp)
	if is_instance_valid(_lt_lamp):
		_lt_lamp.visible = l > 0.0
		_lt_lamp.light_energy = 0.5 + l
		_lt_lamp.omni_range = 5.0 + 8.0 * l
	_lt_t -= delta
	if _lt_t <= 0.0:
		_lt_t = 1.0
		_lt_hot()

func _item_desc(it: Dictionary) -> String:
	var t := super(it)
	var d := _lt_def(String(it.get("thing", "")))
	if d == null:
		return t
	var rows := t.split("\n")
	var at := rows.size() - 1   # перед ценой
	for k: String in LT_FX:
		if float(d.get(k)) > 0.0:
			rows.insert(at, LT_FX[k])
			at += 1
	return "\n".join(rows)

# ───── ПРАВКИ НА ХОДУ ─────

func _lt_hot() -> void:
	if not OS.has_feature("editor"):
		return
	var fs: Array[String] = [LT_FILE, _ltc().chest_plain, _ltc().chest_iron, _ltc().chest_gold]
	for fn: String in FileWatch.files(LT_DIR):
		if fn.ends_with(".tres"):
			fs.append(LT_DIR + fn)
	var first := _lt_md.is_empty()
	var again := not first and fs.size() != _lt_md.size()
	var look := false
	for f in fs:
		var md := str(FileWatch.time(f)) if f != "" else ""   # файлов много: время правки дешевле содержимого
		if not first and _lt_md.get(f, "") != md:
			if f.ends_with(".vox"):
				look = true
			else:
				Game.reread(f)
				look = look or f == LT_FILE
			again = true
		_lt_md[f] = md
	if not again:
		return
	_lt_c = null
	_lt_list = []
	_lt_things()
	if look:
		_lt_mesh = {}
		if _ltc().chest_model:
			_lt_redress(true)
	_recalc()
