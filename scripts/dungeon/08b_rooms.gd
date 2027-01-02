extends "res://scripts/dungeon/08_hazards.gd"
# ГЛУБИНЫ · подземелье · КАТАЛОГ КОМНАТ («лего») и ЯРУСЫ
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).
#
# Генератор (07_map_gen.gd) вырезает комнаты и коридоры, а потом каждой комнате выдаётся ТИП из каталога
# (config/rooms/*.tres → game_config → rooms): у типа свои высоты, жидкости, ловушки, враги и награда.
# Высоты: этаж делится на ярусы (game_config → «Генератор подземелья»: zones, zone_drop), ярусы соединены
# ступенчатыми лестницами в коридорах; атриум — зал на два яруса с балконами и мостом. В стиле «Пещеры и залы»
# комнаты яруса ещё и разной высоты, коридоры между ними — спуски, есть уступы, ямы, шахты и каскады.
# Порядок: _assign_rooms → _shape_rooms (высоты комнат, атриум, озёра) → _storeys (ярусы коридоров, лестницы,
# спуски, на оставшихся стыках — обрыв с водопадом) → _gen_pools (лужи в пещерах) → _ensure_reach (стремянки
# и лианы туда, куда не зайти) → геометрия → _spawn_flights (ступени) → _furnish_rooms → _spawn_climbs → _spawn_liquids.

const ROOM_DEFAULTS := [
	["hall", "Зал", 2.0], ["pillars", "Колоннада", 1.0], ["terraces", "Уступы", 1.6], ["pit", "Яма", 1.0],
	["lava_lake", "Огненное озеро", 0.7], ["flooded", "Затопленный зал", 0.8], ["cascade", "Каскад", 0.8],
	["nest", "Гнездо", 0.7], ["gauntlet", "Коридор ловушек", 0.8], ["vault", "Сокровищница", 0.5],
	["arena", "Арена", 0.6], ["barracks", "Казарма", 0.7], ["gallery", "Атриум", 0.9], ["shaft", "Шахта", 0.6],
	["collapsed", "Обвал", 0.8], ["grove", "Грибная роща", 0.6], ["library", "Библиотека", 0.5],
	["chasm_bridge", "Мост над бездной", 0.7], ["shrine", "Святилище", 0.5]]

func _room_defs() -> Array:
	var out: Array = []
	if CFG.rooms.is_empty():
		for r: Array in ROOM_DEFAULTS:
			var d := RoomDef.new()
			d.id = r[0]
			d.title = r[1]
			d.weight = r[2]
			out.append(d)
		return out
	for d: RoomDef in CFG.rooms:
		if d != null:
			out.append(d)
	return out

func _cells_of(f: Dictionary, inset := 0) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r: Rect2i = f["rect"]
	for y in range(r.position.y + inset, r.end.y - inset):
		for x in range(r.position.x + inset, r.end.x - inset):
			if _walk(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out

# Этаж собирается по плану, а не одним броском на комнату:
#   старт (зона 0) → обычные комнаты → атриум с балконом в середине пути → засада по биому → награда в тупике →
#   арена перед выходом (со 2-го этажа) → выход/босс. Остальное — из каталога с весами (config/rooms).
const AMBUSH_BY_BIOME := {"crypt": "barracks", "abyss": "gauntlet", "shroom": "nest", "forest": "nest", "forge": "barracks", "flooded": "flooded"}
const REWARD_ROOMS := ["vault", "library", "shrine"]
const PLANNED := ["gallery", "arena", "nest", "barracks", "vault", "library", "shrine"]

func _assign_rooms(far_f: Dictionary) -> void:
	var defs := _room_defs()
	var by_id := {}
	for d: RoomDef in defs:
		by_id[d.id] = d
	var bid := String(biome.get("id", ""))
	var allowed := _floor_rooms()   # «Этажи»: свой набор типов комнат на каждом этаже
	var used := {}
	var rest: Array[Dictionary] = []
	for f: Dictionary in feats:
		if f == feats[0]:
			f["room"] = "start"
		elif f == far_f:
			f["room"] = "boss" if _is_boss_floor() else "exit"
		elif f.has("fixed_room"):
			f["room"] = f["fixed_room"]   # тип задан в сцене комнаты-заготовки
		else:
			rest.append(f)
	rest.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["dist"]) < int(y["dist"]))
	var plan := func(id: String, f: Dictionary) -> bool:
		var d: RoomDef = by_id.get(id)
		if d == null or d.weight <= 0.0 or floor_level < d.min_floor or f.has("room") or not _room_fits(id, f):
			return false
		if not allowed.is_empty() and not allowed.has(id):
			return false
		if not d.biomes.is_empty() and not d.biomes.has(bid):
			return false
		f["room"] = id
		f["emult"] = d.enemy_mult
		used[id] = int(used.get(id, 0)) + 1
		return true
	if not rest.is_empty():
		# арена — последняя комната перед выходом
		plan.call("arena", rest[rest.size() - 1])
		# атриум — самая большая комната в середине пути
		var mid: Array[Dictionary] = rest.slice(rest.size() / 4, maxi(rest.size() / 4 + 1, rest.size() * 3 / 4))
		mid.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["cells"]) > int(y["cells"]))
		for f: Dictionary in mid:
			if plan.call("gallery", f):
				break
		# засада по биому и одна комната-награда (лучше в тупике — там, где меньше всего соседних комнат)
		var amb := String(AMBUSH_BY_BIOME.get(bid, "barracks"))
		for f: Dictionary in rest:
			if plan.call(amb, f):
				break
		var reward: String = REWARD_ROOMS[gen_rng.randi() % REWARD_ROOMS.size()]
		for i in range(rest.size() - 1, -1, -1):
			if plan.call(reward, rest[i]):
				break
	for f: Dictionary in rest:
		if f.has("room"):
			continue
		var pool: Array = []
		var total := 0.0
		for d: RoomDef in defs:
			if PLANNED.has(d.id) or d.weight <= 0.0 or floor_level < d.min_floor or int(used.get(d.id, 0)) >= d.max_per_floor:
				continue
			if not d.biomes.is_empty() and not d.biomes.has(bid):
				continue
			if not _room_fits(d.id, f):
				continue
			if not allowed.is_empty() and not allowed.has(d.id):
				continue
			pool.append(d)
			total += _room_w(d)
		var pick := "hall"
		var mult := 1.0
		var roll := gen_rng.randf() * total
		for d: RoomDef in pool:
			roll -= _room_w(d)
			if roll <= 0.0:
				pick = d.id
				mult = d.enemy_mult
				break
		f["room"] = pick
		f["emult"] = mult
		used[pick] = int(used.get(pick, 0)) + 1

# вес типа комнаты; комнаты с жидкостью — с множителем water_rooms («Вода и спуски»)
func _room_w(d: RoomDef) -> float:
	if d.id == "flooded" or d.id == "lava_lake" or d.id == "cascade":
		return d.weight * CFG.water_rooms
	return d.weight

func _room_fits(id: String, f: Dictionary) -> bool:
	var r: Rect2i = f["rect"]
	var big := r.size.x >= 7 and r.size.y >= 7
	var kind: String = f["kind"]
	var classic := _classic()
	if kind == "prefab" or kind == "noise":
		return PREFAB_FURNISH.has(id)   # форму и высоты держит сама комната (сцена или шум), тип только обставляет
	if kind == "cavern" or id == "cavern":
		return kind == "cavern" and id == "cavern"   # заготовке — только обстановка, форму и высоты она держит свою
	match id:
		# комнаты с перепадами — только в стиле «Пещеры и залы» и если включены height_rooms
		"terraces": return classic and CFG.height_rooms
		"pit", "shaft", "cascade": return classic and CFG.height_rooms and big
		"lava_lake", "arena", "flooded": return big
		"nest": return big or kind == "cave" or kind == "round"
		"library", "barracks", "gauntlet", "vault": return kind != "cave"
		# атриум — только цельный зал: балконы по длинным сторонам, лестница вниз вдоль балкона
		"gallery": return kind == "hall" and big and maxi(r.size.x, r.size.y) >= 8
		"chasm_bridge": return big and kind != "cave" and kind != "cross"
		"pillars": return kind == "pillars"   # колонны вырезает генератор формы, тип только обставляет
	return true

# ───── ФОРМА: ярусы, атриум, жидкости ─────

func _shape_rooms() -> void:
	liq_kind.clear()
	flights.clear()
	flight_at.clear()
	if _gen_style() == 3:
		_noise_lakes()   # «Шумовые пещеры»: озёра в низинах (07e_noise_caves.gd)
	var classic := _classic()
	var noise := FastNoiseLite.new()
	noise.seed = gen_rng.randi()
	noise.frequency = 0.22
	# ярус комнаты — по пути от старта к выходу; в «Коробках» пол ровный, на высоте яруса
	var maxd := 1
	for f: Dictionary in feats:
		maxd = maxi(maxd, int(f["dist"]))
	for f: Dictionary in feats:
		var zone := 0
		if f != feats[0]:
			zone = clampi(int(float(f["dist"]) / float(maxd + 1) * float(_zones())), 0, _zones() - 1)
		f["zone"] = zone
		var base := -CFG.zone_drop * float(zone)
		# «Пещеры и залы»: комнаты одного яруса чуть выше или ниже друг друга, коридоры между ними — спуски
		if _gen_style() != 1 and f != feats[0] and String(f["room"]) != "gallery":
			var j := int(CFG.room_height_jitter * 2.0)
			base += float(gen_rng.randi_range(-j, j)) * 0.5
		f["base"] = base
		if String(f["kind"]) == "prefab":
			_shape_prefab(f, base)
			continue
		if String(f["kind"]) == "noise":
			f["base"] = _fh(f["center"])   # высоты из шума не трогаем
			continue
		for c: Vector2i in _cells_of(f):
			floor_h[_idx(c.x, c.y)] = base
	for f: Dictionary in feats:
		var base: float = f["base"]
		var r: Rect2i = f["rect"]
		if String(f["kind"]) == "prefab" or String(f["kind"]) == "noise":
			continue
		match String(f["room"]):
			"hall":
				if classic and gen_rng.randf() < CFG.podium_chance and r.size.x >= 7 and r.size.y >= 7:
					# помост в центре со ступенями
					var pc: Vector2i = f["center"]
					for c: Vector2i in _cells_of(f):
						var d := maxi(absi(c.x - pc.x), absi(c.y - pc.y))
						if d <= 1:
							_fset(c, base + 1.0)
						elif d == 2:
							_fset(c, base + 0.5)
			"terraces", "collapsed":
				if not classic:
					continue
				var step := 2.0 if String(f["room"]) == "terraces" else 0.5
				var lv := 3 if String(f["room"]) == "terraces" else 2
				for c: Vector2i in _cells_of(f, 1):
					var n := (noise.get_noise_2d(float(c.x), float(c.y)) + 1.0) * 0.5
					_fset(c, base + floorf(n * float(lv)) * step)
			"pit":
				var depth := float(gen_rng.randi_range(6, 10)) * 0.5
				for c: Vector2i in _cells_of(f, 2):
					_fset(c, base - depth)
				f["pit_depth"] = depth
			"shaft":
				# спиральный спуск по краю, в центре — глубокое дно
				var cc2: Vector2i = f["center"]
				for c: Vector2i in _cells_of(f, 1):
					var ring := mini(mini(c.x - r.position.x, r.end.x - 1 - c.x), mini(c.y - r.position.y, r.end.y - 1 - c.y))
					if ring >= 2:
						_fset(c, base - 8.0)
					else:
						var ang := atan2(float(c.y - cc2.y), float(c.x - cc2.x))
						var t := (ang + PI) / TAU
						_fset(c, base - snappedf(t * 6.0 + float(ring) * 0.5, 0.5))
			"cascade":
				# полосы, каждая на 1.5 м ниже предыдущей; по центру течёт ручей с водопадами
				var horiz := r.size.x >= r.size.y
				var along := r.size.x if horiz else r.size.y
				var bands := clampi(along / 3, 2, 4)
				var mid := (r.position.y + r.size.y / 2) if horiz else (r.position.x + r.size.x / 2)
				for c: Vector2i in _cells_of(f):
					var k := (c.x - r.position.x) if horiz else (c.y - r.position.y)
					var band := clampi(k * bands / along, 0, bands - 1)
					_fset(c, base + 1.5 * float(bands - 1) - 1.5 * float(band))
					var off := (c.y if horiz else c.x) - mid
					if absi(off) <= 0 or (absi(off) == 1 and gen_rng.randf() < 0.3):
						_make_pool(c, 0.5, "вода")
			"grove":
				if classic:
					for c: Vector2i in _cells_of(f, 1):
						var n2 := (noise.get_noise_2d(float(c.x), float(c.y)) + 1.0) * 0.5
						_fset(c, base + floorf(n2 * 2.0) * 0.5)
				for c2: Vector2i in _cells_of(f, 2):
					if noise.get_noise_2d(float(c2.x) * 2.0, float(c2.y) * 2.0) > 0.35:
						_make_pool(c2, 0.6, "вода")
			"lava_lake", "flooded":
				var lava := String(f["room"]) == "lava_lake"
				for c: Vector2i in _cells_of(f, 1):
					var isl := noise.get_noise_2d(float(c.x) * 1.5, float(c.y) * 1.5) > (0.25 if lava else 0.45)
					if isl:
						continue
					_make_pool(c, 0.8 if lava else 0.6, "лава" if lava else "вода")
				if lava:
					# островок с сундуком посередине
					var cc3: Vector2i = f["center"]
					for c3: Vector2i in [cc3, cc3 + Vector2i(1, 0)]:
						_unpool(c3)
						if _walk(c3):
							floor_h[_idx(c3.x, c3.y)] = base + (0.5 if classic else 0.0)
			"gallery":
				_shape_atrium(f)
			"cavern":
				_shape_cavern(f)
			"chasm_bridge":
				f["force_river"] = true

# Большая пещера — через все ярусы этажа, каждый раз одна из четырёх: спираль (спуск по краю ступенями по 0.5 м,
# уступы среднего яруса), чаша (кольца-уступы к середине), трещина (провал поперёк, по сторонам верх),
# провал с колоннами. Дно — нижний ярус; иногда озеро (жидкость биома нижнего яруса: вода, а может и лава).
# Потолок общий, на 6.5 м выше края: всё видно сверху. Где не зайти пешком, генератор ставит стремянки и лианы.
func _shape_cavern(f: Dictionary) -> void:
	var cells := _cells_of(f)
	if cells.is_empty():
		return
	var depth := float(maxi(_zones() - 1, 2)) * CFG.zone_drop
	var top := 0.0
	f["base"] = top
	f["zone"] = 0
	# расстояние до края пещеры (в клетках): от клеток у камня внутрь
	var edge := {}
	var q: Array[Vector2i] = []
	for c: Vector2i in cells:
		for d: Vector2i in N4:
			if _tile(c + d) == ROCK:
				edge[c] = 0
				q.append(c)
				break
	var qi := 0
	while qi < q.size():
		var c0: Vector2i = q[qi]
		qi += 1
		for d: Vector2i in N4:
			var n := c0 + d
			if not edge.has(n) and _walk(n) and (f["rect"] as Rect2i).has_point(n):
				edge[n] = int(edge[c0]) + 1
				q.append(n)
	var cf := Vector2(f["center"]) + Vector2(0.5, 0.5)
	var phase := gen_rng.randf()
	var noise := FastNoiseLite.new()
	noise.seed = gen_rng.randi()
	noise.frequency = 0.25
	var bottom_pn := String((zone_themes[zone_themes.size() - 1] if zone_themes.size() > 1 else theme).get("pn", "вода"))
	# каждый раз другая: спираль по краю / чаша уступами / трещина поперёк / провал с колоннами
	var kinds := ["spiral", "bowl", "rift", "pillars"]
	var kind: String = kinds[gen_rng.randi() % kinds.size()]
	f["cavern_kind"] = kind
	var rift_dir := Vector2.from_angle(gen_rng.randf() * PI)
	var maxe := 1
	for c0: Vector2i in cells:
		maxe = maxi(maxe, int(edge.get(c0, 0)))
	var lake: Array[Vector2i] = []
	for c: Vector2i in cells:
		var e := int(edge.get(c, 9))
		var nz := noise.get_noise_2d(float(c.x), float(c.y))
		var h := top - depth
		match kind:
			"spiral":
				var ang := atan2(float(c.y) + 0.5 - cf.y, float(c.x) + 0.5 - cf.x)
				var t := fposmod(ang / TAU + phase, 1.0)
				if e <= 1:
					h = top - snappedf(t * depth, 0.5)                   # спуск по краю
				elif e <= 3 and nz > -0.1:
					h = top - CFG.zone_drop                              # уступы среднего яруса
			"bowl":
				# кольца-уступы по 1.5 м к середине, границы колец гуляют по шуму
				var ring := clampi(int(float(e) / float(maxe) * 6.0 + nz * 1.4), 0, 6)
				h = top - snappedf(depth * float(ring) / 6.0, 0.5)
			"rift":
				# трещина поперёк пещеры шириной 3–4 клетки; по сторонам — ровный верх с выступами
				var off := Vector2(float(c.x) + 0.5, float(c.y) + 0.5) - cf
				var across := absf(off.dot(rift_dir.orthogonal())) + nz * 1.2
				if across > 2.2:
					h = top - (CFG.zone_drop if e >= 2 and nz > 0.3 else 0.0)
			"pillars":
				# верх по краю, середина — провал, из него до потолка поднимаются колонны
				if e <= 1 or (e <= 2 and nz > 0.2):
					h = top
				elif e <= 3 and nz < -0.35:
					h = top - CFG.zone_drop
		_fset(c, h)
		if h <= top - depth + 0.01 and e >= 3 and noise.get_noise_2d(float(c.x) * 1.7 + 50.0, float(c.y) * 1.7) > 0.6 - CFG.cavern_lake * 1.2:
			lake.append(c)
	# озеро на дне — не всегда (cavern_lake — и как часто, и сколько дна)
	if gen_rng.randf() > CFG.cavern_lake + 0.1:
		lake.clear()
	# колонны от дна до потолка: в «провале с колоннами» много, в остальных 0–2
	var inner: Array[Vector2i] = []
	for c: Vector2i in cells:
		if int(edge.get(c, 0)) >= 3 and _fh(c) <= top - depth + 0.01 and not lake.has(c) and c != f["center"]:
			inner.append(c)
	var n_pil := gen_rng.randi_range(4, 8) if kind == "pillars" else gen_rng.randi_range(0, 2)
	for k in range(mini(n_pil, inner.size() / 8)):
		var pc: Vector2i = inner[gen_rng.randi() % inner.size()]
		grid[_idx(pc.x, pc.y)] = ROCK
	for c: Vector2i in lake:
		if _walk(c) and c != f["center"]:
			_make_pool(c, 0.8, bottom_pn)
	f["cavern_depth"] = depth

# Атриум — зал на два яруса. Вдоль длинных стен балконы (2 клетки) на уровне яруса комнаты, между ними
# нижний зал на ярус ниже. Через нижний зал — мост с балкона на балкон, с каждого балкона — лестница вниз.
# Коридоры, вошедшие в зал с короткой стороны, оказываются внизу: атриум сам соединяет два яруса.
func _shape_atrium(f: Dictionary) -> void:
	var r: Rect2i = f["rect"]
	var base: float = f["base"]
	var low := base - CFG.zone_drop
	var wide := r.size.x >= r.size.y
	var u := Vector2i(1, 0) if wide else Vector2i(0, 1)    # вдоль балконов
	var v := Vector2i(0, 1) if wide else Vector2i(1, 0)    # поперёк, от балкона к балкону
	var nu := r.size.x if wide else r.size.y
	var nv := r.size.y if wide else r.size.x
	for i in range(nu):
		for k in range(nv):
			var c := r.position + u * i + v * k
			if _walk(c):
				floor_h[_idx(c.x, c.y)] = base if (k <= 1 or k >= nv - 2) else low
	f["headroom"] = 2.0
	f["low"] = low
	# с каждого балкона лестница вниз: в крайнем нижнем ряду, площадка у короткой стены на уровне балкона.
	# Первая — от левой стены, вторая — от правой у дальнего балкона: балконы связаны и без моста.
	for side in ([0, 1] if CFG.flights else []):
		var row := r.position + v * (2 if side == 0 else nv - 3) + u * (0 if side == 0 else nu - 1)
		var dir := u if side == 0 else -u
		var steps: Array[Vector2i] = []
		for i in range(1, 1 + _flight_n()):
			steps.append(row + dir * i)
		floor_h[_idx(row.x, row.y)] = base
		_make_flight(row, steps, row + dir * (1 + _flight_n()), base, low)
	# мост через нижний зал — только если с обеих сторон его ждёт балкон
	var mid := nu / 2 + (1 if nu / 2 <= _flight_n() + 1 else 0)
	var a := r.position + u * mid + v * 2
	var b := r.position + u * mid + v * (nv - 3)
	if _walk(a - v) and _walk(b + v) and is_equal_approx(_fh(a - v), base) and is_equal_approx(_fh(b + v), base):
		f["deck"] = [a, b, base]
	# водопад с дальнего балкона в нижний зал (в озерцо можно прыгнуть без урона)
	var top := r.position + u * (nu - 3) + v * (nv - 2)
	var bot := top - v
	if CFG.atrium_waterfall and _walk(top) and _walk(bot) and not flight_at.has(bot):
		_make_pool(top, 0.4, "вода")
		_make_pool(bot, 0.9, "вода")
		if _walk(bot - v) and not flight_at.has(bot - v):
			_make_pool(bot - v, 0.9, "вода")

# Лестничный марш: с площадки top_c (высота top) вниз по клеткам steps до клетки after (высота bot).
# Пол клетки марша — высота её нижнего края (по нему считаются стены и потолок), а ходят по наклонной
# плоскости, которую кладёт _spawn_flights. Соседние клетки марша связаны, как лестницей: враги проходят.
func _fset(c: Vector2i, h: float) -> void:
	if _walk(c) and c != start_cell:
		floor_h[_idx(c.x, c.y)] = h

func _make_flight(top_c: Vector2i, steps: Array[Vector2i], after: Vector2i, top: float, bot: float) -> void:
	var d := steps[0] - top_c
	var s := (top - bot) / float(steps.size())
	var prev := top_c
	for i in steps.size():
		var c: Vector2i = steps[i]
		_unpool(c)
		var hi := top - s * float(i)
		var lo := top - s * float(i + 1)
		floor_h[_idx(c.x, c.y)] = lo
		flight_at[c] = {"dir": d, "top": hi, "bot": lo}
		climb_links[_climb_key(prev, c)] = true
		prev = c
	climb_links[_climb_key(prev, after)] = true
	flights.append({"cells": steps, "dir": d, "top": top, "bot": bot, "from": top_c, "to": after})

func _make_pool(c: Vector2i, depth: float, kind: String) -> void:
	if not _walk(c) or c == start_cell or c == stairs_cell or _near_flight(c):
		return
	var i := _idx(c.x, c.y)
	if pool_map[i] == 1:
		return
	pool_map[i] = 1
	liq_kind[c] = kind
	liquid_lvl[c] = floor_h[i] - 0.15
	floor_h[i] -= depth

func _unpool(c: Vector2i) -> void:
	var i := _idx(c.x, c.y)
	if pool_map[i] == 1:
		floor_h[i] = float(liquid_lvl.get(c, floor_h[i])) + 0.15
	pool_map[i] = 0
	liq_kind.erase(c)
	liquid_lvl.erase(c)

func _liq(c: Vector2i) -> String:
	return String(liq_kind.get(c, _theme_at(c).get("pn", "вода")))

func _in_room(c: Vector2i) -> bool:
	for f: Dictionary in feats:
		if (f["rect"] as Rect2i).has_point(c):
			return true
	return false

# Ярусы коридоров и лестницы между ними.
# 1) Каждая клетка вне комнат получает ярус ближайшей комнаты (по проходам) и ровный пол на его высоте.
# 2) Там, где коридор переходит с яруса на ярус, ищется прямой участок на flight_cells клеток — он становится
#    лестницей. 3) Стыки, где лестница не встала (коридор вдоль стены зала, поворот), — обрыв с водопадом.
func _storeys() -> void:
	var zone := PackedInt32Array()
	zone.resize(MAP_W * MAP_H)
	zone.fill(-1)
	if _gen_style() == 3:
		# «Шумовые пещеры»: высоты уже из шума, ярус — по высоте пола; ничего не выравниваем
		for i in grid.size():
			if grid[i] != ROCK:
				zone[i] = clampi(int(round(-floor_h[i] / CFG.zone_drop)), 0, _zones() - 1)
		cell_zone = zone
		return
	var in_room := PackedByteArray()
	in_room.resize(MAP_W * MAP_H)
	in_room.fill(0)
	var q: Array[Vector2i] = []
	for f: Dictionary in feats:
		var r: Rect2i = f["rect"]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var i := _idx(x, y)
				in_room[i] = 1
				var c := Vector2i(x, y)
				if grid[i] == ROCK or flight_at.has(c):
					continue
				var h := float(liquid_lvl.get(c, floor_h[i] - 0.15)) + 0.15 if pool_map[i] == 1 else floor_h[i]
				zone[i] = int(round(-h / CFG.zone_drop))
				q.append(c)
	var qi := 0
	while qi < q.size():
		var c0: Vector2i = q[qi]
		qi += 1
		for d: Vector2i in N4:
			var n := c0 + d
			if _open(n) and zone[_idx(n.x, n.y)] < 0 and not flight_at.has(n):
				zone[_idx(n.x, n.y)] = zone[_idx(c0.x, c0.y)]
				q.append(n)
	for i in grid.size():
		if grid[i] != ROCK and in_room[i] == 0 and zone[i] >= 0 and pool_map[i] == 0:
			floor_h[i] = -CFG.zone_drop * float(zone[i])
	if CFG.flights:
		_place_flights(zone, in_room)
	if _gen_style() != 1 and CFG.tunnel_slopes:
		_slope_corridors(zone, in_room)
	cell_zone = zone
	_zone_cliffs(zone)

# «Пещеры и залы»: коридор внутри яруса — плавный спуск от одной комнаты к другой (ступени по 0.5 м).
# Комнаты, лестничные марши и их площадки не трогаем.
func _slope_corridors(zone: PackedInt32Array, in_room: PackedByteArray) -> void:
	var keep := {}
	for fl: Dictionary in flights:
		keep[fl["from"]] = true
		keep[fl["to"]] = true
	var free: Array[int] = []
	for i in grid.size():
		var c := Vector2i(i % MAP_W, i / MAP_W)
		if grid[i] != ROCK and in_room[i] == 0 and pool_map[i] == 0 and zone[i] >= 0 \
				and not flight_at.has(c) and not keep.has(c) and not closet_cells.has(c):
			free.append(i)
	for it in range(80):
		for i: int in free:
			var c := Vector2i(i % MAP_W, i / MAP_W)
			var sum := 0.0
			var n := 0
			for d: Vector2i in N4:
				var nb := c + d
				var ni := _idx(nb.x, nb.y)
				if _open(nb) and pool_map[ni] == 0 and zone[ni] == zone[i] and not flight_at.has(nb):
					sum += floor_h[ni]
					n += 1
			if n > 0:
				floor_h[i] = sum / float(n)
	for i: int in free:
		floor_h[i] = snappedf(floor_h[i], 0.5)

# клетка коридора без развилок: не комната, не тайник, не лужа, ровно два открытых соседа
func _corridor_cell(c: Vector2i, in_room: PackedByteArray) -> bool:
	if not _walk(c) or in_room[_idx(c.x, c.y)] == 1 or closet_cells.has(c) or flight_at.has(c):
		return false
	if pool_map[_idx(c.x, c.y)] == 1 or c == start_cell or c == stairs_cell:
		return false
	var n := 0
	for d: Vector2i in N4:
		if _open(c + d):
			n += 1
	return n == 2

# от клетки c (пришли из prev) идём по коридору без развилок; последняя клетка цепочки — где коридор кончился
func _chain(c: Vector2i, prev: Vector2i, in_room: PackedByteArray, max_len: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = [c]
	while out.size() < max_len and _corridor_cell(c, in_room):
		var nxt := Vector2i(-1, -1)
		for d: Vector2i in N4:
			if c + d != prev and _open(c + d):
				nxt = c + d
		if nxt.x < 0 or out.has(nxt):
			break
		prev = c
		c = nxt
		out.append(c)
	return out

func _place_flights(zone: PackedInt32Array, in_room: PackedByteArray) -> void:
	for y in range(1, MAP_H - 1):
		for x in range(1, MAP_W - 1):
			var a := Vector2i(x, y)
			if not _walk(a) or flight_at.has(a) or zone[_idx(x, y)] < 0:
				continue
			for d: Vector2i in N4:
				var b := a + d
				if not _walk(b) or flight_at.has(b):
					continue
				var dz := zone[_idx(b.x, b.y)] - zone[_idx(x, y)]
				if dz < 1 or dz > 2:
					continue
				_try_flight(a, b, dz, zone, in_room)

# Стык ярусов: a — верхняя клетка, b — нижняя. Собираем коридор по обе стороны стыка (с поворотами, без развилок)
# и ищем на нём прямой участок нужной длины. Клетки между стыком и лестницей переходят на ярус своей стороны.
func _try_flight(a: Vector2i, b: Vector2i, dz: int, zone: PackedInt32Array, in_room: PackedByteArray) -> bool:
	var n := _flight_n() * dz
	var za := zone[_idx(a.x, a.y)]
	var zb := za + dz
	var up := _chain(a, b, in_room, 14)
	var dn := _chain(b, a, in_room, 14)
	var path: Array[Vector2i] = []
	for i in range(up.size() - 1, -1, -1):
		path.append(up[i])
	var cut := path.size()            # path[cut] = b: первая нижняя клетка
	path.append_array(dn)
	# окно [s, s+n): лестница; path[s-1] — площадка сверху, path[s+n] — низ
	var best := -1
	var best_shift := 999
	for s in range(1, path.size() - n):
		var dir := path[s + 1] - path[s] if n > 1 else path[s] - path[s - 1]
		var ok := path[s] - path[s - 1] == dir and path[s + n] - path[s + n - 1] == dir
		for i in range(s, s + n):
			if not ok:
				break
			var c: Vector2i = path[i]
			var side := Vector2i(dir.y, dir.x)
			ok = _corridor_cell(c, in_room) and _tile(c + side) == ROCK and _tile(c - side) == ROCK
			if i > s and path[i] - path[i - 1] != dir:
				ok = false
		if not ok:
			continue
		# всё между стыком и окном (вместе с площадкой/низом на чужой стороне) должно быть простым коридором
		for i in range(mini(s - 1, cut), maxi(s + n + 1, cut)):
			if i < s or i >= s + n:
				var wrong_side := (i >= cut and i < s) or (i < cut and i >= s + n)
				if wrong_side and not _corridor_cell(path[i], in_room):
					ok = false
		if not ok:
			continue
		var shift := absi(s + n / 2 - cut)
		if shift < best_shift:
			best_shift = shift
			best = s
	if best < 0:
		return false
	var top := -CFG.zone_drop * float(za)
	var bot := -CFG.zone_drop * float(zb)
	for i in path.size():
		var c: Vector2i = path[i]
		if i >= best and i < best + n:
			zone[_idx(c.x, c.y)] = za
		elif i < best and i >= cut:
			zone[_idx(c.x, c.y)] = za
			floor_h[_idx(c.x, c.y)] = top
		elif i >= best + n and i < cut:
			zone[_idx(c.x, c.y)] = zb
			floor_h[_idx(c.x, c.y)] = bot
	var steps: Array[Vector2i] = []
	for i in range(best, best + n):
		steps.append(path[i])
	_make_flight(path[best - 1], steps, path[best + n], top, bot)
	return true

# стык ярусов без лестницы: наверху ручей, внизу озерцо — водопад (_spawn_liquids); прыгнуть можно, подняться нет
func _zone_cliffs(zone: PackedInt32Array) -> void:
	var done := {}
	for y in range(1, MAP_H - 1):
		for x in range(1, MAP_W - 1):
			var a := Vector2i(x, y)
			if not _walk(a) or pool_map[_idx(x, y)] == 1 or flight_at.has(a):
				continue
			for d: Vector2i in N4:
				var b := a + d
				if not _walk(b) or flight_at.has(b) or _linked(a, b):
					continue
				if _fh(a) - _fh(b) < 2.0:
					continue
				var key := Vector2i(zone[_idx(x, y)], (x / 6) * 100 + y / 6)
				if done.has(key):
					continue
				done[key] = true
				if gen_rng.randf() >= CFG.cliff_waterfalls:
					continue   # просто обрыв: вниз прыжком или по верёвке, наверх — стремянка (_ensure_reach)
				_make_pool(a, 0.35, "вода")
				if _walk(a - d) and not flight_at.has(a - d) and absf(_fh(a - d) - _fh(a) - 0.35) < 0.01:
					_make_pool(a - d, 0.35, "вода")
				_make_pool(b, 1.0, "вода")
				if _walk(b + d) and not flight_at.has(b + d) and absf(_fh(b + d) - _fh(b) - 1.0) < 0.01:
					_make_pool(b + d, 1.0, "вода")

# Потолки: у клетки потолок над самой высокой точкой рядом (иначе обрыв упрётся в потолок),
# у комнаты — общий над её самым высоким полом: с балкона виден низ, снизу — балкон.
func _finalize_ceilings() -> void:
	var rel := ceil_h.duplicate()
	for i in grid.size():
		if grid[i] == ROCK:
			continue
		var c := Vector2i(i % MAP_W, i / MAP_W)
		var top := maxf(floor_h[i], float(liquid_lvl.get(c, floor_h[i])))
		for d: Vector2i in N4:
			var n := c + d
			if _open(n):
				top = maxf(top, floor_h[_idx(n.x, n.y)])
		ceil_h[i] = top + rel[i]
	for f: Dictionary in feats:
		var cells := _cells_of(f)
		if cells.is_empty():
			continue
		var mx := -INF
		for c: Vector2i in cells:
			mx = maxf(mx, floor_h[_idx(c.x, c.y)])
		var extra := float(f.get("headroom", 0.0))
		for c: Vector2i in cells:
			var i := _idx(c.x, c.y)
			ceil_h[i] = maxf(ceil_h[i], mx + rel[i] + extra)

# Связность. Обрыв без лестницы в коридоре (коридор упёрся в бок зала, повернул у стыка) — односторонний:
# спрыгнуть можно, подняться нет. Сначала пробуем поставить у такого обрыва марш внутри зала (_cliff_flight),
# и только если места нет — стремянку. reach_fixes считает стремянки: проверка уровней следит, чтобы их было мало.
func _ensure_reach() -> void:
	reach_fixes = 0
	for it in range(200):
		var fwd := _bfs(start_cell, 99999)
		var back := _bfs(start_cell, 99999, true)
		# пары «можно дойти — нельзя дойти» и «можно вернуться — нельзя вернуться»
		var pairs: Array[Vector4i] = []
		var dhs: Array[float] = []
		for y in range(1, MAP_H - 1):
			for x in range(1, MAP_W - 1):
				var a := Vector2i(x, y)
				var ia := _idx(x, y)
				if not _walk(a) or fwd[ia] < 0:
					continue
				for nn: Vector2i in N4:
					var b := a + nn
					if not _walk(b):
						continue
					var ib := _idx(b.x, b.y)
					if fwd[ib] < 0 or (back[ia] < 0 and back[ib] >= 0):
						pairs.append(Vector4i(a.x, a.y, b.x, b.y))
						dhs.append(absf(_fh(b) - _fh(a)))
		if pairs.is_empty():
			break
		var done := false
		for p: Vector4i in pairs:
			if CFG.flights and _cliff_flight(Vector2i(p.x, p.y), Vector2i(p.z, p.w)):
				done = true
				break
		if done:
			continue
		var bi := 0
		for i in pairs.size():
			var on_flight := flight_at.has(Vector2i(pairs[i].x, pairs[i].y)) or flight_at.has(Vector2i(pairs[i].z, pairs[i].w))
			if not on_flight:
				dhs[i] -= 100.0   # стремянку — не на бок лестницы
			if dhs[i] < dhs[bi]:
				bi = i
		_add_climb(Vector2i(pairs[bi].x, pairs[bi].y), Vector2i(pairs[bi].z, pairs[bi].w))
		reach_fixes += 1
	# что так и осталось недостижимым — засыпаем (кроме тайников: туда ведёт трещина, её разбивают)
	var d2 := _bfs(start_cell, 99999)
	for i in grid.size():
		if grid[i] == FLOOR and d2[i] < 0 and not closet_cells.has(Vector2i(i % MAP_W, i / MAP_W)) \
				and not (prefab_mask.size() > 0 and prefab_mask[i] == 1):
			grid[i] = ROCK
			pool_map[i] = 0

# марш у обрыва между соседними p и q: либо вниз в нижний зал (клетки за обрывом опускаются ступенями),
# либо врезкой в верхний пол (клетки перед обрывом). Нужны ровные свободные клетки по прямой.
func _cliff_flight(p: Vector2i, q: Vector2i) -> bool:
	if _linked(p, q):
		return false
	var hp := _dry_h(p)
	var hq := _dry_h(q)
	var hi := p if hp > hq else q
	var lo := q if hi == p else p
	var top := maxf(hp, hq)
	var bot := minf(hp, hq)
	var dz := int(round((top - bot) / CFG.zone_drop))
	if dz < 1 or dz > 2 or absf(top - bot - float(dz) * CFG.zone_drop) > 0.01:
		return false
	var n := _flight_n() * dz
	var d := lo - hi
	var steps: Array[Vector2i] = []
	var land := hi
	var after := lo + d * n
	# вариант 1: ступени уходят в нижнюю сторону; вариант 2: врезаются в верхнюю
	var ok := _flight_free(hi, top)
	for k in range(n + 1):
		ok = ok and _flight_free(lo + d * k, bot)
	if ok:
		for k in range(n):
			steps.append(lo + d * k)
	else:
		ok = _flight_free(lo, bot)
		for k in range(n + 1):
			ok = ok and _flight_free(hi - d * k, top)
		if not ok:
			return false
		for k in range(n - 1, -1, -1):
			steps.append(hi - d * k)
		land = hi - d * n
		after = lo
	# водопад, если он стоял на этом месте, уступает место лестнице
	for c: Vector2i in steps + [land, after, lo + d, hi - d]:
		if _walk(c):
			_unpool(c)
	_make_flight(land, steps, after, top, bot)
	return true

# высота пола без лужи (у лужи — уровень жидкости)
func _dry_h(c: Vector2i) -> float:
	if pool_map[_idx(c.x, c.y)] == 1:
		return float(liquid_lvl.get(c, _fh(c))) + 0.15
	return _fh(c)

func _flight_free(c: Vector2i, h: float) -> bool:
	if not _walk(c) or not is_equal_approx(_dry_h(c), h) or _near_flight(c) or closet_cells.has(c):
		return false
	if prefab_mask.size() > 0 and prefab_mask[_idx(c.x, c.y)] == 1:
		return false   # комнату-заготовку не перестраиваем
	return c != start_cell and c != stairs_cell

func _add_climb(a: Vector2i, b: Vector2i) -> void:
	var lo := a if _fh(a) < _fh(b) else b
	var hi := b if lo == a else a
	climb_links[_climb_key(a, b)] = true
	climbs.append({"a": lo, "b": hi, "dir": hi - lo, "bottom": _fh(lo), "top": _fh(hi),
		"kind": "vine" if _is_cave(lo.x, lo.y) else "ladder"})

func _spawn_climbs() -> void:
	for cz: Dictionary in climbs:
		_spawn_climb(cz)

func _spawn_climb(cz: Dictionary) -> void:
	_climb_glow(cz)
	if call("_cv_climb", cz):
		return   # рисованные пещеры: лестница и лиана без кубиков (07d2_cave_look.gd)
	if true:
		var a: Vector2i = cz["a"]
		var d: Vector2i = cz["dir"]
		var bottom: float = cz["bottom"]
		var top: float = cz["top"]
		var hgt := top - bottom + 0.6
		var mi := MeshInstance3D.new()
		var ctex: Texture2D = _rope_tex() if String(cz["kind"]) == "rope" else _prop_tex(String(cz["kind"]))
		var edge0 := _cc(a) + Vector3(d.x, 0, d.y) * (CELL * 0.5 - 0.06)
		if CFG.sprite_look != 0 and ctex != null:
			# объёмные кубики, как у остальных спрайтов (sprite_look); картинка повторяется по высоте шагом 1.8 м
			var tiles := maxi(1, int(round(hgt / 1.8)))
			var vm := _vs_climb_mesh(ctex, tiles)
			if vm != null:
				var px := 0.9 / float(ctex.get_width())
				var ky := hgt / (float(ctex.get_height() * tiles) * px)
				mi.mesh = vm
				mi.material_override = _vs_material(true)
				var depth_off := float(CFG.voxel_sprite_depth) * px * 0.5
				var e2 := edge0 - Vector3(d.x, 0, d.y) * depth_off
				mi.transform = Transform3D(Basis(Vector3.UP, atan2(float(d.x), float(d.y))).scaled(Vector3(px, px * ky, px)), Vector3(e2.x, bottom + hgt * 0.5, e2.z))
				world_root.add_child(mi)
				return
		var qm := QuadMesh.new()
		qm.size = Vector2(0.9, hgt)
		mi.mesh = qm
		var m := StandardMaterial3D.new()
		m.albedo_texture = ctex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.uv1_scale = Vector3(1.0, hgt / 1.8, 1.0)
		m.texture_repeat = true
		mi.material_override = m
		var edge := _cc(a) + Vector3(d.x, 0, d.y) * (CELL * 0.5 - 0.06)
		mi.position = Vector3(edge.x, bottom + hgt * 0.5, edge.z)
		mi.rotation.y = atan2(float(d.x), float(d.y))
		world_root.add_child(mi)

# лиана/лестница видна в темноте: по краям светящиеся направляющие (game_config climb_glow), на карте — отметка
var _climb_glow_mat: StandardMaterial3D

func _climb_glow(cz: Dictionary) -> void:
	if not CFG.climb_glow:
		return
	if _climb_glow_mat == null:
		_climb_glow_mat = StandardMaterial3D.new()
		_climb_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_climb_glow_mat.albedo_color = CFG.climb_glow_color
	var a: Vector2i = cz["a"]
	var d: Vector2i = cz["dir"]
	var bottom: float = cz["bottom"]
	var hgt: float = float(cz["top"]) - bottom + 0.6
	var edge := _cc(a) + Vector3(d.x, 0, d.y) * (CELL * 0.5 - (0.16 if call("_cv_on") else 0.1))
	var side := Vector3(d.y, 0, -d.x) * (0.84 if call("_cv_on") else 1.0)   # на рисованной — у самых жердей: стена там бугристая
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, hgt, 0.06)
	bm.material = _climb_glow_mat
	for sx in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = edge + side * 0.5 * sx + Vector3(0, bottom + hgt * 0.5, 0)
		world_root.add_child(mi)

# цвет ступеней: у них нет текстуры, поэтому в залах с текстурой пола берётся её средний цвет
func _step_tone() -> Color:
	var c: Color = theme["floor"]
	var tex := biome.get("floor_tex") as Texture2D
	if not _halls() or tex == null:
		return c
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.resize(1, 1, Image.INTERPOLATE_LANCZOS)
	return c * img.get_pixel(0, 0)

# Ступени марша: невидимая наклонная плоскость (по ней ходят герой и физика) и ступени по 4 на клетку.
func _spawn_flights() -> void:
	var stone: Color = _step_tone()
	var wide := CELL - (0.02 if _halls() else 0.0)   # у ровной стены ступень не лежит с ней в одной плоскости: иначе рябит
	for fl: Dictionary in flights:
		var cells: Array = fl["cells"]
		var d: Vector2i = fl["dir"]
		var top: float = fl["top"]
		var bot: float = fl["bot"]
		var fwd := Vector3(d.x, 0, d.y)
		var run := float(cells.size()) * CELL
		var start := _cc(cells[0]) - fwd * CELL * 0.5
		var slope := (fwd * run + Vector3(0, bot - top, 0))
		var z := slope.normalized()
		var side := Vector3(-fwd.z, 0, fwd.x)
		var nrm := z.cross(side)
		if nrm.y < 0.0:
			side = -side
			nrm = -nrm
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(CELL, 0.4, slope.length())
		cs.shape = bs
		body.add_child(cs)
		var mid := Vector3(start.x, top, start.z) + slope * 0.5
		body.transform = Transform3D(Basis(side, nrm, z), mid - nrm * 0.2)
		world_root.add_child(body)
		if _vox_walls() and bool(call("_cv_steps", fl, stone)):
			continue
		if _vox_walls() and _lk_mat != null:
			_flight_voxels(fl, stone)
			continue
		var per := 4
		var n := cells.size() * per
		var rise := (top - bot) / float(n)
		var tread := run / float(n)
		for k in range(n):
			var h := top - rise * (float(k) + 0.5)
			var lo := top - rise * float((k / per + 1) * per) - 0.3   # до пола своей клетки марша
			var centre := Vector3(start.x, 0, start.z) + fwd * tread * (float(k) + 0.5)
			var size := Vector3(wide, h - lo, tread) if d.x == 0 else Vector3(tread, h - lo, wide)
			_mesh_box(world_root, Vector3(centre.x, (h + lo) * 0.5, centre.z), size, _shade(stone, k, cells.size(), 5, 0.12).lightened(0.05 if k % 2 == 0 else 0.0))

# воксельный марш (воксельный вид): ступени высотой в кубик look_voxel, каждая ступень — ряд кубиков
# с пестротой, как стены; ходят всё так же по невидимой наклонной плоскости
func _flight_voxels(fl: Dictionary, stone: Color) -> void:
	var cells: Array = fl["cells"]
	var d: Vector2i = fl["dir"]
	var top: float = fl["top"]
	var bot: float = fl["bot"]
	var vs := _lk_vs
	var fwd := Vector3(d.x, 0, d.y)
	var side := Vector3(absf(fwd.z), 0, absf(fwd.x))
	var run := float(cells.size()) * CELL
	var start := _cc(cells[0]) - fwd * CELL * 0.5
	var n := maxi(cells.size() * 2, int(round((top - bot) / vs)))    # ступенек
	var rise := (top - bot) / float(n)
	var tread := run / float(n)
	_lk_v = PackedVector3Array()
	_lk_nm = PackedVector3Array()
	_lk_c = PackedColorArray()
	_lk_i = PackedInt32Array()
	var across := int(round(CELL / vs))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cells[0])
	for k in range(n):
		var h := top - rise * float(k + 1)
		var lo := top - rise * float(k + 2) - 0.02 if k < n - 1 else bot - 0.3
		var c0 := start + fwd * tread * float(k)
		var c1 := c0 + fwd * tread
		var base := _shade(stone, k, cells.size(), 5, 0.1)
		for j in range(across):
			# поперёк марша — кубики своего оттенка, у края чуть темнее
			var a := c0 - side * (CELL * 0.5) + side * vs * float(j)
			var b := c1 - side * (CELL * 0.5) + side * vs * float(j + 1)
			var col := base * rng.randf_range(0.86, 1.04)
			if j == 0 or j == across - 1:
				col = col.darkened(0.12)
			col.a = 1.0
			var mn := Vector3(minf(a.x, b.x), lo, minf(a.z, b.z))
			var mx := Vector3(maxf(a.x, b.x), h, maxf(a.z, b.z))
			_vox_box(mn, mx, col)
	if _lk_v.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _lk_v
	arr[Mesh.ARRAY_NORMAL] = _lk_nm
	arr[Mesh.ARRAY_COLOR] = _lk_c
	arr[Mesh.ARRAY_INDEX] = _lk_i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, _lk_mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	world_root.add_child(mi)

func _vox_box(mn: Vector3, mx: Vector3, col: Color) -> void:
	if _rl_kind != "-":
		_rl_parts.append(["box", mn, mx, col, _rl_kind])
	var top_c := col.lightened(0.06)
	var sd := col.darkened(0.15)
	_lk_quad(Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3.UP, top_c, top_c, top_c, top_c)
	_lk_quad(Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mn.x, mx.y, mn.z), Vector3.FORWARD, sd, sd, col, col)
	_lk_quad(Vector3(mn.x, mn.y, mx.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3.BACK, sd, sd, col, col)
	_lk_quad(Vector3(mn.x, mn.y, mn.z), Vector3(mn.x, mn.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3(mn.x, mx.y, mn.z), Vector3.LEFT, sd, sd, col, col)
	_lk_quad(Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mx.y, mn.z), Vector3.RIGHT, sd, sd, col, col)

# ───── ЖИДКОСТИ И ВОДОПАДЫ ─────

var _liquid_shader: Shader
var _liquid_mats: Array = []   # время течения ставится на тиках анимации (anim_fps — «рывками»)

func _liquid_tick() -> void:
	if not anim_tick:
		return
	for m: ShaderMaterial in _liquid_mats:
		m.set_shader_parameter("t", _ts)

func _liquid_mat(kind: String, fall := false) -> ShaderMaterial:
	if _liquid_shader == null:
		_liquid_shader = Shader.new()
		_liquid_shader.code = """
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
uniform vec4 col : source_color = vec4(0.2, 0.4, 0.8, 1.0);
uniform float glow = 0.3;
uniform float alpha = 0.75;
uniform float fall = 0.0;
uniform float t = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = fall > 0.5 ? vec2(UV.x * 3.0, UV.y * 2.0 - t * 2.5) : wp.xz * 1.5 + vec2(t * 0.15, t * 0.07);
	uv = floor(uv * 8.0) / 8.0;
	float n = sin(uv.x * 2.7 + sin(uv.y * 1.9 + t * 1.3) * 1.5) * 0.5 + 0.5;
	float f = fall > 0.5 ? step(0.55, fract(uv.y * 0.5 + sin(uv.x * 3.0) * 0.2)) : 0.0;
	vec3 c = col.rgb * (0.75 + 0.4 * n) + vec3(f * 0.25);
	ALBEDO = c;
	EMISSION = col.rgb * glow * (0.6 + 0.6 * n);
	ROUGHNESS = 0.15;
	ALPHA = alpha;
}
"""
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cave_liquid.gdshader") if bool(call("_cv_on")) else _liquid_shader
	var c: Color = theme.get("pit", Color(0.2, 0.4, 0.8))
	for zt: Dictionary in zone_themes:
		if String(zt.get("pn", "")) == kind:
			c = zt["pit"]   # цвет жидкости — от биома яруса, где она своя
			break
	match kind:
		"вода": c = Color(0.18, 0.38, 0.62) if String(theme.get("pn", "")) != "вода" else c
		"лава": c = Color(1.0, 0.38, 0.08)
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("glow", 1.6 if kind == "лава" else (0.9 if kind == "кислота" or kind == "пустота" else 0.25))
	m.set_shader_parameter("alpha", 0.95 if kind == "лава" else 0.72)
	m.set_shader_parameter("fall", 1.0 if fall else 0.0)
	_liquid_mats.append(m)
	if _liquid_mats.size() > 64:
		_liquid_mats.pop_front()   # старые этажи
	return m

func _spawn_liquids() -> void:
	var mats := {}
	var pm := PlaneMesh.new()
	pm.size = Vector2(CELL, CELL)
	var lit := 0
	for y in range(MAP_H):
		for x in range(MAP_W):
			var c := Vector2i(x, y)
			if pool_map[_idx(x, y)] != 1:
				continue
			var kind := _liq(c)
			if not mats.has(kind):
				mats[kind] = _liquid_mat(kind)
			var lvl: float = liquid_lvl.get(c, _fh(c) + 0.45)
			var mi := MeshInstance3D.new()
			mi.mesh = pm
			mi.material_override = mats[kind]
			mi.position = Vector3((float(x) + 0.5) * CELL, lvl, (float(y) + 0.5) * CELL)
			world_root.add_child(mi)
			if call("_cv_on"):   # с каких сторон берег: там рваный край (cave_liquid.gdshader)
				var sh := [0.0, 0.0, 0.0, 0.0]
				for i in 4:
					var nb := c + ([Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)][i] as Vector2i)
					sh[i] = 0.0 if _inb(nb.x, nb.y) and pool_map[_idx(nb.x, nb.y)] == 1 or _open(nb) and _bottom(nb) < lvl - 0.9 else 1.0
				mi.set_instance_shader_parameter("shore", Vector4(sh[0], sh[1], sh[2], sh[3]))
			if (kind == "лава" or kind == "кислота") and (x + y * 3) % 5 == 0 and lit < 24:
				lit += 1
				var pl := OmniLight3D.new()
				pl.light_color = Color(1.0, 0.45, 0.15) if kind == "лава" else theme.get("pit", Color.GREEN)
				pl.light_energy = 1.0
				pl.omni_range = 5.0
				pl.position = mi.position + Vector3(0, 0.6, 0)
				world_root.add_child(pl)
			# водопад: вода переливается через край вниз
			for d: Vector2i in N4:
				var nc := c + d
				if not _open(nc):
					continue
				var nlo := _bottom(nc)
				if nlo < lvl - 0.9:
					_waterfall(c, d, lvl, nlo, kind)

func _waterfall(c: Vector2i, d: Vector2i, top: float, bottom: float, kind: String) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var h := top - bottom
	qm.size = Vector2(CELL * 0.8, h)
	mi.mesh = qm
	mi.material_override = _liquid_mat(kind, true)
	var edge := _cc(c) + Vector3(d.x, 0, d.y) * (CELL * 0.5 + 0.05)
	mi.position = Vector3(edge.x, bottom + h * 0.5, edge.z)
	mi.rotation.y = atan2(float(d.x), float(d.y))
	world_root.add_child(mi)
	_burst(Vector3(edge.x, bottom + 0.2, edge.z), Color(0.8, 0.9, 1.0), 0, 1.0)
	waterfalls.append({"pos": Vector3(edge.x, bottom + 0.1, edge.z), "t": randf()})

# ───── ОБСТАНОВКА КОМНАТ (после геометрии) ─────

func _furnish_rooms() -> void:
	ambush_spots.clear()
	waves.clear()
	webs.clear()
	var mobs: Array = biome["mobs"]
	for f: Dictionary in feats:
		var cells := _cells_of(f)
		if cells.is_empty():
			continue
		var r: Rect2i = f["rect"]
		var cc := _free_cell_near(f["center"])
		mobs = _mobs_at(f["center"])
		match String(f["room"]):
			"cavern":
				# дно освещено: сверху видно, кто там ходит. На уступе среднего яруса — сундук
				var low: Array[Vector2i] = []
				var mid: Array[Vector2i] = []
				var dep := float(f.get("cavern_depth", 9.0))
				for c: Vector2i in cells:
					if pool_map[_idx(c.x, c.y)] == 1 or _has_prop(c):
						continue
					if _fh(c) <= -dep + 0.01:
						low.append(c)
					elif absf(_fh(c) + CFG.zone_drop) < 0.01:
						mid.append(c)
				var gc: Color = _theme_at(f["center"])["glow"]
				for k in range(mini(4, low.size())):
					var lc2: Vector2i = low[gen_rng.randi() % low.size()]
					var l := OmniLight3D.new()
					l.light_color = gc
					l.light_energy = 1.6
					l.omni_range = 9.0
					l.position = _cc(lc2) + Vector3(0, 1.5, 0)
					world_root.add_child(l)
					_spawn_mushrooms(lc2, gc, false)
				if not mid.is_empty():
					_spawn_chest(mid[gen_rng.randi() % mid.size()], 1)
			"pit":
				# внизу — сундук, иногда шипы
				var low: Array[Vector2i] = []
				for c in _cells_of(f, 2):
					low.append(c)
				if not low.is_empty():
					_spawn_chest(low[gen_rng.randi() % low.size()], 1)
					if gen_rng.randf() < 0.5:
						for k in range(mini(3, low.size())):
							var sc: Vector2i = low[gen_rng.randi() % low.size()]
							if not _has_prop(sc):
								_make_spikes(sc, true)
			"shaft":
				var bottom_cells := _cells_of(f, 2)
				if not bottom_cells.is_empty():
					_spawn_chest(bottom_cells[0], 2)
					if gen_rng.randf() < 0.5:
						_spawn_altar(bottom_cells[bottom_cells.size() - 1], _roll_relic())
			"lava_lake":
				if _walk(f["center"]):
					_spawn_chest(f["center"], 2)
			"nest":
				for c in cells:
					if gen_rng.randf() < 0.35:
						_web(c)
				for k in range(gen_rng.randi_range(2, 4)):
					var ec: Vector2i = cells[gen_rng.randi() % cells.size()]
					if not _has_prop(ec):
						_egg_sac(ec)
				f["no_mobs"] = true
			"gauntlet":
				for c in _cells_of(f, 1):
					var roll := gen_rng.randf()
					if roll < 0.18 and not _has_prop(c):
						_make_spikes(c)
					elif roll < 0.3 and not _has_prop(c):
						_make_plate(c)
				if gen_rng.randf() < 0.6:
					_spawn_chest(cc, 1)
			"vault":
				var q := 2
				if gen_rng.randf() < 0.3:
					_spawn_mimic(cc)
				else:
					_spawn_chest(cc, q)
				for k in range(3):
					var pc: Vector2i = cells[gen_rng.randi() % cells.size()]
					if pc != cc and not _has_prop(pc):
						_make_plate(pc)
				for k2 in range(2):
					var sc2: Vector2i = cells[gen_rng.randi() % cells.size()]
					if sc2 != cc:
						_make_stalactite(sc2)
			"arena":
				waves.append({"feat": f, "state": "idle", "wave": 0, "bars": [], "t": 0.0})
				f["no_mobs"] = true
			"barracks":
				# оружейная стойка: награда за обычную стычку
				var w := _make_weapon(_roll_rarity(1))
				_drop_item(_cc(cc), w)
			"gallery":
				# лучники на балконе, мост над нижним залом, сундук внизу
				var ring: Array[Vector2i] = []
				for c in cells:
					if _fh(c) > float(f["base"]) - 0.1 and not flight_at.has(c) and pool_map[_idx(c.x, c.y)] == 0:
						ring.append(c)
				if f.has("deck"):
					_build_deck(f["deck"][0], f["deck"][1], float(f["deck"][2]))
				for k in range(mini(2, ring.size())):
					var rc: Vector2i = ring[gen_rng.randi() % ring.size()]
					_spawn_enemy(_cc(rc), "archer" if Game.enemy_defs.has("archer") else String(mobs[0]))
				_spawn_chest(cc, 1)
			"collapsed":
				for k in range(3):
					var sc3: Vector2i = cells[gen_rng.randi() % cells.size()]
					if _is_cave(sc3.x, sc3.y) or true:
						_make_stalactite(sc3)
				for k2 in range(3):
					var bc: Vector2i = cells[gen_rng.randi() % cells.size()]
					if not _has_prop(bc) and bc != cc:
						_spawn_barrel(bc, Vector3.ZERO, false, true)
			"grove":
				for c in cells:
					if gen_rng.randf() < 0.2 and pool_map[_idx(c.x, c.y)] == 0:
						_spawn_mushrooms(c, theme["glow"], gen_rng.randf() < 0.3)
				for k in range(2):
					var gc: Vector2i = cells[gen_rng.randi() % cells.size()]
					var _se: Dictionary = _spawn_enemy(_cc(gc), "shroom" if Game.enemy_defs.has("shroom") else String(mobs[0]))
					_se["dormant"] = true
					_se["wake_r"] = 2.5
			"library":
				for c in cells:
					if _wall_neighbors(c) >= 1 and gen_rng.randf() < 0.45 and not _has_prop(c) and c != cc:
						_bookshelf(c)
				if gen_rng.randf() < 0.5:
					_spawn_altar(cc, _roll_relic())
			"shrine":
				if not _has_prop(cc):
					_spawn_event(cc, ["fountain", "shrine", "devil", "wheel"][gen_rng.randi() % 4])
				f["no_mobs"] = true
			"flooded":
				for k in range(gen_rng.randi_range(2, 3)):
					var wc: Vector2i = cells[gen_rng.randi() % cells.size()]
					if pool_map[_idx(wc.x, wc.y)] == 1:
						var kk := "drowned" if Game.enemy_defs.has("drowned") else String(mobs[0])
						var e2: Dictionary = _spawn_enemy(_cc(wc), kk)
						e2["dormant"] = true
						e2["sleeper"] = true
						e2["wake_r"] = 3.0
						(e2["spr"] as Sprite3D).visible = false

func _egg_sac(c: Vector2i) -> void:
	var p := _cc(c)
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.45
	sm.height = 0.8
	m.mesh = sm
	m.material_override = _mat(Color(0.85, 0.85, 0.7), 0.3)
	m.position = p + Vector3(0, 0.4, 0)
	world_root.add_child(m)
	ambush_spots.append({"pos": p, "kind": "eggs", "node": m, "r": 2.6, "done": false})

func _web(c: Vector2i) -> void:
	webs[c] = true
	var spr := Sprite3D.new()
	spr.texture = _prop_tex("web")
	spr.pixel_size = 1.8 / 32.0
	spr.rotation.x = -PI * 0.5
	spr.rotation.y = randf() * TAU
	spr.modulate = Color(1, 1, 1, 0.7)
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.position = _cc(c) + Vector3(0, 0.04, 0)
	if bool(call("_cv_on")):
		spr.texture = load("res://sprites/cave_web.png")
		spr.pixel_size = 2.0 / 256.0
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	world_root.add_child(spr)

func _bookshelf(c: Vector2i) -> void:
	var p := _cc(c)
	var dirs: Array[Vector2i] = []
	for d: Vector2i in N4:
		if _tile(c + d) == ROCK:
			dirs.append(d)
	if dirs.is_empty() or _barrel_near(c):
		return
	var d0: Vector2i = dirs[0]
	var pos := p + Vector3(d0.x, 0, d0.y) * 0.55
	var b := StaticBody3D.new()
	b.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.6 if d0.x == 0 else 0.6, 2.2, 0.6 if d0.x == 0 else 1.6)
	cs.shape = sh
	cs.position.y = 1.1
	b.add_child(cs)
	_mesh_box(b, Vector3(0, 1.1, 0), sh.size, Color(0.35, 0.22, 0.12))
	for k in range(4):
		var bc := Color.from_hsv(randf(), 0.5, 0.55)
		_mesh_box(b, Vector3(0, 0.35 + k * 0.5, 0) - Vector3(d0.x, 0, d0.y) * 0.05, Vector3(sh.size.x * 0.9, 0.35, sh.size.z * 0.9), bc)
	world_root.add_child(b)
	barrels.append({"node": b, "pos": pos + Vector3(0, 0.8, 0), "explosive": false, "crate": true, "shelf": true})

func _spawn_mimic(c: Vector2i) -> void:
	var e: Dictionary = _spawn_enemy(_cc(c), "mimic" if Game.enemy_defs.has("mimic") else "spider")
	e["dormant"] = true
	e["wake_r"] = 0.0
	var spr: Sprite3D = e["spr"]
	spr.visible = true
	var ct := load("res://sprites/chest.png") as Texture2D if ResourceLoader.exists("res://sprites/chest.png") else null
	if ct != null:
		e["wake_tex"] = spr.texture
		e["wake_px"] = spr.pixel_size
		spr.texture = ct
		spr.pixel_size = 0.9 / float(ct.get_height())
	interacts.append({"kind": "chest", "pos": _cc(c) + Vector3(0, 0.5, 0), "node": e["node"], "quality": 2, "open": false, "mimic": e})

# ───── ЖИВЫЕ КОМНАТЫ: засады, арены ─────

func _update_rooms(delta: float) -> void:
	var pp := player.global_position
	for a: Dictionary in ambush_spots:
		if bool(a["done"]):
			continue
		var ap: Vector3 = a["pos"]
		if Vector2(pp.x - ap.x, pp.z - ap.z).length() > float(a["r"]) or absf(pp.y - 0.9 - ap.y) > 2.0:
			continue
		a["done"] = true
		match String(a["kind"]):
			"eggs":
				var n: Node3D = a["node"]
				if is_instance_valid(n):
					n.queue_free()
				_burst(ap + Vector3(0, 0.4, 0), Color(0.85, 0.85, 0.6), 18, 4.0)
				for k in range(3):
					var _se: Dictionary = _spawn_enemy(_scatter(ap), "spider")
					_se["aggro"] = true
				_say("Кладка лопнула!", 1.2)
	for wv: Dictionary in waves:
		_update_wave(wv, delta)

func _update_wave(wv: Dictionary, delta: float) -> void:
	var f: Dictionary = wv["feat"]
	var r: Rect2i = f["rect"]
	var pc := _cell_of(player.global_position)
	match String(wv["state"]):
		"idle":
			if r.grow(-1).has_point(pc):
				wv["state"] = "fight"
				wv["wave"] = 0
				wv["t"] = 0.5
				_arena_bars(wv, true)
				_say("Ловушка! Выходы закрыты — выстой три волны.", 2.5)
		"fight":
			# герой как-то оказался снаружи (упал, телепорт) — решётки открываются, арена закончена
			if not r.grow(1).has_point(pc):
				wv["state"] = "done"
				_arena_bars(wv, false)
				return
			wv["ft"] = float(wv.get("ft", 0.0)) + delta
			var alive := 0
			for e: Dictionary in enemies:
				if bool(e.get("arena", false)):
					var en: Node3D = e.get("node")
					# застрявший за решёткой, улетевший или провалившийся враг волну не держит
					if not is_instance_valid(en) or float(e.get("hp", 0.0)) <= 0.0 or not r.grow(1).has_point(_cell_of(en.global_position)) \
							or float(wv["ft"]) > CFG.arena_wave_time:
						e["arena"] = false
						continue
					alive += 1
			if alive > 0:
				return
			wv["t"] = float(wv["t"]) - delta
			if float(wv["t"]) > 0.0:
				return
			if int(wv["wave"]) >= 3:
				wv["state"] = "done"
				_arena_bars(wv, false)
				var cc := _free_cell_near(f["center"])
				_spawn_chest(cc, 2)
				_say("Арена пройдена! Награда в центре.", 2.5)
				return
			wv["wave"] = int(wv["wave"]) + 1
			wv["t"] = 1.2
			wv["ft"] = 0.0
			var mobs: Array = _mobs_at(f["center"])
			var n := 2 + int(wv["wave"]) + floor_level / 3
			for k in range(n):
				var c := _rand_cell_in(f)
				if c.x < 0 or c.distance_to(pc) < 3.0:
					continue
				var e2: Dictionary = _spawn_enemy(_cc(c), String(mobs[randi() % mobs.size()]))
				e2["aggro"] = true
				e2["arena"] = true
				e2["gold"] = 0
				_burst(_cc(c) + Vector3(0, 0.6, 0), theme["glow"], 12, 3.0)

func _arena_bars(wv: Dictionary, close: bool) -> void:
	var f: Dictionary = wv["feat"]
	if not close:
		for b in wv["bars"]:
			if is_instance_valid(b):
				(b as Node).queue_free()
		wv["bars"] = []
		return
	var r: Rect2i = f["rect"]
	var bars: Array = []
	for y in range(r.position.y - 1, r.end.y + 1):
		for x in range(r.position.x - 1, r.end.x + 1):
			var c := Vector2i(x, y)
			if r.has_point(c) or not _walk(c):
				continue
			var inside := false
			for d: Vector2i in N4:
				if r.has_point(c + d) and _walk(c + d):
					inside = true
			if not inside:
				continue
			var p := _cc(c)
			var b := _static_box(p + Vector3(0, 1.5, 0), Vector3(CELL, 3.0, CELL))
			for k in range(5):
				_mesh_box(b, Vector3(-0.8 + k * 0.4, 0, 0), Vector3(0.08, 3.0, 0.08), Color(0.3, 0.3, 0.33))
				_mesh_box(b, Vector3(0, 0, -0.8 + k * 0.4), Vector3(0.08, 3.0, 0.08), Color(0.3, 0.3, 0.33))
			bars.append(b)
	wv["bars"] = bars

# ───── СЮРПРИЗЫ В КОРИДОРАХ ─────

func _tunnel_surprises() -> void:
	var fixed := {}
	for f: Dictionary in feats:
		var r: Rect2i = f["rect"]
		for y in range(r.position.y - 1, r.end.y + 1):
			for x in range(r.position.x - 1, r.end.x + 1):
				fixed[Vector2i(x, y)] = true
	var cells: Array[Vector2i] = []
	for y in range(1, MAP_H - 1):
		for x in range(1, MAP_W - 1):
			var c := Vector2i(x, y)
			if _walk(c) and not fixed.has(c) and c.distance_to(start_cell) > 6.0 and not weak_floors.has(c) and pool_map[_idx(x, y)] == 0:
				cells.append(c)
	cells.shuffle()
	var n := int(float(cells.size()) / 18.0 * CFG.tunnel_trap_chance * 3.0)
	for k in range(mini(n, cells.size())):
		var c: Vector2i = cells[k]
		if _has_prop(c) or _barrel_near(c):
			continue
		var roll := randf()
		if roll < 0.25:
			_make_spikes(c)
		elif roll < 0.45:
			_make_plate(c)
		elif roll < 0.6 and _is_cave(c.x, c.y):
			_make_stalactite(c)
		elif roll < 0.72:
			_spawn_barrel(c, Vector3.ZERO, false, true)
		elif roll < 0.82:
			_web(c)
		elif roll < 0.9:
			var e: Dictionary = _spawn_enemy(_cc(c), String(_mobs_at(c)[randi() % _mobs_at(c).size()]))
			e["dormant"] = true
			e["sleeper"] = true
			e["wake_r"] = 3.5
		else:
			_spawn_barrel(c, Vector3.ZERO, randf() < 0.5)

# мост-настил над нижним залом: своя коллизия, под ним можно пройти. Враги по нему не ходят (летуны — могут).
func _build_deck(a: Vector2i, b: Vector2i, h: float) -> void:
	var pa := _cc(a)
	var pb := _cc(b)
	var horiz := a.y == b.y
	var along := (pb - pa)
	along.y = 0.0
	var length := along.length() + CELL + 1.0
	var mid := (pa + pb) * 0.5
	var root := StaticBody3D.new()
	root.position = Vector3(mid.x, h, mid.z)
	if not horiz:
		root.rotation.y = PI * 0.5
	world_root.add_child(root)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(length, 0.3, 1.6)
	cs.shape = bs
	cs.position = Vector3(0, -0.15, 0)
	root.add_child(cs)
	var wood := Color(0.45, 0.3, 0.17)
	var nplanks := int(length / 0.4)
	for k in range(nplanks):
		var x := -length * 0.5 + 0.2 + float(k) * 0.4
		_mesh_box(root, Vector3(x, -0.04, 0), Vector3(0.36, 0.08, 1.6), wood.darkened(float(k % 3) * 0.08))
	_mesh_box(root, Vector3(0, -0.2, 0.7), Vector3(length, 0.2, 0.15), wood.darkened(0.3))
	_mesh_box(root, Vector3(0, -0.2, -0.7), Vector3(length, 0.2, 0.15), wood.darkened(0.3))
	for side in [-0.75, 0.75]:
		_mesh_box(root, Vector3(0, 0.85, side), Vector3(length, 0.06, 0.06), wood.darkened(0.2))
		var x2 := -length * 0.5 + 0.3
		while x2 < length * 0.5:
			_mesh_box(root, Vector3(x2, 0.45, side), Vector3(0.08, 0.9, 0.08), wood.darkened(0.35))
			x2 += 1.6
	decks.append({"a": a, "b": b, "h": h, "node": root})
