extends "res://scripts/dungeon/12f_fuel.gd"
# ПЕШИЙ ПУТЬ: куда от дома можно дойти посуху и без отвесных скал и как именно. По нему выбираются приюты и адреса
# посылок (12g, 12i), он же рисуется на карте. Настройки — config/delivery.tres → «Путь: далеко ли и трудно ли».

const DRY_STEP := 1.5       # выше этого между соседними клетками — уже скала, м
const DRY_DEEP := 0.2       # на столько мельче плавания должно быть, чтобы считаться бродом, м
const DRY_SIDE := 60        # насколько клеток дорога может уйти в сторону от прямой
# что стоит на клетке и не даёт пройти
const DRY_BLOCK: Array[String] = ["tree", "rock", "house", "well", "mill", "cave", "tower", "shrine", "ruin", "merchant", "board", "chest",
	"find", "fuel", "shelter", "post", "sign", "transport", "fire", "ladder"]

var dry_map := PackedByteArray()   # 0 — не пройти, 1 — можно стоять, 2 — сюда дойдёшь от дома
var _dry_keep := {}                # [откуда, куда] → клетки пути
var _dry_grid: AStarGrid2D = null  # последний участок: соседние вопросы обычно про него же
var _dry_quiet: Array = []         # стаи, которые сейчас не выходят на тропу

# считается один раз, когда мир уже стоит: деревья, камни и дома на местах
func _dry_fill() -> void:
	var n := MAP_W * MAP_H
	_dry_keep.clear()
	_dry_grid = null
	_dry_quiet.clear()
	var deep := CFG.swim_depth - DRY_DEEP
	var hs := PackedFloat32Array()
	for part: PackedFloat32Array in _par(MAP_H, func(y0: int, y1: int) -> PackedFloat32Array:
		var o := PackedFloat32Array()
		o.resize((y1 - y0) * MAP_W)
		for y in range(y0, y1):
			for x in MAP_W:
				o[(y - y0) * MAP_W + x] = _surf_raw((float(x) + 0.5) * CELL, (float(y) + 0.5) * CELL)
		return o):
		hs.append_array(part)
	dry_map = PackedByteArray()
	for part: PackedByteArray in _par(MAP_H, func(y0: int, y1: int) -> PackedByteArray:
		var o := PackedByteArray()
		o.resize((y1 - y0) * MAP_W)
		for y in range(maxi(1, y0), mini(MAP_H - 1, y1)):
			for x in range(1, MAP_W - 1):
				var i := y * MAP_W + x
				if grid[i] != FLOOR:
					continue
				var h := hs[i]
				if h - hs[i - 1] > DRY_STEP or h - hs[i + 1] > DRY_STEP or h - hs[i - MAP_W] > DRY_STEP or h - hs[i + MAP_W] > DRY_STEP:
					continue   # край обрыва: перейти его нельзя ни вверх, ни вниз
				var c := Vector2i(x, y)
				if pool_map[i] == 1 and float(liquid_lvl.get(c, 99.0)) - h > deep:
					continue
				if String(surf_props.get(c, "")) in DRY_BLOCK:
					continue
				o[(y - y0) * MAP_W + x] = 1
		return o):
		dry_map.append_array(part)
	var from := _dry_cell(village_cell, 1)
	if from.x < 0:
		return
	var st := PackedInt32Array([_idx(from.x, from.y)])
	dry_map[st[0]] = 2
	while not st.is_empty():
		var i := st[-1]
		st.resize(st.size() - 1)
		for nb: int in [i - 1, i + 1, i - MAP_W, i + MAP_W]:   # край карты всегда закрыт, за него не выйти
			if dry_map[nb] == 1:
				dry_map[nb] = 2
				st.append(nb)

# ближайшая к месту клетка, где можно стоять: at — 1 любая, 2 — только та, куда дойдёшь от дома. (−1, −1) — нет
func _dry_cell(c: Vector2i, at := 2, r := 5) -> Vector2i:
	var best := Vector2i(-1, -1)
	if dry_map.size() != MAP_W * MAP_H:
		return best
	var bd := INF
	for y in range(maxi(0, c.y - r), mini(MAP_H, c.y + r + 1)):
		for x in range(maxi(0, c.x - r), mini(MAP_W, c.x + r + 1)):
			var d := Vector2(x - c.x, y - c.y).length_squared()
			if d < bd and dry_map[_idx(x, y)] >= at:
				bd = d
				best = Vector2i(x, y)
	return best

func _dry_ok(c: Vector2i) -> bool:
	return _dry_cell(c).x >= 0

# дорога посуху, подальше от стай и захваченных дворов. Пусто — такой нет
func _dry_way(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var key := [a, b]
	if _dry_keep.has(key):
		return _dry_keep[key]
	var out: Array[Vector2i] = []
	var from := _dry_cell(a)
	var to := _dry_cell(b)
	if from.x >= 0 and to.x >= 0:
		var side := DRY_SIDE
		for tries in 3:   # не нашлась рядом — смотрим шире
			Loading.tick()
			var need := Rect2i(from, Vector2i.ONE).expand(to).grow(side).intersection(Rect2i(0, 0, MAP_W, MAP_H))
			if _dry_grid == null or not _dry_grid.region.encloses(need):
				_dry_build(need)
			out = _dry_grid.get_id_path(from, to)
			if not out.is_empty() or need.size == Vector2i(MAP_W, MAP_H):
				break
			side *= 3
	_dry_keep[key] = out
	return out

# участок земли для поиска дороги. Рядом с врагами идти можно, но «дорого»: дорога их обогнёт, если есть где
func _dry_build(r: Rect2i) -> void:
	var g := AStarGrid2D.new()
	g.region = r
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	g.fill_solid_region(r)
	for y in range(r.position.y, r.end.y):   # проходимое — целыми отрезками ряда: клетка за клеткой вышло бы в разы дольше
		Loading.tick()
		var row := dry_map.slice(y * MAP_W + r.position.x, y * MAP_W + r.end.x)
		var x := row.find(2)
		while x >= 0:
			var e := x + 1
			while e < row.size() and row[e] == 2:
				e += 1
			g.fill_solid_region(Rect2i(r.position.x + x, y, e - x, 1), false)
			x = row.find(2, e)
	var bad: Array = []   # [клетка, радиус, во сколько раз дороже идти]
	for q: Vector2i in _packs:
		for rec: Dictionary in _packs[q]:
			if not (rec["m"] as Array).is_empty() or rec.has("on"):
				bad.append([_cell_of(rec["at"]), 7, 3.0])
	for m: Dictionary in _dry_held():
		bad.append([m["cell"], int(m.get("radius", 6)) + 12, 40.0])
	for b: Array in bad:
		var c: Vector2i = b[0]
		var a := Rect2i(c - Vector2i.ONE * int(b[1]), Vector2i.ONE * (int(b[1]) * 2 + 1)).intersection(r)
		if a.has_area():
			g.fill_weight_scale_region(a, b[2])
	_dry_grid = g

# дворы захватчиков, которые ещё не освобождены
func _dry_held() -> Array:
	return surf_marks.filter(func(m: Dictionary) -> bool: return String(m["kind"]) == "captured" and not bool(m.get("done", false)) and not poi_done.has(String(m.get("poi", "-"))))

# идёт ли дорога через такой двор
func _dry_raid(way: Array[Vector2i]) -> bool:
	for m: Dictionary in _dry_held():
		var c: Vector2i = m["cell"]
		for i in range(0, way.size(), 3):
			if Vector2(way[i] - c).length() < float(m.get("radius", 6)) + 7.0:
				return true
	return false

func _dry_len(way: Array[Vector2i]) -> float:
	var s := 0.0
	for i in range(1, way.size()):
		s += Vector2(way[i] - way[i - 1]).length()
	return s * CELL

# места, построенные уже после подсчёта (приюты, находки): что в них нельзя пройти насквозь
func _dry_patch(cells: Array) -> void:
	for c: Vector2i in cells:
		for y in range(-3, 4):
			for x in range(-3, 4):
				var q := c + Vector2i(x, y)
				if _inb(q.x, q.y) and String(surf_props.get(q, "")) in DRY_BLOCK:
					dry_map[_idx(q.x, q.y)] = 0
	_dry_keep.clear()
	_dry_grid = null

# враг стоит на самой дороге — пусть отойдёт шагов на десять в сторону
func _dry_aside(e: Dictionary, way: Array[Vector2i]) -> void:
	var h: Vector3 = e["home"]
	var free := func(p: Vector2) -> float:
		var m := INF
		for w: Vector2i in way:
			m = minf(m, p.distance_to((Vector2(w) + Vector2(0.5, 0.5)) * CELL))
		return m
	var at := Vector2(h.x, h.z)
	if free.call(at) > 9.0:
		return
	var best := at
	var bf := 0.0
	for k in 12:
		var q := at + Vector2.from_angle(TAU * float(k) / 12.0) * 13.0
		var c := Vector2i((q / CELL).floor())
		if _inb(c.x, c.y) and dry_map[_idx(c.x, c.y)] == 2 and float(free.call(q)) > bf:
			bf = free.call(q)
			best = q
	e["home"] = Vector3(best.x, h.y, best.y)
	e["wander_t"] = 0.0

# пока груз на спине, стаи не выходят ближе r метров к его пути; пустой путь — всё как обычно.
# Кого герой уже видит, остаётся (на глазах никто не исчезает), но сам не нападает, пока не подойдёшь вплотную
func _dry_hush(way: Array[Vector2i], r: float) -> void:
	for rec: Dictionary in _dry_quiet:
		rec.erase("quiet")
		for e: Dictionary in rec["live"]:
			e.erase("calm")
	_dry_quiet.clear()
	if way.is_empty() or r <= 0.0:
		return
	for q: Vector2i in _packs:
		for rec: Dictionary in _packs[q]:
			var p := Vector2((rec["at"] as Vector3).x, (rec["at"] as Vector3).z)
			for i in range(0, way.size(), 3):
				if p.distance_to((Vector2(way[i]) + Vector2(0.5, 0.5)) * CELL) < r:
					rec["quiet"] = true
					for e: Dictionary in rec["live"]:
						e["calm"] = true
						if not bool(e["aggro"]):
							_dry_aside(e, way)
					_dry_quiet.append(rec)
					break
