extends "res://scripts/dungeon/07f9b_smog.gd"
# ГЛУБИНЫ · НАДМИР · ГЛАДКАЯ ЗЕМЛЯ: вместо кубиков — ровный рельеф с текстурами и травинки.
# Галочка (smooth) и все настройки — res://config/ground.tres (GroundLookDef), своё у биома — группа «Гладкая земля»
# в SurfaceBiomeDef; та же галочка — в окне «Настройки» (Gfx). Шейдеры — res://shaders/ground_*.
# Свой рельеф здесь не строится: высоты, дороги, вода и биомы берутся готовыми из 07f_surface.gd.
#
# Земля: те же куски 16×16 м, но сеткой по карте высот surf_hm (0.5 м вблизи, до 4 м вдали), цвет считает шейдер.
# Травинки: вокруг камеры стоят плитки 8×8 м с одним и тем же мешем; высоту земли, биом и дорогу каждая травинка
# берёт из картинок-карт прямо на видеокарте, поэтому при ходьбе плитки только переставляются.

const SG_CONFIG := "res://config/ground.tres"
const SG_TILE := 8.0                 # сторона плитки травы, м
const SG_PARTS := [1.0, 0.84, 0.7, 0.58, 0.48, 0.4, 0.33, 0.27, 0.22, 0.18, 0.15, 0.12, 0.1]   # меши плитки: доля травинок (вдали остальные всё равно не видны)
const SG_STEP := 2.0                 # как часто переставлять плитки, м пути камеры
const SG_FLOWERS := 2.0              # цветов на м² самое большее
const SG_LAYERS := 32                # разных текстур земли (и скал) самое большее — столько мест в шейдере

var sg_def: GroundLookDef
var _sg_blade_mat: ShaderMaterial
var _sg_meshes: Array[ArrayMesh] = []
var _sg_live := {}                   # плитка → растёт ли на ней хоть что-то
var _sg_lush := PackedByteArray()    # биом → есть ли в нём травинки или цветы
var _sg_tiles := {}                  # плитка → MeshInstance3D
var _sg_pc := Vector2i(-9999, -9999)
var _sg_root: Node3D
var _sg_t := 0.0
var _sg_mtime := 0
var _sg_noise: ImageTexture
var _sg_pics := PicTex.new()         # картинки с диска (перерисованные PNG подхватываются)
var _sg_arr := {}                    # что собрано в стопках текстур, чтобы не собирать заново: ключ → [отпечаток, Texture2DArray]
var _sg_msig := ""                   # от чего зависел меш травинок
var _sg_shaders := {}                # вариант шейдера → Shader

# ───── ВКЛЮЧЕНИЕ ─────

func _sg_load() -> void:
	sg_def = Gfx.look_def("ground") as GroundLookDef
	if sg_def == null:
		sg_def = GroundLookDef.new()
	_sg_mtime = int(FileAccess.get_modified_time(SG_CONFIG)) if OS.has_feature("editor") else 0

# файл поменяли в инспекторе: новые значения — в тот же ресурс. Чего в файле нет — вернулось к исходному
func _sg_reload() -> void:
	var f := ResourceLoader.load(SG_CONFIG, "", ResourceLoader.CACHE_MODE_IGNORE) as GroundLookDef
	if f == null:
		return
	for p: Dictionary in f.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(p["usage"]) & PROPERTY_USAGE_STORAGE:
			sg_def.set(p["name"], f.get(p["name"]))

func _sg_changed() -> bool:
	var mt := int(FileWatch.time(SG_CONFIG))
	if mt == _sg_mtime:
		return false
	_sg_mtime = mt
	return true

# начало сборки мира (фоновых задач уже нет)
func _sg_begin() -> void:
	_sg_drop()
	if sg_def == null:
		_sg_load()
	elif OS.has_feature("editor") and _sg_changed():
		_sg_reload()
	sg_on = bool(Gfx.value("ground"))

# галочка (инспектор или окно «Настройки») — на ходу: карта высот та же, меняются только меши земли и сетка под ногами
func _sg_switch() -> void:
	var on := bool(Gfx.value("ground"))
	if on == sg_on:
		if sg_on:
			_sg_params()   # поменялись «Трава и цветы» или «Подробность вдали»
			_sg_build_meshes()
		return
	_surf_wait_all()   # фоновые куски читают sg_on
	sg_on = on
	_sg_drop()
	_sg_prepare()
	_surf_collision()
	player.global_position.y += 0.2   # новая земля может быть на полкубика выше
	var pc := _cell_of(player.global_position)
	_surf_redo.clear()
	_big_redo()
	for k: Vector2i in surf_lod.keys():
		_surf_redo.append(k)
	_surf_redo.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - pc).length_squared() < (b - pc).length_squared())
	_gfx_again = true   # задачи, которые мы прервали, — поставить снова

func _sg_drop() -> void:
	if is_instance_valid(_sg_root):
		_sg_root.queue_free()
	_sg_root = null
	_sg_tiles.clear()
	_sg_live.clear()
	_sg_pc = Vector2i(-9999, -9999)

# ───── КАРТЫ ДЛЯ ВИДЕОКАРТЫ ─────

var _sg_bare: Image

func _sg_prepare() -> void:
	if not sg_on:
		_sg_caves()
		return
	if sg_mat == null:
		sg_mat = ShaderMaterial.new()
		_sg_blade_mat = ShaderMaterial.new()
	var n := surf_hn
	_sg_blade_mat.set_shader_parameter("heights", ImageTexture.create_from_image(
		Image.create_from_data(n, n, false, Image.FORMAT_RF, surf_hm.to_byte_array())))
	# дороги: до края, вид, до середины (см. ground_common.gdshaderinc)
	var ri := Image.create(n, n, false, Image.FORMAT_RGBA8)
	if surf_rside.size() == n * n:
		var rb := _join_b(_par(n, func(y0: int, y1: int) -> PackedByteArray:
			var o := PackedByteArray()
			o.resize((y1 - y0) * n * 4)
			var o0 := y0 * n
			for i in (y1 - y0) * n:
				if surf_rside[o0 + i] != 0:
					o[i * 4] = surf_rside[o0 + i]
					o[i * 4 + 1] = surf_rkind[o0 + i]
					o[i * 4 + 2] = surf_rmid[o0 + i]
					o[i * 4 + 3] = surf_rdash[o0 + i]
			return o))
		ri = Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, rb)
	var ci := Image.create(n, n, false, Image.FORMAT_L8)
	for r: Rect2 in _surf_cut:
		var a := Vector2i(((r.position) / HM_RES).floor())
		var b := Vector2i(((r.end) / HM_RES).ceil())
		ci.fill_rect(Rect2i(a, b - a + Vector2i.ONE), Color.WHITE)
	_sw_bare(ci)   # и у лежащих на земле плит хайвея
	call("_castle_bare", ci)   # и на дорожках замков (12n8_castles.gd)
	_circle_bare(ci)
	_valley_fields()   # лоскуты полей в кратере у старта (07f6b_valley.gd)
	_sg_blade_mat.set_shader_parameter("no_grass", ImageTexture.create_from_image(ci))
	_sg_bare = ci   # под сундуками вытопчут позже, когда они встанут (12s3_loot.gd)
	_sg_both("roads", ImageTexture.create_from_image(ri))
	_sg_both("road_px", Vector2(float(n) * HM_RES, 0.0))
	_sg_both("map_m", float(MAP_W) * CELL)
	if _sg_noise == null:
		var fn := FastNoiseLite.new()
		fn.seed = 5
		fn.frequency = 0.02
		fn.fractal_octaves = 4
		var im := fn.get_seamless_image(256, 256)
		im.generate_mipmaps()
		_sg_noise = ImageTexture.create_from_image(im)
	_sg_both("noise_t", _sg_noise)
	_sg_root = Node3D.new()
	_sg_root.name = "Blades"
	world_root.add_child(_sg_root)
	_sg_params()
	_sg_build_meshes(true)
	_sg_caves()

# камень над тоннелем пещеры остаётся столбиками, но красится той же землёй, что и скала вокруг, — без шва
func _sg_caves() -> void:
	for cv: Dictionary in surf_caves:
		if not cv.has("skin"):   # вход без своей скалы: купол города в песках
			continue
		var mi := cv["skin"] as MeshInstance3D
		if not is_instance_valid(mi):
			continue
		if not cv.has("skin_vox"):
			if not sg_on:
				continue
			cv["skin_vox"] = mi.mesh
			var arr := mi.mesh.surface_get_arrays(0)
			var flat: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			arr[Mesh.ARRAY_NORMAL] = cv["skin_n"]
			var sm := ArrayMesh.new()
			sm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			sm.surface_set_material(0, sg_mat)
			cv["skin_sm"] = sm
			# и тот же камень для скал из кубиков
			var cubes := PackedVector2Array()
			cubes.resize(flat.size())
			var rock := cubes.duplicate()
			cubes.fill(Vector2(0.0, 2.0))
			rock.fill(Vector2(1.0, 0.0))
			arr[Mesh.ARRAY_NORMAL] = flat
			arr[Mesh.ARRAY_TEX_UV] = cubes
			arr[Mesh.ARRAY_TEX_UV2] = rock
			var cm := ArrayMesh.new()
			cm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			cm.surface_set_material(0, sg_mat)
			cv["skin_cube"] = cm
		mi.mesh = cv["skin_vox"] if not sg_on else cv["skin_cube" if _sg_cube > 0.0 else "skin_sm"]
	_rl_caves()   # а с реалистичными камнями вход целиком гладкий

func _sg_both(key: String, v: Variant) -> void:
	sg_mat.set_shader_parameter(key, v)
	_sg_blade_mat.set_shader_parameter(key, v)

# высота травинок, м (0 — травы нет)
func _sg_grass() -> float:
	return sg_def.height if sg_on and sg_def.blades else 0.0

# луг или голая земля — по цвету: зелёный и бирюзовый — трава, песочный, белый и серый — голая земля
static func _sg_green(b: SurfaceBiomeDef) -> float:
	return clampf((b.grass_color.g - b.grass_color.r) / 0.06, 0.0, 1.0)

# песок ли земля биома (0..1): рябь, искры. Само — по цвету: жёлтая голая земля
static func _sg_sandy(b: SurfaceBiomeDef) -> float:
	if b.sandy >= 0.0:
		return b.sandy
	var c := b.grass_color
	return 1.0 if c.r >= c.g and c.g > c.b and c.b < c.r * 0.85 and _sg_blades(b) <= 0.005 else 0.0

# снег ли земля биома (0..1): заструги, блеск, голубые тени. Само — по цвету: почти белая голая земля
static func _sg_snowy(b: SurfaceBiomeDef) -> float:
	if b.snowy >= 0.0:
		return b.snowy
	var c := b.grass_color
	return 1.0 if minf(c.r, minf(c.g, c.b)) > 0.7 and _sg_sandy(b) <= 0.0 and _sg_blades(b) <= 0.005 else 0.0

# сколько травинок в биоме (0..1)
static func _sg_blades(b: SurfaceBiomeDef) -> float:
	if b.blades >= 0.0:
		return b.blades
	# grass_tufts почти выключен (0.02 и меньше) — трава редеет и здесь, 0 — нет совсем
	return _sg_green(b) * clampf(b.grass_tufts / 0.02, 0.0, 1.0)

static func _sg_over(base: Color, over: Color) -> Color:
	return Color(base.lerp(Color(over, 1.0), over.a), 1.0)

# карта MAP_W×MAP_H: у каждой клетки — значение её биома
func _sg_cells(per_biome: PackedInt32Array) -> ImageTexture:
	var out := PackedByteArray()
	out.resize(MAP_W * MAP_H * 4)
	for i in MAP_W * MAP_H:
		out.encode_u32(i * 4, per_biome[mini(surf_bmap[i], per_biome.size() - 1)])
	return ImageTexture.create_from_image(Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_RGBA8, out))

# одноимённые настройки ground.tres → параметры шейдеров
const SG_BOTH := ["dry_color", "dry_amount", "dry_size", "spots", "spots_size", "grass_tint", "sand_edge_rough", "sand_edge_size", "sand_edge_soft"]
const SG_LAND := ["sand_own_color", "sand_tint", "grass_mix", "rock_edge_soft", "ground_bumps", "wet", "wet_height", "gloss"]
const SG_SAND := ["ripples", "ripple_size", "ripple_waves", "ripple_waves_size", "ripple_turn", "ripple_curve", "ripple_sharp", "ripple_patchy", "ripple_dark", "sand_shade", "sand_top",
	"sand_spots", "sand_spots_size", "sand_grain", "sand_pic", "glitter", "glitter_size", "sand_sheen", "sand_rim"]
# то же у снега, в том же порядке: настройки одинаковые
const SG_SNOW := ["snow_ripples", "snow_ripple_size", "snow_waves", "snow_waves_size", "snow_ripple_turn", "snow_ripple_curve", "snow_ripple_sharp", "snow_ripple_patchy", "snow_ripple_dark", "snow_shade", "snow_top",
	"snow_spots", "snow_spots_size", "snow_grain", "snow_pic", "snow_glitter", "snow_glitter_size", "snow_sheen", "snow_rim"]
const SG_BLADE := ["full_distance", "thinning", "height", "height_random", "height_patch", "width", "width_random", "sharp", "fluff", "tufts", "tuft_size",
	"bend", "light_soft", "tip_color", "tip_light", "root_dark", "color_random", "dry_blades", "wind", "wind_speed", "wind_wave", "wind_shiver",
	"push", "push_power", "blade_gloss", "flower_amount", "flower_size", "flower_height", "flower_clumps", "flower_second", "flower_center",
	"blade_tex_width", "blade_tex_tint", "flower_tex_height"]

# цвета, текстуры и настройки: зовётся и при правке ground.tres / world.tres на ходу
func _sg_params() -> void:
	var wd := _wdef()
	var d := sg_def
	var m := sg_mat
	var g := _sg_blade_mat
	var pics := d.blade_tex != null or d.flower_tex != null
	var grey := Color(0.5, 0.5, 0.5)
	m.shader = _sg_shader("res://shaders/ground_smooth.gdshader", d.pixel_textures, false)
	g.shader = _sg_shader("res://shaders/ground_blades.gdshader", d.pixel_textures and pics, pics)
	for key: String in SG_BOTH:
		_sg_both(key, d.get(key))
	for key: String in SG_BLADE:
		g.set_shader_parameter(key, d.get(key))
	_sg_thin_mat = 1.0
	# биомы: цвета
	var ca := PackedInt32Array()
	var cb := PackedInt32Array()
	var cs := PackedInt32Array()
	var ct := PackedInt32Array()
	_sg_live.clear()
	_sg_lush.clear()
	for x: SurfaceBiomeDef in _surf_biomes():
		_sg_lush.append(int(_sg_blades(x) > 0.005))   # без травинок шейдер не ставит и цветы
		ca.append(Color(x.grass_color, _sg_blades(x)).to_abgr32())
		cb.append(Color(x.cliff_color, clampf(x.flowers * 5.5, 0.0, 1.0)).to_abgr32())   # flowers — доля мест 0.3×0.3 м
		cs.append(Color(x.beach_color if x.beach_color.a > 0.0 else wd.sand_color, _sg_sandy(x)).to_abgr32())   # берег: свой у биома или общий; a — песок ли сама земля
		ct.append(Color(_sg_over(_sg_over(x.grass_color, d.blade_color), x.blade_color), clampf(x.blade_height / 4.0, 0.0, 1.0)).to_abgr32())
	_sg_both("biome_a", _sg_cells(ca))
	_sg_both("biome_b", _sg_cells(cb))
	m.set_shader_parameter("beach", _sg_cells(cs))
	g.set_shader_parameter("blade_map", _sg_cells(ct))
	_sg_cl = PackedInt32Array()   # биомы могли лечь иначе
	_sg_textures()
	_sg_both("sand_y", wd.water_level + wd.beach_height)
	m.set_shader_parameter("water_y", wd.water_level)
	_sg_both("rock_cos", _sr_cos())
	_sg_both("rock_cos_sand", cos(deg_to_rad(sg_def.rock_angle)))
	var far := _sg_far()
	m.set_shader_parameter("ground_dark", d.ground_dark if far > 0.0 else 0.0)
	m.set_shader_parameter("blade_far", maxf(far, 1.0) * 0.8)
	g.set_shader_parameter("far_m", far)
	g.set_shader_parameter("amount", Gfx.grass)
	g.set_shader_parameter("wind_dir", Vector2.from_angle(deg_to_rad(d.wind_turn)))
	g.set_shader_parameter("flower_1", wd.flower_color)
	g.set_shader_parameter("flower_2", wd.flower_color_2)
	g.set_shader_parameter("blade_pic", d.blade_tex != null)
	g.set_shader_parameter("blade_tex", _sg_pics.mips(d.blade_tex, grey) if d.blade_tex != null else null)
	g.set_shader_parameter("flower_tex", _sg_pics.mips(d.flower_tex, grey) if d.flower_tex != null else null)
	if d.flower_tex != null:
		g.set_shader_parameter("flower_tex_ratio", float(d.flower_tex.get_width()) / maxf(1.0, float(d.flower_tex.get_height())))
	_sr_refresh()

# песок и снег: рябь, тени, блеск → шейдер. Имена полей — SG_SAND и SG_SNOW, порядок в них важен
func _sg_loose() -> void:
	var o := {}
	for nm in ["wave", "way", "shine", "look", "spot", "shade", "top"]:
		o[nm] = PackedVector4Array()
	for names: Array in [SG_SAND, SG_SNOW]:
		var v: Array = names.map(func(nm: String) -> Variant: return sg_def.get(nm))
		var dir := Vector2.from_angle(deg_to_rad(v[4]))
		var shade: Color = (v[9] as Color).srgb_to_linear()
		var top: Color = (v[10] as Color).srgb_to_linear()
		o["wave"].append(Vector4(v[0], maxf(v[1], 0.02), v[2], maxf(v[3], 0.1)))
		o["way"].append(Vector4(dir.x, dir.y, v[5], v[7]))
		o["look"].append(Vector4(v[8], 0.5 + 0.36 * clampf(v[6], 0.0, 1.0), v[13], v[14]))
		o["shade"].append(Vector4(shade.r, shade.g, shade.b, shade.a))
		o["top"].append(Vector4(top.r, top.g, top.b, top.a))
		o["spot"].append(Vector4(v[11], maxf(v[12], 1.0), 0.0, 0.0))
		o["shine"].append(Vector4(v[15], maxf(v[16], 0.002), v[17], v[18]))
	for nm: String in o:
		sg_mat.set_shader_parameter("loose_" + nm, o[nm])
	sg_mat.set_shader_parameter("ripple_shore", sg_def.ripple_shore)

var _sg_cl := PackedInt32Array()   # биом → его слои текстур: что сейчас в layer_map

# страница «★ Вид земли» показывает этот биом: у него тоже должен быть свой слой картинок, даже если в этом мире его нет
var sg_show: SurfaceBiomeDef = null
var _sg_show_l := Vector2i(1, 0)   # его слои: земля, скалы

func _sg_show(b: SurfaceBiomeDef) -> void:
	if b == sg_show:
		return
	sg_show = b
	if b != null and surface and sg_on and sg_mat != null:
		_sg_textures()

# картинки и то, как они лежат: размер, вытянутость, поворот, сдвиг. Лёгкая часть _sg_params: зовётся на каждое движение ползунка
func _sg_textures() -> void:
	var d := sg_def
	var m := sg_mat
	for key: String in SG_LAND:
		m.set_shader_parameter(key, d.get(key))
	for key: String in SG_BOTH:
		_sg_both(key, d.get(key))
	_sg_loose()
	# слои текстур биомов. Слой 0 — луг, 1 — голая земля; дальше — свои у биомов
	var cl := PackedInt32Array()
	var gt: Array[Texture2D] = [d.grass_tex, d.sand_tex]
	var gn: Array[Texture2D] = [d.grass_normal, d.sand_normal]
	var gp := PackedVector4Array([Vector4(d.grass_size, d.grass_own_color, 1, d.grass_stretch), Vector4(d.sand_size, 0, 0, d.sand_stretch)])
	var gw := PackedVector4Array([PicTex.lay(d.grass_turn, d.grass_shift, d.grass_size, true), PicTex.lay(d.sand_turn, d.sand_shift, d.sand_size, true)])
	var rk := _SgRocks.new()
	_sg_rock(rk, d.rock_look, null)
	var steep := PackedByteArray()
	var bios := _surf_biomes().duplicate()
	var guest := sg_show != null and not bios.has(sg_show)   # на карте этого биома нет
	if guest:
		bios.append(sg_show)
	for x: SurfaceBiomeDef in bios:
		var meadow := _sg_green(x) * clampf(x.grass_tufts / 0.02, 0.0, 1.0) > 0.4
		var gl := 0 if meadow else 1
		if (x.ground_tex != null or x.ground_normal != null or x.ground_size > 0.0 or x.ground_own_color >= 0.0
				or x.ground_stretch != 1.0 or x.ground_turn != 0.0 or x.ground_shift != Vector2.ZERO) and gt.size() < SG_LAYERS:
			gt.append(x.ground_tex if x.ground_tex != null else gt[gl])
			gn.append(x.ground_normal if x.ground_normal != null or x.ground_tex != null else gn[gl])
			var size := x.ground_size if x.ground_size > 0.0 else gp[gl].x
			gp.append(Vector4(size, x.ground_own_color if x.ground_own_color >= 0.0 else gp[gl].y, gp[gl].z, gp[gl].w * x.ground_stretch))
			gw.append(PicTex.lay((d.grass_turn if meadow else d.sand_turn) + x.ground_turn, (d.grass_shift if meadow else d.sand_shift) + x.ground_shift, size, true))
			gl = gt.size() - 1
		if guest and x == sg_show:
			_sg_show_l = Vector2i(gl, 0)
			break
		var rl := 0
		var look := x.cliff_look if x.cliff_look != null else (d.rock_look if x.cliff_tex == null else null)
		if (x.cliff_look != null or x.cliff_tex != null or x.cliff_normal != null or x.cliff_size > 0.0 or x.cliff_own_color >= 0.0
				or x.cliff_scale != 1.0 or x.cliff_stretch != 1.0 or x.cliff_turn != 0.0 or x.cliff_shift != Vector2.ZERO) and rk.tex.size() < SG_LAYERS:
			_sg_rock(rk, look, x)
			rl = rk.tex.size() - 1
		if x == sg_show:
			_sg_show_l = Vector2i(gl, rl)
		steep.append(int(rk.par[rl].w > 0.0 or rk.par3[rl].w > 0.0))
		cl.append(Color8(gl, rl, roundi(_sg_snowy(x) * 255.0), 255).to_abgr32())
	if cl != _sg_cl:
		_sg_cl = cl
		m.set_shader_parameter("layer_map", _sg_cells(cl))
	var grey := Color(0.5, 0.5, 0.5)
	var flat := Color(0.5, 0.5, 1.0)
	m.set_shader_parameter("ground_tex", _sg_stack("ground", gt, grey))
	m.set_shader_parameter("ground_nrm", _sg_stack("ground_n", gn, flat))
	m.set_shader_parameter("rock_tex", _sg_stack("rock", rk.tex, grey))
	m.set_shader_parameter("rock_nrm", _sg_stack("rock_n", rk.nrm, flat))
	m.set_shader_parameter("rock_hgt", _sg_stack("rock_h", rk.hgt, grey, true))
	for i in gp.size():   # ноль в числовом поле не должен ломать картинку
		gp[i] = Vector4(maxf(gp[i].x, 0.05), gp[i].y, gp[i].z, maxf(gp[i].w, 0.05))
	m.set_shader_parameter("sand_size", gp[1].x)
	m.set_shader_parameter("sand_stretch", gp[1].w)
	m.set_shader_parameter("sand_lay", gw[1])
	for q: PackedVector4Array in [gp, gw, rk.par, rk.lay, rk.par2, rk.par3, rk.cover]:
		q.resize(SG_LAYERS)
	m.set_shader_parameter("ground_par", gp)
	m.set_shader_parameter("ground_lay", gw)
	m.set_shader_parameter("rock_par", rk.par)
	m.set_shader_parameter("rock_lay", rk.lay)
	m.set_shader_parameter("rock_par2", rk.par2)
	m.set_shader_parameter("rock_par3", rk.par3)
	m.set_shader_parameter("rock_cover", rk.cover)
	rk.crumb.resize(SG_LAYERS)
	m.set_shader_parameter("rock_crumb", rk.crumb)
	call("_sr_skin_now")      # глыбам в склонах — те же картинки
	m.set_shader_parameter("relief_far", _sg_relief_far())
	m.set_shader_parameter("rock_detail", d.rock_detail)
	_sg_push_prep(rk, cl)
	# где-то рельеф появился, пропал или стал подробнее — нужны другие меши
	_sg_steep = steep   # фоновые куски читают: массив новый, прежний не трогаем
	var sig := str([steep, d.rock_relief > 0.0, d.rock_detail, d.rock_angle])
	if _sg_steep_sig != "" and _sg_steep_sig != sig:
		_sg_remesh()
	_sg_steep_sig = sig
	m.set_shader_parameter("cube", maxf(_sg_cube_want(), 0.05))
	m.set_shader_parameter("cube_pic", d.rock_voxel_pic)
	m.set_shader_parameter("cube_grass", d.rock_voxel_grass)
	var sandy := PackedByteArray()
	for x: SurfaceBiomeDef in _surf_biomes():
		sandy.append(int(_sg_sandy(x) > 0.5))
	_sg_sandy_bi = sandy
	if _sg_cube != _sg_cube_want():
		if surf_lod.is_empty():
			_sg_cube = _sg_cube_want()   # мир ещё собирается
		else:
			_sg_revox()
	# дороги: слой стопки = вид дороги (config/roads)
	var rdt: Array[Texture2D] = []
	var rdn: Array[Texture2D] = []
	var rde := PackedVector4Array()
	var rdr := PackedVector4Array()
	var rdc := PackedVector4Array()
	var rdi := PackedVector4Array()
	var rdw := PackedVector4Array()
	var rl1 := PackedVector4Array()
	var rl2 := PackedVector4Array()
	for x: RoadDef in _road_defs():
		var c3 := x.line_color.srgb_to_linear()
		var c4 := x.side_color.srgb_to_linear()
		rl1.append(Vector4(c3.r, c3.g, c3.b, x.lines))
		rl2.append(Vector4(c4.r, c4.g, c4.b, maxf(x.road_stretch, 0.05)))
		rdt.append(x.road_tex)
		rdn.append(x.road_normal)
		rde.append(Vector4(x.road_edge_soft, x.road_edge_rough, x.grass_middle, x.grass_patches))
		rdr.append(Vector4(x.ruts, x.rut_gap * 0.5, x.rut_width, maxf(x.road_size, 0.05)))
		rdw.append(PicTex.lay(x.road_turn, x.road_shift, x.road_size, true))
		var c1 := x.road_color.srgb_to_linear()
		var c2 := x.road_tint.srgb_to_linear()
		rdc.append(Vector4(c1.r, c1.g, c1.b, x.road_own_color))
		rdi.append(Vector4(c2.r, c2.g, c2.b, x.cracks))
	for q: PackedVector4Array in [rde, rdr, rdc, rdi, rdw, rl1, rl2]:
		q.resize(16)
	m.set_shader_parameter("road_tex", _sg_stack("road", rdt, grey))
	m.set_shader_parameter("road_nrm", _sg_stack("road_n", rdn, flat))
	_sg_both("road_edge_par", rde)
	_sg_both("road_rut_par", rdr)
	m.set_shader_parameter("road_col", rdc)
	m.set_shader_parameter("road_tints", rdi)
	m.set_shader_parameter("road_lay", rdw)
	m.set_shader_parameter("road_line", rl1)
	m.set_shader_parameter("road_line2", rl2)
	m.set_shader_parameter("sand_tex", _sg_pics.mips(d.sand_tex, grey))
	m.set_shader_parameter("sand_nrm", _sg_pics.mips(d.sand_normal, flat))
	m.set_shader_parameter("bumpy", d.ground_bumps > 0.0 and (rdn.any(func(t: Texture2D) -> bool: return t != null) or gn.any(func(t: Texture2D) -> bool: return t != null)))

# стопки картинок и числа пород: слой = одна порода (или картинка скал биома)
class _SgRocks:
	var tex: Array[Texture2D] = []
	var nrm: Array[Texture2D] = []
	var hgt: Array[Texture2D] = []
	var par := PackedVector4Array()     # метров на картинку, свой цвет, вытянутость, рельеф, м
	var lay := PackedVector4Array()     # поворот и сдвиг
	var par2 := PackedVector4Array()    # неровности, тёмные трещины, крупный рисунок, налёт
	var par3 := PackedVector4Array()    # rgb — оттенок, a — большие выпуклости, м
	var crumb := PackedFloat32Array()   # мелкая крошка вблизи
	var cover := PackedVector4Array()   # rgb — цвет налёта, a — слои породы (rock_layers, только без породы)

# ещё один слой. look — порода (null — картинка скал, как раньше), x — биом, чьи поправки прибавить (null — общий слой)
func _sg_rock(rk: _SgRocks, look: CliffLookDef, x: SurfaceBiomeDef) -> void:
	var d := sg_def
	var turn := x.cliff_turn if x != null else 0.0
	var shift := x.cliff_shift if x != null else Vector2.ZERO
	var st := x.cliff_stretch if x != null else 1.0
	var zoom := d.rock_scale * (x.cliff_scale if x != null else 1.0)
	rk.crumb.append(look.crumb if look != null else 1.0)
	if look != null:
		var own := x != null and x.cliff_look == null   # порода общая: размер и цвет биом может поправить
		var size := x.cliff_size if own and x.cliff_size > 0.0 else look.rock_size
		var col := x.cliff_own_color if own and x.cliff_own_color >= 0.0 else look.rock_own_color
		var high := look.rock_height != null
		rk.tex.append(look.rock_tex)
		rk.nrm.append(look.rock_normal if look.rock_normal != null else _sg_nrm_of(look.rock_height))
		rk.hgt.append(look.rock_height)
		rk.par.append(Vector4(maxf(size * zoom, 0.05), col, maxf(look.rock_stretch * st, 0.05), look.relief * d.rock_relief if high else 0.0))
		rk.lay.append(PicTex.lay(180.0 + look.rock_turn + turn, look.rock_shift + shift))   # 180 — верх картинки вверху
		rk.par2.append(Vector4(look.bumps * d.rock_bumps, look.cavity if high else 0.0, look.spots, look.cover))
		var t := look.rock_tint.srgb_to_linear()
		var c := look.cover_color.srgb_to_linear()
		rk.par3.append(Vector4(t.r, t.g, t.b, look.bulge * d.rock_relief))
		rk.cover.append(Vector4(c.r, c.g, c.b, 0.0))
		return
	var pic := x.cliff_tex if x != null else null
	rk.tex.append(pic if pic != null else d.rock_tex)
	rk.nrm.append(x.cliff_normal if x != null and (x.cliff_normal != null or pic != null) else d.rock_normal)
	rk.hgt.append(null)
	rk.par.append(Vector4(maxf((x.cliff_size if x != null and x.cliff_size > 0.0 else d.rock_size) * zoom, 0.05),
		x.cliff_own_color if x != null and x.cliff_own_color >= 0.0 else d.rock_own_color, maxf(d.rock_stretch * st, 0.05), 0.0))
	rk.lay.append(PicTex.lay(d.rock_turn + turn, d.rock_shift + shift))
	rk.par2.append(Vector4(d.rock_bumps, 0.0, d.rock_big, 0.0))
	var tc := d.rock_tint.srgb_to_linear()
	rk.par3.append(Vector4(tc.r, tc.g, tc.b, 0.0))
	rk.cover.append(Vector4(0.0, 0.0, 0.0, d.rock_layers))

# карты нормалей нет — посчитать из карты высоты
func _sg_nrm_of(h: Texture2D) -> Texture2D:
	if h == null:
		return null
	var im := _sg_pics.image(h)
	var key := "nrm|" + _sg_pics.stamp(h)
	if im != null and not _sg_arr.has(key):
		im = im.duplicate() as Image
		im.convert(Image.FORMAT_RGB8)
		im.bump_map_to_normal_map(float(im.get_width()) / 64.0)
		_sg_arr[key] = ImageTexture.create_from_image(im)
	return _sg_arr.get(key)

var _sg_steep := PackedByteArray()   # биом → есть ли у его скал рельеф
var _sg_steep_sig := ""

# до скольких метров от камеры виден рельеф: подробные куски стоят только вокруг героя (0 — выключен)
func _sg_relief_far() -> float:
	if sg_def.rock_relief <= 0.0:
		return 0.0
	return maxf(1.0, float(Gfx.ground(_wdef()).y) * 8.0 * CELL - 2.0)

# ближние куски — заново, в фоне
func _sg_remesh() -> void:
	var pc := _cell_of(player.global_position)
	var near: Array[Vector2i] = []
	for k: Vector2i in surf_lod:
		if int(surf_lod[k]) <= 2 and not _surf_redo.has(k):
			near.append(k)
	near.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - pc).length_squared() < (b - pc).length_squared())
	_surf_redo.append_array(near)

# варианты шейдера: чёткие пиксели (pixel_textures) и картинки с прозрачностью (без них видеокарте легче)
func _sg_shader(path: String, pixel: bool, pics: bool) -> Shader:
	var src := load(path) as Shader
	if not pixel and not pics:
		return src
	var key := "%s|%s|%s" % [path, pixel, pics]
	if not _sg_shaders.has(key):
		var code := src.code
		if pixel:
			# только картинки; карты мира и шум остаются плавными
			code = code.replace("filter_linear_mipmap_anisotropic", "filter_nearest_mipmap").replace("filter_linear_mipmap", "filter_nearest_mipmap")
		if pics:
			code = code.replace("//PICTURES", "#define PICTURES")
		var sh := Shader.new()
		sh.code = code
		_sg_shaders[key] = sh
	return _sg_shaders[key]

# стопка текстур одного размера (по самой крупной, не больше 2048)
func _sg_stack(key: String, list: Array[Texture2D], empty: Color, high := false) -> Texture2DArray:
	var ims: Array[Image] = []
	var size := 4
	var sig := str(sg_def.pixel_textures)
	for t: Texture2D in list:
		var im := _sg_pics.image(t) if t != null else null
		ims.append(im)
		sig += "|" + _sg_pics.stamp(t)
		if im != null:
			size = maxi(size, mini(2048, maxi(im.get_width(), im.get_height())))
	if _sg_arr.has(key) and String(_sg_arr[key][0]) == sig:
		return _sg_arr[key][1]
	for i in ims.size():
		if ims[i] == null:
			ims[i] = PicTex.empty(empty, size)
		else:
			ims[i] = ims[i].duplicate() as Image
			if ims[i].get_size() != Vector2i(size, size):
				ims[i].resize(size, size, Image.INTERPOLATE_NEAREST if sg_def.pixel_textures else Image.INTERPOLATE_CUBIC)
		if high:
			ims[i].convert(Image.FORMAT_L8)   # карта высоты: один канал
		ims[i].generate_mipmaps()
	var arr := Texture2DArray.new()
	arr.create_from_images(ims)
	_sg_arr[key] = [sig, arr]
	return arr

# до какого расстояния видны травинки: ступень «Подробность вдали» его сокращает
func _sg_far() -> float:
	if not sg_def.blades or Gfx.grass <= 0.0:
		return 0.0
	return sg_def.distance * [0.5, 0.75, 1.0][int(Gfx.value("detail"))]

# ───── ЗЕМЛЯ ─────

const SG_SUNK: Array[Vector2i] = [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3), Vector2i(2, 2), Vector2i(-2, 2), Vector2i(2, -2), Vector2i(-2, -2),
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

# высота гладкой земли; под полом домов и пещер чуть ниже, чтобы не торчала сквозь доски
func _sg_h(px: float, pz: float) -> float:
	var h := _surf_raw(px, pz)
	for r: Rect2 in _surf_cut:
		if r.has_point(Vector2(px, pz)):
			return h - _lk_vs
	return h

# стена плато: видимая земля отступает вглубь на полтора метра, за глыбы. Иначе вдали, где сетка крупнее, она торчала бы между ними.
# У подножия стены точки на самом её склоне тоже опускаются: оставаясь на своей высоте среди опущенных, они торчали острыми зубцами до трёх метров
func _sg_sunk(x: int, z: int, h: float) -> float:
	var low := h
	var high := h
	for o: Vector2i in SG_SUNK:
		var v := surf_hm[clampi(z + o.y, 0, surf_hn - 1) * surf_hn + clampi(x + o.x, 0, surf_hn - 1)]
		low = minf(low, v)
		high = maxf(high, v)
	return low if h - low > (0.8 if high - low > 5.0 else 3.0) else h

# кусок 16×16 м. Зовётся из потоков: карту высот только читает
func _sg_chunk(key: Vector2i, step: int, sb: RefCounted) -> void:
	var st: int = {1: 1, 2: 1, 4: 2, 8: 4}.get(step, 8)   # шаг сетки в отсчётах карты высот (0.5 м)
	var k := int(round(CELL / HM_RES))
	var n := 8 * k / st
	var w := n + 1
	var gx := key.x * k
	var gz := key.y * k
	var hn := surf_hn
	var hm := surf_hm
	var ox := float(gx) * HM_RES
	var oz := float(gz) * HM_RES
	var cs := HM_RES * float(st)
	var cuts: Array[Rect2] = []
	var me := Rect2(ox, oz, 16.0, 16.0)
	for r: Rect2 in _surf_cut:
		if r.intersects(me):
			cuts.append(r)
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var ii := PackedInt32Array()
	vv.resize(w * w)
	nn.resize(w * w)
	var walls := not plat_b.is_empty()
	for j in w:
		var z := mini(gz + j * st, hn - 1)
		var zr := z * hn
		var zu := maxi(z - st, 0) * hn
		var zd := mini(z + st, hn - 1) * hn
		for i in w:
			var x := mini(gx + i * st, hn - 1)
			var h := hm[zr + x]
			var p := Vector3(ox + float(i) * cs, h, oz + float(j) * cs)
			if walls and plat_b[mini(z / k, MAP_H - 1) * MAP_W + mini(x / k, MAP_W - 1)] % 2 == 1:
				p.y = _sg_sunk(x, z, h)
			for r: Rect2 in cuts:
				if r.has_point(Vector2(p.x, p.z)):
					p.y -= _lk_vs
					break
			vv[j * w + i] = p
			# наклон — по соседям на карте, а не по граням куска: на стыках кусков свет одинаковый
			nn[j * w + i] = Vector3(hm[zr + maxi(x - st, 0)] - hm[zr + mini(x + st, hn - 1)], 2.0 * cs, hm[zu + x] - hm[zd + x]).normalized()
			if walls and p.y < h - 3.0 and plat_b[mini(z / k, MAP_H - 1) * MAP_W + mini(x / k, MAP_W - 1)] % 2 == 1:   # утоплена: это камень, а не трава
				nn[j * w + i] = Vector3(hm[zr + maxi(x - 4, 0)] - hm[zr + mini(x + 4, hn - 1)], 0.5, hm[maxi(z - 4, 0) * hn + x] - hm[mini(z + 4, hn - 1) * hn + x]).normalized()
	var cube := _sg_cube
	var fine := _sg_fine(nn, w, key) if step <= 2 and cube <= 0.0 else PackedByteArray()
	var vox := _sg_vox_cells(key, n, st) if cube > 0.0 else PackedByteArray()
	if not vox.is_empty():
		fine.resize(n * n)
		for j in n:
			for i in n:
				fine[j * n + i] = vox[(j + 1) * (n + 2) + i + 1]
	# диагональ каждой клетки — вдоль меньшего перепада: края обрывов без зубцов
	for j in n:
		for i in n:
			if not fine.is_empty() and fine[j * n + i] == 1:
				continue   # скала: её клетки мельче или из кубиков, они ниже
			var a := j * w + i
			var b := a + 1
			var c := a + w
			var d := c + 1
			if absf(vv[a].y - vv[d].y) <= absf(vv[b].y - vv[c].y):
				ii.append_array([a, b, d, a, d, c])
			else:
				ii.append_array([a, b, c, b, d, c])
	# «юбка» по краю: закрывает щели на стыке кусков разной подробности
	var drop := Vector3(0.0, 0.4 + cs, 0.0)
	for side in 4:
		for i in n:
			var p0: int
			var p1: int
			match side:
				0: p0 = i + 1; p1 = i
				1: p0 = n * w + i; p1 = n * w + i + 1
				2: p0 = i * w; p1 = (i + 1) * w
				_: p0 = (i + 1) * w + n; p1 = i * w + n
			var q := vv.size()
			if not vox.is_empty():
				# рядом стена из кубиков: у соседа другой подробности она стоит чуть иначе, юбка длиннее
				var y := maxf(vv[p0].y, vv[p1].y)
				drop.y = maxf(0.4 + cs, y - _sg_low(vv[p0], cs) + 0.3)
			vv.append_array([vv[p0], vv[p1], vv[p1] - drop, vv[p0] - drop])
			nn.append_array([nn[p0], nn[p1], nn[p1], nn[p0]])
			ii.append_array([q, q + 1, q + 2, q, q + 2, q + 3])
	if not vox.is_empty():
		_sg_vox_add(sb, vv, nn, ii, vox, n, ox, oz, cs, step, cuts)
	elif not fine.is_empty():
		_sg_fine_add(sb, vv, nn, ii, fine, w, gx, gz, step)
	sb.vv = vv
	sb.nn = nn
	sb.ii = ii

# ───── РЕЛЬЕФ СКАЛ ─────
# Стена обрыва в карте высот — это клетка 0.5 м, вытянутая на несколько метров вниз. Здесь такие клетки делятся
# на кусочки около rock_detail, а выступы и трещины выдвигает шейдер по карте высоты породы: поэтому рельеф
# меняется ползунком сразу. Щелей нет: сторона клетки делится по своей длине, одинаково для обоих соседей,
# а там, где скала кончается, выдвигать нечего. Столкновения прежние — по карте высот.

const SG_SIDES: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
const SG_SOFT := 3.2      # рельеф берётся мягче сетки во столько раз, как и в шейдере: иначе точка через одну торчит зубом
const SG_AROUND: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]   # клетки вокруг вершины

# какие клетки куска делить (пусто — ни одной)
func _sg_fine(nn: PackedVector3Array, w: int, key: Vector2i) -> PackedByteArray:
	var out := PackedByteArray()
	if sg_def.rock_relief <= 0.0 or _sg_steep.is_empty():
		return out
	var edge := cos(deg_to_rad(sg_def.rock_angle)) + 0.02
	var n := w - 1
	var k := n / 8   # клеток сетки на клетку карты
	var any := false
	out.resize(n * n)
	for j in w:
		for i in w:
			if nn[j * w + i].y >= edge:
				continue
			var c := mini(key.y + j / k, MAP_H - 1) * MAP_W + mini(key.x + i / k, MAP_W - 1)
			if _sg_steep[mini(surf_bmap[c], _sg_steep.size() - 1)] == 0 or not plat_b.is_empty() and plat_b[c] % 2 == 1:
				continue      # стены плато сложены из глыб (07f6d_plat_wall.gd): земля под ними не выпирает
			any = true
			for q: Vector2i in SG_AROUND:
				var x := i + q.x
				var y := j + q.y
				if x >= 0 and y >= 0 and x < n and y < n:
					out[y * n + x] = 1
	return out if any else PackedByteArray()

# наклон самой стены у вершины: из граней вокруг главнее крутые, иначе у кромки обрыва он был бы «наполовину вверх»
func _sg_wall_n(x: int, z: int) -> Vector2:
	var hn := surf_hn
	var g := Vector2.ZERO
	var sum := 0.0
	for q: Vector2i in SG_AROUND:
		var a := clampi(z + q.y, 0, hn - 2) * hn + clampi(x + q.x, 0, hn - 2)
		var h0 := surf_hm[a]
		var h1 := surf_hm[a + 1]
		var h2 := surf_hm[a + hn]
		var h3 := surf_hm[a + hn + 1]
		var s := Vector2(h1 - h0 + h3 - h2, h2 - h0 + h3 - h1) * 0.5 / HM_RES
		var k := s.length_squared() + 0.0001
		g += s * k
		sum += k
	g /= -sum
	return g / sqrt(g.length_squared() + 1.0)

# сколько места рельефу у вершины, 0..1. Где стена круто поворачивает (угол, тонкий гребень), соседние точки двигались бы навстречу
# друг другу и проходили насквозь: треугольники выворачивались и торчали острыми пиками. То же у самого края скалы
func _sg_room(x: int, z: int) -> float:
	var hn := surf_hn
	var me := _sg_wall_n(x, z)
	var turn := 0.0
	var least := 1.0
	var edge := cos(deg_to_rad(sg_def.rock_angle))
	for q: Vector2i in SG_SIDES:
		var i := clampi(x + q.x, 1, hn - 2)
		var j := clampi(z + q.y, 1, hn - 2)
		turn = maxf(turn, me.distance_squared_to(_sg_wall_n(i, j)))
		var c := j * hn + i
		var gx := surf_hm[c - 1] - surf_hm[c + 1]
		var gz := surf_hm[c - hn] - surf_hm[c + hn]
		least = minf(least, 1.0 - smoothstep(edge - 0.2, edge + 0.02, 2.0 * HM_RES / sqrt(gx * gx + gz * gz + 4.0 * HM_RES * HM_RES)))
	var out := minf(1.0, least + 0.4) if turn < 0.16 else minf(minf(1.0, 0.4 / sqrt(turn)) ** 1.5, least + 0.4)
	return out

# у входов в пещеры и домов рельефа нет: там стоят свои стены, и скала должна к ним подходить вплотную
func _sg_away(p: Vector3) -> float:
	var out := 1.0
	for r: Rect2 in _surf_cut:
		var d := Vector2(maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0), maxf(maxf(r.position.y - p.z, p.z - r.end.y), 0.0)).length()
		out = minf(out, clampf((d - 1.5) / 2.0, 0.0, 1.0))
	return out

# на сколько частей делить сторону: степень двойки
func _sg_cut(a: Vector3, b: Vector3, wa: float, wb: float, size: float) -> int:
	if wa <= 0.0 and wb <= 0.0:
		return 1
	var far := a.distance_to(b)
	var c := 1
	while far > size * float(c) * 1.42 and c < 64:
		c *= 2
	return c

func _sg_fine_add(sb: RefCounted, vv: PackedVector3Array, nn: PackedVector3Array, ii: PackedInt32Array, fine: PackedByteArray, w: int, gx: int, gz: int, step: int) -> void:
	var n := w - 1
	var edge := cos(deg_to_rad(sg_def.rock_angle))
	# дальние куски вдвое грубее; край куска всегда грубый — тогда он сходится с соседом любой подробности
	var rim := maxf(sg_def.rock_detail, 0.1) * 2.0
	var size := rim * (0.5 if step <= 1 else 1.0)
	var uv := PackedVector2Array()
	uv.resize(vv.size())
	var uv2 := uv.duplicate()
	# насколько вершина — скала (0 — земля) и наклон стены в ней
	var kw := PackedFloat32Array()
	kw.resize(w * w)
	var wl := PackedVector2Array()
	wl.resize(w * w)
	for j in w:
		for i in w:
			for q: Vector2i in SG_AROUND:
				var x := i + q.x
				var y := j + q.y
				if x >= 0 and y >= 0 and x < n and y < n and fine[y * n + x] == 1:
					kw[j * w + i] = (1.0 - smoothstep(edge - 0.2, edge + 0.02, nn[j * w + i].y)) * _sg_away(vv[j * w + i])
					if kw[j * w + i] > 0.0:
						kw[j * w + i] = minf(kw[j * w + i], _sg_room(gx + i, gz + j))
					wl[j * w + i] = _sg_wall_n(gx + i, gz + j)
					break
	# «юбка» на краю куска едет вместе со скалой и чуть глубже её. Раньше она стояла на месте, и там, где рельеф уходил внутрь,
	# торчала из стены тонким лезвием
	for side in 4:
		for i in n:
			var p0: int = [i + 1, n * w + i, i * w, (i + 1) * w + n][side]
			var p1: int = [i, n * w + i + 1, (i + 1) * w, i * w + n][side]
			var at := w * w + (side * n + i) * 4
			for e in 4:
				var q: int = p0 if e == 0 or e == 3 else p1
				if kw[q] <= 0.0:
					continue
				var h := wl[q]
				vv[at + e] -= Vector3(h.x, sqrt(maxf(1.0 - h.length_squared(), 0.0)), h.y) * 0.3 * kw[q]
				uv[at + e] = Vector2(kw[q], 1.0)
				uv2[at + e] = h
	for j in n:
		for i in n:
			if fine[j * n + i] == 0:
				continue
			var a := j * w + i
			var b := a + 1
			var c := a + w
			var d := c + 1
			# стороны: a–b, c–d, a–c, b–d
			var e0 := _sg_cut(vv[a], vv[b], kw[a], kw[b], size if j > 0 else rim)
			var e1 := _sg_cut(vv[c], vv[d], kw[c], kw[d], size if j < n - 1 else rim)
			var e2 := _sg_cut(vv[a], vv[c], kw[a], kw[c], size if i > 0 else rim)
			var e3 := _sg_cut(vv[b], vv[d], kw[b], kw[d], size if i < n - 1 else rim)
			var nx := maxi(e0, e1)
			var nz := maxi(e2, e3)
			var q := vv.size()
			for y in nz + 1:
				for x in nx + 1:
					# на общей стороне — только те точки, что есть и у соседа: лишние слипаются с ними
					var fx := float(x) / float(nx)
					var fz := float(y) / float(nz)
					if y == 0:
						fx = float(x * e0 / nx) / float(e0)
					elif y == nz:
						fx = float(x * e1 / nx) / float(e1)
					if x == 0:
						fz = float(y * e2 / nz) / float(e2)
					elif x == nx:
						fz = float(y * e3 / nz) / float(e3)
					vv.append(vv[a].lerp(vv[b], fx).lerp(vv[c].lerp(vv[d], fx), fz))
					nn.append(nn[a].lerp(nn[b], fx).lerp(nn[c].lerp(nn[d], fx), fz).normalized())
					uv.append(Vector2(lerpf(lerpf(kw[a], kw[b], fx), lerpf(kw[c], kw[d], fx), fz), 1.0))
					uv2.append(wl[a].lerp(wl[b], fx).lerp(wl[c].lerp(wl[d], fx), fz))
			for y in nz:
				for x in nx:
					var p := q + y * (nx + 1) + x
					ii.append_array([p, p + 1, p + nx + 2, p, p + nx + 2, p + nx + 1])
	sb.uv = uv
	sb.uv2 = uv2

# ───── ГДЕ СТЕНА ВИДНА ─────
# Рельеф двигает только картинку, столкновения остались по карте высот. Тем, кто стоит на стене или висит на верёвке,
# нужно знать, где стена видна: то же, что делает vertex() в ground_smooth.gdshader, но на процессоре.

var _sg_rocks: _SgRocks                         # породы, как их видит шейдер
var _sg_push_rl := PackedByteArray()            # биом → слой породы
var _sg_push_h: Array[Image] = []               # слой → карта высоты той подробности, что берёт сетка скалы (null — нет)
var _sg_push_n: Image                           # шум больших выпуклостей
var sg_push_v := 0                              # растёт, когда рельеф поменялся: кто запомнил ответ — спросит заново

func _sg_push_prep(rk: _SgRocks, cl: PackedInt32Array) -> void:
	_sg_rocks = rk
	_sg_push_rl.resize(cl.size())
	for i in cl.size():
		_sg_push_rl[i] = (cl[i] >> 8) & 255
	_sg_push_h.clear()
	_sg_push_n = null
	sg_push_v += 1

func _sg_push_pic(l: int) -> Image:
	if _sg_push_h.is_empty():
		_sg_push_h.resize(_sg_rocks.hgt.size())
	if _sg_push_h[l] == null:
		var im := _sg_pics.image(_sg_rocks.hgt[l])
		if im == null:
			return null
		im = im.duplicate() as Image
		im.convert(Image.FORMAT_L8)
		var side := clampi(int(_sg_rocks.par[l].x / maxf(sg_def.rock_detail, 0.05) / SG_SOFT), 4, im.get_width())
		im.resize(side, side, Image.INTERPOLATE_TRILINEAR)
		_sg_push_h[l] = im
	return _sg_push_h[l]

# точка картинки, которая повторяется; u, v — в долях картинки
func _sg_px(im: Image, u: float, v: float) -> float:
	var w := im.get_width()
	var h := im.get_height()
	var x := u * float(w) - 0.5
	var y := v * float(h) - 0.5
	var x0 := floori(x)
	var y0 := floori(y)
	var a := posmod(x0, w)
	var b := posmod(x0 + 1, w)
	var c := posmod(y0, h)
	var d := posmod(y0 + 1, h)
	return lerpf(lerpf(im.get_pixel(a, c).r, im.get_pixel(b, c).r, x - float(x0)), lerpf(im.get_pixel(a, d).r, im.get_pixel(b, d).r, x - float(x0)), y - float(y0))

func _sg_lay(p: Vector2, lay: Vector4, side: float, st: float) -> Vector2:
	var s := lay.y * -side
	var d := p - Vector2(lay.z * side, lay.w)
	return Vector2(lay.x * d.x + s * d.y, (lay.x * d.y - s * d.x) / st)

## на сколько метров видимая стена в точке p выступает наружу от столкновений, вдоль [наклон стены по x, z]; меньше нуля — впадина
func _sg_push(p: Vector3) -> float:
	if not sg_on or not surface:
		return 0.0
	if _sg_cube > 0.0:
		return _sg_cube * 0.7   # кубики: угол ступеньки торчит из ровной стены на полкубика по диагонали
	if sg_def.rock_relief <= 0.0 or _sg_rocks == null or _sg_push_rl.is_empty():
		return 0.0
	var c := _cell_of(p)
	if c.x < 0 or c.y < 0 or c.x >= MAP_W or c.y >= MAP_H:
		return 0.0
	var l := int(_sg_push_rl[mini(surf_bmap[c.y * MAP_W + c.x], _sg_push_rl.size() - 1)])
	var par := _sg_rocks.par[l]
	var big := _sg_rocks.par3[l].w
	if par.w <= 0.0 and big <= 0.0:
		return 0.0
	# насколько здесь скала и куда она смотрит: по четырём углам клетки, как у сетки
	var edge := cos(deg_to_rad(sg_def.rock_angle))
	var hn := surf_hn
	var gx := clampf(p.x / HM_RES, 1.0, float(hn - 3))
	var gz := clampf(p.z / HM_RES, 1.0, float(hn - 3))
	var x0 := int(gx)
	var z0 := int(gz)
	var k := 0.0
	var wl := Vector2.ZERO
	for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var x := x0 + q.x
		var z := z0 + q.y
		var w := (gx - float(x0) if q.x == 1 else 1.0 - gx + float(x0)) * (gz - float(z0) if q.y == 1 else 1.0 - gz + float(z0))
		var i := z * hn + x
		var ny := Vector3(surf_hm[i - 1] - surf_hm[i + 1], 2.0 * HM_RES, surf_hm[i - hn] - surf_hm[i + hn]).normalized().y
		k += w * minf(1.0 - smoothstep(edge - 0.2, edge + 0.02, ny), _sg_room(x, z))
		wl += _sg_wall_n(x, z) * w
	k *= _sg_away(p)
	if k <= 0.0:
		return 0.0
	var n := Vector3(wl.x, sqrt(maxf(1.0 - wl.length_squared(), 0.0)), wl.y)
	var push := 0.0
	var im := _sg_push_pic(l) if par.w > 0.0 else null
	if im != null:
		var lay := _sg_rocks.lay[l]
		var u := p / par.x
		var w := Vector3(pow(absf(n.x), 4.0), pow(absf(n.y), 4.0), pow(absf(n.z), 4.0))
		w /= w.x + w.y + w.z
		var h := Vector3.ZERO
		if w.x > 0.05:
			var a := _sg_lay(Vector2(u.z, u.y), lay, -1.0 if n.x > 0.0 else 1.0, par.z)
			h.x = _sg_px(im, a.x, a.y)
		if w.y > 0.05:
			var a := _sg_lay(Vector2(u.x, u.z), Vector4(lay.x, lay.y, -lay.z, -lay.w), -1.0, par.z)   # сверху картинка не зеркалится
			h.y = _sg_px(im, a.x, a.y)
		if w.z > 0.05:
			var a := _sg_lay(Vector2(u.x, u.y), lay, 1.0 if n.z > 0.0 else -1.0, par.z)
			h.z = _sg_px(im, a.x, a.y)
		var m := Vector3(w.x + h.x * 0.35 * smoothstep(0.0, 0.2, w.x), w.y + h.y * 0.35 * smoothstep(0.0, 0.2, w.y), w.z + h.z * 0.35 * smoothstep(0.0, 0.2, w.z))
		var top := maxf(m.x, maxf(m.y, m.z)) - 0.2
		m = Vector3(maxf(m.x - top, 0.0), maxf(m.y - top, 0.0), maxf(m.z - top, 0.0))
		push = (h.dot(m) / (m.x + m.y + m.z) - 0.6) * par.w
	if big > 0.0:
		if _sg_push_n == null:
			_sg_push_n = (_sg_noise.get_image().duplicate() as Image)
			_sg_push_n.clear_mipmaps()
			_sg_push_n.resize(64, 64, Image.INTERPOLATE_TRILINEAR)
		var b := _sg_px(_sg_push_n, (p.x + p.z * 0.37) / 23.0, (p.y * 1.4 + p.z * 0.21) / 23.0) * 0.5 \
				+ _sg_px(_sg_push_n, (p.z - p.x * 0.43) / 17.0 + 0.4, (p.y * 1.2 - p.x * 0.17) / 17.0 + 0.4) * 0.5 - 0.5
		push += (b - 0.05) * 1.6 * big
	return push * k
# ───── СКАЛЫ ИЗ КУБИКОВ ─────
# Галочка rock_voxels: крутые клетки рисуются столбиками из кубиков, как земля до гладкой (07f, _surf_chunk_data), а пологая земля
# и трава вокруг остаются гладкими. Щелей на границе нет: бок столбика доходит ровно до края гладкой клетки.
# В сетке: uv.y = 2 — это кубики, uv2.x — камень ли верх столбика, uv2.y — сколько метров до его верха.

var _sg_cube := 0.0                       # сторона кубика, м (0 — скалы гладкие). Читают потоки
var _sg_sandy_bi := PackedByteArray()     # биом → песок ли его земля: песок держится и на склонах покруче

# кубик укладывается в клетку карты высот (0.5 м) целое число раз
func _sg_cube_want() -> float:
	if not sg_def.rock_voxels:
		return 0.0
	return HM_RES / float(maxi(1, int(round(HM_RES / (sg_def.rock_voxel_size if sg_def.rock_voxel_size > 0.0 else _lk_vs)))))

# галочка или размер кубика поменялись на ходу: вся земля заново, ближняя первой
func _sg_revox() -> void:
	_surf_wait_all()   # фоновые куски читают _sg_cube
	_sg_cube = _sg_cube_want()
	_sg_caves()
	var pc := _cell_of(player.global_position)
	_surf_redo.clear()
	_big_redo()
	for k: Vector2i in surf_lod.keys():
		_surf_redo.append(k)
	_surf_redo.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - pc).length_squared() < (b - pc).length_squared())
	_gfx_again = true

# самое низкое место вокруг точки
func _sg_low(p: Vector3, r: float) -> float:
	var out := p.y
	for q: Vector2i in SG_AROUND:
		out = minf(out, _surf_raw(p.x + (float(q.x) * 4.0 + 2.0) * r, p.z + (float(q.y) * 4.0 + 2.0) * r))
	return out

# клетки куска и полоса в одну клетку вокруг: 1 — стена из кубиков. Считается по карте высот, поэтому соседние куски согласны
func _sg_vox_cells(key: Vector2i, n: int, st: int) -> PackedByteArray:
	var hn := surf_hn
	var hm := surf_hm
	var k := int(round(CELL / HM_RES))
	var x0 := key.x * k - st
	var z0 := key.y * k - st
	var edge := cos(deg_to_rad(sg_def.rock_angle)) + 0.04
	var m := n + 2
	var out := PackedByteArray()
	out.resize(m * m)
	var any := false
	# n.y < edge, без корня: наклон в квадрате больше tan²
	var lim := 4.0 * HM_RES * HM_RES * float(st * st)
	var t0 := lim * (1.0 / (edge * edge) - 1.0)
	var t1 := lim * (1.0 / ((edge - 0.14) * (edge - 0.14)) - 1.0)
	for j in m + 1:
		var z := clampi(z0 + j * st, 0, hn - 1)
		var zr := z * hn
		var zu := maxi(z - st, 0) * hn
		var zd := mini(z + st, hn - 1) * hn
		for i in m + 1:
			var x := clampi(x0 + i * st, 0, hn - 1)
			var a := hm[zr + maxi(x - st, 0)] - hm[zr + mini(x + st, hn - 1)]
			var b := hm[zu + x] - hm[zd + x]
			var s := a * a + b * b
			if s <= t0:
				continue
			if s <= t1:
				var bi := surf_bmap[mini(z / k, MAP_H - 1) * MAP_W + mini(x / k, MAP_W - 1)]
				if bi < _sg_sandy_bi.size() and _sg_sandy_bi[bi] == 1:
					continue
			any = true
			if i > 0 and j > 0:
				out[(j - 1) * m + i - 1] = 1
			if i < m and j > 0:
				out[(j - 1) * m + i] = 1
			if i > 0 and j < m:
				out[j * m + i - 1] = 1
			if i < m and j < m:
				out[j * m + i] = 1
	return out if any else PackedByteArray()

func _sg_vox_add(sb: RefCounted, vv: PackedVector3Array, nn: PackedVector3Array, ii: PackedInt32Array, vox: PackedByteArray, n: int, ox: float, oz: float, cs: float, step: int, cuts: Array[Rect2]) -> void:
	var cube := _sg_cube
	var sn := maxi(1, int(round(cs / (cube * float(step) + 0.05))))   # столбиков в стороне клетки: вдали они толще
	var c := cs / float(sn)
	var w := n * sn + 2
	var m := n + 2
	# высоты столбиков и полосы вокруг; INF — там гладкая земля
	var hh := PackedFloat32Array()
	hh.resize(w * w)
	hh.fill(INF)
	var top := PackedFloat32Array()   # камень ли верх
	top.resize(m * m)
	var edge := cos(deg_to_rad(sg_def.rock_angle))
	var bumps := _surf_rel > 0 and _surf_rn != null
	for j in m:
		for i in m:
			if vox[j * m + i] == 0:
				continue
			var x := ox + float(i - 1) * cs
			var z := oz + float(j - 1) * cs
			var a := _surf_raw(x, z)
			var b := _surf_raw(x + cs, z)
			var d := _surf_raw(x, z + cs)
			var e := _surf_raw(x + cs, z + cs)
			var g := Vector2(b - a + e - d, d - a + e - b) * 0.5 / cs
			top[j * m + i] = 1.0 - smoothstep(edge - 0.1, edge + 0.02, 1.0 / sqrt(1.0 + g.length_squared()))
			for v in range(maxi(0, (j - 1) * sn + 1), mini(w, j * sn + 1)):
				for u in range(maxi(0, (i - 1) * sn + 1), mini(w, i * sn + 1)):
					var px := ox + (float(u) - 0.5) * c
					var pz := oz + (float(v) - 0.5) * c
					var h: float
					if step <= 2:
						var fx := (px - x) / cs
						h = lerpf(lerpf(a, b, fx), lerpf(d, e, fx), (pz - z) / cs)
					else:
						h = _surf_raw(px, pz)
					h = roundf(h / cube) * cube
					if bumps:
						h += float(clampi(int(round(_surf_rn.get_noise_2d(px, pz) * 2.2 * float(_surf_rel))), -_surf_rel, _surf_rel)) * cube
					for r: Rect2 in cuts:
						if r.has_point(Vector2(px, pz)):
							h -= _lk_vs
							break
					hh[v * w + u] = h
	var uv := PackedVector2Array()
	uv.resize(vv.size())
	var uv2 := uv.duplicate()
	var gw := n + 1
	var last := w - 2
	# бока, что идут подряд вдоль стены и одинаковы, — одной гранью. Для каждой из 4 сторон: последняя грань, её низ, верх и камень
	var run := PackedInt32Array()
	run.resize(w * 4)
	run.fill(-1)
	var run_y := PackedVector3Array()
	run_y.resize(w * 4)
	for v in range(1, w - 1):
		var j := (v - 1) / sn
		for u in range(1, w - 1):
			var h := hh[v * w + u]
			# где столбиков нет, грань обрывается
			if h == INF:
				run[0] = -1
				run[2] = -1
				run[u * 4 + 1] = -1
				run[u * 4 + 3] = -1
				continue
			var i := (u - 1) / sn
			var rock := top[(j + 1) * m + i + 1]
			var x0 := ox + float(u - 1) * c
			var z0 := oz + float(v - 1) * c
			var x1 := x0 + c
			var z1 := z0 + c
			# верх; подряд идущие столбики одной высоты — одной гранью
			if u == 1 or hh[v * w + u - 1] != h or top[(j + 1) * m + (u - 2) / sn + 1 if u > 1 else 0] != rock:
				var u2 := u + 1
				while u2 <= last and hh[v * w + u2] == h and top[(j + 1) * m + (u2 - 1) / sn + 1] == rock:
					u2 += 1
				var q := vv.size()
				var xe := ox + float(u2 - 1) * c
				vv.append_array([Vector3(x0, h, z0), Vector3(xe, h, z0), Vector3(xe, h, z1), Vector3(x0, h, z1)])
				nn.append_array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
				uv.append_array([Vector2(0, 2), Vector2(0, 2), Vector2(0, 2), Vector2(0, 2)])
				uv2.append_array([Vector2(rock, 0), Vector2(rock, 0), Vector2(rock, 0), Vector2(rock, 0)])
				ii.append_array([q, q + 1, q + 2, q, q + 2, q + 3])
			# бока: a → b — ребро столбика, если смотреть на бок снаружи, слева направо
			for s in 4:
				var a: Vector2
				var b: Vector2
				var d: Vector2i
				match s:
					0:
						d = Vector2i(0, 1); a = Vector2(x0, z1); b = Vector2(x1, z1)
					1:
						d = Vector2i(1, 0); a = Vector2(x1, z1); b = Vector2(x1, z0)
					2:
						d = Vector2i(0, -1); a = Vector2(x1, z0); b = Vector2(x0, z0)
					_:
						d = Vector2i(-1, 0); a = Vector2(x0, z0); b = Vector2(x0, z1)
				var nh := hh[(v + d.y) * w + u + d.x]
				var rim := u + d.x < 1 or u + d.x > last or v + d.y < 1 or v + d.y > last
				var la := nh
				var lb := nh
				if nh == INF:
					# край гладкой клетки — прямая между её вершинами
					var p: Vector3
					var r: Vector3
					if d.x == 0:
						var row := (j + (1 if d.y > 0 else 0)) * gw + i
						p = vv[row]
						r = vv[row + 1]
						la = lerpf(p.y, r.y, (a.x - p.x) / cs)
						lb = lerpf(p.y, r.y, (b.x - p.x) / cs)
					else:
						var col := j * gw + i + (1 if d.x > 0 else 0)
						p = vv[col]
						r = vv[col + gw]
						la = lerpf(p.y, r.y, (a.y - p.z) / cs)
						lb = lerpf(p.y, r.y, (b.y - p.z) / cs)
					if maxf(la, lb) > h:
						# гладкая кромка выше столбика: её торец смотрит на столбик
						var ha := maxf(la, h)
						var hb := maxf(lb, h)
						_sg_vox_side(vv, nn, uv, uv2, ii, b, a, h, h, hb, ha, Vector3(-d.x, 0, -d.y), 1.0)
				if rim:
					# стык кусков: у соседа другой подробности стена стоит чуть иначе — бок уходит вниз с запасом
					var low := minf(minf(la, lb), h)
					low = minf(low, _sg_low(Vector3((a.x + b.x) * 0.5, low, (a.y + b.y) * 0.5), cs)) - 0.3
					la = low
					lb = low
				# вдоль x (s 0 и 2) сосед по ряду, вдоль z (1 и 3) — по столбцу
				var ri := s if d.x == 0 else u * 4 + s
				if la == lb and la < h:
					var same := Vector3(la, h, rock)
					var q0 := run[ri]
					if q0 >= 0 and run_y[ri] == same and (d.x != 0 or u > 1):
						# к нам грань пришла слева: у сторон 0 и 3 растёт край b, у 1 и 2 — край a
						var e := q0 + (1 if s == 0 or s == 3 else 0)
						var f := q0 + (2 if s == 0 or s == 3 else 3)
						var to := b if s == 0 or s == 3 else a
						vv[e] = Vector3(to.x, vv[e].y, to.y)
						vv[f] = Vector3(to.x, vv[f].y, to.y)
						continue
					run[ri] = vv.size()
					run_y[ri] = same
				else:
					run[ri] = -1
				if minf(la, lb) < h:
					_sg_vox_side(vv, nn, uv, uv2, ii, a, b, minf(la, h), minf(lb, h), h, h, Vector3(d.x, 0, d.y), rock)
	sb.uv = uv
	sb.uv2 = uv2

# бок: низ и верх у края a и у края b
func _sg_vox_side(vv: PackedVector3Array, nn: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, ii: PackedInt32Array, a: Vector2, b: Vector2, la: float, lb: float, ha: float, hb: float, n: Vector3, rock: float) -> void:
	var q := vv.size()
	# на волос ниже: на стыке граней не просвечивает фон
	vv.append_array([Vector3(a.x, ha, a.y), Vector3(b.x, hb, b.y), Vector3(b.x, lb - 0.006, b.y), Vector3(a.x, la - 0.006, a.y)])
	nn.append_array([n, n, n, n])
	uv.append_array([Vector2(0, 2), Vector2(0, 2), Vector2(0, 2), Vector2(0, 2)])
	uv2.append_array([Vector2(rock, 0), Vector2(rock, 0), Vector2(rock, hb - lb), Vector2(rock, ha - la)])
	ii.append_array([q, q + 1, q + 2, q, q + 2, q + 3])

# ───── ТРАВИНКИ ─────

# пушистая трава — ещё и гуще: до двух с половиной раз
func _sg_density() -> float:
	return sg_def.density * (1.0 + 1.5 * sg_def.fluff)

func _sg_build_meshes(force := false) -> void:
	var d := sg_def
	var sig := str([_sg_far() > 0.0, _sg_density(), d.flowers, d.petals, d.petal_width, d.blade_tex != null, d.flower_tex != null])
	_sg_pc = Vector2i(-9999, -9999)   # плитки — переставить заново: могло поменяться и расстояние
	if sig == _sg_msig and not force:
		return
	_sg_msig = sig
	_sg_meshes.clear()
	if _sg_far() <= 0.0:
		return
	var area := SG_TILE * SG_TILE
	var total := int(_sg_density() * area)
	for k in SG_PARTS.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = 77   # один и тот же порядок: редкая плитка — первые травинки густой
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var ix := PackedInt32Array()
		for i in int(float(total) * float(SG_PARTS[k])):
			var x := rng.randf() * SG_TILE
			var z := rng.randf() * SG_TILE
			var rank := Vector2(float(i) / float(total), 0.0)
			var q := v.size()
			if d.blade_tex != null:
				# своя картинка: прямоугольник
				for pt: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]:
					v.append(Vector3(x, pt.y, z))
					uv.append(Vector2(pt.x, 0))
					uv2.append(rank)
				ix.append_array([q, q + 1, q + 2, q + 1, q + 3, q + 2])
			elif float(SG_PARTS[k]) > 0.45:
				# вблизи травинка гнётся: два колена
				for pt: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 0.5), Vector2(1, 0.5), Vector2(0, 1)]:
					v.append(Vector3(x, pt.y, z))
					uv.append(Vector2(pt.x, 0))
					uv2.append(rank)
				ix.append_array([q, q + 1, q + 2, q + 1, q + 3, q + 2, q + 2, q + 3, q + 4])
			else:
				for pt: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]:
					v.append(Vector3(x, pt.y, z))
					uv.append(Vector2(pt.x, 0))
					uv2.append(rank)
				ix.append_array([q, q + 1, q + 2])
		if sg_def.flowers:
			var fr := RandomNumberGenerator.new()
			fr.seed = 78
			var fc := int(SG_FLOWERS * area)
			for i in fc:
				_sg_flower(Vector2(fr.randf(), fr.randf()) * SG_TILE, float(i) / float(fc), fr.randf() * TAU, v, uv, uv2, ix)
		if v.is_empty():
			_sg_meshes.append(null)
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, _sg_blade_mat)
		_sg_meshes.append(m)

# стебель, лепестки и серединка (или две плоскости со своей картинкой); все точки стоят в корне, форму по UV раздвигает шейдер
func _sg_flower(at: Vector2, rank: float, a0: float, v: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, ix: PackedInt32Array) -> void:
	var add := func(t: float, off: Vector2, kind: float) -> void:
		v.append(Vector3(at.x, t, at.y))
		uv.append(off)
		uv2.append(Vector2(rank, kind))
	var q := v.size()
	if sg_def.flower_tex != null:
		for turn: float in [0.0, PI * 0.5]:
			q = v.size()
			var o := Vector2.from_angle(0.05 + a0 / TAU * 0.6 + turn)   # x + y > 0: по знаку шейдер узнаёт бок
			for pt: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]:
				add.call(pt.y, o * pt.x, 4.0)
			ix.append_array([q, q + 1, q + 2, q + 1, q + 3, q + 2])
		return
	var s := Vector2.from_angle(a0)
	add.call(0.0, -s, 1.0)
	add.call(0.0, s, 1.0)
	add.call(1.0, Vector2.ZERO, 1.0)
	ix.append_array([q, q + 1, q + 2])
	var half := sg_def.petal_width * 5.0 / float(sg_def.petals)   # полуширина лепестка, рад
	for p in sg_def.petals:
		var a := a0 + TAU * float(p) / float(sg_def.petals)
		q = v.size()
		add.call(1.0, Vector2.ZERO, 2.0)
		add.call(1.0, Vector2.from_angle(a - half) * 0.75, 2.0)
		add.call(1.0, Vector2.from_angle(a), 2.0)
		add.call(1.0, Vector2.from_angle(a + half) * 0.75, 2.0)
		ix.append_array([q, q + 1, q + 2, q, q + 2, q + 3])
	q = v.size()
	for p in 4:
		add.call(1.0, Vector2.from_angle(a0 + PI * 0.5 * float(p)) * 0.28 , 3.0)
	ix.append_array([q, q + 1, q + 2, q, q + 2, q + 3])

var _sg_thin := 1.0        # насколько реже обычного трава вдали: по этому числу подобраны меши плиток (Gfx, «Держать плавность»)
var _sg_thin_mat := 1.0    # то же в шейдере: он догоняет плавно

# меши — не реже, чем сейчас рисует шейдер: реже становятся в конце перехода, гуще — в начале
func _sg_thin_tick() -> void:
	if _sg_thin_mat != Gfx.steady_thin:
		_sg_thin_mat = Gfx.steady_thin
		_sg_blade_mat.set_shader_parameter("thinning", sg_def.thinning * _sg_thin_mat)
	var to := Gfx.steady_thin_to()
	if to != _sg_thin and (to < _sg_thin or is_equal_approx(_sg_thin_mat, to)):
		_sg_thin = to
		_sg_pc = Vector2i(-9999, -9999)

func _sg_part(d: float) -> int:
	var need := pow(sg_def.full_distance / maxf(d, sg_def.full_distance), sg_def.thinning * _sg_thin)   # та же густота, что в шейдере
	for k in range(SG_PARTS.size() - 1, -1, -1):
		if need <= float(SG_PARTS[k]):
			return k
	return 0

# каждый кадр: где герой; при переходе на новую плитку — переставить дальние вперёд
func _sg_tick(delta: float) -> void:
	_sg_hot(delta)
	if not sg_on or not is_instance_valid(_sg_root) or cam == null:
		return
	_sg_thin_tick()
	_sg_blade_mat.set_shader_parameter("hero", player.global_position)
	var tr := _cr_tramplers()
	var cut := 0.8
	if scr == "create" and CFG.char_create_grass < 1.0:
		# окно создания: на всём круге, где ходит камера, трава ниже, иначе она закрывает героя
		var f := player.global_position - Vector3(0, 0.9, 0)
		tr = PackedVector4Array([Vector4(f.x, f.y, f.z, (Vector2(CFG.char_create_cam.x, CFG.char_create_cam.z).length() + 1.0) * 1.5)])
		cut = 1.0 - CFG.char_create_grass
	_sg_blade_mat.set_shader_parameter("critter_cut", cut)
	_sg_blade_mat.set_shader_parameter("critter_n", tr.size())
	if not tr.is_empty():
		_sg_blade_mat.set_shader_parameter("critters", tr)
	var cp := cam.global_position
	_sg_blade_mat.set_shader_parameter("eye", cp)
	var pc := Vector2i(int(floor(cp.x / SG_STEP)), int(floor(cp.z / SG_STEP)))
	if pc == _sg_pc:
		return
	_sg_pc = pc
	var far := _sg_far()
	var want := {}
	if far > 0.0 and not _sg_meshes.is_empty():
		var c := Vector2(cp.x, cp.z)
		var r := int(ceil(far / SG_TILE)) + 1
		var t0 := Vector2i((c / SG_TILE).floor())
		var last := int(ceil(float(MAP_W) * CELL / SG_TILE))
		for y in range(maxi(0, t0.y - r), mini(last, t0.y + r + 1)):
			for x in range(maxi(0, t0.x - r), mini(last, t0.x + r + 1)):
				var o := Vector2(x, y) * SG_TILE
				var near := Vector2(maxf(0.0, maxf(o.x - c.x, c.x - o.x - SG_TILE)), maxf(0.0, maxf(o.y - c.y, c.y - o.y - SG_TILE))).length()
				near = maxf(0.0, near - SG_STEP * 1.5)   # запас: до следующей проверки камера успеет подойти
				if near < far and _sg_grows(Vector2i(x, y)):
					want[Vector2i(x, y)] = _sg_part(near)
	var free: Array[MeshInstance3D] = []
	for t: Vector2i in _sg_tiles.keys():
		if not want.has(t):
			free.append(_sg_tiles[t])
			_sg_tiles.erase(t)
	for t: Vector2i in want:
		var mi: MeshInstance3D = _sg_tiles.get(t)
		if mi == null:
			if free.is_empty():
				mi = MeshInstance3D.new()
				_sg_root.add_child(mi)
			else:
				mi = free.pop_back()
			mi.position = Vector3(float(t.x) * SG_TILE, 0.0, float(t.y) * SG_TILE)
			mi.custom_aabb = _sg_box(t)
			_sg_tiles[t] = mi
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sg_def.blade_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ms := _sg_meshes[int(want[t])]
		if mi.mesh != ms:
			mi.mesh = ms
	for mi in free:
		mi.queue_free()

# растёт ли на плитке хоть что-нибудь: под водой, на пляже и на голой земле рисовать нечего (те же условия, что в шейдере)
func _sg_grows(t: Vector2i) -> bool:
	if not _sg_live.has(t):
		_sg_live[t] = _sg_grows_at(t)
	return _sg_live[t]

func _sg_grows_at(t: Vector2i) -> bool:
	var n := int(SG_TILE / CELL)
	var lush := false
	for y in range(maxi(0, t.y * n - 1), mini(MAP_H, (t.y + 1) * n + 2)):
		for x in range(maxi(0, t.x * n - 1), mini(MAP_W, (t.x + 1) * n + 2)):
			if _sg_lush[mini(surf_bmap[y * MAP_W + x], _sg_lush.size() - 1)] != 0:
				lush = true
				break
		if lush:
			break
	if not lush:
		return false
	var low := _wdef().water_level + _wdef().beach_height + 0.1
	var k := int(SG_TILE / HM_RES)
	for j in range(t.y * k - 1, (t.y + 1) * k + 2):
		for i in range(t.x * k - 1, (t.x + 1) * k + 2):
			if surf_hm[clampi(j, 0, surf_hn - 1) * surf_hn + clampi(i, 0, surf_hn - 1)] > low:
				return true
	return false

# коробка плитки по высотам земли: по ней движок отбрасывает плитки за кадром
func _sg_box(t: Vector2i) -> AABB:
	var k := int(SG_TILE / HM_RES)
	var lo := INF
	var hi := -INF
	for j in range(0, k + 1, 2):
		for i in range(0, k + 1, 2):
			var h := surf_hm[mini(t.y * k + j, surf_hn - 1) * surf_hn + mini(t.x * k + i, surf_hn - 1)]
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return AABB(Vector3(-1.0, lo - 1.0, -1.0), Vector3(SG_TILE + 2.0, hi - lo + 2.0 + maxf(sg_def.height * 8.0 * maxf(1.0, sg_def.flower_height), sg_def.flower_tex_height * 1.5), SG_TILE + 2.0))

# правка config/ground.tres при запущенной из редактора игре
func _sg_hot(delta: float) -> void:
	if not OS.has_feature("editor"):
		return
	_sg_t += delta
	if _sg_t < 1.0:
		return
	_sg_t = 0.0
	var painted := sg_on and _sg_pics.painted()
	if _sg_changed():
		_sg_reload()
	elif not painted:
		return
	if sg_on != bool(Gfx.value("ground")):
		_sg_switch()   # сняли или поставили галочку smooth в инспекторе
	elif sg_on and is_instance_valid(_sg_root):
		_sg_params()
		_sg_build_meshes()
	_log("Гладкая земля обновлена" if sg_on else "Земля из кубиков", Color(0.7, 0.9, 1.0))
