@tool
class_name AnimeGear
extends RefCounted
## АНИМЕ-ВЕЩИ НА ГЕРОЕ ИЗ ФАЙЛА (VrmHero): models/anime_gear/<модель иконки>.glb — свои модели поверх героя, не части VRoid.
## Сшиты по одной мерке (REF), а на другого героя садятся по его телу: мерка снимается с кожи и костей.
## Что закрыто бронёй (COVER), того под ней нет: рубаха, пояса и волосы сквозь металл не лезут.
## Узлы в файле: chest, spine, hips, head, forearm_L, hand_L, shin_L, foot_L… и вспомогательные: pad — наплечник, elbow — локоть,
## knee — колено, tas — пластина на бедре, skirt — юбка. Собирает файлы tools/anime_gear/make.py; можно править в Blender.

const DIR := "res://models/anime_gear/"
# узел → кость человека
const BONE := {"chest": "upperChest", "spine": "spine", "hips": "hips", "head": "head", "mane": "head", "forearm": "LowerArm", "hand": "Hand", "shin": "LowerLeg", "foot": "Foot"}
# вспомогательная кость: чей сустав и какая доля его поворота
const HELP := {"pad": ["UpperArm", 0.5], "elbow": ["LowerArm", 0.5], "knee": ["LowerLeg", 0.5], "tas": ["UpperLeg", 0.75]}
# мягкие узлы: гнутся по телу сразу за несколькими костями. coat — туловище и полы, cape — накидка, sleeve_L — рукав, boot_L — сапог
const SOFT := {"coat": true, "cape": true, "mantle": true, "sleeve": true, "boot": true}
# что прячется: место тела, от, до (место по мерке: туловище, ноги, голова — высота; рука — 0…1 плечо, 1…2 предплечье), что: all — всё, body — всё, кроме ремней и шарфа, cloth — одежда и вещи, extra — рубаха и вещи. Нога и рука уходят ВНУТРЬ вещи: прятать их ниже её края
const COAT := [["torso", 0.80, 1.255, "all"], ["torso", 1.25, 1.5, "top"], ["torso", 0.6, 0.93, "cloth"], ["leg", 0.74, 0.95, "all"], ["leg", 0.6, 0.95, "extra"], ["arm", -1.0, 1.8, "all"], ["arm", 1.7, 2.0, "cloth"], ["arm", 1.7, 2.0, "extra"], ["hand", 0.0, 1.0, "extra"]]
# короткая куртка: штаны из-под неё видны
const JACKET := [["torso", 0.97, 1.255, "all"], ["torso", 0.6, 1.0, "top"], ["torso", 0.6, 1.2, "extra"], ["torso", 1.25, 1.5, "top"], ["torso", 0.6, 1.0, "cloth"], ["leg", 0.815, 0.95, "cloth"], ["leg", 0.6, 0.95, "top"], ["leg", 0.6, 0.95, "extra"], ["arm", -1.0, 1.8, "all"], ["arm", 1.7, 2.0, "cloth"], ["arm", 1.7, 2.0, "extra"], ["hand", 0.0, 1.0, "extra"]]
# совсем короткая: виден и пояс штанов
const CROP := [["torso", 0.97, 1.255, "all"], ["torso", 0.6, 1.0, "top"], ["torso", 0.6, 1.2, "extra"], ["torso", 1.25, 1.5, "top"], ["torso", 0.93, 1.0, "cloth"], ["leg", 0.6, 0.95, "top"], ["leg", 0.6, 0.95, "extra"], ["arm", -1.0, 1.8, "all"], ["arm", 1.7, 2.0, "cloth"], ["arm", 1.7, 2.0, "extra"], ["hand", 0.0, 1.0, "extra"]]
const LOW := [["leg", -1.0, 0.10, "all"], ["leg", 0.0, 0.47, "cloth"], ["foot", 0.0, 1.0, "all"]]
const HAT := [["head", 1.44, 3.0, "extra"]]
const COVER := {
	"armor": [["torso", 0.925, 1.215, "all"], ["torso", 1.2, 1.265, "body"], ["torso", 1.26, 1.5, "top"], ["torso", 0.6, 0.93, "cloth"], ["leg", 0.6, 0.95, "extra"], ["arm", -1.0, 0.42, "all"], ["arm", 1.38, 2.0, "all"], ["hand", 0.0, 1.0, "all"]],
	"greaves": [["leg", -1.0, 0.33, "all"], ["leg", 0.3, 0.47, "cloth"], ["foot", 0.0, 1.0, "all"]],
	"helmet": [["head", 1.44, 3.0, "extra"]],
	# одежда с рукавами: низ куртки — по длине вещи
	"padded": JACKET, "tulup": COAT, "lt_dozhdevik": COAT, "lt_mantiya": COAT, "lt_mundir": JACKET, "lt_pancir": JACKET, "lt_shuba": COAT, "lt_kurtka": CROP, "lt_pustota": COAT, "lt_zarya_laty": JACKET, "lt_zarya_plashch": [],
	"mail": [["torso", 0.80, 1.255, "all"], ["torso", 1.25, 1.5, "top"], ["torso", 0.6, 0.93, "cloth"], ["leg", 0.6, 0.95, "extra"], ["arm", -1.0, 0.9, "all"]],
	"nakidka": [["torso", 1.02, 1.5, "extra"], ["torso", 0.6, 0.945, "extra"], ["leg", 0.8, 1.0, "extra"], ["torso", 1.13, 1.5, "top"], ["torso", 1.12, 1.29, "body"], ["arm", -1.0, 0.42, "all"]],
	"lt_tina": [["torso", 1.02, 1.5, "extra"], ["torso", 0.6, 0.945, "extra"], ["leg", 0.8, 1.0, "extra"], ["torso", 1.13, 1.5, "top"], ["torso", 1.12, 1.29, "body"], ["arm", -1.0, 0.42, "all"]],
	# обувь: своя прячется вся, нога уходит внутрь (прятать кожу ниже края вещи)
	"boots": [["leg", -1.0, 0.30, "all"], ["leg", 0.28, 0.47, "cloth"], ["foot", 0.0, 1.0, "all"]],
	"swift_boots": [["leg", -1.0, 0.30, "all"], ["leg", 0.28, 0.47, "cloth"], ["foot", 0.0, 1.0, "all"]],
	"lt_motylek": [["leg", -1.0, 0.30, "all"], ["leg", 0.28, 0.47, "cloth"], ["foot", 0.0, 1.0, "all"]],
	"valenki": [["leg", -1.0, 0.30, "all"], ["leg", 0.28, 0.47, "cloth"], ["foot", 0.0, 1.0, "all"]],
	"lt_zarya_sapogi": [["leg", -1.0, 0.36, "all"], ["leg", 0.28, 0.52, "cloth"], ["foot", 0.0, 1.0, "all"]],
	"lt_galoshi": [["leg", -1.0, 0.20, "all"], ["leg", 0.0, 0.47, "cloth"], ["foot", 0.0, 1.0, "all"]],
	"lt_koshki": [["leg", -1.0, 0.24, "all"], ["leg", 0.0, 0.47, "cloth"], ["foot", 0.0, 1.0, "all"]],
	"lt_kedy": LOW, "lt_lasty": LOW, "lt_tapki": LOW,
	# шапки: прячется заколка и прочее в волосах
	"hood": HAT, "kettle_hat": HAT, "ushanka": HAT, "lt_kaska": HAT, "lt_kastryulya": HAT, "lt_ochki": HAT, "lt_protivogaz": HAT, "lt_roga": HAT, "lt_solomennaya": HAT, "lt_venok": [], "lt_maska": []}
const NECK := {"lt_zarya_laty": true, "tulup": true, "nakidka": true, "lt_tina": true, "lt_pustota": true, "lt_dozhdevik": true, "lt_mantiya": true, "lt_mundir": true, "lt_shuba": true}      # свой воротник: шарф героя убирается
# волосы приминаются под купол: край шапки спереди, сбоку, сзади (высота по мерке)
const HELM := {"helmet": [], "hood": [1.545, 1.28, 1.26], "kettle_hat": [1.515, 1.515, 1.515], "ushanka": [1.507, 1.46, 1.46], "lt_kaska": [1.51, 1.51, 1.51], "lt_kastryulya": [1.514, 1.514, 1.514],
	"lt_ochki": [1.515, 1.37, 1.41], "lt_roga": [1.515, 1.445, 1.435], "lt_solomennaya": [1.518, 1.518, 1.518]}
const CALM := {"lt_zarya_plashch": true}     # глубокие складки: без светлого края, иначе по ним идут белые полосы
const GLOVE := {"armor": true}     # на кистях перчатки: своя сетка по руке героя
const WIDE := {"lt_zarya_laty": 0.14, "armor": 0.16, "mail": 0.08, "padded": 0.05, "tulup": 0.16, "lt_dozhdevik": 0.14, "lt_mantiya": 0.16, "lt_mundir": 0.14, "lt_pancir": 0.12, "lt_shuba": 0.2, "lt_kurtka": 0.03, "nakidka": 0.05, "lt_tina": 0.07, "lt_pustota": 0.16}      # юбка и пластины широкие: опущенные руки дальше от бока, рад

# мелкое оружие: из кубиков оно было великовато
const SMALL := {"metatelnye_nozhi": 0.42, "prascha": 0.6, "lt_rogatka": 0.5, "knut": 0.75, "kinzhal": 0.8, "lt_piyavka": 0.8, "lt_led_klyk": 0.8, "kisten": 0.8, "lt_slizkisten": 0.8}
# что перекрашивается целиком (красное в маске ≥ 0.8): вещь → буква краски, как у иконок
const DYE := {"potion": "L", "glowstick": "O"}
const PALM := Vector3(0.018, -0.075, 0.0)  # ладонь правой руки от запястья

static var _files := {}      # имя → {stamp, nodes, tex, mask}
static var _body := {}       # файл героя → мерка и разметка вершин
static var _cut := {}        # герой + надетое → сетки без закрытого
static var _mats := {}

static func has(nm: String) -> bool:
	return ResourceLoader.exists(DIR + nm + ".glb")

## насколько ещё отвести руки: по самой широкой вещи
static func wide(list: Array) -> float:
	var o := 0.0
	for w: Dictionary in list:
		o = maxf(o, WIDE.get(w["model"], 0.0) if has(w["model"]) else 0.0)
	return o

static func reset() -> void:
	_files.clear()
	_body.clear()
	_cut.clear()
	_mats.clear()
	_necks.clear()
	_slim.clear()
	_backs.clear()

## выбросить из памяти: надетому это не мешает, понадобится — прочитается снова
static func forget(nm: String) -> void:
	_files.erase(nm)
	for k: String in _mats.keys():
		if k.begins_with(nm + "|"):
			_mats.erase(k)

static func _file(nm: String) -> Dictionary:
	if _files.has(nm):
		return _files[nm]
	var root := (load(DIR + nm + ".glb") as PackedScene).instantiate()
	var o := {"nodes": {}}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		o["nodes"][String(mi.name)] = mi.mesh
		var m := mi.mesh.surface_get_material(0) as BaseMaterial3D
		if m != null:
			o["tex"] = m.albedo_texture
			o["mask"] = m.metallic_texture if m.metallic_texture != null else m.roughness_texture
	root.free()
	_files[nm] = o
	return o

static func material(nm: String, ov := {}) -> ShaderMaterial:
	var dye: Variant = ov.get(DYE[nm]) if DYE.has(nm) else null
	var key := "%s|%s|%s" % [nm, ov.get("W", ""), dye if dye != null else ""]
	if not _mats.has(key):
		var f := _file(nm)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/gear_toon.gdshader")
		m.set_shader_parameter("tex", f["tex"])
		m.set_shader_parameter("mask", f["mask"])
		var c := AnimeBody.conf()
		m.set_shader_parameter("rim", c.rim)
		m.set_shader_parameter("soft", c.soft)
		m.set_shader_parameter("look", c.look)
		if ov.has("W"):      # редкость: сталь чуть окрашена
			var w: Color = ov["W"]
			m.set_shader_parameter("steel", Color.WHITE.lerp(w / maxf(w.v, 0.01), 0.4))
		if CALM.has(nm):
			m.set_shader_parameter("border", 0.0)
		if dye != null:
			var c2: Color = dye
			m.set_shader_parameter("dye", Color(c2.r, c2.g, c2.b, 1.0))
		_mats[key] = m
	return _mats[key]

## свет и край поменяли в пульте (зовёт VrmHero.relight)
static func relight() -> void:
	var c := AnimeBody.conf()
	for m: ShaderMaterial in _mats.values():
		m.set_shader_parameter("rim", c.rim)
		m.set_shader_parameter("soft", c.soft)
		m.set_shader_parameter("look", c.look)

## оружие или щит в руке: сетка и материал; пусто — такой аниме-модели нет. Начало координат сетки — ладонь
static func weapon(nm: String, ov := {}) -> Dictionary:
	if nm == "" or not has(nm):
		return {}
	var f := _file(nm)
	return {"mesh": f["nodes"].values()[0], "mat": material(nm, ov)}

## сетка вещи → место и размер прежней модели из кубиков (size — её размер)
static func fit(nm: String, mesh: Mesh, size: Vector3) -> Transform3D:
	var b := mesh.get_aabb()
	var k := maxf(size.x, size.y) / maxf(maxf(b.size.x, b.size.y), 0.001) * float(SMALL.get(nm, 1.0))
	return Transform3D(Basis.from_scale(Vector3.ONE * k), -b.get_center() * k)

const THICK := 0.022      # толще (полутолщина, м) рукоять в кулак не помещается: под рукой она уже
static var _slim := {}

## оружие с толстым древком: сетка, у которой под ладонью перехват по руке. k — метров мира в единице сетки
static func slim(mesh: Mesh, k: float) -> Mesh:
	var r := float(neck(mesh, true)["r"]) * k
	if r <= THICK:
		return mesh
	var key := "%d|%.3f" % [mesh.get_rid().get_id(), k]
	if _slim.has(key):
		return _slim[key]
	var out := ArrayMesh.new()
	out.resource_name = mesh.resource_name
	var thin := THICK / r
	for s in mesh.get_surface_count():
		var arr := _finer(mesh.surface_get_arrays(s), 0.2 / k, 0.035 / k)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			var p := v[i]
			var w := 1.0 - smoothstep(0.07, 0.2, absf(p.y) * k)      # полностью — под ладонью, дальше плавно сходит на нет
			w *= 1.0 - smoothstep(1.6, 2.6, Vector2(p.x, p.z).length() * k / r)      # гарда и прочее в стороне — как были
			var q := lerpf(1.0, thin, w)
			v[i] = Vector3(p.x * q, p.y, p.z * q)
		arr[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(s, mesh.surface_get_material(s))
	_slim[key] = out
	return out

# длинные грани древка режутся поперёк (около ладони, |y| < zone, куски не длиннее step): иначе сужать нечего — точки только на концах
static func _finer(arr: Array, zone: float, step: float) -> Array:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv := PackedVector2Array()
	if arr[Mesh.ARRAY_TEX_UV] != null:
		uv = arr[Mesh.ARRAY_TEX_UV]
	uv.resize(v.size())
	var todo := PackedInt32Array()
	if arr[Mesh.ARRAY_INDEX] != null:
		todo = arr[Mesh.ARRAY_INDEX]
	else:
		todo = PackedInt32Array(range(v.size()))
	var done := PackedInt32Array()
	var mids := {}      # ребро → его середина, одна на обе грани
	while not todo.is_empty():
		var t := [todo[-3], todo[-2], todo[-1]]
		todo.resize(todo.size() - 3)
		var worst := -1
		var far := step
		for e in 3:
			var a := v[t[e]].y
			var b := v[t[(e + 1) % 3]].y
			if absf(a - b) > far and minf(a, b) < zone and maxf(a, b) > -zone:
				far = absf(a - b)
				worst = e
		if worst < 0:
			done.append_array(t)
			continue
		var i: int = t[worst]
		var j: int = t[(worst + 1) % 3]
		var o: int = t[(worst + 2) % 3]
		var key := Vector2i(mini(i, j), maxi(i, j))
		if not mids.has(key):
			mids[key] = v.size()
			v.append((v[i] + v[j]) * 0.5)
			n.append((n[i] + n[j]).normalized())
			uv.append((uv[i] + uv[j]) * 0.5)
		var m: int = mids[key]
		todo.append_array([i, m, o, m, j, o])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_INDEX] = done
	return out

static var _backs := {}

## изнанка щита посередине, где рука: насколько она позади начала координат (в единицах сетки, со знаком)
static func back(mesh: Mesh) -> float:
	var id := mesh.get_rid().get_id()
	if not _backs.has(id):
		var b := mesh.get_aabb()
		var c := b.get_center()
		var z := INF
		for s in mesh.get_surface_count():
			for p: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				if absf(p.x - c.x) < b.size.x * 0.22 and absf(p.y - c.y) < b.size.y * 0.22:
					z = minf(z, p.z)
		_backs[id] = z if z < INF else b.position.z
	return _backs[id]

static var _necks := {}      # сетка → за что её берут

## за что вещь берут рукой: {"at": точка в осях сетки, "r": полутолщина там}. Оружие — у начала координат (там ладонь),
## прочее — за самое тонкое место в верхней половине: склянку — за горлышко, палку — за середину. top — верх: за него берут то, что в кулак не лезет
const FEW := 0.06
static func neck(mesh: Mesh, weapon_: bool) -> Dictionary:
	var b := mesh.get_aabb()
	var id := [mesh.get_rid().get_id(), b.size]      # модель из кубиков наполняется заново в той же сетке
	if _necks.has(id):
		return _necks[id]
	const N := 12
	var lo: Array[Vector2] = []
	var hi: Array[Vector2] = []
	lo.resize(N)
	hi.resize(N)
	lo.fill(Vector2.INF)
	hi.fill(-Vector2.INF)
	var near := 0.03 * b.size.y
	var much := PackedFloat32Array()      # сколько поверхности в полосе: искра над углём и капля над слизью — ещё не вещь
	much.resize(N)
	var pts := PackedVector3Array()
	var mid := b.get_center()
	var top := Vector3.INF
	var wl := Vector2.INF
	var wh := -Vector2.INF
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix := PackedInt32Array()
		if arr[Mesh.ARRAY_INDEX] != null:
			ix = arr[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size() if not ix.is_empty() else v.size(), 3):
			# грань бывает длиннее полосы: берём её всю, от нижней точки до верхней
			var y0 := INF
			var y1 := -INF
			var p0 := Vector2.INF
			var p1 := -Vector2.INF
			for j in 3:
				var p := v[ix[i + j] if not ix.is_empty() else i + j]
				if p.y > b.end.y - b.size.y * 0.5:
					pts.append(p)
				y0 = minf(y0, p.y)
				y1 = maxf(y1, p.y)
				p0 = p0.min(Vector2(p.x, p.z))
				p1 = p1.max(Vector2(p.x, p.z))
			if weapon_:
				if y0 < near and y1 > -near:
					wl = wl.min(p0)
					wh = wh.max(p1)
				continue
			var k0 := clampi(int((y0 - b.position.y) / b.size.y * N), 0, N - 1)
			var k1 := clampi(int((y1 - b.position.y) / b.size.y * N), 0, N - 1)
			var t0 := v[ix[i] if not ix.is_empty() else i]
			var sq := (v[ix[i + 1] if not ix.is_empty() else i + 1] - t0).cross(v[ix[i + 2] if not ix.is_empty() else i + 2] - t0).length() / float(k1 - k0 + 1)
			for k in range(k0, k1 + 1):
				much[k] += sq
				lo[k] = lo[k].min(p0)
				hi[k] = hi[k].max(p1)
	var o := {"at": Vector3.ZERO, "r": 0.0}
	if weapon_:
		if wl.x < INF:
			o["r"] = minf(wh.x - wl.x, wh.y - wl.y) * 0.5
	else:
		var best := INF
		var few := 0.0
		for k in N:
			few += much[k] * FEW / N
		var head := N - 1
		while head > N / 2 and much[head] < few:
			head -= 1
		var high := b.position.y + b.size.y * (head + 1.0) / N
		for p in pts:
			if p.y <= high and p.y > high - b.size.y * 0.12 and Vector2(p.x - mid.x, p.z - mid.z).length_squared() < Vector2(top.x - mid.x, top.z - mid.z).length_squared():
				top = p
		for k in range(N / 2 - 1, mini(head + 1, N - 1)):
			if lo[k].x == INF or much[k] < few:
				continue
			var w := maxf(hi[k].x - lo[k].x, hi[k].y - lo[k].y) * 0.5
			if w < best * 0.85:      # чуть тоньше — не повод браться за край
				best = w
				var c := (lo[k] + hi[k]) * 0.5
				o = {"at": Vector3(c.x, b.position.y + (k + 0.5) / N * b.size.y, c.y), "r": w}
		if best == INF:
			o["at"] = mid
		o["top"] = top if top.x < INF else mid
	_necks[id] = o
	return o

# ───── мерка ─────
# Всё ниже — в месте модели, лицом к +z, без общего размера.

const TY := [0.70, 0.76, 0.82, 0.88, 0.94, 1.0, 1.06, 1.12, 1.18, 1.24]
const TT := [0.15, 0.35, 0.55, 0.75, 0.92]
# мерка «Странницы»: по ней сшиты все вещи (снята этим же кодом: AnimeGear.measure)
static var REF: Dictionary = _ref()

static func _ref() -> Dictionary:
	var p := DIR + "mera.json"
	return (load(p) as JSON).data if ResourceLoader.exists(p) else {}

# кость → место тела
static func _places(bones: Dictionary) -> Dictionary:
	var o := {}
	for k: String in bones:
		var n: String = bones[k]
		if k in ["hips", "spine", "chest", "upperChest", "neck"]: o[n] = "torso"
		elif k in ["head", "leftEye", "rightEye", "jaw"]: o[n] = "head"
		elif k.ends_with("UpperArm") or k.ends_with("LowerArm"): o[n] = "arm"
		elif k.ends_with("UpperLeg") or k.ends_with("LowerLeg"): o[n] = "leg"
		elif k.ends_with("Foot") or k.ends_with("Toes"): o[n] = "foot"
		elif k.begins_with("left") and not k.ends_with("Shoulder") or k.begins_with("right") and not k.ends_with("Shoulder"): o[n] = "hand"
		elif k.ends_with("Shoulder"): o[n] = "torso"
	return o

static func _joints(sk: Skeleton3D, bones: Dictionary, turn: Basis) -> Dictionary:
	var j := {}
	for k: String in bones:
		var i := sk.find_bone(bones[k])
		if i >= 0:
			j[k] = turn * sk.get_bone_global_rest(i).origin
	if not j.has("spine"): j["spine"] = (j["hips"] as Vector3) + Vector3(0, 0.06, 0)
	if not j.has("neck"): j["neck"] = (j["head"] as Vector3) - Vector3(0, 0.07, 0)
	if not j.has("chest"): j["chest"] = (j["spine"] as Vector3).lerp(j["neck"], 0.35)
	if not j.has("upperChest"): j["upperChest"] = (j["chest"] as Vector3).lerp(j["neck"], 0.5)
	return j

## разметка модели героя: где какая вершина, мерка тела
static func measure(sk: Skeleton3D, bones: Dictionary, turn: Basis) -> Dictionary:
	var pl := _places(bones)
	var o := {"j": {}, "mesh": {}}
	var j := _joints(sk, bones, turn)
	for k: String in ["hips", "spine", "chest", "upperChest", "neck", "head", "leftUpperArm", "leftLowerArm", "leftHand", "leftMiddleProximal", "leftUpperLeg", "leftLowerLeg", "leftFoot"]:
		if j.has(k):
			var p: Vector3 = j[k]
			o["j"][k] = [p.x, p.y, p.z]
	var pts := {"torso": [], "arm": [], "leg": [], "foot": [], "head": []}      # точки кожи (нет кожи — одежды)
	var ends := {"skin": [], "cloth": []}      # точки ноги с цветом: [высота, материал, точка на картинке]
	var spare := {"torso": [], "arm": [], "leg": [], "foot": [], "head": []}
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", false, false):
		var rows := []
		for s in mi.mesh.get_surface_count():
			var nm := mi.mesh.surface_get_material(s).resource_name.to_upper()
			var a := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var bi: PackedInt32Array = a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES] != null else PackedInt32Array()
			var bw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS] if a[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
			var kind := "hair" if "HAIR" in nm else ("skin" if "SKIN" in nm else ("face" if "FACE" in nm or "EYE" in nm else ("top" if "TOPS" in nm or "ONEPIECE" in nm else "cloth" if "BOTTOMS" in nm or "SHOES" in nm else "extra")))
			var n := bi.size() / maxi(v.size(), 1)
			var names := {}
			var g := PackedVector3Array()
			g.resize(v.size())
			var w := PackedStringArray()
			w.resize(v.size())
			for i in v.size():
				var p := turn * v[i]
				g[i] = p
				var best := 0
				for q in range(1, n):
					if bw[i * n + q] > bw[i * n + best]:
						best = q
				var b := bi[i * n + best] if n > 0 else -1
				if not names.has(b):
					var bn := ""
					if b >= 0:
						bn = String(mi.skin.get_bind_name(b)) if mi.skin != null else sk.get_bone_name(b)
						if bn == "" and mi.skin != null:
							bn = sk.get_bone_name(mi.skin.get_bind_bone(b))
					var up := sk.find_bone(bn)      # складки и грудь на своих косточках — туда же, где их основа; вещицы (шарф) — сами по себе
					while not pl.has(bn) and up >= 0 and kind in ["skin", "top", "cloth"]:
						up = sk.get_bone_parent(up)
						bn = sk.get_bone_name(up) if up >= 0 else ""
					names[b] = pl.get(bn, "")
				w[i] = names[b]
				var at: String = w[i]
				if ends.has(kind) and at == "leg" and p.x > 0.0:
					ends[kind].append([p.y, mi.mesh.surface_get_material(s), uv[i], p])
				if pts.has(at) and p.x > -0.001 and (kind in ["skin", "cloth", "top"]):
					(pts if kind == "skin" else spare)[at].append(p)
			rows.append({"kind": kind, "place": w, "g": g})
		o["mesh"][String(mi.name)] = rows
	# где кончается кожа ноги (9 — до голени не доходит, там одни штаны) и цвет над этим краем: [высота, материал, точка на картинке]
	var knee: float = o["j"]["leftLowerLeg"][1]
	var bare := []
	for c: String in ["skin", "cloth"]:
		var low := 9.0
		for e: Array in ends[c]:
			low = minf(low, e[0])
		if low > knee:      # этой одежды на голени нет
			continue
		for e: Array in ends[c]:
			if absf(e[0] - low - 0.08) < 0.03 and (bare.is_empty() or e[3].z > bare[3].z):      # спереди: сзади нарисована тень
				bare = e.duplicate()
		if bare.is_empty():
			continue
		bare[0] = low if c != "cloth" else 9.0
		var mid := Vector3.ZERO      # середина и толщина ноги у края: продолжение начинается точно отсюда
		var near: Array = ends[c].filter(func(e: Array) -> bool: return e[0] < low + 0.04).map(func(e: Array) -> Vector3: return e[3])
		for p: Vector3 in near:
			mid += p / near.size()
		var wide := 0.0
		for p: Vector3 in near:
			wide += Vector2(p.x - mid.x, p.z - mid.z).length() / near.size()
		bare[3] = mid
		bare.append(wide)
		break
	for k: String in pts:
		if pts[k].size() < 60:
			pts[k] = spare[k]
	o["m"] = _size(o["j"], pts)
	_shins(o, bare[0] if not bare.is_empty() else 9.0)
	o["bare"] = bare
	return o

# Обувь меряем по костям: у многих героев под своими сапогами нет ни стопы, ни голени, а сапог и штаны — не нога.
# b["leg"] — во сколько раз голень длиннее, чем у мерки; где кожи нет, голень такая же по форме
static func _shins(b: Dictionary, low: float) -> void:
	var j: Dictionary = b["j"]
	var rj: Dictionary = REF.get("j", j)
	var k := _rate((_v(rj["leftLowerLeg"]) - _v(rj["leftFoot"])).length(), (_v(j["leftLowerLeg"]) - _v(j["leftFoot"])).length())
	b["leg"] = k
	if not REF.has("m"):
		return
	var a := _v(j["leftLowerLeg"])
	var ax := _v(j["leftFoot"]) - a
	var r: Array = b["m"]["shin"]
	var same := k
	for i in TT.size():
		if a.y + ax.y * (TT[i] + 0.05) > low:
			same = r[i] / REF["m"]["shin"][i]
		else:
			r[i] = REF["m"]["shin"][i] * same

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

# высота по мерке → высота у героя, и обратно
const TJ := ["leftFoot", "leftLowerLeg", "leftUpperLeg", "hips", "spine", "chest", "upperChest", "neck", "head"]
static func _climb(y: float, a: Dictionary, b: Dictionary) -> float:
	var y0 := 0.0
	var z0 := 0.0
	for k: String in TJ:
		var y1: float = a[k][1]
		var z1: float = b[k][1]
		if y <= y1:
			return z0 + (y - y0) * (z1 - z0) / maxf(y1 - y0, 0.001)
		y0 = y1
		z0 = z1
	return z0 + (y - y0) * (z0 / maxf(y0, 0.01))

static func _size(j: Dictionary, pts: Dictionary) -> Dictionary:
	var m := {}
	var rj: Dictionary = REF.get("j", j)
	# туловище: полширины, перед, спина на каждой высоте
	var t := []
	for y: float in TY:
		var h := _climb(y, rj, j)
		var q := [0.0, -1.0, 1.0]
		for p: Vector3 in pts["torso"] + pts["leg"]:
			if absf(p.y - h) < 0.014:
				q = [maxf(q[0], p.x), maxf(q[1], p.z), minf(q[2], p.z)]
		t.append(q if q[0] > 0.0 else (t[-1] if not t.is_empty() else [0.1, 0.09, -0.05]))
	m["torso"] = t
	# рука и нога: средний радиус вдоль кости
	for c: Array in [["arm", "leftUpperArm", "leftLowerArm"], ["fore", "leftLowerArm", "leftHand"], ["thigh", "leftUpperLeg", "leftLowerLeg"], ["shin", "leftLowerLeg", "leftFoot"]]:
		var a := _v(j[c[1]])
		var ax := _v(j[c[2]]) - a
		var l2 := ax.length_squared()
		var r := []
		for k: float in TT:
			var s := 0.0
			var n := 0
			for p: Vector3 in pts["arm" if c[0] in ["arm", "fore"] else "leg"]:
				var u := (p - a).dot(ax) / l2
				if absf(u - k) < 0.07:
					s += (p - a - ax * u).length()
					n += 1
			r.append(s / n if n > 0 else (r[-1] if not r.is_empty() else 0.03))
		m[c[0]] = r
	for k: String in ["foot", "head"]:
		var lo := Vector3.ONE * 9.0
		var hi := -lo
		for p: Vector3 in pts[k]:
			if k == "foot" or p.y > j["head"][1] + 0.05:
				lo = lo.min(p)
				hi = hi.max(p)
		m[k] = [lo.x, lo.y, lo.z, hi.x, hi.y, hi.z]
	return m

static func _pick(a: Array, xs: Array, x: float, c := -1) -> float:      # значение между замерами
	for i in range(1, xs.size()):
		if x <= xs[i] or i == xs.size() - 1:
			var k := clampf((x - xs[i - 1]) / (xs[i] - xs[i - 1]), 0.0, 1.0)
			return lerpf(a[i - 1], a[i], k) if c < 0 else lerpf(a[i - 1][c], a[i][c], k)
	return 1.0

static func _rate(a: float, b: float) -> float:
	return clampf(b / maxf(a, 0.001), 0.6, 1.8)

## точка вещи (по мерке) → точка на герое; b — его мерка
static func _fit(p: Vector3, zone: String, b: Dictionary, half := 0.0) -> Vector3:
	var rj: Dictionary = REF["j"]
	var rm: Dictionary = REF["m"]
	var j: Dictionary = b["j"]
	var m: Dictionary = b["m"]
	var side := half if half != 0.0 else (-1.0 if p.x < 0.0 else 1.0)      # толстый сапог заходит за середину: чей он, говорит имя узла
	var q := Vector3(p.x * side, p.y, p.z)
	match zone:
		"chest", "spine", "hips", "tas", "skirt":
			var y := _climb(p.y, rj, j)
			var c0 := (_pick(rm["torso"], TY, p.y, 1) + _pick(rm["torso"], TY, p.y, 2)) * 0.5
			var c1 := (_pick(m["torso"], TY, p.y, 1) + _pick(m["torso"], TY, p.y, 2)) * 0.5
			var h0 := _pick(rm["torso"], TY, p.y, 1) - c0
			var h1 := _pick(m["torso"], TY, p.y, 1) - c1
			q = Vector3(q.x * _rate(_pick(rm["torso"], TY, p.y, 0), _pick(m["torso"], TY, p.y, 0)), y, c1 + (q.z - c0) * _rate(h0, h1))
		"coat", "cape":
			return _fit(p, "chest", b)
		"mantle":      # плащ до пят: ровный, изгибы спины не повторяет — только шире и дальше от неё, где герой крупнее
			var kx := 0.0
			var kz := 0.0
			for i in TY.size():
				kx = maxf(kx, _rate(rm["torso"][i][0], m["torso"][i][0]))
				kz = minf(kz, float(m["torso"][i][2]) - float(rm["torso"][i][2]))
			q = Vector3(q.x * kx, _climb(p.y, rj, j), q.z + clampf(kz, -0.05, 0.0) * smoothstep(0.0, -0.06, p.z))
		"mane":      # волосы и венец: ширина головы — по её глубине, длинные уши в мерку не входят
			q = _fit(p, "head", b)
			var hr: Array = rm["head"]
			var hm: Array = m["head"]
			q.x = p.x * side * _rate(hr[5] - hr[2], hm[5] - hm[2])
		"sleeve":
			q = _limb(q, "leftUpperArm", "leftLowerArm", "arm", rj, rm, j, m).lerp(_limb(q, "leftLowerArm", "leftHand", "fore", rj, rm, j, m), smoothstep(-0.04, 0.04, q.x - rj["leftLowerArm"][0]))
		"boot":
			var f := _fit(q, "foot", b, 1.0)
			f.y = q.y * b["leg"]
			q = f.lerp(_limb(q, "leftLowerLeg", "leftFoot", "shin", rj, rm, j, m), smoothstep(0.05, 0.19, q.y))
		"pad":
			var r := (_rate(rj["leftUpperArm"][0], j["leftUpperArm"][0]) + _rate(rm["arm"][0], m["arm"][0])) * 0.5
			q = _v(j["leftUpperArm"]) + (q - _v(rj["leftUpperArm"])) * r
		"elbow", "forearm":
			q = _limb(q, "leftLowerArm", "leftHand", "fore", rj, rm, j, m)
		"knee", "shin":
			q = _limb(q, "leftLowerLeg", "leftFoot", "shin", rj, rm, j, m)
		"hand":
			var r := _rate((_v(rj["leftMiddleProximal"]) - _v(rj["leftHand"])).length(), (_v(j.get("leftMiddleProximal", rj["leftMiddleProximal"])) - _v(j["leftHand"])).length()) if j.has("leftMiddleProximal") else 1.0
			q = _v(j["leftHand"]) + (q - _v(rj["leftHand"])) * r
		"foot":
			q = Vector3(j["leftFoot"][0] + (q.x - rj["leftFoot"][0]) * b["leg"], q.y * _rate(rj["leftFoot"][1], j["leftFoot"][1]), j["leftFoot"][2] + (q.z - rj["leftFoot"][2]) * b["leg"])
		"head":
			var a: Array = rm[zone]
			var c: Array = m[zone]
			for i in 3:
				var k := _rate(a[i + 3] - a[i], c[i + 3] - c[i])
				if i == 1:
					q.y = c[4] + (q.y - a[4]) * _rate(a[4] - rj["head"][1], c[4] - j["head"][1])
				else:
					q[i] = (c[i] + c[i + 3]) * 0.5 + (q[i] - (a[i] + a[i + 3]) * 0.5) * k
			q.x = p.x * side * minf(_rate(a[3], c[3]), _rate(a[5] - a[2], c[5] - c[2]) * 1.1)      # острые уши — не ширина головы
	return Vector3(q.x * side, q.y, q.z)

static func _limb(p: Vector3, a: String, b: String, k: String, rj: Dictionary, rm: Dictionary, j: Dictionary, m: Dictionary) -> Vector3:
	var a0 := _v(rj[a])
	var x0 := _v(rj[b]) - a0
	var a1 := _v(j[a])
	var x1 := _v(j[b]) - a1
	var u := (p - a0).dot(x0) / x0.length_squared()
	var r := _rate(_pick(rm[k], TT, u), _pick(m[k], TT, u))
	return a1 + x1 * u + Quaternion(x0.normalized(), x1.normalized()) * (p - a0 - x0 * u) * r

# ───── надеть ─────

## me — собранный герой (VrmHero), list — надетое: [{slot, model, ov}]. Возвращает вспомогательные кости: [кость, за чьим поворотом, доля]
static func dress(sk: Skeleton3D, bones: Dictionary, turn: Basis, list: Array, file: String) -> Array:
	var on := []
	for w: Dictionary in list:
		if COVER.has(w["model"]) and has(w["model"]):
			on.append(w)
	if on.is_empty() or REF.is_empty():
		return []
	if not _body.has(file):
		_body[file] = measure(sk, bones, turn)
	var b: Dictionary = _body[file]
	var names := on.map(func(w: Dictionary) -> String: return w["model"])
	names.sort()
	var key := file + "|" + ",".join(names)
	if not _cut.has(key):
		_cut[key] = _cutting(sk, b, names, turn)
	var cut: Dictionary = _cut[key]
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", false, false):
		if cut.has(String(mi.name)):
			mi.mesh = cut[String(mi.name)]
	if names.any(func(n: String) -> bool: return (COVER[n] as Array).any(func(z: Array) -> bool: return z[0] == "foot")):
		_leg(sk, bones, turn, b, file)
	# вспомогательные кости
	var help := []
	for h: String in HELP:
		for s: String in ["left", "right"]:
			var i := sk.find_bone(bones.get(s + HELP[h][0], ""))
			if i < 0:
				continue
			var nb := "gear_%s_%s" % [h, "L" if s == "left" else "R"]
			var n := sk.find_bone(nb)      # герой, собранный из частей, переодевается на том же скелете
			if n < 0:
				n = sk.add_bone(nb)
			sk.set_bone_parent(n, sk.get_bone_parent(i))
			sk.set_bone_rest(n, sk.get_bone_rest(i))
			sk.reset_bone_pose(n)
			help.append([n, i, HELP[h][1]])
	for w: Dictionary in on:
		var k2 := "%s|%s|gear" % [file, w["model"]]
		if not _cut.has(k2):
			_cut[k2] = _sew(sk, bones, turn, w["model"], b)
		var mi := MeshInstance3D.new()
		mi.name = "Gear_" + String(w["model"])
		mi.mesh = _cut[k2]
		mi.material_override = material(w["model"], w.get("ov", {}))
		mi.set_meta("hero_vox", true)
		mi.extra_cull_margin = 0.3
		sk.add_child(mi)
		mi.skeleton = NodePath("..")
		if GLOVE.has(w["model"]) and cut.has("glove"):
			var gl := MeshInstance3D.new()
			gl.name = "Gear_glove"
			gl.mesh = cut["glove"]
			gl.skin = cut["glove_skin"]
			gl.material_override = mi.material_override
			gl.set_meta("hero_vox", true)
			sk.add_child(gl)
			gl.skeleton = NodePath("..")
	return help

# голень там, где у героя её нет: у готовых героев под своими сапогами пусто, а новая обувь ниже. Цвет — как у кожи (или чулка) на её краю
static func _leg(sk: Skeleton3D, bones: Dictionary, turn: Basis, b: Dictionary, file: String) -> void:
	var c: Array = b["bare"]
	var j: Dictionary = b["j"]
	if c.is_empty() or c[0] < j["leftFoot"][1] + 0.01:
		return
	var key := file + "|leg"
	if not _cut.has(key):
		var a := _v(j["leftLowerLeg"])
		var ax := _v(j["leftFoot"]) - a
		var u0 := clampf((c[0] + 0.03 - a.y) / ax.y, 0.12, 0.95)      # чуть заходит под край кожи; одни штаны — от колена
		var ub: float = (c[3].y - a.y) / ax.y
		var off := (c[3] as Vector3) - a - ax * ub if c[0] < 9.0 else Vector3(0, 0, -0.008)
		var thick: float = c[4] / _pick(b["m"]["shin"], TT, ub) * 0.92 if c[0] < 9.0 else 0.86
		var inv := turn.inverse()
		var o := []
		o.resize(Mesh.ARRAY_MAX)
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var T := PackedFloat32Array()
		var U := PackedVector2Array()
		var B := PackedInt32Array()
		var W := PackedFloat32Array()
		var I := PackedInt32Array()
		for s: String in ["left", "right"]:
			var side := 1.0 if s == "left" else -1.0
			var shin := maxi(sk.find_bone(bones.get(s + "LowerLeg", "")), 0)
			var foot := maxi(sk.find_bone(bones.get(s + "Foot", "")), 0)
			var base := V.size()
			for y in 13:
				var u := lerpf(u0, 1.12, y / 12.0)
				var r := _pick(b["m"]["shin"], TT, u) * thick
				var mid := a + ax * u + Vector3(off.x, 0, off.z) * (1.0 - 0.5 * smoothstep(ub, 1.0, u))
				for i in 17:
					var d := Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0))
					var p := mid + d * r
					V.append(inv * Vector3(p.x * side, p.y, p.z))
					N.append(inv * Vector3(d.x * side, d.y, d.z))
					var t := inv * Vector3(-d.z * side, 0, d.x)
					T.append_array([t.x, t.y, t.z, 1.0])
					U.append(c[2])
					var k := smoothstep(0.92, 1.08, u)
					B.append_array([shin, foot, 0, 0])
					W.append_array([1.0 - k, k, 0.0, 0.0])
					if y > 0 and i > 0:
						var q := base + y * 17 + i
						I.append_array([q - 18, q - 17, q, q - 18, q, q - 1] if side < 0.0 else [q - 18, q, q - 17, q - 18, q - 1, q])
		o[Mesh.ARRAY_VERTEX] = V
		o[Mesh.ARRAY_NORMAL] = N
		o[Mesh.ARRAY_TANGENT] = T
		o[Mesh.ARRAY_TEX_UV] = U
		o[Mesh.ARRAY_BONES] = B
		o[Mesh.ARRAY_WEIGHTS] = W
		o[Mesh.ARRAY_INDEX] = I
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
		m.surface_set_material(0, c[1])
		_cut[key] = {"mesh": m}
	var mi := MeshInstance3D.new()
	mi.name = "GearLeg"
	mi.mesh = _cut[key]["mesh"]
	mi.set_meta("hero_vox", true)
	mi.extra_cull_margin = 0.3
	sk.add_child(mi)
	mi.skeleton = NodePath("..")

# сетка вещи по фигуре, с весами костей
static func _sew(sk: Skeleton3D, bones: Dictionary, turn: Basis, nm: String, b: Dictionary) -> ArrayMesh:
	var inv := turn.inverse()
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var B := PackedInt32Array()
	var W := PackedFloat32Array()
	var I := PackedInt32Array()
	var nodes: Dictionary = _file(nm)["nodes"]
	var soft := {}
	for k: String in ["hips", "spine", "chest", "upperChest"]:
		soft[k] = sk.find_bone(bones.get(k, ""))
	for k: String in ["spine", "chest", "upperChest"]:      # какой-то кости может не быть
		if soft[k] < 0:
			soft[k] = soft[{"spine": "hips", "chest": "spine", "upperChest": "chest"}[k]]
	for s: String in ["left", "right"]:
		for k: String in ["UpperArm", "LowerArm", "LowerLeg", "Foot"]:
			soft[s + k] = maxi(sk.find_bone(bones.get(s + k, "")), 0)
		for k: String in ["tas", "pad"]:
			soft[s + k] = maxi(sk.find_bone("gear_%s_%s" % [k, "L" if s == "left" else "R"]), 0)
	for node: String in nodes:
		var zone := node.get_slice("_", 0)
		if not (BONE.has(zone) or HELP.has(zone) or zone == "skirt" or SOFT.has(zone)):
			continue
		var s := "left" if node.ends_with("_L") else "right"
		var half := 1.0 if node.ends_with("_L") else (-1.0 if node.ends_with("_R") else 0.0)
		var bone := 0
		if BONE.has(zone):
			var h: String = BONE[zone]
			if h == "upperChest" and not bones.has(h):
				h = "chest" if bones.has("chest") else "spine"
			bone = sk.find_bone(bones.get(h if h == h.to_lower() or h == "upperChest" else s + h, ""))
		elif HELP.has(zone):
			bone = sk.find_bone("gear_%s_%s" % [zone, node.right(1)])
		var hips := sk.find_bone(bones["hips"])
		var tl := sk.find_bone("gear_tas_L")
		var tr := sk.find_bone("gear_tas_R")
		var a := (nodes[node] as Mesh).surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var base := V.size()
		for i in v.size():
			var p := v[i]
			V.append(inv * _fit(p, zone, b, half))
			N.append((inv * n[i]).normalized())
			if zone == "skirt":
				var k := smoothstep(0.93, 0.80, p.y)
				var l := smoothstep(-0.07, 0.07, p.x)
				B.append_array([hips, tl, tr, 0])
				W.append_array([1.0 - k, k * l, k * (1.0 - l), 0.0])
			elif SOFT.has(zone):
				_soft(zone, p, s, soft, B, W)
			else:
				B.append_array([maxi(bone, 0), 0, 0, 0])
				W.append_array([1.0, 0.0, 0.0, 0.0])
		U.append_array(a[Mesh.ARRAY_TEX_UV])
		C.append_array(a[Mesh.ARRAY_COLOR])
		for i: int in a[Mesh.ARRAY_INDEX]:
			I.append(base + i)
	o[Mesh.ARRAY_VERTEX] = V
	o[Mesh.ARRAY_NORMAL] = N
	o[Mesh.ARRAY_COLOR] = C
	o[Mesh.ARRAY_TEX_UV] = U
	o[Mesh.ARRAY_BONES] = B
	o[Mesh.ARRAY_WEIGHTS] = W
	o[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
	return m

# мягкая вещь гнётся вместе с телом: вес костей по месту точки (по мерке)
static func _soft(zone: String, p: Vector3, s: String, o: Dictionary, B: PackedInt32Array, W: PackedFloat32Array) -> void:
	if zone == "cape":
		s = "left" if p.x >= 0.0 else "right"
	match zone:
		"sleeve":
			var k := smoothstep(-0.045, 0.045, absf(p.x) - REF["j"]["leftLowerArm"][0])
			B.append_array([o[s + "UpperArm"], o[s + "LowerArm"], 0, 0])
			W.append_array([1.0 - k, k, 0.0, 0.0])
		"boot":
			var k := smoothstep(0.075, 0.14, p.y)
			B.append_array([o[s + "Foot"], o[s + "LowerLeg"], 0, 0])
			W.append_array([1.0 - k, k, 0.0, 0.0])
		_:
			var arm := smoothstep(0.07, 0.17, absf(p.x)) * smoothstep(1.02, 1.16, p.y) if zone == "cape" else 0.0
			if arm > 0.0:
				B.append_array([o["upperChest"], o[s + "pad"], 0, 0])
				W.append_array([1.0 - arm, arm, 0.0, 0.0])
			elif p.y < 0.9:
				var k := smoothstep(0.9, 0.76, p.y)
				var l := smoothstep(-0.07, 0.07, p.x)
				B.append_array([o["hips"], o["lefttas"], o["righttas"], 0])
				W.append_array([1.0 - k, k * l, k * (1.0 - l), 0.0])
			else:
				var q := clampf((p.y - 0.9) / 0.1, 0.0, 2.999)
				var i := int(q)
				var c := ["hips", "spine", "chest", "upperChest"]
				B.append_array([o[c[i]], o[c[i + 1]], 0, 0])
				W.append_array([1.0 - q + i, q - i, 0.0, 0.0])

# что закрыто: {имя сетки: сетка без закрытых граней}, перчатки
static func _cutting(sk: Skeleton3D, b: Dictionary, names: Array, turn: Basis) -> Dictionary:
	var out := {}
	var j: Dictionary = b["j"]
	var rj: Dictionary = REF["j"]
	var zones := {}
	for nm: String in names:
		for z: Array in COVER[nm]:
			zones.get_or_add(z[0], []).append([z[1], z[2], z[3]])
	var helm: Variant = null
	for n: String in names:
		helm = HELM.get(n, helm)
	var neck := names.any(func(n: String) -> bool: return NECK.has(n))
	var high := _climb(1.19, rj, j)
	# куртка или броня закрывает грудь: длинный верх «Своего героя» под ней прячется до подола, а у платья юбка остаётся видна
	var coat := names.any(func(n: String) -> bool: return (COVER[n] as Array).any(func(z: Array) -> bool: return z[0] == "torso" and z[3] == "all" and z[1] < 1.1 and z[2] > 1.1))
	var gloved := names.any(func(n: String) -> bool: return GLOVE.has(n))
	var ea := _v(j["leftUpperArm"])
	var eb := _v(j["leftLowerArm"])
	var ec := _v(j["leftHand"])
	var inv := turn.inverse()
	var no_shin: bool = not names.has("greaves") and not (b["bare"] as Array).is_empty() and b["bare"][0] >= 9.0      # под штанами ноги нет
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", false, false):
		var rows: Array = b["mesh"].get(String(mi.name), [])
		if rows.is_empty() or mi.mesh.get_blend_shape_count() > 0:
			continue
		var own := String(mi.get_meta("top", ""))
		var am := ArrayMesh.new()
		am.resource_name = mi.mesh.resource_name
		var changed := false
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var row: Dictionary = rows[s]
			var kind: String = row["kind"]
			var g: PackedVector3Array = row["g"]
			var place: PackedStringArray = row["place"]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			if kind == "hair":
				if helm != null:
					a[Mesh.ARRAY_VERTEX] = _press(g, b, inv, helm)
					changed = true
			elif kind != "face":
				var hid := PackedByteArray()
				hid.resize(g.size())
				for i in g.size():
					if own != "" and kind == "top" and place[i] not in ["arm", "hand"]:
						var y := _climb(g[i].y, j, rj)
						if y < (1.0 if own != "dress" else 0.95):
							hid[i] = 1 if coat and (own != "dress" or y > 0.80) else 0
							continue
					elif kind == "cloth" and place[i] == "leg" and (no_shin and _climb(g[i].y, j, rj) < 0.5 or own != "" and absf(_climb(g[i].y, j, rj) - 0.44) < 0.06):
						continue      # узкие штаны уходят в голенище: между ними не должно быть голой ноги
					if kind == "extra" and neck and (place[i] == "" or place[i] == "torso" and g[i].y > high):
						hid[i] = 1
					if not zones.has(place[i]):
						continue
					var x := 0.5
					var p := g[i]
					p.x = absf(p.x)
					match place[i]:
						"torso", "leg", "head":
							x = _climb(p.y, j, rj)
						"arm":
							var u := (p - ea).dot(eb - ea) / (eb - ea).length_squared()
							x = u if u < 1.0 else 1.0 + maxf(0.0, (p - eb).dot(ec - eb) / (ec - eb).length_squared())
					for z: Array in zones[place[i]]:
						if x >= z[0] and (x <= z[1] or z[1] == 2.0) and (z[2] == "all" or z[2] == "body" and kind != "extra" or z[2] == kind or z[2] == "cloth" and kind != "skin" or z[2] == "extra" and kind in ["extra", "top"]):
							hid[i] = 1
				if gloved and kind == "skin":
					_gloves(a, place, idx, mi, out)
				if kind == "extra":
					_whole(idx, g, hid)
				var keep := PackedInt32Array()
				for t in range(0, idx.size(), 3):
					if hid[idx[t]] + hid[idx[t + 1]] + hid[idx[t + 2]] < 3:
						keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
				changed = changed or keep.size() < idx.size()
				if keep.is_empty():
					continue
				a[Mesh.ARRAY_INDEX] = keep
			var fl := (mi.mesh as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fl)
			am.surface_set_material(am.get_surface_count() - 1, mi.mesh.surface_get_material(s))
		if changed:
			out[String(mi.name)] = am
	return out

# вещица (ремень, сумка, пряжка) прячется целиком, если закрыта хотя бы на треть
static func _whole(idx: PackedInt32Array, g: PackedVector3Array, hid: PackedByteArray) -> void:
	var up := PackedInt32Array()
	up.resize(g.size())
	var at := {}
	for i in g.size():
		var k := Vector3i((g[i] * 20000.0).round())
		up[i] = at.get_or_add(k, i)
	var root := func(i: int) -> int:
		while up[i] != i:
			up[i] = up[up[i]]
			i = up[i]
		return i
	for t in range(0, idx.size(), 3):
		var r: int = root.call(idx[t])
		for q in [idx[t + 1], idx[t + 2]]:
			var e: int = root.call(q)
			if e != r:
				up[e] = r
	var n := {}
	for i in g.size():
		var r: int = root.call(i)
		var c: Vector2i = n.get(r, Vector2i.ZERO)
		n[r] = c + Vector2i(1, hid[i])
	for i in g.size():
		var c: Vector2i = n[root.call(i)]
		hid[i] = 1 if c.y * 3 >= c.x else 0

# перчатка: кисть героя, чуть толще, цветом кожи из картинки вещи
static func _gloves(a: Array, place: PackedStringArray, idx: PackedInt32Array, mi: MeshInstance3D, out: Dictionary) -> void:
	var at := {}
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var bi: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var bw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var k := bi.size() / v.size()
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var B := PackedInt32Array()
	var W := PackedFloat32Array()
	var I := PackedInt32Array()
	var gu: PackedVector2Array = (_file("armor")["nodes"]["glove"] as Mesh).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var lo := gu[0]
	var hi := gu[0]
	for q in gu:
		lo = lo.min(q)
		hi = hi.max(q)
	for t in range(0, idx.size(), 3):
		if place[idx[t]] != "hand" or place[idx[t + 1]] != "hand" or place[idx[t + 2]] != "hand":
			continue
		for q in 3:
			var i := idx[t + q]
			if not at.has(i):
				at[i] = V.size()
				V.append(v[i] + n[i] * 0.0014)
				N.append(n[i])
				C.append(Color.WHITE)
				U.append(lo + (hi - lo) * Vector2(pingpong(v[i].x * 18.0, 1.0), pingpong(v[i].z * 18.0, 1.0)))
				B.append_array(bi.slice(i * k, i * k + k))
				W.append_array(bw.slice(i * k, i * k + k))
			I.append(at[i])
	if I.is_empty():
		return
	o[Mesh.ARRAY_VERTEX] = V
	o[Mesh.ARRAY_NORMAL] = N
	o[Mesh.ARRAY_COLOR] = C
	o[Mesh.ARRAY_TEX_UV] = U
	o[Mesh.ARRAY_BONES] = B
	o[Mesh.ARRAY_WEIGHTS] = W
	o[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if k == 8 else 0)
	out["glove"] = m
	out["glove_skin"] = mi.skin

# волосы под куполом шлема: что выше края и торчит — вжать (форма — как в make.py → helmet)
static func _press(g: PackedVector3Array, b: Dictionary, inv: Basis, hat: Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	o.resize(g.size())
	var a: Array = REF["m"]["head"]
	var c: Array = b["m"]["head"]
	var kx := _rate(a[3], c[3])
	var kz := _rate(a[5] - a[2], c[5] - c[2])
	var ky := _rate(a[4] - REF["j"]["head"][1], c[4] - b["j"]["head"][1])
	for i in g.size():
		var p := g[i]
		var q := Vector3(p.x / kx, a[4] + (p.y - c[4]) / ky, (a[2] + a[5]) * 0.5 + (p.z - (c[2] + c[5]) * 0.5) / kz)
		var z := q.z + 0.006
		var an := absf(atan2(q.x, z))
		var rim := 1.508 - 0.026 * exp(-pow(an / 0.16, 2)) - 0.108 * smoothstep(0.95, 1.45, an) + 0.026 * smoothstep(1.9, 2.6, an)
		if not hat.is_empty():
			rim = lerpf(lerpf(hat[0], hat[1], smoothstep(0.7, 1.4, an)), hat[2], smoothstep(1.8, 2.6, an))
		var w := smoothstep(rim - 0.035, rim + 0.004, q.y)
		if w > 0.0:
			q.y = minf(q.y, lerpf(q.y, 1.597, w))
			var e := clampf((q.y - 1.462) / 0.144, 0.0, 1.0)
			var r := sqrt(maxf(0.0, 1.0 - pow(e, 2.15)))
			var lim := Vector2(0.1235 * r - 0.007, (0.139 if z > 0.0 else 0.157) * r - 0.007).max(Vector2(0.002, 0.002))
			var d := Vector2(q.x / lim.x, z / lim.y).length()
			if d > 1.0:
				var f := lerpf(1.0, 1.0 / d, w)
				q.x *= f
				q.z = z * f - 0.006
			p = Vector3(q.x * kx, c[4] + (q.y - a[4]) * ky, (c[2] + c[5]) * 0.5 + (q.z - (a[2] + a[5]) * 0.5) * kz)
		o[i] = inv * p
	return o
