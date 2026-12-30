extends "res://scripts/dungeon/07h_real_look.gd"
# ДОРОГИ НА ГОРЫ (world.tres → «Скалы и горы» → mountain_roads). Горы стоят отвесными уступами, наверх можно было
# только залезть. Здесь в склонах самых больших гор вырубается пологая полка от подножия до вершины.
# Своих случайных чисел нет: при mountain_roads = 0 мир ровно прежний.

const MR_STEP := 1.0   # шаг точек дороги, м
const MR_SMOOTH := 16  # сколько раз сгладить повороты
const MR_TILT := 0.75  # круче этого (тангенс) под колёсами быть не должно — иначе дорога не годится

# base — высоты клеток до уступов (плавная гора), rock — где скалы (> 1 — горы)
func _mount_roads_make(base: PackedFloat32Array, rock: PackedFloat32Array) -> void:
	mount_roads = []
	var wd := _wdef()
	if wd.mountain_roads <= 0:
		return
	var far := _home_far(wd.roads_home)
	for m: Dictionary in _mr_mountains(base, rock):
		Loading.tick()
		if mount_roads.size() >= wd.mountain_roads:
			break
		# витки серпантина налезли друг на друга — пробуем чуть круче или положе; не вышло — берём следующую гору
		for k: float in [1.0, 1.25, 0.8, 1.5]:
			var smax := tan(deg_to_rad(wd.mountain_road_slope)) * k
			var cells := _mr_path(m["peak"], base, rock, smax)
			if not cells.all(func(c: Vector2i) -> bool: return _home_ok(c, far)):
				break   # слишком близко к деревне (roads_home) — берём следующую гору
			if cells.size() > 4 and _mr_carve(cells, smax):
				break

# горы по убыванию размера: [{peak: клетка вершины, n: клеток}]
func _mr_mountains(base: PackedFloat32Array, rock: PackedFloat32Array) -> Array:
	var seen := PackedByteArray()
	seen.resize(rock.size())
	var out := []
	for i0 in rock.size():
		if rock[i0] < 1.4 or seen[i0] == 1:
			continue
		seen[i0] = 1
		var st := PackedInt32Array([i0])
		var n := 0
		var top := i0
		var lo := INF
		while not st.is_empty():
			var i := st[st.size() - 1]
			st.resize(st.size() - 1)
			n += 1
			lo = minf(lo, base[i])
			var x := i % MAP_W
			var y := i / MAP_W
			if x < 6 or y < 6 or x > MAP_W - 7 or y > MAP_H - 7:
				continue
			if base[i] > base[top]:
				top = i
			for nb: int in [i - 1, i + 1, i - MAP_W, i + MAP_W]:
				if seen[nb] == 0 and rock[nb] >= 1.4:
					seen[nb] = 1
					st.append(nb)
		if n >= 60 and base[top] - lo > 8.0:
			out.append({"peak": Vector2i(top % MAP_W, top / MAP_W), "n": n})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["n"]) > int(b["n"]))
	return out

# Путь от вершины до ровной земли: круче mountain_road_slope идти очень дорого, поэтому он сам обвивает гору.
# Возвращает клетки от подножия к вершине
func _mr_path(peak: Vector2i, base: PackedFloat32Array, rock: PackedFloat32Array, smax: float) -> Array[Vector2i]:
	var wd := _wdef()
	var wl := wd.water_level + 0.8
	var cost := PackedFloat64Array()
	cost.resize(MAP_W * MAP_H)
	cost.fill(INF)
	var from := PackedInt32Array()
	from.resize(cost.size())
	from.fill(-1)
	var done := PackedByteArray()
	done.resize(cost.size())
	var pk := _idx(peak.x, peak.y)
	cost[pk] = 0.0
	# очередь по корзинам: цена с шагом 1 м
	var buckets := {0: [pk]}
	var b := 0
	var bmax := 0
	var end := -1
	while b <= bmax and end < 0:
		if not buckets.has(b):
			b += 1
			continue
		var list: Array = buckets[b]
		if list.is_empty():
			buckets.erase(b)
			b += 1
			continue
		var i: int = list.pop_back()
		if done[i] == 1:
			continue
		done[i] = 1
		var x := i % MAP_W
		var y := i / MAP_W
		if rock[i] <= 0.0 and base[i] > wl and _mr_flat(x, y, base, rock):
			end = i
			break
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var nx := x + dx
				var ny := y + dy
				if nx < 4 or ny < 4 or nx > MAP_W - 5 or ny > MAP_H - 5:
					continue
				var j := ny * MAP_W + nx
				if done[j] == 1 or base[j] < wl:
					continue
				var l := CELL * (1.4142 if dx != 0 and dy != 0 else 1.0)
				var gr := absf(base[j] - base[i]) / l
				var c := cost[i] + l * (1.0 + 45.0 * maxf(0.0, gr - smax))
				if c < cost[j]:
					cost[j] = c
					from[j] = i
					var q := int(c)
					bmax = maxi(bmax, q)
					if not buckets.has(q):
						buckets[q] = []
					(buckets[q] as Array).append(j)
	var out: Array[Vector2i] = []
	while end >= 0:
		out.append(Vector2i(end % MAP_W, end / MAP_W))
		end = from[end]
	return out

func _mr_flat(x: int, y: int, base: PackedFloat32Array, rock: PackedFloat32Array) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var j := (y + dy) * MAP_W + x + dx
			if rock[j] > 0.0 or absf(base[j] - base[y * MAP_W + x]) > 2.5:
				return false
	return true

# road_bank: подъём спокойный — ни разворотов серпантина, ни полки в крутом боку горы. Не выходит — дороги на эту гору нет
func _mr_calm(pts: PackedVector2Array) -> bool:
	var n := pts.size()
	var steep := 0
	for i in range(2, n - 2):
		var turn := 0.0
		for k in range(i, mini(i + 40, n - 6), 5):   # на сколько повернула за 40 м
			turn += (pts[k] - pts[maxi(0, k - 5)]).angle_to(pts[k + 5] - pts[k])
		if absf(turn) > 1.9:
			return false
		var s := (pts[i + 2] - pts[i - 2]).normalized().orthogonal() * 5.0
		if absf(_surf_raw(pts[i].x + s.x, pts[i].y + s.y) - _surf_raw(pts[i].x - s.x, pts[i].y - s.y)) > 5.0:
			steep += 1
	return steep * 10 < n

func _mr_carve(cells: Array[Vector2i], smax: float) -> bool:
	var wd := _wdef()
	var line := PackedVector2Array()
	for c: Vector2i in cells:
		line.append((Vector2(c) + Vector2(0.5, 0.5)) * CELL)
	for it in 3:   # углы клеток — в плавные повороты
		var nl := PackedVector2Array([line[0]])
		for i in range(1, line.size() - 1):
			nl.append(line[i] * 0.5 + (line[i - 1] + line[i + 1]) * 0.25)
		nl.append(line[line.size() - 1])
		line = nl
	var pts := PackedVector2Array()
	for i in line.size() - 1:
		var n := maxi(1, int(round(line[i].distance_to(line[i + 1]) / MR_STEP)))
		for k in n:
			pts.append(line[i].lerp(line[i + 1], float(k) / float(n)))
	pts.append(line[line.size() - 1])
	# повороты — чтобы машина вписывалась
	for it in MR_SMOOTH:
		var np := pts.duplicate()
		for i in range(1, pts.size() - 1):
			np[i] = pts[i] * 0.5 + (pts[i - 1] + pts[i + 1]) * 0.25
		pts = np
	if wd.road_bank > 0.0 and not _mr_calm(pts):
		return false
	# bend: 0 — прямо, 1 — крутой поворот; там дорога шире и положе
	var bend := PackedFloat32Array()
	bend.resize(pts.size())
	for i in range(4, pts.size() - 4):
		var a := absf((pts[i] - pts[i - 4]).angle_to(pts[i + 4] - pts[i]))
		for k in range(-3, 4):
			bend[i + k] = maxf(bend[i + k], smoothstep(0.35, 1.0, a))
	# разворот теснее ~5 м радиусом с ходу не взять
	for i in range(6, pts.size() - 9):
		if absf((pts[i - 3] - pts[i - 6]).angle_to(pts[i + 9] - pts[i + 6])) > 2.3:
			return false
	# высоты: не круче smax. Среднее между «только срезать» и «только подсыпать»
	var n := pts.size()
	var lo := PackedFloat32Array()
	for p: Vector2 in pts:
		lo.append(_surf_raw(p.x, p.y))
	var hi := lo.duplicate()
	for i in range(1, n):
		var d := smax * (1.0 - 0.45 * bend[i]) * pts[i].distance_to(pts[i - 1])
		lo[i] = minf(lo[i], lo[i - 1] + d)
		hi[i] = maxf(hi[i], hi[i - 1] - d)
	for i in range(n - 2, -1, -1):
		var d := smax * (1.0 - 0.45 * bend[i + 1]) * pts[i].distance_to(pts[i + 1])
		lo[i] = minf(lo[i], lo[i + 1] + d)
		hi[i] = maxf(hi[i], hi[i + 1] - d)
	var hs := PackedFloat32Array()
	hs.resize(n)
	for i in n:
		hs[i] = (lo[i] + hi[i]) * 0.5
	if hs[n - 1] - hs[0] < 7.0:
		return false   # невысоко — не стоит дороги
	for i in range(0, n, 2):
		for j in range(i + 10, n, 2):
			if pts[i].distance_to(pts[j]) < wd.mountain_road_width - 1.0 and absf(hs[i] - hs[j]) > 0.8:
				return false
	# полка в склоне: высоту точки решает ближайшая точка дороги; на вершине — площадка, чтобы развернуться
	var src := surf_hm
	var hml := surf_hm.duplicate()
	var best := {}
	var edge := 2.5
	for i in n:
		var w := wd.mountain_road_width * 0.5 + bend[i] * 3.0
		if i == n - 1:
			w = maxf(w, 6.0)
		var rs := int(ceil((w + edge) / HM_RES))
		var ci := int(pts[i].x / HM_RES + 0.5)
		var cj := int(pts[i].y / HM_RES + 0.5)
		for dj in range(-rs, rs + 1):
			for di in range(-rs, rs + 1):
				var ii := ci + di
				var jj := cj + dj
				if ii < 0 or jj < 0 or ii >= surf_hn or jj >= surf_hn:
					continue
				var d := Vector2(float(ii) * HM_RES - pts[i].x, float(jj) * HM_RES - pts[i].y).length() - w
				if d > edge:
					continue
				var q := jj * surf_hn + ii
				if d < float(best.get(q, INF)):
					best[q] = d
					hml[q] = lerpf(hs[i], src[q], smoothstep(0.0, 1.0, maxf(0.0, d) / edge))
	surf_hm = hml
	if not _mr_ok(pts):
		surf_hm = src
		return false
	# линия для дороги и карты — точки через 3 м; место занято: ни пещер, ни домов, ни камней
	var out := PackedVector2Array()
	for i in range(0, n, 3):
		out.append(pts[i])
	if (n - 1) % 3 != 0:
		out.append(pts[n - 1])
	mount_roads.append(out)
	for i in range(8, n):
		var c := Vector2i(int(pts[i].x / CELL), int(pts[i].y / CELL))
		var r := 2 if bend[i] > 0.0 else 1   # на поворотах обочина свободна шире
		for oy in range(-r, r + 1):
			for ox in range(-r, r + 1):
				var o := Vector2i(ox, oy)
				if absi(ox) + absi(oy) <= r and not surf_props.has(c + o):
					surf_props[c + o] = "path"
	return true

# проехать можно везде: под колёсами (2.2 м вдоль, 1.4 м поперёк) нет ни ступеней, ни сильного крена
func _mr_ok(pts: PackedVector2Array) -> bool:
	for i in range(2, pts.size() - 2):
		var f := (pts[i + 2] - pts[i - 2]).normalized()
		var a := pts[i] + f * 1.1
		var b := pts[i] - f * 1.1
		var s := f.orthogonal() * 0.7
		var fl := _surf_raw(a.x + s.x, a.y + s.y)
		var fr := _surf_raw(a.x - s.x, a.y - s.y)
		var bl := _surf_raw(b.x + s.x, b.y + s.y)
		var br := _surf_raw(b.x - s.x, b.y - s.y)
		if maxf(absf(fl - bl), absf(fr - br)) > MR_TILT * 2.2 or maxf(absf(fl - fr), absf(bl - br)) > MR_TILT * 1.4:
			return false
	return true
