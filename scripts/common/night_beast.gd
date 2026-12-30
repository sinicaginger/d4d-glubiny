class_name NightBeast
extends RefCounted
## НОЧНЫЕ ТВАРИ из кубиков: приходят вместо дневных мобов, когда мир становится страшным. Чёрные плети, бледные маски, светящиеся споры.
## (0,0,0) — земля под ней, смотрит по −Z. Краски — PAL, светятся GLOW и SPORE.

const VINE := 1
const DEEP := 2
const PALE := 3
const MASK := 4
const HOLE := 5
const TOOTH := 6
const GLOW := 7
const SUCK := 8
const PUPIL := 9
const CAP := 10
const WHITE := 11
const PAL := [Color.BLACK, Color(0.17, 0.14, 0.27), Color(0.09, 0.07, 0.15), Color(0.42, 0.38, 0.56), Color(0.9, 0.87, 0.8), Color(0.03, 0.02, 0.05),
	Color(0.93, 0.9, 0.8), Color(1.0, 0.2, 0.16, 0.5), Color(0.5, 0.33, 0.58), Color(0.03, 0.02, 0.05), Color(0.3, 0.12, 0.3), Color(0.86, 0.86, 0.9)]
const S := 0.05
# вид → [галочка в NightTurnDef, рост в игре, м, середина тела в кубиках, где не гнётся, в кубиках, имя]
const KINDS := [["lash", 2.3, 24, 9, "Плеть"], ["longarm", 2.9, 38, 10, "Долгорук"], ["gazer", 2.2, 34, 10, "Гляделка"], ["spore", 2.0, 24, 15, "Споровик"], ["masked", 1.7, 16, 10, "Масочник"], ["gulp", 2.1, 26, 12, "Глот"]]
const FAR := [2, 3, 0]      # кто приходит вместо тех, кто бьёт издалека

## кого поставить вместо моба: из разрешённых галочками. -1 — некого
static func pick(ai: String, d: NightTurnDef) -> int:
	var all: Array = range(KINDS.size()).filter(func(i: int) -> bool: return d.get(KINDS[i][0]))
	var far := all.filter(func(i: int) -> bool: return i in FAR)
	if ai in ["ranged", "caster"] and not far.is_empty():
		all = far
	return -1 if all.is_empty() else all.pick_random()

## набор для NightLook (в стороннем потоке)
static func kit(kind: int) -> Dictionary:
	var d := make(kind)
	var m := BirdLook._mesh(d, Vector3i.ZERO, PAL, S)
	var top := m.get_aabb().end.y
	return {"mesh": m, "tall": KINDS[kind][1], "scale": float(KINDS[kind][1]) / top, "mid": float(KINDS[kind][2]) * S, "core": float(KINDS[kind][3]) * S}

static func _b(d: Dictionary, p: Vector3, r: Vector3, v: int) -> void:
	BirdLook._ball(d, p, r, v)

## щупальце: плавная кривая через точки, r0 → r1; светлое брюшко с присосками снизу
static func arm(d: Dictionary, pts: Array, r0: float, r1: float, v := VINE, suck := true, tip := -1) -> void:
	var n := (pts.size() - 1) * 10
	for i in n + 1:
		var t := float(i) / 10.0
		var k := mini(int(t), pts.size() - 2)
		var f := t - float(k)
		var c: Vector3 = (pts[k] as Vector3).cubic_interpolate(pts[k + 1], pts[maxi(0, k - 1)], pts[mini(pts.size() - 1, k + 2)], f)
		var q := maxf(0.75, lerpf(r0, r1, pow(float(i) / n, 0.8)))
		_b(d, c, Vector3.ONE * q, tip if tip > 0 and i > n * 0.86 else (DEEP if i % 6 == 0 else v))
		if suck and i % 6 == 3 and q > 1.1:
			_b(d, c + Vector3(0, -q * 0.55, -q * 0.55), Vector3.ONE * maxf(0.8, q * 0.5), SUCK)
		if q < 1.0:
			d[Vector3i(c.floor())] = tip if tip > 0 and i > n * 0.86 else v

static func _dot(d: Dictionary, x: int, y: int, v: int, out := 0) -> void:
	var z := NightFriend._z(d, x, y)
	if z < 99:
		d[Vector3i(x, y, z - out)] = v

# лицо строчками: половина справа, вторая — зеркало
static func face(d: Dictionary, rows: Array, top: int, ink: Dictionary) -> void:
	for j in rows.size():
		for i in (rows[j] as String).length():
			if ink.has(rows[j][i]):
				_dot(d, i, top - j, ink[rows[j][i]])
				_dot(d, -i - 1, top - j, ink[rows[j][i]])

static func make(kind: int) -> Dictionary:
	var d := {}
	match kind:
		0:   # ПЛЕТЬ: куст щупалец из земли, в середине — пасть-цветок
			for i in 9:       # разрытая земля и корни
				var a := TAU * i / 9.0
				_b(d, Vector3(cos(a) * 7, 0.6, sin(a) * 7), Vector3(3.4, 1.6 + (i % 3) * 0.8, 3.4), DEEP)
				arm(d, [Vector3(cos(a) * 6, 1, sin(a) * 6), Vector3(cos(a) * 13, 1.6, sin(a) * 13), Vector3(cos(a + 0.25) * 18, 0.4, sin(a + 0.25) * 18)], 1.8, 0.75, DEEP, false)
			for i in 6:       # плети по бокам и сзади: спереди видно пасть
				var a := -0.35 + (PI + 0.7) * i / 5.0
				var u := Vector3(cos(a), 0, sin(a))
				var s := Vector3(-u.z, 0, u.x) * (1.0 if i < 3 else -1.0)
				var h := 34.0 + 8.0 * sin(i * 2.4)
				arm(d, [u * 4, u * 11 + Vector3(0, h * 0.3, 0), u * 10 + s * 3 + Vector3(0, h * 0.7, 0), u * 15 + s * 5 + Vector3(0, h, 0), u * 22 + s * 2 + Vector3(0, h * 0.95, 0), u * 23 - s * 2 + Vector3(0, h * 0.74, 0), u * 18 - s * 2 + Vector3(0, h * 0.72, 0)], 3.4, 0.9, VINE, true, SUCK)
			arm(d, [Vector3(0, 0, 0), Vector3(0, 9, 4), Vector3(0, 19, 3), Vector3(0, 24, -3)], 4.4, 4.2, VINE, false)
			var c := Vector3(0, 24, -6)
			for i in 6:
				var a := TAU * i / 6.0 + PI / 6.0
				var u := Vector3(cos(a), sin(a), 0)
				for q in 9:
					var k := 3.4 * sin(PI * (0.25 + 0.75 * q / 9.0))
					_b(d, c + u * (2.5 + q * 1.3) + Vector3(0, 0, -q * 0.7), Vector3(k, k, 1.1), VINE)
					_b(d, c + u * (2.5 + q * 1.3) + Vector3(0, 0, -q * 0.7 - 1.0), Vector3(k * 0.7, k * 0.7, 0.9), SUCK)
				for q in 3:
					NightFriend.spike(d, c + u * (4.0 + q * 2.8) + Vector3(0, 0, -2.6 - q * 1.4), c + u * (2.0 + q * 2.8) + Vector3(0, 0, -6.0 - q * 1.4), 1.0, TOOTH)
			_b(d, c + Vector3(0, 0, -1.4), Vector3(3, 3, 1.6), GLOW)
		1:   # ДОЛГОРУК: высокий, из плетей, на бледной маске три глаза, вместо рук длинные щупальца
			for i in 5:
				var a := TAU * i / 5.0 + 0.6
				arm(d, [Vector3(0, 18, 0), Vector3(cos(a) * 3, 10, sin(a) * 3), Vector3(cos(a) * 5, 3, sin(a) * 5), Vector3(cos(a) * 11, 0.8, sin(a) * 11)], 2.8, 1.0, VINE, false)
			for i in 14:
				var t := i / 13.0
				_b(d, Vector3(0, 17 + t * 24, sin(t * 3.0) * 1.6), Vector3(3.6 + sin(t * PI) * 2.2, 2, 3.0 + sin(t * PI) * 1.2), VINE if i % 3 else DEEP)
			_b(d, Vector3(0, 41, 0), Vector3(7.5, 3, 3.6), VINE)
			_b(d, Vector3(0, 48, -1.5), Vector3(5.6, 7, 5), DEEP)
			_b(d, Vector3(0, 48, -4.6), Vector3(4.8, 6.4, 2.6), MASK)
			face(d, ["#...", "#...", "o#..", "##..", "..##", ".#o#", ".##.", "....", "#...", "#T..", "##..", "#T..", "#..."], 54, {"#": HOLE, "o": GLOW, "T": TOOTH})
			for sx: int in [-1, 1]:
				arm(d, [Vector3(sx * 7, 41, 0), Vector3(sx * 12, 33, 1), Vector3(sx * 11, 22, -3), Vector3(sx * 15, 12, -6), Vector3(sx * 12, 5, -11), Vector3(sx * 9, 8, -13)], 2.4, 0.9, VINE, true, SUCK)
				arm(d, [Vector3(sx * 5, 40, 2), Vector3(sx * 12, 44, 6), Vector3(sx * 16, 52, 5), Vector3(sx * 21, 53, 1)], 1.8, 0.8, VINE, false)
			for i in 6:
				var x := -5.0 + i * 2.0
				arm(d, [Vector3(x * 0.6, 53, 1), Vector3(x * 1.2, 58 + (i % 3) * 2, 3), Vector3(x * 2.0, 57 + (i % 2) * 5, 7)], 1.5, 0.75, DEEP, false)
		2:   # ГЛЯДЕЛКА: летучий глаз, снизу бахрома щупалец
			_b(d, Vector3(0, 34, 0), Vector3(10.5, 10, 10), VINE)
			_b(d, Vector3(0, 34, -2.6), Vector3(8.6, 7.6, 8.4), WHITE)
			for y in range(-6, 7):
				for x in range(-6, 6):
					var r := Vector2(x + 0.5, y).length()
					if r < 5.4:
						_dot(d, x, 34 + y, PUPIL if absf(x + 0.5) < 1.2 and absi(y) < 5 else (GLOW if r < 4.6 else HOLE))
			for i in 9:       # веко с зубами-ресницами
				var x := -8.0 + i * 2.0
				var y := 34.0 + sqrt(maxf(0.0, 72.0 - x * x)) * 0.95
				NightFriend.spike(d, Vector3(x, y, -5), Vector3(x * 1.25, y + 5.0, -9), 1.4, TOOTH if i % 2 == 0 else DEEP)
			for i in 7:
				var a := TAU * i / 7.0 - PI / 2.0 + 0.22
				var u := Vector3(cos(a), 0, sin(a)) * 5.0
				var s := Vector3(-u.z, 0, u.x) * 0.55
				var low := 4.0 + 7.0 * absf(sin(i * 1.9))
				arm(d, [u + Vector3(0, 27, 0), u * 1.7 + s + Vector3(0, 20, 0), u * 1.5 - s + Vector3(0, 13, 0), u * 2.3 + s + Vector3(0, low, 0), u * 2.9 + Vector3(0, low + 1.5, 0)], 1.7, 0.75, VINE, false, GLOW if i % 2 == 0 else -1)
		3:   # СПОРОВИК: гриб на щупальцах, под шляпой пасть, поры светятся
			for i in 6:
				var a := TAU * i / 6.0 + 0.5
				var u := Vector3(cos(a), 0, sin(a))
				arm(d, [u * 3 + Vector3(0, 9, 0), u * 9 + Vector3(0, 10, 0), u * 13 + Vector3(0, 4, 0), u * 18 + Vector3(0, 1, 0), u * 21 + Vector3(0, 4, 0)], 2.8, 0.9, VINE)
			_b(d, Vector3(0, 14, 0), Vector3(6.6, 8.5, 6.4), PALE)
			for y in range(24, 37):
				var t := (y - 24) / 12.0
				var r := 15.5 * sqrt(maxf(0.0, 1.0 - t * t)) + 0.6
				_b(d, Vector3(0, y, 0), Vector3(r, 1.0, r), CAP)
			_b(d, Vector3(0, 23.4, 0), Vector3(14, 1.2, 14), SUCK)
			for i in 15:
				var a := i * 2.4
				var t := 0.15 + 0.8 * fmod(i * 0.37, 1.0)
				var r := 15.5 * sqrt(1.0 - t * t)
				_b(d, Vector3(cos(a) * r, 24 + t * 12, sin(a) * r), Vector3.ONE * (1.3 + 0.9 * (i % 3) * 0.6), GLOW)
			for i in 12:
				var a := TAU * i / 12.0
				if sin(a) < -0.6:      # спереди видно лицо
					continue
				arm(d, [Vector3(cos(a) * 13, 23, sin(a) * 13), Vector3(cos(a) * 13.5, 19, sin(a) * 13.5), Vector3(cos(a) * 12.5, 16.0 - (i % 3) * 2, sin(a) * 12.5)], 1.0, 0.75, DEEP, false)
			face(d, ["...oo", "..ooo", "..oo.", ".....", "##T##", "T####", "#####", "##T##", "T#T.."], 19, {"#": HOLE, "o": GLOW, "T": TOOTH})
		4:   # МАСОЧНИК: паук из плетей, вместо тела — костяная маска
			_b(d, Vector3(0, 16, 3), Vector3(7, 6, 7), DEEP)
			for i in 8:
				var sx := -1.0 if i % 2 == 0 else 1.0
				var k := float(i / 2)
				var z := -8.0 + k * 6.0
				arm(d, [Vector3(sx * 5, 16, 0 + k * 2), Vector3(sx * (13 + (i % 3)), 27 - k * 1.5, z * 0.8), Vector3(sx * 18, 17, z * 1.2), Vector3(sx * 20, 6, z * 1.5), Vector3(sx * 24, 0.8, z * 1.8)], 2.4, 0.9, VINE, false)
			_b(d, Vector3(0, 16, -5), Vector3(7.4, 9, 3.4), MASK)
			for sx: int in [-1, 1]:
				NightFriend.spike(d, Vector3(sx * 5, 23, -5), Vector3(sx * 9, 32, -3), 2.4, MASK)
			face(d, ["|......", "|......", "...###.", "..####.", "..#oo#.", "...##..", ".......", "......#", "....##.", "#T#T#..", "T#T#...", "###...."], 24, {"#": HOLE, "o": GLOW, "|": HOLE, "T": TOOTH})
			for i in 7:
				var x := -6.0 + i * 2.0
				arm(d, [Vector3(x, 9.5 + absf(x) * 0.5, -4), Vector3(x * 1.1, 6, -7), Vector3(x * 1.3, 3.0 + (i % 2) * 2, -5)], 1.3, 0.75, DEEP, false)
		5:   # ГЛОТ: земляной червь, вынырнул, круглая пасть кольцами
			for i in 11:      # комья земли вокруг норы
				var a := TAU * i / 11.0
				_b(d, Vector3(cos(a) * 9, 0.4, 9 + sin(a) * 9), Vector3(3.2, 1.8 + (i % 4) * 0.9, 3.2), DEEP)
			var pts := [Vector3(0, 0, 9), Vector3(0, 12, 12), Vector3(0, 26, 9), Vector3(0, 34, 0), Vector3(0, 32, -9)]
			for i in 41:
				var t := i / 10.0
				var k := mini(int(t), 3)
				var c: Vector3 = (pts[k] as Vector3).cubic_interpolate(pts[k + 1], pts[maxi(0, k - 1)], pts[mini(4, k + 2)], t - k)
				var r := 6.4 + 1.0 * absf(sin(i * 0.8)) + i * 0.045
				_b(d, c, Vector3.ONE * r, VINE if i % 4 < 3 else PALE)
			var c := Vector3(0, 31.5, -12)
			for ring in 3:
				var r := 7.2 - ring * 2.2
				for q in 40:
					var a := TAU * q / 40.0
					_b(d, c + Vector3(cos(a) * r, sin(a) * r, -2.0 + ring * 1.4), Vector3.ONE * 1.5, SUCK if ring == 0 else HOLE)
				for q in 12 - ring * 3:
					var a := TAU * q / (12.0 - ring * 3) + ring * 0.3
					NightFriend.spike(d, c + Vector3(cos(a) * r, sin(a) * r, -3.0 + ring * 1.4), c + Vector3(cos(a) * (r - 3.0), sin(a) * (r - 3.0), -5.5 + ring * 1.4), 1.1, TOOTH)
			_b(d, c + Vector3(0, 0, 0.6), Vector3(2.4, 2.4, 1.6), GLOW)
			for i in 8:
				var a := TAU * i / 8.0 + 0.2
				var u := Vector3(cos(a), sin(a), 0)
				arm(d, [c + u * 7 + Vector3(0, 0, 1), c + u * 12 + Vector3(0, 0, -2), c + u * 14 + Vector3(0, 0, -8), c + u * 11 + Vector3(0, 0, -12)], 1.7, 0.8, VINE, true, SUCK)
	return d
