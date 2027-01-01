class_name IconVox
extends RefCounted
## ИКОНКИ ВЕЩЕЙ ИЗ КУБИКОВ: модель models/icons/<имя>.vox или пиксельная картинка → картинка в 3/4. Настройки — config/icons.tres.
## Каждая иконка рисуется один раз, в фоновом потоке, и дальше это обычная картинка: кадров она не стоит.
## Та же модель фигурой в руках и в мире — icon_body.gd.
## Есть у вещи настоящая модель и стоит галочка fine — вместо кубиков снимается она (icon_fine.gd).
## Пока она рисуется (первые кадры), в той же картинке видна прежняя пиксельная.
##
## Перекраска (редкость, стихия): первые 16 цветов палитры — «краски» с буквами SLOTS, следующие 16 — они же темнее,
## ещё 16 — светлее. Буквы те же, что у пиксельных картинок (ключ "ov" вещи). Цвета с 49-го не перекрашиваются.

const DIR := "res://models/icons/"
const SLOTS := "WBGHROLDYISCPKEF"
const DARK := 0.72          # те же числа — в tools/icon_models.py
const LIGHT := 0.3
const PIC_MAX := 48         # картинка крупнее не разбирается на кубики, а показывается как есть

const STAND := ["prascha", "knut", "metatelnye_nozhi"]   # оружие, которое по диагонали не кладём

# отпечатки картинок-заготовок (print_of): пока картинка та же, показывается модель
const OURS := {"glowstick.png": 2576123516, "arrows.png": 1560348748, "bomb.png": 2251928678, "potion.png": 3200925678, "shield.png": 29623220, "sword.png": 3175576929,
	"torch.png": 4227371276, "crate.png": 1413325716, "craft/cactus.png": 2570957059, "craft/chay.png": 193821336, "craft/chay_t.png": 2923288569,
	"craft/hide.png": 984097731, "craft/hleb.png": 1748104108, "craft/kasha.png": 1238338273, "craft/kisel.png": 2611443926, "craft/lepyoshki.png": 372258054, "craft/meat.png": 1819513067,
	"craft/pirog.png": 2667955652, "craft/pohlebka.png": 3568347835, "craft/ragu.png": 1450361543, "craft/root.png": 395452105, "craft/snowberry.png": 3717599600,
	"craft/treat.png": 3580065280, "craft/varenye.png": 3158752196, "craft/zharkoe.png": 1331256338}

static var _own := {}       # картинка → перерисована ли она
static var _defs: IconsDef
static var _made := {}      # ключ → {tex: ImageTexture, path, pic: Image, ov, n: номер заказа}
static var _files := {}     # имя файла без .vox → время изменения
static var _listed := false

static func def() -> IconsDef:
	if _defs == null:
		_defs = load("res://config/icons.tres") as IconsDef if ResourceLoader.exists("res://config/icons.tres") else null
		if _defs == null:
			_defs = IconsDef.new()
	return _defs

static func has_model(nm: String) -> bool:
	if not _listed:
		_files = _scan()
		_listed = true
	return _files.has(nm)

static func _scan() -> Dictionary:
	var out := {}
	for f: String in FileWatch.files(DIR):
		if f.get_extension() == "vox" and not f.begins_with("_"):
			out[f.get_basename()] = FileWatch.time(DIR + f)
	for f: String in FileWatch.files(AnimeGear.DIR):      # есть только настоящая модель, без кубиков
		var nm := f.trim_suffix(".import").get_basename()
		if f.contains(".glb") and not out.has(nm):
			out[nm] = 0
	return out

## иконка по первому имени из names, для которого есть модель; нет ни одного — кубики из картинки pic.
## own — картинка pic нарисована взамен нашей: она важнее модели.
static func icon(names: Array, ov: Dictionary, pic: Texture2D, own := false) -> Texture2D:
	var d := def()
	if not d.enabled:
		return pic
	var path := ""
	if not own:
		for nm: String in names:
			if nm != "" and has_model(nm):
				path = nm
				break
	if path == "" and (pic == null or d.own_flat or pic.get_width() > PIC_MAX or pic.get_height() > PIC_MAX):
		return pic
	var key := path + "|" + str(ov) if path != "" else "pic|%d" % pic.get_rid().get_id()
	if _made.has(key):
		return _made[key]["tex"]
	var img: Image = null
	if pic != null:
		img = pic.get_image()
		if img != null:
			img = img.duplicate()
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(_stub(null, d.pixels))      # пусто, пока рисуется: прежняя пиксельная картинка мелькала бы
	tex.set_meta("vox_icon", true)
	if pic != null:   # имя прежней картинки: по нему ищется свой рисунок для «Всё в пикселях»
		tex.resource_name = pic.resource_path.get_file().get_basename() if pic.resource_path != "" else pic.resource_name
	var b := IconBody.new()   # фигура для мира: соберётся, когда понадобится (body)
	b.path = path
	b.pic = img
	b.ov = ov.duplicate()
	tex.set_meta("body", b)
	# картинка держится в "src": пока она жива, её номер (ключ) не достанется другой
	_made[key] = {"tex": tex, "path": path, "pic": img, "src": pic, "ov": ov.duplicate(), "n": 0}
	_order(key)
	return tex

## та же вещь фигурой из кубиков — для рук и мира (icon_body.gd). null — картинка плоская: иконки выключены или она такой нарисована
static func body(tex: Texture2D) -> IconBody:
	if tex == null or not tex.has_meta("body"):
		return null
	var b: IconBody = tex.get_meta("body")
	if b._n == 0:
		b.order()
	return b

static func cells_of(path: String, pic: Image, ov: Dictionary) -> Dictionary:
	if path != "" and (pic == null or ResourceLoader.exists(DIR + path + ".vox") or FileAccess.file_exists(DIR + path + ".vox")):
		return _model(DIR + path + ".vox", ov)
	return _from_pic(pic) if pic != null else {}

## картинку PNG перерисовали (или положили новую) взамен нашей заготовки, для которой есть модель: тогда она важнее модели
static func redrawn(pic: Texture2D) -> bool:
	if pic == null or not pic.resource_path.begins_with("res://"):
		return false   # картинка из кода
	var p := pic.resource_path.trim_prefix("res://sprites/")
	if not _own.has(p):
		_own[p] = not OURS.has(p) or OURS[p] != print_of(pic)
	return _own[p]

static func print_of(pic: Texture2D) -> int:
	var img := pic.get_image()
	if img == null:
		return 0
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	var a := PackedInt32Array([img.get_width(), img.get_height()])
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			a.append(c.to_rgba32() if c.a > 0.5 else 0)
	return hash(a)

## вписать иконку в рамку: своё сглаживание для кубиков, чёткие точки для пиксельных картинок
static func put(tr: TextureRect, tex: Texture2D) -> void:
	tr.texture = tex
	tr.texture_filter = filter(tex)

static func filter(tex: Texture2D) -> CanvasItem.TextureFilter:
	return CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if tex != null and tex.has_meta("vox_icon") else CanvasItem.TEXTURE_FILTER_NEAREST

## поменяли config/icons.tres — все готовые иконки перерисовать (сами картинки остаются теми же, окна обновлять не надо)
static func redraw() -> void:
	for key: String in _made:
		_order(key)
		_rebody(key)

## поменяли свет аниме-вещей (config/anime.tres) — переснять те, что с настоящей моделью
static func relight() -> void:
	for key: String in _made:
		if IconFine.on(_made[key]["path"]):
			_order(key)

static func _rebody(key: String) -> void:
	var b: IconBody = (_made[key]["tex"] as Texture2D).get_meta("body")
	if b._n > 0:
		b.order()

## модель поправили или добавили (запуск из редактора, раз в секунду). true — появились или пропали файлы
static func watch() -> bool:
	if not _listed:
		return false
	var now := _scan()
	if now == _files:
		return false
	var was := _files
	_files = now
	if now.keys() != was.keys():
		_own.clear()
		_made.clear()   # у вещи могла появиться своя модель: подобрать заново
		return true
	for key: String in _made:
		var p: String = _made[key]["path"]
		if p != "" and now[p] != was[p]:
			_order(key)
			_rebody(key)
	return false

# ───── ФОНОВЫЙ ПОТОК ─────

static func _order(key: String) -> void:
	var m: Dictionary = _made[key]
	m["n"] = int(m["n"]) + 1
	var d := def().duplicate() as IconsDef   # поток не должен видеть правку на середине
	var id := [0]
	var n: int = m["n"]
	var path: String = m["path"]
	var pic: Image = m["pic"]
	var ov: Dictionary = m["ov"]
	var lay := lies(path)
	if IconFine.on(path):
		var fresh := func() -> bool: return _made.has(key) and int(_made[key]["n"]) == n
		IconFine.shoot(path, ov, d, fresh, func(shot: Image) -> void:
			if not fresh.call():
				return
			id[0] = WorkerThreadPool.add_task(func() -> void:
				var img := IconFine.finish(shot, d) if shot != null else draw(cells_of(path, pic, ov), d, lay)
				_ready.call_deferred(key, n, img, id), false, "иконка"))
		return
	id[0] = WorkerThreadPool.add_task(func() -> void:
		var img := draw(cells_of(path, pic, ov), d, lay)
		_ready.call_deferred(key, n, img, id), false, "иконка")

static func _ready(key: String, n: int, img: Image, id: Array) -> void:
	WorkerThreadPool.wait_for_task_completion(int(id[0]))
	if not _made.has(key) or int(_made[key]["n"]) != n:
		return
	if img == null:      # не нарисовалась: лучше прежняя картинка, чем пустая ячейка
		if _made[key]["pic"] == null:
			return
		img = _stub(_made[key]["pic"], def().pixels)
	var tex: ImageTexture = _made[key]["tex"]
	if tex.get_width() == img.get_width():
		tex.update(img)
	else:
		tex.set_image(img)

## модели оружия из config/loot: держатся и лежат, как мечи и топоры (заполняет 12s3_loot.gd)
static var lie := {}

## длинная вещь — по диагонали ячейки: всё оружие и то, что само вытянуто в палку (см. draw)
static func lies(nm: String) -> bool:
	return nm == "builder" or lie.has(nm) or (not STAND.has(nm) and ResourceLoader.exists("res://config/weapons/%s.tres" % nm))

static func _stub(img: Image, px: int) -> Image:
	var out := Image.create(px, px, false, Image.FORMAT_RGBA8)
	if img != null and not img.is_empty():
		var c: Image = img.duplicate()
		var k := maxi(1, px / maxi(c.get_width(), c.get_height()))
		c.resize(c.get_width() * k, c.get_height() * k, Image.INTERPOLATE_NEAREST)
		out.blit_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), (Vector2i(px, px) - c.get_size()) / 2)
	out.generate_mipmaps()
	return out

# ───── КУБИКИ: Vector3i(вправо, вглубь, вверх) → Color, как в MagicaVoxel ─────

static func _model(path: String, ov: Dictionary) -> Dictionary:
	var v := VoxFile.read(path)
	if v.has("error"):
		push_warning("Иконка %s: %s" % [path, v["error"]])
		return {}
	var pal: Array[Color] = v["palette"]
	var cols: Array[Color] = pal.duplicate()
	for i in SLOTS.length():
		if ov.has(SLOTS[i]):
			var c: Color = ov[SLOTS[i]]
			c.a = 1.0
			cols[1 + i] = c
			cols[17 + i] = Color(c.r * DARK, c.g * DARK, c.b * DARK)
			cols[33 + i] = c.lerp(Color.WHITE, LIGHT)
	var out := {}
	for o: Dictionary in v["objects"]:
		if bool(o["hidden"]):
			continue
		var cells: Dictionary = o["cells"]
		for p: Vector3i in cells:
			out[p] = cols[int(cells[p])]
	return out

# пиксельная картинка → фигура: к середине толще. Тёмный контур рисунка убирается, у иконки своя обводка
static func _from_pic(img: Image) -> Dictionary:
	var px := {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				px[Vector2i(x, -y)] = Color(c.r, c.g, c.b)
	var inner := {}
	for p: Vector2i in px:
		if (px[p] as Color).get_luminance() > 0.12 or not _edge(px, p):
			inner[p] = px[p]
	if inner.size() * 5 > px.size() * 2:
		px = inner
	var out := {}
	var left := px.duplicate()
	var r := 1
	while not left.is_empty():
		var rim: Array[Vector2i] = []
		for p: Vector2i in left:
			if _edge(left, p):
				rim.append(p)
		for p in rim:
			var h := mini(r, 3)
			for z in range(1 - h, h + 1):
				out[Vector3i(p.x, z, p.y)] = px[p]
			left.erase(p)
		r += 1
	return out

static func _edge(px: Dictionary, p: Vector2i) -> bool:
	return not (px.has(p + Vector2i.LEFT) and px.has(p + Vector2i.RIGHT) and px.has(p + Vector2i.UP) and px.has(p + Vector2i.DOWN))

# ───── РИСОВАНИЕ ─────

## Все кубики одинаковы и видны под одним углом, поэтому грань рисуется готовым набором строк; порядок — от дальних к ближним.
static func draw(cells: Dictionary, d: IconsDef, lay := false) -> Image:
	if cells.is_empty():
		return null
	var px := d.pixels
	var big := px * 2   # рисуется вдвое крупнее и уменьшается: ровные края
	var lo := Vector3i.MAX
	var hi := Vector3i.MIN
	for p: Vector3i in cells:
		lo = lo.min(p)
		hi = hi.max(p)
	var size := hi - lo + Vector3i.ONE
	lay = lay or size.z > int(2.3 * maxi(size.x, size.y))
	var b := view(d, lay)
	# оси модели (вправо, вглубь, вверх) на экране: x — вправо, y — вверх, z — к зрителю
	var ax: Array[Vector3] = [b * Vector3.RIGHT, b * Vector3.FORWARD, b * Vector3.UP]
	var half := Vector2(absf(ax[0].x) + absf(ax[1].x) + absf(ax[2].x), absf(ax[0].y) + absf(ax[1].y) + absf(ax[2].y)) * 0.5
	var pts: Array[Vector3i] = []
	var order := PackedFloat64Array()
	var a0 := Vector2(INF, INF)
	var a1 := -a0
	for p: Vector3i in cells:
		if cells.has(p + Vector3i(1, 0, 0)) and cells.has(p - Vector3i(1, 0, 0)) and cells.has(p + Vector3i(0, 1, 0)) \
				and cells.has(p - Vector3i(0, 1, 0)) and cells.has(p + Vector3i(0, 0, 1)) and cells.has(p - Vector3i(0, 0, 1)):
			continue   # внутри, не виден
		var v := ax[0] * p.x + ax[1] * p.y + ax[2] * p.z
		order.append(roundf((v.z + 1000.0) * 1000.0) * 1048576.0 + pts.size())   # глубина и номер одним числом: сортировка без своей функции
		pts.append(p)
		a0 = a0.min(Vector2(v.x, -v.y))
		a1 = a1.max(Vector2(v.x, -v.y))
	order.sort()
	a0 -= half
	a1 += half
	var rim := d.outline * 2.0
	var k := minf((big * d.fill - rim * 2.0) / maxf(a1.x - a0.x, a1.y - a0.y), big / 9.0)
	var mid := Vector2(big, big) * 0.5 - (a0 + a1) * 0.5 * k
	var light := Vector3(-0.42, 0.78, 0.46).normalized()
	var faces: Array[Dictionary] = []
	for i in 6:
		var s := 1 if i < 3 else -1
		var n := ax[i % 3] * s
		if n.z < 0.02:
			continue
		var nv := Vector3i.ZERO
		nv[i % 3] = s
		var tu := Vector3i.ZERO
		var tv := Vector3i.ZERO
		tu[(i + 1) % 3] = 1
		tv[(i + 2) % 3] = 1
		var lit := clampf(n.dot(light), 0.0, 1.0)
		var f := d.bright * (1.0 - d.contrast * (1.0 - lit))
		var tone := Color(0.9, 0.93, 1.1).lerp(Color(1.05, 1.01, 0.94), lit) * f   # тень холоднее, свет теплее
		faces.append({"n": nv, "t": [tu, -tu, tv, -tv], "tone": tone,
			"rows": _rows(n * 0.5, ax[(i + 1) % 3] * 0.5, ax[(i + 2) % 3] * 0.5, k)})
	var img := Image.create(big, big, false, Image.FORMAT_RGBA8)
	for o in order:
		var p := pts[int(fmod(o, 1048576.0))]
		var base: Color = cells[p]
		var v := ax[0] * p.x + ax[1] * p.y + ax[2] * p.z
		var at := Vector2i((Vector2(v.x, -v.y) * k + mid).round())
		var sp := 1.0 + (float(hash(p) & 255) / 127.5 - 1.0) * d.speckle
		for f: Dictionary in faces:
			var q: Vector3i = p + f["n"]
			if cells.has(q):
				continue
			var sh := sp
			for t: Vector3i in f["t"]:
				if cells.has(q + t):
					sh -= 0.16 * d.corners
				elif not cells.has(p + t):
					sh += 0.05 * d.corners
			var tone: Color = f["tone"]
			var c := Color(minf(base.r * tone.r * sh, 1.0), minf(base.g * tone.g * sh, 1.0), minf(base.b * tone.b * sh, 1.0))
			for r: Rect2i in f["rows"]:
				img.fill_rect(Rect2i(r.position + at, r.size), c)
	return outlined(img, d)

## поворот вещи на иконке; lay — длинная, лежит по диагонали
static func view(d: IconsDef, lay: bool) -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(d.above)) * Basis(Vector3.UP, deg_to_rad(d.turn * (0.6 if lay else 1.0))) * Basis(Vector3.BACK, -deg_to_rad(d.lean if lay else 0.0))

## обводка и уменьшение вдвое: img — картинка 2×pixels
static func outlined(img: Image, d: IconsDef) -> Image:
	var px := d.pixels
	var big := px * 2
	var rim := d.outline * 2.0
	if rim > 0.0:
		var ink := Image.create(big, big, false, Image.FORMAT_RGBA8)
		ink.fill(d.outline_color)
		var out := Image.create(big, big, false, Image.FORMAT_RGBA8)
		var all := Rect2i(0, 0, big, big)
		for i in 12:
			out.blit_rect_mask(ink, img, all, Vector2i((Vector2.from_angle(i * TAU / 12.0) * rim).round()))
		out.blend_rect(img, all, Vector2i.ZERO)
		img = out
	img.resize(px, px, Image.INTERPOLATE_BILINEAR if rim <= 0.0 else Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	return img

# строки точек, закрывающие грань кубика; чуть шире, чтобы между соседями не было щелей
static func _rows(n: Vector3, u: Vector3, v: Vector3, k: float) -> Array[Rect2i]:
	var q := PackedVector2Array()
	for c: Vector3 in [n - u - v, n + u - v, n + u + v, n - u + v]:
		q.append(Vector2(c.x, -c.y) * k)
	var y0 := INF
	var y1 := -INF
	for c in q:
		y0 = minf(y0, c.y)
		y1 = maxf(y1, c.y)
	var out: Array[Rect2i] = []
	for y in range(floori(y0), ceili(y1)):
		var yc := clampf(y + 0.5, y0, y1)
		var x0 := INF
		var x1 := -INF
		for i in 4:
			var a := q[i]
			var b := q[(i + 1) % 4]
			if (a.y <= yc) == (b.y <= yc) and not is_equal_approx(a.y, yc) and not is_equal_approx(b.y, yc):
				continue
			var x := a.x if is_equal_approx(a.y, b.y) else lerpf(a.x, b.x, clampf((yc - a.y) / (b.y - a.y), 0.0, 1.0))
			x0 = minf(x0, x)
			x1 = maxf(x1, x)
		if x1 >= x0:
			var l := floori(x0 - 0.2)
			out.append(Rect2i(l, y, maxi(1, ceili(x1 + 0.2) - l), 1))
	return out
