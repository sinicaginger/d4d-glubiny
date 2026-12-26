extends "res://scripts/dungeon/07f7_horizon.gd"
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
	var mt := int(FileAccess.get_modified_time(SG_CONFIG))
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
	_sg_blade_mat.set_shader_parameter("no_grass", ImageTexture.create_from_image(ci))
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
		var mi := cv["skin"] as MeshInstance3D
		if not is_instance_valid(mi):
			continue
		if not cv.has("skin_vox"):
			if not sg_on:
				continue
			cv["skin_vox"] = mi.mesh
			var arr := mi.mesh.surface_get_arrays(0)
			arr[Mesh.ARRAY_NORMAL] = cv["skin_n"]
			var sm := ArrayMesh.new()
			sm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			sm.surface_set_material(0, sg_mat)
			cv["skin_sm"] = sm
		mi.mesh = cv["skin_sm"] if sg_on else cv["skin_vox"]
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
const SG_BOTH := ["dry_color", "dry_amount", "dry_size", "spots", "spots_size", "grass_tint", "sand_edge_rough"]
const SG_LAND := ["sand_own_color", "sand_tint", "rock_tint", "grass_mix",
	"rock_edge_soft", "rock_big", "rock_layers", "ground_bumps", "rock_bumps", "wet", "gloss"]
const SG_SAND := ["ripples", "ripple_size", "ripple_waves", "ripple_waves_size", "ripple_curve", "ripple_shore", "glitter", "glitter_size", "sand_sheen", "sand_rim"]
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
	_sg_both("rock_cos", cos(deg_to_rad(d.rock_angle)))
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

var _sg_cl := PackedInt32Array()   # биом → его слои текстур: что сейчас в layer_map

# картинки и то, как они лежат: размер, вытянутость, поворот, сдвиг. Лёгкая часть _sg_params: зовётся на каждое движение ползунка
func _sg_textures() -> void:
	var d := sg_def
	var m := sg_mat
	for key: String in SG_LAND + SG_SAND:
		m.set_shader_parameter(key, d.get(key))
	m.set_shader_parameter("ripple_dir", Vector2.from_angle(deg_to_rad(d.ripple_turn)))
	# слои текстур биомов. Слой 0 — луг, 1 — голая земля; дальше — свои у биомов
	var cl := PackedInt32Array()
	var gt: Array[Texture2D] = [d.grass_tex, d.sand_tex]
	var gn: Array[Texture2D] = [d.grass_normal, d.sand_normal]
	var gp := PackedVector4Array([Vector4(d.grass_size, d.grass_own_color, 1, d.grass_stretch), Vector4(d.sand_size, 0, 0, d.sand_stretch)])
	var gw := PackedVector4Array([PicTex.lay(d.grass_turn, d.grass_shift, d.grass_size, true), PicTex.lay(d.sand_turn, d.sand_shift, d.sand_size, true)])
	var rt: Array[Texture2D] = [d.rock_tex]
	var rn: Array[Texture2D] = [d.rock_normal]
	var rp := PackedVector4Array([Vector4(d.rock_size, d.rock_own_color, d.rock_stretch, 0)])
	var rw := PackedVector4Array([PicTex.lay(d.rock_turn, d.rock_shift)])
	for x: SurfaceBiomeDef in _surf_biomes():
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
		var rl := 0
		if (x.cliff_tex != null or x.cliff_normal != null or x.cliff_size > 0.0 or x.cliff_own_color >= 0.0
				or x.cliff_stretch != 1.0 or x.cliff_turn != 0.0 or x.cliff_shift != Vector2.ZERO) and rt.size() < SG_LAYERS:
			rt.append(x.cliff_tex if x.cliff_tex != null else rt[0])
			rn.append(x.cliff_normal if x.cliff_normal != null or x.cliff_tex != null else rn[0])
			rp.append(Vector4(x.cliff_size if x.cliff_size > 0.0 else rp[0].x, x.cliff_own_color if x.cliff_own_color >= 0.0 else rp[0].y, rp[0].z * x.cliff_stretch, 0))
			rw.append(PicTex.lay(d.rock_turn + x.cliff_turn, d.rock_shift + x.cliff_shift))
			rl = rt.size() - 1
		cl.append(Color8(gl, rl, 0, 255).to_abgr32())
	if cl != _sg_cl:
		_sg_cl = cl
		m.set_shader_parameter("layer_map", _sg_cells(cl))
	var grey := Color(0.5, 0.5, 0.5)
	var flat := Color(0.5, 0.5, 1.0)
	m.set_shader_parameter("ground_tex", _sg_stack("ground", gt, grey))
	m.set_shader_parameter("ground_nrm", _sg_stack("ground_n", gn, flat))
	m.set_shader_parameter("rock_tex", _sg_stack("rock", rt, grey))
	m.set_shader_parameter("rock_nrm", _sg_stack("rock_n", rn, flat))
	for i in gp.size():   # ноль в числовом поле не должен ломать картинку
		gp[i] = Vector4(maxf(gp[i].x, 0.05), gp[i].y, gp[i].z, maxf(gp[i].w, 0.05))
	for i in rp.size():
		rp[i] = Vector4(maxf(rp[i].x, 0.05), rp[i].y, maxf(rp[i].z, 0.05), 0.0)
	m.set_shader_parameter("sand_size", gp[1].x)
	m.set_shader_parameter("sand_stretch", gp[1].w)
	m.set_shader_parameter("sand_lay", gw[1])
	for q: PackedVector4Array in [gp, gw, rp, rw]:
		q.resize(SG_LAYERS)
	m.set_shader_parameter("ground_par", gp)
	m.set_shader_parameter("ground_lay", gw)
	m.set_shader_parameter("rock_par", rp)
	m.set_shader_parameter("rock_lay", rw)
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
func _sg_stack(key: String, list: Array[Texture2D], empty: Color) -> Texture2DArray:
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

# высота гладкой земли; под полом домов и пещер чуть ниже, чтобы не торчала сквозь доски
func _sg_h(px: float, pz: float) -> float:
	var h := _surf_raw(px, pz)
	for r: Rect2 in _surf_cut:
		if r.has_point(Vector2(px, pz)):
			return h - _lk_vs
	return h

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
	for j in w:
		var z := mini(gz + j * st, hn - 1)
		var zr := z * hn
		var zu := maxi(z - st, 0) * hn
		var zd := mini(z + st, hn - 1) * hn
		for i in w:
			var x := mini(gx + i * st, hn - 1)
			var h := hm[zr + x]
			var p := Vector3(ox + float(i) * cs, h, oz + float(j) * cs)
			for r: Rect2 in cuts:
				if r.has_point(Vector2(p.x, p.z)):
					p.y -= _lk_vs
					break
			vv[j * w + i] = p
			# наклон — по соседям на карте, а не по граням куска: на стыках кусков свет одинаковый
			nn[j * w + i] = Vector3(hm[zr + maxi(x - st, 0)] - hm[zr + mini(x + st, hn - 1)], 2.0 * cs, hm[zu + x] - hm[zd + x]).normalized()
	# диагональ каждой клетки — вдоль меньшего перепада: края обрывов без зубцов
	for j in n:
		for i in n:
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
			vv.append_array([vv[p0], vv[p1], vv[p1] - drop, vv[p0] - drop])
			nn.append_array([nn[p0], nn[p1], nn[p1], nn[p0]])
			ii.append_array([q, q + 1, q + 2, q, q + 2, q + 3])
	sb.vv = vv
	sb.nn = nn
	sb.ii = ii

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

func _sg_part(d: float) -> int:
	var need := pow(sg_def.full_distance / maxf(d, sg_def.full_distance), sg_def.thinning)   # та же густота, что в шейдере
	for k in range(SG_PARTS.size() - 1, -1, -1):
		if need <= float(SG_PARTS[k]):
			return k
	return 0

# каждый кадр: где герой; при переходе на новую плитку — переставить дальние вперёд
func _sg_tick(delta: float) -> void:
	_sg_hot(delta)
	if not sg_on or not is_instance_valid(_sg_root) or cam == null:
		return
	_sg_blade_mat.set_shader_parameter("hero", player.global_position)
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
