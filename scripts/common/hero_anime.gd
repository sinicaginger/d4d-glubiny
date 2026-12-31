@tool
class_name HeroAnime
extends RefCounted
## АНИМЕ-ГЕНЕРАТОР ГЕРОЯ И ЛЮДЕЙ. Собирает те же части на тех же костях, что HeroVox, но другими формами: круглая голова с узким
## подбородком, большие глаза с бликами, как у друзей, причёска из отдельных прядей, талия, расклёшенная рубаха, сужающиеся
## руки и ноги, крупные сапоги. Цвета, причёска и одежда — из той же внешности (HeroLookDef), цвета теней и бликов считаются от них.
## Включается фигурой (HeroLookDef.figure); пропорции фигур — config/hero_figures/*.tres, их можно править.

const DIR := "res://config/hero_figures/"
const FILES := ["", "1_legkoe.tres", "2_anime.tres", "3_kak_druzya.tres", "4_krupnye_kubiki.tres", "5_gladkoe.tres", "6_miloe.tres"]
# что берётся из файла фигуры; остальное (цвета, причёска, одежда) — у самого героя
const FIELDS := ["voxel", "shade", "head_size", "torso_width", "torso_depth", "hips_width", "arm_thick", "leg_thick", "hand_size", "foot_size",
	"leg_length", "arm_length", "torso_length", "neck_length", "shoulder_width", "hip_width",
	"waist", "neck_thick", "shoulder_slope", "hair_thick"]
# у аниме-фигур не действуют: лицо рисуется картинкой из config/hero_faces
const OLD_FACE := ["eye_gap", "eye_height", "eye_w", "eye_h", "eye_white", "mouth", "mouth_w", "blush"]
const BIG_CUBE := 0.034      # кубик крупнее, м: лицо берётся из HeroFaceDef.cubes
const FACE_DIR := "res://config/hero_faces/"
const FACES := ["1_kubiki.tres", "2_businki.tres", "3_yasnye.tres", "4_bolshie.tres", "5_sonnye.tres", "6_dovolnye.tres"]

# краски HeroVox и добавочные: светлее и темнее тех же цветов
enum { SKIN = 1, HAIR, EYES, SHIRT, TRIM, PANTS, BOOTS, GLOVE, BELT, WHITE, BLUSH, MOUTH, PACK, ROLL,
	HAIR_L, HAIR_D, IRIS_L, LASH, SHIRT_D, PANTS_D, SOLE, TRIM_D, SKIN_D, BOOTS_L, PACK_D, ROLL_D }

## внешность с пропорциями выбранной фигуры. Прежняя фигура и герой со своими частями из MagicaVoxel (они нарисованы под прежнюю) — как есть
static func resolve(d: HeroLookDef) -> HeroLookDef:
	if d == null or d.figure <= 0 or d.figure >= FILES.size():
		return d
	var out := d.duplicate() as HeroLookDef
	if not HeroParts.used(d).is_empty():
		out.figure = 0
		return out
	var p: String = DIR + FILES[d.figure]
	var f := load(p) as HeroFigureDef if ResourceLoader.exists(p) else null
	if f != null:
		for k: String in FIELDS:
			out.set(k, f.get(k))
	out.minimal = false
	return out

# ───── готовые сетки ─────
# Собрать человека — десятки миллисекунд, поэтому сетки помнятся по внешности, а для людей в мире собираются в фоновом потоке (ahead)

static var _made := {}      # отпечаток внешности → {кость: сетка}
static var _wait := {}      # отпечаток → {task, out}
const MADE_MAX := 80
static var _props: Array[String] = []

static func key(d: HeroLookDef, mat: Material) -> int:
	if _props.is_empty():
		for p: Dictionary in d.get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_STORAGE and int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and p["name"] != "voice":   # голос на фигуру не влияет
				_props.append(String(p["name"]))
	var a := [mat.get_instance_id() if mat != null else 0]
	for k in _props:
		a.append(d.get(k))
	var f := _face_def(d)
	if f != null:   # рисунок поправили — голову собрать заново
		a.append_array([f.picture, f.lift, f.parts, f.cubes])
	return hash(a)

## сетки всех костей этой внешности (d — уже после resolve)
static func meshes(sk: Skeleton3D, d: HeroLookDef, mat: Material) -> Dictionary:
	var h := key(d, mat)
	if _wait.has(h):
		WorkerThreadPool.wait_for_task_completion(_wait[h]["task"])
		_take(h)
	if not _made.has(h):
		_keep(h, _make(sk, d, mat))
	return _made[h]

static func _make(sk: Skeleton3D, d: HeroLookDef, mat: Material) -> Dictionary:
	var out := {}
	var cols := HeroVox._cols(d)
	for i in sk.get_bone_count():
		var bn := sk.get_bone_name(i)
		var g := part(sk, bn, d)
		if g != null and not g.fill.is_empty():
			out[bn] = g.mesh(cols, mat, d.shade, false, false, true)
			if bn == "head":
				_face(out[bn], g, d, cols, mat)
	return out

static func _keep(h: int, m: Dictionary) -> void:
	if _made.size() >= MADE_MAX:
		_made.erase(_made.keys()[0])   # самый давний; у стоящих в мире сетки остаются
	_made[h] = m

static func _take(h: int) -> void:
	_keep(h, _wait[h]["out"])
	_wait.erase(h)

## собрать заранее в фоне. true — готово (или собирать нечего): HeroVox.apply теперь не заденет кадр
static func ahead(look: HeroLookDef, mat: Material) -> bool:
	var d := resolve(look)
	if d == null or d.figure <= 0 or not d.enabled:
		return true
	var h := key(d, mat)
	if _made.has(h):
		return true
	if _wait.has(h):
		if not WorkerThreadPool.is_task_completed(_wait[h]["task"]):
			return false
		WorkerThreadPool.wait_for_task_completion(_wait[h]["task"])
		_take(h)
		return true
	var rig := (load("res://models/hero_rig.tscn") as PackedScene).instantiate()
	var sk := HeroVox._find_skel(rig)
	HeroVox.skeleton(sk, d)
	var w := {"out": {}}
	w["task"] = WorkerThreadPool.add_task(func() -> void:
		if d.figure >= AnimeBody.FIGURE:      # гладкие собирает AnimeBody, здесь — только отметка «готово»
			AnimeBody.warm(sk, d)
			w["out"] = {"smooth": true}
		else:
			w["out"] = _make(sk, d, mat)
		rig.free.call_deferred())
	_wait[h] = w
	return false

static func more_cols(d: HeroLookDef) -> Array:
	var warm := Color(1.0, 0.93, 0.8)
	var cold := Color(0.16, 0.1, 0.24)
	return [d.hair.lerp(warm, 0.3), d.hair.lerp(cold, 0.32), d.eyes.lerp(Color(1.0, 0.95, 0.9), 0.42), Color(0.1, 0.085, 0.13),
		d.shirt.lerp(cold, 0.3), d.pants.lerp(cold, 0.3), d.boots.lerp(cold, 0.45), d.trim.lerp(cold, 0.25),
		d.skin.lerp(Color(0.78, 0.36, 0.34), 0.28), d.boots.lerp(warm, 0.22), d.backpack_color.lerp(cold, 0.32), d.bedroll_color.lerp(cold, 0.3)]

# ───── кирпичики ─────

# сетка с чётной шириной: середина между кубиками, лицо и тело ровно симметричны
static func _grid(d: HeroLookDef, half: float, up: float, down: float) -> VoxGrid:
	var g := VoxGrid.new()
	var s := maxf(d.voxel, 0.012)
	g.setup((ceilf(half / s) - 0.01) * s, up, ceilf(down / s) * s, s, 0.012)
	return g

# столб из колец: rows — [y, полуширина, полуглубина, сдвиг z, цвет, сдвиг x (можно не писать)], между ними плавно. Кольцо — скруглённый прямоугольник (n: 2 — круг, 4+ — почти коробка)
static func lathe(g: VoxGrid, x0: float, rows: Array, n := 2.6, over := true) -> void:
	var y0: float = rows[0][0]
	var y1: float = rows[-1][0]
	if y0 > y1:
		rows = rows.duplicate()
		rows.reverse()
		var t := y0
		y0 = y1
		y1 = t
	var a := g.cell(Vector3(0, y0 + g.s * 0.02, 0)).y
	var b := g.cell(Vector3(0, y1 - g.s * 0.02, 0)).y
	var k := 0
	for iy in range(maxi(a, 0), mini(b, g.h - 1) + 1):
		var y := clampf(g.pos(0, iy, 0).y, y0, y1)
		while k < rows.size() - 2 and y > float(rows[k + 1][0]):
			k += 1
		var p: Array = rows[k]
		var q: Array = rows[k + 1]
		var t := clampf((y - float(p[0])) / maxf(float(q[0]) - float(p[0]), 0.0001), 0.0, 1.0)
		var hx := maxf(lerpf(p[1], q[1], t), g.s * 0.55)
		var hz := maxf(lerpf(p[2], q[2], t), g.s * 0.55)
		var cz := lerpf(p[3], q[3], t)
		var col: int = p[4] if t < 0.5 else q[4]
		var cx := x0 + (lerpf(p[5], q[5], t) if p.size() > 5 and q.size() > 5 else 0.0)
		var ca := g.cell(Vector3(cx - hx, 0, cz - hz))
		var cb := g.cell(Vector3(cx + hx, 0, cz + hz))
		for iz in range(ca.z, cb.z + 1):
			for ix in range(ca.x, cb.x + 1):
				var c := g.pos(ix, iy, iz)
				if pow(absf(c.x - cx) / hx, n) + pow(absf(c.z - cz) / hz, n) <= 1.0:
					g.vset(ix, iy, iz, col, over)

# прядь: кривая от a через m к b, у корня толщиной r, к концу сходится в точку. tone — цвет по месту на пряди
static func lock(g: VoxGrid, a: Vector3, m: Vector3, b: Vector3, r: float, flat := 1.0, tip := HAIR_D) -> void:
	var ln := a.distance_to(m) + m.distance_to(b)
	var n := maxi(2, int(ceil(ln / (g.s * 0.5))))
	for i in n + 1:
		var t := float(i) / float(n)
		var p := a.lerp(m, t).lerp(m.lerp(b, t), t)
		var q := maxf(r * (1.0 - pow(t, 1.8)), g.s * 0.5)
		g.blob(p, Vector3(q, q, maxf(q * flat, g.s * 0.5)), tip if t > 0.72 else HAIR, true)
	# тень вдоль края: у соседних прядей видна граница
	if r > g.s * 2.0:
		for i in range(n / 4, n):
			var t := float(i) / float(n)
			var p := a.lerp(m, t).lerp(m.lerp(b, t), t)
			var q := r * (1.0 - pow(t, 1.8))
			for e in [Vector3(-q, 0, 0), Vector3(-q, 0, q * flat * 0.5)]:
				var c := g.cell(p + e)
				if g.vget(c.x, c.y, c.z) == HAIR:
					g.vset(c.x, c.y, c.z, HAIR_D)

# ───── части ─────

static func part(sk: Skeleton3D, bn: String, d: HeroLookDef, what := 3) -> VoxGrid:
	if not what & 1 and not bn in ["hips", "chest", "head"]:
		return null
	var v := maxf(d.voxel, 0.012)
	var side := bn.right(2)
	var sx := -1.0 if side == ".R" else 1.0   # наружу: левая рука и нога — в плюс
	match bn.left(-2) if side in [".L", ".R"] else bn:
		"hips":
			return _hips(d, v, what, _y(sk, "spine") - _y(sk, "hips") - 0.01)
		"spine":
			var h := _y(sk, "chest") - _y(sk, "spine")
			var g := _grid(d, d.torso_width * 0.7, h + 0.08, 0.08)
			var w := d.torso_width * 0.5
			var z := d.torso_depth * 0.5
			var k := d.waist                    # талия: самое узкое место, к груди и к тазу шире
			var kz := lerpf(k, 1.0, 0.35)
			lathe(g, 0.0, [[-0.03, w * lerpf(k, 1.0, 0.18), z * kz, 0.0, SHIRT], [h * 0.22, w * k, z * kz * 0.98, 0.0, SHIRT], [h * 0.6, w * lerpf(k, 1.0, 0.35), z * lerpf(kz, 1.0, 0.4), z * 0.03, SHIRT], [h + 0.03, w * lerpf(k, 1.0, 0.78), z * 0.98, z * 0.06, SHIRT]], 2.5)
			if d.belt:
				var by := -0.01   # выше подола: одинаковые грани не мерцают
				var big := v > BIG_CUBE   # крупный кубик: пояс в один ряд
				var bw := w * lerpf(k, 1.0, 0.18) + v if not big else maxf(w, d.hips_width * 0.5) + v * 1.1   # и поверх подола
				var bz := z * kz + v if not big else z + v * 1.3
				if big:
					by = (floorf(by / v) + 0.5) * v   # ровно в свой ряд
				var bh := v * (0.3 if big else 1.0)
				lathe(g, 0.0, [[by - bh, bw, bz, 0.0, BELT], [by + bh, bw, bz, 0.0, BELT]], 2.5)
				for c in [-1, 0]:   # пряжка
					for j in ([-1] if big else [-1, 0]):
						_front(g, c, by if big else by + (float(j) + 0.5) * v, TRIM)
			return g
		"chest":
			return _chest(sk, d, v, what)
		"head":
			return _head(d, v, what)
		"upper_arm":
			var l := absf(_y(sk, bn) - _y(sk, "forearm" + side))
			var g := _grid(d, d.arm_thick + 0.05, d.arm_thick, l + 0.08)
			var r := d.arm_thick * 0.5
			var c := SHIRT if d.sleeves == 1 else SKIN
			lathe(g, 0.0, [[r * 0.35, r * 0.4, r * 0.5, 0.0, c], [0.0, r * 0.82, r * 0.9, 0.0, c], [-r * 0.7, r, r * 1.06, 0.0, c], [-l * 0.5, r * 0.86, r * 0.92, 0.0, c], [-l - 0.02, r * 0.74, r * 0.78, 0.0, c]], 2.3)
			if d.sleeves == 0:   # короткий рукав: расклёшен, с кантом, ниже — рука
				lathe(g, 0.0, [[r * 0.35, r * 0.45, r * 0.55, 0.0, SHIRT], [0.0, r * 0.88, r * 0.95, 0.0, SHIRT], [-r * 0.9, r * 1.08, r * 1.14, 0.0, SHIRT], [-l * 0.52, r * 1.22, r * 1.26, 0.0, SHIRT]], 2.3)
				lathe(g, 0.0, [[-l * 0.52 + v, r * 1.26, r * 1.3, 0.0, TRIM], [-l * 0.52, r * 1.26, r * 1.3, 0.0, TRIM]], 2.3)
			return g
		"forearm":
			var l := absf(_y(sk, bn) - _y(sk, "hand" + side))
			var g := _grid(d, d.arm_thick + 0.05, 0.08, l + 0.08)
			var r := d.arm_thick * 0.5
			var c := SHIRT if d.sleeves == 1 else SKIN
			if d.sleeves == 1:   # рукав к кисти шире
				lathe(g, 0.0, [[0.03, r * 0.76, r * 0.8, 0.0, c], [-l * 0.4, r * 0.86, r * 0.88, 0.0, c], [-l * 0.9, r * 1.12, r * 1.15, 0.0, c]], 2.3)
				lathe(g, 0.0, [[-l * 0.9 + v, r * 1.18, r * 1.2, 0.0, TRIM], [-l * 0.9 - v * 0.5, r * 1.18, r * 1.2, 0.0, TRIM]], 2.3)
			else:
				lathe(g, 0.0, [[0.03, r * 0.74, r * 0.76, 0.0, c], [-l * 0.3, r * 0.82, r * 0.84, 0.0, c], [-l, r * 0.56, r * 0.6, 0.0, c]], 2.2)
				if d.gloves:   # перчатка с отворотом
					lathe(g, 0.0, [[-l * 0.45, r * 1.08, r * 1.1, 0.0, GLOVE], [-l * 0.62, r * 0.88, r * 0.92, 0.0, GLOVE], [-l, r * 0.7, r * 0.74, 0.0, GLOVE]], 2.3)
			return g
		"hand":
			var hs := d.hand_size
			var g := _grid(d, hs, 0.06, hs * 1.3 + 0.05)
			var c := GLOVE if d.gloves else SKIN
			var r := hs * 0.5
			lathe(g, 0.0, [[0.02, r * 0.6, r * 0.7, 0.0, c], [-hs * 0.4, r * 0.76, r * 1.0, 0.0, c], [-hs * 0.85, r * 0.7, r * 0.92, 0.0, c], [-hs * 1.25, r * 0.45, r * 0.6, 0.0, c]], 2.5)
			g.blob(Vector3(0, -hs * 0.45, r * 1.05), Vector3(maxf(r * 0.4, v * 0.6), r * 0.55, maxf(r * 0.4, v * 0.6)), c)   # большой палец
			return g
		"thigh":
			var l := absf(_y(sk, bn) - _y(sk, "shin" + side))
			var g := _grid(d, d.leg_thick + 0.05, 0.12, l + 0.08)
			var r := d.leg_thick * 0.5
			var cloth := SKIN if d.skirt else PANTS   # под юбкой голые ноги и гольфы, а не штаны
			# бедро полное сверху и снаружи, к колену уже и чуть внутрь; колено выступает вперёд
			var o := r * 0.12 * sx
			lathe(g, 0.0, [[0.05, r * 0.6, r * 0.85, 0.0, cloth, 0.0], [-0.01, r * 0.9, r * 1.05, 0.0, cloth, 0.0], [-l * 0.2, r * 1.04, r * 1.2, r * 0.06, cloth, o], [-l * 0.62, r * 0.84, r * 0.98, r * 0.1, cloth, o * 0.3], [-l * 0.88, r * 0.66, r * 0.8, r * 0.12, cloth, -o * 0.4], [-l - 0.02, r * 0.68, r * 0.84, r * 0.14, cloth, -o * 0.4]], 2.3)
			for q: Array in ([] if d.skirt else [[0.24, 1.0, 0.1], [0.9, -1.0, -0.12]]):   # складки у бедра и над коленом
				_crease(g, -l * float(q[0]), float(q[1]) * sx, float(q[2]), PANTS, PANTS_D)
			return g
		"shin":
			return _shin(sk, d, v, bn, side, sx)
		"foot":
			var fs := d.foot_size
			var g := _grid(d, fs.z, fs.y + 0.06, 0.12)
			var bot := -0.08   # подошва: на столько щиколотка выше земли (как у прежних ступней)
			var w := fs.x * 0.5
			var z := fs.z * 0.5
			var cz := z - fs.x * 0.55
			lathe(g, 0.0, [[bot, w * 0.96, z, cz, SOLE], [bot + v, w, z, cz, SOLE]], 3.0)
			lathe(g, 0.0, [[bot + v, w, z, cz, BOOTS], [bot + fs.y * 0.55, w, z * 0.97, cz, BOOTS], [bot + fs.y * 0.85, w * 0.92, z * 0.72, cz - z * 0.22, BOOTS], [bot + fs.y * 1.1, w * 0.62, w * 0.7, 0.0, BOOTS]], 2.7)
			return _toes_out(g, 0.26 * sx)
	return null

# развернуть носок наружу: ряды кубиков едут вбок тем дальше, чем ближе к носку
static func _toes_out(g: VoxGrid, k: float) -> VoxGrid:
	var out := VoxGrid.new()
	out.setup((float(g.w) * 0.5 - 0.01) * g.s, g.pos(0, g.h - 1, 0).y, -g.pos(0, 0, 0).y + g.s * 0.5, g.s, 0.012)
	for iy in g.h:
		for iz in g.w:
			for ix in g.w:
				var c := g.vget(ix, iy, iz)
				if c != 0:
					var p := g.pos(ix, iy, iz)
					var q := out.cell(p + Vector3(roundf(p.z * k / g.s) * g.s, 0, 0))
					out.vset(q.x, q.y, q.z, c)
	return out

static func _y(sk: Skeleton3D, nm: String) -> float:
	return HeroVox._bone_y(sk, nm).y

# первый кубик спереди в столбце col на высоте y — перекрасить (пуговицы, пряжка, застёжка)
static func _front(g: VoxGrid, col: int, y: float, v: int) -> void:
	var c := g.cell(Vector3((float(col) + 0.5) * g.s, y, 0.0))
	for iz in range(g.w - 1, -1, -1):
		if g.vget(c.x, c.y, iz) != 0:
			g.vset(c.x, c.y, iz, v)
			return

static func _hips(d: HeroLookDef, v: float, what: int, waist: float) -> VoxGrid:
	var w := d.hips_width * 0.5
	var z := d.torso_depth * 0.5
	var low := maxf(maxf(d.skirt_length, 0.24) if d.skirt and d.skirt_length > 0.0 else 0.12, d.cape_length if d.cape and what & 2 else 0.0)
	var g := _grid(d, maxf(w * 1.9, z * 2.0 + 0.12), 0.2, low + 0.12)
	if what & 1:
		lathe(g, 0.0, [[-0.1, w * 0.84, z * 0.86, 0.0, PANTS], [-0.04, w * 0.98, z * 0.98, 0.0, PANTS], [0.03, w * 0.9, z * 0.9, 0.0, PANTS], [waist, w * 0.62, z * 0.7, 0.0, PANTS]], 2.6)
		if d.skirt and d.skirt_length > 0.0:   # 0 — юбка спрятана под пальто (WornVox)
			_flare(g, d, v, waist - v * 1.1, waist - maxf(d.skirt_length, 0.24), 1.42, TRIM, TRIM_D, true)
		else:
			# низ рубахи поверх штанов: чуть расклёшен, по краю темнее
			_flare(g, d, v, waist - v * 1.1 if d.belt else waist, -0.06, 1.04, SHIRT, SHIRT_D, false)
	if d.cape and what & 2:
		# плащ: от спины вниз и наружу, складками; изнутри темнее
		var top := 0.1
		var n := maxi(2, int(ceil(d.cape_length / v * 1.25)))   # чаще кубика: без пропущенных рядов
		for i in n + 1:
			var t := float(i) / float(n)
			var half := d.torso_width * lerpf(0.52, 0.86, t)
			var cols := int(half / v)
			for c in range(-cols, cols):
				var x := (float(c) + 0.5) * v
				var fold := sin(x / maxf(half, 0.01) * 7.0) * v * 1.1 * t
				var back := -z * 1.12 - v * 1.8 - 0.14 * t * t * d.cape_length - fold + pow(absf(x) / half, 3.0) * z * 0.9
				g.put(Vector3(x, top - t * d.cape_length, back), TRIM_D if fold > v * 0.45 or i == n else TRIM, false)
				for k in [1, 2]:
					g.put(Vector3(x, top - t * d.cape_length, back + v * float(k)), TRIM_D, false)
	return g

# расклёшенный подол: от талии вниз, шире в k раз; pleat — складки
static func _flare(g: VoxGrid, d: HeroLookDef, v: float, top: float, low: float, k: float, c: int, dark: int, pleat: bool) -> void:
	var w := d.hips_width * 0.5
	var z := d.torso_depth * 0.5
	var a := g.cell(Vector3(0, low, 0)).y
	var b := g.cell(Vector3(0, top, 0)).y
	for iy in range(a, b + 1):
		var t := clampf(1.0 - float(iy - a) / float(maxi(1, b - a)), 0.0, 1.0)
		var ww := minf(w * 0.92, d.torso_width * 0.5 * lerpf(d.waist, 1.0, 0.18))   # сверху — по талии
		var hx := lerpf(ww, w * k, pow(t, 0.75)) + v * 0.6
		var hz := lerpf(z * 0.94, z * (1.0 + (k - 1.0) * 1.25), t) + v * 0.6
		var ca := g.cell(Vector3(-hx, 0, -hz))
		var cb := g.cell(Vector3(hx, 0, hz))
		for iz in range(ca.z, cb.z + 1):
			for ix in range(ca.x, cb.x + 1):
				var p := g.pos(ix, iy, iz)
				var an := atan2(p.x / hx, p.z / hz)
				var fold := sin(an * 14.0)
				var r := pow(absf(p.x) / hx, 2.6) + pow(absf(p.z) / hz, 2.6)
				if r > (1.0 - (0.16 * t if pleat and fold < 0.0 and v < BIG_CUBE else 0.0)):
					continue
				if t > 0.55 and r < 0.42:   # внутри пусто: видно ноги
					continue
				g.vset(ix, iy, iz, dark if iy == a or (pleat and fold < -0.2 and t > 0.12) else c)

# складка на ткани: наклонная тёмная чёрточка спереди и сбоку, на высоте y; k — куда клонится
static func _crease(g: VoxGrid, y: float, sx: float, k: float, c: int, dark: int) -> void:
	for ix in g.w:
		var x := g.pos(ix, 0, 0).x
		if x * sx < -g.s * 1.2:   # не через всю ногу
			continue
		var iy := g.cell(Vector3(0, y + absf(x) * k * 4.0, 0)).y
		for iz in range(g.w - 1, -1, -1):
			if g.vget(ix, iy, iz) != 0:
				if g.vget(ix, iy, iz) == c:
					g.vset(ix, iy, iz, dark)
				break

static func _shin(sk: Skeleton3D, d: HeroLookDef, v: float, bn: String, side: String, sx: float) -> VoxGrid:
	var l := absf(_y(sk, bn) - _y(sk, "foot" + side))
	var g := _grid(d, d.leg_thick + 0.08, 0.08, l + 0.1)
	var r := d.leg_thick * 0.5
	# икра полнее сзади и снаружи, щиколотка тонкая; штанина собрана над обувью
	var tall := d.boot_height > 0.0
	var bh := minf(d.boot_height, l * 0.95) if tall else minf(0.13, l * 0.36)
	var top := -l + bh
	var w := maxf(r * 0.7, d.foot_size.x * 0.4)
	var o := r * 0.1 * sx
	lathe(g, 0.0, [[0.03, r * 0.68, r * 0.84, r * 0.14, PANTS, -o * 0.4], [-l * 0.1, r * 0.66, r * 0.8, r * 0.06, PANTS, 0.0], [-l * 0.32, r * 0.8, r * 0.95, -r * 0.18, PANTS, o], [-l * 0.62, r * 0.62, r * 0.76, -r * 0.1, PANTS, o * 0.4], [-l - 0.02, r * 0.46, r * 0.54, 0.0, PANTS, 0.0]], 2.3)
	if not tall:
		lathe(g, 0.0, [[top + r * 0.95, r * 0.58, r * 0.68, -r * 0.06, PANTS], [top + r * 0.4, maxf(w * 1.02, r * 0.78), maxf(w * 1.1, r * 0.88), -r * 0.04, PANTS], [top, w * 0.9, w, 0.0, PANTS_D]], 2.3)
		_crease(g, top + r * 0.75, sx, 0.2, PANTS, PANTS_D)
	var cw := w if not tall else maxf(w * 1.08, r * 0.88)
	var cz := w * 1.06 if not tall else maxf(w * 1.16, r * 1.02)
	var back := 0.0 if not tall else -r * 0.12
	lathe(g, 0.0, [[-l - 0.03, w, w * 1.1, 0.0, BOOTS], [-l + bh * 0.35, w * 0.94, w * 1.04, 0.0, BOOTS], [top, cw, cz, back, BOOTS]], 2.4)
	lathe(g, 0.0, [[top - v * (1.6 if tall else 0.6), cw + v * 0.35, cz + v * 0.35, back, BOOTS_L], [top + v * 0.4, cw + v * 0.5, cz + v * 0.5, back, BOOTS_L]], 2.4)
	return g

static func _chest(sk: Skeleton3D, d: HeroLookDef, v: float, what: int) -> VoxGrid:
	var h := _y(sk, "head") - _y(sk, "chest")
	var arm := _y(sk, "upper_arm.L") - _y(sk, "chest")
	var sh := minf(arm + d.arm_thick * (0.4 + 0.75 * d.shoulder_slope), h - v)   # верх плеч: от него до головы — шея
	var w := d.torso_width * 0.5
	var z := d.torso_depth * 0.5
	var ps := d.backpack_size
	var ax := absf(HeroVox._bone_y(sk, "upper_arm.L").x)   # где растут руки
	var ar := d.arm_thick * 0.5
	var g := _grid(d, maxf(maxf(w, ax + ar * 1.3) + 0.06, z + (ps.z + 0.14 if d.backpack else 0.12)), h + (0.4 if d.backpack else 0.16), 0.12 + (ps.y * 0.5 if d.backpack else 0.0))
	if what & 1:
		var nk := maxf(d.neck_thick * 0.5, v * 1.1)
		# от шеи до руки одна линия: скат, потом круглое плечо. Плечо — часть туловища, рука выходит из-под него
		var nx := nk * 1.4
		lathe(g, 0.0, [[-0.02, w * lerpf(d.waist, 1.0, 0.74), z * 0.97, z * 0.05, SHIRT], [arm * 0.45, w * 0.96, z * 1.05, z * 0.08, SHIRT], [arm - ar * 1.2, w, z, z * 0.02, SHIRT], [arm + ar * 0.5, ax, z * 0.8, -z * 0.04, SHIRT],
			[lerpf(arm + ar * 0.5, sh, 0.5), lerpf(ax, nx, 0.52), z * 0.74, -z * 0.06, SHIRT], [sh, nx, maxf(z * 0.6, nk * 1.25), -z * 0.08, SHIRT]], 2.4)
		for sx: float in [-1.0, 1.0]:
			g.blob(Vector3(sx * (ax - ar * 0.1), arm - ar * 0.35, 0), Vector3(ar * 1.22, ar * 1.3, ar * 1.3), SKIN if d.sleeves == 2 else SHIRT)
		lathe(g, 0.0, [[sh - v, nk * 1.12, nk * 1.12, -z * 0.08, SKIN], [sh + v * 1.5, nk, nk, -z * 0.08, SKIN], [h + d.head_size.y * 0.14, nk * 0.96, nk, -z * 0.02, SKIN]], 2.2)
		# вырез уголком и застёжка
		var rows := maxi(1 if v > BIG_CUBE else 2, int(sh * 0.3 / v))
		for i in rows:
			var y := sh - (float(i) + 0.5) * v
			var half := maxi(0, roundi(float(rows - i) * 0.5))
			for c in range(-half, half):
				_front(g, c, y, SKIN)
			_front(g, half, y, TRIM)
			_front(g, -half - 1, y, TRIM)
		for i in range(rows, int(sh / v) + 1):
			_front(g, 0, sh - (float(i) + 0.5) * v, SHIRT_D)
			_front(g, -1, sh - (float(i) + 0.5) * v, SHIRT_D)
		if d.collar:   # стоячий воротник, спереди раскрыт
			for iy in range(g.cell(Vector3(0, sh - v, 0)).y, g.cell(Vector3(0, lerpf(sh, h, 0.75), 0)).y + 1):
				for iz in g.w:
					for ix in g.w:
						var p := g.pos(ix, iy, iz)
						var up := (p.y - sh) / maxf(lerpf(sh, h, 0.75) - sh, 0.01)
						var r := Vector2(p.x / (nk * 1.75 + v * up), (p.z + z * 0.08) / (nk * 1.75 + v * up)).length()
						if r <= 1.0 and r > 0.6 and not (p.z > 0.0 and absf(p.x) < nk * (0.5 + 0.7 * up)):
							g.vset(ix, iy, iz, TRIM)
		if d.backpack:   # лямки
			for sx: int in [-1, 1]:
				var c0 := roundi(w * 0.5 / v)
				for c in [c0, c0 + 1]:
					for i in int(sh / v) + 1:
						_front(g, c if sx > 0 else -c - 1, (float(i) + 0.3) * v, PACK_D)
	if d.backpack and what & 2:
		# округлый рюкзак с клапаном, карманом и скаткой
		var pc := Vector3(0, h * 0.5 + d.backpack_height, -z - ps.z * 0.5 + v)
		var y0 := pc.y - ps.y * 0.5
		var y1 := pc.y + ps.y * 0.5
		var pw := ps.x * 0.5
		var pz := ps.z * 0.5
		lathe(g, 0.0, [[y0, pw * 0.86, pz * 0.9, pc.z, PACK_D], [y0 + v * 1.5, pw, pz, pc.z, PACK], [y1 - ps.y * 0.2, pw * 0.96, pz, pc.z, PACK], [y1, pw * 0.7, pz * 0.7, pc.z, PACK]], 3.2)
		lathe(g, 0.0, [[y0 + v, pw * 0.62, pz * 0.4, pc.z - pz * 0.95, PACK_D], [pc.y - v, pw * 0.62, pz * 0.4, pc.z - pz * 0.95, PACK_D]], 3.2)
		lathe(g, 0.0, [[pc.y + ps.y * 0.12, pw * 1.05, pz + v * 0.7, pc.z, TRIM], [pc.y + ps.y * 0.12 + v, pw * 1.05, pz + v * 0.7, pc.z, PACK_D], [y1 - ps.y * 0.12, pw, pz + v * 0.6, pc.z, PACK_D]], 3.2, true)
		if d.bedroll:
			var rr := maxf(ps.z * 0.42, v * 1.6)
			var ry := y1 + rr * 0.8
			var lim := int(ps.x * 0.62 / v)
			for c in range(-lim, lim):
				var x := (float(c) + 0.5) * v
				var strap := absi(c if c >= 0 else c + 1) == lim / 2
				g.blob(Vector3(x, ry, pc.z), Vector3(v * 0.4, rr, rr), BELT if strap else ROLL_D if c == -lim or c == lim - 1 else ROLL, true)
	return g

# ───── голова ─────

# полуширина головы по высоте (доля): узкий подбородок, щёки, круглый верх
const JAW := [[0.0, 0.42, 0.6], [0.07, 0.66, 0.76], [0.18, 0.9, 0.9], [0.32, 1.0, 0.98], [0.5, 1.0, 1.0], [0.7, 0.97, 0.98], [0.86, 0.8, 0.83], [0.95, 0.58, 0.6], [1.0, 0.38, 0.4]]

static func _head(d: HeroLookDef, v: float, what: int) -> VoxGrid:
	var hs := d.head_size
	var w := hs.x * 0.5
	var z := hs.z * 0.5
	var t := float(d.hair_thick) * v
	var long := d.hair_style in [3, 4, 6, 8]
	var g := _grid(d, maxf(w, z) + t + (0.26 if d.hair_style in [4, 7, 8, 9] else 0.14), hs.y + t + 0.2, (maxf(d.hair_length, 0.1) if long else hs.y * 0.35) + 0.12)
	if what & 1:
		var rows := []
		for r: Array in JAW:
			rows.append([hs.y * float(r[0]), w * float(r[1]), z * float(r[2]), z * (0.1 * (1.0 - minf(1.0, float(r[0]) * 2.0))), SKIN])
		lathe(g, 0.0, rows, 2.7)
		# лицо плоское, без ступенек посередине: иначе выступ с обводкой смотрится как квадратный нос
		var flat := g.cell(Vector3(0, 0, z * 0.84)).z
		var left := PackedInt32Array()
		for q in g.fill:
			if (q / g.w) % g.w > flat:
				g.g[q] = 0
			else:
				left.append(q)
		g.fill = left
		for sx: float in [-1.0, 1.0]:   # уши
			g.blob(Vector3(sx * w, hs.y * 0.4, -z * 0.05), Vector3(v * 1.1, hs.y * 0.085, v * 1.4), SKIN)
	if what & 2:
		_hair(g, d, v, t)
	return g

static func _face_def(d: HeroLookDef) -> HeroFaceDef:
	var path: String = FACE_DIR + FACES[clampi(d.face, 0, FACES.size() - 1)]
	return load(path) as HeroFaceDef if ResourceLoader.exists(path) else null

# рисунок лица: клетки в кубик или в полкубика (parts) лежат на передних гранях. Где лоб закрыт прядью, там пикселя нет
static func _face(m: ArrayMesh, g: VoxGrid, d: HeroLookDef, cols: Array, mat: Material) -> void:
	if m == null or d.eyes.is_equal_approx(d.skin):   # безликий (толпа в прологе)
		return
	var f := _face_def(d)
	if f == null:
		return
	var big := g.s > BIG_CUBE and f.cubes != ""   # крупный кубик: своё лицо, клетка — целый кубик, как глаза у друзей
	var parts := 1 if big else clampi(f.parts, 1, 4)
	var rows := (f.cubes if big else f.picture).strip_edges().split("\n")
	var px := g.s / float(parts)
	var low := 0 if big else roundi(d.head_size.y * 0.075 / g.s) * parts + f.lift   # сколько пикселей от подбородка до нижней строки
	var skin: Color = cols[SKIN]
	var pal := {"k": (cols[LASH] as Color).lerp(cols[HAIR], 0.18), "e": (cols[EYES] as Color).darkened(0.42), "c": skin.lerp((cols[SKIN_D] as Color).darkened(0.2), 0.75), "E": cols[EYES], "i": cols[IRIS_L], "w": Color(0.97, 0.96, 0.95), "h": Color.WHITE,
		"b": (cols[HAIR] as Color).darkened(0.35), "n": skin.lerp(cols[SKIN_D], 0.8), "m": (cols[SKIN_D] as Color).darkened(0.35), "r": Color(0.86, 0.42, 0.42), "p": skin.lerp(Color(0.95, 0.45, 0.45), 0.35)}
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for j in rows.size():
		var y := float(low + rows.size() - 1 - j) * px
		for i in rows[j].length():
			var ch := rows[j][i]
			if not pal.has(ch):
				continue
			for sx: float in [-1.0, 1.0]:
				var x := (float(i) + 0.5) * px * sx
				var q := g.cell(Vector3(x, y + px * 0.5, 0))
				for iz in range(g.w - 1, -1, -1):
					var on := g.vget(q.x, q.y, iz)
					if on == 0:
						continue
					if on == SKIN:
						var z := g.pos(0, 0, iz).z + g.s * 0.5 + 0.0012
						var b := v.size()
						for e: Vector2 in [Vector2(-0.5, 0), Vector2(-0.5, 1), Vector2(0.5, 1), Vector2(0.5, 0)]:
							v.append(Vector3(x + e.x * px, y + e.y * px, z))
							c.append(pal[ch])
						idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
					break
	if v.is_empty():
		return
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.BACK)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if mat != null:
		m.surface_set_material(m.get_surface_count() - 1, mat)

# ───── причёска ─────

static func _hair(g: VoxGrid, d: HeroLookDef, v: float, t: float) -> void:
	var st := d.hair_style
	if st == 0:
		return
	var hs := d.head_size
	var H := hs.y
	var w := hs.x * 0.5
	var z := hs.z * 0.5
	# шапка волос: чуть больше головы, пышнее на макушке; линия волос спереди высоко, у висков ниже, сзади до шеи
	var crop := st in [1, 5, 7, 9]
	var nape := H * (0.2 if crop else 0.0)
	var ear := H * (0.5 if crop else 0.34)
	var hx := w + t * 0.65   # с боков волосы прилегают, пышнее сверху и сзади: голова не шире лица вдвое
	var hz := z + t
	var a := g.cell(Vector3(-hx, nape, -hz - t))
	var b := g.cell(Vector3(hx, H + t * 1.7, hz))
	for iy in range(a.y, b.y + 1):
		for iz in range(a.z, b.z + 1):
			for ix in range(a.x, b.x + 1):
				var p := g.pos(ix, iy, iz)
				var f := clampf(p.z / z * 0.5 + 0.5, 0.0, 1.0)            # 0 — затылок, 1 — лицо
				var line := lerpf(nape, ear, clampf(f * 2.0, 0.0, 1.0)) if f < 0.55 else lerpf(ear, H * 0.82, clampf((f - 0.55) / 0.3, 0.0, 1.0))
				if p.y < line:
					continue
				var q := (p.y - H * 0.5) / (H * 0.5 + t * 1.5)
				var r := pow(absf(p.x) / hx, 2.4) + pow(absf(p.z + t * 0.25) / hz, 2.4) + (pow(q, 2.6) if q > 0.0 else pow(-q, 3.0) * 0.35)
				if r <= 1.0:
					g.vset(ix, iy, iz, HAIR, false)
	var ft := z + t * 0.55       # перед лбом
	var top := H + t * 0.4
	if d.bangs:
		# чёлка: пряди от макушки, концы над глазами, у висков длиннее
		for q: Array in [[-0.92, 0.42, 0.23], [-0.48, 0.64, 0.27], [-0.05, 0.54, 0.22], [0.38, 0.66, 0.27], [0.88, 0.44, 0.23]]:
			var x := w * float(q[0])
			lock(g, Vector3(x * 0.55, top - t * 0.5, z * 0.55), Vector3(x * 1.02, H * 0.9, ft + t * 0.8), Vector3(x * 1.02 + w * 0.12, H * float(q[1]), ft + t * 0.35 - absf(x) * 0.22), w * float(q[2]), 0.7)
	else:
		# пробор: открытый лоб, волосы уходят в обе стороны
		for q: Array in [[-0.35, -1.12, 0.5], [-0.35, -0.72, 0.6], [-0.3, 0.3, 0.68], [-0.25, 0.8, 0.58], [-0.2, 1.12, 0.46]]:
			lock(g, Vector3(w * float(q[0]), top, z * 0.5), Vector3(w * lerpf(float(q[0]), float(q[1]), 0.62), H * 1.04, ft + t * 0.9), Vector3(w * float(q[1]), H * float(q[2]), ft + t * 0.3 - absf(float(q[1])) * z * 0.3), w * 0.27, 0.75)
	# пряди вдоль щёк
	var cheek := H * (0.26 if crop else 0.02)
	for sx: float in [-1.0, 1.0]:
		lock(g, Vector3(sx * w * 0.8, H * 0.86, z * 0.5), Vector3(sx * (w + t * 0.6), H * 0.55, z * 0.62), Vector3(sx * (w + t * 0.1), cheek, z * 0.66), w * 0.24, 0.9)
	var hl := maxf(d.hair_length, 0.0)
	match st:
		1:   # короткие: концы на затылке в стороны и хохолок
			for q: Array in [[-0.95, 0.24], [-0.5, 0.1], [0.0, 0.03], [0.5, 0.1], [0.95, 0.24]]:
				var x := w * float(q[0])
				lock(g, Vector3(x, H * 0.62, -z * 0.8), Vector3(x * 1.02, H * 0.36, -z - t * 1.1), Vector3(x * 0.98, H * float(q[1]), -z - t * 0.9), w * 0.29)
			for q: Array in [[-0.95, 0.8, -0.1, 0.52], [0.95, 0.82, -0.1, 0.54], [-0.75, 0.85, -0.7, 0.5], [0.75, 0.85, -0.7, 0.5]]:   # бока топорщатся
				lock(g, Vector3(w * float(q[0]) * 0.9, H * float(q[1]), z * float(q[2])), Vector3(w * float(q[0]) * 1.12, H * 0.68, z * float(q[2]) * 1.2), Vector3(w * float(q[0]) * 1.2, H * float(q[3]), z * float(q[2]) * 1.5), w * 0.26)
			lock(g, Vector3(-w * 0.1, H, -z * 0.2), Vector3(0, H + t * 2.2, 0), Vector3(w * 0.42, H + t * 2.4, z * 0.1), w * 0.16)
		2:   # каре: ровный низ до подбородка, концы внутрь
			_curtain(g, w, z, t, H * 0.75, -H * 0.12, 0.06, v)
		3:   # длинные: полотно прядей по спине
			_curtain(g, w, z, t, H * 0.75, -H * 0.05, 0.0, v)
			for q: Array in [[-0.95, 0.86], [-0.6, 1.0], [-0.2, 0.93], [0.2, 1.0], [0.6, 0.92], [0.95, 0.84]]:
				var x := w * float(q[0])
				lock(g, Vector3(x, H * 0.35, -z * 0.75), Vector3(x * 1.15, -hl * 0.45, -z - t * 1.6), Vector3(x * 1.05, -maxf(hl, 0.06) * float(q[1]), -z - t * 0.6), w * 0.32, 0.75)
		4:   # хвост: высокий, с лентой, упруго изогнут
			var k := Vector3(0, H * 0.93, -z - t * 1.2)
			g.blob(k, Vector3(v * 2.6, v * 2.6, v * 1.6), TRIM, true)
			var ln := maxf(hl, 0.16) + H * 0.35
			for q: Array in [[0.0, 1.0, 0.42], [-0.34, 0.8, 0.28], [0.34, 0.86, 0.28]]:
				lock(g, k + Vector3(0, 0, -v * 2.0), k + Vector3(w * float(q[0]), H * 0.32, -0.22), k + Vector3(w * float(q[0]) * 1.4, -ln * float(q[1]), -0.13), w * float(q[2]))
		5:   # пучок
			var c := Vector3(0, H + t * 1.6, -z * 0.45)
			g.blob(c, Vector3(w * 0.5, w * 0.44, w * 0.5), HAIR)
			g.blob(c - Vector3(0, w * 0.36, 0), Vector3(w * 0.4, v * 0.8, w * 0.4), TRIM, true)
			lock(g, c, c + Vector3(w * 0.5, w * 0.3, 0), c + Vector3(w * 0.75, -w * 0.05, 0), w * 0.14)
		6, 8:
			for sx: float in [-1.0, 1.0]:
				if st == 6:   # косички: звенья, на конце лента
					var p := Vector3(sx * (w + t * 0.6), H * 0.22, -z * 0.15)
					var ln := maxf(hl, 0.12) + H * 0.2
					var n := maxi(3, int(ln / (v * 3.0)))
					for i in n:
						var f := float(i) / float(n)
						g.blob(p + Vector3(sx * v * (0.8 if i % 2 == 0 else 0.0), -ln * f, z * 0.2 * f), Vector3(v * 2.0, v * 1.7, v * 2.0) * (1.0 - 0.25 * f), HAIR_D if i % 2 == 1 else HAIR)
					g.blob(p + Vector3(0, -ln, z * 0.2), Vector3(v * 1.6, v, v * 1.6), TRIM, true)
					lock(g, p + Vector3(0, -ln - v, z * 0.2), p + Vector3(0, -ln - v * 2.0, z * 0.2), p + Vector3(sx * v, -ln - v * 4.0, z * 0.2), v * 1.5)
				else:   # два хвоста высоко по бокам
					var p := Vector3(sx * (w + t * 0.7), H * 0.8, -z * 0.35)
					g.blob(p, Vector3(v * 1.4, v * 1.7, v * 1.7), TRIM, true)
					var ln := maxf(hl, 0.18) + H * 0.5
					for q: Array in [[0.0, 1.0, 0.34], [0.35, 0.8, 0.22]]:
						lock(g, p + Vector3(sx * v, 0, 0), p + Vector3(sx * (0.12 + w * float(q[0])), v * 2.0, -v), p + Vector3(sx * (0.07 + w * float(q[0])), -ln * float(q[1]), 0.0), w * float(q[2]))
		7:   # вихры: крупные острые пряди вверх и назад
			for q: Array in [[-0.55, 0.95, 0.1, -1.0, 0.75, 0.1], [0.5, 0.95, 0.15, 0.95, 0.85, 0.2], [0.0, 1.0, 0.0, 0.2, 1.25, 0.1], [-0.25, 1.0, -0.4, -0.5, 1.15, -0.7],
					[0.35, 0.95, -0.5, 0.75, 1.0, -0.9], [0.0, 0.8, -0.8, 0.0, 0.85, -1.5], [-0.6, 0.65, -0.7, -1.2, 0.55, -1.2], [0.6, 0.6, -0.7, 1.2, 0.45, -1.2],
					[-0.3, 0.45, -0.85, -0.55, 0.12, -1.45], [0.3, 0.4, -0.85, 0.5, 0.08, -1.4]]:
				var p := Vector3(w * float(q[0]), H * float(q[1]), z * float(q[2]))
				var e := Vector3(w * float(q[3]) * 1.5, H * (float(q[4]) * 1.3 - 0.18) + t, z * float(q[5]) * 1.35)
				lock(g, p, p.lerp(e, 0.55) + Vector3(0, H * 0.12, 0), e, w * 0.42)
		9:   # растрёпанные: короткие пряди во все стороны
			for i in 16:
				var an := TAU * float(i) * 0.382
				var up := 1.0 - float(i) / 16.0 * 0.8
				var dir := Vector3(sin(an) * w, 0, cos(an) * z - z * 0.25)
				if dir.z > z * 0.3 and up < 0.75:
					continue
				var p := dir * (1.0 - up * 0.45) + Vector3(0, H * (0.25 + 0.75 * up), 0)
				lock(g, p * Vector3(0.9, 1, 0.9), p + dir * 0.4 + Vector3(0, H * 0.05, 0), p + dir * 0.72 + Vector3(0, H * (0.12 if i % 2 == 0 else -0.16), 0), w * 0.34)
	_tones(g, H, t, z)

# волосы вокруг головы сзади и с боков, от y1 вниз до y0
static func _curtain(g: VoxGrid, w: float, z: float, t: float, y1: float, y0: float, inward: float, v: float) -> void:
	var a := g.cell(Vector3(-w - t * 1.6, y0, -z - t * 1.6))
	var b := g.cell(Vector3(w + t * 1.6, y1, z * 0.45))
	for iy in range(a.y, b.y + 1):
		for iz in range(a.z, b.z + 1):
			for ix in range(a.x, b.x + 1):
				var p := g.pos(ix, iy, iz)
				var f := clampf((y1 - p.y) / maxf(y1 - y0, 0.01), 0.0, 1.0)
				var k := 1.0 + 0.12 * sin(f * PI) - inward * maxf(0.0, f - 0.7) * 6.0
				var r := pow(absf(p.x) / ((w + t) * k), 2.4) + pow(absf(p.z) / ((z + t) * k), 2.4)
				if r <= 1.0 and r > 0.5 and p.z < z * 0.42 and (iy > a.y or (ix / 2) % 2 == 0):
					g.vset(ix, iy, iz, HAIR_D if iy <= a.y + 1 else HAIR, false)

# блик-«ободок» на макушке и тень у корней снизу
static func _tones(g: VoxGrid, H: float, t: float, z: float) -> void:
	for q in g.fill:
		if g.g[q] != HAIR:
			continue
		var ix := q % g.w
		var iz := (q / g.w) % g.w
		var iy := q / (g.w * g.w)
		var p := g.pos(ix, iy, iz)
		var an := atan2(p.x, p.z)
		var y := p.y / H + 0.05 * sin(an * 9.0)
		if y > 0.86 and y < 0.97 and p.z > -z * 0.7:
			g.g[q] = HAIR_L
		elif y < 0.12 or (absf(an) > 1.2 and absf(sin(an * 6.0)) < 0.13 + 0.05 * sin(an * 5.0) and p.y < H * (0.68 + 0.14 * sin(an * 3.0))):   # низ и бороздки между прядями
			g.g[q] = HAIR_D
