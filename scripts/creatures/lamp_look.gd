class_name LampLook
extends RefCounted
## ФОНАРЬ НА ПАЛКЕ: облики и прыжок на одной ноге. Кубики собирает shape(), движение считает step() для CreatureLook.
## Прыгает как на пружинящей палке: приземлился, присел, качнулся через опору вперёд и оттолкнулся. Опора в это время стоит на месте, а не скользит.
## Голова с огнём качается сама по себе, маятником: у «С крючком» свободно висит, у остальных только кивает.

const STREET := 13      # уличный: чугунный столбик, гранёное стекло
const HOOK := 14        # с крючком: кривая ветка, фонарик висит и качается
const GLOBE := 15       # шар в цилиндре, с бабочкой и пружиной
const CROUCH := 0.3     # какую часть прыжка стоит на земле

## сложенная палка: доля своей длины. Висячему фонарику нужно место до земли
static func folded(f: int) -> float:
	return 0.6 if f == HOOK else 0.34

static func has(f: int) -> bool:
	return f >= STREET and f <= GLOBE

# состояние прыжка
var ph := 0.0               # 0…1: сначала на земле, потом в воздухе
var hop := false
var fold := 0.0             # 1 — палка сложена, как подзорная труба: сидит в машине, на птице, у костра
var bow := 0.0              # поклон, 1 → 0
var ran := 0.0              # сколько секунд уже прыгает
var sw := Vector2.ZERO      # куда качнуло голову: x — вперёд-назад, y — вбок
var sv := Vector2.ZERO
var last_v := 0.0
var foot := 0.0

# ───── КУБИКИ ─────

# столбик в два кубика, симметричный
static func _pole(d: Dictionary, y0: int, y1: int, r: int, v: int) -> void:
	for y in range(y0, y1):
		for z in range(-r, r):
			for x in range(-r, r):
				if r < 2 or not (x in [-r, r - 1] and z in [-r, r - 1]):
					d[Vector3i(x, y, z)] = v

static func _ring(d: Dictionary, y: int, r: float, v: int) -> void:
	for z in range(-12, 12):
		for x in range(-12, 12):
			if Vector2(x + 0.5, z + 0.5).length() <= r:
				d[Vector3i(x, y, z)] = v

# вежливое лицо на стекле: глаза, румянец и маленькая улыбка. y — низ глаз, z находит само
static func _smile(h: Dictionary, x: int, y: int, tall: int, cheek: int) -> void:
	CreatureLook._eyes(h, x, y, 2, tall)
	for sx: int in [-1, 1]:
		_paint(h, sx * cheek if sx > 0 else -cheek - 1, y - 1, 4)
		_paint(h, sx * (cheek + 1) if sx > 0 else -cheek - 2, y - 1, 4)
		_paint(h, 1 if sx > 0 else -2, y - 1, CreatureLook.EYE)
	for x1: int in [-1, 0]:
		_paint(h, x1, y - 2, CreatureLook.EYE)

static func _paint(h: Dictionary, x: int, y: int, v: int) -> void:
	for z in range(-14, 0):
		if h.has(Vector3i(x, y, z)):
			h[Vector3i(x, y, z)] = v
			return

# b — палка, h — голова с огнём; вернёт, где голова крепится
static func shape(form: int, b: Dictionary, h: Dictionary) -> Vector3i:
	var glow := CreatureLook.GLOW
	match form:
		STREET:
			# башмак: круглая чугунная опора с носком вперёд
			_ring(b, 0, 4.2, 5)
			_ring(b, 1, 4.2, 5)
			CreatureLook._b(b, 0, 1.2, -3.4, 2.8, 1.6, 2.8, 5)
			_ring(b, 2, 3.2, 5)
			_ring(b, 3, 2.3, 2)
			_pole(b, 3, 27, 1, 5)
			_pole(b, 4, 8, 2, 5)
			_ring(b, 8, 2.6, 2)
			_ring(b, 17, 2.3, 2)
			_pole(b, 24, 27, 2, 5)
			# перекладина для лесенки фонарщика — ручки
			for x in range(-7, 7):
				b[Vector3i(x, 22, 0)] = 5
				b[Vector3i(x, 22, -1)] = 5
			for sx: int in [-8, 6]:
				BirdLook._brick(b, Vector3i(sx, 21, -1), Vector3i(sx + 2, 24, 1), 2)
			# стекло: кверху шире, по углам чугунные рёбра
			for y in range(27, 41):
				var r := 4 + int((y - 27) * 0.28)
				for z in range(-r, r):
					for x in range(-r, r):
						var edge := (x == -r or x == r - 1) and (z == -r or z == r - 1)
						h[Vector3i(x, y, z)] = 5 if edge or y == 27 else glow
			for y in 2:
				BirdLook._brick(h, Vector3i(-9, 41 + y, -9), Vector3i(9, 42 + y, 9), 5 if y == 0 else 2)
			for i in 5:
				var r := 8 - i - i / 2
				BirdLook._brick(h, Vector3i(-r, 43 + i, -r), Vector3i(r, 44 + i, r), 5)
			_ring(h, 48, 2.3, 2)
			_ring(h, 49, 1.5, 2)
			_ring(h, 50, 1.5, 2)
			for sx: int in [-9, 8]:      # завитки по углам крыши
				for sz: int in [-9, 8]:
					h[Vector3i(sx, 43, sz)] = 2
					h[Vector3i(sx, 44, sz)] = 2
			_smile(h, 2, 34, 4, 4)
			return Vector3i(0, 27, 0)
		HOOK:
			# корешок вместо башмака
			_ring(b, 0, 2.6, 6)
			_ring(b, 1, 2.2, 6)
			for a: float in [-1.57, 0.6, 2.5]:
				for i in 4:
					CreatureLook._b(b, cos(a) * (1.6 + i), 1.0 - i * 0.15, sin(a) * (1.6 + i), 1.2, 1.0, 1.2, 6)
			# ветка: чуть кривая, наверху загибается вперёд крючком
			var was := Vector3.ZERO
			for i in 81:
				var t := i / 80.0
				var y := minf(t / 0.68, 1.0) * 41.0
				var p := Vector3(sin(y * 0.16) * 0.9, y, cos(y * 0.13) * 0.8 + 3.2 * smoothstep(8.0, 40.0, y))
				if t > 0.68:
					var a := (t - 0.68) / 0.32 * 3.5
					p = was + Vector3(0, sin(a) * 6.0, -6.0 + cos(a) * 6.0)
				else:
					was = p
				var r := lerpf(1.7, 1.1, t)
				CreatureLook._b(b, p.x, p.y, p.z, r, r, r, 1)
			for c: Vector3i in b.keys():
				if b[c] == 1 and posmod(c.y + c.x * 2, 7) == 0:
					b[c] = 2
			# сучок с двумя листиками и ленточка
			for i in 4:
				CreatureLook._b(b, 1.2 + i, 24 + i * 0.7, 2.6, 0.8, 0.8, 0.8, 1)
			for q: Array in [[6.6, 28.4, 2.2], [5.6, 25.4, 3.4]]:
				CreatureLook._b(b, q[0], q[1], q[2], 2.2, 1.0, 1.4, 3)
			_ring_at(b, Vector3(0.4, 33, 4.6), 2.4, 4)
			_ring_at(b, Vector3(0.4, 34, 4.6), 2.4, 4)
			BirdLook._brick(b, Vector3i(-2, 28, 6), Vector3i(0, 33, 7), 4)
			# фонарик на кольце: круглые бока, крышка-колпачок
			var z := -8
			var y0 := 20
			for y in range(y0 + 14, y0 + 18):      # дужка
				for x: int in [-3, 2]:
					h[Vector3i(x, y, z)] = 5
			for x in range(-3, 3):
				h[Vector3i(x, y0 + 18, z)] = 5
			for i in 3:
				h[Vector3i(-1, y0 + 19 + i, z)] = 5
				h[Vector3i(0, y0 + 19 + i, z)] = 5
			for y in range(y0, y0 + 15):
				var k := y - y0
				var r := 6.4 if k in [0, 11] else (5.2 if k == 1 else (6.2 - maxf(0.0, k - 11.0) * 1.2 if k > 11 else 4.8 + 1.4 * sin((k - 1) / 10.0 * PI)))
				for zz in range(-8, 8):
					for x in range(-8, 8):
						if Vector2(x + 0.5, zz + 0.5).length() <= r:
							h[Vector3i(x, y, z + zz)] = 5 if k < 2 or k > 10 else glow
			for q: Vector2i in [Vector2i(-6, -4), Vector2i(5, -4), Vector2i(-6, 3), Vector2i(5, 3)]:      # прутья
				BirdLook._brick(h, Vector3i(q.x, y0, z + q.y), Vector3i(q.x + 1, y0 + 12, z + q.y + 1), 5)
			_smile_at(h, z, y0 + 5)
			return Vector3i(0, y0 + 21, z)
		_:
			# пружина
			_ring(b, 0, 3.8, 5)
			_ring(b, 1, 3.4, 5)
			for i in 100:
				var a := i / 100.0 * TAU * 3.5
				CreatureLook._b(b, cos(a) * 2.6, 2.4 + i * 0.085, sin(a) * 2.6, 0.9, 0.7, 0.9, 2)
			_ring(b, 11, 3.4, 5)
			_ring(b, 12, 2.6, 5)
			_pole(b, 12, 29, 1, 5)
			_ring(b, 27, 2.6, 2)
			# бабочка
			for sx: int in [-1, 1]:
				for i in 4:
					BirdLook._brick(b, Vector3i(1 + i if sx > 0 else -2 - i, 24 - i / 2, -3), Vector3i(2 + i if sx > 0 else -1 - i, 26 + (i + 1) / 2, -1), 4)
			BirdLook._brick(b, Vector3i(-1, 24, -4), Vector3i(1, 26, -1), 3)
			# шар из молочного стекла
			_ring(h, 29, 4.2, 2)
			CreatureLook._b(h, 0, 36.5, 0, 7.6, 7.2, 7.6, glow)
			_ring(h, 30, 4.4, 5)
			# цилиндр
			_ring(h, 43, 7.8, 5)
			for y in range(44, 51):
				_ring(h, y, 4.8, 4 if y < 46 else 5)
			_ring(h, 51, 5.2, 5)
			_smile(h, 2, 35, 4, 4)
			return Vector3i(0, 29, 0)

static func _ring_at(d: Dictionary, c: Vector3, r: float, v: int) -> void:
	for z in range(-4, 5):
		for x in range(-4, 5):
			if Vector2(x + 0.5, z + 0.5).length() <= r:
				d[Vector3i(int(floor(c.x)) + x, int(c.y), int(floor(c.z)) + z)] = v

static func _smile_at(h: Dictionary, z: int, y: int) -> void:
	var tmp := {}
	for c: Vector3i in h:
		tmp[c - Vector3i(0, 0, z)] = h[c]
	_smile(tmp, 2, y, 4, 4)
	for c: Vector3i in tmp:
		h[c + Vector3i(0, 0, z)] = tmp[c]

# ───── ДВИЖЕНИЕ ─────

## вернёт позу тела: y — высота, off — где опора относительно середины (вперёд — плюс), tilt — наклон, s — сжатие
func step(lk: CreatureLook, delta: float, v: float) -> Dictionary:
	fold = move_toward(fold, 0.0, delta * 3.5)
	bow = maxf(0.0, bow - delta / 1.3)
	var go := v > 0.25 or lk.cheer > 0.0
	if go and not hop:
		hop = true
		ph = 0.0
	if hop:
		var was := ph
		ph += delta * lerpf(1.75, 2.9, clampf(v / 9.0, 0.0, 1.0))
		ran += delta
		if was < CROUCH and ph >= CROUCH:
			sv.x += 1.0
		if ph >= 1.0:      # приземлился
			ph -= 1.0
			sv += Vector2(-2.4 - 0.15 * minf(v, 8.0), randf_range(-1.8, 1.8))
			if not go:
				hop = false
				ph = 0.0
				if ran > 2.5:      # пришли — поклонился
					bow = 1.0
				ran = 0.0
	var out := {"y": 0.0, "off": 0.0, "tilt": 0.0, "s": 1.0}
	var reach := clampf(v * CROUCH / lerpf(1.75, 2.9, clampf(v / 9.0, 0.0, 1.0)), 0.0, 0.8) * 0.5
	foot = lerpf(foot, reach, minf(1.0, delta * 6.0))
	if hop and ph < CROUCH:
		var q := ph / CROUCH
		out["s"] = 1.0 - 0.15 * sin(q * PI)
		out["off"] = lerpf(foot, -foot, q)
	elif hop:
		var q := (ph - CROUCH) / (1.0 - CROUCH)
		out["y"] = 4.0 * q * (1.0 - q) * (0.34 + 0.045 * minf(v, 9.0)) * sqrt(maxf(0.4, lk._size()))
		out["s"] = 1.0 + 0.05 * sin(q * PI)
		out["off"] = lerpf(-foot, foot, smoothstep(0.0, 1.0, q))
	# опора позади — наклонён вперёд, впереди — откинут
	out["tilt"] = clampf(float(out["off"]) / maxf(0.6, lk.top) * 1.1, -0.35, 0.35) - 0.5 * sin(bow * PI) - 0.16 * lk.eat + sin(lk._t * 1.1) * 0.02
	swing(lk, delta, float(out["tilt"]), v)
	return out

## голова-маятник. tilt — наклон палки: висячая остаётся отвесной
func swing(lk: CreatureLook, delta: float, tilt: float, v: float) -> void:
	var free := lk.def.form == HOOK
	var push := clampf((v - last_v) / maxf(delta, 0.004), -14.0, 14.0)
	last_v = v
	var k := 24.0 if free else 90.0
	var to := Vector2(-tilt if free else -0.3 * tilt, 0.0)
	var amp := 1.0 if free else 0.35
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 0.016)
		left -= dt
		sv += ((to - sw) * k - sv * (1.5 if free else 7.0) + Vector2(push * 0.5 + sin(lk._t * 1.3) * 1.1, cos(lk._t * 0.9) * 1.3) * amp) * dt
		sw += sv * dt
	if sw.length() > 1.0:
		sw = sw.limit_length(1.0)
		sv *= 0.5
