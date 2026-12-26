extends "res://scripts/dungeon/12h2_glow.gd"
# ПРИЮТЫ И МЕСТА ПО ДОРОГЕ: куда надо дойти и что попадается в стороне от пути.
# Приют — домик с мачтой между деревнями. Для доставки он такая же почта (_posts), только vi = SHELTER_VI + номер.
# Донесли первый груз — на мачте горит огонь: открывается карта вокруг, можно отдыхать.
# Рядом с прямыми дорогами: оброненные посылки и находки с галочкой by_way (config/finds).
# Настройки — config/delivery.tres → «Приюты», «Места по дороге»; сами приюты — config/shelters/*.tres (ShelterDef).
# Клетки хранятся в мире (sv["ways"]): открытый сундук или убитый босс не сдвинут приют при следующем входе.

const SHELTER_DIR := "res://config/shelters/"

var shelters: Array = []           # {vi, cell, def, pos (смотритель), front (где встать), lamp}
var _shelter_last := -1            # где герой отдыхал последним
var _wake_here := false            # герой погиб: очнётся в приюте
var _shelter_new := -1             # сюда сейчас доносят впервые
var _drop_day := false

func _shelter_defs() -> Array:
	var out: Array = []
	var fs := Array(ResourceLoader.list_directory(SHELTER_DIR))
	fs.sort()
	for f: String in fs:
		if f.ends_with(".tres"):
			var d := load(SHELTER_DIR + f) as ShelterDef
			if d != null and d.enabled:
				out.append(d)
	return out

func _shelter(vi: int) -> Dictionary:
	for s: Dictionary in shelters:
		if int(s["vi"]) == vi:
			return s
	return {}

func _shelter_lit(vi: int) -> bool:
	return poi_done.has("dlv%d" % vi)

func _dlv_village(vi: int) -> String:
	if vi < SHELTER_VI:
		return super(vi)
	var s := _shelter(vi)
	return (s["def"] as ShelterDef).title if not s.is_empty() else "Приют"

# ───── СОХРАНЕНИЕ ─────

func _prog_save(h: Dictionary) -> void:
	super(h)
	(h["dlv"] as Dictionary)["slept"] = _shelter_last

func _hero_load() -> void:
	super()
	var hs: Variant = sv.get("heroes")
	var w: Variant = (hs as Dictionary).get(_hero_id(), {}) if hs is Dictionary else {}
	var s: Dictionary = (w as Dictionary).get("dlv", {}) if w is Dictionary else {}
	_shelter_last = int(s.get("slept", -1))

# ───── РАССТАНОВКА ─────

func _surf_car_spawn() -> void:
	shelters.clear()
	super()
	if not _dlv_on():
		return
	var defs := _shelter_defs() if _dlv().shelters else []
	var n := mini(defs.size(), _ak(_dlv().shelter_count))
	var cells := _ways_get("s", n, _shelter_ok, func() -> Array: return _shelter_cells(n))
	for i in cells.size():
		_shelter_build(defs[i], cells[i], SHELTER_VI + i)
	_way_finds()
	_dry_patch(cells + finds.map(func(f: Dictionary) -> Vector2i: return f["cell"]))
	if surf_villages.is_empty() and not _dlv_lost_made:
		_lost_first()
		if _dlv_lost_made:
			_ground_spawn(cargo_ground[-1])
	_drops_fill(true)
	_ways_after()

# куда нести, где стража и какая дорога тихая: когда всё в мире стоит на местах (постройка, возрождение)
func _ways_after() -> void:
	if not _dlv_on():
		return
	_dlv_aim_all()
	_goal_box()
	_guards_set()
	# враги вокруг героя сейчас появятся: на его дороге (с грузом или к первой посылке) их быть не должно
	var first := cargo_ground.filter(func(g: Dictionary) -> bool: return bool(g.get("lost", false)) and not g.has("drop"))
	var take: Dictionary = cargo if not cargo.is_empty() else (first[0] if not first.is_empty() else {})
	if not take.is_empty() and _dlv().way_dry and _dlv_quiet():
		var from := start_cell
		if take.has("home") and take.has("pos"):   # ящик ждёт в деревне: оттуда и понесут
			var at := _ground_at(take)
			from = _cell_of(Vector3(at.x, 0, at.y))
		_dry_hush(_dry_way(from, _dlv_cell(take)), _dlv().quiet_m)
	if not cargo.is_empty() or not route_pts.is_empty():
		_legs_count()

# клетки из сохранения, если мир тот же и они ещё годятся; иначе — новые
func _ways_get(key: String, n: int, ok: Callable, make: Callable) -> Array:
	var all: Dictionary = sv.get("ways", {})
	var sig := str([int(surf_loc.get("seed", 1)), MAP_W, MAP_H, n, _dlv().shelter_gap, _dlv().shelter_first, _dlv().shelter_near, _dlv().way_far, _dlv().way_hard, _dlv().way_dry, _dlv().way_round, _dlv().way_off, _wdef().highway])
	var far := _home_far(_wdef().places_home)
	if far > 0.0:
		sig += str(far)
	var was: Dictionary = all.get(key, {})
	if String(was.get("sig", "")) == sig:
		var old: Array = (was["at"] as Array).map(func(a: Array) -> Vector2i: return Vector2i(int(a[0]), int(a[1])))
		if old.all(ok):
			return old
	var out: Array = make.call() if n > 0 else []
	all[key] = {"sig": sig, "at": out.map(func(c: Vector2i) -> Array: return [c.x, c.y])}
	sv["ways"] = all
	return out

func _shelter_ok(c: Vector2i) -> bool:
	return _inb(c.x - 3, c.y - 3) and _inb(c.x + 3, c.y + 3) and _reach(c) and _surf_free3(c, 1.1) and (not _dlv().way_dry or _dry_ok(c))

# другие места рядом: сколько клеток им оставить
func _way_clear(c: Vector2i, wide: bool) -> bool:
	if _highway_dist(c) * CELL < (_wdef().highway_quiet if not (wide and _wdef().highway_shelters) else 14.0):   # приют бывает и у самого шоссе
		return false
	for m: Dictionary in surf_marks:
		var r := 6.0
		match String(m["kind"]):
			"captured": r = float(m.get("radius", 6)) + (20.0 if wide else 6.0)
			"fuel": r = 12.0
			"boss": r = 14.0
			"village": r = 12.0
			"shelter": r = 10.0
			"cave", "tower", "wtower": r = 9.0
		if Vector2(c - (m["cell"] as Vector2i)).length() < r:
			return false
	return true

# на сколько место выше того, что вокруг
func _way_high(c: Vector2i) -> float:
	var sum := 0.0
	for k in 8:
		var q := c + Vector2i((Vector2.from_angle(TAU * float(k) / 8.0) * 9.0).round())
		q = q.clamp(Vector2i.ZERO, Vector2i(MAP_W - 1, MAP_H - 1))
		sum += _fh(q)
	return clampf(_fh(c) - sum / 8.0, -4.0, 5.0)

# первые shelter_near — в пешей доступности: от shelter_first метров от старта, каждый чуть дальше. Остальные — в пустых местах, повыше. У всех на прямой дороге есть преграды
func _shelter_cells(n: int) -> Array:
	var d := _dlv()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("shelters") + int(surf_loc.get("seed", 1))
	var far := _home_far(_wdef().places_home)
	var home := wild_cell if wild_cell.x >= 0 else village_cell
	var edge := float(mini(mini(home.x, MAP_W - 1 - home.x), mini(home.y, MAP_H - 1 - home.y)))
	var first := minf(d.shelter_first * d.way_far / CELL, maxf(edge, 40.0) * 0.8)
	var pool: Array = []
	var near_pool: Array = []
	for t in 7000:
		Loading.tick()
		var close := t % 2 == 0   # половина проб — для ближних
		var c := home + Vector2i((Vector2.from_angle(rng.randf() * TAU) * first * rng.randf_range(0.85, 1.6)).round()) if close \
				else Vector2i(rng.randi_range(8, MAP_W - 9), rng.randi_range(8, MAP_H - 9))
		if c.x < 8 or c.y < 8 or c.x > MAP_W - 9 or c.y > MAP_H - 9:
			continue
		if _journey_t(c) < 0.9 and _home_ok(c, far) and _shelter_ok(c) and _way_clear(c, true):
			(near_pool if close else pool).append([c, _way_high(c) + (2.5 if _wdef().highway_shelters and _highway_dist(c) * CELL < 60.0 else 0.0)])
	var busy: Array = _busy_cells()
	var out: Array = []
	var gap := d.shelter_gap * d.way_far / CELL
	while out.size() < n:
		Loading.tick()
		var from_home := out.size() < maxi(1, d.shelter_near) and not near_pool.is_empty()
		var ring := minf(first * (1.0 + 0.2 * float(out.size())), maxf(edge, 40.0) * 0.9)
		var fit: Array = []
		for e: Array in (near_pool if from_home else pool):
			var c: Vector2i = e[0]
			var near := INF
			var by := home
			for b: Vector2i in busy:
				var l := Vector2(c - b).length()
				if l < near:
					near = l
					by = b
			if near < (minf(gap, first) * 0.8 if from_home else gap):
				continue
			# не слишком далеко от прочих: приюты тянутся цепочкой, а не жмутся к краям мира
			var s := float(e[1]) * 2.0 - absf(Vector2(c - home).length() - ring) * 0.5 - float(_land_level(c)) * 0.4 if from_home \
					else float(e[1]) * 3.0 - maxf(0.0, near - gap * 1.5) * 0.4
			fit.append([s, c, home if from_home else by])
		if fit.is_empty():
			if from_home:
				near_pool.clear()   # рядом больше негде — встанут, как остальные
			elif gap > 20.0:
				gap *= 0.85         # все не помещаются — плотнее
			else:
				break
			continue
		fit.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
		var best := Vector2i(-1, -1)
		var bs := -INF
		if from_home and d.way_dry:   # к ближним — ещё и без лишнего круга: берём первые, до которых пешком недалеко
			var fair: Array = []
			for e: Array in fit.slice(0, 40):
				if _way_fair(home, e[1]):
					fair.append(e)
				if fair.size() >= 12:
					break
			if not fair.is_empty():
				fit = fair
		for e: Array in fit.slice(0, 60):
			var s := float(e[0])
			if d.way_hard > 0:
				s -= 25.0 * float(maxi(0, d.way_hard - int(_way_trial(e[2], e[1])["n"])))
			if s > bs:
				bs = s
				best = e[1]
		out.append(best)
		busy.append(best)
	return out

# ── домик с мачтой ──
func _shelter_build(d: ShelterDef, c: Vector2i, vi: int) -> void:
	var p := _dlv_at(c)
	var a := Vector2(village_cell - c)   # дверью к родной стороне
	var face := Vector3(signf(a.x), 0, 0) if absf(a.x) > absf(a.y) else Vector3(0, 0, signf(a.y))
	if face == Vector3.ZERO:
		face = Vector3(0, 0, 1)
	var side := Vector3(-face.z, 0, face.x)
	var top := p + side * -2.0 + face * -0.6 + Vector3(0, d.mast, 0)
	var root := Node3D.new()
	root.position = p
	world_root.add_child(root)
	if d.own_model != null:
		var om := d.own_model.instantiate()
		root.add_child(om)
		if om is Node3D:
			(om as Node3D).rotation.y = atan2(face.x, face.z)
	else:
		var box := func(at: Vector3, sz: Vector3, col: Color) -> void:   # at: x вбок, y вверх, z вперёд
			var o := p + side * at.x + Vector3(0, at.y, 0) + face * at.z
			var h := (side * sz.x + face * sz.z).abs() * 0.5
			_vox_box(o - Vector3(h.x, 0, h.z), o + Vector3(h.x, sz.y, h.z), col)
		_vox_begin()
		_rl_as("plain")
		box.call(Vector3(-0.2, -1.0, -0.6), Vector3(4.6, 1.15, 3.4), Color(0.5, 0.48, 0.46))                     # каменное основание
		box.call(Vector3(0.4, 0.15, -0.9), Vector3(3.0, 2.0, 2.2), d.wall)
		box.call(Vector3(0.4, 0.15, 0.21), Vector3(0.9, 1.6, 0.06), Color(0.16, 0.12, 0.1))                      # дверь
		box.call(Vector3(1.4, 0.95, 0.21), Vector3(0.5, 0.5, 0.06), Color(1.0, 0.8, 0.45))                       # окно
		for k in 5:   # крыша уступами до земли с наветренной стороны
			box.call(Vector3(0.4, 2.15 + 0.22 * float(k), -0.9), Vector3(3.5 - 0.62 * float(k), 0.24, 2.7), d.roof.darkened(0.08 * float(k % 2)))
		box.call(Vector3(1.5, 2.1, -1.4), Vector3(0.4, 1.7, 0.4), Color(0.45, 0.43, 0.42))                       # труба
		box.call(Vector3(-2.0, 0.0, -0.6), Vector3(0.22, d.mast, 0.22), Color(0.42, 0.31, 0.21))                  # мачта
		box.call(Vector3(-2.0, d.mast * 0.62, -0.6), Vector3(1.5, 0.12, 0.12), Color(0.42, 0.31, 0.21))
		box.call(Vector3(-2.0, d.mast, -0.6), Vector3(0.7, 0.1, 0.7), Color(0.25, 0.25, 0.27))
		box.call(Vector3(-2.0, d.mast + 0.75, -0.6), Vector3(0.8, 0.12, 0.8), Color(0.25, 0.25, 0.27))
		box.call(Vector3(-1.0, 0.15, 0.6), Vector3(0.6, 0.5, 0.5), Color(0.66, 0.5, 0.32))
		_rl_as()
		_vox_flush()
		_static_box(p + side * 0.4 + face * -0.9 + Vector3(0, 1.4, 0), (side * 3.0 + face * 2.2).abs() + Vector3(0, 3.4, 0))
		_static_box(p + side * -2.0 + face * -0.6 + Vector3(0, 2.0, 0), Vector3(0.4, 4.0, 0.4))
		_static_box(p + side * -0.2 + face * -0.6 + Vector3(0, -0.42, 0), (side * 4.6 + face * 3.4).abs() + Vector3(0, 1.15, 0))
		_shelter_flag(root, top - p + Vector3(0, -1.2, 0), d.color)
	var who := p + face * 1.9 + side * 0.9
	who.y = _surf_h(who)
	_f_person(who, face, d.cloth, d.keeper_gender, {"look": d.keeper_look})
	var lab := _label3d(d.title, d.color.lightened(0.45), 0.0, 44)
	lab.position = p + Vector3(0, 4.2, 0)
	world_root.add_child(lab)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			surf_props[c + Vector2i(dx, dy)] = "shelter"
	var s := {"vi": vi, "cell": c, "def": d, "pos": who, "front": _cell_of(p + face * 4.0), "root": root, "top": top - p, "face": face}
	shelters.append(s)
	interacts.append({"kind": "shelter", "pos": who + Vector3(0, 1.0, 0), "vi": vi, "node": lab})
	_posts.append({"cell": c, "vi": vi, "pos": who})
	surf_marks.append({"cell": c, "kind": "shelter", "vi": vi, "always": _dlv().shelter_on_map})
	_mesh_box(root, top - p + Vector3(0, 0.42, 0), Vector3(0.5, 0.6, 0.5), Color(0.2, 0.2, 0.22))
	if _shelter_lit(vi):
		_shelter_fire(s)

# полотнище на мачте: сетка полосок, которые качает ветер (рывками, как остальные движения)
static var _flag_sh: Shader
func _shelter_flag(root: Node3D, at: Vector3, col: Color) -> void:
	if _flag_sh == null:
		_flag_sh = Shader.new()
		_flag_sh.code = """shader_type spatial;
render_mode cull_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(1.0);
void vertex() {
	float k = VERTEX.x / 3.4 + 0.5;
	float t = floor(TIME * 8.0) / 8.0;
	VERTEX.z += sin(k * 7.0 - t * 5.0) * 0.32 * k;
	VERTEX.y *= 1.0 - 0.45 * k;
}
void fragment() {
	ALBEDO = col * (0.85 + 0.15 * step(0.5, fract(UV.y * 1.5)));
	EMISSION = col * 0.12;
	ROUGHNESS = 1.0;
}
"""
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.4, 2.0, 0.06)
	bm.subdivide_width = 10
	mi.mesh = bm
	var m := ShaderMaterial.new()
	m.shader = _flag_sh
	m.set_shader_parameter("col", col)
	mi.material_override = m
	mi.position = at + Vector3(1.75, 0, 0)
	mi.extra_cull_margin = 1.0
	root.add_child(mi)

func _shelter_fire(s: Dictionary) -> void:
	if s.has("fire"):
		return
	s["fire"] = true
	var d: ShelterDef = s["def"]
	var root: Node3D = s["root"]
	var at: Vector3 = (s["top"] as Vector3) + Vector3(0, 0.42, 0)
	var fire := _mesh_box(root, at, Vector3(0.56, 0.62, 0.56), d.color.lightened(0.35), 4.0)
	(fire.material_override as StandardMaterial3D).disable_fog = true
	_find_lamp(root, at.y, d.color.lightened(0.3), 2.5, 14.0)
	var warm := Color(1.0, 0.75, 0.45)
	var face: Vector3 = s["face"]
	var side := Vector3(-face.z, 0, face.x)
	_mesh_box(root, face * 0.55 + side * -0.35 + Vector3(0, 1.75, 0), Vector3(0.22, 0.3, 0.22), warm, 3.0)   # фонарь у двери
	_mesh_box(root, face * 0.27 + side * 1.4 + Vector3(0, 1.2, 0), (side * 0.42 + face * 0.04).abs() + Vector3(0, 0.42, 0), warm, 2.0)   # окно
	_find_lamp(root, 2.3, warm, 2.2, 11.0).position += face * 1.7
	if _dlv().shelter_beam > 0.0:
		_way_beam(root, at.y, _dlv().shelter_beam, d.color)

func _way_beam(root: Node3D, y: float, h: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(0.4, h, 0.4)
	mi.mesh = bx
	mi.layers = LAYER_BEAMS
	var sh := ShaderMaterial.new()
	sh.shader = _beam_shader()
	sh.set_shader_parameter("col", col)
	sh.set_shader_parameter("h", h)
	mi.material_override = sh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = y + h * 0.5
	root.add_child(mi)
	return mi

# ───── РАЗГОВОР В ПРИЮТЕ ─────

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) != "shelter":
		return super(it)
	var vi := int(it["vi"])
	if not _cargo_for(vi).is_empty():
		return "[E] Отдать: %s" % _cargo_names(_cargo_for(vi))
	return "[E] %s" % _dlv_village(vi)

func _interact() -> void:
	if String(cur_interact.get("kind", "")) == "shelter":
		_post_open(int(cur_interact["vi"]))
		return
	super()

func _post_title() -> String:
	var s := _shelter(_post_vi)
	return super() if s.is_empty() else "%s · %s" % [(s["def"] as ShelterDef).keeper, (s["def"] as ShelterDef).title]

func _goal_who(vi: int) -> String:
	var s := _shelter(vi)
	return super(vi) if s.is_empty() else (s["def"] as ShelterDef).keeper

func _post_hello(vi: int) -> String:
	var s := _shelter(vi)
	return super(vi) if s.is_empty() else (s["def"] as ShelterDef).hello

func _post_more(vi: int) -> Array:
	if vi < SHELTER_VI or not _dlv().shelter_rest:
		return super(vi)
	return [[_dlv().rest_night if _is_night() else _dlv().rest_day, _shelter_rest.bind(vi)]]

func _shelter_rest(vi: int) -> void:
	var d := _dlv()
	if not _shelter_lit(vi):
		_post_offers = []
		_post_extra = []
		_post_say("bye", _post_title(), d.rest_dark)
		return
	_shelter_last = vi
	if tent_at.size() >= 5:
		tent_at[4] = false   # очнётся там, где спал последним
	player_hp = max_hp
	mana = max_mana
	stamina = MAX_STAMINA
	_needs_full()
	if _is_night():
		day_time = _cycle().day_start
		if cave_fade != null:
			cave_fade.color.a = 1.0
		_title("Утро", 2.5)
	else:
		_say("Силы вернулись", 2.0)
	_hero_save()

# ───── ПЕРВЫЙ ГРУЗ: НА МАЧТЕ ЗАГОРАЕТСЯ ОГОНЬ ─────

func _dlv_words(vi: int) -> String:
	var s := _shelter(vi)
	return super(vi) if s.is_empty() or _shelter_new != vi else "\n\n" + (s["def"] as ShelterDef).first

func _cargo_deliver() -> void:
	var vi := int(cargo["vi"])
	_shelter_new = vi if vi >= SHELTER_VI and not _shelter_lit(vi) else -1
	super()
	var s := _shelter(_shelter_new)
	_shelter_new = -1
	if s.is_empty():
		return
	_shelter_fire(s)
	_burst((s["root"] as Node3D).global_position + (s["top"] as Vector3), (s["def"] as ShelterDef).color, 30, 6.0)
	_reveal_places(s["cell"], _dlv().shelter_reveal)
	_log("%s: %s" % [(s["def"] as ShelterDef).title, _dlv().shelter_lit.to_lower()], Color(1.0, 0.85, 0.6))
	_hero_save()

func _goal_note(m: Dictionary) -> String:
	if String(m["kind"]) != "shelter":
		return super(m)
	var s := _shelter(int(m["vi"]))
	if s.is_empty() or _shelter_lit(int(m["vi"])) or (s["def"] as ShelterDef).notes.is_empty():
		return ""
	var ns: Array[String] = (s["def"] as ShelterDef).notes
	var v: Vector2i = (m["cell"] as Vector2i) - _cell_of(player.global_position)
	var ds := Vector2(v).length() * CELL
	var t := ns[absi(hash(m["cell"])) % ns.size()].replace("{side}", GOAL_SIDES[posmod(int(round(Vector2(v).angle() / (PI * 0.25))), 8)])
	t = t.replace("{far}", "совсем рядом" if ds < 50.0 else ("неподалёку" if ds < 150.0 else "вдалеке"))
	return t.substr(0, 1).to_upper() + t.substr(1)

func _card_more(from: Vector2i, to: Vector2i) -> String:
	var names: Array[String] = []
	for s: Dictionary in shelters:
		var c: Vector2i = s["cell"]
		if not _shelter_lit(int(s["vi"])) or Vector2(c - to).length() < 6.0 or Vector2(c - from).length() < 12.0:
			continue
		if Vector2(c).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(c), Vector2(from), Vector2(to))) < 20.0:
			names.append((s["def"] as ShelterDef).title)
	return ("\n%s%s." % [_dlv().card_shelter, ", ".join(names)] if not names.is_empty() else "") + super(from, to)

# ───── СМЕРТЬ: ОЧНУТЬСЯ В ПРИЮТЕ ─────

func _world_end_run(won: bool) -> bool:
	var shows := CFG.death_screen and scr != "dead"   # сначала экран смерти, возрождение — вторым вызовом
	_wake_here = world_on and not won and not shows and _dlv_on() and _dlv().shelter_wake and _shelter_last >= SHELTER_VI
	var r := super(won)
	if _wake_here and not _shelter(_shelter_last).is_empty():
		_say(_dlv().wake_text, 3.0, Color(1.0, 0.8, 0.65))
	_wake_here = false
	return r

# зовёт 07f_surface, когда мир построен, а герой ещё нет
func _wake_cell(def: Vector2i) -> Vector2i:
	if not _wake_here:
		return def
	var at: Array = ((sv.get("ways", {}) as Dictionary).get("s", {}) as Dictionary).get("at", [])
	var i := _shelter_last - SHELTER_VI
	if i < 0 or i >= at.size():
		return def
	var c := Vector2i(int(at[i][0]), int(at[i][1]))
	for r: float in [3.0, 4.0, 5.0]:
		for k in 12:
			var q := c + Vector2i((Vector2.from_angle(TAU * float(k) / 12.0) * r).round())
			if _inb(q.x, q.y) and _walk(q) and _reach(q) and pool_map[_idx(q.x, q.y)] == 0 and not surf_props.has(q) and absf(_fh(q) - _fh(c)) < 1.3:
				return q
	return def

# ───── В СТОРОНЕ ОТ ДОРОГИ ─────

# прямые дороги: от каждой почты и приюта к двум ближайшим
func _ways() -> Array:
	var out: Array = []
	for p: Dictionary in _posts:
		var by := _posts.filter(func(o: Dictionary) -> bool: return int(o["vi"]) != int(p["vi"]))
		by.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return Vector2((a["cell"] as Vector2i) - (p["cell"] as Vector2i)).length_squared() < Vector2((b["cell"] as Vector2i) - (p["cell"] as Vector2i)).length_squared())
		for o: Dictionary in by.slice(0, 2):
			out.append([p["cell"], o["cell"]])
	return out

func _way_cell(rng: RandomNumberGenerator, ways: Array) -> Vector2i:
	var w: Array = ways[rng.randi() % ways.size()]
	var a := Vector2(w[0] as Vector2i)
	var b := Vector2(w[1] as Vector2i)
	var off := _dlv().way_off / CELL * rng.randf_range(0.5, 1.3) * (1.0 if rng.randf() < 0.5 else -1.0)
	return Vector2i((a.lerp(b, rng.randf_range(0.25, 0.75)) + (b - a).normalized().orthogonal() * off).round())

# находки с галочкой by_way: обзорные места, источники и любые другие
func _way_finds() -> void:
	var wd := _wdef()
	var ways := _ways()
	if not wd.on_finds or wd.finds_density <= 0.0 or ways.is_empty():
		return
	var i := 0
	for d: FindDef in _find_defs():
		if not d.by_way or d.kind == 4 or d.kind >= FIND_RIDDLE:
			continue
		i += 1
		var n := maxi(1, int(round(float(_ak(d.count)) * wd.finds_density)))
		var cells := _ways_get("f:" + d.resource_path.get_file(), n, _shelter_ok, func() -> Array: return _way_find_cells(d, n, i, ways))
		for c: Vector2i in cells:
			_find_make(d, c)

func _way_find_cells(d: FindDef, n: int, salt: int, ways: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(surf_loc.get("seed", 1)), "way", salt])
	var out: Array = []
	for k in n:
		var best := Vector2i(-1, -1)
		var bs := -INF
		var fits := 0
		for t in 300:
			var c := _way_cell(rng, ways)
			if not _inb(c.x, c.y) or not _find_fits(d, c, out, 24.0) or not _way_clear(c, false):
				continue
			fits += 1
			var s := _way_high(c) if d.kind == 5 else rng.randf()   # обзорное место — повыше
			if s > bs:
				bs = s
				best = c
			if fits >= 40:
				break
		if best.x >= 0:
			out.append(best)
	return out

# оброненные посылки: каждое утро их снова столько, сколько в настройках
func _drops_fill(enter: bool) -> void:
	var d := _dlv()
	if enter:
		for i in range(cargo_ground.size() - 1, -1, -1):   # настройку убавили — лишние исчезают
			var g: Dictionary = cargo_ground[i]
			if g.has("drop") and not g.has("seen") and cargo_ground.filter(func(o: Dictionary) -> bool: return o.has("drop")).size() > d.drops:
				_ground_remove(g)
	var have := cargo_ground.filter(func(o: Dictionary) -> bool: return o.has("drop")).size()
	var ways := _ways()
	if have >= d.drops or ways.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var here := start_cell if enter else _cell_of(player.global_position)
	for k in d.drops - have:
		for t in 200:
			var c := _way_cell(rng, ways)
			if not _inb(c.x - 2, c.y - 2) or not _inb(c.x + 2, c.y + 2) or not _find_free(c) or (d.way_dry and not _dry_ok(c)) or not _way_clear(c, false) or Vector2(c - here).length() < 18.0:
				continue
			if cargo_ground.any(func(g: Dictionary) -> bool: return Vector2(float(g["pos"][0]) - _cc(c).x, float(g["pos"][1]) - _cc(c).z).length() < 40.0):
				continue
			var os := _dlv_make_offers(c, -9, 4).filter(func(o: Dictionary) -> bool: return t > 60 or float(o["dist"]) >= _dist_lo())
			if os.is_empty():
				continue
			var g: Dictionary = os[rng.randi() % os.size()]
			g["lost"] = true
			g["drop"] = true
			g["hp"] = rng.randf_range(70.0, 100.0)
			g["pos"] = [_cc(c).x, _cc(c).z]
			cargo_ground.append(g)
			_ground_spawn(g)
			break

func _ground_spawn(c: Dictionary) -> void:
	super(c)
	if c.has("drop"):
		var it: Dictionary = interacts[-1]
		it["beam"] = _way_beam(it["node"], 0.4, 14.0, _dlv().goal_color)

func _goals_tick(delta: float) -> void:
	super(delta)
	if _dlv_t != 0.0 or not surface or not _dlv_on():   # раз в полсекунды, вместе с доставкой
		return
	var night := _is_night()
	if _drop_day and not night:
		_drops_fill(false)
	_drop_day = night
	for it: Dictionary in interacts:
		if it.has("beam") and is_instance_valid(it["beam"]):
			(it["beam"] as Node3D).visible = (it["pos"] as Vector3).distance_to(player.global_position) < _dlv().drop_see

func _delivery_map(origin: Vector2, px: float, clip: Rect2) -> void:
	if _dlv_on() and surface:
		_near_things()
		for it: Dictionary in _near_beam:
			if not it.has("beam") or (it["pos"] as Vector3).distance_to(player.global_position) > _dlv().drop_see:
				continue
			var p := origin + (Vector2(_cell_of(it["pos"])) + Vector2(0.5, 0.5)) * px
			if clip.has_point(p) and (big_map or p.distance_to(clip.get_center()) < clip.size.x * 0.5):
				call("_map_icon", p, "cargo", 7.0 if big_map else 4.5, true)
	super(origin, px, clip)
