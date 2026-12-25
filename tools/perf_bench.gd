extends SceneTree
# ЗАМЕР СКОРОСТИ: собирает мир, ставит героя в несколько мест, проходит с ним по полю и печатает, сколько стоит кадр и на что он уходит.
# Запуск (нужно окно, не --headless):
#   godot --path . --disable-vsync --resolution 1400x800 --script res://tools/perf_bench.gd -- size=1024 seed=10
# Мир и герой создаются в сохранениях игры, поэтому запускать лучше в копии проекта с другим config/name в project.godot.
#   parts=1 — ещё и по частям: выключает траву, тени, деревья и т. д. по одной и пишет, сколько это экономит
#   shot=папка — снимки экрана с каждого места

var a := {}
var d: Node
var vp: RID

func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	_run.call_deferred()

func _run() -> void:
	var g: Node = root.get_node("Game")
	Engine.max_fps = 0
	vp = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	RenderingServer.render_loop_enabled = false
	g.call("hero_put", "bench", {"name": "Замер", "cls": "warrior", "level": 1})
	var t := Time.get_ticks_msec()
	g.call("enter_world", g.call("new_world", "bench", {"seed": int(a.get("seed", "10")), "size": int(a.get("size", "1024"))}), "bench")
	while current_scene == null or not ("surf_lod" in current_scene) or not current_scene.is_node_ready():
		await process_frame
	d = current_scene
	for i in 5:
		await process_frame
	if d.get("scr") != "play":
		d.call("_set_scr", "play")
	print("ЗАМЕР мир %d, видеокарта %s, окно %s, 3D %.2f, загрузка %.1f с" % [int(d.get("MAP_W")), RenderingServer.get_video_adapter_name(), root.size, root.scaling_3d_scale, (Time.get_ticks_msec() - t) / 1000.0])
	await _settle()
	RenderingServer.render_loop_enabled = true
	d.set("day_time", 0.42)
	for i in 30:
		await process_frame
	await _measure("старт")
	if a.has("parts"):
		await _parts()
	await _walk()
	var c0: Vector2i = d.call("_cell_of", (d.get("player") as Node3D).global_position)
	for c: Vector2i in [Vector2i(300, 300), Vector2i(700, 420)]:
		if c.x < int(d.get("MAP_W")) and c != c0:
			await _put(c)
			await _measure("место %s" % c)
	d.call("_surf_wait_all")
	quit()

# дождаться, пока достроится земля вокруг
func _settle() -> void:
	for i in 6000:
		await process_frame
		if i > 40 and (d.get("_surf_queue") as Array).is_empty() and (d.get("_surf_jobs") as Dictionary).is_empty() and (d.get("_surf_redo") as Array).is_empty():
			return

func _put(c: Vector2i) -> void:
	var p: Vector3 = d.call("_cc", c)
	p.y = float(d.call("_surf_raw", p.x, p.z)) + 1.2
	(d.get("player") as CharacterBody3D).global_position = p
	await _settle()
	for i in 30:
		await process_frame

func _frames(n: int) -> Dictionary:
	var ts := PackedFloat64Array()
	var cpu := 0.0
	var gpu := 0.0
	(d.get("_perf") as Dictionary).clear()
	d.set("_perf_on", true)
	var u := Time.get_ticks_usec()
	for i in n:
		d.set("_perf_t", -99.0)
		await process_frame
		var v := Time.get_ticks_usec()
		ts.append((v - u) / 1000.0)
		u = v
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	d.set("_perf_on", false)
	var sum := 0.0
	for x in ts:
		sum += x
	ts.sort()
	return {"avg": sum / n, "med": ts[n / 2], "p95": ts[int(n * 0.95)], "max": ts[n - 1], "cpu": cpu / n, "gpu": gpu / n}

func _line(nm: String, r: Dictionary) -> void:
	print("%-26s кадр %.1f мс (95%% — %.1f, худший %.1f)  подготовка %.1f  видеокарта %.1f" % [nm, r["avg"], r["p95"], r["max"], r["cpu"], r["gpu"]])

func _measure(nm: String) -> void:
	var n := 120
	_line(nm, await _frames(n))
	var vis := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var shd := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	print("    вызовов %d + %d в тенях, треугольников %d + %d тыс., узлов %d" % [
		RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, shd, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000,
		RenderingServer.viewport_get_render_info(vp, shd, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	var pf: Dictionary = d.get("_perf")
	var ks := pf.keys()
	ks.sort_custom(func(x: String, y: String) -> bool: return int(pf[x]) > int(pf[y]))
	var out := PackedStringArray()
	for k: String in ks.slice(0, 7):
		out.append("%s %.2f" % [k, float(pf[k]) / 1000.0 / n])
	print("    код: ", ", ".join(out))
	if a.has("shot"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [a["shot"], nm.validate_filename().replace(" ", "_")])

# пробег по полю: здесь видны рывки от достройки земли
func _walk() -> void:
	var p := d.get("player") as CharacterBody3D
	var ts := PackedFloat64Array()
	var u := Time.get_ticks_usec()
	var t0 := u
	while Time.get_ticks_usec() - t0 < 8000000:
		var k := (Time.get_ticks_usec() - u) / 1000000.0
		u = Time.get_ticks_usec()
		var q := p.global_position + Vector3(14.0 * k, 0, 6.0 * k)
		q.y = float(d.call("_surf_raw", q.x, q.z)) + 1.0
		p.global_position = q
		p.velocity = Vector3.ZERO
		await process_frame
		ts.append((Time.get_ticks_usec() - u) / 1000.0)
	var s := ts.duplicate()
	s.sort()
	var slow := 0
	for x in ts:
		if x > 33.0:
			slow += 1
	print("пробег 15 м/с: кадров %d, средний %.1f мс, 95%% — %.1f, худший %.1f, дольше 33 мс — %d" % [ts.size(), 8000.0 / ts.size(), s[int(s.size() * 0.95)], s[-1], slow])

func _off(nm: String, off: Callable, on: Callable) -> void:
	off.call()
	for i in 10:
		await process_frame
	_line("  без: " + nm, await _frames(50))
	on.call()

func _parts() -> void:
	var w := d.get("world_root") as Node3D
	var kinds := {"земля": [], "деревья, камни, кусты": [], "остальные предметы": [], "лампы": []}
	var chunks := {}
	for n: Node in (d.get("chunk_nodes") as Dictionary).values():
		chunks[n] = true
	for n in w.get_children():
		if not (n is Node3D) or not (n as Node3D).visible or n.name == "Blades":
			continue
		if chunks.has(n):
			kinds["земля"].append(n)
		elif n is MultiMeshInstance3D:
			kinds["деревья, камни, кусты"].append(n)
		elif n is Light3D:
			kinds["лампы"].append(n)
		elif not (n is StaticBody3D and n.name in ["Trees", "TreeCrowns", "Rocks"]) and n != d.get("tp_root"):
			kinds["остальные предметы"].append(n)
	for k: String in kinds:
		var l: Array = kinds[k]
		await _off(k + " (%d)" % l.size(), func() -> void:
			for n: Node3D in l: n.visible = false, func() -> void:
			for n: Node3D in l: if is_instance_valid(n): n.visible = true)
	var bl := d.get("_sg_root") as Node3D
	if is_instance_valid(bl):
		await _off("травинки", func() -> void: bl.visible = false, func() -> void: bl.visible = true)
	var suns := get_nodes_in_group(&"gfx_sun")
	await _off("тени солнца", func() -> void:
		for s: Light3D in suns: s.shadow_enabled = false, func() -> void:
		for s: Light3D in suns: s.shadow_enabled = true)
	var cl := d.get("clouds_root") as Node3D
	if is_instance_valid(cl):
		await _off("облака", func() -> void: cl.visible = false, func() -> void: cl.visible = true)
	var e := (d.get("cam") as Camera3D).get_world_3d().environment
	if e != null:
		await _off("свечение", func() -> void: e.glow_enabled = false, func() -> void: e.glow_enabled = true)
	var ca := (d.get("cam") as Camera3D).attributes as CameraAttributesPractical
	if ca == null:
		ca = d.get("_surf_cattr") as CameraAttributesPractical
	if ca != null:
		var o := [ca.dof_blur_far_enabled, ca.dof_blur_near_enabled]
		await _off("размытие", func() -> void:
			ca.dof_blur_far_enabled = false
			ca.dof_blur_near_enabled = false, func() -> void:
			ca.dof_blur_far_enabled = o[0]
			ca.dof_blur_near_enabled = o[1])
	var hud := d.get("hud_layer") as CanvasLayer
	await _off("интерфейс", func() -> void: hud.visible = false, func() -> void: hud.visible = true)
	var ms := root.msaa_3d
	await _off("сглаживание", func() -> void: root.msaa_3d = Viewport.MSAA_DISABLED, func() -> void: root.msaa_3d = ms)
	var sc := root.scaling_3d_scale
	await _off("половина точек экрана", func() -> void: root.scaling_3d_scale = sc * 0.7, func() -> void: root.scaling_3d_scale = sc)
	await _off("игровой код", func() -> void:
		d.set_process(false)
		d.set_physics_process(false), func() -> void:
		d.set_process(true)
		d.set_physics_process(true))
