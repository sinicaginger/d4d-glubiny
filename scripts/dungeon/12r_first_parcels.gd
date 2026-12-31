extends "res://scripts/dungeon/12q_pal.gd"
# ПЕРВЫЕ ЧЕТЫРЕ ПОСЫЛКИ — ПРИКЛЮЧЕНИЯ. Пока они не доставлены, на почте и в приютах дают только очередную из них.
# 1 — по дороге спасаешь друга, 2 — на дороге спит зверь, в награду мотоцикл, 3 — на скалу по верёвке, 4 — погоня.
# Числа и слова — config/first_parcels.tres (FirstParcelsDef), сами грузы — config/cargo/12…16.
# Что уже сделано, хранится у героя в poi_done: fp:1 … fp:4, fp:moto. Галочка снята — ни одна функция здесь ничего не меняет.

const FP_FILE := "res://config/first_parcels.tres"
const FP_CARGO := ["12_pervaya_pirog", "13_vtoraya_remni", "14_tretya_linza", "15_chetvertaya_karta"]
const FP_NO_ROCK := "16_tretya_bez_skaly"   # подходящей скалы рядом не нашлось
const FP_WAKE := 58.0        # с какого расстояния до места на дороге там появляются друг, собаки или зверь, м

var _fp_d: FirstParcelsDef
var _fp_md := ""
var _fp_t := 0.0
var _fp_md_t := 0.0
var _fp_plain := false       # сейчас рисуется карточка такой посылки: стражи и обычных слов про дорогу в ней нет
var _fp_tall := false        # и адресат в ней на скале
var _fp_rock := {}           # клетки верха скалы, где ставим человека (пусто — обычное место)
var _fp_friend := {}         # {c — существо, foes}
var _fp_beast := {}          # {e — враг}
var _fp_hand := false        # человек на скале договорит и сразу даст следующую посылку
var _fp_run := {}            # погоня: {foes, trail, gap, wave, left}

func _fp() -> FirstParcelsDef:
	if _fp_d == null:
		_fp_d = load(FP_FILE) as FirstParcelsDef if ResourceLoader.exists(FP_FILE) else FirstParcelsDef.new()
	return _fp_d

# сколько из четырёх доставлено
func _fp_n() -> int:
	for i in 4:
		if not poi_done.has("fp:%d" % (i + 1)):
			return i
	return 4

# сейчас их черёд. Герой, у которого уже есть мотоцикл или погашена вышка, не возвращается к началу
func _fp_on() -> bool:
	if not _dlv_on() or not _fp().enabled or CFG.test_on:
		return false
	var n := _fp_n()
	return n < 4 and (n > 0 or not _fp_out().is_empty() or not _veh_have(0) and not _veh_have(1) and not _tr_towers().any(func(p: Dictionary) -> bool: return bool(p["done"])))

func _fp_is(c: Dictionary) -> bool:
	return c.has("fp")

# взятая и ещё не отданная: на спине или на земле
func _fp_out() -> Dictionary:
	for c: Dictionary in _cargos() + cargo_ground:
		if _fp_is(c):
			return c
	return {}

func _fp_foot(c: Dictionary) -> Vector2i:
	var a: Array = c.get("foot", c["to"])
	return Vector2i(int(a[0]), int(a[1]))

# ───── ЧТО ПРЕДЛОЖИТЬ ─────

func _dlv_make_offers(from: Vector2i, vi: int, n: int) -> Array:
	if not _fp_on() or vi == -9:   # −9 — кем-то обронённые посылки (12i_shelters.gd)
		return super(from, vi, n)
	if not _fp_out().is_empty():
		return []
	var c := _fp_make(from, vi)
	return [c] if not c.is_empty() else super(from, vi, n)

func _fp_make(from: Vector2i, vi: int) -> Dictionary:
	_dlv()
	var k := _fp_n()
	var d := _fp()
	var c := {}
	if k == 2:
		var r := _fp_rock_find(from)
		if not r.is_empty():
			var top: Vector2i = r["top"]
			var foot: Vector2i = r["foot"]
			c = _cargo_new(FP_CARGO[2], {"cell": top, "vi": -2, "name": d.rock_name, "dist": Vector2(top - from).length() * CELL})
			c["foot"] = [foot.x, foot.y]
	if c.is_empty():
		var o := _fp_dest(from, vi, [d.way_1, d.way_2, d.way_3, d.way_4][k])
		if o.is_empty():
			return {}
		c = _cargo_new(FP_NO_ROCK if k == 2 else FP_CARGO[k], o)
	c["fp"] = k + 1
	return c

# почта или приют, до которого путь ближе всего к нужной длине. Лучше новое место, слабая земля и находки вдоль дороги
func _fp_dest(from: Vector2i, vi: int, want: float) -> Dictionary:
	var all := _dlv_places("village", vi) + _dlv_places("shelter", vi)
	for o: Dictionary in all:
		o["dist"] = Vector2((o["cell"] as Vector2i) - from).length() * CELL
	all = all.filter(func(o: Dictionary) -> bool: return float(o["dist"]) > 40.0 and _dry_ok(o["cell"]))
	var ok := all.filter(func(o: Dictionary) -> bool: return _land_level(o["cell"]) <= _might() + _fp().rock_land)
	if not ok.is_empty():   # пусть ближе, зато земля по силам
		all = ok
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(float(a["dist"]) - want * 0.75) < absf(float(b["dist"]) - want * 0.75))
	var best := {}
	var bs := INF
	for o: Dictionary in all.slice(0, 14):   # пути считаем только для самых подходящих
		var way := _dry_way(from, o["cell"])
		if way.is_empty() or _dry_raid(way):
			continue
		var s := absf(_dry_len(way) - want) / want
		s += _fp_hard(way)
		s += 0.3 if poi_done.has("dlv%d" % int(o["vi"])) else 0.0
		s -= 0.15 * float(mini(2, _fp_finds(way).size()))
		if s < bs:
			bs = s
			best = o
	return best

# насколько земля по дороге сильнее героя
func _fp_hard(way: Array[Vector2i]) -> float:
	return float(maxi(0, _fp_top(way) - _might() - 4)) * 0.1

# самая сильная земля на пути, уровень
func _fp_top(way: Array[Vector2i]) -> int:
	var top := 0
	for i in range(0, way.size(), 5):
		top = maxi(top, _land_level(way[i]))
	return top

# видно ли отсюда замок: стены высокие, выше деревьев
func _fp_sees(a: Vector2i, b: Vector2i) -> bool:
	var n := int(Vector2(b - a).length())
	if n * CELL > 800.0:
		return false
	for k in range(2, n - 14, 2):
		var t := float(k) / float(n)
		if _fh(Vector2i(Vector2(a).lerp(Vector2(b), t))) > lerpf(_fh(a) + 1.7, _fh(b) + 12.0, t):
			return false
	return true

# находки у дороги, о которых герой ещё не знает
func _fp_finds(way: Array[Vector2i]) -> Array:
	var r := _fp().find_near / CELL
	if r <= 0.0:
		return []
	return finds.filter(func(f: Dictionary) -> bool:
		if bool(f["done"]) or (f["def"] as FindDef).kind == 4 or poi_done.has("k" + String(f["key"]).substr(1)):
			return false
		for i in range(way.size() / 5, way.size(), 6):   # не у самого порога
			if Vector2(way[i] - (f["cell"] as Vector2i)).length() < r:
				return true
		return false)

# ───── СКАЛА: наверх не дойти, но достаёт верёвка ─────

func _fp_castle() -> Vector2i:
	if has_method("_keep_spot"):
		var p: Vector3 = call("_keep_spot")
		if p != Vector3.INF:
			return _cell_of(p)
	var best := Vector2i(-1, -1)
	var bd := INF
	for p: Dictionary in castles:
		var far := Vector2((p["cell"] as Vector2i) - village_cell).length() + (0.0 if (p["def"] as CastleDef).plan == 0 else 1000.0)
		if far < bd:
			bd = far
			best = p["cell"]
	return best

func _fp_rock_find(from: Vector2i) -> Dictionary:
	var d := _fp()
	var rd := _rope_def()
	if not rd.enabled or dry_map.size() != MAP_W * MAP_H:
		return {}
	var hi := minf(d.rock_max, minf(rd.throw_height, rd.length * 0.6))
	var look := int(d.rock_look / CELL)
	var box := Rect2i(from - Vector2i.ONE * look, Vector2i.ONE * look * 2).intersection(Rect2i(6, 6, MAP_W - 12, MAP_H - 12))
	var been := {}
	var list: Array = []   # [оценка, клетки верха, подножие, край, высота]
	var keep := _fp_castle()
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * MAP_W + x
			if dry_map[i] != 1 or been.has(i):
				continue
			var cells := PackedInt32Array([i])   # связный кусок, куда пешком не попасть
			been[i] = true
			var at := 0
			while at < cells.size():
				var q := cells[at]
				at += 1
				for nb: int in [q - 1, q + 1, q - MAP_W, q + MAP_W]:
					if nb >= 0 and nb < dry_map.size() and dry_map[nb] == 1 and not been.has(nb):
						been[nb] = true
						cells.append(nb)
			if cells.size() < 20:
				continue
			var edge := _fp_edge(cells, hi)
			if edge.is_empty():
				continue
			var foot: Vector2i = edge["foot"]
			var far := Vector2(foot - from).length() * CELL
			if far < 60.0:
				continue
			var s := absf(far - d.way_3 * 0.75) / d.way_3 + float(maxi(0, _land_level(foot) - _might() - 3)) * 0.1
			if keep.x >= 0 and _fp_sees(edge["top"], keep):
				s -= 0.5
			edge["s"] = s
			list.append(edge)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["s"]) < float(b["s"]))
	var best := {}
	var bs := INF
	for e: Dictionary in list.slice(0, 14):   # по прямой близко, а обходить может быть далеко
		var way := _dry_way(from, e["foot"])
		if way.is_empty() or _dry_len(way) > d.way_3 * 2.5 or _dry_raid(way):
			continue
		if _fp_top(way) > _might() + d.rock_land:   # пешком через такую землю не пройти
			continue
		var s := float(e["s"]) + absf(_dry_len(way) - d.way_3) / d.way_3 + _fp_hard(way)
		if s < bs and _fp_climbs(e):
			bs = s
			best = e
	return best

# где подойти к скале и где на ней стоять человеку: {foot, top, dir}
func _fp_edge(cells: PackedInt32Array, hi: float) -> Dictionary:
	var best := {}
	var bs := INF
	var on := {}
	for q in cells:
		on[q] = true
	for n in range(0, cells.size(), maxi(1, cells.size() / 1500)):
		var c := Vector2i(cells[n] % MAP_W, cells[n] / MAP_W)
		for v: Vector2i in N4:
			for r in range(1, 5):
				var q := c + v * r
				if not _inb(q.x - 3, q.y - 3) or not _inb(q.x + 3, q.y + 3):
					break
				if on.has(_idx(q.x, q.y)):
					break
				if dry_map[_idx(q.x, q.y)] != 2:
					continue
				var h := _fh(c) - _fh(q)
				if h >= _fp().rock_min and h <= hi:
					var top := _fp_stand(c, -v, on)
					var s := absf(h - 9.0)   # не слишком низко и не слишком высоко
					if top.x >= 0 and s < bs:
						bs = s
						best = {"foot": q, "top": top, "dir": -v}
				break
	return best

# ровное место наверху, шагов на пять от края
func _fp_stand(c: Vector2i, v: Vector2i, on: Dictionary) -> Vector2i:
	for k in [3, 4, 2, 5, 6]:
		for side in [0, 1, -1, 2, -2]:
			var q: Vector2i = c + v * int(k) + Vector2i(v.y, v.x) * int(side)
			var ok := true
			for y in range(-1, 2):
				for x in range(-1, 2):
					var n := q + Vector2i(x, y)
					if not _inb(n.x, n.y) or not on.has(_idx(n.x, n.y)) or surf_props.has(n) or absf(_fh(n) - _fh(q)) > 0.7:
						ok = false
			if ok and _dlv_even(c, q):
				return q
	return Vector2i(-1, -1)

# зацепится ли крюк: те же проверки, что у самой верёвки
func _fp_climbs(e: Dictionary) -> bool:
	var v: Vector2i = e["dir"]
	var foot: Vector2i = e["foot"]
	var p := _cc(foot)
	p.y = _surf_raw(p.x, p.z) + 0.9
	var pl := _rope_scan(p, Vector3(v.x, 0, v.y), 6.0, 0.0)
	return not pl.is_empty() and bool(pl["ok"]) and bool(pl["up"]) and bool(pl["terrain"]) \
		and (pl["anchor"] as Vector3).y > _fh(e["top"]) - 1.3   # до самого верха, а не до уступа на полпути

# мир построили заново, и скала могла стать другой: тогда несём в ближайшее обычное место
func _fp_rock_check() -> void:
	for c: Dictionary in _cargos() + cargo_ground:
		if not c.has("foot"):
			continue
		var top := _dlv_cell(c)
		var foot := _fp_foot(c)
		if _inb(top.x, top.y) and dry_map.size() == MAP_W * MAP_H and dry_map[_idx(top.x, top.y)] == 1 and dry_map[_idx(foot.x, foot.y)] == 2:
			continue
		var o := _fp_dest(_cell_of(player.global_position), -9, _fp().way_3)
		if o.is_empty():
			continue
		c.erase("foot")
		var at: Vector2i = o["cell"]
		c["id"] = FP_NO_ROCK
		c["to"] = [at.x, at.y]
		c["vi"] = int(o["vi"])
		c["name"] = String(o["name"])
		c["dist"] = float(o["dist"])
		_log(_dlv().moved.replace("{to}", _dlv_place(c)), Color(1.0, 0.85, 0.6))

func _dlv_aim(c: Dictionary) -> bool:
	if c.has("foot"):
		return false   # скалу проверяет _fp_rock_check
	return super(c)

func _goal_build(to: Vector2i) -> void:
	if cargo.has("foot") and _dlv_cell(cargo) == to:
		var v := _fp_foot(cargo) - to
		_fp_rock = {"to": to + (Vector2i(signi(v.x), 0) if absi(v.x) > absi(v.y) else Vector2i(0, signi(v.y)))}
	super(to)
	_fp_rock = {}

func _dlv_spot(c0: Vector2i, a: float, b: float, look := Vector2.ZERO, even := false) -> Vector2i:
	return _fp_rock["to"] if not _fp_rock.is_empty() else super(c0, a, b, look, even)

func _fp_up(c: Dictionary) -> bool:
	return player.global_position.y > _fh(_dlv_cell(c)) - 1.5

func _dlv_foot(c: Dictionary) -> Vector2i:
	if not c.has("foot"):
		return super(c)
	return _fp_foot(c)

# ───── КАРТОЧКА, СЛОВА, СПИСОК СПРАВА ─────

func _cargo_card(c: Dictionary, from: Vector2i, who: String) -> Dictionary:
	if not _fp_is(c):
		return super(c, from, who)
	var o := c.duplicate(true)
	if c.has("foot"):
		o["to"] = c["foot"]
	_fp_plain = true
	_fp_tall = c.has("foot")
	var out := super(o, from, who)
	_fp_plain = false
	return out

func _guard_plan(a: Vector2i, b: Vector2i, rich: bool, beat: Array = []) -> Dictionary:
	return {"short": [] as Array[Vector2i], "open": false, "spots": []} if _fp_plain else super(a, b, rich, beat)

func _card_more(from: Vector2i, to: Vector2i) -> String:
	if not _fp_plain:
		return super(from, to)
	var way := _dry_way(from, to)
	var out := "\n" + _dlv().card_round.replace("{m}", str(int(round(_dry_len(way) / 10.0)) * 10)) if not way.is_empty() else ""
	return out + ("\n" + _fp().rock_card if _fp_tall else "")

func _card_foes(top: int) -> String:
	return "" if _fp_plain else super(top)

func _post_talk() -> void:
	if _post_offers.is_empty() and _fp_on() and not _fp_out().is_empty():
		_post_words = _fp().wait_text
	super()

# пока идут эти посылки, жители сами посылок не дают: одна цель за раз
func _new_quest(only: Array = []) -> Dictionary:
	return super(only.filter(func(k: Variant) -> bool: return String(k) != "deliver")) if only.size() > 1 and only.has("deliver") and _fp_on() else ({} if only == ["deliver"] and _fp_on() else super(only))

func _delivery_section() -> Dictionary:
	var out := super()
	if out.is_empty() or not cargo.has("foot") or _fp_up(cargo):
		return out
	var foot := _cc(_fp_foot(cargo))
	var near := surface and Vector2(foot.x - player.global_position.x, foot.z - player.global_position.z).length() < 40.0
	var was := _dlv().goal_near.replace("{who}", _goal_who(-2))
	var lines: Array = (out["lines"] as Array).filter(func(l: Dictionary) -> bool: return String(l["text"]) != was)
	if near and not rope_on:
		lines.append({"text": _fp().rock_near, "state": 1})
	out["lines"] = lines
	return out

# первый шаг истории про посылки: их теперь четыре
func _fp_story_step() -> StoryStepDef:
	var d := _story()
	if d != null:
		for s: StoryStepDef in d.steps:
			if s.kind == 11:
				return s
	return null

func _story_need(s: StoryStepDef) -> int:
	return story_n + 4 - _fp_n() if _fp_on() and s == _fp_story_step() and s == _story_step() else super(s)

func _story_fmt(t: String) -> String:
	if t != "" and world_on and _fp().enabled and (_fp_on() or poi_done.has("fp:1")):
		var s := _fp_story_step()
		if s != null and t == s.title:
			return _fp().story_title
		if s != null and t == s.text:
			return _fp().story_text
	return super(t)

# ───── ДОРОГА ─────

# на первых двух по дороге свои встречи, чужих стай рядом нет. Дальше тихих посылок не бывает: работает «Дорога с передышками»
func _dlv_quiet() -> bool:
	if not _fp().enabled or _dlv().quiet_n >= 100:
		return super()
	if _fp_on():
		return _fp_n() < 2 and not _fp_plain
	return false if poi_done.has("fp:4") else super()

func _guards_set() -> void:
	if not _fp_is(cargo):
		super()
		return
	_way_short = []
	_way_open = false
	_guards_off()

# у взятой посылки сразу решено, где на дороге что ждёт: [x, y]
func _cargo_take(c: Dictionary) -> void:
	super(c)
	if not _fp_is(c) or c.has("met"):
		return
	c["met"] = true
	var from := _cell_of(player.global_position)
	var way := _dry_way(from, _dlv_foot(c))
	var n := int(c["fp"])
	if n <= 3 and not poi_done.has("fp:pal") and _fp_friend_id() != "":
		_fp_mark(c, "pal", way, 0.35 if n == 1 else 0.22)
	if n == 2 and Game.enemy_defs.has(_fp().beast):
		_fp_mark(c, "beast", way, 0.65)
	if c.has("foot") and _rope_count() == 0:
		_rope_give_more()
	var fs := _fp_finds(way)
	if not fs.is_empty() and _fp().find_text != "":
		var f: Dictionary = fs[0]
		for o: Dictionary in fs:   # самое близкое к началу дороги: свернуть, пока интересно
			if Vector2((o["cell"] as Vector2i) - from).length() < Vector2((f["cell"] as Vector2i) - from).length():
				f = o
		_find_learn(f, false)
		_surf_reveal(f["cell"], 6)
		_log(_fp().find_text.replace("{side}", GOAL_SIDES[posmod(int(round(Vector2((f["cell"] as Vector2i) - from).angle() / (PI * 0.25))), 8)]), Color(0.95, 0.85, 0.55))
	_hero_save()

func _rope_give_more() -> void:
	var it := _make_rope(maxi(1, _rope_def().start_count))
	_rope_given = true
	if not _add_to_inv(it):
		_drop_item(player.global_position + _look_flat(), it)
	_log("Верёвка ×%d" % int(it["count"]), Color(0.9, 0.8, 0.55))

# открытое место на дороге около доли k пути
func _fp_mark(c: Dictionary, key: String, way: Array[Vector2i], k: float) -> void:
	var best := Vector2i(-1, -1)
	var bs := -INF
	for i in range(int(float(way.size()) * (k - 0.1)), int(float(way.size()) * (k + 0.12))):
		if i < 12 or i >= way.size() - 10:
			continue
		var s := -absf(float(i) / float(way.size()) - k) * 20.0
		if _fp_boss_near(way[i]):
			s -= 40.0
		for y in range(-2, 3):
			for x in range(-2, 3):
				var q := way[i] + Vector2i(x, y)
				if _inb(q.x, q.y) and dry_map[_idx(q.x, q.y)] == 2 and pool_map[_idx(q.x, q.y)] == 0 and absf(_fh(q) - _fh(way[i])) < 1.0:
					s += 1.0
		if s > bs:
			bs = s
			best = way[i]
	if best.x < 0 and way.size() > 30:
		best = way[way.size() / 2]
	if best.x >= 0:
		c[key] = [best.x, best.y]

# босс земли рядом: в одну драку с ним нашу встречу не ставим
func _fp_boss_near(q: Vector2i) -> bool:
	var p := _cc(q)
	return enemies.any(func(e: Dictionary) -> bool: return e.has("fboss") and float(e["hp"]) > 0.0 and Vector2((e["home"] as Vector3).x - p.x, (e["home"] as Vector3).z - p.z).length() < 45.0)

# на первых двух дорогах боссы земель не бросаются издали и отходят с тропы, как и стаи
func _fp_bosses(calm: bool) -> void:
	for e: Dictionary in enemies:
		if not e.has("fboss") or bool(e["aggro"]) or e.has("fp_home") == calm:
			continue
		if calm and not e.has("calm"):
			e["fp_home"] = e["home"]
			e["calm"] = true
			_dry_aside(e, _way_now)
		elif not calm:
			e["home"] = e["fp_home"]
			e.erase("fp_home")
			e.erase("calm")

func _fp_near(c: Dictionary, key: String, r: float) -> bool:
	if not c.has(key):
		return false
	var p := _cc(Vector2i(int(c[key][0]), int(c[key][1])))
	return Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length() < r

func _fp_foe(kind: String, p: Vector3, add: int) -> Dictionary:
	var e := _spawn_enemy(p, kind, maxi(1, _might() + add))
	if e.is_empty():
		return e
	var en: Node3D = e["node"]
	e["gy"] = _surf_h(p)
	en.global_position = Vector3(p.x, float(e["gy"]) + float(e["y"]), p.z)
	e["home"] = en.global_position
	e["wander"] = e["home"]
	return e

func _fp_gone(list: Array) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var e := enemies[i]
		if not list.any(func(o: Dictionary) -> bool: return is_same(o, e)):
			continue
		if is_same(e, lock_e):
			_lock_clear()
		if is_same(e, focus_enemy):
			focus_enemy = {}
		if is_instance_valid(e["node"]):
			_burst((e["node"] as Node3D).global_position + Vector3(0, 0.4, 0), Color(0.6, 0.6, 0.55), 6, 2.0)
			(e["node"] as Node3D).queue_free()
		enemies.remove_at(i)

# ───── 1. ДРУГ ─────

func _fp_friend_id() -> String:
	for id: String in _fp().friends:
		if _cr_def(id) != null and not _cr_friend(id):
			return id
	return ""

func _fp_friend_tick(c: Dictionary) -> void:
	if _fp_friend.is_empty():
		if c.has("pal_ok") or not _fp_near(c, "pal", FP_WAKE):
			return
		var id := _fp_friend_id()
		if id == "":
			c["pal_ok"] = true
			return
		var p := _dlv_at(Vector2i(int(c["pal"][0]), int(c["pal"][1])))
		var pet := _cr_spawn_near(id, p)
		if pet.is_empty():
			return
		pet["fp"] = true
		var foes: Array = []
		var kinds: Array = _fp().friend_foes.filter(func(k: String) -> bool: return Game.enemy_defs.has(k))
		for i in kinds.size():
			var a := TAU * float(i) / float(kinds.size()) + 0.6
			var e := _fp_foe(String(kinds[i]), p + Vector3(cos(a), 0, sin(a)) * 2.6, _fp().friend_foe_level)
			if not e.is_empty():
				foes.append(e)
		_fp_friend = {"c": pet, "foes": foes, "said": false}
		return
	var pet: Dictionary = _fp_friend["c"]
	if not _cr_alive(pet):   # ушли далеко или мир построен заново: вернёмся — всё будет ждать
		_fp_gone(_fp_friend["foes"])
		_fp_friend = {}
		return
	if not bool(_fp_friend["said"]) and _fp_near(c, "pal", 40.0):
		_fp_friend["said"] = true
		_say(_fp().friend_cry, 3.0)
		_cr_cry(pet["def"], (pet["node"] as Node3D).position, 2.0, 1.3)
	if (_fp_friend["foes"] as Array).any(_wev_alive):
		return
	if driving or (pet["node"] as Node3D).position.distance_to(player.global_position) > 14.0:
		return   # подойди: он не побежит через пол-поля
	c["pal_ok"] = true
	_fp_friend = {}
	poi_done.append("fp:pal")
	pet.erase("fp")
	_cr_befriend(pet)

# спасаемый не убегает: жмётся к земле и пищит
func _cr_live(c: Dictionary, pp: Vector3, speed: float, delta: float) -> void:
	if not c.has("fp"):
		super(c, pp, speed, delta)
		return
	var lk: CreatureLook = c["node"]
	c["cry"] = float(c["cry"]) - delta
	if float(c["cry"]) <= 0.0:
		c["cry"] = randf_range(2.0, 4.0)
		if lk.position.distance_to(pp) < 45.0:
			_cr_cry(c["def"], lk.position + Vector3(0, 0.4, 0), 0.0, 1.3)
	lk.scared = 1.0
	lk.step(delta, 0.0)

func _cr_reach() -> Dictionary:
	var c := super()
	return {} if c.has("fp") else c

# ───── 2. ЗВЕРЬ НА ДОРОГЕ И МОТОЦИКЛ ─────

func _fp_beast_tick(c: Dictionary) -> void:
	var d := _fp()
	if _fp_beast.is_empty():
		if c.has("beast_ok") or not _fp_near(c, "beast", FP_WAKE):
			return
		var e := _fp_foe(d.beast, _dlv_at(Vector2i(int(c["beast"][0]), int(c["beast"][1]))), d.beast_level)
		if e.is_empty():
			return
		e["hp"] = float(e["hp"]) * d.beast_hp
		e["max_hp"] = e["hp"]
		e["name"] = d.beast_name
		(e["node"] as Node3D).scale = Vector3.ONE * d.beast_scale
		e["h"] = float(e["h"]) * d.beast_scale
		e["rad"] = clampf(float(e["rad"]) * d.beast_scale * 0.7, float(e["rad"]), 1.3)
		e["reach"] = float(e["reach"]) + float(e["rad"]) * 0.5
		e["dormant"] = true
		_fp_beast = {"e": e, "said": false}
		return
	var e: Dictionary = _fp_beast["e"]
	if not is_instance_valid(e["node"]) or not enemies.any(func(o: Dictionary) -> bool: return is_same(o, e)):
		_fp_beast = {}
		if float(e["hp"]) <= 0.0:   # побит: шкуру не стерёг, но кое-что под ним лежало
			c["beast_ok"] = true
			_drop_item(player.global_position + _look_flat() * 1.5, _make_item(_random_slot(), 2))
			_hero_save()
		return
	var far := (e["node"] as Node3D).global_position.distance_to(player.global_position)
	if bool(e.get("dormant", false)):
		e["wake_r"] = d.beast_wake * (0.5 if sneaking else 1.0)
		_fp_beast["z"] = float(_fp_beast.get("z", 0.0)) + 0.25
		if float(_fp_beast["z"]) > 1.6 and far < 40.0:
			_fp_beast["z"] = 0.0
			_popup((e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) + 0.2, 0), "хр-р…", Color(0.8, 0.85, 1.0))
	if not bool(_fp_beast["said"]) and far < 34.0:
		_fp_beast["said"] = true
		_say(d.beast_note, 3.0)

func _fp_moto_due() -> bool:
	return _fp().enabled and poi_done.has("fp:2") and not poi_done.has("fp:moto") and not _veh_have(1) and _veh_on(1)

func _fp_moto_give() -> void:
	poi_done.append("fp:moto")
	_tr_give(1, _car_place_near(_cell_of(player.global_position)))
	_title(_fp().moto_text, 3.5)
	Audio.play("quest_done")

# ───── ОТДАЛИ ─────

func _dlv_words(vi: int) -> String:
	var out := super(vi)
	if _fp_moto_due():
		out += "\n" + _fp().moto_words
	if _fp_hand:   # разговор на скале
		var k := _fp_castle()
		if k.x >= 0:
			var at := _cell_of(player.global_position)
			var name := ""
			for p: Dictionary in castles:
				if (p["cell"] as Vector2i) == k or Vector2((p["cell"] as Vector2i) - k).length() < 30.0:
					name = _castle_name(p)
			if name != "" and _fp_sees(at, k):
				out += "\n" + _fp().castle_text.replace("{castle}", name).replace("{side}", GOAL_SIDES[posmod(int(round(Vector2(k - at).angle() / (PI * 0.25))), 8)])
				_surf_reveal(k, 14)
	return out

func _dlv_done(c: Dictionary) -> void:
	if _fp_is(c):
		var key := "fp:%d" % int(c["fp"])
		if not poi_done.has(key):
			poi_done.append(key)
		_fp_hand = c.has("foot") and _fp_n() == 3
		if int(c["fp"]) == 4:
			_fp_run_end(true)
	super(c)

# зонтик — на скале, с неё под ним и спускаются. Остальные подарки не приходят вместе с ним
func _gift_after(g: CourierGiftDef) -> int:
	if not _fp().enabled or _fp_n() == 0 and not _fp_on():
		return super(g)
	var n := _fp_n()
	if g.umbrella and not _umb_given and n < 4:
		return dlv_n if n == 3 else dlv_n + 1
	return 4 if g.after == 3 and dlv_n == n else super(g)

func _talk_close() -> void:
	super()
	if not _fp_hand or not surface or scr != "play":
		return
	_fp_hand = false
	var c := _fp_make(_fp_foot_under(), -9)
	if not c.is_empty():
		_cargo_take(c)

# с верха скалы пешей дороги нет: считаем её от подножия
func _fp_foot_under() -> Vector2i:
	var c := _cell_of(player.global_position)
	var q := _dry_cell(c, 2, 14)
	return q if q.x >= 0 else c

# мотоцикл поставил вплотную к скале или к тому, кто ждёт: E закидывает верёвку и отдаёт посылку, а не сажает обратно
func _find_interact() -> Dictionary:
	var best := super()
	if driving or String(best.get("kind", "")) != "car" or not _fp_is(cargo):
		return best
	if cargo.has("foot") and not _fp_up(cargo) and Vector2(_fp_foot(cargo) - _cell_of(player.global_position)).length() * CELL < 8.0:
		var r: Dictionary = _rope_prompt()   # мотоцикл у подножия: лицом к скале E — верёвка
		if String(r.get("kind", "")) in ["rope", "rope_plan"]:
			return r
	var vi := int(cargo["vi"])
	for it: Dictionary in interacts:
		var k := String(it["kind"])
		if not (k == "cargo_in" if vi == -2 else k in ["post", "shelter"] and int(it.get("vi", -1)) == vi):
			continue
		var v := (it["pos"] as Vector3) - player.global_position
		if absf(v.y) < 2.6 and Vector2(v.x, v.z).length() < 2.6:   # и с самого мотоцикла тоже
			return it
	return best

# ───── 4. ПОГОНЯ ─────

func _fp_wheels() -> bool:
	return driving or riding

func _fp_run_tick(c: Dictionary, delta: float) -> void:
	var d := _fp()
	var pp := player.global_position
	var home := _cc(_dlv_cell(c))
	if Vector2(home.x - pp.x, home.z - pp.z).length() < d.chase_home:   # доехал: к жилью псы не подходят
		if not _fp_run.is_empty():
			c["ran"] = 2
			_fp_run_end(true)
		return
	if _fp_run.is_empty():
		if int(c.get("ran", 0)) >= 2 or not Game.enemy_defs.has(d.chasers):
			return
		if not c.has("run_at"):   # счёт пути — с того места, где взяли; со скалы сперва надо слезть
			c["run_at"] = [pp.x, pp.y, pp.z]
		var from := Vector3(float(c["run_at"][0]), float(c["run_at"][1]), float(c["run_at"][2]))
		var gone := Vector2(pp.x - from.x, pp.z - from.z).length()
		if dry_map[_idx(_cell_of(pp).x, _cell_of(pp).y)] != 2 or rope_on or swimming:
			return
		if int(c.get("ran", 0)) == 0 and gone > (35.0 if _fp_wheels() else 110.0):
			_fp_run_start(false)
		elif int(c.get("ran", 0)) == 1 and _fp_wheels() and d.chase_ahead > 0 and gone > Vector2(_dlv_cell(c) - _cell_of(from)).length() * CELL * 0.55:
			_fp_run_start(true)
		return
	var foes: Array = (_fp_run["foes"] as Array).filter(_wev_alive)
	_fp_run["foes"] = foes
	if foes.is_empty():
		_fp_run_end(false)
		return
	# след героя: по нему бегут те, кто отстал
	var trail: Array = _fp_run["trail"]
	if trail.is_empty() or (trail[-1] as Vector3).distance_to(pp) > 2.0:
		var step := 0.0 if trail.is_empty() else (trail[-1] as Vector3).distance_to(pp)
		_fp_run["gap"] = float(_fp_run["gap"]) + step
		trail.append(pp)
		if trail.size() > 90:
			trail.pop_front()
	var near := INF
	for e: Dictionary in foes:
		near = minf(near, (e["node"] as Node3D).global_position.distance_to(pp))
		e["aggro"] = true
		e["speed"] = d.chase_speed if _fp_wheels() else e["walk"]
	if near < 40.0:
		_fp_run["gap"] = near
		return
	# дальше 45 м враги спят (10_enemies.gd), поэтому ведём их по следу сами
	var gap := float(_fp_run["gap"]) - delta * (d.chase_speed if _fp_wheels() else 3.5)
	_fp_run["gap"] = gap
	if gap > d.chase_far:
		_fp_run_end(true)
		return
	for i in foes.size():
		var left := gap + float(i) * 1.5
		var at := pp
		for k in range(trail.size() - 1, -1, -1):
			var l := at.distance_to(trail[k])
			if l >= left:
				at = at.lerp(trail[k], left / maxf(0.01, l))
				break
			left -= l
			at = trail[k]
		at += Vector3(1.6 * float(i % 3 - 1), 0, 1.3 * float(i % 2))
		var e: Dictionary = foes[i]
		var en: Node3D = e["node"]
		e["gy"] = _surf_h(at)
		e.erase("fall_from")
		en.global_position = Vector3(at.x, float(e["gy"]) + float(e["y"]), at.z)

func _fp_run_start(ahead: bool) -> void:
	var d := _fp()
	var c := cargo
	var n := d.chase_ahead if ahead else (d.chase_n if _fp_wheels() else d.chase_n_foot)
	c["ran"] = 2 if ahead or not _fp_wheels() else 1
	if n <= 0:
		return
	var pp := player.global_position
	var dir := _look_flat()
	if driving and is_instance_valid(car) and car.linear_velocity.length() > 2.0:
		dir = Vector3(car.linear_velocity.x, 0, car.linear_velocity.z).normalized()
	if not ahead:
		dir = -dir
	var foes: Array = []
	for t in 60:
		if foes.size() >= n:
			break
		var a := randf_range(-0.7, 0.7)
		var p := pp + dir.rotated(Vector3.UP, a) * randf_range(24.0, 34.0) * (1.25 if ahead else 1.0)
		var q := _cell_of(p)
		if not _inb(q.x, q.y) or dry_map[_idx(q.x, q.y)] != 2 or pool_map[_idx(q.x, q.y)] == 1:
			continue
		var e := _fp_foe(d.chasers, p, d.chase_level)
		if e.is_empty():
			break
		e["leash"] = 999.0
		e["walk"] = e["speed"]
		e["dmg"] = float(e["dmg"]) * d.chase_harm
		e["aggro"] = true
		foes.append(e)
	if foes.is_empty():
		c["ran"] = 0 if not ahead else 2   # здесь им негде бежать, попробуем через миг
		return
	_fp_run = {"foes": foes, "trail": [], "gap": 28.0}
	Audio.play_of("enemy_alert", d.chasers, (foes[0]["node"] as Node3D).global_position)
	if ahead:
		_say(d.chase_ahead_text, 2.5, Color(1.0, 0.7, 0.5))
	else:
		_title("%s\n%s" % [d.chase_title, d.chase_text], 3.0)

# lost — отстали или их больше не ждут; иначе побиты
func _fp_run_end(lost: bool) -> void:
	if _fp_run.is_empty():
		return
	if lost:
		_fp_gone(_fp_run["foes"])
	_fp_run = {}
	_say(_fp().chase_done, 2.5, Color(0.75, 1.0, 0.8))

# ───── КАДР ─────

func _surf_car_spawn() -> void:
	_fp_friend = {}
	_fp_beast = {}
	_fp_run = {}
	super()

func _ways_after() -> void:
	if _dlv_on():
		_fp_rock_check()
	super()

func _car_frame(delta: float) -> void:
	super(delta)
	if not surface or not world_on or scr != "play" or not _dlv_on() or Game.nature_only() or try_biome != null:
		return
	_fp_t += delta
	_fp_md_t += delta
	if _fp_md_t > 1.0:
		_fp_md_t = 0.0
		_fp_hot()
	if not _fp_run.is_empty():
		if _fp_is(cargo) and player_hp > 0.0:
			_fp_run_tick(cargo, delta)
		else:
			_fp_run_end(true)
	if _fp_t < 0.25:
		return
	_fp_t = 0.0
	if _fp_moto_due():
		_fp_moto_give()
	var c := _fp_out()
	var own: Dictionary = call("_rg_scene") if c.is_empty() else {}   # та же встреча по дороге к костру (12v_ridge.gd)
	_fp_bosses(not own.is_empty() or not c.is_empty() and int(c["fp"]) < 3)
	if not own.is_empty():
		_fp_friend_tick(own)
		return
	if c.is_empty():
		_fp_leave()
		return
	_fp_friend_tick(c)
	_fp_beast_tick(c)
	if int(c["fp"]) == 4 and _fp_run.is_empty() and is_same(c, cargo):
		_fp_run_tick(c, 0.0)

# посылку отдали, а зверь или собаки остались позади: уходят, пока никто не видит
func _fp_leave() -> void:
	if not _fp_beast.is_empty():
		var e: Dictionary = _fp_beast["e"]
		if not _wev_alive(e) or (e["node"] as Node3D).global_position.distance_to(player.global_position) > 60.0:
			_fp_gone([e])
			_fp_beast = {}
	if not _fp_friend.is_empty():
		var pet: Dictionary = _fp_friend["c"]
		if not _cr_alive(pet) or (pet["node"] as Node3D).position.distance_to(player.global_position) > 60.0:
			_fp_gone(_fp_friend["foes"])
			if _cr_alive(pet):
				_cr_gone(pet, false)
			_fp_friend = {}

func _fp_hot() -> void:
	if not OS.has_feature("editor") or not FileAccess.file_exists(FP_FILE):
		return
	var md := FileWatch.md5(FP_FILE)
	if _fp_md != "" and md != _fp_md:
		Game.reread(FP_FILE)
		_fp_d = null
		_quest_hud()
	_fp_md = md
