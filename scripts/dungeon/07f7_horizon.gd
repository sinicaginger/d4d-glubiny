extends "res://scripts/dungeon/07f6d_plat_wall.gd"
# ГЛУБИНЫ · НАДМИР · ГОРИЗОНТ: горы и холмы видны сквозь дымку дальше, чем стоит вся остальная земля.
# Настройки — config/world.tres → «Вид и даль» → horizon*. Шейдер — shaders/horizon.gdshader.
# Это один меш на весь мир: та же земля шагом 8 м. Рисуется только то, что дальше конца обычной дымки (view_far), поэтому видеокарте
# он почти ничего не стоит. Дорог, вышек и построек в нём нет: сказку вокруг деревни (tale_home) даль не портит.

const HZ_STEP := 8.0        # м между точками
var _hz_mat: ShaderMaterial

func _horizon_build() -> void:
	if not _wdef().horizon or Game.nature_only() or try_biome != null or surf_hn < 2:
		return
	var wd := _wdef()
	var bs := _surf_biomes()
	var k := int(round(HZ_STEP / HM_RES))
	var n := surf_hn / k + 1
	var hm := surf_hm
	var hn := surf_hn
	var snow := maxf(wd.peak_snow, _valley_over() + 25.0) if _fable_on() and wd.peak_snow > 0.0 else 1.0e6
	var woods := _fable_noise(hash("woods") + int(surf_loc.get("seed", 1)), 1.0 / 60.0, 3)
	# высота точки — середина между самой высокой и средней вокруг: гребни вдали не стачиваются
	var hs := _join_f(_par(n, func(y0: int, y1: int) -> PackedFloat32Array:
		var o := PackedFloat32Array()
		for y in range(y0, y1):
			for x in n:
				var top := -INF
				var sum := 0.0
				for s in 9:
					var q := hm[clampi(y * k + (s / 3 - 1) * k / 3, 0, hn - 1) * hn + clampi(x * k + (s % 3 - 1) * k / 3, 0, hn - 1)]
					top = maxf(top, q)
					sum += q
				o.append((top + sum / 9.0) * 0.5)
		return o))
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	for y in n:
		Loading.tick()
		for x in n:
			var i := y * n + x
			var h := hs[i]
			var nrm := Vector3(hs[i - 1 if x > 0 else i] - hs[i + 1 if x < n - 1 else i], 2.0 * HZ_STEP, hs[i - n if y > 0 else i] - hs[i + n if y < n - 1 else i]).normalized()
			var p := Vector2(x, y) * HZ_STEP
			var c := Vector2i(clampi(int(p.x / CELL), 0, MAP_W - 1), clampi(int(p.y / CELL), 0, MAP_H - 1))
			var b: SurfaceBiomeDef = bs[mini(surf_bmap[_idx(c.x, c.y)], bs.size() - 1)]
			# лес вдали — тёмные пятна
			var col := b.grass_color.darkened(0.3 * smoothstep(-0.1, 0.3, woods.get_noise_2d(p.x, p.y)) * minf(b.tree_chance * 60.0, 1.0) * (1.0 - _meadow_at(c)))
			col = col.lerp(b.cliff_color, smoothstep(0.9, 0.72, nrm.y))
			col = col.lerp(Color(0.93, 0.96, 1.0), smoothstep(snow - 3.0, snow + 5.0, h) * smoothstep(0.45, 0.7, nrm.y))
			vv.append(Vector3(p.x, h, p.y))
			nn.append(nrm)
			cc.append(col)
	var ii := PackedInt32Array()
	var wl := wd.water_level
	for y in n - 1:
		for x in n - 1:
			var i := y * n + x
			if maxf(maxf(hs[i], hs[i + 1]), maxf(hs[i + n], hs[i + n + 1])) < wl:
				continue   # озёра и океан рисует вода
			ii.append_array([i, i + 1, i + n, i + 1, i + n + 1, i + n])
	if ii.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = cc
	arr[Mesh.ARRAY_INDEX] = ii
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if _hz_mat == null:
		_hz_mat = ShaderMaterial.new()
		_hz_mat.shader = load("res://shaders/horizon.gdshader")
	_hz_mat.set_shader_parameter("water_y", wl)
	mesh.surface_set_material(0, _hz_mat)
	var mi := MeshInstance3D.new()
	mi.name = "Horizon"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0   # шейдер подвигает его к камере
	world_root.add_child(mi)

# дымка для земли и дали — из окружения. Зовётся вместе с _water_fog, 5 раз в секунду
func _horizon_fog(e: Environment) -> void:
	var wd := _wdef()
	var on := wd.horizon and not Game.nature_only() and try_biome == null
	var c := e.fog_light_color.srgb_to_linear() * e.fog_light_energy
	RenderingServer.global_shader_parameter_set("far_fog", Vector4(e.fog_depth_begin, e.fog_depth_end, e.fog_depth_curve, e.fog_density if e.fog_enabled else 0.0))
	if _hz_mat != null:
		_hz_mat.set_shader_parameter("from_m", e.fog_depth_end if _fog_own <= 0.0 else maxf(_fog_own, 430.0))
	RenderingServer.global_shader_parameter_set("far_low", Vector2(e.fog_height, e.fog_height_density if e.fog_enabled else 0.0))
	RenderingServer.global_shader_parameter_set("far_col", Vector4(c.r, c.g, c.b, wd.horizon_clear if on else 0.0))
	RenderingServer.global_shader_parameter_set("far_lift", Vector4(wd.water_level + wd.horizon_mist, maxf(wd.horizon_mist_soft, 0.5), maxf(wd.horizon_fade, 10.0),
		maxf(wd.peak_snow, _valley_over() + 25.0) if _fable_on() and wd.peak_snow > 0.0 else 1.0e6))
