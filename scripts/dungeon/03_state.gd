extends "res://scripts/dungeon/02_api.gd"
# ГЛУБИНЫ · подземелье · все переменные состояния подземелья
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── СОСТОЯНИЕ ─────────────────────────

var scr := "play":
	set(v):
		if v != "play":
			Rec.widen()   # рилс «чётче»: вернуть обычное окно раньше, чем меню разложит свои окна
		scr = v
var sv: Dictionary = {}
var cls := 0          # номер класса (Game.classes); вещи и бонусы — через Game.hero_def(cls)
var biome: Dictionary = {}
var end_won := false
var end_stats := ""
var menu_from := "title"
var menu: Array[String] = []
var menu_ids: Array[String] = []
var rects: Array[Rect2] = []
var dlg := ""
var dchars := 0.0
var tcache: Dictionary = {}

var floor_level := 1
var kills := 0
var run_gold := 0
var level := 1
var xp := 0
var player_hp := BASE_HP
var max_hp := BASE_HP
var stamina := MAX_STAMINA
var mana := BASE_MANA
var max_mana := BASE_MANA
var armor := 0.0
var dmg_bonus := 0.0
var crit := 0.03
var speed_bonus := 0.0
var lifesteal := 0.0
var stam_regen_bonus := 0.0
var S: Dictionary = {}
var relics: Array[String] = []
var timed: Dictionary = {}
var potion_map: Dictionary = {}
var identified: Dictionary = {}

var inv: Array[Dictionary] = []
var equip: Dictionary = {}
var hot_sel := 0
var held: Dictionary = {}
var shop_offers: Array[Dictionary] = []

# карта
var grid := PackedByteArray()
var ceil_h := PackedFloat32Array()
var cave_map := PackedByteArray()
var corr_map := PackedByteArray()   # 1 — клетка коридора (стены в ней выступают на corridor_inset)
var corr_carving := false
var coll_floor := {}                 # клетка → {"cs", "x0", "x1"}: ящик пола ряда, где она (07_map_gen.gd)
var pool_map := PackedByteArray()
var explored := PackedByteArray()
var flow := PackedInt32Array()
var feats: Array[Dictionary] = []
var start_cell := Vector2i.ZERO
var stairs_cell := Vector2i(-1, -1)
var merchant_cell := Vector2i(-1, -1)
var crack_nodes: Dictionary = {}
var gen_rng := RandomNumberGenerator.new()
var theme: Dictionary = {}

# сцена
var player: CharacterBody3D
var head: Node3D
var cam: Camera3D
var lantern: OmniLight3D
var env: Environment
var world_root: Node3D
var fx_mesh: PrimitiveMesh
var orb_nodes: Array[Sprite3D] = []
var orb_ang := 0.0

var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var barrels: Array[Dictionary] = []
var interacts: Array[Dictionary] = []
var fx: Array[Dictionary] = []
var torch_lights: Array[OmniLight3D] = []

# игрок
var attack_cd := 0.0
var swing_t := 0.0
var swing_what := ""       # чем этот взмах, если не оружием: "fist" кулак, "item" вещь в руке, "throw" бросок (11a_aim.gd)
# бой: уворот, шквал, серия, захват (11_combat.gd, конец)
var dodge_t := 0.0
var dodge_age := 9.0
var dodge_cd_t := 0.0
var dodge_dir := Vector3.ZERO
var _tap_t := {}
var flurry_until := 0
var combo_step := 0
var combo_last := 0   # до какого времени (мс) следующий удар продолжает серию
var lock_e: Dictionary = {}
var lock_mark: Label3D
var lock_line := TargetOutline.new()   # обводка захваченного врага
var need_warm := 100.0   # тепло 0..100 (world «Усталость, холод и жара»)
var need_cool := 100.0   # прохлада 0..100 (world «Усталость, холод и жара»)
var need_rest := 100.0   # бодрость 0..100
var sneaking := false  # крадётся (клавиша key_sneak)
var winded := false    # выдохся на бегу, пока идёт шагом
var run_now := false   # бежит (Shift)
var swimming := false         # герой плывёт
var wall_on := false          # герой висит на стене
var wall_n := Vector3.ZERO    # нормаль стены (от стены к герою)
var surfing := false          # катится на щите (game_config «Движение и падения» → «Катание на щите»)
var _flap_t := 0.0            # >0 — птица только что махала крыльями (выносливость не восстанавливается)
var sneak_k := 0.0     # 0 — стоит, 1 — пригнулся (плавно)
var guard_k := 0.0     # 0 — щит опущен, 1 — поднят перед собой (плавно, только для позы)
var guard_low_k := 0.0 # то же для полуприседа со щитом (game_config shield_crouch)
var _sneak_tog := false   # пригнулся одним нажатием (sneak_toggle)
var sitting := false   # сидит на земле (X): отдых
var sit_cam_k := 0.0      # 0..1: насколько камера перешла в вид «сидя»
var sit_idle := 0.0       # сколько секунд сидит, не трогая мышь
var sit_pitch0 := -0.25   # наклон камеры до того, как сел: вернётся, когда встанет
var sit_mouse := false    # сидя повернул камеру мышью — наклон больше не трогаем
var lock_cam_k := 0.0   # 0..1: насколько камера в режиме захвата цели
var _flurry_fx: ColorRect
var face_t := 0.0   # после удара при свободной камере герой смотрит туда же, куда камера
var face_own := NAN  # удар «куда стоит герой» (game_config hit_own_way): этот разворот держим, пока идёт взмах
var anim_tick := true   # кадр, когда позы обновляются (game_config anim_fps — «рывками»)
var _anim_acc := 0.0
var time_frozen := false   # F8 на надмире: время суток стоит
# «рывками» (anim_fps): снимки времени и фаз, которые меняются только на тиках анимации — ими рисуются
# покачивания, взмахи оружия, руки, подбираемые вещи, факелы, кристалл, птица. При anim_fps 0 — то же, что живые
var _ts := 0.0        # время
var _sws := 0.0       # взмах оружия (swing_t)
var _bobs := 0.0      # шаг камеры/рук (bob)
var _tpas := 0.0      # шаг модели героя без скелета (tp_anim)
var swing_pending := false
var blocking := false
var block_t := 0.0
var block_vis := 0.0
var guard_break := 0.0
var iframes := 0.0
var knock := Vector3.ZERO
var bob := 0.0
var shake := 0.0
var hurt_flash := 0.0
var gold_flash := 0.0
var relic_flash := 0.0
var banner_t := 0.0
var banner_text := ""
var focus_enemy: Dictionary = {}
var focus_t := 0.0
var cur_interact: Dictionary = {}
var reveal_t := 0.0
var flow_t := 0.0
var flow_from := Vector2i(-999, -999)
var big_map := false
var crack_hint_t := 0.0
var pool_tick := 0.0
var poison_tick := 0.0
var _t := 0.0

# интерфейс
var overlay: Control
var hud_layer: CanvasLayer
var fx_layer: CanvasLayer          # картинка, а не интерфейс: вспышка молнии, темнота входа в пещеру, оттенок замедления
var ui_hidden := false             # интерфейс спрятан для скриншота (key_hide_ui)
# слои отрисовки подсказок в мире: камера их не видит, пока интерфейс спрятан (_ui_hide_tick)
const LAYER_MARKS := 1 << 19       # имена и полоски врагов, надписи, стрелка захвата, кольцо верёвки, клетка курсора
const LAYER_BEAMS := 1 << 18       # столбы света над целью, приютами и находками
var hot_slots: Array[Dictionary] = []
var inv_root: Control
var inv_title: Label
var stats_label: Label
var detail_label: Label
var inv_hint: Label
var slot_w: Dictionary = {}
var shop_panel: Control
var shop_slots: Array[Dictionary] = []
var held_icon: TextureRect
var _relic_cv: Control            # реликвии на экране: отдельный слой, чтобы иконки уменьшались сглаженно
var _relic_pics: Array = []       # [картинка, место], наполняет _draw_hud
var relic_box: HFlowContainer
var relic_lbl: Label
var stats_grid: GridContainer
var eq_title: Label
var eq_gold: Label
var lvl_label: Label
var _win_drag_off := Vector2(-1, -1)   # тащим окно инвентаря: смещение мыши от угла окна
var tex_bat: Texture2D
var tex_slime: Texture2D
var help_from := "title"
var pool_hint_t := 0.0
var traps: Array[Dictionary] = []
var spirit_t := 0.0
var mouse_sens := MOUSE_SENS
var boss_alive := false
var hole_map := PackedByteArray()
var ore_map := PackedByteArray()
var chunk_nodes: Dictionary = {}
var geo_mat: StandardMaterial3D
var coll_body: StaticBody3D
var rock_hp: Dictionary = {}
var doors: Dictionary = {}
var plates: Array[Dictionary] = []
var boulders: Array[Dictionary] = []
var stalactites: Array[Dictionary] = []
var weak_floors: Dictionary = {}
var falling_rocks: Array[Dictionary] = []
var cavein_t := 30.0
var hunt_t := 80.0
var hunt_n := 3
var hunt_warn := 0.0
var floor_time := 0.0
var kick_cd := 0.0
var kick_t := 0.0
var falling := 0.0
var compass_on := false
var pend_k := 0
var tav_portrait: Texture2D
# текущая локация (выбрана на карте мира) и этаж внутри неё
var loc: Dictionary = {}
var run_floor := 1
var last_floor := 3
var level_boss := false
var level_hunters := true
var bridge_cells: Array = []

# окна интерфейса из dungeon.tscn (сцены scenes/ui/hud.tscn, pause_menu.tscn, end_screen.tscn)
@onready var hud_ui: Control = %Hud
@onready var pause_ui: Control = %PauseMenu
@onready var end_ui: Control = %EndScreen

# геометрия: поверхности текущего куска и материалы (стены/пол/потолок)
var floor_mat: StandardMaterial3D
var ceil_mat: StandardMaterial3D
var _st_wall: SurfaceTool
var _st_floor: SurfaceTool
var _st_ceil: SurfaceTool
var _n_wall := 0
var _n_floor := 0
var _n_ceil := 0
# разрушаемые стены: клетка → воксели (см. 07b_voxel_walls.gd)
var vox_cells: Dictionary = {}
var vox_layers: Dictionary = {}
var debris_nodes: Array[Node3D] = []

# ── v7: высоты, лазание, жидкости ──
const VOX_BASE := -12.0                  # нижняя граница вокселей (самые глубокие ямы выше)
var floor_h := PackedFloat32Array()      # высота пола каждой клетки (м), шаг 0.5
var climbs: Array[Dictionary] = []       # лестницы и лианы: {cell, dir, bottom, top, kind}
var liquid_lvl: Dictionary = {}          # клетка лужи → высота поверхности
var vel_y := 0.0
var fall_peak := 0.0
var was_floor := true
var climbing := false
var coyote := 0.0
var last_hit_by := ""                    # кто/что ранил последним (для экрана смерти)
var room_jobs: Array[Dictionary] = []    # обстановка комнат после постройки геометрии
var waves: Array[Dictionary] = []        # комнаты-арены с волнами
var sleepers: Array[Dictionary] = []     # спящие враги и засады
var ambush_spots: Array[Dictionary] = [] # саркофаги, коконы: открываются, когда подходишь
var webs: Dictionary = {}                # клетки с паутиной (замедляют)
var player_scene_ok := false
var climb_links: Dictionary = {}       # пары клеток, связанные лестницей
var lantern_energy := 1.5
var _hand_weapon: Sprite3D
var _hand_shield: Sprite3D
var _scene_cache: Dictionary = {}
var base_fog := 0.035
var own_env := false
var jump_buf := 0.0
var swing_count := 0
var hitstop_until := 0
var _hitstop_from := 0      # когда началась непрерывная череда хитстопов (мс)
var _hitstop_rest := 0      # до какого времени (мс) новых хитстопов нет: череда затянулась
var _slow_free := 0         # с какого времени (мс) уворот или парирование снова могут замедлить мир
var _air_spent := false     # лук в прыжке: выносливость кончилась, до земли больше не замедляем
var rarity_pity := 0
var lk_digs: Array[Vector4] = []       # выбоины от ударов: центр и радиус (воксельный вид рисует их кубиками)
var lk_dig_floor: Array[float] = []    # ниже этого выбоина не идёт (пол прохода рядом)
var zone_themes: Array[Dictionary] = []  # тема (цвета, жидкость) каждого яруса: ярусы этажа — разные биомы
var zone_biomes: Array[Dictionary] = []  # биом каждого яруса (враги)
var cell_zone := PackedInt32Array()      # зона высоты каждой клетки (0 — у старта)
var decks: Array[Dictionary] = []        # мосты над нижними залами (атриумы)
var shooters_now := 0                     # стрелков, которые сейчас целятся
var liq_kind: Dictionary = {}            # клетка лужи → вид жидкости («вода», «лава»…)
var waterfalls: Array[Dictionary] = []
var flights: Array[Dictionary] = []      # лестничные марши между ярусами: клетки сверху вниз, высоты концов
var flight_at: Dictionary = {}           # клетка марша → {"dir", "top", "bot"} (высота у входа и у выхода)
var prefab_mask := PackedByteArray()      # 1 — клетка комнаты-заготовки или её стены (коридоры и тайники обходят)
var prefab_cache: Array[Dictionary] = []  # разобранные сцены из res://rooms
var closet_cells: Dictionary = {}        # клетки тайников: их не засыпать, даже если за трещиной не пройти
var floor_key := false                   # ключ от люка этого этажа (у стража выхода)
var bld_left := 0                        # кубиков строительного жезла в запасе (11b_builder.gd)
var key_holder: Dictionary = {}          # враг с ключом (для компаса)
var path_detour := PackedInt32Array()    # на сколько клеток крюк через клетку по сравнению с прямым путём старт → люк (-1 — недоступна)
var reach_fixes := 0                     # сколько запасных стремянок понадобилось на этаже (должно быть 0)
var stat_prev: Dictionary = {}           # характеристики до последнего пересчёта (чтобы показать, что изменилось)
var stat_notes: Array[Dictionary] = []   # «+25% урона» слева на экране, гаснут за 3 с
var relic_card: Dictionary = {}          # только что подобранная реликвия: крупно сверху, потом улетает в ряд реликвий

# вид от третьего лица (F5; game_config → «Камера»)
# ───── НАДМИР (07f_surface.gd, 12b_world.gd) ─────
var surface := false                    # сейчас построена поверхность (открытое небо, без потолков)
var world_on := false                   # герой живёт в надмире: пещеры возвращают наверх, смерть мягкая
var surf_loc: Dictionary = {}           # «локация» поверхности
var try_biome: SurfaceBiomeDef = null   # проба биома: вместо мира — маленькая полянка с ним одним (12d_lab.gd)
var surf_bmap := PackedByteArray()      # клетка → номер биома надмира
var surf_bedge := PackedByteArray()     # 1 — клетка у границы биома с климатом (граница рассыпается кубиками)
var surf_themes: Array = []             # тема (цвета) каждого биома надмира
var nomob_cells := {}                   # клетки, куда врагам хода нет: сетка и ящики захваченных мест (12e2_captured.gd)
var castle_zone := {}                   # клетки, где встанет замок (12n8_castles.gd): деревья и камни считаются как обычно, но здесь не сажаются
var castle_was := {}                    # клетка у замка → перепад земли вокруг неё до него (INF — было занято): по нему вышки и находки остаются на прежних местах
var surf_props := {}                    # клетка → что стоит (дерево, дом, вход в пещеру): туда ничего не ставим
var surf_caves: Array = []              # [{cell, loc}] входы в пещеры
var cave_from := Vector2i(-1, -1)       # из какого входа спустились (туда и вернёмся)
var village_cell := Vector2i(32, 32)
var tavern_cell := Vector2i(-1, -1)
var quests: Array = []                  # взятые задания
var quest_board: Array = []             # задания на доске в таверне
var env_saved := {}                     # окружение подземелья (туман, фон), пока мы наверху
var sun: DirectionalLight3D
var log_acc := {}                       # лог: ключ → [сумма, время] (золото и урон склеиваются в одну строку)
var tp_on := false
var driving := false     # за рулём внедорожника (12f_car.gd); riding тогда тоже true
var orb_yaw := 0.0      # свободная камера третьего лица: поворот и наклон (свои, не героя)
var orb_pitch := -0.25
var ro_on := false      # камера как в Ragnarok Online (10b_ro_camera.gd)
var plate_k := 1.0        # размер имён над врагами: при узком угле обзора они иначе раздуваются
var cam_exclude: Array[RID] = []   # тела, сквозь которые камера смотрит (кроме героя)
var orb_pos := Vector3.ZERO   # сглаженная точка, за которой идёт камера
var tp_root: Node3D          # герой со стороны: Body (Sprite3D) и Weapon (Sprite3D)
var tp_anim := 0.0
var tp_dist := 0.0           # текущее расстояние камеры (плавно, не сквозь стены)

func _ro_on() -> bool:
	return ro_on and tp_on

# камера крутится отдельно от героя: свободная камера третьего лица или как в Ragnarok
func _orbit_on() -> bool:
	return tp_on and (CFG.tp_orbit or ro_on)


# игра идёт: обычный режим или открыт инвентарь, а в game_config включено inv_live (окна без паузы, как в WoW)
var lab_run := false    # игра идёт и при открытом «Пульте» (12d_lab.gd)
var lab_still := false  # «враги стоят» (пульт)
var lab_speed := 1.0    # скорость игры (пульт)

func _live() -> bool:
	return scr == "play" or (scr == "inv" and CFG.inv_live) or (scr == "lab" and lab_run)
