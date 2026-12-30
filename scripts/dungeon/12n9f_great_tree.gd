extends "res://scripts/dungeon/12n9e_snow_giant.gd"
# ВЕЛИКИЕ ДЕРЕВЬЯ (config/great_tree.tres, GreatTreeDef): ориентиры, которые видно издалека; вокруг живут существа, редких больше.
# Ставятся самыми последними и заполняют пустоту между другими ориентирами: место выбирается там, откуда до ближайшего из них далеко.
# Места помнит sv["great_trees"], остальной мир от них не сдвигается. Форма — TreeGen, вид вдали — shaders/great_tree.gdshader.

const GT_FILE := "res://config/great_tree.tres"
const GT_FREE := 7               # столько клеток вокруг ствола должно быть пусто и ровно

var great_trees: Array[Dictionary] = []   # {cell, o, node, high}
var _gt_d: GreatTreeDef = null
var _gt_md := ""
var _gt_forms := {}              # вариант → {near, far, shape, high, root}

func _gt_def() -> GreatTreeDef:
	if _gt_d == null:
		_gt_d = load(GT_FILE) as GreatTreeDef if ResourceLoader.exists(GT_FILE) else null
		if _gt_d == null:
			_gt_d = GreatTreeDef.new()
			_gt_d.enabled = false
	return _gt_d

func _snow_build() -> void:
	super()
	_gt_build()

# ───── ГДЕ СТОЯТ ─────

# клетки всех прочих ориентиров
func _gt_others() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for m: Dictionary in captured_places + castles:
		out.append(m["cell"])
	for m: Dictionary in [sand_city, snow_crown]:
		if m.has("cell"):
			out.append(m["cell"])
	return out

func _gt_ok(c: Vector2i) -> bool:
	var h := _fh(c)
	if not _reach(c) or h < _wdef().water_level + 1.0:
		return false
	for y in range(-GT_FREE, GT_FREE + 1):
		for x in range(-GT_FREE, GT_FREE + 1):
			var q := c + Vector2i(x, y)
			if not _inb(q.x, q.y):
				return false
			var i := _idx(q.x, q.y)
			if grid[i] != FLOOR or pool_map[i] == 1 or surf_road[i] == 1 or surf_props.has(q) or absf(_fh(q) - h) > 2.5:
				return false
	return true

# каждое дерево встаёт туда, где вокруг больше всего земли, от которой до ориентиров далеко
func _gt_find(d: GreatTreeDef) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var marks := _gt_others()
	var busy := _busy_cells()
	for m: Dictionary in surf_caves + shelters:
		if m.get("cell") is Vector2i:
			busy.append(m["cell"])
	var cover := d.cover / CELL
	var land: Array[Vector2] = []      # пробы земли
	var spots: Array[Vector2i] = []    # куда можно поставить
	for y in range(12, MAP_H - 12, 12):
		Loading.tick()
		for x in range(12, MAP_W - 12, 12):
			var c := Vector2i(x, y)
			if not _reach(c) or pool_map[_idx(x, y)] == 1:
				continue
			if x % 24 == 0 and y % 24 == 0:
				land.append(Vector2(c))
			if Vector2(c - village_cell).length() * CELL < d.from_home or (wild_cell.x >= 0 and Vector2(c - wild_cell).length() * CELL < d.from_home):
				continue
			if _surf_far(c, busy, 26.0) and _gt_ok(c):
				spots.append(c)
	if land.is_empty():
		return out
	var need := maxi(1, land.size() / 60)   # меньше одной шестидесятой земли ради нового дерева не считается
	for k in d.count:
		Loading.tick()
		var far := land.filter(func(p: Vector2) -> bool: return marks.all(func(m: Vector2i) -> bool: return p.distance_to(Vector2(m)) > cover))
		var best := Vector2i(-1, -1)
		var top := float(need)
		for c: Vector2i in spots:
			if marks.any(func(m: Vector2i) -> bool: return Vector2(c - m).length() * CELL < d.gap):
				continue
			var s := clampf(_fh(c) * 0.1, 0.0, 2.0)   # при равных — повыше
			for p: Vector2 in far:
				if p.distance_to(Vector2(c)) < cover:
					s += 1.0
			if s > top:
				top = s
				best = c
		if best.x < 0:
			break
		out.append(best)
		marks.append(best)
	return out

func _gt_key(d: GreatTreeDef) -> String:
	return str([MAP_W, d.count, d.gap, d.cover, d.from_home])

# ───── ПОСТРОЙКА ─────

func _gt_build() -> void:
	for p: Dictionary in great_trees:
		if is_instance_valid(p["node"]):
			(p["node"] as Node).queue_free()
		for q: Vector2i in p["props"]:
			surf_props.erase(q)
	great_trees.clear()
	surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return not m.has("great_tree"))
	_gt_md = _gt_sum()
	var d := _gt_def()
	if not d.enabled or d.tree == null or Game.nature_only() or try_biome != null:
		return
	var at: Array[Vector2i] = []
	var was: Dictionary = sv.get("great_trees", {})
	if String(was.get("key", "")) == _gt_key(d):
		for a: Array in was["at"]:
			at.append(Vector2i(int(a[0]), int(a[1])))
	else:
		at = _gt_find(d)
		sv["great_trees"] = {"key": _gt_key(d), "at": at.map(func(c: Vector2i) -> Array: return [c.x, c.y])}
	for i in at.size():
		_gt_put(d, at[i], i)
	print("Великие деревья: ", at.size())

# по номеру формы: сетка кубиков, она же вдвое крупнее для дали, и твёрдая форма
func _gt_form(d: GreatTreeDef, k: int) -> Dictionary:
	if _gt_forms.has(k):
		return _gt_forms[k]
	Loading.tick()
	var r := RandomNumberGenerator.new()
	r.seed = hash("great%d" % k)
	var tg := TreeGen.new()
	tg.build(d.tree, r, d.voxel)
	tg.measure()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/great_tree.gdshader")
	mat.set_shader_parameter("far_seen", d.far_seen)
	mat.set_shader_parameter("through", 0.6)
	var t := d.tree
	Loading.tick()
	var near := tg.mesh(t.bark, t.leaf, t.leaf2, mat)
	Loading.tick()
	var far := tg.far().mesh(t.bark, t.leaf, t.leaf2, mat)
	_gt_forms[k] = {"near": near, "far": far, "shape": near.create_trimesh_shape(), "high": tg.crown_y1, "root": tg.root_r}
	return _gt_forms[k]

func _gt_put(d: GreatTreeDef, c: Vector2i, i: int) -> void:
	var f := _gt_form(d, i % d.variants)
	var o := _cc(c)
	o.y = _surf_raw(o.x, o.z)
	for k in 12:   # корни не висят над склоном
		var a := TAU * k / 12.0
		o.y = minf(o.y, _surf_raw(o.x + cos(a) * 4.0, o.z + sin(a) * 4.0) + 0.6)
	var nd := Node3D.new()
	nd.name = "GreatTree%d" % i
	nd.position = o
	nd.rotation.y = float(i) * 2.4
	for j in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = f["near"] if j == 0 else f["far"]
		if j == 0:
			mi.visibility_range_end = 170.0
		else:
			mi.visibility_range_begin = 170.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nd.add_child(mi)
	var body := StaticBody3D.new()
	body.set_meta("climb", true)
	var cs := CollisionShape3D.new()
	cs.shape = f["shape"]
	body.add_child(cs)
	nd.add_child(body)
	world_root.add_child(nd)
	var props: Array[Vector2i] = []
	for y in range(-4, 5):
		for x in range(-4, 5):
			var q := c + Vector2i(x, y)
			if Vector2(x, y).length() < 4.5 and not surf_props.has(q):
				surf_props[q] = "tree" if q == c else "under_tree"
				props.append(q)
	_crown_shut(o, minf(float(f["root"]), 7.0))
	if d.on_map:
		surf_marks.append({"great_tree": true, "cell": c, "kind": "great_tree"})
	great_trees.append({"cell": c, "o": o, "node": nd, "high": f["high"], "props": props})

# ───── СУЩЕСТВА ВОКРУГ ─────

func _gt_near(land: Vector2i) -> bool:
	var mid := (Vector2(land) + Vector2(0.5, 0.5)) * CR_LAND
	var r := (_gt_def().life + CR_LAND * CELL * 0.5) / CELL
	return great_trees.any(func(p: Dictionary) -> bool: return mid.distance_to(Vector2(p["cell"] as Vector2i)) < r)

func _cr_land_density(land: Vector2i) -> float:
	return maxf(super(land), _gt_def().life_density) if _gt_near(land) else super(land)

func _cr_land_rare(land: Vector2i) -> int:
	return mini(super(land), _gt_def().life_rare) if _gt_near(land) else super(land)

# ───── ПРАВКИ НА ХОДУ ─────

func _gt_sum() -> String:
	var out := ""
	for f: String in [GT_FILE, _gt_def().tree.resource_path if _gt_def().tree != null else ""]:
		if f != "" and FileAccess.file_exists(f):
			out += FileAccess.get_md5(f)
	return out

func _sand_hot() -> void:
	super()
	if not surface or try_biome != null or Game.nature_only() or not OS.has_feature("editor") or not FileAccess.file_exists(GT_FILE):
		return
	if _gt_md != _gt_sum():
		if _gt_def().tree != null:
			Game.reread(_gt_def().tree.resource_path)
		_gt_d = Game.reread(GT_FILE) as GreatTreeDef
		_gt_forms.clear()
		_gt_build()
