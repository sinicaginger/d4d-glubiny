extends Node
## ЗАМЕР ВИДЕОКАРТЫ (Shift+F3). Мир замирает, картинка по очереди остаётся без травы, теней, облаков…, и видно, сколько миллисекунд
## кадра стоит каждая часть именно на этом компьютере. На это время снимается ограничение кадров, поэтому картинка может рваться.
## Итог — на экране и в файле user://gpu_probe.txt. В самой игре ничего не меняется: всё возвращается как было.

const SKIP := 4          # кадров после переключения не мерить
const SPAN := 400000     # сколько мерить каждую часть, мкс

static var busy := false

var d: Node              # подземелье (dungeon.gd)
var lbl: Label
var _back: Array[Callable] = []

static func start(dungeon: Node) -> void:
	if busy or DisplayServer.get_name() == "headless":
		return
	busy = true
	var me := new()
	me.d = dungeon
	me.process_mode = Node.PROCESS_MODE_ALWAYS
	dungeon.get_tree().root.add_child(me)
	me._run()

func _exit_tree() -> void:
	_undo()
	busy = false

func _undo() -> void:
	_back.reverse()
	for c in _back:
		c.call()
	_back.clear()

func _put(o: Object, prop: String, v: Variant) -> void:
	var was: Variant = o.get(prop)
	_back.append(func() -> void:
		if is_instance_valid(o):
			o.set(prop, was))
	o.set(prop, v)

func _hide(list: Array) -> void:
	for n: Variant in list:
		if is_instance_valid(n) and n.visible:
			_put(n, "visible", false)

# средний кадр, мс
func _span() -> float:
	for i in SKIP:
		await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	var n := 0
	while Time.get_ticks_usec() - t0 < SPAN or n < 4:
		await get_tree().process_frame
		n += 1
	return (Time.get_ticks_usec() - t0) / 1000.0 / n

func _run() -> void:
	var tree := get_tree()
	var root := tree.root
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	lbl = Label.new()
	lbl.position = Vector2(24, 24)
	lbl.add_theme_font_size_override("font_size", 17)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 6)
	layer.add_child(lbl)
	var paused := tree.paused
	var fps := Engine.max_fps
	var vsync := DisplayServer.window_get_vsync_mode()
	tree.paused = true
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var parts := _parts(root)
	var rows: Array = []
	var full := 0.0
	var before := await _span()
	for i in parts.size():
		lbl.text = "Замер видеокарты: %d из %d" % [i + 1, parts.size()]
		(parts[i][1] as Callable).call()
		var without := await _span()
		_undo()
		var after := await _span()   # до и после: Mac по ходу замера может нагреться
		var base := (before + after) * 0.5
		full += base / parts.size()
		rows.append([base - without, parts[i][0]])
		before = after
	tree.paused = paused
	Engine.max_fps = fps
	DisplayServer.window_set_vsync_mode(vsync)
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var vp := root.get_viewport_rid()
	var px := Vector2(root.size) * root.scaling_3d_scale
	var out: Array[String] = ["ЗАМЕР ВИДЕОКАРТЫ (Shift+F3 или Esc закроет)",
		"кадр целиком %.1f мс   3D %d×%d   %s" % [full, roundi(px.x), roundi(px.y), RenderingServer.get_video_adapter_name()],
		"держать плавность: %s" % (Gfx.steady_text() if bool(Gfx.value("steady")) else "выключено"),
		"тыс. треугольников %d, теней %d" % [
			RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000,
			RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000],
		"", "без чего на сколько быстрее:"]
	for r: Array in rows:
		out.append("%6.1f мс   %s" % [r[0], r[1]])
	lbl.text = "\n".join(out)
	var f := FileAccess.open("user://gpu_probe.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(lbl.text)
	busy = false
	set_process_input(true)

func _input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if not busy and k != null and k.pressed and k.keycode in [KEY_F3, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		queue_free()

# [название, что выключить]
func _parts(root: Window) -> Array:
	var world: Node = d.world_root
	var named := func(n: String) -> Array: return world.find_children(n, "", true, false)
	var ground: Array = d.chunk_nodes.values() + d._big_nodes.values()
	var water: Array = []
	var many: Array = []      # деревья, камни, мелочь: всё, что нарисовано пачками
	var single: Array = []    # отдельные предметы: дома, вышки, жители, враги
	var skip := {}
	for n: Variant in ground + named.call("Horizon") + named.call("SunRays") + named.call("Rainbow") + [d._sky_mi]:
		skip[n] = true
	for n: Node in world.find_children("*", "GeometryInstance3D", true, false):
		if skip.has(n) or (is_instance_valid(d.clouds_root) and d.clouds_root.is_ancestor_of(n)) or String(n.get_parent().name) == "Blades":
			continue
		var g := n as GeometryInstance3D
		if _shader(g).contains("water"):
			water.append(g)
		elif g is MultiMeshInstance3D:
			many.append(g)
		else:
			single.append(g)
	var suns := world.find_children("*", "DirectionalLight3D", true, false)
	var lamps := world.find_children("*", "OmniLight3D", true, false) + world.find_children("*", "SpotLight3D", true, false)
	var layers := root.find_children("*", "CanvasLayer", true, false).filter(func(c: Node) -> bool: return c.get_parent() != self)
	var out := [
		["трава", func() -> void: _hide(named.call("Blades"))],
		["тени от солнца", func() -> void:
			for l: Node in suns:
				_put(l, "shadow_enabled", false)],
		["лампы, костры и их тени", func() -> void: _hide(lamps)],
		["земля и скалы", func() -> void: _hide(ground)],
		["деревья, камни и мелочь (пачками)", func() -> void: _hide(many)],
		["дома, жители, враги (по одному)", func() -> void: _hide(single)],
		["вода", func() -> void: _hide(water)],
		["облака", func() -> void: _hide([d.clouds_root])],
		["небо", func() -> void: _hide([d._sky_mi])],
		["лучи солнца", func() -> void: _hide(named.call("SunRays"))],
		["горы на горизонте", func() -> void: _hide(named.call("Horizon"))],
		["интерфейс", func() -> void: _hide(layers)],
		["сглаживание", func() -> void: _put(root, "msaa_3d", Viewport.MSAA_DISABLED)],
		["половина чёткости", func() -> void: _put(root, "scaling_3d_scale", root.scaling_3d_scale * 0.5)],
		["всё 3D", func() -> void: _put(root, "disable_3d", true)],
	]
	var env: Environment = d._surf_env
	if env != null:
		out.append(["свечение", func() -> void: _put(env, "glow_enabled", false)])
	return out

func _shader(g: GeometryInstance3D) -> String:
	var m: Material = g.material_override
	if m == null and g is MeshInstance3D and (g as MeshInstance3D).mesh != null and (g as MeshInstance3D).mesh.get_surface_count() > 0:
		m = (g as MeshInstance3D).get_active_material(0)
	var s := m as ShaderMaterial
	return s.shader.resource_path if s != null and s.shader != null else ""
