extends "res://scripts/dungeon/12x2_tent.gd"
# РУБКА ДЕРЕВЬЕВ: удар оружием с chop (config/weapons) по стволу, несколько ударов — и дерево валится от героя.
# Настройки — config/axe.tres (AxeDef). Какое дерево в какой клетке — tree_at (07f_surface.gd, _surf_trees).
# Деревья нарисованы кучками (MultiMesh): срубленное сжимается в точку во всех наборах, столкновения выключаются, клетки свободны.
# Пока дерево рубят и пока оно падает, на его месте отдельный узел. Срубленное помнит мир: sv["felled"] = [x, y, x, y…].

const AXE_FILE := "res://config/axe.tres"
const AXE_FORGET := 20.0           # с: недорубленное снова целое

var _axe_d: AxeDef = null
var _axe_off := {}                 # клетка → что вернуть, если дерево вырастет: {cells, tops, foot}
var _axe_live := {}                # клетка → {node, left, t, tw}: рубят сейчас
var _axe_t := 0.0
var _axe_md := ""

func _axed() -> AxeDef:
	if _axe_d == null:
		_axe_d = load(AXE_FILE) as AxeDef if ResourceLoader.exists(AXE_FILE) else AxeDef.new()
	return _axe_d

func _axe_on() -> bool:
	return world_on and surface and _axed().enabled and not Game.nature_only()

# насколько хорошо вещь рубит (0 — никак)
func _axe_power(it: Dictionary) -> float:
	if String(it.get("slot", "")) != "weapon" and not it.has("reach"):
		return 0.0
	for d: WeaponDef in _weapon_defs():
		if d.title == String(it.get("n", "")):
			return d.chop
	return 0.0

func _item_desc(it: Dictionary) -> String:
	var s := super(it)
	return s + "\nРубит деревья: встань лицом к стволу и бей." if _axed().enabled and _axe_power(it) > 0.0 else s

# ───── СРУБЛЕННОЕ ─────

func _axe_saved() -> PackedInt32Array:
	var a: Variant = sv.get("felled")
	return a if a is PackedInt32Array else PackedInt32Array()

func _surf_trees() -> void:
	_axe_live.clear()
	_axe_off.clear()
	super()

func _surf_stations_build() -> void:   # мир уже расставлен: от срубленного ничего не сдвигается
	super()
	var a := _axe_saved()
	for i in range(0, a.size() - 1, 2):
		_axe_hide(Vector2i(a[i], a[i + 1]))

# места дерева во всех наборах: [набор, номер]
func _axe_slots(r: Array) -> Array:
	var out: Array = []
	for mm: MultiMesh in r[0]["mm"]:
		out.append([mm, int(r[1])])
	var far: Array = r[0]["far"]
	if far.size() == 2 and (far[0] as Dictionary).has("mm"):
		out.append([far[0]["mm"], int(far[1]) + int(r[1])])
	return out

func _axe_draw(r: Array, on: bool) -> void:
	var x: Transform3D = r[0]["xs"][int(r[1])]
	for s: Array in _axe_slots(r):
		(s[0] as MultiMesh).set_instance_transform(int(s[1]), x if on else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), x.origin))

func _axe_grid_cut(grid: Dictionary, p: Vector2, wide: float) -> Array:
	var from := ((p - Vector2.ONE * wide) / 8.0).floor()
	var to := ((p + Vector2.ONE * wide) / 8.0).floor()
	var best: Array = []
	var bd := wide
	for y in range(int(from.y), int(to.y) + 1):
		for x in range(int(from.x), int(to.x) + 1):
			for e: Array in grid.get(Vector2i(x, y), []):
				var d := p.distance_to(e[0])
				if d <= bd:
					bd = d
					best = [Vector2i(x, y), e]
	if not best.is_empty():
		var l: Array = grid[best[0]]
		for i in l.size():
			if is_same(l[i], best[1]):
				l.remove_at(i)
				break
	return best

# дерева больше нет: ни на вид, ни на ощупь, клетки свободны
func _axe_hide(c: Vector2i) -> bool:
	if not tree_at.has(c) or _axe_off.has(c):
		return false
	var r: Array = tree_at[c]
	_axe_draw(r, false)
	for cs: CollisionShape3D in r[3]:
		cs.set_deferred("disabled", true)
	var cells := {}
	var sp := int(r[2])
	for dy in range(-sp, sp + 1):
		for dx in range(-sp, sp + 1):
			var q := c + Vector2i(dx, dy)
			var what := String(surf_props.get(q, ""))
			if what == ("tree" if q == c else "under_tree"):
				cells[q] = what
				surf_props.erase(q)
	var x: Transform3D = r[0]["xs"][int(r[1])]
	var top := _axe_top(r)
	_axe_off[c] = {"cells": cells, "tops": _axe_grid_cut(tree_tops, Vector2(top.x, top.z), 0.6),
		"foot": _axe_grid_cut(tree_foot, Vector2(_cc(c).x, _cc(c).z), 0.6), "at": x.origin}
	return true

# середина кроны на земле: у наклонных деревьев она не над стволом
func _axe_top(r: Array) -> Vector3:
	var x: Transform3D = r[0]["xs"][int(r[1])]
	return x * Vector3((r[8] as Vector3).x, 0.0, (r[8] as Vector3).z)

func _axe_show(c: Vector2i) -> void:
	var r: Array = tree_at[c]
	var was: Dictionary = _axe_off[c]
	_axe_draw(r, true)
	for cs: CollisionShape3D in r[3]:
		cs.set_deferred("disabled", false)
	for q: Vector2i in was["cells"]:
		if not surf_props.has(q):
			surf_props[q] = was["cells"][q]
	for k: Array in [[tree_tops, was["tops"]], [tree_foot, was["foot"]]]:
		if not (k[1] as Array).is_empty():
			(k[0][k[1][0]] as Array).append(k[1][1])
	_axe_off.erase(c)

# ───── УДАР ─────

func _do_melee_hit() -> void:
	super()
	var k := _axe_power(_weapon()) if _axe_on() and lock_e.is_empty() else 0.0
	if k > 0.0:
		var c := _axe_find(float(_weapon().get("reach", 2.5)) * CFG.hero_reach + _axed().reach)
		if c.x >= 0:
			_axe_hit(c, k)

# большие грибы не рубят, а сбивают (12z9j_big_mushroom.gd)
func _bgm_is(r: Array) -> bool:
	var f := r[0].get("td") as FairyTreeDef
	return f != null and f.plant == 2 and f.hp > 0.0 and _fy_conf().mush_hit

# ближайшее дерево перед героем, а с mush — большой гриб
func _axe_find(reach: float, mush := false) -> Vector2i:
	var pp := player.global_position
	var look := _look_flat()
	var o := _cell_of(pp)
	var n := ceili((reach + 3.0) / CELL) + 1
	var best := Vector2i(-1, -1)
	var bd := reach
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var c := o + Vector2i(x, y)
			if not tree_at.has(c) or _axe_off.has(c):
				continue
			var r: Array = tree_at[c]
			if _bgm_is(r) != mush:
				continue
			if (r[0]["mm"] as Array).is_empty() or not (r[3] as Array).is_empty() and (r[3][0] as CollisionShape3D).disabled:
				continue   # её место уже занято (лёд короны)
			var at: Vector3 = (r[0]["xs"][int(r[1])] as Transform3D).origin
			var to := Vector3(at.x - pp.x, 0.0, at.z - pp.z)
			var d := to.length() - float(r[5])
			if d < bd and absf(at.y - (pp.y - 0.9)) < 3.0 and (to.length() < 0.3 or look.dot(to.normalized()) > 0.4):
				bd = d
				best = c
	return best

func _axe_need(r: Array) -> int:
	return clampi(roundi(float(r[4]) * _axed().hits_per_m), mini(_axed().hits.x, _axed().hits.y), maxi(_axed().hits.x, _axed().hits.y))

func _axe_hit(c: Vector2i, power: float) -> void:
	var r: Array = tree_at[c]
	if not _axe_live.has(c):
		_axe_live[c] = {"node": _axe_node(r), "left": float(_axe_need(r)), "t": 0.0, "tw": null}
		_axe_draw(r, false)
	var l: Dictionary = _axe_live[c]
	l["left"] = float(l["left"]) - power
	l["t"] = AXE_FORGET
	stamina = minf(MAX_STAMINA, stamina + float(_weapon().get("stam", 0.0)) * CFG.hero_attack_stamina * _tire_k() * (1.0 - _axed().tired))
	var nd: Node3D = l["node"]
	var away := nd.position - player.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.2 else _look_flat()
	var chip := nd.position - away * float(r[4])
	chip.y = player.global_position.y + 0.1
	_chips(chip, (r[0]["cols"][0] as Color).lightened(0.35), 7, 2.6)
	_chips(chip, r[0]["cols"][0], 4, 2.0)
	Audio.play("crate", chip, -5.0, 1.25)
	shake = maxf(shake, 0.07)
	if l["tw"] is Tween:
		(l["tw"] as Tween).kill()
	if float(l["left"]) <= 0.0:
		_axe_live.erase(c)
		_axe_fell(c, r, nd, away)
		return
	# вздрагивает от удара
	var ax := Vector3.UP.cross(away).normalized()
	var turn := func(a: float) -> void: nd.basis = Basis(ax, a)
	var tw := nd.create_tween()
	tw.tween_method(turn, 0.0, 0.025, 0.05)
	tw.tween_method(turn, 0.025, -0.012, 0.1)
	tw.tween_method(turn, -0.012, 0.0, 0.14)
	l["tw"] = tw

# дерево отдельно от кучки: узел у корней, внутри оно само
func _axe_node(r: Array) -> Node3D:
	var x: Transform3D = r[0]["xs"][int(r[1])]
	var nd := Node3D.new()
	nd.position = x.origin
	var mi := MeshInstance3D.new()
	mi.mesh = (r[0]["mm"][0] as MultiMesh).mesh
	mi.basis = x.basis
	nd.add_child(mi)
	world_root.add_child(nd)
	return nd

func _axe_fell(c: Vector2i, r: Array, nd: Node3D, away: Vector3) -> void:
	_axe_hide(c)
	var a := _axe_saved()
	a.append(c.x)
	a.append(c.y)
	sv["felled"] = a
	_near_n = -1
	var d := _axed()
	var tall := maxf(2.0, float(r[6]))
	var tip := nd.position + away * tall * 0.75
	# ложится на землю, какая она там, а толстая крона не даёт лечь совсем плашмя
	var lay := clampf(PI * 0.5 - atan2(_surf_raw(tip.x, tip.z) - nd.position.y, tall * 0.75) - atan2(float(r[7]) * 0.45, tall * 0.75), 0.7, 2.1)
	var ax := Vector3.UP.cross(away).normalized()
	var turn := func(v: float) -> void: nd.basis = Basis(ax, v)
	var luck := randf() < d.wood_chance
	Audio.play("crate", nd.position, 0.0, 0.6)
	var tw := nd.create_tween()
	tw.tween_method(turn, 0.0, lay, 0.38 * sqrt(tall) * d.fall_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(_axe_thud.bind(nd.position, away, tall, r[0]["cols"], luck))
	tw.tween_method(turn, lay, lay - 0.05, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_method(turn, lay - 0.05, lay, 0.14).set_ease(Tween.EASE_IN)
	if Vanish.on():
		tw.tween_callback(Vanish.lie.bind(nd, maxf(4.0, d.lie)))
	else:
		tw.tween_interval(d.lie)
		tw.tween_property(nd, "scale", Vector3.ONE * 0.01, 0.45).set_ease(Tween.EASE_IN)
		tw.tween_callback(nd.queue_free)
	_hero_save()

func _axe_thud(at: Vector3, away: Vector3, tall: float, cols: Array, luck: bool) -> void:
	Audio.play("land_hard", at + away * tall * 0.5, 2.0, 0.7)
	_noise_at(at, 9.0)
	shake = maxf(shake, _axed().shake * clampf(tall / 10.0, 0.4, 1.0))
	for i in 5:
		var p := at + away * tall * (0.35 + 0.15 * float(i))
		p.y = _surf_raw(p.x, p.z) + 0.6
		_burst(p, cols[1 + i % 2], 7, 3.2)
	if luck and _materials().has(_axed().wood):
		var w := at + away * 1.5
		w.y = _surf_raw(w.x, w.z) + 0.3
		_drop_item(w, _mat_item(_axed().wood, _axed().wood_count))

# ───── КАЖДЫЙ КАДР ─────

func _car_frame(delta: float) -> void:
	super(delta)
	for c: Vector2i in _axe_live.keys():
		var l: Dictionary = _axe_live[c]
		if not is_instance_valid(l["node"]):
			_axe_live.erase(c)
			continue
		l["t"] = float(l["t"]) - delta
		if float(l["t"]) <= 0.0:   # бросили рубить
			(l["node"] as Node3D).queue_free()
			_axe_draw(tree_at[c], true)
			_axe_live.erase(c)
	if not OS.has_feature("editor"):
		return
	_axe_t += delta
	if _axe_t < 0.9:
		return
	_axe_t = 0.0
	var md := FileWatch.md5(AXE_FILE)
	if _axe_md != "" and md != _axe_md:
		Game.reread(AXE_FILE)
		_axe_d = null
	_axe_md = md

# ───── КНОПКИ В P ─────

func _axe_trial() -> String:
	var it := _make_weapon(1, _weapon_title("topor"), true)
	return "Топор в рюкзаке" if _add_to_inv(it) else "В рюкзаке нет места"

func _axe_regrow() -> String:
	var n := 0
	var kept := PackedInt32Array()
	for c: Vector2i in _axe_off.keys():
		if (_axe_off[c]["cells"] as Dictionary).keys().any(func(q: Vector2i) -> bool: return surf_props.has(q)):   # там уже дом
			kept.append_array([c.x, c.y])
			continue
		_axe_show(c)
		n += 1
	sv["felled"] = kept
	_near_n = -1
	_hero_save()
	return "Выросли снова: %d" % n if n > 0 else "Возвращать нечего"
