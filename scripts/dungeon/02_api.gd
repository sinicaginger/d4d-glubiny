extends "res://scripts/dungeon/01_data.gd"
# ГЛУБИНЫ · подземелье · объявления функций, которые вызываются раньше, чем определены (генерируется автоматически)
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# Эти функции вызываются из «ранних» файлов, а написаны в «поздних».
# GDScript требует, чтобы функция была объявлена в классе или его предках, поэтому здесь —
# пустые заготовки; настоящий код в файле, указанном справа (он их переопределяет).
# Файл генерируется автоматически — если добавишь функцию и Godot скажет «Function not found in base self»,
# просто добавь сюда такую же заготовку.

func _inv_bg_input(ev: InputEvent) -> void:
	pass  # → 06_inventory.gd

func _slot_hover(kind: String, key: Variant) -> void:
	pass  # → 06_inventory.gd

func _slot_input(ev: InputEvent, kind: String, key: Variant) -> void:
	pass  # → 06_inventory.gd

func _burst(pos: Vector3, col: Color, n: int, spd := 4.0) -> void:
	pass  # → 07_map_gen.gd

func _cc(c: Vector2i) -> Vector3:
	return Vector3()  # → 07_map_gen.gd

func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i()  # → 07_map_gen.gd

func _idx(x: int, y: int) -> int:
	return 0  # → 07_map_gen.gd

func _look_flat() -> Vector3:
	return Vector3()  # → 07_map_gen.gd

func _lock_valid() -> bool:
	return false  # → 10_enemies.gd

func _lock_point() -> Vector3:
	return Vector3()  # → 10_enemies.gd

func _flurry_on() -> bool:
	return false  # → 10_enemies.gd

func _popup(pos: Vector3, text: String, col: Color) -> void:
	pass  # → 07_map_gen.gd

func _walk(c: Vector2i) -> bool:
	return false  # → 07_map_gen.gd

func _wall_neighbors(c: Vector2i) -> int:
	return 0  # → 07_map_gen.gd

func _hit_door(c: Vector2i, power: int) -> bool:
	return false  # → 08_hazards.gd

func _flash_enemy(e: Dictionary) -> void:
	pass  # → 10_enemies.gd

func _gain_xp(_amount: int, _kind := "", _name := "", _told := false) -> void:
	pass  # → 10_enemies.gd

func _hit_enemy(e: Dictionary, base: float, dir: Vector3, push: float, stun := 0.0, elem := "") -> void:
	pass  # → 10_enemies.gd

func _hurt_player(amount: float, from_pos: Vector3, src: Dictionary = {}, blockable := true) -> void:
	pass  # → 10_enemies.gd

func _noise_at(p: Vector3, radius: float) -> void:
	pass  # → 10_enemies.gd

func _lab_note(what: String, e: Dictionary, v := 0.0) -> void:
	pass  # → 12d_lab.gd

func _spawn_enemy(pos: Vector3, kind: String, lvl := 0) -> Dictionary:
	return {}  # → 10_enemies.gd

func _summon(pos: Vector3, kind: String, n: int) -> void:
	pass  # → 10_enemies.gd

# есть ли у героя уровни (config/hero_grow.tres → enabled выключает их)
func _lv_on() -> bool:
	return true  # → 12z4_hero_grow.gd

# сколько в герое силы, если мерить уровнем врагов: для цвета имён, подсказок и выбора дел. С уровнями — сам уровень
func _might() -> int:
	return int(get("level"))  # → 12z4_hero_grow.gd

# то же, но без оружия: кулаки, ноша, ковка
# уровень героя для прибавок: без уровней он ничего не даёт
func _own_lvl() -> int:
	return int(get("level")) if _lv_on() else 1

func _body_lvl() -> int:
	return int(get("level"))  # → 12z4_hero_grow.gd

# прибавка к урону оружия: с уровнями — за уровень героя, без них — за силу самой вещи
func _dmg_up(_w: Dictionary) -> float:
	return float(int(get("level")) - 1) * 0.5  # → 12z4_hero_grow.gd

func _near_lvl() -> int:
	return int(get("level"))  # → 12z4_hero_grow.gd

# «, 20 опыта» в словах о награде; без уровней — ничего
func _xp_txt(n: int, sep := ", ") -> String:
	return "%s%d опыта" % [sep, n] if _lv_on() else ""

func _lvl_word() -> String:
	return "Ур. %d   " % int(get("level")) if _lv_on() else ""

func _xp_potion() -> void:
	pass  # → 12z4_hero_grow.gd

func _grow_sum() -> Vector2:
	return Vector2.ZERO  # → 12z4_hero_grow.gd

func _xp_need() -> int:
	return 0  # → 10_enemies.gd

func _break_barrel(i: int) -> void:
	pass  # → 11_combat.gd

func _drop_gold(pos: Vector3, amount: int) -> void:
	pass  # → 11_combat.gd

func _drop_item(pos: Vector3, it: Dictionary, thrown := false) -> void:
	pass  # → 11_combat.gd

func _drop_relic(pos: Vector3, rid: String) -> void:
	pass  # → 11_combat.gd

func _nearest_enemy(pos: Vector3, maxd: float, skip: Array) -> Dictionary:
	return {}  # → 11_combat.gd

func _spawn_proj(pos: Vector3, dir: Vector3, spd: float, fp: bool, dmg: float, col: Color, big := 1.0, ex: Dictionary = {}) -> void:
	pass  # → 11_combat.gd

func _decorate(th: Dictionary, props := true) -> void:
	pass  # → 12_run.gd

func _end_run(won: bool) -> void:
	pass  # → 12_run.gd

func _finish_floor() -> void:
	pass  # → 12_run.gd

func _is_boss_floor() -> bool:
	return false  # → 12_run.gd

func _label3d(text: String, col: Color, y: float, size := 40) -> Label3D:
	return null  # → 12_run.gd

func _make_spikes(c: Vector2i, fixed := false) -> void:
	pass  # → 12_run.gd

func _make_theme() -> Dictionary:
	return {}  # → 12_run.gd

func _new_run(c: int) -> void:
	pass  # → 12_run.gd

func _next_floor() -> void:
	pass  # → 12_run.gd

func _spawn_altar(c: Vector2i, rid: String) -> void:
	pass  # → 12_run.gd

func _spawn_event(c: Vector2i, kind: String) -> void:
	pass  # → 12_run.gd

func _spawn_hatch(c: Vector2i) -> void:
	pass  # → 12_run.gd

func _spawn_merchant(c: Vector2i) -> void:
	pass  # → 12_run.gd

func _sprite3d(tex: Texture2D, px: float, y: float) -> Sprite3D:
	return null  # → 12_run.gd

func _draw_overlay() -> void:
	pass  # → 13_hud.gd

func _set_menu(labels: Array, ids: Array) -> void:
	pass  # → 13_hud.gd

func _prog_bonus() -> Dictionary:
	return {}  # → 12c_progress.gd

func _prog_kill(_e: Dictionary) -> void:
	pass  # → 12c_progress.gd

func _prog_level_up() -> void:
	pass  # → 12c_progress.gd

func _prog_xp_mul() -> float:
	return 1.0  # → 12c_progress.gd

# «Зачем драться» (config/purpose.tres) → 12n6_purpose.gd: сколько опыта стоит дело, доля опыта за врага, отвлечён ли враг едой
func _purpose_on() -> bool:
	return false

func _xp_worth(_kind: String, amount: int, _per := -1.0, _lvl := -1) -> int:
	return amount

func _xp_foe_k(_e: Dictionary) -> float:
	return 1.0

func _lure_k(_e: Dictionary) -> float:
	return 1.0

func _prog_vs(_e: Dictionary) -> float:
	return 1.0  # → 12c_progress.gd

func _prog_hurt_mul() -> float:
	return 1.0  # → 12d_skills.gd

func _skills_clear() -> void:
	pass  # → 12d_skills.gd

func _hot_label(_i: int) -> String:
	return ""  # → 12d_skills.gd

func _prog_save(_h: Dictionary) -> void:
	pass  # → 12c_progress.gd

func _prog_load(_h: Dictionary) -> void:
	pass  # → 12c_progress.gd

func _set_scr(s: String) -> void:
	pass  # → dungeon.gd

func _connect_ui() -> void:
	pass

func _emit_voxels(_st: SurfaceTool, _c: Vector2i, _wcol: Color, _ccol: Color) -> void:
	pass

func _dig(_pos: Vector3, _radius: float) -> bool:
	return false

func _ray_solid(_from: Vector3, _dir: Vector3, _max_dist: float) -> Vector3:
	return Vector3.INF

func _make_pool(_c: Vector2i, _depth: float, _kind: String) -> void:
	pass  # → 08b_rooms.gd

func _spawn_mark(_c: Vector2i, _ch: String, _th: Dictionary) -> void:
	pass  # → 09_custom_level.gd

func _prefab_mode() -> bool:
	return false  # → 07c_prefabs.gd

func _place_prefabs(_want: int) -> bool:
	return false  # → 07c_prefabs.gd

func _connect_prefabs() -> void:
	pass  # → 07c_prefabs.gd

func _lk_prepare() -> void:
	pass  # → 07d_voxel_look.gd

func _make_chunk_vox(_key: Vector2i) -> void:
	pass  # → 07d_voxel_look.gd

func _gen_noise_map(_want: int) -> void:
	pass  # → 07e_noise_caves.gd

func _noise_lakes() -> void:
	pass  # → 07e_noise_caves.gd

func _bfs_dry(_from: Vector2i) -> PackedInt32Array:
	return PackedInt32Array()  # → 12_run.gd

func _unpool(_c: Vector2i) -> void:
	pass  # → 08b_rooms.gd

func _detour_at(_c: Vector2i) -> int:
	return -1

func _use_rope() -> void:
	pass

func _spawn_climb(_cz: Dictionary) -> void:
	pass

func _rope_tex() -> Texture2D:
	return null

func _bld_solid(_p: Vector3) -> bool:
	return false

func _vs_climb_mesh(_tex: Texture2D, _tiles: int) -> ArrayMesh:
	return null

func _vs_material(_lit: bool) -> ShaderMaterial:
	return null

func _clear_world() -> void:
	pass  # → 12_run.gd

func _ensure_reach() -> void:
	pass  # → 08b_rooms.gd

func _spawn_flights() -> void:
	pass  # → 08b_rooms.gd

func _spawn_climbs() -> void:
	pass  # → 08b_rooms.gd

func _vox_box(_mn: Vector3, _mx: Vector3, _col: Color) -> void:
	pass  # → 08b_rooms.gd

# надмир (12b_world.gd)
func _enter_cave(_it: Dictionary) -> void:
	pass

func _open_tavern(_tab := "") -> void:
	pass

func _open_quests(_tab: int, _at_board: bool, _npc := "") -> void:
	pass  # → 12b_world.gd

func _close_quests() -> void:
	pass  # → 12b_world.gd

func _surf_gather() -> void:
	pass  # → 12b_world.gd

func _mat_drop(_kind: String, _pos: Vector3) -> void:
	pass  # → 12b_world.gd

func _quest_hud() -> void:
	pass  # → 12b_world.gd

func _quest_on_kill(_kind: String) -> void:
	pass

func _quest_on_floor() -> void:
	pass

func _world_end_run(_won: bool) -> bool:
	return false

# свой множитель у птицы под седлом: 0 — скорость, 1 — прыжок → 12m_birds.gd
func _mount_k(_what: int) -> float:
	return 1.0

# верхом: сдвиг рисунка между тактами физики, поворот и камера → 12m_birds.gd
func _ride_shift() -> Vector3:
	return Vector3.ZERO

func _ride_yaw() -> float:
	return 0.0

func _ride_cam() -> float:
	return 0.0

# за что держится седок на птице с поляны (пусто — обычная поза) → 12m_birds.gd
func _mount_rider() -> Dictionary:
	return {}

func _surf_h(_p: Vector3) -> float:
	return 0.0  # → 07f_surface.gd

func _surf_raw(_x: float, _z: float) -> float:
	return 0.0  # → 07f_surface.gd

func _world_begin() -> void:
	pass  # → 12b_world.gd

func _make_chunk_surf(_key: Vector2i, _step := 0) -> void:
	pass  # → 07f_surface.gd

func _mob3d_stop() -> void:
	pass  # → 10_enemies.gd

func _surf_wait_all() -> void:
	pass  # → 07f_surface.gd

# пляж и океан по краям мира → 07f2_coast.gd
func _coast_on() -> bool:
	return false

func _coast_biome() -> SurfaceBiomeDef:
	return null

func _coast_prep() -> void:
	pass

func _coast_band() -> float:
	return 0.0

func _coast_paint() -> void:
	pass

func _coast_land(_s: float) -> float:
	return 1.0

func _coast_lower() -> void:
	pass

func _coast_smooth(_o: PackedFloat32Array, _src: PackedFloat32Array, _y0: int, _y1: int, _k: int) -> void:
	pass

# поляны, высокие горы, крупные холмы (07f6_fable.gd) и то, как они видны вдали (07f7_horizon.gd)
func _fable_shape(rock: PackedFloat32Array) -> PackedFloat32Array:
	return rock

func _fable_bare(_c: Vector2i) -> bool:
	return false

func _fable_link() -> void:
	pass

func _fable_relink() -> void:
	pass

func _meadow_at(_c: Vector2i) -> float:
	return 0.0

func _horizon_build() -> void:
	pass

func _horizon_fog(_e: Environment) -> void:
	pass

# дюны (07f5_dunes.gd)
func _dunes_prep(_rock: PackedFloat32Array) -> Dictionary:
	return {}

func _dunes_add(_du: Dictionary, _o: PackedFloat32Array, _src: PackedFloat32Array, _y0: int, _y1: int, _k: int) -> void:
	pass

func _coast_reach() -> void:
	pass

# вид воды: озёра и океан → 07f3_water.gd
func _water_mat() -> Material:
	return null

func _water_def() -> WaterDef:
	return null

func _water_look() -> void:
	pass

func _water_tick(_delta: float) -> void:
	pass

func _water_fog(_e: Environment) -> void:
	pass

# костры: огонь и дым → 07f4_fire.gd
func _fire_add(_p: Vector3, _light: OmniLight3D = null, _tip := true, _smokes := true, _parent: Node3D = null) -> void:
	pass

# выше какого уровня звери здесь не бывают: → 12e3_tower_path.gd
func _wild_off(_at: Vector3) -> bool:
	return false  # → 12e3_tower_path.gd

# зоны → 12w_realms.gd
func _rm_on() -> bool:
	return false

func _rm_prep() -> void:
	pass

func _cave_sign_level(l: LocationDef, _c: Vector2i) -> int:
	return call("_cave_level", l)

func _wild_cap(_at: Vector3) -> int:
	return 9999

func _fire_look() -> void:
	pass

func _fire_tick(_delta: float) -> void:
	pass

func _lit_grass() -> void:
	pass  # → 12l_litter.gd

func _day_sun() -> DirectionalLight3D:
	return null  # → 12b_world.gd

func _wx_f(_prop: String, def: float) -> float:
	return def  # → 12b_world.gd

# гладкая земля → 07g_smooth_ground.gd
var sg_on := false                # земля гладкая (иначе кубики); меняется, только когда фоновых задач нет
var sg_mat: ShaderMaterial        # материал гладкой земли

# дороги на горы → 07h_mountain_roads.gd
var mount_roads: Array[PackedVector2Array] = []   # линии подъёмов: от подножия к вершине, м

# дороги → 07i_roads.gd
func _station_rough(_m: Vector2, _along_x: bool, _homes: Array, _away: float) -> float:
	return 0.0   # → 12f_fuel.gd

func _surf_roads() -> void:
	pass

func _road_defs() -> Array[RoadDef]:
	return []

func _road_reload() -> void:
	pass

func _road_signs() -> void:
	pass

func _road_verge() -> void:
	pass

# хайвей на столбах → 07j_skyway.gd
func _sw_make(_ag: AStarGrid2D, _ends: Dictionary, _from: Vector2i) -> Array[Vector2i]:
	return []

func _sw_build() -> void:
	pass

func _sw_under(_low := false) -> void:
	pass

func _sw_bare(_no_grass: Image) -> void:
	pass

func _sw_free(_x: float, _z: float, _r: float) -> bool:
	return true

func _sw_on(_p: Vector3) -> bool:
	return false

func _highway_dist(_c: Vector2i) -> float:
	return INF

func _road_tone(_x: float, _z: float) -> Color:
	return Color.WHITE

func _road_cell_color(_i: int) -> Color:
	return Color.WHITE

func _mount_roads_make(_base: PackedFloat32Array, _rock: PackedFloat32Array) -> void:
	pass

func _sg_textures() -> void:
	pass

func _sg_h(_x: float, _z: float) -> float:
	return 0.0

func _sg_chunk(_key: Vector2i, _step: int, _sb: RefCounted) -> void:
	pass

func _sg_begin() -> void:
	pass

func _sg_prepare() -> void:
	pass

func _sg_tick(_delta: float) -> void:
	pass

func _sg_switch() -> void:
	pass

func _sw_look() -> void:
	return  # → 07j_skyway.gd

func _slope_rocks(_only := {}) -> void:
	pass       # → 07g2_slope_rocks.gd

func _sr_cos() -> float:
	return 0.0

func _rl_swap_rocks(_paths: Array) -> void:
	pass

func _sr_refresh() -> void:
	pass

func _sg_params() -> void:
	pass

func _rl_begin() -> void:
	pass

func _rl_tick(_delta: float) -> void:
	pass

func _rl_switch() -> void:
	pass

func _rl_trees_on() -> bool:
	return false

func _rl_caves(_again := false) -> void:
	pass

func _rl_built(_vox: MeshInstance3D, _parts: Array) -> void:
	pass

func _rl_plants_on() -> bool:
	return false

func _sg_grass() -> float:
	return 0.0

func _plant_forget() -> void:
	pass

func _rl_rocks_on() -> bool:
	return false

func _rl_rock(_rd: RockDef, _make: Callable, _cols: Array) -> ArrayMesh:
	return null

func _rl_boulder(_rad: Vector3, _stone: Color, _moss: Color, _root := 0.0) -> ArrayMesh:
	return null

func _rl_tree_pair(_tg: TreeGen, _cl: Array, _far: bool) -> Array:
	return [null, null]


func _build_floor() -> void:
	pass  # → 12_run.gd

func _tavern_rest() -> void:
	pass  # → 12b_world.gd

func _world_shrine(_it: Dictionary) -> void:
	pass  # → 12b_world.gd

func _field_boss_down(_e: Dictionary) -> void:
	pass  # → 12b_world.gd

func _st_cap() -> float:
	return MAX_STAMINA  # → 12z9h_needs_feel.gd

func _is_night() -> bool:
	return false  # → 12b_world.gd

func _dread_line() -> String:
	return ""  # → 12z_dread.gd

func _dread_on() -> bool:
	return false  # → 12z_dread.gd

func _dread_hush() -> bool:
	return false  # → 12z_dread.gd

func _night_dread() -> float:
	return 0.0  # → 12b_world.gd

func _dread_sky(v: Dictionary) -> Dictionary:
	return v  # → 12z_dread.gd

func _shards_need() -> int:
	return 0  # → 12b_world.gd

func _shards() -> int:
	return 0  # → 12b_world.gd

func _respawn_lights() -> void:
	pass  # → 12b_world.gd

func _campfire_rest() -> void:
	pass  # → 12b_world.gd

func _talk_npc(_it: Dictionary) -> void:
	pass

func _talk_elder(_it: Dictionary) -> void:
	pass  # → 12b_world.gd

func _wizard_door(_it: Dictionary) -> void:
	pass  # → 12b_world.gd

func _village_saved(_vi: int) -> bool:
	return false  # → 12b_world.gd

func _phase_name() -> String:
	return ""

func _make_elite(_el: Dictionary) -> void:
	pass

func _orbit_reset() -> void:
	pass

func _win_drag(_ev: InputEvent, _w: Control) -> void:
	pass

func _mouse_look(_rel: Vector2) -> void:
	pass

func _intro_on() -> bool:
	return false  # → 12o_intro.gd

func _story_waits(_npc: String) -> bool:
	return false  # → 12b_world.gd

func _story_event(_kind: int, _what := "", _n := 1) -> void:
	pass

# климат: → 12b2_climate.gd
func _climate_defs() -> Array[SurfaceBiomeDef]:
	return []

func _climate_paint() -> void:
	pass

func _climate_cliffs() -> PackedFloat32Array:
	return PackedFloat32Array()

func _climate_edge_bi(_x: float, _z: float) -> int:
	return 0

func _climate_loot(_slot: String) -> Dictionary:
	return {}

func _climate_shop() -> void:
	pass

func _sit_toggle() -> void:
	pass  # → dungeon.gd

# ночь, палатка, костёр: → 12b3_night.gd
func _camp() -> CampDef:
	return null

func _night_step(_e: Dictionary, _pos: Vector3, mv: Vector3) -> Vector3:
	return mv

func _night_save(_h: Dictionary) -> void:
	pass

func _night_load(_h: Dictionary) -> void:
	pass

func _in_firelight(_p: Vector3, _add := 0.0) -> bool:
	return false

# клавиша костра и свой костёр рядом → 12m3_take_light.gd
func _fire_key() -> void:
	pass

func _fire_near() -> Dictionary:
	return {}

func _tent_key() -> void:
	pass

func _tent_text() -> String:
	return ""

func _tent_use() -> void:
	pass

# герой погиб: отнять вещи и вернуть строку для журнала → 12z3_death.gd
func _death_fall(_delta: float) -> void:
	pass  # → 12z3_death.gd

func _death_loss() -> String:
	return ""

func _tent_wake() -> bool:
	return false

func _campfire_text() -> String:
	return ""

func _parasol_on() -> bool:
	return false

func _climate_cold(night_rate: float, _cloth: int, _delta: float) -> float:
	return night_rate

func _climate_heat_tick(_dt: float) -> void:
	pass

func _climate_items(_items: Array) -> void:
	pass

func _climate_damage(_dt: float) -> void:
	pass

func _climate_air_tick(_delta: float) -> void:
	pass

func _ro_aim(_exact := false) -> Vector3:
	return Vector3.FORWARD  # → 10b_ro_camera.gd

func _face_yaw() -> float:
	return 0.0  # → 10b_ro_camera.gd

func _own_way() -> bool:
	return false  # → 10b_ro_camera.gd

func _turn_to_hit(_far: float) -> void:
	pass  # → 10b_ro_camera.gd

func _seen_k() -> float:
	return 1.0  # → 10_enemies.gd

# ночь: насколько дальше или ближе враг видит в темноте (1 — как днём)
func _night_seen_k(_e: Dictionary) -> float:
	return 1.0

# захваченные места (12e2_captured.gd)
func _watch_tick(_e: Dictionary, pos: Vector3, _delta: float) -> Vector3:
	return pos

func _cap_gloom(_out: Dictionary) -> void:
	pass

# рисунок карты для карточки посылки → 13_hud.gd
func _map_look() -> Dictionary:
	return {}

# пора ли давать дальние и тяжёлые посылки → 12g_delivery.gd, 12l_transport.gd
func _ride_open() -> bool:
	return true

# оповещения (13b2_news.gd). false — выключены, пиши в журнал сам
func _news(_kind: String, _tab: String, _name := "", _key := "", _sub := -1, _text := "") -> bool:
	return false

func _news_fresh(_tab: String) -> Dictionary:
	return {}

func _news_on() -> bool:
	return false

func _news_mark(_tab: String, _key := "", _sub := -1) -> void:
	pass

func _cr_tramplers() -> PackedVector4Array:
	return PackedVector4Array()  # → 12n_creatures.gd

# замок с подземельем (12r_keep.gd)
func _castle_form(p: Dictionary) -> CastleMesh:
	return CastleMesh.build(p["def"], p["k"])

func _kp_ripple(_p: Vector3) -> void:
	pass

# середина замка с подземельем, м; INF — его нет
func _rg_scene() -> Dictionary:
	return {}  # → 12v_ridge.gd

func _keep_spot() -> Vector3:
	return Vector3.INF

# чудеса (12s_wonders.gd, 12s2_wonder_powers.gd)
func _thread_far() -> float:
	return 120.0

func _thread_turn(_f: Dictionary) -> bool:
	return false

func _thread_back(_f: Dictionary, _delta: float) -> bool:
	return true

# вещи из config/loot (12s3_loot.gd): сколько даёт надетое, что лежит в сундуке, светится ли находка
func _lt_fx(_k: String) -> float:
	return 0.0

func _lt_chest(_it: Dictionary, _at: Vector3, _q: int) -> bool:
	return false

func _lt_shine() -> bool:
	return true

func _lt_on() -> bool:
	return false

# друг перевозит и поднимает → 12n4d_friend_paths.gd
func _ferry_k() -> float:
	return 1.0

func _ferry_cost() -> float:
	return 1.0

func _ferry_up() -> float:
	return 0.0

func _fr_lift_move(_delta: float) -> bool:
	return false

func _ask_run() -> float:
	return 1.0

func _ask_ice_on() -> bool:
	return false

# друг везёт, а герой стоит, не сидит (12n4h_friend_ask.gd)
func _ask_stand() -> bool:
	return false

# сад и ягоды (12z9_garden.gd)
func _mat_eats(_it: Dictionary) -> bool:
	return false

func _gar_wild_ids() -> Array:
	return []

# свой двор (12z9e_yard.gd)
func _yd_where(_p: HomePartDef) -> String:
	return ""

func _yd_any() -> bool:
	return false

func _yd_near(_r: float) -> bool:
	return false
