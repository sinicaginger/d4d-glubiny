extends Node3D
# ГЛУБИНЫ — данжн-кроулер от первого лица (по мотивам Barony, Delver и пещер Minecraft).
# Один скрипт на пустой Node3D. Каждый этаж — цельная локация без дверей-ловушек:
# залы, пещеры, извилистые туннели, кладовки с сундуками и тайники за хрупкими стенами.
#
# WASD — ходьба | Shift — бег | мышь — обзор | ЛКМ — удар/выстрел
# ПКМ или F (держать) — щит. Блок в последний момент = парирование (враг оглушён)
# E — взаимодействие (сундук, предмет, торговец, люк вниз) | Q — выпить зелье
# Tab / I — инвентарь и персонаж | M — большая карта | ESC — курсор | R — новый забег

const CELL := 2.0
const MAP_W := 64
const MAP_H := 64
const ROCK := 0
const FLOOR := 1
const CRACK := 2
const MOVE_SPEED := 4.3
const SPRINT_MULT := 1.55
const MOUSE_SENS := 0.0022
const BASE_HP := 30.0
const MAX_STAMINA := 100.0
const BASE_MANA := 40.0
const STAMINA_REGEN := 15.0
const MANA_REGEN := 3.0
const SPRINT_COST := 13.0
const BAG_SIZE := 18
const LAST_FLOOR := 5
const SAVE_PATH := "user://crawler_best.save"
const N4: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const N8: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const SLOTS: Array[String] = ["weapon", "shield", "head", "body", "feet", "ring", "amulet"]
const SLOT_NAMES := {"weapon": "Оружие", "shield": "Щит", "head": "Голова", "body": "Тело",
	"feet": "Ноги", "ring": "Кольцо", "amulet": "Амулет"}
const RARITY_NAMES: Array[String] = ["обычный", "добротный", "редкий", "легендарный"]
const RARITY_COLORS: Array[Color] = [Color(0.85, 0.85, 0.85), Color(0.45, 0.95, 0.45),
	Color(0.4, 0.65, 1.0), Color(1.0, 0.65, 0.2)]

enum GS { PLAYING, MENU, SHOP, DEAD, WON }

var themes: Array[Dictionary] = [
	{"name": "Сырые катакомбы", "wall": Color(0.42, 0.39, 0.36), "floor": Color(0.3, 0.27, 0.24),
		"cave": Color(0.36, 0.33, 0.3), "light": Color(1.0, 0.72, 0.42), "fog": Color(0.03, 0.025, 0.02), "glow": Color(0.3, 0.9, 1.0)},
	{"name": "Мшистые пещеры", "wall": Color(0.33, 0.4, 0.3), "floor": Color(0.22, 0.28, 0.18),
		"cave": Color(0.3, 0.38, 0.26), "light": Color(1.0, 0.8, 0.5), "fog": Color(0.02, 0.035, 0.02), "glow": Color(0.6, 1.0, 0.3)},
	{"name": "Затопленные шахты", "wall": Color(0.3, 0.36, 0.42), "floor": Color(0.2, 0.24, 0.3),
		"cave": Color(0.28, 0.33, 0.4), "light": Color(0.75, 0.85, 1.0), "fog": Color(0.015, 0.025, 0.04), "glow": Color(0.3, 0.6, 1.0)},
	{"name": "Багровые глубины", "wall": Color(0.45, 0.27, 0.24), "floor": Color(0.3, 0.16, 0.14),
		"cave": Color(0.4, 0.22, 0.2), "light": Color(1.0, 0.5, 0.3), "fog": Color(0.04, 0.01, 0.01), "glow": Color(1.0, 0.4, 0.2)},
	{"name": "Трон костей", "wall": Color(0.38, 0.32, 0.44), "floor": Color(0.22, 0.18, 0.28),
		"cave": Color(0.33, 0.28, 0.4), "light": Color(0.85, 0.6, 1.0), "fog": Color(0.025, 0.015, 0.04), "glow": Color(0.9, 0.4, 1.0)}
]

var state: int = GS.PLAYING
var floor_level := 1
var best_floor := 0
var gold := 0
var kills := 0
var level := 1
var xp := 0
var player_hp := BASE_HP
var max_hp := BASE_HP
var stamina := MAX_STAMINA
var mana := BASE_MANA
var max_mana := BASE_MANA
var potions := 2
var armor := 0.0
var dmg_bonus := 0.0
var crit := 0.03
var speed_bonus := 0.0
var lifesteal := 0.0
var stam_regen_bonus := 0.0

var equip: Dictionary = {}
var bag: Array[Dictionary] = []
var shop_offers: Array[Dictionary] = []

# карта
var grid := PackedByteArray()
var ceil_h := PackedFloat32Array()
var cave_map := PackedByteArray()
var explored := PackedByteArray()
var flow := PackedInt32Array()
var feats: Array[Dictionary] = []
var start_cell := Vector2i.ZERO
var stairs_cell := Vector2i(-1, -1)
var merchant_cell := Vector2i(-1, -1)
var crack_nodes: Dictionary = {}
var gen_rng := RandomNumberGenerator.new()

# сцена
var player: CharacterBody3D
var head: Node3D
var cam: Camera3D
var lantern: OmniLight3D
var vm_weapon: MeshInstance3D
var vm_shield: MeshInstance3D
var vm_id := ""
var env: Environment
var world_root: Node3D
var fx_mesh: BoxMesh

var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var barrels: Array[Dictionary] = []
var interacts: Array[Dictionary] = []
var fx: Array[Dictionary] = []
var torch_lights: Array[OmniLight3D] = []

# состояние игрока
var attack_cd := 0.0
var swing_t := 0.0
var swing_pending := false
var blocking := false
var block_t := 0.0
var guard_break := 0.0
var iframes := 0.0
var knock := Vector3.ZERO
var bob := 0.0
var shake := 0.0
var hurt_flash := 0.0
var gold_flash := 0.0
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
var _t := 0.0

# интерфейс
var overlay: Control
var hud_label: Label
var prompt_label: Label
var banner: Label
var center_label: Label
var menu_root: Control
var menu_title: Label
var stats_label: Label
var equip_box: VBoxContainer
var shop_box: VBoxContainer
var bag_grid: GridContainer
var detail_label: Label
var menu_hint: Label
var equip_buttons: Dictionary = {}
var bag_buttons: Array[Button] = []
var shop_buttons: Array[Button] = []
var tex_bat: Texture2D
var tex_slime: Texture2D

func _ready() -> void:
	randomize()
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f:
			best_floor = f.get_32()
	if ResourceLoader.exists("res://bat.png"):
		tex_bat = load("res://bat.png")
	if ResourceLoader.exists("res://test_slime.png"):
		tex_slime = load("res://test_slime.png")
	_init_scene()
	_init_hud()
	_init_menu()
	_new_run()

func _save_best() -> void:
	if floor_level > best_floor:
		best_floor = floor_level
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f:
			f.store_32(best_floor)

func _init_scene() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.28, 0.33)
	env.ambient_light_energy = 0.9
	env.fog_enabled = true
	env.fog_density = 0.035
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)

	world_root = Node3D.new()
	add_child(world_root)

	player = CharacterBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.6
	col.shape = cap
	player.add_child(col)
	head = Node3D.new()
	head.position = Vector3(0.0, 0.6, 0.0)
	player.add_child(head)
	cam = Camera3D.new()
	cam.fov = 80.0
	cam.near = 0.05
	head.add_child(cam)
	lantern = OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.82, 0.6)
	lantern.light_energy = 1.5
	lantern.omni_range = 12.0
	lantern.omni_attenuation = 1.1
	lantern.position = Vector3(0.0, 0.1, 0.3)
	head.add_child(lantern)
	vm_weapon = MeshInstance3D.new()
	cam.add_child(vm_weapon)
	vm_shield = MeshInstance3D.new()
	cam.add_child(vm_shield)
	add_child(player)

	fx_mesh = BoxMesh.new()
	fx_mesh.size = Vector3(0.12, 0.12, 0.12)

func _mk_label(pos: Vector2, fsize: int, parent: Node) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _init_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	layer.add_child(overlay)
	hud_label = _mk_label(Vector2(20, 14), 15, layer)
	prompt_label = _mk_label(Vector2(0, 0), 18, layer)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.size = Vector2(700, 30)
	banner = _mk_label(Vector2(0, 90), 24, layer)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.size = Vector2(900, 70)
	center_label = _mk_label(Vector2(0, 180), 28, layer)
	center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_label.size = Vector2(900, 320)

func _mk_button(parent: Node, sz: Vector2) -> Button:
	var b := Button.new()
	b.custom_minimum_size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 14)
	parent.add_child(b)
	return b

func _init_menu() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	menu_root = Control.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.visible = false
	layer.add_child(menu_root)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.02, 0.86)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.add_child(bg)
	menu_title = _mk_label(Vector2(30, 14), 24, menu_root)
	stats_label = _mk_label(Vector2(30, 60), 15, menu_root)
	stats_label.size = Vector2(290, 420)

	var eh := _mk_label(Vector2(340, 60), 16, menu_root)
	eh.text = "Экипировка (клик — снять)"
	equip_box = VBoxContainer.new()
	equip_box.position = Vector2(340, 88)
	equip_box.add_theme_constant_override("separation", 4)
	menu_root.add_child(equip_box)
	for s: String in SLOTS:
		var b := _mk_button(equip_box, Vector2(300, 40))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_on_equip_click.bind(s))
		b.mouse_entered.connect(_on_equip_hover.bind(s))
		equip_buttons[s] = b

	shop_box = VBoxContainer.new()
	shop_box.position = Vector2(340, 88)
	shop_box.add_theme_constant_override("separation", 4)
	shop_box.visible = false
	menu_root.add_child(shop_box)
	for i in range(5):
		var sb := _mk_button(shop_box, Vector2(300, 40))
		sb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sb.pressed.connect(_on_shop_click.bind(i))
		sb.mouse_entered.connect(_on_shop_hover.bind(i))
		shop_buttons.append(sb)

	var bh := _mk_label(Vector2(660, 60), 16, menu_root)
	bh.text = "Рюкзак"
	bag_grid = GridContainer.new()
	bag_grid.columns = 3
	bag_grid.position = Vector2(660, 88)
	bag_grid.add_theme_constant_override("h_separation", 4)
	bag_grid.add_theme_constant_override("v_separation", 4)
	menu_root.add_child(bag_grid)
	for i in range(BAG_SIZE):
		var gb := _mk_button(bag_grid, Vector2(150, 40))
		gb.pressed.connect(_on_bag_click.bind(i))
		gb.gui_input.connect(_on_bag_gui.bind(i))
		gb.mouse_entered.connect(_on_bag_hover.bind(i))
		bag_buttons.append(gb)

	detail_label = _mk_label(Vector2(340, 410), 15, menu_root)
	detail_label.size = Vector2(780, 160)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	menu_hint = _mk_label(Vector2(30, 600), 14, menu_root)
	menu_hint.modulate = Color(1, 1, 1, 0.7)

func _say(text: String, t := 2.5) -> void:
	banner_text = text
	banner_t = t

# ───────────────────────── ПРЕДМЕТЫ ─────────────────────────

func _adj(word: String, g: String) -> String:
	if g == "m":
		return word
	var stem := word.substr(0, word.length() - 2)
	if word.ends_with("ий") and not word.ends_with("кий") and not word.ends_with("гий"):
		return stem + ("яя" if g == "f" else "ее")
	return stem + ("ая" if g == "f" else "ое")

func _roll_rarity(bonus: int) -> int:
	var r := randf() + float(bonus) * 0.14 + float(floor_level - 1) * 0.04
	if r > 1.08:
		return 3
	if r > 0.9:
		return 2
	if r > 0.6:
		return 1
	return 0

func _make_item(slot: String, bonus := 0) -> Dictionary:
	var rar := _roll_rarity(bonus)
	var m := 1.0 + 0.16 * float(floor_level - 1) + 0.22 * float(rar)
	var it: Dictionary = {"slot": slot, "rarity": rar}
	var mats: Array[String] = ["Ржавый", "Железный", "Стальной", "Мифриловый"]
	match slot:
		"weapon":
			var w: Array[Dictionary] = [
				{"n": "Кинжал", "g": "m", "type": "melee", "dmg": 5.0, "cd": 0.5, "reach": 2.3, "stam": 8.0, "arc": 0.55},
				{"n": "Меч", "g": "m", "type": "melee", "dmg": 8.0, "cd": 0.75, "reach": 2.7, "stam": 12.0, "arc": 0.45},
				{"n": "Топор", "g": "m", "type": "melee", "dmg": 12.0, "cd": 1.05, "reach": 2.6, "stam": 18.0, "arc": 0.4},
				{"n": "Булава", "g": "f", "type": "melee", "dmg": 10.0, "cd": 0.9, "reach": 2.5, "stam": 15.0, "arc": 0.45, "stun": 0.5},
				{"n": "Копьё", "g": "n", "type": "melee", "dmg": 9.0, "cd": 0.85, "reach": 3.5, "stam": 13.0, "arc": 0.8},
				{"n": "Посох искр", "g": "m", "type": "magic", "dmg": 8.0, "cd": 0.8, "mana": 8.0, "speed": 15.0},
				{"n": "Лук", "g": "m", "type": "bow", "dmg": 7.0, "cd": 1.0, "stam": 9.0, "speed": 24.0}]
			var t: Dictionary = w[randi() % w.size()]
			it.merge(t)
			it["dmg"] = snappedf(float(t["dmg"]) * m, 0.1)
			var t_type: String = t["type"]
			if t_type == "magic":
				mats = ["Кривой", "Резной", "Рунный", "Древний"]
			elif t_type == "bow":
				mats = ["Простой", "Охотничий", "Эльфийский", "Древний"]
			it["name"] = _adj(mats[rar], String(t["g"])) + " " + String(t["n"]).to_lower()
		"shield":
			var s: Array[Dictionary] = [
				{"n": "Баклер", "block": 0.6, "angle": 65.0, "smult": 1.0, "slow": 0.8, "armor": 1.0},
				{"n": "Деревянный щит", "block": 0.75, "angle": 80.0, "smult": 1.25, "slow": 0.65, "armor": 1.0},
				{"n": "Железный щит", "block": 0.88, "angle": 85.0, "smult": 1.0, "slow": 0.6, "armor": 2.0},
				{"n": "Башенный щит", "block": 1.0, "angle": 105.0, "smult": 0.8, "slow": 0.45, "armor": 3.0}]
			var ts: Dictionary = s[randi() % s.size()]
			it.merge(ts)
			it["block"] = minf(1.0, float(ts["block"]) + 0.03 * float(rar))
			it["smult"] = float(ts["smult"]) * (1.0 - 0.1 * float(rar))
			it["armor"] = snappedf(float(ts["armor"]) * m, 0.1)
			var sn: String = ts["n"]
			it["name"] = sn if rar == 0 else (["", "Крепкий", "Окованный", "Зачарованный"][rar] + " " + sn.to_lower())
		"head", "body", "feet":
			var opts: Dictionary = {
				"head": [{"n": "Капюшон", "g": "m", "armor": 1.0}, {"n": "Шлем", "g": "m", "armor": 2.5}, {"n": "Шапель", "g": "f", "armor": 2.0, "crit": 0.03}],
				"body": [{"n": "Стёганка", "g": "f", "armor": 2.5}, {"n": "Кольчуга", "g": "f", "armor": 4.5}, {"n": "Латы", "g": "p", "armor": 7.0, "speed": -0.06}],
				"feet": [{"n": "Сапоги", "g": "p", "armor": 1.0, "speed": 0.04}, {"n": "Поножи", "g": "p", "armor": 2.5}, {"n": "Сапоги-скороходы", "g": "p", "armor": 0.5, "speed": 0.12}]}
			var arr: Array = opts[slot]
			var ta: Dictionary = arr[randi() % arr.size()]
			it.merge(ta)
			it["armor"] = snappedf(float(ta["armor"]) * m, 0.1)
			var g: String = ta["g"]
			var adjs: Array[String] = ["Потёртый", "Крепкий", "Добротный", "Королевский"]
			if g == "p":
				var pl: Array[String] = ["Потёртые", "Крепкие", "Добротные", "Королевские"]
				it["name"] = pl[rar] + " " + String(ta["n"]).to_lower()
			else:
				it["name"] = _adj(adjs[rar], g) + " " + String(ta["n"]).to_lower()
		"ring":
			var rr: Array[Dictionary] = [{"n": "Кольцо силы", "dmgp": 0.1}, {"n": "Кольцо жизни", "hp": 8.0}, {"n": "Кольцо точности", "crit": 0.07}]
			var tr: Dictionary = rr[randi() % rr.size()]
			it.merge(tr)
			for k: String in ["dmgp", "hp", "crit"]:
				if it.has(k):
					it[k] = snappedf(float(it[k]) * m, 0.01)
			it["name"] = String(tr["n"]) + (" +%d" % rar if rar > 0 else "")
		"amulet":
			var aa: Array[Dictionary] = [{"n": "Амулет мага", "mana": 25.0}, {"n": "Амулет стойкости", "sregen": 5.0}, {"n": "Клык вампира", "steal": 0.06}]
			var tam: Dictionary = aa[randi() % aa.size()]
			it.merge(tam)
			for k2: String in ["mana", "sregen", "steal"]:
				if it.has(k2):
					it[k2] = snappedf(float(it[k2]) * m, 0.01)
			it["name"] = String(tam["n"]) + (" +%d" % rar if rar > 0 else "")
	if rar >= 2:
		var extras: Array[String] = ["crit", "hp", "speed", "steal"]
		var ex: String = extras[randi() % extras.size()]
		match ex:
			"crit": it["crit"] = float(it.get("crit", 0.0)) + 0.05
			"hp": it["hp"] = float(it.get("hp", 0.0)) + 6.0
			"speed": it["speed"] = float(it.get("speed", 0.0)) + 0.06
			"steal": it["steal"] = float(it.get("steal", 0.0)) + 0.04
	it.erase("n")
	it.erase("g")
	it["value"] = int(18.0 * m * (1.0 + float(rar) * 1.6))
	return it

func _random_slot() -> String:
	var pool: Array[String] = ["weapon", "weapon", "shield", "head", "body", "body", "feet", "ring", "amulet"]
	return pool[randi() % pool.size()]

func _item_desc(it: Dictionary) -> String:
	if it.is_empty():
		return ""
	var lines: Array[String] = []
	lines.append("%s  (%s, %s)" % [it["name"], SLOT_NAMES[it["slot"]], RARITY_NAMES[int(it["rarity"])]])
	if it.has("dmg"):
		var typ: String = it.get("type", "melee")
		var tname := "ближний бой"
		if typ == "magic":
			tname = "магия, мана %d" % int(it["mana"])
		elif typ == "bow":
			tname = "стрельба"
		lines.append("Урон %.1f | Скорость удара %.2f с | %s" % [float(it["dmg"]), float(it["cd"]), tname])
		if it.has("reach"):
			lines.append("Дальность %.1f м | Выносливость за удар %d" % [float(it["reach"]), int(it["stam"])])
		if it.has("stun"):
			lines.append("Оглушает врагов")
	if it.has("block"):
		lines.append("Блок %d%% урона | Угол %d° | Расход выносливости x%.2f" % [int(float(it["block"]) * 100.0), int(it["angle"]), float(it["smult"])])
	if it.has("armor"):
		lines.append("Броня +%.1f" % float(it["armor"]))
	if it.has("hp"):
		lines.append("Здоровье +%d" % int(it["hp"]))
	if it.has("dmgp"):
		lines.append("Урон +%d%%" % int(float(it["dmgp"]) * 100.0))
	if it.has("crit"):
		lines.append("Шанс крита +%d%%" % int(round(float(it["crit"]) * 100.0)))
	if it.has("speed"):
		lines.append("Скорость %+d%%" % int(round(float(it["speed"]) * 100.0)))
	if it.has("mana"):
		if not it.has("dmg"):
			lines.append("Мана +%d" % int(it["mana"]))
	if it.has("sregen"):
		lines.append("Восст. выносливости +%d/с" % int(it["sregen"]))
	if it.has("steal"):
		lines.append("Вампиризм %d%%" % int(round(float(it["steal"]) * 100.0)))
	lines.append("Цена %d зол." % int(it["value"]))
	return "\n".join(lines)

func _recalc() -> void:
	armor = 0.0
	dmg_bonus = 0.0
	crit = 0.03
	speed_bonus = 0.0
	lifesteal = 0.0
	stam_regen_bonus = 0.0
	var hp_b := 0.0
	var mana_b := 0.0
	for s: String in SLOTS:
		var it: Dictionary = equip.get(s, {})
		if it.is_empty():
			continue
		armor += float(it.get("armor", 0.0))
		hp_b += float(it.get("hp", 0.0))
		dmg_bonus += float(it.get("dmgp", 0.0))
		crit += float(it.get("crit", 0.0))
		speed_bonus += float(it.get("speed", 0.0))
		lifesteal += float(it.get("steal", 0.0))
		stam_regen_bonus += float(it.get("sregen", 0.0))
		if not it.has("dmg"):
			mana_b += float(it.get("mana", 0.0))
	max_hp = BASE_HP + float(level - 1) * 5.0 + hp_b
	player_hp = minf(player_hp, max_hp)
	max_mana = BASE_MANA + float(level - 1) * 3.0 + mana_b
	mana = minf(mana, max_mana)
	vm_id = ""

func _weapon() -> Dictionary:
	var w: Dictionary = equip.get("weapon", {})
	if w.is_empty():
		return {"name": "Кулаки", "type": "melee", "dmg": 2.0, "cd": 0.55, "reach": 2.0, "stam": 6.0, "arc": 0.5}
	return w

func _shield() -> Dictionary:
	return equip.get("shield", {})

# ───────────────────────── ЗАБЕГ ─────────────────────────

func _new_run() -> void:
	floor_level = 1
	gold = 0
	kills = 0
	level = 1
	xp = 0
	potions = 2
	bag.clear()
	equip.clear()
	floor_level = 1
	var sw := {"slot": "weapon", "rarity": 0, "name": "Ржавый меч", "type": "melee", "dmg": 7.0, "cd": 0.75,
		"reach": 2.7, "stam": 12.0, "arc": 0.45, "value": 12}
	var sh := {"slot": "shield", "rarity": 0, "name": "Деревянный щит", "block": 0.75, "angle": 80.0,
		"smult": 1.25, "slow": 0.65, "armor": 1.0, "value": 10}
	var bd := {"slot": "body", "rarity": 0, "name": "Потёртая стёганка", "armor": 2.0, "value": 8}
	equip["weapon"] = sw
	equip["shield"] = sh
	equip["body"] = bd
	_recalc()
	player_hp = max_hp
	mana = max_mana
	stamina = MAX_STAMINA
	state = GS.PLAYING
	menu_root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_build_floor()
	_say("%s\nИсследуй глубины. Найди люк вниз. Бей бочки — в них бывает золото." % themes[0]["name"], 6.0)

func _next_floor() -> void:
	floor_level += 1
	_save_best()
	_build_floor()
	var th: Dictionary = themes[(floor_level - 1) % themes.size()]
	if floor_level >= LAST_FLOOR:
		_say("Этаж %d — %s\nГде-то здесь восседает Костяной король..." % [floor_level, th["name"]], 5.0)
	else:
		_say("Этаж %d — %s" % [floor_level, th["name"]], 4.0)

# ───────────────────────── ГЕНЕРАЦИЯ КАРТЫ ─────────────────────────

func _idx(x: int, y: int) -> int:
	return y * MAP_W + x

func _inb(x: int, y: int) -> bool:
	return x >= 1 and y >= 1 and x < MAP_W - 1 and y < MAP_H - 1

func _tile(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= MAP_W or c.y >= MAP_H:
		return ROCK
	return grid[_idx(c.x, c.y)]

func _open(c: Vector2i) -> bool:
	return _tile(c) != ROCK

func _walk(c: Vector2i) -> bool:
	return _tile(c) == FLOOR

func _carve(x: int, y: int, ch: float, cave := false) -> void:
	if not _inb(x, y):
		return
	var i := _idx(x, y)
	if grid[i] == ROCK:
		grid[i] = FLOOR
		ceil_h[i] = ch
		cave_map[i] = 1 if cave else 0
	else:
		ceil_h[i] = maxf(ceil_h[i], ch)

func _is_cave(x: int, y: int) -> bool:
	return cave_map[_idx(x, y)] == 1

func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

func _cc(c: Vector2i) -> Vector3:
	return Vector3((float(c.x) + 0.5) * CELL, 0.0, (float(c.y) + 0.5) * CELL)

func _gen_map() -> void:
	var rng := gen_rng
	grid = PackedByteArray()
	grid.resize(MAP_W * MAP_H)
	grid.fill(ROCK)
	ceil_h = PackedFloat32Array()
	ceil_h.resize(MAP_W * MAP_H)
	ceil_h.fill(3.6)
	cave_map = PackedByteArray()
	cave_map.resize(MAP_W * MAP_H)
	cave_map.fill(0)
	feats.clear()
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.09
	var want := 12 + mini(floor_level, 4)
	var tries := 0
	var boss_floor := floor_level >= LAST_FLOOR
	while feats.size() < want and tries < 400:
		tries += 1
		var kinds: Array[String] = ["hall", "hall", "round", "cave", "cave", "pillars", "cross"]
		var kind: String = kinds[rng.randi() % kinds.size()]
		if feats.is_empty():
			kind = "hall"
		var w := rng.randi_range(5, 9)
		var h := rng.randi_range(5, 9)
		if kind == "cave":
			w = rng.randi_range(10, 17)
			h = rng.randi_range(10, 17)
		elif kind == "round":
			w = rng.randi_range(7, 11)
			h = w
		elif kind == "pillars":
			w = rng.randi_range(8, 11)
			h = rng.randi_range(7, 10)
		if boss_floor and feats.size() == want - 1:
			kind = "round"
			w = 13
			h = 13
		var x := rng.randi_range(2, MAP_W - w - 3)
		var y := rng.randi_range(2, MAP_H - h - 3)
		var r := Rect2i(x, y, w, h)
		var ok := true
		for f: Dictionary in feats:
			if (f["rect"] as Rect2i).grow(1).intersects(r):
				ok = false
				break
		if not ok:
			continue
		var f2 := {"rect": r, "kind": kind, "center": r.position + r.size / 2, "cells": 0}
		_carve_feature(f2, noise)
		feats.append(f2)

	# соединяем: минимальное остовное дерево + пара петель
	var connected: Array[int] = [0]
	var rest: Array[int] = []
	for i in range(1, feats.size()):
		rest.append(i)
	while not rest.is_empty():
		var best_a := 0
		var best_b := 0
		var bd := 1e9
		for a: int in connected:
			for b: int in rest:
				var d := Vector2(feats[a]["center"] - feats[b]["center"]).length()
				if d < bd:
					bd = d
					best_a = a
					best_b = b
		_carve_tunnel(feats[best_a]["center"], feats[best_b]["center"], noise)
		connected.append(best_b)
		rest.erase(best_b)
	for k in range(2 + rng.randi() % 3):
		var a2 := rng.randi() % feats.size()
		var b2 := rng.randi() % feats.size()
		if a2 != b2:
			_carve_tunnel(feats[a2]["center"], feats[b2]["center"], noise)

	# убираем недостижимые клетки
	start_cell = feats[0]["center"]
	_carve(start_cell.x, start_cell.y, 4.0)
	var dist := _bfs(start_cell, 9999)
	for y2 in range(MAP_H):
		for x2 in range(MAP_W):
			if grid[_idx(x2, y2)] != ROCK and dist[_idx(x2, y2)] < 0:
				grid[_idx(x2, y2)] = ROCK
	# пересчитываем клетки фич
	for f3: Dictionary in feats:
		var cnt := 0
		var fr: Rect2i = f3["rect"]
		for yy in range(fr.position.y, fr.end.y):
			for xx in range(fr.position.x, fr.end.x):
				if grid[_idx(xx, yy)] == FLOOR:
					cnt += 1
		f3["cells"] = cnt
		f3["dist"] = dist[_idx(int(f3["center"].x), int(f3["center"].y))]

func _carve_feature(f: Dictionary, noise: FastNoiseLite) -> void:
	var r: Rect2i = f["rect"]
	var kind: String = f["kind"]
	var rng := gen_rng
	match kind:
		"hall":
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					_carve(x, y, 4.0)
			# ниши и обвалы, чтобы зал не был идеальной коробкой
			for k in range(rng.randi_range(2, 5)):
				var side: Vector2i = N4[rng.randi() % 4]
				var ax := rng.randi_range(r.position.x + 1, r.end.x - 2)
				var ay := rng.randi_range(r.position.y + 1, r.end.y - 2)
				var ec := Vector2i(ax, ay)
				if side.x != 0:
					ec.x = r.end.x if side.x > 0 else r.position.x - 1
				else:
					ec.y = r.end.y if side.y > 0 else r.position.y - 1
				_carve(ec.x, ec.y, 3.4)
				if rng.randf() < 0.5:
					var perp := Vector2i(side.y, side.x)
					_carve(ec.x + perp.x, ec.y + perp.y, 3.4)
			if rng.randf() < 0.5:
				# обвал в углу
				var cx0 := r.position.x if rng.randf() < 0.5 else r.end.x - 2
				var cy0 := r.position.y if rng.randf() < 0.5 else r.end.y - 2
				for y in range(cy0, cy0 + 2):
					for x in range(cx0, cx0 + 2):
						if rng.randf() < 0.75:
							grid[_idx(x, y)] = ROCK
		"pillars":
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					_carve(x, y, 4.8)
			for y in range(r.position.y + 2, r.end.y - 2, 3):
				for x in range(r.position.x + 2, r.end.x - 2, 3):
					grid[_idx(x, y)] = ROCK
		"cross":
			var c: Vector2i = f["center"]
			for y in range(r.position.y, r.end.y):
				for x in range(c.x - 1, c.x + 2):
					_carve(x, y, 4.0)
			for x in range(r.position.x, r.end.x):
				for y in range(c.y - 1, c.y + 2):
					_carve(x, y, 4.0)
			for y in range(c.y - 2, c.y + 3):
				for x in range(c.x - 2, c.x + 3):
					_carve(x, y, 4.4)
		"round":
			var cf := Vector2(r.position) + Vector2(r.size) * 0.5
			var rad := float(r.size.x) * 0.5
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					var d := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(cf)
					if d < rad - 0.2 + noise.get_noise_2d(float(x), float(y)) * 1.2:
						_carve(x, y, 5.2 + (1.0 - d / rad) * 1.5, true)
		"cave":
			var w := r.size.x
			var h := r.size.y
			var cells := PackedByteArray()
			cells.resize(w * h)
			var cf2 := Vector2(w, h) * 0.5
			for y in range(h):
				for x in range(w):
					var e := Vector2((float(x) - cf2.x) / cf2.x, (float(y) - cf2.y) / cf2.y).length()
					cells[y * w + x] = 1 if (e < 0.95 and rng.randf() < 0.58) else 0
			for it in range(4):
				var nxt := cells.duplicate()
				for y in range(h):
					for x in range(w):
						var n := 0
						for dy in range(-1, 2):
							for dx in range(-1, 2):
								var xx := x + dx
								var yy := y + dy
								if xx >= 0 and yy >= 0 and xx < w and yy < h and cells[yy * w + xx] == 1:
									n += 1
						nxt[y * w + x] = 1 if n >= 5 else 0
				cells = nxt
			for y in range(h):
				for x in range(w):
					if cells[y * w + x] == 1:
						var gx := r.position.x + x
						var gy := r.position.y + y
						_carve(gx, gy, 4.3 + (noise.get_noise_2d(float(gx) * 1.7, float(gy) * 1.7) + 0.5) * 2.4, true)
			var c2: Vector2i = f["center"]
			for y in range(c2.y - 1, c2.y + 2):
				for x in range(c2.x - 1, c2.x + 2):
					_carve(x, y, 4.6, true)

func _carve_tunnel(a: Vector2i, b: Vector2i, noise: FastNoiseLite) -> void:
	var rng := gen_rng
	if rng.randf() < 0.35:
		# каменный коридор с поворотом (иногда двойной ширины)
		var ch := 3.4
		var w2 := rng.randf() < 0.35
		var p := a
		var horiz_first := rng.randf() < 0.5
		var steps := 0
		while p != b and steps < 400:
			steps += 1
			_carve(p.x, p.y, ch)
			if w2:
				_carve(p.x + 1, p.y + 1, ch)
				_carve(p.x + 1, p.y, ch)
				_carve(p.x, p.y + 1, ch)
			if horiz_first:
				if p.x != b.x:
					p.x += signi(b.x - p.x)
				else:
					p.y += signi(b.y - p.y)
			else:
				if p.y != b.y:
					p.y += signi(b.y - p.y)
				else:
					p.x += signi(b.x - p.x)
		_carve(b.x, b.y, ch)
	else:
		# извилистая пещерная нора
		var pos := Vector2(a) + Vector2(0.5, 0.5)
		var tgt := Vector2(b) + Vector2(0.5, 0.5)
		var ang := (tgt - pos).angle()
		var guard := 0
		var prev := a
		var wide := rng.randf() < 0.45
		while pos.distance_to(tgt) > 1.0 and guard < 900:
			guard += 1
			var want := (tgt - pos).angle()
			ang = lerp_angle(ang, want, 0.22) + rng.randf_range(-0.7, 0.7)
			pos += Vector2.from_angle(ang) * 0.7
			pos.x = clampf(pos.x, 2.0, float(MAP_W) - 3.0)
			pos.y = clampf(pos.y, 2.0, float(MAP_H) - 3.0)
			var cx := int(pos.x)
			var cy := int(pos.y)
			var hh := 3.8 + (noise.get_noise_2d(float(cx) * 2.0, float(cy) * 2.0) + 0.5) * 1.8
			# без диагональных «щелей»: соединяем по стороне клетки
			if cx != prev.x and cy != prev.y:
				_carve(prev.x, cy, hh, true)
			_carve(cx, cy, hh, true)
			prev = Vector2i(cx, cy)
			if wide or rng.randf() < 0.3:
				var side := Vector2.from_angle(ang + PI * 0.5)
				var sx := int(pos.x + side.x)
				var sy := int(pos.y + side.y)
				if sx != cx and sy != cy:
					_carve(sx, cy, hh, true)
				_carve(sx, sy, hh, true)
		_carve(prev.x, b.y, 4.0, true)
		var py := b.y
		var px := prev.x
		while px != b.x:
			px += signi(b.x - px)
			_carve(px, py, 4.0, true)
		var qy := prev.y
		while qy != b.y:
			qy += signi(b.y - qy)
			_carve(prev.x, qy, 4.0, true)

func _bfs(from: Vector2i, maxd: int) -> PackedInt32Array:
	var d := PackedInt32Array()
	d.resize(MAP_W * MAP_H)
	d.fill(-1)
	if not _walk(from):
		return d
	d[_idx(from.x, from.y)] = 0
	var q: Array[Vector2i] = [from]
	var head_i := 0
	while head_i < q.size():
		var c: Vector2i = q[head_i]
		head_i += 1
		var cd := d[_idx(c.x, c.y)]
		if cd >= maxd:
			continue
		for n: Vector2i in N4:
			var nc := c + n
			if _walk(nc) and d[_idx(nc.x, nc.y)] < 0:
				d[_idx(nc.x, nc.y)] = cd + 1
				q.append(nc)
	return d

func _wall_neighbors(c: Vector2i) -> int:
	var n := 0
	for d: Vector2i in N4:
		if _tile(c + d) == ROCK:
			n += 1
	return n

# кладовки: маленькие комнаты-тупики с сундуком, иногда скрытые за хрупкой стеной
func _add_closets() -> Array[Dictionary]:
	var rng := gen_rng
	var out: Array[Dictionary] = []
	var want := 3 + mini(floor_level, 3)
	var tries := 0
	while out.size() < want and tries < 600:
		tries += 1
		var c := Vector2i(rng.randi_range(2, MAP_W - 3), rng.randi_range(2, MAP_H - 3))
		if not _walk(c):
			continue
		var d: Vector2i = N4[rng.randi() % 4]
		if _tile(c + d) != ROCK:
			continue
		var side := Vector2i(d.y, d.x)
		var ok := true
		# проход 1-2 клетки и комната 3x3
		var plen := rng.randi_range(1, 2)
		var room_c := c + d * (plen + 2)
		for k in range(1, plen + 1):
			var pc := c + d * k
			if not _inb(pc.x, pc.y):
				ok = false
			for s in [-1, 1]:
				if _tile(pc + side * s) != ROCK:
					ok = false
		for yy in range(-2, 3):
			for xx in range(-2, 3):
				var cc := room_c + Vector2i(xx, yy)
				if not _inb(cc.x, cc.y) or _tile(cc) != ROCK:
					ok = false
		if not ok:
			continue
		var secret := rng.randf() < 0.45
		for k in range(1, plen + 1):
			var pc2 := c + d * k
			_carve(pc2.x, pc2.y, 3.0)
		for yy in range(-1, 2):
			for xx in range(-1, 2):
				_carve(room_c.x + xx, room_c.y + yy, 3.2)
		if secret:
			var sc := c + d
			grid[_idx(sc.x, sc.y)] = CRACK
		out.append({"cell": room_c, "secret": secret, "dir": d, "crack": c + d})
	return out

# ───────────────────────── ПОСТРОЕНИЕ ЭТАЖА ─────────────────────────

func _clear_world() -> void:
	for c in world_root.get_children():
		c.queue_free()
	enemies.clear()
	projectiles.clear()
	pickups.clear()
	barrels.clear()
	interacts.clear()
	fx.clear()
	torch_lights.clear()
	crack_nodes.clear()
	focus_enemy = {}

func _build_floor() -> void:
	_clear_world()
	gen_rng.seed = randi()
	_gen_map()
	var closets := _add_closets()
	explored = PackedByteArray()
	explored.resize(MAP_W * MAP_H)
	explored.fill(0)
	flow_from = Vector2i(-999, -999)
	var th: Dictionary = themes[(floor_level - 1) % themes.size()]
	env.background_color = th["fog"]
	env.fog_light_color = th["fog"]
	_build_geometry(th)
	_build_collision()

	# люк вниз — в самой дальней части уровня
	var far_f: Dictionary = feats[0]
	for f: Dictionary in feats:
		if int(f["dist"]) > int(far_f["dist"]):
			far_f = f
	stairs_cell = far_f["center"]
	if floor_level < LAST_FLOOR:
		_spawn_hatch(stairs_cell)
	# торговец
	merchant_cell = Vector2i(-1, -1)
	if floor_level < LAST_FLOOR:
		var cands: Array[Dictionary] = []
		for f2: Dictionary in feats:
			if f2 != feats[0] and f2 != far_f and int(f2["dist"]) > 6:
				cands.append(f2)
		if not cands.is_empty():
			var mf: Dictionary = cands[gen_rng.randi() % cands.size()]
			mf["merchant"] = true
			merchant_cell = _free_cell_near(mf["center"])
			_spawn_merchant(merchant_cell)

	for cl: Dictionary in closets:
		_spawn_chest(cl["cell"], 2 if bool(cl["secret"]) else 1, -(cl["dir"] as Vector2i))
		if bool(cl["secret"]):
			_spawn_crack(cl["crack"], th)
	# небольшие сундуки иногда прямо в залах
	for f3: Dictionary in feats:
		if f3 != feats[0] and String(f3["kind"]) != "cave" and gen_rng.randf() < 0.22:
			var cc := _edge_cell_in(f3)
			if cc.x >= 0:
				_spawn_chest(cc, 0, Vector2i.ZERO)
	_decorate(th)
	_populate(far_f)

	var sp := _cc(start_cell)
	player.position = Vector3(sp.x, 1.0, sp.z)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	knock = Vector3.ZERO
	_reveal()

func _free_cell_near(c: Vector2i) -> Vector2i:
	if _walk(c):
		return c
	for r in range(1, 6):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if _walk(c + Vector2i(x, y)):
					return c + Vector2i(x, y)
	return c

func _edge_cell_in(f: Dictionary) -> Vector2i:
	var r: Rect2i = f["rect"]
	for t in range(40):
		var c := Vector2i(gen_rng.randi_range(r.position.x, r.end.x - 1), gen_rng.randi_range(r.position.y, r.end.y - 1))
		if _walk(c) and _wall_neighbors(c) >= 1 and _wall_neighbors(c) <= 2 and c.distance_to(stairs_cell) > 2.0:
			return c
	return Vector2i(-1, -1)

func _shade(base: Color, x: int, y: int, k: int, amount: float) -> Color:
	var hsh := absi(hash(Vector3i(x, y, k))) % 1000
	var v := 1.0 + (float(hsh) / 1000.0 - 0.5) * amount
	return Color(base.r * v, base.g * v, base.b * v)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	# Godot считает лицевой стороной обход по часовой стрелке — разворачиваем при необходимости
	if (b - a).cross(c - a).dot(n) > 0.0:
		var tmp := b
		b = d
		d = tmp
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)

func _build_geometry(th: Dictionary) -> void:
	# уровень режется на куски 8x8 клеток: так и отсечение работает, и свет считается точнее
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.95
	var ch := 8
	for cy in range(0, MAP_H, ch):
		for cx in range(0, MAP_W, ch):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			if _build_chunk(st, th, cx, cy, ch):
				var mi := MeshInstance3D.new()
				mi.mesh = st.commit()
				mi.material_override = mat
				world_root.add_child(mi)

func _build_chunk(st: SurfaceTool, th: Dictionary, cx: int, cy: int, ch: int) -> bool:
	var fcol: Color = th["floor"]
	var wcol: Color = th["wall"]
	var ccol: Color = th["cave"]
	var any := false
	for y in range(cy, mini(cy + ch, MAP_H)):
		for x in range(cx, mini(cx + ch, MAP_W)):
			var i := _idx(x, y)
			if grid[i] == ROCK:
				continue
			any = true
			var h := ceil_h[i]
			var cavey := _is_cave(x, y)
			var x0 := float(x) * CELL
			var z0 := float(y) * CELL
			var x1 := x0 + CELL
			var z1 := z0 + CELL
			# пол: в залах — плитка, в пещерах — неровный камень
			var fc := _shade(fcol, x, y, 0, 0.25)
			if not cavey and (x + y) % 2 == 0:
				fc = fc.darkened(0.08)
			_quad(st, Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1), Vector3.UP, fc)
			var cc := _shade((ccol if cavey else wcol).darkened(0.35), x, y, 1, 0.3)
			_quad(st, Vector3(x0, h, z0), Vector3(x0, h, z1), Vector3(x1, h, z1), Vector3(x1, h, z0), Vector3.DOWN, cc)
			for d: Vector2i in N4:
				var nc := Vector2i(x, y) + d
				var nt := _tile(nc)
				var lo := 0.0
				if nt != ROCK:
					var nh := ceil_h[_idx(nc.x, nc.y)]
					if nh >= h:
						continue
					lo = nh
				# стена из «блоков» высотой 1 м — каменная кладка / порода
				var nrm := Vector3(-d.x, 0, -d.y)
				var band := lo
				var k := 0
				while band < h - 0.001:
					var top := minf(h, floorf(band + 1.0))
					if top - band < 0.05:
						top = minf(h, band + 1.0)
					var bc := _shade(ccol if cavey else wcol, x * 4 + d.x, y * 4 + d.y, k + int(band * 3.0), 0.32 if cavey else 0.2)
					if not cavey and k % 2 == 1:
						bc = bc.darkened(0.06)
					var ax: float
					var az: float
					var bx: float
					var bz: float
					if d.x == 1:
						ax = x1; az = z0; bx = x1; bz = z1
					elif d.x == -1:
						ax = x0; az = z1; bx = x0; bz = z0
					elif d.y == 1:
						ax = x1; az = z1; bx = x0; bz = z1
					else:
						ax = x0; az = z0; bx = x1; bz = z0
					_quad(st, Vector3(ax, band, az), Vector3(bx, band, bz), Vector3(bx, top, bz), Vector3(ax, top, az), nrm, bc)
					band = top
					k += 1
	return any

func _build_collision() -> void:
	var body := StaticBody3D.new()
	world_root.add_child(body)
	for y in range(MAP_H):
		var x := 0
		while x < MAP_W:
			var c := Vector2i(x, y)
			if _tile(c) == ROCK and _touches_open(c):
				var x2 := x
				while x2 + 1 < MAP_W and _tile(Vector2i(x2 + 1, y)) == ROCK and _touches_open(Vector2i(x2 + 1, y)):
					x2 += 1
				var cs := CollisionShape3D.new()
				var sh := BoxShape3D.new()
				var span := float(x2 - x + 1) * CELL
				sh.size = Vector3(span, 8.0, CELL)
				cs.shape = sh
				cs.position = Vector3(float(x) * CELL + span * 0.5, 2.0, (float(y) + 0.5) * CELL)
				body.add_child(cs)
				x = x2 + 1
			else:
				x += 1

func _touches_open(c: Vector2i) -> bool:
	for d: Vector2i in N8:
		if _open(c + d):
			return true
	return false

func _mat(col: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _mesh_box(parent: Node3D, pos: Vector3, size: Vector3, col: Color, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = _mat(col, glow)
	m.position = pos
	parent.add_child(m)
	return m

func _static_box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	world_root.add_child(b)
	return b

func _spawn_crack(c: Vector2i, th: Dictionary) -> void:
	if _tile(c) != CRACK:
		return
	var p := _cc(c)
	var h := 4.0
	var b := _static_box(Vector3(p.x, h * 0.5, p.z), Vector3(CELL, h, CELL))
	var wc: Color = th["wall"]
	_mesh_box(b, Vector3.ZERO, Vector3(CELL, h, CELL), wc.lightened(0.06))
	for k in range(7):
		var sz := Vector3(randf_range(0.2, 0.7), 0.06, 0.06)
		var cr := _mesh_box(b, Vector3(randf_range(-0.6, 0.6), randf_range(-1.2, 0.8), 0), sz, Color(0.05, 0.04, 0.04))
		cr.rotation.z = randf_range(-1.2, 1.2)
		var cr2 := _mesh_box(b, Vector3(0, randf_range(-1.2, 0.8), randf_range(-0.6, 0.6)), Vector3(0.06, 0.06, sz.x), Color(0.05, 0.04, 0.04))
		cr2.rotation.x = randf_range(-1.2, 1.2)
		cr.position.z = (CELL * 0.5 + 0.01) * (1.0 if k % 2 == 0 else -1.0)
		cr2.position.x = (CELL * 0.5 + 0.01) * (1.0 if k % 2 == 0 else -1.0)
	crack_nodes[c] = b

func _break_crack(c: Vector2i) -> void:
	if not crack_nodes.has(c):
		return
	var b: Node3D = crack_nodes[c]
	crack_nodes.erase(c)
	grid[_idx(c.x, c.y)] = FLOOR
	var p := _cc(c) + Vector3(0, 1.5, 0)
	_burst(p, Color(0.45, 0.4, 0.36), 26, 5.0)
	shake = maxf(shake, 0.35)
	if is_instance_valid(b):
		b.queue_free()
	_say("Тайный проход!", 2.0)
	flow_from = Vector2i(-999, -999)

func _spawn_torch(c: Vector2i, d: Vector2i, col: Color) -> void:
	var p := _cc(c) + Vector3(d.x, 0, d.y) * (CELL * 0.5 - 0.12)
	var root := Node3D.new()
	root.position = Vector3(p.x, 2.1, p.z)
	world_root.add_child(root)
	var stick := _mesh_box(root, Vector3(0, -0.15, 0), Vector3(0.09, 0.45, 0.09), Color(0.3, 0.2, 0.12))
	stick.rotation = Vector3(-d.y * 0.35, 0, d.x * 0.35)
	_mesh_box(root, Vector3(-d.x * 0.08, 0.15, -d.y * 0.08), Vector3(0.16, 0.2, 0.16), col, 4.0)
	var l := OmniLight3D.new()
	l.position = Vector3(-d.x * 0.5, 0.2, -d.y * 0.5)
	l.light_color = col
	l.light_energy = 1.7
	l.omni_range = 9.0
	l.omni_attenuation = 1.2
	root.add_child(l)
	torch_lights.append(l)

func _spawn_barrel(c: Vector2i, offset: Vector3, crate := false) -> void:
	var p := _cc(c) + offset
	var explosive := not crate and randf() < 0.1
	var b := StaticBody3D.new()
	b.position = Vector3(p.x, 0.0, p.z)
	var cs := CollisionShape3D.new()
	if crate:
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.8, 0.8, 0.8)
		cs.shape = bs
		cs.position.y = 0.4
		b.add_child(cs)
		var m := _mesh_box(b, Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8), Color(0.5, 0.36, 0.2))
		m.rotation.y = randf() * TAU
		_mesh_box(m, Vector3(0, 0, 0.41), Vector3(0.82, 0.1, 0.02), Color(0.32, 0.22, 0.12))
		_mesh_box(m, Vector3(0, 0, -0.41), Vector3(0.82, 0.1, 0.02), Color(0.32, 0.22, 0.12))
	else:
		var shp := CylinderShape3D.new()
		shp.radius = 0.4
		shp.height = 1.0
		cs.shape = shp
		cs.position.y = 0.5
		b.add_child(cs)
		var m2 := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.36
		cyl.bottom_radius = 0.36
		cyl.height = 1.0
		cyl.radial_segments = 10
		m2.mesh = cyl
		m2.material_override = _mat(Color(0.6, 0.2, 0.15) if explosive else Color(0.48, 0.32, 0.18))
		m2.position.y = 0.5
		b.add_child(m2)
		for yy in [0.2, 0.8]:
			var ring := MeshInstance3D.new()
			var rc := CylinderMesh.new()
			rc.top_radius = 0.39
			rc.bottom_radius = 0.39
			rc.height = 0.07
			rc.radial_segments = 10
			ring.mesh = rc
			ring.material_override = _mat(Color(0.2, 0.18, 0.16))
			ring.position.y = yy
			b.add_child(ring)
		if explosive:
			_mesh_box(b, Vector3(0, 0.55, 0.37), Vector3(0.3, 0.3, 0.02), Color(1.0, 0.85, 0.2), 1.5)
	world_root.add_child(b)
	barrels.append({"node": b, "pos": Vector3(p.x, 0.5, p.z), "explosive": explosive, "crate": crate})

func _spawn_chest(c: Vector2i, quality: int, face: Vector2i) -> void:
	var p := _cc(c)
	var b := _static_box(Vector3(p.x, 0.35, p.z), Vector3(1.1, 0.7, 0.75))
	if face != Vector2i.ZERO:
		b.rotation.y = atan2(float(face.x), float(face.y))
	var wood := Color(0.45, 0.28, 0.14) if quality < 2 else Color(0.35, 0.2, 0.3)
	var trim := Color(0.75, 0.6, 0.25) if quality >= 1 else Color(0.3, 0.3, 0.32)
	_mesh_box(b, Vector3(0, -0.05, 0), Vector3(1.1, 0.6, 0.75), wood)
	var lid_pivot := Node3D.new()
	lid_pivot.position = Vector3(0, 0.25, -0.375)
	b.add_child(lid_pivot)
	_mesh_box(lid_pivot, Vector3(0, 0.1, 0.375), Vector3(1.14, 0.22, 0.78), wood.lightened(0.08))
	_mesh_box(lid_pivot, Vector3(0, 0.1, 0.77), Vector3(0.18, 0.2, 0.04), trim, 0.4)
	_mesh_box(b, Vector3(0.5, -0.05, 0), Vector3(0.08, 0.62, 0.78), trim)
	_mesh_box(b, Vector3(-0.5, -0.05, 0), Vector3(0.08, 0.62, 0.78), trim)
	interacts.append({"kind": "chest", "pos": Vector3(p.x, 0.5, p.z), "node": b, "lid": lid_pivot,
		"quality": quality, "open": false})

func _spawn_hatch(c: Vector2i) -> void:
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.z)
	world_root.add_child(root)
	_mesh_box(root, Vector3(0, 0.04, 0), Vector3(1.8, 0.08, 1.8), Color(0.25, 0.25, 0.27))
	_mesh_box(root, Vector3(0, 0.09, 0), Vector3(1.4, 0.04, 1.4), Color(0.02, 0.02, 0.02))
	for k in range(4):
		_mesh_box(root, Vector3(-0.5 + k * 0.33, 0.12, 0), Vector3(0.08, 0.03, 1.3), Color(0.35, 0.24, 0.14))
	var ring := _mesh_box(root, Vector3(0, 0.13, 0), Vector3(1.9, 0.02, 1.9), Color(0.3, 1.0, 0.6), 0.8)
	ring.transparency = 0.6
	var l := OmniLight3D.new()
	l.position = Vector3(0, 0.6, 0)
	l.light_color = Color(0.4, 1.0, 0.6)
	l.light_energy = 0.9
	l.omni_range = 5.0
	root.add_child(l)
	var lab := Label3D.new()
	lab.text = "Спуск ▼"
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.font_size = 40
	lab.pixel_size = 0.008
	lab.outline_size = 8
	lab.modulate = Color(0.6, 1.0, 0.7)
	lab.position = Vector3(0, 1.3, 0)
	root.add_child(lab)
	interacts.append({"kind": "stairs", "pos": Vector3(p.x, 0.5, p.z), "node": root})

func _spawn_merchant(c: Vector2i) -> void:
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.z)
	world_root.add_child(root)
	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.4
	cm.height = 1.6
	body.mesh = cm
	body.material_override = _mat(Color(0.35, 0.22, 0.45))
	body.position.y = 0.8
	root.add_child(body)
	_mesh_box(root, Vector3(0, 1.55, 0), Vector3(0.42, 0.36, 0.42), Color(0.85, 0.7, 0.55))
	var hat := MeshInstance3D.new()
	var hc := CylinderMesh.new()
	hc.top_radius = 0.0
	hc.bottom_radius = 0.42
	hc.height = 0.6
	hat.mesh = hc
	hat.material_override = _mat(Color(0.25, 0.15, 0.4))
	hat.position.y = 2.0
	root.add_child(hat)
	_mesh_box(root, Vector3(0.45, 1.0, 0.2), Vector3(0.6, 0.5, 0.4), Color(0.5, 0.35, 0.2))
	var lamp := _mesh_box(root, Vector3(-0.5, 1.1, 0.2), Vector3(0.18, 0.25, 0.18), Color(1.0, 0.8, 0.3), 3.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.8, 0.45)
	l.light_energy = 1.4
	l.omni_range = 8.0
	lamp.add_child(l)
	var lab := Label3D.new()
	lab.text = "Торговец"
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.font_size = 40
	lab.pixel_size = 0.008
	lab.outline_size = 8
	lab.modulate = Color(1.0, 0.85, 0.5)
	lab.position = Vector3(0, 2.6, 0)
	root.add_child(lab)
	var b := _static_box(Vector3(p.x, 1.0, p.z), Vector3(0.9, 2.0, 0.9))
	b.name = "merchant_body"
	interacts.append({"kind": "merchant", "pos": Vector3(p.x, 0.5, p.z), "node": root})
	shop_offers.clear()
	shop_offers.append({"potion": true, "name": "Зелье лечения", "value": 20 + floor_level * 5})
	for k in range(4):
		var it := _make_item(_random_slot(), 1)
		it["value"] = int(float(it["value"]) * 2.0)
		shop_offers.append(it)

func _decorate(th: Dictionary) -> void:
	var rng := gen_rng
	var lc: Color = th["light"]
	var glow: Color = th["glow"]
	var torches := 0
	for f: Dictionary in feats:
		var kind: String = f["kind"]
		var r: Rect2i = f["rect"]
		var n_t := 2 + rng.randi() % 2
		if kind == "cave":
			n_t = rng.randi() % 2
		for t in range(30):
			if n_t <= 0 or torches > 46:
				break
			var c := Vector2i(rng.randi_range(r.position.x, r.end.x - 1), rng.randi_range(r.position.y, r.end.y - 1))
			if not _walk(c):
				continue
			var dirs: Array[Vector2i] = []
			for d: Vector2i in N4:
				if _tile(c + d) == ROCK:
					dirs.append(d)
			if dirs.is_empty():
				continue
			_spawn_torch(c, dirs[rng.randi() % dirs.size()], lc)
			n_t -= 1
			torches += 1
	# бочки, ящики, грибы, сталагмиты, кости
	for y in range(MAP_H):
		for x in range(MAP_W):
			var c2 := Vector2i(x, y)
			if not _walk(c2) or c2.distance_to(start_cell) < 2.0 or c2 == stairs_cell or c2.distance_to(merchant_cell) < 1.5:
				continue
			var wn := _wall_neighbors(c2)
			var h := ceil_h[_idx(x, y)]
			var cavey := _is_cave(x, y)
			if _has_prop(c2):
				continue
			var roll := rng.randf()
			if wn == 1 and roll < (0.05 if cavey else 0.075):
				var off := Vector3.ZERO
				for d2: Vector2i in N4:
					if _tile(c2 + d2) == ROCK:
						off += Vector3(d2.x, 0, d2.y) * 0.45
				var crate := rng.randf() < 0.35
				_spawn_barrel(c2, off, crate)
				if rng.randf() < 0.4:
					_spawn_barrel(c2, off * 0.2 + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)) * 0.6, false)
			elif cavey and roll < 0.13:
				_spawn_mushrooms(c2, glow, rng.randf() < 0.25)
			elif cavey and wn == 1 and roll < 0.17:
				_spawn_stalagmite(c2, th)
			elif roll < 0.2:
				var bone := _mesh_box(world_root, _cc(c2) + Vector3(rng.randf_range(-0.7, 0.7), 0.03, rng.randf_range(-0.7, 0.7)),
					Vector3(rng.randf_range(0.2, 0.5), 0.06, 0.08), Color(0.82, 0.8, 0.72))
				bone.rotation.y = rng.randf() * TAU
			if cavey and rng.randf() < 0.06:
				var sc := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.25
				cm.bottom_radius = 0.0
				cm.height = rng.randf_range(0.5, 1.2)
				cm.radial_segments = 6
				sc.mesh = cm
				sc.material_override = _mat((th["cave"] as Color).darkened(0.2))
				sc.position = _cc(c2) + Vector3(rng.randf_range(-0.6, 0.6), h - cm.height * 0.5, rng.randf_range(-0.6, 0.6))
				world_root.add_child(sc)

func _has_prop(c: Vector2i) -> bool:
	for it: Dictionary in interacts:
		if _cell_of(it["pos"]) == c:
			return true
	return false

func _spawn_mushrooms(c: Vector2i, col: Color, lit: bool) -> void:
	var base := _cc(c)
	for k in range(randi_range(2, 4)):
		var p := base + Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7))
		var hgt := randf_range(0.15, 0.45)
		_mesh_box(world_root, p + Vector3(0, hgt * 0.5, 0), Vector3(0.06, hgt, 0.06), Color(0.8, 0.8, 0.7))
		var cap := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = randf_range(0.1, 0.2)
		sm.height = sm.radius
		cap.mesh = sm
		cap.material_override = _mat(col, 2.5)
		cap.position = p + Vector3(0, hgt, 0)
		world_root.add_child(cap)
	if lit:
		var l := OmniLight3D.new()
		l.position = base + Vector3(0, 0.6, 0)
		l.light_color = col
		l.light_energy = 0.8
		l.omni_range = 4.5
		world_root.add_child(l)

func _spawn_stalagmite(c: Vector2i, th: Dictionary) -> void:
	var p := _cc(c)
	var off := Vector3.ZERO
	for d: Vector2i in N4:
		if _tile(c + d) == ROCK:
			off += Vector3(d.x, 0, d.y) * 0.5
	p += off
	var hgt := randf_range(0.8, 2.0)
	var b := StaticBody3D.new()
	b.position = p
	var cs := CollisionShape3D.new()
	var shp := CylinderShape3D.new()
	shp.radius = 0.35
	shp.height = hgt
	cs.shape = shp
	cs.position.y = hgt * 0.5
	b.add_child(cs)
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 0.42
	cm.height = hgt
	cm.radial_segments = 7
	m.mesh = cm
	m.material_override = _mat((th["cave"] as Color).darkened(0.1))
	m.position.y = hgt * 0.5
	b.add_child(m)
	world_root.add_child(b)

# ───────────────────────── ВРАГИ ─────────────────────────

func _populate(far_f: Dictionary) -> void:
	var fl := floor_level
	for f: Dictionary in feats:
		if f == feats[0]:
			continue
		if f.get("merchant", false):
			continue
		var kind: String = f["kind"]
		var n := clampi(int(f["cells"]) / 24, 1, 3) + (fl - 1) / 3
		var pool: Array[String] = []
		if kind == "cave" or kind == "round":
			pool = ["rat", "rat", "bat", "slime"]
			if fl >= 2:
				pool.append_array(["bat", "slime", "skeleton"])
		else:
			pool = ["rat", "skeleton", "skeleton"]
			if fl >= 2:
				pool.append_array(["archer", "skeleton"])
			if fl >= 3:
				pool.append("archer")
		if f == far_f:
			if fl >= LAST_FLOOR:
				_spawn_enemy(_cc(f["center"]), "king")
				for k in range(3):
					_spawn_enemy(_cc(_rand_cell_in(f)), "skeleton")
				continue
			if fl >= 3:
				_spawn_enemy(_cc(_rand_cell_in(f)), "ogre")
		for i in range(n):
			var c := _rand_cell_in(f)
			if c.x < 0 or c.distance_to(start_cell) < 7.0:
				continue
			var k2: String = pool[randi() % pool.size()]
			if k2 == "rat" and randf() < 0.5:
				_spawn_enemy(_cc(c) + Vector3(0.5, 0, 0), "rat")
			_spawn_enemy(_cc(c), k2)
	# одиночки в туннелях
	for t in range(4 + fl):
		var c2 := Vector2i(randi_range(1, MAP_W - 2), randi_range(1, MAP_H - 2))
		if _walk(c2) and c2.distance_to(start_cell) > 9.0 and _is_cave(c2.x, c2.y):
			_spawn_enemy(_cc(c2), ["rat", "bat"][randi() % 2] if fl < 3 else ["rat", "bat", "skeleton"][randi() % 3])

func _rand_cell_in(f: Dictionary) -> Vector2i:
	var r: Rect2i = f["rect"]
	for t in range(30):
		var c := Vector2i(randi_range(r.position.x, r.end.x - 1), randi_range(r.position.y, r.end.y - 1))
		if _walk(c):
			return c
	return Vector2i(-1, -1)

func _spawn_enemy(pos: Vector3, kind: String) -> void:
	var fl := float(floor_level - 1)
	var e: Dictionary = {"kind": kind, "state": "idle", "aggro": false, "cd": randf_range(0.5, 1.5), "tt": 0.0,
		"vel": Vector3.ZERO, "home": pos, "wander": pos, "wander_t": randf() * 3.0, "ph": randf() * 6.0,
		"stun": 0.0, "think": randf() * 0.4, "y": 0.0, "rad": 0.4}
	var stats := {"hp": 10.0, "dmg": 4.0, "speed": 2.4, "reach": 1.6, "windup": 0.55, "xp": 6, "gold": 3, "name": "?"}
	match kind:
		"rat": stats = {"hp": 6.0 + fl * 2.5, "dmg": 3.0 + fl, "speed": 3.4, "reach": 1.3, "windup": 0.4, "xp": 3, "gold": 1, "name": "Пещерная крыса"}
		"bat": stats = {"hp": 5.0 + fl * 2.0, "dmg": 3.0 + fl, "speed": 3.6, "reach": 1.4, "windup": 0.3, "xp": 4, "gold": 1, "name": "Нетопырь"}
		"slime": stats = {"hp": 18.0 + fl * 6.0, "dmg": 5.0 + fl * 1.5, "speed": 1.5, "reach": 1.5, "windup": 0.7, "xp": 8, "gold": 4, "name": "Слизень"}
		"skeleton": stats = {"hp": 16.0 + fl * 6.0, "dmg": 6.0 + fl * 2.0, "speed": 2.3, "reach": 1.9, "windup": 0.6, "xp": 10, "gold": 6, "name": "Скелет"}
		"archer": stats = {"hp": 11.0 + fl * 4.0, "dmg": 5.0 + fl * 1.5, "speed": 2.2, "reach": 12.0, "windup": 0.8, "xp": 10, "gold": 8, "name": "Гоблин-лучник"}
		"ogre": stats = {"hp": 80.0 + fl * 25.0, "dmg": 13.0 + fl * 3.0, "speed": 1.9, "reach": 2.6, "windup": 0.95, "xp": 60, "gold": 60, "name": "Огр — страж спуска"}
		"king": stats = {"hp": 320.0, "dmg": 16.0, "speed": 2.0, "reach": 2.8, "windup": 0.85, "xp": 200, "gold": 200, "name": "Костяной король"}
	e.merge(stats, true)
	e["max_hp"] = e["hp"]
	var root := Node3D.new()
	var col := Color(0.8, 0.3, 0.25)
	var by := 0.0
	match kind:
		"bat", "slime":
			var tex: Texture2D = tex_bat if kind == "bat" else tex_slime
			if tex != null:
				var spr := Sprite3D.new()
				spr.texture = tex
				spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				spr.pixel_size = 0.035 if kind == "bat" else 0.045
				spr.shaded = true
				spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				spr.position.y = 0.6 if kind == "slime" else 0.0
				root.add_child(spr)
				e["spr"] = spr
			else:
				var sm := MeshInstance3D.new()
				var sp := SphereMesh.new()
				sp.radius = 0.3 if kind == "bat" else 0.55
				sp.height = sp.radius * (2.0 if kind == "bat" else 1.4)
				sm.mesh = sp
				col = Color(0.35, 0.3, 0.45) if kind == "bat" else Color(0.3, 0.85, 0.4)
				var mt := _mat(col)
				sm.material_override = mt
				sm.position.y = 0.0 if kind == "bat" else 0.4
				root.add_child(sm)
				e["mat"] = mt
			by = 1.6 if kind == "bat" else 0.0
		_:
			var m := MeshInstance3D.new()
			var height := 1.6
			var radius := 0.35
			match kind:
				"rat":
					col = Color(0.4, 0.32, 0.28)
					height = 0.5
					radius = 0.25
				"skeleton":
					col = Color(0.85, 0.83, 0.75)
				"archer":
					col = Color(0.35, 0.55, 0.25)
					height = 1.3
				"ogre":
					col = Color(0.5, 0.6, 0.35)
					height = 2.6
					radius = 0.7
					e["rad"] = 0.7
				"king":
					col = Color(0.92, 0.88, 0.7)
					height = 3.0
					radius = 0.75
					e["rad"] = 0.75
			if kind == "rat":
				var bm := BoxMesh.new()
				bm.size = Vector3(0.4, 0.35, 0.8)
				m.mesh = bm
				m.position.y = 0.2
			else:
				var cm := CapsuleMesh.new()
				cm.radius = radius
				cm.height = height
				m.mesh = cm
				m.position.y = height * 0.5
			var mat := _mat(col)
			m.material_override = mat
			e["mat"] = mat
			root.add_child(m)
			var eye_y := 0.25 if kind == "rat" else height * 0.82
			var eye_z := -0.42 if kind == "rat" else -radius * 0.9
			for sx in [-0.12, 0.12]:
				var ey := _mesh_box(root, Vector3(sx * (2.0 if radius > 0.6 else 1.0), eye_y, eye_z), Vector3(0.08, 0.08, 0.04),
					Color(1.0, 0.25, 0.15) if kind != "skeleton" else Color(0.4, 0.9, 1.0), 3.0)
				ey.name = "eye"
			if kind == "skeleton" or kind == "king" or kind == "ogre":
				var wpn := _mesh_box(root, Vector3(radius + 0.15, height * 0.5, -0.3), Vector3(0.08, 0.08, 1.0 if kind != "ogre" else 1.4),
					Color(0.6, 0.6, 0.65) if kind != "ogre" else Color(0.4, 0.28, 0.15))
				e["wpn"] = wpn
			if kind == "king":
				_mesh_box(root, Vector3(0, height + 0.1, 0), Vector3(0.7, 0.3, 0.7), Color(1.0, 0.8, 0.2), 1.2)
			if kind == "archer":
				_mesh_box(root, Vector3(radius + 0.1, height * 0.6, -0.2), Vector3(0.05, 1.0, 0.05), Color(0.45, 0.3, 0.15))
	e["y"] = by
	root.position = Vector3(pos.x, by, pos.z)
	world_root.add_child(root)
	e["node"] = root
	e["base_color"] = col
	enemies.append(e)

func _flash_enemy(e: Dictionary, col := Color(1, 1, 1)) -> void:
	if e.has("spr"):
		var spr: Sprite3D = e["spr"]
		spr.modulate = Color(1, 0.3, 0.3)
		var tw := spr.create_tween()
		tw.tween_property(spr, "modulate", Color.WHITE, 0.15)
	elif e.has("mat"):
		var mat: StandardMaterial3D = e["mat"]
		mat.albedo_color = col
		var tw2 := create_tween()
		tw2.tween_property(mat, "albedo_color", e["base_color"], 0.15)

func _alert(e: Dictionary) -> void:
	if bool(e["aggro"]):
		return
	e["aggro"] = true
	var en: Node3D = e["node"]
	_popup(en.global_position + Vector3(0, 2.0 if String(e["kind"]) != "rat" else 0.9, 0), "!", Color(1.0, 0.4, 0.2))
	for o: Dictionary in enemies:
		if not bool(o["aggro"]):
			var on: Node3D = o["node"]
			if on.global_position.distance_to(en.global_position) < 7.0:
				o["aggro"] = true

func _noise_at(p: Vector3, radius: float) -> void:
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if not bool(e["aggro"]) and en.global_position.distance_to(p) < radius and _los(en.global_position, p):
			_alert(e)

func _hit_enemy(e: Dictionary, base: float, dir: Vector3, push: float, stun := 0.0) -> void:
	var dmg := base * (1.0 + dmg_bonus)
	var is_crit := randf() < crit
	if is_crit:
		dmg *= 2.0
	if not bool(e["aggro"]):
		dmg *= 1.5
		_alert(e)
	e["hp"] = float(e["hp"]) - dmg
	var heavy := String(e["kind"]) == "ogre" or String(e["kind"]) == "king"
	e["vel"] = Vector3(dir.x, 0, dir.z).normalized() * push * (0.2 if heavy else 1.0)
	if stun > 0.0 and not heavy:
		e["stun"] = maxf(float(e["stun"]), stun)
		e["state"] = "chase"
	if lifesteal > 0.0:
		player_hp = minf(max_hp, player_hp + dmg * lifesteal)
	_flash_enemy(e)
	var en: Node3D = e["node"]
	var top := 1.0 if String(e["kind"]) == "rat" else 2.0
	_popup(en.global_position + Vector3(0, top, 0), str(int(round(dmg))) + ("!" if is_crit else ""),
		Color(1.0, 0.8, 0.2) if is_crit else Color.WHITE)
	_burst(en.global_position + Vector3(0, top * 0.5, 0), Color(0.7, 0.1, 0.1) if String(e["kind"]) != "skeleton" else Color(0.9, 0.9, 0.85), 5)
	focus_enemy = e
	focus_t = 4.0

func _kill_enemy(i: int) -> void:
	var e: Dictionary = enemies[i]
	var en: Node3D = e["node"]
	var pos := en.global_position
	kills += 1
	_burst(pos + Vector3(0, 0.6, 0), e["base_color"], 16, 5.0)
	var g: int = int(e["gold"])
	if g > 0 and randf() < 0.75:
		_drop_gold(pos, randi_range(g, g * 2 + floor_level))
	if randf() < 0.07:
		_drop_potion(pos)
	var kind: String = e["kind"]
	if kind == "ogre":
		_drop_item(pos + Vector3(0.6, 0, 0), _make_item(_random_slot(), 2))
	if kind == "slime" and not e.has("small") and floor_level >= 2:
		for s in [-0.5, 0.5]:
			_spawn_enemy(pos + Vector3(s, 0, 0), "slime")
			var ne: Dictionary = enemies[enemies.size() - 1]
			ne["small"] = true
			ne["hp"] = float(ne["hp"]) * 0.35
			ne["aggro"] = true
			(ne["node"] as Node3D).scale = Vector3.ONE * 0.6
	_gain_xp(int(e["xp"]))
	if is_same(focus_enemy, e):
		focus_enemy = {}
	en.queue_free()
	enemies.remove_at(i)
	if kind == "king":
		_on_king_dead(pos)

func _on_king_dead(pos: Vector3) -> void:
	_say("Костяной король повержен!\nПортал наружу открылся", 5.0)
	var root := Node3D.new()
	root.position = Vector3(pos.x, 0, pos.z)
	world_root.add_child(root)
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.3
	cyl.bottom_radius = 1.3
	cyl.height = 0.1
	ring.mesh = cyl
	ring.material_override = _mat(Color(0.4, 1.0, 0.8), 2.0)
	root.add_child(ring)
	var l := OmniLight3D.new()
	l.light_color = Color(0.4, 1.0, 0.8)
	l.position.y = 1.0
	l.omni_range = 9.0
	root.add_child(l)
	interacts.append({"kind": "exit", "pos": Vector3(pos.x, 0.5, pos.z), "node": root})

func _gain_xp(amount: int) -> void:
	xp += amount
	var need := _xp_need()
	while xp >= need:
		xp -= need
		level += 1
		_recalc()
		player_hp = minf(max_hp, player_hp + max_hp * 0.5)
		mana = max_mana
		_say("Новый уровень: %d!\n+5 к здоровью, +3 к мане" % level, 3.0)
		gold_flash = 0.8
		need = _xp_need()

func _xp_need() -> int:
	return 20 + level * 18

func _hurt_player(amount: float, from_pos: Vector3, src: Dictionary = {}, blockable := true) -> void:
	if state != GS.PLAYING or iframes > 0.0:
		return
	var sh := _shield()
	if blockable and blocking and not sh.is_empty():
		var to_src := from_pos - player.global_position
		to_src.y = 0.0
		var look := -player.global_transform.basis.z
		look.y = 0.0
		if look.normalized().dot(to_src.normalized()) >= cos(deg_to_rad(float(sh["angle"]) * 0.5)):
			if block_t < 0.22 and not src.is_empty():
				# парирование
				src["stun"] = 1.6
				src["state"] = "chase"
				src["vel"] = -to_src.normalized() * 5.0
				_popup(player.global_position + look.normalized() * 1.2 + Vector3(0, 0.8, 0), "ПАРИРОВАНИЕ", Color(0.5, 1.0, 1.0))
				_burst(player.global_position + look.normalized() * 0.9 + Vector3(0, 0.6, 0), Color(1.0, 1.0, 0.7), 10, 4.0)
				shake = maxf(shake, 0.15)
				return
			var cost := amount * 2.4 * float(sh["smult"])
			if stamina >= cost:
				stamina -= cost
				amount *= 1.0 - float(sh["block"])
				_burst(player.global_position + look.normalized() * 0.9 + Vector3(0, 0.6, 0), Color(0.9, 0.8, 0.5), 5, 3.0)
				shake = maxf(shake, 0.12)
				knock += -to_src.normalized() * 2.5
				if amount < 0.5:
					_popup(player.global_position + look.normalized() * 1.2 + Vector3(0, 0.8, 0), "блок", Color(0.8, 0.8, 0.8))
					return
			else:
				stamina = 0.0
				guard_break = 1.0
				blocking = false
				amount *= 0.7
				_say("Щит пробит!", 1.2)
	var dmg := amount * 10.0 / (10.0 + armor)
	player_hp -= dmg
	iframes = 0.3
	hurt_flash = 0.6
	shake = maxf(shake, 0.3)
	var kb := player.global_position - from_pos
	kb.y = 0.0
	knock += kb.normalized() * 4.0
	if player_hp <= 0.0:
		player_hp = 0.0
		state = GS.DEAD
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_save_best()

func _los(a: Vector3, b: Vector3) -> bool:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var l := d.length()
	var steps := int(l / 0.5) + 1
	for i in range(1, steps):
		var t := float(i) / float(steps)
		var p := Vector2(a.x, a.z) + d * t
		if not _walk(Vector2i(floori(p.x / CELL), floori(p.y / CELL))):
			return false
	return true

func _free_at(p: Vector3, rad: float) -> bool:
	for o in [Vector2(-rad, -rad), Vector2(rad, -rad), Vector2(-rad, rad), Vector2(rad, rad)]:
		var q := Vector2(p.x, p.z) + (o as Vector2)
		if not _walk(Vector2i(floori(q.x / CELL), floori(q.y / CELL))):
			return false
	return true

func _slide(p: Vector3, mv: Vector3, rad: float) -> Vector3:
	var nx := p + Vector3(mv.x, 0, 0)
	if _free_at(nx, rad):
		p = nx
	var nz := p + Vector3(0, 0, mv.z)
	if _free_at(nz, rad):
		p = nz
	return p

func _update_flow(delta: float) -> void:
	flow_t -= delta
	var pc := _cell_of(player.global_position)
	if pc != flow_from or flow_t <= 0.0:
		flow_from = pc
		flow_t = 0.6
		flow = _bfs(pc, 30)

func _path_dir(from: Vector3) -> Vector3:
	var c := _cell_of(from)
	if flow.is_empty() or not _walk(c):
		return Vector3.ZERO
	var cur := flow[_idx(c.x, c.y)]
	if cur < 0:
		return Vector3.ZERO
	var best := c
	var bd := cur
	for d: Vector2i in N8:
		var n := c + d
		if not _walk(n):
			continue
		if d.x != 0 and d.y != 0 and (not _walk(c + Vector2i(d.x, 0)) or not _walk(c + Vector2i(0, d.y))):
			continue
		var v := flow[_idx(n.x, n.y)]
		if v >= 0 and v < bd:
			bd = v
			best = n
	if best == c:
		return Vector3.ZERO
	var t := _cc(best) - from
	t.y = 0.0
	return t.normalized()

func _update_enemies(delta: float) -> void:
	var pp := player.global_position
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var en: Node3D = e["node"]
		if not is_instance_valid(en):
			enemies.remove_at(i)
			continue
		if float(e["hp"]) <= 0.0:
			_kill_enemy(i)
			continue
		var pos := en.global_position
		var to_p := pp - pos
		to_p.y = 0.0
		var dist := to_p.length()
		if dist > 45.0:
			continue
		var dir := to_p.normalized() if dist > 0.01 else Vector3.FORWARD
		var rad: float = e["rad"]
		var kind: String = e["kind"]
		# отбрасывание
		var v: Vector3 = e["vel"]
		if v.length_squared() > 0.01:
			pos = _slide(pos, v * delta, rad)
			e["vel"] = v.move_toward(Vector3.ZERO, 18.0 * delta)
		e["cd"] = maxf(0.0, float(e["cd"]) - delta)
		if float(e["stun"]) > 0.0:
			e["stun"] = float(e["stun"]) - delta
			en.rotation.z = sin(_t * 20.0) * 0.15
			en.global_position = Vector3(pos.x, en.global_position.y, pos.z)
			continue
		en.rotation.z = 0.0
		# поиск игрока
		e["think"] = float(e["think"]) - delta
		if not bool(e["aggro"]):
			if float(e["think"]) <= 0.0:
				e["think"] = 0.35
				var sight := 13.0 if kind != "bat" else 9.0
				if dist < sight and _los(pos + Vector3(0, 1, 0), pp):
					var look := -player.global_transform.basis.z
					var sneaky := dist > 5.0 and look.dot(-dir) < 0.0
					if not sneaky or dist < 7.0:
						_alert(e)
			# бродим
			e["wander_t"] = float(e["wander_t"]) - delta
			if float(e["wander_t"]) <= 0.0:
				e["wander_t"] = randf_range(2.0, 5.0)
				var h: Vector3 = e["home"]
				e["wander"] = h + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
			var wt: Vector3 = e["wander"]
			var wd := wt - pos
			wd.y = 0.0
			if wd.length() > 0.3:
				pos = _slide(pos, wd.normalized() * float(e["speed"]) * 0.35 * delta, rad)
				en.look_at(Vector3(wt.x, en.global_position.y, wt.z), Vector3.UP)
		else:
			if dist > 32.0:
				e["aggro"] = false
			_enemy_ai(e, en, pos, dir, dist, delta)
			pos = en.global_position
		# расталкиваем
		for o: Dictionary in enemies:
			if is_same(o, e):
				continue
			var on: Node3D = o["node"]
			if not is_instance_valid(on):
				continue
			var dd := pos - on.global_position
			dd.y = 0.0
			var md := rad + float(o["rad"])
			if dd.length() < md and dd.length() > 0.001:
				pos = _slide(pos, dd.normalized() * (md - dd.length()) * 0.5, rad)
		var y: float = e["y"]
		if kind == "bat":
			y += sin(_t * 5.0 + float(e["ph"])) * 0.3
		elif kind == "slime":
			var sq := absf(sin(_t * 4.0 + float(e["ph"])))
			if e.has("spr"):
				(e["spr"] as Sprite3D).scale = Vector3(1.0 + (1.0 - sq) * 0.15, 0.85 + sq * 0.15, 1.0)
		en.global_position = Vector3(pos.x, y, pos.z)

func _enemy_ai(e: Dictionary, en: Node3D, pos: Vector3, dir: Vector3, dist: float, delta: float) -> void:
	var kind: String = e["kind"]
	var st: String = e["state"]
	var spd: float = e["speed"]
	var rad: float = e["rad"]
	var reach: float = e["reach"]
	var pp := player.global_position
	var see := _los(pos + Vector3(0, 0.5, 0), pp)
	if st != "windup":
		en.look_at(Vector3(pp.x, en.global_position.y, pp.z), Vector3.UP)
	match st:
		"windup":
			e["tt"] = float(e["tt"]) - delta
			var mat_on := int(_t * 14.0) % 2 == 0
			if e.has("mat"):
				(e["mat"] as StandardMaterial3D).albedo_color = Color(1.0, 0.95, 0.5) if mat_on else (e["base_color"] as Color)
			if e.has("wpn"):
				(e["wpn"] as Node3D).rotation.x = lerpf((e["wpn"] as Node3D).rotation.x, 1.2, delta * 6.0)
			if kind == "bat" or kind == "rat":
				pos = _slide(pos, -dir * 0.6 * delta, rad)
			if float(e["tt"]) <= 0.0:
				if e.has("mat"):
					(e["mat"] as StandardMaterial3D).albedo_color = e["base_color"]
				if e.has("wpn"):
					(e["wpn"] as Node3D).rotation.x = -0.6
				_enemy_strike(e, en, pos, dir, dist)
				e["state"] = "recover"
				e["tt"] = 0.6 if kind != "rat" else 0.4
		"recover":
			e["tt"] = float(e["tt"]) - delta
			if e.has("wpn"):
				(e["wpn"] as Node3D).rotation.x = lerpf((e["wpn"] as Node3D).rotation.x, 0.0, delta * 5.0)
			if kind == "bat":
				pos = _slide(pos, (-dir).rotated(Vector3.UP, 0.8) * spd * delta, rad)
			if float(e["tt"]) <= 0.0:
				e["state"] = "chase"
				e["cd"] = randf_range(0.5, 1.1)
		"charge":
			e["tt"] = float(e["tt"]) - delta
			var cdir: Vector3 = e["cdir"]
			var np := _slide(pos, cdir * 11.0 * delta, rad)
			if np.distance_to(pos) < 0.05:
				e["tt"] = 0.0
				shake = maxf(shake, 0.25)
			pos = np
			if not bool(e.get("hit", false)) and pos.distance_to(pp) < rad + 1.0:
				e["hit"] = true
				_hurt_player(float(e["dmg"]) * 1.2, pos, e)
			if float(e["tt"]) <= 0.0:
				e["state"] = "recover"
				e["tt"] = 1.0
		_:
			var want_dist := 0.0
			if kind == "archer":
				want_dist = 7.0
			var mv := Vector3.ZERO
			if see and dist < 14.0:
				mv = dir
				if want_dist > 0.0 and dist < want_dist:
					mv = -dir + dir.rotated(Vector3.UP, PI * 0.5) * sin(_t + float(e["ph"]))
				elif want_dist > 0.0 and dist < want_dist + 3.0:
					mv = dir.rotated(Vector3.UP, PI * 0.5) * sin(_t * 0.7 + float(e["ph"])) * 0.6
			else:
				mv = _path_dir(pos)
				if mv == Vector3.ZERO:
					mv = dir
			if kind == "bat":
				mv = mv.rotated(Vector3.UP, sin(_t * 3.0 + float(e["ph"])) * 0.9)
			if dist > reach * 0.8 or kind == "archer":
				pos = _slide(pos, mv.normalized() * spd * delta, rad)
			var can_atk := float(e["cd"]) <= 0.0 and see
			if can_atk and kind == "archer" and dist < 14.0:
				e["state"] = "windup"
				e["tt"] = float(e["windup"])
			elif can_atk and dist < reach:
				e["state"] = "windup"
				e["tt"] = float(e["windup"])
			elif can_atk and (kind == "ogre" or kind == "king") and dist > 4.0 and dist < 11.0 and randf() < 0.01:
				e["state"] = "windup"
				e["tt"] = 0.9
				e["pending_charge"] = true
			elif can_atk and kind == "king" and dist < 16.0 and randf() < 0.006:
				e["cd"] = 3.0
				for k in range(14):
					var ang := TAU * float(k) / 14.0 + _t
					_spawn_proj(pos + Vector3(0, 1.4, 0), Vector3(cos(ang), 0, sin(ang)), 7.0, false, float(e["dmg"]) * 0.6, Color(0.8, 0.5, 1.0))
	en.global_position = Vector3(pos.x, en.global_position.y, pos.z)

func _enemy_strike(e: Dictionary, en: Node3D, pos: Vector3, dir: Vector3, dist: float) -> void:
	var kind: String = e["kind"]
	if bool(e.get("pending_charge", false)):
		e["pending_charge"] = false
		e["state"] = "charge"
		e["tt"] = 0.9
		e["cdir"] = dir
		e["hit"] = false
		return
	if kind == "archer":
		var aim := player.global_position + Vector3(0, -0.2, 0) - (pos + Vector3(0, 1.1, 0))
		_spawn_proj(pos + Vector3(0, 1.1, 0) + dir * 0.5, aim, 11.0, false, float(e["dmg"]), Color(0.9, 0.8, 0.5), 0.6, e)
		e["cd"] = randf_range(1.6, 2.6)
		return
	if kind == "ogre" or kind == "king":
		_burst(pos + dir * 1.5, Color(0.6, 0.5, 0.4), 14, 5.0)
		shake = maxf(shake, 0.3)
	var look := -en.global_transform.basis.z
	look.y = 0.0
	if dist < float(e["reach"]) + 0.5 and look.normalized().dot(dir) > 0.4:
		_hurt_player(float(e["dmg"]), pos, e)
	if kind == "king" and randf() < 0.35:
		_spawn_enemy(pos + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), "skeleton")
		enemies[enemies.size() - 1]["aggro"] = true

# ───────────────────────── АТАКА ИГРОКА ─────────────────────────

func _look_flat() -> Vector3:
	var l := -player.global_transform.basis.z
	l.y = 0.0
	return l.normalized()

func _attack() -> void:
	if attack_cd > 0.0 or blocking or guard_break > 0.0:
		return
	var w := _weapon()
	var typ: String = w.get("type", "melee")
	var dmg: float = float(w["dmg"]) + float(level - 1) * 0.5
	match typ:
		"magic":
			var mc: float = w["mana"]
			if mana < mc:
				_popup(player.global_position + _look_flat() * 1.5 + Vector3(0, 0.6, 0), "нет маны", Color(0.5, 0.7, 1.0))
				attack_cd = 0.4
				return
			mana -= mc
			attack_cd = float(w["cd"])
			swing_t = 0.6
			var dir := -cam.global_transform.basis.z
			_spawn_proj(cam.global_position + dir * 0.6 + Vector3(0, -0.15, 0), dir, float(w["speed"]), true, dmg, Color(0.5, 0.8, 1.0), 0.9)
			_noise_at(player.global_position, 6.0)
		"bow":
			var sc: float = w["stam"]
			if stamina < sc:
				return
			stamina -= sc
			attack_cd = float(w["cd"])
			swing_t = 0.6
			var dir2 := -cam.global_transform.basis.z
			_spawn_proj(cam.global_position + dir2 * 0.6, dir2, float(w["speed"]), true, dmg, Color(0.95, 0.9, 0.7), 0.5)
		_:
			var cost: float = w["stam"]
			if stamina < cost * 0.4:
				_popup(player.global_position + _look_flat() * 1.5 + Vector3(0, 0.6, 0), "нет сил", Color(1.0, 0.9, 0.4))
				attack_cd = 0.4
				return
			stamina = maxf(0.0, stamina - cost)
			attack_cd = float(w["cd"])
			swing_t = 1.0
			swing_pending = true

func _do_melee_hit() -> void:
	var w := _weapon()
	var reach: float = w["reach"]
	var arc: float = w.get("arc", 0.45)
	var dmg: float = float(w["dmg"]) + float(level - 1) * 0.5
	var stun: float = w.get("stun", 0.0)
	var look := _look_flat()
	var pp := player.global_position
	var hit_any := false
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if not is_instance_valid(en):
			continue
		var to_e := en.global_position - pp
		to_e.y = 0.0
		if to_e.length() <= reach + float(e["rad"]) and look.dot(to_e.normalized()) >= arc and _los(pp, en.global_position):
			_hit_enemy(e, dmg, look, 6.0, stun)
			hit_any = true
	for i in range(barrels.size() - 1, -1, -1):
		var b: Dictionary = barrels[i]
		var bp: Vector3 = b["pos"]
		var tb := bp - pp
		tb.y = 0.0
		if tb.length() <= reach + 0.4 and look.dot(tb.normalized()) >= 0.3:
			_break_barrel(i)
			hit_any = true
	# хрупкие стены
	var dist := 0.6
	while dist <= reach + 0.6:
		var c := _cell_of(pp + look * dist)
		var tl := _tile(c)
		if tl == CRACK:
			_break_crack(c)
			hit_any = true
			break
		if tl == ROCK:
			if dist < 1.4:
				_burst(pp + look * (dist - 0.2) + Vector3(0, 0.6, 0), Color(0.7, 0.7, 0.7), 3, 2.0)
			break
		dist += 0.3
	if hit_any:
		shake = maxf(shake, 0.08)
	_noise_at(pp, 5.0)

# ───────────────────────── БОЧКИ И ЛУТ ─────────────────────────

func _break_barrel(i: int) -> void:
	var b: Dictionary = barrels[i]
	var pos: Vector3 = b["pos"]
	var node: Node3D = b["node"]
	barrels.remove_at(i)
	if is_instance_valid(node):
		node.queue_free()
	_burst(pos, Color(0.5, 0.35, 0.2), 14, 4.0)
	_noise_at(pos, 9.0)
	if bool(b["explosive"]):
		_explode(pos)
		return
	var roll := randf()
	if roll < 0.5:
		_drop_gold(pos, randi_range(2 + floor_level * 2, 6 + floor_level * 5))
	elif roll < 0.6:
		_drop_potion(pos)
	elif roll < 0.64 and bool(b["crate"]):
		_drop_item(pos, _make_item(_random_slot()))
	elif randf() < 0.3:
		_popup(pos + Vector3(0, 0.6, 0), "пусто", Color(0.7, 0.7, 0.7))

func _explode(pos: Vector3) -> void:
	_burst(pos, Color(1.0, 0.55, 0.15), 30, 8.0)
	_burst(pos, Color(0.3, 0.3, 0.3), 14, 4.0)
	shake = maxf(shake, 0.6)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.2)
	l.light_energy = 6.0
	l.omni_range = 9.0
	l.position = pos + Vector3(0, 1, 0)
	world_root.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.4)
	tw.tween_callback(l.queue_free)
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if is_instance_valid(en) and en.global_position.distance_to(pos) < 4.0:
			_hit_enemy(e, 18.0 + floor_level * 4.0, en.global_position - pos, 10.0)
	var pd := player.global_position - pos
	pd.y = 0.0
	if pd.length() < 3.5:
		_hurt_player(8.0 + floor_level * 2.0, pos, {}, false)
	for b: Dictionary in barrels:
		if (b["pos"] as Vector3).distance_to(pos) < 3.5 and not b.has("boom"):
			b["boom"] = 0.25

func _update_barrels(delta: float) -> void:
	for i in range(barrels.size() - 1, -1, -1):
		var b: Dictionary = barrels[i]
		if b.has("boom"):
			b["boom"] = float(b["boom"]) - delta
			if float(b["boom"]) <= 0.0:
				_break_barrel(i)
				return

func _scatter(pos: Vector3) -> Vector3:
	for t in range(6):
		var p := pos + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8))
		if _free_at(p, 0.2):
			return p
	return pos

func _drop_gold(pos: Vector3, amount: int) -> void:
	var p := _scatter(pos)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0.0, p.z)
	world_root.add_child(root)
	var n := clampi(amount / 4 + 1, 1, 5)
	for k in range(n):
		var c := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.12
		cyl.bottom_radius = 0.12
		cyl.height = 0.04
		cyl.radial_segments = 8
		c.mesh = cyl
		c.material_override = _mat(Color(1.0, 0.8, 0.2), 0.9)
		c.position = Vector3(randf_range(-0.15, 0.15), 0.03 + k * 0.045, randf_range(-0.15, 0.15))
		root.add_child(c)
	pickups.append({"node": root, "kind": "gold", "amount": amount, "pos": root.position, "t": 0.4})

func _drop_potion(pos: Vector3) -> void:
	var p := _scatter(pos)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0.0, p.z)
	world_root.add_child(root)
	var b := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.15
	sp.height = 0.3
	b.mesh = sp
	b.material_override = _mat(Color(1.0, 0.2, 0.3), 1.2)
	b.position.y = 0.2
	root.add_child(b)
	_mesh_box(root, Vector3(0, 0.4, 0), Vector3(0.07, 0.12, 0.07), Color(0.6, 0.45, 0.3))
	pickups.append({"node": root, "kind": "potion", "pos": root.position, "t": 0.4})

func _drop_item(pos: Vector3, it: Dictionary) -> void:
	var p := _scatter(pos)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0.0, p.z)
	world_root.add_child(root)
	var col: Color = RARITY_COLORS[int(it["rarity"])]
	var sz := Vector3(0.5, 0.12, 0.3)
	match String(it["slot"]):
		"weapon": sz = Vector3(0.1, 0.08, 0.9)
		"shield": sz = Vector3(0.6, 0.08, 0.6)
		"ring", "amulet": sz = Vector3(0.16, 0.08, 0.16)
	var m := _mesh_box(root, Vector3(0, 0.1, 0), sz, col.darkened(0.3), 0.5)
	m.rotation.y = randf() * TAU
	var lab := Label3D.new()
	lab.text = String(it["name"])
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.font_size = 32
	lab.pixel_size = 0.006
	lab.outline_size = 8
	lab.modulate = col
	lab.position = Vector3(0, 0.55, 0)
	lab.visibility_range_end = 7.0
	root.add_child(lab)
	if int(it["rarity"]) >= 2:
		var l := OmniLight3D.new()
		l.light_color = col
		l.light_energy = 0.7
		l.omni_range = 3.0
		l.position.y = 0.4
		root.add_child(l)
	var pk := {"node": root, "kind": "item", "item": it, "pos": root.position, "t": 0.0}
	pickups.append(pk)
	interacts.append({"kind": "item", "pos": Vector3(p.x, 0.5, p.z), "node": root, "pickup": pk})

func _update_pickups(delta: float) -> void:
	var pp := player.global_position
	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		var n: Node3D = pk["node"]
		if not is_instance_valid(n):
			pickups.remove_at(i)
			continue
		var kind: String = pk["kind"]
		if kind == "item":
			continue
		pk["t"] = maxf(0.0, float(pk["t"]) - delta)
		n.rotate_y(delta * 1.5)
		var d := pp - n.global_position
		d.y = 0.0
		if float(pk["t"]) > 0.0:
			continue
		if d.length() < 2.5:
			n.global_position += d.normalized() * minf(d.length(), 6.0 * delta)
		if d.length() < 0.8:
			if kind == "gold":
				var a: int = pk["amount"]
				gold += a
				gold_flash = 0.4
				_popup(n.global_position + Vector3(0, 0.8, 0), "+%d зол." % a, Color(1.0, 0.85, 0.3))
			else:
				potions += 1
				_popup(n.global_position + Vector3(0, 0.8, 0), "+зелье", Color(1.0, 0.4, 0.5))
			n.queue_free()
			pickups.remove_at(i)

func _use_potion() -> void:
	if potions <= 0:
		_say("Зелий нет", 1.0)
		return
	if player_hp >= max_hp:
		return
	potions -= 1
	player_hp = minf(max_hp, player_hp + max_hp * 0.45)
	_burst(player.global_position + _look_flat(), Color(1.0, 0.3, 0.4), 10, 2.0)

# ───────────────────────── СНАРЯДЫ ─────────────────────────

func _spawn_proj(pos: Vector3, dir: Vector3, spd: float, from_player: bool, dmg: float, col: Color, size := 1.0, _src: Dictionary = {}) -> void:
	var m := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.16
	sp.height = 0.32
	m.mesh = sp
	m.scale = Vector3.ONE * size
	m.material_override = _mat(col, 2.5)
	m.position = pos
	world_root.add_child(m)
	projectiles.append({"node": m, "vel": dir.normalized() * spd, "from_player": from_player, "dmg": dmg, "life": 4.0})

func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		var pn: MeshInstance3D = p["node"]
		if not is_instance_valid(pn):
			projectiles.remove_at(i)
			continue
		p["life"] = float(p["life"]) - delta
		var vel: Vector3 = p["vel"]
		pn.global_position += vel * delta
		var pos := pn.global_position
		var c := _cell_of(pos)
		var dead := float(p["life"]) <= 0.0 or pos.y < 0.05
		var tl := _tile(c)
		if tl != FLOOR:
			dead = true
			if tl == CRACK and bool(p["from_player"]):
				_break_crack(c)
		elif pos.y > ceil_h[_idx(c.x, c.y)]:
			dead = true
		if not dead and bool(p["from_player"]):
			for e: Dictionary in enemies:
				var en: Node3D = e["node"]
				if not is_instance_valid(en):
					continue
				var d := en.global_position - pos
				var hy := 1.0 if String(e["kind"]) != "rat" else 0.3
				d.y = en.global_position.y + hy - pos.y
				if Vector2(d.x, d.z).length() < float(e["rad"]) + 0.3 and absf(d.y) < 1.4:
					_hit_enemy(e, float(p["dmg"]), vel, 4.0)
					dead = true
					break
			if not dead:
				for bi in range(barrels.size() - 1, -1, -1):
					if (barrels[bi]["pos"] as Vector3).distance_to(pos) < 0.7:
						_break_barrel(bi)
						dead = true
						break
		elif not dead:
			var pd := player.global_position - pos
			pd.y = 0.0
			if pd.length() < 0.5:
				_hurt_player(float(p["dmg"]), pos - vel.normalized() * 2.0)
				dead = true
		if dead:
			_burst(pos, (pn.material_override as StandardMaterial3D).albedo_color, 4, 2.0)
			pn.queue_free()
			projectiles.remove_at(i)

# ───────────────────────── ЭФФЕКТЫ ─────────────────────────

func _burst(pos: Vector3, col: Color, n: int, spd := 4.0) -> void:
	if fx.size() > 240:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	for i in range(n):
		var m := MeshInstance3D.new()
		m.mesh = fx_mesh
		m.material_override = mat
		m.position = pos
		world_root.add_child(m)
		fx.append({"node": m, "life": 0.55, "max": 0.55,
			"vel": Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) * spd})

func _update_fx(delta: float) -> void:
	for i in range(fx.size() - 1, -1, -1):
		var f: Dictionary = fx[i]
		var n: MeshInstance3D = f["node"]
		if not is_instance_valid(n):
			fx.remove_at(i)
			continue
		f["life"] = float(f["life"]) - delta
		if float(f["life"]) <= 0.0:
			n.queue_free()
			fx.remove_at(i)
			continue
		var v: Vector3 = f["vel"]
		v.y -= 9.0 * delta
		f["vel"] = v
		n.position += v * delta
		if n.position.y < 0.05:
			n.position.y = 0.05
			f["vel"] = Vector3(v.x * 0.5, 0, v.z * 0.5)
		n.scale = Vector3.ONE * (float(f["life"]) / float(f["max"]))

func _popup(pos: Vector3, text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 44
	l.pixel_size = 0.008
	l.no_depth_test = true
	l.outline_size = 10
	l.position = pos
	world_root.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", pos.y + 0.9, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)

# ───────────────────────── ВЗАИМОДЕЙСТВИЕ ─────────────────────────

func _find_interact() -> Dictionary:
	var best: Dictionary = {}
	var bs := -99.0
	var look := _look_flat()
	var pp := player.global_position
	for it: Dictionary in interacts:
		if String(it["kind"]) == "chest" and bool(it["open"]):
			continue
		var d: Vector3 = (it["pos"] as Vector3) - pp
		d.y = 0.0
		var dist := d.length()
		if dist > 2.6:
			continue
		var dt := look.dot(d.normalized()) if dist > 0.01 else 1.0
		if dt < 0.55 and dist > 1.2:
			continue
		var sc := dt - dist * 0.2
		if sc > bs:
			bs = sc
			best = it
	return best

func _interact_text(it: Dictionary) -> String:
	match String(it["kind"]):
		"chest": return "[E] Открыть сундук"
		"stairs": return "[E] Спуститься на этаж %d" % (floor_level + 1)
		"merchant": return "[E] Торговать (у тебя %d зол.)" % gold
		"exit": return "[E] Выбраться на поверхность"
		"item":
			var item: Dictionary = (it["pickup"] as Dictionary)["item"]
			return "[E] Подобрать: %s (%s)" % [item["name"], RARITY_NAMES[int(item["rarity"])]]
	return ""

func _interact() -> void:
	var it := cur_interact
	if it.is_empty():
		return
	match String(it["kind"]):
		"chest":
			it["open"] = true
			var lid: Node3D = it["lid"]
			var tw := lid.create_tween()
			tw.tween_property(lid, "rotation:x", -1.9, 0.35).set_trans(Tween.TRANS_BACK)
			var q: int = it["quality"]
			var pos: Vector3 = it["pos"]
			var toward := player.global_position - pos
			toward.y = 0.0
			var drop_at := pos + toward.normalized() * 0.9
			_drop_gold(drop_at, int(randi_range(8, 18) * (1.0 + float(floor_level) * 0.5) * (1.0 + float(q) * 0.6)))
			if q >= 1 or randf() < 0.55:
				_drop_item(drop_at, _make_item(_random_slot(), q + 1))
			if randf() < 0.35 + 0.2 * float(q):
				_drop_potion(drop_at)
			if q >= 2:
				_say("Тайник! Здесь кто-то прятал ценности", 2.5)
			_burst(pos + Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.4), 12, 3.0)
			_noise_at(pos, 6.0)
		"item":
			var pk: Dictionary = it["pickup"]
			var item: Dictionary = pk["item"]
			var slot: String = item["slot"]
			if (equip.get(slot, {}) as Dictionary).is_empty():
				equip[slot] = item
				_recalc()
				_say("Надето: %s" % item["name"], 2.0)
			elif bag.size() < BAG_SIZE:
				bag.append(item)
				_say("В рюкзак: %s  (Tab — инвентарь)" % item["name"], 2.0)
			else:
				_say("Рюкзак полон!", 1.5)
				return
			var n: Node3D = pk["node"]
			if is_instance_valid(n):
				n.queue_free()
			pickups.erase(pk)
			interacts.erase(it)
			cur_interact = {}
		"stairs":
			_next_floor()
		"merchant":
			_open_menu(true)
		"exit":
			state = GS.WON
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_save_best()

# ───────────────────────── ИНВЕНТАРЬ И ТОРГОВЛЯ ─────────────────────────

func _open_menu(shop: bool) -> void:
	state = GS.SHOP if shop else GS.MENU
	menu_root.visible = true
	blocking = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	detail_label.text = "Наведи на предмет, чтобы увидеть характеристики."
	_refresh_menu()

func _close_menu() -> void:
	state = GS.PLAYING
	menu_root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _refresh_menu() -> void:
	var shop := state == GS.SHOP
	menu_title.text = "Торговец — золото: %d" % gold if shop else "Персонаж и инвентарь"
	var th: Dictionary = themes[(floor_level - 1) % themes.size()]
	var w := _weapon()
	stats_label.text = "Уровень %d   (опыт %d / %d)\n\nЗдоровье  %d / %d\nМана  %d / %d\nВыносливость  %d\n\nБроня  %.1f  (−%d%% урона)\nУрон оружия  %.1f  (+%d%%)\nКрит  %d%%\nСкорость  %+d%%\nВампиризм  %d%%\n\nЗолото  %d\nЗелья лечения  %d\n\nЭтаж %d — %s\nУбито врагов  %d" % [
		level, xp, _xp_need(), int(player_hp), int(max_hp), int(mana), int(max_mana), int(MAX_STAMINA),
		armor, int(100.0 - 1000.0 / (10.0 + armor)), float(w["dmg"]) + float(level - 1) * 0.5, int(dmg_bonus * 100.0),
		int(round(crit * 100.0)), int(round(speed_bonus * 100.0)), int(round(lifesteal * 100.0)),
		gold, potions, floor_level, th["name"], kills]
	equip_box.visible = not shop
	shop_box.visible = shop
	for s: String in SLOTS:
		var b: Button = equip_buttons[s]
		var it: Dictionary = equip.get(s, {})
		if it.is_empty():
			b.text = "%s: —" % SLOT_NAMES[s]
			b.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
		else:
			b.text = "%s: %s" % [SLOT_NAMES[s], it["name"]]
			b.add_theme_color_override("font_color", RARITY_COLORS[int(it["rarity"])])
	for i in range(BAG_SIZE):
		var gb := bag_buttons[i]
		if i < bag.size():
			gb.text = String(bag[i]["name"])
			gb.disabled = false
			gb.add_theme_color_override("font_color", RARITY_COLORS[int(bag[i]["rarity"])])
		else:
			gb.text = ""
			gb.disabled = true
	for i in range(shop_buttons.size()):
		var sb := shop_buttons[i]
		if i < shop_offers.size():
			var o: Dictionary = shop_offers[i]
			sb.visible = true
			sb.text = "%s — %d зол." % [o["name"], int(o["value"])]
			var cc: Color = Color(1.0, 0.5, 0.55) if o.has("potion") else RARITY_COLORS[int(o["rarity"])]
			sb.add_theme_color_override("font_color", cc if gold >= int(o["value"]) else cc.darkened(0.5))
		else:
			sb.visible = false
	if shop:
		menu_hint.text = "ЛКМ по товару — купить | ПКМ по вещи в рюкзаке — продать за полцены | Tab/Esc — закрыть"
	else:
		menu_hint.text = "ЛКМ по вещи — надеть (старая вернётся в рюкзак) | ПКМ — выбросить | Q — выпить зелье | Tab/Esc — закрыть"

func _compare_text(it: Dictionary) -> String:
	if not it.has("slot"):
		return ""
	var cur: Dictionary = equip.get(String(it["slot"]), {})
	if cur.is_empty() or is_same(cur, it):
		return ""
	return "\n\nСейчас надето: " + _item_desc(cur).replace("\n", "  ·  ")

func _on_bag_hover(i: int) -> void:
	if i < bag.size():
		detail_label.text = _item_desc(bag[i]) + _compare_text(bag[i])

func _on_equip_hover(s: String) -> void:
	var it: Dictionary = equip.get(s, {})
	detail_label.text = _item_desc(it) if not it.is_empty() else "%s: пусто" % SLOT_NAMES[s]

func _on_shop_hover(i: int) -> void:
	if i < shop_offers.size():
		var o: Dictionary = shop_offers[i]
		if o.has("potion"):
			detail_label.text = "Зелье лечения — восстанавливает 45% здоровья. Пить на Q."
		else:
			detail_label.text = _item_desc(o) + _compare_text(o)

func _on_bag_click(i: int) -> void:
	if i >= bag.size():
		return
	var it: Dictionary = bag[i]
	var slot: String = it["slot"]
	var old: Dictionary = equip.get(slot, {})
	equip[slot] = it
	bag.remove_at(i)
	if not old.is_empty():
		bag.insert(i, old)
	_recalc()
	_refresh_menu()
	detail_label.text = "Надето: " + _item_desc(it)

func _on_bag_gui(ev: InputEvent, i: int) -> void:
	if not (ev is InputEventMouseButton):
		return
	var mb := ev as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_RIGHT or i >= bag.size():
		return
	var it: Dictionary = bag[i]
	bag.remove_at(i)
	if state == GS.SHOP:
		var price := int(it["value"]) / 2
		gold += price
		detail_label.text = "Продано: %s за %d зол." % [it["name"], price]
	else:
		_drop_item(player.global_position + _look_flat() * 1.2, it)
		detail_label.text = "Выброшено: %s" % it["name"]
	_refresh_menu()

func _on_equip_click(s: String) -> void:
	var it: Dictionary = equip.get(s, {})
	if it.is_empty():
		return
	if bag.size() >= BAG_SIZE:
		detail_label.text = "Рюкзак полон — некуда снять."
		return
	bag.append(it)
	equip.erase(s)
	_recalc()
	_refresh_menu()

func _on_shop_click(i: int) -> void:
	if i >= shop_offers.size():
		return
	var o: Dictionary = shop_offers[i]
	var price: int = o["value"]
	if gold < price:
		detail_label.text = "Не хватает золота (нужно %d)." % price
		return
	if o.has("potion"):
		gold -= price
		potions += 1
		detail_label.text = "Куплено зелье. Зелий: %d" % potions
	else:
		if bag.size() >= BAG_SIZE:
			detail_label.text = "Рюкзак полон."
			return
		gold -= price
		bag.append(o)
		shop_offers.remove_at(i)
		detail_label.text = "Куплено: %s — смотри в рюкзаке." % o["name"]
	_refresh_menu()

# ───────────────────────── ВВОД ─────────────────────────

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: Key = (event as InputEventKey).physical_keycode
		if k == KEY_TAB or k == KEY_I:
			if state == GS.PLAYING:
				_open_menu(false)
			elif state == GS.MENU or state == GS.SHOP:
				_close_menu()
			get_viewport().set_input_as_handled()
		elif k == KEY_ESCAPE:
			if state == GS.MENU or state == GS.SHOP:
				_close_menu()
			elif state == GS.PLAYING:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		elif k == KEY_Q and (state == GS.PLAYING or state == GS.MENU):
			_use_potion()
			if state == GS.MENU:
				_refresh_menu()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: Key = (event as InputEventKey).physical_keycode
		if k == KEY_R and (state == GS.DEAD or state == GS.WON):
			_new_run()
			return
		if state != GS.PLAYING:
			return
		if k == KEY_E:
			_interact()
		elif k == KEY_M:
			big_map = not big_map
	if state != GS.PLAYING:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		player.rotate_y(-mm.relative.x * MOUSE_SENS)
		head.rotate_x(-mm.relative.y * MOUSE_SENS)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-80), deg_to_rad(80))
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_attack()

# ───────────────────────── ГЛАВНЫЙ ЦИКЛ ─────────────────────────

func _physics_process(delta: float) -> void:
	_t += delta
	banner_t = maxf(0.0, banner_t - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta * 1.5)
	gold_flash = maxf(0.0, gold_flash - delta * 2.0)
	shake = maxf(0.0, shake - delta * 2.0)
	focus_t = maxf(0.0, focus_t - delta)
	for i in range(torch_lights.size()):
		if is_instance_valid(torch_lights[i]):
			torch_lights[i].light_energy = 1.7 + sin(_t * 9.0 + float(i) * 1.7) * 0.2 + sin(_t * 23.0 + float(i)) * 0.1
	_update_fx(delta)
	if state != GS.PLAYING:
		_update_hud()
		return

	var sh := _shield()
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	guard_break = maxf(0.0, guard_break - delta)
	var want_block := (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and captured) or Input.is_physical_key_pressed(KEY_F)
	want_block = want_block and not sh.is_empty() and guard_break <= 0.0 and swing_t < 0.3
	if want_block and not blocking:
		block_t = 0.0
	blocking = want_block
	if blocking:
		block_t += delta
	attack_cd = maxf(0.0, attack_cd - delta)
	iframes = maxf(0.0, iframes - delta)

	var move_in := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var fwd := _look_flat()
	var right := player.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var wish := fwd * (-move_in.y) + right * move_in.x
	if wish.length() > 1.0:
		wish = wish.normalized()
	var spd := MOVE_SPEED * (1.0 + speed_bonus)
	var sprinting := Input.is_physical_key_pressed(KEY_SHIFT) and wish.length() > 0.1 and stamina > 1.0 and not blocking and move_in.y < 0.0
	if sprinting:
		spd *= SPRINT_MULT
		stamina = maxf(0.0, stamina - SPRINT_COST * delta)
	elif blocking:
		spd *= float(sh["slow"])
	var regen := STAMINA_REGEN + stam_regen_bonus
	if blocking:
		regen *= 0.35
	if not sprinting and attack_cd <= 0.0:
		stamina = minf(MAX_STAMINA, stamina + regen * delta)
	mana = minf(max_mana, mana + MANA_REGEN * delta)
	cam.fov = lerpf(cam.fov, 84.0 if sprinting else 78.0, delta * 6.0)

	knock = knock.move_toward(Vector3.ZERO, 14.0 * delta)
	player.velocity = wish * spd + knock
	player.move_and_slide()
	player.position.y = 1.0
	var moving := wish.length() * (spd / MOVE_SPEED)
	bob += delta * 7.5 * moving
	cam.position = Vector3(cos(bob * 0.5) * 0.025 * minf(moving, 1.5), absf(sin(bob * 0.5)) * 0.06 * minf(moving, 1.5),
		0.0) + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.12

	if captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_attack()
	if swing_pending and swing_t < 0.78:
		swing_pending = false
		_do_melee_hit()
	swing_t = maxf(0.0, swing_t - delta * 2.2)

	_update_viewmodel(delta)
	_update_flow(delta)
	_update_enemies(delta)
	_update_projectiles(delta)
	_update_pickups(delta)
	_update_barrels(delta)
	cur_interact = _find_interact()
	reveal_t -= delta
	if reveal_t <= 0.0:
		reveal_t = 0.15
		_reveal()
	crack_hint_t = maxf(0.0, crack_hint_t - delta)
	if crack_hint_t <= 0.0:
		for c: Vector2i in crack_nodes.keys():
			var cp := _cc(c)
			if Vector2(cp.x - player.global_position.x, cp.z - player.global_position.z).length() < 2.6:
				_say("Эта стена выглядит хрупкой... может, её получится разбить?", 2.5)
				crack_hint_t = 15.0
				break
	_update_hud()

func _reveal() -> void:
	var pc := _cell_of(player.global_position)
	var r := 7
	for y in range(pc.y - r, pc.y + r + 1):
		for x in range(pc.x - r, pc.x + r + 1):
			if x < 0 or y < 0 or x >= MAP_W or y >= MAP_H:
				continue
			var i := _idx(x, y)
			if explored[i] == 1 or grid[i] == ROCK:
				continue
			if Vector2(x - pc.x, y - pc.y).length() > float(r):
				continue
			if _los(player.global_position, _cc(Vector2i(x, y))):
				explored[i] = 1
			elif grid[i] == CRACK:
				var a := _cc(Vector2i(x, y)) - player.global_position
				if a.length() < 6.0:
					explored[i] = 1

func _update_viewmodel(delta: float) -> void:
	var w := _weapon()
	var id := String(w["name"])
	if id != vm_id:
		vm_id = id
		var bm := BoxMesh.new()
		var typ: String = w.get("type", "melee")
		var col := Color(0.75, 0.75, 0.8)
		match typ:
			"magic":
				bm.size = Vector3(0.06, 0.06, 1.0)
				col = Color(0.45, 0.3, 0.2)
			"bow":
				bm.size = Vector3(0.05, 0.9, 0.06)
				col = Color(0.5, 0.33, 0.18)
			_:
				var reach: float = w.get("reach", 2.0)
				bm.size = Vector3(0.035, 0.06, 0.3 + reach * 0.16)
		vm_weapon.mesh = bm
		var mat := _mat(col.lerp(RARITY_COLORS[int(w.get("rarity", 0))], 0.25))
		mat.metallic = 0.2 if typ == "melee" else 0.0
		mat.roughness = 0.4
		vm_weapon.material_override = mat
		for c in vm_weapon.get_children():
			c.queue_free()
		if typ == "magic":
			_mesh_box(vm_weapon, Vector3(0, 0, -0.52), Vector3(0.12, 0.12, 0.12), Color(0.5, 0.8, 1.0), 3.0)
		elif typ == "melee":
			_mesh_box(vm_weapon, Vector3(0, 0, bm.size.z * 0.5), Vector3(0.16, 0.04, 0.04), Color(0.4, 0.3, 0.2))
			_mesh_box(vm_weapon, Vector3(0, 0, bm.size.z * 0.5 + 0.08), Vector3(0.04, 0.04, 0.14), Color(0.3, 0.2, 0.12))
		var sh := _shield()
		if sh.is_empty():
			vm_shield.visible = false
		else:
			vm_shield.visible = true
			var sm := BoxMesh.new()
			var big := float(sh["angle"]) / 80.0
			sm.size = Vector3(0.3 * big, 0.38 * big, 0.04)
			vm_shield.mesh = sm
			vm_shield.material_override = _mat(Color(0.45, 0.3, 0.18).lerp(Color(0.6, 0.6, 0.65), clampf(float(sh["block"]) - 0.6, 0.0, 1.0) * 2.0))
	var bob_off := sin(bob) * 0.015
	var s := swing_t
	vm_weapon.position = Vector3(0.36, -0.3 + bob_off + s * 0.1, -0.72 - s * 0.15)
	vm_weapon.rotation = Vector3(0.25 - s * 1.6 * (1.0 - s) * 4.0 * 0.5, 0.2 - s * 0.9, -0.3 + s * 0.5)
	var bt := 1.0 if blocking else 0.0
	var cur := vm_shield.position
	var target := Vector3(-0.5, -0.44 + bob_off, -0.95).lerp(Vector3(-0.14, -0.22, -0.7), bt)
	vm_shield.position = cur.lerp(target, clampf(delta * 14.0, 0.0, 1.0))
	vm_shield.rotation = Vector3(0, 0.7 * (1.0 - bt), 0)

# ───────────────────────── HUD ─────────────────────────

func _update_hud() -> void:
	var vp := get_viewport().get_visible_rect().size
	var th: Dictionary = themes[(floor_level - 1) % themes.size()]
	banner.position = Vector2(vp.x * 0.5 - 450.0, 90.0)
	banner.text = banner_text
	banner.visible = banner_t > 0.0 and not menu_root.visible
	banner.modulate.a = clampf(banner_t, 0.0, 1.0)
	center_label.position = Vector2(vp.x * 0.5 - 450.0, vp.y * 0.25)
	center_label.visible = state == GS.DEAD or state == GS.WON
	if state == GS.DEAD:
		center_label.text = "ТЫ ПОГИБ\nЭтаж %d | Уровень %d | Убито %d | Золото %d\nЛучший результат: этаж %d\n\nR — новый забег" % [floor_level, level, kills, gold, best_floor]
	elif state == GS.WON:
		center_label.text = "ТЫ ВЫБРАЛСЯ ИЗ ГЛУБИН!\nУровень %d | Убито %d | Золото %d\n\nR — новый забег" % [level, kills, gold]
	hud_label.text = "Этаж %d — %s\nЗолото %d   Зелья [Q] %d   Уровень %d (%d/%d)" % [floor_level, th["name"], gold, potions, level, xp, _xp_need()]
	hud_label.visible = state == GS.PLAYING
	prompt_label.position = Vector2(vp.x * 0.5 - 350.0, vp.y * 0.62)
	prompt_label.text = _interact_text(cur_interact) if (state == GS.PLAYING and not cur_interact.is_empty()) else ""
	overlay.queue_redraw()

func _bar(pos: Vector2, size: Vector2, ratio: float, col: Color, text: String) -> void:
	overlay.draw_rect(Rect2(pos - Vector2(2, 2), size + Vector2(4, 4)), Color(0, 0, 0, 0.6))
	overlay.draw_rect(Rect2(pos, Vector2(size.x * clampf(ratio, 0.0, 1.0), size.y)), col)
	if text != "":
		overlay.draw_string(ThemeDB.fallback_font, pos + Vector2(6, size.y - 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.9))

func _draw_overlay() -> void:
	var s := overlay.size
	var c := s * 0.5
	if hurt_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.8, 0, 0, hurt_flash * 0.3))
	if gold_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 0.85, 0.3, gold_flash * 0.12))
	if state != GS.PLAYING and state != GS.DEAD and state != GS.WON:
		return
	overlay.draw_circle(c, 2.0, Color(1, 1, 1, 0.8))
	_bar(Vector2(20, s.y - 74), Vector2(260, 20), player_hp / max_hp, Color(0.75, 0.12, 0.15), "%d / %d" % [int(ceil(player_hp)), int(max_hp)])
	_bar(Vector2(20, s.y - 46), Vector2(260, 10), stamina / MAX_STAMINA, Color(0.9, 0.75, 0.2) if guard_break <= 0.0 else Color(0.5, 0.4, 0.2), "")
	_bar(Vector2(20, s.y - 30), Vector2(260, 10), mana / max_mana, Color(0.25, 0.45, 1.0), "")
	if blocking:
		overlay.draw_string(ThemeDB.fallback_font, Vector2(290, s.y - 38), "БЛОК", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 0.9, 1.0))
	var w := _weapon()
	overlay.draw_string(ThemeDB.fallback_font, Vector2(20, s.y - 84), String(w["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, RARITY_COLORS[int(w.get("rarity", 0))])
	# полоса врага
	if focus_t > 0.0 and not focus_enemy.is_empty() and float(focus_enemy["hp"]) > 0.0:
		var bw := 360.0
		var bp := Vector2(c.x - bw * 0.5, 40.0)
		_bar(bp, Vector2(bw, 12), float(focus_enemy["hp"]) / float(focus_enemy["max_hp"]), Color(0.8, 0.2, 0.2), "")
		overlay.draw_string(ThemeDB.fallback_font, bp + Vector2(0, -6), String(focus_enemy["name"]), HORIZONTAL_ALIGNMENT_CENTER, bw, 15, Color(1, 0.9, 0.85))
	_draw_map(s)

func _draw_map(s: Vector2) -> void:
	if explored.is_empty():
		return
	var pc := _cell_of(player.global_position)
	var cell_px := 4.0
	var origin: Vector2
	var x0 := 0
	var y0 := 0
	var x1 := MAP_W
	var y1 := MAP_H
	if big_map:
		cell_px = floorf(minf(s.x, s.y) * 0.85 / float(MAP_W))
		origin = s * 0.5 - Vector2(MAP_W, MAP_H) * cell_px * 0.5
		overlay.draw_rect(Rect2(origin - Vector2(8, 8), Vector2(MAP_W, MAP_H) * cell_px + Vector2(16, 16)), Color(0.05, 0.04, 0.03, 0.85))
	else:
		var rad := 22
		x0 = maxi(0, pc.x - rad)
		y0 = maxi(0, pc.y - rad)
		x1 = mini(MAP_W, pc.x + rad + 1)
		y1 = mini(MAP_H, pc.y + rad + 1)
		var center := Vector2(s.x - 110.0, 110.0)
		origin = center - (Vector2(pc) + Vector2(0.5, 0.5)) * cell_px
		overlay.draw_rect(Rect2(center - Vector2(92, 92), Vector2(184, 184)), Color(0.05, 0.04, 0.03, 0.7))
	var clip := Rect2(Vector2(s.x - 202.0, 18.0), Vector2(184, 184))
	for y in range(y0, y1):
		for x in range(x0, x1):
			var i := _idx(x, y)
			if explored[i] == 0:
				continue
			var p := origin + Vector2(x, y) * cell_px
			if not big_map and not clip.has_point(p):
				continue
			var col := Color(0.55, 0.5, 0.45) if cave_map[i] == 0 else Color(0.45, 0.4, 0.33)
			if grid[i] == CRACK:
				col = Color(0.75, 0.55, 0.3)
			overlay.draw_rect(Rect2(p, Vector2(cell_px, cell_px)), col)
	for it: Dictionary in interacts:
		var ic := _cell_of(it["pos"])
		if explored[_idx(ic.x, ic.y)] == 0:
			continue
		var p2 := origin + (Vector2(ic) + Vector2(0.5, 0.5)) * cell_px
		if not big_map and not clip.has_point(p2):
			continue
		var kc := Color(1.0, 0.85, 0.2)
		match String(it["kind"]):
			"stairs", "exit": kc = Color(0.3, 1.0, 0.5)
			"merchant": kc = Color(0.5, 0.7, 1.0)
			"item": kc = Color(0.9, 0.9, 0.9)
			"chest":
				if bool(it["open"]):
					kc = Color(0.45, 0.4, 0.3)
		overlay.draw_circle(p2, maxf(2.0, cell_px * 0.6), kc)
	var pp := origin + Vector2(player.global_position.x, player.global_position.z) / CELL * cell_px
	var f := _look_flat()
	var fd := Vector2(f.x, f.z)
	var sd := Vector2(-fd.y, fd.x)
	var sz := maxf(5.0, cell_px * 1.2)
	overlay.draw_colored_polygon(PackedVector2Array([pp + fd * sz, pp - fd * sz * 0.6 + sd * sz * 0.6, pp - fd * sz * 0.6 - sd * sz * 0.6]), Color(1.0, 0.3, 0.2))
	if big_map:
		overlay.draw_string(ThemeDB.fallback_font, origin + Vector2(0, -14), "Карта этажа (M — закрыть). Жёлтое — сундуки, зелёное — спуск, синее — торговец", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.8))
