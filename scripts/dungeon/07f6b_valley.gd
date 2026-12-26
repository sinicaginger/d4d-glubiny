extends "res://scripts/dungeon/07f6_fable.gd"
# ГЛУБИНЫ · НАДМИР · ДОЛИНА У СТАРТА: герой просыпается на дне широкой мягкой чаши, земля вокруг поднимается, и на склонах
# и гребнях видно, куда идти. Или наоборот: на возвышении, и видно вдаль. Настройки — config/world.tres → «Начало игры» (start_view).
# Решается, когда мир создаётся (Game.new_world), поэтому в старых мирах земля прежняя. Своё зерно, не gen_rng.

const VAL_FLOOR := 26.0      # ровное дно, м от середины. Все расстояния — для мира в 2 км, в меньшем мире кратер меньше целиком
const VAL_BEND := 112.0      # здесь склон набирает полную крутизну и дальше ровный, как стена с полями
const VAL_RIM := 385.0       # гребень
const VAL_BACK := Vector2(430.0, 850.0)   # за гребнем земля плавно сходит к обычной
const VAL_OPEN := Vector2(400.0, 520.0)   # до сих пор земля целиком своя, дальше — всё больше обычная
const HIGH_SIDE := Vector2(18.0, 200.0)   # возвышение: где начинается и кончается спуск
const HIGH_UP := 0.22        # и на сколько оно ниже гребней кратера
const VAL_SIGHT := 0.8       # на сколько радиан от взгляда героя ещё хорошо видно

var _val_wood: FastNoiseLite

func _valley_pick(look: Callable) -> void:
	var wd := _wdef()
	if wd.start_view_now <= 0 or hill_r > 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("valley") + int(surf_loc.get("seed", 1))
	var s := wd.start_view_wide * clampf(float(MAP_W) / 1024.0, 0.35, 1.0)
	var vc := Vector2(village_cell)
	var band := (_coast_band() / CELL if _coast_on() else 8.0) + 6.0
	var bs := -INF
	var by := 0.0
	for t in 48:
		var c := vc + Vector2.from_angle(TAU * (float(t) + rng.randf()) / 48.0) * _valley_home_far() / CELL
		var edge := minf(minf(c.x, c.y), minf(MAP_W - c.x, MAP_H - c.y)) - band
		var l: Vector3 = look.call(c, minf(110.0, 330.0 * s) / CELL)
		var far: Vector3 = look.call(c, 380.0 * s / CELL)
		var sc := l.x * 2.0 - l.y + far.x * 2.0 + minf(edge * CELL / (600.0 * s), 1.0) * 3.0 + rng.randf() * 0.2
		if sc > bs:
			bs = sc
			valley = Vector3(roundf(c.x), roundf(c.y), s)
			by = l.z
	glades.append(Vector3(valley.x, valley.y, minf(110.0, 330.0 * s) / CELL))   # всегда первая, как большое поле
	_glade_y.append(maxf(by, wd.water_level + 3.0))

func _valley_near(c: Vector2, r: float) -> bool:
	return valley.z > 0.0 and (c.distance_to(Vector2(valley.x, valley.y)) - r) * CELL < 470.0 * valley.z

# сколько от героя до деревни, м: в маленьком мире ближе
func _valley_home_far() -> float:
	return _wdef().start_view_home * lerpf(clampf(float(MAP_W) / 1024.0, 0.35, 1.0), 1.0, 0.4)

# где на склоне стоит замок: чуть в стороне от деревни и выше неё. INF — в этом мире кратера нет или он мал
func _valley_keep() -> Vector2:
	if valley.z < 0.7 or _wdef().start_view_now != 1:
		return Vector2.INF
	var c := Vector2(valley.x, valley.y)
	var side := 1.0 if absi(hash([int(surf_loc.get("seed", 1)), "замок"])) % 2 == 0 else -1.0
	return (c + (Vector2(village_cell) - c).normalized().rotated(0.36 * side) * 268.0 * valley.z / CELL).round()

# своя высота земли в d (м, для мира в 2 км) от середины; swell — крупные складки, −1..1; k — какая сторона, −1..1: гребень не ровный, как край миски
static func _valley_lift(high: bool, up: float, d: float, swell: float, k: float) -> float:
	if high:
		return up * HIGH_UP * (1.0 - smoothstep(HIGH_SIDE.x, HIGH_SIDE.y, d)) + swell * 5.0 * smoothstep(60.0, 170.0, d)
	# дно, плавный изгиб, ровный склон и скруглённый гребень
	var bend := VAL_BEND - VAL_FLOOR
	var t := clampf(d - VAL_FLOOR, 0.0, bend)
	var h := t * t / (2.0 * bend) + maxf(minf(d, VAL_RIM) - VAL_BEND, 0.0)
	var tail := clampf((d - VAL_RIM + 45.0) / 45.0, 0.0, 1.0)
	h -= tail * tail * 22.0 if d <= VAL_RIM else 22.0
	return up * (1.0 + 0.12 * k) * h / (bend * 0.5 + VAL_RIM - VAL_BEND - 22.0) + swell * up * 0.05 * smoothstep(60.0, 150.0, d)

func _valley_shape(rock: PackedFloat32Array) -> PackedFloat32Array:
	if valley.z <= 0.0:
		return super(rock)
	var wd := _wdef()
	var sd := hash("valley shape") + int(surf_loc.get("seed", 1))
	var swell := _fable_noise(sd, 1.0 / 120.0, 2)
	var turn := _fable_noise(sd + 1, 1.0 / 150.0, 1)
	var roll := _fable_noise(sd + 2, 1.0 / 40.0, 2)
	var c := Vector2(valley.x, valley.y)
	var s := valley.z
	var y0 := _glade_y[0]
	var up := wd.start_view_high * s / wd.start_view_wide
	var high := wd.start_view_now == 2
	var vm := (Vector2(village_cell) - c) * CELL
	# деревня стоит на ровной площадке на склоне
	valley_home = y0 + _valley_lift(high, up, vm.length() / s, swell.get_noise_2d(vm.x, vm.y), 0.0)
	var pads: Array = [[vm, float(wd.village_radius) * CELL + 8.0, valley_home]]
	var kp := _valley_keep()
	if kp != Vector2.INF:   # и замок на склоне, чтобы его сразу было видно
		var km := (kp - c) * CELL
		pads.append([km, 44.0, y0 + _valley_lift(high, up, km.length() / s, swell.get_noise_2d(km.x, km.y), 0.0)])
	var far := (VAL_BACK.y if not high else VAL_OPEN.y) * s / CELL
	for y in range(maxi(0, int(c.y - far)), mini(MAP_H, int(c.y + far) + 1)):
		if y % 32 == 0:
			Loading.tick()
		for x in range(maxi(0, int(c.x - far)), mini(MAP_W, int(c.x + far) + 1)):
			var p := (Vector2(x, y) - c) * CELL
			var d := p.length() / s
			var i := y * MAP_W + x
			var land := 1.0 if coast_s.is_empty() else smoothstep(0.0, 1.0, (coast_s[i] - wd.beach_width * _coast_k) / (wd.beach_blend * _coast_k))
			if land <= 0.0 or d > VAL_BACK.y:
				continue
			# гребни пониже там, где деревня: за ней видно дальше
			var side := turn.get_noise_2dv(p.normalized() * 130.0) * 1.6
			side = lerpf(side, 0.0, smoothstep(90.0, 30.0, p.distance_to(vm)))
			var lift := _valley_lift(high, up, d, swell.get_noise_2d(p.x, p.y), clampf(side, -1.0, 1.0))
			var own := (1.0 - smoothstep(VAL_OPEN.x, VAL_OPEN.y, d)) * land
			var y1 := y0 + lift + roll.get_noise_2d(p.x, p.y) * 0.7
			for q: Array in pads:   # ровная площадка врезана в склон и сходится с ним не круче самого склона
				var far_q := p.distance_to(q[0])
				var a: float = q[1]
				if far_q < a * 5.0:
					y1 = lerpf(q[2], y1, 1.0 - a / maxf(far_q, a) * (1.0 - smoothstep(a * 2.0, a * 5.0, far_q)))
			var old := floor_h[i]
			if not high:
				old += lift * (1.0 - smoothstep(VAL_BACK.x, VAL_BACK.y, d)) * land
			floor_h[i] = lerpf(old, y1, own)
			rock[i] = 0.0 if own > 0.25 else rock[i] * (1.0 - own)
			glade_k[i] = maxi(glade_k[i], int(255.0 * land * (1.0 - smoothstep(330.0, 420.0, d))))
	return rock

# герой — посреди дна, лицом так, чтобы сразу видеть деревню, а рядом с ней — как можно больше того, что манит вдали
func _valley_start() -> Vector2i:
	var best := Vector2i(-1, -1)
	var bs := INF
	var c := Vector2i(int(valley.x), int(valley.y))
	for dy in range(-9, 10):
		for dx in range(-9, 10):
			var q := c + Vector2i(dx, dy)
			var s := Vector2(dx, dy).length()
			if s < bs and _inb(q.x, q.y) and _reach(q) and _surf_free3(q, 0.8):
				bs = s
				best = q
	if best.x < 0:
		return best
	var at := Vector2(best)
	var home := (Vector2(village_cell) - at).normalized()
	var far: Array = []      # [куда, сколько стоит увидеть]
	var heart: Vector2i = get("final_cell")
	if heart.x >= 0:
		far.append([(Vector2(heart) - at).normalized(), 1.0])
	var sands := _valley_sands(at)
	if sands != Vector2.ZERO:
		far.append([sands, 0.8])
	var bd := -INF
	for k in range(-10, 11):
		var v := home.rotated(float(k) * 0.06)      # деревня — не дальше 0,6 рад от середины взгляда
		var s := -absf(float(k)) * 0.012
		for f: Array in far:
			s += float(f[1]) * (1.0 - smoothstep(VAL_SIGHT * 0.75, VAL_SIGHT * 1.15, absf(v.angle_to(f[0]))))
		s += _wild_sight(best, v.angle()) / 60.0 * 0.2
		if s > bd:
			bd = s
			wild_dir = v
	_wild_clear(best)
	return best

# в какой стороне ближайшие пески: над ними висит город-мираж
func _valley_sands(at: Vector2) -> Vector2:
	var bi := _surf_biomes().find_custom(func(b: SurfaceBiomeDef) -> bool: return b.id == "desert")
	if bi < 0:
		return Vector2.ZERO
	var best := Vector2.ZERO
	var bd := INF
	for y in range(8, MAP_H, 16):
		for x in range(8, MAP_W, 16):
			var d := at.distance_to(Vector2(x, y))
			if d < bd and surf_bmap[y * MAP_W + x] == bi:
				bd = d
				best = (Vector2(x, y) - at) / d
	return best

# насколько хорошо это место видно герою, когда он встаёт: 0..1. По нему выбирается замок (12n8_castles.gd)
func _valley_sight(at: Vector2i) -> float:
	if valley.z <= 0.0 or wild_cell.x < 0:
		return 0.0
	var v := Vector2(at - wild_cell)
	var d := v.length() * CELL
	return (1.0 - smoothstep(VAL_SIGHT * 0.7, VAL_SIGHT, absf(v.angle_to(wild_dir)))) * (1.0 - smoothstep(330.0 * valley.z, 420.0 * valley.z, d))

# ───── ПРОСТОР ─────
# На дне деревьев и камней нет совсем, на склонах — редкие одиночки, а между героем и деревней ничего не заслоняет вид

func _valley_empty(c: Vector2i, left: float) -> bool:
	var v := Vector2(c.x - valley.x, c.y - valley.y)
	var m := v.length() * CELL
	var d := m / valley.z
	if d > 440.0:
		return false
	if m < 75.0:
		return true
	var home := Vector2(village_cell.x - valley.x, village_cell.y - valley.y)
	if absf(v.angle_to(home)) < 0.25 and m < home.length() * CELL + 40.0:
		return true
	# рощи: пятнами, между ними чистые поля
	if _val_wood == null:
		_val_wood = _fable_noise(hash("valley woods"), 1.0 / 85.0, 2)
	var wood := smoothstep(0.12, 0.3, _val_wood.get_noise_2d(float(c.x) * CELL, float(c.y) * CELL))
	return float(absi(hash([c, "простор"])) % 1000) * 0.001 > lerpf(maxf(left * 0.12, wood), 1.0, smoothstep(400.0, 440.0, d))

# ───── ВОЗДУХ ─────
# В кратере видно от края до края: обычная дымка съела бы дальний склон

func _valley_air(e: Environment) -> void:
	if valley.z <= 0.0 or _wdef().start_view_now != 1 or cam == null:
		return
	var at := Vector2(cam.global_position.x, cam.global_position.z) / CELL
	var k := 1.0 - smoothstep(VAL_RIM, VAL_RIM + 120.0, at.distance_to(Vector2(valley.x, valley.y)) * CELL / valley.z)
	if k <= 0.0:
		return
	_fog_own = e.fog_depth_end
	e.fog_depth_end = lerpf(e.fog_depth_end, maxf(e.fog_depth_end, 1000.0 * valley.z), k)
	e.fog_depth_curve = lerpf(e.fog_depth_curve, 1.7, k)

# ───── ПОЛЯ ─────
# Лоскуты полей на склонах: по ним издалека читается, какой кратер большой. Одна картинка 256×256 на весь кратер, её читает шейдер земли
# и травинок (meadow в ground_common.gdshaderinc): rgb — цвет поля, a — насколько он виден.

const FIELD_PX := 256
const FIELD_CELL := 62.0     # сторона поля в среднем, м

func _valley_fields() -> void:
	var wd := _wdef()
	var on := valley.z > 0.0 and wd.start_view_now == 1 and wd.start_view_fields > 0.0 and not wd.start_view_colors.is_empty()
	var side := 2.0 * VAL_RIM * 1.15 * maxf(valley.z, 0.1)
	var mid := Vector2(valley.x, valley.y) * CELL
	_sg_both("fields", Vector4(mid.x - side * 0.5, mid.y - side * 0.5, side, wd.start_view_fields if on else 0.0))
	if not on:
		return
	var cols := wd.start_view_colors
	var sd := int(surf_loc.get("seed", 1))
	var bend := _fable_noise(sd + 77, 1.0 / 60.0, 2)
	var s := valley.z
	var data := _join_b(_par(FIELD_PX, func(y0: int, y1: int) -> PackedByteArray:
		var o := PackedByteArray()
		for y in range(y0, y1):
			for x in FIELD_PX:
				var v := (Vector2(x, y) + Vector2.ONE * 0.5) / float(FIELD_PX) * side - Vector2.ONE * side * 0.5
				var d := v.length() / s
				# поля вытянуты вдоль склона: по кругу шире, чем вверх
				var p := v + Vector2(bend.get_noise_2d(v.x, v.y), bend.get_noise_2d(v.x + 500.0, v.y)) * 26.0
				var c := (p / FIELD_CELL).floor()
				var a := INF
				var b := INF
				var who := 0
				for k in 9:
					var q := c + Vector2(k % 3 - 1, k / 3 - 1)
					var h := absi(hash(Vector3i(int(q.x), int(q.y), sd)))
					var w := (q + Vector2(0.2 + 0.6 * float(h % 97) / 97.0, 0.2 + 0.6 * float(h / 97 % 89) / 89.0)) * FIELD_CELL
					var e := p.distance_to(w)
					if e < a:
						b = a
						a = e
						who = h / 8633
					elif e < b:
						b = e
				var col: Color = cols[who % cols.size()]
				var k := smoothstep(1.0, 5.0, b - a) * smoothstep(52.0, 80.0, d) * (1.0 - smoothstep(VAL_RIM - 30.0, VAL_RIM + 20.0, d)) * col.a
				o.append_array([col.r8, col.g8, col.b8, int(k * 255.0)])
		return o))
	_sg_both("field_map", ImageTexture.create_from_image(Image.create_from_data(FIELD_PX, FIELD_PX, false, Image.FORMAT_RGBA8, data)))

func _sg_both(_key: String, _v: Variant) -> void:
	pass       # → 07g_smooth_ground.gd

# облака и снег — выше гребней
func _valley_over() -> float:
	return _glade_y[0] + _wdef().start_view_high * valley.z / _wdef().start_view_wide * 1.17 if valley.z > 0.0 and _wdef().start_view_now == 1 else -INF

func _valley_tidy(c: Vector2i) -> bool:
	return _valley_empty(c, 0.12)

func _fable_bare(c: Vector2i) -> bool:
	return valley.z > 0.0 and _valley_empty(c, 0.35) or super(c)
