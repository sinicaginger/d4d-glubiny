extends "res://scripts/dungeon/07h_real_look.gd"
# СКАЗОЧНЫЕ ДЕРЕВЬЯ И КУСТЫ в мире: config/fairy_trees (FairyTreeDef), общее — config/fairy_look.tres (FairyLookDef).
# Собирают их в пульте: P → «Мир» → «Земля» → «★ Деревья и кусты» (scripts/ui/lab_fairy.gd). Форма — FairyGen, сетки — FairyMesh.
# Расставляет обычный _surf_trees (07f_surface.gd): здесь только ответы на его вопросы — кто растёт в биоме, как часто, какой он.
# Без галочки enabled все ответы прежние, и мир прежний до последнего дерева.

const FY_LOOK := "res://config/fairy_look.tres"
const FY_DIR := "res://config/fairy_trees"

var fy_kit: FairyMesh
var _fy_lands := {}      # биом (id) → {trees: [[порода, вес], …], sum, wood: есть ли среди них дерево}
var _fy_made := {}       # порода и вариант → [ближняя сетка, средняя, дальняя]
var _fy_gens := {}      # порода и вариант → форма, только пока строится мир
var _fy_sig := ""        # что посажено в этом мире: иначе посаженное — мир строить заново

func _fy_conf() -> FairyLookDef:
	return load(FY_LOOK) as FairyLookDef if ResourceLoader.exists(FY_LOOK) else null

func _fy_all() -> Array[FairyTreeDef]:
	var out: Array[FairyTreeDef] = []
	for pth: String in Game._list_res(FY_DIR):
		var f := load(pth) as FairyTreeDef
		if f != null:
			out.append(f)
	return out

# от чего зависит, где они стоят
func _fy_places() -> String:
	var l := _fy_conf()
	if l == null or not l.enabled:
		return ""
	return str([l.many] + _fy_all().filter(func(f: FairyTreeDef) -> bool: return not f.lands.is_empty() and f.often > 0.0).map(func(f: FairyTreeDef) -> Array:
		return [f.resource_path, f.lands, f.often, f.plant, f.tall, f.vary, f.crown_wide]))

func _fy_ready() -> void:
	_fy_lands.clear()
	_fy_made.clear()
	_fy_sig = _fy_places()
	fy_kit = null
	if _fy_sig == "":
		return
	var l := _fy_conf()
	fy_kit = FairyMesh.new(l)
	for f in _fy_all():
		if f.often <= 0.0 or f.lands.is_empty():
			continue
		# столкновения и место вокруг — по размеру, крутить их незачем
		f.space = 0 if f.plant == 1 or f.tall < 1.5 else 1 if f.tall < 12.0 else 2
		f.collision = f.plant != 1 and f.tall > 1.5
		f.collision_crown = false
		f.collision_roots = false
		for id: String in f.lands:
			if not _fy_lands.has(id):
				_fy_lands[id] = {"trees": [], "sum": 0.0, "wood": false}
			var w := f.often * l.many * CELL * CELL / 10000.0
			_fy_lands[id]["trees"].append([f, w])
			_fy_lands[id]["sum"] += w
			if f.plant == 0:
				_fy_lands[id]["wood"] = true

# сетки всех пород, чьи земли есть в этом мире, — сразу во всех потоках: по одной загрузка мира ждала бы их по очереди
func _fy_warm() -> void:
	_fy_gens.clear()
	if fy_kit == null:
		return
	var sbs := _surf_biomes()
	var here := {}
	for i in surf_bmap:
		here[i] = true
	var todo: Array = []
	var known := {}
	for i: int in here:
		var b: SurfaceBiomeDef = sbs[mini(i, sbs.size() - 1)]
		for t: Array in _fy_lands.get(b.id, {}).get("trees", []):
			var f := t[0] as FairyTreeDef
			if known.has(f):
				continue
			known[f] = true
			fy_kit.ready_mats(f)
			for k in maxi(1, int(_wdef().tree_variants)):
				todo.append([f, "%s#%d" % [f.resource_path, k]])
	if todo.is_empty():
		return
	var made: Array = []
	made.resize(todo.size())
	Loading.wait_group(WorkerThreadPool.add_group_task(func(i: int) -> void:
		var g := _tree_shape(todo[i][0], todo[i][1]) as FairyGen
		made[i] = [g, fy_kit.helper().trio(g)], todo.size(), -1, true))
	for i in todo.size():
		_fy_gens[todo[i][1]] = made[i][0]
		_fy_made[todo[i][1]] = made[i][1]

func _surf_trees() -> void:
	_fy_ready()
	_fy_warm()
	super()
	_fy_gens.clear()

# корни лежат на земле, и трава их не прячет. Зовёт 12s3_loot.gd, когда вытаптывает под сундуками
func _fairy_bare(img: Image) -> void:
	if fy_kit == null:
		return
	for c: Vector2i in tree_at:
		var b: Dictionary = tree_at[c][0]
		if not (b["mm"] as Array).is_empty():
			_fairy_bare_one(img, (b["mm"][0] as MultiMesh).mesh, b["xs"][int(tree_at[c][1])])

func _fairy_bare_one(img: Image, m: Mesh, xf: Transform3D) -> void:
	if m == null or not m.has_meta("roots"):
		return
	for pts: PackedVector3Array in m.get_meta("roots"):
		for i in pts.size():
			call("_angel_bare", img, xf * pts[i], 0.42)      # 12p_angel.gd

# где есть сказочное дерево, прежние не растут; один куст или гриб их не вытесняет
func _tree_chance(b: SurfaceBiomeDef) -> float:
	var e: Dictionary = _fy_lands.get(b.id, {})
	var was := super(b)
	return was if e.is_empty() else float(e["sum"]) + (0.0 if e["wood"] else maxf(was, 0.0))

func _tree_pick(b: SurfaceBiomeDef, rng: RandomNumberGenerator) -> TreeDef:
	var e: Dictionary = _fy_lands.get(b.id, {})
	if e.is_empty():
		return super(b, rng)
	var k := rng.randf() * _tree_chance(b)
	for t: Array in e["trees"]:
		k -= float(t[1])
		if k <= 0.0:
			return t[0]
	return super(b, rng) if not e["wood"] and not b.trees.is_empty() else e["trees"][-1][0]

func _tree_turn(td: TreeDef, rng: RandomNumberGenerator) -> Basis:
	return Basis(Vector3.UP, rng.randf() * TAU) if td is FairyTreeDef else super(td, rng)

func _tree_colors(t: TreeDef, b: SurfaceBiomeDef) -> Array:
	var f := t as FairyTreeDef
	return super(t, b) if f == null else [f.bark_a, f.leaf_mid, f.leaf_light]

func _tree_shape(td: TreeDef, skey: String) -> TreeGen:
	if not td is FairyTreeDef:
		return super(td, skey)
	if _fy_gens.has(skey):
		return _fy_gens[skey]
	var r := RandomNumberGenerator.new()
	r.seed = hash("fairy" + skey) + int(surf_loc.get("seed", 1))
	var g := FairyGen.new()
	g.build(td, r)
	g.set_meta("key", skey)
	return g

func _tree_pair(tg: TreeGen, b: SurfaceBiomeDef, far: bool) -> Array:
	if not tg is FairyGen:
		return super(tg, b, far)
	var k: String = tg.get_meta("key")
	if not _fy_made.has(k):
		_fy_made[k] = fy_kit.trio(tg as FairyGen)
	return _fy_made[k]

# ───── ПРАВКА НА ХОДУ ─────

## записали файлы: растения переодеваются на своих местах, а сменилось, где и сколько их, — ждём постройки мира
func _fairy_wrote(paths: Array) -> void:
	var mine := paths.filter(func(p: String) -> bool: return p == FY_LOOK or p.begins_with(FY_DIR + "/"))
	if mine.is_empty() or not surface:
		return
	for p: String in mine:
		if ResourceLoader.exists(p):
			Game.reread(p)
	if _fy_places() != _fy_sig:
		hot_waits = true
	if fy_kit == null:
		return
	fy_kit.repaint()
	var again := mine.has(FY_LOOK)
	for k: String in _fy_made.keys():
		if again or mine.has(k.get_slice("#", 0)):
			_fy_made.erase(k)
	for key: String in _rl_items:
		var skey := key.substr(key.find("|") + 1)
		if skey.begins_with(FY_DIR) and not _fy_made.has(skey):
			_fy_dress(skey)

# новые сетки — всем копиям этой породы сразу, в каком бы биоме они ни стояли
func _fy_dress(skey: String) -> void:
	var f := load(skey.get_slice("#", 0)) as FairyTreeDef
	if f == null:
		return
	_fy_made[skey] = fy_kit.trio(_tree_shape(f, skey) as FairyGen)
	for key: String in _rl_items:
		if key.substr(key.find("|") + 1) != skey:
			continue
		for i in 3:
			for mm: Variant in _rl_items[key]["sets"][i]:
				if is_instance_valid(mm):
					mm.mesh = _fy_made[skey][i]
		for mm: Variant in _rl_items[key]["shades"]:
			if is_instance_valid(mm):
				mm.mesh = _shade_mesh(_fy_made[skey][0])

## краски, которым нужна дырка перед камерой (10b_ro_camera.gd)
func _fairy_mats() -> Array:
	var out: Array = []
	if fy_kit != null:
		for k: String in fy_kit.mats:
			for kind: String in ["leaf", "rope", "wood", "decor"]:
				if fy_kit.mats[k].has(kind):
					out.append(fy_kit.mats[k][kind])
	return out

## поставить одно перед героем: посмотреть в самом мире, ничего не сажая. Прежнее пробное исчезает
var _fy_try: MeshInstance3D
var _fy_try_kit: FairyMesh

func _fairy_trial(v: Dictionary) -> String:
	if not surface:
		return "Ты в пещере: выйди на землю."
	var f := FairyTreeDef.new()
	for nm: String in v:
		f.set(nm, v[nm])
	if is_instance_valid(_fy_try):
		_fy_try.queue_free()
	var r := RandomNumberGenerator.new()
	r.randomize()
	var g := FairyGen.new()
	g.build(f, r)
	_fy_try_kit = FairyMesh.new(_fy_conf())
	_fy_try = MeshInstance3D.new()
	_fy_try.mesh = _fy_try_kit.one(g, 0)
	var way: Vector3 = -cam.global_basis.z
	way = Vector3(way.x, 0.0, way.z).normalized()
	var p: Vector3 = player.global_position + way * (g.crown_r + 4.0)
	_fy_try.position = Vector3(p.x, _surf_h(p), p.z)
	world_root.add_child(_fy_try)
	return "Стоит прямо перед тобой. Это проба: пропадёт, когда выйдешь из мира."
