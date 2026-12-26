


extends Node3D
# ПОДЗЕМЕЛЬЕ — шутер-рогалик (Delver + Wizordum + Isaac). Один скрипт на пустой Node3D.
# WASD — ходьба | мышь — обзор | ЛКМ/E — атака (клинок отбивает снаряды!) | 1-3/колесо — оружие
# Shift — рывок (неуязвимость) | H/Q — зелье | ESC — курсор | R — новый забег

const MOVE_SPEED := 8.4
const DASH_SPEED := 19.5
const DASH_DURATION := 0.14
const DASH_COOLDOWN := 0.75
const MOUSE_SENSITIVITY := 0.0022
const MAX_HP := 10
const MAX_MANA := 100.0
const MAX_STAMINA := 100.0
const MANA_REGEN := 19.0
const STAMINA_REGEN := 22.0
const DASH_COST := 24.0
const ROOM_H := 14.0
const DOOR_W := 3.4
const BOSS_FLOOR := 5
const SAVE_PATH := "user://best.save"
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

const ITEMS := {
	"horn": ["Бычий рог", "+25% урона"],
	"coffee": ["Крепкий кофе", "+15% скорости"],
	"metronome": ["Метроном", "+25% скорострельности"],
	"mushroom": ["Красный гриб", "+2 макс. HP и лечение"],
	"needle": ["Игла", "снаряды пробивают +1 врага"],
	"rubber": ["Резиновые пули", "снаряды рикошетят от стен x2"],
	"lens": ["Магнит-линза", "самонаведение снарядов"],
	"fire": ["Огненное сердце", "поджигает врагов"],
	"ice": ["Ледяной шип", "замедляет врагов"],
	"bomb": ["Пороховая бочка", "снаряды взрываются"],
	"triple": ["Тройной тубус", "+2 снаряда за выстрел"],
	"fang": ["Вампирский зуб", "убийства роняют сердца"],
	"orbs": ["Орбиты", "шар-спутник бьёт врагов"],
	"thunder": ["Громовой рывок", "рывок бьёт волной"],
	"eye": ["Золотой глаз", "15% шанс крита x3"],
	"giant": ["Гигантская пуля", "снаряды крупнее и сильнее"],
	"chalice": ["Чаша маны", "+50 маны и реген"],
	"shield": ["Щит", "блок удара, до конца комнаты"],
	"rage": ["Берсерк", "чем меньше HP — тем больше урон"],
	"clover": ["Клевер", "больше дропа"]
}

enum GameState { PLAYING, BLESSING_PICK, GAME_OVER, VICTORY }

var state := GameState.PLAYING
var floor_level := 1
var score := 0
var kills := 0
var best_score := 0
var secrets_found := 0
var player_hp := MAX_HP
var max_hp_current := MAX_HP
var mana := MAX_MANA
var max_mana := MAX_MANA
var stamina := MAX_STAMINA
var potions := 1
var keys_held := 0
var shield := 0
var shield_max := 0
var boss_alive := false

var weapon_bonus_dmg := 0
var regen_mult := 1.0
var dmg_mult := 1.0
var rate_mult := 1.0
var speed_mult := 1.0
var size_mult := 1.0
var pierce := 0
var bounce := 0
var homing := 0.0
var burn := false
var chill := false
var explode := false
var extra_pellets := 0
var crit := 0.0
var lifesteal := 0.0
var orbs := 0
var dash_nova := false
var berserk := false
var luck := 0.0
var owned_items: Array[String] = []
var offered: Array[String] = []

var owned_weapons: Array[String] = ["blade", "wand", "scatter"]
var active_weapon := 0
var weapons: Dictionary = {
	"blade": {"name": "Клинок", "type": "melee", "mana": 0.0, "cd": 0.28, "range": 3.6, "dmg": 4, "push": 11.5, "color": Color(0.92, 0.96, 1.0)},
	"wand": {"name": "Посох", "type": "ranged", "mana": 10.0, "cd": 0.22, "speed": 38.0, "dmg": 2, "pellets": 1, "spread": 0.0, "color": Color(0.35, 0.88, 1.0)},
	"scatter": {"name": "Веер", "type": "ranged", "mana": 20.0, "cd": 0.62, "speed": 27.0, "dmg": 1, "pellets": 6, "spread": 30.0, "color": Color(1.0, 0.72, 0.25)}
}

var themes: Array[Dictionary] = [
	{"wall": Color(0.48, 0.35, 0.33), "floor": Color(0.32, 0.24, 0.21), "light": Color(1.0, 0.78, 0.55), "bg": Color(0.07, 0.05, 0.05)},
	{"wall": Color(0.28, 0.42, 0.44), "floor": Color(0.17, 0.26, 0.28), "light": Color(0.6, 0.9, 1.0), "bg": Color(0.03, 0.06, 0.08)},
	{"wall": Color(0.42, 0.3, 0.52), "floor": Color(0.24, 0.17, 0.32), "light": Color(0.85, 0.6, 1.0), "bg": Color(0.05, 0.03, 0.08)},
	{"wall": Color(0.52, 0.28, 0.28), "floor": Color(0.3, 0.15, 0.15), "light": Color(1.0, 0.5, 0.4), "bg": Color(0.08, 0.02, 0.02)},
	{"wall": Color(0.55, 0.42, 0.2), "floor": Color(0.3, 0.22, 0.1), "light": Color(1.0, 0.85, 0.4), "bg": Color(0.08, 0.06, 0.02)}
]

var player: CharacterBody3D
var head: Node3D
var cam: Camera3D
var vm: MeshInstance3D
var vm_id := ""
var vm_kick := 0.0
var env: Environment
var world_root: Node3D
var fx_mesh: BoxMesh

var hp_bar: ProgressBar
var mana_bar: ProgressBar
var stam_bar: ProgressBar
var hud_label: Label
var info_label: Label
var banner: Label
var center_label: Label
var items_label: Label
var overlay: Control

var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var secrets: Array[Dictionary] = []
var boost_pads: Array[Dictionary] = []
var doors: Array[Dictionary] = []
var fx: Array[Dictionary] = []
var obstacles: Array[Rect2] = []
var torch_lights: Array[OmniLight3D] = []
var orb_nodes: Array[MeshInstance3D] = []
var blessing_choices: Array[Dictionary] = []
var rooms: Dictionary = {}
var cur_room := Vector2i.ZERO
var portal_node: MeshInstance3D

var dash_timer := 0.0
var dash_cd := 0.0
var attack_cd := 0.0
var iframes := 0.0
var door_cd := 0.0
var extra_vel := Vector3.ZERO
var shake := 0.0
var hurt_flash := 0.0
var pick_flash := 0.0
var banner_t := 0.0
var banner_text := ""
var orb_ang := 0.0
var _t := 0.0

var blessing_pool: Array[Dictionary] = [
	{"id": "dmg", "text": "+1 к урону всех атак"},
	{"id": "hp", "text": "+2 к макс. HP и полное лечение"},
	{"id": "regen", "text": "+35% к регену маны и стамины"},
	{"id": "potion", "text": "+1 зелье и +40 маны"},
	{"id": "shield", "text": "+1 заряд щита"},
	{"id": "speed", "text": "+12% к скорости"}
]

func _ready() -> void:
	randomize()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f:
			best_score = f.get_32()
	_init_player_and_env()
	_init_hud()
	_new_run()

func _save_best() -> void:
	if score > best_score:
		best_score = score
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f:
			f.store_32(best_score)

func _init_player_and_env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.31, 0.4)
	env.fog_enabled = true
	env.fog_density = 0.018
	env.glow_enabled = true
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)

	world_root = Node3D.new()
	add_child(world_root)

	player = CharacterBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.5
	col.shape = cap
	player.add_child(col)
	head = Node3D.new()
	head.position = Vector3(0.0, 0.65, 0.0)
	player.add_child(head)
	cam = Camera3D.new()
	cam.fov = 88.0
	head.add_child(cam)
	vm = MeshInstance3D.new()
	cam.add_child(vm)
	add_child(player)

	fx_mesh = BoxMesh.new()
	fx_mesh.size = Vector3(0.14, 0.14, 0.14)

func _mk_label(pos: Vector2, fsize: int, parent: Node) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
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

	hp_bar = ProgressBar.new()
	hp_bar.position = Vector2(20, 16)
	hp_bar.size = Vector2(240, 22)
	layer.add_child(hp_bar)
	mana_bar = ProgressBar.new()
	mana_bar.position = Vector2(20, 44)
	mana_bar.size = Vector2(240, 14)
	mana_bar.show_percentage = false
	layer.add_child(mana_bar)
	stam_bar = ProgressBar.new()
	stam_bar.position = Vector2(20, 64)
	stam_bar.size = Vector2(240, 14)
	stam_bar.max_value = MAX_STAMINA
	stam_bar.show_percentage = false
	layer.add_child(stam_bar)

	hud_label = _mk_label(Vector2(20, 86), 16, layer)
	info_label = _mk_label(Vector2(20, 140), 15, layer)
	items_label = _mk_label(Vector2(20, 400), 15, layer)
	items_label.modulate = Color(1, 1, 1, 0.85)
	banner = _mk_label(Vector2(0, 110), 26, layer)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.size = Vector2(900, 60)
	center_label = _mk_label(Vector2(0, 200), 30, layer)
	center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_label.size = Vector2(900, 300)

func _say(text: String, t := 2.5) -> void:
	banner_text = text
	banner_t = t

# ───────────────────────── ЗАБЕГ И ГЕНЕРАЦИЯ ─────────────────────────

func _new_run() -> void:
	floor_level = 1
	score = 0
	kills = 0
	secrets_found = 0
	max_hp_current = MAX_HP
	player_hp = max_hp_current
	max_mana = MAX_MANA
	mana = max_mana
	stamina = MAX_STAMINA
	potions = 1
	keys_held = 0
	shield = 0
	shield_max = 0
	weapon_bonus_dmg = 0
	regen_mult = 1.0
	dmg_mult = 1.0
	rate_mult = 1.0
	speed_mult = 1.0
	size_mult = 1.0
	pierce = 0
	bounce = 0
	homing = 0.0
	burn = false
	chill = false
	explode = false
	extra_pellets = 0
	crit = 0.0
	lifesteal = 0.0
	orbs = 0
	dash_nova = false
	berserk = false
	luck = 0.0
	owned_items.clear()
	offered.clear()
	active_weapon = 0
	state = GameState.PLAYING
	_gen_floor()
	_enter_room(Vector2i.ZERO, Vector2i.ZERO)

func _new_room(t: String) -> Dictionary:
	return {"type": t, "cleared": t == "start", "visited": false, "drops": [], "has_key": false,
		"unlocked": false, "portal": false, "seed": randi(), "secret_taken": false}

func _roll_item() -> String:
	var pool: Array[String] = []
	for id: String in ITEMS.keys():
		if not owned_items.has(id) and not offered.has(id):
			pool.append(id)
	if pool.is_empty():
		return ""
	var pick: String = pool[randi() % pool.size()]
	offered.append(pick)
	return pick

func _gen_floor() -> void:
	rooms.clear()
	var count := mini(6 + floor_level + randi() % 3, 14)
	var coords: Array[Vector2i] = [Vector2i.ZERO]
	rooms[Vector2i.ZERO] = _new_room("start")
	var guard := 0
	while coords.size() < count and guard < 800:
		guard += 1
		var base: Vector2i = coords[randi() % coords.size()]
		var n: Vector2i = base + DIRS[randi() % 4]
		if rooms.has(n):
			continue
		var nb := 0
		for d: Vector2i in DIRS:
			if rooms.has(n + d):
				nb += 1
		if nb > 1 and randf() < 0.75:
			continue
		rooms[n] = _new_room("fight")
		coords.append(n)

	var dist: Dictionary = {Vector2i.ZERO: 0}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d: Vector2i in DIRS:
			var n2: Vector2i = c + d
			if rooms.has(n2) and not dist.has(n2):
				dist[n2] = int(dist[c]) + 1
				queue.append(n2)

	var ends: Array[Vector2i] = []
	for co: Vector2i in coords:
		if co == Vector2i.ZERO:
			continue
		var cnt := 0
		for d: Vector2i in DIRS:
			if rooms.has(co + d):
				cnt += 1
		if cnt == 1:
			ends.append(co)
	var boss_c := Vector2i.ZERO
	var bd := -1
	var cand: Array[Vector2i] = ends if not ends.is_empty() else coords
	for co: Vector2i in cand:
		if co != Vector2i.ZERO and int(dist[co]) > bd:
			bd = int(dist[co])
			boss_c = co
	(rooms[boss_c] as Dictionary)["type"] = "boss"
	var tre: Array[Vector2i] = []
	for co: Vector2i in ends:
		if co != boss_c:
			tre.append(co)
	if tre.is_empty():
		for co: Vector2i in coords:
			if co != boss_c and co != Vector2i.ZERO:
				tre.append(co)
	var tc: Vector2i = tre[randi() % tre.size()]
	var tr: Dictionary = rooms[tc]
	tr["type"] = "treasure"
	tr["cleared"] = true
	var it := _roll_item()
	(tr["drops"] as Array).append({"kind": "item" if it != "" else "heart", "pos": Vector3(0, 0.95, 0), "id": it})
	var fights: Array[Vector2i] = []
	for co: Vector2i in coords:
		if String((rooms[co] as Dictionary)["type"]) == "fight":
			fights.append(co)
	if not fights.is_empty():
		(rooms[fights[randi() % fights.size()]] as Dictionary)["has_key"] = true
	var th: Dictionary = themes[(floor_level - 1) % themes.size()]
	env.background_color = th["bg"]
	env.fog_light_color = th["bg"]

func _clear_room_nodes() -> void:
	for c in world_root.get_children():
		c.queue_free()
	enemies.clear()
	projectiles.clear()
	pickups.clear()
	secrets.clear()
	boost_pads.clear()
	doors.clear()
	fx.clear()
	obstacles.clear()
	torch_lights.clear()
	portal_node = null

func _add_box(center: Vector3, size: Vector3, col: Color, collide := true, glow := 0.0) -> Node3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = glow
	m.material_override = mat
	if not collide:
		m.position = center
		world_root.add_child(m)
		return m
	var b := StaticBody3D.new()
	b.position = center
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	b.add_child(m)
	world_root.add_child(b)
	return b

func _add_pillar(x: float, z: float, sx: float, sz: float, col: Color) -> void:
	_add_box(Vector3(x, 1.6, z), Vector3(sx, 3.2, sz), col)
	obstacles.append(Rect2(x - sx * 0.5, z - sz * 0.5, sx, sz))

func _wall_span(a: float, b: float, fixed: float, along_x: bool, col: Color) -> void:
	var c := (a + b) * 0.5
	var l := b - a
	if along_x:
		_add_box(Vector3(c, 1.8, fixed), Vector3(l, 3.6, 1.0), col)
	else:
		_add_box(Vector3(fixed, 1.8, c), Vector3(1.0, 3.6, l), col)

func _build_walls(wc: Color) -> void:
	var lo := -ROOM_H - 0.5
	var hi := ROOM_H + 0.5
	var hd := DOOR_W * 0.5
	for d: Vector2i in DIRS:
		var door := rooms.has(cur_room + d)
		var along_x := d.y != 0
		var fixed := float(d.y if along_x else d.x) * (ROOM_H + 0.5)
		if door:
			_wall_span(lo, -hd, fixed, along_x, wc)
			_wall_span(hd, hi, fixed, along_x, wc)
		else:
			_wall_span(lo, hi, fixed, along_x, wc)

func _build_doors(r: Dictionary) -> void:
	for d: Vector2i in DIRS:
		var n: Vector2i = cur_room + d
		if not rooms.has(n):
			continue
		var nr: Dictionary = rooms[n]
		var key_lock: bool = String(nr["type"]) == "treasure" and not bool(nr["unlocked"])
		var horiz := d.y != 0
		var fixed := Vector3(d.x * (ROOM_H + 0.5), 1.6, d.y * (ROOM_H + 0.5))
		var sz := Vector3(DOOR_W, 3.2, 1.0) if horiz else Vector3(1.0, 3.2, DOOR_W)
		var dcol := Color(0.85, 0.65, 0.15) if key_lock else Color(0.55, 0.12, 0.12)
		var body := _add_box(fixed, sz, dcol, true, 0.5)
		var gsz := Vector3(DOOR_W, 0.05, 1.2) if horiz else Vector3(1.2, 0.05, DOOR_W)
		var glow := _add_box(Vector3(d.x * (ROOM_H - 0.6), 0.03, d.y * (ROOM_H - 0.6)), gsz, dcol, false, 1.0) as MeshInstance3D
		var dr := {"dir": d, "pos": Vector3(d.x * ROOM_H, 0.0, d.y * ROOM_H), "target": n,
			"key": key_lock, "open": false, "body": body, "glow": glow}
		doors.append(dr)
		if bool(r["cleared"]) and not key_lock:
			_open_door(dr)

func _open_door(dr: Dictionary) -> void:
	if bool(dr["open"]):
		return
	dr["open"] = true
	var b: Node3D = dr["body"]
	if is_instance_valid(b):
		b.queue_free()
	var g: MeshInstance3D = dr["glow"]
	if is_instance_valid(g):
		var gm := g.material_override as StandardMaterial3D
		gm.albedo_color = Color(0.2, 1.0, 0.5)
		gm.emission = Color(0.2, 1.0, 0.5)

func _build_layout(rng: RandomNumberGenerator, rtype: String, wc: Color) -> void:
	var lay := rng.randi() % 5
	if rtype == "treasure" or rtype == "start":
		lay = 0
	elif rtype == "boss":
		lay = 1
	match lay:
		1:
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_add_pillar(sx * 7.0, sz * 7.0, 1.8, 1.8, wc)
		2:
			_add_pillar(0.0, 0.0, 4.0, 4.0, wc)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_add_pillar(sx * 9.5, sz * 9.5, 1.5, 1.5, wc)
		3:
			for k in range(5):
				var px := rng.randf_range(3.5, ROOM_H - 3.0) * (1.0 if rng.randf() < 0.5 else -1.0)
				var pz := rng.randf_range(3.5, ROOM_H - 3.0) * (1.0 if rng.randf() < 0.5 else -1.0)
				_add_pillar(px, pz, 1.8, 1.8, wc)
		4:
			for sx in [-1.0, 1.0]:
				_add_pillar(sx * 6.5, 0.0, 1.5, 8.0, wc)

func _confine(p: Vector3, rad: float) -> Vector3:
	var lim := ROOM_H - rad - 0.5
	p.x = clampf(p.x, -lim, lim)
	p.z = clampf(p.z, -lim, lim)
	for rc: Rect2 in obstacles:
		var g := rc.grow(rad)
		if g.has_point(Vector2(p.x, p.z)):
			var dl := p.x - g.position.x
			var dr := g.end.x - p.x
			var du := p.z - g.position.y
			var dd := g.end.y - p.z
			var m := minf(minf(dl, dr), minf(du, dd))
			if m == dl:
				p.x = g.position.x
			elif m == dr:
				p.x = g.end.x
			elif m == du:
				p.z = g.position.y
			else:
				p.z = g.end.y
	return p

func _rand_spot(from: Vector3, mind: float) -> Vector3:
	for t in range(40):
		var p := Vector3(randf_range(-ROOM_H + 3.0, ROOM_H - 3.0), 1.0, randf_range(-ROOM_H + 3.0, ROOM_H - 3.0))
		if Vector2(p.x - from.x, p.z - from.z).length() < mind:
			continue
		var ok := true
		for rc: Rect2 in obstacles:
			if rc.grow(1.3).has_point(Vector2(p.x, p.z)):
				ok = false
				break
		if ok:
			return p
	return Vector3(0.0, 1.0, 0.0)

func _enter_room(coord: Vector2i, from_dir: Vector2i) -> void:
	_clear_room_nodes()
	cur_room = coord
	var r: Dictionary = rooms[coord]
	r["visited"] = true
	var th: Dictionary = themes[(floor_level - 1) % themes.size()]
	var wc: Color = th["wall"]
	var fc: Color = th["floor"]
	var lc: Color = th["light"]
	var rtype: String = r["type"]
	if rtype == "boss":
		lc = Color(1.0, 0.35, 0.3)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r["seed"])

	_add_box(Vector3(0, -0.25, 0), Vector3(ROOM_H * 2.0 + 2.0, 0.5, ROOM_H * 2.0 + 2.0), fc)
	_add_box(Vector3(0, 3.85, 0), Vector3(ROOM_H * 2.0 + 2.0, 0.5, ROOM_H * 2.0 + 2.0), fc.darkened(0.5), false)
	var cl := OmniLight3D.new()
	cl.position = Vector3(0, 3.0, 0)
	cl.light_color = lc
	cl.light_energy = 2.0
	cl.omni_range = 26.0
	world_root.add_child(cl)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var tp := Vector3(sx * (ROOM_H - 1.0), 2.4, sz * (ROOM_H - 1.0))
			_add_box(tp, Vector3(0.35, 0.5, 0.35), lc, false, 2.0)
			var l := OmniLight3D.new()
			l.position = tp + Vector3(-sx * 0.5, 0.3, -sz * 0.5)
			l.light_color = lc
			l.light_energy = 2.2
			l.omni_range = 17.0
			world_root.add_child(l)
			torch_lights.append(l)

	_build_walls(wc)
	_build_doors(r)
	_build_layout(rng, rtype, wc)

	if rtype == "treasure":
		_add_box(Vector3(0, 0.3, 0), Vector3(1.4, 0.6, 1.4), Color(0.6, 0.55, 0.4))
	if rtype == "fight":
		if rng.randf() < 0.25:
			var sp := _rand_spot(Vector3(100, 0, 100), 0.0)
			_spawn_boost_pad(sp, Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)))
			_spawn_boost_pad(sp + Vector3(1.8, 0, 0), Vector3(1, 0, 0))
		if rng.randf() < 0.3 and not bool(r["secret_taken"]):
			_spawn_secret(_rand_spot(Vector3(100, 0, 100), 0.0), ["potion", "mana", "heart"][rng.randi() % 3])
	for d: Dictionary in r["drops"]:
		_spawn_pickup_node(d)
	if bool(r["portal"]):
		_spawn_portal()

	var spawn := Vector3(0.0, 1.0, 4.0)
	var yaw := 0.0
	if from_dir != Vector2i.ZERO:
		spawn = Vector3(-from_dir.x * (ROOM_H - 3.0), 1.0, -from_dir.y * (ROOM_H - 3.0))
		yaw = atan2(-float(from_dir.x), -float(from_dir.y))
	player.position = spawn
	player.velocity = Vector3.ZERO
	player.rotation = Vector3(0.0, yaw, 0.0)
	head.rotation = Vector3.ZERO
	extra_vel = Vector3.ZERO
	door_cd = 0.4
	dash_timer = 0.0
	attack_cd = 0.0

	if not bool(r["cleared"]):
		_spawn_wave(rtype, spawn)
		if rtype == "boss":
			_say("БОСС ЭТАЖА %d!" % floor_level, 3.0)
	elif rtype == "treasure":
		_say("Сокровищница! Возьми предмет", 3.0)
	elif rtype == "start" and floor_level == 1 and not bool(r.get("shown", false)):
		r["shown"] = true
		_say("Зачищай комнаты, ищи ключ к золотой двери, убей босса", 5.0)

func _spawn_wave(rtype: String, entry: Vector3) -> void:
	var hb := (floor_level - 1) * 2
	if rtype == "boss":
		_spawn_enemy(Vector3(0.0, 1.0, 0.0), "boss", 38 + floor_level * 14, true)
		return
	var pool: Array[String] = ["grunt", "grunt", "shooter"]
	if floor_level >= 2:
		pool.append_array(["bat", "charger"])
	if floor_level >= 3:
		pool.append("caster")
	var n := mini(3 + randi() % 3 + floor_level / 2, 9)
	for i in range(n):
		var k: String = pool[randi() % pool.size()]
		var hp := 5
		match k:
			"shooter", "caster":
				hp = 6
			"bat":
				hp = 3
			"charger":
				hp = 8
		_spawn_enemy(_rand_spot(entry, 8.0), k, hp + hb, false)

func _spawn_secret(pos: Vector3, reward_kind: String) -> void:
	var m := _add_box(Vector3(pos.x, 0.07, pos.z), Vector3(1.5, 0.14, 1.5), Color(1.0, 0.68, 0.12), false, 0.75) as MeshInstance3D
	secrets.append({"pos": pos, "reward": reward_kind, "mesh": m, "found": false})

func _spawn_boost_pad(pos: Vector3, push_dir: Vector3) -> void:
	_add_box(Vector3(pos.x, 0.06, pos.z), Vector3(1.8, 0.12, 1.8), Color(0.2, 0.55, 1.0), false, 0.85)
	boost_pads.append({"pos": pos, "dir": push_dir.normalized() if push_dir.length() > 0.01 else Vector3.RIGHT})

func _spawn_portal() -> void:
	portal_node = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.6
	cyl.bottom_radius = 1.6
	cyl.height = 0.25
	portal_node.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.98, 0.65)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.98, 0.65)
	mat.emission_energy_multiplier = 1.5
	portal_node.material_override = mat
	portal_node.position = Vector3(0, 0.15, -5.0)
	world_root.add_child(portal_node)
	var l := OmniLight3D.new()
	l.light_color = Color(0.2, 1.0, 0.6)
	l.position = Vector3(0, 1.0, 0)
	l.omni_range = 8.0
	portal_node.add_child(l)

# ───────────────────────── ПРЕДМЕТЫ И ДРОП ─────────────────────────

func _item_color(id: String) -> Color:
	return Color.from_hsv(float(absi(hash(id)) % 360) / 360.0, 0.65, 1.0)

func _add_drop(kind: String, pos: Vector3, id := "") -> void:
	var r: Dictionary = rooms[cur_room]
	var p := _confine(Vector3(pos.x, 0.6, pos.z), 0.6)
	var d := {"kind": kind, "pos": Vector3(p.x, 0.6, p.z), "id": id}
	(r["drops"] as Array).append(d)
	_spawn_pickup_node(d)

func _spawn_pickup_node(d: Dictionary) -> void:
	var kind: String = d["kind"]
	var pos: Vector3 = d["pos"]
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission_energy_multiplier = 0.8
	var col := Color(0.25, 0.75, 1.0)
	match kind:
		"heart":
			col = Color(1.0, 0.2, 0.3)
		"potion":
			col = Color(0.25, 0.95, 0.45)
		"key":
			col = Color(1.0, 0.85, 0.15)
		"item":
			col = _item_color(String(d["id"]))
	mat.albedo_color = col
	mat.emission = col
	if kind == "key" or kind == "item":
		var bm := BoxMesh.new()
		bm.size = Vector3(0.3, 0.7, 0.15) if kind == "key" else Vector3(0.6, 0.6, 0.6)
		m.mesh = bm
	else:
		var sp := SphereMesh.new()
		sp.radius = 0.32
		sp.height = 0.64
		m.mesh = sp
	m.material_override = mat
	m.position = pos
	world_root.add_child(m)
	if kind == "item":
		var l := OmniLight3D.new()
		l.light_color = col
		l.omni_range = 7.0
		m.add_child(l)
	pickups.append({"node": m, "kind": kind, "drop": d, "base_y": pos.y, "ph": randf() * 6.0})

func _apply_item(id: String) -> void:
	owned_items.append(id)
	match id:
		"horn": dmg_mult += 0.25
		"coffee": speed_mult += 0.15
		"metronome": rate_mult += 0.25
		"mushroom":
			max_hp_current += 2
			player_hp = mini(max_hp_current, player_hp + 2)
		"needle": pierce += 1
		"rubber": bounce += 2
		"lens": homing += 4.0
		"fire": burn = true
		"ice": chill = true
		"bomb": explode = true
		"triple": extra_pellets += 2
		"fang": lifesteal += 0.12
		"orbs": orbs += 1
		"thunder": dash_nova = true
		"eye": crit += 0.15
		"giant":
			size_mult += 0.6
			dmg_mult += 0.1
		"chalice":
			max_mana += 50.0
			mana += 50.0
			regen_mult += 0.25
		"shield":
			shield_max += 1
			shield = shield_max
		"rage": berserk = true
		"clover": luck += 0.1

func _update_pickups() -> void:
	var r: Dictionary = rooms[cur_room]
	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		var pn: MeshInstance3D = pk["node"]
		if not is_instance_valid(pn):
			pickups.remove_at(i)
			continue
		pn.rotate_y(0.03)
		pn.position.y = float(pk["base_y"]) + sin(_t * 3.0 + float(pk["ph"])) * 0.12
		if player.global_position.distance_to(pn.global_position) > 1.65:
			continue
		var kind: String = pk["kind"]
		match kind:
			"heart":
				if player_hp >= max_hp_current:
					continue
				player_hp = mini(max_hp_current, player_hp + 2)
			"potion":
				potions += 1
			"mana":
				mana = minf(max_mana, mana + 35.0)
				stamina = minf(MAX_STAMINA, stamina + 35.0)
			"key":
				keys_held += 1
				_say("Ключ! Открывает золотую дверь", 2.0)
			"item":
				var id: String = (pk["drop"] as Dictionary)["id"]
				_apply_item(id)
				_say("%s — %s" % [ITEMS[id][0], ITEMS[id][1]], 4.0)
				pick_flash = 0.6
				_burst(pn.global_position, _item_color(id), 24, 6.0)
		(r["drops"] as Array).erase(pk["drop"])
		pn.queue_free()
		pickups.remove_at(i)

# ───────────────────────── ЭФФЕКТЫ ─────────────────────────

func _burst(pos: Vector3, col: Color, n: int, spd := 4.0) -> void:
	if fx.size() > 260:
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
		fx.append({"node": m, "life": 0.5, "max": 0.5,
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
		n.scale = Vector3.ONE * (float(f["life"]) / float(f["max"]))

func _popup(pos: Vector3, text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.pixel_size = 0.01
	l.no_depth_test = true
	l.outline_size = 10
	l.position = pos
	world_root.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", pos.y + 1.2, 0.6)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)

func _flash(e: Dictionary) -> void:
	var mat: StandardMaterial3D = e["mat"]
	var orig: Color = e["base_color"]
	mat.albedo_color = Color.WHITE
	var tw := create_tween()
	tw.tween_property(mat, "albedo_color", orig, 0.12)

func _nova(pos: Vector3, radius: float, dmg: float) -> void:
	_burst(pos, Color(1.0, 0.6, 0.2), 18, 7.0)
	shake = maxf(shake, 0.25)
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if not is_instance_valid(en):
			continue
		var d := en.global_position - pos
		if d.length() < radius:
			_hit_enemy(e, dmg, d, 9.0)

# ───────────────────────── ВРАГИ ─────────────────────────

func _spawn_enemy(pos: Vector3, kind: String, hp: int, is_boss: bool) -> void:
	var col := Color(0.95, 0.3, 0.25)
	var by := 1.0
	var ez := -0.42
	var m := MeshInstance3D.new()
	match kind:
		"boss":
			col = Color(1.0, 0.2, 0.42)
			var bm := BoxMesh.new()
			bm.size = Vector3(1.25, 1.95, 1.25)
			m.mesh = bm
			ez = -0.64
		"bat":
			col = Color(0.4, 0.4, 0.6)
			by = 1.5
			var sm := SphereMesh.new()
			sm.radius = 0.3
			sm.height = 0.6
			m.mesh = sm
			ez = -0.27
		"charger":
			col = Color(1.0, 0.55, 0.15)
			var bm2 := BoxMesh.new()
			bm2.size = Vector3(1.0, 1.3, 1.0)
			m.mesh = bm2
			ez = -0.52
		_:
			if kind == "shooter":
				col = Color(0.85, 0.35, 0.98)
			elif kind == "caster":
				col = Color(0.3, 0.9, 0.7)
			var cm := CapsuleMesh.new()
			cm.radius = 0.45
			cm.height = 1.4
			m.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	m.material_override = mat
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color.WHITE
	eye_mat.emission_enabled = true
	eye_mat.emission = Color.WHITE
	for sx in [-0.17, 0.17]:
		var ey := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.09
		es.height = 0.18
		ey.mesh = es
		ey.material_override = eye_mat
		ey.position = Vector3(sx, 0.3, ez)
		m.add_child(ey)
	pos = _confine(pos, 0.5)
	m.position = Vector3(pos.x, by, pos.z)
	m.scale = Vector3.ONE * 0.05
	world_root.add_child(m)
	_burst(m.position, col, 8, 3.0)
	enemies.append({"node": m, "mat": mat, "base_color": col, "hp": hp, "max_hp": hp, "kind": kind,
		"is_boss": is_boss, "vel": Vector3.ZERO, "cd": 1.0, "spawn_t": 0.8, "burn_t": 0.0, "burn_tick": 0.0,
		"slow_t": 0.0, "state": "idle", "tt": 0.0, "dirv": Vector3.ZERO, "hit": false, "atk": 0,
		"ph": randf() * 6.0, "orb_cd": 0.0, "y": by})

func _hit_enemy(e: Dictionary, base: float, dir: Vector3, knock: float) -> void:
	if float(e["spawn_t"]) > 0.0:
		return
	var dmg := base
	var is_crit := false
	if randf() < crit:
		dmg *= 3.0
		is_crit = true
	if berserk:
		dmg *= 1.0 + (1.0 - float(player_hp) / float(max_hp_current)) * 0.8
	var final := maxi(1, int(round(dmg)))
	e["hp"] = int(e["hp"]) - final
	var k := Vector3(dir.x, 0.0, dir.z).normalized() * (knock * (0.2 if bool(e["is_boss"]) else 1.0))
	e["vel"] = k
	if burn:
		e["burn_t"] = 3.0
	if chill:
		e["slow_t"] = 2.5
	_flash(e)
	var en: Node3D = e["node"]
	_popup(en.global_position + Vector3(0, 1.4, 0), str(final) + ("!" if is_crit else ""),
		Color(1.0, 0.8, 0.2) if is_crit else Color.WHITE)
	_burst(en.global_position, e["base_color"], 4)

func _kill_enemy(i: int) -> void:
	var e: Dictionary = enemies[i]
	var en: MeshInstance3D = e["node"]
	var pos := en.global_position
	var boss := bool(e["is_boss"])
	score += 500 if boss else 30 + floor_level * 5
	kills += 1
	_burst(pos, e["base_color"], 20 if boss else 12, 6.0)
	shake = maxf(shake, 0.5 if boss else 0.15)
	if randf() < lifesteal:
		_add_drop("heart", pos)
	elif randf() < 0.10 + luck:
		_add_drop("mana", pos)
	en.queue_free()
	enemies.remove_at(i)

func _damage_player(amt: int, kb := Vector3.ZERO) -> void:
	if state != GameState.PLAYING or iframes > 0.0 or dash_timer > 0.0:
		return
	if shield > 0:
		shield -= 1
		iframes = 0.6
		_burst(player.global_position, Color(0.4, 0.9, 1.0), 14, 5.0)
		return
	player_hp = maxi(0, player_hp - amt)
	iframes = 0.7
	hurt_flash = 0.6
	shake = maxf(shake, 0.4)
	extra_vel += kb
	if player_hp <= 0:
		state = GameState.GAME_OVER
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_save_best()

func _ai(e: Dictionary, en: MeshInstance3D, dir: Vector3, dist: float, delta: float, sl: float) -> void:
	var kind: String = e["kind"]
	e["cd"] = maxf(0.0, float(e["cd"]) - delta)
	var pp := player.global_position
	match kind:
		"grunt":
			if dist > 1.4:
				en.global_position += dir * 4.6 * sl * delta
			elif float(e["cd"]) <= 0.0:
				e["cd"] = 0.85
				_damage_player(2, dir * 6.5)
		"bat":
			var side := dir.rotated(Vector3.UP, sin(_t * 4.0 + float(e["ph"])))
			en.global_position += side * 6.5 * sl * delta
			if dist < 1.3 and float(e["cd"]) <= 0.0:
				e["cd"] = 0.7
				_damage_player(1, dir * 5.0)
		"shooter":
			if dist > 9.0:
				en.global_position += dir * 3.5 * sl * delta
			elif dist < 5.5:
				en.global_position -= dir * 3.0 * sl * delta
			if float(e["cd"]) <= 0.0:
				e["cd"] = 1.35
				var aim := (pp - en.global_position).rotated(Vector3.UP, randf_range(-0.08, 0.08))
				_spawn_proj(en.global_position + dir * 0.7, aim, 14.0, false, 1.0, Color(1.0, 0.25, 0.75))
		"caster":
			var sgn := 1.0 if int(float(e["ph"])) % 2 == 0 else -1.0
			en.global_position += dir.rotated(Vector3.UP, 1.5708) * 2.6 * sgn * sl * delta
			if dist < 6.0:
				en.global_position -= dir * 2.5 * sl * delta
			elif dist > 11.0:
				en.global_position += dir * 3.0 * sl * delta
			if float(e["cd"]) <= 0.0:
				e["cd"] = 1.9
				for a in [-0.3, 0.0, 0.3]:
					_spawn_proj(en.global_position + dir * 0.7, dir.rotated(Vector3.UP, a), 11.0, false, 1.0, Color(0.3, 1.0, 0.8))
		"charger":
			_charge_ai(e, en, dir, dist, delta, sl, 2.2, 2)
		"boss":
			_boss_ai(e, en, dir, dist, delta, sl)

func _charge_ai(e: Dictionary, en: MeshInstance3D, dir: Vector3, dist: float, delta: float, sl: float, walk: float, dmg: int) -> void:
	var st: String = e["state"]
	var mat: StandardMaterial3D = e["mat"]
	var bc: Color = e["base_color"]
	if st == "idle":
		if dist > 2.0:
			en.global_position += dir * walk * sl * delta
		if float(e["cd"]) <= 0.0 and dist < 12.0:
			e["state"] = "windup"
			e["tt"] = 0.65
	elif st == "windup":
		e["tt"] = float(e["tt"]) - delta
		mat.albedo_color = Color(1.0, 1.0, 0.4) if int(_t * 16.0) % 2 == 0 else bc
		if float(e["tt"]) <= 0.0:
			e["state"] = "charge"
			e["tt"] = 0.5
			e["dirv"] = dir
			e["hit"] = false
			mat.albedo_color = bc
	else:
		e["tt"] = float(e["tt"]) - delta
		en.global_position += (e["dirv"] as Vector3) * 17.0 * delta
		if not bool(e["hit"]) and dist < 1.7:
			e["hit"] = true
			_damage_player(dmg, (e["dirv"] as Vector3) * 8.0)
		if float(e["tt"]) <= 0.0:
			e["state"] = "idle"
			e["cd"] = 1.4

func _boss_ai(e: Dictionary, en: MeshInstance3D, dir: Vector3, dist: float, delta: float, sl: float) -> void:
	var hpr := float(e["hp"]) / float(e["max_hp"])
	var phase := 0 if hpr > 0.66 else (1 if hpr > 0.33 else 2)
	if String(e["state"]) != "idle":
		_charge_ai(e, en, dir, dist, delta, sl, 0.0, 3)
		return
	if dist > 8.0:
		en.global_position += dir * 3.2 * sl * delta
	elif dist < 4.0:
		en.global_position -= dir * 2.5 * sl * delta
	if float(e["cd"]) > 0.0:
		return
	e["cd"] = [1.7, 1.4, 1.1][phase]
	var atk: int = int(e["atk"])
	e["atk"] = atk + 1
	var origin := en.global_position
	var aim := player.global_position - origin
	var pattern := atk % 4
	if pattern == 2 and (phase < 1 or enemies.size() >= 7):
		pattern = 0
	if pattern == 3 and phase < 1:
		pattern = 1
	match pattern:
		0:
			var n := 3 + phase * 2
			for k in range(n):
				var a := (float(k) - float(n - 1) * 0.5) * 0.22
				_spawn_proj(origin + dir * 0.9, aim.rotated(Vector3.UP, a), 13.0, false, 1.0, Color(1.0, 0.25, 0.4))
		1:
			var n2 := 12 + phase * 4
			for k in range(n2):
				var ang := TAU * float(k) / float(n2) + _t
				_spawn_proj(origin, Vector3(cos(ang), 0.0, sin(ang)), 9.0, false, 1.0, Color(1.0, 0.5, 0.2))
		2:
			_spawn_enemy(origin + Vector3(2.5, 0, 0), "grunt", 4 + floor_level * 2, false)
			_spawn_enemy(origin + Vector3(-2.5, 0, 0), "bat", 3 + floor_level, false)
		3:
			e["state"] = "windup"
			e["tt"] = 0.65

func _update_enemies(delta: float) -> void:
	var any_boss := false
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var en: MeshInstance3D = e["node"]
		if not is_instance_valid(en):
			enemies.remove_at(i)
			continue
		if float(e["burn_t"]) > 0.0:
			e["burn_t"] = float(e["burn_t"]) - delta
			e["burn_tick"] = float(e["burn_tick"]) - delta
			if float(e["burn_tick"]) <= 0.0:
				e["burn_tick"] = 0.5
				e["hp"] = int(e["hp"]) - 1
				_burst(en.global_position, Color(1.0, 0.5, 0.1), 2, 2.0)
		e["slow_t"] = maxf(0.0, float(e["slow_t"]) - delta)
		e["orb_cd"] = maxf(0.0, float(e["orb_cd"]) - delta)
		if int(e["hp"]) <= 0:
			_kill_enemy(i)
			continue
		if bool(e["is_boss"]):
			any_boss = true
		if float(e["spawn_t"]) > 0.0:
			e["spawn_t"] = float(e["spawn_t"]) - delta
			en.scale = Vector3.ONE * maxf(0.05, 1.0 - clampf(float(e["spawn_t"]) / 0.8, 0.0, 1.0))
			continue
		en.scale = Vector3.ONE
		en.global_position += (e["vel"] as Vector3) * delta
		e["vel"] = (e["vel"] as Vector3).move_toward(Vector3.ZERO, 20.0 * delta)
		var to_p := player.global_position - en.global_position
		to_p.y = 0.0
		var dist := to_p.length()
		var dir := to_p.normalized() if dist > 0.01 else Vector3.FORWARD
		if dist > 0.1:
			en.look_at(Vector3(player.global_position.x, en.global_position.y, player.global_position.z), Vector3.UP)
		var sl := 0.5 if float(e["slow_t"]) > 0.0 else 1.0
		if dist < 40.0:
			_ai(e, en, dir, dist, delta, sl)
		var cp := _confine(en.global_position, 0.5)
		var by: float = float(e["y"])
		if String(e["kind"]) == "bat":
			by += sin(_t * 5.0 + float(e["ph"])) * 0.25
		en.global_position = Vector3(cp.x, by, cp.z)
	boss_alive = any_boss
	var r: Dictionary = rooms[cur_room]
	if not bool(r["cleared"]) and enemies.is_empty():
		_on_room_cleared()

func _on_room_cleared() -> void:
	var r: Dictionary = rooms[cur_room]
	r["cleared"] = true
	score += 50
	shield = shield_max
	for dr: Dictionary in doors:
		if not bool(dr["key"]):
			_open_door(dr)
	_say("Комната зачищена!", 1.8)
	var c := Vector3(randf_range(-2, 2), 0.6, randf_range(-2, 2))
	if bool(r["has_key"]):
		_add_drop("key", c)
	var roll := randf()
	if roll < 0.30 + luck:
		_add_drop("heart", c + Vector3(1.5, 0, 0))
	elif roll < 0.55 + luck:
		_add_drop("mana", c + Vector3(1.5, 0, 0))
	elif roll < 0.70 + luck:
		_add_drop("potion", c + Vector3(1.5, 0, 0))
	if String(r["type"]) == "boss":
		score += 300
		r["portal"] = true
		_spawn_portal()
		var it := _roll_item()
		_add_drop("item" if it != "" else "heart", Vector3(4.5, 0.6, 0.0), it)
		_say("Босс повержен! Возьми награду и входи в портал", 4.0)

# ───────────────────────── СНАРЯДЫ ─────────────────────────

func _spawn_proj(pos: Vector3, dir: Vector3, spd: float, from_player: bool, dmg: float, col: Color, size := 1.0) -> void:
	var m := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.2
	sp.height = 0.4
	m.mesh = sp
	m.scale = Vector3.ONE * size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.0
	m.material_override = mat
	m.position = pos
	world_root.add_child(m)
	projectiles.append({"node": m, "vel": dir.normalized() * spd, "from_player": from_player, "dmg": dmg,
		"life": 3.0, "pierce": pierce if from_player else 0, "bounce": bounce if from_player else 0,
		"homing": homing if from_player else 0.0, "explode": explode and from_player, "size": size, "hits": []})

func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		var pn: MeshInstance3D = p["node"]
		if not is_instance_valid(pn):
			projectiles.remove_at(i)
			continue
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			pn.queue_free()
			projectiles.remove_at(i)
			continue
		var fp := bool(p["from_player"])
		var vel: Vector3 = p["vel"]
		if fp and float(p["homing"]) > 0.0:
			var best: Dictionary = {}
			var bd := 14.0
			for e: Dictionary in enemies:
				var en: Node3D = e["node"]
				if not is_instance_valid(en) or float(e["spawn_t"]) > 0.0:
					continue
				var dd := pn.global_position.distance_to(en.global_position)
				if dd < bd:
					bd = dd
					best = e
			if not best.is_empty():
				var tgt := ((best["node"] as Node3D).global_position - pn.global_position).normalized() * vel.length()
				vel = vel.lerp(tgt, clampf(float(p["homing"]) * delta, 0.0, 1.0))
				p["vel"] = vel
		pn.global_position += vel * delta
		var pos := pn.global_position
		var dead := false
		if absf(pos.x) > ROOM_H - 0.5:
			if int(p["bounce"]) > 0:
				p["bounce"] = int(p["bounce"]) - 1
				vel.x = -vel.x
				p["vel"] = vel
				pn.position.x = clampf(pos.x, -ROOM_H + 0.5, ROOM_H - 0.5)
			else:
				dead = true
		if absf(pos.z) > ROOM_H - 0.5:
			if int(p["bounce"]) > 0:
				p["bounce"] = int(p["bounce"]) - 1
				vel.z = -vel.z
				p["vel"] = vel
				pn.position.z = clampf(pos.z, -ROOM_H + 0.5, ROOM_H - 0.5)
			else:
				dead = true
		if pos.y < 0.1 or pos.y > 3.5:
			dead = true
		if not dead:
			for rc: Rect2 in obstacles:
				if rc.has_point(Vector2(pos.x, pos.z)):
					dead = true
					break
		if dead:
			_burst(pos, Color(1, 1, 1), 3, 2.0)
			if bool(p["explode"]):
				_nova(pos, 3.2, float(p["dmg"]) * 0.7)
			pn.queue_free()
			projectiles.remove_at(i)
			continue
		if fp:
			var hit_r := 1.0 + 0.2 * float(p["size"])
			var consumed := false
			for e: Dictionary in enemies:
				var en2: Node3D = e["node"]
				if not is_instance_valid(en2) or float(e["spawn_t"]) > 0.0:
					continue
				var eid := en2.get_instance_id()
				if (p["hits"] as Array).has(eid):
					continue
				if pos.distance_to(en2.global_position) < hit_r:
					_hit_enemy(e, float(p["dmg"]), vel, 6.5)
					if bool(p["explode"]):
						_nova(pos, 3.2, float(p["dmg"]) * 0.7)
					(p["hits"] as Array).append(eid)
					if int(p["pierce"]) > 0:
						p["pierce"] = int(p["pierce"]) - 1
					else:
						consumed = true
					break
			if consumed:
				pn.queue_free()
				projectiles.remove_at(i)
		elif pos.distance_to(player.global_position) < 1.05:
			_damage_player(int(p["dmg"]))
			pn.queue_free()
			projectiles.remove_at(i)

# ───────────────────────── ИГРОК ─────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if state == GameState.PLAYING:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			_new_run()
			return
		if state == GameState.BLESSING_PICK:
			if event.keycode == KEY_1 or event.keycode == KEY_KP_1:
				_apply_blessing(0)
			elif event.keycode == KEY_2 or event.keycode == KEY_KP_2:
				_apply_blessing(1)
			return
		if state == GameState.PLAYING:
			if event.keycode == KEY_1 or event.keycode == KEY_KP_1:
				active_weapon = 0
			elif event.keycode == KEY_2 or event.keycode == KEY_KP_2:
				active_weapon = 1
			elif event.keycode == KEY_3 or event.keycode == KEY_KP_3:
				active_weapon = 2
			elif event.keycode == KEY_H or event.keycode == KEY_Q:
				_use_potion()
			elif event.keycode == KEY_E:
				_attack()
			elif event.keycode == KEY_SHIFT:
				_dash()

	if state != GameState.PLAYING:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		head.rotate_x(-event.relative.y * MOUSE_SENSITIVITY)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-75), deg_to_rad(75))

	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			_attack()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			active_weapon = (active_weapon - 1 + owned_weapons.size()) % owned_weapons.size()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			active_weapon = (active_weapon + 1) % owned_weapons.size()

func _use_potion() -> void:
	if potions <= 0 or player_hp >= max_hp_current:
		return
	potions -= 1
	player_hp = mini(max_hp_current, player_hp + 4)
	_burst(player.global_position, Color(0.3, 1.0, 0.5), 10, 3.0)

func _dash() -> void:
	if dash_cd > 0.0 or dash_timer > 0.0 or stamina < DASH_COST:
		return
	stamina -= DASH_COST
	dash_timer = DASH_DURATION
	dash_cd = DASH_COOLDOWN
	if dash_nova:
		_nova(player.global_position, 4.5, 4.0 * dmg_mult)

func _attack() -> void:
	if attack_cd > 0.0:
		return
	var wid: String = owned_weapons[active_weapon]
	var w: Dictionary = weapons[wid]
	var look: Vector3 = -cam.global_transform.basis.z

	if str(w["type"]) == "melee":
		attack_cd = float(w["cd"]) / rate_mult
		vm_kick = 1.0
		var reach: float = float(w["range"])
		var base: float = (float(w["dmg"]) + weapon_bonus_dmg) * dmg_mult
		var push: float = float(w["push"])
		var flat := Vector3(look.x, 0.0, look.z).normalized()
		_burst(player.global_position + flat * 2.2 + Vector3(0, 0.6, 0), w["color"], 6, 3.0)
		for e: Dictionary in enemies:
			var enode: Node3D = e["node"]
			if not is_instance_valid(enode):
				continue
			var to_e: Vector3 = enode.global_position - player.global_position
			to_e.y = 0.0
			if to_e.length() <= reach and to_e.normalized().dot(flat) >= 0.2:
				_hit_enemy(e, base, flat, push)
		for p: Dictionary in projectiles:
			if bool(p["from_player"]):
				continue
			var pn: MeshInstance3D = p["node"]
			if not is_instance_valid(pn):
				continue
			var tp := pn.global_position - player.global_position
			tp.y = 0.0
			if tp.length() <= reach + 0.8 and tp.normalized().dot(flat) > 0.0:
				p["from_player"] = true
				p["vel"] = flat * 24.0
				p["dmg"] = 3.0 * dmg_mult
				p["life"] = 2.0
				(pn.material_override as StandardMaterial3D).albedo_color = Color(0.9, 1.0, 1.0)
				_burst(pn.global_position, Color(0.9, 1.0, 1.0), 5)
				_popup(pn.global_position, "ПАРИРОВАНО", Color(0.6, 1.0, 1.0))
		return

	var cost: float = float(w["mana"])
	if mana < cost:
		return
	mana -= cost
	attack_cd = float(w["cd"]) / rate_mult
	vm_kick = 0.6
	var dir := look.normalized()
	var start: Vector3 = cam.global_position + dir * 0.7
	var pellets: int = int(w["pellets"]) + extra_pellets
	var spread: float = float(w["spread"])
	if spread == 0.0 and pellets > 1:
		spread = 6.0 * float(pellets - 1)
	var spd: float = float(w["speed"])
	var dmg: float = (float(w["dmg"]) + weapon_bonus_dmg) * dmg_mult
	var col: Color = w["color"]
	for i in range(pellets):
		var d := dir
		if pellets > 1 and spread > 0.0:
			var frac: float = (float(i) / float(pellets - 1)) * 2.0 - 1.0
			d = d.rotated(Vector3.UP, deg_to_rad(frac * spread * 0.5))
		_spawn_proj(start, d, spd, true, dmg, col, size_mult)

func _open_blessing() -> void:
	state = GameState.BLESSING_PICK
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var pool: Array[Dictionary] = blessing_pool.duplicate()
	pool.shuffle()
	blessing_choices = [pool[0], pool[1]]

func _apply_blessing(idx: int) -> void:
	if idx < 0 or idx >= blessing_choices.size():
		return
	var bid: String = str(blessing_choices[idx]["id"])
	match bid:
		"dmg": weapon_bonus_dmg += 1
		"hp":
			max_hp_current += 2
			player_hp = max_hp_current
		"regen": regen_mult += 0.35
		"potion":
			potions += 1
			mana = minf(max_mana, mana + 40.0)
		"shield":
			shield_max += 1
			shield = shield_max
		"speed": speed_mult += 0.12
	floor_level += 1
	state = GameState.PLAYING
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_gen_floor()
	_enter_room(Vector2i.ZERO, Vector2i.ZERO)
	_say("ЭТАЖ %d" % floor_level, 2.5)

func _update_viewmodel(delta: float, walk: float) -> void:
	var wid: String = owned_weapons[active_weapon]
	if wid != vm_id:
		vm_id = wid
		var bm := BoxMesh.new()
		match wid:
			"blade": bm.size = Vector3(0.06, 0.06, 0.95)
			"wand": bm.size = Vector3(0.09, 0.09, 0.7)
			_: bm.size = Vector3(0.22, 0.14, 0.5)
		vm.mesh = bm
		var mat := StandardMaterial3D.new()
		var c: Color = weapons[wid]["color"]
		mat.albedo_color = c
		mat.emission_enabled = true
		mat.emission = c
		mat.emission_energy_multiplier = 0.6
		vm.material_override = mat
	vm_kick = maxf(0.0, vm_kick - delta * 2.4)
	vm.position = Vector3(0.42, -0.38 + sin(_t * 9.0) * 0.015 * walk, -0.8 + vm_kick * 0.4)
	vm.rotation = Vector3(vm_kick * 0.8, 0.0, -0.1 + (vm_kick * 1.2 if wid == "blade" else 0.0))

func _update_orbs(delta: float) -> void:
	while orb_nodes.size() < orbs:
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.56
		m.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.4, 0.9, 1.0)
		mat.emission_enabled = true
		mat.emission = Color(0.4, 0.9, 1.0)
		m.material_override = mat
		add_child(m)
		orb_nodes.append(m)
	while orb_nodes.size() > orbs:
		var o: MeshInstance3D = orb_nodes.pop_back()
		o.queue_free()
	orb_ang += delta * 3.2
	for i in range(orb_nodes.size()):
		var a := orb_ang + TAU * float(i) / float(orb_nodes.size())
		var o2 := orb_nodes[i]
		o2.global_position = player.global_position + Vector3(cos(a) * 2.1, 0.1, sin(a) * 2.1)
		for e: Dictionary in enemies:
			var en: Node3D = e["node"]
			if is_instance_valid(en) and float(e["orb_cd"]) <= 0.0 and o2.global_position.distance_to(en.global_position) < 1.2:
				e["orb_cd"] = 0.4
				_hit_enemy(e, 2.0 * dmg_mult, en.global_position - player.global_position, 5.0)

func _update_boost_pads() -> void:
	for bp: Dictionary in boost_pads:
		var bpos: Vector3 = bp["pos"]
		if Vector2(player.global_position.x - bpos.x, player.global_position.z - bpos.z).length() < 1.5:
			extra_vel = (bp["dir"] as Vector3) * 16.5

func _update_secrets() -> void:
	for s: Dictionary in secrets:
		if bool(s["found"]):
			continue
		var spos: Vector3 = s["pos"]
		if Vector2(player.global_position.x - spos.x, player.global_position.z - spos.z).length() < 1.65:
			s["found"] = true
			(rooms[cur_room] as Dictionary)["secret_taken"] = true
			secrets_found += 1
			score += 150
			match str(s["reward"]):
				"potion": potions += 1
				"heart": player_hp = mini(max_hp_current, player_hp + 3)
				_:
					mana = minf(max_mana, mana + 45.0)
					stamina = minf(MAX_STAMINA, stamina + 45.0)
			_say("Секрет найден!", 1.5)
			var m: MeshInstance3D = s["mesh"]
			if is_instance_valid(m):
				var mat: StandardMaterial3D = m.material_override as StandardMaterial3D
				mat.albedo_color = Color(0.25, 1.0, 0.6)
				mat.emission = Color(0.25, 1.0, 0.6)

func _update_doors(delta: float) -> void:
	door_cd = maxf(0.0, door_cd - delta)
	var cleared := bool((rooms[cur_room] as Dictionary)["cleared"])
	for dr: Dictionary in doors:
		var dpos: Vector3 = dr["pos"]
		var dist := Vector2(player.global_position.x - dpos.x, player.global_position.z - dpos.z).length()
		if not bool(dr["open"]):
			if bool(dr["key"]) and cleared and dist < 2.8:
				if keys_held > 0:
					keys_held -= 1
					(rooms[dr["target"]] as Dictionary)["unlocked"] = true
					dr["key"] = false
					_open_door(dr)
					_say("Дверь открыта!", 1.5)
				elif banner_t <= 0.0:
					_say("Нужен ключ", 1.5)
		elif dist < 1.7 and door_cd <= 0.0:
			_enter_room(dr["target"], dr["dir"])
			return

func _physics_process(delta: float) -> void:
	_t += delta
	banner_t = maxf(0.0, banner_t - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta * 1.5)
	pick_flash = maxf(0.0, pick_flash - delta * 1.5)
	shake = maxf(0.0, shake - delta * 1.8)
	cam.h_offset = randf_range(-1.0, 1.0) * shake * 0.25
	cam.v_offset = randf_range(-1.0, 1.0) * shake * 0.25
	for i in range(torch_lights.size()):
		if is_instance_valid(torch_lights[i]):
			torch_lights[i].light_energy = 2.2 + sin(_t * 11.0 + float(i) * 1.7) * 0.35
	_update_fx(delta)

	if state != GameState.PLAYING:
		_update_hud()
		return

	mana = minf(max_mana, mana + MANA_REGEN * regen_mult * delta)
	stamina = minf(MAX_STAMINA, stamina + STAMINA_REGEN * regen_mult * delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	attack_cd = maxf(0.0, attack_cd - delta)
	iframes = maxf(0.0, iframes - delta)

	var move_in := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
	)
	var fwd: Vector3 = -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right: Vector3 = player.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var wish: Vector3 = fwd * (-move_in.y) + right * move_in.x
	if wish.length() > 1.0:
		wish = wish.normalized()

	var spd: float = MOVE_SPEED * speed_mult
	if dash_timer > 0.0:
		dash_timer = maxf(0.0, dash_timer - delta)
		spd = DASH_SPEED
		if wish.length_squared() < 0.01:
			wish = fwd
	cam.fov = lerpf(cam.fov, 88.0 + (14.0 if dash_timer > 0.0 else 0.0), delta * 12.0)

	extra_vel = extra_vel.move_toward(Vector3.ZERO, 24.0 * delta)
	player.velocity = wish * spd + extra_vel
	player.move_and_slide()
	player.position.y = 1.0

	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_attack()

	_update_viewmodel(delta, wish.length())
	_update_boost_pads()
	_update_secrets()
	_update_pickups()
	_update_projectiles(delta)
	_update_enemies(delta)
	_update_orbs(delta)
	if is_instance_valid(portal_node):
		portal_node.rotate_y(0.04)
		if Vector2(player.global_position.x - portal_node.global_position.x, player.global_position.z - portal_node.global_position.z).length() < 1.8:
			if floor_level >= BOSS_FLOOR:
				score += 2000
				state = GameState.VICTORY
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				_save_best()
			else:
				_open_blessing()
			return
	_update_doors(delta)
	_update_hud()

# ───────────────────────── HUD ─────────────────────────

func _update_hud() -> void:
	var vp := get_viewport().get_visible_rect().size
	hp_bar.max_value = max_hp_current
	hp_bar.value = player_hp
	mana_bar.max_value = max_mana
	mana_bar.value = mana
	stam_bar.value = stamina
	banner.position = Vector2(vp.x * 0.5 - 450.0, 110.0)
	banner.text = banner_text
	banner.visible = banner_t > 0.0
	center_label.position = Vector2(vp.x * 0.5 - 450.0, vp.y * 0.28)
	center_label.visible = state != GameState.PLAYING
	var names: Array[String] = []
	for id: String in owned_items:
		names.append(String(ITEMS[id][0]))
	items_label.text = "\n".join(names)
	items_label.position = Vector2(20.0, vp.y - 40.0 - 22.0 * float(names.size()))

	match state:
		GameState.GAME_OVER:
			center_label.text = "ПОРАЖЕНИЕ\nЭтаж %d | Счёт %d | Убито %d\nРекорд %d\nR — новый забег" % [floor_level, score, kills, best_score]
		GameState.BLESSING_PICK:
			center_label.text = "ЭТАЖ %d ПРОЙДЕН!\nВыбери улучшение:\n[1] %s\n[2] %s" % [floor_level, blessing_choices[0]["text"], blessing_choices[1]["text"]]
		GameState.VICTORY:
			center_label.text = "ПОБЕДА!\nСчёт %d | Убито %d | Предметов %d\nРекорд %d\nR — новый забег" % [score, kills, owned_items.size(), best_score]
		_:
			center_label.text = ""
	if state == GameState.PLAYING:
		var wname: String = str(weapons[owned_weapons[active_weapon]]["name"])
		hud_label.text = "Этаж %d | Счёт %d | Рекорд %d\nHP %d/%d | Мана %d | Стамина %d | Зелья [H] %d | Ключи %d | Щит %d\nОружие: %s | Убито: %d | Секретов: %d" % [
			floor_level, score, best_score, player_hp, max_hp_current, int(mana), int(stamina), potions, keys_held, shield, wname, kills, secrets_found]
		var goal := "Зачисть комнату — двери откроются"
		if bool((rooms[cur_room] as Dictionary)["cleared"]):
			goal = "Золотая дверь — сокровищница (нужен ключ). Тёмная красная комната — босс"
		info_label.text = "%s\nЛКМ/E — атака (клинок отбивает снаряды) | 1-3 / колёсико — оружие | Shift — рывок | H — зелье | R — рестарт" % goal
	else:
		hud_label.text = ""
		info_label.text = ""
	overlay.queue_redraw()

func _draw_overlay() -> void:
	var s := overlay.size
	var c := s * 0.5
	var wc := Color(1, 1, 1, 0.85)
	overlay.draw_line(c + Vector2(-9, 0), c + Vector2(-3, 0), wc, 2.0)
	overlay.draw_line(c + Vector2(9, 0), c + Vector2(3, 0), wc, 2.0)
	overlay.draw_line(c + Vector2(0, -9), c + Vector2(0, -3), wc, 2.0)
	overlay.draw_line(c + Vector2(0, 9), c + Vector2(0, 3), wc, 2.0)
	if hurt_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0, 0, hurt_flash * 0.35))
	if pick_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.8, 0.6, 1.0, pick_flash * 0.3))

	var origin := Vector2(s.x - 130.0, 100.0)
	for coord: Vector2i in rooms.keys():
		var r: Dictionary = rooms[coord]
		var seen := bool(r["visited"])
		if not seen:
			var adj := false
			for d: Vector2i in DIRS:
				if rooms.has(coord + d) and bool((rooms[coord + d] as Dictionary)["visited"]):
					adj = true
			if not adj:
				continue
		var col := Color(0.7, 0.7, 0.75) if seen else Color(0.3, 0.3, 0.35)
		match String(r["type"]):
			"boss": col = Color(0.9, 0.2, 0.25) if seen else Color(0.45, 0.1, 0.12)
			"treasure": col = Color(1.0, 0.8, 0.2) if seen else Color(0.5, 0.4, 0.1)
			"start": col = Color(0.4, 0.8, 0.5)
		var p := origin + Vector2(coord) * 18.0
		overlay.draw_rect(Rect2(p, Vector2(15, 15)), col)
		if coord == cur_room:
			overlay.draw_rect(Rect2(p - Vector2(2, 2), Vector2(19, 19)), Color.WHITE, false, 2.0)

	for e: Dictionary in enemies:
		if bool(e["is_boss"]):
			var ratio := clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
			var bw := 420.0
			var bp := Vector2(c.x - bw * 0.5, s.y - 50.0)
			overlay.draw_rect(Rect2(bp, Vector2(bw, 14)), Color(0, 0, 0, 0.6))
			overlay.draw_rect(Rect2(bp, Vector2(bw * ratio, 14)), Color(0.9, 0.15, 0.3))
