extends "res://scripts/dungeon/12n4f_friend_gifts.gd"
# ВЕТКИ ДРУЗЕЙ: очки, что выучено, что от этого меняется. Сами большие умения — 12n4h_friend_ask.gd, данные — config/friend_trees/*.tres (FriendTreeDef).
# Очко — за каждый уровень друга после первого и ещё одно за взросление. Выученное — cr_book[id]["skills"]: ["left0", "right0", …], сохраняется с героем.
# Для других файлов: _ftree(id) — файл друга или null, _ftree_sum(id, "wide") — сколько ветка прибавила, _ftree_free(id) — свободные очки.

const TREES := "res://config/friend_trees/"
var _trees := {}                 # id → FriendTreeDef

func _ftree(id: String) -> FriendTreeDef:
	if _trees.is_empty():
		for f: String in ResourceLoader.list_directory(TREES):
			if f.ends_with(".tres"):
				var t := load(TREES + f) as FriendTreeDef
				if t != null:
					_trees[t.id] = t
		_trees[""] = null
	return _trees.get(id)

func _cr_fresh() -> void:
	_trees = {}
	super()

func _ftree_on(id: String) -> bool:
	return _crd().tree and _crd().asks and _ftree(id) != null

# ветка по названию умения: [список, номер]
func _ftree_node(id: String, key: String) -> FriendNodeDef:
	var t := _ftree(id)
	var list: Array[FriendNodeDef] = t.left if key.begins_with("left") else t.right
	var i := int(key.trim_prefix("left").trim_prefix("right"))
	return list[i] if i < list.size() else null

func _ftree_has(id: String, key: String) -> bool:
	return ((cr_book.get(id, {}) as Dictionary).get("skills", []) as Array).has(key)

func _ftree_all(id: String) -> int:
	return _fr_lvl(id) - 1 + int(bool((cr_book.get(id, {}) as Dictionary).get("grown", false)))

func _ftree_free(id: String) -> int:
	if not _ftree_on(id) or not cr_book.has(id):
		return 0
	var n := _ftree_all(id)
	for k: String in (cr_book[id] as Dictionary).get("skills", []):
		var d := _ftree_node(id, k)
		n -= d.cost if d != null else 0
	return maxi(0, n)

# есть на что потратить
func _ftree_can_any(id: String) -> bool:
	if _ftree_free(id) <= 0:
		return false
	for side: String in ["left", "right"]:
		for i in 9:
			if _ftree_node(id, side + str(i)) == null:
				break
			if _ftree_can(id, side + str(i)):
				return true
	return false

func _ftree_open(id: String, key: String) -> bool:
	var i := int(key.trim_prefix("left").trim_prefix("right"))
	return i == 0 or _ftree_has(id, key.trim_suffix(str(i)) + str(i - 1))

func _ftree_can(id: String, key: String) -> bool:
	return not _ftree_has(id, key) and _ftree_open(id, key) and _ftree_node(id, key).cost <= _ftree_free(id)

func _ftree_learn(id: String, key: String) -> bool:
	if not _ftree_can(id, key):
		return false
	var b: Dictionary = cr_book[id]
	if not b.has("skills"):
		b["skills"] = []
	(b["skills"] as Array).append(key)
	Audio.play("cr_friend", player.global_position, -4.0)
	_hero_save()
	return true

func _ftree_reset(id: String) -> void:
	(cr_book[id] as Dictionary).erase("skills")
	_hero_save()

func _ftree_sum(id: String, what: String) -> float:
	var s := 0.0
	if _ftree_on(id):
		for k: String in (cr_book.get(id, {}) as Dictionary).get("skills", []):
			var d := _ftree_node(id, k)
			if d != null:
				s += float(d.gives.get(what, 0.0))
	return s

func _ftree_help(id: String) -> float:
	return 1.0 + _ftree_sum(id, "help")

# бережёт ли от беды кто-то из друзей рядом: 0 — нет, 1 и больше — полностью. Беды — FriendTreeDef.guards, холод и жара — _fr_help(7), _fr_help(8)
func _fr_guard(what: String) -> float:
	var best := 0.0
	for f: Dictionary in _fr:
		var t := _ftree(f["id"])
		if t != null and t.guards.has(what) and _crd().help and not _fr_out(f):
			best = maxf(best, float(t.guards[what]) * _cr_k(f["id"]) * _ftree_help(f["id"]))
	return best

func _gr_add(id: String, x: float) -> void:
	var was := _ftree_can_any(id)
	super(id, x)
	if not was and _ftree_can_any(id):
		_log(_crd().tree_text % _cr_name(id), Color(1.0, 0.9, 0.6))

# ───── УРОВЕНЬ ДЛЯ ЭКРАНА И БЕСТИАРИЯ ─────

# {lvl, xp 0…1, max — дальше некуда, now, need}; {} — рост выключен
func _gr_view(id: String) -> Dictionary:
	if not _crd().grow:
		return {}
	var a := _gr_at(id)
	var top := int(a[0]) >= _crd().grow_max
	return {"lvl": int(a[0]), "xp": 1.0 if top else clampf(float(a[1]) / float(a[2]), 0.0, 1.0), "max": top, "now": int(a[1]), "need": int(a[2])}

func _fr_bars() -> Array:
	var out := super()
	for f: Dictionary in out:
		f.merge(_gr_view(f["id"]))
		f["points"] = _ftree_can_any(f["id"])
	return out
