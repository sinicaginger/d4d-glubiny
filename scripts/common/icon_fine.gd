class_name IconFine
extends RefCounted
## НАСТОЯЩИЕ МОДЕЛИ НА ИКОНКАХ: та же модель, что надета на аниме-героя (models/anime_gear, см. AnimeGear), вместо кубиков.
## Включает галочка fine в config/icons.tres. Есть модель — иконка, окошко при наведении и вещь на земле берут её; нет — всё как было, из кубиков.
## Иконка снимается один раз маленькой сценой в стороне от мира и дальше это обычная картинка: кадров она не стоит.

const CAMS := 4             # сколько иконок снимается одновременно
const ARM := 58.0           # рукава сшиты у раскинутых рук: на иконке опущены на столько градусов
const TRIES := 300          # кадров ждём картинку (свёрнутое окно не рисуется), потом — кубики

static var _queue: Array[Callable] = []
static var _busy := 0
static var _asked := {}     # файлы, которые сейчас читаются в фоне

## у вещи с такой моделью иконка настоящая?
static func on(nm: String) -> bool:
	return nm != "" and IconVox.def().fine and AnimeGear.has(nm) and DisplayServer.get_name() != "headless"

## все заказанные иконки уже сняты
static func idle() -> bool:
	return _busy == 0 and _queue.is_empty()

## модель прочитана? Нет — начинает читать в фоне, чтобы игра не дёргалась
static func loaded(nm: String) -> bool:
	if AnimeGear._files.has(nm):
		return true
	var p := AnimeGear.DIR + nm + ".glb"
	if not _asked.has(nm):
		_asked[nm] = ResourceLoader.load_threaded_request(p) == OK
	if _asked[nm] and ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return false
	var keep: Resource = ResourceLoader.load_threaded_get(p) if _asked[nm] else null
	_asked.erase(nm)
	AnimeGear._file(nm)      # уже в памяти
	return keep != null or AnimeGear._files.has(nm)

## части модели: [сетка, место], вместе — рамка
static func _parts(nm: String) -> Dictionary:
	var out := []
	var box := AABB()
	var nodes: Dictionary = AnimeGear._file(nm)["nodes"]
	for k: String in nodes:
		var at := Transform3D.IDENTITY
		var zone := k.get_slice("_", 0)
		if zone in ["glove", "elbow", "forearm", "hand"]:
			continue      # наручи без героя висят в воздухе: у лат на иконке только нагрудник
		if zone in ["sleeve", "pad"] and AnimeGear.REF.has("j"):
			var side := 1.0 if k.ends_with("_L") else -1.0
			var j := AnimeGear._v(AnimeGear.REF["j"]["leftUpperArm"]) * Vector3(side, 1.0, 1.0)
			at = Transform3D(Basis(Vector3.BACK, -side * deg_to_rad(ARM * (0.5 if zone == "pad" else 1.0))), Vector3.ZERO)
			at.origin = j - at.basis * j
		var m: Mesh = nodes[k]
		var b := at * m.get_aabb()
		box = b if out.is_empty() else box.merge(b)
		out.append([m, at])
	return {"list": out, "box": box}

## поставить модель детьми узла to: середина — в начале координат, самая длинная сторона — 1. Возвращает размер
static func fill(to: Node3D, nm: String, ov: Dictionary, glow := 0.0) -> Vector3:
	clear(to)
	var p := _parts(nm)
	var box: AABB = p["box"]
	var k := 1.0 / maxf(maxf(box.size.x, box.size.y), maxf(box.size.z, 0.001))
	var root := Node3D.new()
	root.name = "Fine"
	root.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), -box.get_center() * k)
	for r: Array in p["list"]:
		var mi := MeshInstance3D.new()
		mi.mesh = r[0]
		mi.transform = r[1]
		mi.material_override = AnimeGear.material(nm, ov)
		if glow > 0.0:
			mi.set_instance_shader_parameter("glow", glow)
		root.add_child(mi)
	to.add_child(root)
	return box.size * k

## фигура в руке: сетка модели → место и размер прежней фигуры из кубиков (size — её размер)
static func seat(mesh: Mesh, size: Vector3) -> Transform3D:
	var b := mesh.get_aabb()
	var k := maxf(size.x, maxf(size.y, size.z)) / maxf(maxf(b.size.x, maxf(b.size.y, b.size.z)), 0.001)
	return Transform3D(Basis.from_scale(Vector3.ONE * k), -b.get_center() * k)

static func clear(to: Node3D) -> void:
	var was := to.get_node_or_null("Fine")
	if was != null:
		to.remove_child(was)
		was.queue_free()

static func lies(nm: String, size: Vector3) -> bool:
	return IconVox.lies(nm) or size.y > 2.3 * maxf(size.x, size.z)

# ───── СЪЁМКА ─────

## снять иконку; done(Image или null) — в главном потоке, картинка ещё без обводки. fresh() — заказ ещё нужен (настройку могли сдвинуть дальше)
static func shoot(nm: String, ov: Dictionary, d: IconsDef, fresh: Callable, done: Callable) -> void:
	_queue.append(_shot.bind(nm, ov, d, fresh, done))
	if _busy < CAMS:
		_work()

static func _work() -> void:
	_busy += 1
	var tree := Engine.get_main_loop() as SceneTree
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var env := Environment.new()      # свет тот же, что в окошке вещи (scenes/ui/item_card.tscn)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.9, 1.0)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-42, -32, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.name = "Cam"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position.z = 4.0
	vp.add_child(cam)
	var item := Node3D.new()
	item.name = "Item"
	vp.add_child(item)
	tree.root.add_child.call_deferred(vp)
	await tree.process_frame
	while not _queue.is_empty():
		await (_queue.pop_front() as Callable).call(vp)
	vp.queue_free()
	_busy -= 1

static func _shot(vp: SubViewport, nm: String, ov: Dictionary, d: IconsDef, fresh: Callable, done: Callable) -> void:
	if not fresh.call():
		return
	var tree := Engine.get_main_loop() as SceneTree
	var had := AnimeGear._files.has(nm)
	while not loaded(nm):
		await tree.process_frame
	var item := vp.get_node("Item") as Node3D
	var size := fill(item, nm, ov)
	var lay := lies(nm, size)
	var b := IconVox.view(d, lay)
	item.basis = b
	(vp.get_node("Sun") as Light3D).light_energy = 0.9 * d.bright / 1.12
	# рамка с запасом; точно по краю вещь обрежет crop
	var half := Vector2.ZERO
	for x: float in [-0.5, 0.5]:
		for y: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				var p := b * (size * Vector3(x, y, z))
				half = half.max(Vector2(absf(p.x), absf(p.y)))
	(vp.get_node("Cam") as Camera3D).size = maxf(half.x, half.y) * 2.04
	vp.size = Vector2i.ONE * d.pixels * 3
	var img: Image = null
	for i in TRIES:
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await tree.process_frame
		await tree.process_frame
		img = await _read(vp)
		if img != null and img.get_used_rect().has_area():
			break
		img = null
	clear(item)
	if not had:      # снимок готов, сама модель больше не нужна: сотня моделей с картинками заняла бы полгигабайта
		AnimeGear.forget(nm)
	done.call(img)

# картинка с видеокарты: по возможности без остановки кадра
static func _read(vp: SubViewport) -> Image:
	var rd := RenderingServer.get_rendering_device()
	var s := vp.size
	if rd != null:
		var got := []
		var id := RenderingServer.texture_get_rd_texture(vp.get_texture().get_rid())
		if id.is_valid() and rd.texture_get_format(id).format == RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM \
				and rd.texture_get_data_async(id, 0, func(data: PackedByteArray) -> void: got.append(data)) == OK:
			var tree := Engine.get_main_loop() as SceneTree
			for i in 30:
				await tree.process_frame
				if not got.is_empty():
					break
			if not got.is_empty() and (got[0] as PackedByteArray).size() == s.x * s.y * 4:
				return Image.create_from_data(s.x, s.y, false, Image.FORMAT_RGBA8, got[0])
	var img := vp.get_texture().get_image()
	if img != null:
		img.convert(Image.FORMAT_RGBA8)
	return img

## в фоновом потоке: по краю вещи, в размер иконки, с обводкой
static func finish(img: Image, d: IconsDef) -> Image:
	var big := d.pixels * 2
	var cut := img.get_region(img.get_used_rect())
	var k := (big * d.fill - d.outline * 4.0) / maxf(cut.get_width(), cut.get_height())
	cut.resize(maxi(1, roundi(cut.get_width() * k)), maxi(1, roundi(cut.get_height() * k)), Image.INTERPOLATE_LANCZOS if k < 1.0 else Image.INTERPOLATE_CUBIC)
	var out := Image.create(big, big, false, Image.FORMAT_RGBA8)
	out.blit_rect(cut, Rect2i(Vector2i.ZERO, cut.get_size()), (Vector2i(big, big) - cut.get_size()) / 2)
	return IconVox.outlined(out, d)
